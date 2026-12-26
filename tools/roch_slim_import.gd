@tool
extends EditorScenePostImport
## Import script of the Rochester High Street models (named in their .glb.import files): brings the many small surfaces the
## Blender scripts write together into the few of scripts/roch_look.gd, and gives each building one plain mesh that
## throws its shadow, instead of one shadow per surface. What is seen is the same: every triangle is kept, and every level of
## detail the importer made. The .glb files stay as Blender wrote them.
## Street pieces (rs_*) get no shadow mesh: LmRochD draws them as MultiMesh.

const Look = preload("res://scripts/roch_look.gd")
const LEVELS := 7                        # levels of detail kept in a joined surface


func _post_import(scene: Node) -> Object:
	var street := get_source_file().get_file().begins_with("rs_")
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var src := mi.mesh as ArrayMesh
		var out := {}                    # name -> [arrays of each part]
		var dark := []                   # what throws the shadow
		for s in src.get_surface_count():
			var mat := src.surface_get_material(s)
			var key: String = mat.resource_name if mat else ""
			var part := _part(src, s)
			if key not in Look.CLEAR and not (street and key == "glass"):
				dark.append(part)
			var to: Array = [] if street and key == "glass" else Look.place(key)
			if to.is_empty():
				if not String(mi.name).begins_with("rb_"):
					part.c = null
				out[key] = [part, mat]   # stays one surface of its own
				continue
			var c: PackedColorArray
			c.resize((part.v as PackedVector3Array).size())
			c.fill(to[1])
			if to[2] and part.c != null:
				for i in c.size():
					var own: Color = part.c[i]
					c[i] = Color(own.linear_to_srgb() if to[3] else own, to[1].a)
			part.c = c
			part.uv = null
			if not out.has(to[0]):
				var m := StandardMaterial3D.new()
				m.resource_name = to[0]
				m.vertex_color_use_as_albedo = true
				m.vertex_color_is_srgb = true
				out[to[0]] = [null, m]
			(out[to[0]] as Array).append(part)
		if not String(mi.name).begins_with("rb_"):       # those are few already
			var mesh := ArrayMesh.new()
			for key: String in out:
				_add(mesh, (out[key] as Array).slice(2) if out[key][0] == null else [out[key][0]], out[key][1])
			mesh.resource_name = src.resource_name
			mi.mesh = mesh
		if street:
			continue
		var flat := []
		for part: Dictionary in dark:
			flat.append(_bare(part))
		var one := ArrayMesh.new()
		var none := StandardMaterial3D.new()
		none.resource_name = "roch_shadow"
		_add(one, flat, none)
		var sh := MeshInstance3D.new()
		sh.name = String(mi.name) + "_shadow"
		sh.mesh = one
		sh.transform = mi.transform
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_sibling(sh)
		sh.owner = scene
	return scene


## One surface: its points, normals, colours, UVs and triangles, and its levels of detail {edge length: triangles}.
func _part(mesh: ArrayMesh, s: int) -> Dictionary:
	var a := mesh.surface_get_arrays(s)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array
	if a[Mesh.ARRAY_INDEX] == null:
		idx = PackedInt32Array(range(v.size()))
	else:
		idx = a[Mesh.ARRAY_INDEX]
	var lods := {}
	for l: Dictionary in RenderingServer.mesh_get_surface(mesh.get_rid(), s).get("lods", []):
		var b: PackedByteArray = l.index_data
		var li: PackedInt32Array
		if v.size() <= 65536:
			li.resize(b.size() / 2)
			for i in li.size():
				li[i] = b.decode_u16(i * 2)
		else:
			li = b.to_int32_array()
		lods[float(l.edge_length)] = li
	return {"v": v, "n": a[Mesh.ARRAY_NORMAL], "c": a[Mesh.ARRAY_COLOR], "uv": a[Mesh.ARRAY_TEX_UV], "i": idx, "lods": lods}


## The part with nothing but its points, each once.
func _bare(part: Dictionary) -> Dictionary:
	var v := PackedVector3Array()
	var at := {}
	var to := PackedInt32Array()
	for p: Vector3 in part.v:
		if not at.has(p):
			at[p] = v.size()
			v.append(p)
		to.append(at[p])
	var lods := {}
	for e: float in part.lods:
		lods[e] = _again(part.lods[e], to)
	return {"v": v, "n": null, "c": null, "uv": null, "i": _again(part.i, to), "lods": lods}


func _again(idx: PackedInt32Array, to: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in range(0, idx.size(), 3):
		var a := to[idx[i]]
		var b := to[idx[i + 1]]
		var c := to[idx[i + 2]]
		if a != b and b != c and c != a:
			out.append_array([a, b, c])
	return out


## The parts as one surface. A joined level of detail takes from each part the coarsest of its own that is no coarser.
func _add(mesh: ArrayMesh, parts: Array, mat: Material) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var from := PackedInt32Array()
	var edges := {}
	for p: Dictionary in parts:
		from.append(v.size())
		for i: int in p.i:
			idx.append(i + v.size())
		v.append_array(p.v)
		if p.n != null: n.append_array(p.n)
		if p.c != null: c.append_array(p.c)
		if p.uv != null: uv.append_array(p.uv)
		for e: float in p.lods:
			edges[e] = true
	var at := edges.keys()
	at.sort()
	if at.size() > LEVELS:
		var few := []
		for k in LEVELS:
			few.append(at[roundi(float(k) * (at.size() - 1) / (LEVELS - 1))])
		at = few
	var lods := {}
	var last := idx.size()
	for e: float in at:
		var li := PackedInt32Array()
		for k in parts.size():
			var best: PackedInt32Array = parts[k].i
			var be := -1.0
			for pe: float in parts[k].lods:
				if pe <= e and pe > be:
					be = pe
					best = parts[k].lods[pe]
			for i in best:
				li.append(i + from[k])
		if li.size() > 0 and li.size() < last:
			last = li.size()
			lods[e] = li
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	if n.size() == v.size(): arr[Mesh.ARRAY_NORMAL] = n
	if c.size() == v.size(): arr[Mesh.ARRAY_COLOR] = c
	if uv.size() == v.size(): arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)