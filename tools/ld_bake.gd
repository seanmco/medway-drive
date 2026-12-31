extends SceneTree
## Works out data/terrain/b_<i>_<j>.bin for scripts/tile_bake.gd. Run it after every change to the map data, tile_builder.gd,
## terrain.gd or tile_bake.gd, before a release:
##   godot --headless --path . --script res://tools/ld_bake.gd -- [bake|check|size] [tiles...]   (no tiles: all)
## bake: builds each tile and writes its file, then builds it again from the file and compares every part; a tile that does
## not come out the same loses its file. --part=n/m: only every m-th tile from the n-th (0 to m - 1), so that m processes can
## share the work; --jobs=k: so many tiles at a time in each. It also makes assets/models/*_arrays.res (scripts/mesh_arrays.gd). check: only the stamps and the inputs (no build): exits 1 if any file is old.
const HouseKit = preload("res://scripts/house_kit.gd")
const MeshArrays = preload("res://scripts/mesh_arrays.gd")
var keys := []
var lock := Mutex.new()
var sums := {}
var bad := PackedStringArray()
var bytes := 0
var parts := {}
var left := 0
var done := 0
var jobs := 6

func _init() -> void:
	Terrain.setup()
	var a := OS.get_cmdline_user_args()
	var what: String = a[0] if a.size() > 0 else "check"
	for k in a.slice(1):
		if not k.begins_with("--"): keys.append(k)
	if keys.is_empty():
		for f in DirAccess.get_files_at("res://data/tiles"):
			if f.begins_with("t_") and f.ends_with(".json"): keys.append(f.get_basename().substr(2))
	var t := Time.get_ticks_msec()
	var bakes = TileBuilder.TileBake
	if what == "check":
		for f: String in MeshArrays.FILES:
			if not MeshArrays.fresh(f): bad.append(f + "_arrays.res")
		for k: String in keys:
			var p := _path(k)
			if not FileAccess.file_exists(p):
				left += 1
			else:
				var d: Dictionary = bakes.unpack(FileAccess.get_file_as_bytes(p))
				if not bakes.fits(d) or d.get("files", "") != source(k):
					bad.append(k)
		print("BAKE check: ", keys.size(), " tiles, ", left, " without a file, ", bad.size(), " OLD ", bad)
		quit(1 if bad.size() > 0 else 0)
		return
	var first := true
	for s in a: first = first and (not s.begins_with("--part=") or s.begins_with("--part=0/"))
	for f: String in MeshArrays.FILES if first else []:      # (the models' triangles: a moment's work, and one process does it)
		if not MeshArrays.fresh(f) and not MeshArrays.make(f): bad.append(f + "_arrays.res")
	HouseKit.warm()      # (as in the game: the houses are solid, too)
	bakes.keep = true
	bakes.use = true
	# (what an earlier run finished stays; the big tiles first, a few dozen at a time)
	var todo := []
	for k: String in keys:
		var d: Dictionary = bakes.unpack(FileAccess.get_file_as_bytes(_path(k))) if FileAccess.file_exists(_path(k)) else {}
		if "--again" in a or not bakes.fits(d) or d.get("files", "") != source(k):
			todo.append(k)
	# (the shares are cut from ALL the tiles by size and name, not from what is left, so that no two processes take the same one)
	var order := func(x, y): return _size(x) > _size(y) or (_size(x) == _size(y) and x < y)
	todo.sort_custom(order)
	for s in a:
		if s.begins_with("--jobs="): jobs = maxi(1, int(s.substr(7)))
		if s.begins_with("--part="):
			var nm := s.substr(7).split("/")
			if nm.size() != 2 or int(nm[1]) < 1 or int(nm[0]) < 0 or int(nm[0]) >= int(nm[1]):
				push_error("--part=n/m, n from 0 to m - 1")
				quit(2)
				return
			var all := keys.duplicate()
			all.sort_custom(order)
			todo = todo.filter(func(x): return all.find(x) % int(nm[1]) == int(nm[0]))
	print("BAKE to do ", todo.size(), " of ", keys.size())
	for from in range(0, todo.size(), 36):
		keys = todo.slice(from, from + 36)
		bakes.recording = true
		_all(_make)
		bakes.recording = false
		_all(_prove)
		bakes.trial.clear()
		done += keys.size()
		print("BAKE done ", done, " ", bytes / 1024, " KB ", (Time.get_ticks_msec() - t) / 1000, " s bad ", bad.size())
	keys = todo
	print("BAKE ", keys.size(), " tiles, ", bytes / 1024, " KB, ", left, " with nothing to keep, ", bad.size(), " BAD ", bad, " in ", (Time.get_ticks_msec() - t) / 1000, " s")
	print("BAKE parts KB (packed one by one) ", parts)
	quit(1 if bad.size() > 0 else 0)

func _all(what: Callable) -> void:
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(what, keys.size(), jobs, true))

static func _path(k: String) -> String:
	return "res://data/terrain/b_%s.bin" % k

static func _size(k: String) -> int:
	var f := FileAccess.open("res://data/tiles/t_%s.json" % k, FileAccess.READ)
	return f.get_length() if f != null else 0

## md5 of every data file a tile's build reads: its own, those of the eight round it, and the terrain of all nine.
static func source(k: String) -> String:
	var ij := k.split("_")
	var s := FileAccess.get_md5("res://data/terrain/lanes_%s.bin" % k) + FileAccess.get_md5("res://data/terrain/terrain.json")
	for di in range(-1, 2):
		for dj in range(-1, 2):
			var q := "%d_%d" % [int(ij[0]) + di, int(ij[1]) + dj]
			for p: String in ["res://data/tiles/t_%s.json", "res://data/terrain/h_%s.bin", "res://data/terrain/l_%s.bin"]:
				s += FileAccess.get_md5(p % q) if FileAccess.file_exists(p % q) else "-"
	if not FuelStations.here(k).is_empty(): s += FileAccess.get_md5("res://data/fuel_stations.json")
	return s.md5_text()

static func plain(v):
	if v is Image: return [v.get_width(), v.get_height(), v.get_format(), v.get_data()]
	if v is Array: return v.map(func(x): return plain(x))
	if v is Dictionary:
		var o := []
		for k in v: o.append([plain(k), plain(v[k])])
		return o
	if v is Mesh:
		var o := []
		for s in v.get_surface_count(): o.append(plain(v.surface_get_arrays(s)))
		return o
	if v is Object:
		var o := []
		for p in v.get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name != "bake": o.append([p.name, plain(v.get(p.name))])
		return o
	return v

static func sum(r: Dictionary) -> String:
	var c := HashingContext.new()
	c.start(HashingContext.HASH_MD5)
	for k in r:
		if k != "build_ms": c.update(var_to_bytes([k, plain(r[k])]))
	return c.finish().hex_encode()

func _build(k: String) -> Dictionary:
	var feats = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % k))
	FuelStations.before(feats, k)      # as the game does (main.gd _job)
	return TileBuilder.build(feats if feats is Array else [], k)

static func _at(k: String) -> Vector2i:
	var ij := k.split("_")
	return Vector2i(int(ij[0]), int(ij[1]))

static func _forget(k: String) -> void:
	Terrain.forget(_at(k).x, _at(k).y)

func _made(k: String):
	var ij := k.split("_")
	Terrain._mutex.lock()
	var d = Terrain._drawn.get(Vector2i(int(ij[0]), int(ij[1])))
	Terrain._mutex.unlock()
	return d.index.bake if d != null else null

func _make(n: int) -> void:
	var k: String = keys[n]
	if FileAccess.file_exists(_path(k)): DirAccess.remove_absolute(ProjectSettings.globalize_path(_path(k)))
	var s := sum(_build(k))
	var m = _made(k)
	var b := PackedByteArray()
	if m != null:
		m.made()
		m.data["files"] = source(k)
		b = m.pack(m.data)
	_forget(k)
	lock.lock()
	if m != null: TileBuilder.TileBake.trial[_at(k)] = b
	sums[k] = s
	bytes += b.size()
	if m == null: left += 1
	else:
		for q in m.data:
			parts[q] = snappedf(parts.get(q, 0.0) + var_to_bytes(m.data[q]).compress(FileAccess.COMPRESSION_ZSTD).size() / 1024.0, 0.1)
		var c: PackedByteArray = m.strip
		parts["stations"] = parts.get("stations", 0) + c.size()
		parts["asked"] = parts.get("asked", 0) + c.count(255)
		parts["full"] = parts.get("full", 0) + c.count(1)
		parts["none"] = parts.get("none", 0) + c.count(0)
		parts["edges"] = parts.get("edges", 0) + m.edge_at
		for q: int in m.edge:
			while q > 0:
				parts["edges made"] = parts.get("edges made", 0) + (q & 1)
				q >>= 1
	lock.unlock()

func _prove(n: int) -> void:
	var k: String = keys[n]
	if not TileBuilder.TileBake.trial.has(_at(k)): return
	var s := sum(_build(k))
	var m = _made(k)
	_forget(k)
	lock.lock()
	if s != sums[k] or m == null or m.misses > 0 or m.strip_at != m.strip.size() or m.strip_y_at != m.strip_y.size() or m.edge_at > m.edge.size() * 8:
		bad.append("%s same=%s misses=%s" % [k, s == sums[k], m.misses if m != null else -1])
	if s == sums[k]:
		var f := FileAccess.open(_path(k), FileAccess.WRITE)
		f.store_buffer(TileBuilder.TileBake.trial[_at(k)])
		f.close()
	lock.unlock()