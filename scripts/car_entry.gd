extends Node
## Getting in and out of cars with one key (roadmap 1.6.0). On foot, enter_car picks the nearest car within
## REACH metres (the player's own car, a parked car or a traffic car), walks the player to the driver's door
## (round the car if needed, or to the passenger door if the driver's side has no room), and plays the
## figure's enter_car. Getting out checks the driver's side for room with a shape query, then the passenger
## side, then the roof, and leaves the car where it stopped.
##
## There is one drivable car, main.gd's `car` (scripts/car.gd). Taking another car moves it: the car the
## player left behind becomes a static "shell" (its look and a box) where it stands, and `car` takes the
## other car's place and look. Traffic cars stop and become shells when chosen; parked cars are hidden from
## their tile's multimesh and their box is switched off. At most MAX_SHELLS shells are kept (farthest go).
##
## INTEGRATION: see the block at the top of scripts/player.gd (steps 2, 3, 4, 5, 6, 7, 8, 9, 10, 12). The fix
## traffic.gd's header asks for here (buses are not enterable, police mid-chase are not taken) is DONE in
## find_car(). API:
##   setup(game)                      game.car, game.player, game.interact (optional), game.traffic (read later)
##   start_in_car()                   seat the player in game.car (after spawn / teleport)
##   start_on_foot(pos, heading)      stand the player at pos
##   driving() -> bool                in the driver's seat (main's car camera, car HUD, reset key, trouble checks)
##   camera_on_foot() -> bool         the player's spring-arm camera is the one to use
##   focus_position() -> Vector3      where streaming, traffic and the minimap centre on
##   vehicle: Node3D                  what is driven: `car`, or a boat from game.boats (2.0.0 story boats)
##   in_boat() -> bool                driving a boat;  start_in_boat(boat) seats the player at its helm
##   focus_node() -> Node3D           the player on foot, else the vehicle (AI pursuers aim at it)
##   register_parked_tile(key, node) / forget_tile(key)   parked cars of a ready / retired tile
##   signals entered(car), exited(car)
##
## DOORS (2.0.0, owner request 6; scripts/car_doors.gd). Cars with a CarDoors node (every CarModel.body()) are
## got into through a door: walk to door_world_point (CarDoors.stand_local), the door opens (0.3 s) while the
## body steps to entry_world_point, the figure plays "enter_car" (figure.gd maps it to the car_get_in clip,
## Figure.DUR["enter_car"] long, mirrored with scale.x = -1 on the passenger side), the door shuts at
## DUR - 0.25 s, then driving starts. Pressing the key again during the door or the clip backs out the same way.
## Getting out is the reverse ("exit_car" from the seat, a 0.3 s step to door_world_point, the door shuts);
## no room on the driver's side slides across to the passenger seat first. Taking a traffic car drags its
## driver out through the same door first (an NPC figure, pushed clear and running off). Boats keep their own
## boarding; cars with no doors (none today) keep the old path.
## Figure frame: if the figure says its car clips are authored in the seat frame (figure.skinned == true
## or figure.car_clips_in_seat_frame() == true, docs/CHARACTERS.md "Car clips frame") the root stays on the seat
## for the whole clip; otherwise (the procedural rig) car_entry moves the root from the doorway to the seat.
##
## PASSENGER (owner request 8): board_passenger(figure, id, instant) puts a cast figure in the passenger seat
## of `car` (walks to the passenger door, opens it, gets in mirrored, rides parented to the car, visible);
## drop_passenger(instant) gets it out again. Automatic in story missions: a mission step with
## "passenger": "<cast id>" (data/missions/story_01.json) has that director figure (game.director.figures)
## get in when the player gets in or is driving (spawned straight into the seat if it is missing or far, e.g.
## after a checkpoint restart), and it gets out with the player. The car waits (no driver input) up to
## PASS_HOLD seconds for the passenger to sit down. While anyone is seen in the car its glass is see-through.
##
## CAR.GD CHANGE (for the integration agent; car.gd is not edited by this module):
##   var driver_present := true:
##       set(v):
##           driver_present = v
##           if v: brake_hold = false; handbrake = false; brake_in = 0.0
##   In _physics_process replace `if not auto_input: _read_input()` with
##       if not driver_present:
##           throttle_in = 0.0; steer_in = 0.0; brake_in = 1.0; brake_hold = true; handbrake = true
##       elif not auto_input:
##           _read_input()
##   and in _unhandled_key_input only toggle the lights when driver_present.
##   Until that is in, _set_driver() below gets the same result through auto_input and brake_hold.

const Figure = preload("res://scripts/figure.gd")
const Layers = preload("res://scripts/layers.gd")
const Fuel = preload("res://scripts/fuel.gd")

signal entered(car: Node)
signal exited(car: Node)

enum { FOOT, WALK_TO, ENTER, DRIVE, EXIT_WAIT, EXIT }

const REACH := 3.0            # metres from the car's body
const DOOR_OUT := 0.55        # how far out from the side a person stands at the door
const MAX_SHELLS := 8
const WALK_TIMEOUT := 3.0
const EXIT_SPEED := 1.6       # m/s: the driver gets out once the car is down to this
const SEAT_SINK := 0.1         # a seated body is this far below the seat point, or its hair comes through the roof
const CLIP_RISE := 0.44        # the hips at the start of car_get_in, above the seat (docs/CHARACTERS.md)
const SHOW_DRIVER := true     # the cabin has seats and a floor (car doors chain); the glass is made see-through
const DOOR_OPEN := 0.3        # s for a door to swing open before the clip
const DOOR_CLOSE := 0.25      # s for it to shut, started this long before the get-in clip ends
const STEP_OUT := 0.3         # s from the doorway to door_world_point after getting out
const SLIDE := 0.45           # s to slide across to the passenger seat when the driver's side is blocked
const DRAG_PUSH := 0.35       # s a dragged-out driver is pushed clear
const PASS_WALK := 1.6        # m/s a passenger walks to the car
const PASS_REACH := 25.0      # a mission passenger this close gets in on foot; farther away it is put in the seat
const PASS_HOLD := 8.0        # s the car waits for its passenger to sit down
enum { E_DRAG, E_OPEN, E_CLIP }           # getting in, with doors
enum { X_SLIDE, X_CLIP, X_STEP }          # getting out, with doors
enum { P_NONE, P_WALK, P_OPEN, P_CLIP, P_SEATED, P_OUT, P_STEP }   # the passenger

var game: Node = null
var player: CharacterBody3D = null
var car: VehicleBody3D = null
var vehicle: Node3D = null    # what the player drives: `car`, or a boat (scripts/boat.gd) from game.boats
var interact: Node = null
var state := FOOT
var shells: Array[StaticBody3D] = []
var parked_tiles := {}        # tile key -> {"node", "body", "cars": [[mmi, idx, local xf, style, paint, owner, taken]]}
var _retry_tiles := {}        # tile key -> node, waiting for main.gd's park_lock

var _target := {}
var _path: Array[Vector3] = []   # in the target car's space
var _side := -1.0             # -1 the driver's side (local -X, right-hand drive), +1 the passenger side, 0 the roof
var _t := 0.0
var _from := Transform3D()
var _to := Vector3.ZERO
var _auto_set := false        # the fallback in _set_driver() is holding the car
var _query := PhysicsShapeQueryParameters3D.new()
var _probe := CapsuleShape3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
# doors
var _doors: CarDoors = null   # the doors of the car being got into / out of (null: boat, roof, no doors)
var _dside := "driver"
var _phase := 0
var _clip := 1.5
var _closing := false
var _entered_once := false    # the EXIT under way follows a real ride (not a cancelled get-in)
var _slide_wait := 0.0        # s spent in X_SLIDE waiting for a passenger to vacate the passenger seat
var _drag := false            # the target was a traffic car: drag its driver out first
var _npc: Node3D = null       # the driver being dragged out
var _npc_t := 0.0
var _drag_len := 0.0
var _fleeing: Array = []      # [figure, seconds, direction]: dragged-out drivers running off
var _rng := RandomNumberGenerator.new()
# the passenger
var passenger: Node3D = null
var passenger_id := ""
var _pas := P_NONE
var _pas_t := 0.0
var _pas_parent: Node = null
var _pas_path: Array[Vector3] = []    # car space
var _pas_from := Transform3D()
var _pas_closing := false
var _pas_hold := 0.0          # > 0: the car is held for the passenger (seconds left)
var _pas_veh: Node3D = null   # what the passenger sits in: car, or a boat
var _pas_auto := false        # seated by a mission step (so the steps also take it out again)
var _pas_aside := false       # stepping out by the door the player is also using: stand clear of it
var _dir_hooked := false
var _tick := 0.0
var _menu_key := false        # see _menu_has_key()
## Screenshot staging (main.gd --shotlist), from the environment variable MD_CAR_ENTRY_DEMO: "enter" (each
## on-foot start walks Sam to the driver's door and gets in), "kit" (each start in the car seats Kit in the
## passenger seat), "torch" (each on-foot start takes the torch out, lit). Unset in normal play.
var tap := false              # scripts/fuel.gd had the key and it was only a tap: get in or out after all
var _demo := ""
var _demo_t := -1.0

static var _boxes := {}
static var _clear_glass_mat: StandardMaterial3D = null


func setup(g: Node) -> void:
	game = g
	player = g.get("player")
	car = g.get("car")
	vehicle = car
	interact = g.get("interact")
	if player:
		player.ensure_actions()
	_probe.radius = 0.28
	_probe.height = 1.5
	_query.shape = _probe
	_query.collision_mask = Layers.WORLD | Layers.TERRAIN | Layers.CARS | Layers.PEOPLE | Layers.TRUNKS
	_ray.collision_mask = Layers.SOLID
	_demo = OS.get_environment("MD_CAR_ENTRY_DEMO")


func driving() -> bool:
	return state == DRIVE or state == EXIT_WAIT


func camera_on_foot() -> bool:
	return state == FOOT or state == WALK_TO or state == EXIT or state == ENTER


func focus_position() -> Vector3:
	return player.global_position if camera_on_foot() else _veh().global_position


## In a boat (driving one of game.boats rather than `car`).
func in_boat() -> bool:
	return vehicle != null and vehicle != car and is_instance_valid(vehicle) and driving()


## The vehicle being driven or last driven; `car` if the boat it was has gone.
func _veh() -> Node3D:
	if vehicle == null or not is_instance_valid(vehicle):
		vehicle = car
	return vehicle


func start_in_car() -> void:
	if vehicle != null and vehicle != car and is_instance_valid(vehicle):
		vehicle.set("driver_present", false)
	vehicle = car
	state = DRIVE
	_end_npc()
	var cd := CarDoors.of(car)
	if cd != null:
		cd.close_all(true)        # a respawn or teleport: never drive off with a door open
	player.set_active(false)
	player.set_camera_follow(false)
	_mirror(player.figure, false)
	player.figure.play("sit_drive")
	player.figure.visible = SHOW_DRIVER
	player.global_transform = _seat_xf()
	_set_driver(true)
	player.capture_mouse(false)
	if passenger != null and _pas != P_SEATED and _pas != P_NONE:
		_seat_passenger()
	_see_through()
	if _demo == "kit":
		_demo_t = 0.2


## Seat the player at the helm of a boat (scripts/boat.gd, one of game.boats): a mission restart afloat.
func start_in_boat(b: Node3D) -> void:
	if b == null or not is_instance_valid(b) or b == car:
		start_in_car()
		return
	start_in_car()
	_set_driver(false)          # the car stays where it is, empty
	vehicle = b
	state = DRIVE
	player.global_transform = _seat_xf()
	_set_driver(true)


## The body the player is: the player on foot, else the vehicle being driven (AI pursuers aim at this).
func focus_node() -> Node3D:
	return player if camera_on_foot() else _veh()


func start_on_foot(pos: Vector3, heading := 0.0) -> void:
	var was_in := state != FOOT and state != WALK_TO
	state = FOOT
	_end_npc()
	_pas_hold = 0.0
	_set_driver(false)
	if was_in and car != null:
		var cd := CarDoors.of(car)
		if cd != null:
			cd.close_all(true)
	if passenger != null and not (_passenger_waits() and _pas == P_SEATED):
		drop_passenger(true)      # a scene or a teleport put the player out: the passenger steps out too
	_mirror(player.figure, false)
	player.figure.visible = true
	player.figure.play("")
	player.set_active(true)
	player.set_camera_follow(false)
	player.place(pos, heading)
	player.capture_mouse(true)
	if _demo == "enter" or _demo == "torch":
		_demo_t = 0.3


# ---------- the drivable car's switch ----------

## Driver in (input drives the car) or out (no input, brakes and handbrake on).
func _set_driver(on: bool) -> void:
	if car == null:
		return
	if vehicle != car and vehicle != null:
		if is_instance_valid(vehicle):
			vehicle.set("driver_present", on)
			return
		vehicle = car
	if "driver_present" in car:
		car.set("driver_present", on)
		return
	if on:
		if _auto_set:
			car.auto_input = false
			car.brake_hold = false
			car.handbrake = false
			car.brake_in = 0.0
			_auto_set = false
	else:
		_auto_set = true
		_hold_empty()


## Fallback (car.gd without driver_present): no input, brakes and handbrake on. Re-applied every physics frame
## while the car is empty, because main.gd's toggle_big_map() clears auto_input and brake_hold when the map
## closes (which would otherwise let WASD drive the empty car while the player walks).
func _hold_empty() -> void:
	car.auto_input = true
	car.throttle_in = 0.0
	car.steer_in = 0.0
	car.brake_in = 1.0
	car.brake_hold = true
	car.handbrake = true


func _playing() -> bool:
	var p = game.get("playing") if game else true
	return p == null or bool(p)


## A menu is open over the game, or the press that shut it (pad B is "back" and "get out") has not been let go yet.
func _menu_has_key() -> bool:
	for n in ["tuning", "garage", "shop", "inventory", "karts"]:
		var m = game.get(n) if game else null
		if m is Node and is_instance_valid(m):
			var on = m.is_open() if m.has_method("is_open") else m.get("is_open")
			if on is bool and on:
				_menu_key = true
				return true
	var was := _menu_key
	if was and not Input.is_action_pressed("enter_car"):
		_menu_key = false
	return was


func _interact_busy() -> bool:
	return interact != null and interact.has_method("has_focus") and interact.has_focus()


func _physics_process(dt: float) -> void:
	if player == null or car == null:
		return
	if _auto_set and not car.auto_input:
		_hold_empty()
	# no getting in or out in cut-scenes or while knocked down (player.control_enabled false)
	var pressed: bool = not _menu_has_key() and _playing() and player.control_enabled and (tap or Input.is_action_just_pressed("enter_car"))
	# at a pump, or with an empty tank, holding the key is for the fuel (scripts/fuel.gd); a tap comes back here
	if pressed and not tap and (state == DRIVE or state == FOOT and not _interact_busy()):
		var fuel = game.get("fuel") if game else null
		if fuel != null and fuel.take_key(): pressed = false
	tap = false
	match state:
		FOOT:
			if pressed and not _interact_busy():
				_try_enter()
		WALK_TO:
			if pressed:
				player.auto_move = Vector3.ZERO
				state = FOOT
			else:
				_walk(dt)
		ENTER:
			if pressed and _doors != null and is_instance_valid(_doors) and _phase != E_DRAG:
				_cancel_enter()
			else:
				_entering(dt)
		DRIVE:
			if pressed:
				_pas_hold = 0.0
				_set_driver(false)
				state = EXIT_WAIT
		EXIT_WAIT:
			if (_veh() as RigidBody3D).linear_velocity.length() < EXIT_SPEED:
				_begin_exit()
		EXIT:
			_exiting(dt)


func _process(dt: float) -> void:
	if not _retry_tiles.is_empty():
		_retry_parked()
	if player != null and car != null and driving():
		player.global_transform = _seat_xf()
	if car == null:
		return
	if passenger != null:
		_passenger_step(dt)
	if _demo_t >= 0.0:
		_demo_t -= dt
		if _demo_t < 0.0:
			_demo_fire()
	if not _fleeing.is_empty():
		_flee_step(dt)
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.25
		_auto_passenger()
	if _pas_hold > 0.0:
		_pas_hold -= dt
		if (_pas == P_SEATED or passenger == null or _pas_hold <= 0.0) and state == DRIVE:
			_pas_hold = 0.0
			_set_driver(true)


# ---------- finding a car ----------

static func _box_shape(style: String) -> BoxShape3D:
	if _boxes.has(style):
		return _boxes[style]
	var st: Dictionary = CarModel.STYLES[style]
	var b := BoxShape3D.new()
	b.size = Vector3(float(st.hw) * 2.0, CarModel.roof_top(style) - 0.3, float(st.get("len", 4.2)))
	_boxes[style] = b
	return b


static func _box_mid(style: String) -> float:
	return (CarModel.roof_top(style) + 0.3) * 0.5


## Hips of a seated driver in the car's own space (right-hand seat, nose +Z).
static func seat_local(style: String) -> Vector3:
	var st: Dictionary = CarModel.STYLES[style]
	var glass := CarModel._profile(style, "glass")
	return Vector3(-0.42 * float(st.hw), CarModel.roof_top(style) - 0.84, glass[1].x - 0.47)


static func door_local(style: String, side: float) -> Vector3:
	var st: Dictionary = CarModel.STYLES[style]
	return Vector3(side * (float(st.hw) + DOOR_OUT), 0.0, seat_local(style).z)


## Where a person waits at a door while it swings (CarDoors.stand_local), car space; side -1 driver, +1 passenger.
static func stand_local(style: String, side: float) -> Vector3:
	var n := CarDoors.side_name(side)
	if CarDoors.index_of(style, n) >= 0:
		return CarDoors.stand_local(style, n)
	return door_local(style, side)


## A walk in car space from lp (the walker, car space) to the stand point of `side`, round a corner of the car
## when the walker is on the other side.
static func side_path(style: String, lp: Vector3, side: float) -> Array[Vector3]:
	var path: Array[Vector3] = []
	var st: Dictionary = CarModel.STYLES[style]
	var half_len := float(st.get("len", 4.2)) * 0.5
	if signf(lp.x) != signf(side) and absf(lp.x) > float(st.hw) * 0.5:
		var end := signf(lp.z) if absf(lp.z) > 0.01 else 1.0
		path.append(Vector3(-side * (float(st.hw) + DOOR_OUT), 0, end * (half_len + DOOR_OUT)))
		path.append(Vector3(side * (float(st.hw) + DOOR_OUT), 0, end * (half_len + DOOR_OUT)))
	path.append(stand_local(style, side))
	return path


## How far p is from the car's body (0 inside), ignoring height within 2 m.
static func gap(xf: Transform3D, style: String, p: Vector3) -> float:
	var st: Dictionary = CarModel.STYLES[style]
	var l := xf.affine_inverse() * p
	if absf(l.y) > 2.5:
		return INF
	var dx := maxf(absf(l.x) - float(st.hw), 0.0)
	var dz := maxf(absf(l.z) - float(st.get("len", 4.2)) * 0.5, 0.0)
	return Vector2(dx, dz).length()


## The nearest enterable car within REACH: {kind: car|shell|parked|traffic, node, style, paint, xf?, entry?}.
func find_car(p: Vector3) -> Dictionary:
	var best := {}
	var bd := REACH
	if not driving() and car.is_inside_tree() and car.visible:
		var d := gap(car.global_transform, car.style, p)
		if d < bd:
			bd = d
			best = {"kind": "car", "node": car, "style": car.style}
	for s in shells:
		if not is_instance_valid(s):
			continue
		var d := gap(s.global_transform, str(s.get_meta("style")), p)
		if d < bd:
			bd = d
			best = {"kind": "shell", "node": s, "style": str(s.get_meta("style")), "paint": s.get_meta("paint")}
	for key in _tiles_near(p):
		var t: Dictionary = parked_tiles[key]
		var node: Node3D = t.node
		if not is_instance_valid(node):
			continue
		var nx := node.global_transform
		for e in t.cars:
			if e[6]:
				continue
			var xf: Transform3D = nx * (e[2] as Transform3D)
			if xf.origin.distance_squared_to(p) > 64.0:
				continue
			var d := gap(xf, e[3], p)
			if d < bd:
				bd = d
				best = {"kind": "parked", "entry": e, "tile": t, "xf": xf, "style": e[3], "paint": e[4]}
	var tr = game.get("traffic") if game else null
	if tr != null and "cars" in tr:
		for c in tr.cars:
			if not is_instance_valid(c) or not c.alive or c.has_meta("cw_wrecked") or c.global_position.distance_squared_to(p) > 64.0:
				continue
			# a police unit mid-chase is not taken
			if c.get("special") == true and str(c.get("mode")) == "chase":
				continue
			var style := _traffic_style(c)
			# the single-deck bus (CarModel.TRAFFIC_ONLY) and any other non-drivable model is not enterable
			if not CarModel.STYLES.has(style):
				continue
			var d := gap(c.global_transform, style, p)
			if d < bd:
				bd = d
				best = {"kind": "traffic", "node": c, "style": style}
	var bs = game.get("boats") if game else null
	if bs is Array:
		for b in bs:
			if not is_instance_valid(b) or not b.boardable():
				continue
			var d: float = b.gap(p)
			if d < bd:
				bd = d
				best = {"kind": "boat", "node": b, "style": str(b.style)}
	return best


func _tiles_near(p: Vector3) -> Array:
	var out := []
	var i := floori(p.x / 1000.0)
	var j := floori(p.z / 1000.0)
	for di in range(-1, 2):
		for dj in range(-1, 2):
			var k := "%d_%d" % [i + di, j + dj]
			if parked_tiles.has(k):
				out.append(k)
	return out


## A traffic car's model, from the size of its collision box (traffic_car.gd keeps no style field).
static func _traffic_style(c: Node) -> String:
	if "style" in c:
		return str(c.get("style"))
	for ch in c.get_children():
		var cs := ch as CollisionShape3D
		if cs and cs.shape is BoxShape3D:
			var sz: Vector3 = (cs.shape as BoxShape3D).size
			var best := "hatch"
			var bd := INF
			for s in CarModel.STYLES:
				var st: Dictionary = CarModel.STYLES[s]
				var d := absf(sz.x - float(st.hw) * 2.0) + absf(sz.z - float(st.get("len", 4.2)) - 0.1)
				if d < bd:
					bd = d
					best = s
			return best
	return "hatch"


static func _traffic_paint(c: Node) -> Color:
	var parts = c.get("parts")
	if parts is Dictionary and parts.get("base_col") is Color:
		return parts.base_col
	if parts is Dictionary and parts.has("root"):
		for ch in (parts.root as Node).get_children():
			var mi := ch as MeshInstance3D
			if mi and mi.material_override is StandardMaterial3D:
				return (mi.material_override as StandardMaterial3D).albedo_color
	return Color(0.6, 0.6, 0.62)


# ---------- parked cars ----------

## A tile's parked cars become enterable: one box per car on a StaticBody3D under the tile node (replacing
## the merged parked-car collision), found from the tile's parked-car multimeshes. Call when the tile is ready
## (main thread).
func register_parked_tile(key: String, node: Node3D) -> void:
	forget_tile(key)
	# CarModel._parked is filled by tile workers under main.gd's park_lock, which a worker may hold for a
	# moment (loading a car): never wait for it on the main thread, retry next frame instead.
	var lk = game.get("park_lock") if game else null
	if lk is Mutex and not (lk as Mutex).try_lock():
		_retry_tiles[key] = node
		return
	var by_mesh := {}
	for s in CarModel.STYLES:
		if CarModel._parked.has(s):
			by_mesh[CarModel._parked[s]] = s
	if lk is Mutex:
		(lk as Mutex).unlock()
	if by_mesh.is_empty():
		return
	var body: StaticBody3D = null
	var cars := []
	for ch in node.get_children():
		var mmi := ch as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null or not by_mesh.has(mmi.multimesh.mesh):
			continue
		var style: String = by_mesh[mmi.multimesh.mesh]
		var mm := mmi.multimesh
		if body == null:
			body = StaticBody3D.new()
			body.name = "ParkedCars"
			body.collision_layer = Layers.WORLD
			body.collision_mask = 0
			node.add_child(body)
		var lift := Transform3D(Basis(), Vector3(0, _box_mid(style), 0))
		# (main.gd's own lists: asking the MultiMesh reads each batch back off the graphics card, up to a third of a second a tile)
		var xfs = mmi.get_meta("parked_xfs") if mmi.has_meta("parked_xfs") else null
		var cols = mmi.get_meta("parked_cols") if mmi.has_meta("parked_cols") else null
		for i in mm.instance_count:
			var lx: Transform3D = mmi.transform * (xfs[i] if xfs != null else mm.get_instance_transform(i))
			var paint: Color = cols[i] if cols != null else mm.get_instance_color(i)
			var owner := body.create_shape_owner(body)
			body.shape_owner_add_shape(owner, _box_shape(style))
			body.shape_owner_set_transform(owner, lx * lift)
			cars.append([mmi, i, lx, style, paint.srgb_to_linear(), owner, false])
	if body:
		parked_tiles[key] = {"node": node, "body": body, "cars": cars}


func forget_tile(key: String) -> void:
	parked_tiles.erase(key)
	_retry_tiles.erase(key)


func _retry_parked() -> void:
	for key in _retry_tiles.keys():
		var node = _retry_tiles[key]
		_retry_tiles.erase(key)
		if is_instance_valid(node) and (node as Node).is_inside_tree():
			register_parked_tile(key, node)
			if _retry_tiles.has(key):
				return     # the lock is still busy: try again next frame


func _take_parked(target: Dictionary) -> void:
	var e: Array = target.entry
	var t: Dictionary = target.tile
	e[6] = true
	var mmi := e[0] as MultiMeshInstance3D
	if is_instance_valid(mmi):
		# shrunk where it stands: moved 1000 m down, it stretched the batch's box, whose middle was then beyond the
		# batch's visibility range, and every parked car of the model within 250 m vanished with its collision left
		mmi.multimesh.set_instance_transform(e[1], Transform3D(Basis.from_scale(Vector3.ONE * 0.001), (mmi.transform.affine_inverse() * (e[2] as Transform3D)).origin))
	if is_instance_valid(t.body):
		(t.body as StaticBody3D).shape_owner_set_disabled(e[5], true)


# ---------- shells (cars standing still that are not the drivable one) ----------

func _make_shell(style: String, paint: Color, xf: Transform3D) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = "CarShell"
	sb.collision_layer = Layers.WORLD
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = _box_shape(style)
	cs.position = Vector3(0, _box_mid(style), 0)
	sb.add_child(cs)
	var m := CarModel.body(paint, 1.0, false, style)
	sb.add_child(m.root)
	var st: Dictionary = CarModel.STYLES[style]
	var wx: float = float(st.hw) - 0.14
	var wz: float = st.wz
	var wzr := CarModel.rear_axle(st)
	for spec in [[-wx, wz], [wx, wz], [-wx, -wzr], [wx, -wzr]]:
		var w := CarModel.wheel(style, spec[0])
		w.scale = Vector3.ONE * (float(st.wr) / 0.34)
		w.position = Vector3(spec[0], st.wr, spec[1])
		sb.add_child(w)
	sb.set_meta("style", style)
	sb.set_meta("paint", paint)
	var parent: Node = car.get_parent() if car.get_parent() else game
	parent.add_child(sb)
	sb.global_transform = xf
	shells.append(sb)
	while shells.size() > MAX_SHELLS:
		var far_i := 0
		var far_d := -1.0
		for i in shells.size():
			var d := shells[i].global_position.distance_squared_to(player.global_position)
			if d > far_d:
				far_d = d
				far_i = i
		var gone := shells[far_i]
		shells.remove_at(far_i)
		gone.queue_free()
	return sb


## The drivable car, empty, left where it stands as a shell (its origin moved down to the ground).
func _shell_from_car() -> void:
	var st: Dictionary = CarModel.STYLES[car.style]
	var paint: Color = car.paint if car.paint.r >= 0.0 else Color.html(st.colour).srgb_to_linear()
	var xf := car.global_transform
	var up := xf.basis.y
	_ray.from = xf.origin + up * 1.0
	_ray.to = xf.origin - up * 1.5
	_ray.exclude = [car.get_rid(), player.get_rid()]
	var hit := car.get_world_3d().direct_space_state.intersect_ray(_ray)
	if not hit.is_empty():
		xf.origin = xf.origin + up * up.dot((hit.position as Vector3) - xf.origin)
	var sb := _make_shell(car.style, paint, Transform3D(xf.basis.orthonormalized(), xf.origin))
	if "fuel" in car: sb.set_meta("fuel", car.fuel)
	var had = car.get("mods")
	var gar = game.get("garage") if game else null
	# the damage, and the gas and rounds used: the lock-up can hand this car out again while it stands here
	if gar != null and gar.has_method("sync_current") and bool(car.get_meta("lockup_parts", false)):
		gar.sync_current()
	sb.set_meta("lockup_i", int(car.get_meta("lockup_i", int(gar.data().current) if gar != null else -1)))
	sb.set_meta("lockup_parts", bool(car.get_meta("lockup_parts", false)))
	if had != null:
		sb.set_meta("mods", had)
		if not (had.weapons as Dictionary).is_empty():
			(load("res://scripts/car_weapons.gd") as GDScript).attach(sb).fit_from((had.weapons as Dictionary).duplicate())


## Cars left in the street stop being the lock-up's: number i (it has just come out of the lock-up again), or all of
## them (another story slot's list is in use now). They stay where they are, as anybody's.
func disown_shells(i := -1) -> void:
	for s in shells:
		if is_instance_valid(s) and (i < 0 or int(s.get_meta("lockup_i", -1)) == i):
			s.set_meta("lockup_i", -1)
			s.set_meta("lockup_parts", false)


## A traffic car pulls up where it is: it leaves the traffic and a shell takes its place.
func _shell_from_traffic(c: Node3D, style: String) -> Dictionary:
	var paint := _traffic_paint(c)
	var xf := c.global_transform
	c.set("alive", false)
	c.visible = false
	if c is CollisionObject3D:
		(c as CollisionObject3D).collision_layer = 0
	var sb := _make_shell(style, paint, xf)
	return {"kind": "shell", "node": sb, "style": style, "paint": paint}


## Make `car` the target car: the old one is left as a shell, `car` takes the target's place and look.
func _take_over(t: Dictionary) -> void:
	if t.kind == "car":
		return
	if passenger != null:
		drop_passenger(true)      # the passenger stays with the car that is left behind, standing beside it
	if car.is_inside_tree() and car.visible:
		_shell_from_car()
	var style: String = t.style
	var paint: Color = t.paint
	var xf: Transform3D
	if t.kind == "shell":
		var sb: StaticBody3D = t.node
		xf = sb.global_transform
		shells.erase(sb)
		sb.collision_layer = 0
		sb.queue_free()
	else:
		xf = t.xf
		_take_parked(t)
	var kept = null
	var whose := -1          # which of the lock-up's cars this is; -1: none, taken in the street
	var ours := false        # its parts are the ones in the lock-up's list (garage.gd sync_current)
	if t.kind == "shell":
		kept = t.node.get_meta("mods") if t.node.has_meta("mods") else null      # (a null default is an error)
		whose = int((t.node as Node).get_meta("lockup_i", -1))
		ours = bool((t.node as Node).get_meta("lockup_parts", false))
	if style != car.style or paint != car.paint:
		car.set_style(style, paint)
	if car.has_method("set_mods") and (kept != null or car.get("mods") != null):
		car.set_mods(kept)
	if "fuel" in car:
		car.fuel = float(t.node.get_meta("fuel")) if t.kind == "shell" and t.node.has_meta("fuel") else Fuel.found(xf.origin)
	car.set_meta("lockup_i", whose)
	car.set_meta("lockup_parts", ours)
	car.place(xf.origin + xf.basis.y * 0.08, xf.basis.z)
	car.freeze = false
	_target = {"kind": "car", "node": car, "style": car.style}


func _target_xf() -> Transform3D:
	match str(_target.get("kind", "")):
		"car":
			return car.global_transform
		"shell", "boat":
			return (_target.node as Node3D).global_transform
		_:
			return _target.xf


# ---------- getting in ----------

func _try_enter() -> void:
	var t := find_car(player.global_position)
	if t.is_empty():
		return
	if t.kind == "boat":
		_drag = false
		_target = t
		_side = -1.0 if ((t.node as Node3D).global_transform.affine_inverse() * player.global_position).x < 0.0 else 1.0
		_begin_enter()
		return
	_drag = t.kind == "traffic"
	if t.kind == "traffic":
		t = _shell_from_traffic(t.node, t.style)
	_target = t
	var xf := _target_xf()
	var style: String = t.style
	var exclude := [player.get_rid()]
	if t.kind == "car" or t.kind == "shell":
		exclude.append((t.node as CollisionObject3D).get_rid())
	elif t.kind == "parked":
		exclude.append((t.tile.body as CollisionObject3D).get_rid())
	_side = -1.0
	if _room(xf * stand_local(style, -1.0), exclude).is_empty() and not _room(xf * stand_local(style, 1.0), exclude).is_empty():
		_side = 1.0
	_path = side_path(style, xf.affine_inverse() * player.global_position, _side)
	_t = 0.0
	state = WALK_TO


func _walk(dt: float) -> void:
	_t += dt
	var xf := _target_xf()
	var aim := xf * _path[0]
	var to := aim - player.global_position
	to.y = 0.0
	var d := to.length()
	if d < (0.45 if _path.size() > 1 else 0.25):
		_path.remove_at(0)
		if _path.is_empty():
			_begin_enter()
			return
	elif _t > WALK_TIMEOUT:
		_begin_enter()
		return
	player.auto_move = to / maxf(d, 0.001) * clampf(d / 0.7, 0.3, 1.0)


func _begin_enter() -> void:
	player.auto_move = Vector3.ZERO
	_doors = null
	if str(_target.get("kind", "")) == "boat":
		vehicle = _target.node
		_drag = false
	else:
		_take_over(_target)
		vehicle = car
		_doors = CarDoors.of(car)
		_dside = CarDoors.side_name(_side)
		if _doors != null and not _doors.has_door(_dside):
			_doors = null
		_watch_doors()
	player.set_active(false)
	player.set_camera_follow(true, vehicle.get_rid())
	player.capture_mouse(false)
	_from = Transform3D(Basis(Vector3.UP, player.face_yaw), player.global_position)
	player.figure.rotation.y = 0.0
	_t = 0.0
	state = ENTER
	if _doors == null:
		_drag = false
		player.figure.play("enter_car")
		return
	_see_through()
	_closing = false
	player.figure.play("")
	player.figure.set_motion(0.0, true, 0.0)
	if _drag and _dside == "driver":
		_start_drag()
		_phase = E_DRAG
	else:
		_doors.open(_dside, DOOR_OPEN)
		_phase = E_OPEN
	_drag = false


## Seconds of a figure clip ("enter_car" / "exit_car"), as figure.gd plays it.
static func _dur(clip: String) -> float:
	return float(Figure.DUR.get(clip, 1.5))


## The figure's car clips are authored in the seat frame (the skinned rig): the root stays on the seat.
static func _seat_frame(fig: Node) -> bool:
	if fig == null:
		return false
	if fig.has_method("car_clips_in_seat_frame"):
		return bool(fig.call("car_clips_in_seat_frame"))
	return fig.get("skinned") == true       # figure.gd: this figure is the Blender character (its clips)


static func _mirror(fig: Node3D, on: bool) -> void:
	if fig != null and is_instance_valid(fig):
		fig.scale = Vector3(-1.0 if on else 1.0, 1.0, 1.0)


## A seated body at a door's seat: hips on the seat, facing the car's nose (figures face -Z).
func _seat_at(side: String, hip: float) -> Transform3D:
	var cx := car.global_transform
	var b := (cx.basis * Basis(Vector3.UP, PI)).orthonormalized()
	var cd := CarDoors.of(car)
	var s: Vector3 = cd.seat_world_point(side) if cd != null else cx * seat_local(car.style)
	return Transform3D(b, s - cx.basis.y.normalized() * (hip + SEAT_SINK))


## Where a body is u (0 in the doorway .. 1 seated) through getting in at `side`.
func _clip_xf(side: String, u: float, fig: Node3D, hip: float) -> Transform3D:
	var seat := _seat_at(side, hip)
	if _seat_frame(fig):
		# the clip starts standing on the ground beside a seat 0.49 m up: for any other seat start from this car's ground
		var up := car.global_transform.basis.y.normalized()
		var feet: float = (seat.origin - car.global_position).dot(up) + CLIP_RISE * hip / 0.93
		return Transform3D(seat.basis, seat.origin - up * feet * (1.0 - smoothstep(0.1, 0.7, u)))
	var cd := CarDoors.of(car)
	var entry: Vector3 = cd.entry_world_point(side) if cd != null else seat.origin
	return Transform3D(seat.basis, entry.lerp(seat.origin, smoothstep(0.15, 0.85, u)))


## Ground point at a door's stand point (door_world_point), probed for the ground; the bare point if blocked.
func _stand_point(side: String) -> Vector3:
	var cd := CarDoors.of(car)
	if cd == null:
		return car.global_transform * door_local(car.style, -1.0 if side.begins_with("driver") or side == "rear_driver" else 1.0)
	var sp := cd.door_world_point(side)
	var r := _room(sp, [car.get_rid(), player.get_rid()])
	return r[0] if not r.is_empty() else sp


func _watch_doors() -> void:
	var au = game.get("audio") if game else null
	if au != null and is_instance_valid(au) and au.has_method("watch_doors"):
		au.watch_doors(car)


## Pressed again while the door opens or the figure climbs in: back out the same way and shut the door.
func _cancel_enter() -> void:
	_to = _stand_point(_dside)
	if _phase == E_CLIP:
		var v := 1.0 - clampf(_t / _clip, 0.0, 1.0)
		_clip = _dur("exit_car")
		player.figure.play("exit_car")
		player.figure.set("action_t", v)
		_t = v * _clip
		_phase = X_CLIP
	else:
		_from = player.global_transform
		_t = 0.0
		_phase = X_STEP
		_mirror(player.figure, false)
		player.figure.play("")
	_doors.open(_dside, DOOR_OPEN)
	_pas_hold = 0.0
	_entered_once = false
	state = EXIT


func _entering(dt: float) -> void:
	if _doors != null and not is_instance_valid(_doors):
		_doors = null
	if _doors != null:
		_entering_doors(dt)
		return
	_t = minf(_t + dt / float(Figure.DUR.enter_car), 1.0)
	var seat := _seat_xf()
	var door := _door_world(_side)
	var p := _from.origin.lerp(door, smoothstep(0.0, 0.3, _t)).lerp(seat.origin, smoothstep(0.3, 1.0, _t))
	var q := Quaternion(_from.basis).slerp(Quaternion(seat.basis.orthonormalized()), smoothstep(0.0, 0.5, _t))
	player.global_transform = Transform3D(Basis(q), p)
	if _t >= 1.0:
		state = DRIVE
		player.set_camera_follow(false)
		player.figure.play("sit_drive")
		player.figure.visible = SHOW_DRIVER
		_set_driver(true)
		entered.emit(vehicle)


## Getting in through a door: (the dragged-out driver,) the door opening while the body steps into the
## doorway, the get-in clip, the door shutting near its end, seated.
func _entering_doors(dt: float) -> void:
	var fig: Node3D = player.figure
	var hip: float = fig.hip_height()
	match _phase:
		E_DRAG:
			_t += dt
			_drag_step()
			var f := _doors.door_world_facing(_dside)
			var b := Basis(Vector3.UP, atan2(-f.x, -f.z))
			player.global_transform = Transform3D(b, _from.origin)
			if _t >= _drag_len:
				_end_npc(true)
				_from = player.global_transform
				_doors.open(_dside, DOOR_OPEN)        # already open: nothing happens
				_phase = E_OPEN
				_t = 0.0
		E_OPEN:
			_t += dt
			var u := clampf(_t / DOOR_OPEN, 0.0, 1.0)
			var seat := _seat_at(_dside, hip)
			var entry := _doors.entry_world_point(_dside)
			var p := _from.origin.lerp(entry, smoothstep(0.0, 1.0, u))
			var q := Quaternion(_from.basis.orthonormalized()).slerp(Quaternion(seat.basis), smoothstep(0.0, 1.0, u))
			player.global_transform = Transform3D(Basis(q), p)
			fig.set_motion(1.2 if u < 1.0 else 0.0, true, 0.0)
			if u >= 1.0:
				_phase = E_CLIP
				_t = 0.0
				_clip = _dur("enter_car")
				_mirror(fig, _side > 0.0)
				fig.play("enter_car")
		E_CLIP:
			_t += dt
			var u := clampf(_t / _clip, 0.0, 1.0)
			player.global_transform = _clip_xf(_dside, u, fig, hip)
			if not _closing and _t >= _clip - DOOR_CLOSE:
				_closing = true
				_close_door(_dside, false)
			if u >= 1.0:
				if not _closing:
					_close_door(_dside, false)
				_seated()


## In the driver's seat: drive (or wait for a passenger still getting in).
func _seated() -> void:
	state = DRIVE
	_mirror(player.figure, false)
	player.global_transform = _seat_xf()
	player.set_camera_follow(false)
	player.figure.play("sit_drive")
	player.figure.visible = SHOW_DRIVER
	var waiting := passenger != null and _pas != P_SEATED and _pas != P_NONE
	_pas_hold = PASS_HOLD if waiting else 0.0
	_set_driver(not waiting)
	entered.emit(vehicle)


# ---------- dragging the driver out of a traffic car ----------

func _start_drag() -> void:
	_end_npc()
	_rng.randomize()
	var f: Node3D = Figure.new()
	f.name = "DraggedDriver"
	f.configure(Figure.random_look(_rng))
	var parent: Node = car.get_parent() if car.get_parent() else game
	parent.add_child(f)
	_npc = f
	_npc_t = 0.0
	f.play("sit_drive")
	f.global_transform = _seat_at("driver", f.hip_height())
	_drag_len = DOOR_OPEN + _dur("exit_car") + DRAG_PUSH + 0.15
	_doors.open("driver", DOOR_OPEN)


## The dragged driver this frame: seated while the door opens, climbs out, is pushed clear past the player.
func _drag_step() -> void:
	if _npc == null or not is_instance_valid(_npc):
		return
	var f := _npc
	var hip: float = f.hip_height()
	var clip := _dur("exit_car")
	var t := _t
	if t < DOOR_OPEN:
		f.global_transform = _seat_at("driver", hip)
		return
	if _npc_t == 0.0:
		_npc_t = 1.0
		f.play("exit_car")
	if t < DOOR_OPEN + clip:
		var v := clampf((t - DOOR_OPEN) / clip, 0.0, 1.0)
		f.global_transform = _clip_xf("driver", 1.0 - v, f, hip)
		return
	var cx := car.global_transform
	var out := -cx.basis.x.normalized()            # away from the driver's side (right-hand drive, -X)
	var back := -cx.basis.z.normalized()
	var entry := _doors.entry_world_point("driver")
	var dest := _doors.door_world_point("driver") + out * 0.8 + back * 0.7
	var w := smoothstep(0.0, 1.0, clampf((t - DOOR_OPEN - clip) / DRAG_PUSH, 0.0, 1.0))
	var d := dest - entry
	f.global_transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), entry.lerp(dest, w))
	if _npc_t == 1.0:
		_npc_t = 2.0
		f.play("")
	f.set_motion(2.0 * (1.0 - w), true, 0.0)


## The dragged driver is let go: it runs off (and is freed a little later). now: freed at once.
func _end_npc(run := false) -> void:
	if _npc == null:
		return
	if is_instance_valid(_npc):
		if run:
			var cx := car.global_transform
			var dir := (-cx.basis.x - cx.basis.z * 0.6)
			dir.y = 0.0
			_fleeing.append([_npc, 0.0, dir.normalized()])
		else:
			_npc.queue_free()
	_npc = null


func _flee_step(dt: float) -> void:
	for i in range(_fleeing.size() - 1, -1, -1):
		var e: Array = _fleeing[i]
		var f = e[0]
		if not is_instance_valid(f):
			_fleeing.remove_at(i)
			continue
		e[1] = float(e[1]) + dt
		var dir: Vector3 = e[2]
		var run := 3.6 if float(e[1]) < 4.0 else 0.0
		(f as Node3D).global_position += dir * run * dt
		(f as Node3D).rotation = Vector3(0.0, atan2(-dir.x, -dir.z), 0.0)
		f.set_motion(run, true, 0.0)
		if float(e[1]) > 9.0:
			(f as Node).queue_free()
			_fleeing.remove_at(i)


func _door_world(side: float) -> Vector3:
	if _veh() != car:
		return vehicle.global_transform * vehicle.board_local(side)
	return car.global_transform * door_local(car.style, side)


## Where the player's body goes when seated: hips on the seat, facing the car's nose (the figure faces -Z).
func _seat_xf() -> Transform3D:
	var v := _veh()
	var cx := v.global_transform
	var b := (cx.basis * Basis(Vector3.UP, PI)).orthonormalized()
	var hip: float = player.figure.hip_height()
	var sl: Vector3 = v.seat_local() if v != car else seat_local(car.style) - Vector3(0.0, SEAT_SINK, 0.0)
	var o: Vector3 = cx * sl - cx.basis.y.normalized() * hip
	return Transform3D(b, o)


# ---------- getting out ----------

## Ground point beside the car with room for a person, or [] if blocked. `p` is at the door, car height.
func _room(p: Vector3, exclude: Array) -> Array:
	var space := player.get_world_3d().direct_space_state
	_ray.from = p + Vector3.UP * 1.2
	_ray.to = p + Vector3.DOWN * 2.0
	_ray.exclude = exclude
	var hit := space.intersect_ray(_ray)
	var g := p.y
	if not hit.is_empty():
		if (hit.normal as Vector3).y < 0.6:
			return []
		g = (hit.position as Vector3).y
	if absf(g - p.y) > 1.3:
		return []
	_query.transform = Transform3D(Basis(), Vector3(p.x, g + 0.18 + _probe.height * 0.5, p.z))
	_query.exclude = exclude
	if not space.intersect_shape(_query, 1).is_empty():
		return []
	return [Vector3(p.x, g, p.z)]


func _begin_exit() -> void:
	if _veh() != car:
		var bspot: Array = vehicle.exit_spot([player.get_rid()])
		if bspot.is_empty():
			state = DRIVE
			_set_driver(true)
			if game and game.has_method("_message"):
				game._message(vehicle.no_exit_words() if vehicle.has_method("no_exit_words") else "No dry land to step onto here.")
			return
		_to = bspot[0]
		_side = 1.0
		_doors = null
		_entered_once = true
		_from = player.global_transform
		if passenger != null and not _passenger_waits():
			drop_passenger(true)      # off the boat with the player
		player.yaw = _exit_heading()
		player.set_camera_follow(true, vehicle.get_rid())
		player.figure.visible = true
		player.figure.play("exit_car")
		_t = 0.0
		state = EXIT
		return
	var cx := car.global_transform
	var exclude := [car.get_rid(), player.get_rid()]
	var spot := _room(cx * stand_local(car.style, -1.0), exclude)
	_side = -1.0
	if spot.is_empty():
		spot = _room(cx * stand_local(car.style, 1.0), exclude)
		_side = 1.0
	if spot.is_empty():
		_side = 0.0
		var sl := seat_local(car.style)
		spot = [cx * Vector3(0.0, CarModel.roof_top(car.style) + 0.03, sl.z + 0.2)]
	_to = spot[0]
	_from = player.global_transform
	_pas_hold = 0.0
	_entered_once = true
	# the passenger gets out with the player (unless told to wait in the car); when the player has to leave by
	# the passenger door the passenger always gets out first, or the player would slide across into them
	if passenger != null and (not _passenger_waits() or _side > 0.0):
		drop_passenger(false)
	# the on-foot camera takes over now: it follows the body out of the seat, looking the way the car points
	player.yaw = _exit_heading()
	player.set_camera_follow(true, car.get_rid())
	player.figure.visible = true
	_t = 0.0
	state = EXIT
	_doors = CarDoors.of(car) if _side != 0.0 else null
	_dside = CarDoors.side_name(_side)
	if _doors != null and not _doors.has_door(_dside):
		_doors = null
	if _doors == null:
		player.figure.play("exit_car")
		return
	_watch_doors()
	_see_through()
	_doors.open(_dside, DOOR_OPEN)
	_clip = _dur("exit_car")
	if _side > 0.0:
		_phase = X_SLIDE              # no room on the driver's side: across to the passenger seat first
		_slide_wait = 0.0
		player.figure.play("sit_drive")
	else:
		_phase = X_CLIP
		player.figure.play("exit_car")


func _exiting(dt: float) -> void:
	if _doors != null and not is_instance_valid(_doors):
		_doors = null
		_t = 1.0
	if _doors != null:
		_exiting_doors(dt)
		return
	_t = minf(_t + dt / float(Figure.DUR.exit_car), 1.0)
	var u := smoothstep(0.1, 0.95, _t)
	var p := _from.origin.lerp(_to, u)
	if _side == 0.0:
		p.y += sin(PI * u) * 0.5
	var heading := _exit_heading()
	var q := Quaternion(_from.basis.orthonormalized()).slerp(Quaternion(Basis(Vector3.UP, heading)), smoothstep(0.3, 1.0, _t))
	player.global_transform = Transform3D(Basis(q), p)
	if _t >= 1.0:
		player.set_active(true)
		player.set_camera_follow(false)
		player.place(_to, heading)
		player.figure.play("")
		player.capture_mouse(true)
		state = FOOT
		exited.emit(_veh())


## Getting out through a door: (slide across,) the get-out clip to the doorway, a step clear of the door,
## the door shuts behind.
func _exiting_doors(dt: float) -> void:
	var fig: Node3D = player.figure
	var hip: float = fig.hip_height()
	_t += dt
	match _phase:
		X_SLIDE:
			_slide_wait += dt
			if _slide_wait < 3.0 and passenger != null and is_instance_valid(passenger) and _pas_veh == car \
					and (_pas == P_SEATED or _pas == P_OUT or _pas == P_CLIP or _pas == P_OPEN):
				_t = 0.0                  # the passenger seat is still taken: wait for them to climb out first
			var u := clampf(_t / SLIDE, 0.0, 1.0)
			player.global_transform = _seat_at("driver", hip).interpolate_with(_seat_at(_dside, hip), smoothstep(0.0, 1.0, u))
			if u >= 1.0:
				_phase = X_CLIP
				_t = 0.0
				_mirror(fig, true)
				fig.play("exit_car")
		X_CLIP:
			_mirror(fig, _side > 0.0)
			var v := clampf(_t / _clip, 0.0, 1.0)
			player.global_transform = _clip_xf(_dside, 1.0 - v, fig, hip)
			if v >= 1.0:
				_phase = X_STEP
				_t = 0.0
				_from = player.global_transform
				_mirror(fig, false)
				fig.play("")
		X_STEP:
			var u := clampf(_t / STEP_OUT, 0.0, 1.0)
			var heading := _exit_heading()
			var q := Quaternion(_from.basis.orthonormalized()).slerp(Quaternion(Basis(Vector3.UP, heading)), smoothstep(0.0, 1.0, u))
			player.global_transform = Transform3D(Basis(q), _from.origin.lerp(_to, smoothstep(0.0, 1.0, u)))
			fig.set_motion(1.2 if u < 1.0 else 0.0, true, 0.0)
			if u >= 1.0:
				_close_door(_dside, false)
				var was_in := _entered_once
				player.set_active(true)
				player.set_camera_follow(false)
				player.place(_to, heading)
				fig.play("")
				player.capture_mouse(true)
				state = FOOT
				if was_in:
					exited.emit(_veh())


## Shut a door unless the other user of it (the player or the passenger) is still in its swing.
func _close_door(side: String, by_passenger: bool) -> void:
	var cd := CarDoors.of(car)
	if cd == null:
		return
	if by_passenger and (state == ENTER or state == EXIT) and _doors == cd and _dside == side:
		return
	if not by_passenger and side == "passenger" and _pas != P_NONE and _pas != P_SEATED and _pas != P_WALK:
		return
	cd.close(side, DOOR_CLOSE)


## Facing the way the car points (the figure's -Z along the car's nose).
func _exit_heading() -> float:
	var f := _veh().global_transform.basis.z
	return atan2(-f.x, -f.z)


# ---------- the passenger (owner request 8: Kit rides with Sam in story mission 1) ----------

## Put a figure (a director cast figure, a figure.gd rig) in the passenger seat of the vehicle being driven
## (`car` unless the player is in a boat): to a car it walks up to the passenger door (round the car if
## needed), the door opens, it climbs in (mirrored clip) and rides parented to the car, visible. instant (and
## always for a boat): straight into the seat. false if there is no passenger seat.
func board_passenger(fig: Node3D, id := "", instant := false) -> bool:
	if fig == null or not is_instance_valid(fig) or car == null:
		return false
	var boat := in_boat() or (state == ENTER and vehicle != car)
	if not boat:
		var cd := CarDoors.of(car)
		if cd == null or not cd.has_door("passenger"):
			return false
	if passenger != null and passenger != fig:
		drop_passenger(true)
	if passenger == fig and _pas != P_NONE:
		if (instant or boat) and _pas != P_SEATED:
			_seat_passenger()
		return true
	passenger = fig
	passenger_id = id
	fig.set("passenger_pose", true)     # figure.gd: seated with hands in the lap, not on the wheel
	_pas_parent = fig.get_parent()
	_pas_veh = vehicle if boat else car
	_pas_closing = false
	_pas_auto = false
	if instant or boat:
		_seat_passenger()
		return true
	var cx := car.global_transform
	_pas_path = side_path(car.style, cx.affine_inverse() * fig.global_position, 1.0)
	_pas = P_WALK
	_pas_t = 0.0
	return true


## The passenger gets out of the passenger door (or, instant, stands beside it at once) and is left where it
## stands, back under its own parent (the director keeps using it).
func drop_passenger(instant := false) -> void:
	if passenger == null:
		return
	if not is_instance_valid(passenger):
		_pas_clear()
		return
	var fig := passenger
	if _pas_veh != null and is_instance_valid(_pas_veh) and _pas_veh != car:
		# off a boat: onto dry land beside it if there is any, else left standing where it is
		_unparent_passenger()
		var spot: Array = _pas_veh.exit_spot([player.get_rid()]) if _pas_veh.has_method("exit_spot") else []
		if not spot.is_empty():
			fig.global_position = (spot[0] as Vector3) + _pas_veh.global_transform.basis.x.normalized() * 0.8
		fig.play("")
		fig.set_motion(0.0, true, 0.0)
		_pas_clear()
		return
	var cd := CarDoors.of(car)
	if _pas == P_WALK or cd == null:
		fig.set_motion(0.0, true, 0.0)
		_unparent_passenger()
		_pas_clear()
		return
	if instant or _pas == P_STEP:
		_unparent_passenger()
		var sp := _passenger_ground(cd.door_world_point("passenger"))
		fig.global_position = sp
		fig.rotation = Vector3(0.0, _exit_heading_car(), 0.0)
		_mirror(fig, false)
		fig.play("")
		fig.set_motion(0.0, true, 0.0)
		if (state != ENTER and state != EXIT) or _dside != "passenger":
			cd.set_open_now("passenger", false)
		_pas_clear()
		return
	if _pas == P_OUT:
		return
	# from the seat (or part way in): the get-out clip from where it is
	var v := 0.0
	if _pas == P_CLIP:
		v = 1.0 - clampf(_pas_t / _dur("enter_car"), 0.0, 1.0)
	elif _pas == P_OPEN:
		v = 1.0
	cd.open("passenger", DOOR_OPEN)
	_pas = P_OUT
	_pas_t = v * _dur("exit_car")
	_mirror(fig, true)
	fig.play("exit_car")
	fig.set("action_t", v)


## Seated, sitting down or getting out (not walking up, not gone).
func passenger_in() -> bool:
	return passenger != null and is_instance_valid(passenger) and _pas != P_NONE and _pas != P_WALK


func passenger_seated() -> bool:
	return passenger != null and is_instance_valid(passenger) and _pas == P_SEATED


func _pas_clear() -> void:
	if passenger != null and is_instance_valid(passenger):
		passenger.set("passenger_pose", false)
	passenger = null
	passenger_id = ""
	_pas = P_NONE
	_pas_t = 0.0
	_pas_veh = null
	_pas_auto = false
	_pas_path.clear()


func _unparent_passenger() -> void:
	var fig := passenger
	if fig == null or not is_instance_valid(fig):
		return
	var back: Node = _pas_parent if _pas_parent != null and is_instance_valid(_pas_parent) else (car.get_parent() if car.get_parent() else game)
	if fig.get_parent() != back:
		fig.reparent(back, true)
	var y := fig.global_rotation.y
	fig.rotation = Vector3(0.0, y, 0.0)
	fig.scale = Vector3.ONE


## Where a passenger sits in a boat (beside and ahead of the helm), boat space: hips.
static func boat_passenger_local(b: Node3D) -> Vector3:
	var s: Vector3 = b.seat_local() if b.has_method("seat_local") else Vector3.ZERO
	return Vector3(0.55 if s.x <= 0.0 else -0.55, s.y, s.z + 0.75)


func _seat_passenger() -> void:
	var fig := passenger
	if fig == null or not is_instance_valid(fig):
		_pas_clear()
		return
	var host: Node3D = _pas_veh if _pas_veh != null and is_instance_valid(_pas_veh) else car
	if fig.get_parent() != host:
		if fig.get_parent() == null:
			host.add_child(fig)
		else:
			fig.reparent(host, false)
	var hip: float = fig.hip_height()
	var local: Transform3D
	if host == car:
		local = car.global_transform.affine_inverse() * _seat_at("passenger", hip)
	else:
		local = Transform3D(Basis(Vector3.UP, PI), boat_passenger_local(host) - Vector3(0.0, hip, 0.0))
	fig.transform = local
	fig.scale = Vector3.ONE
	fig.visible = true
	fig.play("sit_drive")
	fig.set_motion(0.0, true, 0.0)
	_pas = P_SEATED
	if host == car:
		var cd := CarDoors.of(car)
		if cd != null and not ((state == ENTER or state == EXIT) and _dside == "passenger") and not _pas_closing \
				and not cd.is_closed("passenger"):
			cd.set_open_now("passenger", false)
		_see_through()


## Ground height under a point beside the car (the car's own plane if nothing is found).
func _passenger_ground(p: Vector3) -> Vector3:
	var r := _room(p, [car.get_rid(), player.get_rid()])
	return r[0] if not r.is_empty() else p


func _exit_heading_car() -> float:
	var f := car.global_transform.basis.z
	return atan2(-f.x, -f.z)


## The passenger this frame (walking up, the door, the clips).
func _passenger_step(dt: float) -> void:
	var fig := passenger
	if not is_instance_valid(fig):
		_pas_clear()
		return
	if _pas == P_SEATED or _pas == P_NONE:
		return
	var cd := CarDoors.of(car)
	if cd == null:
		drop_passenger(true)
		return
	_pas_t += dt
	var hip: float = fig.hip_height()
	match _pas:
		P_WALK:
			# the car drives off (or something is in the way for too long): into the seat
			if car.linear_velocity.length() > 1.5 or _pas_t > 14.0 \
					or fig.global_position.distance_to(car.global_position) > PASS_REACH + 5.0:
				_seat_passenger()
				return
			var cx := car.global_transform
			var aim := cx * _pas_path[0]
			var to := aim - fig.global_position
			var d := Vector2(to.x, to.z).length()
			if d < (0.4 if _pas_path.size() > 1 else 0.12):
				_pas_path.remove_at(0)
				if _pas_path.is_empty():
					fig.set_motion(0.0, true, 0.0)
					cd.open("passenger", DOOR_OPEN)
					_pas = P_OPEN
					_pas_t = 0.0
					_pas_from = Transform3D(Basis(Vector3.UP, fig.global_rotation.y), fig.global_position)
				return
			var step := minf(PASS_WALK * dt, d)
			var np := fig.global_position + Vector3(to.x / d * step, 0.0, to.z / d * step)
			np.y = lerpf(fig.global_position.y, aim.y, clampf(dt * 6.0, 0.0, 1.0))
			fig.global_position = np
			fig.rotation = Vector3(0.0, atan2(-to.x, -to.z), 0.0)
			fig.set_motion(PASS_WALK, true, 0.0)
		P_OPEN:
			var u := clampf(_pas_t / DOOR_OPEN, 0.0, 1.0)
			var seat := _seat_at("passenger", hip)
			var entry := cd.entry_world_point("passenger")
			var q := Quaternion(_pas_from.basis.orthonormalized()).slerp(Quaternion(seat.basis), smoothstep(0.0, 1.0, u))
			fig.global_transform = Transform3D(Basis(q), _pas_from.origin.lerp(entry, smoothstep(0.0, 1.0, u)))
			fig.set_motion(1.2 if u < 1.0 else 0.0, true, 0.0)
			if u >= 1.0:
				_pas = P_CLIP
				_pas_t = 0.0
				_pas_closing = false
				fig.play("enter_car")
				fig.scale = Vector3(-1.0, 1.0, 1.0)
		P_CLIP:
			var clip := _dur("enter_car")
			var u := clampf(_pas_t / clip, 0.0, 1.0)
			fig.global_transform = _clip_xf("passenger", u, fig, hip)
			fig.scale = Vector3(-1.0, 1.0, 1.0)
			if not _pas_closing and _pas_t >= clip - DOOR_CLOSE:
				_pas_closing = true
				_close_door("passenger", true)
			if u >= 1.0:
				_seat_passenger()
		P_OUT:
			var clip := _dur("exit_car")
			var v := clampf(_pas_t / clip, 0.0, 1.0)
			fig.global_transform = _clip_xf("passenger", 1.0 - v, fig, hip)
			fig.scale = Vector3(-1.0, 1.0, 1.0)
			if v >= 1.0:
				_unparent_passenger()
				fig.play("")
				_pas = P_STEP
				_pas_t = 0.0
				_pas_from = fig.global_transform
				# the player is coming out of the same door after them: stand a step towards the back, clear of it
				_pas_aside = state == EXIT and _doors != null and _dside == "passenger"
		P_STEP:
			var u := clampf(_pas_t / STEP_OUT, 0.0, 1.0)
			var sp := cd.door_world_point("passenger")
			if _pas_aside:
				sp -= car.global_transform.basis.z.normalized() * 0.9
			var to := _passenger_ground(sp)
			var heading := _exit_heading_car()
			var q := Quaternion(_pas_from.basis.orthonormalized()).slerp(Quaternion(Basis(Vector3.UP, heading)), smoothstep(0.0, 1.0, u))
			fig.global_transform = Transform3D(Basis(q), _pas_from.origin.lerp(to, smoothstep(0.0, 1.0, u)))
			fig.set_motion(1.2 if u < 1.0 else 0.0, true, 0.0)
			if u >= 1.0:
				fig.rotation = Vector3(0.0, heading, 0.0)
				_close_door("passenger", true)
				_pas_clear()


## The running mission's current step (a Dictionary), or {}.
func _mission_step() -> Dictionary:
	var ms = game.get("missions") if game else null
	if ms == null or not is_instance_valid(ms):
		return {}
	if str(ms.get("state")) != "running":
		return {}
	var act = ms.get("active")
	var i = ms.get("step_i")
	if not (act is Dictionary) or not (i is int) or not ((act as Dictionary).get("steps") is Array):
		return {}
	var steps: Array = act.steps
	if i < 0 or i >= steps.size() or not (steps[i] is Dictionary):
		return {}
	return steps[i]


## The cast id the running mission's current step wants with the player ("passenger": id), or "".
func _mission_passenger() -> String:
	return str(_mission_step().get("passenger", ""))


## The current step keeps its passenger in the car while the player gets out ("waits_in_car": true).
func _passenger_waits() -> bool:
	var s := _mission_step()
	return bool(s.get("waits_in_car", false)) and passenger_id != "" and str(s.get("passenger", "")) == passenger_id


## Four times a second, story steps with "passenger": that director figure gets in when the player gets in
## (walking up if it is near, put straight in the seat if it is missing or far while driving); a passenger the
## steps no longer want gets out once the player is on foot.
func _auto_passenger() -> void:
	if passenger != null and not is_instance_valid(passenger):
		_pas_clear()
	if vehicle == car and (driving() or passenger_in()):
		_see_through()        # again after anything put the plain glass back (damage repairs, a new body)
	var dir = game.get("director") if game else null
	if dir == null or not is_instance_valid(dir) or not ("figures" in dir):
		return
	if not _dir_hooked and dir.has_signal("scene_started"):
		_dir_hooked = true
		dir.scene_started.connect(_on_scene_started)
	if dir.get("active") == true:
		return
	var want := _mission_passenger()
	if passenger != null:
		if _pas_auto and want != passenger_id and (state == FOOT or state == WALK_TO) and _pas == P_SEATED:
			drop_passenger(false)
		return
	if want == "" or car == null or not car.is_inside_tree():
		return
	var fig = (dir.figures as Dictionary).get(want)
	var ok: bool = fig is Node3D and is_instance_valid(fig)
	if in_boat():
		if state == DRIVE:
			if not ok and dir.has_method("spawn_cast"):
				fig = dir.spawn_cast(want, vehicle.global_transform)
			if fig is Node3D and is_instance_valid(fig) and board_passenger(fig, want, true):
				_pas_auto = true
		return
	if vehicle != car:
		return
	# the step says they are in the car but nobody has made them yet (a checkpoint restart, or they were taken
	# away earlier): they are already sitting in it when the player comes back (not for a boat's steps)
	var stp := _mission_step()
	var boat_step: bool = str(stp.get("type", "")) == "boat_to" or str(stp.get("vehicle", "")) == "boat" or stp.has("boat")
	if not ok and not boat_step and (state == FOOT or state == WALK_TO) and dir.has_method("spawn_cast") \
			and car.global_position.distance_to(player.global_position) < 40.0:
		fig = dir.spawn_cast(want, car.global_transform)
		if fig is Node3D and is_instance_valid(fig) and board_passenger(fig, want, true):
			_pas_auto = true
		return
	if state != ENTER and state != DRIVE and state != EXIT_WAIT and not (state == WALK_TO and str(_target.get("kind", "")) == "car"):
		return
	var near: bool = ok and (fig as Node3D).global_position.distance_to(car.global_position) < PASS_REACH
	if near and (state != DRIVE or car.linear_velocity.length() < 1.0):
		if board_passenger(fig, want):
			_pas_auto = true
		if state == DRIVE and _pas != P_SEATED:
			_pas_hold = PASS_HOLD
			_set_driver(false)
	elif state == DRIVE or state == EXIT_WAIT:
		if not ok and dir.has_method("spawn_cast"):
			fig = dir.spawn_cast(want, car.global_transform)
		if fig is Node3D and is_instance_valid(fig) and board_passenger(fig, want, true):
			_pas_auto = true


## A scene that moves the passenger takes it out of the car first (at once, beside the door), so the scene's
## own place / walk cues put it where they want.
func _on_scene_started(_id: String) -> void:
	if passenger == null or passenger_id == "":
		return
	var dir = game.get("director") if game else null
	var cur = dir.get("cur") if dir != null else null
	var cues = cur.get("cues") if cur != null else null
	if not (cues is Array):
		return
	for c in cues:
		if c is Dictionary and str(c.get("actor", "")) == passenger_id and str(c.get("do", "")) in ["place", "walk"]:
			drop_passenger(true)
			return


## While someone sits in the player's car the windows are see-through (a darker tint with alpha) so they can
## be seen; damaged (crazed, burnt) glass is left as it is.
func _see_through() -> void:
	if car == null or not SHOW_DRIVER:
		return
	var parts = car.get("_parts")
	if not (parts is Dictionary):
		return
	var opaque: Material = CarModel._shared("glass")
	if _clear_glass_mat == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.03, 0.045, 0.055, 0.5)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic = 0.35
		m.roughness = 0.05
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_clear_glass_mat = m
	var gl = (parts as Dictionary).get("glass_mi")
	if gl is MeshInstance3D and is_instance_valid(gl) and (gl as MeshInstance3D).material_override == opaque:
		(gl as MeshInstance3D).material_override = _clear_glass_mat
	for dm in (parts as Dictionary).get("door_mis", []):
		if dm is MeshInstance3D and is_instance_valid(dm) and (dm as MeshInstance3D).get_surface_override_material(1) == opaque:
			(dm as MeshInstance3D).set_surface_override_material(1, _clear_glass_mat)

## Screenshot staging (MD_CAR_ENTRY_DEMO, see _demo): set up the moment to photograph.
func _demo_fire() -> void:
	match _demo:
		"enter":
			if state != FOOT or car == null or not car.is_inside_tree():
				return
			var cx := car.global_transform
			var stand := cx * stand_local(car.style, -1.0)
			var back := -cx.basis.z.normalized()
			var out := -cx.basis.x.normalized()
			var from := stand + back * 1.8 + out * 0.9
			var to := stand - from
			var h := atan2(-to.x, -to.z)
			player.place(Vector3(from.x, stand.y + 0.05, from.z), h)
			player.yaw = h + 0.55
			player.pitch = -0.22
			_try_enter()
		"torch":
			var inv = game.get("inventory") if game else null
			if inv != null and is_instance_valid(inv) and inv.has_method("equip"):
				if inv.has_method("set_story_mode") and not bool(inv.get("story_mode")):
					inv.set_story_mode(false)
				print("TEST car_entry demo torch: ", inv.equip("torch"), " lit=", inv.torch_lit())
		"kit":
			if passenger != null or vehicle != car:
				return
			var dir = game.get("director") if game else null
			var fig: Node3D = null
			if dir != null and is_instance_valid(dir) and dir.has_method("spawn_cast"):
				fig = dir.spawn_cast("kit", car.global_transform)
			if fig != null:
				board_passenger(fig, "kit", true)
				print("TEST car_entry demo kit seated=", passenger_seated())