extends SceneTree
## Every button of every menu and panel has the game's one style (scripts/slant_button.gd) and room for its words: opens
## all screens at 1280x720, 1600x900 and 3440x1440, with standard and with the largest text, and also looks for buttons of
## another make in the scripts. Uses its own save (give it its own APPDATA).
## Run: godot --headless --path . --script res://tools/buttons_test.gd [-- --quick] [--list]
## Pictures, in a window: ... -- --out=<folder> --size=1600x900        --list: print every screen's buttons

const SaveGame = preload("res://scripts/savegame.gd")
const Settings = preload("res://scripts/settings.gd")
const GAME := "extends \"res://scripts/main.gd\"\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\n"
const PICTURES := ["thumb", "swatch"]        # car pictures and colours: things to choose without words
var good := 0
var bad := 0
var g: Node3D
var m: CanvasLayer
var out := ""
var list := false
var where := ""


func _initialize() -> void:
	_run.call_deferred()


func ok(what: bool, name: String) -> void:
	if what: good += 1
	else:
		bad += 1
		print("FAIL ", name)


## All buttons to be seen now.
func look(name: String, root_: Node) -> void:
	for i in 4 if out == "" else 14: await process_frame
	var all := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.5)
	var words := []
	for b in root_.find_children("", "BaseButton", true, false):
		if not b.is_visible_in_tree() or b.is_queued_for_deletion() or b is ScrollBar: continue
		var kind: String = b.get("kind") if b.get("kind") != null else ""
		if kind in PICTURES: continue
		var t := ""
		if kind == "": t = b.text
		elif kind == "row":
			if not b.d.get("type", "") in ["do", "key"]: continue
			t = String(b.d.text) if b.d.type == "do" else String(b.d.value)
		else: t = String(b.d.text)
		if not all.intersects(b.get_global_rect()): continue
		words.append(t.replace("\n", " "))
		var in_scroll := false
		var p: Node = b.get_parent()
		var clear := true
		while p != null:
			if p is ScrollContainer:
				in_scroll = true
				clear = p.get_global_rect().grow(1).encloses(b.get_global_rect())
			p = p.get_parent()
		if in_scroll and not clear: continue           # not drawn while it is scrolled away
		ok(b.get("said") == t.to_upper(), "%s %s: \"%s\" has not the one style (%s)" % [where, name, t, b.get("said")])
		if b.get("cut") != null: ok((b.cut as Array).is_empty(), "%s %s: cut off: %s" % [where, name, t])
		ok(in_scroll or all.encloses(b.get_global_rect()), "%s %s: \"%s\" outside the window" % [where, name, t])
	ok(not words.is_empty(), "%s %s: no buttons at all" % [where, name])
	if list: print("LIST | ", name, " | ", ", ".join(words))
	for c in root_.find_children("", "PanelContainer", true, false):
		if c.is_visible_in_tree(): ok(all.encloses(c.get_global_rect()), "%s %s: the panel is larger than the window: %s" % [where, name, c.get_global_rect()])
	if out != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name], 0.92)


func menus() -> void:
	m.open_start()
	await look("start", m.page)
	m.show_screen("story")
	await look("story", m.page)
	m._parts["again_2"].pressed.emit()
	await look("ask_again", m.page)
	m.close_dialog()
	m.open_start()
	m.show_screen("car")
	if out != "": await create_timer(5.0).timeout      # the car pictures are made one by one
	await look("car", m.page)
	var n: Rect2 = m._parts.next.get_global_rect()
	var row: Rect2 = m._parts["thumb_" + m._style].get_global_rect()
	ok(n.position.y < row.end.y and n.end.y > row.position.y and not n.intersects(m._parts.count.get_global_rect()), where + ": Choose a place is in line with the cars")
	for k in m.Cars.styles():
		m._choose_car(k)
		for t in m.Cars.styles():
			var r: Control = m._parts["thumb_" + t]
			if r.visible: ok(not n.intersects(r.get_global_rect()), "%s: a car picture touches Choose a place" % where)
	m._parts.next.grab_focus()
	await look("car_main", m.page)
	m.show_screen("place")
	await look("place", m.page)
	m.open_start()
	m.show_screen("settings")
	for t in m.Rows.TABS.size():
		m._open_tab(t)
		await look("settings_" + String(m.Rows.TABS[t]).to_lower(), m.page)
		m._parts["row_%d" % (m._rows.size() - 1)].grab_focus()
		await process_frame
		await look("settings_%s_end" % String(m.Rows.TABS[t]).to_lower(), m.page)
	m._open_tab(2)
	m._reset_tab()
	await look("ask_standard", m.page)
	m.close_dialog()
	m.open_start()
	m.show_screen("credits")
	await look("credits", m.page)
	m.open_start()
	m.show_screen("pause")
	await look("pause", m.page)
	m._ask_save("Exit game", func() -> void: pass)
	await look("ask_leave", m.page)
	m.close_dialog()
	m.ask("Save before you go?", "Anything since your last save is lost if you don't.", [["Save and leave", Callable()], ["Leave without saving", Callable()], ["Stay", Callable()]])
	await look("ask_save", m.page)
	m.close_dialog()
	m.ask("Keep this display?", "It goes back by itself in %d seconds.", [["Keep it", Callable()], ["Go back", Callable()]], Callable(), Time.get_ticks_msec() + 9000)
	await look("ask_display", m.page)
	m.close_dialog()
	m._shut()


func panels() -> void:
	g.playing = true
	g.hud.visible = true
	g.big_map.visible = false
	g.toggle_big_map()
	await look("map", g.big_map)
	g.toggle_big_map()
	for story in [true, false]:
		g.inventory.set_story_mode(story)
		if g.missions.slot <= 0: g.missions.use_slot(2)
		g.missions._set_money(1234567 if story else 50)
		var s := "_story" if story else "_free"
		g.shop.open_menu()
		await look("shop" + s, g.shop)
		g.shop.close_menu()
		g.inventory.open_ui()
		await look("inventory" + s, g.inventory)
		for sl in g.inventory.slots():
			g.inventory.ui.selected = str(sl.id)
			g.inventory.ui.refresh()
			await look("inventory%s_%s" % [s, sl.id], g.inventory)
		g.inventory.close_ui()
	g.missions._set_money(1234567)
	g.inventory.set_story_mode(true)
	g.garage.open_menu()
	await look("lockup", g.garage)
	g.garage.close_menu()
	var at: Vector3 = g.car.global_position
	g.car.freeze = true
	g.car.set_style("executive")          # the longest name in the list
	for hurt in [0.0, 60.0]:
		g.car.global_position = Vector3(g.garage.BAY.x, 5.0, g.garage.BAY.y)
		g.car.damage = hurt
		g.garage.open_menu()
		ok(g.garage.car_here(), where + ": the car stands at the lock-up")
		await look("lockup_car_%d" % int(hurt), g.garage)
		g.garage.close_menu()
	g.car.damage = 0.0
	g.car.global_position = at
	for pay in [false, true]:
		for full in [false, true]:
			if full: g.car.set_mods(load("res://scripts/vehicle_mods.gd").from_dict({"turbo": 2, "nos_cap": 14.0, "nos_left": 3.0, "weapons": {"gun": 2, "ammo": 20}}))
			g.tuning.open(pay)
			await look("tuning%s%s" % ["_paid" if pay else "_free", "_fitted" if full else ""], g.tuning)
			g.tuning.close()
			g.car.set_mods(null)
	g.playing = false


## No button of another make anywhere in the scripts.
func scripts() -> void:
	var re := RegEx.create_from_string("(?<![A-Za-z_])(Button|LinkButton|OptionButton|MenuButton|CheckBox|CheckButton|TextureButton|AcceptDialog|ConfirmationDialog|PopupMenu)\\.new\\(")
	var todo := ["res://scripts"]
	while not todo.is_empty():
		var d: String = todo.pop_back()
		for s in DirAccess.get_directories_at(d): todo.append(d + "/" + s)
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"): ok(re.search(FileAccess.get_file_as_string(d + "/" + f)) == null, "%s/%s makes a button of its own" % [d, f])


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var sizes := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(3440, 1440)]
	for a in args:
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--size="): sizes = [Vector2i(int(a.substr(7).get_slice("x", 0)), int(a.substr(7).get_slice("x", 1)))]
	list = "--list" in args
	if "--quick" in args or list or out != "": sizes = sizes.slice(0, 1)
	AudioServer.set_bus_mute(0, true)
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		root.set_flag(Window.FLAG_NO_FOCUS, true)
		root.position = Vector2i(-4000, 100)
	var d := SaveGame.fresh()
	d.place.name = "Hoo St Werburgh"
	d.money = 1234567
	SaveGame.save_data(d)
	Settings.save_slot(2, Settings.new_save())
	Settings.cfg().clear()
	Settings._upgrade(false)
	scripts()
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var s := GDScript.new()
	s.source_code = GAME
	s.reload()
	g.set_script(s)
	root.add_child(g)
	m = g.menus
	for i in 5: await process_frame
	for big in [false, true] if out == "" and not list else [false]:
		m.Rows.PlaySettings.put("big_text", 3 if big else 0, g)
		m.Rows.apply(g)
		for sz: Vector2i in sizes:
			root.size = sz
			if out != "": root.position = Vector2i(-4000, 100)
			for i in 3: await process_frame
			where = "%dx%d%s" % [sz.x, sz.y, " large text" if big else ""]
			await menus()
			await panels()
	print("BUTTONS TEST: %d checks, %d FAILED" % [good + bad, bad])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad else 0)
