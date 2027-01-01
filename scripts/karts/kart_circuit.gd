extends Node3D
## Puts a circuit up from its numbers (kart_track.gd, data/karts/*.json): tarmac, grass and lines where the file says "build",
## and in any case the kerbs, tyre walls, gantry, boards and masts, standing on the heights of the line. Kerbs are the kit's
## straight one bent along the track's edge, so any radius and any slope will do. Tyre walls are MultiMeshes.
##   var c := Circuit.new(); add_child(c); c.build(track)      c.lights(red 0..5, green)      c.ground_at(p, where) -> Kart.TRACK...

const Kit = preload("res://scripts/karts/kart_kit.gd")
const Track = preload("res://scripts/karts/kart_track.gd")
const Layers = preload("res://scripts/layers.gd")
const TARMAC := Color("#3c3f41")
const GRASS := Color("#6d7f4c")
const PAINT := Color("#d9d9d2")
const TYRE_L := 2.32
const TYRE_H := 0.40
const GROUP := 8              # tyre walls in one MultiMesh (their distance to the eye is measured to its middle)
const KERB_W := 0.6
const KERB_L := 4.0
const FADE := 1.2             # m past the edge of the tarmac to the full height of the grass

var track: Track = null
var gantry: Node3D = null
var tyre_count := 0
var _kerbs: Array = []        # [s0, s1, side]
var _pit := PackedVector3Array()
var _pit_half := 2.5
var _low := 0.06              # the grass lies this far under the tarmac
var _body: StaticBody3D = null
var _masts: Array[Node3D] = []
var _lit := 0.0


func build(t: Track) -> void:
	track = t
	name = "KartCircuit"
	_body = StaticBody3D.new()
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = Layers.STATIC_MASK
	var slick := PhysicsMaterial.new()
	slick.friction = 0.2
	_body.physics_material_override = slick
	add_child(_body)
	var pit: Dictionary = t.data.get("pit", {})
	if pit.has("points"):
		_pit = t.line(pit.points)
		_pit_half = float(pit.get("width", 5.0)) * 0.5
	if str(t.data.get("ground", "build")) == "build":
		_make_ground()
	for k in t.data.get("kerbs", []):
		var st := t.stretch(k)
		_kerbs.append(st)
		_make_kerb(st)
	for w in t.data.get("walls", []): _make_wall(w)
	_make_gantry()
	for b in t.data.get("boards", []): _make_board(b)


# ---------- ground ----------

static func _mat(grain: float, rough: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/surface.gdshader")
	m.set_shader_parameter("grain", grain)
	m.set_shader_parameter("rough", rough)
	return m


static func _tool() -> SurfaceTool:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	return s


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	if n.y < 0.0:             # seen from above whatever way round it was given (a back face would be lit from below)
		n = -n
		var e := b
		b = d
		d = e
	for p in [a, b, c, a, c, d]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(p)


func _add(st: SurfaceTool, m: Material, solid: bool, shadow := false) -> void:
	var mesh := st.commit()
	if mesh == null or mesh.get_surface_count() == 0: return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if solid: _solid_mesh(mesh)


func _solid_mesh(mesh: Mesh) -> void:
	var cs := CollisionShape3D.new()
	var tri := ConcavePolygonShape3D.new()
	tri.backface_collision = true
	tri.set_faces(mesh.get_faces())
	cs.shape = tri
	_body.add_child(cs)


## A band along the track from off a to off b (metres left of the middle, functions of the sample), da and db under it.
func _band(st: SurfaceTool, a: Callable, b: Callable, da: float, db: float, col: Color, from := 0, to := -1) -> void:
	var n := track.count()
	if to < 0: to = n
	for q in range(from, to):
		var i := posmod(q, n)
		var j := (i + 1) % n
		var ui := track.dir[i].cross(track.left[i])
		var uj := track.dir[j].cross(track.left[j])
		_quad(st, track.pos[i] + track.left[i] * float(a.call(i)) - ui * da, track.pos[j] + track.left[j] * float(a.call(j)) - uj * da,
			track.pos[j] + track.left[j] * float(b.call(j)) - uj * db, track.pos[i] + track.left[i] * float(b.call(i)) - ui * db, col)


func _make_ground() -> void:
	var t := track
	var tar := TARMAC.srgb_to_linear()
	var green := GRASS.srgb_to_linear()
	var white := PAINT.srgb_to_linear()
	var lo := INF
	var hi := -INF
	for p in t.pos:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	if hi - lo > 0.2: _low = 0.45      # on slopes the coarse grass must keep clear of the tarmac
	var road := _tool()
	_band(road, func(i: int) -> float: return -t.half[i], func(i: int) -> float: return t.half[i], 0.0, 0.0, tar)
	var pitst := _tool()
	for i in _pit.size() - 1:
		var d := (_pit[i + 1] - _pit[i]).normalized()
		var d0 := (_pit[i] - _pit[i - 1]).normalized() if i > 0 else d
		var d1 := (_pit[i + 2] - _pit[i + 1]).normalized() if i + 2 < _pit.size() else d
		var s0 := Vector3.UP.cross((d + d0).normalized()) * _pit_half
		var s1 := Vector3.UP.cross((d + d1).normalized()) * _pit_half
		var dn := Vector3.UP * 0.012
		_quad(pitst, _pit[i] - s0 - dn, _pit[i + 1] - s1 - dn, _pit[i + 1] + s1 - dn, _pit[i] + s0 - dn, tar)
	var tarm := _mat(0.3, 0.78)
	_add(road, tarm, true)
	_add(pitst, tarm, true)
	var verge := _tool()
	for sd in [-1.0, 1.0]:
		_band(verge, func(i: int) -> float: return sd * t.half[i], func(i: int) -> float: return sd * (t.half[i] + FADE), 0.0, _low, green)
		if _low > 0.1:
			_band(verge, func(i: int) -> float: return sd * (t.half[i] + FADE), func(i: int) -> float: return sd * (t.half[i] + 7.0), _low * 0.4, _low * 1.3, green)
	_add(verge, _mat(0.35, 0.92), true)
	_make_grass(green)
	# painted: both edges, the start line, the places on the grid
	var marks := _tool()
	for sd in [-1.0, 1.0]:
		_band(marks, func(i: int) -> float: return sd * (t.half[i] - 0.17), func(i: int) -> float: return sd * (t.half[i] - 0.05), -0.006, -0.006, white)
	_mark(marks, 0.0, 0.3, t.half_at(0.0) - 0.2, -t.half_at(0.0) + 0.2, white)
	for k in t.slots():
		var g := t.grid(k)
		_mark(marks, float(g[0]) + 1.15, 0.08, float(g[1]) + 0.8, float(g[1]) - 0.8, white)
		for e in [0.8, -0.8]: _mark(marks, float(g[0]) + 0.75, 0.4, float(g[1]) + e + 0.04, float(g[1]) + e - 0.04, white)
	_add(marks, _mat(0.2, 0.6), false)


## A painted bar at s, `long` metres along the track, from off a to off b.
func _mark(st: SurfaceTool, s: float, long: float, a: float, b: float, col: Color) -> void:
	var u := track.up(s) * 0.007
	_quad(st, track.at(s, a) + u, track.at(s + long, a) + u, track.at(s + long, b) + u, track.at(s, b) + u, col)


## Grass round the circuit, on the height of the nearest pieces of track.
func _make_grass(col: Color) -> void:
	var box := AABB(track.pos[0], Vector3.ZERO)
	for p in track.pos: box = box.expand(p)
	for p in _pit: box = box.expand(p)
	box = box.grow(36.0)
	var cell := 5.0
	var nx := ceili(box.size.x / cell)
	var nz := ceili(box.size.z / cell)
	var h := PackedFloat32Array(); h.resize((nx + 1) * (nz + 1))
	var some := PackedVector3Array()
	for i in range(0, track.count(), 5): some.append(track.pos[i])
	for p in _pit: some.append(p)
	for x in nx + 1:
		for z in nz + 1:
			var q := Vector2(box.position.x + x * cell, box.position.z + z * cell)
			var sum := 0.0
			var w := 0.0
			for p in some:
				var k := 1.0 / pow(Vector2(p.x, p.z).distance_squared_to(q) + 4.0, 2.0)
				sum += p.y * k
				w += k
			h[x * (nz + 1) + z] = sum / w - _low * (1.0 if _low < 0.1 else 1.4)
	var st := _tool()
	for x in nx:
		for z in nz:
			var a := Vector3(box.position.x + x * cell, h[x * (nz + 1) + z], box.position.z + z * cell)
			var b := Vector3(a.x + cell, h[(x + 1) * (nz + 1) + z], a.z)
			var c := Vector3(a.x + cell, h[(x + 1) * (nz + 1) + z + 1], a.z + cell)
			var d := Vector3(a.x, h[x * (nz + 1) + z + 1], a.z + cell)
			_quad(st, a, b, c, d, col)
	_add(st, _mat(0.35, 0.92), true)


## What a kart at `where` (kart_track.gd find) stands on: 0 track, 1 kerb, 2 grass (kart.gd's names).
func ground_at(p: Vector3, where: Dictionary) -> int:
	var h := track.half[where.i]
	var off: float = where.off
	if absf(off) <= h + 0.1: return 0
	if absf(off) <= h + KERB_W + 0.1:
		for k in _kerbs:
			if signf(off) == k[2] and fposmod(float(where.s) - float(k[0]), track.length) <= float(k[1]) - float(k[0]): return 1
	for i in _pit.size() - 1:
		var c := Geometry3D.get_closest_point_to_segment(p, _pit[i], _pit[i + 1])
		if Vector2(c.x - p.x, c.z - p.z).length() <= _pit_half: return 0
	return 2


# ---------- kerbs ----------

## A mesh of the kit (along X, the track on +Z, z = 0 its edge) bent along the edge: its middle at s, on side sd.
func _bend(src: ArrayMesh, s: float, sd: float, out: Array) -> void:
	var a := src.surface_get_arrays(0)
	var o: int = (out[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in vs.size():
		var q := s + vs[i].x * sd
		var l := track._mix(track.left, q).normalized()
		var f := track.along(q)
		var u := track.up(q)
		out[Mesh.ARRAY_VERTEX].append(track.at(q) + l * sd * (track.half_at(q) - vs[i].z) + u * vs[i].y)
		out[Mesh.ARRAY_NORMAL].append((f * sd * ns[i].x + u * ns[i].y - l * sd * ns[i].z).normalized())
	for k in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]: out[k].append_array(a[k])
	for i in a[Mesh.ARRAY_INDEX]: out[Mesh.ARRAY_INDEX].append(o + i)


func _make_kerb(st: Array) -> void:
	var sd: float = st[2]
	var n := maxi(1, roundi((float(st[1]) - float(st[0])) / KERB_L))
	var made := []
	for level in ["Part", "Part_far"]:
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = PackedVector3Array()
		out[Mesh.ARRAY_NORMAL] = PackedVector3Array()
		out[Mesh.ARRAY_COLOR] = PackedColorArray()
		out[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
		out[Mesh.ARRAY_TEX_UV2] = PackedVector2Array()
		out[Mesh.ARRAY_INDEX] = PackedInt32Array()
		for k in n: _bend(Kit.parts_of("kerb")[level][0], float(st[0]) + (k + 0.5) * KERB_L, sd, out)
		var a := float(st[0])
		var b := a + n * KERB_L
		# (its -X end is the first one on the left side of the track, the last one on the right)
		_bend(Kit.parts_of("kerb_end_l")[level][0], a if sd > 0.0 else b, sd, out)
		_bend(Kit.parts_of("kerb_end_r")[level][0], b if sd > 0.0 else a, sd, out)
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		m.surface_set_material(0, Kit.material())
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.name = "Kerb" + level
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if level == "Part": mi.visibility_range_end = 45.0
		else: mi.visibility_range_begin = 45.0
		add_child(mi)
		made.append(mi)
	made[1].custom_aabb = made[0].mesh.get_aabb()      # one middle for both, so they change at the same place
	made[0].custom_aabb = made[0].mesh.get_aabb()
	_solid_mesh(made[0].mesh)


# ---------- tyre walls ----------

func _make_wall(w: Dictionary) -> void:
	var path := PackedVector3Array()
	var sd := 1.0
	if w.has("points"):
		path = track.line(w.points)
	else:
		var st := track.stretch(w)
		sd = st[2]
		var s: float = st[0]
		while s <= float(st[1]):
			path.append(_foot(s, sd * (track.half_at(s) + float(w.get("off", 4.0)))))
			s += 0.5
	if path.size() < 2: return
	var high := int(w.get("high", 1))
	# pieces of one length, end to end along the path
	var xfs: Array[Transform3D] = []
	var a := path[0]
	for i in range(1, path.size()):
		while a.distance_to(path[i]) >= TYRE_L:
			var b := a + (path[i] - a).normalized() * TYRE_L if path.size() < 40 or a.distance_to(path[i]) > TYRE_L * 1.2 else path[i]
			var x := (b - a).normalized()
			var z := x.cross(Vector3.UP).normalized()
			xfs.append(Transform3D(Basis(x, z.cross(x).normalized(), z), (a + b) * 0.5))
			a = b
	tyre_count += xfs.size() * high
	var slab := BoxShape3D.new()
	slab.size = Vector3(TYRE_L + 0.12, TYRE_H * high + 0.8, 0.54)      # (higher than drawn: nothing climbs over it)
	for x in xfs:
		var cs := CollisionShape3D.new()
		cs.shape = slab
		cs.transform = x.translated_local(Vector3.UP * (slab.size.y * 0.5 - 0.2))
		_body.add_child(cs)
	for g in range(0, xfs.size(), GROUP):
		for odd in 2:
			var some: Array[Transform3D] = []
			for i in range(g, mini(g + GROUP, xfs.size())):
				if i % 2 == odd:
					for h in high: some.append(xfs[i].translated_local(Vector3.UP * TYRE_H * h))
			if some.is_empty(): continue
			var near := _tyres(some, "Part", odd)
			var far := _tyres(some, "Part_far", odd)
			near.visibility_range_end = 32.0
			far.visibility_range_begin = 32.0
			far.custom_aabb = near.get_aabb()
			near.custom_aabb = near.get_aabb()


func _tyres(xfs: Array[Transform3D], level: String, odd: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Kit.parts_of("tyre_wall")[level][0]
	mm.instance_count = xfs.size()
	var mid := Vector3.ZERO
	for x in xfs: mid += x.origin / xfs.size()
	for i in xfs.size(): mm.set_instance_transform(i, xfs[i].translated(-mid))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Tyres"
	mi.multimesh = mm
	mi.position = mid
	add_child(mi)
	mi.set_instance_shader_parameter("paint", Kit.COLOURS.red if odd == 0 else Kit.COLOURS.blue)
	return mi


## The ground beside the track, off metres left of the middle: from the physics when the world has its own ground, else on the grass.
func _foot(s: float, off: float) -> Vector3:
	var p := track.at(s, off)
	if str(track.data.get("ground", "build")) == "build":
		var l := track._mix(track.left, s)
		return Vector3(p.x, track.at(s).y + l.y * clampf(off, -track.half_at(s), track.half_at(s)) - _low * 0.9, p.z)
	return on_ground(p)


func on_ground(p: Vector3) -> Vector3:
	if not is_inside_tree(): return p
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 4.0, p + Vector3.DOWN * 8.0, Layers.GROUND_MASK))
	return hit.position if not hit.is_empty() else p


# ---------- gantry, boards ----------

func _make_gantry() -> void:
	gantry = Kit.part("start_gantry")
	var xf := track.stand(0.0)
	var f := Vector3(xf.basis.z.x, 0.0, xf.basis.z.z).normalized()
	var wide := maxf(1.0, (track.half_at(0.0) * 2.0 + 0.3) / 8.3)
	gantry.transform = Transform3D(Basis(Vector3.UP.cross(f) * wide, Vector3.UP, f), track.at(0.15))
	add_child(gantry)
	for sx in [-1.0, 1.0]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(1.0, 3.6, 1.2)
		cs.shape = b
		cs.transform = Transform3D(gantry.transform.basis.orthonormalized(), gantry.transform * Vector3(sx * 4.65, 1.8, 0.0))
		_body.add_child(cs)
	lights(0, false)


func lights(red: int, green: bool) -> void:
	if gantry == null: return
	for i in 5:
		(gantry.get_node("Red_%d" % (i + 1)) as MeshInstance3D).set_instance_shader_parameter("lamp", 4.0 if i < red else 0.0)
		(gantry.get_node("Green_%d" % (i + 1)) as MeshInstance3D).set_instance_shader_parameter("lamp", 4.0 if green else 0.0)
	(gantry.get_node("Red_far") as MeshInstance3D).set_instance_shader_parameter("lamp", 5.0 * red / 5.0)
	(gantry.get_node("Green_far") as MeshInstance3D).set_instance_shader_parameter("lamp", 4.0 if green else 0.0)


## The floodlights: 0 by day, 1 in the dark (daynight.gd `night`). No shadows; by day there is no light at all to pay for.
func floods(k: float) -> void:
	if absf(k - _lit) < 0.02 and (k > 0.02) == (_lit > 0.02): return
	_lit = k
	for m in _masts:
		var l := m.get_node_or_null("Flood") as OmniLight3D
		if l == null:
			if k <= 0.02: continue
			l = OmniLight3D.new()
			l.name = "Flood"
			l.position = Vector3(0.0, 7.5, 1.2)
			l.omni_range = 75.0
			l.omni_attenuation = 0.7
			l.light_color = Color("#e8f0ff")
			l.light_specular = 0.3
			l.shadow_enabled = false
			m.add_child(l)
		l.visible = k > 0.02
		l.light_energy = 4.5 * k
		for n in ["Lamp", "Lamp_far"]:
			var mi := m.get_node_or_null(n) as GeometryInstance3D
			if mi != null: mi.set_instance_shader_parameter("lamp", 6.0 * k)


func _make_board(b: Dictionary) -> void:
	var n := Kit.part(str(b.part))
	var f: Array = b.get("face", [0, 1])
	var d := (track.to_world.basis * Vector3(f[0], 0.0, f[1])).normalized()
	var at: Array = b.at
	var p := track.to_world * Vector3(at[0], at[1], at[2])
	if str(track.data.get("ground", "build")) != "build": p = on_ground(p)
	elif _low > 0.1:
		var w := track.find(p)
		p.y = track.pos[w.i].y - _low
	else: p.y -= _low
	n.transform = Transform3D(Basis(Vector3.UP.cross(d), Vector3.UP, d), p)
	add_child(n)
	if str(b.part) == "flood_mast": _masts.append(n)
	var cs := CollisionShape3D.new()
	var c := BoxShape3D.new()
	c.size = Vector3(0.3, 4.0, 0.3) if str(b.part) == "flood_mast" else Vector3(1.0 if str(b.part) == "pit_sign" else 0.6, 1.6, 0.4)
	cs.shape = c
	cs.transform = n.transform.translated_local(Vector3.UP * c.size.y * 0.5)
	_body.add_child(cs)
