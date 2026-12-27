extends SceneTree
## Works out data/terrain/sound.bin for scripts/audio/sound_places.gd: what the game's sound needs to know about each
## place. Run it after a change to the map data (data/tiles, the land cover l_*.bin, water_mask.png), before a release:
##   godot --headless --path . --script res://tools/sound_places_bake.gd -- [bake|check]
## bake writes the file (a minute or two); check exits 1 if the file is missing or older than the map.

const Places = preload("res://scripts/audio/sound_places.gd")
const OUT := "res://data/terrain/sound.bin"
const CELL := 40.0
const N := 500
const SQ := 2.0
const PIX := 10.0            # m a pixel of water_mask.png
const RIVER_MIN := 2000      # pixels: a smaller sheet of water is a lake, and no gulls come for it

## How loud a road is on the road itself, and how far it is heard.
const NOISE := {"motorway": [1.0, 420.0], "trunk": [0.95, 280.0], "primary": [0.85, 180.0], "secondary": [0.7, 140.0],
	"tertiary": [0.5, 110.0], "motorway_link": [0.8, 200.0], "trunk_link": [0.7, 160.0], "primary_link": [0.7, 140.0],
	"secondary_link": [0.6, 120.0], "tertiary_link": [0.45, 100.0], "residential": [0.3, 90.0], "living_street": [0.2, 70.0],
	"unclassified": [0.28, 90.0], "busway": [0.4, 90.0], "service": [0.1, 50.0]}
const LOOSE := ["gravel", "compacted", "fine_gravel", "dirt", "ground", "unpaved", "earth", "mud", "pebblestone", "shale", "rock",
	"dirt / grass", "dirt,_grass", "sand", "sand/gravel/stones"]
const SETTS := ["sett", "cobblestone", "unhewn_cobblestone"]
const BLOCKS := ["paving_stones", "bricks", "brick"]
const GRASSY := ["grass", "woodchips", "grass_paver", "artificial_turf"]
## Land cover that is not walked on as grass.
const HARD := ["retail", "commercial", "industrial", "garages", "civic", "marina", "outdoor_seating", "stadium",
	"swimming_pool", "water_park", "slipway", "parking", "bleachers", "bowling_alley", "tanning_salon", "fitness_centre",
	"adult_gaming_centre", "hw:pedestrian", "hw:residential", "hw:service", "hw:traffic_island"]
const STONY := ["railway", "farmyard", "brownfield", "construction", "quarry", "landfill", "beach", "sand", "bare_rock", "proposed"]
const BUILT := ["residential", "retail", "commercial", "industrial", "garages", "civic", "education", "religious", "construction",
	"farmyard", "parking"]
const WET := ["wetland", "saltmarsh", "mud", "beach"]
const OPEN := ["meadow", "farmland", "grass", "grassland", "heath", "nature_reserve", "greenfield"]

var ways: Array = []          # [points, half width, pavement half width or 0, kind, order, lo, hi, highway]
var areas: Array = []         # [ring, kind, lo, hi]
var rails: Array = []         # [points, y]
var pubs := PackedVector3Array()
var lut := PackedByteArray()
var index := {}
var packed := {}
var lock := Mutex.new()
var keys: Array = []


func _init() -> void:
	Terrain.setup()
	var a := OS.get_cmdline_user_args()
	var src := source_id()
	if a.size() > 0 and a[0] == "check":
		var p := Places.new()
		var fits: bool = p.open(OUT) and p.source == src
		print("SOUND PLACES check: ", "ok" if fits else "OLD or missing: run tools/sound_places_bake.gd -- bake")
		quit(0 if fits else 1)
		return
	var t := Time.get_ticks_msec()
	_read_map()
	print("map read: %d ways, %d pubs, %d railway bridge pieces, %d ms" % [ways.size(), pubs.size(), rails.size(), Time.get_ticks_msec() - t])
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/meta.json"))
	var w := ceili(meta.w / CELL)
	var h := ceili(meta.h / CELL)
	var road := _roads(meta, w, h)
	var water := _water(meta, w, h)
	var grids := road + water + _marsh(meta, w, h, water)
	print("grids %d x %d, %d ms" % [w, h, Time.get_ticks_msec() - t])
	var classes: Array = Terrain.info.classes
	lut.resize(256)
	lut.fill(Places.GRASS)
	for i in classes.size():
		lut[i + 1] = Places.PAVEMENT if classes[i] in HARD else (Places.GRAVEL if classes[i] in STONY else Places.GRASS)
	for f in DirAccess.get_files_at("res://data/tiles"):
		if f.begins_with("t_") and f.ends_with(".json"):
			var ij := f.get_basename().substr(2).split("_")
			keys.append(Vector2i(int(ij[0]), int(ij[1])))
	keys.sort()
	var id := WorkerThreadPool.add_group_task(_ground, keys.size(), 3)
	WorkerThreadPool.wait_for_group_task_completion(id)
	print("ground of %d tiles, %d ms" % [keys.size(), Time.get_ticks_msec() - t])
	var head := {"x0": meta.x0, "z0": meta.z0, "cell": CELL, "w": w, "h": h, "pubs": pubs, "bridges": _bridges(), "source": src}
	var gz := grids.compress(FileAccess.COMPRESSION_ZSTD)
	head.grids = gz.size()
	# the offsets are part of the head, whose own length does not depend on their values
	for k: Vector2i in keys:
		index[k] = Vector2i(0, packed[k].size())
	head.index = index
	var at := 8 + var_to_bytes(head).size() + gz.size()
	for k: Vector2i in keys:
		index[k] = Vector2i(at, packed[k].size())
		at += packed[k].size()
	var hb := var_to_bytes(head)
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_32(Places.MAGIC)
	f.store_32(hb.size())
	f.store_buffer(hb)
	f.store_buffer(gz)
	for k: Vector2i in keys:
		f.store_buffer(packed[k])
	f.close()
	print("SOUND PLACES baked: %d pubs, %d railway bridges, %d KB, %d ms" % [pubs.size(), head.bridges.size() / 2, at / 1024, Time.get_ticks_msec() - t])
	quit(0)


static func source_id() -> String:
	var c := HashingContext.new()
	c.start(HashingContext.HASH_MD5)
	for d in ["res://data/tiles", "res://data/terrain"]:
		var fs := DirAccess.get_files_at(d)
		fs.sort()
		for f in fs:
			if (f.ends_with(".json") and f != "terrain.json") or f.begins_with("l_"):
				c.update((f + FileAccess.get_md5(d + "/" + f)).to_utf8_buffer())
	c.update(FileAccess.get_md5("res://data/water_mask.png").to_utf8_buffer())
	return c.finish().hex_encode()


func _read_map() -> void:
	var seen := {}
	for f in DirAccess.get_files_at("res://data/tiles"):
		if not f.ends_with(".json") or f == "index.json":
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/" + f))
		if not (data is Array):
			continue
		for e: Dictionary in data:
			var t: Dictionary = e.t
			var hw: String = t.get("highway", "")
			var pub: bool = t.get("amenity", "") == "pub"
			var rail: bool = t.get("railway", "") == "rail"
			var pier: bool = t.get("man_made", "") == "pier"
			if not (pub or rail or pier or TileBuilder.ROAD.has(hw) or TileBuilder.FOOT.has(hw)):
				continue
			var p: PackedVector2Array = TileBuilder._pts(e.p)
			if p.is_empty():
				continue
			if pub:
				var m := Vector2.ZERO
				for q in p:
					m += q / p.size()
				var near := false
				for o in pubs:
					near = near or Vector2(o.x, o.z).distance_to(m) < 20.0
				if not near:
					pubs.append(Vector3(m.x, Terrain.height(m.x, m.y) + 2.0, m.y))
				continue
			var lo := p[0]
			var hi := p[0]
			for q in p:
				lo = lo.min(q)
				hi = hi.max(q)
			if pier:
				areas.append([p, Places.WOOD, lo, hi])
				continue
			if t.get("tunnel", "no") != "no" and t.get("tunnel", "") != "building_passage":
				continue
			var bridge: bool = t.get("bridge", "no") != "no"
			if rail:
				ways.append([p, 1.8, 0.0, Places.GRAVEL, 100 if bridge else 0, lo, hi, ""])
				if bridge and not t.has("service"):
					var y := 0.0
					if e.has("e") and (e.e as Array).size() == p.size():
						for v in e.e:
							y += float(v) * 0.1 / p.size()
					else:
						y = Terrain.height(p[0].x, p[0].y) + 5.0
					rails.append([p, y])
				continue
			var id := "%s %s %d" % [p[0], p[-1], p.size()]      # a way over a tile's edge may be in both files
			if seen.has(id):
				continue
			seen[id] = true
			var s: String = t.get("surface", "")
			var kind := Places.ASPHALT
			var half := 0.0
			var pave := 0.0
			var order := 0
			if TileBuilder.FOOT.has(hw):
				half = maxf(TileBuilder.FOOT[hw] * 0.5, 1.2)
				order = 1
				kind = Places.PAVEMENT if hw != "path" and hw != "bridleway" else Places.GRAVEL
			else:
				half = TileBuilder.road_width(t, bridge) * 0.5
				order = 3
				if hw == "track":
					kind = Places.GRAVEL
					order = 2
				elif hw == "pedestrian":
					kind = Places.PAVEMENT
				var sw: String = t.get("sidewalk", "")
				if hw in ["residential", "living_street", "tertiary", "secondary", "primary", "unclassified"] and sw != "no" and sw != "none" \
						and (hw == "residential" or hw == "living_street" or sw != ""):
					pave = half + 2.0
			if s in LOOSE: kind = Places.GRAVEL
			elif s in GRASSY: kind = Places.GRASS
			elif s in SETTS: kind = Places.COBBLE
			elif s in BLOCKS: kind = Places.BLOCK if TileBuilder.ROAD.has(hw) else Places.PAVEMENT
			elif s == "wood": kind = Places.WOOD
			elif s == "metal": kind = Places.METAL
			elif s != "": kind = Places.PAVEMENT if order == 1 else Places.ASPHALT
			ways.append([p, half, pave, kind, order + (100 if bridge else 0), lo, hi, hw])
	ways.sort_custom(func(a, b): return a[4] < b[4])


func _roads(meta: Dictionary, w: int, h: int) -> PackedByteArray:
	var v := PackedFloat32Array()
	v.resize(w * h)
	for l in ways:
		if not NOISE.has(l[7]):
			continue
		var top: float = NOISE[l[7]][0]
		var reach: float = NOISE[l[7]][1]
		var p: PackedVector2Array = l[0]
		for i in range(1, p.size()):
			var a := p[i - 1]
			var b := p[i]
			var lo := (a.min(b) - Vector2(meta.x0 + reach, meta.z0 + reach)) / CELL
			var hi := (a.max(b) - Vector2(meta.x0 - reach, meta.z0 - reach)) / CELL
			for z in range(maxi(0, int(lo.y)), mini(h - 1, int(hi.y)) + 1):
				for x in range(maxi(0, int(lo.x)), mini(w - 1, int(hi.x)) + 1):
					var c := Vector2(meta.x0 + (x + 0.5) * CELL, meta.z0 + (z + 0.5) * CELL)
					var d := c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b))
					# full for the first 15 m, so that the squares either side of a road do not halve it
					var s := top * clampf(1.0 - maxf(0.0, d - 15.0) / reach, 0.0, 1.0)
					if s > v[z * w + x]:
						v[z * w + x] = s
	return _bytes(v)


static func _bytes(v: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(v.size())
	for i in v.size():
		out[i] = roundi(clampf(v[i], 0.0, 1.0) * 255.0)
	return out


## Distance to the river and the sea, 510 m = 1.
func _water(meta: Dictionary, w: int, h: int) -> PackedByteArray:
	var img: Image = (load("res://data/water_mask.png") as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_R8)
	var px := img.get_data()
	var iw := img.get_width()
	var ih := img.get_height()
	var d := PackedFloat32Array()
	d.resize(iw * ih)
	d.fill(1e6)
	var seen := PackedByteArray()
	seen.resize(iw * ih)
	for k0 in iw * ih:
		if px[k0] < 128 or seen[k0] == 1:
			continue
		var sheet := PackedInt32Array([k0])
		seen[k0] = 1
		var i := 0
		while i < sheet.size():
			var k := sheet[i]
			i += 1
			var x := k % iw
			for q in [k - 1 if x > 0 else -1, k + 1 if x < iw - 1 else -1, k - iw, k + iw]:
				if q >= 0 and q < iw * ih and px[q] >= 128 and seen[q] == 0:
					seen[q] = 1
					sheet.append(q)
		if sheet.size() >= RIVER_MIN:
			for k in sheet:
				d[k] = 0.0
	for z in ih:
		for x in iw:
			var k := z * iw + x
			var m := d[k]
			if x > 0: m = minf(m, d[k - 1] + 1.0)
			if z > 0:
				m = minf(m, d[k - iw] + 1.0)
				if x > 0: m = minf(m, d[k - iw - 1] + 1.414)
				if x < iw - 1: m = minf(m, d[k - iw + 1] + 1.414)
			d[k] = m
	for z in range(ih - 1, -1, -1):
		for x in range(iw - 1, -1, -1):
			var k := z * iw + x
			var m := d[k]
			if x < iw - 1: m = minf(m, d[k + 1] + 1.0)
			if z < ih - 1:
				m = minf(m, d[k + iw] + 1.0)
				if x > 0: m = minf(m, d[k + iw - 1] + 1.414)
				if x < iw - 1: m = minf(m, d[k + iw + 1] + 1.414)
			d[k] = m
	var out := PackedFloat32Array()
	out.resize(w * h)
	for z in h:
		for x in w:
			var a := clampi(int((x + 0.5) * CELL / meta.w * iw), 0, iw - 1)
			var b := clampi(int((z + 0.5) * CELL / meta.h * ih), 0, ih - 1)
			out[z * w + x] = d[b * iw + a] * PIX / 510.0
	return _bytes(out)


## Open, low, wet ground: the share of marsh round a square, and of fields that lie low near the shore, less what is built.
func _marsh(meta: Dictionary, w: int, h: int, water: PackedByteArray) -> PackedByteArray:
	var names: Array = Terrain.info.classes
	var raw := PackedFloat32Array()
	raw.resize(w * h)
	var lands := {}
	for z in h:
		for x in w:
			var cx: float = meta.x0 + (x + 0.5) * CELL
			var cz: float = meta.z0 + (z + 0.5) * CELL
			var key := Vector2i(floori(cx / 1000.0), floori(cz / 1000.0))
			if not lands.has(key):
				lands[key] = Terrain.land(key.x, key.y)
			var l: PackedByteArray = lands[key]
			if l.is_empty():
				continue
			var low := clampf((9.0 - Terrain.height(cx, cz)) / 5.0, 0.0, 1.0)
			var near := clampf(1.6 - water[z * w + x] / 255.0, 0.0, 1.0)      # 1 within 300 m of the shore, 0.6 far off
			var s := 0.0
			for q in 16:
				var qx := clampi(int((cx - key.x * 1000.0 - 15.0 + 10.0 * (q % 4)) / SQ), 0, N - 1)
				var qz := clampi(int((cz - key.y * 1000.0 - 15.0 + 10.0 * (q / 4)) / SQ), 0, N - 1)
				var c := l[qz * N + qx]
				var n: String = names[c - 1] if c > 0 and c <= names.size() else ""
				if n in WET: s += 1.3
				elif n in BUILT: s -= 1.5
				elif n == "water": s += 0.4
				elif n in OPEN: s += low * near
				elif n == "": s += low * near * 0.5
			raw[z * w + x] = s / 16.0
	# the mean of the squares within 100 m or so, twice, so that it comes and goes over a few hundred metres
	for turn in 2:
		var out := raw.duplicate()
		for z in h:
			for x in w:
				var s := 0.0
				var n := 0
				for b in range(maxi(0, z - 2), mini(h, z + 3)):
					for a in range(maxi(0, x - 2), mini(w, x + 3)):
						s += raw[b * w + a]
						n += 1
				out[z * w + x] = s / n
		raw = out
	return _bytes(raw)


func _ground(n: int) -> void:
	var key: Vector2i = keys[n]
	var out := Terrain.land(key.x, key.y)
	var o := Vector2(key) * 1000.0
	if out.size() == N * N:
		for k in N * N:
			out[k] = lut[out[k]]
	else:
		out.resize(N * N)
		out.fill(Places.GRASS)
	for zone: Array in TileBuilder.PAVED_CENTRES:
		_line(out, zone[0] - o, zone[1] - o, zone[2], Places.PAVEMENT)
	for a in areas:
		if a[2].x > o.x + 1000.0 or a[2].y > o.y + 1000.0 or a[3].x < o.x or a[3].y < o.y:
			continue
		for z in range(maxi(0, int((a[2].y - o.y) / SQ)), mini(N - 1, int((a[3].y - o.y) / SQ)) + 1):
			for x in range(maxi(0, int((a[2].x - o.x) / SQ)), mini(N - 1, int((a[3].x - o.x) / SQ)) + 1):
				if Geometry2D.is_point_in_polygon(o + Vector2(x + 0.5, z + 0.5) * SQ, a[0]):
					out[z * N + x] = a[1]
	var mine := ways.filter(func(l): return not (l[5].x > o.x + 1020.0 or l[5].y > o.y + 1020.0 or l[6].x < o.x - 20.0 or l[6].y < o.y - 20.0))
	for turn in 2:
		for l in mine:
			var up: bool = l[4] >= 100
			# at ground level every pavement comes before any road, or it would lie over the mouth of a side street
			if turn == 0 and (l[2] == 0.0 or up):
				continue
			var p: PackedVector2Array = l[0]
			if turn == 0 or (up and l[2] > 0.0):
				for i in range(1, p.size()):
					_line(out, p[i - 1] - o, p[i] - o, l[2], Places.PAVEMENT)
			if turn == 1:
				for i in range(1, p.size()):
					_line(out, p[i - 1] - o, p[i] - o, l[1], l[3])
	var z := out.compress(FileAccess.COMPRESSION_ZSTD)
	lock.lock()
	packed[key] = z
	lock.unlock()


static func _line(out: PackedByteArray, a: Vector2, b: Vector2, r: float, kind: int) -> void:
	var lo := (a.min(b) - Vector2(r, r)) / SQ
	var hi := (a.max(b) + Vector2(r, r)) / SQ
	for z in range(maxi(0, int(lo.y)), mini(N - 1, int(hi.y)) + 1):
		for x in range(maxi(0, int(lo.x)), mini(N - 1, int(hi.x)) + 1):
			var c := Vector2(x + 0.5, z + 0.5) * SQ
			if c.distance_squared_to(Geometry2D.get_closest_point_to_segment(c, a, b)) <= r * r:
				out[z * N + x] = kind


## The railway bridges as end points: pieces that meet are joined, and of tracks side by side one is kept.
func _bridges() -> PackedVector3Array:
	var left := rails.duplicate()
	var chains: Array = []
	while not left.is_empty():
		var c: Array = left.pop_back()
		var p: PackedVector2Array = c[0]
		var y: float = c[1]
		var more := true
		while more:
			more = false
			for i in left.size():
				var q: PackedVector2Array = left[i][0].duplicate()
				if q[0].distance_to(p[0]) < 1.5 or q[-1].distance_to(p[-1]) < 1.5:
					q.reverse()
				if q[0].distance_to(p[-1]) < 1.5:
					p = p + q
				elif q[-1].distance_to(p[0]) < 1.5:
					p = q + p
				else:
					continue
				y = maxf(y, left[i][1])
				left.remove_at(i)
				more = true
				break
		chains.append([p, y, p[0].distance_to(p[-1])])
	chains.sort_custom(func(a, b): return a[2] > b[2])
	var kept: Array = []
	for c in chains:
		var m: Vector2 = c[0][c[0].size() / 2]      # on the line itself: a long viaduct bends
		var beside := false
		for k in kept:
			for i in range(1, k[0].size()):
				beside = beside or m.distance_to(Geometry2D.get_closest_point_to_segment(m, k[0][i - 1], k[0][i])) < 20.0
		if not beside:
			kept.append(c)
	var out := PackedVector3Array()
	for c in kept:
		out.append(Vector3(c[0][0].x, c[1], c[0][0].y))
		out.append(Vector3(c[0][-1].x, c[1], c[0][-1].y))
	return out
