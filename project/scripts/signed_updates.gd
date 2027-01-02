extends RefCounted
## Checks for updates and only installs ones signed with our private key, so nobody else can send one out,
## even with access to the GitHub account. main.gd calls check() once the menu is ready.
## This is its own file, and not part of updater.gd, so that copies people downloaded earlier pick it up too.

const GAME := "ultimate-assassin" # part of what is signed: an update for one game can't be passed off as another's
const PUBLIC_KEY := """-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAwaifXmB+JLBNDZBYIQUL
BaZW/LrHaFNNNjYZ0uBB+e+DonT/FabDa5m/mLbKyo01+ZyimVbbFm/rmSO+C/te
gZH8XAahjRlSdnLehPUwBHcmiLU34deGsTNxpuoxoLv7Yd8ZNmo/W6JzbfCJpc2r
AMtLgvPrWvDWwoR8YqzQWTzKa//Eqh58QLjfNaIlf0/snCbo74GzDqAEB/JDPxUh
tF5eTjX0h049PIxqKGJoe979yjSN7uXuNp/iF5ftmWt49q3PW18dd5BEPiTuubzu
D6G8qIlGZQ7DHcEpkwkDssZrX4laI4qNFVmv7FXSYtV3lcG/qENnUhVYihtERwaw
rJje2bwSznVWLBAS0gssQwNj3dlJHLyT1v8g0TK/jupUHjRqUqQOzPSANod22jdB
qskydYrksicJuOY12meISEWfUZxpl26XndutFVavYgq1E+vcJebt26bwaTuy0BNT
aYsb/HpdvWROor0SCjEVo0ohgXjDeiC/u4dFAGQ1koFVAgMBAAE=
-----END PUBLIC KEY-----"""


static func message(m: Dictionary) -> String: # tools/sign.py builds the same text
	return "%s\n%d\n%d\n%s" % [GAME, int(m.get("build", 0)), int(m.get("base", 0)), str(m.get("sha256", ""))]


static func genuine(m: Dictionary) -> bool:
	var key := CryptoKey.new()
	if key.load_from_string(PUBLIC_KEY, true) != OK:
		return false
	var sig := Marshalls.base64_to_raw(str(m.get("sig", "")))
	return not sig.is_empty() and Crypto.new().verify(HashingContext.HASH_SHA256, message(m).sha256_buffer(), sig, key)


## Emits updater.finished, or restarts into the new version.
static func check(updater: Node) -> void:
	var s: Dictionary = updater._state()
	if s.get("trying", false): # this version reached the menu, so it works
		s.erase("trying")
		updater._save(s)
	await _look(updater)
	updater.done = true
	updater.finished.emit()


static func _look(updater: Node) -> void:
	var from: String = updater.url()
	if from == "" or OS.has_feature("editor") and from == updater.URL:
		return
	var r: Array = await updater._fetch(from, "", 5.0)
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		return # offline or unreachable: just play
	var m: Variant = JSON.parse_string(r[3].get_string_from_utf8())
	if not m is Dictionary:
		return
	var n := int(m.get("build", 0))
	if n <= updater.build or n == int(updater._state().get("bad", 0)):
		return
	if int(m.get("base", 0)) != updater.BUILD: # made for a different download
		return
	if not genuine(m):
		push_warning("Ignored an update that isn't signed by us.")
		return
	var file := "%s/%d.pck" % [updater.DIR, n]
	updater.progress.emit("Updating the game…")
	r = await updater._fetch(from.get_base_dir() + "/" + str(m.get("file", "")).get_file(), file, 120.0)
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200 or FileAccess.get_sha256(file) != str(m.get("sha256", "")):
		return # the signature covers the checksum, so this also catches a swapped file
	for old in DirAccess.get_files_at(updater.DIR):
		if old.ends_with(".pck") and old != "%d.pck" % n and old != "%d.pck" % updater.build:
			DirAccess.remove_absolute(updater.DIR + "/" + old)
	updater._save({build = n, sha256 = m.sha256})
	updater.progress.emit("Restarting…")
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	updater.get_tree().quit()
	await updater.get_tree().create_timer(30.0).timeout
