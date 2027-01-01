extends SceneTree
## Petal Pete and his bicycle: files, clips, riding, standing beside him, and the director's cast.
##   godot --headless --path . --fixed-fps 60 --script res://tools/pete_test.gd
const Figure = preload("res://scripts/figure.gd")
const Director = preload("res://scripts/director.gd")
var fails := 0


func _initialize() -> void:
	_go()


func check(n: String, ok: bool, d := "") -> void:
	print("TEST %s %s %s" % [n, "PASS" if ok else "FAIL", d])
	fails += 0 if ok else 1


func wait(n: int) -> void:
	for i in n:
		await process_frame


func bone(f: Node3D, b: String) -> Vector3:
	var s: Skeleton3D = f.skeleton()
	return s.global_transform * s.get_bone_global_pose(s.find_bone(b)).origin


func sit(f: Node3D) -> float:
	var m: MeshInstance3D = f.skeleton().get_node("L0_dress")
	return m.get_blend_shape_value(m.find_blend_shape_by_name("sit"))


func _go() -> void:
	await process_frame
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.position = Vector3(0, 1.6, 5)
	var f: Node3D = Figure.new()
	f.configure({"cast": "pete", "height": 1.79})
	root.add_child(f)
	await wait(10)
	check("pete_is_the_new_figure", f.outfit.model == "petal_pete", str(f.outfit.model))
	if f.outfit.model != "petal_pete":
		quit(1)
		return
	var tri := {}
	var tex := {}
	for m: MeshInstance3D in f._parts.filter(func(x): return x is MeshInstance3D):
		var l := str(m.name).left(2)
		for i in m.mesh.get_surface_count():
			tri[l] = tri.get(l, 0) + (m.mesh as ArrayMesh).surface_get_array_index_len(i) / 3
			var all: Array = [m.get_active_material(i)]
			while not all.is_empty():
				var t: Material = all.pop_back()
				if t == null:
					continue
				if t.next_pass != null:
					all.append(t.next_pass)
				for p in t.get_property_list():
					var v = t.get(p.name) if p.type == TYPE_OBJECT else null
					if v is Texture2D:
						tex[v] = true
				if t is ShaderMaterial:
					for u in ["strands", "albedo", "bumps", "rough"]:
						if t.get_shader_parameter(u) is Texture2D:
							tex[t.get_shader_parameter(u)] = true
	var by := 0
	var loose := 0
	for t: Texture2D in tex:
		var im := t.get_image()
		by += im.get_data_size()
		loose += 0 if im.is_compressed() else 1
	check("pete_triangles", tri.L0 < 17000 and tri.L1 < 2700 and tri.L2 < 600, str(tri))
	check("pete_pictures", loose == 0 and by < 12 * 1048576, "%d pictures, %.2f MB on the card, %d not compressed" % [tex.size(), by / 1048576.0, loose])
	var h := bone(f, "Head").y
	check("pete_stands", h > 1.45 and h < 1.70 and bone(f, "LeftFoot").y < 0.15, "head bone %.2f" % h)
	for c in ["idle", "ride", "ride_wave"]:
		check("pete_clip_" + c, f._ap.has_animation("own/" + c))

	# beside him
	var B = load("res://chars/pete_bike.gd")
	var b: Node3D = B.new()
	var slope := func(x: float, z: float) -> float: return 0.1 * z
	b.stand_by(f, slope)
	await wait(5)
	var tw := {}
	for m: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		tw[str(m.name).left(2)] = tw.get(str(m.name).left(2), 0) + (m.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
	check("bike_triangles", tw.L0 < 9000 and tw.L1 < 2300, str(tw))
	var off := 0.0
	for w in ["wheel_f", "wheel_r"]:
		var a: Vector3 = b._n[w].global_position
		off = maxf(off, absf(a.y - 0.335 - slope.call(a.x, a.z)))
	check("bike_wheels_on_a_slope", off < 0.02, "%.3f m" % off)
	f.set_motion(1.4, true, 0.0)
	await wait(40)
	f.set_motion(0.0, true, 0.0)
	await wait(20)
	check("bike_goes_with_him", b.get_parent() == f)

	# riding: along a curve at 4 m/s
	b.mount(f)
	var x := 0.0
	var yaw := 0.0
	var far := {"foot": 0.0, "hand": 0.0}
	var near := {"foot": 9.0, "hand": 9.0}
	var roll := 0.0
	var was := 0.0
	var turns := 0.0
	var cw := 0.0
	for i in 300:
		yaw += 0.3 / 60.0
		b.rotation.y = yaw
		b.global_position -= b.global_basis.z * 4.0 / 60.0
		await process_frame
		turns += fposmod(b._n.crank.rotation.x - cw, TAU)
		cw = b._n.crank.rotation.x
		if i < 60:
			continue
		for s in [["Left", "pedal_l", 0.275], ["Right", "pedal_r", -0.275]]:
			var p: Vector3 = b._n[s[1]].global_position
			var d := bone(f, s[0] + "Toes").distance_to(p)
			far.foot = maxf(far.foot, d)
			near.foot = minf(near.foot, d)
			d = bone(f, s[0] + "Middle1").distance_to(b._body.global_transform * Vector3(s[2], 1.045, 0.155))
			far.hand = maxf(far.hand, d)
			near.hand = minf(near.hand, d)
	check("ride_clip_runs", f._ap.current_animation == "own/ride" and sit(f) == 1.0, "%s, skirt %.1f" % [f._ap.current_animation, sit(f)])
	check("ride_feet_on_pedals", far.foot < 0.09 and far.foot - near.foot < 0.03, "toe joint %.3f to %.3f m from the pedal" % [near.foot, far.foot])
	check("ride_hands_on_grips", far.hand < 0.12 and far.hand - near.hand < 0.05, "%.3f to %.3f m" % [near.hand, far.hand])
	check("ride_pedals_in_step", absf(turns / TAU - 20.0 / 3.4) < 1.0, "%.1f turns on 20 m" % (turns / TAU))
	check("ride_steers_left", b.steer > 0.04 and b.steer < 0.2, "%.3f rad" % b.steer)
	b.wave(true)
	for i in 60:
		b.global_position -= b.global_basis.z * 4.0 / 60.0
		await process_frame
	check("ride_waves", f._ap.current_animation == "own/ride_wave" and bone(f, "RightHand").y > bone(f, "RightShoulder").y, "%.2f" % bone(f, "RightHand").y)
	b.wave(false)
	await wait(60)
	cw = b._n.crank.rotation.x
	await wait(20)
	check("ride_stops_pedalling", absf(b._n.crank.rotation.x - cw) < 0.01)
	b.dismount()
	await wait(40)
	check("off_again", b.get_parent() == f and sit(f) == 0.0 and f._clip == "idle" and f.get_parent() == root, "%s %.1f" % [f._clip, sit(f)])
	f.queue_free()
	await wait(3)

	# the director's cast
	var g := Node3D.new()
	root.add_child(g)
	var d: Node = Director.new()
	g.add_child(d)
	d.set_process(false)
	d.setup(g, false)
	var p: Node3D = d.spawn_cast("pete", Transform3D(Basis(Vector3.UP, 1.0), Vector3(3, 0, 3)))
	await wait(5)
	var bikes: Array = p.get_children().filter(func(c): return c.get_script() == B)
	check("cast_pete_has_his_bicycle", bikes.size() == 1 and p.outfit.model == "petal_pete")
	var k: Node3D = d.spawn_cast("mags", Transform3D(Basis(), Vector3(6, 0, 3)))
	check("cast_others_have_none", k.get_children().all(func(c): return c.get_script() != B))
	d.despawn_cast("pete")
	await wait(3)
	check("cast_bicycle_goes_with_him", bikes.is_empty() or not is_instance_valid(bikes[0]))
	print("pete_test: %s" % ("ALL PASS" if fails == 0 else "%d FAIL" % fails))
	quit(mini(fails, 1))
