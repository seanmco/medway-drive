class_name CarModel
## The hatchback's looks, shared by the player's car and the traffic.
## Meshes are built once and reused; each car gets its own paint and tail-light materials.
## Damage looks (2.0.0): set_damage(parts, damage 0..100, wrecked) dents, darkens and breaks a body made by
## body() and undoes it at 0; scripts/damage_fx.gd drives it from car.gd and adds the smoke, fire and HUD bar.
## Garage prices for the drivable styles are in scripts/garage.gd (PRICES), not here.
## Doors (2.0.0, owner request 6): body() gives every style separate doors (front pair, rear pair where the
## style has four doors, the bus its glazed kerb-side door) as child nodes hinged at the front edge, cut out
## of the lofted shell and side glass, with a dark cabin tub and seats behind them. The CarDoors node
## (scripts/car_doors.gd) under the body root opens and closes them; body() returns it as parts.doors.
## Collision is not touched (still the whole body). Parked cars (parked_mesh) stay one uncut mesh.

const DoorsScript = preload("res://scripts/car_doors.gd")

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
	"wedge": {"name": "Supercar (V12 wedge)", "hw": 1.015, "wz": 1.35, "wr": 0.35, "doors": 2, "len": 4.8,
		"shell": [[2.32, 0.24], [2.36, 0.4], [1.25, 0.66], [0.42, 0.74], [-1.55, 0.82], [-2.22, 0.78], [-2.3, 0.3]],
		"glass": [[0.62, 0.71], [-0.28, 1.1], [-1.0, 1.12], [-1.68, 0.84]],
		"roof": [[-0.28, 1.09], [-0.98, 1.11], [-0.96, 1.16], [-0.26, 1.14]],
		"engine": 15000.0, "kw": 566.0, "launch": 10.5, "top": 97.0, "grip": 1.45, "mass": 1600.0, "colour": "#e6b800"},
	"gt": {"name": "Grand tourer (V8 GT)", "hw": 0.975, "wz": 1.34, "wr": 0.35, "doors": 2, "len": 4.66,
		"shell": [[2.36, 0.3], [2.41, 0.52], [2.22, 0.7], [0.55, 0.84], [-1.75, 0.9], [-2.3, 0.82], [-2.36, 0.32]],
		"glass": [[0.56, 0.83], [-0.22, 1.23], [-1.0, 1.25], [-1.86, 0.9]],
		"roof": [[-0.22, 1.22], [-0.98, 1.24], [-0.95, 1.29], [-0.2, 1.27]],
		"engine": 13000.0, "kw": 456.0, "launch": 9.0, "top": 87.2, "grip": 1.35, "mass": 1650.0, "colour": "#b0121b"},
	# 1.8.0 vehicle types: original unbranded shapes at real sizes. Optional keys used by these:
	#   sec_shell / sec_glass / sec_roof: cross-sections for the loft (boxy sides instead of a car's tumblehome)
	#   sill_y: height of the sills between the arches; wzr: rear axle distance if not equal to wz
	#   pillars: window pillars per side; t_acc / t_dec / t_top: traffic acceleration, braking (m/s2), top speed (m/s)
	"van": {"name": "Panel van", "hw": 1.0, "wz": 1.7, "wr": 0.36, "doors": 2, "len": 5.3, "sill_y": 0.3,
		"shell": [[2.63, 0.4], [2.67, 0.72], [2.52, 1.02], [1.78, 1.14], [0.62, 1.16], [0.5, 2.1], [-2.58, 2.13], [-2.65, 2.05], [-2.65, 0.42]],
		"glass": [[1.76, 1.12], [1.0, 1.96], [0.56, 1.98], [0.56, 1.12]],
		"roof": [[1.02, 1.95], [0.48, 1.98], [0.48, 2.09], [0.98, 2.05]],
		"sec_shell": [[0.04, 0.0], [0.0, 0.35], [0.01, 0.85], [0.06, 1.0]], "sec_glass": [[0.05, 0.0], [0.12, 1.0]], "sec_roof": [[0.12, 0.0], [0.14, 1.0]],
		"engine": 7000.0, "kw": 96.0, "eff": 0.62, "launch": 3.3, "top": 43.0, "grip": 0.85, "mass": 2050.0, "colour": "#f2f2f0",
		"t_acc": 2.0, "t_dec": 5.5, "t_top": 31.0},
	"suv": {"name": "SUV", "hw": 0.93, "wz": 1.37, "wr": 0.37, "len": 4.55, "sill_y": 0.36,
		"shell": [[2.25, 0.44], [2.29, 0.74], [2.14, 0.99], [1.0, 1.11], [-1.95, 1.16], [-2.24, 1.06], [-2.28, 0.46]],
		"glass": [[1.03, 1.1], [0.22, 1.58], [-1.75, 1.6], [-2.1, 1.15]],
		"roof": [[0.26, 1.57], [-1.73, 1.59], [-1.71, 1.68], [0.2, 1.66]],
		"sec_shell": [[0.05, 0.0], [0.0, 0.4], [0.03, 0.84], [0.1, 1.0]],
		"engine": 7400.0, "kw": 120.0, "eff": 0.64, "launch": 4.2, "top": 54.0, "grip": 0.95, "mass": 1700.0, "colour": "#2c3e50",
		"t_acc": 2.5, "t_dec": 6.0, "t_top": 34.0},
	"estate": {"name": "Estate", "hw": 0.9, "wz": 1.39, "wr": 0.325, "len": 4.68,
		"shell": [[2.3, 0.32], [2.36, 0.56], [2.2, 0.8], [1.05, 0.93], [-2.0, 0.99], [-2.33, 0.92], [-2.36, 0.34]],
		"glass": [[1.08, 0.92], [0.24, 1.39], [-2.02, 1.41], [-2.28, 0.99]],
		"roof": [[0.28, 1.38], [-2.0, 1.4], [-1.98, 1.47], [0.22, 1.45]],
		"engine": 7600.0, "kw": 110.0, "eff": 0.66, "launch": 4.4, "top": 58.0, "grip": 1.0, "mass": 1480.0, "colour": "#5d6166",
		"t_acc": 2.6, "t_dec": 6.5, "t_top": 38.0},
}

## Vehicles that only the traffic uses: too heavy for the player's car physics (car.gd's suspension).
## They are not in STYLES, so the car picker never lists them; spec() finds both.
const TRAFFIC_ONLY := {
	"bus": {"name": "Single-deck bus", "hw": 1.27, "wz": 2.8, "wzr": 2.6, "wr": 0.5, "len": 10.8, "sill_y": 0.36, "pillars": 6,
		"shell": [[5.38, 0.44], [5.42, 0.9], [5.36, 1.3], [-5.34, 1.3], [-5.4, 1.2], [-5.42, 0.46]],
		"glass": [[5.36, 1.26], [5.3, 2.56], [-5.3, 2.56], [-5.36, 1.26]],
		"roof": [[5.3, 2.52], [-5.3, 2.52], [-5.28, 3.02], [5.24, 3.02]],
		"sec_shell": [[0.03, 0.0], [0.0, 0.3], [0.0, 0.9], [0.02, 1.0]], "sec_glass": [[0.02, 0.0], [0.04, 1.0]], "sec_roof": [[0.04, 0.0], [0.1, 1.0]],
		"door": true,
		"engine": 20000.0, "kw": 170.0, "launch": 1.2, "top": 25.0, "grip": 0.8, "mass": 11500.0, "colour": "#1d6b4f",
		"t_acc": 1.1, "t_dec": 4.0, "t_top": 22.0},
}

const SEC_SHELL := [[0.05, 0.0], [0.0, 0.42], [0.035, 0.84], [0.13, 1.0]]
const SEC_GLASS := [[0.1, 0.0], [0.22, 1.0]]
const SEC_ROOF := [[0.2, 0.0], [0.21, 1.0]]


## A style's numbers, from STYLES or TRAFFIC_ONLY (the hatch if unknown).
static func spec(style: String) -> Dictionary:
	if STYLES.has(style):
		return STYLES[style]
	if TRAFFIC_ONLY.has(style):
		return TRAFFIC_ONLY[style]
	return STYLES["hatch"]


static func has_style(style: String) -> bool:
	return STYLES.has(style) or TRAFFIC_ONLY.has(style)


## Distance from the middle of the car back to the rear axle.
static func rear_axle(st: Dictionary) -> float:
	return float(st.get("wzr", st.wz))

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
			# damage looks (set_damage): crazed glass is paler and dull, burnt-out glass sooty, dead lamps dark
			"glass_crazed": _mats[name] = paint(Color(0.16, 0.18, 0.19), 0.1, 0.55)
			"glass_burnt": _mats[name] = paint(Color(0.02, 0.018, 0.016), 0.0, 0.95)
			"lamp_dead": _mats[name] = paint(Color(0.07, 0.065, 0.06), 0.1, 0.8)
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
	var st: Dictionary = spec(style)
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
## `cut` leaves out the side panels where the style's doors are (doors_of); the doors fill those holes.
static func _loft(style: String, pts: PackedVector2Array, section: Array, arches: bool, front: float, steps := 34, arch_n := 13, cut := false) -> Mesh:
	var s := _loft_solid(style, pts, section, arches, front, steps, arch_n, cut)
	return TileBuilder.array_mesh(s.v, s.n, s.c, PackedVector2Array(), null)


## The triangles _loft() makes, before they become a mesh (the damage looks dent a copy of them).
static func _loft_solid(style: String, pts: PackedVector2Array, section: Array, arches: bool, front: float, steps := 34, arch_n := 13, cut := false) -> TileBuilder.Solid:
	var doors: Array = doors_of(style) if cut else []
	var rm := _loft_rings(style, pts, section, arches, front, steps, arch_n, _door_edges(doors))
	var rings: Array = rm[0]
	var mids: Array = rm[1]
	var s := TileBuilder.Solid.new()
	var flip := Vector3(-1.0, 1.0, 1.0)
	for r in rings.size() - 1:
		var a: PackedVector3Array = rings[r]
		var b: PackedVector3Array = rings[r + 1]
		var mid: Vector3 = (mids[r] + mids[r + 1]) * 0.5
		var zc := (a[0].z + b[0].z) * 0.5 * front
		for j in a.size() - 1:
			for mirror in 2:
				# a door's panel (the side between the bottom edge and the top edge) is the door's own mesh
				if not doors.is_empty() and j >= 1 and j <= a.size() - 3 and _in_door(doors, zc, (1.0 if mirror == 0 else -1.0) * front):
					continue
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
	return s


## The cross-section rings of a loft (one side, x >= 0) and their middles: [rings, mids]. `extra` are places
## along the car (profile z) that must be stations exactly, such as door edges.
static func _loft_rings(style: String, pts: PackedVector2Array, section: Array, arches: bool, front: float, steps: int, arch_n: int, extra: PackedFloat32Array) -> Array:
	var st: Dictionary = spec(style)
	var axles: Array = [float(st.wz), -rear_axle(st)]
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
		for wz in axles:
			for kk in arch_n:
				zs.append(clampf(float(wz) + ra * cos(kk * PI / float(arch_n - 1)), z0 + 0.002, z1 - 0.002))
	if not extra.is_empty():
		# door edges are exact stations: drop any other station too close to one
		var keep: Array = []
		for z in zs:
			var near := false
			for e in extra:
				if absf(float(z) - e) < 0.006:
					near = true
					break
			if not near:
				keep.append(z)
		zs = keep
		for e in extra:
			if e > z0 + 0.002 and e < z1 - 0.002:
				zs.append(e)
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
			for wz in axles:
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
	return [rings, mids]


static func _mesh(name: String, front: float, style := "hatch") -> Mesh:
	var key := name + str(front) + style
	if _meshes.has(key):
		return _meshes[key]
	var m: Mesh
	var st := spec(style)
	match name:
		"shell": m = _loft(style, _profile(style, "shell"), st.get("sec_shell", SEC_SHELL), true, front, 34, 13, true)
		"glass": m = _loft(style, _profile(style, "glass"), st.get("sec_glass", SEC_GLASS), false, front, 34, 13, true)
		"roof": m = _loft(style, _profile(style, "roof"), st.get("sec_roof", SEC_ROOF), false, front)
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
	var st: Dictionary = spec(style)
	var shell := _profile(style, "shell")
	var glass := _profile(style, "glass")
	var sporty: bool = style in ["wedge", "gt"]
	# solid colours are not metallic; every car gets a lacquer coat
	var grey: bool = absf(col.r - col.g) < 0.06 and absf(col.g - col.b) < 0.06
	var pm := paint(col, 0.45 if grey and col.r < 0.8 else 0.15, 0.38)
	pm.clearcoat_enabled = true
	pm.clearcoat = 1.0
	pm.clearcoat_roughness = 0.04 if shiny else 0.1
	var mis := {}
	for part in ["shell", "glass", "roof"]:
		mis[part] = _add(root, _mesh(part, front, style), _shared("glass") if part == "glass" else pm)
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
	var head_mis: Array = []
	var tail_mis: Array = []
	for xf in fit.head:
		var hm := _add(root, _mesh("lamp", front), head)
		hm.transform = xf
		head_mis.append(hm)
		lamps.append((xf as Transform3D).origin)
	for xf in fit.tail:
		var tm := _add(root, _mesh("lamp", front), tail)
		tm.transform = xf
		tail_mis.append(tm)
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
	var wzr := rear_axle(st)
	var sill_len := float(st.wz) + wzr - ra * 2.0 - 0.06
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(0.03, 0.07, sill_len), _shared("trim"), Vector3(sx * (float(st.hw) - 0.045), float(st.get("sill_y", 0.225)), (float(st.wz) - wzr) * 0.5 * front))
	_box(root, Vector3(0.09, 0.06, 0.12), _shared("rim"), Vector3(-(float(st.hw) - 0.3), 0.21, (_reach(shell, 0.24, -1.0) + 0.03) * front))
	# doors (2.0.0): hinged at their front edge, each one mesh (painted panel + its window glass) whose
	# panel fills the hole left in the shell and glass; scripts/car_doors.gd opens and closes them
	var doors := doors_of(style)
	var door_mis: Array = []
	for i in doors.size():
		var dm := MeshInstance3D.new()
		dm.name = "Door_" + str(doors[i].name)
		dm.mesh = door_mesh(style, i, front, 0)
		dm.set_surface_override_material(0, pm)
		dm.set_surface_override_material(1, _shared("glass"))
		dm.position = door_hinge(style, i, front)
		root.add_child(dm)
		door_mis.append(dm)
	if not doors.is_empty():
		_add(root, _tub(style, front), _shared("trim"))
	# door mirrors ride on the front doors
	var mz := glass[0].x - 0.14
	for sx in [-1.0, 1.0]:
		var host: Node3D = root
		var mp := Vector3(sx * (_half(st, mz) + 0.03), glass[0].y + 0.07, mz * front)
		for i in doors.size():
			var d: Dictionary = doors[i]
			if not d.rear and signf(float(d.lr) * front) == sx and mz > float(d.z0) and mz < float(d.z1):
				host = door_mis[i]
				mp -= host.position
				break
		_add(host, _mesh("mirror", front), pm, mp)
	# painted door (or window) pillars over the side glass, standing on the glass's own slope
	var gsec: Array = st.get("sec_glass", SEC_GLASS)
	var lean := float(gsec[1][0]) - float(gsec[0][0])
	var inset := (float(gsec[0][0]) + float(gsec[1][0])) * 0.5 - 0.008
	var npil := int(st.get("pillars", 1))
	var pz: Array = []
	for k in npil:
		pz.append(b_pillar(style) if npil == 1 else lerpf(glass[1].x, glass[2].x, float(k + 1) / float(npil + 1)))
	if npil == 1 and _four_door(style):
		pz.append(rear_door_end(style) - 0.06)   # the pillar behind the rear doors
	for zb in pz:
		var gs := _span(glass, zb)
		if gs.y - gs.x < 0.05:
			continue
		var pil := BoxMesh.new()
		pil.size = Vector3(0.03, Vector2(lean, gs.y - gs.x).length(), 0.12)
		for sx in [-1.0, 1.0]:
			var mi := _add(root, pil, pm, Vector3(sx * (_half(st, zb) - inset), (gs.x + gs.y) * 0.5, zb * front))
			mi.rotation.z = sx * atan2(lean, gs.y - gs.x)
	if sporty:
		# side intakes (on the doors, so they swing with them) and a rear diffuser
		for sx in [-1.0, 1.0]:
			var ip := Vector3(sx * (float(st.hw) - 0.012), 0.5, -0.45 * front)
			var host: Node3D = root
			for i in doors.size():
				var d: Dictionary = doors[i]
				if signf(float(d.lr) * front) == sx and -0.45 > float(d.z0) and -0.45 < float(d.z1):
					host = door_mis[i]
					ip -= host.position
					break
			var ib := BoxMesh.new()
			ib.size = Vector3(0.02, 0.18, 0.4)
			_add(host, ib, _shared("trim"), ip)
		_box(root, Vector3(float(st.hw) * 1.5, 0.1, 0.08), _shared("trim"), Vector3(0, 0.24, (_reach(shell, 0.24, -1.0) + 0.02) * front))
	var cd: Node = null
	if not doors.is_empty():
		cd = DoorsScript.new()
		cd.name = "CarDoors"
		cd.call("setup", style, front, door_mis)
		root.add_child(cd)
	# the mesh instances and starting looks are kept so set_damage() can dent, darken and break them, and undo it
	return {"root": root, "tail": tail, "head": head, "lamps": lamps, "lit": false, "paint": pm,
		"doors": cd, "door_mis": door_mis,
		"shell_mi": mis.shell, "glass_mi": mis.glass, "roof_mi": mis.roof, "head_mis": head_mis, "tail_mis": tail_mis,
		"style": style, "front": front, "base_col": col, "base_metal": pm.metallic,
		"base_cc_rough": pm.clearcoat_roughness, "dmg_stage": 0, "dmg": 0.0, "broken": false, "burnt": false}


## Give a body (what body() returned) a new paint colour, as body() would have painted it.
static func repaint(parts: Dictionary, col: Color) -> void:
	var pm: StandardMaterial3D = parts.get("paint")
	if pm == null:
		return
	var grey: bool = absf(col.r - col.g) < 0.06 and absf(col.g - col.b) < 0.06
	pm.albedo_color = col
	pm.metallic = 0.45 if grey and col.r < 0.8 else 0.15
	if parts.has("base_col"):
		parts["base_col"] = col
		parts["base_metal"] = pm.metallic
		if float(parts.get("dmg", 0.0)) > 0.0 or bool(parts.get("burnt", false)):
			_damage_paint(parts, float(parts.dmg), bool(parts.burnt))


## Head lamps and the tail lamps' running glow on or off. `parts` is what body() returned; any
## Light3D nodes listed under "beams" are switched with them. Broken head lamps (set_damage) stay dark.
static func set_lights(parts: Dictionary, on: bool) -> void:
	parts["lit"] = on
	var broken: bool = parts.get("broken", false)
	var head: StandardMaterial3D = parts.get("head")
	if head:
		head.emission_energy_multiplier = 2.5 if on and not broken else 0.0
	var tail: StandardMaterial3D = parts.get("tail")
	if tail:
		tail.emission_energy_multiplier = (TAIL_GLOW * (0.5 if broken else 1.0)) if on and not parts.get("burnt", false) else 0.0
	for b in parts.get("beams", []):
		if is_instance_valid(b):
			(b as Node3D).visible = on and not broken


## Brake lights: bright while braking, otherwise the running glow (if the lights are on) or dark. A burnt-out
## car shows none; a broken one only its one remaining, dimmer lamp (the other is hidden by set_damage).
static func set_brake(parts: Dictionary, braking: bool, bright := 4.0) -> void:
	var tail: StandardMaterial3D = parts.get("tail")
	if tail:
		if parts.get("burnt", false):
			tail.emission_energy_multiplier = 0.0
			return
		var k := 0.5 if parts.get("broken", false) else 1.0
		tail.emission_energy_multiplier = (bright if braking else (TAIL_GLOW if parts.get("lit", false) else 0.0)) * k


# ---------- damage looks (2.0.0; driven by scripts/damage_fx.gd from car.gd's damage and wrecked) ----------

## Damage (0..100) at which each stage starts: 1 scuffed and dented, 2 crumpled, 3 smashed (lamps broken,
## glass crazed). Stage 4 is wrecked: burnt out.
const DAMAGE_STAGES := [12.0, 35.0, 70.0]
const DIRT := Color(0.16, 0.15, 0.13)
const BURNT := Color(0.045, 0.04, 0.036)
## How hard each stage crumples the body (0..1).
const DENT_SEVERITY := [0.0, 0.3, 0.6, 1.0, 1.15]

static var _dents := {}    # "part|style|front|stage" -> ArrayMesh


static func damage_stage(dmg: float, wrecked := false) -> int:
	if wrecked:
		return 4
	var s := 0
	for i in DAMAGE_STAGES.size():
		if dmg >= float(DAMAGE_STAGES[i]):
			s = i + 1
	return s


## Show `dmg` (0..100) and wrecked on a body made by body(). Undoes itself: damage 0 and not wrecked gives the
## clean car back. Paint darkens with every point of damage; the shell and roof swap to dented copies when
## the stage changes (built once per style and stage, shared by every car). Returns the stage shown.
static func set_damage(parts: Dictionary, dmg: float, wrecked := false) -> int:
	if not parts.has("shell_mi"):
		return 0
	dmg = clampf(dmg, 0.0, 100.0)
	var stage := damage_stage(dmg, wrecked)
	var style: String = parts.get("style", "hatch")
	var front: float = parts.get("front", 1.0)
	parts["dmg"] = dmg
	parts["burnt"] = wrecked
	_damage_paint(parts, dmg, wrecked)
	if stage != int(parts.get("dmg_stage", 0)) or not parts.has("_dmg_set"):
		parts["_dmg_set"] = true
		parts["dmg_stage"] = stage
		for part in ["shell", "roof"]:
			var mi: MeshInstance3D = parts.get(part + "_mi")
			if mi != null and is_instance_valid(mi):
				mi.mesh = _mesh(part, front, style) if stage == 0 else dented_mesh(style, part, front, stage)
		var gl: MeshInstance3D = parts.get("glass_mi")
		var gmat := _shared("glass_burnt" if stage == 4 else ("glass_crazed" if stage == 3 else "glass"))
		if gl != null and is_instance_valid(gl):
			gl.material_override = gmat
		# the doors dent with the body (same point moves) and their windows craze with it
		var dms: Array = parts.get("door_mis", [])
		for i in dms.size():
			var dm: MeshInstance3D = dms[i]
			if is_instance_valid(dm):
				dm.mesh = door_mesh(style, i, front, stage)
				dm.set_surface_override_material(1, gmat)
		parts["broken"] = stage >= 3
		# lamps: at stage 3 one head lamp hangs loose and one tail lamp is gone; burnt out, all are dark husks
		var hm: Array = parts.get("head_mis", [])
		var tm: Array = parts.get("tail_mis", [])
		var hxf: Array = parts.get("_head_xf", [])
		var txf: Array = parts.get("_tail_xf", [])
		if hxf.is_empty():
			for m in hm:
				hxf.append((m as Node3D).transform)
			for m in tm:
				txf.append((m as Node3D).transform)
			parts["_head_xf"] = hxf
			parts["_tail_xf"] = txf
		for i in hm.size():
			var m: MeshInstance3D = hm[i]
			m.transform = hxf[i]
			m.material_override = parts.head
			if stage >= 3 and i == 0:
				# hanging by its wires: dropped, tipped forward and turned
				m.transform = Transform3D(Basis.from_euler(Vector3(0.7, 0.4, 0.25)), (hxf[i] as Transform3D).origin + Vector3(0.0, -0.1, 0.03 * front))
			if stage == 4:
				m.material_override = _shared("lamp_dead")
		for i in tm.size():
			var m: MeshInstance3D = tm[i]
			m.transform = txf[i]
			m.visible = not (stage >= 3 and i == 1)
			m.material_override = _shared("lamp_dead") if stage == 4 else parts.tail
		var head: StandardMaterial3D = parts.get("head")
		if head:
			head.albedo_color = Color(0.3, 0.3, 0.29) if stage >= 3 else Color(0.9, 0.9, 0.86)
	set_lights(parts, bool(parts.get("lit", false)))
	return stage


## Paint: dirtier, darker and duller with damage; burnt black and matt when wrecked.
static func _damage_paint(parts: Dictionary, dmg: float, burnt: bool) -> void:
	var pm: StandardMaterial3D = parts.get("paint")
	if pm == null:
		return
	var base: Color = parts.get("base_col", pm.albedo_color)
	if burnt:
		pm.albedo_color = BURNT
		pm.metallic = 0.05
		pm.roughness = 0.97
		pm.clearcoat_enabled = false
		return
	var u := clampf(dmg / 100.0, 0.0, 1.0)
	pm.albedo_color = base.lerp(DIRT, 0.55 * u).darkened(0.25 * u)
	pm.metallic = lerpf(float(parts.get("base_metal", 0.15)), 0.05, u)
	pm.roughness = lerpf(0.38, 0.85, u)
	pm.clearcoat_enabled = u < 0.75
	pm.clearcoat = 1.0 - u
	pm.clearcoat_roughness = lerpf(float(parts.get("base_cc_rough", 0.04)), 0.6, u)


## A dented copy of the shell or roof for a damage stage (1..4): the nose pushed in and buckled, the tail
## a little, the sides rippled, the roof sagging when burnt out. Faces are flat-shaded again afterwards so
## the creases catch the light. Deterministic: every car of a style shares one mesh per stage.
static func dented_mesh(style: String, part: String, front: float, stage: int) -> Mesh:
	stage = clampi(stage, 1, 4)
	var key := "%s|%s|%s|%d" % [part, style, str(front), stage]
	if _dents.has(key):
		return _dents[key]
	var st := spec(style)
	var s: TileBuilder.Solid
	if part == "roof":
		s = _loft_solid(style, _profile(style, "roof"), st.get("sec_roof", SEC_ROOF), false, front)
	else:
		s = _loft_solid(style, _profile(style, "shell"), st.get("sec_shell", SEC_SHELL), true, front, 34, 13, true)
	var v := dent_points(s.v, style, front, float(DENT_SEVERITY[stage]), stage == 4)
	var m := TileBuilder.array_mesh(v, _flat_normals(v, s.n), s.c, PackedVector2Array(), null)
	_dents[key] = m
	return m


## Face normals for moved triangles, each turned to the side its old normal (`ref`) faced.
static func _flat_normals(v: PackedVector3Array, ref: PackedVector3Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(v.size())
	for i in range(0, v.size() - 2, 3):
		var fn := (v[i + 1] - v[i]).cross(v[i + 2] - v[i])
		if fn.length() < 1e-9:
			fn = ref[i]
		else:
			fn = fn.normalized()
			if fn.dot(ref[i]) < 0.0:
				fn = -fn
		n[i] = fn
		n[i + 1] = fn
		n[i + 2] = fn
	return n


## Move body points as a crash would (sev 0..1+). Only a point's position decides where it goes, so
## triangles that share a corner stay joined.
static func dent_points(pts: PackedVector3Array, style: String, front: float, sev: float, sag := false) -> PackedVector3Array:
	var st := spec(style)
	var half := float(st.get("len", 4.2)) * 0.5
	var hw := float(st.hw)
	var top := roof_top(style)
	var out := PackedVector3Array()
	out.resize(pts.size())
	for i in pts.size():
		var p := pts[i]
		var z := p.z * front                                   # along the car, nose at +half
		var fz := clampf((z - (half - 1.1)) / 1.1, 0.0, 1.0)  # front crumple zone
		var rz := clampf((-(half - 0.8) - z) / 0.8, 0.0, 1.0) # rear crumple zone
		var w := sin(p.x * 7.3 + p.z * 3.1) * sin(p.z * 5.7 - p.y * 6.1)   # smooth ripple, -1..1
		var q := p
		q.z -= front * (fz * fz * 0.42 + fz * 0.05 * w) * sev
		q.z += front * (rz * rz * 0.22) * sev
		q.y += (fz * (0.07 * sin(p.x * 8.0) - 0.05) + rz * 0.03 * w) * sev
		q.x *= 1.0 - 0.05 * sev * (fz + rz * 0.6)
		if absf(p.x) > hw * 0.7:
			q.x -= signf(p.x) * maxf(w, 0.0) * 0.06 * sev    # door and wing dents
		if sag:
			var mid := clampf(1.0 - absf(z) / maxf(half, 0.1), 0.0, 1.0)
			q.y -= mid * clampf((p.y - top * 0.6) / (top * 0.4), 0.0, 1.0) * 0.16
		out[i] = q
	return out


## Height of the top of the roof above the ground (a van's load box can stand above its cab roof).
static func roof_top(style: String) -> float:
	var top := 0.0
	var st := spec(style)
	for q in st.roof:
		top = maxf(top, float(q[1]))
	for q in st.shell:
		top = maxf(top, float(q[1]))
	return top


## Where the lamps and number plates sit on a style's body:
## {head: [Transform3D, Transform3D], tail: [Transform3D, Transform3D], plate_f: Vector3, plate_r: Vector3}
static func _fittings(style: String, front: float) -> Dictionary:
	var st: Dictionary = spec(style)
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


# ---------- doors (2.0.0, owner request 6; scripts/car_doors.gd opens and closes them) ----------

const DOOR_GAP := 0.004      # shut line left at a door's front and back edges (m)
const DOOR_THICK := 0.05     # outer skin to door card (m)
const STAND_OUT := 0.5       # how far out from the side a figure stands at a door (m)
const STAND_BACK := 0.3      # how far behind the door's back edge it stands, clear of the swing (m)

static var _door_specs := {}  # style -> doors_of()


## Two-door styles say "doors": 2; the bus has its own glazed door ("door": true); the rest have four.
static func _four_door(style: String) -> bool:
	var st := spec(style)
	return not st.get("door", false) and int(st.get("doors", 4)) >= 4


## A style's doors: [{name, lr, z0, z1, rear, glazed, max}]. lr is -1 for the right (driver's, right-hand
## drive) side and +1 for the left; z0..z1 is the door's length along the car (profile z, nose +), hinged at
## z1 (its front edge, at the A or B pillar); max is how far it opens (radians).
static func doors_of(style: String) -> Array:
	if not has_style(style):
		style = "hatch"
	if _door_specs.has(style):
		return _door_specs[style]
	var st := spec(style)
	var out: Array = []
	if st.get("door", false):
		# the bus: one glazed door on the kerb side, just behind the front wheel
		var dz := float(st.wz) - float(st.wr) - 0.75
		out.append({"name": "passenger", "lr": 1.0, "z0": dz - 0.55, "z1": dz + 0.55, "rear": false, "glazed": true, "max": deg_to_rad(80.0)})
	else:
		var g := _profile(style, "glass")
		var zf := g[0].x - 0.06
		var zb := b_pillar(style)
		for lr in [-1.0, 1.0]:
			out.append({"name": "driver" if lr < 0.0 else "passenger", "lr": lr, "z0": zb + 0.06, "z1": zf,
				"rear": false, "glazed": false, "max": deg_to_rad(65.0)})
		if _four_door(style):
			var zr := rear_door_end(style)
			for lr in [-1.0, 1.0]:
				out.append({"name": "rear_driver" if lr < 0.0 else "rear_passenger", "lr": lr, "z0": zr, "z1": zb - 0.06,
					"rear": true, "glazed": false, "max": deg_to_rad(62.0)})
	_door_specs[style] = out
	return out


## Where the B pillar (between the front door and what is behind it) stands, profile z. Four-door cars put
## it a little behind the driver's hips (the seat car_entry.gd uses), two-door cars behind the door glass.
static func b_pillar(style: String) -> float:
	var st := spec(style)
	var g := _profile(style, "glass")
	var zb := (g[1].x + g[2].x) * 0.5 - 0.12
	# two-door cars: far enough back that the door opening reaches 10 cm past the seat's hips (car_entry's
	# seat), but still under the roof (the van's cab stays as it is: its seat is behind the cab door)
	zb = minf(zb, maxf(g[1].x - 0.63, g[2].x + 0.1))
	if _four_door(style):
		var flen := clampf(0.27 * float(st.get("len", 4.2)), 1.0, 1.25)
		zb = minf(g[0].x - 0.06 - flen, g[1].x - 0.47 - 0.15)
	return zb


## Back edge of the rear doors, profile z: over the front half of the rear arch (its lower edge follows the arch).
static func rear_door_end(style: String) -> float:
	var g := _profile(style, "glass")
	return maxf(-rear_axle(spec(style)) - 0.05, g[g.size() - 1].x + 0.3)


## Door edges that the loft must have stations at.
static func _door_edges(doors: Array) -> PackedFloat32Array:
	var e := PackedFloat32Array()
	for d in doors:
		e.append(float(d.z0))
		e.append(float(d.z1))
	return e


## Is profile z inside a door on the body side with x sign sx (mirror 0 is +x)?
static func _in_door(doors: Array, z: float, sx: float) -> bool:
	for d in doors:
		if z > float(d.z0) and z < float(d.z1) and signf(float(d.lr)) == signf(sx):
			return true
	return false


## The hinge of door i in the body's space: on the outer skin at the door's front edge, on the ground.
static func door_hinge(style: String, i: int, front: float) -> Vector3:
	var d: Dictionary = doors_of(style)[i]
	return Vector3(float(d.lr) * front * _half(spec(style), float(d.z1)), 0.0, float(d.z1) * front)


## Hips of someone sitting in a seat, body space: lr -1 the right (driver's) side, rear the back row.
## The front seats match car_entry.gd's seat_local (right-hand drive, nose +Z).
static func seat_point(style: String, lr: float, front := 1.0, rear := false) -> Vector3:
	var st := spec(style)
	var g := _profile(style, "glass")
	var z := g[1].x - 0.47 - (0.8 if rear else 0.0)
	if TRAFFIC_ONLY.has(style):
		# the bus: just inside its door
		var d: Dictionary = doors_of(style)[0]
		z = (float(d.z0) + float(d.z1)) * 0.5
		return Vector3(lr * front * (float(st.hw) - 0.6), 0.9, z * front)
	return Vector3(lr * front * 0.42 * float(st.hw), roof_top(style) - 0.84, z * front)


## Where a figure stands to use door i, body space: on the ground STAND_OUT out from the side, STAND_BACK
## behind the door's back (free) edge, so it is clear of the whole swing (more than the door's length + 0.3 m
## from the hinge) while the door opens or closes. The integration's walk target.
static func door_stand(style: String, i: int, front: float) -> Vector3:
	var st := spec(style)
	var d: Dictionary = doors_of(style)[i]
	var z := float(d.z0) - STAND_BACK
	return Vector3(float(d.lr) * front * (_half(st, z) + STAND_OUT), 0.0, z * front)


## Where the get-in clip starts and the get-out clip ends for door i, body space, on the ground: 0.55 m
## outboard of the seat's hips, level with them (docs/CHARACTERS.md "Car clips frame"), kept inside the
## doorway (the van's seat is behind its cab door, so there the figure moves back to the seat in the clip).
static func door_entry(style: String, i: int, front: float) -> Vector3:
	var d: Dictionary = doors_of(style)[i]
	var seat := seat_point(style, float(d.lr), 1.0, bool(d.rear))
	var z := clampf(seat.z, float(d.z0) + 0.08, maxf(float(d.z1) - 0.3, float(d.z0) + 0.08))
	return Vector3(float(d.lr) * front * (absf(seat.x) + 0.55), 0.0, z * front)


## Door i's mesh for a damage stage (0 clean): surface 0 the painted panel (outer skin, card, edges),
## surface 1 its window glass. Vertices are relative to door_hinge(). Shared by every car of the style.
static func door_mesh(style: String, i: int, front: float, stage := 0) -> ArrayMesh:
	stage = clampi(stage, 0, 4)
	var key := "door|%s|%s|%d|%d" % [style, str(front), i, stage]
	if _meshes.has(key):
		return _meshes[key]
	var st := spec(style)
	var doors := doors_of(style)
	var d: Dictionary = doors[i]
	var sx := signf(float(d.lr) * front)
	var paint := TileBuilder.Solid.new()
	var gl := TileBuilder.Solid.new()
	if d.glazed:
		# a framed glass door: rails top and bottom, glass between
		var zc := (float(d.z0) + float(d.z1)) * 0.5
		var x := sx * (_half(st, zc) + 0.006)
		var ln := float(d.z1) - float(d.z0) - DOOR_GAP * 2.0
		# fill the whole hole cut in the shell and glass: from the sill up to the top of the side glass
		var top := maxf(_span(_profile(style, "glass"), zc).y, 0.8)
		_solid_box(paint, Vector3(x, 0.47, zc * front), Vector3(0.03, 0.1, ln))
		_solid_box(paint, Vector3(x, top - 0.05, zc * front), Vector3(0.03, 0.1, ln))
		_solid_box(gl, Vector3(x, (0.52 + top - 0.1) * 0.5, zc * front), Vector3(0.02, top - 0.62, ln))
	else:
		var edges := _door_edges(doors)
		var sh: Array = _loft_rings(style, _profile(style, "shell"), st.get("sec_shell", SEC_SHELL), true, front, 34, 13, edges)[0]
		_door_skin(paint, sh, d, sx, front, DOOR_THICK, true)
		var gr: Array = _loft_rings(style, _profile(style, "glass"), st.get("sec_glass", SEC_GLASS), false, front, 34, 13, edges)[0]
		_door_skin(gl, gr, d, sx, front, 0.006, false)
	var hinge := door_hinge(style, i, front)
	var am := ArrayMesh.new()
	for s in [paint, gl]:
		var v: PackedVector3Array = (s as TileBuilder.Solid).v
		var n: PackedVector3Array = (s as TileBuilder.Solid).n
		var c: PackedColorArray = (s as TileBuilder.Solid).c
		if v.is_empty():
			# keep two surfaces whatever happens (set_damage sets surface 1's material)
			v = PackedVector3Array([hinge, hinge, hinge])
			n = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
			c = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
		elif stage > 0:
			v = dent_points(v, style, front, float(DENT_SEVERITY[stage]), stage == 4)
			n = _flat_normals(v, n)
		for k in v.size():
			v[k] -= hinge
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_meshes[key] = am
	return am


## The side panel quads of a loft (rings from _loft_rings) inside door d, on body side sx: the outer skin as
## the body had it (less a shut line at the front and back edges), an inner skin `thick` further in facing
## inwards, and with `edges` the faces that close the gap between them all round.
static func _door_skin(s: TileBuilder.Solid, rings: Array, d: Dictionary, sx: float, front: float, thick: float, edges: bool) -> void:
	var sel: Array = []
	for r in rings.size():
		var z: float = (rings[r] as PackedVector3Array)[0].z * front
		if z >= float(d.z0) - 0.0001 and z <= float(d.z1) + 0.0001:
			sel.append(r)
	if sel.size() < 2:
		return
	var n0: int = (rings[sel[0]] as PackedVector3Array).size()
	var j0 := 1
	var j1 := n0 - 3
	var inw := Vector3(-sx * thick, 0.0, 0.0)
	var outv := Vector3(sx, 0.0, 0.0)
	var zmid := (float(d.z0) + float(d.z1)) * 0.5 * front
	var w := Color.WHITE
	for k in sel.size() - 1:
		for j in range(j0, j1 + 1):
			var p0 := _door_pt(rings, sel[k], j, d, sx, front)
			var p1 := _door_pt(rings, sel[k], j + 1, d, sx, front)
			var p2 := _door_pt(rings, sel[k + 1], j + 1, d, sx, front)
			var p3 := _door_pt(rings, sel[k + 1], j, d, sx, front)
			var nn := (p1 - p0).cross(p3 - p0) + (p2 - p1).cross(p3 - p1)
			if nn.length() < 0.000001:
				continue
			nn = nn.normalized()
			if nn.dot(outv) < 0.0:
				nn = -nn
			s.tri(p0, p1, p2, nn, w)
			s.tri(p0, p2, p3, nn, w)
			s.tri(p0 + inw, p1 + inw, p2 + inw, -nn, w)
			s.tri(p0 + inw, p2 + inw, p3 + inw, -nn, w)
		if edges:
			for e in 2:
				var j := j0 if e == 0 else j1 + 1
				var a := _door_pt(rings, sel[k], j, d, sx, front)
				var b := _door_pt(rings, sel[k + 1], j, d, sx, front)
				var en := Vector3.DOWN if e == 0 else Vector3.UP
				s.tri(a, b, b + inw, en, w)
				s.tri(a, b + inw, a + inw, en, w)
	if edges:
		for r in [sel[0], sel[sel.size() - 1]]:
			for j in range(j0, j1 + 1):
				var a := _door_pt(rings, r, j, d, sx, front)
				var b := _door_pt(rings, r, j + 1, d, sx, front)
				var en := Vector3(0.0, 0.0, signf(a.z - zmid))
				s.tri(a, b, b + inw, en, w)
				s.tri(a, b + inw, a + inw, en, w)


## Point j of ring r on side sx, pulled in from the door's front and back edges by the shut line.
static func _door_pt(rings: Array, r: int, j: int, d: Dictionary, sx: float, front: float) -> Vector3:
	var p: Vector3 = (rings[r] as PackedVector3Array)[j]
	p.x *= sx
	var z := p.z * front
	if absf(z - float(d.z1)) < 0.001:
		p.z -= front * DOOR_GAP
	elif absf(z - float(d.z0)) < 0.001:
		p.z += front * DOOR_GAP
	return p


static func _solid_box(s: TileBuilder.Solid, c: Vector3, size: Vector3) -> void:
	var h := size * 0.5
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var nn := Vector3.ZERO
			nn[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = h[(ax + 1) % 3]
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = h[(ax + 2) % 3]
			var m := c + nn * h[ax]
			s.tri(m - u - v, m + u - v, m + u + v, nn, Color.WHITE)
			s.tri(m - u - v, m + u + v, m - u + v, nn, Color.WHITE)


## The cabin behind the doors: a dark floor, inner walls facing in and seats, so an open door or a
## missing window shows an inside instead of the far side of the shell.
static func _tub(style: String, front: float) -> Mesh:
	var key := "tub" + str(front) + style
	if _meshes.has(key):
		return _meshes[key]
	var st := spec(style)
	var doors := doors_of(style)
	var za := INF
	var zb := -INF
	for d in doors:
		za = minf(za, float(d.z0))
		zb = maxf(zb, float(d.z1))
	var shell := _profile(style, "shell")
	var top := INF
	var w := INF
	for k in 9:
		var z := lerpf(za, zb, k / 8.0)
		top = minf(top, _span(shell, z).y)
		w = minf(w, _half(st, z))
	top -= 0.03
	w -= 0.08
	var fl := float(st.get("sill_y", 0.225)) + 0.08
	var s := TileBuilder.Solid.new()
	var col := Color.WHITE
	var A := za * front
	var B := zb * front
	# floor (up), the two side walls and the two ends, all facing into the cabin
	_quad(s, Vector3(-w, fl, A), Vector3(w, fl, A), Vector3(w, fl, B), Vector3(-w, fl, B), Vector3.UP)
	for sg in [-1.0, 1.0]:
		_quad(s, Vector3(sg * w, fl, A), Vector3(sg * w, top, A), Vector3(sg * w, top, B), Vector3(sg * w, fl, B), Vector3(-sg, 0, 0))
	_quad(s, Vector3(-w, fl, A), Vector3(w, fl, A), Vector3(w, top, A), Vector3(-w, top, A), Vector3(0, 0, signf(B - A)))
	_quad(s, Vector3(-w, fl, B), Vector3(w, fl, B), Vector3(w, top, B), Vector3(-w, top, B), Vector3(0, 0, signf(A - B)))
	if STYLES.has(style):
		var rows: Array = [[false, 0.46]]
		if _four_door(style):
			rows.append([true, 2.0 * 0.42 * float(st.hw) + 0.46])
		for row in rows:
			var rear: bool = row[0]
			var xs: Array = [0.0] if rear else [-1.0, 1.0]
			for lr in xs:
				var hp := seat_point(style, -1.0 if lr == 0.0 else lr, front, rear)
				hp.x = 0.0 if lr == 0.0 else hp.x
				var bot := minf(fl, hp.y - 0.13)
				var cy := (bot + hp.y - 0.03) * 0.5
				_solid_box(s, Vector3(hp.x, cy, hp.z + 0.1 * front), Vector3(row[1], hp.y - 0.03 - bot, 0.5))
				_solid_box(s, Vector3(hp.x, hp.y + 0.22, hp.z - 0.2 * front), Vector3(row[1], 0.5, 0.1))
	var m := TileBuilder.array_mesh(s.v, s.n, s.c, PackedVector2Array(), null)
	_meshes[key] = m
	return m


static func _quad(s: TileBuilder.Solid, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nn: Vector3) -> void:
	s.tri(a, b, c, nn, Color.WHITE)
	s.tri(a, c, d, nn, Color.WHITE)


static var _parked := {}   # style -> ArrayMesh


## A whole parked car (body and four wheels) as one low-poly mesh for a MultiMesh: origin on the
## ground under the middle of the car, nose towards +Z. One surface per material; only the paint
## surface takes the MultiMesh instance colour (given as a plain sRGB colour).
static func parked_mesh(style: String) -> ArrayMesh:
	if not has_style(style):
		style = "hatch"
	if _parked.has(style):
		return _parked[style]
	var st: Dictionary = spec(style)
	var am := ArrayMesh.new()
	var shell := _loft(style, _profile(style, "shell"), st.get("sec_shell", SEC_SHELL), true, 1.0, 8, 5)
	var glass := _loft(style, _profile(style, "glass"), st.get("sec_glass", SEC_GLASS), false, 1.0, 6, 5)
	var roof := _loft(style, _profile(style, "roof"), st.get("sec_roof", SEC_ROOF), false, 1.0, 4, 5)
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
	var wzr := rear_axle(st)
	for w in [[-wx, st.wz], [wx, st.wz], [-wx, -wzr], [wx, -wzr]]:
		wheels.append(Transform3D(Basis(Vector3.BACK, PI / 2.0).scaled(Vector3.ONE * k), Vector3(w[0], st.wr, w[1])))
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


