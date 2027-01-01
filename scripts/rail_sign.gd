extends RefCounted
## One rail sign for every station: our own design, a white train front over two rails on dark blue. No real logo.
##   var s: Node3D = load("res://scripts/rail_sign.gd").build("post", "Strood")
## "post"  : on a pole by the road, seen from both sides, 4.2 m high, solid
## "wall"  : a square panel, its back on the wall (z = 0), its middle at the origin
## "board" : a station name on two legs for a platform, seen from both sides, solid
## Origin on the ground (post, board); it faces +z. Each kind is one mesh with one shared material, plus the name.
const BLUE := Color("#173a5e")
const WHITE := Color("#f2f2ec")
const TEAL := Color("#2f9c95")
const POLE := Color("#8d9499")
const DARK := Color("#20303d")

static var _mesh := {}
static var _mat: StandardMaterial3D


static func build(kind: String, station := "") -> Node3D:
	var n := Node3D.new()
	n.name = "Rail sign " + station if station != "" else "Rail sign"
	var mi := MeshInstance3D.new()
	mi.mesh = _shape(kind); mi.material_override = _material(); mi.visibility_range_end = 420.0
	n.add_child(mi)
	match kind:
		"post":
			for back in [0.0, PI]: _name(n, station, Vector3(0, 2.62, 0.075), back, 0.0021, 1.02)
			_solid(n, Vector3(0.14, 4.2, 0.14), Vector3(0, 2.1, 0))
		"board":
			for back in [0.0, PI]: _name(n, station, Vector3(0.28, 1.75, 0.045), back, 0.0026, 1.75)
			_solid(n, Vector3(2.5, 2.1, 0.12), Vector3(0, 1.05, 0))
	return n


## A post beside a station's entrance: added to the station's model `root` (which stands at the world's origin) at (x, z), its
## foot on the ground or at height y, its name towards `face`.
static func post(root: Node3D, station: String, at: Vector2, face: Vector2, y := NAN) -> void:
	var s := build("post", station)
	s.position = Vector3(at.x, Terrain.ground(at.x, at.y) if is_nan(y) else y, at.y)
	s.rotation.y = atan2(face.x, face.y)
	root.add_child(s)


static func _material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.45
	return _mat


static func _name(n: Node3D, text: String, at: Vector3, turn: float, px: float, wide: float) -> void:
	if text == "": return
	var lb := Label3D.new()
	lb.text = text; lb.font_size = 128; lb.outline_size = 0; lb.modulate = WHITE * Color(0.92, 0.92, 0.92)
	var w := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x
	lb.pixel_size = minf(px, wide / maxf(w, 1.0))
	lb.shaded = true; lb.double_sided = false; lb.visibility_range_end = 120.0
	var b := Basis(Vector3.UP, turn)
	lb.transform = Transform3D(b, b * at)
	n.add_child(lb)


static func _solid(n: Node3D, size: Vector3, at: Vector3) -> void:
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = size; cs.shape = bs; cs.position = at
	sb.add_child(cs); n.add_child(sb)


static func _shape(kind: String) -> ArrayMesh:
	if _mesh.has(kind): return _mesh[kind]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"post":
			_box(st, Vector3(-0.05, 0.0, -0.05), Vector3(0.05, 4.2, 0.05), POLE)
			_box(st, Vector3(-0.6, 2.36, -0.06), Vector3(0.6, 4.1, 0.06), BLUE)
			_box(st, Vector3(-0.6, 2.3, -0.062), Vector3(0.6, 2.36, 0.062), TEAL)
			for t in [0.0, PI]: _icon(st, Vector3(0, 3.42, 0.06), t, 1.0)
		"wall":
			_box(st, Vector3(-0.6, -0.6, 0.0), Vector3(0.6, 0.6, 0.06), BLUE)
			_box(st, Vector3(-0.6, -0.66, 0.0), Vector3(0.6, -0.6, 0.062), TEAL)
			_icon(st, Vector3(0, 0.0, 0.06), 0.0, 1.0)
		"board":
			for x in [-1.05, 1.05]: _box(st, Vector3(x - 0.04, 0.0, -0.04), Vector3(x + 0.04, 2.1, 0.03), POLE)
			_box(st, Vector3(-1.25, 1.45, -0.035), Vector3(1.25, 2.05, 0.035), BLUE)
			_box(st, Vector3(-1.25, 1.41, -0.037), Vector3(1.25, 1.45, 0.037), TEAL)
			for t in [0.0, PI]: _icon(st, Vector3(-0.95, 1.75, 0.035), t, 0.46)
	st.index()
	_mesh[kind] = st.commit()
	return _mesh[kind]


## The picture, about 1 m high at size 1: a train seen from the front, standing on rails that come towards you.
static func _icon(st: SurfaceTool, at: Vector3, turn: float, s: float) -> void:
	var b := Basis(Vector3.UP, turn)
	var f := func(pts: Array, c: Color, z: float) -> void:
		for i in range(1, pts.size() - 1):
			for p: Vector2 in [pts[0], pts[i + 1], pts[i]]:      # clockwise seen from the front
				st.set_color(c); st.set_normal(b.z); st.add_vertex(b * (at + Vector3(p.x * s, p.y * s, z)))
	var round := func(x0: float, y0: float, x1: float, y1: float, top: float, low: float) -> Array:
		var out := []
		for q in [[x1 - low, y0 + low, low, -PI * 0.5], [x1 - top, y1 - top, top, 0.0], [x0 + top, y1 - top, top, PI * 0.5], [x0 + low, y0 + low, low, PI]]:
			for i in 7: out.append(Vector2(q[0], q[1]) + Vector2.from_angle(q[3] + i / 6.0 * PI * 0.5) * q[2])
		return out
	f.call(round.call(-0.29, -0.2, 0.29, 0.46, 0.17, 0.08), WHITE, 0.008)
	f.call(round.call(-0.21, 0.09, 0.21, 0.35, 0.08, 0.03), BLUE, 0.014)           # windscreen
	f.call([Vector2(-0.012, 0.09), Vector2(0.012, 0.09), Vector2(0.012, 0.35), Vector2(-0.012, 0.35)], WHITE, 0.018)
	for x in [-0.17, 0.17]:
		f.call(round.call(x - 0.05, -0.09, x + 0.05, 0.01, 0.05, 0.05), TEAL, 0.014)   # lamps
	for sx in [-1.0, 1.0]:                                                       # rails
		var r := [Vector2(sx * 0.13, -0.25), Vector2(sx * 0.19, -0.25), Vector2(sx * 0.36, -0.5), Vector2(sx * 0.28, -0.5)]
		if sx > 0: r.reverse()
		f.call(r, WHITE, 0.008)
	for y in [[-0.33, 0.29, 0.025], [-0.44, 0.36, 0.032]]:                        # sleepers
		f.call([Vector2(-y[1], y[0] - y[2]), Vector2(y[1], y[0] - y[2]), Vector2(y[1], y[0]), Vector2(-y[1], y[0])], WHITE, 0.01)


static func _box(st: SurfaceTool, a: Vector3, c: Vector3, col: Color) -> void:
	for q in [[Vector3.RIGHT, Vector3.UP], [Vector3.LEFT, Vector3.UP], [Vector3.UP, Vector3.FORWARD], [Vector3.DOWN, Vector3.FORWARD], [Vector3.BACK, Vector3.UP], [Vector3.FORWARD, Vector3.UP]]:
		var n: Vector3 = q[0]; var u: Vector3 = q[1]; var r := u.cross(n)
		var m := (a + c) * 0.5; var h := (c - a) * 0.5
		var p := []
		for e in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: p.append(m + (n + r * e[0] + u * e[1]) * h)
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_color(col); st.set_normal(n); st.add_vertex(p[i])
