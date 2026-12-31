extends SceneTree
## Loading: the slow sums and the models' triangles are kept in files, and what comes out of them is what the sums give.
##   godot --headless --path . --script res://tools/load_time_test.gd
const HouseKit = preload("res://scripts/house_kit.gd")
const LdBake = preload("res://tools/ld_bake.gd")
const TILES := ["-2_0", "-1_0"]      # the middle of Rochester and of Chatham, where the footways' floor is the most work
const ARRAYS := "res://scripts/mesh_arrays.gd"
var bad := 0

func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST load_time_%s %s %s" % [n, "PASS" if ok else "FAIL", d])

func build(k: String) -> Array:
	var ij := k.split("_")
	var at := Vector2i(int(ij[0]), int(ij[1]))
	var feats = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % k))
	FuelStations.before(feats, k)      # as the game does (main.gd _job)
	var r := TileBuilder.build(feats, k)
	Terrain._mutex.lock()
	var d = Terrain._drawn.get(at)
	Terrain._mutex.unlock()
	var bake = d.index.bake if d != null else null
	Terrain.forget(at.x, at.y)
	return [r, bake]

func _init() -> void:
	Terrain.setup()
	HouseKit.warm()
	var bakes = TileBuilder.TileBake
	bakes.keep = true
	for k: String in TILES:
		bakes.use = true
		var a := build(k)
		bakes.use = false
		var b := build(k)
		check("floor_kept_" + k, a[1] != null and a[1].data.has("floor") and a[1].misses == 0,
			"baked parts %s, misses %s" % [a[1].data.keys() if a[1] != null else [], a[1].misses if a[1] != null else -1])
		check("same_as_sums_" + k, LdBake.sum(a[0]) == LdBake.sum(b[0]))
	var has := ResourceLoader.exists(ARRAYS)
	check("arrays_script", has)
	if has:
		var ma = load(ARRAYS)
		for f: String in ma.FILES:
			var same: bool = ma.fresh(f)
			if same:
				var kept: Array = (load(ma.PATH % f) as Resource).get_meta("arrays")
				same = var_to_bytes(kept) == var_to_bytes(ma.read_all(f))
			check("arrays_" + f, same)
	print("TEST load_time ", "ALL PASS" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad > 0 else 0)