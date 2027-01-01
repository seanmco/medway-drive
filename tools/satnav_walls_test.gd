extends SceneTree
## Headless test: the sat nav never leads a car through a wall where the rebuilt streets closed a road (Nav.CLOSED), nothing
## else is cut off by that, and the garden walls and fences of Canterbury Street hold the player and cars back. It also goes
## along every road of the sat nav in every tile with landmarks and finds by itself where one of them shuts a road
## (tools/satnav_search.gd); what it finds belongs in Nav.CLOSED, or in KNOWN here with the reason:
##   godot --headless --path . --fixed-fps 60 --script res://tools/satnav_walls_test.gd
## The whole takes long. In pieces that can run side by side:  -- --part=places   -- --part=search --share=0/6   (1/6 to 5/6)
## Prints "TEST satnav_walls PASS/FAIL (n failed of N checks)".

const GAME := "extends \"res://scripts/main.gd\"\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\n"
const Layers = preload("res://scripts/layers.gd")
## Trips that took the closed pieces, or could.
const TRIPS := [[Vector2(-1744, 134), Vector2(-1299, 665)], [Vector2(-1560, 400), Vector2(-1100, 710)], [Vector2(-1100, 710), Vector2(-1560, 400)],
	[Vector2(-281, 598), Vector2(-1299, 665)], [Vector2(-1744, 134), Vector2(-1370, 583)],
	[Vector2(-1744, 134), Vector2(-1140.1, 738.3)], [Vector2(-1140.1, 738.3), Vector2(-1744, 134)], [Vector2(-1160, 713), Vector2(-1299, 665)], [Vector2(-1300, 660), Vector2(-1198.8, 715)],
	[Vector2(-1397.4, 496.7), Vector2(-1744, 134)], [Vector2(-1340.7, 453.2), Vector2(-281, 598)], [Vector2(-1744, 134), Vector2(-1379.4, 480.6)], [Vector2(-1403.5, 498.7), Vector2(-1452, 549)],
	[Vector2(-1354.5, 474.8), Vector2(-1460.8, 621.8)], [Vector2(-1600, 340), Vector2(-1665, 390)], [Vector2(-1665, 390), Vector2(-1600, 340)], [Vector2(-1744, 134), Vector2(1009, 576)],
	# by the cathedral: over College Yard, and to the end of the lane on its north side
	[Vector2(-1920, 91), Vector2(-1824, 32)], [Vector2(-1824, 32), Vector2(-1920, 91)], [Vector2(-1744, 134), Vector2(-1896, 160)], [Vector2(-1896, 160), Vector2(-1804, 147)]]
## Where the ways of the sat nav are looked at piece by piece: middle, radius.
const SITES := [[Vector2(-1390, 580), 170.0], [Vector2(985, 498), 60.0]]
## A point of each wall or fence that is pushed at (the first six were found open by the check of 30 December 2026).
const WALLS := [["street cabinet, s 353 W", Vector2(1005.07, 624.2)], ["front wall, s 600 W", Vector2(1074.8, 884.1)], ["fence, s 520 E", Vector2(1043, 784.6)],
	["front wall, s 550 W", Vector2(1040.2, 813.5)], ["bollard, s 706 W", Vector2(1121, 952.5)], ["guard railing, s 461 E", Vector2(1025.5, 730.8)],
	["black fence, s 358 W", Vector2(1004.8, 629.6)], ["low wall, s 1100 E", Vector2(1332.2, 1330.9)], ["guard railing, s 1428 W", Vector2(1504.7, 1570.5)]]
const Search = preload("res://tools/satnav_search.gd")
## Places the search finds that stay open, each looked at.
const KNOWN := {
	Vector2(-1642.3, 207.5): "Blue Boar Lane car park has its own lanes, 3 m beside the map's, as in 2.4.0",
	Vector2(-1638.8, 225.1): "Blue Boar Lane car park, its way out lies beside the map's, as in 2.4.0",
	Vector2(-228.0, 707.0): "a steep lane in Chatham with a wall of the ground across it, no landmark's, as in 2.4.0",
	Vector2(-219.8, 724.6): "the other end of that lane",
}
var failed := 0
var checks := 0
var g: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var s := GDScript.new()
	s.source_code = GAME
	s.reload()
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	g.set_script(s)
	root.add_child(g)
	for i in 5:
		await process_frame
	g.autotest = true
	g.wanted.enabled = false
	g._police_on(false)
	g._street_events_off()
	g.menu.visible = false
	g.playing = true
	g.traffic.max_cars = 0
	while not g.nav.ready:
		await process_frame
	var part := ""
	var share := PackedStringArray(["0", "1"])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.substr(7)
		elif a.begins_with("--share="):
			share = a.substr(8).split("/")
	if part != "search":
		await _places()
	if part != "places":
		await _search(int(share[0]), int(share[1]))
	print("TEST satnav_walls %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(mini(failed, 1))


func _places() -> void:
	_graph()
	for at: Array in SITES:
		await _go(at[0])
		_ways(at[0], at[1])
	await _walls()
	await _hop(Vector2(1264.8, 1190.0))
	await _hop(Vector2(1332.2, 1330.9))
	for p: Vector2 in [Vector2(1003, 590), Vector2(1152, 990), Vector2(1300, 1290), Vector2(1450, 1500), Vector2(1560, 1740)]:
		await _go(p)
		_walkers(p)
		_gates(p)


## All tiles with landmarks, or one share of them.
func _search(mine: int, of: int) -> void:
	var tiles := []
	for x in range(-20, 30):
		for z in range(-20, 25):
			var key := "%d_%d" % [x, z]
			if g.index.has(key) and not LandmarkSets.factories(key).is_empty():
				tiles.append(Vector2i(x, z))
	var from := tiles.size() * mine / of
	var to := tiles.size() * (mine + 1) / of
	var metres := 0
	for t: Vector2i in tiles.slice(from, to):
		var r := Rect2(Vector2(t) * 1000.0, Vector2(1000, 1000))
		await _go(r.get_center())
		var s := Search.new(g)
		var bad := []
		for b: Array in s.blocked(r):
			var why := ""
			for k: Vector2 in KNOWN:
				if k.distance_to(Vector2(b[1].x, b[1].z)) < 6.0:
					why = KNOWN[k]
			var what := "'%s' (road %d of nav.json) at %s: %s" % [g.nav.names[g.nav.e_name[b[0]]], b[0], b[1], b[2]]
			if why == "":
				bad.append(what)
			else:
				print("  known %s: %s" % [what, why])
		metres += s.looked
		_check(bad.is_empty(), "tile %d_%d: no landmark shuts a road of the sat nav (%d places looked at) %s" % [t.x, t.y, s.looked, bad])
	_check(tiles.size() > 50 and metres > 10000, "%d of %d tiles with landmarks, %d places on their roads looked at" % [to - from, tiles.size(), metres])


func _go(p: Vector2) -> void:
	await g._spawn_at(p)
	_check(not g.waiting_spawn, "the place %s is loaded" % p)
	await g._await_models()
	for i in 5:
		await physics_frame


# ---------- the graph ----------
func _graph() -> void:
	var nav: Nav = g.nav
	var closed := {}
	for c: Vector2i in Nav.CLOSED:
		var on := []
		for e in nav.e_a.size():
			for k in range(nav.e_p0[e], nav.e_p0[e] + nav.e_pn[e]):
				if nav.pts[k].distance_to(Vector2(c) * 0.1) < 0.04 and not e in on:
					on.append(e)
		var same := on.all(func(e): return nav.e_name[e] == nav.e_name[on[0]])
		_check(on.size() == 1 or (on.size() == 2 and same), "one road of nav.json runs through %s (%s): %s" % [Vector2(c) * 0.1, Nav.CLOSED[c], on])
		for e in on:
			closed[e] = true
	var left := []
	for u in nav.adj.size():
		for e in nav.adj[u]:
			if closed.has(e):
				left.append(e)
	for cell in nav.segments:
		var a: PackedInt32Array = nav.segments[cell]
		for i in range(0, a.size(), 2):
			if closed.has(a[i]):
				left.append(a[i])
	_check(left.is_empty(), "no closed road is left in the graph %s" % [left])
	# there and back from the High Street: what could be reached with the closed roads, and without
	var from := nav.nearest_node(Vector2(-1560, 400))
	for way in [1, -1]:
		var was := _reach(from, way, true)
		var now := _reach(from, way, false)
		var lost := []
		for u in was.size():
			if was[u] == 1 and now[u] == 0 and not nav.adj[u].is_empty():
				lost.append(nav.nodes[u])
		_check(lost.is_empty(), "%s: nothing else is cut off (%d junctions, %d with the closed roads): %s" % ["there" if way > 0 else "back", now.count(1), was.count(1), lost.slice(0, 5)])
	for t: Array in TRIPS:
		var r := nav.route(t[0], (t[1] - t[0]).normalized(), t[1])
		var bad := []
		for i in range(1, r.get("pts", []).size()):
			var m: Vector2 = (r.pts[i - 1] + r.pts[i]) * 0.5
			for e in closed:
				for k in range(nav.e_p0[e], nav.e_p0[e] + nav.e_pn[e] - 1):
					if Geometry2D.get_closest_point_to_segment(m, nav.pts[k], nav.pts[k + 1]).distance_to(m) < 0.1:
						bad.append(m)
		_check(not r.is_empty() and bad.is_empty(), "%s to %s: %.0f m, on open roads %s" % [t[0], t[1], r.get("length", 0.0), bad])
	_check(nav.streets.any(func(x): return x[0] == "St Margaret's Banks"), "St Margaret's Banks can still be looked up")


func _reach(from: int, way: int, all: bool) -> PackedByteArray:
	var nav: Nav = g.nav
	var out := []
	for u in nav.nodes.size():
		out.append(PackedInt32Array())
	for e in nav.e_a.size():
		if not all and not nav.adj[nav.e_a[e]].has(e):
			continue
		if nav.e_dir[e] * way >= 0:
			out[nav.e_a[e]].append(nav.e_b[e])
		if nav.e_dir[e] * way <= 0:
			out[nav.e_b[e]].append(nav.e_a[e])
	var seen := PackedByteArray()
	seen.resize(nav.nodes.size())
	seen[from] = 1
	var list := PackedInt32Array([from])
	while not list.is_empty():
		var u := list[-1]
		list.remove_at(list.size() - 1)
		for v in out[u]:
			if seen[v] == 0:
				seen[v] = 1
				list.append(v)
	return seen


# ---------- in the world ----------
func _floor(p: Vector2) -> float:
	var n: Dictionary = g.nearest_road(p, 1, false)
	var h: float = n.h if not n.is_empty() else Terrain.ground(p.x, p.y)
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, h + 2.2, p.y), Vector3(p.x, h - 4.0, p.y), Layers.WORLD | Layers.TERRAIN | 1024)
	var a := g.get_world_3d().direct_space_state.intersect_ray(q)
	return a.position.y if not a.is_empty() else h


func _ways(at: Vector2, r: float) -> void:
	var nav: Nav = g.nav
	var bad := []
	var looked := 0
	for e in nav.e_a.size():
		if not nav.adj[nav.e_a[e]].has(e):
			continue
		var pt := nav.edge_points(e, nav.e_a[e])
		for i in range(pt.size() - 1):
			if Geometry2D.get_closest_point_to_segment(at, pt[i], pt[i + 1]).distance_to(at) > r:
				continue
			var n := maxi(1, int(pt[i].distance_to(pt[i + 1]) / 2.0))
			for k in n:
				var p := pt[i].lerp(pt[i + 1], float(k) / n)
				var q := pt[i].lerp(pt[i + 1], float(k + 1) / n)
				if p.distance_to(at) > r:
					continue
				looked += 1
				var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, _floor(p) + 0.7, p.y), Vector3(q.x, _floor(q) + 0.7, q.y), Layers.WORLD)
				ray.hit_back_faces = true
				ray.exclude = [g.car.get_rid()]
				var h := g.get_world_3d().direct_space_state.intersect_ray(ray)
				if not h.is_empty() and str(h.collider.name) != "ParkedCars":
					bad.append("'%s' %s" % [nav.names[nav.e_name[e]], h.position])
	_check(looked > 20 and bad.is_empty(), "nothing solid across the sat nav's roads round %s (%d pieces) %s" % [at, looked, bad])


## The rows [bottom, top, x, z, x, z, ...] of the tables near a point.
func _rows(at: Vector2, r: float) -> Array:
	var out := []
	for part in [LmSvCanterburyStreet, LmSvCanterburyMid, LmSvCanterburyTop]:
		for id: String in part.DATA:
			for w: Array in part.DATA[id].get("walls", []):
				if Vector2(w[2], w[3]).distance_to(at) < r:
					out.append(w)
	return out


## Player and car pushed square against the middle of the piece of wall next to each point of WALLS, from the street.
func _walls() -> void:
	var here := Vector2.INF
	for w: Array in WALLS:
		if here.distance_to(w[1]) > 150.0:
			await _go(w[1])
			here = w[1]
		var bd := INF
		var m := Vector2.ZERO
		var d := Vector2.ZERO
		for r: Array in _rows(w[1], 30.0):
			for j in range(2, r.size() - 2, 2):
				var p := Vector2(r[j], r[j + 1])
				var q := Vector2(r[j + 2], r[j + 3])
				var near := Geometry2D.get_closest_point_to_segment(w[1], p, q).distance_to(w[1])
				if near < bd and p.distance_to(q) > (0.8 if not w[0].begins_with("bollard") else 0.1):
					bd = near
					m = (p + q) * 0.5
					d = (q - p).normalized().orthogonal()
		var road: Vector2 = g.nearest_road(m, 1, true).point
		if w[0].begins_with("bollard"):
			d = road.direction_to(m)
		elif (m - road).dot(d) < 0.0:
			d = -d
		_check(bd < 0.7, "%s: there is a wall in the table (%.2f m off)" % [w[0], bd])
		var a := m - d * 1.6
		g.car.collision_layer = 0
		g.car_entry.start_on_foot(Vector3(a.x, _floor(a) + 0.3, a.y), 0.0)
		for i in 30:
			await physics_frame
		g.player.auto_move = Vector3(d.x, 0, d.y)
		var far := -INF
		for i in 150:
			await physics_frame
			far = maxf(far, (Vector2(g.player.global_position.x, g.player.global_position.z) - m).dot(d))
		g.player.auto_move = Vector3.ZERO
		_check(far > -1.0 and far < -0.1, "%s stops the player (his middle %.2f m from it)" % [w[0], -far])
		g.car.collision_layer = Layers.CARS
		g.car_entry.start_in_car()
		g.car.freeze = false
		g.car.auto_input = true
		var from := m - d * 6.0
		g.car.place(Vector3(from.x, _floor(from) + 0.6, from.y), Vector3(d.x, 0, d.y))
		for i in 30:
			await physics_frame
		g.car.throttle_in = 0.8
		far = -INF
		for i in 180:
			await physics_frame
			far = maxf(far, (Vector2(g.car.global_position.x, g.car.global_position.z) - m).dot(d))
		g.car.throttle_in = 0.0
		_check(far > -4.0 and far < -1.2, "%s stops a car (its middle %.2f m from it)" % [w[0], -far])


## Who jumps over a low front wall into the narrow strip behind it can get out again.
func _hop(at: Vector2) -> void:
	await _go(at)
	var d: Vector2 = (g.nearest_road(at, 1, true).point as Vector2).direction_to(at)
	var a := at - d * 0.9
	g.car.collision_layer = 0
	g.car_entry.start_on_foot(Vector3(a.x, _floor(a) + 0.3, a.y), 0.0)
	var most := -INF
	for way in [d, -d]:
		g.player.auto_move = Vector3(way.x, 0, way.y)
		for i in 200:
			if i % 40 == 5:
				Input.action_press("jump")
			if i % 40 == 9:
				Input.action_release("jump")
			await physics_frame
			most = maxf(most, (Vector2(g.player.global_position.x, g.player.global_position.z) - at).dot(d))
	g.player.auto_move = Vector3.ZERO
	var ends := (Vector2(g.player.global_position.x, g.player.global_position.z) - at).dot(d)
	_check(most > 0.1 and ends < -1.0, "over the low wall at %s and out again (in to %.2f m, back to %.2f m)" % [at, most, ends])


## The openings in the front walls, at the doors: two walls of one house in one line, about a door apart. The player fits through.
func _gates(at: Vector2) -> void:
	var rows := _rows(at, 200.0).filter(func(r): return r.size() == 12 and Vector2(r[2] - r[4], r[3] - r[5]).length() > 0.24)
	var n := 0
	var bad := []
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.5
	for r: Array in rows:
		for s: Array in rows:
			if is_same(r, s) or absf(r[1] - s[1]) > 0.02:
				continue
			var u := Vector2(r[4] - r[2], r[5] - r[3]).normalized()
			var a := Vector2(r[4], r[5])
			var b := Vector2(s[2], s[3])
			var gap := a.distance_to(b)
			if gap < 0.8 or gap > 2.0 or (b - a).normalized().dot(u) < 0.98 or u.dot(Vector2(s[4] - s[2], s[5] - s[3]).normalized()) < 0.99:
				continue
			n += 1
			var into := (Vector2(r[6], r[7]) - a).normalized()
			var c := (a + b) * 0.5
			for k in range(-3, 3):
				var p := c + into * k * 0.15
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = cap
				q.collision_mask = Layers.WORLD
				q.transform = Transform3D(Basis(), Vector3(p.x, maxf(_floor(p), r[1] - 1.0) + 1.1, p.y))
				var h := g.get_world_3d().direct_space_state.intersect_shape(q, 2).filter(func(x): return x.collider.name != "ParkedCars")
				if not h.is_empty():
					bad.append("%s %s" % [c, h[0].collider.get_parent().name])
					break
	_check(n > 3 and bad.is_empty(), "%d openings at doors round %s are free %s" % [n, at, bad])

## No line of the people on foot runs through one of the walls in the tables.
func _walkers(at: Vector2) -> void:
	var rows := _rows(at, 260.0)
	var wg = g.pedestrians.graph_at(at.x, at.y)
	_check(wg != null and rows.size() > 10, "%d walls round %s" % [rows.size(), at])
	if wg == null:
		return
	var bad := []
	for i in wg.pos.size():
		var a: Vector3 = wg.pos[i]
		if Vector2(a.x, a.z).distance_to(at) > 280.0:
			continue
		for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
			if wg.adj[k] < i:
				continue
			var b: Vector3 = wg.pos[wg.adj[k]]
			for r: Array in rows:
				for j in range(2, r.size() - 2, 2):
					var hit = Geometry2D.segment_intersects_segment(Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(r[j], r[j + 1]), Vector2(r[j + 2], r[j + 3]))
					if hit != null and a.y + 0.2 < r[1] and a.y + 1.8 > r[0]:
						bad.append("%s-%s at %s" % [a, b, hit])
	_check(bad.is_empty(), "walkers' lines round %s keep clear of the walls: %d %s" % [at, bad.size(), bad.slice(0, 12)])