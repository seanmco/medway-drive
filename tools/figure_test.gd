extends SceneTree
## Headless test of the on-foot player and the shared figure (roadmap 1.6.0) in a tiny world: a floor, a
## 0.15 m kerb and a wall standing on the kerb. Input goes through the real input actions.
##   godot --headless --path . --fixed-fps 120 --script res://tools/figure_test.gd
## Checks: stands on the floor; walks forward; climbs the kerb; stops at the wall; jumps and lands; the camera
## spring arm stays on the near side of the wall; the figure's states and attach points.

const Player = preload("res://scripts/player.gd")
const Figure = preload("res://scripts/figure.gd")
const Layers = preload("res://scripts/layers.gd")

const KERB_FROM := -2.0     # the kerb runs from here towards -Z
const WALL_FACE := -7.75    # near face of the wall

var fails := 0
var world: Node3D
var p: CharacterBody3D


func _initialize() -> void:
	_watchdog()
	_run()


func _watchdog() -> void:
	await create_timer(150.0, true, true, true).timeout
	print("TEST figure_test FAIL (timed out)")
	quit(2)


func _box(size: Vector3, pos: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = Layers.WORLD
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	sb.position = pos
	world.add_child(sb)


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await process_frame
	world = Node3D.new()
	root.add_child(world)
	_box(Vector3(60, 1, 60), Vector3(0, -0.5, 0))                                  # floor, top at y = 0
	_box(Vector3(20, 0.15, 20), Vector3(0, 0.075, KERB_FROM - 10.0))               # kerb from z = -2 to -22
	_box(Vector3(20, 3, 0.5), Vector3(0, 0.15 + 1.5, WALL_FACE - 0.25))            # wall on the kerb
	p = Player.new()
	world.add_child(p)
	p.place(Vector3(0, 0.3, 0), 0.0)
	var seen := {}
	p.figure.action_finished.connect(func(s): seen["done_" + s] = true)

	# 1. stands
	await frames(60)
	check("stands_on_floor", p.grounded and absf(p.global_position.y) < 0.03, "y=%.3f grounded=%s" % [p.global_position.y, p.grounded])
	check("idle_state", p.figure.state == "idle", p.figure.state)

	# 2. walks forward (-Z), up the kerb, into the wall
	Input.action_press("move_forward")
	var min_z := 0.0
	var on_kerb_y := -1.0
	for i in 360:
		await physics_frame
		seen[p.figure.state] = true
		min_z = minf(min_z, p.global_position.z)
		if p.global_position.z < KERB_FROM - 1.0 and on_kerb_y < 0.0:
			on_kerb_y = p.global_position.y
	Input.action_release("move_forward")
	var z := p.global_position.z
	check("moves", min_z < -5.0, "min z=%.2f" % min_z)
	check("ran", seen.has("run"), str(seen.keys()))
	check("climbs_kerb", on_kerb_y > 0.12 and on_kerb_y < 0.2, "y on kerb=%.3f" % on_kerb_y)
	check("on_kerb_at_wall", absf(p.global_position.y - 0.15) < 0.03, "y=%.3f" % p.global_position.y)
	check("wall_blocks", min_z > WALL_FACE + Player.RADIUS - 0.05, "min z=%.3f wall face=%.2f" % [min_z, WALL_FACE])
	check("stops_at_wall", z < WALL_FACE + Player.RADIUS + 0.1, "z=%.3f" % z)

	# 3. the camera arm, turned to look from the wall side, stays on the player's side of the wall
	p.yaw = PI
	p.pitch = -0.2
	await frames(20)
	var ez: float = p.camera_transform().origin.z
	check("camera_not_through_wall", ez > WALL_FACE, "eye z=%.3f" % ez)
	p.yaw = 0.0
	await frames(20)
	var ez2: float = p.camera_transform().origin.z
	check("camera_arm_open", ez2 - p.global_position.z > 2.5, "eye behind by %.2f" % (ez2 - p.global_position.z))

	# 4. jumps and lands
	Input.action_press("move_back")
	await frames(60)
	Input.action_release("move_back")
	await frames(60)
	var base := p.global_position.y
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")
	var top := base
	var air := false
	for i in 150:
		await physics_frame
		top = maxf(top, p.global_position.y)
		if not p.grounded:
			air = true
			seen["air_" + p.figure.state] = true
	check("jumps", air and top - base > 0.4, "rise=%.3f" % (top - base))
	check("jump_state", seen.has("air_jump"), str(seen.keys()))
	check("lands", p.grounded and absf(p.global_position.y - base) < 0.03, "y=%.3f base=%.3f" % [p.global_position.y, base])

	# 5. down the kerb: walk back (+Z) off it onto the floor
	Input.action_press("move_back")
	await frames(240)
	Input.action_release("move_back")
	await frames(30)
	check("steps_down", p.grounded and absf(p.global_position.y) < 0.03 and p.global_position.z > KERB_FROM, "y=%.3f z=%.2f" % [p.global_position.y, p.global_position.z])

	# 6. figure: attach points, one-shots, held states, looks, far mesh
	var f: Node3D = p.figure
	p.face_yaw = 0.0
	await frames(30)
	var pts_ok := true
	for n in ["hand_l", "hand_r", "foot_l", "foot_r", "head", "seat", "carry"]:
		if f.attach(n) == null:
			pts_ok = false
	check("attach_points", pts_ok)
	var hl: Node3D = f.attach("hand_l")
	var hr: Node3D = f.attach("hand_r")
	check("hands_sides", hl.global_position.x < p.global_position.x and hr.global_position.x > p.global_position.x and hl.global_position.y > 0.6,
		"l=%s r=%s" % [hl.global_position, hr.global_position])
	f.play("punch")
	await frames(80)
	check("punch_finishes", seen.has("done_punch") and f.state == "idle", f.state)
	f.play("enter_car")
	await frames(int(Figure.DUR.enter_car * 120.0) + 20)
	check("enter_then_sit", seen.has("done_enter_car") and f.state == "sit_drive", f.state)
	f.play("knocked_down")
	await frames(130)
	var head_y: float = (f.attach("head") as Node3D).global_position.y - p.global_position.y
	check("knocked_down_lies", head_y < 0.45, "head height=%.2f" % head_y)
	f.play("get_up")
	await frames(170)
	head_y = (f.attach("head") as Node3D).global_position.y - p.global_position.y
	check("gets_up", seen.has("done_get_up") and head_y > 1.5, "head height=%.2f state=%s" % [head_y, f.state])
	for s in ["block", "exit_car", "sit_drive", "carry", ""]:
		f.play(s)
		await frames(10)
	f.set_carry(0)
	check("states_run", true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var g: Node3D = Figure.new()
	g.configure(Figure.random_look(rng))
	world.add_child(g)
	g.position = Vector3(3, 0, 3)
	await frames(5)
	var far_ok := g.get_node_or_null("Far") != null and (g.get_node("Far") as GeometryInstance3D).visibility_range_begin > 30.0
	check("pedestrian_figure_and_far_mesh", far_ok and g.attach("head") != null)

	# 7. carry slows: two-handed speed against the free speed
	p.speed_scale = 1.0
	p.place(Vector3(0, 0.05, 8), 0.0)
	await frames(10)
	Input.action_press("move_forward")
	await frames(60)
	var free_v := Vector2(p.velocity.x, p.velocity.z).length()
	Input.action_release("move_forward")
	p.speed_scale = 0.62
	p.can_sprint = false
	await frames(30)
	Input.action_press("move_forward")
	await frames(60)
	var carry_v := Vector2(p.velocity.x, p.velocity.z).length()
	Input.action_release("move_forward")
	check("carry_slows", carry_v < free_v * 0.7 and carry_v > 1.0, "free %.2f carry %.2f" % [free_v, carry_v])

	# 8. skinned characters (2.0.0, docs/CHARACTERS.md)
	if Figure.use_skinned:
		await _skinned_checks()

	print("TEST figure_test %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)


func _mesh_named(f: Node, n: String) -> MeshInstance3D:
	var sk: Skeleton3D = f.skeleton()
	return sk.get_node_or_null(n) as MeshInstance3D if sk else null


func _skinned_checks() -> void:
	var pf: Node3D = p.figure
	var made := Figure.NEW_MODELS.has("sam_ash")         # (the new Sam is chosen, figure.gd SAM_LOOK)
	check("skinned_player_is_sam", pf.skinned and str(pf.outfit.get("model", "")) == ("sam_ash" if made else "sam") and _mesh_named(pf, "L0_hoodie" if made else "Sam_hoodie") != null,
		str(pf.outfit))
	var sk: Skeleton3D = pf.skeleton()
	check("skeleton_23_bones", sk != null and sk.get_bone_count() == (54 if made else 23), "%d bones" % (sk.get_bone_count() if sk else -1))
	var ap: AnimationPlayer = pf._ap
	var loops_ok := true
	for a in Figure.LOOPS:
		if ap.get_animation(a).loop_mode != Animation.LOOP_LINEAR:
			loops_ok = false
	check("clip_loops_set", loops_ok and ap.get_animation("punch").loop_mode == Animation.LOOP_NONE)
	# outfits: cast tops, reference looks, random looks, empty = Sam
	var cast := {"skin": "#e3b08b", "hair": "#b04a28", "hair_style": "short", "top": "#e08a1e", "legs": "#2b2b2b"}
	var ok_kit: bool = Figure.outfit_for(cast).model == "kit_coty" if Figure.NEW_MODELS.has("kit_coty") else (Figure.outfit_for(cast).parts as Array).has("hoodie")
	var ok_sam: bool = Figure.outfit_for({}).model == ("sam_ash" if made else "sam")
	var lantern := Figure.outfit_for({"top": "#c8282d", "hair_style": "long"})
	var ok_lantern: bool = str(lantern.model) == "lantern_a" if Figure.NEW_MODELS.has("lantern_a") else (lantern.parts as Array).has("tracksuit_top")
	check("cast_outfits", ok_kit and ok_sam and ok_lantern, "kit %s sam %s lantern %s" % [ok_kit, ok_sam, ok_lantern])
	var cop: Dictionary = Figure.outfit_for({"top": "#1a2230", "legs": "#141922", "shoes": "#0b0b0c", "hair": "#2a2018", "height": 1.8})
	check("police_outfit", (cop.parts as Array).has("hivis") and cop.model == "base", str(cop.parts))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lk := Figure.random_look(rng)
	check("random_outfit_deterministic", str(Figure.outfit_for(lk)) == str(Figure.outfit_for(lk.duplicate())))
	# a reference pedestrian: LOD0 / LOD1 / far ranges, tint keeps the texture, shared tinted materials
	var w: Node3D = Figure.new()
	w.configure(Figure.REF_LOOKS.older_woman)
	world.add_child(w)
	w.position = Vector3(-3, 0, 6)
	var w2: Node3D = Figure.new()
	w2.configure(Figure.REF_LOOKS.older_woman)
	world.add_child(w2)
	w2.position = Vector3(-4, 0, 6)
	await frames(10)
	var coat := _mesh_named(w, "quilted_coat")
	var coat1 := _mesh_named(w, "quilted_coat_lod1")
	var far: GeometryInstance3D = w.get_node_or_null("Far")
	check("lod_ranges", coat != null and coat1 != null and far != null and coat.visibility_range_end == Figure.LOD0_DIST
		and coat1.visibility_range_begin == Figure.LOD0_DIST and coat1.visibility_range_end == Figure.LOD_DIST
		and far.visibility_range_begin == Figure.LOD_DIST)
	check("gloves_hide_hands", _mesh_named(w, "Body_F_hands") == null and _mesh_named(w, "gloves") != null)
	var m: Material = coat.get_surface_override_material(0) if coat else null
	var want := Color.html("#2c3753")
	want = Color(want.r * 1.15, want.g * 1.15, want.b * 1.15)
	var tex_ok := m is StandardMaterial3D and (m as StandardMaterial3D).albedo_texture != null \
		and (m as StandardMaterial3D).albedo_color.is_equal_approx(want)
	check("tint_keeps_texture", tex_ok, str((m as StandardMaterial3D).albedo_color) if m is StandardMaterial3D else "no override")
	var m2: Material = _mesh_named(w2, "quilted_coat").get_surface_override_material(0)
	var trousers: Material = _mesh_named(w, "office_trousers").get_surface_override_material(0)
	check("tint_cache_by_material", m == m2 and trousers != m and (trousers as StandardMaterial3D).albedo_texture != (m as StandardMaterial3D).albedo_texture)
	# props: the shopping bag in the right hand, fingers curled; the mum pushes her pushchair
	var prop: Node3D = w.get_node_or_null("Prop")
	var hr: Node3D = w.attach("hand_r")
	check("prop_in_hand", prop != null and prop.global_position.distance_to(hr.global_position) < 0.12,
		"bag %s hand %s" % [prop.global_position if prop else Vector3.INF, hr.global_position])
	var mum: Node3D = Figure.new()
	mum.configure(Figure.REF_LOOKS.mum)
	world.add_child(mum)
	mum.position = Vector3(4, 0, 6)
	var steps := [0]
	mum.footstep.connect(func(_s: int) -> void: steps[0] += 1)
	for i in 240:
		mum.set_motion(1.2, true, 0.0)
		await physics_frame
	var push_sc: float = 1.2 / (1.23 * float(mum._k) * float(mum.build))      # (2.2: the stride is as wide as the body)
	check("pushchair_push_clip", mum._clip == "push_pushchair" and absf(mum._ap.speed_scale - push_sc) < 0.01
		and mum.find_child("Prop", true, false) != null, "%s x%.2f" % [mum._clip, mum._ap.speed_scale])
	check("footsteps_from_clip", steps[0] >= 3, "%d footsteps in 2 s" % steps[0])
	# walk speed_scale follows speed; run clip
	var hk: float = mum._k
	w.set_motion(1.5, true, 0.0)
	await frames(30)
	check("walk_speed_scale", w._clip == "walk" and absf(w._ap.speed_scale - 1.5 / (1.35 * float(w._k))) < 0.01, "%s x%.2f" % [w._clip, w._ap.speed_scale])
	w.set_motion(4.5, true, 0.0)
	await frames(30)
	check("run_clip", w._clip == "run" and absf(w._ap.speed_scale - 4.5 / (3.6 * float(w._k))) < 0.01, "%s x%.2f" % [w._clip, w._ap.speed_scale])
	# crouch overlay lowers the hips; external pose (climbing) moves the arms above the head
	w.set_motion(0.0, true, 0.0)
	await frames(60)
	var hips0: float = w.attach("seat").global_position.y
	w.crouch = true
	await frames(90)
	var hips1: float = w.attach("seat").global_position.y
	w.crouch = false
	check("crouch_lowers_hips", hips1 < hips0 - 0.15, "%.2f -> %.2f" % [hips0, hips1])
	await frames(60)
	w.set_external_pose(true)
	var c := PackedFloat32Array()
	c.resize(Figure.NCH)
	c[Figure.SH_L] = 2.9
	c[Figure.SH_R] = 2.9
	w._c = c
	w._apply(0.0)
	await frames(10)
	var hy: float = w.attach("hand_l").global_position.y
	var head_y: float = w.attach("head").global_position.y
	w.set_external_pose(false)
	w.play("")
	check("external_pose_channels", hy > head_y, "hand %.2f head %.2f" % [hy, head_y])
	# the same on a figure with no prop / crouch / carry overlay running (Sam climbing, as climb.gd drives it)
	var sam: Node3D = Figure.new()
	world.add_child(sam)
	sam.position = Vector3(6, 0, 8)
	await frames(30)
	sam.set_external_pose(true)
	sam._c = c
	sam._apply(0.0)
	await frames(10)
	var shy: float = sam.attach("hand_l").global_position.y
	var shead: float = sam.attach("head").global_position.y
	sam.set_external_pose(false)
	await frames(30)
	var shy2: float = sam.attach("hand_l").global_position.y
	check("external_pose_no_overlay", shy > shead and shy2 < shead, "hand %.2f head %.2f, after %.2f" % [shy, shead, shy2])
	sam.queue_free()
	# the crowd's far stand-in mesh
	var fk := Figure.far_key_mesh("Far_mum")
	check("far_key_mesh", fk != null and fk.get_surface_count() == 1 and Figure.far_texture("Far_mum") != null)
	# switching a figure to the capsule rig and back (pooled figures are reconfigured)
	w.configure(Figure.REF_LOOKS.teen)
	await frames(5)
	check("reconfigure_reuses_skeleton", w.skinned and _mesh_named(w, "tracksuit_top") != null and _mesh_named(w, "quilted_coat") == null)
	# dressed a piece a frame (dress_begin / dress_step, the crowd's pool): the same figure as configure() makes
	var same := true
	var most := 0
	for name in ["stocky_man", "older_woman", "mum", "worker"]:
		var whole: Node3D = Figure.new()
		whole.configure(Figure.REF_LOOKS[name])
		world.add_child(whole)
		w.dress_begin(Figure.REF_LOOKS[name])
		var n := 1
		while not w.dress_step():
			n += 1
			await process_frame
		most = maxi(most, n)
		if _describe(w) != _describe(whole):
			same = false
			print("  %s:\n    %s\n    %s" % [name, _describe(w), _describe(whole)])
		whole.queue_free()
	check("dressed_in_steps_same", same and most > 5, "%d steps at most" % most)
	# a configure() that interrupts a half-done dressing leaves nothing of either look behind
	w.dress_begin(Figure.REF_LOOKS.worker)
	w.dress_step()
	w.configure(Figure.REF_LOOKS.teen)
	var teen: Node3D = Figure.new()
	teen.configure(Figure.REF_LOOKS.teen)
	world.add_child(teen)
	check("dressing_interrupted", _describe(w) == _describe(teen) and w.dress_step())
	if _describe(w) != _describe(teen): print(_describe(w), "\n---\n", _describe(teen))
	teen.queue_free()
	print("skinned figure: k %.3f" % hk)


## Every mesh of a figure with its place, range and materials, as text (a held prop's scale follows the hand from
## the first skeleton update on, so it is left out).
func _describe(f: Node3D) -> String:
	var out := PackedStringArray()
	for mi in f.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m == f._bag:
			continue
		var mats := PackedStringArray()
		for s in m.mesh.get_surface_count():
			var ov := m.get_surface_override_material(s)
			mats.append(str(ov.get_instance_id()) if ov else "-")
		out.append("%s|%s|%s|%s|%.1f-%.1f|%s|%s" % [m.name, "figure" if m.get_parent() == f else str(m.get_parent().name), m.mesh.get_rid().get_id(), m.scale if m != f._prop else Vector3.ZERO,
			m.visibility_range_begin, m.visibility_range_end, m.visible, ",".join(mats)])
	out.sort()
	return "%.3f %.3f %s\n%s" % [f.height, f.build, f.outfit, "\n".join(out)]
