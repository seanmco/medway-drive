extends SceneTree
## Headless test of scripts/interiors.gd: every interior's markers resolve (before and after it is built),
## an interior streams in near its door and out again far away, entering swaps the lighting and hides the
## outside, the collision floor holds the real on-foot player (scripts/player.gd) standing and walking, the
## interact prompts work (cash into the bag, a pallet into the hands, the clocks and the safe, the tunnel
## doors lock and block), and leaving puts the player back at the street door with the outside look restored.
##   godot --headless --path . --script res://tools/interiors_test.gd
## Last line: "TEST interiors PASS (0 failed)" or "TEST interiors FAIL (n failed)".

const Player = preload("res://scripts/player.gd")
const Interact = preload("res://scripts/interact.gd")
const Interiors = preload("res://scripts/interiors.gd")
const Layers = preload("res://scripts/layers.gd")


class FakeGame extends Node3D:
	var player: CharacterBody3D
	var interact: Node = null
	var car_entry: Node = null
	var cam: Camera3D
	var env: Environment
	var sun: DirectionalLight3D
	var daynight: Node = null
	var playing := true


var fails := 0
var game: FakeGame
var player: CharacterBody3D
var interact: Node
var ints: Node
var we: WorldEnvironment
var tiles: Node3D


func _initialize() -> void:
	_watchdog()
	_run()


func _watchdog() -> void:
	await create_timer(300.0, true, true, true).timeout
	print("TEST interiors FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _ground_box(x: float, y_top: float, z: float) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(40, 1, 40)
	cs.shape = bs
	sb.add_child(cs)
	sb.position = Vector3(x, y_top - 0.5, z)
	tiles.add_child(sb)


func _setup() -> void:
	game = FakeGame.new()
	game.name = "Main"
	root.add_child(game)
	game.env = Environment.new()
	game.env.background_mode = Environment.BG_SKY
	we = WorldEnvironment.new()
	we.environment = game.env
	game.add_child(we)
	game.sun = DirectionalLight3D.new()
	game.add_child(game.sun)
	game.cam = Camera3D.new()
	game.add_child(game.cam)
	tiles = Node3D.new()
	tiles.name = "Tiles"
	game.add_child(tiles)
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	tiles.add_child(mi)
	for id in Interiors.DEFS:
		for pn in Interiors.DEFS[id].portals:
			var o: Vector2 = Interiors.DEFS[id].portals[pn].out
			_ground_box(o.x, Terrain.height(o.x, o.y), o.y)
	player = Player.new()
	player.name = "Player"
	game.add_child(player)
	player.setup(game)
	game.player = player
	interact = Interact.new()
	interact.name = "Interact"
	game.add_child(interact)
	interact.setup(game)
	game.interact = interact
	ints = Interiors.new()
	ints.name = "Interiors"
	game.add_child(ints)
	ints.setup(game)


func _stand_at_door(id: String, portal := "") -> Vector3:
	var p: Dictionary = Interiors.DEFS[id].portals[portal if portal != "" else Interiors.DEFS[id].portals.keys()[0]]
	var o: Vector2 = p.out
	var at := Vector3(o.x, Terrain.height(o.x, o.y) + 0.05, o.y)
	player.place(at, 0.0)
	return at


func _run() -> void:
	_setup()
	await frames(5)

	# 1. markers resolve before anything is built (read from the model files)
	for id in Interiors.DEFS:
		var bad: Array = []
		for nm in Interiors.MARKERS[id]:
			var p: Vector3 = ints.marker(id, nm)
			if not p.is_finite() or p.y < Interiors.POCKET_Y - 1.0 or p.y > Interiors.POCKET_Y + 120.0:
				bad.append(nm)
		for nm in Interiors.DEFS[id].outside:
			var q: Vector3 = ints.marker(id, nm)
			if not q.is_finite() or q.y > 300.0:
				bad.append(nm)
		check("markers_resolve_%s" % id, bad.is_empty() and not ints.is_built(id), str(bad))
	check("marker_unknown_is_inf", not ints.marker("warehouse", "no_such_marker").is_finite())

	# 2. streaming: near the warehouse door it is built, the others are not
	_stand_at_door("warehouse")
	await frames(60)
	check("stream_in_near_door", ints.is_built("warehouse") and not ints.is_built("havisham"),
		"built: %s" % [ints._roots.keys()])

	# 3. every interior: in by the street prompt, stand, walk, out by the inside prompt
	for id in Interiors.DEFS:
		var door := _stand_at_door(id)
		await frames(10)
		var key: String = id + "/" + String(Interiors.DEFS[id].portals.keys()[0])
		var pid: int = ints._out_prompts.get(key, -1)
		check("door_prompt_%s" % id, pid >= 0 and interact.items.has(pid))
		if pid >= 0:
			(interact.items[pid].callback as Callable).call(pid)
		check("enter_%s" % id, ints.is_inside() == id)
		check("lighting_%s" % id, we.environment != game.env and we.environment.background_mode == Environment.BG_COLOR
			and game.sun.light_cull_mask == 0 and not tiles.visible)
		await frames(90)
		var portal: String = Interiors.DEFS[id].portals.keys()[0]
		var spawn: Transform3D = ints.marker_transform(id, "spawn_" + portal)
		var floor_y := spawn.origin.y
		var y := player.global_position.y
		check("floor_holds_%s" % id, player.grounded and y > floor_y - 0.08 and y < floor_y + 0.35,
			"y %.3f floor %.3f grounded %s" % [y, floor_y, player.grounded])
		var start := player.global_position
		var fwd := -spawn.basis.z
		player.auto_move = Vector3(fwd.x, 0, fwd.z).normalized()
		await frames(60)
		player.auto_move = Vector3.ZERO
		await frames(20)
		var moved := Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
		check("walk_inside_%s" % id, moved > 1.0 and player.global_position.y > floor_y - 0.1 and player.grounded,
			"moved %.2f y %.3f" % [moved, player.global_position.y])
		# the leave prompt at the inside door
		var lkey: String = id + "/in/" + portal
		var lid: int = ints._out_prompts.get(lkey, -1)
		check("leave_prompt_%s" % id, lid >= 0 and interact.items.has(lid))
		if lid >= 0:
			(interact.items[lid].callback as Callable).call(lid)
		await frames(10)
		var d := Vector2(player.global_position.x - door.x, player.global_position.z - door.z).length()
		check("exit_%s" % id, ints.is_inside() == "" and d < 1.0 and we.environment == game.env
			and game.sun.light_cull_mask != 0 and tiles.visible, "dist %.2f" % d)

	# 4. objects
	# warehouse: cash into the bag, a pallet into the hands
	_stand_at_door("warehouse")
	ints.enter("warehouse")
	await frames(5)
	var cid: int = ints.prompt_id("warehouse", "cash")
	if cid >= 0:
		(interact.items[cid].callback as Callable).call(cid)
	var has_cash := false
	for it in interact.bag_items():
		has_cash = has_cash or it.name == "Cash"
	check("take_cash", cid >= 0 and has_cash and ints.object_node("warehouse", "cash") == null
		and ints._state.warehouse.taken.has("cash"))
	var pal: int = ints.prompt_id("warehouse", "pallet_1")
	if pal >= 0:
		(interact.items[pal].callback as Callable).call(pal)
	check("lift_pallet", pal >= 0 and interact.carrying() == 2 and String(interact.hands.get("name", "")) == "Pallet of boxes")
	# hands already full: the second pallet stays where it is and stays solid
	var pal2: int = ints.prompt_id("warehouse", "pallet_2")
	if pal2 >= 0:
		(interact.items[pal2].callback as Callable).call(pal2)
	var p2n: Node3D = ints.object_node("warehouse", "pallet_2")
	var p2solid: bool = p2n != null and p2n.get_node_or_null("Solid") != null \
		and not (p2n.get_node("Solid") as Node).is_queued_for_deletion()
	check("hands_full_keeps_pallet", pal2 >= 0 and p2solid and not ints._state.warehouse.taken.has("pallet_2")
		and ints.prompt_id("warehouse", "pallet_2") == pal2)
	# put the pallet down inside: on the next visit it must not be hidden with the outside
	var dropped = interact.drop_hands().get("prop")
	interact.bag_take_all()
	ints.exit()
	await frames(5)
	ints.enter("warehouse")
	await frames(3)
	check("dropped_inside_stays_visible", dropped is Node3D and is_instance_valid(dropped) and (dropped as Node3D).visible
		and (dropped as Node3D).global_position.y > Interiors.POCKET_Y - 5.0)
	# straight from one interior into another: the first is left properly
	var left := []
	var on_exit := func(i: String, _p: String) -> void: left.append(i)
	ints.exited.connect(on_exit)
	ints.enter("dockyard")
	await frames(3)
	ints.exited.disconnect(on_exit)
	check("enter_from_other_interior", left == ["warehouse"] and ints.is_inside() == "dockyard"
		and (not ints._roots.has("warehouse") or not ints._roots.warehouse.visible) and we.environment != game.env and not tiles.visible, str(left))
	ints.exit()
	await frames(5)
	check("outside_after_switch", we.environment == game.env and tiles.visible and game.sun.light_cull_mask != 0)

	# havisham: the safe opens only when every clock is going; then the ledger shows
	_stand_at_door("havisham")
	ints.enter("havisham")
	await frames(5)
	var early: bool = ints.open_safe("havisham")
	var total: int = ints.clocks_total("havisham")
	for nm in ["clock_hall", "clock_drawing", "clock_dining", "clock_study", "clock_library"]:
		var p2: int = ints.prompt_id("havisham", nm)
		if p2 >= 0:
			(interact.items[p2].callback as Callable).call(p2)
	var led: Node3D = ints.object_node("havisham", "ledger")
	var hidden_before: bool = led != null and not led.visible
	var opened: bool = ints.open_safe("havisham")
	check("clocks_and_safe", not early and total == 5 and ints.clocks_running("havisham") == 5 and opened
		and hidden_before and led.visible and interact.items[ints.prompt_id("havisham", "ledger")].enabled,
		"total %d running %d" % [total, ints.clocks_running("havisham")])
	# a name that is not a clock does not count towards the safe
	ints.reset_state("havisham")
	ints.start_clock("havisham", "safe")
	ints.start_clock("havisham", "clock_nowhere")
	var hp: int = ints.prompt_id("havisham", "clock_hall")
	check("reset_inside_and_bad_clock", ints.clocks_running("havisham") == 0 and not ints.open_safe("havisham")
		and ints.object_node("havisham", "clock_hall") != null and hp >= 0 and interact.items[hp].enabled
		and not ints.object_node("havisham", "ledger").visible, "running %d" % ints.clocks_running("havisham"))
	ints.exit()
	await frames(5)

	# tunnels: door_1 blocks while shut, lets through when open, and a locked door will not open
	_stand_at_door("tunnels")
	ints.enter("tunnels")
	await frames(5)
	var a: Vector3 = ints.marker("tunnels", "door_1_front") + Vector3(0, 1.0, 0)
	var b: Vector3 = ints.marker("tunnels", "door_1_back") + Vector3(0, 1.0, 0)
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(a, b, Layers.SOLID)
	var shut_blocks := not space.intersect_ray(q).is_empty()
	ints.open_door("tunnels", "door_1")
	await frames(3)
	var open_clear := space.intersect_ray(q).is_empty()
	ints.set_door_locked("tunnels", "door_1", true)
	await frames(3)
	var locked_blocks := not space.intersect_ray(q).is_empty()
	var cant_open: bool = not ints.open_door("tunnels", "door_1")
	check("tunnel_doors", shut_blocks and open_clear and locked_blocks and cant_open and ints.door_locked("tunnels", "door_1"),
		"%s %s %s %s" % [shut_blocks, open_clear, locked_blocks, cant_open])
	# money into the bag, out by the far (Great Lines) door
	var mid: int = ints.prompt_id("tunnels", "money_1")
	if mid >= 0:
		(interact.items[mid].callback as Callable).call(mid)
	check("take_money", interact.bag_items().size() == 1)
	ints.exit("lines")
	await frames(10)
	var lo: Vector2 = Interiors.DEFS.tunnels.portals.lines.out
	var lg := Terrain.height(lo.x, lo.y)
	check("exit_far_portal", Vector2(player.global_position.x - lo.x, player.global_position.z - lo.y).length() < 1.0
		and absf(player.global_position.y - lg) < 0.3 and absf(float(ints._door_y("tunnels", "lines")) - lg) < 0.05,
		"y %.2f ground %.2f door %.2f" % [player.global_position.y, lg, ints._door_y("tunnels", "lines")])
	# the stair hut's own box never counts as the ground at its door, however often the door ground is refreshed
	for i in 4:
		ints._refresh_door_ground("tunnels")
	var hut: Node3D = ints._panels.get_node("tunnels_lines")
	check("hut_stays_on_ground", absf(hut.position.y - lg) < 0.05, "hut %.2f ground %.2f" % [hut.position.y, lg])

	# dockyard: crates and the cash cage
	_stand_at_door("dockyard")
	ints.enter("dockyard")
	await frames(5)
	var cr: int = ints.prompt_id("dockyard", "crate_2")
	if cr >= 0:
		(interact.items[cr].callback as Callable).call(cr)
	check("lift_crate", interact.carrying() == 2 and String(interact.hands.get("name", "")) == "Crate")
	ints.exit()
	await frames(5)
	interact.drop_hands()

	# 5. far from every door everything is freed; markers still resolve from the cache; taken stays taken
	player.place(Vector3(4000, Terrain.height(4000, 4000) + 50.0, 4000), 0.0)
	await frames(40)
	check("stream_out_far", ints._roots.is_empty(), str(ints._roots.keys()))
	check("markers_after_free", ints.marker("havisham", "safe").is_finite() and ints.marker("tunnels", "chamber").is_finite())
	ints.ensure_built("warehouse")
	check("taken_stays_taken", ints.object_node("warehouse", "cash") == null and ints.object_node("warehouse", "pallet_2") != null)
	# portal shut by a mission
	ints.set_portal_enabled("warehouse", "main", false)
	var wp: int = ints._out_prompts["warehouse/main"]
	(interact.items[wp].callback as Callable).call(wp)
	check("portal_locked", ints.is_inside() == "" and String(interact.items[wp].text) == "Locked")

	print("TEST interiors %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)
