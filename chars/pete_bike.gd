extends Node3D
## Petal Pete's bicycle (2.8.0): pete_bike.glb with wheels, pedals and handlebars that turn. Like a figure it faces its local -Z
## and stands on the ground at its origin, which is under the rider.
##   stand_by(fig, floor)   it stands on its stand at the figure's right hand and goes where he goes. director.gd does this for
##                          the cast's "pete". floor (optional): func(x, z) -> height of the ground, so that both wheels touch it
##   mount(fig)             he sits on it and rides: from now on move and turn the BICYCLE. His feet follow the pedals; standing
##                          still he stops pedalling. dismount() puts him beside it again
##   wave(on)               he rides with one hand and waves
##   steer                  how far the handlebars are turned (radians, + to the left); by itself they follow the turn it makes
##   ring()                 the bell
const FILE := "res://chars/pete_bike.glb"
const BELL := "res://assets/audio/pl_bike_bell.ogg"
const SQUEAK := "res://assets/audio/pete_squeak.wav"
const NEAR := 12.0                  # m: from here on the simple meshes
const FAR := 220.0
const WHEEL := 0.335                # m
const AXLES := Vector2(0.655, -0.50)  # of the front and the rear wheel, forward of the origin
const TUBE := Vector3(0.0, 0.951, -0.309)  # the head tube, as in the glb (z forward)
const TURN := 3.4                   # m for one turn of the pedals
const PEDAL_FROM := 0.35            # m/s: slower than this he lets it roll
const BESIDE := Vector3(0.68, 0.0, 0.05)
const LEAN := 0.05

var rider: Node3D = null
var steer := 0.0
var auto_steer := true
var _of: Node3D = null              # whose bicycle stands here
var _floor := Callable()
var _n := {}
var _roll := 0.0
var _last := Vector3.INF
var _last_yaw := 0.0
var _settled := Vector3.INF
var _speed := 0.0
var _body: Node3D
var _sound: AudioStreamPlayer3D
var _half := 0
var _waving := false


func _ready() -> void:
	process_priority = 1            # after the rider has moved: the pedals are where his feet are in this very frame
	_build()


func _build() -> void:
	if _body != null:
		return
	_body = (load(FILE) as PackedScene).instantiate()
	_body.rotation.y = PI
	add_child(_body)
	for k in ["wheel_f", "wheel_r", "crank", "pedal_l", "pedal_r", "steer", "stand"]:
		_n[k] = _body.find_child(k, true, false)
	for mi: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		var simple := str(mi.name).begins_with("L1_")
		mi.visibility_range_begin = NEAR if simple else 0.0
		mi.visibility_range_end = FAR if simple else NEAR
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if mi.name.contains("stand") or mi.name.contains("pedal"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sound = AudioStreamPlayer3D.new()
	_sound.unit_size = 4.0
	_sound.max_distance = 35.0
	_sound.volume_db = -16.0
	if ResourceLoader.exists(SQUEAK):
		_sound.stream = load(SQUEAK)
	add_child(_sound)


func stand_by(fig: Node3D, floor_at := Callable()) -> void:
	_build()
	_floor = floor_at
	_of = fig
	rider = null
	if get_parent() != null:
		get_parent().remove_child(self)
	fig.add_child(self)
	position = BESIDE
	rotation = Vector3(0.0, 0.12, LEAN)
	steer = 0.35
	auto_steer = false
	_last = Vector3.INF
	_settled = Vector3.INF
	(_n.stand as Node3D).visible = true


func mount(fig: Node3D) -> void:
	_build()
	var at := global_transform if is_inside_tree() else transform
	var home := fig.get_parent()
	if get_parent() == fig:
		at = fig.global_transform
		fig.remove_child(self)
		home.add_child(self)
	if home != null:
		home.remove_child(fig)
	add_child(fig)
	fig.transform = Transform3D()
	global_transform = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin)
	rider = fig
	_of = fig
	auto_steer = true
	steer = 0.0
	_last = Vector3.INF
	(_n.stand as Node3D).visible = false
	fig.set_motion(0.0, true, 0.0)
	fig.play_own("ride")
	_sit(1.0)


## Off again: he stands where the bicycle is, with it at his side.
func dismount() -> void:
	if rider == null:
		return
	var fig := rider
	var home := get_parent()
	var at := global_transform
	_sit(0.0)
	fig.play_own("")
	fig.own_speed = 1.0
	remove_child(fig)
	home.add_child(fig)
	fig.global_transform = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin)
	_waving = false
	stand_by(fig, _floor)


func wave(on: bool) -> void:
	_waving = on


func ring() -> void:
	if ResourceLoader.exists(BELL):
		var p := AudioStreamPlayer3D.new()
		p.stream = load(BELL)
		p.volume_db = -6.0
		p.unit_size = 8.0
		add_child(p)
		p.finished.connect(p.queue_free)
		p.play()


## The skirt lies close to the legs on the saddle (shape key "sit" of the dress).
func _sit(w: float) -> void:
	for mi: MeshInstance3D in rider.find_children("*", "MeshInstance3D", true, false):
		var i := mi.find_blend_shape_by_name("sit") if mi.mesh != null else -1
		if i >= 0 and mi.get_blend_shape_value(i) != w:
			mi.set_blend_shape_value(i, w)


func _process(delta: float) -> void:
	if _body == null or delta <= 0.0 or not is_visible_in_tree():
		return
	var here := global_position
	var yaw := global_rotation.y
	if _last == Vector3.INF or _last.distance_to(here) > 3.0:      # (put somewhere else)
		_last = here
		_last_yaw = yaw
	var way := (here - _last).dot(-global_basis.z)
	var turned := wrapf(yaw - _last_yaw, -PI, PI)
	_last = here
	_last_yaw = yaw
	_speed = lerpf(_speed, way / delta, 1.0 - exp(-8.0 * delta))
	_roll = fposmod(_roll + way / WHEEL, TAU)
	(_n.wheel_f as Node3D).rotation.x = _roll
	(_n.wheel_r as Node3D).rotation.x = _roll
	if auto_steer:
		var want := clampf(atan(turned / maxf(absf(way), 0.004) * (AXLES.x - AXLES.y)), -0.6, 0.6) if absf(way) > 0.0005 else steer
		steer = lerpf(steer, want, 1.0 - exp(-6.0 * delta))
	(_n.steer as Node3D).basis = Basis(Vector3(TUBE.x, TUBE.y, TUBE.z).normalized(), steer)
	if rider == null:
		_beside()
		return
	if not is_instance_valid(rider):
		rider = null
		return
	var clip := "ride_wave" if _waving else "ride"
	rider.own_speed = clampf(_speed / TURN, 0.0, 1.5) if _speed > PEDAL_FROM else 0.0
	rider.play_own(clip)
	_sit(1.0)
	var ap: AnimationPlayer = rider._ap
	if ap != null and ap.current_animation.begins_with("own/ride"):
		_pedal(TAU * ap.current_animation_position / maxf(ap.current_animation_length, 0.01))


## The crank at this angle (0: his left pedal on top), the pedals under his feet as finish.py has them, and a squeak in every half turn.
func _pedal(a: float) -> void:
	(_n.crank as Node3D).rotation.x = a
	(_n.pedal_l as Node3D).rotation.x = -a + _foot(a)
	(_n.pedal_r as Node3D).rotation.x = -a + _foot(a + PI)
	var h := int(fposmod(a + 0.9, TAU) / PI)
	if h != _half:
		_half = h
		if _sound.stream != null and _speed > PEDAL_FROM and _sound.is_inside_tree():
			_sound.pitch_scale = 1.0 if h == 0 else 0.84
			_sound.play()


static func _foot(a: float) -> float:
	return deg_to_rad(11.0 + 9.0 * cos(a - deg_to_rad(225.0)))


## At his side: on its stand, or rolling along while he walks. Both wheels on the ground.
func _beside() -> void:
	var moving := absf(_speed) > 0.2
	(_n.stand as Node3D).visible = not moving
	steer = lerpf(steer, 0.0 if moving else 0.35, 0.1)
	if not _floor.is_valid() or _of == null or not is_instance_valid(_of) or global_position.distance_to(_settled) < 0.01:
		return
	var b := _of.global_basis.orthonormalized() * Basis(Vector3.UP, rotation.y)
	var c := _of.global_transform * Vector3(BESIDE.x, 0.0, BESIDE.z)
	var f := c - b.z * AXLES.x
	var r := c - b.z * AXLES.y
	var hf: float = _floor.call(f.x, f.z)
	var hr: float = _floor.call(r.x, r.z)
	if absf(hf - c.y) > 0.6 or absf(hr - c.y) > 0.6:      # (a wall or a drop: level with him)
		hf = c.y
		hr = c.y
	rotation = Vector3(atan((hf - hr) / (AXLES.x - AXLES.y)), rotation.y, LEAN)
	position.y = lerpf(hr, hf, -AXLES.y / (AXLES.x - AXLES.y)) - _of.global_position.y
	_settled = global_position
