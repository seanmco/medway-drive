extends Node
## Story scene director (roadmap 1.5.0): plays a scene written as data. The camera moves and blends between
## marks, letterbox bars slide in, subtitles show the speaker's name in their cast colour (honouring the
## subtitles setting), characters walk to marks through a callback, and the player can skip.
##
## INTEGRATION (main.gd, integration agent only; line numbers are main.gd as of 20 Dec 2026 17:17)
##   1. Top of main.gd, with the other preloads, and two fields:
##          const Director = preload("res://scripts/director.gd")
##          var director: Node = null
##          var _scene_auto_input := false
##   2. In _ready(), AFTER `cam` is made (main.gd:258-264, `cam.look_at(Vector3.ZERO)`) — Controls.setup() is
##      already earlier at main.gd:173 — add:
##          director = Director.new()
##          add_child(director)
##          director.setup(self)          # uses self.cam; adds input action "skip_scene" if missing
##          director.scene_started.connect(_on_scene_started)
##          director.scene_finished.connect(_on_scene_finished)
##      Make it BEFORE the phone (phone.gd), so the phone sees game.director and holds calls during scenes.
##   3. _process, main.gd:1646: the chase camera must not fight the director. Replace
##          _update_camera(dt)
##      with
##          if director == null or not director.active:
##              _update_camera(dt)
##      (main's _process runs before its child's, so without this the director still wins, but the water plane
##      and far-terrain hole would follow a camera that main keeps lerping.)
##   4. _unhandled_input, main.gd:1224-1225: right after `elif not playing: return` add
##          elif director != null and director.active:
##              return                    # no map, aerial, camera, reset or mission keys during a scene
##      (put it BEFORE the missions.handle_input branch, if that is added).
##   5. Two new functions in main.gd (car.gd reads input only when auto_input is false, car.gd:179):
##          func _on_scene_started(_id: String) -> void:
##              _scene_auto_input = car.auto_input
##              car.auto_input = true
##              car.throttle_in = 0.0
##              car.steer_in = 0.0
##              car.brake_in = 1.0
##              car.handbrake = true
##              hud.visible = false       # optional: the speedo is not shown in scenes
##          func _on_scene_finished(_id: String, _skipped: bool) -> void:
##              car.auto_input = _scene_auto_input
##              car.brake_in = 0.0
##              car.handbrake = false
##              hud.visible = true
##              _snap_camera()            # cut straight back behind the car (no long swoop from the scene camera)
##      When scenes queue, scene_finished of one comes before scene_started of the next, so this pairs up.
##   6. Story code:
##          var skipped: bool = await director.play(scene)   # play() returns the scene's done(skipped) Signal
##      Characters: director.register_actor("kit", func(target: Transform3D, speed: float, done: Callable): ...)
##      The callback walks the character to target at `speed` m/s and calls done.call() on arrival; speed 0 means
##      put it there at once ("place" cues and skip). `done` is always a valid Callable (calling it late or twice
##      is harmless). Actors with no callback just "arrive" at once. director.unregister_actor(id) when despawned.
##      Custom moments: a cue {"at": 3.0, "do": "call", "name": "open_gate"} emits cue("open_gate", cue, skipped);
##      on skip every remaining "call" cue is still emitted (skipped = true) so mission state stays right.
##   7. Input action "skip_scene" (added in setup if missing): Enter, keypad Enter, gamepad B. (X is taken by
##      missions.gd "mission_start", D-pad by map/phone/mission_abandon.) Not in controls.gd ACTIONS (not ours).
##   8. Pause: the director pauses with the tree (process mode inherit); its CanvasLayer (layer 5) hides while the
##      tree is paused so the pause menu (main's CanvasLayer 1) is never covered by the fade or the bars.
##   No --test flag; headless logic test: godot --headless --path . --script res://tools/phone_director_test.gd
##
## Scene format (a Dictionary, normally loaded from JSON):
##   {"id": "m1_station", "letterbox": true, "skippable": true, "length": 9.0 (optional),
##    "marks": {"wide": {"pos": [x, y, z], "look": [x, y, z]}, "kit_stop": {"pos": [..], "yaw": 90}},
##    "cues": [
##      {"at": 0.0, "do": "cam", "to": "wide"},                                  # cut
##      {"at": 0.0, "do": "cam", "from": "wide", "to": "close", "dur": 4.0, "ease": "smooth", "fov": 50},
##      {"at": 0.5, "do": "say", "who": "kit", "text": "Five years...", "dur": 3.0},   # dur optional
##      {"at": 1.0, "do": "walk", "actor": "kit", "to": "kit_stop", "speed": 1.4},
##      {"at": 1.0, "do": "place", "actor": "sam", "to": "sam_start"},
##      {"at": 2.0, "do": "wait", "actor": "kit", "max": 10.0},   # timeline holds until kit arrives (or max s)
##      {"at": 6.0, "do": "fade", "to": 1.0, "dur": 0.8},        # 0 clear .. 1 black
##      {"at": 7.0, "do": "call", "name": "spawn_van"}]}
##   A mark is a name in "marks", a Transform3D, a Vector3, [x, y, z], or {"pos", "look" | "yaw"/"pitch" (deg),
##   "above_ground": metres (y becomes Terrain.height + that)}. World coordinates as everywhere: metres, x east,
##   z south, y up. ease: "linear", "smooth" (default), "in", "out".
##
## Cast figures (1.6.0): a "walk" or "place" cue for a cast id that has no callback registered spawns that
## character as the shared figure rig (scripts/figure.gd), dressed from its "look" in data/story/cast.json
## (every cast member has its own clothes colours), and registers it, so Kit and Mags appear with no other code.
## The director walks them itself (straight line at the cue's speed, walk animation, face the mark on arrival).
## "sam" is the player: with game.player (player.gd) the real body is moved (player.place, or auto_move at
## walking pace; if the player is driving, car_entry.start_on_foot puts Sam out of the car at the mark); with
## no player module a stand-in figure is used for that scene only. While a scene plays game.player's
## control_enabled is false. Figures stay where the scene left them (Kit waits by his car) until
## despawn_cast(id) / clear_cast() (missions.gd calls clear_cast when a mission ends, and its "actor" steps
## remove or place one). spawn_cast(id, xf) puts one in by hand. auto_cast = false turns this off.
##
## Cost: cues are sorted once at play(); each frame does a handful of comparisons and one camera transform.
## Labels change only when a line starts or ends. Nothing runs while no scene plays (bars hidden). A walking
## figure costs one transform a frame; each figure is the figure.gd rig (about 18 meshes near, one far).

const Settings = preload("res://scripts/settings.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")
const Phone = preload("res://scripts/phone.gd")
const Figure = preload("res://scripts/figure.gd")
const Layers = preload("res://scripts/layers.gd")
const SPAWN_BACK := 3.0          # a figure spawned by a walk cue starts this far behind its mark
const CAR_NEAR := 40.0           # ... or beside the player's car, if the car is this close to the mark

const SKIP_ACTION := "skip_scene"
const BAR_FRACTION := 0.11       # each letterbox bar, as a share of the screen height
const BAR_TIME := 0.45
const SKIP_GRACE := 0.3          # ignore a skip press in the first moments (the key that started the scene)
const SUB_SIZES := [22, 28, 36]  # subtitle_size setting 0..2
const DEFAULT_WAIT := 15.0

signal scene_started(id: String)
signal scene_finished(id: String, skipped: bool)
signal cue(name: String, data: Dictionary, skipped: bool)
signal line_shown(who: String, text: String)


## One playing or queued scene; its `done` signal is what play() returns.
class Run extends RefCounted:
	signal done(skipped: bool)
	var id := ""
	var scene: Dictionary
	var cues: Array = []
	var marks: Dictionary = {}
	var length := 0.0
	var skippable := true
	var letterbox := true


var game: Node = null
var cam: Camera3D = null
var cast: Dictionary = {}
var active := false
var cur: Run = null
var t := 0.0                    # scene clock (stops while a "wait" cue holds)
var since_start := 0.0
var next_i := 0
var actors := {}                # id -> walk Callable(target: Transform3D, speed: float, done: Callable)
var walking := {}               # id -> Transform3D target, until the actor reports arrival
var placed := {}                # id -> last Transform3D given (for tests and skip)
var _walk_tok := {}             # id -> number of its latest walk, so a late arrival from an old walk is ignored
var _walk_n := 0
var wait_actor := ""
var wait_left := 0.0
var cam_xf := Transform3D.IDENTITY
var cam_moving := false
var cam_from := Transform3D.IDENTITY
var cam_to := Transform3D.IDENTITY
var cam_dur := 0.0
var cam_t := 0.0
var cam_ease := "smooth"
var fov_from := 70.0
var fov_to := 70.0
var saved_fov := 70.0
var sub_who := ""
var sub_text := ""
var sub_left := 0.0
var fade := 0.0
var fade_from := 0.0
var fade_to := 0.0
var fade_dur := 0.0
var fade_t := 0.0
var letter := 0.0
var letter_goal := 0.0
var _queue: Array = []
var auto_cast := true           # spawn cast figures for walk/place cues with no registered actor
var actor_parent: Node = null   # where cast figures go (default: game, else this node)
var figures := {}               # cast id -> figure Node3D spawned here
var _temp_cast := {}            # ids spawned for the playing scene only (Sam's stand-in)
var _moves := {}                # id -> {"node", "to": Vector3, "yaw", "speed", "done", "player", "t", "limit"}
var _ctl_saved = null           # game.player.control_enabled before the scene (null: not touched)
var _ui := false
var _layer: CanvasLayer
var _top: ColorRect
var _bottom: ColorRect
var _fade: ColorRect
var _sub: RichTextLabel
var _skip_hint: Label


## g: the game node (its `cam` field is used if present); build_ui false for headless tests.
func setup(g: Node, build_ui := true, camera: Camera3D = null) -> void:
	game = g
	cam = camera
	if cam == null and g != null:
		var c = g.get("cam")
		if c is Camera3D:
			cam = c
	cast = Phone.load_cast()
	add_input()
	if build_ui:
		_build_ui()


static func add_input() -> void:
	if InputMap.has_action(SKIP_ACTION):
		return
	InputMap.add_action(SKIP_ACTION)
	for k in [KEY_ENTER, KEY_KP_ENTER]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(SKIP_ACTION, e)
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	InputMap.action_add_event(SKIP_ACTION, b)


## The walk callback for a character: func(target: Transform3D, speed: float, done: Callable).
func register_actor(id: String, walk: Callable) -> void:
	actors[id] = walk


func unregister_actor(id: String) -> void:
	actors.erase(id)
	walking.erase(id)


# ---------------- cast figures ----------------

## The cast member's clothes from cast.json ("look": skin, hair, hair_style, top, legs, shoes, height, build, sleeves).
func cast_look(id: String) -> Dictionary:
	var c = cast.get(id, {})
	return c.get("look", {}) if c is Dictionary and c.get("look") is Dictionary else {}


func has_cast(id: String) -> bool:
	return figures.has(id) and is_instance_valid(figures[id])


## Put a cast member in the world at xf as a figure (replacing one already there) and register it as an actor.
func spawn_cast(id: String, xf: Transform3D) -> Node3D:
	despawn_cast(id)
	var f: Node3D = Figure.new()
	f.name = "Cast_" + id
	f.configure(cast_look(id))
	var parent: Node = actor_parent if actor_parent != null else (game if game != null else self)
	parent.add_child(f)
	_set_xf(f, xf)
	if CAST_BIKES.has(id) and ResourceLoader.exists(CAST_BIKES[id]):
		(load(CAST_BIKES[id]).new() as Node3D).call("stand_by", f, floor_y)
	figures[id] = f
	register_actor(id, _figure_walk.bind(id))
	return f


## Who has a bicycle standing beside them (it belongs to the figure and goes with it).
const CAST_BIKES := {"pete": "res://chars/pete_bike.gd"}


func despawn_cast(id: String) -> void:
	_moves.erase(id)
	_temp_cast.erase(id)
	if figures.has(id):
		var f = figures[id]
		figures.erase(id)
		unregister_actor(id)
		if f is Node and is_instance_valid(f):
			(f as Node).queue_free()


func clear_cast() -> void:
	for id in figures.keys():
		despawn_cast(id)
	_moves.clear()
	_stop_player_walk()


## Heading of a mark for a figure or the player (radians, 0 faces -Z, as figure.gd and player.gd).
static func yaw_of(xf: Transform3D) -> float:
	var f := -xf.basis.z
	if Vector2(f.x, f.z).length_squared() < 1e-8:
		return 0.0
	return atan2(-f.x, -f.z)


func _set_xf(f: Node3D, xf: Transform3D) -> void:
	if f.is_inside_tree():
		f.global_position = xf.origin
	else:
		f.position = xf.origin
	f.rotation = Vector3(0.0, yaw_of(xf), 0.0)


func _player() -> Node3D:
	if game == null or not is_instance_valid(game):
		return null
	var p = game.get("player")
	if p is Node3D and is_instance_valid(p) and "auto_move" in p:
		return p
	return null


## Before a walk or place cue: give a cast id with no actor a figure (or the player, for "sam").
func _ensure_actor(id: String, to: Transform3D, walk: bool) -> void:
	if id == "" or not auto_cast or (actors.has(id) and (actors[id] as Callable).is_valid()):
		return
	if id == "sam" and _player() != null:
		register_actor("sam", _player_walk)
		return
	if cast_look(id).is_empty():
		return                       # not a person (or no look yet): counts as arrived, as before
	var start := to
	if walk:
		var fwd := -to.basis.z
		fwd.y = 0.0
		start.origin = to.origin - (fwd.normalized() * SPAWN_BACK if fwd.length_squared() > 1e-6 else Vector3.ZERO)
		var car = game.get("car") if game != null else null
		if car is Node3D and is_instance_valid(car) and (car as Node3D).is_inside_tree():
			var cx: Transform3D = (car as Node3D).global_transform
			if Vector2(cx.origin.x - to.origin.x, cx.origin.z - to.origin.z).length() < CAR_NEAR:
				# out of the car's passenger side, at the mark's ground height
				start.origin = cx.origin + cx.basis.x.normalized() * 1.6
				start.origin.y = to.origin.y
	spawn_cast(id, start)
	if id == "sam":
		_temp_cast[id] = true            # a stand-in for the player: gone when the scene ends


func _figure_walk(target: Transform3D, speed: float, done: Callable, id: String) -> void:
	var f = figures.get(id)
	if not (f is Node3D) or not is_instance_valid(f):
		done.call()
		return
	if speed <= 0.0:
		_moves.erase(id)
		_set_xf(f, target)
		f.set_motion(0.0, true, 0.0)
		done.call()
		return
	_moves[id] = {"node": f, "to": target.origin, "yaw": yaw_of(target), "speed": speed, "done": done, "player": false,
		"t": 0.0, "limit": 0.0}


## Sam is the player's own body.
func _player_walk(target: Transform3D, speed: float, done: Callable) -> void:
	var pl := _player()
	if pl == null:
		done.call()
		return
	var yaw := yaw_of(target)
	var ce = game.get("car_entry")
	if ce != null and ce.has_method("driving") and ce.driving():
		if ce.has_method("start_on_foot"):
			ce.start_on_foot(target.origin, yaw)      # out of the car, standing on the mark
		done.call()
		return
	if speed <= 0.0:
		_moves.erase("sam")
		pl.auto_move = Vector3.ZERO
		if pl.has_method("place"):
			pl.place(target.origin, yaw)
		done.call()
		return
	var p := pl.global_position if pl.is_inside_tree() else pl.position
	var dist := Vector2(target.origin.x - p.x, target.origin.z - p.z).length()
	_moves["sam"] = {"node": pl, "to": target.origin, "yaw": yaw, "speed": speed, "done": done, "player": true,
		"t": 0.0, "limit": dist / maxf(speed, 0.5) * 2.0 + 3.0}


func _stop_player_walk() -> void:
	var pl := _player()
	if pl != null:
		pl.auto_move = Vector3.ZERO
	_moves.erase("sam")


## Every frame while someone walks: one straight step each (figures), or steer the player's body.
func _move_actors(dt: float) -> void:
	for id in _moves.keys():
		var mv: Dictionary = _moves[id]
		var n = mv.node
		if not (n is Node3D) or not is_instance_valid(n):
			_moves.erase(id)
			(mv.done as Callable).call()
			continue
		var nd := n as Node3D
		var p := nd.global_position if nd.is_inside_tree() else nd.position
		var to: Vector3 = mv.to
		var d := Vector2(to.x - p.x, to.z - p.z)
		var L := d.length()
		if bool(mv.player):
			mv.t = float(mv.t) + dt
			if L < 0.35 or float(mv.t) > float(mv.limit):
				nd.set("auto_move", Vector3.ZERO)
				if L >= 0.35 and nd.has_method("place"):
					nd.place(to, float(mv.yaw))      # stuck on something: put Sam there
				elif "face_yaw" in nd:
					nd.set("face_yaw", float(mv.yaw))
				_moves.erase(id)
				(mv.done as Callable).call()
			else:
				nd.set("auto_move", Vector3(d.x / L, 0.0, d.y / L) * 0.5)    # 0.5 of the stick: walking pace
			continue
		var step := float(mv.speed) * dt
		if L <= step or L < 0.01:
			var xf := Transform3D(Basis(Vector3.UP, float(mv.yaw)), to)
			_set_xf(nd, xf)
			nd.call("set_motion", 0.0, true, 0.0)
			_moves.erase(id)
			(mv.done as Callable).call()
			continue
		var np := p + Vector3(d.x / L * step, (to.y - p.y) * step / L, d.y / L * step)
		if nd.is_inside_tree():
			nd.global_position = np
		else:
			nd.position = np
		nd.rotation = Vector3(0.0, atan2(-d.x, -d.y), 0.0)
		nd.call("set_motion", float(mv.speed), true, 0.0)


## Play a scene now, or after the one playing. Returns the scene's done(skipped) signal to await.
func play(scene: Dictionary) -> Signal:
	var r := prepare(scene)
	if active:
		_queue.append(r)
	else:
		_start(r)
	return r.done


## Parse and sort a scene (public so tests and tools can validate scene data without playing it).
func prepare(scene: Dictionary) -> Run:
	var r := Run.new()
	r.scene = scene
	r.id = str(scene.get("id", "scene"))
	r.marks = scene.get("marks", {})
	r.skippable = bool(scene.get("skippable", true))
	r.letterbox = bool(scene.get("letterbox", true))
	var list: Array = []
	var i := 0
	for c in scene.get("cues", []):
		if typeof(c) != TYPE_DICTIONARY:
			push_warning("director: scene %s cue %d is not a dictionary" % [r.id, i])
			continue
		var d: Dictionary = (c as Dictionary).duplicate()
		d["at"] = float(d.get("at", 0.0))
		d["_i"] = i
		if str(d.get("do", "")) == "say" and not d.has("dur"):
			d["dur"] = Phone.line_time(str(d.get("text", "")))
		list.append(d)
		i += 1
	list.sort_custom(func(a, b): return a.at < b.at or (a.at == b.at and a._i < b._i))
	var end := float(scene.get("length", 0.0))
	for d in list:
		end = maxf(end, float(d.at) + float(d.get("dur", 0.0)))
	r.cues = list
	r.length = end
	return r


## Skip the playing scene: everything still to come is applied at once (camera to its last mark, characters
## put on their marks, custom cues emitted with skipped = true), then the scene ends.
func skip() -> void:
	if not active or cur == null:
		return
	var still: Dictionary = walking.duplicate()
	walking.clear()
	for id in still:
		_put(id, still[id])
	if cam_moving:
		_apply_cam(cam_to)
		cam_moving = false
	while next_i < cur.cues.size():
		var c: Dictionary = cur.cues[next_i]
		next_i += 1
		match str(c.get("do", "")):
			"cam":
				_apply_cam(mark(c.get("to")))
				if c.has("fov") and cam != null:
					cam.fov = float(c.fov)
			"walk", "place":
				_put(str(c.get("actor", "")), mark(c.get("to")))
			"call":
				cue.emit(str(c.get("name", "")), c, true)
	_end(true)


## End the playing scene now, as skipped, with no cues applied or emitted (its mission was abandoned).
## A queued scene starts next as usual.
func stop() -> void:
	if active and cur != null:
		walking.clear()
		_end(true)


## True while main's load screen is up (game.waiting_spawn): a scene started then (a story mission's opening
## scene, entered as the mission starts) waits for the load to finish instead of playing unseen behind it.
func _loading() -> bool:
	return game != null and is_instance_valid(game) and game.get("waiting_spawn") == true


func _process(dt: float) -> void:
	if active and _loading():
		if _ui: _skip_hint.visible = false      # nothing to skip yet: the key does nothing behind the loading screen
		return
	if active and _ui and cur != null: _skip_hint.visible = cur.skippable
	if active and cur != null and cur.skippable and since_start > SKIP_GRACE and InputMap.has_action(SKIP_ACTION) \
			and Input.is_action_just_pressed(SKIP_ACTION):
		skip()
		return
	tick(dt)


## Advance by dt seconds (headless tests call this directly).
func tick(dt: float) -> void:
	_animate_letterbox(dt)
	if not _moves.is_empty():
		_move_actors(dt)
	if not active:
		return
	since_start += dt
	if wait_actor != "":
		wait_left -= dt
		if not walking.has(wait_actor) or wait_left <= 0.0:
			wait_actor = ""
	if wait_actor == "":
		# hold the scene clock while a voiced scene line (scripts/voice_player.gd) is still playing and the next
		# cue is another line, so a line is never cut off by the next (camera moves keep their own clock)
		var v = game.get("voice") if game != null and is_instance_valid(game) else null
		var hold_for_voice: bool = v != null and v.speaking() and v.current_kind == "scene" \
				and next_i < cur.cues.size() and str(cur.cues[next_i].get("do", "")) == "say" \
				and float(cur.cues[next_i].at) <= t + dt
		if not hold_for_voice:
			t += dt
		while next_i < cur.cues.size() and float(cur.cues[next_i].at) <= t:
			var c: Dictionary = cur.cues[next_i]
			next_i += 1
			_fire(c)
			if not active or wait_actor != "":
				break
	if not active:
		return
	if cam_moving:
		cam_t += dt
		var w := 1.0 if cam_dur <= 0.0 else clampf(cam_t / cam_dur, 0.0, 1.0)
		var e := _ease(w, cam_ease)
		_apply_cam(cam_from.interpolate_with(cam_to, e))
		if cam != null and fov_from != fov_to:
			cam.fov = lerpf(fov_from, fov_to, e)
		if w >= 1.0:
			cam_moving = false
	if sub_left > 0.0:
		sub_left -= dt
		if sub_left <= 0.0:
			_show_sub("", "")
	if fade_dur > 0.0:
		fade_t += dt
		fade = lerpf(fade_from, fade_to, clampf(fade_t / fade_dur, 0.0, 1.0))
		if fade_t >= fade_dur:
			fade_dur = 0.0
		_apply_fade()
	if next_i >= cur.cues.size() and t >= cur.length and wait_actor == "" and not cam_moving and sub_left <= 0.0 \
			and fade_dur <= 0.0:
		_end(false)


func _fire(c: Dictionary) -> void:
	match str(c.get("do", "")):
		"cam":
			var to := mark(c.get("to"))
			var dur := float(c.get("dur", 0.0))
			if cam != null:
				fov_from = cam.fov
			fov_to = float(c.get("fov", fov_from))
			if dur <= 0.0:
				_apply_cam(to)
				if cam != null:
					cam.fov = fov_to
				cam_moving = false
			else:
				cam_from = mark(c.get("from")) if c.has("from") else cam_xf
				cam_to = to
				cam_dur = dur
				cam_t = 0.0
				cam_ease = str(c.get("ease", "smooth"))
				cam_moving = true
				_apply_cam(cam_from)
		"say":
			sub_left = float(c.get("dur", 3.0))
			var v = game.get("voice") if game != null and is_instance_valid(game) else null
			if v != null and v.has_method("seconds_for"):
				sub_left = maxf(sub_left, v.seconds_for(str(c.get("who", "")), str(c.get("text", ""))))
			_show_sub(str(c.get("who", "")), str(c.get("text", "")))
		"walk":
			var id := str(c.get("actor", ""))
			var to := mark(c.get("to"))
			var sp := float(c.get("speed", 1.4))
			_ensure_actor(id, to, true)
			if actors.has(id) and (actors[id] as Callable).is_valid():
				walking[id] = to
				placed[id] = to
				_walk_n += 1
				_walk_tok[id] = _walk_n
				(actors[id] as Callable).call(to, sp, _arrived.bind(id, _walk_n))
			else:
				placed[id] = to   # nobody to move: counts as there
		"place":
			_put(str(c.get("actor", "")), mark(c.get("to")))
		"wait":
			var id := str(c.get("actor", ""))
			if walking.has(id):
				wait_actor = id
				t = float(c.at)   # the clock stops at the wait, not at the end of this frame
				wait_left = float(c.get("max", DEFAULT_WAIT))
		"fade":
			fade_from = fade
			fade_to = clampf(float(c.get("to", 1.0)), 0.0, 1.0)
			fade_dur = float(c.get("dur", 0.0))
			fade_t = 0.0
			if fade_dur <= 0.0:
				fade = fade_to
				_apply_fade()
		"letterbox":
			letter_goal = 1.0 if bool(c.get("on", true)) else 0.0
		"call":
			cue.emit(str(c.get("name", "")), c, false)
		_:
			push_warning("director: unknown cue '%s' in %s" % [c.get("do", ""), cur.id if cur else "?"])


func _arrived(id: String, tok: int) -> void:
	if int(_walk_tok.get(id, -1)) == tok:
		walking.erase(id)


func _put(id: String, xf: Transform3D) -> void:
	if id == "":
		return
	_ensure_actor(id, xf, false)
	placed[id] = xf
	walking.erase(id)
	_walk_n += 1
	_walk_tok[id] = _walk_n
	if actors.has(id) and (actors[id] as Callable).is_valid():
		# a valid done callable, so actor code may call it without checking
		(actors[id] as Callable).call(xf, 0.0, _arrived.bind(id, _walk_n))


func _notification(what: int) -> void:
	# hide the bars and the fade while the game is paused, so the pause menu (CanvasLayer 1) shows
	if _layer == null:
		return
	if what == NOTIFICATION_PAUSED:
		_layer.visible = false
	elif what == NOTIFICATION_UNPAUSED:
		_layer.visible = true


func _start(r: Run) -> void:
	cur = r
	active = true
	t = 0.0
	since_start = 0.0
	next_i = 0
	wait_actor = ""
	walking.clear()
	cam_moving = false
	sub_left = 0.0
	fade = 0.0
	fade_dur = 0.0
	if cam != null:
		saved_fov = cam.fov
		fov_from = cam.fov
		fov_to = cam.fov
		cam_xf = cam.global_transform if cam.is_inside_tree() else cam.transform
	letter_goal = 1.0 if r.letterbox else 0.0
	var pl := _player()
	if pl != null and "control_enabled" in pl:
		_ctl_saved = pl.get("control_enabled")
		pl.set("control_enabled", false)     # no walking off mid-scene
	if _ui:
		_skip_hint.visible = r.skippable and not _loading()
		_skip_hint.text = "[%s] skip" % _key_name()
	_apply_fade()
	scene_started.emit(r.id)


func _end(skipped: bool) -> void:
	var r := cur
	_show_sub("", "")
	sub_left = 0.0
	cam_moving = false
	fade = 0.0
	fade_dur = 0.0
	_apply_fade()
	if cam != null:
		cam.fov = saved_fov
	letter_goal = 0.0
	if _ui:
		_skip_hint.visible = false
	active = false
	cur = null
	wait_actor = ""
	walking.clear()
	if _moves.has("sam"):
		var mv: Dictionary = _moves["sam"]
		if bool(mv.player):
			_stop_player_walk()          # control goes back to the player now
	for id in _temp_cast.keys():
		despawn_cast(id)
	_temp_cast.clear()
	var pl := _player()
	if pl != null and _ctl_saved != null:
		pl.set("control_enabled", _ctl_saved)
	_ctl_saved = null
	r.done.emit(skipped)
	scene_finished.emit(r.id, skipped)
	if not active and not _queue.is_empty():
		_start(_queue.pop_front())


# ---------------- marks ----------------

## Height of what a figure stands on at x, z. Terrain.ground() gives the higher of two roads that share a point, up to
## 0.8 m over the road that is drawn where they meet, so the real surface is felt for near it.
func floor_y(x: float, z: float) -> float:
	var y := Terrain.ground(x, z)
	if not (game is Node3D) or not (game as Node3D).is_inside_tree():
		return y
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + 0.9, z), Vector3(x, y - 1.2, z), Layers.SOLID)
	var hit := (game as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	return y if hit.is_empty() else float(hit.position.y)


## Turn any mark form into a Transform3D (see the format above).
func mark(m: Variant, depth := 0) -> Transform3D:
	if m is Transform3D:
		return m
	if m is Vector3:
		return Transform3D(Basis(), m)
	if m is String or m is StringName:
		var marks: Dictionary = cur.marks if cur != null else {}
		if depth < 8 and marks.has(str(m)):
			return mark(marks[str(m)], depth + 1)
		push_warning("director: no mark named '%s'" % m)
		return cam_xf
	if m is Array and (m as Array).size() >= 3:
		return Transform3D(Basis(), _v3(m))
	if m is Dictionary:
		var d: Dictionary = m
		var pos := _v3(d.get("pos", [0, 0, 0]))
		if d.has("above_ground"):
			pos.y = floor_y(pos.x, pos.z) + float(d.above_ground)
		var basis := Basis()
		if d.has("look"):
			var dir := _v3(d.look) - pos
			if dir.length_squared() > 1e-6:
				var up := Vector3.UP if absf(dir.normalized().y) < 0.999 else Vector3.BACK
				basis = Basis.looking_at(dir, up)
		elif d.has("yaw") or d.has("pitch"):
			basis = Basis.from_euler(Vector3(deg_to_rad(float(d.get("pitch", 0.0))), deg_to_rad(float(d.get("yaw", 0.0))), 0.0))
		return Transform3D(basis, pos)
	push_warning("director: unreadable mark %s" % str(m))
	return cam_xf


static func _v3(a: Variant) -> Vector3:
	if a is Vector3:
		return a
	if a is Array and (a as Array).size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO


static func _ease(w: float, kind: String) -> float:
	match kind:
		"linear":
			return w
		"in":
			return w * w
		"out":
			return 1.0 - (1.0 - w) * (1.0 - w)
		_:
			return w * w * (3.0 - 2.0 * w)


func _apply_cam(xf: Transform3D) -> void:
	cam_xf = xf
	if cam == null:
		return
	if cam.is_inside_tree():
		cam.global_transform = xf
	else:
		cam.transform = xf


# ---------------- look ----------------

func speaker_name(id: String) -> String:
	var c: Dictionary = cast.get(id, {})
	return str(c.get("short", id.capitalize())) if not c.is_empty() else id.capitalize()


func speaker_colour(id: String) -> Color:
	var h := str(cast.get(id, {}).get("colour", ""))
	return Color.html(h) if h != "" and Color.html_is_valid(h) else Color(1, 0.85, 0.5)


func subtitles_on() -> bool:
	return bool(Settings.get_value("story", "subtitles"))


func _show_sub(who: String, text: String) -> void:
	sub_who = who
	sub_text = text
	if text != "":
		line_shown.emit(who, text)
	if not _ui:
		return
	if text == "" or not subtitles_on():
		_sub.visible = false
		return
	var size: int = SUB_SIZES[clampi(int(Settings.get_value("story", "subtitle_size")), 0, SUB_SIZES.size() - 1)]
	_sub.add_theme_font_size_override("normal_font_size", size)
	_sub.add_theme_font_size_override("bold_font_size", size)
	var body := text.replace("[", "[lb]")
	if who != "":
		_sub.text = "[center]%s[/center]" % PlaySettings.on_band("[b][color=#%s]%s:[/color][/b] %s" % [speaker_colour(who).to_html(false), speaker_name(who).replace("[", "[lb]"), body])
	else:
		_sub.text = "[center]%s[/center]" % PlaySettings.on_band(body)
	_sub.visible = true


func _apply_fade() -> void:
	if _ui:
		_fade.visible = fade > 0.001
		_fade.color = Color(0, 0, 0, fade)


func _animate_letterbox(dt: float) -> void:
	if letter == letter_goal:
		return
	letter = move_toward(letter, letter_goal, dt / BAR_TIME)
	if not _ui:
		return
	var h := get_viewport().get_visible_rect().size.y * BAR_FRACTION * _ease(letter, "smooth") if is_inside_tree() else 0.0
	_top.offset_bottom = h
	_bottom.offset_top = -h
	_top.visible = letter > 0.0
	_bottom.visible = letter > 0.0


func _build_ui() -> void:
	_ui = true
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.visible = false
	_layer.add_child(_fade)
	_top = ColorRect.new()
	_top.color = Color.BLACK
	_top.anchor_right = 1.0
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.visible = false
	_layer.add_child(_top)
	_bottom = ColorRect.new()
	_bottom.color = Color.BLACK
	_bottom.anchor_top = 1.0
	_bottom.anchor_right = 1.0
	_bottom.anchor_bottom = 1.0
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.visible = false
	_layer.add_child(_bottom)
	_sub = RichTextLabel.new()
	_sub.bbcode_enabled = true
	_sub.fit_content = true
	_sub.scroll_active = false
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub.anchor_left = 0.15
	_sub.anchor_right = 0.85
	_sub.anchor_top = 1.0
	_sub.anchor_bottom = 1.0
	_sub.offset_top = -210.0
	_sub.offset_bottom = -120.0
	_sub.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sub.add_theme_color_override("default_color", Color.WHITE)
	_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_sub.add_theme_constant_override("outline_size", 6)
	_sub.visible = false
	_layer.add_child(_sub)
	_skip_hint = Label.new()
	_skip_hint.anchor_left = 1.0
	_skip_hint.anchor_right = 1.0
	_skip_hint.anchor_top = 1.0
	_skip_hint.anchor_bottom = 1.0
	_skip_hint.offset_left = -200.0
	_skip_hint.offset_right = -24.0
	_skip_hint.offset_top = -44.0
	_skip_hint.offset_bottom = -16.0
	_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	_skip_hint.add_theme_font_size_override("font_size", 16)
	_skip_hint.visible = false
	_layer.add_child(_skip_hint)


func _key_name() -> String:
	for ev in InputMap.action_get_events(SKIP_ACTION):
		if ev is InputEventKey:
			return OS.get_keycode_string((ev as InputEventKey).physical_keycode)
	return SKIP_ACTION
