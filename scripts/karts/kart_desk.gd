extends Node
## The desk at Duckmore Park (2.8.0): how good the other drivers are, how many laps, and off. A panel in the lock-up's manner
## (scripts/garage.gd): the mouse, the arrow keys or the pad's arrows choose, Esc or B shuts it, the car stands still behind it.
##   desk.setup(game)   desk.open(in_car)   desk.close()   signal go(level, laps)      `level` and `laps` keep the last choice

const SlantButton = preload("res://scripts/slant_button.gd")
const Ai = preload("res://scripts/karts/kart_ai.gd")
const Hud = preload("res://scripts/karts/kart_hud.gd")
const Times = preload("res://scripts/karts/kart_times.gd")

signal go(level: int, laps: int)

const LAPS := [3, 5, 10]

var game: Node = null
var title := ""
var track_id := ""
var level := 1
var laps := 5
var is_open := false
var refused := Callable()        # () -> String: why no race can begin now, or ""
var _in_car := false
var _saved_control := true
var _saved_auto := false
var _saved_hold := false
var _quiet_until := 0
var _layer: CanvasLayer = null
var _msg: Label = null
var _best: Label = null
var _rows := {}                  # "level", "laps" -> Array of buttons
var _start: Button = null


func setup(g: Node) -> void:
	game = g


func open(in_car: bool) -> void:
	if is_open: return
	is_open = true
	_in_car = in_car
	var p = game.get("player")
	if p != null:
		_saved_control = p.control_enabled
		p.control_enabled = false
		p.capture_mouse(false)
	var c = game.get("car")
	if _in_car and c != null:
		_saved_auto = bool(c.auto_input)
		c.auto_input = true
		c.throttle_in = 0.0
		c.steer_in = 0.0
		c.brake_in = 1.0
		c.handbrake = true
	if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# the pad's arrows walk through this panel: they must not open the phone as well
	var ph = game.get("phone")
	if ph != null:
		_saved_hold = bool(ph.hold)
		ph.hold = true
	_build()


func close() -> void:
	if not is_open: return
	is_open = false
	_layer.queue_free()
	_layer = null
	_rows = {}
	_start = null
	var p = game.get("player")
	if p != null:
		p.control_enabled = _saved_control
		if not _in_car: p.capture_mouse(true)
	var c = game.get("car")
	if _in_car and c != null:
		c.auto_input = _saved_auto
		c.brake_in = 0.0
		c.handbrake = false
	var ph = game.get("phone")
	if ph != null: ph.hold = _saved_hold


## What the panel has no use for goes no further: no map, camera change or reset behind it.
func _shortcut_input(_e: InputEvent) -> void:
	if is_open: get_viewport().set_input_as_handled()


func _input(e: InputEvent) -> void:
	if is_open and (e.is_action_pressed("ui_cancel") or (InputMap.has_action(&"pause") and e.is_action_pressed(&"pause"))):
		_ui("back")
		close()
		get_viewport().set_input_as_handled()


func _build() -> void:
	_quiet_until = Time.get_ticks_msec() + 250
	_layer = CanvasLayer.new()
	_layer.layer = 6
	_layer.name = "KartDesk"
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
	panel.custom_minimum_size = Vector2(560, 0)
	_layer.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 26)
	vb.add_child(t)
	_msg = Label.new()
	_msg.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	vb.add_child(_msg)
	var levels := []
	for s in Ai.SKILLS: levels.append(String(s.name))
	_row(vb, "Other drivers", "level", levels, range(levels.size()))
	_row(vb, "Laps", "laps", LAPS.map(func(n: int) -> String: return str(n)), LAPS)
	_best = Label.new()
	_best.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75))
	vb.add_child(_best)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)
	_start = _button(hb, "Start race", _go)
	_button(hb, "Leave", close, "back")
	_show()
	if DisplayServer.get_name() != "headless": _start.grab_focus.call_deferred()


func _row(into: Control, words: String, key: String, names: Array, values: Array) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var l := Label.new()
	l.text = words
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(l)
	_rows[key] = []
	for i in names.size():
		var b := _button(hb, names[i], func() -> void:
			set(key, values[i])
			_show())
		b.set_meta("value", values[i])
		_rows[key].append(b)
	into.add_child(hb)


func _button(into: Control, words: String, act: Callable, sound := "click") -> Button:
	var b := SlantButton.new()
	b.text = words
	b.set_meta(&"ui_sound", true)          # (main.gd's own hook leaves it alone then)
	b.pressed.connect(_ui.bind(sound))
	b.pressed.connect(act)
	b.focus_entered.connect(func() -> void:
		if Time.get_ticks_msec() >= _quiet_until and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): _ui("select"))
	into.add_child(b)
	return b


func _show() -> void:
	var why: String = refused.call() if refused.is_valid() else ""
	_msg.text = why
	_msg.visible = why != ""
	_start.disabled = why != ""
	for key in _rows:
		for b in _rows[key]:
			b.marked = b.get_meta("value") == get(key)
			b.queue_redraw()
	_best.text = "Best lap %s        Best race of %d laps %s" % [Hud.clock(Times.lap(track_id)), laps, Hud.clock(Times.race(track_id, laps))]


func _go() -> void:
	var why: String = refused.call() if refused.is_valid() else ""
	if why != "":
		_show()
		return
	close()
	go.emit(level, laps)


func _ui(kind: String) -> void:
	var a = game.get("audio")
	if a != null and is_instance_valid(a) and a.has_method("ui"): a.ui(kind)


## The buttons by their words (tests).
func button(words: String) -> Button:
	if _layer == null: return null
	for b in _layer.find_children("*", "Button", true, false):
		if (b as Button).text == words: return b
	return null
