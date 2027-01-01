extends SceneTree
## Mission 4 in the whole game (2.9.0): at every restart between the loading bay and the getaway the van stands at the bay,
## free, and drives off; and getting away from the police is made easier for this mission only (a head start, one level
## down after a while, no more than level 2), with everything put back afterwards.
## It never touches the real settings, saves or story slots.
## Run: godot --headless --path . --fixed-fps 60 --script res://tools/story_m4_van_test.gd     (own APPDATA)

const SaveGame = preload("res://scripts/savegame.gd")
const Settings = preload("res://scripts/settings.gd")
const BAY := Vector2(-831.6, -655.8)
const NAMES := ["At the loading bay", "Yard scouted", "Inside Kessling's", "Cash in the van", "Lantern Boys seen off"]
var g
var M
var bad := 0
var n := 0


func _initialize() -> void:
	_run.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	n += 1
	if not ok: bad += 1
	print("  ", "PASS  " if ok else "FAIL  ", what, ("" if more == "" else "   (%s)" % more))


func secs(s: float) -> void:
	for i in ceili(s * Engine.physics_ticks_per_second): await physics_frame


func calm() -> void:
	var t0 := Time.get_ticks_msec()
	while (g.waiting_spawn or g.jobs > 0 or g.model_jobs > 0 or g._col_waiting() > 0) and Time.get_ticks_msec() - t0 < 300000: await process_frame
	await secs(1.0)


func step_of(type: String, name := "") -> int:
	var steps: Array = M.catalog["story_04"].steps
	for i in steps.size():
		if str(steps[i].type) == type and (name == "" or str(steps[i].get("name", "")) == name): return i
	return -1


## Continue from the menu at this checkpoint.
func resume(step: int, inside := "") -> void:
	var s: Dictionary = M.catalog["story_04"].steps[step]
	g.car.set_style("van", Color(-1, 0, 0))
	M._begin(M.catalog["story_04"])
	M.cp = {"step": step, "flags": {"loaded": 1, "take": 900}, "timers": {}, "money": 0, "earned": 0,
		"pos": Vector2(float(s.get("x", BAY.x)), float(s.get("z", BAY.y))), "rules": {}, "markers": {}, "sys": {"inside": inside}}
	M.state = "failed"
	M._from_menu = true
	M.retry()
	M._from_menu = false
	await calm()


func room_for_van() -> bool:
	var b := BoxShape3D.new()
	b.size = Vector3(2.2, 1.2, 5.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = b
	q.collision_mask = 1
	q.exclude = [g.car.get_rid(), g.player.get_rid()]
	var t: Transform3D = g.car.global_transform
	t.origin.y += 1.0
	q.transform = t
	return g.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _van() -> void:
	print("== the van at the bay ==")
	for nm in NAMES:
		await resume(step_of("checkpoint", nm), "warehouse" if nm.begins_with("Inside") else "")
		var v: Vector3 = g.car.global_position
		var off := Vector2(v.x, v.z).distance_to(BAY)
		check("'%s': the van stands at the bay" % nm, off < 3.0 and g.car.damage < 1.0, "%.1f m from it, %s, damage %.0f" % [off, g.car.style, g.car.damage])
		check("  with room round it and level", room_for_van() and g.car.global_transform.basis.y.y > 0.98)
		if nm.begins_with("At the"):
			check("  and he sits at the wheel", g.car_entry.driving())
		elif not nm.begins_with("Inside"):
			var p: Vector3 = g.player.global_position
			check("  and he stands free beside it", not g.car_entry.driving() and g.player._room(p) and Vector2(p.x, p.z).distance_to(BAY) < 20.0, "%.1f, %.1f" % [p.x, p.z])
	g.car_entry.start_in_car()
	await secs(0.5)
	var a: Vector3 = g.car.global_position
	Input.action_press("accelerate")
	await secs(4.0)
	Input.action_release("accelerate")
	check("the van drives off from the bay", g.car.global_position.distance_to(a) > 20.0 and g.car.damage < 1.0, "%.0f m, damage %.0f" % [g.car.global_position.distance_to(a), g.car.damage])
	M.abort(true)


## The step is entered, the chase itself is not driven: what the step does to the police is looked at.
func to_chase() -> void:
	await resume(step_of("checkpoint", "Lantern Boys seen off"))
	g.car_entry.start_in_car()
	g._police_on(true)
	g.wanted.enabled = true
	g.wanted.max_level = 5
	M._enter(step_of("wanted"))
	await secs(0.3)


func _chase() -> void:
	print("== getting away ==")
	var i := step_of("lose_police")
	await to_chase()
	check("the police are after him, level 2", M.step_i == i and g.wanted.level == 2, "step %d, level %d" % [M.step_i, g.wanted.level])
	check("they have not set off yet, nor can they arrest him", not g.police.enabled and not g.police.can_bust)
	for k in 8: g.wanted.note_seen(g.car.global_position); g.wanted.report("hit_police", g.car.global_position)
	check("bumps on the way do not raise it past 2", g.wanted.level == 2, str(g.wanted.level))
	var t := 0.0
	var on := -1.0
	var free := -1.0
	var down := -1.0
	while M.step_i == i and M.state == "running" and t < 120.0:      # in sight all the time, and never stopped by them
		g.police._bust_t = 0.0
		g.wanted.note_seen(g.car.global_position)
		await secs(0.25)
		t += 0.25
		if on < 0.0 and g.police.enabled: on = t
		if free < 0.0 and g.police.can_bust: free = t
		if down < 0.0 and g.wanted.level < 2: down = t
	check("after the head start they come", on > 20.0 and on < 30.0, "after %.0f s" % on)
	check("they can arrest him after a while", free > 20.0 and free < 30.0, "after %.0f s" % free)
	check("chased in sight all the while, they drop back in the end", down > 30.0 and t > 60.0 and t < 90.0 and M.step_i > i, "level down after %.0f s, over after %.0f s" % [down, t])
	check("the rule is as before after it", g.wanted.max_level == 5 and g.police.enabled and g.police.can_bust, str(g.wanted.max_level))
	await to_chase()
	M.fail("test")
	check("a fail in the head start puts the police back", g.wanted.max_level == 5 and g.police.enabled and g.police.can_bust)
	g.wanted.clear()
	await to_chase()
	M.abort(true)
	check("giving up in the head start puts the police back", g.wanted.max_level == 5 and g.police.enabled and g.police.can_bust)
	g.wanted.clear()
	var others := []
	for id in M.catalog:
		for s in M.catalog[id].steps:
			if str(s.type) == "lose_police" and id != "story_04" and (s.has("tire") or s.has("head_start") or s.has("max_level") or s.has("grace")): others.append(id)
	check("no other mission is changed", others.is_empty(), str(others))


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	SaveGame.path = "user://m4_van_test_save.json"
	Settings.slot_prefix = "user://m4_van_test_slot"
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 10: await process_frame
	g.autotest = true
	M = g.missions
	g._start_story(1, true)
	await calm()
	if g.director.active: g.director.skip()
	await secs(0.5)
	M.abort(true)
	await _van()
	await _chase()
	SaveGame.delete_save()
	for i in range(1, 4):
		if FileAccess.file_exists(Settings.slot_path(i)): DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.slot_path(i)))
	print("STORY M4 VAN TEST: %d checks, %d failed" % [n, bad])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad else 0)
