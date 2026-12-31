extends Node
## The sounds of places (plan section 14): reads the list in place_table.gd and the map in data/sound_map.res, and
## plays what belongs where the player is, at this hour, with what is happening. Made and driven by audio_manager.gd.
##
## At most MAX_VOICES (8, on Low graphics 6) sound at once, the traffic hum and the marsh wind of ambience.gd among
## them: LOOP_MAX loops (beds all round, spots that stand somewhere) and single sounds in what is left. Whoever is
## loudest at the ear gets the voice; one that already plays counts as 30 % louder, so that nothing flickers. A loop
## that loses fades out, and only then may another begin; a single sound is never cut off. A clock that strikes and a
## train that comes hold the free voices for themselves. The list is gone through a few sounds a frame, once in about
## half a second, and levels are eased over about four seconds, so one place melts into the next. A loop at silence is
## stopped and costs nothing. Everything goes to the "Places" bus (its own slider).
##
## From outside, all optional:
##   rain: 0..1, storm: bool   nothing sets them yet; the rain and thunder sounds wait for weather
##   match_override: -1 follow the calendar (every third game day, 3 to 5 pm), 0 none, 1 on
##   school_override: -1 school every day but match days (the game has no days of the week), 0 none, 1 on
## In a tunnel, a subway or a covered car park the "SFX" and "Places" buses get an echo; in a car the town outside is
## quieter, and in its inside view muffled.

const Table = preload("res://scripts/audio/place_table.gd")
const PlaceMap = preload("res://scripts/audio/place_map.gd")
const Layers = preload("res://scripts/layers.gd")

const BUS := "Places"
const MAP_FILE := "res://data/sound_map.res"
const MAX_VOICES := 8             # with those of ambience.gd, everything together
const LOW_VOICES := 6             # on Low graphics
const LOOP_MAX := 5               # loops at once (Low: 4), so that single sounds always have room
const BASE_MAX := 4               # of these, all round: hum, marsh wind and beds
const N_BEDS := 4
const N_SPOTS := 2
const N_SHOTS := 5                # single sounds: 3 of the list; the others are for a clock or a train
const LIST_SHOTS := 3
const WAIT_MAX := 20.0            # s a clock or a train waits for a voice; the longest single sound is 18 s
const SHELTER := 0.6              # what comes through a car's closed windows
const CHUNK := 4                  # sounds of the list weighed in one frame; a whole look round takes about 35 frames
const EASE := 0.8                 # a second; a bed is nine tenths of the way after three
const BED_DB := 9.0               # set against footsteps and the older beds, by numbers
const SHOT_DB := 9.0
const CLOSE := 1.6                # how much nearer than `unit` still gets louder (1.6: 4 dB)
const SHOT_GAP := 1.6             # s between two single sounds, at least
const FAST := 9.0                 # m/s: above this the small near sounds are left out
const MATCH_DAYS := 3
## The two loops of ambience.gd were made to be the only ones, so they are set back while the places play: dB.
const OLD_BEDS := {"hum": -5.0, "marsh": -7.0}
const OPEN_HZ := 20000.0
const CAR_HZ := 1100.0            # inside view
const CHASE_HZ := 7000.0          # driving, seen from behind

var mgr: Node = null
var map: Resource = null
var rain := 0.0
var storm := false
var match_override := -1
var school_override := -1
var hour_override := -1.0         # tests
var on := true
var weights := PackedFloat32Array()   # kind index -> 0..1, what surrounds the listener
var place := "open"                   # the strongest kind
var tunnel := 0.0                     # 0..1, eased
var in_tunnel := false
var in_car_park := false
var indoors := false
var played := 0
var last_shot := ""
var log_to: Callable = Callable()     # tests: called with (kind, file, db, distance)

var _beds: Array[Dictionary] = []     # name, player, now, want, stream name
var _spots: Array[Dictionary] = []    # the same, and: stay (s left), over (its stay has run out)
var _loops: Array = []                # what asks for a loop this time round: [score, what, name, level, place, slot]
var other_voices := 0                 # sounding elsewhere: the rain (rain_sound.gd) writes it here
var _cap := MAX_VOICES
var _loop_cap := LOOP_MAX
var _road := 0.0                      # how big the roads are, how far the water, how open the marsh (ambience.gd's probes)
var _water := 0.0
var _marsh := 0.0
var _shelter := 1.0                   # SHELTER in a car, eased
var trains := 0                       # sent so far (tests)
var _shots: Array[AudioStreamPlayer3D] = []
var _shot_left := PackedFloat32Array()
var _due := {}                        # single sound -> seconds of being possible left
var _spot_due := {}
var _last_variant := {}
var _queue: Array = []                # [seconds left, name, position, seconds it has waited for a voice]
var hold := false                     # tests: stop looking round
var dry := false                      # tests: choose and log, but start no player (hours of sound in a minute choke the mixer)
var _step := 0                        # where the look round has got to
var _round := 0.0                     # s since it began
var _took := 0.5                      # s the last one took
var _fits: Array = []                 # what fits, of the beds, then of the single sounds
var _bed_names: Array = []
var _spot_names: Array = []
var _shot_names: Array = []
var _since_shot := 9.0
var _hour_was := -1
var _hf_was := -1.0
var _day := 0
var _strikes := 0
var _strike_t := 0.0
var _strike_first := false            # the first stroke waits until two voices are free
var _strike_name := ""
var _strike_pos := Vector3.ZERO
var _train_t := 45.0
var _bus_v := {}                      # bus -> its speed at the last look
var _speed := 0.0
var _lis := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _lp: Array[AudioEffectLowPassFilter] = []
var _lp_at: Array[Vector2i] = []      # bus, effect
var _rv: Array[AudioEffectReverb] = []
var _rv_at: Array[Vector2i] = []
var _hz := OPEN_HZ
var _ray: PhysicsRayQueryParameters3D = null


func setup(manager: Node) -> void:
	mgr = manager
	name = "Places"
	_rng.randomize()
	if ResourceLoader.exists(MAP_FILE):
		map = load(MAP_FILE)
		map.prepare()
	else:
		push_warning("no data/sound_map.res: the sounds of places stay silent (tools/sound_map_bake.gd makes it)")
	weights.resize(PlaceMap.KINDS.size())
	for i in N_BEDS:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		add_child(p)
		_beds.append({"name": "", "p": p, "now": 0.0, "want": 0.0, "on": false})
	for i in N_SPOTS:
		var p := _p3()
		_spots.append({"name": "", "p": p, "now": 0.0, "want": 0.0, "stay": 0.0, "over": false, "on": false})
	for i in N_SHOTS:
		var p := _p3()
		_shots.append(p)
		_shot_left.append(0.0)
	_effects()
	_bed_names = Table.BEDS.keys()
	_spot_names = Table.SPOTS.keys()
	for n in Table.SHOTS:
		if Table.SHOTS[n].has("gap"):
			_shot_names.append(n)
		_due[n] = -1.0
	for n in Table.SPOTS:
		_spot_due[n] = -1.0


func _p3() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = BUS
	p.attenuation_filter_cutoff_hz = 20500.0      # the files already sound as far off as they should
	p.max_db = 6.0
	add_child(p)
	return p


## Muffling on the town's buses and an echo on "SFX" and "Places". Both are switched off, and cost nothing, until
## they are needed.
func _effects() -> void:
	for b in [BUS, "Ambience"]:
		var i := AudioServer.get_bus_index(b)
		if i == -1:
			continue
		var at := _find(i, "PlaceMuffle")
		if at == -1:
			var f := AudioEffectLowPassFilter.new()
			f.resource_name = "PlaceMuffle"
			f.cutoff_hz = OPEN_HZ
			f.db = AudioEffectFilter.FILTER_12DB
			AudioServer.add_bus_effect(i, f)
			at = AudioServer.get_bus_effect_count(i) - 1
			AudioServer.set_bus_effect_enabled(i, at, false)
		_lp.append(AudioServer.get_bus_effect(i, at))
		_lp_at.append(Vector2i(i, at))
	for b in [BUS, "SFX"]:
		var i := AudioServer.get_bus_index(b)
		if i == -1:
			continue
		var at := _find(i, "PlaceEcho")
		if at == -1:
			var r := AudioEffectReverb.new()
			r.resource_name = "PlaceEcho"
			r.wet = 0.0
			r.dry = 1.0
			r.hipass = 0.12
			AudioServer.add_bus_effect(i, r)
			at = AudioServer.get_bus_effect_count(i) - 1
			AudioServer.set_bus_effect_enabled(i, at, false)
		_rv.append(AudioServer.get_bus_effect(i, at))
		_rv_at.append(Vector2i(i, at))


static func _find(bus: int, res_name: String) -> int:
	for k in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, k).resource_name == res_name:
			return k
	return -1


# ------------------------------------------------------------------ what is going on

func hour() -> float:
	if hour_override >= 0.0:
		return hour_override
	var dn = mgr.ambience.daynight if mgr != null and mgr.get("ambience") != null else null
	if dn != null and is_instance_valid(dn) and dn.get("hour") != null:
		return float(dn.get("hour"))
	return 13.0


func match_on() -> bool:
	if match_override >= 0:
		return match_override == 1
	return _day % MATCH_DAYS == 0


func school_on() -> bool:
	if school_override >= 0:
		return school_override == 1
	return not match_on()


func _wanted() -> bool:
	var w = mgr.game.get("wanted") if mgr != null and mgr.game != null else null
	return w != null and int(w.get("level")) > 0


## 0 outside the hours, 1 inside, a quarter of an hour of fade at each end. h is one span or a list of spans.
static func in_hours(h: Array, t: float) -> float:
	if h[0] is Array:
		var most := 0.0
		for one in h:
			most = maxf(most, in_hours(one, t))
		return most
	var span := fposmod(float(h[1]) - float(h[0]), 24.0)
	var x := fposmod(t - float(h[0]), 24.0)
	if x <= span:
		return clampf(minf(x, span - x) * 4.0 + 0.5, 0.0, 1.0)
	return clampf(0.5 - minf(x - span, 24.0 - x) * 4.0, 0.0, 1.0)


## How much a sound of the list belongs here and now, 0..1.
func fit(e: Dictionary) -> float:
	var v := 0.0
	var where: Dictionary = e["in"]
	if where.has("any"):
		v = float(where.any)
	else:
		for k in where:
			v += weights[_kind(k)] * float(where[k])
		v = minf(v, 1.0)
	if e.has("water"):              # full within a third of the reach, then less and less
		v *= clampf(1.5 * (1.0 - _water / float(e.water)), 0.0, 1.0)
	if e.has("tip"):                # gulls over a rubbish tip
		for t in Table.TIPS:
			v = maxf(v, 1.0 - Vector2(_lis.x, _lis.z).distance_to(t) / float(e.tip))
	if v <= 0.01:
		return 0.0
	if e.has("not") and _slot(_beds, e["not"]) >= 0:      # that bed has the same thing in it
		return 0.0
	if e.has("hush"):
		v *= 1.0 - float(e.hush) * _road
	if e.has("open"):
		v = minf(1.0, v * (1.0 + float(e.open) * _marsh))
	if e.has("h"):
		v *= in_hours(e.h, hour())
		if v <= 0.01:
			return 0.0
	match str(e.get("if", "")):
		"match": v *= 1.0 if match_on() else 0.0
		"school": v *= clampf(1.0 - rain * 4.0, 0.0, 1.0) if school_on() else 0.0
		"rain": v *= rain
		"rain_car": v *= rain if _driving() else 0.0
		"dry": v *= clampf(1.0 - rain * 4.0, 0.0, 1.0)
		"storm": v *= 1.0 if storm else 0.0
		"tunnel": v = tunnel * v
		"still": v *= clampf((FAST - _speed) / 3.0, 0.0, 1.0)
		"calm": v *= 0.0 if _wanted() else 1.0
		"high": v *= clampf((_lis.y - 12.0) / 6.0, 0.0, 1.0)
		"event": return 0.0
	if e.has("near"):
		var i: int = map.nearest(e.near[0], _lis.x, _lis.z, float(e.near[1]))
		if i < 0:
			return 0.0
		var d: float = (map.points[e.near[0]][i] as Vector2).distance_to(Vector2(_lis.x, _lis.z))
		v *= pow(1.0 - d / float(e.near[1]), 1.5)
	if str(e.get("if", "")) not in ["tunnel", "rain_car"]:      # walls between here and there
		v *= (1.0 - 0.85 * tunnel) * (0.12 if indoors else 1.0)
	return v


var _kinds := {}
func _kind(k: String) -> int:
	if _kinds.is_empty():
		for i in PlaceMap.KINDS.size():
			_kinds[PlaceMap.KINDS[i]] = i
	return _kinds[k]


func _driving() -> bool:
	return mgr != null and mgr.vehicle_audio != null and mgr.vehicle_audio.vehicle != null and not mgr.vehicle_audio.is_boat


## What the ground round the listener is: the cell he is in counts most, then rings of 45 m and 100 m.
func look_round(lis: Vector3) -> void:
	weights.fill(0.0)
	if map == null:
		return
	weights[map.cell(lis.x, lis.z)] += 0.4
	for k in 6:
		var a := TAU * k / 6.0
		var c := cos(a)
		var s := sin(a)
		weights[map.cell(lis.x + c * 45.0, lis.z + s * 45.0)] += 0.06
		weights[map.cell(lis.x + s * 100.0, lis.z + c * 100.0)] += 0.04
	var best := 0
	for i in weights.size():
		if weights[i] > weights[best]:
			best = i
	place = PlaceMap.KINDS[best]
	var am: Node = mgr.ambience if mgr != null else null
	if am != null:
		_road = clampf(float(am.road_probe.call(lis)), 0.0, 1.0) if am.road_probe.is_valid() else 0.0
		_water = float(am.water_probe.call(lis)) if am.water_probe.is_valid() else 0.0
		_marsh = clampf(float(am.marsh_probe.call(lis)), 0.0, 1.0) if am.marsh_probe.is_valid() else 0.0
	var low: bool = mgr != null and mgr.game != null and mgr.game.get("quality") is int and mgr.game.get("quality") == 0
	_cap = LOW_VOICES if low else MAX_VOICES
	_loop_cap = clampi(_cap - other_voices, 0, LOOP_MAX - (1 if low else 0))


func _look_up(lis: Vector3) -> void:
	in_tunnel = false
	in_car_park = false
	indoors = false
	var g: Node = mgr.game
	if g != null:
		var ins = g.get("interiors")
		if ins != null and ins.has_method("is_inside") and str(ins.is_inside()) != "":
			indoors = true
			return
	if map == null:
		return
	var tube: bool = map.in_tunnel(lis.x, lis.z)
	var deck: bool = PlaceMap.KINDS[map.cell(lis.x, lis.z)] == "car_park"
	if not tube and not deck:
		return
	# only with something overhead: the road over a tunnel is on the same spot of the map
	var over := _roof(lis)
	in_tunnel = tube and over
	in_car_park = deck and over


func _roof(lis: Vector3) -> bool:
	var vp := get_viewport() if is_inside_tree() else null
	var w := vp.find_world_3d() if vp != null else null
	if w == null or w.direct_space_state == null:
		return false
	if _ray == null:
		_ray = PhysicsRayQueryParameters3D.new()
		_ray.collision_mask = Layers.WORLD | Layers.TERRAIN
		_ray.hit_back_faces = true
	_ray.from = lis + Vector3(0, 0.3, 0)
	_ray.to = lis + Vector3(0, 14.0, 0)
	return not w.direct_space_state.intersect_ray(_ray).is_empty()


# ------------------------------------------------------------------ per frame

func update(dt: float, lis: Vector3) -> void:
	if map == null:
		return
	if dt <= 0.0:
		_set_back()      # ambience.gd has just set its levels all the same
		return
	_speed = lerpf(_speed, mgr.listener_v.length(), minf(1.0, dt * 2.0))
	_lis = lis
	_since_shot += dt
	for i in N_SHOTS:
		_shot_left[i] = maxf(0.0, _shot_left[i] - dt)
	_round += dt
	if on and not hold:
		_look()
	elif not on:
		for b in _beds:
			b.want = 0.0
		for b in _spots:
			b.want = 0.0
		if mgr.ambience != null:
			mgr.ambience.cut.fill(false)
	_shelter = move_toward(_shelter, SHELTER if _driving() else 1.0, dt * 0.8)
	_strike(dt)
	_run_queue(dt)
	var k := minf(1.0, dt * EASE)
	for b in _beds:
		_ease(b, k, dt)
	for s in _spots:
		if s.stay > 0.0 and s.on:
			s.stay -= dt
			if s.stay <= 0.0:
				s.over = true
				s.want = 0.0
		_ease(s, k, dt)
	tunnel = move_toward(tunnel, 1.0 if in_tunnel or in_car_park else 0.0, dt * 1.6)
	_space(dt)
	_set_back()


## The two loops of ambience.gd, straight after it has set this frame's levels.
func _set_back() -> void:
	var am: Node = mgr.ambience
	if not on or am == null:
		return
	var walls := -16.0 * (1.0 if indoors else tunnel)
	for n in OLD_BEDS:
		var p = am.get(n)
		if p != null and p.playing:
			p.volume_db += OLD_BEDS[n] + walls


## What a step sounds like, given what the ground is made of: mud on the marsh, shingle by the water, and every other
## step on a hard wet surface splashes.
func underfoot(surface: String, pos: Vector3) -> String:
	if map == null or indoors:
		return surface
	if rain > 0.35 and surface in ["pavement", "asphalt", "cobble"] and _rng.randf() < 0.5:
		return "puddle"
	if surface in ["grass", "gravel", "sand", "mud"]:
		var k: String = PlaceMap.KINDS[map.cell(pos.x, pos.z)]
		if k == "marsh" and surface != "gravel":
			return "mud"
		if k == "shore":
			return "shingle"
	return surface


## One small piece of the look round.
func _look() -> void:
	var i := _step
	_step += 1
	if i == 0:
		look_round(_lis)
		_look_up(_lis)
		_fits.clear()
		return
	if i == 1:
		_clock()
		_buses()
		_trains()
		return
	i -= 2
	if i * CHUNK < _bed_names.size():
		for k in range(i * CHUNK, mini((i + 1) * CHUNK, _bed_names.size())):
			var f := fit(Table.BEDS[_bed_names[k]])
			if f >= 0.04:
				_fits.append([_bed_names[k], f])
		if (i + 1) * CHUNK >= _bed_names.size():
			_weigh_beds()
			_fits.clear()
		return
	i -= ceili(float(_bed_names.size()) / CHUNK)
	if i < _spot_names.size():
		_weigh_spot(_spot_names[i])
		return
	i -= _spot_names.size()
	if i == 0:
		_choose_loops()
		return
	i -= 1
	for k in range(i * CHUNK, mini((i + 1) * CHUNK, _shot_names.size())):
		var f := fit(Table.SHOTS[_shot_names[k]])
		if f >= 0.08:
			_fits.append([_shot_names[k], f])
	if (i + 1) * CHUNK >= _shot_names.size():
		_pick_shot()
		_step = 0
		_took = minf(_round, 1.0)
		_round = 0.0


func _ease(b: Dictionary, k: float, dt: float) -> void:
	if b.name == "":
		return
	var p = b.p
	if not b.on:                    # chosen, but it waits in silence until there is a voice, and then comes in softly
		if b.want <= 0.0:
			b.name = ""
		elif may_loop():
			b.on = true
			b.now = 0.001
			p.volume_db = -60.0
			p.pitch_scale = _rng.randf_range(0.985, 1.015)
			if not dry:
				p.play(_rng.randf() * maxf(0.0, p.stream.get_length() - 0.1))
			_log("loop", "pl_" + b.name, linear_to_db(b.want), 0.0)
		return
	b.now = move_toward(b.now + (b.want - b.now) * k, b.want, dt * 0.003)
	if b.now < 0.002 and b.want <= 0.0:
		p.stop()
		b.on = false
		b.name = ""
		b.now = 0.0
		return
	var db := linear_to_db(maxf(b.now, 0.0001))
	if absf(p.volume_db - db) > 0.05:      # the mixer is only told of a change that could be heard
		p.volume_db = db


# ------------------------------------------------------------------ who gets a voice

func loops_on() -> int:
	var n: int = mgr.ambience.voices() if mgr != null and mgr.ambience != null else 0
	for b in _beds:
		n += int(b.on)
	for s in _spots:
		n += int(s.on)
	return n


## Everything that sounds now, the two loops of ambience.gd among it.
func voices() -> int:
	var n := loops_on() + other_voices
	for t in _shot_left:
		n += int(t > 0.0)
	return n


## May another loop begin (also asked by ambience.gd)?
func may_loop() -> bool:
	return loops_on() < _loop_cap and voices() < _cap - _held()


## Voices kept free: two for a clock, whose strokes ring into each other, one for a train.
func _held() -> int:
	return 2 if _strikes > 0 else (1 if not _queue.is_empty() else 0)


## The beds that fit, with the level each would have.
func _weigh_beds() -> void:
	_loops.clear()
	for x in _fits:
		var n: String = x[0]
		var e: Dictionary = Table.BEDS[n]
		var amp: float = x[1] * db_to_linear(float(e.db) + BED_DB)
		if str(e.get("if", "")) not in ["tunnel", "rain_car"]:
			amp *= _shelter
		_ask_for("bed", n, amp, amp, null, _slot(_beds, n))
	var am: Node = mgr.ambience
	if am != null:
		for i in 2:
			var amp: float = am.target[i] * db_to_linear(OLD_BEDS[["hum", "marsh"][i]])
			_ask_for("town", str(i), amp, amp, null, 0 if am.level[i] > 0.01 else -1)


## level: what the player is set to; ear: how loud that is where he stands.
func _ask_for(what: String, n: String, level: float, ear: float, at: Variant, slot: int) -> void:
	if ear >= (0.006 if slot >= 0 else 0.01):
		_loops.append([ear * (1.3 if slot >= 0 else 1.0), what, n, level, at, slot])


func _choose_loops() -> void:
	for b in _beds:
		b.want = 0.0
	for s in _spots:
		s.want = 0.0
	var town := [true, true]
	_loops.sort_custom(func(a, b): return a[0] > b[0])
	var all := 0
	var base := 0
	var spots := 0
	for x in _loops:
		if all >= _loop_cap:
			break
		var slot: int = x[5]
		if x[1] == "spot":
			if spots >= N_SPOTS:
				continue
			if slot < 0:
				slot = _slot(_spots, "")
				if slot < 0:
					continue
				_start_spot(slot, x[2], Table.SPOTS[x[2]], x[4])
			_spots[slot].want = x[3]
			spots += 1
		else:
			if base >= BASE_MAX:
				continue
			if x[1] == "town":
				town[int(x[2])] = false
			else:
				if slot < 0:
					slot = _slot(_beds, "")
					if slot < 0:
						continue            # all still fading: next time
					_beds[slot].name = x[2]
					_beds[slot].p.stream = mgr.stream("pl_" + x[2])
				_beds[slot].want = x[3]
			base += 1
		all += 1
	if mgr.ambience != null:
		mgr.ambience.cut.assign(town)


static func _slot(list: Array[Dictionary], n: String) -> int:
	for i in list.size():
		if list[i].name == n:
			return i
	return -1


## Does this spot want to be heard, and how loud would it be? Those that say nothing here fade out.
func _weigh_spot(n: String) -> void:
	var e: Dictionary = Table.SPOTS[n]
	var f := fit(e)
	var slot := _slot(_spots, n)
	var amp := f * db_to_linear(float(e.db) + BED_DB) * _shelter
	if e.has("at"):                     # there as long as he is near it
		var i: int = map.nearest(e.at, _lis.x, _lis.z, float(e.d[1])) if f > 0.05 else -1
		if i < 0:
			return
		var at := _on_map(map.points[e.at][i])
		if _far(at) < float(e.get("beyond", 0.0)):
			return
		if slot >= 0:
			# he has walked on to the next bar or mooring: let this one die away, then it starts afresh at the nearer one
			var stands: Vector3 = _spots[slot].p.global_position
			if Vector2(stands.x - at.x, stands.z - at.z).length() > 1.0 and _far(at) + 8.0 < _far(stands):
				return
			at = stands
		_ask_for("spot", n, amp, amp * _reach(e, at), at, slot)
		return
	if slot >= 0:                       # comes and goes
		var stands: Vector3 = _spots[slot].p.global_position
		if f >= 0.05 and not _spots[slot].over and _far(stands) <= float(e.d[1]) * 2.0:
			_ask_for("spot", n, amp, amp * _reach(e, stands), stands, slot)
		return
	if f < 0.15:
		return
	if _spot_due[n] < 0.0:
		_spot_due[n] = _rng.randf_range(4.0, float(e.gap[0]))
	_spot_due[n] -= _took * f
	if _spot_due[n] > 0.0:
		return
	_spot_due[n] = 5.0                  # asks again soon if louder ones have the voices now
	var at = _somewhere(e)
	if at != null:
		_ask_for("spot", n, amp, amp * _reach(e, at), at, -1)


## What is left of a spot's level at the ear (the player's own rule: unit / distance, at most 6 dB up).
func _reach(e: Dictionary, at: Vector3) -> float:
	return minf(2.0, float(e.unit) / maxf(at.distance_to(_lis), 1.0))


func _start_spot(slot: int, n: String, e: Dictionary, at: Vector3) -> void:
	var s: Dictionary = _spots[slot]
	s.name = n
	s.now = 0.0
	s.over = false
	s.stay = _rng.randf_range(e.stay[0], e.stay[1]) if e.has("stay") else 0.0
	if e.has("gap"):
		_spot_due[n] = _rng.randf_range(e.gap[0], e.gap[1])
	s.p.stream = mgr.stream("pl_" + n)
	s.p.unit_size = minf(float(e.unit), maxf(_far(at), 1.0) * CLOSE * 2.0)
	s.p.global_position = at


func _far(p: Vector3) -> float:
	return Vector2(p.x - _lis.x, p.z - _lis.z).length()


func _on_map(p: Vector2) -> Vector3:
	return Vector3(p.x, _lis.y, p.y)


## A spot at a fitting distance, on ground where such a sound belongs; null when there is none about.
func _somewhere(e: Dictionary) -> Variant:
	var kinds: Array = e.get("on", [])
	for attempt in 14:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(e.d[0], e.d[1])
		var p := Vector3(_lis.x + cos(a) * d, _lis.y + float(e.get("up", 0.0)), _lis.z + sin(a) * d)
		if kinds.is_empty() or PlaceMap.KINDS[map.cell(p.x, p.z)] in kinds:
			return p
	return null


# ------------------------------------------------------------------ single sounds

func _pick_shot() -> void:
	var best := ""
	var most := 0.0
	var level := 1.0
	for x in _fits:
		var n: String = x[0]
		var f: float = x[1]
		var e: Dictionary = Table.SHOTS[n]
		if _due[n] < 0.0:                    # the first one comes sooner, or a walk through a place hears none
			_due[n] = _rng.randf_range(0.1, 0.8) * float(e.gap[0])
		_due[n] -= _took * (0.35 + 0.65 * f)
		if _due[n] > 0.0 or n == last_shot:
			continue
		var ear: float = f * db_to_linear(float(e.db)) * (1.0 - 0.1 * _due[n])      # the loudest first, but none waits for ever
		if ear > most:
			most = ear
			best = n
			level = f
	if best == "" or _since_shot < SHOT_GAP or not _free_for_list():
		return
	var e: Dictionary = Table.SHOTS[best]
	var at = null
	if e.has("at"):
		var i: int = map.nearest(e.at, _lis.x, _lis.z, float(e.d[1]))
		if i >= 0:
			at = _on_map(map.points[e.at][i])
			at.y += float(e.get("up", 0.0))
	else:
		at = _somewhere(e)
	_due[best] = _rng.randf_range(e.gap[0], e.gap[1])
	if at != null:
		play(best, at, level)


## Is there a voice for an ordinary single sound?
func _free_for_list() -> bool:
	var n := 0
	for t in _shot_left:
		n += int(t > 0.0)
	return n < LIST_SHOTS and voices() < _cap - _held()


func _free_shot() -> int:
	for i in N_SHOTS:
		if _shot_left[i] <= 0.0:
			return i
	return -1


## Play one of the single sounds at a place now. Returns false when there is no voice for it. sure: it may take one of
## the voices held for clocks and trains.
func play(n: String, at: Vector3, level := 1.0, sure := false) -> bool:
	if voices() >= _cap or (not sure and not _free_for_list()):
		return false
	var slot := _free_shot()
	if slot < 0:
		return false
	var e: Dictionary = Table.SHOTS[n]
	var file := pick_file(n)
	var s: AudioStream = mgr.stream(file)
	if s == null:
		return false
	var p := _shots[slot]
	p.stream = s
	p.pitch_scale = _rng.randf_range(0.96, 1.04) if not n.begins_with("bell") and n != "station_chime" and n != "crossing" else 1.0
	var d := at.distance_to(_lis)
	# with no `unit`, `db` is what he hears; right beside the source it is never more than 4 dB over the list
	p.unit_size = minf(float(e.unit), maxf(d, 1.0) * CLOSE) if e.has("unit") else maxf(d, 1.0)
	p.volume_db = float(e.db) + SHOT_DB + linear_to_db(clampf(level, 0.25, 1.0)) + _rng.randf_range(-2.0, 1.0) \
			+ linear_to_db(0.4 if indoors else _shelter)
	p.global_position = at
	if not dry:
		p.play()
	_shot_left[slot] = s.get_length() / p.pitch_scale
	_since_shot = 0.0
	last_shot = n
	played += 1
	_log("shot", file, p.volume_db - 20.0 * log(maxf(d, 1.0) / p.unit_size) / log(10.0), d)
	return true


## The next file of a sound, never the one it had last.
func pick_file(n: String) -> String:
	var e: Dictionary = Table.SHOTS[n] if Table.SHOTS.has(n) else Table.DETAILS[n]
	var c := int(e.get("n", 1))
	if c == 1:
		return "pl_" + n
	var last := int(_last_variant.get(n, -1))
	var v := _rng.randi() % c
	if v == last:
		v = (v + 1 + _rng.randi() % (c - 1)) % c
	_last_variant[n] = v
	return "pl_%s_%d" % [n, v]


# ------------------------------------------------------------------ things that happen at a time

func _clock() -> void:
	var t := hour()
	var h := int(t)
	if _hour_was >= 0 and h != _hour_was:
		if h < _hour_was:
			_day += 1
		if h == (_hour_was + 1) % 24:          # not after a jump of the clock
			_hour_strikes(h)
	_hour_was = h
	for bell in [8.75, 15.25]:
		if _hf_was >= 0.0 and _hf_was < bell and t >= bell and t - bell < 0.3 and school_on():
			var i: int = map.nearest("school", _lis.x, _lis.z, float(Table.SHOTS.school_bell.d[1]))
			if i >= 0:
				_queue.append([0.0, "school_bell", _on_map(map.points.school[i]), 0.0])
	_hf_was = t


func _hour_strikes(h: int) -> void:
	for n in ["bell_hour", "bell_parish"]:
		var e: Dictionary = Table.SHOTS[n]
		if in_hours(e.h, float(h)) < 0.5 or indoors:
			continue
		var i: int = map.nearest(e.at, _lis.x, _lis.z, float(e.d[1]))
		if i < 0 or (n == "bell_parish" and i % 3 != 0):
			continue
		_strike_name = n
		_strike_pos = _on_map(map.points[e.at][i]) + Vector3(0, 20, 0)
		_strikes = (h + 11) % 12 + 1
		_strike_t = 0.0
		_strike_first = true
		return


## Strike the hour now (tests).
func strike(h: int) -> void:
	_hour_strikes(h)


func _strike(dt: float) -> void:
	if _strikes <= 0:
		return
	_strike_t -= dt
	if _strike_t > 0.0:
		return
	var slot := _free_shot()
	if slot < 0 or voices() > _cap - (2 if _strike_first else 1):
		if _strike_t < -WAIT_MAX:
			_strikes = 0
		return
	_strike_first = false
	_strike_t = 2.6 if _strike_name == "bell_hour" else 2.0      # over half a stroke's length: never three at once
	_strikes -= 1
	var e: Dictionary = Table.SHOTS[_strike_name]
	var file := pick_file(_strike_name)
	var p := _shots[slot]
	p.stream = mgr.stream(file)
	p.pitch_scale = 1.0
	p.unit_size = minf(float(e.unit), maxf(_far(_strike_pos), 1.0) * CLOSE)
	p.volume_db = float(e.db) + SHOT_DB + linear_to_db(0.4 if indoors else _shelter)
	p.global_position = _strike_pos
	if not dry:
		p.play()
	_shot_left[slot] = p.stream.get_length()
	played += 1
	last_shot = _strike_name
	_log("shot", file, p.volume_db - 20.0 * log(maxf(_far(_strike_pos), 1.0) / p.unit_size) / log(10.0), _far(_strike_pos))


## What comes in order, the first first: while that waits for a voice, those after it wait too.
func _run_queue(dt: float) -> void:
	if _queue.is_empty():
		return
	for x in _queue:
		x[0] -= dt
	var q: Array = _queue[0]
	if q[0] > 0.0:
		return
	if on and _far(q[2]) < 400.0 and not play(q[1], q[2], 1.0, true) and q[3] < WAIT_MAX:
		for x in _queue:
			x[0] += dt
		q[3] += dt
		return
	_queue.remove_at(0)


## Every so often a train on the line nearby: at a station the chime first and the doors after it.
func _trains() -> void:
	var e: Dictionary = Table.SHOTS.train_pass
	var i: int = map.nearest("rail", _lis.x, _lis.z, float(e.d[1]))
	if i < 0 or in_hours(e.h, hour()) < 0.5 or indoors or _speed > 20.0:
		return
	_train_t -= _took
	if _train_t > 0.0 or not _queue.is_empty():
		return
	_train_t = _rng.randf_range(80.0, 190.0)
	send_train()


## Send one now over the nearest rails (tests).
func send_train() -> void:
	var i: int = map.nearest("rail", _lis.x, _lis.z, 260.0)
	if i < 0:
		return
	trains += 1
	var at := _on_map(map.points.rail[i])
	var pl: int = map.nearest("platform", _lis.x, _lis.z, 110.0)
	var wait := 0.5
	if pl >= 0:
		_queue.append([0.2, "station_chime", _on_map(map.points.platform[pl]), 0.0])
		wait = 5.0
	if _far(at) < 45.0:
		_queue.append([wait, "rail_sing", at, 0.0])
		wait += 3.5
	_queue.append([wait, "train_pass", at, 0.0])
	if pl >= 0:
		_queue.append([wait + 11.0, "train_doors", _on_map(map.points.platform[pl]), 0.0])


## Real buses of the traffic: brakes when one stops, doors and engine when it goes.
func _buses() -> void:
	var tr = mgr.game.get("traffic") if mgr.game != null else null
	if tr == null or not (tr.get("cars") is Array):
		return
	for c in tr.cars:
		if c == null or not is_instance_valid(c) or str(c.get("style")) != "bus":
			continue
		if not c.alive or c.global_position.distance_squared_to(_lis) > 4900.0:
			_bus_v.erase(c.get_instance_id())
			continue
		var id: int = c.get_instance_id()
		var v := absf(float(c.get("speed")))
		var was := float(_bus_v.get(id, v))
		if was > 2.5 and v <= 2.5:
			play("bus_brake", c.global_position, 0.8)
		elif was < 0.5 and v >= 0.5:
			play("bus_pull_away", c.global_position, 0.8)
		_bus_v[id] = v


# ------------------------------------------------------------------ echo and muffling

func _space(dt: float) -> void:
	var hz := OPEN_HZ
	if _driving():
		var g: Node = mgr.game
		hz = CAR_HZ if g != null and g.get("cam_mode") == 1 else CHASE_HZ
	if indoors:
		hz = 700.0
	if hz != _hz:
		# by pitch, not by hertz, or the last bit of the way down is all that is heard
		_hz = exp(move_toward(log(_hz), log(hz), dt * 6.0))
		if absf(_hz - hz) < 1.0:
			_hz = hz
		for i in _lp.size():
			_lp[i].cutoff_hz = _hz
			AudioServer.set_bus_effect_enabled(_lp_at[i].x, _lp_at[i].y, _hz < OPEN_HZ - 1.0)
	for i in _rv.size():
		var want := tunnel * (0.32 if in_car_park else 0.26)
		if want < 0.01 and tunnel < 0.01:
			if AudioServer.is_bus_effect_enabled(_rv_at[i].x, _rv_at[i].y):
				AudioServer.set_bus_effect_enabled(_rv_at[i].x, _rv_at[i].y, false)
			continue
		if not AudioServer.is_bus_effect_enabled(_rv_at[i].x, _rv_at[i].y):
			_rv[i].room_size = 0.85 if in_car_park else 0.6
			_rv[i].damping = 0.35 if in_car_park else 0.55
			AudioServer.set_bus_effect_enabled(_rv_at[i].x, _rv_at[i].y, true)
		_rv[i].wet = want


# ------------------------------------------------------------------ for tests

## The loops now playing, loudest first: "bed_crowd -12 dB".
func loops() -> Array:
	var o := []
	for b in _beds + _spots:
		if b.name != "" and b.now > 0.004:
			o.append([b.now, "%s %.0f dB" % [b.name, linear_to_db(b.now)]])
	o.sort_custom(func(a, b): return a[0] > b[0])
	return o.map(func(x): return x[1])


func seed_rng(s: int) -> void:
	_rng.seed = s


## Silence at once and forget what was due (tests: before a jump to another place).
func reset() -> void:
	for b in _beds + _spots:
		b.name = ""
		b.now = 0.0
		b.want = 0.0
		b.on = false
		b.p.stop()
	_loops.clear()
	for i in N_SHOTS:
		_shots[i].stop()
		_shot_left[i] = 0.0
	for n in _due:
		_due[n] = -1.0
	for n in _spot_due:
		_spot_due[n] = -1.0
	_queue.clear()
	_strikes = 0
	_hour_was = -1
	_hf_was = -1.0
	_train_t = 45.0
	_step = 0
	_round = 0.0


func _log(kind: String, file: String, db: float, d: float) -> void:
	if log_to.is_valid():
		log_to.call(kind, file, db, d)
