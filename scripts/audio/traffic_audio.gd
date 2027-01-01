extends Node
## Positional sound for other vehicles (2.0.0, owner request 7): traffic engines, police sirens with doppler,
## and the police radio while the player is wanted.
## - A fixed pool of MAX_VOICES engine voices goes to the nearest moving traffic cars within CULL_DIST, re-picked
##   every PICK_EVERY s (a car keeps its voice while it stays in the nearest set, so nothing restarts). Each voice
##   plays the style's mid-rpm engine loop pitched by a stateless gear model and by doppler.
## - At most MAX_SIRENS sirens, on the nearest chasing police units within SIREN_DIST, while police.sirens.
## - Doppler is computed here (positions are moved by code, so the engine's own doppler tracking is not used):
##   f' = f (c + v_listener) / (c + v_source), along the line between them.
## Owned by AudioManager. Every player is made in setup(); update() allocates nothing (top-K selection into
## preallocated packed arrays).

const Synth = preload("res://scripts/audio/synth.gd")
const EngineSound = preload("res://scripts/audio/engine_sound.gd")
const EngineTable = preload("res://scripts/audio/engine_table.gd")

const Spec = preload("res://scripts/vehicle_spec.gd")

const ROAD_LEVEL := 0.3           # rms the recorded traffic loops are brought to: that of the computer-made ones
const MAX_VOICES := 8
const CULL_DIST := 70.0
const PICK_EVERY := 0.2
const MAX_SIRENS := 3
const SIREN_DIST := 260.0
const SOUND_C := 343.0
const RADIO_GAP := Vector2(5.0, 11.0)   # s between police radio bursts
const RADIO_SOUNDS := ["police_radio_0", "police_radio_1", "police_radio_2", "police_radio_3"]

var mgr: Node = null
var traffic: Node = null          # Traffic (reads .cars: Array[TrafficCar])
var police: Node = null           # Police (reads .units [{"car", "state"}], .sirens)
var wanted: Node = null           # Wanted (reads .level)
var voices: Array[AudioStreamPlayer3D] = []
var voice_car: Array = []          # Node3D or null, per voice
var voice_prev := PackedVector3Array()
var voice_loop_rpm := PackedFloat32Array()
var voice_prof: Array = []        # engine profile Dictionary per voice (cached when the voice is taken)
var voice_top := PackedFloat32Array()
var voice_db := PackedFloat32Array()
var road := {}                    # style -> [loop, {idle, red}, its own revs, dB]: the styles with a recorded engine (2.9)
var sirens: Array[AudioStreamPlayer3D] = []
var siren_car: Array = []
var siren_prev := PackedVector3Array()
var active_voices := 0             # tests
var radio_bursts := 0

var _pick_t := 0.0
var _best_d := PackedFloat32Array()
var _best_c: Array = []
var _radio_t := 6.0
var _rng := RandomNumberGenerator.new()


func setup(manager: Node) -> void:
	mgr = manager
	name = "TrafficAudio"
	_rng.seed = 4242
	for i in MAX_VOICES:
		var p := AudioStreamPlayer3D.new()
		p.bus = mgr.BUS_SFX
		p.unit_size = 5.0
		p.max_distance = CULL_DIST + 10.0
		p.attenuation_filter_cutoff_hz = 4000.0
		add_child(p)
		voices.append(p)
		voice_car.append(null)
		voice_prev.append(Vector3.ZERO)
		voice_loop_rpm.append(2800.0)
		voice_prof.append(Synth.PROFILES.petrol)
		voice_top.append(40.0)
		voice_db.append(0.0)
	for st in EngineTable.STYLES:
		var en: String = EngineTable.STYLES[st]
		if en == EngineTable.SYNTH: continue
		var w: AudioStreamWAV = load(EngineTable.road_file(en))
		var sp: Resource = Spec.for_style(st) if st != "bus" else null
		var own := {"idle": sp.idle_rpm, "red": sp.redline_rpm} if sp != null else {"idle": w.get_meta(&"idle"), "red": w.get_meta(&"red")}
		road[st] = [w, own, 960.0, linear_to_db(ROAD_LEVEL / float(w.get_meta(&"level")))]
	for i in MAX_SIRENS:
		var p := AudioStreamPlayer3D.new()
		p.bus = mgr.BUS_SFX
		p.unit_size = 30.0
		p.max_distance = SIREN_DIST + 40.0
		p.stream = mgr.stream("siren_twotone" if i % 2 == 0 else "siren_wail")
		add_child(p)
		sirens.append(p)
		siren_car.append(null)
		siren_prev.append(Vector3.ZERO)
	_best_d.resize(MAX_VOICES)
	_best_c.resize(MAX_VOICES)


static func doppler(src: Vector3, src_v: Vector3, lis: Vector3, lis_v: Vector3) -> float:
	var d := src - lis
	var l := d.length()
	if l < 0.5:
		return 1.0
	var dir := d / l
	var vs := src_v.dot(dir)       # + moving away
	var vl := lis_v.dot(dir)       # + moving towards the source
	return clampf((SOUND_C + vl) / maxf(SOUND_C + vs, 1.0), 0.5, 2.0)


func update(dt: float, lis: Vector3, lis_v: Vector3) -> void:
	_pick_t -= dt
	if _pick_t <= 0.0:
		_pick_t = PICK_EVERY
		_pick(lis)
		_pick_sirens(lis)
	var n := 0
	for i in MAX_VOICES:
		var c = voice_car[i]
		if c == null:
			continue
		if not is_instance_valid(c) or not c.is_inside_tree():
			_free_voice(i)
			continue
		var pos: Vector3 = c.global_position
		var vel := (pos - voice_prev[i]) / maxf(dt, 0.001)
		voice_prev[i] = pos
		var spd := vel.length()
		if spd > 80.0:
			vel = Vector3.ZERO     # a teleport, not a speed
			spd = 0.0
		var p := voices[i]
		p.global_position = pos
		var rpm := EngineSound.rpm_for_speed(voice_prof[i], spd, voice_top[i], 0.6)
		p.pitch_scale = clampf(rpm / voice_loop_rpm[i] * doppler(pos, vel, lis, lis_v), 0.3, 3.0 if voice_loop_rpm[i] != 960.0 else 12.0)
		p.volume_db = voice_db[i] - 6.0 + 6.0 * clampf(spd / 20.0, 0.0, 1.0)
		n += 1
	active_voices = n
	for i in MAX_SIRENS:
		var c = siren_car[i]
		if c == null:
			continue
		if not is_instance_valid(c) or not c.is_inside_tree():
			_free_siren(i)
			continue
		var pos: Vector3 = c.global_position
		var vel := (pos - siren_prev[i]) / maxf(dt, 0.001)
		siren_prev[i] = pos
		if vel.length() > 80.0:
			vel = Vector3.ZERO
		sirens[i].global_position = pos + Vector3(0, 1.6, 0)
		sirens[i].pitch_scale = doppler(pos, vel, lis, lis_v)
	# police radio while wanted
	var lvl := int(wanted.get("level")) if wanted != null and is_instance_valid(wanted) and wanted.get("level") != null else 0
	if lvl > 0:
		_radio_t -= dt
		if _radio_t <= 0.0:
			_radio_t = _rng.randf_range(RADIO_GAP.x, RADIO_GAP.y)
			radio_bursts += 1
			mgr.play_ui(RADIO_SOUNDS[radio_bursts % 4], -12.0)
	else:
		_radio_t = 3.0


## Nearest MAX_VOICES moving cars within CULL_DIST; cars already voiced keep their voice.
func _pick(lis: Vector3) -> void:
	for k in MAX_VOICES:
		_best_d[k] = INF
		_best_c[k] = null
	var cars = traffic.get("cars") if traffic != null and is_instance_valid(traffic) else null
	var lim := CULL_DIST * CULL_DIST
	if cars is Array:
		for c in cars:
			if c == null or not c.alive or not c.visible or not c.is_inside_tree():
				continue
			var d2: float = c.global_position.distance_squared_to(lis)
			if d2 > lim or d2 >= _best_d[MAX_VOICES - 1]:
				continue
			# insertion into the sorted top-K
			var j := MAX_VOICES - 1
			while j > 0 and _best_d[j - 1] > d2:
				_best_d[j] = _best_d[j - 1]
				_best_c[j] = _best_c[j - 1]
				j -= 1
			_best_d[j] = d2
			_best_c[j] = c
	# drop voices whose car left the set
	for i in MAX_VOICES:
		if voice_car[i] != null and not _best_c.has(voice_car[i]):
			_free_voice(i)
	# give free voices to new cars
	for k in MAX_VOICES:
		var c = _best_c[k]
		if c == null or voice_car.has(c):
			continue
		for i in MAX_VOICES:
			if voice_car[i] == null:
				_take_voice(i, c)
				break


func _take_voice(i: int, c: Node3D) -> void:
	var prof := Synth.profile_for(str(c.get("style")))
	var p := voices[i]
	p.stream = mgr.engine_streams(prof)[1]
	voice_loop_rpm[i] = float(Synth.PROFILES[prof].rpms[1])
	voice_prof[i] = Synth.PROFILES[prof]
	voice_db[i] = 0.0
	var own = road.get(str(c.get("style")))
	if own != null:
		p.stream = own[0]
		voice_prof[i] = own[1]
		voice_loop_rpm[i] = own[2]
		voice_db[i] = own[3]
	voice_top[i] = float(c.get("vmax")) if c.get("vmax") != null else 40.0
	voice_car[i] = c
	voice_prev[i] = c.global_position
	p.global_position = c.global_position
	p.play(_rng.randf() * 0.3)


func _free_voice(i: int) -> void:
	voice_car[i] = null
	voices[i].stop()


func _pick_sirens(lis: Vector3) -> void:
	var on: bool = police != null and is_instance_valid(police) and police.get("sirens") == true
	var units = police.get("units") if on else null
	# keep sirens on chasing units still in range; free the rest
	for i in MAX_SIRENS:
		var c = siren_car[i]
		if c == null:
			continue
		if not on or not is_instance_valid(c) or not _chasing(units, c) or c.global_position.distance_to(lis) > SIREN_DIST:
			_free_siren(i)
	if not on or not (units is Array):
		return
	for u in units:
		var c = u.get("car")
		if c == null or not is_instance_valid(c) or u.get("state") != "chase" or siren_car.has(c):
			continue
		if c.global_position.distance_to(lis) > SIREN_DIST:
			continue
		for i in MAX_SIRENS:
			if siren_car[i] == null:
				siren_car[i] = c
				siren_prev[i] = c.global_position
				sirens[i].global_position = c.global_position
				sirens[i].play(_rng.randf())
				break


func _chasing(units, c) -> bool:
	if not (units is Array):
		return false
	for u in units:
		if u.get("car") == c:
			return u.get("state") == "chase"
	return false


func _free_siren(i: int) -> void:
	siren_car[i] = null
	sirens[i].stop()


func active_sirens() -> int:
	var n := 0
	for c in siren_car:
		if c != null:
			n += 1
	return n
