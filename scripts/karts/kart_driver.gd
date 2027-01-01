extends RefCounted
## Sits a figure (figure.gd) in a kart: lying back in the seat, both hands on the rim of the steering wheel and turning with it,
## both feet at the pedals. Laid over the figure's own "sit" clip through figure.gd's pose_over.
##   var d := Driver.new(); d.sit(figure, kart)   ...   d.leave()

const Kart = preload("res://scripts/karts/kart.gd")
const CURL := 1.35            # how far the fingers are closed round the rim
const EASE := 0.3             # s from the clip's pose into this one

var fig: Node3D = null
var kart: Kart = null
var w := 0.0                  # 0..1: how much of this pose
var _at := 0.0


func sit(f: Node3D, k: Kart, at_once := false) -> void:
	fig = f
	kart = k
	w = 1.0 if at_once else 0.0
	_at = Time.get_ticks_msec() * 0.001
	f.set("pose_over", _pose)


func leave() -> void:
	if fig != null and is_instance_valid(fig) and fig.get("pose_over") == _pose: fig.set("pose_over", Callable())
	fig = null
	kart = null


## Where a figure stands in the kart's space so that its hips are on the seat (it faces its own -Z).
static func root_in(k: Kart, f: Node3D) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), k.seat_local() - Vector3(0.0, f.hip_height(), 0.0))


func _pose(f: Node3D, sk: Skeleton3D) -> void:
	if kart == null or not is_instance_valid(kart): return
	var now := Time.get_ticks_msec() * 0.001
	w = minf(1.0, w + maxf(now - _at, 0.0) / EASE)
	_at = now
	var bi: Dictionary = f._bi
	var was := {}
	for i in sk.get_bone_count(): was[i] = sk.get_bone_pose_rotation(i)
	var hip_was := sk.get_bone_pose_position(0)
	var to_sk := sk.global_transform.affine_inverse() * kart.global_transform
	var turn := to_sk.basis.orthonormalized()

	# the trunk: rest pose, laid back in the seat, the back a little round, the head up
	for b in ["Hips", "Spine", "Chest", "Neck", "Head", "LeftShoulder", "RightShoulder"]:
		if bi.has(b): sk.set_bone_pose_rotation(bi[b], f._rest_l[bi[b]])
	sk.set_bone_pose_position(0, to_sk * kart.seat_local())
	_tilt(f, sk, "Hips", -0.42, turn)
	_tilt(f, sk, "Spine", 0.12, Basis())
	_tilt(f, sk, "Chest", 0.10, Basis())
	_tilt(f, sk, "Neck", 0.08, Basis())
	# looks into the bend
	_tilt(f, sk, "Head", 0.06, Basis(Vector3.UP, clampf(kart.steer_angle * 0.9, -0.35, 0.35)))

	var wheel: Transform3D = kart._wheel_node.transform
	var rest := Transform3D(kart._rest_steer, wheel.origin)
	var spin := wheel.basis.orthonormalized() * rest.basis.orthonormalized().inverse()
	var axis := rest.basis.y.normalized()              # out of the wheel, towards the driver
	for sd in [1.0, -1.0]:
		var side := "Left" if sd > 0.0 else "Right"
		# hand: on the rim, thumb up along it, knuckles forward, palm to the middle
		var m := kart.mark("Hand_L" if sd > 0.0 else "Hand_R")
		var up := axis.cross(Vector3.RIGHT).normalized()
		if up.y < 0.0: up = -up
		var ahead := (-axis * 0.85 + Vector3(-sd * 0.35, 0.0, 0.0) + up * 0.25).normalized()
		var grip := rest.origin + spin * (m - rest.origin + Vector3(sd * 0.018, 0.0, 0.0) - ahead * 0.075)
		var ih: int = bi[side + "Hand"]
		var rg: Basis = f._rest_g[ih]
		var hb := turn * spin * _frame(ahead, up) * _frame(rg.y, Vector3.BACK).inverse() * rg
		_limb(f, sk, side + "UpperArm", side + "LowerArm", side + "Hand", to_sk * grip, turn * Vector3(sd * 0.75, -0.6, -0.25), hb)
		if bi.has(side + "Fingers"):
			var fi: int = bi[side + "Fingers"]
			sk.set_bone_pose_rotation(fi, f._rest_l[fi] * Quaternion(((f._rest_g[fi] as Basis).inverse() * Vector3.BACK).normalized(), -sd * CURL))
		# foot: the heel on the floor behind the pedal, the ball against it; it goes down with it
		var press: float = kart.throttle_in if sd < 0.0 else kart.brake_in
		var ft := kart.mark("Foot_L" if sd > 0.0 else "Foot_R") + Vector3(0.0, -0.045, -0.105)
		var fg: Basis = f._rest_g[bi[side + "Foot"]]
		var fb := turn * Basis(Vector3.RIGHT, -0.80 + 0.22 * press) * Basis(Vector3.UP, sd * 0.12) * fg
		_limb(f, sk, side + "UpperLeg", side + "LowerLeg", side + "Foot", to_sk * ft, turn * Vector3(sd * 0.30, 1.0, 0.1), fb)
	if w < 1.0:
		sk.set_bone_pose_position(0, hip_was.lerp(sk.get_bone_pose_position(0), w))
		for i in was: sk.set_bone_pose_rotation(i, (was[i] as Quaternion).slerp(sk.get_bone_pose_rotation(i), w))


static func _frame(y: Vector3, z: Vector3) -> Basis:
	y = y.normalized()
	z = (z - y * z.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


## Lean bone b forward by a (about the body's own left-right axis), after `also`.
static func _tilt(f: Node3D, sk: Skeleton3D, b: String, a: float, also: Basis) -> void:
	var i: int = f._bi.get(b, -1)
	if i < 0: return
	var g: Basis = f._rest_g[i]
	var d := also * Basis(Vector3.RIGHT, a)
	sk.set_bone_pose_rotation(i, (Basis(sk.get_bone_pose_rotation(i)) * (g.inverse() * d * g)).get_rotation_quaternion())


## Two bones and what hangs on them so that the last one starts at `to`, the joint between them on the side of `pole`.
static func _limb(f: Node3D, sk: Skeleton3D, up_n: String, lo_n: String, end_n: String, to: Vector3, pole: Vector3, end_b: Basis) -> void:
	var iu: int = f._bi[up_n]
	var il: int = f._bi[lo_n]
	var ie: int = f._bi[end_n]
	sk.set_bone_pose_rotation(iu, f._rest_l[iu])
	sk.set_bone_pose_rotation(il, f._rest_l[il])
	var gu := sk.get_bone_global_pose(iu)
	var a := gu.origin
	var b := sk.get_bone_global_pose(il).origin
	var c := sk.get_bone_global_pose(ie).origin
	var la := a.distance_to(b)
	var lb := b.distance_to(c)
	var v := to - a
	var d := clampf(v.length(), absf(la - lb) + 0.02, (la + lb) * 0.995)
	var dir := v.normalized()
	to = a + dir * d
	var x := (la * la - lb * lb + d * d) / (2.0 * d)
	pole = (pole - dir * pole.dot(dir)).normalized()
	var k := a + dir * x + pole * sqrt(maxf(la * la - x * x, 0.0))
	var nu := Basis(Quaternion((b - a).normalized(), (k - a).normalized())) * gu.basis.orthonormalized()
	var par := sk.get_bone_global_pose(sk.get_bone_parent(iu)).basis.orthonormalized()
	sk.set_bone_pose_rotation(iu, (par.inverse() * nu).get_rotation_quaternion())
	var gl := sk.get_bone_global_pose(il)
	var c2 := sk.get_bone_global_pose(ie).origin
	var nl := Basis(Quaternion((c2 - gl.origin).normalized(), (to - gl.origin).normalized())) * gl.basis.orthonormalized()
	sk.set_bone_pose_rotation(il, (nu.inverse() * nl).get_rotation_quaternion())
	sk.set_bone_pose_rotation(ie, (nl.inverse() * end_b.orthonormalized()).get_rotation_quaternion())
