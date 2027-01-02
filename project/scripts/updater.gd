extends Node
## Keeps the game up to date. This is the first autoload, so a downloaded update is in place before the rest of the game loads.
## Looking for updates, and checking that they are really ours, is in signed_updates.gd.
## Updates hold only what changed since the copy people downloaded, so they are small.

signal finished            # nothing (more) to do: open the menu
signal progress(text: String)

## Where latest.json lives. Empty means no update checks.
const URL := "https://raw.githubusercontent.com/jcrowley531/ultimate-assassin/main/updates/latest.json"
## The version inside the full download. Leave it alone when publishing an update: updates are made against this copy.
## Raise it only when everyone has to download the whole game again.
const BUILD := 1
const DIR := "user://updates"
const STATE := "user://updates/state.json"

var build := BUILD         # the version that is really running
var done := false


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var s := _state()
	var n := int(s.get("build", 0))
	if n <= BUILD:
		return
	# An update that never reached the menu last time is broken: play the original copy until a newer one is out.
	if s.get("trying", false):
		_save({bad = n})
		return
	var file := "%s/%d.pck" % [DIR, n]
	if FileAccess.get_sha256(file) != s.get("sha256", "") or not ProjectSettings.load_resource_pack(file):
		_save({})
		return
	s.trying = true
	_save(s)
	build = n


func _state() -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(STATE)) if FileAccess.file_exists(STATE) else null
	return v if v is Dictionary else {}


func _save(s: Dictionary) -> void:
	var f := FileAccess.open(STATE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(s))


func url() -> String:
	var test := OS.get_environment("UA_UPDATE_URL") if OS.is_debug_build() else ""
	return test if test != "" else URL


func _fetch(from: String, into: String, limit: float) -> Array:
	var h := HTTPRequest.new()
	h.timeout = limit
	h.download_file = into
	add_child(h)
	var e := h.request(from)
	var r: Array = [HTTPRequest.RESULT_CANT_CONNECT, 0, [], PackedByteArray()]
	if e == OK:
		r = await h.request_completed
	h.queue_free()
	return r
