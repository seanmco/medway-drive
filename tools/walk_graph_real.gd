extends SceneTree
## Builds the walking graph of real tiles (TileBuilder.build on the tile data, then WalkGraph) and prints the
## stats: Chatham, Rochester, Gillingham and Strood town centres by default, or the tile keys given; with
## tile -1_0 it also runs 120 walkers round Chatham High Street for 600 frames and times them.
##   godot --headless --path . --fixed-fps 60 --script res://tools/walk_graph_real.gd [-- 0_-1 -2_0 ...]

const WalkGraph = preload("res://scripts/walk_graph.gd")
const Pedestrians = preload("res://scripts/pedestrians.gd")


func _initialize() -> void:
	_run()


func _run() -> void:
	var keys: Array = OS.get_cmdline_user_args()
	if keys.is_empty():
		keys = ["0_0", "-1_0", "-2_0", "1_0", "-2_-1"]
	var fails := 0
	for key in keys:
		var path := "res://data/tiles/t_%s.json" % key
		if not FileAccess.file_exists(path):
			print("tile %s: no data" % key)
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		var t0 := Time.get_ticks_msec()
		var res := TileBuilder.build(data if data is Array else [], key)
		var t1 := Time.get_ticks_msec()
		var g = WalkGraph.new().build(res, data if data is Array else [], key)
		var s: Dictionary = g.stats()
		var on_road := 0
		for i in g.size():
			if g.on_carriageway(Vector2(g.pos[i].x, g.pos[i].z), 0.2):
				on_road += 1
		var spawnable := 0
		for w in g.weight:
			if w > 0.0:
				spawnable += 1
		var ok: bool = int(s.nodes) > 50 and on_road == 0 and float(s.biggest) > 0.4 * float(s.nodes)
		if not ok:
			fails += 1
		print("TEST walk_graph_real %s %s tile build %d ms, graph %.1f ms: %d nodes (%d spawnable), %d links, %d crossings (%d marked), %d components, biggest %d, %d on a carriageway" % [
			key, "PASS" if ok else "FAIL", t1 - t0, s.ms, s.nodes, spawnable, s.links, s.crossings, s.marked, s.components, s.biggest, on_road])
		if key == "-1_0":
			chatham = g
	if chatham != null:
		fails += await _crowd(chatham)
	print("TEST walk_graph_real %s" % ("PASS" if fails == 0 else "FAIL"))
	quit(0 if fails == 0 else 1)


var chatham: RefCounted = null


## 120 walkers around Chatham High Street on the real graph for 600 frames.
func _crowd(g: RefCounted) -> int:
	var game := Node3D.new()
	root.add_child(game)
	var peds := Pedestrians.new()
	game.add_child(peds)
	peds.setup(game)
	peds.add_tile("-1_0", g)
	var c := Vector3(-139.0, 0.0, 774.0)
	var n: int = g.nearest(Vector3(c.x, 0, c.z), 200.0)
	if n < 0:
		n = 0
	c.y = (g.pos[n] as Vector3).y
	peds.focus_override = c
	peds.target_override = 120
	for k in 120:
		await process_frame
	peds.reset_stats()
	for k in 600:
		await process_frame
	var ok: bool = peds.walker_count() >= 100 and peds.avg_us() < 2000.0
	print("TEST chatham_crowd %s %d walkers, tick avg %.3f ms worst %.3f ms, %s" % ["PASS" if ok else "FAIL", peds.walker_count(), peds.avg_us() / 1000.0, peds.worst_us / 1000.0, peds.state_counts()])
	game.queue_free()
	return 0 if ok else 1
