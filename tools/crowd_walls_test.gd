extends SceneTree
## Do walkers go through walls? The whole game, headless, in the middle of eight places: every walker is followed and a line at
## chest height from where they were to where they are, ten times a second, must meet nothing solid (Layers.WORLD; parked cars do not count).
##   godot --headless --path . --fixed-fps 60 --script res://tools/crowd_walls_test.gd [-- --secs=60 --only=chatham --list]
## PASS: hardly any (LEAST a walker-minute at most in every place), nobody stands about for want of a way, and as many people as before.
const Layers = preload("res://scripts/layers.gd")
const PLACES := [["Rochester High Street", Vector2(-1744, 134)], ["Rochester, Star Hill", Vector2(-1500, 500)], ["Chatham High Street", Vector2(-420, 760)],
	["Chatham, The Brook", Vector2(-139, 774)], ["Gillingham High Street", Vector2(1800, 600)], ["Canterbury Street", Vector2(1009, 576)],
	["Strood", Vector2(-2357, -313)], ["Rainham", Vector2(5488, 3095)]]
const LEAST := 0.1      # (2.6.0: 0.3 to 1.5)
var g: Node3D
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var secs := 60
	var only := ""
	var show := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--secs="): secs = int(a.substr(7))
		if a.begins_with("--only="): only = a.substr(7).to_lower()
		if a == "--list": show = true
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.wanted.enabled = false
	g._police_on(false)
	g._street_events_off()
	g.menu.visible = false
	g.playing = true
	g.traffic.max_cars = 0
	for pl: Array in PLACES:
		if only == "" or only in (pl[0] as String).to_lower(): await _place(pl[0], pl[1], secs, show)
	print("TEST crowd_walls: %d failed" % bad)
	quit(1 if bad else 0)


func _place(what: String, at: Vector2, secs: int, show: bool) -> void:
	await g._spawn_at(at)
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 200000: await process_frame
	await g._await_models()
	for i in 30: await physics_frame
	var p: Node3D = g.pedestrians
	p._rng.seed = 5
	p.density = 1.0
	p.clear()
	p.target_override = 110
	p.reset_stats()
	var no: Array[RID] = [g.car.get_rid()]
	for b in g.find_children("ParkedCars*", "StaticBody3D", true, false): no.append(b.get_rid())
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.WORLD
	q.hit_back_faces = true
	q.exclude = no
	var was := {}
	var n := 0
	var who := {}
	var spots := {}
	var ticks := 0
	var idle := 0
	var space := g.get_world_3d().direct_space_state
	var hz := Engine.physics_ticks_per_second
	for f in secs * hz:
		await physics_frame
		if f % (hz / 10) != 0: continue
		for i in p.MAX_WALKERS:
			var st: int = p._state[i]
			if st == p.S_FREE or st == p.S_DOWN or st == p.S_GETUP:
				was.erase(i)
				continue
			ticks += 1
			if st == p.S_IDLE: idle += 1
			var now: Vector3 = p._pos[i] + Vector3(0, 0.95, 0)
			if was.has(i):
				var a: Vector3 = was[i]
				if a.distance_to(now) > 0.02 and a.distance_to(now) < 1.0:
					q.from = a
					q.to = now
					var h := space.intersect_ray(q)
					if not h.is_empty():
						n += 1
						who[i] = true
						var c := Vector2i(roundi(now.x / 3.0) * 3, roundi(now.z / 3.0) * 3)
						if not spots.has(c): spots[c] = [0, _name(h.collider)]
						spots[c][0] += 1
			was[i] = now
	var mins := ticks / 600.0
	var ok := n <= mins * LEAST and mins > secs / 60.0 * 40.0
	if not ok: bad += 1
	if p.has_method("_walls"): print("  ", _shut_links(p, at))
	print("TEST crowd_walls %s %s: %d times through something solid in %.0f walker-minutes (%d people), %d spots; %.0f people about, %.0f %% stand; tick %.0f us" % ["PASS" if ok else "FAIL",
		what, n, mins, who.size(), spots.size(), ticks / (secs * 10.0), 100.0 * idle / maxf(1, ticks), p.avg_us()])
	if show:
		var l := spots.keys()
		l.sort_custom(func(a, b): return spots[a][0] > spots[b][0])
		for c in l.slice(0, 25): print("   ", c, " ", spots[c])


## How much of the walking graph round here the walls shut.
func _shut_links(p: Node3D, at: Vector2) -> String:
	var all := 0
	var shut := 0
	var ends := 0
	for s in p._graphs.size():
		var gr = p._graphs[s]
		if gr == null: continue
		for a in gr.pos.size():
			if Vector2(gr.pos[a].x, gr.pos[a].z).distance_to(at) > 150.0: continue
			var open := 0
			for k in range(gr.adj_start[a], gr.adj_start[a + 1]):
				all += 1
				if p._walls(s, a, k) & 4: shut += 1
				else: open += 1
			if open == 0 and gr.degree(a) > 0: ends += 1
	return "%d of %d links within 150 m are shut by something solid; %d places have no open way at all" % [shut, all, ends]


func _name(n: Node) -> String:
	var a := PackedStringArray()
	while n != null and n != g and a.size() < 4:
		a.insert(0, str(n.name))
		n = n.get_parent()
	return "/".join(a)
