extends SceneTree
## Headless test for car doors (scripts/car_doors.gd, door meshes in scripts/car_model.gd).
## Godot --headless --path . --script res://tools/car_doors_test.gd
## Every style (STYLES and TRAFFIC_ONLY): the right doors exist, open and close in about 0.6 s, eased,
## reverse when pressed mid-swing, stay on their hinge at the pillar, carry their window glass, leave the
## stand point outside the body and clear of the open door, dent with the body, and swing with no
## per-frame allocation. Prints "TEST car_doors PASS/FAIL (n failed)".

const Doors = preload("res://scripts/car_doors.gd")

var failed := 0
var checks := 0


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("  FAIL ", what)


func _initialize() -> void:
	_run.call_deferred()   # the root is in the tree once the main loop starts


func _run() -> void:
	var styles: Array = CarModel.STYLES.keys() + CarModel.TRAFFIC_ONLY.keys()
	# the lofted bodies, then the modelled ones (a style without one is lofted again: new_cars_test.gd says so)
	for loft in [true, false]:
		CarModel.force_loft = loft
		for style in styles:
			_test_style(style)
	_test_no_alloc()
	CarModel.force_loft = true
	_test_cut()
	print("TEST car_doors %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	quit(1 if failed > 0 else 0)


func _step(cd: Node, secs: float, dt := 1.0 / 60.0) -> void:
	var t := 0.0
	while t < secs - 0.0001:
		cd._process(dt)
		t += dt


func _test_style(style: String) -> void:
	var st: Dictionary = CarModel.spec(style)
	var parts: Dictionary = CarModel.body(Color(0.4, 0.5, 0.6), 1.0, false, style)
	var root: Node3D = parts.root
	get_root().add_child(root)
	# put the car somewhere turned, so world points really go through the car's transform
	root.global_transform = Transform3D(Basis(Vector3.UP, 0.7), Vector3(12.0, 3.0, -40.0))
	var cd: Node = parts.get("doors")
	_check(cd != null and cd is Doors, "%s: body() returns parts.doors" % style)
	if cd == null:
		return
	_check(Doors.of(root) == cd, "%s: CarDoors.of(root)" % style)
	var want := 1 if style == "bus" else (2 if int(st.get("doors", 4)) == 2 else 4)
	var sides: PackedStringArray = cd.sides()
	_check(sides.size() == want, "%s: %d doors (got %d)" % [style, want, sides.size()])
	if style != "bus":
		_check(cd.has_door("driver") and cd.has_door("passenger"), "%s: driver and passenger doors" % style)
	_check(not cd.open("boot"), "%s: unknown side refused" % style)
	var inv := root.global_transform.affine_inverse()
	for side in sides:
		var node: Node3D = cd.door_node(side)
		var i := 0
		for k in sides.size():
			if sides[k] == side:
				i = k
		var d: Dictionary = CarModel.doors_of(style)[i]
		var sx := signf(float(d.lr))
		var mesh: ArrayMesh = node.mesh
		var glb: bool = parts.get("glb", false)
		var gi := CarModel.surface_of(mesh, "glass") if glb else 1
		_check(gi >= 0 and (mesh.get_surface_count() == 2 or glb), "%s %s: panel and glass surfaces" % [style, side])
		var glass_v: PackedVector3Array = mesh.surface_get_arrays(gi)[Mesh.ARRAY_VERTEX]
		var paint_v: PackedVector3Array = mesh.surface_get_arrays(1 if gi == 0 else 0)[Mesh.ARRAY_VERTEX]
		_check(style == "bus" or not glb or gi == 1, "%s %s: window on surface 1, where car_entry.gd looks" % [style, side])
		_check(glass_v.size() >= 6 and paint_v.size() >= 12, "%s %s: door has a panel and a window" % [style, side])
		_check(paint_v.size() / 3 < 8000, "%s %s: under 8000 triangles" % [style, side])
		# hinge on the outer skin at the door's front edge, by the pillar
		var hinge_l: Vector3 = inv * cd.hinge_world_point(side)
		_check(absf(hinge_l.z - float(d.z1)) < 0.01, "%s %s: hinge at the front edge (z %.3f vs %.3f)" % [style, side, hinge_l.z, float(d.z1)])
		_check(absf(absf(hinge_l.x) - float(st.hw)) < 0.25 and signf(hinge_l.x) == sx, "%s %s: hinge on its own side at the skin" % [style, side])
		var aabb := mesh.get_aabb()
		_check(aabb.end.z <= (0.12 if glb else 0.01) and aabb.position.z < -0.5, "%s %s: the door lies behind its hinge" % [style, side])
		# shut
		_check(cd.is_closed(side) and not cd.is_open(side), "%s %s: starts shut" % [style, side])
		var pos0 := node.global_position
		var rear_l := _rear_glass(glass_v)
		var rear_w0 := node.global_transform * rear_l
		# open: eased, about 0.6 s
		_check(cd.open(side), "%s %s: open() accepted" % [style, side])
		_check(cd.is_open(side) and cd.is_moving(side), "%s %s: opening" % [style, side])
		_step(cd, 0.15)
		var early: float = cd.openness(side)
		_check(early > 0.0 and early < 0.25, "%s %s: eased start (%.3f at 0.15 s)" % [style, side, early])
		_step(cd, 0.4)
		_check(not cd.is_fully_open(side), "%s %s: not open before 0.6 s" % [style, side])
		_step(cd, 0.1)
		_check(cd.is_fully_open(side) and not cd.is_moving(side), "%s %s: fully open after ~0.6 s" % [style, side])
		_check(absf(node.rotation.y - (-float(d.lr) * float(d.max))) < 0.001, "%s %s: open angle" % [style, side])
		_check(node.global_position.distance_to(pos0) < 0.0001, "%s %s: hinge did not move" % [style, side])
		# the back of the window swings outwards with the door
		var rear_w1 := node.global_transform * rear_l
		var out_l := (inv * rear_w1).x * sx - (inv * rear_w0).x * sx
		_check(out_l > 0.3, "%s %s: window glass swings out with the door (%.2f m)" % [style, side, out_l])
		# the stand point: on the ground, outside the body, behind the open door
		var p: Vector3 = cd.door_world_point(side)
		var pl := inv * p
		_check(absf(pl.y) < 0.001, "%s %s: stand point on the ground" % [style, side])
		_check(signf(pl.x) == sx and absf(pl.x) > float(st.hw) + 0.3, "%s %s: stand point outside the body (x %.2f)" % [style, side, pl.x])
		var a := Vector2(hinge_l.x, hinge_l.z)
		var b3 := inv * (node.global_transform * _rear_glass(paint_v))
		var b := Vector2(b3.x, b3.z)
		var q := Vector2(pl.x, pl.z)
		var seg := Geometry2D.get_closest_point_to_segment(q, a, b)
		_check(q.distance_to(seg) > 0.2, "%s %s: stand point clear of the open door (%.2f m)" % [style, side, q.distance_to(seg)])
		# clear of the whole swing: further from the hinge than the door is long, with room for a body
		var dlen := float(d.z1) - float(d.z0)
		_check(q.distance_to(a) > dlen + 0.25, "%s %s: stand point clear of the swing (%.2f m from the hinge, door %.2f m)" % [style, side, q.distance_to(a), dlen])
		_check(pl.z < float(d.z0) and pl.z > float(d.z0) - 0.5, "%s %s: stand point just behind the door's back edge" % [style, side])
		var el: Vector3 = inv * cd.entry_world_point(side)
		_check(absf(el.y) < 0.001 and float(d.z0) < el.z and el.z < float(d.z1), "%s %s: entry point on the ground in the doorway" % [style, side])
		_check(signf(el.x) == sx and absf(el.x) > float(st.hw) - 0.15 and absf(el.x) < float(st.hw) + 0.35, "%s %s: entry point at the door line (x %.2f)" % [style, side, el.x])
		var f: Vector3 = cd.door_world_facing(side)
		var fl := inv.basis * f
		var want_f := Vector3(el.x - pl.x, 0.0, el.z - pl.z).normalized()
		_check(fl.dot(want_f) > 0.99 and fl.x * sx < -0.3, "%s %s: facing the doorway, into the car" % [style, side])
		var seat_l: Vector3 = inv * cd.seat_world_point(side)
		_check(absf(seat_l.x) < float(st.hw) - 0.1, "%s %s: seat inside the body" % [style, side])
		if style != "van" and style != "bus":
			_check(float(d.z0) + 0.05 < seat_l.z and seat_l.z < float(d.z1), "%s %s: the seat's hips are inside the doorway" % [style, side])
		# the static car-space helpers agree with the node
		_check(Doors.stand_local(style, side).distance_to(pl) < 0.001 and Doors.entry_local(style, side).distance_to(el) < 0.001 and Doors.seat_local(style, side).distance_to(seat_l) < 0.001, "%s %s: stand/entry/seat_local match" % [style, side])
		# close, and the cancel: open again mid-swing reverses from where it is
		_check(cd.close(side), "%s %s: close() accepted" % [style, side])
		_step(cd, 0.3)
		var mid: float = cd.openness(side)
		_check(mid > 0.2 and mid < 0.8, "%s %s: half shut at 0.3 s (%.2f)" % [style, side, mid])
		cd.open(side)
		_step(cd, 0.1)
		_check(cd.openness(side) > mid, "%s %s: pressing again reverses" % [style, side])
		cd.close(side)
		_step(cd, 0.7)
		_check(cd.is_closed(side) and absf(node.rotation.y) < 0.0001, "%s %s: shut again" % [style, side])
		# the get-in timing: open in 0.3 s, close in 0.25 s; signals once per finished swing, none for a no-op
		var got := [0, 0]
		var on_o := func(_s: String) -> void: got[0] += 1
		var on_c := func(_s: String) -> void: got[1] += 1
		cd.door_opened.connect(on_o)
		cd.door_closed.connect(on_c)
		cd.open(side, 0.3)
		_step(cd, 0.25)
		_check(not cd.is_fully_open(side), "%s %s: not open before 0.3 s" % [style, side])
		_step(cd, 0.0667)
		_check(cd.is_fully_open(side) and got[0] == 1, "%s %s: open(side, 0.3) open in 0.3 s, door_opened once" % [style, side])
		cd.open(side)
		_check(got[0] == 1 and cd.is_fully_open(side), "%s %s: open() on an open door: no signal" % [style, side])
		cd.close(side, 0.25)
		_step(cd, 0.2)
		_check(not cd.is_closed(side), "%s %s: not shut before 0.25 s" % [style, side])
		_step(cd, 0.0667)
		_check(cd.is_closed(side) and got[1] == 1, "%s %s: close(side, 0.25) shut in 0.25 s, door_closed once" % [style, side])
		cd.close(side)
		_check(got[1] == 1, "%s %s: close() on a shut door: no signal" % [style, side])
		cd.door_opened.disconnect(on_o)
		cd.door_closed.disconnect(on_c)
	# all four at once, then close_all
	for side in sides:
		cd.open(side)
	_step(cd, 0.7)
	var all_open := true
	for side in sides:
		all_open = all_open and cd.is_fully_open(side)
	_check(all_open, "%s: every door open together" % style)
	cd.close_all(true)
	var all_shut := true
	for side in sides:
		all_shut = all_shut and cd.is_closed(side)
	_check(all_shut, "%s: close_all(true)" % style)
	if style == "bus":
		# both leaves, opening away from each other
		var a: Node3D = parts.door_mis[0]
		var b: Node3D = parts.door_mis[1]
		cd.open("passenger")
		_step(cd, 0.7)
		_check(a.rotation.y < -1.3 and b.rotation.y > 1.3 and a.position.z > b.position.z + 1.3, "bus: two leaves open away from each other (%.2f, %.2f)" % [a.rotation.y, b.rotation.y])
		cd.close("passenger")
		_step(cd, 0.7)
		_check(a.rotation.y == 0.0 and b.rotation.y == 0.0, "bus: both leaves shut")
		_check(CarModel.seat_point("bus", -1.0).z > float(st.wz) + float(st.wr) and CarModel.seat_point("bus", -1.0).x < 0.0, "bus: the driver sits ahead of the front wheel, on the right")
	if parts.get("glb", false):
		# a modelled door keeps its shape; its window crazes with the rest
		var dm: MeshInstance3D = cd.door_node(sides[0])
		var gs := CarModel.surface_of(dm.mesh, "glass")
		CarModel.set_damage(parts, 80.0)
		_check(dm.get_surface_override_material(gs) == CarModel._shared("glass_crazed"), "%s: door window crazed" % style)
		CarModel.set_damage(parts, 0.0)
		_check(dm.get_surface_override_material(gs) == CarModel._shared("glass_clear"), "%s: door window whole again" % style)
		root.queue_free()
		return
	# damage: doors dent with the body and come back clean
	var clean: Mesh = cd.door_node(sides[0]).mesh
	CarModel.set_damage(parts, 50.0)
	_check(cd.door_node(sides[0]).mesh != clean, "%s: door dented with the body" % style)
	CarModel.set_damage(parts, 0.0)
	_check(cd.door_node(sides[0]).mesh == clean, "%s: door clean again" % style)
	root.queue_free()


## Triangles of a body loft lying on a door's patch of the side (out near the skin, inside its length).
func _side_tris(v: PackedVector3Array, doors: Array, st: Dictionary) -> int:
	var n := 0
	for i in range(0, v.size(), 3):
		var c := (v[i] + v[i + 1] + v[i + 2]) / 3.0
		if absf(c.x) < 0.8 * float(st.hw):
			continue
		for d in doors:
			if signf(c.x) == signf(float(d.lr)) and c.z > float(d.z0) + 0.01 and c.z < float(d.z1) - 0.01:
				n += 1
				break
	return n


## The glass vertex furthest back (towards the door's free edge).
func _rear_glass(v: PackedVector3Array) -> Vector3:
	var best := Vector3.ZERO
	for p in v:
		if p.z < best.z:
			best = p
	return best


func _test_no_alloc() -> void:
	var parts: Dictionary = CarModel.body(Color(0.5, 0.5, 0.5), 1.0, false, "estate")
	get_root().add_child(parts.root)
	var cd: Node = parts.doors
	for side in cd.sides():
		cd.open(side)
	cd._process(0.001)
	var objs := Performance.get_monitor(Performance.OBJECT_COUNT)
	var mem := Performance.get_monitor(Performance.MEMORY_STATIC)
	# 500 small steps mid-swing: no door finishes, so this is the steady per-frame path
	for k in 500:
		cd._process(0.0005)
	var objs2 := Performance.get_monitor(Performance.OBJECT_COUNT)
	var mem2 := Performance.get_monitor(Performance.MEMORY_STATIC)
	_check(objs2 == objs, "no objects made while swinging (%d -> %d)" % [objs, objs2])
	_check(mem2 - mem < 1024.0, "no memory growth while swinging (%d bytes)" % int(mem2 - mem))
	_check(cd.is_processing(), "processing while doors swing")
	_step(cd, 0.8)
	_check(not cd.is_processing(), "processing stops when the doors are still")
	parts.root.queue_free()


## The shell and side glass have the door panels cut out (and parked cars stay whole).
func _test_cut() -> void:
	for style in ["hatch", "wedge", "van", "bus"]:
		var st := CarModel.spec(style)
		var doors: Array = CarModel.doors_of(style)
		var whole := CarModel._loft_solid(style, CarModel._profile(style, "shell"), st.get("sec_shell", CarModel.SEC_SHELL), true, 1.0, 34, 13, false)
		var cut := CarModel._loft_solid(style, CarModel._profile(style, "shell"), st.get("sec_shell", CarModel.SEC_SHELL), true, 1.0, 34, 13, true)
		_check(_side_tris(whole.v, doors, st) > 0 and _side_tris(cut.v, doors, st) == 0, "%s: door holes cut in the shell" % style)
		var gw := CarModel._loft_solid(style, CarModel._profile(style, "glass"), st.get("sec_glass", CarModel.SEC_GLASS), false, 1.0, 34, 13, false)
		var gc := CarModel._loft_solid(style, CarModel._profile(style, "glass"), st.get("sec_glass", CarModel.SEC_GLASS), false, 1.0, 34, 13, true)
		_check(_side_tris(gw.v, doors, st) > 0 and _side_tris(gc.v, doors, st) == 0, "%s: door windows cut in the glass" % style)
	_check(CarModel.parked_mesh("hatch").get_surface_count() == 8, "parked mesh unchanged (8 surfaces)")
	# the bus's glazed door fills its hole up to the top of the side glass (no gap above it)
	var bd := CarModel.doors_of("bus")[0] as Dictionary
	var zc := (float(bd.z0) + float(bd.z1)) * 0.5
	var gtop := CarModel._span(CarModel._profile("bus", "glass"), zc).y
	var bm := CarModel.door_mesh("bus", 0, 1.0, 0)
	var btop := bm.get_aabb().end.y + CarModel.door_hinge("bus", 0, 1.0).y
	_check(absf(btop - gtop) < 0.02, "bus door reaches the top of the side glass (%.2f vs %.2f)" % [btop, gtop])
