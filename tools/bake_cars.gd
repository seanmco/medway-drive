extends SceneTree
## Makes assets/cars/car_<style>.res (scripts/car_mesh_set.gd) from the Blender files in assets/models. Run it again
## whenever a car_*.glb or car_wheels*.glb changes; tools/new_cars_test.gd fails while they do not match.
##   godot --headless --path . --script res://tools/bake_cars.gd [-- style ...]
## It reads the .glb files themselves, so they need no import first. Prints a table of triangles and surfaces.

const Set = preload("res://scripts/car_mesh_set.gd")
const DIR := "res://assets/models/"
const OUT := "res://assets/cars/"
## Nodes that stay separate; every other one is joined into the body.
const ORDER := ["paint", "glass", "trim", "head", "tail"]

## A far level's windows are opaque and its wheels are plain discs, where the near ones show a dark cabin and dark gaps
## between the spokes. Material name -> [how much of its colour, of its metallic is kept], so that the change of level at
## 25 m does not show as a flash of lighter glass and wheels.
const FAR_TONE := {"glass": [0.8, 0.55]}
const FAR_WHEEL_TONE := {"rim": [0.8, 1.0], "steel": [0.8, 1.0], "chrome": [0.8, 1.0]}

var _scenes := {}
var _tone := {}      # the one of these in use


func _initialize() -> void:
	var want := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var bad := 0
	for style in CarModel.WHEEL_OF:
		if want.is_empty() or style in want:
			if not _bake(style):
				bad += 1
	for s in _scenes.values():
		if s != null:
			(s as Node).free()
	print("BAKE cars %s" % ("DONE" if bad == 0 else "FAILED (%d)" % bad))
	quit(1 if bad > 0 else 0)


func _open(path: String) -> Node3D:
	if not _scenes.has(path):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(path, st) != OK:
			return null
		_scenes[path] = doc.generate_scene(st)
	return _scenes[path]


## What a material is to the game.
static func kind_of(m: Material, near: bool) -> String:
	match m.resource_name:
		"light_head": return "head"
		"light_tail": return "tail"
		"glass": return "glass" if near else "trim"
	var n := m.resource_name
	if n == "paint" or n.begins_with("police_") or n in ["bus_body", "bus_cream", "bus_skirt"]:
		return "paint"
	return "trim"


## Add a mesh's triangles to `into` (kind -> arrays). `only` / `skip`: material names.
func _take(into: Dictionary, mesh: Mesh, xf: Transform3D, near: bool, only := [], skip := []) -> void:
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s) as BaseMaterial3D
		if m.resource_name in skip or (not only.is_empty() and not (m.resource_name in only)):
			continue
		var kind := kind_of(m, near)
		if not into.has(kind):
			into[kind] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "i": PackedInt32Array()}
		var d: Dictionary = into[kind]
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var base: int = d.v.size()
		d.v.append_array(xf * v)
		var nb := xf.basis.orthonormalized()
		d.n.append_array(Transform3D(nb, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		var keep: Array = _tone.get(m.resource_name, [1.0, 1.0])
		var col := m.albedo_color * float(keep[0])
		col.a = 1.0
		var cs := PackedColorArray()
		cs.resize(v.size())
		cs.fill(col if kind == "paint" else Color.WHITE)
		d.c.append_array(cs)
		if kind == "paint":
			d.uv.append_array(a[Mesh.ARRAY_TEX_UV])
		else:
			var uv := PackedVector2Array()
			uv.resize(v.size())
			uv.fill(Vector2(m.metallic * float(keep[1]), m.roughness))
			d.uv.append_array(uv)
			# the colour as one whole number: a MultiMesh of parked cars multiplies COLOR by the paint of each car
			uv.fill(Vector2(col.r8 * 65536 + col.g8 * 256 + col.b8, 0.0))
			d.uv2.append_array(uv)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for k in idx:
			d.i.append(base + k)


func _mesh(from: Dictionary, lods: bool) -> ArrayMesh:
	if from.is_empty():
		return null
	var im := ImporterMesh.new()
	for kind in ORDER:
		if not from.has(kind):
			continue
		var d: Dictionary = from[kind]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = d.v
		a[Mesh.ARRAY_NORMAL] = d.n
		if kind == "trim":
			a[Mesh.ARRAY_TEX_UV2] = d.uv2
		else:
			a[Mesh.ARRAY_COLOR] = d.c
		a[Mesh.ARRAY_TEX_UV] = d.uv
		a[Mesh.ARRAY_INDEX] = d.i
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, kind)
	if lods:
		im.generate_lods(60.0, 25.0, [])
	var m := im.get_mesh()
	var i := 0
	for kind in ORDER:
		if from.has(kind):
			m.surface_set_name(i, kind)
			i += 1
	return m


func _nodes(root: Node3D) -> Array:
	return root.find_children("*", "MeshInstance3D", true, false)


func _xf(n: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D()
	var p: Node = n
	while p != root and p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


func _bake(style: String) -> bool:
	var st: Dictionary = CarModel.spec(style)
	var wd: Array = CarModel.WHEEL_OF[style]
	var paths := [DIR + "car_%s.glb" % style, DIR + "car_%s_lod1.glb" % style, DIR + "car_%s_lod2.glb" % style, DIR + String(wd[0]) + ".glb", DIR + "car_wheels.glb"]
	var ms := Set.new()
	ms.style = style
	for p in paths:
		if _open(p) == null:
			print("BAKE %s: cannot read %s" % [style, p])
			return false
		ms.sources[p] = FileAccess.get_md5(p)
	var root := _open(paths[0])
	var body := {}
	var glass := {}
	var pipe := {}
	var src := 0
	var lamp := [[], []]
	var pl_f := []
	var pl_r := []
	ms.livery = true
	for mi: MeshInstance3D in _nodes(root):
		src += mi.mesh.get_surface_count()
		var xf := _xf(mi, root)
		var nm := String(mi.name)
		for s in mi.mesh.get_surface_count():
			var mn := mi.mesh.surface_get_material(s).resource_name
			if mn == "paint":
				ms.livery = false
			if mn in ["plate_f", "plate_r"] or (mn == "light_head" and nm == "Lights_Head"):
				for v in xf * (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					if mn == "plate_f": pl_f.append(v)
					elif mn == "plate_r": pl_r.append(v)
					else: lamp[0 if v.x < 0.0 else 1].append(v)
		if nm in CarModel.DOOR_NODES.values():
			var d := {}
			_take(d, mi.mesh, Transform3D(xf.basis, Vector3.ZERO), true)
			ms.doors[nm] = [_mesh(d, true), xf.origin]
		elif nm.begins_with("Beacon_"):
			pass
		elif nm == "Exhaust":
			_take(pipe, mi.mesh, xf, true)
		else:
			_take(body, mi.mesh, xf, true, [], ["glass"])
			_take(glass, mi.mesh, xf, true, ["glass"])
	ms.body = _mesh(body, true)
	ms.glass = _mesh(glass, true)
	ms.exhaust = _mesh(pipe, false)
	ms.exhaust_tip = _xf(root.find_child("ExhaustTip", true, false), root).origin
	for side in 2:
		var b := _bounds(lamp[side])
		ms.lamps.append(Vector3(b.get_center().x, b.get_center().y, b.end.z))
	var bf := _bounds(pl_f)
	var br := _bounds(pl_r)
	ms.plate_f = Vector3(bf.get_center().x, bf.get_center().y, bf.end.z)
	ms.plate_r = Vector3(br.get_center().x, br.get_center().y, br.position.z)
	ms.box = ms.body.get_aabb()
	# the lower grille: about 0.29 m up, higher on a body whose bumper is
	var sill := float(st.get("sill_y", 0.225))
	ms.grille_y = 0.29 if sill < 0.35 else sill + 0.08
	ms.grille_z = float(st.len) * 0.4
	for kind in body:
		for v: Vector3 in body[kind].v:
			if absf(v.x) < 0.3 and absf(v.y - ms.grille_y) < 0.06:
				ms.grille_z = maxf(ms.grille_z, v.z)
	# the wheel: unit radius with its axle along X in the file
	var wr1 := _open(paths[3])
	var ax := Transform3D(Basis(Vector3.BACK, PI * 0.5).scaled(Vector3.ONE * 0.34), Vector3.ZERO)
	var w0: Mesh = (wr1.find_child(wd[1], true, false) as MeshInstance3D).mesh
	var w1: Mesh = (wr1.find_child(String(wd[1]) + "_lod1", true, false) as MeshInstance3D).mesh
	var disc: Mesh = (_open(paths[4]).find_child("BrakeDisc", true, false) as MeshInstance3D).mesh
	var t := {}
	_take(t, w0, ax, false, ["rubber"])
	ms.tyre = _mesh(t, true)
	t = {}
	_take(t, w0, ax, false, [], ["rubber"])
	_take(t, disc, ax, false, ["disc"])      # the disc turns with the wheel, so its caliper stays out
	ms.rim = _mesh(t, true)
	t = {}
	var plain: Dictionary = FAR_WHEEL_TONE if wd[0] in ["car_wheels", "car_wheels_b"] else {}      # the others keep their spokes
	_tone = plain
	_take(t, w1, ax, false)
	ms.wheel_far = _mesh(t, false)
	_tone = {}
	# the two far levels, alone and standing on their wheels
	var wr := float(st.wr)
	var wx := float(st.hw) - 0.14
	for lod in [1, 2]:
		var lr := _open(paths[lod])
		var d := {}
		_tone = FAR_TONE
		for mi: MeshInstance3D in _nodes(lr):
			if not String(mi.name).begins_with("Beacon_"):
				_take(d, mi.mesh, _xf(mi, lr), false)
		# a far model without its lamps, or with next to none (the van: no tail lamps, two slivers of head lamp), borrows
		# the near ones, brought out to its skin
		for kind in ["head", "tail"]:
			if body.has(kind) and (not d.has(kind) or _face_area(d[kind]) < 0.35 * _face_area(body[kind])):
				d.erase(kind)
				d[kind] = _on_skin(body[kind], d, 1.0 if kind == "head" else -1.0)
		var alone := _mesh(d, lod == 1)
		_tone = plain
		for sx in [-1.0, 1.0]:
			for z in [float(st.wz), -CarModel.rear_axle(st)]:
				_take(d, w1, Transform3D(Basis(Vector3.UP, 0.0 if sx > 0.0 else PI).scaled(Vector3.ONE * wr), Vector3(sx * wx, wr, z)), false)
		_tone = {}
		if lod == 1:
			ms.lod1 = alone
			ms.parked = _mesh(d, true)
		else:
			ms.lod2 = alone
			ms.far = _mesh(d, false)
	if root.find_child("Beacon_L", true, false) != null:
		for k in 3:
			var r := _open(paths[k])
			var pair := []
			for nm in ["Beacon_L", "Beacon_R"]:
				var n := r.find_child(nm, true, false) as MeshInstance3D
				var d := {}
				_take(d, n.mesh, _xf(n, r), false)
				pair.append(_mesh(d, false))
			ms.beacons.append(pair)
	var err := ResourceSaver.save(ms, OUT + "car_%s.res" % style, ResourceSaver.FLAG_COMPRESS)
	print("BAKE %-10s %s  .glb surfaces %d, now %d" % [style, "ok" if err == OK else "SAVE ERROR %d" % err, src, _surfaces(ms)])
	return err == OK


## The area of a lamp's triangles as seen from straight ahead or behind.
static func _face_area(d: Dictionary) -> float:
	var sum := 0.0
	for k in range(0, d.i.size(), 3):
		sum += absf((d.v[d.i[k + 1]] - d.v[d.i[k]]).cross(d.v[d.i[k + 2]] - d.v[d.i[k]]).z) * 0.5
	return sum


## A copy of a near lamp moved out along the car (sg 1: forwards) as one piece, until 1 cm clear of everything in `skin`
## that would cover any corner of it: a far level's skin is flatter than the near one, and stands up to 10 cm outside it.
static func _on_skin(lamp: Dictionary, skin: Dictionary, sg: float) -> Dictionary:
	var out: Dictionary = lamp.duplicate(true)
	var v: PackedVector3Array = out.v
	for left in [true, false]:      # each side of the car by itself
		var need := 0.01
		for p in v:
			if (p.x > 0.0) != left:
				continue
			for d: Dictionary in skin.values():
				for k in range(0, d.i.size(), 3):
					var hit = Geometry3D.segment_intersects_triangle(p, p + Vector3(0.0, 0.0, 0.25 * sg), d.v[d.i[k]], d.v[d.i[k + 1]], d.v[d.i[k + 2]])
					if hit != null:
						need = maxf(need, ((hit as Vector3).z - p.z) * sg + 0.01)
		for n in v.size():
			if (v[n].x > 0.0) == left:
				v[n].z += need * sg
	out.v = v
	return out


static func _surfaces(ms: Resource) -> int:
	var n: int = ms.body.get_surface_count() + ms.glass.get_surface_count() + ms.exhaust.get_surface_count()
	for d in ms.doors.values():
		n += (d[0] as Mesh).get_surface_count()
	for b in (ms.beacons[0] if not ms.beacons.is_empty() else []):
		n += (b as Mesh).get_surface_count()
	return n


static func _bounds(pts: Array) -> AABB:
	if pts.is_empty():
		return AABB()
	var b := AABB(pts[0], Vector3.ZERO)
	for p in pts:
		b = b.expand(p)
	return b