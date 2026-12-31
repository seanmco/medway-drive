extends Node
## The sound of rain and of wet roads. rain.gd makes this node while the game loads, calls setup(game) once, and then every frame:
##   set_rain(strength 0..1, wetness 0..1, speed m/s (0 on foot), inside_car 0..1 or bool, sheltered 0..1)
## sheltered: 0 open sky, about 0.5 under a bridge, 1 tunnel or indoors (silent; indoors, when the game is known, faint
## and dull instead). One last set_rain(0, 0, 0, false, 0) lets everything fade out and stops it; the node then sleeps.
## At most MAX_VOICES at once (LOW_VOICES on Low graphics), counted together with places.gd and ambience.gd when places.gd
## has other_voices: the rain writes there how many it needs, the places make room, and nothing here begins before there is.
## Files in assets/audio, all at -24 LUFS, the loops closing on themselves; a missing one is silence:
##   wx_rain_light, _normal, _heavy  outdoors, one taking over from the other at even power
##   wx_rain_roof, wx_rain_glass     from the driver's seat      wx_tyre_wet  own tyres, steady
##   wx_car_pass                     a car going by, loudest PASS_AT s in
## Rain and passing cars follow the "Ambience" slider and its ducking under speech, own tyres "SFX". Rain has two buses of
## its own beside "Ambience", not under it, because places.gd muffles that one in the driver's seat, and with it the roof.

const FILES := ["wx_rain_light", "wx_rain_normal", "wx_rain_heavy", "wx_rain_roof", "wx_rain_glass", "wx_tyre_wet"]
# ---------- how loud everything is: change it here (dB; -6 is about half as loud) ----------
const OUT_DB := Vector2(-11.0, -4.0)      # rain outdoors, faintest and heaviest
const ROOF_DB := Vector2(-14.0, -6.5)     # roof and glass together
const TYRE_DB := -4.0                     # at 30 m/s on a soaked road
const TYRE_IN_DB := -5.0                  # the same from inside
const PASS_DB := -2.0
const BRIDGE := 0.55                      # what is left of the rain under a bridge, 0..1
const CLOSED_CAR := 0.4                   # what is left of the rain outside, heard from the driver's seat
const INDOOR := 0.2                       # and inside a building
# ---------- the rest ----------
const PASS_AT := 3.29
const PASSES := 3                         # cars heard going by at once
const MAX_VOICES := 8                      # as in places.gd
const LOW_VOICES := 6
const OPEN_HZ := 20000.0
const SEAT_HZ := 1800.0                   # the rain outside through the closed car
const INDOOR_HZ := 700.0
const SILENT := 0.0016                    # -56 dB: below this a player is stopped
const BUS_OUT := "RainOut"
const BUS_IN := "RainIn"

var game: Node = null
var want := PackedFloat32Array([0, 0, 0, 0, 0, 0])      # linear volume of each loop: where it goes, where it is
var level := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var passed := 0                           # cars heard so far, and where in the recording the last one began (tests)
var pass_from := 0.0

var _p: Array[AudioStreamPlayer] = []
var _pass: Array[AudioStreamPlayer3D] = []
var _pass_car: Array = [null, null, null]
var _lp: AudioEffectLowPassFilter
var _hz := OPEN_HZ
var _hz_to := OPEN_HZ
var _pitch := 0.85
var _wet := 0.0
var _out := 1.0                           # how open it is to the sky, for passing cars
var _speed := 0.0
var _t := 0.0
var _look := 0.0
var _seen := {}                           # car -> [position, time, when it was last heard]
var _in := false
var _low := false                         # Low graphics: no glass, the roof alone
var _places: Node = null
var _shared := false                      # places.gd counts us in


func _ready() -> void:
	name = "RainSound"
	var o := _bus(BUS_OUT)
	_bus(BUS_IN)
	if AudioServer.get_bus_effect_count(o) == 0:
		var f := AudioEffectLowPassFilter.new()
		f.cutoff_hz = OPEN_HZ
		f.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(o, f)
		AudioServer.set_bus_effect_enabled(o, 0, false)
	_lp = AudioServer.get_bus_effect(o, 0)
	for i in FILES.size():
		var p := AudioStreamPlayer.new()
		p.stream = _file(FILES[i], true)
		p.bus = [BUS_OUT, BUS_OUT, BUS_OUT, BUS_IN, BUS_IN, "SFX"][i]
		add_child(p)
		_p.append(p)
	for i in PASSES:
		var p := AudioStreamPlayer3D.new()
		p.stream = _file("wx_car_pass", false)
		p.bus = BUS_OUT
		p.unit_size = 7.0
		p.max_distance = 110.0
		p.attenuation_filter_cutoff_hz = 20500.0
		add_child(p)
		_pass.append(p)
	set_process(false)


## The game, for cars going by and to know a house from a tunnel. Without it set_rain() alone does the rest.
func setup(g: Node) -> void:
	game = g


static func _bus(n: String) -> int:
	var i := AudioServer.get_bus_index(n)
	if i == -1:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, n)
		AudioServer.set_bus_send(i, "Master")
	return i


static func _file(n: String, loop: bool) -> AudioStream:
	var path := "res://assets/audio/%s.ogg" % n
	if not ResourceLoader.exists(path):
		return null
	var s: AudioStream = load(path)
	if s is AudioStreamOggVorbis:
		s = s.duplicate()
		s.loop = loop
	return s


## Strength -> light, normal, heavy: their squares always add up to 1.
static func mix(r: float) -> Vector3:
	var a := smoothstep(0.15, 0.5, r) * PI * 0.5
	var b := smoothstep(0.55, 0.9, r) * PI * 0.5
	return Vector3(cos(a), sin(a) * cos(b), sin(a) * sin(b))


func set_rain(strength: float, wetness: float, speed: float, inside_car, sheltered: float) -> void:
	var r := clampf(strength, 0.0, 1.0)
	var car := clampf(float(inside_car), 0.0, 1.0)
	var s := clampf(sheltered, 0.0, 1.0)
	_wet = clampf(wetness, 0.0, 1.0)
	_speed = maxf(speed, 0.0)
	# open sky 1, under a bridge BRIDGE, tunnel 0
	_out = INDOOR if _in else (lerpf(1.0, BRIDGE, s * 2.0) if s < 0.5 else lerpf(BRIDGE, 0.0, s * 2.0 - 1.0))
	var there := smoothstep(0.0, 0.1, r)                  # the first drops come in from nothing
	var out := there * db_to_linear(lerpf(OUT_DB.x, OUT_DB.y, r)) * _out * lerpf(1.0, CLOSED_CAR, car)
	var m := mix(r)
	want[0] = m.x * out
	want[1] = m.y * out
	want[2] = m.z * out
	# nothing drums on a roof that is under another; the glass joins in as it gets heavier
	var drum := there * db_to_linear(lerpf(ROOF_DB.x, ROOF_DB.y, r)) * sqrt(car) * clampf(1.0 - s * 2.0, 0.0, 1.0)
	var g := 0.0 if _low else lerpf(0.1, 0.45, r) * PI * 0.5
	want[3] = drum * cos(g)
	want[4] = drum * sin(g)
	# a road in a tunnel is dry
	want[5] = _wet * pow(clampf(_speed / 30.0, 0.0, 1.2), 1.2) * db_to_linear(TYRE_DB + TYRE_IN_DB * car) * clampf(2.0 - 2.0 * s, 0.0, 1.0)
	_pitch = clampf(0.82 + _speed / 110.0, 0.8, 1.25)
	# dull behind walls, by pitch and not by hertz
	var hz := INDOOR_HZ if _in else exp(lerpf(log(OPEN_HZ), log(2500.0), clampf(s * 2.0, 0.0, 1.0)))
	_hz_to = minf(hz, exp(lerpf(log(OPEN_HZ), log(SEAT_HZ), car)))
	if not is_processing() and (r > 0.0 or _wet > 0.0):
		set_process(true)


func _process(dt: float) -> void:
	_t += dt
	var a := AudioServer.get_bus_index("Ambience")
	if a != -1:
		for n in [BUS_OUT, BUS_IN]:
			var b := AudioServer.get_bus_index(n)
			AudioServer.set_bus_volume_db(b, AudioServer.get_bus_volume_db(a))
			AudioServer.set_bus_mute(b, AudioServer.is_bus_mute(a))
	if _hz != _hz_to:
		_hz = exp(move_toward(log(_hz), log(_hz_to), dt * 6.0))
		if absf(_hz - _hz_to) < 1.0:
			_hz = _hz_to
		_lp.cutoff_hz = _hz
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(BUS_OUT), 0, _hz < OPEN_HZ - 1.0)
	_find_places()
	var busy := false
	var started := false                 # one loop a frame at most: opening a file takes some milliseconds
	for i in _p.size():
		var p := _p[i]
		level[i] += (want[i] - level[i]) * (1.0 - exp(-dt * (4.0 if i >= 3 else 3.0)))
		if level[i] < SILENT and want[i] < SILENT or p.stream == null:
			level[i] = minf(level[i], want[i])
			if p.playing:
				p.stop()
			continue
		busy = true
		if i == 5:
			p.pitch_scale = lerpf(p.pitch_scale, _pitch, minf(1.0, dt * 4.0))
			p.volume_db = linear_to_db(level[i])
		else:
			# each breathes and drifts at its own pace, so that two loops never line up the same way twice
			p.pitch_scale = 1.0 + 0.015 * sin(_t * (0.037 + 0.011 * i) + i * 2.0)
			p.volume_db = linear_to_db(level[i] * (0.94 + 0.06 * sin(_t * (0.11 + 0.03 * i) + i)))
		if not p.playing:
			if started or not _room():
				level[i] = 0.0            # waits in silence, so that it still comes in softly
				continue
			started = true
			p.play(randf() * p.stream.get_length() * 0.95)
	_look -= dt
	if _look <= 0.0:
		_look = 0.15
		_cars()
	for i in PASSES:
		if _pass[i].playing:
			busy = true
			if is_instance_valid(_pass_car[i]) and _pass_car[i].is_inside_tree():
				_pass[i].global_position = _pass_car[i].global_position
	_tell()
	if not busy and _wet <= 0.0:
		_seen.clear()
		set_process(false)


## How many sound now.
func voices() -> int:
	var n := 0
	for p in _p:
		n += int(p.playing)
	for p in _pass:
		n += int(p.playing)
	return n


## May one more begin?
func _room() -> bool:
	var n := voices()
	if _shared:
		n += int(_places.voices()) - int(_places.other_voices)
	return n < (LOW_VOICES if _low else MAX_VOICES)


func _find_places() -> void:
	if game == null:
		return
	var q = game.get("quality")
	_low = q is int and q == 0
	if _places == null or not is_instance_valid(_places):
		var au = game.get("audio")
		var pl = au.get("place_sounds") if au != null else null
		_places = pl if pl is Node else null
		_shared = _places != null and "other_voices" in _places


## Tell places.gd how many voices the rain has or is waiting for.
func _tell() -> void:
	if not _shared or not is_instance_valid(_places):
		return
	var n := 0
	for i in _p.size():
		n += int(_p[i].playing or (want[i] >= SILENT and _p[i].stream != null))
	for p in _pass:
		n += int(p.playing)
	_places.other_voices = n


## Cars about to go close by: each hiss starts so early that it is loudest beside the listener.
func _cars() -> void:
	if game == null:
		return
	var inn = game.get("interiors")
	_in = inn != null and inn.has_method("is_inside") and str(inn.is_inside()) != ""
	var tr = game.get("traffic")
	var cam := get_viewport().get_camera_3d()
	if tr == null or cam == null or _wet < 0.15 or _in or _out < 0.3 or _pass[0].stream == null:
		return
	var at := cam.global_position
	var me: Array = _seen.get(0, [at, _t, 0.0])
	var gap := _t - float(me[1])
	var mine: Vector3 = (at - me[0]) / gap if gap > 0.01 else Vector3.ZERO
	_seen[0] = [at, _t, 0.0]
	if mine.length() > 90.0:
		return                            # the camera jumped
	for c in tr.cars:
		if c == null or not is_instance_valid(c) or not c.visible:
			continue
		var pos: Vector3 = c.global_position
		if pos.distance_squared_to(at) > 14400.0:
			continue
		var id: int = c.get_instance_id()
		if not _seen.has(id):
			_seen[id] = [pos, _t, -99.0]
			continue
		var e: Array = _seen[id]
		var dt := _t - float(e[1])
		var own: Vector3 = (pos - e[0]) / maxf(dt, 0.01)
		e[0] = pos
		e[1] = _t
		if dt < 0.05 or dt > 0.6 or own.length() < 4.0 or own.length() > 80.0 or _t - float(e[2]) < 12.0:
			continue
		var v := own - mine
		var spd := v.length()
		if spd < 7.0:
			continue
		var rel := pos - at
		var k := clampf(spd / 14.0, 0.75, 1.3)          # a faster one goes by more quickly
		var when := -rel.dot(v) / (spd * spd)
		if when < 0.3 or when > PASS_AT / k or (rel + v * when).length() > 14.0:
			continue
		for i in PASSES:
			if _pass[i].playing or not _room():
				continue
			_pass_car[i] = c
			_pass[i].global_position = pos
			_pass[i].pitch_scale = k
			_pass[i].volume_db = PASS_DB + linear_to_db(_wet * clampf(own.length() / 22.0, 0.35, 1.0))
			pass_from = PASS_AT - when * k
			_pass[i].play(pass_from)
			e[2] = _t
			passed += 1
			break
	if _seen.size() > 120:
		_seen.clear()


## Silence at once (loading, back to the menu).
func quiet() -> void:
	want.fill(0.0)
	level.fill(0.0)
	_wet = 0.0
	for p in _p:
		p.stop()
	for p in _pass:
		p.stop()
	_tell()
	set_process(false)
