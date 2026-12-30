class_name LmSvGrainHomes
## The side streets and estates of Grain: every mapped building along all the village's streets except High Street and
## Chapel Road (those are the grain-village package). shared models (tools/blender/lm_sv_grain_homes.py),
## stretched to the mapped footprints, with their front paths, drives, garden walls and
## hedges. St James Road, West Lane, Grain Road and Highgrove, Doggetts Row, parts of Pannell Road and Green Lane, Seaview and the
## coastguard terrace follow the dated survey; the estates behind are chosen from the mapped plan and measured heights.
##
## Joining: SKIP goes into LandmarkSets.skipped's list and `factories(key)` into LandmarkSets.factories.
## Drawing: one 80 m block of the village has one mesh of a single surface for everything seen near by, one for its shadow and one
## plain one for far off; beyond that, blocks are joined by twos and fours. So each costs one draw call.
## The tables below are written by a script (place.py, gen.py in the work folder); change the tables, not single numbers.

const P := "lm_sv_grain_homes_"
const SHADE_M := 150.0       # their shadows are thrown out to here
const NEAR_M := 135.0        # beyond this the plain far versions stand in
const FAR_M := 1300.0
const FRONT_M := 135.0       # garden walls, hedges and paving
const THIN := 0.055         # trim faces narrower than this (the sides of bars and frames) go as soon as they are less than half a pixel wide
const THIN_SHADE := 0.085   # the same for what throws the shadows
const SPLIT := 6000          # corners of a shadow mesh above which it is laid in quarters
const FEW := 4               # houses of a model used more often than this in a block have their bricks counted from their own middle
const KINDS := {"wall": 0, "roof": 1, "trim": 2, "brick": 3, "paving": 4}      # the surfaces in the shader ALL
const CELL := 80.0           # metres per drawing block

## Wall colours (the first three are render, the rest brick) and roof colours, by number in the tables.
const WALLS: PackedStringArray = ["#e6e4dc", "#d8cfba", "#e6dcbc", "#a8926f", "#b59d7e", "#8a604e", "#9c5a47", "#7e4636", "#6b4a3c"]
const ROOFS: PackedStringArray = ["#6a5146", "#66625e", "#86503c", "#7a4a36", "#565a61", "#85583f", "#54443c", "#786352"]
const RENDERED := 3
const STACK := "#7d4a39"     # brick chimneys in the far meshes
const PAVING: PackedStringArray = ["#a7a49b", "#5b5a59", "#8d6a5c"]      # concrete path, tarmac drive, block-paved drive

static var _mesh := {}       # model name -> its box
static var _mat := {}
static var _arr := {}        # model name -> its surfaces as plain arrays, for merging


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	return [_tile.bind(key)] if HOMES.has(key) else []


static func _tile(key: String) -> Node3D:
	_materials()
	var root := Node3D.new()
	root.name = "SvGrainHomes_" + key
	var groups := {}         # [model, cell] -> [[Transform3D, custom], ...]
	for h: Array in HOMES[key]:
		# model, x, z, ground, turn, stretch along the front, up, in depth, wall, roof
		var at := Vector3(h[1], h[3], h[2])
		if String(MODELS[h[0]]).begins_with("garage"):
			at.y = maxf(at.y, Terrain.ground(at.x, at.z) + 0.03)      # they stand by themselves, some on ground cut or filled for a drive
		var seed := fposmod(sin(at.x * 12.9898 + at.z * 78.233) * 43758.5453, 1.0)
		var xf := Transform3D(Basis(Vector3.UP, h[4]).scaled_local(Vector3(h[5], h[6], h[7])), at)
		_put(groups, MODELS[h[0]], xf, Color(float(h[8]), float(h[9]), seed, 1.0))
	for f: Array in FRONTS.get(key, []):
		# model, from x, z to x, z, brick
		var a := Vector2(f[1], f[2])
		var b := Vector2(f[3], f[4])
		var d := b - a
		var ya := Terrain.ground(a.x, a.y)
		var yb := Terrain.ground(b.x, b.y)
		var along := Vector3(d.x, yb - ya, d.y) / 2.4
		var out := Vector3(-d.y, 0.0, d.x).normalized()
		var xf := Transform3D(Basis(along, Vector3.UP, out), Vector3((a.x + b.x) * 0.5, (ya + yb) * 0.5, (a.y + b.y) * 0.5))
		_put(groups, MODELS[f[0]], xf, Color(float(f[5]), 0.0, 0.5, 1.0))
	var cells := {}          # cell -> [[[model, list], ...] of houses, the same of fences, paths]
	for g: Array in groups:
		if not cells.has(g[1]):
			cells[g[1]] = [[], [], []]
		(cells[g[1]][1] if String(g[0]) in FENCES else cells[g[1]][0]).append([g[0], groups[g]])
	for p: Array in PATHS.get(key, []):
		var c := Vector2i(floori(float(p[0]) / CELL), floori(float(p[1]) / CELL))
		if not cells.has(c):
			cells[c] = [[], [], []]
		cells[c][2].append(p)
	var far := {}            # cell -> [middle, lot, middles of the boxes in it, node]
	for cell: Vector2i in cells:
		_cell(root, cell, cells[cell], far)
	_join(root, far)
	_walls(root, key)
	return root


static func _put(groups: Dictionary, model: String, xf: Transform3D, custom: Color) -> void:
	var g := [model, Vector2i(floori(xf.origin.x / CELL), floori(xf.origin.z / CELL))]
	if not groups.has(g):
		groups[g] = []
	(groups[g] as Array).append([xf, custom])


## One drawing block. Near and far meshes share the middle of their boxes, as a visibility range is measured to it.
static func _cell(root: Node3D, cell: Vector2i, what: Array, fars: Dictionary) -> void:
	var houses: Array = what[0]
	var fences: Array = what[1]
	var mid := Vector3((cell.x + 0.5) * CELL, 0.0, (cell.y + 0.5) * CELL)
	mid.y = Terrain.height(mid.x, mid.z)
	if not houses.is_empty() or not fences.is_empty():
		mid.y = ((houses if not houses.is_empty() else fences)[0][1][0][0] as Transform3D).origin.y
	var tag := "_%d_%d" % [cell.x, cell.y]
	var low := _lot()
	for h: Array in fences:
		for e: Array in h[1]:
			var xf: Transform3D = e[0]
			xf.origin -= mid
			_merge(low, P + String(h[0]), xf, e[1], false, false, true)
	_paving(low, what[2], mid)
	if houses.is_empty():
		if not low[4].is_empty():
			_show(root, "Fronts" + tag, low, mid, _mat["all"], 0.0, FRONT_M)
		return
	var box := AABB()
	var start := true
	var near := _lot()
	var far := _lot()
	var shade := []
	for i in 4:
		shade.append([PackedVector3Array(), PackedVector3Array()])
	for h: Array in houses:
		var one := _model(P + String(h[0]))
		for e: Array in h[1]:
			var xf: Transform3D = e[0]
			xf.origin -= mid
			box = xf * one if start else box.merge(xf * one)
			start = false
			_merge(far, P + String(h[0]) + "_far", xf, e[1], true, false)
			_merge(near, P + String(h[0]), xf, e[1], false, (h[1] as Array).size() >= FEW)
			var cast := _caster(P + String(h[0]))
			for i in 2:
				shade[_quarter(xf.origin)][i].append_array(xf * (cast[i] as PackedVector3Array))
	var c := box.get_center()
	_shades(root, "Shade" + tag, shade, mid, c, SHADE_M)
	_add(near, low, Vector3.ZERO)
	_show(root, "Near" + tag, near, mid, _mat["all"], 0.0, NEAR_M, c)
	if not low[4].is_empty() and FRONT_M > NEAR_M:
		_show(root, "Fronts" + tag, low, mid, _mat["all"], NEAR_M, FRONT_M, c)
	var f := _show(root, "Far" + tag, far, mid, _mat["far_m"], NEAR_M, FAR_M, c)
	fars[cell] = [mid, far, [mid + c], f]


## Far blocks joined by twos and fours (the same triangles): a joined mesh takes over from its blocks as soon as none of them can be
## near enough for the detailed models.
static func _join(root: Node3D, lots: Dictionary) -> void:
	var made := []
	for step in 2:
		var up := {}
		for c: Vector2i in lots:
			var g := Vector2i(floori(c.x / 2.0), floori(c.y / 2.0))
			if not up.has(g):
				up[g] = []
			up[g].append(lots[c])
		lots = {}
		for g: Vector2i in up:
			if up[g].size() == 1:
				lots[g] = up[g][0]
				continue
			var mid: Vector3 = up[g][0][0]
			var lot := _lot()
			var all := []
			for l: Array in up[g]:
				_add(lot, l[1], (l[0] as Vector3) - mid)
				all.append_array(l[2])
			var f := _show(root, "FarJoined%d_%d_%d" % [step, g.x, g.y], lot, mid, _mat["far_m"], 0.0, 0.0)
			var centre := mid + f.mesh.get_aabb().get_center()
			var reach := 0.0
			for m: Vector3 in all:
				reach = maxf(reach, centre.distance_to(m))
			f.visibility_range_begin = NEAR_M + reach + 1.0
			f.visibility_range_end = FAR_M + reach
			for l: Array in up[g]:
				(l[3] as Node3D).visibility_parent = NodePath("../" + String(f.name))
			made.append(f)
			lots[g] = [mid, lot, all, f]
	for f: Node in made:      # a parent must come before its children, as it is looked up when they enter the scene
		root.move_child(f, 0)


## A lot: places, normals, colours, numbers, corners, and for the near meshes the place of the house. The numbers: kind of surface * 256 +
## wall * 16 + roof, and the seed of the house.
static func _lot() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedInt32Array(), PackedVector3Array(), PackedInt32Array()]


static func _add(lot: Array, more: Array, by: Vector3) -> void:
	var first: int = lot[0].size()
	lot[0].append_array(Transform3D(Basis.IDENTITY, by) * (more[0] as PackedVector3Array))
	for k in [1, 2, 3, 5]:
		lot[k].append_array(more[k])
	_corners(lot, more[4], first)
	_corners(lot, more[6], first, 6)


static func _corners(lot: Array, src: PackedInt32Array, first: int, to := 4) -> void:
	var idx := src.duplicate()
	for i in idx.size():
		idx[i] += first
	lot[to].append_array(idx)


## A lot as one mesh with one surface. `c` is the middle its distance is measured to, if not its own.
static func _show(root: Node3D, title: String, lot: Array, mid: Vector3, mat: Material, begin: float, end: float, c := Vector3.INF) -> MeshInstance3D:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = lot[0]
	a[Mesh.ARRAY_NORMAL] = lot[1]
	a[Mesh.ARRAY_COLOR] = lot[2]
	a[Mesh.ARRAY_TEX_UV] = lot[3]
	a[Mesh.ARRAY_INDEX] = lot[4]
	if not lot[6].is_empty():                              # all corners; without the thin faces where these are too small to see
		a[Mesh.ARRAY_INDEX] = lot[4] + lot[6]
	var flags := 0
	if not lot[5].is_empty():
		a[Mesh.ARRAY_CUSTOM0] = (lot[5] as PackedVector3Array).to_byte_array().to_float32_array()
		flags = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {} if lot[6].is_empty() else {THIN * 2.0: lot[4]}, flags)
	mesh.surface_set_material(0, mat)
	Landmarks.pace(Landmarks.PACE_SURFACE_US + Landmarks.PACE_VERTEX_US * lot[0].size())
	var n := MeshInstance3D.new()
	n.name = title
	n.mesh = mesh
	n.position = mid
	if c != Vector3.INF:
		var box := mesh.get_aabb()
		var half := (box.position - c).abs().max((box.end - c).abs())
		n.custom_aabb = AABB(c - half, half * 2.0)
	n.visibility_range_begin = begin
	n.visibility_range_end = end
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n)
	return n


## A model's surfaces ready for merging: [kind, places, normals, colours, side, corners]. `side` carries the part of
## the seed that differs between the two halves of a pair. In far models the colour's
## alpha also says wall (0, red 0) or roof (0, red 1).
static func _parts(file: String) -> Array:
	if _arr.has(file):
		return _arr[file]
	var out := []
	var far := file.ends_with("_far")
	var box := AABB()
	var ps: PackedScene = load("res://assets/models/%s.glb" % file)
	if ps != null:
		var inst := ps.instantiate()
		for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			var mesh := mi.mesh
			box = mesh.get_aabb()
			for s in mesh.get_surface_count():
				var a := mesh.surface_get_arrays(s)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var m := mesh.surface_get_material(s)
				var src: String = m.resource_name if m != null else ""
				var c := PackedColorArray()
				if a[Mesh.ARRAY_COLOR] != null:
					c = a[Mesh.ARRAY_COLOR]
				if c.size() != v.size():
					c.resize(v.size())
					c.fill(Color.WHITE)
				if far and not src.ends_with("_trim"):
					c.fill(Color(0, 0, 0, 0) if src.ends_with("_wall") else Color(1, 0, 0, 0) if src.ends_with("_roof") else Color(STACK))
				var idx := [a[Mesh.ARRAY_INDEX], PackedInt32Array()]
				if src.ends_with("_trim") and not far:
					idx = _split(v, idx[0])
				var side := PackedVector2Array()
				side.resize(v.size())
				for i in v.size():
					side[i] = Vector2(0.0, 0.37 if v[i].x < 0.0 else 0.0)
				out.append([KINDS.get(src.trim_prefix(P), KINDS.brick), v, a[Mesh.ARRAY_NORMAL], c, side, idx[0], idx[1]])
			break
		inst.free()
	_arr[file] = out
	_mesh[file] = box
	return out


## `own`: the photo's courses count from the middle of the house, not of the block.
static func _merge(lot: Array, file: String, xf: Transform3D, custom: Color, far: bool, own: bool, whole := false) -> void:
	var turn := Transform3D(xf.basis if own else xf.basis.inverse().transposed(), Vector3.ZERO)
	var seed := custom.b
	if own:                      # as a MultiMesh keeps it
		var b := PackedByteArray([0, 0])
		b.encode_half(0, seed)
		seed = b.decode_half(0)
	for p: Array in _parts(file):
		# wall and roof numbers in one value, the seed in the other
		var uv := Transform2D(Vector2.ZERO, Vector2(0, 1), Vector2((0.0 if far else p[0] * 256.0) + custom.r * 16.0 + custom.g, seed))
		var first: int = lot[0].size()
		lot[0].append_array(xf * (p[1] as PackedVector3Array))
		lot[1].append_array(turn * (p[2] as PackedVector3Array))
		lot[2].append_array(p[3])
		if own and p[0] < 2:     # as instances, both halves of a pair had walls and roofs of one tone
			var one := PackedVector2Array()
			one.resize(p[1].size())
			one.fill(uv.origin)
			lot[3].append_array(one)
		else:
			lot[3].append_array(uv * (p[4] as PackedVector2Array))
		if not far:
			var o := PackedVector3Array()
			o.resize(p[1].size())
			o.fill(xf.origin if own else Vector3.ZERO)
			lot[5].append_array(o)
		_corners(lot, p[5], first)
		_corners(lot, p[6], first, 4 if whole else 6)


static func _model(file: String) -> AABB:
	_parts(file)
	return _mesh[file]


## What throws the shadow of a model, as bare triangles: [all that counts, the thin faces of the trim]. For a window (sunk in the wall,
## 5 cm of relief, on dark glass) there is one plain rectangle.
static func _caster(nm: String) -> Array:
	var k := "caster " + nm
	if _mesh.has(k):
		return _mesh[k]
	var out := PackedVector3Array()
	var thin := PackedVector3Array()
	for p: Array in _parts(nm):
		var v: PackedVector3Array = p[1]
		var n: PackedVector3Array = p[2]
		var c: PackedColorArray = p[3]
		var idx: PackedInt32Array = p[5] + p[6]
		var turned := []                                  # for each way the windows look: [normal, corners seen along it, basis]
		var panes := {}                                   # [way, plane in cm, number of the window] -> [box, area]
		if p[0] == KINDS.trim:
			for i in range(0, idx.size(), 3):
				var a := idx[i]
				if c[a].a >= 0.38 or absf(n[a].y) > 0.9:
					continue
				var way := -1
				for j in turned.size():
					if n[a].dot(turned[j][0]) > 0.9999:
						way = j
				if way < 0:
					way = turned.size()
					var side := Vector3.UP.cross(n[a]).normalized()
					var bas := Basis(side, n[a].cross(side), n[a]).orthonormalized()
					turned.append([n[a], Transform3D(bas.transposed(), Vector3.ZERO) * v, bas])
				var w: PackedVector3Array = turned[way][1]
				var key := [way, roundi(w[a].z * 100.0), roundi(c[a].r * 255.0)]
				var b := AABB(w[a], Vector3.ZERO).expand(w[idx[i + 1]]).expand(w[idx[i + 2]])
				var area := (w[idx[i + 1]] - w[a]).cross(w[idx[i + 2]] - w[a]).length() * 0.5
				if panes.has(key):
					b = b.merge(panes[key][0])
					area += panes[key][1]
				panes[key] = [b, area]
		var rooms := {}                                   # [way, plane] -> [[box round the frame, box of all of it, pane, its middle, half its size without the frame], ...]
		for key: Array in panes:
			var b: AABB = panes[key][0]
			if absf(b.size.x * b.size.y - panes[key][1]) > 0.02 * panes[key][1]:
				continue                                  # not one plain rectangle
			var at := [key[0], key[1]]
			if not rooms.has(at):
				rooms[at] = []
			rooms[at].append([b.grow(0.07), b, b, b.get_center(), b.size * 0.5 - Vector3(0.065, 0.065, 0.0)])
		for i in range(0, idx.size(), 3):
			var gone := false
			for at: Array in rooms:
				var w: PackedVector3Array = turned[at[0]][1]
				var d: float = at[1] * 0.01
				var t0 := w[idx[i]]
				var t1 := w[idx[i + 1]]
				var t2 := w[idx[i + 2]]
				if absf(t0.z - d) > 0.06 or absf(t1.z - d) > 0.06 or absf(t2.z - d) > 0.06:
					continue
				for r: Array in rooms[at]:
					if r[0].has_point(t0) and r[0].has_point(t1) and r[0].has_point(t2):
						r[1] = r[1].expand(t0).expand(t1).expand(t2)
						gone = true
						break
				if gone:
					break
			if not gone:
				if p[0] == KINDS.trim and _width(v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]) < THIN_SHADE:
					thin.append_array([v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]])
				else:
					out.append_array([v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]])
		for at: Array in rooms:
			var bas: Basis = turned[at[0]][2]
			for r: Array in rooms[at]:
				var over := Vector3(0.15, 0.15, 0.0)              # reaching behind the wall, for the light that comes in aslant
				var lo: Vector3 = r[1].position - over
				var hi: Vector3 = r[1].end + over
				var z: float = r[2].position.z
				var q := [bas * Vector3(lo.x, lo.y, z), bas * Vector3(lo.x, hi.y, z), bas * Vector3(hi.x, hi.y, z), bas * Vector3(hi.x, lo.y, z)]
				out.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])      # facing out
	_mesh[k] = [out, thin]
	return _mesh[k]


## The height of a triangle over its longest side.
static func _width(a: Vector3, b: Vector3, c: Vector3) -> float:
	return (b - a).cross(c - a).length() / maxf(maxf(a.distance_to(b), b.distance_to(c)), maxf(c.distance_to(a), 0.0001))


## The corners of a model's trim without and with only the thin faces.
static func _split(v: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var keep := PackedInt32Array()
	var thin := PackedInt32Array()
	for i in range(0, idx.size(), 3):
		if _width(v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]) < THIN:
			thin.append_array([idx[i], idx[i + 1], idx[i + 2]])
		else:
			keep.append_array([idx[i], idx[i + 1], idx[i + 2]])
	return [keep, thin]


## The shadow of a whole block: places only. A large one is laid in quarters (4 lots by quarter(), as [all that counts, thin faces]), so that
## each is drawn only into the rings of the shadow it reaches, and without the thin faces as soon as it is far enough itself.
static func _shades(root: Node3D, nm: String, lots: Array, mid: Vector3, c: Vector3, end: float) -> void:
	var count := 0
	for l: Array in lots:
		count += l[0].size() + l[1].size()
	if count > SPLIT:
		for i in 4:
			_shade(root, nm + " ABCD"[i + 1], lots[i][0], lots[i][1], mid, Vector3.INF, end)
		return
	for i in range(1, 4):
		lots[0][0].append_array(lots[i][0])
		lots[0][1].append_array(lots[i][1])
	_shade(root, nm, lots[0][0], lots[0][1], mid, c, end)


static func _quarter(at: Vector3) -> int:
	return (1 if at.x > 0.0 else 0) + (2 if at.z > 0.0 else 0)


## One mesh of it. Without c its own middle counts for the distance.
static func _shade(root: Node3D, nm: String, v: PackedVector3Array, thin: PackedVector3Array, mid: Vector3, c: Vector3, end: float) -> void:
	if v.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v + thin
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array(range(v.size() + thin.size()))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {} if thin.is_empty() else {THIN_SHADE: PackedInt32Array(range(v.size()))})
	Landmarks.pace(Landmarks.PACE_SURFACE_US + Landmarks.PACE_VERTEX_US * (v.size() + thin.size()))
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.position = mid
	if c != Vector3.INF:
		var box := mesh.get_aabb()
		var half := (box.position - c).abs().max((box.end - c).abs())
		mi.custom_aabb = AABB(c - half, half * 2.0)
	mi.visibility_range_end = end
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	root.add_child(mi)


## Front paths and drives, laid over the ground.
static func _paving(lot: Array, paths: Array, mid: Vector3) -> void:
	var v := PackedVector3Array()
	var cols := PackedColorArray()
	for p: Array in paths:
		# from x, z to x, z, width, kind
		var a := Vector2(p[0], p[1])
		var b := Vector2(p[2], p[3])
		var side := (b - a).normalized().orthogonal() * float(p[4]) * 0.5
		var n := maxi(1, ceili(a.distance_to(b) / 1.2))
		var across := maxi(1, ceili(float(p[4]) / 1.5))
		for i in n:
			for j in across:
				var q := []
				for e: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					var w: Vector2 = a.lerp(b, float(e[0]) / n) + side * (1.0 - 2.0 * float(e[1]) / across)
					q.append(Vector3(w.x - mid.x, LmSvGrainVillage.top(w.x, w.y) + 0.045 - mid.y, w.y - mid.z))
				var up := (q[1] - q[0]).cross(q[2] - q[0]) as Vector3
				for t: int in ([0, 2, 1, 0, 3, 2] if up.y > 0.0 else [0, 1, 2, 0, 2, 3]):
					v.append(q[t])
		var c := PackedColorArray()
		c.resize(v.size() - cols.size())
		c.fill(Color(PAVING[p[5]]))
		cols.append_array(c)
	if v.is_empty():
		return
	var up := PackedVector3Array()
	up.resize(v.size())
	up.fill(Vector3.UP)
	var uv := PackedVector2Array()
	uv.resize(v.size())
	uv.fill(Vector2(KINDS.paving * 256.0, 0.0))
	var o := PackedVector3Array()
	o.resize(v.size())
	var idx := PackedInt32Array(range(v.size()))
	_add(lot, [v, up, cols, uv, idx, o, PackedInt32Array()], Vector3.ZERO)


## Collision: walls and top of every house block, one body for each drawing block.
static func _walls(root: Node3D, key: String) -> void:
	var cells := {}
	for s: Array in SOLIDS[key]:
		# x, z, turn, width, depth, bottom, top
		var c := Vector2i(floori(float(s[0]) / CELL), floori(float(s[1]) / CELL))
		if not cells.has(c):
			cells[c] = PackedVector3Array()
		var u := Vector2(cos(s[2]), -sin(s[2])) * float(s[3]) * 0.5
		var v := Vector2(sin(s[2]), cos(s[2])) * float(s[4]) * 0.5
		var m := Vector2(s[0], s[1])
		var r: Array[Vector2] = [m - u + v, m + u + v, m + u - v, m - u - v]
		var faces := PackedVector3Array()
		for i in 4:
			var a := r[i]
			var b := r[(i + 1) % 4]
			var a0 := Vector3(a.x, s[5], a.y)
			var b0 := Vector3(b.x, s[5], b.y)
			var a1 := Vector3(a.x, s[6], a.y)
			var b1 := Vector3(b.x, s[6], b.y)
			faces.append_array([a0, b0, b1, a0, b1, a1])
		var t: Array[Vector3] = []
		for q in r:
			t.append(Vector3(q.x, s[6], q.y))
		faces.append_array([t[0], t[1], t[2], t[0], t[2], t[3]])
		cells[c] = (cells[c] as PackedVector3Array) + faces
	for c: Vector2i in cells:
		var body := StaticBody3D.new()
		body.name = "Walls_%d_%d" % [c.x, c.y]
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(cells[c])
		cs.shape = sh
		body.add_child(cs)
		root.add_child(body)


const LIN := "vec3 lin(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }\n"
## Everything seen near by in one shader: the first number of UV says what a surface is (KINDS).
## Walls and roofs: a photo texture laid along each slope (courses stay level whatever way the house is turned), tinted to the
## colour given by the house's number. Chimney brick and paving: a photo laid on from three sides, exactly as Landmarks.pbr does it.
const ALL := "
uniform sampler2D plaster : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bricks : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tiles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bricks_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tiles_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bricks_r : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_r : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 mean_bricks;
uniform vec3 mean_tiles;
uniform vec3 mean_plaster;
uniform vec3 walls[9];
uniform vec3 roofs[9];
uniform vec3 tint[2];             // chimney brick, paving
uniform vec2 how[2];              // repeats per metre, depth of the relief
const float FADE = 0.07;
varying flat int kind;
varying vec2 uv0;
varying vec3 ta;
varying vec3 bi;
varying flat vec3 col;
varying flat float is_a;
varying vec3 weight;
varying vec3 at;
varying vec3 paint;
vec3 photo(vec2 uv) { return kind == 3 ? texture(bricks, uv).rgb : texture(stone, uv).rgb; }
vec3 bump(vec2 uv) { return kind == 3 ? texture(bricks_n, uv).rgb : texture(stone_n, uv).rgb; }
float dull(vec2 uv) { return kind == 3 ? texture(bricks_r, uv).r : texture(stone_r, uv).r; }
void vertex() {
	int code = int(UV.x + 0.5);
	kind = code / 256;
	seed = UV.y;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (kind < 2) {
		vec3 p = mat3(MODEL_MATRIX) * (VERTEX - CUSTOM0.xyz);
		vec3 t = vec3(n.z, 0.0, -n.x);
		t = length(t) < 0.02 ? vec3(1.0, 0.0, 0.0) : normalize(t);
		vec3 b = cross(n, t);
		uv0 = vec2(dot(t, p), -dot(b, p));
		ta = t;
		bi = b;
		int k = kind == 0 ? (code % 256) / 16 : code % 16;
		is_a = kind == 1 || k >= #RENDERED# ? 1.0 : 0.0;
		col = lin(kind == 0 ? walls[k] : roofs[k]) * (0.93 + 0.14 * fract(UV.y));
	} else {
		ta = normalize(vec3(0.0, 0.0, -1.0) * abs(n.x) + vec3(1.0, 0.0, 0.0) * abs(n.y) + vec3(1.0, 0.0, 0.0) * abs(n.z));
		bi = normalize(vec3(0.0, 1.0, 0.0) * abs(n.x) + vec3(0.0, 0.0, -1.0) * abs(n.y) + vec3(0.0, 1.0, 0.0) * abs(n.z));
		weight = pow(abs(n), vec3(14.0));
		weight /= dot(weight, vec3(1.0));
		at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * (kind == 2 ? 1.0 : how[kind - 3].x) * vec3(1.0, -1.0, 1.0);
		paint = kind == 4 ? mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045))) : vec3(1.0);
	}
}
void fragment() {
	NORMAL_MAP_DEPTH = 0.0;
	TANGENT = (VIEW_MATRIX * vec4(ta, 0.0)).xyz;
	BINORMAL = (VIEW_MATRIX * vec4(bi, 0.0)).xyz;
	if (kind < 2) {
		float per_a = kind == 0 ? 0.8 : 0.5;
		vec3 a = kind == 0 ? texture(bricks, uv0 * per_a).rgb / mean_bricks : texture(tiles, uv0 * per_a).rgb / mean_tiles;
		vec3 b = texture(plaster, uv0 * 0.5).rgb / mean_plaster;
		// courses finer than the picture's dots would shimmer in bands: they fade out before that
		vec2 step_a = fwidth(uv0) * per_a;
		float fine = 1.0 - smoothstep(FADE * 0.35, FADE, max(step_a.x, step_a.y));
		a = mix(vec3(1.0), a, fine);
		a = mix(vec3(1.0), mix(vec3(dot(a, vec3(0.34, 0.45, 0.21))), a, 0.55), 0.6);     // the photos are livelier than a wall is
		ALBEDO = clamp(col * mix(b, a, is_a), vec3(0.0), vec3(1.0));
		NORMAL_MAP = kind == 0 ? texture(bricks_n, uv0 * per_a).rgb : texture(tiles_n, uv0 * per_a).rgb;
		NORMAL_MAP_DEPTH = 0.6 * is_a * fine;
		ROUGHNESS = 0.92;
		SPECULAR = 0.3;
	} else if (kind > 2) {
		vec2 side = at.zy * vec2(-1.0, 1.0);
		ALBEDO = tint[kind - 3] * paint * (photo(at.xy) * weight.z + photo(at.xz) * weight.y + photo(side) * weight.x);
		NORMAL_MAP = bump(at.xy) * weight.z + bump(at.xz) * weight.y + bump(side) * weight.x;
		NORMAL_MAP_DEPTH = how[kind - 3].y;
		ROUGHNESS = dull(at.xy) * weight.z + dull(at.xz) * weight.y + dull(side) * weight.x;
	} else {
#PAINT#
	}
}
"
## Everything painted. The vertex colour's alpha says what it is: 1 paint, 0.5 front door (coloured for each house),
## 0.25 glass, whose red is a number for each window: about a third are lit after dark.
const TRIM := "shader_type spatial;
global uniform float night;
const vec3 DOORS[8] = vec3[8](vec3(0.141, 0.314, 0.561), vec3(0.11, 0.11, 0.12), vec3(0.42, 0.12, 0.14), vec3(0.18, 0.35, 0.23),
	vec3(0.91, 0.91, 0.89), vec3(0.88, 0.88, 0.86), vec3(0.48, 0.35, 0.23), vec3(0.35, 0.42, 0.45));
varying flat float seed;
#HEAD#
void fragment() {
	ROUGHNESS = 0.6;
	SPECULAR = 0.4;
	if (COLOR.a > 0.8) {
		ALBEDO = lin(COLOR.rgb);
		ROUGHNESS = 0.8;
		SPECULAR = 0.2;
	} else if (COLOR.a > 0.4) {
		ALBEDO = lin(DOORS[int(fract(seed * 13.7) * 7.999)]);
	} else {
		ALBEDO = vec3(0.028, 0.036, 0.046);
		ROUGHNESS = 0.14;
		METALLIC = 0.3;
		SPECULAR = 0.6;
		float r = fract(sin(floor(COLOR.r * 255.0 + 0.5) * 0.3596 + floor(seed * 97.0) * 3.1) * 4375.85);
		float lit = step(r, 0.34);
		EMISSION = mix(vec3(1.0, 0.5, 0.2), vec3(1.0, 0.7, 0.4), fract(r * 17.0)) * lit * night * 0.4;
	}
}
"


## The far meshes: plain colours, everything on one surface.
const FAR_HEAD := "uniform vec3 walls[9];
uniform vec3 roofs[9];
varying flat vec3 plain;
void vertex() {
	seed = UV.y;
	int w = int(UV.x + 0.5) / 16;
	plain = lin(COLOR.r > 0.5 ? roofs[int(UV.x + 0.5) - w * 16] : walls[w]) * (0.93 + 0.14 * fract(UV.y));
}
"


static func _materials() -> void:
	if not _mat.is_empty():
		return
	var i := TRIM.find("void fragment() {\n") + 18
	var paint := TRIM.substr(i, TRIM.rfind("}") - i)
	var top := TRIM.left(i - 18).replace("varying flat float seed;", "varying flat float seed;\n" + LIN)
	# near: everything in one material
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = top.replace("#HEAD#", ALL.replace("#RENDERED#", str(RENDERED)).replace("#PAINT#", paint))
	for k: Array in [["plaster", "Plaster001"], ["bricks", "Bricks097"], ["tiles", "clay_roof_tiles_02"], ["stone", "Concrete048"]]:
		m.set_shader_parameter(k[0], Landmarks._tex("res://assets/tex/%s/col.jpg" % k[1]))
		if k[0] != "plaster":
			m.set_shader_parameter(k[0] + "_n", Landmarks._tex("res://assets/tex/%s/nrm.jpg" % k[1]))
		if k[0] in ["bricks", "stone"]:
			m.set_shader_parameter(k[0] + "_r", Landmarks._tex("res://assets/tex/%s/rgh.jpg" % k[1]))
		if k[0] != "stone":
			var c := Color(Landmarks.TEX_MEAN[k[1]]).srgb_to_linear()
			m.set_shader_parameter("mean_" + k[0], Vector3(c.r, c.g, c.b))
	var brick := LmChatham._m("ch_brick_old")
	var tint := PackedVector3Array()
	var pave := Landmarks.pbr("Concrete048", 0.4, Color(1.35, 1.4, 1.5))      # shared: its tint is that of the first who asked for it
	for c: Color in [brick.albedo_color.srgb_to_linear(), pave.albedo_color.srgb_to_linear()]:
		tint.append(Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("how", PackedVector2Array([Vector2(brick.uv1_scale.x, brick.normal_scale), Vector2(pave.uv1_scale.x, pave.normal_scale)]))
	# far: plain colours
	var f := ShaderMaterial.new()
	f.shader = Shader.new()
	f.shader.code = top.replace("#HEAD#", FAR_HEAD) + "void fragment() {\n" + paint.replace(
		"} else {\n\t\tALBEDO = vec3(0.028", "} else if (COLOR.a < 0.12) {\n\t\tALBEDO = plain;\n\t\tROUGHNESS = 0.92;\n\t\tSPECULAR = 0.3;\n\t} else {\n\t\tALBEDO = vec3(0.028") + "}\n"
	for x: ShaderMaterial in [m, f]:
		x.set_shader_parameter("walls", _colours(WALLS))
		x.set_shader_parameter("roofs", _colours(ROOFS))
	_mat = {"all": m, "far_m": f}


static func _colours(cols: PackedStringArray) -> PackedVector3Array:
	var v := PackedVector3Array()
	for i in 9:
		var c := Color(cols[mini(i, cols.size() - 1)])
		v.append(Vector3(c.r, c.g, c.b))
	return v


const MODELS: PackedStringArray = ["mans2", "mans3", "mans4", "mans5", "mans6", "block4", "panel13", "panel13b", "panel10", "terrace", "terrace_p", "pair_a", "pair10", "det_h", "gable_front", "low_pair", "low_hip", "low_hip1", "bung_g", "bung_g2", "front_gable", "link", "det_skirt", "modern", "row", "cottages", "coast", "coast_end", "wing2", "court", "garage", "shed", "wing", "wing0", "mans4n", "panel13c", "terrace_n", "gable_wb", "dogrow", "hall", "court_end", "dorm", "tshed", "pent4", "pent7", "porch", "garagek", "wingk", "ivy", "solar_m", "solar_r", "garden_wall", "picket", "board_fence", "hedge", "wall_fence"]
const FENCES: PackedStringArray = ["garden_wall", "picket", "board_fence", "hedge", "wall_fence"]

## First points of the mapped outlines these models replace.
const SKIP: Array[Vector2] = [
	Vector2(12567, -7343.2), Vector2(12598.9, -7372.8), Vector2(12801.9, -7505.1), Vector2(12815.2, -7501.6), Vector2(12811.4, -7487.2), Vector2(12822.9, -7463.1),
	Vector2(12757.3, -7494.2), Vector2(12744.5, -7496.6), Vector2(12730.7, -7498.5), Vector2(12766.3, -7505.4), Vector2(12753.2, -7505.9), Vector2(12741, -7518.5),
	Vector2(12730.7, -7508.3), Vector2(12717.7, -7489.3), Vector2(12733.1, -7455.6), Vector2(12740.7, -7455.3), Vector2(12761.5, -7465.5), Vector2(12751.4, -7460.8),
	Vector2(12782.6, -7446.4), Vector2(12802.4, -7438.5), Vector2(12767.4, -7461.1), Vector2(12794.6, -7497.7), Vector2(12633.1, -7377.9), Vector2(12599, -7333.7),
	Vector2(12613.2, -7352.4), Vector2(12667.3, -7381), Vector2(12654.7, -7382.3), Vector2(12664.1, -7383.4), Vector2(12677.4, -7401.5), Vector2(12685.5, -7403.7),
	Vector2(12695.6, -7415.4), Vector2(12687.1, -7439.5), Vector2(12715.9, -7435.1), Vector2(12709.8, -7455.6), Vector2(12690.2, -7459.1), Vector2(12694.3, -7446.8),
	Vector2(12670, -7442.7), Vector2(12657.6, -7439.8), Vector2(12645.4, -7438.1), Vector2(12633.1, -7434.9), Vector2(12610.1, -7428.4), Vector2(12611.1, -7429.7),
	Vector2(12749, -7431.4), Vector2(12759.2, -7431.3), Vector2(12968.8, -7026.6), Vector2(12985.7, -7049.5), Vector2(12951.1, -7016.1), Vector2(12994.9, -7020.1),
	Vector2(12988, -7088), Vector2(12953.7, -7177.7), Vector2(12976.3, -7155.3), Vector2(13000.8, -7153.3), Vector2(13007.2, -7230.8), Vector2(12994.1, -7119.9),
	Vector2(12959.8, -7204.9), Vector2(12977.1, -7381.1), Vector2(12989.3, -7363.9), Vector2(12798.6, -7056.7), Vector2(12950.3, -7302), Vector2(12921.4, -7272.5),
	Vector2(12930, -7218.9), Vector2(12872.6, -7200.6), Vector2(12878.7, -7247.6), Vector2(12907.5, -7272.9), Vector2(12866.9, -7266.7), Vector2(12931.3, -7363.9),
	Vector2(12935, -7299.3), Vector2(12948.3, -7255.2), Vector2(12962.1, -7123), Vector2(12939.8, -7233.5), Vector2(12870.4, -7270.7), Vector2(12891.4, -7378.3),
	Vector2(12960.2, -7272.3), Vector2(12946.1, -7341), Vector2(12941.8, -7125.8), Vector2(12926.6, -7351.4), Vector2(12882.3, -7363.4), Vector2(12923.3, -7142.6),
	Vector2(12897.2, -7261.8), Vector2(12937.7, -7130), Vector2(12936, -7347.8), Vector2(12969.1, -7286.8), Vector2(12933.4, -7222), Vector2(12905.7, -7173.7),
	Vector2(12942.4, -7301.5), Vector2(12936, -7309.5), Vector2(12963.7, -7107.4), Vector2(12913.8, -7152.4), Vector2(12849, -7305.1), Vector2(12862.7, -7257.7),
	Vector2(12852.2, -7320.6), Vector2(12874.3, -7345.2), Vector2(12841.6, -7304.1), Vector2(12959, -7335), Vector2(12922.4, -7315), Vector2(12898, -7279.9),
	Vector2(12894.4, -7206.9), Vector2(12895.2, -7208), Vector2(12983, -7321.8), Vector2(12928.8, -7358.6), Vector2(12883, -7186.8), Vector2(12943.1, -7312.7),
	Vector2(12960.2, -7274.8), Vector2(12941.8, -7305), Vector2(12909, -7155.3), Vector2(12934.7, -7238.1), Vector2(12935.3, -7147.3), Vector2(12860.6, -7325.4),
	Vector2(12863.7, -7190.7), Vector2(12920, -7196.9), Vector2(12838.3, -7283.4), Vector2(12902.8, -7286.9), Vector2(12887.9, -7212.3), Vector2(12872, -7307.1),
	Vector2(12864.6, -7298.8), Vector2(12988.2, -7302.6), Vector2(12759.4, -7355.8), Vector2(12712, -7289.6), Vector2(12756.1, -7292.2), Vector2(12747.8, -7311.3),
	Vector2(12775.6, -7291.1), Vector2(12810, -7351.3), Vector2(12855.5, -7421), Vector2(12745.3, -7290.2), Vector2(12750.9, -7341.3), Vector2(12839.9, -7433.6),
	Vector2(12835.4, -7428.9), Vector2(12777.1, -7324.6), Vector2(12804, -7344.6), Vector2(12799.4, -7281.3), Vector2(12863.7, -7229.6), Vector2(12807.6, -7307.5),
	Vector2(12796.6, -7284.7), Vector2(12857.3, -7213.6), Vector2(12843.2, -7233), Vector2(12826.1, -7364.5), Vector2(12870.8, -7398.1), Vector2(12847.8, -7366.9),
	Vector2(12870.3, -7401.6), Vector2(12817.2, -7323.5), Vector2(12859, -7385.8), Vector2(12857, -7391.7), Vector2(12848.5, -7369.3), Vector2(12805.2, -7255.8),
	Vector2(12820.8, -7264.1), Vector2(12817.7, -7356.1), Vector2(12860.3, -7387.2), Vector2(12829.7, -7250.7), Vector2(12844.8, -7382.6), Vector2(12835.3, -7251.2),
	Vector2(12871.6, -7405), Vector2(12829.7, -7341.6), Vector2(12886.3, -7093), Vector2(12675.6, -7193.9), Vector2(12717.9, -7208.4), Vector2(12724.5, -7211.7),
	Vector2(12703.9, -7191), Vector2(12692, -7181.5), Vector2(12707.9, -7190.5), Vector2(12663.3, -7180.7), Vector2(12687.4, -7176.7), Vector2(12722.8, -7207.3),
	Vector2(12690.3, -7178.2), Vector2(12721.1, -7235.9), Vector2(12597.2, -7227.5), Vector2(12622, -7226.4), Vector2(12630.9, -7210.7), Vector2(12617.1, -7240.3),
	Vector2(12611.7, -7235.5), Vector2(12655.7, -7225.8), Vector2(12656.7, -7143.2), Vector2(12622.1, -7173.9), Vector2(12610.7, -7152.2), Vector2(12617.8, -7180.2),
	Vector2(12604.3, -7186.2), Vector2(12638.6, -7122.4), Vector2(12630.9, -7157.3), Vector2(12642.6, -7159.7), Vector2(12632.4, -7137.7), Vector2(12624.1, -7174.8),
	Vector2(12595.6, -7186.5), Vector2(12648, -7459.8), Vector2(12585.3, -7452.9), Vector2(12633.7, -7393.4), Vector2(12686.3, -7473.5), Vector2(12661.8, -7474.2),
	Vector2(12618.4, -7439.1), Vector2(12675.2, -7474.1), Vector2(12582.8, -7389.6), Vector2(12637.8, -7457.1), Vector2(12615.2, -7395.9), Vector2(12603.5, -7446.6),
	Vector2(12623.4, -7452), Vector2(12578.9, -7449.6), Vector2(12657.1, -7449.2), Vector2(12583.3, -7435.7), Vector2(12603.4, -7442.2), Vector2(12642.2, -7445.4),
	Vector2(12610.9, -7437.4), Vector2(12630.3, -7442.6), Vector2(12696.5, -7472.4), Vector2(12598.7, -7394.1), Vector2(12649.3, -7469.5), Vector2(12613.7, -7460),
	Vector2(12595.1, -7428.2), Vector2(12810.9, -7546.4), Vector2(12632.9, -7465.4), Vector2(12578.6, -7420.5), Vector2(12601.7, -7457.3), Vector2(12613.1, -7449.1),
	Vector2(12655.6, -7455.4), Vector2(12566.2, -7324.1), Vector2(12561.6, -7333.7), Vector2(12529.2, -7334.4), Vector2(12518.6, -7329), Vector2(12556.3, -7356.2),
	Vector2(12541.2, -7311.8), Vector2(12526.9, -7362.2), Vector2(12529.9, -7377.2), Vector2(12535.2, -7335.4), Vector2(12517.4, -7314.2), Vector2(12534.8, -7384),
	Vector2(12538.7, -7352.7), Vector2(12530.9, -7390.4), Vector2(12524, -7346.8), Vector2(12515.7, -7302.8), Vector2(12470.9, -7301.6), Vector2(12416.9, -7207.5),
	Vector2(12411.6, -7204.4), Vector2(12433.7, -7238.7), Vector2(12402, -7189.1), Vector2(12487.8, -7330.2), Vector2(12445.9, -7277.5), Vector2(12480.5, -7320.1),
	Vector2(12462.5, -7338.4), Vector2(12428.3, -7228.1), Vector2(12563, -7464.9), Vector2(12634.7, -7495.9), Vector2(12674.6, -7505.1), Vector2(12585.3, -7486.2),
	Vector2(12547, -7426.5), Vector2(12604.2, -7488.4), Vector2(12565, -7348.1), Vector2(12548, -7414.7), Vector2(12565.5, -7477.5), Vector2(12690.6, -7505.4),
	Vector2(12697.4, -7515.8), Vector2(12618.8, -7503), Vector2(12627.7, -7506.6), Vector2(12647.4, -7499.2), Vector2(12558.8, -7413.5), Vector2(12703.2, -7498.1),
	Vector2(12656, -7519.1), Vector2(12657.9, -7528.1), Vector2(12669, -7515.1), Vector2(12660.9, -7505.8), Vector2(12536.5, -7415.9), Vector2(12620.3, -7496.5),
	Vector2(12684.3, -7512.4), Vector2(12554.9, -7443.7), Vector2(12554.7, -7396.8), Vector2(12602.5, -7491.2), Vector2(12635, -7513.1), Vector2(12559.4, -7380.1),
	Vector2(12711.8, -7508.9), Vector2(12559.5, -7472.7), Vector2(12755.8, -7061.1), Vector2(12692.5, -7070.9), Vector2(12660.5, -7102.7), Vector2(12674.4, -7116.6),
	Vector2(12723, -7091.3), Vector2(12711.3, -7155.3), Vector2(12698.8, -7140.5), Vector2(12671.5, -7100.7), Vector2(12760.2, -7197.8), Vector2(12682.9, -7112.5),
	Vector2(12742.9, -7101.8), Vector2(12732.3, -7168.7), Vector2(12763.5, -7130), Vector2(12803.4, -7165.2), Vector2(12668.5, -7098.4), Vector2(12701.1, -7128.8),
	Vector2(12790.5, -7075.5), Vector2(12731.5, -7101), Vector2(12720.2, -7063.4), Vector2(12782.5, -7141.3), Vector2(12724.7, -7169.5), Vector2(12738, -7182.8),
	Vector2(12782.5, -7079.4), Vector2(12702.3, -7052.5), Vector2(12703.9, -7139.3), Vector2(12744.1, -7181.5), Vector2(12802.6, -7113.4), Vector2(12808.5, -7084.9),
	Vector2(12804.5, -7109.8), Vector2(12829.4, -7143.8), Vector2(12837.2, -7144.3), Vector2(12862.5, -7136.7), Vector2(12874.2, -7114.8), Vector2(12837.8, -7085),
	Vector2(12832.3, -7078.9), Vector2(12826.7, -7073.1), Vector2(12937.9, -7063.5), Vector2(12923.4, -7055.5), Vector2(12913.8, -7057.6), Vector2(12893.8, -7047.6),
	Vector2(12899.4, -7055.3), Vector2(12898.1, -7040.5), Vector2(12866.5, -7025.5), Vector2(12875.2, -7075.1), Vector2(12864.7, -7066.9), Vector2(12851.1, -7051.9),
	Vector2(12845.3, -7046.3), Vector2(12862.2, -7031.7), Vector2(12947.6, -7033.9), Vector2(12934.8, -7021.4), Vector2(12956.7, -7061.1), Vector2(12938.6, -7043.6),
	Vector2(12925.7, -7031.1), Vector2(12928.3, -7010.5), Vector2(12912.1, -7019.3), Vector2(12757.4, -7020.9), Vector2(12766.8, -7031), Vector2(12773.1, -7036.6),
	Vector2(12812.4, -7013.2), Vector2(12850.8, -7014.6), Vector2(12838.3, -7022), Vector2(12828.9, -7031.8), Vector2(12818.4, -7041.8), Vector2(12823.8, -7036.9),
	Vector2(12690.1, -7515.7), Vector2(12770.9, -7448.5), Vector2(12661.4, -7454.9), Vector2(12648, -7506.8), Vector2(12969.3, -7313.4), Vector2(12989.8, -7261),
	Vector2(12722.6, -7292.6), Vector2(12728.7, -7294), Vector2(12726.6, -7312.7), Vector2(12726.1, -7322.9), Vector2(12828.4, -7232.9), Vector2(12832.9, -7359.9),
	Vector2(12846.6, -7381.8), Vector2(12855, -7284.6), Vector2(12903.9, -7249.6), Vector2(12913.6, -7270), Vector2(12920.9, -7242.9), Vector2(12888.2, -7053.6),
	Vector2(12692.1, -7199.3), Vector2(12711.2, -7136), Vector2(12729.4, -7136), Vector2(12760.8, -7135.2), Vector2(12793.9, -7092.4), Vector2(12828, -7009.7),
	Vector2(12349.9, -7113.5), Vector2(12348.3, -7106.1), Vector2(12353.9, -7120.3), Vector2(12377.5, -7162.4), Vector2(12393.6, -7145.7), Vector2(12380.9, -7157.1),
	Vector2(12406.4, -7165.4), Vector2(13099.8, -7006.9), Vector2(13098.4, -7008.3), Vector2(13075.6, -7027.4), Vector2(13032, -7032), Vector2(13011, -7221.5),
	Vector2(13020.2, -7243), Vector2(13068.3, -7247.3), Vector2(13012.8, -7189.9), Vector2(13018.8, -7243.3), Vector2(13032.2, -7242.3), Vector2(13004.1, -7141.2),
	Vector2(13001, -7120.7), Vector2(12998, -7183.9), Vector2(13028.9, -7179.9), Vector2(13015.5, -7179.7), Vector2(13063.5, -7261.5), Vector2(12997.7, -7272.7),
	Vector2(13031.8, -7259.5), Vector2(13047.9, -7260), Vector2(13015.2, -7270), Vector2(13055.9, -7301), Vector2(13073.7, -7310.3), Vector2(13025.9, -7310.2),
	Vector2(13057.4, -7340.6), Vector2(13009.7, -7378.1), Vector2(13076.5, -7338.2), Vector2(13057, -7321.5), Vector2(13037.6, -7401.1), Vector2(13015.2, -7367.3),
	Vector2(13067.1, -7316.5), Vector2(13010.6, -7416.9), Vector2(13030.5, -7394.7), Vector2(13040.8, -7304.5), Vector2(13046.4, -7337), Vector2(13009.4, -7383.7),
	Vector2(13038.1, -7341.7), Vector2(13035.3, -7350.8), Vector2(13016.8, -7333.8), Vector2(13074.9, -7388), Vector2(13040.9, -7398), Vector2(13075.5, -7060.2),
	Vector2(12932.1, -6944.5), Vector2(12946.2, -6983.4), Vector2(12933.1, -6939.8), Vector2(12878.3, -6951.2), Vector2(12913.3, -6970.7), Vector2(12897.3, -6961),
	Vector2(12913.7, -6972.7), Vector2(12973.1, -6994.7), Vector2(12951.4, -6957), Vector2(12957.1, -6998.2), Vector2(12908.5, -6998.2), Vector2(12895.1, -6985.7),
	Vector2(12898.9, -7008.1), Vector2(12885.8, -6995.4), Vector2(12873.7, -6980.1), Vector2(12857.8, -6976.1), Vector2(12856.3, -6975), Vector2(12852.7, -6966.9),
	Vector2(12842.6, -6950), Vector2(12836.9, -6955.1), Vector2(12848.4, -6944.1), Vector2(12829.2, -6959.5), Vector2(12817.4, -6967.4), Vector2(12789.5, -7001.1),
	Vector2(12794.9, -6994.5), Vector2(12805.2, -6982.6), Vector2(12800, -6988.8), Vector2(12838.6, -6993.9), Vector2(12831.4, -6989.7), Vector2(12972.1, -6975.2),
	Vector2(13132.5, -6941.7), Vector2(13110.9, -6995.8), Vector2(13108.9, -6999.8), Vector2(13024.6, -6941), Vector2(13082.2, -6984.9), Vector2(13074.9, -6962.6),
	Vector2(13084.8, -6993.5), Vector2(13205.5, -6965.4), Vector2(13196.9, -6947.6), Vector2(13204.3, -6985.9), Vector2(13030.7, -6915.1), Vector2(13060.4, -6938.7),
]

## model, x, z, ground, turn, stretch along the front, up, in depth, wall colour, roof colour
const HOMES := {
	"12_-7": [
		[30, 12931.06, -6941.94, 10.34, -2.8113, 1.233, 1, 0.86, 1, 2], [30, 12927.56, -6940.74, 10.34, -2.8113, 1.233, 1, 0.86, 1, 2], [11, 12941.38, -6978.6, 10.45, 0.3347, 0.945, 1.035, 0.756, 4, 2], [44, 12940.14, -6973.19, 10.45, 0.3347, 0.886, 1, 1.75, 4, 2],
		[14, 12941.07, -6935.3, 10.34, -1.2556, 0.738, 1.014, 1.118, 4, 2], [32, 12944.47, -6930.51, 10.34, -1.2556, 1.325, 1, 1.933, 4, 2], [32, 12936.66, -6938.96, 10.34, -1.2556, 0.95, 1, 2.067, 4, 2], [11, 12874.79, -6945.61, 11.01, 0.5287, 0.914, 1.007, 0.782, 6, 0],
		[43, 12874.45, -6940.15, 11.01, 0.5287, 1.35, 1, 1.5, 6, 0], [11, 12907.98, -6965.14, 10.74, 0.3726, 1.094, 0.979, 0.731, 4, 0], [44, 12905.9, -6959.33, 10.74, 0.3726, 0.843, 1, 1.8, 4, 0], [32, 12905.27, -6968.91, 10.74, 0.3726, 1.175, 1, 1.1, 4, 0],
		[11, 12892.59, -6956.2, 10.74, 0.3654, 0.953, 0.979, 0.718, 4, 0], [44, 12891.33, -6950.69, 10.74, 0.3654, 0.843, 1, 1.9, 4, 0], [12, 12919.36, -6970.59, 10.71, 0.3672, 0.87, 1.035, 1.026, 4, 2], [12, 12927.81, -6973.84, 10.71, 0.3672, 0.87, 1.035, 1.026, 4, 2],
		[43, 12921.32, -6965.08, 10.71, 0.3672, 0.788, 1, 1.85, 4, 2], [43, 12924.26, -6966.21, 10.71, 0.3672, 0.788, 1, 1.85, 4, 2], [30, 12976.27, -6992.62, 10.4, -2.6779, 0.892, 1, 0.62, 1, 0], [30, 12973.87, -6991.42, 10.4, -2.6779, 0.892, 1, 0.62, 1, 0],
		[30, 12971.48, -6990.23, 10.4, -2.6779, 0.892, 1, 0.62, 1, 0], [30, 12969.09, -6989.03, 10.4, -2.6779, 0.892, 1, 0.62, 1, 0], [30, 12951.01, -6954, 9.92, -2.7707, 0.967, 1, 1.08, 4, 2], [30, 12948.31, -6952.95, 9.92, -2.7707, 0.967, 1, 1.08, 4, 2],
		[19, 12952.32, -6991.76, 10.56, 0.5621, 1, 0.92, 0.737, 6, 2], [30, 12910.89, -6998.98, 11.14, -0.7131, 0.8, 1, 0.86, 5, 2], [30, 12912.7, -6997.41, 11.14, -0.7131, 0.8, 1, 0.86, 5, 2], [30, 12899.46, -6987.15, 11.14, -2.2896, 0.883, 1, 0.94, 5, 2],
		[30, 12897.72, -6985.15, 11.14, -2.2896, 0.883, 1, 0.94, 5, 2], [20, 12898.54, -6998.68, 11.14, -2.3663, 1.008, 1, 1.344, 2, 0], [32, 12901.15, -6991.44, 11.14, -2.3663, 1.525, 1, 0.5, 2, 0], [20, 12885.02, -6987.39, 11.14, -2.3284, 1.016, 1, 1.075, 2, 0],
		[33, 12890.76, -6992.22, 11.14, -2.3284, 0.575, 1, 1.7, 2, 0], [32, 12888.09, -6981.32, 11.14, -2.3284, 0.85, 1, 0.933, 2, 0], [21, 12868.52, -6980.95, 11.08, -0.7606, 1.05, 1.008, 0.983, 4, 2], [21, 12862.99, -6975.36, 11.07, -0.7685, 1.038, 0.976, 1.017, 4, 0],
		[8, 12858.27, -6968.71, 11.08, 2.3714, 1.078, 0.961, 0.718, 4, 0], [32, 12862.71, -6963.22, 11.08, 2.3714, 0.75, 1, 1.3, 4, 0], [14, 12854.12, -6962.92, 11.12, -2.3444, 0.738, 0.92, 0.691, 4, 0], [33, 12852.9, -6958.74, 11.12, -2.3444, 0.45, 1, 1.3, 4, 0],
		[21, 12835.63, -6947.29, 11.11, -2.3427, 0.912, 0.976, 1.033, 4, 0], [32, 12840.16, -6950.22, 11.11, -2.3427, 0.8, 1, 1.267, 4, 0], [21, 12829.9, -6952.45, 11.04, 0.7922, 0.9, 1.008, 1.033, 5, 0], [32, 12834.41, -6955.31, 11.04, 0.7922, 0.8, 1, 1.267, 5, 0],
		[21, 12841.43, -6941.45, 11.06, -2.3494, 0.9, 1.008, 1.033, 5, 0], [32, 12845.94, -6944.31, 11.06, -2.3494, 0.8, 1, 1.267, 5, 0], [8, 12821.46, -6959.76, 11.17, 2.3562, 1.049, 0.93, 1.359, 5, 0], [32, 12815.45, -6957.21, 11.17, 2.3562, 1.45, 1, 0.5, 5, 0],
		[8, 12810.44, -6968.39, 11.34, 2.4025, 1.127, 0.92, 1.026, 5, 0], [32, 12813.76, -6972.47, 11.34, 2.4025, 1.575, 1, 0.833, 5, 0], [32, 12804.79, -6966.64, 11.34, 2.4025, 1.375, 1, 0.733, 5, 0], [32, 12810.46, -6961.81, 11.34, 2.4025, 0.7, 1, 0.567, 5, 0],
		[21, 12787.08, -6994.48, 11.74, 0.7721, 1.012, 1.008, 1.017, 6, 2], [33, 12790.17, -6998.75, 11.74, 0.7721, 0.575, 1, 1.433, 6, 2], [21, 12792.34, -6987.98, 11.66, 0.7854, 1.025, 0.944, 0.867, 6, 2], [33, 12788.14, -6985.05, 11.66, 0.7854, 0.475, 1, 1.133, 6, 2],
		[33, 12795.1, -6992.72, 11.66, 0.7854, 0.6, 1, 0.867, 6, 2], [21, 12802.67, -6975.97, 11.58, 0.7854, 0.962, 0.992, 0.933, 6, 2], [33, 12805.71, -6980.21, 11.58, 0.7854, 0.65, 1, 1.367, 6, 2], [21, 12797.47, -6982.17, 11.58, 0.7854, 0.963, 1.008, 0.933, 6, 2],
		[33, 12800.51, -6986.42, 11.58, 0.7854, 0.65, 1, 1.367, 6, 2], [8, 12832.46, -6995.76, 11.38, -0.7979, 1.098, 0.93, 0.795, 4, 0], [21, 12826.06, -6990.92, 11.27, -0.793, 1.163, 0.992, 0.983, 4, 0], [11, 12963.81, -6976.6, 10.33, 0.3975, 1.102, 1.05, 1.15, 6, 0],
		[33, 12961.58, -6981.9, 10.33, 0.3975, 3.525, 1, 0.843, 6, 0],
	],
	"12_-8": [
		[9, 12574.76, -7329.93, 12.51, 1.8057, 0.984, 0.969, 1.203, 5, 0], [36, 12572.56, -7339.12, 12.51, 1.8057, 0.984, 0.969, 1.203, 5, 0], [9, 12596.89, -7367.54, 12.32, -1.3206, 0.958, 1.015, 0.878, 5, 0], [9, 12599.17, -7358.63, 12.32, -1.3206, 0.958, 1.015, 0.878, 5, 0],
		[6, 12800.22, -7498.28, 12.32, -1.4332, 1, 0.92, 0.615, 4, 0], [30, 12812.86, -7499.35, 12.24, -1.3374, 1.033, 1, 1.12, 4, 0], [30, 12813.58, -7496.34, 12.24, -1.3374, 1.033, 1, 1.12, 4, 0], [30, 12814.29, -7493.32, 12.24, -1.3374, 1.033, 1, 1.12, 4, 0],
		[30, 12815.01, -7490.3, 12.24, -1.3374, 1.033, 1, 1.12, 4, 0], [8, 12808.94, -7480.9, 12.42, -1.3234, 0.98, 0.946, 1.115, 4, 0], [8, 12816.53, -7461.83, 12.44, -2.3295, 1.039, 1.008, 0.962, 5, 0], [8, 12762.69, -7490.76, 12.34, 0.1085, 0.99, 1.023, 1.026, 3, 0],
		[8, 12749.99, -7493.02, 12.39, 0.0898, 0.971, 1.039, 1.038, 3, 0], [8, 12736.15, -7494.86, 12.34, 0.0783, 0.99, 1.008, 1.038, 3, 0], [30, 12768.93, -7504.2, 12.4, -1.4848, 0.95, 1, 1, 1, 0], [30, 12769.18, -7501.36, 12.4, -1.4848, 0.95, 1, 1, 1, 0],
		[30, 12754.55, -7503.27, 12.43, 0.0565, 0.8, 1, 1.04, 1, 0], [30, 12756.94, -7503.41, 12.43, 0.0565, 0.8, 1, 1.04, 1, 0], [30, 12739.68, -7516.93, 12.23, -1.4923, 0.989, 1, 0.58, 1, 0], [30, 12739.91, -7513.98, 12.23, -1.4923, 0.989, 1, 0.58, 1, 0],
		[30, 12740.14, -7511.02, 12.23, -1.4923, 0.989, 1, 0.58, 1, 0], [30, 12727.27, -7505.23, 12.38, 0.0907, 0.817, 1, 1.1, 4, 0], [30, 12729.71, -7505.45, 12.38, 0.0907, 0.817, 1, 1.1, 4, 0], [8, 12722.25, -7493.59, 12.42, 0.1364, 1, 1.008, 0.936, 5, 0],
		[6, 12734.73, -7463.36, 12.32, -1.2708, 1.115, 0.977, 0.936, 5, 0], [8, 12738.42, -7449.02, 12.33, -1.3149, 1.078, 1.023, 0.974, 5, 1], [8, 12758.03, -7460.37, 12.33, -2.8491, 0.941, 1.008, 0.962, 5, 1], [30, 12750.85, -7457.96, 12.34, -2.906, 0.8, 1, 1, 5, 1],
		[30, 12748.52, -7457.4, 12.34, -2.906, 0.8, 1, 1, 5, 1], [8, 12789.51, -7445.62, 12.35, 2.3626, 1.059, 0.946, 1.103, 8, 0], [13, 12797.16, -7437.86, 12.3, 0.7939, 1.078, 0.92, 1.175, 2, 0], [9, 12777.31, -7490.59, 12.44, 0.1192, 1.25, 1, 0.811, 3, 0],
		[9, 12789.23, -7492.02, 12.44, 0.1192, 1.25, 1, 0.811, 3, 0], [43, 12774.22, -7486.54, 12.44, 0.1192, 1.225, 1, 0.65, 3, 0], [43, 12779.08, -7487.13, 12.44, 0.1192, 1.225, 1, 0.65, 3, 0], [33, 12787.66, -7495.86, 12.44, 0.1192, 3.55, 1, 0.667, 3, 0],
		[30, 12632.15, -7374.88, 12.51, -2.9822, 0.942, 1, 1.14, 5, 0], [30, 12629.36, -7374.43, 12.51, -2.9822, 0.942, 1, 1.14, 5, 0], [30, 12626.57, -7373.98, 12.51, -2.9822, 0.942, 1, 1.14, 5, 0], [30, 12623.78, -7373.53, 12.51, -2.9822, 0.942, 1, 1.14, 5, 0],
		[30, 12620.99, -7373.08, 12.51, -2.9822, 0.942, 1, 1.14, 5, 0], [30, 12618.2, -7372.64, 12.51, -2.9822, 0.942, 1, 1.14, 5, 0], [30, 12615.41, -7372.19, 12.51, -2.9822, 0.942, 1, 1.14, 5, 0], [30, 12612.62, -7371.74, 12.51, -2.9822, 0.942, 1, 1.14, 5, 0],
		[7, 12607.22, -7331.8, 12.24, 0.2596, 1.008, 0.977, 0.987, 3, 0], [30, 12613.53, -7361.38, 12.29, -1.3447, 1.122, 1, 0.94, 5, 1], [30, 12614.28, -7358.09, 12.29, -1.3447, 1.122, 1, 0.94, 5, 1], [30, 12615.04, -7354.81, 12.29, -1.3447, 1.122, 1, 0.94, 5, 1],
		[30, 12655.48, -7375.59, 12.44, 0.2194, 0.947, 1, 1.08, 5, 0], [30, 12658.25, -7376.21, 12.44, 0.2194, 0.947, 1, 1.08, 5, 0], [30, 12661.02, -7376.83, 12.44, 0.2194, 0.947, 1, 1.08, 5, 0], [30, 12663.79, -7377.45, 12.44, 0.2194, 0.947, 1, 1.08, 5, 0],
		[30, 12666.56, -7378.07, 12.44, 0.2194, 0.947, 1, 1.08, 5, 0], [18, 12657.09, -7389.22, 12.49, -1.3038, 1.1, 0.92, 1.039, 8, 0], [19, 12665.98, -7391.48, 12.49, -1.3176, 0.987, 0.92, 1, 8, 0], [17, 12674.5, -7395.46, 12.43, -1.3604, 1.106, 0.92, 0.953, 5, 0],
		[18, 12683.45, -7397.1, 12.38, -1.303, 1.055, 0.92, 0.987, 5, 0], [18, 12693.08, -7408.5, 12.44, 1.8198, 1.1, 0.92, 1.105, 5, 1], [9, 12684.82, -7433.79, 12.27, -1.2847, 1.016, 1, 1.027, 4, 1], [9, 12687.57, -7424.44, 12.27, -1.2847, 1.016, 1, 1.027, 4, 1],
		[6, 12714.43, -7426.75, 12.4, 1.8348, 1.177, 0.977, 0.936, 4, 0], [9, 12711.02, -7438.82, 12.33, 1.8477, 1.016, 1.015, 0.919, 4, 0], [9, 12708.36, -7448.2, 12.33, 1.8477, 1.016, 1.015, 0.919, 4, 0], [30, 12689.37, -7456.85, 12.26, -2.8657, 0.938, 1, 1.26, 1, 0],
		[30, 12686.66, -7456.08, 12.26, -2.8657, 0.938, 1, 1.26, 1, 0], [30, 12683.95, -7455.31, 12.26, -2.8657, 0.938, 1, 1.26, 1, 0], [30, 12681.25, -7454.55, 12.26, -2.8657, 0.938, 1, 1.26, 1, 0], [30, 12678.54, -7453.78, 12.26, -2.8657, 0.938, 1, 1.26, 1, 0],
		[30, 12675.84, -7453.01, 12.26, -2.8657, 0.938, 1, 1.26, 1, 0], [30, 12673.13, -7452.25, 12.26, -2.8657, 0.938, 1, 1.26, 1, 0], [30, 12670.42, -7451.48, 12.26, -2.8657, 0.938, 1, 1.26, 1, 0], [30, 12693.55, -7444.1, 12.32, -2.8873, 0.975, 1, 0.98, 1, 0],
		[30, 12690.72, -7443.37, 12.32, -2.8873, 0.975, 1, 0.98, 1, 0], [30, 12687.88, -7442.63, 12.32, -2.8873, 0.975, 1, 0.98, 1, 0], [30, 12685.05, -7441.89, 12.32, -2.8873, 0.975, 1, 0.98, 1, 0], [30, 12682.22, -7441.16, 12.32, -2.8873, 0.975, 1, 0.98, 1, 0],
		[30, 12679.39, -7440.42, 12.32, -2.8873, 0.975, 1, 0.98, 1, 0], [30, 12676.56, -7439.69, 12.32, -2.8873, 0.975, 1, 0.98, 1, 0], [30, 12673.73, -7438.95, 12.32, -2.8873, 0.975, 1, 0.98, 1, 0], [8, 12665.69, -7437.75, 12.24, 0.2268, 1.039, 1.008, 0.987, 8, 0],
		[8, 12653.48, -7434.81, 12.26, 0.2145, 1.01, 1.008, 1.026, 8, 0], [8, 12641.16, -7432.84, 12.3, 0.2316, 1.059, 0.977, 1.013, 5, 0], [8, 12629.13, -7429.97, 12.34, 0.2474, 0.99, 1.023, 0.974, 5, 0], [8, 12605.39, -7423.51, 12.3, 0.2196, 1.108, 0.992, 0.974, 5, 1],
		[14, 12616.99, -7427.06, 12.27, -1.2962, 0.925, 0.929, 0.909, 5, 0], [32, 12614.55, -7432.24, 12.27, -1.2962, 0.975, 1, 0.767, 5, 0], [8, 12751.52, -7437.63, 12.3, -1.3102, 1.059, 0.992, 1.051, 5, 1], [8, 12757.32, -7424.94, 12.27, -1.2663, 1.078, 0.992, 0.949, 4, 0],
		[12, 12967.27, -7020.5, 10.9, 0.8247, 1.067, 0.92, 0.769, 8, 0], [32, 12973.99, -7020.69, 10.9, 0.8247, 1.525, 1, 1.2, 8, 0], [32, 12962.34, -7021.72, 10.9, 0.8247, 1.55, 1, 0.967, 8, 0], [17, 12989.64, -7041.85, 10.9, 0.963, 1.117, 0.933, 1.244, 3, 0],
		[32, 12985.32, -7034.68, 10.9, 0.963, 1.55, 1, 2.133, 3, 0], [32, 12985.27, -7046.96, 10.9, 0.963, 1.175, 1, 0.767, 3, 0], [11, 12952.9, -7007.76, 10.89, 1.2237, 1.086, 0.92, 0.962, 5, 0], [43, 12956.54, -7004.43, 10.89, 1.2237, 0.875, 1, 0.8, 5, 0],
		[32, 12946.62, -7004.93, 10.89, 1.2237, 1.075, 1, 0.8, 5, 0], [30, 12999.38, -7015.3, 10.63, 2.5608, 0.856, 1, 0.62, 4, 3], [30, 12997.23, -7016.71, 10.63, 2.5608, 0.856, 1, 0.62, 4, 3], [30, 12995.09, -7018.12, 10.63, 2.5608, 0.856, 1, 0.62, 4, 3],
		[30, 12990.62, -7086.42, 11.21, -1.6631, 0.883, 1, 1.06, 5, 3], [30, 12990.38, -7083.79, 11.21, -1.6631, 0.883, 1, 1.06, 5, 3], [24, 12954.32, -7169.1, 12.34, -0.6947, 1.116, 0.97, 1.283, 5, 0], [24, 12963.57, -7161.39, 12.34, -0.6947, 1.116, 0.97, 1.283, 5, 0],
		[50, 12958.95, -7165.24, 12.34, -0.6947, 1, 0.97, 1.283, 5, 0], [18, 12970.15, -7152.64, 12.02, 0.8577, 0.882, 1.064, 0.763, 0, 0], [24, 12976.96, -7145, 11.94, 0.0526, 0.892, 1.015, 1.011, 5, 0], [24, 12986.58, -7145.5, 11.94, 0.0526, 0.892, 1.015, 1.011, 5, 0],
		[24, 12996.2, -7146.01, 11.94, 0.0526, 0.892, 1.015, 1.011, 5, 0], [24, 12985.81, -7232.56, 12.27, -0.0526, 0.995, 0.985, 1.043, 5, 1], [24, 12996.55, -7232, 12.27, -0.0526, 0.995, 0.985, 1.043, 5, 1], [43, 12999.4, -7225.69, 12.27, -0.0526, 1.1, 1, 1.35, 5, 1],
		[32, 13004.35, -7227.53, 12.27, -0.0526, 1.325, 1, 2.3, 5, 1], [33, 12993.72, -7237.8, 12.27, -0.0526, 4.3, 1, 0.567, 5, 1], [30, 12996.89, -7118.05, 11.56, -1.6458, 1.117, 1, 1.16, 1, 0], [30, 12996.63, -7114.71, 11.56, -1.6458, 1.117, 1, 1.16, 1, 0],
		[30, 12996.38, -7111.37, 11.56, -1.6458, 1.117, 1, 1.16, 1, 0], [30, 12996.13, -7108.03, 11.56, -1.6458, 1.117, 1, 1.16, 1, 0], [24, 12985.48, -7189.7, 12.54, 2.4541, 1.093, 0.955, 0.989, 5, 0], [24, 12976.36, -7197.18, 12.54, 2.4541, 1.093, 0.955, 0.989, 5, 0],
		[24, 12967.24, -7204.67, 12.54, 2.4541, 1.093, 0.955, 0.989, 5, 0], [50, 12976.36, -7197.18, 12.54, 2.4541, 1, 0.955, 0.989, 5, 0], [33, 12980.56, -7185.52, 12.54, 2.4541, 3.525, 1, 1.2, 5, 0], [32, 12964.03, -7199.03, 12.54, 2.4541, 0.9, 1, 1.233, 5, 0],
		[16, 12974.89, -7373.41, 12.44, 0.7388, 1.038, 0.92, 0.84, 5, 0], [44, 12975.34, -7367.12, 12.44, 0.7388, 0.843, 0.9, 0.75, 5, 0], [18, 12988.23, -7358.24, 12.51, 0.732, 0.836, 1.128, 0.921, 2, 3], [32, 12791.84, -7046.34, 12, 2.3519, 5.775, 1, 1.5, 6, 2],
		[24, 12791, -7057.34, 12, -2.3605, 0.907, 0.88, 0.685, 6, 2], [24, 12801.06, -7044.57, 12, 2.3519, 0.704, 0.88, 0.663, 6, 2], [33, 12792.42, -7041.36, 12, 2.3519, 3.8, 1, 0.567, 6, 2], [31, 12952.15, -7301.23, 12.34, 0.2154, 0.66, 1, 0.639, 4, 3],
		[31, 12922.83, -7270.1, 12.34, 2.4789, 1.04, 1, 0.583, 4, 3], [19, 12933.08, -7207.24, 12.44, 1.2615, 1.36, 0.92, 0.618, 2, 3], [44, 12937.77, -7212.05, 12.44, 1.2615, 1.2, 0.9, 0.65, 2, 3], [32, 12926.02, -7203.2, 12.44, 1.2615, 1.5, 1, 2.1, 2, 3],
		[32, 12930.78, -7214.65, 12.44, 1.2615, 1.875, 1, 1.4, 2, 3], [30, 12875.22, -7196.62, 12.11, -2.2714, 0.908, 1, 1, 5, 4], [30, 12873.46, -7194.54, 12.11, -2.2714, 0.908, 1, 1, 5, 4], [30, 12871.7, -7192.46, 12.11, -2.2714, 0.908, 1, 1, 5, 4],
		[30, 12869.95, -7190.37, 12.11, -2.2714, 0.908, 1, 1, 5, 4], [3, 12888.24, -7233.51, 12.41, -1.2966, 0.964, 0.971, 0.959, 6, 0], [44, 12880.46, -7244.72, 12.41, -1.2966, 0.929, 1, 0.9, 6, 0], [49, 12889.13, -7230.33, 12.41, -1.2966, 1, 0.971, 0.959, 6, 0],
		[32, 12898.35, -7216.2, 12.41, -1.2966, 1.325, 1, 1.333, 6, 0], [33, 12896.67, -7227.52, 12.41, -1.2966, 0.6, 1, 1.967, 6, 0], [31, 12906.84, -7270.47, 12.34, -2.2058, 0.94, 1, 0.528, 5, 0], [1, 12854.46, -7268.28, 12.5, -0.66, 1.07, 1, 0.892, 5, 0],
		[33, 12857.33, -7272.39, 12.5, -0.66, 2.85, 1, 1.133, 5, 0], [0, 12923.29, -7364.62, 12.31, 2.5614, 1.06, 1.029, 1.027, 5, 5], [32, 12912.95, -7365.54, 12.31, 2.5614, 1.025, 1, 2.2, 5, 5], [2, 12929.37, -7285.73, 12.34, -2.2318, 1.056, 1.014, 1.068, 5, 5],
		[33, 12940.89, -7292.22, 12.34, -2.2318, 2.275, 1, 0.767, 5, 5], [32, 12930.97, -7276.06, 12.34, -2.2318, 0.8, 1, 2.167, 5, 5], [33, 12940.87, -7296.36, 12.34, -2.2318, 0.65, 1, 0.933, 5, 5], [17, 12954.32, -7249.26, 12.36, 1.2326, 0.766, 0.92, 1.779, 0, 0],
		[32, 12950.35, -7237.83, 12.36, 1.2326, 1.9, 1, 3.133, 0, 0], [32, 12953.15, -7243.36, 12.36, 1.2326, 1.175, 1, 1.733, 0, 0], [18, 12964.44, -7115.83, 11.64, 2.4321, 1.182, 0.92, 1.026, 5, 0], [32, 12959.04, -7114.07, 11.64, 2.4321, 1.775, 1, 0.633, 5, 0],
		[32, 12959.29, -7111.22, 11.64, 2.4321, 0.75, 1, 0.7, 5, 0], [15, 12942.46, -7225.97, 12.51, 1.2161, 0.939, 1.012, 1.01, 2, 3], [31, 12870.55, -7268.54, 12.45, -2.2083, 0.66, 1, 0.806, 4, 3], [0, 12889.81, -7369.45, 12.29, -2.1825, 1.224, 0.986, 1.014, 5, 0],
		[32, 12892.38, -7363.19, 12.29, -2.1825, 2.225, 1, 1.3, 5, 0], [15, 12961.64, -7260.63, 12.33, 1.1991, 1.242, 0.965, 1.01, 2, 3], [32, 12951.84, -7257.1, 12.33, 1.1991, 0.925, 1, 1.867, 2, 3], [33, 12962.6, -7270.24, 12.33, 1.1991, 0.55, 1, 1.967, 2, 3],
		[32, 12956.4, -7263.42, 12.33, 1.1991, 1.55, 1, 0.567, 2, 3], [31, 12945.55, -7338.36, 12.1, 0.9828, 1.02, 1, 0.556, 5, 4], [16, 12950.98, -7126.25, 11.82, 2.4362, 0.992, 0.933, 1.26, 0, 0], [2, 12944.13, -7348.06, 12.09, 2.5432, 1.082, 1.029, 1.027, 5, 6],
		[32, 12958.61, -7341.16, 12.09, 2.5432, 0.675, 1, 1.567, 5, 6], [33, 12929.09, -7353.42, 12.09, 2.5432, 0.475, 1, 2.033, 5, 6], [1, 12880.62, -7353.17, 12.27, -2.1316, 0.955, 1, 0.811, 5, 5], [44, 12879.45, -7358.83, 12.27, -2.1316, 1.007, 1, 1, 5, 5],
		[44, 12875.7, -7352.86, 12.27, -2.1316, 1.007, 1, 1, 5, 5], [32, 12880.12, -7343.92, 12.27, -2.1316, 0.75, 1, 1, 5, 5], [33, 12888.86, -7358.21, 12.27, -2.1316, 0.475, 1, 0.867, 5, 5], [30, 12924.69, -7138.48, 12.09, 2.4545, 0.833, 1, 0.92, 1, 0],
		[30, 12922.76, -7140.06, 12.09, 2.4545, 0.833, 1, 0.92, 1, 0], [30, 12897.11, -7258.91, 12.54, 0.6999, 1.333, 1, 0.82, 1, 0], [30, 12939.11, -7125.55, 11.84, 2.4228, 0.883, 1, 0.96, 1, 0], [30, 12937.12, -7127.3, 11.84, 2.4228, 0.883, 1, 0.96, 1, 0],
		[31, 12934.73, -7344.23, 12.29, 0.9865, 1.46, 1, 0.5, 4, 0], [15, 12972, -7278.62, 12.26, 1.2327, 1.023, 1.012, 1.09, 2, 3], [31, 12930.6, -7221.4, 12.44, -0.3416, 0.94, 1, 0.833, 4, 3], [16, 12912.72, -7167.97, 12.27, 1.7449, 1.03, 0.933, 0.94, 2, 3],
		[32, 12908.14, -7162.55, 12.27, 1.7449, 1.125, 1, 0.5, 2, 3], [31, 12945.51, -7300.31, 12.34, 0.0831, 1.2, 1, 0.806, 5, 4], [0, 12929.13, -7309.87, 12.34, -0.614, 1.104, 0.986, 0.986, 7, 0], [32, 12929.15, -7318.05, 12.34, -0.614, 0.75, 1, 2.033, 7, 0],
		[33, 12938.43, -7311.08, 12.34, -0.614, 0.55, 1, 1.8, 7, 0], [15, 12963.89, -7095.29, 11.59, 1.309, 1.189, 0.92, 1.14, 5, 0], [44, 12968.93, -7089.54, 11.59, 1.309, 1.029, 0.9, 0.65, 5, 0], [45, 12971.84, -7099.82, 11.59, 1.309, 1, 0.94, 1, 5, 0],
		[32, 12968.3, -7104.2, 11.59, 1.309, 0.95, 1, 3.5, 5, 0], [32, 12954.44, -7094.2, 11.59, 1.309, 0.775, 1, 2.1, 5, 0], [16, 12922.35, -7152.21, 12.16, 2.442, 1, 0.92, 1.06, 4, 0], [30, 12848.82, -7301.85, 12.49, -0.5907, 1.133, 1, 0.44, 1, 0],
		[30, 12851.64, -7299.96, 12.49, -0.5907, 1.133, 1, 0.44, 1, 0], [30, 12854.46, -7298.06, 12.49, -0.5907, 1.133, 1, 0.44, 1, 0], [0, 12870.03, -7256.32, 12.37, -0.6701, 0.985, 0.957, 0.946, 6, 7], [45, 12871.54, -7249.38, 12.37, -0.6701, 1, 1, 1.25, 6, 7],
		[45, 12862.64, -7256.69, 12.37, -0.6701, 1, 1, 1, 6, 7], [33, 12874.55, -7249.8, 12.37, -0.6701, 0.5, 1, 2.133, 6, 7], [33, 12866.27, -7263.83, 12.37, -0.6701, 0.4, 1, 1.7, 6, 7], [0, 12851.67, -7313.08, 12.26, -2.1462, 0.985, 0.957, 0.986, 6, 0],
		[30, 12874.14, -7342.26, 11.99, -0.5786, 0.987, 1, 1.02, 1, 0], [30, 12876.62, -7340.64, 11.99, -0.5786, 0.987, 1, 1.02, 1, 0], [30, 12879.1, -7339.02, 11.99, -0.5786, 0.987, 1, 1.02, 1, 0], [30, 12881.58, -7337.4, 11.99, -0.5786, 0.987, 1, 1.02, 1, 0],
		[30, 12884.06, -7335.78, 11.99, -0.5786, 0.987, 1, 1.02, 1, 0], [0, 12840.65, -7296.45, 12.27, -2.1508, 1.037, 0.92, 0.919, 7, 0], [0, 12966.92, -7334.33, 12.04, 2.5595, 1.045, 1.014, 1.027, 5, 6], [32, 12972.84, -7324.86, 12.04, 2.5595, 1.575, 1, 1.967, 5, 6],
		[32, 12966.26, -7328.6, 12.04, 2.5595, 1.1, 1, 0.9, 5, 6], [3, 12904.61, -7322, 12.37, -0.6484, 1.096, 1.014, 1.162, 6, 6], [32, 12899.52, -7335.89, 12.37, -0.6484, 1.05, 1, 2.467, 6, 6], [33, 12914.85, -7323.59, 12.37, -0.6484, 0.625, 1, 2.1, 6, 6],
		[33, 12901.27, -7332.99, 12.37, -0.6484, 0.525, 1, 1.633, 6, 6], [31, 12897.63, -7277.58, 12.34, 0.9505, 0.84, 1, 0.583, 5, 0], [31, 12895.66, -7204.53, 12.36, -0.6999, 1, 1, 0.556, 5, 0], [31, 12898.1, -7207.18, 12.34, -0.6898, 0.9, 1, 0.667, 5, 0],
		[17, 12983.13, -7314.08, 12.24, 1.813, 0.766, 0.92, 1.593, 0, 0], [33, 12986.1, -7309.77, 12.24, 1.813, 0.65, 1, 2.533, 0, 0], [32, 12985.99, -7320.4, 12.24, 1.813, 0.925, 1, 1.633, 0, 0], [32, 12976.09, -7310.23, 12.24, 1.813, 1.075, 1, 0.6, 0, 0],
		[31, 12928.03, -7356.23, 12.05, -2.1645, 0.96, 1, 0.417, 1, 0], [19, 12885.92, -7179, 12.27, -0.7182, 0.98, 1, 1.039, 4, 0], [31, 12942.5, -7309.5, 12.34, -2.2008, 1.2, 1, 0.778, 4, 0], [30, 12957.43, -7274.48, 12.21, -1.9179, 0.833, 1, 1, 4, 3],
		[30, 12956.57, -7272.12, 12.21, -1.9179, 0.833, 1, 1, 4, 3], [31, 12945.01, -7303.81, 12.32, 0.1326, 1.22, 1, 0.889, 4, 3], [30, 12910.05, -7150.97, 12.14, 2.3984, 0.817, 1, 0.98, 5, 4], [30, 12908.25, -7152.63, 12.14, 2.3984, 0.817, 1, 0.98, 5, 4],
		[31, 12936.34, -7236.14, 12.26, -0.3356, 0.9, 1, 0.722, 5, 0], [16, 12937.16, -7139.79, 12.03, 2.4407, 0.939, 0.933, 0.92, 0, 0], [32, 12932.56, -7136.21, 12.03, 2.4407, 0.75, 1, 0.733, 0, 0], [30, 12869.92, -7315.33, 12.12, 2.4981, 1, 1, 0.98, 5, 0],
		[30, 12867.52, -7317.13, 12.12, 2.4981, 1, 1, 0.98, 5, 0], [30, 12865.12, -7318.93, 12.12, 2.4981, 1, 1, 0.98, 5, 0], [30, 12862.72, -7320.73, 12.12, 2.4981, 1, 1, 0.98, 5, 0], [30, 12860.32, -7322.53, 12.12, 2.4981, 1, 1, 0.98, 5, 0],
		[16, 12862.7, -7181.69, 12.15, -2.2947, 1.129, 1, 0.74, 8, 0], [32, 12864.14, -7175.47, 12.15, -2.2947, 1.875, 1, 1, 8, 0], [16, 12922.14, -7187.66, 12.44, 1.2231, 1.197, 0.92, 1.04, 5, 0], [32, 12917.09, -7191.04, 12.44, 1.2231, 1.375, 1, 0.467, 5, 0],
		[30, 12837.77, -7280.64, 12.24, -0.6644, 0.883, 1, 1, 4, 0], [30, 12839.86, -7279, 12.24, -0.6644, 0.883, 1, 1, 4, 0], [30, 12841.94, -7277.37, 12.24, -0.6644, 0.883, 1, 1, 4, 0], [30, 12844.03, -7275.74, 12.24, -0.6644, 0.883, 1, 1, 4, 0],
		[0, 12906.08, -7279.61, 12.34, 2.4549, 1.075, 1, 0.959, 5, 0], [0, 12885.96, -7204.79, 12.5, -2.3162, 1.022, 0.957, 0.946, 7, 0], [32, 12890.51, -7201.54, 12.5, -2.3162, 2.075, 1, 1.367, 7, 0], [30, 12880.04, -7198.75, 12.5, -2.3162, 1.067, 1, 0.9, 7, 0],
		[32, 12894.08, -7200.9, 12.5, -2.3162, 1.15, 1, 0.667, 7, 0], [3, 12887.61, -7299.36, 12.43, 2.5004, 1.027, 0.986, 1, 6, 6], [33, 12880.35, -7298.67, 12.43, 2.5004, 2.7, 1, 0.8, 6, 6], [32, 12890.66, -7290.91, 12.43, 2.5004, 1.95, 1, 0.833, 6, 6],
		[32, 12876.81, -7298.69, 12.43, 2.5004, 1.275, 1, 0.6, 6, 6], [31, 12864.94, -7296.07, 12.5, -2.2143, 0.8, 1, 1.083, 5, 0], [17, 12981.08, -7296.97, 12.33, 1.2776, 0.766, 0.92, 1.198, 0, 3], [32, 12984.99, -7301.59, 12.33, 1.2776, 0.975, 1, 1.833, 0, 3],
		[33, 12980.47, -7291.99, 12.33, 1.2776, 0.675, 1, 1.867, 0, 3], [8, 12761.15, -7345.82, 12.63, -0.389, 1.039, 1.147, 1.15, 5, 1], [33, 12763.63, -7351.88, 12.63, -0.389, 2.65, 1, 1.377, 5, 1], [33, 12755.74, -7349.89, 12.63, -0.389, 0.625, 1, 1.6, 5, 1],
		[31, 12713.77, -7287.83, 12.33, -0.1927, 0.82, 1, 0.778, 1, 0], [31, 12758.71, -7290.75, 12.64, 3.0677, 1.08, 1, 0.694, 4, 0], [6, 12751.37, -7303.01, 12.5, -1.6586, 1.223, 0.961, 1.115, 5, 0], [30, 12776.86, -7288.42, 12.54, -2.1412, 1.05, 1, 0.88, 5, 1],
		[30, 12775.16, -7285.77, 12.54, -2.1412, 1.05, 1, 0.88, 5, 1], [30, 12808.94, -7345.13, 12.62, 2.5076, 0.933, 1, 0.88, 5, 0], [30, 12806.69, -7346.79, 12.62, 2.5076, 0.933, 1, 0.88, 5, 0], [30, 12804.43, -7348.44, 12.62, 2.5076, 0.933, 1, 0.88, 5, 0],
		[19, 12852.6, -7411.64, 12.39, -2.202, 1.233, 0.92, 0.855, 4, 0], [32, 12845.3, -7403.85, 12.39, -2.202, 0.675, 1, 1.233, 4, 0], [35, 12749.33, -7282.84, 12.64, -1.6791, 1.069, 0.977, 1.231, 8, 0], [45, 12743.14, -7277.73, 12.64, -1.6791, 1, 1, 1, 8, 0],
		[30, 12749.52, -7274.42, 12.64, -1.6791, 0.933, 1, 1.48, 8, 0], [33, 12755.39, -7279.82, 12.64, -1.6791, 0.6, 1, 1.033, 8, 0], [38, 12754.17, -7328.88, 12.57, -1.6668, 1, 1.029, 1, 8, 0], [33, 12760.72, -7331.22, 12.64, -1.6668, 3.3, 1, 1.233, 8, 0],
		[30, 12753.54, -7317.69, 12.12, -1.6668, 0.9, 1, 1.56, 8, 0], [30, 12843.14, -7426.93, 12.02, 2.416, 0.911, 1, 1.1, 4, 0], [30, 12841.09, -7428.74, 12.02, 2.416, 0.911, 1, 1.1, 4, 0], [30, 12839.05, -7430.56, 12.02, 2.416, 0.911, 1, 1.1, 4, 0],
		[16, 12833.36, -7421.77, 11.92, -2.2981, 1.015, 1.16, 0.65, 8, 4], [32, 12835.33, -7414.2, 11.92, -2.2981, 1.125, 1, 2.167, 8, 4], [9, 12776.6, -7314.86, 12.7, -0.6464, 1.141, 1.031, 1.15, 5, 0], [9, 12785.34, -7308.26, 12.7, -0.6464, 1.141, 1.031, 1.15, 5, 0],
		[43, 12770.92, -7312.94, 12.7, -0.6464, 1.05, 1, 0.7, 5, 0], [43, 12774.27, -7310.41, 12.7, -0.6464, 1.05, 1, 0.7, 5, 0], [8, 12782.45, -7323.4, 12.7, 2.4952, 0.961, 1.039, 0.795, 5, 0], [33, 12784.43, -7316.15, 12.7, -0.6464, 5.475, 1, 0.997, 5, 0],
		[32, 12776.87, -7327.05, 12.7, -0.6464, 0.875, 1, 1.233, 5, 0], [31, 12805.51, -7341.5, 12.7, 2.4693, 1.26, 1, 0.833, 1, 0], [1, 12804.94, -7272.29, 12.44, 2.4877, 0.985, 1, 1.027, 5, 6], [43, 12803.62, -7279.1, 12.44, 2.4877, 0.8, 1, 0.8, 5, 6],
		[33, 12801.52, -7268.23, 12.44, 2.4877, 3.075, 1, 1, 5, 6], [31, 12863.31, -7227.02, 12.25, 0.923, 0.94, 1, 0.694, 4, 0], [34, 12806.24, -7295.35, 12.47, 0.9899, 1.014, 1.014, 0.946, 6, 5], [31, 12799.21, -7283.76, 12.34, 0.0997, 1, 1, 0.667, 4, 3],
		[30, 12840.48, -7189.9, 12.22, 0.871, 1.017, 1, 0.96, 5, 3], [30, 12842.45, -7192.23, 12.22, 0.871, 1.017, 1, 0.96, 5, 3], [30, 12844.41, -7194.56, 12.22, 0.871, 1.017, 1, 0.96, 5, 3], [30, 12846.38, -7196.89, 12.22, 0.871, 1.017, 1, 0.96, 5, 3],
		[30, 12848.34, -7199.23, 12.22, 0.871, 1.017, 1, 0.96, 5, 3], [30, 12850.3, -7201.56, 12.22, 0.871, 1.017, 1, 0.96, 5, 3], [30, 12852.27, -7203.89, 12.22, 0.871, 1.017, 1, 0.96, 5, 3], [30, 12854.23, -7206.23, 12.22, 0.871, 1.017, 1, 0.96, 5, 3],
		[30, 12856.2, -7208.56, 12.22, 0.871, 1.017, 1, 0.96, 5, 3], [30, 12858.16, -7210.89, 12.22, 0.871, 1.017, 1, 0.96, 5, 3], [0, 12854.82, -7232.73, 12.25, 2.482, 1.104, 0.986, 1.081, 5, 0], [33, 12855.44, -7223.33, 12.25, 2.482, 0.525, 1, 2.033, 5, 0],
		[46, 12845.43, -7234.82, 12.25, 2.482, 0.867, 1, 1.12, 5, 0], [31, 12825.77, -7362.23, 12.61, 0.8761, 0.78, 1, 0.667, 5, 4], [0, 12869.9, -7390.78, 12.18, 0.9849, 0.985, 1.043, 0.892, 5, 5], [2, 12842.77, -7353.48, 12.43, 0.9674, 1.037, 1.014, 0.932, 5, 7],
		[32, 12840.28, -7361.33, 12.43, 0.9674, 1.025, 1, 2.033, 5, 7], [31, 12871.73, -7399.54, 12.14, 2.5238, 0.92, 1, 0.472, 1, 0], [1, 12816.63, -7313.61, 12.64, 0.9908, 0.861, 0.986, 1.338, 6, 6], [44, 12818.48, -7305.76, 12.64, 0.9908, 0.886, 1, 0.9, 6, 6],
		[1, 12858.74, -7374.34, 12.31, 0.9653, 0.955, 0.971, 1.095, 6, 6], [32, 12847.9, -7372.12, 12.31, 0.9653, 0.85, 1, 2.4, 6, 6], [32, 12858.87, -7383.67, 12.31, 0.9653, 0.875, 1, 0.767, 6, 6], [31, 12857.77, -7389.75, 12.42, 2.5454, 0.68, 1, 0.667, 1, 0],
		[31, 12850.16, -7367.27, 12.31, 2.5703, 1, 1, 0.472, 1, 0], [30, 12808.6, -7249.28, 12.42, 2.4707, 0.889, 1, 1.22, 4, 3], [30, 12806.51, -7250.94, 12.42, 2.4707, 0.889, 1, 1.22, 4, 3], [30, 12804.42, -7252.6, 12.42, 2.4707, 0.889, 1, 1.22, 4, 3],
		[0, 12824.33, -7256.75, 12.35, 2.4871, 1.082, 0.971, 1, 5, 0], [32, 12818.23, -7255.13, 12.35, 2.4871, 1.8, 1, 0.867, 5, 0], [31, 12817.73, -7352.89, 12.64, 1.0584, 1.08, 1, 0.889, 5, 4], [31, 12861.95, -7385.16, 12.28, 2.5536, 1.02, 1, 0.444, 5, 4],
		[31, 12829.53, -7247.61, 12.27, -2.2707, 1, 1, 1.056, 5, 0], [30, 12839.25, -7378, 12.35, 0.963, 0.922, 1, 0.78, 5, 0], [30, 12840.83, -7380.27, 12.35, 0.963, 0.922, 1, 0.78, 5, 0], [30, 12842.41, -7382.54, 12.35, 0.963, 0.922, 1, 0.78, 5, 0],
		[0, 12839.19, -7243.24, 12.24, 2.4805, 1.194, 0.957, 1.054, 5, 0], [32, 12841.78, -7233.62, 12.24, 2.4805, 0.725, 1, 1.4, 5, 0], [32, 12837.09, -7238.1, 12.24, 2.4805, 0.9, 1, 0.967, 5, 0], [33, 12844.76, -7236.24, 12.24, 2.4805, 0.35, 1, 1.2, 5, 0],
		[31, 12873, -7402.36, 12.14, 2.5589, 1.06, 1, 0.806, 1, 0], [0, 12830.01, -7330.49, 12.48, 0.9986, 1.045, 1, 1.068, 5, 0], [33, 12831.54, -7339.14, 12.48, 0.9986, 0.55, 1, 1.9, 5, 0], [33, 12822, -7325.25, 12.48, 0.9986, 0.625, 1, 1.633, 5, 0],
		[39, 12894.33, -7076.82, 11.68, 2.4469, 1, 1, 1, 3, 4], [33, 12885.01, -7073.91, 11.68, 2.4469, 5.675, 1, 0.933, 3, 4], [33, 12908.62, -7066.47, 11.68, 2.4469, 0.525, 1, 3.733, 3, 4], [31, 12676.16, -7191.68, 12.45, -0.7309, 0.76, 1, 0.694, 5, 0],
		[0, 12715.2, -7197.34, 12.34, 0.8292, 1.104, 1.014, 1.027, 5, 3], [33, 12706.56, -7193.39, 12.34, 0.8292, 0.575, 1, 2, 5, 3], [33, 12719.23, -7205.45, 12.34, 0.8292, 0.65, 1, 0.867, 5, 3], [31, 12725.85, -7208.51, 12.3, -0.7069, 1.24, 1, 0.861, 1, 0],
		[0, 12701.81, -7183.71, 12.35, 0.817, 1, 0.986, 0.932, 6, 6], [32, 12699.6, -7187.78, 12.35, 0.817, 0.875, 1, 0.633, 6, 6], [31, 12693.23, -7179.06, 12.43, -0.7299, 1.02, 1, 0.556, 1, 0], [31, 12708.93, -7188.19, 12.24, -0.723, 0.92, 1, 0.583, 4, 3],
		[30, 12659.86, -7175.23, 12.18, -0.7727, 0.933, 1, 1.06, 5, 0], [30, 12661.87, -7173.28, 12.18, -0.7727, 0.933, 1, 1.06, 5, 0], [30, 12663.87, -7171.32, 12.18, -0.7727, 0.933, 1, 1.06, 5, 0], [30, 12665.88, -7169.37, 12.18, -0.7727, 0.933, 1, 1.06, 5, 0],
		[0, 12684.7, -7168.32, 12.41, 0.8067, 1.187, 1, 1.041, 5, 5], [32, 12677.05, -7162, 12.41, 0.8067, 0.95, 1, 1.067, 5, 5], [31, 12723.87, -7205.01, 12.34, -0.7062, 0.88, 1, 0.583, 1, 0], [31, 12691.02, -7176.18, 12.4, -0.6913, 0.74, 1, 0.611, 4, 3],
		[0, 12728.18, -7226.06, 12.44, 1.6024, 1.134, 0.92, 0.919, 7, 0], [33, 12723.95, -7234.73, 12.44, 1.6024, 0.6, 1, 1.9, 7, 0], [33, 12724.02, -7216.77, 12.44, 1.6024, 0.475, 1, 1.567, 7, 0], [12, 12601.99, -7222.32, 12.5, 0.0357, 0.885, 0.92, 1.372, 4, 3],
		[33, 12607.66, -7220.32, 12.5, 0.0357, 0.5, 1, 2.1, 4, 3], [0, 12621.99, -7215.51, 12.37, -0.7799, 0.948, 0.971, 0.932, 5, 0], [32, 12621.81, -7223.57, 12.37, -0.7799, 0.925, 1, 1.433, 5, 0], [4, 12643.44, -7194.27, 12.25, -0.756, 1.017, 0.986, 0.905, 6, 5],
		[30, 12619.3, -7238.42, 12.58, -1.7197, 0.983, 1, 1, 1, 0], [30, 12618.86, -7235.5, 12.58, -1.7197, 0.983, 1, 1, 1, 0], [30, 12612.84, -7233.6, 12.6, -1.6976, 1.156, 1, 0.54, 1, 0], [30, 12612.41, -7230.16, 12.6, -1.6976, 1.156, 1, 0.54, 1, 0],
		[30, 12611.97, -7226.72, 12.6, -1.6976, 1.156, 1, 0.54, 1, 0], [31, 12657.45, -7223.55, 12.64, -0.5145, 1.06, 1, 0.611, 1, 0], [1, 12652, -7132.56, 12.44, 0.8292, 0.881, 1.014, 1.014, 6, 6], [33, 12643.66, -7126.57, 12.44, 0.8292, 0.6, 1, 1.433, 6, 6],
		[33, 12657.58, -7140.95, 12.44, 0.8292, 0.55, 1, 1.467, 6, 6], [32, 12646.97, -7134.18, 12.44, 0.8292, 0.875, 1, 0.7, 6, 6], [30, 12620.07, -7173.41, 12.38, -2.1467, 1.022, 1, 0.58, 4, 0], [30, 12618.4, -7170.84, 12.38, -2.1467, 1.022, 1, 0.58, 4, 0],
		[30, 12616.73, -7168.26, 12.38, -2.1467, 1.022, 1, 0.58, 4, 0], [31, 12610.82, -7150, 12.54, 0.9978, 0.72, 1, 0.722, 4, 3], [31, 12618.2, -7177.97, 12.28, 1.0825, 0.7, 1, 0.778, 4, 3], [0, 12609.2, -7180.64, 12.26, 2.7347, 1, 0.943, 0.851, 5, 3],
		[0, 12636.7, -7115.59, 12.29, 0.8133, 0.94, 0.943, 0.892, 5, 3], [31, 12630.64, -7155.43, 12.37, -2.3127, 0.64, 1, 0.583, 5, 0], [30, 12647.98, -7151.55, 12.19, 2.3884, 0.908, 1, 0.92, 5, 0], [30, 12645.99, -7153.41, 12.19, 2.3884, 0.908, 1, 0.92, 5, 0],
		[30, 12644, -7155.28, 12.19, 2.3884, 0.908, 1, 0.92, 5, 0], [30, 12642.02, -7157.14, 12.19, 2.3884, 0.908, 1, 0.92, 5, 0], [30, 12632.5, -7135.17, 12.44, -0.7107, 1.156, 1, 0.74, 5, 0], [30, 12635.13, -7132.91, 12.44, -0.7107, 1.156, 1, 0.74, 5, 0],
		[30, 12637.76, -7130.64, 12.44, -0.7107, 1.156, 1, 0.74, 5, 0], [12, 12631.51, -7163.33, 12.33, 2.4011, 0.798, 0.92, 0.885, 4, 0], [12, 12625.38, -7168.93, 12.33, 2.4011, 0.798, 0.92, 0.885, 4, 0], [32, 12623.4, -7163.42, 12.33, 2.4011, 1.35, 1, 1.3, 4, 0],
		[33, 12620.24, -7167.53, 12.33, 2.4011, 0.65, 1, 0.7, 4, 0], [30, 12599.71, -7183.97, 12.25, -3.0703, 0.867, 1, 1.12, 1, 0], [30, 12597.11, -7183.78, 12.25, -3.0703, 0.867, 1, 1.12, 1, 0], [31, 12650.1, -7457.9, 12.33, 1.8462, 0.96, 1, 0.833, 1, 0],
		[6, 12593.41, -7451.31, 12.43, -2.8918, 1.154, 0.961, 0.91, 8, 0], [6, 12641.94, -7391.03, 12.52, -2.8867, 1.131, 1.023, 1.128, 8, 0], [33, 12645.93, -7386.23, 12.52, -2.8867, 2.35, 1, 0.833, 8, 0], [32, 12638.27, -7383.92, 12.52, -2.8867, 0.95, 1, 1.033, 8, 0],
		[30, 12690.82, -7472.17, 12.2, -2.8501, 0.867, 1, 1.02, 4, 0], [30, 12688.33, -7471.42, 12.2, -2.8501, 0.867, 1, 1.02, 4, 0], [8, 12668.24, -7470.17, 12.34, -2.9078, 1.049, 0.961, 1.372, 4, 0], [30, 12620.2, -7437.29, 12.19, 0.2544, 0.85, 1, 0.84, 5, 0],
		[30, 12622.67, -7437.93, 12.19, 0.2544, 0.85, 1, 0.84, 5, 0], [8, 12681.08, -7471.72, 12.34, -2.8918, 0.98, 0.992, 0.974, 4, 0], [32, 12682.06, -7466.86, 12.34, -2.8918, 1.325, 1, 0.767, 4, 0], [8, 12594.09, -7388.51, 12.34, -2.8633, 1.078, 0.992, 1.064, 5, 1],
		[30, 12586.79, -7387.67, 12.34, -2.8633, 1.167, 1, 1.18, 5, 1], [32, 12599.12, -7384.9, 12.34, -2.8633, 0.775, 1, 0.467, 5, 1], [30, 12639.66, -7454.94, 12.29, 0.2783, 0.817, 1, 1.02, 5, 0], [30, 12642.02, -7455.62, 12.29, 0.2783, 0.817, 1, 1.02, 5, 0],
		[6, 12623.69, -7393.6, 12.4, -2.8998, 1.185, 0.961, 1.103, 5, 1], [33, 12628.23, -7388.95, 12.4, -2.8998, 2.25, 1, 0.867, 5, 1], [31, 12605.35, -7445.36, 12.33, -2.9038, 0.6, 1, 0.917, 1, 0], [31, 12626.32, -7450.95, 12.34, -2.8633, 1.02, 1, 0.944, 1, 0],
		[8, 12581.16, -7443.62, 12.34, -1.8737, 0.98, 1.023, 1.026, 5, 0], [31, 12656.28, -7446.52, 12.24, -1.3455, 0.98, 1, 0.778, 1, 0], [8, 12580.51, -7429.67, 12.25, -1.3304, 1.029, 1.023, 1.038, 5, 0], [30, 12602.66, -7439.28, 12.28, -2.8319, 0.883, 1, 1.04, 4, 0],
		[30, 12600.13, -7438.47, 12.28, -2.8319, 0.883, 1, 1.04, 4, 0], [30, 12644.09, -7443.29, 12.23, 0.245, 0.883, 1, 1, 4, 0], [30, 12646.66, -7443.93, 12.23, 0.245, 0.883, 1, 1, 4, 0], [31, 12610.31, -7434.66, 12.33, -1.2813, 0.98, 1, 0.75, 5, 1],
		[30, 12632.18, -7440.52, 12.28, 0.245, 0.883, 1, 1, 5, 1], [30, 12634.75, -7441.16, 12.28, 0.245, 0.883, 1, 1, 5, 1], [6, 12702.6, -7466.09, 12.34, 1.8473, 1.177, 1.008, 1.064, 4, 0], [6, 12607.34, -7391.08, 12.44, -2.8642, 1.154, 0.992, 1.346, 5, 1],
		[8, 12655.27, -7467.54, 12.24, -2.8804, 1.02, 0.961, 0.897, 8, 0], [6, 12621.27, -7458.37, 12.27, -2.887, 1.154, 0.961, 0.91, 8, 0], [30, 12592.09, -7424.73, 12.24, 0.2544, 0.85, 1, 1.04, 1, 0], [30, 12594.55, -7425.38, 12.24, 0.2544, 0.85, 1, 1.04, 1, 0],
		[30, 12811.62, -7543.77, 10.85, -0.2296, 0.867, 1, 0.96, 1, 0], [30, 12814.15, -7543.18, 10.85, -0.2296, 0.867, 1, 0.96, 1, 0], [30, 12816.68, -7542.58, 10.85, -0.2296, 0.867, 1, 0.96, 1, 0], [6, 12641.09, -7463.73, 12.29, -2.8853, 1.154, 1.023, 0.962, 5, 0],
		[6, 12584.21, -7415.97, 12.18, -1.2809, 0.915, 0.977, 1.064, 5, 0], [32, 12590.18, -7414.51, 12.18, -1.2809, 1.425, 1, 0.767, 5, 0], [8, 12607.73, -7454.93, 12.34, -2.9035, 1.029, 1.023, 0.949, 5, 1], [31, 12615.99, -7447.98, 12.25, -2.8771, 1, 1, 1.056, 5, 0],
		[30, 12660.83, -7454.11, 12.23, -2.8737, 0.85, 1, 1.04, 1, 0], [30, 12658.37, -7453.43, 12.23, -2.8737, 0.85, 1, 1.04, 1, 0], [30, 12565.64, -7316.62, 12.49, 1.8329, 0.944, 1, 1, 1, 0], [30, 12564.91, -7319.35, 12.49, 1.8329, 0.944, 1, 1, 1, 0],
		[30, 12564.18, -7322.09, 12.49, 1.8329, 0.944, 1, 1, 1, 0], [30, 12560.17, -7329.68, 12.34, 1.8353, 0.783, 1, 0.98, 1, 0], [30, 12559.56, -7331.95, 12.34, 1.8353, 0.783, 1, 0.98, 1, 0], [31, 12532.06, -7333.68, 12.38, -2.8686, 1.02, 1, 0.806, 1, 0],
		[6, 12523.95, -7324.72, 12.45, -1.2998, 0.854, 0.93, 1.026, 8, 0], [43, 12519.73, -7319.35, 12.45, -1.2998, 0.75, 1, 1.5, 8, 0], [32, 12528.72, -7328.49, 12.45, -1.2998, 1.6, 1, 1.067, 8, 0], [30, 12555.2, -7350.19, 12.34, 1.8454, 1.217, 1, 1.08, 4, 0],
		[30, 12554.21, -7353.7, 12.34, 1.8454, 1.217, 1, 1.08, 4, 0], [10, 12546.97, -7309.25, 12.64, 0.2663, 1, 0.969, 1.041, 7, 0], [10, 12556.23, -7311.78, 12.64, 0.2663, 1, 0.969, 1.041, 7, 0], [32, 12548.75, -7314.71, 12.64, 0.2663, 1.175, 1, 0.633, 7, 0],
		[8, 12532.13, -7357.65, 12.33, -1.3215, 1.118, 0.977, 1.013, 5, 0], [32, 12537.11, -7360.62, 12.33, -1.3215, 1.125, 1, 1.067, 5, 0], [8, 12535.17, -7372.7, 12.38, -1.313, 1.118, 0.961, 1.026, 5, 0], [47, 12539.9, -7375.96, 12.38, -1.313, 1.275, 1, 0.933, 5, 0],
		[47, 12536.03, -7365.74, 12.38, -1.313, 0.6, 1, 1.433, 5, 0], [30, 12540.72, -7325.5, 12.3, 1.8447, 1.05, 1, 1.06, 5, 0], [30, 12539.87, -7328.53, 12.3, 1.8447, 1.05, 1, 1.06, 5, 0], [30, 12539.01, -7331.56, 12.3, 1.8447, 1.05, 1, 1.06, 5, 0],
		[30, 12538.16, -7334.6, 12.3, 1.8447, 1.05, 1, 1.06, 5, 0], [42, 12518.06, -7310.6, 12.49, -1.2852, 1.074, 1, 1.009, 8, 6], [47, 12520.27, -7313.9, 12.49, -1.2852, 0.55, 0.85, 1.767, 8, 6], [30, 12534.29, -7381.7, 12.34, -2.8135, 0.817, 1, 0.8, 1, 0],
		[30, 12531.97, -7380.91, 12.34, -2.8135, 0.817, 1, 0.8, 1, 0], [30, 12541.4, -7351.92, 12.28, -1.3075, 0.973, 1, 0.98, 1, 0], [30, 12542.16, -7349.1, 12.28, -1.3075, 0.973, 1, 0.98, 1, 0], [30, 12542.92, -7346.28, 12.28, -1.3075, 0.973, 1, 0.98, 1, 0],
		[30, 12543.68, -7343.46, 12.28, -1.3075, 0.973, 1, 0.98, 1, 0], [30, 12544.44, -7340.64, 12.28, -1.3075, 0.973, 1, 0.98, 1, 0], [37, 12537.53, -7388.84, 12.42, -1.3198, 0.787, 0.92, 1.1, 8, 0], [32, 12537.76, -7383.53, 12.42, -1.3198, 1.025, 1, 1.167, 8, 0],
		[33, 12540.89, -7385.42, 12.42, -1.3198, 0.5, 1, 1.167, 8, 0], [8, 12529.36, -7342.39, 12.34, -1.2831, 1.127, 1.008, 1.013, 5, 0], [45, 12525.69, -7336.82, 12.34, -1.2831, 1.318, 1, 1.437, 5, 0], [32, 12534.03, -7346.02, 12.34, -1.2831, 1.35, 1, 1.033, 5, 0],
		[10, 12524.85, -7302.79, 12.74, 0.2692, 1.052, 0.985, 1.108, 6, 0], [10, 12534.59, -7305.47, 12.74, 0.2692, 1.052, 0.985, 1.108, 6, 0], [41, 12518.38, -7300.12, 12.74, 0.2692, 1, 1, 1, 6, 0], [33, 12533.24, -7310.18, 12.74, 0.2692, 2.55, 1, 0.533, 6, 0],
		[48, 12539.47, -7306.82, 12.74, 1.84, 1, 1, 1, 6, 0], [0, 12466.48, -7295.45, 12.44, 0.3522, 0.925, 0.92, 1.149, 7, 0], [23, 12422.48, -7208.39, 12.73, 1.0596, 0.745, 1.013, 1.236, 3, 0], [45, 12427.74, -7206.93, 12.73, 1.0596, 1.273, 1, 1.062, 3, 0],
		[33, 12426.34, -7211.38, 12.73, 1.0596, 0.5, 1, 1.7, 3, 0], [23, 12413.95, -7198.9, 12.64, 1.0617, 0.766, 0.96, 1.306, 3, 0], [43, 12419.48, -7197.64, 12.64, 1.0617, 0.8, 1, 0.75, 3, 0], [33, 12417.5, -7202.19, 12.64, 1.0617, 0.5, 1, 2.133, 3, 0],
		[23, 12436.08, -7233.09, 12.69, 1.0256, 0.755, 1, 1.375, 3, 0], [30, 12434.93, -7228, 12.69, 1.0256, 0.933, 1, 1.32, 3, 0], [16, 12402.39, -7181.31, 12.69, 1.0526, 0.992, 1.111, 0.84, 6, 0], [19, 12486.2, -7324.54, 12.58, 2.9065, 1.147, 0.92, 0.632, 5, 3],
		[44, 12483.13, -7329.54, 12.58, 2.9065, 1.271, 0.9, 1.75, 5, 3], [30, 12446.75, -7272.57, 12.44, 1.0996, 0.9, 1, 1.16, 5, 0], [30, 12447.98, -7274.98, 12.44, 1.0996, 0.9, 1, 1.16, 5, 0], [25, 12491.98, -7308.68, 12.54, 1.3275, 1, 0.96, 1, 0, 0],
		[32, 12483.73, -7312.17, 12.54, 1.3275, 3.45, 1.05, 3.367, 0, 0], [30, 12464.39, -7332.85, 12.8, 1.4865, 1.2, 1, 0.94, 5, 0], [30, 12464.69, -7336.43, 12.8, 1.4865, 1.2, 1, 0.94, 5, 0], [23, 12430.41, -7222.64, 12.74, 1.0479, 0.777, 0.92, 1.319, 3, 0],
		[30, 12429.21, -7217.56, 12.74, 1.0479, 0.9, 1, 1.3, 3, 0], [32, 12425.8, -7226.86, 12.74, 1.0479, 1.15, 1, 0.9, 3, 0], [18, 12558.59, -7459.99, 12.53, 1.257, 1.091, 1.128, 0.711, 8, 0], [32, 12553.45, -7452.25, 12.53, 1.257, 1.475, 1, 2.067, 8, 0],
		[8, 12640.66, -7493.36, 12.24, 0.2637, 1.01, 0.992, 1, 4, 0], [8, 12680.91, -7498.6, 12.46, 0.1457, 1.039, 1.023, 0.936, 4, 0], [32, 12677.79, -7503.7, 12.46, 0.1457, 1.475, 1, 1.233, 4, 0], [30, 12590.08, -7478.96, 12.24, 1.8379, 1.089, 1, 1.08, 4, 0],
		[30, 12589.21, -7482.12, 12.24, 1.8379, 1.089, 1, 1.08, 4, 0], [30, 12588.35, -7485.27, 12.24, 1.8379, 1.089, 1, 1.08, 4, 0], [8, 12552.31, -7422.42, 12.28, 1.8004, 1.01, 1.008, 1.013, 5, 0], [32, 12548.4, -7418.73, 12.28, 1.8004, 0.825, 1, 0.467, 5, 0],
		[6, 12612.63, -7486.09, 12.31, 0.261, 1.162, 1.023, 1.128, 4, 0], [32, 12616.98, -7493.26, 12.31, 0.261, 0.75, 1, 0.933, 4, 0], [9, 12570.62, -7353.61, 12.4, 1.8446, 0.792, 1.015, 1.054, 5, 0], [9, 12568.56, -7360.92, 12.4, 1.8446, 0.792, 1.015, 1.054, 5, 0],
		[32, 12565.72, -7351.09, 12.4, 1.8446, 1.35, 1, 1, 5, 0], [32, 12563.66, -7361, 12.4, 1.8446, 1.2, 1, 0.533, 5, 0], [30, 12545.98, -7412.88, 12.23, -1.3063, 0.817, 1, 0.98, 5, 1], [30, 12546.62, -7410.52, 12.23, -1.3063, 0.817, 1, 0.98, 5, 1],
		[9, 12571.15, -7475.87, 12.41, 0.2742, 1.042, 1, 0.838, 5, 1], [9, 12580.78, -7478.58, 12.41, 0.2742, 1.042, 1, 0.838, 5, 1], [43, 12569.71, -7471.31, 12.41, 0.2742, 1.192, 1, 0.9, 5, 1], [43, 12574.3, -7472.6, 12.41, 0.2742, 1.192, 1, 0.9, 5, 1],
		[43, 12578.89, -7473.89, 12.41, 0.2742, 1.192, 1, 0.9, 5, 1], [8, 12695.32, -7498.67, 12.36, -1.4181, 1.059, 0.946, 1.141, 4, 0], [44, 12690.51, -7496.37, 12.36, -1.4181, 1.071, 1, 0.65, 4, 0], [33, 12692.27, -7504.68, 12.36, -1.4181, 0.5, 1, 1.033, 4, 0],
		[30, 12698.95, -7514.3, 12.44, -1.4262, 1.156, 1, 0.54, 5, 0], [30, 12699.45, -7510.87, 12.44, -1.4262, 1.156, 1, 0.54, 5, 0], [30, 12699.95, -7507.44, 12.44, -1.4262, 1.156, 1, 0.54, 5, 0], [31, 12618.14, -7500.36, 12.21, -1.2954, 0.96, 1, 0.75, 1, 0],
		[30, 12629.54, -7504.74, 12.22, 0.2838, 0.833, 1, 0.92, 1, 0], [30, 12631.94, -7505.44, 12.22, 0.2838, 0.833, 1, 0.92, 1, 0], [8, 12653.94, -7496.47, 12.25, 0.2537, 1.088, 0.961, 0.987, 4, 0], [33, 12650.6, -7501.8, 12.25, 0.2537, 0.625, 1, 1.433, 4, 0],
		[8, 12555.3, -7406.05, 12.37, 1.8019, 0.922, 1.008, 1.333, 8, 0], [33, 12561.16, -7401.42, 12.37, 1.8019, 0.575, 1, 1.767, 8, 0], [33, 12555.22, -7411.63, 12.37, 1.8019, 0.375, 1, 2.6, 8, 0], [33, 12552.95, -7399.64, 12.37, 1.8019, 0.5, 1, 1.367, 8, 0],
		[8, 12708.77, -7494.95, 12.34, 0.1377, 0.99, 1.008, 1, 4, 0], [30, 12657.52, -7513.03, 12.34, 1.8125, 0.833, 1, 1.16, 4, 0], [30, 12656.92, -7515.46, 12.34, 1.8125, 0.833, 1, 1.16, 4, 0], [30, 12660.85, -7524.04, 12.14, 1.7222, 1, 1, 0.92, 4, 0],
		[30, 12660.4, -7527.01, 12.14, 1.7222, 1, 1, 0.92, 4, 0], [30, 12671.81, -7514.32, 12.34, -1.4148, 0.817, 1, 1.06, 5, 0], [30, 12672.19, -7511.9, 12.34, -1.4148, 0.817, 1, 1.06, 5, 0], [8, 12665.75, -7500.39, 12.29, -1.407, 1.206, 0.961, 1.013, 4, 0],
		[32, 12671.47, -7498.91, 12.29, -1.407, 1.875, 1, 0.967, 4, 0], [31, 12535.59, -7412.89, 12.23, -1.2847, 1.04, 1, 0.972, 5, 0], [6, 12627.03, -7491.7, 12.24, 1.8256, 0.915, 0.946, 1.359, 4, 0], [32, 12623.63, -7498.97, 12.24, 1.8256, 0.975, 1, 0.9, 4, 0],
		[31, 12686, -7510.3, 12.54, -1.4022, 0.94, 1, 0.722, 1, 0], [6, 12550.09, -7437.17, 12.49, 1.2862, 1.177, 1.008, 0.705, 8, 0], [6, 12561.02, -7390.5, 12.44, 1.8376, 1.2, 1.008, 1.09, 8, 0], [32, 12556.06, -7388, 12.44, 1.8376, 0.95, 1, 0.8, 8, 0],
		[30, 12600.55, -7488.93, 12.29, -1.2939, 1.1, 1, 1, 1, 0], [30, 12601.45, -7485.76, 12.29, -1.2939, 1.1, 1, 1, 1, 0], [30, 12602.35, -7482.59, 12.29, -1.2939, 1.1, 1, 1, 1, 0], [31, 12632.43, -7510.72, 12.15, 0.2718, 1.26, 1, 0.833, 1, 0],
		[6, 12565.22, -7374.01, 12.41, 1.8323, 1.123, 0.977, 1.038, 5, 0], [30, 12713.34, -7506.47, 12.38, 0.1171, 0.833, 1, 1, 4, 0], [30, 12715.83, -7506.76, 12.38, 0.1171, 0.833, 1, 1, 4, 0], [31, 12556.53, -7471.7, 12.45, -0.3281, 0.98, 1, 1.056, 4, 0],
		[0, 12752.35, -7053.11, 12.14, -2.3518, 1.216, 0.971, 0.851, 7, 0], [32, 12745.06, -7044.77, 12.14, -2.3518, 1.45, 1, 1.367, 7, 0], [32, 12753.26, -7047, 12.14, -2.3518, 0.825, 1, 1.2, 7, 0], [30, 12694.24, -7068.05, 12.24, 0.0303, 1.083, 1, 1.16, 5, 4],
		[30, 12697.49, -7068.15, 12.24, 0.0303, 1.083, 1, 1.16, 5, 4], [0, 12658.51, -7095.22, 12.29, -2.3457, 1, 0.92, 1.041, 5, 3], [32, 12664.82, -7093.59, 12.29, -2.3457, 0.875, 1, 1.2, 5, 3], [0, 12672.43, -7109.11, 12.54, -2.3199, 1.022, 1, 1, 5, 5],
		[0, 12719.78, -7083.3, 12.34, 0.7854, 1.179, 0.92, 0.905, 5, 5], [33, 12711.58, -7082.73, 12.34, 0.7854, 3.35, 1, 1.367, 5, 5], [33, 12711.76, -7078.74, 12.34, 0.7854, 0.5, 1, 0.6, 5, 5], [0, 12710.22, -7148.68, 12.39, -2.2986, 1.224, 1.014, 0.986, 6, 5],
		[32, 12719.6, -7151.24, 12.39, -2.2986, 0.825, 1, 1.1, 6, 5], [2, 12691.82, -7127.38, 12.44, -2.3471, 1.063, 1, 1.135, 6, 6], [30, 12679.61, -7117.65, 12.44, -2.3471, 0.833, 1, 0.92, 6, 6], [31, 12672.57, -7097.81, 12.39, 2.3818, 1.1, 1, 0.778, 1, 0],
		[0, 12756.14, -7191.42, 12.3, -2.6345, 1, 1, 0.973, 6, 6], [30, 12764.39, -7194.69, 12.3, -2.6345, 1.4, 1, 0.98, 6, 6], [32, 12761.11, -7188.34, 12.3, -2.6345, 0.675, 1, 1, 6, 6], [30, 12686.75, -7106.54, 12.46, 2.3818, 0.922, 1, 0.66, 4, 0],
		[30, 12684.74, -7108.44, 12.46, 2.3818, 0.922, 1, 0.66, 4, 0], [30, 12682.74, -7110.35, 12.46, 2.3818, 0.922, 1, 0.66, 4, 0], [0, 12739.76, -7094.05, 12.26, 0.7808, 1.149, 0.986, 0.892, 7, 0], [30, 12732.68, -7165.67, 12.28, -2.2794, 1.367, 1, 0.9, 5, 3],
		[5, 12756.67, -7117.71, 12.36, 0.7565, 1.004, 1.012, 1.076, 6, 0], [2, 12796.64, -7152.82, 12.43, 0.7627, 1.004, 1.16, 1.068, 7, 0], [32, 12796.35, -7160.22, 12.43, 0.7627, 1.025, 1, 1.067, 7, 0], [32, 12789, -7152.78, 12.43, 0.7627, 0.75, 1, 0.867, 7, 0],
		[31, 12670.39, -7095.11, 12.34, 2.3954, 1.44, 1, 0.667, 5, 0], [31, 12703, -7125.61, 12.44, 2.3661, 1.42, 1, 0.556, 1, 0], [31, 12789.66, -7072.61, 11.94, 0.8243, 1.1, 1, 0.75, 1, 0], [31, 12731.6, -7098.15, 12.37, 0.8023, 0.78, 1, 1.139, 1, 0],
		[5, 12722.39, -7055.45, 12.38, 2.3647, 0.537, 0.976, 1.051, 6, 0], [32, 12721.74, -7048.94, 12.38, 2.3647, 1.7, 1, 0.633, 6, 0], [30, 12727.9, -7048.57, 12.38, 2.3647, 1.033, 1, 0.8, 6, 0], [0, 12779.14, -7133.1, 12.22, 0.794, 1.224, 0.986, 0.905, 7, 0],
		[0, 12722.56, -7161.88, 12.39, -2.336, 1.052, 0.971, 1, 7, 0], [32, 12726.17, -7158.13, 12.39, -2.336, 1.925, 1, 1, 7, 0], [32, 12726.51, -7154.95, 12.39, -2.336, 0.9, 1, 0.633, 7, 0], [0, 12735.92, -7175.63, 12.44, -2.3402, 0.985, 0.971, 0.946, 7, 0],
		[32, 12739.29, -7172.22, 12.44, -2.3402, 1.9, 1, 0.867, 7, 0], [0, 12774.44, -7075.82, 12.02, -3.1065, 1.216, 0.986, 0.905, 7, 0], [32, 12784.83, -7076.29, 12.02, -3.1065, 1.125, 1, 1.433, 7, 0], [30, 12764.64, -7075.63, 12.02, -3.1065, 1.1, 1, 0.92, 7, 0],
		[31, 12703.31, -7050.09, 12.32, 2.6254, 0.82, 1, 0.806, 5, 4], [31, 12705.03, -7136.83, 12.47, -0.7854, 0.98, 1, 0.472, 5, 0], [31, 12745.2, -7179.2, 12.44, 2.4009, 0.94, 1, 0.528, 5, 0], [1, 12799.89, -7104.19, 12.07, -1.5474, 0.846, 1, 0.959, 6, 6],
		[30, 12823.18, -7096.72, 12.14, -2.3103, 0.952, 1, 1.16, 1, 0], [30, 12821.25, -7094.61, 12.14, -2.3103, 0.952, 1, 1.16, 1, 0], [30, 12819.33, -7092.5, 12.14, -2.3103, 0.952, 1, 1.16, 1, 0], [30, 12817.4, -7090.38, 12.14, -2.3103, 0.952, 1, 1.16, 1, 0],
		[30, 12815.48, -7088.27, 12.14, -2.3103, 0.952, 1, 1.16, 1, 0], [30, 12813.55, -7086.16, 12.14, -2.3103, 0.952, 1, 1.16, 1, 0], [30, 12811.63, -7084.05, 12.14, -2.3103, 0.952, 1, 1.16, 1, 0], [31, 12805.75, -7107.05, 12.08, -1.5708, 1.1, 1, 0.694, 1, 0],
		[5, 12823.33, -7131.28, 12.24, -2.3005, 0.996, 1, 0.975, 6, 0], [33, 12834.52, -7140.8, 12.24, -2.3005, 0.6, 1, 1.767, 6, 0], [33, 12818.99, -7118.26, 12.24, -2.3005, 0.575, 1, 1.067, 6, 0], [31, 12838.89, -7140.93, 12.14, 2.4442, 1.2, 1, 0.889, 1, 0],
		[29, 12842.32, -7110.72, 12.14, 0.799, 1.037, 1, 0.811, 5, 0], [29, 12847.38, -7115.93, 12.14, 0.799, 1.037, 1, 0.811, 5, 0], [29, 12852.45, -7121.13, 12.14, 0.799, 1.037, 1, 0.811, 5, 0], [29, 12857.51, -7126.33, 12.14, 0.799, 1.037, 1, 0.811, 5, 0],
		[40, 12862.57, -7131.53, 12.14, 0.799, 1.037, 1, 0.811, 5, 0], [32, 12859.67, -7120.17, 12.14, 0.799, 2, 1, 1.467, 5, 0], [32, 12846.52, -7106.87, 12.14, 0.799, 1.25, 1, 1.367, 5, 0], [32, 12853.54, -7113.72, 12.14, 0.799, 1.05, 1, 1.533, 5, 0],
		[16, 12877.11, -7105.04, 11.8, 2.3496, 1.326, 1.156, 0.88, 4, 0], [44, 12884.81, -7104.57, 11.8, 2.3496, 0.857, 0.9, 0.75, 4, 0], [32, 12869.26, -7105.45, 11.8, 2.3496, 1.475, 1, 0.6, 4, 0], [21, 12838.95, -7079.93, 11.94, -0.7687, 1.037, 0.992, 0.95, 5, 0],
		[32, 12841.9, -7074.85, 11.94, -0.7687, 0.75, 1, 0.9, 5, 0], [21, 12833.65, -7073.92, 11.94, -0.721, 1.062, 1.008, 0.95, 5, 0], [33, 12828.8, -7076.59, 11.94, -0.721, 0.575, 1, 1.033, 5, 0], [33, 12836.52, -7068.94, 11.94, -0.721, 0.6, 1, 0.867, 5, 0],
		[21, 12827.79, -7068.16, 11.85, -0.7791, 1.012, 0.96, 0.917, 6, 2], [32, 12832.83, -7065.44, 11.85, -0.7791, 0.725, 1, 0.767, 6, 2], [22, 12931.78, -7063.2, 11.42, 0.8176, 1, 0.951, 1, 8, 0], [31, 12920.63, -7055.53, 11.55, -0.7188, 0.82, 1, 1, 5, 2],
		[30, 12903.97, -7051.67, 11.62, 0.7799, 1.067, 1, 1.04, 1, 0], [30, 12906.24, -7053.92, 11.62, 0.7799, 1.067, 1, 1.04, 1, 0], [30, 12908.52, -7056.17, 11.62, 0.7799, 1.067, 1, 1.04, 1, 0], [30, 12910.79, -7058.42, 11.62, 0.7799, 1.067, 1, 1.04, 1, 0],
		[18, 12900.03, -7046.58, 11.71, 2.3631, 0.927, 0.92, 0.961, 4, 0], [30, 12896.31, -7055.41, 11.8, -2.3408, 1.4, 1, 0.92, 1, 0], [20, 12889.86, -7039.12, 11.68, 0.8064, 1.081, 0.932, 1.086, 4, 0], [16, 12876.39, -7028.1, 11.58, -2.3521, 1.311, 1.022, 1.05, 1, 0],
		[8, 12874.14, -7068.32, 11.74, -2.3429, 1.098, 0.961, 0.962, 5, 0], [32, 12875.46, -7062.29, 11.74, -2.3429, 1.3, 1, 0.933, 5, 0], [8, 12864.35, -7059.15, 11.74, -2.3329, 1.127, 0.961, 1.179, 5, 0], [32, 12866.18, -7052.22, 11.74, -2.3329, 1, 1, 1, 5, 0],
		[6, 12857.67, -7050.13, 11.74, 2.38, 0.908, 0.977, 0.833, 6, 0], [8, 12851.53, -7045, 11.74, -0.7328, 1.039, 0.92, 0.821, 6, 2], [30, 12856.98, -7033.31, 11.41, -0.7744, 1.05, 1, 1, 5, 2], [30, 12859.23, -7031.11, 11.41, -0.7744, 1.05, 1, 1, 5, 2],
		[30, 12952.2, -7035.35, 11.14, -2.3562, 0.95, 1, 0.86, 5, 2], [30, 12950.19, -7033.33, 11.14, -2.3562, 0.95, 1, 0.86, 5, 2], [30, 12939.68, -7022.9, 11.14, -2.3201, 0.967, 1, 1.02, 1, 0], [30, 12937.71, -7020.78, 11.14, -2.3201, 0.967, 1, 1.02, 1, 0],
		[20, 12956.27, -7054.34, 11.22, -2.3806, 0.802, 0.977, 0.839, 2, 0], [20, 12949.07, -7047.48, 11.22, -2.3806, 0.802, 0.977, 0.839, 2, 0], [32, 12954.31, -7043.97, 11.22, -2.3806, 2.125, 1, 1.5, 2, 0], [33, 12957.6, -7048.49, 11.22, -2.3806, 0.625, 1, 0.833, 2, 0],
		[33, 12949.67, -7040.94, 11.22, -2.3806, 0.6, 1, 0.833, 2, 0], [20, 12938.18, -7035.11, 11.14, -2.3562, 1.016, 1, 1.086, 5, 0], [33, 12942.17, -7030.41, 11.14, -2.3562, 2.5, 1, 0.733, 5, 0], [20, 12924.43, -7023.45, 11.14, -2.3438, 1.024, 1, 0.903, 5, 0],
		[32, 12927.78, -7018.79, 11.14, -2.3438, 2.225, 1, 0.967, 5, 0], [30, 12925.58, -7009.54, 11.14, 2.4446, 0.917, 1, 0.98, 4, 0], [30, 12923.47, -7011.31, 11.14, 2.4446, 0.917, 1, 0.98, 4, 0], [17, 12911.39, -7011.31, 11.14, 2.3021, 1.128, 0.933, 1.372, 4, 0],
		[32, 12918.38, -7008.17, 11.14, 2.3021, 0.85, 1, 1.867, 4, 0], [33, 12912.94, -7003.9, 11.14, 2.3021, 0.625, 1, 1.333, 4, 0], [6, 12756.14, -7013.91, 12.24, 0.811, 0.915, 0.93, 1.013, 5, 0], [32, 12751.09, -7016.43, 12.24, 0.811, 0.95, 1, 0.967, 5, 0],
		[8, 12766.09, -7023.86, 12.14, 0.8104, 1.108, 0.961, 1.128, 5, 0], [44, 12771.5, -7020.99, 12.14, 0.8104, 1.229, 1, 1.5, 5, 0], [21, 12775.84, -7029.83, 12.04, -0.7773, 1.075, 0.992, 0.983, 5, 0], [33, 12772.9, -7034.47, 12.04, -0.7773, 0.525, 1, 1.133, 5, 0],
		[33, 12781.09, -7027.18, 12.04, -0.7773, 0.65, 1, 0.833, 5, 0], [8, 12806.16, -7012.67, 11.57, -2.3336, 0.922, 0.977, 1.064, 6, 2], [8, 12851.71, -7005.65, 11.55, 0.8288, 1.059, 0.961, 1.15, 6, 2], [43, 12852.8, -6998.35, 11.55, 0.8288, 1.275, 1, 1.25, 6, 2],
		[33, 12847.62, -7009.4, 11.55, 0.8288, 2.7, 1, 0.71, 6, 2], [33, 12844.6, -7003.69, 11.55, 0.8288, 0.425, 1, 1.733, 6, 2], [33, 12849.51, -6998.99, 11.55, 0.8288, 0.5, 1, 1.067, 6, 2], [8, 12839.91, -7015.1, 11.65, 2.3907, 1.078, 0.946, 1, 6, 2],
		[32, 12843.79, -7018.46, 11.65, 2.3907, 1.325, 1, 0.8, 6, 2], [8, 12829.46, -7023.14, 11.73, 0.8157, 1.088, 0.961, 1.115, 6, 2], [32, 12826.77, -7028.08, 11.73, 0.8157, 2.05, 1, 0.667, 6, 2], [33, 12834.2, -7028.02, 11.73, 0.8157, 0.625, 1, 1.833, 6, 2],
		[21, 12816, -7035.44, 11.81, -2.3284, 0.975, 0.928, 0.883, 4, 0], [33, 12818.74, -7039.86, 11.81, -2.3284, 0.6, 1, 1.067, 4, 0], [21, 12821.33, -7030.55, 11.74, 0.8425, 0.988, 0.92, 0.817, 4, 0], [33, 12824.31, -7034.8, 11.74, 0.8425, 0.6, 1, 1.233, 4, 0],
		[31, 12688.11, -7519.09, 12.43, -1.4601, 1.44, 1, 0.833, 1, 0], [6, 12777, -7455.09, 12.25, -2.9014, 1.162, 1.008, 1.269, 6, 0], [30, 12665.2, -7451.12, 12.24, 1.8198, 1, 1, 0.8, 4, 0], [30, 12664.46, -7454.02, 12.24, 1.8198, 1, 1, 0.8, 4, 0],
		[30, 12644.56, -7514.14, 12.32, -1.3055, 1.056, 1, 0.56, 5, 0], [30, 12645.39, -7511.08, 12.32, -1.3055, 1.056, 1, 0.56, 5, 0], [30, 12646.22, -7508.03, 12.32, -1.3055, 1.056, 1, 0.56, 5, 0], [30, 12968.87, -7307.81, 12.33, 0.9613, 1.083, 1, 1.14, 5, 4],
		[30, 12970.73, -7310.47, 12.33, 0.9613, 1.083, 1, 1.14, 5, 4], [30, 12991.88, -7259.44, 12.24, -1.5869, 1.017, 1, 0.84, 5, 0], [30, 12991.83, -7256.39, 12.24, -1.5869, 1.017, 1, 0.84, 5, 0], [13, 12724.6, -7288.28, 12.54, 1.3633, 1, 1, 1, 6, 2],
		[13, 12726.65, -7298.32, 12.44, 1.3734, 1, 1, 1, 6, 2], [13, 12728.65, -7308.42, 12.43, 1.3734, 1, 1, 1, 6, 2], [13, 12729.43, -7319.46, 12.42, 1.6887, 1, 1, 1.018, 6, 2], [30, 12825.79, -7232.4, 12.33, 2.4645, 1.083, 1, 0.8, 1, 0],
		[30, 12823.26, -7234.44, 12.33, 2.4645, 1.083, 1, 0.8, 1, 0], [30, 12833.01, -7365.27, 12.56, -2.168, 1, 1, 1.16, 4, 0], [30, 12831.32, -7362.78, 12.56, -2.168, 1, 1, 1.16, 4, 0], [30, 12845.61, -7384.42, 12.41, 0.9068, 0.967, 1, 0.98, 4, 3],
		[30, 12847.4, -7386.7, 12.41, 0.9068, 0.967, 1, 0.98, 4, 3], [30, 12849.19, -7388.98, 12.41, 0.9068, 0.967, 1, 0.98, 4, 3], [31, 12855.58, -7288.23, 12.63, -2.2554, 1.26, 1, 1.028, 4, 3], [30, 12906.46, -7250.03, 12.43, -0.7627, 1.033, 1, 0.84, 5, 4],
		[30, 12908.7, -7247.89, 12.43, -0.7627, 1.033, 1, 0.84, 5, 4], [30, 12915.1, -7263.67, 12.34, 1.5708, 0.844, 1, 0.6, 5, 4], [30, 12915.1, -7266.2, 12.34, 1.5708, 0.844, 1, 0.6, 5, 4], [30, 12915.1, -7268.73, 12.34, 1.5708, 0.844, 1, 0.6, 5, 4],
		[30, 12919.47, -7246.88, 12.24, -0.6227, 0.783, 1, 0.96, 5, 0], [30, 12921.38, -7245.51, 12.24, -0.6227, 0.783, 1, 0.96, 5, 0], [31, 12889.38, -7057.27, 11.76, -2.3665, 1.34, 1, 1, 1, 0], [30, 12686.53, -7198.24, 12.34, 0.838, 1, 1, 1.32, 1, 0],
		[30, 12688.53, -7200.47, 12.34, 0.838, 1, 1, 1.32, 1, 0], [30, 12738.96, -7129.34, 12.45, 2.3777, 1.1, 1, 0.72, 1, 0], [30, 12736.58, -7131.62, 12.45, 2.3777, 1.1, 1, 0.72, 1, 0], [30, 12734.19, -7133.91, 12.45, 2.3777, 1.1, 1, 0.72, 1, 0],
		[30, 12731.81, -7136.19, 12.45, 2.3777, 1.1, 1, 0.72, 1, 0], [12, 12761.59, -7141.66, 12.35, 0.8058, 0.99, 1, 1.013, 5, 0], [30, 12796.21, -7092.16, 12.04, -0.8747, 1.044, 1, 0.66, 4, 0], [30, 12798.22, -7089.75, 12.04, -0.8747, 1.044, 1, 0.66, 4, 0],
		[30, 12800.23, -7087.35, 12.04, -0.8747, 1.044, 1, 0.66, 4, 0], [30, 12823.04, -7011.03, 11.57, -0.7389, 1, 1, 0.94, 4, 0], [30, 12825.26, -7009.01, 11.57, -0.7389, 1, 1, 0.94, 4, 0], [30, 12344.9, -7114.17, 12.21, -0.6066, 0.983, 1, 0.92, 5, 0],
		[30, 12347.32, -7112.49, 12.21, -0.6066, 0.983, 1, 0.92, 5, 0], [15, 12350.69, -7098.57, 12.22, -0.6571, 0.992, 0.92, 0.9, 5, 1], [18, 12355.16, -7126.61, 12.17, 0.9525, 1.073, 0.979, 0.671, 2, 1], [30, 12376.48, -7164.56, 12.34, 1.0216, 0.878, 1, 0.8, 1, 0],
		[30, 12377.86, -7166.81, 12.34, 1.0216, 0.878, 1, 0.8, 1, 0], [30, 12379.23, -7169.05, 12.34, 1.0216, 0.878, 1, 0.8, 1, 0], [20, 12385.83, -7145.15, 12.37, 0.9985, 0.75, 1, 1.333, 6, 1], [20, 12393.16, -7154.83, 12.36, 1.0009, 0.758, 1, 1.15, 6, 1],
		[33, 12386.05, -7159.39, 12.36, 1.0009, 2.35, 1, 2.068, 6, 1], [20, 12398.63, -7164.85, 12.54, 0.9985, 0.75, 1, 1.333, 6, 1],
	],
	"13_-7": [
		[18, 13130.73, -6934.87, 7.92, 1.8662, 1.091, 1.043, 0.974, 3, 0], [32, 13125.1, -6936.87, 7.92, 1.8662, 1.275, 1, 0.733, 3, 0], [21, 13110.74, -6990.74, 9.23, -2.2832, 1.075, 0.976, 1.05, 5, 0], [33, 13113.11, -6995.7, 9.23, -2.2832, 0.5, 1, 1.2, 5, 0],
		[21, 13104.32, -6995.44, 9.27, 0.8931, 1.062, 0.944, 1.033, 5, 0], [33, 13100.1, -6992.42, 9.27, 0.8931, 0.375, 1, 1.133, 5, 0], [33, 13109.13, -6998.3, 9.27, 0.8931, 0.5, 1, 0.767, 5, 0], [11, 13036.73, -6925.75, 8.24, 2.4058, 1.004, 0.92, 0.808, 4, 0],
		[11, 13027.21, -6934.37, 8.46, 2.4058, 1.004, 0.92, 0.808, 4, 0], [14, 13045.81, -6920.77, 8.04, 2.4058, 0.837, 0.92, 0.736, 4, 0], [33, 13027.17, -6929.01, 8.47, 2.4058, 5, 1, 0.567, 4, 0], [32, 13042.65, -6914.59, 7.73, 2.4058, 0.775, 1, 1.767, 4, 0],
		[21, 13083.3, -6978.38, 9.09, -2.2957, 1.05, 1.024, 1.417, 4, 0], [12, 13075.19, -6955.13, 8.75, -2.2637, 1.067, 0.92, 0.897, 4, 4], [33, 13080.9, -6959.36, 8.75, -2.2637, 0.675, 1, 1.2, 4, 4], [13, 13085.64, -6987.87, 9.24, -0.6557, 1.065, 0.92, 1.386, 8, 0],
		[32, 13091.63, -6986.22, 9.24, -0.6557, 0.825, 1, 1.067, 8, 0], [30, 13205.33, -6962.93, 6.8, -2.4859, 1.092, 1, 0.74, 5, 3], [30, 13202.74, -6960.93, 6.8, -2.4859, 1.092, 1, 0.74, 5, 3], [30, 13200.14, -6958.94, 6.8, -2.4859, 1.092, 1, 0.74, 5, 3],
		[30, 13197.54, -6956.94, 6.8, -2.4859, 1.092, 1, 0.74, 5, 3], [19, 13216.07, -6958.88, 6.51, -2.4859, 0.98, 0.92, 0.724, 5, 3], [19, 13204.42, -6949.92, 6.51, -2.4859, 0.98, 0.92, 0.724, 5, 3], [18, 13211.19, -6988.32, 7.3, -0.1639, 1.164, 0.92, 0.921, 5, 1],
		[30, 13027.74, -6914.11, 7.93, 2.4027, 1.017, 1, 1.08, 1, 0], [30, 13025.49, -6916.17, 7.93, 2.4027, 1.017, 1, 1.08, 1, 0], [13, 13060.04, -6933.39, 8.45, -2.2509, 1.13, 1, 1.088, 5, 3],
	],
	"13_-8": [
		[21, 13098.23, -7000.04, 9.38, -2.2441, 1.075, 1.024, 1.017, 4, 0], [33, 13100.24, -7005.28, 9.38, -2.2441, 0.525, 1, 0.9, 4, 0], [21, 13091.91, -7005.32, 9.54, -2.2725, 1.1, 0.92, 1.117, 4, 0], [33, 13087.4, -7002, 9.54, -2.2725, 0.525, 1, 1.367, 4, 0],
		[33, 13096.88, -7008.26, 9.54, -2.2725, 0.525, 1, 0.967, 4, 0], [21, 13073.74, -7020.19, 9.94, 0.8749, 1.087, 0.976, 1.067, 8, 0], [32, 13075.86, -7015.94, 9.94, 0.8749, 1.175, 1, 0.767, 8, 0], [33, 13076, -7025.47, 9.94, 0.8749, 0.575, 1, 1.033, 8, 0],
		[27, 13024.68, -7028.46, 10.53, 0.961, 1.025, 1, 1, 0, 4], [26, 12999.11, -6991.86, 10.53, 0.961, 0.992, 1, 1, 3, 4], [26, 13003.89, -6998.7, 10.53, 0.961, 0.992, 1, 1, 3, 4], [26, 13008.67, -7005.55, 10.53, 0.961, 0.992, 1, 1, 3, 4],
		[26, 13013.45, -7012.39, 10.53, 0.961, 0.992, 1, 1, 3, 4], [26, 13018.23, -7019.24, 10.53, 0.961, 0.992, 1, 1, 3, 4], [28, 12996.28, -6998.99, 10.53, -2.1806, 0.989, 1, 0.98, 3, 4], [28, 13001.18, -7006, 10.53, -2.1806, 0.989, 1, 0.98, 3, 4],
		[28, 13006.02, -7012.92, 10.53, -2.1806, 0.989, 1, 0.98, 3, 4], [28, 13010.85, -7019.85, 10.53, -2.1806, 0.989, 1, 0.98, 3, 4], [33, 13014.82, -7025.62, 10.53, 0.961, 0.4, 1, 1.667, 3, 4], [33, 12989.72, -6995.09, 10.53, 0.961, 0.7, 1, 3.733, 3, 4],
		[24, 13016.77, -7226.4, 12.11, -0.057, 1.016, 1.015, 1.13, 5, 0], [24, 13027.73, -7225.77, 12.11, -0.057, 1.016, 1.015, 1.13, 5, 0], [24, 13038.69, -7225.15, 12.11, -0.057, 1.016, 1.015, 1.13, 5, 0], [24, 13049.65, -7224.52, 12.11, -0.057, 1.016, 1.015, 1.13, 5, 0],
		[30, 13029.7, -7240.12, 12, 3.0871, 0.917, 1, 0.94, 5, 4], [30, 13026.95, -7240.27, 12, 3.0871, 0.917, 1, 0.94, 5, 4], [30, 13024.21, -7240.42, 12, 3.0871, 0.917, 1, 0.94, 5, 4], [30, 13021.46, -7240.57, 12, 3.0871, 0.917, 1, 0.94, 5, 4],
		[30, 13069.45, -7245.02, 11.93, -2.0429, 1.005, 1, 0.84, 5, 4], [30, 13068.08, -7242.34, 11.93, -2.0429, 1.005, 1, 0.84, 5, 4], [30, 13066.71, -7239.65, 11.93, -2.0429, 1.005, 1, 0.84, 5, 4], [30, 13065.34, -7236.97, 11.93, -2.0429, 1.005, 1, 0.84, 5, 4],
		[30, 13063.97, -7234.28, 11.93, -2.0429, 1.005, 1, 0.84, 5, 4], [30, 13062.6, -7231.6, 11.93, -2.0429, 1.005, 1, 0.84, 5, 4], [30, 13061.22, -7228.91, 11.93, -2.0429, 1.005, 1, 0.84, 5, 4], [24, 13035.33, -7194.64, 11.94, -3.1305, 0.836, 0.985, 0.978, 5, 1],
		[24, 13026.3, -7194.54, 11.94, -3.1305, 0.836, 0.985, 0.978, 5, 1], [24, 13017.27, -7194.44, 11.94, -3.1305, 0.836, 0.985, 0.978, 5, 1], [32, 13036.07, -7188.15, 11.94, -3.1305, 0.875, 1, 1.333, 5, 1], [33, 13031.07, -7187.89, 11.94, -3.1305, 0.425, 1, 1.467, 5, 1],
		[30, 13017.05, -7240.79, 12.11, 3.0858, 1.073, 1, 1.04, 1, 0], [30, 13013.83, -7240.97, 12.11, 3.0858, 1.073, 1, 1.04, 1, 0], [30, 13010.62, -7241.15, 12.11, 3.0858, 1.073, 1, 1.04, 1, 0], [30, 13007.4, -7241.33, 12.11, 3.0858, 1.073, 1, 1.04, 1, 0],
		[30, 13004.19, -7241.51, 12.11, 3.0858, 1.073, 1, 1.04, 1, 0], [30, 13043.63, -7239.28, 11.84, 3.0965, 1.1, 1, 1, 1, 0], [30, 13040.34, -7239.43, 11.84, 3.0965, 1.1, 1, 1, 1, 0], [30, 13037.04, -7239.57, 11.84, 3.0965, 1.1, 1, 1, 1, 0],
		[30, 13033.75, -7239.72, 11.84, 3.0965, 1.1, 1, 1, 1, 0], [24, 13010.39, -7146.42, 11.91, 0.0384, 1.204, 1, 1.098, 8, 0], [24, 13023.38, -7146.92, 11.91, 0.0384, 1.204, 1, 1.098, 8, 0], [32, 13018.41, -7152.74, 11.91, 0.0384, 1.075, 1, 0.633, 8, 0],
		[33, 13030.83, -7149.86, 11.91, 0.0384, 0.525, 1, 1.133, 8, 0], [24, 13006.99, -7115.61, 11.63, -0.0789, 1.176, 1, 1, 8, 0], [24, 13019.65, -7114.61, 11.63, -0.0789, 1.176, 1, 1, 8, 0], [32, 13011.09, -7109.07, 11.63, -0.0789, 1.075, 1, 1.067, 8, 0],
		[30, 13013.58, -7176.96, 12.01, -3.1128, 1.03, 1, 1.08, 1, 0], [30, 13010.49, -7176.87, 12.01, -3.1128, 1.03, 1, 1.08, 1, 0], [30, 13007.4, -7176.78, 12.01, -3.1128, 1.03, 1, 1.08, 1, 0], [30, 13004.32, -7176.69, 12.01, -3.1128, 1.03, 1, 1.08, 1, 0],
		[30, 13001.23, -7176.6, 12.01, -3.1128, 1.03, 1, 1.08, 1, 0], [30, 12998.14, -7176.51, 12.01, -3.1128, 1.03, 1, 1.08, 1, 0], [30, 12995.05, -7176.42, 12.01, -3.1128, 1.03, 1, 1.08, 1, 0], [30, 12991.97, -7176.33, 12.01, -3.1128, 1.03, 1, 1.08, 1, 0],
		[30, 12988.88, -7176.24, 12.01, -3.1128, 1.03, 1, 1.08, 1, 0], [30, 13031.43, -7178.3, 11.84, -1.6219, 1.024, 1, 1, 4, 3], [30, 13031.27, -7175.23, 11.84, -1.6219, 1.024, 1, 1, 4, 3], [30, 13031.11, -7172.16, 11.84, -1.6219, 1.024, 1, 1, 4, 3],
		[30, 13030.96, -7169.09, 11.84, -1.6219, 1.024, 1, 1, 4, 3], [30, 13030.8, -7166.03, 11.84, -1.6219, 1.024, 1, 1, 4, 3], [30, 13030.64, -7162.96, 11.84, -1.6219, 1.024, 1, 1, 4, 3], [30, 13030.49, -7159.89, 11.84, -1.6219, 1.024, 1, 1, 4, 3],
		[30, 13019.98, -7177.42, 11.84, -3.0899, 0.967, 1, 0.96, 4, 3], [30, 13017.08, -7177.27, 11.84, -3.0899, 0.967, 1, 0.96, 4, 3], [16, 13072.01, -7266.77, 11.85, 3.1234, 1.212, 0.92, 1.03, 4, 0], [32, 13070.55, -7260.74, 11.85, 3.1234, 1.475, 1, 0.6, 4, 0],
		[16, 13004.3, -7268.1, 12.12, -3.1416, 1, 0.92, 0.9, 2, 3], [32, 12995.65, -7265.65, 12.12, -3.1416, 1.025, 1, 1.433, 2, 3], [32, 12999.65, -7262.75, 12.12, -3.1416, 0.925, 1, 0.567, 2, 3], [15, 13038.28, -7264.78, 12.1, -3.116, 0.962, 1.012, 1.03, 5, 3],
		[32, 13038.08, -7258.82, 12.1, -3.116, 1.4, 1, 0.533, 5, 3], [15, 13054.24, -7264.72, 11.94, 3.1138, 0.939, 1.059, 0.98, 5, 3], [32, 13053.11, -7258.2, 11.94, 3.1138, 0.775, 1, 1.1, 5, 3], [33, 13055.83, -7258.88, 11.94, 3.1138, 0.575, 1, 0.6, 5, 3],
		[15, 13021.8, -7265.15, 12.14, -3.1416, 1, 1.012, 0.97, 5, 1], [32, 13017.2, -7258.45, 12.14, -3.1416, 1, 1, 1.233, 5, 1], [32, 13023.25, -7259.3, 12.14, -3.1416, 0.825, 1, 0.667, 5, 1], [17, 13049.19, -7295.87, 12.09, -1.5633, 1.064, 0.92, 1.547, 2, 1],
		[33, 13047.39, -7301.91, 12.09, -1.5633, 0.525, 1, 3.267, 2, 1], [17, 13064.61, -7294.92, 11.95, -1.593, 1, 0.92, 1.57, 5, 1], [32, 13069.96, -7303.9, 11.95, -1.593, 2.2, 1, 1.067, 5, 1], [33, 13071.48, -7309.37, 11.95, -1.593, 0.55, 1, 1.133, 5, 1],
		[16, 13018.81, -7313.07, 12.14, -1.0579, 0.894, 0.956, 0.95, 5, 0], [32, 13023.5, -7315.94, 12.14, -1.0579, 1.5, 1, 0.5, 5, 0], [30, 13066.26, -7340.93, 12.05, -2.8229, 1.133, 1, 1, 1, 0], [30, 13063.03, -7339.86, 12.05, -2.8229, 1.133, 1, 1, 1, 0],
		[30, 13059.8, -7338.8, 12.05, -2.8229, 1.133, 1, 1, 1, 0], [31, 13006.32, -7379.61, 12.27, -0.9432, 1.26, 1, 1.028, 4, 0], [30, 13074.47, -7336.17, 12.08, -1.2877, 0.917, 1, 1.12, 4, 3], [30, 13075.24, -7333.53, 12.08, -1.2877, 0.917, 1, 1.12, 4, 3],
		[30, 13047.36, -7314.91, 12.08, 0.3748, 1.083, 1, 1.04, 4, 3], [30, 13050.38, -7316.1, 12.08, 0.3748, 1.083, 1, 1.04, 4, 3], [30, 13053.4, -7317.29, 12.08, 0.3748, 1.083, 1, 1.04, 4, 3], [30, 13056.43, -7318.48, 12.08, 0.3748, 1.083, 1, 1.04, 4, 3],
		[30, 13036.25, -7397.98, 12.14, -0.8415, 0.95, 1, 1.24, 5, 3], [30, 13038.15, -7395.85, 12.14, -0.8415, 0.95, 1, 1.24, 5, 3], [18, 13007.94, -7366.89, 12.23, 0.5814, 1.136, 0.92, 0.974, 5, 0], [32, 13006.81, -7372.43, 12.23, 0.5814, 1.175, 1, 1.033, 5, 0],
		[30, 13065.19, -7314.4, 12.08, -1.2188, 0.85, 1, 1.02, 5, 0], [30, 13066.07, -7312.01, 12.08, -1.2188, 0.85, 1, 1.02, 5, 0], [15, 13006.8, -7408.18, 12.43, 0.6495, 1.258, 0.92, 0.93, 5, 1], [12, 13029.58, -7387.74, 12.31, -0.9037, 0.942, 0.95, 1.282, 8, 0],
		[15, 13032.48, -7302.37, 12.16, -0.4219, 1.015, 1.035, 1.07, 5, 3], [33, 13038.57, -7297.49, 12.16, -0.4219, 0.425, 1, 1.6, 5, 3], [30, 13055.3, -7337.13, 12.08, -2.8445, 1.133, 1, 0.98, 1, 0], [30, 13052.05, -7336.14, 12.08, -2.8445, 1.133, 1, 0.98, 1, 0],
		[30, 13048.8, -7335.14, 12.08, -2.8445, 1.133, 1, 0.98, 1, 0], [15, 13018.94, -7379.51, 12.17, -0.9215, 0.848, 1.082, 1.02, 3, 0], [33, 13020.97, -7372.45, 12.17, -0.9215, 0.625, 1, 1.633, 3, 0], [32, 13011.78, -7383.31, 12.17, -0.9215, 0.875, 1, 1.133, 3, 0],
		[11, 13036.31, -7334.28, 12.14, -2.5186, 0.906, 0.965, 1.269, 5, 0], [24, 13061.34, -7363.84, 12.14, -2.519, 1.062, 1.03, 1, 8, 0], [24, 13052.03, -7357.16, 12.14, -2.519, 1.062, 1.03, 1, 8, 0], [24, 13042.71, -7350.47, 12.14, -2.519, 1.062, 1.03, 1, 8, 0],
		[32, 13061.96, -7356.53, 12.14, -2.519, 2.15, 1, 1.133, 8, 0], [17, 13011.68, -7324.38, 12.15, -2.6035, 1.096, 1.044, 1.267, 4, 0], [32, 13015.92, -7331.33, 12.15, -2.6035, 1.025, 1, 1.1, 4, 0], [19, 13079.5, -7379.88, 12.2, -1.3558, 1.18, 0.92, 0.737, 4, 0],
		[30, 13069.53, -7058.55, 10.24, -0.2725, 1.167, 1, 1.28, 1, 0], [30, 13072.9, -7057.6, 10.24, -0.2725, 1.167, 1, 1.28, 1, 0],
	],
}

## collision blocks: x, z, turn, width, depth, bottom, top
const SOLIDS := {
	"12_-7": [
		[12929.31, -6941.34, -2.8113, 7.4, 4.3, 9.67, 12.74], [12941.38, -6978.6, 0.3347, 12.1, 5.9, 9.74, 15.42], [12940.14, -6973.19, 0.3347, 6.2, 3.5, 9.59, 13.05], [12941.07, -6935.3, -1.2556, 5.9, 12.3, 9.26, 15.21],
		[12944.47, -6930.51, -1.2556, 5.3, 5.8, 9.15, 12.94], [12936.66, -6938.96, -1.2556, 3.8, 6.2, 9.73, 12.94], [12874.79, -6945.61, 0.5287, 11.7, 6.1, 10.21, 15.84], [12874.45, -6940.15, 0.5287, 5.4, 3, 10.26, 13.61],
		[12907.98, -6965.14, 0.3726, 14, 5.7, 10.1, 15.44], [12905.9, -6959.33, 0.3726, 5.9, 3.6, 10.01, 13.34], [12905.27, -6968.91, 0.3726, 4.7, 3.3, 10.1, 13.34], [12892.59, -6956.2, 0.3654, 12.2, 5.6, 10.05, 15.44],
		[12891.33, -6950.69, 0.3654, 5.9, 3.8, 10.01, 13.34], [12923.58, -6972.22, 0.3672, 18.1, 8, 9.92, 15.68], [12922.79, -6965.64, 0.3672, 6.3, 3.7, 9.82, 13.31], [12972.68, -6990.83, -2.6779, 10.7, 3.1, 9.69, 12.8],
		[12949.66, -6953.48, -2.7707, 5.8, 5.4, 9.13, 12.32], [12952.32, -6991.76, 0.5621, 15, 5.6, 9.82, 12.95], [12911.79, -6998.19, 2.4285, 4.8, 4.3, 10.5, 13.54], [12898.59, -6986.15, -2.2896, 5.3, 4.7, 10.54, 13.54],
		[12898.54, -6998.68, -2.3663, 12.5, 12.5, 10.33, 13.74], [12901.15, -6991.44, -2.3663, 6.1, 1.5, 10.54, 13.74], [12885.02, -6987.39, -2.3284, 12.6, 10, 10.53, 13.74], [12890.76, -6992.22, -2.3284, 2.3, 5.1, 10.54, 13.74],
		[12888.09, -6981.32, -2.3284, 3.4, 2.8, 10.54, 13.74], [12868.52, -6980.95, -0.7606, 8.4, 5.9, 10.41, 15.92], [12862.99, -6975.36, -0.7685, 8.3, 6.1, 10.4, 15.75], [12858.27, -6968.71, 2.3714, 11, 5.6, 10.4, 15.69],
		[12862.71, -6963.22, 2.3714, 3, 3.9, 10.4, 13.68], [12854.12, -6962.92, -2.3444, 5.9, 7.6, 10.4, 15.54], [12852.9, -6958.74, -2.3444, 1.8, 3.9, 10.44, 13.72], [12835.63, -6947.29, -2.3427, 7.3, 6.2, 10.44, 15.79],
		[12840.16, -6950.22, -2.3427, 3.2, 3.8, 10.4, 13.71], [12829.9, -6952.45, 0.7922, 7.2, 6.2, 10.44, 15.88], [12834.41, -6955.31, 0.7922, 3.2, 3.8, 10.42, 13.64], [12841.43, -6941.45, -2.3494, 7.2, 6.2, 10.36, 15.9],
		[12845.94, -6944.31, -2.3494, 3.2, 3.8, 10.3, 13.66], [12821.46, -6959.76, 2.3562, 10.7, 10.6, 10.42, 15.63], [12815.45, -6957.21, 2.3562, 5.8, 1.5, 10.57, 13.77], [12810.44, -6968.39, 2.4025, 11.5, 8, 10.52, 15.76],
		[12813.76, -6972.47, 2.4025, 6.3, 2.5, 10.52, 13.94], [12804.79, -6966.64, 2.4025, 5.5, 2.2, 10.7, 13.94], [12810.46, -6961.81, 2.4025, 2.8, 1.7, 10.66, 13.94], [12787.08, -6994.48, 0.7721, 8.1, 6.1, 10.87, 16.58],
		[12790.17, -6998.75, 0.7721, 2.3, 4.3, 10.85, 14.34], [12792.34, -6987.98, 0.7854, 8.2, 5.2, 10.88, 16.19], [12788.14, -6985.05, 0.7854, 1.9, 3.4, 11.06, 14.26], [12795.1, -6992.72, 0.7854, 2.4, 2.6, 10.73, 14.26],
		[12802.67, -6975.97, 0.7854, 7.7, 5.6, 10.74, 16.34], [12805.71, -6980.21, 0.7854, 2.6, 4.1, 10.7, 14.18], [12797.47, -6982.17, 0.7854, 7.7, 5.6, 10.8, 16.42], [12800.51, -6986.42, 0.7854, 2.6, 4.1, 10.73, 14.18],
		[12832.46, -6995.76, -0.7979, 11.2, 6.2, 10.6, 15.84], [12826.06, -6990.92, -0.793, 9.3, 5.9, 10.57, 16.03], [12963.81, -6976.6, 0.3975, 14.1, 8.97, 9.12, 15.37], [12961.58, -6981.9, 0.3975, 14.1, 2.53, 9.66, 12.93],
	],
	"12_-8": [
		[12573.66, -7334.53, 1.8057, 18.9, 8.9, 11.7, 17.16], [12598.03, -7363.09, -1.3206, 18.4, 6.5, 11.6, 17.19], [12800.22, -7498.28, -1.4332, 13, 4.8, 11.61, 16.74], [12813.93, -7494.83, -1.3374, 12.4, 5.6, 11.64, 14.64],
		[12808.94, -7480.9, -1.3234, 10, 8.7, 11.64, 16.96], [12816.53, -7461.83, -2.3295, 10.6, 7.5, 11.41, 17.28], [12762.69, -7490.76, 0.1085, 10.1, 8, 11.7, 17.25], [12749.99, -7493.02, 0.0898, 9.9, 8.1, 11.77, 17.38],
		[12736.15, -7494.86, 0.0783, 10.1, 8.1, 11.73, 17.18], [12769.06, -7502.78, -1.4848, 5.7, 5, 11.79, 14.8], [12755.75, -7503.34, 0.0565, 4.8, 5.2, 11.79, 14.83], [12739.91, -7513.98, -1.4923, 8.9, 2.9, 10.99, 14.63],
		[12728.49, -7505.34, 0.0907, 4.9, 5.5, 11.72, 14.78], [12722.25, -7493.59, 0.1364, 10.2, 7.3, 11.66, 17.26], [12734.73, -7463.36, -1.2708, 14.5, 7.3, 11.61, 17.01], [12738.42, -7449.02, -1.3149, 11, 7.6, 11.61, 17.24],
		[12758.03, -7460.37, -2.8491, 9.6, 7.5, 11.64, 17.17], [12749.69, -7457.68, -2.906, 4.8, 5, 11.74, 14.74], [12789.51, -7445.62, 2.3626, 10.8, 8.6, 11.55, 16.89], [12797.16, -7437.86, 0.7939, 8.3, 6.7, 11.42, 16.72],
		[12783.27, -7491.3, 0.1192, 24, 6, 11.7, 17.24], [12776.65, -7486.83, 0.1192, 9.8, 1.3, 11.71, 15.04], [12787.66, -7495.86, 0.1192, 14.2, 2, 11.73, 15.04], [12622.39, -7373.31, -2.9822, 22.6, 5.7, 11.77, 14.91],
		[12607.22, -7331.8, 0.2596, 13.1, 7.7, 11.6, 16.93], [12614.28, -7358.09, -1.3447, 10.1, 4.7, 11.69, 14.69], [12661.02, -7376.83, 0.2194, 14.2, 5.4, 11.8, 14.84], [12657.09, -7389.22, -1.3038, 12.1, 7.9, 11.8, 14.88],
		[12665.98, -7391.48, -1.3176, 14.8, 7.6, 11.8, 14.88], [12674.5, -7395.46, -1.3604, 10.4, 8.2, 11.8, 14.87], [12683.45, -7397.1, -1.303, 11.6, 7.5, 11.78, 14.77], [12693.08, -7408.5, 1.8198, 12.1, 8.4, 11.61, 14.83],
		[12686.2, -7429.11, -1.2847, 19.5, 7.6, 11.63, 17.07], [12714.43, -7426.75, 1.8348, 15.3, 7.3, 11.68, 17.09], [12709.69, -7443.51, 1.8477, 19.5, 6.8, 11.68, 17.2], [12679.9, -7454.16, -2.8657, 22.5, 6.3, 11.63, 14.66],
		[12683.64, -7441.53, -2.8873, 23.4, 4.9, 11.62, 14.72], [12665.69, -7437.75, 0.2268, 10.6, 7.7, 11.62, 17.08], [12653.48, -7434.81, 0.2145, 10.3, 8, 11.61, 17.1], [12641.16, -7432.84, 0.2316, 10.8, 7.9, 11.66, 16.99],
		[12629.13, -7429.97, 0.2474, 10.1, 7.6, 11.65, 17.25], [12605.39, -7423.51, 0.2196, 11.3, 7.6, 11.65, 17.06], [12616.99, -7427.06, -1.2962, 7.4, 10, 11.65, 16.73], [12614.55, -7432.24, -1.2962, 3.9, 2.3, 11.67, 14.87],
		[12751.52, -7437.63, -1.3102, 10.8, 8.2, 11.7, 17.06], [12757.32, -7424.94, -1.2663, 11, 7.4, 11.67, 17.03], [12967.27, -7020.5, 0.8247, 11.1, 6, 10.04, 15.32], [12973.99, -7020.69, 0.8247, 6.1, 3.6, 10.02, 13.5],
		[12962.34, -7021.72, 0.8247, 6.2, 2.9, 10.17, 13.5], [12989.64, -7041.85, 0.963, 10.5, 10.7, 10, 13.37], [12985.32, -7034.68, 0.963, 6.2, 6.4, 10.01, 13.5], [12985.27, -7046.96, 0.963, 4.7, 2.3, 10.22, 13.5],
		[12952.9, -7007.76, 1.2237, 13.9, 7.5, 10.1, 15.31], [12956.54, -7004.43, 1.2237, 3.5, 1.6, 10.12, 13.49], [12946.62, -7004.93, 1.2237, 4.3, 2.4, 10.18, 13.49], [12997.23, -7016.71, 2.5608, 7.7, 3.1, 9.9, 13.03],
		[12990.5, -7085.1, -1.6631, 5.3, 5.3, 10.61, 13.61], [12958.95, -7165.24, -0.6947, 24.1, 11.8, 11.41, 17], [12970.15, -7152.64, 0.8577, 9.7, 5.8, 11.3, 14.79], [12986.58, -7145.5, 0.0526, 28.9, 9.3, 11.2, 16.81],
		[12991.18, -7232.28, -0.0526, 21.5, 9.6, 11.58, 17], [12999.4, -7225.69, -0.0526, 4.4, 2.7, 11.58, 14.87], [13004.35, -7227.53, -0.0526, 5.3, 6.9, 11.52, 14.87], [12993.72, -7237.8, -0.0526, 17.2, 1.7, 11.49, 14.87],
		[12996.51, -7113.04, -1.6458, 13.4, 5.8, 10.83, 13.96], [12976.36, -7197.18, 2.4541, 35.4, 9.1, 11.38, 17.12], [12980.56, -7185.52, 2.4541, 14.1, 3.6, 11.49, 15.14], [12964.03, -7199.03, 2.4541, 3.6, 3.7, 11.7, 15.14],
		[12974.89, -7373.41, 0.7388, 13.7, 8.4, 11.69, 14.88], [12975.34, -7367.12, 0.7388, 5.9, 1.5, 11.69, 14.78], [12988.23, -7358.24, 0.732, 9.2, 7, 11.72, 15.44], [12791.84, -7046.34, 2.3519, 23.1, 4.5, 11.28, 14.6],
		[12791, -7057.34, 2.3519, 6.3, 9.8, 11.3, 16.4], [12801.06, -7044.57, 2.3519, 7.6, 6.1, 11.2, 16.4], [12792.42, -7041.36, 2.3519, 15.2, 1.7, 11.3, 14.5], [12952.15, -7301.23, 0.2154, 3.3, 2.3, 11.74, 14.74],
		[12922.83, -7270.1, 2.4789, 5.2, 2.1, 11.74, 14.74], [12933.08, -7207.24, 1.2615, 20.4, 4.7, 11.81, 14.83], [12937.77, -7212.05, 1.2615, 8.4, 1.3, 11.84, 14.78], [12926.02, -7203.2, 1.2615, 6, 6.3, 11.8, 15.04],
		[12930.78, -7214.65, 1.2615, 7.5, 4.2, 11.84, 15.04], [12872.58, -7193.5, -2.2714, 10.9, 5, 11.5, 14.51], [12888.24, -7233.51, -1.2966, 32.3, 7.1, 11.62, 17.07], [12880.46, -7244.72, -1.2966, 6.5, 1.8, 11.71, 15.01],
		[12898.35, -7216.2, -1.2966, 5.3, 4, 11.8, 15.01], [12896.67, -7227.52, -1.2966, 2.4, 5.9, 11.74, 15.01], [12906.84, -7270.47, -2.2058, 4.7, 1.9, 11.74, 14.74], [12854.46, -7268.28, -0.66, 21.5, 6.6, 11.63, 17.3],
		[12857.33, -7272.39, -0.66, 11.4, 3.4, 11.85, 15.1], [12923.29, -7364.62, 2.5614, 14.2, 7.6, 11.4, 17.25], [12912.95, -7365.54, 2.5614, 4.1, 6.6, 11.71, 14.91], [12929.37, -7285.73, -2.2318, 28.3, 7.9, 11.64, 17.21],
		[12940.89, -7292.22, -2.2318, 9.1, 2.3, 11.74, 14.94], [12930.97, -7276.06, -2.2318, 3.2, 6.5, 11.74, 14.94], [12940.87, -7296.36, -2.2318, 2.6, 2.8, 11.74, 14.94], [12954.32, -7249.26, 1.2326, 7.2, 15.3, 11.6, 14.8],
		[12950.35, -7237.83, 1.2326, 7.6, 9.4, 11.67, 14.96], [12953.15, -7243.36, 1.2326, 4.7, 5.2, 11.68, 14.96], [12964.44, -7115.83, 2.4321, 13, 7.8, 11.01, 14.03], [12959.04, -7114.07, 2.4321, 7.1, 1.9, 11.04, 14.24],
		[12959.29, -7111.22, 2.4321, 3, 2.1, 11.04, 14.24], [12942.46, -7225.97, 1.2161, 12.4, 10.1, 11.73, 15.14], [12870.55, -7268.54, -2.2083, 3.3, 2.9, 11.83, 14.85], [12889.81, -7369.45, -2.1825, 16.4, 7.5, 11.41, 17.02],
		[12892.38, -7363.19, -2.1825, 8.9, 3.9, 11.62, 14.89], [12961.64, -7260.63, 1.1991, 16.4, 10.1, 11.61, 14.84], [12951.84, -7257.1, 1.1991, 3.7, 5.6, 11.7, 14.93], [12962.6, -7270.24, 1.1991, 2.2, 5.9, 11.6, 14.93],
		[12956.4, -7263.42, 1.1991, 6.2, 1.7, 11.7, 14.93], [12945.55, -7338.36, 0.9828, 5.1, 2, 11.44, 14.5], [12950.98, -7126.25, 2.4362, 13.1, 12.6, 11.13, 14.29], [12944.13, -7348.06, 2.5432, 29, 7.6, 11.32, 17.03],
		[12958.61, -7341.16, 2.5432, 2.7, 4.7, 11.28, 14.69], [12929.09, -7353.42, 2.5432, 1.9, 6.1, 11.49, 14.69], [12880.62, -7353.17, -2.1316, 19.2, 6, 11.34, 17.07], [12877.58, -7355.85, -2.1316, 14.1, 2, 11.33, 14.87],
		[12880.12, -7343.92, -2.1316, 3, 3, 11.57, 14.87], [12888.86, -7358.21, -2.1316, 1.9, 2.6, 11.67, 14.87], [12923.73, -7139.27, 2.4545, 5, 4.6, 11.41, 14.49], [12897.11, -7258.91, 0.6999, 4, 4.1, 11.94, 14.94],
		[12938.12, -7126.42, 2.4228, 5.3, 4.8, 11.07, 14.24], [12934.73, -7344.23, 0.9865, 7.3, 1.8, 11.53, 14.69], [12972, -7278.62, 1.2327, 13.5, 10.9, 11.51, 14.89], [12930.6, -7221.4, -0.3416, 4.7, 3, 11.84, 14.84],
		[12912.72, -7167.97, 1.7449, 13.6, 9.4, 11.59, 14.74], [12908.14, -7162.55, 1.7449, 4.5, 1.5, 11.56, 14.87], [12945.51, -7300.31, 0.0831, 6, 2.9, 11.74, 14.74], [12929.13, -7309.87, -0.614, 14.8, 7.3, 11.64, 17.07],
		[12929.15, -7318.05, -0.614, 3, 6.1, 11.7, 14.94], [12938.43, -7311.08, -0.614, 2.2, 5.4, 11.72, 14.94], [12963.89, -7095.29, 1.309, 15.7, 11.4, 10.77, 13.98], [12968.93, -7089.54, 1.309, 7.2, 1.3, 10.7, 13.93],
		[12971.84, -7099.82, 1.309, 2.2, 1.6, 10.79, 13.99], [12968.3, -7104.2, 1.309, 3.8, 10.5, 10.8, 14.19], [12954.44, -7094.2, 1.309, 3.1, 6.3, 10.8, 14.19], [12922.35, -7152.21, 2.442, 13.2, 10.6, 11.56, 14.6],
		[12851.64, -7299.96, -0.5907, 10.2, 2.2, 11.56, 14.89], [12870.03, -7256.32, -0.6701, 13.2, 7, 11.63, 16.96], [12871.54, -7249.38, -0.6701, 2.2, 2, 11.65, 14.97], [12862.64, -7256.69, -0.6701, 2.2, 1.6, 11.68, 14.77],
		[12874.55, -7249.8, -0.6701, 2, 6.4, 11.61, 14.97], [12866.27, -7263.83, -0.6701, 1.6, 5.1, 11.77, 14.97], [12851.67, -7313.08, -2.1462, 13.2, 7.3, 11.4, 16.85], [12879.1, -7339.02, -0.5786, 14.8, 5.1, 11.39, 14.39],
		[12840.65, -7296.45, -2.1508, 13.9, 6.8, 11.46, 16.69], [12966.92, -7334.33, 2.5595, 14, 7.6, 11.32, 16.91], [12972.84, -7324.86, 2.5595, 6.3, 5.9, 11.44, 14.64], [12966.26, -7328.6, 2.5595, 4.4, 2.7, 11.44, 14.64],
		[12904.61, -7322, -0.6484, 36.7, 8.6, 11.46, 17.24], [12899.52, -7335.89, -0.6484, 4.2, 7.4, 11.72, 14.97], [12914.85, -7323.59, -0.6484, 2.5, 6.3, 11.7, 14.97], [12901.27, -7332.99, -0.6484, 2.1, 4.9, 11.71, 14.97],
		[12897.63, -7277.58, 0.9505, 4.2, 2.1, 11.74, 14.74], [12895.66, -7204.53, -0.6999, 5, 2, 11.75, 14.76], [12898.1, -7207.18, -0.6898, 4.5, 2.4, 11.72, 14.74], [12983.13, -7314.08, 1.813, 7.2, 13.7, 11.5, 14.68],
		[12986.1, -7309.77, 1.813, 2.6, 7.6, 11.5, 14.84], [12985.99, -7320.4, 1.813, 3.7, 4.9, 11.43, 14.84], [12976.09, -7310.23, 1.813, 4.3, 1.8, 11.64, 14.84], [12928.03, -7356.23, -2.1645, 4.8, 1.5, 11.45, 14.45],
		[12885.92, -7179, -0.7182, 14.7, 7.9, 11.62, 14.87], [12942.5, -7309.5, -2.2008, 6, 2.8, 11.73, 14.74], [12957, -7273.3, 1.2237, 5, 5, 11.6, 14.61], [12945.01, -7303.81, 0.1326, 6.1, 3.2, 11.7, 14.72],
		[12909.15, -7151.8, 2.3984, 4.9, 4.9, 11.51, 14.54], [12936.34, -7236.14, -0.3356, 4.5, 2.6, 11.66, 14.66], [12937.16, -7139.79, 2.4407, 12.4, 9.2, 11.22, 14.5], [12932.56, -7136.21, 2.4407, 3, 2.2, 11.34, 14.63],
		[12865.12, -7318.93, 2.4981, 15, 4.9, 11.31, 14.52], [12862.7, -7181.69, -2.2947, 14.9, 7.4, 11.4, 14.8], [12864.14, -7175.47, -2.2947, 7.5, 3, 11.4, 14.75], [12922.14, -7187.66, 1.2231, 15.8, 10.4, 11.71, 14.88],
		[12917.09, -7191.04, 1.2231, 5.5, 1.4, 11.84, 15.04], [12840.9, -7278.19, -0.6644, 10.6, 5, 11.53, 14.64], [12906.08, -7279.61, 2.4549, 14.4, 7.1, 11.73, 17.14], [12885.96, -7204.79, -2.3162, 13.7, 7, 11.59, 17.09],
		[12890.51, -7201.54, -2.3162, 8.3, 4.1, 11.78, 15.1], [12880.04, -7198.75, -2.3162, 3.2, 4.5, 11.54, 15.1], [12894.08, -7200.9, -2.3162, 4.6, 2, 11.82, 15.1], [12887.61, -7299.36, 2.5004, 34.4, 7.4, 11.61, 17.16],
		[12880.35, -7298.67, 2.5004, 10.8, 2.4, 11.8, 15.03], [12890.66, -7290.91, 2.5004, 7.8, 2.5, 11.8, 15.03], [12876.81, -7298.69, 2.5004, 5.1, 1.8, 11.8, 15.03], [12864.94, -7296.07, -2.2143, 4, 3.9, 11.88, 14.9],
		[12981.08, -7296.97, 1.2776, 7.2, 10.3, 11.58, 14.77], [12984.99, -7301.59, 1.2776, 3.9, 5.5, 11.56, 14.93], [12980.47, -7291.99, 1.2776, 2.7, 5.6, 11.59, 14.93], [12761.15, -7345.82, -0.389, 10.6, 8.97, 11.91, 18.14],
		[12763.63, -7351.88, -0.389, 10.6, 4.13, 12, 15.23], [12755.74, -7349.89, -0.389, 2.5, 4.8, 11.94, 15.23], [12713.77, -7287.83, -0.1927, 4.1, 2.8, 11.55, 14.73], [12758.71, -7290.75, 3.0677, 5.4, 2.5, 12.02, 15.04],
		[12751.37, -7303.01, -1.6586, 15.9, 8.7, 11.64, 17.11], [12776.01, -7287.09, -2.1412, 6.3, 4.4, 11.88, 14.94], [12806.69, -7346.79, 0.9368, 4.4, 8.4, 11.97, 15.02], [12852.6, -7411.64, -2.202, 18.5, 6.5, 11.43, 14.78],
		[12845.3, -7403.85, -2.202, 2.7, 3.7, 11.77, 14.99], [12749.33, -7282.84, -1.6791, 13.9, 9.6, 11.6, 17.33], [12743.14, -7277.73, -1.6791, 2.2, 1.6, 11.71, 15.04], [12749.52, -7274.42, -1.6791, 2.8, 7.4, 11.84, 15.24],
		[12755.39, -7279.82, -1.6791, 2.4, 3.1, 11.91, 15.24], [12754.17, -7328.88, -1.6668, 19.7, 8.9, 11.51, 17.51], [12760.72, -7331.22, -1.6668, 13.2, 3.7, 11.87, 15.24], [12753.54, -7317.69, -1.6668, 2.7, 7.8, 11.52, 14.72],
		[12841.09, -7428.74, 2.416, 8.2, 5.5, 11.32, 14.42], [12833.36, -7421.77, -2.2981, 13.4, 6.5, 11.26, 14.99], [12835.33, -7414.2, -2.2981, 4.5, 6.5, 11.21, 14.52], [12780.97, -7311.56, -0.6464, 21.9, 8.51, 11.81, 17.65],
		[12772.6, -7311.67, -0.6464, 8.4, 1.4, 11.96, 15.3], [12782.45, -7323.4, -0.6464, 9.8, 6.2, 11.92, 17.69], [12784.43, -7316.15, -0.6464, 21.9, 2.99, 11.92, 15.3], [12776.87, -7327.05, -0.6464, 3.5, 3.7, 11.97, 15.3],
		[12805.51, -7341.5, 2.4693, 6.3, 3, 11.97, 15.1], [12804.94, -7272.29, 2.4877, 19.8, 7.6, 11.63, 17.24], [12803.62, -7279.1, 2.4877, 3.2, 1.6, 11.79, 15.04], [12801.52, -7268.23, 2.4877, 12.3, 3, 11.81, 15.04],
		[12863.31, -7227.02, 0.923, 4.7, 2.5, 11.63, 14.65], [12806.24, -7295.35, 0.9899, 21.9, 7, 11.77, 17.34], [12799.21, -7283.76, 0.0997, 5, 2.4, 11.73, 14.74], [12849.32, -7200.39, 0.871, 30.5, 4.8, 11.4, 14.62],
		[12854.82, -7232.73, 2.482, 14.8, 8, 11.61, 16.98], [12855.44, -7223.33, 2.482, 2.1, 6.1, 11.65, 14.85], [12845.43, -7234.82, 2.482, 2.6, 5.6, 11.65, 14.65], [12825.77, -7362.23, 0.8761, 3.9, 2.4, 11.99, 15.01],
		[12869.9, -7390.78, 0.9849, 13.2, 6.6, 11.47, 17.19], [12842.77, -7353.48, 0.9674, 27.8, 6.9, 11.7, 17.3], [12840.28, -7361.33, 0.9674, 4.1, 6.1, 11.8, 15.03], [12871.73, -7399.54, 2.5238, 4.6, 1.7, 11.54, 14.54],
		[12816.63, -7313.61, 0.9908, 17.3, 9.9, 11.82, 17.37], [12818.48, -7305.76, 0.9908, 6.2, 1.8, 11.7, 15.24], [12858.74, -7374.34, 0.9653, 19.2, 8.1, 11.45, 16.97], [12847.9, -7372.12, 0.9653, 3.4, 7.2, 11.7, 14.91],
		[12858.87, -7383.67, 0.9653, 3.5, 2.3, 11.68, 14.91], [12857.77, -7389.75, 2.5454, 3.4, 2.4, 11.79, 14.82], [12850.16, -7367.27, 2.5703, 5, 1.7, 11.71, 14.71], [12806.51, -7250.94, 2.4707, 8, 6.1, 11.81, 14.82],
		[12824.33, -7256.75, 2.4871, 14.5, 7.4, 11.61, 17.01], [12818.23, -7255.13, 2.4871, 7.2, 2.6, 11.75, 14.95], [12817.73, -7352.89, 1.0584, 5.4, 3.2, 12.04, 15.04], [12861.95, -7385.16, 2.5536, 5.1, 1.6, 11.61, 14.68],
		[12829.53, -7247.61, -2.2707, 5, 3.8, 11.67, 14.67], [12840.83, -7380.27, 0.963, 8.3, 3.9, 11.75, 14.75], [12839.19, -7243.24, 2.4805, 16, 7.8, 11.6, 16.83], [12841.78, -7233.62, 2.4805, 2.9, 4.2, 11.64, 14.84],
		[12837.09, -7238.1, 2.4805, 3.6, 2.9, 11.64, 14.84], [12844.76, -7236.24, 2.4805, 1.4, 3.6, 11.64, 14.84], [12873, -7402.36, 2.5589, 5.3, 2.9, 11.5, 14.54], [12830.01, -7330.49, 0.9986, 14, 7.9, 11.67, 17.28],
		[12831.54, -7339.14, 0.9986, 2.2, 5.7, 11.81, 15.08], [12822, -7325.25, 0.9986, 2.5, 4.9, 11.81, 15.08], [12894.33, -7076.82, 2.4469, 33.1, 13.6, 10.89, 14.68], [12903.69, -7080.47, 2.4469, 14.6, 4, 10.75, 14.36],
		[12885.01, -7073.91, 2.4469, 22.7, 2.8, 11.01, 14.23], [12908.62, -7066.47, 2.4469, 2.1, 11.2, 10.88, 14.23], [12676.16, -7191.68, -0.7309, 3.8, 2.5, 11.82, 14.85], [12715.2, -7197.34, 0.8292, 14.8, 7.6, 11.54, 17.21],
		[12706.56, -7193.39, 0.8292, 2.3, 6, 11.7, 14.94], [12719.23, -7205.45, 0.8292, 2.6, 2.6, 11.74, 14.94], [12725.85, -7208.51, -0.7069, 6.2, 3.1, 11.67, 14.7], [12701.81, -7183.71, 0.817, 13.4, 6.9, 11.63, 17.08],
		[12699.6, -7187.78, 0.817, 3.5, 1.9, 11.7, 14.95], [12693.23, -7179.06, -0.7299, 5.1, 2, 11.74, 14.83], [12708.93, -7188.19, -0.723, 4.6, 2.1, 11.6, 14.64], [12662.87, -7172.3, -0.7727, 11.2, 5.3, 11.56, 14.58],
		[12684.7, -7168.32, 0.8067, 15.9, 7.7, 11.7, 17.21], [12677.05, -7162, 0.8067, 3.8, 3.2, 11.73, 15.01], [12723.87, -7205.01, -0.7062, 4.4, 2.1, 11.67, 14.74], [12691.02, -7176.18, -0.6913, 3.7, 2.2, 11.75, 14.8],
		[12728.18, -7226.06, 1.6024, 15.2, 6.8, 11.7, 16.86], [12723.95, -7234.73, 1.6024, 2.4, 5.7, 11.78, 15.04], [12724.02, -7216.77, 1.6024, 1.9, 4.7, 11.7, 15.04], [12601.99, -7222.32, 0.0357, 9.2, 10.7, 11.83, 16.92],
		[12607.66, -7220.32, 0.0357, 2, 6.3, 11.81, 15.1], [12621.99, -7215.51, -0.7799, 12.7, 6.9, 11.57, 17.03], [12621.81, -7223.57, -0.7799, 3.7, 4.3, 11.71, 14.97], [12643.44, -7194.27, -0.756, 40.9, 6.7, 11.52, 16.98],
		[12619.08, -7236.96, -1.7197, 5.9, 5, 11.97, 14.98], [12612.41, -7230.16, -1.6976, 10.4, 2.7, 11.83, 15], [12657.45, -7223.55, -0.5145, 5.3, 2.2, 12, 15.04], [12652, -7132.56, 0.8292, 17.7, 7.5, 11.7, 17.31],
		[12643.66, -7126.57, 0.8292, 2.4, 4.3, 11.84, 15.04], [12657.58, -7140.95, 0.8292, 2.2, 4.4, 11.77, 15.04], [12646.97, -7134.18, 0.8292, 3.5, 2.1, 11.83, 15.04], [12618.4, -7170.84, 0.9949, 9.2, 2.9, 11.72, 14.78],
		[12610.82, -7150, 0.9978, 3.6, 2.6, 11.94, 14.94], [12618.2, -7177.97, 1.0825, 3.5, 2.8, 11.56, 14.68], [12609.2, -7180.64, 2.7347, 13.4, 6.3, 11.56, 16.79], [12636.7, -7115.59, 0.8133, 12.6, 6.6, 11.68, 16.82],
		[12630.64, -7155.43, -2.3127, 3.2, 2.1, 11.77, 14.77], [12645, -7154.35, 2.3884, 10.9, 4.6, 11.59, 14.59], [12635.13, -7132.91, -0.7107, 10.4, 3.7, 11.84, 14.84], [12628.44, -7166.13, 2.4011, 16.6, 6.9, 11.56, 16.75],
		[12623.4, -7163.42, 2.4011, 5.4, 3.9, 11.7, 14.93], [12620.24, -7167.53, 2.4011, 2.6, 2.1, 11.72, 14.93], [12598.41, -7183.88, -3.0703, 5.2, 5.6, 11.63, 14.65], [12650.1, -7457.9, 1.8462, 4.8, 3, 11.6, 14.73],
		[12593.41, -7451.31, -2.8918, 15, 7.1, 11.65, 17.04], [12641.94, -7391.03, -2.8867, 14.7, 8.8, 11.8, 17.43], [12645.93, -7386.23, -2.8867, 9.4, 2.5, 11.9, 15.12], [12638.27, -7383.92, -2.8867, 3.8, 3.1, 11.9, 15.12],
		[12689.57, -7471.8, -2.8501, 5.2, 5.1, 11.6, 14.6], [12668.24, -7470.17, -2.9078, 10.7, 10.7, 11.65, 16.95], [12621.43, -7437.61, 0.2544, 5.1, 4.2, 11.59, 14.59], [12681.08, -7471.72, -2.8918, 10, 7.6, 11.52, 17.1],
		[12682.06, -7466.86, -2.8918, 5.3, 2.3, 11.74, 14.94], [12594.09, -7388.51, -2.8633, 11, 8.3, 11.58, 17.1], [12586.79, -7387.67, -2.8633, 3.5, 5.9, 11.59, 14.94], [12599.12, -7384.9, -2.8633, 3.1, 1.4, 11.74, 14.94],
		[12640.84, -7455.28, -2.8633, 4.9, 5.1, 11.68, 14.69], [12623.69, -7393.6, -2.8998, 15.4, 8.6, 11.62, 17.01], [12628.23, -7388.95, -2.8998, 9, 2.6, 11.8, 15], [12605.35, -7445.36, -2.9038, 3, 3.3, 11.73, 14.73],
		[12626.32, -7450.95, -2.8633, 5.1, 3.4, 11.71, 14.74], [12581.16, -7443.62, -1.8737, 10, 8, 11.55, 17.25], [12656.28, -7446.52, -1.3455, 4.9, 2.8, 11.64, 14.64], [12580.51, -7429.67, -1.3304, 10.5, 8.1, 11.54, 17.16],
		[12601.39, -7438.88, -2.8319, 5.3, 5.2, 11.62, 14.68], [12645.38, -7443.61, 0.245, 5.3, 5, 11.62, 14.63], [12610.31, -7434.66, -1.2813, 4.9, 2.7, 11.73, 14.73], [12633.47, -7440.84, 0.245, 5.3, 5, 11.67, 14.68],
		[12702.6, -7466.09, 1.8473, 15.3, 8.3, 11.62, 17.18], [12607.34, -7391.08, -2.8642, 15, 10.5, 11.55, 17.2], [12655.27, -7467.54, -2.8804, 10.4, 7, 11.64, 16.85], [12621.27, -7458.37, -2.887, 15, 7.1, 11.61, 16.88],
		[12593.32, -7425.06, 0.2544, 5.1, 5.2, 11.64, 14.64], [12814.15, -7543.18, -0.2296, 7.8, 4.8, 10.25, 13.25], [12641.09, -7463.73, -2.8853, 15, 7.5, 11.6, 17.2], [12584.21, -7415.97, -1.2809, 11.9, 8.3, 11.52, 16.87],
		[12590.18, -7414.51, -1.2809, 5.7, 2.3, 11.58, 14.78], [12607.73, -7454.93, -2.9035, 10.5, 7.4, 11.66, 17.25], [12615.99, -7447.98, -2.8771, 5, 3.8, 11.61, 14.65], [12659.6, -7453.77, -2.8737, 5.1, 5.2, 11.63, 14.63],
		[12564.91, -7319.35, 1.8329, 8.5, 5, 11.74, 14.89], [12559.87, -7330.81, 1.8353, 4.7, 4.9, 11.7, 14.74], [12532.06, -7333.68, -2.8686, 5.1, 2.9, 11.78, 14.78], [12523.95, -7324.72, -1.2998, 11.1, 8, 11.75, 16.91],
		[12519.73, -7319.35, -1.2998, 3, 3, 11.8, 15.05], [12528.72, -7328.49, -1.2998, 6.4, 3.2, 11.8, 15.05], [12554.71, -7351.95, 1.8454, 7.3, 5.4, 11.66, 14.74], [12551.6, -7310.52, 0.2663, 19.2, 7.7, 11.88, 17.29],
		[12548.75, -7314.71, 0.2663, 4.7, 1.9, 11.85, 15.24], [12532.13, -7357.65, -1.3215, 11.4, 7.9, 11.71, 17.02], [12537.11, -7360.62, -1.3215, 4.5, 3.2, 11.7, 14.93], [12535.17, -7372.7, -1.313, 11.4, 8, 11.76, 16.99],
		[12539.9, -7375.96, -1.313, 5.1, 2.8, 11.78, 14.98], [12536.03, -7365.74, -1.313, 2.4, 4.3, 11.71, 14.98], [12539.44, -7330.05, -1.2969, 12.6, 5.3, 11.67, 14.7], [12518.06, -7310.6, -1.2852, 2.9, 11.4, 11.88, 15.09],
		[12520.27, -7313.9, -1.2852, 2.2, 5.3, 11.86, 14.74], [12533.13, -7381.3, -2.8135, 4.9, 4, 11.74, 14.74], [12542.92, -7346.28, -1.3075, 14.6, 4.9, 11.63, 14.68], [12537.53, -7388.84, -1.3198, 6.3, 12.1, 11.79, 16.84],
		[12537.76, -7383.53, -1.3198, 4.1, 3.5, 11.8, 15.02], [12540.89, -7385.42, -1.3198, 2, 3.5, 11.8, 15.02], [12529.36, -7342.39, -1.2831, 11.5, 7.9, 11.7, 17.18], [12525.69, -7336.82, -1.2831, 2.9, 2.3, 11.74, 14.94],
		[12534.03, -7346.02, -1.2831, 5.4, 3.1, 11.69, 14.94], [12529.72, -7304.13, 0.2692, 20.2, 8.2, 12.05, 17.47], [12518.38, -7300.12, 0.2692, 3.8, 6.5, 11.93, 15.64], [12533.24, -7310.18, 0.2692, 10.2, 1.6, 12.08, 15.34],
		[12466.48, -7295.45, 0.3522, 12.4, 8.5, 11.72, 16.86], [12422.48, -7208.39, 1.0596, 7, 8.9, 12.01, 17.59], [12427.74, -7206.93, 1.0596, 2.8, 1.7, 12.01, 15.33], [12426.34, -7211.38, 1.0596, 2, 5.1, 12, 15.33],
		[12413.95, -7198.9, 1.0617, 7.2, 9.4, 12, 17.25], [12419.48, -7197.64, 1.0617, 3.2, 1.5, 12.02, 15.24], [12417.5, -7202.19, 1.0617, 2, 6.4, 12, 15.24], [12436.08, -7233.09, 1.0256, 7.1, 9.9, 12.03, 17.49],
		[12434.93, -7228, 1.0256, 2.8, 6.6, 12, 15.29], [12402.39, -7181.31, 1.0526, 13.1, 8.4, 12.01, 15.63], [12486.2, -7324.54, 2.9065, 17.2, 4.8, 11.74, 14.97], [12483.13, -7329.54, 2.9065, 8.9, 3.5, 11.9, 14.92],
		[12447.36, -7273.77, 1.0996, 5.4, 5.8, 11.84, 14.84], [12491.98, -7308.68, 1.3275, 16.7, 7.6, 11.79, 17.04], [12483.74, -7312.22, 1.3275, 13.8, 10.1, 11.89, 15.24], [12464.54, -7334.64, 1.4865, 7.2, 4.7, 12.13, 15.2],
		[12430.41, -7222.64, 1.0479, 7.3, 9.5, 12.02, 17.16], [12429.21, -7217.56, 1.0479, 2.7, 6.5, 12, 15.34], [12425.8, -7226.86, 1.0479, 4.6, 2.7, 12.14, 15.34], [12558.59, -7459.99, 1.257, 12, 5.4, 11.71, 15.46],
		[12553.45, -7452.25, 1.257, 5.9, 6.2, 11.85, 15.13], [12640.66, -7493.36, 0.2637, 10.3, 7.8, 11.59, 17], [12680.91, -7498.6, 0.1457, 10.6, 7.3, 11.6, 17.37], [12677.79, -7503.7, 0.1457, 5.9, 3.7, 11.79, 15.06],
		[12589.21, -7482.12, 1.8379, 9.8, 5.4, 11.64, 14.64], [12552.31, -7422.42, 1.8004, 10.3, 7.9, 11.62, 17.12], [12548.4, -7418.73, 1.8004, 3.3, 1.4, 11.68, 14.88], [12612.63, -7486.09, 0.261, 15.1, 8.8, 11.62, 17.22],
		[12616.98, -7493.26, 0.261, 3, 2.8, 11.7, 14.91], [12569.59, -7357.27, 1.8446, 15.2, 7.8, 11.62, 17.27], [12565.72, -7351.09, 1.8446, 5.4, 3, 11.65, 15], [12563.66, -7361, 1.8446, 4.8, 1.6, 11.76, 15],
		[12546.3, -7411.7, 1.8353, 4.9, 4.9, 11.63, 14.63], [12575.96, -7477.22, 0.2742, 20, 6.2, 11.62, 17.21], [12574.3, -7472.6, 0.2742, 14.3, 1.8, 11.6, 15.01], [12695.32, -7498.67, -1.4181, 10.8, 8.9, 11.64, 16.9],
		[12690.51, -7496.37, -1.4181, 7.5, 1.3, 11.61, 14.96], [12692.27, -7504.68, -1.4181, 2, 3.1, 11.76, 14.96], [12699.45, -7510.87, -1.4262, 10.4, 2.7, 11.75, 14.84], [12618.14, -7500.36, -1.2954, 4.8, 2.7, 11.61, 14.61],
		[12630.74, -7505.09, 0.2838, 5, 4.6, 11.6, 14.62], [12653.94, -7496.47, 0.2537, 11.1, 7.7, 11.53, 16.86], [12650.6, -7501.8, 0.2537, 2.5, 4.3, 11.59, 14.85], [12555.3, -7406.05, 1.8019, 9.4, 10.4, 11.61, 17.21],
		[12561.16, -7401.42, 1.8019, 2.3, 5.3, 11.64, 14.97], [12555.22, -7411.63, 1.8019, 1.5, 7.8, 11.62, 14.97], [12552.95, -7399.64, 1.8019, 2, 4.1, 11.77, 14.97], [12708.77, -7494.95, 0.1377, 10.1, 7.8, 11.61, 17.18],
		[12657.22, -7514.24, 1.8125, 5, 5.8, 11.7, 14.74], [12660.62, -7525.53, 1.7222, 6, 4.6, 11.28, 14.54], [12672, -7513.11, -1.4148, 4.9, 5.3, 11.74, 14.74], [12665.75, -7500.39, -1.407, 12.3, 7.9, 11.61, 16.9],
		[12671.47, -7498.91, -1.407, 7.5, 2.9, 11.64, 14.89], [12535.59, -7412.89, -1.2847, 5.2, 3.5, 11.6, 14.63], [12627.03, -7491.7, 1.8256, 11.9, 10.6, 11.6, 16.78], [12623.63, -7498.97, 1.8256, 3.9, 2.7, 11.63, 14.84],
		[12686, -7510.3, -1.4022, 4.7, 2.6, 11.89, 14.94], [12550.09, -7437.17, 1.2862, 15.3, 5.5, 11.75, 17.33], [12561.02, -7390.5, 1.8376, 15.6, 8.5, 11.68, 17.28], [12556.06, -7388, 1.8376, 3.8, 2.4, 11.81, 15.04],
		[12601.45, -7485.76, -1.2939, 9.9, 5, 11.61, 14.69], [12632.43, -7510.72, 0.2718, 6.3, 3, 11.49, 14.55], [12565.22, -7374.01, 1.8323, 14.6, 8.1, 11.72, 17.1], [12714.58, -7506.61, 0.1171, 5, 5, 11.78, 14.78],
		[12556.53, -7471.7, -0.3281, 4.9, 3.8, 11.58, 14.85], [12752.35, -7053.11, -2.3518, 16.3, 6.3, 11.4, 16.8], [12745.06, -7044.77, -2.3518, 5.8, 4.1, 11.46, 14.74], [12753.26, -7047, -2.3518, 3.3, 3.6, 11.4, 14.74],
		[12695.86, -7068.1, 0.0303, 6.5, 5.8, 11.62, 14.64], [12658.51, -7095.22, -2.3457, 13.4, 7.7, 11.61, 16.71], [12664.82, -7093.59, -2.3457, 3.5, 3.6, 11.69, 14.89], [12672.43, -7109.11, -2.3199, 13.7, 7.4, 11.63, 17.34],
		[12719.78, -7083.3, 0.7854, 15.8, 6.7, 11.6, 16.76], [12711.58, -7082.73, 0.7854, 13.4, 4.1, 11.6, 14.94], [12711.76, -7078.74, 0.7854, 2, 1.8, 11.6, 14.94], [12710.22, -7148.68, -2.2986, 16.4, 7.3, 11.6, 17.26],
		[12719.6, -7151.24, -2.2986, 3.3, 3.3, 11.72, 14.99], [12691.82, -7127.38, -2.3471, 28.5, 8.4, 11.7, 17.24], [12679.61, -7117.65, -2.3471, 2.5, 4.6, 11.7, 15.04], [12672.57, -7097.81, 2.3818, 5.5, 2.8, 11.79, 14.79],
		[12756.14, -7191.42, -2.6345, 13.4, 7.2, 11.51, 17.1], [12764.39, -7194.69, -2.6345, 4.2, 4.9, 11.59, 14.9], [12761.11, -7188.34, -2.6345, 2.7, 3, 11.69, 14.9], [12684.74, -7108.44, 2.3818, 8.3, 3.3, 11.86, 14.86],
		[12739.76, -7094.05, 0.7808, 15.4, 6.6, 11.58, 16.99], [12732.68, -7165.67, -2.2794, 4.1, 4.5, 11.68, 14.68], [12756.67, -7117.71, 0.7565, 26.9, 8.5, 11.62, 17.22], [12796.64, -7152.82, 0.7627, 26.9, 7.9, 11.6, 18],
		[12796.35, -7160.22, 0.7627, 4.1, 3.2, 11.63, 15.03], [12789, -7152.78, 0.7627, 3, 2.6, 11.75, 15.03], [12670.39, -7095.11, 2.3954, 7.2, 2.4, 11.74, 14.74], [12703, -7125.61, 2.3661, 7.1, 2, 11.8, 14.84],
		[12789.66, -7072.61, 0.8243, 5.5, 2.7, 11.31, 14.34], [12731.6, -7098.15, 0.8023, 3.9, 4.1, 11.71, 14.77], [12722.39, -7055.45, 2.3647, 14.4, 8.3, 11.63, 17.06], [12721.74, -7048.94, 2.3647, 6.8, 1.9, 11.77, 14.98],
		[12727.9, -7048.57, 2.3647, 3.1, 4, 11.76, 14.98], [12779.14, -7133.1, 0.794, 16.4, 6.7, 11.6, 16.95], [12722.56, -7161.88, -2.336, 14.1, 7.4, 11.43, 17.05], [12726.17, -7158.13, -2.336, 7.7, 3, 11.72, 14.99],
		[12726.51, -7154.95, -2.336, 3.6, 1.9, 11.78, 14.99], [12735.92, -7175.63, -2.3402, 13.2, 7, 11.46, 17.1], [12739.29, -7172.22, -2.3402, 7.6, 2.6, 11.78, 15.04], [12774.44, -7075.82, -3.1065, 16.3, 6.7, 11.35, 16.75],
		[12784.83, -7076.29, -3.1065, 4.5, 4.3, 11.3, 14.62], [12764.64, -7075.63, -3.1065, 3.3, 4.6, 11.41, 14.62], [12703.31, -7050.09, 2.6254, 4.1, 2.9, 11.68, 14.72], [12705.03, -7136.83, -0.7854, 4.9, 1.7, 11.79, 14.87],
		[12745.2, -7179.2, 2.4009, 4.7, 1.9, 11.76, 14.84], [12799.89, -7104.19, -1.5474, 17, 7.1, 11.32, 16.87], [12817.4, -7090.38, -2.3103, 20, 5.8, 11.28, 14.54], [12805.75, -7107.05, -1.5708, 5.5, 2.5, 11.48, 14.48],
		[12823.33, -7131.28, -2.3005, 26.7, 7.7, 11.37, 17.04], [12834.52, -7140.8, -2.3005, 2.4, 5.3, 11.44, 14.84], [12818.99, -7118.26, -2.3005, 2.3, 3.2, 11.64, 14.84], [12838.89, -7140.93, 2.4442, 6, 3.2, 11.52, 14.54],
		[12852.45, -7121.13, 0.799, 36.3, 7.3, 11.12, 14.89], [12859.67, -7120.17, 0.799, 8, 4.4, 11.36, 14.74], [12846.52, -7106.87, 0.799, 5, 4.1, 11.3, 14.74], [12853.54, -7113.72, 0.799, 4.2, 4.6, 11.34, 14.74],
		[12877.11, -7105.04, 2.3496, 17.5, 8.8, 10.91, 14.86], [12884.81, -7104.57, 2.3496, 6, 1.5, 10.91, 14.14], [12869.26, -7105.45, 2.3496, 5.9, 1.8, 11.2, 14.4], [12838.95, -7079.93, -0.7687, 8.3, 5.7, 11.34, 16.7],
		[12841.9, -7074.85, -0.7687, 3, 2.7, 11.21, 14.54], [12833.65, -7073.92, -0.721, 8.5, 5.7, 11.26, 16.78], [12828.8, -7076.59, -0.721, 2.3, 3.1, 11.34, 14.54], [12836.52, -7068.94, -0.721, 2.4, 2.6, 11.14, 14.54],
		[12827.79, -7068.16, -0.7791, 8.1, 5.5, 11.16, 16.46], [12832.83, -7065.44, -0.7791, 2.9, 2.3, 11.11, 14.45], [12931.78, -7063.2, 0.8176, 8.7, 8.6, 10.42, 15.98], [12920.63, -7055.53, -0.7188, 4.1, 3.6, 10.82, 13.95],
		[12907.38, -7055.05, 0.7799, 12.8, 5.2, 11.02, 14.02], [12900.03, -7046.58, 2.3631, 10.2, 7.3, 10.97, 14.1], [12896.31, -7055.41, 0.8008, 4.2, 4.6, 11.18, 14.2], [12889.86, -7039.12, 0.8064, 13.4, 10.1, 11.02, 14.1],
		[12876.39, -7028.1, -2.3521, 17.3, 10.5, 10.67, 14.29], [12874.14, -7068.32, -2.3429, 11.2, 7.5, 11.03, 16.35], [12875.46, -7062.29, -2.3429, 5.2, 2.8, 11.14, 14.34], [12864.35, -7059.15, -2.3329, 11.5, 9.2, 11.02, 16.35],
		[12866.18, -7052.22, -2.3329, 4, 3, 11.1, 14.34], [12857.67, -7050.13, 2.38, 11.8, 6.5, 11.04, 16.43], [12851.53, -7045, -0.7328, 10.6, 6.4, 10.93, 16.16], [12858.1, -7032.21, -0.7744, 6.3, 5, 10.81, 13.81],
		[12951.19, -7034.34, -2.3562, 5.7, 4.3, 10.54, 13.54], [12938.69, -7021.84, -2.3201, 5.8, 5.1, 10.54, 13.54], [12952.67, -7050.91, -2.3806, 19.9, 7.8, 10.41, 13.76], [12954.31, -7043.97, -2.3806, 8.5, 4.5, 10.54, 13.82],
		[12957.6, -7048.49, -2.3806, 2.5, 2.5, 10.56, 13.82], [12949.67, -7040.94, -2.3806, 2.4, 2.5, 10.51, 13.82], [12938.18, -7035.11, -2.3562, 12.6, 10.1, 10.4, 13.74], [12942.17, -7030.41, -2.3562, 10, 2.2, 10.54, 13.74],
		[12924.43, -7023.45, -2.3438, 12.7, 8.4, 10.3, 13.74], [12927.78, -7018.79, -2.3438, 8.9, 2.9, 10.47, 13.74], [12924.52, -7010.43, 2.4446, 5.5, 4.9, 10.54, 13.54], [12911.39, -7011.31, 2.3021, 10.6, 11.8, 10.32, 13.61],
		[12918.38, -7008.17, 2.3021, 3.4, 5.6, 10.54, 13.74], [12912.94, -7003.9, 2.3021, 2.5, 4, 10.54, 13.74], [12756.14, -7013.91, 0.811, 11.9, 7.9, 11.53, 16.7], [12751.09, -7016.43, 0.811, 3.8, 2.9, 11.5, 14.84],
		[12766.09, -7023.86, 0.8104, 11.3, 8.8, 11.43, 16.75], [12771.5, -7020.99, 0.8104, 8.6, 3, 11.25, 14.74], [12775.84, -7029.83, -0.7773, 8.6, 5.9, 11.35, 16.8], [12772.9, -7034.47, -0.7773, 2.1, 3.4, 11.44, 14.64],
		[12781.09, -7027.18, -0.7773, 2.6, 2.5, 11.29, 14.64], [12806.16, -7012.67, -2.3336, 9.4, 8.3, 10.82, 16.26], [12851.71, -7005.65, 0.8288, 10.8, 8.97, 10.69, 16.16], [12852.8, -6998.35, 0.8288, 5.1, 2.5, 10.65, 14.15],
		[12847.62, -7009.4, 0.8288, 10.8, 2.13, 10.81, 14.15], [12844.6, -7003.69, 0.8288, 1.7, 5.2, 10.94, 14.15], [12849.51, -6998.99, 0.8288, 2, 3.2, 10.83, 14.15], [12839.91, -7015.1, 2.3907, 11, 7.8, 11, 16.19],
		[12843.79, -7018.46, 2.3907, 5.3, 2.4, 10.86, 14.25], [12829.46, -7023.14, 0.8157, 11.1, 8.7, 11.05, 16.34], [12826.77, -7028.08, 0.8157, 8.2, 2, 11.1, 14.33], [12834.2, -7028.02, 0.8157, 2.5, 5.5, 10.94, 14.33],
		[12816, -7035.44, -2.3284, 7.8, 5.3, 11.15, 16.26], [12818.74, -7039.86, -2.3284, 2.4, 3.2, 11.11, 14.41], [12821.33, -7030.55, 0.8425, 7.9, 4.9, 11.12, 16.16], [12824.31, -7034.8, 0.8425, 2.4, 3.7, 11.14, 14.34],
		[12688.11, -7519.09, -1.4601, 7.2, 3, 11.48, 14.83], [12777, -7455.09, -2.9014, 15.1, 9.9, 11.65, 17.09], [12664.83, -7452.57, -1.3218, 6, 4, 11.63, 14.64], [12645.39, -7511.08, -1.3055, 9.5, 2.8, 11.6, 14.72],
		[12969.8, -7309.14, 0.9613, 6.5, 5.7, 11.57, 14.73], [12991.85, -7257.91, -1.5869, 6.1, 4.2, 11.54, 14.64], [12724.6, -7288.28, 1.3633, 7.7, 5.7, 11.63, 17.34], [12726.65, -7298.32, 1.3734, 7.7, 5.7, 11.6, 17.24],
		[12728.65, -7308.42, 1.3734, 7.7, 5.7, 11.61, 17.23], [12729.43, -7319.46, 1.6887, 7.7, 5.8, 11.61, 17.22], [12824.52, -7233.42, 2.4645, 6.5, 4, 11.73, 14.73], [12832.16, -7364.03, 0.9736, 6, 5.8, 11.84, 14.96],
		[12847.4, -7386.7, 0.9068, 8.7, 4.9, 11.74, 14.81], [12855.58, -7288.23, -2.2554, 6.3, 3.7, 11.99, 15.03], [12907.58, -7248.96, -0.7627, 6.2, 4.2, 11.77, 14.83], [12915.1, -7266.2, 1.5708, 7.6, 3, 11.74, 14.74],
		[12920.42, -7246.2, -0.6227, 4.7, 4.8, 11.61, 14.64], [12889.38, -7057.27, -2.3665, 6.7, 3.6, 11.16, 14.16], [12687.53, -7199.35, 0.838, 6, 6.6, 11.74, 14.74], [12735.39, -7132.76, 2.3777, 13.2, 3.6, 11.79, 14.85],
		[12761.59, -7141.66, 0.8058, 10.3, 7.9, 11.61, 17.15], [12798.22, -7089.75, -0.8747, 9.4, 3.3, 11.38, 14.44], [12824.15, -7010.02, -0.7389, 6, 4.7, 10.97, 13.97], [12346.11, -7113.33, -0.6066, 5.9, 4.6, 11.6, 14.61],
		[12350.69, -7098.57, -0.6571, 13.1, 9, 11.52, 14.61], [12355.16, -7126.61, 0.9525, 11.8, 5.1, 11.5, 14.72], [12377.86, -7166.81, 1.0216, 7.9, 4, 11.69, 14.74], [12385.83, -7145.15, 0.9985, 9.3, 12.4, 11.6, 14.97],
		[12393.16, -7154.83, 1.0009, 9.4, 10.7, 11.62, 14.96], [12386.05, -7159.39, 1.0009, 9.4, 6.2, 11.76, 14.96], [12398.63, -7164.85, 0.9985, 9.3, 12.4, 11.65, 15.14],
	],
	"13_-7": [
		[13130.73, -6934.87, 1.8662, 12, 7.4, 6.88, 10.63], [13125.1, -6936.87, 1.8662, 5.1, 2.2, 7.15, 10.52], [13110.74, -6990.74, -2.2832, 8.6, 6.3, 8.43, 13.91], [13113.11, -6995.7, -2.2832, 2, 3.6, 8.41, 11.83],
		[13104.32, -6995.44, 0.8931, 8.5, 6.2, 8.61, 13.8], [13100.1, -6992.42, 0.8931, 1.5, 3.4, 8.67, 11.87], [13109.13, -6998.3, 0.8931, 2, 2.3, 8.59, 11.87], [13031.97, -6930.06, 2.4058, 25.7, 6.3, 7.28, 12.88],
		[13045.81, -6920.77, 2.4058, 6.7, 8.1, 7.1, 12.46], [13027.17, -6929.01, 2.4058, 20, 1.7, 7.46, 11.07], [13042.65, -6914.59, 2.4058, 3.1, 5.3, 7.02, 10.33], [13083.3, -6978.38, -2.2957, 8.4, 8.5, 8.41, 14.01],
		[13075.19, -6955.13, -2.2637, 11.1, 7, 7.98, 13.17], [13080.9, -6959.36, -2.2637, 2.7, 3.6, 8.03, 11.35], [13085.64, -6987.87, -0.6557, 8.2, 7.9, 8.47, 13.66], [13091.63, -6986.22, -0.6557, 3.3, 3.2, 8.64, 11.84],
		[13201.44, -6959.93, -2.4859, 13.1, 3.7, 5.99, 9.2], [13210.24, -6954.4, -2.4859, 29.4, 5.5, 5.65, 8.9], [13211.19, -6988.32, -0.1639, 12.8, 7, 6.24, 9.69], [13026.61, -6915.14, 2.4027, 6.1, 5.4, 7.04, 10.33],
		[13060.04, -6933.39, -2.2509, 8.7, 6.2, 7.68, 13.25],
	],
	"13_-8": [
		[13098.23, -7000.04, -2.2441, 8.6, 6.1, 8.7, 14.3], [13100.24, -7005.28, -2.2441, 2.1, 2.7, 8.77, 11.98], [13091.91, -7005.32, -2.2725, 8.8, 6.7, 8.73, 13.96], [13087.4, -7002, -2.2725, 2.1, 4.1, 8.73, 12.14],
		[13096.88, -7008.26, -2.2725, 2.1, 2.9, 8.85, 12.14], [13073.74, -7020.19, 0.8749, 8.7, 6.4, 9.05, 14.62], [13075.86, -7015.94, 0.8749, 4.7, 2.3, 8.9, 12.54], [13076, -7025.47, 0.8749, 2.3, 3.1, 9.28, 12.54],
		[13012.72, -7011.35, 0.961, 55.9, 7.9, 9.5, 15.53], [12996.28, -6998.99, 0.961, 4.34, 4.9, 9.67, 13.43], [13001.18, -7006, 0.961, 4.34, 4.9, 9.87, 13.43], [13006.02, -7012.92, 0.961, 4.34, 4.9, 9.83, 13.43],
		[13010.85, -7019.85, 0.961, 4.34, 4.9, 9.84, 13.43], [13014.82, -7025.62, 0.961, 1.6, 5, 9.8, 13.03], [12989.72, -6995.09, 0.961, 2.8, 11.2, 9.64, 13.13], [13033.21, -7225.46, -0.057, 43.9, 10.4, 11.24, 16.98],
		[13025.58, -7240.35, 3.0871, 11, 4.7, 11.28, 14.4], [13065.34, -7236.97, -2.0429, 21.1, 4.2, 11.02, 14.33], [13026.3, -7194.54, -3.1305, 27.1, 9, 11.22, 16.67], [13036.07, -7188.15, -3.1305, 3.5, 4, 11.3, 14.54],
		[13031.07, -7187.89, -3.1305, 1.7, 4.4, 11.34, 14.54], [13010.62, -7241.15, 3.0858, 16.1, 5.2, 11.41, 14.51], [13038.69, -7239.5, 3.0965, 13.2, 5, 11.22, 14.24], [13016.89, -7146.67, 0.0384, 26, 10.1, 11.2, 16.71],
		[13018.41, -7152.74, 0.0384, 4.3, 1.9, 11.3, 14.51], [13030.83, -7149.86, 0.0384, 2.1, 3.4, 11.12, 14.51], [13013.32, -7115.11, -0.0789, 25.4, 9.2, 10.78, 16.43], [13011.09, -7109.07, -0.0789, 4.3, 3.2, 10.88, 14.23],
		[13001.23, -7176.6, -3.1128, 27.8, 5.4, 11.2, 14.41], [13030.96, -7169.09, -1.6219, 21.5, 5, 11.14, 14.24], [13018.53, -7177.35, -3.0899, 5.8, 4.8, 11.2, 14.24], [13072.01, -7266.77, 3.1234, 16, 10.3, 11.03, 14.29],
		[13070.55, -7260.74, 3.1234, 5.9, 1.8, 11.25, 14.45], [13004.3, -7268.1, -3.1416, 13.2, 9, 11.43, 14.56], [12995.65, -7265.65, -3.1416, 4.1, 4.3, 11.49, 14.72], [12999.65, -7262.75, -3.1416, 3.7, 1.7, 11.52, 14.72],
		[13038.28, -7264.78, -3.116, 12.7, 10.3, 11.39, 14.73], [13038.08, -7258.82, -3.116, 5.6, 1.6, 11.32, 14.7], [13054.24, -7264.72, 3.1138, 12.4, 9.8, 11.3, 14.69], [13053.11, -7258.2, 3.1138, 3.1, 3.3, 11.26, 14.54],
		[13055.83, -7258.88, 3.1138, 2.3, 1.8, 11.3, 14.54], [13021.8, -7265.15, -3.1416, 13.2, 9.7, 11.43, 14.77], [13017.2, -7258.45, -3.1416, 4, 3.7, 11.42, 14.74], [13023.25, -7259.3, -3.1416, 3.3, 2, 11.42, 14.74],
		[13049.19, -7295.87, -1.5633, 10, 13.3, 11.32, 14.53], [13047.39, -7301.91, -1.5633, 2.1, 9.8, 11.45, 14.69], [13064.61, -7294.92, -1.593, 9.4, 13.5, 11.28, 14.39], [13069.96, -7303.9, -1.593, 8.8, 3.2, 11.32, 14.55],
		[13071.48, -7309.37, -1.593, 2.2, 3.4, 11.35, 14.55], [13018.81, -7313.07, -1.0579, 11.8, 9.5, 11.48, 14.67], [13023.5, -7315.94, -1.0579, 6, 1.5, 11.5, 14.74], [13063.03, -7339.86, -2.8229, 10.2, 5, 11.41, 14.45],
		[13006.32, -7379.61, -0.9432, 6.3, 3.7, 11.61, 14.67], [13074.86, -7334.85, -1.2877, 5.5, 5.6, 11.48, 14.48], [13051.89, -7316.69, 0.3748, 13, 5.2, 11.48, 14.48], [13037.2, -7396.92, -0.8415, 5.7, 6.2, 11.36, 14.54],
		[13007.94, -7366.89, 0.5814, 12.5, 7.4, 11.51, 14.62], [13006.81, -7372.43, 0.5814, 4.7, 3.1, 11.6, 14.83], [13065.63, -7313.2, -1.2188, 5.1, 5.1, 11.42, 14.48], [13006.8, -7408.18, 0.6495, 16.6, 9.3, 11.53, 14.82],
		[13029.58, -7387.74, -0.9037, 9.8, 10, 11.61, 16.87], [13032.48, -7302.37, -0.4219, 13.4, 10.7, 11.41, 14.85], [13038.57, -7297.49, -0.4219, 1.7, 4.8, 11.4, 14.76], [13052.05, -7336.14, -2.8445, 10.2, 4.9, 11.48, 14.48],
		[13018.94, -7379.51, -0.9215, 11.2, 10.2, 11.5, 14.98], [13020.97, -7372.45, -0.9215, 2.5, 4.9, 11.4, 14.77], [13011.78, -7383.31, -0.9215, 3.5, 3.4, 11.56, 14.77], [13036.31, -7334.28, -2.5186, 11.6, 9.9, 11.42, 16.77],
		[13052.03, -7357.16, -2.519, 34.4, 9.2, 11.37, 17.08], [13061.96, -7356.53, -2.519, 8.6, 3.4, 11.5, 14.74], [13011.68, -7324.38, -2.6035, 10.3, 10.9, 11.44, 14.92], [13015.92, -7331.33, -2.6035, 4.1, 3.3, 11.5, 14.75],
		[13079.5, -7379.88, -1.3558, 17.7, 5.6, 11.48, 14.59], [13071.21, -7058.07, -0.2725, 7, 6.4, 9.63, 12.64],
	],
}

## garden walls and hedges: model, from x, z to x, z, brick colour
const FRONTS := {
	"12_-7": [
		[54, 12939.79, -6964.02, 12940.4, -6964.23, 7], [54, 12941.63, -6964.66, 12943.64, -6965.36, 7], [54, 12943.64, -6965.36, 12945.74, -6966.09, 7], [54, 12947.2, -6966.6, 12947.83, -6966.82, 7],
		[54, 12947.83, -6966.82, 12950.19, -6966.79, 7], [54, 12950.19, -6966.79, 12952.54, -6966.76, 7], [54, 12889.99, -6945.25, 12890.55, -6945.46, 5], [54, 12891.76, -6945.93, 12893.76, -6946.91, 5],
		[54, 12893.76, -6946.91, 12895.84, -6947.71, 5], [54, 12897.3, -6948.26, 12897.93, -6948.5, 5], [54, 12897.93, -6948.5, 12900.02, -6949.3, 5], [54, 12900.02, -6949.3, 12902.1, -6950.1, 5],
		[54, 12919.46, -6957.02, 12921.39, -6957.76, 5], [54, 12921.39, -6957.76, 12922.29, -6958.11, 5], [54, 12923.71, -6958.44, 12925.3, -6959.05, 5], [54, 12926.52, -6959.52, 12928.21, -6960.17, 5],
		[54, 12928.21, -6960.17, 12930.54, -6960.85, 5], [54, 12930.54, -6960.85, 12931.13, -6961.08, 5], [54, 12932.34, -6961.55, 12932.67, -6961.68, 5], [54, 12933.89, -6962.14, 12935.04, -6962.59, 5],
		[54, 12935.04, -6962.59, 12937.36, -6963.27, 5], [54, 12850.11, -6970.12, 12849.04, -6969.59, 5], [54, 12818.49, -6990.83, 12820.19, -6988.82, 5], [54, 12820.19, -6988.82, 12822.03, -6986.95, 5],
		[54, 12822.03, -6986.95, 12823.4, -6985.56, 5], [54, 12824.31, -6984.63, 12825.86, -6983.35, 5],
	],
	"12_-8": [
		[54, 12590.97, -7329, 12590.27, -7331.06, 7], [54, 12590.27, -7331.06, 12590.01, -7332.16, 7], [54, 12589.69, -7333.5, 12589.33, -7334.12, 7], [54, 12589.03, -7335.39, 12588.91, -7335.9, 7],
		[54, 12588.91, -7335.9, 12588.13, -7338.3, 7], [54, 12588.13, -7338.3, 12587.35, -7340.69, 7], [54, 12587.35, -7340.69, 12587.22, -7341.21, 7], [54, 12586.92, -7342.47, 12586.57, -7343.09, 7],
		[54, 12586.25, -7344.44, 12585.79, -7345.49, 7], [51, 12590.23, -7371.21, 12590.84, -7368.83, 7], [51, 12590.84, -7368.83, 12591.11, -7367.77, 7], [51, 12591.44, -7366.46, 12591.6, -7365.82, 7],
		[54, 12733.31, -7482.45, 12733.74, -7482.29, 5], [54, 12733.74, -7482.29, 12736.02, -7482.06, 5], [54, 12736.02, -7482.06, 12738.31, -7481.84, 5], [54, 12738.31, -7481.84, 12740.59, -7481.62, 5],
		[54, 12740.59, -7481.62, 12741.02, -7481.45, 5], [54, 12742.33, -7481.36, 12742.88, -7481.4, 5], [51, 12717.77, -7484.34, 12718.34, -7484.22, 7], [51, 12719.68, -7484, 12720.13, -7483.86, 7],
		[51, 12720.13, -7483.86, 12722.47, -7483.58, 7], [51, 12722.47, -7483.58, 12724.82, -7483.29, 7], [51, 12724.82, -7483.29, 12727.16, -7483.01, 7], [51, 12727.16, -7483.01, 12727.58, -7483.07, 7],
		[51, 12640.06, -7419.58, 12640.56, -7419.7, 7], [51, 12640.56, -7419.7, 12642.9, -7420.25, 7], [51, 12642.9, -7420.25, 12645.23, -7420.8, 7], [51, 12645.23, -7420.8, 12647.75, -7420.57, 7],
		[51, 12647.75, -7420.57, 12648.34, -7420.3, 7], [51, 12626.76, -7416.28, 12627.28, -7416.41, 7], [51, 12628.55, -7416.73, 12628.95, -7416.83, 7], [51, 12628.95, -7416.83, 12631.14, -7417.38, 7],
		[51, 12631.14, -7417.38, 12633.33, -7417.94, 7], [51, 12633.33, -7417.94, 12635.52, -7418.49, 7], [51, 12635.52, -7418.49, 12635.93, -7418.59, 7], [52, 12973.1, -7007.21, 12972.92, -7010.26, 5],
		[52, 12972.92, -7010.26, 12973.85, -7012.15, 5], [52, 12974.59, -7013.24, 12975.08, -7013.78, 5], [52, 12975.97, -7014.73, 12977.19, -7016.35, 5], [52, 12977.19, -7016.35, 12978.86, -7018.16, 5],
		[51, 12942.19, -7164.89, 12943.7, -7163.11, 7], [51, 12943.7, -7163.11, 12945.34, -7161.49, 7], [51, 12946.53, -7160.49, 12947.1, -7160.01, 7], [51, 12948.25, -7159.06, 12948.87, -7158.54, 7],
		[51, 12948.87, -7158.54, 12950.51, -7156.92, 7], [51, 12950.51, -7156.92, 12952.28, -7155.44, 7], [51, 12952.28, -7155.44, 12954.04, -7153.97, 7], [51, 12954.04, -7153.97, 12954.66, -7153.45, 7],
		[51, 12955.81, -7152.5, 12956.25, -7151.87, 7], [51, 12957.45, -7150.87, 12959.21, -7149.4, 7], [51, 12959.21, -7149.4, 12960.71, -7148.15, 7], [54, 12938.52, -7194.53, 12939.53, -7196.37, 7],
		[54, 12939.53, -7196.37, 12940.83, -7198.47, 7], [54, 12940.83, -7198.47, 12941.22, -7199.04, 7], [54, 12941.81, -7200.21, 12941.94, -7200.63, 7], [54, 12941.94, -7200.63, 12943.25, -7202.74, 7],
		[54, 12943.25, -7202.74, 12944.36, -7204.9, 7], [54, 12944.36, -7204.9, 12945.16, -7206.09, 7], [54, 12945.74, -7207.27, 12946.96, -7209.11, 7], [54, 12946.96, -7209.11, 12948.07, -7211.27, 7],
		[54, 12948.07, -7211.27, 12949.37, -7213.38, 7], [54, 12840.96, -7269.4, 12841.77, -7268.77, 7], [54, 12842.95, -7267.85, 12844.95, -7266.3, 7], [54, 12844.95, -7266.3, 12846.94, -7264.76, 7],
		[54, 12846.94, -7264.76, 12848.93, -7263.21, 7], [54, 12848.93, -7263.21, 12850.92, -7261.67, 7], [54, 12850.92, -7261.67, 12851.4, -7261.3, 7], [54, 12852.3, -7260.34, 12852.79, -7259.96, 7],
		[54, 12853.99, -7259.03, 12854.79, -7258.41, 7], [54, 12854.79, -7258.41, 12856.78, -7256.87, 7], [54, 12856.78, -7256.87, 12858.77, -7255.32, 7], [54, 12976.47, -7119.47, 12974.94, -7120.79, 5],
		[54, 12974.94, -7120.79, 12973.14, -7122.33, 5], [54, 12973.14, -7122.33, 12972.23, -7123.11, 5], [54, 12971.25, -7123.95, 12969.55, -7125.41, 5], [54, 12969.55, -7125.41, 12967.88, -7127.1, 5],
		[54, 12967.88, -7127.1, 12966.09, -7128.65, 5], [54, 12950.86, -7215.98, 12951, -7216.37, 7], [54, 12951.72, -7217.71, 12952.88, -7219.7, 7], [54, 12952.88, -7219.7, 12954.04, -7221.69, 7],
		[54, 12954.04, -7221.69, 12955.2, -7223.67, 7], [54, 12955.2, -7223.67, 12956.36, -7225.66, 7], [54, 12957.08, -7227, 12957.53, -7227.65, 7], [54, 12889.1, -7380.7, 12888.58, -7379.63, 7],
		[54, 12887.82, -7378.53, 12886.53, -7376.36, 7], [54, 12886.53, -7376.36, 12885.25, -7374.18, 7], [54, 12885.25, -7374.18, 12883.97, -7372.01, 7], [54, 12883.97, -7372.01, 12882.53, -7369.95, 7],
		[54, 12882.53, -7369.95, 12881.25, -7367.78, 7], [51, 12969.02, -7248.3, 12969.58, -7249.18, 7], [51, 12970.31, -7250.5, 12971.59, -7252.7, 7], [51, 12971.59, -7252.7, 12972.88, -7254.9, 7],
		[51, 12972.88, -7254.9, 12973.98, -7257.17, 7], [51, 12973.98, -7257.17, 12975.26, -7259.36, 7], [51, 12975.26, -7259.36, 12976.55, -7261.56, 7], [51, 12977.28, -7262.88, 12977.52, -7263.51, 7],
		[51, 12880.03, -7365.58, 12879.55, -7364.82, 5], [51, 12878.83, -7363.66, 12878.41, -7363, 5], [51, 12877.62, -7361.74, 12876.42, -7359.82, 5], [51, 12876.42, -7359.82, 12875.21, -7357.9, 5],
		[51, 12875.21, -7357.9, 12874.66, -7357.03, 5], [51, 12873.97, -7355.93, 12872.8, -7354.07, 5], [51, 12872.8, -7354.07, 12871.59, -7352.15, 5], [51, 12871.59, -7352.15, 12870.56, -7350.12, 5],
		[51, 12980.08, -7267.99, 12980.54, -7268.7, 7], [51, 12981.27, -7270.17, 12982.46, -7272.34, 7], [51, 12982.46, -7272.34, 12983.84, -7274.46, 7], [51, 12983.84, -7274.46, 12985.03, -7276.64, 7],
		[51, 12985.03, -7276.64, 12986.22, -7278.81, 7], [51, 12987.13, -7280.21, 12987.29, -7280.66, 7], [51, 12930.95, -7163.66, 12930.79, -7164.55, 7], [51, 12929.6, -7169.01, 12929.86, -7170.99, 7],
		[51, 12929.86, -7170.99, 12930.02, -7173.52, 7], [51, 12930.02, -7173.52, 12930.19, -7176.05, 7], [51, 12930.51, -7177.7, 12930.55, -7178.62, 7], [54, 12915.71, -7304.71, 12916.57, -7304.1, 7],
		[54, 12917.63, -7303.35, 12917.88, -7302.93, 7], [54, 12920.34, -7301.2, 12921.08, -7300.43, 7], [54, 12921.08, -7300.43, 12922.95, -7299.11, 7], [54, 12922.95, -7299.11, 12924.71, -7297.63, 7],
		[54, 12924.71, -7297.63, 12926.17, -7295.87, 7], [54, 12926.77, -7294.46, 12926.94, -7292.88, 7], [53, 12974.36, -7084.1, 12974.57, -7084.9, 7], [53, 12974.9, -7086.15, 12975.51, -7088.43, 7],
		[53, 12975.51, -7088.43, 12976.14, -7090.76, 7], [53, 12976.14, -7090.76, 12976.76, -7093.09, 7], [53, 12976.76, -7093.09, 12977.39, -7095.42, 7], [53, 12977.39, -7095.42, 12978.01, -7097.75, 7],
		[53, 12978.39, -7099.15, 12978.64, -7100.09, 7], [51, 12859.54, -7254.68, 12860.4, -7254.26, 5], [51, 12861.42, -7253.19, 12863.3, -7251.7, 5], [51, 12863.3, -7251.7, 12865.18, -7250.21, 5],
		[51, 12865.18, -7250.21, 12867.06, -7248.72, 5], [51, 12867.06, -7248.72, 12868.94, -7247.23, 5], [51, 12868.94, -7247.23, 12869.3, -7246.95, 5], [51, 12870.31, -7246.14, 12870.82, -7245.74, 5],
		[51, 12977.28, -7336.25, 12976.56, -7336.96, 7], [51, 12975.49, -7338.14, 12973.71, -7340.03, 7], [51, 12973.71, -7340.03, 12971.81, -7341.76, 7], [51, 12971.81, -7341.76, 12970.02, -7343.65, 7],
		[51, 12970.02, -7343.65, 12968.24, -7345.55, 7], [51, 12967.06, -7346.56, 12966.63, -7347.08, 7], [52, 12897.34, -7319.22, 12898.06, -7318.68, 5], [52, 12899.09, -7317.9, 12900.63, -7316.74, 5],
		[52, 12900.63, -7316.74, 12902.51, -7315.31, 5], [52, 12902.51, -7315.31, 12904.28, -7313.72, 5], [52, 12904.28, -7313.72, 12906.17, -7312.29, 5], [52, 12906.17, -7312.29, 12907.89, -7310.98, 5],
		[52, 12908.92, -7310.2, 12909.64, -7309.66, 5], [52, 12910.67, -7308.87, 12911.83, -7307.99, 5], [52, 12911.83, -7307.99, 12913.6, -7306.41, 5], [52, 12913.6, -7306.41, 12915.49, -7304.97, 5],
		[54, 12930.37, -7176.02, 12930.42, -7176.74, 5], [54, 12930.51, -7178.17, 12930.96, -7180.59, 5], [54, 12930.96, -7180.59, 12931.98, -7182.81, 5], [54, 12931.98, -7182.81, 12933.18, -7184.96, 5],
		[54, 12933.18, -7184.96, 12934.38, -7187.1, 5], [54, 12934.38, -7187.1, 12935.59, -7189.25, 5], [54, 12936.24, -7190.48, 12936.79, -7191.4, 5], [54, 12922.93, -7287.85, 12921.37, -7287.57, 7],
		[54, 12916.87, -7289.46, 12915.25, -7290.79, 7], [54, 12915.25, -7290.79, 12913.24, -7292.44, 7], [54, 12913.24, -7292.44, 12911.22, -7294.08, 7], [54, 12910.01, -7295.08, 12909.21, -7295.73, 7],
		[53, 12907.58, -7296.94, 12907.08, -7297.32, 5], [53, 12905.96, -7298.15, 12904.17, -7299.73, 5], [53, 12904.17, -7299.73, 12902.27, -7301.15, 5], [53, 12902.27, -7301.15, 12900.37, -7302.57, 5],
		[53, 12900.37, -7302.57, 12898.47, -7303.99, 5], [53, 12898.47, -7303.99, 12897.93, -7304.64, 5], [53, 12896.69, -7305.57, 12896.29, -7305.87, 5], [53, 12895.25, -7306.64, 12894.78, -7306.99, 5],
		[53, 12894.78, -7306.99, 12892.88, -7308.41, 5], [53, 12892.88, -7308.41, 12891.1, -7309.99, 5], [53, 12891.1, -7309.99, 12889.2, -7311.41, 5], [53, 12889.2, -7311.41, 12887.42, -7312.99, 5],
		[53, 12886.1, -7313.97, 12885.51, -7314.41, 5], [53, 12884.46, -7315.2, 12883.61, -7315.83, 5], [53, 12883.61, -7315.83, 12881.83, -7317.41, 5], [53, 12881.83, -7317.41, 12879.93, -7318.83, 5],
		[51, 12992.17, -7289.24, 12993.56, -7291.75, 7], [51, 12993.56, -7291.75, 12993.77, -7292.46, 7], [51, 12994.15, -7293.71, 12994.17, -7294.48, 7], [51, 12994.17, -7294.48, 12994.5, -7296.95, 7],
		[51, 12744.5, -7312.2, 12744.43, -7311.33, 7], [51, 12744.29, -7309.76, 12744.07, -7307.33, 7], [51, 12744.07, -7307.33, 12743.86, -7304.9, 7], [51, 12743.86, -7304.9, 12743.65, -7302.46, 7],
		[51, 12743.65, -7302.46, 12743.63, -7300.01, 7], [51, 12743.63, -7300.01, 12743.42, -7297.58, 7], [51, 12743.28, -7296.01, 12743.2, -7295.14, 7], [51, 12820, -7275.24, 12819.65, -7275.75, 5],
		[51, 12818.91, -7277.08, 12818.52, -7280.41, 5], [51, 12875.11, -7379.1, 12875.43, -7379.59, 5], [51, 12876.08, -7380.92, 12877.4, -7382.92, 5], [51, 12877.4, -7382.92, 12878.73, -7384.92, 5],
		[51, 12878.73, -7384.92, 12879.89, -7387.03, 5], [51, 12879.89, -7387.03, 12881.22, -7389.03, 5], [51, 12882.03, -7390.25, 12882.54, -7391.03, 5], [54, 12846.88, -7333.46, 12847.24, -7333.98, 7],
		[54, 12847.89, -7335.27, 12849.26, -7337.26, 7], [54, 12849.26, -7337.26, 12850.63, -7339.25, 7], [54, 12850.63, -7339.25, 12851.84, -7341.36, 7], [54, 12851.84, -7341.36, 12853.21, -7343.35, 7],
		[54, 12853.21, -7343.35, 12853.63, -7343.95, 7], [54, 12854.2, -7345.13, 12854.42, -7345.45, 7], [54, 12854.42, -7345.45, 12854.64, -7345.77, 7], [54, 12855.38, -7346.84, 12855.79, -7347.44, 7],
		[54, 12855.79, -7347.44, 12857, -7349.54, 7], [54, 12857, -7349.54, 12858.37, -7351.53, 7], [54, 12858.37, -7351.53, 12859.57, -7353.64, 7], [54, 12859.57, -7353.64, 12860.78, -7355.74, 7],
		[54, 12861.59, -7356.92, 12861.99, -7357.84, 7], [51, 12824.34, -7297.91, 12824.7, -7298.46, 5], [51, 12825.42, -7299.55, 12826.69, -7301.49, 5], [51, 12826.69, -7301.49, 12827.79, -7303.53, 5],
		[51, 12827.79, -7303.53, 12829.05, -7305.47, 5], [51, 12829.05, -7305.47, 12829.8, -7306.62, 5], [51, 12830.52, -7307.7, 12830.75, -7308.06, 5], [51, 12831.59, -7309.34, 12832.85, -7311.27, 5],
		[51, 12832.85, -7311.27, 12833.95, -7313.31, 5], [51, 12862.96, -7359.44, 12863.27, -7359.9, 5], [51, 12864.21, -7361.25, 12865.5, -7363.46, 5], [51, 12865.5, -7363.46, 12866.78, -7365.67, 5],
		[51, 12866.78, -7365.67, 12868.23, -7367.77, 5], [51, 12868.23, -7367.77, 12868.98, -7369.19, 5], [51, 12869.72, -7370.26, 12870.07, -7370.76, 5], [51, 12870.81, -7372.19, 12872.26, -7374.28, 5],
		[51, 12872.26, -7374.28, 12873.55, -7376.49, 5], [54, 12836.03, -7259.12, 12835.21, -7259.74, 7], [54, 12834.18, -7260.54, 12832.47, -7261.85, 7], [54, 12832.47, -7261.85, 12830.82, -7263.37, 7],
		[54, 12830.82, -7263.37, 12829.04, -7264.74, 7], [54, 12829.04, -7264.74, 12827.26, -7266.1, 7], [54, 12827.26, -7266.1, 12825.55, -7267.41, 7], [54, 12824.52, -7268.2, 12824.1, -7268.78, 7],
		[54, 12852.36, -7246.17, 12851.46, -7246.87, 5], [54, 12850.42, -7247.68, 12848.48, -7249.19, 5], [54, 12848.48, -7249.19, 12846.54, -7250.7, 5], [54, 12846.54, -7250.7, 12844.6, -7252.2, 5],
		[54, 12844.6, -7252.2, 12842.66, -7253.71, 5], [54, 12842.66, -7253.71, 12840.84, -7255.38, 5], [54, 12839.81, -7256.19, 12839.18, -7256.67, 5], [51, 12836.72, -7317.54, 12837.07, -7318.09, 5],
		[51, 12837.9, -7319.38, 12839.28, -7321.51, 5], [51, 12839.28, -7321.51, 12840.65, -7323.64, 5], [51, 12840.65, -7323.64, 12842.02, -7325.77, 5], [51, 12842.02, -7325.77, 12843.39, -7327.9, 5],
		[51, 12844.22, -7329.19, 12844.76, -7330.03, 5], [54, 12718.27, -7183.68, 12718.99, -7184.45, 7], [54, 12719.86, -7185.41, 12721.36, -7187.05, 7], [54, 12721.36, -7187.05, 12723.05, -7188.6, 7],
		[54, 12723.05, -7188.6, 12724.6, -7190.28, 7], [54, 12724.6, -7190.28, 12726.14, -7191.97, 7], [54, 12726.14, -7191.97, 12727.79, -7193.47, 7], [54, 12728.66, -7194.43, 12729.14, -7194.95, 7],
		[51, 12705.47, -7170.74, 12705.89, -7171.17, 5], [51, 12707.05, -7172.12, 12708.71, -7173.89, 5], [51, 12708.71, -7173.89, 12710.38, -7175.67, 5], [51, 12710.38, -7175.67, 12712.04, -7177.44, 5],
		[51, 12712.04, -7177.44, 12713.85, -7179.08, 5], [54, 12597.38, -7205.5, 12599.97, -7205.79, 7], [54, 12599.97, -7205.79, 12601.1, -7205.43, 7], [54, 12604.12, -7204.34, 12605.24, -7203.98, 7],
		[54, 12605.24, -7203.98, 12607.52, -7203.26, 7], [54, 12602.04, -7205.21, 12602.96, -7204.87, 7], [54, 12604.39, -7204.3, 12606.88, -7203.52, 7], [54, 12606.88, -7203.52, 12609.23, -7202.6, 7],
		[54, 12609.23, -7202.6, 12611.72, -7201.83, 7], [54, 12611.72, -7201.83, 12614.21, -7201.05, 7], [54, 12615.78, -7200.62, 12616.31, -7200.38, 7], [51, 12619.7, -7199.27, 12620.28, -7198.99, 5],
		[51, 12621.83, -7198.63, 12624.22, -7197.75, 5], [51, 12624.22, -7197.75, 12626.33, -7196.58, 5], [51, 12626.33, -7196.58, 12628.03, -7194.98, 5], [51, 12628.03, -7194.98, 12629.73, -7193.38, 5],
		[51, 12629.73, -7193.38, 12630.37, -7192.78, 5], [51, 12631.44, -7191.77, 12631.85, -7191.38, 5], [51, 12632.79, -7190.49, 12633.14, -7190.17, 5], [51, 12633.14, -7190.17, 12634.98, -7188.71, 5],
		[51, 12634.98, -7188.71, 12636.68, -7187.1, 5], [51, 12636.68, -7187.1, 12638.38, -7185.5, 5], [51, 12638.38, -7185.5, 12640.08, -7183.89, 5], [51, 12640.08, -7183.89, 12640.42, -7183.57, 5],
		[51, 12641.37, -7182.68, 12641.78, -7182.29, 5], [51, 12642.85, -7181.28, 12643.48, -7180.68, 5], [51, 12643.48, -7180.68, 12645.19, -7179.08, 5], [51, 12645.19, -7179.08, 12647.03, -7177.62, 5],
		[51, 12647.03, -7177.62, 12648.73, -7176.02, 5], [51, 12648.73, -7176.02, 12650.43, -7174.41, 5], [51, 12651.43, -7173.47, 12652.13, -7172.81, 5], [51, 12654.3, -7118.12, 12654.77, -7118.34, 5],
		[51, 12655.8, -7119.47, 12657.4, -7121.21, 5], [51, 12657.4, -7121.21, 12658.99, -7122.95, 5], [51, 12658.99, -7122.95, 12660.74, -7124.56, 5], [51, 12660.74, -7124.56, 12661.7, -7125.6, 5],
		[51, 12662.57, -7126.56, 12662.89, -7126.9, 5], [51, 12663.93, -7128.04, 12665.67, -7129.65, 5], [51, 12665.67, -7129.65, 12667.27, -7131.39, 5], [54, 12619.96, -7187.17, 12619.16, -7187.72, 7],
		[54, 12617.72, -7188.13, 12615.41, -7188.91, 7], [54, 12615.41, -7188.91, 12613.09, -7189.69, 7], [54, 12613.09, -7189.69, 12610.78, -7190.47, 7], [54, 12610.78, -7190.47, 12608.47, -7191.25, 7],
		[54, 12607.02, -7191.65, 12606.47, -7191.89, 7], [54, 12649.4, -7111.84, 12649.62, -7112.37, 7], [51, 12641.59, -7167.32, 12639.71, -7169.03, 5], [51, 12639.71, -7169.03, 12639.12, -7169.57, 5],
		[51, 12637.04, -7171.47, 12635.96, -7172.47, 5], [51, 12635.96, -7172.47, 12634.08, -7174.18, 5], [51, 12634.08, -7174.18, 12633, -7175.17, 5], [51, 12630.92, -7177.07, 12630.33, -7177.61, 5],
		[51, 12630.33, -7177.61, 12628.71, -7179.09, 5], [54, 12645.04, -7409.3, 12644.6, -7409.19, 7], [54, 12643.18, -7408.81, 12640.98, -7408.24, 7], [54, 12640.98, -7408.24, 12638.78, -7407.67, 7],
		[54, 12638.78, -7407.67, 12636.53, -7407.29, 7], [54, 12636.53, -7407.29, 12634.33, -7406.72, 7], [54, 12634.33, -7406.72, 12632.14, -7406.14, 7], [54, 12630.71, -7405.77, 12629.94, -7405.57, 7],
		[51, 12671.7, -7481.32, 12671.09, -7481.38, 7], [51, 12669.68, -7481.66, 12669.15, -7481.74, 7], [51, 12669.15, -7481.74, 12666.65, -7481.97, 7], [51, 12666.65, -7481.97, 12664.33, -7481.42, 7],
		[51, 12664.33, -7481.42, 12662.06, -7480.67, 7], [51, 12662.06, -7480.67, 12661.58, -7480.56, 7], [51, 12683.07, -7479.14, 12682.63, -7479.24, 7], [51, 12682.63, -7479.24, 12680.22, -7479.65, 7],
		[51, 12680.22, -7479.65, 12677.8, -7480.07, 7], [51, 12677.8, -7480.07, 12675.38, -7480.48, 7], [51, 12675.38, -7480.48, 12674.94, -7480.58, 7], [51, 12673.53, -7480.84, 12672.91, -7481.09, 7],
		[54, 12576.82, -7450.84, 12576.47, -7450.39, 7], [54, 12575.7, -7449.27, 12575.58, -7448.89, 7], [54, 12575.58, -7448.89, 12574.14, -7446.99, 7], [54, 12574.14, -7446.99, 12573.48, -7444.85, 7],
		[54, 12573.48, -7444.85, 12573, -7442.65, 7], [54, 12573, -7442.65, 12572.88, -7442.27, 7], [54, 12572.49, -7441.03, 12572.33, -7440.51, 7], [51, 12572.56, -7433.74, 12572.7, -7433.19, 7],
		[51, 12573.01, -7431.93, 12573.31, -7431.52, 7], [51, 12573.31, -7431.52, 12573.87, -7429.24, 7], [51, 12573.87, -7429.24, 12574.43, -7426.97, 7], [51, 12574.43, -7426.97, 12574.98, -7424.7, 7],
		[51, 12574.98, -7424.7, 12575.29, -7424.29, 7], [51, 12575.6, -7423.02, 12575.74, -7422.47, 7], [51, 12645.79, -7476.38, 12645.34, -7476.26, 7], [51, 12643.89, -7475.88, 12641.65, -7475.3, 7],
		[51, 12641.65, -7475.3, 12639.46, -7474.52, 7], [51, 12639.46, -7474.52, 12637.22, -7473.93, 7], [51, 12637.22, -7473.93, 12634.98, -7473.34, 7], [51, 12634.98, -7473.34, 12632.75, -7472.76, 7],
		[51, 12550.67, -7294.56, 12551.34, -7294.74, 7], [51, 12552.7, -7294.7, 12553.28, -7294.65, 7], [51, 12553.28, -7294.65, 12555.9, -7294.74, 7], [51, 12555.9, -7294.74, 12558.52, -7294.83, 7],
		[51, 12558.52, -7294.83, 12559.1, -7294.79, 7], [51, 12560.46, -7294.74, 12561.19, -7294.73, 7], [51, 12562.65, -7294.72, 12563.81, -7294.83, 7], [51, 12563.81, -7294.83, 12566.14, -7294.63, 7],
		[54, 12519.18, -7358.88, 12519.14, -7358.24, 7], [54, 12519.14, -7358.24, 12518.6, -7355.51, 7], [54, 12518.6, -7355.51, 12518.05, -7352.77, 7], [54, 12518.05, -7352.77, 12517.71, -7350.08, 7],
		[54, 12517.71, -7350.08, 12517.47, -7349.4, 7], [54, 12517.21, -7347.99, 12517.17, -7347.34, 7], [54, 12521.97, -7373.75, 12521.74, -7373.07, 7], [54, 12521.74, -7373.07, 12521.22, -7370.32, 7],
		[54, 12521.22, -7370.32, 12520.7, -7367.58, 7], [54, 12520.7, -7367.58, 12520.38, -7364.89, 7], [54, 12520.38, -7364.89, 12520.14, -7364.21, 7], [54, 12519.89, -7362.8, 12519.86, -7362.15, 7],
		[51, 12520.66, -7388.03, 12520.87, -7387.19, 5], [51, 12521, -7385.89, 12521.42, -7383.42, 5], [51, 12521.42, -7383.42, 12521.85, -7380.95, 5], [51, 12516.36, -7343.16, 12516.34, -7342.51, 5],
		[51, 12516.34, -7342.51, 12515.72, -7339.68, 5], [51, 12515.72, -7339.68, 12515.29, -7336.9, 5], [51, 12515.29, -7336.9, 12514.67, -7334.07, 5], [51, 12514.67, -7334.07, 12514.77, -7333.72, 5],
		[51, 12514.38, -7332.25, 12514.24, -7331.3, 5], [51, 12466.02, -7277, 12466.56, -7278.06, 7], [51, 12467.46, -7279.66, 12468.82, -7282.51, 7], [51, 12468.82, -7282.51, 12470.33, -7284.98, 7],
		[51, 12470.33, -7284.98, 12472.32, -7286.14, 7], [51, 12472.32, -7286.14, 12474.38, -7287.11, 7], [51, 12475.68, -7287.59, 12476.18, -7287.77, 7], [51, 12418.71, -7191.43, 12419.73, -7193.27, 7],
		[51, 12419.73, -7193.27, 12420.75, -7195.09, 7], [51, 12421.39, -7196.23, 12421.78, -7196.93, 7], [51, 12421.78, -7196.93, 12422.8, -7198.77, 7], [51, 12450.01, -7226.26, 12451.44, -7228.22, 7],
		[52, 12500.78, -7297.63, 12500.34, -7300.02, 5], [52, 12500.34, -7300.02, 12500.17, -7301.81, 5], [52, 12500.09, -7303.16, 12499.63, -7305.46, 5], [52, 12499.63, -7305.46, 12499.28, -7308.19, 5],
		[54, 12563.79, -7451.36, 12565.04, -7453.27, 5], [54, 12565.04, -7453.27, 12566.29, -7455.18, 5], [54, 12566.29, -7455.18, 12566.81, -7456.13, 5], [54, 12567.59, -7457.25, 12568.79, -7458.99, 5],
		[54, 12568.79, -7458.99, 12570.04, -7460.9, 5], [54, 12570.04, -7460.9, 12571.75, -7462.29, 5], [54, 12636.83, -7485.49, 12637.37, -7485.64, 7], [54, 12638.63, -7485.98, 12639.05, -7486.09, 7],
		[54, 12639.05, -7486.09, 12641.27, -7486.69, 7], [54, 12641.27, -7486.69, 12643.5, -7487.29, 7], [54, 12643.5, -7487.29, 12645.72, -7487.89, 7], [54, 12645.72, -7487.89, 12646.14, -7488.01, 7],
		[54, 12647.4, -7488.35, 12647.94, -7488.49, 7], [51, 12675.94, -7491.86, 12676.53, -7491.74, 7], [51, 12677.88, -7491.54, 12678.39, -7491.41, 7], [51, 12678.39, -7491.41, 12680.84, -7490.96, 7],
		[51, 12680.84, -7490.96, 12683.29, -7490.51, 7], [51, 12683.29, -7490.51, 12685.74, -7490.06, 7], [51, 12685.74, -7490.06, 12686.25, -7489.94, 7], [51, 12687.6, -7489.73, 12688.19, -7489.61, 7],
		[51, 12564.96, -7419.47, 12564.84, -7420.01, 7], [51, 12564.35, -7421.23, 12564.25, -7421.67, 7], [51, 12564.25, -7421.67, 12563.72, -7423.91, 7], [51, 12563.72, -7423.91, 12563, -7426.1, 7],
		[51, 12563, -7426.1, 12562.48, -7428.34, 7], [51, 12562.48, -7428.34, 12562.38, -7428.77, 7], [51, 12606.54, -7477.32, 12607.33, -7477.53, 7], [51, 12608.79, -7477.92, 12611.04, -7478.52, 7],
		[51, 12611.04, -7478.52, 12613.29, -7479.12, 7], [51, 12613.29, -7479.12, 12615.54, -7479.73, 7], [51, 12615.54, -7479.73, 12617.79, -7480.33, 7], [51, 12617.79, -7480.33, 12620.04, -7480.93, 7],
		[51, 12621.5, -7481.32, 12622.29, -7481.53, 7], [51, 12583.75, -7352.72, 12583.11, -7354.98, 7], [51, 12583.11, -7354.98, 12582.96, -7355.53, 7], [51, 12582.61, -7356.79, 12582.51, -7357.13, 7],
		[51, 12582.16, -7358.39, 12581.85, -7359.49, 7], [51, 12581.85, -7359.49, 12581.21, -7361.75, 7], [51, 12581.21, -7361.75, 12580.9, -7362.85, 7], [51, 12580.55, -7364.1, 12580.45, -7364.45, 7],
		[51, 12580.1, -7365.7, 12579.95, -7366.26, 7], [51, 12579.95, -7366.26, 12579.41, -7368.18, 7], [54, 12649.53, -7488.97, 12650.12, -7489.13, 5], [54, 12651.38, -7489.45, 12651.92, -7489.59, 5],
		[54, 12651.92, -7489.59, 12654.3, -7490.21, 5], [54, 12654.3, -7490.21, 12656.68, -7490.83, 5], [54, 12656.68, -7490.83, 12659.06, -7491.44, 5], [54, 12659.06, -7491.44, 12659.6, -7491.58, 5],
		[54, 12660.86, -7491.91, 12661.44, -7492.06, 5], [51, 12704.19, -7486.84, 12704.75, -7486.72, 7], [51, 12706.09, -7486.5, 12706.53, -7486.36, 7], [51, 12706.53, -7486.36, 12708.88, -7485.88, 7],
		[51, 12708.88, -7485.88, 12711.23, -7485.39, 7], [51, 12711.23, -7485.39, 12713.55, -7485.11, 7], [51, 12713.55, -7485.11, 12713.99, -7484.97, 7], [51, 12715.33, -7484.75, 12715.9, -7484.63, 7],
		[54, 12562.88, -7427.29, 12562, -7430, 5], [54, 12562, -7430, 12561.32, -7432.65, 5], [54, 12561.32, -7432.65, 12560.45, -7435.37, 5], [54, 12560.45, -7435.37, 12560.34, -7437.85, 5],
		[54, 12560.34, -7437.85, 12560.81, -7440.17, 5], [54, 12561.05, -7441.69, 12561.18, -7442.15, 5], [51, 12579, -7369.52, 12578.79, -7370.29, 7], [51, 12578.41, -7371.7, 12577.83, -7373.89, 7],
		[51, 12577.83, -7373.89, 12577.05, -7376.01, 7], [51, 12577.05, -7376.01, 12576.47, -7378.19, 7], [51, 12576.47, -7378.19, 12575.89, -7380.37, 7], [51, 12575.89, -7380.37, 12575.3, -7382.56, 7],
		[51, 12574.92, -7383.97, 12574.81, -7384.4, 7], [54, 12749.28, -7067.98, 12748.56, -7067.54, 7], [54, 12747.62, -7066.6, 12745.72, -7064.96, 7], [54, 12745.72, -7064.96, 12743.82, -7063.33, 7],
		[54, 12743.82, -7063.33, 12741.2, -7062.4, 7], [54, 12657.93, -7106, 12657.13, -7105.46, 7], [51, 12671.79, -7119.87, 12671.13, -7119.16, 5], [51, 12670.1, -7118.06, 12668.26, -7116.37, 5],
		[51, 12668.26, -7116.37, 12666.57, -7114.55, 5], [51, 12666.57, -7114.55, 12664.88, -7112.74, 5], [51, 12664.88, -7112.74, 12663.19, -7110.92, 5], [51, 12662.01, -7109.95, 12661.35, -7109.24, 5],
		[51, 12735.36, -7066, 12735.24, -7069.56, 5], [51, 12735.24, -7069.56, 12736.39, -7071.84, 5], [51, 12736.39, -7071.84, 12738.25, -7073.41, 5], [51, 12739.31, -7074.19, 12739.86, -7074.74, 5],
		[51, 12710.73, -7160, 12709.95, -7159.13, 5], [51, 12709.06, -7158.13, 12707.24, -7156.38, 5], [51, 12707.24, -7156.38, 12705.57, -7154.51, 5], [51, 12705.57, -7154.51, 12703.74, -7152.76, 5],
		[51, 12703.74, -7152.76, 12701.92, -7151.02, 5], [51, 12701.92, -7151.02, 12700.25, -7149.14, 5], [51, 12699.21, -7148.27, 12698.43, -7147.4, 5], [51, 12695.35, -7144.24, 12694.88, -7143.77, 5],
		[51, 12693.86, -7142.73, 12692.12, -7140.96, 5], [51, 12692.12, -7140.96, 12690.39, -7139.2, 5], [51, 12690.39, -7139.2, 12688.66, -7137.43, 5], [51, 12688.66, -7137.43, 12686.92, -7135.66, 5],
		[51, 12686.92, -7135.66, 12686.39, -7135.12, 5], [51, 12685.48, -7134.19, 12685.19, -7133.9, 5], [51, 12685.19, -7133.9, 12684.9, -7133.6, 5], [51, 12683.99, -7132.68, 12683.45, -7132.13, 5],
		[51, 12683.45, -7132.13, 12681.72, -7130.37, 5], [51, 12681.72, -7130.37, 12680.13, -7128.46, 5], [51, 12680.13, -7128.46, 12678.39, -7126.69, 5], [51, 12678.39, -7126.69, 12676.66, -7124.93, 5],
		[51, 12675.64, -7123.89, 12674.93, -7123.16, 5], [52, 12755.86, -7206.25, 12755.33, -7205.95, 5], [52, 12754.33, -7204.71, 12752.49, -7203, 5], [52, 12752.49, -7203, 12750.75, -7201.12, 5],
		[52, 12750.75, -7201.12, 12749.01, -7199.24, 5], [52, 12749.01, -7199.24, 12747.18, -7197.53, 5], [52, 12746.17, -7196.29, 12745.44, -7195.65, 5], [54, 12743.86, -7078.12, 12744.64, -7078.89, 7],
		[54, 12745.56, -7079.81, 12747.37, -7081.31, 7], [54, 12747.37, -7081.31, 12749.19, -7082.84, 7], [54, 12749.19, -7082.84, 12751.02, -7084.37, 7], [54, 12751.02, -7084.37, 12752.85, -7085.89, 7],
		[54, 12752.85, -7085.89, 12754.51, -7087.54, 7], [54, 12755.57, -7088.32, 12756.11, -7088.84, 7], [54, 12760.83, -7092.83, 12761.64, -7093.59, 7], [54, 12762.58, -7094.48, 12764.38, -7095.9, 7],
		[54, 12764.38, -7095.9, 12766.08, -7097.51, 7], [54, 12766.08, -7097.51, 12767.92, -7098.97, 7], [54, 12767.92, -7098.97, 12769.62, -7100.58, 7], [54, 12769.62, -7100.58, 12770.15, -7100.8, 7],
		[54, 12771.1, -7101.69, 12771.46, -7102.04, 7], [54, 12771.46, -7102.04, 12771.83, -7102.38, 7], [54, 12772.78, -7103.28, 12773.17, -7103.65, 7], [54, 12773.17, -7103.65, 12774.87, -7105.25, 7],
		[54, 12774.87, -7105.25, 12776.44, -7107.01, 7], [54, 12776.44, -7107.01, 12778, -7108.76, 7], [54, 12778, -7108.76, 12779.52, -7110.47, 7], [54, 12780.47, -7111.36, 12781.02, -7111.88, 7],
		[54, 12798.26, -7130.79, 12798.95, -7131.45, 7], [54, 12799.95, -7132.4, 12801.51, -7134.17, 7], [54, 12801.51, -7134.17, 12803.06, -7135.93, 7], [54, 12803.06, -7135.93, 12804.75, -7137.55, 7],
		[54, 12804.75, -7137.55, 12806.31, -7139.31, 7], [54, 12806.31, -7139.31, 12806.81, -7139.78, 7], [54, 12807.75, -7140.68, 12808, -7140.93, 7], [54, 12808, -7140.93, 12808.12, -7141.32, 7],
		[54, 12809.06, -7142.21, 12809.56, -7142.69, 7], [54, 12809.56, -7142.69, 12811.11, -7144.45, 7], [54, 12811.11, -7144.45, 12812.67, -7146.21, 7], [54, 12812.67, -7146.21, 12814.36, -7147.83, 7],
		[54, 12814.36, -7147.83, 12815.91, -7149.59, 7], [54, 12816.78, -7150.7, 12817.22, -7151.11, 7], [53, 12738.02, -7062.88, 12737.35, -7063.25, 5], [53, 12737.35, -7063.25, 12735.64, -7065.22, 5],
		[53, 12735.64, -7065.22, 12735.11, -7066.58, 5], [54, 12784.41, -7115.57, 12785.09, -7116.55, 7], [54, 12786.03, -7117.51, 12787.8, -7119.3, 7], [54, 12787.8, -7119.3, 12789.56, -7121.09, 7],
		[54, 12789.56, -7121.09, 12791.18, -7123.03, 7], [54, 12791.18, -7123.03, 12792.94, -7124.82, 7], [54, 12792.94, -7124.82, 12794.7, -7126.61, 7], [54, 12795.5, -7127.71, 12796.08, -7128.3, 7],
		[54, 12735.75, -7185.81, 12735.1, -7185.14, 7], [54, 12734.08, -7184.09, 12732.41, -7182.36, 7], [54, 12732.41, -7182.36, 12730.74, -7180.64, 7], [54, 12730.74, -7180.64, 12729.07, -7178.91, 7],
		[54, 12729.07, -7178.91, 12727.4, -7177.19, 7], [54, 12726.39, -7176.14, 12725.73, -7175.47, 7], [54, 12780.21, -7089.68, 12777.62, -7092, 7], [54, 12777.62, -7092, 12775.17, -7090.51, 7],
		[54, 12775.17, -7090.51, 12772.75, -7088.42, 7], [54, 12772.75, -7088.42, 12770.32, -7086.34, 7], [54, 12770.32, -7086.34, 12767.89, -7084.25, 7], [54, 12766.6, -7083, 12765.46, -7082.16, 7],
		[52, 12827.75, -7146.05, 12827.01, -7145.23, 5], [52, 12826.15, -7144.26, 12824.64, -7142.58, 5], [52, 12824.64, -7142.58, 12823.09, -7140.85, 5], [52, 12823.09, -7140.85, 12821.54, -7139.12, 5],
		[52, 12821.54, -7139.12, 12819.99, -7137.38, 5], [52, 12819.99, -7137.38, 12819.64, -7136.99, 5], [52, 12818.63, -7136.15, 12818.3, -7135.78, 5], [52, 12818.3, -7135.78, 12817.97, -7135.41, 5],
		[52, 12817.1, -7134.45, 12816.75, -7134.05, 5], [52, 12816.75, -7134.05, 12815.2, -7132.32, 5], [52, 12815.2, -7132.32, 12813.5, -7130.72, 5], [52, 12813.5, -7130.72, 12811.95, -7128.99, 5],
		[52, 12811.95, -7128.99, 12810.44, -7127.31, 5], [52, 12809.58, -7126.34, 12808.85, -7125.52, 5], [55, 12869.95, -7134.17, 12868.37, -7135.7, 5], [55, 12868.37, -7135.7, 12866.79, -7137.24, 5],
		[54, 12890.19, -7105.31, 12889.75, -7105.75, 7], [54, 12888.65, -7106.58, 12887.01, -7108.25, 7], [54, 12887.01, -7108.25, 12885.22, -7109.77, 7], [54, 12885.22, -7109.77, 12883.58, -7111.43, 7],
		[54, 12883.58, -7111.43, 12881.8, -7112.96, 7], [54, 12881.8, -7112.96, 12880.16, -7114.62, 7], [54, 12880.16, -7114.62, 12878.61, -7116.19, 7], [54, 12877.69, -7117.12, 12877.16, -7118.23, 7],
		[54, 12393.68, -7134.26, 12394.91, -7136.18, 5], [54, 12394.91, -7136.18, 12395.9, -7137.71, 5], [54, 12396.61, -7138.8, 12397.76, -7140.59, 5], [54, 12397.76, -7140.59, 12399.18, -7142.8, 5],
		[54, 12400.3, -7144.37, 12401.37, -7146.42, 5], [54, 12401.37, -7146.42, 12402.37, -7147.97, 5], [54, 12403.07, -7149.07, 12404.23, -7150.88, 5], [54, 12404.23, -7150.88, 12405.49, -7153.22, 5],
		[54, 12406.15, -7154.18, 12407.38, -7156.09, 7], [54, 12407.38, -7156.09, 12408.2, -7157.74, 7], [54, 12408.9, -7158.83, 12410.05, -7160.61, 7], [54, 12410.05, -7160.61, 12411.31, -7162.93, 7],
	],
	"13_-7": [
		[51, 13050.97, -6938.29, 13050.17, -6938.2, 5], [51, 13048.54, -6938.33, 13047.95, -6938.59, 5], [51, 13046.72, -6939.17, 13045.86, -6939.94, 5], [51, 13045.86, -6939.94, 13044.59, -6942.18, 5],
		[54, 13057.09, -6942.14, 13055.72, -6941.08, 7], [54, 13054.74, -6940.2, 13053.04, -6939.05, 7], [54, 13053.04, -6939.05, 13050.24, -6938.13, 7],
	],
	"13_-8": [
		[51, 13078.55, -7010.18, 13079.75, -7011.94, 5], [51, 13079.75, -7011.94, 13081.19, -7013.97, 5], [51, 13081.19, -7013.97, 13082.33, -7015.34, 5], [51, 13083.17, -7016.34, 13084.51, -7017.64, 5],
		[54, 13004.95, -7312.72, 13005.15, -7311.95, 5], [54, 13005.61, -7310.72, 13005.87, -7310.26, 5], [54, 13005.87, -7310.26, 13006.63, -7307.7, 5], [54, 13006.63, -7307.7, 13007.03, -7304.95, 5],
		[54, 13007.03, -7304.95, 13006.56, -7301.7, 5], [54, 13006.56, -7301.7, 13006.47, -7301.04, 5], [54, 13006.24, -7299.42, 13006.1, -7298.86, 5], [51, 13009.03, -7352.76, 13011.05, -7353.85, 7],
		[51, 13011.05, -7353.85, 13013.06, -7354.94, 7], [51, 13013.06, -7354.94, 13014.12, -7355.39, 7], [51, 13015.21, -7356.11, 13017.21, -7356.94, 7], [51, 13017.21, -7356.94, 13019.23, -7358.03, 7],
		[51, 13019.23, -7358.03, 13020.84, -7359.09, 7], [54, 13027.48, -7357.54, 13025.4, -7356.05, 5], [54, 13025.4, -7356.05, 13023.39, -7354.85, 5], [54, 13022.22, -7354.26, 13021.88, -7354.01, 5],
		[54, 13026.66, -7345.13, 13025.81, -7342.31, 5], [54, 13025.81, -7342.31, 13024.25, -7340.7, 5], [51, 13011.83, -7335.35, 13009.65, -7334.52, 7], [51, 13009.65, -7334.52, 13007.47, -7333.68, 7],
		[51, 13007.47, -7333.68, 13007.14, -7333.25, 7], [51, 13006.13, -7332.42, 13005.8, -7331.99, 7], [51, 13005.8, -7331.99, 13004.13, -7330.29, 7], [51, 13004.13, -7330.29, 13002.36, -7328.77, 7],
	],
}

## front paths and drives: from x, z to x, z, width, kind
const PATHS := {
	"12_-7": [
		[12943.27, -6975.92, 12946.62, -6966.29, 1.05, 0], [12938.85, -6970.68, 12941.08, -6964.26, 1.05, 0], [12935.08, -6972.97, 12938.47, -6963.24, 2.8, 2], [12877.18, -6943.24, 12878.79, -6940.48, 1.05, 0],
		[12873.91, -6937.86, 12874.21, -6937.34, 1.05, 0], [12910.06, -6962.68, 12913.34, -6954.29, 1.05, 0], [12904.82, -6956.76, 12906.86, -6951.55, 1.05, 0], [12900.98, -6959.02, 12904.29, -6950.54, 2.8, 1],
		[12894.51, -6953.73, 12896.8, -6947.75, 1.05, 0], [12890.26, -6948.03, 12891.26, -6945.42, 1.05, 0], [12886.37, -6950.5, 12888.69, -6944.43, 2.8, 1], [12928.54, -6969.62, 12931.85, -6961.04, 1.05, 0],
		[12930.09, -6970.22, 12933.39, -6961.63, 1.05, 0], [12921.17, -6962.82, 12923.04, -6957.97, 1.05, 0], [12924.11, -6963.96, 12925.98, -6959.1, 1.05, 0], [12915.05, -6964.32, 12918.17, -6956.2, 2.8, 1],
		[12894.17, -7003.43, 12890.53, -7007.14, 1.05, 0], [12888.24, -6997.76, 12882.85, -7003.26, 2.8, 1], [12881.38, -6991.11, 12874.84, -6997.3, 1.05, 0], [12875.64, -6985.19, 12869.46, -6991.03, 2.8, 2],
		[12851.66, -6966.12, 12848.22, -6969.48, 1.05, 0], [12828.69, -6960.31, 12834.63, -6966.25, 1.05, 0], [12822.01, -6966.98, 12824.98, -6969.95, 1.05, 0], [12830.44, -6958.69, 12836.88, -6965.13, 2.8, 2],
		[12817.02, -6968.08, 12821.33, -6972.81, 1.05, 0], [12809.52, -6974.91, 12813.83, -6979.64, 1.05, 0], [12807.8, -6976.62, 12812.17, -6981.43, 2.8, 2], [12833.55, -6989.92, 12826.1, -6982.66, 1.05, 0],
		[12824.89, -6998.65, 12817.52, -6991.46, 2.8, 1], [12825.64, -6986.85, 12823.64, -6984.89, 1.05, 0], [12964.66, -6971.88, 12967.98, -6963.95, 1.05, 0], [12966.59, -6972.69, 12971.15, -6961.81, 1.05, 0],
		[12968.91, -6973.55, 12974.83, -6959.45, 2.8, 1],
	],
	"12_-8": [
		[12579.45, -7330.3, 12590.15, -7332.86, 1.05, 0], [12578.97, -7332.31, 12589.47, -7334.82, 1.05, 0], [12577.25, -7339.49, 12587.36, -7341.91, 1.05, 0], [12576.77, -7341.5, 12586.69, -7343.87, 1.05, 0],
		[12580.81, -7325.03, 12591.8, -7327.66, 2.8, 2], [12593.3, -7367.66, 12590.98, -7367.07, 1.05, 0], [12593.8, -7365.71, 12591.47, -7365.12, 1.05, 0], [12595.58, -7358.75, 12593.64, -7358.26, 1.05, 0],
		[12596.08, -7356.8, 12594.14, -7356.31, 1.05, 0], [12805.1, -7475.8, 12795.21, -7473.31, 1.05, 0], [12805.57, -7473.51, 12793.26, -7470.4, 2.8, 1], [12810.45, -7461.15, 12796.08, -7474.78, 1.05, 0],
		[12808.74, -7459.5, 12794.74, -7472.78, 2.8, 1], [12758.72, -7486.11, 12759.48, -7479.15, 1.05, 0], [12767.58, -7487.07, 12768.55, -7478.12, 1.05, 0], [12756.4, -7485.75, 12757.08, -7479.49, 2.8, 1],
		[12746.02, -7488.4, 12746.72, -7480.63, 1.05, 0], [12754.72, -7489.18, 12755.58, -7479.62, 1.05, 0], [12743.71, -7488.09, 12744.36, -7480.82, 2.8, 1], [12732.04, -7490.28, 12732.68, -7482.1, 1.05, 0],
		[12740.93, -7490.97, 12741.69, -7481.2, 1.05, 0], [12729.71, -7489.99, 12730.31, -7482.32, 2.8, 1], [12718.32, -7489.16, 12719.05, -7483.81, 1.05, 0], [12727.23, -7490.39, 12728.29, -7482.66, 1.05, 0],
		[12729.57, -7490.61, 12730.7, -7482.39, 2.8, 2], [12729.06, -7468.64, 12728.49, -7468.46, 1.05, 0], [12732.85, -7456.39, 12731.9, -7456.09, 1.05, 0], [12733.32, -7452.7, 12732.74, -7452.55, 1.05, 0],
		[12760.95, -7465.38, 12760.02, -7468.44, 1.05, 0], [12752.84, -7462.94, 12750.88, -7469.45, 1.05, 0], [12750.59, -7462.36, 12748.37, -7469.74, 2.8, 1], [12796.06, -7445.48, 12800.7, -7450.17, 1.05, 0],
		[12789.28, -7452.17, 12793.92, -7456.87, 1.05, 0], [12797.83, -7443.87, 12802.39, -7448.5, 2.8, 1], [12797.94, -7433.6, 12802.22, -7429.39, 1.05, 0], [12795.62, -7431.1, 12799.97, -7426.82, 2.8, 1],
		[12788.3, -7488.68, 12790.13, -7473.39, 1.05, 0], [12790.91, -7488.99, 12792.38, -7476.68, 1.05, 0], [12772.86, -7485.52, 12773.81, -7477.58, 1.05, 0], [12777.73, -7486.11, 12778.8, -7477.17, 1.05, 0],
		[12770.01, -7486.39, 12771.02, -7477.95, 2.8, 1], [12612.99, -7329.14, 12614.53, -7323.34, 1.05, 0], [12615.44, -7329.69, 12616.95, -7323.99, 2.8, 1], [12719.91, -7421.22, 12729.57, -7423.83, 1.05, 0],
		[12716.38, -7434.29, 12726.04, -7436.9, 1.05, 0], [12720.7, -7418.71, 12731.99, -7421.76, 2.8, 1], [12714.29, -7440.51, 12724.29, -7443.35, 1.05, 0], [12713.7, -7442.56, 12723.71, -7445.41, 1.05, 0],
		[12711.62, -7449.89, 12721.82, -7452.79, 1.05, 0], [12711.04, -7451.94, 12721.23, -7454.84, 1.05, 0], [12715.9, -7435.19, 12725.81, -7438.01, 2.8, 1], [12647.66, -7429.14, 12649.89, -7418.88, 2.8, 2],
		[12637.48, -7427.7, 12639.5, -7419.14, 1.05, 0], [12646.75, -7429.89, 12649.23, -7419.38, 1.05, 0], [12635.18, -7427.06, 12637.17, -7418.59, 2.8, 2], [12625.78, -7425, 12627.99, -7416.28, 1.05, 0],
		[12634.43, -7427.19, 12636.63, -7418.46, 1.05, 0], [12636.72, -7427.66, 12638.9, -7419.03, 2.8, 2], [12601.4, -7418.52, 12603.18, -7410.52, 1.05, 0], [12611.13, -7420.69, 12612.91, -7412.69, 1.05, 0],
		[12613.51, -7421.12, 12615.27, -7413.22, 2.8, 2], [12746.14, -7441.13, 12736.48, -7438.55, 1.05, 0], [12748.6, -7431.92, 12738.94, -7429.34, 1.05, 0], [12745.43, -7443.41, 12735.87, -7440.85, 2.8, 1],
		[12752.14, -7428.4, 12738.98, -7424.27, 1.05, 0], [12968.93, -7017.58, 12974.37, -7012.56, 1.05, 0], [12970.31, -7019.07, 12975.74, -7014.05, 1.05, 0], [12964.74, -7012.9, 12981.85, -6997.08, 2.8, 1],
		[12994.19, -7038.68, 12995.67, -7037.66, 1.05, 0], [12956.97, -7007.39, 12971.26, -7002.22, 1.05, 0], [12957.12, -7003.1, 12974.8, -6996.7, 1.05, 0], [12959.67, -7014.56, 12973.12, -7009.7, 2.8, 1],
		[12949.56, -7165.13, 12945.84, -7160.67, 1.05, 0], [12951.27, -7163.7, 12947.56, -7159.25, 1.05, 0], [12958.81, -7157.42, 12954.97, -7152.81, 1.05, 0], [12960.53, -7155.99, 12956.56, -7151.22, 1.05, 0],
		[12965.58, -7151.65, 12961.67, -7146.96, 2.8, 2], [12976.33, -7140.11, 12976.65, -7133.92, 1.05, 0], [12978.11, -7140.2, 12978.53, -7132.21, 1.05, 0], [12985.95, -7140.61, 12986.77, -7125.04, 1.05, 0],
		[12987.73, -7140.71, 12988.71, -7122.13, 1.05, 0], [12984.56, -7227.62, 12983.93, -7215.64, 1.05, 0], [12986.54, -7227.52, 12985.84, -7214.13, 1.05, 0], [12995.29, -7227.06, 12994.39, -7209.88, 1.05, 0],
		[12998, -7224.21, 12997.21, -7209.23, 1.05, 0], [12978.43, -7227.84, 12978.01, -7219.95, 2.8, 1], [12989.34, -7192.67, 12994.54, -7199.01, 1.05, 0], [12987.65, -7194.06, 12992.09, -7199.47, 1.05, 0],
		[12980.22, -7200.16, 12982.76, -7203.25, 1.05, 0], [12978.53, -7201.55, 12981.07, -7204.64, 1.05, 0], [12971.1, -7207.65, 12973.26, -7210.28, 1.05, 0], [12969.41, -7209.04, 12971.57, -7211.66, 1.05, 0],
		[12994.47, -7188.59, 13002.02, -7197.79, 2.8, 1], [12990.43, -7355.24, 12998.18, -7346.61, 1.05, 0], [12986.05, -7351.17, 12992.66, -7343.8, 2.8, 1], [12803.01, -7038.69, 12811.32, -7046.93, 2.8, 1],
		[12934.09, -7202, 12941.71, -7199.56, 1.05, 0], [12937.73, -7209.15, 12945.74, -7206.59, 1.05, 0], [12931.97, -7195.05, 12938.16, -7193.08, 2.8, 2], [12883.49, -7236.53, 12882.34, -7236.21, 1.05, 0],
		[12886.99, -7224.1, 12886.22, -7223.88, 1.05, 0], [12887.51, -7222.24, 12886.36, -7221.91, 1.05, 0], [12878.82, -7246.49, 12871.89, -7244.54, 1.05, 0], [12844.67, -7271.46, 12842.1, -7268.14, 1.05, 0],
		[12854.3, -7263.98, 12851.73, -7260.66, 1.05, 0], [12855.99, -7262.67, 12853.3, -7259.19, 1.05, 0], [12930.53, -7364.66, 12933.93, -7369.84, 1.05, 0], [12920.43, -7371.28, 12924.05, -7376.8, 1.05, 0],
		[12932.94, -7363.2, 12936.28, -7368.3, 2.8, 1], [12926.75, -7289.11, 12925.64, -7289.97, 1.05, 0], [12925.45, -7287.44, 12924.03, -7288.54, 1.05, 0], [12961.72, -7246.65, 12967.38, -7244.66, 1.05, 0],
		[12967.51, -7118.6, 12971.94, -7123.76, 1.05, 0], [12973.44, -7113.64, 12977.8, -7118.72, 2.8, 1], [12945.51, -7219.09, 12951.7, -7216.8, 1.05, 0], [12949.26, -7229.21, 12957.13, -7226.29, 1.05, 0],
		[12944.71, -7216.66, 12950.44, -7214.54, 2.8, 2], [12890.59, -7377.43, 12887.97, -7379.27, 1.05, 0], [12882.57, -7366.01, 12880.61, -7367.39, 1.05, 0], [12963.94, -7252.07, 12970.09, -7249.68, 1.05, 0],
		[12969.12, -7265.36, 12977.14, -7262.24, 1.05, 0], [12970.24, -7267.95, 12978.53, -7264.72, 2.8, 2], [12959.49, -7127.55, 12962.99, -7131.66, 1.05, 0], [12950.91, -7134.86, 12954.54, -7139.12, 1.05, 0],
		[12961.58, -7125.9, 12965.02, -7129.93, 2.8, 1], [12957.47, -7343.81, 12962.2, -7350.75, 1.05, 0], [12947.28, -7350.76, 12952.01, -7357.7, 1.05, 0], [12945.49, -7351.98, 12950.22, -7358.92, 1.05, 0],
		[12935.3, -7358.92, 12940.03, -7365.86, 1.05, 0], [12933.02, -7360.6, 12937.69, -7367.46, 2.8, 1], [12882.51, -7362.19, 12878.95, -7364.42, 1.05, 0], [12879.67, -7361.44, 12877.81, -7362.61, 1.05, 0],
		[12875.93, -7355.47, 12874.06, -7356.64, 1.05, 0], [12975.38, -7271.21, 12981.04, -7269.22, 1.05, 0], [12979.28, -7282.28, 12987.01, -7279.56, 1.05, 0], [12980.24, -7284.73, 12988.26, -7281.91, 2.8, 2],
		[12918.56, -7163.06, 12930.78, -7165.21, 1.05, 0], [12916.54, -7174.58, 12930.72, -7177.08, 1.05, 0], [12918.24, -7165.49, 12930.15, -7167.59, 2.8, 2], [12921.77, -7310.35, 12916.93, -7303.48, 1.05, 0],
		[12932.06, -7303.09, 12926.41, -7295.08, 1.05, 0], [12923.83, -7308.77, 12918.94, -7301.82, 2.8, 2], [12969.13, -7087.03, 12975.12, -7085.42, 1.05, 0], [12972.91, -7099.94, 12978.51, -7098.44, 1.05, 0],
		[12967.21, -7084.46, 12974.26, -7082.57, 2.8, 2], [12930.24, -7152.76, 12933.84, -7157.04, 1.05, 0], [12921.55, -7160.07, 12929.92, -7170.02, 1.05, 0], [12932.34, -7151.12, 12935.89, -7155.32, 2.8, 1],
		[12871.11, -7248.19, 12869.62, -7246.31, 1.05, 0], [12862.33, -7255.66, 12860.59, -7253.46, 1.05, 0], [12974.09, -7334.39, 12976.29, -7337.74, 1.05, 0], [12964.14, -7340.94, 12967.77, -7346.45, 1.05, 0],
		[12961.86, -7342.56, 12965.65, -7348.33, 2.8, 2], [12888.14, -7328.83, 12886.93, -7327.24, 1.05, 0], [12898.09, -7321.29, 12896.65, -7319.38, 1.05, 0], [12899.84, -7319.97, 12898.39, -7318.05, 1.05, 0],
		[12909.8, -7312.42, 12908.23, -7310.35, 1.05, 0], [12911.54, -7311.1, 12909.97, -7309.03, 1.05, 0], [12989.97, -7315.77, 12991.91, -7316.25, 1.05, 0], [12944.33, -7140.02, 12948.2, -7144.61, 1.05, 0],
		[12936.17, -7146.9, 12940.17, -7151.64, 1.05, 0], [12934.24, -7148.67, 12938.17, -7153.33, 2.8, 1], [12924.9, -7179.43, 12930.73, -7177.32, 1.05, 0], [12929.54, -7192.22, 12936.31, -7189.76, 1.05, 0],
		[12924.03, -7176.72, 12930.51, -7174.37, 2.8, 1], [12913.2, -7278.63, 12920.68, -7287.75, 1.05, 0], [12903.73, -7286.4, 12910.7, -7294.9, 1.05, 0], [12911.31, -7280.31, 12918.22, -7288.74, 2.8, 2],
		[12887.19, -7211.58, 12884.84, -7213.75, 1.05, 0], [12879.29, -7203.01, 12878.41, -7203.83, 1.05, 0], [12902.91, -7292.82, 12906.73, -7297.95, 1.05, 0], [12893.52, -7299.82, 12897.59, -7305.27, 1.05, 0],
		[12891.88, -7301.05, 12895.95, -7306.5, 1.05, 0], [12882.5, -7308.05, 12886.8, -7313.82, 1.05, 0], [12880.85, -7309.28, 12885.16, -7315.05, 1.05, 0], [12905.19, -7291.24, 12908.96, -7296.28, 2.8, 1],
		[12986.21, -7295.43, 12994.25, -7293, 1.05, 0], [12987.85, -7300.52, 12995.03, -7298.35, 2.8, 2], [12747.46, -7310.41, 12744.07, -7310.71, 1.05, 0], [12746.22, -7296.4, 12743.04, -7296.68, 1.05, 0],
		[12745.02, -7289.49, 12741.84, -7289.84, 1.05, 0], [12742.1, -7277.44, 12739.32, -7277.74, 1.05, 0], [12749.92, -7333.31, 12743.15, -7333.96, 1.05, 0], [12749.31, -7326.99, 12744.34, -7327.47, 1.05, 0],
		[12748.71, -7320.72, 12744.93, -7321.08, 1.05, 0], [12750.55, -7340.89, 12740.7, -7341.83, 2.8, 1], [12834.62, -7428.37, 12826.55, -7435.55, 1.05, 0], [12826.95, -7419.76, 12818.89, -7426.94, 1.05, 0],
		[12825.09, -7417.82, 12817.1, -7424.93, 2.8, 2], [12781.7, -7305.43, 12777.73, -7300.16, 1.05, 0], [12783.61, -7303.99, 12777.23, -7295.52, 1.05, 0], [12814.45, -7270.04, 12819.44, -7276.55, 1.05, 0],
		[12816.69, -7268.45, 12821, -7274.09, 2.8, 1], [12803.77, -7284.84, 12821.49, -7273.21, 1.05, 0], [12808.89, -7292.64, 12818.92, -7286.05, 1.05, 0], [12809.78, -7294, 12818.97, -7287.96, 1.05, 0],
		[12814.9, -7301.79, 12823.59, -7296.09, 1.05, 0], [12806.41, -7288.69, 12818.7, -7280.62, 2.8, 1], [12862.37, -7232.19, 12865.43, -7236.14, 1.05, 0], [12852.42, -7239.91, 12855.61, -7244.02, 1.05, 0],
		[12850.22, -7241.74, 12853.35, -7245.77, 2.8, 2], [12869.71, -7384.16, 12876.04, -7379.96, 1.05, 0], [12875.92, -7393.52, 12881.92, -7389.54, 1.05, 0], [12868.28, -7381.83, 12874.53, -7377.68, 2.8, 1],
		[12838.47, -7340.82, 12847.86, -7334.35, 1.05, 0], [12845.18, -7350.55, 12854.24, -7344.31, 1.05, 0], [12846.36, -7352.26, 12855.25, -7346.13, 1.05, 0], [12853.07, -7362, 12861.47, -7356.21, 1.05, 0],
		[12836.97, -7338.47, 12846.28, -7332.05, 2.8, 1], [12822.05, -7312.47, 12830.41, -7306.99, 1.05, 0], [12822.99, -7313.91, 12831.36, -7308.43, 1.05, 0], [12818.28, -7303.44, 12825.31, -7298.84, 1.05, 0],
		[12815.32, -7302.03, 12823.77, -7296.49, 2.8, 1], [12857.31, -7364.81, 12863.89, -7360.26, 1.05, 0], [12863.51, -7373.77, 12869.59, -7369.56, 1.05, 0], [12864.6, -7375.34, 12870.68, -7371.13, 1.05, 0],
		[12855.85, -7362.53, 12862.51, -7357.92, 2.8, 1], [12831.59, -7256.09, 12834.88, -7260.38, 1.05, 0], [12821.81, -7263.6, 12825.22, -7268.05, 1.05, 0], [12819.62, -7265.41, 12823.33, -7270.25, 2.8, 2],
		[12847.08, -7242.3, 12851.13, -7247.51, 1.05, 0], [12836.33, -7250.66, 12840.51, -7256.02, 1.05, 0], [12834.07, -7252.54, 12838.18, -7257.83, 2.8, 1], [12830.28, -7323.24, 12837.68, -7318.47, 1.05, 0],
		[12836.73, -7333.25, 12844.13, -7328.48, 1.05, 0], [12828.85, -7320.83, 12836.16, -7316.12, 2.8, 1], [12907.17, -7080.44, 12911.01, -7085.05, 1.4, 0], [12713.89, -7190, 12719.65, -7184.73, 1.05, 0],
		[12722.4, -7199.28, 12728.45, -7193.75, 1.05, 0], [12724.4, -7201.32, 12730.37, -7195.85, 2.8, 2], [12700.57, -7177.05, 12706.69, -7171.31, 1.05, 0], [12708.37, -7185.37, 12714.64, -7179.48, 1.05, 0],
		[12698.76, -7174.98, 12704.67, -7169.44, 2.8, 1], [12682.94, -7160.64, 12689.73, -7154.13, 1.05, 0], [12692.3, -7170.4, 12699.23, -7163.76, 1.05, 0], [12694.4, -7172.45, 12701.26, -7165.88, 2.8, 1],
		[12731.98, -7219.71, 12754.37, -7220.42, 1.05, 0], [12732.17, -7216.83, 12751.46, -7217.44, 2.8, 2], [12601.34, -7216.74, 12601.76, -7204.95, 1.05, 0], [12603.02, -7216.8, 12603.47, -7204.41, 1.05, 0],
		[12608.53, -7216.9, 12609.05, -7202.41, 2.8, 2], [12615.58, -7216.71, 12603.35, -7204.34, 1.05, 0], [12623.27, -7209.11, 12614.83, -7200.58, 1.05, 0], [12625.11, -7207.14, 12617.73, -7199.68, 2.8, 2],
		[12626.86, -7205.02, 12620.82, -7198.62, 1.05, 0], [12635.3, -7197.06, 12630.64, -7192.11, 1.05, 0], [12636.78, -7195.67, 12632.12, -7190.72, 1.05, 0], [12645.22, -7187.71, 12640.69, -7182.91, 1.05, 0],
		[12646.7, -7186.31, 12642.17, -7181.51, 1.05, 0], [12655.14, -7178.35, 12650.75, -7173.7, 1.05, 0], [12624.78, -7206.84, 12617.99, -7199.64, 2.8, 1], [12649.53, -7124.02, 12655.43, -7118.61, 1.05, 0],
		[12656.31, -7131.42, 12662.36, -7125.88, 1.05, 0], [12657.5, -7132.72, 12663.55, -7127.18, 1.05, 0], [12647.83, -7122.01, 12653.5, -7116.81, 2.8, 1], [12615.76, -7181.46, 12618.61, -7188.07, 1.05, 0],
		[12605.29, -7185.97, 12607.74, -7191.67, 1.05, 0], [12602.8, -7187.15, 12605.14, -7192.57, 2.8, 2], [12642.92, -7117.08, 12649.61, -7110.75, 1.05, 0], [12644.84, -7118.96, 12650.58, -7113.53, 2.8, 1],
		[12634.53, -7165.51, 12638.85, -7170.23, 1.05, 0], [12633.41, -7166.53, 12637.73, -7171.26, 1.05, 0], [12628.4, -7171.11, 12632.72, -7175.83, 1.05, 0], [12627.28, -7172.13, 12631.6, -7176.86, 1.05, 0],
		[12623.55, -7175.68, 12627.8, -7180.33, 2.8, 1], [12598.91, -7456.59, 12597.18, -7463.37, 1.05, 0], [12586.06, -7453.31, 12584.82, -7458.15, 1.05, 0], [12601.42, -7457.33, 12599.67, -7464.21, 2.8, 1],
		[12647.07, -7397.12, 12643.9, -7409.31, 1.05, 0], [12634.49, -7393.84, 12631.26, -7406.23, 1.05, 0], [12649.56, -7397.87, 12646.46, -7409.77, 2.8, 1], [12671.54, -7476.66, 12670.34, -7481.72, 1.05, 0],
		[12662.36, -7474.47, 12660.88, -7480.7, 1.05, 0], [12660.02, -7474.02, 12658.56, -7480.15, 2.8, 2], [12684.37, -7476.69, 12683.68, -7479.4, 1.05, 0], [12675.82, -7474.51, 12674.14, -7481.1, 1.05, 0],
		[12596.12, -7393.61, 12595.02, -7397.46, 1.05, 0], [12586.79, -7390.95, 12585.58, -7395.18, 1.05, 0], [12629.22, -7399.6, 12627.78, -7405.43, 1.05, 0], [12616, -7396.34, 12614.56, -7402.16, 1.05, 0],
		[12631.76, -7400.33, 12630.35, -7406.06, 2.8, 1], [12578.47, -7449.08, 12575.79, -7449.92, 1.05, 0], [12575.83, -7440.66, 12572.4, -7441.74, 1.05, 0], [12575.28, -7433.15, 12572.56, -7432.49, 1.05, 0],
		[12577.49, -7424.16, 12575.15, -7423.58, 1.05, 0], [12708.63, -7460.77, 12718.83, -7463.66, 1.05, 0], [12704.94, -7473.79, 12708.59, -7474.83, 1.05, 0], [12705.84, -7470.99, 12715.17, -7473.64, 2.8, 1],
		[12612.23, -7398.14, 12611.3, -7401.41, 1.05, 0], [12599.47, -7394.5, 12598.37, -7398.35, 1.05, 0], [12658.75, -7472.3, 12656.79, -7479.64, 1.05, 0], [12649.88, -7469.93, 12647.92, -7477.27, 1.05, 0],
		[12647.58, -7469.41, 12645.64, -7476.66, 2.8, 1], [12627.32, -7463.82, 12625.41, -7471.18, 1.05, 0], [12614.48, -7460.48, 12612.62, -7467.64, 1.05, 0], [12611.93, -7459.92, 12610.09, -7466.98, 2.8, 1],
		[12646.51, -7469.23, 12644.63, -7476.39, 1.05, 0], [12633.67, -7465.87, 12631.85, -7472.83, 1.05, 0], [12649.01, -7469.99, 12647.16, -7477.05, 2.8, 2], [12578.54, -7419.77, 12576.43, -7419.14, 1.05, 0],
		[12581.55, -7409.68, 12579.25, -7408.99, 1.05, 0], [12611.31, -7459.81, 12609.61, -7466.81, 1.05, 0], [12602.31, -7457.63, 12600.66, -7464.43, 1.05, 0], [12599.98, -7457.17, 12598.36, -7463.87, 2.8, 1],
		[12518.59, -7328.33, 12513.19, -7326.83, 1.05, 0], [12517.85, -7319.76, 12511.69, -7318.05, 1.05, 0], [12547.02, -7305.07, 12550.39, -7292.72, 1.05, 0], [12549.05, -7305.62, 12552.52, -7292.89, 1.05, 0],
		[12556.28, -7307.6, 12560.28, -7292.93, 1.05, 0], [12558.31, -7308.15, 12562.47, -7292.9, 1.05, 0], [12563.64, -7309.5, 12568.25, -7292.61, 2.8, 2], [12526.87, -7361.5, 12519.12, -7359.53, 1.05, 0],
		[12529.35, -7351.76, 12517.14, -7348.65, 1.05, 0], [12526.18, -7363.82, 12519.49, -7362.12, 2.8, 2], [12529.83, -7376.49, 12521.71, -7374.35, 1.05, 0], [12532.4, -7366.77, 12519.82, -7363.45, 1.05, 0],
		[12529.12, -7378.81, 12522.25, -7377, 2.8, 2], [12512.42, -7309.02, 12510.31, -7308.41, 2.4, 1], [12531.01, -7389.12, 12520.55, -7386.44, 1.05, 0], [12530.16, -7392.01, 12520.19, -7389.46, 2.8, 1],
		[12523.94, -7346.08, 12516.27, -7343.81, 1.05, 0], [12524.55, -7335.93, 12514.19, -7332.87, 1.05, 0], [12523.16, -7348.38, 12516.73, -7346.48, 2.8, 1], [12524.93, -7298.35, 12527.43, -7289.29, 1.05, 0],
		[12527.06, -7298.94, 12529.56, -7289.87, 1.05, 0], [12534.67, -7301.03, 12537.33, -7291.39, 1.05, 0], [12536.8, -7301.62, 12539.45, -7291.98, 1.05, 0], [12519.47, -7296.74, 12521.89, -7287.96, 2.8, 1],
		[12463.07, -7289.45, 12467.07, -7278.56, 1.05, 0], [12472.97, -7293.09, 12475.18, -7287.08, 1.05, 0], [12475.52, -7293.92, 12477.62, -7288.19, 2.8, 2], [12419.85, -7196.34, 12421.42, -7195.46, 1.05, 0],
		[12440.8, -7230.93, 12443.88, -7229.07, 1.05, 0], [12443.32, -7234.9, 12453.84, -7228.52, 2.8, 2], [12403.42, -7174.23, 12416.1, -7167, 1.05, 0], [12409, -7184.03, 12421.86, -7176.7, 1.05, 0],
		[12410.41, -7186.29, 12423.35, -7178.91, 2.8, 1], [12495.96, -7303.52, 12500.42, -7302.41, 1.05, 0], [12497.96, -7311.58, 12499.51, -7311.19, 1.05, 0], [12494.6, -7297.62, 12500.52, -7296.15, 2.8, 1],
		[12561.2, -7458.64, 12567.48, -7456.6, 1.05, 0], [12563.84, -7466.43, 12573.64, -7463.25, 2.8, 1], [12637.35, -7488.22, 12638.08, -7485.52, 1.05, 0], [12646.12, -7490.59, 12646.85, -7487.89, 1.05, 0],
		[12676.84, -7494.11, 12677.25, -7491.34, 1.05, 0], [12686.1, -7495.47, 12686.97, -7489.54, 1.05, 0], [12557.39, -7418.94, 12564.79, -7420.67, 1.05, 0], [12555.32, -7427.79, 12562.52, -7429.47, 1.05, 0],
		[12554.88, -7430.11, 12561.79, -7431.72, 2.8, 2], [12607.37, -7479.92, 12608.04, -7477.41, 1.05, 0], [12620.27, -7483.37, 12620.94, -7480.86, 1.05, 0], [12574.79, -7353.92, 12583.07, -7356.24, 1.05, 0],
		[12574.34, -7355.52, 12582.62, -7357.84, 1.05, 0], [12572.74, -7361.23, 12581.01, -7363.56, 1.05, 0], [12572.29, -7362.83, 12580.57, -7365.16, 1.05, 0], [12571.11, -7367.4, 12579.29, -7369.7, 2.8, 2],
		[12582.72, -7475.7, 12584.35, -7469.92, 1.05, 0], [12568.63, -7469.86, 12571.02, -7461.39, 1.05, 0], [12573.22, -7471.15, 12575.12, -7464.42, 1.05, 0], [12577.81, -7472.45, 12579.27, -7467.25, 1.05, 0],
		[12565.57, -7470.77, 12568.96, -7458.74, 2.8, 1], [12691.71, -7490.88, 12685.28, -7489.9, 2.8, 1], [12650.22, -7491.32, 12650.82, -7489, 1.05, 0], [12659.7, -7493.78, 12660.3, -7491.46, 1.05, 0],
		[12561.5, -7403.25, 12569.29, -7405.08, 1.05, 0], [12559.6, -7411.32, 12567, -7413.06, 1.05, 0], [12559.17, -7413.59, 12566.47, -7415.3, 2.8, 1], [12704.92, -7490.27, 12705.46, -7486.31, 1.05, 0],
		[12713.74, -7491.5, 12714.7, -7484.56, 1.05, 0], [12551.02, -7429.84, 12563.3, -7426.25, 1.05, 0], [12554.82, -7442.84, 12561.35, -7440.93, 1.05, 0], [12555.65, -7445.33, 12561.89, -7443.51, 2.8, 1],
		[12567.14, -7385.02, 12574.27, -7386.97, 1.05, 0], [12563.5, -7398.33, 12570.64, -7400.28, 1.05, 0], [12567.93, -7382.49, 12575.17, -7384.47, 2.8, 1], [12570.99, -7368.88, 12578.91, -7371, 1.05, 0],
		[12567.65, -7381.35, 12575.38, -7383.42, 1.05, 0], [12567.08, -7383.88, 12574.71, -7385.92, 2.8, 2], [12754.85, -7060.39, 12747.89, -7067.29, 1.05, 0], [12756.87, -7062.57, 12750.12, -7069.26, 2.8, 2],
		[12659.6, -7102.13, 12656.17, -7105.48, 1.05, 0], [12673.54, -7116.03, 12670.47, -7118.89, 1.05, 0], [12665.6, -7107.49, 12662.24, -7110.63, 1.05, 0], [12727.04, -7085.54, 12738.92, -7073.66, 1.05, 0],
		[12729.19, -7087.54, 12741.14, -7075.59, 2.8, 1], [12711.98, -7156.45, 12709.3, -7158.84, 1.05, 0], [12702.7, -7146.03, 12699.57, -7148.82, 1.05, 0], [12697.92, -7139.87, 12694.21, -7143.52, 1.05, 0],
		[12689.43, -7131.22, 12685.72, -7134.87, 1.05, 0], [12687.94, -7129.71, 12684.23, -7133.35, 1.05, 0], [12679.45, -7121.06, 12675.88, -7124.56, 1.05, 0], [12699.82, -7141.95, 12696.18, -7145.52, 2.8, 1],
		[12759.28, -7197.51, 12754.72, -7205.73, 1.05, 0], [12749.32, -7191.97, 12746.5, -7197.04, 1.05, 0], [12761.64, -7198.93, 12756.73, -7207.76, 2.8, 1], [12737.57, -7086.95, 12745.31, -7079.14, 1.05, 0],
		[12746.88, -7096.17, 12755.32, -7087.65, 1.05, 0], [12749.01, -7098.14, 12757.52, -7089.55, 2.8, 2], [12750.79, -7106.03, 12762.32, -7093.82, 1.05, 0], [12758.89, -7113.68, 12770.83, -7101.03, 1.05, 0],
		[12760.57, -7115.27, 12772.51, -7102.61, 1.05, 0], [12768.67, -7122.91, 12780.2, -7110.7, 1.05, 0], [12770.85, -7124.83, 12782.17, -7112.84, 2.8, 1], [12790.51, -7141.22, 12799.63, -7131.68, 1.05, 0],
		[12798.78, -7149.13, 12807.48, -7140.02, 1.05, 0], [12800.23, -7150.51, 12808.8, -7141.55, 1.05, 0], [12808.5, -7158.42, 12816.66, -7149.89, 1.05, 0], [12810.56, -7160.25, 12818.51, -7151.93, 2.8, 2],
		[12730.14, -7053.94, 12738.83, -7062.78, 1.05, 0], [12725.88, -7058.12, 12735.14, -7067.54, 1.05, 0], [12725, -7058.99, 12735.38, -7069.54, 1.05, 0], [12731.89, -7052.35, 12742.2, -7062.84, 2.8, 1],
		[12776.78, -7125.64, 12785.76, -7116.8, 1.05, 0], [12786.56, -7135.59, 12795.26, -7127.03, 1.05, 0], [12788.71, -7137.64, 12797.34, -7129.16, 2.8, 2], [12723.9, -7168.9, 12721.45, -7171.26, 1.05, 0],
		[12715.59, -7160.25, 12712.99, -7162.75, 1.05, 0], [12737.16, -7182.24, 12734.43, -7184.88, 1.05, 0], [12729.35, -7174.17, 12726.62, -7176.81, 1.05, 0], [12781.24, -7079.61, 12780.9, -7089.41, 1.05, 0],
		[12767.39, -7079.13, 12767.22, -7083.93, 1.05, 0], [12784.2, -7079.82, 12783.97, -7086.51, 2.8, 2], [12795.55, -7102.74, 12787.15, -7102.54, 1.05, 0], [12795.59, -7101.05, 12785.59, -7100.82, 1.05, 0],
		[12828.44, -7143.08, 12826.36, -7144.95, 1.05, 0], [12821.07, -7134.84, 12818.84, -7136.84, 1.05, 0], [12819.54, -7133.13, 12817.31, -7135.13, 1.05, 0], [12812.17, -7124.89, 12809.79, -7127.02, 1.05, 0],
		[12869.16, -7132.64, 12877.97, -7124.06, 2.8, 1], [12875.09, -7113.63, 12878.36, -7116.86, 1.05, 0], [12886.88, -7103.82, 12889.44, -7106.35, 1.05, 0], [12887.83, -7100.87, 12891.88, -7104.87, 2.8, 1],
		[12827.33, -7064.47, 12825.51, -7062.62, 1.05, 0], [12935.18, -7060.25, 12938.39, -7057.24, 1.05, 0], [12893.5, -7035.33, 12903.46, -7025.78, 1.05, 0], [12887.87, -7029.31, 12895.74, -7021.77, 2.8, 2],
		[12874.76, -7074.62, 12871.03, -7078.25, 1.05, 0], [12867.86, -7067.54, 12865, -7070.33, 1.05, 0], [12864.38, -7066.13, 12862.36, -7068.07, 1.05, 0], [12857.38, -7058.79, 12855.06, -7061, 1.05, 0],
		[12845.78, -7045.6, 12844.45, -7044.12, 1.05, 0], [12852.74, -7039.35, 12851, -7037.41, 1.05, 0], [12762.77, -7014.87, 12770.46, -7007.57, 1.05, 0], [12757.17, -7008.83, 12766.23, -7000.22, 2.8, 2],
		[12765.99, -7017.08, 12773.09, -7010.33, 1.05, 0], [12770.78, -7017.77, 12775.56, -7013.22, 1.05, 0], [12764.4, -7015.26, 12771.42, -7008.58, 2.8, 2], [12858.38, -7006, 12863.99, -7000.86, 1.05, 0],
		[12852.83, -6996.24, 12856.66, -6992.73, 1.05, 0], [12860.07, -7007.69, 12865.6, -7002.62, 2.8, 2], [12846.25, -7014.79, 12851.99, -7020.93, 1.05, 0], [12839.16, -7021.41, 12845.3, -7027.99, 1.05, 0],
		[12837.47, -7023.12, 12843.68, -7029.77, 2.8, 1], [12782.26, -7461.68, 12781.55, -7464.59, 1.05, 0], [12727.11, -7285.39, 12729.85, -7284.81, 1.05, 0], [12729.19, -7295.46, 12732.13, -7294.87, 1.05, 0],
		[12731.19, -7305.56, 12732.96, -7305.2, 1.05, 0], [12732.78, -7317.53, 12734.17, -7317.7, 1.05, 0], [12343.31, -7098.33, 12338.06, -7091.52, 1.05, 0], [12352.33, -7091.37, 12346.71, -7084.09, 1.05, 0],
		[12341.19, -7099.84, 12336.12, -7093.27, 2.8, 1], [12391.13, -7141.56, 12397.85, -7137.23, 1.05, 0], [12387.83, -7136.25, 12394.47, -7131.97, 2.8, 1], [12397.75, -7151.71, 12404.32, -7147.5, 1.05, 0],
		[12394.44, -7146.35, 12401.09, -7142.09, 2.8, 1], [12403.93, -7161.26, 12410.15, -7157.25, 1.05, 0], [12400.63, -7155.95, 12406.93, -7151.89, 2.8, 1],
	],
	"13_-7": [
		[13134.6, -6935.55, 13143.21, -6938.17, 1.05, 0], [13136.81, -6928.62, 13145.32, -6931.21, 2.8, 1], [13039.69, -6927.59, 13049.49, -6938.42, 1.05, 0], [13038.27, -6928.87, 13047.54, -6939.1, 1.05, 0],
		[13059.12, -6937.49, 13054.92, -6940.89, 1.05, 0],
	],
	"13_-8": [
		[13077.91, -7019.88, 13082.98, -7015.65, 1.05, 0], [13072.52, -7013.26, 13077.97, -7008.71, 2.8, 1], [13005.44, -7110.92, 13004.7, -7101.55, 1.05, 0], [13007.78, -7110.73, 13007.03, -7101.16, 1.05, 0],
		[13018.1, -7109.92, 13017.28, -7099.55, 1.05, 0], [13020.45, -7109.73, 13019.56, -7098.57, 1.05, 0], [13009.98, -7272.8, 13009.98, -7281.2, 1.05, 0], [12998.62, -7272.8, 12998.62, -7278.4, 1.05, 0],
		[13012.65, -7272.9, 13012.65, -7280.4, 2.8, 2], [13032.62, -7269.99, 13032.34, -7280.98, 1.05, 0], [13030.04, -7270.02, 13029.78, -7280.12, 2.8, 1], [13027.54, -7270.2, 13027.54, -7279.4, 1.05, 0],
		[13016.06, -7270.2, 13016.06, -7279.2, 1.05, 0], [13013.45, -7270.3, 13013.45, -7280, 2.8, 1], [13042.29, -7289.07, 13037.19, -7289.03, 2.8, 1], [13057.41, -7288.63, 13037.12, -7289.08, 2.8, 1],
		[13012.01, -7315.07, 13005.21, -7311.24, 1.05, 0], [13016.99, -7306.22, 13006.01, -7300.04, 1.05, 0], [13018.16, -7303.93, 13005.53, -7296.81, 2.8, 1], [13009.67, -7363.35, 13014.83, -7355.5, 1.05, 0],
		[13016.83, -7367.94, 13022.37, -7359.5, 2.8, 2], [13017.8, -7410.31, 13021.85, -7404.98, 2.8, 1], [13024.89, -7299.69, 13020.14, -7289.11, 1.05, 0], [13035.52, -7294.92, 13034.05, -7291.63, 1.05, 0],
		[13022.46, -7300.67, 13017.58, -7289.81, 2.8, 1], [13034.01, -7338.96, 13022.57, -7354.88, 1.05, 0], [13032.61, -7337.96, 13026.19, -7346.89, 1.05, 0], [13027.12, -7334.14, 13022.74, -7340.23, 2.8, 1],
		[13059.4, -7368.36, 13051.59, -7379.25, 1.05, 0], [13057.68, -7367.12, 13049.98, -7377.85, 1.05, 0], [13050.09, -7361.68, 13042.97, -7371.59, 1.05, 0], [13048.36, -7360.44, 13041.37, -7370.19, 1.05, 0],
		[13040.77, -7354.99, 13034.24, -7364.09, 1.05, 0], [13039.05, -7353.75, 13032.75, -7362.52, 1.05, 0], [13064.56, -7372.19, 13056.46, -7383.48, 2.8, 1], [13008.79, -7329.23, 13006.53, -7333.01, 1.05, 0],
		[13075.7, -7383.22, 13074.53, -7382.96, 1.05, 0], [13077.44, -7375.27, 13076.65, -7375.09, 1.05, 0],
	],
}
