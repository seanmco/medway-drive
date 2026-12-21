extends Node3D
## Pooled physics ragdolls (roadmap 1.8.0): a person hit by a car or knocked down in a fight becomes one of
## at most 8 ragdolls of 11 RigidBody3D parts (pelvis, torso, head, upper and lower arms, thighs, shins) held
## by cone-twist joints (narrow cones at elbows and knees; see joint_mode), coloured like the person's figure.
## It is thrown by the push it is given, falls, settles, is frozen once still (so it costs nothing while
## lying there), then after a few seconds the owner is told to stand the person back up where the ragdoll
## lies, or that it was cleared.
## All rigs are built once at setup and parked frozen far below the world; nothing is allocated per spawn.
## Parts are on the RAGDOLLS layer and collide with WORLD, TERRAIN and CARS only (scripts/layers.gd), so a car
## pushes them but is not pushed back, and parts never collide with people or with each other.
##
## INTEGRATION (main.gd; pedestrians.gd and melee.gd use it through game.ragdolls)
##   const Ragdoll = preload("res://scripts/ragdoll.gd")
##   var ragdolls: Node3D
##   In _setup_world, before pedestrians and melee are made:
##       ragdolls = Ragdoll.new(); ragdolls.name = "Ragdolls"; add_child(ragdolls); ragdolls.setup(self)
##   Nothing else: pedestrians and melee spawn and handle their own ragdolls. On a teleport or a new game
##   call ragdolls.clear_all().
## API
##   spawn(xform: Transform3D, look: Dictionary, push: Vector3, hit_point := Vector3.INF, down_time := 4.0,
##         get_up := true) -> int id
##       xform: the person's feet transform (facing -Z, like scripts/figure.gd); look: the figure's look
##       dictionary (colours); push: velocity change in m/s given to the body (parts near hit_point get more,
##       so it spins); down_time: seconds lying still before getting up / being cleared.
##       If 8 are already in use the oldest is cleared first (finished(id, xf, false)).
##   signal finished(id, xform, got_up): xform is where to stand the person up (feet on the ground, facing
##       away from where the head lay). got_up false means cleared (the person should be removed).
##   release(id) clears one now (no signal); clear_all(); active_count(); positions() -> PackedVector3Array
##   of active pelvis positions (for traffic braking); is_active(id); pelvis_position(id).
## No input actions. Test: tools/crowd_test.gd (ragdoll impulse test).
##
## Skinned characters (2.0.0): each slot also holds a scripts/figure.gd figure (dressed in the person's look at
## spawn, its clips frozen) whose skeleton follows the bodies: Hips, Spine, Head, upper / lower arms and legs are
## set from their body every frame (Chest, Neck, hands, feet keep their rest offsets); the capsules are hidden.
## spawn(..., from_fig) with the person's own figure starts the bodies in that figure's pose (copied at
## knock-down) instead of standing straight.

signal finished(id: int, xform: Transform3D, got_up: bool)

const Layers = preload("res://scripts/layers.gd")
const Figure = preload("res://scripts/figure.gd")
## Body part -> bone of the skinned figure (parents first).
const BONES := ["Hips", "Spine", "Head", "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm",
	"LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg"]

const MAX := 8
const PARK_Y := -2000.0
const MAX_LIFE := 14.0
const SETTLE_SPEED := 0.35
const SETTLE_TIME := 0.6
const MAX_PUSH := 15.0

## name, parent part, shape ("box" | "capsule" | "sphere"), size (box: x, y, z; capsule: radius, height;
## sphere: radius), centre at rest (standing, feet at y = 0, facing -Z), mass kg, colour key,
## joint ("" | "cone" | "hinge"), joint point at rest, limb axis (for cone: direction the limb points),
## limits (cone: swing, twist; hinge: lower, upper).
const PARTS := [
	["pelvis", -1, "box", Vector3(0.32, 0.2, 0.2), Vector3(0, 0.95, 0), 11.0, "legs", "", Vector3.ZERO, Vector3.ZERO, Vector2.ZERO],
	["torso", 0, "box", Vector3(0.38, 0.48, 0.22), Vector3(0, 1.3, 0), 20.0, "top", "cone", Vector3(0, 1.05, 0), Vector3.UP, Vector2(0.45, 0.35)],
	["head", 1, "sphere", Vector3(0.12, 0, 0), Vector3(0, 1.68, 0), 4.5, "skin", "cone", Vector3(0, 1.55, 0), Vector3.UP, Vector2(0.6, 0.5)],
	["arm_l", 1, "capsule", Vector3(0.055, 0.32, 0), Vector3(-0.25, 1.36, 0), 2.2, "top", "cone", Vector3(-0.25, 1.5, 0), Vector3.DOWN, Vector2(1.5, 0.6)],
	["fore_l", 3, "capsule", Vector3(0.048, 0.3, 0), Vector3(-0.25, 1.06, 0), 1.6, "sleeve", "hinge", Vector3(-0.25, 1.21, 0), Vector3.DOWN, Vector2(-0.05, 2.4)],
	["arm_r", 1, "capsule", Vector3(0.055, 0.32, 0), Vector3(0.25, 1.36, 0), 2.2, "top", "cone", Vector3(0.25, 1.5, 0), Vector3.DOWN, Vector2(1.5, 0.6)],
	["fore_r", 5, "capsule", Vector3(0.048, 0.3, 0), Vector3(0.25, 1.06, 0), 1.6, "sleeve", "hinge", Vector3(0.25, 1.21, 0), Vector3.DOWN, Vector2(-0.05, 2.4)],
	["thigh_l", 0, "capsule", Vector3(0.075, 0.44, 0), Vector3(-0.1, 0.66, 0), 8.0, "legs", "cone", Vector3(-0.1, 0.88, 0), Vector3.DOWN, Vector2(1.1, 0.3)],
	["shin_l", 7, "capsule", Vector3(0.06, 0.44, 0), Vector3(-0.1, 0.23, 0), 4.0, "legs", "hinge", Vector3(-0.1, 0.45, 0), Vector3.DOWN, Vector2(-2.3, 0.05)],
	["thigh_r", 0, "capsule", Vector3(0.075, 0.44, 0), Vector3(0.1, 0.66, 0), 8.0, "legs", "cone", Vector3(0.1, 0.88, 0), Vector3.DOWN, Vector2(1.1, 0.3)],
	["shin_r", 9, "capsule", Vector3(0.06, 0.44, 0), Vector3(0.1, 0.23, 0), 4.0, "legs", "hinge", Vector3(0.1, 0.45, 0), Vector3.DOWN, Vector2(-2.3, 0.05)],
]

var game: Node = null
var _rigs: Array = []          # per slot: {"root": Node3D, "bodies": Array[RigidBody3D], "meshes": Array[MeshInstance3D]}
var _id := PackedInt32Array()  # id in each slot, -1 free
var _age := PackedFloat32Array()
var _still := PackedFloat32Array()
var _down := PackedFloat32Array()
var _getup := PackedByteArray()
var _frozen := PackedByteArray()
var _ground := PackedFloat32Array()     # feet height at spawn
var _last_ok := PackedVector3Array()    # last pelvis position above the ground
var _serial := 0
var _rest: Array[Transform3D] = []
## Joint kind, chosen by tools/ragdoll_probe.gd (Godot 4.8 default physics, 20 Dec 2026): "cone" (default)
## cone-twist everywhere, narrow cones at elbows and knees: stable up to MAX_PUSH. "plain" adds hinge limits
## at elbows and knees (also stable). "full" adds soft limits: explodes under hard hits, do not use.
## "pin" ball joints only (stable, floppy). Read when the rigs are built (first setup / _ready).
static var joint_mode := "cone"
static var _mats := {}
static var _meshes := {}


## Call after add_child (the rigs are built in the tree).
func setup(g: Node) -> void:
	game = g
	if _rigs.is_empty() and is_inside_tree():
		_build()


func _ready() -> void:
	if _rigs.is_empty():
		_build()


func _build() -> void:
	_rest.clear()
	for p in PARTS:
		_rest.append(Transform3D(Basis.IDENTITY, p[4]))
	_id.resize(MAX)
	_id.fill(-1)
	_age.resize(MAX)
	_still.resize(MAX)
	_down.resize(MAX)
	_getup.resize(MAX)
	_frozen.resize(MAX)
	_ground.resize(MAX)
	_last_ok.resize(MAX)
	for s in MAX:
		var root := Node3D.new()
		root.name = "Rig%d" % s
		add_child(root)
		var park := _park_xform(s)
		var bodies: Array[RigidBody3D] = []
		var meshes: Array[MeshInstance3D] = []
		for i in PARTS.size():
			var p: Array = PARTS[i]
			var b := RigidBody3D.new()
			b.name = p[0]
			b.mass = p[5]
			b.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			b.freeze = true
			b.collision_layer = 0
			b.collision_mask = 0
			b.linear_damp = 0.15
			b.angular_damp = 1.2
			b.continuous_cd = true
			b.can_sleep = true
			var cs := CollisionShape3D.new()
			var mi := MeshInstance3D.new()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var sz: Vector3 = p[3]
			match str(p[2]):
				"box":
					var bs := BoxShape3D.new()
					bs.size = sz
					cs.shape = bs
					mi.mesh = _mesh("box")
					mi.scale = sz
				"sphere":
					var ss := SphereShape3D.new()
					ss.radius = sz.x
					cs.shape = ss
					mi.mesh = _mesh("sphere")
					mi.scale = Vector3.ONE * sz.x * 2.0
				_:
					var cp := CapsuleShape3D.new()
					cp.radius = sz.x
					cp.height = sz.y
					cs.shape = cp
					mi.mesh = _mesh("capsule")
					mi.scale = Vector3(sz.x * 2.0, sz.y * 0.5, sz.x * 2.0)
			b.add_child(cs)
			b.add_child(mi)
			b.transform = park * _rest[i]
			root.add_child(b)
			bodies.append(b)
			meshes.append(mi)
		# joints, made once in the rest layout; every spawn puts the parts back in that layout, so they hold
		for i in PARTS.size():
			var p: Array = PARTS[i]
			if str(p[7]) == "":
				continue
			var pa: int = p[1]
			var j: Joint3D
			var at: Vector3 = p[8]
			var lim: Vector2 = p[10]
			if joint_mode == "pin":
				j = PinJoint3D.new()
				j.transform = park * Transform3D(Basis.IDENTITY, at)
			elif p[7] == "hinge" and joint_mode != "cone":
				var h := HingeJoint3D.new()
				h.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
				h.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, lim.x)
				h.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, lim.y)
				if joint_mode == "full":
					h.set_param(HingeJoint3D.PARAM_LIMIT_SOFTNESS, 0.8)
					h.set_param(HingeJoint3D.PARAM_LIMIT_RELAXATION, 0.6)
				j = h
				# hinge axis is the joint's local Z: turn it to the body's side-to-side axis (X)
				j.transform = park * Transform3D(Basis(Vector3.UP, PI * 0.5), at)
			else:
				var c := ConeTwistJoint3D.new()
				if p[7] == "hinge":
					# elbows and knees as a narrow cone (more stable than hinge limits under big hits)
					lim = Vector2(1.2, 0.15)
				c.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, lim.x)
				c.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, lim.y)
				if joint_mode == "full":
					c.set_param(ConeTwistJoint3D.PARAM_SOFTNESS, 0.8)
					c.set_param(ConeTwistJoint3D.PARAM_RELAXATION, 0.6)
				j = c
				# twist axis is the joint's local X: turn it along the limb
				var limb: Vector3 = p[9]
				var bas := Basis(Vector3(0, 0, 1), -PI * 0.5) if limb.y < 0.0 else Basis(Vector3(0, 0, 1), PI * 0.5)
				j.transform = park * Transform3D(bas, at)
			j.name = "J_" + str(p[0])
			j.exclude_nodes_from_collision = true
			root.add_child(j)
			j.node_a = j.get_path_to(bodies[pa])
			j.node_b = j.get_path_to(bodies[i])
		root.visible = false
		var fig: Node3D = null
		if Figure.use_skinned and Figure._load_lib():
			fig = Figure.new()
			fig.name = "Figure"
			fig.configure((Figure.REF_LOOKS.teen as Dictionary).duplicate())
			root.add_child(fig)
			fig.freeze_pose(true)
			for mi in meshes:
				mi.visible = false
		_rigs.append({"root": root, "bodies": bodies, "meshes": meshes, "fig": fig, "bones": PackedInt32Array(),
			"offs": []})


func _park_xform(slot: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(slot * 6.0, PARK_Y, 0.0))


static func _mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var m: Mesh
	match kind:
		"box":
			var b := BoxMesh.new()
			b.size = Vector3.ONE
			m = b
		"sphere":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 10
			s.rings = 6
			m = s
		_:
			var c := CapsuleMesh.new()
			c.radius = 0.5
			c.height = 2.0
			c.radial_segments = 8
			c.rings = 2
			m = c
	_meshes[kind] = m
	return m


static func _mat(v: Variant) -> StandardMaterial3D:
	var col: Color = v if v is Color else Color.html(str(v))
	var key := col.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	_mats[key] = m
	return m


# ---------- API ----------

func spawn(xform: Transform3D, look: Dictionary, push: Vector3, hit_point := Vector3.INF, down_time := 4.0,
		get_up := true, from_fig: Node3D = null) -> int:
	if _rigs.is_empty():
		_build()
	var slot := _id.find(-1)
	if slot < 0:
		var oldest := 0
		for s in MAX:
			if _age[s] > _age[oldest]:
				oldest = s
		slot = oldest
		var old_id := _id[slot]
		var xf := _stand_xform(slot)
		_free_slot(slot)
		finished.emit(old_id, xf, false)
	_serial += 1
	var id := _serial
	_id[slot] = id
	_age[slot] = 0.0
	_still[slot] = 0.0
	_down[slot] = down_time
	_getup[slot] = 1 if get_up else 0
	_frozen[slot] = 0
	_ground[slot] = xform.origin.y
	_last_ok[slot] = xform.origin + Vector3(0, 0.95, 0)
	# keep the solver stable: a hard hit throws hard, but not faster than this
	if push.length() > MAX_PUSH:
		push = push.normalized() * MAX_PUSH
	var rig: Dictionary = _rigs[slot]
	var root: Node3D = rig.root
	var bodies: Array[RigidBody3D] = rig.bodies
	var meshes: Array[MeshInstance3D] = rig.meshes
	var cols := {
		"skin": look.get("skin", "#e3b08b"), "top": look.get("top", "#2b4a7a"), "legs": look.get("legs", "#1f2a3d"),
	}
	cols["sleeve"] = cols["top"] if str(look.get("sleeves", "long")) != "short" else cols["skin"]
	# upright, facing the way the person faced, a little above the ground so nothing starts inside it
	var base := Transform3D(Basis(Vector3.UP, xform.basis.get_euler().y), xform.origin + Vector3(0, 0.04, 0))
	var spin := push.cross(Vector3.UP) * -0.25
	for i in bodies.size():
		var b := bodies[i]
		var p: Array = PARTS[i]
		meshes[i].material_override = _mat(cols[str(p[6])])
		b.global_transform = base * _rest[i]
		b.collision_layer = Layers.RAGDOLLS
		b.collision_mask = Layers.RAGDOLL_MASK
		b.freeze = false
		b.sleeping = false
		var k := 1.0
		if hit_point != Vector3.INF:
			k = 1.12 if b.global_position.distance_to(hit_point) < 0.6 else 0.93
		b.linear_velocity = push * k
		b.angular_velocity = spin
	if rig.fig != null:
		_dress(slot, look, base, from_fig)
	root.visible = true
	return id


## Skinned slot: dress the figure, work out each body's offset to its bone (with the arms hanging, as the
## bodies are laid out), and optionally start the bodies in from_fig's current pose.
func _dress(slot: int, look: Dictionary, base: Transform3D, from_fig: Node3D) -> void:
	var rig: Dictionary = _rigs[slot]
	var fig = rig.fig
	fig.configure(look)
	fig.freeze_pose(true)
	fig.global_transform = base
	var far := fig.get_node_or_null("Far") as Node3D
	if far:
		far.visible = false
	var sk: Skeleton3D = fig.skeleton()
	if sk == null:
		return
	sk.reset_bone_poses()
	var zero := PackedFloat32Array()
	zero.resize(Figure.NCH)
	fig._channels(sk, zero, false)      # rest pose with the arms down, like the bodies
	var sg := sk.global_transform
	var bones := PackedInt32Array()
	var offs := []
	var bodies: Array = rig.bodies
	for i in PARTS.size():
		var bi: int = sk.find_bone(BONES[i])
		bones.append(bi)
		if bi < 0:
			offs.append(Transform3D())
			continue
		var gw: Transform3D = sg * sk.get_bone_global_pose(bi)
		offs.append((base * _rest[i]).affine_inverse() * gw)
	rig.bones = bones
	rig.offs = offs
	# copy the pose at knock-down: bodies where the person's bones are now
	if from_fig != null and is_instance_valid(from_fig) and from_fig.has_method("skeleton") and from_fig.visible:
		var fs: Skeleton3D = from_fig.skeleton()
		if fs != null and fs.get_bone_count() == sk.get_bone_count():
			var fg := fs.global_transform
			for i in PARTS.size():
				if bones[i] < 0:
					continue
				var t: Transform3D = fg * fs.get_bone_global_pose(bones[i]) * (offs[i] as Transform3D).affine_inverse()
				var b: RigidBody3D = bodies[i]
				b.global_transform = Transform3D(t.basis.orthonormalized(), t.origin + Vector3(0, 0.03, 0))
	_pose_bones(slot)


## Put the figure's bones on the bodies.
func _pose_bones(slot: int) -> void:
	var rig: Dictionary = _rigs[slot]
	var fig = rig.fig
	if fig == null:
		return
	var sk: Skeleton3D = fig.skeleton()
	var bones: PackedInt32Array = rig.bones
	if sk == null or bones.size() != PARTS.size():
		return
	var inv := sk.global_transform.affine_inverse()
	var bodies: Array = rig.bodies
	var offs: Array = rig.offs
	for i in PARTS.size():
		if bones[i] < 0:
			continue
		var t: Transform3D = inv * (bodies[i] as RigidBody3D).global_transform * (offs[i] as Transform3D)
		sk.set_bone_global_pose(bones[i], Transform3D(t.basis.orthonormalized(), t.origin))


func _process(_dt: float) -> void:
	for s in MAX:
		if _id.size() > s and _id[s] >= 0 and _rigs[s].fig != null and _frozen[s] == 0:
			_pose_bones(s)


func release(id: int) -> void:
	var slot := _id.find(id)
	if slot >= 0:
		_free_slot(slot)


func clear_all() -> void:
	for s in MAX:
		if _id[s] >= 0:
			_free_slot(s)


func active_count() -> int:
	var n := 0
	for s in MAX:
		if _id[s] >= 0:
			n += 1
	return n


func is_active(id: int) -> bool:
	return _id.find(id) >= 0


func pelvis_position(id: int) -> Vector3:
	var slot := _id.find(id)
	if slot < 0:
		return Vector3.INF
	return ((_rigs[slot].bodies as Array)[0] as RigidBody3D).global_position


func positions() -> PackedVector3Array:
	var out := PackedVector3Array()
	for s in MAX:
		if _id[s] >= 0:
			out.append(((_rigs[s].bodies as Array)[0] as RigidBody3D).global_position)
	return out


## Whether slot's ragdoll has been frozen after settling (for tests).
func is_settled(id: int) -> bool:
	var slot := _id.find(id)
	return slot >= 0 and _frozen[slot] == 1


# ---------- running ----------

func _physics_process(dt: float) -> void:
	for s in MAX:
		if _id[s] < 0:
			continue
		_age[s] += dt
		var bodies: Array = _rigs[s].bodies
		if _frozen[s] == 0:
			var pel: RigidBody3D = bodies[0]
			var tor: RigidBody3D = bodies[1]
			var v := maxf(pel.linear_velocity.length(), tor.linear_velocity.length())
			if v < SETTLE_SPEED or (pel.sleeping and tor.sleeping):
				_still[s] += dt
			else:
				_still[s] = 0.0
			var py := pel.global_position.y
			if py > _ground[s] - 0.6 and py < _ground[s] + 4.0:
				_last_ok[s] = pel.global_position
			elif py < _ground[s] - 2.5 or (py > _ground[s] + 9.0 and _age[s] > 0.6):
				# went through the ground (a thin mesh at speed) or the solver blew up: finish now, standing
				# where it last was
				var lid := _id[s]
				var lp := _last_ok[s]
				var lxf := Transform3D(Basis.IDENTITY, Vector3(lp.x, maxf(lp.y - 0.2, _ground[s] - 0.5), lp.z))
				var lup := _getup[s] == 1
				_free_slot(s)
				finished.emit(lid, lxf, lup)
				continue
			if _still[s] >= SETTLE_TIME:
				_frozen[s] = 1
				for b in bodies:
					(b as RigidBody3D).freeze = true
				_still[s] = 0.0
		else:
			_still[s] += dt
		if (_frozen[s] == 1 and _still[s] >= _down[s]) or _age[s] >= MAX_LIFE + _down[s]:
			var id := _id[s]
			var xf := _stand_xform(s)
			var up := _getup[s] == 1
			_free_slot(s)
			finished.emit(id, xf, up)


## Where the person stands up: under the pelvis, on the ground, facing from the head toward the feet side
## turned round (they get up facing the way their body lay).
func _stand_xform(slot: int) -> Transform3D:
	var bodies: Array = _rigs[slot].bodies
	var pel: Vector3 = (bodies[0] as RigidBody3D).global_position
	var head: Vector3 = (bodies[2] as RigidBody3D).global_position
	var feet := ((bodies[8] as RigidBody3D).global_position + (bodies[10] as RigidBody3D).global_position) * 0.5
	var d := Vector3(head.x - feet.x, 0.0, head.z - feet.z)
	var yaw := 0.0
	if d.length_squared() > 0.01:
		yaw = atan2(-d.x, -d.z)
	var y := pel.y - 0.2
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(pel + Vector3(0, 0.6, 0), pel + Vector3(0, -3.0, 0), Layers.GROUND_MASK)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			y = (hit.position as Vector3).y
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(pel.x, y, pel.z))


func _free_slot(s: int) -> void:
	_id[s] = -1
	var rig: Dictionary = _rigs[s]
	(rig.root as Node3D).visible = false
	var park := _park_xform(s)
	var bodies: Array = rig.bodies
	for i in bodies.size():
		var b: RigidBody3D = bodies[i]
		b.freeze = true
		b.collision_layer = 0
		b.collision_mask = 0
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
		b.global_transform = park * _rest[i]
