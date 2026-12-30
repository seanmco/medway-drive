@tool
extends EditorScenePostImport
## Runs when Godot imports the chatham-front models (set as import_script in their .import files).
## The .glb files have one surface per material, which the game would draw one by one. Here all opaque surfaces become ONE surface
## with the material name "lm_sv_chatham_front_all": the kind of surface goes into the alpha of the vertex colour (KIND * 6 of 255)
## and scripts/lm_sv_chatham_front.gd gives it one shader that treats each kind as its own material did. Triangles, colours, normals
## and the simplified versions for far away stay the same, so the picture stays the same. The see-through "clear" stays apart.

## First the keys of MATS in scripts/lm_sv_chatham_front.gd, in the same order, then the others in the order of its ALL shader.
const KINDS := ["buff", "brown", "conway", "shed", "ware", "warebuff", "tower", "conc", "sill", "pink", "cream", "creamr", "white",
	"creambr", "dkred", "orange", "stone", "stonew", "yellow", "red", "arch", "pebble", "frame", "low", "tile", "slate", "felt",
	"palefelt", "greybr", "brownroof", "soffit", "paint", "shop", "gold", "rib", "lamp", "beacon", "glassblue", "glass"]


func _post_import(scene: Node) -> Object:
	var list: Array = scene.find_children("*", "MeshInstance3D", true, false)
	if scene is MeshInstance3D:
		list.append(scene)
	for mi: MeshInstance3D in list:
		mi.mesh = merged(mi.mesh as ArrayMesh)
	return scene


static func merged(m: ArrayMesh) -> ArrayMesh:
	# The packed data is copied as it is, not unpacked and packed again: the photo patterns are laid on by the normals, far from
	# the origin of the map, and the least change of a normal would shift the bricks. Only the corners are laid out anew in the
	# common box (steps of about a millimetre).
	var pre := ""
	var parts: Array = []          # [first vertex, indices, [[edge length, indices], ...], surface, kind]
	var rest: Array = []
	var n := 0
	var box := AABB()
	var surfaces: Array = m.get("_surfaces")
	for d: Dictionary in surfaces:
		var nm: String = (d.material as Material).resource_name
		var cut := nm.rfind("_") + 1
		var kind := KINDS.find(nm.substr(cut))
		if kind < 0:
			rest.append(d)
			continue
		var count: int = d.vertex_count
		if int(d.format) != int(surfaces[0].format) or (d.vertex_data as PackedByteArray).size() != count * 12 or (d.attribute_data as PackedByteArray).size() != count * 4:
			push_error("lm_sv_chatham_front_merge: unexpected vertex format, model left as it is")
			return m
		pre = nm.substr(0, cut)
		box = d.aabb if parts.is_empty() else box.merge(d.aabb)
		var lods := []
		var l: Array = d.get("lods", [])
		for i in range(0, l.size(), 2):
			lods.append([float(l[i]), _indices(l[i + 1], count)])
		parts.append([n, _indices(d.index_data, count), lods, d, kind])
		n += count
	if parts.is_empty():
		return m
	var vert := PackedByteArray()      # corner (3 x 16 bit in the box) and the turn of the tangent frame
	var axes := PackedByteArray()      # the frame's axis: follows all the corners
	var cols := PackedByteArray()
	var few := PackedByteArray()       # corners shared, for the shadow and depth passes
	var at := {}
	var to := PackedInt32Array()
	to.resize(n)
	for p: Array in parts:
		var d: Dictionary = p[3]
		var count: int = d.vertex_count
		var b: AABB = d.aabb
		var v: PackedByteArray = (d.vertex_data as PackedByteArray).slice(0, count * 8)
		var c: PackedByteArray = (d.attribute_data as PackedByteArray).duplicate()
		for i in count:
			for k in 3:
				var w := b.position[k] + b.size[k] * v.decode_u16(i * 8 + k * 2) / 65535.0
				v.encode_u16(i * 8 + k * 2, clampi(roundi((w - box.position[k]) / maxf(box.size[k], 0.000001) * 65535.0), 0, 65535))
			c[i * 4 + 3] = int(p[4]) * 6
			var key := v.decode_u32(i * 8) | (v.decode_u16(i * 8 + 4) << 32)
			if not at.has(key):
				at[key] = few.size() / 8
				few.append_array(v.slice(i * 8, i * 8 + 6))
				few.append_array(PackedByteArray([0, 0]))
			to[int(p[0]) + i] = at[key]
		vert.append_array(v)
		axes.append_array((d.vertex_data as PackedByteArray).slice(count * 8))
		cols.append_array(c)
	vert.append_array(axes)
	# the simplified versions: at every step each part shows what it would have shown on its own. Every step stays, also those that
	# save hardly a triangle: they share corners and so change the shading a little
	var steps := {}
	for p: Array in parts:
		for l: Array in p[2]:
			steps[l[0]] = true
	var edges := steps.keys()
	edges.sort()
	var full := _pick(parts, 0.0)
	var few_n := few.size() / 8
	var lod := []
	var lod2 := []
	for e: float in edges:
		var ix := _pick(parts, e)
		if ix.size() > 0:
			lod.append_array([e, _packed(ix, n)])
			lod2.append_array([e, _packed(_through(ix, to), few_n)])
	var mat := StandardMaterial3D.new()
	mat.resource_name = pre + "all"
	var one: Dictionary = (parts[0][3] as Dictionary).duplicate()
	one.merge({"vertex_data": vert, "vertex_count": n, "attribute_data": cols, "aabb": box, "index_data": _packed(full, n), "index_count": full.size(), "material": mat, "name": pre + "all"}, true)
	one.erase("lods")
	if not lod.is_empty():
		one["lods"] = lod
	var out := ArrayMesh.new()
	out.set("_surfaces", [one] + rest)
	var old := m.shadow_mesh
	if old != null:
		var os: Array = old.get("_surfaces")
		var two: Dictionary = (os[0] as Dictionary).duplicate()
		two.merge({"vertex_data": few, "vertex_count": few_n, "aabb": box, "index_data": _packed(_through(full, to), few_n), "index_count": full.size(), "name": pre + "all"}, true)
		two.erase("lods")
		if not lod2.is_empty():
			two["lods"] = lod2
		var keep := [two]
		for d: Dictionary in rest:
			keep.append(os[surfaces.find(d)])
		var sh := ArrayMesh.new()
		sh.set("_surfaces", keep)
		out.shadow_mesh = sh
	out.resource_name = m.resource_name
	print("LM_MERGE %s %d surfaces to %d, %d vertices, %d triangles, %d steps" % [pre, surfaces.size(), out.get_surface_count(), n, full.size() / 3, lod.size() / 2])
	return out


static func _pick(parts: Array, edge: float) -> PackedInt32Array:
	var r := PackedInt32Array()
	for p: Array in parts:
		var use: PackedInt32Array = p[1]
		for l: Array in p[2]:
			if l[0] > edge:
				break
			use = l[1]
		for i in use:
			r.append(i + int(p[0]))
	return r


static func _indices(b: PackedByteArray, vertices: int) -> PackedInt32Array:
	if vertices > 65536:
		return b.to_int32_array()
	var r := PackedInt32Array()
	r.resize(b.size() / 2)
	for i in r.size():
		r[i] = b.decode_u16(i * 2)
	return r


static func _packed(ix: PackedInt32Array, vertices: int) -> PackedByteArray:
	if vertices > 65536:
		return ix.to_byte_array()
	var b := PackedByteArray()
	b.resize(ix.size() * 2)
	for i in ix.size():
		b.encode_u16(i * 2, ix[i])
	return b


static func _through(ix: PackedInt32Array, to: PackedInt32Array) -> PackedInt32Array:
	var r := PackedInt32Array()
	r.resize(ix.size())
	for i in ix.size():
		r[i] = to[ix[i]]
	return r
