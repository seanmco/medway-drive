extends SceneTree
## Headless test of the player's health (scripts/player_health.gd) with the real weapons, melee, wanted and player modules
## on empty ground; the police, the car and main.gd are stand-ins.
##   godot --headless --path . --script res://tools/player_health_test.gd
## Set APPDATA to an empty folder first to leave the player's settings alone. A few seconds; no window, no map.
## Prints "TEST player_health PASS/FAIL (n failed)".

const Health = preload("res://scripts/player_health.gd")
const Weapons = preload("res://scripts/weapons.gd")
const Melee = preload("res://scripts/melee.gd")
const Wanted = preload("res://scripts/wanted.gd")
const Player = preload("res://scripts/player.gd")
const Layers = preload("res://scripts/layers.gd")

const O := Vector3(40000.0, 0.0, 40000.0)
const DT := 1.0 / 60.0


class FakeGame extends Node3D:
	var playing := true
	var car: Node3D
	var cam: Camera3D
	var player: CharacterBody3D
	var car_entry: Node
	var weapons: Node
	var melee: Node
	var wanted: Node
	var police: Node
	var police_armed: Node
	var car_weapons: Node
	var missions: Node
	var hud: Control


class FakeEntry extends Node:
	var in_car := false
	var boat := false
	func driving() -> bool: return in_car
	func in_boat() -> bool: return boat
	func camera_on_foot() -> bool: return not in_car


class FakePolice extends Node:
	var foot := 0
	var _bust_t := 0.0
	func foot_count() -> int: return foot


class FakeArmed extends Node:
	signal tyre_shot(wheel: int)
	var out := false
	var sees := false
	var held := false
	func active() -> bool: return out
	func sees_player() -> bool: return sees
	func surrendering() -> bool: return held


class FakeCarWeapons extends Node:
	signal took_hit(amount: float, point: Vector3, attacker: Node, kind: String)


class FakeMissions extends Node:
	var active := {}


var fails := 0
var g: FakeGame
var wp: Node
var ml: Node
var w: Node
var ph: Node
var foe: CharacterBody3D


func check(n: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [n, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func near(a: float, b: float, e := 0.6) -> bool:
	return absf(a - b) <= e


func run(secs: float) -> void:
	for i in roundi(secs / DT):
		ph.tick(DT)


func _initialize() -> void:
	_run.call_deferred()


func setup() -> void:
	g = FakeGame.new()
	root.add_child(g)
	g.cam = Camera3D.new()
	g.add_child(g.cam)
	g.car = Node3D.new()
	g.add_child(g.car)
	g.hud = Control.new()
	g.hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.add_child(g.hud)
	g.hud.add_child(Label.new())
	g.car_entry = FakeEntry.new()
	g.police = FakePolice.new()
	g.police_armed = FakeArmed.new()
	g.car_weapons = FakeCarWeapons.new()
	g.missions = FakeMissions.new()
	for n: Node in [g.car_entry, g.police, g.police_armed, g.car_weapons, g.missions]:
		g.add_child(n)
	g.player = Player.new()
	g.add_child(g.player)
	g.player.setup(g)
	g.player.global_position = O
	g.player.set_physics_process(false)
	ml = Melee.new(); g.add_child(ml); g.melee = ml; ml.setup(g)
	ml.set_physics_process(false)
	w = Wanted.new(); g.add_child(w); g.wanted = w; w.setup(g)
	w.set_process(false)
	wp = Weapons.new(); g.add_child(wp); g.weapons = wp; wp.setup(g)
	wp.blood_override = 0
	wp.player_down.connect(func() -> void:       # as main.gd _on_player_down()
		w.clear()
		wp.heal_player())
	foe = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = CapsuleShape3D.new()
	foe.add_child(cs)
	foe.collision_layer = Layers.PEOPLE
	g.add_child(foe)
	foe.global_position = O + Vector3(10, 0, 0)
	g.cam.global_position = O + Vector3(0, 3, 4)      # looks along -Z: +X is to the right
	ph = Health.new()
	g.add_child(ph)
	ph.setup(g)
	ph.process_mode = Node.PROCESS_MODE_DISABLED      # only tick() moves it on here


func reset() -> void:
	g.missions.active = {}
	g.car_entry.in_car = false
	g.car_entry.boat = false
	w._seen_at = -100.0
	g.police.foot = 0
	g.police._bust_t = 0.0
	g.police_armed.out = false
	g.police_armed.sees = false
	g.police_armed.held = false
	g.cam.global_basis = Basis.IDENTITY
	w.clear()
	wp.take_weapons()
	ph._reduced = false
	ph.restore()
	ph._since = 100.0
	run(4.0)


func _run() -> void:
	setup()
	for i in 3:
		await physics_frame
	t_sleep()
	await t_real_shot()
	t_one_figure()
	t_recovery()
	t_fair()
	t_story()
	t_sides()
	await t_car()
	t_no_strobe()
	t_bar()
	t_layout()
	t_cost()
	print("TEST player_health %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


func t_sleep() -> void:
	reset()
	check("asleep_at_full_health", not ph.is_processing() and not ph.bar.visible and not ph.arc.visible)
	wp._hurt_player(5.0)
	check("a_hit_wakes_it", ph.is_processing())
	run(10.0 + 3.0)
	check("asleep_again", wp.player_hp == 100.0 and not ph.is_processing() and not ph.bar.visible, "hp %.1f" % wp.player_hp)


## A real round from the right, through weapons.gd's own ray.
func t_real_shot() -> void:
	reset()
	await physics_frame
	wp._rng.seed = 3
	var from := O + Vector3(3.0, 1.2, 0.0)      # near enough for the carbine's spread never to miss
	var r: Dictionary = wp.fire(foe, from, Vector3.LEFT, "carbine")
	ph.tick(DT)
	ph.tick(DT)
	var a: float = ph.arc.rotation
	check("real_shot_hurts_and_flashes", r.get("target") == g.player and near(ph.hp(), 76.0) and ph.arc.visible and near(a, PI / 2, 0.05),
		"hp %.0f, arc %.0f degrees" % [ph.hp(), rad_to_deg(a)])
	# the shot that puts him down: healed, and no flash pointing at where he used to be
	reset()
	wp.player_hp = 10.0
	var downs := [0]
	wp.player_down.connect(func() -> void: downs[0] += 1, CONNECT_ONE_SHOT)
	await physics_frame
	wp._clock += 5.0
	wp.fire(foe, from, Vector3.LEFT, "carbine")
	ph.tick(DT)
	check("down_heals_and_ends_the_flash", downs[0] == 1 and ph.hp() == 100.0 and ml.health(ml.player_id) == 100.0 and not ph.arc.visible, "hp %.0f" % ph.hp())


func t_one_figure() -> void:
	reset()
	wp._hurt_player(24.0)
	ph.tick(DT)
	var a: float = ml.health(ml.player_id)
	var me: Dictionary = ml._f[ml.player_id]
	ml._damage(me, 12.0, Vector3.FORWARD, false)
	ph.tick(DT)
	check("guns_and_fists_one_figure", near(a, 76.0, 0.01) and near(wp.player_hp, 64.0, 0.01) and near(ml.health(ml.player_id), 64.0, 0.01),
		"%.0f after the shot, %.0f after the punch" % [a, wp.player_hp])
	ph.hurt(4.0, O + Vector3(0, 0, 5))
	ph.tick(DT)
	check("hurt_goes_through_weapons", near(ph.hp(), 60.0, 0.01))
	var downs := [0]
	var cb := func() -> void: downs[0] += 1
	wp.player_down.connect(cb)
	ml._damage(me, 90.0, Vector3.FORWARD, false)
	ph.tick(DT)
	var low: float = ph.hp()
	for i in 300:                     # 5 s: on the floor, then up again
		ml._step(me, DT)
		ph.tick(DT)
	wp.player_down.disconnect(cb)
	check("fists_only_floor_him", downs[0] == 0 and low == 0.0 and near(wp.player_hp, 40.0, 0.01) and near(ml.health(ml.player_id), 40.0, 0.01),
		"up again with %.0f" % wp.player_hp)
	# shot down with bruises: up again with everything
	reset()
	ml._damage(me, 30.0, Vector3.FORWARD, false)
	ph.tick(DT)
	wp._hurt_player(90.0)
	ph.tick(DT)
	check("down_heals_the_bruises_too", ph.hp() == 100.0, "%.0f" % ph.hp())
	# not in melee.gd's list: a shot still costs what it costs
	reset()
	var id: int = ml.player_id
	ml.player_id = -1
	ph.tick(DT)
	wp._hurt_player(24.0)
	ph.tick(DT)
	check("no_fists_no_double_count", near(ph.hp(), 76.0, 0.01), "%.0f" % ph.hp())
	ml.player_id = id
	ph.restore()
	check("restore", wp.player_hp == 100.0 and ml.health(ml.player_id) == 100.0)


func t_recovery() -> void:
	reset()
	wp._hurt_player(48.0)
	run(7.7)
	var before: float = ph.hp()
	run(5.3)
	var after: float = ph.hp()
	check("waits_8_s_then_4_a_second", near(before, 52.0, 0.01) and near(after, 72.0, 1.5), "%.1f at 7.7 s, %.1f at 13 s" % [before, after])
	run(12.0)
	check("all_the_way_when_not_wanted", ph.hp() == 100.0)
	# wanted: only to the cap
	reset()
	w.set_level(4)
	wp._hurt_player(72.0)
	run(40.0)
	check("wanted_stops_at_the_cap", near(ph.hp(), Health.CAP_WANTED, 0.01), "%.1f" % ph.hp())
	wp.player_hp = 90.0
	run(20.0)
	check("cap_takes_nothing_away", near(ph.hp(), 90.0, 0.01))
	# danger holds it
	for how in ["officer_sees", "surrendering", "officer_on_foot", "boxed_in", "seen_from_a_car"]:
		reset()
		w.set_level(2)
		wp._hurt_player(72.0)
		g.police_armed.out = how == "officer_sees" or how == "surrendering"
		g.police_armed.sees = how == "officer_sees"
		g.police_armed.held = how == "surrendering"
		g.police.foot = 1 if how == "officer_on_foot" else 0
		g.police._bust_t = 1.0 if how == "boxed_in" else 0.0
		if how == "seen_from_a_car":
			w.note_seen(O)
		run(20.0)
		check("none_while_" + how, near(ph.hp(), 28.0, 0.01), "%.1f" % ph.hp())
	# shots near him count even when they miss; far ones and his own do not
	for c in [["near_shots", foe, 30.0, false], ["far_shots", foe, 200.0, true], ["his_own_shots", g.player, 0.0, true]]:
		reset()
		wp._hurt_player(50.0)
		for i in 5:
			wp.shot.emit(c[1], O + Vector3(c[2], 0, 0), O)
			run(4.0)
		check(c[0], (ph.hp() > 60.0) == bool(c[3]), "%.1f after 20 s" % ph.hp())


## Level 4, section 1 of the plan: 12 to 20 s in the open, so a 24 point round about every 3 s.
func t_fair() -> void:
	var lasted := []
	for start in [100.0, Health.CAP_WANTED]:
		reset()
		w.set_level(4)
		wp.player_hp = start
		ph.tick(DT)
		var n := [0, false]
		var cb := func() -> void: n[1] = true
		wp.player_down.connect(cb)
		while not n[1] and n[0] < 20:
			n[0] += 1
			wp._hurt_player(24.0)
			run(3.0)
		wp.player_down.disconnect(cb)
		lasted.append(n[0])
	check("recovery_does_not_disarm_the_police", lasted == [5, 3], "down after %d rounds from full, %d from the cap" % lasted)


func t_story() -> void:
	reset()
	g.missions.active = {"kind": "story"}
	wp._hurt_player(30.0)
	ml._damage(ml._f[ml.player_id], 10.0, Vector3.FORWARD, false)
	run(30.0)
	check("story_keeps_its_rules", near(wp.player_hp, 70.0, 0.01) and near(ml.health(ml.player_id), 90.0, 0.01) and near(ph.hp(), 70.0, 0.01),
		"guns %.0f, fists %.0f after 30 s" % [wp.player_hp, ml.health(ml.player_id)])
	w.set_level(2)
	w.clear()
	check("story_heals_on_escape", wp.player_hp == 100.0)
	wp._hurt_player(20.0)
	g.missions.active = {}
	ph.tick(DT)
	check("free_roam_takes_the_lower", near(wp.player_hp, 80.0, 0.01) and near(ml.health(ml.player_id), 80.0, 0.01))
	w.set_level(2)
	w.clear()
	ph.tick(DT)
	check("free_roam_escape_is_slow", ph.hp() < 81.0)
	reset()
	g.missions.active = {"kind": "side"}
	wp._hurt_player(30.0)
	run(12.0)
	check("side_job_recovers", ph.hp() > 80.0)


func t_sides() -> void:
	var at := O
	var bad := []
	var cam := Basis.IDENTITY
	for c in [["ahead", Vector3(0, 0, -9), 0.0], ["right", Vector3(9, 0, 0), 90.0], ["behind", Vector3(0, 0, 9), 180.0], ["left", Vector3(-9, 0, 0), -90.0]]:
		var a: float = rad_to_deg(Health.side_angle(at + c[1], at, cam))
		if absf(wrapf(a - c[2], -180.0, 180.0)) > 0.1:
			bad.append([c[0], a])
	# the camera turned right by a quarter: what was on the right is ahead, also when it looks steeply down
	var turned := Basis(Vector3.UP, -PI / 2) * Basis(Vector3.RIGHT, -1.2)
	var b: float = rad_to_deg(Health.side_angle(at + Vector3(9, 0, 0), at, turned))
	if absf(b) > 0.1:
		bad.append(["turned", b])
	var down: float = rad_to_deg(Health.side_angle(at + Vector3(9, 0, 0), at, Basis(Vector3.RIGHT, -PI / 2)))
	if absf(down - 90.0) > 0.1:
		bad.append(["straight_down", down])
	check("points_at_the_attacker", bad.is_empty(), str(bad))
	reset()
	ph.hurt(24.0, O + Vector3(9, 0, 0))
	run(0.1)
	var r0: float = ph.arc.rotation
	g.cam.global_basis = Basis(Vector3.UP, -PI / 2)
	ph.tick(DT)
	check("follows_the_camera", near(r0, PI / 2, 0.01) and near(ph.arc.rotation, 0.0, 0.01))
	# fists too
	reset()
	var id: int = ml.spawn_fighter(O + Vector3(0, 0, 1), "test")
	ml.hit.emit(id, ml.player_id, 12.0, "punch")
	run(0.1)
	check("fist_flashes", ph.arc.visible and near(absf(ph.arc.rotation), PI, 0.05))
	ml.remove_fighter(id)
	var s: Array = [Health.strength(2.5), Health.strength(12.0), Health.strength(24.0), Health.strength(36.0)]
	check("scales_with_damage", s[0] < s[1] and s[1] < s[2] and s[2] < s[3] and s[3] == 1.0, "2.5, 12, 24, 36 points: %.2f %.2f %.2f %.2f" % s)


func t_car() -> void:
	reset()
	g.car_entry.in_car = true
	g.car.global_position = O + Vector3(50, 0, 0)
	await physics_frame
	wp.shot.emit(foe, O + Vector3(50, 0, 30), O + Vector3(50, 1, 2))      # from behind, ends on the roof
	g.car_weapons.took_hit.emit(2.5, O + Vector3(50, 1, -1), null, "gun")
	run(0.1)
	check("car_hit_flashes", ph.arc.visible and near(absf(ph.arc.rotation), PI, 0.01) and ph.hp() == 100.0, "%.0f degrees" % rad_to_deg(ph.arc.rotation))
	reset()
	g.car_entry.in_car = true
	await physics_frame
	wp.shot.emit(foe, O + Vector3(20, 0, 0), O + Vector3(48, 0, 0))
	g.police_armed.tyre_shot.emit(1)
	run(0.1)
	check("tyre_hit_flashes", ph.arc.visible and near(ph.arc.rotation, -PI / 2, 0.01))
	reset()
	await physics_frame
	g.car_weapons.took_hit.emit(2.5, O, null, "gun")
	run(0.1)
	check("empty_car_does_not", not ph.arc.visible)
	g.car_entry.in_car = true
	g.car_entry.boat = true
	g.car_weapons.took_hit.emit(2.5, O, null, "gun")
	run(0.1)
	check("car_hit_from_a_boat_does_not", not ph.arc.visible)
	# a car that is known to have done it, in the tick of somebody else's shot
	reset()
	g.car_entry.in_car = true
	var other := Node3D.new()
	g.add_child(other)
	other.global_position = O + Vector3(80, 0, 0)
	await physics_frame
	wp.shot.emit(foe, O + Vector3(50, 0, 30), O)
	g.car_weapons.took_hit.emit(8.0, O + Vector3(50, 1, 0), other, "ram")
	run(0.1)
	check("known_attacker_wins", near(ph.arc.rotation, PI / 2, 0.01))
	other.queue_free()


## Twenty hits a second from all round, for ten seconds: how often does the screen get brighter?
func t_no_strobe() -> void:
	for red in [false, true]:
		reset()
		ph._reduced = red
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var rises := 0
		var going_up := false
		var last := 0.0
		var top := 0.0
		var starts: int = ph.brightenings
		for i in 600:
			if i % 3 == 0:
				ph._flash(O + Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * 9.0, rng.randf_range(3.0, 40.0))
			ph.tick(DT)
			var l: float = ph.arc.modulate.a
			if l > last + 0.0001 and not going_up:
				rises += 1
			going_up = l > last + 0.0001 or (going_up and l == last)
			last = l
			top = maxf(top, l)
		var most := 7 if red else 17
		check("no_strobe_reduced" if red else "no_strobe", rises <= most and ph.brightenings - starts <= most and top <= (0.26 if red else 0.71),
			"%d times in 10 s, brightest %.2f" % [rises, top])
	# one burst from one side is one flash
	reset()
	var n: int = ph.brightenings
	for i in 3:
		ph._flash(O + Vector3(9, 0, 0), 24.0)
		run(0.15)
	check("burst_is_one_flash", ph.brightenings - n == 1)
	run(1.5)
	check("flash_goes", not ph.arc.visible)
	# a hit after the flash has gone is never lost, also with the slow setting and at full health (a car hit)
	for red in [false, true]:
		reset()
		ph._reduced = red
		n = ph.brightenings
		ph._flash(O + Vector3(9, 0, 0), 24.0)
		run(1.25)
		ph._flash(O + Vector3(9, 0, 0), 24.0)
		run(0.8)
		check("next_hit_shown_reduced" if red else "next_hit_shown", ph.brightenings - n == 2 and ph.arc.visible)
	# seven pellets in one tick: one flash, stronger than one pellet's
	reset()
	n = ph.brightenings
	for i in 7:
		ph._flash(O + Vector3(9, 0, 0), 15.0)
	run(0.15)
	check("pellets_are_one_strong_flash", ph.brightenings - n == 1 and near(ph.arc.modulate.a, Health.PEAK, 0.01), "%.2f" % ph.arc.modulate.a)
	reset()
	# the second attacker, from the other side, is still shown
	ph._flash(O + Vector3(9, 0, 0), 24.0)
	run(0.1)
	ph._flash(O + Vector3(-9, 0, 0), 24.0)
	run(0.7)
	check("other_side_shown_next", near(ph.arc.rotation, -PI / 2, 0.01) and ph.arc.visible)


func t_bar() -> void:
	reset()
	wp.give_weapon("pistol", 12)
	run(0.5)
	var armed: bool = ph.bar.visible and ph.bar.modulate.a == 1.0
	var slept: bool = not ph.is_processing()
	wp.take_weapons()
	run(1.0)
	var still: bool = ph.bar.visible
	run(3.0)
	check("bar_armed_then_fades", armed and slept and still and not ph.bar.visible and not ph.is_processing())
	w.set_level(1)
	run(0.5)
	var wanted: bool = ph.bar.visible
	w.clear()
	run(4.0)
	check("bar_wanted_then_fades", wanted and not ph.bar.visible)
	wp._hurt_player(50.0)
	run(0.5)
	check("bar_hurt", ph.bar.visible and ph.bar.px == 75, "%d of 150 px" % ph.bar.px)


## The other gauges' places, as main.gd, weapons.gd, wanted.gd, mission_ui.gd and phone.gd set them.
func t_layout() -> void:
	var hit := []
	for s: Vector2 in [Vector2(1280, 720), Vector2(1600, 900), Vector2(1920, 1080), Vector2(2560, 1440)]:
		var b := Rect2(Vector2(Health.BAR_POS.x, s.y + Health.BAR_POS.y), Health.BAR_SIZE)
		var others := {
			"minimap": Rect2(s.x - 270, 18, 250, 250), "money": Rect2(s.x - 270, 276, 250, 34), "wanted": Rect2(s.x - 194, 64, 170, 40),
			"ammo": Rect2(s.x - 320, s.y - 120, 296, 30), "gun": Rect2(s.x - 240, s.y - 186, 210, 46), "nos": Rect2(s.x - 560, s.y - 168, 240, 150),
			"speed": Rect2(s.x - 300, s.y - 130, 270, 114), "hint": Rect2(22, s.y - 34, 578, 22), "phone": Rect2(20, 180, 380, 420),
			"subtitle": Rect2(s.x * 0.5 - 480, s.y - 170, 960, 78), "road": Rect2(s.x * 0.5 - 300, s.y - 80, 600, 54), "place": Rect2(20, 18, 300, 60)}
		for k: String in others:
			if b.intersects(others[k]):
				hit.append("%s at %d" % [k, int(s.x)])
		var far := Health.Arc.R_OUT * minf(s.x, s.y) / 900.0
		for k: String in ["minimap", "money", "wanted", "ammo", "gun"]:
			var r: Rect2 = others[k]
			var c := s * 0.5
			if c.clamp(r.position, r.end).distance_to(c) < far:
				hit.append("flash on %s at %d" % [k, int(s.x)])
	check("overlaps_nothing", hit.is_empty(), str(hit))
	var tw: float = ph.bar.get_theme_default_font().get_string_size("Health", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	check("label_fits", tw < 62.0, "%.0f px" % tw)
	check("flash_under_the_hud", ph.arc.get_index() == 0 and ph.bar.get_parent() == g.hud)


func t_cost() -> void:
	reset()
	wp._hurt_player(50.0)
	run(1.0)
	var objs := Performance.get_monitor(Performance.OBJECT_COUNT)
	var mem := OS.get_static_memory_usage()
	var t0 := Time.get_ticks_usec()
	for i in 2000:
		ph.tick(0.0001)
	var us := (Time.get_ticks_usec() - t0) / 2000.0
	var grew := OS.get_static_memory_usage() - mem
	check("cost_while_hurt", us < 60.0 and Performance.get_monitor(Performance.OBJECT_COUNT) == objs and grew < 4096,
		"%.1f us a frame, %d bytes more after 2000" % [us, grew])
