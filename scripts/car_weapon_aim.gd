extends RefCounted
## Aiming the car weapons with the mouse or the right stick (2.1). Turns input into the two things
## scripts/car_weapons.gd takes: an aim point in the world and a trigger. Only the player at this PC has one of
## these; AI drivers and remote players call CarWeapons.set_input() themselves.
##
## A reticle moves over the screen (reticle: -1..1 each way, +y up). Pushed towards the edge it also turns the
## camera: main.gd adds look_yaw and look_pitch to its orbit angles each frame, and leaves them alone (does not ease
## them back) while `holding`. Left alone for IDLE_S seconds the reticle drifts home, just above the car, and the
## camera eases back as usual. Works in the chase, far and driver views alike: the ray starts beyond the player's
## own car, so nothing between the camera and the car is aimed at.
##
##   const CarAim = preload("res://scripts/car_weapon_aim.gd")
##   var car_aim := CarAim.new()
##   car_aim.handle_input(event, orbit_held)     # main._input: true when the event was used
##   car_aim.tick(dt, cam, weapons, on)          # main._process, after the camera has moved; on: driving, in play
##
## On the pad only: the stick slows over a car, and the shot is bent a little towards one near the reticle
## (assist, 0 = off). With the mouse the shot goes exactly where the reticle is.
## Actions (scripts/controls.gd rows in docs/INTEGRATE_2_1.md): gun_fire, gun_secondary, gun_next; the stick is
## read through look_left / look_right / look_up / look_down. An action that does not exist is not read.
## On the pad gun_secondary has two jobs: a tap fires, holding it HOLD_S swaps rockets and mines.
## With rockets and mines switched off (data/car_weapons.json "offered") neither action does anything.
## The right mouse button stays main.gd's: held, it swings the camera as in any car, and the reticle waits (orbiting).
## The crosshair is scripts/car_weapon_hud.gd.

const HOME := Vector2(0.0, 0.22)     # straight ahead over the roof in the chase view
const EDGE := 0.62                   # past this the camera starts to turn
const LOOK_RATE := Vector2(2.2, 1.1) # rad/s at the very edge
const STICK_RATE := 1.7              # screen halves a second at full stick
const STICKY := 0.45                 # the stick's speed over a car
const ASSIST_CONE := 0.075           # radians (about 4 degrees)
const IDLE_S := 2.0
const HOLD_S := 0.35
const NEAREST := 5.0                 # m: an aim point is never nearer the gun than this

var reticle := HOME
var aim_point := Vector3.ZERO
var on_target: Node3D = null         # the car under the reticle, or null
var active := false
var holding := false                 # the player is aiming: leave the camera's orbit alone
var look_yaw := 0.0                  # radians to add to the orbit this frame
var look_pitch := 0.0
var pad := false                     # the last aiming input came from the pad
var assist := 0.55                   # 0..1
var sensitivity := 1.0
var stick_speed := 1.0               # settings: right stick speed
var wait := false                    # the radio wheel is open: the stick and the trigger are its own
var manage_mouse := true             # captures the mouse while active

var _moved := Vector2.ZERO           # mouse travel since the last tick, in screen halves
var _idle := 99.0
var _captured := false
var _sec_t := -1.0


## Mouse movement (and which device is in use). Returns true when the event is the gun's and nobody else's.
func handle_input(e: InputEvent, orbiting := false) -> bool:
	if not active or orbiting:
		return false
	var mm := e as InputEventMouseMotion
	if mm != null:
		if manage_mouse and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return false
		pad = false
		_moved += mm.relative
		return true
	if e is InputEventMouseButton:
		pad = false
		return (e as InputEventMouseButton).button_index != MOUSE_BUTTON_RIGHT
	if e is InputEventJoypadButton and (e as InputEventJoypadButton).pressed:
		pad = true
	return false


func tick(dt: float, cam: Camera3D, weapons: Node3D, on: bool) -> void:
	on = on and cam != null and is_instance_valid(weapons) and bool(weapons.call("is_armed"))
	if on != active:
		_switch(on, weapons)
	if not on:
		return
	if manage_mouse and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED      # back from the pause menu
	var view := cam.get_viewport().get_visible_rect().size
	var stick := Vector2.ZERO if wait else _stick() * stick_speed
	if stick != Vector2.ZERO:
		pad = true
	var fire := _held(&"gun_fire") and not wait
	move(dt, _moved / maxf(view.y, 1.0) * 2.0 * sensitivity, stick, view.x / maxf(view.y, 1.0), fire)
	_moved = Vector2.ZERO
	var dir := screen_ray(cam.global_transform, cam.fov, view.x / maxf(view.y, 1.0), reticle)
	aim_at(cam.global_position, dir, weapons)
	weapons.call("set_input", aim_point, fire)
	_secondary(dt, weapons)


## Move the reticle: mouse travel (screen heights / 2, + right and + down), stick (-1..1, + right and + up).
func move(dt: float, mouse: Vector2, stick: Vector2, aspect: float, fire: bool) -> void:
	if mouse != Vector2.ZERO or stick != Vector2.ZERO or fire:
		_idle = 0.0
	else:
		_idle += dt
	holding = _idle < IDLE_S
	var slow := STICKY if on_target != null else 1.0
	reticle.x += mouse.x / maxf(aspect, 0.1) + stick.x * STICK_RATE * slow * dt
	reticle.y += -mouse.y + stick.y * STICK_RATE * slow * dt
	reticle = reticle.clamp(-Vector2.ONE, Vector2.ONE)
	if not holding:
		reticle = reticle.lerp(HOME, 1.0 - exp(-dt * 3.0))
	look_yaw = 0.0
	look_pitch = 0.0
	if holding:
		look_yaw = -_past(reticle.x) * LOOK_RATE.x * dt        # main's orbit_yaw: + looks left
		look_pitch = _past(reticle.y) * LOOK_RATE.y * dt


static func _past(v: float) -> float:
	return signf(v) * maxf(0.0, (absf(v) - EDGE) / (1.0 - EDGE))


## Turn a view ray into the aim point: past the player's own car, bent towards a nearby target on the pad, and
## stopped at the first thing a shot would hit.
func aim_at(origin: Vector3, dir: Vector3, weapons: Node3D) -> void:
	var gun_at: Vector3 = weapons.call("pivot_point")
	var reach := 140.0
	var skip := maxf(0.0, (gun_at - origin).dot(dir))
	var from := origin + dir * skip
	if pad and assist > 0.0:
		dir = bend(from, dir, weapons)
	var far := from + dir * reach
	var h: Dictionary = weapons.call("ray", from, far)
	var p: Vector3 = far
	on_target = null
	if not h.is_empty():
		p = h.position
		on_target = weapons.call("resolve", h.collider)
	# too near the gun it would swing about wildly: keep the point out along the view ray
	if p.distance_to(gun_at) < NEAREST:
		p = from + dir * NEAREST
	aim_point = p


## Soft aim-assist: the direction, turned part of the way to the nearest car inside a narrow cone; most in the
## middle of the cone, nothing at its edge, so the reticle never jumps.
func bend(from: Vector3, dir: Vector3, weapons: Node3D) -> Vector3:
	var t: Node3D = weapons.call("best_target", from, dir, ASSIST_CONE, 120.0)
	if t == null:
		return dir
	var to: Vector3 = (weapons.call("target_point", t) as Vector3) - from
	var ang := dir.angle_to(to)
	return dir.slerp(to.normalized(), clampf(assist, 0.0, 1.0) * (1.0 - clampf(ang / ASSIST_CONE, 0.0, 1.0))).normalized()


## The world direction of a point on the screen (-1..1, +y up) for a camera with this vertical field of view.
static func screen_ray(xf: Transform3D, fov_deg: float, aspect: float, at: Vector2) -> Vector3:
	var t := tan(deg_to_rad(fov_deg) * 0.5)
	return (xf.basis * Vector3(at.x * t * aspect, at.y * t, -1.0)).normalized()


## Where the reticle is on a HUD of this size, in pixels.
func reticle_px(view: Vector2) -> Vector2:
	return Vector2((reticle.x + 1.0) * 0.5, (1.0 - reticle.y) * 0.5) * view


func _switch(on: bool, weapons: Node3D) -> void:
	active = on
	reticle = HOME
	_moved = Vector2.ZERO
	_idle = 99.0
	_sec_t = -1.0
	holding = false
	look_yaw = 0.0
	look_pitch = 0.0
	on_target = null
	if not on:
		if is_instance_valid(weapons):
			weapons.set("trigger", false)
		# only give back a mouse this took, and not one that somebody else has captured since (on foot)
		if _captured and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_captured = on and manage_mouse


static func _held(a: StringName) -> bool:
	return InputMap.has_action(a) and Input.is_action_pressed(a)


static func _stick() -> Vector2:
	if not InputMap.has_action(&"look_left"):
		return Vector2.ZERO
	var v := Vector2(Input.get_action_strength(&"look_right") - Input.get_action_strength(&"look_left"),
		Input.get_action_strength(&"look_up") - Input.get_action_strength(&"look_down"))
	return v * v.length()          # gentle near the middle


func _secondary(dt: float, weapons: Node3D) -> void:
	if str(weapons.get("selected")) == "":
		return
	if InputMap.has_action(&"gun_next") and Input.is_action_just_pressed(&"gun_next"):
		weapons.call("next_secondary")
	if not InputMap.has_action(&"gun_secondary"):
		return
	if not pad:
		if Input.is_action_just_pressed(&"gun_secondary"):
			weapons.call("fire_secondary")
		_sec_t = -1.0
		return
	if Input.is_action_just_pressed(&"gun_secondary"):
		_sec_t = 0.0
	elif _sec_t >= 0.0:
		_sec_t += dt
		if _sec_t >= HOLD_S:
			_sec_t = -1.0
			weapons.call("next_secondary")
		elif not Input.is_action_pressed(&"gun_secondary"):
			_sec_t = -1.0
			weapons.call("fire_secondary")
