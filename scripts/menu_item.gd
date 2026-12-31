extends BaseButton
## One thing in the menu that can be chosen, drawn by itself: a large line of text, a tab, a place card, a colour, a
## small car picture or a row of the settings. It takes the focus from mouse, keys and gamepad alike, so there is only
## ever one highlight. `kind` says how it is drawn; `d` holds what it shows.

const Look = preload("res://scripts/menu_look.gd")
const SlantButton = preload("res://scripts/slant_button.gd")      # how everything that is a button looks

signal stepped(by: int)            ## left / right on a settings row
signal slid(value: float)          ## a slider moved to 0..1

var kind := "line"                 # line, tab, card, swatch, thumb, row, plain
var d := {}
var glow := 0.0                    # 0..1: eases in with the focus
var cut: Array[String] = []        # texts that did not fit when last drawn (for the test)
var said := ""                     # the words last drawn as a button (for tools/buttons_test.gd)
var marked := false                # the chosen tab, car or colour, focus or not
var by_mouse := false              # the press being acted on came from the mouse, at press_x
var press_x := 0.0
var hover := false                 # pointed at but not chosen: only for the kinds in CLICK_ONLY
var _drag := false

## Choosing one of these changes something at once, so passing over it with the mouse only lights it: a click chooses.
const CLICK_ONLY := ["thumb", "swatch", "tab"]


func _init(k := "line", data := {}) -> void:
	kind = k
	d = data
	focus_mode = Control.FOCUS_ALL
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_exited.connect(func() -> void:
		hover = false
		queue_redraw())
	mouse_entered.connect(func() -> void:
		if kind in CLICK_ONLY or focus_mode == Control.FOCUS_NONE:
			hover = not disabled
			queue_redraw()
			return
		if not disabled and Input.get_last_mouse_velocity().length() > 0.0 or has_meta("test_hover"): grab_focus())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _process(dt: float) -> void:
	var to := 1.0 if has_focus() else 0.0
	if glow != to:
		glow = move_toward(glow, to, dt * 7.0)
		queue_redraw()
	elif to > 0.0 and d.has("map"):
		queue_redraw()                     # the lit point wanders while the card is chosen


func set_d(key: String, v: Variant) -> void:
	d[key] = v
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		by_mouse = true
		press_x = e.position.x
	elif e is InputEventKey or e is InputEventJoypadButton: by_mouse = false
	if kind != "row": return
	if e.is_action_pressed("ui_left", true) and d.get("type", "") in ["choice", "slider"]:
		accept_event()          # (first: the step may draw the page anew, and an item that is gone cannot take the key)
		stepped.emit(-1)
	elif e.is_action_pressed("ui_right", true) and d.get("type", "") in ["choice", "slider"]:
		accept_event()
		stepped.emit(1)
	elif d.get("type", "") == "slider" and not d.get("planned", false):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed and e.position.x > _track().position.x - Look.px(14)
			if _drag: _slide_to(e.position.x)
		elif e is InputEventMouseMotion and _drag:
			_slide_to(e.position.x)


func _slide_to(x: float) -> void:
	var r := _track()
	slid.emit(clampf((x - r.position.x) / r.size.x, 0.0, 1.0))


func _track() -> Rect2:
	var w := float(Look.px(230))
	return Rect2(size.x - w - Look.px(84), size.y * 0.5, w, 0)


## Text with its middle on y; the width it may take is checked.
func _write(text: String, x: float, y: float, size_px: float, col: Color, face := "text", most := -1.0, align := 0) -> float:
	var f := Look.font(face)
	var fs := Look.text_px(size_px)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if Look.text_k > 1.0 and most > 0.0 and w > most:       # larger text that has no room: as large as it can be
		fs = maxi(Look.px(size_px), int(fs * most / w))
		w = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if most > 0.0 and w > most + 1.0:
		cut.append(text)
	if align == 1: x -= w * 0.5
	elif align == 2: x -= w
	draw_string(f, Vector2(x, y + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	return w


func _draw() -> void:
	cut.clear()
	var g := smoothstep(0.0, 1.0, glow)
	match kind:
		"line": _draw_line_item(g)
		"tab": _draw_tab(g)
		"card": _draw_card(g)
		"swatch": _draw_swatch(g)
		"thumb": _draw_thumb(g)
		"row": _draw_row(g)
		"plain": _draw_plain(g)


func _draw_line_item(g: float) -> void:
	var fs := float(d.get("size", 38.0))
	var h := Look.px(fs * 1.5)
	_button(String(d.text), Rect2(0, h * 0.08, size.x, h * 0.84), fs, g, {"off": disabled, "edge": true})
	if d.has("under"):
		_write(String(d.under), Look.px(19), h + Look.px(8.0 + 16.0 * (Look.text_k - 1.0)), 18.0, Look.SOFT.lerp(Look.ACCENT, g), "text", size.x - Look.px(19))


## Words drawn as the game's one kind of button.
func _button(text: String, r: Rect2, size_px: float, g: float, how := {}) -> void:
	if not SlantButton.paint(self, text, r, Look.text_px(size_px), g, how): cut.append(text)


func _draw_plain(g: float) -> void:
	if d.get("main", false):           # the screen's main button shows its orange edge at rest too
		SlantButton.slab(self, Rect2(size.x - Look.px(12), 0, Look.px(12), size.y), SlantButton.EMBER)
	_button(String(d.text), Rect2(Vector2.ZERO, size), float(d.get("size", 22.0)), maxf(g, 1.0 if hover else 0.0), {"align": 1, "off": disabled, "edge": true, "pad": 4.0 if d.get("bare", false) else SlantButton.PAD})


func _draw_tab(g: float) -> void:
	# full yellow only with the focus or the mouse: the open tab is duller while the focus is among the rows
	_button(String(d.text), Rect2(0, size.y * 0.5 - Look.px(17), size.x, Look.px(34)), 23.0, maxf(g, 1.0 if hover else 0.0), {"marked": marked})


func _draw_card(g: float) -> void:
	var r := Rect2(Vector2.ZERO, size)
	var tex: Texture2D = d.get("pic")
	if tex != null:
		# the picture moves a little closer when chosen
		var ts := tex.get_size()
		var k := 1.0 + 0.05 * g
		var part := Vector2(ts.x, ts.x * size.y / size.x) / k
		if part.y > ts.y: part *= ts.y / part.y
		draw_texture_rect_region(tex, r, Rect2((ts - part) * 0.5, part), Color(1, 1, 1).darkened(0.32 * (1.0 - g)))
	else:
		draw_rect(r, Color("#0c1118"))
		if d.has("map"): _draw_map_card(r, g)
	var foot := Look.px(74)
	var dark := Color(Look.INK, 0.92)
	draw_polygon(PackedVector2Array([Vector2(0, size.y - foot * 1.5), Vector2(size.x, size.y - foot * 1.5), size, Vector2(0, size.y)]),
		PackedColorArray([Color(Look.INK, 0.0), Color(Look.INK, 0.0), dark, dark]))
	_button(String(d.text), Rect2(Look.px(14), size.y - Look.px(62), size.x - Look.px(24), Look.px(35)), 23.0, g)
	_write(String(d.under), Look.px(16), size.y - Look.px(15), 16.0, Look.SOFT.lerp(Look.ACCENT, g), "text", size.x - Look.px(30))
	var bw := float(Look.px(1.0 + 1.6 * g))
	draw_rect(r.grow(-bw * 0.5), Look.LINE.lerp(Look.ACCENT, g), false, bw)


## "Somewhere random": the Medway itself, with a scatter of points and one of them lit.
func _draw_map_card(r: Rect2, g: float) -> void:
	var m: Texture2D = d.map
	var ts := m.get_size()
	var part := Vector2(ts.x * 0.62, ts.x * 0.62 * r.size.y / r.size.x)
	draw_texture_rect_region(m, r, Rect2(ts * Vector2(0.16, 0.30), part), Color(1.0, 0.74, 0.54, 0.75 + 0.25 * g))
	var rng := RandomNumberGenerator.new()
	rng.seed = 26
	for i in 26:
		var p := Vector2(rng.randf_range(0.08, 0.92), rng.randf_range(0.12, 0.62)) * r.size
		var lit := i == int(Time.get_ticks_msec() / 420) % 26 if g > 0.0 else i == 7
		draw_circle(p, Look.px(4.5 if lit else 2.0), Look.ACCENT if lit else Color(Look.TEXT, 0.45), true, -1.0, true)


func _draw_swatch(g: float) -> void:
	var c := size * 0.5
	var r := float(Look.px(13))
	if hover and not marked and g <= 0.0: draw_arc(c, r + Look.px(5), 0.0, TAU, 48, Color(Look.TEXT, 0.4), Look.px(1), true)
	if marked or g > 0.0:
		draw_arc(c, r + Look.px(5), 0.0, TAU, 48, Look.ACCENT if g > 0.0 else Color(Look.TEXT, 0.8), Look.px(1.0 + g), true)
	draw_circle(c, r, d.colour, true, -1.0, true)
	draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.38), Look.px(1), true)


func _draw_thumb(g: float) -> void:
	var tex: Texture2D = d.get("pic")
	var lift := g if g > 0.0 else (0.6 if marked else (0.4 if hover else 0.0))
	draw_rect(Rect2(Vector2.ZERO, size), Color(Look.INK, 0.6))      # keeps the reflection in the floor out from under the picture
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.96, 0.9, 0.03 + 0.05 * lift))
	if tex != null:
		draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 0.62 + 0.38 * lift))
	if marked or g > 0.0:
		draw_rect(Rect2(0, size.y - Look.px(3), size.x, Look.px(3)), Color(Look.ACCENT, 1.0 if g > 0.0 else 0.55))
	else:
		draw_rect(Rect2(0, size.y - Look.px(1), size.x, Look.px(1)), Look.LINE)


func _draw_row(g: float) -> void:
	var mid := size.y * 0.5
	var off: bool = d.get("planned", false)
	var type: String = d.get("type", "")
	if g > 0.0 and type != "do":
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.8, 0.55, 0.075 * g))
		draw_rect(Rect2(0, 0, Look.px(3), size.y), Color(Look.ACCENT, g))
	draw_rect(Rect2(0, size.y - 1, size.x, 1), Look.LINE)
	if type == "do":                # "Back to standard": a button, not a setting
		_button(String(d.text), Rect2(Look.px(18), Look.px(5), size.x - Look.px(36), size.y - Look.px(10)), 21.0, g, {"off": off})
		return
	var x := float(Look.px(18))
	if type == "head":
		_write("Keyboard", size.x - Look.px(248), mid + Look.px(6), 15.0, Look.DIM, "text", -1.0, 1)
		_write("Gamepad", size.x - Look.px(80), mid + Look.px(6), 15.0, Look.DIM, "text", -1.0, 1)
		return
	var wide := size.x * 0.5
	var ink := Look.DIM if off else Look.TEXT.darkened(0.06).lerp(Color.WHITE, g)
	var lw := _write(String(d.text), x, mid, 19.0, ink, "text", wide)
	if off:
		_write("planned", x + lw + Look.px(14), mid + Look.px(1), 14.0, Color(Look.ACCENT, 0.7), "text")
	var right := size.x - Look.px(18)
	var val := String(d.get("value", ""))
	var vcol := Look.DIM if off else Look.SOFT.lerp(Color.WHITE, g)
	match type:
		"choice":
			var box := float(Look.px(290))
			var arrow := Look.DIM.lerp(Look.ACCENT, 0.0 if off else g)
			_chevron(Vector2(right - box, mid), -1.0, arrow)
			_chevron(Vector2(right, mid), 1.0, arrow)
			_write(val, right - box * 0.5, mid, 19.0, vcol, "text", box - Look.px(40), 1)
		"slider":
			var t := _track()
			var k := clampf(float(d.get("part", 0.0)), 0.0, 1.0)
			draw_rect(Rect2(t.position - Vector2(0, Look.px(1)), Vector2(t.size.x, Look.px(2))), Color(1, 0.96, 0.9, 0.25))
			draw_rect(Rect2(t.position - Vector2(0, Look.px(1)), Vector2(t.size.x * k, Look.px(2))), Look.DIM if off else Look.ACCENT)
			draw_circle(t.position + Vector2(t.size.x * k, 0), Look.px(5.0 + 2.0 * g), Look.DIM if off else Look.TEXT.lerp(Look.ACCENT, g), true, -1.0, true)
			_write(val, right, mid, 19.0, vcol, "text", Look.px(70), 2)
		"key":
			# the key is what is pressed to change it
			_button(val, Rect2(right - Look.px(350), Look.px(6), Look.px(240), size.y - Look.px(12)), 19.0, g, {"align": 1, "marked": d.get("waiting", false), "off": off})
			_write(String(d.get("pad", "")), right - Look.px(62), mid, 17.0, Look.DIM.lerp(Look.SOFT, g), "text", Look.px(124), 1)
		_:
			_write(val, right, mid, 19.0, vcol, "text", size.x * 0.4, 2)


func _chevron(at: Vector2, way: float, col: Color) -> void:
	var a := float(Look.px(5))
	draw_polyline(PackedVector2Array([at + Vector2(-a * way, -a), at, at + Vector2(-a * way, a)]), col, Look.px(2), true)