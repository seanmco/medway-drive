extends Node
## Lantern & Lever Hardware (OWNER_REQUESTS_2_0 section 3): the invented hardware shop where story mode buys its
## kit (torches, batteries; data/items.json "price"). It stands on a real OpenStreetMap shop=hardware building
## footprint on South Eastern Road, Strood (tile t_-3_-1: corners (-2120.0, -854.5), (-2073.1, -876.8),
## (-2067.7, -863.1), (-2113.7, -844.7); its south-west face (+Z side) looks onto the road, whose centre line
## is about 8 m out at z = -846). Only the business name is invented;
## the real shop's name is not used. Walk up to the door and the prompt "Go into Lantern & Lever Hardware" (E)
## opens the counter menu, in the lock-up menu's style (scripts/garage.gd). Money is the story slot's.
## In free roam the kit is free (scripts/inventory.gd), so the counter only says so.
##
## INTEGRATION: see the block at the top of scripts/inventory.gd (main.gd steps 1, 2, 4 and 5 make and wire this).
##   shop.setup(game) reads game.inventory, game.interact, game.missions, game.player; adds its sign under game.
##   shop.close_menu() on the pause menu and teleports; shop.map_pos(), get_map_marker(), MAP_COLOUR, NAME.
## Cost: nothing per frame; the menu exists only while open.

const SlantButton = preload("res://scripts/slant_button.gd")
signal opened
signal closed
signal bought(id: String, price: int)

const NAME := "Lantern & Lever Hardware"
const MAP_COLOUR := Color(0.95, 0.7, 0.2)
## The footprint (x, z), from data/tiles/t_-3_-1.json.
const FOOTPRINT := [Vector2(-2120.0, -854.5), Vector2(-2073.1, -876.8), Vector2(-2067.7, -863.1), Vector2(-2113.7, -844.7)]
## Middle of the north face, and the way out of it (towards South Eastern Road).
const FACE_MID := Vector2(-2090.7, -853.9)
const FACE_DIR := Vector2(0.928, -0.371)
const OUT := Vector2(0.371, 0.928)
## Where the prompt sits: on the pavement just outside the door.
const DOOR := Vector2(-2090.1, -852.5)
const PROMPT_R := 2.4

var game: Node = null
var is_open := false
var _quiet_until := 0     # no focus tick before this (ms): opening or redrawing the menu moves the focus itself
var message := ""
var _prompt_id := -1
var _layer: CanvasLayer = null
var _list: VBoxContainer = null
var _title: Label = null
var _msg: Label = null
var _first_button: Button = null
var _saved_control := true
var _dress: Node3D = null


func setup(g: Node) -> void:
	game = g
	var it = g.get("interact") if g != null else null
	if it != null and it.has_method("add"):
		_prompt_id = it.add({"pos": door_pos(), "text": "Go into " + NAME, "radius": PROMPT_R,
			"callback": func(_id: int) -> void: open_menu()})
	if g is Node3D:
		_dress = _make_dressing()
		g.add_child(_dress)


## Tile key's ground is in (main._tile_ready): the prompt and the signs, made at start-up on the survey, go to the
## ground as drawn.
func tile_ready(key: String) -> void:
	if key != "%d_%d" % [floori(DOOR.x / Terrain.TILE), floori(DOOR.y / Terrain.TILE)] or _dress == null:
		return
	var it = game.get("interact")
	if it != null and it.items.has(_prompt_id):
		it.items[_prompt_id].pos = door_pos()
	_dress.queue_free()
	_dress = _make_dressing()
	game.add_child(_dress)


func _inv() -> Node:
	if game == null:
		return null
	var iv = game.get("inventory")
	return iv if iv is Node and iv.has_method("buy") else null


func map_pos() -> Vector2:
	return DOOR


func get_map_marker() -> Dictionary:
	return {"pos": DOOR, "label": NAME, "color": MAP_COLOUR, "goal": false}


func door_pos() -> Vector3:
	return Vector3(DOOR.x, Terrain.ground(DOOR.x, DOOR.y) + 0.9, DOOR.y)


## Is p (x, z) inside the shop's footprint? (tests: the door must be outside it, the face mid on its edge)
static func in_footprint(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, PackedVector2Array(FOOTPRINT))


# ---------- buying ----------

## Buy one of an item. "" or the reason.
func buy(id: String) -> String:
	var iv := _inv()
	if iv == null:
		return "Closed"
	var p: int = iv.price(id)
	var err: String = iv.buy(id)
	if err == "":
		message = str(iv.message)
		bought.emit(id, p)
	return err


# ---------- the menu ----------

func open_menu() -> void:
	if is_open:
		return
	var iv := _inv()
	if iv != null and iv.has_method("close_ui"):
		iv.close_ui()        # never both screens at once (each saves and restores the player's control)
	is_open = true
	message = ""
	var p = game.get("player") if game != null else null
	if p != null and "control_enabled" in p:
		_saved_control = p.control_enabled
		p.control_enabled = false
		if p.has_method("capture_mouse"):
			p.capture_mouse(false)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_ui()
	opened.emit()


func close_menu() -> void:
	if not is_open:
		return
	is_open = false
	if _layer != null:
		_layer.queue_free()
		_layer = null
		_list = null
	var p = game.get("player") if game != null else null
	if p != null and "control_enabled" in p:
		p.control_enabled = _saved_control
		if p.has_method("capture_mouse"):
			p.capture_mouse(true)
	message = ""
	closed.emit()


func _input(e: InputEvent) -> void:
	if is_open and e.is_action_pressed("ui_cancel"):
		_ui("back")
		close_menu()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 6
		_layer.name = "ShopMenu"
		add_child(_layer)
		var panel := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.07, 0.08, 0.92)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(18)
		panel.add_theme_stylebox_override("panel", sb)
		panel.set_anchors_preset(Control.PRESET_CENTER)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		panel.custom_minimum_size = Vector2(600, 440)
		_layer.add_child(panel)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		panel.add_child(vb)
		_title = Label.new()
		_title.add_theme_font_size_override("font_size", 26)
		vb.add_child(_title)
		_msg = Label.new()
		_msg.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
		_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(_msg)
		var sc := ScrollContainer.new()
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vb.add_child(sc)
		_list = VBoxContainer.new()
		_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.add_theme_constant_override("separation", 4)
		sc.add_child(_list)
		var leave := SlantButton.new()
		leave.text = "Leave"
		leave.pressed.connect(close_menu)
		_hook(leave, "back")
		vb.add_child(leave)
	_refresh_ui()


func _refresh_ui() -> void:
	if _list == null:
		return
	_quiet_until = Time.get_ticks_msec() + 250
	for ch in _list.get_children():
		ch.queue_free()
	_first_button = null
	var iv := _inv()
	var story: bool = iv != null and bool(iv.story_mode)
	var cash: int = iv.money() if iv != null else 0
	_title.text = NAME + ("    £%d" % cash if story else "")
	if iv == null:
		_msg.text = "Closed."
		return
	_msg.text = message if message != "" else ("Torches, batteries, the lot. Cash only." if story
		else "Free roam: all the kit is yours already. Press I for the inventory.")
	_heading("For sale")
	for id in iv.for_sale():
		var d: Dictionary = iv.def(id)
		var p: int = iv.price(id)
		var have: int = int(iv.data().owned.get(id, 0)) if story else 0
		var full: bool = have >= int(iv.stack(id))
		var label := "%s   £%d" % [str(d.get("name", id)), p]
		if story and have > 0:
			label += "   (you have %d)" % have
		_row(label, str(d.get("desc", "")), [["Buy", not story or full or cash < p, func() -> void: _act(buy(id))]])


func _act(err: String) -> void:
	if err != "":
		message = err
		_ui("error")
	_refresh_ui()


## A menu sound through the game's audio manager (scripts/audio/audio_manager.gd ui(): "click", "back", "select",
## "error"). Silent when the game has none (tests).
func _ui(kind: String) -> void:
	var a = game.get("audio") if game != null else null
	if a != null and is_instance_valid(a) and a.has_method("ui"):
		a.ui(kind)


## Sounds for one button: kind when pressed, a tick when keyboard or pad focus moves to it. The "ui_sound" mark
## is the one main.gd's _hook_ui_sounds leaves, so a button is never given two clicks.
func _hook(b: BaseButton, kind := "click") -> void:
	if b.has_meta(&"ui_sound"):
		return
	b.set_meta(&"ui_sound", true)
	b.pressed.connect(_ui.bind(kind))
	b.focus_entered.connect(_focus_tick)


func _focus_tick() -> void:
	if Time.get_ticks_msec() >= _quiet_until and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_ui("select")


func _heading(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", MAP_COLOUR)
	_list.add_child(l)


## A line of text (and a smaller line under it) with buttons: [[label, disabled, Callable], ...].
func _row(text: String, sub: String, buttons: Array) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(l)
	if sub != "":
		var s := Label.new()
		s.text = sub
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.add_theme_font_size_override("font_size", 13)
		s.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75))
		vb.add_child(s)
	hb.add_child(vb)
	for b in buttons:
		var bt := SlantButton.new()
		bt.text = b[0]
		bt.disabled = b[1]
		bt.pressed.connect(b[2])
		_hook(bt)
		hb.add_child(bt)
		if _first_button == null and not bt.disabled:
			_first_button = bt
	_list.add_child(hb)
	if _first_button != null and DisplayServer.get_name() != "headless":
		_first_button.grab_focus.call_deferred()


## Buttons in the open menu (tests and automation).
func menu_buttons() -> Array:
	var out: Array = []
	if _layer == null:
		return out
	var stack: Array = [_layer]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button and not n.is_queued_for_deletion():
			out.append(n)
		for ch in n.get_children():
			if not ch.is_queued_for_deletion():
				stack.append(ch)
	return out


# ---------- in the world ----------

## A painted fascia over the door and a lit window card (no collision; the building itself is the map's).
func _make_dressing() -> Node3D:
	var root := Node3D.new()
	root.name = "HardwareShop"
	var gy := Terrain.ground(FACE_MID.x, FACE_MID.y)
	var yaw := atan2(OUT.x, OUT.y)      # local +Z (the text's front) out of the face
	var board := Label3D.new()
	board.text = "LANTERN & LEVER\nHARDWARE"
	board.font_size = 64
	board.pixel_size = 0.006
	board.modulate = Color(0.98, 0.86, 0.45)
	board.outline_modulate = Color(0.08, 0.08, 0.1)
	board.outline_size = 10
	var at := FACE_MID + OUT * 0.25
	board.position = Vector3(at.x, gy + 3.4, at.y)
	board.rotation.y = yaw
	root.add_child(board)
	var card := Label3D.new()
	card.text = "TORCHES\nBATTERIES\nKEYS CUT"
	card.font_size = 40
	card.pixel_size = 0.005
	card.modulate = Color(0.95, 0.95, 0.9)
	card.outline_size = 6
	var at2 := FACE_MID + OUT * 0.2 + FACE_DIR * 3.2
	card.position = Vector3(at2.x, gy + 1.5, at2.y)
	card.rotation.y = yaw
	root.add_child(card)
	return root
