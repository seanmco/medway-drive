extends Node
## Climbing for the on-foot player (STORY_MODE mission 2 "The Cone": up Waghorn's plinth; mission 8 "The Lady
## on the Walls": up Rochester Castle's curtain wall). Only marked surfaces can be climbed: each one is a
## climbable face with a foot point (`base`, on the ground against the face) and a `top` point to stand on.
## Each surface gets an Area3D on Layers.CLIMBABLE over the face (so probes with Layers.CLIMB_MASK see it), an
## optional invisible standing platform (StaticBody3D on Layers.WORLD) at the top, and two prompts through
## scripts/interact.gd: "Climb" at the foot and "Climb down" on top.
##
## A climb: the player stops being a physics body (player.set_active(false), camera still following), steps
## to the face, climbs hand over hand at CLIMB_SPEED m/s, hauls himself over the top (mantle) and stands
## there as an ordinary on-foot player again; climbing down plays it backwards. The figure (scripts/figure.gd)
## is posed by this node while it climbs: its own _process is paused and the pose channels are written here,
## so when it takes over again it blends smoothly from the climbing pose.
##
## ======================================== INTEGRATION (main.gd) ========================================
## 1. Preload and field:   const Climb = preload("res://scripts/climb.gd")      var climb: Node
## 2. In _setup_world(), after the on-foot module (player, interact, car_entry; player.gd INTEGRATION 2):
##        climb = Climb.new(); climb.name = "Climb"; add_child(climb); climb.setup(self)
##        climb.add_story_spots()      # Waghorn's plinth (Chatham) and four Rochester Castle curtain-wall sections
##    setup(game) reads game.player and game.interact (optional: without it call climb.try_climb() on a key).
## 3. Teleports, _show_menu() and new mission starts: climb.cancel() (puts the player back on his feet where he
##    is; harmless when not climbing).
## 4. Missions: climb.top_of(id) / climb.base_of(id) give the points (a dead-drop or the cone goes at top_of),
##    climb.is_on(id) is true while the player stands on that top, signals climbed(id) / climbed_down(id).
##    climb.set_enabled(id, on) hides a surface's prompts (a mission can open the castle wall only at night).
## player.gd hooks (NOT edited; all optional - climbing works today through set_active / set_camera_follow /
## control_enabled / place / figure, which player.gd already has):
##   a. `var climbing := false` field, set by this node (climb.gd writes it if it exists), so other systems can
##      tell a climbing player from one riding in a car (both have active == false):
##          in climb.gd it is set with  if "climbing" in player: player.climbing = on
##   b. In _physics_process(), first line after `if not active: return`, nothing is needed (climb owns the body
##      while active is false).
##   c. Optional key: if a dedicated "climb" action is wanted instead of E, add to ACTIONS
##          ["climb", "Climb", [KEY_C], [JOY_BUTTON_Y], []]
##      and in main._unhandled_input:  elif e.is_action_pressed("climb") and climb != null and climb.try_climb(): pass
## figure.gd (NOT edited): uses its pose arrays `_c` and `_apply()` and set_process(); an optional cleaner hook
##   would be `func set_external_pose(on: bool)` there, which this node would call if it exists.
## Headless test: godot --headless --path . --fixed-fps 60 --script res://tools/climb_test.gd
## Cost: nothing per frame when nobody climbs except a 5 Hz on-top check; one Area3D and at most one box per surface.
## =========================================================================================================

const Layers = preload("res://scripts/layers.gd")
const Figure = preload("res://scripts/figure.gd")

signal climb_started(id: String, up: bool)
signal climbed(id: String)
signal climbed_down(id: String)

const CLIMB_SPEED := 1.15        # m/s up a face (down a little faster)
const DOWN_SPEED := 1.5
const REACH_T := 0.3             # stepping to the face
const MANTLE_T := 0.7            # over the top
const HANG := 1.05               # the climb ends with the hips this far below the top, hands on it
const PROMPT_R := 1.5
const START_R := 3.0             # climb() without force needs the player this close to the foot
const ON_TOP_R := 4.0

## Waghorn's statue (scripts/lm_chatham.gd STATUE_C and _waghorn_statue): plinth cap at 3.45 m above its base,
## which stands 0.12 m above the ground; the cap is 1.7 m square. Climbed from the south.
const STATUE_C := Vector2(-537.5, 960.6)
## Rochester Castle curtain wall (OSM "Rochester Castle" outline, which traces both faces of the masonry; the
## wall itself and its collision are LmRochester._castle_curtain). Each section: [point on or just outside the outer
## face, outward normal, wall thickness, length of walkway]; add_story_spots() finds the real face and walk there.
const CASTLE_C := Vector2(-1998.8, -23.5)
const TOP_HALF := 0.35           # half the side of the small box under a castle climb's top
const CASTLE_WALLS := {
	"castle_east": [Vector2(-1930.2, 44.1), Vector2(0.73, 0.68), 1.5, 8.0],
	"castle_south": [Vector2(-1970.0, 80.1), Vector2(0.674, 0.739), 2.3, 10.0],
	"castle_west": [Vector2(-2022.6, -43.3), Vector2(-0.94, -0.34), 0.95, 8.0],
	"castle_north": [Vector2(-2012.2, -73.9), Vector2(-0.978, -0.206), 3.1, 6.0],
}

var game: Node = null
var player: Node = null
var interact: Node = null
var surfaces := {}               # id -> {"id", "base", "top", "enabled", "area", "platform", "p_up", "p_down", ...}
var climbing := ""               # id being climbed, "" when not
var going_up := true
var on_top := ""                 # id whose top the player is standing on
var holder: Node3D

var _path: Array = []            # [[from Vector3, to Vector3, seconds, pose]]
var _seg := 0
var _t := 0.0
var _yaw := 0.0
var _saved_control := true
var _check_t := 0.0
var _clock := 0.0


func setup(g: Node, p: Node = null) -> void:
	game = g
	player = p if p != null else (g.get("player") if g != null else null)
	interact = g.get("interact") if g != null else null
	if holder == null:
		holder = Node3D.new()
		holder.name = "Climbables"
		add_child(holder)


# ---------- surfaces ----------

## Register a climbable face. base: on the ground at the foot of the face; top: where the player stands after.
## opts: text ("Climb"), down_text ("Climb down"), radius (PROMPT_R), enabled (true),
##       platform: Vector3 size of a standing box whose top face is at top.y (Vector3.ZERO: none, the top must
##       be solid already), platform_center: Vector3 (default top), platform_y (default top.y), platform_yaw (radians),
##       width: face width for the CLIMBABLE marker (1.2).
func add_surface(id: String, base: Vector3, top: Vector3, opts := {}) -> String:
	remove_surface(id)
	if holder == null:
		setup(game, player)
	var flat := Vector2(top.x - base.x, top.z - base.z)
	var yaw := atan2(-flat.x, -flat.y) if flat.length() > 0.01 else 0.0     # facing the face (0 looks along -Z)
	var s := {"id": id, "base": base, "top": top, "yaw": yaw, "enabled": opts.get("enabled", true),
		"text": opts.get("text", "Climb"), "down_text": opts.get("down_text", "Climb down"),
		"radius": float(opts.get("radius", PROMPT_R)), "p_up": -1, "p_down": -1}
	# the climbable marker: a thin box over the face, from the foot to the top
	var area := Area3D.new()
	area.name = "Climb_" + id
	area.collision_layer = Layers.CLIMBABLE
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("climb_id", id)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	var h := maxf(top.y - base.y, 0.5)
	bx.size = Vector3(float(opts.get("width", 1.2)), h, 0.3)
	cs.shape = bx
	area.add_child(cs)
	holder.add_child(area)
	# holder sits at the origin under a plain Node, so local transforms are world transforms
	area.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(base.x, base.y + h * 0.5, base.z) + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.35)
	s["area"] = area
	var psize: Vector3 = opts.get("platform", Vector3.ZERO)
	if psize != Vector3.ZERO:
		var sb := StaticBody3D.new()
		sb.name = "ClimbTop_" + id
		sb.collision_layer = Layers.WORLD
		sb.collision_mask = 0
		var pcs := CollisionShape3D.new()
		var pb := BoxShape3D.new()
		pb.size = psize
		pcs.shape = pb
		sb.add_child(pcs)
		holder.add_child(sb)
		var pc: Vector3 = opts.get("platform_center", top)
		sb.transform = Transform3D(Basis(Vector3.UP, float(opts.get("platform_yaw", yaw))), Vector3(pc.x, float(opts.get("platform_y", top.y)) - psize.y * 0.5, pc.z))
		s["platform"] = sb
	surfaces[id] = s
	_add_prompts(s)
	return id


## A climbable made elsewhere (a landmark builds its own Area3D over a face): its position is the foot.
func register_area(area: Area3D, top: Vector3, opts := {}) -> String:
	var id: String = opts.get("id", str(area.name))
	area.collision_layer |= Layers.CLIMBABLE
	area.set_meta("climb_id", id)
	return add_surface(id, area.global_position, top, opts)


func remove_surface(id: String) -> void:
	if not surfaces.has(id):
		return
	var s: Dictionary = surfaces[id]
	_remove_prompts(s)
	for k in ["area", "platform"]:
		var n = s.get(k)
		if n != null and is_instance_valid(n):
			n.queue_free()
	surfaces.erase(id)


func set_enabled(id: String, on: bool) -> void:
	if not surfaces.has(id):
		return
	surfaces[id].enabled = on
	if interact != null:
		for k in ["p_up", "p_down"]:
			if int(surfaces[id][k]) >= 0:
				interact.set_enabled(int(surfaces[id][k]), on)


func top_of(id: String) -> Vector3:
	return surfaces[id].top if surfaces.has(id) else Vector3.INF


func base_of(id: String) -> Vector3:
	return surfaces[id].base if surfaces.has(id) else Vector3.INF


func is_on(id: String) -> bool:
	return on_top == id and climbing == ""


func busy() -> bool:
	return climbing != ""


func _add_prompts(s: Dictionary) -> void:
	if interact == null or not interact.has_method("add"):
		return
	var id: String = s.id
	s.p_up = interact.add({"pos": (s.base as Vector3) + Vector3(0, 0.9, 0), "text": s.text, "radius": s.radius,
		"enabled": s.enabled, "callback": func(_i: int) -> void: climb(id)})
	s.p_down = interact.add({"pos": (s.top as Vector3) + Vector3(0, 0.9, 0), "text": s.down_text, "radius": s.radius,
		"enabled": s.enabled, "callback": func(_i: int) -> void: climb_down(id)})


func _remove_prompts(s: Dictionary) -> void:
	if interact == null:
		return
	for k in ["p_up", "p_down"]:
		if int(s.get(k, -1)) >= 0:
			interact.remove(int(s[k]))
			s[k] = -1


# ---------- the story's climbs ----------

## Where castle section id is climbed: [foot on the ground, standing point on the wall walk, height of the lowest
## corner of the walk round it]. The face is the first masonry met going in from the section's point, and the
## standing point is the middle of the walk there, at the height it is built (LmRochester.curtain_walk_y).
static func castle_points(id: String) -> Array:
	var w: Array = CASTLE_WALLS[id]
	var nrm: Vector2 = (w[1] as Vector2).normalized()
	var face := NAN
	var back := 0.0
	for i in 60:
		var d := -0.2 + i * 0.05
		var q: Vector2 = (w[0] as Vector2) - nrm * d
		if is_nan(LmRochester.curtain_walk_y(q.x, q.y)):
			if not is_nan(face):
				break
			continue
		if is_nan(face):
			face = d
		back = d
	if is_nan(face):
		face = 0.0
		back = float(w[2])
	var outer: Vector2 = (w[0] as Vector2) - nrm * face
	var mid := outer - nrm * minf(back - face, float(w[2])) * 0.5
	var y := LmRochester.curtain_walk_y(mid.x, mid.y)
	if is_nan(y):
		y = Terrain.height(mid.x, mid.y) + 3.5
	var low := y
	var along := Vector2(-nrm.y, nrm.x)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var q := mid + (nrm * c.x + along * c.y) * TOP_HALF
		var cy := LmRochester.curtain_walk_y(q.x, q.y)
		if not is_nan(cy):
			low = minf(low, cy)
	var foot := outer + nrm * 0.45
	return [Vector3(foot.x, Terrain.ground(foot.x, foot.y), foot.y), Vector3(mid.x, y, mid.y), low]


## Waghorn's plinth (mission 2) and four sections of Rochester Castle's curtain wall (mission 8).
func add_story_spots() -> void:
	_add_waghorn()
	for id in CASTLE_WALLS:
		_add_castle(id)


func _add_castle(id: String) -> void:
	var w: Array = CASTLE_WALLS[id]
	var along := Vector2(-(w[1] as Vector2).y, (w[1] as Vector2).x)
	var pts := castle_points(id)
	# the wall is solid (LmRochester); the small box, buried just under the walk, only holds the player up if the
	# castle's model has not arrived yet
	add_surface(id, pts[0], pts[1], {"text": "Climb the wall", "platform": Vector3(TOP_HALF * 2.0, 0.4, TOP_HALF * 2.0),
		"platform_y": float(pts[2]) - 0.02, "platform_yaw": atan2(along.x, along.y), "width": 2.0})


func _add_waghorn() -> void:
	var gy := Terrain.ground(STATUE_C.x, STATUE_C.y)
	var y0 := gy + 0.12
	var foot := STATUE_C + Vector2(0.0, 2.15)
	add_surface("waghorn", Vector3(foot.x, Terrain.ground(foot.x, foot.y), foot.y),
		Vector3(STATUE_C.x, y0 + 3.45, STATUE_C.y + 0.72),
		{"text": "Climb the statue", "platform": Vector3(1.7, 0.4, 1.7),
		"platform_center": Vector3(STATUE_C.x, 0.0, STATUE_C.y), "platform_yaw": 0.0, "width": 1.9})


## Tile key's ground is in (main._tile_ready). The spots are added at start-up, before any tile, so Waghorn's stands on
## the survey until now, and his statue on the ground as drawn: put the climb where the statue is.
func tile_ready(key: String) -> void:
	for id: String in CASTLE_WALLS:
		if not surfaces.has(id) or climbing == id or on_top == id:
			continue
		var b: Vector3 = surfaces[id].base
		if key == "%d_%d" % [floori(b.x / Terrain.TILE), floori(b.z / Terrain.TILE)]:
			var was_on: bool = surfaces[id].enabled
			_add_castle(id)
			set_enabled(id, was_on)
	if key != "%d_%d" % [floori(STATUE_C.x / Terrain.TILE), floori(STATUE_C.y / Terrain.TILE)] or not surfaces.has("waghorn"):
		return
	if climbing == "waghorn" or on_top == "waghorn":
		return
	var on: bool = surfaces.waghorn.enabled
	_add_waghorn()
	set_enabled("waghorn", on)


# ---------- climbing ----------

## The nearest enabled climb the player can start now (up from a foot, or down from a top), or "".
func nearest() -> Array:
	if player == null:
		return ["", true]
	var p: Vector3 = player.global_position
	var best := INF
	var out := ["", true]
	for id in surfaces:
		var s: Dictionary = surfaces[id]
		if not s.enabled:
			continue
		for up in [true, false]:
			var q: Vector3 = s.base if up else s.top
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d <= float(s.radius) and absf(q.y - p.y) < 1.2 and d < best:
				best = d
				out = [id, up]
	return out


## Start the nearest climb (for a key of its own, or without interact.gd). True if one started.
func try_climb() -> bool:
	var n := nearest()
	if n[0] == "":
		return false
	return climb(n[0]) if n[1] else climb_down(n[0])


## Climb surface id from its foot. force: from wherever the player is (scripted).
func climb(id: String, force := false) -> bool:
	if not _can_start(id):
		return false
	var s: Dictionary = surfaces[id]
	var p: Vector3 = player.global_position
	if not force and Vector2(p.x - s.base.x, p.z - s.base.z).length() > START_R:
		return false
	var base: Vector3 = s.base
	var top: Vector3 = s.top
	var hang := Vector3(base.x, maxf(top.y - HANG, base.y), base.z)
	_path = [[p, base, REACH_T, "reach"],
		[base, hang, maxf((hang.y - base.y) / CLIMB_SPEED, 0.2), "climb"],
		[hang, top, MANTLE_T, "mantle"]]
	_begin(id, true, s.yaw)
	return true


## Climb down from the top of surface id (the player must be on it, unless force).
func climb_down(id: String, force := false) -> bool:
	if not _can_start(id):
		return false
	var s: Dictionary = surfaces[id]
	var p: Vector3 = player.global_position
	var top: Vector3 = s.top
	if not force and (Vector2(p.x - top.x, p.z - top.z).length() > START_R or absf(p.y - top.y) > 1.5):
		return false
	var base: Vector3 = s.base
	var hang := Vector3(base.x, maxf(top.y - HANG, base.y), base.z)
	_path = [[p, top, REACH_T, "reach"],
		[top, hang, MANTLE_T, "mantle"],
		[hang, base, maxf((hang.y - base.y) / DOWN_SPEED, 0.2), "climb"]]
	_begin(id, false, s.yaw)
	return true


func _can_start(id: String) -> bool:
	if climbing != "" or player == null or not surfaces.has(id) or not surfaces[id].enabled:
		return false
	return bool(player.get("active")) and bool(player.get("control_enabled"))


func _begin(id: String, up: bool, yaw: float) -> void:
	climbing = id
	going_up = up
	_seg = 0
	_t = 0.0
	_yaw = yaw
	on_top = ""
	_saved_control = player.control_enabled
	player.control_enabled = false
	if player.has_method("set_camera_follow"):
		player.set_camera_follow(true)
	if player.has_method("set_active"):
		player.set_active(false)
	if "climbing" in player:
		player.climbing = true
	_figure_external(true)
	climb_started.emit(id, up)


## Stop a climb at once and put the player back on his feet where he is (teleport, menu, mission restart).
func cancel() -> void:
	if climbing == "":
		return
	var here: Vector3 = player.global_position
	_finish(here, false)


func _finish(at: Vector3, completed: bool) -> void:
	var id := climbing
	var up := going_up
	climbing = ""
	_path = []
	_figure_external(false)
	if "climbing" in player:
		player.climbing = false
	if player.has_method("set_active"):
		player.set_active(true)
	if player.has_method("set_camera_follow"):
		player.set_camera_follow(false)
	var keep_yaw = player.get("yaw")
	if player.has_method("place"):
		player.place(at, _yaw)
		if keep_yaw != null:
			player.yaw = keep_yaw      # the camera keeps looking where it was
	player.control_enabled = _saved_control
	if completed:
		if up:
			on_top = id
			climbed.emit(id)
		else:
			climbed_down.emit(id)


func _physics_process(dt: float) -> void:
	if climbing == "":
		_check_t -= dt
		if on_top != "" and _check_t <= 0.0:
			_check_t = 0.2
			_check_on_top()
		return
	if player == null or not is_instance_valid(player):
		climbing = ""
		return
	_clock += dt
	var seg: Array = _path[_seg]
	_t += dt / maxf(float(seg[2]), 0.001)
	var u := clampf(_t, 0.0, 1.0)
	var a: Vector3 = seg[0]
	var b: Vector3 = seg[1]
	var pos: Vector3
	if seg[3] == "mantle":
		# up first, then over (or over first, then down, when climbing down)
		var k := smoothstep(0.0, 1.0, u)
		var vy := minf(k * 1.6, 1.0) if going_up else maxf(k * 1.6 - 0.6, 0.0)
		var hz := clampf(k * 1.6 - 0.6, 0.0, 1.0) if going_up else minf(k * 1.6, 1.0)
		pos = Vector3(lerpf(a.x, b.x, hz), lerpf(a.y, b.y, vy), lerpf(a.z, b.z, hz))
	else:
		pos = a.lerp(b, smoothstep(0.0, 1.0, u) if seg[3] == "reach" else u)
	player.global_position = pos
	var fig = player.get("figure")
	if fig != null:
		fig.rotation.y = lerp_angle(fig.rotation.y, _yaw, 1.0 - exp(-14.0 * dt))
	_pose(seg[3], u)
	if _t >= 1.0:
		_t = 0.0
		_seg += 1
		if _seg >= _path.size():
			_finish(b, true)


func _check_on_top() -> void:
	if not surfaces.has(on_top) or player == null:
		on_top = ""
		return
	var top: Vector3 = surfaces[on_top].top
	var p: Vector3 = player.global_position
	if Vector2(p.x - top.x, p.z - top.z).length() > ON_TOP_R or p.y < top.y - 1.2 or not player.active:
		on_top = ""


# ---------- the figure's pose while climbing ----------

func _figure_external(on: bool) -> void:
	var fig = player.get("figure") if player != null else null
	if fig == null:
		return
	if fig.has_method("set_external_pose"):
		fig.set_external_pose(on)
	else:
		fig.set_process(not on)
	if not on and fig.has_method("play"):
		fig.play("")


## Write the figure's pose channels (scripts/figure.gd order) for a climb stage at u (0..1) and apply them.
func _pose(stage: String, u: float) -> void:
	var fig = player.get("figure") if player != null else null
	if fig == null or not ("_c" in fig) or not fig.has_method("_apply"):
		return
	var c: PackedFloat32Array = fig._c
	if c.size() < Figure.NCH:
		return
	var k: float = fig.get("_k") if fig.get("_k") != null else 1.0
	var tgt := climb_pose(stage, u, _clock, k, going_up)
	var a := 1.0 - exp(-18.0 * get_physics_process_delta_time())
	for i in Figure.NCH:
		c[i] = lerpf(c[i], tgt[i], a)
	fig._c = c
	fig._apply(0.0)


## Pose channels for one climb stage (pure: the test checks it). Hands reach up in turn and the knees lift in
## turn while climbing; the mantle crouches over the top with the arms pushing down; the reach steps in.
static func climb_pose(stage: String, u: float, clock: float, k := 1.0, up := true) -> PackedFloat32Array:
	var t := PackedFloat32Array()
	t.resize(Figure.NCH)
	match stage:
		"climb":
			var ph := clock * TAU * (0.9 if up else 1.1)
			var s := sin(ph)
			t[Figure.SH_L] = 2.55 + 0.45 * s
			t[Figure.SH_R] = 2.55 - 0.45 * s
			t[Figure.EL_L] = 0.35 + 0.5 * maxf(-s, 0.0)
			t[Figure.EL_R] = 0.35 + 0.5 * maxf(s, 0.0)
			t[Figure.SHO_L] = 0.15
			t[Figure.SHO_R] = 0.15
			t[Figure.HIP_L] = 0.55 + 0.6 * maxf(-s, 0.0)
			t[Figure.HIP_R] = 0.55 + 0.6 * maxf(s, 0.0)
			t[Figure.KNEE_L] = -0.7 - 0.9 * maxf(-s, 0.0)
			t[Figure.KNEE_R] = -0.7 - 0.9 * maxf(s, 0.0)
			t[Figure.ANK_L] = 0.3
			t[Figure.ANK_R] = 0.3
			t[Figure.SPINE] = -0.12
			t[Figure.HEAD] = -0.35        # looking up the face
			t[Figure.RZ] = -0.05 * k
		"mantle":
			var w := sin(PI * clampf(u, 0.0, 1.0))
			t[Figure.SH_L] = lerpf(2.3, 0.35, u)
			t[Figure.SH_R] = lerpf(2.3, 0.35, u)
			t[Figure.EL_L] = 0.25
			t[Figure.EL_R] = 0.25
			t[Figure.HIP_L] = 1.5 * w + 0.2
			t[Figure.HIP_R] = 0.7 * w
			t[Figure.KNEE_L] = -2.0 * w
			t[Figure.KNEE_R] = -1.1 * w
			t[Figure.SPINE] = -0.7 * w
			t[Figure.HEAD] = 0.2 * w
			t[Figure.RY] = -0.25 * w * k
		_:   # reach: a step to the face, arms coming up
			t[Figure.SH_L] = 1.6 * u
			t[Figure.SH_R] = 1.9 * u
			t[Figure.EL_L] = 0.6
			t[Figure.EL_R] = 0.5
			t[Figure.HIP_L] = 0.35 * u
			t[Figure.KNEE_L] = -0.4 * u
			t[Figure.SPINE] = -0.08
	return t
