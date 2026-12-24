extends SceneTree
## Headless test of the 1.7.0 / 1.8.0 crowd systems, without the full game:
##  1. walk_graph: a walking graph built on a synthetic street grid (7 x 7 residential streets 100 m apart,
##     a 10 m main road, a mapped footway crossing a street at a zebra) is connected, keeps off the
##     carriageways and has crossings.
##  2. pedestrians: 120 walkers for 600 frames with a car driving through; reports the average and worst
##     tick time (must average under 2 ms) and that people wait at and use crossings.
##  3. a car at speed hits a walker: they become a ragdoll, which later gets up or is cleared.
##  4. ragdoll impulse test: a pushed ragdoll flies, lands, settles (frozen) and reports where to stand up.
##  5. melee_brawl: two against two (rival crews) fight to the end with fists.
##   godot --headless --path . --fixed-fps 60 --script res://tools/crowd_test.gd

const WalkGraph = preload("res://scripts/walk_graph.gd")
const Pedestrians = preload("res://scripts/pedestrians.gd")
const Ragdoll = preload("res://scripts/ragdoll.gd")
const Melee = preload("res://scripts/melee.gd")
const Layers = preload("res://scripts/layers.gd")
const Figure = preload("res://scripts/figure.gd")


class FakeGame extends Node3D:
	var cam: Camera3D
	var ragdolls: Node3D
	var pedestrians: Node3D
	var melee: Node
	var player = null
	var car = null
	var traffic = null
	var daynight = null


class FakeCar extends Node3D:
	var velocity := Vector3.ZERO
	var half_len := 2.2
	var half_w := 0.9


var fails := 0
var game: FakeGame
var car: FakeCar


func _initialize() -> void:
	_watchdog()
	_run()


func _watchdog() -> void:
	# (with --fixed-fps this counts simulated seconds; the whole test simulates about 2-5 minutes)
	await create_timer(900.0, true, true, true).timeout
	print("TEST crowd_test FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


## A synthetic tile: 7 x 7 grid of residential streets 100 m apart in tile 0_0, one main road (10 m) through
## the middle, and a footway from a park crossing one street at a zebra.
func synthetic_tile() -> Array:
	var segs := PackedFloat32Array()
	var roads: Array = []
	for row in 7:
		var z := 100.0 + row * 100.0
		var main := row == 3
		roads.append(["Row %d" % row, "", "primary" if main else "residential", 10.0 if main else 7.0, 0, 2, false])
		var ri := roads.size() - 1
		for b in 6:
			segs.append_array(PackedFloat32Array([100.0 + b * 100.0, z, 200.0 + b * 100.0, z, ri, 0.0, 0.0]))
	for col in 7:
		var x := 100.0 + col * 100.0
		roads.append(["Col %d" % col, "", "residential", 7.0, 0, 2, false])
		var ri := roads.size() - 1
		for b in 6:
			segs.append_array(PackedFloat32Array([x, 100.0 + b * 100.0, x, 200.0 + b * 100.0, ri, 0.0, 0.0]))
	# a service road (car park): not a crossing
	roads.append(["", "", "service", 4.0, 0, 1, false])
	segs.append_array(PackedFloat32Array([450.0, 150.0, 450.0, 190.0, roads.size() - 1, 0.0, 0.0]))
	var feats: Array = []
	# a path across the park in the block 400..500 x 500..600, then over Row 4 (z = 500) on a zebra
	feats.append({"t": {"highway": "footway"}, "p": [4200, 5800, 4500, 5400, 4500, 5150]})
	feats.append({"t": {"highway": "footway", "footway": "crossing"}, "p": [4500, 5150, 4500, 4850]})
	feats.append({"t": {"highway": "footway"}, "p": [4500, 4850, 4500, 4600]})
	return [{"segs": segs, "roads": roads}, feats]


## Windowed frame budget (2.0.0 skinned characters):
##   godot --path . --script res://tools/crowd_test.gd -- --budget [--capsule]
## 80 walkers round a street-level camera in the middle of the synthetic grid, v-sync off, 600 frames: prints the
## CPU frame time and the GPU render time (the viewport's measured times); --capsule measures the old figures.
func _budget(peds: Node) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation = Vector3(-0.9, 0.6, 0.0)
	game.add_child(sun)
	peds.target_override = 80
	peds.clear()
	var c := Vector3(400, 0, 400)
	peds.focus_override = c
	game.cam.transform = Transform3D(Basis.IDENTITY, c + Vector3(0, 1.7, 18)).looking_at(c + Vector3(0, 1.2, 0))
	# the worst case for the pool: all NEAR_FIGS full figures in view, half of them within 12 m, walking
	var extra: Array = []
	for k in Pedestrians.NEAR_FIGS:
		var f: Node3D = Figure.new()
		f.configure(peds._looks[k % Pedestrians.NLOOKS])
		game.add_child(f)
		var d := 3.0 + 9.0 * float(k % 12) / 11.0 if k < 12 else 13.0 + 25.0 * float(k - 12) / 11.0
		f.global_position = game.cam.global_position + Vector3((k % 5) * 1.6 - 3.2, -1.7, -d)
		f.rotation.y = float(k) * 0.7
		extra.append(f)
	for k in 300:
		for f in extra:
			f.set_motion(1.3, true, 0.0)
		await process_frame
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var cpu := 0.0
	var gpu := 0.0
	var worst := 0.0
	var figs := 0
	var t_prev := Time.get_ticks_usec()
	for k in 600:
		for f in extra:
			f.set_motion(1.3, true, 0.0)
		await process_frame
		var now := Time.get_ticks_usec()
		var ft := (now - t_prev) / 1000.0
		t_prev = now
		cpu += ft
		worst = maxf(worst, ft)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		figs += int(peds.state_counts().figures) + extra.size()
	print("BUDGET %s: %d walkers, %.1f full figures, frame %.2f ms avg (worst %.2f), GPU render %.2f ms avg, draw calls %d, %.2f M triangles" % [
		"skinned" if Figure.use_skinned else "capsule", peds.walker_count(), figs / 600.0, cpu / 600.0, worst, gpu / 600.0,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0])


## The figure pool (2.0.1): everybody near the camera at once, then all of them in one look (the pool has two of
## each, so the rest are re-dressed a piece a frame); the tick must stay cheap and nobody may stay a stand-in.
func _pool_checks(peds: Node) -> void:
	var cam_was := game.cam.transform
	var stiff := 0
	for round in 2:
		peds.clear()
		peds._target = 0
		peds.target_override = 0
		await frames(10)
		peds.target_override = 60
		peds._target = 60
		var g = peds.graph_at(400.0, 400.0)
		var c := Vector3(400, 0, 400)
		for k in g.size():
			if peds.walker_count() >= 60:
				break
			if g.pos[k].distance_to(c) < 30.0 and g.degree(k) > 0:
				for q in 3:
					var i: int = peds._spawn_at(peds._key_slot[Vector2i(0, 0)], k)
					if i >= 0 and round == 1:
						peds._look[i] = 3
		game.cam.transform = Transform3D(Basis.IDENTITY, c + Vector3(0, 6, 1)).looking_at(c)
		peds.reset_stats()
		var filled := -1
		var most := 0
		for k in 900:
			await process_frame
			var out := 0
			for f in peds._figs:
				if (f as Node3D).visible:
					out += 1
					stiff += 1 if _in_rest_pose(f) else 0
			most = maxi(most, out)
			if filled < 0 and out >= Pedestrians.NEAR_FIGS:
				filled = k
				break
		var right := true
		for i in Pedestrians.MAX_WALKERS:
			var f: int = peds._fig[i]
			if f >= 0 and (peds._figs[f].look != peds._looks[peds._look[i]] or not peds._figs[f]._todo.is_empty()):
				right = false
		var label: String = ["pool_fills", "pool_one_look"][round]
		check(label, filled >= 0 and right and most <= Pedestrians.NEAR_FIGS, "%d figures out after %d frames; crowd tick avg %.3f ms, worst %.3f ms (%.3f ms of its own, without renderer waits)" % [
			most, filled, peds.avg_us() / 1000.0, peds.worst_us / 1000.0, peds.worst_own_us / 1000.0])
	if Figure.use_skinned:
		check("pool_no_rest_pose", stiff == 0, "%d frames of a figure shown with its arms out (never posed)" % stiff)
	# knocked down: the walker gets up in the same figure
	var who := -1
	for i in Pedestrians.MAX_WALKERS:
		if peds._fig[i] >= 0:
			who = i
			break
	var had: int = peds._fig[who]
	peds.knock(who, Vector3(2, 1, 0))
	var kept: bool = peds._fig_hold[had] == who and peds._fig[who] == -1
	peds._on_ragdoll_finished(peds._rd[who], Transform3D(Basis.IDENTITY, peds._pos[who]), true)
	check("same_figure_gets_up", kept and peds._fig[who] == had and peds._fig_hold[had] == -1 and peds._figs[had].state == "get_up",
		"figure %d, then %d" % [had, peds._fig[who]])
	await _pool_churn(peds)
	game.ragdolls.clear_all()
	game.cam.transform = cam_was
	peds.clear()
	peds.target_override = 120
	await frames(150)


## The model's rest pose (arms held out from the sides): what a figure shows until its first clip has run.
func _in_rest_pose(f: Node3D) -> bool:
	var sk: Skeleton3D = f.skeleton()
	if sk == null:
		return false
	var b: int = f.bone("LeftUpperArm")
	return sk.get_bone_pose_rotation(b).angle_to(sk.get_bone_rest(b).basis.get_rotation_quaternion()) < 0.02


## What a figure wears, as text: every mesh with its materials.
func _worn(f: Node3D) -> String:
	var out := PackedStringArray()
	for n in f.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == f._bag:
			continue
		var s := "%s %d" % [mi.name, mi.mesh.get_rid().get_id()]
		for k in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(k)
			s += " %d" % (m.get_instance_id() if m else 0)
		out.append(s)
	out.sort()
	return "%.3f %.3f %s" % [f.height, f.build, "\n".join(out)]


## Ten seconds of trouble for the pool: knocks, get-ups, teleports, the camera jumping about and crowds in a few
## looks only, so figures are re-dressed all the time. Every frame the books must agree (who has which figure, who
## is shown, whose is kept), and at the end every figure must wear exactly what a new one of its look wears.
func _pool_churn(peds: Node) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 201
	var c := Vector3(400, 0, 400)
	var bad := {}
	var knocks := 0
	var ups := 0
	var dressed := 0
	var was := -1
	peds.target_override = 100
	peds._target = 100
	for k in 1200:
		if k % 5 == 0:
			for i in Pedestrians.MAX_WALKERS:
				if peds._state[i] != Pedestrians.S_FREE and peds._fig[i] < 0 and peds._state[i] != Pedestrians.S_DOWN:
					peds._look[i] = (k / 200) * 3 + r.randi() % 3
		if k % 23 == 0:
			var i := r.randi() % Pedestrians.MAX_WALKERS
			for q in Pedestrians.MAX_WALKERS:
				if peds._fig[(i + q) % Pedestrians.MAX_WALKERS] >= 0:
					i = (i + q) % Pedestrians.MAX_WALKERS
					break
			if peds.knock(i, Vector3(2, 1, 0)):
				knocks += 1
		if k % 31 == 0 and not peds._rd_map.is_empty():
			var id: int = peds._rd_map.keys()[r.randi() % peds._rd_map.size()]
			var w: int = peds._rd_map[id]
			game.ragdolls.release(id)
			peds._on_ragdoll_finished(id, Transform3D(Basis.IDENTITY, peds._pos[w]), r.randf() < 0.8)
			ups += 1
		if k % 90 == 0:
			var at := c + Vector3(r.randf_range(-60, 60), 6, r.randf_range(-60, 60))
			game.cam.transform = Transform3D(Basis.IDENTITY, at).looking_at(c)
		if k % 400 == 399:
			peds.clear()
		await process_frame
		if peds._dress_f != was:
			was = peds._dress_f
			dressed += 1 if was >= 0 else 0
		for f in Pedestrians.POOL_FIGS:
			var fig: Node3D = peds._figs[f]
			var o: int = peds._fig_owner[f]
			var h: int = peds._fig_hold[f]
			if fig.visible != (o >= 0) or (fig.process_mode == Node.PROCESS_MODE_DISABLED) != (o < 0):
				bad["shown without an owner"] = k
			if o >= 0 and (peds._fig[o] != f or peds._fig_look[f] != peds._look[o] or f == peds._dress_f or h >= 0):
				bad["wrong owner or look"] = k
			if h >= 0 and peds._state[h] != Pedestrians.S_DOWN:
				bad["kept for someone who is up"] = k
			if peds._fig_look[f] < 0 and f != peds._dress_f:
				bad["dressing forgotten"] = k
		for i in Pedestrians.MAX_WALKERS:
			if peds._fig[i] >= 0 and (peds._state[i] == Pedestrians.S_FREE or peds._fig_owner[peds._fig[i]] != i):
				bad["walker with a lost figure"] = k
	check("pool_churn_books", bad.is_empty() and knocks > 20 and ups > 10 and dressed > 20, "%d knocks, %d ragdolls ended, %d figures re-dressed %s" % [knocks, ups, dressed, bad if not bad.is_empty() else ""])
	# let it settle: everybody near has a figure
	for k in 400:
		await process_frame
	var near := 0
	var without := 0
	for i in Pedestrians.MAX_WALKERS:
		if peds._state[i] == Pedestrians.S_FREE or peds._state[i] == Pedestrians.S_DOWN:
			continue
		if game.cam.global_position.distance_to(peds._pos[i]) < Pedestrians.LOD:
			near += 1
			without += 1 if peds._fig[i] < 0 else 0
	check("pool_churn_settles", without <= maxi(near - Pedestrians.NEAR_FIGS, 0) + 1, "%d near, %d without a figure" % [near, without])
	var fresh := {}
	var wrong := 0
	for f in Pedestrians.POOL_FIGS:
		var lk: int = peds._fig_look[f]
		if lk < 0:
			continue
		if not fresh.has(lk):
			var n: Node3D = Figure.new()
			n.configure(peds._looks[lk])
			fresh[lk] = _worn(n)
			n.free()
		if _worn(peds._figs[f]) != fresh[lk]:
			wrong += 1
			if wrong == 1:
				print("  figure %d look %d:\n%s\n---\n%s" % [f, lk, _worn(peds._figs[f]), fresh[lk]])
	check("pool_churn_clothes", wrong == 0, "%d of %d figures in the wrong clothes" % [wrong, Pedestrians.POOL_FIGS])


func _run() -> void:
	if "--capsule" in OS.get_cmdline_user_args():
		Figure.use_skinned = false
	game = FakeGame.new()
	root.add_child(game)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3000, 1, 3000)
	cs.shape = bs
	floor_body.add_child(cs)
	floor_body.position = Vector3(400, -0.5, 400)
	game.add_child(floor_body)
	game.cam = Camera3D.new()
	game.add_child(game.cam)
	game.cam.transform = Transform3D(Basis.IDENTITY, Vector3(400, 8, 430)).looking_at(Vector3(400, 0, 400))
	game.cam.current = true

	# ---- 1. walk graph ----
	var st := synthetic_tile()
	var g = WalkGraph.new().build(st[0], st[1], "0_0")
	var s: Dictionary = g.stats()
	print("walk graph: ", s)
	check("graph_nodes", int(s.nodes) > 400, "%d nodes, %d links" % [s.nodes, s.links])
	check("graph_connected", float(s.biggest) >= 0.9 * float(s.nodes), "biggest component %d of %d (%d components)" % [s.biggest, s.nodes, s.components])
	check("graph_crossings", int(s.crossings) >= 40, "%d crossings" % s.crossings)
	check("graph_marked_crossing", int(s.marked) >= 1, "%d marked" % s.marked)
	var on_road := 0
	for i in g.size():
		if g.on_carriageway(Vector2(g.pos[i].x, g.pos[i].z), 0.2):
			on_road += 1
	check("graph_off_carriageway", on_road == 0, "%d nodes on a carriageway" % on_road)
	var dead := 0
	for i in g.size():
		if g.degree(i) <= 1:
			dead += 1
	check("graph_few_dead_ends", dead <= int(s.nodes) / 20, "%d dead ends" % dead)
	check("graph_build_time", float(s.ms) < 200.0, "%.1f ms" % s.ms)

	# ---- 2. crowd ----
	var rd := Ragdoll.new()
	rd.name = "Ragdolls"
	game.add_child(rd)
	rd.setup(game)
	game.ragdolls = rd
	var peds := Pedestrians.new()
	peds.name = "Pedestrians"
	game.add_child(peds)
	game.pedestrians = peds
	peds.setup(game)
	peds.add_tile("0_0", g)
	peds.focus_override = Vector3(400, 0, 400)
	peds.target_override = 120
	car = FakeCar.new()
	game.add_child(car)
	car.position = Vector3(-50, 0.6, 498.25)   # along Row 4 (z = 500), in the left-hand lane
	car.velocity = Vector3(11.0, 0, 0)
	peds.cars_provider = func() -> Array: return [car]
	var knocks := [0, 0, -1, Vector3.ZERO]   # all, by a car, last index, where
	peds.knocked.connect(func(i: int, by_car: bool, _sp: float) -> void:
		knocks[0] += 1
		knocks[2] = i
		knocks[3] = peds._pos[i]
		if by_car:
			knocks[1] += 1)
	for k in 240:
		await process_frame
		_drive(1.0 / 60.0)
		if peds.walker_count() >= 120 and k > 60:
			break
	check("crowd_filled", peds.walker_count() == 120, "%d walkers" % peds.walker_count())
	peds.reset_stats()
	var saw_wait := 0
	var saw_cross := 0
	var proc_sum := 0.0
	var proc_worst := 0.0
	var min_fig := 999
	var fig_sum := 0
	var t_prev := Time.get_ticks_usec()
	for k in 600:
		await process_frame
		var now := Time.get_ticks_usec()
		var pt := (now - t_prev) / 1000.0   # the whole frame: walkers, posed figures, physics, test loop
		t_prev = now
		proc_sum += pt
		proc_worst = maxf(proc_worst, pt)
		_drive(1.0 / 60.0)
		var c: Dictionary = peds.state_counts()
		saw_wait = maxi(saw_wait, c.wait)
		saw_cross = maxi(saw_cross, c.cross)
		min_fig = mini(min_fig, c.figures)
		fig_sum += int(c.figures)
		t_prev += Time.get_ticks_usec() - now   # leave the test's own bookkeeping out
	var avg_ms: float = peds.avg_us() / 1000.0
	var worst_ms: float = peds.worst_us / 1000.0
	print("crowd: 120 walkers, 600 frames: tick avg %.3f ms, worst %.3f ms; whole headless frame (walkers, posed figures, physics) avg %.3f ms, worst %.3f ms; states %s" % [avg_ms, worst_ms, proc_sum / 600.0, proc_worst, peds.state_counts()])
	check("crowd_tick_under_2ms", avg_ms < 2.0, "avg %.3f ms worst %.3f ms" % [avg_ms, worst_ms])
	check("crowd_count_held", peds.walker_count() >= 110, "%d walkers" % peds.walker_count())
	check("crowd_waits_at_crossings", saw_wait > 0, "max %d waiting at once" % saw_wait)
	check("crowd_crosses", saw_cross > 0, "max %d crossing at once" % saw_cross)
	check("crowd_full_figures_near", fig_sum >= 600, "%.1f full figures near the camera on average (fewest %d)" % [fig_sum / 600.0, min_fig])
	if Figure.use_skinned:
		var skinned := 0
		var assigned := 0
		for f in peds._figs:
			if (f as Node3D).visible:
				assigned += 1
				if f.skinned:
					skinned += 1
		var far_n := 0
		for mm in peds._far_mms:
			far_n += (mm as MultiMesh).visible_instance_count
		check("crowd_figures_skinned", assigned > 0 and skinned == assigned, "%d of %d near figures skinned" % [skinned, assigned])
		check("far_crowd_stand_ins", peds._far_mms.size() == Pedestrians.FAR_NAMES.size() and far_n > 0,
			"%d far stand-ins in %d MultiMeshes" % [far_n, peds._far_mms.size()])
		var refs := 0
		var props := 0
		for lk in peds._looks:
			if (lk as Dictionary).has("outfit"):
				refs += 1
			if (lk as Dictionary).has("prop"):
				props += 1
		check("crowd_looks_dressed", refs == Pedestrians.NLOOKS and props >= 4, "%d looks with outfits, %d with props" % [refs, props])
	if Figure.use_skinned:
		await _pool_checks(peds)
	if "--budget" in OS.get_cmdline_user_args():
		await _budget(peds)
		quit(0)
		return
	var near: PackedVector3Array = peds.people_near(Vector3(400, 0, 400), 60.0)
	check("people_near", near.size() > 0 and near.size() <= 120, "%d within 60 m" % near.size())
	# nobody stands on the carriageway unless crossing
	var stray := 0
	for i in Pedestrians.MAX_WALKERS:
		var stt: int = peds._state[i]
		if stt == Pedestrians.S_WALK or stt == Pedestrians.S_IDLE or stt == Pedestrians.S_WAIT:
			if (peds._flag[i] & WalkGraph.F_ROAD) == 0 and g.on_carriageway(Vector2(peds._pos[i].x, peds._pos[i].z), -0.6):
				stray += 1
	check("crowd_on_pavements", stray == 0, "%d walking in the road off a crossing" % stray)
	print("knocks during the drive: %d (%d by the car)" % [knocks[0], knocks[1]])

	# ---- 3. a car hits a walker ----
	car.velocity = Vector3.ZERO
	car.position = Vector3(-500, 0.6, -500)
	var victim := -1
	var cam_p := game.cam.global_position
	for i in Pedestrians.MAX_WALKERS:
		if peds._state[i] == Pedestrians.S_WALK and peds._pos[i].distance_to(Vector3(cam_p.x, 0, cam_p.z)) < 35.0:
			victim = i
			break
	if victim < 0:
		for i in Pedestrians.MAX_WALKERS:
			if peds._state[i] == Pedestrians.S_WALK:
				victim = i
				break
	check("victim_found", victim >= 0)
	if victim >= 0:
		peds._state[victim] = Pedestrians.S_IDLE
		peds._timer[victim] = 100.0
		peds._pa[victim] = peds._pos[victim]
		peds._pb[victim] = peds._pos[victim]
		peds._lat[victim] = 0.0
		peds._off[victim] = Vector2.ZERO
		peds._t[victim] = 0.0
		await frames(2)
		var vp: Vector3 = peds._pos[victim]
		car.position = vp + Vector3(-9.0, 0.6, 0)
		car.velocity = Vector3(22.0, 0, 0)
		var before: int = knocks[1]
		var hit_frame := -1
		for k in 90:
			await process_frame
			_drive(1.0 / 60.0)
			if knocks[1] > before:
				hit_frame = k
				break
		check("car_hits_walker", hit_frame >= 0, "at frame %d%s" % [hit_frame, "" if knocks[2] == victim else " (another walker in the way was hit first)"])
		if hit_frame >= 0:
			victim = knocks[2]
			vp = knocks[3]
		check("walker_is_ragdoll", peds._state[victim] == Pedestrians.S_DOWN and rd.active_count() >= 1, "ragdolls %d" % rd.active_count())
		car.velocity = Vector3.ZERO
		car.position = Vector3(-500, 0.6, -500)
		var flew := 0.0
		var rid: int = peds._rd[victim]
		for k in 30:
			await process_frame
			if rid >= 0 and rd.is_active(rid):
				flew = maxf(flew, rd.pelvis_position(rid).distance_to(vp))
		check("ragdoll_thrown", flew > 1.5, "pelvis %.1f m from the hit" % flew)
		var done := false
		var lowest := INF
		var down_frames := 0
		for k in 1200:
			await process_frame
			if rid >= 0 and rd.is_active(rid):
				lowest = minf(lowest, rd.pelvis_position(rid).y)
			if peds._state[victim] != Pedestrians.S_DOWN:
				done = true
				down_frames = k
				break
		var stt2: int = peds._state[victim]
		check("hit_ragdoll_stays_on_ground", lowest > -0.3, "lowest pelvis %.2f m" % lowest)
		check("walker_gets_up_or_cleared", done, "after %.1f s, state %d (6 getting up, 0 cleared)" % [down_frames / 60.0, stt2])

	# ---- 4. ragdoll impulse test (away from the crowd) ----
	peds.enabled = false
	await frames(2)
	var got := []
	rd.finished.connect(func(id: int, xf: Transform3D, up: bool) -> void: got.append([id, xf, up]))
	var start := Vector3(-300, 0, 0)
	var id: int = rd.spawn(Transform3D(Basis.IDENTITY, start), {"top": "#7a1d22"}, Vector3(7.0, 3.0, 0.0), start + Vector3(0, 1.0, 0), 2.0, true)
	var top := -INF
	var far := 0.0
	var settled_at := -1
	var low := INF
	var bone_gap := -1.0
	var head_gap := -1.0
	# physics runs on wall-clock time, so a fast headless frame rate needs more frames for the 2 s lie-down
	for k in 1500:
		await process_frame
		if rd.is_active(id):
			var pp: Vector3 = rd.pelvis_position(id)
			top = maxf(top, pp.y)
			low = minf(low, pp.y)
			far = maxf(far, pp.distance_to(start))
			if settled_at < 0 and rd.is_settled(id):
				settled_at = k
			# skinned: the figure's bones follow the bodies (checked mid-flight)
			if k == 20 and Figure.use_skinned:
				var rig: Dictionary = rd._rigs[rd._id.find(id)]
				if rig.fig != null:
					var sk: Skeleton3D = rig.fig.skeleton()
					var hips: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin
					var head: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin
					bone_gap = hips.distance_to(pp)
					head_gap = head.distance_to((rig.bodies[2] as Node3D).global_position)
		if not got.is_empty():
			break
	check("ragdoll_pushed", far > 1.5, "moved %.2f m, highest pelvis %.2f m" % [far, top])
	if Figure.use_skinned:
		check("ragdoll_skinned_follows", bone_gap >= 0.0 and bone_gap < 0.25 and head_gap < 0.3 and far > 1.5,
			"hips bone %.2f m from the pelvis body, head bone %.2f m from the head body" % [bone_gap, head_gap])
	check("ragdoll_settles", settled_at >= 0 and settled_at < 420, "frozen after %d frames" % settled_at)
	check("ragdoll_on_floor", low > -0.2, "lowest pelvis %.2f m" % low)
	var fin_ok: bool = not got.is_empty() and got[0][0] == id and got[0][2] == true
	var fin_y := 99.0
	if not got.is_empty():
		fin_y = (got[0][1] as Transform3D).origin.y
	check("ragdoll_finished_get_up", fin_ok and absf(fin_y) < 0.3, "stand-up y %.2f" % fin_y)
	check("ragdoll_pool_free", rd.active_count() == 0)
	# pool limit: 10 spawns keep at most 8
	for k in 10:
		rd.spawn(Transform3D(Basis.IDENTITY, Vector3(-300 + k * 3.0, 0, 30)), {}, Vector3(0, 2, 3), Vector3.INF, 1.0, false)
	check("ragdoll_max_8", rd.active_count() == 8, "%d active" % rd.active_count())
	await frames(10)
	rd.clear_all()
	# skinned: a ragdoll started from a walking figure's pose (copied at knock-down) stays sane
	if Figure.use_skinned:
		var wf: Node3D = Figure.new()
		wf.configure(Figure.REF_LOOKS.young_woman)
		game.add_child(wf)
		wf.global_position = Vector3(-300, 0, 60)
		for k in 40:
			wf.set_motion(1.4, true, 0.0)
			await process_frame
		var pid: int = rd.spawn(wf.global_transform, wf.look, Vector3(4.0, 2.0, 0.0), Vector3.INF, 1.0, false, wf)
		var p_lo := INF
		var p_hi := -INF
		for k in 120:
			await process_frame
			if rd.is_active(pid):
				var q: Vector3 = rd.pelvis_position(pid)
				p_lo = minf(p_lo, q.y)
				p_hi = maxf(p_hi, q.y)
		check("ragdoll_from_pose_stable", p_lo > -0.3 and p_hi < 3.0, "pelvis %.2f..%.2f m" % [p_lo, p_hi])
		rd.clear_all()
		wf.queue_free()

	# ---- 5. melee brawl ----
	var melee := Melee.new()
	melee.name = "Melee"
	game.add_child(melee)
	game.melee = melee
	melee.setup(game)
	var hits := [0, 0]
	var downs := [0]
	var outs := [0]
	melee.hit.connect(func(_a: int, _t: int, _d: float, kind: String) -> void:
		hits[0] += 1
		if kind == "blocked":
			hits[1] += 1)
	melee.knocked_down.connect(func(_id: int) -> void: downs[0] += 1)
	melee.fighter_out.connect(func(_id: int) -> void: outs[0] += 1)
	var c0 := Vector3(400, 0.05, 415)
	var a1: int = melee.spawn_fighter(c0 + Vector3(-1.5, 0, 0), "lantern", {}, {"yaw": -PI / 2})
	var a2: int = melee.spawn_fighter(c0 + Vector3(-1.5, 0, 1.5), "lantern", {}, {"yaw": -PI / 2})
	var b1: int = melee.spawn_fighter(c0 + Vector3(1.5, 0, 0), "brook", {}, {"yaw": PI / 2})
	var b2: int = melee.spawn_fighter(c0 + Vector3(1.5, 0, 1.5), "brook", {}, {"yaw": PI / 2})
	check("fighters_spawned", a1 >= 0 and a2 >= 0 and b1 >= 0 and b2 >= 0)
	var ended := -1
	for k in 60 * 180:
		await process_frame
		if melee.alive_count("lantern") == 0 or melee.alive_count("brook") == 0:
			ended = k
			break
		if k % 1800 == 1799:
			var info := []
			for fid in [a1, a2, b1, b2]:
				var fd: Dictionary = melee._f[fid]
				info.append("%s@%s->%d" % [fd.state, (fd.body as Node3D).global_position.snapped(Vector3.ONE * 0.1), fd.target])
			print("  brawl at %d s: %s" % [(k + 1) / 60, info])
	print("brawl: %d hits (%d blocked), %d knock-downs, %d out, ended after %.1f s; health lantern %.0f/%.0f brook %.0f/%.0f" % [hits[0], hits[1], downs[0], outs[0], ended / 60.0, melee.health(a1), melee.health(a2), melee.health(b1), melee.health(b2)])
	check("brawl_hits_land", hits[0] >= 6, "%d hits" % hits[0])
	check("brawl_knockdowns", downs[0] >= 1, "%d" % downs[0])
	check("brawl_ends", ended >= 0, "one crew out after %.1f s" % (ended / 60.0))
	melee.clear_all()
	await frames(5)
	check("brawl_cleared", melee.fighter_ids().is_empty())

	# ---- 6. a 12-fighter brawl (the roadmap cap), timed ----
	var ids: Array[int] = []
	for k in 12:
		var team := "lantern" if k % 2 == 0 else "brook"
		var at := Vector3(380.0 + (k % 6) * 1.6, 0.05, 405.0 + (3.0 if k % 2 == 0 else -3.0))
		ids.append(melee.spawn_fighter(at, team, {}, {"yaw": 0.0 if k % 2 == 0 else PI}))
	check("twelve_fighters", not ids.has(-1), "%d fighters" % melee.fighter_ids().size())
	var extra: int = melee.spawn_fighter(Vector3(370, 0.05, 380), "extra")   # the player's slot (no player here)
	var refused: int = melee.spawn_fighter(Vector3(372, 0.05, 380), "extra")
	check("fighter_cap", extra >= 0 and refused == -1, "cap %d" % Melee.MAX_FIGHTERS)
	melee.remove_fighter(extra)
	await frames(60)
	melee.reset_stats()
	var t_b := Time.get_ticks_usec()
	var worst_frame := 0.0
	var t_f := Time.get_ticks_usec()
	for k in 600:
		await process_frame
		var nf := Time.get_ticks_usec()
		worst_frame = maxf(worst_frame, (nf - t_f) / 1000.0)
		t_f = nf
	var frame_ms := (Time.get_ticks_usec() - t_b) / 600000.0
	var melee_ms: float = melee.avg_us() * 2.0 / 1000.0   # two physics steps a frame at 120 Hz / 60 fps
	print("12-fighter brawl: melee %.3f ms a frame (worst step %.3f ms), whole headless frame %.3f ms avg, %.3f ms worst, ragdolls %d" % [melee_ms, melee.worst_us / 1000.0, frame_ms, worst_frame, rd.active_count()])
	check("brawl12_melee_cost", melee_ms < 1.5, "%.3f ms a frame" % melee_ms)
	melee.clear_all()
	await frames(5)

	print("TEST crowd_test %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)


func _drive(dt: float) -> void:
	if car == null:
		return
	car.position += car.velocity * dt
	if car.position.x > 850.0:
		car.position.x = -50.0
