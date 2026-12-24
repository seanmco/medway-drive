extends Node
## Switching the player between two crew members (STORY_MODE mission 10, the Dockyard Job: Sam inside the
## warehouse carrying, Kit outside with the van). One key swaps which person (or vehicle) the player controls and
## the camera; the other is kept on simple AI where it was left.
##
## There is one player body (player.gd) and one drivable car (main.gd `car`, car.gd), so:
## - a "foot" slot the player controls is the player body itself; left behind, it becomes a stand-in figure:
##   a Sam's-crew member from crews.gd in "guard" mode (holds that spot and fights anyone hostile who comes
##   near) when game.crews exists, else a plain figure.
## - a "car" slot the player controls is the drivable car with the player in the seat (car_entry.start_in_car());
##   left behind, the car keeps its driver (Kit, unseen in the seat like every driver) and drives itself on
##   simple AI to the slot's goal (steer at it, slow down near it, stop and hold), or holds where it is.
## The camera follows car_entry: main.gd already uses the player's spring-arm camera on foot and the chase camera
## in the car, so a switch is a cut. switched(index, id) fires after it (main may call _snap_camera()).
## Two foot slots work too (the body moves to the other person's place). Two car slots are not supported.
##
## ======================================== INTEGRATION (main.gd / missions) ========================================
## 1. const CrewSwitch = preload("res://scripts/crew_switch.gd")     field:  var crew_switch: Node = null
## 2. In _setup_world(), after car_entry and crews (crews.gd INTEGRATION 2):
##        crew_switch = CrewSwitch.new(); crew_switch.name = "CrewSwitch"; add_child(crew_switch)
##        crew_switch.game = self
## 3. Optional: crew_switch.switched.connect(func(_i, _id): _snap_camera())
## 4. Menu return / teleport / mission end: crew_switch.clear()
## The input action "crew_switch" (K) is added here if missing and read in _unhandled_input only while two slots
## are set up; it is not in Controls.ACTIONS yet (see open issue in the report). Mission 10 code:
##        crew_switch.setup({"id": "sam", "kind": "foot", "pos": inside_pos, "yaw": 0.0},
##                          {"id": "kit", "kind": "car", "pos": yard_pos, "yaw": PI, "style": "van",
##                           "goal": gate_pos})
##        crew_switch.set_goal(1, loading_bay_pos)      # where Kit drives when the player is Sam
## API
##   setup(a: Dictionary, b: Dictionary, g: Node = null) -> bool   the player becomes `a` now
##       slot keys: id (cast id), kind "foot" | "car", pos (Vector3, optional: where the player / car is now),
##       yaw (radians; foot: 0 faces -Z as player.gd, car: the nose along +Z rotated by yaw), style (car),
##       goal (Vector3, car AI destination), look (foot stand-in, else from data/story/cast.json via crews.gd)
##   switch() -> bool         to the other one (false when it cannot now: see can_switch())
##   switch_to(i: int) -> bool
##   can_switch() -> bool     not mid getting in/out, not knocked down, no scene playing, and the player is where
##                            the controlled slot says (false once Sam has got into Kit's van, or Kit is out of it)
##   controlled() -> int, controlled_id() -> String, slot_position(i) -> Vector3, set_goal(i, goal)
##   standin_body(i) -> Node3D (the stand-in of a foot slot the player is not, or null)
##   clear()                  removes stand-ins, gives the car back to the player's input (AI off); does not touch
##                            the car when the switch was not driving it (safe to call on every menu return)
##   signals switched(index: int, id: String)
## Test: tools/crews_test.gd (switch part). No command-line flags.
## Cost: one steering update per physics frame for the AI car; nothing when not set up.
## =========================================================================================================

const Figure = preload("res://scripts/figure.gd")

signal switched(index: int, id: String)

const ACTION := "crew_switch"
const AI_TOP := 11.0          # m/s, the AI car's top speed
const AI_STOP := 7.0          # metres from the goal where it stops

var game: Node = null
var enabled := true
var slots: Array = []         # slot Dictionaries
var active := -1
var _standin := {}            # slot index -> {"h": crews handle or -1, "node": Node3D}
var _ai_on := false


static func ensure_action() -> void:
	if InputMap.has_action(ACTION):
		return
	InputMap.add_action(ACTION)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_K
	InputMap.action_add_event(ACTION, ev)


func setup(a: Dictionary, b: Dictionary, g: Node = null) -> bool:
	if g != null:
		game = g
	if game == null:
		game = get_parent()
	ensure_action()
	clear()
	if String(a.get("kind", "foot")) == "car" and String(b.get("kind", "foot")) == "car":
		push_warning("crew_switch: two car slots are not supported")
		return false
	slots = [a.duplicate(), b.duplicate()]
	var car = game.get("car")
	var pl = game.get("player")
	for i in 2:
		var s: Dictionary = slots[i]
		s.kind = String(s.get("kind", "foot"))
		s.id = String(s.get("id", "slot%d" % i))
		if s.kind == "foot" and not s.has("pos") and pl is Node3D:
			s.pos = (pl as Node3D).global_position   # before _take() may put the player body in the seat
		if s.kind == "car" and car != null:
			if s.has("style") and String(s.style) != String(car.style) and car.has_method("set_style"):
				car.set_style(String(s.style))
			if s.has("pos"):
				var yaw := float(s.get("yaw", 0.0))
				car.place(s.pos, Vector3(sin(yaw), 0.0, cos(yaw)))
	# the player becomes a; b is left on AI
	active = 0
	_take(0)
	_leave(1)
	return true


func clear() -> void:
	for i in _standin.keys():
		_drop_standin(i)
	_standin.clear()
	# only give the car back if this module had it: main.gd calls clear() on every menu return / teleport, and
	# the car's auto_input / brakes may belong to someone else then (director scenes, garage, autotest)
	if _ai_on:
		_set_ai(false)
	slots.clear()
	active = -1


func controlled() -> int:
	return active


func controlled_id() -> String:
	return String(slots[active].id) if active >= 0 and active < slots.size() else ""


func set_goal(i: int, goal: Variant) -> void:
	if i >= 0 and i < slots.size():
		slots[i].goal = goal


func standin_body(i: int) -> Node3D:
	if not _standin.has(i):
		return null
	var s: Dictionary = _standin[i]
	var cr = game.get("crews")
	if int(s.h) >= 0 and cr != null:
		return cr.member_body(s.h)
	return s.node


func slot_position(i: int) -> Vector3:
	if i < 0 or i >= slots.size():
		return Vector3.ZERO
	var s: Dictionary = slots[i]
	if s.kind == "car":
		return (game.car as Node3D).global_position
	if i == active:
		return (game.player as Node3D).global_position
	var b := standin_body(i)
	return b.global_position if b != null else s.get("pos", Vector3.ZERO)


func can_switch() -> bool:
	if not enabled or slots.size() != 2 or game == null:
		return false
	var d = game.get("director")
	if d != null and d.get("active") == true:
		return false
	var pl = game.get("player")
	if pl != null and pl.get("control_enabled") == false:
		return false
	var ce = game.get("car_entry")
	if ce != null and not ce.driving() and not (ce.camera_on_foot() and int(ce.state) == 0):
		return false   # walking to a door, getting in or out
	if ce != null and active >= 0 and active < slots.size() and (String(slots[active].kind) == "car") != ce.driving():
		# Sam got into the van (the AI handed over) or Kit got out of it on foot: the slots no longer say where
		# the player is, and a switch would leave a stand-in in the seat or make Kit vanish
		return false
	return true


func switch() -> bool:
	return switch_to(1 - active)


func switch_to(i: int) -> bool:
	if i == active or i < 0 or i >= slots.size() or not can_switch():
		return false
	var from := active
	# where the person the player leaves is standing now
	var pl: Node3D = game.get("player")
	if slots[from].kind == "foot" and pl != null:
		slots[from].pos = pl.global_position
		slots[from].yaw = float(pl.get("face_yaw"))
	active = i
	_take(i)
	_leave(from)
	switched.emit(i, String(slots[i].id))
	return true


## The player takes slot i.
func _take(i: int) -> void:
	var s: Dictionary = slots[i]
	var ce = game.get("car_entry")
	if s.kind == "car":
		_set_ai(false)
		if ce != null:
			ce.start_in_car()
		return
	var at: Vector3 = s.get("pos", (game.player as Node3D).global_position)
	var yaw := float(s.get("yaw", 0.0))
	var b := standin_body(i)
	if b != null:
		at = b.global_position
		yaw = b.rotation.y
	_drop_standin(i)
	if ce != null:
		ce.start_on_foot(at + Vector3(0, 0.05, 0), yaw)
	elif game.player != null:
		game.player.place(at, yaw)


## Slot i goes on AI.
func _leave(i: int) -> void:
	var s: Dictionary = slots[i]
	if s.kind == "car":
		_set_ai(true)
		return
	# no pos given (setup() with the player as the car): the stand-in starts where the player body is
	var at: Vector3 = s.get("pos", (game.player as Node3D).global_position if game.get("player") != null else Vector3.ZERO)
	_make_standin(i, at, float(s.get("yaw", 0.0)))


func _make_standin(i: int, pos: Vector3, yaw: float) -> void:
	_drop_standin(i)
	var id := String(slots[i].id)
	var cr = game.get("crews")
	if cr != null:
		var h: int = cr.spawn_member("player_crew", id, pos, "guard", {"post": pos, "yaw": yaw})
		if h >= 0:
			_standin[i] = {"h": h, "node": null}
			return
	var f := Figure.new()
	var look: Dictionary = slots[i].get("look", {})
	if look.is_empty():
		# an empty look now gives Sam: dress an unknown stand-in as someone else
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id)
		look = Figure.random_look(rng)
	f.configure(look)
	f.name = "Standin_" + id
	add_child(f)
	f.global_position = pos
	f.rotation.y = yaw
	_standin[i] = {"h": -1, "node": f}


func _drop_standin(i: int) -> void:
	if not _standin.has(i):
		return
	var s: Dictionary = _standin[i]
	var cr = game.get("crews") if game != null else null
	if int(s.h) >= 0 and cr != null:
		cr.remove_member(s.h)
	if s.node != null and is_instance_valid(s.node):
		(s.node as Node).queue_free()
	_standin.erase(i)


## The car drives itself (Kit at the wheel) or goes back to the player's input.
func _set_ai(on: bool) -> void:
	_ai_on = on
	var car = game.get("car") if game != null else null
	if car == null:
		return
	if on:
		car.driver_present = true
		car.auto_input = true
		car.throttle_in = 0.0
		car.steer_in = 0.0
		car.brake_in = 1.0
		car.brake_hold = true
		car.handbrake = true
	else:
		car.auto_input = false
		car.brake_hold = false
		car.handbrake = false
		car.brake_in = 0.0


func _physics_process(_dt: float) -> void:
	if not _ai_on or game == null:
		return
	var car = game.get("car")
	if car == null:
		return
	var ce = game.get("car_entry")
	if ce != null and ce.driving():
		# the player got into the car on foot (Sam joined Kit): the player drives now
		_set_ai(false)
		return
	var ci := -1
	for i in slots.size():
		if slots[i].kind == "car":
			ci = i
	var goal = slots[ci].get("goal") if ci >= 0 else null
	car.driver_present = true
	car.auto_input = true
	if not (goal is Vector3):
		_hold(car)
		return
	var p: Vector3 = car.global_position
	var to: Vector3 = goal - p
	to.y = 0.0
	var dist := to.length()
	if dist < AI_STOP:
		_hold(car)
		return
	var local: Vector3 = car.global_transform.basis.inverse() * to
	var ang := atan2(local.x, local.z)          # + = the goal is to the left (car.gd: steer_in + turns left)
	var spd: float = car.linear_velocity.length()
	var want := minf(AI_TOP, sqrt(2.0 * 3.0 * maxf(dist - AI_STOP, 0.0)) + 1.0) * clampf(1.0 - absf(ang) / 2.2, 0.3, 1.0)
	car.steer_in = clampf(ang * 1.6, -1.0, 1.0)
	car.handbrake = false
	if spd > want + 0.3:
		car.throttle_in = 0.0
		car.brake_in = clampf((spd - want) / 2.0, 0.3, 1.0)
		car.brake_hold = true
	else:
		car.brake_in = 0.0
		car.brake_hold = false
		car.throttle_in = clampf((want - spd) / 2.0, 0.2, 1.0)


func _hold(car) -> void:
	car.throttle_in = 0.0
	car.steer_in = 0.0
	car.brake_in = 1.0
	car.brake_hold = true
	if car.linear_velocity.length() < 1.0:
		car.handbrake = true


func _unhandled_input(e: InputEvent) -> void:
	if slots.size() == 2 and e.is_action_pressed(ACTION) and not e.is_echo():
		if switch():
			get_viewport().set_input_as_handled()
