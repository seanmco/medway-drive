class_name CarModel
## The hatchback's looks, shared by the player's car and the traffic.
## Meshes are built once and reused; each car gets its own paint and tail-light materials.

## Cars the player can pick. Shapes are look-alikes of popular models (no badges); profiles are
## side views [(z forward, y up), ...] in metres, wheel positions and handling to match.
const STYLES := {
	"hatch": {"name": "Hatchback (traffic)", "hw": 0.87, "wz": 1.27, "wr": 0.31, "len": 4.0,
		"shell": [[2.18, 0.32], [2.24, 0.56], [2.1, 0.8], [0.95, 0.93], [-1.9, 0.97], [-2.15, 0.88], [-2.2, 0.34]],
		"glass": [[0.98, 0.92], [0.15, 1.36], [-1.55, 1.38], [-1.95, 0.96]],
		"roof": [[0.2, 1.35], [-1.53, 1.37], [-1.5, 1.44], [0.12, 1.42]],
		"engine": 7000.0, "kw": 66.0, "launch": 3.8, "top": 50.0, "grip": 1.0, "mass": 1150.0, "colour": "#6b0508"},
	"civic": {"name": "Civic-style hatch", "hw": 0.9, "wz": 1.365, "wr": 0.325, "len": 4.52,
		"shell": [[2.25, 0.3], [2.31, 0.52], [2.12, 0.76], [1.02, 0.9], [-1.9, 0.98], [-2.22, 0.86], [-2.27, 0.32]],
		"glass": [[1.04, 0.89], [0.08, 1.35], [-1.05, 1.37], [-2.12, 0.98]],
		"roof": [[0.12, 1.34], [-1.02, 1.36], [-1.0, 1.42], [0.05, 1.41]],
		"engine": 8200.0, "kw": 134.0, "launch": 4.8, "top": 61.2, "grip": 1.05, "mass": 1350.0, "colour": "#e8e8ea"},
	"fiesta": {"name": "Fiesta-style supermini", "hw": 0.865, "wz": 1.245, "wr": 0.31, "len": 3.98,
		"shell": [[1.97, 0.32], [2.03, 0.56], [1.88, 0.8], [0.86, 0.93], [-1.74, 0.99], [-1.97, 0.9], [-2.0, 0.34]],
		"glass": [[0.9, 0.92], [0.12, 1.4], [-1.42, 1.42], [-1.78, 0.99]],
		"roof": [[0.17, 1.39], [-1.4, 1.41], [-1.37, 1.48], [0.1, 1.46]],
		"engine": 6200.0, "kw": 92.0, "eff": 0.72, "launch": 4.6, "top": 55.4, "grip": 1.0, "mass": 1150.0, "colour": "#1f5fbf"},
	"golf": {"name": "Golf-style hatch", "hw": 0.895, "wz": 1.31, "wr": 0.32, "len": 4.22,
		"shell": [[2.1, 0.32], [2.16, 0.57], [2.02, 0.81], [0.94, 0.94], [-1.88, 0.99], [-2.08, 0.9], [-2.12, 0.34]],
		"glass": [[0.97, 0.93], [0.2, 1.41], [-1.6, 1.43], [-1.92, 0.99]],
		"roof": [[0.24, 1.4], [-1.58, 1.42], [-1.55, 1.49], [0.16, 1.47]],
		"engine": 7600.0, "kw": 110.0, "eff": 0.68, "launch": 4.8, "top": 62.1, "grip": 1.03, "mass": 1300.0, "colour": "#3a3d42"},
	"wedge": {"name": "Supercar (V12 wedge)", "hw": 1.015, "wz": 1.35, "wr": 0.35, "len": 4.8,
		"shell": [[2.32, 0.24], [2.36, 0.4], [1.25, 0.66], [0.42, 0.74], [-1.55, 0.82], [-2.22, 0.78], [-2.3, 0.3]],
		"glass": [[0.62, 0.71], [-0.28, 1.1], [-1.0, 1.12], [-1.68, 0.84]],
		"roof": [[-0.28, 1.09], [-0.98, 1.11], [-0.96, 1.16], [-0.26, 1.14]],
		"engine": 15000.0, "kw": 566.0, "launch": 10.5, "top": 97.0, "grip": 1.45, "mass": 1600.0, "colour": "#e6b800"},
	"gt": {"name": "Grand tourer (V8 GT)", "hw": 0.975, "wz": 1.34, "wr": 0.35, "len": 4.66,
		"shell": [[2.36, 0.3], [2.41, 0.52], [2.22, 0.7], [0.55, 0.84], [-1.75, 0.9], [-2.3, 0.82], [-2.36, 0.32]],
		"glass": [[0.56, 0.83], [-0.22, 1.23], [-1.0, 1.25], [-1.86, 0.9]],
		"roof": [[-0.22, 1.22], [-0.98, 1.24], [-0.95, 1.29], [-0.2, 1.27]],
		"engine": 13000.0, "kw": 456.0, "launch": 9.0, "top": 87.2, "grip": 1.35, "mass": 1650.0, "colour": "#b0121b"},
}

## Tail-lamp glow with the lights on and the brakes off.
const TAIL_GLOW := 0.6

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
			"glass": _mats[name] = paint(Color(0.035, 0.05, 0.06), 0.35, 0.05)
			"trim": _mats[name] = paint(Color(0.04, 0.04, 0.045), 0.0, 0.6)
			"plate_f": _mats[name] = paint(Color(0.95, 0.95, 0.92), 0, 0.5)
			"plate_r": _mats[name] = paint(Color(0.95, 0.75, 0.1), 0, 0.5)
			"tyre": _mats[name] = paint(Color(0.05, 0.05, 0.05), 0, 0.85)
			"rim": _mats[name] = paint(Color(0.75, 0.76, 0.78), 0.9, 0.25)
			"hub": _mats[name] = paint(Color(0.1, 0.1, 0.11), 0.5, 0.4)
			# parked cars (one MultiMesh per model): unlit lamps, and paint tinted by the instance colour
			"head_off": _mats[name] = paint(Color(0.86, 0.87, 0.84), 0.3, 0.15)
			"tail_off": _mats[name] = paint(Color(0.36, 0.02, 0.02), 0.0, 0.3)
			"parked_paint":
				var p := StandardMaterial3D.new()
				p.albedo_color = Color.WHITE
				p.vertex_color_use_as_albedo = true
				p.vertex_color_is_srgb = true     # instance colours are given as plain "#rrggbb" colours
				p.metallic = 0.2
				p.roughness = 0.4
				p.clearcoat_enabled = true
				p.clearcoat = 1.0
				p.clearcoat_roughness = 0.1
				_mats[name] = p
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


## A style's side profile, stretched to the car's real length. The body shell is also lowered to a
## real ride height and has its corners rounded.
static func _profile(style: String, part: String) -> PackedVector2Array:
	var st: Dictionary = STYLES[style]
	var sh: Array = st.shell
	var k := 1.0
	if st.has("len"):
		k = float(st.len) / (float(sh[0][0]) - float(sh[sh.size() - 1][0]))
	var raw := PackedVector2Array()
	for q in st[part]:
		raw.append(Vector2(float(q[0]) * k, float(q[1])))
	if part != "shell":
		return raw
	var n := raw.size()
	raw[0].y -= 0.12
	raw[n - 1].y -= 0.12
	var out := PackedVector2Array([raw[0]])
	for i in n - 1:
		if i > 0:
			out.append(raw[i].lerp(raw[i + 1], 0.25))
		if i < n - 2:
			out.append(raw[i].lerp(raw[i + 1], 0.75))
	out.append(raw[n - 1])
	return out


## Lowest and highest point of a side profile at one place along the car.
static func _span(pts: PackedVector2Array, z: float) -> Vector2:
	var lo := INF
	var hi := -INF
	var n := pts.size()
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		if (a.x - z) * (b.x - z) > 0.0:
			continue
		if absf(b.x - a.x) < 0.0001:
			lo = minf(lo, minf(a.y, b.y))
			hi = maxf(hi, maxf(a.y, b.y))
		else:
			var y := lerpf(a.y, b.y, (z - a.x) / (b.x - a.x))
			lo = minf(lo, y)
			hi = maxf(hi, y)
	return Vector2(lo, hi)


## How far forward (dir 1) or back (dir -1) a side profile reaches at one height.
static func _reach(pts: PackedVector2Array, y: float, dir: float) -> float:
	var best := -INF
	var n := pts.size()
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		if (a.y - y) * (b.y - y) > 0.0 or absf(b.y - a.y) < 0.0001:
			continue
		best = maxf(best, dir * lerpf(a.x, b.x, (y - a.y) / (b.y - a.y)))
	if best == -INF:
		for q in pts:
			best = maxf(best, dir * q.x)
	return dir * best


## Half width of the car at one place along it: full in the middle, drawn in at the nose and tail.
static func _half(st: Dictionary, z: float) -> float:
	var sh: Array = st.shell
	var k := 1.0
	if st.has("len"):
		k = float(st.len) / (float(sh[0][0]) - float(sh[sh.size() - 1][0]))
	var z1 := float(sh[0][0]) * k
	var z0 := float(sh[sh.size() - 1][0]) * k
	var u := clampf(absf(z - (z0 + z1) * 0.5) / ((z1 - z0) * 0.5), 0.0, 1.0)
	return float(st.hw) * (1.0 - 0.1 * u * u * u)


## Skin a side profile with cross-sections. `section` is [[inset from the half width, height 0..1], ...]
## from the bottom edge up; `arches` cuts wheel arches into the bottom edge.
## `steps` is the number of evenly spaced stations along the car, `arch_n` the samples round each wheel arch.
static func _loft(style: String, pts: PackedVector2Array, section: Array, arches: bool, front: float, steps := 34, arch_n := 13) -> Mesh:
	var st: Dictionary = STYLES[style]
	var z0 := INF
	var z1 := -INF
	for q in pts:
		z0 = minf(z0, q.x)
		z1 = maxf(z1, q.x)
	var zs: Array = []
	steps = maxi(steps, 1)
	arch_n = maxi(arch_n, 3)
	for i in steps + 1:
		zs.append(lerpf(z0 + 0.002, z1 - 0.002, float(i) / steps))
	for q in pts:
		zs.append(clampf(q.x, z0 + 0.002, z1 - 0.002))
	var wr: float = st.wr
	var ra := wr + 0.07
	if arches:
		for wz in [st.wz, -st.wz]:
			for kk in arch_n:
				zs.append(clampf(float(wz) + ra * cos(kk * PI / float(arch_n - 1)), z0 + 0.002, z1 - 0.002))
	zs.sort()
	var rings: Array = []
	var mids: Array = []
	var last := -INF
	for z in zs:
		if z - last < 0.004:
			continue
		last = z
		var sp := _span(pts, z)
		var bot := sp.x
		var side := bot
		if arches:
			for wz in [st.wz, -st.wz]:
				var dz: float = z - float(wz)
				if absf(dz) < ra:
					side = maxf(side, minf(wr + sqrt(ra * ra - dz * dz), sp.y - 0.04))
		var hw := _half(st, z)
		var ring := PackedVector3Array([Vector3(0.0, bot, z * front)])
		for sec in section:
			ring.append(Vector3(maxf(hw - float(sec[0]), 0.02), lerpf(side, sp.y, float(sec[1])), z * front))
		ring.append(Vector3(0.0, sp.y, z * front))
		rings.append(ring)
		mids.append(Vector3(0.0, (bot + sp.y) * 0.5, z * front))
	var s := TileBuilder.Solid.new()
	var flip := Vector3(-1.0, 1.0, 1.0)
	for r in rings.size() - 1:
		var a: PackedVector3Array = rings[r]
		var b: PackedVector3Array = rings[r + 1]
		var mid: Vector3 = (mids[r] + mids[r + 1]) * 0.5
		for j in a.size() - 1:
			for mirror in 2:
				var p0 := a[j]
				var p1 := a[j + 1]
				var p2 := b[j + 1]
				var p3 := b[j]
				if mirror == 1:
					p0 *= flip; p1 *= flip; p2 *= flip; p3 *= flip
				var nn := (p1 - p0).cross(p3 - p0) + (p2 - p1).cross(p3 - p1)
				if nn.length() < 0.000001:
					continue
				nn = nn.normalized()
				if nn.dot((p0 + p2) * 0.5 - mid) < 0.0:
					nn = -nn
				s.tri(p0, p1, p2, nn, Color.WHITE)
				s.tri(p0, p2, p3, nn, Color.WHITE)
	# close the two ends
	for e in [0, rings.size() - 1]:
		var ring: PackedVector3Array = rings[e]
		var nn := Vector3(0.0, 0.0, (-1.0 if e == 0 else 1.0) * front)
		for j in ring.size() - 1:
			for mirror in 2:
				var p0 := ring[j]
				var p1 := ring[j + 1]
				if mirror == 1:
					p0 *= flip; p1 *= flip
				if (p1 - p0).cross(mids[e] - p0).length() > 0.000001:
					s.tri(p0, p1, mids[e], nn, Color.WHITE)
	return TileBuilder.array_mesh(s.v, s.n, s.c, PackedVector2Array(), null)


static func _mesh(name: String, front: float, style := "hatch") -> Mesh:
	var key := name + str(front) + style
	if _meshes.has(key):
		return _meshes[key]
	var m: Mesh
	match name:
		"shell": m = _loft(style, _profile(style, "shell"), [[0.05, 0.0], [0.0, 0.42], [0.035, 0.84], [0.13, 1.0]], true, front)
		"glass": m = _loft(style, _profile(style, "glass"), [[0.1, 0.0], [0.22, 1.0]], false, front)
		"roof": m = _loft(style, _profile(style, "roof"), [[0.2, 0.0], [0.21, 1.0]], false, front)
		"lamp":
			var b := BoxMesh.new(); b.size = Vector3(0.4, 0.12, 0.06); m = b
		"plate":
			var b := BoxMesh.new(); b.size = Vector3(0.52, 0.11, 0.02); m = b
		"mirror":
			var b := BoxMesh.new(); b.size = Vector3(0.16, 0.11, 0.09); m = b
		"tyre":
			var c := CylinderMesh.new(); c.top_radius = 0.34; c.bottom_radius = 0.34; c.height = 0.23; c.radial_segments = 24; m = c
		"rim":
			var c := CylinderMesh.new(); c.top_radius = 0.22; c.bottom_radius = 0.22; c.height = 0.235; c.radial_segments = 16; m = c
		"disc":
			var c := CylinderMesh.new(); c.top_radius = 0.17; c.bottom_radius = 0.17; c.height = 0.16; c.radial_segments = 16; m = c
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


static func _box(root: Node3D, size: Vector3, mat: Material, pos: Vector3) -> void:
	var b := BoxMesh.new()
	b.size = size
	_add(root, b, mat, pos)


## Body without wheels. Returns {root, tail, head, lamps, lit}: tail and head are this car's own lamp
## materials (see set_lights / set_brake), lamps the two head-lamp positions in the body's space.
static func body(col: Color, front: float, shiny := true, style := "hatch") -> Dictionary:
	var root := Node3D.new()
	var st: Dictionary = STYLES[style]
	var shell := _profile(style, "shell")
	var glass := _profile(style, "glass")
	var sporty: bool = style in ["wedge", "gt"]
	# solid colours are not metallic; every car gets a lacquer coat
	var grey: bool = absf(col.r - col.g) < 0.06 and absf(col.g - col.b) < 0.06
	var pm := paint(col, 0.45 if grey and col.r < 0.8 else 0.15, 0.38)
	pm.clearcoat_enabled = true
	pm.clearcoat = 1.0
	pm.clearcoat_roughness = 0.04 if shiny else 0.1
	for part in ["shell", "glass", "roof"]:
		_add(root, _mesh(part, front, style), _shared("glass") if part == "glass" else pm)
	# each car has its own lamp materials; both are dark until set_lights() / set_brake() light them
	var tail := StandardMaterial3D.new()
	tail.albedo_color = Color(0.5, 0.02, 0.02)
	tail.roughness = 0.3
	tail.emission_enabled = true
	tail.emission = Color(1, 0.05, 0.04)
	tail.emission_energy_multiplier = 0.0
	var head := StandardMaterial3D.new()
	head.albedo_color = Color(0.9, 0.9, 0.86)
	head.metallic = 0.3
	head.roughness = 0.15
	head.emission_enabled = true
	head.emission = Color(1, 0.97, 0.88)
	head.emission_energy_multiplier = 0.0
	var fit := _fittings(style, front)
	var lamps := PackedVector3Array()
	for xf in fit.head:
		_add(root, _mesh("lamp", front), head).transform = xf
		lamps.append((xf as Transform3D).origin)
	for xf in fit.tail:
		_add(root, _mesh("lamp", front), tail).transform = xf
	# grille, number plates, sills between the arches, exhaust
	var low := 0.34 if sporty else 0.4
	var fz := _reach(shell, low, 1.0)
	var pf: Vector3 = fit.plate_f
	var pr: Vector3 = fit.plate_r
	_box(root, Vector3(_half(st, fz) * 1.25, 0.13, 0.04), _shared("trim"), Vector3(0, low - 0.11, (_reach(shell, low - 0.11, 1.0) - 0.012) * front))
	_add(root, _mesh("plate", front), _shared("plate_f"), pf)
	_add(root, _mesh("plate", front), _shared("plate_r"), pr)
	if shiny:
		for e in 2:
			var lab := Label3D.new()
			lab.text = "MD26 WAY"
			lab.font_size = 56
			lab.pixel_size = 0.0014
			lab.modulate = Color(0.04, 0.04, 0.04)
			lab.outline_size = 0
			lab.position = (pf if e == 0 else pr) + Vector3(0, 0, (0.012 if e == 0 else -0.012) * front)
			lab.rotation.y = 0.0 if (front > 0.0) == (e == 0) else PI
			root.add_child(lab)
	var ra := float(st.wr) + 0.07
	var sill_len := float(st.wz) * 2.0 - ra * 2.0 - 0.06
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(0.03, 0.07, sill_len), _shared("trim"), Vector3(sx * (float(st.hw) - 0.045), 0.225, 0))
	_box(root, Vector3(0.09, 0.06, 0.12), _shared("rim"), Vector3(-(float(st.hw) - 0.3), 0.21, (_reach(shell, 0.24, -1.0) + 0.03) * front))
	var mz := glass[0].x - 0.14
	for sx in [-1.0, 1.0]:
		_add(root, _mesh("mirror", front), pm, Vector3(sx * (_half(st, mz) + 0.03), glass[0].y + 0.07, mz * front))
	# painted door pillars over the side glass
	var zb := (glass[1].x + glass[2].x) * 0.5 - 0.12
	var gs := _span(glass, zb)
	var pil := BoxMesh.new()
	pil.size = Vector3(0.03, Vector2(0.12, gs.y - gs.x).length(), 0.12)
	for sx in [-1.0, 1.0]:
		var mi := _add(root, pil, pm, Vector3(sx * (_half(st, zb) - 0.152), (gs.x + gs.y) * 0.5, zb * front))
		mi.rotation.z = sx * atan2(0.12, gs.y - gs.x)
	if sporty:
		# side intakes and a rear diffuser
		for sx in [-1.0, 1.0]:
			_box(root, Vector3(0.02, 0.18, 0.5), _shared("trim"), Vector3(sx * (float(st.hw) - 0.012), 0.5, -0.5 * front))
		_box(root, Vector3(float(st.hw) * 1.5, 0.1, 0.08), _shared("trim"), Vector3(0, 0.24, (_reach(shell, 0.24, -1.0) + 0.02) * front))
	return {"root": root, "tail": tail, "head": head, "lamps": lamps, "lit": false}


## Head lamps and the tail lamps' running glow on or off. `parts` is what body() returned; any
## Light3D nodes listed under "beams" are switched with them.
static func set_lights(parts: Dictionary, on: bool) -> void:
	parts["lit"] = on
	var head: StandardMaterial3D = parts.get("head")
	if head:
		head.emission_energy_multiplier = 2.5 if on else 0.0
	var tail: StandardMaterial3D = parts.get("tail")
	if tail:
		tail.emission_energy_multiplier = TAIL_GLOW if on else 0.0
	for b in parts.get("beams", []):
		if is_instance_valid(b):
			(b as Node3D).visible = on


## Brake lights: bright while braking, otherwise the running glow (if the lights are on) or dark.
static func set_brake(parts: Dictionary, braking: bool, bright := 4.0) -> void:
	var tail: StandardMaterial3D = parts.get("tail")
	if tail:
		tail.emission_energy_multiplier = bright if braking else (TAIL_GLOW if parts.get("lit", false) else 0.0)


## Height of the top of the roof above the ground.
static func roof_top(style: String) -> float:
	var top := 0.0
	for q in STYLES[style].roof:
		top = maxf(top, float(q[1]))
	return top


## Where the lamps and number plates sit on a style's body:
## {head: [Transform3D, Transform3D], tail: [Transform3D, Transform3D], plate_f: Vector3, plate_r: Vector3}
static func _fittings(style: String, front: float) -> Dictionary:
	var st: Dictionary = STYLES[style]
	var shell := _profile(style, "shell")
	var sporty: bool = style in ["wedge", "gt"]
	var lamp_y := 0.33 if sporty else 0.62
	var tail_y := 0.62 if sporty else 0.78
	var nose := _reach(shell, lamp_y, 1.0)
	var back := _reach(shell, tail_y, -1.0)
	var tilt := 0.0
	var hx := _half(st, nose) - 0.3
	var hz := nose - 0.022
	if sporty:
		# A low nose can slope back sharply just above the lamps, which left an upright lamp standing
		# proud of the bonnet. Lay the lamp along the surface instead, at the lowest height where the
		# 12 cm it covers is (nearly) one flat facet.
		var best := INF
		for i in 16:
			var y := 0.33 + i * 0.01
			var zb := _reach(shell, y - 0.06, 1.0)
			var zt := _reach(shell, y + 0.06, 1.0)
			var t := Vector2(0.12, zt - zb).normalized()   # (up, forward) along the surface
			var n := Vector2(-t.y, t.x)                     # (up, forward) out of the surface
			var bulge := maxf((_reach(shell, y, 1.0) - (zb + zt) * 0.5) * n.y, 0.0)
			if bulge < best:
				best = bulge
				lamp_y = y + n.x * (bulge - 0.022)
				hz = (zb + zt) * 0.5 + n.y * (bulge - 0.022)
				tilt = atan2(t.y * front, t.x)
				hx = _half(st, (zb + zt) * 0.5) - 0.33
			if bulge < 0.006:
				break
	var head: Array = []
	var tail: Array = []
	for sx in [-1.0, 1.0]:
		head.append(Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(sx * hx, lamp_y, hz * front)))
		tail.append(Transform3D(Basis(), Vector3(sx * (_half(st, back) - 0.3), tail_y, (back + 0.022) * front)))
	# front plate: move it down until its top edge is not standing clear of a sloping nose
	var low := 0.34 if sporty else 0.4
	var py := low + 0.04
	for i in 14:
		if _reach(shell, py, 1.0) - _reach(shell, py + 0.055, 1.0) <= 0.012:
			break
		py -= 0.01
	var pz := _reach(shell, low, 1.0) if is_equal_approx(py, low + 0.04) else _reach(shell, py, 1.0)
	var rz := _reach(shell, low + 0.06, -1.0)
	return {"head": head, "tail": tail,
		"plate_f": Vector3(0, py, (pz + 0.004) * front), "plate_r": Vector3(0, low + 0.06, (rz - 0.004) * front)}


static var _parked := {}   # style -> ArrayMesh


## A whole parked car (body and four wheels) as one low-poly mesh for a MultiMesh: origin on the
## ground under the middle of the car, nose towards +Z. One surface per material; only the paint
## surface takes the MultiMesh instance colour (given as a plain sRGB colour).
static func parked_mesh(style: String) -> ArrayMesh:
	if not STYLES.has(style):
		style = "hatch"
	if _parked.has(style):
		return _parked[style]
	var st: Dictionary = STYLES[style]
	var am := ArrayMesh.new()
	var shell := _loft(style, _profile(style, "shell"), [[0.05, 0.0], [0.0, 0.42], [0.035, 0.84], [0.13, 1.0]], true, 1.0, 8, 5)
	var glass := _loft(style, _profile(style, "glass"), [[0.1, 0.0], [0.22, 1.0]], false, 1.0, 6, 5)
	var roof := _loft(style, _profile(style, "roof"), [[0.2, 0.0], [0.21, 1.0]], false, 1.0, 4, 5)
	var fit := _fittings(style, 1.0)
	var tyre := CylinderMesh.new()
	tyre.top_radius = 0.34; tyre.bottom_radius = 0.34; tyre.height = 0.23
	tyre.radial_segments = 12; tyre.rings = 0
	var rim := CylinderMesh.new()
	rim.top_radius = 0.22; rim.bottom_radius = 0.22; rim.height = 0.235
	rim.radial_segments = 10; rim.rings = 0
	var wheels: Array = []
	var k := float(st.wr) / 0.34
	var wx := float(st.hw) - 0.14
	for spec in [[-wx, st.wz], [wx, st.wz], [-wx, -st.wz], [wx, -st.wz]]:
		wheels.append(Transform3D(Basis(Vector3.BACK, PI / 2.0).scaled(Vector3.ONE * k), Vector3(spec[0], st.wr, spec[1])))
	var one: Array = [Transform3D()]
	var lamp := _mesh("lamp", 1.0)
	var plate := _mesh("plate", 1.0)
	# [material, [[mesh, [transforms]], ...]]
	var groups: Array = [
		[_shared("parked_paint"), [[shell, one], [roof, one]]],
		[_shared("glass"), [[glass, one]]],
		[_shared("tyre"), [[tyre, wheels]]],
		[_shared("rim"), [[rim, wheels]]],
		[_shared("head_off"), [[lamp, fit.head]]],
		[_shared("tail_off"), [[lamp, fit.tail]]],
		[_shared("plate_f"), [[plate, [Transform3D(Basis(), fit.plate_f)]]]],
		[_shared("plate_r"), [[plate, [Transform3D(Basis(), fit.plate_r)]]]],
	]
	for g in groups:
		var sf := SurfaceTool.new()
		sf.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in g[1]:
			for xf in part[1]:
				sf.append_from(part[0], 0, xf)
		sf.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, g[0])
	_parked[style] = am
	return am


static func wheel() -> Node3D:
	var root := Node3D.new()
	for part in ["tyre", "rim", "disc"]:
		var mi := _add(root, _mesh(part, 1.0), _shared("hub" if part == "disc" else part))
		mi.rotation.z = PI / 2.0
	for k in 3:
		var mi := _add(root, _mesh("spoke", 1.0), _shared("hub"))
		mi.rotation.x = k * PI / 3.0
	return root


