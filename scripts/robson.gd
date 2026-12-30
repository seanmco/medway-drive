extends Node3D
## Robson, who is always outside the chicken shop in Gillingham: a figure.gd character with his own polo shirt, poses
## and habits. main.gd places him (Landmarks.robson()) and calls tick() once a frame.
## Nothing is built before the player first comes within BUILD_DIST, and nothing runs beyond FAR_DIST.
## His clothes are kit parts, but for the polo: it is made here from the kit's body meshes (_polo()).

const Figure = preload("res://scripts/figure.gd")
const FAR_DIST := 120.0
const BUILD_DIST := 118.0
const POSE_DIST := 45.0          # beyond this the far stand-in shows: no poses to work out
const SKIN := "#eec0a2"
const LOOK := {"sex": "M", "height": 1.8, "build": 1.09, "skin": SKIN, "top": "#f3e6c4", "legs": "#66758a",
	"shoes": "#f4f4f1", "hair": "#4a3120", "accessory": "#f3e6c4", "hair_style": "short",
	"outfit": ["jeans", "trainers"], "far": "Far_teen"}
const BEARD := "#6a4631"
const NAVY := "#2a3c66"
const DARK_FROM := 20.0          # the puffer goes on
const DARK_TO := 7.0
const SLEEVE := 0.72             # how far down the upper arm the polo's sleeves reach
const LINES := {
	"arms": ["Mind the kerb!", "I'm only waiting.", "Not impressed. Yet.", "Lovely spot, this."],
	"think": ["Is it bucket o'clock yet?", "Could go a bucket.", "Large or extra large?"],
	"flex": ["Feel that. Solid.", "Been training.", "Look at that. All natural."],
	"peace": ["Peace, mate!", "All right, mate?", "Good to see you!"],
	"hop": ["Oi, watch it!", "Steady on!", "Mind the paint. And me!"],
}
## Skeleton space (metres at 1.78 m tall, +Z forward, +X his left), arms left then right:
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
const SIDES := ["Left", "Right"]
const BUBBLE := "<svg xmlns='http://www.w3.org/2000/svg' width='320' height='320' viewBox='0 0 320 320'>" \
	+ "<g fill='#ffffff' stroke='#4b5260' stroke-width='5'><circle cx='30' cy='300' r='9'/><circle cx='62' cy='268' r='15'/>" \
	+ "<path d='M95 232 C50 236 28 196 52 168 C18 138 40 86 82 92 C90 44 146 26 178 56 C212 22 274 46 274 94 C316 110 316 168 280 182 C284 226 232 248 204 226 C176 254 122 258 95 232 Z'/></g>" \
	+ "<g stroke='#7a3f16' stroke-width='3' fill='#c67a35'><ellipse cx='136' cy='106' rx='21' ry='17'/><ellipse cx='192' cy='104' rx='22' ry='17'/><ellipse cx='164' cy='92' rx='22' ry='18'/><ellipse cx='150' cy='112' rx='19' ry='14'/><ellipse cx='182' cy='113' rx='18' ry='13'/></g>" \
	+ "<path d='M108 118 L220 118 L204 212 L124 212 Z' fill='#ffffff'/>" \
	+ "<g fill='#cf2027'><path d='M108 118 L124 118 L135 212 L124 212 Z'/><path d='M140 118 L156 118 L158 212 L147 212 Z'/><path d='M172 118 L188 118 L181 212 L170 212 Z'/><path d='M204 118 L220 118 L204 212 L193 212 Z'/></g>" \
	+ "<path d='M108 118 L220 118 L204 212 L124 212 Z' fill='none' stroke='#4b5260' stroke-width='4'/>" \
	+ "<rect x='102' y='112' width='124' height='12' rx='6' fill='#ffffff' stroke='#4b5260' stroke-width='4'/></svg>"

static var _made := {}            # the polo, collar, hair and bubble, made once

var fig: Node3D = null
var pose := "arms"
var pose_t := 0.0                 # seconds left of it
var frozen := false               # pictures and tests: keep the pose that is set
var jacket := false
var _built := false
var _mod: ArmMod
var _day: Array[MeshInstance3D] = []
var _night: Array[MeshInstance3D] = []
var _bubble: Sprite3D
var _says: Label3D
var _says_t := 0.0
var _quiet_t := 6.0               # until he may say something of his own accord
var _q := {}                      # bone index -> the rotation shown now
var _extra := {}                  # "L1", "R1", "R0" ... -> finger mesh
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


## Once a frame: where the player is, in a car or not, the player's car, the traffic's cars and the time of day.
func tick(dt: float, at: Vector3, driving: bool, car: Node3D, traffic: Array, hour: float) -> void:
	var d := global_position.distance_to(at)
	if d > FAR_DIST:
		if _built and fig.process_mode != Node.PROCESS_MODE_DISABLED:
			fig.process_mode = Node.PROCESS_MODE_DISABLED
			_mod.active = false
			_says.visible = false
			_bubble.visible = false
		return
	if not _built:
		if d < BUILD_DIST:
			_build_step()
		return
	if fig.process_mode == Node.PROCESS_MODE_DISABLED:
		fig.process_mode = Node.PROCESS_MODE_INHERIT
	var dark := hour >= DARK_FROM or hour < DARK_TO
	if dark != jacket:
		_wear(dark)
	_mod.active = d < POSE_DIST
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
	var s := move_toward(_bubble.scale.x, 1.0 if pose == "think" else 0.01, _dt * 4.0)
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
	elif pose == "think":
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
	fig.position = Vector3(0.0, up, -_back)


# ---------- building him ----------

func _build_step() -> void:
	if fig == null:
		fig = Figure.new()
		fig.name = "Figure"
		fig.rotation.y = PI                    # figures face -Z; Robson's front is +Z, the street
		fig.visible = false
		fig.dress_begin(LOOK)
		add_child(fig)
		return
	if not fig.dress_step():
		return
	if not fig.skinned:                      # the character files are missing: the plain figure stands there
		fig.visible = true
	_parts()
	fig.visible = true
	_built = true


func _worn(part: String, cols: Dictionary) -> Array[MeshInstance3D]:
	var from: int = fig._parts.size()
	fig._add_mesh(part, 0, cols)
	fig._add_mesh(part + "_lod1", 1, cols)
	var out: Array[MeshInstance3D] = []
	for i in range(from, fig._parts.size()):
		out.append(fig._parts[i])
	return out


func _parts() -> void:
	_mod = ArmMod.new()
	_mod.name = "Robson"
	_mod.who = self
	_says = _label("", 2.24, 38)      # between his name and the underside of the shop's sign
	_says.visible = false
	_bubble = Sprite3D.new()
	_bubble.texture = _bubble_tex()
	_bubble.pixel_size = 0.0022
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.centered = false
	_bubble.offset = Vector2(135, 0)       # up and to the right of his head from wherever it is seen
	_bubble.position = Vector3(0.0, 1.66, 0.0)
	_bubble.scale = Vector3.ONE * 0.01
	_bubble.visible = false
	add_child(_bubble)
	if not fig.skinned:
		add_child(_mod)
		return
	var sk: Skeleton3D = fig.skeleton()
	sk.add_child(_mod)
	for mi in _worn("beard", {"hair": Color(BEARD)}):
		_fuller(mi)
	_worn("short", {"hair": Color(LOOK.hair)})
	_fringe(sk)
	_night = _worn("puffer", {"top": Color(NAVY)})
	var cols := {"skin": Color(SKIN)}
	fig._add_mesh("Body_M_arms", 0, cols)
	var arms: MeshInstance3D = fig._parts[-1]
	arms.visibility_range_end = Figure.LOD_DIST
	_day.append(arms)
	if not _made.has("polo"):
		_polo()
	for k in ["polo", "collar"]:
		var mi := MeshInstance3D.new()
		mi.name = k
		mi.mesh = _made[k]
		mi.skin = Figure._lib["Body_M_torso"][1]
		sk.add_child(mi)
		mi.skeleton = NodePath("..")
		mi.custom_aabb = Figure.BODY_BOX
		mi.visibility_range_end = Figure.LOD_DIST
		_day.append(mi)
	_fingers(sk)
	jacket = true
	_wear(false)


func _wear(dark: bool) -> void:
	jacket = dark
	for m in _day:
		m.visible = not dark
	for m in _night:
		m.visible = dark
	if fig.skinned and fig._far:
		var c := {"top": Color(NAVY if dark else str(LOOK.top)), "accessory": Color(NAVY if dark else str(LOOK.top))}
		Figure._tint_mesh(fig._far, c)


func _label(text: String, y: float, size: int) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = size
	lb.pixel_size = 0.005
	lb.outline_size = 10
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.position = Vector3(0, y, 0)
	add_child(lb)
	return lb


static func _bubble_tex() -> Texture2D:
	if not _made.has("bubble"):
		var im := Image.new()
		im.load_svg_from_string(BUBBLE, 1.0)
		im.generate_mipmaps()
		_made.bubble = ImageTexture.create_from_image(im)
	return _made.bubble


## The kit's beard stood off the skin a little more, so that no cheek shows through it.
func _fuller(mi: MeshInstance3D) -> void:
	var key := str(mi.name)
	if not _made.has(key):
		var a := mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in v.size():
			var out := Vector3(v[i].x, (v[i].y - 1.6) * 0.5, v[i].z + 0.01).normalized()
			v[i] += out * 0.0035
			if v[i].z > 0.03 and absf(v[i].x) > 0.026 and v[i].y > 1.592:      # trimmed lower on the cheeks
				v[i].y = 1.592 + (v[i].y - 1.592) * 0.3
		a[Mesh.ARRAY_VERTEX] = v
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(0, mi.mesh.surface_get_material(0))
		_made[key] = m
	mi.mesh = _made[key]


## Longer hair on top, brushed forward into a fringe: locks laid over the kit's short hair, lighter at the tips.
func _fringe(sk: Skeleton3D) -> void:
	if not _made.has("fringe"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var root := Color(LOOK.hair).lightened(0.04)
		var tip := Color("#94704a")
		var mid := Vector3(0.0, 1.692, -0.018)
		var size := Vector3(0.088, 0.103, 0.108)
		for row in 9:
			for k in 25:
				var side := (k - 12) / 12.0 + rng.randf_range(-0.05, 0.05)
				var from := lerpf(-0.8, 0.72, row / 8.0) + rng.randf_range(-0.08, 0.08)      # angle over the top, back to front
				var long := rng.randf_range(0.45, 0.72)
				var lift := rng.randf_range(0.005, 0.010)
				var lean := rng.randf_range(-0.10, 0.10)
				var wide := rng.randf_range(0.006, 0.010)
				var tone := rng.randf_range(0.82, 1.08)
				var pts := []
				for j in 5:
					var u := j / 4.0
					var ang := from + long * u
					var sx := clampf(side * 0.78 + lean * u, -0.95, 0.95)
					var flat := sqrt(1.0 - sx * sx * 0.75)
					var dir := Vector3(sx, cos(ang) * flat, sin(ang) * flat)
					pts.append(mid + dir * size * (1.0 + 0.02 * row / 8.0) + dir.normalized() * (0.003 + lift * sin(u * 2.4)))
				for j in 4:
					var w0 := wide * (1.0 - pow(j / 4.0, 2.0) * 0.95)
					var w1 := wide * (1.0 - pow((j + 1) / 4.0, 2.0) * 0.95)
					var up: Vector3 = (pts[j] - mid).normalized()
					var x: Vector3 = (pts[j + 1] - pts[j]).cross(up).normalized()
					var c0 := root.lerp(tip, pow(j / 4.0, 1.6))
					var c1 := root.lerp(tip, pow((j + 1) / 4.0, 1.6))
					# a lock is a low ridge: two strips meeting on top
					for s in [-1.0, 1.0]:
						var q := [[pts[j], c0], [pts[j] + x * w0 * s - up * 0.003, c0 * 0.93], [pts[j + 1] + x * w1 * s - up * 0.003, c1 * 0.93], [pts[j + 1], c1]]
						for n in ([0, 2, 1, 0, 3, 2] if s > 0.0 else [0, 1, 2, 0, 2, 3]):
							var c: Color = q[n][1]
							st.set_color(Color(c.r * tone, c.g * tone, c.b * tone))
							st.set_normal((up + x * s * 0.25 * float(n == 1 or n == 2)).normalized())
							st.add_vertex(q[n][0])
		st.index()
		var mt := StandardMaterial3D.new()
		mt.vertex_color_use_as_albedo = true
		mt.vertex_color_is_srgb = true
		mt.roughness = 0.75
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		st.set_material(mt)
		_made.fringe = st.commit()
	var ba := BoneAttachment3D.new()
	ba.bone_name = "Head"
	sk.add_child(ba)
	var mi := MeshInstance3D.new()
	mi.name = "Fringe"
	mi.mesh = _made.fringe
	mi.transform = sk.get_bone_global_rest(sk.find_bone("Head")).affine_inverse()
	mi.visibility_range_end = Figure.LOD_DIST
	ba.add_child(mi)

## The polo shirt: the shape of the kit's tracksuit top in plain cream cloth, cut at the neck and above the elbows, with
## a collar and a buttoned front.
static func _polo() -> void:
	var cream := StandardMaterial3D.new()
	cream.albedo_color = Color(str(LOOK.top))
	cream.vertex_color_use_as_albedo = true
	cream.roughness = 0.95
	cream.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := ArrayMesh.new()
	var tris := PackedVector3Array()          # for laying the buttoned front on the chest
	var src: Mesh = Figure._lib["tracksuit_top"][0]
	for part in src.get_surface_count():
		var a: Array = src.surface_get_arrays(part)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var out := PackedVector3Array()
		var col := PackedColorArray()
		var along := PackedFloat32Array()
		for i in v.size():
			var p := v[i]
			var s := signf(p.x)
			var sh := Vector3(s * 0.18, 1.415, -0.01)
			var dir := Vector3(s * 0.346, 1.177, -0.01) - sh
			var t := (p - sh).dot(dir) / dir.length_squared() if absf(p.x) > 0.2 else 0.0
			if (sh + dir * t).distance_to(p) > 0.11:
				t = 0.0                          # the hem at the hips, not the sleeve
			along.append(t)
			if t > SLEEVE:
				p -= dir * (t - SLEEVE)
				t = SLEEVE
			p += n[i] * 0.010 * smoothstep(0.3, SLEEVE, t)
			p += Vector3(n[i].x, 0.0, n[i].z) * 0.012 * smoothstep(1.10, 1.0, p.y)      # clear of the jeans
			if absf(p.x) < 0.082:
				p.y = minf(p.y, 1.478)
			var shade := 1.0 - 0.14 * smoothstep(SLEEVE - 0.08, SLEEVE, t) - 0.10 * smoothstep(0.90, 0.88, p.y)
			out.append(p)
			col.append(Color(shade, shade, shade))
		var idx := PackedInt32Array()
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			var q := [ix[i], ix[i + 1], ix[i + 2]]
			if minf(along[q[0]], minf(along[q[1]], along[q[2]])) >= SLEEVE or (minf(v[q[0]].y, minf(v[q[1]].y, v[q[2]].y)) > 1.47 and maxf(absf(v[q[0]].x), maxf(absf(v[q[1]].x), absf(v[q[2]].x))) < 0.082):
				continue
			idx.append_array(q)
			if minf(out[q[0]].z, minf(out[q[1]].z, out[q[2]].z)) > 0.0 and absf(out[q[0]].x) < 0.1:
				tris.append_array([out[q[0]], out[q[1]], out[q[2]]])
		if idx.is_empty():
			continue
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = out
		b[Mesh.ARRAY_NORMAL] = _smooth(out, idx, n)
		b[Mesh.ARRAY_COLOR] = col
		b[Mesh.ARRAY_BONES] = a[Mesh.ARRAY_BONES]
		b[Mesh.ARRAY_WEIGHTS] = a[Mesh.ARRAY_WEIGHTS]
		b[Mesh.ARRAY_INDEX] = idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		mesh.surface_set_material(mesh.get_surface_count() - 1, cream)
	_made.polo = mesh	# collar, front and buttons, all on the chest bone
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_bones(PackedInt32Array([10, 0, 0, 0]))
	st.set_weights(PackedFloat32Array([1, 0, 0, 0]))
	var rows := []
	var steps := 28
	for i in steps + 1:
		var u := float(i) / steps
		var ang := lerpf(0.10, TAU - 0.10, u)       # from the middle of the front right round
		var f := pow(maxf(0.0, cos(ang)), 3.0)      # 1 in front
		var r := Vector3(sin(ang), 0.0, cos(ang))
		var mid := Vector3(0.0, 0.0, -0.012)
		var hi := 1.512 - 0.045 * (0.5 + 0.5 * cos(ang))
		var inner := mid + Vector3(r.x * 0.069, hi - 0.03, r.z * 0.074)
		var top := mid + Vector3(r.x * 0.073, hi, r.z * 0.078)
		var low := mid + Vector3(r.x * (0.112 + 0.04 * f) + signf(r.x) * 0.024 * f, hi - 0.047 - 0.018 * f, r.z * (0.104 + 0.022 * f))
		# under the collar the cloth runs on to the shoulders
		var yoke := mid + Vector3(r.x * 0.150, 1.446 - 0.03 * r.z * r.z, r.z * 0.094)
		rows.append([inner, top, low, mid + Vector3(r.x * 0.066, hi - 0.012, r.z * 0.070), yoke])
	for i in steps:
		for j in 2:
			_quad(st, rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1], Color(1, 1, 1) if j == 1 else Color(0.8, 0.8, 0.8))
		_quad(st, rows[i][3], rows[i + 1][3], rows[i + 1][4], rows[i][4], Color(0.92, 0.92, 0.92))
	var prev := []
	for i in 9:
		var y := 1.432 - i * 0.02
		var z := maxf(_front(tris, -0.017, y), _front(tris, 0.017, y)) + 0.0035
		var now := [Vector3(-0.017, y, z), Vector3(0.017, y, z)]
		if not prev.is_empty():
			_quad(st, prev[0], prev[1], now[1], now[0], Color(0.94, 0.94, 0.94))
		if i in [2, 5]:
			var c := Vector3(0.0, y, z + 0.003)
			for k in 8:
				var p0 := c + Vector3(cos(k * TAU / 8.0), sin(k * TAU / 8.0), 0.0) * 0.0055
				var p1 := c + Vector3(cos((k + 1) * TAU / 8.0), sin((k + 1) * TAU / 8.0), 0.0) * 0.0055
				for p in [c, p1, p0]:
					st.set_color(Color(0.55, 0.52, 0.48))
					st.add_vertex(p)
		prev = now
	st.index()
	st.generate_normals()
	st.set_material(cream)
	_made.collar = st.commit()


## Normals from the faces, shared by all the copies of a point (its kit normals carried pockets and a zip).
static func _smooth(v: PackedVector3Array, idx: PackedInt32Array, n: PackedVector3Array) -> PackedVector3Array:
	var sum := {}
	for i in range(0, idx.size(), 3):
		var a := v[idx[i]]
		var f := (v[idx[i + 2]] - a).cross(v[idx[i + 1]] - a)
		if f.dot(n[idx[i]] + n[idx[i + 1]] + n[idx[i + 2]]) < 0.0:
			f = -f
		for j in 3:
			var k := v[idx[i + j]].snapped(Vector3.ONE * 0.002)
			sum[k] = sum.get(k, Vector3.ZERO) + f
	var out := PackedVector3Array()
	for i in v.size():
		var s: Vector3 = sum.get(v[i].snapped(Vector3.ONE * 0.002), n[i])
		out.append(s.normalized() if s.length_squared() > 1e-14 else n[i])
	return out


## How far forward the shirt comes at x, y.
static func _front(tris: PackedVector3Array, x: float, y: float) -> float:
	var z := 0.05
	var p := Vector2(x, y)
	for i in range(0, tris.size(), 3):
		var a := Vector2(tris[i].x, tris[i].y)
		var u := Vector2(tris[i + 1].x, tris[i + 1].y) - a
		var w := Vector2(tris[i + 2].x, tris[i + 2].y) - a
		var den := u.cross(w)
		if absf(den) < 0.0000001:
			continue
		var s := (p - a).cross(w) / den
		var t := u.cross(p - a) / den
		if s >= 0.0 and t >= 0.0 and s + t <= 1.0:
			z = maxf(z, tris[i].z + (tris[i + 1].z - tris[i].z) * s + (tris[i + 2].z - tris[i].z) * t)
	return z


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for p in [a, c, b, a, d, c]:
		st.set_color(col)
		st.add_vertex(p)


## The kit's hands are mittens with one bend: these fingers stand up from a closed hand.
func _fingers(sk: Skeleton3D) -> void:
	var src: Mesh = Figure._lib["Body_M_hands"][0]
	var mat: BaseMaterial3D = Figure.tinted(src.surface_get_material(0), Color(SKIN)).duplicate()
	# plain skin: the colour of the back of the hand from the kit's texture, whatever the finger's own uv
	var uv: PackedVector2Array = src.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	mat.uv1_scale = Vector3.ZERO
	mat.uv1_offset = Vector3(uv[0].x, uv[0].y, 0.0)
	mat.normal_enabled = false
	var cap := CapsuleMesh.new()
	cap.radius = 0.0093
	cap.height = 0.088
	cap.radial_segments = 10
	cap.rings = 3
	for s in 2:
		var hand := sk.find_bone(SIDES[s] + "Hand")
		var rest := sk.get_bone_global_rest(hand)
		var inv := rest.affine_inverse()
		var knuckle := inv * sk.get_bone_global_rest(sk.find_bone(SIDES[s] + "Fingers")).origin
		var thumb := (inv.basis * Vector3(0, 0, 1))
		thumb = (thumb - Vector3.UP * thumb.y).normalized()
		var ba := BoneAttachment3D.new()
		ba.bone_name = SIDES[s] + "Hand"
		sk.add_child(ba)
		for k in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = cap
			mi.material_override = mat
			mi.visibility_range_end = Figure.LOD_DIST
			var lean := 0.2 if k == 0 else -0.16
			var y := (Vector3.UP + thumb * lean).normalized()
			var x := y.cross(Vector3.FORWARD).normalized()
			mi.transform = Transform3D(Basis(x, y, x.cross(y)), knuckle + thumb * (0.026 - 0.021 * k) + y * 0.040)
			mi.visible = false
			ba.add_child(mi)
			_extra[SIDES[s] + str(k)] = mi


# ---------- arms and head, each time the skeleton updates ----------

## Rest frame of a bone from its own long axis and a second direction; the same two in the pose give its rotation.
static func _frame(y: Vector3, ref: Vector3) -> Basis:
	y = y.normalized()
	var z := (ref - y * ref.dot(y))
	z = z.normalized() if z.length_squared() > 0.000001 else y.cross(Vector3.RIGHT).normalized()
	return Basis(y.cross(z), y, z)


func _arms(sk: Skeleton3D) -> void:
	if not _built or _dt <= 0.0:
		return
	var k := 1.0 - exp(-7.0 * _dt)
	var chest := sk.find_bone("Chest")
	var move := sk.get_bone_global_pose(chest) * sk.get_bone_global_rest(chest).affine_inverse()
	for s in 2:
		var ids := [sk.find_bone(SIDES[s] + "UpperArm"), sk.find_bone(SIDES[s] + "LowerArm"), sk.find_bone(SIDES[s] + "Hand"), sk.find_bone(SIDES[s] + "Fingers")]
		var goal: Array = []
		for i in ids:
			goal.append(sk.get_bone_pose_rotation(i))
		var a = POSES[pose][s]
		if a != null:
			var tgt: Vector3 = a[0]
			var way: Vector3 = a[2]
			var palm: Vector3 = a[3]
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
			_solve(sk, ids, s, move, tgt, a[1], way, palm, float(a[4]), goal)
		for i in 4:
			var id: int = ids[i]
			var now: Quaternion = _q.get(id, goal[i])
			now = now.slerp(goal[i], k).normalized()
			_q[id] = now
			sk.set_bone_pose_rotation(id, now)
		# finger 0 is the first finger: both for peace, only that one at the chin
		for f in 2:
			var up := pose == "peace" or (pose == "think" and s == 1 and f == 0)
			var mi: MeshInstance3D = _extra[SIDES[s] + str(f)]
			var g := move_toward(mi.scale.y, 1.0 if up else 0.05, _dt * 4.0)
			mi.scale = Vector3(1.0, g, 1.0)
			mi.visible = g > 0.1
	fig._rot(sk, "Neck", Vector3(_eyes.y * 0.3, _eyes.x * 0.35, 0.0), true)
	fig._rot(sk, "Head", Vector3(_eyes.y * 0.7, _eyes.x * 0.65, 0.05 if pose == "think" else 0.0), true)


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