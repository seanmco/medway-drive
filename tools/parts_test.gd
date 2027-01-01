extends SceneTree
## Headless test of the smaller story parts (figure.gd NEW_PARTS): who gets which model, reading and letting go, clips, faces, materials.
##   MEDWAY_PARTS=new godot --headless --path . --fixed-fps 60 --script res://tools/parts_test.gd        (and once with old)
const Figure = preload("res://scripts/figure.gd")
const CLIPS := ["walk", "run", "sit", "punch", "block", "car_get_in", "car_get_out", "fall", "get_up", "jump", "carry_heavy"]
const IDS := ["lantern_boys", "brook_end", "len", "spanner", "col", "doreen", "ravi"]
const Missions = preload("res://scripts/missions.gd")
var fails := 0


## The model names of a cast id.
func kinds(id: String) -> Array:
	return Figure.CREW_MODELS.get(id, [Figure.CAST_MODELS[id]])


func asked(kind: String) -> bool:
	return ResourceLoader.load_threaded_get_status(Figure.NEW_PARTS[kind].file) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE


func held(kind: String) -> bool:
	return Figure._new_lib.has(kind) or ResourceLoader.has_cached(Figure.NEW_PARTS[kind].file)


func _initialize() -> void:
	_go()


func check(n: String, ok: bool, d := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + d if d != "" else ""))
	if not ok:
		fails += 1


func _cast() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/story/cast.json")).cast


func _go() -> void:
	await process_frame
	var cast := _cast()
	var on := Figure.NEW_MODELS.has("lantern_a")
	print("parts: ", "new" if on else "old")
	Figure.request_new()          # what the loading screen reads
	for kind in Figure.NEW_PARTS:
		check(kind + "_not_read_at_the_start", not asked(kind) and not held(kind))
	if not on:
		for id in IDS:
			check(id + "_old_look", Figure.outfit_for(cast[id].look).model == "base")
		Figure.request_cast(IDS)
		check("old_reads_nothing", Figure.NEW_PARTS.keys().all(func(k: String) -> bool: return not asked(k) and not held(k)))
		_end()
		return
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 1.6, 0)
	cam.current = true
	for id in IDS:
		Figure.request_cast([id])
		check(id + "_asked_for", kinds(id).all(asked))
		var seen := {}
		for n in 3:
			var want := str(kinds(id)[n % kinds(id).size()])
			if seen.has(want):
				continue
			seen[want] = true
			var look: Dictionary = (cast[id].look as Dictionary).duplicate()
			if n > 0:
				look["model"] = want
			var f: Node3D = Figure.new()
			f.configure(look)
			f.position = Vector3(0, 0, -3)
			root.add_child(f)
			check(want + "_is_worn", f.outfit.model == want and f.skeleton() != null and f.skeleton().get_bone_count() == 54, str(f.outfit.model))
			var ap: AnimationPlayer = f._ap
			check(want + "_has_all_movements", CLIPS.all(func(c: String) -> bool: return ap.has_animation(c)))
			var tri := [0, 0, 0]
			var big := ""
			for p in f._parts:
				if not p is MeshInstance3D or not str(p.name).left(3) in ["L0_", "L1_", "L2_"]:
					continue
				for s in p.mesh.get_surface_count():
					tri[int(str(p.name).substr(1, 1))] += p.mesh.surface_get_array_index_len(s) / 3
					var m: Material = p.get_surface_override_material(s)
					if m is BaseMaterial3D and m.subsurf_scatter_enabled:
						big += " scatter:" + str(p.name)
					if m is ShaderMaterial and "SSS_" in m.shader.code:
						big += " scatter:" + str(p.name)
					var src: BaseMaterial3D = p.mesh.surface_get_material(s)
					for t in [src.albedo_texture, src.normal_texture, src.roughness_texture]:
						if t != null and not t is CompressedTexture2D and not t is PortableCompressedTexture2D:
							big += " picture_not_compressed:" + str(p.name)
			check(want + "_light_enough", tri[0] <= 17000 and tri[1] <= 3000 and tri[2] <= 640, str(tri))
			check(want + "_materials", big == "", big)
			for c in [1.4, 4.5, 0.0]:
				f.set_motion(c, true, 0.0)
				for i in 20:
					await process_frame
			check(want + "_stands_right", absf(f.height - float(Figure.NEW_PARTS[want].height)) < 0.001)
			if f.has_method("talk"):
				f.talk(1.0)
				var open := 0.0
				for i in 40:
					await process_frame
					for k in f._face_keys:
						open = maxf(open, (k[0] as MeshInstance3D).get_blend_shape_value(k[3]))
				check(want + "_mouth_moves", open > 0.05, "%.2f" % open)
			Figure.drop_stage()
			check(want + "_stays_while_worn", held(want))
			root.remove_child(f)
			f.free()
		check(id + "_different_people", seen.size() == (3 if id in ["lantern_boys", "brook_end"] else 1), str(seen.keys()))
		Figure.drop_stage()
		for i in 3:
			await process_frame
		check(id + "_leaves_memory", not kinds(id).any(held))
		check(id + "_materials_leave", not load("res://chars/char_mats.gd")._mats.keys().any(func(m: String) -> bool: return kinds(id).any(func(k: String) -> bool: return m.begins_with(Figure.NEW_PARTS[k].stage + "_"))))
	# nobody called stage(): the model is read at once
	var late: Node3D = Figure.new()
	late.configure(cast.len.look)
	check("unasked_is_read_at_once", late.outfit.model == "len")
	late.free()
	Figure.drop_stage()
	# somebody of the other set on stage at the same time: each leaves by himself
	var boz: Node3D = Figure.new(); boz.configure(cast.boz.look); root.add_child(boz)
	var col: Node3D = Figure.new(); col.configure(cast.col.look); root.add_child(col)
	root.remove_child(col); col.free(); Figure.drop_stage()
	check("boz_stays_when_col_goes", boz.outfit.model == "boz_guide" and Figure._new_lib.has("boz_guide") and not Figure._new_lib.has("col"))
	boz.free(); Figure.drop_stage()
	# only those who are put in the world, not those who speak
	var m: Node = Missions.new()
	m.scenes = {"x": {"cues": [{"do": "say", "who": "brice"}, {"do": "place", "actor": "len"}]}}
	var ids: Array = m._people_of({"steps": [{"type": "scene", "id": "x"}, {"type": "spawn_crew", "crew": "brook_end", "members": ["col"]}, {"type": "phone_call", "from": "ravi"}]})
	check("only_who_is_seen", ids.size() == 3 and "len" in ids and "brook_end" in ids and "col" in ids, str(ids))
	m.free()
	_end()


func _end() -> void:
	print("parts_test: %d failed" % fails)
	quit(1 if fails > 0 else 0)
