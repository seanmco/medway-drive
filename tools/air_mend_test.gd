extends SceneTree
## Mends of 2.10.0 in the real game, with real key events. R takes an aircraft home from the air, from the strip, from 300 m off and
## as a wreck, and is refused far away in the air; a wreck comes to rest at once and he gets out; a helicopter held
## backwards stays on the map.
## Set APPDATA to an empty folder first, so the player's saves are left alone.
##   godot --headless --path . --fixed-fps 60 --script res://tools/air_mend_test.gd -- key|wreck|edge

const Airfield = preload("res://scripts/airfield.gd")
const SaveGame = preload("res://scripts/savegame.gd")

var g: Node3D
var air: Node
var ce: Node
var bad := 0


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST air_mend_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func _initialize() -> void:
	SaveGame.path = "user://air_mend_save.json"
	_run.call_deferred()


func secs(t: float) -> void:
	for i in int(t * Engine.physics_ticks_per_second): await physics_frame


func hold(k: int, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k as Key
	e.keycode = k as Key
	e.pressed = on
	Input.parse_input_event(e)


func key(k: int) -> void:
	hold(k, true)
	await secs(0.05)
	hold(k, false)
	await secs(0.1)


func there() -> void:
	g.menus.start_flying("rochester")
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 240000: await process_frame
	await g._await_models(120000)
	await secs(2.5)


func sit(id: String) -> RigidBody3D:
	await there()
	var a: RigidBody3D = air.fleet[id].node
	ce.start_in_boat(a)
	await secs(0.3)
	return a


func off_home(a: RigidBody3D, id: String) -> float:
	return Vector2(a.global_position.x, a.global_position.z).distance_to(air.fleet[id].home)


func _run() -> void:
	var part: String = OS.get_cmdline_user_args()[0]
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g.daynight.frozen = true
	g.wanted.enabled = false
	air = g.air
	ce = g.car_entry
	await call("_" + part)
	print("TEST air_mend_%s %s (%d failed)" % [part, "PASS" if bad == 0 else "FAIL", bad])
	SaveGame.delete_save()
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad > 0 else 0)


func _key() -> void:
	var p := Airfield.on_runway(0.3, 0.0)
	var strip := Vector3(p.x, Terrain.ground(p.x, p.y) + 0.05, p.y)
	for id in ["trainer_1", "heli_1"]:
		for how in ["air", "strip", "wreck", "on_its_back", "falling_wreck"]:
			var a := await sit(id)
			match how:
				"air", "falling_wreck": a.place_flying(Vector3(-1700, 300, 4300), Vector3(0.3, 0, -1), 45.0)
				_: a.place(strip, Vector3.BACK)
			if how == "on_its_back":
				a.place_flying(strip + Vector3.UP * 2.5, Vector3.BACK, 0.0)
				a.global_transform.basis = Basis(Vector3.BACK, PI) * a.global_transform.basis
				await secs(6.0)
			elif how.ends_with("wreck"): a._wreck()
			await secs(1.0)
			var was := off_home(a, id)
			await key(KEY_R)
			await secs(1.0)
			var d := off_home(a, id)
			await secs(3.0)
			check("r_%s_%s" % [how, id], was > 200.0 and d < 3.0 and off_home(a, id) < 3.0 and a.on_ground and a.airspeed < 0.3 and a.damage == 0.0 and not a.wrecked and air.me == a and a.global_transform.basis.y.y > 0.98,
				"was %.0f m off, then %.1f; '%s' up %.2f damage %.0f" % [was, d, g.msg_lbl.text, a.global_transform.basis.y.y, a.damage])
		# far from the field in the air: refused, and it flies on as if nothing had been pressed
		var b := await sit(id)
		b.place_flying(Vector3(-1700, 300, 1800), Vector3.BACK if id == "heli_1" else Vector3.LEFT, 45.0)
		await secs(1.0)
		var v: float = b.airspeed
		var h: float = b.global_position.y
		await key(KEY_R)
		await secs(0.5)
		check("r_refused_far_" + id, b.airspeed > v * 0.8 and absf(b.global_position.y - h) < 8.0 and g.msg_lbl.text.begins_with("Land first"), "%.0f then %.0f m/s; '%s'" % [v, b.airspeed, g.msg_lbl.text])


func _wreck() -> void:
	for c in [["tourer_1", Vector3(-1700, 230, 4100), 50.0], ["trainer_1", Vector3(-1800, 200, 4300), 45.0], ["heli_1", Vector3(-1750, 0, 4300), 35.0]]:
		var a := await sit(c[0])
		var p: Vector3 = c[1]
		var dir := Vector3(0.3, 0, -1).normalized()
		if c[0] == "heli_1":      # the helper sets a helicopter down softly: thrown at the ground instead
			p.y = Terrain.ground(p.x, p.z) + 10.0
			a.place_flying(p, dir, c[2])
			a.linear_velocity.y = -16.0
		else:
			a.place_flying(p, dir, c[2])
			hold(KEY_W, true)
			hold(KEY_UP, true)
		var t := 0.0
		while t < 20.0 and not a.wrecked:
			await physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
		var at: Vector3 = a.global_position
		var v0: float = a.airspeed
		hold(KEY_W, false)
		hold(KEY_UP, false)
		var since := 0.0
		var top := 0.0
		while a.wrecked and since < 40.0 and a.airspeed > 0.5:
			await secs(0.1)
			since += 0.1
			top = maxf(top, a.agl)
		check("lies_still_" + c[0], a.wrecked and since < 8.0 and top < 6.0, "wrecked at %.0f m/s; still after %.1f s and %.0f m, at most %.1f m up, up %.2f" % [v0, since, at.distance_to(a.global_position), top, a.global_transform.basis.y.y])
		await secs(2.0)
		check("stays_" + c[0], a.airspeed < 0.5, "%.2f m/s" % a.airspeed)
		await key(KEY_E)
		await secs(4.0)
		var q: Vector3 = ce.focus_position()
		check("gets_out_" + c[0], ce.state == ce.FOOT and air.me == null and q.y > Terrain.ground(q.x, q.z) - 1.0, g.msg_lbl.text)


func _edge() -> void:
	var m: Dictionary = g.meta
	var x0 := float(m.x0)
	var z1 := float(m.z0) + float(m.h)
	for c in [["backwards", Vector3(x0 + 800, 300, 3000), Vector3.RIGHT, KEY_DOWN], ["forwards", Vector3(x0 + 800, 300, 3000), Vector3.LEFT, KEY_UP], ["corner", Vector3(x0 + 800, 300, z1 - 800), Vector3(1, 0, -1).normalized(), KEY_DOWN]]:
		var a := await sit("heli_1")
		a.place_flying(c[1], c[2], 0.0)
		hold(c[3], true)
		var least := 1e9
		for i in 360:
			await secs(0.25)
			least = minf(least, minf(a.global_position.x - x0, z1 - a.global_position.z))
		hold(c[3], false)
		await secs(15.0)
		check("edge_" + c[0], least > 100.0 and absf(a.global_position.y - 300.0) < 40.0 and a.damage == 0.0, "never nearer than %.0f m to the edge, at the end %s, %.1f m/s" % [least, a.global_position, a.airspeed])