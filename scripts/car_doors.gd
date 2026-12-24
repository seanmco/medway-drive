class_name CarDoors
extends Node
## A car's doors opening and closing (2.0.0, owner request 6). CarModel.body() makes the door meshes (hinged
## at their front edge, cut out of the lofted body, window glass on the door) and adds one of these, named
## "CarDoors", under the body root; body() also returns it as parts.doors. So the player's car (car.gd),
## traffic cars (traffic_car.gd), shells of parked or taken cars (car_entry.gd _make_shell) and mission
## cars all have working doors with no change to those scripts. Parked cars in a tile's MultiMesh are one
## baked mesh with no doors: car_entry.gd already swaps one for a body() shell when it is taken.
## Collision is unchanged (the body box); doors are looks only.
##
## Sides: "driver" (right, right-hand drive), "passenger" (left), "rear_driver", "rear_passenger".
## Two-door styles (wedge, gt, van) have only the front pair; the bus only "passenger", its kerb-side door, whose two
## leaves swing together (CarModel.doors_of "leaf_of": the second leaf follows and has no side name of its own).
##
## API:
##   CarDoors.of(node) -> CarDoors          the doors of a car / body root / shell (null if none)
##   CarDoors.side_name(sign, rear := false) car_entry's side sign (-1 driver, +1 passenger) to a side name
##   CarDoors.stand_local / entry_local / seat_local(style, side)   the same points in the car's own space,
##                                          static, for before the car with the doors exists (WALK_TO path)
##   open(side, secs := 0.6) -> bool / close(side, secs := 0.6) -> bool / toggle(side, secs)   start an
##                                          eased (smoothstep) swing; calling the other one mid-swing reverses
##                                          it from where it is (cancellable). A door already there: true and
##                                          NO signal, so check is_closed()/is_fully_open() before waiting.
##   is_open(side)       open or opening     is_closed(side)  shut and still     is_moving(side)
##   is_fully_open(side) openness(side) -> 0..1 (eased)       set_open_now(side, open) / close_all(now)
##   door_world_point(side) -> Vector3      where a figure waits while the door swings: on the ground 0.5 m
##                                          out, 0.3 m behind the door's back edge, clear of the whole swing
##   door_world_facing(side) -> Vector3     the way that figure faces (towards entry_world_point)
##   entry_world_point(side) -> Vector3     on the ground in the doorway, 0.55 m outboard of the seat's hips:
##                                          where car_get_in starts / car_get_out ends (docs/CHARACTERS.md);
##                                          inside the swing, so only while the door is open
##   seat_world_point(side) -> Vector3      hips of someone sitting in the seat behind that door
##   hinge_world_point(side) -> Vector3     the hinge (A or B pillar) on the ground
##   door_node(side) -> Node3D, sides() -> PackedStringArray, has_door(side)
##   signals door_opened(side), door_closed(side) when a swing finishes
## Unknown sides: open/close return false; the *_point functions fall back to the first door.
## No allocation per frame: _process only runs while a door swings and works on packed arrays.
##
## INTEGRATION (car_entry.gd and player.gd are owned by another chain; nothing here edits them). The same
## text is in docs/INTEGRATE_OWNER_REQUESTS.md under "Chain: car doors (owner request 6)".
##  Timing (docs/CHARACTERS.md): car_get_in / car_get_out are 1.5 s with the root fixed in the seat frame
##  (root = seat - 0.93 m * k, facing the car's nose; mirror the model, scale.x = -1, on the passenger side).
##  The door opens in 0.3 s and closes in 0.25 s: open(side, 0.3) / close(side, 0.25). figure.gd DUR
##  enter_car / exit_car = 1.5.
##  1. WALK_TO (car_entry._try_enter): the path's last point becomes
##     CarDoors.stand_local(style, CarDoors.side_name(_side)) instead of door_local(style, _side), and the
##     room checks (_try_enter and _begin_exit) probe xf * CarDoors.stand_local(...) instead of door_local.
##     Do NOT call _take_parked() early: it only hides the MultiMesh car and turns off its collision.
##  2. _begin_enter, right after `_take_over(_target); vehicle = car`: `var doors := CarDoors.of(car)`
##     (_take_over has put `car` in the target's place, rebuilt with doors if the style or paint changed),
##     side = CarDoors.side_name(_side). If doors == null or not doors.has_door(side), keep today's path.
##     a. doors.open(side, 0.3); over those 0.3 s move the figure from where it stands to
##        doors.entry_world_point(side), turning to the car's heading.
##     b. play "car_get_in" (1.5 s) with the root on _seat_xf() (seat_world_point("driver") equals
##        car_entry.seat_local(style), so _seat_xf() can stay). At 1.25 s: doors.close(side, 0.25).
##     c. at the end: loop "sit", _set_driver(true) (or on door_closed).
##     Cancel (key pressed again) during a-b: doors.close(side, 0.25) once the figure is back at
##     door_world_point (play car_get_out from the current time, or lerp back), state FOOT.
##  3. Get out (_begin_exit, car at or under EXIT_SPEED): _set_driver(false); doors.open(side, 0.3) at once;
##     "car_get_out" (1.5 s) from the seat; then 0.3 s from entry_world_point to door_world_point; then
##     doors.close(side, 0.25); FOOT. No room on the driver's side: side "passenger" (slide across first:
##     seat_world_point("driver") -> seat_world_point("passenger")).
##  4. Kit (story mission 1, request 8): same as 2 with side "passenger" on the player's car: walk to
##     door_world_point("passenger"), open, entry_world_point, car_get_in (mirrored), seat at
##     seat_world_point("passenger") with the figure parented to the car's body root (the CarDoors node's
##     parent) so it rides along visibly, close. Out on the Esplanade is 3 with "passenger". Each door
##     animates on its own, so Sam and Kit can get in at the same time.
##  5. Dragging a driver out of a traffic car: today _try_enter turns it into a shell at once and
##     _begin_enter replaces the shell with `car`. Do the drag after _take_over on CarDoors.of(car): open
##     ("driver", 0.3), an NPC figure (SHOW it) at seat_world_point("driver") plays car_get_out (or a
##     "dragged" clip) to entry_world_point("driver"), then is pushed 0.8 m out past door_world_point; the
##     player then does 2a-c through the same open door (open() on an open door is a no-op).
##  6. SHOW_DRIVER in car_entry.gd can now be true: the cabin has a floor and seats (the glass is still
##     opaque, so the seated figure shows through an open door, not through closed windows).
##  7. Pooled traffic cars (traffic_car.reuse) and teleports/respawns should call CarDoors.of(car)
##     .close_all(true) so a reused car never drives off with a door open.
##  8. Savegame: nothing to save (doors are always shut when a game loads).
##  9. Sound chain (optional): door_opened / door_closed fire when a swing ends (the close "thunk").
signal door_opened(side: String)
signal door_closed(side: String)

const DURATION := 0.6

var style := "hatch"
var front := 1.0

var _names := PackedStringArray()
var _nodes: Array[Node3D] = []
var _leaf := PackedInt32Array()      # the door whose swing also moves this one (the bus's second leaf), or -1
var _sides := PackedStringArray()    # the names without the second leaves
var _ang := PackedFloat32Array()     # signed full-open angle about the hinge's vertical axis (radians)
var _t := PackedFloat32Array()       # 0 shut .. 1 open (linear time)
var _dir := PackedFloat32Array()     # +1 opening, -1 closing, 0 still
var _dur := PackedFloat32Array()     # seconds for the swing under way
var _stand := PackedVector3Array()   # body space
var _entry := PackedVector3Array()
var _seat := PackedVector3Array()
var _hinge := PackedVector3Array()
var _face := PackedVector3Array()    # stand -> entry, level unit vector, body space


## Called by CarModel.body(): `nodes` are the door mesh instances in CarModel.doors_of(st) order.
func setup(st: String, fr: float, nodes: Array) -> void:
	style = st
	front = fr
	var doors: Array = CarModel.doors_of(st)
	for i in mini(doors.size(), nodes.size()):
		var d: Dictionary = doors[i]
		var lr := float(d.lr)
		_names.append(String(d.name))
		_leaf.append(_index(String(d.leaf_of)) if d.has("leaf_of") else -1)
		if not d.has("leaf_of"):
			_sides.append(String(d.name))
		_nodes.append(nodes[i])
		# opening swings the back edge outwards: about +Y that is -lr whatever way the nose points
		# (a leaf hinged at its back edge turns the other way)
		_ang.append(-lr * float(d.max) * (-1.0 if d.get("back_hinge", false) else 1.0))
		_t.append(0.0)
		_dir.append(0.0)
		_dur.append(DURATION)
		var stand := CarModel.door_stand(st, i, fr)
		var entry := CarModel.door_entry(st, i, fr)
		_stand.append(stand)
		_entry.append(entry)
		_seat.append(CarModel.seat_point(st, lr, fr, bool(d.rear)))
		_hinge.append(CarModel.door_hinge(st, i, fr))
		var f := entry - stand
		f.y = 0.0
		_face.append(f.normalized() if f.length_squared() > 0.0001 else Vector3(-signf(lr * fr), 0.0, 0.0))
	set_process(false)


## A side's door index in CarModel.doors_of(style), or -1.
static func index_of(st: String, side: String) -> int:
	var doors: Array = CarModel.doors_of(st)
	for i in doors.size():
		if String(doors[i].name) == side:
			return i
	return -1


## The stand point (see door_world_point) in the car's own space, for code that works in car space before the
## car with the doors exists (car_entry.gd's WALK_TO path). Unknown side: the first door's. front as body().
static func stand_local(st: String, side: String, fr := 1.0) -> Vector3:
	return CarModel.door_stand(st, maxi(index_of(st, side), 0), fr)


## The entry point (see entry_world_point) in the car's own space.
static func entry_local(st: String, side: String, fr := 1.0) -> Vector3:
	return CarModel.door_entry(st, maxi(index_of(st, side), 0), fr)


## The seat (see seat_world_point) in the car's own space.
static func seat_local(st: String, side: String, fr := 1.0) -> Vector3:
	var doors: Array = CarModel.doors_of(st)
	var d: Dictionary = doors[maxi(index_of(st, side), 0)]
	return CarModel.seat_point(st, float(d.lr), fr, bool(d.rear))


## The doors of a car, a body root or a shell (looks one level down too); null if it has none.
static func of(n: Node) -> CarDoors:
	if n == null:
		return null
	if n is CarDoors:
		return n
	var d := n.get_node_or_null("CarDoors")
	if d is CarDoors:
		return d
	for c in n.get_children():
		d = c.get_node_or_null("CarDoors")
		if d is CarDoors:
			return d
	return null


## car_entry.gd's side sign (-1 the driver's side, +1 the passenger side) as a side name.
static func side_name(sign: float, rear := false) -> String:
	if sign < 0.0:
		return "rear_driver" if rear else "driver"
	return "rear_passenger" if rear else "passenger"


func sides() -> PackedStringArray:
	return _sides


func has_door(side: String) -> bool:
	return _index(side) >= 0


func door_node(side: String) -> Node3D:
	var i := _index(side)
	return _nodes[i] if i >= 0 else null


## Start opening (secs for a whole swing; a part swing takes its share). Already fully open: true, no signal.
func open(side: String, secs := DURATION) -> bool:
	return _go(_index(side), 1.0, secs)


## Start closing. Already shut: true, no signal (check is_closed() before waiting for door_closed).
func close(side: String, secs := DURATION) -> bool:
	return _go(_index(side), -1.0, secs)


func toggle(side: String, secs := DURATION) -> bool:
	return open(side, secs) if not is_open(side) else close(side, secs)


## Open or opening.
func is_open(side: String) -> bool:
	var i := _index(side)
	if i < 0:
		return false
	return _dir[i] > 0.0 or (_dir[i] == 0.0 and _t[i] > 0.0)


func is_fully_open(side: String) -> bool:
	var i := _index(side)
	return i >= 0 and _t[i] >= 1.0


func is_closed(side: String) -> bool:
	var i := _index(side)
	return i < 0 or (_t[i] <= 0.0 and _dir[i] == 0.0)


func is_moving(side: String) -> bool:
	var i := _index(side)
	return i >= 0 and _dir[i] != 0.0


## How far open, 0..1 along the eased swing.
func openness(side: String) -> float:
	var i := _index(side)
	return _ease(_t[i]) if i >= 0 else 0.0


func set_open_now(side: String, on: bool) -> void:
	var i := _index(side)
	if i < 0:
		return
	_t[i] = 1.0 if on else 0.0
	_dir[i] = 0.0
	_apply(i)


func close_all(now := false) -> void:
	for i in _t.size():
		if _leaf[i] >= 0:
			continue      # follows its door
		if now:
			_t[i] = 0.0
			_dir[i] = 0.0
			_apply(i)
		else:
			_go(i, -1.0, DURATION)


func door_world_point(side: String) -> Vector3:
	return _world(_stand, side)


## On the ground in the doorway, 0.55 m outboard of the seat's hips: where car_get_in starts and car_get_out
## ends (docs/CHARACTERS.md). Inside the door's swing, so only stand here while the door is open.
func entry_world_point(side: String) -> Vector3:
	return _world(_entry, side)


func seat_world_point(side: String) -> Vector3:
	return _world(_seat, side)


func hinge_world_point(side: String) -> Vector3:
	return _world(_hinge, side)


## The way a figure at door_world_point faces to get in: towards the entry point in the doorway (level).
func door_world_facing(side: String) -> Vector3:
	var i := maxi(_index(side), 0)
	var r := get_parent() as Node3D
	if _face.is_empty():
		return Vector3.FORWARD
	var f := _face[i]
	if r != null and r.is_inside_tree():
		f = r.global_transform.basis * f
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.000001 else Vector3.FORWARD


func _world(arr: PackedVector3Array, side: String) -> Vector3:
	if arr.is_empty():
		return Vector3.ZERO
	var i := maxi(_index(side), 0)
	var r := get_parent() as Node3D
	if r == null or not r.is_inside_tree():
		return arr[i]
	return r.global_transform * arr[i]


func _index(side: String) -> int:
	for i in _names.size():
		if _names[i] == side:
			return i
	return -1


func _go(i: int, dir: float, secs: float) -> bool:
	if i < 0:
		return false
	if (dir > 0.0 and _t[i] >= 1.0) or (dir < 0.0 and _t[i] <= 0.0):
		_dir[i] = 0.0
		return true
	_dir[i] = dir
	_dur[i] = maxf(secs, 0.01)
	set_process(true)
	return true


func _process(dt: float) -> void:
	var busy := false
	for i in _t.size():
		var dr := _dir[i]
		if dr == 0.0:
			continue
		var t := clampf(_t[i] + dr * dt / _dur[i], 0.0, 1.0)
		_t[i] = t
		_apply(i)
		if (dr > 0.0 and t >= 1.0) or (dr < 0.0 and t <= 0.0):
			_dir[i] = 0.0
			if _leaf[i] >= 0:
				continue
			if dr > 0.0:
				door_opened.emit(_names[i])
			else:
				door_closed.emit(_names[i])
		else:
			busy = true
	if not busy:
		set_process(false)


static func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


func _apply(i: int) -> void:
	var n := _nodes[i]
	if is_instance_valid(n):
		n.rotation = Vector3(0.0, _ang[i] * _ease(_t[i]), 0.0)
	for k in _leaf.size():
		if _leaf[k] == i:
			_t[k] = _t[i]
			_apply(k)
