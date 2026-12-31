extends RefCounted
## The menu's look 1, "Night drive": colours, type and the scale every size goes through. Nothing here is a copy of
## another game's menu. The typeface is Godot's own (no font files): thinned for the large lines.
## All sizes in the menu are written for a 1600 x 900 window and multiplied by `s`, so text is drawn sharp at any size.

const INK := Color("#05070b")            # the dark everything sits on
const TEXT := Color("#f1ece4")
const SOFT := Color("#b3b2b0")           # second lines: still 7:1 on the dark
const DIM := Color("#85868a")
const LINE := Color(1.0, 0.96, 0.9, 0.16)
const ACCENT := Color("#ffb066")         # sodium street lamp: the one warm colour

static var s := 1.0                      # window size against 1600 x 900
static var text_k := 1.0                 # settings, Larger text: the small words of the menu only (SMALL and under)
const SMALL := 21.5
const NOTICE := 14.5                     # and not the map notice, which has just the room it takes
static var _fonts := {}


## "light" for the large lines, "text" for everything else.
static func font(kind := "text") -> Font:
	if not _fonts.has(kind):
		var f := FontVariation.new()
		f.base_font = ThemeDB.fallback_font
		if kind == "light":
			f.variation_embolden = -0.55
			f.spacing_glyph = -1
		elif kind == "bold":                 # heavy, narrow and leaning a little, for the large lines and headings
			f.variation_embolden = 1.15
			f.variation_transform = Transform2D(Vector2(0.9, 0.16), Vector2(0.0, 1.06), Vector2.ZERO)
			f.spacing_glyph = -1
		elif kind == "text":
			f.variation_embolden = -0.12
		_fonts[kind] = f
	return _fonts[kind]


static func px(v: float) -> int:
	return maxi(1, roundi(v * s))


static func text_px(size: float) -> int:
	return px(size * text_k if size <= SMALL and size > NOTICE else size)


## Words that have grown too wide for their place are made smaller again until they fit.
static func shrink(l: Label, wide: float) -> void:
	var fs := l.get_theme_font_size("font_size")
	var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > px(wide) and w > 0.0: l.add_theme_font_size_override("font_size", maxi(1, int(fs * px(wide) / w)))


## The size at which one line of words takes no more than `most` pixels: the one asked for, or as much smaller as it must be.
static func fit(words: String, size: float, kind: String, most: float) -> float:
	while size > 8.0 and font(kind).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, text_px(size)).x > most: size -= 0.5
	return size


static func width(text: String, size: float, kind := "text") -> float:
	return font(kind).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px(size)).x


static func label(text: String, size: float, col := TEXT, kind := "text") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", text_px(size))
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Dark on the left fading to clear on the right, so the words read over any picture.
static func shade(from: float, mid: float, to: float) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.62, 1.0])
	g.colors = PackedColorArray([Color(INK, from), Color(INK, mid), Color(INK, to), Color(INK, to)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 512
	t.height = 4
	return t


## Clear in the middle, dark at the foot: where the key hints and the map notice stand.
static func foot() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	g.colors = PackedColorArray([Color(INK, 0.12), Color(INK, 0.0), Color(INK, 0.86)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	t.width = 4
	t.height = 512
	return t