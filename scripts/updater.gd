extends Node
## Checks for a newer version when the game starts and downloads it in the background.
## The manifest at `url` (update.cfg) is JSON: {"version": "1.0.1", "pck": "<url of the .pck>",
## "sha256": "<hex>", "size": <bytes>, "notes": "..."}. tools/make-update.ps1 writes it.
## The downloaded pack is used from the next start (see boot.gd).

signal status(text: String)

const DIR := "user://update"
const BOOT := preload("res://scripts/boot.gd")

var current := ""
var _http: HTTPRequest
var _manifest := {}


func _ready() -> void:
	current = ProjectSettings.get_setting("application/config/version", "0")
	var cfg := ConfigFile.new()
	var url := ""
	if cfg.load("res://update.cfg") == OK:
		url = cfg.get_value("update", "url", "")
	var installed := ConfigFile.new()
	if installed.load(DIR + "/installed.cfg") == OK:
		var iv: String = installed.get_value("update", "version", "0")
		if BOOT.newer(iv, current):
			current = iv   # a pack is mounted, or will be on the next start
	if url.is_empty():
		_say("Version %s" % current)
		return
	_say("Version %s · checking for updates…" % current)
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	_http.request_completed.connect(_on_manifest)
	if _http.request(url) != OK:
		_say("Version %s · update check failed" % current)


func _say(t: String) -> void:
	print("UPDATE ", t)
	status.emit(t)


func _on_manifest(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_say("Version %s · couldn't reach the update server" % current)
		return
	var m = JSON.parse_string(body.get_string_from_utf8())
	if typeof(m) != TYPE_DICTIONARY or not m.has("version") or not m.has("pck"):
		_say("Version %s · update information was unreadable" % current)
		return
	_manifest = m
	if not BOOT.newer(str(m.version), current):
		_say("Version %s · up to date" % current)
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	_http.request_completed.disconnect(_on_manifest)
	_http.request_completed.connect(_on_pack)
	_http.download_file = DIR + "/download.tmp"
	_http.timeout = 0.0
	# one piece is fetched in every frame: at the usual 64 KB a frame limit would hold the download back
	_http.download_chunk_size = 1 << 20
	_say("Version %s · downloading version %s…" % [current, m.version])
	if _http.request(str(m.pck)) != OK:
		_say("Version %s · download failed" % current)


func _on_pack(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	var tmp := DIR + "/download.tmp"
	var ver := str(_manifest.version)
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		DirAccess.remove_absolute(tmp)
		_say("Version %s · download of %s failed" % [current, ver])
		return
	if _manifest.has("size") and FileAccess.get_size(tmp) != int(_manifest.size):
		DirAccess.remove_absolute(tmp)
		_say("Version %s · download of %s was incomplete" % [current, ver])
		return
	if _manifest.has("sha256") and FileAccess.get_sha256(tmp) != str(_manifest.sha256).to_lower():
		DirAccess.remove_absolute(tmp)
		_say("Version %s · download of %s was damaged" % [current, ver])
		return
	var path := DIR + "/game-%s.pck" % ver
	DirAccess.remove_absolute(path)
	DirAccess.rename_absolute(tmp, path)
	var cfg := ConfigFile.new()
	cfg.set_value("update", "version", ver)
	cfg.set_value("update", "path", path)
	cfg.save(DIR + "/installed.cfg")
	# keep only the new pack
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".pck") and DIR + "/" + f != path:
			DirAccess.remove_absolute(DIR + "/" + f)
	_say("Version %s downloaded · restart the game to use it" % ver)
