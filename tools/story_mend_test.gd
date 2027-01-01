extends SceneTree
## Story mends of 2.8.0, in the whole game with real spawns: Continue goes on with a story mission or a side job from its last
## checkpoint (new saves and those of 2.7.1), leaving for the menu keeps it, giving up drops it; nobody harms or arrests Sam in a
## scene; the car stands at the station after a restart; the job's prompt goes first and the boot's is at the boot; the
## objective keeps clear of the sat nav sign. It never touches the real settings, saves or story slots.
## Run: godot --headless --path . --fixed-fps 60 --script res://tools/story_mend_test.gd [-- --only=<part>]     (own APPDATA)

const SaveGame = preload("res://scripts/savegame.gd")
const Settings = preload("res://scripts/settings.gd")
const CP := 9                  # story_01 "Behind the wheel"
var g
var M
var bad := 0
var n := 0
var only := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.substr(7)
	_run.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	n += 1
	if not ok: bad += 1
	print("  ", "PASS  " if ok else "FAIL  ", what, ("" if more == "" else "   (%s)" % more))


func part(name: String) -> bool:
	if only != "" and only != name: return false
	print("== %s ==" % name)
	return true


func secs(s: float) -> void:
	for i in ceili(s * Engine.physics_ticks_per_second): await physics_frame


func loaded() -> void:
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 300000: await process_frame
	await secs(0.5)


func id_now() -> String:
	return str(M.active.get("id", ""))


## A fresh story in slot 1, at the wheel just past "Behind the wheel".
func to_wheel() -> void:
	g._start_story(1, true)
	await loaded()
	if g.director.active: g.director.skip()
	await secs(0.5)
	g.car_entry.start_in_car()
	await secs(0.2)
	M._enter(CP)
	await secs(0.5)


func at_station(l: String) -> void:
	var c: Vector3 = g.car.global_position
	var f: Vector3 = g.car.fwd()
	var h := deg_to_rad(140.0)
	check(l + ": the car stands at the station as at the start", Vector2(c.x + 2044.2, c.z + 702.8).length() < 1.5 and Vector2(f.x, f.z).dot(Vector2(-sin(h), -cos(h))) > 0.95, "%.1f, %.1f" % [c.x, c.z])


func _continue() -> void:
	g._continue_game()
	await loaded()
	await secs(0.5)


func _story() -> void:
	await to_wheel()
	check("the checkpoint is passed", M.step_i == 11, str(M.step_i))
	g.car.damage = 31.0
	M._set_money(123)
	g.daynight.set_hour(20.5)
	check("the game can be saved here", SaveGame.can_save(g) and SaveGame.save(g))
	g._quit_to_menu()
	await secs(0.3)
	await _continue()
	check("saved, menu, Continue: the mission goes on", id_now() == "story_01" and M.state == "running" and M.step_i == 11, "%s %s %d" % [id_now(), M.state, M.step_i])
	at_station("Continue")
	check("he sits in the car", g.car_entry.driving())
	check("the money", M.money() == 123, str(M.money()))
	check("the damage", absf(g.car.damage - 31.0) < 1.0, str(g.car.damage))
	check("the time of day", absf(g.daynight.hour - 20.5) < 0.2, str(g.daynight.hour))
	check("story mode, the story's kit", g.inventory.story_mode == true)
	# the car wrecked: J
	g.car.damage = 100.0
	g.car.wrecked = true
	await secs(0.6)
	check("a wreck fails it", M.state == "failed", M.fail_reason)
	M.retry()
	await loaded()
	check("a retry has a whole car", g.car.damage < 1.0, str(g.car.damage))
	at_station("Retry")
	# leave without saving: the slot has it
	g._quit_to_menu()
	await secs(0.3)
	check("the menu keeps the checkpoint in the slot", str(Settings.load_slot(1).resume.get("id", "")) == "story_01")
	g._start_story(1, false)
	await loaded()
	check("Story, Slot 1: the mission goes on", id_now() == "story_01" and M.step_i == 11, "%s %d" % [id_now(), M.step_i])
	# the window's cross
	M._set_money(77)
	M.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check("closing the window keeps job and money", str(Settings.load_slot(1).resume.get("id", "")) == "story_01" and int(Settings.load_slot(1).money) == 77)
	# give it up on purpose
	var e := InputEventAction.new()
	e.action = "mission_abandon"
	e.pressed = true
	check("Backspace gives it up", M.handle_input(e) and id_now() == "" and Settings.load_slot(1).resume.is_empty())
	SaveGame.save(g)
	g._quit_to_menu()
	await _continue()
	check("given up: Continue brings Sam back without it", id_now() == "" and not g.waiting_spawn and g.car_entry.driving())


func _side() -> void:
	# a story left at its checkpoint, then free roam with a side job: neither takes the other's place
	await to_wheel()
	g._quit_to_menu()
	await secs(0.2)
	g._start_at(Vector2(-2146.0, -390.0), "Strood")
	await loaded()
	M.start("parcel_strood", true)
	var c := -1
	for i in M.active.steps.size():
		if c < 0 and str(M.active.steps[i].type) == "checkpoint": c = i
	M._enter(c)
	await secs(0.5)
	var at: int = M.step_i
	check("the job is past its checkpoint", at > c, "%d, checkpoint %d" % [at, c])
	M._set_money(500)
	g.car.damage = 12.0
	check("it can be saved", SaveGame.can_save(g) and SaveGame.save(g))
	g._quit_to_menu()
	await secs(0.2)
	await _continue()
	check("Continue goes on with the side job", id_now() == "parcel_strood" and M.state == "running" and M.step_i == at, "%s %d" % [id_now(), M.step_i])
	check("in free roam", g.inventory.story_mode == false)
	check("its money and damage", M.money() == 500 and absf(g.car.damage - 12.0) < 1.0, "%d %.1f" % [M.money(), g.car.damage])
	check("the story's checkpoint is still in its slot", str(Settings.load_slot(1).resume.get("id", "")) == "story_01")
	M.abort(true)
	SaveGame.save(g)
	g._quit_to_menu()
	await _continue()
	check("given up: gone", id_now() == "")
	check("the story's checkpoint is still there", str(Settings.load_slot(1).resume.get("id", "")) == "story_01")
	g._quit_to_menu()
	g._start_story(1, false)
	await loaded()
	check("and the story goes on from it", id_now() == "story_01" and M.step_i == 11, "%s %d" % [id_now(), M.step_i])


## Files as 2.5.0 to 2.7.1 wrote them.
func _write(slot_resume: Dictionary, free: bool, on_foot := false) -> void:
	var s := Settings.new_save()
	s.money = 60
	s.resume = slot_resume
	s.time = "2026-12-30T10:00:00"
	var f := FileAccess.open(Settings.slot_path(1), FileAccess.WRITE)
	f.store_string(JSON.stringify(s))
	f.close()
	var d := {"version": 1, "saved_at": "2026-12-30T10:00:05", "place": {"x": 672.0, "y": 0.0, "z": 21.0, "yaw": 1.0, "name": "Brompton"}, "on_foot": on_foot,
		"car": {"style": "golf", "paint": [0.1, 0.4, 0.2], "damage": 22.0, "mods": {}, "lockup_parts": false}, "hour": 9.0, "money": 60,
		"free_roam": free, "story": {"slot": 1, "mission": 0, "checkpoint": 9, "done": []}, "weapons": {"inv": {}, "current": ""},
		"inventory": {"free": {}, "story": {}}, "trials": {}, "play_seconds": 5}
	f = FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


func _old() -> void:
	var r := {"id": "story_01", "step": CP, "flags": {"holdall": 0, "boot": 1}, "timers": {}, "money": 60, "earned": 0, "x": -2044.2, "z": -702.8,
		"rules": {"car_destroyed": true}, "markers": {}, "sys": {"spans": {}, "inside": "", "alarms": 0, "wanted_seen": false, "chal": []}}
	_write(r, false)
	await _continue()
	check("a story save of 2.7.1 goes on", id_now() == "story_01" and M.step_i == 11, "%s %d" % [id_now(), M.step_i])
	check("its money, damage and hour", M.money() == 60 and absf(g.car.damage - 22.0) < 1.0 and absf(g.daynight.hour - 9.0) < 0.2, "%d %.1f %.2f" % [M.money(), g.car.damage, g.daynight.hour])
	g._quit_to_menu()
	_write({}, false, true)
	await _continue()
	check("a save on foot between missions: Sam where he was, no mission", id_now() == "" and not g.car_entry.driving() and Vector2(g.player.global_position.x - 672.0, g.player.global_position.z - 21.0).length() < 15.0, str(g.player.global_position))
	g._quit_to_menu()
	_write(r, true)
	await _continue()
	check("an old free-roam save does not start the story's mission", id_now() == "" and g.car_entry.driving(), id_now())
	g._quit_to_menu()
	var pm: Dictionary = M.catalog["parcel_strood"]
	var c := -1
	for i in pm.steps.size():
		if c < 0 and str(pm.steps[i].type) == "checkpoint": c = i
	_write({"id": "parcel_strood", "step": c, "flags": {}, "timers": {}, "money": 60, "earned": 0, "x": pm.start.x, "z": pm.start.z, "rules": {}, "markers": {}, "sys": {}}, true)
	await _continue()
	check("an old free-roam save on a side job goes on with it", id_now() == "parcel_strood", id_now())
	g._quit_to_menu()
	# an update that put steps in: the checkpoint is found by its name
	var r2 := r.duplicate(true)
	r2["name"] = "On the Esplanade"
	r2["step"] = 17
	_write(r2, false)
	await _continue()
	check("a checkpoint that moved is found by its name", id_now() == "story_01" and M.step_i == 21, "%s %d" % [id_now(), M.step_i])
	r2["step"] = 900
	r2["name"] = "gone"
	check("one that is gone: the last one before it", M.checkpoint_of(r2) == 19, str(M.checkpoint_of(r2)))


func _scene() -> void:
	g._start_at(Vector2(-2054.8, 25.6), "Rochester")
	await loaded()
	g.traffic.max_cars = 0
	g.traffic.clear()
	var c: Vector3 = g.car.global_position
	g.car_entry.start_on_foot(c + Vector3(-6.0, 0.0, 0.0), 0.0)
	await secs(1.0)
	var busts := [0]
	g.police.busted.connect(func() -> void: busts[0] += 1)
	var held := func() -> void:
		var k: int = g.police._foot_take()
		var o: Dictionary = g.police._foot[k]
		o.on = true
		o.back = false
		o.bust_t = 0.0
		o.node.visible = true
		o.node.global_position = g.player.global_position + Vector3(1.2, 0.0, 0.0)
	g.wanted.set_level(1)
	g.director.play({"id": "x", "length": 8.0, "cues": []})
	await secs(0.2)
	held.call()
	await secs(5.0)
	check("an officer beside him does not arrest him in a scene", busts[0] == 0 and g.director.active, "%d arrests" % busts[0])
	var hp: float = g.weapons.player_hp
	g.weapons._hurt_player(30.0)
	check("no shot harms him in a scene", g.weapons.player_hp == hp, str(g.weapons.player_hp))
	check("he is still wanted", g.wanted.level == 1 or busts[0] > 0, str(g.wanted.level))
	while g.director.active: await physics_frame
	busts[0] = 0
	await secs(2.5)
	check("time to get away afterwards", busts[0] == 0)
	g.wanted.set_level(1)
	await secs(4.0)
	check("then the chase goes on: he who stands still is arrested", busts[0] >= 1)
	g.weapons._hurt_player(10.0)
	check("and shots harm him again", g.weapons.player_hp < hp, str(g.weapons.player_hp))
	g.wanted.clear()
	g.weapons.heal_player()
	# a mission that fails in its scene
	M.roaming = false
	M.start("story_02", true)
	await secs(0.5)
	check("mission 2 is in its opening scene", g.director.active and M.step_i == 0)
	M.fail("test")
	await secs(0.2)
	check("the scene stops with a mission that fails", not g.director.active)
	M.abort(true)


## A police car on its way to him when a scene starts: it stands still and does not push him, and comes on afterwards.
func _chase() -> void:
	g._start_at(Vector2(-2054.8, 25.6), "Rochester")
	await calm()
	g.car_entry.start_on_foot(g.car.global_position + Vector3(-6.0, 0.0, 0.0), 0.0)
	await secs(1.0)
	g.wanted.set_level(2)
	var fast := func() -> float:
		var v := 0.0
		for u in g.police.units:
			if is_instance_valid(u.car) and u.car.mode == "chase": v = maxf(v, u.car.speed)
		return v
	var t := 0.0
	while t < 60.0 and fast.call() < 6.0:
		await secs(0.25)
		t += 0.25
		g.weapons.heal_player()
		if g.wanted.level < 2: g.wanted.set_level(2)
	var before: float = fast.call()
	check("a police car is coming", before >= 6.0, "%.1f m/s after %.0f s, %d units" % [before, t, g.police.units.size()])
	g.director.play({"id": "y", "length": 12.0, "cues": []})
	await secs(5.0)
	var at := []
	for u in g.police.units: at.append(u.car.global_position)
	var me: Vector3 = g.player.global_position
	var units: Array = g.police.units.duplicate()
	await secs(5.0)
	var moved := 0.0
	for i in units.size():
		if is_instance_valid(units[i].car): moved = maxf(moved, units[i].car.global_position.distance_to(at[i]))
	check("in a scene the police cars stand still", g.director.active and moved < 0.5, "%.1f m in 5 s" % moved)
	check("and nobody pushes him", me.distance_to(g.player.global_position) < 0.1, "%.2f m" % me.distance_to(g.player.global_position))
	while g.director.active: await physics_frame
	var again := 0.0
	t = 0.0
	while t < 30.0 and again < 2.0:
		await secs(0.25)
		t += 0.25
		g.weapons.heal_player()
		if g.wanted.level < 2: g.wanted.set_level(2)
		again = maxf(again, fast.call())
	check("afterwards the chase goes on", again >= 2.0, "%.1f m/s after %.0f s" % [again, t])
	g.wanted.clear()


## Continue from checkpoints that need more of the world: at the helm of a boat, inside a building with a guard about.
func _world() -> void:
	for w in [["story_05", [1], 9], ["story_10", [6], 10]]:
		var id: String = w[0]
		g._start_story(1, true)
		await loaded()
		if g.director.active: g.director.skip()
		M.abort(true)
		var s: Dictionary = M.catalog[id].steps[w[2]]
		g._spawn_at(Vector2(float(s.x), float(s.z)))
		await calm()
		M._begin(M.catalog[id])
		g.car_entry.start_on_foot(g.car.global_position + Vector3(3, 0, 0), 0.0)
		if id == "story_10":
			g.interiors.enter("dockyard")
			await secs(0.5)
		for k in w[1]:
			M._enter(k)
			await secs(0.5)
		if id == "story_10":
			g.crew_switch.switch_to(1)
			await secs(0.5)
		else:
			g.car_entry.start_in_boat(M.sys.boats["mags_launch"])
			await secs(0.5)
		M._enter(w[2])
		await secs(0.5)
		var at: int = M.step_i
		var saved: bool = SaveGame.can_save(g) and SaveGame.save(g)
		g._quit_to_menu()
		await secs(0.3)
		if saved: await _continue()
		else:
			g._start_story(1, false)
			await loaded()
		await calm()
		check("%s, %s from step %d: the mission goes on" % [id, "Continue" if saved else "the story slot (no saving there)", w[2]], id_now() == id and M.state == "running" and M.step_i >= mini(at, w[2] + 1), "%s %s %d" % [id_now(), M.state, M.step_i])
		if id == "story_05":
			var b = M.sys.boats.get("mags_launch")
			check("  and he is at the helm of the launch", g.car_entry.in_boat() and b != null and is_instance_valid(b) and Vector2(b.global_position.x + 1425.0, b.global_position.z + 10470.0).length() < 90.0, str(b.global_position) if b != null and is_instance_valid(b) else "no boat")
		else:
			check("  and he is inside the store, on foot", str(g.interiors.is_inside()) == "dockyard" and not g.car_entry.driving(), str(g.interiors.is_inside()))
		M.abort(true)


func _prompts() -> void:
	g._start_at(Vector2(-560.4, 930.7), "Chatham")
	await loaded()
	M._begin(M.catalog["story_02"])
	M._enter(2)
	await secs(0.5)
	g.climb.climb("waghorn", true) if not g.car_entry.driving() else g.car_entry.start_on_foot(g.climb.base_of("waghorn"), 0.0)
	await secs(0.4)
	if g.climb.climbing == "": g.climb.climb("waghorn", true)
	await secs(5.0)
	check("on the plinth, at the cone", M.step_i == 9 and g.climb.on_top == "waghorn", "step %d on '%s'" % [M.step_i, g.climb.on_top])
	check("the prompt is the cone's, not Climb down", String(g.interact.label.text).contains("Lift the cone") and g.interact.focus_id != -1, g.interact.label.text)
	# the boot
	M._enter(12)
	await secs(0.2)
	var f: Vector3 = g.car.fwd()
	f.y = 0.0
	f = f.normalized()
	var c: Vector3 = g.car.global_position
	for w in [["in front of the bonnet", f * 2.9, false], ["at the driver's door", Vector3(f.z, 0, -f.x) * 1.5 + f * 0.5, false], ["behind the car", f * -2.9, true]]:
		var q: Vector3 = c + w[1]
		g.player.place(Vector3(q.x, g.interiors._ground(q.x, q.z) + 0.05, q.z), 0.0)
		await secs(0.4)
		var shown: bool = g.interact.focus_id != -1 and String(g.interact.label.text).contains("in the boot")
		check("the boot's prompt %s: %s" % [w[0], "yes" if w[2] else "no"], shown == w[2], g.interact.label.text if g.interact.focus_id != -1 else "none")
	# to his own car there is no sat nav
	M._enter(15)
	await secs(0.3)
	check("no sat nav and no arrival at his own car", g.dest == null and not String(g.msg_lbl.text).contains("arrived"), g.msg_lbl.text)
	# the sign and the objective
	g.car_entry.start_in_car()
	await secs(1.0)
	g.set_destination(Vector2(-300.9, 298.1), "Dock Road")
	await secs(0.5)
	g.nav_lbl.text = "↑  300 yards  High Street\nDock Road · 1.1 miles to go"
	g._message("Test")
	M.ui.flash("Checkpoint")
	M.timers["_leg"] = {"left": 100.0, "total": 100.0, "fail": ""}
	await secs(0.3)
	var boxes := {"sign": g.nav_box, "objective": M.ui.obj_box, "clock": M.ui.timer_lbl, "message": g.msg_lbl, "note": M.ui.flash_lbl}
	var hit := []
	for a in boxes:
		for b in boxes:
			if a < b and (boxes[a] as Control).get_global_rect().grow(-2.0).intersects((boxes[b] as Control).get_global_rect().grow(-2.0)): hit.append(a + "/" + b)
	check("sign, objective, clock, message and note keep clear of each other", hit.is_empty() and g.nav_box.visible and M.ui.obj_box.visible, ", ".join(hit))
	M.abort(true)


## Forward held down for s seconds, looking from where he stands to p; how near he gets.
func walk(p: Vector2, s: float) -> float:
	var best := INF
	g.player.control_enabled = true
	Input.action_press("move_forward")
	for i in ceili(s * Engine.physics_ticks_per_second):
		var d := p - Vector2(g.player.global_position.x, g.player.global_position.z)
		best = minf(best, d.length())
		if d.length() < 0.4: break
		g.player.yaw = atan2(-d.x, -d.y)
		await physics_frame
	Input.action_release("move_forward")
	await secs(0.2)
	return best


func calm() -> void:
	var t0 := Time.get_ticks_msec()
	while (g.waiting_spawn or g.jobs > 0 or g.model_jobs > 0 or g._col_waiting() > 0) and Time.get_ticks_msec() - t0 < 300000: await process_frame
	await secs(1.0)


func retry_at(id: String, step: int, sys := {}) -> void:
	var m: Dictionary = M.catalog[id]
	var s: Dictionary = m.steps[step]
	M._begin(m)
	M.cp = {"step": step, "flags": {}, "timers": {}, "money": 0, "earned": 0, "pos": Vector2(float(s.x), float(s.z)), "rules": {}, "markers": {}, "sys": sys}
	M.state = "failed"
	M._from_menu = true
	M.retry()
	M._from_menu = false
	await calm()


func _places() -> void:
	var ii = g.interiors
	g._start_at(Vector2(-831.6, -655.8), "Medway City Estate")
	await calm()
	g.car_entry.start_on_foot(g.car.global_position + Vector3(3, 0, 0), 0.0)
	ii.reset_state("warehouse")
	ii.enter("warehouse")
	await secs(1.0)
	var od: Vector3 = ii.marker("warehouse", "office_door")
	var of: Vector3 = ii.marker("warehouse", "office")
	var way := (of - od).normalized()
	g.player.place(od - way * 1.2 + Vector3.UP * 0.05, 0.0)
	await walk(Vector2(of.x, of.z), 5.0)
	var cash: Vector3 = ii.marker("warehouse", "cash")
	var d := await walk(Vector2(cash.x, cash.z), 5.0)
	check("mission 4: from the shed into Kessling's office, to the cash", d < 1.6, "%.1f m from it" % d)
	ii.exit()
	# mission 10: the cage, and the door with the van across it
	g._start_at(Vector2(-243.0, -140.0), "Chatham")
	await calm()
	g._spawn_at(Vector2(-183.4, -463.1))
	await calm()
	g.car_entry.start_on_foot(g.car.global_position + Vector3(3, 0, 0), 0.0)
	ii.reset_state("dockyard")
	ii.enter("dockyard")
	await secs(1.0)
	var cg: Vector3 = ii.marker("dockyard", "cage_gate")
	var c1: Vector3 = ii.marker("dockyard", "loot_cash_1")
	g.player.place(cg + Vector3.UP * 0.05, 0.0)
	var inn: Vector3 = ii.marker("dockyard", "cage")
	await walk(Vector2(inn.x, inn.z), 4.0)
	d = await walk(Vector2(c1.x, c1.z), 5.0)
	check("mission 10: walking through the cage's open gate to the cash", d < 1.0, "%.1f m from it" % d)
	g.car.set_style("van", Color(-1, 0, 0))
	var nose := Vector3(-0.910, 0.0, -0.414)
	var at := Vector3(-186.99, 0.0, -464.79) - nose * 3.0
	at.y = ii._ground(at.x, at.z) + 0.7
	g.car.place(at, nose)
	await secs(1.5)
	ii.exit()
	await secs(1.0)
	var a: Vector3 = g.player.global_position
	var out := 0.0
	for k in 8:
		await walk(Vector2(a.x, a.z) + Vector2(cos(k * PI / 4), sin(k * PI / 4)) * 8.0, 2.0)
		out = maxf(out, Vector2(g.player.global_position.x - a.x, g.player.global_position.z - a.z).length())
	check("mission 10: out of the store with the van at the door he can walk", out > 3.0, "%.1f m" % out)
	# mission 6: the restarts
	for w in [[5, Vector2(-1884.0, -86.0)], [19, Vector2(-1676.0, 285.0)]]:
		await retry_at("story_06", w[0])
		var p: Vector3 = g.player.global_position
		check("mission 6, restart at step %d: he stands where he had walked to, free" % w[0], Vector2(p.x, p.z).distance_to(w[1]) < 1.0 and g.player._room(p) and g.player.grounded, "%.1f, %.1f, %.1f" % [p.x, p.y, p.z])
		M.abort(true)
	# mission 10: the van is at the store door again, its back doors to the store
	for k in [10, 13, 18, 23]:
		if k == 10:             # really passed with Kit at the wheel and Sam in the store, then failed
			g._start_at(Vector2(-243.0, -140.0), "Chatham")
			await calm()
			g.car_entry.start_on_foot(g.car.global_position + Vector3(3, 0, 0), 0.0)
			M._begin(M.catalog["story_10"])
			g.interiors.enter("dockyard")
			await secs(0.5)
			M._enter(6)
			await secs(0.5)
			g.crew_switch.switch_to(1)
			await secs(0.5)
			M._enter(10)
			await secs(0.5)
			M.fail("test")
			await secs(0.5)
			M.retry()
			await calm()
			check("mission 10, restart at step 10: Sam is in the store", str(g.interiors.is_inside()) == "dockyard" and not g.car_entry.driving() and g.crew_switch.controlled_id() == "sam", "%s, %s" % [M.cp.sys, g.crew_switch.controlled_id()])
		else:
			await retry_at("story_10", k, {"spans": {"switch": 6} if k < 22 else {}, "inside": "", "alarms": 0, "wanted_seen": false, "chal": []})
		await secs(1.0)
		var v: Vector3 = g.car.global_position
		check("mission 10, restart at step %d: the van stands at the store door" % k, Vector2(v.x + 183.4, v.z + 463.1).length() < 3.0 and g.car.fwd().dot(Vector3(0.91, 0, 0.414)) > 0.95 and g.car.damage < 1.0, "%.0f m from it, %s, damage %.0f" % [Vector2(v.x + 183.4, v.z + 463.1).length(), g.car.style, g.car.damage])
		if k == 23: check("  and he sits at the wheel of it", g.car_entry.driving())
		if k in [13, 18]:
			var sp: Vector3 = g.player.global_position
			check("  and Sam stands free beside it", not g.car_entry.driving() and g.player._room(sp) and Vector2(sp.x + 183.4, sp.z + 463.1).length() < 6.0, "%.1f, %.1f, %.1f" % [sp.x, sp.y, sp.z])
		M.abort(true)
	await retry_at("ghost_castle", 16)
	var bp: Vector3 = g.player.global_position
	check("the castle's ghost hunt, restart at step 16: he stands free on Boley Hill", g.player._room(bp) and g.player.grounded and Vector2(bp.x + 1917.2, bp.z - 88.4).length() < 4.0, "%.1f, %.1f, %.1f" % [bp.x, bp.y, bp.z])
	M.abort(true)
	# the castle's ghost hunt: from the foot of the climb, by keys
	var srf := ""
	for s in M.catalog["ghost_castle"].steps:
		if srf == "" and str(s.type) == "climb_to": srf = str(s.surface)
	var b: Vector3 = g.climb.base_of(srf)
	g._start_at(Vector2(b.x, b.z), "Rochester")
	await calm()
	b = g.climb.base_of(srf)
	g.car_entry.start_on_foot(g.car.global_position + Vector3(3, 0, 0), 0.0)
	g.player.place(b + Vector3.UP * 0.05, 0.0)
	await secs(0.5)
	out = 0.0
	for k in 16:
		await walk(Vector2(b.x, b.z) + Vector2(cos(k * PI / 8), sin(k * PI / 8)) * 30.0, 4.0)
		out = maxf(out, Vector2(g.player.global_position.x - b.x, g.player.global_position.z - b.z).length())
	check("the castle's ghost hunt: from the foot of the climb he gets away", out > 20.0, "%.1f m from %s" % [out, srf])


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	SaveGame.path = "user://mend_test_save.json"
	Settings.slot_prefix = "user://mend_test_slot"
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 10: await process_frame
	g.autotest = true
	M = g.missions
	if part("story"): await _story()
	if part("side"): await _side()
	if part("old"): await _old()
	if part("scene"): await _scene()
	if part("chase"): await _chase()
	if part("world"): await _world()
	if part("prompts"): await _prompts()
	if part("places"): await _places()
	SaveGame.delete_save()
	for i in range(1, 4):
		if FileAccess.file_exists(Settings.slot_path(i)): DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.slot_path(i)))
	print("STORY MEND TEST: %d checks, %d failed" % [n, bad])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad else 0)