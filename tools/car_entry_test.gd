extends SceneTree
## Headless test of getting in and out of cars (roadmap 1.6.0 exit test: "enters and leaves a car parked
## against a wall"). A real Car (scripts/car.gd) stands with its driver's side against a wall; the player
## walks up on the passenger side, gets in, gets out (the driver's side has no room, so the passenger side),
## and the car stays where it is. Then the player takes a second, parked car ("shell"): the first is left
## behind as a shell and the drivable car moves to the second one's place.
## 2.0.0: the doors (open, get-in clip, shut; about 1.8 s; cancel backs out), a passenger figure (owner
## request 8: boards by the passenger door, rides parented to the car, gets out; mission "passenger" steps
## through a fake director and missions), and dragging a traffic car's driver out.
##   godot --headless --path . --fixed-fps 120 --script res://tools/car_entry_test.gd

const Player = preload("res://scripts/player.gd")
const CarEntry = preload("res://scripts/car_entry.gd")
const Layers = preload("res://scripts/layers.gd")
const Interact = preload("res://scripts/interact.gd")
const Figure = preload("res://scripts/figure.gd")
const Inventory = preload("res://scripts/inventory.gd")


class FakeTrafficCar extends Node3D:
	var style := "bus"
	var alive := true
	var special := false
	var mode := "road"


class FakeTraffic extends Node:
	var cars: Array = []


class FakeGarage extends Node:
	var synced := 0
	func data() -> Dictionary:
		return {"current": 0}
	func sync_current() -> void:
		synced += 1


class FakeMenu extends Node:
	var is_open := false


class FakeGame extends Node3D:
	var garage: Node = null
	var tuning: Node = null
	var car: VehicleBody3D
	var player: CharacterBody3D
	var interact: Node = null
	var traffic: Node = null
	var director: Node = null
	var missions: Node = null
	var inventory: Node = null
	var playing := true


## director.gd's cast side: figures by cast id, spawn_cast(), scene_started.
class FakeDirector extends Node:
	signal scene_started(id: String)
	var figures := {}
	var active := false
	var cur = null
	func spawn_cast(id: String, xf: Transform3D) -> Node3D:
		var f: Node3D = load("res://scripts/figure.gd").new()
		get_parent().add_child(f)
		f.global_position = xf.origin
		figures[id] = f
		return f


## missions.gd's running mission: state, active, step_i.
class FakeMissions extends Node:
	var state := "running"
	var active := {}
	var step_i := 0


var fails := 0
var game: FakeGame
var ce: Node


func _initialize() -> void:
	_watchdog()
	_run()


func _watchdog() -> void:
	await create_timer(120.0, true, true, true).timeout
	print("TEST car_entry_test FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _box(size: Vector3, pos: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	sb.position = pos
	game.add_child(sb)
	return sb


func press(action: String) -> void:
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)


## A real key press (both "interact" and "enter_car" are on E).
func press_key(k: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()      # events wait for the next drawn frame: on a busy machine that is several physics
	await frames(2)                    # ticks away, so press and release arrived together and the press was lost
	var up := InputEventKey.new()
	up.physical_keycode = k
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	await frames(1)


## Wait until car_entry reaches a state, up to n frames; returns frames waited or -1.
func until_state(s: int, n: int) -> int:
	for i in n:
		if ce.state == s:
			return i
		await physics_frame
	return -1


func _run() -> void:
	await process_frame
	for a in ["accelerate", "brake", "steer_left", "steer_right", "handbrake"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
	game = FakeGame.new()
	root.add_child(game)
	_box(Vector3(80, 1, 80), Vector3(0, -0.5, 0))
	var car = Car.new()
	game.car = car
	game.add_child(car)
	car.collision_mask = Layers.SOLID
	car.place(Vector3(0, 0.6, 0), Vector3(0, 0, 1))
	var hw: float = CarModel.STYLES[car.style].hw
	_box(Vector3(0.5, 2.5, 8), Vector3(-(hw + 0.35 + 0.25), 1.25, 0))   # wall 0.35 m off the driver's side
	var p := Player.new()
	game.player = p
	game.add_child(p)
	var it: Node = Interact.new()
	game.interact = it
	game.add_child(it)
	it.setup(game)
	var tr := FakeTraffic.new()
	game.traffic = tr
	game.add_child(tr)
	ce = CarEntry.new()
	game.add_child(ce)
	ce.setup(game)
	var log := []
	ce.entered.connect(func(_c): log.append("in"))
	ce.exited.connect(func(_c): log.append("out"))
	ce.start_on_foot(Vector3(hw + 1.6, 0.05, 0.6), 0.0)
	await frames(120)
	var car_at: Vector3 = car.global_position
	check("car_settles", car.linear_velocity.length() < 0.2 and absf(car_at.x) < 0.1, "v=%.2f at %s" % [car.linear_velocity.length(), car_at])

	# get in from the passenger side (the driver's door is against the wall)
	await press("enter_car")
	check("walks_to_door", ce.state == CarEntry.WALK_TO, "state %d" % ce.state)
	check("uses_passenger_door", ce._side > 0.0, "side %.0f" % ce._side)
	var w := await until_state(CarEntry.DRIVE, 900)
	check("gets_in", w >= 0 and log.has("in") and not p.active, "frames %d log %s" % [w, log])
	check("driving", ce.driving() and not ce.camera_on_foot())
	var seat_off: float = (p.global_position - car.global_position).length()
	check("seated_in_car", seat_off < 1.5, "%.2f m from the car's origin" % seat_off)

	# with a menu open the key is the menu's, and so is the press that shuts it (pad B is "back" and "get out")
	var menu := FakeMenu.new()
	game.add_child(menu)
	game.tuning = menu
	menu.is_open = true
	await press("enter_car")
	await frames(5)
	check("menu_keeps_the_key", ce.state == CarEntry.DRIVE, "state %d" % ce.state)
	menu.is_open = false
	await press("enter_car")
	await frames(5)
	check("closing_press_is_not_getting_out", ce.state == CarEntry.DRIVE, "state %d" % ce.state)

	# get out: the driver's side has no room, so the passenger side. The on-foot camera pivot is made stale
	# (as after a long drive): during the climb out the camera must already follow the body, by the car.
	p.pivot.global_position = Vector3(500, 0, 500)
	await press("enter_car")
	var we := await until_state(CarEntry.EXIT, 300)
	await frames(10)
	var eye_d: float = (p.camera_transform().origin - car.global_position).length()
	check("exit_camera_follows", we >= 0 and eye_d < 8.0, "eye %.1f m from the car" % eye_d)
	w = await until_state(CarEntry.FOOT, 600)
	await frames(30)
	var lp: Vector3 = car.global_transform.affine_inverse() * p.global_position
	check("gets_out", w >= 0 and log.has("out") and p.active, "frames %d" % w)
	check("out_passenger_side", lp.x > hw and absf(p.global_position.y - 0.0) < 0.1, "local %s" % lp)
	check("not_in_wall", p.global_position.x > -hw, "x=%.2f" % p.global_position.x)
	await frames(120)
	check("car_stays", car.global_position.distance_to(car_at) < 0.3 and car.linear_velocity.length() < 0.2,
		"moved %.2f m" % car.global_position.distance_to(car_at))
	var braked: bool = car.get("driver_present") == false if "driver_present" in car else (car.auto_input and car.handbrake)
	check("empty_car_braked", braked)

	# E on a "once" prompt next to the car uses the prompt and does not also start getting in
	p.place(Vector3(hw + 1.2, 0.05, 0.6), 0.0)
	var used := []
	it.add({"pos": p.global_position + Vector3(0, 0.9, -0.3), "text": "Take it", "once": true,
		"callback": func(id): used.append(id)})
	await frames(20)
	await press_key(KEY_E)
	await frames(3)
	check("interact_takes_e", used.size() == 1 and ce.state == CarEntry.FOOT, "used %d state %d" % [used.size(), ce.state])
	await frames(15)
	await press_key(KEY_E)
	check("e_then_car", ce.state == CarEntry.WALK_TO, "state %d" % ce.state)
	await press("enter_car")   # changed my mind
	check("walk_cancelled", ce.state == CarEntry.FOOT)

	# walking away and pressing the key away from cars does nothing; a bus (traffic-only model) is not enterable
	var bus := FakeTrafficCar.new()
	game.add_child(bus)
	bus.global_position = Vector3(13.5, 0, 12)
	tr.cars.append(bus)
	p.place(Vector3(12, 0.05, 12), 0.0)
	await frames(20)
	await press("enter_car")
	await frames(5)
	check("nothing_in_reach", ce.state == CarEntry.FOOT)
	check("bus_not_enterable", ce.find_car(p.global_position).is_empty())
	bus.alive = false

	# a second car, parked: the player goes round to its driver's door and takes it; the first is left as a shell
	var shell: StaticBody3D = ce._make_shell("golf", Color(0.2, 0.3, 0.6), Transform3D(Basis(), Vector3(10, 0, 0)))
	var ghw: float = CarModel.STYLES["golf"].hw
	p.place(Vector3(10 + ghw + 1.2, 0.05, -0.5), 0.0)
	await frames(30)
	await press("enter_car")
	check("walks_round", ce.state == CarEntry.WALK_TO and ce._side < 0.0 and ce._path.size() >= 2, "side %.0f path %d" % [ce._side, ce._path.size()])
	w = await until_state(CarEntry.DRIVE, 1200)
	await frames(60)
	check("takes_parked_car", w >= 0 and car.style == "golf" and car.global_position.distance_to(Vector3(10, 0, 0)) < 0.6,
		"frames %d style %s at %s" % [w, car.style, car.global_position])
	check("old_car_left_as_shell", ce.shells.size() == 1 and ce.shells[0].global_position.distance_to(car_at) < 0.6 and (not is_instance_valid(shell) or shell.is_queued_for_deletion()),
		"shells %d" % ce.shells.size())

	await _doors_tests(car, p, log)
	await _passenger_tests(car, p)
	await _blocked_exit_with_passenger(car, p)
	await _drag_tests(car, p, tr)
	await _torch_tests(car, p)
	_lockup_tests(car, tr)
	_kerb_tests()

	print("TEST car_entry_test %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)


## Taking one kerb car: its paint comes as linear, and it goes without stretching the batch's box. The box's middle
## decides whether the whole batch is drawn, so a stretched one hid every other parked car of the model near by.
## Needs a real renderer: headless, a MultiMesh gives nothing back. Run this file once without --headless
## as well (with --fixed-fps 120 --disable-vsync, or it runs into its own time limit).
func _kerb_tests() -> void:
	if DisplayServer.get_name() == "headless":
		print("TEST info: kerb car checks skipped, they need a window")
		return
	var tile := Node3D.new()
	game.add_child(tile)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = CarModel.parked_mesh("civic")
	mm.instance_count = 3
	for i in 3:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(i * 8.0, 0, 0)))
		mm.set_instance_color(i, Color("#5a6068"))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.position = Vector3(200, 0, 200)
	tile.add_child(mmi)
	ce.register_parked_tile("kerb", tile)
	var got: bool = ce.parked_tiles.has("kerb") and ce.parked_tiles.kerb.cars.size() == 3
	check("kerb_cars_known", got)
	if got:
		var t: Dictionary = ce.parked_tiles.kerb
		check("kerb_paint_is_linear", (t.cars[1][4] as Color).is_equal_approx(Color("#5a6068").srgb_to_linear()), str(t.cars[1][4]))
		ce._take_parked({"entry": t.cars[1], "tile": t})
		var x := mm.get_instance_transform(1)
		check("taken_kerb_car_shrinks_where_it_stood", x.origin.distance_to(Vector3(8, 0, 0)) < 0.01 and x.basis.x.length() < 0.01, str(x))
		var box := mm.get_aabb()
		check("batch_box_stays_put", box.position.y > -2.0 and box.size.y < 4.0, str(box))
	ce.forget_tile("kerb")
	tile.queue_free()


## 2.1: a car left in the street keeps its parts, its roof gun and whose it is; one taken there has none of them.
func _lockup_tests(car, tr) -> void:
	var guns: GDScript = load("res://scripts/car_weapons.gd")
	car.set_style("civic")
	car.set_mods(load("res://scripts/vehicle_mods.gd").from_dict({"turbo": 2, "weapons": {"gun": 1, "ammo": 77}}))
	car.set_meta("lockup_i", 3)
	car.set_meta("lockup_parts", true)
	var other: StaticBody3D = ce._make_shell("civic", Color(0.2, 0.3, 0.6), Transform3D(Basis(), Vector3(30, 0, 0)))
	var before: Array = ce.shells.duplicate()
	ce._take_over({"kind": "shell", "node": other, "style": "civic", "paint": Color(0.2, 0.3, 0.6)})
	check("stolen_lookalike_is_bare", car.mods == null and not guns.of(car).is_armed() and int(car.get_meta("lockup_i")) == -1 and not car.get_meta("lockup_parts"))
	var left: StaticBody3D = null
	for s in ce.shells:
		if not s in before:
			left = s
	check("left_car_shows_its_gun", left != null and guns.of(left) != null and guns.of(left).gun == 1 and not guns.of(left).is_physics_processing()
		and int(left.get_meta("lockup_i")) == 3)
	if left == null:
		return
	ce._take_over({"kind": "shell", "node": left, "style": "civic", "paint": left.get_meta("paint")})
	check("own_car_taken_back", car.mods != null and car.mods.turbo_stage == 2 and guns.of(car).gun == 1 and guns.of(car).ammo == 77
		and int(car.get_meta("lockup_i")) == 3 and car.get_meta("lockup_parts"))
	game.garage = FakeGarage.new()
	game.add_child(game.garage)
	ce._shell_from_car()
	check("left_car_is_written_to_the_lock_ups_list", game.garage.synced == 1)
	game.garage = null
	left = ce.shells.back()
	ce.disown_shells(2)
	var kept: bool = int(left.get_meta("lockup_i")) == 3
	ce.disown_shells(3)
	check("fetched_car_is_no_longer_in_the_street", kept and int(left.get_meta("lockup_i")) == -1)
	var wreck := FakeTrafficCar.new()
	wreck.style = "hatch"
	game.add_child(wreck)
	wreck.global_position = Vector3(-30, 0, -30)
	tr.cars.append(wreck)
	var at := Vector3(-28.4, 0.05, -30)
	var whole: Dictionary = ce.find_car(at)
	wreck.set_meta("cw_wrecked", true)
	check("burnt_out_car_not_enterable", whole.get("node") == wreck and ce.find_car(at).is_empty())


## Doors (owner request 6): the driver's door opens, the figure climbs in, the door shuts, then driving
## starts (about 1.8 s); getting out is the reverse; pressing again mid-way backs out and shuts the door.
func _doors_tests(car, p, log: Array) -> void:
	var cd: CarDoors = CarDoors.of(car)
	check("car_has_doors", cd != null and cd.has_door("driver") and cd.has_door("passenger"))
	if cd == null:
		return
	# out of the golf (the driver's side is free here)
	await press("enter_car")
	var opened_out := false
	var shut_before_foot := true
	for i in 600:
		if ce.state == CarEntry.EXIT and cd.openness("driver") > 0.8:
			opened_out = true
		if ce.state == CarEntry.FOOT:
			break
		await physics_frame
	await frames(60)
	var lp: Vector3 = car.global_transform.affine_inverse() * p.global_position
	check("exit_driver_door_opens", opened_out and ce._dside == "driver", "side %s" % ce._dside)
	check("exit_door_shuts", cd.is_closed("driver") and ce.state == CarEntry.FOOT, "openness %.2f" % cd.openness("driver"))
	check("exit_at_door_point", p.global_position.distance_to(cd.door_world_point("driver")) < 0.35 and lp.x < 0.0,
		"%.2f m from door_world_point" % p.global_position.distance_to(cd.door_world_point("driver")))
	# back in: walk (already there), door open, clip, door shut, drive
	await press("enter_car")
	var t0 := -1
	var max_open := 0.0
	var door_open_in_clip := false
	var mirrored_driver := false
	for i in 900:
		if ce.state == CarEntry.ENTER and t0 < 0:
			t0 = i
		if ce.state == CarEntry.ENTER:
			max_open = maxf(max_open, cd.openness("driver"))
			if ce._phase == CarEntry.E_CLIP and cd.openness("driver") > 0.9:
				door_open_in_clip = true
			if p.figure.scale.x < 0.0:
				mirrored_driver = true
		if ce.state == CarEntry.DRIVE:
			var secs := float(i - t0) / 120.0
			check("enter_takes_about_1_8_s", t0 >= 0 and secs > 1.6 and secs < 2.1, "%.2f s" % secs)
			break
		await physics_frame
	check("enter_door_opens", max_open > 0.95 and door_open_in_clip, "max %.2f" % max_open)
	check("enter_not_mirrored_on_driver_side", not mirrored_driver)
	await frames(40)
	check("enter_door_shut_when_driving", ce.driving() and cd.is_closed("driver"), "openness %.2f" % cd.openness("driver"))
	check("driver_visible", p.figure.visible == CarEntry.SHOW_DRIVER)
	# cancel half way through the clip: backs out, the door shuts, not driving, no "exited"
	await press("enter_car")
	await until_state(CarEntry.FOOT, 600)
	await frames(60)
	var n_out := log.count("out")
	await press("enter_car")
	await until_state(CarEntry.ENTER, 300)
	for i in 600:
		if ce._phase == CarEntry.E_CLIP and ce._t > 0.6:
			break
		await physics_frame
	await press("enter_car")
	var back := await until_state(CarEntry.FOOT, 600)
	await frames(60)
	check("cancel_backs_out", back >= 0 and not ce.driving() and p.active and cd.is_closed("driver")
		and p.global_position.distance_to(cd.door_world_point("driver")) < 0.4,
		"frames %d at %.2f m, openness %.2f" % [back, p.global_position.distance_to(cd.door_world_point("driver")), cd.openness("driver")])
	check("cancel_no_exited_signal", log.count("out") == n_out)


## Owner request 8: a figure in the passenger seat, visible, riding with the car; out again by the door.
func _passenger_tests(car, p) -> void:
	var cd: CarDoors = CarDoors.of(car)
	var kit: Node3D = Figure.new()
	kit.name = "Kit"
	game.add_child(kit)
	kit.global_position = car.global_transform * Vector3(4.0, 0.0, 3.0)
	check("board_passenger_starts", ce.board_passenger(kit, "kit") and ce._pas == CarEntry.P_WALK)
	var opened := false
	var mirrored := false
	for i in 1500:
		if cd.openness("passenger") > 0.9:
			opened = true
		if kit.scale.x < 0.0:
			mirrored = true
		if ce.passenger_seated():
			break
		await process_frame
	await frames(60)
	var seat: Vector3 = cd.seat_world_point("passenger") - car.global_transform.basis.y.normalized() * CarEntry.SEAT_SINK
	var hips: Vector3 = kit.global_position + car.global_transform.basis.y.normalized() * kit.hip_height()
	check("passenger_seated", ce.passenger_seated() and kit.get_parent() == car and kit.visible and hips.distance_to(seat) < 0.1,
		"seated %s parent %s hips %.2f m from the seat" % [ce.passenger_seated(), kit.get_parent().name if kit.get_parent() else "-", hips.distance_to(seat)])
	check("passenger_door_opened_and_shut", opened and mirrored and cd.is_closed("passenger"), "opened %s mirrored %s" % [opened, mirrored])
	# the passenger rides with the car
	var before: Vector3 = kit.global_position
	car.place(car.global_position + Vector3(0, 0.08, 6.0), car.global_transform.basis.z)
	await frames(5)
	check("passenger_moves_with_car", kit.global_position.distance_to(before + Vector3(0, 0, 6.0)) < 0.5,
		"moved %s" % (kit.global_position - before))
	await frames(120)
	# out again
	ce.drop_passenger(false)
	for i in 900:
		if ce.passenger == null:
			break
		await process_frame
	await frames(60)
	check("passenger_gets_out", ce.passenger == null and kit.get_parent() == game and kit.global_position.distance_to(cd.door_world_point("passenger")) < 0.5
		and cd.is_closed("passenger"), "%.2f m from the door point" % kit.global_position.distance_to(cd.door_world_point("passenger")))
	# a mission step with "passenger": the director's figure gets in when the player does, and out with the player
	var dir := FakeDirector.new()
	dir.figures["kit"] = kit
	game.add_child(dir)
	game.director = dir
	var ms := FakeMissions.new()
	ms.active = {"id": "t", "steps": [{"type": "goto", "vehicle": "car", "passenger": "kit"}, {"type": "walk_to"}]}
	game.add_child(ms)
	game.missions = ms
	p.place(car.global_transform * Vector3(-2.0, 0.0, -1.0), 0.0)
	await frames(20)
	await press("enter_car")
	var both := false
	for i in 1500:
		if ce.driving() and ce.passenger_seated():
			both = true
			break
		await physics_frame
	check("mission_passenger_boards_with_player", both and ce.passenger == kit, "driving %s seated %s" % [ce.driving(), ce.passenger_seated()])
	ms.step_i = 1
	await press("enter_car")
	for i in 900:
		if ce.state == CarEntry.FOOT and ce.passenger == null:
			break
		await physics_frame
	await frames(30)
	check("mission_passenger_gets_out_with_player", ce.state == CarEntry.FOOT and ce.passenger == null and kit.get_parent() == game,
		"state %d passenger %s" % [ce.state, ce.passenger])
	# a restart behind the wheel with no figure: put straight into the seat
	ms.step_i = 0
	dir.figures.erase("kit")
	kit.queue_free()
	ce.start_in_car()
	await frames(60)
	var k2 = dir.figures.get("kit")
	check("mission_passenger_spawned_seated", k2 != null and ce.passenger == k2 and ce.passenger_seated(), "figures %s" % [dir.figures.keys()])
	# the steps move on and a scene takes the player out: the passenger is put beside the car
	ms.step_i = 1
	ce.start_on_foot(car.global_transform * Vector3(-2.5, 0, 0), 0.0)
	await frames(10)
	check("start_on_foot_drops_passenger", ce.passenger == null and k2 != null and (k2 as Node).get_parent() == game)
	ms.state = "idle"
	game.missions = null
	game.director = null


## The driver's side is blocked and a passenger sits in the passenger seat: the passenger climbs out first and
## the player only slides across once that seat is free (no two bodies in one seat), then both are out.
func _blocked_exit_with_passenger(car, p) -> void:
	await frames(30)
	var cx: Transform3D = car.global_transform
	var hw: float = CarModel.STYLES[car.style].hw
	var wall := _box(Vector3(0.5, 2.5, 8), cx * Vector3(-(hw + 0.35 + 0.25), 1.25, 0))
	wall.basis = cx.basis.orthonormalized()
	ce.start_in_car()
	var kit: Node3D = Figure.new()
	kit.name = "KitBlocked"
	game.add_child(kit)
	ce.board_passenger(kit, "kit", true)
	await frames(30)
	var seated: bool = ce.passenger_seated()
	await press("enter_car")
	var overlap := false
	var slid := false
	for i in 1500:
		if ce.state == CarEntry.EXIT and ce._doors != null and ce._dside == "passenger":
			var off: float = (p.global_position - ce._seat_at("driver", p.figure.hip_height()).origin).length()
			if off > 0.05:
				slid = true
				if ce.passenger == kit and (ce._pas == CarEntry.P_SEATED or ce._pas == CarEntry.P_OUT):
					overlap = true
		if ce.state == CarEntry.FOOT and ce.passenger == null:
			break
		await physics_frame
	await frames(30)
	check("blocked_exit_passenger_out_first", seated and slid and not overlap and ce.state == CarEntry.FOOT
		and ce.passenger == null and kit.get_parent() == game, "seated %s slid %s overlap %s state %d" % [seated, slid, overlap, ce.state])
	var apart: float = Vector2(kit.global_position.x - p.global_position.x, kit.global_position.z - p.global_position.z).length()
	check("blocked_exit_stand_apart", apart > 0.6, "%.2f m apart" % apart)
	kit.queue_free()
	wall.queue_free()
	await frames(5)


## Taking a traffic car: its driver is dragged out of the driver's door first, then the player gets in.
func _drag_tests(car, p, tr) -> void:
	var tc := FakeTrafficCar.new()
	tc.style = "hatch"
	game.add_child(tc)
	tc.global_transform = Transform3D(Basis(), Vector3(-12, 0, 0))
	tr.cars.append(tc)
	p.place(Vector3(-12 - 2.2, 0.05, -1.0), 0.0)
	await frames(20)
	await press("enter_car")
	check("traffic_car_targeted", ce.state == CarEntry.WALK_TO and ce._drag, "state %d drag %s" % [ce.state, ce._drag])
	var dragged := false
	var npc: Node3D = null
	for i in 1500:
		if ce._npc != null and is_instance_valid(ce._npc):
			dragged = true
			npc = ce._npc
		if ce.state == CarEntry.DRIVE:
			break
		await physics_frame
	check("driver_dragged_out", dragged and ce.state == CarEntry.DRIVE and car.global_position.distance_to(Vector3(-12, 0, 0)) < 0.7,
		"dragged %s state %d" % [dragged, ce.state])
	check("dragged_driver_runs_off", npc != null and is_instance_valid(npc) and ce._fleeing.size() == 1
		and npc.global_position.distance_to(car.global_position) > 1.5, "fleeing %d" % ce._fleeing.size())
	await frames(1300)
	check("dragged_driver_gone_later", npc == null or not is_instance_valid(npc))


## The inventory's torch in the player's left hand (player.gd torch_hand / held_torch): lit on foot, put away
## in the car, back in the hand after getting out; the beam turns towards the camera's heading.
func _torch_tests(car, p) -> void:
	var inv: Node = Inventory.new()
	game.add_child(inv)
	game.inventory = inv
	inv.setup(game)
	inv.set_story_mode(false)
	if ce.driving():
		await press("enter_car")
		await until_state(CarEntry.FOOT, 900)
	await frames(10)
	var err: String = inv.equip("torch")
	await frames(10)
	var t = p.held_torch()
	check("torch_in_left_hand", err == "" and t != null and t.get_parent() == p.torch_hand() and inv.torch_lit(),
		"err '%s' held %s" % [err, t != null])
	p.face_yaw = 0.0
	p.yaw = 0.6
	await process_frame
	await process_frame
	var fw: Vector3 = -(inv.torch.light.global_basis.z as Vector3)     # the beam as drawn
	check("torch_beam_follows_look", t != null and absf(atan2(-fw.x, -fw.z) - 0.6) < 0.05, "beam heading %.2f" % atan2(-fw.x, -fw.z))
	p.yaw = 3.0
	await process_frame
	await process_frame
	fw = -(inv.torch.light.global_basis.z as Vector3)
	check("torch_beam_turn_limited", absf(atan2(-fw.x, -fw.z) - p.TORCH_SWING) < 0.05, "beam heading %.2f" % atan2(-fw.x, -fw.z))
	await press("enter_car")
	await until_state(CarEntry.DRIVE, 900)
	await frames(10)
	check("torch_away_in_car", p.held_torch() == null and not inv.torch_lit())
	await press("enter_car")
	await until_state(CarEntry.FOOT, 900)
	await frames(10)
	check("torch_back_after_getting_out", p.held_torch() != null and inv.torch_lit())