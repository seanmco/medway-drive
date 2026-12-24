extends SceneTree
## Headless test of the roof gun's HUD and of the mouse and stick sharing the view with the camera
## (scripts/car_weapon_hud.gd, scripts/car_weapon_aim.gd):
##   godot --headless --path . --fixed-fps 120 --script res://tools/car_weapon_hud_test.gd
## Prints "TEST car_weapon_hud PASS/FAIL (n failed of m checks)".

const CW = preload("res://scripts/car_weapons.gd")
const CarAim = preload("res://scripts/car_weapon_aim.gd")
const GunHud = preload("res://scripts/car_weapon_hud.gd")
const Layers = preload("res://scripts/layers.gd")
const DT := 1.0 / 120.0

var failed := 0
var checks := 0
var world := Node3D.new()
var cam := Camera3D.new()
var car: Car
var other: Car
var gun: Node3D
var aim := CarAim.new()
var hud := GunHud.new()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


func _car(at: Vector3, dir: Vector3) -> Car:
	var c := Car.new()
	c.auto_input = true
	c.collision_layer = Layers.CARS
	c.collision_mask = Layers.CAR_MASK
	world.add_child(c)
	c.place(at, dir)
	c.brake_in = 1.0
	c.brake_hold = true
	return c


func _frames(n: int, on := true) -> void:
	for i in n:
		aim.tick(DT, cam, gun, on)
		hud.refresh(DT, cam, aim, gun)
		await physics_frame


## The reticle that puts the pointer on a place in the world.
func _point_at(p: Vector3) -> Vector2:
	var view := cam.get_viewport().get_visible_rect().size
	var px := cam.unproject_position(p) / view
	return Vector2(px.x * 2.0 - 1.0, 1.0 - px.y * 2.0)


func _run() -> void:
	root.size = Vector2i(1600, 900)
	root.add_child(world)
	var ground := StaticBody3D.new()
	ground.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(600, 1, 600)
	cs.shape = b
	ground.add_child(cs)
	ground.position.y = -0.5
	world.add_child(ground)
	car = _car(Vector3(0, 0.05, 0), Vector3(0, 0, 1))
	other = _car(Vector3(4, 0.05, 40), Vector3(1, 0, 0))
	gun = CW.attach(car)
	world.add_child(cam)
	cam.fov = 70.0
	cam.current = true
	cam.look_at_from_position(Vector3(0, 3.1, -7.5), Vector3(0, 1.0, 3.0))
	root.add_child(hud)
	hud.watch(gun)
	hud.watch(gun)
	aim.manage_mouse = false
	for a in [&"gun_fire", &"look_left", &"look_right", &"look_up", &"look_down"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
	await _frames(20)
	print("-- when it shows")
	_check(not hud.visible and not aim.active, "a car with no gun: no crosshair, the mouse is left alone")
	gun.fit_from({"gun": 2, "ammo": 360})
	await _frames(60)
	_check(hud.visible and hud.rounds == 360 and hud.capacity == 360 and hud.gun_name == "Medium roof gun" and hud.heat == 0.0, "at the wheel of an armed car: %s, %d of %d rounds" % [hud.gun_name, hud.rounds, hud.capacity])
	_check(GunHud.PANEL_AT.y + 8.0 <= -172.0, "the rounds are drawn clear of the car's condition bar (damage_fx.gd, top at -172)")
	await _frames(2, false)
	_check(not hud.visible and not gun.trigger, "in a menu, on a job or on foot: hidden")
	_check(not hud.is_processing(), "it has no _process of its own")
	print("-- the crosshair is where the shots land")
	var worst := 0.0
	for p in [CW.target_point(other), Vector3(-12, 0.0, 30), Vector3(15, 0.0, 60)]:
		aim.reticle = _point_at(p)
		for i in 150:
			aim._idle = 0.0
			await _frames(1)
		var landed := {"at": Vector3.INF}
		var note := func(_k: String, _f: Vector3, to: Vector3) -> void: landed.at = to
		gun.fired.connect(note)
		gun._spec = gun._spec.duplicate()
		gun._spec.spread = 0.0
		gun._spec.spread_hot = 0.0
		gun.cool_down()
		Input.action_press(&"gun_fire")
		while landed.at == Vector3.INF:
			await _frames(1)
		Input.action_release(&"gun_fire")
		gun.fired.disconnect(note)
		await _frames(1)
		var px := cam.unproject_position(landed.at) * hud.size / cam.get_viewport().get_visible_rect().size
		worst = maxf(worst, px.distance_to(hud.cross))
		if p == CW.target_point(other):
			_check(hud.on_target and hud.hit_t > 0.0, "a shot on a car: amber, and the hit mark shows")
	_check(worst < 6.0 and hud.cross_on, "three shots landed within %.1f px of the crosshair" % worst)
	aim.reticle = Vector2(-0.9, 0.0)
	aim._idle = 0.0
	await _frames(3)
	_check(not hud.joined() and hud.dot.distance_to(hud.cross) > 60.0, "while the gun is still swinging the dot leads and the crosshair follows")
	print("-- heat, rounds, marks")
	Input.action_press(&"gun_fire")
	var t := 0
	while not gun.is_overheated and t < 2000:
		await _frames(1)
		t += 1
	Input.action_release(&"gun_fire")
	await _frames(1)
	_check(hud.hot and hud.heat > 0.9 and hud.rounds < 330, "held down: hot after %.1f s, %d rounds left" % [t * DT, hud.rounds])
	await _frames(60)
	_check(hud.hit_t == 0.0, "the hit mark is gone after half a second")
	CW.apply_hit(other, 200.0, other.global_position, Vector3.FORWARD, car)
	_check(hud.wreck_t > 0.0, "a wreck has its own mark")
	gun.cool_down()
	gun._set_count("gun", 1)
	Input.action_press(&"gun_fire")
	await _frames(30)
	Input.action_release(&"gun_fire")
	_check(hud.rounds == 0 and hud.dry_t > 0.0, "the last round: 0, flashing")
	_check(hud.lock == 0.0 and gun.selected == "", "nothing about rockets")
	print("-- sharing the mouse and the stick with the camera")
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(60, -30)
	var rmb := InputEventMouseButton.new()
	rmb.button_index = MOUSE_BUTTON_RIGHT
	rmb.pressed = true
	var lmb := InputEventMouseButton.new()
	lmb.button_index = MOUSE_BUTTON_LEFT
	lmb.pressed = true
	aim.reticle = CarAim.HOME
	_check(aim.handle_input(mm) and aim.handle_input(lmb), "the mouse and its left button are the gun's")
	await _frames(1)
	_check(aim.reticle.x > CarAim.HOME.x and aim.reticle.y > CarAim.HOME.y and aim.look_yaw == 0.0, "a small move moves the pointer and not the camera")
	var was: Vector2 = aim.reticle
	_check(not aim.handle_input(rmb) and not aim.handle_input(mm, true), "the right button goes on to main.gd, and so does the mouse while it is held")
	await _frames(1)
	_check(aim.reticle == was, "  the pointer waits while the camera is swung")
	Input.action_press(&"look_right")
	await _frames(240)
	_check(aim.reticle.x == 1.0 and aim.look_yaw < 0.0 and aim.holding, "stick held right: pointer to the edge, then the camera turns (%.1f rad/s)" % (-aim.look_yaw / DT))
	Input.action_release(&"look_right")
	await _frames(360)
	_check(not aim.holding and aim.look_yaw == 0.0 and aim.reticle.distance_to(CarAim.HOME) < 0.15, "let go: after two seconds the camera is main.gd's again")
	aim.active = false
	_check(not aim.handle_input(mm) and not aim.handle_input(lmb), "gun not in use: every event is main.gd's")
	var t0 := Time.get_ticks_usec()
	for i in 5000:
		hud.refresh(DT, cam, aim, gun)
	print("     not in use %.2f us a frame" % ((Time.get_ticks_usec() - t0) / 5000.0))
	aim.active = true
	t0 = Time.get_ticks_usec()
	for i in 2000:
		hud.refresh(DT, cam, aim, gun)
	print("     in use %.1f us a frame, drawing not counted" % ((Time.get_ticks_usec() - t0) / 2000.0))
	print("TEST car_weapon_hud %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	quit(1 if failed > 0 else 0)
