class_name CarModel
## The hatchback's looks, shared by the player's car and the traffic.
## Meshes are built once and reused; each car gets its own paint and tail-light materials.

## Cars the player can pick. Shapes are look-alikes of popular models (no badges); profiles are
## side views [(z forward, y up), ...] in metres, wheel positions and handling to match.
const STYLES := {
	"hatch": {"name": "Hatchback (traffic)", "hw": 0.88, "wz": 1.33, "wr": 0.34,
		"shell": [[2.18, 0.32], [2.24, 0.56], [2.1, 0.8], [0.95, 0.93], [-1.9, 0.97], [-2.15, 0.88], [-2.2, 0.34]],
		"glass": [[0.98, 0.92], [0.15, 1.36], [-1.3, 1.38], [-1.93, 0.96]],
		"roof": [[0.2, 1.35], [-1.28, 1.37], [-1.25, 1.44], [0.12, 1.42]],
		"engine": 7000.0, "kw": 66.0, "launch": 3.8, "top": 50.0, "grip": 1.0, "mass": 1150.0, "colour": "#6b0508"},
	"civic": {"name": "Civic-style hatch", "hw": 0.91, "wz": 1.38, "wr": 0.34,
		"shell": [[2.25, 0.3], [2.31, 0.52], [2.12, 0.76], [1.02, 0.9], [-1.9, 0.98], [-2.22, 0.86], [-2.27, 0.32]],
		"glass": [[1.04, 0.89], [0.08, 1.35], [-1.05, 1.37], [-2.12, 0.98]],
		"roof": [[0.12, 1.34], [-1.02, 1.36], [-1.0, 1.42], [0.05, 1.41]],
		"engine": 8200.0, "kw": 134.0, "launch": 4.8, "top": 61.2, "grip": 1.05, "mass": 1350.0, "colour": "#e8e8ea"},
	"fiesta": {"name": "Fiesta-style supermini", "hw": 0.85, "wz": 1.24, "wr": 0.32,
		"shell": [[1.97, 0.32], [2.03, 0.56], [1.88, 0.8], [0.86, 0.93], [-1.74, 0.99], [-1.97, 0.9], [-2.0, 0.34]],
		"glass": [[0.9, 0.92], [0.12, 1.4], [-1.42, 1.42], [-1.78, 0.99]],
		"roof": [[0.17, 1.39], [-1.4, 1.41], [-1.37, 1.48], [0.1, 1.46]],
		"engine": 6200.0, "kw": 92.0, "eff": 0.72, "launch": 4.6, "top": 55.4, "grip": 1.0, "mass": 1150.0, "colour": "#1f5fbf"},
	"golf": {"name": "Golf-style hatch", "hw": 0.9, "wz": 1.32, "wr": 0.34,
		"shell": [[2.1, 0.32], [2.16, 0.57], [2.02, 0.81], [0.94, 0.94], [-1.88, 0.99], [-2.08, 0.9], [-2.12, 0.34]],
		"glass": [[0.97, 0.93], [0.2, 1.41], [-1.6, 1.43], [-1.92, 0.99]],
		"roof": [[0.24, 1.4], [-1.58, 1.42], [-1.55, 1.49], [0.16, 1.47]],
		"engine": 7600.0, "kw": 110.0, "eff": 0.68, "launch": 4.8, "top": 62.1, "grip": 1.03, "mass": 1300.0, "colour": "#3a3d42"},
	"wedge": {"name": "Supercar (V12 wedge)", "hw": 1.0, "wz": 1.36, "wr": 0.35,
		"shell": [[2.32, 0.24], [2.36, 0.4], [1.25, 0.66], [0.42, 0.74], [-1.55, 0.82], [-2.22, 0.78], [-2.3, 0.3]],
		"glass": [[0.62, 0.71], [-0.28, 1.1], [-1.0, 1.12], [-1.68, 0.84]],
		"roof": [[-0.28, 1.09], [-0.98, 1.11], [-0.96, 1.16], [-0.26, 1.14]],
		"engine": 15000.0, "kw": 566.0, "launch": 10.5, "top": 97.0, "grip": 1.45, "mass": 1600.0, "colour": "#e6b800"},
	"gt": {"name": "Grand tourer (V8 GT)", "hw": 0.97, "wz": 1.42, "wr": 0.35,
		"shell": [[2.36, 0.3], [2.41, 0.52], [2.22, 0.7], [0.55, 0.84], [-1.75, 0.9], [-2.3, 0.82], [-2.36, 0.32]],
		"glass": [[0.56, 0.83], [-0.22, 1.23], [-1.0, 1.25], [-1.86, 0.9]],
		"roof": [[-0.22, 1.22], [-0.98, 1.24], [-0.95, 1.29], [-0.2, 1.27]],
		"engine": 13000.0, "kw": 456.0, "launch": 9.0, "top": 87.2, "grip": 1.35, "mass": 1650.0, "colour": "#b0121b"},
}

static var _meshes := {}   # part name -> Mesh
static var _mats := {}     # name -> Material


static func paint(c: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m


static func _shared(name: String) -> Material:
	if not _mats.has(name):
		match name:
			"glass": _mats[name] = paint(Color(0.03, 0.04, 0.05), 0.85, 0.04)
			"trim": _mats[name] = paint(Color(0.04, 0.04, 0.045), 0.0, 0.6)
			"plate_f": _mats[name] = paint(Color(0.95, 0.95, 0.92), 0, 0.5)
			"plate_r": _mats[name] = paint(Color(0.95, 0.75, 0.1), 0, 0.5)
			"tyre": _mats[name] = paint(Color(0.05, 0.05, 0.05), 0, 0.85)
			"rim": _mats[name] = paint(Color(0.75, 0.76, 0.78), 0.9, 0.25)
			"hub": _mats[name] = paint(Color(0.1, 0.1, 0.11), 0.5, 0.4)
			"head":
				var h := StandardMaterial3D.new()
				h.albedo_color = Color(1, 0.98, 0.9)
				h.emission_enabled = true
				h.emission = Color(1, 0.97, 0.88)
				h.emission_energy_multiplier = 2.0
				_mats[name] = h
	return _mats[name]


## Extrude a side profile [(z, y), ...] across the car's width.
static func _extrude(prof: Array, hw: float, front: float) -> Mesh:
	var s := TileBuilder.Solid.new()
	var pts := PackedVector2Array()
	for q in prof:
		pts.append(Vector2(q[0] * front, q[1]))
	var A := TileBuilder.area(pts)
	var n := pts.size()
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var d := b - a
		var L := d.length()
		if L < 0.001:
			continue
		var o := Vector2(d.y, -d.x) / L
		if A < 0.0:
			o = -o
		var nn := Vector3(0.0, o.y, o.x)
		var p0 := Vector3(-hw, a.y, a.x)
		var p1 := Vector3(hw, a.y, a.x)
		var p2 := Vector3(hw, b.y, b.x)
		var p3 := Vector3(-hw, b.y, b.x)
		s.tri(p0, p1, p2, nn, Color.WHITE)
		s.tri(p0, p2, p3, nn, Color.WHITE)
	var idx := Geometry2D.triangulate_polygon(pts)
	for side in [-1.0, 1.0]:
		for i in range(0, idx.size(), 3):
			var a := pts[idx[i]]
			var b := pts[idx[i + 1]]
			var c := pts[idx[i + 2]]
			s.tri(Vector3(side * hw, a.y, a.x), Vector3(side * hw, b.y, b.x), Vector3(side * hw, c.y, c.x), Vector3(side, 0.0, 0.0), Color.WHITE)
	return TileBuilder.array_mesh(s.v, s.n, s.c, PackedVector2Array(), null)


static func _mesh(name: String, front: float, style := "hatch") -> Mesh:
	var key := name + str(front) + style
	if _meshes.has(key):
		return _meshes[key]
	var m: Mesh
	var st: Dictionary = STYLES[style]
	var hw: float = st.hw
	var L: float = (st.shell[0][0] as float)
	var R: float = -(st.shell[st.shell.size() - 1][0] as float)
	match name:
		"shell": m = _extrude(st.shell, hw, front)
		"glass": m = _extrude(st.glass, hw - 0.1, front)
		"roof": m = _extrude(st.roof, hw - 0.09, front)
		"bump_f": m = _extrude([[L + 0.09, 0.26], [L + 0.11, 0.46], [L + 0.01, 0.46], [L - 0.01, 0.26]], hw + 0.02, front)
		"bump_r": m = _extrude([[-R + 0.03, 0.26], [-R + 0.03, 0.46], [-R - 0.07, 0.46], [-R - 0.09, 0.26]], hw + 0.02, front)
		"sills": m = _extrude([[L - 0.45, 0.28], [L - 0.45, 0.4], [-R + 0.45, 0.4], [-R + 0.45, 0.28]], hw + 0.02, front)
		"lamp":
			var b := BoxMesh.new(); b.size = Vector3(0.42, 0.13, 0.06); m = b
		"plate":
			var b := BoxMesh.new(); b.size = Vector3(0.52, 0.11, 0.02); m = b
		"mirror":
			var b := BoxMesh.new(); b.size = Vector3(0.18, 0.12, 0.1); m = b
		"tyre":
			var c := CylinderMesh.new(); c.top_radius = 0.34; c.bottom_radius = 0.34; c.height = 0.23; c.radial_segments = 24; m = c
		"rim":
			var c := CylinderMesh.new(); c.top_radius = 0.22; c.bottom_radius = 0.22; c.height = 0.235; c.radial_segments = 16; m = c
		"spoke":
			var b := BoxMesh.new(); b.size = Vector3(0.24, 0.4, 0.06); m = b
	_meshes[key] = m
	return m


static func _add(root: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	root.add_child(mi)
	return mi


## Body without wheels. Returns {root, tail} (tail: the tail-light material, for brake lights).
static func body(col: Color, front: float, shiny := true, style := "hatch") -> Dictionary:
	var root := Node3D.new()
	var st: Dictionary = STYLES[style]
	var L: float = st.shell[0][0]
	var R: float = -(st.shell[st.shell.size() - 1][0] as float)
	var hw: float = st.hw
	var sporty: bool = style in ["wedge", "gt"]
	var pm := paint(col, 0.6, 0.28)
	if shiny:
		pm.clearcoat_enabled = true
		pm.clearcoat = 1.0
		pm.clearcoat_roughness = 0.05
	for part in ["shell", "glass", "roof", "bump_f", "bump_r", "sills"]:
		_add(root, _mesh(part, front, style), _shared("glass") if part == "glass" else (_shared("trim") if part in ["bump_f", "bump_r", "sills"] else pm))
	var tail := StandardMaterial3D.new()
	tail.albedo_color = Color(0.5, 0.02, 0.02)
	tail.emission_enabled = true
	tail.emission = Color(1, 0.05, 0.04)
	tail.emission_energy_multiplier = 0.6
	var lamp_y := 0.5 if sporty else 0.6
	var tail_y := 0.62 if sporty else 0.8
	for x in [-(hw - 0.28), hw - 0.28]:
		_add(root, _mesh("lamp", front), _shared("head"), Vector3(x, lamp_y, (L - 0.02) * front))
		_add(root, _mesh("lamp", front), tail, Vector3(x, tail_y, -(R - 0.02) * front))
	_add(root, _mesh("plate", front), _shared("plate_f"), Vector3(0, 0.38, (L + 0.1) * front))
	_add(root, _mesh("plate", front), _shared("plate_r"), Vector3(0, 0.42, -(R + 0.08) * front))
	var mz: float = (st.glass[0][0] as float) - 0.12
	for x in [-(hw + 0.08), hw + 0.08]:
		_add(root, _mesh("mirror", front), pm, Vector3(x, (st.glass[0][1] as float) + 0.08, mz * front))
	if sporty:
		# side intakes and a rear diffuser
		for x in [-(hw + 0.005), hw + 0.005]:
			var b := BoxMesh.new()
			b.size = Vector3(0.02, 0.22, 0.9)
			_add(root, b, _shared("trim"), Vector3(x, 0.55, -0.9 * front))
		var dif := BoxMesh.new()
		dif.size = Vector3(hw * 1.6, 0.12, 0.25)
		_add(root, dif, _shared("trim"), Vector3(0, 0.3, -(R - 0.05) * front))
	return {"root": root, "tail": tail}


static func wheel() -> Node3D:
	var root := Node3D.new()
	for part in ["tyre", "rim"]:
		var mi := _add(root, _mesh(part, 1.0), _shared(part))
		mi.rotation.z = PI / 2.0
	for k in 3:
		var mi := _add(root, _mesh("spoke", 1.0), _shared("hub"))
		mi.rotation.x = k * PI / 3.0
	return root
