extends SceneTree
## Tight spots in the real town: where the player hangs with no key that moves him (his own freeing held off), does R put
## him back on a path, and does he free himself? args: file from to wanted.  line: cx,cz,cy,fx,fy,fz (runs from f past c)
var g: Node3D
var hold := false
var trace := false
func _initialize() -> void:
	physics_frame.connect(func() -> void:
		if hold:
			for k in ["_held", "_near"]: g.player.set(k, 0.0)
			for k in ["_tried", "_tried2"]: g.player.set(k, 0))
	_run.call_deferred()
func missing(c: Vector2, r: float) -> String:
	var o := ""
	for k in g.index:
		var ij: PackedStringArray = str(k).split("_")
		if ij.size() != 2 or not ij[0].is_valid_int(): continue
		if g._rect_dist(int(ij[0]), int(ij[1]), Vector3(c.x, 0, c.y)) > r: continue
		if not g.tiles.has(k) or g.tiles[k].state != "ready": o += str(k) + " "
	return o
func keys(a: Array) -> void:
	for k in ["move_forward", "move_back", "move_left", "move_right", "sprint"]:
		if k in a: Input.action_press(k)
		else: Input.action_release(k)
const WAYS := [["move_back"], ["move_left"], ["move_right"], ["move_forward"], ["move_back", "move_left"], ["move_back", "move_right"], ["move_forward", "move_left"], ["move_forward", "move_right"], ["move_back", "sprint"], ["move_left"], ["move_right"], ["move_forward"]]
## The furthest he gets from where he stands, all ways, up to `enough`.
func far(enough: float) -> float:
	var p: CharacterBody3D = g.player
	var s := p.global_position
	var f := 0.0
	for m: Array in WAYS:
		keys(m)
		for i in 100:
			await physics_frame
			f = maxf(f, Vector2(p.global_position.x - s.x, p.global_position.z - s.z).length())
			if p.global_position.y < s.y - 1.5: f = 9.0
			if trace and i % 12 == 0: print("   %s %d (%.2f,%.2f,%.2f) ground %s below %s puts %d" % [m, i, p.global_position.x, p.global_position.y, p.global_position.z, p.grounded, p.below, p._safe.size()])
			if f > enough:
				keys([])
				return f
	keys([])
	return f
func approach(c: Vector3, fr: Vector3, sprint: bool) -> void:
	var p: CharacterBody3D = g.player
	var u := Vector3(fr.x - c.x, 0, fr.z - c.z)
	var rad := u.length()
	keys([])
	p.place(fr + Vector3(0, 0.05, 0), atan2(u.x, u.z))
	p.crouching = false
	for i in 10: await physics_frame
	keys(["move_forward", "sprint"] if sprint else ["move_forward"])
	for i in int(120 * (rad + 2.5) / (6.0 if sprint else 3.8)) + 90: await physics_frame
	keys([])
	for i in 60: await physics_frame
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var rows := FileAccess.get_file_as_string(a[0]).strip_edges().split("\n")
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.menu.visible = false
	g.playing = true
	g.load_r = 200.0
	g.unload_r = 400.0
	g.pedestrians.max_count = 0
	g.wanted.enabled = false
	var lc := Vector2.INF
	var last_key := ""
	var tot := {"spots": 0, "r_out": 0, "self_out": 0, "tried": 0}
	for r in range(int(a[1]), mini(int(a[2]), rows.size())):
		if tot.spots >= int(a[3]): break
		var w := rows[r].split(",")
		if w[0] + "," + w[1] == last_key: continue       # one spot a place
		var c := Vector3(float(w[0]), float(w[2]), float(w[1]))
		var fr := Vector3(float(w[3]), float(w[4]), float(w[5]))
		if lc == Vector2.INF or lc.distance_to(Vector2(c.x, c.z)) > 30.0:
			lc = Vector2(c.x, c.z)
			g._spawn_at(lc)
			var t0 := Time.get_ticks_msec()
			for i in 30: await process_frame
			while missing(lc, 90.0) != "" and Time.get_ticks_msec() - t0 < 150000: await process_frame
			for i in 60: await process_frame
			if missing(lc, 90.0) != "":
				print("NOTLOADED %d" % r)
				continue
		g.waiting_spawn = false
		g.load_screen.visible = false
		g.car.collision_layer = 0
		g.traffic.clear()
		g.traffic.set_physics_process(false)
		var p: CharacterBody3D = g.player
		if g.car_entry.driving(): g.car_entry.start_on_foot(fr + Vector3(0, 0.05, 0), 0.0)
		tot.tried += 1
		for sprint in [true, false]:
			hold = true
			await approach(c, fr, sprint)
			var at := p.global_position
			var f0: float = await far(0.4)
			if f0 > 0.4: continue
			last_key = w[0] + "," + w[1]
			tot.spots += 1
			at = p.global_position
			# R
			var why: String = g.unstick.refused()
			for d in [true, false]:
				var e := InputEventKey.new()
				e.physical_keycode = KEY_R
				e.keycode = KEY_R
				e.pressed = d
				Input.parse_input_event(e)
				Input.flush_buffered_events()
				await physics_frame
			await process_frame
			for i in 30: await physics_frame
			var b := p.global_position
			var msg: String = g.msg_lbl.text if g.msg_lbl.visible else ""
			var f1: float = await far(1.5)
			var ok: bool = b.distance_to(at) > 0.3 and f1 > 1.5
			if ok: tot.r_out += 1
			# by himself
			hold = false
			await approach(c, fr, sprint)
			trace = a.size() > 4
			if trace: print("  trace row %d" % r)
			var f2: float = await far(1.5)
			if trace:
				keys([])
				for i in 120: await physics_frame
				print("   1 s later (%.2f,%.2f,%.2f) ground %s" % [p.global_position.x, p.global_position.y, p.global_position.z, p.grounded])
			trace = false
			var a2 := p.global_position
			if f2 > 1.5: tot.self_out += 1
			print("SPOT %d (%s) %s hangs (%.2f,%.2f,%.2f) moves %.2f | R %s '%s' put %.1f m, then walks %.1f, ground %s | himself %s %.1f" % [r, last_key, "sprint" if sprint else "run", at.x, at.y, at.z, f0, "OUT" if ok else "NOT OUT", why + msg, b.distance_to(at), f1, p.grounded, "OUT" if f2 > 1.5 else "NOT OUT", f2])
			break
	print("TIGHT ", tot)
	quit()