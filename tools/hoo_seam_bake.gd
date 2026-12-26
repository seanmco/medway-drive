extends SceneTree
## Writes scripts/lm_sv_hoo_seam.gd: which places beyond the edge of its own tile each piece of Knights Road asks for,
## and how high the ground is there once all four tiles are built.
##   godot --headless --path . --script res://tools/hoo_seam_bake.gd          (-- --check: compare only, exit 1 over 0.1 m)
const F = preload("res://scripts/lm_sv_hoo_fronts.gd")
const K = preload("res://scripts/lm_sv_hoo_knights.gd")
const S = preload("res://scripts/lm_sv_hoo_seam.gd")
const FILE := "res://scripts/lm_sv_hoo_seam.gd"


func _start() -> void:
	K._floors.clear()
	F._done.clear()
	F._ways.clear()
	F._drawn.clear()
	F._rh.fill(NAN)
	for key: String in F.KEYS:
		Terrain.forget(int(key.get_slice("_", 0)), int(key.get_slice("_", 1)))


func _build(key: String) -> void:
	var res: Dictionary = TileBuilder.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key)), key)
	F.tidy(key, res)


func _init() -> void:
	Terrain.setup()
	F._road_index()
	S.asked = {}
	for key: String in F.KEYS:
		_start()
		_build(key)
		for c: Callable in F.factories(key) + K.factories(key):
			var made = c.call()
			for n in (made if made is Array else [made]):
				(n as Node).free()
		print("  %s: %d places so far" % [key, S.asked.size()])
	var ask: Dictionary = S.asked
	S.asked = null
	_start()
	for key: String in F.KEYS:
		_build(key)
	var at := {}
	for c: Vector2i in ask:
		for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i.ONE]:
			at[c + d] = roundi(F.gy(Vector2(c + d)) * 100.0)
	var road := []
	for i in F._rh.size():
		road.append(roundi((F._rh[i] if not is_nan(F._rh[i]) else Terrain.ground(F.ROAD[i * 2], F.ROAD[i * 2 + 1])) * 100.0))
	var off := 0
	var worst := 0
	for i in range(0, S.H.size(), 3):
		var d: int = absi(S.H[i + 2] - int(at.get(Vector2i(S.H[i], S.H[i + 1]), 99999)))
		worst = maxi(worst, d)
		if d > 10: off += 1
	print("TEST hoo_seam %s: %d places, %d kept, %d off by more than 0.1 m, worst %d cm" % ["PASS" if S.H.size() == at.size() * 3 and off == 0 and S.ROAD_H.size() == road.size() else "FAIL", at.size(), S.H.size() / 3, off, worst])
	if "--check" in OS.get_cmdline_user_args():
		quit(0 if S.H.size() == at.size() * 3 and off == 0 else 1)
		return
	var keys := at.keys()
	keys.sort()
	var nums := []
	for c: Vector2i in keys:
		nums.append_array([c.x, c.y, at[c]])
	var txt := FileAccess.get_file_as_string(FILE)
	txt = _put(txt, "const H: Array[int] = [\n", nums, 30)
	txt = _put(txt, "const ROAD_H: Array[int] = [\n", road, 30)
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_string(txt)
	f.close()
	print("written: %d places, %d road points" % [at.size(), road.size()])
	quit()


func _put(txt: String, head: String, nums: Array, wide: int) -> String:
	var a := txt.find(head) + head.length()
	var b := txt.find("]", a)
	var out := ""
	for i in range(0, nums.size(), wide):
		out += "\t" + ", ".join(nums.slice(i, i + wide).map(func(x): return str(x))) + ",\n"
	return txt.substr(0, a) + out + txt.substr(b)
