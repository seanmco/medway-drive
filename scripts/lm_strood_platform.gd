extends RefCounted
## Strood station behind and beside the building: platform 1 with its furniture, and the subway under the railway with the ramp
## that leads down to it. Same axes as lm_strood_station.gd (u to the right along the front, v out of it); heights here are
## metres above the sea. The ground is opened by lm_strood_ground.gd. The murals are our own patterns, drawn below by code.
const Ground := preload("res://scripts/lm_strood_ground.gd")
const TRACK := [-26.0, -15.4, -15.2, -15.4, -4.9, -15.1, 1.9, -14.7, 8.7, -14.4, 15.6, -14.0, 22.4, -13.7, 29.4, -13.5, 36.6, -13.4, 43.7, -13.2, 50.9, -13.0, 58.0, -12.9, 64.7, -13.2, 75.0, -13.6]
const TOP := [-17.0, 6.92, 24.0, 6.92, 58.0, 6.05, 65.0, 6.05]      # the platform's height along u
const WEST := -22.5                       # feet of the slopes at both ends: from there one walks out
const EAST := 72.0
const BACK := -7.0                        # the platform's back right of the building
const FLOOR := 2.75                       # of the subway
const SPRING := 1.5
const CROWN := 2.22
const PU := 61.0                          # middle of the subway
const HALF := 1.5
const MOUTH := -28.3                      # its end towards Station Road
const LAMPS := [-18.5, 20.5, 33.0, 46.0, 57.0]


static func _pl(t: Array, u: float) -> float:
	if u <= t[0]: return t[1]
	for i in range(2, t.size(), 2):
		if u <= t[i]: return lerpf(t[i - 1], t[i + 1], (u - t[i - 2]) / (t[i] - t[i - 2]))
	return t[t.size() - 1]


static func edge(u: float) -> float:
	return _pl(TRACK, u) + 1.52


static func top(u: float) -> float:
	return _pl(TOP, u)


## Collects flat faces by material. Points are (u, height above the sea, v).
class Sheet:
	var k: Landmarks.Kit
	var by := {}

	func p(a: Vector3) -> Vector3:
		return k.at(a.x, a.y - k.y0, a.z)

	func quad(mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, solid := true) -> void:
		var w := [p(a), p(b), p(c), p(d)]
		var nn := (k.basis() * n).normalized()
		var g: Vector3 = (w[1] - w[0]).cross(w[2] - w[0])
		if g.length_squared() < 1e-8: g = (w[2] - w[0]).cross(w[3] - w[0])
		var ix := [0, 1, 2, 0, 2, 3]
		if g.dot(nn) > 0.0:
			ix = [0, 2, 1, 0, 3, 2]
		var face := (-g if g.dot(nn) < 0.0 else g).normalized()
		if not by.has(mat): by[mat] = [PackedVector3Array(), PackedVector3Array()]
		for i: int in ix:
			by[mat][0].append(w[i]); by[mat][1].append(face)
			if solid: k.shapes.append(w[i])

	## A wall that stands on the line a to b (u, v), `thick` to each side; feet and tops at both ends.
	func wall(mat: String, a: Vector2, b: Vector2, thick: float, f0: float, f1: float, t0: float, t1: float, cope := "") -> void:
		var d := (b - a).normalized()
		var s := Vector2(-d.y, d.x) * thick
		var V := func(q: Vector2, y: float) -> Vector3: return Vector3(q.x, y, q.y)
		var side := Vector3(s.x, 0, s.y)
		quad(mat, V.call(a + s, f0), V.call(b + s, f1), V.call(b + s, t1), V.call(a + s, t0), side)
		quad(mat, V.call(a - s, f0), V.call(b - s, f1), V.call(b - s, t1), V.call(a - s, t0), -side)
		quad(mat, V.call(a - s, f0), V.call(a + s, f0), V.call(a + s, t0), V.call(a - s, t0), Vector3(-d.x, 0, -d.y))
		quad(mat, V.call(b - s, f1), V.call(b + s, f1), V.call(b + s, t1), V.call(b - s, t1), Vector3(d.x, 0, d.y))
		quad(mat, V.call(a - s, t0), V.call(b - s, t1), V.call(b + s, t1), V.call(a + s, t0), Vector3.UP)
		if cope != "":
			var o := s * 1.25
			quad(cope, V.call(a - o, t0 + 0.08), V.call(b - o, t1 + 0.08), V.call(b + o, t1 + 0.08), V.call(a + o, t0 + 0.08), Vector3.UP)
			for e: float in [-1.0, 1.0]:
				quad(cope, V.call(a + o * e, t0 - 0.02), V.call(b + o * e, t1 - 0.02), V.call(b + o * e, t1 + 0.08), V.call(a + o * e, t0 + 0.08), side * e, false)
				var q := a if e < 0.0 else b
				var h := t0 if e < 0.0 else t1
				quad(cope, V.call(q - o, h - 0.02), V.call(q + o, h - 0.02), V.call(q + o, h + 0.08), V.call(q - o, h + 0.08), Vector3(d.x, 0, d.y) * e, false)

	## A square bar from a to b.
	func bar(mat: String, a: Vector3, b: Vector3, r: float) -> void:
		var d := (b - a).normalized()
		var s := (Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).cross(d).normalized() * r
		var t := d.cross(s).normalized() * r
		for e in [[s, t], [t, -s], [-s, -t], [-t, s]]:
			quad(mat, a + e[0] + e[1], b + e[0] + e[1], b + e[0] - e[1], a + e[0] - e[1], e[0], false)

	func flush() -> void:
		for m: String in by:
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = by[m][0]
			arr[Mesh.ARRAY_NORMAL] = by[m][1]
			arr[Mesh.ARRAY_INDEX] = PackedInt32Array(range(by[m][0].size()))
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mi := MeshInstance3D.new()
			mi.mesh = am
			mi.material_override = Landmarks.mat(m)
			k.root.add_child(mi)


static func build() -> Node3D:
	_mats()
	var k := LmStrood._kit(Ground.C, Ground.AX, 6.76)
	var s := Sheet.new()
	s.k = k
	var murals := []
	_platform(s)
	_furniture(s)
	_ramp(s, murals)
	_subway(s, murals)
	s.flush()
	var root := Landmarks._batch(k, "Strood platform and subway")
	for c in root.get_children():
		if c is MeshInstance3D: c.visibility_range_end = 420.0
	var rs: GDScript = load("res://scripts/rail_sign.gd")
	for q in [[-9.5, -9.75], [27.5, -7.6], [42.0, -7.6]]:
		var b: Node3D = rs.build("board", "Strood")
		b.transform = Transform3D(k.basis() * Basis(Vector3.UP, PI), k.at(q[0], top(q[0]) - k.y0, q[1]))
		root.add_child(b)
	for i in murals.size():
		root.add_child(_mural(k, murals[i], i))
	for v in [-9.5, -15.5, -21.5, -27.0]:
		var o := OmniLight3D.new()
		o.position = k.at(PU, FLOOR + 1.95 - k.y0, v)
		o.light_energy = 0.9
		o.omni_range = 6.5
		o.light_color = Color(1.0, 0.95, 0.85)
		o.distance_fade_enabled = true
		o.distance_fade_begin = 35.0
		o.distance_fade_length = 12.0
		root.add_child(o)
	return root


static func _mats() -> void:
	var st: GDScript = load("res://scripts/lm_strood_station.gd")
	for n in ["st_line", "st_steel", "st_frame", "st_yellow", "st_pale", "st_rail", "st_iron", "st_floor"]: st._flat(n)
	var M := Landmarks._mats
	if M.has("st_platform"): return
	M["st_platform"] = Landmarks.pbr_like("Concrete048", 0.45, Color("#7f8081"))
	M["st_coping"] = Landmarks.pbr_like("Concrete048", 0.8, Color("#b9b7ae"))
	M["st_subfloor"] = Landmarks.pbr_like("Concrete048", 0.5, Color("#8c8a84"))
	M["st_arch"] = Landmarks.pbr("Bricks051", 0.6, Color(0.92, 0.84, 0.8))
	for e in [["st_ring_sign", "#5d3a30", 0.85], ["st_ballast", "#4b443a", 0.95], ["st_cream_sign", "#dcd8c8", 0.7], ["st_handrail_metal", "#c3c7c9", 0.35]]:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(String(e[1])); sm.roughness = e[2]
		M[e[0]] = sm
	var tac := StandardMaterial3D.new()                 # paving with studs, felt underfoot: a yellow-buff slab, 6 studs in 40 cm
	var im := Image.create(64, 64, true, Image.FORMAT_RGB8)
	im.fill(Color("#c9a243"))
	for x in 64:
		for y in 64:
			var q := Vector2(fposmod(x + 0.5, 32.0) - 16.0, fposmod(y + 0.5, 32.0) - 16.0)
			if q.length() < 9.0: im.set_pixel(x, y, Color("#e2bd5e") if q.x + q.y < 3.0 else Color("#9b7a2c"))
	im.generate_mipmaps()
	tac.albedo_texture = ImageTexture.create_from_image(im)
	tac.uv1_triplanar = true; tac.uv1_world_triplanar = true; tac.uv1_scale = Vector3.ONE * 7.5; tac.roughness = 0.85
	M["st_tactile"] = tac
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#fff6e0"); glow.emission_enabled = true; glow.emission = Color("#fff1d2"); glow.emission_energy_multiplier = 1.6
	M["st_tube_lamp"] = glow


static func _g(u: float, v: float) -> float:
	var p := Ground.at(u, v)
	return Ground.under(p.x, p.y)


# ---------------------------------------------------------------------------------------------- the platform

static func _height(u: float) -> float:
	if u < -17.0: return lerpf(_g(WEST, -11.5) + 0.03, 6.92, (u - WEST) / (-17.0 - WEST))
	if u > 65.0: return lerpf(6.05, _g(EAST, -10.0) + 0.03, (u - 65.0) / (EAST - 65.0))
	return top(u)


static func _platform(s: Sheet) -> void:
	for run in [[WEST, 15.8, -9.2], [15.8, EAST, BACK]]:
		var n := ceili((run[1] - run[0]) / 1.5)
		var us := [run[0], run[1]]
		for i in range(1, n): us.append(lerpf(run[0], run[1], float(i) / n))
		for e in [-17.0, 24.0, 58.0, PU - 1.9, PU + 1.85, 65.0]:
			if e > run[0] and e < run[1]: us.append(e)
		us.sort()
		for i in us.size() - 1:
			var a: float = us[i]
			var b: float = us[i + 1]
			if b - a < 0.02: continue
			var ha := _height(a); var hb := _height(b)
			var ea := edge(a); var eb := edge(b)
			var strips := [[0.0, 0.5, "st_coping"], [0.5, 0.6, "st_line"], [0.6, 1.0, "st_tactile"]]
			for t in strips:
				s.quad(t[2], Vector3(a, ha, ea + t[0]), Vector3(b, hb, eb + t[0]), Vector3(b, hb, eb + t[1]), Vector3(a, ha, ea + t[1]), Vector3.UP)
			s.quad("st_platform", Vector3(a, ha, ea + 1.0), Vector3(b, hb, eb + 1.0), Vector3(b, hb, run[2]), Vector3(a, ha, run[2]), Vector3.UP)
			# the face to the track: a lip of coping over brick
			s.quad("st_coping", Vector3(a, ha - 0.12, ea), Vector3(b, hb - 0.12, eb), Vector3(b, hb, eb), Vector3(a, ha, ea), Vector3(0, 0, -1))
			s.quad("st_coping", Vector3(a, ha - 0.12, ea), Vector3(b, hb - 0.12, eb), Vector3(b, hb - 0.12, eb + 0.1), Vector3(a, ha - 0.12, ea + 0.1), Vector3.DOWN, false)
			var over: bool = b > PU - 1.85 and a < PU + 1.8          # the subway passes below: nothing reaches down into it
			var fa := FLOOR + CROWN + 0.03 if over else ha - 2.2
			var fb := FLOOR + CROWN + 0.03 if over else hb - 2.2
			s.quad("st_arch", Vector3(a, fa, ea + 0.1), Vector3(b, fb, eb + 0.1), Vector3(b, hb - 0.12, eb + 0.1), Vector3(a, ha - 0.12, ea + 0.1), Vector3(0, 0, -1))
			if over: continue          # over the subway's mouth its own wall stands
			s.quad("st_arch", Vector3(a, ha - 2.2, run[2]), Vector3(b, hb - 2.2, run[2]), Vector3(b, hb, run[2]), Vector3(a, ha, run[2]), Vector3(0, 0, 1))


## Palisade between two places, standing on heights h0 and h1.
static func _palisade(s: Sheet, a: Vector2, b: Vector2, h0: float, h1: float, high := 1.75) -> void:
	var L := a.distance_to(b)
	var d := (b - a) / L
	var o := Vector2(-d.y, d.x) * 0.02
	var P := func(t: float, h: float) -> Vector3:
		var q := a.lerp(b, t)
		return Vector3(q.x, lerpf(h0, h1, t) + h, q.y)
	for h in [0.3, high - 0.3]: s.bar("st_pale", P.call(0.0, h), P.call(1.0, h), 0.03)
	var n := ceili(L / 0.17)
	for i in n:
		var t0 := (i + 0.2) / n; var t1 := (i + 0.75) / n
		for e: float in [-1.0, 1.0]:
			var w := Vector3(o.x, 0, o.y) * e
			s.quad("st_pale", P.call(t0, 0.02) + w, P.call(t1, 0.02) + w, P.call(t1, high) + w, P.call(t0, high) + w, w.normalized(), false)
	for i in maxi(1, roundi(L / 2.75)) + 1:
		var t := float(i) / maxi(1, roundi(L / 2.75))
		s.bar("st_pale", P.call(t, 0.0), P.call(t, high - 0.08), 0.05)
	for tri in [[0, 1, 2], [0, 2, 3]]:                   # solid, nothing drawn
		var c := [P.call(0.0, 0.0), P.call(1.0, 0.0), P.call(1.0, high), P.call(0.0, high)]
		for i: int in tri: s.k.shapes.append(s.p(c[i]))


static func _box(s: Sheet, u0: float, u1: float, v0: float, v1: float, y0: float, y1: float, mat: String, solid := true) -> void:
	LmStrood._blk(s.k, u0, u1, v0, v1, y0 - s.k.y0, y1 - s.k.y0, mat, solid)


static func _furniture(s: Sheet) -> void:
	# fence at the back of the platform: left of the building to the open end, right of it on to the slope
	_palisade(s, Vector2(-20.6, -9.3), Vector2(-16.2, -9.3), _height(-20.6) - 0.1, _height(-16.2))
	# (up to u = 35.8 the forecourt's own fence stands there)
	for i in 11:
		var a := 35.8 + i * 2.8; var b := a + 2.8
		_palisade(s, Vector2(a, -6.83), Vector2(b, -6.83), _height(a) + 0.2, _height(b) + 0.2)
	# benches: seat and back on iron feet, against the back
	for q in [[-13.2, -9.25], [10.4, -9.25], [31.5, -7.15], [38.0, -7.15], [50.0, -7.15]]:
		var y := top(q[0]) - 0.01
		for e: float in [-0.75, 0.75]:
			_box(s, q[0] + e - 0.03, q[0] + e + 0.03, q[1] - 0.45, q[1] - 0.05, y, y + 0.44, "st_iron", false)
			_box(s, q[0] + e - 0.03, q[0] + e + 0.03, q[1] - 0.1, q[1] - 0.05, y + 0.44, y + 0.9, "st_iron", false)
		_box(s, q[0] - 0.95, q[0] + 0.95, q[1] - 0.5, q[1] - 0.08, y + 0.42, y + 0.47, "st_rail")
		for h: float in [0.58, 0.76]: _box(s, q[0] - 0.95, q[0] + 0.95, q[1] - 0.13, q[1] - 0.09, y + h, y + h + 0.12, "st_rail", false)
	# the shelter: glass on three sides under a flat roof, a long seat inside
	var u0 := 21.8; var u1 := 26.2; var v0 := -9.0; var v1 := -7.25; var y := top(u0)
	for u: float in [u0, (u0 + u1) * 0.5, u1]:
		for v: float in [v0, v1]:
			if v == v0 and u > u0 and u < u1: continue
			_box(s, u - 0.04, u + 0.04, v - 0.04, v + 0.04, y - 0.05, y + 2.35, "st_rail")
	_box(s, u0, u1, v1 - 0.015, v1 + 0.015, y + 0.15, y + 2.2, "st_glass")
	for u: float in [u0, u1]:
		_box(s, u - 0.015, u + 0.015, v0 + 0.05, v1, y + 0.15, y + 2.2, "st_glass")
	_box(s, u0 - 0.2, u1 + 0.2, v0 - 0.35, v1 + 0.1, y + 2.35, y + 2.45, "st_frame")
	_box(s, u0 + 0.35, u1 - 0.35, v1 - 0.5, v1 - 0.1, y + 0.42, y + 0.47, "st_rail")
	for u: float in [u0 + 0.6, u1 - 0.6]: _box(s, u - 0.03, u + 0.03, v1 - 0.4, v1 - 0.2, y - 0.02, y + 0.42, "st_iron", false)
	# lamps: the heads light up at night with the town's (lamp_heads)
	for u: float in LAMPS:
		var v := _lamp_v(u); var h := top(u)
		s.k.cyl(u, h - s.k.y0 - 0.05, v, 0.045, 0.07, 4.3, "st_steel", 8)
		_box(s, u - 0.08, u + 0.08, v - 0.08, v + 0.08, h, h + 1.9, "st_steel")
		_box(s, u - 0.07, u + 0.07, v - 0.95, v + 0.05, h + 4.2, h + 4.28, "st_steel", false)
		_box(s, u - 0.13, u + 0.13, v - 1.0, v - 0.45, h + 4.13, h + 4.2, "st_tube_lamp", false)


static func _lamp_v(u: float) -> float:
	return -9.65 if u < 15.8 else BACK - 0.25


static func lamp_heads(key: String) -> Array:
	var out := []
	if key == Ground.KEY:
		for u: float in LAMPS:
			var p := Ground.at(u, _lamp_v(u) - 0.72)
			out.append([Vector3(p.x, top(u) + 4.1, p.y), Vector2(1, 0), 0.25, 0.25])
	return out


# ---------------------------------------------------------------------------------------------- ramp and stairs

## The top of the paving before the ramp.
static func _paved(u: float, v: float) -> float:
	var p := Ground.at(u, v)
	return Terrain.ground(p.x, p.y)


static func _down(u: float) -> float:
	return lerpf(_paved(35.78, -5.5), FLOOR, clampf((u - 36.0) / 23.5, 0.0, 1.0))


static func _ramp(s: Sheet, murals: Array) -> void:
	const A := -6.65                    # the retaining wall's face
	const B := -4.4
	var n := 12
	for i in n:
		var a := lerpf(36.0, 59.5, float(i) / n); var b := lerpf(36.0, 59.5, float(i + 1) / n)
		var fa := _down(a); var fb := _down(b)
		s.quad("st_subfloor", Vector3(a, fa, A), Vector3(b, fb, A), Vector3(b, fb, B), Vector3(a, fa, B), Vector3.UP)
		var steps := 2
		for j in steps:                 # the two walls: under the platform's fence, and along the path above
			var c := lerpf(a, b, float(j) / steps); var d := lerpf(a, b, float(j + 1) / steps)
			s.wall("st_arch", Vector2(c, A - 0.175), Vector2(d, A - 0.175), 0.175, _down(c) - 0.4, _down(d) - 0.4, _height(c) + 0.12, _height(d) + 0.12, "st_coping")
			s.wall("st_arch", Vector2(c, B + 0.15), Vector2(d, B + 0.15), 0.15, _down(c) - 0.4, _down(d) - 0.4, _rim(c, B + 0.4), _rim(d, B + 0.4), "st_coping")
		_rail(s, Vector2(a, B + 0.15), Vector2(b, B + 0.15), _rim(a, B + 0.4) + 0.08, _rim(b, B + 0.4) + 0.08)
		# handrails on both sides of the ramp
		if i > 0:
			for v: float in [A + 0.1, B - 0.1]:
				s.bar("st_handrail_metal", Vector3(a, fa + 0.95, v), Vector3(b, fb + 0.95, v), 0.024)
				s.bar("st_handrail_metal", Vector3(a, fa + 0.95, v), Vector3(a, fa + 0.95, A if v < -5.5 else B), 0.015)
	s.quad("st_subfloor", Vector3(35.75, _paved(35.78, A + 0.1), A), Vector3(36.0, _down(36.0), A), Vector3(36.0, _down(36.0), B), Vector3(35.75, _paved(35.78, B), B), Vector3.UP)
	# landing before the arch, its far wall, and the stairs up to the path from Canal Road
	s.quad("st_subfloor", Vector3(59.5, FLOOR, A), Vector3(62.5, FLOOR, A), Vector3(62.5, FLOOR, B), Vector3(59.5, FLOOR, B), Vector3.UP)
	var up := _g(PU, -1.0) + 0.03
	var m := maxi(4, roundi((up - FLOOR) / 0.16))
	for i in m:
		var v0 := lerpf(B, -1.4, float(i) / m); var v1 := lerpf(B, -1.4, float(i + 1) / m)
		var y0 := lerpf(FLOOR, up, float(i) / m); var y1 := lerpf(FLOOR, up, float(i + 1) / m)
		s.quad("st_subfloor", Vector3(59.5, y0, v0), Vector3(62.5, y0, v0), Vector3(62.5, y1, v0), Vector3(59.5, y1, v0), Vector3(0, 0, -1))
		s.quad("st_subfloor", Vector3(59.5, y1, v0), Vector3(62.5, y1, v0), Vector3(62.5, y1, v1), Vector3(59.5, y1, v1), Vector3.UP)
		s.quad("st_line", Vector3(59.5, y1 + 0.004, v0), Vector3(62.5, y1 + 0.004, v0), Vector3(62.5, y1 + 0.004, v0 + 0.06), Vector3(59.5, y1 + 0.004, v0 + 0.06), Vector3.UP, false)
	_lay(s, 59.2, 62.8, -1.4, 0.6, up)
	for w in [[59.325, B + 0.3, -1.25], [62.675, A, -1.25]]:
		for i in 4:
			var c := lerpf(w[1], w[2], i / 4.0); var d := lerpf(w[1], w[2], (i + 1) / 4.0)
			s.wall("st_arch", Vector2(w[0], c), Vector2(w[0], d), 0.175, FLOOR - 0.4, FLOOR - 0.4, _rim(w[0], c), _rim(w[0], d), "st_coping")
			_rail(s, Vector2(w[0], c), Vector2(w[0], d), _rim(w[0], c) + 0.08, _rim(w[0], d) + 0.08)
		var x: float = w[0] + (0.27 if w[0] < PU else -0.27)
		s.bar("st_handrail_metal", Vector3(x, FLOOR + 0.95, B), Vector3(x, up + 0.95, -1.4), 0.024)
		for t: float in [0.0, 0.5, 1.0]:
			s.bar("st_handrail_metal", Vector3(x, lerpf(FLOOR, up, t) - 0.02, lerpf(B, -1.4, t)), Vector3(x, lerpf(FLOOR, up, t) + 0.95, lerpf(B, -1.4, t)), 0.02)
	for q in [[35.2, -5.95], [35.2, -4.75], [60.4, 0.1], [61.6, 0.1]]: _bollard(s, q[0], q[1])
	for i in 3:
		var u := 43.6 + i * 4.9
		murals.append([Vector3(u, _down(u + 3.5) + 1.15, A), Vector3(3.5, 1.45, 0), 0.0])


## Paving that follows the ground from v0 (where it lies at height y0) to v1, a little above it everywhere.
static func _lay(s: Sheet, u0: float, u1: float, v0: float, v1: float, y0: float) -> void:
	var nu := ceili((u1 - u0) / 0.4); var nv := maxi(2, ceili(absf(v1 - v0) / 0.4))
	var y := func(i: int, j: int) -> Vector3:
		var u := lerpf(u0, u1, float(i) / nu); var v := lerpf(v0, v1, float(j) / nv)
		var h := y0
		if j > 0:
			h = -INF
			for o in [Vector2.ZERO, Vector2(0.4, 0), Vector2(-0.4, 0), Vector2(0, 0.4), Vector2(0, -0.4)]: h = maxf(h, _g(u + o.x, v + o.y) + 0.05)
			h = minf(h, _g(u, v) + 0.16)
		return Vector3(u, h, v)
	for i in nu:
		for j in nv: s.quad("st_subfloor", y.call(i, j), y.call(i + 1, j), y.call(i + 1, j + 1), y.call(i, j + 1), Vector3.UP)


## The top of a wall that keeps the ground back.
static func _rim(u: float, v: float) -> float:
	var y := _g(u, v)
	for o in [Vector2(0.6, 0), Vector2(-0.6, 0), Vector2(0, 0.6), Vector2(0, -0.6)]: y = maxf(y, _g(u + o.x, v + o.y))
	return maxf(y + 0.1, FLOOR + 0.5)


## Railing on a wall: a top rail, one below, posts; solid to the top.
static func _rail(s: Sheet, a: Vector2, b: Vector2, h0: float, h1: float) -> void:
	for h in [0.5, 1.0]: s.bar("st_rail", Vector3(a.x, h0 + h, a.y), Vector3(b.x, h1 + h, b.y), 0.028)
	s.bar("st_rail", Vector3(a.x, h0, a.y), Vector3(a.x, h0 + 1.0, a.y), 0.028)
	s.bar("st_rail", Vector3(b.x, h1, b.y), Vector3(b.x, h1 + 1.0, b.y), 0.028)
	var c := [Vector3(a.x, h0, a.y), Vector3(b.x, h1, b.y), Vector3(b.x, h1 + 1.05, b.y), Vector3(a.x, h0 + 1.05, a.y)]
	for i: int in [0, 1, 2, 0, 2, 3]: s.k.shapes.append(s.p(c[i]))


static func _bollard(s: Sheet, u: float, v: float) -> void:
	var y := _g(u, v)
	_box(s, u - 0.06, u + 0.06, v - 0.06, v + 0.06, y - 0.2, y + 0.9, "st_yellow")
	s.k.cyl(u, y - 0.2 - s.k.y0, v, 0.1, 0.1, 1.2, "st_yellow", 12)
	s.k.cyl(u, y + 0.72 - s.k.y0, v, 0.104, 0.104, 0.1, "st_line", 12)


# ---------------------------------------------------------------------------------------------- the subway

static func _arc() -> Array:
	var out := []
	for i in 13:
		var a := PI * i / 12.0
		out.append(Vector2(-cos(a) * HALF, SPRING + sin(a) * (CROWN - SPRING)))
	return out


## A wall across the way with the arch in it, seen from the side dir (1: from the station, -1: from Station Road).
static func _front(s: Sheet, v: float, thick: float, dir: float, u0: float, u1: float, y1: float) -> void:
	var n := Vector3(0, 0, dir)
	for z: float in [v, v - thick * dir]:
		var nn := n if z == v else -n
		s.quad("st_arch", Vector3(u0, FLOOR - 0.4, z), Vector3(PU - HALF, FLOOR - 0.4, z), Vector3(PU - HALF, y1, z), Vector3(u0, y1, z), nn)
		s.quad("st_arch", Vector3(PU + HALF, FLOOR - 0.4, z), Vector3(u1, FLOOR - 0.4, z), Vector3(u1, y1, z), Vector3(PU + HALF, y1, z), nn)
		var arc := _arc()
		for i in arc.size() - 1:
			var a: Vector2 = arc[i]; var b: Vector2 = arc[i + 1]
			s.quad("st_arch", Vector3(PU + a.x, FLOOR + a.y, z), Vector3(PU + b.x, FLOOR + b.y, z), Vector3(PU + b.x, y1, z), Vector3(PU + a.x, y1, z), nn)
			if z == v:                  # a ring of darker bricks on edge
				var o := z + 0.03 * dir
				var a2 := a + Vector2(a.x / HALF, 0.9).normalized() * 0.3; var b2 := b + Vector2(b.x / HALF, 0.9).normalized() * 0.3
				s.quad("st_ring_sign", Vector3(PU + a.x, FLOOR + a.y, o), Vector3(PU + b.x, FLOOR + b.y, o), Vector3(PU + b2.x, FLOOR + b2.y, o), Vector3(PU + a2.x, FLOOR + a2.y, o), nn, false)
	s.quad("st_coping", Vector3(u0 - 0.05, y1, v + 0.06 * dir), Vector3(u1 + 0.05, y1, v + 0.06 * dir), Vector3(u1 + 0.05, y1, v - (thick + 0.06) * dir), Vector3(u0 - 0.05, y1, v - (thick + 0.06) * dir), Vector3.UP)
	s.quad("st_coping", Vector3(u0 - 0.05, y1 - 0.12, v + 0.06 * dir), Vector3(u1 + 0.05, y1 - 0.12, v + 0.06 * dir), Vector3(u1 + 0.05, y1, v + 0.06 * dir), Vector3(u0 - 0.05, y1, v + 0.06 * dir), n, false)
	for u: float in [u0, u1]:
		s.quad("st_arch", Vector3(u, FLOOR - 0.4, v), Vector3(u, FLOOR - 0.4, v - thick * dir), Vector3(u, y1, v - thick * dir), Vector3(u, y1, v), Vector3(signf(u - PU), 0, 0))


static func _subway(s: Sheet, murals: Array) -> void:
	const A := -6.65
	var arc := _arc()
	_front(s, A, 0.35, 1.0, 59.15, 62.85, _height(PU) + 0.12)
	_front(s, MOUTH, 0.4, -1.0, 56.6, 65.4, 6.25)
	_palisade(s, Vector2(56.7, MOUTH + 0.2), Vector2(65.3, MOUTH + 0.2), 6.25, 6.25, 1.2)
	var n := 12
	for i in n:
		var v0 := lerpf(A, MOUTH, float(i) / n); var v1 := lerpf(A, MOUTH, float(i + 1) / n)
		s.quad("st_subfloor", Vector3(PU - HALF, FLOOR, v0), Vector3(PU + HALF, FLOOR, v0), Vector3(PU + HALF, FLOOR, v1), Vector3(PU - HALF, FLOOR, v1), Vector3.UP)
		for e: float in [-1.0, 1.0]:
			s.quad("st_cream_sign", Vector3(PU + HALF * e, FLOOR, v0), Vector3(PU + HALF * e, FLOOR, v1), Vector3(PU + HALF * e, FLOOR + SPRING, v1), Vector3(PU + HALF * e, FLOOR + SPRING, v0), Vector3(-e, 0, 0))
			s.quad("st_ring_sign", Vector3(PU + (HALF - 0.01) * e, FLOOR, v0), Vector3(PU + (HALF - 0.01) * e, FLOOR, v1), Vector3(PU + (HALF - 0.01) * e, FLOOR + 0.22, v1), Vector3(PU + (HALF - 0.01) * e, FLOOR + 0.22, v0), Vector3(-e, 0, 0), false)
		for j in arc.size() - 1:
			var a: Vector2 = arc[j]; var b: Vector2 = arc[j + 1]
			var m := (a + b) * 0.5
			s.quad("st_arch", Vector3(PU + a.x, FLOOR + a.y, v0), Vector3(PU + b.x, FLOOR + b.y, v0), Vector3(PU + b.x, FLOOR + b.y, v1), Vector3(PU + a.x, FLOOR + a.y, v1), Vector3(-m.x, SPRING - 0.6 - m.y, 0))
	for v in [-9.5, -13.5, -17.5, -21.5, -25.5]:
		_box(s, PU - 0.07, PU + 0.07, v - 0.6, v + 0.6, FLOOR + CROWN - 0.09, FLOOR + CROWN - 0.02, "st_tube_lamp", false)
	# the ground over it: what the railway lies on
	var hu := 8
	var top_at := func(i: int, v: float) -> float: return maxf(_g(PU - 2.0 + 4.0 * i / hu, v) + 0.012, FLOOR + CROWN + 0.12)
	var vn := 42
	for j in vn:
		var v0 := lerpf(-7.05, MOUTH + 0.05, float(j) / vn); var v1 := lerpf(-7.05, MOUTH + 0.05, float(j + 1) / vn)
		for i in hu:
			var u0 := PU - 2.0 + 4.0 * i / hu; var u1 := PU - 2.0 + 4.0 * (i + 1) / hu
			s.quad("st_ballast", Vector3(u0, top_at.call(i, v0), v0), Vector3(u1, top_at.call(i + 1, v0), v0), Vector3(u1, top_at.call(i + 1, v1), v1), Vector3(u0, top_at.call(i, v1), v1), Vector3.UP)
		for i: int in [0, hu]:
			var u := PU - 2.0 + 4.0 * i / hu
			s.quad("st_arch", Vector3(u, 3.3, v0), Vector3(u, 3.3, v1), Vector3(u, top_at.call(i, v1), v1), Vector3(u, top_at.call(i, v0), v0), Vector3(-1.0 if i == 0 else 1.0, 0, 0))
	# the way out to Station Road
	var end := _g(PU, -35.0) + 0.02
	var f := func(v: float) -> float: return lerpf(FLOOR, end, clampf((v - MOUTH) / (-34.8 - MOUTH), 0.0, 1.0))
	for i in 6:
		var v0 := lerpf(MOUTH, -34.8, i / 6.0); var v1 := lerpf(MOUTH, -34.8, (i + 1) / 6.0)
		var y0: float = f.call(v0); var y1: float = f.call(v1)
		s.quad("st_subfloor", Vector3(PU - HALF, y0, v0), Vector3(PU + HALF, y0, v0), Vector3(PU + HALF, y1, v1), Vector3(PU - HALF, y1, v1), Vector3.UP)
		for e: float in [-1.0, 1.0]:
			var w := PU + (HALF + 0.175) * e
			var t0 := _rim(w, v0); var t1 := _rim(w, v1)
			s.wall("st_arch", Vector2(w, v0), Vector2(w, v1), 0.175, y0 - 0.4, y1 - 0.4, t0, t1, "st_coping")
			_rail(s, Vector2(w, v0), Vector2(w, v1), t0 + 0.08, t1 + 0.08)
			s.bar("st_handrail_metal", Vector3(PU + (HALF - 0.09) * e, y0 + 0.95, v0), Vector3(PU + (HALF - 0.09) * e, y1 + 0.95, v1), 0.024)
	_lay(s, PU - 1.9, PU + 1.9, -34.8, -36.0, end)
	for u: float in [PU - 0.6, PU + 0.6]: _bollard(s, u, -35.6)
	for q in [[-9.6, 1.0], [-14.6, -1.0], [-19.6, 1.0], [-24.6, -1.0]]:
		murals.append([Vector3(PU + HALF * q[1], FLOOR + 0.34, q[0]), Vector3(3.4, 1.12, 0), q[1]])


# ---------------------------------------------------------------------------------------------- the murals

const INK := {"night": "#2a1846", "plum": "#46246e", "violet": "#6d3fa6", "lilac": "#a884d6", "mist": "#dccdf0",
	"deep": "#0b474c", "teal": "#14807f", "sea": "#2fb0a6", "foam": "#8fdcd0", "pale": "#dff5ef", "cream": "#f6f0df"}


## A painted panel in a steel frame. q: [corner (u, height, v), size, 0 on the retaining wall, 1 or -1 on the passage's sides].
## Paint is flat shapes with a colour in each corner, one hair over the other: no picture file, sharp at any distance.
static func _mural(k: Landmarks.Kit, q: Array, which: int) -> Node3D:
	var w: float = q[1].x
	var h: float = q[1].y
	var art := Art.new(w, h)
	match which % 4:
		0: _tide(art)
		1: _line(art)
		2: _marsh(art)
		3: _tiles(art, which)
	art.frame()
	var mi := MeshInstance3D.new()
	mi.name = "Mural %d" % which
	mi.mesh = art.mesh()
	mi.material_override = Art.paint()
	mi.visibility_range_end = 110.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c: Vector3 = q[0]
	var turn := 0.0
	if q[2] != 0.0: turn = -PI * 0.5 * float(q[2])
	var b := k.basis() * Basis(Vector3.UP, turn)
	var o := k.at(c.x, c.y - k.y0, c.z)
	if q[2] > 0.0: o = k.at(c.x, c.y - k.y0, c.z - w * 0.5)
	elif q[2] < 0.0: o = k.at(c.x, c.y - k.y0, c.z + w * 0.5)
	mi.transform = Transform3D(b, o + b.z * 0.02)
	return mi


class Art:
	var w: float
	var h: float
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var z := 0.0
	var box: PackedVector2Array
	static var _paint: StandardMaterial3D

	func _init(w_: float, h_: float) -> void:
		w = w_
		h = h_
		box = PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)])

	static func paint() -> StandardMaterial3D:
		if _paint == null:
			_paint = StandardMaterial3D.new()
			_paint.vertex_color_use_as_albedo = true
			_paint.vertex_color_is_srgb = true
			_paint.roughness = 0.6
			_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		return _paint

	func fill(pts: PackedVector2Array, ink: String, over := false) -> void:
		z += 0.0012
		var col := Color(String(INK[ink]))
		for piece: PackedVector2Array in ([pts] if over else Geometry2D.intersect_polygons(pts, box)):
			var ix := Geometry2D.triangulate_polygon(piece)
			for i in range(0, ix.size(), 3):
				var a := piece[ix[i]]; var b := piece[ix[i + 1]]; var d := piece[ix[i + 2]]
				var t := [a, b, d] if (b - a).cross(d - a) < 0.0 else [a, d, b]      # clockwise seen from the front
				for p: Vector2 in t:
					v.append(Vector3(p.x, p.y, z)); c.append(col)

	func disc(at: Vector2, r: float, ink: String, n := 40) -> void:
		var p := PackedVector2Array()
		for i in n: p.append(at + Vector2.from_angle(TAU * i / n) * r)
		fill(p, ink)

	func ring(at: Vector2, r0: float, r1: float, ink: String, a0 := 0.0, a1 := TAU) -> void:
		var n := 32
		for i in n:
			var a := lerpf(a0, a1, float(i) / n); var b := lerpf(a0, a1, float(i + 1) / n)
			z -= 0.0012 if i > 0 else 0.0
			fill(PackedVector2Array([at + Vector2.from_angle(a) * r0, at + Vector2.from_angle(a) * r1, at + Vector2.from_angle(b) * r1, at + Vector2.from_angle(b) * r0]), ink)

	func rect(x0: float, y0: float, x1: float, y1: float, ink: String) -> void:
		fill(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]), ink)

	## Everything under a curve.
	func under(f: Callable, ink: String) -> void:
		var p := PackedVector2Array([Vector2(w, -0.01), Vector2(0, -0.01)])
		for i in 49: p.append(Vector2(w * i / 48.0, f.call(w * i / 48.0)))
		fill(p, ink)

	func stroke(a: Vector2, b: Vector2, t0: float, t1: float, ink: String) -> void:
		var s := (b - a).normalized().orthogonal() * 0.5
		fill(PackedVector2Array([a - s * t0, b - s * t1, b + s * t1, a + s * t0]), ink)

	func frame() -> void:
		const T := 0.05
		for r in [[-T, -T, w + T, 0.0], [-T, h, w + T, h + T], [-T, 0.0, 0.0, h], [w, 0.0, w + T, h]]:
			fill(PackedVector2Array([Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], r[3]), Vector2(r[0], r[3])]), "night", true)

	func mesh() -> ArrayMesh:
		var n := PackedVector3Array()
		n.resize(v.size())
		n.fill(Vector3.BACK)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return am


## The river: a low sun, sails, and the tide in bands.
static func _tide(a: Art) -> void:
	a.rect(0, 0, a.w, a.h, "mist")
	var sun := Vector2(a.w * 0.68, a.h * 0.62)
	for r in [[0.62, "lilac"], [0.47, "violet"], [0.33, "lilac"], [0.2, "cream"]]: a.disc(sun, a.h * r[0], r[1])
	for b in [[0.2, 0.46, 0.34, "plum", "violet"], [0.43, 0.4, 0.22, "night", "plum"], [0.88, 0.42, 0.26, "plum", "night"]]:
		var o := Vector2(a.w * b[0], a.h * b[1])
		var s: float = a.h * b[2]
		a.stroke(o, o + Vector2(0, s * 1.7), 0.02, 0.012, "night")
		a.fill(PackedVector2Array([o + Vector2(0.02, 0.05) * s, o + Vector2(0.95, 0.1) * s, o + Vector2(0.75, 1.5) * s, o + Vector2(0.03, 1.15) * s]), b[3])
		a.fill(PackedVector2Array([o + Vector2(-0.03, 0.08) * s, o + Vector2(-0.03, 1.5) * s, o + Vector2(-0.7, 0.1) * s]), b[4])
		a.fill(PackedVector2Array([o + Vector2(-0.9, 0.0) * s, o + Vector2(1.05, 0.03) * s, o + Vector2(0.85, -0.28) * s, o + Vector2(-0.7, -0.28) * s]), "night")
	var i := 0
	for ink in ["foam", "sea", "teal", "deep", "plum"]:
		var y: float = a.h * (0.42 - i * 0.085); var ph := i * 1.7; var l := 2.6 + i * 0.7
		a.under(func(x: float) -> float: return y + sin(x * l + ph) * a.h * 0.035 + absf(sin(x * l * 0.5 + ph)) * a.h * 0.02, ink)
		i += 1
	for g in [[0.1, 0.86, 1.0], [0.25, 0.78, 0.7], [0.36, 0.9, 0.8]]:
		var o := Vector2(a.w * g[0], a.h * g[1])
		for e: float in [-1.0, 1.0]:
			a.stroke(o, o + Vector2(0.09 * e, 0.05) * g[2], 0.022, 0.014, "deep")
			a.stroke(o + Vector2(0.09 * e, 0.05) * g[2], o + Vector2(0.18 * e, 0.02) * g[2], 0.014, 0.002, "deep")


## A small train on a long viaduct among hills at dusk.
static func _line(a: Art) -> void:
	a.rect(0, 0, a.w, a.h, "plum")
	for i in 5: a.rect(0, 0, a.w, a.h * (0.9 - i * 0.11), ["violet", "lilac", "mist", "foam", "sea"][i])
	for i in 9: a.disc(Vector2(fposmod(i * 0.619, 1.0) * a.w, a.h * (0.93 - 0.05 * (i % 3))), 0.012 + 0.006 * (i % 2), "cream", 8)
	a.under(func(x: float) -> float: return a.h * (0.52 + 0.13 * sin(x * 1.5 + 0.6)), "teal")
	a.under(func(x: float) -> float: return a.h * (0.42 + 0.1 * sin(x * 2.3 + 2.4)), "deep")
	var y := a.h * 0.44
	a.rect(0, y - 0.07, a.w, y, "cream")
	var n := 9
	for i in n + 1:
		var x := a.w * i / n
		a.rect(x - 0.045, 0, x + 0.045, y - 0.06, "cream")
		if i < n:
			for e: float in [-1.0, 1.0]:
				var m := x + a.w * 0.5 / n
				var r := a.w * 0.5 / n - 0.045
				var p := PackedVector2Array([Vector2(m + r * e, y - 0.05)])
				for j in 9: p.append(Vector2(m + sin(PI * 0.5 * j / 8.0) * r * e, y - 0.07 - r * 0.75 * (1.0 - cos(PI * 0.5 * j / 8.0))))
				a.fill(p, "cream")
	for i in 3:
		var x := a.w * 0.2 + i * 0.66
		a.fill(PackedVector2Array([Vector2(x, y + 0.03), Vector2(x + 0.62, y + 0.03), Vector2(x + (0.6 if i == 2 else 0.62), y + 0.13), Vector2(x + (0.5 if i == 2 else 0.62), y + 0.23), Vector2(x, y + 0.23)]), "night")
		a.rect(x, y + 0.055, x + 0.6, y + 0.08, "sea")
		for j in 4: a.rect(x + 0.06 + j * 0.125, y + 0.115, x + 0.145 + j * 0.125, y + 0.19, "foam")
		for j in [0.1, 0.5]: a.disc(Vector2(x + j, y + 0.025), 0.03, "night", 12)
	a.under(func(x: float) -> float: return a.h * (0.14 + 0.05 * sin(x * 3.1 + 1.0)), "night")


## The marsh: a wading bird among reeds before a big moon.
static func _marsh(a: Art) -> void:
	a.rect(0, 0, a.w, a.h, "deep")
	var moon := Vector2(a.w * 0.4, a.h * 0.6)
	for r in [[0.75, "teal"], [0.6, "sea"], [0.46, "foam"], [0.33, "pale"]]: a.disc(moon, a.h * r[0], r[1], 48)
	a.under(func(x: float) -> float: return a.h * (0.2 + 0.025 * sin(x * 4.0)), "violet")
	for i in 6: a.stroke(Vector2(a.w * (0.08 + i * 0.16), a.h * (0.06 + 0.05 * (i % 2))), Vector2(a.w * (0.17 + i * 0.16), a.h * (0.06 + 0.05 * (i % 2))), 0.016, 0.016, "lilac")
	var o := Vector2(a.w * 0.42, a.h * 0.42)                       # the bird: body, neck, head, bill, legs
	var s := a.h * 0.5
	for e: float in [-0.03, 0.09]: a.stroke(o + Vector2(e, 0.0) * s, o + Vector2(e + 0.02, -0.6) * s, 0.02, 0.014, "night")
	a.fill(PackedVector2Array([o + Vector2(-0.5, -0.1) * s, o + Vector2(-0.2, -0.13) * s, o + Vector2(0.16, -0.04) * s, o + Vector2(0.27, 0.13) * s, o + Vector2(0.14, 0.26) * s, o + Vector2(-0.15, 0.16) * s]), "plum")
	a.fill(PackedVector2Array([o + Vector2(-0.42, -0.06) * s, o + Vector2(0.02, -0.02) * s, o + Vector2(0.1, 0.12) * s, o + Vector2(-0.12, 0.1) * s]), "lilac")
	var neck := [Vector2(0.2, 0.18), Vector2(0.32, 0.36), Vector2(0.24, 0.52), Vector2(0.2, 0.68), Vector2(0.28, 0.8)]
	for i in 4:
		a.stroke(o + neck[i] * s, o + neck[i + 1] * s, 0.075 - i * 0.011, 0.064 - i * 0.011, "plum")
		a.disc(o + neck[i + 1] * s, 0.032 - i * 0.004, "plum", 14)
	a.disc(o + Vector2(0.3, 0.81) * s, 0.045, "plum", 18)
	a.fill(PackedVector2Array([o + Vector2(0.32, 0.86) * s, o + Vector2(0.33, 0.77) * s, o + Vector2(0.72, 0.75) * s]), "cream")
	a.fill(PackedVector2Array([o + Vector2(0.3, 0.87) * s, o + Vector2(0.02, 0.9) * s, o + Vector2(0.26, 0.82) * s]), "night")
	a.disc(o + Vector2(0.32, 0.82) * s, 0.01, "pale", 8)
	for i in 17:
		var t := fposmod(i * 0.381, 1.0)
		if t > 0.3 and t < 0.6: continue
		var b := Vector2(a.w * t, 0.0); var u := b + Vector2(0.12 * sin(i * 2.1), a.h * (0.5 + 0.3 * fposmod(i * 0.73, 1.0)))
		a.stroke(b, u, 0.024, 0.007, ["night", "plum", "sea"][i % 3])
		if i % 2 == 0: a.stroke(u - Vector2(0, 0.12), u + Vector2(0.004, 0.03), 0.034, 0.03, "lilac")


## Quarter rounds laid as tiles, each turned another way.
static func _tiles(a: Art, seed_: int) -> void:
	a.rect(0, 0, a.w, a.h, "pale")
	var rows := 4
	var t := a.h / rows
	var cols := ceili(a.w / t)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + seed_
	var inks := ["night", "plum", "violet", "lilac", "deep", "teal", "sea", "foam"]
	for y in rows:
		for x in cols:
			var o := Vector2(x, y) * t
			var g := rng.randi_range(0, 7)
			a.rect(o.x, o.y, o.x + t, o.y + t, inks[g])
			var turn := rng.randi_range(0, 3)
			var c: Vector2 = o + [Vector2.ZERO, Vector2(t, 0), Vector2(t, t), Vector2(0, t)][turn]
			var e: String = inks[(g + rng.randi_range(2, 6)) % 8]
			a.ring(c, 0.0, t, e, turn * PI * 0.5, turn * PI * 0.5 + PI * 0.5)
			if rng.randf() < 0.7: a.ring(c, t * 0.3, t * 0.62, "cream" if rng.randf() < 0.5 else inks[(g + 1) % 8], turn * PI * 0.5, turn * PI * 0.5 + PI * 0.5)
