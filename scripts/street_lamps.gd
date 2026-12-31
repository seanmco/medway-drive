extends Node3D
## All street lamps near the camera (2.7.0): posts in three levels of detail, a glow round each head, real lights for the
## nearest, and for all the others one small picture of their light from above (lamp_field), read once by the shaders of
## roads, pavements, fields, walls and roofs. One node of this for the whole game, made by daynight.gd.
##
## Places come from the tile as it is (tile_builder.gd's `heads`, and the lanterns of the hand-made streets):
##   worker thread:  list = StreetLamps.of_tile(res, key)     also takes the old columns out of the tile's `detail`
##                   made = lamps.make(list)
##   main thread:    lamps.add(made)                          made.node goes on the tile; when it leaves the tree the lamps go too
##   every frame:    lamps.night, lamps.wet, lamps.quality 0..3, lamps.update(camera_place)
## A lamp is [foot, arm, kind, height] and, for one whose post is drawn by a hand-made street, a fifth entry
## {"head": place of the light, "k": strength, "halo": size}: then only its light and glow are made here.

# colour, strength, light range as a multiple of the height, arm length, light below the given height, glow of the glass, size of the glow
const KIND := {
	"led": [Color(1.0, 0.86, 0.68), 17.0, 3.35, 1.0, 0.12, 1.0, 1.0],
	"sodium": [Color(1.0, 0.45, 0.12), 19.0, 3.4, 1.15, 0.12, 1.0, 1.0],
	"lantern": [Color(1.0, 0.74, 0.46), 5.5, 5.0, 0.0, 0.0, 0.45, 0.8],
	"wall": [Color(1.0, 0.76, 0.50), 24.0, 5.0, 0.55, 0.12, 0.8, 0.6],
	"mast": [Color(1.0, 0.86, 0.68), 11.0, 3.6, 0.0, 0.1, 1.6, 2.2],
	"bollard": [Color(1.0, 0.80, 0.56), 11.0, 7.0, 0.0, 0.12, 0.35, 0.22],
	"canopy": [Color(1.0, 0.92, 0.80), 15.0, 3.3, 0.0, 0.0, 1.0, 1.0]}      # lights of the fuel stations: no post, whiter than the street's
const MODELS := {"led": [5, 6, 8, 10], "sodium": [5, 6, 8, 10], "lantern": [4], "wall": [0], "mast": [20], "bollard": [1], "canopy": [0]}
const ORANGE := 4                   # one side street in so many keeps the older orange lamps (0: none), whole streets by name
const POOL := [8, 18, 28, 32]       # real lights by preset
const SHADOWS := [0, 0, 1, 3]       # of them, how many throw shadows (about 0.35 ms each on a Quadro RTX 4000)
const LOD := [35.0, 130.0, 900.0]   # near, middle and far post
const BLOCK := 250.0                # posts are drawn in squares of this size, so far ones cost nothing
const CELL := 128.0                 # squares for finding the nearest lamps
const SIZE := 512                   # the picture: 512 x 512 points of 2 m
const TEXEL := 2.0
const FAR := 140.0                  # no real light beyond this (for a lamp with a range of REF metres; smaller ones sooner, bigger ones later)
const REF := 28.0
const TREE := 0.6                   # a kerb post nearer than this to the middle of a tree, or touching a garden hedge, moves along the kerb ...
const SPOT := [1.0, 0.3]            # ... to the nearest spot this far from every tree (clear of a bush's leaves), and from hedges, walls, fences and whatever else stands there
const BELOW := 7.0                  # a lamp standing this much above the camera (over a tunnel) lights through the picture only

signal list_changed

const Greenery = preload("res://scripts/greenery.gd")

var quality := 2
var real := -1                      # -1: from the preset (tests set another number)
var shade := -1                     # the same for lamps that throw shadows
var night := 0.0
var wet := 0.0                      # a wet road mirrors: the lamps' own shine on it is less
var last_us := 0
var worst_us := 0
var _tiles := {}                    # node -> what make() returned
var _lights: Array[SpotLight3D] = []
var _round: Array[OmniLight3D] = []      # lanterns shine all round, on the house fronts above them too
var _up_i := {}                     # number in _near -> number in the upward picture
var _vp := SubViewport.new()        # light on the ground
var _vw := SubViewport.new()        # ... on walls
var _vu := SubViewport.new()        # ... of lanterns, upwards
var _mm2 := MultiMesh.new()
var _mm3 := MultiMesh.new()
var _over: Array[Node2D] = []       # the drawing nodes of the three pictures, moved with the camera
var _pool: ShaderMaterial
var _models: Array = []
var _halo := ShaderMaterial.new()
var _meshes := {}
var _org := Vector2(1e9, 1e9)
var _w := PackedFloat32Array()      # share of each lamp that the picture carries
var _near: Array = []               # lamps of the tiles the picture touches: [head place, colour x strength, id, height, range, ground height, distance factor, lantern]
var _parts: Array = []              # [tile's record, its first index in _near]
var _cand: Array = []               # the nearest few of them, picked again after every few metres
var _part: Array = []               # those with a real light now
var _picked := Vector3(1e9, 0, 0)
var _pick_n := -1
var _last_night := -1.0
var _shone := true


func _init() -> void:
	for k in 4:                     # near, middle, far, and one that only throws shadows
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/lamp_model.gdshader")
		_models.append(m)
		if k < 3: m.set_shader_parameter("reach", Vector2(0.0 if k == 0 else LOD[k - 1], LOD[k]))
	_halo.shader = load("res://shaders/lamp_halo.gdshader")
	var sc: Node = (load("res://assets/models/street_lamps.glb") as PackedScene).instantiate()
	for n in sc.find_children("*", "MeshInstance3D", true, false): _meshes[str(n.name)] = n.mesh
	sc.free()


func _ready() -> void:
	for v: SubViewport in [_vp, _vw, _vu]:
		v.size = Vector2i(SIZE, SIZE)
		v.use_hdr_2d = true
		v.transparent_bg = true
		v.disable_3d = true
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		v.msaa_2d = Viewport.MSAA_DISABLED
		add_child(v)
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	for mm: MultiMesh in [_mm2, _mm3]:
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = q
	_pool = ShaderMaterial.new()
	_pool.shader = load("res://shaders/lamp_pool.gdshader")
	for e in [[_vp, _mm2, "", "lamp_field"], [_vw, _mm2, "walls", "lamp_walls"], [_vu, _mm3, "up", "lamp_up"]]:
		var mi := MultiMeshInstance2D.new()
		mi.multimesh = e[1]
		if e[2] == "":
			mi.material = _pool
		else:
			var m := ShaderMaterial.new()
			m.shader = _pool.shader
			m.set_shader_parameter(e[2], true)
			mi.material = m
		(e[0] as SubViewport).add_child(mi)
		_over.append(mi)
		RenderingServer.global_shader_parameter_set(e[3], (e[0] as SubViewport).get_texture())
	for i in 32:
		var l := SpotLight3D.new()
		l.rotation.x = -PI / 2.0
		l.spot_angle = 76.0
		l.spot_angle_attenuation = 1.6
		l.spot_attenuation = 1.0
		l.light_size = 0.12
		l.shadow_enabled = false
		l.visible = false
		l.shadow_bias = 0.06
		add_child(l)
		_lights.append(l)
		var o := OmniLight3D.new()
		o.omni_attenuation = 1.0
		o.shadow_enabled = false
		o.visible = false
		add_child(o)
		_round.append(o)


# ---------- from the tile (worker thread) ----------

## The lamps of a finished tile, as today's rule set them. The rule's own columns (tile_builder._dress and the paved High
## Streets) are taken out of res.detail and stand here again as new ones; lanterns drawn by the hand-made streets stay, and
## get the new light. extra: more light places in the form of `heads` (LandmarkSets.lamp_heads). key: the tile, for the lights of
## its fuel stations (they are among extra, but are not street lanterns).
static func of_tile(res: Dictionary, extra: Array, key := "") -> Array:
	var heads: Array = res.get("heads", []) + extra
	if heads.is_empty(): return []
	var list: Array = []
	var by := {}                     # head place, rounded -> its number
	for i in heads.size():
		var p: Vector3 = heads[i][0]
		by[Vector3i((p * 2.0).round())] = i
	var done := {}
	var d: Array = res.detail
	var v: PackedVector3Array = d[0]
	var c: PackedColorArray = d[2]
	var cut := PackedInt32Array()    # [from, to) in order
	var kerb: Array = []             # the posts of the ordinary streets: [number in list, number in heads, from, to]
	# [colour of the lens, how many vertices of the same lamp come before the lens, length of the arm]
	for k in [[TileBuilder.lin("#d8d8d0"), 72, 1.3], [TileBuilder.lin("#f1ecdc"), 144, 0.55]]:
		var at := c.find(k[0])
		while at >= 0:
			var from: int = at - int(k[1])
			var lens := AABB(v[at], Vector3.ZERO)
			for i in range(at + 1, mini(at + 36, v.size())): lens = lens.expand(v[i])
			var mid := lens.get_center()
			var i := -1
			if from >= 0 and at + 36 <= v.size() and c[at + 35] == k[0]: i = _head_at(by, heads, mid)
			if i >= 0 and not done.has(i):
				var post := AABB(v[from], Vector3.ZERO)
				for j in range(from + 1, from + 36): post = post.expand(v[j])
				var foot := Vector3(post.get_center().x, post.position.y, post.get_center().z)
				var arm := Vector2(mid.x - foot.x, mid.z - foot.z)
				if absf(arm.length() - float(k[2])) < 0.3 and post.size.x < 0.6 and post.size.z < 0.6:
					var tall := roundf(mid.y - foot.y)
					list.append([foot, arm, "sodium" if tall < 7.0 and _orange(res, foot) else "led", tall])
					done[i] = true
					cut.append_array([from, at + 36])
					if k[1] == 72: kerb.append([list.size() - 1, i, from, at + 36])
			at = c.find(k[0], at + 36)
	var hedges: Array = []           # as they are drawn, worked out only if a post stands close to one
	for e: Array in _blocked(res, list, kerb, hedges): _move(res, list, heads, e, hedges)
	if not cut.is_empty(): res.detail = _without(d, cut)
	res["plates"] = range((res.get("heads", []) as Array).size()).filter(func(i: int) -> bool: return not done.has(i)).map(func(i: int) -> Array: return heads[i])
	var station := _station_heads(key)
	var lit := PackedVector2Array()
	for i in heads.size():
		if done.has(i) or float(heads[i][2]) > 0.0: lit.append(Vector2(heads[i][0].x, heads[i][0].z))
	for i in heads.size():
		if done.has(i): continue
		var h: Array = heads[i]
		var p: Vector3 = h[0]
		if station.has(p):
			var r: float = h[4]                   # what it is shows in its reach: 17 a post, 13 under the roof, 9 and 10 shop and air, 6 the sign
			var tall: float = p.y - float(station[p])
			list.append([Vector3(p.x, p.y - tall, p.z), Vector2(0, -1), "led" if r > 15.0 else "canopy", tall,
				{"head": p, "k": 1.0 if r > 15.0 else (0.75 if r > 11.0 else (0.5 if r > 7.0 else 0.25)), "halo": 0.8 if r > 15.0 else 0.0}])
			continue
		var bare: bool = float(h[2]) <= 0.0       # a helper of the old lights, no lamp: needed only where no lamp is near
		if bare:
			var q := Vector2(p.x, p.z)
			var near := false
			for o in lit:
				if q.distance_squared_to(o) < 196.0:
					near = true
					break
			if near: continue
		var g := Terrain.height(p.x, p.z)
		var up := p.y - g
		if up < 1.6 or up > 12.0: up = 5.0
		var small: bool = up < 5.2 and float(h[2]) <= 0.35
		var ax: Vector2 = h[1]
		list.append([Vector3(p.x, p.y - up, p.z), Vector2(-ax.y, ax.x), "lantern" if small else "led", up,
			{"head": p, "k": (0.4 if bare else 1.0) * sqrt(float(h[5]) if h.size() > 5 else 1.0), "halo": 0.0 if bare else (0.45 if up < 3.2 else 0.8)}])
	return list


## Those of the posts in `kerb` that stand in a hedge or a tree. The rule of tile_builder._dress() knows neither (and stays as it
## is: the baked tiles are worked out from it). Some 4 ms of the seconds that a tile takes.
static func _blocked(res: Dictionary, list: Array, kerb: Array, hedges: Array) -> Array:
	var near := {}                   # squares of 4 m round each post -> the posts
	for e: Array in kerb:
		var foot: Vector3 = list[e[0]][0]
		var c := Vector2i(floori(foot.x / 4.0), floori(foot.z / 4.0))
		for x in range(-1, 2):
			for z in range(-1, 2):
				if not near.has(c + Vector2i(x, z)): near[c + Vector2i(x, z)] = []
				near[c + Vector2i(x, z)].append(e)
	var out: Array = []
	if near.is_empty(): return out
	var tr: PackedFloat32Array = res.get("trees", PackedFloat32Array())
	for i in range(0, tr.size() - 4, 5):
		for e: Array in near.get(Vector2i(floori(tr[i] / 4.0), floori(tr[i + 1] / 4.0)), []):
			var foot: Vector3 = list[e[0]][0]
			if Vector2(foot.x - tr[i], foot.z - tr[i + 1]).length() < TREE and not out.has(e): out.append(e)
	# a hedge is a row of blocks of 36 corners, 2 m long: one corner in 36 meets every one of them
	var v: PackedVector3Array = res.detail[0]
	var c: PackedColorArray = res.detail[2]
	for i in range(0, c.size(), 36):
		var green := c[i].g
		if green < 0.05 or green > 0.12 or not Greenery.is_hedge(c[i]): continue
		for e: Array in near.get(Vector2i(floori(v[i].x / 4.0), floori(v[i].z / 4.0)), []):
			if out.has(e): continue
			var foot: Vector3 = list[e[0]][0]
			for t in range(maxi(0, i / 3 - 11) * 3, mini(i + 36, c.size() - 2), 3):
				if Greenery.is_hedge(c[t]) and _gap(Vector2(foot.x, foot.z), v[t], v[t + 1], v[t + 2]) < 0.5:
					# the hedge that is drawn is one line through the blocks and a little deeper
					if hedges.is_empty(): hedges.append_array(Greenery.garden_hedges(res.duplicate()))
					if _to_hedge(hedges, Vector2(foot.x, foot.z)) < 0.08: out.append(e)      # half a post
					break
	return out


## Moves one post along its kerb to the nearest free spot, with its light. If there is none within 10 m it stays.
static func _move(res: Dictionary, list: Array, heads: Array, e: Array, hedges: Array) -> void:
	if hedges.is_empty(): hedges.append_array(Greenery.garden_hedges(res.duplicate()))
	var lamp: Array = list[e[0]]
	var foot: Vector3 = lamp[0]
	var arm: Vector2 = lamp[1]
	var q := Vector2(foot.x, foot.z)
	var o := _road_of(res, q, -1)
	if o < 0: return
	var road := int(res.segs[o + 4])
	var was := _height_on(res, o, q)
	var axis := Vector2(-arm.y, arm.x).normalized()
	for step in range(1, 41):
		for way: float in [0.25, -0.25]:
			var p := q + axis * step * way
			var s := _road_of(res, p, road)
			if s < 0: continue
			var a := Vector2(res.segs[s], res.segs[s + 1])
			var b := Vector2(res.segs[s + 2], res.segs[s + 3])
			var on_road := Geometry2D.get_closest_point_to_segment(p, a, b)
			if absf((p - on_road).normalized().dot((b - a).normalized())) > 0.3: continue      # past the end of the road
			var side := (p - on_road).normalized()
			p = on_road + side * (float(res.roads[road][3]) * 0.5 + 0.55)
			var y := foot.y + _height_on(res, s, p) - was
			if not _free(res, p, y, e) or _to_hedge(hedges, p) < 0.2: continue
			var arm2 := -side * arm.length()
			var h: Array = heads[e[1]]
			h[0] = Vector3(p.x + arm2.x, h[0].y + y - foot.y, p.y + arm2.y)
			h[1] = Vector2(-side.y, side.x) * signf(Vector2(-side.y, side.x).dot(h[1]))
			lamp[0] = Vector3(p.x, y, p.y)
			lamp[1] = arm2
			return


## The stretch of road whose kerb the place stands at (its first number in res.segs), or -1. road: only of this one.
static func _road_of(res: Dictionary, q: Vector2, road: int) -> int:
	var best := 0.3 if road < 0 else 3.0
	var out := -1
	var c := Vector2i(floori(q.x / 40.0), floori(q.y / 40.0))
	for x in range(-1, 2):
		for z in range(-1, 2):
			for si in res.grid.get(c + Vector2i(x, z), []):
				var o := int(si) * TileBuilder.SEG
				var ri := int(res.segs[o + 4])
				if ri >= res.roads.size() or road >= 0 and ri != road: continue
				var off := absf(TileBuilder.seg_dist(res.segs, si, q) - float(res.roads[ri][3]) * 0.5 - 0.55)
				if off < best:
					best = off
					out = o
	return out


static func _height_on(res: Dictionary, o: int, q: Vector2) -> float:
	var s: PackedFloat32Array = res.segs
	if s[o + 5] == 0.0 and s[o + 6] == 0.0: return Terrain.height(q.x, q.y)
	var a := Vector2(s[o], s[o + 1])
	var b := Vector2(s[o + 2], s[o + 3])
	return lerpf(s[o + 5], s[o + 6], a.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) / maxf(a.distance_to(b), 0.01))


## Can a post stand here? Clear of every road (as the rule has it), trees, parked cars, and all that is built or stands on the pavement.
static func _free(res: Dictionary, q: Vector2, y: float, e: Array) -> bool:
	if TileBuilder._kerb_dist(res.grid, res.segs, res.roads, q) < 0.3: return false
	var tr: PackedFloat32Array = res.trees
	for i in range(0, tr.size() - 4, 5):
		var d := Vector2(q.x - tr[i], q.y - tr[i + 1]).length()
		if d < SPOT[0]: return false
		var h := Greenery._height(tr, i)
		if h < 3.0 and d < h * 0.8: return false      # a bush: leaves down to the ground
	var pk: PackedFloat32Array = res.get("parked", PackedFloat32Array())
	for i in range(0, pk.size() - 5, 6):
		if Vector2(q.x - pk[i], q.y - pk[i + 2]).length() < 2.7: return false
	var houses: Dictionary = res.get("houses", {})
	var sets := [res.detail[0], res.walls[0], houses.get("col", PackedVector3Array())]
	for n in sets.size():
		var v: PackedVector3Array = sets[n]
		for t in range(0, v.size() - 2, 3):
			if absf(v[t].x - q.x) > 30.0 or absf(v[t].z - q.y) > 30.0: continue
			if n == 0 and t >= e[2] and t < e[3]: continue      # the post itself
			if maxf(v[t].y, maxf(v[t + 1].y, v[t + 2].y)) < y + 0.2 or minf(v[t].y, minf(v[t + 1].y, v[t + 2].y)) > y + 3.0: continue
			if _gap(q, v[t], v[t + 1], v[t + 2]) < SPOT[1]: return false
	return true


## From a place to the side of the nearest hedge of Greenery.garden_hedges(); below 0 in it.
static func _to_hedge(hedges: Array, q: Vector2) -> float:
	var out := INF
	for h: Dictionary in hedges:
		var l: PackedVector3Array = h.line
		for i in l.size() - 1:
			out = minf(out, q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(l[i].x, l[i].z), Vector2(l[i + 1].x, l[i + 1].z))) - float(h.deep) * 0.5)
	return out


## From a place to a triangle, seen from above; 0 inside it.
static func _gap(q: Vector2, a3: Vector3, b3: Vector3, c3: Vector3) -> float:
	var a := Vector2(a3.x, a3.z)
	var b := Vector2(b3.x, b3.z)
	var c := Vector2(c3.x, c3.z)
	if absf((b - a).cross(c - a)) > 0.001 and Geometry2D.point_is_inside_triangle(q, a, b, c): return 0.0
	var out := INF
	for l: Array in [[a, b], [b, c], [c, a]]: out = minf(out, q.distance_to(Geometry2D.get_closest_point_to_segment(q, l[0], l[1])))
	return out


## The lights of the tile's fuel stations: place -> height of the forecourt under it.
static func _station_heads(key: String) -> Dictionary:
	var out := {}
	for s: Dictionary in FuelStations.here(key):
		if s.tiles[0] != key: continue
		var top := TriangleMesh.new()
		top.create_from_faces(FuelStations.faces(s.solid, Vector3(s.x, 0, s.z)))
		for h: Array in s.heads:
			var p := Vector3(h[0], h[1], h[2])
			out[p] = clampf(FuelStations.on(top, p, float(s.y)), p.y - 9.0, p.y - 2.0)
	return out


static func _head_at(by: Dictionary, heads: Array, mid: Vector3) -> int:
	var c := Vector3i((mid * 2.0).round())
	for x in [0, -1, 1]:
		for y in [0, -1, 1]:
			for z in [0, -1, 1]:
				var i: int = by.get(c + Vector3i(x, y, z), -1)
				if i >= 0 and (heads[i][0] as Vector3).distance_to(mid) < 0.3: return i
	return -1


## The mesh arrays without the triangles of the runs [from, to, ...].
static func _without(d: Array, cut: PackedInt32Array) -> Array:
	var runs: Array = []
	for i in range(0, cut.size(), 2): runs.append(Vector2i(cut[i], cut[i + 1]))
	runs.sort()
	var out := [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	var from := 0
	for r: Vector2i in runs + [Vector2i((d[0] as PackedVector3Array).size(), 0)]:
		if r.x > from:
			for k in 3: out[k].append_array(d[k].slice(from, r.x))
		from = maxi(from, r.y)
	return out + d.slice(3)


## Older orange lamps: whole side streets, always the same ones.
static func _orange(res: Dictionary, foot: Vector3) -> bool:
	if ORANGE < 1: return false
	var grid: Dictionary = res.grid
	var segs: PackedFloat32Array = res.segs
	var q := Vector2(foot.x, foot.z)
	var best := 12.0
	var name := ""
	for si in grid.get(Vector2i(floori(q.x / 40.0), floori(q.y / 40.0)), []):
		var o := int(si) * TileBuilder.SEG
		var dist := q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(segs[o], segs[o + 1]), Vector2(segs[o + 2], segs[o + 3])))
		if dist < best:
			best = dist
			name = String(res.roads[int(segs[o + 4])][0])
	return name != "" and hash(name) % ORANGE == 0


# ---------- making and adding ----------

## The same number 0..1 for the same lamp every time.
static func id_of(p: Vector3) -> float:
	return fposmod(sin(floorf(p.x * 2.0) * 12.9898 + floorf(p.z * 2.0) * 78.233) * 43758.5453, 1.0)


# the same sums as lamp_life.gdshaderinc
static func on(id: float, n: float) -> float:
	return smoothstep(0.12 + 0.34 * id, 0.17 + 0.34 * id, n)


static func flicker(id: float, t: float) -> float:
	if fposmod(id * 97.0, 1.0) > 1.0 / 150.0 or fposmod(t * 0.13 + id * 7.0, 1.0) < 0.45: return 1.0
	return 0.25 + 0.75 * (1.0 if fposmod(sin(floorf(t * 11.0) * 12.9898 + id * 78.233) * 43758.5453, 1.0) >= 0.45 else 0.0)


## Posts and glows of one tile's lamps, not in the tree yet: {node, heavy: [its many children, to be put in a few a frame], lamps, ...}. Any thread.
func make(list: Array) -> Dictionary:
	var node := Node3D.new()
	node.name = "StreetLamps"
	var posts := {}                  # [mesh, block] -> [[Transform3D, Color], ...]
	var glows := {}                  # block of 500 m -> the same
	var mine: Array = []
	var buf := PackedFloat32Array()
	var buf_up := PackedFloat32Array()
	var cells := {}
	var box := Rect2()
	for e: Array in list:
		var k: Array = KIND[e[2]]
		var foot: Vector3 = e[0]
		var opt: Dictionary = e[4] if e.size() > 4 else {}
		var arm: Vector2 = (e[1] as Vector2).normalized()
		if arm == Vector2.ZERO: arm = Vector2(0, -1)
		var id := id_of(foot)
		var r2 := fposmod(id * 53.0, 1.0)
		var r3 := fposmod(id * 211.0, 1.0)
		var tall: float = e[3]
		var c: Color = k[0]
		c = Color(c.r, c.g * (0.97 + 0.06 * r2), c.b * (0.92 + 0.16 * r2))
		var pw: float = 0.90 + 0.20 * r3
		var gl: float = pw * float(k[5])
		var up: float = tall - float(k[4])
		var head: Vector3 = opt.get("head", foot + Vector3(arm.x, 0, arm.y) * float(k[3]) + Vector3.UP * up)
		if opt.is_empty():
			var size: int = MODELS[e[2]][0]
			for m in MODELS[e[2]]:
				if absf(m - tall) < absf(size - tall): size = m
			var b := Basis(Vector3(-arm.y, 0, arm.x), Vector3.UP * (tall / size if size > 0 else 1.0), Vector3(-arm.x, 0, -arm.y))
			var key := ["%s%d" % [e[2], size], Vector2i(floori(foot.x / BLOCK), floori(foot.z / BLOCK))]
			if not posts.has(key): posts[key] = []
			posts[key].append([Transform3D(b, foot + (Vector3.ZERO if size > 0 else Vector3.UP * tall)), Color(c.r * gl, c.g * gl, c.b * gl, id)])
		var halo: float = opt.get("halo", k[6])
		if halo > 0.0:
			var gk := Vector2i(floori(head.x / 500.0), floori(head.z / 500.0))
			if not glows.has(gk): glows[gk] = []
			glows[gk].append([Transform3D(Basis.from_scale(Vector3.ONE * halo), head), Color(c.r * pw, c.g * pw, c.b * pw, id)])
		var s: float = float(k[1]) * pw * (tall / 8.0) * float(opt.get("k", 1.0))
		var reach: float = tall * float(k[2])
		var col := Vector3(c.r, c.g, c.b) * s
		var cell := Vector2i(floori(head.x / CELL), floori(head.z / CELL))
		if not cells.has(cell): cells[cell] = PackedInt32Array()
		cells[cell].append(mine.size())
		mine.append([head, col, id, up, reach, foot.y, clampf(REF / reach, 0.4, 4.0), e[2] == "lantern"])
		box = Rect2(head.x, head.z, 0, 0) if mine.size() == 1 else box.expand(Vector2(head.x, head.z))
		var r := reach / TEXEL
		var one := PackedFloat32Array([r, 0, 0, head.x / TEXEL, 0, r, 0, head.z / TEXEL, col.x, col.y, col.z, 1.0, up, reach, id, foot.y])
		buf.append_array(one)
		if e[2] == "lantern": buf_up.append_array(one)
	var heavy: Array = []
	for key: Array in posts:
		var mid := Vector3((key[1].x + 0.5) * BLOCK, 0, (key[1].y + 0.5) * BLOCK)
		for lod in 4:
			# (three metres of slack for each post; a visibility range is measured to the block's middle)
			var mi := _batch(_meshes["%s_%d" % [key[0], 1 if lod == 3 else lod]], posts[key], mid, _models[lod])
			if lod != 2: mi.visibility_range_end = (LOD[lod] if lod < 2 else 60.0) + BLOCK * 0.72
			if lod == 3: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			heavy.append(mi)
			node.add_child(mi)
	var halos: Array = []
	var q := QuadMesh.new()
	for gk: Vector2i in glows:
		var mi := _batch(q, glows[gk], Vector3((gk.x + 0.5) * 500.0, 0, (gk.y + 0.5) * 500.0), _halo)
		mi.extra_cull_margin = 8.0
		mi.visible = false
		halos.append(mi)
		node.add_child(mi)
	return {"node": node, "heavy": heavy, "halos": halos, "lamps": mine, "buf": buf, "up": buf_up, "cells": cells, "box": box}


static func _batch(mesh: Mesh, what: Array, mid: Vector3, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = what.size()
	var b := PackedFloat32Array()
	b.resize(what.size() * 16)
	for i in what.size():
		var t: Transform3D = what[i][0]
		var o := t.origin - mid
		var c: Color = what[i][1]
		var n := i * 16
		b[n] = t.basis.x.x; b[n + 1] = t.basis.y.x; b[n + 2] = t.basis.z.x; b[n + 3] = o.x
		b[n + 4] = t.basis.x.y; b[n + 5] = t.basis.y.y; b[n + 6] = t.basis.z.y; b[n + 7] = o.y
		b[n + 8] = t.basis.x.z; b[n + 9] = t.basis.y.z; b[n + 10] = t.basis.z.z; b[n + 11] = o.z
		b[n + 12] = c.r; b[n + 13] = c.g; b[n + 14] = c.b; b[n + 15] = c.a
	mm.buffer = b
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.position = mid
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Main thread, when made.node is on its tile.
func add(made: Dictionary) -> void:
	var node: Node3D = made.node
	_tiles[node] = made
	for h: Node3D in made.halos: h.visible = night >= 0.02
	node.tree_exiting.connect(forget.bind(node))
	_org = Vector2(1e9, 1e9)


func forget(node: Node3D) -> void:
	if _tiles.erase(node): _org = Vector2(1e9, 1e9)


func count() -> int:
	var n := 0
	for t in _tiles.values(): n += (t.lamps as Array).size()
	return n


# ---------- every frame ----------

func _recentre(cam: Vector3, o: Vector2) -> void:
	_org = o
	_near = []
	_parts.clear()
	_part.clear()
	_pick_n = -1
	var half := SIZE * TEXEL * 0.5
	var see := Rect2(o, Vector2.ONE * half * 2.0).grow(60.0)
	var buf := PackedFloat32Array()
	var up := PackedFloat32Array()
	_up_i.clear()
	for t: Dictionary in _tiles.values():
		if (t.lamps as Array).is_empty() or not see.intersects(t.box, true): continue
		_parts.append([t, _near.size()])
		if not (t.up as PackedFloat32Array).is_empty():
			var u := up.size() / 16
			for i in (t.lamps as Array).size():
				if t.lamps[i][7]:
					_up_i[_near.size() + i] = u
					u += 1
		_near.append_array(t.lamps)
		buf.append_array(t.buf)
		up.append_array(t.up)
	var y0 := floorf(cam.y / 32.0) * 32.0 - 224.0
	_pool.set_shader_parameter("y0", y0)
	RenderingServer.global_shader_parameter_set("lamp_rect", Vector4(o.x, o.y, 1.0 / (SIZE * TEXEL), y0))
	for n in _over: n.position = -o / TEXEL
	_fill(_mm2, buf)
	_fill(_mm3, up)
	_w.resize(_near.size())
	_w.fill(1.0)
	_vu.render_target_update_mode = SubViewport.UPDATE_ONCE
	list_changed.emit()


## The whole list at once. The first write of a single instance after the list has grown makes the engine keep a copy of its
## own: without it, it would read the list back from the graphics card at the first change (a stall).
static func _fill(mm: MultiMesh, buf: PackedFloat32Array) -> void:
	var n := buf.size() / 16
	if mm.instance_count < n:
		mm.instance_count = ceili(n / 512.0) * 512
		mm.set_instance_color(0, Color.BLACK)
	mm.visible_instance_count = n
	if n == 0: return
	buf.resize(mm.instance_count * 16)
	mm.buffer = buf


## Numbers in _near of the lamps in the squares round a place.
func around(p: Vector3, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var a := Vector2i(floori((p.x - r) / CELL), floori((p.z - r) / CELL))
	var b := Vector2i(floori((p.x + r) / CELL), floori((p.z + r) / CELL))
	for e: Array in _parts:
		var cells: Dictionary = e[0].cells
		var base: int = e[1]
		for x in range(a.x, b.x + 1):
			for z in range(a.y, b.y + 1):
				for i in cells.get(Vector2i(x, z), PackedInt32Array()): out.append(base + i)
	return out


func _far(l: Array, cam: Vector3) -> float:
	return (l[0] as Vector3).distance_to(cam) * float(l[6])


func update(cam: Vector3) -> void:
	var u0 := Time.get_ticks_usec()
	_update(cam)
	last_us = Time.get_ticks_usec() - u0
	worst_us = maxi(worst_us, last_us)


func _update(cam: Vector3) -> void:
	var t := fposmod(Time.get_ticks_msec() / 1000.0, 3600.0)
	var draw := absf(night - _last_night) > 0.002
	var shine := night >= 0.02
	if shine != _shone:
		_shone = shine
		for m: Dictionary in _tiles.values():
			for h: Node3D in m.halos: h.visible = shine
	if not shine and _part.is_empty() and not draw: return      # by day nothing is worked out or drawn
	var c2 := _org + Vector2.ONE * SIZE * TEXEL * 0.5
	if maxf(absf(cam.x - c2.x), absf(cam.z - c2.y)) > 40.0:
		_recentre(cam, (Vector2(cam.x, cam.z) / 32.0).round() * 32.0 - Vector2.ONE * SIZE * TEXEL * 0.5)
		draw = true
	for m: ShaderMaterial in _models: m.set_shader_parameter("now", t)
	_halo.set_shader_parameter("now", t)
	var n: int = 0 if not shine else (real if real >= 0 else int(POOL[clampi(quality, 0, 3)]))
	if n != _pick_n or cam.distance_to(_picked) > 4.0:
		_picked = cam
		_pick_n = n
		var all: Array = []
		if n > 0:
			for i in around(cam, FAR + 20.0):
				var l: Array = _near[i]
				if l[5] > cam.y + BELOW: continue
				var d := _far(l, cam)
				if d < FAR + 20.0: all.append([d, i])
			all.sort()
		_cand.clear()
		for j in mini(n + 14, all.size()): _cand.append(all[j][1])
	var near: Array = []
	for i in _cand: near.append([_far(_near[i], cam), i])
	near.sort()
	# a real light fades out as its lamp nears the end of the queue, and the picture takes over by the same amount
	var edge: float = minf(FAR, near[n][0]) if near.size() > n else FAR
	var ns: int = shade % 10 if shade >= 0 else int(SHADOWS[clampi(quality, 0, 3)])
	var sedge: float = near[ns][0] if near.size() > ns else FAR
	var was := _part
	_part = []
	var share := {}
	for i in was: share[i] = 1.0
	for j in _lights.size():
		var S := _lights[j]
		var O := _round[j]
		if j >= n or j >= near.size():
			if S.visible: S.visible = false
			if O.visible: O.visible = false
			continue
		var i: int = near[j][1]
		var l: Array = _near[i]
		var L: Light3D = O if l[7] else S
		var other: Light3D = S if l[7] else O
		if other.visible: other.visible = false
		var k := 1.0 - smoothstep(edge * 0.6, edge * 0.98, near[j][0])
		if k > 0.0:
			share[i] = 1.0 - k
			_part.append(i)
		var c: Vector3 = l[1]
		var top := maxf(c.x, maxf(c.y, c.z))
		var f := k * on(l[2], night)
		L.visible = f > 0.002
		if not L.visible: continue
		L.position = l[0]
		L.light_color = Color(c.x / top, c.y / top, c.z / top).linear_to_srgb()
		L.light_energy = top * f * flicker(l[2], t)
		if l[7]: O.omni_range = l[4]
		else: S.spot_range = l[4]
		L.light_specular = lerpf(0.5, 0.3, wet)
		if l[7]: continue
		var sh: bool = j < ns and l[4] > 10.0
		if L.shadow_enabled != sh: L.shadow_enabled = sh
		var soft: float = 0.12 if quality > 2 or shade > 9 else 0.0      # soft shadow edges cost too much on High
		if S.light_size != soft: S.light_size = soft
		if sh: L.shadow_opacity = 1.0 - smoothstep(sedge * 0.45, sedge * 0.97, near[j][0])
	for i in share:
		if absf(share[i] - _w[i]) > 0.004 or (share[i] != _w[i] and (share[i] == 0.0 or share[i] == 1.0)):
			var c: Vector3 = _near[i][1]
			_w[i] = share[i]
			_mm2.set_instance_color(i, Color(c.x, c.y, c.z, share[i]))
			if _up_i.has(i):
				_mm3.set_instance_color(_up_i[i], Color(c.x, c.y, c.z, share[i]))
				_vu.render_target_update_mode = SubViewport.UPDATE_ONCE
			draw = true
	if absf(night - _last_night) > 0.002: _vu.render_target_update_mode = SubViewport.UPDATE_ONCE
	if draw:
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_vw.render_target_update_mode = SubViewport.UPDATE_ONCE
		_last_night = night
