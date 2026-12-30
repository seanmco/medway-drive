extends SceneTree
## The on-foot player in the real town (full game, no screen): sprints along roads and pavements at several places.
## Prints how long each took to stop, time counted as off the ground, and the feet against the drawn pavement.
##   godot --headless --path . --fixed-fps 60 --script res://tools/feet_town.gd -- --autotest --none
var g: Node3D


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	get_root().add_child(g)
	for i in 5: await process_frame
	g.menu.visible = false
	g.playing = true
	g.autotest = true            # (a longer wait for the tiles)
	g.wanted.enabled = false
	g._police_on(false)
	var P: CharacterBody3D = g.player
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var stops := PackedFloat32Array()
	var gaps := PackedFloat32Array()
	var air := 0
	var ticks := 0
	var bad := 0
	var hit_wall := 0
	for spot in [["Rochester High St", -1700, -480], ["East Row", -1560, -200], ["Chatham", -60, 60], ["Luton hill", 600, 1500]]:
		await g._spawn_at(Vector2(spot[1], spot[2]))
		g.traffic.clear()
		g.traffic.set_physics_process(false)
		g.pedestrians.enabled = false
		var segs := PackedFloat32Array()
		print("  at %s, %d tiles, waiting %s, %d ms" % [spot[0], g.tiles.size(), g.waiting_spawn, Time.get_ticks_msec()])
		for t in g.tiles.values():
			if t.has("segs"):
				var s: PackedFloat32Array = t.segs
				for k in range(0, s.size(), 7):
					var m := Vector2(s[k] + s[k + 2], s[k + 1] + s[k + 3]) * 0.5
					if m.distance_to(Vector2(spot[1], spot[2])) < 220.0 and Vector2(s[k], s[k + 1]).distance_to(Vector2(s[k + 2], s[k + 3])) > 4.5:
						segs.append_array(s.slice(k, k + 7))
		var n := segs.size() / 7
		if n == 0:
			print("  %s: no roads" % spot[0])
			continue
		var here := PackedFloat32Array()
		for j in 16:
			var k := rng.randi() % n * 7
			var a := Vector2(segs[k], segs[k + 1])
			var b := Vector2(segs[k + 2], segs[k + 3])
			var d := (b - a).normalized()
			var side: float = [0.0, 0.0, 3.9, -3.9][j % 4]
			var at := a + d * 2.0 + Vector2(-d.y, d.x) * side
			var y := lerpf(segs[k + 5], segs[k + 6], 0.1)
			if j == 0:
				g.car_entry.start_on_foot(Vector3(at.x, y + 0.4, at.y), 0.0)
			P.auto_move = Vector3.ZERO
			P.place(Vector3(at.x, y + 0.4, at.y), atan2(-d.x, -d.y))
			for i in 60: await physics_frame
			P.auto_sprint = true
			P.auto_move = Vector3(d.x, 0, d.y)
			for i in 110:
				await physics_frame
				ticks += 1
				if not P.grounded: air += 1
			var v := Vector2(P.velocity.x, P.velocity.z).length()
			var p0 := P.global_position
			P.auto_move = Vector3.ZERO
			for i in 90:
				await physics_frame
				ticks += 1
				if not P.grounded: air += 1
			if v < 6.4 or P.is_on_wall():
				hit_wall += 1
				continue
			var q := PhysicsRayQueryParameters3D.create(P.global_position + Vector3.UP * 0.6, P.global_position + Vector3.DOWN * 0.6, 1 << 10)
			q.hit_back_faces = true
			var h := P.get_world_3d().direct_space_state.intersect_ray(q)
			if not h.is_empty():
				gaps.append(absf(P.global_position.y - h.position.y))
				if gaps[-1] > 0.02:
					print("  gap %.3f at %s: ground ray %s hits %s, terrain %.2f, paving %.3f" % [gaps[-1], P.global_position, P.ray.is_colliding(), P.ray.get_collider(), Terrain.ground(P.global_position.x, P.global_position.z), h.position.y])
			var s := Vector2(P.global_position.x - p0.x, P.global_position.z - p0.z).length()
			stops.append(s)
			here.append(s)
			if s > 0.75:
				bad += 1
				print("  long stop %.2f m at %s" % [s, p0])
		here.sort()
		print("  %s: %d sprints, stops %.2f to %.2f m" % [spot[0], here.size(), here[0] if here.size() else 0.0, here[-1] if here.size() else 0.0])
	if stops.is_empty():
		quit(1)
		return
	stops.sort()
	gaps.sort()
	print("TOWN %d sprints, %d stopped by a wall; stop median %.2f worst %.2f m, %d over 0.75; off the ground %.1f%%; on pavements %d, feet from the top worst %.3f m" % [
		stops.size(), hit_wall, stops[stops.size() / 2], stops[-1], bad, 100.0 * air / ticks, gaps.size(), gaps[-1] if gaps.size() else NAN])
	quit()
