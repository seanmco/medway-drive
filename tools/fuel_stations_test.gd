extends SceneTree
## Every fuel station in the running game: it stands there at three levels of detail, on the ground, solid, nothing old left
## inside it (no water, no tree in the roof or the way in), nothing of it on a public road or in the neighbours' houses, the
## walkers' lines on the ground, round all that is solid and whole, and a car drives in, stops at a pump and drives out again
## without a jolt.
##   godot --headless --path . --script res://tools/fuel_stations_test.gd [-- --only=id,id] [--from=0 --to=44]
## Pictures from the road instead (needs a window):
##   godot --path . --position -4000,100 --resolution 1600x900 --audio-driver Dummy --script res://tools/fuel_stations_test.gd -- --shots=C:/folder [--hour=22]
##   --views=file.json   {"id": [name, camera x, z, height, target x, z, height, lens], ...} instead of the view it finds
## A line "TEST fuel <id> PASS" or FAIL with the reasons for each, and one for all. Exit code 1 when one fails.

const GAME := "extends \"res://scripts/main.gd\"\nvar fix = null\nfunc _check_trouble(_dt: float) -> void:\n\tpass\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\nfunc _update_camera(dt: float) -> void:\n\tif fix == null:\n\t\tsuper(dt)\n\t\treturn\n\tcam.global_transform = fix\n"
const Layers = preload("res://scripts/layers.gd")
const JOLT := 25.0            # m/s2 up or down while a car drives in or out: more is a step in its way
const TILT := 20.0            # degrees

var g: Node3D
var bad := 0
var site := {}
var why := PackedStringArray()
var note := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k): return a.substr(k.length() + 3)
	return ""


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.position = Vector2i(-4000, 100)
	var s := GDScript.new()
	s.source_code = GAME
	s.reload()
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	g.set_script(s)
	root.add_child(g)
	root.position = Vector2i(-4000, 100)
	for i in 5: await process_frame
	g.autotest = true
	if _arg("shots") != "":
		g.quality = 3
		g._apply_quality()
	else:
		g.load_r = 1000.0            # the tiles round the place are enough
		g.unload_r = 1500.0
	g.traffic.max_cars = 0
	g.wanted.enabled = false
	g._police_on(false)
	g._street_events_off()
	g.daynight.frozen = true
	g.daynight.set_hour(float(_arg("hour")) if _arg("hour") != "" else 11.0)
	g.menu.visible = false
	g.playing = true
	var list: Array = FuelStations.sites().duplicate()
	list.sort_custom(func(a, b): return [floori(a.x / 2000.0), a.z] < [floori(b.x / 2000.0), b.z])
	var only := _arg("only").split(",", false)
	var from := int(_arg("from")) if _arg("from") != "" else 0
	var to := int(_arg("to")) if _arg("to") != "" else list.size() - 1
	var views := {}
	if _arg("views") != "": views = JSON.parse_string(FileAccess.get_file_as_string(_arg("views")))
	var ran := 0
	if only.is_empty() and from == 0 and _arg("shots") == "": _map()
	for i in list.size():
		var e: Dictionary = list[i]
		if (not only.is_empty() and not e.id in only) or i < from or i > to: continue
		ran += 1
		site = e
		why.clear()
		note.clear()
		var t0 := Time.get_ticks_msec()
		await _go(e)
		if _arg("shots") != "":
			if views.has(e.id):
				for v: Array in (views[e.id] if views[e.id][0] is Array else [views[e.id]]): await _picture(v[0], Vector3(v[1], v[3], v[2]), Vector3(v[4], v[6], v[5]), v[7])
			elif _arg("views") == "": await _from_road(e)
		else:
			_stands(e)
			_solid(e)
			_clean(e)
			_dry(e)
			_walks(e)
			await _drives(e)
		if not why.is_empty(): bad += 1
		print("TEST fuel %s %s %s  (%s; %d ms)" % [e.id, "PASS" if why.is_empty() else "FAIL", "; ".join(why), ", ".join(note), Time.get_ticks_msec() - t0])
	print("TEST fuel stations %s: %d of %d" % ["PASS" if bad == 0 else "FAIL", ran - bad, ran])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad > 0 else 0)


func fail(t: String) -> void:
	if why.size() < 8: why.append(t)


func _map() -> void:
	var n := 0
	var spoken := 0
	for p: Array in g.nav.places:
		if p[1] == "fuel": n += 1
	g.big_map._on_search("fuel")
	spoken += 1 if g.big_map._hits.size() == 10 and g.big_map._hits.all(func(h): return h[1] == "fuel") else 0
	g.big_map._on_search("petrol")
	spoken += 1 if g.big_map._hits.any(func(h): return h[1] == "fuel") else 0
	g.big_map._on_search("petrol station")
	spoken += 1 if g.big_map._hits.size() == 10 and g.big_map._hits.filter(func(h): return h[1] == "fuel").size() >= 8 else 0
	if spoken < 3:
		for w: String in ["fuel", "petrol station"]:
			g.big_map._on_search(w)
			print("  %s: %s" % [w, g.big_map._hits.map(func(h): return [h[0], h[1]])])
	var ok := n == FuelStations.sites().size() and spoken == 3
	if not ok: bad += 1
	print("TEST fuel map %s: %d of %d on the map, %d of 3 searches" % ["PASS" if ok else "FAIL", n, FuelStations.sites().size(), spoken])


func _go(e: Dictionary) -> void:
	g.fix = null
	var a: Array = e.drive["in"]
	await g._spawn_at(Vector2(a[0], a[1]))
	if g.waiting_spawn: fail("the place was not loaded in time")
	await g._await_models()
	for i in 10: await physics_frame


func _node(e: Dictionary) -> Node3D:
	return g.find_child("Fuel_" + e.id, true, false) as Node3D


func _ray(a: Vector3, b: Vector3, not_these: Array = [], mask := Layers.SOLID) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask)
	q.hit_back_faces = true
	q.exclude = not_these
	return g.get_world_3d().direct_space_state.intersect_ray(q)


# ------------------------------------------------------------------------------------------------ there, on the ground

func _stands(e: Dictionary) -> void:
	var n := _node(e)
	if n == null:
		fail("not there")
		return
	for k in ["Near", "Mid", "Far", "Floor", "Marks", "Pumps", "Solid"]:
		var c := n.get_node_or_null(k)
		if k == "Floor" or k == "Marks": c = g.find_child("Forecourt_" + e.id, true, false).get_node_or_null(k)      # comes with the tile
		if c == null: fail("no " + k)
		elif c is MeshInstance3D and ((c as MeshInstance3D).mesh == null or c.mesh.get_surface_count() == 0): fail(k + " is empty")
	var body := n.get_node("Solid") as StaticBody3D
	var top := FuelStations.faces(e.solid, Vector3(e.x, 0, e.z))
	var off := 0.0
	var cut := FuelStations.Cut.new(e)
	var off_at := ""
	var holes := 0
	var seen := 0
	for i in range(0, top.size(), 3):
		var m := (top[i] + top[i + 1] + top[i + 2]) / 3.0
		if (top[i + 1] - top[i]).cross(top[i + 2] - top[i]).length() < 0.02 or _deep(cut, Vector2(m.x, m.z)) < 0.05: continue
		var h := _ray(m + Vector3.UP * 0.9, m - Vector3.UP * 4.0, [body.get_rid()])
		seen += 1
		if h.is_empty(): holes += 1
		elif absf(h.position.y - m.y) > off:
			off = absf(h.position.y - m.y)
			off_at = " at %s, layer %d, facing %s" % [m, h.collider.collision_layer, h.normal]
	if holes > 0: fail("%d holes in the forecourt" % holes)
	if off > 0.05: fail("something %.2f m off the forecourt's surface%s" % [off, off_at])
	# what stands on it touches it
	var mesh := TriangleMesh.new()
	mesh.create_from_faces(top)
	var gap := 0.0
	for p: Array in e.parts:
		if not p[0] in ["pump", "island_1", "island_2", "lamp", "air", "wash", "bollard", "hoop"] and not String(p[0]).begins_with("shop_"): continue
		var at := Vector3(e.x + p[1], e.y + p[2], e.z + p[3])
		var y := FuelStations.on(mesh, at, NAN)
		if is_nan(y): fail("%s stands beside the forecourt" % p[0])
		else: gap = maxf(gap, absf(at.y - y - (0.15 if p[0] == "pump" else 0.0)))
	if gap > 0.12: fail("a part %.2f m off the ground" % gap)
	for p: Array in e.parts:
		if p[0] == "sign":
			var by := INF
			for o: Vector2 in [Vector2(1.4, 1.4), Vector2(-1.4, 1.4), Vector2(1.4, -1.4), Vector2(-1.4, -1.4)]:
				var h := _ray(Vector3(e.x + p[1] + o.x, e.y + 9.0, e.z + p[3] + o.y), Vector3(e.x + p[1] + o.x, e.y - 12.0, e.z + p[3] + o.y), [body.get_rid()])
				if not h.is_empty(): by = minf(by, absf(h.position.y - e.y - p[2]))
			if by > 0.4: fail("the sign is %.2f m off the ground" % by)
	note.append("surface within %.0f mm, parts within %.0f mm" % [off * 1000.0, gap * 1000.0])


func _solid(e: Dictionary) -> void:
	var n := _node(e)
	if n == null: return
	var body := n.get_node("Solid") as StaticBody3D
	var kinds := {}
	for b: Array in e.boxes:
		var at := Vector3(e.x + b[1], e.y + b[2], e.z + b[3])
		var y := deg_to_rad(b[4])
		var across := Vector3(sin(y), 0, cos(y)) * (float(b[7]) * 0.5 + 0.1)
		var h := _ray(at + across, at - across, [], Layers.WORLD)
		if h.is_empty() or h.collider != body: fail("%s is not solid" % b[0])
		else: kinds[b[0]] = int(kinds.get(b[0], 0)) + 1
	for k in ["canopy", "column", "pump", "island", "sign"]:
		if not kinds.has(k): fail("no " + k)
	note.append("%d solid pieces" % e.boxes.size())


## Nothing old inside the outline, nothing of ours on a public road.
func _clean(e: Dictionary) -> void:
	var n := _node(e)
	if n == null: return
	var body := n.get_node("Solid") as StaticBody3D
	var space := g.get_world_3d().direct_space_state
	var cut := FuelStations.Cut.new(e)
	var top := TriangleMesh.new()
	top.create_from_faces(FuelStations.faces(e.solid, Vector3(e.x, 0, e.z)))
	var ball := SphereShape3D.new()
	ball.radius = 0.35
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = Layers.WORLD
	q.exclude = [body.get_rid(), g.car.get_rid()]
	var found := {}
	var x := cut.box.position.x
	while x < cut.box.end.x:
		var z := cut.box.position.y
		while z < cut.box.end.y:
			if cut.has(Vector2(x, z)):
				var y := FuelStations.on(top, Vector3(x, 0, z), e.y)
				for up: float in [0.8, 2.2]:      # (the eaves next door may hang over)
					q.transform.origin = Vector3(x, y + up, z)
					for h: Dictionary in space.intersect_shape(q, 2):
						# (the wall of the house next door may stand at the very edge)
						if not cut.near(Vector2(x, z), -1.0) or _deep(cut, Vector2(x, z)) > 0.5: found[Vector3(snappedf(x, 0.1), snappedf(z, 0.1), up)] = str(h.collider.get_path()).right(40)
			z += 1.5
		x += 1.5
	if not found.is_empty(): fail("something old stands inside at %s" % str(found).left(260))
	var tile_here := {}
	for t: Dictionary in g.tiles.values():
		if t.state != "ready": continue
		for o in range(0, t.segs.size() - 6, TileBuilder.SEG):
			var a := Vector2(t.segs[o], t.segs[o + 1])
			var b := Vector2(t.segs[o + 2], t.segs[o + 3])
			var rd: Array = t.roads[int(t.segs[o + 4])]
			if rd[2] in ["service", "track", "pedestrian", "busway"]: continue
			if Geometry2D.get_closest_point_to_segment(Vector2(e.x, e.z), a, b).distance_to(Vector2(e.x, e.z)) > 60.0: continue
			var side := (b - a).orthogonal().normalized() * (float(rd[3]) * 0.5 - 0.3)
			for k in maxi(1, int(a.distance_to(b) / 1.5)):
				var f := float(k) * 1.5 / maxf(a.distance_to(b), 0.1)
				var c := a.lerp(b, f)
				var h := lerpf(t.segs[o + 5], t.segs[o + 6], f)
				for sd: Vector2 in [side, Vector2.ZERO, -side]:
					var r := _ray(Vector3(c.x + sd.x, h + 4.2, c.y + sd.y), Vector3(c.x + sd.x, h + 0.25, c.y + sd.y), [], Layers.WORLD)
					if not r.is_empty() and r.collider == body: tile_here[Vector2i(int(c.x), int(c.y))] = String(rd[0])
	if not tile_here.is_empty(): fail("stands on the road at %s" % str(tile_here).left(120))


static func _deep(cut, q: Vector2) -> float:
	var d := INF
	for r: PackedVector2Array in cut.rings:
		for i in r.size(): d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, r[i], r[(i + 1) % r.size()])))
	return d


# ------------------------------------------------------------------------------------------------ water, trees, walkers

## The key and the drawn water of the tiles, made again as main.gd _job() makes them; the finished game keeps none of it.
var _made := {}

func _tile(key: String) -> Dictionary:
	if not _made.has(key):
		_made.clear()
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
		FuelStations.before(data, key)
		var res := TileBuilder.build(data if data is Array else [], key)
		res.erase("walk")
		FuelStations.apply(res, key)
		_made[key] = res
	return _made[key]


## No water over the forecourt, no crown in the roof, over the way in or before the sign; posts not in a neighbour's house.
func _dry(e: Dictionary) -> void:
	var cut := FuelStations.Cut.new(e)
	var wet := 0
	var at := Vector2.ZERO
	var trees := 0
	var count := 0
	for key: String in e.tiles:
		var res := _tile(key)
		var v: PackedVector3Array = res.layers[TileBuilder.L_WATER][0]
		for i in range(0, v.size() - 2, 3):
			var a := Vector2(v[i].x, v[i].z)
			var b := Vector2(v[i + 1].x, v[i + 1].z)
			var c := Vector2(v[i + 2].x, v[i + 2].z)
			if cut.far_from(a, b, c): continue
			count += 1
			for r: PackedVector2Array in cut.rings:
				for p: PackedVector2Array in Geometry2D.intersect_polygons(PackedVector2Array([a, b, c]), r):
					var m := Vector2.ZERO
					for q in p: m += q / p.size()
					if absf(TileBuilder.area(p)) > 0.05 and cut.has(m):
						wet += 1
						at = m
		var bank: PackedVector3Array = res.earth[0]
		for i in range(0, bank.size() - 2, 3):
			var m := (bank[i] + bank[i + 1] + bank[i + 2]) / 3.0
			if absf(m.y - e.y) < 5.0 and cut.has(Vector2(m.x, m.z)) and _deep(cut, Vector2(m.x, m.z)) > 0.05 and (bank[i + 1] - bank[i]).cross(bank[i + 2] - bank[i]).length() > 0.02: fail("a piece of bank left inside at %s" % m)
		var tr: PackedFloat32Array = res.trees
		for i in range(0, tr.size() - 4, 5):
			var q := Vector2(tr[i], tr[i + 1])
			if not cut.box.grow(12.0).has_point(q): continue
			var crown := FuelStations._crown(tr[i + 2], tr[i + 4])
			for a: Array in e.canopies:
				if _deep_in(q, FuelStations.ring(a)) < crown:
					trees += 1
					at = q
	if wet > 0: fail("water over the forecourt at %s" % at)
	if trees > 0: fail("%d trees grow through the roof, one at %s" % [trees, at])
	if count > 0: note.append("%d pieces of water beside it" % count)
	var n := _node(e)
	if n == null: return
	var body := n.get_node("Solid") as StaticBody3D
	for b: Array in e.boxes:
		if not b[0] in ["lamp", "sign", "air"]: continue
		var sh := BoxShape3D.new()
		sh.size = Vector3(b[5], maxf(0.1, float(b[6]) - 0.8), b[7])
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = sh
		q.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(b[4])), Vector3(e.x + b[1], e.y + b[2] + 0.4, e.z + b[3]))
		q.collision_mask = Layers.WORLD
		q.exclude = [body.get_rid(), g.car.get_rid()]
		for h: Dictionary in g.get_world_3d().direct_space_state.intersect_shape(q, 2):
			if h.collider is StaticBody3D: fail("%s stands in something at %.1f, %.1f" % [b[0], e.x + b[1], e.z + b[3]])


static func _deep_in(q: Vector2, r: PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(q, r): return 0.0
	var d := INF
	for i in r.size(): d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, r[i], r[(i + 1) % r.size()])))
	return d


## A walker's body, 0.4 m wide, moved along every line round the station: through nothing of ours, on the ground, and each
## line that was led round still joins the same places. The new pieces go through nothing at all.
func _walks(e: Dictionary) -> void:
	var n := _node(e)
	if n == null: return
	var body := n.get_node("Solid") as StaticBody3D
	var space := g.get_world_3d().direct_space_state
	var cut := FuelStations.Cut.new(e)
	var sh := CapsuleShape3D.new()
	sh.radius = 0.2
	sh.height = 1.3
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.collision_mask = Layers.WORLD
	var through := {}
	var other := {}
	var off := 0.0
	var off_at := Vector2.ZERO
	var steps := 0
	for miss: String in FuelStations.lost:
		if miss.begins_with(e.id + " "): fail("the walking graph has changed (%s): run fuel_stations_bake.gd again" % miss)
	for key: String in e.tiles:
		var wg: Object = g.pedestrians._graphs[g.pedestrians._key_slot[g.pedestrians._tile_of(key)]]
		for i in wg.pos.size():
			var a: Vector3 = wg.pos[i]
			if absf(a.x - e.x) > 90.0 or absf(a.z - e.z) > 90.0: continue
			for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
				var j: int = wg.adj[k]
				if j < i: continue
				var b: Vector3 = wg.pos[j]
				var fresh: bool = (wg.adj_flag[k] & 12) == 12 and (wg.weight[i] == 0.0 or wg.weight[j] == 0.0) and _led(e, a, b)
				var m := maxi(1, ceili(a.distance_to(b) / 0.3))
				for st in m + 1:
					var p := a.lerp(b, float(st) / m)
					p.y = wg.foot_y(i, k, float(st) / m)
					if absf(p.x - e.x) > 70.0 or absf(p.z - e.z) > 70.0: continue
					steps += 1
					q.transform = Transform3D(Basis(), p + Vector3.UP * 1.05)
					for h: Dictionary in space.intersect_shape(q, 4):
						var spot := Vector2(snappedf(p.x, 1.0), snappedf(p.z, 1.0))
						if h.collider == body: through[spot] = str(e.boxes[h.shape][0]) if h.shape < e.boxes.size() else "edge wall"
						elif fresh and h.collider is StaticBody3D and h.collider.name != "ParkedCars": other[spot] = str(h.collider.get_path()).right(30)
					if not fresh and not cut.near(Vector2(p.x, p.z), 0.3): continue
					# the ground there and half a step to either side (a kerb)
					var best := INF
					for by: Vector3 in [Vector3.ZERO, (b - a).normalized() * 0.42, (a - b).normalized() * 0.42]:
						var r := _ray(p + by + Vector3.UP * 0.9, p + by - Vector3.UP * 2.5, [g.car.get_rid()])
						if not r.is_empty(): best = minf(best, absf(r.position.y - p.y))
					if best > off:
						off = best
						off_at = Vector2(p.x, p.z).snappedf(0.1)
		for r: Dictionary in e.get("walk", []):
			if r.t != key or r.has("to"): continue
			var ends := []
			for c: Array in [r.a, r.b]:
				var at := Vector2(c[0], c[1])
				for m: Dictionary in e.walk:
					if m.has("to") and m.t == key and Vector2(m.a[0], m.a[1]).distance_to(at) < 0.02: at = Vector2(m.to[0], m.to[2])
				for i in wg.pos.size():
					if Vector2(wg.pos[i].x, wg.pos[i].z).distance_to(at) < 0.03: ends.append(i)
			if ends.size() < 2 or not _joined(wg, ends[0], ends[-1]): fail("the walkers' line %s to %s is cut in two" % [r.a, r.b])
	if not through.is_empty(): fail("walkers go through %s" % str(through).left(200))
	if not other.is_empty(): fail("walkers led into %s" % str(other).left(200))
	if off > 0.3: fail("walkers %.2f m off the ground at %s" % [off, off_at])
	note.append("%d steps of walkers, within %.2f m of the ground, %d rows" % [steps, off, e.get("walk", []).size()])


## Is this piece one of a line that was led round?
static func _led(e: Dictionary, a: Vector3, b: Vector3) -> bool:
	for r: Dictionary in e.get("walk", []):
		if not r.has("p"): continue
		for i in range(0, r.p.size(), 2):
			var c := Vector2(r.p[i], r.p[i + 1])
			if c.distance_to(Vector2(a.x, a.z)) < 0.03 or c.distance_to(Vector2(b.x, b.z)) < 0.03: return true
	return false


static func _joined(wg: Object, from: int, to: int) -> bool:
	var seen := {from: true}
	var todo := [from]
	while not todo.is_empty() and seen.size() < 4000:
		var i: int = todo.pop_front()
		if i == to: return true
		for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
			if not seen.has(wg.adj[k]):
				seen[wg.adj[k]] = true
				todo.append(wg.adj[k])
	return false


# ------------------------------------------------------------------------------------------------ a car goes in and out

func _drives(e: Dictionary) -> void:
	var car: Car = g.car
	var way_in := FuelStations.ring(e.drive["in"])
	var way_out := FuelStations.ring(e.drive.out)
	var st: Array = e.drive.stand
	var stand := Vector2(st[0], st[1])
	var d := Vector2(st[2], st[3])
	way_in.append(stand - d * 1.0)
	way_in.append(stand + d * 0.6)
	var q := way_in[0]
	var y: float = car._ground_ray(Vector3(q.x, Terrain.ground(q.x, q.y) + 1.0, q.y), 3.0, 6.0)
	if is_nan(y): y = Terrain.ground(q.x, q.y)
	var toward := way_in[2] - q
	car.freeze = false
	car.place(Vector3(q.x, y + 0.6, q.y), Vector3(toward.x, 0, toward.y))
	car.auto_input = true
	var dmg: float = car.damage
	for i in 90:
		car.throttle_in = 0.0
		car.brake_in = 0.0
		car.handbrake = true
		await physics_frame
	car.handbrake = false
	var r1 := await _follow(way_in, true, false)
	var at := Vector2(car.global_position.x, car.global_position.z)
	if not r1.ok: fail("did not get in: stopped at %.1f, %.1f (%s)" % [at.x, at.y, r1.touch])
	elif at.distance_to(stand) > 3.2: fail("stands %.1f m from the pump's place" % at.distance_to(stand))
	var pump := INF
	for p: Array in e.parts:
		if p[0] == "pump": pump = minf(pump, at.distance_to(Vector2(e.x + p[1], e.z + p[3])))
	if pump > 4.5: fail("%.1f m from the nearest pump" % pump)
	for i in 60: await physics_frame
	# 2.9: there, standing, half empty and with money, the key fills (scripts/fuel.gd)
	car.throttle_in = 0.0
	car.brake_in = 1.0
	car.brake_hold = true
	g.car_entry.start_in_car()
	car.auto_input = true
	car.brake_hold = true
	car.fuel = 0.5
	g.missions._set_money(100)
	for i in 90: await physics_frame
	if g.fuel.offer != "fill" or g.fuel.site.get("id") != e.id: fail("no filling there (%s)" % g.fuel.offer)
	car.brake_in = 0.0
	car.brake_hold = false
	car.fuel = 1.0
	var r2 := {"ok": false, "jolt": 0.0, "tilt": 0.0, "touch": "", "where": Vector2.ZERO}
	if r1.ok:
		if e.drive.has("back"):
			way_out.reverse()                       # it was the way in: from the road to the pump
			way_out.reverse()
			var b := FuelStations.ring(e.drive["in"])
			b.reverse()
			r2 = await _follow(b, false, true)
		else:
			r2 = await _follow(way_out, false, false)
		at = Vector2(car.global_position.x, car.global_position.z)
		if not r2.ok: fail("did not get out: stopped at %.1f, %.1f (%s)" % [at.x, at.y, r2.touch])
	if maxf(r1.jolt, r2.jolt) > JOLT: fail("a jolt of %.0f m/s2 at %s" % [maxf(r1.jolt, r2.jolt), r1.where if r1.jolt > r2.jolt else r2.where])
	if maxf(r1.tilt, r2.tilt) > TILT: fail("the car tilts by %.0f degrees" % maxf(r1.tilt, r2.tilt))
	if car.damage - dmg > 0.5: fail("the car was damaged by %.1f" % (car.damage - dmg))
	note.append("%.1f m from a pump, damage %.1f, jolt %.0f m/s2, tilt %.0f deg%s" % [pump, car.damage - dmg, maxf(r1.jolt, r2.jolt), maxf(r1.tilt, r2.tilt), ", out backwards" if e.drive.has("back") else ""])


func _follow(line: PackedVector2Array, stop: bool, back: bool) -> Dictionary:
	var pts := PackedVector2Array([line[0]])        # a point every half metre or so
	for i in range(1, line.size()):
		var m := maxi(1, ceili(line[i].distance_to(line[i - 1]) / 0.6))
		for j in m: pts.append(line[i - 1].lerp(line[i], (j + 1.0) / m))
	var car: Car = g.car
	var t := 0.0
	var still := 0.0
	var jolt := 0.0
	var tilt := 0.0
	var where := Vector2.ZERO
	var vy := car.linear_velocity.y
	var len := 0.0
	for i in pts.size() - 1: len += pts[i].distance_to(pts[i + 1])
	var k := 0
	var ok := false
	car.brake_in = 0.0
	car.handbrake = false
	while t < 40.0 + len and still < 5.0:
		await physics_frame
		if g.streaming_hold: continue
		var dt := 1.0 / Engine.physics_ticks_per_second
		t += dt
		var at := Vector2(car.global_position.x, car.global_position.z)
		# the nearest piece of the line ahead, then a point some metres on
		var best := INF
		for i in range(k, mini(k + 12, pts.size())):
			if at.distance_to(pts[i]) < best:
				best = at.distance_to(pts[i])
				k = i
		var left := at.distance_to(pts[k])
		for i in range(k, pts.size() - 1): left += pts[i].distance_to(pts[i + 1])
		var end := at.distance_to(pts[-1])
		var f3 := car.fwd() * (-1.0 if back else 1.0)
		var f := Vector2(f3.x, f3.z).normalized()
		if end < 1.0 or (k >= pts.size() - 2 and (pts[-1] - at).dot((pts[-1] - pts[-2]).normalized()) < 0.2):
			ok = true
			break
		var look := 2.5
		var aim := pts[-1]
		var run := at.distance_to(pts[k])
		for i in range(k, pts.size() - 1):
			var s := pts[i].distance_to(pts[i + 1])
			if run + s > look:
				aim = pts[i].lerp(pts[i + 1], clampf((look - run) / maxf(s, 0.01), 0.0, 1.0))
				break
			run += s
		if k >= pts.size() - 2: aim = pts[-1] + (pts[-1] - pts[-2]).normalized() * maxf(0.0, look - end)
		var d := (aim - at).normalized()
		var off := atan2(f.y * d.x - f.x * d.y, f.x * d.x + f.y * d.y)
		car.steer_in = clampf(off * 2.8 * (-1.0 if back else 1.0), -1.0, 1.0)
		var v := car.linear_velocity.length()
		var want := 2.2 if absf(off) > 0.2 or back else 3.6
		if (stop and k > pts.size() - 20) or (not stop and k < 14): want = minf(want, 2.2)
		if stop: want = minf(want, 0.8 + left * 0.7)
		if back:
			car.throttle_in = 0.35 if v > want + 0.8 else 0.0
			car.brake_in = 0.5 if v < want else 0.0
		else:
			car.throttle_in = 0.5 if v < want else 0.0
			car.brake_in = 0.4 if v > want + 0.6 else 0.0
		if "--trace" in OS.get_cmdline_user_args() and fmod(t, 0.5) < dt: print("   t %.1f at %.2f %.2f %.2f v %.2f thr %.2f brk %.2f steer %.2f wheels %d tilt %.1f frozen %s k %d left %.1f" % [t, car.global_position.x, car.global_position.y, car.global_position.z, v, car.throttle_in, car.brake_in, car.steer_in, car.wheels.filter(func(w): return w.is_in_contact()).size(), rad_to_deg(car.global_basis.y.angle_to(Vector3.UP)), car.freeze, k, left])
		still = still + dt if v < 0.25 else 0.0
		if absf(car.linear_velocity.y - vy) / dt > jolt:
			jolt = absf(car.linear_velocity.y - vy) / dt
			where = at.snappedf(0.1)
		vy = car.linear_velocity.y
		tilt = maxf(tilt, rad_to_deg(car.global_basis.y.angle_to(Vector3.UP)))
	var touch := ""
	if not ok:
		var q := PhysicsShapeQueryParameters3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(2.0, 1.0, 4.7)
		q.shape = bx
		q.transform = Transform3D(car.global_basis, car.global_position + Vector3.UP * 0.75)
		q.collision_mask = Layers.WORLD | Layers.CARS
		q.exclude = [car.get_rid()]
		for h: Dictionary in g.get_world_3d().direct_space_state.intersect_shape(q, 4): 
			var what := str(h.collider.get_path()).right(40)
			if h.collider.name == "Solid": what = str(site.boxes[h.shape]) if h.shape < site.boxes.size() else "a wall at the edge"
			touch += " touching " + what
		touch += " %.0f s, point %d of %d, height %.2f" % [t, k, pts.size(), car.global_position.y]
	car.throttle_in = 0.0
	car.steer_in = 0.0
	car.brake_in = 0.6 if not back else 0.0
	car.handbrake = true
	for i in 70: await physics_frame
	car.brake_in = 0.0
	return {"ok": ok, "jolt": jolt, "tilt": tilt, "touch": touch, "where": where}


# ------------------------------------------------------------------------------------------------ pictures

## The place on a road from which most of the station is seen.
func _from_road(e: Dictionary) -> void:
	var mid := Vector2(e.x, e.z)
	var marks: Array[Vector3] = []
	for a: Array in e.canopies.slice(0, 1):
		for i in range(0, a.size(), 2): marks.append(Vector3(a[i], e.y + 3.4, a[i + 1]))
	for p: Array in e.parts:
		if p[0] == "pump": marks.append(Vector3(e.x + p[1], e.y + p[2] + 1.6, e.z + p[3]))
		if p[0] == "sign":
			for i in 3: marks.append(Vector3(e.x + p[1], e.y + p[2] + 4.5, e.z + p[3]))
		if String(p[0]).begins_with("shop_"):
			var o := Vector3(sin(deg_to_rad(p[4])), 0, cos(deg_to_rad(p[4])))
			for i in 2: marks.append(Vector3(e.x + p[1], e.y + p[2] + 2.0, e.z + p[3]) + o * 0.8)
	var best := -INF
	var eye := Vector3.ZERO
	for pub: bool in [true, false]:
		if best > 5.0: break
		for t: Dictionary in g.tiles.values():
			if t.state != "ready": continue
			for o in range(0, t.segs.size() - 6, TileBuilder.SEG):
				var a := Vector2(t.segs[o], t.segs[o + 1])
				var b := Vector2(t.segs[o + 2], t.segs[o + 3])
				if Geometry2D.get_closest_point_to_segment(mid, a, b).distance_to(mid) > 60.0: continue
				var kind: String = t.roads[int(t.segs[o + 4])][2]
				if kind in ["track", "pedestrian", "busway"] or (kind == "service") == pub: continue
				for k in maxi(1, int(a.distance_to(b) / 4.0)):
					var fr := (k + 0.5) / maxi(1, int(a.distance_to(b) / 4.0))
					var c := a.lerp(b, fr)
					var d := c.distance_to(mid)
					if d < 20.0 or d > 58.0: continue
					var at := Vector3(c.x, lerpf(t.segs[o + 5], t.segs[o + 6], fr) + 2.3, c.y)
					var see := 0.0
					for m in marks:
						if _ray(at, m - (m - at).normalized() * 0.9, [g.car.get_rid()]).is_empty(): see += 1.0
					var sc := see / marks.size() * 10.0 - absf(d - 34.0) * 0.08
					if _ray(at, at + (Vector3(mid.x, at.y, mid.y) - at).normalized() * 6.0).size() > 0: sc -= 5.0
					if sc > best:
						best = sc
						eye = at
	note.append("seen from %.0f m, %.1f" % [Vector2(eye.x, eye.z).distance_to(mid), best])
	# look between the canopy and the sign
	var aim := Vector3(e.x, e.y + 2.6, e.z)
	for p: Array in e.parts:
		if p[0] == "sign" and Vector2(p[1], p[3]).length() < 40.0: aim = aim.lerp(Vector3(e.x + p[1], e.y + 2.6, e.z + p[3]), 0.3)
	await _picture(e.id + ("_night" if g.daynight.night > 0.5 else ""), eye, aim, 62.0, true)


func _picture(file: String, eye: Vector3, at: Vector3, lens: float, absolute := false) -> void:
	if not absolute:
		eye.y += Terrain.ground(eye.x, eye.z)
		at.y += Terrain.ground(at.x, at.z)
	g.hud.visible = false
	g.load_screen.visible = false
	g.car.visible = false
	if g.player != null: g.player.visible = false
	g.fix = Transform3D(Basis(), eye).looking_at(at)
	g.cam.fov = lens
	var t0 := Time.get_ticks_msec()
	var calm := 0
	while calm < 15 and Time.get_ticks_msec() - t0 < 100000:
		await process_frame
		calm = calm + 1 if g.jobs == 0 and g.model_jobs == 0 and g.attach_head >= g.attach_queue.size() else 0
	for i in 40:
		g.cam.fov = lens
		g.msg_lbl.visible = false
		await process_frame
	g.traffic.clear()
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if img.get_width() != 1600: img.resize(1600, 900, Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(_arg("shots"))
	img.save_jpg(_arg("shots").path_join(file + ".jpg"), 0.92)
	g.fix = null
