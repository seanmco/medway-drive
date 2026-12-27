extends SceneTree
## Pictures for the "choose a place" cards of the start menu: one 480 x 270 jpg for every starting place in main.gd's
## SPOTS, taken in the running game. Same light, height and lens every time, so they can be made again after a map update.
## Run (a window is needed; put it off the screen, and set APPDATA to an empty folder so no save or setting is touched):
##   godot --path . --position -4000,100 --resolution 960x540 --audio-driver Dummy --max-fps 15
##         --script res://tools/place_shots.gd -- --out=C:/some/folder
##   --only=rochester,strood   only these
##   --views=file.json         try other viewpoints: {"rochester_a": [camera x, z, height, target x, z, height, lens], ...}
## Also writes places.json: name, area, file, x, z (metres, the place's own starting point).
## Exit code 1 when a place has no viewpoint or its picture looks wrong (nearly black, one colour, camera shut in).

## Place name -> camera x, z, height over the ground, target x, z, height over the ground there, lens (degrees, upright).
const VIEWS := {
	"Rochester": [-1872.0, -60.0, 2.0, -1835.0, -10.0, 6.0, 55.0],            # the High Street
	"Strood": [-2200.0, -290.0, 4.0, -2055.0, -180.0, 6.0, 46.0],             # the riverside: the bridges, and the castle over the water
	"Chatham": [-338.0, 566.0, 2.0, -289.0, 536.0, 11.0, 60.0],               # the old Town Hall
	"Gillingham": [2100.0, 760.0, 25.0, 2137.0, 645.0, 6.0, 46.0],            # the stadium, over the roofs: from the street the houses hide it
	"Rainham": [5442.0, 2986.0, 2.0, 5500.0, 3000.0, 14.0, 60.0],             # St Margaret's Church
	"Walderslade": [-198.0, 5650.0, 2.0, -166.0, 5668.0, 4.0, 55.0],          # The Oak and the wooded hillside
	"Hoo St Werburgh": [2289.0, -3049.0, 2.0, 2339.0, -3056.0, 19.0, 64.0],   # the church
	"Isle of Grain": [12957.0, -7562.0, 2.0, 13006.0, -7579.0, 7.0, 44.0],    # St James's Church
}
const HOUR := 18.0            # sun 18 degrees up in the west: look east for a lit front
const SIZE := Vector2i(480, 270)
const GAME := "extends \"res://scripts/main.gd\"\nvar fix = null\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\nfunc _update_camera(dt: float) -> void:\n\tif fix == null:\n\t\tsuper(dt)\n\t\treturn\n\tcam.global_transform = fix\n"

var g: Node3D
var out := ""
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return ""


static func slug(n: String) -> String:
	return n.to_lower().replace(" ", "_")


func _run() -> void:
	out = _arg("out")
	if out == "":
		print("TEST place shots: give --out=folder")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	AudioServer.set_bus_mute(0, true)
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.position = Vector2i(-4000, 100)          # the engine opens it on the screen, whatever --position says
	var s := GDScript.new()
	s.source_code = GAME
	s.reload()
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	g.set_script(s)
	root.add_child(g)
	root.position = Vector2i(-4000, 100)
	for i in 5:
		await process_frame
	g.autotest = true                  # a spawn may take three minutes on a busy computer
	g.quality = 3
	g._apply_quality()
	g.traffic.max_cars = 0
	g.wanted.enabled = false
	g._police_on(false)
	g._street_events_off()
	g.daynight.frozen = true
	g.daynight.set_hour(HOUR)
	g.menu.visible = false
	g.playing = true
	var todo := []                     # [file name, view]
	var list := []
	for sp in g.SPOTS:
		var p := Vector2((sp[3] - g.meta.lon0) * g.meta.lonm, -(sp[2] - g.meta.lat0) * g.meta.latm)
		list.append({"name": sp[0], "area": sp[1], "file": slug(sp[0]) + ".jpg", "x": snappedf(p.x, 0.1), "z": snappedf(p.y, 0.1)})
		if VIEWS.has(sp[0]):
			todo.append([slug(sp[0]), VIEWS[sp[0]]])
		elif _arg("views") == "" and _arg("only") == "":
			bad += 1
			print("TEST place %s FAIL no viewpoint" % sp[0])
	if _arg("views") != "":
		todo.clear()
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_arg("views")))
		for k in d:
			todo.append([k, d[k]])
	else:
		var f := FileAccess.open(out.path_join("places.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(list, "\t", false) + "\n")
		f.close()
	var only := _arg("only").split(",", false)
	for t in todo:
		if only.is_empty() or t[0] in only:
			await _take(t[0], t[1])
	print("TEST place shots %s" % ("PASS" if bad == 0 else "FAIL %d" % bad))
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad > 0 else 0)


func _take(file: String, v: Array) -> void:
	var t0 := Time.get_ticks_msec()
	var c := Vector2(v[0], v[1])
	var a := Vector2(v[3], v[4])
	g.fix = null
	var near: bool = not g.waiting_spawn and Vector2(g.spawn_point.x, g.spawn_point.z).distance_to(c) < 400.0 and g.car_entry.driving() and g.has_meta("been")
	if not near:
		await g._spawn_at(c)
		g.set_meta("been", true)
	g.hud.visible = false
	g.load_screen.visible = false
	g.car.visible = false
	if g.player != null:
		g.player.visible = false
	var eye := Vector3(c.x, _floor(c) + float(v[2]), c.y)
	var at := Vector3(a.x, _floor(a) + float(v[5]), a.y)
	g.fix = Transform3D(Basis(), eye).looking_at(at)
	g.cam.fov = float(v[6])
	# every tile and model in sight made, then time for grass, people and the sky's light to settle
	var calm := 0
	while calm < 20 and Time.get_ticks_msec() - t0 < 150000:
		await process_frame
		calm = calm + 1 if g.jobs == 0 and g.model_jobs == 0 and g.attach_head >= g.attach_queue.size() else 0
	for i in 30:
		g.cam.fov = float(v[6])
		g.msg_lbl.visible = false
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	var why := _faults(img, eye, at)
	if calm < 20:
		why.append("the world was not finished")
	img.save_jpg(out.path_join(file + ".jpg"), 0.9)
	if not why.is_empty():
		bad += 1
	print("TEST place %s %s %s %d ms, eye %s" % [file, "PASS" if why.is_empty() else "FAIL", ", ".join(why), Time.get_ticks_msec() - t0, eye])


## The height a person stands at: the road or paving there if there is one within a few metres, else the ground.
func _floor(p: Vector2) -> float:
	var y := Terrain.ground(p.x, p.y)
	var n: Dictionary = g.nearest_road(p, 1, false, y)
	if not n.is_empty() and n.d < float(n.road[3]) * 0.5 + 2.0 and absf(n.h - y) < 6.0:
		y = maxf(y, n.h)
	return y


## What is plainly wrong with a picture: shut in, nearly black, or all of one colour.
func _faults(img: Image, eye: Vector3, at: Vector3) -> PackedStringArray:
	var why := PackedStringArray()
	var sp := g.get_world_3d().direct_space_state
	var fwd := (at - eye).normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	for d in [fwd * 5.0, (fwd + side * 0.6).normalized() * 3.0, (fwd - side * 0.6).normalized() * 3.0]:
		var q := PhysicsRayQueryParameters3D.create(eye, eye + d, 1)
		q.hit_from_inside = true
		q.hit_back_faces = true
		if not sp.intersect_ray(q).is_empty():
			why.append("something stands in front of the camera")
			break
	var dark := 0
	var sum := 0.0
	var sq := 0.0
	var n := 0
	for y in range(0, SIZE.y, 3):
		for x in range(0, SIZE.x, 3):
			var l := img.get_pixel(x, y).get_luminance()
			dark += 1 if l < 0.02 else 0
			sum += l
			sq += l * l
			n += 1
	# a roof, a tree or a wall over the camera: the top of the picture ought to be mostly sky
	var shut := 0
	for x in range(0, SIZE.x, 4):
		for y in [2, 10, 18]:
			shut += 1 if img.get_pixel(x, y).get_luminance() < 0.12 else 0
	if shut > 90:
		why.append("the top of the picture is dark")
	var mean := sum / n
	var dev := sqrt(maxf(0.0, sq / n - mean * mean))
	if float(dark) / n > 0.12:
		why.append("%d%% black" % (100 * dark / n))
	if mean < 0.15 or dev < 0.06:
		why.append("dull: mean %.2f, spread %.2f" % [mean, dev])
	return why