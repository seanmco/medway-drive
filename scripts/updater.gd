extends Node
## Checks for a newer version when the game starts; downloads it in the background once start() is called (scripts/update_ui.gd asks).
## The manifest at `url` (update.cfg) is JSON: {"version": "1.0.1", "pck": "<url of the .pck>",
## "sha256": "<hex>", "size": <bytes>, "notes": "..."}. tools/make-update.ps1 writes it.
## The downloaded pack is used from the next start (see boot.gd).
## An interrupted download is kept (download.tmp, with version and sum in download.cfg) and carried on, by itself after a lost
## connection or at the next start. The sum of the whole file decides at the end, however many pieces it came in.

signal status(text: String)
signal changed                  # `state` is a new one

const DIR := "user://update"
const BOOT := preload("res://scripts/boot.gd")

var current := ""
var _http: HTTPRequest
var _manifest := {}

const TMP := DIR + "/download.tmp"
const NOTE := DIR + "/download.cfg"
const WAITS := [2.0, 5.0, 10.0, 20.0, 40.0, 60.0]   # seconds before the next try; from the first again after every piece that came
const TRIES := 12                                   # without one new byte, then it waits for the next start of the game
const SPARE := 50 << 20                             # room to leave on the disk
var stall := 20.0                                   # seconds without a byte: the connection counts as lost
var waits: Array = WAITS
var room := func() -> int:                          # free bytes on the disk
	var d := DirAccess.open(DIR)
	return d.get_space_left() if d else 0
var _client: HTTPClient
var _file: FileAccess
var _url := ""
var _hops := 0
var _have := 0
var _size := -1          # of the whole file, -1 = not known
var _resumed := false    # some of the file came from an earlier connection
var _again := false      # the second full download after a wrong sum
var _asked := false
var _body := false
var _quiet := 0.0
var _wait := -1.0
var _tries := 0
var _shown := -1
var state := ""           # "" nothing to do, offer, loading, lost (tries again by itself), checking, ready, failed, room (none on the disk)
var _mounted := ""        # the pack this game is running from
var _job: Thread          # reads the whole file for its sum: 900 MB would hold the picture still for seconds
var _job_stop := false
var _summed := 0          # bytes read for the sum so far
var _news := 0            # fresh starts of this download: a wrong size in the release would make it begin for ever


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS      # the pause menu does not hold a download up
	current = ProjectSettings.get_setting("application/config/version", "0")
	var cfg := ConfigFile.new()
	var url := ""
	if cfg.load("res://update.cfg") == OK:
		url = cfg.get_value("update", "url", "")
	var installed := ConfigFile.new()
	if installed.load(DIR + "/installed.cfg") == OK:
		var iv: String = installed.get_value("update", "version", "0")
		var pack := str(installed.get_value("update", "path", ""))
		if BOOT.newer(iv, current) and FileAccess.file_exists(pack):
			current = iv   # a pack is mounted, or will be on the next start
			_mounted = pack
			_only(pack)    # the one before it was still in use when this one came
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
	_manifest = _tidy(m)
	if _manifest.is_empty():
		_say("Version %s · update information was unreadable" % current)
		return
	m = _manifest
	if not BOOT.newer(str(m.version), current):
		_say("Version %s · up to date" % current)
		return
	if _http: _http.queue_free()
	_http = null
	_size = int(m.get("size", -1))
	_have = _part()
	_say("Version %s · version %s is available" % [current, m.version])
	_to("offer")


## The fields the download works with, in the kind they should have; the file comes from outside. Empty: not to be used.
## The version becomes part of a file name.
static func _tidy(m: Dictionary) -> Dictionary:
	var ver := str(m.version).strip_edges()
	if RegEx.create_from_string("^\\d{1,6}(\\.\\d{1,6}){0,3}$").search(ver) == null: return {}
	if not (m.pck is String) or not (m.pck.begins_with("https://") or m.pck.begins_with("http://")): return {}
	var out := {"version": ver, "pck": m.pck, "notes": m.get("notes", "")}
	if m.has("sha256"):
		out["sha256"] = str(m.sha256).strip_edges().to_lower()
		if out.sha256.length() != 64 or not out.sha256.is_valid_hex_number(): return {}
	var n = m.get("size")
	if n is String and n.is_valid_int(): n = int(n)
	if (n is float or n is int) and n >= 1 and n < 1 << 40: out["size"] = int(n)
	return out


func _to(s: String) -> void:
	if state == s: return
	state = s
	changed.emit()


## The player wants it: now, or once more after it failed.
func start() -> void:
	if not state in ["offer", "failed", "room"]: return
	DirAccess.make_dir_recursive_absolute(DIR)
	_tries = 0; _news = 0; _hops = 0; _again = false; _shown = -1
	_size = int(_manifest.get("size", -1))
	_have = _kept()
	_resumed = _have > 0
	_say("Version %s · %s version %s…" % [current, "carrying on with" if _resumed else "downloading", _manifest.version])
	_to("loading")
	_connect(str(_manifest.pck))


## Not now. What has come stays, and start() carries on with it.
func cancel() -> void:
	if not state in ["loading", "lost", "checking", "failed", "room"]: return
	_end_job()
	if _client: _client.close()
	_client = null; _body = false; _wait = -1.0
	if _file: _file.flush()
	_file = null
	_have = _part()
	_say("Version %s · version %s is available" % [current, _manifest.version])
	_to("offer")


## Nothing is on its way: the download has not begun, has ended or has given up.
func idle() -> bool:
	return _client == null and _wait < 0.0 and _job == null


func _end_job() -> void:
	_job_stop = true
	if _job: _job.wait_to_finish()
	_job = null


func _exit_tree() -> void:
	_end_job()


## Bytes of this same version that are there already.
func _part() -> int:
	var n := 0
	var c := ConfigFile.new()
	if FileAccess.file_exists(TMP) and _manifest.has("sha256") and c.load(NOTE) == OK \
			and str(c.get_value("download", "version", "")) == str(_manifest.version) \
			and str(c.get_value("download", "sha256", "")) == str(_manifest.sha256).to_lower():
		n = FileAccess.get_size(TMP)
	return n if _size < 0 or n <= _size else 0


## The same, and anything else is thrown away.
func _kept() -> int:
	var n := _part()
	if n > 0: return n
	_drop()
	var c := ConfigFile.new()
	c.set_value("download", "version", str(_manifest.version))
	c.set_value("download", "sha256", str(_manifest.get("sha256", "")).to_lower())
	c.save(NOTE)
	return 0


func _drop() -> void:
	_file = null
	for f in [TMP, NOTE]: if FileAccess.file_exists(f): DirAccess.remove_absolute(f)


func _connect(url: String) -> void:
	_wait = -1.0; _asked = false; _body = false; _quiet = 0.0; _url = url
	if _size >= 0 and _have == _size: _check(); return
	if _size >= 0 and room.call() < _size - _have + SPARE: _stop("not enough room on the disk for version %s" % _manifest.version, "room"); return
	var tls := url.begins_with("https://")
	var host := url.get_slice("://", 1).get_slice("/", 0)
	var port := 443 if tls else 80
	if ":" in host: port = int(host.get_slice(":", 1)); host = host.get_slice(":", 0)
	_client = HTTPClient.new()
	_client.read_chunk_size = 1 << 20
	if _client.connect_to_host(host, port, TLSOptions.client() if tls else null) != OK: _lost()


func _process(dt: float) -> void:
	if _job:
		if _job.is_alive(): return
		var got = _job.wait_to_finish()
		_job = null
		_summed_up(str(got))
		return
	if _wait >= 0.0:
		_wait -= dt
		if _wait < 0.0: _hops = 0; _connect(str(_manifest.pck))
		return
	if _client == null: return
	_quiet += dt
	if _quiet > stall: _lost(); return
	_client.poll()
	match _client.get_status():
		HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING: pass
		HTTPClient.STATUS_CONNECTED:
			if _body: _ended()
			elif _asked: _headers()
			else:
				var h := ["User-Agent: MedwayDrive", "Accept: */*"]
				if _have > 0: h.append("Range: bytes=%d-" % _have)
				_asked = true
				var at := _url.find("/", _url.find("://") + 3)
				if _client.request(HTTPClient.METHOD_GET, _url.substr(at) if at > 0 else "/", h) != OK: _lost()
		HTTPClient.STATUS_BODY:
			if not _body and not _headers(): return
			_read()
		_: _lost()


## The answer has begun. True: a piece of the file follows.
func _headers() -> bool:
	var code := _client.get_response_code()
	var h := {}
	for l in _client.get_response_headers(): h[l.get_slice(":", 0).strip_edges().to_lower()] = l.substr(l.find(":") + 1).strip_edges()
	if code in [301, 302, 303, 307, 308]:
		var to: String = h.get("location", "")
		_hops += 1
		if to.begins_with("/"): to = _url.substr(0, _url.find("/", _url.find("://") + 3)) + to
		if _hops > 8 or not to.begins_with("http") or (_url.begins_with("https://") and not to.begins_with("https://")): _stop("download of %s failed" % _manifest.version)
		else: _connect(to)
		return false
	if code == 206 and _have > 0 and str(h.get("content-range", "")).begins_with("bytes %d-" % _have):
		var all := str(h["content-range"]).get_slice("/", 1)
		if _size >= 0 and all.is_valid_int() and int(all) != _size: _anew(); return false
	elif code == 200:             # the whole file from the start: the server does not carry on
		if _have > 0: _drop(); _have = 0; _have = _kept(); _resumed = false
		if _size < 0 and _client.get_response_body_length() > 0: _size = _client.get_response_body_length()
	elif _have > 0 and code in [206, 416]: _anew(); return false
	elif code >= 500 or code in [408, 429]: _lost(); return false
	else: _stop("download of %s failed" % _manifest.version); return false
	_file = FileAccess.open(TMP, FileAccess.READ_WRITE if _have > 0 else FileAccess.WRITE)
	if _file == null: _stop("download of %s failed" % _manifest.version); return false
	_file.seek(_have)
	_body = true
	_to("loading")
	return true


func _read() -> void:
	var t := Time.get_ticks_usec()
	while _client != null and _client.get_status() == HTTPClient.STATUS_BODY and Time.get_ticks_usec() - t < 4000:
		var b := _client.read_response_body_chunk()
		if b.is_empty(): break
		if not _file.store_buffer(b): _full(); return
		_have += b.size(); _quiet = 0.0; _tries = 0
		if _size >= 0 and _have >= _size: _ended(); return
	var p := int(100.0 * _have / _size) if _size > 0 else -1
	if p != _shown:
		_shown = p
		_file.flush()             # what is there stays there, whatever happens to the game
		if _file.get_error() != OK: _full(); return
		if p >= 0: status.emit("Version %s · downloading version %s: %d%%" % [current, _manifest.version, p])


func _full() -> void:
	_file = null; _drop()         # gives the room back: the last bytes may be missing or wrong
	_stop("not enough room on the disk for version %s" % _manifest.version, "room")


func _ended() -> void:
	_client.close(); _client = null
	if _file: _file.flush()
	_file = null
	if _size >= 0 and FileAccess.get_size(TMP) < _size: _lost()
	else: _check()


func _lost() -> void:
	if _client: _client.close()
	_client = null; _file = null; _body = false
	_have = FileAccess.get_size(TMP) if FileAccess.file_exists(TMP) else 0
	if _have > 0: _resumed = true
	_tries += 1
	if _tries > TRIES: _stop("download of %s stopped, it carries on at the next start" % _manifest.version); return
	_wait = waits[mini(_tries, waits.size()) - 1]
	_say("Version %s · connection lost, trying again…" % current)
	_to("lost")


## From the beginning.
func _anew() -> void:
	if _client: _client.close()
	_client = null
	_news += 1
	if _news > 1: _drop(); _stop("download of %s failed" % _manifest.version); return
	_drop(); _have = _kept(); _resumed = false; _shown = -1; _hops = 0
	_to("loading")
	_connect(str(_manifest.pck))


func _stop(why: String, s := "failed") -> void:
	if _client: _client.close()
	_client = null; _file = null; _wait = -1.0
	_say("Version %s · %s" % [current, why])
	_to(s)


func _check() -> void:
	var tmp := TMP
	var ver := str(_manifest.version)
	if _manifest.has("size") and FileAccess.get_size(tmp) != int(_manifest.size):
		_drop()
		_say("Version %s · download of %s was incomplete" % [current, ver])
		_to("failed")
		return
	if not _manifest.has("sha256"): _install(); return
	_summed = 0; _job_stop = false
	_say("Version %s · checking version %s…" % [current, ver])
	_to("checking")
	_job = Thread.new()
	if _job.start(_sum.bind(tmp)) != OK:
		_job = null
		_summed_up(FileAccess.get_sha256(tmp))


## In the thread.
func _sum(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return ""
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	while not _job_stop:
		var b := f.get_buffer(4 << 20)
		if b.is_empty(): break
		h.update(b)
		_summed += b.size()
	return h.finish().hex_encode()


func _summed_up(got: String) -> void:
	var ver := str(_manifest.version)
	if got != str(_manifest.sha256).to_lower():
		if _resumed and not _again:      # an old piece may be the bad one: once more, in one go
			_again = true
			_say("Version %s · download of %s was damaged, starting again…" % [current, ver])
			_anew()
			return
		_drop()
		_say("Version %s · download of %s was damaged" % [current, ver])
		_to("failed")
		return
	_install()


func _install() -> void:
	var tmp := TMP
	var ver := str(_manifest.version)
	var path := DIR + "/game-%s.pck" % ver
	DirAccess.remove_absolute(path)
	if DirAccess.rename_absolute(tmp, path) != OK:
		_say("Version %s · download of %s failed" % [current, ver])
		_to("failed")
		return
	if FileAccess.file_exists(NOTE): DirAccess.remove_absolute(NOTE)
	var cfg := ConfigFile.new()
	cfg.set_value("update", "version", ver)
	cfg.set_value("update", "path", path)
	cfg.save(DIR + "/installed.cfg")
	_only(path)
	_say("Version %s downloaded · restart the game to use it" % ver)
	_to("ready")


## Keeps only this pack, and the one the game is running from: the game still reads its towns and sounds out of that one.
func _only(path: String) -> void:
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".pck") and not DIR + "/" + f in [path, _mounted]:
			DirAccess.remove_absolute(DIR + "/" + f)
