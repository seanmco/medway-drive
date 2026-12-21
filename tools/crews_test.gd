extends SceneTree
## Headless test of scripts/crews.gd and scripts/crew_switch.gd, without the full game:
##  1. a rival crew arrives by van (a real Traffic special "van" driving itself along a made-up road), stops at
##     the fight point and gets out;
##  2. two rival crews (Lantern Boys, Brook End Lot in waves) fight each other with fists through melee.gd;
##     waves follow on; knocked-out people stay down, get up and stagger off; crew_defeated fires once;
##  3. the Gate Lads stay out of it (never a fighter) and Col walks Nan Doreen out;
##  4. Kit and Mags follow the player on foot;
##  5. an armed crew shoots (weapons.gd npc_fire) in "ranged" mode, and nobody shoots with fists_only;
##  6. crew_switch: Sam on foot / Kit in the van; the van drives itself to its goal while the player is Sam,
##     switch() puts the player in the van (car camera) and leaves a Sam stand-in, and switches back.
##   godot --headless --path . --fixed-fps 60 --script res://tools/crews_test.gd

const Crews = preload("res://scripts/crews.gd")
const CrewSwitch = preload("res://scripts/crew_switch.gd")
const Melee = preload("res://scripts/melee.gd")
const Ragdoll = preload("res://scripts/ragdoll.gd")
const Weapons = preload("res://scripts/weapons.gd")
const Player = preload("res://scripts/player.gd")
const CarEntry = preload("res://scripts/car_entry.gd")
const Layers = preload("res://scripts/layers.gd")


class FakeGame extends Node3D:
	var tiles := {}
	var playing := true
	var waiting_spawn := false
	var car: VehicleBody3D
	var cam: Camera3D
	var player: CharacterBody3D = null
	var car_entry: Node = null
	var interact: Node = null
	var traffic: Node = null
	var ragdolls: Node = null
	var melee: Node = null
	var weapons: Node = null
	var crews: Node = null
	var director: Node = null


var fails := 0
var hz := 60
var game: FakeGame
var crews: Node
var melee: Node


func _initialize() -> void:
	_watchdog()
	_run()


func _watchdog() -> void:
	await create_timer(900.0, true, true, true).timeout
	print("TEST crews_test FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## One straight secondary road east-west at z = 500 from x = 100 to 900 (heights 0), cut in 20 m pieces.
func make_tile() -> Dictionary:
	var segs := PackedFloat32Array()
	var roads := [["Dock Road", "", "secondary", 7.0, 0, 2, false]]
	var grid := {}
	var a := Vector2(100, 500)
	var b := Vector2(900, 500)
	var n := int(a.distance_to(b) / 20.0)
	for i in n:
		var p := a.lerp(b, float(i) / n)
		var q := a.lerp(b, float(i + 1) / n)
		var si := segs.size() / TileBuilder.SEG
		segs.append_array(PackedFloat32Array([p.x, p.y, q.x, q.y, 0, 0.0, 0.0]))
		for cx in range(floori(minf(p.x, q.x) / 40.0), floori(maxf(p.x, q.x) / 40.0) + 1):
			for cz in range(floori(minf(p.y, q.y) / 40.0) - 1, floori(maxf(p.y, q.y) / 40.0) + 1):
				var k := Vector2i(cx, cz)
				if not grid.has(k):
					grid[k] = []
				grid[k].append(si)
	return {"state": "ready", "segs": segs, "roads": roads, "grid": grid, "heads": [], "i": 0, "j": 0}


func _run() -> void:
	await process_frame
	hz = Engine.physics_ticks_per_second
	for a in ["accelerate", "brake", "steer_left", "steer_right", "handbrake"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
	game = FakeGame.new()
	root.add_child(game)
	game.tiles["0_0"] = make_tile()
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3000, 1, 3000)
	cs.shape = bs
	floor_body.add_child(cs)
	floor_body.position = Vector3(400, -0.5, 400)
	game.add_child(floor_body)
	game.cam = Camera3D.new()
	game.add_child(game.cam)
	game.cam.position = Vector3(400, 30, 560)
	game.cam.current = true

	# the player's car and the player, parked well away from the fights (in the car: not a target on foot)
	var car = Car.new()
	game.car = car
	game.add_child(car)
	car.collision_mask = Layers.SOLID
	car.place(Vector3(-300, 0.6, 0), Vector3(0, 0, 1))
	var p := Player.new()
	game.player = p
	game.add_child(p)
	p.setup(game)
	var ce := CarEntry.new()
	game.car_entry = ce
	game.add_child(ce)
	ce.setup(game)
	ce.start_in_car()

	var tr := Traffic.new()
	tr.name = "Traffic"
	tr.max_cars = 0
	game.traffic = tr
	game.add_child(tr)
	tr.setup(game)
	var rd := Ragdoll.new()
	rd.name = "Ragdolls"
	game.add_child(rd)
	rd.setup(game)
	game.ragdolls = rd
	melee = Melee.new()
	melee.name = "Melee"
	game.add_child(melee)
	game.melee = melee
	melee.setup(game)
	var wp := Weapons.new()
	wp.name = "Weapons"
	game.add_child(wp)
	game.weapons = wp
	wp.setup(game)
	wp.blood_override = 0
	crews = Crews.new()
	crews.name = "Crews"
	game.add_child(crews)
	game.crews = crews
	crews.setup(game)
	check("uses_game_melee", crews.melee == melee)
	check("player_is_fighter", melee.player_id >= 0)

	var log := {"defeated": [], "arrived": [], "waves": [], "down": 0, "blocked": []}
	crews.crew_defeated.connect(func(n: String) -> void: log.defeated.append(n))
	crews.crew_arrived.connect(func(n: String) -> void: log.arrived.append(n))
	crews.wave_started.connect(func(n: String, w: int) -> void: log.waves.append([n, w]))
	crews.member_down.connect(func(_n: String, _h: int) -> void: log.down += 1)
	crews.van_blocked.connect(func(n: String) -> void: log.blocked.append(n))

	# ---- 1. arrival by van ----
	var goal := Vector3(360, 0, 498.25)
	var sent: int = crews.spawn_crew("lantern_boys", 3, goal, "melee", {"van_from": Vector3(160, 0, 498.25)})
	check("van_sent", sent == 3 and crews.vans("lantern_boys").size() == 1 and crews.alive("lantern_boys") == 3,
		"%d sent, %d vans, %d alive" % [sent, crews.vans("lantern_boys").size(), crews.alive("lantern_boys")])
	var van: Node3D = crews.vans("lantern_boys")[0] if crews.vans("lantern_boys").size() > 0 else null
	var arrived_at := -1
	for k in hz * 60:
		await physics_frame
		if log.arrived.has("lantern_boys"):
			arrived_at = k
			break
	var van_d := 999.0
	if van != null:
		van_d = Vector2(van.global_position.x, van.global_position.z).distance_to(Vector2(goal.x, goal.z))
	check("van_arrives", arrived_at >= 0 and van_d < 16.0, "after %.1f s, van %.1f m from the fight point" % [arrived_at / float(hz), van_d])
	var outside: Array = crews.members("lantern_boys")
	var near_van := 0
	for h in outside:
		if van != null and crews.member_body(h).global_position.distance_to(van.global_position) < 6.0:
			near_van += 1
	check("crew_gets_out", outside.size() == 3 and near_van == 3, "%d out, %d by the van" % [outside.size(), near_van])
	check("lantern_look", outside.size() > 0 and String((crews.member_body(outside[0]).get_child(1) as Node).get("look").get("top", "")) == "#c8282d")
	await frames(60)
	# the player takes the parked van (traffic pools it) and traffic hands the same object out again as
	# someone else's van: crews must forget it, so clear() does not release the new owner's vehicle
	var other: Node3D = null
	if van != null:
		tr.release(van)
		other = tr.spawn_special("van", Vector3(700, 0, 498.25), Vector3(-1, 0, 0))
		other.stop_here()

	# ---- 2. two crews fight each other (fists), waves ----
	var teams_hit := {}
	melee.hit.connect(func(a: int, t: int, _d: float, _k: String) -> void:
		var ab = melee.body_of(a)
		var tb = melee.body_of(t)
		if ab != null and tb != null and ab.get("handle") != null and tb.get("handle") != null:
			teams_hit[crews.member_crew(ab.handle) + ">" + crews.member_crew(tb.handle)] = true)
	crews.spawn_waves("brook_end", [2, 2], goal + Vector3(4, 0, 4), "melee", {"next_at": 0, "hp": 45.0})
	check("wave_one", log.waves.size() == 1 and crews.alive("brook_end") == 2, "%d standing" % crews.alive("brook_end"))
	# the Gate Lads, by the pub door, and they get Nan Doreen out
	crews.spawn_crew("gate_lads", 4, goal + Vector3(0, 0, -9), "bystander")
	var col: int = crews.find_member("gate_lads", "col")
	var doreen: int = crews.find_member("gate_lads", "doreen")
	check("lads_named", col >= 0 and doreen >= 0 and crews.members("gate_lads").size() == 4)
	var exit_pt := goal + Vector3(-25, 0, -12)
	check("escort", crews.escort("gate_lads", ["col", "doreen"], exit_pt))
	var lads_fought := false
	var saw_stagger := false
	var removed_after_stagger := false
	var staggered := {}
	var ended := -1
	var mixed_fight := false
	for k in hz * 240:
		await physics_frame
		for h in crews.members("gate_lads"):
			if crews.member_fighter(h) >= 0:
				lads_fought = true
		for h in crews.members():
			if crews.member_state(h) == "stagger":
				saw_stagger = true
				staggered[h] = true
		for h in staggered:
			if crews.member_state(h) == "":
				removed_after_stagger = true
		if teams_hit.has("lantern_boys>brook_end") and teams_hit.has("brook_end>lantern_boys"):
			mixed_fight = true
		if not log.defeated.is_empty() and ended < 0:
			ended = k
		if ended >= 0 and k > ended + hz * 12:
			break
		if k % (hz * 30) == hz * 10:
			var info := []
			for h in crews.members():
				if crews.member_crew(h) != "gate_lads":
					info.append("%s:%s/%s@%s" % [crews.member_crew(h).left(4), crews.member_state(h), melee.state_of(crews.member_fighter(h)), crews.member_body(h).global_position.snapped(Vector3.ONE * 0.1)])
			print("  fight at %d s: %s" % [k / hz, info])
	print("fight: hits %s, waves %s, downs %d, defeated %s after %.1f s; lantern %d, brook %d standing" % [teams_hit.keys(), log.waves, log.down, log.defeated, ended / float(hz), crews.alive("lantern_boys"), crews.alive("brook_end")])
	check("crews_fight_each_other", mixed_fight, str(teams_hit.keys()))
	check("second_wave", log.waves.size() >= 2, str(log.waves))
	check("knockouts", log.down >= 2, "%d down" % log.down)
	check("defeat_signal", log.defeated.size() == 1 and (log.defeated[0] == "lantern_boys" or log.defeated[0] == "brook_end"), str(log.defeated))
	if log.defeated.size() > 0:
		var lost: String = log.defeated[0]
		check("defeated_none_standing", crews.alive(lost) == 0 and crews.is_defeated(lost))
		if lost == "brook_end":
			check("defeat_after_last_wave", log.waves.size() == 2)
	check("down_then_stagger_off", saw_stagger and removed_after_stagger)
	check("gate_lads_never_fight", not lads_fought)
	var dpos: Vector3 = crews.member_body(doreen).global_position if doreen >= 0 and crews.member_body(doreen) != null else Vector3.INF
	check("doreen_got_out", dpos.distance_to(exit_pt) < 2.5, "%.1f m from the corner" % dpos.distance_to(exit_pt))
	check("melee_slots_free_after", melee.fighter_ids().size() <= 1 + crews.alive("lantern_boys") + crews.alive("brook_end"), "%d fighters" % melee.fighter_ids().size())

	# a misspelt crew clears nothing
	var before: int = crews.members().size()
	crews.clear("lantren_boys")
	check("clear_unknown_keeps_all", before > 0 and crews.members().size() == before and crews.members("lantren").is_empty(),
		"%d before, %d after" % [before, crews.members().size()])
	# Big Col's minibus blocks a Brook End van on the road
	crews.clear()
	await frames(5)
	check("pooled_van_forgotten", other != null and other == van and tr.cars.has(other),
		"same object reused %s, still in traffic %s" % [other == van, tr.cars.has(other) if other != null else false])
	if other != null and tr.cars.has(other):
		tr.release(other)
	var block_at := Vector3(560, 0, 500)
	var bus: Node3D = crews.block_road(block_at, PI / 2, "brook_end")
	crews.spawn_crew("brook_end", 2, Vector3(800, 0, 498.25), "melee", {"van_from": Vector3(300, 0, 498.25)})
	for k in hz * 40:
		await physics_frame
		if not log.blocked.is_empty() and log.arrived.count("brook_end") > 0:
			break
	var bv: Array = crews.vans("brook_end")
	check("van_blocked", log.blocked.has("brook_end") and bus != null, str(log.blocked))
	crews.clear()
	await frames(5)
	check("clear_all", crews.members().is_empty() and crews.vans().is_empty() and tr.cars.size() == 0, "%d traffic cars left" % tr.cars.size())

	# ---- 4. Kit and Mags follow the player on foot ----
	ce.start_on_foot(Vector3(200, 0.05, 300), 0.0)
	await frames(10)
	crews.spawn_crew("player_crew", 2, Vector3(205, 0, 305), "follow")
	var kit: int = crews.find_member("player_crew", "kit")
	var mags: int = crews.find_member("player_crew", "mags")
	check("friends_spawned", kit >= 0 and mags >= 0)
	p.place(Vector3(230, 0.05, 300), 0.0)
	for k in 6:
		await frames(hz * 2)
		print("  follow at %d s: kit %s %s, mags %s %s, player %s" % [(k + 1) * 2, crews.member_state(kit), crews.member_body(kit).global_position.snapped(Vector3.ONE * 0.1), crews.member_state(mags), crews.member_body(mags).global_position.snapped(Vector3.ONE * 0.1), p.global_position.snapped(Vector3.ONE * 0.1)])
	var kd: float = crews.member_body(kit).global_position.distance_to(p.global_position) if kit >= 0 else 999.0
	var md: float = crews.member_body(mags).global_position.distance_to(p.global_position) if mags >= 0 else 999.0
	check("friends_follow", kd < 6.0 and md < 6.0, "Kit %.1f m, Mags %.1f m from the player" % [kd, md])
	check("friends_not_defeated", log.defeated.size() == 1)
	crews.clear()
	ce.start_in_car()
	await frames(5)

	# ---- 5. guns: Brice's men shoot in ranged mode; nobody shoots with fists_only ----
	var shots0: int = wp.shots_fired
	crews.spawn_crew("brice", 2, Vector3(400, 0, 300), "ranged", {"post": Vector3(400, 0, 300)})
	crews.spawn_crew("havisham", 1, Vector3(400, 0, 322), "melee", {"hp": 400.0, "post": Vector3(400, 0, 322)})
	await frames(hz * 4)
	var shots1: int = wp.shots_fired
	check("ranged_fires", shots1 > shots0, "%d shots, %d hits" % [shots1 - shots0, wp.hits_landed])
	crews.clear()
	await frames(5)
	crews.fists_only = true
	crews.spawn_crew("brice", 2, Vector3(400, 0, 300), "ranged", {"post": Vector3(400, 0, 300)})
	crews.spawn_crew("havisham", 1, Vector3(400, 0, 322), "melee", {"hp": 400.0, "post": Vector3(400, 0, 322)})
	await frames(hz * 4)
	check("fists_only_no_shots", wp.shots_fired == shots1, "%d shots" % (wp.shots_fired - shots1))
	crews.clear()
	crews.fists_only = false
	await frames(5)

	# ---- 5b. robustness ----
	# Col walks Nan Doreen out at her pace (side by side, not Col racing ahead)
	crews.spawn_crew("gate_lads", 2, Vector3(500, 0, 200), "bystander", {"members": ["col", "doreen"]})
	var col2: int = crews.find_member("gate_lads", "col")
	var dor2: int = crews.find_member("gate_lads", "doreen")
	crews.escort("gate_lads", ["col", "doreen"], Vector3(500, 0, 230))
	await frames(hz * 8)
	var gap := 99.0
	if col2 >= 0 and dor2 >= 0:
		var cp: Vector3 = crews.member_body(col2).global_position
		var dp: Vector3 = crews.member_body(dor2).global_position
		gap = absf(cp.z - dp.z)
	check("escort_same_pace", gap < 1.0, "Col %.1f m ahead of Doreen" % gap)
	crews.clear()
	await frames(5)
	# main.gd's melee.clear_all() (teleport) drops the crew fighters behind crews.gd's back: they must not stay
	# frozen on a dead fighter id, and must not remove somebody else's fighter later
	crews.spawn_crew("lantern_boys", 2, Vector3(600, 0, 100), "melee", {"hp": 400.0})
	crews.spawn_crew("brook_end", 2, Vector3(603, 0, 100), "melee", {"hp": 400.0})
	await frames(hz * 2)
	var in_fight := 0
	for h in crews.members():
		if crews.member_fighter(h) >= 0:
			in_fight += 1
	melee.clear_all()
	var someone: int = melee.spawn_fighter(Vector3(-500, 0.1, -500), "mission_x", {}, {"ai": false})
	await frames(hz * 2)
	var stale := 0
	var back := 0
	for h in crews.members():
		var fid: int = crews.member_fighter(h)
		if fid >= 0:
			if melee.body_of(fid) != crews.member_body(h):
				stale += 1
			else:
				back += 1
	check("melee_clear_all_resync", in_fight >= 2 and stale == 0 and back >= 2, "%d fought, %d stale, %d back in" % [in_fight, stale, back])
	crews.clear()
	await frames(3)
	check("other_fighter_untouched", someone >= 0 and melee.body_of(someone) != null and melee.fighter_ids("mission_x").size() == 1)
	melee.remove_fighter(someone)
	# a mission that awaits crew_defeated and then clears everything, from inside the signal
	var cleared_in_signal := [false]
	crews.crew_defeated.connect(func(_n: String) -> void:
		crews.clear()
		cleared_in_signal[0] = true, CONNECT_ONE_SHOT)
	crews.spawn_crew("brook_end", 1, Vector3(600, 0, 100), "melee", {"hp": 5.0})
	crews.spawn_crew("lantern_boys", 2, Vector3(602, 0, 100), "melee", {"hp": 400.0})
	for k in hz * 40:
		await physics_frame
		if cleared_in_signal[0]:
			break
	await frames(hz)
	check("clear_inside_defeat_signal", cleared_in_signal[0] and crews.members().is_empty())
	crews.clear()
	# Kit and Mags both down is not a "defeat" (they get up)
	var d0: int = log.defeated.size()
	crews.spawn_crew("player_crew", 2, Vector3(600, 0, 150), "guard")
	for h in crews.members("player_crew"):
		crews.member_body(h).take_hit(500.0, Vector3.ZERO, Vector3.FORWARD, null)
	await frames(hz)
	check("friends_down_not_defeated", log.defeated.size() == d0 and not crews.is_defeated("player_crew"), str(log.defeated))
	await frames(hz * 6)
	var up := 0
	for h in crews.members("player_crew"):
		if crews.member_state(h) == "free" or crews.member_state(h) == "fight":
			up += 1
	check("friends_get_up", up == 2, "%d up" % up)
	crews.clear()
	await frames(5)

	# ---- 6. crew switch: Sam (inside, on foot) and Kit (outside, the van) ----
	var sw := CrewSwitch.new()
	sw.name = "CrewSwitch"
	game.add_child(sw)
	var sam_at := Vector3(-260, 0.05, 20)
	var ok: bool = sw.setup({"id": "sam", "kind": "foot", "pos": sam_at, "yaw": 0.0},
		{"id": "kit", "kind": "car", "pos": Vector3(-300, 0.6, 0), "yaw": 0.0, "style": "van", "goal": Vector3(-300, 0, 70)}, game)
	await frames(5)
	check("switch_setup", ok and sw.controlled() == 0 and sw.controlled_id() == "sam" and ce.camera_on_foot()
		and p.global_position.distance_to(sam_at) < 1.0 and car.style == "van", "on foot %s, car %s" % [ce.camera_on_foot(), car.style])
	check("kit_on_ai", car.auto_input and car.driver_present)
	var z0: float = car.global_position.z
	await frames(hz * 10)
	var z1: float = car.global_position.z
	check("kit_drives_to_goal", z1 - z0 > 20.0 and absf(car.global_position.x + 300.0) < 6.0, "van moved %.1f m along z, x %.1f" % [z1 - z0, car.global_position.x])
	await frames(hz * 10)
	check("kit_stops_at_goal", car.linear_velocity.length() < 1.0 and car.global_position.distance_to(Vector3(-300, car.global_position.y, 70)) < 12.0,
		"%.1f m/s, %.1f m from the goal" % [car.linear_velocity.length(), car.global_position.distance_to(Vector3(-300, car.global_position.y, 70))])
	var sam_now: Vector3 = p.global_position
	var sig := []
	sw.switched.connect(func(i: int, id: String) -> void: sig.append([i, id]))
	var s1: bool = sw.switch()
	await frames(3)
	var stand: Node3D = sw.standin_body(0)
	check("switch_to_kit", s1 and sw.controlled() == 1 and ce.driving() and not ce.camera_on_foot() and not car.auto_input
		and sig.size() == 1 and sig[0][1] == "kit", "driving %s, auto %s" % [ce.driving(), car.auto_input])
	check("sam_standin", stand != null and stand.global_position.distance_to(sam_now) < 1.0 and crews.find_member("player_crew", "sam") >= 0)
	# the player drives Kit's van a little (input is the player's now)
	var s2: bool = sw.switch()
	await frames(3)
	check("switch_back_to_sam", s2 and sw.controlled() == 0 and ce.camera_on_foot() and sw.standin_body(0) == null
		and p.global_position.distance_to(sam_now) < 1.5 and crews.find_member("player_crew", "sam") < 0, "player %.1f m from Sam's spot" % p.global_position.distance_to(sam_now))
	check("kit_back_on_ai", car.auto_input and car.driver_present)
	sw.clear()
	check("switch_clear", not car.auto_input and sw.controlled() == -1)
	# clear() when the switch is not running leaves the car alone (main calls it on every menu return)
	car.auto_input = true
	car.brake_hold = true
	sw.clear()
	check("idle_clear_leaves_car", car.auto_input and car.brake_hold)
	car.auto_input = false
	car.brake_hold = false
	# Sam walks to the van and gets in: the AI hands over, and K does nothing until the mission sets up again
	sw.setup({"id": "sam", "kind": "foot", "pos": sam_at, "yaw": 0.0},
		{"id": "kit", "kind": "car", "goal": Vector3(-300, 0, 70)}, game)
	await frames(5)
	ce.start_in_car()
	await frames(3)
	check("sam_joins_kit", not car.auto_input and not sw.can_switch() and not sw.switch() and ce.driving()
		and crews.find_member("player_crew", "sam") < 0, "auto %s, can_switch %s" % [car.auto_input, sw.can_switch()])
	sw.clear()
	check("switch_clear_after_join", not car.auto_input and sw.controlled() == -1)

	print("TEST crews_test %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)
