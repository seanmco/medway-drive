extends SceneTree
## Continue (2.7.0): the car is as damaged as it was saved, in the car and on foot, and free-roam money is not lost when
## the story slot named in the save has no file yet. It starts the whole game and really spawns.
## It never touches the real settings, saves or story slots (all are redirected).
## Run: godot --headless --path . --fixed-fps 30 --script res://tools/continue_test.gd

const SaveGame = preload("res://scripts/savegame.gd")
const Settings = preload("res://scripts/settings.gd")
const AT := Vector2(700, -80)
var g
var bad := 0
var n := 0


func _initialize() -> void:
	_run.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	n += 1
	if not ok: bad += 1
	print("  ", "PASS  " if ok else "FAIL  ", what, ("" if more == "" else "   (%s)" % more))


func _slot(money: int, time: String) -> void:
	var p := Settings.slot_path(2)
	if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	if time == "": return
	var s := Settings.new_save()
	s.money = money
	s.time = time
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(JSON.stringify(s))


## A save as the game writes it, with these things in it.
func _save(on_foot: bool, damage: float, money: int, at: String) -> void:
	var d := {"version": 1, "saved_at": at, "place": {"x": AT.x, "y": 0.0, "z": AT.y, "yaw": 1.0, "name": "Brompton"}, "on_foot": on_foot,
		"car": {"style": "golf", "paint": [0.1, 0.4, 0.2], "damage": damage, "mods": {}, "lockup_parts": false}, "hour": 13.0, "money": money,
		"free_roam": true, "story": {"slot": 2, "mission": 0, "checkpoint": 0, "done": []}, "weapons": {"inv": {}, "current": ""},
		"inventory": {"free": {}, "story": {}}, "trials": {}, "play_seconds": 5}
	var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))


func _go() -> void:
	g._continue_game()
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 240000:
		await process_frame
	for i in 20: await process_frame


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	SaveGame.path = "user://continue_test_save.json"
	Settings.slot_prefix = "user://continue_test_slot"
	_slot(0, "")
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 10: await process_frame
	g.autotest = true        # (a longer wait for the tiles, no writing of settings)
	print("== in the car, 37 damage, slot never written ==")
	_save(false, 37.0, 777, "2026-01-01T10:00:00")
	await _go()
	check("the spawn has ended", not g.waiting_spawn)
	check("the player sits in the car", g.car_entry.driving())
	check("the car has the saved damage", absf(g.car.damage - 37.0) < 0.5 and not g.car.wrecked, str(g.car.damage))
	check("the money of the save is there", g.missions.money() == 777, str(g.missions.money()))
	print("== on foot, 62 damage ==")
	_save(true, 62.0, 555, "2026-01-01T10:00:00")
	await _go()
	check("the player is on foot", not g.waiting_spawn and not g.car_entry.driving())
	check("the car beside them has the saved damage", absf(g.car.damage - 62.0) < 0.5 and not g.car.wrecked, str(g.car.damage))
	check("the money of the save is there", g.missions.money() == 555, str(g.missions.money()))
	print("== a slot with a file ==")
	_slot(4000, "2026-01-02T10:00:00")
	_save(false, 0.0, 100, "2026-01-01T10:00:00")
	await _go()
	check("a slot written later than the save wins, as before", g.missions.money() == 4000, str(g.missions.money()))
	check("an undamaged car comes back undamaged", g.car.damage < 0.5, str(g.car.damage))
	_slot(4000, "2026-01-02T10:00:00")
	_save(false, 20.0, 100, "2026-01-03T10:00:00")
	await _go()
	check("a save later than the slot wins, as before", g.missions.money() == 100, str(g.missions.money()))
	check("20 damage", absf(g.car.damage - 20.0) < 0.5, str(g.car.damage))
	print("== after that, another start ==")
	await g._spawn_at(AT + Vector2(5, 5))
	check("a new start has a whole car, not the damage of the save", not g.waiting_spawn and g.car.damage < 0.5, str(g.car.damage))
	SaveGame.delete_save()
	_slot(0, "")
	print("CONTINUE TEST: %d checks, %d failed" % [n, bad])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad else 0)
