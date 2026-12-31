extends Node3D
## Robson, who is always outside the chicken shop in Gillingham: his own model (res://robson, a NEW_MODELS character of
## figure.gd) with his poses and habits. main.gd places him (Landmarks.robson()) and calls tick() once a frame.
## Nothing is built before the player first comes within BUILD_DIST, and nothing runs beyond FAR_DIST.
## His folded arms, finger on the chin and flexing are clips of the model; the peace sign and the wave are worked out here.
## His colours are true to life and the shop front he stands in gets sky light only, so a soft light that shines on nobody
## else (FILL_LAYER) stands for what the pavement and the shop's lamps would throw on him. His materials are not touched.
## If the model's files are missing he is a kit figure in plain clothes with the same habits.

const Figure = preload("res://scripts/figure.gd")
const KIND := "robson"
const FAR_DIST := 120.0
const BUILD_DIST := 118.0
const POSE_DIST := 45.0          # beyond this no poses are worked out, nothing is said
const LOOK := {"model": KIND, "sex": "M", "height": 1.8, "build": 1.09, "skin": "#eec0a2", "top": "#a3121c", "legs": "#66758a",
	"shoes": "#f4f4f1", "hair": "#4a3120", "accessory": "#2a1a5e", "hair_style": "short",
	"outfit": ["tracksuit_top", "jeans", "trainers", "short", "beard"], "far": "Far_teen"}      # (all but "model": the kit figure)
const NAVY := "#2a3c66"
const DARK_FROM := 20.0          # the puffer goes on
const DARK_TO := 7.0
const LINES := {
	"arms": ["Mind the kerb!", "I'm only waiting.", "Not impressed. Yet.", "Lovely spot, this."],
	"think": ["Is it bucket o'clock yet?", "Could go a bucket.", "Large or extra large?"],
	"flex": ["Feel that. Solid.", "Been training.", "Look at that. All natural."],
	"peace": ["Peace, mate!", "All right, mate?", "Good to see you!"],
	"hop": ["Oi, watch it!", "Steady on!", "Mind the paint. And me!"],
}
const OWN := {"arms": "arms_folded", "think": "finger_on_chin", "flex": "flexing", "peace": "idle", "wave": "idle"}      # pose -> the model's clip
## Skeleton space (metres at 1.78 m tall, +Z forward, +X his left), arms left then right:
## (For his own model these are moved with the shoulder, and only "peace" and "wave" are used: the others are his own clips.)
## wrist, where the elbow points, the way the hand points, the way the palm faces, finger curl.
const POSES := {
	"arms": [[Vector3(-0.07, 1.165, 0.175), Vector3(1, -0.7, 0.1), Vector3(-0.96, 0.16, -0.2), Vector3(0.0, -0.1, -1), 0.35],
		[Vector3(0.03, 1.215, 0.235), Vector3(-1, -0.7, 0.1), Vector3(0.8, 0.45, -0.4), Vector3(-0.4, 0.0, -0.9), 0.6]],
	"think": [[Vector3(-0.05, 1.12, 0.19), Vector3(1, -0.8, 0), Vector3(-1, 0.1, 0.05), Vector3(0, 0.75, -0.65), 0.7],
		[Vector3(-0.07, 1.375, 0.185), Vector3(-0.35, -1, 0.1), Vector3(0.36, 0.86, -0.34), Vector3(0.55, -0.35, -0.75), 1.6]],
	"flex": [[Vector3(0.235, 1.04, 0.03), Vector3(1, 0, -0.35), Vector3(-0.55, -0.25, 0.8), Vector3(-0.85, -0.2, -0.5), 0.5],
		[Vector3(-0.37, 1.645, 0.06), Vector3(-1, -0.25, 0), Vector3(0.3, 0.95, 0.05), Vector3(0.6, 0, -0.8), 1.7]],
	"peace": [[Vector3(0.33, 1.49, 0.21), Vector3(0.7, -1, 0), Vector3(0.12, 1, 0.05), Vector3(0, 0, 1), 1.65],
		[Vector3(-0.33, 1.49, 0.21), Vector3(-0.7, -1, 0), Vector3(-0.12, 1, 0.05), Vector3(0, 0, 1), 1.65]],
	"wave": [null, [Vector3(-0.39, 1.66, 0.12), Vector3(-1, -0.4, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), 0.1]],
}
const KIT_SHOULDER := Vector3(0.18, 1.415, -0.01)      # the shoulder POSES was measured with (left)
const SIDES := ["Left", "Right"]
const FINGERS := ["Index", "Middle", "Ring", "Pinky", "Thumb"]
const STRAIGHT := [-0.20, -0.18, -0.10]                # the rest pose's fingers are a little bent: this straightens them (rad)
const FOLDED := [1.20, 1.55, 0.80]
const THUMB_IN := [0.7, 0.1, 0.1]
const THUMB_OVER := [-0.4, -0.7, -0.6]
const SPLAY := {"Index": 0.13, "Middle": -0.06, "Ring": -0.10, "Pinky": -0.18}

# ---------- name, line and thought bubble ----------
## All three hang on ONE point (HANG) and are set apart only by their pixel offsets, so they lie in one plane square to the view
## and keep the same places to each other from every side, height and distance and in every window. Metres from HANG, up and
## to the right: name and line centred over his head, the bubble beside it, below the line and clear of the name.
## Besides, the bubble is hidden while a line of his shows.
const HANG := Vector3(0.0, 1.70, 0.0)
const NAME_UP := 0.255
const LINE_UP := 0.480
const LINE_FONT := 34
const LINE_PIXEL := 0.005
const BUBBLE_PIXEL := 0.0022
const BUBBLE_AT := Vector2(0.19, 0.275)                # its picture's left and top edge
const BUBBLE_SIZE := Vector2(384, 244)
const BUBBLE_CLOUD := Rect2(108, 18, 276, 214)         # where the cloud is in the picture, outline and all (pixels, y down)
const BUBBLE := "<svg xmlns='http://www.w3.org/2000/svg' width='384' height='244' viewBox='0 0 384 244'>" \
	+ "<g fill='#ffffff' stroke='#4b5260' stroke-width='5'><circle cx='14' cy='122' r='9'/><circle cx='66' cy='112' r='15'/></g>" \
	+ "<g transform='translate(75 -20)'>" \
	+ "<path fill='#ffffff' stroke='#4b5260' stroke-width='5' d='M95 232 C50 236 28 196 52 168 C18 138 40 86 82 92 C90 44 146 26 178 56 C212 22 274 46 274 94 C316 110 316 168 280 182 C284 226 232 248 204 226 C176 254 122 258 95 232 Z'/>" \
	+ "<g stroke='#7a3f16' stroke-width='3' fill='#c67a35'><ellipse cx='136' cy='106' rx='21' ry='17'/><ellipse cx='192' cy='104' rx='22' ry='17'/><ellipse cx='164' cy='92' rx='22' ry='18'/><ellipse cx='150' cy='112' rx='19' ry='14'/><ellipse cx='182' cy='113' rx='18' ry='13'/></g>" \
	+ "<path d='M108 118 L220 118 L204 212 L124 212 Z' fill='#ffffff'/>" \
	+ "<g fill='#cf2027'><path d='M108 118 L124 118 L135 212 L124 212 Z'/><path d='M140 118 L156 118 L158 212 L147 212 Z'/><path d='M172 118 L188 118 L181 212 L170 212 Z'/><path d='M204 118 L220 118 L204 212 L193 212 Z'/></g>" \
	+ "<path d='M108 118 L220 118 L204 212 L124 212 Z' fill='none' stroke='#4b5260' stroke-width='4'/>" \
	+ "<rect x='102' y='112' width='124' height='12' rx='6' fill='#ffffff' stroke='#4b5260' stroke-width='4'/></g></svg>"

# ---------- the light on him ----------
const FILL_LAYER := 1 << 17      # render layer 18: only his meshes are on it (and on layer 1, like everything)
const FILL_AT := Vector3(0.5, 1.9, 2.1)
const FILL_NIGHT := 0.3          # after dark this share of it: the shop's own light is on him then
static var fill := 0.35          # THE NUMBER TO TURN: how strong his light is by day; 0 = off

static var _made := {}           # the bubble, made once
static var _asked := false

var fig: Node3D = null
var pose := "arms"
var pose_t := 0.0                 # seconds left of it
var frozen := false               # pictures and tests: keep the pose that is set
var jacket := false
var own_model := false            # his own model, not the kit figure
var _built := false
var _mod: ArmMod
var _fill: OmniLight3D
var _name: Label3D
var _bubble: Sprite3D
var _says: Label3D
var _says_t := 0.0
var _quiet_t := 6.0               # until he may say something of his own accord
var _q := {}                      # bone index -> the rotation shown now
var _held := {}                   # bone index -> as his own clip last had it
var _ids := []                    # per side: upper arm, lower arm, hand, mitten bone
var _fing := []                   # per side: [bone index, finger, joint 0..2]
var _eyes := Vector2.ZERO         # head yaw, pitch
var _want := Vector2.ZERO
var _dt := 0.0
var _clock := 0.0
var _back := 0.0                  # how far he has hopped back
var _hop := -1.0
var _hop_cool := 0.0
var _waved := false
var _flexed := false
var _greeted := false
var _still := 0.0
var _last_at := Vector3.INF
var _rng := RandomNumberGenerator.new()


## Works out the arms and head after the clip and figure.gd's own layer.
class ArmMod extends SkeletonModifier3D:
	var who: Node = null

	func _process_modification() -> void:
		if who != null and is_instance_valid(who):
			who._arms(get_skeleton())


func _ready() -> void:
	_rng.randomize()
	for c in get_children():
		if c is Label3D:              # his name, from Landmarks.robson()
			_name = c
			_hang(_name, NAME_UP)


## Once a frame: where the player is, in a car or not, the player's car, the traffic's cars and the time of day.
func tick(dt: float, at: Vector3, driving: bool, car: Node3D, traffic: Array, hour: float) -> void:
	var d := global_position.distance_to(at)
	if d > FAR_DIST:
		if _built and fig.process_mode != Node.PROCESS_MODE_DISABLED:
			fig.process_mode = Node.PROCESS_MODE_DISABLED
			_mod.active = false
			_fill.visible = false
			_says.visible = false
			_bubble.visible = false
		return
	if not _built:
		if d < BUILD_DIST and _file_ready():
			_build_step()
		return
	if fig.process_mode == Node.PROCESS_MODE_DISABLED:
		fig.process_mode = Node.PROCESS_MODE_INHERIT
	var dark := hour >= DARK_FROM or hour < DARK_TO
	if dark != jacket:
		_wear(dark)
	_mod.active = d < POSE_DIST
	_light(hour, d)
	if d > POSE_DIST:
		_bubble.visible = false
		_says.visible = false
		_waved = false
		_last_at = at
		return
	_dt = minf(dt, 0.1)
	_clock += _dt
	_quiet_t -= _dt
	_says_t -= _dt
	_hop_cool -= _dt
	_says.visible = _says_t > 0.0
	var walk := at.distance_to(_last_at) / maxf(dt, 0.001) if _last_at != Vector3.INF else 99.0
	_last_at = at
	_look_at(at, d)
	if not frozen:
		_decide(d, driving, walk, car, traffic)
	_move()
	# the bubble grows out of his head and goes the same way
	var s := move_toward(_bubble.scale.x, 1.0 if pose == "think" else 0.01, _dt * 4.0) if _says_t <= 0.0 else 0.01      # (not beside a spoken line)
	_bubble.scale = Vector3.ONE * s
	_bubble.visible = s > 0.02


func _decide(d: float, driving: bool, walk: float, car: Node3D, traffic: Array) -> void:
	if _hop_cool <= 0.0 and _danger(car, traffic):
		_hop = 0.0
		_hop_cool = 6.0
		take("arms", 6.0)
		say("hop", 2.5)
		return
	pose_t -= _dt
	if d > 12.0:
		_flexed = false
		_greeted = false
	# he waves at drivers as they come by
	if driving and not _waved and d < 40.0 and _hop_cool <= 0.0:
		_waved = true
		take("wave", 4.0)
		return
	if not driving and _hop_cool <= 0.0:
		_still = _still + _dt if walk < 0.5 and d < 3.0 else 0.0
		if _still > 0.5 and not _greeted:
			_greeted = true
			_flexed = true
			take("peace", 4.5)
			say("peace", 3.5)
			return
		if d < 6.0 and not _flexed:
			_flexed = true
			take("flex", 4.0)
			say("flex", 3.0)
			return
	if pose_t <= 0.0:
		var next := "think" if pose == "arms" else "arms"
		if pose == "arms" and _rng.randf() < 0.2:
			next = "flex"
		take(next, _rng.randf_range(8.0, 20.0) if next != "flex" else 8.0)
		if _quiet_t <= 0.0 and d < 20.0:
			say(next, 3.5)


## Is a car within 4 m of him, going fast?
func _danger(car: Node3D, traffic: Array) -> bool:
	if car is RigidBody3D and car.linear_velocity.length_squared() > 36.0 and _close(car):
		return true
	for c in traffic:
		if is_instance_valid(c) and c is Node3D and _close(c) and float(c.get("speed") if c.get("speed") != null else 0.0) > 7.0:
			return true
	return false


## Distance from the car's middle line, so that a long car counts from its nose.
func _close(c: Node3D) -> bool:
	var v := c.global_position - global_position
	if absf(v.x) > 7.0 or absf(v.z) > 7.0 or absf(v.y) > 4.0:
		return false
	var f := c.global_basis.z.normalized()
	v -= f * clampf(v.dot(f), -2.0, 2.0)
	return Vector2(v.x, v.z).length() < 4.0


func take(p: String, secs: float) -> void:
	pose = p
	pose_t = secs
	_clip_now()


func say(kind: String, secs: float) -> void:
	var l: Array = LINES[kind]
	_says.text = l[_rng.randi() % l.size()]
	_says_t = secs
	_quiet_t = _rng.randf_range(14.0, 30.0)


func _look_at(at: Vector3, d: float) -> void:
	_want = Vector2.ZERO
	if d < 8.0:
		var p := to_local(at)
		var yaw := atan2(p.x, p.z)
		if absf(yaw) < 2.0:
			_want = Vector2(clampf(yaw, -1.1, 1.1), clampf(atan2(at.y - global_position.y - 0.1, maxf(d, 1.0)), -0.3, 0.3))
			if own_model and pose == "think":      # the chin stays on the finger
				_want = Vector2(clampf(_want.x, -0.3, 0.3), clampf(_want.y, -0.08, 0.08))
	elif pose == "think" and not own_model:
		_want = Vector2(-0.25, 0.22)
	_eyes = _eyes.lerp(_want, 1.0 - exp(-5.0 * _dt))


## The hop: a quick jump half a metre back, then a slow step forward again. Only the figure moves, not his collision.
func _move() -> void:
	var up := 0.0
	if _hop >= 0.0:
		_hop += _dt / 0.38
		_back = 0.55 * smoothstep(0.0, 1.0, _hop)
		up = 0.24 * sin(PI * minf(_hop, 1.0))
		if _hop >= 1.0:
			_hop = -1.0
	elif _back > 0.0 and _hop_cool < 3.0:
		_back = move_toward(_back, 0.0, _dt * 0.5)
		fig.set_motion(0.5 if _back > 0.0 else 0.0, true, 0.0)
		if _back <= 0.0:
			_clip_now()               # the step ended his own clip: back to it
	fig.position = Vector3(0.0, up, -_back)


# ---------- building him ----------

## The model is 38 MB with its pictures: warmup.gd has it ready behind the first loading screen. Where there was no
## warm-up (tests, --nowarm) another thread reads it while the player is still far off.
static func _file_ready() -> bool:
	if Figure._new_lib.has(KIND) or not Figure.NEW_MODELS.has(KIND) or not ResourceLoader.exists(Figure.NEW_MODELS[KIND].file):
		return true
	if not _asked:
		_asked = true
		Figure.request_new([KIND])
		return false
	return ResourceLoader.load_threaded_get_status(Figure.NEW_MODELS[KIND].file) != ResourceLoader.THREAD_LOAD_IN_PROGRESS


func _build_step() -> void:
	if fig == null:
		fig = Figure.new()
		fig.name = "Figure"
		fig.rotation.y = PI                    # figures face -Z; Robson's front is +Z, the street
		fig.visible = false
		fig.dress_begin(LOOK.duplicate(true))
		add_child(fig)
		return
	if not fig.dress_step():
		return
	if not fig.skinned:                      # the character files are missing: the plain figure stands there
		fig.visible = true
	_parts()
	fig.visible = true
	_built = true


func _parts() -> void:
	_mod = ArmMod.new()
	_mod.name = "Robson"
	_mod.who = self
	_says = Label3D.new()
	_says.font_size = LINE_FONT
	_says.pixel_size = LINE_PIXEL
	_says.outline_size = 8
	_says.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_says.visible = false
	_hang(_says, LINE_UP)
	add_child(_says)
	_bubble = Sprite3D.new()
	_bubble.texture = _bubble_tex()
	_bubble.pixel_size = BUBBLE_PIXEL
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.centered = false
	_bubble.position = HANG
	_bubble.offset = Vector2(BUBBLE_AT.x / BUBBLE_PIXEL, BUBBLE_AT.y / BUBBLE_PIXEL - BUBBLE_SIZE.y)      # (from its lower left corner)
	_bubble.scale = Vector3.ONE * 0.01
	_bubble.visible = false
	add_child(_bubble)
	_fill = OmniLight3D.new()
	_fill.name = "Fill"
	_fill.light_color = Color(1.0, 0.92, 0.80)
	_fill.light_cull_mask = FILL_LAYER
	_fill.light_energy = 0.0
	_fill.light_specular = 0.15
	_fill.omni_range = 4.5
	_fill.omni_attenuation = 1.0
	_fill.shadow_enabled = false
	_fill.position = FILL_AT
	add_child(_fill)
	if not fig.skinned:
		add_child(_mod)
		return
	own_model = str(fig.outfit.get("model", "")) == KIND
	var sk: Skeleton3D = fig.skeleton()
	sk.add_child(_mod)
	for s: String in SIDES:
		_ids.append([sk.find_bone(s + "UpperArm"), sk.find_bone(s + "LowerArm"), sk.find_bone(s + "Hand"), sk.find_bone(s + "Fingers")])
		var fs := []
		for f: String in FINGERS:
			for j in 3:
				var b := sk.find_bone("%s%s%d" % [s, f, j + 1])
				if b >= 0:
					fs.append([b, f, j])
		_fing.append(fs)
	for p in fig._parts:
		if p is MeshInstance3D:
			(p as MeshInstance3D).layers = 1 | FILL_LAYER
	jacket = true
	_wear(false)


func _wear(dark: bool) -> void:
	jacket = dark
	if own_model:
		fig.wear_night(dark)
		_clip_now()
	elif fig.skinned:
		for p in fig._parts:
			if p is MeshInstance3D:
				Figure._tint_mesh(p, {"top": Color(NAVY if dark else str(LOOK.top))})


## His own clip for the pose he is in (figure.gd takes the "_night" one while the jacket is on, and ends it when he walks).
func _clip_now() -> void:
	if own_model and _mod != null:
		fig.play_own(OWN[pose])


static func fill_at(hour: float) -> float:
	return fill * lerpf(FILL_NIGHT, 1.0, smoothstep(-6.0, 12.0, DayNight.sun_elev(hour)))


func _light(hour: float, d: float) -> void:
	_fill.visible = d < POSE_DIST + 10.0 and fill > 0.0
	_fill.light_energy = fill_at(hour) * (1.0 - smoothstep(POSE_DIST - 5.0, POSE_DIST + 10.0, d))


func _hang(lb: Label3D, up: float) -> void:
	lb.position = HANG
	lb.offset = Vector2(0.0, up / lb.pixel_size)


static func _bubble_tex() -> Texture2D:
	if not _made.has("bubble"):
		var im := Image.new()
		im.load_svg_from_string(BUBBLE, 1.0)
		im.generate_mipmaps()
		_made.bubble = ImageTexture.create_from_image(im)
	return _made.bubble


# ---------- arms and head, each time the skeleton updates ----------

## Rest frame of a bone from its own long axis and a second direction; the same two in the pose give its rotation.
static func _frame(y: Vector3, ref: Vector3) -> Basis:
	y = y.normalized()
	var z := (ref - y * ref.dot(y))
	z = z.normalized() if z.length_squared() > 0.000001 else y.cross(Vector3.RIGHT).normalized()
	return Basis(y.cross(z), y, z)


func _arms(sk: Skeleton3D) -> void:
	if not _built or _dt <= 0.0 or _ids.is_empty():
		return
	var k := 1.0 - exp(-7.0 * _dt)
	var chest := sk.find_bone("Chest")
	var move := sk.get_bone_global_pose(chest) * sk.get_bone_global_rest(chest).affine_inverse()
	var here: bool = own_model and str(fig._clip).begins_with("own/")      # not on the step forward after a hop
	for s in 2:
		var ids: Array = _ids[s]
		var goal: Array = []
		for i in ids:
			goal.append(sk.get_bone_pose_rotation(i))
		var a = POSES[pose][s] if not own_model or pose in ["peace", "wave"] else null
		if a != null:
			var tgt: Vector3 = a[0]
			var way: Vector3 = a[2]
			if own_model:                        # from his own shoulder
				tgt += sk.get_bone_global_rest(ids[0]).origin - Vector3(KIT_SHOULDER.x * (1.0 if s == 0 else -1.0), KIT_SHOULDER.y, KIT_SHOULDER.z)
			if jacket and pose in ["arms", "think"]:
				tgt.z += 0.035
			if pose == "wave":
				var w := sin(_clock * 8.0)
				tgt.x += w * 0.05
				way = Vector3(w * 0.4, 1.0, 0.0)
			elif pose == "flex":
				tgt += Vector3(0.012, -0.008, 0.0) * sin(_clock * 5.0) * float(s)
			elif pose == "peace":
				tgt.y += 0.008 * sin(_clock * 3.0)
			_solve(sk, ids, s, move, tgt, a[1], way, a[3], float(a[4]), goal)
		for i in 4:
			_ease(sk, ids[i], goal[i], a == null, here, k)
		for f: Array in _fing[s]:
			_ease(sk, f[0], sk.get_bone_pose_rotation(f[0]) if a == null else _finger(sk, f, s), a == null, here, k)
	fig._rot(sk, "Neck", Vector3(_eyes.y * 0.3, _eyes.x * 0.35, 0.0), true)
	fig._rot(sk, "Head", Vector3(_eyes.y * 0.7, _eyes.x * 0.65, 0.05 if pose == "think" and not own_model else 0.0), true)


## Turn a bone softly towards its goal. From a clip: his own clips only; on a step his arms stay as they last were.
func _ease(sk: Skeleton3D, id: int, goal: Quaternion, clip: bool, here: bool, k: float) -> void:
	if clip and own_model:
		if here:
			_held[id] = goal
		else:
			goal = _held.get(id, goal)
	var now: Quaternion = _q.get(id, goal)
	now = now.slerp(goal, k).normalized()
	_q[id] = now
	sk.set_bone_pose_rotation(id, now)


## Peace: first and middle finger up, the others folded with the thumb over them. Wave: an open hand.
## (Finger bones: y along the bone, z out of the palm, so a turn about x folds and one about z spreads.)
func _finger(sk: Skeleton3D, f: Array, s: int) -> Quaternion:
	var rest := sk.get_bone_rest(f[0]).basis.get_rotation_quaternion()
	var j: int = f[2]
	if f[1] == "Thumb":
		if pose != "peace":
			return rest
		return rest * Quaternion(Vector3.BACK, float(THUMB_OVER[j]) * (1.0 if s == 0 else -1.0)) * Quaternion(Vector3.RIGHT, THUMB_IN[j])
	var up: bool = pose != "peace" or f[1] in ["Index", "Middle"]
	var spread: float = float(SPLAY[f[1]]) * (1.0 if s == 0 else -1.0) if j == 0 and up else 0.0
	return rest * Quaternion(Vector3.BACK, spread) * Quaternion(Vector3.RIGHT, STRAIGHT[j] if up else FOLDED[j])


## Two-bone reach for one arm, all in skeleton space; writes the four local rotations into goal.
func _solve(sk: Skeleton3D, ids: Array, s: int, move: Transform3D, wrist: Vector3, hint: Vector3, way: Vector3, palm: Vector3, curl: float, goal: Array) -> void:
	var ru := sk.get_bone_global_rest(ids[0])
	var rl := sk.get_bone_global_rest(ids[1])
	var rh := sk.get_bone_global_rest(ids[2])
	var l1 := ru.origin.distance_to(rl.origin)
	var l2 := rl.origin.distance_to(rh.origin)
	var parent := sk.get_bone_global_pose(sk.get_bone_parent(ids[0]))
	var from := parent * sk.get_bone_pose_position(ids[0])
	var to := move * wrist
	hint = move.basis * hint
	way = (move.basis * way).normalized()
	palm = move.basis * palm
	var line := to - from
	var d := clampf(line.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.004)
	line = line.normalized()
	var side := (hint - line * hint.dot(line)).normalized()
	var c := (l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)
	var elbow := from + line * (l1 * c) + side * (l1 * sqrt(maxf(0.0, 1.0 - c * c)))
	var up := (elbow - from).normalized()
	var fore := (from + line * d - elbow).normalized()
	var fwd := Vector3(0, 0, 1)
	var gu := _frame(up, fore) * _frame(ru.basis.y, fwd).inverse() * ru.basis
	# the forearm turns half the way to where the palm wants it
	var rest_palm := Vector3(-0.8 if s == 0 else 0.8, -0.6, 0.0)
	var bend := _frame(fore, -up)
	var from_palm := bend * _frame(rl.basis.y, fwd).inverse() * rest_palm
	from_palm = (from_palm - fore * from_palm.dot(fore)).normalized()
	var to_palm := (palm - fore * palm.dot(fore)).normalized()
	var twist := from_palm.signed_angle_to(to_palm, fore)
	var gl := Basis(fore, twist * 0.6) * bend * _frame(rl.basis.y, fwd).inverse() * rl.basis
	var gh := _frame(way, palm) * _frame(rh.basis.y, rest_palm).inverse() * rh.basis
	goal[0] = (parent.basis.orthonormalized().inverse() * gu).get_rotation_quaternion()
	goal[1] = (gu.inverse() * gl).get_rotation_quaternion()
	goal[2] = (gl.inverse() * gh).get_rotation_quaternion()
	goal[3] = fig._rest_l[ids[3]] * Quaternion(Vector3.RIGHT, curl)
