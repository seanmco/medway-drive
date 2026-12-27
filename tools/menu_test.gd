extends SceneTree
## Does the menu  work? Headless, with its own APPDATA:
##   godot --headless --path . --script res://tools/menu_test.gd -- [--fit]      (--fit: only the window sizes)
## Keys, gamepad and mouse are pushed as real input events; the last lines say how many checks failed.

const SaveGame = preload("res://scripts/savegame.gd")
const Settings = preload("res://scripts/settings.gd")
const Controls = preload("res://scripts/controls.gd")
var g: Node3D
var m: CanvasLayer
var bad := 0
var good := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(what: bool, name: String) -> void:
	if what: good += 1
	else:
		bad += 1
		printerr("FAIL ", name, "   screen=", m.screen, " focus=", name_of())


func name_of() -> String:
	var f = m.focused()
	return String(f.name) if f != null else "(none)"


func key(k: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		root.push_input(e)
	await process_frame
	await process_frame


func pad(b: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		e.pressure = 1.0 if down else 0.0
		root.push_input(e)
	await process_frame
	await process_frame


func click(id: String, part := Vector2(0.5, 0.5)) -> void:
	var c: Control = m._parts[id]
	var at := c.global_position + c.size * part
	c.set_meta("test_hover", true)
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	root.push_input(mv)
	await process_frame
	var over := root.gui_get_hovered_control()
	if over != c: printerr("   over ", id, " is ", over, " ", over.get_path() if over != null else "", " at ", at, " window ", root.get_visible_rect().size)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		root.push_input(e)
	await process_frame
	await process_frame


## Everything that can be chosen can be reached with the arrows from what has the focus.
func reach(where: String) -> void:
	var seen := {m.focused(): true}
	var todo := [m.focused()]
	while not todo.is_empty():
		var c: Control = todo.pop_back()
		for side in 4:
			var n: Control = c.find_valid_focus_neighbor(side)
			if n != null and not seen.has(n) and n is BaseButton:
				seen[n] = true
				todo.append(n)
	for id in m._parts:
		var c = m._parts[id]
		if c is BaseButton and c.is_visible_in_tree() and c.focus_mode == Control.FOCUS_ALL:
			ok(seen.has(c) or c.kind == "thumb", "%s: %s cannot be reached by the arrows" % [where, id])


func fits(where: String) -> void:
	for i in 3:
		await process_frame
	var all := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.5)
	var inside_scroll := func(c: Node) -> bool:
		var p := c.get_parent()
		while p != null:
			if p is ScrollContainer or p is RichTextLabel: return true
			p = p.get_parent()
		return false
	for c in m.page.find_children("", "Control", true, false):
		if not c.is_visible_in_tree() or c is ScrollBar: continue
		var r: Rect2 = c.get_global_rect()
		if c is Label:
			if c.autowrap_mode == TextServer.AUTOWRAP_OFF:
				ok(c.get_minimum_size().x <= c.size.x + 1.0 or c.size.x < 1.0, "%s: text too wide: %s" % [where, c.text])
			else:
				ok(c.get_line_count() * c.get_line_height() <= c.size.y + 2.0, "%s: text too tall: %s" % [where, c.text.left(30)])
		if c is BaseButton: ok(c.cut.is_empty(), "%s: cut off: %s" % [where, c.cut])
		if not inside_scroll.call(c): ok(all.encloses(r), "%s: outside the window: %s %s" % [where, c.name, r])
	# no two things to choose on top of each other
	var items: Array = m.page.find_children("", "BaseButton", true, false).filter(func(c) -> bool: return c.is_visible_in_tree() and not inside_scroll.call(c))
	for i in items.size():
		for j in range(i + 1, items.size()):
			ok(not items[i].get_global_rect().grow(-1).intersects(items[j].get_global_rect().grow(-1)), "%s: %s over %s" % [where, items[i].name, items[j].name])


func _run() -> void:
	var d := SaveGame.fresh()
	d.place.name = "Hoo St Werburgh"
	d.money = 1234567
	SaveGame.save_data(d)
	Settings.save_slot(2, Settings.new_save())
	Settings.cfg().clear()                # start from a new player's settings
	Settings._upgrade(false)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	m = g.menus
	for i in 5: await process_frame
	if "--big" in OS.get_cmdline_user_args():          # everything must fit with the largest text too
		m.Rows.PlaySettings.put("big_text", 3, g)
		m.Rows.apply(g)
	for sz in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(3840, 2160), Vector2i(3440, 1440), Vector2i(1280, 1024)]:
		root.size = sz
		for i in 3: await process_frame
		var w := "%dx%d" % [sz.x, sz.y]
		ok((Vector2(m._size) * root.content_scale_factor - Vector2(sz)).length() < 3.0, w + ": the window took the size " + str(m._size))
		printerr("SIZE ", w, "  ", Time.get_ticks_msec(), " ms, frame ", Engine.get_process_frames())
		m.open_start()
		await fits(w + " start")
		reach(w + " start")
		m.show_screen("car")
		for k in m.Cars.styles():
			m._choose_car(k)
			await process_frame
			for id in ["car_name", "car_class"]:
				ok(m._parts[id].get_minimum_size().x <= m._parts[id].size.x, w + " car name " + k)
		await fits(w + " car")
		reach(w + " car")
		m.show_screen("place")
		for i in 9:
			m._parts["place_%d" % i].grab_focus()
			await process_frame
		await fits(w + " place")
		reach(w + " place")
		m.open_start()
		m.show_screen("story")
		await fits(w + " story")
		reach(w + " story")
		m.open_start()
		m.show_screen("settings")
		for t in m.Rows.TABS.size():
			m._open_tab(t)
			await fits(w + " settings %d" % t)
			if m.Rows.TABS[t] == "Display":
				ok((m._parts.rows as Control).get_global_rect().grow(1).encloses(m._parts["row_%d" % (m._rows.size() - 1)].get_global_rect()), w + ": Display shows Back to standard without scrolling")
			for r in m._rows.size():
				if m._rows[r].type == "head": continue
				m._parts["row_%d" % r].grab_focus()
				await process_frame
				var h: Label = m._parts.help
				ok(h.get_line_count() * h.get_line_height() <= h.size.y, "%s help of %s" % [w, m._rows[r].text])
				var row: Rect2 = m._parts["row_%d" % r].get_global_rect()
				ok((m._parts.rows as Control).get_global_rect().grow(2).encloses(row), "%s: row %s not scrolled into view" % [w, m._rows[r].text])
			reach(w + " settings %d" % t)
			m._parts["tab_%d" % t].grab_focus()
		m.open_start()
		m.show_screen("credits")
		await fits(w + " credits")
		m.open_start()
		m._ask_save("Exit game", func() -> void: pass)
		await fits(w + " question")
		m.close_dialog()
	print("FIT done: %d good, %d bad" % [good, bad])
	root.size = Vector2i(1600, 900)
	await process_frame
	if not "--fit" in OS.get_cmdline_user_args():
		await _keys()
		await _play()
	print("MENU TEST: %d checks, %d FAILED" % [good + bad, bad])
	quit(1 if bad > 0 else 0)


func _keys() -> void:
	m._focus_of.clear()
	m.open_start()
	ok(name_of() == "continue", "start: Continue has the focus")
	await key(KEY_DOWN)
	ok(name_of() == "free", "down to Free roam")
	await key(KEY_UP); await key(KEY_UP)
	ok(name_of() == "exit", "up from the top goes to the last")
	await key(KEY_DOWN); await key(KEY_DOWN)
	await key(KEY_ENTER)
	ok(m.screen == "car" and name_of() == "thumb_" + m._style, "Enter opens the cars on the car in use")
	var was: String = m._style
	await key(KEY_RIGHT)
	ok(m._style != was, "right changes the car")
	await key(KEY_UP)
	ok(name_of().begins_with("paint_"), "up to the colours")
	await key(KEY_RIGHT)
	ok(m._paint == 1, "right changes the colour")
	await key(KEY_DOWN)
	ok(name_of() == "thumb_" + m._style, "down to the car again")
	var chosen: String = m._style
	await key(KEY_ENTER)
	ok(m.screen == "place", "Enter goes on to the places")
	ok(String(Settings.get_value("car", "style")) == chosen and g.car.style == chosen, "the car is kept and is the player's")
	await key(KEY_RIGHT); await key(KEY_DOWN)
	ok(name_of() == "place_4", "arrows move over the cards")
	await key(KEY_ESCAPE)
	ok(m.screen == "car", "Esc one step back")
	await key(KEY_ESCAPE)
	ok(m.screen == "start" and name_of() == "free", "Esc to the start, on Free roam")
	await key(KEY_ESCAPE)
	ok(m.screen == "start", "Esc does nothing at the start")
	# gamepad
	await pad(JOY_BUTTON_DPAD_DOWN); await pad(JOY_BUTTON_DPAD_DOWN)
	ok(name_of() == "settings" and m.by_pad, "gamepad down to Settings")
	await pad(JOY_BUTTON_A)
	ok(m.screen == "settings" and name_of() == "tab_0", "A opens the settings")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	ok(m._tab == 1, "RB: next tab")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	ok(name_of() == "row_0", "right into the rows")
	var vol := float(Settings.get_value("sound", "Master"))
	await pad(JOY_BUTTON_DPAD_LEFT)
	ok(is_equal_approx(float(Settings.get_value("sound", "Master")), vol - 0.05), "left turns the sound down")
	await pad(JOY_BUTTON_B)
	ok(m.screen == "settings" and name_of() == "tab_1", "B back to the tabs")
	await pad(JOY_BUTTON_B)
	ok(m.screen == "start" and name_of() == "settings", "B back to the start")
	# mouse
	await click("settings")
	ok(m.screen == "settings", "click on Settings")
	await click("tab_2")
	ok(m._tab == 2, "click on a tab")
	await click("row_4", Vector2(0.97, 0.5))
	ok(int(m._rows[4].get.call()) == 0, "click turns Blood off")
	await click("row_3", Vector2(0.75, 0.5))
	var part := float(Settings.get_value("world", "pedestrians"))
	ok(part < 0.7, "click on a slider sets it (%.2f)" % part)
	await click("row_1", Vector2(0.72, 0.5))
	ok(int(m._rows[1].get.call()) == 3 or int(m._rows[1].get.call()) == 1, "click on a choice's arrow")
	await key(KEY_ESCAPE)
	# keys: a new one, and one that is taken
	await click("tab_%d" % m.Rows.TABS.find("Controls"))
	for r in m._rows.size():
		if m._rows[r].id == "accelerate": m._parts["row_%d" % r].grab_focus()
	await key(KEY_ENTER)
	ok(m.rebinding == "accelerate", "Enter waits for a key")
	await key(KEY_ESCAPE)
	ok(m.rebinding == "" and Controls.key_name("accelerate") == "W" and m.screen == "settings", "Esc keeps the old key")
	await key(KEY_ENTER)
	await key(KEY_H)
	ok(m.dialog.has("text") and String(m.dialog.text).contains("Horn") and Controls.key_name("accelerate") == "W", "a key in use is asked about first")
	await key(KEY_LEFT)
	await key(KEY_ENTER)
	ok(Controls.key_name("accelerate") == "H" and Controls.key_name("horn") == "-", "H now accelerates and no longer hoots")
	m._reset_tab()
	await process_frame
	ok(name_of() == "say_1", "a question starts on the harmless answer")
	await key(KEY_LEFT)
	await key(KEY_ENTER)
	ok(Controls.key_name("accelerate") == "W" and Controls.key_name("horn") == "H" and m.dialog.is_empty(), "Back to standard puts the keys back")
	ok(m.focused() != null, "focus after a question")
	# a display change goes back by itself
	m._open_tab(0)
	m._step_row(1, 1)
	await process_frame
	ok(m.dialog.has("until") and String(Settings.get_value("display", "resolution")) == "1920x1080", "a new window size asks to be kept")
	m.dialog.until = Time.get_ticks_msec() - 1
	await process_frame
	await process_frame
	ok(m.dialog.is_empty() and String(Settings.get_value("display", "resolution")) == "1600x900", "and goes back when nobody answers")
	# the graphics rows do what they say
	for r in m._rows:
		if r.id == "aa": r.set.call(1)
		if r.id == "traffic": r.set.call(1)
		if r.id == "shadows": r.set.call(1)
		if r.id == "fps_limit": r.set.call(2)
	ok(root.msaa_3d == Viewport.MSAA_DISABLED and g.traffic.max_cars == 12 and g.sun.directional_shadow_max_distance == 110.0 and Engine.max_fps == 60, "edges, traffic, shadows and frame limit take effect")
	g.quality = 1
	g._apply_quality()
	await process_frame
	await process_frame
	ok(g.traffic.max_cars == 12, "the player's own choice stays over a new preset")
	for r in m._rows:
		if r.has("def") and r.id in ["aa", "traffic", "shadows", "fps_limit"]: r.set.call(0)
	Engine.max_fps = 0
	# the focus comes back when something takes it
	m.open_start()
	root.gui_release_focus()
	await process_frame
	await process_frame
	ok(m.focused() != null, "lost focus is given back")
	# somewhere random
	var t0 := Time.get_ticks_msec()
	while not g.nav.ready and Time.get_ticks_msec() - t0 < 30000: await process_frame
	ok(g.nav.ready, "the road map is in")
	# every place has a picture, imported (a file on the disk alone is not in the exported game)
	for s in g.SPOTS:
		ok(ResourceLoader.exists(m.place_picture(s[0])), "no picture of " + String(s[0]))
	ok(ResourceLoader.exists(m.STILL), "no still picture")

func _play() -> void:
	root.size = Vector2i(1600, 900)       # a headless screen has no size: the display change left a tiny window
	await process_frame
	m.open_start()
	m.set_play_hour(10.0)
	m.show_screen("car")
	m._car_done()
	m._parts["place_3"].grab_focus()
	await key(KEY_ENTER)
	ok(m.screen == "" and g.playing and Vector2(g.spawn_point.x, g.spawn_point.z).distance_to(g.spot_at(3)) < 1.0, "Enter on a card starts there")
	ok(absf(g.daynight.hour - 10.0) < 0.1, "at the player's own time of day (%.2f)" % g.daynight.hour)
	await loading("place 3")
	var t0 := Time.get_ticks_msec()
	for i in 20: await process_frame
	await key(KEY_ESCAPE)
	ok(m.screen == "pause" and paused and g.pause_menu.visible, "Esc pauses into the menu")
	ok(name_of() == "resume", "Resume has the focus")
	await key(KEY_ESCAPE)
	ok(m.screen == "" and not paused, "Esc goes on")
	await pad(JOY_BUTTON_START)
	ok(m.screen == "pause" and paused, "Start pauses")
	await pad(JOY_BUTTON_DPAD_DOWN); await pad(JOY_BUTTON_DPAD_DOWN); await pad(JOY_BUTTON_A)
	ok(m.screen == "settings" and paused, "settings from pause")
	await pad(JOY_BUTTON_B)
	ok(m.screen == "pause" and name_of() == "settings", "and back")
	await pad(JOY_BUTTON_B)
	ok(m.screen == "" and not paused, "B resumes")
	await key(KEY_ESCAPE)
	await click("menu")
	ok(m.dialog.has("title") and String(m.dialog.title) == "Save before you go?", "leaving asks about saving")
	await key(KEY_ESCAPE)
	ok(m.screen == "pause" and m.dialog.is_empty(), "Esc stays")
	await click("save")
	ok(Vector2(SaveGame.load_data().place.x, SaveGame.load_data().place.z).distance_to(g.spot_at(3)) < 100.0, "Save game saves")
	await click("menu")
	await process_frame
	ok(m.screen == "start" and not paused and not g.playing, "just saved: straight to the start menu")
	ok(name_of() != "(none)", "focus on the start menu")
	await key(KEY_UP)
	m._parts["continue"].grab_focus()
	await key(KEY_ENTER)
	ok(m.screen == "" and g.playing and Vector2(g.spawn_point.x, g.spawn_point.z).distance_to(g.spot_at(3)) < 100.0, "Continue continues")
	t0 = Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 100000: await process_frame
	ok(g.msg_lbl.visible and g.msg_lbl.text != "", "the place's name on arrival: " + g.msg_lbl.text)
	# somewhere random, from the card
	g._pause()
	await process_frame
	ok(g.pause_menu.visible and m.mode == "pause", "main's pause sign is up")
	m.to_start()
	await process_frame
	await process_frame
	ok(g.menu.visible and not g.pause_menu.visible and not paused, "back at the start")
	m.show_screen("place")
	m._parts["place_8"].grab_focus()
	await pad(JOY_BUTTON_A)
	ok(g.playing and m.screen == "" and g.waiting_spawn, "a random start")
	await loading("random")
	print("RANDOM START ", g.msg_lbl.text, " ", g.car.global_position)
	var on: Dictionary = g.nearest_road(Vector2(g.car.global_position.x, g.car.global_position.z), 2, true)
	ok(not on.is_empty() and (on.point as Vector2).distance_to(Vector2(g.car.global_position.x, g.car.global_position.z)) < 8.0, "the car stands on a road")
	# the setting: the car screen goes straight there
	m.to_start()
	Settings.set_value("gameplay", "random_start", true)
	m.show_screen("car")
	await process_frame
	await key(KEY_ENTER)
	ok(g.playing and m.screen == "" and g.load_screen.title == "Somewhere random", "always somewhere random: Enter on the car starts")
	Settings.set_value("gameplay", "random_start", false)
	await loading("random 2")
	# story: a new one in slot 1, then the menu hidden from outside as the tools do it
	m.to_start()
	m.show_screen("story")
	await process_frame
	await key(KEY_ENTER)
	ok(g.playing and m.screen == "" and g.load_screen.title == "Countless Stones", "the story starts (%s)" % g.load_screen.title)
	await loading("story")
	g._pause()
	await process_frame
	ok(m.screen == "pause", "pause in the story")
	m.to_start()
	await process_frame
	g.menu.visible = false
	ok(m.screen == "" and m.mode == "" and not m.root.visible, "hiding main's menu puts it away")
	g._show_menu()
	await process_frame
	ok(m.screen == "start" and m.focused() != null, "_show_menu() brings it back")


## Esc, Start and Enter while a place loads do nothing; then it is there.
func loading(what: String) -> void:
	await process_frame
	if not g.waiting_spawn:       # the tiles were all in from the last place
		print("LOADED at once: ", what, " ", g.spawn_point)
		return
	ok(g.load_screen.is_visible_in_tree(), what + ": the loading screen is up")
	await key(KEY_ESCAPE)
	await pad(JOY_BUTTON_START)
	await key(KEY_ENTER)
	ok(m.screen == "" and not paused and not g.pause_menu.visible, what + ": Esc while loading opens nothing")
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 100000: await process_frame
	ok(not g.waiting_spawn and not g.load_screen.visible, "%s: loaded in %d ms" % [what, Time.get_ticks_msec() - t0])
	for i in 10: await process_frame
