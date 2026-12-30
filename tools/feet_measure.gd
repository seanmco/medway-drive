extends SceneTree
## Measures the on-foot player (section 9 of PLAN_2_2): slip of planted feet, feet against the drawn ground, stopping and
## turning distances, at a given number of physics steps and frames a second. Add  -- old  for the scripts before 2.2.
##   godot --headless --path . --fixed-fps 60 --script res://tools/feet_measure.gd -- ticks=120 [old]
const Layers = preload("res://scripts/layers.gd")
const Paving = preload("res://scripts/paving.gd")
const DRAWN := 1 << 20

class G extends Node3D:
	var player: CharacterBody3D

var pl: CharacterBody3D
var sk: Skeleton3D
var fb: Array[int] = []
var rec: Array = []            # one entry a frame: [body, ball L, ball R, lift L, lift R]
var on := false
var quiet := false
var out := {}
const TOE := 0.028


func _initialize() -> void:
	_go()


func slab(x0: float, x1: float, z0: float, z1: float, y: float, layer: int, slope := 0.0) -> void:
	var v := PackedVector3Array()
	var h := func(z: float) -> float: return y + slope * (z0 - z)
	var a := Vector3(x0, h.call(z0), z0)
	var b := Vector3(x1, h.call(z0), z0)
	var c := Vector3(x1, h.call(z1), z1)
	var d := Vector3(x0, h.call(z1), z1)
	v.append_array([a, c, b, a, d, c])
	var s := StaticBody3D.new()
	s.collision_layer = layer
	s.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(v)
	cs.shape = sh
	s.add_child(cs)
	get_root().add_child(s)


func drawn(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.DOWN * 0.6, DRAWN)
	var hit := pl.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else NAN


func seen() -> void:
	if not on:
		return
	var e: Array = [pl.figure.global_position]
	for i in fb:
		e.append(sk.global_transform * sk.get_bone_global_pose(i).origin)
	rec.append(e)


## slip: how far a foot moves level while it is down (within 1.5 cm of the ground), a contact at a time.
func report(name: String) -> void:
	var slips := PackedFloat32Array()
	var under := PackedFloat32Array()
	var sweep := 0.0
	for f in 2:
		var from := Vector3.INF
		var worst := 0.0
		var n := 0
		var last := Vector3.INF
		for e: Array in rec:
			var b: Vector3 = e[1 + f]
			var g := drawn(b)
			var gap: float = b.y - g - TOE * pl.figure._k
			var dn: bool = gap < 0.015
			if dn:
				if from == Vector3.INF:
					from = b
					worst = 0.0
					n = 0
				worst = maxf(worst, Vector2(b.x - from.x, b.z - from.z).length())
				n += 1
				under.append(gap)
			elif from != Vector3.INF:
				if n >= 3:
					slips.append(worst)
				from = Vector3.INF
			last = b
		if from != Vector3.INF and n >= 3:
			slips.append(worst)
	slips.sort()
	under.sort()
	var m := slips.size()
	var u := under.size()
	out[name] = [slips[m / 2] if m else 0.0, slips[-1] if m else 0.0]
	print("  %-22s contacts %3d  slip median %5.1f cm  p90 %5.1f  worst %5.1f | foot from ground %5.1f to %4.1f cm" % [name, m,
		100.0 * (slips[m / 2] if m else 0.0), 100.0 * (slips[m * 9 / 10] if m else 0.0), 100.0 * (slips[-1] if m else 0.0),
		100.0 * (under[0] if u else NAN), 100.0 * (under[u * 98 / 100] if u else NAN)])
	rec.clear()


func put(p: Vector3, yaw := 0.0) -> void:
	pl.auto_move = Vector3.ZERO
	pl.crouching = false
	pl.place(p, yaw)
	await secs(0.6)


func secs(t: float) -> void:
	var ticks := roundi(t * Engine.physics_ticks_per_second)
	for i in ticks:
		await physics_frame


func run(name: String, at: Vector3, dir: Vector3, speed_kind: String, t: float) -> void:
	await put(at, atan2(-dir.x, -dir.z))
	pl.auto_sprint = speed_kind == "sprint"
	pl.speed_scale = 1.0
	var mag := 1.0
	if speed_kind == "walk":
		mag = 0.5
	if speed_kind == "crouch":
		pl.control_enabled = true
		pl.crouching = true
		pl.yaw = atan2(-dir.x, -dir.z)
		Input.action_press("move_forward")
	else:
		pl.auto_move = dir * mag
	await secs(0.5)
	rec.clear()
	on = true
	await secs(t)
	on = false
	report(name)
	Input.action_release("move_forward")


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var old := "old" in args
	for a in args:
		if a.begins_with("ticks="):
			Engine.physics_ticks_per_second = int(a.substr(6))
	await process_frame
	var P = load("res://old/player.gd" if old else "res://scripts/player.gd")
	# road at 0, a pavement drawn 0.09 above what cars feel, kerb steps every 6 m, grass, a 1 in 5 hill up and down
	slab(-200, 200, 100, -400, 0.0, Layers.WORLD | DRAWN)
	slab(300, 700, 100, -400, 0.0, Layers.WORLD)
	slab(300, 700, 100, -400, 0.09, Layers.PAVING | DRAWN)
	slab(1000, 1400, 100, -400, 0.0, Layers.TERRAIN | DRAWN, 0.2)
	slab(1600, 2000, 100, -400, 0.0, Layers.TERRAIN | DRAWN, -0.2)
	for k in 40:
		slab(2200, 2600, 100 - k * 12, 94 - k * 12, 0.0, Layers.WORLD | DRAWN)
		slab(2200, 2600, 94 - k * 12, 88 - k * 12, 0.12, Layers.WORLD | DRAWN)
	var cam := Camera3D.new()
	get_root().add_child(cam)
	var g := G.new()
	get_root().add_child(g)
	pl = P.new()
	g.player = pl
	g.add_child(pl)
	pl.setup(g)
	cam.reparent(pl, false)
	cam.position = Vector3(0, 1.6, 3.5)
	cam.current = true
	sk = pl.figure._skel
	fb = [sk.find_bone("LeftToes"), sk.find_bone("RightToes")]
	sk.skeleton_updated.connect(seen)
	print("FEET %s ticks %d" % ["OLD" if old else "NEW", Engine.physics_ticks_per_second])
	var F := Vector3(0, 0, -1)
	for s in [["road", 0.0], ["pavement", 500.0], ["hill up", 1200.0, 21.0], ["hill down", 1800.0, -21.0], ["kerbs", 2400.0]]:
		for k in ["walk", "run", "sprint"]:
			await run("%s %s" % [s[0], k], Vector3(s[1], 0.3 + (s[2] if s.size() > 2 else 0.0), -5.0), F, k, 4.0)
	await run("road crouch", Vector3(0, 0.3, -5), F, "crouch", 4.0)
	# standing on a pavement: body height against the drawn top
	await put(Vector3(500, 0.3, -5))
	print("  standing on a pavement: feet %.1f cm from its top" % [100.0 * (pl.global_position.y - 0.09)])
	# stops, starts, turns
	for k in [["walk", 0.5, false], ["run", 1.0, false], ["sprint", 1.0, true]]:
		await put(Vector3(0, 0.3, 40))
		pl.auto_sprint = k[2]
		on = true
		rec.clear()
		var t_top := 0
		pl.auto_move = F * float(k[1])
		var top: float = {"walk": 1.8, "run": 4.2, "sprint": 6.6}[k[0]]
		while Vector2(pl.velocity.x, pl.velocity.z).length() < top - 0.02 and t_top < 600:
			await physics_frame
			t_top += 1
		await secs(1.0 + 0.13 * randf())
		var p0 := pl.global_position
		pl.auto_move = Vector3.ZERO
		await secs(1.5)
		on = false
		print("  %s: to top speed %.3f s, stops in %.3f m" % [k[0], float(t_top) / Engine.physics_ticks_per_second, p0.distance_to(pl.global_position)])
		report("%s start and stop" % k[0])
	for a in [45.0, 90.0, 135.0, 180.0]:
		await put(Vector3(0, 0.3, 40))
		pl.auto_sprint = true
		pl.auto_move = F
		await secs(1.5)
		var p0 := pl.global_position
		var d := F.rotated(Vector3.UP, deg_to_rad(a))
		pl.auto_move = d
		on = true
		rec.clear()
		var low := 99.0
		var tt := -1.0
		var n := 0
		var carry := 0.0
		for i in int(1.0 * Engine.physics_ticks_per_second):
			await physics_frame
			n += 1
			var hv := Vector2(pl.velocity.x, pl.velocity.z)
			low = minf(low, hv.length())
			if tt < 0.0 and hv.distance_to(Vector2(d.x, d.z) * 6.6) < 0.05:
				tt = float(n) / Engine.physics_ticks_per_second
			var mv := pl.global_position - p0
			carry = maxf(carry, (mv - d * mv.dot(d)).length() if a < 170.0 else mv.dot(F))
		on = false
		print("  sprint turn %3d deg: carries on %.2f m, new speed after %.3f s, slowest %.1f m/s" % [a, carry, tt, low])
		report("sprint turn %d" % a)
	# standing jump
	await put(Vector3(0, 0.3, 40))
	pl.velocity = Vector3.ZERO
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	var hi := 0.0
	for i in Engine.physics_ticks_per_second:
		await physics_frame
		hi = maxf(hi, pl.global_position.y)
	print("  jump height %.3f m" % hi)
	quit()
