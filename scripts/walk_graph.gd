extends RefCounted
## The walking graph of one 1 km tile (roadmap 1.7.0): where pedestrians may walk. Built once per tile from
## the tile's road segments (pavements along both sides of every street the tile builder gives a pavement),
## from the tile's mapped footways and paths when the raw features are passed in, and from pedestrian streets
## (their centre line). Nodes sit every ~12 m; links join them along each pavement, round junction corners,
## and across the road at every junction mouth (informal crossings), now and then mid-block on quiet streets,
## and wherever a mapped footway crosses a road (marked crossings when the map tags them).
## Pure data: safe to build on a worker thread (no scene access; Terrain.height is thread-safe).
## Heights (2.1.1): a way's own heights are not where its surface is drawn. The tile builder eases paths beside or
## over a road down to it, and beside a road with no pavement there is only the ground, so walkers went up to 2.5 m
## up in the air (Chatham Hill) or sank in. Nodes now take the height of the surface drawn under them, and a link
## that is not a straight slope carries that surface's height every PSTEP metres (foot_y()).
##
## INTEGRATION (main.gd, done by the integration agent; see also scripts/pedestrians.gd)
##   const WalkGraph = preload("res://scripts/walk_graph.gd")
##   In _job(key) (worker thread), right after `var res := TileBuilder.build(...)`:
##       res["walk"] = WalkGraph.new().build(res, data if data is Array else [], key)
##     (`data` is the parsed tile JSON that TileBuilder.build received: it holds the footways.)
##   In _tile_ready(key), after `t.state = "ready"`:   pedestrians.add_tile(key, res.get("walk"))
##   At both tiles.erase(key) sites:                    pedestrians.remove_tile(key)
##   If the walk graph is not built in _job, pedestrians.add_tile(key, tiles[key]) builds one from segs/roads
##   only (no footways) on a WorkerThreadPool task.
##
## What a tile result holds that this reads (tile_builder.gd build()): "segs" (PackedFloat32Array, 7 floats per
## road segment: ax, az, bx, bz, road index, height a, height b) and "roads" ([name, ref, highway, width,
## oneway, lanes, roundabout]). The tile builder does not keep has_pave per road, so pavements follow its own
## rule by road type (residential, living_street, unclassified, tertiary, secondary, primary). Raw features:
## [{"t": tags, "p": [x*10, z*10, ...], "e": [height*10, ...]}].

const SEG := 7
const STEP := 12.0        # metres between nodes along a pavement
const FSTEP := 10.0       # along a footway
const CELL := 20.0        # node lookup grid
const RCELL := 40.0       # road lookup grid (build only)
const KERB := 0.12        # pavement top above the road surface
const PSTEP := 1.2        # metres between the heights kept along a link
const UP := 1.5           # a surface up to this far above the way's own height can be the one walked on
const STEP_UP := 0.5      # where two lie one over the other, walkers stay on the one this near their last height
const OFF_PAVE := 1.5     # no pavement line where the surface lies further than this below its road
const MAX_STEP := 1.2     # a link with a drop or rise of more than this between two heights is not walkable
const LAT := 0.5          # how far to either side walkers on a pavement spread (pedestrians.gd _lat) ...
const LAT_OFF := 0.1      # ... and how much the surface there may differ before they keep off that side
const FLAT := 0.03        # a link this near a straight slope all along keeps no heights
const PAVE_OFF := 1.0     # pavement centre beyond the carriageway edge (the builder's pavement is 2 m wide)
const JOIN_R := 14.0      # chain ends join other nodes this close (corners, footway ends)
const MAX_CROSS_W := 15.0 # widest road crossed informally at a junction mouth
const MIDBLOCK := 150.0   # informal mid-block crossing spacing on quiet streets

## Road types that get pavements on both sides, with the spawn weight of their nodes.
const PAVE := {"residential": 0.8, "living_street": 1.2, "unclassified": 0.6, "tertiary": 1.0, "secondary": 1.3,
	"primary": 1.3}
## Quiet streets that also get mid-block crossings.
const QUIET := ["residential", "living_street", "unclassified"]
## Road types that are not "car roads" for crossings (people walk over them without waiting).
const NO_CAR := ["service", "track", "pedestrian", "busway", "footway", "path", "cycleway", "bridleway", "steps",
	"raceway", "corridor"]
## Mapped footway types (raw features) with the spawn weight of their nodes.
const FOOT := {"footway": 0.5, "path": 0.3, "cycleway": 0.25, "bridleway": 0.2, "steps": 0.3}

const K_PAVE := 0
const K_FOOT := 1
const K_PED := 2
## Link flags.
const F_ROAD := 1      # crosses a car road: wait for a gap
const F_MARKED := 2    # a mapped crossing (zebra, signals): traffic gives way
const F_OFF_NEG := 4   # the surface steps up or down to the side: no sideways offset below 0 ...
const F_OFF_POS := 8   # ... or none above 0 (offsets as pedestrians.gd counts them, along the link's direction)

var key := ""
var pos := PackedVector3Array()
var kind := PackedByteArray()
var weight := PackedFloat32Array()     # spawn weight (0: never spawn here)
var adj_start := PackedInt32Array()    # CSR: neighbours of i are adj[adj_start[i] .. adj_start[i + 1] - 1]
var adj := PackedInt32Array()
var adj_flag := PackedByteArray()
var adj_prof := PackedInt32Array()     # per link: where its heights start in prof (they run from i to its neighbour; -1: straight)
var adj_pn := PackedInt32Array()       # ... and how many steps there are (heights: one more); negative: read them backwards
var prof := PackedFloat32Array()
var grid := {}                         # Vector2i(floor(x / CELL), floor(z / CELL)) -> PackedInt32Array
var crossing_mid := PackedVector3Array()   # middle of each crossing link (once per link)
var crossing_marked := PackedByteArray()
var build_ms := 0.0
var bare_skipped := 0                   # road stretches on bridges left without pavements (see _bare_bridges)

var _rseg := PackedFloat32Array()      # car road segments: ax, az, bx, bz, half width
var _rgrid := {}
var _nb: Array = []                    # build-time neighbours: Array of Array[int]
var _lf := {}                          # build-time link flags: (min << 20 | max) -> flag
var _has_terrain := false
var _bad := PackedByteArray()          # nodes with nothing to stand on (build only)
var _alt := {}                         # nodes with two surfaces: the one not chosen (build only)
var _lp := {}                          # build-time heights of links: key -> [start in prof, steps], from the lower node up
var _sm: TriangleMesh = null           # the drawn roads, pavements, paths, banks and verge strips (build only)
var _mask: Image = null                # where the ground is not drawn under tarmac ...
var _mbytes := PackedByteArray()       # ... and its pixels, one or two bytes each (grey, or grey and alpha), if it has that format
var _mstep := 0
var _mw := 0
var _n := 201
var _res := 5.0
var _gv := PackedVector3Array()        # the drawn ground's grid
var _ti := 0
var _tj := 0
var _open := false
var no_floor := 0                      # nodes and links left out for want of a surface to walk on
var floor_ms := 0.0


## Build from a tile result (or anything with "segs" and "roads") and, optionally, the tile's raw features
## (for footways). Returns self.
func build(tile: Dictionary, feats: Array = [], tile_key := "") -> RefCounted:
	var t0 := Time.get_ticks_usec()
	key = tile_key
	_has_terrain = Terrain.available()
	var segs: PackedFloat32Array = tile.get("segs", PackedFloat32Array())
	var roads: Array = tile.get("roads", [])
	_index_roads(segs, roads)
	# road polylines: consecutive segments of the same road that join up
	var polys: Array = []
	var cur := -1
	var pts := PackedVector2Array()
	var hts := PackedFloat32Array()
	for o in range(0, segs.size() - SEG + 1, SEG):
		var ri := int(segs[o + 4])
		var a := Vector2(segs[o], segs[o + 1])
		var b := Vector2(segs[o + 2], segs[o + 3])
		if ri == cur and not pts.is_empty() and pts[pts.size() - 1].distance_squared_to(a) < 0.01:
			pts.append(b)
			hts.append(segs[o + 6])
		else:
			if pts.size() >= 2:
				polys.append([cur, pts, hts])
			cur = ri
			pts = PackedVector2Array([a, b])
			hts = PackedFloat32Array([segs[o + 5], segs[o + 6]])
	if pts.size() >= 2:
		polys.append([cur, pts, hts])
	# pavements, pedestrian streets
	var bare := _bare_bridges(feats)
	var sides: Array = []   # [poly, road, left chain, right chain]
	for pl in polys:
		var ri: int = pl[0]
		if ri < 0 or ri >= roads.size():
			continue
		var road: Array = roads[ri]
		var hw: String = road[2]
		var w: float = float(road[3])
		var p: PackedVector2Array = pl[1]
		var h: PackedFloat32Array = pl[2]
		if hw == "pedestrian":
			_chain(p, h, 0.0, STEP, K_PED, 2.5, 0.0, true)
			continue
		if not PAVE.has(hw):
			continue
		# a bridge the builder decks only as wide as its carriageway: a pavement there would hang in the air beside
		# the parapet (Rochester Bridge, 2.0.1: walkers over the river next to the piers)
		if _on_bare_bridge(p, hw, bare):
			bare_skipped += 1
			continue
		var wt: float = PAVE[hw]
		var off := w * 0.5 + PAVE_OFF
		var left := _chain(p, h, off, STEP, K_PAVE, wt, KERB, true)
		var right := _chain(p, h, -off, STEP, K_PAVE, wt, KERB, true)
		sides.append([p, road, left, right])
	# footways from the raw features
	var tile_rect := Rect2()
	var kij := tile_key.split("_")
	if kij.size() == 2 and kij[0].is_valid_int() and kij[1].is_valid_int():
		tile_rect = Rect2(int(kij[0]) * 1000.0 - 30.0, int(kij[1]) * 1000.0 - 30.0, 1060.0, 1060.0)
	for f in feats:
		if not (f is Dictionary) or not f.has("t") or not f.has("p"):
			continue
		var tg: Dictionary = f["t"]
		var fhw: String = str(tg.get("highway", ""))
		if not FOOT.has(fhw) or str(tg.get("area", "")) == "yes" or str(tg.get("tunnel", "no")) not in ["no", "building_passage"]:
			continue
		var raw: Array = f["p"]
		var fp := PackedVector2Array()
		fp.resize(raw.size() >> 1)
		for i in fp.size():
			fp[i] = Vector2(float(raw[i * 2]) * 0.1, float(raw[i * 2 + 1]) * 0.1)
		if fp.size() < 2:
			continue
		if tile_rect.size.x > 0.0 and not tile_rect.has_point(fp[0]) and not tile_rect.has_point(fp[fp.size() - 1]) \
				and not tile_rect.has_point(fp[fp.size() >> 1]):
			continue
		var fh := PackedFloat32Array()
		var e = f.get("e")
		if e is Array and (e as Array).size() == fp.size():
			for v in e:
				fh.append(float(v) * 0.1)
		else:
			for q in fp:
				fh.append(Terrain.height(q.x, q.y) if _has_terrain else 0.0)
		var marked := str(tg.get("footway", "")) == "crossing" or tg.has("crossing")
		_foot_chain(fp, fh, float(FOOT[fhw]), marked)
	_open_floor(tile)
	_floor_nodes()
	_join_ends()
	_crossings(sides)
	_floor_links()
	_finish()
	_sm = null
	_mask = null
	_mbytes = PackedByteArray()
	_gv = PackedVector3Array()
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	return self


# ---------- queries ----------

func size() -> int:
	return pos.size()


func degree(i: int) -> int:
	return adj_start[i + 1] - adj_start[i]


## Nearest node within r metres (horizontal, and within 4 m in height), or -1.
func nearest(p: Vector3, r: float) -> int:
	var best := -1
	var bd := r * r
	var c0 := Vector2i(floori((p.x - r) / CELL), floori((p.z - r) / CELL))
	var c1 := Vector2i(floori((p.x + r) / CELL), floori((p.z + r) / CELL))
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			var cell = grid.get(Vector2i(cx, cz))
			if cell == null:
				continue
			for i in cell:
				var q := pos[i]
				if absf(q.y - p.y) > 4.0:
					continue
				var d := (q.x - p.x) * (q.x - p.x) + (q.z - p.z) * (q.z - p.z)
				if d < bd:
					bd = d
					best = i
	return best


## Node indices in the grid cell holding p (empty array if none). Do not modify the result.
func cell_at(x: float, z: float) -> PackedInt32Array:
	var cell = grid.get(Vector2i(floori(x / CELL), floori(z / CELL)))
	return cell if cell != null else PackedInt32Array()


func stats() -> Dictionary:
	var comps := _components()
	var biggest := 0
	var counts := {}
	for c in comps:
		counts[c] = int(counts.get(c, 0)) + 1
	for c in counts:
		biggest = maxi(biggest, counts[c])
	var marked := 0
	for m in crossing_marked:
		marked += m
	return {"nodes": pos.size(), "links": adj.size() / 2, "crossings": crossing_mid.size(), "marked": marked,
		"components": counts.size(), "biggest": biggest, "ms": build_ms}


## True if the point (x, z) is on a car road's carriageway, widened by margin.
func on_carriageway(p: Vector2, margin := 0.0) -> bool:
	return _road_hit(p, margin)


# ---------- building ----------

func _index_roads(segs: PackedFloat32Array, roads: Array) -> void:
	for o in range(0, segs.size() - SEG + 1, SEG):
		var ri := int(segs[o + 4])
		if ri < 0 or ri >= roads.size():
			continue
		var road: Array = roads[ri]
		if str(road[2]) in NO_CAR:
			continue
		var k := _rseg.size() / 5
		var ax := segs[o]
		var az := segs[o + 1]
		var bx := segs[o + 2]
		var bz := segs[o + 3]
		var hw := float(road[3]) * 0.5
		_rseg.append_array(PackedFloat32Array([ax, az, bx, bz, hw]))
		var m := hw + 1.0
		for cx in range(floori((minf(ax, bx) - m) / RCELL), floori((maxf(ax, bx) + m) / RCELL) + 1):
			for cz in range(floori((minf(az, bz) - m) / RCELL), floori((maxf(az, bz) + m) / RCELL) + 1):
				var c := Vector2i(cx, cz)
				if not _rgrid.has(c):
					_rgrid[c] = PackedInt32Array()
				_rgrid[c].append(k)


## Centre lines of the bridges that carry a pavement-type road but get no pavement from the tile builder, as
## [ax, az, bx, bz] per segment under each road type. The builder's rule (tile_builder.gd build(), has_pave):
## residential and living streets always have pavements; the other types only where the map tags a sidewalk.
## On a bridge without one the deck and its parapets are just the carriageway wide (deck_w = w), so the usual
## pavement line (half the width plus PAVE_OFF) lies outside the parapet, over the water.
func _bare_bridges(feats: Array) -> Dictionary:
	var out := {}
	for f in feats:
		if not (f is Dictionary) or not f.has("t") or not f.has("p"):
			continue
		var tg: Dictionary = f["t"]
		var hw := str(tg.get("highway", ""))
		if not PAVE.has(hw) or str(tg.get("bridge", "no")) == "no":
			continue
		var sw := str(tg.get("sidewalk", ""))
		if sw != "no" and sw != "none" and (hw == "residential" or hw == "living_street" or sw != ""):
			continue
		var raw: Array = f["p"]
		if not out.has(hw):
			out[hw] = PackedFloat32Array()
		var acc: PackedFloat32Array = out[hw]
		for i in range(0, raw.size() - 3, 2):
			acc.append_array(PackedFloat32Array([float(raw[i]) * 0.1, float(raw[i + 1]) * 0.1, float(raw[i + 2]) * 0.1, float(raw[i + 3]) * 0.1]))
		out[hw] = acc
	return out


## Is this road polyline (one mapped way, as the builder cut it) one of the bare bridges? Its middle and both
## quarter points must lie on a bare bridge's centre line of the same road type.
func _on_bare_bridge(p: PackedVector2Array, hw: String, bare: Dictionary) -> bool:
	if not bare.has(hw) or p.size() < 2:
		return false
	var segs: PackedFloat32Array = bare[hw]
	var total := 0.0
	for i in p.size() - 1:
		total += p[i].distance_to(p[i + 1])
	for frac: float in [0.25, 0.5, 0.75]:
		var d := total * frac
		var q := p[p.size() - 1]
		for i in p.size() - 1:
			var sl := p[i].distance_to(p[i + 1])
			if d <= sl:
				q = p[i].lerp(p[i + 1], d / maxf(sl, 0.001))
				break
			d -= sl
		var hit := false
		for o in range(0, segs.size() - 3, 4):
			var c := Geometry2D.get_closest_point_to_segment(q, Vector2(segs[o], segs[o + 1]), Vector2(segs[o + 2], segs[o + 3]))
			if c.distance_squared_to(q) < 1.0:
				hit = true
				break
		if not hit:
			return false
	return true


## On a car road's carriageway (within its half width plus margin)?
func _road_hit(p: Vector2, margin: float) -> bool:
	var cell = _rgrid.get(Vector2i(floori(p.x / RCELL), floori(p.y / RCELL)))
	if cell == null:
		return false
	for k in cell:
		var o: int = k * 5
		var a := Vector2(_rseg[o], _rseg[o + 1])
		var b := Vector2(_rseg[o + 2], _rseg[o + 3])
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		var r := _rseg[o + 4] + margin
		if p.distance_squared_to(q) < r * r:
			return true
	return false


## Does the straight line a-b cross a car road's centre line, or run along inside its carriageway?
func _crosses_road(a: Vector2, b: Vector2) -> bool:
	var c0 := Vector2i(floori(minf(a.x, b.x) / RCELL), floori(minf(a.y, b.y) / RCELL))
	var c1 := Vector2i(floori(maxf(a.x, b.x) / RCELL), floori(maxf(a.y, b.y) / RCELL))
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			var cell = _rgrid.get(Vector2i(cx, cz))
			if cell == null:
				continue
			for k in cell:
				var o: int = k * 5
				var sa := Vector2(_rseg[o], _rseg[o + 1])
				var sb := Vector2(_rseg[o + 2], _rseg[o + 3])
				if Geometry2D.segment_intersects_segment(a, b, sa, sb) != null:
					return true
	return _road_hit((a + b) * 0.5, -0.3)


func _add(q: Vector2, y: float, k: int, wt: float) -> int:
	pos.append(Vector3(q.x, y, q.y))
	kind.append(k)
	weight.append(wt)
	_nb.append([])
	return pos.size() - 1


func _link(a: int, b: int, flag := 0) -> void:
	if a == b or a < 0 or b < 0 or (not _bad.is_empty() and (_bad[a] == 1 or _bad[b] == 1)):
		return
	var lk := (mini(a, b) << 20) | maxi(a, b)
	if _lf.has(lk):
		_lf[lk] = int(_lf[lk]) | flag
		return
	_lf[lk] = flag
	(_nb[a] as Array).append(b)
	(_nb[b] as Array).append(a)


func _linked(a: int, b: int) -> bool:
	return _lf.has((mini(a, b) << 20) | maxi(a, b))


## Nodes along a polyline offset sideways by `off` (left of travel for off > 0). Samples that fall on a car
## road's carriageway are skipped (when `skip_road`), which breaks the chain there. Returns the node index
## of each sample, -1 where skipped.
func _chain(p: PackedVector2Array, h: PackedFloat32Array, off: float, step: float, k: int, wt: float, lift: float,
		skip_road: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	var total := 0.0
	for i in p.size() - 1:
		total += p[i].distance_to(p[i + 1])
	if total < 0.5:
		return out
	var n := maxi(1, ceili(total / step))
	var seg := 0
	var seg_start := 0.0
	var prev := -1
	for s in n + 1:
		var d := total * s / n
		while seg < p.size() - 2 and seg_start + p[seg].distance_to(p[seg + 1]) < d:
			seg_start += p[seg].distance_to(p[seg + 1])
			seg += 1
		var a := p[seg]
		var b := p[seg + 1]
		var sl := maxf(a.distance_to(b), 0.001)
		var u := clampf((d - seg_start) / sl, 0.0, 1.0)
		var dir := (b - a) / sl
		var q := a.lerp(b, u) + Vector2(-dir.y, dir.x) * off
		var y := lerpf(h[seg], h[seg + 1], u) + lift
		if skip_road and _road_hit(q, 0.45):
			out.append(-1)
			prev = -1
			continue
		var id := _add(q, y, k, wt)
		if prev >= 0:
			_link(prev, id)
		prev = id
		out.append(id)
	return out


## A mapped footway: nodes every FSTEP, the ones on a carriageway dropped, the ones either side of a road
## linked straight across it (a crossing).
func _foot_chain(p: PackedVector2Array, h: PackedFloat32Array, wt: float, marked: bool) -> void:
	var total := 0.0
	for i in p.size() - 1:
		total += p[i].distance_to(p[i + 1])
	if total < 1.0:
		return
	var n := maxi(1, ceili(total / FSTEP))
	var seg := 0
	var seg_start := 0.0
	var prev := -1
	var prev_d := 0.0
	for s in n + 1:
		var d := total * s / n
		while seg < p.size() - 2 and seg_start + p[seg].distance_to(p[seg + 1]) < d:
			seg_start += p[seg].distance_to(p[seg + 1])
			seg += 1
		var a := p[seg]
		var b := p[seg + 1]
		var sl := maxf(a.distance_to(b), 0.001)
		var u := clampf((d - seg_start) / sl, 0.0, 1.0)
		var q := a.lerp(b, u)
		if _road_hit(q, 0.3):
			continue
		var id := _add(q, lerpf(h[seg], h[seg + 1], u) + 0.05, K_FOOT, wt)
		if prev >= 0 and d - prev_d < 45.0:
			_link(prev, id, F_MARKED if marked and _crosses_road(Vector2(pos[prev].x, pos[prev].z), q) else 0)
		prev = id
		prev_d = d


## Dead ends (chain ends at junction corners, footway ends, gaps at bends) join the nearest nodes within
## JOIN_R that can be reached without crossing a road.
func _join_ends() -> void:
	var tmp := {}
	for i in pos.size():
		var c := Vector2i(floori(pos[i].x / CELL), floori(pos[i].z / CELL))
		if not tmp.has(c):
			tmp[c] = PackedInt32Array()
		tmp[c].append(i)
	var ends := PackedInt32Array()
	for i in pos.size():
		if (_nb[i] as Array).size() <= 1 and (_bad.is_empty() or _bad[i] == 0):
			ends.append(i)
	for i in ends:
		var p := pos[i]
		var p2 := Vector2(p.x, p.z)
		var own_dir := Vector2.ZERO
		if (_nb[i] as Array).size() == 1:
			var o := pos[int(_nb[i][0])]
			own_dir = (p2 - Vector2(o.x, o.z)).normalized()
		var best := [-1, -1]
		var bd := [JOIN_R * JOIN_R, JOIN_R * JOIN_R]
		var r := int(ceil(JOIN_R / CELL))
		var c0 := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		for cx in range(c0.x - r, c0.x + r + 1):
			for cz in range(c0.y - r, c0.y + r + 1):
				var cell = tmp.get(Vector2i(cx, cz))
				if cell == null:
					continue
				for j in cell:
					if j == i or _linked(i, j) or absf(pos[j].y - p.y) > 2.5:
						continue
					# not back along its own chain
					if (_nb[i] as Array).size() == 1 and _linked(int(_nb[i][0]), j):
						continue
					var q2 := Vector2(pos[j].x, pos[j].z)
					var d := p2.distance_squared_to(q2)
					if own_dir != Vector2.ZERO and (q2 - p2).dot(own_dir) < -0.5 * sqrt(d):
						continue
					if d < bd[1]:
						if d < bd[0]:
							bd[1] = bd[0]
							best[1] = best[0]
							bd[0] = d
							best[0] = j
						else:
							bd[1] = d
							best[1] = j
		var made := 0
		for b in best:
			if b < 0:
				continue
			if _crosses_road(p2, Vector2(pos[b].x, pos[b].z)):
				continue
			_link(i, b)
			made += 1
			if made >= 1 and (_nb[i] as Array).size() >= 2:
				break


## Informal crossings: at both ends of every street with pavements (junction mouths), and every MIDBLOCK
## metres along quiet streets.
func _crossings(sides: Array) -> void:
	for sd in sides:
		var road: Array = sd[1]
		var w := float(road[3])
		if w > MAX_CROSS_W:
			continue
		var left: PackedInt32Array = sd[2]
		var right: PackedInt32Array = sd[3]
		var n := mini(left.size(), right.size())
		if n < 2:
			continue
		for from_end in [false, true]:
			var a := -1
			var b := -1
			for k in mini(3, n):
				var idx: int = n - 1 - k if from_end else k
				if a < 0 and left[idx] >= 0:
					a = left[idx]
				if b < 0 and right[idx] >= 0:
					b = right[idx]
			if a >= 0 and b >= 0 and pos[a].distance_to(pos[b]) < w + 8.0:
				_link(a, b)
		if str(road[2]) in QUIET:
			var every := maxi(2, int(MIDBLOCK / STEP))
			var k := every
			while k < n - 3:
				if left[k] >= 0 and right[k] >= 0:
					_link(left[k], right[k])
				k += every


# ---------- the surface under the feet ----------

## Height of the feet at t (0..1) along link k (an index in adj) of node i.
func foot_y(i: int, k: int, t: float) -> float:
	var n := adj_pn[k]
	if n == 0:
		return lerpf(pos[i].y, pos[adj[k]].y, t)
	return prof_y(adj_prof[k], n, t)


func prof_y(o: int, n: int, t: float) -> float:
	if n < 0:
		n = -n
		t = 1.0 - t
	var f := clampf(t, 0.0, 1.0) * n
	var a := mini(int(f), n - 1)
	return lerpf(prof[o + a], prof[o + a + 1], f - a)


## The surfaces the tile draws that a walker can stand on, as one search tree. Nothing to do for a tile without them
## (a graph built from the road list only, tests): the ways' own heights stay.
func _open_floor(tile: Dictionary) -> void:
	var layers: Array = tile.get("layers", [])
	var gd: Dictionary = tile.get("ground", {})
	var kij := key.split("_")
	if layers.size() <= TileBuilder.L_MAJOR or kij.size() != 2 or not kij[0].is_valid_int() or not kij[1].is_valid_int():
		return
	var t0 := Time.get_ticks_usec()
	_ti = int(kij[0])
	_tj = int(kij[1])
	var f := PackedVector3Array()
	for li in [TileBuilder.L_PAVE, TileBuilder.L_FOOT, TileBuilder.L_MINOR, TileBuilder.L_MAJOR]:
		f.append_array(layers[li][0])
	if tile.has("earth"):
		f.append_array(tile["earth"][0])
	var near: Array = gd.get("near", [PackedVector3Array(), null, null, PackedInt32Array()])
	var v: PackedVector3Array = near[0]
	var idx: PackedInt32Array = near[3]
	var n := Terrain.n
	_gv = v              # (empty past the edge of the survey: only the roads' own surfaces and banks there)
	_open = true
	# after the grid's own triangles and its skirts (Terrain.mesh_from) come the strips along the roads
	var o := f.size()
	var from := (n - 1) * (n - 1) * 6 + (n * 4 - 1) * 6
	if idx.size() > from:
		f.resize(o + idx.size() - from)
		for k in range(from, idx.size()):
			f[o] = v[idx[k]]
			o += 1
	if not f.is_empty():
		_sm = TriangleMesh.new()
		if not _sm.create_from_faces(f):
			_sm = null
	_mask = gd.get("asphalt")
	_n = n
	_res = Terrain.res
	_mstep = 0
	if _mask != null and _mask.get_format() in [Image.FORMAT_LA8, Image.FORMAT_L8, Image.FORMAT_R8]:
		_mstep = 2 if _mask.get_format() == Image.FORMAT_LA8 else 1
		_mw = _mask.get_width()
		_mbytes = _mask.get_data()
	floor_ms = (Time.get_ticks_usec() - t0) / 1000.0


## Height of the topmost drawn surface at q no higher than `top`; -INF where there is none.
func _floor(x: float, z: float, top: float) -> float:
	var y := -INF
	if _sm != null:
		var hit := _sm.intersect_ray(Vector3(x, top, z), Vector3.DOWN)
		if not hit.is_empty():
			y = (hit["position"] as Vector3).y
	var gx := x - _ti * Terrain.TILE
	var gz := z - _tj * Terrain.TILE
	if gx < 0.0 or gz < 0.0 or gx >= Terrain.TILE or gz >= Terrain.TILE:
		# past the tile's edge: the neighbour draws the ground there
		if y == -INF:
			y = Terrain.height(x, z)
		return y
	if y > -INF and _mask != null:
		if _mstep > 0:
			var o := (int(gz * 2.0) * _mw + int(gx * 2.0)) * _mstep
			if _mbytes[o] > 127 and (_mstep == 1 or _mbytes[o + 1] > 127):
				return y      # the ground is not drawn here
		else:
			var c := _mask.get_pixel(int(gx * 2.0), int(gz * 2.0))
			if c.r > 0.5 and c.a > 0.5:
				return y
	if _gv.is_empty():
		return y
	# the ground's 5 m grid, split as Terrain.mesh_height() has it
	var n := _n
	gx /= _res
	gz /= _res
	var a := mini(int(gx), n - 2)
	var b := mini(int(gz), n - 2)
	var k := b * n + a
	gx -= a
	gz -= b
	var h10 := _gv[k + 1].y
	var h01 := _gv[k + n].y
	var g := 0.0
	if gx + gz <= 1.0:
		var h00 := _gv[k].y
		g = h00 + gx * (h10 - h00) + gz * (h01 - h00)
	else:
		var h11 := _gv[k + n + 1].y
		g = h11 + (1.0 - gx) * (h01 - h11) + (1.0 - gz) * (h10 - h11)
	return maxf(y, g) if g <= top else y


## The surface at a node: the topmost, unless that is only a patch lying over the one its links run on.
func _node_floor(i: int) -> float:
	var p := pos[i]
	var hi := _floor(p.x, p.z, p.y + UP)
	if hi <= p.y + 0.25:
		return hi
	var lo := _floor(p.x, p.z, hi - 0.02)
	if lo < p.y - UP or hi - lo < 0.2:
		return hi
	var votes := 0
	for j: int in _nb[i]:
		var d := Vector2(pos[j].x - p.x, pos[j].z - p.z)
		var l := d.length()
		if l < 0.1:
			continue
		for m: float in [2.0, 4.0]:
			var q := d * (minf(m, l) / l)
			var y := _floor(p.x + q.x, p.z + q.y, hi + STEP_UP)
			votes += 1 if absf(y - hi) < absf(y - lo) else -1
	_alt[i] = lo if votes >= 0 else hi
	return hi if votes >= 0 else lo


## Stand every node on the surface. One with none, and a pavement line that runs in the air beside its road (over
## the wall or the slope of an embankment), is left out with its links.
func _floor_nodes() -> void:
	if not _open:
		return
	var t0 := Time.get_ticks_usec()
	_bad.resize(pos.size())
	_bad.fill(0)
	for i in pos.size():
		var p := pos[i]
		var y := _node_floor(i)
		if y == -INF or (kind[i] != K_FOOT and y < p.y - OFF_PAVE):
			_bad[i] = 1
			weight[i] = 0.0
			no_floor += 1
			for j in _nb[i]:
				(_nb[j] as Array).erase(i)
				_lf.erase((mini(i, j) << 20) | maxi(i, j))
			_nb[i] = []
			continue
		p.y = y
		pos[i] = p
	floor_ms += (Time.get_ticks_usec() - t0) / 1000.0


## The surface's height along every link, kept where the link is not a straight slope. A link with a sudden drop or
## rise in it (a retaining wall, a cutting's edge) is taken out.
func _floor_links() -> void:
	if not _open:
		return
	var t0 := Time.get_ticks_usec()
	var got := {}                      # link key -> its heights, both ends included ([]: not walkable)
	var again := {}
	for lk: int in _lf:
		var hs := _trace(lk)
		got[lk] = hs
		if hs.is_empty():
			for i: int in [lk >> 20, lk & 0xFFFFF]:
				if _alt.has(i):
					again[i] = true
	# a node with two surfaces, and a link that does not reach it on the one chosen: try the other
	for i: int in again:
		var lost := 0
		for j: int in _nb[i]:
			lost += 1 if (got[(mini(i, j) << 20) | maxi(i, j)] as PackedFloat32Array).is_empty() else 0
		if lost == 0:
			continue
		var p := pos[i]
		pos[i] = Vector3(p.x, _alt[i], p.z)
		var now := {}
		for j: int in _nb[i]:
			var lk := (mini(i, j) << 20) | maxi(i, j)
			now[lk] = _trace(lk)
			lost -= 1 if (now[lk] as PackedFloat32Array).is_empty() else 0
		if lost > 0:
			got.merge(now, true)
		else:
			pos[i] = p
	for lk: int in got:
		var hs: PackedFloat32Array = got[lk]
		var a := lk >> 20
		var b := lk & 0xFFFFF
		if hs.is_empty():
			(_nb[a] as Array).erase(b)
			(_nb[b] as Array).erase(a)
			_lf.erase(lk)
			no_floor += 1
			continue
		var n := hs.size() - 1
		for s in range(1, n):
			if absf(hs[s] - lerpf(hs[0], hs[n], float(s) / n)) > FLAT:
				_lp[lk] = [prof.size(), n]
				prof.append_array(hs)
				break
		var pa := pos[a]
		var pb := pos[b]
		if kind[a] == K_PAVE and kind[b] == K_PAVE and n > 2 and not _crosses_road(Vector2(pa.x, pa.z), Vector2(pb.x, pb.z)):
			_lf[lk] = int(_lf[lk]) | _sides(pa, pb, hs, n)
	floor_ms += (Time.get_ticks_usec() - t0) / 1000.0


## Heights of the surface along a link, from its first node to its second; empty when it cannot be walked.
func _trace(lk: int) -> PackedFloat32Array:
	var pa := pos[lk >> 20]
	var pb := pos[lk & 0xFFFFF]
	var hs := _follow(pa, pb)
	if hs.is_empty():
		# where two surfaces part, the way back can find the one that leads through
		hs = _follow(pb, pa)
		hs.reverse()
	return hs


func _follow(pa: Vector3, pb: Vector3) -> PackedFloat32Array:
	var n := maxi(1, ceili(Vector2(pb.x - pa.x, pb.z - pa.z).length() / PSTEP))
	var hs := PackedFloat32Array()
	hs.resize(n + 1)
	hs[0] = pa.y
	hs[n] = pb.y
	var last := pa.y
	for s in range(1, n + 1):
		var y := pb.y
		if s < n:
			var p := pa.lerp(pb, float(s) / n)
			# from just over the last height or the straight line, whichever is higher
			y = _floor(p.x, p.z, maxf(p.y, last) + UP)
			while y > last + STEP_UP:
				# another surface hangs over this one (a bank's foot, a path beside): stay below it if that is nearer
				var y2 := _floor(p.x, p.z, y - 0.02)
				if y2 == -INF or absf(y2 - last) >= y - last:
					break
				y = y2
			hs[s] = y
		if absf(y - last) > MAX_STEP:      # (or no surface: -INF)
			return PackedFloat32Array()
		last = y
	return hs

## Which side of a pavement link walkers must keep off, because another surface lies over it or it drops away there.
func _sides(pa: Vector3, pb: Vector3, hs: PackedFloat32Array, n: int) -> int:
	var d := Vector2(pb.x - pa.x, pb.z - pa.z).normalized()
	var out := 0
	for q in 3:
		var s := clampi(roundi(n * (0.2 + 0.3 * q)), 1, n - 1)
		var p := pa.lerp(pb, float(s) / n)
		for side in 2:
			var bit := F_OFF_POS if side == 1 else F_OFF_NEG
			if out & bit:
				continue
			var l := LAT if side == 1 else -LAT
			if absf(_floor(p.x - d.y * l, p.z + d.x * l, hs[s] + UP) - hs[s]) > LAT_OFF:
				out |= bit
	return out


func _finish() -> void:
	var n := pos.size()
	adj_start.resize(n + 1)
	var total := 0
	for i in n:
		adj_start[i] = total
		total += (_nb[i] as Array).size()
	adj_start[n] = total
	adj.resize(total)
	adj_flag.resize(total)
	adj_prof.resize(total)
	adj_pn.resize(total)
	# link flags: crossing a car road?
	for lk in _lf:
		var a: int = lk >> 20
		var b: int = lk & 0xFFFFF
		var f: int = _lf[lk]
		if _crosses_road(Vector2(pos[a].x, pos[a].z), Vector2(pos[b].x, pos[b].z)):
			f |= F_ROAD
			crossing_mid.append((pos[a] + pos[b]) * 0.5)
			crossing_marked.append(1 if f & F_MARKED else 0)
		else:
			f &= ~F_MARKED
		_lf[lk] = f
	for i in n:
		var nb: Array = _nb[i]
		var o := adj_start[i]
		for k in nb.size():
			var j: int = nb[k]
			adj[o + k] = j
			var lk := (mini(i, j) << 20) | maxi(i, j)
			var fl := int(_lf[lk])
			if i > j and (fl & 12) in [4, 8]:
				fl ^= 12     # the other way along, the sides change places
			adj_flag[o + k] = fl
			var lp = _lp.get(lk)
			adj_prof[o + k] = -1 if lp == null else int(lp[0])
			adj_pn[o + k] = 0 if lp == null else (int(lp[1]) if i < j else -int(lp[1]))
	# small islands are never spawned on (walkers there would only pace up and down)
	var comps := _components()
	var counts := {}
	for c in comps:
		counts[c] = int(counts.get(c, 0)) + 1
	for i in n:
		if int(counts[comps[i]]) < 4:
			weight[i] = 0.0
	for i in n:
		var c := Vector2i(floori(pos[i].x / CELL), floori(pos[i].z / CELL))
		if not grid.has(c):
			grid[c] = PackedInt32Array()
		grid[c].append(i)
	_nb = []
	_lf = {}
	_lp = {}
	_alt = {}
	_bad = PackedByteArray()


func _components() -> PackedInt32Array:
	var n := pos.size()
	var comp := PackedInt32Array()
	comp.resize(n)
	comp.fill(-1)
	var stack := PackedInt32Array()
	var cid := 0
	for s in n:
		if comp[s] >= 0:
			continue
		stack.append(s)
		comp[s] = cid
		while not stack.is_empty():
			var i := stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			var lo: int
			var hi: int
			if adj_start.size() == n + 1:
				lo = adj_start[i]
				hi = adj_start[i + 1]
				for k in range(lo, hi):
					var j := adj[k]
					if comp[j] < 0:
						comp[j] = cid
						stack.append(j)
			else:
				for j in _nb[i]:
					if comp[j] < 0:
						comp[j] = cid
						stack.append(j)
		cid += 1
	return comp
