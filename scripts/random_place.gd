extends RefCounted
## "Somewhere random": a road position anywhere on the map that is safe to start on, and the name to show on arrival.
## It reads only the map data (nav.json, the tile files, the water mask), so it needs no loaded world and can be tested
## without a window (tools/random_place_test.gd).
##
##   const RandomPlace = preload("res://scripts/random_place.gd")
##   var random_place := RandomPlace.new()
##   random_place.setup(nav, meta, index)            once, when nav is ready
##   var r := random_place.pick()                    {"x", "z", "dir", "road", "area", "name", "highway"}, or {} if none was found
##   random_place.go(game)                           for the menu: pick, and start there; main.gd says the name on arrival
##
## Never: motorways, trunk roads, slip roads, service roads, tracks, private roads, roundabouts; on, under or beside a bridge
## or tunnel; near water; in or against a building; the edge of the map; near one of the last few places.

const TILE := 1000.0
const OK_ROADS := ["primary", "secondary", "tertiary", "unclassified", "residential", "living_street"]
const FAST_ROADS := ["motorway", "motorway_link", "trunk", "trunk_link"]
const EDGE := 500.0               # m kept from the map's edge
const CLEAR_WORKS := 30.0         # m from any bridge or tunnel, of a road, path or railway
const CLEAR_FAST := 40.0          # m from a motorway or trunk road
const CLEAR_RAIL := 12.0          # m from a railway (level crossings)
const CLEAR_WATER := 14.0
const CLEAR_WALL := 2.5           # m from the wall of a building
const CLEAR_JUNCTION := 14.0      # m from the end of the road or a junction
const STEEP := 0.035          # rise over run along the road: on a steeper hill the car creeps off by itself
const RECENT := 6                 # places remembered
const RECENT_M := 2000.0          # a new one is at least this far from each of them
const REACH := 100.0
const TRIES := 400
const SAVE := "user://random_place.json"

## Where the towns, villages and suburbs lie (metres), each put by its own church, hall, school or shops in the game's map.
const AREAS := [
	["Rochester", -1806, 143], ["Strood", -2490, -620], ["Chatham", -400, 760], ["Gillingham", 1250, 340], ["Rainham", 5500, 2990],
	["Walderslade", -230, 5500], ["Hoo St Werburgh", 2330, -3250], ["Isle of Grain", 12780, -7400], ["Cuxton", -5300, 1850],
	["Halling", -5760, 4530], ["Higham", -4850, -2900], ["Lower Higham", -4550, -3600], ["Cliffe", -2300, -7400], ["Cliffe Woods", -2310, -4880],
	["Cooling", -60, -7270], ["High Halstow", 2270, -6550], ["Stoke", 7200, -6970], ["Wainscott", -1250, -2250], ["Frindsbury", -1990, -1290],
	["Upnor", -230, -1880], ["Borstal", -3180, 1910], ["Wouldham", -4940, 4420], ["Burham", -3500, 6450], ["Eccles", -3620, 7960],
	["Lordswood", 1090, 5490], ["Hempstead", 2950, 5000], ["Wigmore", 3850, 4350], ["Parkwood", 4520, 4600], ["Upchurch", 8230, 1430],
	["Lower Halstow", 9700, 1800], ["Newington", 9650, 4150], ["Hartlip", 7390, 5090], ["Bredhurst", 3430, 6620], ["Snodland", -6090, 6680],
	["Twydall", 3680, 1650], ["Brompton", 60, -200], ["Luton", 650, 1950], ["Darland", 2240, 2170], ["Shorne", -6920, -2690],
	["Allhallows", 7850, -8800], ["Chattenden", -280, -3100], ["St Mary's Island", 584, -1831],
	["Sittingbourne", 13900, 5450], ["Borden", 11870, 6110],
	["Bobbing", 12400, 4100], ["Milton Regis", 14050, 4450], ["Tunstall", 13100, 7280], ["Stockbury", 8200, 7290], ["Blue Bell Hill", -1740, 6250], ["Davis Estate", -1440, 4210], ["Princes Park", 350, 4050], ["Delce", -1560, 1500], ["Iwade", 13870, 1400],
]
const AREA_NEAR := 900.0          # nearer than this: "in" the place; else "near" it

var recent: Array[Vector2] = []
var rng := RandomNumberGenerator.new()
var remember := true              # keep the last few between games (user://random_place.json)
var why := {}                     # reason -> how many candidates it turned away (tests)

var _nav: RefCounted = null
var _meta := {}
var _index := {}
var _mask: Image = null
var _cells: Array[Vector2i] = []
var _weights := PackedFloat32Array()
var _cell_segs := {}              # cell -> PackedInt32Array of edge, first point, edge, first point ...
var _tiles := {}                  # tile key -> its features, as _read makes them
var _order: Array[String] = []    # ... in the order they were read


func setup(nav: RefCounted, meta: Dictionary, index: Dictionary) -> void:
	_nav = nav
	_meta = meta
	_index = index
	rng.randomize()
	var tex: Texture2D = load("res://data/water_mask.png")
	if tex != null:
		_mask = tex.get_image()
		if _mask != null and _mask.is_compressed():
			_mask.decompress()
	if FileAccess.file_exists(SAVE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if d is Array:
			for q in d:
				if q is Array and q.size() == 2:
					recent.append(Vector2(float(q[0]), float(q[1])))


## A road position: a square kilometre first, so every part of the map gets its turn (one full of streets counts for at
## most four times one with a single lane), then anywhere along its roads.
func pick() -> Dictionary:
	if _cells.is_empty():
		_list_cells()
	if _cells.is_empty():
		return {}
	for i in TRIES:
		var c: Vector2i = _cells[rng.rand_weighted(_weights)]
		var segs: PackedInt32Array = _cell_segs[c]
		var k := rng.randi_range(0, segs.size() / 2 - 1) * 2
		var a: Vector2 = _nav.pts[segs[k + 1]]
		var b: Vector2 = _nav.pts[segs[k + 1] + 1]
		var p := a.lerp(b, rng.randf())
		var r := check(p)
		if r.has("no"):
			why[r.no] = int(why.get(r.no, 0)) + 1
			continue
		_remember(p)
		return r
	return {}


## Is p a good place? The whole answer (as pick gives it), or {"no": reason}.
func check(p: Vector2) -> Dictionary:
	if p.x < _meta.x0 + EDGE or p.y < _meta.z0 + EDGE or p.x > _meta.x0 + _meta.w - EDGE or p.y > _meta.z0 + _meta.h - EDGE:
		return {"no": "edge of the map"}
	for q in recent:
		if q.distance_to(p) < RECENT_M:
			return {"no": "one of the last few"}
	var ci := floori(p.x / TILE)
	var cj := floori(p.y / TILE)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			if not _index.has("%d_%d" % [ci + dx, cj + dz]):
				return {"no": "edge of the map"}
	if _wet(p):
		return {"no": "water"}
	# the road it is on
	var best := {}
	var bd := 1.5
	var near := []                 # every way and building with a corner box close by
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			# roads are cut at the edge of their file, buildings reach up to 94 m over it
			if not Rect2((ci + dx) * TILE, (cj + dz) * TILE, TILE, TILE).grow(REACH).has_point(p):
				continue
			for f in _features("%d_%d" % [ci + dx, cj + dz]):
				if not (f.box as Rect2).grow(CLEAR_FAST + 10.0).has_point(p):
					continue
				near.append(f)
				if f.kind == "road":
					var h := _to_line(p, f.pts)
					if h.d < bd:
						bd = h.d
						best = {"f": f, "d": h.d, "dir": h.dir, "from_end": h.from_end}
	if best.is_empty():
		return {"no": "no road there"}
	var t: Dictionary = best.f.tags
	if not str(t.get("highway")) in OK_ROADS:
		return {"no": "wrong kind of road"}
	if str(t.get("access", "yes")) in ["private", "no", "customers", "permit", "employees", "delivery"] or str(t.get("motor_vehicle", "yes")) in ["no", "private"]:
		return {"no": "private road"}
	if t.has("junction") or t.has("ford") or t.has("covered"):
		return {"no": "roundabout, ford or covered road"}
	if best.from_end < CLEAR_JUNCTION:
		return {"no": "too near a junction"}
	for f in near:
		var d: float = _to_line(p, f.pts).d
		if f.works and d < CLEAR_WORKS:
			return {"no": "bridge or tunnel"}
		if f != best.f and d < 6.0 and (f.kind == "road" or str(f.tags.get("highway", "")) == "track"):
			return {"no": "where a lane or drive joins"}
		match f.kind:
			"building":
				if d < CLEAR_WALL or Geometry2D.is_point_in_polygon(p, f.pts):
					return {"no": "building"}
			"water":
				if d < CLEAR_WATER or (f.closed and Geometry2D.is_point_in_polygon(p, f.pts)):
					return {"no": "water"}
			"rail":
				if d < CLEAR_RAIL:
					return {"no": "railway"}
			"road":
				if str(f.tags.highway) in FAST_ROADS and d < CLEAR_FAST:
					return {"no": "beside a fast road"}
				if f != best.f and d < CLEAR_JUNCTION and str(f.tags.highway) in OK_ROADS:
					return {"no": "too near a junction"}
	var dir: Vector2 = best.dir
	if Terrain.available():
		var rise := absf(Terrain.height(p.x + dir.x * 5.0, p.y + dir.y * 5.0) - Terrain.height(p.x - dir.x * 5.0, p.y - dir.y * 5.0)) / 10.0
		var side := absf(Terrain.height(p.x - dir.y * 3.0, p.y + dir.x * 3.0) - Terrain.height(p.x + dir.y * 3.0, p.y - dir.x * 3.0)) / 6.0
		if rise > STEEP or side > 0.12:
			return {"no": "steep"}
	var road := str(t.get("name", ""))
	if road == "" and t.has("ref"):
		road = str(t.ref).get_slice(";", 0)
	var area := area_of(p)
	return {"x": p.x, "z": p.y, "dir": dir, "road": road, "area": area, "name": road + ", " + area if road != "" else area.left(1).to_upper() + area.substr(1), "highway": str(t.highway)}


## "Chatham", or "near Cliffe" out in the country.
static func area_of(p: Vector2) -> String:
	var best := ""
	var bd := INF
	for a in AREAS:
		var d := p.distance_to(Vector2(a[1], a[2]))
		if d < bd:
			bd = d
			best = a[0]
	return best if bd < AREA_NEAR else "near " + best


## Choose a place and start there in free roam. False: none found, or the road map is not in yet (nothing changed).
func go(game: Node) -> bool:
	if _nav == null:
		if not game.nav.ready: return false
		setup(game.nav, game.meta, game.index)
	var r := pick()
	if r.is_empty():
		return false
	game._start_at(Vector2(r.x, r.z), "Somewhere random", "", r.name)
	return true


func _remember(p: Vector2) -> void:
	recent.append(p)
	while recent.size() > RECENT:
		recent.pop_front()
	if not remember:
		return
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f != null:
		var out := []
		for q in recent:
			out.append([snappedf(q.x, 0.1), snappedf(q.y, 0.1)])
		f.store_string(JSON.stringify(out))


## Every square kilometre with ordinary roads in it, and how often it should come up.
func _list_cells() -> void:
	var length := {}
	for e in _nav.e_a.size():
		if _nav.e_cls[e] < 1 or _nav.e_cls[e] > 3:      # 0 motorway and trunk, 4 service
			continue
		for k in range(_nav.e_p0[e], _nav.e_p0[e] + _nav.e_pn[e] - 1):
			var a: Vector2 = _nav.pts[k]
			var b: Vector2 = _nav.pts[k + 1]
			var c := Vector2i(((a + b) / (2.0 * TILE)).floor())
			if not _index.has("%d_%d" % [c.x, c.y]):
				continue
			if not _cell_segs.has(c):
				_cell_segs[c] = PackedInt32Array()
				length[c] = 0.0
			# a long piece is listed once for every 20 m, so that each metre of road is as likely as any other
			var n := maxi(1, roundi(a.distance_to(b) / 20.0))
			for i in n:
				_cell_segs[c].append(e)
				_cell_segs[c].append(k)
			length[c] += a.distance_to(b)
	for c in _cell_segs:
		if length[c] > 200.0:
			_cells.append(c)
			_weights.append(clampf(length[c], 1000.0, 4000.0))


## What matters of a tile file: roads, railways, water and buildings with their boxes, and every bridge and tunnel.
func _features(key: String) -> Array:
	if _tiles.has(key):
		return _tiles[key]
	var out := []
	var path := "res://data/tiles/t_%s.json" % key
	var list = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if list is Array:
		for f in list:
			if not (f is Dictionary and f.has("t") and f.get("p") is Array and (f.p as Array).size() >= 4):
				continue
			var t: Dictionary = f.t
			var kind := ""
			if t.has("highway"):
				kind = "road" if not str(t.highway) in ["footway", "path", "cycleway", "steps", "bridleway", "corridor", "track", "proposed", "construction", "pedestrian", "platform"] else "path"
			elif t.has("railway"): kind = "rail"
			elif t.has("building") and str(t.building) != "no": kind = "building"
			elif t.has("waterway") or str(t.get("natural", "")) == "water" or str(t.get("landuse", "")) in ["basin", "reservoir"]: kind = "water"
			var works: bool = str(t.get("bridge", "no")) != "no" or str(t.get("tunnel", "no")) != "no" or str(t.get("man_made", "")) == "bridge"
			if kind == "water" and str(t.get("tunnel", "no")) != "no":
				continue           # a culvert under the road
			if kind == "" and not works:
				continue
			var pts := PackedVector2Array()
			var box := Rect2()
			for i in range(0, (f.p as Array).size() - 1, 2):
				var q := Vector2(f.p[i], f.p[i + 1]) * 0.1
				box = Rect2(q, Vector2.ZERO) if pts.is_empty() else box.expand(q)
				pts.append(q)
			out.append({"kind": kind, "tags": t, "pts": pts, "box": box, "works": works, "closed": pts[0].distance_to(pts[-1]) < 0.2})
	_tiles[key] = out
	_order.append(key)
	if _order.size() > 40:
		_tiles.erase(_order.pop_front())
	return out


## Distance from p to a line, which way the line runs there, and how far along it the nearer end is.
static func _to_line(p: Vector2, pts: PackedVector2Array) -> Dictionary:
	var bd := INF
	var dir := Vector2.RIGHT
	var at := 0.0
	var run := 0.0
	for i in pts.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
		var d := p.distance_to(q)
		if d < bd and pts[i].distance_squared_to(pts[i + 1]) > 0.0001:
			bd = d
			dir = (pts[i + 1] - pts[i]).normalized()
			at = run + pts[i].distance_to(q)
		run += pts[i].distance_to(pts[i + 1])
	return {"d": bd, "dir": dir, "from_end": minf(at, run - at)}


## Water in the mask at p or CLEAR_WATER to any side.
func _wet(p: Vector2) -> bool:
	if _mask == null:
		return false
	for o in [Vector2.ZERO, Vector2(CLEAR_WATER, 0), Vector2(-CLEAR_WATER, 0), Vector2(0, CLEAR_WATER), Vector2(0, -CLEAR_WATER)]:
		var u: float = (p.x + o.x - _meta.x0) / _meta.w
		var v: float = (p.y + o.y - _meta.z0) / _meta.h
		if u >= 0.0 and v >= 0.0 and u < 1.0 and v < 1.0 and _mask.get_pixel(int(u * _mask.get_width()), int(v * _mask.get_height())).r > 0.5:
			return true
	return false
