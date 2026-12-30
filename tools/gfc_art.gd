extends SceneTree
## Draws the picture sheet of the chicken shop GFC (scripts/gfc_shop.gd): sign, logo, bucket, menu boards, posters, tiles.
## Everything on it is our own: invented names, a crowned hen, letters drawn here.
##   godot --path . --position -4000,100 --script res://tools/gfc_art.gd      (needs a window; writes assets/tex/gfc/sheet.png)
const S := 2048
const RED := Color("#c4121c")
const DEEP := Color("#8d0a13")
const CREAM := Color("#fff6e4")
const GOLD := Color("#f6b81f")
const INK := Color("#2a1512")

const HEN := """<g transform="translate(%s %s) scale(%s)">
<path d="M58 250 C40 190 62 150 84 128 C70 84 100 50 142 54 C186 58 204 96 190 134 C222 164 232 206 222 250 Z" fill="#ffffff" stroke="#2a1512" stroke-width="8"/>
<path d="M92 250 C92 214 106 188 130 176 C126 210 140 226 134 250 Z" fill="#f3dfc0"/>
<path d="M186 104 L238 122 L186 142 Z" fill="#f6b81f" stroke="#2a1512" stroke-width="7" stroke-linejoin="round"/>
<path d="M184 124 L226 122" stroke="#2a1512" stroke-width="5"/>
<path d="M172 142 C190 146 196 182 178 186 C160 186 160 158 172 142 Z" fill="#d5202b" stroke="#2a1512" stroke-width="6"/>
<circle cx="160" cy="100" r="13" fill="#2a1512"/><circle cx="165" cy="95" r="4.5" fill="#ffffff"/>
<path d="M138 80 L176 86" stroke="#2a1512" stroke-width="8" stroke-linecap="round"/>
<path d="M88 66 L74 8 L108 34 L130 -8 L150 32 L188 12 L172 72 C146 52 114 52 88 66 Z" fill="#f6b81f" stroke="#2a1512" stroke-width="8" stroke-linejoin="round"/>
<circle cx="74" cy="8" r="9" fill="#d5202b" stroke="#2a1512" stroke-width="5"/><circle cx="130" cy="-10" r="9" fill="#d5202b" stroke="#2a1512" stroke-width="5"/><circle cx="190" cy="10" r="9" fill="#d5202b" stroke="#2a1512" stroke-width="5"/>
</g>"""
const BUCKET := """<g transform="translate(%s %s) scale(%s)">
<g fill="#b9691f" stroke="#5a2b0c" stroke-width="5"><ellipse cx="62" cy="62" rx="36" ry="30"/><ellipse cx="138" cy="60" rx="38" ry="30"/><ellipse cx="100" cy="42" rx="40" ry="32"/><ellipse cx="84" cy="70" rx="32" ry="22"/><ellipse cx="124" cy="74" rx="30" ry="20"/></g>
<g fill="#dd9238"><ellipse cx="56" cy="54" rx="16" ry="9"/><ellipse cx="96" cy="30" rx="18" ry="9"/><ellipse cx="142" cy="50" rx="16" ry="9"/></g>
<path d="M22 78 L178 78 L156 210 L44 210 Z" fill="#ffffff"/>
<g fill="#c4121c"><path d="M22 78 L48 78 L63 210 L44 210 Z"/><path d="M74 78 L100 78 L100 210 L81 210 Z"/><path d="M126 78 L152 78 L137 210 L119 210 Z"/></g>
<path d="M22 78 L178 78 L156 210 L44 210 Z" fill="none" stroke="#2a1512" stroke-width="6"/>
<rect x="14" y="70" width="172" height="16" rx="8" fill="#ffffff" stroke="#2a1512" stroke-width="5"/></g>"""
const BURGER := """<g transform="translate(%s %s) scale(%s)" stroke="#5a2b0c" stroke-width="5">
<path d="M20 84 C20 30 60 16 100 16 C140 16 180 30 180 84 Z" fill="#d98a33"/>
<path d="M14 92 C34 78 48 104 66 92 C84 80 98 106 116 94 C134 82 150 104 186 90 L184 106 L16 106 Z" fill="#6da33a" stroke="#38601a"/>
<path d="M18 106 L182 104 L176 134 C150 146 120 130 96 140 C70 148 40 136 24 134 Z" fill="#b2611c"/>
<path d="M22 142 L178 142 C178 170 160 176 140 176 L60 176 C40 176 22 170 22 142 Z" fill="#d98a33"/>
<g fill="#fbe6b4" stroke="none"><ellipse cx="70" cy="44" rx="7" ry="4"/><ellipse cx="104" cy="34" rx="7" ry="4"/><ellipse cx="134" cy="48" rx="7" ry="4"/><ellipse cx="96" cy="58" rx="7" ry="4"/></g></g>"""
const WING := """<g transform="translate(%s %s) scale(%s) rotate(-32 100 100)" stroke="#5a2b0c" stroke-width="5">
<path d="M150 90 L192 84 C204 74 214 88 204 98 C216 108 202 120 192 112 L150 110 Z" fill="#fff3dc"/>
<path d="M22 100 C22 60 66 44 104 62 C130 74 150 84 156 100 C148 118 128 128 104 140 C62 156 22 140 22 100 Z" fill="#c0701f"/>
<g fill="#e3a045" stroke="none"><ellipse cx="60" cy="82" rx="18" ry="9"/><ellipse cx="96" cy="94" rx="14" ry="7"/><ellipse cx="62" cy="116" rx="12" ry="6"/></g></g>"""
const CHIPS := """<g transform="translate(%s %s) scale(%s)">
<g fill="#f4c84a" stroke="#a8741a" stroke-width="4"><rect x="48" y="24" width="16" height="90"/><rect x="68" y="8" width="16" height="100"/><rect x="88" y="20" width="16" height="90"/><rect x="108" y="4" width="16" height="110"/><rect x="128" y="22" width="16" height="90"/></g>
<path d="M36 74 L156 74 L142 184 L50 184 Z" fill="#c4121c" stroke="#2a1512" stroke-width="5"/><path d="M36 74 Q96 112 156 74 Z" fill="#8d0a13"/></g>"""
const CUP := """<g transform="translate(%s %s) scale(%s)"><path d="M112 10 L100 60" stroke="#c4121c" stroke-width="9"/><path d="M44 58 L148 58 L136 186 L56 186 Z" fill="#ffffff" stroke="#2a1512" stroke-width="5"/><path d="M48 96 L144 96 L139 146 L53 146 Z" fill="#c4121c"/><rect x="38" y="48" width="116" height="16" rx="6" fill="#ffffff" stroke="#2a1512" stroke-width="5"/></g>"""

var page: Control


func _initialize() -> void:
	_run.call_deferred()


func svg(at: Vector2, size: Vector2, body: String, over := 1.0) -> void:
	var im := Image.new()
	var err := im.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 %d %d'>%s</svg>" % [size.x, size.y, size.x, size.y, body], over)
	if err != OK:
		print("GFC art: bad drawing at ", at)
		return
	var t := TextureRect.new()
	t.texture = ImageTexture.create_from_image(im)
	t.position = at
	t.size = size
	page.add_child(t)


func box(x: float, y: float, w: float, h: float, c: Color) -> void:
	var r := ColorRect.new()
	r.position = Vector2(x, y)
	r.size = Vector2(w, h)
	r.color = c
	page.add_child(r)


## One line, its capitals `px` high, squeezed to at most `wide`. al: 0 left, 1 middle, 2 right of x.
func text(t: String, x: float, y: float, px: float, c: Color, al := 0, wide := 0.0, heavy := 0.9, slim := 0.86, edge := 0.0, edge_c := INK) -> void:
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = heavy
	var size := int(px / 0.714)
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = f
	ls.font_size = size
	ls.font_color = c
	ls.outline_size = int(edge)
	ls.outline_color = edge_c
	l.text = t
	l.label_settings = ls
	page.add_child(l)
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var sx := slim if wide <= 0.0 else minf(slim, wide / w)
	l.scale = Vector2(sx, 1.0)
	l.position = Vector2(x - w * sx * 0.5 * al, y - f.get_ascent(size) + px)      # y: the top of the capitals


## The letters G F C, our own: heavy, leaning, drawn as thick strokes. `h` is their height in pixels.
func gfc(x: float, y: float, h: float, c := "#ffffff", back := "#5f060d") -> void:
	var k := h / 100.0
	var d := "<path d='M92 34 C84 16 70 12 56 12 C28 12 14 30 14 52 C14 76 30 88 54 88 C70 88 82 84 90 78 L90 54 L58 54' /><path d='M130 98 L130 12 L196 12 M130 52 L184 52' /><path d='M292 32 C284 16 270 12 256 12 C228 12 214 30 214 51 C214 74 228 88 256 88 C270 88 284 84 292 68' />"
	var g := "<g transform='translate(%s %s) scale(%s) skewX(-9)' fill='none' stroke='%s' stroke-width='%s' stroke-linejoin='%s'>%s</g>"
	svg(Vector2(x, y), Vector2(340 * k, 130 * k),
		(g % [20 * k, 10 * k, k, back, 38, "round", d]) + (g % [23 * k, 14 * k, k, back, 32, "round", d]) + (g % [20 * k, 8 * k, k, c, 23, "miter", d]))


func stripes(x: float, y: float, w: float, h: float, n: int) -> void:
	box(x, y, w, h, CREAM)
	for i in n:
		box(x + w * i / n, y, w / n * 0.5, h, RED)


func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(S, S)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	page = Control.new()
	page.size = Vector2(S, S)
	vp.add_child(page)
	box(0, 0, S, S, CREAM)
	_sign()
	_logo()
	_bucket_wrap()
	_bits()
	_boards()
	_posters()
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	print("GFC art saved ", im.save_png(ProjectSettings.globalize_path("res://assets/tex/gfc/sheet.png")))
	quit()


func _sign() -> void:                      # 0, 0, 2048 x 236: the whole fascia
	box(0, 0, S, 236, RED)
	box(0, 0, S, 10, CREAM)
	box(0, 226, S, 10, CREAM)
	for e in [0, S - 196]:
		stripes(e, 10, 196, 216, 5)
	box(196, 10, 8, 216, DEEP)
	box(S - 204, 10, 8, 216, DEEP)
	gfc(765, 14, 136)
	text("GILLINGHAM FRIED CHICKEN", 1010, 178, 34, CREAM, 1, 960, 0.8, 1.0)
	text("BUCKETS", 1530, 44, 36, GOLD, 1, 260, 0.7)
	text("WINGS", 1530, 100, 36, CREAM, 1, 260, 0.7)
	text("CHIPS", 1530, 156, 36, GOLD, 1, 260, 0.7)


func _logo() -> void:                      # 0, 240, 440 x 440: roundel
	box(0, 240, 440, 440, RED)
	svg(Vector2(0, 240), Vector2(440, 440), "<circle cx='220' cy='220' r='219' fill='#fff6e4'/><circle cx='220' cy='220' r='200' fill='#c4121c'/><circle cx='220' cy='220' r='182' fill='#f6b81f'/><clipPath id='c'><circle cx='220' cy='220' r='182'/></clipPath>"
		+ HEN % [32, 76, 1.32] + "<path d='M38 330 A212 212 0 0 0 402 330 L402 440 L38 440 Z' fill='#f6b81f' fill-opacity='0'/><circle cx='220' cy='220' r='210' fill='none' stroke='#fff6e4' stroke-width='19'/><circle cx='220' cy='220' r='191' fill='none' stroke='#c4121c' stroke-width='19'/>")


func _bucket_wrap() -> void:               # 450, 240, 1024 x 440: once round the bucket
	stripes(450, 240, 1024, 440, 12)
	for x in [450 + 256, 450 + 768]:
		svg(Vector2(x - 170, 250), Vector2(340, 340), "<circle cx='170' cy='170' r='165' fill='#fff6e4' stroke='#c4121c' stroke-width='10'/>" + HEN % [34, 58, 0.98])
		box(x - 150, 566, 300, 104, RED)
		gfc(x - 122, 572, 74)
	box(450, 240, 1024, 16, CREAM)


func _bits() -> void:
	stripes(1480, 240, 560, 200, 14)                                   # candy stripes
	box(1480, 450, 280, 110, INK)                                      # lit OPEN sign
	text("OPEN", 1620, 474, 60, Color("#ff5a4a"), 1, 250, 0.4)
	box(1770, 450, 60, 60, Color.WHITE)                                # plain white, tinted by the mesh
	box(1840, 450, 200, 230, CREAM)                                    # on the door
	text("COME IN", 1940, 470, 26, RED, 1, 180)
	text("11 am", 1940, 520, 30, INK, 1, 180)
	text("till late", 1940, 566, 30, INK, 1, 180)
	text("7 days", 1940, 618, 26, RED, 1, 180)
	box(0, 1640, 400, 400, Color("#e9e4da"))                           # floor
	for i in 4:
		for j in 4:
			if (i + j) % 2 == 0:
				box(i * 100 + 2, 1640 + j * 100 + 2, 96, 96, Color("#a5141d"))
			else:
				box(i * 100 + 2, 1640 + j * 100 + 2, 96, 96, Color("#f5efe2"))
	box(410, 1640, 800, 400, Color("#d9dcdc"))                         # kitchen wall: tiles, hood, fryers
	for i in 20:
		for j in 10:
			box(410 + i * 40 + 1, 1640 + j * 40 + 1, 38, 38, Color("#f4f3ee"))
	box(440, 1640, 420, 84, Color("#9aa0a4"))
	box(440, 1716, 420, 10, Color("#6c7276"))
	box(440, 1850, 420, 190, Color("#b4babd"))
	for i in 3:
		box(456 + i * 136, 1862, 116, 60, Color("#4b3a22"))
		svg(Vector2(456 + i * 136, 1826), Vector2(116, 90), CHIPS % [16, 4, 0.42] if i == 1 else WING % [10, 0, 0.46])
		box(456 + i * 136, 1940, 116, 90, Color("#989fa3"))
		box(500 + i * 136, 1950, 28, 10, Color("#c4121c"))
	box(900, 1700, 280, 200, Color("#5b2b12"))                         # hatch to the kitchen
	box(914, 1714, 252, 172, Color("#f0b35a"))
	for i in 3:
		svg(Vector2(920 + i * 82, 1776), Vector2(80, 110), BUCKET % [4, 6, 0.38])
	box(900, 1896, 280, 14, Color("#9aa0a4"))
	box(1220, 1640, 820, 200, RED)                                     # counter front
	stripes(1220, 1640, 820, 60, 20)
	gfc(1500, 1712, 82)
	box(1220, 1824, 820, 16, DEEP)
	box(1220, 1850, 400, 190, Color("#3a2010"))                        # heated cabinet
	for i in 2:
		box(1220, 1850 + i * 95, 400, 88, Color("#ffcf7a"))
		for j in 6:
			svg(Vector2(1222 + j * 66, 1856 + i * 95), Vector2(66, 80), (WING if (i + j) % 2 else BUCKET) % [2, 8, 0.3])


func _dish(kind: String, x: float, y: float, k: float) -> void:
	svg(Vector2(x, y), Vector2(230 * k, 220 * k), {"bucket": BUCKET, "burger": BURGER, "wing": WING, "chips": CHIPS, "cup": CUP}[kind] % [8 * k, 4 * k, k])


func _boards() -> void:                    # y 690, four of 506 x 330
	var all := [
		["BUCKETS", "bucket", [["Crown Bucket", "12.99"], ["Family Bucket", "16.99"], ["Mega Medway", "21.99"], ["Bucket for One", "6.49"]]],
		["BURGERS", "burger", [["Dockyard Double", "5.99"], ["Castle Crunch", "4.79"], ["The Drawbridge", "5.49"], ["Little Lines", "2.99"]]],
		["WINGS", "wing", [["6 Gilly Wings", "3.49"], ["12 Gilly Wings", "5.99"], ["Hot Tide Wings", "4.29"], ["Bridge Bites", "3.29"]]],
		["SIDES & DRINKS", "chips", [["Grain Chips", "1.99"], ["Estuary Slaw", "1.49"], ["Gravy Creek", "1.29"], ["Lines Lemonade", "1.79"]]]]
	for i in 4:
		var x := i * 512.0
		var b: Array = all[i]
		box(x, 690, 506, 330, Color("#2a1210"))
		box(x, 690, 506, 62, RED)
		text(b[0], x + 253, 706, 32, Color.WHITE, 1, 460)
		_dish(b[1], x + 306, 790, 0.86)
		for j in 4:
			var r: Array = b[2][j]
			text(r[0], x + 16, 776 + j * 60, 22, CREAM, 0, 210, 0.5)
			text(r[1], x + 296, 776 + j * 60, 22, GOLD, 2, 90, 0.5)


func _posters() -> void:                   # y 1030, five of 400 x 600
	var x := 0.0
	box(x, 1030, 400, 600, RED)
	svg(Vector2(x, 1030), Vector2(400, 600), "<circle cx='200' cy='370' r='185' fill='#f6b81f'/>" + BUCKET % [40, 200, 1.6])
	text("THE CROWN", x + 200, 1056, 46, Color.WHITE, 1, 360)
	text("BUCKET", x + 200, 1118, 64, CREAM, 1, 360)
	text("12 pieces. Sharing optional.", x + 200, 1584, 22, Color.WHITE, 1, 370, 0.5)
	x = 410
	box(x, 1030, 400, 600, GOLD)
	svg(Vector2(x, 1030), Vector2(400, 600), BURGER % [20, 220, 1.8])
	text("DOCKYARD", x + 200, 1060, 52, RED, 1, 360)
	text("DOUBLE", x + 200, 1130, 70, INK, 1, 360)
	text("Launched daily", x + 200, 1580, 28, RED, 1, 360, 0.6)
	x = 820
	box(x, 1030, 400, 600, CREAM)
	stripes(x, 1030, 400, 40, 10)
	stripes(x, 1590, 400, 40, 10)
	svg(Vector2(x, 1030), Vector2(400, 600), WING % [30, 180, 1.05] + WING % [120, 330, 1.15])
	text("WINGDOM", x + 200, 1094, 56, RED, 1, 370)
	text("COME", x + 200, 1166, 56, INK, 1, 370)
	x = 1230
	box(x, 1030, 400, 600, Color("#1f1210"))
	svg(Vector2(x, 1030), Vector2(400, 600), CHIPS % [10, 240, 1.15] + CUP % [190, 250, 1.1])
	text("STUDENT", x + 200, 1060, 50, GOLD, 1, 360)
	text("BOX", x + 200, 1130, 74, Color.WHITE, 1, 360)
	box(x + 80, 1510, 240, 90, RED)
	text("£3.99", x + 200, 1528, 54, Color.WHITE, 1, 220)
	x = 1640
	box(x, 1030, 400, 600, RED)
	svg(Vector2(x, 1030), Vector2(400, 600), "<circle cx='200' cy='250' r='180' fill='#fff6e4'/>" + HEN % [26, 120, 1.22])
	gfc(x + 66, 1476, 78)
	text("Fit for a hen", x + 200, 1596, 24, CREAM, 1, 360, 0.5)