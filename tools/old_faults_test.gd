extends SceneTree
## Small old faults that must not come back (cured after 2.6.0), headless, about a minute:
##   godot --headless --path . --script res://tools/old_faults_test.gd
## search  the map finds the towns ("Isle of Grain"), and Robson and his GFC before streets and shops named like them
## names   no KFC on the map or on a board; Robson's shop is still the one the search and the autotest go to
## route   no sat nav way through Rochester Cathedral
## trees   none on a footpath or in a house, in six tiles
## dock    no block on the forecourt of the Dock Road fuel station
## PASS/FAIL lines; exit 1 when one fails.
const TILES := ["-9_-3", "-1_0", "-4_-2", "-3_-2", "-2_0", "1_0"]
var bad := 0


class FakeCar extends Node3D:
	func fwd() -> Vector3: return Vector3.FORWARD


class FakeGame extends Node:
	var nav: Nav
	var car: Node3D
	var dest = null
	var dest_name := ""
	var route_left := 0.0
	var route_pts := PackedVector2Array()
	func map_vehicle() -> Node3D: return car
	func set_destination(p, n: String) -> void:
		dest = p
		dest_name = n


func _initialize() -> void:
	_run.call_deferred()


func check(what: String, ok: bool, say := "") -> void:
	if not ok: bad += 1
	print("TEST old_faults %s %s %s" % ["PASS" if ok else "FAIL", what, say])


func _run() -> void:
	Terrain.setup()
	var g := FakeGame.new()
	root.add_child(g)
	g.car = FakeCar.new()
	g.add_child(g.car)
	g.nav = Nav.new()
	g.nav.load_all()
	_search(g)
	_names(g.nav)
	_route(g.nav)
	_trees()
	print("TEST old_faults: %s" % ("all PASS" if bad == 0 else "%d FAIL" % bad))
	quit(1 if bad else 0)


func _search(g: FakeGame) -> void:
	var map: Control = (load("res://scripts/bigmap.gd") as GDScript).new()
	map.game = g
	root.add_child(map)
	# from, what is typed, what must come first, how near to its place
	for row: Array in [[Vector2(-1806, 144), "Isle of Grain", "Isle of Grain", Vector2(12782, -7406)], [Vector2(-1806, 144), "grain", "Isle of Grain", Vector2(12782, -7406)],
			[Vector2(5000, 2500), "hoo", "Hoo St Werburgh", Vector2(2362, -3095)], [Vector2(12782, -7406), "Chatham", "Chatham", Vector2(-282, 599)],
			[Vector2(12782, -7406), "Robson", "Robson", Vector2(1009, 577)], [Vector2(3460, 2700), "GFC", "GFC, Gillingham Fried Chicken", Vector2(1009, 577)],
			[Vector2(-1806, 144), "Rochester Castle", "Rochester Castle", Vector2(-1960, 0)], [Vector2(-1806, 144), "diesel", "", Vector2.INF]]:
		g.car.position = Vector3(row[0].x, 0, row[0].y)
		map._on_search(row[1])
		var got := [] if map._hits.is_empty() else [map._hits[0][0], map._hits[0][2]]
		var ok: bool = not got.is_empty() and (row[2] == "" or (String(got[0]).begins_with(row[2]) and (got[1] as Vector2).distance_to(row[3]) < 400.0))
		check("search", ok, "\"%s\" from %s: %s first, %d found" % [row[1], row[0], got, map._hits.size()])
		if ok and row[2] == "Isle of Grain":
			map._pick(0)
			var r := g.nav.route(row[0], Vector2(1, 0), g.dest)
			check("search", not r.is_empty() and float(r.length) > 15000.0 and (r.pts[-1] as Vector2).distance_to(g.dest) < 120.0, "and the sat nav goes there: %.1f km" % (float(r.get("length", 0.0)) / 1000.0))
	map.free()


func _names(nav: Nav) -> void:
	var kfc := nav.places.filter(func(p): return (p[0] as String).to_upper().contains("KFC"))
	check("names", kfc.is_empty(), "%d places called KFC" % kfc.size())
	var main: GDScript = load("res://scripts/main.gd")
	var boards: Dictionary = main.get_script_constant_map().get("RENAMED", {})
	check("names", boards.get("KFC", "") == "GFC", "the boards made from the tiles' names: %s" % boards)
	var first := nav.places.filter(func(p): return (p[0] as String).begins_with("GFC,"))
	check("names", first.size() == 1 and (first[0][2] as Vector2).distance_to(Vector2(1009, 576)) < 3.0, "Robson's shop %s" % [first])


## Where the walls of the cathedral's model stand on roads of the map (found by satnav_walls_test.gd --part=search on 2.6.0).
const IN_WALLS := [Vector2(-1815.9, 117.9), Vector2(-1892.5, 76.6), Vector2(-1884.6, 70.3)]

func _route(nav: Nav) -> void:
	for q: Vector2 in IN_WALLS:
		var s := nav.snap(q)
		check("route", (s.point as Vector2).distance_to(q) > 5.0, "%s in the cathedral's wall: the nearest open road is %.1f m off" % [q, (s.point as Vector2).distance_to(q)])
	for t: Array in [[Vector2(-1920, 91), Vector2(-1824, 32)], [Vector2(-1824, 32), Vector2(-1920, 91)], [Vector2(-1744, 134), Vector2(-1834.7, 121)], [Vector2(-1744, 134), Vector2(-1804, 147)]]:
		var r := nav.route(t[0], (t[1] - t[0]).normalized(), t[1])
		var near := INF
		for i in range(1, r.get("pts", []).size()):
			for q: Vector2 in IN_WALLS: near = minf(near, Geometry2D.get_closest_point_to_segment(q, r.pts[i - 1], r.pts[i]).distance_to(q))
		check("route", not r.is_empty() and near > 5.0, "%s to %s: %.0f m, no nearer than %.1f m to those" % [t[0], t[1], r.get("length", 0.0), near])

func _trees() -> void:
	var green: GDScript = load("res://scripts/greenery.gd")
	for key: String in TILES:
		var data: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
		FuelStations.before(data, key)
		var res: Dictionary = TileBuilder.build(data, key)
		FuelStations.apply(res, key)
		var n: int = res.trees.size() / 5
		var us := Time.get_ticks_usec()
		if green.get_script_method_list().any(func(m): return m.name == "off_paths"): green.call("off_paths", res, data)
		us = Time.get_ticks_usec() - us
		var tr: PackedFloat32Array = res.trees
		var on := []
		var house := []
		for i in range(0, tr.size() - 4, 5):
			var q := Vector2(tr[i], tr[i + 1])
			for f: Dictionary in data:
				var t: Dictionary = f.get("t", {})
				if f.get("p", []).size() < 4 or absf(float(f.p[0]) * 0.1 - q.x) > 400.0: continue
				if TileBuilder.FOOT.has(t.get("highway", "")) and t.get("area", "") != "yes" and t.get("bridge", "no") == "no" and t.get("tunnel", "no") == "no":
					var w: float = float(t["_w"]) * 0.1 if t.has("_w") else float(TileBuilder.FOOT[t.highway])
					for k in range(0, f.p.size() - 2, 2):
						if Geometry2D.get_closest_point_to_segment(q, Vector2(f.p[k], f.p[k + 1]) * 0.1, Vector2(f.p[k + 2], f.p[k + 3]) * 0.1).distance_to(q) < w * 0.5:
							on.append(q.round())
							break
				elif t.has("building") and not t.has("highway") and str(t.building) != "roof" and Geometry2D.is_point_in_polygon(q, TileBuilder._pts(f.p)): house.append(q.round())
		check("trees", on.is_empty() and house.is_empty() and tr.size() / 5 >= n - 4 and tr.size() > 0, "%s: %d of %d on a path %s, %d in a house %s; %d taken away; %.1f ms" % [key, on.size(), tr.size() / 5, on.slice(0, 4), house.size(), house, n - tr.size() / 5, us / 1000.0])
		if key == "-1_0": _dock(data)


func _dock(data: Array) -> void:
	var s: Dictionary = FuelStations.sites().filter(func(x): return x.id == "dock_road")[0]
	var stands := []
	for f: Dictionary in data:
		if not f.get("t", {}).has("building") or f.t.has("highway"): continue
		var p := TileBuilder._pts(f.p)
		if LandmarkSets.skipped(p[0]): continue
		var m := Vector2.ZERO
		for q in p: m += q / p.size()
		if m.distance_to(Vector2(s.x, s.z)) < 24.0: stands.append([f.t.get("name", ""), m.round()])
	check("dock", stands.is_empty(), "mapped blocks left on the Dock Road forecourt: %s" % [stands])
	var on := false
	for r: Array in s.rings: on = on or Geometry2D.is_point_in_polygon(Vector2(-328.0, 71.7), FuelStations.ring(r))
	check("dock", on, "the forecourt reaches the corner where it stood")
