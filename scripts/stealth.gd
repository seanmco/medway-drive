extends Node
## Stealth for the quiet story missions (roadmap 2.0.0; STORY_MODE missions 6 Ghost Walk, 7 Stopped Clocks,
## 8 The Lady on the Walls, 9 Under the Lines, 13 The Boy at Upnor). Guards (scripts/guards.gd, the shared figure
## rig) walk patrol routes and look with a vision cone: a range, a half-angle, a line-of-sight ray against the
## world (Layers.SIGHT_MASK: buildings, ground, sight-only blockers; never cars or people) and the light at the
## target (night from daynight.night shortens sight; lit spots and the guard's own torch beam bring it back).
## Crouching and moving slowly make the player harder to see and quieter. Each guard has a detection meter
## (shown by scripts/stealth_ui.gd) and the states patrol / suspicious / search / alert. An alert raises the
## mission's response once: "fail" (missions.fail), "police" (wanted level), "rivals" or "none" (signal only).
## Mission 6's "follow without being seen" is follow_begin(): a target walks a route, glances back now and
## then, and the follow fails if the player falls too far behind or is seen by the target.
##
## ======================================== INTEGRATION (main.gd) ========================================
## 1. Preload and field:
##        const Stealth = preload("res://scripts/stealth.gd")
##        var stealth: Node = null
## 2. In _setup_world(), after player / car_entry, wanted / police and the daynight node exist (all are read
##    lazily, so order only matters for the first frame), and after missions if you want its fail hook:
##        stealth = Stealth.new(); stealth.name = "Stealth"; add_child(stealth); stealth.setup(self)
##    setup() makes the HUD (its own CanvasLayer, layer 4, hidden while nothing is running) and the input
##    action "crouch" if missing (C is "camera" in controls.gd, so the default is KEY_CTRL; pad: left stick click
##    is "sprint", so no pad button by default - see open issues in the report).
## 3. On menu return and on every teleport / spawn: stealth.end()
## 4. Missions (missions.gd owner): two step types that hand the step Dictionary straight here:
##        "stealth":      game.stealth.begin(step)       # keys below
##        "stealth_end":  game.stealth.end()
##        "follow":       game.stealth.follow_begin(step)
##    stealth.end() is also called by itself on missions.mission_passed / mission_failed (connected in begin()).
## Reads (all optional): game.player (crouching, global_position), game.car_entry (driving(),
## focus_position()), game.daynight.night, game.missions.fail(text), game.wanted.set_level(n) / level.
##
## Step / begin() Dictionary:
##   {"guards": [{"route": [[x, y, z], ...] or [Marker3D, ...], "waits": [s, ...], "mode": "loop" | "pingpong" |
##                "once" | "stand", "yaw": deg (stand), "range": 22, "angle": 55, "hear": 9, "speed": 1.4,
##                "torch": true, "look": {figure look}, "snap_ground": true}],
##    "response": "fail" | "police" | "rivals" | "none",     default "fail"
##    "fail_text": "You were seen.", "police_level": 2,
##    "lamps": [[x, y, z, radius], ...]                       lit spots: full light within radius at night
##    "radio": 25.0}                                          an alerted guard calls guards within this many m
##
## API
##   setup(game)
##   begin(def: Dictionary) -> void                 end() -> void            active: bool
##   add_guard(route: Array, opts := {}) -> Node    remove_guard(id: int)    guard(id: int) -> Node
##   guard_ids() -> Array[int]                      max_meter() -> float     worst_state() -> String
##   add_lamp(pos: Vector3, radius: float)          light_at(pos: Vector3) -> float      (0 dark .. 1 lit)
##   make_noise(pos: Vector3, radius: float)        a thrown bottle, a dropped crate, a car horn
##   scare(pos: Vector3, radius := 14.0, needs_sight := true, secs := 6.0) -> int   guards who see pos flee
##   knock_out(id)                                  reset_alarm()            is_crouching() -> bool
##   follow_begin(def: Dictionary) -> Node          follow_end()             follow_distance() -> float
##       def: {"route", "waits", "speed": 1.3, "look", "node": Node3D (an outside walker instead of a route),
##             "max_dist": 35, "warn_dist": 25, "min_dist": 3.5, "lost_grace": 6, "glance_every": [6, 11],
##             "glance_time": 1.8, "range": 18, "angle": 50, "fail": true, "lost_text", "seen_text", "name": "Boz"}
##   Signals: state_changed(guard_id, state, old), alerted(guard_id, pos), alarm(pos, response), all_clear,
##            guard_down(guard_id), follow_warning(kind: "far" | "close" | "glance" | "ok"),
##            follow_failed(reason: "lost" | "seen"), follow_finished
## Test: godot --headless --path . --script res://tools/stealth_test.gd
## Cost: AI at 10 Hz, one sight ray per guard per tick only when the target is inside its cone; guards move
## every physics frame (one ground ray each). Budget 0.3 ms with 10 guards.
## =========================================================================================================
##
## WHAT player.gd NEEDS FOR CROUCH AND QUIET WALK (player.gd is not edited by this module):
##   var crouching := false
##   const CROUCH := 1.2                 # m/s top speed crouched (WALK is 1.8)
##   const CROUCH_H := 1.15              # capsule height crouched (so low cover hides you from the ray too)
##   In ACTIONS: ["crouch", "Crouch", [KEY_CTRL], [], []]   (and the same row in controls.gd ACTIONS)
##   _physics_process, with the other inputs:
##       if control_enabled and Input.is_action_just_pressed("crouch"): crouching = not crouching
##       if crouching: sprint = false; slow = true;  top speed = CROUCH (use CROUCH where it uses WALK for slow)
##       jumping stands up: if jump and crouching: crouching = false; jump = false
##       getting into a car stands up (set_active(false) -> crouching = false)
##   figure.gd: a "crouch" pose (hips down ~0.35 m, knees bent, spine forward) used while crouching, e.g.
##       figure.crouch = crouching  before set_motion(), blending the locomotion pose towards it.
##   The existing "walk" action (Alt, slow walk) already counts as quiet: stealth reads the player's real speed,
##   so slow walking is quieter and less visible than running without any change.
##   Until crouching exists, stealth reads player.get("crouching") as false (force_crouch overrides for tests).

const Guards = preload("res://scripts/guards.gd")
const Layers = preload("res://scripts/layers.gd")
const StealthUI = preload("res://scripts/stealth_ui.gd")

signal state_changed(guard_id: int, state: String, old: String)
signal alerted(guard_id: int, pos: Vector3)
signal alarm(pos: Vector3, response: String)
signal all_clear
signal guard_down(guard_id: int)
signal follow_warning(kind: String)
signal follow_failed(reason: String)
signal follow_finished

const TICK := 0.1
const NIGHT_DARK := 0.9            # light at full night with no lamp: 1 - NIGHT_DARK
const TORCH_HALF := 16.0           # degrees: inside the torch beam the target counts as lit
const TORCH_LIGHT := 0.85
const TORCH_NIGHT := 0.35          # torches on above this much night
const CHEST := 1.1
const CHEST_CROUCH := 0.7

var game: Node = null
var active := false
var guards: Array = []             # Guards nodes
var response := "fail"
var fail_text := "You were seen."
var police_level := 2
var radio := 25.0
var lamps: Array = []              # [Vector3, radius]
## The body guards look for; setup() uses game.player. Tests set it directly.
var target: Node3D = null
var force_crouch := -1             # -1 read the player, 0 standing, 1 crouched
var night_override := -1.0         # >= 0 replaces daynight.night (tests, scripted scenes)
var los_enabled := true            # false skips the sight ray (headless maths tests)
var ui: Control = null
var follow = null                  # the target being followed (a Guards node with role "target"), or null
var follow_node: Node3D = null     # an outside walker followed instead
var follow_def := {}

var _next_id := 1
var _t := 0.0
var _alarmed := false
var _last_pos := Vector3.INF
var _speed := 0.0
var _noises: Array = []            # [pos, radius] heard on the next tick
var _ray := PhysicsRayQueryParameters3D.new()
var _lost_t := 0.0
var _far_warned := false
var _close_warned := false
var _glance_warned := false
var _missions_hooked := false
var _worst := Guards.PATROL
var _follow_m := 0.0               # the outside walker's meter (follow with "node")
var _mission_bound := false        # begun while a mission ran: ends by itself when the mission is abandoned


func setup(g: Node) -> void:
	game = g
	if g != null and g.get("player") is Node3D:
		target = g.get("player")
	_ray.collision_mask = Layers.SIGHT_MASK
	_ray.hit_back_faces = true
	ensure_actions()
	if ui == null:
		var layer := CanvasLayer.new()
		layer.layer = 4
		layer.name = "StealthHUD"
		add_child(layer)
		ui = StealthUI.new()
		layer.add_child(ui)
		ui.setup(self)


static func ensure_actions() -> void:
	if not InputMap.has_action("crouch"):
		InputMap.add_action("crouch", 0.3)
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_CTRL
		InputMap.action_add_event("crouch", ev)


# ---------------- operations ----------------

func begin(def: Dictionary) -> void:
	end()
	active = true
	_alarmed = false
	response = str(def.get("response", "fail"))
	fail_text = str(def.get("fail_text", "You were seen."))
	police_level = int(def.get("police_level", 2))
	radio = float(def.get("radio", 25.0))
	for l in def.get("lamps", []):
		if l is Array and l.size() >= 4:
			add_lamp(Vector3(float(l[0]), float(l[1]), float(l[2])), float(l[3]))
	for gd in def.get("guards", []):
		if gd is Dictionary:
			add_guard(gd.get("route", []), gd)
	_hook_missions()


func end() -> void:
	for g in guards:
		if is_instance_valid(g):
			g.queue_free()
	guards.clear()
	lamps.clear()
	_noises.clear()
	follow_end()
	active = false
	_alarmed = false
	_worst = Guards.PATROL
	_last_pos = Vector3.INF          # no speed spike (a "sprint" heard by every guard) after a teleport / restart
	_speed = 0.0
	_t = 0.0
	_mission_bound = false
	if ui:
		ui.refresh()


func add_guard(route: Array, opts := {}) -> Node:
	var g = Guards.new()
	g.id = _next_id
	_next_id += 1
	g.name = "Guard%d" % g.id
	g.sight_range = float(opts.get("range", 22.0))
	g.sight_angle = float(opts.get("angle", 55.0))
	g.hear_radius = float(opts.get("hear", 9.0))
	g.speed = float(opts.get("speed", Guards.WALK))
	g.torch = bool(opts.get("torch", true))
	g.snap_ground = bool(opts.get("snap_ground", true))
	g.role = str(opts.get("role", "guard"))
	g.build(opts.get("look", {}))
	g.set_route(route, opts.get("waits", []), str(opts.get("mode", "loop")))
	if opts.has("yaw"):
		g.face_yaw = deg_to_rad(float(opts.yaw))
		if g.mode == "stand":
			g.home_yaw = g.face_yaw
	g.state_changed.connect(_on_guard_state)
	add_child(g)
	guards.append(g)
	active = true
	if ui:
		ui.refresh()
	return g


func remove_guard(id: int) -> void:
	var g = guard(id)
	if g:
		guards.erase(g)
		g.queue_free()


func guard(id: int) -> Node:
	for g in guards:
		if is_instance_valid(g) and g.id == id:
			return g
	return null


func guard_ids() -> Array[int]:
	var out: Array[int] = []
	for g in guards:
		if is_instance_valid(g) and g.role == "guard":
			out.append(g.id)
	return out


func knock_out(id: int) -> void:
	var g = guard(id)
	if g:
		g.knock_out()


func reset_alarm() -> void:
	_alarmed = false
	for g in guards:
		g.alerted_once = false


func add_lamp(pos: Vector3, radius: float) -> void:
	lamps.append([pos, radius])


func make_noise(pos: Vector3, radius: float) -> void:
	_noises.append([pos, radius])


## Guards that can see pos (inside their cone and range, in full light, with a clear ray) within radius run
## from it. Returns how many fled. needs_sight false: every guard within radius flees.
func scare(pos: Vector3, radius := 14.0, needs_sight := true, secs := 6.0) -> int:
	var n := 0
	for g in guards:
		if not is_instance_valid(g) or g.role != "guard" or g.state == Guards.OUT or g.state == Guards.FLEE:
			continue
		var gp: Vector3 = g.position
		if gp.distance_to(pos) > radius:
			continue
		if needs_sight:
			var r: float = Guards.detect_rate(g.eye_position(), g.view_yaw(), pos, g.sight_range, g.sight_angle,
				1.0, false, 1.0)
			if r <= 0.0 or not line_of_sight(g.eye_position(), pos + Vector3(0, CHEST, 0)):
				continue
		g.flee(pos, secs)
		n += 1
	return n


func night() -> float:
	if night_override >= 0.0:
		return night_override
	var dn = game.get("daynight") if game != null else null
	if dn != null:
		return float(dn.night)
	return 0.0


## Light at a place: 1 in daylight, 1 - NIGHT_DARK at full night, back up towards 1 near a lamp.
func light_at(pos: Vector3) -> float:
	var l := 1.0 - NIGHT_DARK * night()
	for lp in lamps:
		var d: float = (lp[0] as Vector3).distance_to(pos)
		var r: float = lp[1]
		if d < r:
			l = maxf(l, 1.0 - 0.6 * d / r)
	return clampf(l, 0.0, 1.0)


## The light a given guard sees the target in: the place's light, or its torch beam at night.
func light_for(g, tpos: Vector3) -> float:
	var l := light_at(tpos)
	if g.torch and night() > TORCH_NIGHT:
		var to: Vector3 = tpos - g.eye_position()
		var flat := Vector2(to.x, to.z)
		var yaw: float = g.view_yaw()
		var fwd := Vector2(-sin(yaw), -cos(yaw))
		if flat.length() < g.sight_range * 0.75 and flat.length() > 0.01:
			if rad_to_deg(acos(clampf(fwd.dot(flat.normalized()), -1.0, 1.0))) < TORCH_HALF:
				l = maxf(l, TORCH_LIGHT)
	return l


func is_crouching() -> bool:
	if force_crouch >= 0:
		return force_crouch == 1
	if target != null and target.get("crouching") != null:
		return bool(target.get("crouching"))
	return false


func target_position() -> Vector3:
	if game != null:
		var ce = game.get("car_entry")
		if ce != null and ce.has_method("driving") and ce.driving():
			return ce.focus_position()
	if target != null and is_instance_valid(target):
		return target.global_position if target.is_inside_tree() else target.position
	return Vector3.INF


func line_of_sight(from: Vector3, to: Vector3) -> bool:
	if not los_enabled or not is_inside_tree():
		return true
	var w := get_viewport().world_3d if get_viewport() else null
	if w == null:
		return true
	_ray.from = from
	_ray.to = to
	return w.direct_space_state.intersect_ray(_ray).is_empty()


func max_meter() -> float:
	var m := 0.0
	for g in guards:
		if is_instance_valid(g) and g.role == "guard" and g.is_active():
			m = maxf(m, g.meter)
	return m


## The most worrying state among the guards: alert > search > suspicious > patrol.
func worst_state() -> String:
	return _worst


# ---------------- ticking ----------------

func _physics_process(dt: float) -> void:
	if not active:
		return
	if _mission_bound:
		# missions.abort() (menu, abandon) emits no signal: drop the operation once the mission is gone
		var ms = game.get("missions") if game != null else null
		if ms == null or str(ms.get("state")) == "idle":
			end()
			return
	for g in guards:
		if is_instance_valid(g):
			g.move(dt)
	if follow != null and is_instance_valid(follow):
		follow.move(dt)
	_t += dt
	if _t >= TICK:
		var dr = game.get("director") if game != null else null
		if dr == null or not is_instance_valid(dr) or dr.get("active") != true:      # nobody notices him in a scene
			tick(_t)
		_t = 0.0


## One AI tick (public so tests can step it without frames).
func tick(dt: float) -> void:
	var tpos := target_position()
	if tpos != Vector3.INF and _last_pos != Vector3.INF:
		var dv := tpos - _last_pos
		_speed = minf(Vector2(dv.x, dv.z).length() / maxf(dt, 0.001), 12.0)
	_last_pos = tpos
	var crouch := is_crouching()
	var loud := Guards.noise_level(_speed, crouch)
	var chest := tpos + Vector3(0, CHEST_CROUCH if crouch else CHEST, 0)
	var n_dark := night()
	var worst := 0
	for g in guards:
		if not is_instance_valid(g):
			continue
		if g.torch:
			g.set_torch(n_dark > TORCH_NIGHT)
		if g.role == "target":
			continue
		var rate := 0.0
		var heard := false
		var noise_pos := Vector3.ZERO
		if tpos != Vector3.INF and g.is_active():
			rate = Guards.detect_rate(g.eye_position(), g.view_yaw(), chest, g.sight_range, g.sight_angle,
				light_for(g, tpos), crouch, _speed)
			if rate > 0.0 and not line_of_sight(g.eye_position(), chest):
				rate = 0.0
			if loud > 0.0 and g.position.distance_to(tpos) < g.hear_radius * loud:
				heard = true
				noise_pos = tpos
		for nz in _noises:
			if g.position.distance_to(nz[0]) < float(nz[1]):
				heard = true
				noise_pos = nz[0]
		g.think(dt, rate, tpos, heard, noise_pos)
		if not active:
			return                       # the alarm failed the mission and end() ran inside think()
		worst = maxi(worst, _rank(g.state))
	_noises.clear()
	var ws: String = [Guards.PATROL, Guards.SUSPICIOUS, Guards.SEARCH, Guards.ALERT][worst]
	if ws != _worst:
		var was := _worst
		_worst = ws
		if ws == Guards.PATROL and was != Guards.PATROL:
			all_clear.emit()
	if follow != null or follow_node != null:
		_follow_tick(dt, tpos, crouch)
	if ui:
		ui.refresh()


static func _rank(s: String) -> int:
	match s:
		Guards.SUSPICIOUS:
			return 1
		Guards.SEARCH:
			return 2
		Guards.ALERT:
			return 3
	return 0


func _on_guard_state(g, s: String, old: String) -> void:
	state_changed.emit(g.id, s, old)
	if s == Guards.OUT:
		guard_down.emit(g.id)
		# a guard going down nearby is heard
		for o in guards:
			if o != g and is_instance_valid(o) and o.position.distance_to(g.position) < 10.0:
				o.investigate(g.position, 0.5)
	if s != Guards.ALERT or g.alerted_once:
		return
	g.alerted_once = true
	alerted.emit(g.id, g.last_known)
	for o in guards:
		if o != g and is_instance_valid(o) and o.role == "guard" and o.position.distance_to(g.position) < radio:
			o.investigate(g.last_known, 0.7)
	if _alarmed:
		return
	_alarmed = true
	_raise(g.last_known)


func _raise(pos: Vector3) -> void:
	match response:
		"fail":
			var ms = game.get("missions") if game != null else null
			if ms != null and ms.has_method("fail"):
				ms.fail(fail_text)
		"police":
			var w = game.get("wanted") if game != null else null
			if w != null and int(w.level) < police_level:
				w.set_level(police_level)
	alarm.emit(pos, response)


func _hook_missions() -> void:
	if game == null:
		return
	var ms = game.get("missions")
	if ms == null:
		return
	if str(ms.get("state")) == "running":
		_mission_bound = true
	if _missions_hooked:
		return
	_missions_hooked = true
	if ms.has_signal("mission_failed"):
		ms.mission_failed.connect(func(_id, _r): end())
	if ms.has_signal("mission_passed"):
		ms.mission_passed.connect(func(_id, _e): end())


# ---------------- follow without being seen (mission 6) ----------------

func follow_begin(def: Dictionary) -> Node:
	follow_end()
	follow_def = def.duplicate()      # a copy: the mission's step Dictionary is never written to
	active = true
	_follow_m = 0.0
	_lost_t = 0.0
	_far_warned = false
	_close_warned = false
	_glance_warned = false
	if def.get("node") is Node3D:
		follow_node = def.node
		follow = null
	else:
		var look: Dictionary = def.get("look", {"top": "#3a2e3f", "legs": "#2b2b2b", "hair": "#8c8c8c",
			"height": 1.76, "build": 0.95})
		var opts := {"look": look, "waits": def.get("waits", []), "mode": "once", "speed": float(def.get("speed", 1.3)),
			"range": float(def.get("range", 18.0)), "angle": float(def.get("angle", 50.0)), "torch": false,
			"role": "target", "snap_ground": bool(def.get("snap_ground", true))}
		follow = add_guard(def.get("route", []), opts)
		guards.erase(follow)          # ticked separately below; not a guard for the meter / alarm
		var ge: Array = def.get("glance_every", [6.0, 11.0])
		follow.glance_every = Vector2(float(ge[0]), float(ge[1]))
		follow.glance_time = float(def.get("glance_time", 1.8))
		follow._glance_in = follow.glance_every.x
		follow.route_finished.connect(func(_g): _follow_done())
	_hook_missions()
	if ui:
		ui.refresh()
	return follow if follow != null else follow_node


func follow_end() -> void:
	if follow != null and is_instance_valid(follow):
		follow.queue_free()
	follow = null
	follow_node = null
	follow_def = {}


func follow_target_node() -> Node3D:
	return follow if follow != null else follow_node


func follow_distance() -> float:
	var n := follow_target_node()
	var tp := target_position()
	if n == null or not is_instance_valid(n) or tp == Vector3.INF:
		return -1.0
	var p: Vector3 = n.global_position if n.is_inside_tree() else n.position
	return Vector2(p.x - tp.x, p.z - tp.z).length()


func follow_meter() -> float:
	return follow.meter if follow != null else _follow_m


func _follow_tick(dt: float, tpos: Vector3, crouch: bool) -> void:
	var n := follow_target_node()
	if n == null or not is_instance_valid(n) or tpos == Vector3.INF:
		return
	if follow != null and follow.state == Guards.DONE:
		return
	var d := follow_distance()
	var max_d := float(follow_def.get("max_dist", 35.0))
	var warn_d := float(follow_def.get("warn_dist", 25.0))
	var min_d := float(follow_def.get("min_dist", 3.5))
	# too far: a warning, then a grace period, then lost
	if d > max_d:
		_lost_t += dt
		if _lost_t >= float(follow_def.get("lost_grace", 6.0)):
			_follow_fail("lost")
			return
	else:
		_lost_t = 0.0
	if d > warn_d and not _far_warned:
		_far_warned = true
		follow_warning.emit("far")
	elif d < warn_d * 0.85 and _far_warned:
		_far_warned = false
		follow_warning.emit("ok")
	# seen: only while the target glances back (or an outside walker faces the player), plus too close
	var rate := 0.0
	var eye: Vector3
	var yaw: float
	var looking := false
	var rng_s := float(follow_def.get("range", 18.0))
	var ang_s := float(follow_def.get("angle", 50.0))
	if follow != null:
		eye = follow.eye_position()
		yaw = follow.view_yaw()
		looking = follow.glancing()
	else:
		eye = n.global_position + Vector3(0, Guards.EYE, 0)
		yaw = n.global_rotation.y
		looking = bool(follow_def.get("watch", false))
	if looking:
		if not _glance_warned:
			_glance_warned = true
			follow_warning.emit("glance")
		var chest := tpos + Vector3(0, CHEST_CROUCH if crouch else CHEST, 0)
		rate = Guards.detect_rate(eye, yaw, chest, rng_s, ang_s, light_at(tpos), crouch, _speed)
		if rate > 0.0 and not line_of_sight(eye, chest):
			rate = 0.0
	else:
		_glance_warned = false
	if d >= 0.0 and d < min_d:
		rate += 0.5
		if not _close_warned:
			_close_warned = true
			follow_warning.emit("close")
	elif d > min_d * 1.5:
		_close_warned = false
	var m := follow_meter()
	m = minf(1.0, m + rate * dt) if rate > 0.0 else maxf(0.0, m - 0.15 * dt)
	if follow != null:
		follow.meter = m
	else:
		_follow_m = m
	if m >= 1.0:
		_follow_fail("seen")


func _follow_fail(reason: String) -> void:
	var def := follow_def
	follow_failed.emit(reason)
	if bool(def.get("fail", true)):
		var who := str(def.get("name", "them"))
		var txt := str(def.get("lost_text", "You lost %s." % who)) if reason == "lost" \
			else str(def.get("seen_text", "%s saw you following." % who))
		var ms = game.get("missions") if game != null else null
		if ms != null and ms.has_method("fail"):
			ms.fail(txt)
	follow_end()
	if guards.is_empty():
		active = false
	if ui:
		ui.refresh()


func _follow_done() -> void:
	follow_finished.emit()
