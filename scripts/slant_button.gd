extends Button
## The one button of the game, in every menu and panel: slanted bold capitals; a slanted yellow bar with an orange edge
## when it is chosen or under the mouse; a duller bar while it is the one in force (the open tab, the part that is fitted);
## dim when it cannot be used. paint() draws it and is the only place that says how it looks: the start menu's things
## (menu_item.gd) call it too. As a node it takes the place of Button in the panels (shop, garage, tuning, map, inventory):
##   const SlantButton = preload("res://scripts/slant_button.gd")
##   var b := SlantButton.new()          then text, disabled, pressed as with a Button

const Look = preload("res://scripts/menu_look.gd")
const PLATE := Color("#ffc62e")    # the yellow of a rear number plate
const EMBER := Color("#f58a2c")
const PAD := 13.0                  # from the bar's ends to the words
const LEAST := 10                  # letters are not made smaller than this to fit: then they count as cut off

var letters := 16                  # height of the letters in pixels
var marked := false                # in force: the duller bar
var slot := false                  # a place in a grid: keeps the size it was given and shows a faint bar when at rest
var said := ""                     # the words last drawn (for tools/buttons_test.gd)
var cut: Array[String] = []        # and those that had no room
var _was := "\n"


func _init() -> void:
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(k, StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(k, Color.TRANSPARENT)          # the engine's own words stay unseen; _draw() writes them
	add_theme_font_override("font", Look.font("bold"))
	add_theme_font_size_override("font_size", 8)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER         # the bar is as long as the words, whatever the panel gives
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE: _measure()


func _measure() -> void:
	if text == _was: return
	_was = text
	if not slot: custom_minimum_size = Vector2(ceilf(wide(text, letters)), ceilf(letters * 1.75))


func _draw() -> void:
	_measure.call_deferred()
	cut.clear()
	if slot: slab(self, Rect2(Vector2.ZERO, size), Color(1.0, 0.96, 0.9, 0.03 if text == "" else 0.08))
	var lit := not disabled and (has_focus() or is_hovered())
	if not paint(self, text, Rect2(Vector2.ZERO, size), letters, 1.0 if lit else 0.0, {"align": 1, "marked": marked, "off": disabled, "pad": 6.0 if slot else PAD}): cut.append(text)


## Room for these words with the bar round them.
static func wide(words: String, px: int) -> float:
	var w := 0.0
	for l in words.to_upper().split("\n"): w = maxf(w, Look.font("bold").get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	return w + px * 0.14 + (PAD * 2.0 + 9.0) * maxf(1.0, px / 20.0)


## A bar that leans like the letters; its edge is drawn smooth.
static func slab(c: CanvasItem, r: Rect2, col: Color) -> void:
	var lean := r.size.y * 0.15
	var p := PackedVector2Array([r.position + Vector2(lean, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(lean, 0), Vector2(r.position.x, r.end.y)])
	c.draw_colored_polygon(p, col)
	p.append(p[0])
	c.draw_polyline(p, col, 1.0, true)


## A button in the box `r` of `c`, from inside c's _draw(). px: height of the letters. g: 0 at rest to 1 chosen or under the
## mouse. how: align 0 left (the bar grows with the words, which move over for it) or 1 middle; marked; off; pad: other than PAD; edge: a dark
## line round the letters, over a picture. False when the words had no room.
static func paint(c: CanvasItem, text_: String, r: Rect2, px: int, g: float, how := {}) -> bool:
	var f := Look.font("bold")
	var words := text_.to_upper()
	var lines := words.split("\n")
	var k := maxf(1.0, px / 20.0)
	var pad: float = how.get("pad", PAD) * k
	var left: bool = how.get("align", 0) == 0
	var off: bool = how.get("off", false)
	if off: g = 0.0
	var on := maxf(g, 1.0 if how.get("marked", false) else 0.0)
	var room := r.size.x - (pad * 2.0 + 9.0 * k) + (0.0 if not left else pad)
	var fits := true
	var fs := px
	while _widest(f, lines, fs) > room + 1.0:
		if fs <= LEAST:
			fits = false
			break
		fs -= 1
	var w := _widest(f, lines, fs)
	if on > 0.02:
		var bar := Color(Look.INK.lerp(PLATE, lerpf(0.6, 1.0, g)), minf(1.0, on * 2.0))
		var to := (w + pad * 2.0) * on if left else r.size.x - 9.0 * k
		slab(c, Rect2(r.position, Vector2(to, r.size.y)), bar)
		if g > 0.02: slab(c, Rect2(r.position + Vector2(to + 1.0 * k, 0), Vector2(8.0 * k, r.size.y)), Color(EMBER, g))
	var ink := (Look.DIM if off else Look.TEXT).lerp(Look.INK, on)
	var high := 0.0
	for i in lines.size(): high += _line_px(fs, i) * 1.15
	var y := r.get_center().y - high * 0.5
	for i in lines.size():
		var z := _line_px(fs, i)
		var x := r.position.x + pad * on if left else r.position.x + (r.size.x - 9.0 * k - f.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, z).x) * 0.5
		var at := Vector2(x, y + z * 0.575 + (f.get_ascent(z) - f.get_descent(z)) * 0.5)
		if how.get("edge", false) and on < 0.5: c.draw_string_outline(f, at, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, z, Look.px(7), Color(Look.INK, 0.85))
		c.draw_string(f, at, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, z, ink)
		y += z * 1.15
	c.set("said", words)
	return fits


## A second line, "(in hand)", is smaller.
static func _line_px(px: int, i: int) -> int:
	return px if i == 0 else maxi(LEAST, int(px * 0.8))


static func _widest(f: Font, lines: PackedStringArray, px: int) -> float:
	var w := 0.0
	for i in lines.size(): w = maxf(w, f.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, _line_px(px, i)).x)
	return w
