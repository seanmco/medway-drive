extends SceneTree
## The story people whose models are read only while a mission has them (figure.gd NEW_CAST, "stage"): Boz, Tay, Dex.
##   MEDWAY_BOZ=new MEDWAY_TAY=new MEDWAY_DEX=new godot --headless --path GAME --script res://tools/cast_models_test.gd      (or old)
const Figure = preload("res://scripts/figure.gd")
const Director = preload("res://scripts/director.gd")
const Missions = preload("res://scripts/missions.gd")
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(what: String, good: bool) -> void:
	print("PASS " if good else "FAIL ", what)
	if not good:
		bad += 1


func _run() -> void:
	var ids := Figure.NEW_CAST.keys()
	var new := ids.filter(func(id: String) -> bool: return Figure.NEW_MODELS.has(Figure.CAST_MODELS[id]))
	print("new here: ", new)
	ok("none of them is among the models for the loading screen", not Figure.always_new().any(func(k: String) -> bool: return Figure.CAST_MODELS.find_key(k) in ids))
	Figure.request_new()
	for id: String in new:
		ok(id + ": not read by the loading screen", ResourceLoader.load_threaded_get_status(Figure.NEW_CAST[id].file) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE)
	var dir: Node3D = Node3D.new(); root.add_child(dir)
	var d: Node = Director.new(); root.add_child(d); d.actor_parent = dir
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/cast.json")).cast
	d.cast = people
	var m: Node = Missions.new()
	for f in DirAccess.get_files_at("res://data/story"):
		if f.begins_with("scenes") and f.ends_with(".json"):
			m.scenes.merge(JSON.parse_string(FileAccess.get_file_as_string("res://data/story/" + f)).get("scenes", {}))
	var s6: Array = m._people_of(JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/story_06.json")))
	ok("story_06 brings Boz and Tay: %s" % [s6], "boz" in s6 and "tay" in s6 and not "dex" in s6)
	m.free()
	for turn in 2:
		Figure.request_cast(ids)
		for id: String in ids:
			var is_new: bool = id in new
			ok("%s: asked for only if new" % id, (ResourceLoader.load_threaded_get_status(Figure.NEW_CAST[id].file) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE) == is_new)
			var f: Node3D = d.spawn_cast(id, Transform3D())
			for i in 3: await process_frame
			ok("%s wears %s" % [id, f._model_kind], (f._model_kind == Figure.CAST_MODELS[id]) == is_new)
			if is_new:
				ok("%s: %.2f m tall" % [id, f.height], absf(f.height - float(people[id].look.height)) < 0.02)
				if id == "boz":
					var cap := OS.get_environment("MEDWAY_BOZ_CAP") == "1" if OS.has_environment("MEDWAY_BOZ_CAP") else Figure.BOZ_CAP
					var on := f.find_children("L0_*", "MeshInstance3D", true, false).map(func(n: Node) -> String: return str(n.name))
					ok("boz: cap and scarf %s" % ["on" if cap else "off"], on.has("L0_cap") == cap and on.has("L0_scarf") == cap and on.has("L0_hair_cap") == cap and on.has("L0_hair") == not cap)
				f.talk(1.0); f._face_keys.size()
				ok("%s: the face moves (%d shapes)" % [id, f._face_keys.size()], f._face_keys.size() > 0)
		Figure.drop_stage()
		for id: String in new: ok("%s: kept while in the world" % id, not (Figure._new_lib.get(Figure.CAST_MODELS[id], {}) as Dictionary).is_empty())
		d.clear_cast()
		for i in 3: await process_frame
		Figure.drop_stage()
		for id: String in new:
			ok("%s: its materials are gone" % id, not load(Figure.NEW_CAST[id].mats)._mats.keys().any(func(k: String) -> bool: return k.begins_with(str(Figure.NEW_CAST[id].stage) + "_")))
			ok("%s: gone after the mission" % id, not Figure._new_lib.has(Figure.CAST_MODELS[id]))
			for i in 3: await process_frame
			ok("%s: file no longer held" % id, not ResourceLoader.has_cached(Figure.NEW_CAST[id].file))
	print("CAST MODELS ", "PASS" if bad == 0 else "FAIL %d" % bad)
	quit(1 if bad else 0)
