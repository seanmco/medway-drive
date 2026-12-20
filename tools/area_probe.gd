extends SceneTree
## Lists the roads around a point: map height, height after the bridge pass, ground height, per point.
## godot --headless --path . --script res://tools/area_probe.gd -- key x z radius
func _init() -> void:
	Terrain.setup()
	var a := OS.get_cmdline_user_args()
	var key: String = a[0]
	var c := Vector2(float(a[1]), float(a[2]))
	var rad := float(a[3])
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
	var bx := TileBuilder._bx_solve(key, data)
	var fix: Dictionary = bx["fix"]
	for fi in data.size():
		var f: Dictionary = data[fi]
		var t: Dictionary = f.get("t", {})
		if not (t.has("highway") or t.has("railway")):
			continue
		var raw: Array = f.p
		var n := raw.size() / 2
		var e: Array = f.get("e", [])
		var near := false
		for i in n:
			if Vector2(raw[i * 2] * 0.1, raw[i * 2 + 1] * 0.1).distance_to(c) < rad:
				near = true
		if not near:
			continue
		var line := "%d %s [%s%s%s%s] %s:" % [fi, t.get("name", "-"), t.get("highway", t.get("railway", "")), " BR" if t.get("bridge", "no") != "no" else "", " L" + str(t.get("layer")) if t.has("layer") else "", " FIX" if fix.has(fi) else "", ""]
		for i in n:
			var q := Vector2(raw[i * 2] * 0.1, raw[i * 2 + 1] * 0.1)
			var mh := float(e[i]) * 0.1 if e.size() == n else -99.0
			var fh: float = fix[fi][i] if fix.has(fi) else mh
			line += " (%.0f,%.0f m%.1f f%.1f g%.1f)" % [q.x, q.y, mh, fh, Terrain.height(q.x, q.y)]
		print(line)
	quit(0)
