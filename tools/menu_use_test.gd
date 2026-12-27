extends SceneTree
## The menu as a hand uses it: every key, button and click goes through Input, as from a real keyboard, mouse or gamepad
## (menu_test.gd gives them to the window only, so the game behind the menu never sees them). Headless, with its own APPDATA:
##   godot --headless --path . --script res://tools/menu_use_test.gd
## The click, key or button that goes on with the game does nothing in the game; a way back for the mouse on every screen;
## leaving asks whenever something was played since the save; a key that is waited for; the focus of a new pause; the
## colours while paused; a double click; where the places start; a slider for every sound bus; the picture at the start.

const SaveGame = preload("res://scripts/savegame.gd")
const Settings = preload("res://scripts/settings.gd")
const Controls = preload("res://scripts/controls.gd")
const PlaceShots = preload("res://tools/place_shots.gd")
const GAME := "extends \"res://scripts/main.gd\"\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\n"

var g: Node3D
var m: CanvasLayer
var good := 0
var bad := 0
var shots := 0
var punched := false
var jumped := false
var moved_car := false            # got into or out of the car


func _initialize() -> void:
	_run.call_deferred()


func ok(what: bool, name: String) -> void:
	if what: good += 1
	else:
		bad += 1
		print("FAIL ", name, "   [screen=", m.screen, " focus=", name_of(), "]")


func name_of() -> String:
	var f = m.focused()
	return String(f.name) if f != null else "(none)"


func frames(n: int) -> void:
	for i in n: await process_frame


func ticks(n: int) -> void:
	for i in n: await physics_frame


func send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func key_event(k: int, down: bool, echo := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	e.echo = echo
	return e


func pad_event(b: int, down: bool) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	e.pressure = 1.0 if down else 0.0
	return e


func mouse_event(at: Vector2, down: bool, double := false) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = at
	e.global_position = at
	e.pressed = down
	e.double_click = double
	return e


func key(k: int) -> void:
	send(key_event(k, true))
	await frames(1)
	send(key_event(k, false))
	await frames(2)


func at_of(id: String, part := Vector2(0.3, 0.5)) -> Vector2:
	var c: Control = m._parts[id]
	return (c.global_position + c.size * part) * root.content_scale_factor


func point(at: Vector2) -> void:
	for d in [Vector2(-7, -3), Vector2.ZERO]:
		var mv := InputEventMouseMotion.new()
		mv.position = at + d
		mv.global_position = at + d
		mv.relative = Vector2(7, 3)
		mv.velocity = Vector2(300, 100)
		send(mv)
		await process_frame


func click(id: String, part := Vector2(0.3, 0.5)) -> void:
	if not m._parts.has(id):
		ok(false, "nothing called %s to click on" % id)
		return
	var at := at_of(id, part)
	await point(at)
	send(mouse_event(at, true))
	await frames(2)
	send(mouse_event(at, false))
	await frames(2)


func loaded(what: String) -> void:
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 200000: await process_frame
	ok(not g.waiting_spawn, "%s loaded in %d ms" % [what, Time.get_ticks_msec() - t0])
	await frames(10)


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var d := SaveGame.fresh()
	d.place = {"x": -281.8, "y": 6.0, "z": 598.5, "yaw": 0.0, "name": "Chatham"}
	SaveGame.save_data(d)
	Settings.cfg().clear()
	Settings._upgrade(false)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var s := GDScript.new()
	s.source_code = GAME
	s.reload()
	g.set_script(s)
	root.add_child(g)
	root.size = Vector2i(1600, 900)
	m = g.menus
	await frames(6)
	await _ways_back()
	await _waiting_key()
	_sound_rows()
	_picture()
	await _behind()
	await _double()
	await _place(2)
	await _resume_on_foot()
	await _pausing()
	await _saves()
	await _place(5)
	print("MENU USE TEST: %d checks, %d FAILED" % [good + bad, bad])
	quit(1 if bad > 0 else 0)


# ---------- the screens ----------

func _ways_back() -> void:
	for t in [["start", "free", "car"], ["car", "next", "place"], ["start", "story", "story"], ["start", "settings", "settings"], ["start", "credits", "credits"]]:
		m.open_start()
		if t[0] != "start": m.show_screen(t[0])
		await frames(2)
		await click(t[1])
		ok(m.screen == t[2], "a click opens " + t[2])
		await _pass(0.6)
		await click("done")
		ok(m.screen == t[0], "a click on Back leaves %s for %s" % [t[2], t[0]])
		await _pass(0.6)
	# from the rows of the settings too, where Esc goes to the tabs first
	m.open_start()
	m.show_screen("settings")
	await frames(2)
	await click("row_3")
	await click("done")
	ok(m.screen == "start", "Back leaves the settings from a row at once")


## So long that two clicks are not a double click any more.
func _pass(secs: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0: await process_frame


func _row_of(id: String) -> int:
	for i in m._rows.size():
		if m._rows[i].id == id: return i
	return -1


func _waiting_key() -> void:
	for t in ["tab", "row", "nothing"]:
		m.open_start()
		m.show_screen("settings")
		await click("tab_%d" % m.Rows.TABS.find("Controls"))
		var r := _row_of("accelerate")
		m._parts["row_%d" % r].grab_focus()
		await frames(3)
		await click("row_%d" % r)
		ok(m.rebinding == "accelerate", "a click on a key's row waits for a key")
		if t == "tab": await click("tab_1")
		elif t == "row": await click("row_%d" % _row_of("deadzone"), Vector2(0.2, 0.5))
		else:
			await point(Vector2(300, 700))
			send(mouse_event(Vector2(300, 700), true))
			await frames(1)
			send(mouse_event(Vector2(300, 700), false))
			await frames(2)
		ok(m.rebinding == "", "a click on %s ends the waiting" % t)
		if t != "tab": ok(m._parts["row_%d" % r].d.value == "W", "and the row says its key again")
		await key(KEY_O)
		ok(Controls.key_name("accelerate") == "W", "and the next key is not taken (%s)" % Controls.key_name("accelerate"))
	# another key's row: that one waits then, and only that one
	m.open_start()
	m.show_screen("settings")
	await click("tab_%d" % m.Rows.TABS.find("Controls"))
	var a := _row_of("accelerate")
	m._parts["row_%d" % a].grab_focus()
	await frames(3)
	await click("row_%d" % a)
	await click("row_%d" % (a + 1))
	ok(m.rebinding == "brake" and m._parts["row_%d" % a].d.value == "W", "a click on another key waits for that one only")
	await key(KEY_ESCAPE)
	Controls.reset_defaults()


## A slider for every bus of settings.gd, whichever they are.
func _sound_rows() -> void:
	var rows: Array = m.Rows.rows("Sound", g, m)
	var names := {}
	for r in rows: names[r.id] = r
	for b in ["Master"] + Settings.BUSES:
		ok(names.has(b) and names[b].type == "slider" and is_equal_approx(names[b].def, float(Settings.DEFAULTS.sound[b])) and String(names[b].help) != "", "a slider for the sound bus " + b)
		if not names.has(b): continue
		names[b].set.call(0.35)
		ok(is_equal_approx(float(Settings.get_value("sound", b)), 0.35) and absf(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(b))) - 0.35) < 0.005, "and it sets it: " + b)
		names[b].set.call(names[b].def)
	ok(not names.has("Places") or names.Places.text == "Places", "Places is called Places")
	print("SOUND ROWS ", rows.map(func(r) -> String: return r.text))


## The look the owner chose: the river is dark, with no light of its own.
func _picture() -> void:
	var im: Image = (m.picture(m.STILL) as Texture2D).get_image()
	if im.is_compressed(): im.decompress()
	var sum := 0.0
	var n := 0
	for x in range(int(im.get_width() * 0.14), int(im.get_width() * 0.30), 4):
		for y in range(int(im.get_height() * 0.80), int(im.get_height() * 0.98), 4):
			sum += im.get_pixel(x, y).get_luminance()
			n += 1
	ok(sum / n < 0.03, "the river in the still picture is dark (%.3f)" % (sum / n))
	var was: int = g.water.layers
	m.view._light_up()
	ok(g.water.layers == was, "the river gets no light of its own")
	for l in m.view._lights: l.queue_free()
	m.view._lights.clear()


## Behind the start menu there is always something: the town may only go undrawn while the still picture hides it.
func _behind() -> void:
	m.open_start()
	await frames(2)
	ok(root.disable_3d, "the town is not drawn while the still picture hides it")
	m.back_still.modulate.a = 0.0
	m.view.ready_now = false          # one more house is being made
	await frames(2)
	ok(not root.disable_3d, "the town stays when the still picture has gone and a house is made")
	m.open_start()


func _double() -> void:
	m.open_start()
	m.show_screen("car")
	await frames(4)
	var at := at_of("next")
	await point(at)
	for again in [false, true]:
		send(mouse_event(at, true, again))
		await frames(1)
		send(mouse_event(at, false))
		await frames(3)
	ok(m.screen == "place" and not g.playing, "a double click on Choose a place stops at the places")
	await _pass(0.6)
	m.open_start()


# ---------- in the game ----------

## Start there from the card, and look where the car stands.
func _place(i: int) -> void:
	m.open_start()
	m.show_screen("place")
	await _pass(0.6)
	await click("place_%d" % i)
	ok(g.playing and m.screen == "", "a click on the card starts there")
	await loaded(g.SPOTS[i][0])
	await ticks(60)
	var v: Array = PlaceShots.VIEWS[g.SPOTS[i][0]]
	var c := Vector2(g.car.global_position.x, g.car.global_position.z)
	var to := Vector2(v[3], v[4]) - c
	ok(to.length() < 80.0, "%s: beside what its picture shows (%.0f m)" % [g.SPOTS[i][0], to.length()])
	var f: Vector3 = g.car.fwd()
	var off := rad_to_deg(absf(Vector2(f.x, f.z).angle_to(to)))
	ok(off < 40.0, "%s: facing it (%.0f degrees off)" % [g.SPOTS[i][0], off])
	var on: Dictionary = g.nearest_road(c, 2, true)
	ok(not on.is_empty() and on.d < 4.0, "%s: on the road (%s)" % [g.SPOTS[i][0], on.get("d", "none")])
	# nothing hard close by on any side, and a free way ahead
	var space := g.get_world_3d().direct_space_state
	var least := 99.0
	var ahead := 99.0
	for k in 24:
		var dir := Vector3(f.x, 0, f.z).normalized().rotated(Vector3.UP, TAU * k / 24.0)
		var from: Vector3 = g.car.global_position + Vector3.UP * 1.2
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 30.0, g.Layers.WORLD)
		q.exclude = [g.car.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.5: continue
		var far := from.distance_to(hit.position)
		least = minf(least, far)
		if k == 0: ahead = far
	print("PLACE %s car %s, %.0f m from the picture's middle, %.0f degrees off, nearest wall %.1f m, ahead %.1f m, road %s" % [g.SPOTS[i][0], g.car.global_position, to.length(), off, least, ahead, on.get("road", [0, 0, "-"])[2]])
	ok(least > 4.0 and ahead > 12.0, "%s: no wall beside the car (%.1f m, ahead %.1f m)" % [g.SPOTS[i][0], least, ahead])


func _watch() -> void:
	shots = 0
	punched = false
	jumped = false
	moved_car = false


func _resume_on_foot() -> void:
	g.car_entry.start_on_foot(g.car.global_position + g.car.global_transform.basis.x * 2.5, 0.0)
	await ticks(60)
	g.weapons.shot.connect(func(who: Node, _a: Vector3, _b: Vector3) -> void: if who == g.player: shots += 1)
	physics_frame.connect(func() -> void:
		var f = g.melee._f[g.melee.player_id] if g.melee.player_id >= 0 else null
		if f != null and f.state == "punch": punched = true
		if g.player.velocity.y > 2.0: jumped = true
		if g.car_entry.driving(): moved_car = true)
	for t in [["mouse", ""], ["tap", ""], ["double", ""], ["enter", ""], ["space", ""], ["space held", ""], ["pad A", ""], ["pad B", ""], ["mouse", "pistol"], ["tap", "pistol"], ["mouse", "carbine"]]:
		await _one_resume(t[0], t[1])
	# in the car: the handbrake is on Space and A
	g.weapons.take_weapons()
	g.car_entry.start_in_car()
	await ticks(20)
	await key(KEY_ESCAPE)
	send(key_event(KEY_SPACE, true))
	await ticks(10)
	ok(m.screen == "" and not paused and not Input.is_action_pressed("handbrake"), "Space on Resume does not pull the handbrake")
	send(key_event(KEY_SPACE, false))
	await frames(3)
	send(key_event(KEY_SPACE, true))
	await ticks(3)
	ok(Input.is_action_pressed("handbrake"), "Space pulls it again when pressed anew")
	send(key_event(KEY_SPACE, false))
	# what was held down before goes on working
	send(key_event(KEY_W, true))
	await frames(2)
	await key(KEY_ESCAPE)
	await click("resume")
	await ticks(5)
	ok(Input.is_action_pressed("accelerate"), "a key held since before the pause still works")
	send(key_event(KEY_W, false))
	await frames(2)
	ok(Controls.key_name("jump") == "Space" and Controls.key_name("handbrake") == "Space", "every key is back where it was")


func _one_resume(how: String, gun: String) -> void:
	var what := "Resume by %s with %s" % [how, gun if gun != "" else "bare hands"]
	g.weapons.take_weapons()
	if gun != "":
		g.weapons.give_weapon(gun, 60)
		g.weapons.select_weapon(gun)
	g.wanted.clear()
	await ticks(50)
	await key(KEY_ESCAPE)
	ok(m.screen == "pause" and paused, what + ": paused first")
	await _pass(0.6)
	_watch()
	var up: InputEvent = null
	var down: InputEvent = null
	match how:
		"mouse", "tap", "double":
			var at := at_of("resume")
			await point(at)
			down = mouse_event(at, true)
			up = mouse_event(at, false)
		"enter":
			down = key_event(KEY_ENTER, true)
			up = key_event(KEY_ENTER, false)
		"space", "space held":
			down = key_event(KEY_SPACE, true)
			up = key_event(KEY_SPACE, false)
		"pad A":
			down = pad_event(JOY_BUTTON_A, true)
			up = pad_event(JOY_BUTTON_A, false)
		"pad B":
			down = pad_event(JOY_BUTTON_B, true)
			up = pad_event(JOY_BUTTON_B, false)
	if how == "tap":             # down and up before the game looks again
		Input.parse_input_event(down)
		Input.parse_input_event(up)
		Input.flush_buffered_events()
	else:
		send(down)
		await ticks(20)
		if how == "space held":
			for i in 20:
				send(key_event(KEY_SPACE, true, true))
				await ticks(2)
		send(up)
		if how == "double":
			await frames(1)
			send(mouse_event((down as InputEventMouseButton).position, true, true))
			await ticks(5)
			send(up.duplicate())
	await ticks(30)
	ok(m.screen == "" and not paused, what + ": the game goes on")
	ok(not punched and shots == 0 and not jumped and not moved_car and g.wanted.level == 0, "%s does nothing in the game (punched %s, shots %d, jumped %s, in the car %s, stars %d)" % [what, punched, shots, jumped, moved_car, g.wanted.level])
	# pressed anew it works
	_watch()
	if how in ["enter", "pad B"]: return
	send(down.duplicate())
	await ticks(4)
	send(up.duplicate())
	await ticks(20)
	if how.begins_with("space") or how == "pad A": ok(jumped, what + ": the next press jumps")
	elif gun == "": ok(punched, what + ": the next click punches")
	else: ok(shots > 0, what + ": the next click fires")


func _pausing() -> void:
	g.wanted.clear()
	m.Rows.PlaySettings.put("colours", 2, g)
	await frames(3)
	var ps = g.play_settings
	ok(ps._filter.visible, "the colours are helped while playing")
	await key(KEY_ESCAPE)
	ok(m.screen == "pause" and ps._filter.visible, "and while paused")
	ok(not g.hud.visible or not (g.hud.get_parent() as CanvasLayer).visible, "the gauges are put away as before")
	await click("settings")
	m._open_tab(m.Rows.TABS.find("Accessibility"))
	await frames(2)
	ok(m.screen == "settings" and ps._filter.visible, "and on the settings page")
	await _pass(0.6)
	await click("done")
	ok(m.screen == "pause", "Back leaves the settings for the pause")
	m.Rows.PlaySettings.put("colours", 0, g)
	await _pass(0.6)
	await click("resume")
	ok(m.screen == "" and (g.hud.get_parent() as CanvasLayer).visible, "the gauges are back")


## Leaving asks as soon as anything was played since the save, and not when nothing was.
func _saves() -> void:
	g.wanted.clear()
	await ticks(30)
	await key(KEY_ESCAPE)
	await click("save")
	await _pass(0.6)
	await click("menu")
	ok(m.screen == "start" and m.dialog.is_empty(), "saved and nothing played since: no question")
	await _pass(0.6)
	m._parts["continue"].grab_focus()
	await key(KEY_ENTER)
	await loaded("Continue")
	await _pass(1.5)
	await key(KEY_ESCAPE)
	ok(name_of() == "resume", "a new pause begins on Resume (%s)" % name_of())
	await click("menu")
	ok(m.dialog.has("title") and m.screen == "pause", "1.5 s of play after Continue: leaving asks")
	if m.screen != "pause": return
	await key(KEY_ESCAPE)
	await _pass(0.6)
	await click("save")
	await key(KEY_ESCAPE)
	await _pass(1.5)
	await key(KEY_ESCAPE)
	await click("exit")
	ok(m.dialog.has("title") and String(m.dialog.title) == "Save before you go?", "1.5 s of play after Save game: leaving asks")
	await key(KEY_ESCAPE)
	await _pass(0.6)
	await click("save")
	m.set_play_hour(3.0)
	await click("menu")
	ok(m.dialog.has("title"), "another time of day since the save: leaving asks")
	await key(KEY_ESCAPE)
	m.to_start()
	await frames(3)
