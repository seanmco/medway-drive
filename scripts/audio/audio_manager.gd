extends Node
## The game's sound (2.0.0, owner request 7, docs/OWNER_REQUESTS_2_0.md section 7; voices are another module).
## One node owns the buses, a library of streams, pools of one-shot players and four sub-systems:
##   VehicleAudio  (vehicle_audio.gd)  the player's car or boat: engine by style and rpm, gears, tyres by surface,
##                                     skids, wind, collisions, horn, indicators, outboard and water slap
##   TrafficAudio  (traffic_audio.gd)  traffic engines (MAX_VOICES 8, CULL_DIST 70 m), sirens with doppler,
##                                     police radio chatter while wanted
##   Ambience      (ambience.gd)       traffic hum, marsh wind (birds, gulls, pubs, trains: places.gd)
##   Radio         (radio.gd)          stations of composed loops, of songs (data/radio.json) and of the player's own files, in vehicles only
## plus on-foot sound (footsteps by surface, breathing when sprinting, punches, falls, gunshots) and the interface
## (menu clicks, phone ring and text ping, mission passed / failed and busted stings).
## Sources: everything is synthesised (synth.gd, music.gd) and baked by tools/audio_bake.gd into assets/audio/,
## except the Kenney CC0 sounds copied into assets/sfx/ (footsteps, impacts, punches, doors, clicks; see
## docs/CREDITS.md). A missing baked file is synthesised at run time instead (slower start, same sound).
## CPU: all players are made in setup(); per frame the sub-systems only move and re-pitch existing players
## (no allocation; tools/audio_test.gd checks it). Measured cost is in the test output (well under 0.3 ms).
##
## ============================================ INTEGRATION ============================================
## (also in docs/INTEGRATE_OWNER_REQUESTS.md, "Chain: game sound (section 7)")
## 1. settings.gd (sound buses and keys). Replace the bus list and the sound defaults with:
##        const BUSES := ["Music", "SFX", "Voices", "Ambience"]
##        "sound": {"Master": 0.8, "Music": 0.7, "SFX": 0.9, "Voices": 1.0, "Ambience": 0.8,
##                  "mute_unfocused": true},
##    and in _upgrade(), before filling defaults, carry the 1.x keys over once (raise VERSION to 2):
##        if v < 2:
##            for pair in [["Cars", "SFX"], ["World", "Ambience"]]:
##                if _cfg.has_section_key("sound", pair[0]) and not _cfg.has_section_key("sound", pair[1]):
##                    _cfg.set_value("sound", pair[1], _cfg.get_value("sound", pair[0]))
##    ("Voices" keeps its name: voice_player.gd hangs its Phone / VoiceCar buses under it.) setup_audio() then makes the
##    new buses; AudioManager.ensure_buses() makes them too if it runs first. The old "Cars" / "World" buses are no
##    longer made; anything still naming them falls back to Master (phone.gd below).
##    phone.gd puts its ping on "World" when that bus exists, else Master: change its bus line to
##        _ping.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
##    (or delete phone's own ping and call audio.text_ping() from phone.texted).
## 2. main.gd: preload and field
##        const AudioManager = preload("res://scripts/audio/audio_manager.gd")
##        var audio: Node = null
##    in _ready(), after Settings.setup_audio() and after traffic, daynight, car_entry, police, wanted, melee,
##    weapons, player and phone exist:
##        audio = AudioManager.new()
##        add_child(audio)
##        audio.setup(self)
##    setup(game) reads (each optional) game.traffic, game.daynight, game.car_entry, game.police, game.wanted,
##    game.melee, game.weapons, game.player, game.phone and hooks itself up: it follows car_entry.driving() /
##    car_entry.vehicle each frame (engine, tyres, radio on), plays doors on car_entry.entered / exited, the
##    busted sting on police.busted, punches on melee.hit, gunshots on weapons.shot, a fall on player.landed,
##    footsteps on player.figure.footstep, the text ping on phone.texted. Nothing else is called per frame.
## 3. Surfaces and the map (optional, main.gd after setup; until then the defaults below are used):
##        audio.surface_probe = func(pos: Vector3) -> String: return "asphalt"   # tyres: asphalt|gravel|grass|cobble
##        audio.foot_surface_probe = func(pos: Vector3) -> String: return "pavement"
##                # pavement|grass|gravel|wood|metal|carpet (interiors: carpet / wood)
##        audio.ambience.road_probe = func(pos) -> float: ...   # 0..1 road size near pos (A road 1.0)
##        audio.ambience.water_probe = func(pos) -> float: ...  # metres to the river / estuary shore
##        audio.ambience.marsh_probe = func(pos) -> float: ...  # 0..1 open marsh (Hoo, Riverside, Lower Halstow)
##        for p in pub_positions: audio.ambience.add_pub(p)     # pubs from the OSM amenity=pub points
##        for b in rail_bridges: audio.ambience.add_rail_bridge(b[0], b[1])   # Rochester rail bridge etc.
##    All seven are set by audio.connect_places() from data/terrain/sound.bin (sound_places.gd), which main.gd calls.
##    Without road_probe the hum follows the number of traffic cars within 120 m.
## 4. Settings menu (main.gd sound tab): the slider loop becomes
##        for bus in ["Master", "Music", "SFX", "Voices", "Ambience"]:  labels "All sound", "Music", "Effects",
##                                                                      "Voices", "Town"
##    sliders still call Settings.set_volume(bus, v); plus a CheckBox "Mute when the game is in the background":
##        cb.button_pressed = bool(Settings.get_value("sound", "mute_unfocused"))
##        cb.toggled.connect(func(on): Settings.set_value("sound", "mute_unfocused", on))
##    Menu buttons: audio.ui("click") on press, audio.ui("back") on back, audio.ui("select") on focus change.
## 5. controls.gd ACTIONS (new rows; both are read here only if they exist):
##        ["horn", "Horn", [KEY_H], [], [JOY_BUTTON_LEFT_STICK], [], "drive"],
##        ["radio", "Next radio station", [KEY_N], [], [JOY_BUTTON_DPAD_LEFT], [], "drive"],
##    the station on the HUD and the station wheel: radio_ui.gd, which radio.gd puts into game.hud
## 6. Missions / HUD calls: audio.mission_passed(), audio.mission_failed() (from missions' pass / fail).
##    Door sounds when getting IN: car_entry emits `entered` only once seated, so for a car with CarDoors the
##    opening is missed unless car_entry calls audio.watch_doors(target_car) when the walk to the car starts
##    (needed for the get-in door sounds; getting out works without it once a car has been watched).
##    Optional: audio.set_indicator(-1 | 0 | 1 | 2) if indicators are added, audio.duck(true / false) around voiced
##    lines (lowers Ambience 8 dB; voice_player.gd already ducks Music; a volume slider moved while ducked undoes
##    the duck until the next duck(false)), audio.set_sprinting(on) from player.gd if the figure-footstep hook is
##    not enough (breathing). audio.phone_ring(on) ONLY if phone.gd's own ring ping (_play_ping() every RING_EVERY
##    in RINGING) is removed; otherwise the ring plays twice.
##    Menu buttons may call audio.ui() while the pause menu has the tree paused: its players process ALWAYS.
## =====================================================================================================

const Synth = preload("res://scripts/audio/synth.gd")
const VehicleAudio = preload("res://scripts/audio/vehicle_audio.gd")
const TrafficAudio = preload("res://scripts/audio/traffic_audio.gd")
const Ambience = preload("res://scripts/audio/ambience.gd")
const Radio = preload("res://scripts/audio/radio.gd")
const Places = preload("res://scripts/audio/places.gd")
const Details = preload("res://scripts/audio/details.gd")
const ContactSound = preload("res://scripts/audio/contact_sound.gd")
const PlaceTable = preload("res://scripts/audio/place_table.gd")
const SoundPlaces = preload("res://scripts/audio/sound_places.gd")
const Settings = preload("res://scripts/settings.gd")

const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"
## The voice bus keeps its 1.x name "Voices": scripts/voice_player.gd (voiced dialogue chain) hangs its Phone and
## VoiceCar buses under it.
const BUS_VOICE := "Voices"
const BUS_AMBIENCE := "Ambience"
const BUS_PLACES := "Places"
const BUSES := ["Music", "SFX", "Voices", "Ambience", "Places"]
## Settings keys (section "sound") this module reads; settings.gd should carry them as defaults (INTEGRATION 1).
const DEFAULT_VOLUMES := {"Master": 0.8, "Music": 0.7, "SFX": 0.9, "Voices": 1.0, "Ambience": 0.8, "Places": 0.8}
const KEY_MUTE_UNFOCUSED := "mute_unfocused"
const DUCK_DB := -8.0

const POOL_2D := 10
const POOL_3D := 16
const POOL_UI := 3

## Kenney CC0 files in assets/sfx (names without .ogg).
const FOOT := {
	"pavement": ["footstep_concrete_000", "footstep_concrete_001", "footstep_concrete_002", "footstep_concrete_003", "footstep_concrete_004"],
	"grass": ["footstep_grass_000", "footstep_grass_001", "footstep_grass_002", "footstep_grass_003", "footstep_grass_004"],
	"gravel": ["footstep00", "footstep01", "footstep02", "footstep03", "footstep04"],
	"wood": ["footstep_wood_000", "footstep_wood_001", "footstep_wood_002", "footstep_wood_003", "footstep_wood_004"],
	"metal": ["pl_step_metal_0", "pl_step_metal_1", "pl_step_metal_2", "pl_step_metal_3"],
	"mud": ["pl_step_mud_0", "pl_step_mud_1", "pl_step_mud_2", "pl_step_mud_3"],
	"puddle": ["pl_step_puddle_0", "pl_step_puddle_1", "pl_step_puddle_2", "pl_step_puddle_3"],
	"shingle": ["pl_step_shingle_0", "pl_step_shingle_1", "pl_step_shingle_2", "pl_step_shingle_3"],
	"carpet": ["footstep_carpet_000", "footstep_carpet_001", "footstep_carpet_002", "footstep_carpet_003", "footstep_carpet_004"],
}
## dB: the recordings are not equally loud (gravel and wood 5 dB over concrete), and a step off the path must not jump out.
const FOOT_DB := {"gravel": -5.0, "wood": -5.0, "metal": -6.0}
const PUNCH_LIGHT := ["impactPunch_medium_000", "impactPunch_medium_001", "impactPunch_medium_002", "impactPunch_medium_003", "impactPunch_medium_004"]
const PUNCH_HEAVY := ["impactPunch_heavy_000", "impactPunch_heavy_001", "impactPunch_heavy_002", "impactPunch_heavy_003", "impactPunch_heavy_004"]
const FALLS := ["impactSoft_heavy_000", "impactSoft_heavy_001", "impactSoft_heavy_002", "impactSoft_heavy_003", "impactSoft_heavy_004"]
const HIT_LIGHT := ["impactMetal_light_000", "impactMetal_light_001", "impactMetal_light_002"]
const HIT_MED := ["impactMetal_medium_000", "impactMetal_medium_001", "impactMetal_medium_002"]
const HIT_HEAVY := ["impactMetal_heavy_000", "impactMetal_heavy_001", "impactMetal_heavy_002", "impactMetal_heavy_003", "impactMetal_heavy_004"]
const GLASS := ["impactGlass_heavy_000", "impactGlass_heavy_001", "impactGlass_heavy_002"]
const WOOD := ["impactWood_heavy_000", "impactWood_heavy_001", "impactWood_heavy_002"]
const UI := {"click": "click_001", "click2": "click_002", "select": "select_001", "back": "back_001",
	"confirm": "confirmation_001", "error": "error_001", "switch": "switch_001", "toggle": "toggle_001",
	"scroll": "scroll_001"}

var game: Node = null
var vehicle_audio: VehicleAudio
var traffic_audio: TrafficAudio
var ambience: Ambience
var radio: Radio
var place_sounds: Places           # the sounds of where the player is (places.gd, place_table.gd)
var details: Details               # handbrake, bumps, stones under the car (details.gd)
var places: SoundPlaces = null     # what kind of place each point of the map is (connect_places)
var surface_probe: Callable:
	set(v):
		surface_probe = v
		if vehicle_audio != null:
			vehicle_audio.surface_probe = v
var foot_surface_probe: Callable = Callable()
var listener := Vector3.ZERO
var listener_v := Vector3.ZERO
var played := 0                    # one-shots started (tests)
var stolen := 0                    # one-shots that had to cut an older one off

var _cache: Dictionary = {}
var _engine_cache: Dictionary = {}
var _p2: Array[AudioStreamPlayer] = []
var _p3: Array[AudioStreamPlayer3D] = []
var _i2 := 0
var _i3 := 0
var _pui: Array[AudioStreamPlayer] = []
var _iui := 0
var _ring: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _rotor: AudioStreamPlayer3D = null
var _breath_on := false
var _breath_hold := 0.0           # s of breathing left from the last sprinting footstep
var _breath_lvl := 0.0
var _ducked := false
var _have_lis := false
var _rng := RandomNumberGenerator.new()
var _fig_hooked: Node = null


# ------------------------------------------------------------------ buses and settings

## Make the buses under Master (idempotent; settings.gd setup_audio() may already have made them).
static func ensure_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")


static func saved_volume(bus: String) -> float:
	var v = Settings.get_value("sound", bus)
	if v == null:
		return float(DEFAULT_VOLUMES.get(bus, 1.0))
	return float(v)


static func apply_volume(bus: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1:
		return
	linear = clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(i, linear <= 0.001)


static func mute_unfocused() -> bool:
	var v = Settings.get_value("sound", KEY_MUTE_UNFOCUSED)
	return true if v == null else bool(v)


# ------------------------------------------------------------------ set-up

func setup(g: Node = null, read_settings := true) -> void:
	game = g
	name = "Audio"
	_rng.seed = 2026
	ensure_buses()
	if read_settings:
		for b in ["Master"] + BUSES:
			apply_volume(b, saved_volume(b))
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		p.bus = BUS_SFX
		add_child(p)
		_p2.append(p)
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = BUS_SFX
		p.unit_size = 6.0
		p.max_distance = 120.0
		add_child(p)
		_p3.append(p)
	for i in POOL_UI:
		var p := AudioStreamPlayer.new()
		p.bus = BUS_SFX
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_pui.append(p)
	_ring = AudioStreamPlayer.new()
	_ring.bus = BUS_SFX
	_ring.stream = stream("phone_ring")
	add_child(_ring)
	_breath = AudioStreamPlayer.new()
	_breath.bus = BUS_SFX
	_breath.stream = stream("breath")
	add_child(_breath)
	vehicle_audio = VehicleAudio.new()
	add_child(vehicle_audio)
	vehicle_audio.setup(self)
	vehicle_audio.surface_probe = surface_probe
	traffic_audio = TrafficAudio.new()
	add_child(traffic_audio)
	traffic_audio.setup(self)
	ambience = Ambience.new()
	add_child(ambience)
	ambience.setup(self)
	radio = Radio.new()
	add_child(radio)
	radio.setup(self)
	place_sounds = Places.new()
	add_child(place_sounds)
	place_sounds.setup(self)
	details = Details.new()
	add_child(details)
	details.setup(self, place_sounds)
	if game != null:
		_hook(game)


func _hook(g: Node) -> void:
	traffic_audio.traffic = g.get("traffic")
	traffic_audio.police = g.get("police")
	traffic_audio.wanted = g.get("wanted")
	ambience.traffic = g.get("traffic")
	ambience.daynight = g.get("daynight")
	var ce = g.get("car_entry")
	if ce != null:
		if ce.has_signal("entered"):
			ce.entered.connect(func(_c: Node) -> void: vehicle_audio.seated())
			ce.entered.connect(_on_door)
		if ce.has_signal("exited"):
			ce.exited.connect(_on_door)
	var pol = g.get("police")
	if pol != null and pol.has_signal("busted"):
		pol.busted.connect(busted)
	var mel = g.get("melee")
	if mel != null and mel.has_signal("hit"):
		mel.hit.connect(_on_melee_hit)
	var wp = g.get("weapons")
	if wp != null and wp.has_signal("shot"):
		wp.shot.connect(_on_shot)
	var pl = g.get("player")
	if pl != null and pl.has_signal("landed"):
		pl.landed.connect(_on_landed)
	var ph = g.get("phone")
	if ph != null and ph.has_signal("texted") and not ph.has_method("make_ping"):
		ph.texted.connect(_on_texted)     # phone.gd 1.5.0 has its own ping; only hook a phone without one
	_hook_2_1(g)


## Tell the ambience, the tyres and the footsteps where they are, from the map. False if the map's sound file is missing.
func connect_places() -> bool:
	places = SoundPlaces.new()
	return places.setup(self, game)


## 2.1 (each optional): the police helicopter, roadblock cones, speed cameras, time trials, the night meet and the
## tuning bay. The car's own new sounds are in vehicle_audio.gd.
func _hook_2_1(g: Node) -> void:
	var he = g.get("police_heli")
	if he is Node3D and he.has_signal("rotor_changed"):
		_rotor = AudioStreamPlayer3D.new()
		_rotor.name = "Rotor"
		_rotor.bus = BUS_SFX
		_rotor.unit_size = 40.0         # heard well before it can be seen: the sound is the warning
		_rotor.max_distance = 600.0
		_rotor.stream = stream("fx_rotor")
		he.add_child(_rotor)
		he.rotor_changed.connect(_on_rotor)
		if he.has_signal("rotor_load"):
			he.rotor_load.connect(func(level: float) -> void: _rotor.pitch_scale = lerpf(0.94, 1.1, clampf(level, 0.0, 1.0)))
	var rb = g.get("roadblocks")
	if rb != null and rb.has_signal("cone_hit"):
		rb.cone_hit.connect(func(pos: Vector3, speed: float) -> void:
			play_at(_pick(WOOD), pos, lerpf(-14.0, -4.0, clampf(speed / 20.0, 0.0, 1.0)), 1.25))
	var sc = g.get("speed_cameras")
	if sc != null and sc.has_signal("flashed"):
		sc.flashed.connect(func(_site: String, _mph: int, _limit: int) -> void: play_ui("metalClick", -4.0, 1.2))
	var tt = g.get("time_trials")
	if tt != null and tt.has_signal("trial_started"):
		tt.trial_armed.connect(func(_id: String) -> void: ui("select"))
		tt.trial_started.connect(func(_id: String) -> void: ui("confirm"))
		tt.gate_passed.connect(func(_id: String, _i: int, _t: float) -> void: ui("switch"))
		tt.trial_finished.connect(func(_id: String, _t: float, new_best: bool, _medal: String) -> void:
			if new_best:
				mission_passed()
			else:
				ui("confirm"))
		tt.trial_abandoned.connect(func(_id: String, _why: String) -> void: ui("back"))
	var nm = g.get("night_meet")
	if nm != null and nm.has_signal("sprint_started"):
		nm.sprint_started.connect(func(_rival: String) -> void: ui("confirm"))
		nm.sprint_finished.connect(func(won: bool, _a: float, _b: float) -> void:
			if won:
				mission_passed()
			else:
				mission_failed())
	var tu = g.get("tuning")
	if tu != null and tu.has_signal("fitted"):
		tu.fitted.connect(func(_part: String, _level: int, _cost: int) -> void: play_ui("metalLatch", -8.0))
		tu.refilled.connect(func(_s: float, _cost: int) -> void: play_ui("fx_purge", -10.0))


func _on_rotor(on: bool) -> void:
	if on and not _rotor.playing:
		_rotor.play()
	elif not on:
		_rotor.stop()


# ------------------------------------------------------------------ streams

## A sound by name: baked file in assets/audio (.res, .ogg), a Kenney file in assets/sfx, or synthesised now.
func stream(sound: String) -> AudioStream:
	if _cache.has(sound):
		return _cache[sound]
	var s: AudioStream = stream_file(sound)
	if s == null and not sound.begins_with("radio_station") and not sound.begins_with("pl_") and not sound.begins_with("ct_"):
		s = Synth.to_wav(Synth.make(sound), Synth.is_loop(sound))
	_cache[sound] = s
	return s


## Only a file (null if none): the radio uses this, since a station is too slow to synthesise at run time.
func stream_file(sound: String) -> AudioStream:
	for path in ["res://assets/audio/%s.res" % sound, "res://assets/audio/%s.ogg" % sound,
			"res://assets/sfx/%s.ogg" % sound]:
		if ResourceLoader.exists(path):
			var s = load(path)
			if s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = Synth.is_loop(sound) or PlaceTable.is_loop(sound) or ContactSound.is_loop(sound)
			if s is AudioStream:
				return s
	return null


## The three engine loops of a profile.
func engine_streams(profile: String) -> Array:
	if not _engine_cache.has(profile):
		var a := []
		for i in 3:
			a.append(stream("engine_%s_%d" % [profile, i]))
		_engine_cache[profile] = a
	return _engine_cache[profile]


## Load everything up front (a loading screen can call this so nothing synthesises mid-game).
func preload_all() -> void:
	for n in preload_names():
		stream(n)


## Every sound stream() can be asked for, once each (2.0.1: scripts/warmup.gd loads them a few per frame behind
## the loading screen; a sound's first use otherwise loads or synthesises it mid-game, up to 26 ms in a frame).
func preload_names() -> PackedStringArray:
	var seen := {}
	var out := PackedStringArray()
	var lists: Array = [Synth.all_names(), PlaceTable.all_files(), ContactSound.all_files()]
	lists.append_array(FOOT.values())
	lists.append_array([PUNCH_LIGHT, PUNCH_HEAVY, FALLS, HIT_LIGHT, HIT_MED, HIT_HEAVY, GLASS, WOOD, UI.values()])
	for list in lists:
		for n in list:
			if not seen.has(n) and not _cache.has(n) and not str(n).begins_with("radio_station"):
				seen[n] = true
				out.append(str(n))
	return out


# ------------------------------------------------------------------ one-shots

func _next2() -> AudioStreamPlayer:
	for k in POOL_2D:
		var p := _p2[(_i2 + k) % POOL_2D]
		if not p.playing:
			_i2 = (_i2 + k + 1) % POOL_2D
			return p
	stolen += 1
	var q := _p2[_i2]
	_i2 = (_i2 + 1) % POOL_2D
	return q


func _next3() -> AudioStreamPlayer3D:
	for k in POOL_3D:
		var p := _p3[(_i3 + k) % POOL_3D]
		if not p.playing:
			_i3 = (_i3 + k + 1) % POOL_3D
			return p
	stolen += 1
	var q := _p3[_i3]
	_i3 = (_i3 + 1) % POOL_3D
	return q


## Non-positional one-shot (interface, stings, radio chatter, indicator).
func play_ui(sound: String, vol_db := 0.0, pitch := 1.0, bus := BUS_SFX) -> AudioStreamPlayer:
	var s := stream(sound)
	if s == null:
		return null
	var p := _next2()
	p.stream = s
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.bus = bus
	p.play()
	played += 1
	return p


## Positional one-shot.
func play_at(sound: String, pos: Vector3, vol_db := 0.0, pitch := 1.0, bus := BUS_SFX) -> AudioStreamPlayer3D:
	return play_stream_at(stream(sound), pos, vol_db, pitch, bus)


func play_stream_at(s: AudioStream, pos: Vector3, vol_db := 0.0, pitch := 1.0, bus := BUS_SFX) -> AudioStreamPlayer3D:
	if s == null:
		return null
	var p := _next3()
	p.stream = s
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.bus = bus
	p.global_position = pos
	p.play()
	played += 1
	return p


func _pick(list: Array) -> String:
	return list[_rng.randi() % list.size()]


# ------------------------------------------------------------------ game events

## Menu sounds. These use their own players set to PROCESS_MODE_ALWAYS: main.gd's pause menu (and its settings
## tabs) pauses the tree, and a pausable player would be held silent there.
func ui(kind: String) -> void:
	var s := stream(UI.get(kind, "click_001"))
	if s == null or _pui.is_empty():
		return
	var p := _pui[_iui]
	_iui = (_iui + 1) % _pui.size()
	p.stream = s
	p.volume_db = -6.0
	p.play()
	played += 1


func footstep(pos: Vector3, surface := "pavement", running := false) -> void:
	if place_sounds != null:
		surface = place_sounds.underfoot(surface, pos)      # marsh mud, shingle, wet pavement
	var list: Array = FOOT.get(surface, FOOT.pavement)
	play_at(_pick(list), pos, (-6.0 if running else -11.0) + float(FOOT_DB.get(surface, 0.0)),
			_rng.randf_range(0.92, 1.08))


func punch(pos: Vector3, heavy := false) -> void:
	play_at(_pick(PUNCH_HEAVY if heavy else PUNCH_LIGHT), pos, -2.0, _rng.randf_range(0.9, 1.1))


func fall(pos: Vector3, strength := 1.0) -> void:
	play_at(_pick(FALLS), pos, -10.0 + 8.0 * clampf(strength, 0.0, 1.0), _rng.randf_range(0.85, 1.05))


func gunshot(pos: Vector3, kind := "pistol") -> void:
	var s := "gun_pistol"
	if kind == "shotgun":
		s = "gun_shotgun"
	elif kind == "carbine":
		s = "gun_carbine"
	play_at(s, pos, 2.0, _rng.randf_range(0.95, 1.05))


## A collision of change of velocity dv (m/s).
func impact(pos: Vector3, dv: float, boat := false) -> void:
	var k := clampf(dv / 20.0, 0.0, 1.0)
	var vol := -12.0 + 14.0 * k
	if boat:
		play_at(_pick(WOOD), pos, vol, 0.8)
		return
	vehicle_audio.contact.crash(pos, dv)


func car_door(pos: Vector3, open: bool, style := "") -> void:
	vehicle_audio.contact.door(pos, open, style)


func horn(on: bool) -> void:
	vehicle_audio.set_horn(on)


func set_indicator(dir: int) -> void:
	vehicle_audio.set_indicator(dir)


func busted() -> void:
	play_ui("busted", -2.0, 1.0, BUS_MUSIC)


func mission_passed() -> void:
	play_ui("sting_pass", -2.0, 1.0, BUS_MUSIC)


func mission_failed() -> void:
	play_ui("sting_fail", -2.0, 1.0, BUS_MUSIC)


func text_ping() -> void:
	play_ui("text_ping", -6.0)


func phone_ring(on: bool) -> void:
	if on and not _ring.playing:
		_ring.play()
	elif not on:
		_ring.stop()


func set_sprinting(on: bool) -> void:
	_breath_on = on


## Lower the ambience under voiced lines (voice_player.gd ducks Music itself with an Amplify effect).
func duck(on: bool) -> void:
	if on == _ducked:
		return
	_ducked = on
	for b in [BUS_AMBIENCE, BUS_PLACES]:
		var i := AudioServer.get_bus_index(b)
		if i == -1:
			continue
		var base := linear_to_db(maxf(saved_volume(b), 0.0001))
		AudioServer.set_bus_volume_db(i, base + (DUCK_DB if on else 0.0))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mute_unfocused():
		AudioServer.set_bus_mute(0, true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		AudioServer.set_bus_mute(0, saved_volume("Master") <= 0.001)


# ------------------------------------------------------------------ signal handlers (connected in _hook)

func _on_door(car: Node) -> void:
	if not (car is Node3D) or not is_instance_valid(car):
		return
	if watch_doors(car):
		return     # the car's own doors (car_doors.gd) now report each open and close
	car_door((car as Node3D).global_position, true)
	get_tree().create_timer(0.7).timeout.connect(_door_shut.bind(car))


## Play the car's door sounds from its CarDoors node (scripts/car_doors.gd) at each door. Returns false when the
## car has no CarDoors. car_entry can call this when the walk to a car starts so the first door is heard too.
func watch_doors(car: Node) -> bool:
	vehicle_audio.expect(car)
	if not ResourceLoader.exists("res://scripts/car_doors.gd"):
		return false
	var cd_script = load("res://scripts/car_doors.gd")
	var doors = cd_script.of(car) if cd_script != null and cd_script.has_method("of") else null
	if doors == null or not doors.has_signal("door_opened"):
		return false
	if not doors.has_meta(&"audio_watched"):
		doors.set_meta(&"audio_watched", true)
		doors.door_opened.connect(_on_car_door.bind(doors, true))
		doors.door_closed.connect(_on_car_door.bind(doors, false))
	return true


func _on_car_door(side: String, doors: Node, open: bool) -> void:
	if is_instance_valid(doors) and doors.has_method("door_world_point"):
		car_door(doors.door_world_point(side), open, str(doors.get("style")))


func _door_shut(car: Node) -> void:
	if is_instance_valid(car) and car is Node3D:
		car_door((car as Node3D).global_position, false)


func _on_melee_hit(_attacker: int, target: int, damage: float, kind: String) -> void:
	var mel = game.get("melee") if game != null else null
	if mel == null or not mel.has_method("_fighter"):
		return
	var f = mel.call("_fighter", target)
	if f is Dictionary and f.get("body") is Node3D:
		var pos: Vector3 = (f.body as Node3D).global_position + Vector3(0, 1.4, 0)
		if kind == "shove":
			fall(pos, 0.3)
		else:
			punch(pos, damage >= 15.0)


func _on_shot(shooter: Node, from: Vector3, _to: Vector3) -> void:
	var kind := "pistol"
	var wp = game.get("weapons") if game != null else null
	# weapons.gd keeps the player's gun in player_weapon ("pistol" | "shotgun" | "carbine", "" unarmed); the shot
	# signal does not carry the weapon, so other shooters sound like a pistol.
	if wp != null and shooter == game.get("player"):
		var pw = wp.get("player_weapon")
		if pw is String and pw != "":
			kind = pw
	gunshot(from, kind)


func _on_landed(fall_speed: float) -> void:
	var pl = game.get("player") if game != null else null
	if pl is Node3D and fall_speed > 4.0:
		fall((pl as Node3D).global_position, (fall_speed - 4.0) / 8.0)


func _on_texted(_from: String, _body: String) -> void:
	text_ping()


func _on_footstep(_side: int) -> void:
	var pl = game.get("player") if game != null else null
	if not (pl is CharacterBody3D):
		return
	var pos: Vector3 = (pl as Node3D).global_position
	var surf := "pavement"
	if foot_surface_probe.is_valid():
		surf = str(foot_surface_probe.call(pos))
	var v: Vector3 = (pl as CharacterBody3D).velocity
	var spd := Vector2(v.x, v.z).length()
	footstep(pos, surf, spd > 4.5)
	if spd > 6.0:
		_breath_hold = 2.5


# ------------------------------------------------------------------ per frame

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var lis := cam.global_position if cam != null else listener
	tick(dt, lis)


## Everything per frame, with an explicit listener (the test drives this directly).
func tick(dt: float, lis: Vector3) -> void:
	if _have_lis and dt > 0.0:
		var v := (lis - listener) / dt
		listener_v = v if v.length() < 120.0 else Vector3.ZERO
	listener = lis
	_have_lis = true
	if game != null:
		_follow_game()
	vehicle_audio.update(dt)
	traffic_audio.update(dt, lis, listener_v)
	ambience.update(dt, lis)
	place_sounds.update(dt, lis)      # after ambience: it sets its loops back to fit
	details.update(dt)
	radio.update(dt)
	# breathing fades in and out
	_breath_hold = maxf(0.0, _breath_hold - dt)
	var breathe := _breath_on or _breath_hold > 0.0
	_breath_lvl += ((1.0 if breathe else 0.0) - _breath_lvl) * minf(1.0, dt * 1.5)
	if _breath_lvl < 0.02:
		if _breath.playing:
			_breath.stop()
	else:
		_breath.volume_db = linear_to_db(_breath_lvl * 0.5)
		if not _breath.playing:
			_breath.play()


func _follow_game() -> void:
	var ce = game.get("car_entry")
	var v: Node3D = null
	# not on the start menu / loading screen, where the car waits frozen with the driver in (playing false)
	if ce != null and ce.has_method("driving") and ce.driving() and game.get("playing") != false:
		v = ce.get("vehicle")
	vehicle_audio.attach(v, ce != null and game.get("playing") != false and ce.has_method("camera_on_foot") and ce.camera_on_foot())
	radio.set_in_vehicle(v != null)
	if v != null:
		_breath_hold = 0.0
	# footsteps from the player's figure (hooked once the figure exists)
	if _fig_hooked == null:
		var pl = game.get("player")
		if pl != null and pl.get("figure") is Node and pl.figure.has_signal("footstep"):
			_fig_hooked = pl.figure
			_fig_hooked.footstep.connect(_on_footstep)
