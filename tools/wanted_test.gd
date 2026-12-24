extends SceneTree
## Headless test of the 2.0.0 police module, without the game:
##   godot --headless --path . --script res://tools/wanted_test.gd
## Checks: the wanted level rises on crimes (unseen crimes capped, seen crimes doubled), holds while seen, drains
## when out of sight and reaches 0; the save file round-trips and an old save upgrades; police units spawn on the
## road for the level, chase, bust a stopped car and are released when you get away; weapons keep their cooldown,
## hit what they aim at, and the blood pool stays at 30 and obeys its gate.
## It never touches the real settings file or the real game save (SaveGame.path is redirected).

const Wanted = preload("res://scripts/wanted.gd")
const Police = preload("res://scripts/police.gd")
const Weapons = preload("res://scripts/weapons.gd")
const SaveGame = preload("res://scripts/savegame.gd")
const Layers = preload("res://scripts/layers.gd")


## Stand-in for main.gd: only what the modules read.
class FakeGame extends Node3D:
	var tiles := {}
	var playing := true
	var waiting_spawn := false
	var car: Node3D
	var cam: Camera3D
	var traffic: Node
	var wanted: Node
	var weapons: Node
	var daynight: Node
	var missions: Node
	var place_lbl: Label
	var player: Node3D
	var car_entry: Node


class FakeCE extends Node:
	func driving() -> bool:
		return false


class FakeCar extends RigidBody3D:
	var style := "civic"
	var paint := Color(-1, 0, 0)

	func set_style(s: String, col := Color(-1, 0, 0)) -> void:
		style = s
		paint = col

	func fwd() -> Vector3:
		return -global_transform.basis.z


class FakeDay extends Node:
	var hour := 13.0

	func set_hour(h: float) -> void:
		hour = h


class FakeMissions extends Node:
	var slot := 2
	var save := {"mission": 4, "checkpoint": 1, "money": 250, "done": ["home_again", "the_cone"], "time": "2000-01-01T00:00:00"}
	var active := {}

	func money() -> int:
		return int(save.money)

	func use_slot(n: int) -> void:
		slot = n

	func _set_money(v: int) -> void:
		save.money = v


class Target extends StaticBody3D:
	var hits := 0

	func take_hit(_dmg: float, _pos: Vector3, _dir: Vector3, _shooter: Node) -> bool:
		hits += 1
		return false


var fails := 0
var frame := 0
var g: FakeGame
var tr: Traffic
var pol: Node
var wep: Node
var target: Target


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


## The same small road network as tools/traffic_test.gd: a secondary east-west at z=500, a tertiary
## north-south at x=500, residential streets to the south.
func make_tile() -> Dictionary:
	var segs := PackedFloat32Array()
	var roads := []
	var grid := {}
	var lines := [
		[["A Street", "", "secondary", 7.0, 0, 2, false], [Vector2(100, 500), Vector2(900, 500)]],
		[["B Road", "", "tertiary", 7.0, 0, 2, false], [Vector2(500, 100), Vector2(500, 900)]],
		[["C Close", "", "residential", 6.0, 0, 2, false], [Vector2(300, 500), Vector2(300, 900)]],
		[["D Close", "", "residential", 6.0, 0, 2, false], [Vector2(700, 500), Vector2(700, 900)]],
		[["E Lane", "", "residential", 6.0, 0, 2, false], [Vector2(300, 900), Vector2(700, 900)]],
	]
	for ln in lines:
		var ri := roads.size()
		roads.append(ln[0])
		var a: Vector2 = ln[1][0]
		var b: Vector2 = ln[1][1]
		var n := int(a.distance_to(b) / 20.0)
		for i in n:
			var p := a.lerp(b, float(i) / n)
			var q := a.lerp(b, float(i + 1) / n)
			var si := segs.size() / TileBuilder.SEG
			# heights from the real ground, so cars on and off these made-up roads agree
			segs.append_array(PackedFloat32Array([p.x, p.y, q.x, q.y, ri, Terrain.height(p.x, p.y), Terrain.height(q.x, q.y)]))
			for cx in range(floori(minf(p.x, q.x) / 40.0), floori(maxf(p.x, q.x) / 40.0) + 1):
				for cz in range(floori(minf(p.y, q.y) / 40.0), floori(maxf(p.y, q.y) / 40.0) + 1):
					var k := Vector2i(cx, cz)
					if not grid.has(k):
						grid[k] = []
					grid[k].append(si)
	return {"state": "ready", "segs": segs, "roads": roads, "grid": grid, "heads": [], "i": 0, "j": 0}


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame == 1:
		test_wanted()
		test_save()
		setup_world()
	elif frame == 3:
		test_weapons()
		test_police()
		print("TEST wanted, police, weapons and save: %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
		quit(1 if fails > 0 else 0)
	return false


# ---------- wanted level ----------

func test_wanted() -> void:
	var w: Node = Wanted.new()
	root.add_child(w)
	w.set_process(false)
	w.setup(null)
	var changes := []
	w.level_changed.connect(func(l, _o): changes.append(l))
	var cleared := [0]
	w.cleared.connect(func(): cleared[0] += 1)
	var at := Vector3(10, 0, 10)
	w.report("hit_car", at)
	check("one bump is not wanted", w.level == 0, "heat %.0f" % w.heat)
	w.report("hit_car", at)
	check("two bumps give level 1", w.level == 1, "heat %.0f" % w.heat)
	for i in 6:
		w.report("hit_person", at)
	check("unseen crimes capped at level 2", w.level == 2, "level %d heat %.0f after 6 people knocked down unseen" % [w.level, w.heat])
	w.note_seen(at)
	w.report("kill", at)
	w.report("kill", at)
	check("seen crimes count double and pass the cap", w.level >= 3, "level %d heat %.0f" % [w.level, w.heat])
	var lvl: int = w.level
	# hold while seen: 40 s with a sighting four times a second
	var t := 0.0
	while t < 40.0:
		w.tick(0.05)
		t += 0.05
		if fmod(t, 0.25) < 0.05:
			w.note_seen(at)
	check("level holds while seen", w.level == lvl, "level %d after 40 s in sight" % w.level)
	# out of sight: drains down to 0
	var steps: Array = []
	var first_drop := -1.0
	t = 0.0
	var prev: int = w.level
	var monotonic := true
	while t < 300.0 and w.level > 0:
		w.tick(0.1)
		t += 0.1
		if w.level != prev:
			if w.level > prev:
				monotonic = false
			if first_drop < 0.0:
				first_drop = t
			steps.append([snappedf(t, 0.1), w.level])
			prev = w.level
	check("out of sight it waits before dropping", first_drop > Wanted.LOSE_AFTER[lvl], "first drop after %.1f s (wait %.0f s)" % [first_drop, Wanted.LOSE_AFTER[lvl]])
	check("level drains to 0 out of sight", w.level == 0 and w.heat == 0.0 and monotonic and cleared[0] == 1,
		"cleared after %.1f s, steps %s" % [t, str(steps)])
	# a mission cap, a scripted level, frozen
	w.max_level = 1
	w.note_seen(at)
	w.report("shots", at)
	w.report("kill", at)
	check("max_level caps the level", w.level == 1, "level %d" % w.level)
	w.max_level = 5
	w.set_level(4)
	check("set_level", w.level == 4 and w.heat >= Wanted.LEVEL_AT[4], "level %d heat %.0f" % [w.level, w.heat])
	w.frozen = true
	var h: float = w.heat
	w.report("kill", at)
	for i in 600:
		w.tick(0.1)
	check("frozen holds everything", w.level == 4 and w.heat == h, "")
	w.frozen = false
	w.clear()
	check("clear", w.level == 0 and w.heat == 0.0 and w.last_known == Vector3.INF, "")
	# never seen by a unit: police are still coming, so the level lasts longer before draining
	w.report("hit_person", at)
	var t_un := 0.0
	while w.level > 0 and t_un < 200.0:
		w.tick(0.1)
		t_un += 0.1
	check("unseen level waits for the police to arrive", t_un > Wanted.LOSE_AFTER[1] * Wanted.ENGAGE_WAIT_MULT + Wanted.ENGAGE_WAIT_ADD and w.level == 0,
		"level 1 never seen drained after %.1f s" % t_un)
	_gunfire(w, at)
	# the HUD builds and shows when wanted
	w.set_level(2)
	w._update_hud()
	check("HUD badges shown when wanted", w._hud != null and w._hud.visible and w._hud.lit == 2, "")
	w.clear()
	w._update_hud()
	check("HUD hidden at level 0", not w._hud.visible, "")
	w.queue_free()


## Gunfire alone: level 2 at once in sight, level 3 after about 15 s, no further; 4 and 5 for people and police cars.
func _gunfire(w: Node, at: Vector3) -> void:
	for kinds in [["shots"], ["shots", "shot_car"], ["shots", "shot_police"]]:
		w.clear()
		var at_t := {}
		var t := 0.0
		while t < 90.0:
			w.note_seen(at)
			if fmod(t + 0.001, 2.0) < 0.05:
				for k in kinds:
					w.report(k, at)
				if not at_t.has(w.level):
					at_t[w.level] = snappedf(t, 0.1)
			w.tick(0.05)
			t += 0.05
		check("gunfire in sight (%s): level 3 after about 15 s, never 4" % " and ".join(kinds),
			w.level == 3 and float(at_t.get(2, 99.0)) < 0.1 and float(at_t.get(3, 99.0)) > 12.0 and float(at_t.get(3, 99.0)) < 18.5,
			"level at seconds %s, level %d after 90 s" % [str(at_t), w.level])
	w.report("wreck_police", at)
	check("a police car wrecked goes past level 3", w.level >= 4, "level %d" % w.level)
	w.clear()
	w._seen_at = -100.0
	for i in 30:
		w.report("shots", at)
		w.tick(2.0)
	check("gunfire nobody official sees: level 2", w.level == 2, "level %d heat %.0f" % [w.level, w.heat])
	w.set_level(5)
	var h: float = w.heat
	w.report("shots", at)
	check("gunfire never lowers the level", w.level == 5 and w.heat == h, "")
	w.clear()


# ---------- save and continue ----------

func test_save() -> void:
	SaveGame.path = "user://wanted_test_game_save.json"
	SaveGame.delete_save()
	check("no save to start with", not SaveGame.has_save() and SaveGame.load_data().is_empty(), "")
	var fg := FakeGame.new()
	root.add_child(fg)
	var car := FakeCar.new()
	car.freeze = true
	fg.add_child(car)
	fg.car = car
	car.global_position = Vector3(1234.5, 12.25, -678.0)
	car.rotation.y = 0.7
	car.set_style("golf", Color(0.2, 0.3, 0.4))
	var day := FakeDay.new()
	day.hour = 21.5
	fg.add_child(day)
	fg.daynight = day
	var ms := FakeMissions.new()
	fg.add_child(ms)
	fg.missions = ms
	var lbl := Label.new()
	lbl.text = "Chatham High Street"
	fg.add_child(lbl)
	fg.place_lbl = lbl
	var wp: Node = Weapons.new()
	fg.add_child(wp)
	fg.weapons = wp
	wp.give_weapon("pistol", 24)
	wp.give_weapon("shotgun", 6)
	var wa: Node = Wanted.new()
	fg.add_child(wa)
	fg.wanted = wa
	wa.set_level(2)
	check("cannot save while wanted", not SaveGame.can_save(fg), "")
	wa.clear()
	check("can save when not wanted", SaveGame.can_save(fg), "")
	var yaw0 := atan2(car.fwd().x, car.fwd().z)
	check("save written", SaveGame.save(fg) and SaveGame.has_save(), SaveGame.path)
	SaveGame.save(fg)   # second save: the first becomes the .bak
	# change everything
	car.global_position = Vector3.ZERO
	car.set_style("hatch")
	day.hour = 8.0
	ms.save.money = 5
	ms.slot = 1
	wp.take_weapons()
	var d := SaveGame.load_data()
	check("save loads", not d.is_empty() and int(d.version) == SaveGame.VERSION, "version %s" % str(d.get("version")))
	SaveGame.apply(fg, d, false)
	var sp := SaveGame.spawn_of(d)
	var ok: bool = car.style == "golf" and car.paint.is_equal_approx(Color(0.2, 0.3, 0.4)) and is_equal_approx(day.hour, 21.5) \
		and ms.slot == 2 and ms.money() == 250 and wp.player_inv.get("pistol") == 24 and wp.player_inv.get("shotgun") == 6 \
		and wp.player_weapon == "pistol" and (sp.pos as Vector3).is_equal_approx(Vector3(1234.5, 12.25, -678.0)) \
		and absf(float(sp.yaw) - yaw0) < 0.001 and sp.name == "Chatham High Street" and not sp.on_foot \
		and int(d.story.mission) == 4 and (d.story.done as Array).size() == 2
	check("save round trip", ok, "style %s, hour %.1f, slot %d, money %d, weapons %s, at %s yaw %.3f/%.3f, %s" % [car.style, day.hour, ms.slot,
		ms.money(), str(wp.player_inv), str(sp.pos), float(sp.yaw), yaw0, sp.name])
	check("summary line", SaveGame.summary().begins_with("Continue: Chatham High Street, 21:30, £250"), SaveGame.summary())
	# a broken main file falls back to the .bak
	var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	print("TEST info: the engine error 'Parse JSON failed' that follows is expected (a deliberately broken save)")
	var d2 := SaveGame.load_data()
	check("broken save falls back to the backup", not d2.is_empty() and d2.car.style == "golf", "")
	# an old save from before the version key: upgraded, not reset
	SaveGame.delete_save()
	f = FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"x": 100.0, "z": -50.0, "yaw": 1.0, "style": "fiesta", "money": 77.0, "hour": 25.0,
		"weapons": {"inv": {"carbine": 30.0}, "current": "carbine"}}))
	f.close()
	var d3 := SaveGame.load_data()
	var ok3: bool = int(d3.version) == SaveGame.VERSION and is_equal_approx(float(d3.place.x), 100.0) and d3.car.style == "fiesta" \
		and int(d3.money) == 77 and typeof(d3.money) == TYPE_INT and is_equal_approx(float(d3.hour), 1.0) \
		and typeof(d3.weapons.inv.carbine) == TYPE_INT and d3.story.slot == 0 and d3.has("play_seconds")
	check("old save upgraded", ok3, JSON.stringify(d3))
	# a 2.0 save holds a kerb car's paint as sRGB and any other as linear; 2.1 wants linear, and must not convert twice
	var kerb := Color("#5a6068")
	var lin := kerb.srgb_to_linear()
	var paint_after := func(col: Color, mods) -> Color:
		var c := {"style": "civic", "paint": [col.r, col.g, col.b], "damage": 0.0}
		if mods != null:
			c["mods"] = mods
		var pa: Array = SaveGame.upgrade({"version": 1, "car": c}).car.paint
		return Color(pa[0], pa[1], pa[2])
	check("2.0 kerb paint made linear once", (paint_after.call(kerb, null) as Color).is_equal_approx(lin)
		and (paint_after.call(lin, null) as Color).is_equal_approx(lin) and (paint_after.call(kerb, {}) as Color).is_equal_approx(kerb), "")
	SaveGame.delete_save()
	check("test save removed", not SaveGame.has_save(), "")
	fg.queue_free()


# ---------- world for police and weapons ----------

## Where the player stands for the police tests: beside the made-up A Street, at the real terrain height
## there (cars off the made-up roads follow Terrain.height, which is the real Medway ground).
func home() -> Vector3:
	return Vector3(600, Terrain.height(600, 503), 503)


func setup_world() -> void:
	g = FakeGame.new()
	root.add_child(g)
	g.tiles["0_0"] = make_tile()
	var car := FakeCar.new()
	car.freeze = true
	car.collision_layer = Layers.CARS
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.8, 1.4, 4.2)
	cs.shape = bx
	car.add_child(cs)
	g.add_child(car)
	g.car = car
	car.global_position = home() + Vector3.UP * 0.5
	g.cam = Camera3D.new()
	g.add_child(g.cam)
	g.cam.global_position = home() + Vector3(0, 3, 10)
	tr = Traffic.new()
	tr.game = g
	tr.set_physics_process(false)
	tr.max_cars = 0
	g.add_child(tr)
	g.traffic = tr
	var w: Node = Wanted.new()
	g.add_child(w)
	w.set_process(false)
	w.setup(g)
	g.wanted = w
	pol = Police.new()
	g.add_child(pol)
	pol.set_physics_process(false)
	pol.setup(g)
	pol.patrol = false
	wep = Weapons.new()
	g.add_child(wep)
	wep.set_physics_process(false)
	wep.setup(g)
	# something to shoot: a person-sized box on the PEOPLE layer, 10 m north of a shooter at the origin area
	target = Target.new()
	target.collision_layer = Layers.PEOPLE | Layers.SHOTS
	var ts := CollisionShape3D.new()
	var tb := BoxShape3D.new()
	tb.size = Vector3(0.6, 1.8, 0.4)
	ts.shape = tb
	ts.position.y = 0.9
	target.add_child(ts)
	g.add_child(target)
	target.global_position = Vector3(0, 0, -10)
	var ground := StaticBody3D.new()
	ground.collision_layer = Layers.TERRAIN
	var gs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(60, 1, 60)
	gs.shape = gb
	gs.position.y = -0.5
	ground.add_child(gs)
	g.add_child(ground)


func sim(seconds: float) -> void:
	var dt := 1.0 / 30.0
	var n := int(seconds / dt)
	for i in n:
		tr._step(dt)
		pol._physics_process(dt)
		g.wanted.tick(dt)
		wep._physics_process(dt)


# ---------- weapons ----------

func test_weapons() -> void:
	var shooter := Node3D.new()
	g.add_child(shooter)
	shooter.global_position = Vector3(0, 0, 0)
	var r1: Dictionary = wep.npc_fire(shooter, Vector3(0, 1.35, -10), "pistol", 1.0)
	var r2: Dictionary = wep.npc_fire(shooter, Vector3(0, 1.35, -10), "pistol", 1.0)
	check("shot hits the target it aims at", not r1.is_empty() and int(r1.hits) == 1 and target.hits == 1, "result %s, target hits %d" % [str(r1), target.hits])
	check("cooldown blocks the next shot", r2.is_empty(), "")
	sim(0.4)
	var r3: Dictionary = wep.npc_fire(shooter, Vector3(0, 1.35, -10), "pistol", 1.0)
	check("fires again after the cooldown", not r3.is_empty(), "")
	var miss: Dictionary = {}
	sim(0.4)
	miss = wep.npc_fire(shooter, Vector3(10, 1.35, 0), "pistol", 1.0)
	check("a shot at nothing hits nothing", not miss.is_empty() and int(miss.hits) == 0, "")
	# magazine and reload: 12 rounds then a reload pause
	var fired := 0
	for i in 40:
		sim(0.35)
		if not wep.npc_fire(shooter, Vector3(10, 1.35, 0), "pistol", 1.0).is_empty():
			fired += 1
	check("magazine and reload", fired < 40 and fired > 20, "%d of 40 trigger pulls fired (12 a magazine, 1.4 s reload)" % fired)
	# blood: gated and pooled
	wep.blood_override = 1
	var before: int = wep.blood_count()
	for i in 45:
		wep.add_blood(Vector3(randf_range(-20, 20), 1.0, randf_range(-20, 20)))
	check("blood pool never passes 30", wep.blood_count() == Weapons.MAX_BLOOD and before <= Weapons.MAX_BLOOD, "%d marks after 45" % wep.blood_count())
	var on_ground := true
	for m in wep._blood:
		if m.visible and absf(m.global_position.y - 0.02) > 0.01:
			on_ground = false
	check("blood lies on the ground", on_ground, "")
	wep.clear_marks()
	wep.blood_override = 0
	var added: bool = wep.add_blood(Vector3.ZERO)
	var h0 := target.hits
	for i in 12:
		sim(0.4)
		if int(wep.npc_fire(shooter, Vector3(0, 1.35, -10), "pistol", 1.0).get("hits", 0)) > 0:
			break
	check("blood off: no marks, hits still land", not added and wep.blood_count() == 0 and target.hits > h0, "target hits %d" % target.hits)
	wep.blood_override = 1
	for i in 12:
		sim(0.4)
		if int(wep.npc_fire(shooter, Vector3(0, 1.35, -10), "pistol", 1.0).get("hits", 0)) > 0:
			break
	check("blood on: a hit leaves a mark", wep.blood_count() == 1, "%d marks" % wep.blood_count())
	# shotgun pellets
	sim(1.0)
	var close := Node3D.new()
	g.add_child(close)
	close.global_position = Vector3(0, 0, -5)
	var sg: Dictionary = wep.npc_fire(close, Vector3(0, 1.35, -10), "shotgun", 1.0)
	check("shotgun pellets", not sg.is_empty() and int(sg.hits) >= 2, "%s of 7 pellets hit a 0.6 m wide target at 5 m" % str(sg.get("hits")))
	var flash_on := false
	for n in wep._flashes:
		if n.visible:
			flash_on = true
	sim(0.2)
	var flash_off := true
	for n in wep._flashes:
		if n.visible:
			flash_off = false
	check("muzzle flash shows and goes", flash_on and flash_off, "")
	var names_ok := true
	for id in Weapons.WEAPONS:
		names_ok = names_ok and String(Weapons.WEAPONS[id].name) in ["Pistol", "Pump shotgun", "Carbine"]
	check("generic weapon names only", names_ok, "")


# ---------- police ----------

func test_police() -> void:
	var w: Node = g.wanted
	var busted := [0]
	pol.busted.connect(func(): busted[0] += 1)
	sim(5.0)
	check("no police when not wanted and no patrol", pol.units.size() == 0, "")
	w.set_level(2)
	var t := 0.0
	while t < 40.0 and pol.units.size() < 2:
		sim(0.5)
		t += 0.5
	var on_road := 0
	var lit := 0
	for u in pol.units:
		if u.car.has_meta("police"):
			on_road += 1
		if u.bar != null and u.bar.get_parent() == u.car and u.bar.get_child(1).material_override != pol._mat_off:
			lit += 1
	check("units spawn for the level", pol.units.size() == 2 and on_road == 2, "%d units after %.1f s" % [pol.units.size(), t])
	check("light bars on and flashing", lit == 2 and pol.sirens, "lit %d, sirens %s" % [lit, str(pol.sirens)])
	var d0 := 0.0
	for u in pol.units:
		d0 = maxf(d0, u.car.global_position.distance_to(g.car.global_position))
	# the player's car stands still in the open: they close in, then bust it
	t = 0.0
	while t < 90.0 and busted[0] == 0:
		sim(0.5)
		t += 0.5
	var d1 := 1e9
	for u in pol.units:
		d1 = minf(d1, u.car.global_position.distance_to(g.car.global_position))
		if busted[0] == 0:
			var c: TrafficCar = u.car
			print("DEBUG unit %s mode %s at %s speed %.1f target %s path %d/%d" % [u.state, c.mode, str(c.global_position), c.speed, str(c.chase_target), c._pi, c._path.size()])
	check("units chase and bust a stopped car", busted[0] == 1 and w.level == 0, "busted after %.1f s, farthest unit %.0f m -> nearest %.1f m" % [t, d0, d1])
	sim(1.0)
	var leaving := 0
	for u in pol.units:
		if u.state == "leave":
			leaving += 1
	check("units stand down after a bust", leaving == pol.units.size() and not pol.sirens, "%d of %d leaving" % [leaving, pol.units.size()])
	# wanted again; then the player gets far away out of sight: they lose him, the level drains, units go
	w.set_level(1)
	t = 0.0
	while t < 40.0 and pol.units.size() < 1:
		sim(0.5)
		t += 0.5
	var pooled0 := tr.pooled()
	g.car.global_position = Vector3(500, 0.5, 2600)    # 2 km away, beyond sight
	t = 0.0
	while t < 120.0 and (w.level > 0 or pol.units.size() > 0):
		sim(0.5)
		t += 0.5
	check("out of sight long enough: lost and released", w.level == 0 and pol.units.size() == 0 and tr.pooled() > pooled0,
		"after %.1f s, level %d, units %d, pooled %d -> %d" % [t, w.level, pol.units.size(), pooled0, tr.pooled()])
	check("light bars back in the pool", pol._bars_free.size() >= 2, "%d bars free" % pol._bars_free.size())
	# a level-0 patrol car
	g.car.global_position = home() + Vector3.UP * 0.5
	pol.patrol = true
	t = 0.0
	while t < 40.0 and pol.units.size() < 1:
		sim(0.5)
		t += 0.5
	check("patrol car at level 0, lights off", pol.units.size() == 1 and pol.units[0].state == "patrol" and pol.units[0].bar.get_child(1).material_override == pol._mat_off, "")
	# timing of one AI tick with 6 units (busts off so the level stays)
	pol.can_bust = false
	w.set_level(5)
	t = 0.0
	while t < 60.0 and pol.units.size() < 6:
		sim(0.5)
		t += 0.5
	var t0 := Time.get_ticks_usec()
	for i in 40:
		pol._ai(0.25)
	var per := float(Time.get_ticks_usec() - t0) / 40.0
	check("police AI tick under 0.5 ms with %d units" % pol.units.size(), per < 500.0 and pol.units.size() == 6, "%.0f us a tick" % per)
	pol.clear()
	check("clear releases everything", pol.units.size() == 0 and not pol.sirens, "")
	# on foot: an officer gets out of a unit that stops near the player and busts him
	w.clear()
	pol.can_bust = true
	var ce := FakeCE.new()
	g.add_child(ce)
	g.car_entry = ce
	var pl := Node3D.new()
	g.add_child(pl)
	g.player = pl
	pl.global_position = home()
	g.car.global_position = Vector3(800, 0.5, 2600)   # the empty car is somewhere else
	w.set_level(1)
	var b0: int = busted[0]
	var max_foot := 0
	t = 0.0
	while t < 90.0 and busted[0] == b0:
		sim(0.25)
		t += 0.25
		max_foot = maxi(max_foot, pol.foot_count())
	if busted[0] == b0:
		for u in pol.units:
			var c: TrafficCar = u.car
			print("DEBUG foot unit %s mode %s at %s (player %s) speed %.1f target %s foot %d level %d" % [u.state, c.mode, str(c.global_position), str(pl.global_position), c.speed, str(c.chase_target), int(u.foot), w.level])
	check("on foot: an officer gets out and busts", busted[0] == b0 + 1 and max_foot >= 1, "busted after %.1f s, officers out %d (figure rig %s)" % [t, max_foot, str(pol._figure_script != null)])
	sim(6.0)
	check("officers go back after the bust", pol.foot_count() == 0, "%d still out" % pol.foot_count())
	pol.clear()
	# the player's car on the WORLD layer, as main.gd has it until collision-layer step B: the sight ray must
	# not stop on the very car it looks at
	g.car_entry = null
	g.player = null
	g.car.collision_layer = Layers.WORLD
	g.car.global_position = home() + Vector3.UP * 0.5
	w.clear()
	pol.can_bust = false
	w.set_level(2)
	t = 0.0
	var seen := false
	while t < 60.0 and not seen:
		sim(0.25)
		t += 0.25
		seen = pol.sees_player()
	check("police see a car on the WORLD layer", seen, "after %.1f s, %d units" % [t, pol.units.size()])
	# a teleport's traffic.clear() without police.clear(): the units are dropped and their light bars come back
	var nb: int = pol._bars_free.size()
	var nu: int = pol.units.size()
	tr.clear()
	check("traffic.clear() drops police units", nu > 0 and pol.units.size() == 0 and pol._bars_free.size() == nb + nu,
		"%d units -> %d, bars free %d -> %d" % [nu, pol.units.size(), nb, pol._bars_free.size()])
	sim(3.0)
	var stray := 0
	for c in tr.cars:
		for ch in c.get_children():
			if ch.name.begins_with("LightBar"):
				stray += 1
	check("no light bar left on a traffic car", stray == 0, "%d stray" % stray)
	w.clear()
	pol.clear()
	pol.can_bust = true
