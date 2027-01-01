extends Control
## What the radio (radio.gd) shows: the station wheel while its key is held, and for a few seconds the station, the song and
## who plays it, under the map in the corner. Lies in the HUD, so it goes away with it. Nothing is drawn while neither shows.

const Look = preload("res://scripts/menu_look.gd")
const Controls = preload("res://scripts/controls.gd")

const SECONDS := 4.5
const WIDE := 330.0
const TOP := 322.0                 # under the map (main.gd) and the money (mission_ui.gd)

var radio: Node
var wheel: Control
var box: PanelContainer
var left := 0.0                    # s the line still shows
var words: Array[Label] = []
var _drawn := []


func setup(r: Node) -> void:
	radio = r
	name = "RadioUi"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	box = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.06, 0.08, 0.72)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(10)
	st.border_width_left = 3
	st.border_color = Look.ACCENT
	box.add_theme_stylebox_override("panel", st)
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.offset_left = -20.0 - WIDE; box.offset_right = -20; box.offset_top = TOP; box.offset_bottom = TOP
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.visible = false
	add_child(box)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 1)
	box.add_child(vb)
	for w in [[16, Look.ACCENT], [20, Look.TEXT], [16, Look.SOFT]]:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", w[0])
		l.add_theme_color_override("font_color", w[1])
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(l)
		words.append(l)
	wheel = Control.new()
	wheel.set_anchors_preset(Control.PRESET_FULL_RECT)
	wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel.visible = false
	wheel.draw.connect(_draw_wheel)
	add_child(wheel)


func show_line(t: PackedStringArray) -> void:
	for i in 3:
		words[i].text = t[i]
		words[i].visible = t[i] != ""
	box.size.y = 0.0                 # as low as its words
	box.modulate.a = 1.0
	box.visible = true
	left = SECONDS


func show_wheel(on: bool) -> void:
	wheel.visible = on
	_drawn = []


func update(dt: float) -> void:
	if left > 0.0:
		left -= dt
		box.modulate.a = clampf(left / 0.5, 0.0, 1.0)
		if left <= 0.0: box.visible = false
	if wheel.visible:
		var now := [radio.slot, radio.slots.size(), radio.line(radio.station), wheel.size]
		if now != _drawn:
			_drawn = now
			wheel.queue_redraw()


func _words(f: Font, t: String, at: Vector2, px: int, col: Color, most: float) -> void:
	while px > 9 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > most: px -= 1
	wheel.draw_string(f, at + Vector2(-most * 0.5, (f.get_ascent(px) - f.get_descent(px)) * 0.5), t, HORIZONTAL_ALIGNMENT_CENTER, most, px, col)


func _draw_wheel() -> void:
	var f := Look.font()
	var c := wheel.size * 0.5
	var u := minf(wheel.size.y, wheel.size.x * 0.75) / 900.0
	var outer := 330.0 * u
	var inner := 175.0 * u
	var n: int = radio.slots.size()
	var half := PI / n
	wheel.draw_rect(Rect2(Vector2.ZERO, wheel.size), Color(0, 0, 0, 0.28))
	for k in n:
		var a: float = radio.slot_angle(k)
		var here: bool = k == radio.slot
		var i: int = radio.slots[k]
		var pts := PackedVector2Array()
		var out := outer * (1.05 if here else 1.0)
		var steps := maxi(4, ceili(half * 16.0))
		for e: Array in [[out, 1.0], [inner, -1.0]]:
			var gap: float = 3.0 * u / e[0]
			for j in steps + 1:
				pts.append(c + Vector2.from_angle(a + e[1] * (half - gap) * (2.0 * j / steps - 1.0)) * e[0])
		wheel.draw_colored_polygon(pts, Color(Look.ACCENT, 0.94) if here else Color(0.05, 0.06, 0.08, 0.84))
		if i == radio.station:       # what is on now
			wheel.draw_arc(c, out - 3.0 * u, a - half * 0.9, a + half * 0.9, 24, Look.INK if here else Look.ACCENT, 4.0 * u, true)
		var ink := Look.INK if here else Look.TEXT
		var mid := c + Vector2.from_angle(a) * (inner + out) * 0.5
		var most := minf(140.0 * u, TAU * 255.0 * u / n * 0.88)
		if i < 0:
			_words(f, "Off", mid, roundi(21.0 * u), ink, most)
			continue
		var s = radio.stations[i]
		var name_words := String(s.name).split(" ")
		var lines := [s.name]
		if name_words.size() > 1 and f.get_string_size(s.name, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(18.0 * u)).x > most:
			lines = [" ".join(name_words.slice(0, -1)), name_words[-1]]
		if s.freq != "": lines.append(s.freq)
		for j in lines.size():
			_words(f, lines[j], mid + Vector2(0, (j - (lines.size() - 1) * 0.5) * 21.0 * u), roundi((18.0 if j < lines.size() - 1 or s.freq == "" else 16.0) * u), ink, most)
	# the middle: the one pointed at, and what it plays when it is the one that is on
	wheel.draw_circle(c, inner - 8.0 * u, Color(0.05, 0.06, 0.08, 0.9), true, -1.0, true)
	var sel: int = radio.slots[radio.slot]
	var wide := (inner - 24.0 * u) * 2.0
	if sel < 0:
		_words(f, "Radio off", c, roundi(28.0 * u), Look.TEXT, wide)
	else:
		var s = radio.stations[sel]
		_words(f, s.name, c + Vector2(0, -52.0 * u), roundi(28.0 * u), Look.TEXT, wide * 0.9)
		_words(f, s.genre if s.freq == "" else "%s   %s" % [s.freq, s.genre], c + Vector2(0, -20.0 * u), roundi(18.0 * u), Look.ACCENT, wide)
		var t: PackedStringArray = radio.line(sel)
		if sel == radio.station and s.loop < 0:
			_words(f, t[1], c + Vector2(0, 20.0 * u), roundi(19.0 * u), Look.TEXT, wide)
			_words(f, t[2], c + Vector2(0, 46.0 * u), roundi(17.0 * u), Look.SOFT, wide * 0.9)
	var keys: Array = [Controls.pad_name("radio_wheel_prev"), Controls.pad_name("radio_wheel_next")] if radio.by_pad else [Controls.key_name("radio_prev_song"), Controls.key_name("radio_next_song")]
	_words(f, ("Right stick" if radio.by_pad else "Mouse") + ": choose, let go: listen", c + Vector2(0, 86.0 * u), roundi(16.0 * u), Look.SOFT, 260.0 * u)
	_words(f, "%s, %s: other song" % keys, c + Vector2(0, 109.0 * u), roundi(16.0 * u), Look.SOFT, 225.0 * u)
