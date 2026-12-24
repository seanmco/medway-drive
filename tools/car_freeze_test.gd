extends SceneTree
## Headless test of freezing the player's car. Godot 4.8 leaves NaN velocities in a VehicleBody3D that is frozen between
## physics ticks (a key, a button, a timer), and the car is lost when it is let go; Car._keep_finite() clears them.
##   godot --headless --path . --fixed-fps 60 --script res://tools/car_freeze_test.gd
## Prints "TEST car_freeze PASS/FAIL (n failed of N checks)".

const Ragdoll = preload("res://scripts/ragdoll.gd")
const Layers = preload("res://scripts/layers.gd")


## Looks at the bodies after every other node has had its physics turn: what the physics step is about to use.
class Watch extends Node:
	var car: Car
	var others: Array = []
	var bad := {}
	func _init() -> void:
		process_physics_priority = 1000
	func _physics_process(_dt: float) -> void:
		for b in [car] + others:
			var st := PhysicsServer3D.body_get_direct_state(b.get_rid())
			if not (st.transform.is_finite() and st.linear_velocity.is_finite() and st.angular_velocity.is_finite()):
				bad[b.name] = int(bad.get(b.name, 0)) + 1


var fails := 0
var count := 0
var world: Node3D
var car: Car
var watch: Watch


func _initialize() -> void:
	_watchdog()
	_run.call_deferred()


func _watchdog() -> void:
	await create_timer(120.0, true, true, true).timeout
	print("TEST car_freeze FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	count += 1
	if not ok:
		fails += 1
	print("  %s %s %s" % ["ok  " if ok else "FAIL", name, detail])


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func finite() -> bool:
	return car.global_transform.is_finite() and car.linear_velocity.is_finite() and car.angular_velocity.is_finite()


## A car standing on the floor, let go and settled.
func settle() -> void:
	car.freeze = false
	car.place(Vector3(0.0, 0.6, 0.0), Vector3(0.0, 0.0, 1.0))
	await ticks(180)
	watch.bad.clear()


func _run() -> void:
	world = Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(200, 1, 200)
	cs.shape = bs
	floor_body.add_child(cs)
	floor_body.position = Vector3(0, -0.5, 0)
	world.add_child(floor_body)
	car = Car.new()
	car.auto_input = true
	car.collision_layer = Layers.CARS
	car.collision_mask = Layers.CAR_MASK
	world.add_child(car)
	watch = Watch.new()
	watch.car = car
	world.add_child(watch)

	# frozen in a drawn frame, as a key or a button does it, and let go again with nothing else set
	await settle()
	var at := car.global_position
	await process_frame
	car.freeze = true
	await ticks(60)
	check("frozen in a drawn frame: no NaN reaches the physics step", watch.bad.is_empty(), str(watch.bad))
	check("the frozen car has not moved", car.global_position.distance_to(at) < 0.01)
	await process_frame
	car.freeze = false
	await ticks(240)
	check("let go: the car is still a car", finite() and watch.bad.is_empty(), str(watch.bad))
	check("let go: it stands where it was", finite() and car.global_position.distance_to(at) < 0.05, str(car.global_position))
	var spins := true
	for w in car.wheels:
		spins = spins and is_finite(w.get_rpm()) and w.transform.is_finite()
	check("let go: its wheels are sound", spins)

	# frozen in a physics tick (the hold at an unfinished road)
	await settle()
	await physics_frame
	car.freeze = true
	await ticks(60)
	car.freeze = false
	await ticks(120)
	check("frozen in a physics tick", finite() and watch.bad.is_empty(), str(watch.bad))

	# frozen while moving, the speed given back afterwards (the aerial view)
	await settle()
	car.linear_velocity = Vector3(0, 0, 12)
	await ticks(30)
	await process_frame
	var v := car.linear_velocity
	var spin := car.angular_velocity
	car.freeze = true
	await ticks(60)
	await process_frame
	car.freeze = false
	car.linear_velocity = v
	car.angular_velocity = spin
	await ticks(30)
	check("frozen at speed, the speed given back", finite() and watch.bad.is_empty() and car.linear_velocity.z > 8.0,
		"%s %s" % [car.linear_velocity, watch.bad])

	# somebody lying across the frozen car
	await settle()
	var rd: Node3D = Ragdoll.new()
	world.add_child(rd)
	await process_frame
	car.freeze = true
	var id: int = rd.spawn(Transform3D(Basis.IDENTITY, Vector3(1.6, 0.05, 0.3)), {}, Vector3(-5.0, 1.0, 0.0), Vector3.INF, 2.0, true)
	for b in rd._rigs[rd._id.find(id)].bodies:
		watch.others.append(b)
	var touched := false
	for i in 300:
		await physics_frame
		if rd.is_active(id) and rd.pelvis_position(id).distance_to(car.global_position) < 1.5:
			touched = true
	check("a person thrown against the frozen car", watch.bad.is_empty(), str(watch.bad))
	check("  (they did reach it)", touched)
	watch.others.clear()
	rd.queue_free()

	# whatever else might put a NaN in the car while it is running
	await settle()
	at = car.global_position
	await physics_frame
	car.apply_central_force(Vector3(NAN, NAN, NAN))
	await ticks(120)
	check("a NaN force does not stay in the car", finite() and car.global_position.distance_to(at) < 0.5, str(car.global_position))

	print("TEST car_freeze %s (%d failed of %d checks)" % ["PASS" if fails == 0 else "FAIL", fails, count])
	quit(1 if fails else 0)