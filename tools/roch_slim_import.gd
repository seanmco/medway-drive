@tool
extends EditorScenePostImport
## Import script of the models along the High Street from Rochester Bridge to Chatham (named in their .glb.import files): draws all the
## surfaces the Blender scripts write as the one of scripts/roch_look.gd, and gives each building one plain mesh that throws
## its shadow. Every triangle is kept, and every level of detail the importer made. The .glb files stay as Blender wrote them.
## Street pieces (rs_*, sw_ and sx_ props) and the plain distant models (*far*) get no shadow mesh: LmRochD draws the first as MultiMesh,
## and nothing that is 150 m off throws a shadow you can see.

const Look = preload("res://scripts/roch_look.gd")
const LEVELS := 7                        # levels of detail kept in a joined surface
const PROPS := ["rs_", "sw_gate", "sw_yard_g", "sw_yard_rail", "sw_yard_wall", "sw_bins", "sw_board", "sw_cycle", "sw_ever", "sw_tree", "sw_tub", "sw_handrail", "sw_palisade",
	"sx_pier", "sx_finger"]
const STAY := ["glass", "tint_chair", "glow_advert"]      # of the street pieces: LmRochD has its own materials for these


func _post_import(scene: Node) -> Object:
	var file := get_source_file().get_file()
	var street := false
	for p: String in PROPS:
		street = street or file.begins_with(p)
	street = street and file.get_basename() not in ["sw_yard_gable", "sw_yard_gable_far"]
	var plain := street or file.get_basename().ends_with("far") or file.get_basename() in ["sb_walk", "s2_solid"]
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var src := mi.mesh as ArrayMesh
		var out := {}                    # name -> [material, the parts]
		var dark := []                   # what throws the shadow
		for s in src.get_surface_count():
			var mat := src.surface_get_material(s)
			var key: String = mat.resource_name if mat else ""
			var part := _part(src, s)
			if key in Look.CLEAR:
				var m := StandardMaterial3D.new()
				m.resource_name = "rc_clear"
				part.c = null
				part.uv = null
				_put(out, "rc_clear", m, part)
				continue
			if key not in Look.INSIDE:
				dark.append(part)
			var to: Dictionary = {} if street and key in STAY else Look.surface(key)
			if to.is_empty():
				part.c = null
				if key not in STAY and key not in ["sb_walk", "s2_solid"]:
					push_warning("%s: no surface for %s in roch_look.gd" % [file, key])
				_put(out, key, mat, part)
				continue
			var m2 := StandardMaterial3D.new()
			m2.resource_name = "roch"
			_put(out, "roch", m2, _dress(part, to))
		var mesh := ArrayMesh.new()
		for key: String in out:
			_add(mesh, out[key][1], out[key][0], key == "roch")
		mesh.resource_name = src.resource_name
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if street else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if plain:
			continue
		var flat := []
		for part: Dictionary in dark:
			flat.append(_bare(part))
		var one := ArrayMesh.new()
		var none := StandardMaterial3D.new()
		none.resource_name = "roch_shadow"
		_add(one, flat, none, false)
		var sh := MeshInstance3D.new()
		sh.name = String(mi.name) + "_shadow"
		sh.mesh = one
		sh.transform = mi.transform
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi.add_sibling(sh)
		sh.owner = scene
	return scene


func _put(out: Dictionary, key: String, mat: Material, part: Dictionary) -> void:
	if not out.has(key):
		out[key] = [mat, []]
	(out[key][1] as Array).append(part)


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


## The part with the mesh colours and UVs of Look.surface(). A point used by walls that face different ways is there once for each.
func _dress(part: Dictionary, to: Dictionary) -> Dictionary:
	var v0: PackedVector3Array = part.v
	var n0: PackedVector3Array = part.n
	var has_c: bool = part.c != null and (part.c as PackedColorArray).size() == v0.size()
	var keep: bool = to.uv == "keep" and part.uv != null
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var frames := []                     # [normal, along, up]
	var known := {}                      # rounded normal -> its frame
	var at := {}                         # point and frame -> new point
	var lists := [part.i]
	for e: float in part.lods:
		lists.append(part.lods[e])
	var done := []
	for list: PackedInt32Array in lists:
		var out := PackedInt32Array()
		out.resize(list.size())
		for i in range(0, list.size(), 3):
			var f := 0
			if to.uv == "wall":
				var m := (n0[list[i]] + n0[list[i + 1]] + n0[list[i + 2]]).normalized()
				var r := Vector3i((m * 200.0).round())
				f = known.get(r, -1)
				if f < 0:
					for k in frames.size():
						if (frames[k][0] as Vector3).dot(m) > 0.9999:
							f = k
							break
					if f < 0:
						var along := Vector3.RIGHT if absf(m.y) > 0.95 else Vector3(m.z, 0.0, -m.x).normalized()
						f = frames.size()
						frames.append([m, along, m.cross(along)])
					known[r] = f
			for j in 3:
				var p: int = list[i + j]
				var id := p * 65536 + f
				var q: int = at.get(id, -1)
				if q < 0:
					q = v.size()
					at[id] = q
					v.append(v0[p])
					n.append(n0[p])
					var own: Color = part.c[p] if has_c else Color.WHITE
					var row: Dictionary = to.blue if to.has("blue") and own.b > 0.7 else to
					if row.own:
						var l := own if row.lin else own.srgb_to_linear()
						l = Color(clampf(l.r * row.gain.r, 0.0, 1.0), clampf(l.g * row.gain.g, 0.0, 1.0), clampf(l.b * row.gain.b, 0.0, 1.0))
						c.append(Color(l.linear_to_srgb(), row.col.a))
					else:
						c.append(row.col)
					var t := Vector2.ZERO
					match row.uv:
						"keep":
							if keep: t = part.uv[p]
						"wall":
							t = Vector2(v0[p].dot(frames[f][1]), -v0[p].dot(frames[f][2])) * row.per
						"street":
							var d := (Vector2(own.r, own.g) * 2.0 - Vector2.ONE).normalized()
							var g := Vector2(v0[p].x, v0[p].z)
							t = Vector2(g.dot(d), g.dot(Vector2(-d.y, d.x)))
							if row.turn: t = Vector2(t.x + t.y, t.y - t.x) * 0.7071
							t *= row.per
					uv.append(t)
				out[i + j] = q
		done.append(out)
	var lods := {}
	var k := 1
	for e: float in part.lods:
		lods[e] = done[k]
		k += 1
	return {"v": v, "n": n, "c": c, "uv": uv, "i": done[0], "lods": lods}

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
func _add(mesh: ArrayMesh, parts: Array, mat: Material, tight: bool) -> void:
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