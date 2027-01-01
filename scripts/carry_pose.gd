extends Node
## What the player carries, on his body (scripts/story_items.gd makes this; scripts/interact.gd says what he has):
##   in both hands   the thing itself in front of him, a hand at each side of it
##   in the bag      the holdall by its handles in the right hand, a second one in the left (unless the torch is in it),
##                   a third on his back; while he climbs or fights the first goes on his back, on its shoulder strap
##   getting in a car  what he has goes in ahead of him and is not drawn until he is out again
##
## Nothing here knows one body. The places come from the skeleton's named bones each frame, and how far a thing has to
## stay off the belly, the thigh and the back is measured once on the meshes the figure wears (_measure). The shoulder
## strap is the shortest loop round those same meshes, bag included, so it lies on any body and never through it.
##
## scripts/figure.gd calls pose(skeleton) after its own layers (carry_hook). Cost: two arms bent and one or two
## transforms a frame while something is carried, nothing at all otherwise.

const Items = preload("res://scripts/story_items.gd")

const AIR := 0.02                  # m kept between a thing and the body
const FIST := 0.085                # m from the wrist to the middle of the closed hand
const PALM := 0.075
const STOW := 0.3                  # s to put it in the car
const HIDE := ["enter_car", "sit_drive", "exit_car", "knocked_down", "get_up"]
const HELD_LOW := 0.43             # m from the grip of a held holdall to its lowest point

var game: Node = null
var player: Node = null
var interact: Node = null
var fig: Node3D = null

var _bags: Array[Node3D] = []      # drawn bags, each {held mesh | lying mesh} under one node
var _bag_models: Array[String] = []
var _thing: Node3D = null          # what is in both hands
var _thing_box := AABB()
var _thing_rot := Basis()
var _thing_model := ""
var _strap: MeshInstance3D = null
var _body := {}                    # _measure()
var _body_of: Object = null
var _w := {"Left": 0.0, "Right": 0.0}      # how far each arm has come over to its hold
var _now := 0.0
var _stow_t := -1.0
var _stow_from := {}
var _sway := 0.0


func setup(g: Node, it: Node) -> void:
	game = g
	interact = it
	player = it.get("player")
	fig = player.get("figure") if player != null else null
	if not interact.carry_changed.is_connected(refresh):
		interact.carry_changed.connect(refresh)
	refresh()


## Which holdalls the bag's contents stand for: one for each holdall of notes, one for everything else.
static func bags_for(bag: Array) -> Array[String]:
	var out: Array[String] = []
	var other := false
	for b in bag:
		var m := Items.model_for(str(b.get("name", "")), "bag")
		if m == "holdall_notes":
			out.append(m)
		else:
			other = true
	if other:
		out.push_front("holdall")
	return out


func refresh() -> void:
	if interact == null or player == null:
		return
	fig = player.get("figure")
	if fig == null:
		return
	var want := bags_for(interact.bag)
	if want.size() > 3:
		want.resize(3)
	if want != _bag_models:
		for b in _bags:
			if is_instance_valid(b):
				b.queue_free()
		_bags.clear()
		_drop_strap()
		_bag_models = want
		for m in want:
			var n := Node3D.new()
			n.name = "Bag"
			var held := Items.make(m, true)
			held.name = "Held"
			n.add_child(held)
			var back := Items.make(m)
			back.name = "Back"
			back.visible = false
			n.add_child(back)
			n.visible = false
			fig.add_child(n)
			_bags.append(n)
	var h: Dictionary = interact.hands
	var prop = h.get("prop")
	_thing = null
	if prop is Node3D and is_instance_valid(prop):
		_thing = prop
		var m := Items.model_for(str(h.get("name", "")), "hands")
		_thing_model = m
		_thing_rot = Items.hold_turn(m)
		_thing_box = Transform3D(_thing_rot, Vector3.ZERO) * Items.box(m)
		if _thing.get_parent() != fig and fig.get("skinned") == true:
			_thing.reparent(fig, false)
	var on: bool = _thing != null or not _bags.is_empty()
	if fig.get("skinned") == true:
		fig.set("carry_hook", pose if on else Callable())
		if fig.get("_bag") is Node3D:
			(fig._bag as Node3D).visible = false      # (the figure's own plain bag is for people without this)
	else:
		# the plain capsule figure (tests): by the attach points alone
		for i in _bags.size():
			var at: Node3D = fig.attach(["hand_r", "hand_l", "seat"][i])
			if _bags[i].get_parent() != at:
				_bags[i].reparent(at, false)
			_bags[i].visible = true
	if not on:
		_w = {"Left": 0.0, "Right": 0.0}
		_stow_t = -1.0


func _exit_tree() -> void:
	if is_instance_valid(fig) and fig.get("carry_hook") != null:
		fig.set("carry_hook", Callable())


# ------------------------------------------------------------------------------------------- the body

## How far the figure's meshes reach in front of the hips, to the side of them and behind the chest, in the skeleton's
## space (+Z forward, +X his left), as it stands at rest; arms left out. And the trunk's points, for the strap.
func _measure(sk: Skeleton3D) -> Dictionary:
	var hips := sk.get_bone_global_rest(sk.find_bone("Hips")).origin
	var chest := sk.get_bone_global_rest(sk.find_bone("Chest")).origin
	var arm := {}
	for i in sk.get_bone_count():
		var b := i
		while b >= 0:
			var n := sk.get_bone_name(b)
			if n.contains("Arm") or n.contains("Hand"):
				arm[i] = true
				break
			b = sk.get_bone_parent(b)
	var front := 0.0
	var side := 0.0
	var back := 0.0
	var trunk := PackedVector3Array()
	# the plainest meshes the figure has: the far or middle level
	var use: Array = []
	for lod in [["L2_"], ["_lod1"], [""]]:
		for c in sk.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).skin != null and (c as MeshInstance3D).mesh is ArrayMesh and String(c.name).contains(lod[0]):
				use.append(c)
		if not use.is_empty():
			break
	for mi: MeshInstance3D in use:
		var bind := {}
		for b in mi.skin.get_bind_count():
			var bn := mi.skin.get_bind_name(b)
			bind[b] = sk.find_bone(bn) if bn != &"" else mi.skin.get_bind_bone(b)
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if a[Mesh.ARRAY_BONES] == null or v.is_empty():
				continue
			var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / v.size()
			var keep := PackedByteArray()
			keep.resize(v.size())
			for i in v.size():
				var best := 0
				for k in per:
					if ws[i * per + k] > ws[i * per + best]:
						best = k
				var bone: int = bind.get(bones[i * per + best], -1)
				if arm.has(bone):
					continue
				var p := v[i]
				if p.y > hips.y - 0.08 and p.y < hips.y + 0.34:
					front = maxf(front, p.z)
				if p.y > hips.y - 0.36 and p.y < hips.y + 0.1:
					side = maxf(side, absf(p.x))
				if p.y > chest.y - 0.2 and p.y < chest.y + 0.24:
					back = maxf(back, -p.z)
				keep[i] = 1 if p.y > hips.y - 0.12 else 0
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for q in range(0, ix.size(), 3):
				if keep[ix[q]] + keep[ix[q + 1]] + keep[ix[q + 2]] == 3:
					trunk.append_array([v[ix[q]], v[ix[q + 1]], v[ix[q + 2]]])
	return {"front": front if front > 0.0 else 0.15, "side": side if side > 0.0 else 0.19, "back": back if back > 0.0 else 0.15, "trunk": trunk}


# ------------------------------------------------------------------------------------------- each frame

func pose(sk: Skeleton3D) -> void:
	if fig == null or not is_instance_valid(fig):
		return
	var t := Time.get_ticks_usec() * 0.000001
	var dt := clampf(t - _now, 0.0, 0.1)
	_now = t
	if _body_of != sk:
		_body_of = sk
		_body = _measure(sk)
		_drop_strap()
	var st := str(fig.state)
	if st in HIDE or fig.get("_frozen") == true:
		_stow(dt, st)
		return
	_stow_t = -1.0
	_stow_from.clear()
	var to_fig := fig.global_transform.affine_inverse() * sk.global_transform
	var k: float = 1.0 / maxf(sk.global_transform.basis.get_scale().y, 0.2)     # metres -> skeleton units
	var busy: bool = fig.get("_ext") == true or str(fig.action) != ""
	var use := {"Left": false, "Right": false}
	if _thing != null and is_instance_valid(_thing):
		_thing.visible = true
		var size := _thing_box.size * k
		if busy:
			# both hands needed on the wall: slung on his back
			var c := _back_frame(sk)
			_put_at(_thing, to_fig, c * Transform3D(_thing_rot, Vector3(0.0, -size.y * 0.5, -size.z * 0.5) - _foot(k)), k)
		else:
			use = {"Left": true, "Right": true}
			_hands(sk, to_fig, k, size)
	var free: Array[String] = ["Right"]
	if fig.hold_l != true:
		free.append("Left")
	if busy or _thing != null:
		free.clear()
	for i in _bags.size():
		var b := _bags[i]
		var in_hand := i < free.size()
		var worn := not in_hand and i == (0 if free.is_empty() else free.size()) and _thing == null
		b.visible = in_hand or worn
		(b.get_node("Held") as Node3D).visible = in_hand
		(b.get_node("Back") as Node3D).visible = worn
		if in_hand:
			use[free[i]] = true
			_by_handles(sk, to_fig, k, b, free[i], dt)
		elif worn:
			_on_back(sk, to_fig, k, b, i)
	if _strap != null:
		_strap.visible = false
		for b in _bags:
			if b.visible and (b.get_node("Back") as Node3D).visible:
				_strap.visible = true
	for sd in use:
		_w[sd] = move_toward(float(_w[sd]), 1.0 if use[sd] else 0.0, dt * 7.0)


## The middle of the thing's underside, turned as it is held.
func _foot(k: float) -> Vector3:
	return Vector3(_thing_box.get_center().x, _thing_box.position.y, _thing_box.get_center().z) * k


func _put_at(n: Node3D, to_fig: Transform3D, x: Transform3D, k: float) -> void:
	var t := to_fig * x
	n.transform = Transform3D(t.basis.orthonormalized(), t.origin)


## In front of him: the back of the thing just off the belly, its bottom at the hips, a palm at each side.
func _hands(sk: Skeleton3D, to_fig: Transform3D, k: float, size: Vector3) -> void:
	var hips := sk.get_bone_global_pose(0).origin
	var low := hips.y + (0.035 * k if size.y > 0.3 * k else 0.09 * k)
	var near := hips.z + float(_body.front) + AIR * k
	var at := Vector3(hips.x, low, near + size.z * 0.5)
	_put_at(_thing, to_fig, Transform3D(_thing_rot, at - _foot(k)), k)
	for sd: String in ["Left", "Right"]:
		var sg := 1.0 if sd == "Left" else -1.0
		var palm := Vector3(at.x + sg * (size.x * 0.5 + 0.022 * k), low + minf(size.y * 0.35, 0.1 * k), near + clampf(size.z * 0.5, 0.05 * k, 0.17 * k))
		var way := Vector3(0.0, -0.12, 1.0).normalized()
		var hold := Items.hold_at(_thing_model, sd)
		if hold.is_finite():
			# from below, the palm up
			palm = at - _foot(k) + _thing_rot * hold * k + Vector3(0.0, -0.075, 0.0) * k
			_arm(sk, sd, palm - way * PALM * k, way, Vector3(sg * 0.25, 1.0, 0.0).normalized(), Vector3(sg * 0.7, -1.0, -0.35))
			continue
		_arm(sk, sd, palm - way * PALM * k, way, Vector3(-sg, 0.0, 0.0), Vector3(sg * 0.7, -1.0, -0.35))


## By its handles at his side: as far out as the bag is thick, so that it clears the thigh.
func _by_handles(sk: Skeleton3D, to_fig: Transform3D, k: float, b: Node3D, sd: String, dt: float) -> void:
	var sg := 1.0 if sd == "Left" else -1.0
	var hips := sk.get_bone_global_pose(0).origin
	var sh := sk.get_bone_global_pose(sk.find_bone(sd + "UpperArm")).origin
	var ln := _reach(sk, sd)
	var x: float = hips.x + sg * (float(_body.side) + (0.146 + AIR) * k)
	var z := lerpf(hips.z, sh.z, 0.5) + 0.03 * k
	var d := Vector2(x - sh.x, z - sh.z).length_squared()
	var wrist := sh.y - sqrt(maxf(ln * ln * 0.965 - d, 0.01))
	var low := (HELD_LOW + 0.05) * k
	wrist = maxf(wrist, low + FIST * k)
	_arm(sk, sd, Vector3(x, wrist, z), Vector3.DOWN, Vector3(-sg, 0.0, 0.0), Vector3(sg * 0.25, 0.0, -1.0))
	# it swings a little behind the steps
	var spd := float(fig.speed)
	var f: float = fig.get("_clip_frac") if spd > 0.2 else 0.0
	_sway = lerpf(_sway, sin(f * TAU) * clampf(spd * 0.035, 0.0, 0.13), 1.0 - exp(-9.0 * dt))
	_put_at(b, to_fig, Transform3D(Basis(Vector3.RIGHT, _sway * sg) * Basis(Vector3.UP, PI * 0.5), Vector3(x, wrist - FIST * k, z)), k)
	_grip(sk, sd)


func _reach(sk: Skeleton3D, sd: String) -> float:
	var a := sk.get_bone_global_pose(sk.find_bone(sd + "UpperArm")).origin
	var b := sk.get_bone_global_pose(sk.find_bone(sd + "LowerArm")).origin
	var c := sk.get_bone_global_pose(sk.find_bone(sd + "Hand")).origin
	return a.distance_to(b) + b.distance_to(c)


## The chest bone's place now, turned upright in the skeleton's axes, at the back of the clothes.
func _back_frame(sk: Skeleton3D) -> Transform3D:
	var i := sk.find_bone("Chest")
	var move := sk.get_bone_global_pose(i) * sk.get_bone_global_rest(i).affine_inverse()
	var c := sk.get_bone_global_rest(i).origin
	return move.orthonormalized() * Transform3D(Basis(), Vector3(0.0, c.y, -float(_body.back) - AIR))


## The bag on his back lies along the strap: from the right shoulder down to the left hip.
func _sling(sk: Skeleton3D) -> Array:
	var chest := sk.get_bone_global_rest(sk.find_bone("Chest")).origin
	var neck := sk.get_bone_global_rest(sk.find_bone("Neck")).origin if sk.find_bone("Neck") >= 0 else sk.get_bone_global_rest(sk.find_bone("Head")).origin
	var ua := sk.get_bone_global_rest(sk.find_bone("RightUpperArm")).origin
	var hips := sk.get_bone_global_rest(sk.find_bone("Hips")).origin
	var top := Vector3(lerpf(neck.x, ua.x, 0.52), 0.0, 0.0)
	top.y = maxf(neck.y, ua.y)
	var low := Vector3(float(_body.side) * 0.95, hips.y + 0.10, 0.0)
	return [top, (low - top).normalized(), chest]


func _on_back(sk: Skeleton3D, to_fig: Transform3D, k: float, b: Node3D, i: int) -> void:
	var sl := _sling(sk)
	var e: Vector3 = sl[1]
	var ci := sk.find_bone("Chest")
	var move := (sk.get_bone_global_pose(ci) * sk.get_bone_global_rest(ci).affine_inverse()).orthonormalized()
	# the middle of the bag on the strap's line, behind the chest; its underside to the back
	var mid: Vector3 = sl[0] + e * (((sl[2] as Vector3).y - 0.03 - (sl[0] as Vector3).y) / e.y)
	mid.z = -float(_body.back) - AIR * k
	var bs := Basis(e, Vector3(0, 0, -1), e.cross(Vector3(0, 0, -1)))
	_put_at(b, to_fig, move * Transform3D(bs, mid), k)
	if _strap == null:
		_make_strap(sk, k, sl, mid, e)
	if _strap != null:
		_strap.visible = true
		var t := to_fig * move
		_strap.transform = t


func _drop_strap() -> void:
	if _strap != null and is_instance_valid(_strap):
		_strap.queue_free()
	_strap = null


## The strap: the tight loop round the trunk and the two ends of the bag, in the slanting plane through both.
func _make_strap(sk: Skeleton3D, k: float, sl: Array, mid: Vector3, e: Vector3) -> void:
	var n := e.cross(Vector3(0, 0, 1)).normalized()
	var o: Vector3 = sl[0]
	var pts := PackedVector2Array()
	# where the plane cuts the clothes, at the middle and both edges of the strap
	var tri: PackedVector3Array = _body.trunk
	for off in [-0.022 * k, 0.0, 0.022 * k]:
		for q in range(0, tri.size(), 3):
			for w in 3:
				var a := tri[q + w] - o
				var b := tri[q + (w + 1) % 3] - o
				var da := a.dot(n) - float(off)
				var db := b.dot(n) - float(off)
				if da * db < 0.0:
					var c := a.lerp(b, da / (da - db))
					pts.append(Vector2(c.dot(e), c.z + o.z))
	var m := (mid - o).dot(e)
	var ring := 0.3 * k
	var zr := mid.z - 0.2 * k
	if pts.size() < 6:
		return
	pts.append(Vector2(m - ring, zr))
	pts.append(Vector2(m + ring, zr))
	var hull := Geometry2D.convex_hull(pts)
	if hull.size() < 5:
		return
	hull.remove_at(hull.size() - 1)
	# from one ring round the front to the other: leave out the edge between the two rings
	var from := -1
	var to := -1
	for i in hull.size():
		if hull[i].distance_to(Vector2(m - ring, zr)) < 0.001: from = i
		if hull[i].distance_to(Vector2(m + ring, zr)) < 0.001: to = i
	if from < 0 or to < 0:
		return
	var line := PackedVector2Array()
	var step := 1 if (from + 1) % hull.size() != to else -1
	var i := from
	while true:
		line.append(hull[i])
		if i == to:
			break
		i = posmod(i + step, hull.size())
	# even points, standing off the cloth
	var c := Vector2.ZERO
	for q in line:
		c += q
	c /= float(line.size())
	var fine := PackedVector2Array()
	for j in line.size() - 1:
		var cut := maxi(int(line[j].distance_to(line[j + 1]) / (0.03 * k)), 1)
		for q in cut:
			fine.append(line[j].lerp(line[j + 1], float(q) / float(cut)))
	fine.append(line[line.size() - 1])
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := 0.018 * k
	var out: Array[Vector2] = []
	for j in fine.size():
		var a := fine[maxi(j - 1, 0)]
		var b := fine[mini(j + 1, fine.size() - 1)]
		var nn := (b - a).orthogonal().normalized()
		if nn.dot(fine[j] - c) < 0.0:
			nn = -nn
		out.append(nn)
	var v := 0.0
	for j in fine.size() - 1:
		var v2 := v + fine[j].distance_to(fine[j + 1]) / k
		var q: Array = []
		for w in [[j, v], [j + 1, v2]]:
			for lift in [0.010 * k, 0.0135 * k]:
				var p2: Vector2 = fine[w[0]] + out[w[0]] * lift
				for sd in [-1.0, 1.0]:
					q.append([o + e * p2.x + Vector3(0, 0, p2.y) + n * hw * sd, e * out[w[0]].x + Vector3(0, 0, out[w[0]].y), Items.strap_uv(w[1], sd)])
		# outside, inside, the two edges
		for face in [[2, 3, 7, 6, 1.0], [1, 0, 4, 5, -1.0], [0, 2, 6, 4, 1.0], [3, 1, 5, 7, 1.0]]:
			for x in [0, 1, 2, 0, 2, 3]:
				var r: Array = q[face[x]]
				s.set_normal((r[1] as Vector3) * float(face[4]))
				s.set_uv(r[2])
				s.set_color(Color(0.55, 0.55, 0.55))
				s.add_vertex(r[0])
		v = v2
	_strap = MeshInstance3D.new()
	_strap.name = "Strap"
	s.generate_tangents()
	_strap.mesh = s.commit()
	_strap.material_override = Items.material(true)
	_strap.visibility_range_end = 40.0
	fig.add_child(_strap)


## Getting in: from where it hangs into the car ahead of him, then out of sight.
func _stow(dt: float, st: String) -> void:
	var all: Array = _bags.duplicate()
	if _thing != null and is_instance_valid(_thing):
		all.append(_thing)
	if _strap != null:
		_strap.visible = false
	if st == "enter_car" and _stow_t < 0.0:
		_stow_t = 0.0
		for n: Node3D in all:
			if n.visible:
				_stow_from[n] = n.global_transform
	if _stow_t >= 0.0 and st == "enter_car":
		_stow_t += dt
	var u := clampf(_stow_t / STOW, 0.0, 1.0)
	var goal := Vector3.INF
	var ce = game.get("car_entry") if game != null else null
	var car = game.get("car") if game != null else null
	var cd: CarDoors = CarDoors.of(car) if ce != null and car is Node else null
	if cd != null:
		var a := cd.seat_world_point("driver")
		var b := cd.seat_world_point("passenger")
		goal = a.lerp(b, 0.25 if a.distance_squared_to(fig.global_position) < b.distance_squared_to(fig.global_position) else 0.75) + Vector3.UP * 0.1
	for n: Node3D in all:
		n.visible = st == "enter_car" and u < 1.0 and _stow_from.has(n) and goal.is_finite()
		if n.visible:
			var x: Transform3D = _stow_from[n]
			x.origin = x.origin.lerp(goal, u) + Vector3.UP * 0.25 * sin(PI * u)
			n.global_transform = x


# ------------------------------------------------------------------------------------------- arms

## Bend one arm so that the wrist is at `to` with the hand pointing along `way`, its palm facing `palm` and the elbow
## towards `pole` (skeleton space). From the rest pose, so it does not matter which clip is running underneath.
func _arm(sk: Skeleton3D, sd: String, to: Vector3, way: Vector3, palm: Vector3, pole: Vector3) -> void:
	var w := smoothstep(0.0, 1.0, float(_w[sd]))
	if w <= 0.0:
		return
	var iu := sk.find_bone(sd + "UpperArm")
	var il := sk.find_bone(sd + "LowerArm")
	var ih := sk.find_bone(sd + "Hand")
	if iu < 0 or il < 0 or ih < 0:
		return
	var a := sk.get_bone_global_pose(iu).origin
	var ru := sk.get_bone_global_rest(iu)
	var rl := sk.get_bone_global_rest(il)
	var rh := sk.get_bone_global_rest(ih)
	var la := ru.origin.distance_to(rl.origin)
	var lb := rl.origin.distance_to(rh.origin)
	var v := to - a
	var d := clampf(v.length(), 0.08, (la + lb) * 0.999)
	var dir := v.normalized()
	var x := (la * la - lb * lb + d * d) / (2.0 * d)
	var h := sqrt(maxf(la * la - x * x, 0.0))
	pole = (pole - dir * pole.dot(dir)).normalized()
	var el := a + dir * x + pole * h
	var end := a + dir * d
	var bu := Basis(Quaternion((rl.origin - ru.origin).normalized(), (el - a).normalized())) * ru.basis.orthonormalized()
	var bl := Basis(Quaternion((rh.origin - rl.origin).normalized(), (end - el).normalized())) * rl.basis.orthonormalized()
	# the hand: at rest it lies along the forearm, the palm to the thigh
	var r0 := (rh.origin - rl.origin).normalized()
	var p0 := _palm(sk, sd, r0)
	var bh := _frame(way, palm) * _frame(r0, p0).inverse() * rh.basis.orthonormalized()
	var par := sk.get_bone_parent(iu)
	var pb := sk.get_bone_global_pose(par).basis.orthonormalized()
	_turn(sk, iu, pb.inverse() * bu, w)
	_turn(sk, il, sk.get_bone_global_pose(iu).basis.orthonormalized().inverse() * bl, w)
	_turn(sk, ih, sk.get_bone_global_pose(il).basis.orthonormalized().inverse() * bh, w)


## The way the palm faces at rest: the side its fingers close towards.
static func _palm(sk: Skeleton3D, sd: String, r0: Vector3) -> Vector3:
	var fb := sk.find_bone(sd + "Fingers")
	if fb >= 0:
		var b := sk.get_bone_global_rest(fb).basis.orthonormalized()
		var p := b * (Quaternion(Vector3.RIGHT, 1.2) * Vector3.UP)
		p -= r0 * p.dot(r0)
		if p.length_squared() > 0.05:
			return p.normalized()
	return Vector3(-1.0 if sd == "Left" else 1.0, 0.0, 0.0)


static func _frame(way: Vector3, palm: Vector3) -> Basis:
	var y := way.normalized()
	var z := (palm - y * palm.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


static func _turn(sk: Skeleton3D, i: int, b: Basis, w: float) -> void:
	var q := b.orthonormalized().get_rotation_quaternion()
	sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(q, w) if w < 1.0 else q)


func _grip(sk: Skeleton3D, sd: String) -> void:
	var kind := str(fig.get("_model_kind"))
	var lib: Dictionary = fig.get("_new_lib") if fig.get("_new_lib") is Dictionary else {}
	if lib.has(kind) and (lib[kind] as Dictionary).get("grip") is Dictionary:
		for bn: String in lib[kind].grip:
			var i := sk.find_bone(bn)
			if bn.begins_with(sd) and i >= 0:
				sk.set_bone_pose_rotation(i, lib[kind].grip[bn])
	var fb := sk.find_bone(sd + "Fingers")
	if fb >= 0:
		sk.set_bone_pose_rotation(fb, sk.get_bone_rest(fb).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, 1.2))
