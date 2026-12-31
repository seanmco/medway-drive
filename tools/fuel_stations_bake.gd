extends SceneTree
## Lays out every fuel station of tools/fuel_sites.json on the game's own ground and writes data/fuel_stations.json, which
## scripts/fuel_stations.gd only has to put up: where each part of the kit stands, the forecourt as a mesh with heights,
## the outline that is cut out of the paving and the service roads, and the line a car takes past a pump (for the test).
## Run it again after the ground, the roads or a building near a station have changed:
##   godot --headless --path . --script res://tools/fuel_stations_bake.gd [-- --only=id,id] [--plan=C:/folder/plan.json]
## Local frame of a site: x along the road, z towards it (rotation_y = yaw), origin on the middle of the canopy.

const OUT := "res://data/fuel_stations.json"
const BRAND := "Fuel's Gold"
const STEP := 2.0             # metres between the corners of the forecourt's mesh
const CELL := 4.0             # one bay of concrete or tarmac in the texture sheet
const LIFT := 0.03            # the forecourt lies this far over what is under it
const REACH := 95.0           # half the square round a site that is looked at
const CLEAR := 4.8            # soffit of the kit's canopy
const NO_CAR := ["pedestrian", "track", "busway", "footway", "path", "cycleway", "bridleway", "steps", "corridor"]
const SHEET := 2048.0
const WalkGraph = preload("res://scripts/walk_graph.gd")

## What the map does not say or says as one block. canopy / shop: middle x, z, size x, z in the site's frame (shop: which way
## it looks); no_shop: the building there is something else and stays; keep: roles whose outline stays; arms: a mapped block
## that is only partly ours keeps this outline. apron: a corner of the forecourt in the world, right up to the public road;
## off: x, z, radius kept clear of lamps and the like.
const BY_HAND := {
	"rochester_south": {"canopy": [0.0, 3.0, 27.1, 11.6], "rows": 2, "per": 4, "shop": [0.0, -6.1, 18.0, 5.6, "z"]},
	"lordswood": {"canopy": [0.0, 3.2, 13.6, 13.6], "rows": 2, "per": 2, "shop": [0.0, -7.2, 13.4, 6.0, "z"]},
	"wigmore_maidstone_road": {"canopy": [0.0, 3.0, 10.0, 15.4], "rows": 1, "per": 2, "lanes": "z", "shop": [0.0, -8.0, 10.0, 6.0, "z"], "pads": [[0.0, 14.0, 22.0, 14.0]]},
	"sittingbourne_london_road": {"canopy": [0.0, 1.9, 31.9, 8.7], "rows": 1, "per": 5, "shop": [-2.0, -7.0, 18.0, 6.4, "z"]},
	"sittingbourne_store_south": {"canopy": [0.0, 3.4, 21.0, 14.2], "rows": 2, "per": 3, "shop": [0.0, -7.6, 18.0, 6.0, "z"]},
	"dock_road": {"rows": 1, "per": 3, "lanes": "x", "span": [0.0, 16.0]},
	"bobbing": {"span": [-1.0, 16.2], "pads": [[14.0, 0.0, 14.0, 20.0]]},
	"chatham_south_b": {"rows": 1, "per": 2, "lanes": "x", "span": [1.6, 9.4], "off": [-47.1, 2480.6, 4.5], "pads": [[0.0, 7.0, 24.0, 14.0]]},
	"burham_village": {"lanes": "z", "pads": [[0.0, 4.0, 24.0, 13.0]]},
	"bluebell_slip": {"avoid": [-1259.2, 8368.4, 8.0], "less": [4.0, -20.0, 24.0, -20.0, 24.0, -7.4, 13.0, -9.4, 9.0, -12.6]},      # a raised footpath runs across that corner
	"anthonys_way": {"sign_inside": true, "pads": [[0.0, 0.0, 17.0, 62.0]]},
	"strood_high_street": {"span": [-4.4, 16.6]},
	"rainham_high_street": {"per": 2, "span": [-4.2, 13.0]},
	"sharnal_street": {"no_shop": true},
	"bluebell_west": {"apron": [-1663.6, 7776.4, -1660.4, 7785.4, -1672.4, 7783.4, -1675.6, 7774.8]},      # a raised footway lay across the way in
}

## Short ways whose place an apron takes: not drawn at all (their first points, in the world).
const WAYS_OUT := {"-2_7": [[-1674.7, 7777.3]]}

var tiles := {}               # key -> {"feats", "res"}
var plan := {}
var names: Array = []         # data/places.json
var needs := {}               # shop meshes asked for: "bays_depth" -> true
var only := PackedStringArray()

# the site being laid out
var s := {}
var ax := Vector2.RIGHT       # the site's x and z in the world
var az := Vector2.DOWN
var mid := Vector2.ZERO
var tg: TriangleMesh          # the ground
var tr: TriangleMesh          # the roads' surfaces
var roads: Array = []         # {"p": points, "w": width, "hw": kind, "nm": name}
var blocks: Array = []        # outlines of the buildings that stay
var rings: Array = []         # the forecourt: outlines, then holes
var holes: Array = []
var less: Array = []          # cut out of the forecourt by hand
var solids: Array = []        # [outline, how far a car's middle keeps from it]
var parts: Array = []
var heads: Array = []
var boxes: Array = []
var top: TriangleMesh         # the finished forecourt
var walls: Array = []         # outlines of the walls at its edges
var _seen_y := {}
var paths: Array = []         # the walkers' lines round here: [a, b, tile, node a, node b]
var log_line := ""


func _initialize() -> void:
	var plan_to := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.substr(7).split(",", false)
		if a.begins_with("--plan="): plan_to = a.substr(7)
	Terrain.setup()
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tools/fuel_sites.json"))
	names = JSON.parse_string(FileAccess.get_file_as_string("res://data/places.json"))
	var old := {}
	if not only.is_empty() and FileAccess.file_exists(OUT):
		for o: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(OUT)).sites:
			old[o.id] = o
	var twice := {}
	for e: Dictionary in list:
		twice[e.road] = int(twice.get(e.road, 0)) + 1
	var done := {}
	var order := list.duplicate()
	order.sort_custom(func(a, b): return [floori(a.x / 1000.0), floori(a.z / 1000.0)] < [floori(b.x / 1000.0), floori(b.z / 1000.0)])
	for e: Dictionary in order:
		if not only.is_empty() and not e.id in only:
			if old.has(e.id): done[e.id] = old[e.id]
			continue
		var t0 := Time.get_ticks_msec()
		done[e.id] = _site(e, twice)
		print("%s  %s  %d ms" % [e.id, log_line, Time.get_ticks_msec() - t0])
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string("{\"about\": \"Fuel stations: made by tools/fuel_stations_bake.gd, do not edit by hand. Places (c) OpenStreetMap contributors, ODbL.\",\n\"sites\": [\n")
	var rows := PackedStringArray()
	for e: Dictionary in list:
		if done.has(e.id): rows.append(JSON.stringify(done[e.id], "", false))
	f.store_string(",\n".join(rows) + "\n]}\n")
	f.close()
	if plan_to != "":
		f = FileAccess.open(plan_to, FileAccess.WRITE)
		f.store_string(JSON.stringify(plan))
		f.close()
	for o: Dictionary in done.values():
		for p: Array in o.parts:
			if String(p[0]).begins_with("shop_"): needs[p[0]] = true
	print("SHOPS ", " ".join(needs.keys()))
	print("DONE %d sites" % done.size())
	quit()


# ------------------------------------------------------------------------------------------------ the frame

func w(x: float, z: float) -> Vector2:
	return mid + ax * x + az * z


func l(q: Vector2) -> Vector2:
	return Vector2((q - mid).dot(ax), (q - mid).dot(az))


func rect(x: float, z: float, sx: float, sz: float) -> PackedVector2Array:
	return PackedVector2Array([w(x - sx * 0.5, z - sz * 0.5), w(x + sx * 0.5, z - sz * 0.5), w(x + sx * 0.5, z + sz * 0.5), w(x - sx * 0.5, z + sz * 0.5)])


static func box_at(c: Vector2, x: Vector2, sx: float, sz: float) -> PackedVector2Array:
	var y := Vector2(-x.y, x.x)
	return PackedVector2Array([c - x * sx * 0.5 - y * sz * 0.5, c + x * sx * 0.5 - y * sz * 0.5, c + x * sx * 0.5 + y * sz * 0.5, c - x * sx * 0.5 + y * sz * 0.5])


static func grown(r: PackedVector2Array, by: float) -> PackedVector2Array:
	var o := Geometry2D.offset_polygon(r, by, Geometry2D.JOIN_MITER)
	return o[0] if not o.is_empty() else r


static func inside(q: Vector2, list: Array) -> bool:
	for r: PackedVector2Array in list:
		if Geometry2D.is_point_in_polygon(q, r): return true
	return false


static func edge_dist(q: Vector2, r: PackedVector2Array) -> float:
	var d := INF
	for i in r.size():
		d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, r[i], r[(i + 1) % r.size()])))
	return d


static func dist(q: Vector2, r: PackedVector2Array) -> float:
	return 0.0 if Geometry2D.is_point_in_polygon(q, r) else edge_dist(q, r)


func on_site(q: Vector2) -> bool:
	return inside(q, rings) and not inside(q, holes)


# ------------------------------------------------------------------------------------------------ what is there

func _tile(key: String) -> Dictionary:
	if not tiles.has(key):
		if tiles.size() > 5: tiles.erase(tiles.keys()[0])
		var path := "res://data/tiles/t_%s.json" % key
		var feats = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else []
		if not feats is Array: feats = []
		FuelStations.ways_out(feats, WAYS_OUT.get(key, []))
		var ij := key.split("_")
		tiles[key] = {"feats": feats, "res": TileBuilder.build(feats, key) if not feats.is_empty() else {}, "walk": null}
		if not feats.is_empty():      # the walkers' lines, as main.gd _job() makes them
			var more: Array = feats.duplicate()
			LmSvBanks.walk_feats(key, more)
			var wg: Object = WalkGraph.new().build(tiles[key].res, LmRochA.walk_feats(more, key), key)
			LmSvBanks.unlink(wg, key)
			GfcShop.walkers(key, wg)
			CanterburyWalkers.apply(key, wg)
			tiles[key].walk = wg
		Terrain.forget(int(ij[0]), int(ij[1]))
	return tiles[key]


func _look(e: Dictionary) -> void:
	roads = []
	blocks = []
	paths = []
	var box := Rect2(mid - Vector2(REACH, REACH), Vector2(REACH, REACH) * 2.0)
	var g := PackedVector3Array()
	var r := PackedVector3Array()
	for i in range(floori(box.position.x / 1000.0), floori(box.end.x / 1000.0) + 1):
		for j in range(floori(box.position.y / 1000.0), floori(box.end.y / 1000.0) + 1):
			var t := _tile("%d_%d" % [i, j])
			if t.res.is_empty(): continue
			for f: Dictionary in t.feats:
				var tag: Dictionary = f["t"]
				if not tag.has("building") or tag.has("highway"): continue
				var ring := TileBuilder._pts(f["p"])
				if ring.size() > 3 and ring[0].distance_to(ring[-1]) < 0.05: ring.remove_at(ring.size() - 1)
				if ring.size() < 3: continue
				var near := false
				for q in ring: near = near or box.has_point(q)
				if near: blocks.append(ring)
			var wg: Object = t.walk
			for a in wg.pos.size():
				var qa := Vector2(wg.pos[a].x, wg.pos[a].z)
				for k in range(wg.adj_start[a], wg.adj_start[a + 1]):
					var b: int = wg.adj[k]
					var qb := Vector2(wg.pos[b].x, wg.pos[b].z)
					if a < b and box.intersects(Rect2(qa, Vector2.ZERO).expand(qb)): paths.append([qa, qb, "%d_%d" % [i, j], a, b])
			var gd: Dictionary = t.res.ground
			for li: PackedVector3Array in [gd.get("faces", PackedVector3Array())]:
				_near_tris(li, box, g)
			var n: Array = gd.get("near", [])
			if n.size() > 3:
				var v: PackedVector3Array = n[0]
				var idx: PackedInt32Array = n[3]
				for k in range(0, idx.size() - 2, 3):
					if box.has_point(Vector2(v[idx[k]].x, v[idx[k]].z)):
						g.append(v[idx[k]]); g.append(v[idx[k + 1]]); g.append(v[idx[k + 2]])
			for li in [TileBuilder.L_MINOR, TileBuilder.L_MAJOR]:
				_near_tris(t.res.layers[li][0], box, r)
			var segs: PackedFloat32Array = t.res.segs
			var last := -1
			for o in range(0, segs.size() - 6, TileBuilder.SEG):
				var a := Vector2(segs[o], segs[o + 1])
				var b := Vector2(segs[o + 2], segs[o + 3])
				var ri := int(segs[o + 4])
				if not box.intersects(Rect2(a, Vector2.ZERO).expand(b)):
					last = -1
					continue
				var rd: Array = t.res.roads[ri]
				if ri == last and (roads[-1].p as PackedVector2Array)[-1].distance_to(a) < 0.05:
					var p: PackedVector2Array = roads[-1].p
					p.append(b)
					roads[-1].p = p
				else:
					roads.append({"p": PackedVector2Array([a, b]), "w": float(rd[3]), "hw": String(rd[2]), "nm": String(rd[0])})
				last = ri
	tg = TriangleMesh.new()
	tg.create_from_faces(g)
	tr = null
	if not r.is_empty():
		tr = TriangleMesh.new()
		tr.create_from_faces(r)


static func _near_tris(v: PackedVector3Array, box: Rect2, out: PackedVector3Array) -> void:
	for k in range(0, v.size() - 2, 3):
		if box.has_point(Vector2(v[k].x, v[k].z)):
			out.append(v[k]); out.append(v[k + 1]); out.append(v[k + 2])


func _hit(m: TriangleMesh, q: Vector2) -> float:
	if m == null: return NAN
	var y := Terrain.height(q.x, q.y)
	var h := m.intersect_segment(Vector3(q.x, y + 6.0, q.y), Vector3(q.x, y - 9.0, q.y))
	return NAN if h.is_empty() else (h.position as Vector3).y


func ground(q: Vector2) -> float:
	var y := _hit(tg, q)
	return Terrain.height(q.x, q.y) if is_nan(y) else y


## What lies there now, a road's surface before the ground.
func laid(q: Vector2) -> float:
	var y := _hit(tr, q)
	return ground(q) if is_nan(y) else y


func _public(r: Dictionary) -> bool:
	return not r.hw in NO_CAR and r.hw != "service"


# ------------------------------------------------------------------------------------------------ one site

func _find(first, by: Vector2, not_these: Array) -> int:
	var best := -1
	if first == null: return best
	for i in blocks.size():
		if i in not_these or (blocks[i][0] as Vector2).distance_to(Vector2(first[0], first[1])) > 0.6: continue
		if best < 0 or _mid(blocks[i]).distance_to(by) < _mid(blocks[best]).distance_to(by): best = i
	return best

func _site(e: Dictionary, twice: Dictionary) -> Dictionary:
	s = e
	log_line = ""
	parts = []; heads = []; boxes = []; solids = []; rings = []; holes = []; walls = []; top = null
	mid = Vector2(e.x, e.z)
	var yaw := deg_to_rad(float(e.yaw))
	ax = Vector2(cos(yaw), -sin(yaw))
	az = Vector2(sin(yaw), cos(yaw))
	var hand: Dictionary = BY_HAND.get(e.id, {})
	_look(e)
	var first: Dictionary = e.first
	var skip := []
	var shop_ring := PackedVector2Array()
	var wash_ring := PackedVector2Array()
	var gone := []
	var order := first.keys()
	order.sort_custom(func(a, b): return ["canopy", "car wash", "shop"].find(a) < ["canopy", "car wash", "shop"].find(b))
	for role: String in order:
		if role == "shop" and hand.has("no_shop"): continue
		var i := _find(first[role], Vector2(e.wash[0], e.wash[1]) if role == "car wash" else mid, gone)
		if i < 0:
			log_line += " NOT FOUND %s" % role
			continue
		if role == "shop": shop_ring = blocks[i]
		elif role == "car wash": wash_ring = blocks[i]
		if not i in gone:
			gone.append(i)
			skip.append([snappedf(first[role][0], 0.1), snappedf(first[role][1], 0.1)])
	if e.second_first != null:
		var i := _find(e.second_first, mid, gone)
		if i >= 0 and not i in gone:
			gone.append(i)
			skip.append(e.second_first)
	var out := {}
	# the block that is ours only in part keeps its other arm
	if e.id == "wigmore_maidstone_road":
		var arm := _arm(blocks[_find(first["canopy and shop as one block"], mid, [])], rect(0.0, 0.0, 11.4, 23.4))
		if arm.size() > 2:
			out["arm"] = {"first": skip[0], "ring": _flat2(arm)}
			skip = []
			blocks.append(arm)
	gone.sort()
	gone.reverse()
	var was := []
	for i: int in gone: was.append(blocks[i])
	for i: int in gone: blocks.remove_at(i)

	# canopies: middle x, z, size x, z, rows, pumps a row, lanes along x
	var c: Array = hand.get("canopy", [0.0, 0.0, float(e.w), float(e.d)])
	var along: bool = hand.get("lanes", e.lanes) == "x"
	var cans := [{"x": c[0], "z": c[1], "w": c[2], "d": c[3], "rows": int(hand.get("rows", e.rows)), "per": int(hand.get("per", e.per)), "along": along, "ax": ax, "o": w(c[0], c[1])}]
	if hand.has("span"): cans[0]["span"] = hand.span
	if e.second != null:
		var d2 := Vector2(e.second[4], e.second[5]).normalized()
		cans.append({"w": float(e.second[2]), "d": float(e.second[3]), "rows": maxi(1, roundi(float(e.second[2]) / 8.0)), "per": 1, "along": false, "ax": d2, "o": Vector2(e.second[0], e.second[1])})
	for k: Dictionary in cans:
		k["ring"] = box_at(k.o, k.ax, k.w, k.d)

	# the shop: the largest rectangle inside the mapped outline that keeps off the canopy
	var shop := {}
	if hand.has("shop"):
		var h: Array = hand.shop
		shop = {"o": w(h[0], h[1] + float(h[3]) * 0.5), "n": az, "l": float(h[2]), "d": float(h[3])}
	elif shop_ring.size() > 2:
		shop = _fit(shop_ring, cans)
	var wash := {}
	if wash_ring.size() > 2:
		wash = _long_box(wash_ring)
	elif e.wash != null:
		wash = {"o": Vector2(e.wash[0], e.wash[1]), "ax": ax, "w": 5.0, "l": 10.0, "free": true}
	if not wash.is_empty() and wash.has("free") and not _room_for_wash(wash, cans, shop):
		wash = {}
		log_line += " no room for the wash"

	# the forecourt's outline
	var pads: Array = []
	for k: Dictionary in cans:
		var grow_x := 8.6 if k.along else 3.9
		var grow_z := 3.9 if k.along else 8.6
		pads.append(box_at(k.o, k.ax, float(k.w) + grow_x * 2.0, float(k.d) + grow_z * 2.0))
	var shop_box := PackedVector2Array()
	if not shop.is_empty():
		var n: Vector2 = shop.n
		var sx := Vector2(n.y, -n.x)
		shop_box = box_at(shop.o - n * float(shop.d) * 0.5, sx, shop.l, shop.d)
		var around := box_at(shop.o - n * (float(shop.d) * 0.5 - 0.9), sx, float(shop.l) + 1.6, float(shop.d) + 2.4)
		pads.append(around)
		if (shop.o as Vector2).distance_to(cans[0].o) < 32.0:
			var join := PackedVector2Array(cans[0].ring)
			join.append_array([shop.o + sx * float(shop.l) * 0.5, shop.o - sx * float(shop.l) * 0.5, shop.o + sx * float(shop.l) * 0.5 + n * 3.0, shop.o - sx * float(shop.l) * 0.5 + n * 3.0])
			var hull := Geometry2D.convex_hull(join)
			hull.remove_at(hull.size() - 1)
			pads.append(hull)
		solids.append([shop_box, 1.35])
		var bays := clampi(roundi(float(shop.l) / 3.0), 2, 11)
		var door := (1.5 * (2 * _door(bays) + 1 - bays)) * float(shop.l) / (bays * 3.0)
		solids.append([box_at(shop.o + sx * door + n * 1.75, sx, 3.8, 0.2), 1.25])      # the bollards at its door
		if bays > 3: solids.append([box_at(shop.o + sx * (float(shop.l) * 0.5 - 1.75) + n * 0.5, sx, 3.3, 1.0), 1.15])      # what is sold outside
	if not wash.is_empty():
		pads.append(box_at(wash.o, wash.ax, 6.2, float(wash.l) + 7.0))
		var wx: Vector2 = wash.ax
		for sd: float in [-1.0, 1.0]:
			solids.append([box_at(wash.o + wx * 2.4 * sd, wx, 0.4, 10.0), 1.15])
	var strips := []
	if String(e.service) != "yes" and not String(e.service).begins_with("yes,"):
		var reach: float = float(e.w) * 0.5 + 7.0
		for sd: float in [-1.0, 1.0]:
			strips.append(PackedVector2Array([w(sd * (reach - 7.0), 0.0), w(sd * reach, 0.0), w(sd * (reach + 1.0), float(e.rd) + 6.0), w(sd * (reach - 8.0), float(e.rd) + 6.0)]))
	pads.append_array(strips)
	for h: Array in hand.get("pads", []): pads.append(rect(h[0], h[1], h[2], h[3]))
	less = []
	if hand.has("less"):
		var r := PackedVector2Array()
		for i in range(0, hand.less.size(), 2): r.append(w(hand.less[i], hand.less[i + 1]))
		less.append(r)
	_outline(pads, cans, shop_box, wash, 0.0 if not strips.is_empty() else 2.2, ring_of(hand.get("apron", [])))

	# islands, pumps, columns
	var lanes := []
	for k: Dictionary in cans:
		_islands(k, lanes)
	for b: PackedVector2Array in blocks: solids.append([b, 1.4])
	# heights and the mesh
	_floor(cans, shop_box, wash, out)
	var drive := _drive(lanes, float(e.rd))
	if drive.is_empty():
		log_line += " NO WAY THROUGH"
	var y0 := snappedf(_top(mid), 0.01)
	for k: Dictionary in cans: _canopy(k)
	if not shop.is_empty(): _shop(shop)
	if not wash.is_empty(): _wash(wash)
	_furniture(cans, shop, wash, drive, out)
	_marks(cans, lanes, shop, drive, out)
	_lead_round(out)

	var nm: String = e.road if e.road != "" and e.road != "services road" else String(e.area)
	if int(twice.get(e.road, 0)) > 1 and nm != e.area: nm += ", " + String(e.area)
	var ij := Vector2i(floori(mid.x / 1000.0), floori(mid.y / 1000.0))
	var keys := {"%d_%d" % [ij.x, ij.y]: true}
	for r: PackedVector2Array in rings:
		for q in r: keys["%d_%d" % [floori(q.x / 1000.0), floori(q.y / 1000.0)]] = true
	var rel := []
	for p: Array in parts:
		var at: Vector3 = p[1] - Vector3(mid.x, y0, mid.y)
		var row := [p[0], snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001), snappedf(rad_to_deg(p[2]), 0.01), snappedf(p[3].x, 0.001), snappedf(p[3].y, 0.001), snappedf(p[3].z, 0.001)]
		if p.size() > 4 and absf(p[4]) > 0.0005: row.append(snappedf(p[4], 0.0001))
		rel.append(row)
	var bx := []
	for b: Array in boxes:
		var at: Vector3 = b[1] - Vector3(mid.x, y0, mid.y)
		bx.append([b[0], snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01), snappedf(rad_to_deg(b[2]), 0.01), snappedf(b[3].x, 0.01), snappedf(b[3].y, 0.01), snappedf(b[3].z, 0.01)])
	var hd := []
	for h: Array in heads: hd.append([snappedf(h[0].x, 0.01), snappedf(h[0].y, 0.01), snappedf(h[0].z, 0.01), h[1], h[2]])
	var ho := []
	for r in holes: ho.append(_flat2(r))
	var ri := []
	for r in rings: ri.append(_flat2(r))
	var u := 139.9 + float((int(e.no) * 7) % 9)
	var hide := []
	for q: Array in names:
		var at := Vector2(q[2], q[3]) * 0.1
		if at.distance_to(mid) > 70.0: continue
		if on_site(at) or inside(at, was) or (at.distance_to(mid) < 12.0 and e.id != "sharnal_street"): hide.append([q[2], q[3]])
	var d := {"id": e.id, "hide": hide, "name": "%s, %s" % [BRAND, nm], "x": mid.x, "y": y0, "z": mid.y, "yaw": float(e.yaw), "tiles": keys.keys(), "skip": skip, "rings": ri, "holes": ho,
		"price": {"unleaded": u, "diesel": u + 5.0 + float(int(e.no) % 3), "super": u + 12.0, "super_diesel": u + 18.0 + float(int(e.no) % 2)},
		"canopies": cans.map(func(k): return _flat2(k.ring)), "parts": rel, "boxes": bx, "heads": hd, "drive": drive}
	if WAYS_OUT.has(keys.keys()[0]) and e.id == "bluebell_west": d["ways_out"] = WAYS_OUT[keys.keys()[0]]
	d.merge(out)
	plan[e.id] = {"no": e.no, "x": mid.x, "z": mid.y, "rings": ri, "holes": ho, "blocks": blocks.map(func(b): return _flat2(b)), "canopies": d.canopies,
		"roads": roads.map(func(r): return [_flat2(r.p), r.w, r.hw]), "drive": drive, "boxes": boxes.map(func(b): return [b[0], b[1].x, b[1].z, rad_to_deg(b[2]), b[3].x, b[3].z]), "log": log_line,
		"parts": parts.map(func(p): return [p[0], p[1].x, p[1].z]), "paths": paths.map(func(p): return _r2(p[0]) + _r2(p[1])), "walk": out.get("walk", [])}
	return d


static func _flat2(r: PackedVector2Array) -> Array:
	var o := []
	for q in r:
		o.append(snappedf(q.x, 0.01)); o.append(snappedf(q.y, 0.01))
	return o


## The rest of a mapped block once our part is cut off; its first corner is moved along so that no list knows it by it.
func _arm(ring: PackedVector2Array, ours: PackedVector2Array) -> PackedVector2Array:
	var best := PackedVector2Array()
	for p: PackedVector2Array in Geometry2D.clip_polygons(ring, ours):
		if absf(TileBuilder.area(p)) > absf(TileBuilder.area(best)): best = p
	return best


## Largest rectangle inside a mapped outline, by half metres, in the outline's own directions.
func _fit(ring: PackedVector2Array, cans: Array) -> Dictionary:
	var dirs := []
	var sides := []
	for i in ring.size(): sides.append(ring[(i + 1) % ring.size()] - ring[i])
	sides.sort_custom(func(a, b): return a.length_squared() > b.length_squared())
	for v: Vector2 in sides.slice(0, 3): dirs.append(v.normalized())
	dirs.append(ax)
	var best := {"a": 0.0}
	var st := 0.4
	for d: Vector2 in dirs:
		var y := Vector2(-d.y, d.x)
		var lo := Vector2(INF, INF)
		var hi := -lo
		for q in ring:
			var p := Vector2(q.dot(d), q.dot(y))
			lo = lo.min(p); hi = hi.max(p)
		var nx := int((hi.x - lo.x) / st)
		var ny := int((hi.y - lo.y) / st)
		var run := PackedInt32Array()
		run.resize(nx)
		for j in ny:
			for i in nx:
				var q := d * (lo.x + (i + 0.5) * st) + y * (lo.y + (j + 0.5) * st)
				var ok := Geometry2D.is_point_in_polygon(q, ring)
				if ok:
					for k: Dictionary in cans:
						if dist(q, k.ring) < 1.0: ok = false
				run[i] = run[i] + 1 if ok else 0
			for i in nx:
				var h := 1 << 20
				for m in range(i, nx):
					h = mini(h, run[m])
					if h == 0: break
					var a := (m - i + 1) * h * st * st
					if a > best.a + 0.5 and h * st > 2.8 and (m - i + 1) * st > 2.8:
						best = {"a": a, "c": d * (lo.x + (i + m + 1) * 0.5 * st) + y * (lo.y + (j + 1 - h * 0.5) * st), "d": d, "w": (m - i + 1) * st, "h": h * st}
	if best.a < 8.0: return {}
	# it looks at the pumps, with its long side if it can
	var to: Vector2 = ((cans[0].o as Vector2) - best.c).normalized()
	var got := {}
	var most := -INF
	for k: Array in [[Vector2(-best.d.y, best.d.x), best.w, best.h], [Vector2(best.d.y, -best.d.x), best.w, best.h], [best.d, best.h, best.w], [-best.d, best.h, best.w]]:
		var v: float = (k[0] as Vector2).dot(to) + (0.35 if k[1] >= k[2] else 0.0)
		if v > most:
			most = v
			got = {"o": best.c + k[0] * float(k[2]) * 0.5, "n": k[0], "l": k[1], "d": k[2]}
	return got


static func _long_box(ring: PackedVector2Array) -> Dictionary:
	var best := {"a": INF}
	for i in ring.size():
		var d := (ring[(i + 1) % ring.size()] - ring[i]).normalized()
		if d == Vector2.ZERO: continue
		var y := Vector2(-d.y, d.x)
		var lo := Vector2(INF, INF)
		var hi := -lo
		for q in ring:
			var p := Vector2(q.dot(d), q.dot(y))
			lo = lo.min(p); hi = hi.max(p)
		var a := (hi.x - lo.x) * (hi.y - lo.y)
		if a < best.a:
			var c := (lo + hi) * 0.5
			var wide := hi.x - lo.x > hi.y - lo.y
			best = {"a": a, "o": d * c.x + y * c.y, "ax": y if wide else d, "w": minf(hi.x - lo.x, hi.y - lo.y), "l": maxf(hi.x - lo.x, hi.y - lo.y)}
	return best


func _room_for_wash(wash: Dictionary, cans: Array, shop: Dictionary) -> bool:
	for turn in 8:
		for off: Vector2 in [Vector2.ZERO, Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2), Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]:
			var d := ax.rotated(turn * PI / 8.0)
			var o: Vector2 = Vector2(s.wash[0], s.wash[1]) + off
			var b := box_at(o, d, 6.0, 15.0)
			var ok := true
			for k: Dictionary in cans: ok = ok and Geometry2D.intersect_polygons(b, grown(k.ring, 3.2)).is_empty()
			for q: PackedVector2Array in blocks: ok = ok and Geometry2D.intersect_polygons(b, q).is_empty()
			for r: Dictionary in roads:
				if _public(r):
					for q in Geometry2D.offset_polyline(r.p, float(r.w) * 0.5 + 1.0): ok = ok and Geometry2D.intersect_polygons(b, q).is_empty()
			if ok and not shop.is_empty():
				var n: Vector2 = shop.n
				ok = Geometry2D.intersect_polygons(b, box_at(shop.o - n * (float(shop.d) * 0.5 - 1.0), Vector2(n.y, -n.x), float(shop.l) + 1.0, float(shop.d) + 3.0)).is_empty()
			if ok:
				wash.o = o
				wash.ax = d
				return true
	return false


# ------------------------------------------------------------------------------------------------ the outline

static func ring_of(a: Array) -> PackedVector2Array:
	return FuelStations.ring(a)


func _outline(pads: Array, cans: Array, shop_box: PackedVector2Array, wash: Dictionary, verge: float, apron: PackedVector2Array) -> void:
	var got: Array = []
	for p: PackedVector2Array in pads:
		if TileBuilder.area(p) < 0.0:
			p = p.duplicate()
			p.reverse()
		got.append(p)
	var cut := less.duplicate()
	for b: PackedVector2Array in blocks: cut.append(grown(b, 0.3 if TileBuilder.area(b) > 0.0 else 0.3))
	for r: Dictionary in roads:
		if _public(r):
			for q in Geometry2D.offset_polyline(r.p, float(r.w) * 0.5 + verge, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT): cut.append(q)
	var to_road := cut.slice(0, less.size() + blocks.size())      # the apron reaches the road itself
	for r: Dictionary in roads:
		if _public(r):
			for q in Geometry2D.offset_polyline(r.p, float(r.w) * 0.5, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT): to_road.append(q)
	if apron.size() > 2:
		if TileBuilder.area(apron) < 0.0: apron.reverse()
		got.append(apron)
	var pieces: Array = []
	var in_block := []          # a building that stays stands wholly inside
	for p: PackedVector2Array in got:
		var left: Array = [p]
		for c: PackedVector2Array in (to_road if p == apron else cut):
			var next := []
			for q: PackedVector2Array in left:
				for z: PackedVector2Array in Geometry2D.clip_polygons(q, c):
					if Geometry2D.is_polygon_clockwise(z): in_block.append(z)
					elif absf(TileBuilder.area(z)) > 0.5: next.append(z)
			left = next
		pieces.append_array(left)
	# all in one, holes apart
	var all: Array = []
	holes = []
	for p: PackedVector2Array in pieces:
		var one := p
		var rest := []
		for q: PackedVector2Array in all:
			var m := Geometry2D.merge_polygons(one, q)
			var outer := []
			for z: PackedVector2Array in m:
				if Geometry2D.is_polygon_clockwise(z): holes.append(z)
				else: outer.append(z)
			if outer.size() == 1: one = outer[0]
			else: rest.append(q)
		rest.append(one)
		all = rest
	var keep := []
	for r: PackedVector2Array in all:
		var mine := false
		for k: Dictionary in cans: mine = mine or not Geometry2D.intersect_polygons(r, k.ring).is_empty()
		if not shop_box.is_empty(): mine = mine or not Geometry2D.intersect_polygons(r, shop_box).is_empty()
		if not wash.is_empty(): mine = mine or Geometry2D.is_point_in_polygon(wash.o, r)
		if mine and absf(TileBuilder.area(r)) > 12.0: keep.append(_tidy(r))
	rings = keep
	var hs := []
	for h: PackedVector2Array in holes:
		if absf(TileBuilder.area(h)) < 6.0: continue
		var used := false
		for p: PackedVector2Array in pieces: used = used or Geometry2D.is_point_in_polygon(_mid(h), p)
		if not used: hs.append(h)
	holes = hs + in_block


static func _mid(r: PackedVector2Array) -> Vector2:
	var o := Vector2.ZERO
	for q in r: o += q
	return o / r.size()


## Without corners closer than 12 cm.
static func _tidy(r: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for q in r:
		if o.is_empty() or o[-1].distance_to(q) > 0.12: o.append(q)
	while o.size() > 3 and o[0].distance_to(o[-1]) <= 0.12: o.remove_at(o.size() - 1)
	return o


# ------------------------------------------------------------------------------------------------ islands and lanes

func _islands(k: Dictionary, lanes: Array) -> void:
	var u: Vector2 = k.ax if k.along else Vector2(-k.ax.y, k.ax.x)       # along the lanes
	var v := Vector2(-u.y, u.x)
	var len: float = (k.w if k.along else k.d) - 0.8
	var mv := 0.0
	if k.has("span"):           # the islands take only part of the roof's length
		mv = k.span[0]
		len = k.span[1]
	var wide: float = k.d if k.along else k.w
	var rows: int = k.rows
	var per: int = k.per
	k["cols"] = []
	k["isles"] = []
	var pitch := len / per
	var pair := false
	var n := per
	if per % 2 == 0 and len / (per / 2.0) >= 8.15:
		pair = true
		n = per / 2
		pitch = len / n
	elif pitch >= 9.6:
		pair = true
	var num: int = s.get("_num", 0)
	for r in rows:
		var row: float = (r + 0.5) * wide / rows - wide * 0.5
		var half := 4.0 if pair else 2.3
		for i in n:
			var c: Vector2 = k.o + u * (mv + (i + 0.5) * pitch - len * 0.5) + v * row
			k.isles.append([c, u, pair, num])
			solids.append([box_at(c, u, half * 2.0, 1.3), 1.1])
			num += 2 if pair else 1
			k.cols.append(c if pair else c + u * 1.0)
		var ends: float = ((n - 1) * 0.5 * pitch) + half
		for sd: float in [-1.0, 1.0]:
			# between two rows the lane keeps to its own island
			var off := minf(0.65 + 1.35, wide / rows * 0.5 - 0.1) if (r > 0 or sd > 0.0) and (r < rows - 1 or sd < 0.0) else 2.0
			var at: Vector2 = k.o + u * mv + v * (row + sd * off)
			var pump: Vector2 = at + u * ((0.5 * pitch - len * 0.5) + (2.3 if pair else -0.8))
			lanes.append({"a": at - u * (ends + 1.0), "b": at + u * (ends + 1.0), "stand": pump, "u": u, "len": ends * 2.0, "row": k.o + v * row, "main": k.has("x")})
	s["_num"] = num


# ------------------------------------------------------------------------------------------------ a car's way

const G := 0.35

func _drive(lanes: Array, rd: float) -> Dictionary:
	var n := int(REACH * 2.0 / G)
	var o := mid - Vector2(REACH, REACH)
	var road_poly := []
	for r: Dictionary in roads:
		if r.hw in NO_CAR: continue
		for q in Geometry2D.offset_polyline(r.p, float(r.w) * 0.5, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND): road_poly.append(q)
	var can := _paint_grid(n, o, road_poly + rings, 1)
	for h in holes: can = _fill(can, n, o, h, 0)
	# a car's middle keeps off the edge of the tarmac
	var free := PackedByteArray()
	free.resize(n * n)
	for j in range(2, n - 2):
		for i in range(2, n - 2):
			var at := j * n + i
			free[at] = 1 if can[at] == 1 and can[at - 1] == 1 and can[at + 1] == 1 and can[at - n] == 1 and can[at + n] == 1 else 0
	for e: Array in solids:
		free = _fill(free, n, o, grown(e[0], e[1]), 0)
	var no: Array = BY_HAND.get(s.id, {}).get("avoid", [])      # a place the game's own walls make too narrow
	if not no.is_empty(): free = _fill(free, n, o, box_at(Vector2(no[0], no[1]), Vector2.RIGHT, no[2], no[2]), 0)
	# the public road's middle, or a service road well away where no public one can be reached
	var aim := PackedByteArray()
	aim.resize(n * n)
	for r: Dictionary in roads:
		if r.hw in NO_CAR: continue
		for i in r.p.size() - 1:
			var a: Vector2 = r.p[i]
			var b: Vector2 = r.p[i + 1]
			var m := maxi(1, int(a.distance_to(b) / G * 1.5))
			for t in m + 1:
				var q := a.lerp(b, float(t) / m)
				if not _public(r) and q.distance_to(mid) < 45.0: continue
				var g := Vector2i(((q - o) / G).floor())
				for side: float in ([-1.0, 0.0, 1.0] if _public(r) else [0.0]):
					g = Vector2i(((q + (b - a).orthogonal().normalized() * side * float(r.w) * 0.22 - o) / G).floor())
					if g.x > 2 and g.y > 2 and g.x < n - 3 and g.y < n - 3: aim[g.y * n + g.x] = maxi(aim[g.y * n + g.x], 2 if _public(r) else 1)
	var best := {}
	var least := INF
	var tried := 0
	var todo := lanes.filter(func(z): return z.main)
	todo.sort_custom(func(a, b): return (a.a as Vector2).distance_to(mid - az * -30.0) < (b.a as Vector2).distance_to(mid - az * -30.0))
	for way: Array in [[2, 1.6, 0, 2], [2, 1.38, 0, 2], [2, 1.6, 0, 1], [2, 1.38, 0, 1], [1, 1.6, 0, 2], [1, 1.38, 0, 2], [1, 1.38, 0, 1], [2, 1.38, 1, 2], [2, 1.38, 1, 1]]:
		var want: int = way[0]
		if not best.is_empty(): break
		for ln: Dictionary in todo:
			if tried >= 5: break
			if not _clear(free, n, o, ln.a, ln.b): continue
			var ends := []
			for e: Array in [[ln.a, ln.a - ln.b], [ln.b, ln.b - ln.a]]:
				ends.append(_arcs(free, aim, want, n, o, e[0], (e[1] as Vector2).normalized(), way[1], way[3]))
			if way[2] == 1:        # no room to turn: in nose first and out backwards the same way
				if ends[0].is_empty() == ends[1].is_empty(): continue
				if ends[0].is_empty(): ends[0] = ends[1]
				else: ends[1] = ends[0]
			elif ends[0].is_empty() or ends[1].is_empty(): continue
			tried += 1
			# the shorter way in is the way in, for a road on the left as well as on the right
			var cost: float = ends[0].size() + ends[1].size()
			if cost < least:
				least = cost
				var fwd: Vector2 = (ln.b - ln.a).normalized()
				var i_: PackedVector2Array = ends[0]
				var o_: PackedVector2Array = ends[1]
				if ends[1].size() < ends[0].size():
					fwd = -fwd
					i_ = ends[1]
					o_ = ends[0]
				i_ = i_.duplicate()
				i_.reverse()
				var st: Vector2 = ln.stand
				best = {"in": _flat2(i_), "stand": [snappedf(st.x, 0.01), snappedf(st.y, 0.01), snappedf(fwd.x, 0.001), snappedf(fwd.y, 0.001)], "out": _flat2(o_), "road": want == 2}
				if way[2] == 1:
					if i_[-1].distance_to(ln.a) > i_[-1].distance_to(ln.b): fwd = -(ln.b - ln.a).normalized()
					else: fwd = (ln.b - ln.a).normalized()
					best.stand = [snappedf(st.x, 0.01), snappedf(st.y, 0.01), snappedf(fwd.x, 0.001), snappedf(fwd.y, 0.001)]
					best["back"] = true
	if best.is_empty():
		for ln: Dictionary in todo: log_line += " %s" % _clear(free, n, o, ln.a, ln.b)
	else: log_line += " way %d m" % roundi(least * 1.5)
	return best


## The shortest way on arcs of a car's own turning circle (forwards only) from a place and heading to the road.
func _arcs(free: PackedByteArray, aim: PackedByteArray, want: int, n: int, o: Vector2, at: Vector2, d: Vector2, DS: float, straight: int) -> PackedVector2Array:
	const TURNS := 24
	var seen := {}
	var pos: Array = [at]
	var ang := PackedInt32Array([roundi(d.angle() / TAU * TURNS)])
	var from := PackedInt32Array([-1])
	var base := d.angle() - ang[0] * TAU / TURNS
	var dirs := []
	for i in TURNS: dirs.append(Vector2.from_angle(base + i * TAU / TURNS))
	var k := 0
	while k < pos.size() and k < 260000:
		var p: Vector2 = pos[k]
		var a: int = ang[k]
		var c := Vector2i(((p - o) / G).floor())
		if aim[c.y * n + c.x] >= want and k > 4:
			var out := PackedVector2Array()
			while k >= 0:
				out.append(pos[k])
				k = from[k]
			out.reverse()
			return out
		for t: int in ([0, 1, -1] if k >= straight else [0]):          # (the first metres straight, till the car's tail is clear)
			var b := posmod(a + t, TURNS)
			var q: Vector2 = p + ((dirs[posmod(a, TURNS)] as Vector2) + dirs[b]).normalized() * DS
			var ok := true
			for f: float in [0.0, 1.7, 0.9, -1.2]:
				var g := Vector2i(((q + (dirs[b] as Vector2) * f - o) / G).floor())
				if g.x < 3 or g.y < 3 or g.x > n - 4 or g.y > n - 4 or free[g.y * n + g.x] == 0:
					ok = false
					break
			if not ok: continue
			var key := (roundi((q.x - o.x) / 0.8) * 1024 + roundi((q.y - o.y) / 0.8)) * TURNS + b
			if seen.has(key): continue
			seen[key] = true
			pos.append(q)
			ang.append(b)
			from.append(k)
		k += 1
	return PackedVector2Array()

func _public_near(q: Vector2) -> bool:
	for r: Dictionary in roads:
		if _public(r):
			for i in r.p.size() - 1:
				if q.distance_to(Geometry2D.get_closest_point_to_segment(q, r.p[i], r.p[i + 1])) < 1.5: return true
	return false


func _paint_grid(n: int, o: Vector2, list: Array, v: int) -> PackedByteArray:
	var g := PackedByteArray()
	g.resize(n * n)
	for r: PackedVector2Array in list: g = _fill(g, n, o, r, v)
	return g


## Scan lines through an outline.
func _fill(g: PackedByteArray, n: int, o: Vector2, r: PackedVector2Array, v: int) -> PackedByteArray:
	var lo := INF
	var hi := -INF
	for q in r:
		lo = minf(lo, q.y); hi = maxf(hi, q.y)
	for j in range(maxi(0, ceili((lo - o.y) / G - 0.5)), mini(n - 1, floori((hi - o.y) / G - 0.5)) + 1):
		var y := o.y + (j + 0.5) * G
		var xs := []
		for i in r.size():
			var a := r[i]
			var b := r[(i + 1) % r.size()]
			if (a.y <= y) != (b.y <= y): xs.append(a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			for i in range(maxi(0, ceili((xs[k] - o.x) / G - 0.5)), mini(n - 1, floori((xs[k + 1] - o.x) / G - 0.5)) + 1): g[j * n + i] = v
	return g


func _clear(free: PackedByteArray, n: int, o: Vector2, a: Vector2, b: Vector2) -> bool:
	var k := maxi(1, ceili(a.distance_to(b) / 0.4))
	for i in k + 1:
		var g := Vector2i(((a.lerp(b, float(i) / k) - o) / G).floor())
		if free[g.y * n + g.x] == 0: return false
	return true


# ------------------------------------------------------------------------------------------------ the forecourt's heights

func _top(q: Vector2) -> float:
	if top != null:
		var h := top.intersect_segment(Vector3(q.x, 400.0, q.y), Vector3(q.x, -60.0, q.y))
		if not h.is_empty(): return (h.position as Vector3).y
	return laid(q) + LIFT


func _floor(cans: Array, shop_box: PackedVector2Array, wash: Dictionary, out: Dictionary) -> void:
	# 1. an even ground of its own, on a grid of one metre: half way between the lowest gentle slope over what lies there and
	# the highest under it (the old ground is cut away inside the outline, so it may lie lower than that)
	var lo := Vector2(INF, INF)
	var hi := -lo
	for r: PackedVector2Array in rings:
		for q in r:
			lo = lo.min(l(q)); hi = hi.max(l(q))
	lo = (lo - Vector2(2, 2)).floor()
	var nx := int(hi.x - lo.x) + 4
	var nz := int(hi.y - lo.y) + 4
	var h := PackedFloat32Array()
	h.resize(nx * nz)
	h.fill(-1000.0)
	var under := h.duplicate()
	var seat := PackedFloat32Array()
	seat.resize(nx * nz)
	seat.fill(0.05)
	var flat := []                      # places that are level: the shop's and the wash's floor
	if not shop_box.is_empty(): flat.append([shop_box, 0.0])
	if not wash.is_empty(): flat.append([box_at(wash.o, wash.ax, 5.2, 10.2), 0.0])
	for j in nz:
		for i in nx:
			var q := w(lo.x + i, lo.y + j)
			if on_site(q):
				h[j * nx + i] = laid(q)
				under[j * nx + i] = -h[j * nx + i]
			for k: Dictionary in cans:
				if dist(q, k.ring) < 0.5: seat[j * nx + i] = 0.02
	h = _ease(h, seat, nx, nz)
	under = _ease(under, seat, nx, nz)
	for at in nx * nz: h[at] = (h[at] - under[at]) * 0.5
	# where it meets a road: its own height there, never far above or below close by
	var rim: Array = []
	for r: PackedVector2Array in rings:
		for k in r.size():
			var a := r[k]
			var b := r[(k + 1) % r.size()]
			var nrm := (b - a).orthogonal().normalized()
			if on_site((a + b) * 0.5 + nrm * 0.1): nrm = -nrm
			var m := maxi(1, ceili(a.distance_to(b)))
			for t in m + 1:
				var q := a.lerp(b, float(t) / m)
				var y := _hit(tr, q + nrm * 0.12)
				if is_nan(y): y = _hit(tr, q + nrm * 0.3)
				if not is_nan(y): rim.append([q, y])
	h = _tied(h, rim, 0.09, lo, nx, nz)
	for p: Array in flat:
		var y := 0.0
		var in_ := []
		var many := 0
		for j in nz:
			for i in nx:
				var d := dist(w(lo.x + i, lo.y + j), p[0])
				if d < 1.6: in_.append(j * nx + i)
				if d < 0.01:
					y += h[j * nx + i]
					many += 1
		y /= maxi(many, 1)
		p[1] = y
		for j in nz:
			for i in nx:
				var d := maxf(0.0, dist(w(lo.x + i, lo.y + j), p[0]) - 1.6)
				h[j * nx + i] = clampf(h[j * nx + i], y - 0.09 * d, y + 0.09 * d)
	h = _tied(h, rim, 0.12, lo, nx, nz)
	# 2. the mesh: squares of two metres, cut to the outline, concrete by the pumps
	var conc := []
	for k: Dictionary in cans: conc.append(box_at(k.o, k.ax, float(k.w) + (4.0 if k.along else 1.6), float(k.d) + (1.6 if k.along else 4.0)))
	var vid := {}
	var vs := PackedVector2Array()
	var tris := []                     # [a, b, c, bay x, bay z, kind]
	var from := Vector2(floorf(lo.x / CELL) * CELL, floorf(lo.y / CELL) * CELL)
	for jz in ceili((hi.y - from.y) / STEP) + 1:
		for jx in ceili((hi.x - from.x) / STEP) + 1:
			var c := from + Vector2(jx, jz) * STEP
			var sq := PackedVector2Array([w(c.x, c.y), w(c.x + STEP, c.y), w(c.x + STEP, c.y + STEP), w(c.x, c.y + STEP)])
			var bits: Array = []
			for r: PackedVector2Array in rings: bits.append_array(Geometry2D.intersect_polygons(sq, r))
			for o: PackedVector2Array in holes:
				var nxt := []
				for b: PackedVector2Array in bits: nxt.append_array(Geometry2D.clip_polygons(b, o))
				bits = nxt
			var two := []
			for b: PackedVector2Array in bits:
				var rest := [b]
				for p: PackedVector2Array in conc:
					var nxt := []
					for z: PackedVector2Array in rest:
						for q in Geometry2D.intersect_polygons(z, p): two.append([q, 1])
						nxt.append_array(Geometry2D.clip_polygons(z, p))
					rest = nxt
				for z: PackedVector2Array in rest: two.append([z, 0])
			var bay := Vector2i(floori(c.x / CELL + 0.001), floori(c.y / CELL + 0.001))
			for e: Array in two:
				var p := PackedVector2Array()
				for q: Vector2 in e[0]:
					if p.is_empty() or p[-1].distance_to(q) > 0.004: p.append(q)
				while p.size() > 2 and p[0].distance_to(p[-1]) <= 0.004: p.remove_at(p.size() - 1)
				if p.size() < 3 or absf(TileBuilder.area(p)) < 0.003: continue
				var ix := FuelStations.triangles(p)
				if ix.is_empty():          # a fan from the middle
					p.append(_mid(p))
					for m in p.size() - 1: ix.append_array(PackedInt32Array([m, (m + 1) % (p.size() - 1), p.size() - 1]))
				for t in range(0, ix.size(), 3):
					var id := []
					for m in 3:
						var q := p[ix[t + m]]
						var key := Vector2i(roundi(q.x * 200.0), roundi(q.y * 200.0))
						if not vid.has(key):
							vid[key] = vs.size()
							vs.append(q)
						id.append(vid[key])
					if id[0] != id[1] and id[1] != id[2] and id[0] != id[2]: tris.append([id[0], id[1], id[2], bay.x, bay.y, e[1]])
	var want := 0.0
	for r: PackedVector2Array in rings: want += absf(TileBuilder.area(r))
	for r: PackedVector2Array in holes: want -= absf(TileBuilder.area(r))
	var have := 0.0
	for t: Array in tris: have += absf((vs[t[1]] - vs[t[0]]).cross(vs[t[2]] - vs[t[0]])) * 0.5
	if absf(have - want) > 0.3: log_line += " AREA %.1f of %.1f" % [have, want]
	# 3. corners on a road's edge meet its surface; the rest stands clear of the ground
	var ys := PackedFloat32Array()
	ys.resize(vs.size())
	var fixed := {}
	for i in vs.size():
		var q := vs[i]
		var edge := INF
		var near := Vector2.ZERO
		for r: PackedVector2Array in rings:
			for k in r.size():
				var p := Geometry2D.get_closest_point_to_segment(q, r[k], r[(k + 1) % r.size()])
				if p.distance_to(q) < edge:
					edge = p.distance_to(q)
					near = (r[(k + 1) % r.size()] - r[k]).normalized()
		if edge < 0.03:
			var outw := Vector2(near.y, -near.x)
			if on_site(q + outw * 0.12): outw = -outw
			var y := _hit(tr, q + outw * 0.12)
			if is_nan(y): y = _hit(tr, q + outw * 0.3)
			if not is_nan(y):
				fixed[i] = true
				ys[i] = y + 0.004
				continue
		var g := (l(q) - lo).clamp(Vector2.ZERO, Vector2(nx - 1.01, nz - 1.01))
		var a := int(g.x)
		var b := int(g.y)
		var fx := g.x - a
		var fz := g.y - b
		var y := 0.0
		var wt := 0.0
		for e: Array in [[a, b, (1 - fx) * (1 - fz)], [a + 1, b, fx * (1 - fz)], [a, b + 1, (1 - fx) * fz], [a + 1, b + 1, fx * fz]]:
			var v := h[e[1] * nx + e[0]]
			if v > -900.0:
				y += v * float(e[2])
				wt += float(e[2])
		ys[i] = y / wt if wt > 0.05 else laid(q)
		for e: Array in rim:
			var d := q.distance_to(e[0])
			if d < 4.0: ys[i] = clampf(ys[i], e[1] - 0.13 * d, e[1] + 0.004 + 0.13 * d)
	# 4. write it: corners with a place in the sheet
	var bag := Sheet.new(mid)
	var faces := PackedVector3Array()
	var steep := 0.0
	var worst := ""
	for t: Array in tris:
		var turn: int = absi(hash(Vector3i(t[3], t[4], int(s.no)))) % 4
		var cell := "asph" if t[5] == 0 else ("conc2" if absi(hash(Vector3i(t[4], t[3], 7 + int(s.no)))) % 10 < 3 else "conc1")
		var p3 := []
		var uv := []
		for k in 3:
			var q := vs[t[k]]
			p3.append(Vector3(q.x, ys[t[k]], q.y))
			var f := (l(q) - Vector2(t[3], t[4]) * CELL) / CELL
			f = f.clamp(Vector2.ZERO, Vector2.ONE)
			for r in turn: f = Vector2(1.0 - f.y, f.x)
			uv.append(cell_uv(cell, f))
		bag.tri(p3, uv, Vector3.UP)
		for v: Vector3 in Sheet.up(p3): faces.append(v)
		var nn: Vector3 = ((p3[1] - p3[0]) as Vector3).cross(p3[2] - p3[0])
		if nn.length() > 0.05 and maxf(maxf(p3[0].y, p3[1].y), p3[2].y) - minf(minf(p3[0].y, p3[1].y), p3[2].y) > 0.1:
			var sl := rad_to_deg(nn.normalized().angle_to(Vector3.UP if nn.y > 0.0 else Vector3.DOWN))
			if sl > steep:
				steep = sl
				worst = ""
				for k in 3: worst += " (%.1f %.1f y%.2f laid%.2f%s)" % [l(vs[t[k]]).x, l(vs[t[k]]).y, ys[t[k]], laid(vs[t[k]]), "F" if fixed.has(t[k]) else ""]
	top = TriangleMesh.new()
	top.create_from_faces(faces)
	log_line += " floor %d tris, steepest %.1f deg%s" % [tris.size(), steep, worst if steep > 13.0 else ""]
	# 5. edges: kerb, and where it stands over the ground a wall under it and a low one on top
	var count := {}
	for t: Array in tris:
		for k in 3:
			var a: int = t[k]
			var b: int = t[(k + 1) % 3]
			var id := Vector2i(mini(a, b), maxi(a, b))
			count[id] = [int(count.get(id, [0])[0]) + 1, a, b, t]
	var hard := PackedVector3Array()
	var high := 0.0
	var deep := 0.0
	for id: Vector2i in count:
		if count[id][0] != 1: continue
		if fixed.has(id.x) and fixed.has(id.y): continue
		var a := vs[id.x]
		var b := vs[id.y]
		if a.distance_to(b) < 0.02: continue
		var m := (a + b) * 0.5
		var nrm := (b - a).orthogonal().normalized()
		if on_site(m + nrm * 0.06): nrm = -nrm
		if on_site(m + nrm * 0.06): continue
		var ga := laid(a + nrm * 0.25)
		var gb := laid(b + nrm * 0.25)
		var drop := maxf(ys[id.x] - ga, ys[id.y] - gb)
		high = maxf(high, drop)
		var road_by := not is_nan(_hit(tr, m + nrm * 0.4))
		var n3 := Vector3(nrm.x, 0, nrm.y)
		var up := 0.0 if road_by else 0.12
		var rise := maxf(ga - ys[id.x], gb - ys[id.y])      # a bank that was cut into
		deep = maxf(deep, rise)
		var wall := (drop > 0.55 or rise > 0.3) and not road_by
		if wall: up = maxf(0.75 if drop > 0.55 else 0.0, rise + 0.15)
		var A := Vector3(a.x, ys[id.x], a.y)
		var B := Vector3(b.x, ys[id.y], b.y)
		var ua := Vector3.UP * up
		var fa := Vector3(a.x, minf(ga, ys[id.x]) - 0.35, a.y)
		var fb := Vector3(b.x, minf(gb, ys[id.y]) - 0.35, b.y)
		var tx := "wall" if wall else "kerb"
		bag.side(fa, fb, B + ua, A + ua, n3, tx)
		if up > 0.0:
			var i3 := -n3 * (0.22 if wall else 0.15)
			bag.side(A + i3, B + i3, B + i3 + ua, A + i3 + ua, -n3, tx)
			bag.side(A + ua, B + ua, B + ua + i3, A + ua + i3, Vector3.UP, "kerb")
		if wall:
			solids.append([box_at(m, (b - a).normalized(), a.distance_to(b), 0.44), 1.15])
			walls.append(box_at(m - nrm * 0.11, (b - a).normalized(), a.distance_to(b), 0.22))
		if wall:
			var i3 := -n3 * 0.22
			hard.append_array([fa, fb, B + ua, fa, B + ua, A + ua, A + i3, B + i3, B + i3 + ua, A + i3, B + i3 + ua, A + i3 + ua, A + ua, B + ua, B + ua + i3, A + ua, B + ua + i3, A + ua + i3])
	log_line += ", edge %.2f over, %.2f under" % [high, deep]
	out["floor"] = bag.pack()
	out["solid"] = _pack3(faces)
	out["hard"] = _pack3(hard)
	out["hard_high"] = snappedf(high, 0.01)


## Holds every place of the grid to the heights at the rim, by so much a metre.
func _tied(h: PackedFloat32Array, rim: Array, by: float, lo: Vector2, nx: int, nz: int) -> PackedFloat32Array:
	for j in nz:
		for i in nx:
			var q := w(lo.x + i, lo.y + j)
			var a := -INF
			var b := INF
			for e: Array in rim:
				var d: float = q.distance_to(e[0]) * by
				a = maxf(a, e[1] - d)
				b = minf(b, e[1] + d)
			h[j * nx + i] = clampf(h[j * nx + i], a, b) if a <= b else (a + b) * 0.5
	return h


## Raises whatever lies lower than its neighbours less the slope allowed there.
func _ease(from: PackedFloat32Array, seat: PackedFloat32Array, nx: int, nz: int) -> PackedFloat32Array:
	var h := from.duplicate()
	for pass_i in 12:
		var moved := false
		for sweep in 4:
			var js := range(1, nz - 1) if sweep < 2 else range(nz - 2, 0, -1)
			var is_ := range(1, nx - 1) if sweep % 2 == 0 else range(nx - 2, 0, -1)
			for j: int in js:
				for i: int in is_:
					var at := j * nx + i
					var g := seat[at]
					var y := maxf(maxf(h[at - 1], h[at + 1]), maxf(h[at - nx], h[at + nx])) - g
					y = maxf(y, maxf(maxf(h[at - nx - 1], h[at + nx + 1]), maxf(h[at + nx - 1], h[at - nx + 1])) - g * 1.414)
					if y > h[at] + 0.0005:
						h[at] = y
						moved = true
		if not moved: break
	return h


func _pack3(v: PackedVector3Array) -> String:
	var f := PackedFloat32Array()
	for q in v: f.append_array([q.x - mid.x, q.y, q.z - mid.y])
	return pack(f.to_byte_array())


static func pack(b: PackedByteArray) -> String:
	return "%d:" % b.size() + Marshalls.raw_to_base64(b.compress(FileAccess.COMPRESSION_ZSTD)) if not b.is_empty() else ""


const CELLS := {"conc1": [0, 512, 512, 512], "conc2": [512, 512, 512, 512], "asph": [1024, 512, 512, 512], "wall": [1536, 768, 256, 256],
	"oil1": [0, 1536, 256, 256], "oil2": [256, 1536, 256, 256], "oil3": [512, 1536, 256, 256], "tyre": [0, 1792, 512, 128], "hatch": [0, 1920, 512, 128],
	"line": [512, 1792, 512, 32], "lane": [512, 1824, 512, 224], "arrow": [1024, 1536, 128, 256], "cover1": [1152, 1536, 128, 128], "cover2": [1280, 1536, 128, 128],
	"drain": [1152, 1664, 192, 64]}

## A place in a cell of the sheet: 0..1 across and up.
static func cell_uv(c: String, f: Vector2) -> Vector2:
	var r: Array = CELLS[c]
	var i := 24.0 if c == "asph" else 3.0
	return Vector2(r[0] + i + f.x * (r[2] - 2.0 * i), r[1] + r[3] - i - f.y * (r[3] - 2.0 * i)) / SHEET


## Triangles with a place in the sheet, five numbers a corner.
class Sheet:
	var v := PackedFloat32Array()
	var o: Vector2

	func _init(at: Vector2) -> void:
		o = at

	static func up(p: Array) -> Array:
		return p if ((p[2] - p[0]) as Vector3).cross(p[1] - p[0]).y > 0.0 else [p[0], p[2], p[1]]

	func tri(p: Array, uv: Array, out: Vector3) -> void:
		var k := [0, 1, 2] if ((p[2] - p[0]) as Vector3).cross(p[1] - p[0]).dot(out) > 0.0 else [0, 2, 1]
		for i: int in k:
			v.append_array([p[i].x - o.x, p[i].y, p[i].z - o.y, uv[i].x, uv[i].y])

	## a, b along the foot, c, d over them
	func side(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, tex: String) -> void:
		var uv := []
		if tex == "kerb":
			var u := fposmod((a.x + a.z) * 0.6, 8.0) * 128.0 / 2048.0
			var u1 := u + a.distance_to(b) * 128.0 / 2048.0
			uv = [Vector2(u, 333.0 / 2048.0), Vector2(u1, 333.0 / 2048.0), Vector2(u1, 291.0 / 2048.0), Vector2(u, 291.0 / 2048.0)]
		else:
			var x := clampf(a.distance_to(b) / 2.8, 0.05, 1.0)
			var y := clampf(maxf(a.distance_to(d), b.distance_to(c)) / 2.8, 0.05, 1.0)
			for f: Vector2 in [Vector2(0, 0), Vector2(x, 0), Vector2(x, y), Vector2(0, y)]: uv.append(Vector2(1539.0 + f.x * 250.0, 1021.0 - f.y * 250.0) / 2048.0)
		tri([a, b, c], [uv[0], uv[1], uv[2]], out)
		tri([a, c, d], [uv[0], uv[2], uv[3]], out)

	func pack() -> String:
		return load("res://tools/fuel_stations_bake.gd").pack(v.to_byte_array())


# ------------------------------------------------------------------------------------------------ the parts

func put(nm: String, at: Vector2, y: float, yaw: float, size := Vector3.ONE, tilt := 0.0) -> void:
	parts.append([nm, Vector3(at.x, y, at.y), yaw, size, tilt])


func box(nm: String, at: Vector2, y: float, yaw: float, size: Vector3) -> void:
	boxes.append([nm, Vector3(at.x, y + size.y * 0.5, at.y), yaw, size])


## rotation_y that turns a part's x to d
static func turn_x(d: Vector2) -> float:
	return atan2(-d.y, d.x)


## rotation_y that turns a part's z to d
static func turn_z(d: Vector2) -> float:
	return atan2(d.x, d.y)


func _canopy(k: Dictionary) -> void:
	var u: Vector2 = k.ax
	var v := Vector2(-u.y, u.x)
	var W: float = k.w - 0.8
	var D: float = k.d - 0.8
	var high := -INF
	for i in 9:
		for j in 9: high = maxf(high, _top(k.o + u * W * (i / 8.0 - 0.5) + v * D * (j / 8.0 - 0.5)))
	var clear := clampf(float(s.h) - 0.5, 4.4, 5.4) if s.h != null else 4.6
	var y := high + clear - CLEAR                # the kit's canopy is modelled 4.8 m up
	k["soffit"] = high + clear
	var yaw := turn_x(u)
	# bays of 5 x 8 m either way round, whichever is stretched least
	var best := []
	for t in 2:
		var a := W if t == 0 else D
		var b := D if t == 0 else W
		var nx := maxi(1, roundi(a / 5.0))
		var nz := maxi(1, roundi(b / 8.0))
		var bad := absf(log(a / nx / 5.0)) + absf(log(b / nz / 8.0))
		if best.is_empty() or bad < best[0]: best = [bad, t, nx, nz, a / nx, b / nz]
	for i in int(best[2]):
		for j in int(best[3]):
			var p := Vector2((i + 0.5 - best[2] * 0.5) * best[4], (j + 0.5 - best[3] * 0.5) * best[5])
			var at: Vector2 = k.o + (u * p.x + v * p.y if best[1] == 0 else v * p.x + u * p.y)
			put("deck", at, y, yaw + (PI * 0.5 if best[1] == 1 else 0.0), Vector3(best[4] / 5.0, 1.0, best[5] / 8.0))
	for e: Array in [[v, W, D], [-v, W, D], [u, D, W], [-u, D, W]]:          # the four edges, by the way they look
		var n: Vector2 = e[0]
		var x := Vector2(n.y, -n.x)
		var c := maxi(1, roundi(float(e[1]) / 5.0))
		for i in c:
			put("fascia", k.o + n * float(e[2]) * 0.5 + x * ((i + 0.5) / c - 0.5) * float(e[1]), y, turn_z(n), Vector3(float(e[1]) / c / 5.0, 1.0, 1.0))
		if float(e[1]) > 5.5:
			var two := float(e[1]) > 24.0
			for t: float in ([-0.32, 0.32] if two else [0.0]):
				put("panel", k.o + n * (float(e[2]) * 0.5 + 0.4) + x * t * float(e[1]), y + CLEAR + 0.08, turn_z(n))
	for e: Array in [[1, 1], [1, -1], [-1, -1], [-1, 1]]:
		# the corner joins the front (z) edge's end at +x to the side; turned by quarters
		var at: Vector2 = k.o + u * W * 0.5 * e[0] + v * D * 0.5 * e[1]
		var q: float = {[1, 1]: 0.0, [1, -1]: PI * 0.5, [-1, -1]: PI, [-1, 1]: -PI * 0.5}[e]
		put("corner", at, y, yaw + q)
	box("canopy", k.o, k.soffit - 0.06, yaw, Vector3(k.w, 1.0, k.d))
	var lx := maxi(1, roundi(W / 9.0))
	var lz := maxi(1, roundi(D / 7.0))
	for i in lx:
		for j in lz:
			var at: Vector2 = k.o + u * W * ((i + 0.5) / lx - 0.5) + v * D * ((j + 0.5) / lz - 0.5)
			heads.append([Vector3(at.x, k.soffit - 0.25, at.y), 13.0, 0.85])
	for c: Vector2 in k.cols:
		var foot := _top(c) + 0.02
		put("column", c, foot, yaw, Vector3(1.0, (float(k.soffit) + 0.02 - foot) / 4.82, 1.0))
		put("signs", c, foot + 0.05, turn_x((k.isles[0] as Array)[1]))
		box("column", c, foot, yaw, Vector3(0.44, float(k.soffit) - foot, 0.44))
	for e: Array in k.isles:
		var c: Vector2 = e[0]
		var x: Vector2 = e[1]
		var half := 4.0 if e[2] else 2.3
		var ya := _top(c - x * half)
		var yb := _top(c + x * half)
		var yc := maxf((ya + yb) * 0.5, _top(c) - 0.02)
		var tilt := atan2(yb - ya, half * 2.0)
		var t := turn_x(x)
		var at := func(d: float) -> float: return yc + tan(tilt) * d
		put("island_2" if e[2] else "island_1", c, yc, t, Vector3.ONE, tilt)
		box("island", c, yc, t, Vector3(half * 2.0, 0.15, 1.3))
		var num: int = e[3]
		for d: float in ([-2.3, 2.3] if e[2] else [-0.8]):
			num += 1
			put("pump", c + x * d, at.call(d) + 0.15, t)
			if num <= 20: put("num_%d" % num, c + x * d, at.call(d) + 0.15 + 2.16, t)
			box("pump", c + x * d, at.call(d), t, Vector3(1.3, 2.25, 0.62))
		for d: float in [-half + 0.28, half - 0.28]:
			put("hoop", c + x * d, at.call(d), t)
			box("guard", c + x * d, at.call(d) + 0.15, t, Vector3(0.12, 0.72, 1.0))
		var cd := 0.0 if e[2] else 1.0
		put("bin", c + x * (cd + (0.75 if e[2] else 0.62)), at.call(cd + 0.7) + 0.15, t)
		if e[2]: put("towels", c - x * 0.65, at.call(-0.65) + 0.15, t)


func _shop(q: Dictionary) -> void:
	var bays := clampi(roundi(float(q.l) / 3.0), 2, 11)
	var deep: float = [5.0, 7.0, 10.0, 14.0, 18.0].reduce(func(a, b): return a if absf(log(a / float(q.d))) < absf(log(b / float(q.d))) else b)
	var n: Vector2 = q.n
	var x := Vector2(n.y, -n.x)
	var y := _top(q.o - n * float(q.d) * 0.5) + 0.005
	put("shop_%d_%d" % [bays, int(deep)], q.o, y, turn_z(n), Vector3(float(q.l) / (bays * 3.0), 1.0, float(q.d) / deep))
	box("shop", q.o - n * float(q.d) * 0.5, y - 0.5, turn_z(n), Vector3(q.l, 4.4, q.d))
	var door := (1.5 * (2 * _door(bays) + 1 - bays)) * float(q.l) / (bays * 3.0)
	q["door"] = q.o + x * door
	q["y"] = y
	if bays > 3:
		for i in 2:
			var at: Vector2 = q.o + x * (float(q.l) * 0.5 - 0.9 - i * 1.7) + n * 0.55
			put(["logs", "ice"][i], at, y, turn_z(n))
			box(["logs", "ice"][i], at, y, turn_z(n), Vector3(1.5, 1.75, 0.7))
	put("bin", q.door + x * 1.9 + n * 0.45, y, turn_z(n))
	for i in 4:
		var at: Vector2 = q.door + x * (-1.8 + i * 1.2) + n * 1.75
		if not on_site(at): continue
		put("bollard", at, _top(at), 0.0)
		box("bollard", at, _top(at), 0.0, Vector3(0.15, 1.02, 0.15))
	heads.append([Vector3(q.door.x + n.x * 2.2, y + 3.0, q.door.y + n.y * 2.2), 10.0, 0.6])


static func _door(bays: int) -> int:
	return {2: 0, 3: 1, 4: 1, 5: 1, 6: 2}.get(bays, 3)


func _wash(q: Dictionary) -> void:
	var x: Vector2 = q.ax
	var y := _top(q.o) + 0.005
	# cars come in at the end nearer the road
	var z := Vector2(-x.y, x.x)
	if z.dot(az) < 0.0: z = -z
	put("wash", q.o, y, turn_z(z))
	for sd: float in [-1.0, 1.0]: box("wash", q.o + x * 2.35 * sd, y - 0.3, turn_z(z), Vector3(0.3, 4.5, 10.0))
	box("wash", q.o, y + 3.3, turn_z(z), Vector3(5.0, 0.95, 10.0))
	heads.append([Vector3(q.o.x + z.x * 4.0, y + 3.0, q.o.y + z.y * 4.0), 9.0, 0.6])


## The tall sign by the road, lamp posts and the air line: wherever they are out of the way.
func _furniture(cans: Array, shop: Dictionary, wash: Dictionary, drive: Dictionary, out: Dictionary) -> void:
	var used := []
	var lines := []
	for k: String in ["in", "out"]:
		var p := PackedVector2Array()
		var a: Array = drive.get(k, [])
		for i in range(0, a.size(), 2): p.append(Vector2(a[i], a[i + 1]))
		if p.size() > 1: lines.append(p)
	var off: Array = BY_HAND.get(s.id, {}).get("off", [])
	var free := func(q: Vector2, gap: float, off_road: float, lane: float, walk: float) -> bool:
		if not off.is_empty() and q.distance_to(Vector2(off[0], off[1])) < off[2]: return false
		for p: Array in paths:            # nobody walks through a lamp post
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, p[0], p[1])) < walk: return false
		for k: Dictionary in cans:
			if dist(q, k.ring) < 1.2 + gap: return false
		for e: Array in solids:
			if dist(q, e[0]) < 0.5 + gap: return false
		for u: Vector2 in used:
			if u.distance_to(q) < 2.0 + gap: return false
		for r: Dictionary in roads:
			for i in r.p.size() - 1:
				if q.distance_to(Geometry2D.get_closest_point_to_segment(q, r.p[i], r.p[i + 1])) < float(r.w) * 0.5 + off_road + gap: return false
		for p: PackedVector2Array in lines:
			for i in p.size() - 1:
				if q.distance_to(Geometry2D.get_closest_point_to_segment(q, p[i], p[i + 1])) < lane + gap: return false
		if not shop.is_empty() and q.distance_to(shop.door) < 3.6 + gap: return false
		if not wash.is_empty() and dist(q, box_at(wash.o, wash.ax, 6.0, 20.0)) < 0.5: return false
		return true
	# the sign
	var best := Vector2.INF
	var least := INF
	var road := {}
	for r: Dictionary in roads:
		if _public(r):
			for i in r.p.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(mid, r.p[i], r.p[i + 1])
				if road.is_empty() or q.distance_to(mid) < road.d: road = {"d": q.distance_to(mid), "q": q, "u": (r.p[i + 1] - r.p[i]).normalized(), "w": r.w, "a": r.p[i], "b": r.p[i + 1]}
	for tight: float in [0.9, 0.5]:
		if least < INF: break
		for i in range(-34, 35):
			for j in range(-34, 35):
				var q := mid + Vector2(i, j)
				var rd := 25.0
				if not road.is_empty(): rd = absf((q - road.q).dot((road.u as Vector2).orthogonal())) - float(road.w) * 0.5
				var cost := q.distance_to(cans[0].o) + absf(rd - 3.0) * 1.6 + (0.0 if on_site(q) else 1.0)
				if BY_HAND.get(s.id, {}).has("sign_inside") and not on_site(q): continue      # (trees all round)
				if cost < least and free.call(q, tight, 0.6, 2.0, 1.75 if tight > 0.7 else 1.4):
					var lo := INF
					var hi := -INF
					for z: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
						lo = minf(lo, laid(q + z)); hi = maxf(hi, laid(q + z))
					if hi - lo > (0.3 if tight > 0.7 else 0.6): continue
					least = cost
					best = q
	if best != Vector2.INF:
		var u: Vector2 = road.get("u", ax)
		if road.is_empty() or road.d > 60.0: u = ax
		var y := _top(best) if on_site(best) else laid(best)
		put("sign", best, y - 0.02, turn_x(u))
		box("sign", best, y, turn_x(u), Vector3(0.6, 5.9, 2.2))
		used.append(best)
		heads.append([Vector3(best.x, y + 4.0, best.y), 6.0, 0.3])
		if not road.is_empty():       # no tree between it and the drivers who come along the road
			out["see"] = [snappedf(best.x, 0.1), snappedf(best.y, 0.1)]
			for d: float in [-32.0, 32.0]:
				var q: Vector2 = road.q + (road.u as Vector2) * d
				out.see.append_array([snappedf(q.x, 0.1), snappedf(q.y, 0.1)])
	else: log_line += " NO PLACE FOR THE SIGN"
	# lamp posts round the edge
	var cand := []
	for r: PackedVector2Array in rings:
		for i in r.size():
			var a := r[i]
			var b := r[(i + 1) % r.size()]
			var n := (b - a).orthogonal().normalized()
			if on_site((a + b) * 0.5 + n * 0.3): n = -n
			for t in maxi(1, int(a.distance_to(b) / 2.0)):
				var q := a.lerp(b, (t + 0.5) / maxi(1, int(a.distance_to(b) / 2.0)))
				if on_site(q - n * 0.45) and on_site(q - n * 0.2) and free.call(q - n * 0.45, 0.1, 0.35, 1.7, 0.75): cand.append([q - n * 0.45, n])
	for i in 4:
		var far := 9.0
		var pick := []
		for c: Array in cand:
			var d := INF
			for u: Vector2 in used.slice(1 if best != Vector2.INF else 0): d = minf(d, u.distance_to(c[0]))
			if i == 0: d = 100.0 - (c[0] as Vector2).distance_to(cans[0].o + (cans[0].o - best if best != Vector2.INF else Vector2.ZERO))
			if best != Vector2.INF and best.distance_to(c[0]) < 3.0: continue
			if d > far:
				far = d
				pick = c
		if pick.is_empty(): break
		var q: Vector2 = pick[0]
		used.append(q)
		put("lamp", q, _top(q), turn_x((pick[1] as Vector2).orthogonal()))
		box("lamp", q, _top(q), 0.0, Vector3(0.2, 6.6, 0.2))
		heads.append([Vector3(q.x, _top(q) + 6.3, q.y), 17.0, 0.9])
	# air and water, not far from the pumps
	least = INF
	var air := []
	for c: Array in cand:
		var q: Vector2 = c[0] - (c[1] as Vector2) * 0.5
		var d := q.distance_to(shop.door if not shop.is_empty() else cans[0].o)
		if d > 5.0 and d < least and on_site(q) and free.call(q, 0.5, 0.4, 2.2, 1.45):
			least = d
			air = [q, c[1]]
	if not air.is_empty():
		var y := _top(air[0])
		put("air", air[0], y, turn_z(-(air[1] as Vector2)))
		box("air", air[0], y, turn_z(-(air[1] as Vector2)), Vector3(1.5, 1.6, 0.9))


## Painted lines, arrows, drips: laid on the forecourt.
func _marks(cans: Array, lanes: Array, shop: Dictionary, drive: Dictionary, out: Dictionary) -> void:
	var bag := Sheet.new(mid)
	for ln: Dictionary in lanes:
		var c: Vector2 = (ln.a + ln.b) * 0.5
		var u: Vector2 = ln.u
		_decal(bag, c, u, float(ln.len) + 2.0, 2.4, "lane", 0.010)
		var sd: float = (c - ln.row).dot(u.orthogonal())
		_decal(bag, Vector2(ln.row) + u.orthogonal() * signf(sd) * 0.80, u, float(ln.len) - 0.6, 0.10, "line", 0.016)
		var r := float(absi(hash(Vector2i(c * 10.0))) % 100) / 100.0
		_decal(bag, Vector2(ln.stand) + u * (r * 1.4 - 0.7), u.rotated(r * 6.0), 1.0 + r, 0.9 + 0.5 * r, ["oil1", "oil2", "oil3"][int(r * 2.99)], 0.013)
	if not shop.is_empty():
		var n: Vector2 = shop.n
		_decal(bag, Vector2(shop.door) + n * 1.3, Vector2(n.y, -n.x), 3.0, 1.9, "hatch", 0.014)
	for k: String in ["in", "out"]:
		var a: Array = drive.get(k, [])
		var pts := PackedVector2Array()
		for i in range(0, a.size(), 2): pts.append(Vector2(a[i], a[i + 1]))
		if k == "out": pts.reverse()
		var run := 0.0
		for i in pts.size() - 1:
			var len := pts[i].distance_to(pts[i + 1])
			var t := 0.0
			var done := false
			while t < len:
				var q := pts[i].lerp(pts[i + 1], t / len)
				if on_site(q): run += 0.5
				if run >= 3.5:
					var d := (pts[i + 1] - pts[i]) / len * (1.0 if k == "in" else -1.0)
					_decal(bag, q, d.orthogonal() * -1.0, 0.9, 2.4, "arrow", 0.018)
					done = true
					break
				t += 0.5
			if done: break
	out["marks"] = bag.pack()


## A picture w along u and d across it, cut into pieces that follow the ground.
func _decal(bag: Sheet, c: Vector2, u: Vector2, wide: float, deep: float, tex: String, lift: float) -> void:
	var v := Vector2(-u.y, u.x)
	var nx := maxi(1, ceili(wide / 1.0))
	var nz := maxi(1, ceili(deep / 1.0))
	for i in nx:
		for j in nz:
			var p := []
			var uv := []
			var ok := true
			for e: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				var f := Vector2(e.x / nx, e.y / nz)
				var q := c + u * (f.x - 0.5) * wide + v * (f.y - 0.5) * deep
				ok = ok and on_site(q)
				p.append(Vector3(q.x, _top(q) + lift, q.y))
				uv.append(cell_uv(tex, Vector2(f.x, 1.0 - f.y)))
			if ok:
				bag.tri([p[0], p[1], p[2]], [uv[0], uv[1], uv[2]], Vector3.UP)
				bag.tri([p[0], p[2], p[3]], [uv[0], uv[2], uv[3]], Vector3.UP)


# ------------------------------------------------------------------------------------------------ the walkers' lines

const W := 0.25               # metres a cell
const BODY := 0.42            # a walker's middle keeps so far off anything solid
const SPREAD := 0.80          # ... and so far while walkers spread to the sides

func _solid_now() -> Array:
	var o: Array = walls.duplicate()
	for b: Array in boxes:
		if b[0] in ["canopy", "island"] or b[1].y - b[3].y * 0.5 > _top(Vector2(b[1].x, b[1].z)) + 2.2: continue
		o.append(box_at(Vector2(b[1].x, b[1].z), Vector2(cos(b[2]), -sin(b[2])), b[3].x, b[3].z))
	return o


static func _meets(a: Vector2, b: Vector2, list: Array, by: float) -> bool:
	var m := maxi(1, ceili(a.distance_to(b) / 0.1))
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(by + 0.01)
	for r: PackedVector2Array in list:
		var rb := Rect2(r[0], Vector2.ZERO)
		for q in r: rb = rb.expand(q)
		if not rb.intersects(box): continue
		for t in m + 1:
			if dist(a.lerp(b, float(t) / m), r) < by: return true
	return false


func _tread(q: Vector2) -> float:
	return _top(q) if on_site(q) else laid(q)


## Lines that a wall, the shop, a pump or a post now stands on go round it, on the ground. out.walk: {"t": tile, "a", "b":
## the line's ends, "p": the corners on the way [x, z, ...], "h": heights along each piece} and {"t", "a", "to": [x, y, z]} for
## an end that stood in something. A line goes only where another way leads to the same place.
func _lead_round(out: Dictionary) -> void:
	var hard := _solid_now()
	var list := []
	var stuck := {}               # "tile node" -> where it stood
	var many := 0
	for p: Array in paths:
		if not Rect2(p[0], Vector2.ZERO).expand(p[1]).intersects(Rect2(mid - Vector2(75, 75), Vector2(150, 150))): continue
		if _meets(p[0], p[1], hard, BODY - 0.1):
			many += 1
			for e: Array in [[p[0], p[3]], [p[1], p[4]]]:
				if _meets(e[0], e[0], hard, BODY - 0.1): stuck["%s %d" % [p[2], e[1]]] = e[0]
			list.append(p)
	if list.is_empty(): return
	# the ground, a cell for every quarter of a metre: 0 shut, 1 free, 2 close to something, 3 a road
	var lo := Vector2(INF, INF)
	var hi := -lo
	for r: PackedVector2Array in rings:
		for q in r:
			lo = lo.min(q); hi = hi.max(q)
	for p: Array in list:
		lo = lo.min(p[0]).min(p[1]); hi = hi.max(p[0]).max(p[1])
	lo -= Vector2(16, 16); hi += Vector2(16, 16)
	var n := Vector2i(((hi - lo) / W).ceil())
	var N := maxi(n.x, n.y)
	var g := PackedByteArray()
	g.resize(N * N)
	g.fill(1)
	for r: Dictionary in roads:
		if _public(r):
			for q in Geometry2D.offset_polyline(r.p, float(r.w) * 0.5 + 0.2, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND): g = _fillw(g, N, lo, q, 3)
	for by: float in [SPREAD, BODY]:
		for r: PackedVector2Array in hard + blocks:
			var c := r if TileBuilder.area(r) > 0.0 else _turned(r)
			for q in Geometry2D.offset_polygon(c, by, Geometry2D.JOIN_ROUND): g = _fillw(g, N, lo, q, 2 if by == SPREAD else 0)
	_seen_y = {}
	var walk := []
	# ends that stand in something move out, to the side their neighbours are on
	var to := {}
	for k: String in stuck:
		var at: Vector2 = stuck[k]
		var nb := []
		for p: Array in paths:
			if "%s %d" % [p[2], p[3]] == k: nb.append(p[1])
			elif "%s %d" % [p[2], p[4]] == k: nb.append(p[0])
		var best := Vector2.INF
		var least := INF
		for i in range(-24, 25):
			for j in range(-24, 25):
				var q := at + Vector2(i, j) * W
				var c := Vector2i(((q - lo) / W).floor())
				if c.x < 1 or c.y < 1 or c.x > N - 2 or c.y > N - 2 or g[c.y * N + c.x] != 1: continue
				var cost := q.distance_to(at)
				if cost > least: continue
				for z: Vector2 in nb: cost += 0.15 * q.distance_to(z) + (1.5 if _meets(q, z, hard, BODY - 0.1) else 0.0)
				if cost < least:
					least = cost
					best = q
		if best == Vector2.INF:
			log_line += " NO PLACE FOR A WALKER at %.0f,%.0f" % [at.x, at.y]
			continue
		to[k] = best
		walk.append({"t": k.get_slice(" ", 0), "a": _r2(at), "to": [snappedf(best.x, 0.01), snappedf(_tread(best), 0.001), snappedf(best.y, 0.01)]})
	# every line at a moved end, and every line that meets something
	for p: Array in paths:
		var ka := "%s %d" % [p[2], p[3]]
		var kb := "%s %d" % [p[2], p[4]]
		if not (p in list or to.has(ka) or to.has(kb)): continue
		var a: Vector2 = to.get(ka, p[0])
		var b: Vector2 = to.get(kb, p[1])
		var way := PackedVector2Array([a, b])
		if _meets(a, b, hard, BODY - 0.1): way = _around(a, b, g, N, lo, hard)
		var row := {"t": p[2], "a": _r2(p[0]), "b": _r2(p[1])}
		var long := 0.0
		for i in way.size() - 1: long += way[i].distance_to(way[i + 1])
		if way.is_empty() or long > a.distance_to(b) * 3.0 + 25.0:
			row["cut"] = true
			log_line += " line %.0f,%.0f to %.0f,%.0f %s" % [p[0].x, p[0].y, p[1].x, p[1].y, "goes (no way round)" if way.is_empty() else "goes (%.0f m round)" % long]
		else:
			var via := []
			for i in range(1, way.size() - 1): via.append_array(_r2(way[i]))
			row["p"] = via
			var hs := []
			for i in way.size() - 1:
				var m := maxi(1, ceili(way[i].distance_to(way[i + 1]) / 0.4))
				var h := []
				for t in m + 1: h.append(snappedf(_tread(way[i].lerp(way[i + 1], float(t) / m)), 0.001))
				hs.append(h)
			row["h"] = hs
		walk.append(row)
	out["walk"] = walk
	log_line += " walkers: %d lines met something, %d ends moved, %d rows" % [many, to.size(), walk.size()]


static func _r2(q: Vector2) -> Array:
	return [snappedf(q.x, 0.01), snappedf(q.y, 0.01)]


static func _turned(r: PackedVector2Array) -> PackedVector2Array:
	var o := r.duplicate()
	o.reverse()
	return o


static func _fillw(g: PackedByteArray, n: int, o: Vector2, r: PackedVector2Array, v: int) -> PackedByteArray:
	var lo := r[0]
	var hi := r[0]
	for q in r:
		lo = lo.min(q); hi = hi.max(q)
	for j in range(maxi(0, floori((lo.y - o.y) / W)), mini(n - 1, ceili((hi.y - o.y) / W)) + 1):
		var y := o.y + (j + 0.5) * W
		var xs := []
		for i in r.size():
			var a := r[i]
			var b := r[(i + 1) % r.size()]
			if (a.y <= y) != (b.y <= y): xs.append(a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			for i in range(maxi(0, ceili((xs[k] - o.x) / W - 0.5)), mini(n - 1, floori((xs[k + 1] - o.x) / W - 0.5)) + 1):
				if g[j * n + i] != 0: g[j * n + i] = v
	return g


## The shortest way on foot: not through anything, not over a step of more than 0.3 m, over a road only when it must.
func _around(a: Vector2, b: Vector2, g: PackedByteArray, n: int, o: Vector2, hard: Array) -> PackedVector2Array:
	var ca := Vector2i(((a - o) / W).floor())
	var cb := Vector2i(((b - o) / W).floor())
	var from := {ca: ca}
	var cost := {ca: 0.0}
	var shut := {}
	var heap: Array = [[a.distance_to(b), ca]]
	while not heap.is_empty():
		var c: Vector2i = _take(heap)[1]
		if shut.has(c): continue
		shut[c] = true
		if c == cb: break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var e := c + d
			if e.x < 1 or e.y < 1 or e.x > n - 2 or e.y > n - 2 or shut.has(e): continue
			var k := g[e.y * n + e.x]
			if k == 0 and e != cb and Vector2(e - ca).length() > 2.0: continue
			if absf(_cell_y(e, o) - _cell_y(c, o)) > 0.3: continue
			var v: float = cost[c] + Vector2(d).length() * W * [1.0, 1.0, 1.6, 5.0][k]
			if v < float(cost.get(e, INF)) - 1e-6:
				cost[e] = v
				from[e] = c
				_give(heap, [v + Vector2(cb - e).length() * W, e])
	if not from.has(cb): return PackedVector2Array()
	var cells := [cb]
	while cells[-1] != ca: cells.append(from[cells[-1]])
	cells.reverse()
	var pts := PackedVector2Array([a])
	for i in range(1, cells.size() - 1): pts.append(o + (Vector2(cells[i]) + Vector2(0.5, 0.5)) * W)
	pts.append(b)
	# straight from corner to corner where nothing is in between
	var way := PackedVector2Array([a])
	var i := 0
	while i < pts.size() - 1:
		var k := mini(pts.size() - 1, i + 48)      # (12 m at the most)
		while k > i + 1 and not _straight(pts[i], pts[k], g, n, o, hard): k -= 1
		way.append(pts[k])
		i = k
	return way


func _straight(a: Vector2, b: Vector2, g: PackedByteArray, n: int, o: Vector2, hard: Array) -> bool:
	if _meets(a, b, hard, BODY - 0.03): return false
	var m := maxi(1, ceili(a.distance_to(b) / 0.2))
	var last := Vector2i(((a - o) / W).floor())
	var road := g[last.y * n + last.x] == 3
	for t in range(1, m + 1):
		var c := Vector2i(((a.lerp(b, float(t) / m) - o) / W).floor())
		if t < m and g[c.y * n + c.x] == 0 and _meets(a.lerp(b, float(t) / m), a.lerp(b, float(t) / m), hard + blocks, BODY - 0.05): return false
		if (g[c.y * n + c.x] == 3) != road: return false
		if absf(_cell_y(c, o) - _cell_y(last, o)) > 0.3: return false
		last = c
	return true


func _cell_y(c: Vector2i, o: Vector2) -> float:
	var v = _seen_y.get(c)
	if v == null:
		v = _tread(o + (Vector2(c) + Vector2(0.5, 0.5)) * W)
		_seen_y[c] = v
	return v


static func _give(h: Array, e: Array) -> void:
	h.append(e)
	var i := h.size() - 1
	while i > 0 and h[(i - 1) >> 1][0] > h[i][0]:
		var u: Array = h[i]
		h[i] = h[(i - 1) >> 1]
		h[(i - 1) >> 1] = u
		i = (i - 1) >> 1


static func _take(h: Array) -> Array:
	var out: Array = h[0]
	var last: Array = h.pop_back()
	if h.is_empty(): return out
	h[0] = last
	var i := 0
	while true:
		var k := i * 2 + 1
		if k >= h.size(): break
		if k + 1 < h.size() and h[k + 1][0] < h[k][0]: k += 1
		if h[k][0] >= h[i][0]: break
		var u: Array = h[i]
		h[i] = h[k]
		h[k] = u
		i = k
	return out
