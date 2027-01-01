extends Node3D
## Ghosts of Medway's legends (roadmap 2.0.0; STORY_MODE missions 8, 9, 12, 13, 15 and the ghost-hunt side jobs).
## Each ghost has a body and clothes of its own (chars/ghosts/, MODELS below; 2.8.0): one closed skin, so nothing inside shows, on the
## shared figure rig (scripts/figure.gd), drawn with one translucent, glowing shader and a depth pass before it. GHOST_LOOK "old" (or
## missing files): the ordinary figure as before, with every part given one translucent, glowing shader
## (fresnel rim, slow drifting shimmer, faint scan bands) that fades in and out through a noisy dissolve, plus a
## small cold light so it glows on walls at night. Original looks, no likeness of anyone real:
##   "lady"        the Lady on the Walls: long hair, long dress; walks the castle battlements; guards who see her
##                 run (stealth.scare)
##   "soldier"     a soldier in an old uniform with a tall cap; leads the way out of the tunnels, then is gone
##   "boy"         a boy in old-fashioned clothes and a cap; leads along the river path, waits if Sam lags
##   "hitchhiker"  the woman in white; appears in the car's passenger seat, says one line, vanishes
## Ghost hunts: photo spots registered with add_spot(); the "photo" action (T) takes a picture that counts when a
## spot is in frame, near enough, unblocked and it is night.
##
## ======================================== INTEGRATION (main.gd) ========================================
## 1. const Ghosts = preload("res://scripts/ghosts.gd");  var ghosts: Node3D = null
## 2. In _setup_world(), after player / car_entry / cam / daynight (and stealth, for the Lady's scare):
##        ghosts = Ghosts.new(); ghosts.name = "Ghosts"; add_child(ghosts); ghosts.setup(self)
##    setup() adds the input action "photo" (T) if missing and its own CanvasLayer (layer 4: flash + caption).
## 3. _unhandled_input(e), next to the missions branch (after the director's `return`):
##        elif ghosts != null and ghosts.handle_input(e):
##            pass
## 4. On menu return and on teleports: ghosts.clear()   (photo spots and photographed ids are kept)
## 5. Save (missions / savegame owner): ghosts.photo_ids() -> Array[String]; restore with
##    ghosts.restore_photos(ids). Optional row for controls.gd ACTIONS: ["photo", "Take photo", [KEY_T], [], [], [], "play"].
## Reads (optional): game.player, game.car_entry (focus_position(), driving()), game.car (style, the seat),
## game.cam, game.daynight.night, game.stealth.scare(), game.missions._queue_sub(speaker, text, secs) (lines
## go through the mission subtitle queue; otherwise only the `said` signal fires).
##
## API
##   setup(game)
##   spawn(id: String, kind: String, pos: Vector3, yaw := 0.0, opts := {}) -> Node3D     fades in
##   walk_route(id, route: Array, opts := {}) -> void   loops; opts speed (1.1), loop (true), scare_radius (14),
##                                                      scare_secs (6)
##   lead(id, route: Array, opts := {}) -> void         opts speed (1.6), wait_dist (9), resume_dist (5),
##                                                      vanish_at_end (true), end_line ("" ), speaker
##   ride_passenger(id := "hitchhiker", line := "Not the bridge.", opts := {}) -> Node3D
##                                                      opts car (game.car), speaker ("Passenger"), appear (1.4 s),
##                                                      hold (1.0 s after the line), line_secs (3.0),
##                                                      fade_out (1.2 s)
##   Ghosts spawned while a mission runs fade out by themselves once missions.state is "idle" again (passed or
##   abandoned: missions.abort() emits no signal); opts "keep": true on spawn() opts out.
##   say(id, text, secs := 3.0)    vanish(id, secs := 1.5)    remove(id)    clear()
##   exists(id) -> bool   is_waiting(id) -> bool   route_index(id) -> int   fade_of(id) -> float   node(id) -> Node3D
##   Photos: add_spot(id, pos, label := "", max_dist := 60.0), remove_spot(id), take_photo(cam := null) -> Dictionary
##           {"ok": bool, "spot": id or "", "reason": "ok" | "day" | "off_frame" | "too_far" | "blocked" | "none"
##            | "already"}; static photo_reason(cam_xf, fov_deg, aspect, spot, night, max_dist, frame := 0.8)
##           photographed: Dictionary id -> true;  photo_enabled := true
##   Signals: said(speaker, text, secs), arrived(id), vanished(id), waiting_changed(id, waiting),
##            photo_taken(spot_id, ok, reason)
## Test: godot --headless --path . --script res://tools/ghosts_test.gd
## Cost: at most a handful of ghosts; each is moved every frame (no allocation); the Lady's scare check runs
## four times a second. One OmniLight3D per ghost (no shadow).
## =========================================================================================================

const Figure = preload("res://scripts/figure.gd")
const Layers = preload("res://scripts/layers.gd")

signal said(speaker: String, text: String, secs: float)
signal arrived(id: String)
signal vanished(id: String)
signal waiting_changed(id: String, waiting: bool)
signal photo_taken(spot_id: String, ok: bool, reason: String)

const FADE_IN := 1.4
const SCARE_DT := 0.25
const NIGHT_PHOTO := 0.5          # daynight.night needed for a ghost photo
const PHOTO_FRAME := 0.8          # the spot must be within this fraction of the frame from the centre
const TURN := 4.0
const LADY_GLOW := 2.3            # guards see the top of her light, this far over her chest: it shows above a parapet
const WALL_STEP := 1.0            # m between the points a route along the castle wall is cut into

## "sex" / "outfit" dress the skinned characters (figure.gd 2.0.0); the capsule figure ignores them.
const LOOKS := {
	"lady": {"skin": "#e8eef5", "hair": "#d9e2ee", "top": "#f2f4f8", "legs": "#f2f4f8", "shoes": "#e0e6ee",
		"height": 1.66, "build": 0.84, "hair_style": "long", "sleeves": "long",
		"tint": Color(0.72, 0.85, 1.0), "dress": true,
		"sex": "F", "outfit": ["long_coat", "leggings", "shoes", "bun", "scarf"]},
	"soldier": {"skin": "#e2e2d8", "hair": "#c9c9bc", "top": "#9a3a34", "legs": "#e8e4d4", "shoes": "#202020",
		"height": 1.76, "build": 1.0, "hair_style": "short", "sleeves": "long",
		"tint": Color(0.8, 0.95, 0.9), "hat": "shako",
		"sex": "M", "outfit": ["tweed_coat", "office_trousers", "boots_tall", "short"]},
	"boy": {"skin": "#ecebe4", "hair": "#bfb6a0", "top": "#6b5a44", "legs": "#e8e1cc", "shoes": "#2a2a2a",
		"height": 1.36, "build": 0.82, "hair_style": "short", "sleeves": "long",
		"tint": Color(0.85, 0.92, 1.0), "hat": "cap",
		"sex": "M", "outfit": ["hoodie", "work_trousers", "boots", "short_full", "scarf"]},
	"hitchhiker": {"skin": "#eef0f4", "hair": "#e4e8ee", "top": "#ffffff", "legs": "#ffffff", "shoes": "#f0f0f0",
		"height": 1.68, "build": 0.84, "hair_style": "long", "sleeves": "long",
		"tint": Color(0.92, 0.95, 1.0), "dress": true,
		"sex": "F", "outfit": ["long_coat", "leggings", "shoes", "long"]},
}

## Which ghosts the game shows. "new": bodies and clothes of their own; "old": the ordinary figures of 2.7.0.
## (Not in a release: MEDWAY_GHOSTS in the environment chooses instead, so that every test can be run with both.)
const GHOST_LOOK := "new"
const DIR := "res://chars/ghosts/"
## As in figure.gd's NEW_MODELS, but put there only while a ghost of that kind is wanted (_need()), so that nothing is loaded for a
## ghost who is not on stage. "hem": below this height above the feet it thins out; "glow": how bright (1.3).
const MODELS := {
	"lady": {"height": 1.66, "stride": 0.916, "hem": 0.55},
	"soldier": {"height": 1.76, "stride": 1.03, "hem": 0.35},
	"boy": {"height": 1.38, "stride": 0.795, "hem": 0.3},
	"hitchhiker": {"height": 1.68, "stride": 0.951, "hem": 0.4, "glow": 0.95},
}
const NEAR := 10.0                # m: to here the near mesh, then the middle one, from MID on the far one
const MID := 26.0
const KEEP_S := 20.0              # s the files of a ghost who has gone stay loaded
const DRAG_S := 0.05              # loose cloth and hair stay behind by this many seconds of the ghost's way ...
const DRAG_MOST := 0.10           # ... but no more than this (m)

const SHADER_CODE := """
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never;

uniform vec4 tint : source_color = vec4(0.75, 0.88, 1.0, 1.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float glow = 1.3;
uniform float seed = 0.0;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	float drift = vnoise(vec2(wpos.x * 2.5 + wpos.z * 2.5, wpos.y * 3.0 - TIME * 0.7 + seed));
	float band = 0.5 + 0.5 * sin(wpos.y * 38.0 - TIME * 2.6);
	float dis = vnoise(vec2(wpos.x * 6.0 + wpos.z * 4.0 + seed, wpos.y * 6.0));
	float cut = fade * 1.1 - 0.05;
	if (dis > cut) {
		discard;
	}
	float edge = smoothstep(cut - 0.1, cut, dis) * step(fade, 0.98);
	float flick = 0.9 + 0.1 * sin(TIME * 7.1 + seed * 3.0);
	float a = (0.16 + 0.84 * fres) * (0.7 + 0.3 * drift) * (0.88 + 0.12 * band) * flick * fade;
	ALBEDO = tint.rgb * glow;
	ALPHA = clamp(a + edge * 0.9, 0.0, 1.0);
}
"""

static var _shader: Shader = null
static var _pics := {}            # kind -> [colour, normal] of the ghosts that are loaded

var game: Node = null
## The person ghosts lead and wait for; setup() uses game.player. Tests set it (or watcher_pos) directly.
var watcher: Node3D = null
var watcher_pos := Vector3.INF
var night_override := -1.0
var photo_enabled := true
var ghosts := {}                  # id -> state Dictionary
var spots := {}                   # id -> {"pos", "label", "max_dist"}
var photographed := {}            # id -> true
var _layer: CanvasLayer
var _flash: ColorRect
var _caption: Label
var _flash_t := 0.0
var _cap_t := 0.0
var _scare_t := 0.0
var _ray := PhysicsRayQueryParameters3D.new()
var _mission := ""                # the mission whose ghosts have been asked for
var _look_t := 0.0
var _idle_s := 0.0


func setup(g: Node) -> void:
	game = g
	if g != null and g.get("player") is Node3D:
		watcher = g.get("player")
	_ray.collision_mask = Layers.SIGHT_MASK
	ensure_actions()
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 4
		add_child(_layer)
		_flash = ColorRect.new()
		_flash.color = Color(1, 1, 1, 0)
		_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(_flash)
		_caption = Label.new()
		_caption.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_caption.offset_top = -170
		_caption.add_theme_font_size_override("font_size", 22)
		_caption.add_theme_constant_override("outline_size", 6)
		_caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_layer.add_child(_caption)


static func ensure_actions() -> void:
	if not InputMap.has_action("photo"):
		InputMap.add_action("photo", 0.3)
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_T
		InputMap.action_add_event("photo", ev)


func handle_input(e: InputEvent) -> bool:
	if photo_enabled and not spots.is_empty() and e.is_action_pressed("photo"):
		take_photo()
		return true
	return false


static func ghost_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	return _shader


# ---------------- bodies of their own ----------------

static func new_look() -> bool:
	if OS.is_debug_build() and OS.has_environment("MEDWAY_GHOSTS"):
		return OS.get_environment("MEDWAY_GHOSTS") == "new"
	return GHOST_LOOK == "new"


static func _files(kind: String) -> Array[String]:
	return [DIR + "ghost_%s.glb" % kind, DIR + "ghost_%s_c.png" % kind, DIR + "ghost_%s_n.png" % kind]


## Have a ghost's files read on another thread: when the mission that brings it begins.
static func request(kind: String) -> void:
	if not new_look() or not MODELS.has(kind) or _pics.has(kind):
		return
	for f in _files(kind):
		if ResourceLoader.exists(f):
			ResourceLoader.load_threaded_request(f)


## Make a ghost's body ready (waits for request()). False: the ordinary figure is used.
static func _need(kind: String) -> bool:
	if not new_look() or not MODELS.has(kind):
		return false
	if _pics.has(kind):
		return true
	var fs := _files(kind)
	for f in fs:
		if not ResourceLoader.exists(f):
			push_warning("ghosts.gd: %s is missing, the ordinary figure is used" % f)
			return false
	var m: Dictionary = MODELS[kind]
	Figure.NEW_MODELS["ghost_" + kind] = {"file": fs[0], "mats": "", "height": m.height, "stride": m.stride, "near": NEAR, "mid": MID}
	if not Figure.load_new(["ghost_" + kind]):
		_drop(kind)
		return false
	_pics[kind] = [_fetch(fs[1]), _fetch(fs[2])]
	return true


static func _fetch(f: String) -> Resource:
	if ResourceLoader.load_threaded_get_status(f) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
		return ResourceLoader.load_threaded_get(f)
	return load(f)


## Let go of a ghost's files (nobody of that kind may be about).
static func _drop(kind: String) -> void:
	_pics.erase(kind)
	Figure.NEW_MODELS.erase("ghost_" + kind)
	Figure._new_lib.erase("ghost_" + kind)


## Twice a second: a mission has begun, its ghosts are read ahead; nobody has been about for a while, their files go.
func _watch_files(dt: float) -> void:
	_look_t -= dt
	if _look_t > 0.0:
		return
	_look_t = 0.5
	var ms = game.get("missions") if game != null else null
	var act = ms.get("active") if ms != null else null
	var id := str(act.get("id", "")) if act is Dictionary else ""
	if id != _mission:
		_mission = id
		for kind in kinds_of(act if act is Dictionary else {}):
			request(kind)
	_idle_s = 0.0 if not ghosts.is_empty() or id != "" else _idle_s + 0.5
	if _idle_s > KEEP_S:
		_idle_s = 0.0
		for kind in _pics.keys():
			_drop(kind)


## The kinds of ghost a mission brings.
static func kinds_of(mission: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for s in mission.get("steps", []):
		if s is Dictionary and str(s.get("type", "")) in ["ghost", "ghost_lead"]:
			var k := str(s.get("kind", "hitchhiker" if str(s.get("do", "")) == "passenger" else ""))
			if MODELS.has(k) and not out.has(k):
				out.append(k)
	return out


## The two materials of a ghost with a body of its own: the picture, and as its next pass the depth laid down before it.
static func _new_material(kind: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(DIR + "ghost.gdshader")
	mat.render_priority = 2
	mat.set_shader_parameter("colour_map", _pics[kind][0])
	mat.set_shader_parameter("normal_map", _pics[kind][1])
	mat.set_shader_parameter("hem", MODELS[kind].hem)
	mat.set_shader_parameter("glow", MODELS[kind].get("glow", 1.3))
	var deep := ShaderMaterial.new()
	deep.shader = load(DIR + "ghost_depth.gdshader")
	deep.render_priority = 1
	mat.next_pass = deep
	return mat


static func _set_mat(mat: ShaderMaterial, what: String, v: Variant) -> void:
	mat.set_shader_parameter(what, v)
	if mat.next_pass is ShaderMaterial:
		(mat.next_pass as ShaderMaterial).set_shader_parameter(what, v)


# ---------------- ghosts ----------------

func spawn(id: String, kind: String, pos: Vector3, yaw := 0.0, opts := {}) -> Node3D:
	remove(id)
	var look: Dictionary = LOOKS.get(kind, LOOKS.lady).duplicate()
	if opts.get("look") is Dictionary:
		for k in opts.look:
			look[k] = opts.look[k]
	var own: bool = LOOKS.has(kind) and not look.has("model") and _need(kind)
	if own:
		look["model"] = "ghost_" + kind
	var root := Node3D.new()
	root.name = "Ghost_" + id
	var fig := Figure.new()
	fig.configure(look)
	root.add_child(fig)
	var mat: ShaderMaterial
	if own:
		mat = _new_material(kind)
	else:
		mat = ShaderMaterial.new()
		mat.shader = ghost_shader()
		_dress(fig, look)
	mat.set_shader_parameter("tint", look.get("tint", Color(0.75, 0.88, 1.0)))
	_set_mat(mat, "fade", 0.0)
	_set_mat(mat, "seed", float(hash(id) % 97))
	_ghostify(fig, mat)
	var light := OmniLight3D.new()
	light.light_color = look.get("tint", Color(0.75, 0.88, 1.0))
	light.omni_range = 4.5
	light.light_energy = 0.0
	light.shadow_enabled = false
	light.position = Vector3(0, 1.2, 0)
	root.add_child(light)
	var parent: Node = opts.get("parent", self)
	parent.add_child(root)
	root.position = LmRochester.curtain_snap(pos) if parent == self else pos      # on Rochester Castle's wall: on its walk
	root.rotation.y = yaw
	fig.rotation.y = 0.0
	ghosts[id] = {"id": id, "kind": kind, "node": root, "fig": fig, "mat": mat, "light": light, "fade": 0.0,
		"fade_to": 1.0, "fade_rate": 1.0 / float(opts.get("fade_in", FADE_IN)), "mode": "idle",
		"route": PackedVector3Array(), "idx": 0, "speed": 1.2, "waiting": false, "yaw": yaw, "hs": 0.0,
		"free_after": false, "timers": [], "own": own, "was": Vector3.INF, "drag": Vector3.ZERO, "drag_set": Vector3.ZERO, "mission": _mission_running() and not bool(opts.get("keep", false))}
	return root


func _mission_running() -> bool:
	var ms = game.get("missions") if game != null else null
	return ms != null and str(ms.get("state")) == "running"


## The Lady: walk the route round and round (or once), scaring guards who see her.
func walk_route(id: String, route: Array, opts := {}) -> void:
	var g: Dictionary = ghosts.get(id, {})
	if g.is_empty():
		return
	g.mode = "walk"
	g.route = _on_wall(_points(route), bool(opts.get("loop", true)))
	g.idx = 1 if g.route.size() > 1 else 0
	g.speed = float(opts.get("speed", 1.1))
	g.loop = bool(opts.get("loop", true))
	g.scare_radius = float(opts.get("scare_radius", 14.0))
	g.scare_secs = float(opts.get("scare_secs", 6.0))
	if g.route.size() > 0:
		g.node.position = g.route[0]


## The soldier and the boy: walk the route ahead of the player, wait (facing back) while the player is more
## than wait_dist away, go on once within resume_dist; at the end say end_line and (by default) vanish.
func lead(id: String, route: Array, opts := {}) -> void:
	var g: Dictionary = ghosts.get(id, {})
	if g.is_empty():
		return
	g.mode = "lead"
	g.route = _points(route)
	g.idx = 1 if g.route.size() > 1 else 0
	g.speed = float(opts.get("speed", 1.6))
	g.wait_dist = float(opts.get("wait_dist", 9.0))
	g.resume_dist = float(opts.get("resume_dist", 5.0))
	g.vanish_at_end = bool(opts.get("vanish_at_end", true))
	g.end_line = str(opts.get("end_line", ""))
	g.speaker = str(opts.get("speaker", ""))
	g.waiting = false
	if g.route.size() > 0:
		g.node.position = g.route[0]


## The Hitchhiker: in the passenger seat of the car, fades in, says the line, fades out and is gone.
func ride_passenger(id := "hitchhiker", line := "Not the bridge.", opts := {}) -> Node3D:
	var car: Node3D = opts.get("car", game.get("car") if game != null else null)
	var seat := Vector3(0.38, 0.55, 0.1)
	if car != null and car.get("style") != null:
		var CE = load("res://scripts/car_entry.gd")
		var s: Vector3 = CE.seat_local(str(car.style))
		seat = Vector3(-s.x, s.y - CE.SEAT_SINK, s.z)       # the driver sits at -X (right-hand drive); the passenger at +X
	var fig_h := 0.94 * float(LOOKS.hitchhiker.height) / 1.78
	var o := opts.duplicate()
	o["parent"] = car if car != null else self
	var root := spawn(id, "hitchhiker", seat - Vector3(0, fig_h, 0), PI, o)
	var g: Dictionary = ghosts[id]
	if g.own:
		root.position = seat - Vector3(0, g.fig.hip_height(), 0)
		g.fig.passenger_pose = true
	g.fig.play("sit_drive")
	g.mode = "passenger"
	var appear := float(opts.get("appear", FADE_IN))
	var secs := float(opts.get("line_secs", 3.0))
	g.timers = [[appear, "say", str(opts.get("speaker", "Passenger")), line, secs],
		[appear + secs + float(opts.get("hold", 1.0)), "vanish", float(opts.get("fade_out", 1.2))]]
	return root


func say(id: String, text: String, secs := 3.0, speaker := "") -> void:
	var who := speaker
	if who == "" and ghosts.has(id):
		who = {"lady": "The Lady", "soldier": "Soldier", "boy": "Boy", "hitchhiker": "Passenger"}.get(ghosts[id].kind, "")
	said.emit(who, text, secs)
	var ms = game.get("missions") if game != null else null
	if ms != null and ms.has_method("queue_sub"):
		ms.queue_sub(who, text, secs)
	elif ms != null and ms.has_method("_queue_sub"):
		ms._queue_sub(who, text, secs)


func vanish(id: String, secs := 1.5) -> void:
	if not ghosts.has(id):
		return
	var g: Dictionary = ghosts[id]
	g.fade_to = 0.0
	g.fade_rate = 1.0 / maxf(secs, 0.05)
	g.free_after = true


func remove(id: String) -> void:
	if ghosts.has(id):
		var n: Node = ghosts[id].node
		if is_instance_valid(n):
			n.queue_free()
		ghosts.erase(id)


func clear() -> void:
	for id in ghosts.keys():
		remove(id)


func exists(id: String) -> bool:
	return ghosts.has(id)


func node(id: String) -> Node3D:
	return ghosts[id].node if ghosts.has(id) else null


func is_waiting(id: String) -> bool:
	return ghosts.has(id) and bool(ghosts[id].waiting)


func route_index(id: String) -> int:
	return int(ghosts[id].idx) if ghosts.has(id) else -1


func fade_of(id: String) -> float:
	return float(ghosts[id].fade) if ghosts.has(id) else 0.0


func watcher_position() -> Vector3:
	if watcher_pos != Vector3.INF:
		return watcher_pos
	if game != null:
		var ce = game.get("car_entry")
		if ce != null and ce.has_method("focus_position"):
			return ce.focus_position()
	if watcher != null and is_instance_valid(watcher):
		return watcher.global_position if watcher.is_inside_tree() else watcher.position
	return Vector3.INF


func _process(dt: float) -> void:
	_watch_files(dt)
	step(dt)
	if _flash_t > 0.0:
		_flash_t -= dt
		if _flash:
			_flash.color.a = clampf(_flash_t / 0.25, 0.0, 1.0) * 0.85
	if _cap_t > 0.0:
		_cap_t -= dt
		if _cap_t <= 0.0 and _caption:
			_caption.text = ""


## Moves every ghost by dt (public so tests step it without frames).
func step(dt: float) -> void:
	if ghosts.is_empty():
		return
	_scare_t -= dt
	var do_scare := _scare_t <= 0.0
	if do_scare:
		_scare_t = SCARE_DT
	var wp := watcher_position()
	var ms = game.get("missions") if game != null else null
	var mission_over: bool = ms != null and str(ms.get("state")) == "idle"
	for id in ghosts.keys():
		var g: Dictionary = ghosts[id]
		var n: Node3D = g.node
		if not is_instance_valid(n):
			ghosts.erase(id)
			continue
		if mission_over and g.get("mission", false) and not g.free_after:
			vanish(id, 1.0)              # the mission that brought this ghost has ended (passed or abandoned)
		# fade
		if g.fade != g.fade_to:
			g.fade = move_toward(g.fade, g.fade_to, g.fade_rate * dt)
			_set_mat(g.mat, "fade", g.fade)
			g.light.light_energy = 0.7 * g.fade
			if g.fade <= 0.0 and g.free_after:
				vanished.emit(id)
				remove(id)
				continue
		# scripted timers (the Hitchhiker's line and exit)
		if not g.timers.is_empty():
			for t in g.timers:
				t[0] -= dt
			while not g.timers.is_empty() and g.timers[0][0] <= 0.0:
				var t: Array = g.timers.pop_front()
				if t[1] == "say":
					say(id, t[3], t[4], t[2])
				elif t[1] == "vanish":
					vanish(id, t[2])
		var spd := 0.0
		match g.mode:
			"walk":
				spd = _walk(g, dt)
				if do_scare and g.fade > 0.5:
					var st = game.get("stealth") if game != null else null
					if st != null and st.has_method("scare"):
						st.scare(n.global_position + Vector3(0, LADY_GLOW, 0), g.scare_radius, true, g.scare_secs)
			"lead":
				var d := Vector2(n.position.x - wp.x, n.position.z - wp.z).length() if wp != Vector3.INF else 0.0
				var was: bool = g.waiting
				if g.waiting and d <= g.resume_dist:
					g.waiting = false
				elif not g.waiting and d > g.wait_dist and g.idx < g.route.size():
					g.waiting = true
				if was != g.waiting:
					waiting_changed.emit(id, g.waiting)
				if g.waiting:
					var to := wp - n.position
					g.yaw = _turn(g.yaw, atan2(-to.x, -to.z), TURN * dt)
				else:
					spd = _walk(g, dt)
		g.hs = spd
		n.rotation.y = g.yaw
		if g.mode != "passenger":
			g.fig.set_motion(spd, true, 0.0)
			if g.own:
				_trail(g, dt)


## Loose cloth and hair stay a little behind when the ghost walks.
func _trail(g: Dictionary, dt: float) -> void:
	var p: Vector3 = g.node.position
	var way: Vector3 = p - g.was if g.was != Vector3.INF else Vector3.ZERO
	g.was = p
	var goal := Vector3.ZERO
	if dt > 0.0 and way.length() < 1.0:
		goal = Vector3(-way.x, 0.0, -way.z) / dt * DRAG_S
	g.drag = (g.drag as Vector3).lerp(goal.limit_length(DRAG_MOST), 1.0 - exp(-3.0 * dt))
	if (g.drag as Vector3).distance_squared_to(g.drag_set) > 0.000004:
		g.drag_set = g.drag
		_set_mat(g.mat, "drag", g.drag)


## One frame along the route; returns the speed used. Handles the end of the route.
func _walk(g: Dictionary, dt: float) -> float:
	var r: PackedVector3Array = g.route
	var n: Node3D = g.node
	if r.size() < 2 or g.idx >= r.size():
		return 0.0
	var goal: Vector3 = r[g.idx]
	var d := goal - n.position
	var fl := Vector2(d.x, d.z).length()
	var stepl: float = g.speed * dt
	if fl <= stepl:
		n.position = goal
		g.idx += 1
		if g.idx >= r.size():
			if g.mode == "walk" and g.get("loop", true):
				g.idx = 0
			else:
				_route_end(g)
				return 0.0
		return g.speed
	n.position += d / maxf(d.length(), 0.0001) * minf(stepl, d.length())
	g.yaw = _turn(g.yaw, atan2(-d.x, -d.z), TURN * dt)
	return g.speed


func _route_end(g: Dictionary) -> void:
	var id: String = g.id
	g.mode = "idle"
	arrived.emit(id)
	if g.get("end_line", "") != "":
		say(id, g.end_line, 3.0, g.get("speaker", ""))
	if g.get("vanish_at_end", false):
		vanish(id, 1.6)


static func _turn(from: float, to: float, max_step: float) -> float:
	return from + clampf(wrapf(to - from, -PI, PI), -max_step, max_step)


static func _points(route: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in route:
		if p is Node3D:
			out.append((p as Node3D).global_position)
		elif p is Vector3:
			out.append(p)
		elif p is Array and p.size() >= 3:
			out.append(Vector3(float(p[0]), float(p[1]), float(p[2])))
	return out


## A route along Rochester Castle's curtain wall, laid on the wall walk: every point put on it and the stretches
## between cut into WALL_STEP pieces that follow its ups and downs (the way back to the start too, for a loop). Any
## other route comes back as it is.
static func _on_wall(r: PackedVector3Array, loop: bool) -> PackedVector3Array:
	var on := false
	var pts := PackedVector3Array()
	for p in r:
		var q := LmRochester.curtain_snap(p)
		on = on or not is_nan(LmRochester.curtain_walk_y(q.x, q.z))
		pts.append(q)
	if not on or pts.size() < 2:
		return r
	var out := PackedVector3Array()
	var n := pts.size()
	for i in (n if loop else n - 1):
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var cuts := maxi(1, ceili(Vector2(b.x - a.x, b.z - a.z).length() / WALL_STEP))
		for k in cuts:
			var c := LmRochester.curtain_snap(a.lerp(b, float(k) / cuts), 1.5, 0.0)
			var d := LmRochester.curtain_snap(a.lerp(b, float(k + 1) / cuts), 1.5, 0.0)
			out.append(c)
			if absf(d.y - c.y) > 0.2:                # a step in the walk: taken where it is, not as a long ramp
				for j in range(1, 8):
					out.append(LmRochester.curtain_snap(c.lerp(d, j / 8.0), 1.5, 0.0))
	if not loop:
		out.append(pts[n - 1])
	return out


## Every mesh of the figure (near parts, the far stand-in, the extras) takes the ghost material, no shadows.
func _ghostify(n: Node, mat: Material) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).material_override = mat
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ghostify(c, mat)


## Extras on the rig: a long dress for the Lady and the Hitchhiker, a tall cap for the soldier, a cap for the boy.
func _dress(fig: Node3D, look: Dictionary) -> void:
	var k := float(look.get("height", 1.7)) / 1.78
	if look.get("dress", false):
		# the capsule rig's hips joint, or the skinned figure's seat point (on the Hips bone)
		var hips := fig.find_child("hips", true, false) as Node3D
		if hips == null and fig.has_method("attach"):
			hips = fig.attach("seat")
		if hips:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.17 * k
			cm.bottom_radius = 0.34 * k
			cm.height = 0.82 * k
			cm.radial_segments = 12
			cm.rings = 1
			var mi := MeshInstance3D.new()
			mi.mesh = cm
			mi.position = Vector3(0, -0.4 * k, 0)
			hips.add_child(mi)
	var hat := str(look.get("hat", ""))
	if hat != "":
		var head: Node3D = fig.attach("head")
		if head:
			var hm := CylinderMesh.new()
			hm.radial_segments = 10
			hm.rings = 1
			var mi := MeshInstance3D.new()
			if hat == "shako":
				hm.top_radius = 0.13 * k
				hm.bottom_radius = 0.115 * k
				hm.height = 0.2 * k
				mi.position = Vector3(0, 0.15 * k, 0)
			else:
				hm.top_radius = 0.11 * k
				hm.bottom_radius = 0.12 * k
				hm.height = 0.06 * k
				mi.position = Vector3(0, 0.08 * k, 0)
			mi.mesh = hm
			head.add_child(mi)


# ---------------- ghost hunts: photos ----------------

func add_spot(id: String, pos: Vector3, label := "", max_dist := 60.0) -> void:
	spots[id] = {"pos": pos, "label": label if label != "" else id, "max_dist": max_dist}


func remove_spot(id: String) -> void:
	spots.erase(id)


func photo_ids() -> Array[String]:
	var out: Array[String] = []
	for k in photographed:
		out.append(str(k))
	return out


func restore_photos(ids: Array) -> void:
	photographed.clear()
	for k in ids:
		photographed[str(k)] = true


func night() -> float:
	if night_override >= 0.0:
		return night_override
	var dn = game.get("daynight") if game != null else null
	return float(dn.night) if dn != null else 0.0


## Is spot a good ghost photo from a camera at cam_xf (looking along its -Z) with a vertical fov_deg?
## "day" (not dark enough), "too_far", "off_frame" (behind or outside the central part of the frame) or "ok".
## The line of sight is checked separately (take_photo).
static func photo_reason(cam_xf: Transform3D, fov_deg: float, aspect: float, spot: Vector3, night_v: float,
		max_dist := 60.0, frame := PHOTO_FRAME) -> String:
	if night_v < NIGHT_PHOTO:
		return "day"
	var l := cam_xf.affine_inverse() * spot
	if l.z > -0.5:
		return "off_frame"
	if l.length() > max_dist:
		return "too_far"
	var t := tan(deg_to_rad(fov_deg) * 0.5)
	var ny := (l.y / -l.z) / t
	var nx := (l.x / -l.z) / (t * maxf(aspect, 0.1))
	if absf(nx) > frame or absf(ny) > frame:
		return "off_frame"
	return "ok"


func take_photo(cam: Camera3D = null) -> Dictionary:
	if cam == null:
		cam = game.get("cam") if game != null else null
	if cam == null and is_inside_tree():
		cam = get_viewport().get_camera_3d()
	var res := {"ok": false, "spot": "", "reason": "none"}
	if cam == null:
		return res
	var vs := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16, 9)
	var aspect := vs.x / maxf(vs.y, 1.0)
	var xf := cam.global_transform if cam.is_inside_tree() else cam.transform
	var best_d := INF
	for id in spots:
		var s: Dictionary = spots[id]
		var d: float = xf.origin.distance_to(s.pos)
		if d > float(s.max_dist) * 2.0:
			continue
		var r := photo_reason(xf, cam.fov, aspect, s.pos, night(), float(s.max_dist))
		if r == "ok" and not _clear(xf.origin, s.pos):
			r = "blocked"
		if r == "ok" and photographed.has(id):
			r = "already"
		# report the nearest spot's result, but any good shot wins
		if r == "ok" or (not res.ok and d < best_d):
			best_d = d
			res = {"ok": r == "ok", "spot": id, "reason": r}
			if r == "ok":
				break
	if res.ok:
		photographed[res.spot] = true
	_flash_t = 0.25
	if _caption:
		var lbl: String = spots[res.spot].label if res.spot != "" else ""
		_caption.text = {"ok": "Got it: %s" % lbl, "day": "Too light. Come back after dark.",
			"too_far": "Too far away to see anything.", "off_frame": "Nothing in the shot.",
			"blocked": "Something is in the way.", "already": "Already got %s." % lbl,
			"none": "Nothing here."}.get(res.reason, "")
		_cap_t = 3.0
	photo_taken.emit(res.spot, res.ok, res.reason)
	return res


func _clear(from: Vector3, to: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var w := get_viewport().world_3d
	if w == null:
		return true
	# aim a metre above the spot and stop just short of it, so the wall the legend walks on does not count
	var aim := to + Vector3(0, 1.0, 0)
	var v := aim - from
	if v.length() < 2.0:
		return true
	_ray.from = from
	_ray.to = aim - v.normalized() * 1.5
	return w.direct_space_state.intersect_ray(_ray).is_empty()
