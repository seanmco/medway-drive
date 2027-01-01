extends Node
## Voiced dialogue (OWNER_REQUESTS_2_0 section 7): plays the pre-rendered line .ogg files from
## assets/voice/manifest.json (made by tools/voices/voice_lines.py through the owner's Voice Studio).
##
## A line plays by id (play_id) or by (speaker, text) (play_line); speaker may be a cast id ("kit"), a short name
## ("Kit", "Mags") or a walk-on ("Passenger"). A line with no audio returns 0.0 and nothing plays: the subtitle
## the caller shows is then all there is (subtitles-only fallback). Buses (made once, all under "Voices", so the
## Voices volume slider covers every line):
##   Voices    plain lines (on foot, scenes)
##   Phone     calls: AudioEffectBandPassFilter at 1 kHz plus 300 Hz high-pass and 3400 Hz low-pass (telephone band)
##   VoiceCar  in-car talk: a small, damped AudioEffectReverb
## On-foot "say" lines and scene lines whose speaker has a figure (director.figures[id]) play from that figure
## (AudioStreamPlayer3D); narrators, Sam and anyone with no figure play flat. Music is ducked (an
## AudioEffectAmplify added to the "Music" bus, so the Music slider is untouched) while anyone speaks.
##
## ============================== INTEGRATION (main.gd, integration agent only) ==============================
##   1. Preload and field, next to the other preloads:
##          const VoicePlayer = preload("res://scripts/voice_player.gd")
##          var voice: Node = null
##   2. In _ready(), AFTER Settings.setup_audio() (the "Voices" and "Music" buses must exist) and AFTER missions,
##      director and phone have been made and set up:
##          voice = VoicePlayer.new()
##          add_child(voice)
##          voice.setup(self)
##          voice.attach(missions, director, phone)
##      attach() only CONNECTS to signals that already exist and reads public fields; nothing in missions.gd,
##      director.gd or phone.gd has to change for voices to play:
##        missions.subtitle(speaker, text, secs)   -> plays the "say" line (in-car reverb if game.player_in_vehicle()
##                                                    or missions._in_vehicle() says so, else from the speaker)
##        director.line_shown(who, text)           -> plays the scene line; director.scene_finished(_, skipped)
##                                                    stops a line cut off by a skip
##        phone: polled each frame (state == TALKING, line_i, current_line()); the caller's lines go through the
##               Phone bus, Sam's own replies do not; phone.call_ended stops the voice on hang-up
##      With stretch_lines = true (default) a voiced line that runs longer than its subtitle keeps the subtitle up
##      for the voice: it raises director.sub_left, phone.line_left and missions._sub_t (a private field, read
##      with `"_sub_t" in missions` first) to the line's length. Lines never overlap: a new line stops the last.
##   3. Optional (cleaner than the stretch above, for the owners of those files to add when convenient):
##      (each starts with  var v = game.get("voice") if game != null else null  and does nothing when v is null)
##        missions.gd _queue_sub():   if v != null: secs = maxf(secs, v.seconds_for(speaker, text) + 0.25)
##        phone.gd _next_line():      after line_left = line_time(l[1]):
##                                    if v != null: line_left = maxf(line_left, v.seconds_for(l[0], l[1]) + 0.3)
##        director.gd _fire() "say":  after sub_left = float(c.get("dur", 3.0)):
##                                    if v != null: sub_left = maxf(sub_left, v.seconds_for(str(c.get("who", "")),
##                                        str(c.get("text", ""))))
##        director.gd tick() (RECOMMENDED: 207 of 368 voiced scene lines outlast the gap to the next say cue):
##                                    inside `if wait_actor == "":`, replace `t += dt` with
##                                      var v = game.get("voice") if game != null else null
##                                      var hold_for_voice: bool = v != null and v.speaking() \
##                                          and v.current_kind == "scene" and next_i < cur.cues.size() \
##                                          and str(cur.cues[next_i].get("do", "")) == "say" \
##                                          and float(cur.cues[next_i].at) <= t + dt
##                                      if not hold_for_voice: t += dt
##                                    (tools/voice_test.gd lists each "overrun" if cues are retimed instead)
##        mission_ui.gd:              nothing (it draws subtitles only; the voice follows the same signal)
##   4. Optional: in-car detection: set voice.in_car_fn = func() -> bool: return <player is in a vehicle>
##      (default tries game.player_in_vehicle(), then missions._in_vehicle()). Speaker position for on-foot lines:
##      voice.speaker_node_fn = func(id: String) -> Node3D (default: director.figures[id]).
##   4b. export_presets.cfg include_filter: add "assets/voice/manifest.json" (plain JSON, not a resource; without it
##      an exported game has no manifest and every line is subtitles only). The .ogg files export as resources.
##   5. Settings: the existing "Voices" volume slider (settings.gd BUSES) already controls every voice bus.
##   6. After re-running tools/voices/voice_lines.py: Godot --headless --path . --import (new .ogg files), then
##      tools/voice_test.gd. Credits: lines rendered with the owner's Voice Studio from the "Medway Drive"
##      profiles, whose reference clips are Piper voices (third_party/tts; list each voice and licence, as
##      OWNER_REQUESTS_2_0 section 7 says). Only tools/voices/profiles.json profiles are ever used.
## =============================================================================================================

const MANIFEST := "res://assets/voice/manifest.json"
const DIR := "res://assets/voice/"
const CAST_PATH := "res://data/story/cast.json"
const VOICE_BUS := "Voices"
const PHONE_BUS := "Phone"
const CAR_BUS := "VoiceCar"
const MUSIC_BUS := "Music"
const DUCK_DB := -11.0
const DUCK_SPEED := 30.0        # dB per second back up / down
const NARRATORS := ["boz"]

signal line_started(id: String, speaker: String, seconds: float)
signal line_finished(id: String)

var game: Node = null
var missions: Node = null
var director: Node = null
var phone: Node = null
var manifest: Dictionary = {}
var by_key: Dictionary = {}       # "speakerid|text" -> id
var by_text: Dictionary = {}      # "text" -> [ids]
var alias: Dictionary = {}        # lower-case short / full name / id -> cast id
var _short: Dictionary = {}       # cast id -> lower-case short name
var stretch_lines := true
var in_car_fn := Callable()
var speaker_node_fn := Callable()
var current_id := ""
var current_kind := ""
var played := 0                   # lines started (tests)
var missing := 0                  # lines asked for with no audio (tests)
var _flat: AudioStreamPlayer
var _pos: AudioStreamPlayer3D
var _follow: Node3D = null
var _left := 0.0
var _mouth: Node3D = null         # the figure that is speaking
var _duck: AudioEffectAmplify = null   # on the Music bus
var _duck_db := 0.0
var _phone_key := ""
var _cache: Dictionary = {}       # id -> AudioStream


## g may be null (headless tests).
func setup(g: Node, make_buses := true) -> void:
	game = g
	load_manifest()
	_load_alias()
	if make_buses:
		ensure_buses()
		_duck = _find_duck()
	_flat = AudioStreamPlayer.new()
	_flat.bus = VOICE_BUS if AudioServer.get_bus_index(VOICE_BUS) != -1 else "Master"
	add_child(_flat)
	_pos = AudioStreamPlayer3D.new()
	_pos.bus = _flat.bus
	_pos.unit_size = 4.0
	_pos.max_distance = 70.0
	_pos.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(_pos)


## Connect to the story systems (any may be null). See INTEGRATION 2.
func attach(m: Node, d: Node, p: Node) -> void:
	missions = m
	director = d
	phone = p
	if m != null and m.has_signal("subtitle") and not m.is_connected("subtitle", _on_subtitle):
		m.connect("subtitle", _on_subtitle)
	if d != null:
		if d.has_signal("line_shown") and not d.is_connected("line_shown", _on_scene_line):
			d.connect("line_shown", _on_scene_line)
		if d.has_signal("scene_finished") and not d.is_connected("scene_finished", _on_scene_finished):
			d.connect("scene_finished", _on_scene_finished)
	if p != null and p.has_signal("call_ended") and not p.is_connected("call_ended", _on_call_ended):
		p.connect("call_ended", _on_call_ended)


func load_manifest(path := MANIFEST) -> void:
	manifest = {}
	by_key = {}
	by_text = {}
	_cache = {}
	if not FileAccess.file_exists(path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		push_warning("voice_player: unreadable " + path)
		return
	manifest = d
	for id in manifest:
		var e: Dictionary = manifest[id]
		var tx := str(e.get("text", "")).strip_edges()
		by_key["%s|%s" % [str(e.get("speaker", "")), tx]] = id
		if not by_text.has(tx):
			by_text[tx] = []
		(by_text[tx] as Array).append(id)


func _load_alias() -> void:
	alias = {}
	_short = {}
	if not FileAccess.file_exists(CAST_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(CAST_PATH))
	if not d is Dictionary:
		return
	var cast: Dictionary = d.get("cast", {})
	for cid in cast:
		alias[str(cid).to_lower()] = str(cid)
		_short[str(cid)] = str((cast[cid] as Dictionary).get("short", "")).strip_edges().to_lower()
		for k in ["short", "name"]:
			var v := str((cast[cid] as Dictionary).get(k, "")).strip_edges().lstrip("\"").rstrip("\"").to_lower()
			if v != "" and not alias.has(v):
				alias[v] = str(cid)


## Cast id for a speaker given as id, short name or walk-on name (same rule as voice_lines.py norm_speaker).
func speaker_id(s: String) -> String:
	var l := s.strip_edges().to_lower()
	if alias.has(l):
		return alias[l]
	var q := l.lstrip("\"").rstrip("\"").strip_edges()   # a display name with quotes ("\"Boz\"")
	if alias.has(q):
		return alias[q]
	return "unknown" if l == "" else l.replace(" ", "_")


## The manifest id for a line, or "" (no audio).
func find_line(speaker: String, text: String) -> String:
	var tx := text.strip_edges()
	var key := "%s|%s" % [speaker_id(speaker), tx]
	if by_key.has(key):
		return by_key[key]
	var ids: Array = by_text.get(tx, [])
	if ids.size() == 1:
		return str(ids[0])
	# two cast members can share a short name (missions.subtitle sends short names: "Unknown" is both the
	# hitchhiker and the withheld caller), so match the speaker's short name before giving up
	var l := speaker.strip_edges().to_lower()
	for id in ids:
		if str(_short.get(str((manifest[id] as Dictionary).get("speaker", "")), "")) == l:
			return str(id)
	return ""


func has_line(speaker: String, text: String) -> bool:
	return find_line(speaker, text) != ""


## Length of a line's audio in seconds (0.0 when it has none).
func seconds_for(speaker: String, text: String) -> float:
	var id := find_line(speaker, text)
	return float((manifest[id] as Dictionary).get("seconds", 0.0)) if id != "" else 0.0


func stream_for(id: String) -> AudioStream:
	if _cache.has(id):
		return _cache[id]
	var e: Dictionary = manifest.get(id, {})
	if e.is_empty():
		return null
	var path := DIR + str(e.get("file", ""))
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStream
	elif FileAccess.file_exists(path):
		s = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(path))   # not imported yet
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = false
	_cache[id] = s
	return s


## Play by (speaker, text). kind: "say" | "scene" | "call" | "" (from the manifest). Returns seconds, 0 = none.
func play_line(speaker: String, text: String, kind := "", caller := "") -> float:
	var id := find_line(speaker, text)
	var n := 0.0
	if id == "":
		missing += 1
	else:
		n = play_id(id, kind, caller)
	_move_mouth(speaker_id(speaker), kind, n if n > 0.0 else text.length() / 15.0)
	return n


## The speaker's figure moves its mouth (figure.gd talk()): the player as Sam, anybody else who stands in the scene. Not the far end of a call.
func _move_mouth(who: String, kind: String, secs: float) -> void:
	if _mouth != null and is_instance_valid(_mouth):
		_mouth.talk(0.0)
	_mouth = null
	if kind == "call" and who != "sam":
		return
	var f: Node3D = _speaker_node(who)
	if f == null and who == "sam" and game != null and is_instance_valid(game) and game.get("player") is Node3D:
		f = game.get("player").get("figure")
	if f != null and f.has_method("talk"):
		_mouth = f
		f.talk(secs)


## Play a line by manifest id. caller: who rang, for a phone line (Sam's own replies are not filtered).
func play_id(id: String, kind := "", _caller := "") -> float:
	var s := stream_for(id)
	if s == null:
		missing += 1
		return 0.0
	var e: Dictionary = manifest[id]
	var sp := str(e.get("speaker", ""))
	if kind == "":
		kind = str(e.get("kind", "say"))
	stop()
	var bus := VOICE_BUS
	var node: Node3D = null
	# the other end of a call is filtered whoever rang; Sam's own voice never is (Sam is holding the phone)
	if kind == "call" and sp != "sam":
		bus = PHONE_BUS
	elif _in_car():
		bus = CAR_BUS
	elif sp != "sam" and not NARRATORS.has(sp):
		node = _speaker_node(sp)
	if AudioServer.get_bus_index(bus) == -1:
		bus = VOICE_BUS if AudioServer.get_bus_index(VOICE_BUS) != -1 else "Master"
	_follow = node
	if node != null and node.is_inside_tree() and _pos.is_inside_tree():
		_pos.bus = bus
		_pos.stream = s
		_pos.global_position = node.global_position + Vector3(0, 1.6, 0)
		_pos.play()
	else:
		_follow = null
		_flat.bus = bus
		_flat.stream = s
		if _flat.is_inside_tree():
			_flat.play()
	current_id = id
	current_kind = kind
	_left = float(e.get("seconds", s.get_length()))
	played += 1
	line_started.emit(id, sp, _left)
	return _left


func stop() -> void:
	if _flat != null and _flat.is_inside_tree():
		_flat.stop()
	if _pos != null and _pos.is_inside_tree():
		_pos.stop()
	if current_id != "":
		var was := current_id
		current_id = ""
		_left = 0.0
		if _mouth != null and is_instance_valid(_mouth):
			_mouth.talk(0.0)
		line_finished.emit(was)


func speaking() -> bool:
	return current_id != ""


# ---------------- hooks (signals) ----------------

func _on_subtitle(speaker: String, text: String, secs: float) -> void:
	# a "say" step marked "phone": true (missions.gd sub_now.phone): the far end of a call, phone-filtered
	var on_phone: bool = missions != null and missions.get("sub_now") is Dictionary \
		and bool((missions.get("sub_now") as Dictionary).get("phone", false))
	var n := play_line(speaker, text, "call" if on_phone else "")
	if n > 0.0 and stretch_lines and missions != null and "_sub_t" in missions and n + 0.25 > secs:
		missions.set("_sub_t", n + 0.25)


func _on_scene_line(who: String, text: String) -> void:
	var n := play_line(who, text, "scene")
	if n > 0.0 and stretch_lines and director != null and "sub_left" in director:
		director.set("sub_left", maxf(float(director.get("sub_left")), n))


func _on_scene_finished(_id: String, skipped: bool) -> void:
	if skipped and current_kind == "scene":
		stop()


func _on_call_ended(_from: String) -> void:
	_phone_key = ""
	if current_kind == "call":
		stop()


func _poll_phone() -> void:
	if phone == null or not is_instance_valid(phone) or not phone.has_method("current_line"):
		return
	var l: Array = phone.current_line()
	if l.is_empty():
		_phone_key = ""
		return
	var key := "%s|%d|%s" % [str(phone.get("call_from")), int(phone.get("line_i")), str(l[1])]
	if key == _phone_key:
		return
	_phone_key = key
	var n := play_line(str(l[0]), str(l[1]), "call", str(phone.get("call_from")))
	if n > 0.0 and stretch_lines and "line_left" in phone:
		phone.set("line_left", maxf(float(phone.get("line_left")), n + 0.3))


# ---------------- per frame ----------------

func _process(dt: float) -> void:
	_poll_phone()
	tick(dt)


## Advance by dt (headless tests call this): line clock, following the speaker, music duck.
func tick(dt: float) -> void:
	if current_id != "":
		_left -= dt
		var playing := (_flat != null and _flat.playing) or (_pos != null and _pos.playing)
		if _left <= 0.0 or (not playing and _left < 0.5 and is_inside_tree() and not get_tree().paused):
			stop()
	if _follow != null:
		if is_instance_valid(_follow) and _follow.is_inside_tree():
			_pos.global_position = _follow.global_position + Vector3(0, 1.6, 0)
		else:
			_follow = null
	var goal := DUCK_DB if current_id != "" else 0.0
	_duck_db = move_toward(_duck_db, goal, DUCK_SPEED * dt)
	if _duck != null:
		_duck.volume_db = _duck_db


func duck_db() -> float:
	return _duck_db


func _in_car() -> bool:
	if in_car_fn.is_valid():
		return bool(in_car_fn.call())
	if game != null and is_instance_valid(game) and game.has_method("player_in_vehicle"):
		return bool(game.call("player_in_vehicle"))
	if missions != null and is_instance_valid(missions) and missions.has_method("_in_vehicle"):
		return bool(missions.call("_in_vehicle"))
	return false


func _speaker_node(id: String) -> Node3D:
	if speaker_node_fn.is_valid():
		var n = speaker_node_fn.call(id)
		return n if n is Node3D and is_instance_valid(n) else null
	if director != null and is_instance_valid(director):
		var f = director.get("figures")
		if f is Dictionary and f.has(id) and f[id] is Node3D and is_instance_valid(f[id]):
			return f[id]
	return null


# ---------------- buses ----------------

## Make Voices (if settings.gd has not), Phone and VoiceCar (both sending to Voices). Safe to call twice.
static func ensure_buses() -> void:
	if AudioServer.get_bus_index(VOICE_BUS) == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, VOICE_BUS)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	if AudioServer.get_bus_index(PHONE_BUS) == -1:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, PHONE_BUS)
		AudioServer.set_bus_send(i, VOICE_BUS)
		var bp := AudioEffectBandPassFilter.new()
		bp.cutoff_hz = 1010.0          # geometric middle of 300..3400 Hz
		bp.resonance = 0.35            # wide
		AudioServer.add_bus_effect(i, bp)
		var hp := AudioEffectHighPassFilter.new()
		hp.cutoff_hz = 300.0
		AudioServer.add_bus_effect(i, hp)
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 3400.0
		AudioServer.add_bus_effect(i, lp)
		var amp := AudioEffectAmplify.new()
		amp.volume_db = 3.0            # the filters take some level away
		AudioServer.add_bus_effect(i, amp)
	if AudioServer.get_bus_index(CAR_BUS) == -1:
		AudioServer.add_bus()
		var j := AudioServer.bus_count - 1
		AudioServer.set_bus_name(j, CAR_BUS)
		AudioServer.set_bus_send(j, VOICE_BUS)
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.12
		rv.damping = 0.85
		rv.spread = 0.3
		rv.predelay_msec = 6.0
		rv.predelay_feedback = 0.1
		rv.hipass = 0.2
		rv.dry = 1.0
		rv.wet = 0.14
		AudioServer.add_bus_effect(j, rv)
	var m := AudioServer.get_bus_index(MUSIC_BUS)
	if m != -1:
		for k in AudioServer.get_bus_effect_count(m):
			if AudioServer.get_bus_effect(m, k).resource_name == "VoiceDuck":
				return
		var duck := AudioEffectAmplify.new()
		duck.resource_name = "VoiceDuck"
		duck.volume_db = 0.0
		AudioServer.add_bus_effect(m, duck)


static func _find_duck() -> AudioEffectAmplify:
	var m := AudioServer.get_bus_index(MUSIC_BUS)
	if m == -1:
		return null
	for k in AudioServer.get_bus_effect_count(m):
		var e := AudioServer.get_bus_effect(m, k)
		if e is AudioEffectAmplify and e.resource_name == "VoiceDuck":
			return e
	return null
