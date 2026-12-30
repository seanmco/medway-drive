class_name LmRochA
## What all the scripts of the High Street from Rochester Bridge to Chatham share: the one material of their models
## (scripts/roch_look.gd), near and far versions, collision helpers. And, on the ground at the bridge end, the railway's cream
## and green girders over Corporation Street (tools/blender/lm_roch_a.py). The dressing LmBridges drew on the two viaduct
## records of tile "-2_-1" that start at (-1678.2, -34.9) and (-1939.1, -209.6) is replaced by that: their style is 11.

## First point of each mapped footprint that a model here replaces (add this list to LandmarkSets.skipped).
const SKIP: Array[Vector2] = [
	Vector2(-1958.6, -145.7),   # the Royal Crown and the block behind it: both outlines start here
	Vector2(-1890.1, -128.5),   # corner pub, High Street / Corporation Street
]

## Foot of the railway wall's outer faces, for collision: broken at Gas House Road, where the street runs under.
const WALL := [
	[-1904.3, -169.7, -1903.3, -169.0, -1897.8, -165.1, -1891.5, -161.6, -1885.2, -158.2, -1879.0, -154.8, -1872.7, -151.5, -1866.5, -148.1, -1860.3, -144.7, -1854.0, -141.3, -1847.8, -137.9, -1840.84, -134.2, -1834.04, -130.3, -1827.14, -126.4, -1820.24, -122.4, -1813.34, -118.5, -1806.44, -114.6, -1799.5, -110.5, -1792.6, -106.6, -1785.7, -102.7, -1778.8, -98.8, -1771.9, -94.8, -1765.0, -90.9, -1762.5, -89.4],
	[-1749.7, -81.7, -1747.2, -80.3, -1741.2, -76.8, -1735.2, -73.3, -1729.3, -69.7, -1723.4, -66.2, -1717.8, -62.2, -1712.0, -58.2, -1706.2, -54.1, -1700.6, -50.1, -1695.4, -45.8, -1690.3, -41.5, -1685.1, -37.1, -1679.9, -32.8],
	[-1726.7, -77.8, -1732.8, -81.5, -1738.8, -85.2, -1743.3, -88.0],
	[-1763.3, -99.3, -1768.4, -102.2, -1774.6, -105.7, -1780.9, -109.2, -1787.1, -112.7, -1793.3, -116.3, -1799.5, -119.8, -1805.8, -123.4, -1812.1, -126.9, -1818.3, -130.4, -1824.6, -134.0, -1830.9, -137.5, -1837.2, -141.1, -1842.2, -143.9, -1848.1, -147.4, -1854.0, -150.9, -1860.0, -154.4, -1865.9, -157.9, -1871.8, -161.4, -1875.6, -163.6, -1880.8, -166.7, -1883.9, -168.6, -1889.8, -172.5, -1895.4, -176.1, -1900.8, -180.0, -1905.7, -183.7],
]
const COLUMNS: Array[Vector2] = [Vector2(-1941.16, -202.25), Vector2(-1935.81, -197.44), Vector2(-1930.46, -192.61), Vector2(-1925.19, -187.71), Vector2(-1919.92, -182.8), Vector2(-1908.91, -173.75), Vector2(-1941.71, -214.86), Vector2(-1936.46, -209.93), Vector2(-1931.24, -204.97), Vector2(-1926.07, -199.96), Vector2(-1920.74, -195.1), Vector2(-1909.71, -185.99)]


const Look = preload("res://scripts/roch_look.gd")




static var _plain: ShaderMaterial      # Look's "roch": every surface of a model but its see-through glass


## The surfaces of scripts/roch_look.gd, under Landmarks' names, for LmChatham._blender().
static func _materials() -> void:
	if _plain != null:
		return
	var sh := Shader.new()
	sh.code = Look.SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("photos", load(Look.ARRAY + "col.jpg"))
	m.set_shader_parameter("reliefs", load(Look.ARRAY + "nrm.jpg"))
	var st: Array[Vector4] = []
	for row: Array in Look.STYLES:
		st.append(Vector4(row[0], row[1], row[2], row[3]))
	m.set_shader_parameter("styles", st)
	var cl := StandardMaterial3D.new()                # shop window glass
	cl.albedo_color = Color(0.5, 0.58, 0.62, 0.16)
	cl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cl.roughness = 0.08
	cl.metallic_specular = 0.7
	Landmarks._mats["rc_clear"] = cl
	Landmarks._mats["roch"] = StandardMaterial3D.new()             # stands in for _plain, which is no StandardMaterial3D: see dress()
	Landmarks._mats["roch_shadow"] = StandardMaterial3D.new()
	_plain = m


## LmChatham._blender() for a model imported with tools/roch_slim_import.gd.
static func blender(file: String, nm: String, x: float, y: float, z: float, foot: Array, top: float, y_lo := NAN) -> Node3D:
	_materials()
	return dress(LmChatham._blender(file, nm, x, y, z, foot, top, y_lo))


## Puts Look's shader on every surface named "roch".
static func dress(n: Node3D) -> Node3D:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			if src != null and src.resource_name == "roch":
				mi.set_surface_override_material(s, _plain)
	return n


const NEAR := 170.0          # past this (plus half the model's length) the plain far version is drawn
const FAR := 1800.0


## A model with its walls, its night windows and its far version (<file>_far.glb).
static func _model(file: String, nm: String, x: float, y: float, z: float, foot: Array, top: float, y_lo := NAN) -> Node3D:
	var n := blender(file, nm, x, y, z, foot, top, y_lo)
	_far(n, file, Vector3(x, y, z))
	return n


static func _far(n: Node3D, file: String, at: Vector3) -> void:
	var near := n.find_children("*", "MeshInstance3D", true, false)
	var ps: PackedScene = load("res://assets/models/%s_far.glb" % file.get_basename())
	if ps == null or near.is_empty():
		return
	# both are switched by the distance to the middle of the same box
	var box: AABB = (near[0] as MeshInstance3D).mesh.get_aabb().grow(0.5)
	var swap := NEAR + maxf(box.size.x, box.size.z) * 0.5
	for mi: MeshInstance3D in near:
		mi.custom_aabb = box
		mi.visibility_range_end = swap
		mi.visibility_range_end_margin = 0.0
	var inst := ps.instantiate()
	for src: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		var f := MeshInstance3D.new()
		f.name = "Far"
		f.mesh = src.mesh
		f.cast_shadow = src.cast_shadow
		f.position = at
		f.custom_aabb = box
		f.visibility_range_begin = swap
		f.visibility_range_end = FAR
		var cost := 0.0
		for s in f.mesh.get_surface_count():
			f.set_surface_override_material(s, _plain)
			cost += Landmarks.PACE_SURFACE_US + Landmarks.PACE_VERTEX_US * (f.mesh as ArrayMesh).surface_get_array_len(s)
		Landmarks.pace(cost)
		n.add_child(f)
	inst.free()


## Models to add for one map tile ("i_j"). The buildings of this part are drawn by lm_sv_roch_west.gd now.
static func factories(key: String) -> Array:
	return [_rail_girder] if key == "-2_-1" else []


## A group of buildings, <file>.glb near and the one surface of <file>_far.glb beyond `near_m`, both made round (at.x, at.y).
static func pair(file: String, nm: String, at: Vector2, near_m: float, far_m: float) -> Node3D:
	var root := Node3D.new()
	root.name = nm
	_near_far(root, [blender(file + ".glb", "near", at.x, 0.0, at.y, [], 0.0), blender(file + "_far.glb", "far", at.x, 0.0, at.y, [], 0.0)], near_m, far_m)
	return root


## A model whose far version is a part, named after it, of a file shared with its neighbours. Both are made round `at`.
## `kept` holds that file until the last of the neighbours has been made, so that it is read once.
static func pair_in(file: String, far_file: String, at: Vector3, near_m: float, far_m: float, kept := {}) -> Node3D:
	if not kept.has(far_file):
		kept[far_file] = load("res://assets/models/%s.glb" % far_file)
	var root := Node3D.new()
	root.name = file
	var far := blender(far_file + ".glb", "far", at.x, at.y, at.z, [], 0.0)
	for mi: MeshInstance3D in far.find_children("*", "MeshInstance3D", true, false):
		if not String(mi.name).begins_with(file):
			mi.free()
	_near_far(root, [blender(file + ".glb", "near", at.x, at.y, at.z, [], 0.0), far], near_m, far_m)
	return root


## Near and far are switched by the distance to the middle of the same box, else neither is drawn for a few centimetres.
static func _near_far(root: Node3D, two: Array, near_m: float, far_m: float) -> void:
	var box := AABB()
	var first := true
	for n: Node3D in two:
		root.add_child(n)
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			box = mi.mesh.get_aabb() if first else box.merge(mi.mesh.get_aabb())
			first = false
	for k in 2:
		for mi: MeshInstance3D in (two[k] as Node3D).find_children("*", "MeshInstance3D", true, false):
			mi.custom_aabb = box.grow(0.5)
			mi.visibility_range_begin = near_m if k == 1 else 0.0
			mi.visibility_range_end = far_m if k == 1 else near_m
			mi.visibility_range_begin_margin = 0.0
			mi.visibility_range_end_margin = 0.0


## The map's features as the walkers' lines should see them on this tile: the
## park path that ends at the railway wall stops short of it, so that its end is not joined to the pavement beyond the wall.
## The features themselves are not changed (call it on what WalkGraph.build() is given).
static func walk_feats(feats: Array, key: String) -> Array:
	if key != "-2_-1":
		return feats
	var out := feats.duplicate()
	for i in out.size():
		var f: Dictionary = out[i]
		var nm := str((f["t"] as Dictionary).get("name", ""))
		if not (f["t"] as Dictionary).has("highway") or nm not in ["Eventide Park", "Bull Lane"]:
			continue
		var p: Array = (f["p"] as Array).duplicate()
		if nm == "Bull Lane":              # through the middle of the museum gate, not its pillar
			for k in range(0, p.size() - 3, 2):
				if Vector2(p[k], p[k + 1]).distance_to(Vector2(-18946, -1054)) < 2.0 and Vector2(p[k + 2], p[k + 3]).distance_to(Vector2(-18877, -1094)) < 2.0:
					var h := f.duplicate()
					h["p"] = p.slice(0, k + 2) + [-18949, -1069, -18925, -1081] + p.slice(k + 2)
					out[i] = h
					break
			continue
		if Vector2(p[0], p[1]).distance_to(Vector2(-17727, -1052)) < 3.0 and p.size() > 24:
			p = p.slice(14)
		else:
			continue
		var g := f.duplicate()
		g["p"] = p
		out[i] = g
	return out


## Centre of the clock tower and its turn. The bearings in two of the owner's pictures put it 3.4 m further out, but there it
## stood across Bull Lane's footpath: its outer face is now in line with the wing's yard wall.
const TOWER := Vector2(-1881.22, -109.89)
const TOWER_YAW := 0.527


static func _rail_girder() -> Node3D:
	var n := _model("ra_rail_girder.glb", "Rail girders", -1920.0, 0.0, -188.0, [], 0.0)
	for c in COLUMNS:
		_solid(n, Vector3(c.x, 5.9, c.y), Vector3(0.9, 6.0, 0.9))
	return n


static func _solid(n: Node3D, at: Vector3, size: Vector3, yaw := 0.0) -> void:
	var sh := BoxShape3D.new()
	sh.size = size
	_body(n, sh, Transform3D(Basis(Vector3.UP, yaw), at))


static func _body(n: Node3D, sh: Shape3D, xf: Transform3D) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.transform = xf
	body.add_child(cs)
	n.add_child(body)
