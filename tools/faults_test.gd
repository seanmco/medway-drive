extends SceneTree
## The places cured after 2.2.0 (docs: small faults), walked and driven both ways in the whole game, and R on foot near Key Street.
##   godot --headless --fixed-fps 60 --path . --script res://tools/faults_test.gd -- [part of a name]
## Every place fails at least one way on 2.2.0. exit 1 when one fails.
const WALKS := [
	["station footbridge", [[13504.0, 12.6, 4322.7], [13505.9, 12.6, 4323.7], [13506.3, 12.6, 4322.6], [13508.8, 17.6, 4316.6], [13509.2, 17.6, 4315.8], [13510.0, 17.6, 4315.2], [13511.5, 17.6, 4315.4], [13519.8, 17.6, 4318.8], [13520.8, 17.6, 4319.6], [13521.1, 17.6, 4320.6], [13520.95, 17.6, 4321.55], [13517.2, 12.7, 4330.4], [13517.4, 12.6, 4332.3], [13523.4, 12.6, 4335.1]]],
	["beside the footbridge", [[13524.5, 12.5, 4304.0], [13524.5, 12.5, 4315.0], [13524.5, 12.5, 4326.0]]],
	["Victoria Bridge", [[1340.0, 37.4, 376.0], [1344.1, 37.3, 377.2], [1345.6, 37.7, 379.3], [1346.7, 37.8, 381.4], [1350.0, 38.0, 387.2], [1354.1, 38.4, 394.2]]],
	["Miller Way", [[-1546.5, 22.4, -2068.6], [-1547.9, 22.6, -2070.2], [-1550.0, 23.0, -2070.6], [-1553.7, 23.0, -2067.1]]],      # (a car stands parked east of here)
	["lawn by Maidstone Road", [[-1927.0, 32.0, 1088.0], [-1930.0, 32.3, 1094.0], [-1931.2, 32.7, 1100.0], [-1930.9, 33.0, 1108.0]]],
	# the three ways through under the fronts of Rochester High Street (blind recesses until 2.5.0)
	["Eastgate Court", [[-1628.0, 5.6, 358.5], [-1631.3, 5.3, 359.4], [-1634.3, 5.3, 361.2], [-1638.5, 5.4, 364.0], [-1642.7, 5.4, 366.7], [-1649.4, 5.8, 370.5]]],
	["Bourne Court", [[-1351.0, 5.3, 599.5], [-1349.6, 5.3, 597.3], [-1348.3, 5.3, 595.6], [-1345.6, 5.3, 592.1], [-1343.0, 5.2, 588.6], [-1339.0, 5.1, 583.2], [-1335.0, 4.9, 577.8]]],
	["Lyon Court", [[-1399.3, 5.1, 564.3], [-1398.0, 5.1, 562.3], [-1395.3, 5.1, 558.1], [-1394.0, 5.1, 556.0], [-1391.6, 5.1, 552.6], [-1389.2, 5.2, 549.3], [-1388.2, 5.2, 547.9], [-1384.2, 5.2, 542.8]]],
]
const DRIVES := [
	# (over the path beside the road, once 0.6 to 0.9 m too high: it ran further south until the blue yard wall came to stand there. This is the
	# open end of that wall, and the way out for a car behind it. With the old heights of the path the car stops at (-121.9, 823.1).)
	["verge at The Brook", [[-109.5, 4.9, 829.0], [-115.0, 4.8, 826.6], [-120.2, 4.8, 824.0], [-125.0, 4.7, 821.4], [-132.5, 4.4, 818.0]]],
	["lane by Maidstone Road", [[-1927.0, 32.0, 1088.0], [-1930.0, 32.3, 1094.0], [-1931.2, 32.7, 1100.0], [-1930.9, 33.0, 1108.0]]],
	["beside the footbridge", [[13526.0, 12.5, 4300.0], [13526.0, 12.5, 4328.0]]],
]
var g: Node3D
var here := Vector2.INF
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _line(a: Array) -> Array[Vector3]:
	var o: Array[Vector3] = []
	for i in a.size():
		var p := Vector3(a[i][0], a[i][1], a[i][2])
		if i > 0:
			var q := o[-1]
			var n := maxi(1, ceili(q.distance_to(p)))
			for k in range(1, n): o.append(q.lerp(p, float(k) / n))
		o.append(p)
	return o


func _go(p: Vector3) -> void:
	if here.distance_to(Vector2(p.x, p.z)) > 250.0:
		here = Vector2(p.x, p.z)
		await g._spawn_at(here)
		var t0 := Time.get_ticks_msec()
		while g.waiting_spawn and Time.get_ticks_msec() - t0 < 200000: await process_frame
		for i in 40: await process_frame
	await g._await_models()      # (they are solid too: without them every way through a building is open)
	g.traffic.max_cars = 0
	g.traffic.clear()


func _say(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("TEST faults %s %s" % ["PASS" if ok else "FAIL", what])


func _walk(w: Array[Vector3]) -> String:
	var p: CharacterBody3D = g.player
	g.car_entry.start_on_foot(w[0] + Vector3(0, 0.25, 0), 0.0)
	g.car.collision_layer = 0
	for i in 20: await physics_frame
	var k := 0
	var still := 0
	var out := "too slow"
	for i in 60 * 90:
		var q := Vector2(p.global_position.x, p.global_position.z)
		while k < w.size() - 1 and q.distance_to(Vector2(w[k].x, w[k].z)) < 0.6: k += 1
		if k == w.size() - 1 and q.distance_to(Vector2(w[k].x, w[k].z)) < 0.8:
			out = ""
			break
		p.auto_move = Vector3(w[k].x - q.x, 0, w[k].z - q.y).normalized() * 0.6
		await physics_frame
		still = still + 1 if q.distance_to(Vector2(p.global_position.x, p.global_position.z)) < 0.01 else 0
		if still > 45 or absf(p.global_position.y - w[k].y) > 2.5:
			out = "%s at %.1v" % ["stopped" if still > 45 else "fell or rose", p.global_position]
			break
	p.auto_move = Vector3.ZERO
	g.car_entry.start_in_car()
	g.car.collision_layer = 1
	return out


func _drive(w: Array[Vector3]) -> String:
	var c = g.car
	var d0 := Vector3(w[1].x - w[0].x, 0, w[1].z - w[0].z).normalized()
	c.auto_input = true
	c.freeze = false
	c.place(w[0] + Vector3(0, 0.6, 0), d0)
	for i in 40: await physics_frame
	var out := "too slow"
	var k := 1
	var stuck := 0
	for i in 60 * 30:
		var p: Vector3 = c.global_position
		var q := Vector2(p.x, p.z)
		while k < w.size() - 1 and q.distance_to(Vector2(w[k].x, w[k].z)) < 4.5: k += 1
		if q.distance_to(Vector2(w[-1].x, w[-1].z)) < 3.5:
			out = ""
			break
		var f: Vector3 = c.fwd()
		var d := Vector2(w[k].x - p.x, w[k].z - p.z).normalized()
		c.steer_in = clampf(atan2(f.z * d.x - f.x * d.y, f.x * d.x + f.z * d.y) * 2.5, -1.0, 1.0)
		var v: float = c.linear_velocity.length()
		c.throttle_in = 0.6 if v < 4.5 else 0.0
		c.brake_in = 0.0
		await physics_frame
		stuck = stuck + 1 if v < 0.4 and i > 60 else 0
		if stuck > 150 or c.global_transform.basis.y.y < 0.4 or absf(p.y - w[k].y) > 3.0:
			out = "stopped, over or fallen at %.1v" % p
			break
	c.throttle_in = 0.0
	c.steer_in = 0.0
	c.auto_input = false
	return out


## Wedged by the slip road under Key Street he was put on a path 16 to 38 m off, or nowhere at all.
func _key() -> void:
	for a: Array in [[11762.0, 21.8, 4850.0], [11775.0, 22.2, 4842.0], [11702.0, 20.1, 4893.0]]:
		var at := Vector3(a[0], a[1], a[2])
		await _go(at)
		var p: CharacterBody3D = g.player
		g.car_entry.start_on_foot(at + Vector3(0, 0.3, 0), 0.0)
		g.car.collision_layer = 0
		for i in 40: await physics_frame
		at = p.global_position
		var e := InputEventKey.new()
		e.keycode = KEY_R
		e.physical_keycode = KEY_R
		e.pressed = true
		g.unstick.press(e)
		var d := at.distance_to(p.global_position)
		for i in 30: await physics_frame
		_say(d > 1.5 and d < 12.0 and p.grounded and p._way_out(p.global_position), "R at %.1v moves him %.1f m" % [at, d])
		g.car_entry.start_in_car()
		g.car.collision_layer = 1


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var only := a[0] if a.size() > 0 else ""
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.menu.visible = false
	g.playing = true
	for kind in 2:
		for r: Array in [WALKS, DRIVES][kind]:
			if only != "" and not only in r[0]: continue
			var w := _line(r[1])
			await _go(w[w.size() / 2])
			for back in 2:
				var why: String = (await _drive(w)) if kind else (await _walk(w))
				_say(why == "", "%s %s %s %s" % ["drive" if kind else "walk", r[0], "back" if back else "there", why])
				w.reverse()
	if only == "" or only in "Key Street":
		await _key()
	print("TEST faults: %s" % ("all PASS" if bad == 0 else "%d FAIL" % bad))
	quit(1 if bad else 0)