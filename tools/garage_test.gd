extends SceneTree
## Headless test of the lock-up (scripts/garage.gd) and the car damage looks (scripts/damage_fx.gd with
## CarModel.set_damage in scripts/car_model.gd). A real Car (scripts/car.gd) and player, a stand-in mission
## engine holding the story save and the money.
##   godot --headless --path . --script res://tools/garage_test.gd
## Prints "TEST garage PASS/FAIL (n failed)" and "TEST damage_fx PASS/FAIL (n failed)".

const Garage = preload("res://scripts/garage.gd")
const DamageFx = preload("res://scripts/damage_fx.gd")
const Player = preload("res://scripts/player.gd")
const Settings = preload("res://scripts/settings.gd")
const SaveGame = preload("res://scripts/savegame.gd")
const Spec = preload("res://scripts/vehicle_spec.gd")
const Mods = preload("res://scripts/vehicle_mods.gd")
const Guns = preload("res://scripts/car_weapons.gd")


class FakeMissions extends Node:
	var save := {"money": 0}
	var active := {}
	var writes := 0
	func money() -> int:
		return int(save.money)
	func _set_money(v: int) -> void:
		save.money = v
	func _write_save() -> void:
		writes += 1


class FakeCarEntry extends Node:
	var drive := false
	var disowned := []
	func driving() -> bool:
		return drive
	func disown_shells(i := -1) -> void:
		disowned.append(i)


class FakeInventory extends Node:
	var story_mode := true


class FakeTrials extends Node:
	var best := {}
	func to_save() -> Dictionary:
		return best.duplicate(true)
	func from_save(d) -> void:
		best = d


class FakeTuning extends Node:
	var opened := []
	func open(charge: bool) -> void:
		opened.append(charge)


class FakeGame extends Node3D:
	var car: Node3D
	var player: CharacterBody3D
	var car_entry: Node
	var missions: Node
	var hud: Control
	var garage: Node
	var tuning: Node
	var inventory: Node
	var time_trials: Node
	var playing := true


var fails := {"garage": 0, "damage_fx": 0}
var counts := {"garage": 0, "damage_fx": 0}
var game: FakeGame
var gar: Node
var ms: FakeMissions
var ce: FakeCarEntry


func _initialize() -> void:
	_watchdog()
	_run()


func _watchdog() -> void:
	await create_timer(120.0, true, true, true).timeout
	print("TEST garage FAIL (timed out)")
	quit(2)


func check(group: String, name: String, ok: bool, detail := "") -> void:
	counts[group] += 1
	print("  %s %s: %s %s" % ["ok  " if ok else "FAIL", group, name, detail])
	if not ok:
		fails[group] += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _lum(c: Color) -> float:
	return c.r * 0.3 + c.g * 0.59 + c.b * 0.11


func _run() -> void:
	await process_frame
	game = FakeGame.new()
	root.add_child(game)
	ms = FakeMissions.new()
	game.add_child(ms)
	game.missions = ms
	ce = FakeCarEntry.new()
	game.add_child(ce)
	game.car_entry = ce
	var hud := Control.new()
	game.add_child(hud)
	game.hud = hud
	var car := Car.new()
	car.freeze = true
	game.add_child(car)
	game.car = car
	var by := Terrain.height(Garage.BAY.x, Garage.BAY.y)
	car.global_position = Vector3(Garage.BAY.x, by + 0.6, Garage.BAY.y)
	var player := Player.new()
	game.add_child(player)
	game.player = player
	player.setup(game)
	player.place(Vector3(0, 500, 0), 0.0)
	player.set_active(false)            # out of the way: no floor up here, and it must not fall into the lock-up
	gar = Garage.new()
	gar.name = "Garage"
	game.add_child(gar)
	gar.setup(game)
	await frames(2)
	await _garage_tests(car, player)
	await _mods_tests(car)
	await _damage_tests()
	for g in ["garage", "damage_fx"]:
		print("TEST %s %s (%d failed of %d)" % [g, "PASS" if fails[g] == 0 else "FAIL", fails[g], counts[g]])
	quit(0 if fails.garage + fails.damage_fx == 0 else 1)


func _garage_tests(car: Node, player: CharacterBody3D) -> void:
	var G := "garage"
	# where it is: in front of a real OSM garage block (building=garages) in the map data
	var near := INF
	var raw = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_-2_-2.json"))
	if raw is Array:
		for f in raw:
			if f is Dictionary and f.get("t", {}).get("building", "") == "garages":
				var p: Array = f.p
				for i in range(0, p.size() - 3, 2):
					var a := Vector2(float(p[i]), float(p[i + 1])) * 0.1
					var b := Vector2(float(p[i + 2]), float(p[i + 3])) * 0.1
					near = minf(near, Geometry2D.get_closest_point_to_segment(Garage.DOOR, a, b).distance_to(Garage.DOOR))
	check(G, "door is at a mapped lock-up row (OSM building=garages)", near < 3.0, "%.1f m" % near)
	check(G, "map marker", gar.get_map_marker().pos == Garage.DOOR and gar.map_pos() == Garage.DOOR)

	var d: Dictionary = gar.data()
	check(G, "fresh save owns the starting car", ms.save.has("garage") and d.owned.size() == 1 and d.owned[0].style == Garage.START_CAR and int(d.current) == 0)
	var fs: Array = Garage.for_sale()
	var sorted := true
	for i in fs.size() - 1:
		sorted = sorted and Garage.price(fs[i]) <= Garage.price(fs[i + 1])
	var drivable := true
	for s in fs:
		drivable = drivable and CarModel.STYLES.has(s)
	check(G, "for sale: drivable styles, cheapest first", fs.size() >= 8 and sorted and drivable, str(fs))

	check(G, "cannot buy without the money", gar.buy("hatch") != "" and d.owned.size() == 1)
	ms.save.money = 1000
	var w0 := ms.writes
	check(G, "buy a hatchback", gar.buy("hatch") == "" and ms.money() == 1000 - Garage.price("hatch") and d.owned.size() == 2 and ms.writes > w0)
	check(G, "cannot buy the same twice", gar.buy("hatch") != "")
	check(G, "unknown style is not for sale", gar.buy("bus") != "")
	ms.active = {"id": "x"}
	check(G, "no business during a job", gar.buy("fiesta") == "Not during a job" and gar.take_out(1) != "")
	ms.active = {}

	# take the hatch out; the civic (with its dents) goes in
	car.damage = 30.0
	check(G, "take out an owned car", gar.take_out(1) == "" and car.style == "hatch" and int(d.current) == 1)
	check(G, "the car left in the lock-up keeps its damage", is_equal_approx(float(d.owned[0].damage), 30.0))
	var cp: Vector3 = car.global_position
	check(G, "on foot the car comes out into the bay", Vector2(cp.x, cp.z).distance_to(Garage.BAY) < 0.5 and gar.car_here())
	check(G, "fresh hatch has no damage", car.damage == 0.0 and not car.wrecked)
	check(G, "already driving it", gar.take_out(1) != "")
	check(G, "swap back gives the civic its dents back", gar.take_out(0) == "" and car.style == "civic" and is_equal_approx(car.damage, 30.0))
	# standing in the bay on foot when a car comes out: the player is stepped back to the door first
	player.set_active(true)
	player.place(Vector3(Garage.BAY.x, Terrain.height(Garage.BAY.x, Garage.BAY.y), Garage.BAY.y), 0.0)
	var took: String = gar.take_out(1)
	var pp := player.global_position
	check(G, "a car coming out moves the player out of the bay", took == "" and Vector2(pp.x, pp.z).distance_to(Garage.BAY) > Garage.BAY_CLEAR, "%.1f m" % Vector2(pp.x, pp.z).distance_to(Garage.BAY))
	gar.take_out(0)
	player.place(Vector3(0, 500, 0), 0.0)
	player.set_active(false)
	check(G, "back in the civic with its dents", car.style == "civic" and is_equal_approx(car.damage, 30.0))

	# repair and respray
	check(G, "repair costs", Garage.repair_cost(30.0, false) == 30 * Garage.REPAIR_PER_POINT and Garage.repair_cost(100.0, true) == Garage.WRECK_REPAIR)
	var m0 := ms.money()
	check(G, "repair", gar.repair() == "" and car.damage == 0.0 and ms.money() == m0 - 30 * Garage.REPAIR_PER_POINT and float(d.owned[0].damage) == 0.0)
	check(G, "nothing to fix", gar.repair() != "")
	m0 = ms.money()
	car.damage = 12.0
	check(G, "respray", gar.respray() == "" and car.paint.r >= 0.0 and ms.money() == m0 - Garage.RESPRAY and (d.owned[0].paint as Array).size() == 3 and is_equal_approx(car.damage, 12.0))
	var first: Array = (d.owned[0].paint as Array).duplicate()
	gar.respray()
	check(G, "respray again gives the next colour", (d.owned[0].paint as Array) != first)
	ms.save.money = 5
	car.wrecked = true
	check(G, "too poor to rebuild a wreck", gar.repair() != "" and car.wrecked)
	car.wrecked = false
	car.damage = 0.0
	ms.save.money = 1000

	# the save: JSON round trip keeps the lock-up
	var txt := JSON.stringify(ms.save)
	var back = JSON.parse_string(txt)
	var up: Dictionary = Settings.upgrade_save(back)
	var ok: bool = up.has("garage") and (up.garage.owned as Array).size() == 2 and str(up.garage.owned[1].style) == "hatch"
	check(G, "owned cars survive the story save (JSON + upgrade_save)", ok)

	# the menu
	gar.open_menu()
	await frames(2)
	var texts: Array = []
	for b in gar.menu_buttons():
		texts.append(b.text)
	check(G, "menu opens with buttons", gar.is_open and texts.has("Leave") and texts.has("Buy") and texts.has("Take out"), str(texts))
	check(G, "player held while the menu is open", not player.control_enabled)
	var buy_btn: Button = null
	for b in gar.menu_buttons():
		if b.text == "Buy" and not b.disabled:
			buy_btn = b
			break
	var n0: int = d.owned.size()
	if buy_btn:
		buy_btn.pressed.emit()
	await frames(2)
	check(G, "Buy button buys", d.owned.size() == n0 + 1 and gar.is_open)
	gar.close_menu()
	await frames(2)
	check(G, "menu closes and gives control back", not gar.is_open and player.control_enabled and gar.menu_buttons().is_empty())

	# walking in opens it once; leaving and coming back opens it again
	player.place(Vector3(Garage.DOOR.x, Terrain.height(Garage.DOOR.x, Garage.DOOR.y), Garage.DOOR.y), 0.0)
	gar._armed = true
	await create_timer(0.5).timeout
	check(G, "walking in opens the menu", gar.is_open)
	gar.close_menu()
	await create_timer(0.5).timeout
	check(G, "stays shut while still inside", not gar.is_open)
	player.place(Vector3(Garage.DOOR.x + 40.0, 0.0, Garage.DOOR.y), 0.0)
	await create_timer(0.4).timeout
	player.place(Vector3(Garage.DOOR.x, Terrain.height(Garage.DOOR.x, Garage.DOOR.y), Garage.DOOR.y), 0.0)
	await create_timer(0.5).timeout
	check(G, "opens again after leaving and coming back", gar.is_open)
	gar.close_menu()
	# in a car: stopping in the bay opens it and holds the car
	player.place(Vector3(0, 500, 0), 0.0)
	ce.drive = true
	gar._armed = true
	await create_timer(0.5).timeout
	check(G, "stopping in the bay opens it in a car", gar.is_open and car.auto_input and car.handbrake)
	gar.close_menu()
	check(G, "closing gives the car back", not car.auto_input and not car.handbrake)
	# opened in the car, closed after a teleport put the player on foot: the car is still let go
	gar.open_menu()
	ce.drive = false
	gar.close_menu()
	check(G, "closing after leaving the car still lets the car go", not car.auto_input and not car.handbrake)
	ce.drive = false


## 2.1: parts kept with each owned car, the save, and a car that only looks like ours.
func _mods_tests(car: Node) -> void:
	var G := "garage"
	var same := true
	for s in Garage.PRICES:
		same = same and Garage.price(s) == int(Spec.for_style(s).price)
	var listed := 0
	for s in CarModel.STYLES:
		listed += 0 if CarModel.STYLES[s].get("unlisted", false) else 1
	check(G, "every listed style is sold at the spec's price", same and Garage.for_sale().size() == listed, str(Garage.for_sale().size()))
	var d: Dictionary = gar.data()
	ms.save.money = 1000
	check(G, "a bought car starts with no parts", d.owned[1].mods == {} and d.owned[0].mods == {})
	if int(d.current) != 0:
		gar.take_out(0)
	# parts nobody paid for (free roam) are not written into the list
	d.owned[0]["mods"] = Mods.from_dict({"turbo": 1}).to_dict()
	car.set_mods(null)
	car.remove_meta("lockup_parts")
	gar.sync_current()
	check(G, "a standard free-roam car does not wipe paid parts", int(d.owned[0].mods.get("turbo", 0)) == 1)
	# fitted from the list: swapped out and back
	gar.take_out(1)
	check(G, "the other car is standard", car.style == "hatch" and car.mods == null and int(car.get_meta("lockup_i")) == 1 and ce.disowned.back() == 1)
	gar.take_out(0)
	check(G, "back in the first car with its parts", car.mods != null and car.mods.turbo_stage == 1)
	var m: Mods = Mods.from_dict({"turbo": 2, "nos_cap": 14.0, "nos_left": 14.0, "weapons": {"gun": 2, "ammo": 200}})
	car.set_mods(m)
	car.mods.nos_remaining = 6.0
	Guns.of(car)._take_round("gun")
	gar.take_out(1)
	check(G, "the hatch has no gun", car.mods == null and not Guns.of(car).is_armed())
	gar.take_out(0)
	check(G, "bottle and belt come back as they were left", is_equal_approx(car.mods.nos_remaining, 6.0) and Guns.of(car).gun == 2 and Guns.of(car).ammo == 199,
		str(d.owned[0].mods))
	check(G, "a respray keeps the parts", gar.respray() == "" and car.mods != null and car.mods.turbo_stage == 2 and Guns.of(car).gun == 2
		and bool(car.get_meta("lockup_parts")))
	# the whole-game save
	SaveGame.path = "user://garage_test_game_save.json"
	SaveGame.delete_save()
	game.garage = gar
	game.inventory = FakeInventory.new()
	game.add_child(game.inventory)
	game.time_trials = FakeTrials.new()
	game.add_child(game.time_trials)
	game.time_trials.best = {"bluebell": {"civic": {"t": 71.5, "splits": [20.0, 40.0]}}}
	car.mods.nos_remaining = 5.0
	check(G, "game saved", SaveGame.save(game))
	check(G, "saving brings the lock-up's list up to date", is_equal_approx(float(d.owned[0].mods.nos_left), 5.0))
	car.set_style("golf")
	game.time_trials.best = {}
	var sd := SaveGame.load_data()
	SaveGame.apply(game, sd, false)
	check(G, "continue: parts, gun, bottle", car.style == "civic" and car.mods != null and car.mods.turbo_stage == 2 and is_equal_approx(car.mods.nos_remaining, 5.0)
		and Guns.of(car).gun == 2 and Guns.of(car).ammo == 199 and int(car.get_meta("lockup_i")) == 0 and bool(car.get_meta("lockup_parts")))
	check(G, "continue: best times", is_equal_approx(float(game.time_trials.best.get("bluebell", {}).get("civic", {}).get("t", 0.0)), 71.5))
	check(G, "a story save", SaveGame.is_story({"story": {"slot": 1}, "free_roam": false}) and not bool(sd.free_roam))
	game.inventory.story_mode = false
	var paid: int = (d.owned[0].mods as Dictionary).hash()
	car.set_mods(Mods.from_dict({"turbo": 3}))
	car.remove_meta("lockup_parts")
	var fd := SaveGame.capture(game)
	check(G, "a free-roam save says so, keeps its car and leaves the list alone", bool(fd.free_roam) and not SaveGame.is_story(fd) and int(fd.car.mods.turbo) == 3
		and (d.owned[0].mods as Dictionary).hash() == paid)
	var old := SaveGame.upgrade({"version": 1, "car": {"style": "golf", "paint": []}, "trials": 4})
	check(G, "a 2.0 save gets the new keys", old.car.mods == {} and not old.car.lockup_parts and old.trials == {} and not old.free_roam)
	var old_free := SaveGame.upgrade({"version": 1, "story": {"slot": 1}, "inventory": {"free": {}, "story": {}}})
	var old_story := SaveGame.upgrade({"version": 1, "story": {"slot": 1}, "inventory": {"free": {}, "story": {"owned": {}}}})
	check(G, "a 2.0 free-roam save is not taken for a story save", not SaveGame.is_story(old_free) and SaveGame.is_story(old_story))
	SaveGame.apply(game, old, false)
	check(G, "and loads as a standard car", car.style == "golf" and car.mods == null and not car.has_meta("lockup_i"))
	SaveGame.delete_save()
	game.garage = null
	# a car like ours, taken in the street
	d.current = 0
	car.set_style("civic")
	car.set_meta("lockup_i", -1)
	gar.sync_current()
	check(G, "a stolen lookalike is not ours: nothing is saved over", int(d.current) == -1 and (d.owned[0].mods as Dictionary).hash() == paid)
	gar.take_out(0)
	check(G, "ours is still in the lock-up, with its gun", int(d.current) == 0 and Guns.of(car).gun == 2)
	# a police car's livery cannot be painted over
	car.set_style("police")
	var had := ms.money()
	check(G, "no money taken to paint a police car", gar.respray() != "" and ms.money() == had)
	gar.take_out(1)
	gar.take_out(0)
	# the Tune button
	game.tuning = FakeTuning.new()
	game.add_child(game.tuning)
	gar.close_menu()
	gar.open_menu()
	await frames(2)
	for b in gar.menu_buttons():
		if b.text == "Tune" and not b.disabled:
			b.pressed.emit()
	check(G, "Tune opens the paying bay", game.tuning.opened == [true])
	gar.close_menu()


func _damage_tests() -> void:
	var D := "damage_fx"
	CarModel.force_loft = true       # the dents are the lofted body's; the modelled one is looked at below (the van)
	var c2 := Car.new()
	c2.freeze = true
	game.add_child(c2)
	c2.position = Vector3(50, 0, 50)
	var fx := DamageFx.new()
	game.add_child(fx)
	fx.setup(game, c2)
	await frames(2)
	var parts: Dictionary = c2._parts
	var base_mesh: Mesh = parts.shell_mi.mesh
	var base_col: Color = parts.base_alb      # the clean paint as the material has it (sRGB); base_col is linear
	check(D, "clean car shows stage 0", fx.stage == 0 and base_mesh == CarModel._mesh("shell", 1.0, c2.style))
	check(D, "stage thresholds", CarModel.damage_stage(0) == 0 and CarModel.damage_stage(20) == 1 and CarModel.damage_stage(50) == 2 and CarModel.damage_stage(80) == 3 and CarModel.damage_stage(10, true) == 4)

	c2.damage = 20.0
	fx.refresh()
	var pm: StandardMaterial3D = parts.paint
	check(D, "20: dented shell, duller paint", fx.stage == 1 and parts.shell_mi.mesh != base_mesh and _lum(pm.albedo_color) < _lum(base_col) and pm.roughness > 0.4)
	check(D, "20: no smoke yet", not fx.smoke.emitting)
	c2.damage = 50.0
	fx.refresh()
	var l50 := _lum(pm.albedo_color)
	check(D, "50: crumpled more, darker", fx.stage == 2 and l50 < _lum(base_col))
	c2.damage = 80.0
	fx.refresh()
	CarModel.set_lights(parts, true)
	var head: StandardMaterial3D = parts.head
	var beams_off := true
	for b in parts.get("beams", []):
		beams_off = beams_off and not b.visible
	check(D, "80: lamps broken (head lamps stay dark with the lights on, beams off, a tail lamp gone)",
		parts.broken and head.emission_energy_multiplier == 0.0 and beams_off and not parts.tail_mis[1].visible)
	check(D, "80: glass crazed", parts.glass_mi.material_override == CarModel._shared("glass_crazed"))
	check(D, "80: smoke from the bonnet", fx.smoke.emitting and not fx.fire.emitting)
	c2.damage = 100.0
	c2.wrecked = true
	fx.refresh()
	check(D, "wrecked: burnt out", fx.stage == 4 and pm.albedo_color == CarModel.BURNT and parts.glass_mi.material_override == CarModel._shared("glass_burnt"))
	check(D, "wrecked: on fire with a light", fx.fire.emitting and fx.fire_light.visible and fx.smoke.emitting)
	await frames(3)
	check(D, "fire light flickers on", fx.fire_light.light_energy > 1.0)

	# HUD
	ce.drive = true
	await frames(2)
	check(D, "HUD bar under the HUD, shown while driving", fx.hud_box != null and fx.hud_box.get_parent() == game.hud and fx.hud_box.visible and fx.hud_lbl.text == "Wrecked" and fx.hud_bar.value == 0.0)
	ce.drive = false
	await frames(2)
	check(D, "HUD bar hidden on foot", not fx.hud_box.visible)
	check(D, "bar colours: green whole, red wrecked", DamageFx.condition_colour(100.0).g > 0.7 and DamageFx.condition_colour(0.0).r > 0.8 and DamageFx.condition_colour(0.0).g < 0.3)

	# repair undoes everything
	c2.repair()
	fx.refresh()
	CarModel.set_lights(parts, true)
	check(D, "repair: clean shell, paint and lamps back", fx.stage == 0 and parts.shell_mi.mesh == base_mesh and pm.albedo_color == base_col
		and parts.tail_mis[1].visible and head.emission_energy_multiplier > 2.0 and parts.glass_mi.material_override == CarModel._shared("glass"))
	check(D, "repair: no smoke, no fire", not fx.smoke.emitting and not fx.fire.emitting and not fx.fire_light.visible)
	CarModel.set_lights(parts, false)

	# a new body (another style) picks up the damage
	c2.damage = 75.0
	fx.refresh()
	CarModel.force_loft = false
	c2.set_style("van")
	await frames(1)
	fx.refresh()
	var np: Dictionary = c2._parts
	check(D, "new body gets the damage at once", np != parts and int(np.dmg_stage) == 3 and np.broken and fx.smoke.emitting)
	if np.get("glb", false):
		check(D, "modelled body: glass crazed", np.glass_mi.material_override == CarModel._shared("glass_crazed"))
	check(D, "smoke moved to the van's bonnet", fx.smoke.position.z > 1.5, "z %.2f" % fx.smoke.position.z)
	CarModel.repaint(np, Color(0.1, 0.3, 0.9))
	check(D, "repaint of a damaged body stays damaged", (np.paint as StandardMaterial3D).albedo_color != Color(0.1, 0.3, 0.9) and np.base_col == Color(0.1, 0.3, 0.9))

	# the dent maths
	var st := CarModel._loft_solid("civic", CarModel._profile("civic", "shell"), CarModel.SEC_SHELL, true, 1.0)
	var a := CarModel.dent_points(st.v, "civic", 1.0, 1.0)
	var b := CarModel.dent_points(st.v, "civic", 1.0, 1.0)
	var zmax0 := -INF
	var zmax1 := -INF
	for i in st.v.size():
		zmax0 = maxf(zmax0, st.v[i].z)
		zmax1 = maxf(zmax1, a[i].z)
	check(D, "dents are the same every time", a == b)
	check(D, "the nose is pushed in", zmax1 < zmax0 - 0.25, "%.2f -> %.2f" % [zmax0, zmax1])
	check(D, "dented meshes are shared", CarModel.dented_mesh("civic", "shell", 1.0, 2) == CarModel.dented_mesh("civic", "shell", 1.0, 2))
	var tris := st.v.size() / 3
	check(D, "body stays light", tris < 8000, "%d triangles in the shell" % tris)
	# traffic bodies (no damage) are untouched by the new keys
	var tb := CarModel.body(Color(0.5, 0.5, 0.5), 1.0, false, "hatch")
	CarModel.set_lights(tb, true)
	check(D, "plain bodies still light up", (tb.head as StandardMaterial3D).emission_energy_multiplier > 2.0)
	(tb.root as Node).free()
