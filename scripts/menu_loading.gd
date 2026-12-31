extends Control
## The loading screen in the menu's look: the towns from the air at night, turning slowly, the name of the place the player
## is going to, a thin bar and a tip. main.gd shows and hides it and moves `bar`; say() puts the words up. Whoever shows it
## without a word (a teleport in a mission) gets the game's name.

const Look = preload("res://scripts/menu_look.gd")
const LEFT := 96.0
const TIPS := ["Press M for the big map. Click anywhere on it to set a sat nav destination.",
	"Hold the right mouse button and drag to look around the car.",
	"Press C to change camera, R to get back onto the road.",
	"Every street, hill and building comes from open map and LIDAR data of the real Medway towns.",
	"Pick a different car and colour from the start menu.",
	"Press F to switch between high and fast graphics."]

var bar := ProgressBar.new()
var title := ""
var words := ""
var _t := 0.0
var _tip_ms := 0
var _aerial := TextureRect.new()
var _page: Control = null
var _tip: Label = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	visible = false
	bar.show_percentage = false
	bar.max_value = 1.0
	var back := ColorRect.new()
	back.color = Look.INK
	_aerial.texture = load("res://icon/aerial.jpg")
	_aerial.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var dim := ColorRect.new()
	dim.color = Color(Look.INK, 0.35)
	var side := TextureRect.new()
	side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	side.texture = Look.shade(0.86, 0.6, 0.0)
	var foot := TextureRect.new()
	foot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foot.texture = Look.foot()
	for c in [back, _aerial, dim, side, foot]:
		if c != _aerial: c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	add_child(bar)
	resized.connect(_lay)
	visibility_changed.connect(func() -> void:
		if visible:
			bar.value = 0.0
			_tip_ms = Time.get_ticks_msec()
			_lay()
		else:
			title = ""
			words = "")


func say(name: String, under := "") -> void:
	title = name
	words = under
	_lay()


func _lay() -> void:
	if not visible or size.x < 2.0: return
	Look.s = maxf(minf(size.x / 1600.0, size.y / 900.0), 0.3)
	if _page != null: _page.queue_free()
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	var h := size.y / Look.s
	var wide := size.x / Look.s - LEFT * 2.0
	if title != "":
		var big := title.to_upper()
		var fs := Look.fit(big, 84, "bold", Look.px(wide))      # a long name is smaller, just as near to its line
		_text(big, LEFT - 4, 92 + (84 - fs) * 1.1, wide, fs, Look.TEXT, "bold")
		var under := ColorRect.new()
		under.color = Color("#ffc62e")
		under.position = Vector2(Look.px(LEFT), Look.px(218))
		under.size = Vector2(Look.px(96), Look.px(5))
		_page.add_child(under)
	else:                                 # the logo stands alone: the short line would run across its letters
		var mark := TextureRect.new()
		mark.texture = load("res://assets/ui/logo.png")
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.position = Vector2(Look.px(LEFT - 40), Look.px(14))
		mark.size = Vector2(Look.px(521), Look.px(320))
		_page.add_child(mark)
	_text(words, LEFT, 240 if title != "" else 346, wide, 27, Look.ACCENT, "light")
	_text("Building the streets", LEFT, h - 142, wide, 20, Look.TEXT)
	_tip = _text("", LEFT, h - 76, wide, 18, Look.SOFT)
	bar.position = Vector2(Look.px(LEFT), Look.px(h - 96))
	bar.size = Vector2(Look.px(wide), Look.px(3))
	for k in [["background", Color(1, 0.96, 0.9, 0.18)], ["fill", Look.ACCENT]]:
		var b := StyleBoxFlat.new()
		b.bg_color = k[1]
		bar.add_theme_stylebox_override(k[0], b)
	_tick(0.0)


func _text(t: String, x: float, y: float, w: float, fs: float, col: Color, face := "text") -> Label:
	var l := Look.label(t, fs, col, face)
	l.position = Vector2(Look.px(x), Look.px(y))
	l.size = Vector2(Look.px(w), Look.px(fs * 1.4))
	l.clip_text = true
	_page.add_child(l)
	return l


func _process(dt: float) -> void:
	if visible: _tick(dt)


## The aerial view turns about the middle of the screen, a little larger than the window.
func _tick(dt: float) -> void:
	_t += dt
	var wide := maxf(size.x, size.y) * 1.75 * (1.0 + 0.04 * sin(_t * 0.15))
	_aerial.size = Vector2(wide, wide)
	_aerial.pivot_offset = _aerial.size * 0.5
	_aerial.position = size * 0.5 - _aerial.size * 0.5
	_aerial.rotation = _t * 0.035
	if _tip != null: _tip.text = TIPS[(Time.get_ticks_msec() - _tip_ms) / 5000 % TIPS.size()]
