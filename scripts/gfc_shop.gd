class_name GfcShop
## GFC, Gillingham Fried Chicken: the invented chicken shop on Canterbury Street (group "e5" of lm_sv_canterbury_street.gd, which adds
## it). The house itself, its glass and its far version are in that group's model; this adds everything one looks at: sign, logo,
## bucket, recessed front, counter, menu boards, seats, posters and bin, as ONE mesh with one picture sheet
## (assets/tex/gfc/sheet.png, drawn by tools/gfc_art.gd), so the shop costs one draw call more than its neighbours.
## Local measures: x along the front from its north end, y up from the shop floor, z out to the street (the front stands at z -DEEP).

const WIDE := 8.71
const DEEP := 1.0              # the ground floor stands back this far under the upper storey: room beside the walkers
const HIGH := 2.42             # underside of the sign
const FLOOR_Y := 46.26         # RECESS and the rest of the numbers below: tools/blender/lm_sv_canterbury_street.py, gfc_front()
const CORNER := Vector2(1008.6, 571.6)
const ALONG := Vector2(0.21815, 0.97592)
const DOOR := [3.45, 5.05]
const SHEET := "res://assets/tex/gfc/sheet.png"

## Robson's place: on the pavement before the right-hand window, between door and wall, out of the way of walkers and door.
## Only the place is kept here; who he is and what he does is scripts/robson.gd.
const ROBSON_X := 6.75
const ROBSON_Z := -0.32

const RED := Color("#c4121c")
const DARK_RED := Color("#8d0a13")
const WHITE := Color("#f4f1ea")
const STEEL := Color("#a9afb2")
const WOOD := Color("#a9713c")
const INK := Color("#2a2524")

const CODE := """shader_type spatial;
global uniform float night;
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
varying flat float lit;
void vertex() { lit = COLOR.a; }
void fragment() {
	vec3 t = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	vec3 c = texture(sheet, UV).rgb * t;
	ALBEDO = c;
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	// 0 outside, 0.4 inside the shop, 0.7 signs with lamps in them, 1 the lamps themselves
	float day = lit < 0.2 ? 0.0 : (lit < 0.55 ? 0.20 : (lit < 0.85 ? 0.10 : 0.7));
	float dark = lit < 0.2 ? 0.05 : (lit < 0.55 ? 0.42 : (lit < 0.85 ? 0.95 : 2.0));
	EMISSION = c * mix(vec3(day), vec3(1.0, 0.86, 0.68) * dark, night);
}
"""
const OUT := 0.0
const IN := 0.4
const SIGN := 0.7
const LAMP := 1.0

static var _mesh: ArrayMesh = null
static var _mat: ShaderMaterial = null


static func place() -> Transform3D:
	return Transform3D(Basis(Vector3(ALONG.x, 0, ALONG.y), Vector3.UP, Vector3(-ALONG.y, 0, ALONG.x)), Vector3(CORNER.x, FLOOR_Y, CORNER.y))


## Height of the pavement along the front (it climbs with the street), from the shop floor.
static func pave(x: float) -> float:
	return -0.095 + 0.0215 * x


static func robson_place() -> Transform3D:
	var t := place()
	return Transform3D(t.basis, t * Vector3(ROBSON_X, pave(ROBSON_X) + 0.012, ROBSON_Z))


## The mesh, its corners measured from `origin` like the models of the group, so that both share one box for the distances.
static func mesh_node(origin: Vector2) -> MeshInstance3D:
	if _mesh == null:
		_mesh = _build(Transform3D(Basis(), Vector3(-origin.x, 0, -origin.y)) * place())
	var mi := MeshInstance3D.new()
	mi.name = "GFC"
	mi.mesh = _mesh
	mi.position = Vector3(origin.x, 0, origin.y)
	return mi


## The warm light before the door after dark.
static func light() -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = "GFCLight"
	l.light_color = Color(1.0, 0.72, 0.45)
	l.omni_range = 8.5
	l.omni_attenuation = 1.2
	l.light_specular = 0.2
	l.shadow_enabled = false
	l.visible = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_length = 20.0
	l.position = place() * Vector3(4.3, 1.95, 1.5)
	var t := Timer.new()
	t.wait_time = 0.5
	t.autostart = true
	l.add_child(t)
	t.timeout.connect(func() -> void:
		var up := l.get_parent()
		while up != null and not "daynight" in up:
			up = up.get_parent()
		var n: float = up.daynight.night if up != null and up.daynight != null else 0.0
		l.visible = n > 0.05
		l.light_energy = 1.5 * n)
	return l


## Solid parts beyond the walls: the floor of the recess, the bin.
static func solids() -> PackedVector3Array:
	var t := place()
	var f := PackedVector3Array()
	var q := [Vector3(0, pave(0) + 0.012, 0.0), Vector3(WIDE, pave(WIDE) + 0.012, 0.0), Vector3(WIDE, pave(WIDE) + 0.012, -DEEP), Vector3(0, pave(0) + 0.012, -DEEP)]
	for i in [0, 1, 2, 0, 2, 3]:
		f.append(t * (q[i] as Vector3))
	var b := [Vector3(0.12, 0, -0.45), Vector3(0.56, 0, -0.45), Vector3(0.56, 0, -0.95), Vector3(0.12, 0, -0.95)]
	for i in 4:
		var a: Vector3 = b[i] + Vector3.DOWN * 0.2
		var c: Vector3 = b[(i + 1) % 4] + Vector3.DOWN * 0.2
		var up := Vector3.UP * 1.25
		for v in [a, c, c + up, a, c + up, a + up]:
			f.append(t * v)
	return f


## The walkers' line ran along the shop fronts' inside where the pavement narrows here: its nodes go to the middle of the pavement.
static func walkers(key: String, graph: Variant) -> void:
	if key != "1_0" or graph == null:
		return
	for n: Array in [[1007.708, 565.178, 1006.95, 565.3], [1009.731, 576.577, 1009.13, 576.70], [1011.713, 587.954, 1011.15, 588.05]]:
		for i in graph.pos.size():
			var p: Vector3 = graph.pos[i]
			if Vector2(p.x - n[0], p.z - n[1]).length() < 0.3:
				graph.pos[i] = Vector3(n[2], p.y, n[3])


# ---------- the mesh ----------

static func _build(t: Transform3D) -> ArrayMesh:
	var k := Kit.new()
	k.t = t
	_outside(k)
	_inside(k)
	if _mat == null:
		var sh := Shader.new()
		sh.code = CODE
		_mat = ShaderMaterial.new()
		_mat.shader = sh
		_mat.set_shader_parameter("sheet", load(SHEET))
	return k.finish(_mat)


static func _outside(k: Kit) -> void:
	# the lit sign over the whole front, with its cheeks, top and underside
	var f := 1.0
	k.pic(Vector3(0, HIGH, 0.2), WIDE, f, Rect2(0, 0, 2048, 236), SIGN)
	k.box(0, WIDE, HIGH, HIGH + f, 0.0, 0.2, DARK_RED, OUT, "LRTB")
	k.box(-0.03, WIDE + 0.03, HIGH + f, HIGH + f + 0.07, 0.0, 0.3, WHITE, OUT, "FLRTB")
	# the roundel stands before it and higher
	var c := Vector3(1.72, HIGH + 0.60, 0.34)
	k.disc(c, 0.66, Rect2(0, 240, 440, 440), SIGN, 36)
	k.rim(c, 0.66, 0.16, WHITE, 36)
	# scallops hanging from the sign
	var n := 18
	for i in n:
		var a := WIDE * i / n
		var b := WIDE * (i + 1) / n
		var col := RED if i % 2 == 0 else WHITE
		var m := (a + b) * 0.5
		k.fan([Vector3(a, HIGH, 0.17), Vector3(a, HIGH - 0.09, 0.17), Vector3(lerpf(a, m, 0.4), HIGH - 0.16, 0.17), Vector3(lerpf(b, m, 0.4), HIGH - 0.16, 0.17), Vector3(b, HIGH - 0.09, 0.17), Vector3(b, HIGH, 0.17)], col, SIGN)
	# the recess: ceiling with lamps, cheeks, tiled floor that climbs with the pavement
	k.quad([Vector3(0, HIGH, -DEEP), Vector3(WIDE, HIGH, -DEEP), Vector3(WIDE, HIGH, 0.0), Vector3(0, HIGH, 0.0)], WHITE, IN)
	for x: float in [1.1, 2.7, 4.25, 5.8, 7.5]:
		k.quad([Vector3(x - 0.13, HIGH - 0.01, -0.63), Vector3(x + 0.13, HIGH - 0.01, -0.63), Vector3(x + 0.13, HIGH - 0.01, -0.37), Vector3(x - 0.13, HIGH - 0.01, -0.37)], Color.WHITE, LAMP)
	k.quad([Vector3(0, pave(0) + 0.012, 0.02), Vector3(WIDE, pave(WIDE) + 0.012, 0.02), Vector3(WIDE, pave(WIDE) + 0.012, -DEEP), Vector3(0, pave(0) + 0.012, -DEEP)], Color("#8d8a86"), OUT)
	k.quad([Vector3(0, -0.4, 0.02), Vector3(WIDE, -0.4, 0.02), Vector3(WIDE, pave(WIDE) + 0.012, 0.02), Vector3(0, pave(0) + 0.012, 0.02)], Color("#8d8a86"), OUT)
	k.quad([Vector3(0, -0.3, 0), Vector3(0, -0.3, -DEEP), Vector3(0, HIGH, -DEEP), Vector3(0, HIGH, 0)], WHITE, OUT)
	k.quad([Vector3(WIDE, -0.3, -DEEP), Vector3(WIDE, -0.3, 0), Vector3(WIDE, HIGH, 0), Vector3(WIDE, HIGH, -DEEP)], WHITE, OUT)
	k.sheet([Vector3(0.012, 0.95, -0.12), Vector3(0.012, 0.95, -0.9), Vector3(0.012, 2.12, -0.9), Vector3(0.012, 2.12, -0.12)], Rect2(1640, 1030, 400, 600), OUT)
	k.sheet([Vector3(WIDE - 0.012, 0.95, -0.9), Vector3(WIDE - 0.012, 0.95, -0.12), Vector3(WIDE - 0.012, 2.12, -0.12), Vector3(WIDE - 0.012, 2.12, -0.9)], Rect2(820, 1030, 400, 600), OUT)
	# the front: candy-striped base, white frames, two big windows and a glazed double door (glass: the model's)
	var z := -DEEP
	for w: Array in [[0.0, DOOR[0], 3], [DOOR[1], WIDE, 3]]:
		var a: float = w[0]
		var b: float = w[1]
		k.sheet([Vector3(a, -0.3, z), Vector3(b, -0.3, z), Vector3(b, 0.42, z), Vector3(a, 0.42, z)], Rect2(1482, 242, 556, 190), OUT)
		k.box(a, b, 0.42, 0.50, z - 0.06, z + 0.05, WHITE, OUT, "FLRTB")
		k.box(a, b, 2.32, HIGH, z - 0.06, z + 0.03, WHITE, OUT, "FLRB")
		for i in int(w[2]) + 1:
			var x := lerpf(a + 0.04, b - 0.04, float(i) / int(w[2]))
			k.box(x - 0.04, x + 0.04, 0.5, 2.32, z - 0.06, z + 0.03, WHITE, OUT, "FLR")
	var d0: float = DOOR[0]
	var d1: float = DOOR[1]
	for x: float in [d0 + 0.05, (d0 + d1) * 0.5, d1 - 0.05]:
		k.box(x - 0.05, x + 0.05, 0.03, 2.14, z - 0.05, z + 0.02, RED, OUT, "FLR")
	for h: Array in [[0.03, 0.24], [2.06, 2.16], [2.33, HIGH]]:
		k.box(d0, d1, h[0], h[1], z - 0.05, z + 0.02, RED, OUT, "FTB")
	for x: float in [(d0 + d1) * 0.5 - 0.13, (d0 + d1) * 0.5 + 0.13]:
		k.box(x - 0.018, x + 0.018, 0.85, 1.5, z + 0.05, z + 0.09, STEEL, OUT, "FLRTB")
	k.box(d0, d1, -0.3, 0.03, z - 0.05, z + 0.03, STEEL, OUT, "FT")
	# on the glass: posters in the corners, hours on the door, OPEN
	var g := z + 0.035
	k.pic(Vector3(0.16, 0.62, g), 0.82, 1.23, Rect2(0, 1030, 400, 600), IN)
	k.pic(Vector3(7.72, 0.62, g), 0.82, 1.23, Rect2(410, 1030, 400, 600), IN)
	k.pic(Vector3(4.42, 1.18, g - 0.01), 0.42, 0.48, Rect2(1840, 450, 200, 230), IN)
	k.pic(Vector3(3.68, 1.72, g - 0.01), 0.52, 0.205, Rect2(1480, 450, 280, 110), LAMP)
	# the bucket on its bracket, turned by nobody but seen both ways along the street
	var bx := 7.95
	k.box(bx - 0.03, bx + 0.03, 3.56, 3.62, 0.0, 0.62, INK, OUT, "FLRTB")
	k.box(bx - 0.12, bx + 0.12, 3.50, 3.95, 0.0, 0.03, INK, OUT, "FLRTB")
	k.bucket(Vector3(bx, 3.62, 0.58), 0.25, 0.35, 0.78)
	# a bin of the shop's own
	k.box(0.12, 0.56, pave(0.3), 0.98, -0.95, -0.45, RED, OUT, "FLR")
	k.box(0.10, 0.58, 0.98, 1.05, -0.97, -0.43, INK, OUT, "FLRTB")
	k.box(0.19, 0.49, 0.74, 0.9, -0.46, -0.445, INK, OUT, "F")
	k.pic(Vector3(0.21, 0.26, -0.444), 0.26, 0.26, Rect2(52, 292, 336, 336), OUT)


static func _inside(k: Kit) -> void:
	var back := -4.9
	var z := -DEEP - 0.06
	# floor, walls, ceiling
	k.sheet_tiled(0.0, WIDE, back, z, 0.02, Rect2(0, 1640, 400, 400), 1.6, IN)
	k.quad([Vector3(0.02, 0, z), Vector3(0.02, 0, back), Vector3(0.02, HIGH, back), Vector3(0.02, HIGH, z)], Color("#f3e3c8"), IN)
	k.quad([Vector3(WIDE - 0.02, 0, back), Vector3(WIDE - 0.02, 0, z), Vector3(WIDE - 0.02, HIGH, z), Vector3(WIDE - 0.02, HIGH, back)], Color("#f3e3c8"), IN)
	k.quad([Vector3(0, HIGH, back), Vector3(WIDE, HIGH, back), Vector3(WIDE, HIGH, z), Vector3(0, HIGH, z)], WHITE, IN)
	for x: float in [1.4, 3.9, 6.4]:
		k.quad([Vector3(x - 0.55, HIGH - 0.012, -3.2), Vector3(x + 0.55, HIGH - 0.012, -3.2), Vector3(x + 0.55, HIGH - 0.012, -2.0), Vector3(x - 0.55, HIGH - 0.012, -2.0)], Color.WHITE, LAMP)
	# seats: the left part, with the hen on the wall and a red band
	k.pic(Vector3(0, 0, back), 2.7, HIGH, Rect2(1775, 455, 50, 50), IN, Color("#f3e3c8"))
	k.pic(Vector3(0, 0, back + 0.01), 2.7, 0.95, Rect2(1775, 455, 50, 50), IN, RED)
	k.disc(Vector3(1.35, 1.62, back + 0.03), 0.58, Rect2(0, 240, 440, 440), SIGN, 28)
	for i in 2:
		var tz := -2.05 - i * 1.55
		k.box(0.75, 2.05, 0.72, 0.77, tz - 0.32, tz + 0.32, WHITE, IN, "FLRT")
		k.box(1.34, 1.46, 0.02, 0.72, tz - 0.06, tz + 0.06, STEEL, IN, "FLR")
		for s: float in [-1.0, 1.0]:
			var cz := tz + s * 0.58
			k.box(0.75, 2.05, 0.02, 0.45, cz - 0.2, cz + 0.2, DARK_RED, IN, "FLRT")
			k.box(0.75, 2.05, 0.45, 0.92, cz + s * 0.14 - 0.06, cz + s * 0.14 + 0.06, RED, IN, "FKLRT")
		k.cup(Vector3(1.0, 0.77, tz + 0.05), 0.04, 0.055, 0.15)
		k.bucket(Vector3(1.55, 0.77, tz), 0.085, 0.12, 0.2, 10)
	# the counter, its heated cabinet and tills
	var c0 := 2.9
	var c1 := WIDE - 0.05
	var cz := -3.15
	k.sheet([Vector3(c0, 0.02, cz), Vector3(c1, 0.02, cz), Vector3(c1, 1.0, cz), Vector3(c0, 1.0, cz)], Rect2(1222, 1642, 816, 196), IN)
	k.box(c0 - 0.05, c1, 1.0, 1.06, cz - 0.6, cz + 0.06, WHITE, IN, "FLT")
	k.box(c0, c1, 0.02, 1.0, cz - 0.55, cz - 0.001, RED, IN, "L")
	k.sheet([Vector3(6.2, 1.08, cz - 0.1), Vector3(7.9, 1.08, cz - 0.1), Vector3(7.9, 1.62, cz - 0.1), Vector3(6.2, 1.62, cz - 0.1)], Rect2(1222, 1852, 396, 180), SIGN)
	k.box(6.15, 7.95, 1.62, 1.68, cz - 0.55, cz - 0.05, STEEL, IN, "FLRT")
	for x: float in [6.15, 7.92]:
		k.box(x, x + 0.03, 1.06, 1.62, cz - 0.55, cz - 0.06, STEEL, IN, "FLR")
	for x: float in [3.7, 5.2]:
		k.box(x - 0.16, x + 0.16, 1.06, 1.14, cz - 0.38, cz - 0.1, INK, IN, "FLRT")
		k.box(x - 0.17, x + 0.17, 1.16, 1.40, cz - 0.24, cz - 0.2, INK, IN, "FLRT")
	k.bucket(Vector3(4.45, 1.06, cz - 0.25), 0.11, 0.155, 0.27, 12)
	# the kitchen wall and the four lit menu boards over it
	k.pic(Vector3(2.7, 0.02, back), WIDE - 2.7, HIGH, Rect2(412, 1642, 796, 396), IN)
	for i in 4:
		var x := 2.95 + i * 1.43
		k.pic(Vector3(x, 1.50, -4.0), 1.38, 0.86, Rect2(i * 512, 690, 506, 330), SIGN)
	k.box(2.93, 2.93 + 4 * 1.43, 1.46, 2.40, -4.12, -4.01, INK, IN, "FLRB")


## Collects quads, each corner with colour, place on the sheet and how it is lit.
class Kit:
	const DOT := Vector2(1800.0, 480.0) / 2048.0          # plain white on the sheet
	var t := Transform3D()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var ix := PackedInt32Array()

	## Corners anticlockwise as seen; Godot's front faces run clockwise.
	func poly(p: Array, uv: Array, col: Color, lit: float) -> void:
		var b := v.size()
		var nr: Vector3 = ((p[1] as Vector3) - p[0]).cross((p[2] as Vector3) - p[0]).normalized()
		for i in p.size():
			v.append(t * (p[i] as Vector3))
			n.append(t.basis * nr)
			c.append(Color(col.r, col.g, col.b, lit))
			u.append(uv[i] if not uv.is_empty() else DOT)
		for i in range(1, p.size() - 1):
			ix.append_array([b, b + i + 1, b + i])

	func quad(p: Array, col: Color, lit: float) -> void:
		poly(p, [], col, lit)

	func fan(p: Array, col: Color, lit: float) -> void:
		poly(p, [], col, lit)

	func sheet(p: Array, r: Rect2, lit: float, col := Color.WHITE) -> void:
		var a := r.position / 2048.0
		var e := r.end / 2048.0
		poly(p, [Vector2(a.x, e.y), Vector2(e.x, e.y), Vector2(e.x, a.y), Vector2(a.x, a.y)], col, lit)

	## A picture facing the street, `at` its lower left corner.
	func pic(at: Vector3, w: float, h: float, r: Rect2, lit: float, col := Color.WHITE) -> void:
		sheet([at, at + Vector3(w, 0, 0), at + Vector3(w, h, 0), at + Vector3(0, h, 0)], r, lit, col)

	func sheet_tiled(x0: float, x1: float, z0: float, z1: float, y: float, r: Rect2, step: float, lit: float) -> void:
		var x := x0
		while x < x1 - 0.01:
			var xe := minf(x + step, x1)
			var z := z1
			while z > z0 + 0.01:
				var ze := maxf(z - step, z0)
				var q := Rect2(r.position, Vector2(r.size.x * (xe - x) / step, r.size.y * (z - ze) / step))
				sheet([Vector3(x, y, z), Vector3(xe, y, z), Vector3(xe, y, ze), Vector3(x, y, ze)], q, lit)
				z = ze
			x = xe

	## Sides: F to the street, K to the back, L and R as seen from the street, T, B.
	func box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, col: Color, lit: float, sides: String) -> void:
		var a := Vector3(x0, y0, z1)
		var b := Vector3(x1, y0, z1)
		var d := Vector3(x1, y0, z0)
		var e := Vector3(x0, y0, z0)
		var up := Vector3(0, y1 - y0, 0)
		if "F" in sides: quad([a, b, b + up, a + up], col, lit)
		if "K" in sides: quad([d, e, e + up, d + up], col, lit)
		if "L" in sides: quad([e, a, a + up, e + up], col.darkened(0.08), lit)
		if "R" in sides: quad([b, d, d + up, b + up], col.darkened(0.08), lit)
		if "T" in sides: quad([a + up, b + up, d + up, e + up], col, lit)
		if "B" in sides: quad([e, d, b, a], col.darkened(0.15), lit)

	func disc(m: Vector3, r: float, src: Rect2, lit: float, parts: int) -> void:
		var p := []
		var uv := []
		var mid := src.get_center() / 2048.0
		for i in parts:
			var w := Vector2(cos(TAU * i / parts), sin(TAU * i / parts))
			p.append(m + Vector3(w.x, w.y, 0) * r)
			uv.append(mid + Vector2(w.x, -w.y) * src.size.x * 0.497 / 2048.0)
		poly(p, uv, Color.WHITE, lit)

	func rim(m: Vector3, r: float, deep: float, col: Color, parts: int) -> void:
		for i in parts:
			var a := Vector3(cos(TAU * i / parts), sin(TAU * i / parts), 0) * r + m
			var b := Vector3(cos(TAU * (i + 1) / parts), sin(TAU * (i + 1) / parts), 0) * r + m
			quad([a + Vector3(0, 0, -deep), b + Vector3(0, 0, -deep), b, a], col, OUT)

	## Striped bucket with the logo to both sides of the street and a heap of chicken on top. m: middle of its foot.
	func bucket(m: Vector3, r0: float, r1: float, h: float, parts := 24) -> void:
		var lit := SIGN if parts > 12 else IN
		for i in parts:
			var g0 := Vector3(cos(TAU * i / parts), 0, -sin(TAU * i / parts))
			var g1 := Vector3(cos(TAU * (i + 1) / parts), 0, -sin(TAU * (i + 1) / parts))
			var q := Rect2(450.0 + 1024.0 * fposmod(float(i) / parts + 0.25, 1.0), 242, 1024.0 / parts, 436)
			sheet([m + g0 * r0, m + g1 * r0, m + g1 * r1 + Vector3.UP * h, m + g0 * r1 + Vector3.UP * h], q, lit)
			if parts > 12:
				var top := m + Vector3.UP * h
				quad([top + g0 * r1 * 1.05 + Vector3.DOWN * h * 0.05, top + g1 * r1 * 1.05 + Vector3.DOWN * h * 0.05, top + g1 * r1 * 1.05, top + g0 * r1 * 1.05], WHITE, lit)
				quad([m + g1 * r0, m + g0 * r0, m, m], INK, OUT)
		var heap := 7 if parts > 12 else 3
		for i in heap:
			var w := TAU * i / maxi(1, heap - 1)
			var o := Vector3(cos(w), 0, sin(w)) * r1 * 0.55 if i < heap - 1 else Vector3(0, r1 * 0.35, 0)
			lump(m + Vector3.UP * (h + r1 * 0.05) + o, r1 * 0.5, Color("#c47a2a") if i % 2 == 0 else Color("#a85f1c"), lit)

	func lump(m: Vector3, r: float, col: Color, lit: float) -> void:
		for i in 6:
			var a := Vector3(cos(TAU * i / 6), 0, -sin(TAU * i / 6)) * r
			var b := Vector3(cos(TAU * (i + 1) / 6), 0, -sin(TAU * (i + 1) / 6)) * r
			quad([m + a + Vector3.DOWN * r * 0.4, m + b + Vector3.DOWN * r * 0.4, m + b * 0.85 + Vector3.UP * r * 0.35, m + a * 0.85 + Vector3.UP * r * 0.35], col.darkened(0.12), lit)
			poly([m + a * 0.85 + Vector3.UP * r * 0.35, m + b * 0.85 + Vector3.UP * r * 0.35, m + Vector3.UP * r * 0.72], [], col, lit)

	func cup(m: Vector3, r0: float, r1: float, h: float) -> void:
		for i in 8:
			var a := Vector3(cos(TAU * i / 8), 0, -sin(TAU * i / 8))
			var b := Vector3(cos(TAU * (i + 1) / 8), 0, -sin(TAU * (i + 1) / 8))
			quad([m + a * r0, m + b * r0, m + b * r1 + Vector3.UP * h, m + a * r1 + Vector3.UP * h], RED, IN)
			poly([m + a * r1 + Vector3.UP * h, m + b * r1 + Vector3.UP * h, m + Vector3.UP * h], [], WHITE, IN)

	func finish(mat: Material) -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = u
		a[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(0, mat)
		return m