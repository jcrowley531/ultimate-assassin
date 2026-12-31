extends Node
## Keeps the game up to date. This is the first autoload, so a downloaded update is in place before the rest of the game loads.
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


## Called once the menu is ready to show. Emits finished, or restarts into the new version.
func check() -> void:
	var s := _state()
	if s.get("trying", false):
		s.erase("trying")
		_save(s)
	await _look()
	done = true
	finished.emit()


func _look() -> void:
	if url() == "" or OS.has_feature("editor") and OS.get_environment("UA_UPDATE_URL") == "":
		return
	var r := await _fetch(url(), "", 5.0)
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		return # offline or unreachable: just play
	var m: Variant = JSON.parse_string(r[3].get_string_from_utf8())
	if not m is Dictionary:
		return
	var n := int(m.get("build", 0))
	if n <= build or n == int(_state().get("bad", 0)):
		return
	if int(m.get("base", 0)) != BUILD: # made for a different download
		return
	var file := "%s/%d.pck" % [DIR, n]
	progress.emit("Updating the game…")
	r = await _fetch(url().get_base_dir() + "/" + str(m.get("file", "")).get_file(), file, 120.0)
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200 or FileAccess.get_sha256(file) != str(m.get("sha256", "")):
		return
	for old in DirAccess.get_files_at(DIR):
		if old.ends_with(".pck") and old != "%d.pck" % n and old != "%d.pck" % build:
			DirAccess.remove_absolute(DIR + "/" + old)
	_save({build = n, sha256 = m.sha256})
	progress.emit("Restarting…")
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	get_tree().quit()
	await get_tree().create_timer(30.0).timeout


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
