extends Node
## The mission system, written as data (roadmap 1.5.0 "Story"). Every mission is a JSON file in data/missions/
## (format in docs/MISSIONS.md): a list of steps (goto, drive_to, pickup, deliver, wait, say, phone_text, timer,
## set_time, spawn_marker, checkpoint, payout, fail_if ...). This node runs one mission at a time, checks its
## triggers a few times a second (frame budget: 0.5 ms CPU), keeps the money, restarts from the last checkpoint
## after a fail, and saves progress to the story slot (scripts/settings.gd) after every checkpoint and mission.
##
## ============================== INTEGRATION (main.gd) ==============================
## (Line numbers are main.gd as of 20 Dec 2026 17:17. The engine runs headless with game == null for tests.)
## 1. Top of main.gd, with the other preloads (main.gd:2-3):
##        const Missions = preload("res://scripts/missions.gd")
##    and with the fields (after main.gd:104 `var autotest`):
##        var missions: Node = null
## 2. In _ready(), AFTER _setup_ui() (makes `hud`, `minimap`), after `daynight` exists, and AFTER the on-foot
##    module (player / interact / car_entry), the director and the phone are made (the engine looks them up by
##    field name every time, so order only matters for the first frame):
##        missions = Missions.new()
##        missions.name = "Missions"
##        add_child(missions)
##        missions.setup(self)    # loads data/missions/*.json + data/story/*.json, adds input actions, loads
##                                # story slot 1, adds its HUD (scripts/mission_ui.gd) under `hud`
## 3. _unhandled_input(), main.gd:1224-1226: after `elif not playing: return` and after the director's
##    `elif director != null and director.active: return` (director.gd INTEGRATION 4), BEFORE `elif ... "aerial"`:
##        elif missions != null and missions.handle_input(e):
##            pass
## 4. _show_menu(), main.gd:1180: first line   if missions: missions.abort(false)
##    _start(i) needs nothing: side jobs (and the next story mission) are offered wherever the player goes.
## 5. scripts/minimap.gd _draw(), after the traffic loop (minimap.gd:71) and BEFORE
##    `draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)` (minimap.gd:72):
##        var ms = game.get("missions")
##        if ms != null:
##            for mk in ms.get_map_markers():           # cached Array: rebuilt only when something changes
##                draw_circle(mk.pos - Vector2(cp.x, cp.z), 26.0 if mk.goal else 18.0, mk.color)
##            for pq in ms.patrol_positions():          # The Cone's scripted patrol car, if one is driving
##                draw_circle(pq - Vector2(cp.x, cp.z), 14.0, Color(0.2, 0.4, 1.0))
##    The big map (scripts/bigmap.gd) can draw the same two lists in its own world-to-map transform.
## 6. Optional hooks; each is used if main defines it (they win over everything in step 8):
##        func player_position() -> Vector3       func player_in_vehicle() -> bool
##        func player_car_destroyed() -> bool     (no car damage model yet: without it "car_destroyed" never fires)
##    Existing main.gd members the engine uses: playing, waiting_spawn (no ticking on the menu or the load
##    screen), car, cam, hud, daynight (hour, set_hour), set_destination(Vector2|null, label) (sat nav to each goal,
##    cleared on pass / fail / give-up; walking goals clear it), snap_car_to_road(Vector2, 6) (restart < 800 m
##    away; falls back to a full spawn if no road is found) and _spawn_at(Vector2) (farther restarts and every
##    story-menu start; the engine waits for waiting_spawn to go false before it puts the player on foot, so
##    main's own `car_entry.start_in_car()` at the end of a spawn (player.gd INTEGRATION 3) is fine), and
##    nearest_road(Vector2, 1) (road heights for the patrol car).
## Input actions added here if missing (rebindable through the input map, never read as raw keys):
##    "mission_start" (J / pad left shoulder; pad X is interact's): start the job whose circle you are stopped in;
##                    retry from the checkpoint after a fail; with a phone open, sat nav to the nearest job
##    "mission_abandon" (Backspace / pad d-pad down): give up the current job
##    "phone" (P / pad d-pad right; phone.gd makes the same action with the same keys): see step 8, game.phone
## Command-line user args (after `--`): --missions-off (no jobs offered), --mission=<id> (start that job, forced,
## on the first tick after the spawn).
## Headless tests: godot --headless --path . --script res://tools/mission_playtest.gd [-- --only=<id> --verbose]
##                 godot --headless --path . --script res://tools/story_act1_test.gd
##
## ---------- STORY AND ON-FOOT ADDITIONS (1.6.0, story missions 1 to 3) ----------
## 7. Story menu (main.gd's slot buttons are disabled today; enable them and call this new main function):
##        func _start_story(slot_n: int, fresh: bool) -> void:
##            _release_stream_hold()
##            traffic.clear()
##            menu.visible = false
##            hud.visible = true
##            playing = true                  # tiles only stream while playing
##            load_t = 0.0
##            load_bar.value = 0.0
##            place_lbl.text = "Story"
##            var ok: bool = missions.new_story(slot_n) if fresh else missions.continue_story(slot_n)
##            if not ok:                      # the story is finished: free roam, keeping that slot's money
##                _start(0)
##    new_story(n) wipes slot n and plays story_01 from its spawn; continue_story(n) resumes the saved checkpoint,
##    or starts the next chapter at its start circle. Both always do a load-screen spawn (_spawn_at), which
##    unfreezes the car when the tiles are in. Free-roam side jobs pay into the slot last used (default 1).
##    Between missions the next story mission (its "chapter" = save.mission + 1) is offered on the map like a
##    side job, in the story colour: stop in its circle and press J.
##    Settings.slot_summary(n) gives the button text.
## 8. Other modules are found by field name on `game`, each optional (headless: all absent):
##        game.player      (player.gd)    position and velocity when on foot
##        game.car_entry   (car_entry.gd) driving() = in a car; start_on_foot(pos, yaw) / start_in_car() are
##                                        called for a story "spawn" and for checkpoint restarts
##        game.on_foot     (bool field)   used instead of car_entry.driving() if main defines it
##        game.interact    (interact.gd)  prompts for "interact", "carry", "load_vehicle" (its own key, E / pad X),
##                                        bag and hands; without it those steps complete on arrival after "hold" s
##        game.director    (director.gd)  plays "scene" steps (await of play()'s done signal); without it the
##                                        scene's say cues play as subtitles for their length
##        game.phone       (phone.gd)     phone_call steps ring there (phone.phone_call(from, lines, on_end));
##                                        phone_text steps go to phone.text(from, text) directly, and the HUD's own
##                                        toast is skipped. Do NOT also connect missions.phone_text to phone.text
##                                        (texts would arrive twice). The "phone" key: while phone.gd rings or
##                                        talks, or while phone.toggle_with_action is true (its default), the press
##                                        is phone.gd's and missions' job list stays shut; set
##                                        phone.toggle_with_action = false to use missions' list (texts and
##                                        nearby jobs) as the phone screen instead. Either way, J with a phone open
##                                        sets the sat nav to the nearest job.
##        game.spawn_mission_vehicle(id: String, style: String, pos: Vector3, yaw: float)   optional method, for
##                                        "spawn_vehicle" steps (Mags's van); without it the player's car does it
## 9. The scripted patrol car ("patrol" steps) is a visual only (CarModel body added under `game`, no physics, no
##    collision, freed when the patrol stops or the mission ends), moved every frame by this node; nothing to
##    wire beyond the minimap blip in step 5 (patrol_positions(): cached Array of Vector2).
## 10. Optional: add ["mission_start", "Start / retry job", [KEY_J], [JOY_BUTTON_LEFT_SHOULDER], []],
##    ["mission_abandon", "Give up job", [KEY_BACKSPACE], [JOY_BUTTON_DPAD_DOWN], []] and
##    ["phone", "Phone", [KEY_P], [JOY_BUTTON_DPAD_RIGHT], []] to controls.gd ACTIONS for the rebinding screen.
## 11. Nothing to wire for these (20 Dec 2026, story missions 1 to 3 with their cast):
##    - Director "call" cues reach this engine (connected the first time a scene step plays): a cue with
##      "phone_call": {"from", "lines"} (or name "phone_call" with from/lines on the cue) rings the phone like a
##      non-blocking phone_call step (it rings when the scene ends: phone.gd holds during scenes); "text_ref": id
##      sends that phone text; "remove_cast": [ids] takes those figures away. Skipped scenes still do all three.
##    - Subtitles: while game.director plays a scene the director shows the lines; this engine's own subtitle
##      (a "say" step, a call with no phone) waits and shows after the scene, so no line is ever on screen twice.
##    - Texts scheduled after a mission ("schedule") are kept in the story save ("pending_texts", seconds left)
##      and carry on after quitting and loading.
##    - Side jobs that drive (any goto / drive_to / pickup / deliver step not marked "foot", or "needs_car":
##      true) only start from a car; on foot the prompt says to get in one.
##    - The director's cast figures: "actor" steps place or remove one, and every figure goes when the mission
##      ends (director.clear_cast()).
## New step types (docs/MISSIONS.md): walk_to, interact, carry, load_vehicle, scene, phone_call, patrol,
## patrol_stop, spawn_vehicle, actor. Story data: data/story/scenes_*.json, data/story/texts_*.json (texts by id for
## phone_text "ref", and a schedule of texts sent after a mission passes), data/story/cast.json (names).
##
## ---------- STORY SYSTEMS (2.0.0) ----------
## 12. The story-system step types (docs/MISSIONS.md "Story systems") run in scripts/mission_systems.gd (`sys`),
##    which finds these on `game` by field name, each optional: interiors, boats (Array) + spawn_boat(style, pos,
##    yaw), stealth, ghosts, crews, crew_switch, climb, wanted, police, weapons, car_entry (in_boat(), vehicle).
##    Goal steps gain "vehicle": "boat", "inside": <interior> (a goal without it needs the player outside) and
##    "as": <switch slot id>. Missions gain "challenge" (optional, paid as a bonus) and "fists_only". Guards,
##    ghosts, crews, the switch and mission boats are re-made on a retry or a resumed save (checkpoint "sys").
##    queue_sub(speaker, text, secs) is the public subtitle call (ghosts.gd uses it).
## ===================================================================================

const Figure = preload("res://scripts/figure.gd")
const Settings = preload("res://scripts/settings.gd")
const MissionUI = preload("res://scripts/mission_ui.gd")
const MissionSystems = preload("res://scripts/mission_systems.gd")

signal mission_started(id: String)
signal step_changed(index: int, step: Dictionary)
signal checkpoint_reached(id: String, index: int)
signal mission_passed(id: String, earned: int)
signal mission_failed(id: String, reason: String)
signal subtitle(speaker: String, text: String, seconds: float)
signal phone_text(from: String, text: String)
signal money_changed(money: int)
signal markers_changed()

const DIR := "res://data/missions"
const TICK := 0.2                     # trigger checks five times a second
const SCAN := 1.0                     # nearby-job scan once a second
const OFFER_RANGE := 1500.0           # jobs shown on the map within this distance when idle
const OFFER_MAX := 6
const STOP_SPEED := 4.0               # m/s: "stop" steps need the car slower than this
const START_SPEED := 8.0
const STEP_TYPES := ["say", "phone_text", "goto", "drive_to", "pickup", "deliver", "wait", "timer", "timer_stop",
	"set_time", "spawn_marker", "clear_marker", "checkpoint", "payout", "fail_if", "fail_clear",
	"walk_to", "interact", "carry", "load_vehicle", "scene", "phone_call", "patrol", "patrol_stop", "spawn_vehicle",
	"actor"]
const DRIVE_TYPES := ["goto", "drive_to", "pickup", "deliver"]     # side jobs with one of these (not "foot") need a car
const TEXT_SAVE_EVERY := 10.0         # s: pending texts' clocks are written to the save this often
const GOAL_TYPES := ["goto", "drive_to", "pickup", "deliver", "walk_to", "interact", "carry", "load_vehicle"]
const FOOT_TYPES := ["walk_to", "interact", "carry", "load_vehicle"]     # vehicle defaults to "foot"
const PROMPT_TYPES := ["interact", "carry", "load_vehicle"]             # use game.interact prompts when present
const CUTSCENE_TYPES := ["scene", "phone_call"]                         # timers and fail rules wait while these run
const STORY_DIR := "res://data/story"
const CAST_PATH := "res://data/story/cast.json"
const PATROL_PREFIX := "_p:"          # patrols keep their clock in `timers` so checkpoints and saves carry it
const PATROL_CLOCK := 1000000.0
const COLORS := {"goal": Color(1.0, 0.85, 0.15), "job": Color(0.25, 0.75, 1.0), "taxi": Color(1.0, 0.8, 0.1),
	"parcel": Color(0.95, 0.55, 0.2), "marsh": Color(0.45, 0.85, 0.55), "story": Color(0.95, 0.3, 0.3),
	"marker": Color(0.85, 0.5, 1.0), "closed": Color(0.5, 0.5, 0.55)}

var game: Node = null
var ui: Control = null
var catalog := {}                     # id -> mission Dictionary
var order: Array[String] = []         # ids in file order
var load_errors: Array[String] = []
var slot := 1
var save := {}                        # the story slot's data (Settings.new_save() shape)
var autosave := true
var roaming := false                   # free roam (main.gd says so at every start): a job's checkpoint is not kept over the story's
var roam_point := {}                  # the checkpoint of a free-roam job, kept in the game save (scripts/savegame.gd "job")

# --- the mission being played ---
var active := {}                      # mission Dictionary, {} when free roaming
var state := "idle"                   # idle, running, failed, passed
var step_i := -1
var step_t := 0.0                     # time in the current step
var mission_t := 0.0                  # time since the mission (or the retry) started
var flags := {}                       # carry state: name -> count
var timers := {}                      # name -> {"left": s, "fail": text}
var fail_rules := {}                  # car_destroyed, left_area {x,z,radius,text}, on_foot
var markers := {}                     # id -> {"pos": Vector2, "label", "color", "goal": bool}
var earned := 0                       # money paid out in this mission so far
var fail_reason := ""
var last_result := {}                 # {"id", "passed", "earned", "time"} of the last finished mission
var objective := ""
var goal := {}                        # current goal step, {} if none
var cp := {"step": -1, "flags": {}, "timers": {}, "money": 0, "earned": 0, "pos": Vector2.INF}
var last_goal_pos := Vector2.INF
var _goal_entered_t := 0.0

# --- subtitles (queued so dialogue can run while the player drives) ---
var _subs: Array = []
var _sub_t := 0.0
var sub_now := {}                     # {"speaker", "text"} on screen, or {}

# --- jobs on offer when idle ---
var offers: Array = []                # mission dicts near the player, nearest first
var offer_here := {}                  # the job whose start circle the player is in
var phone_open := false
var _map_cache: Array = []
var _map_dirty := true
var _acc := 0.0
var _scan_acc := 0.0
var _auto_start := ""

# --- simulated player for the headless play-tester (used when game == null) ---
var sim_pos := Vector3.ZERO
var sim_speed := 0.0
var sim_in_vehicle := true
var sim_destroyed := false
var sim_hour := 12.0
var sim_in_boat := false              # story systems stand-ins (scripts/mission_systems.gd)
var sim_inside := ""
var sim_as := ""
var sim_alarm := false                # set true: a stealth zone's guards raise the alarm on the next tick
var sim_wanted := 0
var sim_follow_lost := false
var sim_crews := {}
var sim_crews_standing := false       # true: defeat_crew / survive_waves wait (their "time" or "escape" still ends them)
var sys = null                        # MissionSystems: the story-system steps
var _deferred_enter := -1             # step to enter once a load-screen spawn has finished (world steps, retries)

# --- story data and on-foot state ---
var scenes := {}                      # scene id -> director scene Dictionary (data/story/scenes_*.json)
var texts := {}                       # text id -> {"from", "text"} (data/story/texts_*.json)
var text_schedule: Array = []         # [{"after": mission id, "delay": s, "text": text id}]
var cast_names := {}                  # cast id -> short name for subtitles and toasts
var cast_colours := {}                # short name -> "#rrggbb" (cast.json "colour"), for the subtitle name
var _pending_texts: Array = []        # [[seconds left, from, text]], kept in save.pending_texts
var _text_save_t := 0.0
var _subs_held := false               # a director scene is playing: this engine's subtitle waits
var _here_why := ""                   # blocked_reason of offer_here at the last scan (refresh the prompt on change)
var _prompt_id := -1                  # game.interact prompt of the current step, -1 if none
var _prompt_used := false
var _carried_names: Array[String] = []   # items this mission put in the bag or hands (dropped on fail)
var _wait_tok := 0                    # scene / call callbacks carry this, so a late one never ends a newer step
var _cut_done := false                # the current scene or call has finished
var _cut_len := 0.0                   # fallback length of the current scene or call (no director / phone)
var _patrol_rt := {}                  # patrol id -> {"pts": PackedVector2Array, "cum": PackedFloat32Array, "len", "speed", "loop", "node", "i"}
var _patrol_cache: Array = []
static var _patrol_mats := {}
var _from_menu := false               # new_story / continue_story: always do a full load-screen spawn
var _pending_seat: Array = []         # [on_foot, Vector2 pos, heading rad]: applied when a load-screen spawn ends
var _td: Array = []                   # timer_display() result, reused (the HUD reads it every frame)
var _pa_pos := Vector2.ZERO           # _patrol_at() results (no Array per call: it runs every frame)
var _pa_dir := Vector2.UP
var _pa_h := 0.0


func _init() -> void:
	sys = MissionSystems.new(self)


func setup(g: Node) -> void:
	game = g
	_add_actions()
	load_catalog()
	use_slot(slot)
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--mission="):
			_auto_start = a.substr(10)
	if "--missions-off" in args:
		set_process(false)
	if game != null and game.get("hud") != null:
		ui = MissionUI.new()
		ui.name = "MissionUI"
		game.hud.add_child(ui)
		ui.setup(self)


static func _add_actions() -> void:
	# pad X is interact's (interact.gd / player.gd), so jobs start with the left shoulder button
	for a in [["mission_start", KEY_J, JOY_BUTTON_LEFT_SHOULDER], ["mission_abandon", KEY_BACKSPACE, JOY_BUTTON_DPAD_DOWN],
			["phone", KEY_P, JOY_BUTTON_DPAD_RIGHT]]:
		if InputMap.has_action(a[0]):
			continue
		InputMap.add_action(a[0])
		var k := InputEventKey.new()
		k.physical_keycode = a[1]
		InputMap.action_add_event(a[0], k)
		var j := InputEventJoypadButton.new()
		j.button_index = a[2]
		InputMap.action_add_event(a[0], j)


## Key name for prompts ("J"), from the input map so rebinding shows up.
static func key_for(action: String) -> String:
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				return OS.get_keycode_string((ev as InputEventKey).physical_keycode)
	return "?"


# ---------- loading ----------

## Read every data/missions/*.json (a file holds one mission object, or {"missions": [...]}).
func load_catalog(dir := DIR) -> void:
	catalog.clear()
	order.clear()
	load_errors.clear()
	load_story()
	var files := DirAccess.get_files_at(dir)
	var names: Array = []
	for f in files:
		if f.ends_with(".json"):
			names.append(f)
	names.sort()
	for f in names:
		var txt := FileAccess.get_file_as_string(dir + "/" + f)
		var d = JSON.parse_string(txt)
		if typeof(d) != TYPE_DICTIONARY:
			load_errors.append("%s: not a JSON object" % f)
			continue
		var list: Array = d.missions if d.has("missions") else [d]
		for m in list:
			if typeof(m) != TYPE_DICTIONARY:
				load_errors.append("%s: mission is not an object" % f)
				continue
			var errs := resolve_refs(m)
			errs.append_array(validate(m))
			if not errs.is_empty():
				load_errors.append("%s: %s" % [f, "; ".join(errs)])
				continue
			m["_file"] = f
			add_mission(m)


func add_mission(m: Dictionary) -> void:
	if not catalog.has(m.id):
		order.append(m.id)
	# on-foot steps default to walking
	if m.get("steps") is Array:
		for s in m.steps:
			if s is Dictionary and str(s.get("type", "")) in MissionSystems.TYPES:
				MissionSystems.resolve_step(s)          # x, z from interiors, routes and surfaces (idempotent)
			if s is Dictionary and not s.has("vehicle"):
				var ft := str(s.get("type", ""))
				if ft in FOOT_TYPES or ft in MissionSystems.FOOT:
					s["vehicle"] = "foot"
				elif ft == "boat_to":
					s["vehicle"] = "boat"
	catalog[m.id] = m


## Story data: scenes, texts and the cast's names (data/story). Missing files are fine (side jobs only).
func load_story(dir := STORY_DIR) -> void:
	scenes.clear()
	texts.clear()
	text_schedule.clear()
	cast_names.clear()
	cast_colours.clear()
	if not DirAccess.dir_exists_absolute(dir):
		return
	var names: Array = Array(DirAccess.get_files_at(dir))
	names.sort()
	for f in names:
		if not f.ends_with(".json"):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(dir + "/" + f))
		if typeof(d) != TYPE_DICTIONARY:
			load_errors.append("%s: not a JSON object" % f)
			continue
		if d.get("scenes") is Dictionary:
			for id in d.scenes:
				var sc = d.scenes[id]
				if sc is Dictionary:
					sc["id"] = id
					scenes[id] = sc
		if d.get("texts") is Dictionary:
			for id in d.texts:
				texts[id] = d.texts[id]
		if d.get("schedule") is Array:
			text_schedule.append_array(d.schedule)
		if d.get("cast") is Dictionary:
			for id in d.cast:
				cast_names[id] = str(d.cast[id].get("short", id))
				if Color.html_is_valid(str(d.cast[id].get("colour", ""))):
					cast_colours[cast_names[id]] = str(d.cast[id].colour)


## Fill phone_text {"ref": id} from the texts files, and check scene ids. Returns errors.
func resolve_refs(m: Dictionary) -> PackedStringArray:
	var e := PackedStringArray()
	if not (m.get("steps") is Array):
		return e
	for i in m.steps.size():
		var s = m.steps[i]
		if not (s is Dictionary):
			continue
		var t := str(s.get("type", ""))
		if t == "phone_text" and s.has("ref"):
			var tx = texts.get(str(s.ref))
			if not (tx is Dictionary):
				e.append("step %d: no text %s in data/story" % [i, s.ref])
			else:
				s["from"] = str(tx.get("from", ""))
				s["text"] = str(tx.get("text", ""))
		elif t == "scene" and not scenes.has(str(s.get("id", ""))):
			e.append("step %d: no scene %s in data/story" % [i, s.get("id", "")])
		elif t in MissionSystems.TYPES:
			for er in MissionSystems.resolve_step(s):
				e.append("step %d: %s" % [i, er])
	return e


## Short name for a cast id ("kit" -> "Kit"); other speakers ("Passenger", "Mags") pass through.
func who(id: String) -> String:
	return str(cast_names.get(id, id))


## Schema check (structure only; coordinates against the road network are checked by the play-tester).
static func validate(m: Dictionary) -> PackedStringArray:
	var e := PackedStringArray()
	for k in ["id", "title", "kind", "start", "steps"]:
		if not m.has(k):
			e.append("missing " + k)
	if not e.is_empty():
		return e
	if not (m.kind in ["story", "side"]):
		e.append("kind must be story or side")
	if typeof(m.start) != TYPE_DICTIONARY or not m.start.has("x") or not m.start.has("z"):
		e.append("start needs x and z")
	if m.has("time_window"):
		var w = m.time_window
		if typeof(w) != TYPE_DICTIONARY or not w.has("from") or not w.has("to") \
				or float(w.from) < 0.0 or float(w.from) >= 24.0 or float(w.to) < 0.0 or float(w.to) > 24.0:
			e.append("time_window needs from/to hours 0..24")
	if typeof(m.steps) != TYPE_ARRAY or m.steps.is_empty():
		e.append("steps must be a non-empty array")
		return e
	var carried := {}
	var timers_on := {}
	for i in m.steps.size():
		var s = m.steps[i]
		if typeof(s) != TYPE_DICTIONARY or not s.has("type"):
			e.append("step %d has no type" % i)
			continue
		var t: String = s.type
		if not (t in STEP_TYPES) and not (t in MissionSystems.TYPES):
			e.append("step %d: unknown type %s" % [i, t])
			continue
		if t in MissionSystems.TYPES:
			for er in MissionSystems.resolve_step(s):          # fills x, z from interiors, routes, surfaces
				e.append("step %d: %s" % [i, er])
			MissionSystems.validate_step(t, s, i, e, carried)
		if t in GOAL_TYPES or t in MissionSystems.GOALS:
			if not (s.has("x") and s.has("z")):
				e.append("step %d (%s) needs x and z" % [i, t])
			if s.has("vehicle") and not (s.vehicle in ["any", "car", "foot", "boat"]):
				e.append("step %d: vehicle must be any, car, foot or boat" % i)
		match t:
			"say":
				if not s.has("text"): e.append("step %d: say needs text" % i)
			"phone_text":
				if not (s.has("text") and s.has("from")): e.append("step %d: phone_text needs from and text" % i)
			"drive_to":
				if float(s.get("time", 0)) <= 0.0: e.append("step %d: drive_to needs time > 0" % i)
			"pickup":
				if not s.has("flag"): e.append("step %d: pickup needs flag" % i)
				else: carried[s.flag] = int(carried.get(s.flag, 0)) + int(s.get("count", 1))
			"deliver":
				if not s.has("flag"): e.append("step %d: deliver needs flag" % i)
				elif int(carried.get(s.flag, 0)) <= 0: e.append("step %d: deliver %s with nothing picked up" % [i, s.flag])
				else: carried[s.flag] = int(carried[s.flag]) - 1
			"carry":
				if not s.has("flag"): e.append("step %d: carry needs flag" % i)
				else: carried[s.flag] = int(carried.get(s.flag, 0)) + int(s.get("count", 1))
				if s.has("kind") and not (s.kind in ["bag", "hands"]): e.append("step %d: carry kind must be bag or hands" % i)
			"load_vehicle":
				if not s.has("flag"): e.append("step %d: load_vehicle needs flag" % i)
				elif int(carried.get(s.flag, 0)) < int(s.get("count", 1)): e.append("step %d: load_vehicle %s with nothing carried" % [i, s.flag])
				else: carried[s.flag] = int(carried[s.flag]) - int(s.get("count", 1))
			"scene":
				if not s.has("id"): e.append("step %d: scene needs id" % i)
			"phone_call":
				if not s.has("from") or not (s.get("lines") is Array) or (s.lines as Array).is_empty():
					e.append("step %d: phone_call needs from and lines" % i)
			"patrol":
				if not s.has("id") or not (s.get("path") is Array) or (s.path as Array).size() < 2 or float(s.get("speed", 0)) <= 0.0:
					e.append("step %d: patrol needs id, a path of 2+ [x, z] points and speed > 0" % i)
			"patrol_stop":
				if not s.has("id"): e.append("step %d: patrol_stop needs id" % i)
			"spawn_vehicle":
				if not (s.has("id") and s.has("x") and s.has("z")): e.append("step %d: spawn_vehicle needs id, x, z" % i)
			"actor":
				if not s.has("id") or not (str(s.get("do", "")) in ["place", "remove"]):
					e.append("step %d: actor needs id and do (place or remove)" % i)
				elif str(s.do) == "place" and not (s.has("x") and s.has("z")):
					e.append("step %d: actor place needs x, z" % i)
			"wait":
				if float(s.get("time", 0)) <= 0.0: e.append("step %d: wait needs time > 0" % i)
			"timer":
				if float(s.get("time", 0)) <= 0.0: e.append("step %d: timer needs time > 0" % i)
				timers_on[str(s.get("name", "Time"))] = true
			"timer_stop":
				if not timers_on.has(str(s.get("name", "Time"))): e.append("step %d: timer_stop for a timer never started" % i)
			"set_time":
				if not s.has("hour") or float(s.hour) < 0.0 or float(s.hour) >= 24.0: e.append("step %d: set_time hour 0..24" % i)
			"spawn_marker":
				if not (s.has("id") and s.has("x") and s.has("z")): e.append("step %d: spawn_marker needs id, x, z" % i)
			"clear_marker":
				if not s.has("id"): e.append("step %d: clear_marker needs id" % i)
			"payout":
				if int(s.get("amount", 0)) <= 0: e.append("step %d: payout needs amount > 0" % i)
			"fail_if":
				if s.has("left_area"):
					var a = s.left_area
					if typeof(a) != TYPE_DICTIONARY or not (a.has("x") and a.has("z") and a.has("radius")):
						e.append("step %d: left_area needs x, z, radius" % i)
	if m.get("challenge") is Dictionary:
		MissionSystems.validate_challenge(m.challenge, "challenge: ", e)
	elif m.get("challenge") is Array:
		for c in m.challenge:
			MissionSystems.validate_challenge(c if c is Dictionary else {}, "challenge: ", e)
	for f in carried:
		if int(carried[f]) != 0:
			e.append("flag %s: %d picked up but never delivered" % [f, int(carried[f])])
	return e


# ---------- save slot ----------

func use_slot(n: int) -> void:
	slot = clampi(n, 1, Settings.SLOTS)
	save = Settings.load_slot(slot)
	if save.is_empty():
		save = Settings.new_save()
	_load_pending_texts()
	money_changed.emit(int(save.money))
	if ui:
		ui.refresh_money()
		ui.refresh()


## Story menu "New story" in slot n: wipes that slot, then plays story_01 (or the first chapter) from its spawn.
## main must already have hidden the menu and set playing = true (see INTEGRATION 7).
func new_story(n: int) -> bool:
	abort(false)
	slot = clampi(n, 1, Settings.SLOTS)
	save = Settings.new_save()
	_pending_texts.clear()
	_write_save()
	money_changed.emit(0)
	if ui:
		ui.refresh_money()
	var id := next_story_id()
	if id == "":
		return false
	_from_menu = true
	var ok := start(id, true)
	_from_menu = false
	return ok


## Story menu "Continue" in slot n: the saved checkpoint if there is one, else the next story mission from its
## start. Returns false when there is nothing left to play (main then starts free roam as usual).
func continue_story(n: int) -> bool:
	abort(false)
	use_slot(n)
	_from_menu = true
	var ok := resume_saved()
	if not ok:
		var id := next_story_id()
		ok = id != "" and start(id, true)
	_from_menu = false
	return ok


func money() -> int:
	return int(save.get("money", 0))


func _write_save() -> void:
	_text_save_t = 0.0
	save["pending_texts"] = _pending_texts.duplicate(true)
	if autosave:
		Settings.save_slot(slot, save)


## Texts still to come from the slot (scheduled after a mission, then the game was quit): [[s left, from, text]].
func _load_pending_texts() -> void:
	_pending_texts.clear()
	var p = save.get("pending_texts", [])
	if p is Array:
		for e in p:
			if e is Array and (e as Array).size() >= 3:
				_pending_texts.append([maxf(float(e[0]), 0.0), str(e[1]), str(e[2])])


func _notification(what: int) -> void:
	# quitting: keep the clocks of texts still to come, and the job at its checkpoint
	if what == NOTIFICATION_WM_CLOSE_REQUEST and (not _pending_texts.is_empty() or not active.is_empty() and not roaming):
		note_point()
		_write_save()


# ---------- public control ----------

## Can this mission start now? "" if yes, else the reason for the prompt. for_start false leaves out what the
## player can fix on the spot (being in a car), for the map colours.
func blocked_reason(m: Dictionary, for_start := true) -> String:
	if state == "running":
		return "Finish the job you're on first"
	if m.has("time_window") and not in_window(hour(), float(m.time_window.from), float(m.time_window.to)):
		return "%s only works from %s to %s" % [m.get("giver", "This job"), _hh(float(m.time_window.from)), _hh(float(m.time_window.to))]
	if for_start and sys.in_aircraft():
		return "Get out of the aircraft to start this job"
	if for_start and needs_car(m) and not _in_vehicle():
		return "Get in a car to start this job"
	return ""


## A side job that drives (taxi, parcels, marsh runs) starts only from a car: "needs_car" in the file, or any
## goto / drive_to / pickup / deliver step that is not "foot" (no vehicle given means "any"). Story missions
## never (they put the player where they need to be).
static func needs_car(m: Dictionary) -> bool:
	if m.has("needs_car"):
		return bool(m.needs_car)
	if str(m.get("kind", "")) != "side" or not (m.get("steps") is Array):
		return false
	for s in m.steps:
		if s is Dictionary and str(s.get("type", "")) in DRIVE_TYPES and str(s.get("vehicle", "any")) != "foot":
			return true
	return false


static func in_window(h: float, from: float, to: float) -> bool:
	h = fposmod(h, 24.0)
	if from <= to:
		return h >= from and h < to
	return h >= from or h < to


static func _hh(h: float) -> String:
	var m := int(round(fposmod(h, 24.0) * 60.0))
	return "%02d:%02d" % [(m / 60) % 24, m % 60]


func start(id: String, force := false) -> bool:
	if not catalog.has(id):
		push_warning("missions: no mission " + id)
		return false
	var m: Dictionary = catalog[id]
	if not force and blocked_reason(m) != "":
		return false
	_keep_point({})
	_begin(m)
	if m.get("spawn") is Dictionary:
		_place_start(m.spawn)
	elif _from_menu:
		# from the story menu with no spawn of its own: in the car at the start circle
		var sp := Vector2(float(m.start.x), float(m.start.z))
		_seat(false, sp, 0.0, _respawn(sp))
	mission_started.emit(id)
	_torch_hint(m)
	_enter(0)                     # a step that puts people or boats in the world waits for a load-screen spawn
	return true


## Night stealth jobs (2.0.0 owner request 3, "should make buying the torch worthwhile"): in story mode without a
## torch, Kit texts where to buy one (scripts/shop.gd). Needs main's inventory, so headless tests never see it.
func _torch_hint(m: Dictionary) -> void:
	if game == null or str(m.get("kind", "")) != "story":
		return
	var iv = game.get("inventory")
	if iv == null or not bool(iv.get("story_mode")) or not iv.has_method("has_item") or iv.has_item("torch"):
		return
	var hour := -1.0
	var stealth := false
	for s in m.get("steps", []):
		if not (s is Dictionary):
			continue
		var ty := str(s.get("type", ""))
		if ty == "set_time" and hour < 0.0:
			hour = float(s.get("hour", 12.0))
		elif ty == "stealth_zone":
			stealth = true
	if stealth and (hour >= 19.5 or (hour >= 0.0 and hour < 5.5)):
		_text("Kit", "Dark one tonight. Grab a torch first: Lantern & Lever Hardware on South Eastern Road, Strood.")


## The next story mission to offer: chapter save.mission + 1 (not yet passed), or "".
func next_story_id() -> String:
	var want := int(save.get("mission", 0)) + 1
	for id in order:
		var m: Dictionary = catalog[id]
		if m.kind == "story" and int(m.get("chapter", 0)) == want and not (id in save.get("done", [])):
			return id
	return ""


## A story mission's opening position: {"x", "z", "heading" (deg, 0 = north), "on_foot", "car": {"x", "z"}}.
## With a "heading" of its own the car stands exactly there; without one it goes to the nearest road, which can be
## the wrong one (at Strood station the nearest road lies across the railway).
var _exact_car := {}
func _place_start(sp: Dictionary) -> void:
	var p := Vector2(float(sp.get("x", 0.0)), float(sp.get("z", 0.0)))
	var on_foot := bool(sp.get("on_foot", false))
	if game == null:
		sim_pos = Vector3(p.x, 0.0, p.y)
		sim_speed = 0.0
		sim_in_vehicle = not on_foot
		sim_destroyed = false
		return
	var c: Dictionary = sp.get("car", {})
	_exact_car = c if c.has("heading") else {}
	var loading := _respawn(Vector2(float(c.get("x", p.x)), float(c.get("z", p.y))))
	_seat(on_foot, p, deg_to_rad(float(sp.get("heading", 0.0))), loading)


## Put the player on foot at p (heading in the player's yaw: 0 faces north, +90 deg faces west) or in the car.
## After a load-screen spawn this waits until the spawn has finished, because main's spawn-finished code calls
## car_entry.start_in_car() and would otherwise undo an on-foot start.
func _seat(on_foot: bool, p: Vector2, heading: float, deferred: bool) -> void:
	if game == null:
		return
	if deferred:
		_pending_seat = [on_foot, p, heading]
		return
	_pending_seat = []
	var ce = game.get("car_entry")
	if ce == null:
		return
	if not _exact_car.is_empty():
		var c := _exact_car
		_exact_car = {}
		var at := Vector2(float(c.x), float(c.z))
		var yaw := deg_to_rad(float(c.heading))
		var body = game.get("car")
		if body != null and body.has_method("place"):
			body.place(Vector3(at.x, Terrain.ground(at.x, at.y) + 0.65, at.y), Vector3(-sin(yaw), 0.0, -cos(yaw)))
	if on_foot and ce.has_method("start_on_foot"):
		p = _clear_of_car(p)
		ce.start_on_foot(Vector3(p.x, Terrain.ground(p.x, p.y), p.y), heading)
	elif not on_foot and ce.has_method("start_in_car"):
		ce.start_in_car()


## p, or a step to the side of it when the player's car stands there.
func _clear_of_car(p: Vector2) -> Vector2:
	var body = game.get("car")
	if not (body is Node3D) or not (body as Node3D).is_inside_tree():
		return p
	var at := (body as Node3D).global_transform
	for o in [Vector2.ZERO, Vector2(2.5, 0.0), Vector2(-2.5, 0.0), Vector2(0.0, 2.5), Vector2(0.0, -2.5)]:
		var q := at.affine_inverse() * Vector3(p.x + o.x, at.origin.y, p.y + o.y)
		if absf(q.x) > 1.6 or absf(q.z) > 3.2:
			return p + o
	return p


func _begin(m: Dictionary) -> void:
	active = m
	state = "running"
	flags = {}
	timers = {}
	fail_rules = m.get("fail", {}).duplicate(true)
	markers.clear()
	earned = 0
	fail_reason = ""
	mission_t = 0.0
	_subs.clear()
	sub_now = {}
	_sub_t = 0.0
	offer_here = {}
	last_result = {}
	last_goal_pos = Vector2(float(m.start.x), float(m.start.z))
	cp = {"step": -1, "flags": {}, "timers": {}, "money": money(), "earned": 0, "pos": last_goal_pos,
		"rules": fail_rules.duplicate(true), "markers": {}}
	_deferred_enter = -1
	sys.begin(m)
	_map_dirty = true
	Figure.request_cast(_people_of(m))


## The models of the people of the mission that has ended, unless another one has begun meanwhile.
func _drop_stage() -> void:
	if active.is_empty():
		Figure.drop_stage()


## Cast ids that a mission's steps and scenes bring on (figure.gd has their models read before they are wanted).
func _people_of(m: Dictionary) -> Array:
	var ids := {}
	for s in m.get("steps", []):
		if str(s.get("type", "")) == "actor":
			ids[str(s.get("id", ""))] = true
		elif str(s.get("type", "")) in ["spawn_crew", "survive_waves", "chase"]:
			ids[str(s.get("crew", ""))] = true
			for c in s.get("members", []):
				ids[str(c)] = true
		elif str(s.get("type", "")) == "scene":
			for c in (scenes.get(str(s.get("id", "")), {}) as Dictionary).get("cues", []):
				if c is Dictionary and c.has("actor"):
					ids[str(c.actor)] = true
	return ids.keys()


## Give up. Money already paid out is kept; the job is not recorded as done. abort(false): leaving for the menu, the job
## stays at its last checkpoint and Continue or the story slot goes on with it.
func abort(count_as_fail := true) -> void:
	if active.is_empty():
		return
	if count_as_fail and state == "running":
		save.stats.failed = int(save.stats.get("failed", 0)) + 1
	if count_as_fail:
		_keep_point({})
	else:
		note_point()
	_write_save()
	_finish_cleanup()


## The last checkpoint of the job in this mode (story or free roam), {} if there is none.
func resume_point() -> Dictionary:
	return roam_point if roaming else save.get("resume", {})


func _keep_point(p: Dictionary) -> void:
	if roaming:
		roam_point = p
	else:
		save["resume"] = p


## Before the game is saved or left: the checkpoint takes the money and the hour of now (what was bought or fined since is
## not given back, what the job has paid since will be paid again).
func note_point() -> void:
	var p := resume_point()
	if active.is_empty() or str(p.get("id", "")) != str(active.id):
		return
	p["money"] = maxi(0, money() - maxi(0, earned - int(cp.earned)))
	p["hour"] = snappedf(hour(), 0.001)


## scripts/savegame.gd, while a job is on: the story's slot is written with the game save.
func note_save() -> void:
	if active.is_empty():
		return
	note_point()
	if not roaming:
		_write_save()


## Continue: go on with the job at checkpoint r. main.gd has put the car, the kit and the hour of the save back first.
func go_on(r: Dictionary) -> bool:
	r = r.duplicate(true)
	if not r.has("at"):               # written by 2.7.1 or earlier: what was spent after the checkpoint stays spent
		r["money"] = mini(int(r.get("money", money())), money())
	if roaming and str(save.get("resume", {}).get("id", "")) == str(r.get("id", "")) and not save.resume.has("at"):
		save["resume"] = {}           # 2.7.1 kept a free-roam job's checkpoint in the story's place
	_from_menu = true
	var ok := resume_saved(r)
	_from_menu = false
	return ok


## The step index of checkpoint r in the missions of this release (an update may have moved it), -1 if it is not there.
func checkpoint_of(r: Dictionary) -> int:
	if r.is_empty() or not catalog.has(str(r.get("id", ""))):
		return -1
	var steps: Array = catalog[str(r.id)].steps
	var at := int(r.get("step", -1))
	var nm := str(r.get("name", ""))
	if at >= 0 and at < steps.size() and str(steps[at].type) == "checkpoint" and (nm == "" or nm == str(steps[at].get("name", ""))):
		return at
	var before := -1
	for i in steps.size():
		if str(steps[i].type) == "checkpoint":
			if nm != "" and nm == str(steps[i].get("name", "")):
				return i
			if i <= at:
				before = i
	return before


## After a fail: carry on from the last checkpoint (or the start if there was none).
func retry() -> bool:
	if state != "failed" or active.is_empty():
		return false
	state = "running"
	fail_reason = ""
	flags = cp.flags.duplicate(true)
	timers = cp.timers.duplicate(true)
	fail_rules = cp.rules.duplicate(true)
	earned = int(cp.earned)
	_set_money(int(cp.money))
	_subs.clear()
	sub_now = {}
	mission_t = 0.0
	markers = cp.markers.duplicate(true)
	_map_dirty = true
	_sync_patrols()
	var snap: Dictionary = cp.get("sys", {})
	var cps: Dictionary = active.steps[int(cp.step)] if int(cp.step) >= 0 and int(cp.step) < active.steps.size() else {}
	sys.on_retry(snap, str(cps.get("boat", "")))
	var p: Vector2 = cp.pos
	var own: Dictionary = cps.get("car", {})
	_exact_car = own if own.has("heading") else {}      # a checkpoint that says where the car stands ("car": x, z, heading)
	if int(cp.step) < 0 and active.get("spawn") is Dictionary:
		_place_start(active.spawn)          # no checkpoint yet: back to the mission's own opening position
	elif p != Vector2.INF and str(snap.get("inside", "")) != "":
		_seat(true, p, 0.0, _respawn(p))   # inside an interior: on foot at the street, then back in through the door
	elif p != Vector2.INF:
		_restart_on_foot(int(cp.step), p, _respawn(p))
	mission_started.emit(active.id)
	if game == null or sys.world_ready():
		sys.apply_restore()       # guards, crews, ghosts, the switch and boats back as at the checkpoint
	_enter(int(cp.step) + 1)      # else they go back in on the first tick after the restart's spawn
	return true


## Resume a mission saved at a checkpoint (story continue). Returns false if nothing to resume.
func resume_saved(r: Dictionary = {}) -> bool:
	if r.is_empty():
		r = resume_point()
	var at := checkpoint_of(r)
	if at < 0:
		return false
	var moved := at - int(r.get("step", at))
	if moved != 0:                    # an update has put steps in or taken some out: what points at a step moves with it
		r = r.duplicate(true)
		r["step"] = at
		var spans = r.get("sys", {}).get("spans", {})
		for k in spans:
			spans[k] = int(spans[k]) + moved
		for n in r.get("timers", {}):
			if r.timers[n].has("step"):
				r.timers[n]["step"] = int(r.timers[n].step) + moved
	_keep_point(r)
	_begin(catalog[str(r.id)])
	if r.has("hour"):
		_set_hour(float(r.hour))
	var rules: Dictionary = r.get("rules", fail_rules)
	var mk := {}
	var saved_mk: Dictionary = r.get("markers", {})
	for id in saved_mk:
		var a: Array = saved_mk[id]
		mk[id] = {"pos": Vector2(float(a[0]), float(a[1])), "label": str(a[2]), "color": Color(str(a[3])), "goal": false}
	cp = {"step": int(r.step), "flags": _int_values(r.get("flags", {})), "timers": r.get("timers", {}).duplicate(true),
		"money": int(r.get("money", money())), "earned": int(r.get("earned", 0)),
		"pos": Vector2(float(r.get("x", active.start.x)), float(r.get("z", active.start.z))),
		"rules": rules.duplicate(true), "markers": mk, "sys": r.get("sys", {})}
	state = "failed"            # reuse the retry path: restore the checkpoint snapshot and go on from it
	return retry()


static func _int_values(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[k] = int(d[k])
	return out


func handle_input(e: InputEvent) -> bool:
	var ph = game.get("phone") if game != null else null
	if e.is_action_pressed("phone"):
		# phone.gd polls the same action itself: while it rings or talks, or while it owns open/close, the press is
		# its, and this job list stays shut (so one press never opens two phones)
		if ph != null and (ph.get("toggle_with_action") == true or (ph.has_method("busy") and ph.busy())):
			return false
		phone_open = not phone_open
		if ui: ui.refresh_phone()
		return true
	if e.is_action_pressed("mission_abandon") and not active.is_empty():
		abort(true)
		return true
	if e.is_action_pressed("mission_start"):
		if state == "failed":
			retry()
			return true
		var open: bool = phone_open or (ph != null and ph.get("is_open") == true)
		if open and active.is_empty() and offer_here.is_empty() and not offers.is_empty() and game != null and game.has_method("set_destination"):
			var o: Dictionary = offers[0]
			game.set_destination(Vector2(float(o.start.x), float(o.start.z)), o.title)
			phone_open = false
			if ui: ui.refresh_phone()
			return true
		if active.is_empty() and not offer_here.is_empty():
			var why := blocked_reason(offer_here)
			if why == "":
				start(offer_here.id)
			elif ui:
				ui.flash(why)
			return true
	return false


# ---------- running ----------

func _process(dt: float) -> void:
	if game != null and (game.get("playing") != true or game.get("waiting_spawn") == true):
		return            # menus, and the loading screen after a checkpoint restart, do not eat the clock
	if not _pending_seat.is_empty():
		# the load-screen spawn has finished (main ran first this frame and seated the player in the car)
		var body = game.get("car")
		var hurt: float = float(body.damage) if body != null and body.get("damage") != null else 0.0
		_seat(bool(_pending_seat[0]), _pending_seat[1], float(_pending_seat[2]), false)
		if hurt > 0.0:
			body.damage = hurt        # Continue gave the car its damage; placing it mends it
	if _auto_start != "" and catalog.has(_auto_start):
		start(_auto_start, true)
		_auto_start = ""
	tick(dt)
	if state == "running":
		sys.frame(dt)
	if not _patrol_rt.is_empty():
		_move_patrol_nodes()


## Advance by dt seconds. Called every frame; the work runs at TICK rate (the play-tester calls it directly).
func tick(dt: float) -> void:
	_update_subs(dt)
	if not _pending_texts.is_empty():
		_tick_texts(dt)
	_acc += dt
	_scan_acc += dt
	if _scan_acc >= SCAN:
		_scan_acc = 0.0
		if active.is_empty():
			_scan_offers()
	if _acc < TICK:
		return
	var step := _acc
	_acc = 0.0
	if state != "running":
		return
	if sys.restore_pending() and sys.world_ready():
		sys.apply_restore()
	if _deferred_enter >= 0:
		if not sys.world_ready():
			return
		var di := _deferred_enter
		_deferred_enter = -1
		_enter(di)
		return
	mission_t += step
	step_t += step
	if _in_cutscene():
		_run_step()           # a scene or a call: the clocks, patrols and fail rules wait for it
		return
	var ran_out := ""
	for n in timers:
		var tm: Dictionary = timers[n]
		tm.left = float(tm.left) - step
		if float(tm.left) <= 0.0 and ran_out == "":
			ran_out = str(tm.get("fail", "Out of time"))
	if ran_out != "":
		fail(ran_out)
		return
	if not _patrol_rt.is_empty() and _check_patrols():
		return
	sys.tick(step)
	if state != "running":
		return
	if _check_fails():
		return
	_run_step()


func _in_cutscene() -> bool:
	return step_i >= 0 and step_i < active.steps.size() and str(active.steps[step_i].type) in CUTSCENE_TYPES


func _check_fails() -> bool:
	if bool(fail_rules.get("car_destroyed", false)) and _car_destroyed():
		fail("The car is wrecked")
		return true
	if fail_rules.has("left_area"):
		var a: Dictionary = fail_rules.left_area
		var p := _pos2()
		if p.distance_to(Vector2(float(a.x), float(a.z))) > float(a.radius):
			fail(str(a.get("text", "You left the area")))
			return true
	if bool(fail_rules.get("on_foot", false)) and not _in_vehicle():
		fail("You left the car")
		return true
	return false


func _enter(i: int) -> void:
	step_i = i
	step_t = 0.0
	_goal_entered_t = 0.0
	if i >= active.steps.size():
		_pass()
		return
	var s: Dictionary = active.steps[i]
	if sys.handles(str(s.type)):
		if game != null and str(s.type) in MissionSystems.WORLD and not sys.world_ready():
			_deferred_enter = i       # people and boats wait for a load-screen spawn to finish
			return
		step_changed.emit(i, s)
		if sys.enter(s, i) == MissionSystems.BLOCK or state != "running" or step_i != i:
			return
		_enter(i + 1)
		return
	step_changed.emit(i, s)
	# instant steps run straight away and move on; goal and wait steps stay until their trigger
	match str(s.type):
		"say":
			# "phone": true -> the speaker is on the phone (voice_player.gd plays it through the phone filter)
			_queue_sub(str(s.get("speaker", "")), str(s.text), float(s.get("time", 3.5)), bool(s.get("phone", false)))
			if bool(s.get("block", false)):
				_set_objective(str(s.get("label", objective)))
				return
		"phone_text":
			_text(str(s.from), str(s.text))
		"timer":
			timers[str(s.get("name", "Time"))] = {"left": float(s.time), "fail": str(s.get("fail_text", "Out of time")),
				"total": float(s.time)}
		"timer_stop":
			timers.erase(str(s.get("name", "Time")))
		"set_time":
			_set_hour(float(s.hour))
		"spawn_marker":
			markers[str(s.id)] = {"pos": Vector2(float(s.x), float(s.z)), "label": str(s.get("label", "")),
				"color": Color(str(s.get("color", "#d880ff"))), "goal": false}
			_map_dirty = true
			markers_changed.emit()
		"clear_marker":
			markers.erase(str(s.id))
			_map_dirty = true
			markers_changed.emit()
		"checkpoint":
			_checkpoint(s)
		"payout":
			earned += int(s.amount)
			_set_money(money() + int(s.amount))
			if ui: ui.flash("+£%d %s" % [int(s.amount), str(s.get("label", ""))])
		"fail_if":
			for k in ["car_destroyed", "on_foot", "left_area"]:
				if s.has(k):
					fail_rules[k] = s[k]
		"fail_clear":
			fail_rules.clear()
		"wait":
			_set_objective(str(s.get("label", objective)))
			return
		"goto", "drive_to", "pickup", "deliver", "walk_to":
			_set_goal(s)
			if str(s.type) == "drive_to":
				timers["_leg"] = {"left": float(s.time), "fail": str(s.get("fail_text", "Too slow")), "total": float(s.time)}
			return
		"interact", "carry", "load_vehicle":
			_set_goal(s)
			_add_prompt(goal)
			return
		"scene":
			_play_scene(s)
			return
		"phone_call":
			if _start_call(s):
				return
		"patrol":
			timers[PATROL_PREFIX + str(s.id)] = {"left": PATROL_CLOCK, "total": PATROL_CLOCK, "fail": "", "step": i}
			_sync_patrols()
		"patrol_stop":
			timers.erase(PATROL_PREFIX + str(s.id))
			_sync_patrols()
		"spawn_vehicle":
			if game != null and game.has_method("spawn_mission_vehicle"):
				var x := float(s.x)
				var z := float(s.z)
				game.spawn_mission_vehicle(str(s.id), str(s.get("style", "van")), Vector3(x, Terrain.ground(x, z), z),
					deg_to_rad(float(s.get("heading", 0.0))))
		"actor":
			var dir := _dir()
			if dir != null:
				if str(s.do) == "remove" and dir.has_method("despawn_cast"):
					dir.despawn_cast(str(s.id))
				elif str(s.do) == "place" and dir.has_method("spawn_cast"):
					var ax := float(s.x)
					var az := float(s.z)
					dir.spawn_cast(str(s.id), Transform3D(Basis(Vector3.UP, deg_to_rad(float(s.get("heading", 0.0)))),
						Vector3(ax, dir.floor_y(ax, az) if dir.has_method("floor_y") else Terrain.ground(ax, az), az)))
	_enter(i + 1)


func _run_step() -> void:
	if step_i < 0 or step_i >= active.steps.size():
		return
	var s: Dictionary = active.steps[step_i]
	if sys.handles(str(s.type)):
		var i := step_i
		if sys.run(s, TICK) and state == "running" and step_i == i:
			_sys_done(s)
		return
	match str(s.type):
		"wait":
			if step_t >= float(s.time):
				_enter(step_i + 1)
		"say":
			if step_t >= float(s.get("time", 3.5)):
				_enter(step_i + 1)
		"scene", "phone_call":
			if _cut_done or (_cut_len > 0.0 and step_t >= _cut_len):
				_enter(step_i + 1)
		"interact", "carry", "load_vehicle":
			var g: Dictionary = goal if not goal.is_empty() else s
			if _prompt_id >= 0:
				if _prompt_used:          # the interact module ran the prompt (and its hold bar)
					_complete_goal(g)
			elif _goal_met(g):
				_goal_entered_t += TICK
				if _goal_entered_t + 0.001 >= float(s.get("hold", 0.0)):
					_complete_goal(g)
			else:
				_goal_entered_t = 0.0
		"goto", "drive_to", "pickup", "deliver", "walk_to":
			var g: Dictionary = goal if not goal.is_empty() else s
			if _goal_met(g):
				_goal_entered_t += TICK
				if _goal_entered_t + 0.001 >= float(s.get("hold", 0.0)):
					_complete_goal(g)
			else:
				_goal_entered_t = 0.0


## A story-system step is done: on to the next step (its place is where a checkpoint after it restarts).
func _sys_done(s: Dictionary) -> void:
	if not goal.is_empty() and goal.has("x"):
		last_goal_pos = Vector2(float(goal.x), float(goal.z))
	elif s.has("x") and s.has("z"):
		last_goal_pos = Vector2(float(s.x), float(s.z))
	markers.erase("goal")
	goal = {}
	_map_dirty = true
	markers_changed.emit()
	_enter(step_i + 1)


func _goal_met(s: Dictionary) -> bool:
	var p := _pos2()
	if p.distance_to(Vector2(float(s.x), float(s.z))) > float(s.get("radius", 15.0)):
		return false
	# inside an interior the player stands above the street at the same x, z: a goal says where it is
	if str(s.get("inside", "")) != sys.inside():
		return false
	if s.has("as") and sys.controlled_as() != "" and sys.controlled_as() != str(s.as):
		return false
	var v := str(s.get("vehicle", "any"))
	if v == "car" and (not _in_vehicle() or sys.in_boat() or sys.in_aircraft()):
		return false
	if v == "boat" and (not sys.in_boat() or sys.in_aircraft()):
		return false
	if v == "foot" and _in_vehicle():
		return false
	if bool(s.get("stop", false)) and _speed() > STOP_SPEED:
		return false
	if str(s.type) == "deliver" and int(flags.get(str(s.flag), 0)) <= 0:
		return false
	if str(s.type) == "load_vehicle" and int(flags.get(str(s.flag), 0)) < int(s.get("count", 1)):
		return false
	return true


func _complete_goal(s: Dictionary) -> void:
	last_goal_pos = Vector2(float(s.x), float(s.z))
	_clear_prompt()
	match str(s.type):
		"pickup", "carry":
			flags[str(s.flag)] = int(flags.get(str(s.flag), 0)) + int(s.get("count", 1))
		"deliver":
			flags[str(s.flag)] = int(flags[str(s.flag)]) - 1
		"load_vehicle":
			flags[str(s.flag)] = int(flags[str(s.flag)]) - int(s.get("count", 1))
			if s.has("into"):
				flags[str(s.into)] = int(flags.get(str(s.into), 0)) + int(s.get("count", 1))
		"drive_to":
			timers.erase("_leg")
	markers.erase("goal")
	goal = {}
	_map_dirty = true
	markers_changed.emit()
	_enter(step_i + 1)


func _set_goal(s: Dictionary) -> void:
	goal = s
	# "at": "car" -> the goal is wherever the player's car is now (its boot for load_vehicle, its door for goto)
	if str(s.get("at", "")) == "car" and game != null and game.get("car") is Node3D:
		var cp3: Vector3 = (game.car as Node3D).global_position
		goal = s.duplicate()
		goal["x"] = cp3.x
		goal["z"] = cp3.z
		goal["y"] = cp3.y + 0.2          # prompt height: the car stands ~0.7 m above the road (car.place)
		if str(s.type) == "load_vehicle":
			var boot := boot_of(game.car)
			goal["x"] = boot.x
			goal["z"] = boot.z
			goal["radius"] = minf(float(s.get("radius", BOOT_R)), BOOT_R)
	markers["goal"] = {"pos": Vector2(float(goal.x), float(goal.z)), "label": str(s.get("label", "")),
		"color": COLORS.goal, "goal": true}
	_map_dirty = true
	markers_changed.emit()
	_set_objective(str(s.get("label", "Go to the marker")))
	if game != null and game.has_method("set_destination") and bool(active.get("sat_nav", true)):
		if str(s.get("vehicle", "any")) in ["foot", "boat"] or s.has("inside") or str(s.get("at", "")) == "car":
			game.set_destination(null, "")          # walking goals and his own car are close by, water has no roads: the marker
		else:
			game.set_destination(Vector2(float(goal.x), float(goal.z)), str(s.get("label", "")))


const BOOT_R := 2.4                   # from the back bumper: round the back corners, not the doors or the bonnet

## The middle of the back of a car, where it is loaded.
static func boot_of(car: Node3D) -> Vector3:
	var st := str(car.get("style")) if car.get("style") != null else ""
	var back := float(CarModel.spec(st).get("len", 4.2)) * 0.5 if CarModel.has_style(st) else 2.1
	var f: Vector3 = car.fwd() if car.has_method("fwd") else car.global_transform.basis.z
	return car.global_position - Vector3(f.x, 0.0, f.z).normalized() * back


## The same place as a node on the car, for a prompt that goes where the car goes.
static func boot_node(car: Node3D) -> Node3D:
	var n := car.get_node_or_null("BootSpot") as Node3D
	if n == null:
		n = Node3D.new()
		n.name = "BootSpot"
		car.add_child(n)
	n.position = car.to_local(boot_of(car))
	return n


func _set_objective(t: String) -> void:
	objective = t
	if ui: ui.refresh()


func _checkpoint(s: Dictionary) -> void:
	var p := last_goal_pos
	if s.has("x") and s.has("z"):
		p = Vector2(float(s.x), float(s.z))
	var mk := {}
	var mk_save := {}
	for id in markers:
		if id == "goal":
			continue
		mk[id] = markers[id].duplicate()
		var m: Dictionary = markers[id]
		mk_save[id] = [m.pos.x, m.pos.y, m.label, (m.color as Color).to_html(false)]
	var snap: Dictionary = sys.snapshot()
	cp = {"step": step_i, "flags": flags.duplicate(true), "timers": _timers_for_cp(s), "money": money(),
		"earned": earned, "pos": p, "rules": fail_rules.duplicate(true), "markers": mk, "sys": snap}
	_keep_point({"id": active.id, "step": step_i, "name": str(s.get("name", "")), "at": Time.get_datetime_string_from_system(),
		"hour": snappedf(hour(), 0.001), "flags": cp.flags, "timers": cp.timers, "money": cp.money,
		"earned": earned, "x": p.x if p != Vector2.INF else float(active.start.x),
		"z": p.y if p != Vector2.INF else float(active.start.z), "rules": cp.rules, "markers": mk_save, "sys": snap})
	if active.kind == "story":
		save.checkpoint = step_i
	_write_save()
	checkpoint_reached.emit(active.id, step_i)
	if ui: ui.flash("Checkpoint")


## Timers restart at the checkpoint with what was left then, plus the step's "grace" seconds if given.
func _timers_for_cp(s: Dictionary) -> Dictionary:
	var out := timers.duplicate(true)
	for n in out:
		if not str(n).begins_with(PATROL_PREFIX):          # a patrol's clock is its position: no grace
			out[n].left = float(out[n].left) + float(s.get("grace", 0.0))
	return out


func fail(reason: String) -> void:
	if state != "running":
		return
	state = "failed"
	fail_reason = reason
	timers.erase("_leg")
	markers.erase("goal")
	goal = {}
	_clear_prompt()
	_stop_scene()
	_drop_mission_items()
	sys.on_fail()
	_deferred_enter = -1
	_wait_tok += 1
	_map_dirty = true
	save.stats.failed = int(save.stats.get("failed", 0)) + 1
	_write_save()
	mission_failed.emit(active.id, reason)
	if game != null and game.has_method("set_destination"):
		game.set_destination(null, "")
	if ui: ui.refresh()


func _pass() -> void:
	state = "passed"
	var id: String = active.id
	# optional challenges (mission "challenge" / challenge steps): a bonus for each one met
	var car_dmg := 0.0
	if game != null and game.get("car") != null and game.car.get("damage") != null:
		car_dmg = float(game.car.damage)
	var chal: Array = sys.results(car_dmg)
	var bonus := 0
	for c in chal:
		if c.met:
			bonus += int(c.reward)
	if bonus > 0:
		earned += bonus
		_set_money(money() + bonus)
	var rec: Dictionary = save.side.get(id, {"done": 0, "best_time": 0.0, "earned": 0})
	for c in chal:
		if c.met:
			var got: Array = rec.get("challenges", [])
			if not (str(c.kind) in got):
				got.append(str(c.kind))
			rec["challenges"] = got
	rec.done = int(rec.done) + 1
	rec.earned = int(rec.get("earned", 0)) + earned
	if float(rec.get("best_time", 0.0)) <= 0.0 or mission_t < float(rec.best_time):
		rec.best_time = snappedf(mission_t, 0.1)
	save.side[id] = rec          # per-mission record (times played, best time, earned), story missions too
	if active.kind == "side":
		var cat := str(active.get("category", ""))
		var key := str({"taxi": "fares", "parcel": "parcels", "marsh": "marsh"}.get(cat, ""))
		if key != "":
			save.stats[key] = int(save.stats.get(key, 0)) + 1
	else:
		if not (id in save.done):
			save.done.append(id)
			save.mission = int(save.mission) + 1      # replaying a passed story mission does not skip ahead
		save.checkpoint = 0
	for e in text_schedule:
		if e is Dictionary and str(e.get("after", "")) == id and texts.has(str(e.get("text", ""))):
			var tx: Dictionary = texts[str(e.text)]
			_pending_texts.append([float(e.get("delay", 0.0)), str(tx.get("from", "")), str(tx.get("text", ""))])
	save.stats.jobs = int(save.stats.get("jobs", 0)) + 1
	save.stats.earned = int(save.stats.get("earned", 0)) + earned
	_keep_point({})
	if str(save.get("resume", {}).get("id", "")) == id:
		save["resume"] = {}
	_write_save()
	last_result = {"id": id, "passed": true, "earned": earned, "time": mission_t, "bonus": bonus, "challenges": chal}
	var sub := "%s  +£%d" % [active.title, earned]
	for c in chal:
		sub += "\n%s %s%s" % ["Done:" if c.met else "Missed:", c.label, "  +£%d" % int(c.reward) if c.met and int(c.reward) > 0 else ""]
	if ui: ui.banner("JOB DONE" if active.kind == "side" else "MISSION PASSED", sub)
	_finish_cleanup()
	mission_passed.emit(id, last_result.earned)


## Failed or abandoned (e.g. back to the menu) in a scene: the scene does not play on.
func _stop_scene() -> void:
	var dir := _dir()
	if dir != null and step_i >= 0 and step_i < active.steps.size() and str(active.steps[step_i].type) == "scene" \
			and dir.get("active") == true and dir.has_method("stop") and dir.get("cur") != null \
			and str(dir.get("cur").id) == str(active.steps[step_i].get("id", "")):
		dir.stop()


func _finish_cleanup() -> void:
	if game != null and game.has_method("set_destination") and bool(active.get("sat_nav", true)):
		game.set_destination(null, "")
	_clear_prompt()
	_drop_mission_items()
	sys.cleanup()
	_deferred_enter = -1
	_wait_tok += 1
	_pending_seat = []
	_stop_scene()
	var dir := _dir()
	if dir != null and dir.has_method("clear_cast"):
		dir.clear_cast()          # Kit, Mags and the rest leave with the mission
	_drop_stage.call_deferred()
	active = {}
	state = "idle"
	step_i = -1
	goal = {}
	timers.clear()
	_sync_patrols()
	fail_rules.clear()
	flags.clear()
	markers.clear()
	_map_dirty = true
	markers_changed.emit()
	objective = ""
	if ui: ui.refresh()


# ---------- subtitles and phone ----------

## A subtitle line from outside the engine (ghosts.gd, crews): queued after the current one.
func queue_sub(speaker: String, text: String, secs := 3.5) -> void:
	_queue_sub(speaker, text, secs)


func _queue_sub(speaker: String, text: String, secs: float, phone := false) -> void:
	# a voiced line (scripts/voice_player.gd, main.gd `voice`) keeps its subtitle up until the voice has finished
	var v = game.get("voice") if game != null and is_instance_valid(game) else null
	if v != null and v.has_method("seconds_for"):
		secs = maxf(secs, v.seconds_for(speaker, text) + 0.25)
	_subs.append([who(speaker), text, secs, phone])
	if sub_now.is_empty() and not _director_busy():
		_next_sub()


## game.director is playing a scene (its own subtitles are on screen).
func _director_busy() -> bool:
	var d := _dir()
	return d != null and d.get("active") == true


func _dir() -> Node:
	if game == null or not is_instance_valid(game):
		return null
	var d = game.get("director")
	return d if d is Node and is_instance_valid(d) else null


## True while this engine's subtitle is held back for a director scene (mission_ui hides its line).
func subs_held() -> bool:
	return _subs_held


## Colour for a subtitle speaker's name ("" if the cast file does not know them).
func speaker_colour(short_name: String) -> String:
	return str(cast_colours.get(short_name, ""))


func _next_sub() -> void:
	if _subs.is_empty():
		sub_now = {}
		if ui: ui.refresh_sub()
		return
	var l: Array = _subs.pop_front()
	sub_now = {"speaker": l[0], "text": l[1], "phone": l.size() > 3 and bool(l[3])}
	_sub_t = float(l[2])
	subtitle.emit(l[0], l[1], float(l[2]))
	if ui: ui.refresh_sub()


func _update_subs(dt: float) -> void:
	var held := _director_busy()
	if held != _subs_held:
		_subs_held = held
		if ui: ui.refresh_sub()
	if held:
		return                   # the line (and its clock) waits for the scene to end
	if sub_now.is_empty():
		if not _subs.is_empty():
			_next_sub()          # lines queued during a scene
		return
	_sub_t -= dt
	if _sub_t <= 0.0:
		_next_sub()


func _text(from: String, text: String) -> void:
	var ph: Array = save.phone
	ph.append({"from": from, "text": text})
	while ph.size() > Settings.PHONE_KEEP:
		ph.pop_front()
	phone_text.emit(from, text)
	var phone_node = game.get("phone") if game != null else null
	if phone_node != null and phone_node.has_method("text"):
		phone_node.text(from, text)        # phone.gd shows its own toast and history (do not also connect phone_text)
	elif ui:
		ui.toast(who(from), text)


func _tick_texts(dt: float) -> void:
	var sent := false
	for k in range(_pending_texts.size() - 1, -1, -1):
		var p: Array = _pending_texts[k]
		p[0] = float(p[0]) - dt
		if float(p[0]) <= 0.0:
			_pending_texts.remove_at(k)
			_text(str(p[1]), str(p[2]))
			sent = true
	_text_save_t += dt
	if sent or _text_save_t >= TEXT_SAVE_EVERY:
		_write_save()          # the clocks too, so quitting loses at most TEXT_SAVE_EVERY seconds of waiting


func _set_money(v: int) -> void:
	save.money = v
	money_changed.emit(v)
	if ui: ui.refresh_money()


# ---------- jobs on offer ----------

func _scan_offers() -> void:
	var p := _pos2()
	var near: Array = []
	var story_next := next_story_id()
	for id in order:
		var m: Dictionary = catalog[id]
		if m.kind != "side" and id != story_next:
			continue
		var d := p.distance_to(Vector2(float(m.start.x), float(m.start.z)))
		if d < OFFER_RANGE:
			near.append([d, m])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	offers.clear()
	for k in mini(near.size(), OFFER_MAX):
		offers.append(near[k][1])
	_map_dirty = true          # once a second: also picks up jobs opening or closing with the time of day
	var here := {}
	if not offers.is_empty():
		var o: Dictionary = offers[0]
		if near[0][0] <= float(o.start.get("radius", 20.0)) and _speed() < START_SPEED:
			here = o
	var why := blocked_reason(here) if not here.is_empty() else ""
	if here != offer_here or why != _here_why:
		offer_here = here
		_here_why = why          # e.g. got out of the car in a taxi rank: the prompt says why
		if ui: ui.refresh()


## Map markers for the minimap / big map: [{"pos": Vector2, "color": Color, "goal": bool, "label": String}].
## Rebuilt only when something changes, so drawing it every frame allocates nothing.
func get_map_markers() -> Array:
	if _map_dirty:
		_map_dirty = false
		_map_cache = []
		if active.is_empty():
			for o in offers:
				var open := blocked_reason(o, false) == ""
				_map_cache.append({"pos": Vector2(float(o.start.x), float(o.start.z)), "goal": false, "label": o.title,
					"color": COLORS.get(str(o.get("category", "job")), COLORS.job) if open else COLORS.closed})
		else:
			for id in markers:
				var mk: Dictionary = markers[id]
				var e := {"pos": mk.pos, "goal": mk.goal, "label": mk.label, "color": mk.color}
				if mk.has("y"):
					e["y"] = mk.y              # inside an interior: the marker stands at this height
				elif mk.goal and goal.has("y") and goal.has("inside"):
					e["y"] = float(goal.y)
				_map_cache.append(e)
	return _map_cache


## The point the player should head for now (Vector2), or Vector2.INF.
func goal_pos() -> Vector2:
	if goal.is_empty():
		return Vector2.INF
	return Vector2(float(goal.x), float(goal.z))


## Seconds left on the most urgent timer and its name, or [] if none.
## The returned Array is reused (the HUD calls this every frame): read it, do not keep it.
func timer_display() -> Array:
	_td.clear()
	var best_n := ""
	var best_left := INF
	for n in timers:
		if n.begins_with(PATROL_PREFIX):
			continue
		var left := float(timers[n].left)
		if left < best_left:
			best_left = left
			best_n = n
	if best_left < INF:
		_td.append("" if best_n == "_leg" else best_n)
		_td.append(best_left)
	return _td


# ---------- the world (game or simulation) ----------

func _pos3() -> Vector3:
	if game == null:
		return sim_pos
	if game.has_method("player_position"):
		return game.player_position()
	if not _in_vehicle() and game.get("player") != null:
		return (game.player as Node3D).global_position
	var ce = game.get("car_entry")
	if ce != null and ce.has_method("in_boat") and ce.in_boat():
		return ce.focus_position()
	if game.get("car") != null:
		return game.car.global_position
	return Vector3.ZERO


func _pos2() -> Vector2:
	var p := _pos3()
	return Vector2(p.x, p.z)


func _speed() -> float:
	if game == null:
		return sim_speed
	if not _in_vehicle() and game.get("player") is CharacterBody3D:
		return (game.player as CharacterBody3D).velocity.length()
	var ce = game.get("car_entry")
	if ce != null and ce.has_method("in_boat") and ce.in_boat() and ce.vehicle is RigidBody3D:
		return (ce.vehicle as RigidBody3D).linear_velocity.length()
	if game.get("car") != null:
		return (game.car as RigidBody3D).linear_velocity.length()
	return 0.0


## In a vehicle (true) or on foot. Order: main's player_in_vehicle() hook, a game.on_foot field,
## game.car_entry.driving(); with none of them the player is always in the car.
func _in_vehicle() -> bool:
	if game == null:
		return sim_in_vehicle
	if game.has_method("player_in_vehicle"):
		return game.player_in_vehicle()
	var of = game.get("on_foot")
	if of is bool:
		return not of
	var ce = game.get("car_entry")
	if ce != null and ce.has_method("driving"):
		return ce.driving()
	return true


func _car_destroyed() -> bool:
	if game == null:
		return sim_destroyed
	if game.has_method("player_car_destroyed"):
		return game.player_car_destroyed()
	return false


func hour() -> float:
	if game == null:
		return sim_hour
	if game.get("daynight") != null:
		return float(game.daynight.hour)
	return 12.0


func _set_hour(h: float) -> void:
	if game == null:
		sim_hour = h
	elif game.get("daynight") != null:
		game.daynight.set_hour(h)


# ---------- on foot: prompts, carrying ----------

## Register the step's prompt with game.interact (if the on-foot module is there).
func _add_prompt(s: Dictionary) -> void:
	_clear_prompt()
	_prompt_used = false
	if game == null:
		return
	var it = game.get("interact")
	if it == null or not it.has_method("add"):
		return
	var x := float(s.x)
	var z := float(s.z)
	var y: float = float(s.y) if s.has("y") else Terrain.ground(x, z) + 0.9
	var text := str(s.get("prompt", ""))
	if text == "":
		match str(s.type):
			"carry": text = "Take " + str(s.get("item", "it")).to_lower()
			"load_vehicle": text = "Load it in"
			_: text = "Use"
	_prompt_id = it.add({"pos": Vector3(x, y, z), "text": text, "first": true, "hold": float(s.get("hold", 0.0)),
		"radius": float(s.get("radius", 2.0)), "callback": _on_prompt.bind(_wait_tok)})


func _on_prompt(_id: int, tok: int) -> void:
	if _prompt_used or tok != _wait_tok or state != "running" or step_i < 0 or step_i >= active.steps.size():
		return            # _prompt_used: a second press before the next tick must not take a second item
	var s: Dictionary = active.steps[step_i]
	var it = game.get("interact")
	match str(s.type):
		"carry":
			var item := str(s.get("item", "Box"))
			var ok := false
			if str(s.get("kind", "bag")) == "hands":
				ok = it.hold_in_hands(item, float(s.get("weight", 10.0)))
				if not ok and ui: ui.flash("Your hands are full")
			else:
				ok = it.bag_add(item, float(s.get("weight", 2.0)))
				if not ok and ui: ui.flash("The bag is full")
			if not ok:
				return
			_carried_names.append(item)
		"load_vehicle":
			if int(flags.get(str(s.flag), 0)) < int(s.get("count", 1)):
				if ui: ui.flash("You're not carrying it")
				return
			_take_carried(it)
	_prompt_used = true


## Take this mission's items off the player (they went into the vehicle).
func _take_carried(it: Object) -> void:
	if it == null:
		return
	var h: Dictionary = it.get("hands") if it.get("hands") is Dictionary else {}
	if not h.is_empty() and str(h.get("name", "")) in _carried_names:
		var got: Dictionary = it.drop_hands(false)
		var prop = got.get("prop")
		if prop is Node and is_instance_valid(prop):
			(prop as Node).queue_free()
		_carried_names.erase(str(got.get("name", "")))
	var bag: Array = it.bag_items() if it.has_method("bag_items") else []
	var mine := false
	for b in bag:
		if str(b.get("name", "")) in _carried_names:
			mine = true
	if mine:
		var all: Array = it.bag_take_all()
		for b in all:
			var n := str(b.get("name", ""))
			if n in _carried_names:
				_carried_names.erase(n)
			else:
				it.bag_add(n, float(b.get("weight", 0.0)))     # not ours: back in the bag


func _clear_prompt() -> void:
	if _prompt_id >= 0 and game != null and game.get("interact") != null:
		game.interact.remove(_prompt_id)
	_prompt_id = -1
	_prompt_used = false


## After a fail or a give-up: whatever the mission handed the player is dropped (the checkpoint restores flags).
func _drop_mission_items() -> void:
	if not _carried_names.is_empty() and game != null and game.get("interact") != null:
		_take_carried(game.interact)
	_carried_names.clear()


## Checkpoint restarts in an on-foot stretch put the player on foot by the car (checkpoint "on_foot": true).
func _restart_on_foot(cp_step: int, p: Vector2, deferred: bool) -> void:
	if game == null:
		return
	var on_foot: bool = cp_step >= 0 and cp_step < active.steps.size() and bool(active.steps[cp_step].get("on_foot", false))
	_seat(on_foot, p, 0.0, deferred)


# ---------- scenes and calls ----------

func _play_scene(s: Dictionary) -> void:
	_wait_tok += 1
	_cut_done = false
	_cut_len = 0.0
	var sc: Dictionary = scenes.get(str(s.id), {})
	_set_objective(str(s.get("label", "")))
	var dir := _dir()
	if dir != null and dir.has_method("play"):
		if dir.has_signal("cue") and not dir.is_connected("cue", _on_scene_cue):
			dir.connect("cue", _on_scene_cue)
		var sig: Signal = dir.play(sc)
		sig.connect(_on_cut_done.bind(_wait_tok), CONNECT_ONE_SHOT)
		return
	# no director (headless, or not wired yet): the lines as subtitles, for the scene's length
	var end := 0.0
	for c in sc.get("cues", []):
		if str(c.get("do", "")) == "say":
			var d := float(c.get("dur", 3.5))
			_queue_sub(str(c.get("who", "")), str(c.get("text", "")), d)
			end += d
	_cut_len = maxf(minf(end, float(sc.get("length", end))) if sc.has("length") else end, 0.2)


## Returns true when the step blocks (waits for the call to end).
func _start_call(s: Dictionary) -> bool:
	_wait_tok += 1
	_cut_done = false
	_cut_len = 0.0
	var block := bool(s.get("block", true))
	var total := _ring(str(s.from), s.lines, _on_cut_done.bind(false, _wait_tok))
	if total > 0.0:
		_cut_len = maxf(total, 0.2)
	return block


## A call to game.phone (phone_call(from, lines, on_end)); with no phone its lines are queued as subtitles and
## the call's length is returned (0 when the phone took it).
func _ring(from: String, lines: Array, on_end: Callable) -> float:
	var ph = game.get("phone") if game != null else null
	if ph != null and ph.has_method("phone_call"):
		ph.phone_call(from, lines, on_end)
		return 0.0
	var total := 0.0
	for l in lines:
		var w := from
		var t := str(l)
		if l is Dictionary:
			w = str(l.get("who", w))
			t = str(l.get("text", ""))
		elif l is Array and (l as Array).size() >= 2:
			w = str(l[0])
			t = str(l[1])
		var d := clampf(1.6 + 0.055 * t.length(), 2.0, 7.0)
		_queue_sub(w, t, d)
		total += d
	return maxf(total, 0.01)


## A director "call" cue (director.gd emits cue(name, cue, skipped)); see INTEGRATION 11. Runs when the scene
## is skipped too, so a call or a text in a scene is never lost.
func _on_scene_cue(cue_name: String, c: Dictionary, _skipped: bool) -> void:
	var pc = c.get("phone_call")
	var d: Dictionary = pc if pc is Dictionary else (c if cue_name == "phone_call" else {})
	if not d.is_empty() and str(d.get("from", "")) != "" and d.get("lines") is Array and not (d.lines as Array).is_empty():
		_ring(str(d.from), d.lines, Callable())     # does not hold up the mission; rings when the scene ends
	if c.has("text_ref"):
		var tx = texts.get(str(c.text_ref))
		if tx is Dictionary:
			_text(str(tx.get("from", "")), str(tx.get("text", "")))
			_write_save()
	if c.get("remove_cast") is Array:
		var dir := _dir()
		if dir != null and dir.has_method("despawn_cast"):
			for id in c.remove_cast:
				dir.despawn_cast(str(id))


func _on_cut_done(_skipped: bool, tok: int) -> void:
	if tok == _wait_tok:
		_cut_done = true


# ---------- the scripted patrol car ----------

## Make the runtime side of every patrol in `timers` (after start, retry or resume) and drop the rest.
func _sync_patrols() -> void:
	var want := {}
	for n in timers:
		if n.begins_with(PATROL_PREFIX):
			want[n.substr(PATROL_PREFIX.length())] = int(timers[n].get("step", -1))
	for id in _patrol_rt.keys():
		if not want.has(id):
			var nd = _patrol_rt[id].get("node")
			if nd is Node and is_instance_valid(nd):
				(nd as Node).queue_free()
			_patrol_rt.erase(id)
	for id in want:
		if _patrol_rt.has(id):
			continue
		var si: int = want[id]
		if active.is_empty() or si < 0 or si >= active.steps.size():
			continue
		var s: Dictionary = active.steps[si]
		var pts := PackedVector2Array()
		for q in s.path:
			pts.append(Vector2(float(q[0]), float(q[1])))
		var cum := PackedFloat32Array()
		cum.resize(pts.size())
		var hs := PackedFloat32Array()
		hs.resize(pts.size())
		var L := 0.0
		for k in pts.size():
			if k > 0:
				L += pts[k - 1].distance_to(pts[k])
			cum[k] = L
			hs[k] = _road_height(pts[k])
		_patrol_rt[id] = {"pts": pts, "cum": cum, "hs": hs, "len": L, "speed": float(s.speed), "loop": bool(s.get("loop", false)),
			"delay": float(s.get("delay", 0.0)), "sight": float(s.get("sight", 25.0)), "flag": str(s.get("spot_flag", "")),
			"foot_only": bool(s.get("foot_only", false)), "text": str(s.get("fail_text", "The patrol car saw you")),
			"node": _make_patrol_node(str(s.get("style", "police"))), "pos": pts[0], "dir": (pts[1] - pts[0]).normalized()}
	_patrol_cache.clear()
	for id in _patrol_rt:
		_patrol_cache.append(_patrol_rt[id].pos)


## Height of the road surface under a patrol path point (once per point, when the patrol starts): the road's
## centreline height where a tile is loaded (bridges, cuttings), else the terrain.
func _road_height(p: Vector2) -> float:
	if game == null:
		return 0.0
	if game.has_method("nearest_road"):
		var n: Dictionary = game.nearest_road(p, 1)
		if not n.is_empty() and float(n.d) < 6.0:
			return float(n.h) + 0.04
	return Terrain.ground(p.x, p.y)


## Where a patrol is after `t` seconds, into _pa_pos, _pa_dir and _pa_h (no allocation: runs every frame).
func _patrol_at(rt: Dictionary, t: float) -> void:
	var d := maxf(t - float(rt.delay), 0.0) * float(rt.speed)
	var L := float(rt.len)
	var pts: PackedVector2Array = rt.pts
	var hs: PackedFloat32Array = rt.hs
	if L <= 0.0:
		_pa_pos = pts[0]
		_pa_dir = Vector2.UP
		_pa_h = hs[0]
		return
	d = fposmod(d, L) if bool(rt.loop) else minf(d, L)
	var cum: PackedFloat32Array = rt.cum
	var k := 1
	while k < pts.size() - 1 and cum[k] < d:
		k += 1
	var seg := maxf(cum[k] - cum[k - 1], 0.001)
	var f := clampf((d - cum[k - 1]) / seg, 0.0, 1.0)
	_pa_pos = pts[k - 1].lerp(pts[k], f)
	_pa_dir = (pts[k] - pts[k - 1]).normalized()
	_pa_h = lerpf(hs[k - 1], hs[k], f)


func _patrol_clock(id: String) -> float:
	var tm: Dictionary = timers.get(PATROL_PREFIX + id, {})
	return float(tm.get("total", PATROL_CLOCK)) - float(tm.get("left", PATROL_CLOCK))


## Five times a second: move each patrol and fail if it sees the player (within sight, and carrying the
## spot_flag when one is given, and on foot when foot_only).
func _check_patrols() -> bool:
	var me := _pos2()
	_patrol_cache.clear()
	for id in _patrol_rt:
		var rt: Dictionary = _patrol_rt[id]
		_patrol_at(rt, _patrol_clock(id))
		rt.pos = _pa_pos
		rt.dir = _pa_dir
		_patrol_cache.append(rt.pos)
		if me.distance_to(rt.pos) > float(rt.sight):
			continue
		if str(rt.flag) != "" and int(flags.get(str(rt.flag), 0)) <= 0:
			continue
		if bool(rt.foot_only) and _in_vehicle():
			continue
		fail(str(rt.text))
		return true
	return false


## Positions of the patrol cars (for a minimap blip); empty when none drives.
func patrol_positions() -> Array:
	return _patrol_cache


## Every frame while a patrol drives: place its car between ticks (one transform each).
func _move_patrol_nodes() -> void:
	var running := state == "running" and not _in_cutscene()
	for id in _patrol_rt:
		var rt: Dictionary = _patrol_rt[id]
		var nd = rt.get("node")
		if not (nd is Node3D) or not is_instance_valid(nd):
			continue
		_patrol_at(rt, _patrol_clock(id) + (_acc if running else 0.0))
		# CarModel bodies face +Z (front = 1.0, as traffic_car.gd), so yaw = atan2(dir.x, dir.z)
		(nd as Node3D).global_position = Vector3(_pa_pos.x, _pa_h, _pa_pos.y)
		(nd as Node3D).rotation = Vector3(0.0, atan2(_pa_dir.x, _pa_dir.y), 0.0)


## A patrol car to look at, its blue lights lit, no physics (it follows its path exactly). A body without modelled
## beacons gets a blue bar on the roof.
func _make_patrol_node(style: String) -> Node3D:
	if game == null or not (game is Node):
		return null
	if not CarModel.has_style(style):
		style = "hatch"
	var parts: Dictionary = CarModel.body(Color(0.93, 0.94, 0.95), 1.0, false, style)
	var root: Node3D = parts.root
	root.name = "PatrolCar"
	var st: Dictionary = CarModel.spec(style)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var w := CarModel.wheel(style, sx)
			w.scale = Vector3.ONE * (float(st.wr) / 0.34)
			w.position = Vector3(sx * (float(st.hw) - 0.14), float(st.wr), float(st.wz) if sz > 0.0 else -CarModel.rear_axle(st))
			root.add_child(w)
	if not _patrol_mats.has("bar"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.1, 0.25, 1.0)
		m.emission_enabled = true
		m.emission = Color(0.15, 0.35, 1.0)
		m.emission_energy_multiplier = 3.0
		_patrol_mats["bar"] = m
		var bm := BoxMesh.new()
		bm.size = Vector3(1.1, 0.12, 0.25)
		_patrol_mats["bar_mesh"] = bm
	if parts.has("beacons"):
		for side: Array in parts.beacons:
			for b: MeshInstance3D in side:
				b.material_override = _patrol_mats.bar
	else:
		var bar := MeshInstance3D.new()
		bar.mesh = _patrol_mats.bar_mesh
		bar.material_override = _patrol_mats.bar
		bar.position = Vector3(0.0, CarModel.roof_top(style) + 0.06, -0.3)
		root.add_child(bar)
	game.add_child(root)
	return root


## Move the car to p: snapped onto the road when it is close (tiles are loaded there), otherwise a full spawn
## with the load screen. Returns true when a load-screen spawn started (game.waiting_spawn is then true).
func _respawn(p: Vector2) -> bool:
	if game == null:
		sim_pos = Vector3(p.x, 0.0, p.y)
		sim_speed = 0.0
		sim_destroyed = false
		return false
	var here := _pos2()
	if not _from_menu and here.distance_to(p) < 800.0 and game.has_method("snap_car_to_road"):
		if game.snap_car_to_road(p, 6):
			return false
	if game.has_method("_spawn_at"):
		game._spawn_at(p)          # a coroutine: returns at its first await with waiting_spawn already set
		return game.get("waiting_spawn") == true
	return false
