extends SceneTree
## Falls through the ground at known tight spots: runs in, tries every way, as a player would. args: file from to.  line: cx,cz,cy,fx,fy,fz (runs from f past c)
var g: Node3D
var hold := false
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
	var tot := {"runs": 0, "fell": 0, "held": 0}
	for r in range(int(a[1]), mini(int(a[2]), rows.size())):
		var w := rows[r].split(",")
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
		for sprint in [true, false]:
			tot.runs += 1
			await approach(c, fr, sprint)
			var low := minf(fr.y, c.y) - 2.5
			var fell := p.global_position.y < low
			var s := p.global_position
			var f := 0.0
			for m: Array in WAYS.slice(0, 8):
				if fell or f > 5.0: break
				keys(m)
				for i in 100:
					await physics_frame
					f = maxf(f, Vector2(p.global_position.x - s.x, p.global_position.z - s.z).length())
					if p.global_position.y < low:
						fell = true
						break
			keys([])
			if fell: tot.fell += 1
			elif f < 0.4: tot.held += 1
			print("F %d %s %s from (%.2f,%.2f,%.2f) at (%.2f,%.2f,%.2f) moved %.2f" % [r, "sprint" if sprint else "run", "FELL" if fell else ("HELD" if f < 0.4 else "ok"), fr.x, fr.y, fr.z, p.global_position.x, p.global_position.y, p.global_position.z, f])
			if fell:
				await g.get_tree().create_timer(0.1).timeout
	print("FALLS ", tot)
	quit()
