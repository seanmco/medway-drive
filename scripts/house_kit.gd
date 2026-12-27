extends RefCounted
## HouseKit: the Blender house models (assets/models/terrace_pair.glb, victorian_house.glb, semi_pair.glb)
## placed on ordinary mapped house footprints instead of the generic extruded box.
##
## Each footprint tagged building=house / terrace / semidetached_house is fitted with its smallest enclosing
## rectangle; the side facing the nearest car road is the front. A model is used only when the rectangle's
## width (along the street) and depth match it within tolerances and the house front stands at least 0.3 m
## behind the pavement. Where the model's own front garden (walls, path, bins; 3.25 m, 6.1 m for the semis)
## would reach the pavement, a "bare" copy of the model without it is drawn instead (counts["no front garden"]):
##   - single terrace houses 3.9 to 6 m wide are joined with a neighbour of the same row into a terrace pair
##     (2 x 4.8 m), or stand alone as the end-of-terrace house;
##   - building=terrace rows are split into units of about 4.8 m, placed as pairs plus one end house if odd;
##   - semi-detached halves (5.6 to 8.6 m) are joined with their other half into a semi pair (14 m), and a
##     semi pair mapped as one footprint (11.5 to 16.5 m) is used as it is.
## Models are stretched to the mapped width (0.82 to 1.25 times) and depth (0.85 to 1.2 times), never in height.
## Surfaces whose Blender material name starts with tint_ use shaders/tinted.gdshader, tinted per house through
## MultiMesh custom data; every other surface takes the game material of the same name, the way
## LmChatham._blender does (LmChatham.BLENDER_MATS, LmChatham._m).
##
## Drawing: one MultiMeshInstance3D per model per 64 m block (a visibility range is measured to a mesh's middle),
## full models to 180 m, then a flat box-and-roof stand-in per model (no shadows) to 480 m, where the game's
## small buildings stop as well. Collision: one box per house (walls and top) as triangle faces in the plan,
## for main.gd to queue with the tile's other building collision.
##
## ---------------------------------------------------------------------------------------------- INTEGRATION
## Nothing here has a class_name: use  const HouseKit = preload("res://scripts/house_kit.gd")  in each caller.
## No input actions, no command-line flags. Headless test: tools/house_kit_test.gd.
##
## Threads: plan() is plain data (TileBuilder.build runs it on the tile worker). build() makes nodes that are not
## in the tree yet, so it runs on the worker too, inside main.gd's _prebuild(). Both only READ the static model
## cache, which warm() fills; warm() itself must run on the main thread before the first tile job is queued,
## because it fills LmChatham / Landmarks' shared material cache that _models_job uses under build_lock.
##
## 1. scripts/tile_builder.gd
##    a) at the top, next to the other consts:   const HouseKit = preload("res://scripts/house_kit.gd")
##    b) in build(), right after `var banked := 0` and before the loop `for pb in pending_buildings:`
##       (about line 2234; works.flush_banks() has run, so lanes and banks are known), add:
##        var hk_in: Array = []               # footprints offered to the house kit
##        var hk_map := PackedInt32Array()    # hk_in index -> pending_buildings index
##        for pbi in pending_buildings.size():
##            var pbx: Array = pending_buildings[pbi]
##            var pring: PackedVector2Array = pbx[0]
##            if String(pbx[1].get("building", "")) not in HouseKit.TAGS or pring.size() < 4:
##                continue
##            # not where a road runs into it, not on the old high streets (_forecourts paves those fronts)
##            if works.blocks_lane(pring) or _roch_hs(pring[0]) or _strood_hs(pring[0]) or pring[0].distance_to(Vector2(1190, 2220)) < 157.0:
##                continue
##            # not where an embankment slope would trim it (a model cannot be trimmed)
##            var popen := pring.slice(0, pring.size() - 1)
##            var pkept: Array = works.bank_cut(popen)
##            if pkept.size() != 1 or pkept[0] != popen:
##                continue
##            hk_in.append(pbx)
##            hk_map.append(pbi)
##        var houses: Dictionary = HouseKit.plan({"segs": segs, "grid": grid, "roads": roads}, hk_in)
##        var hk_skip := {}
##        for hi in (houses["replaced"] as PackedInt32Array):
##            hk_skip[hk_map[hi]] = true
##        # the kit's own front gardens: keeps TileBuilder's hedges / walls, trees and paving off them
##        for gring: PackedVector2Array in houses["gardens"]:
##            var gbb := Rect2(gring[0], Vector2.ZERO)
##            for gq in gring:
##                gbb = gbb.expand(gq)
##            _grid_add(bgrid, gbb.position.x, gbb.position.y, gbb.end.x, gbb.end.y, gring)
##    c) change the loop header `for pb in pending_buildings:` into
##        for pbi in pending_buildings.size():
##            var pb: Array = pending_buildings[pbi]
##       and make this its first statement (before `var w0 := walls.v.size()`):
##            if hk_skip.has(pbi):
##                # drawn by the house kit: no box, but keep trees, garden fronts and parked cars off it
##                var hring: PackedVector2Array = (pb[0] as PackedVector2Array).slice(0, (pb[0] as PackedVector2Array).size() - 1)
##                var hbb := Rect2(hring[0], Vector2.ZERO)
##                for hq in hring:
##                    hbb = hbb.expand(hq)
##                _grid_add(bgrid, hbb.position.x, hbb.position.y, hbb.end.x, hbb.end.y, hring)
##                continue
##    d) add  "houses": houses,  to the Dictionary returned at the end of build() (about line 2416).
##
## 2. scripts/main.gd
##    a) at the top, after `const Controls = ...`:   const HouseKit = preload("res://scripts/house_kit.gd")
##    b) in _ready(), after `Terrain.setup()` and BEFORE `tiles["global"] = ...` / the first
##       WorkerThreadPool.add_task (about line 122):   HouseKit.warm()
##       (loads the three .glb files and their materials once: about 0.4 s cold, behind the loading screen).
##    c) in _prebuild() (runs on the tile worker), right after the building-walls block that ends with
##       `cols.append([1, 1, piece])` (about line 818) and before `var tr: PackedFloat32Array = res.trees`, add:
##        if res.has("houses"):
##            node.add_child(HouseKit.build(res.houses))
##            for piece in _chunks(res.houses["col"]):
##                cols.append([1, 1, piece])
##       (_chunks returns [] for an empty array; collision goes on layer 1, mask 1 like the other buildings.)
##
## One-call use (tests, or a caller without the split; needs warm() first as above):
##    var r: Dictionary = HouseKit.place(tile_res, footprints)
##    r.node: Node3D to add to the tile node; r.replaced: PackedInt32Array of footprint indices whose generic box
##    must be skipped; r.col: collision faces; r.gardens: front-garden rings; r.counts: {model: houses placed}.
##
## tile_res: {"segs": PackedFloat32Array (TileBuilder layout, SEG = 7 floats a segment: x0, z0, x1, z1, road
##   index, ...), "grid": {Vector2i(40 m cell): [segment index]}, "roads": [road arrays, width at [3]]}.
##   Without roads no footprint has a front, and nothing is replaced.
## footprints: [[PackedVector2Array ring (closed or open, metres), tags Dictionary], ...] as in
##   TileBuilder.build's pending_buildings; tag "_g" (ground, decimetres) is used for the base height when present.
## ---------------------------------------------------------------------------------------------------------

const MeshArrays := preload("res://scripts/mesh_arrays.gd")
const TAGS: Array[String] = ["house", "terrace", "semidetached_house"]

## Model sizes in metres, local space after glTF import: x along the street (centred), front wall at z = 0,
## the house behind it towards -z, ground at y = 0. "back" is the depth including the rear outrigger;
## "garden" how far the front garden wall stands in front of the house.
const MODELS := {
	"terrace_pair": {"file": "terrace_pair.glb", "w": 9.6, "d": 8.6, "back": 12.6, "eave": 6.0, "rise": 2.7,
		"hip": false, "wall": "ch_stock_g", "roof": "ch_slate", "garden": 3.25},
	"victorian_house": {"file": "victorian_house.glb", "w": 4.8, "d": 8.6, "back": 12.6, "eave": 6.0, "rise": 2.7,
		"hip": false, "wall": "ch_stock_g", "roof": "ch_slate", "garden": 3.25},
	"semi_pair": {"file": "semi_pair.glb", "w": 14.0, "d": 8.4, "back": 8.4, "eave": 5.4, "rise": 3.3,
		"hip": true, "wall": "ch_brick_red", "roof": "ch_tile", "garden": 6.1},
}

const NEAR_END := 180.0     # full models
const FAR_END := 480.0      # flat stand-ins
const CELL := 64.0          # metres per drawing block
const SEG := 7              # floats per road segment in TileBuilder's segs
const GRID := 40.0          # TileBuilder's road grid cell
const PAVE := 2.0           # pavement width assumed behind the carriageway edge

## door colours (sRGB) for the house east of each party wall; the shader picks the other door itself
const DOORS := ["#24508f", "#1c1c1f", "#6b1e24", "#2f5a3a", "#e8e4da", "#3b3f6e", "#7a5a3a", "#5a6b74",
	"#8f1d21", "#1f3d5c"]

const FIT_NONE := 0
const FIT_BARE := 1
const FIT_GARDEN := 2
const BARE_GAP := 0.3       # least room (m) between the front wall and the back of the pavement
const TRIM_Z := 1.5         # the "bare" variant drops every triangle reaching further than this in front

static var _warm := false
static var _lock := Mutex.new()   # build() runs on several tile workers at once
static var _mesh := {}       # model -> Mesh with game and tint materials
static var _bare := {}       # model -> the same without its front garden (path, walls, bins, lawn, drive)
static var _xf := {}         # model -> Transform3D of the mesh inside the .glb scene
static var _far := {}        # model -> ArrayMesh stand-in
static var _tint := {}       # tint_* name -> ShaderMaterial


## Loads the models and makes their materials. Call once on the main thread before the first tile job:
## it fills LmChatham's / Landmarks' shared material cache, which the model workers use under main.build_lock.
## build() calls it too (guarded by a mutex) as a fallback, but that fallback is not safe against _models_job.
static func warm() -> void:
	_lock.lock()
	if not _warm:
		_load()
		_warm = true
	_lock.unlock()


static func _load() -> void:
	for nm: String in MODELS:
		var md: Dictionary = MODELS[nm]
		var path := "res://assets/models/%s" % md["file"]
		var ps := load(path) as PackedScene
		if ps == null:
			push_warning("HouseKit: cannot load %s" % path)
			continue
		var inst := ps.instantiate()
		var mis := inst.find_children("*", "MeshInstance3D", true, false)
		if mis.is_empty():
			inst.free()
			push_warning("HouseKit: no mesh in %s" % path)
			continue
		if mis.size() > 1:
			push_warning("HouseKit: %s has %d meshes, only the first is used" % [path, mis.size()])
		var mi := mis[0] as MeshInstance3D
		var xf := Transform3D()
		var n: Node = mi
		while n != inst and n is Node3D:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var mesh := mi.mesh.duplicate() as Mesh
		for s in mesh.get_surface_count():
			var src := mesh.surface_get_material(s)
			var key: String = src.resource_name if src else ""
			if key.begins_with("tint_"):
				mesh.surface_set_material(s, _tint_mat(key))
			else:
				key = LmChatham.BLENDER_MATS.get(key, key)
				if key != "":
					mesh.surface_set_material(s, LmChatham._m(key))
		_mesh[nm] = mesh
		var file := String(md["file"]).get_basename()
		_bare[nm] = _trim(mesh, xf, MeshArrays.of(file, 0, mi.mesh))
		MeshArrays.done(file)
		_xf[nm] = xf
		_far[nm] = _stand_in(md)
		inst.free()


## A copy of a model without its front garden: every triangle reaching more than TRIM_Z in front of the
## front wall (z > TRIM_Z in model space) is left out; bays, steps and porches stay. Same materials.
static func _trim(mesh: Mesh, xf: Transform3D, arrays: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arr: Array = arrays[s]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(vs.size())
			for i in vs.size():
				idx[i] = i
		var keep := PackedInt32Array()
		for t in range(0, idx.size() - 2, 3):
			var za := (xf * vs[idx[t]]).z
			var zb := (xf * vs[idx[t + 1]]).z
			var zc := (xf * vs[idx[t + 2]]).z
			if maxf(za, maxf(zb, zc)) <= TRIM_Z:
				keep.append_array(PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]]))
		if keep.is_empty():
			continue
		# keep only the vertices still used, so the bounds (and culling) shrink with the mesh
		var remap := {}
		var order := PackedInt32Array()
		for k in keep.size():
			var o := keep[k]
			if not remap.has(o):
				remap[o] = order.size()
				order.append(o)
			keep[k] = remap[o]
		var na: Array = []
		na.resize(Mesh.ARRAY_MAX)
		for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
			var src = arr[slot]
			if src == null or src.size() != vs.size():
				continue
			var dst = src.duplicate()
			dst.resize(order.size())
			for k in order.size():
				dst[k] = src[order[k]]
			na[slot] = dst
		var tg = arr[Mesh.ARRAY_TANGENT]
		if tg != null and (tg as PackedFloat32Array).size() == vs.size() * 4:
			var tsrc: PackedFloat32Array = tg
			var tdst := PackedFloat32Array()
			tdst.resize(order.size() * 4)
			for k in order.size():
				for e in 4:
					tdst[k * 4 + e] = tsrc[order[k] * 4 + e]
			na[Mesh.ARRAY_TANGENT] = tdst
		na[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
	return out


## The tint material for one tint_* surface name.
static func _tint_mat(nm: String) -> ShaderMaterial:
	if _tint.has(nm):
		return _tint[nm]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/tinted.gdshader")
	if nm.begins_with("tint_wall"):
		m.set_shader_parameter("part", 1)
		var brick := LmChatham._m("ch_stock_g")
		if brick and brick.albedo_texture:
			m.set_shader_parameter("tex", brick.albedo_texture)
			m.set_shader_parameter("use_tex", true)
			m.set_shader_parameter("per_m", brick.uv1_scale.x)
			m.set_shader_parameter("base_col", brick.albedo_color)
		else:
			m.set_shader_parameter("base_col", Color("#b8a273"))
		m.set_shader_parameter("rough", 0.95)
	elif nm.begins_with("tint_bin"):
		m.set_shader_parameter("part", 2)
		m.set_shader_parameter("rough", 0.55)
	else:
		m.set_shader_parameter("part", 0)
		m.set_shader_parameter("rough", 0.45)
	_tint[nm] = m
	return m


## A flat box with a gabled (or hipped) roof the size of the model's main block, for beyond NEAR_END.
static func _stand_in(md: Dictionary) -> ArrayMesh:
	var hw: float = md["w"] * 0.5
	var d: float = md["d"]
	var e: float = md["eave"]
	var ry: float = e + float(md["rise"])
	var y0 := -0.4
	var am := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-hw, y0, 0.0)
	var b := Vector3(hw, y0, 0.0)
	var c := Vector3(hw, y0, -d)
	var dd := Vector3(-hw, y0, -d)
	var up := Vector3(0, e - y0, 0)
	_quad(st, a, b, b + up, a + up, Vector3.BACK)
	_quad(st, c, dd, dd + up, c + up, Vector3.FORWARD)
	_quad(st, b, c, c + up, b + up, Vector3.RIGHT)
	_quad(st, dd, a, a + up, dd + up, Vector3.LEFT)
	var rl := maxf(0.0, hw - d * 0.5) if md["hip"] else hw
	var r0 := Vector3(-rl, ry, -d * 0.5)
	var r1 := Vector3(rl, ry, -d * 0.5)
	if not md["hip"]:
		# gable ends
		_tri(st, a + up, dd + up, r0, Vector3.LEFT)
		_tri(st, b + up, c + up, r1, Vector3.RIGHT)
	st.set_material(LmChatham._m(md["wall"]))
	st.commit(am)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var o := 0.3   # eaves overhang
	var fa := Vector3(-hw - (o if md["hip"] else 0.0), e, o)
	var fb := Vector3(hw + (o if md["hip"] else 0.0), e, o)
	var bb := Vector3(fb.x, e, -d - o)
	var ba := Vector3(fa.x, e, -d - o)
	_quad(st, fa, fb, r1, r0, Vector3(0, 1, 1))
	_quad(st, bb, ba, r0, r1, Vector3(0, 1, -1))
	if md["hip"]:
		_tri(st, ba, fa, r0, Vector3(-1, 1, 0))
		_tri(st, fb, bb, r1, Vector3(1, 1, 0))
	st.set_material(LmChatham._m(md["roof"]))
	st.commit(am)
	return am


## One triangle wound so it faces `out` (Godot draws clockwise faces as the front).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.dot(out) > 0.0:
		var t := b
		b = c
		c = t
		n = -n
	var nn := -n.normalized()
	for v in [a, b, c]:
		st.set_normal(nn)
		st.add_vertex(v)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	_tri(st, a, b, c, out)
	_tri(st, a, c, d, out)


static func _hs(n: float) -> float:
	var v := sin(n * 12.9898 + 78.233) * 43758.5453
	return v - floor(v)


static func _area(r: PackedVector2Array) -> float:
	var s := 0.0
	var n := r.size()
	for i in n:
		var p := r[i]
		var q := r[(i + 1) % n]
		s += p.x * q.y - q.x * p.y
	return s * 0.5


## Smallest-area enclosing rectangle: [centre, unit axis a, extent along a, extent across a].
static func _rect(ring: PackedVector2Array) -> Array:
	var hull := Geometry2D.convex_hull(ring)
	var best := INF
	var out: Array = []
	for i in hull.size() - 1:
		var e := hull[i + 1] - hull[i]
		if e.length_squared() < 0.01:
			continue
		e = e.normalized()
		var p := Vector2(-e.y, e.x)
		var lo_a := INF
		var hi_a := -INF
		var lo_b := INF
		var hi_b := -INF
		for q in hull:
			var u := q.dot(e)
			var v := q.dot(p)
			lo_a = minf(lo_a, u)
			hi_a = maxf(hi_a, u)
			lo_b = minf(lo_b, v)
			hi_b = maxf(hi_b, v)
		var ar := (hi_a - lo_a) * (hi_b - lo_b)
		if ar < best:
			best = ar
			out = [e * (lo_a + hi_a) * 0.5 + p * (lo_b + hi_b) * 0.5, e, hi_a - lo_a, hi_b - lo_b]
	return out


## What plan() asks of the roads, worked out once a tile: [segs, grid, width of each road, 1 for each road no
## house fronts onto, answers already given by point].
static func _road_ctx(segs: PackedFloat32Array, grid: Dictionary, roads: Array) -> Array:
	var rw := PackedFloat32Array()
	var skip := PackedByteArray()
	rw.resize(roads.size())
	skip.resize(roads.size())
	for ri in roads.size():
		rw[ri] = 6.0
		if roads[ri] is Array and (roads[ri] as Array).size() > 3:
			# houses front onto streets, not the back alleys, drives, tracks and motorways behind them
			if String(roads[ri][2]) in ["service", "track", "motorway", "motorway_link"]:
				skip[ri] = 1
			rw[ri] = float(roads[ri][3])
	return [segs, grid, rw, skip, {}]


## _road() for plan(): the same answer from the context of _road_ctx(), with plain floats in the loop over the
## segments, the road-type test done once a road instead of on every segment (a string looked up in a new Array),
## and each point's answer kept (a model's front is asked about two or three times). 2.0.1: with this plan() gives
## the same plan in a little over half the time (tools/house_kit_test.gd).
static func _road_rc(rc: Array, q: Vector2) -> Vector3:
	var cache: Dictionary = rc[4]
	var got = cache.get(q)
	if got != null:
		return got
	var segs: PackedFloat32Array = rc[0]
	var grid: Dictionary = rc[1]
	var rw: PackedFloat32Array = rc[2]
	var skip: PackedByteArray = rc[3]
	var nseg := segs.size()
	var nr := rw.size()
	var best := INF
	var out := Vector3(0, 0, -1)
	var qx := q.x
	var qz := q.y
	var cx := floori(qx / GRID)
	var cz := floori(qz / GRID)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cell = grid.get(Vector2i(cx + dx, cz + dz))
			if cell == null:
				continue
			for si in cell:
				var o := int(si) * SEG
				if o + SEG > nseg:
					continue
				var w := 6.0
				var ri := int(segs[o + 4])
				if ri >= 0 and ri < nr:
					if skip[ri] != 0:
						continue
					w = rw[ri]
				var ax := segs[o]
				var az := segs[o + 1]
				var bx := segs[o + 2] - ax
				var bz := segs[o + 3] - az
				var l2 := bx * bx + bz * bz
				var t := 0.0
				if l2 > 1e-12:
					t = clampf(((qx - ax) * bx + (qz - az) * bz) / l2, 0.0, 1.0)
				var px := ax + bx * t
				var pz := az + bz * t
				var dd := (px - qx) * (px - qx) + (pz - qz) * (pz - qz)
				if dd < best:
					# a road more than 3 m above or below the ground there (a bridge, flyover or cutting; TileBuilder
					# keeps road heights at [5] and [6]) is not a street a house fronts onto
					if absf((segs[o + 5] + segs[o + 6]) * 0.5 - Terrain.height(px, pz)) > 3.0:
						continue
					best = dd
					out = Vector3(px, pz, w)
	cache[q] = out
	return out


## Nearest point on a car road to q within about 40 m: Vector3(x, z, carriageway width); width < 0 if none.
static func _road(segs: PackedFloat32Array, grid: Dictionary, roads: Array, q: Vector2) -> Vector3:
	var best := INF
	var out := Vector3(0, 0, -1)
	var c := Vector2i(floori(q.x / GRID), floori(q.y / GRID))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cell := c + Vector2i(dx, dz)
			if not grid.has(cell):
				continue
			for si in grid[cell]:
				var o := int(si) * SEG
				if o + SEG > segs.size():
					continue
				var w := 6.0
				var ri := int(segs[o + 4])
				if ri >= 0 and ri < roads.size() and roads[ri] is Array and (roads[ri] as Array).size() > 3:
					# houses front onto streets, not the back alleys, drives, tracks and motorways behind them
					if String(roads[ri][2]) in ["service", "track", "motorway", "motorway_link"]:
						continue
					w = float(roads[ri][3])
				var p := Geometry2D.get_closest_point_to_segment(q, Vector2(segs[o], segs[o + 1]), Vector2(segs[o + 2], segs[o + 3]))
				var dd := p.distance_squared_to(q)
				if dd < best:
					# a road more than 3 m above or below the ground there (a bridge, flyover or cutting; TileBuilder
					# keeps road heights at [5] and [6]) is not a street a house fronts onto
					if absf((segs[o + 5] + segs[o + 6]) * 0.5 - Terrain.height(p.x, p.y)) > 3.0:
						continue
					best = dd
					out = Vector3(p.x, p.y, w)
	return out


## Works out which footprints get a model and where. Plain data in and out: safe on a worker thread.
## Returns {"inst": [[model, Transform3D (model space -> world, without the .glb's inner transform), Color custom,
##          bare: bool]], "replaced": PackedInt32Array, "col": PackedVector3Array, "gardens": [PackedVector2Array
##          open 4-point ring of each drawn front garden, house front to just past the pavement's back edge],
##          "counts": {model: int, "no front garden": int}, "why": {reason: int}}.
static func plan(tile_res: Dictionary, footprints: Array) -> Dictionary:
	var segs: PackedFloat32Array = tile_res.get("segs", PackedFloat32Array())
	var grid: Dictionary = tile_res.get("grid", {})
	var roads: Array = tile_res.get("roads", [])
	var rc := _road_ctx(segs, grid, roads)
	# plain Arrays while planning (a packed array taken out of a Dictionary is a copy); packed at the end
	var res := {"inst": [], "replaced": [], "col": [], "gardens": [], "counts": {}, "why": {}}
	for nm in MODELS:
		res["counts"][nm] = 0
	res["counts"]["no front garden"] = 0
	var singles: Array = []   # [index, centre, front normal, width, depth, ground]
	var halves: Array = []
	for i in footprints.size():
		var fp: Array = footprints[i]
		var t: Dictionary = fp[1]
		var bt: String = t.get("building", "")
		if bt not in TAGS or t.has("_site") or t.has("shop") or t.has("amenity") or t.has("building:part"):
			continue
		var ring: PackedVector2Array = fp[0]
		if ring.size() > 1 and ring[0].distance_squared_to(ring[ring.size() - 1]) < 0.0001:
			ring = ring.slice(0, ring.size() - 1)
		if ring.size() < 4 or ring.size() > 24:
			_why(res, "outline points")
			continue
		var A := absf(_area(ring))
		if A < 25.0 or A > 900.0:
			_why(res, "area")
			continue
		var r := _rect(ring)
		if r.is_empty() or A / maxf(r[2] * r[3], 0.01) < 0.72:
			_why(res, "not rectangular")
			continue
		var c: Vector2 = r[0]
		var road := _road_rc(rc, c)
		if road.z < 0.0:
			_why(res, "no street within 40 m")
			continue
		var v := Vector2(road.x, road.y) - c
		var ax: Vector2 = r[1]
		var px := Vector2(-ax.y, ax.x)
		var n := ax
		for cand: Vector2 in [-ax, px, -px]:
			if cand.dot(v) > n.dot(v):
				n = cand
		var along_a := absf(n.dot(ax)) > 0.5
		var w: float = r[3] if along_a else r[2]
		var d: float = r[2] if along_a else r[3]
		var g := float(t["_g"]) * 0.1 if t.has("_g") else NAN
		var info := [i, c, n, w, d, g]
		if bt == "terrace" and w >= 8.6 and d >= 6.5 and d <= 14.5:
			_row(res, info, rc)
		elif bt != "semidetached_house" and w >= 3.9 and w <= 6.0 and d >= 7.0 and d <= 14.5:
			singles.append(info)
		elif bt in ["semidetached_house", "house"] and w >= 5.6 and w <= 8.6 and d >= 6.5 and d <= 12.0:
			halves.append(info)
		elif bt in ["semidetached_house", "house"] and w >= 11.5 and w <= 16.5 and d >= 6.5 and d <= 11.5:
			_emit(res, "semi_pair", c + n * d * 0.5, n, w, d, g, [i], rc)
		else:
			_why(res, "size fits no model")
	_pairs(res, singles, "terrace_pair", "victorian_house", rc)
	_pairs(res, halves, "semi_pair", "", rc)
	var col := PackedVector3Array()
	for piece: PackedVector3Array in res["col"]:
		col.append_array(piece)
	res["col"] = col
	res["replaced"] = PackedInt32Array(res["replaced"])
	return res


static func _why(res: Dictionary, k: String) -> void:
	res["why"][k] = int(res["why"].get(k, 0)) + 1


## A building=terrace row: split into units of about 4.8 m, pairs first, one end house if the count is odd.
static func _row(res: Dictionary, info: Array, rc: Array) -> void:
	var c: Vector2 = info[1]
	var n: Vector2 = info[2]
	var w: float = info[3]
	var d: float = info[4]
	var units := roundi(w / 4.8)
	if units < 2:
		return
	var unit := w / units
	if unit < 4.0 or unit > 5.8:
		return
	var t := Vector2(n.y, -n.x)
	var f := c + n * d * 0.5
	# check every unit fits before placing any, so a row is either all models or the generic block
	var plan_units: Array = []
	var k := 0
	while k < units:
		if k + 1 < units:
			plan_units.append(["terrace_pair", f + t * (-w * 0.5 + unit * (k + 1)), unit * 2.0])
			k += 2
		else:
			plan_units.append(["victorian_house", f + t * (-w * 0.5 + unit * (k + 0.5)), unit])
			k += 1
	# the whole row gets gardens only if every unit has room for one
	var fit := FIT_GARDEN
	for pu in plan_units:
		if _warm and not _mesh.has(pu[0]):
			_why(res, "model missing (" + String(pu[0]) + ")")
			return
		fit = mini(fit, _fits(pu[0], pu[1], n, pu[2], d, rc))
	if fit == FIT_NONE:
		_why(res, "terrace row: no room")
		return
	for pu in plan_units:
		_emit(res, pu[0], pu[1], n, pu[2], d, info[5], [], rc, fit)
	(res["replaced"] as Array).append(info[0])


## Joins neighbouring footprints of one row (same facing, side by side) two by two into `pair_model`;
## the rest become `single_model` (or keep their generic block if that is "").
static func _pairs(res: Dictionary, list: Array, pair_model: String, single_model: String, rc: Array) -> void:
	var cells := {}
	for li in list.size():
		var c: Vector2 = list[li][1]
		var k := Vector2i(floori(c.x / 16.0), floori(c.y / 16.0))
		if not cells.has(k):
			cells[k] = []
		cells[k].append(li)
	var used := {}
	for li in list.size():
		if used.has(li):
			continue
		var a: Array = list[li]
		var ca: Vector2 = a[1]
		var na: Vector2 = a[2]
		var ta := Vector2(na.y, -na.x)
		var best := -1
		var best_err := INF
		var k := Vector2i(floori(ca.x / 16.0), floori(ca.y / 16.0))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var cell := k + Vector2i(dx, dz)
				if not cells.has(cell):
					continue
				for lj in cells[cell]:
					if lj == li or used.has(lj):
						continue
					var b: Array = list[lj]
					if na.dot(b[2]) < 0.97:
						continue
					var o: Vector2 = b[1] - ca
					var along := absf(o.dot(ta))
					var across := absf(o.dot(na))
					var err := absf(along - (float(a[3]) + float(b[3])) * 0.5)
					if across > 1.6 or err > 0.9 or absf(float(a[4]) - float(b[4])) > 3.0:
						continue
					if err + across * 0.5 < best_err:
						best_err = err + across * 0.5
						best = lj
		if best >= 0:
			var b: Array = list[best]
			var fa: Vector2 = ca + na * float(a[4]) * 0.5
			var fb: Vector2 = b[1] + (b[2] as Vector2) * float(b[4]) * 0.5
			var ga: float = a[5]
			var gb: float = b[5]
			var g := ga if is_nan(gb) else (gb if is_nan(ga) else minf(ga, gb))
			if _emit(res, pair_model, (fa + fb) * 0.5, na, float(a[3]) + float(b[3]), (float(a[4]) + float(b[4])) * 0.5, g, [a[0], b[0]], rc):
				used[li] = true
				used[best] = true
				continue
		if single_model != "":
			if _emit(res, single_model, ca + na * float(a[4]) * 0.5, na, a[3], a[4], a[5], [a[0]], rc):
				used[li] = true


## Stretch along the street and in depth for a model at this size, or Vector2.ZERO if it does not fit.
static func _scale(model: String, w: float, d: float) -> Vector2:
	var md: Dictionary = MODELS[model]
	var sx := w / float(md["w"])
	if sx < 0.82 or sx > 1.25:
		return Vector2.ZERO
	var deff: float = md["d"] if d < float(md["d"]) + 2.0 else md["back"]
	return Vector2(sx, clampf(d / deff, 0.85, 1.2))


## How a model fits at front-wall midpoint f: FIT_NONE (wrong size, or the house front is on the pavement),
## FIT_BARE (no room for its front garden: drawn without it, the street's own garden fronts take over),
## FIT_GARDEN (its front garden ends behind the pavement).
static func _fits(model: String, f: Vector2, n: Vector2, w: float, d: float, rc: Array) -> int:
	var s := _scale(model, w, d)
	if s == Vector2.ZERO:
		return FIT_NONE
	var road := _road_rc(rc, f)
	if road.z < 0.0:
		return FIT_NONE
	var gap := Vector2(road.x, road.y).distance_to(f) - road.z * 0.5 - PAVE
	if gap >= float(MODELS[model]["garden"]) * s.y - 0.3:
		return FIT_GARDEN
	return FIT_BARE if gap >= BARE_GAP else FIT_NONE


## Adds one model at front-wall midpoint f facing n; replaces footprints `idx`. False if it does not fit.
## `fit` < 0: work it out here; otherwise FIT_GARDEN or FIT_BARE as already decided by the caller.
static func _emit(res: Dictionary, model: String, f: Vector2, n: Vector2, w: float, d: float, g: float, idx: Array, rc: Array, fit := -1) -> bool:
	if _warm and not _mesh.has(model):
		# the .glb did not load: keep the generic box rather than leave a hole
		_why(res, "model missing (" + model + ")")
		return false
	if fit < 0:
		fit = _fits(model, f, n, w, d, rc)
	if fit == FIT_NONE:
		_why(res, "no room / scale (" + model + ")")
		return false
	var s := _scale(model, w, d)
	var md: Dictionary = MODELS[model]
	var y0 := g if not is_nan(g) else Terrain.height(f.x, f.y)
	var bx := Vector3(n.y, 0.0, -n.x) * s.x
	var bz := Vector3(n.x, 0.0, n.y) * s.y
	var xf := Transform3D(Basis(bx, Vector3.UP, bz), Vector3(f.x, y0, f.y))
	var seed := _hs(f.x * 0.173 + f.y * 0.311)
	var door := Color(DOORS[int(_hs(seed * 91.3 + 2.0) * DOORS.size()) % DOORS.size()])
	(res["inst"] as Array).append([model, xf, Color(door.r, door.g, door.b, maxf(seed, 0.001)), fit == FIT_BARE])
	for i in idx:
		(res["replaced"] as Array).append(i)
	res["counts"][model] += 1
	if fit == FIT_BARE:
		res["counts"]["no front garden"] += 1
	# collision: the main block's four walls and its top at the eaves
	var hw: float = md["w"] * 0.5
	var dd: float = md["d"]
	var top: float = float(md["eave"]) + float(md["rise"]) * 0.5
	var p := [Vector3(-hw, -0.4, 0), Vector3(hw, -0.4, 0), Vector3(hw, -0.4, -dd), Vector3(-hw, -0.4, -dd)]
	var col := PackedVector3Array()
	for k in 4:
		var a: Vector3 = xf * p[k]
		var b: Vector3 = xf * p[(k + 1) % 4]
		var a1 := a + Vector3(0, top + 0.4, 0)
		var b1 := b + Vector3(0, top + 0.4, 0)
		col.append_array(PackedVector3Array([a, b, b1, a, b1, a1]))
	var t0: Vector3 = xf * (p[0] as Vector3 + Vector3(0, top + 0.4, 0))
	var t1: Vector3 = xf * (p[1] as Vector3 + Vector3(0, top + 0.4, 0))
	var t2: Vector3 = xf * (p[2] as Vector3 + Vector3(0, top + 0.4, 0))
	var t3: Vector3 = xf * (p[3] as Vector3 + Vector3(0, top + 0.4, 0))
	col.append_array(PackedVector3Array([t0, t1, t2, t0, t2, t3]))
	(res["col"] as Array).append(col)
	if fit == FIT_GARDEN:
		# the model brings its own front garden and wall: note the plot from the house front to just past the back
		# of the pavement, so TileBuilder (through bgrid) puts no second hedge or wall, tree or paving on it
		var road := _road_rc(rc, f)
		var reach := float(md["garden"]) * s.y
		if road.z >= 0.0:
			reach = maxf(reach, Vector2(road.x, road.y).distance_to(f) - road.z * 0.5 - PAVE + 0.3)
		var zr := reach / s.y
		var gr := PackedVector2Array()
		for q: Vector3 in [Vector3(-hw, 0, 0), Vector3(hw, 0, 0), Vector3(hw, 0, zr), Vector3(-hw, 0, zr)]:
			var wq: Vector3 = xf * q
			gr.append(Vector2(wq.x, wq.z))
		(res["gardens"] as Array).append(gr)
	return true


## Makes the drawing nodes for a plan: per model and 64 m block, a MultiMeshInstance3D of full models
## (tint in custom data) to NEAR_END and one of stand-ins from NEAR_END to FAR_END. The nodes are not in the
## tree, so this may run on a tile worker (main.gd's _prebuild) once warm() has been done on the main thread.
static func build(p: Dictionary) -> Node3D:
	warm()
	var root := Node3D.new()
	root.name = "Houses"
	var groups := {}   # "model|cx|cz" -> [model, cell, indices into inst]
	var inst: Array = p.get("inst", [])
	for i in inst.size():
		var o: Vector3 = (inst[i][1] as Transform3D).origin
		var cl := Vector2i(floori(o.x / CELL), floori(o.z / CELL))
		var bare: bool = inst[i].size() > 3 and inst[i][3]
		var key := "%s|%d|%d|%d" % [inst[i][0], cl.x, cl.y, int(bare)]
		if not groups.has(key):
			groups[key] = [inst[i][0], cl, [], bare]
		(groups[key][2] as Array).append(i)
	for key in groups:
		var model: String = groups[key][0]
		if not _mesh.has(model):
			continue
		var cell: Vector2i = groups[key][1]
		var ids: Array = groups[key][2]
		var bare: bool = groups[key][3]
		var mid := Vector3((cell.x + 0.5) * CELL, (inst[ids[0]][1] as Transform3D).origin.y, (cell.y + 0.5) * CELL)
		var to_local := Transform3D(Basis(), -mid)
		var inner: Transform3D = _xf[model]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _bare[model] if bare else _mesh[model]
		mm.instance_count = ids.size()
		var fm := MultiMesh.new()
		fm.transform_format = MultiMesh.TRANSFORM_3D
		fm.mesh = _far[model]
		fm.instance_count = ids.size()
		var near_box: AABB = mm.mesh.get_aabb()
		var far_box: AABB = fm.mesh.get_aabb()
		var box := AABB()
		for j in ids.size():
			var it: Array = inst[ids[j]]
			var lx: Transform3D = to_local * (it[1] as Transform3D)
			var one: AABB = (lx * inner * near_box).merge(lx * far_box)
			box = one if j == 0 else box.merge(one)
			mm.set_instance_transform(j, lx * inner)
			mm.set_instance_custom_data(j, it[2])
			fm.set_instance_transform(j, lx)
		var near := MultiMeshInstance3D.new()
		near.name = "%s%s_%d_%d" % [model, "_bare" if bare else "", cell.x, cell.y]
		near.multimesh = mm
		near.position = mid
		near.visibility_range_end = NEAR_END
		# one box for both levels: the range is measured to its middle, and with a box each the two middles lay up to 3 m
		# apart, so there was a distance at which neither was drawn (or both)
		near.custom_aabb = box
		root.add_child(near)
		var far := MultiMeshInstance3D.new()
		far.name = "%s%s_far_%d_%d" % [model, "_bare" if bare else "", cell.x, cell.y]
		far.multimesh = fm
		far.position = mid
		far.custom_aabb = box
		far.visibility_range_begin = NEAR_END
		far.visibility_range_end = FAR_END
		far.visibility_range_end_margin = 20.0
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(far)
	return root


## plan() and build() in one call. Returns {node, replaced, col, gardens, counts}.
static func place(tile_res: Dictionary, footprints: Array) -> Dictionary:
	var p := plan(tile_res, footprints)
	return {"node": build(p), "replaced": p["replaced"], "col": p["col"], "gardens": p["gardens"], "counts": p["counts"]}
