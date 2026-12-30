@tool
extends EditorScenePostImport
## Runs when Godot imports the Isle of Grain coast models (set as import_script in their .import files). The .glb files
## have one surface per material, which the game would draw one by one, once more for every shadow split. Here all opaque
## surfaces become ONE surface: the kind of surface goes into the alpha of the vertex colour (KIND * 20 of 255) and the
## package's script gives it one shader that treats each kind as its own material did. Triangles, colours, normals and the
## simplified versions for far away stay the same, so the picture stays the same.
## Materials named "#rrggbb" are plain paint: the colour goes into the vertex colour.

const PRE := "lm_sv_grain_coast_"
const KINDS := ["brick", "conc", "conc_dk", "stone", "clad", "sheet", "grass", "rock", "flat", "glass", "glass_lit", "lamp"]
const FLAT := 8


func _post_import(scene: Node) -> Object:
	var list: Array = scene.find_children("*", "MeshInstance3D", true, false)
	if scene is MeshInstance3D:
		list.append(scene)
	for mi: MeshInstance3D in list:
		mi.mesh = merged(mi.mesh as ArrayMesh)
	return scene


static func merged(m: ArrayMesh) -> ArrayMesh:
	# Nothing may move, not even by the rounding of the packed format: window bars and panes can lie in one plane, and the photo
	# patterns are laid on by the normals, far from the origin of the map, where the least change shifts the bricks. So the
	# corners are kept as full numbers, exactly where the packed ones were, and the exact normal goes along as CUSTOM0.
	var parts: Array = []          # [first vertex, indices, [[edge length, indices], ...]]
	var rest: Array = []
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var cols := PackedByteArray()
	var surfaces: Array = m.get("_surfaces")
	for s in surfaces.size():
		var d: Dictionary = surfaces[s]
		var nm: String = (d.material as Material).resource_name
		var kind := FLAT if nm.begins_with("#") else KINDS.find(nm.trim_prefix(PRE))
		if kind < 0:
			rest.append(s)
			continue
		var count: int = d.vertex_count
		var tint := Color(nm) if kind == FLAT else Color.WHITE
		var c := PackedByteArray()
		c.resize(count * 4)
		for i in count:
			c[i * 4] = tint.r8
			c[i * 4 + 1] = tint.g8
			c[i * 4 + 2] = tint.b8
		if not (d.get("attribute_data", PackedByteArray()) as PackedByteArray).is_empty():
			push_error("lm_sv_grain_coast_merge: unexpected vertex format, model left as it is")
			return m
		var a := m.surface_get_arrays(s)
		var lods := []
		var l: Array = d.get("lods", [])
		for i in range(0, l.size(), 2):
			lods.append([float(l[i]), _indices(l[i + 1], count)])
		parts.append([pos.size(), a[Mesh.ARRAY_INDEX], lods])
		pos.append_array(a[Mesh.ARRAY_VERTEX])
		nrm.append_array(a[Mesh.ARRAY_NORMAL])
		for i in count:
			c[i * 4 + 3] = kind * 20
		cols.append_array(c)
	if parts.is_empty():
		return m
	var n := pos.size()
	# corners shared, for the shadow and depth passes
	var few := PackedVector3Array()
	var at := {}
	var to := PackedInt32Array()
	to.resize(n)
	for i in n:
		if not at.has(pos[i]):
			at[pos[i]] = few.size()
			few.append(pos[i])
		to[i] = at[pos[i]]
	# the simplified versions: at every step each part shows what it would have shown on its own. Every step stays, also those that
	# save hardly a triangle: they share corners and so change the shading a little
	var steps := {}
	for p: Array in parts:
		for l: Array in p[2]:
			steps[l[0]] = true
	var edges := steps.keys()
	edges.sort()
	var full := _pick(parts, 0.0)
	var lod := {}
	var lod2 := {}
	for e: float in edges:
		var ix := _pick(parts, e)
		if ix.size() > 0:
			lod[e] = ix
			lod2[e] = _through(ix, to)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	var exact := PackedFloat32Array()
	for v in nrm:
		exact.append_array(PackedFloat32Array([v.x, v.y, v.z]))
	var blank := PackedColorArray()
	blank.resize(n)
	arr[Mesh.ARRAY_COLOR] = blank
	arr[Mesh.ARRAY_CUSTOM0] = exact
	arr[Mesh.ARRAY_INDEX] = full
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lod, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	# the colours byte for byte, as rounding them again could change a shade
	var made: Array = out.get("_surfaces")
	var bytes: PackedByteArray = made[0].attribute_data
	var step := bytes.size() / n
	for i in n:
		bytes.encode_u32(i * step, cols.decode_u32(i * 4))
	made[0].attribute_data = bytes
	var mat := StandardMaterial3D.new()
	mat.resource_name = PRE + "all"
	made[0].material = mat
	made[0].name = PRE + "all"
	for s: int in rest:
		made.append(surfaces[s])
	out = ArrayMesh.new()
	out.set("_surfaces", made)
	var arr2 := []
	arr2.resize(Mesh.ARRAY_MAX)
	arr2[Mesh.ARRAY_VERTEX] = few
	arr2[Mesh.ARRAY_INDEX] = _through(full, to)
	var sh := ArrayMesh.new()
	sh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2, [], lod2)
	if not rest.is_empty() and m.shadow_mesh != null:
		var two: Array = sh.get("_surfaces")
		for s: int in rest:
			two.append(m.shadow_mesh.get("_surfaces")[s])
		sh = ArrayMesh.new()
		sh.set("_surfaces", two)
	out.shadow_mesh = sh
	out.resource_name = m.resource_name
	print("LM_MERGE %s %d surfaces to %d, %d vertices, %d triangles, %d steps" % [PRE, surfaces.size(), out.get_surface_count(), n, full.size() / 3, lod.size()])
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


static func _through(ix: PackedInt32Array, to: PackedInt32Array) -> PackedInt32Array:
	var r := PackedInt32Array()
	r.resize(ix.size())
	for i in ix.size():
		r[i] = to[ix[i]]
	return r
