extends RefCounted
## Strood station, the building of 2017 on Canal Road: red brick below, pale panels above, a flat dark roof that hangs
## over, a glazed ticket hall with sliding doors to the forecourt and to platform 1, so one can walk right through.
## Shape from the mapped outline; colours and layout looked at by eye. The entrance stands where the map has its steps.
## Kit axes: u along the front (to the right seen from the forecourt), v out of the building, 0 = front wall.

const Ground := preload("res://scripts/lm_strood_ground.gd")
const FIRST := Vector2(-2060.4, -715.0)      # first point of the mapped outline: the generic building is left out
const L := -15.8
const R := 15.8
const BACK := -9.2
const DOOR := 3.0                            # middle of the entrance
const GL := -2.4                             # the glass front runs from here
const GR := 8.4
const TOP := 4.3                             # under the roof at the front; it falls to LOW over the platform
const LOW := 3.3


static func build() -> Node3D:
	for n in ["st_floor", "st_signface", "st_roof", "st_frame", "st_rail", "st_steel", "st_yellow", "st_ceiling", "st_sign", "st_paper", "st_green", "st_iron", "st_blue", "st_line", "st_sand", "st_pale"]:
		_flat(n)
	var k := LmStrood._kit(Vector2(-2064.3, -697.85), Vector2(0.690, -0.724), 6.76)
	var brick := LmStrood.m("brick_mod")
	var stone := LmStrood.m("rag_grey")
	var b := LmStrood._blk
	# floor and the step in front, ceiling, roof
	b.call(k, L, R, BACK, 0.0, -0.8, 0.16, "st_floor")
	b.call(k, GL - 1.0, GR + 1.0, 0.0, 1.5, -0.8, 0.08, "st_floor")
	b.call(k, GL - 1.0, GR + 1.0, 1.5, 2.3, -0.8, -0.06, "st_floor")      # two low steps down to the forecourt
	b.call(k, DOOR - 2.2, DOOR + 2.2, BACK - 1.0, BACK, -0.8, 0.02, "st_floor")
	b.call(k, L + 0.3, R - 0.3, BACK + 0.3, -0.3, 3.05, 3.12, "st_ceiling", false)
	LmStrood._lean(k, L - 0.6, R + 0.6, BACK - 2.6, LOW - 0.1, 1.5, TOP + 0.4, "st_roof")
	b.call(k, L - 0.62, R + 0.62, 1.55, 1.63, TOP + 0.08, TOP + 0.5, "st_frame", false)
	# solid walls: front left and right of the glass, both ends, the back beside the platform doors
	for w in [[L, GL, -0.3, 0.0], [GR, R, -0.3, 0.0], [L, DOOR - 2.2, BACK, BACK + 0.3], [DOOR + 2.2, R, BACK, BACK + 0.3]]:
		b.call(k, w[0], w[1], w[2], w[3], 0.0, 2.55, brick)
		b.call(k, w[0], w[1], w[2], w[3], 2.55, TOP if w[3] == 0.0 else LOW - 0.05, "st_signface")
	for u in [L, R - 0.3]:                   # the ends: stone below, panels above that follow the roof
		b.call(k, u, u + 0.3, BACK, 0.0, -0.4, 2.55, stone)
		for i in 12:
			b.call(k, u + 0.02, u + 0.28, BACK * (i + 1) / 12.0, BACK * i / 12.0, 2.55, lerpf(TOP, LOW, (i + 0.6) / 12.0), "st_signface", i == 0)
	for u in range(1, 8):                    # joints between the panels
		b.call(k, L + u * 1.65 - 0.012, L + u * 1.65 + 0.012, 0.0, 0.012, 2.6, TOP, "st_iron", false)
		if GR + u * 1.65 < R:
			b.call(k, GR + u * 1.65 - 0.012, GR + u * 1.65 + 0.012, 0.0, 0.012, 2.6, TOP, "st_iron", false)
	for u in [L, R]:                         # stone at the corners
		b.call(k, u - 0.3, u + 0.3, -0.7, 0.14, -0.4, 2.62, stone)
	_glazing(k, GL, GR, 0.0, DOOR, TOP)
	_glazing(k, DOOR - 2.2, DOOR + 2.2, BACK + 0.15, DOOR, LOW)
	# canopy over the entrance
	b.call(k, GL - 0.4, GR + 0.6, 0.1, 1.5, 2.56, 2.64, "st_frame", false)
	for i in 12:
		b.call(k, GL - 0.3 + i * 1.0, GL - 0.2 + i * 1.0, 0.1, 1.6, 2.64, 2.72, "st_frame", false)
	# timetables, ticket machine and a staff door on the right; a notice board on the left
	b.call(k, GR + 1.0, GR + 4.2, 0.02, 0.08, 2.05, 2.25, "st_sign", false)
	for i in 3:
		b.call(k, GR + 1.1 + i * 1.05, GR + 1.95 + i * 1.05, 0.02, 0.09, 0.95, 1.95, "st_frame", false)
		b.call(k, GR + 1.17 + i * 1.05, GR + 1.88 + i * 1.05, 0.08, 0.1, 1.02, 1.88, "st_paper", false)
	b.call(k, GR + 4.7, GR + 5.4, 0.0, 0.3, 0.2, 1.95, "st_frame")
	b.call(k, GR + 4.76, GR + 5.34, 0.29, 0.32, 1.62, 1.88, "st_green", false)
	b.call(k, GR + 4.85, GR + 5.25, 0.29, 0.32, 1.1, 1.5, "glass", false)
	b.call(k, L + 7.6, L + 10.8, 0.02, 0.08, 2.05, 2.25, "st_sign", false)
	for i in 3:
		b.call(k, L + 7.7 + i * 1.05, L + 8.55 + i * 1.05, 0.02, 0.1, 0.95, 1.95, "st_paper", false)
	_hall(k)
	_forecourt(k)
	var root := Landmarks._batch(k, "Strood station")
	for s in [[DOOR, 3.42, 0.12, "STROOD", 150, 0.0], [DOOR, 2.62, BACK - 0.05, "STROOD", 90, PI], [R + 0.04, 1.75, -4.2, "STROOD", 150, PI * 0.5]]:
		var lb := Label3D.new()
		lb.text = s[3]
		lb.font_size = 160
		lb.pixel_size = 0.0052 if s[4] == 150 else 0.003
		lb.outline_size = 14
		lb.outline_modulate = Color(0.95, 0.95, 0.93)
		lb.modulate = Color(0.95, 0.95, 0.93)
		lb.shaded = false
		lb.double_sided = false
		lb.transform = Transform3D(k.basis() * Basis(Vector3.UP, s[5]), k.at(s[0], s[1] + 0.32, s[2]))
		lb.visibility_range_end = 250.0
		root.add_child(lb)
	var rs: GDScript = load("res://scripts/rail_sign.gd")
	var post: Node3D = rs.build("post", "Strood")
	var pp := k.at(R + 1.6, 0.0, 1.6); pp.y = Ground.under(pp.x, pp.z)
	post.transform = Transform3D(k.basis() * Basis(Vector3.UP, 0.5), pp)
	root.add_child(post)
	var wall: Node3D = rs.build("wall")
	wall.transform = Transform3D(k.basis(), k.at(GL - 1.1, 3.4, 0.02))
	root.add_child(wall)
	for v in [[0.0, "front"], [BACK + 0.15, "platform"]]:
		var d := preload("res://scripts/sliding_doors.gd").new()
		d.name = "Doors_" + str(v[1])
		d.transform = Transform3D(k.basis(), k.at(DOOR, 0.17, v[0]))
		root.add_child(d)
	for u in [-9.0, 0.5, 5.5, 12.0]:
		var o := OmniLight3D.new()
		o.position = k.at(u, 2.8, BACK * 0.5)
		o.light_energy = 1.3
		o.omni_range = 8.5
		o.light_color = Color(1.0, 0.97, 0.9)
		o.distance_fade_enabled = true
		o.distance_fade_begin = 45.0
		o.distance_fade_length = 15.0
		root.add_child(o)
	return root


static func _flat(n: String) -> void:
	const C := {"st_floor": ["#a9aaa6", 0.55], "st_signface": ["#e6e7e4", 0.55], "st_roof": ["#33373b", 0.6], "st_frame": ["#3a3e42", 0.45], "st_rail": ["#2f6fb8", 0.45], "st_steel": ["#b9bcbd", 0.35],
		"st_yellow": ["#d9b22b", 0.6], "st_ceiling": ["#eceae4", 0.8], "st_sign": ["#22305a", 0.6], "st_paper": ["#f3f2ec", 0.8], "st_green": ["#5fae3a", 0.6], "st_iron": ["#5a6066", 0.6], "st_blue": ["#5f8fae", 0.85], "st_line": ["#dcdcd4", 0.85], "st_sand": ["#b9ab91", 0.9], "st_pale": ["#aab6bd", 0.5]}
	if Landmarks._mats.has(n): return
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(String(C[n][0])); sm.roughness = C[n][1]
	Landmarks._mats[n] = sm
	if not Landmarks._mats.has("st_glass"):
		var g := StandardMaterial3D.new()
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.albedo_color = Color(0.55, 0.66, 0.7, 0.22); g.roughness = 0.08; g.metallic_specular = 0.7
		Landmarks._mats["st_glass"] = g


## Glass wall from u0 to u1 at v, with an opening of 2.2 m for the doors round `door`.
static func _glazing(k: Landmarks.Kit, u0: float, u1: float, v: float, door: float, top: float) -> void:
	var b := LmStrood._blk
	for p in [[u0, door - 1.1], [door + 1.1, u1]]:
		b.call(k, p[0], p[1], v - 0.13, v - 0.09, 0.16, top, "st_glass")
		var n := maxi(1, roundi((p[1] - p[0]) / 1.7))
		for i in n + 1:
			var u := lerpf(p[0], p[1], float(i) / n)
			b.call(k, u - 0.04, u + 0.04, v - 0.18, v - 0.02, 0.1, top, "st_frame", false)
	b.call(k, door - 1.1, door + 1.1, v - 0.13, v - 0.09, 2.5, top, "st_glass", false)
	for h in [0.14, 2.45, top - 0.1]:
		for p in ([[u0, door - 1.1], [door + 1.1, u1]] if h < 1.0 else [[u0, u1]]):
			b.call(k, p[0], p[1], v - 0.19, v - 0.01, h, h + 0.1, "st_frame", false)


## Inside: ticket window, gates before the platform doors, two machines, seats, a departure board.
static func _hall(k: Landmarks.Kit) -> void:
	var b := LmStrood._blk
	b.call(k, GL - 0.15, GL, BACK, 0.0, 0.16, 3.06, "st_signface")          # offices on the left
	b.call(k, GL, GL + 0.05, -6.4, -3.2, 1.2, 2.3, "glass", false)
	b.call(k, GL, GL + 0.45, -6.6, -3.0, 1.05, 1.15, "st_frame")
	b.call(k, GL, GL + 0.06, -6.6, -3.0, 2.4, 2.75, "st_sign", false)
	b.call(k, GR + 4.0, GR + 4.15, BACK, 0.0, 0.16, 3.06, "st_signface")
	for i in 5:                                                           # ticket gates, the middle one wide and open
		var u: float = [-1.75, -0.65, 0.65, 1.55, 2.2][i] + DOOR
		b.call(k, u - 0.12, u + 0.12, -7.6, -6.2, 0.16, 1.15, "st_steel")
		b.call(k, u - 0.1, u + 0.1, -6.22, -6.17, 0.85, 1.05, "st_yellow", false)
	for s in [[GL, DOOR - 1.87], [DOOR + 2.32, GR + 4.0]]:
		b.call(k, s[0], s[1], -6.95, -6.88, 0.16, 1.25, "st_glass")
		b.call(k, s[0], s[1], -6.97, -6.86, 1.25, 1.31, "st_steel", false)
	for v in [-2.2, -3.4]:
		b.call(k, GR + 3.35, GR + 4.0, v - 0.4, v + 0.4, 0.16, 2.0, "st_frame")
		b.call(k, GR + 3.32, GR + 3.35, v - 0.3, v + 0.3, 1.1, 1.75, "glass", false)
	for i in 4:
		b.call(k, GR + 0.2 + i * 0.6, GR + 0.7 + i * 0.6, -1.0, -0.5, 0.58, 0.64, "st_iron")
		b.call(k, GR + 0.2 + i * 0.6, GR + 0.7 + i * 0.6, -0.55, -0.48, 0.64, 1.05, "st_iron", false)
	b.call(k, DOOR - 1.5, DOOR + 1.5, -6.5, -6.4, 2.4, 3.0, "st_frame", false)
	for i in 4:
		b.call(k, DOOR - 1.35, DOOR + 0.5 + (i % 2) * 0.5, -6.4, -6.39, 2.86 - i * 0.12, 2.91 - i * 0.12, "st_yellow", false)


## Paved forecourt laid on the ground, bays, bollards and the blue railings by the entrance.
static func _forecourt(k: Landmarks.Kit) -> void:
	_corner.clear()
	var pave := "st_paving"
	if not Landmarks._mats.has(pave): Landmarks._mats[pave] = Landmarks.pbr_like("PavingStones099", 0.5, Color("#e6cb98"))
	_drape(k, L - 0.5, R + 3.0, 0.0, 2.6, 0.06, pave)
	_drape(k, L - 0.5, R + 3.0, 2.6, 15.5, 0.05, _tarmac())
	for i in 4:
		var u := L + 1.5 + i * 3.1
		_drape(k, u, u + 0.1, 3.4, 8.2, 0.07, "st_line")
		if i < 3 and i != 1:
			_drape(k, u + 0.25, u + 2.85, 3.4, 8.2, 0.065, "st_blue")
	# kerb between paving and tarmac, yellow hatching at the corner by the fence, the taxi bay
	_drape(k, L - 0.5, R + 3.0, 2.55, 2.7, 0.07, "st_pale")
	for i in 7:
		_stripe(k, Vector2(R - 4.6 + i * 1.0, 3.2), Vector2(R - 5.6 + i * 1.0, 5.4), 0.13)
	for e in [[Vector2(R - 5.8, 3.1), Vector2(R + 1.6, 3.1)], [Vector2(R - 5.8, 5.5), Vector2(R + 1.6, 5.5)]]:
		_stripe(k, e[0], e[1], 0.1)
	for e in [[Vector2(GL + 0.5, 3.3), Vector2(R - 6.4, 3.3)], [Vector2(GL + 0.5, 5.5), Vector2(R - 6.4, 5.5)], [Vector2(GL + 0.5, 3.3), Vector2(GL + 0.5, 5.5)], [Vector2(R - 6.4, 3.3), Vector2(R - 6.4, 5.5)]]:
		_stripe(k, e[0], e[1], 0.1, "st_line")
	_word(k, "TAXIS", 5.0, 4.4)
	_slopes(k)
	_fence(k)
	_drape(k, R + 3.0, R + 20.0, -6.6, -3.4, 0.06, pave)
	_drape(k, R, R + 3.0, -6.6, 0.0, 0.06, pave)
	_drape(k, L + 1.5, L + 10.9, 8.2, 8.3, 0.07, "st_line")
	for i in 13:
		var u := GR - 0.2 + i * 0.75 if i > 5 else GL + i * 0.0
		if i <= 5: continue
		_post(k, u, 2.35, "st_steel", 0.07)
	for i in 5:
		_post(k, L + 1.5 + i * 2.2, 2.35, "st_steel", 0.07)
	for s in [[GL - 1.0, DOOR - 1.6], [DOOR + 1.6, GR + 1.0]]:
		for h in [0.55, 1.0]:
			LmStrood._blk(k, s[0], s[1], 2.5, 2.56, h, h + 0.06, "st_rail")
		for i in 3:
			var u := lerpf(s[0], s[1], i / 2.0)
			LmStrood._blk(k, u - 0.03, u + 0.03, 2.5, 2.56, 0.0, 1.05, "st_rail", false)


## At its open edges the paving slopes down into the ground. (Sheets and slopes are solid with the tile: lm_strood_ground.gd.)
static func _slopes(k: Landmarks.Kit) -> void:
	var f := Ground.sheets()
	for m: String in f:
		if not m.begins_with("slope ") or f[m].is_empty(): continue
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p: Vector3 in f[m]: st.set_normal(Vector3.UP); st.add_vertex(p)
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = Landmarks.mat(m.trim_prefix("slope "))
		k.root.add_child(mi)


## A word painted on the tarmac: its letters cut small enough to follow it.
static func _word(k: Landmarks.Kit, text: String, u: float, v: float) -> void:
	var tm := TextMesh.new()
	tm.text = text; tm.font_size = 48; tm.pixel_size = 0.03; tm.curve_step = 2.0; tm.depth = 0.0
	var f := tm.get_faces()
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	while n < f.size():
		var a := f[n]; var b := f[n + 1]; var c := f[n + 2]; n += 3
		var la := b.distance_to(c); var lb := c.distance_to(a); var lc := a.distance_to(b)
		if maxf(la, maxf(lb, lc)) > 0.35:                 # halve the longest side
			if la >= lb and la >= lc: f.append_array([a, b, (b + c) * 0.5, a, (b + c) * 0.5, c])
			elif lb >= lc: f.append_array([b, c, (c + a) * 0.5, b, (c + a) * 0.5, a])
			else: f.append_array([c, a, (a + b) * 0.5, c, (a + b) * 0.5, b])
			continue
		for t: Vector3 in [a, b, c]:
			var p := k.at(u + t.x, 0.0, v - t.y); p.y = _bed(k, u + t.x, v - t.y) + 0.02
			st.set_normal(Vector3.UP); st.add_vertex(p)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.albedo_color = Color(0.82, 0.82, 0.78); sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = sm
	k.root.add_child(mi)


## A painted line on the tarmac from a to b (u, v).
static func _stripe(k: Landmarks.Kit, a: Vector2, b: Vector2, w: float, mat := "st_yellow") -> void:
	var n := maxi(1, ceili(a.distance_to(b) / 0.4)); var side := (b - a).normalized().orthogonal() * w * 0.5
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q := func(t: float, s: float) -> Vector3:
		var o := a.lerp(b, t) + side * s; var p := k.at(o.x, 0.0, o.y); p.y = _bed(k, o.x, o.y) + 0.02; return p
	for i in n:
		var p0: Vector3 = q.call(float(i) / n, -1.0); var p1: Vector3 = q.call(float(i + 1) / n, -1.0); var p2: Vector3 = q.call(float(i + 1) / n, 1.0); var p3: Vector3 = q.call(float(i) / n, 1.0)
		for t in ([p0, p2, p1, p0, p3, p2] if mat == "st_line" else [p0, p1, p2, p0, p2, p3]): st.set_normal(Vector3.UP); st.add_vertex(t)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	var dm: StandardMaterial3D = Landmarks._mats[mat].duplicate(); dm.cull_mode = BaseMaterial3D.CULL_DISABLED; mi.material_override = dm
	k.root.add_child(mi)


static var _corner := {}                              # heights of the sheet's corners, for one building of the station


## The tarmac as it is drawn at (u, v): the sheet laid by _forecourt(), whose corners stand 1.5 m apart. Paint lies on this.
static func _bed(k: Landmarks.Kit, u: float, v: float) -> float:
	var u0 := L - 0.5; var u1 := R + 3.0; var v0 := 2.6; var v1 := 15.5
	var nu := ceili((u1 - u0) / 1.5); var nv := ceili((v1 - v0) / 1.5)
	var x := clampf((u - u0) / (u1 - u0) * nu, 0.0, nu - 0.001); var y := clampf((v - v0) / (v1 - v0) * nv, 0.0, nv - 0.001)
	var i := int(x); var j := int(y); x -= i; y -= j
	var c := []
	for e in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
		if not _corner.has(e): _corner[e] = _top(k.at(lerpf(u0, u1, float(e.x) / nu), 0.0, lerpf(v0, v1, float(e.y) / nv))) + 0.11
		c.append(_corner[e])
	return c[0] + (c[1] - c[0]) * x + (c[2] - c[1]) * y if x >= y else c[0] + (c[2] - c[3]) * x + (c[3] - c[0]) * y


static func _top(p: Vector3) -> float:
	return Ground.top(p.x, p.z)


static func _post(k: Landmarks.Kit, u: float, v: float, mat: String, r: float) -> void:
	var p := k.at(u, 0.0, v)
	var h := Ground.under(p.x, p.z) - k.y0
	k.cyl(u, h - 0.1, v, r, r, 1.1, mat, 10)
	k.cyl(u, h + 0.82, v, r + 0.006, r + 0.006, 0.1, "st_yellow", 10)


static func _tarmac() -> String:
	if not Landmarks._mats.has("st_tarmac"): Landmarks._mats["st_tarmac"] = Landmarks.pbr_like("Concrete048", 0.7, Color("#4a4b4c"))
	return "st_tarmac"


## A thin sheet that follows the ground, in slabs of about 1.5 m, `up` metres above it.
static func _drape(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, up: float, mat: String) -> void:
	var paint := v0 > 3.0 and mat in ["st_line", "st_blue"] or mat == "st_pale"
	var step := 0.5 if paint and mat != "st_pale" else 1.5
	var nu := maxi(1, ceili((u1 - u0) / step)); var nv := maxi(1, ceili((v1 - v0) / step))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q := func(i: int, j: int) -> Vector3:
		var p := k.at(lerpf(u0, u1, float(i) / nu), 0.0, lerpf(v0, v1, float(j) / nv))
		p.y = _bed(k, lerpf(u0, u1, float(i) / nu), lerpf(v0, v1, float(j) / nv)) + up - 0.045 if paint else _top(p) + up + 0.06
		return p
	for i in nu:
		for j in nv:
			var a: Vector3 = q.call(i, j); var b2: Vector3 = q.call(i + 1, j); var c: Vector3 = q.call(i + 1, j + 1); var d: Vector3 = q.call(i, j + 1)
			for t in [a, b2, c, a, c, d]: st.set_normal(Vector3.UP); st.add_vertex(t)
	st.index()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = Landmarks.mat(mat)
	k.root.add_child(mi)


## The palisade fence on its low brick wall between the forecourt and platform 1, on the right of the building.
static func _fence(k: Landmarks.Kit) -> void:
	var u := R
	while u < R + 20.0:
		var p := k.at(u + 1.0, 0.0, -6.8)
		var h := Ground.under(p.x, p.z) - k.y0
		LmStrood._blk(k, u, u + 2.0, -7.0, -6.65, h - 0.5, h + 0.75, LmStrood.m("brick_mod"))
		LmStrood._blk(k, u, u + 2.0, -6.85, -6.8, h + 1.0, h + 1.06, "st_pale", false)
		LmStrood._blk(k, u, u + 2.0, -6.85, -6.8, h + 2.2, h + 2.26, "st_pale", false)
		LmStrood._blk(k, u, u + 2.0, -6.84, -6.82, h + 0.75, h + 0.76, "st_pale")
		for tri in [[0, 1, 2], [0, 2, 3]]:      # solid up to the top, nothing drawn
			var c4 := [k.at(u, h + 0.7, -6.82), k.at(u + 2.0, h + 0.7, -6.82), k.at(u + 2.0, h + 2.5, -6.82), k.at(u, h + 2.5, -6.82)]
			for t in tri: k.shapes.append(c4[t])
		for i in 12:
			LmStrood._blk(k, u + 0.04 + i * 0.1667, u + 0.11 + i * 0.1667, -6.8, -6.775, h + 0.72, h + 2.55, "st_pale", false)
		u += 2.0
