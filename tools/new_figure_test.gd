extends SceneTree
## Headless test of a NEW_MODELS character in figure.gd: bones, rest directions, clips, attach points, ragdoll, stride.
## Also: seen first at 60 m, shape keys after an own clip, night clothes, a second configure(), missing files, and (with the
## figure.gd from before given) that today's figures have not changed: every bone of every frame, old beside new.
##   godot --headless --path . --fixed-fps 60 --script res://tools/new_figure_test.gd -- old=FOLDER/figure.gd
## Every look of Sam and Kit is tested, whatever SAM_LOOK and KIT_LOOK say: also their blinking and speech, that no material of
## any character scatters light under the skin, and that their pictures are kept small on the card.
const Figure = preload("res://scripts/figure.gd")
const Ragdoll = preload("res://scripts/ragdoll.gd")
var fails := 0
func _initialize() -> void: _go()
## Shape keys that are not 0, over all meshes.
func shapes(f: Node3D) -> float:
	var m := 0.0
	for n in f._parts:
		if n is MeshInstance3D:
			for i in (n as MeshInstance3D).get_blend_shape_count(): m = maxf(m, absf((n as MeshInstance3D).get_blend_shape_value(i)))
	return m
func shown(f: Node3D) -> PackedStringArray:
	var o := PackedStringArray()
	for n in f._parts:
		if n is MeshInstance3D and n.visible: o.append(str(n.name))
	return o
func wait(n: int) -> void:
	for i in n: await process_frame
func arm(f: Node3D) -> float:          # how far the left upper arm is turned from the rest pose
	var s: Skeleton3D = f.skeleton(); var i := s.find_bone("LeftUpperArm")
	return s.get_bone_pose_rotation(i).angle_to(s.get_bone_rest(i).basis.get_rotation_quaternion())


func _more(id: String) -> void:
	var d: Dictionary = Figure.NEW_MODELS[id]
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true; cam.position = Vector3(0, 1.6, 0)
	var f: Node3D = Figure.new(); f.position = Vector3(0, 0, -60); f.configure({"model": id}); root.add_child(f)
	check(id + "_arms_down_at_once", arm(f) > 0.3, "%.2f rad from the rest pose" % arm(f))
	await wait(30); check(id + "_arms_down_at_60_m", arm(f) > 0.3, "%.2f rad" % arm(f))
	f.set_motion(1.4, true, 0.0); await wait(30)
	var s: Skeleton3D = f.skeleton(); var leg := s.find_bone("LeftUpperLeg"); var seen := {}
	for i in 60:
		await process_frame; seen[snappedf(s.get_bone_pose_rotation(leg).x, 0.001)] = true
	check(id + "_walks_at_60_m", seen.size() >= 5 and seen.size() <= 12, "%d poses in 60 frames" % seen.size())
	f.position.z = -4.0; f.set_motion(0.0, true, 0.0); await wait(30)
	var clips: PackedStringArray = f._ap.get_animation_library("own").get_animation_list(); var with := ""
	for c in clips:
		if c.ends_with("_night"): continue
		f.play_own(c); await wait(30)
		if shapes(f) > 0.5: with = c; break
	if with != "":
		f.set_motion(1.4, true, 0.0); await wait(45)
		check(id + "_shape_keys_go_back", shapes(f) == 0.0, "%.3f after %s" % [shapes(f), with])
		f.set_motion(0.0, true, 0.0); await wait(30); check(id + "_own_clip_does_not_come_back", f._clip == "idle", f._clip)
		f.configure({"model": id}); f.play_own(with); await wait(30); check(id + "_shape_keys_after_second_configure", shapes(f) > 0.5, "%.3f" % shapes(f))
		f.freeze_pose(true); check(id + "_shape_keys_go_back_when_frozen", shapes(f) == 0.0); f.freeze_pose(false)
	var lk := {"model": id, "height": 1.5, "build": 1.3}; lk.make_read_only()
	f.configure(lk); check(id + "_made_to_size", absf(f._model.scale.x - 1.0) < 0.001 and absf(f._model.scale.y - 1.0) < 0.001, str(f._model.scale))
	var day := shown(f); f.wear_night(true); var night := shown(f)
	check(id + "_night_clothes", not lk.has("night") and ((day != night) == (not d.get("day", []).is_empty() or not d.get("night", []).is_empty())), "%d meshes by day, %d by night" % [day.size(), night.size()])
	f.wear_night(false); check(id + "_day_again", shown(f) == day)
	f.queue_free(); cam.queue_free(); await process_frame


## A character whose files are not there is today's person.
func _missing() -> void:
	var keep: Dictionary = Figure.NEW_MODELS.duplicate()
	for p in [["sam_ash", {}, "sam"], ["sam_ash", {"model": "sam_ash"}, "sam"], ["kit_coty", {"model": "kit_coty", "cast": "kit"}, "base"], ["kit_coty", {"model": "kit_coty"}, "base"]]:
		if keep.has(p[0]): continue
		Figure.NEW_MODELS[p[0]] = {"file": "res://not_there.glb", "mats": "", "height": 1.7, "stride": 1.0, "near": 9.0, "mid": 28.0}
		var f: Node3D = Figure.new(); f.configure(p[1]); root.add_child(f)
		check("missing_%s_is_todays" % p[0], f.outfit.model == p[2] and f.skeleton() != null and f._parts.size() > 5, "%s with %d parts" % [f.outfit.model, f._parts.size()])
		f.queue_free(); Figure.NEW_MODELS.erase(p[0]); Figure._new_lib.erase(p[0])


## Today's figures: the figure.gd from before beside the one of now, the same looks and movements, every bone in every frame.
func _as_before(file: String) -> void:
	var Old := GDScript.new(); Old.source_code = FileAccess.get_file_as_string(file)
	if Old.source_code == "" or Old.reload() != OK:
		check("old_figure_loads", false, file); return
	var looks := {"sam": {"model": "sam"}, "kit": {"model": "base", "cast": "kit", "height": 1.72, "build": 1.05, "hair_style": "short"}}
	if not Figure.NEW_MODELS.has("sam_ash"): looks["empty"] = {}
	for n in Figure.REF_LOOKS: looks[n] = Figure.REF_LOOKS[n]
	for n in looks:
		var a: Node3D = Old.new(); var b: Node3D = Figure.new(); var worst := 0.0; var where := ""
		for f in [a, b]: f.configure((looks[n] as Dictionary).duplicate(true)); root.add_child(f)
		var parts := func(f: Node3D) -> Array: return f._parts.map(func(m): return [str(m.name), m.visibility_range_begin, m.visibility_range_end, m.visible])
		var pa: Array = parts.call(a); var pb: Array = parts.call(b); var first := "%d and %d parts" % [pa.size(), pb.size()]
		for i in mini(pa.size(), pb.size()):
			if pa[i] != pb[i]: first = "%s against %s" % [pa[i], pb[i]]; break
		check("as_before_%s_parts" % n, pa == pb, first)
		check("as_before_%s_size" % n, a._model.scale == b._model.scale and a.hip_height() == b.hip_height(), "scale %s %s hips %.17f %.17f" % [a._model.scale, b._model.scale, a.hip_height(), b.hip_height()])
		var made := func(m) -> Array:
			var r := [m.transform, m.mesh.get_aabb() if m.mesh else AABB(), m.mesh.get_surface_count() if m.mesh else 0]
			for k in r[2]:
				var t: Material = m.get_active_material(k)
				r.append([t.get_class(), t.get("albedo_color"), t.get("roughness"), t.get("albedo_texture"), t.shader.code.hash() if t is ShaderMaterial and t.shader else 0] if t else [])
			return r
		first = ""
		for i in mini(pa.size(), pb.size()):
			var u: Array = made.call(a._parts[i]); var w: Array = made.call(b._parts[i])
			if u != w and first == "": first = "%s: %s against %s" % [pa[i][0], u, w]
		check("as_before_%s_mesh_material_place" % n, first == "", first)
		for st in ["idle", "walk", "crouch", "run", "jump", "fall", "enter_car", "exit_car", "sit_drive", "passenger", "punch", "block", "knocked_down", "get_up", "carry", "torch"]:
			for f in [a, b]:
				f.play(""); f.crouch = st == "crouch"; f.passenger_pose = st == "passenger"; f.hold_l = st == "torch"; f.set_carry(2 if st == "carry" else 0)
				f.set_motion({"walk": 1.4, "crouch": 0.9, "run": 5.0, "torch": 1.2}.get(st, 0.0), not st in ["jump", "fall"], {"jump": 3.0, "fall": -3.0}.get(st, 0.0))
				if st in ["enter_car", "exit_car", "sit_drive", "punch", "block", "knocked_down", "get_up"]: f.play(st)
				if st == "passenger": f.play("sit_drive")
			for i in 40:
				await process_frame
				var x: Skeleton3D = a.skeleton(); var y: Skeleton3D = b.skeleton()
				for k in x.get_bone_count():
					var p := x.get_bone_global_pose(k); var q := y.get_bone_global_pose(k); var e := p.origin.distance_to(q.origin) + p.basis.x.distance_to(q.basis.x) + p.basis.y.distance_to(q.basis.y)
					if e > worst: worst = e; where = "%s %s" % [st, x.get_bone_name(k)]
				for k in a._attach:
					var e: float = a._attach[k].global_position.distance_to(b._attach[k].global_position)
					if e > worst: worst = e; where = "%s attach %s" % [st, k]
		check("as_before_%s_bones" % n, worst < 0.0001, "worst %.6f %s" % [worst, where])
		a.queue_free(); b.queue_free(); await process_frame


func check(n: String, ok: bool, d := "") -> void:
	print("TEST %s %s %s" % [n, "PASS" if ok else "FAIL", d]); fails += 0 if ok else 1
## Blinking and speech: only the lids and the jaw, only while it should, also while walking.
func _faces(id: String) -> void:
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true; cam.position = Vector3(0, 1.6, 0)
	var f: Node3D = Figure.new(); f.position = Vector3(0, 0, -4); f.configure({"model": id}); root.add_child(f)
	var head: MeshInstance3D = f.skeleton().get_node("L0_head")
	var now := [head]
	var at := func(n: String) -> float: return now[0].get_blend_shape_value(now[0].find_blend_shape_by_name(n))
	for how in ["standing", "walking", "own"]:
		f.set_motion(1.4 if how == "walking" else 0.0, true, 0.0); await wait(30)
		if how == "own": f.play_own("idle")
		var most := {"blink_l": 0.0, "jaw_open": 0.0}; var shut := 0; var other := 0.0
		for i in 720:
			await process_frame
			for n in most: most[n] = maxf(most[n], at.call(n))
			shut += int(at.call("blink_l") > 0.0)
			for n in ["smile", "brow_down", "brow_up", "unimpressed"]: other = maxf(other, at.call(n))
		check("%s_blinks_%s" % [id, how], most.blink_l > 0.9 and shut < 100 and other == 0.0 and most.jaw_open == 0.0, "%d of 720 frames with the lids moving, mouth %.2f" % [shut, most.jaw_open])
	f.play_own(""); f.talk(2.0); var open := 0.0; var turns := 0; var was := 0.0; var up := true
	for i in 110:
		await process_frame; var j: float = at.call("jaw_open"); open = maxf(open, j)
		if (j > was) != up: up = not up; turns += 1
		was = j
	check(id + "_speaks", open > 0.25 and open < 0.6 and turns > 8, "jaw %.2f, %d turns" % [open, turns])
	await wait(60); check(id + "_mouth_shuts", at.call("jaw_open") == 0.0)
	f.talk(5.0); await wait(20); f.freeze_pose(true); check(id + "_face_still_when_frozen", shapes(f) == 0.0, str(shapes(f)))
	f.queue_free()
	# a climb (climb.gd: set_external_pose) or a freeze that starts in a blink or a word, by a figure that never played an own clip
	for how in ["set_external_pose", "freeze_pose"]:
		f = Figure.new(); f.position = Vector3(0, 0, -4); f.configure({"model": id}); root.add_child(f); now[0] = f.skeleton().get_node("L0_head")
		f.set_motion(0.0, true, 0.0); f.talk(9.0); await wait(20); f._blink = 0.0; var before := 0.0
		for i in 60:
			await process_frame
			before = minf(at.call("blink_l"), at.call("jaw_open"))
			if before > 0.1: break
		f.call(how, true); await wait(5)
		check("%s_face_still_%s" % [id, how], before > 0.1 and shapes(f) == 0.0, "%.2f before, %.2f after" % [before, shapes(f)])
		f.call(how, false); f.talk(0.0); await wait(300); check("%s_face_back_%s" % [id, how], f.is_processing() and at.call("jaw_open") == 0.0)
		f.queue_free()
	cam.queue_free(); await process_frame


func _materials(id: String) -> void:
	var bad := ""; var kinds := {}; var big := 0; var bytes := 0; var seen := {}
	for e in Figure._new_lib[id].meshes:
		var all: Array = (e[4] as Array).duplicate()
		for i in (e[1] as Mesh).get_surface_count(): all.append((e[1] as Mesh).surface_get_material(i))
		while not all.is_empty():
			var m: Material = all.pop_back()
			if m == null: continue
			if m.next_pass != null: all.append(m.next_pass)
			kinds[m.resource_name if m.resource_name != "" else "cards"] = true
			var code := RenderingServer.shader_get_code(m.shader.get_rid()) if m is ShaderMaterial else ""
			if (m is BaseMaterial3D and m.subsurf_scatter_enabled) or code.contains("SSS_") or code.contains("SUBSURFACE"): bad += m.resource_name + " of " + str(e[0]) + " "
			for x in (m.get_property_list()):
				var v = m.get(x.name) if x.type == TYPE_OBJECT else null
				if v is Texture2D and not seen.has(v): seen[v] = true
			if m is ShaderMaterial and m.get_shader_parameter("strands") != null: seen[m.get_shader_parameter("strands")] = true
	check(id + "_no_scattering", bad == "" and kinds.size() > 3, bad if bad != "" else str(kinds.keys()))
	if not Figure.NEW_MODELS[id].get("face", false): return
	for x: Texture2D in seen:
		var im := x.get_image(); bytes += im.get_data_size()
		if not im.is_compressed(): big += 1
	check(id + "_pictures_small_on_the_card", big == 0 and bytes < 26 * 1048576 and seen.size() > 10, "%d pictures, %.1f MB, %d not compressed" % [seen.size(), bytes / 1048576.0, big])


## The switch: what an empty look and the cast's Kit are with each choice.
func _choice() -> void:
	var sam := OS.get_environment("MEDWAY_SAM") if OS.has_environment("MEDWAY_SAM") else Figure.SAM_LOOK
	var kit := OS.get_environment("MEDWAY_KIT") if OS.has_environment("MEDWAY_KIT") else Figure.KIT_LOOK
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/cast.json")).cast
	check("sam_as_chosen", Figure.outfit_for({}).model == ("sam_ash" if sam in ["a", "b"] else "sam") and (not sam in ["a", "b"] or Figure.NEW_MODELS.sam_ash.file == "res://chars/sam_%s.glb" % sam), sam)
	check("sam_of_the_cast_as_chosen", Figure.outfit_for(cast.sam.look).model == Figure.outfit_for({}).model)
	check("kit_as_chosen", Figure.outfit_for(cast.kit.look).model == ("kit_coty" if kit == "new" else "base"), kit)
	check("havisham_as_chosen", Figure.outfit_for(cast.havisham.look).model == ("havisham" if Figure.HAVISHAM_LOOK == "new" else "base"), Figure.HAVISHAM_LOOK)
	for id in cast:
		if not id in ["sam", "kit", "havisham"] and cast[id].has("look"): check("others_as_before_" + id, Figure.outfit_for(cast[id].look).model == (Figure.CAST_MODELS[id] if Figure.NEW_MODELS.has(Figure.CAST_MODELS.get(id, "")) else "base"))


func _go() -> void:
	await process_frame
	_choice()
	for q in OS.get_cmdline_user_args():
		if q.begins_with("old="): await _as_before(q.substr(4))
	var a: Node3D = Figure.new(); a.configure({"model": "sam"}); root.add_child(a)
	Figure.NEW_MODELS.erase("sam_ash"); Figure.NEW_MODELS.erase("kit_coty")
	Figure._new_lib.erase("sam_ash"); Figure._new_lib.erase("kit_coty"); _missing()
	for k in Figure.NEW_SAM: Figure.NEW_MODELS["sam_" + k] = Figure.NEW_SAM[k]
	for k in Figure.NEW_KIT: Figure.NEW_MODELS["kit_" + k] = Figure.NEW_KIT[k]
	for id in Figure.NEW_MODELS:
		var f: Node3D = Figure.new(); f.configure({"model": id}); root.add_child(f)
		check(id + "_loads", f.outfit.model == id and f.skinned)
		var s: Skeleton3D = f.skeleton(); var o: Skeleton3D = a.skeleton(); var miss := ""; var worst := 0.0
		for i in o.get_bone_count():
			var j := s.find_bone(o.get_bone_name(i))
			if j < 0: miss += o.get_bone_name(i) + " "
			else: worst = maxf(worst, s.get_bone_global_rest(j).basis.get_rotation_quaternion().angle_to(o.get_bone_global_rest(i).basis.get_rotation_quaternion()))
		check(id + "_bones", miss == "" and s.get_bone_name(0) == "Hips", miss); check(id + "_rest_directions", worst < 0.01, "%.4f rad" % worst)
		var ap: AnimationPlayer = f._ap; miss = ""
		for c in ["idle", "walk", "run", "sit", "car_get_in", "car_get_out", "punch", "fall", "get_up", "jump", "block", "carry_heavy", "push_pushchair"]:
			if not ap.has_animation(c) or absf(ap.get_animation(c).length - (a._ap as AnimationPlayer).get_animation(c).length) > 0.04: miss += c + " "
		check(id + "_clips", miss == "", miss)
		for st in ["punch", "enter_car", "exit_car", "knocked_down", "get_up", "block", "sit_drive"]:
			f.play(st); a.play(st)
			for i in 20: await process_frame
			check("%s_%s_same_state" % [id, st], f.state == a.state and f._clip == a._clip, "%s %s" % [f.state, f._clip])
		for i in 60: await process_frame
		var hf: Vector3 = (f.attach("hand_r") as Node3D).global_position - (f.attach("seat") as Node3D).global_position
		var ha: Vector3 = (a.attach("hand_r") as Node3D).global_position - (a.attach("seat") as Node3D).global_position
		check(id + "_hand_on_the_wheel", hf.distance_to(ha) < 0.03, "%.3f m from today's" % hf.distance_to(ha))
		f.play(""); f.set_motion(1.4, true, 0.0)
		for i in 60: await process_frame
		var lo := 9.0; var toe := s.find_bone("LeftToes"); var v := []; var last := INF
		for i in 120:
			await process_frame
			var t := s.global_transform * s.get_bone_global_pose(toe).origin; lo = minf(lo, t.y)
			if last != INF: v.append([t.y, (t.z - last) * 60.0])
			last = t.z
		v = v.filter(func(e: Array) -> bool: return e[0] < maxf(0.036, lo + 0.010)).map(func(e: Array) -> float: return e[1])      # (thick soles: the toe joint stays higher)
		v.sort(); check(id + "_planted_foot_goes_with_the_ground", v.size() > 10 and absf(v[v.size() / 2] - 1.4) < 0.12, "%.2f m/s at 1.4" % (v[v.size() / 2] if v.size() else 0.0))
		var own := "arms_folded" if f._ap.has_animation("own/arms_folded") else "idle"
		f.play_own(own)
		f.set_motion(0.0, true, 0.0)
		for i in 10: await process_frame
		check(id + "_own_clip", f._clip == "own/" + own, f._clip)
		f.set_motion(1.4, true, 0.0); await process_frame; await process_frame
		check(id + "_walks_out_of_it", f._clip == "walk", f._clip)
		var rd: Node3D = Ragdoll.new(); root.add_child(rd); rd.setup(null)
		rd.spawn(Transform3D(Basis(), Vector3(5, 0, 0)), {"model": id}, Vector3(0, 1, -3), Vector3.INF, 1.0, true, f)
		for i in 20: await physics_frame
		var rs: Skeleton3D = rd._rigs[0].fig.skeleton(); var bad := 0
		for i in rs.get_bone_count():
			if not rs.get_bone_global_pose(i).is_finite(): bad += 1
		var arm: float = rs.get_bone_global_pose(rs.find_bone("LeftUpperArm")).origin.distance_to(rs.get_bone_global_pose(rs.find_bone("Chest")).origin)
		check(id + "_ragdoll", bad == 0 and arm < 0.5, "shoulder %.2f m from the chest" % arm)
		var limb := 0.0
		for p in [["LeftUpperArm", "LeftLowerArm"], ["RightUpperArm", "RightLowerArm"], ["LeftUpperLeg", "LeftLowerLeg"], ["RightUpperLeg", "RightLowerLeg"]]:
			var x := rs.find_bone(p[0]); var y := rs.find_bone(p[1])
			limb = maxf(limb, absf(rs.get_bone_global_pose(x).origin.distance_to(rs.get_bone_global_pose(y).origin) - rs.get_bone_global_rest(x).origin.distance_to(rs.get_bone_global_rest(y).origin)))
		check(id + "_ragdoll_limbs_keep_their_length", limb < 0.08, "%.3f m off" % limb)
		rd.queue_free(); f.queue_free(); await process_frame
		await _more(id)
		_materials(id)
		if Figure.NEW_MODELS[id].get("face", false): await _faces(id)
	print("TEST new_figure_test %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails]); quit(fails)
