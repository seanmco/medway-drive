extends SceneTree
## Headless test of the fixed speed cameras (scripts/speed_cameras.gd) and the night meet
## (scripts/night_meet.gd), against the real road network (data/nav.json) and the real wanted level
## (scripts/wanted.gd).
##   godot --headless --path . --script res://tools/street_test.gd
## Prints "TEST speed_cameras PASS/FAIL (n failed of N checks)" and "TEST night_meet PASS/FAIL (n failed of N checks)".

const SpeedCameras = preload("res://scripts/speed_cameras.gd")
const NightMeet = preload("res://scripts/night_meet.gd")
const Wanted = preload("res://scripts/wanted.gd")
const Layers = preload("res://scripts/layers.gd")
const Spec = preload("res://scripts/vehicle_spec.gd")

const DT := 1.0 / 120.0
const MPH := 0.44704


class FakeMissions extends Node:
	var save := {"money": 0}
	var active := {}
	func money() -> int:
		return int(save.money)
	func _set_money(v: int) -> void:
		save.money = v


class FakeCarEntry extends Node:
	var drive := true
	func driving() -> bool:
		return drive


class FakeTrials extends Node:
	var on := false
	func running() -> bool:
		return on


class FakeClock extends Node:
	var hour := 13.0
	var night := 0.0


## Stands in for the player's car: a place, and what the meet listens for.
class FakeCar extends Node3D:
	var style := "civic"
	var nos_active := false
	var exhaust_loudness := 0.0
	var rpm := 900.0
	var throttle_in := 0.0
	var spec: Resource = null


class FakeGame extends Node3D:
	var car: Node3D
	var car_entry: Node
	var missions: Node
	var wanted: Node
	var daynight: Node
	var time_trials: Node
	var night_meet: Node
	var hud: Control
	var playing := true
	var said: Array = []
	func _message(t: String) -> void:
		said.append(t)


var fails := {"speed_cameras": 0, "night_meet": 0}
var counts := {"speed_cameras": 0, "night_meet": 0}
var nav: Nav


func _initialize() -> void:
	_watchdog()
	_run.call_deferred()


func _watchdog() -> void:
	await create_timer(180.0, true, true, true).timeout
	print("TEST speed_cameras FAIL (timed out)")
	quit(2)


func check(group: String, name: String, ok: bool, detail := "") -> void:
	counts[group] += 1
	if not ok:
		fails[group] += 1
	if not ok or detail != "":
		print("  %s %s: %s %s" % ["ok  " if ok else "FAIL", group, name, detail])


func _xf(p: Vector2, dir: Vector2, y := 0.0) -> Transform3D:
	var f := Vector3(dir.x, 0.0, dir.y).normalized()
	return Transform3D(Basis.looking_at(-f, Vector3.UP), Vector3(p.x, y, p.y))


func _run() -> void:
	Terrain.setup()
	nav = Nav.new()
	nav.load_all()
	var game := FakeGame.new()
	root.add_child(game)
	game.hud = Control.new()
	game.add_child(game.hud)
	game.car_entry = FakeCarEntry.new()
	game.add_child(game.car_entry)
	game.missions = FakeMissions.new()
	game.add_child(game.missions)
	game.daynight = FakeClock.new()
	game.add_child(game.daynight)
	game.time_trials = FakeTrials.new()
	game.add_child(game.time_trials)
	var car := FakeCar.new()
	car.spec = Spec.for_style("civic")
	game.add_child(car)
	game.car = car
	car.global_position = Vector3(9000.0, 0.0, -9000.0)
	var wanted: Node = Wanted.new()
	game.add_child(wanted)
	wanted.setup(game)
	game.wanted = wanted
	await process_frame
	await _cameras(game, car, wanted)
	await _meet(game, car, wanted)
	for k in ["speed_cameras", "night_meet"]:
		print("TEST %s %s (%d failed of %d checks)" % [k, "PASS" if fails[k] == 0 else "FAIL", fails[k], counts[k]])
	quit(0 if fails.speed_cameras + fails.night_meet == 0 else 1)


# =============================== speed cameras ===============================

## Metres from a camera's pole to the nearest kerb (negative: in the road) and to the nearest building, from the map data
## and the widths the builder draws.
func _pole_room(s: Dictionary) -> Vector2:
	var p := Vector2(float(s.x), float(s.z))
	var feats: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%d_%d.json" % [floori(p.x / 1000.0), floori(p.y / 1000.0)]))
	var roads: Array = []      # [points, half width]
	var walls: Array = []
	for ft in feats:
		var tags: Dictionary = ft["t"]
		if tags.has("building"):
			if (ft["p"] as Array).size() >= 6:
				walls.append(TileBuilder._pts(ft["p"]))
		elif TileBuilder.ROAD.has(tags.get("highway", "")) and not tags["highway"] in ["footway", "path", "steps", "cycleway", "pedestrian", "bridleway", "track"]:
			roads.append([TileBuilder._pts(ft["p"]), TileBuilder.road_width(tags, tags.has("bridge")) * 0.5])
	var half := 0.0
	var nearest := INF
	for r in roads:
		var d := _line_distance(p, r[0])
		if d < nearest:
			nearest = d
			half = r[1]
	var at: Vector2 = SpeedCameras.pole_xz(s, half)
	var kerb := INF
	for r in roads:
		kerb = minf(kerb, _line_distance(at, r[0]) - float(r[1]))
	var wall := INF
	for ring: PackedVector2Array in walls:
		wall = minf(wall, 0.0 if Geometry2D.is_point_in_polygon(at, ring) else _line_distance(at, ring))
	return Vector2(kerb, wall)


func _line_distance(q: Vector2, pts: PackedVector2Array) -> float:
	var d := INF
	for i in pts.size() - 1:
		d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1])))
	return d

func _cameras(game: FakeGame, car: FakeCar, wanted: Node) -> void:
	var g := "speed_cameras"
	var sites: Array = SpeedCameras.SITES
	var on_a2 := 0
	var on_a229 := 0
	var ids := {}
	for s in sites:
		ids[str(s.id)] = true
		if str(s.road).begins_with("A229"):
			on_a229 += 1
		elif str(s.road).begins_with("A2 "):
			on_a2 += 1
	check(g, "nine cameras, on the A2 and the A229 only", sites.size() == 9 and ids.size() == 9 and on_a2 + on_a229 == 9 and on_a2 >= 4 and on_a229 >= 2,
		"(%d on the A2, %d on the A229)" % [on_a2, on_a229])
	# on the real roads
	for s in sites:
		var p := Vector2(float(s.x), float(s.z))
		var d := Vector2(float(s.dx), float(s.dz)).normalized()
		var sn: Dictionary = nav.snap(p, d)
		var off := p.distance_to(sn.point)
		var nm := String(nav.names[nav.e_name[sn.e]])
		var tan := (nav.pts[int(sn.k) + 1] - nav.pts[int(sn.k)]).normalized()
		var along := tan.dot(d)
		var legal: bool = (nav.e_dir[sn.e] == 0 and absf(along) > 0.97) or (nav.e_dir[sn.e] == 1 and along > 0.97) or (nav.e_dir[sn.e] == -1 and along < -0.97)
		# straight for 40 m either side: no bend to hide behind
		var bend := 0.0
		for q in [-40.0, -20.0, 20.0, 40.0]:
			var pq := p + d * float(q)
			var sq: Dictionary = nav.snap(pq, d)
			bend = maxf(bend, pq.distance_to(sq.point))
		check(g, "%s: on the mapped road, facing the traffic's way" % s.id, off < 1.5 and nm == str(s.road) and int(nav.e_cls[sn.e]) == int(s.cls) and legal and bend < 3.0,
			"(%s, %.2f m from the centre line, class %d: %d mph limit, bend within 40 m %.1f m)" % [nm, off, int(nav.e_cls[sn.e]), SpeedCameras.limit_for(int(s.cls)), bend])
		# and the pole beside it is in no carriageway (a slip road joining, say) and no building
		var room := _pole_room(s)
		await process_frame
		check(g, "%s: the pole is off every road and clear of buildings" % s.id, room.x > 0.8 and room.y > 3.0, "(%.2f m from the nearest kerb, %.1f m from a building)" % [room.x, room.y])
	# the rules
	check(g, "limits by road class", SpeedCameras.limit_for(0) == 70 and SpeedCameras.limit_for(1) == 40 and SpeedCameras.limit_for(2) == 30
		and SpeedCameras.limit_for(3) == 30 and SpeedCameras.limit_for(4) == 20 and SpeedCameras.limit_for(9) == 20)
	check(g, "trigger is the limit plus 10% plus 2", is_equal_approx(SpeedCameras.threshold_mph(40), 46.0) and is_equal_approx(SpeedCameras.threshold_mph(70), 79.0)
		and SpeedCameras.over(46.5 * MPH, 40) and not SpeedCameras.over(45.5 * MPH, 40) and not SpeedCameras.over(40.0 * MPH, 40) and SpeedCameras.over(80.0 * MPH, 70))
	var s0: Dictionary = SpeedCameras.site_of("a2_chatham_hill")
	var c0 := Vector2(float(s0.x), float(s0.z))
	var d0 := Vector2(float(s0.dx), float(s0.dz)).normalized()
	var side := Vector2(-d0.y, d0.x)
	var a3 := Vector3(c0.x - d0.x, 30.0, c0.y - d0.y)
	var b3 := Vector3(c0.x + d0.x, 30.0, c0.y + d0.y)
	var fast := 60.0 * MPH
	check(g, "over the limit, the watched way: picture", SpeedCameras.triggers(s0, a3, b3, fast) and SpeedCameras.triggers(s0, a3, b3, fast, 30.0))
	check(g, "the other way: nothing", not SpeedCameras.triggers(s0, b3, a3, fast))
	check(g, "inside the limit: nothing", not SpeedCameras.triggers(s0, a3, b3, 44.0 * MPH))
	check(g, "not yet at the line, or already past it: nothing", not SpeedCameras.triggers(s0, a3 - Vector3(d0.x, 0, d0.y) * 5.0, a3, fast)
		and not SpeedCameras.triggers(s0, b3, b3 + Vector3(d0.x, 0, d0.y) * 5.0, fast))
	var wide := Vector3(side.x, 0.0, side.y) * 11.0
	check(g, "a street away: nothing", not SpeedCameras.triggers(s0, a3 + wide, b3 + wide, fast) and SpeedCameras.triggers(s0, a3 + wide * 0.7, b3 + wide * 0.7, fast))
	check(g, "on a bridge over it: nothing", not SpeedCameras.triggers(s0, a3 + Vector3(0, 12, 0), b3 + Vector3(0, 12, 0), fast, 30.0))
	var pole: Vector2 = SpeedCameras.pole_xz(s0, 4.0)
	check(g, "the pole stands at the nearside kerb", is_equal_approx((pole - c0).dot(Vector2(d0.y, -d0.x)), 5.3) and absf((pole - c0).dot(d0)) < 0.001)

	# the node
	var sc: Node = SpeedCameras.new()
	game.add_child(sc)
	sc.setup(game)
	var seen: Array = []
	sc.flashed.connect(func(id: String, mph: int, limit: int) -> void: seen.append([id, mph, limit]))
	var fines: Array = []
	sc.fined.connect(func(n: int) -> void: fines.append(n))
	var stars: Array = [0]
	sc.star.connect(func() -> void: stars[0] += 1)
	sc.refresh(Vector3(9000.0, 0.0, -9000.0))
	check(g, "far from every camera: nothing checked, nothing built", sc._near.is_empty() and sc._models.is_empty())
	sc.refresh(Vector3(c0.x - d0.x * 60.0, 30.0, c0.y - d0.y * 60.0))
	var model: Dictionary = sc._models.get("a2_chatham_hill", {})
	var yellow := 0
	var meshes := 0
	if not model.is_empty():
		for ch in (model.root as Node).get_children():
			if ch is MeshInstance3D:
				meshes += 1
				var mo := (ch as MeshInstance3D).material_override as StandardMaterial3D
				if mo != null and mo.albedo_color.r > 0.9 and mo.albedo_color.g > 0.6 and mo.albedo_color.b < 0.2:
					yellow += 1
	check(g, "near one: it is checked and its yellow box is built", sc._near.size() == 1 and sc._models.size() == 1 and meshes >= 4 and yellow == 1
		and not (model.light as OmniLight3D).visible, "(%d meshes)" % meshes)
	var mp: Vector3 = (model.root as Node3D).global_position if not model.is_empty() else Vector3.ZERO
	check(g, "the box is beside the road, not on it", absf(Vector2(mp.x, mp.z).distance_to(c0) - 5.3) < 0.01 and absf(mp.y - Terrain.height(mp.x, mp.z)) < 0.01,
		"(%.1f m from the centre line, ground %.1f m)" % [Vector2(mp.x, mp.z).distance_to(c0), mp.y])
	# free roam: a flash, no fine
	game.said.clear()
	check(g, "60 in a 40 flashes", sc.pass_check(a3, b3, fast) == "a2_chatham_hill" and sc.flashes == 1 and seen == [["a2_chatham_hill", 60, 40]])
	check(g, "free roam: told, not fined", fines.is_empty() and game.said.size() == 1 and str(game.said[0]) == "Speed camera: 60 in a 40", str(game.said))
	check(g, "the same camera needs a moment before it can flash again", sc.pass_check(a3, b3, fast) == "" and sc.flashes == 1)
	var light: OmniLight3D = model.light
	sc._run_flashes(0.01)
	var lit_first := light.visible
	sc._run_flashes(0.12)
	var dark_between := not light.visible
	sc._run_flashes(0.14)
	var lit_second := light.visible
	sc._run_flashes(0.2)
	check(g, "two flashes and then dark", lit_first and dark_between and lit_second and not light.visible and sc._flash_q.is_empty())
	game.daynight.night = 1.0
	sc.flash("a2_chatham_hill", fast)
	sc._run_flashes(0.01)
	var night_e := light.light_energy
	game.daynight.night = 0.0
	sc._run_flashes(0.01)
	check(g, "the flash is far brighter at night", night_e > light.light_energy * 4.0, "(%.0f against %.0f)" % [night_e, light.light_energy])
	sc._run_flashes(1.0)
	# story mode: fines
	sc.set_story_mode(true)
	sc._strikes.clear()
	game.missions.save.money = 100
	game.said.clear()
	sc._t += 10.0
	check(g, "story: £60 fine", sc.pass_check(a3, b3, 70.0 * MPH) == "a2_chatham_hill" and game.missions.money() == 40 and fines == [60]
		and str(game.said[-1]) == "Speed camera: 70 in a 40. £60 fine", str(game.said))
	sc._t += 10.0
	sc.pass_check(a3, b3, fast)
	check(g, "a fine never takes more than you have", game.missions.money() == 0 and fines == [60, 40] and sc.fines_paid == 100
		and str(game.said[-1]).ends_with("One more and they come looking"), str(game.said[-1]))
	# the third flash inside ten minutes: a star
	check(g, "two flashes: still clean", int(wanted.level) == 0 and stars[0] == 0 and sc.strikes() == 2)
	sc._t += 10.0
	sc.pass_check(a3, b3, fast)
	check(g, "three flashes in ten minutes: one wanted star", int(wanted.level) == 1 and stars[0] == 1 and sc.strikes() == 0
		and wanted.last_known.distance_to(Vector3(c0.x, 0.0, c0.y)) < 1.0, "(level %d, heat %.0f)" % [int(wanted.level), float(wanted.heat)])
	wanted.clear()
	for i in 3:
		sc._t += 400.0
		sc.pass_check(a3, b3, fast)
	check(g, "three flashes spread over twenty minutes: no star", int(wanted.level) == 0 and stars[0] == 1)
	sc._strikes.clear()
	wanted.frozen = true
	for i in 3:
		sc._t += 10.0
		sc.pass_check(a3, b3, fast)
	check(g, "no star while the wanted level is held (a cut-scene)", int(wanted.level) == 0 and stars[0] == 1)
	wanted.frozen = false
	wanted.set_level(3)
	for i in 3:
		sc._t += 10.0
		sc.pass_check(a3, b3, fast)
	check(g, "already wanted: it does not lower or raise the level", int(wanted.level) == 3 and stars[0] == 1)
	wanted.clear()
	sc._strikes.clear()
	# a time trial runs past: the picture, nothing more
	game.time_trials.on = true
	game.missions.save.money = 500
	var before: int = sc.flashes
	sc._t += 10.0
	sc.pass_check(a3, b3, 90.0 * MPH)
	check(g, "in a time trial: a flash, no fine, no strike", sc.flashes == before + 1 and game.missions.money() == 500 and sc.strikes() == 0)
	game.time_trials.on = false
	# through the node: the car driven past on physics frames
	sc.set_story_mode(false)
	sc._t += 10.0
	before = sc.flashes
	var tick := 1.0 / float(Engine.physics_ticks_per_second)
	var s := -8.0
	while s < 8.0:
		car.global_position = Vector3(c0.x + d0.x * s, 30.0, c0.y + d0.y * s)
		await physics_frame
		s += 26.0 * tick
	check(g, "driven past at 58 mph: flashed, speed read off the car's own movement", sc.flashes == before + 1 and absi(int(sc.last_flash.mph) - 58) <= 1, str(sc.last_flash))
	sc._t += 10.0
	before = sc.flashes
	s = -8.0
	while s < 8.0:
		car.global_position = Vector3(c0.x + d0.x * s, 30.0, c0.y + d0.y * s)
		await physics_frame
		s += 17.0 * tick
	check(g, "driven past at 38 mph: nothing", sc.flashes == before)
	car.global_position = Vector3(c0.x - d0.x * 15.0, 30.0, c0.y - d0.y * 15.0)
	await physics_frame
	car.global_position = Vector3(c0.x + d0.x * 600.0, 30.0, c0.y + d0.y * 600.0)
	await physics_frame
	await physics_frame
	check(g, "a teleport across the line is not speeding", sc.flashes == before)
	game.car_entry.drive = false
	sc._t += 10.0
	s = -8.0
	while s < 8.0:
		car.global_position = Vector3(c0.x + d0.x * s, 30.0, c0.y + d0.y * s)
		await physics_frame
		s += 30.0 * tick
	check(g, "nobody at the wheel: nothing", sc.flashes == before)
	game.car_entry.drive = true
	sc.refresh(Vector3(9000.0, 0.0, -9000.0))
	await process_frame
	check(g, "far away again: the box is taken down", sc._models.is_empty() and sc._near.is_empty())
	check(g, "map markers", sc.get_map_markers().size() == 9)
	sc.queue_free()
	await process_frame


# =============================== night meet ===============================

func _meet(game: FakeGame, car: FakeCar, wanted: Node) -> void:
	var g := "night_meet"
	wanted.clear()
	game.said.clear()
	# when
	var nights := 0
	for n in 10:
		if NightMeet.meet_night(n):
			nights += 1
	check(g, "three nights in five", nights == 6)
	check(g, "nine at night to half past three", NightMeet.in_hours(21.0) and NightMeet.in_hours(23.9) and NightMeet.in_hours(0.5) and NightMeet.in_hours(3.4)
		and not NightMeet.in_hours(3.6) and not NightMeet.in_hours(12.0) and not NightMeet.in_hours(20.9))
	var nm: Node = NightMeet.new()
	game.add_child(nm)
	nm.setup(game)
	game.night_meet = nm
	nm.night = 1
	game.daynight.hour = 22.0; nm.set_hour(22.0)
	var on_at_22: bool = nm.is_on()
	game.daynight.hour = 2.0; nm.set_hour(2.0)
	var on_at_2: bool = nm.is_on()
	game.daynight.hour = 11.0; nm.set_hour(11.0)
	game.daynight.hour = 13.0; nm.set_hour(13.0)
	check(g, "on through the night, a new night each noon", on_at_22 and on_at_2 and nm.night == 2 and not nm.is_on())
	game.daynight.hour = 22.0; nm.set_hour(22.0)
	check(g, "night 2 is a meet night, night 3 is not", nm.is_on() and NightMeet.meet_night(2) and not NightMeet.meet_night(3) and not nm.get_map_marker().is_empty())
	# where: the car park and the straight, on the real map
	var park: Vector2 = NightMeet.park_centre()
	var to_road := INF
	for e in nav.e_a.size():
		if String(nav.names[nav.e_name[e]]) == "Sir Thomas Longley Road":
			for k in range(nav.e_p0[e], nav.e_p0[e] + nav.e_pn[e] - 1):
				to_road = minf(to_road, park.distance_to(Geometry2D.get_closest_point_to_segment(park, nav.pts[k], nav.pts[k + 1])))
	check(g, "the car park is beside Sir Thomas Longley Road", to_road < 45.0 and to_road > 8.0, "(its middle is %.0f m from the road's centre line)" % to_road)
	var spots: Array = NightMeet.bays(NightMeet.CAR_PARK)
	var poly := PackedVector2Array(NightMeet.CAR_PARK)
	var inside := true
	var closest := INF
	for i in spots.size():
		var c: Vector2 = spots[i][0]
		var d: Vector2 = spots[i][1]
		for corner in [c + d * 2.3, c - d * 2.3, c]:
			if not Geometry2D.is_point_in_polygon(corner, poly):
				inside = false
		for j in range(i + 1, spots.size()):
			closest = minf(closest, c.distance_to(spots[j][0]))
	check(g, "parking spots inside the car park, clear of each other", spots.size() >= 10 and inside and closest >= 3.2, "(%d spots, nearest pair %.1f m apart)" % [spots.size(), closest])
	var worst := 0.0
	var named := true
	var s := 0.0
	var total: float = NightMeet.line_length()
	while s <= total:
		var at: Array = NightMeet.line_at(s)
		var sn: Dictionary = nav.snap(at[0], at[1])
		worst = maxf(worst, (at[0] as Vector2).distance_to(sn.point))
		if String(nav.names[nav.e_name[sn.e]]) != "Sir Thomas Longley Road":
			named = false
		s += 10.0
	check(g, "the sprint line is the mapped road", named and worst < 1.5, "(furthest %.2f m from the centre line over %.0f m)" % [worst, total])
	var a0: Vector2 = NightMeet.line_at(NightMeet.START_S)[0]
	var a1: Vector2 = NightMeet.line_at(NightMeet.START_S + NightMeet.LENGTH)[0]
	var bow := 0.0
	s = NightMeet.START_S
	while s <= NightMeet.START_S + NightMeet.LENGTH:
		var q: Vector2 = NightMeet.line_at(s)[0]
		bow = maxf(bow, q.distance_to(Geometry2D.get_closest_point_to_segment(q, a0, a1)))
		s += 5.0
	check(g, "250 m of straight", absf(a0.distance_to(a1) - 250.0) < 0.5 and bow < 1.0, "(bows %.2f m)" % bow)
	check(g, "room to stop after the line", total - (NightMeet.START_S + NightMeet.LENGTH) >= 120.0, "(%.0f m before the bend's end)" % (total - NightMeet.START_S - NightMeet.LENGTH))
	var slot: Array = NightMeet.player_slot()
	check(g, "the player lines up on the right, the rival on the left", absf(((slot[0] as Vector2) - a0).dot(NightMeet.left_of(slot[1])) + NightMeet.LANE) < 0.001
		and NightMeet.left_of(Vector2(0, 1)) == Vector2(1, 0))
	# who
	var tonight: Array = NightMeet.line_up(2)
	var again: Array = NightMeet.line_up(2)
	var other: Array = NightMeet.line_up(4)
	var valid := true
	for d in NightMeet.REGULARS + NightMeet.RIVALS:
		if not CarModel.STYLES.has(str(d.style)) or not Color.html_is_valid(str(d.paint)):
			valid = false
	var key := func(list: Array) -> String:
		var parts := PackedStringArray()
		for d in list:
			parts.append(str(d.style) + str(d.paint))
		return ",".join(parts)
	check(g, "six to eight cars, the same all night, different another night", tonight.size() >= 6 and tonight.size() <= 8 and key.call(tonight) == key.call(again)
		and key.call(tonight) != key.call(other) and valid, "(%d tonight)" % tonight.size())
	var times := PackedStringArray()
	var sane := true
	for d in NightMeet.RIVALS:
		var t: float = NightMeet.rival_time(d)
		times.append("%s %.2f s" % [NightMeet.rival_name(d), t])
		if t < 6.0 or t > 14.0:
			sane = false
	check(g, "rivals cover the 250 m in sensible times", sane, "(" + "; ".join(times) + ")")
	check(g, "a rival pulls as its spec says", is_equal_approx(NightMeet.rival_accel(Spec.for_style("civic"), NightMeet.Mods.new(), 0.0), Spec.for_style("civic").launch_a - 0.13)
		and NightMeet.rival_accel(Spec.for_style("civic"), NightMeet.Mods.new(), 40.0) < 1.5)
	check(g, "no real makes in the names", not NightMeet.rival_name(NightMeet.RIVALS[0]).contains("Civic") and NightMeet.rival_name(NightMeet.RIVALS[0]).begins_with("Sorrel Vantis"))

	# the meet itself
	car.global_position = Vector3(park.x, 5.0, park.y)
	nm.update(Vector3(9000.0, 0.0, -9000.0))
	check(g, "nobody near: nothing made", not nm.spawned and nm._cars.is_empty())
	game.daynight.hour = 11.0; nm.set_hour(11.0)
	game.daynight.hour = 13.0; nm.set_hour(13.0)      # night 3: no meet
	game.daynight.hour = 22.0; nm.set_hour(22.0)
	nm.update(Vector3(park.x, 5.0, park.y))
	check(g, "not a meet night: nothing made", not nm.spawned and nm.get_map_marker().is_empty())
	nm.night = 2
	game.said.clear()
	nm.update(Vector3(park.x, 5.0, park.y))
	await process_frame
	var in_park := true
	var fixed := 0
	for n in nm._cars:
		var p3: Vector3 = (n as Node3D).global_position
		if not Geometry2D.is_point_in_polygon(Vector2(p3.x, p3.z), poly) or absf(p3.y - Terrain.height(p3.x, p3.z)) > 0.4:
			in_park = false
		if n is StaticBody3D and (n as StaticBody3D).collision_layer == Layers.WORLD:
			fixed += 1
	check(g, "a meet night, at night, nearby: the cars are there", nm.spawned and nm._cars.size() == NightMeet.line_up(2).size() and in_park and fixed == nm._cars.size()
		and game.said.size() == 1, "(%d cars in the car park)" % nm._cars.size())
	var rival: Node3D = nm._rival
	var rp := Vector2(rival.global_position.x, rival.global_position.z) if rival != null else Vector2.ZERO
	check(g, "the rival waits on the line, in the left lane", rival is AnimatableBody3D and (rival as CollisionObject3D).collision_layer == Layers.CARS
		and absf((rp - a0).dot(NightMeet.left_of(slot[1])) - NightMeet.LANE) < 0.01 and absf((rp - a0).dot(slot[1])) < 0.05
		and rival.global_transform.basis.z.dot(Vector3((slot[1] as Vector2).x, 0.0, (slot[1] as Vector2).y)) > 0.99)
	# lowered and cambered as its mods say
	var low_ok := false
	var first: Dictionary = NightMeet.line_up(2)[0]
	var fsp: Spec = Spec.for_style(str(first.style)) as Spec
	var fm: NightMeet.Mods = NightMeet.Mods.from_dict(first.mods) as NightMeet.Mods
	var body0: Node3D = (nm._cars[0] as Node).get_child(1) as Node3D
	low_ok = absf((nm._cars[0] as Node3D).global_position.y - Terrain.height((nm._cars[0] as Node3D).global_position.x, (nm._cars[0] as Node3D).global_position.z) - (fsp.rest_origin_y() - fm.drop(fsp))) < 0.001 and fm.drop(fsp) > 0.02
	check(g, "the cars sit as low as their mods say", low_ok and body0 != null, "(%s: %.0f mm lower than standard)" % [fsp.display_name, fm.drop(fsp) * 1000.0])

	# a sprint the player wins
	var events: Array = []
	nm.sprint_started.connect(func(who: String) -> void: events.append(["start", who]))
	nm.sprint_finished.connect(func(won: bool, ps: float, rs: float) -> void: events.append(["finish", won, ps, rs]))
	nm.sprint_called_off.connect(func(why: String) -> void: events.append(["off", why]))
	nm.set_story_mode(true)
	game.missions.save.money = 10
	var dir: Vector2 = slot[1]
	var sp0: Vector2 = slot[0]
	for i in 200:
		nm.step(_xf(sp0, dir), 9.0, DT)
	check(g, "rolling through the grid starts nothing", nm.state == "idle")
	for i in 400:
		nm.step(_xf(sp0, -dir), 0.0, DT)
	check(g, "facing the wrong way starts nothing", nm.state == "idle")
	game.missions.active = {"id": "job"}
	for i in 400:
		nm.step(_xf(sp0, dir), 0.0, DT)
	check(g, "no sprints during a job", nm.state == "idle")
	game.missions.active = {}
	var ticks := 0
	while nm.state == "idle" and ticks < 600:
		nm.step(_xf(sp0, dir), 0.0, DT)
		ticks += 1
	check(g, "holding still on the line starts the countdown", nm.state == "countdown" and absf(float(ticks) * DT - NightMeet.HOLD) < 0.25, "(after %.2f s)" % (float(ticks) * DT))
	ticks = 0
	while nm.state == "countdown" and ticks < 1000:
		nm.step(_xf(sp0, dir), 0.0, DT)
		ticks += 1
	check(g, "three, two, one, go", nm.state == "race" and absf(float(ticks) * DT - NightMeet.COUNT) < 0.02 and events.size() == 1 and events[0][0] == "start"
		and game.said.slice(-4) == ["3", "2", "1", "GO"], str(game.said.slice(-4)))
	var heat0: float = wanted.heat
	var won_t := _race(nm, sp0, dir, 6.5)      # the player pulls 6.5 m/s2 all the way
	var fe: Array = events[-1] if not events.is_empty() else []
	var expect := sqrt(2.0 * 250.0 / 6.5)
	var rt: float = NightMeet.rival_time(NightMeet.rival_for(2))
	check(g, "the player crosses first and wins", fe.size() == 4 and fe[0] == "finish" and bool(fe[1]) and absf(float(fe[2]) - expect) < 0.02 and nm.wins == 1,
		"(player %.2f s, rival %.2f s; %.1f s of racing)" % [float(fe[2]) if fe.size() == 4 else -1.0, rt, won_t])
	check(g, "the rival's time is what its car should do", fe.size() == 4 and absf(float(fe[3]) - rt) < 0.05)
	check(g, "story: £40 for the win", game.missions.money() == 50 and str(game.said[-1]).ends_with("£40"), str(game.said[-1]))
	check(g, "the police hear about a sprint: a nudge, not a star", is_equal_approx(float(wanted.heat) - heat0, 6.0) and int(wanted.level) == 0 and nm.nudges == 1)
	# the rival pulls up before the bend and comes back to the line
	var far := _xf(Vector2(sp0.x - 30.0, sp0.y), dir)
	for i in int(9.0 / DT):
		nm.step(far, 0.0, DT)
	var stopped_at: float = nm._rival_at
	check(g, "the rival stops before the road bends away", nm._rival_v < 0.01 and stopped_at > NightMeet.START_S + NightMeet.LENGTH and stopped_at <= total - 7.9,
		"(%.0f m past the line, %.0f m of road left)" % [stopped_at - NightMeet.START_S - NightMeet.LENGTH, total - stopped_at])
	for i in int(2.0 / DT):
		nm.step(far, 0.0, DT)
	check(g, "then it is back on the line for the next one", nm.state == "idle" and is_equal_approx(nm._rival_at, NightMeet.START_S))
	# a sprint the player loses
	events.clear()
	check(g, "begins again", nm.begin(Vector3(sp0.x, 0.0, sp0.y)))
	while nm.state == "countdown":
		nm.step(_xf(sp0, dir), 0.0, DT)
	_race(nm, sp0, dir, 2.0)
	fe = events[-1]
	check(g, "a slow car loses and gets nothing", fe[0] == "finish" and not bool(fe[1]) and float(fe[2]) > float(fe[3]) and absf(float(fe[3]) - rt) < 0.05
		and game.missions.money() == 50 and nm.wins == 1 and str(game.said[-1]).contains("had you by"), str(game.said[-1]))
	check(g, "a second sprint, a second nudge: one star", int(wanted.level) == 1 and nm.nudges == 2, "(heat %.0f)" % float(wanted.heat))
	for i in int(12.0 / DT):
		nm.step(far, 0.0, DT)
	# a jumped start
	events.clear()
	nm.begin(Vector3(sp0.x, 0.0, sp0.y))
	for i in 80:
		nm.step(_xf(sp0 + dir * float(i) * 0.05, dir), 6.0, DT)
	check(g, "moving before the lights is a jumped start", nm.state == "idle" and events.size() == 1 and events[0] == ["off", "Jumped the start"] and nm.nudges == 2)
	for i in 400:
		nm.step(_xf(sp0, dir), 0.0, DT)
	check(g, "no restart until you have left the line", nm.state == "idle")
	# driving off mid-sprint
	nm._armed = true
	events.clear()
	nm.begin(Vector3(sp0.x, 0.0, sp0.y))
	while nm.state == "countdown":
		nm.step(_xf(sp0, dir), 0.0, DT)
	for i in 300:
		nm.step(_xf(sp0 + Vector2(-0.5 * float(i), 0.0), Vector2(-1, 0)), 30.0, DT)
	check(g, "driving off calls it off", nm.state == "idle" and events[-1] == ["off", "Sprint called off"])
	# a time trial running through the estate: the grid slot starts nothing
	nm._armed = true
	game.time_trials.on = true
	for i in 400:
		nm.step(_xf(sp0, dir), 0.0, DT)
	check(g, "no sprint while a time trial runs", nm.state == "idle" and nm.busy())
	game.time_trials.on = false
	check(g, "free again afterwards", not nm.busy())
	# only the first three wins of a night pay (£40 every half minute would beat every job in the story)
	var wins0: int = nm.wins
	for k in 3:
		nm.begin(Vector3(sp0.x, 0.0, sp0.y))
		while nm.state == "countdown":
			nm.step(_xf(sp0, dir), 0.0, DT)
		_race(nm, sp0, dir, 6.5)
	check(g, "the first three wins of a night pay, the fourth does not", nm.wins == wins0 + 3 and wins0 == 1 and game.missions.money() == 50 + 2 * NightMeet.PRIZE
		and str(game.said[-1]).contains("Nobody is putting money up"), "(£%d; %s)" % [game.missions.money(), str(game.said[-1])])
	nm.night = 7           # another meet night
	nm.begin(Vector3(sp0.x, 0.0, sp0.y))
	while nm.state == "countdown":
		nm.step(_xf(sp0, dir), 0.0, DT)
	_race(nm, sp0, dir, 6.5)
	check(g, "the next night pays again", NightMeet.meet_night(7) and game.missions.money() == 50 + 3 * NightMeet.PRIZE and str(game.said[-1]).ends_with("£40"))
	nm.night = 2
	nm.set_story_mode(false)
	nm.begin(Vector3(sp0.x, 0.0, sp0.y))
	while nm.state == "countdown":
		nm.step(_xf(sp0, dir), 0.0, DT)
	_race(nm, sp0, dir, 6.5)
	check(g, "free roam: a win pays nothing", game.missions.money() == 50 + 3 * NightMeet.PRIZE and str(game.said[-1]).begins_with("You took the"))
	nm.set_story_mode(true)
	for i in int(14.0 / DT):
		nm.step(far, 0.0, DT)
	check(g, "and the rival is back on the line", nm.state == "idle" and is_equal_approx(nm._rival_at, NightMeet.START_S))
	# the rival keeps to the ground along the run (the road is not level over 300 m)
	var worst_dy := 0.0
	for s_at in [NightMeet.START_S, NightMeet.START_S + 90.0, NightMeet.START_S + 250.0, NightMeet.START_S + 290.0]:
		nm._rival_at = s_at
		nm._place_rival()
		var rq: Vector3 = (nm._rival as Node3D).global_position
		worst_dy = maxf(worst_dy, absf(rq.y - nm._rival_oy - nm._rival_dy - Terrain.height(rq.x, rq.z)))
	nm._reset_rival()
	check(g, "the rival follows the ground along the run", worst_dy < 0.001 and is_equal_approx(nm._rival_at, NightMeet.START_S), "(%.4f m off)" % worst_dy)

	# noise near the meet
	wanted.clear()
	var n0: int = nm.nudges
	car.global_position = Vector3(park.x, 5.0, park.y)
	car.exhaust_loudness = 0.0
	car.rpm = 6000.0
	car.throttle_in = 1.0
	for i in 60:
		nm.hear(car, 0.25)
	check(g, "a standard exhaust on full song: nothing", nm.nudges == n0 and is_zero_approx(float(wanted.heat)))
	car.exhaust_loudness = 1.0
	car.rpm = 1500.0
	for i in 60:
		nm.hear(car, 0.25)
	check(g, "a loud exhaust at a crawl: nothing", nm.nudges == n0)
	car.rpm = 5500.0
	for i in 20:
		nm.hear(car, 0.25)
	check(g, "a loud exhaust on the boil for five seconds: a nudge", nm.nudges == n0 + 1 and is_equal_approx(float(wanted.heat), 6.0) and int(wanted.level) == 0)
	car.exhaust_loudness = 0.0
	car.nos_active = true
	for i in 10:
		nm.hear(car, 0.25)
	check(g, "nitrous flames for two and a half seconds: a nudge, and now a star", nm.nudges == n0 + 2 and int(wanted.level) == 1, "(heat %.0f)" % float(wanted.heat))
	for i in 400:
		nm.hear(car, 0.25)
	check(g, "the meet alone never takes you past two stars", int(wanted.level) == 2 and float(wanted.heat) < float(Wanted.LEVEL_AT[3]), "(heat %.0f after 100 s on the gas)" % float(wanted.heat))
	var capped: int = nm.nudges
	for i in 100:
		nm.hear(car, 0.25)
	check(g, "at two stars it stops reporting", nm.nudges == capped)
	car.nos_active = false
	wanted.clear()
	# through the node's own frames
	car.global_position = Vector3(sp0.x, 0.0, sp0.y)
	car.global_transform = _xf(sp0, dir)
	nm._armed = true
	for i in 400:
		await physics_frame
		if nm.state != "idle":
			break
	check(g, "the node starts the countdown by itself", nm.state == "countdown")
	car.global_position = Vector3(9000.0, 0.0, -9000.0)
	await physics_frame
	await physics_frame
	check(g, "a teleport calls it off", nm.state == "idle")
	# packing up
	car.global_position = Vector3(9000.0, 0.0, -9000.0)
	nm.update(Vector3(9000.0, 0.0, -9000.0))
	await process_frame
	check(g, "far away: everything is taken down", not nm.spawned and nm._cars.is_empty() and nm._rival == null)
	car.global_position = Vector3(park.x, 5.0, park.y)
	nm.update(Vector3(park.x, 5.0, park.y))
	check(g, "back again: it is made again", nm.spawned and nm._cars.size() >= 6)
	game.daynight.hour = 4.0; nm.set_hour(4.0)
	nm.update(Vector3(park.x, 5.0, park.y))
	await process_frame
	check(g, "half past three: they go home", not nm.spawned and nm.get_map_marker().is_empty())
	nm.forced = true
	nm.update(Vector3(park.x, 5.0, park.y))
	check(g, "a mission can force a meet", nm.spawned)
	nm.clear()
	await process_frame


## Drive the player from the grid slot at a steady acceleration until the sprint is decided; returns the race time.
func _race(nm: Node, from: Vector2, dir: Vector2, acc: float) -> float:
	var t := 0.0
	var v := 0.0
	var s := 0.0
	while nm.state == "race" and t < 60.0:
		v += acc * DT
		s += v * DT
		nm.step(_xf(from + dir * s, dir), v, DT)
		t += DT
	return t
