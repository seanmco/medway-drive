extends CanvasLayer
## What the kart driver reads on the screen (2.8.0), in the game's own style (main.gd _box and _label, the time trials' middle
## words): lap, place, time, last and best lap on the left under the place name; lights, wrong way and messages in the middle;
## the result at the end. Fed by kart_session.gd.

const Race = preload("res://scripts/karts/kart_race.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")
const Controls = preload("res://scripts/controls.gd")
const YELLOW := Color("#f2c230")

var _rows := {}
var _panel: PanelContainer
var _big: Label
var _small: Label
var _warn: Label
var _lamps: Array[Panel] = []
var _lamp_box: PanelContainer
var _table: PanelContainer
var _grid: GridContainer
var _hint: Label
var _speed: Label
var _unit: Label
var _say_t := 0.0
var own_speed := false        # no game round it: its own speed in the corner


static func _style(bg: Color, radius := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


static func _label(t: String, sz: int, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


static func clock(t: float) -> String:
	if t < 0.0: return "-"
	return "%d:%05.2f" % [int(t) / 60, t - float(int(t) / 60 * 60)]


func _init() -> void:
	name = "KartHud"
	layer = 5


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _style(Color(0, 0, 0, 0.55)))
	_panel.position = Vector2(20, 66)
	root.add_child(_panel)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 0)
	_panel.add_child(g)
	for r in [["lap", "Lap", 28], ["place", "Position", 28], ["time", "Time", 28], ["last", "Last lap", 20], ["best", "Best lap", 20]]:
		var a := _label(r[1], 18, YELLOW)
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var b := _label("-", r[2])
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.custom_minimum_size.x = 118
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(a)
		g.add_child(b)
		_rows[r[0]] = [a, b]
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER_TOP)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.offset_top = 132
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(v)
	_lamp_box = PanelContainer.new()
	_lamp_box.add_theme_stylebox_override("panel", _style(Color(0, 0, 0, 0.75), 12))
	_lamp_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_lamp_box.visible = false
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	_lamp_box.add_child(h)
	for i in 5:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(34, 34)
		p.add_theme_stylebox_override("panel", _style(Color(0.14, 0.04, 0.04), 17))
		h.add_child(p)
		_lamps.append(p)
	v.add_child(_lamp_box)
	_big = _label("", 40)
	_small = _label("", 22, Color(1.0, 0.85, 0.4))
	_warn = _label("", 34, Color("#ff5a45"))
	for l in [_warn, _big, _small]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	_table = PanelContainer.new()
	_table.add_theme_stylebox_override("panel", _style(Color(0, 0, 0, 0.72)))
	_table.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_table.visible = false
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 28)
	_table.add_child(_grid)
	v.add_child(_table)
	_hint = _label("", 14, Color(1, 1, 1, 0.75))
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_left = 22
	_hint.offset_top = -58
	_hint.offset_bottom = -36
	root.add_child(_hint)
	if own_speed:
		_speed = _label("0", 72)
		_speed.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_speed.offset_left = -300; _speed.offset_top = -130; _speed.offset_right = -30; _speed.offset_bottom = -40
		_unit = _label(PlaySettings.unit(), 20, Color(0.9, 0.9, 0.9))
		_unit.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_unit.offset_left = -200; _unit.offset_top = -46; _unit.offset_right = -30; _unit.offset_bottom = -16
		for l in [_speed, _unit]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			root.add_child(l)


func at_height(y: float) -> void:
	if _panel.position.y != y: _panel.position.y = y


func hint(t: String) -> void:
	_hint.text = t


func say(t: String, small := "", secs := 3.0) -> void:
	_big.text = t
	_small.text = small
	_say_t = secs


func words() -> String:
	return _big.text


func lights(red: int, green: bool) -> void:
	_lamp_box.visible = red > 0 or green
	for i in 5:
		(_lamps[i].get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color("#29d860") if green else (Color("#f0241c") if i < red else Color(0.14, 0.04, 0.04))


func lamps_off() -> void:
	_lamp_box.visible = false


func tick(dt: float, race: Race, me: int, best: float, speed: float) -> void:
	if _say_t > 0.0:
		_say_t -= dt
		if _say_t <= 0.0:
			_big.text = ""
			_small.text = ""
	if _speed != null: _speed.text = str(roundi(PlaySettings.speed(speed)))
	var k: Dictionary = race.karts[me]
	var racing := race.state != "practice" and race.state != "idle"
	_put("lap", "%d / %d" % [clampi(k.lap, 1, race.laps), race.laps] if racing else str(maxi(k.lap, 1)))
	# the order as it stands, home or not: whoever is home with a penalty can still lose places to those who come after him
	_put("place", "%d / %d" % [race.place_of(me), race.karts.size()] + ("  +%d s" % int(k.penalty) if k.penalty > 0.0 and race.state != "over" else ""))
	for n in _rows["place"]: (n as Label).visible = racing
	_put("time", clock(k.total if k.done else (race.clock + k.penalty if racing and race.state != "lights" else race.lap_time(me))))
	_put("last", clock(k.last))
	# the record, or this afternoon's own best where that is quicker or there is no record (a computer driver's laps make none)
	_put("best", clock(k.best if k.best > 0.0 and (best < 0.0 or k.best < best) else best))
	_warn.text = "WRONG WAY" if k.wrong else ("Checkpoint missed: %s puts you back" % Controls.key_name("reset_car") if k.lost else "")


func _put(n: String, t: String) -> void:
	var l: Label = _rows[n][1]
	if l.text != t: l.text = t


func result(rows: Array) -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_table.visible = not rows.is_empty()
	for r in rows:
		for i in 4:
			var l := _label(str(r[i]), 22, YELLOW if r[4] else Color.WHITE)
			if i > 1: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_grid.add_child(l)
