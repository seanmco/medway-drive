extends SceneTree
## Headless test of Havisham and the men in long cream coats (scripts/figure.gd NEW_MODELS, scripts/crews.gd): five men together
## are not all alike, the cast's Havisham wears her model, no material scatters light under the skin, the sizes stay small, and
## the skirt of the coat keeps to the legs (its hem never far from a lower leg) while they walk, run, sit and fight.
##   godot --headless --path . --fixed-fps 60 --script res://tools/hav_test.gd
const Figure = preload("res://scripts/figure.gd")
const Crews = preload("res://scripts/crews.gd")
const MEN := ["havisham_man_a", "havisham_man_b", "havisham_man_c"]
var fails := 0


func _initialize() -> void: _go()


func check(n: String, ok: bool, d := "") -> void:
	print("TEST %s %s %s" % [n, "PASS" if ok else "FAIL", d])
	fails += 0 if ok else 1


func _go() -> void:
	await process_frame
	var crews: Node = Crews.new()
	var seen := {}
	var worn := true
	for i in 5:
		crews._next = i + 1
		var lk: Dictionary = crews._look_for("havisham", "")
		seen[lk.get("model", "")] = int(seen.get(lk.get("model", ""), 0)) + 1
		worn = worn and Figure.outfit_for(lk).model == lk.model
	check("five_men_three_faces", seen.size() == 3 and seen.keys().all(func(k): return k in MEN) and worn, str(seen))
	check("other_crews_as_before", not crews._look_for("brice", "").has("model") and not crews._look_for("lantern_boys", "").has("model"))
	crews.free()
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/cast.json"))
	var all: Dictionary = cast.get("cast", cast)
	var look: Dictionary = (all.havisham.look as Dictionary).duplicate()
	look["cast"] = "havisham"
	check("cast_havisham_is_new", Figure.outfit_for(look).model == "havisham", str(Figure.outfit_for(look).model))
	for id in MEN + ["havisham"]:
		if not Figure.load_new([id]):
			check(id + "_loads", false)
			continue
		var tris := [0, 0, 0]
		var bad := ""
		for e in Figure._new_lib[id].meshes:
			var m: Mesh = e[1]
			for s in m.get_surface_count():
				tris[e[3]] += m.surface_get_array_index_len(s) / 3
				for t in [m.surface_get_material(s), (e[4] as Array)[s]]:
					while t != null:
						if (t is BaseMaterial3D and t.subsurf_scatter_enabled) or (t is ShaderMaterial and (t.shader.code.contains("SSS_") or t.shader.code.contains("SUBSURFACE"))):
							bad += str(e[0]) + " "
						t = t.next_pass
		check(id + "_no_scattering", bad == "", bad)
		var most := [20500, 4000, 700] if id == "havisham" else [7900, 1500, 310]
		check(id + "_triangles", tris[0] <= most[0] and tris[1] <= most[1] and tris[2] <= most[2] and tris.min() > 0, str(tris))
		var f: Node3D = Figure.new()
		f.configure({"model": id})
		root.add_child(f)
		for st in ["walk", "run", "sit_drive", "punch", "block", "get_up"]:
			f.play("")
			f.set_motion({"walk": 1.4, "run": 5.0}.get(st, 0.0), true, 0.0)
			if not st in ["walk", "run"]:
				f.play(st)
			var far := 0.0
			for i in 40:
				await process_frame
				if i % 4 == 0:
					far = maxf(far, _hem(f, id))
			check("%s_coat_%s" % [id, st], far > 0.0 and far < 0.40, "hem at most %.2f m from the nearest leg" % far)
		f.queue_free()
		await process_frame
	print("TEST hav_test %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(fails)


## The greatest distance of a point of the coat below the hips from the nearest leg bone, in the pose of now.
func _hem(f: Node3D, id: String) -> float:
	var sk: Skeleton3D = f.skeleton()
	var legs := []
	for n in [["LeftUpperLeg", "LeftLowerLeg"], ["LeftLowerLeg", "LeftFoot"], ["RightUpperLeg", "RightLowerLeg"], ["RightLowerLeg", "RightFoot"]]:
		legs.append([sk.get_bone_global_pose(sk.find_bone(n[0])).origin, sk.get_bone_global_pose(sk.find_bone(n[1])).origin])
	for e in Figure._new_lib[id].meshes:
		if e[0] != "L0_coat":
			continue
		var skin: Skin = e[2]
		var pose := []
		for b in skin.get_bind_count():
			var i := sk.find_bone(skin.get_bind_name(b)) if skin.get_bind_name(b) != &"" else skin.get_bind_bone(b)
			pose.append(sk.get_bone_global_pose(i) * skin.get_bind_pose(b))
		var a: Array = (e[1] as Mesh).surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bn: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var per := bn.size() / v.size()
		var hip := sk.get_bone_global_rest(sk.find_bone("LeftUpperLeg")).origin.y
		var far := 0.0
		for k in v.size():
			if v[k].y > hip - 0.25:
				continue
			var p := Vector3.ZERO
			for q in per:
				p += (pose[bn[k * per + q]] * v[k]) * w[k * per + q]
			var d := INF
			for l in legs:
				d = minf(d, p.distance_to(Geometry3D.get_closest_point_to_segment(p, l[0], l[1])))
			far = maxf(far, d)
		return far
	return 0.0
