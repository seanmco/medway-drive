extends SceneTree
## Contact sheets of every car body in the real game's light (windowed): godot --path . --script res://tools/car_look.gd
##   -- --out=<absolute folder> [--set=near,lod,parked,night,doors,damage,player] [--cars=hatch,bus] [--hour=13]
## The cars stand on a flat slab 60 m over the start place, so nothing hides them and every distance is exact.

const CW := 520
const CH := 340
var g: Node3D
var slab: StaticBody3D
var max_cars := 0
var cam: Camera3D
var out := ""
var at := Vector3.ZERO
var styles: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var sets := ["near", "lod", "parked", "night", "doors", "damage", "player"]
	styles = CarModel.STYLES.keys() + CarModel.TRAFFIC_ONLY.keys()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--set="): sets = Array(a.substr(6).split(","))
		if a.begins_with("--cars="): styles = Array(a.substr(7).split(","))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 10: await process_frame
	if g.get("wanted") == null:
		print("LOOK the game does not load")
		quit(1)
		return
	g.wanted.enabled = false
	g._police_on(false)
	g._start(0)
	var t0 := Time.get_ticks_msec()
	while (g.waiting_spawn or not g.warmup.done) and Time.get_ticks_msec() - t0 < 240000: await process_frame
	print("LOOK spawned ", Time.get_ticks_msec() - t0, " ms, warm ", g.warmup.done)
	g._street_events_off()
	max_cars = g.traffic.max_cars
	g.traffic.max_cars = 0
	g.traffic.clear()
	g.traffic.set_physics_process(false)
	g.hud.hide()
	for c in g.get_children():
		if c is CanvasLayer: c.hide()
	at = g.car.global_position + Vector3(0, 60, 0)
	slab = StaticBody3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(400, 1, 400)
	var cs := CollisionShape3D.new(); cs.shape = bs; slab.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = bs.size
	mi.mesh = bm
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.2, 0.2, 0.205); mat.roughness = 0.9
	mi.material_override = mat
	slab.add_child(mi)
	g.add_child(slab)
	slab.global_position = at - Vector3(0, 0.5, 0)
	slab.collision_layer = 1
	g.set_process(false)
	cam = Camera3D.new()
	cam.far = 600.0
	g.add_child(cam)
	cam.make_current()
	for s in sets:
		await call("_set_" + s)
		print("LOOK set ", s)
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	print("LOOK done")
	quit()


func _col(style: String, k := 0) -> Color:
	return Color.html(str(CarModel.spec(style).colour)).srgb_to_linear()


func _car(style: String, pos: Vector3, col := Color(-1, 0, 0)) -> TrafficCar:
	var c: TrafficCar = g.traffic._obtain(style, _col(style) if col.r < 0 else col, 0)
	c.start_free(pos, Vector2(0, 1))
	CarModel.set_lights(c.parts, false)
	CarModel.set_brake(c.parts, false)
	return c


func _gone(c: Node3D) -> void:
	c.visible = false
	c.queue_free()


func _snap(from: Vector3, look: Vector3, fov: float, wait := 3) -> Image:
	cam.fov = fov
	cam.look_at_from_position(from, look, Vector3.UP)
	for i in wait: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var w := img.get_width(); var h := img.get_height()
	var cw := mini(w, int(h * float(CW) / CH))
	img = img.get_region(Rect2i((w - cw) / 2, 0, cw, h))
	img.resize(CW, CH, Image.INTERPOLATE_LANCZOS)
	return img


func _sheet(name: String, cells: Array, cols: int) -> void:
	var rows := ceili(float(cells.size()) / cols)
	var im := Image.create(cols * CW, rows * CH, false, Image.FORMAT_RGB8)
	for i in cells.size():
		im.blit_rect(cells[i], Rect2i(0, 0, CW, CH), Vector2i((i % cols) * CW, (i / cols) * CH))
	im.save_png(out + "/" + name + ".png")
	print("LOOK sheet ", name)


func _sheets(name: String, cells: Array, cols: int, rows: int) -> void:
	var n := cols * rows
	for k in ceili(float(cells.size()) / n):
		_sheet("%s_%d" % [name, k], cells.slice(k * n, (k + 1) * n), cols)


func _dims(style: String) -> Vector3:
	return Vector3(float(CarModel.spec(style).hw), CarModel.roof_top(style), float(CarModel.spec(style).len) * 0.5)


## A view that fits the car: dir is the way from the car to the camera.
func _fit(style: String, dir: Vector3, fill := 1.15, dist := 0.0) -> Array:
	var d := _dims(style)
	var mid := at + Vector3(0, d.y * 0.5, 0)
	var r := d.z * fill
	if dist <= 0.0:
		dist = r * 2.9
	return [mid + dir.normalized() * dist, mid, rad_to_deg(2.0 * atan(r / 1.45 / dist))]


func _set_near() -> void:
	var cells := []
	for s in styles:
		var c := _car(s, at)
		for dir in [Vector3(0.75, 0.3, 1), Vector3(-0.75, 0.35, -1), Vector3(1, 0.06, 0)]:
			var v := _fit(s, dir)
			cells.append(await _snap(v[0], v[1], v[2]))
		_gone(c)
	_sheets("near", cells, 3, 4)


func _set_lod() -> void:
	var cells := []
	for s in styles:
		var c := _car(s, at)
		for q in [[24.0, false], [26.0, false], [78.5, false], [82.0, false], [90.0, true]]:
			c.set_far(q[1])
			var v := _fit(s, Vector3(0.75, 0.25, 1), 1.15, q[0])
			cells.append(await _snap(v[0], v[1], v[2]))
		_gone(c)
	_sheets("lod", cells, 5, 5)


func _set_parked() -> void:
	var cells := []
	for s in styles:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = CarModel.parked_mesh(s)
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D())
		mm.set_instance_color(0, Color.html(str(CarModel.spec(s).colour)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		g.add_child(mmi)
		mmi.global_position = at
		for dir in [Vector3(0.75, 0.3, 1), Vector3(-0.75, 0.35, -1)]:
			var v := _fit(s, dir)
			cells.append(await _snap(v[0], v[1], v[2]))
		_gone(mmi)
	_sheets("parked", cells, 4, 5)


func _set_night() -> void:
	var was: float = g.daynight.hour
	g.daynight.set_hour(22.5)
	for i in 30: await process_frame
	var cells := []
	for s in styles:
		var c := _car(s, at)
		CarModel.set_lights(c.parts, true)
		var v := _fit(s, Vector3(0.5, 0.2, 1))
		cells.append(await _snap(v[0], v[1], v[2]))
		v = _fit(s, Vector3(-0.5, 0.2, -1))
		cells.append(await _snap(v[0], v[1], v[2]))
		CarModel.set_brake(c.parts, true, 3.5)
		cells.append(await _snap(v[0], v[1], v[2]))
		v = _fit(s, Vector3(0.5, 0.2, 1), 1.15, 50.0)
		cells.append(await _snap(v[0], v[1], v[2]))
		v = _fit(s, Vector3(-0.5, 0.2, -1), 1.15, 50.0)
		cells.append(await _snap(v[0], v[1], v[2]))
		v = _fit(s, Vector3(-0.5, 0.2, -1), 1.15, 90.0)
		c.set_far(true)
		cells.append(await _snap(v[0], v[1], v[2]))
		_gone(c)
	_sheets("night", cells, 6, 5)
	g.daynight.set_hour(was)
	for i in 30: await process_frame


func _set_doors() -> void:
	var cells := []
	for s in styles:
		var c := _car(s, at)
		var cd := CarDoors.of(c)
		if cd != null:
			for side in cd.sides(): cd.set_open_now(side, true)
		for dir in [Vector3(-1, 0.35, 0.5), Vector3(1, 0.35, -0.5)]:
			var v := _fit(s, dir)
			cells.append(await _snap(v[0], v[1], v[2]))
		_gone(c)
	_sheets("doors", cells, 4, 5)


func _set_damage() -> void:
	var cells := []
	for s in styles:
		var c := _car(s, at)
		var v := _fit(s, Vector3(0.75, 0.3, 1))
		for q in [[25.0, false], [50.0, false], [85.0, false], [100.0, true]]:
			CarModel.set_damage(c.parts, q[0], q[1])
			cells.append(await _snap(v[0], v[1], v[2]))
		_gone(c)
	_sheets("damage", cells, 4, 5)


## The player's own car, on the road where the game started.
func _set_player() -> void:
	var cells := []
	var car: Car = g.car
	var home := car.global_position
	slab.position.y += 500.0
	for s in styles:
		if not CarModel.STYLES.has(s): continue
		car.set_style(s)
		car.place(home + Vector3(0, 0.4, 0), Vector3(0, 0, 1))
		for i in 150: await physics_frame
		var low := INF
		for w in car.wheels:
			var q := PhysicsRayQueryParameters3D.create(w.global_position, w.global_position + Vector3.DOWN * 2.0, car.collision_mask, [car.get_rid()])
			var hit := car.get_world_3d().direct_space_state.intersect_ray(q)
			var gap: float = w.global_position.y - float(CarModel.spec(s).wr) - (hit.position.y if not hit.is_empty() else -99.0)
			low = gap if absf(gap) > absf(low) or low == INF else low
		print("LOOK player %s worst tyre underside above the road %.3f m" % [s, low])
		var keep := at
		at = car.global_position
		for dir in [Vector3(0.75, 0.3, 1), Vector3(-0.75, 0.35, -1), Vector3(1, 0.06, 0)]:
			var v := _fit(s, dir)
			cells.append(await _snap(v[0], v[1], v[2]))
		at = keep
	slab.position.y -= 500.0
	_sheets("player", cells, 3, 4)


## The same paint on a car in traffic, on the player's kind of body, and on a parked one, side by side.
func _set_paint() -> void:
	var cells := []
	for q in [["golf", "#8a1318"], ["golf", "#5a6068"], ["fiesta", "#1f3f7a"], ["hatch", "#c8ccd0"], ["civic", "#24452f"], ["hatch", "#e2b007"]]:
		var a := _car(q[0], at + Vector3(-1.5, 0, 0), Color.html(q[1]).srgb_to_linear())
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = CarModel.parked_mesh(q[0])
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D())
		mm.set_instance_color(0, Color(q[1]))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		g.add_child(mmi)
		mmi.global_position = at + Vector3(1.5, 0, 0)
		cells.append(await _snap(at + Vector3(0, 3, 9), at + Vector3(0, 0.6, 0), 34.0))
		_gone(a)
		_gone(mmi)
	_sheets("paint", cells, 3, 2)


## The changes of level as the game shows them: the game's own field of view, the middle of the picture at its real size.
func _set_pop() -> void:
	var cells := []
	for s in styles:
		var c := _car(s, at)
		for q in [[24.0, false], [26.5, false], [78.0, false], [82.5, false], [94.0, true]]:
			c.set_far(q[1])
			var v := _fit(s, Vector3(0.75, 0.12, 1), 1.15, q[0])
			cam.fov = 70.0
			cam.look_at_from_position(v[0], v[1], Vector3.UP)
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var w := 260; var h := 170
			img = img.get_region(Rect2i((img.get_width() - w) / 2, (img.get_height() - h) / 2, w, h))
			img.resize(CW, CH, Image.INTERPOLATE_NEAREST)
			cells.append(img)
		_gone(c)
	_sheets("pop", cells, 5, 5)


## A patrol car's beacons, flashed by police.gd's own lamps, near and far, day and night.
func _set_beacons() -> void:
	var cells := []
	var pol = g.police
	for hour in [13.0, 22.5]:
		g.daynight.set_hour(hour)
		for i in 30: await process_frame
		var c := _car("police", at)
		CarModel.set_lights(c.parts, hour > 20.0)
		var bar: Node3D = pol._take_bar(c)
		for d in [0.0, 50.0, 90.0]:
			for k in 2:
				pol._lamps(bar, pol._mat_a if k == 0 else pol._mat_off, pol._mat_b if k == 1 else pol._mat_off)
				if d > 84.0: c.set_far(true)
				var v := _fit("police", Vector3(0.5, 0.3, 1), 1.15, d)
				cells.append(await _snap(v[0], v[1], v[2]))
		pol._give_bar(bar)
		_gone(c)
	_sheets("beacons", cells, 3, 4)
	g.daynight.set_hour(13.0)
	for i in 30: await process_frame


## Getting in and out through the door with the game's own code, on the road, then the driver at the wheel.
func _set_entry() -> void:
	var cells := []
	var car: Car = g.car
	var ce: Node = g.car_entry
	slab.position.y += 500.0
	var home := car.global_position
	for s in styles:
		if not CarModel.STYLES.has(s): continue
		car.set_style(s)
		car.place(home + Vector3(0, 0.4, 0), Vector3(0, 0, 1))
		for i in 90: await physics_frame
		var xf := car.global_transform
		var look := xf * Vector3(-0.4, 0.8, 0.3)
		var eye := xf * Vector3(-3.6, 1.7, 3.0)
		ce.start_on_foot(xf * Vector3(-2.6, 0.1, 0.3), 0.0)
		for i in 20: await physics_frame
		ce._try_enter()
		var n := 0
		var shots := 0
		while ce.state != ce.DRIVE and n < 900:
			await physics_frame
			n += 1
			if ce.state == ce.ENTER and shots < 3 and ce._t > [0.1, 0.5, 1.0][shots] or ce.state == ce.ENTER and shots < 3 and n % 45 == 0:
				cells.append(await _snap(eye, look, 50.0, 0))
				shots += 1
		print("LOOK entry %s in after %d ticks, state %d, shots %d" % [s, n, ce.state, shots])
		while shots < 3:
			cells.append(await _snap(eye, look, 50.0, 0)); shots += 1
		for i in 60: await physics_frame
		cells.append(await _snap(car.global_transform * Vector3(-2.3, 1.5, 1.6), car.global_transform * Vector3(-0.35, 1.0, 0.1), 40.0))
		ce._begin_exit()
		n = 0
		while ce.state != ce.FOOT and n < 900:
			await physics_frame
			n += 1
			if n == 60: cells.append(await _snap(eye, look, 50.0, 0))
		print("LOOK entry %s out after %d ticks, state %d" % [s, n, ce.state])
		ce.start_in_car()
	slab.position.y -= 500.0
	_sheets("entry", cells, 5, 4)


## Live traffic and parked cars in the street, by day and by night.
func _set_street() -> void:
	var cells := []
	slab.position.y += 500.0
	g.traffic.set_physics_process(true)
	g.traffic.max_cars = max_cars
	g.set_process(true)
	for hour in [13.0, 22.0]:
		g.daynight.set_hour(hour)
		for i in 900: await process_frame
		var near: Array = []
		for c in g.traffic.cars:
			if is_instance_valid(c) and c.visible: near.append(c)
		near.sort_custom(func(a, b): return a.global_position.distance_to(g.car.global_position) < b.global_position.distance_to(g.car.global_position))
		print("LOOK street hour %.0f, %d cars in traffic" % [hour, near.size()])
		for k in mini(6, near.size()):
			var c: Node3D = near[k]
			if not is_instance_valid(c): continue
			var b := c.global_transform
			cells.append(await _snap(b * Vector3(3.5, 2.4, 9.0), b * Vector3(0, 0.6, 0), 55.0, 1))
			print("LOOK street car %s at %.0f m" % [c.style, b.origin.distance_to(g.car.global_position)])
		var kerb := 0
		for key in g.car_entry.parked_tiles:
			for e in g.car_entry.parked_tiles[key].cars:
				if kerb >= 3 or not is_instance_valid(e[0]): continue
				var x: Transform3D = (e[0].get_parent() as Node3D).global_transform * e[2]
				if x.origin.distance_to(g.car.global_position) > 250.0: continue
				kerb += 1
				cells.append(await _snap(x * Vector3(3.0, 2.4, 8.0), x * Vector3(0, 0.6, 0), 55.0, 2))
	g.set_process(false)
	g.traffic.max_cars = 0
	_sheets("street", cells, 3, 6)