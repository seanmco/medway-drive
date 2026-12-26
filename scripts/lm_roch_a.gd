class_name LmRochA
## Rochester, west end of the High Street and Corporation Street (part A): the Royal Crown and the buff block behind
## it on the Esplanade, the orange brick corner pub at the mouth of the High Street, the Guildhall with its mansard
## wing and clock tower, and the railway's cream and green girders and brown brick wall beside Corporation Street.
## Models: tools/blender/lm_roch_a.py and tools/blender/lm_rochester_guildhall.py. One entry per map tile: factories().
##
## Replaces: LmRochester._royal_crown() and LmRochester's "rochester_guildhall.glb" entry (this one adds the tower's
## collision and the materials), and the dressing LmBridges draws on the two viaduct records of tile "-2_-1" that
## start at (-1678.2, -34.9) and (-1939.1, -209.6): their leading style 3 becomes 11, which draws nothing.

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


## Brick photos with their pale mortar toned down (tools/make-soft-brick.ps1): the same average colour and the same relief
## map, about half the contrast. Used by all the Rochester High Street scripts.
const SOFT := ["Bricks097", "brick_bridge_gemini", "stock_brick_gemini"]


## `m`, a brick material of its own (not one of Landmarks' shared ones), with the softer photo and a gentler relief.
static func soft_brick(m: StandardMaterial3D, id: String) -> StandardMaterial3D:
	if id in SOFT:
		m.albedo_texture = Landmarks._tex("res://assets/tex/%s_soft/col.jpg" % id)
		m.normal_scale = 0.3
	else:
		m.normal_scale = 0.4
	return m


static var _plain: ShaderMaterial      # Look's "roch": everything without a photo


## The surfaces of scripts/roch_look.gd, under Landmarks' names, for LmChatham._blender().
static func _materials() -> void:
	if _plain != null:
		return
	var sh := Shader.new()
	sh.code = Look.SHADER
	_plain = ShaderMaterial.new()
	_plain.shader = sh
	Landmarks._mats["roch"] = StandardMaterial3D.new()             # stands in for _plain, which is no StandardMaterial3D: see dress()
	Landmarks._mats["roch_shadow"] = StandardMaterial3D.new()
	for key: String in Look.PHOTOS:
		var p: Array = Look.PHOTOS[key]
		# the colour goes in afterwards: Landmarks.pbr() keeps its materials by a colour that stops at 1
		var m := Landmarks.pbr(p[0], p[1], Color.WHITE).duplicate() as StandardMaterial3D
		if p[3] == "mean" or p[0] in SOFT:
			soft_brick(m, p[0])
		m.albedo_color = Look.base(key).linear_to_srgb()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		Landmarks._mats[key] = m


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


## Models to add for one map tile ("i_j"); empty for every tile but "-2_-1".
static func factories(key: String) -> Array:
	if key != "-2_-1":
		return []
	_materials()
	return [
		func(): return _model("ra_royal_crown.glb", "The Royal Crown", -1948.0, 7.6, -143.0,
			[-1937.3, -141.6, -1945.6, -152.0, -1946.9, -152.9, -1948.4, -153.2, -1950.5, -152.5, -1958.6, -145.7,
			 -1952.9, -138.8, -1946.8, -132.7], 16.0, 6.0),
		func(): return _model("ra_crown_rear.glb", "Esplanade block", -1955.0, 7.2, -136.0,
			[-1958.6, -145.7, -1965.4, -138.9, -1954.15, -126.35, -1948.3, -134.2, -1952.9, -138.8], 18.0, 5.5),
		func(): return _model("ra_corner_pub.glb", "Corner pub", -1898.0, 7.1, -126.0,
			[-1890.1, -128.5, -1904.6, -134.6, -1908.2, -130.4, -1900.9, -117.8, -1888.5, -125.4], 14.0, 5.5),
		func(): return _guildhall(),
		func(): return _rail_girder(),
		func(): return _rail_wall(),
	]


static func _guildhall() -> Node3D:
	var n := _model("rochester_guildhall.glb", "Rochester Guildhall", -1880.0, 6.8, -100.0,
		[-1870.1, -92.5, -1868.0, -88.8, -1882.1, -81.9, -1884.0, -85.2, -1879.6, -87.8, -1874.84, -90.56, -1882.34, -103.46, -1887.1, -100.7,
		 -1890.5, -99.1, -1893.7, -104.6, -1871.9, -117.8, -1868.3, -112.6, -1871.7, -110.4, -1870.0, -108.2,
		 -1868.1, -109.4, -1859.3, -95.1, -1860.5, -94.4, -1862.2, -97.2], 19.6)
	# the arcade behind the white columns is open: its floor, and the columns
	var mid := Vector2(-1883.35, -94.25)
	var ax := Vector2(0.50262, 0.86451)               # along the front, towards the house on the right
	var ay := Vector2(0.86451, -0.50262)              # into the building
	var c := mid + ay * 2.75
	_solid(n, Vector3(c.x, 8.17, c.y), Vector3(14.9, 0.3, 5.5), atan2(-ax.y, ax.x))
	for row: Array in [[0.45, [-6.95, -4.0, -1.05, 1.05, 4.0, 6.95], [0.56, 1.16, 1.16, 1.16, 1.16, 0.56]], [3.1, [-4.0, -1.05, 1.05, 4.0], [0.5, 0.5, 0.5, 0.5]]]:
		for i in (row[1] as Array).size():
			var p := mid + ax * float(row[1][i]) + ay * float(row[0])
			_solid(n, Vector3(p.x, 10.2, p.y), Vector3(row[2][i], 4.0, 0.56), atan2(-ax.y, ax.x))
	_solid(n, Vector3(TOWER.x, 14.6, TOWER.y), Vector3(3.9, 18.0, 3.9), TOWER_YAW)      # the clock tower, at the wing's yard wall
	return n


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
		if not (f["t"] as Dictionary).has("highway") or nm != "Eventide Park":
			continue
		var p: Array = (f["p"] as Array).duplicate()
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
		_solid(n, Vector3(c.x, 6.2, c.y), Vector3(0.9, 6.0, 0.9))
	return n


static func _rail_wall() -> Node3D:
	var n := _model("ra_rail_wall.glb", "Rail wall", -1840.0, 0.0, -135.0, [], 0.0)
	var faces := PackedVector3Array()
	for run: Array in WALL:
		for i in range(0, run.size() - 3, 2):
			var a := Vector3(run[i], 3.2, run[i + 1])
			var b := Vector3(run[i + 2], 3.2, run[i + 3])
			var up := Vector3(0, 9.0, 0)
			faces.append_array([a, b, b + up, a, b + up, a + up])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	_body(n, sh, Transform3D.IDENTITY)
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
