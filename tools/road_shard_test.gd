extends SceneTree
## Road shards: builds map tiles and counts embankment grass, verge, retaining-wall and abutment triangles
## that stand on or poke up through another road's carriageway (inside its lanes, 0.08 to 3 m above its
## surface). Before the 2.0.0 fix these showed as jagged grass and white wall slabs on New Road and Railway
## Street (Chatham) and at many other junctions beside raised or sunken roads.
## godot --headless --path . --script res://tools/road_shard_test.gd [-- key key ...]   (default: -1_0 0_0 0_1)
## Prints "TEST road_shard PASS/FAIL (n failed)"; with --list, every shard's position.

const MARGIN := 0.5   # how far inside a carriageway edge a piece must reach to count


func _lane_hit(segs: PackedFloat32Array, roads: Array, grid: Dictionary, q: Vector2, y: float) -> bool:
	var cell = grid.get(Vector2i(floori(q.x / 20.0), floori(q.y / 20.0)))
	if cell == null:
		return false
	for si in cell:
		var o: int = si * TileBuilder.SEG
		var a := Vector2(segs[o], segs[o + 1])
		var b := Vector2(segs[o + 2], segs[o + 3])
		var ri := int(segs[o + 4])
		var half: float = float(roads[ri][3]) * 0.5 - MARGIN
		if half <= 0.3:
			continue
		var d := b - a
		var l2 := d.length_squared()
		var t := 0.0 if l2 < 1e-6 else clampf((q - a).dot(d) / l2, 0.0, 1.0)
		if q.distance_to(a + d * t) > half:
			continue
		var h := lerpf(segs[o + 5], segs[o + 6], t)
		if y > h + 0.08 and y < h + 3.0:
			last_hit = "%s (%s) lane %.2f" % [roads[ri][0], roads[ri][2], h]
			return true
	return false

var last_hit := ""


func _count(key: String, verbose: bool) -> Array:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
	if not data is Array:
		return [-1, -1]
	var t0 := Time.get_ticks_msec()
	var t := TileBuilder.build(data, key)
	if verbose:
		print("  build %s: %d ms in all" % [key, Time.get_ticks_msec() - t0])
		print("  build %s: finish %s ms, %d earth and %d structure triangles" % [key, t["build_ms"].get("finish", "?"),
			(t["earth"][0] as PackedVector3Array).size() / 3, (t["conc"][0] as PackedVector3Array).size() / 3])
	var segs: PackedFloat32Array = t["segs"]
	var roads: Array = t["roads"]
	# own 20 m grid over the lane segments
	var grid := {}
	for o in range(0, segs.size(), TileBuilder.SEG):
		var r := float(roads[int(segs[o + 4])][3]) * 0.5
		for gx in range(floori((minf(segs[o], segs[o + 2]) - r) / 20.0), floori((maxf(segs[o], segs[o + 2]) + r) / 20.0) + 1):
			for gz in range(floori((minf(segs[o + 1], segs[o + 3]) - r) / 20.0), floori((maxf(segs[o + 1], segs[o + 3]) + r) / 20.0) + 1):
				var k := Vector2i(gx, gz)
				if not grid.has(k):
					grid[k] = PackedInt32Array()
				grid[k].append(o / TileBuilder.SEG)
	var out := [0, 0]
	var names := ["earth", "conc"]
	for which in 2:
		var v: PackedVector3Array = t[names[which]][0]
		for i in range(0, v.size(), 3):
			var a := v[i]
			var b := v[i + 1]
			var c := v[i + 2]
			# a face standing on the road: its centre or a point a third of the way to any corner in a lane
			var hit := false
			for w in [Vector3(0.34, 0.33, 0.33), Vector3(0.6, 0.2, 0.2), Vector3(0.2, 0.6, 0.2), Vector3(0.2, 0.2, 0.6)]:
				var p: Vector3 = a * w.x + b * w.y + c * w.z
				if _lane_hit(segs, roads, grid, Vector2(p.x, p.z), p.y):
					hit = true
					break
			if hit:
				out[which] += 1
				if verbose:
					var m := (a + b + c) / 3.0
					print("  shard %s %s at %.1f, %.1f, %.1f  y %.2f..%.2f on %s" % [key, names[which], m.x, m.y, m.z,
						minf(a.y, minf(b.y, c.y)), maxf(a.y, maxf(b.y, c.y)), last_hit])
	return out


func _init() -> void:
	Terrain.setup()
	var args := Array(OS.get_cmdline_user_args())
	var verbose := "--list" in args
	args.erase("--list")
	var keys: Array = args if not args.is_empty() else ["-1_0", "0_0", "0_1"]
	var failed := 0
	for key in keys:
		var r := _count(key, verbose)
		print("ROADSHARD tile %s: %d grass, %d wall triangles on another road's carriageway" % [key, r[0], r[1]])
		if r[0] != 0 or r[1] != 0:
			failed += 1
	print("TEST road_shard %s (%d failed)" % ["PASS" if failed == 0 else "FAIL", failed])
	quit(1 if failed else 0)
