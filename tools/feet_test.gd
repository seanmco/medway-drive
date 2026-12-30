extends SceneTree
## Headless test of the on-foot player's grip (section 9 of docs/PLAN_2_2_OPEN_WORLD.md): planted feet do not slide, stand
## on the drawn pavement, stops and turns are short and the same at 30, 60 and 120 physics steps a second; walkers in the
## crowd stride by their own size and turn corners without a jump.
##   godot --headless --path . --fixed-fps 60 --script res://tools/feet_test.gd
## Prints "TEST feet PASS/FAIL (n failed)".
const Layers = preload("res://scripts/layers.gd")
const Player = preload("res://scripts/player.gd")
const Figure = preload("res://scripts/figure.gd")
const Pedestrians = preload("res://scripts/pedestrians.gd")
const F := Vector3(0, 0, -1)
const PAVE := 1 << 10           # Layers.PAVING


class G extends Node3D:
	var player: CharacterBody3D


## A walking graph with one right-angled corner after another (the fields pedestrians.gd reads).
class Corners extends RefCounted:
	var pos := PackedVector3Array()
	var kind := PackedByteArray()
	var weight := PackedFloat32Array()
	var adj_start := PackedInt32Array([0])
	var adj := PackedInt32Array()
	var adj_flag := PackedByteArray()
	var adj_prof := PackedInt32Array()
	var adj_pn := PackedInt32Array()
	var prof := PackedFloat32Array()
	var crossing_mid := PackedVector3Array()
	var crossing_marked := PackedByteArray()

	func _init() -> void:
		for i in 4:
			pos.append([Vector3(5, 0, 5), Vector3(11, 0, 5), Vector3(11, 0, 11), Vector3(5, 0, 11)][i])
			kind.append(0)
			weight.append(1.0)
			for j in [(i + 1) % 4, (i + 3) % 4]:
				adj.append(j)
				adj_flag.append(0)
				adj_prof.append(-1)
				adj_pn.append(0)
			adj_start.append(adj.size())

	func nearest(_p: Vector3, _r: float) -> int:
		return 0

	func degree(_n: int) -> int:
		return 2

	func cell_at(_x: float, _z: float) -> PackedInt32Array:
		return PackedInt32Array([0, 1, 2, 3])


var failed := 0
var pl: CharacterBody3D
var sk: Skeleton3D
var toes: Array[int] = []
var ground := 0.0
var on := false
var from: Array[Vector3] = [Vector3.INF, Vector3.INF]
var slip := 0.0
var deep := 0.0
var downs := 0
var twist := 0.0                # degrees the calf is turned about its own length against the thigh
var trail := 0.0                # how far the nearer foot gets from under the hips


func _initialize() -> void:
	_watchdog()
	_go()


func _watchdog() -> void:
	await create_timer(300.0, true, false, true).timeout
	print("TEST feet FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		failed += 1
	print("  %s %s %s" % ["ok  " if ok else "FAIL", name, detail])


func floor_at(x: float, y: float, layer: int) -> void:
	var s := StaticBody3D.new()
	s.collision_layer = layer
	s.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(300, 0.02, 600)
	cs.shape = bs
	s.add_child(cs)
	s.position = Vector3(x, y - 0.01, 0)
	get_root().add_child(s)


## Every drawn frame: how far each foot has moved since it came down, and how far it is under the ground.
func seen() -> void:
	if not on:
		return
	var under := INF
	twist = maxf(twist, maxf(knee_twist("Left"), knee_twist("Right")))
	for i in 2:
		var b: Vector3 = sk.global_transform * sk.get_bone_global_pose(toes[i]).origin
		var gap := b.y - ground - 0.028 * float(pl.figure._k)
		deep = minf(deep, gap)
		under = minf(under, Vector2(b.x - sk.global_position.x, b.z - sk.global_position.z).length())
		if i == 1:
			trail = maxf(trail, under)
		if gap > 0.015:
			from[i] = Vector3.INF
		elif from[i] == Vector3.INF:
			from[i] = b
			downs += 1
		else:
			slip = maxf(slip, Vector2(b.x - from[i].x, b.z - from[i].z).length())


## A knee is a hinge: turned about the calf's length against the thigh, the trouser leg is wrung thin there.
func knee_twist(side: String) -> float:
	var iu := sk.find_bone(side + "UpperLeg")
	var il := sk.find_bone(side + "LowerLeg")
	var rel := sk.get_bone_global_pose(iu).basis.orthonormalized().inverse() * sk.get_bone_global_pose(il).basis.orthonormalized()
	var rest := sk.get_bone_global_rest(iu).basis.orthonormalized().inverse() * sk.get_bone_global_rest(il).basis.orthonormalized()
	var q := (rest.inverse() * rel).get_rotation_quaternion()
	var along := sk.get_bone_rest(sk.find_bone(side + "Foot")).origin.normalized()
	return rad_to_deg(absf(wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(along), q.w), -PI, PI)))


func secs(t: float) -> void:
	for i in roundi(t * Engine.physics_ticks_per_second):
		await physics_frame


func put(x: float) -> void:
	pl.auto_move = Vector3.ZERO
	pl.crouching = false
	pl.place(Vector3(x, 0.2, 60), 0.0)
	await secs(0.6)


func watch() -> void:
	from = [Vector3.INF, Vector3.INF]
	slip = 0.0
	deep = 0.0
	downs = 0
	trail = 0.0
	twist = 0.0
	on = true


func feet_ok(name: String) -> void:
	on = false
	check(name + "_feet_do_not_slide", downs >= 2 and slip <= 0.02, "%.1f cm in %d steps" % [slip * 100.0, downs])
	check(name + "_feet_not_buried", deep > -0.02, "%.1f cm" % [deep * 100.0])
	check(name + "_knees_not_wrung", twist < 45.0, "%.0f degrees" % twist)


func _go() -> void:
	await process_frame
	floor_at(0, 0.0, Layers.WORLD)
	floor_at(400, 0.0, Layers.WORLD)
	floor_at(400, 0.09, PAVE)
	var g := G.new()
	get_root().add_child(g)
	pl = Player.new()
	g.player = pl
	g.add_child(pl)
	pl.setup(g)
	var cam := Camera3D.new()
	pl.add_child(cam)
	cam.position = Vector3(0, 1.6, 3.5)
	cam.current = true
	sk = pl.figure.skeleton()
	toes = [sk.find_bone("LeftToes"), sk.find_bone("RightToes")]
	sk.skeleton_updated.connect(seen)
	var stops: Array[float] = []
	var hops: Array[float] = []
	for ticks: int in [30, 60, 120]:
		Engine.physics_ticks_per_second = ticks
		var n := "at_%d" % ticks
		for k in [["walk", 0.5, false], ["sprint", 1.0, true]]:
			await put(0.0)
			watch()
			pl.auto_sprint = k[2]
			pl.auto_move = F * float(k[1])
			await secs(2.0)
			var p0 := pl.global_position
			pl.auto_move = Vector3.ZERO
			await secs(1.0)
			feet_ok("%s_%s_and_stop" % [n, k[0]])
			if k[2]:
				stops.append(p0.distance_to(pl.global_position))
		# a right angle at a sprint
		await put(0.0)
		pl.auto_sprint = true
		pl.auto_move = F
		await secs(1.5)
		var z0 := pl.global_position.z
		watch()
		pl.auto_move = Vector3.RIGHT
		await secs(0.25)
		check(n + "_turn_is_quick", pl.velocity.x > 6.5 and absf(pl.velocity.z) < 0.1, str(pl.velocity))
		await secs(0.4)
		feet_ok(n + "_turn")
		check(n + "_turn_feet_keep_up", trail < 0.6, "%.2f m" % trail)
		check(n + "_turn_carries_on_little", z0 - pl.global_position.z < 0.6, "%.2f m" % (z0 - pl.global_position.z))
		# a jump
		await put(0.0)
		Input.action_press("jump")
		await secs(0.1)
		Input.action_release("jump")
		var hi := 0.0
		for i in ticks:
			await physics_frame
			hi = maxf(hi, pl.global_position.y)
		hops.append(hi)
	stops.sort()
	hops.sort()
	check("sprint_stop_short", stops[-1] <= 0.75, str(stops))
	check("sprint_stop_same_at_any_rate", stops[-1] - stops[0] < 0.02, str(stops))
	check("jump_same_at_any_rate", hops[-1] - hops[0] < 0.02 and hops[0] > 0.66, str(hops))
	# the pavement's drawn top holds feet, and only feet
	await put(400.0)
	check("stands_on_the_pavement_top", absf(pl.global_position.y - 0.09) < 0.01, "%.3f" % pl.global_position.y)
	check("cars_do_not_feel_it", (Layers.CAR_MASK | Layers.CAR_MASK_BELOW | Layers.RAGDOLL_MASK | Layers.SHOT_MASK) & PAVE == 0)
	# ... and he remembers it as a place to go back to when he is wedged (player.gd _watch_wedge)
	pl.auto_sprint = false
	pl.auto_move = F * 0.5
	await secs(2.0)
	pl.auto_move = Vector3.ZERO
	await secs(0.3)
	var kept: Array = pl._safe if "_safe" in pl else []
	check("remembers_places_on_a_pavement", kept.size() >= 4 and absf((kept[-1][0] as Vector3).y - 0.09) < 0.02, str(kept.size()))
	if kept.size() >= 4:
		var here := pl.global_position
		pl._step_back(here)
		check("goes_back_to_the_pavement", pl.global_position.distance_to(here) > 0.6 and absf(pl.global_position.y - 0.09) < 0.02, str(pl.global_position - here))
	# crouched
	await put(0.0)
	pl.crouching = true
	pl.yaw = 0.0
	Input.action_press("move_forward")
	await secs(0.5)
	watch()
	await secs(2.0)
	feet_ok("crouched")
	Input.action_release("move_forward")
	g.queue_free()
	await process_frame
	# pavement squares
	if ResourceLoader.exists("res://scripts/paving.gd"):
		var Paving = load("res://scripts/paving.gd")
		var tri := PackedVector3Array([Vector3(1, 0, 1), Vector3(3, 0, 1), Vector3(1, 0, 3), Vector3(5, 0, 5), Vector3(5, 0, 5), Vector3(5, 0, 5)])
		var none := [PackedVector3Array()]
		var sq: Dictionary = Paving.squares([none, none, none, [tri], [tri]])
		check("paving_squares", sq.size() == 1 and (sq[Vector2i.ZERO] as PackedVector3Array).size() == 6, str(sq.keys()))
		var holder := Node3D.new()
		get_root().add_child(holder)
		var tiles := {"0_0": {"state": "ready", "paving": sq, "node": holder}}
		for i in 40:
			Paving.follow(tiles, Vector3(2, 0, 2))
		check("paving_near_is_solid", holder.get_child_count() == 1 and (holder.get_child(0) as StaticBody3D).collision_layer == PAVE, str(holder.get_child_count()))
		for i in 40:
			Paving.follow(tiles, Vector3(500, 0, 500))
		await process_frame
		check("paving_left_behind_goes", holder.get_child_count() == 0, str(holder.get_child_count()))
	else:
		check("paving_exists", false)
	# strides fit the body
	for b: float in [0.82, 1.25]:
		var f: Node3D = Figure.new()
		f.configure({"height": 1.74, "build": b, "sex": "M", "outfit": ["hoodie", "jeans", "trainers"]})
		get_root().add_child(f)
		var fs: Skeleton3D = f.skeleton()
		var bone := fs.find_bone("LeftToes")
		var at := Vector3.INF
		var worst := 0.0
		for i in 240:
			f.position.z -= 1.35 / 60.0
			f.set_motion(1.35, true, 0.0)
			await process_frame
			var p: Vector3 = fs.global_transform * fs.get_bone_global_pose(bone).origin
			if i < 60 or p.y > 0.028 * float(f._k) + 0.008:
				at = Vector3.INF
			elif at == Vector3.INF:
				at = p
			else:
				worst = maxf(worst, absf(p.z - at.z))
		check("stride_fits_build_%.2f" % b, worst < 0.025, "%.1f cm" % (worst * 100.0))
		f.free()
	# corners
	var pd: Node = Pedestrians.new()
	get_root().add_child(pd)
	pd.setup(null)
	pd.target_override = 0
	pd.focus_override = Vector3(8, 0, 8)
	pd.include_player = false
	pd._graphs = [Corners.new()]
	pd._key_slot = {Vector2i(0, 0): 0}
	pd._rng.seed = 3
	for i in 12:
		var w: int = pd._spawn_at(0, i % 4)
		pd._lat[w] = 0.5 if i % 2 == 0 else -0.5
		pd._latc[w] = pd._lat[w]
	await process_frame
	await process_frame
	var last: PackedVector3Array = pd._pos.duplicate()
	var jump := 0.0
	var walked := 0.0
	for i in 1200:
		await process_frame
		for w in 12:
			if pd._state[w] == 0:
				continue
			var d: float = (pd._pos[w] as Vector3).distance_to(last[w])
			jump = maxf(jump, d - float(pd._cur[w]) / 60.0)
			walked += d
		last = pd._pos.duplicate()
	check("corners_without_a_jump", walked > 100.0 and jump < 0.03, "%.2f m in %.0f m walked" % [jump, walked])
	print("TEST feet %s (%d failed)" % ["PASS" if failed == 0 else "FAIL", failed])
	quit(1 if failed else 0)
