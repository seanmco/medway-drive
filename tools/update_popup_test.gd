extends SceneTree
## The question, the bar and the restart of an update as the player meets them: the real game, real key, mouse and gamepad
## events, and a small slow server in here. It empties user://update: give it an own APPDATA.
##   godot --headless --audio-driver Dummy --path . --script res://tools/update_popup_test.gd
##   -- --play             the half with a game running (loads a place, about a minute)
##   -- --break=<name>     spoils the game first (BREAKS): the test must fail
##   -- --shots=<folder>   in a window instead: pictures of the offer, the bar on the menu and in play, and the restart question

const SaveGame = preload("res://scripts/savegame.gd")
const Settings = preload("res://scripts/settings.gd")
const UI := "res://scripts/update_ui.gd"
const DIR := "user://update"
const GAME := "extends \"res://scripts/main.gd\"\nvar left := 0\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\nfunc _exit_game() -> void:\n\tleft += 1\n"
const BREAKS := {
	"anywhere": ["func may_ask() -> bool:\n	return ", "func may_ask() -> bool:\n	return menus.dialog.is_empty() or "],
	"again": ["	asked = true\n", ""],
	"calm": ["Time.get_ticks_msec() - _press_ms > CALM_MS", "true"],
	"guard": ["now - _ask_ms < GUARD_MS", "false"],
	"markup": ["(n >= 0x202A and n <= 0x202E)", "false"],
	"long": ["const NOTES_MOST := 420", "const NOTES_MOST := 4200"],
	"steady": ["lerpf(_left - 0.5, raw, 0.12)", "raw"],
	"unasked": ["(func() -> void: menus._ask_save(\"Restart\", restart)) if pause else restart", "restart"],
	"overlap": ["offset_top = -138; offset_bottom = -94", "offset_top = -98; offset_bottom = -54"],
}
var srv := TCPServer.new()
var port := 0
var conns: Array = []
var data := PackedByteArray()
var sha := ""
var mode := "good"           # good, 404, drop
var slow := 30000            # bytes a frame
var asked := 0
var g: Node3D
var m: CanvasLayer
var upd: Node
var ui: Node
var good := 0
var bad := 0
var out := ""


func _initialize() -> void: _run.call_deferred()


func ok(yes: bool, what: String) -> void:
	if yes: good += 1
	else: bad += 1
	print("  %s  %s%s" % ["PASS" if yes else "FAIL", what, "" if yes else "   [screen=%s focus=%s state=%s dialog=%s]" % [m.screen, focus(), upd.state if upd != null else "", m.dialog.get("title", "")]])


func focus() -> String:
	var f = m.focused()
	return String(f.name) if f != null else ""


func _process(_dt: float) -> bool:
	while srv.is_connection_available(): conns.append({"c": srv.take_connection(), "in": "", "out": PackedByteArray(), "at": 0})
	for k in conns.duplicate():
		var c: StreamPeerTCP = k.c
		c.poll()
		if c.get_status() != StreamPeerTCP.STATUS_CONNECTED: conns.erase(k); continue
		var n := c.get_available_bytes()
		if n > 0: k["in"] += c.get_data(n)[1].get_string_from_ascii()
		if k.out.is_empty() and "\r\n\r\n" in k["in"]:
			asked += 1
			var from := 0
			for l in k["in"].split("\r\n"): if l.to_lower().begins_with("range:"): from = int(l.get_slice("=", 1))
			var head := "HTTP/1.1 206 X\r\nContent-Range: bytes %d-%d/%d\r\nContent-Length: %d\r\n\r\n" % [from, data.size() - 1, data.size(), data.size() - from] if from > 0 else "HTTP/1.1 200 OK\r\nContent-Length: %d\r\n\r\n" % data.size()
			if mode == "404": head = "HTTP/1.1 404 X\r\nContent-Length: 0\r\n\r\n"; from = data.size()
			k.out = head.to_ascii_buffer() + data.slice(from)
		if mode == "drop": c.disconnect_from_host(); conns.erase(k); continue
		if k.at < k.out.size(): k.at += c.put_partial_data(k.out.slice(k.at, mini(k.out.size(), k.at + slow)))[1]
	return false


# ---------- hands ----------

func frames(n: int) -> void:
	for i in n: await process_frame


func wait(ms: int) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < ms: await process_frame


func until(what: Callable, secs := 15.0) -> bool:
	var t := Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t < secs * 1000.0: await process_frame
	return what.call()


func send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func key(k: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k; e.physical_keycode = k; e.pressed = down
		send(e)
		await frames(2)


func pad(b: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b; e.pressed = down; e.pressure = 1.0 if down else 0.0
		send(e)
		await frames(2)


func click(id: String) -> void:
	var c: Control = m._parts[id]
	var at: Vector2 = c.get_global_transform_with_canvas() * (c.size * 0.5) * root.content_scale_factor
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.position = at; e.global_position = at; e.pressed = down
		send(e)
		await frames(2)


func asks(title: String) -> bool:
	return m.dialog.get("title", "") == title


func tell(more := {}) -> void:
	var d := {"version": "9.0.0", "pck": "http://127.0.0.1:%d/file" % port, "sha256": sha, "size": data.size(), "notes": "Car sounds, petrol and the radio."}
	d.merge(more, true)
	upd._on_manifest(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), JSON.stringify(d).to_utf8_buffer())


## A new updater, as after a new start of the game.
func fresh(keep := false) -> void:
	if not m.dialog.is_empty(): m.close_dialog()
	if upd != null:
		upd.queue_free(); ui.small.queue_free(); ui.queue_free()
		await frames(2)
	if not keep:
		for f in DirAccess.get_files_at(DIR): DirAccess.remove_absolute(DIR + "/" + f)
	upd = load("res://scripts/updater.gd").new()
	upd.waits = [1.0]
	g.add_child(upd)
	if upd._http: upd._http.cancel_request()
	ui = load(UI).new()
	ui.setup(g, m, upd)
	g.add_child(ui)
	m.redraw()
	await frames(2)


## Everything on the page lies inside the window, the answers under the words, and no words are cut off.
func tidy_page(what: String) -> void:
	await frames(3)
	var win := Rect2(Vector2.ZERO, g.get_viewport().get_visible_rect().size)
	var wrong: Array = []
	var rects: Array = []
	for id in m._parts:
		var c: Control = m._parts[id]
		if not c.is_visible_in_tree(): continue
		var r := c.get_global_rect()
		if not win.encloses(r): wrong.append([id, r])
		if c is BaseButton and not c.cut.is_empty(): wrong.append([id, "cut", c.cut])
		if (id as String).begins_with("say_") or (id as String).begins_with("upd_"): rects.append([id, r])
	if m._parts.has("dialog_text") and not m.dialog.is_empty():
		var l: Label = m._parts.dialog_text
		var low := l.get_global_rect().position.y + l.get_line_count() * l.get_line_height()
		for r in rects: if (r[0] as String).begins_with("say_") and r[1].position.y < low: wrong.append([r[0], "over the words", low])
	if ui._box != null and ui._box.is_visible_in_tree():
		var b: Rect2 = ui._box.get_global_rect()
		for id in ui._lines():
			var c: Control = m._parts[id]
			if c.is_visible_in_tree() and c.get_global_rect().intersects(b): wrong.append([id, "under the panel"])
		for c: Control in ui._box.get_children():
			if c is Label and c.autowrap_mode == TextServer.AUTOWRAP_OFF and c.get_theme_font("font").get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x > c.size.x + 2.0: wrong.append([c.text, "too long"])
			if c is Label and c.autowrap_mode != TextServer.AUTOWRAP_OFF:
				for r in rects: if c.get_global_rect().position.y + c.get_line_count() * c.get_line_height() > r[1].position.y: wrong.append([c.text, "on the buttons"])
		if m._parts.has("version") and b.intersects(m._parts.version.get_global_rect()): wrong.append("on the version")
	ok(wrong.is_empty(), "%s at %s: in its place %s" % [what, win.size, wrong])


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--shots="): out = a.substr(8)
		if a.begins_with("--break="):
			var was: String = load(UI).source_code
			spoilt = GDScript.new()
			spoilt.source_code = was.replace(BREAKS[a.substr(8)][0], BREAKS[a.substr(8)][1])
			if spoilt.source_code == was or spoilt.reload() != OK: print("the break did not take"); quit(3); return
			spoilt.take_over_path(UI)
	AudioServer.set_bus_mute(0, true)
	if out != "": root.set_flag(Window.FLAG_NO_FOCUS, true); root.position = Vector2i(-4000, 100)
	data.resize(12 << 20)
	var r := RandomNumberGenerator.new(); r.seed = 3
	for i in data.size() / 4: data.encode_u32(i * 4, r.randi())
	var h := HashingContext.new(); h.start(HashingContext.HASH_SHA256); h.update(data); sha = h.finish().hex_encode()
	port = 20000 + OS.get_process_id() % 20000
	while srv.listen(port, "127.0.0.1") != OK: port += 1
	DirAccess.make_dir_recursive_absolute(DIR)
	var d := SaveGame.fresh()
	d.place = {"x": -1806.1, "y": 6.0, "z": 143.7, "yaw": 0.0, "name": "Rochester"}
	SaveGame.save_data(d)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var s := GDScript.new(); s.source_code = GAME; s.reload(); g.set_script(s)
	root.size = Vector2i(1600, 900)      # before the game: a new size draws the menu again and hid a fault on its first page
	await frames(3)
	root.add_child(g)
	if out != "": root.position = Vector2i(-4000, 100)
	await frames(5)
	m = g.menus
	ok(m.updates != null and m.updates.get_script() == load(UI) and g.get_children().any(func(n: Node) -> bool: return n.get_script() == load("res://scripts/updater.gd")), "main.gd makes the updater and its questions")
	if out == "" and not "--play" in args: await _first_page()
	m.updates.upd.queue_free(); m.updates.small.queue_free(); m.updates.queue_free()
	await frames(2)
	await fresh()
	if out != "": await _pictures()
	elif "--play" in args: await _play()
	else: await _menu()
	ok(ended, "the test came to its end")
	for f in DirAccess.get_files_at(DIR): DirAccess.remove_absolute(DIR + "/" + f)
	OS.set_restart_on_exit(false)
	print("RESULT %d passed, %d failed" % [good, bad])
	quit(1 if bad else 0)

var spoilt: GDScript
var ended := false


## The page the game starts with, never left and never drawn again: on 1 January the panel was missing there, because the page
## had been built before the updater was made.
func _first_page() -> void:
	ui = m.updates
	upd = ui.upd
	upd.waits = [1.0]
	tell()
	ok(await until(func() -> bool: return asks("Update available"), 5.0), "first page: it asks")
	await wait(400); await key(KEY_ESCAPE); await wait(700)
	ok(m.screen == "start" and m._parts.has("upd_0") and m._parts.upd_0.is_visible_in_tree() and m._parts.upd_0.d.text == "Update available", "first page: after Later the button stands there")
	await key(KEY_RIGHT); ok(focus() == "upd_0", "first page: Right goes to it")
	upd.start(); await until(func() -> bool: return upd._have > 1 << 20); await wait(700)
	ok(ui._bar != null and is_instance_valid(ui._bar) and ui._bar.is_visible_in_tree() and m._parts.has("upd_0") and m._parts.upd_0.d.text == "Cancel", "first page: the bar and Cancel")
	await tidy_page("the first page")
	upd.cancel(); await frames(3)
	asked = 0
	conns.clear()


# ---------- on the start menu ----------

func _menu() -> void:
	# words
	var U: GDScript = load(UI)
	ok(U.plain("  One\n\ttwo\u0007 \u202eevil\u202c\u200b  three ") == "One two evil three", "notes: one line, no hidden signs: " + U.plain("  One\n\ttwo\u0007 \u202eevil\u202c\u200b  three "))
	ok(U.plain("[b]100%[/b] %s %d") == "[b]100%[/b] %s %d", "notes: marks stay marks")
	var far: String = U.plain("word ".repeat(5000)); ok(far.length() <= 420 and far.ends_with("…"), "notes: never longer than 420 letters (%d)" % far.length())
	for v in [null, 5, [1], {"a": 1}, true]: ok(U.plain(v) == "", "notes that are %s: none" % [v])
	for v in [[3, "a few seconds left"], [41, "about 50 seconds left"], [70, "about a minute left"], [200, "about 3 minutes left"], [4000, "about an hour left"], [9000, "about 3 hours left"], [1e9, "more than a day left"]]: ok(U.time_left(v[0]) == v[1], "%s s: %s" % [v[0], U.time_left(v[0])])
	# a line that jumps between 2 and 8 MB a second, 900 MB: the time shown goes down steadily
	upd.state = "loading"; upd._size = 900 << 20; upd._have = 0
	var r := RandomNumberGenerator.new(); r.seed = 5
	var jump := 0.0; var off := 0.0; var before := -1.0
	for i in 200:
		ui._measure(i * 500)
		upd._have += int(r.randf_range(1.0, 4.0) * 1048576.0)
		if i > 30:
			if before >= 0.0: jump = maxf(jump, absf(ui._left - before))
			off = maxf(off, absf(ui._left / ((upd._size - upd._have) / (5.0 * 1048576.0)) - 1.0))
		before = ui._left
	ok(jump < 6.0 and off < 0.3, "the time left is steady: steps of at most %.1f s, at most %.0f%% wrong" % [jump, off * 100.0])
	await fresh()

	# when it asks
	m.show_screen("settings"); tell(); await wait(900)
	ok(m.dialog.is_empty() and upd.state == "offer", "not over another screen")
	m.back(); m.ask("Another question", "?", [["Yes", Callable()]]); await wait(900)
	ok(asks("Another question"), "not over another question")
	m.close_dialog(); g.waiting_spawn = true; await wait(900); ok(m.dialog.is_empty(), "not while a place loads"); g.waiting_spawn = false
	g.load_screen.visible = true; await wait(300); ok(m.dialog.is_empty(), "not over the loading screen"); g.load_screen.visible = false
	g.playing = true; await wait(300); ok(m.dialog.is_empty(), "not while a game runs"); g.playing = false
	for i in 4: await key(KEY_DOWN); await wait(150)
	ok(m.dialog.is_empty(), "not in the middle of somebody choosing")
	var before_ask := focus()
	ok(await until(func() -> bool: return asks("Update available"), 3.0), "then it asks")
	ok("9.0.0" in m.dialog.text and "12 MB" in m.dialog.text and "petrol" in m.dialog.text and m.dialog.buttons[0][0] == "Update now" and m.dialog.buttons[1][0] == "Later", "version, size, notes, answers: %s" % m.dialog.text.replace("\n", " / "))
	var e := InputEventKey.new(); e.keycode = KEY_ENTER; e.physical_keycode = KEY_ENTER; e.pressed = true; send(e); await frames(2)
	ok(asks("Update available") and upd.state == "offer", "a press in its first moment does not answer it")
	e = e.duplicate(); e.pressed = false; send(e)
	await wait(400)
	await key(KEY_ESCAPE)
	ok(m.dialog.is_empty() and m.screen == "start" and focus() == before_ask and asked == 0 and DirAccess.get_files_at(DIR).is_empty(), "Esc is Later: nothing fetched")
	await wait(1500)
	ok(m.dialog.is_empty(), "no second question in this session")
	m.show_screen("credits"); await frames(3); m.back(); await wait(900)
	ok(m.dialog.is_empty() and m._parts.has("upd_0") and m._parts.upd_0.d.text == "Update available", "nor after another screen; \"Update available\" stays")
	await tidy_page("Update available")
	# by keys: Right, Enter, Right, Enter
	await key(KEY_RIGHT); ok(focus() == "upd_0", "Right goes to it")
	await key(KEY_LEFT); ok(focus() != "upd_0" and focus() != "", "Left goes back")
	await key(KEY_RIGHT); await key(KEY_ENTER); ok(asks("Update available"), "Enter opens it again")
	await wait(400); await key(KEY_RIGHT); ok(focus() == "say_1", "Right: Later"); await key(KEY_ENTER); ok(m.dialog.is_empty() and asked == 0, "Later by key")
	# by gamepad: yes, then cancel
	await wait(600)
	if focus() != "upd_0": await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A); await wait(400); await pad(JOY_BUTTON_A)
	ok(upd.state == "loading" and m.dialog.is_empty(), "Update now by gamepad")
	await until(func() -> bool: return upd._have > 2 << 20)
	await wait(2600)
	ok(ui._bar != null and absf(ui._bar.part - float(upd._have) / data.size()) < 0.05 and ui._words[0].text.ends_with("%") and " of 12 MB" in ui._words[1].text and "a second" in ui._words[2].text and "left" in ui._words[2].text, "the bar: %s" % [ui._words.map(func(l: Label) -> String: return l.text)])
	await tidy_page("the bar")
	m.show_screen("settings"); await frames(5); m.back(); await frames(3)
	ok(ui._bar != null and is_instance_valid(ui._bar) and ui._bar.is_inside_tree(), "the bar is there again after another screen")
	if focus() != "upd_0": await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A); await frames(3)
	var part: int = upd._have
	ok(upd.state == "offer" and part > 2 << 20 and FileAccess.get_size(DIR + "/download.tmp") == part and m._parts.upd_0.d.text == "Update available", "Cancel keeps the part")
	# the next start of the game: it asks again, says how much is there
	await fresh(true); tell()
	ok(await until(func() -> bool: return asks("Update available"), 3.0), "asked again at the next start")
	ok(m.dialog.buttons[0][0] == "Carry on" and "already here" in m.dialog.text, "Carry on: %s" % m.dialog.text.get_slice("\n", 0))
	await wait(400)
	mode = "drop"; await click("say_0")
	ok(await until(func() -> bool: return upd.state == "lost"), "Carry on by mouse; the connection is lost")
	await frames(3); ok(ui._box.get_child(1).text == "CONNECTION LOST" and "%" in ui._words[0].text, "... and that is said"); await tidy_page("connection lost")
	mode = "good"; slow = 400000
	ok(await until(func() -> bool: return upd.state == "ready"), "it goes on by itself")
	ok(await until(func() -> bool: return asks("Update ready"), 3.0), "then: start again now?")
	ok(m.dialog.buttons[0][0] == "Restart now" and m.dialog.buttons[1][0] == "Later", "Restart now, Later")
	await wait(400); await key(KEY_ESCAPE); await wait(1200)
	ok(m.dialog.is_empty() and g.left == 0 and m._parts.upd_0.d.text == "Restart now" and FileAccess.file_exists(DIR + "/installed.cfg"), "Later: asked once, the button stays, the next start uses it")
	await tidy_page("ready")
	await click("upd_0")
	ok(g.left == 1 and OS.is_restart_on_exit_set(), "Restart now leaves by the game's own way out and comes back")
	ok("--headless" in U.arguments() and "--path" in U.arguments(), "with its arguments: %s" % [U.arguments()])
	OS.set_restart_on_exit(false)
	# what goes wrong
	await fresh(); mode = "404"; tell(); await until(func() -> bool: return asks("Update available"), 3.0); await wait(400); await key(KEY_ENTER)
	await until(func() -> bool: return upd.state == "failed"); await frames(3)
	ok(m._parts.upd_0.d.text == "Try again" and m._parts.upd_1.d.text == "Not now", "failed: Try again, Not now"); await tidy_page("failed")
	mode = "good"; await click("upd_0"); ok(await until(func() -> bool: return upd.state == "ready"), "Try again works")
	await fresh(); tell(); upd.room = func() -> int: return 1000
	await until(func() -> bool: return asks("Update available"), 3.0); await wait(400); await key(KEY_ENTER); await frames(3)
	ok(upd.state == "room" and ui._box.get_child(1).text == "NOT ENOUGH ROOM ON THE DISK" and "62 MB" in ui._box.get_child(2).text, "no room: %s" % ui._box.get_child(2).text); await tidy_page("no room")
	await click("upd_1"); await frames(2); ok(upd.state == "offer", "Not now puts it away")
	# odd latest.json on the screen
	for odd in [{"notes": null}, {"notes": [1, 2]}, {"size": null}, {"size": "big"}, {"size": -3, "notes": {"a": 1}}, {"notes": ""}]:
		await fresh(); tell(odd); ui._press_ms = -10000
		ok(await until(func() -> bool: return asks("Update available"), 3.0) and not "null" in m.dialog.text and not "-" in m.dialog.text, "%s: %s" % [odd, m.dialog.get("text", "").replace("\n", " / ")])
	# sizes: small window, large window, the largest words
	for size in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]:
		for big in [0, 3]:
			root.size = size
			Settings.set_value("gameplay", "big_text", big)
			m.Rows.PlaySettings.big_text = big
			g.play_settings._fit_text(); m.Rows.Look.text_k = m.Rows.PlaySettings.MENU_TEXT_K[big]
			await fresh(); tell({"notes": "A long note about walking, swimming and airports. ".repeat(20), "version": "123.456.789"})
			await until(func() -> bool: return asks("Update available"), 3.0)
			await tidy_page("the offer with long notes, text size %d" % big)
			m.close_dialog(); await tidy_page("the entry, text size %d" % big)
			slow = 20000; upd.start(); await wait(2700); await tidy_page("the bar, text size %d" % big); slow = 400000; upd.cancel()
			for st in ["failed", "room", "ready"]: upd._to(st); ui.told = true; await tidy_page("%s, text size %d" % [st, big])
	ended = true


# ---------- with a game running ----------

func _play() -> void:
	tell(); await until(func() -> bool: return asks("Update available"), 3.0); await wait(400)
	slow = 4000; await key(KEY_ENTER); ok(upd.state == "loading", "begun on the menu")
	m.start_at(4)
	await frames(10); ok(g.load_screen.is_visible_in_tree() and m.dialog.is_empty(), "a place loads")
	ok(await until(func() -> bool: return not g.waiting_spawn, 200.0), "the game is on")
	await wait(1500)
	var from: int = upd._have
	var health: Control = load("res://scripts/player_health.gd").Bar.new()       # its place, whether or not this game shows it now
	g.hud.add_child(health); health.visible = true
	ok(ui.small.is_visible_in_tree() and ui.small.left.text.begins_with("Update ") and ui.small.left.text.ends_with("%"), "the small bar: %s, %s" % [ui.small.left.text, ui.small.right.text])
	for size in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]:
		for big in [0, 3]:
			root.size = size
			m.Rows.PlaySettings.big_text = big; g.play_settings._fit_text()
			await frames(20); _clear_of_hud("text size %d" % big)
	m.Rows.PlaySettings.big_text = 0; root.size = Vector2i(1600, 900); g.play_settings._fit_text(); await frames(5)
	g._on_scene_started("x"); await frames(3); ok(not ui.small.is_visible_in_tree(), "not in a scene"); g._on_scene_finished("x", false); await frames(3)
	await key(KEY_ESCAPE); await frames(5)
	ok(m.screen == "pause" and not ui.small.is_visible_in_tree() and m._parts.has("upd_0") and m._parts.upd_0.d.text == "Cancel", "Pause has the panel"); await tidy_page("pause")
	var was: int = upd._have
	await wait(1000); ok(upd._have > was and was >= from, "the download goes on during the pause")
	await key(KEY_ESCAPE); await frames(5); ok(m.screen == "" and ui.small.is_visible_in_tree(), "and back")
	slow = 400000
	ok(await until(func() -> bool: return upd.state == "ready", 60.0), "ready while playing")
	await wait(1500)
	ok(m.screen == "" and m.dialog.is_empty() and g.playing and not paused and ui.small.is_visible_in_tree() and "ready" in ui.small.left.text, "no question over the game, only: %s" % ui.small.left.text)
	_clear_of_hud("the notice")
	ui._notice = 0.1; await wait(400); ok(not ui.small.visible, "... which goes away")
	await key(KEY_ESCAPE); await frames(5)
	ok(m._parts.upd_0.d.text == "Restart now", "Pause offers Restart now")
	await key(KEY_RIGHT); await key(KEY_ENTER); await frames(3)
	ok(m.dialog.get("title", "") in ["Save before you go?", "Leave without saving?"] and g.left == 0, "it asks about saving first: %s" % m.dialog.get("title", ""))
	await key(KEY_ESCAPE); await frames(3); ok(g.left == 0 and not OS.is_restart_on_exit_set() and m.screen == "pause", "Esc: nothing is left")
	await key(KEY_RIGHT) if focus() != "upd_0" else await frames(1)
	await key(KEY_ENTER); await frames(3)
	var save := SaveGame.load_data()
	await key(KEY_ENTER); await frames(3)
	ok(g.left == 1 and OS.is_restart_on_exit_set() and str(SaveGame.load_data().place.name) != "" and SaveGame.load_data().saved_at != save.saved_at, "Save and leave: saved, and starts again")
	OS.set_restart_on_exit(false)
	# without an answer, back on the start menu
	g._quit_to_menu()
	ok(await until(func() -> bool: return asks("Update ready"), 5.0), "the question waits for the start menu")
	ended = true


## The small bar lies inside the window and over nothing else of the gauges that is to be seen.
func _clear_of_hud(what: String) -> void:
	var b: Rect2 = ui.small.get_global_rect()
	var on: Array = []
	if not Rect2(Vector2.ZERO, g.get_viewport().get_visible_rect().size).encloses(b): on.append("outside")
	for c: Control in g.hud.find_children("", "Control", true, false):
		if c == ui.small or ui.small.is_ancestor_of(c) or not c.is_visible_in_tree() or c.get_child_count() > 0 and not c is PanelContainer: continue
		if c.size.x > b.size.x * 3.0 and c.size.y > b.size.y * 3.0: continue      # covers the window: draws where it likes
		if c is Label and c.text == "" : continue
		if c.get_global_rect().intersects(b): on.append([c.name, c.get_class(), c.get_global_rect()])
	ok(ui.small.is_visible_in_tree() and on.is_empty(), "the small bar at %s, %s: clear of the other gauges %s" % [g.get_viewport().get_visible_rect().size, what, on])


# ---------- pictures ----------

func shot(name: String) -> void:
	await frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out + "/" + name + ".jpg", 0.92)
	print("SHOT ", name)


func _pictures() -> void:
	slow = 15000
	await until(func() -> bool: return m.view.ready_now, 100.0); await wait(2500)
	tell({"notes": "Swimming, the airports and better ground. The radio no longer stops when you leave the car, and the petrol gauge can be read at night."}); await until(func() -> bool: return asks("Update available"), 4.0); await shot("1_offer")
	upd.start(); m.close_dialog(); await wait(5000); await shot("2_bar_on_the_menu")
	slow = 1500; m.start_at(4); await until(func() -> bool: return not g.waiting_spawn, 200.0); await wait(3000); await shot("3_bar_in_play")
	g._pause(); await shot("4_pause")
	g._quit_to_menu(); slow = 900000; await until(func() -> bool: return asks("Update ready"), 30.0); await shot("5_restart")
	root.size = Vector2i(1280, 720); m.Rows.Look.text_k = 1.25; await fresh(); slow = 15000; tell({"notes": "A long note about walking, swimming and airports. ".repeat(20)}); await until(func() -> bool: return asks("Update available"), 4.0); await shot("6_offer_1280_largest")
	ended = true
