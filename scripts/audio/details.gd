extends Node
## Small sounds of the car itself (plan section 14.2): handbrake, gear stick, seat belt, bumps, expansion joints and
## stones under the arches. Made and driven by audio_manager.gd; it only watches vehicle_audio.gd's vehicle.
## Which files and how loud: place_table.gd DETAILS.

const Table = preload("res://scripts/audio/place_table.gd")

const JOLT := 1.1              # m/s of up or down in one physics step that is felt as a bump
const JOINT_GAP := 24.0        # m of road between two joints

var mgr: Node = null
var places: Node = null
var counts := {}               # tests: sound -> times played
var _car: Node3D = null
var _belt := -1.0
var _brake := false
var _have := false
var _vy := 0.0
var _bump_wait := 0.0
var _joint_at := 0.0
var _stone := 0.4
var _rng := RandomNumberGenerator.new()


func setup(manager: Node, p: Node) -> void:
	mgr = manager
	places = p
	name = "CarDetails"
	_rng.randomize()
	var en = mgr.vehicle_audio.engine
	if en != null and en.has_signal("gear_changed"):
		en.gear_changed.connect(_on_gear)


func say(n: String, extra := 0.0, pitch := 1.0) -> void:
	if _car == null:
		return
	if not mgr.vehicle_audio.contact.stand_in(n, extra): mgr.play_at(places.pick_file(n), _car.global_position, float(Table.DETAILS[n].db) + 6.0 + extra, pitch * _rng.randf_range(0.96, 1.04))
	counts[n] = int(counts.get(n, 0)) + 1


func update(dt: float) -> void:
	var va: Node = mgr.vehicle_audio
	var v: Node3D = va.vehicle if not va.is_boat else null
	if v != _car:
		_car = v
		_belt = 1.2 if v != null else -1.0
		_have = false
		_brake = v != null and v.get("handbrake") == true
	if _car == null or not is_instance_valid(_car):
		_car = null
		return
	if _belt > 0.0:
		_belt -= dt
		if _belt <= 0.0:
			say("belt_click")
	var lv: Vector3 = _car.get("linear_velocity")
	var spd := lv.length()
	var hb: bool = _car.get("handbrake") == true
	if hb != _brake:
		_brake = hb
		if spd < 3.0:                        # at speed the tyres are all that is heard
			say("handbrake_on" if hb else "handbrake_off")
	# bumps: the car thrown up or down, but not a crash (vehicle_audio.gd has those)
	_bump_wait = maxf(0.0, _bump_wait - dt)
	if _have and _bump_wait <= 0.0 and spd > 2.0 and spd < 90.0:
		var j := absf(lv.y - _vy) - 9.81 * dt
		if j > JOLT and j < 6.0:
			_bump_wait = 0.22
			say("bump", lerpf(-12.0, 0.0, clampf((j - JOLT) / 2.5, 0.0, 1.0)))
	_vy = lv.y
	_have = true
	# joints: the motorway's slabs and the decks of high bridges
	if spd > 10.0 and (places.place == "motorway" or (places.place == "river" and _car.global_position.y > 6.0)):
		_joint_at += spd * dt
		if _joint_at >= JOINT_GAP:
			_joint_at -= JOINT_GAP
			say("joint", lerpf(-7.0, -1.0, clampf(spd / 35.0, 0.0, 1.0)), lerpf(0.95, 1.12, clampf(spd / 40.0, 0.0, 1.0)))
	# stones
	if spd > 3.0 and va.surface in ["gravel", "dirt", "track"]:
		_stone -= dt * clampf(spd / 8.0, 0.4, 3.0)
		if _stone <= 0.0:
			_stone = _rng.randf_range(0.12, 0.9)
			say("stone_ping", _rng.randf_range(-10.0, 0.0), _rng.randf_range(0.8, 1.25))


func _on_gear(_g: int) -> void:
	if _car != null:
		say("gear_stick")
