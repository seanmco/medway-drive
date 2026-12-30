extends CharacterBody3D
## The player on foot (roadmap 1.6.0): walk, run, sprint, jump, step up kerbs and small steps (up to STEP_H),
## climb walkable slopes, fall under gravity; third-person camera on a SpringArm3D that never passes through
## walls, turned by the mouse or the right stick. The body is the shared figure (scripts/figure.gd).
##
## How it stands: the collision capsule floats STEP_H above the feet and a ray from the hips finds the ground
## under the middle of the body. Anything lower than STEP_H (a kerb, a step, a door sill) passes under the
## capsule and the body rises onto it as its middle crosses the edge; anything taller hits the capsule and is
## a wall. This behaves the same on Godot Physics and Jolt and costs one ray and one move_and_slide a frame.
##
## ======================================================================================================
## INTEGRATION (main.gd, done by the integration agent; the whole on-foot module: player, car_entry, interact)
## ======================================================================================================
## 1. At the top of main.gd, next to the other preloads:
##        const Player = preload("res://scripts/player.gd")
##        const CarEntry = preload("res://scripts/car_entry.gd")
##        const Interact = preload("res://scripts/interact.gd")
##    and with the fields:
##        var player: CharacterBody3D
##        var car_entry: Node
##        var interact: Node
## 2. In _setup_world(), right after `car.collision_mask = 3` (main.gd:257; Layers step B may have renamed it),
##    and BEFORE ragdolls / pedestrians / melee are made (they read game.player at setup):
##        player = Player.new(); player.name = "Player"; add_child(player); player.setup(self)
##        interact = Interact.new(); interact.name = "Interact"; add_child(interact); interact.setup(self)
##        car_entry = CarEntry.new(); car_entry.name = "CarEntry"; add_child(car_entry); car_entry.setup(self)
##    Order matters: interact before car_entry (car_entry.setup reads game.interact; E goes to a prompt first).
##    car_entry reads game.car, game.player, game.interact at setup, game.traffic and game.build_lock later.
## 3. _process(), in the spawn-finished block (main.gd:1625-1630), right after `car.freeze = false` add:
##        car_entry.start_in_car()
##    Every start goes through that block (_start, _spawn_at, _visit all set waiting_spawn), so nothing else
##    is needed; call car_entry.start_in_car() again only if some new code moves the car with the player in it.
## 4. _focus() (main.gd:534): `... else car.global_position` -> `... else car_entry.focus_position()`.
## 5. _update_camera(dt) (main.gd:1692-1696): right after the `if not playing and not autotest:` block add:
##        if car_entry and car_entry.camera_on_foot():
##            cam.global_transform = player.camera_transform()
##            cam.fov = 70.0
##            return
## 6. Mouse:
##    _input(e) (main.gd:1197): right after the `if aerial:` block add
##        if car_entry and car_entry.camera_on_foot(): return
##    (on foot the mouse is captured and turns the player's camera in player._unhandled_input; the right button
##    is melee "block", so the orbit code must not run and must not set the mouse visible).
##    _pause(): already sets MOUSE_MODE_VISIBLE.  _resume() (main.gd:3332), at its end add:
##        if playing and car_entry and car_entry.camera_on_foot(): player.capture_mouse(true)
##    (_quit_to_menu calls _resume then _show_menu, which sets the mouse visible again: keep that order.)
##    toggle_big_map() (main.gd:1298): it already sets the mouse visible when opening; in the closing branch
##    (`elif not autotest:`) add  `if car_entry.camera_on_foot(): player.capture_mouse(true)`.
## 7. _unhandled_input(e) (main.gd:1233): `elif e.is_action_pressed("reset_car"):` ->
##        `elif e.is_action_pressed("reset_car") and car_entry.driving():`
## 8. _process() (main.gd:1633): `if not streaming_hold: _check_trouble(dt)` ->
##        if car_entry.driving():
##            if not streaming_hold: _check_trouble(dt)
##        else:
##            var pp := player.global_position
##            if pp.y < Terrain.height(pp.x, pp.z) - 25.0:
##                var n := nearest_road(Vector2(pp.x, pp.z), 2, false)
##                if not n.is_empty(): player.place(Vector3(n.point.x, n.h + 0.3, n.point.y), player.yaw)
## 9. _physics_process() (main.gd:3017-3043):
##    - the `_check_stream_edge()` call: add `and car_entry.driving()` to its condition.
##    - replace `if car == null or car.freeze: return` with
##          if car == null or (car.freeze and car_entry.driving()): return
##    - replace `var p := car.global_position` with `var p := car_entry.focus_position()`
##    - replace the last block (`if inside != car_below: ...`) with
##          if not car_entry.driving():
##              player.set_below(inside)          # on foot: the car keeps the mask it had when left
##          elif inside != car_below:
##              car_below = inside
##              car.collision_mask = 1 if inside else 3     # (or the Layers names after layers.gd step B)
## 10. Parked cars become enterable (car_entry builds one box per parked car instead of the merged parked-car
##    trimesh): in _prebuild() (main.gd:887-888) DELETE
##        for piece in _chunks(res.get("parkcol", PackedVector3Array())):
##            cols.append([1, 1, piece])
##    In _tile_ready(key) (main.gd:1085), after `t.state = "ready"` add
##        car_entry.register_parked_tile(key, t.node)
##    Just before both `tiles.erase(key)` (main.gd:596 in _update_tiles, main.gd:1010 in _job_done) add
##        car_entry.forget_tile(key)
## 11. scripts/traffic.gd: NOTHING to do, its _step() already follows car_entry.camera_on_foot() (1.8.0 traffic).
## 12. scripts/car.gd: REQUIRED (see the "CAR.GD CHANGE" block in scripts/car_entry.gd): `driver_present`. Without
##    it car_entry holds the empty car through auto_input/brake_hold every physics frame, which fights the
##    --autotest drive code and toggle_big_map() (both write auto_input/brake_hold).
## 13. Settings screen (rebinding): append player.gd ACTIONS to Controls.ACTIONS (same 5-column layout), and
##    change Controls.rebind() so it only takes a key from actions in the same group (driving: Controls'
##    own rows; on foot: player.gd ACTIONS + melee.gd ACTIONS), since on foot and driving share W/A/S/D, E, Space.
##    melee.gd ACTIONS has 6 columns (a mouse-button column at index 3): Controls.setup() must add
##    InputEventMouseButton for that column, or melee's mouse buttons are lost when setup() re-creates the action.
## 14. HUD (optional): _update_hud() and the minimap read car.global_position; on foot use
##    car_entry.focus_position() so the road name and the map follow the player.
## 15. Inputs added here in code (only if missing): move_forward/back/left/right (WASD, arrows, left stick),
##    sprint (Shift, RB/L3), walk (Alt), jump (Space, A), look_left/right/up/down (right stick), enter_car (E, pad
##    B), interact (E, pad X). E is shared: interact wins while a prompt shows (and on the frame it was used),
##    otherwise E is the car. No --test flags.
## 16. Torch (2.0.0, OWNER_REQUESTS_2_0 section 3): nothing to wire here. scripts/inventory.gd (game.inventory)
##    holds scripts/torch.gd on this figure's "hand_l" attach point (torch_hand()) while the player is on foot
##    (active) and puts it away in cars, climbing and two-handed carries; its "torch" key (L) switches it only on
##    foot. This script aims the held beam (_aim_torch, held_torch()) at the camera's heading within
##    TORCH_SWING of the body. Getting into a car (set_active(false)) stows it; getting out takes it out again.
## Tests (no main.gd needed):
##   godot --headless --path . --fixed-fps 120 --script res://tools/figure_test.gd
##   godot --headless --path . --fixed-fps 120 --script res://tools/car_entry_test.gd

const Figure = preload("res://scripts/figure.gd")
const Layers = preload("res://scripts/layers.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")

signal jumped
signal landed(fall_speed: float)

## [action, label, default keys (physical), gamepad buttons, gamepad axis [axis, direction]]; same layout
## as Controls.ACTIONS.
const ACTIONS := [
	["move_forward", "Walk forward", [KEY_W, KEY_UP], [], [JOY_AXIS_LEFT_Y, -1.0]],
	["move_back", "Walk back", [KEY_S, KEY_DOWN], [], [JOY_AXIS_LEFT_Y, 1.0]],
	["move_left", "Walk left", [KEY_A, KEY_LEFT], [], [JOY_AXIS_LEFT_X, -1.0]],
	["move_right", "Walk right", [KEY_D, KEY_RIGHT], [], [JOY_AXIS_LEFT_X, 1.0]],
	["sprint", "Sprint", [KEY_SHIFT], [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_STICK], []],
	["walk", "Walk slowly", [KEY_ALT], [], []],
	["jump", "Jump", [KEY_SPACE], [JOY_BUTTON_A], []],
	["crouch", "Crouch", [KEY_CTRL], [], []],
	["look_left", "Look left", [], [], [JOY_AXIS_RIGHT_X, -1.0]],
	["look_right", "Look right", [], [], [JOY_AXIS_RIGHT_X, 1.0]],
	["look_up", "Look up", [], [], [JOY_AXIS_RIGHT_Y, -1.0]],
	["look_down", "Look down", [], [], [JOY_AXIS_RIGHT_Y, 1.0]],
	["enter_car", "Get in / out of a car", [KEY_E], [JOY_BUTTON_B], []],
	["interact", "Use / pick up", [KEY_E], [JOY_BUTTON_X], []],
]

const RADIUS := 0.28
const TALL := 1.78
const STEP_H := 0.4          # the capsule's underside: anything lower is stepped onto
const HIP := 0.9             # the ground ray starts this far above the feet
const SNAP := 0.45           # how far down the feet follow the ground when walking off a kerb or downhill
const MAX_SLOPE := 46.0      # degrees
const WALK := 1.8
const CROUCH := 1.2          # m/s top speed crouched (stealth.gd: crouched and slow is hard to see and hear)
const CROUCH_H := 1.15       # height crouched (figure pose; the capsule keeps its full height)
const RUN := 4.2
const SPRINT := 6.6
const ACCEL := 26.0
const DECEL := 30.0
const TURN := 50.0           # m/s2: how quickly the old direction is lost when turning (2.2; it was DECEL, 30: a 90 degree
                             # turn at a sprint carried on 1 m)
const TURN_ACCEL := 40.0     # ... and the new one gained meanwhile, so a turn never takes longer than before
const AIR := 4.0
const GRAVITY := 17.0
const JUMP_V := 4.87         # (4.8 until 2.2: the same height, 0.70 m, now that it does not depend on the step rate)
const RISE_V := 5.0          # fastest the body climbs onto a step (m/s), so steps do not pop
const EYE_H := 1.6
const ARM_LEN := 3.4
const PITCH_MIN := -1.25
const PITCH_MAX := 0.55
const TORCH_SWING := 1.2       # rad: how far the torch beam turns from the body towards the camera's heading

var game: Node = null
var figure: Node3D
var pivot: Node3D
var arm: SpringArm3D
var eye: Node3D
var ray: RayCast3D
var active := true             # false while in a car (no collision, no physics)
var control_enabled := true    # false in cut-scenes
var auto_move := Vector3.ZERO  # world direction (length 0..1) that overrides the stick (walking to a car door)
var auto_sprint := false
var speed_scale := 1.0         # set by carrying (scripts/interact.gd)
var can_sprint := true
var can_jump := true
var yaw := 0.0                 # camera heading (0 looks along -Z)
var pitch := -0.3
var face_yaw := 0.0            # the body's heading
var mouse_sens := 0.0035
var stick_sens := 2.6
var grounded := false
var below := false
var crouching := false         # toggled by "crouch" (Ctrl); jumping, getting in a car or a cut-scene stands up
var climbing := false          # set by scripts/climb.gd while it owns the body (active is false then too)
var _shape: CollisionShape3D
var _pivot_y := 0.0
var _fall := 0.0
var _jump_lock := 0.0
var _cos_slope := cos(deg_to_rad(MAX_SLOPE))
var _cam_follow := false
var _cam_excl := RID()
var _tick_to := Vector3.INF     # where the last physics tick left the body ...
var _tick_by := Vector3.ZERO    # ... and how far it moved it (drawn on from there between ticks, _drawn_at())
var _foot_q := PhysicsRayQueryParameters3D.new()
# wedged between two solids he is put back to where he last stood (_watch_wedge)
const WEDGE_T := 0.8           # s without moving more than WEDGE_R
const WEDGE_R := 0.06
const WEDGE_T2 := 2.5          # s in which he shuffles about without getting further than WEDGE_R2
const WEDGE_R2 := 0.8
const SAFE_GAP := 0.5          # m between two remembered places
const SAFE_MAX := 24
const SAFE_AWAY := 0.7         # so far from the wedge at least
var _safe := []                # the last places he stood on, newest last: [position, below]
var _safe_at := Vector3.INF
var _was_at := Vector3.INF
var _held_at := Vector3.INF
var _near_at := Vector3.INF
var _held := 0.0
var _near := 0.0
var _air := 0.0
var _side := -1                # which of 8 ways he wants to go, how far he would have come,
var _side_d := 0.0            # since he last got out of WEDGE_R,
var _side_d2 := 0.0           # or out of WEDGE_R2
var _tried := 0                # and the ways (bits) that did not get him out of WEDGE_R
var _tried2 := 0               # or out of WEDGE_R2


## Add the on-foot input actions that do not exist yet.
static func ensure_actions() -> void:
	for a in ACTIONS:
		var n: String = a[0]
		if InputMap.has_action(n):
			continue
		InputMap.add_action(n, 0.2)
		for k in a[2]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(n, ev)
		for bt in a[3]:
			var jb := InputEventJoypadButton.new()
			jb.button_index = bt
			InputMap.action_add_event(n, jb)
		if not (a[4] as Array).is_empty():
			var jm := InputEventJoypadMotion.new()
			jm.axis = a[4][0]
			jm.axis_value = a[4][1]
			InputMap.action_add_event(n, jm)


func setup(g: Node, look: Dictionary = {}) -> void:
	game = g
	ensure_actions()
	if figure == null:
		_build()
	if not look.is_empty():
		figure.configure(look)


func _init() -> void:
	_build()


func _ready() -> void:
	ensure_actions()
	_pivot_y = global_position.y + EYE_H
	pivot.global_position = global_position + Vector3(0, EYE_H, 0)


func _build() -> void:
	collision_layer = Layers.PEOPLE
	collision_mask = Layers.PERSON_MASK
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	wall_min_slide_angle = deg_to_rad(5.0)
	max_slides = 4
	_shape = CollisionShape3D.new()
	_shape.name = "Body"
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = TALL - STEP_H
	_shape.shape = cap
	_shape.position = Vector3(0, STEP_H + cap.height * 0.5, 0)
	add_child(_shape)
	ray = RayCast3D.new()
	ray.name = "Ground"
	ray.position = Vector3(0, HIP, 0)
	ray.target_position = Vector3(0, -(HIP + SNAP), 0)
	ray.collision_mask = Layers.SOLID | Layers.CARS | Layers.PAVING
	ray.exclude_parent = true
	ray.hit_back_faces = true
	add_child(ray)
	figure = Figure.new()
	figure.name = "Figure"
	figure.foot_lock = true
	figure.ground_probe = _foot_ground
	add_child(figure)
	process_priority = -1        # before main.gd puts the camera on camera_transform(): no frame behind
	pivot = Node3D.new()
	pivot.name = "CamPivot"
	pivot.top_level = true
	add_child(pivot)
	arm = SpringArm3D.new()
	arm.name = "Arm"
	arm.spring_length = ARM_LEN
	arm.margin = 0.08
	var sp := SphereShape3D.new()
	sp.radius = 0.2
	arm.shape = sp
	arm.collision_mask = Layers.SOLID | Layers.CARS
	arm.add_excluded_object(get_rid())
	pivot.add_child(arm)
	eye = Node3D.new()
	eye.name = "Eye"
	arm.add_child(eye)


## Where the game camera goes when the player is on foot.
func camera_transform() -> Transform3D:
	return eye.global_transform


func capture_mouse(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


## Stand at pos facing heading (radians, 0 = -Z), camera behind.
func place(pos: Vector3, heading: float) -> void:
	global_transform = Transform3D(Basis(), pos)
	velocity = Vector3.ZERO
	_forget_safe()
	face_yaw = heading
	yaw = heading
	figure.rotation.y = heading
	figure.position = Vector3.ZERO
	_tick_to = Vector3.INF
	_pivot_y = pos.y + EYE_H
	grounded = false
	if pivot:
		pivot.global_position = pos + Vector3(0, EYE_H, 0)
		pivot.rotation = Vector3(pitch, yaw, 0)


## On foot (true) or riding in a car (false: no collision, no movement; car_entry moves the body).
func set_active(on: bool) -> void:
	active = on
	if not on:
		crouching = false
	collision_layer = Layers.PEOPLE if on else 0
	collision_mask = (Layers.PERSON_MASK & ~(Layers.TERRAIN if below else 0)) if on else 0
	_shape.set_deferred("disabled", not on)
	ray.enabled = on
	pivot.process_mode = Node.PROCESS_MODE_INHERIT if (on or _cam_follow) else Node.PROCESS_MODE_DISABLED
	velocity = Vector3.ZERO
	auto_move = Vector3.ZERO
	figure.position = Vector3.ZERO
	_tick_to = Vector3.INF
	_forget_safe()
	if on:
		global_basis = Basis()
		grounded = false
		_pivot_y = global_position.y + EYE_H


## Keep the camera following the body while it is not active (car_entry, getting in and out), optionally
## letting the spring arm pass through one body (the car being entered or left, which the pivot starts inside).
func set_camera_follow(on: bool, exclude: RID = RID()) -> void:
	_cam_follow = on
	if _cam_excl.is_valid():
		arm.remove_excluded_object(_cam_excl)
		_cam_excl = RID()
	if on and exclude.is_valid():
		arm.add_excluded_object(exclude)
		_cam_excl = exclude
	pivot.process_mode = Node.PROCESS_MODE_INHERIT if (on or active) else Node.PROCESS_MODE_DISABLED


## Where the road runs below the ground mesh (cuttings, under bridges) the terrain is ignored, as for the car.
func set_below(b: bool) -> void:
	if b == below:
		return
	below = b
	var m := Layers.PERSON_MASK & ~(Layers.TERRAIN if b else 0)
	if active:
		collision_mask = m
	ray.collision_mask = (Layers.SOLID | Layers.CARS | Layers.PAVING) & ~(Layers.TERRAIN if b else 0)


func _unhandled_input(e: InputEvent) -> void:
	if not active or not control_enabled:
		return
	var mm := e as InputEventMouseMotion
	if mm and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw = wrapf(yaw - mm.relative.x * mouse_sens, -PI, PI)
		pitch = clampf(pitch - mm.relative.y * mouse_sens, PITCH_MIN, PITCH_MAX)


func _physics_process(delta: float) -> void:
	if not active:
		return
	var inp := Vector2.ZERO
	var sprint := false
	var slow := false
	var jump := false
	if control_enabled:
		inp = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		sprint = PlaySettings.sprinting(inp != Vector2.ZERO)      # held, or pressed once (settings)
		slow = Input.is_action_pressed("walk")
		jump = Input.is_action_just_pressed("jump")
		if Input.is_action_just_pressed("crouch"):
			crouching = not crouching
		var lx := Input.get_axis("look_left", "look_right")
		var ly := Input.get_axis("look_up", "look_down")
		yaw = wrapf(yaw - lx * stick_sens * delta, -PI, PI)
		pitch = clampf(pitch - ly * stick_sens * 0.7 * delta, PITCH_MIN, PITCH_MAX)
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var wish := right * inp.x + fwd * (-inp.y)
	if auto_move != Vector3.ZERO:
		wish = Vector3(auto_move.x, 0.0, auto_move.z)
		sprint = auto_sprint
		slow = false
	if not control_enabled and auto_move == Vector3.ZERO:
		crouching = false             # a cut-scene stands the player up
	if crouching and auto_move == Vector3.ZERO:
		if jump:
			crouching = false             # jumping stands up instead
			jump = false
		else:
			sprint = false
			slow = true
	var mag := minf(wish.length(), 1.0)
	var dir := wish / wish.length() if mag > 0.01 else Vector3.ZERO
	var top := WALK if slow else RUN
	if sprint and can_sprint and not slow:
		top = SPRINT
	var spd := WALK * mag / 0.5 if mag < 0.5 else lerpf(WALK, top, (mag - 0.5) / 0.5)
	if slow:
		spd = (CROUCH if crouching else WALK) * mag
	spd *= speed_scale
	# horizontal: quick to start and stop on the ground, little control in the air
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var goal := dir * spd             # (_watch_wedge() wants it too)
	var v0 := velocity
	if not grounded:
		hv = hv.move_toward(goal, AIR * delta)
	elif dir == Vector3.ZERO:
		hv = hv.move_toward(Vector3.ZERO, DECEL * delta)
	else:
		# speed along the new direction and speed left over from the old one, each at its own rate
		var along := hv.dot(dir)
		var side := hv - dir * along
		var gain := ACCEL
		if side.length() > 0.5:
			gain = TURN_ACCEL
		elif along < 0.0:
			gain = DECEL                 # turning right back: stop as quickly as when letting go
		along = move_toward(along, spd, (gain if along < spd else DECEL) * delta)
		hv = dir * along + side.move_toward(Vector3.ZERO, TURN * delta)
	# the step is made at the mean of the old and new speed, so that distances are the same at any step rate
	velocity.x = (v0.x + hv.x) * 0.5
	velocity.z = (v0.z + hv.z) * 0.5
	# vertical: follow the ground under the hips, or fall
	_jump_lock = maxf(_jump_lock - delta, 0.0)
	var was := grounded
	var gy := _ground(was)
	if not is_nan(gy) and _jump_lock <= 0.0 and velocity.y <= 0.5:
		grounded = true
		if jump and can_jump:
			v0.y = JUMP_V
			velocity.y = JUMP_V - GRAVITY * delta
			grounded = false
			_jump_lock = 0.2
			jumped.emit()
		else:
			var dy := gy - global_position.y
			velocity.y = clampf(dy / delta, -SNAP / delta, RISE_V) if dy > 0.0 else dy / delta
	else:
		grounded = false
		velocity.y = maxf(velocity.y - GRAVITY * delta, -55.0)
	var v1y := velocity.y
	if not grounded:
		_fall = maxf(_fall, -velocity.y)
		velocity.y = (v0.y + v1y) * 0.5
	var asked := velocity
	var p0 := global_position
	move_and_slide()
	if velocity.is_equal_approx(asked):    # nothing in the way: on with the speed the step ended at
		velocity = Vector3(hv.x, v1y, hv.z)
	_tick_to = global_position
	_tick_by = _tick_to - p0
	if grounded:
		if not was:
			landed.emit(_fall)
		_fall = 0.0
		velocity.y = 0.0
	# face where we are going
	var hs := Vector2(velocity.x, velocity.z).length()
	if hs > 0.3 and dir != Vector3.ZERO:
		face_yaw = lerp_angle(face_yaw, atan2(-dir.x, -dir.z), 1.0 - exp(-12.0 * delta))
	figure.rotation.y = face_yaw
	figure.crouch = crouching
	figure.want_speed = spd if dir != Vector3.ZERO else 0.0
	figure.set_motion(hs, grounded, velocity.y)
	_watch_wedge(delta, goal)


## Height of walkable ground under the hips, or NAN. Grounded bodies look SNAP below the feet (so they stay
## down on kerbs and slopes); airborne ones only to the feet (so they land, not snap from the air).
func _ground(was_grounded: bool) -> float:
	ray.target_position = Vector3(0, -(HIP + (SNAP if was_grounded else 0.03)), 0)
	ray.force_raycast_update()
	if not ray.is_colliding():
		return NAN
	if ray.get_collision_normal().y < _cos_slope:
		return NAN
	return ray.get_collision_point().y


## Between two solids (a mound and a wall, a floor and a low slab) the capsule can hang where no key moves it. When he is
## in the air and has not moved for WEDGE_T although gravity pulls, or stands and wants to walk and there is no way out on
## any side, he goes back to the last place he stood on that is a step away; wedged again there, to the one before.
## Only on foot and in control: a climb, a car, a boat, a cut-scene, a knock-down and a menu switch active or
## control_enabled off, a pause stops this script. A few comparisons a frame; the queries come once per SAFE_GAP walked.
func _watch_wedge(delta: float, goal: Vector3) -> void:
	var p := global_position
	if p.distance_squared_to(_was_at) > 4.0:
		_forget_safe()                # something else has put him here
	_was_at = p
	if grounded:
		_air = 0.0
		if p.distance_squared_to(_safe_at) > SAFE_GAP * SAFE_GAP:
			_remember(p)
	else:
		_air += delta
	_held += delta
	_near += delta
	if p.distance_squared_to(_held_at) > WEDGE_R * WEDGE_R:
		_held_at = p
		_held = 0.0
		_side_d = 0.0
		_tried = 0
	if p.distance_squared_to(_near_at) > WEDGE_R2 * WEDGE_R2:
		_near_at = p
		_near = 0.0
		_side_d2 = 0.0
		_tried2 = 0
	if not control_enabled or auto_move != Vector3.ZERO:
		_tried = 0
		_tried2 = 0
		_held = 0.0
		_near = 0.0
		return
	if goal == Vector3.ZERO:
		_side = -1
		if grounded:
			_held = 0.0
			_near = 0.0
			return
	else:
		var side := wrapi(roundi(atan2(goal.z, goal.x) / (TAU / 8.0)), 0, 8)
		if side != _side:
			_side = side
			_side_d = 0.0
			_side_d2 = 0.0
		var d := goal.length() * delta
		_side_d += d
		_side_d2 += d
		if _side_d > 0.3:
			_tried |= 1 << side
		if _side_d2 > 2.0 and not _tried2 & 1 << side:
			_tried2 |= 1 << side
			if _all_round(_tried2):
				_near = WEDGE_T2
	if _held < WEDGE_T and _near < WEDGE_T2:
		return
	var hangs := _air >= (WEDGE_T if _held >= WEDGE_T else WEDGE_T2)
	_held = 0.0
	_near = 0.0
	if _busy_here() or (not hangs and not _all_round(_tried) and not _all_round(_tried2) and _way_out(p)):
		return
	_step_back(p)


## Has he tried ways all round in vain (no half circle left out)?
func _all_round(tried: int) -> bool:
	for k in 8:
		if not tried & (1 << k | 1 << (k + 1) % 8 | 1 << (k + 2) % 8):
			return false
	return true


func _forget_safe() -> void:
	_safe.clear()
	_safe_at = Vector3.INF
	_was_at = global_position if is_inside_tree() else Vector3.INF
	_held = 0.0
	_near = 0.0
	_air = 0.0
	_side = -1
	_tried = 0
	_tried2 = 0


## The ground under him is not there yet, he is giving himself up, or somebody holds him.
func _busy_here() -> bool:
	if game == null:
		return false
	if game.get("playing") == false or game.get("waiting_spawn") == true or game.get("aerial") == true:
		return true
	var tl = game.get("tiles")
	var ix = game.get("index")
	if tl is Dictionary and ix is Dictionary:
		var key := "%d_%d" % [floori(global_position.x / Terrain.TILE), floori(global_position.z / Terrain.TILE)]
		if ix.has(key) and tl.get(key, {}).get("state", "") != "ready":
			return true
	var pa = game.get("police_armed")
	if pa != null and pa.surrendering():
		return true
	var ml = game.get("melee")
	var me = ml._fighter(ml.player_id) if ml != null else null
	return me != null and me.state in ["down", "out", "grabbed"]


## Keep this place if he stands on something solid that stays where it is, with room for his body.
func _remember(p: Vector3) -> void:
	_safe_at = p
	var c := ray.get_collider() as StaticBody3D
	if c == null or c is AnimatableBody3D or not c.collision_layer & (Layers.SOLID | Layers.PAVING) or c.name.begins_with("ParkedCars"):
		return
	var ce = game.get("car_entry") if game != null else null
	if (ce != null and ce.shells.has(c)) or absf(ray.get_collision_point().y - p.y) > 0.1 or not _room(p):
		return
	_safe.append([p, below])
	if _safe.size() > SAFE_MAX:
		_safe.pop_front()


## Room for the capsule at p?
func _room(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _shape.shape
	q.transform = Transform3D(Basis(), p + _shape.position + Vector3(0, 0.02, 0))
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Could he walk 0.4 m from p to any side? Cars and people do not count: they go away.
func _way_out(p: Vector3) -> bool:
	var mask := collision_mask
	collision_mask = mask & Layers.SOLID
	var hit := KinematicCollision3D.new()
	var out := false
	for k in 8:
		var t := Transform3D(Basis(), p)
		var m := Vector3(cos(TAU * k / 8.0), 0.0, sin(TAU * k / 8.0)) * 0.5
		for i in 4:
			if not test_move(t, m, hit):
				t.origin += m
				break
			t.origin += hit.get_travel()
			var n := hit.get_normal()
			if n.y < _cos_slope:              # too steep to walk up: a wall
				n = Vector3(n.x, 0.0, n.z)
				if n.length_squared() < 0.0001:
					break
				n = n.normalized()
				t.origin += n * 0.005            # (a wall he touches counts as hit even when he goes away from it)
			m = hit.get_remainder()
			if m.dot(n) < 0.0:
				m = m.slide(n)
		if Vector2(t.origin.x - p.x, t.origin.z - p.z).length() > 0.4:
			out = true
			break
	collision_mask = mask
	return out


## Back to the newest remembered place a step away from here where he can stand and walk; if all are nearer, to the
## furthest of them.
func _step_back(from: Vector3) -> void:
	var was_below := below
	var close := []
	while not _safe.is_empty():
		var s: Array = _safe.pop_back()
		var d: float = (s[0] as Vector3).distance_to(from)
		if d < SAFE_AWAY:
			if d > 0.2:
				close.append([d, s])
		elif _put_at(s):
			return
	close.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for c in close:
		if _put_at(c[1]):
			return
	set_below(was_below)


func _put_at(s: Array) -> bool:
	var at: Vector3 = s[0]
	set_below(s[1])
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, HIP, 0), at - Vector3(0, SNAP, 0), ray.collision_mask & (Layers.SOLID | Layers.PAVING))
	q.hit_back_faces = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < _cos_slope or absf(hit.position.y - at.y) > 0.1 or not _room(at) or not _way_out(at):
		return false
	var earlier := _safe
	_safe = []
	place(at, yaw)
	_safe = earlier
	_fall = 0.0                         # he did not fall while he hung there
	return true

## The ground under one foot, for figure.gd: its normal and, in w, its height (NAN: none within reach).
func _foot_ground(at: Vector3) -> Vector4:
	if not active or not is_inside_tree():
		return Vector4(0.0, 1.0, 0.0, NAN)
	_foot_q.from = Vector3(at.x, at.y + 0.5, at.z)
	_foot_q.to = Vector3(at.x, at.y - SNAP, at.z)
	_foot_q.collision_mask = ray.collision_mask
	_foot_q.hit_back_faces = true
	var hit := get_world_3d().direct_space_state.intersect_ray(_foot_q)
	if hit.is_empty() or (hit.normal as Vector3).y < _cos_slope:
		return Vector4(0.0, 1.0, 0.0, NAN)
	var n: Vector3 = hit.normal
	return Vector4(n.x, n.y, n.z, (hit.position as Vector3).y)


## Where the body is drawn: between physics ticks it goes on at the speed of the last one, so that it moves evenly at any
## frame rate. Right on a tick it is where the body is (no delay).
func _drawn_at() -> Vector3:
	if not active or _tick_to != global_position:
		return global_position
	var by := _tick_by * Engine.get_physics_interpolation_fraction()
	if grounded and absf(_tick_by.y) > 0.5 * Vector2(_tick_by.x, _tick_by.z).length():
		by.y = 0.0                     # stepping up or down: not a slope that goes on
	return global_position + by


## The hand the torch is held in (scripts/inventory.gd puts scripts/torch.gd on this attach point).
func torch_hand() -> Node3D:
	return figure.attach("hand_l") if figure != null else null


## The torch held by this player (inventory.gd's scripts/torch.gd, on the hand), or null when it is put away.
func held_torch() -> Node3D:
	var hand := torch_hand()
	if hand == null:
		return null
	for c in hand.get_children():
		if c is Node3D and c.has_method("held") and "forward" in c and c.held():
			return c
	return null


## The torch beam follows where the player looks (the camera's heading), up to TORCH_SWING either side of the
## way the body faces, not the swinging arm. Runs before the torch's own _process each frame (parent first).
func _aim_torch() -> void:
	var t := held_torch()
	if figure != null:
		figure.hold_l = t != null      # the left arm comes up to hold the torch out
	if t == null:
		return
	var d := clampf(wrapf(yaw - face_yaw, -PI, PI), -TORCH_SWING, TORCH_SWING)
	var h := face_yaw + d
	t.set("forward", Vector3(-sin(h), 0.0, -cos(h)))


func _process(delta: float) -> void:
	if active:
		_aim_torch()
	if not active and not _cam_follow:
		return
	# the camera follows smoothly in height, so steps and kerbs do not jolt the view
	var at := _drawn_at()
	if active:
		figure.position = at - global_position
	_pivot_y = lerpf(_pivot_y, at.y + EYE_H, 1.0 - exp(-14.0 * delta))
	if absf(_pivot_y - at.y - EYE_H) > 2.0:
		_pivot_y = at.y + EYE_H
	pivot.global_position = Vector3(at.x, _pivot_y, at.z)
	pivot.rotation = Vector3(pitch, yaw, 0.0)
