extends SceneTree
## Bridge approaches: for every car road the bridge pass raises, the steepest climb over any 15 m stretch
## before and after the pass. Lists those now over 8.5 % that were not that steep before.
## godot --headless --path . --script res://tools/grade_check.gd [-- key key ...]
const WIN := 15.0
const LIMIT := 0.085

func _steepest(p: PackedVector2Array, h: PackedFloat32Array) -> Array:
	var ch := PackedFloat32Array()
	ch.resize(p.size())
	for i in range(1, p.size()):
		ch[i] = ch[i - 1] + p[i].distance_to(p[i - 1])
	var worst := 0.0
	var at := 0
	var j := 0
	for i in p.size():
		while j < p.size() - 1 and ch[j] - ch[i] < WIN:
			j += 1
		var d := ch[j] - ch[i]
		if d < WIN * 0.66:
			break
		var g := absf(h[j] - h[i]) / d
		if g > worst:
			worst = g
			at = i
	return [worst, at]


func _init() -> void:
	Terrain.setup()
	var keys: Array = Array(OS.get_cmdline_user_args())
	if keys.is_empty():
		for f in DirAccess.get_files_at("res://data/tiles"):
			if f.begins_with("t_") and f.ends_with(".json"):
				keys.append(f.substr(2, f.length() - 7))
	var bad := 0
	var changed := 0
	for key in keys:
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
		if not data is Array:
			continue
		var bx := TileBuilder._bx_solve(key, data)
		var fix: Dictionary = bx["fix"]
		for fi in fix:
			var f: Dictionary = data[fi]
			var t: Dictionary = f.get("t", {})
			if not t.has("highway"):
				continue
			var raw: Array = f.p
			var n := raw.size() / 2
			var p := PackedVector2Array()
			var b := PackedFloat32Array()
			var e: Array = f.get("e", [])
			for i in n:
				var q := Vector2(raw[i * 2] * 0.1, raw[i * 2 + 1] * 0.1)
				p.append(q)
				b.append(float(e[i]) * 0.1 if e.size() == n else Terrain.height(q.x, q.y))
			TileBuilder.ease_grade(p, b)
			var h: PackedFloat32Array = fix[fi]
			changed += 1
			var now := _steepest(p, h)
			var was := _steepest(p, b)
			if now[0] > LIMIT and now[0] > was[0] + 0.01:
				bad += 1
				var q: Vector2 = p[now[1]]
				print("GRADE %s %s (%s) at %.0f,%.0f: %.1f%% was %.1f%%" % [key, t.get("name", "?"), t.highway, q.x, q.y, now[0] * 100.0, was[0] * 100.0])
	print("GRADE done: %d raised roads, %d steeper than %.1f%% because of the pass" % [changed, bad, LIMIT * 100.0])
	quit(0)
