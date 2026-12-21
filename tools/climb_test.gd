extends SceneTree
## Headless test of climbing (scripts/climb.gd; STORY_MODE missions 2 and 8). A real player (scripts/player.gd)
## on a floor climbs a 3 m wall marked climbable, stands on top, climbs down, climbs a plinth whose top is only
## an added standing platform, starts a climb through the interact prompt (E), and a climb is cancelled. Also
## checks the climbing pose, the CLIMBABLE marker and the story spots (Waghorn's plinth, the castle walls).
##   godot --headless --path . --fixed-fps 60 --script res://tools/climb_test.gd

const Player = preload("res://scripts/player.gd")
const Interact = preload("res://scripts/interact.gd")
const Climb = preload("res://scripts/climb.gd")
const Layers = preload("res://scripts/layers.gd")
const Figure = preload("res://scripts/figure.gd")


class FakeGame extends Node3D:
	var player: CharacterBody3D
	var interact: Node = null
	var playing := true


var fails := 0
var checks := 0
var game: FakeGame
var climb: Node
var player: CharacterBody3D
var events: Array = []


func _initialize() -> void:
	_watchdog()
	_run()


func _watchdog() -> void:
	await create_timer(120.0, true, true, true).timeout
	print("TEST climb FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	checks += 1
	print("  %s %s %s" % ["ok  " if ok else "FAIL", name, detail])
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _box(size: Vector3, pos: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	sb.position = pos
	game.add_child(sb)


func _climb_frames(id: String) -> int:
	for i in 900:
		await physics_frame
		if climb.climbing != id:
			return i
	return -1


func _run() -> void:
	await process_frame
	game = FakeGame.new()
	root.add_child(game)
	_box(Vector3(60, 1, 60), Vector3(0, -0.5, 0))             # floor, top at y 0
	_box(Vector3(4, 3, 1), Vector3(0, 1.5, -1.5))             # wall: face at z -1, top at y 3
	player = Player.new()
	player.name = "Player"
	game.add_child(player)
	game.player = player
	player.setup(game)
	var it := Interact.new()
	it.name = "Interact"
	game.add_child(it)
	it.setup(game)
	game.interact = it
	climb = Climb.new()
	climb.name = "Climb"
	game.add_child(climb)
	climb.setup(game)
	climb.climbed.connect(func(id): events.append("up:" + id))
	climb.climbed_down.connect(func(id): events.append("down:" + id))
	player.place(Vector3(0, 0.05, 4.0), 0.0)
	await frames(30)
	check("player stands on the floor", player.grounded and absf(player.global_position.y) < 0.1, "y %.2f" % player.global_position.y)

	climb.add_surface("wall", Vector3(0, 0, -0.6), Vector3(0, 3.0, -1.5), {"text": "Climb"})
	check("surface registered with prompts", climb.surfaces.has("wall") and int(climb.surfaces.wall.p_up) >= 0 and int(climb.surfaces.wall.p_down) >= 0)
	# the CLIMBABLE marker is found by a climb probe in front of the face
	await frames(2)
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.3
	q.shape = sph
	q.transform = Transform3D(Basis(), Vector3(0, 1.5, -0.95))
	q.collide_with_areas = true
	q.collide_with_bodies = false
	q.collision_mask = Layers.CLIMBABLE
	var hits := game.get_world_3d().direct_space_state.intersect_shape(q, 4)
	var found := false
	for h in hits:
		if h.collider is Area3D and h.collider.get_meta("climb_id", "") == "wall":
			found = true
	check("CLIMBABLE marker over the face", found, "%d hits" % hits.size())

	check("too far from the foot: no climb", not climb.climb("wall"))
	player.place(Vector3(0, 0.05, -0.5), 0.0)
	await frames(10)
	var start_y := player.global_position.y
	check("climb starts at the foot", climb.climb("wall"))
	check("player is not a physics body while climbing", not player.active and not player.control_enabled)
	var fig: Node3D = player.figure
	check("figure posed by the climber", not fig.is_processing())
	# mid-climb: arms up the face
	await frames(int(Engine.physics_ticks_per_second * (Climb.REACH_T + 0.6)))
	var arm := fig._sh_l.rotation.x as float
	check("arms reach up while climbing", arm > 1.6, "shoulder %.2f rad" % arm)
	check("rising up the face", player.global_position.y > start_y + 0.3, "y %.2f" % player.global_position.y)
	var n := await _climb_frames("wall")
	check("climb ends", n >= 0, "%d more frames" % n)
	check("climbed signal", events.has("up:wall"))
	await frames(30)
	var p := player.global_position
	check("stands on top of the wall", player.active and player.grounded and absf(p.y - 3.0) < 0.15 and p.z < -1.0, "at %s" % str(p))
	check("on top flag", climb.is_on("wall"))
	check("figure has its own animation back", fig.is_processing() and player.control_enabled)

	# down again
	check("climb down starts on top", climb.climb_down("wall"))
	n = await _climb_frames("wall")
	await frames(20)
	p = player.global_position
	check("back at the foot", n >= 0 and player.grounded and absf(p.y) < 0.15 and absf(p.z + 0.6) < 0.3, "at %s" % str(p))
	check("climbed_down signal and off the top", events.has("down:wall") and not climb.is_on("wall"))

	# a plinth with nothing solid on top: the added platform holds the player up
	_box(Vector3(2, 2.75, 2), Vector3(8, 1.375, 0))           # the solid die stops at 2.75; the cap is visual only
	climb.add_surface("plinth", Vector3(8, 0, 1.6), Vector3(8, 3.45, 0.6), {"platform": Vector3(1.7, 0.4, 1.7),
		"platform_center": Vector3(8, 0, 0), "platform_yaw": 0.0})
	check("forced climb from anywhere", climb.climb("plinth", true))
	await _climb_frames("plinth")
	await frames(60)
	p = player.global_position
	check("stands on the platform at 3.45 m", player.grounded and absf(p.y - 3.45) < 0.12, "y %.2f" % p.y)

	# through the prompt: E at the foot of the wall
	player.place(Vector3(0, 0.05, -0.4), 0.0)
	await frames(20)
	Input.action_press("interact")
	await frames(3)
	Input.action_release("interact")
	await frames(2)
	check("the interact key starts the climb", climb.climbing == "wall", "climbing '%s', focus %d" % [climb.climbing, it.focus_id])
	await frames(30)
	climb.cancel()
	check("cancel puts the player back on his feet", climb.climbing == "" and player.active and player.control_enabled and fig.is_processing())
	await frames(60)

	# a disabled surface does not start
	climb.set_enabled("wall", false)
	player.place(Vector3(0, 0.05, -0.5), 0.0)
	await frames(10)
	check("disabled surface: no climb", not climb.climb("wall"))
	climb.set_enabled("wall", true)

	# pose maths
	var pz := Climb.climb_pose("climb", 0.5, 0.0, 1.0, true)
	var pm := Climb.climb_pose("mantle", 0.5, 0.0, 1.0, true)
	check("climb pose: both arms above the head", pz[Figure.SH_L] > 2.0 and pz[Figure.SH_R] > 2.0)
	check("mantle pose: crouched over the top", pm[Figure.SPINE] < -0.5 and pm[Figure.KNEE_L] < -1.5)

	# the story's climbs
	climb.add_story_spots()
	var w: Dictionary = climb.surfaces.get("waghorn", {})
	var wh := float(w.top.y - w.base.y) if not w.is_empty() else 0.0
	check("Waghorn's plinth registered", not w.is_empty() and wh > 3.0 and wh < 4.2, "climb %.2f m" % wh)
	var walls_ok := true
	var desc := ""
	for id in Climb.CASTLE_WALLS:
		var s: Dictionary = climb.surfaces.get(id, {})
		if s.is_empty():
			walls_ok = false
			continue
		var h := float(s.top.y - s.base.y)
		var d := Vector2(s.top.x - s.base.x, s.top.z - s.base.z).length()
		desc += "%s %.1f m up, %.1f m in; " % [id, h, d]
		if h < 2.0 or h > 8.0 or d > 3.0:
			walls_ok = false
	check("castle curtain-wall sections registered", walls_ok, desc)

	print("TEST climb %s (%d failed of %d)" % ["PASS" if fails == 0 else "FAIL", fails, checks])
	quit(0 if fails == 0 else 1)
