extends RefCounted
## The part of walker_jump_test.gd about real crossings: five made-up ones (every kind) on a street grid, with cars that
## ask pedestrians.gd must_give_way() as the traffic is meant to. Called from there.
const WalkGraph = preload("res://scripts/walk_graph.gd")
const Pedestrians = preload("res://scripts/pedestrians.gd")
const Ragdoll = preload("res://scripts/ragdoll.gd")
const Layers = preload("res://scripts/layers.gd")

const LIST := [{"p": [250.0, 402.0], "kind": "zebra"}, {"p": [350.0, 398.0], "kind": "signals"}, {"p": [550.0, 401.0], "kind": "island"},
	{"p": [450.0, 300.0], "kind": "plain"}, {"p": Vector2(301.0, 550.0), "kind": "zebra"},
	# ... and three that must be left out without harm
	{"p": [450.0, 450.0], "kind": "zebra"}, {"p": [450.0], "kind": "zebra"}, {"p": [250.0, 300.0], "kind": "ferry"}]


class FakeGame extends Node3D:
	var cam: Camera3D
	var ragdolls: Node3D
	var player = null
	var car = null


class FakePlayer extends Node3D:
	var active := true


class FakeCar extends Node3D:
	var velocity := Vector3.ZERO
	var half_len := 2.2
	var half_w := 0.9
	var speed := 0.0
	var fwd := Vector2.RIGHT
	var held := 0.0


var bad := 0


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST walker_jump_crossings_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func _tile() -> Dictionary:
	var segs := PackedFloat32Array()
	var roads: Array = []
	for row in 7:
		var z := 100.0 + row * 100.0
		roads.append(["Row %d" % row, "", "primary" if row == 3 else "residential", 10.0 if row == 3 else 7.0, 0, 2, false])
		for b in 6:
			segs.append_array(PackedFloat32Array([100.0 + b * 100.0, z, 200.0 + b * 100.0, z, roads.size() - 1, 0.0, 0.0]))
	for col in 7:
		var x := 100.0 + col * 100.0
		roads.append(["Col %d" % col, "", "residential", 7.0, 0, 2, false])
		for b in 6:
			segs.append_array(PackedFloat32Array([x, 100.0 + b * 100.0, x, 200.0 + b * 100.0, roads.size() - 1, 0.0, 0.0]))
	return {"segs": segs, "roads": roads}


func run(tree: SceneTree) -> int:
	var g = WalkGraph.new()
	if not g.has_method("set_crossings"):
		check("can_be_added", false, "walk_graph.gd takes no list of crossings")
		return bad
	var took: int = g.set_crossings(LIST)
	g.build(_tile(), [], "0_0")
	g.set_crossings([])
	var kinds := []
	for x in g.crossings: kinds.append(x["kind"])
	check("can_be_added", took == 6 and kinds == [0, 1, 2, 3, 0] and g.crossings_lost == 1, "%d entries understood, kinds %s, %d with no road near" % [took, kinds, g.crossings_lost])
	var s: Dictionary = g.stats()
	check("graph_whole", s.biggest >= 0.9 * s.nodes, "%s" % s)
	var game := FakeGame.new()
	tree.root.add_child(game)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(3000, 1, 3000)
	body.add_child(cs)
	body.position = Vector3(400, -0.5, 400)
	game.add_child(body)
	game.cam = Camera3D.new()
	game.add_child(game.cam)
	game.cam.position = Vector3(400, 30, 470)
	game.cam.look_at(Vector3(400, 0, 400))
	game.ragdolls = Ragdoll.new()
	game.add_child(game.ragdolls)
	game.ragdolls.setup(game)
	var peds = Pedestrians.new()
	game.add_child(peds)
	peds.setup(game)
	peds._rng.seed = 7
	peds.add_tile("0_0", g)
	peds.focus_override = Vector3(400, 0, 400)
	peds.target_override = 0
	for i in 5: await tree.process_frame
	# nobody about: the traffic goes on
	check("free_road", peds.must_give_way(Vector3(225, 0.6, 398.25), Vector2.RIGHT, 40.0, 10.0) == INF)
	# the player on foot waits at the zebra
	game.player = FakePlayer.new()
	game.add_child(game.player)
	game.player.position = Vector3(250.0, 0.0, 394.2)
	for i in 10: await tree.process_frame
	var d: float = peds.must_give_way(Vector3(225, 0.6, 398.25), Vector2.RIGHT, 40.0, 10.0)
	var dback: float = peds.must_give_way(Vector3(275, 0.6, 398.25), Vector2.RIGHT, 40.0, 10.0)
	var dside: float = peds.must_give_way(Vector3(250, 0.6, 380.0), Vector2.DOWN, 40.0, 10.0)
	check("stops_for_the_player", absf(d - 21.5) < 0.6 and dback == INF and dside == INF, "line %.1f m ahead; past it %.1f; across %.1f" % [d, dback, dside])
	game.player.active = false
	peds.target_override = 150
	var cars: Array = []
	for k in 8:
		var c := FakeCar.new()
		game.add_child(c)
		var right := k % 2 == 0
		c.fwd = Vector2.RIGHT if right else Vector2.LEFT
		c.position = Vector3(110.0 + k * 70.0, 0.6, 398.25 if right else 401.75)
		c.speed = 12.0
		cars.append(c)
	peds.cars_provider = func() -> Array: return cars
	var knocks := [0]
	peds.knocked.connect(func(_i: int, by_car: bool, _s: float) -> void: knocks[0] += 1 if by_car else 0)
	var real := {0: 0, 1: 0, 2: 0, 3: 0}
	var other := 0
	var close := 0
	var early := 0
	var ran := 0
	var stops := 0
	var longest := 0.0
	var st := PackedByteArray()
	st.resize(Pedestrians.MAX_WALKERS)
	for i in 300: await tree.process_frame
	peds.reset_stats()
	for f in 60 * 300:
		for c: FakeCar in cars:
			# as a driver would: 3 m/s2 for the line, harder if need be, 2.8 m behind the car in front
			var line: float = peds.must_give_way(c.position, c.fwd, 45.0, c.speed) - c.half_len
			var ahead := INF
			for o: FakeCar in cars:
				if o != c and o.fwd == c.fwd:
					var a := fposmod((o.position.x - c.position.x) * c.fwd.x, 640.0)
					ahead = minf(ahead, a - 4.4 - 2.8)
			var room := maxf(minf(line, ahead), 0.0)
			var v := minf(12.0, sqrt(2.0 * 3.0 * room)) if room > 0.3 else 0.0
			var was := c.speed
			c.speed = move_toward(c.speed, v, (2.0 if v > c.speed else 7.0) / 60.0)
			if was > 0.0 and c.speed == 0.0 and line < 1.0: stops += 1
			c.held = c.held + 1.0 / 60.0 if c.speed < 0.2 else 0.0
			longest = maxf(longest, c.held)
			var x0 := c.position.x
			c.velocity = Vector3(c.fwd.x * c.speed, 0, 0)
			c.position.x = 80.0 + fposmod(c.position.x + c.velocity.x / 60.0 - 80.0, 640.0)
			var i1 := -1
			for i in g.crossings.size():
				if g.crossings[i]["kind"] == 1: i1 = i
			var front := c.position.x + c.fwd.x * c.half_len
			if (x0 + c.fwd.x * c.half_len - 350.0) * (front - 350.0) < 0.0 and absf(c.position.x - x0) < 5.0 and peds.crossing_lights(0, i1)["people"]: ran += 1
		await tree.process_frame
		for i in Pedestrians.MAX_WALKERS:
			var n: int = peds._state[i]
			if n == 3 and st[i] == 2 or (n == 3 and st[i] == 1):
				var fl: int = peds._flag[i]
				var main: bool = absf(peds._pos[i].z - 400.0) < 9.0 and absf(peds._dir[i].y) > 0.7
				if peds._xi[i] >= 0:
					var kind: int = g.crossings[peds._xi[i] & 4095]["kind"]
					real[kind] += 1
					if kind == 1 and not peds.crossing_lights(0, peds._xi[i] & 4095)["people"]: early += 1
				elif main:
					other += 1
				if not (fl & 1): early += 1
				if main:
					for c: FakeCar in cars:
						var a: float = (peds._pos[i].x - c.position.x) * c.fwd.x - c.half_len
						if a > 0.0 and c.speed > 3.0 and a / c.speed < 2.0: close += 1
			st[i] = n
	var over_main: int = real[0] + real[1] + real[2]
	print("crossings: 5 min, 150 people, 8 cars: started on zebras %d, signals %d, island halves %d, plain %d; over the main road elsewhere %d; cars stopped %d times, longest %.0f s; ragdolls by cars %d; tick avg %.3f ms, worst %.3f" % [
		real[0], real[1], real[2], real[3], other, stops, longest, knocks[0], peds.avg_us() / 1000.0, peds.worst_us / 1000.0])
	check("all_used", real[0] > 5 and real[1] > 5 and real[2] > 5 and real[3] > 2, "%s" % real)
	check("preferred", over_main > 2 * other, "%d on the real ones of the main road, %d elsewhere along it" % [over_main, other])
	check("wait_for_the_man", early == 0, "%d without a green man or a road link" % early)
	check("cars_stop", stops > 10 and longest < 40.0, "%d stops, the longest %.0f s" % [stops, longest])
	check("nobody_runs_the_red", ran == 0, "%d cars over the line at a green man" % ran)
	check("real_gap", close == 0 and knocks[0] == 0, "%d stepped out with a car within 2 s, %d hit" % [close, knocks[0]])
	peds.remove_tile("0_0")
	check("forgotten_with_the_square", peds._xsig.size() + peds._xon.size() + peds._xwait.size() == 0 and peds.must_give_way(Vector3(225, 0.6, 398.25), Vector2.RIGHT, 40.0, 10.0) == INF)
	game.queue_free()
	return bad