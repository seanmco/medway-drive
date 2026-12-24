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
	var arm := float(fig._c[Figure.SH_L])
	check("arms reach up while climbing", arm > 1.6, "shoulder %.2f rad" % arm)
	var hand_y: float = fig.attach("hand_l").global_position.y
	var head_y: float = fig.attach("head").global_position.y
	check("hand above the head while climbing", hand_y > head_y, "hand %.2f head %.2f" % [hand_y, head_y])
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

	await _castle()

	print("TEST climb %s (%d failed of %d)" % ["PASS" if fails == 0 else "FAIL", fails, checks])
	quit(0 if fails == 0 else 1)


## The real curtain wall (LmRochester) in the world: the player climbs each section, stands on the built walk, is held
## by the parapet, walks to mission 8's dead-drop and climbs down again; the wall and the parapet are solid.
func _castle() -> void:
	var wall: Node3D = LmRochester._castle_curtain()
	game.add_child(wall)
	await frames(3)
	var space := game.get_world_3d().direct_space_state
	for id in Climb.CASTLE_WALLS:
		var s: Dictionary = climb.surfaces[id]
		var base: Vector3 = s.base
		var top: Vector3 = s.top
		var nrm := Vector3(base.x - top.x, 0, base.z - top.z).normalized()
		_box(Vector3(3, 1, 3), base + nrm * 1.6 - Vector3(0, 0.5, 0))
		_box(Vector3(1, 1, 1), base - Vector3(0, 0.5, 0))
		await frames(2)
		check(id + ": top on the built walk", absf(top.y - LmRochester.curtain_walk_y(top.x, top.z)) < 0.01, "%.2f" % top.y)
		# a ray at the wall from outside meets masonry at half height and just under the walk's outer part
		for h: float in [0.4, 0.8]:
			var y := lerpf(base.y, LmRochester._walk_raw(Vector2(top.x, top.z) + Vector2(nrm.x, nrm.z) * 0.3), h)
			var a := Vector3(base.x, y, base.z) + nrm * 2.0
			var q := PhysicsRayQueryParameters3D.create(a, a - nrm * 4.5, Layers.WORLD)
			check("%s: wall solid at %.0f%% of its height" % [id, h * 100.0], not space.intersect_ray(q).is_empty())
		player.place(base + Vector3(0, 0.05, 0), 0.0)
		await frames(10)
		check(id + ": climb starts", climb.climb(id))
		var n := await _climb_frames(id)
		await frames(40)
		var p := player.global_position
		check(id + ": stands on the walk", n >= 0 and player.grounded and absf(p.y - top.y) < 0.15 and
			Vector2(p.x - top.x, p.z - top.z).length() < 0.4, "at %s, walk %.2f" % [p, LmRochester.curtain_walk_y(p.x, p.z)])
		if id == "castle_south":
			var drop := _dead_drop()
			check("dead-drop on the walk", absf(drop.y - LmRochester.curtain_walk_y(drop.x, drop.z)) < 0.05, str(drop))
			n = await _walk_to(drop, 0.5, 400)
			p = player.global_position
			check("walks along the wall to the dead-drop", n >= 0 and player.grounded and absf(p.y - drop.y) < 0.4, "%d frames, at %s" % [n, p])
			# lean on the parapet there for two seconds: it holds
			await _walk_to(drop + nrm * 5.0, 0.1, 120)
			p = player.global_position
			check("the parapet holds him", p.y > drop.y - 0.6 and Vector2(p.x - drop.x, p.z - drop.z).length() < 1.6, "at %s" % p)
			n = await _walk_to(top, 0.5, 400)
			check("walks back to the climb", n >= 0, "at %s" % player.global_position)
		check(id + ": climbs down", climb.climb_down(id))
		n = await _climb_frames(id)
		await frames(20)
		p = player.global_position
		check(id + ": back at the foot", n >= 0 and player.grounded and absf(p.y - base.y) < 0.2, "at %s" % p)


func _dead_drop() -> Vector3:
	for st: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/story_08.json")).steps:
		if st.type == "carry":
			return Vector3(st.x, st.y, st.z)
	return Vector3.INF


## Hold forward with the camera turned to `to` until within r of it (flat). Frames taken, -1 if not there in `most`.
func _walk_to(to: Vector3, r: float, most: int) -> int:
	var got := -1
	Input.action_press("move_forward")
	for i in most:
		var d := to - player.global_position
		if Vector2(d.x, d.z).length() < r:
			got = i
			break
		player.yaw = atan2(-d.x, -d.z)
		await physics_frame
	Input.action_release("move_forward")
	await frames(15)
	return got
