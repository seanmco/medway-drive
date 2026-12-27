extends SceneTree
## Checks scripts/random_place.gd.
##   godot --headless --path . --script res://tools/random_place_test.gd -- --picks=400 [--seed=1] [--list=picks.json]
##       the data rules: that many picks, each looked at again here with its own reading of the map data
##   godot --path . --position -4000,100 --resolution 640x360 --audio-driver Dummy --max-fps 15
##       --script res://tools/random_place_test.gd -- --load=20 [--from=picks.json] [--part=0/2] [--pics=folder]
##       really goes there: the car must come to rest on its wheels, on a road, the right way up, near the place picked
## Set APPDATA to an empty folder first, so no save or setting is touched. Prints TEST lines; exit code 1 on a failure.

const RandomPlace = preload("res://scripts/random_place.gd")
const GAME := "extends \"res://scripts/main.gd\"\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\n"

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _run() -> void:
	if _arg("load") != "":
		await _loaded(int(_arg("load")))
	else:
		_data(int(_arg("picks", "400")))
	print("TEST random place %s" % ("PASS" if fails == 0 else "FAIL %d" % fails))
	quit(1 if fails > 0 else 0)


func _setup() -> RefCounted:
	var nav := Nav.new()
	nav.load_all()
	Terrain.setup()
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/meta.json"))
	var index := {}
	for k in JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/index.json")):
		index[k] = true
	var r := RandomPlace.new()
	r.remember = false
	r.setup(nav, meta, index)
	r.recent.clear()
	r.rng.seed = int(_arg("seed", "1"))
	return r


func _data(n: int) -> void:
	var r := _setup()
	var meta: Dictionary = r._meta
	var last := []
	var cells := {}
	var areas := {}
	var kinds := {}
	var list := []
	var slow := 0
	var lo := Vector2(INF, INF)
	var hi := -lo
	var t0 := Time.get_ticks_msec()
	for i in n:
		var t1 := Time.get_ticks_msec()
		var q: Dictionary = r.pick()
		var ms := Time.get_ticks_msec() - t1
		if i > 0: slow = maxi(slow, ms)
		else: print("TEST first pick %d ms (makes the list of squares)" % ms)
		if q.is_empty():
			fails += 1
			print("TEST pick %d FAIL nothing found" % i)
			continue
		var p := Vector2(q.x, q.z)
		var no := _look(p, meta)
		for o in last:
			if o.distance_to(p) < RandomPlace.RECENT_M: no.append("one of the last few")
		if str(q.name) == "" or str(q.area) == "": no.append("no name")
		if not no.is_empty():
			fails += 1
			print("TEST pick %d FAIL %s at %s: %s" % [i, q.name, p, ", ".join(no)])
		last.append(p)
		if last.size() > RandomPlace.RECENT: last.pop_front()
		cells[Vector2i((p / 1000.0).floor())] = true
		areas[q.area] = int(areas.get(q.area, 0)) + 1
		kinds[q.highway] = int(kinds.get(q.highway, 0)) + 1
		lo = lo.min(p)
		hi = hi.max(p)
		list.append([q.name, snappedf(p.x, 0.1), snappedf(p.y, 0.1)])
	print("TEST %d picks in %d ms (slowest %d), %d different square km of %d, from %s to %s" % [n, Time.get_ticks_msec() - t0, slow, cells.size(), r._cells.size(), lo, hi])
	print("TEST roads ", kinds)
	print("TEST areas ", areas)
	print("TEST turned away ", r.why)
	if _arg("list") != "":
		var f := FileAccess.open(_arg("list"), FileAccess.WRITE)
		f.store_string(JSON.stringify(list))


## The rules looked at again, straight from the tile files, not with random_place.gd's own code.
var _raw := {}

func _look(p: Vector2, meta: Dictionary) -> PackedStringArray:
	var no := PackedStringArray()
	if p.x < meta.x0 + 500 or p.y < meta.z0 + 500 or p.x > meta.x0 + meta.w - 500 or p.y > meta.z0 + meta.h - 500: no.append("map edge")
	var road := false
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var key := "%d_%d" % [floori(p.x / 1000.0) + dx, floori(p.y / 1000.0) + dz]
			if not _raw.has(key):
				if _raw.size() > 60: _raw.clear()
				_raw[key] = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
			for f in _raw[key]:
				var t: Dictionary = f.t
				var a = f.p
				if not a is Array or a.size() < 4: continue
				var d := INF
				var poly := PackedVector2Array()
				for i in range(0, a.size() - 1, 2):
					poly.append(Vector2(a[i], a[i + 1]) * 0.1)
					if i > 0: d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, poly[-2], poly[-1])))
				if d > 60.0 and not t.has("building") and not t.has("natural"): continue
				var hw := str(t.get("highway", ""))
				if d < 1.0 and hw in RandomPlace.OK_ROADS: road = true
				if d < 38.0 and (hw.begins_with("motorway") or hw.begins_with("trunk")): no.append("fast road at %.0f m" % d)
				if d < 28.0 and ((t.has("bridge") and t.bridge != "no") or (t.has("tunnel") and t.tunnel != "no" and not t.has("waterway"))): no.append("bridge or tunnel at %.0f m" % d)
				if t.has("building") and t.building != "no" and (d < 2.0 or Geometry2D.is_point_in_polygon(p, poly)): no.append("building")
				if str(t.get("natural", "")) == "water" and (d < 10.0 or Geometry2D.is_point_in_polygon(p, poly)): no.append("water")
	if not road: no.append("not on an ordinary road")
	return no


func _loaded(n: int) -> void:
	AudioServer.set_bus_mute(0, true)
	var s := GDScript.new()
	s.source_code = GAME
	s.reload()
	var g: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	g.set_script(s)
	root.add_child(g)
	for i in 5:
		await process_frame
	g.quality = 1
	g._apply_quality()
	g.wanted.enabled = false
	g._police_on(false)
	g.daynight.frozen = true
	g.daynight.set_hour(14.0)
	while not g.nav.ready:
		await process_frame
	var r := RandomPlace.new()
	r.remember = false
	r.setup(g.nav, g.meta, g.index)
	r.recent.clear()
	r.rng.seed = int(_arg("seed", "7"))
	var part := _arg("part", "0/1").split("/")
	r.rng.seed += int(part[0]) * 1000
	if _arg("pics") != "":
		DirAccess.make_dir_recursive_absolute(_arg("pics"))
	for i in n:
		var t0 := Time.get_ticks_msec()
		if not r.go(g):
			fails += 1
			print("TEST go %d FAIL nothing found" % i)
			continue
		while g.waiting_spawn and Time.get_ticks_msec() - t0 < 180000:
			await process_frame
		var took := Time.get_ticks_msec() - t0
		var said: String = g.msg_lbl.text
		var want: Vector2 = r.recent[-1]
		for k in 120:              # four seconds: dropped, bounced, at rest
			await physics_frame
		var a: Vector3 = g.car.global_position
		var lo := INF
		var hi := -INF
		for k in 60:
			await physics_frame
			lo = minf(lo, g.car.global_position.y)
			hi = maxf(hi, g.car.global_position.y)
		var p: Vector3 = g.car.global_position
		var no := PackedStringArray()
		if g.waiting_spawn: no.append("not loaded")
		var down := 0
		for w in g.car.wheels:
			if w.is_in_contact(): down += 1
		if down < 4: no.append("%d wheels down" % down)
		if g.car.global_basis.y.y < 0.95: no.append("leaning")
		if g.car.linear_velocity.length() > 0.3: no.append("moving %.1f m/s" % g.car.linear_velocity.length())
		if p.distance_to(a) > 0.5 or hi - lo > 0.05: no.append("not at rest")
		if Vector2(p.x, p.z).distance_to(want) > 8.0: no.append("%.0f m from the place picked" % Vector2(p.x, p.z).distance_to(want))
		var road: Dictionary = g.nearest_road(Vector2(p.x, p.z), 1, false, p.y)
		if road.is_empty() or road.d > float(road.road[3]) * 0.5: no.append("off the road")
		elif absf(p.y - road.h) > 1.2: no.append("%.1f m above the road" % (p.y - road.h))
		elif not str(road.road[2]) in RandomPlace.OK_ROADS: no.append("on a " + str(road.road[2]))
		if g._water_at(p.x, p.z): no.append("in water")
		# a clear space to stand in: nothing solid within the car's own size and a little more, save the ground
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.0, p + Vector3.UP * 40.0, 1)
		q.exclude = [g.car.get_rid()]
		q.hit_back_faces = true
		if not g.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): no.append("something overhead")
		if g.car_entry.driving() == false: no.append("not in the car")
		if said == "": no.append("no name shown")
		if not no.is_empty(): fails += 1
		print("TEST go %d %s \"%s\" at (%.0f, %.0f) in %d ms, %d wheels down %s" % [i, "PASS" if no.is_empty() else "FAIL", said, p.x, p.z, took, down, ", ".join(no)])
		if _arg("pics") != "" and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(480, 270, Image.INTERPOLATE_LANCZOS)
			img.save_jpg(_arg("pics").path_join("go_%s_%02d.jpg" % [part[0], i]), 0.85)
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
