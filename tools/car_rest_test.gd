extends SceneTree
## A car put down on a hill stands still until the player drives (car.gd `rest`, set by main.gd when a spawn ends).
##   godot --headless --path . --script res://tools/car_rest_test.gd     (own APPDATA)
## The steepest ordinary roads near Chatham: 6 s with the hold, 6 s without it for comparison, then off with the throttle.

var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST rest %s %s %s" % [name, "PASS" if ok else "FAIL", d])


func ticks(n: int) -> void:
	for i in n: await physics_frame


func _run() -> void:
	var g: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	while not g.nav.ready: await process_frame
	g.traffic.max_cars = 0
	var hills := []
	for e in g.nav.e_a.size():
		if g.nav.e_cls[e] != 3 or g.nav.e_len[e] < 90.0: continue
		for k in range(g.nav.e_p0[e], g.nav.e_p0[e] + g.nav.e_pn[e] - 1):
			var a: Vector2 = g.nav.pts[k]
			var b: Vector2 = g.nav.pts[k + 1]
			var p := (a + b) * 0.5
			if a.distance_to(b) < 25.0 or p.distance_to(Vector2(-277, 1500)) > 1500.0: continue
			hills.append([absf(Terrain.ground(a.x, a.y) - Terrain.ground(b.x, b.y)) / a.distance_to(b), p])
	hills.sort_custom(func(x, y) -> bool: return x[0] > y[0])
	var done := 0
	var last := []
	for h in hills:
		if done >= 5 or last.any(func(q) -> bool: return q.distance_to(h[1]) < 250.0): continue
		last.append(h[1])
		done += 1
		g._start_at(h[1], "Hill")
		while g.waiting_spawn: await process_frame
		var c = g.car
		await ticks(240)              # it is put down 0.7 m up and settles
		var at: Vector3 = c.global_position
		await ticks(720)
		var moved: float = c.global_position.distance_to(at)
		var pitch := rad_to_deg(asin(c.fwd().y))
		check("hill %d held" % done, moved < 0.03 and c.rest, "slope %.1f deg, moved %.3f m in 6 s" % [pitch, moved])
		c.rest = false
		at = c.global_position
		await ticks(720)
		print("     without the hold: moved %.2f m in 6 s" % c.global_position.distance_to(at))
		c.rest = true
		await ticks(60)
		at = c.global_position
		Input.action_press("accelerate")
		await ticks(240)
		Input.action_release("accelerate")
		check("hill %d drives off" % done, not c.rest and c.global_position.distance_to(at) > 2.0, "%.1f m in 2 s" % c.global_position.distance_to(at))
	c_reverse(g)
	await ticks(600)
	Input.action_release("brake")
	check("the brake key backs away from the hold", not g.car.rest and g.car.linear_velocity.dot(g.car.fwd()) < -1.0, "%.1f m/s" % g.car.linear_velocity.dot(g.car.fwd()))
	print("TEST car rest %s" % ("PASS" if bad == 0 else "FAIL %d" % bad))
	quit(1 if bad > 0 else 0)


func c_reverse(g: Node) -> void:
	g.car.linear_velocity = Vector3.ZERO
	g.car.rest = true
	await ticks(120)
	Input.action_press("brake")
