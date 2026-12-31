extends SceneTree
## The layered surfaces (scripts/surfaces.gd): the shared materials have the right shaders and pictures, the pavement is cut
## away over tunnels like the roads, Low takes the simple version, and the house doors keep one colour.
## Run: godot --headless --path . --script res://tools/surfaces_test.gd

var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(what: String, ok: bool) -> void:
	bad += 0 if ok else 1
	print("TEST surfaces %s %s" % [what, "PASS" if ok else "FAIL"])


func _run() -> void:
	var g: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	var pave: ShaderMaterial = g.layer_mats[3]
	var road: ShaderMaterial = g.layer_mats[5]
	_check("ground shader on roads and pavements", pave.shader.resource_path.ends_with("surf_ground.gdshader") and road.shader == pave.shader)
	_check("all three road layers share it", g.layer_mats[6] == road and g.layer_mats[2] == road)
	_check("fields, paths and markings as before", g.layer_mats[0] == g.layer_mats[4] and g.layer_mats[0].shader.resource_path.ends_with("surface.gdshader") and g.layer_mats[7].shader == g.layer_mats[0].shader)
	_check("wall and roof shaders", g.wall_mat.shader.resource_path.ends_with("surf_wall.gdshader") and g.tiles_mat.shader.resource_path.ends_with("surf_roof.gdshader"))
	_check("kerbstones only on the pavement", pave.get_shader_parameter("kerb") == true and road.get_shader_parameter("kerb") != true)
	for e in [[g.wall_mat, 12], [g.tiles_mat, 12], [pave, 6], [road, 6]]:
		var ok := true
		for k in ["ch", "nra"]:
			var t = e[0].get_shader_parameter(k)
			ok = ok and t is TextureLayered and t.get_layers() == e[1] and t.get_width() == 1024 and t.has_mipmaps()
		_check("pictures, %d kinds" % e[1], ok)
	_check("pavement cut away over tunnels", pave in g.cut_mats and road in g.cut_mats)
	g._update_cuts()
	_check("the pavement knows the cuttings", pave.get_shader_parameter("cut_count") == road.get_shader_parameter("cut_count") and pave.get_shader_parameter("cut_count") != null)
	var was: int = g.quality
	for q in 4:
		g.quality = q
		g._apply_quality()
		var ok := true
		for m: ShaderMaterial in [pave, road, g.wall_mat, g.tiles_mat]:
			ok = ok and m.get_shader_parameter("simple") == (q == 0)
		_check("simple version, quality %d" % q, ok)
	g.quality = was
	g._apply_quality()
	_check("wet is a fixed 0, no project setting: an updated game keeps its old program file's settings", "const float wet = 0.0;" in FileAccess.get_file_as_string("res://shaders/layers.gdshaderinc") and not ProjectSettings.has_setting("shader_globals/wet"))
	_check("one colour a door", (load("res://shaders/tinted.gdshader") as Shader).code.contains("varying flat vec4 v_custom"))
	print("TEST surfaces %s" % ("PASS" if bad == 0 else "FAIL %d" % bad))
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad > 0 else 0)
