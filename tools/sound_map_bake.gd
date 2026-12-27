extends SceneTree
## Bakes data/sound_map.res (scripts/audio/place_map.gd) from the map tiles: the kind of place of every 32 m cell and
## the points sounds come from. Run after the tiles change:
##   Godot --headless --path . --script res://tools/sound_map_bake.gd

const PlaceMap = preload("res://scripts/audio/place_map.gd")
const C := 32.0
# Rochester: the High Street, the cathedral and the castle. Chatham: the bus station, the Pentagon and the High Street.
const OLD_TOWN := [-1815.0, 130.0, 330.0]      # x, z, radius
const OLD_TOWN_2 := [-1690.0, 270.0, 200.0]
const CENTRE := [-330.0, 700.0, 300.0]

var m: Resource
var prio := PackedByteArray()
var counts := {}
var shops := {}
var houses := {}


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	m = PlaceMap.new()
	var idx: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/index.json"))
	var lo := Vector2(INF, INF)
	var hi := -lo
	for k in idx:
		var s: PackedStringArray = str(k).split("_")
		var o := Vector2(float(s[0]), float(s[1])) * 1000.0
		lo = lo.min(o)
		hi = hi.max(o + Vector2(1000, 1000))
	m.x0 = lo.x
	m.z0 = lo.y
	m.w = int(ceil((hi.x - lo.x) / C))
	m.h = int(ceil((hi.y - lo.y) / C))
	m.grid.resize(m.w * m.h)
	prio.resize(m.w * m.h)
	_water()
	_read("res://data/tiles/global.json")
	for k in idx:
		_read("res://data/tiles/t_%s.json" % k)
	_dense()
	for a in [OLD_TOWN, OLD_TOWN_2]:
		_disc(a[0], a[1], a[2], "old_town", 60, ["housing", "high_street", "open", "park", "graveyard", "retail", "school", "car_park"])
	_disc(CENTRE[0], CENTRE[1], CENTRE[2], "centre", 60, ["housing", "high_street", "open", "retail", "car_park", "main_road"])
	_shore()
	_known_points()
	for k in m.points:
		m.points[k] = _thin(m.points[k], 40.0 if k in ["road", "mainroad", "motorway", "rail", "street", "stream"] else 12.0)
	var err := ResourceSaver.save(m, "res://data/sound_map.res", ResourceSaver.FLAG_COMPRESS)
	for b in m.grid:
		counts[b] = counts.get(b, 0) + 1
	var line := ""
	for i in PlaceMap.KINDS.size():
		line += "%s %d  " % [PlaceMap.KINDS[i], counts.get(i, 0)]
	print("SOUND MAP %d x %d cells, %d bytes, error %d, %d ms\n  %s" % [m.w, m.h,
		FileAccess.get_file_as_bytes("res://data/sound_map.res").size(), err, Time.get_ticks_msec() - t0, line])
	var pl := ""
	for k in m.points:
		pl += "%s %d  " % [k, m.points[k].size()]
	print("  points: %s tunnels %d" % [pl, m.tunnels.size() / 5])
	quit(1 if err != OK else 0)


## The river and the estuary, from the mask the boats use.
func _water() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/meta.json"))
	var im := Image.load_from_file(ProjectSettings.globalize_path("res://data/water_mask.png"))
	for j in m.h:
		for i in m.w:
			var u: float = (m.x0 + (i + 0.5) * C - float(meta.x0)) / float(meta.w)
			var v: float = (m.z0 + (j + 0.5) * C - float(meta.z0)) / float(meta.h)
			if u >= 0.0 and v >= 0.0 and u < 1.0 and v < 1.0 and im.get_pixel(int(u * im.get_width()), int(v * im.get_height())).r > 0.5:
				_put(i, j, "river", 50)


func _put(i: int, j: int, kind: String, p: int) -> void:
	if i < 0 or j < 0 or i >= m.w or j >= m.h:
		return
	var o: int = j * m.w + i
	if p >= prio[o]:
		prio[o] = p
		m.grid[o] = PlaceMap.KINDS.find(kind)


func _pts(raw: Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for k in range(0, raw.size() - 1, 2):
		o.append(Vector2(raw[k], raw[k + 1]) * 0.1)
	return o


func _fill(p: PackedVector2Array, kind: String, pr: int) -> void:
	var lo := p[0]
	var hi := p[0]
	for q in p:
		lo = lo.min(q)
		hi = hi.max(q)
	var i0 := int((lo.x - m.x0) / C)
	var j0 := int((lo.y - m.z0) / C)
	for j in range(j0, int((hi.y - m.z0) / C) + 1):
		for i in range(i0, int((hi.x - m.x0) / C) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(m.x0 + (i + 0.5) * C, m.z0 + (j + 0.5) * C), p):
				_put(i, j, kind, pr)
	if hi.x - lo.x < C * 2.0 or hi.y - lo.y < C * 2.0:      # too small to be sure of holding a cell's middle
		var c := (lo + hi) * 0.5
		_put(int((c.x - m.x0) / C), int((c.y - m.z0) / C), kind, pr)


func _line(p: PackedVector2Array, kind: String, pr: int) -> void:
	for k in p.size() - 1:
		var n := maxi(1, int(p[k].distance_to(p[k + 1]) / 12.0))
		for s in n + 1:
			var q := p[k].lerp(p[k + 1], float(s) / n)
			_put(int((q.x - m.x0) / C), int((q.y - m.z0) / C), kind, pr)


func _point(kind: String, p: Vector2) -> void:
	if not m.points.has(kind):
		m.points[kind] = PackedVector2Array()
	m.points[kind].append(p)


func _along(kind: String, p: PackedVector2Array, step: float) -> void:
	for k in p.size() - 1:
		var n := maxi(1, int(p[k].distance_to(p[k + 1]) / step))
		for s in n:
			_point(kind, p[k].lerp(p[k + 1], float(s) / n))


func _read(path: String) -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Array):
		push_error("cannot read " + path)
		return
	for f in d:
		if not (f is Dictionary) or not f.has("t") or not f.has("p") or (f.p as Array).size() < 4:
			continue
		_feature(f.t, _pts(f.p))


func _feature(t: Dictionary, p: PackedVector2Array) -> void:
	var closed: bool = p.size() > 3 and p[0].is_equal_approx(p[-1])
	var mid := Vector2.ZERO
	for q in p:
		mid += q
	mid /= p.size()
	var lu := str(t.get("landuse", ""))
	var na := str(t.get("natural", ""))
	var le := str(t.get("leisure", ""))
	var am := str(t.get("amenity", ""))
	var hw := str(t.get("highway", ""))
	var rw := str(t.get("railway", ""))
	var mm := str(t.get("man_made", ""))
	var ww := str(t.get("waterway", ""))
	var tn := str(t.get("tunnel", ""))
	var bu := str(t.get("building", ""))
	if closed:
		match lu:
			"residential": _fill(p, "housing", 10)
			"retail": _fill(p, "retail", 22)
			"commercial": _fill(p, "industrial", 18)
			"industrial": _fill(p, "industrial", 30); _point("works", mid)
			"farmland", "farmyard", "meadow", "orchard", "vineyard", "plant_nursery": _fill(p, "farmland", 8)
			"forest": _fill(p, "woods", 24)
			"recreation_ground", "village_green", "allotments": _fill(p, "park", 20)
			"cemetery", "religious": _fill(p, "graveyard", 26)
			"railway": _fill(p, "station", 9)
		match na:
			"wood": _fill(p, "woods", 24)
			"scrub", "heath", "grassland": _fill(p, "farmland", 9)
			"wetland", "saltmarsh": _fill(p, "marsh", 28)
			"beach": _fill(p, "shore", 29)
		match le:
			"park", "golf_course", "nature_reserve": _fill(p, "park", 19)
			"marina": _fill(p, "docks", 55); _point("masts", mid)
			"stadium":
				if mid.distance_to(Vector2(2140, 629)) < 400.0:      # Priestfield; the other three are small grounds
					_fill(p, "stadium", 45)
		if am == "school" or bu == "school":
			_fill(p, "school", 32)
			_point("school", mid)
		if am == "place_of_worship" or bu == "church":
			_point("church", mid)
		if am == "parking" and (str(t.get("parking", "")).contains("multi") or str(t.get("building", "")) != "" or str(t.get("covered", "")) == "yes"):
			_fill(p, "car_park", 48)
		if mm == "works" or bu == "industrial":
			_point("works", mid)
		if t.has("shop") or am in ["cafe", "restaurant", "fast_food", "bank", "pharmacy", "post_office"]:
			_point("shop", mid)
			var c := Vector2i(int((mid.x - m.x0) / C), int((mid.y - m.z0) / C))
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					shops[c + Vector2i(dx, dy)] = shops.get(c + Vector2i(dx, dy), 0) + 1
		if am in ["pub", "bar", "nightclub"]:
			_point("bar", mid)
		if bu != "" and bu not in ["industrial", "retail", "commercial", "service"]:
			var c := Vector2i(int((mid.x - m.x0) / C), int((mid.y - m.z0) / C))
			houses[c] = houses.get(c, 0) + 1
	if hw in ["motorway", "motorway_link"]:
		_line(p, "motorway", 44)
		_along("motorway", p, 60.0)
		_along("road", p, 60.0)
	elif hw in ["trunk", "primary"]:
		_line(p, "main_road", 25)
		_along("mainroad", p, 45.0)
		_along("road", p, 60.0)
	elif hw in ["secondary", "tertiary"]:
		_along("road", p, 60.0)
	if hw in ["primary", "secondary", "tertiary", "pedestrian", "living_street"]:
		_along("street", p, 50.0)
	if rw == "rail" and tn == "":
		_along("rail", p, 50.0)
	if rw == "platform":
		_line(p, "station", 46)
		_point("platform", mid)
	if ww in ["stream", "river"] and tn == "" and not closed:
		_along("stream", p, 40.0)
	if mm == "pier" or ww in ["dock", "boatyard"] or le == "slipway":
		_line(p, "docks", 52)
		_point("masts", mid)
	if tn in ["yes", "building_passage", "covered"] and (hw != "" or rw != ""):
		var wide := 7.0 if hw in ["trunk", "primary", "secondary", "tertiary", "motorway"] else (3.5 if hw in ["footway", "path", "steps", "cycleway", "corridor"] else 5.0)
		for k in p.size() - 1:
			m.tunnels.append_array([p[k].x, p[k].y, p[k + 1].x, p[k + 1].y, wide])


## Rows of shops make a high street; houses with no land use drawn round them are still houses.
func _dense() -> void:
	for c in shops:
		if shops[c] >= 4:
			_put(c.x, c.y, "high_street", 34)
	for c in houses:
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var o: int = (c.y + dy) * m.w + c.x + dx
				if o >= 0 and o < prio.size() and prio[o] < 10 and houses[c] >= 2:
					_put(c.x + dx, c.y + dy, "housing", 10)


func _disc(x: float, z: float, r: float, kind: String, pr: int, over: Array) -> void:
	for j in range(int((z - r - m.z0) / C), int((z + r - m.z0) / C) + 1):
		for i in range(int((x - r - m.x0) / C), int((x + r - m.x0) / C) + 1):
			var q := Vector2(m.x0 + (i + 0.5) * C, m.z0 + (j + 0.5) * C)
			if q.distance_to(Vector2(x, z)) < r and PlaceMap.KINDS[m.grid[j * m.w + i]] in over:
				_put(i, j, kind, pr)


## Land next to the water: a quay by built-up ground, else a shore. The water itself keeps "river".
func _shore() -> void:
	var river: int = PlaceMap.KINDS.find("river")
	var src: PackedByteArray = m.grid.duplicate()
	var docks: int = PlaceMap.KINDS.find("docks")
	var shore: int = PlaceMap.KINDS.find("shore")
	var built := []
	for k in ["housing", "industrial", "old_town", "high_street", "centre", "retail", "main_road", "car_park"]:
		built.append(PlaceMap.KINDS.find(k))
	for j in range(1, m.h - 1):
		for i in range(1, m.w - 1):
			var o: int = j * m.w + i
			if src[o] == river:
				continue
			if src[o - 1] == river or src[o + 1] == river or src[o - m.w] == river or src[o + m.w] == river:
				if src[o] in built:
					m.grid[o] = docks
				elif src[o] in [0, PlaceMap.KINDS.find("farmland"), PlaceMap.KINDS.find("park")]:
					m.grid[o] = shore


func _known_points() -> void:
	var pl: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/places.json"))
	for a in pl:
		var n := str(a[0])
		var p := Vector2(a[2], a[3]) * 0.1
		if n == "Rochester Cathedral":
			_point("cathedral", p)

		elif n == "MEMS Priestfield Stadium":
			_point("stadium", p)
		elif n == "Rochester Castle Gardens":
			_point("flag", p)
		if str(a[1]) == "station":
			_point("platform", p)
		elif str(a[1]) == "school" and not n.contains("Fire Station"):
			_point("school", p)
		elif str(a[1]) == "church":
			_point("church", p)
	_point("bus_stop", Vector2(-409.6, 579.6))      # Chatham Waterfront bus station: its canopy in scripts/lm_chatham.gd


func _thin(p: PackedVector2Array, gap: float) -> PackedVector2Array:
	var seen := {}
	var o := PackedVector2Array()
	for q in p:
		var c := Vector2i((q / gap).floor())
		if not seen.has(c):
			seen[c] = true
			o.append(q.round())
	return o
