extends SceneTree
## godot --headless --path . -s res://tools/updater_test.gd
## The updater against a small server in here that breaks off, lies and refuses. Give it an own APPDATA: it empties user://update.
## "-- --part" and "-- --rest" are the two halves of the test of a game that was closed in the middle: stop the first one by force, then start the second.

const U := "res://scripts/updater.gd"
const DIR := "user://update"
const N := 6 << 20
var srv := TCPServer.new()
var port := 0
var conns: Array = []
var data := PackedByteArray()
var sha := ""
var mode := "good"
var cuts: Array = []         # after how many bytes of a connection it breaks off, one after another
var asked: Array = []        # the Range of every request for the file, "" = from the start
var sent := 0
var slow := 0                # bytes a frame, 0 = all it takes
var said: Array = []
var passed := 0
var failed := 0


func _initialize() -> void: _run.call_deferred()


func ok(yes: bool, what: String) -> void:
	if yes: passed += 1
	else: failed += 1
	print("  %s  %s" % ["PASS" if yes else "FAIL", what])


func sum(b: PackedByteArray) -> String:
	var h := HashingContext.new(); h.start(HashingContext.HASH_SHA256); h.update(b); return h.finish().hex_encode()


func _process(_dt: float) -> bool:
	while srv.is_connection_available(): conns.append({"c": srv.take_connection(), "in": "", "out": PackedByteArray(), "at": 0, "left": -1, "end": false})
	for k in conns.duplicate():
		var c: StreamPeerTCP = k.c
		c.poll()
		if c.get_status() != StreamPeerTCP.STATUS_CONNECTED: conns.erase(k); continue
		var n := c.get_available_bytes()
		if n > 0: k["in"] += c.get_data(n)[1].get_string_from_ascii()
		if k.out.is_empty() and "\r\n\r\n" in k["in"]: _answer(k)
		if k.at < k.out.size():
			var m: int = k.out.size() - k.at
			if k.left >= 0: m = mini(m, k.left)
			if slow > 0: m = mini(m, slow)
			var r := c.put_partial_data(k.out.slice(k.at, k.at + mini(m, 1 << 20)))
			k.at += r[1]; sent += r[1]
			if k.left >= 0:
				k.left -= r[1]
				if k.left <= 0 and mode != "stall": c.disconnect_from_host(); conns.erase(k)
		elif k.end: c.disconnect_from_host(); conns.erase(k)
	return false


func _answer(k: Dictionary) -> void:
	var path: String = k["in"].get_slice(" ", 1)
	var range_ := ""
	for l in k["in"].split("\r\n"): if l.to_lower().begins_with("range:"): range_ = l.get_slice("=", 1)
	if path == "/go":
		k.out = ("HTTP/1.1 302 Found\r\nLocation: http://127.0.0.1:%d/file?a=1&b=%%2F\r\nContent-Length: 0\r\n\r\n" % port).to_ascii_buffer(); k.end = true; return
	asked.append(range_)
	if mode == "404" or (mode == "503" and asked.size() < 3):
		k.out = ("HTTP/1.1 %s X\r\nContent-Length: 0\r\n\r\n" % mode).to_ascii_buffer(); k.end = true; return
	var from := int(range_) if range_ != "" else 0
	if range_ != "" and mode == "416":
		k.out = "HTTP/1.1 416 X\r\nContent-Length: 0\r\n\r\n".to_ascii_buffer(); k.end = true; return
	if mode == "norange": range_ = ""; from = 0
	var body := data.slice(from)
	if mode == "bad" and body.size() > 100: body[body.size() / 2] ^= 255
	var head := "HTTP/1.1 200 OK\r\n" if range_ == "" else "HTTP/1.1 206 Partial Content\r\nContent-Range: bytes %d-%d/%d\r\n" % [from, data.size() - 1, data.size()]
	head += "Content-Length: %d\r\n\r\n" % body.size()
	k.out = head.to_ascii_buffer() + body
	if not cuts.is_empty(): k.left = head.length() + int(cuts.pop_front())


func manifest(ver := "9.0.0") -> Dictionary:
	return {"version": ver, "pck": "http://127.0.0.1:%d/go" % port, "sha256": sha, "size": data.size()}


func wipe() -> void:
	for f in DirAccess.get_files_at(DIR): DirAccess.remove_absolute(DIR + "/" + f)


## One start of the updater until it has done or given up. `stop_at`: the game is left after so many bytes.
func go(m: Dictionary, prep := Callable(), secs := 20.0, stop_at := -1) -> String:
	said = []; asked = []; sent = 0
	var u: Node = load(U).new()
	u.waits = [0.05, 0.1]; u.stall = 1.0
	if prep.is_valid(): prep.call(u)
	u.status.connect(func(t: String) -> void: said.append(t))
	root.add_child(u)
	if u._http: u._http.cancel_request()      # in the game folder: not the real address
	said = []
	u._on_manifest(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), JSON.stringify(m).to_utf8_buffer())
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < secs * 1000.0:
		await process_frame
		if stop_at >= 0 and u._have >= stop_at: break
		if stop_at < 0 and u._client == null and u._wait < 0.0: break
	u.queue_free(); await process_frame
	return said.back() if not said.is_empty() else ""


func there(ver := "9.0.0") -> bool:
	var p := DIR + "/game-%s.pck" % ver
	var c := ConfigFile.new()
	return FileAccess.file_exists(p) and FileAccess.get_sha256(p) == sha and c.load(DIR + "/installed.cfg") == OK and c.get_value("update", "version") == ver \
		and not FileAccess.file_exists(DIR + "/download.tmp") and not FileAccess.file_exists(DIR + "/download.cfg")


func _run() -> void:
	seed(7)
	var r := RandomNumberGenerator.new(); r.seed = 7
	data.resize(N)
	for i in N / 4: data.encode_u32(i * 4, r.randi())
	sha = sum(data)
	port = 20000 + OS.get_process_id() % 20000
	while srv.listen(port, "127.0.0.1") != OK: port += 1
	DirAccess.make_dir_recursive_absolute(DIR)
	var args := OS.get_cmdline_user_args()
	if "--part" in args:
		wipe(); slow = 40000; print("PART begins")
		await go(manifest(), Callable(), 60.0); return
	if "--rest" in args:
		var had := FileAccess.get_size(DIR + "/download.tmp")
		var w := await go(manifest())
		ok(had > 0 and had < N, "the killed game left %d of %d bytes" % [had, N])
		ok(there() and asked == ["%d-" % had], "the next start carries on there: %s, %s" % [asked, w]); finish(); return
	var save := FileAccess.open("user://game_save.json", FileAccess.WRITE); save.store_string("{\"money\": 5432}"); save = null
	var s0 := FileAccess.get_sha256("user://game_save.json")
	var s := ""
	wipe(); s = await go(manifest()); ok(there() and asked == [""], "in one piece, over a redirect: " + s)
	ok(said.any(func(t: String) -> bool: return "%" in t), "progress is shown")
	wipe(); cuts = [0, 1, 65536, 1 << 20, 3 << 20]; s = await go(manifest())
	ok(there() and asked.size() == 6 and asked[2] == "1-", "cut after 0, 1, 64 K, 1 M, 3 M bytes: %s" % [asked])
	ok(sent < N + 5000, "nothing is fetched twice (%d of %d)" % [sent, N])
	wipe(); cuts = [N - 1]; s = await go(manifest()); ok(there() and asked == ["", "%d-" % (N - 1)], "cut one byte before the end: %s" % [asked])
	wipe(); mode = "stall"; cuts = [2 << 20]; s = await go(manifest(), func(_u: Node) -> void: pass); mode = "good"; ok(there() and asked.size() == 2, "a connection that goes quiet: %s" % [asked])
	wipe(); slow = 100000; await go(manifest(), Callable(), 20.0, 2 << 20); slow = 0; s = await go(manifest())
	ok(there() and asked.size() == 1 and int(asked[0]) >= 2 << 20, "game left and started again: %s" % [asked])
	wipe(); slow = 100000; await go(manifest(), Callable(), 20.0, 2 << 20); slow = 0
	var f := FileAccess.open(DIR + "/download.tmp", FileAccess.READ_WRITE); f.seek(1000); f.store_8(data[1000] ^ 255); f = null
	s = await go(manifest()); ok(there() and asked.size() == 2 and asked[1] == "", "damaged part: once more from the start: %s" % [asked])
	wipe(); mode = "bad"; s = await go(manifest()); ok("damaged" in s and asked.size() == 1 and DirAccess.get_files_at(DIR).is_empty(), "damaged at the server: refused, nothing left: " + s)
	mode = "good"; wipe(); slow = 100000; await go(manifest(), Callable(), 20.0, 2 << 20); slow = 0; mode = "bad"; s = await go(manifest())
	ok("damaged" in s and asked.size() == 2, "damaged at the server after a part: tried once more, then refused: %s" % [asked])
	mode = "good"; wipe(); slow = 100000; await go(manifest("8.9.0"), Callable(), 20.0, 2 << 20); slow = 0; s = await go(manifest())
	ok(there() and asked == [""], "another version meanwhile: from the start: %s" % [asked])
	for w in ["norange", "416"]:
		wipe(); slow = 100000; await go(manifest(), Callable(), 20.0, 2 << 20); slow = 0; mode = w; s = await go(manifest()); mode = "good"
		ok(there(), "server that does not carry on (%s): %s" % [w, asked])
	wipe(); mode = "503"; s = await go(manifest()); mode = "good"; ok(there() and asked.size() == 3, "server busy twice (503)")
	wipe(); mode = "404"; s = await go(manifest()); mode = "good"; ok("failed" in s and asked.size() == 1, "file not there (404): " + s)
	for off in [10, -10]:             # the release names a wrong size: an end, and nothing installed
		wipe(); var wrong := manifest(); wrong.size = N + off; s = await go(wrong, Callable(), 30.0)
		ok(not there() and "downloaded" not in s and asked.size() <= 6 and sent < 3 * N, "wrong size in the release (%+d): gives up: %s, %s, sent %.1f files" % [off, asked, s, float(sent) / N])
	wipe(); s = await go(manifest()); ok(there(), "... and a right one afterwards works: " + s)
	wipe(); srv.stop(); s = await go(manifest(), func(u: Node) -> void: get_root().get_tree().create_timer(3.0).timeout.connect(func() -> void: srv.listen(port, "127.0.0.1")); u.stall = 0.5)
	ok(there(), "no connection at first, then there: " + s)
	wipe(); cuts = [2 << 20]; await go(manifest(), Callable(), 0.0)
	cuts = [2 << 20]; for i in 40: cuts.append(0)
	s = await go(manifest()); cuts = []; ok("next start" in s and FileAccess.get_size(DIR + "/download.tmp") > 0, "gives up after many tries, keeps the part: " + s)
	s = await go(manifest()); ok(there(), "... and the next start ends it: %s" % [asked])
	wipe(); s = await go(manifest(), func(u: Node) -> void: u.room = func() -> int: return 1 << 20)
	ok("room" in s and asked.is_empty(), "disk full before: " + s)
	wipe(); slow = 100000; await go(manifest(), Callable(), 20.0, 2 << 20); slow = 0
	s = await go(manifest(), func(u: Node) -> void: u.room = func() -> int: return 1 << 20)
	ok("room" in s and FileAccess.get_size(DIR + "/download.tmp") >= 2 << 20, "disk full with a part there: the part stays")
	s = await go(manifest()); ok(there(), "... and room again: it carries on: %s" % [asked])
	wipe(); slow = 100000
	s = await go(manifest(), func(u: Node) -> void: _spoil(u)); slow = 0
	ok("room" in s and DirAccess.get_files_at(DIR).is_empty(), "disk full while writing (a write that fails): " + s)
	ok(FileAccess.get_sha256("user://game_save.json") == s0, "saved game untouched")
	finish()


## From 1 MB on every write fails, as on a full disk.
func _spoil(u: Node) -> void:
	while is_instance_valid(u) and u._have < 1 << 20: await process_frame
	if is_instance_valid(u): u._file = FileAccess.open(DIR + "/download.tmp", FileAccess.READ)


func finish() -> void:
	wipe(); print("RESULT %d passed, %d failed" % [passed, failed]); quit(1 if failed else 0)
