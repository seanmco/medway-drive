extends Node
## The inventory screen (OWNER_REQUESTS_2_0 section 3), made by scripts/inventory.gd while it is open (I).
## Same look as the lock-up menu (scripts/garage.gd): a dark rounded panel on its own CanvasLayer (layer 6).
## A grid of Inventory.SLOTS slots; pick one to see what it is and what can be done with it (hold, put away,
## switch the torch on or off, use batteries). Bag items from the job are shown, not used. I, Esc or Close shuts
## it (Esc is eaten so the pause menu stays shut). On foot the player stands still while it is open.

const SlantButton = preload("res://scripts/slant_button.gd")
const COLS := 4
const ACCENT := Color(1.0, 0.78, 0.35)

var inv: Node = null
var selected := ""
var _layer: CanvasLayer = null
var _grid: GridContainer = null
var _title: Label = null
var _msg: Label = null
var _name: Label = null
var _desc: Label = null
var _actions: HBoxContainer = null
var _battery: ProgressBar = null
var _saved_control := true
var _saved_mouse := Input.MOUSE_MODE_VISIBLE
var _froze := false
var _quiet_until := 0     # no focus tick before this (ms): opening or redrawing the screen moves the focus itself


func open(inventory: Node) -> void:
	inv = inventory
	var p = _player()
	if p != null and "control_enabled" in p and p.get("active") != false and p.control_enabled:
		# only freeze a player who had control (closing must not hand control back to a cut-scene)
		_saved_control = true
		p.control_enabled = false
		_froze = true
	_saved_mouse = Input.mouse_mode
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()
	inv.changed.connect(refresh)
	var sl: Array = inv.slots()
	selected = inv.equipped() if inv.equipped() != "" else (str(sl[0].id) if not sl.is_empty() else "")
	refresh()


func close() -> void:
	if inv != null and inv.changed.is_connected(refresh):
		inv.changed.disconnect(refresh)
	var p = _player()
	if _froze and p != null and "control_enabled" in p:
		p.control_enabled = _saved_control
	_froze = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = _saved_mouse
	if _layer != null:
		_layer.queue_free()
		_layer = null


func _player() -> Node:
	if inv == null or inv.game == null:
		return null
	var p = inv.game.get("player")
	return p if p is Node and is_instance_valid(p) else null


func _input(e: InputEvent) -> void:
	if inv != null and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_ui("back")
		inv.close_ui.call_deferred()


func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 6
	_layer.name = "InventoryMenu"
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
	panel.custom_minimum_size = Vector2(620, 520)
	_layer.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 26)
	vb.add_child(_title)
	_grid = GridContainer.new()
	_grid.columns = COLS
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(_grid)
	var sep := HSeparator.new()
	vb.add_child(sep)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 20)
	_name.add_theme_color_override("font_color", ACCENT)
	vb.add_child(_name)
	_desc = Label.new()
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(580, 0)
	vb.add_child(_desc)
	_battery = ProgressBar.new()
	_battery.min_value = 0.0
	_battery.max_value = 1.0
	_battery.custom_minimum_size = Vector2(0, 10)
	_battery.show_percentage = false
	vb.add_child(_battery)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 8)
	vb.add_child(_actions)
	_msg = Label.new()
	_msg.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_msg)
	var close_b := SlantButton.new()
	close_b.text = "Close"
	close_b.pressed.connect(func() -> void: inv.close_ui.call_deferred())
	_hook(close_b, "back")
	vb.add_child(close_b)


func refresh() -> void:
	if _grid == null or inv == null:
		return
	_quiet_until = Time.get_ticks_msec() + 250
	var mode := "Story" if inv.story_mode else "Free roam"
	_title.text = "Inventory    (%s%s)" % [mode, ", £%d" % inv.money() if inv.story_mode else ""]
	for ch in _grid.get_children():
		ch.queue_free()
	var sl: Array = inv.slots()
	var found := false
	var first: Button = null
	for i in inv.SLOTS:
		var b := SlantButton.new()
		b.custom_minimum_size = Vector2(140, 64)
		b.slot = true
		b.letters = 15
		if i < sl.size():
			var s: Dictionary = sl[i]
			var t := str(s.name)
			if int(s.count) > 1:
				t += "  x%d" % int(s.count)
			if bool(s.equipped):
				t += "\n(in hand)"
			elif str(s.kind) == "loot":
				t += "\n(in the bag)"
			b.text = t
			b.toggle_mode = true
			b.button_pressed = str(s.id) == selected
			b.marked = b.button_pressed
			if str(s.id) == selected:
				found = true
				first = b
			var id := str(s.id)
			b.pressed.connect(func() -> void:
				selected = id
				inv.message = ""
				refresh())
			_hook(b)
		else:
			b.text = ""
			b.disabled = true
		_grid.add_child(b)
	if not found:
		selected = str(sl[0].id) if not sl.is_empty() else ""
	_detail(sl)
	_msg.text = str(inv.message)
	if _in_car():
		# driving: the arrow keys steer and Space is the handbrake, so no button may take keyboard focus
		# (they would move it and press Hold / Put away); the mouse still works
		for b in buttons():
			b.focus_mode = Control.FOCUS_NONE
	elif first != null and DisplayServer.get_name() != "headless":
		first.grab_focus.call_deferred()


func _in_car() -> bool:
	var p = _player()
	return p != null and p.get("active") == false


func _detail(sl: Array) -> void:
	for ch in _actions.get_children():
		ch.queue_free()
	_battery.visible = false
	var s: Dictionary = {}
	for x in sl:
		if str(x.id) == selected:
			s = x
	if s.is_empty():
		_name.text = "Empty"
		_desc.text = ("Kit is sold at Lantern & Lever Hardware, South Eastern Road, Strood." if inv.story_mode
			else "Nothing here.")
		return
	_name.text = str(s.name)
	var d := str(s.desc)
	if str(s.kind) == "loot" and float(s.weight) > 0.0:
		d += "  (%.0f kg)" % float(s.weight)
	_desc.text = d
	var id := str(s.id)
	var def: Dictionary = inv.def(id)
	if str(def.get("equip", "")) != "":
		if bool(s.equipped):
			_button("Switch off" if bool(inv.data().lit) else "Switch on", func() -> void: _act(inv.set_lit(not bool(inv.data().lit))))
			_button("Put away", func() -> void:
				inv.message = "Put away."
				inv.unequip())
		else:
			_button("Hold", func() -> void: _act(inv.equip(id)))
		if inv.battery_enabled:
			_battery.visible = true
			_battery.value = inv.battery()
	elif str(s.kind) == "consumable":
		_button("Use", func() -> void: _act(inv.use(id)))
		if inv.battery_enabled:
			_battery.visible = true
			_battery.value = inv.battery()


func _button(text: String, cb: Callable) -> void:
	var b := SlantButton.new()
	b.text = text
	b.pressed.connect(cb)
	_hook(b)
	_actions.add_child(b)


func _act(err: String) -> void:
	if err != "":
		inv.message = err
		_ui("error")
	refresh()


## A menu sound through the game's audio manager (scripts/audio/audio_manager.gd ui(): "click", "back", "select",
## "error"). Silent when the game has none (tests).
func _ui(kind: String) -> void:
	var a = inv.game.get("audio") if inv != null and inv.game != null else null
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


## Buttons in the open screen, by their text (tests and automation).
func buttons() -> Array:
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
