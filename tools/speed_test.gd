extends SceneTree
## The one speed test (docs/PLAN_FULL.md, phase 2 point 6). Run it with tools/speed_test.ps1, which repeats it, takes the
## medians and says which places got slower than a saved table.
##
## The same places, seen by the game's own camera behind the car, both ways along the road, at midday, golden hour and
## night, on Low, Medium and High; and with --drives three drives by the sat nav. No traffic, no police, no V-sync and no frame
## limit (the game holds a window in the background at 30 frames a second: scripts/frame_limit.gd stands aside for a
## limit that a test sets). People are left out of the views, unless --people is given: they move about and blur the figures.
##
## --q=0,1,2 (Low, Medium, High; 3 Ultra)  --hours=14,19,23  --places=tunnel_west,gfc  --secs=3  --drives  --people
## --size=1920x1080  --pics=<folder>  --from=<other game folder is given with --path>
##
## Prints one line a measurement, tab separated:
## SPEED  place_way  quality  hour  frames  median_ms  worst1_ms  card_ms  draws  shadow_draws  triangles_k  shadow_triangles_k
## Median: of the time of whole frames. worst1: mean of the slowest 1 % of them. card: median time of the graphics card.
const GAME := "extends \"res://scripts/main.gd\"\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\n"
## name, where the car stands (it is put on the nearest road), a point it looks towards
const VIEWS := [["tunnel_west", -800, -1220, -544, -1199], ["rochester_high_st", -1744, 134, -1660, 220], ["grain_village", 12945, -7190, 13020, -7060],
	["chatham_centre", -290, 600, -240, 700], ["gfc", 1003, 590, 1000, 540], ["hoo", 2330, -3000, 2312, -3063], ["open_road", -1422, 8047, -1392, 8116]]
const DRIVES := [["d_canterbury", 1030, 290, 1600, 1798], ["d_rochester_chatham", -1744, 134, -290, 600], ["d_hoo", 2330, -3000, 1500, -2300]]
const DRIVE_S := 60.0

var g: Node3D
var hours: Array = [14.0, 19.0, 23.0]
var qs: Array = [2, 1, 0]
var secs := 3.0
var pics := ""
var only: Array = []
var size := Vector2i(1920, 1080)

var _on := false
var _last := 0
var _ft := PackedFloat64Array()
var _gp := PackedFloat64Array()
var _sum := [0.0, 0.0, 0.0, 0.0]


static func arg(k: String, or_else := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k): return a.substr(k.length() + 3)
	return or_else


func _initialize() -> void:
	_run.call_deferred()


func _tick() -> void:
	var now := Time.get_ticks_usec()
	if _on and _last > 0:
		var vp := root.get_viewport_rid()
		_ft.append((now - _last) / 1000.0)
		_gp.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		for i in 2:
			var ty := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE if i == 0 else RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
			_sum[i] += RenderingServer.viewport_get_render_info(vp, ty, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			_sum[i + 2] += RenderingServer.viewport_get_render_info(vp, ty, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000.0
	_last = now


func begin() -> void:
	_ft.clear(); _gp.clear(); _sum = [0.0, 0.0, 0.0, 0.0]; _last = 0; _on = true


## [frames, median, worst 1 %, card, draws, shadow draws, thousand triangles, the same in shadows]
func end() -> Array:
	_on = false
	var n := _ft.size()
	if n == 0: return [0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var a := _ft.duplicate(); a.sort()
	var b := _gp.duplicate(); b.sort()
	var k := maxi(1, n / 100)
	var w := 0.0
	for i in k: w += a[n - 1 - i]
	return [n, a[n / 2], w / k, b[b.size() / 2], _sum[0] / n, _sum[1] / n, _sum[2] / n, _sum[3] / n]


func say(place: String, q: int, hour: float, r: Array) -> void:
	print("SPEED\t%s\t%s\t%s\t%d\t%.3f\t%.3f\t%.3f\t%.0f\t%.0f\t%.0f\t%.0f" % ([place, ["Low", "Medium", "High", "Ultra"][q], String.num(hour, 2)] + r))


func wait(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame


func start_game() -> void:
	seed(5)
	AudioServer.set_bus_mute(0, true)
	if arg("size") != "": size = Vector2i(int(arg("size").get_slice("x", 0)), int(arg("size").get_slice("x", 1)))
	if arg("hours") != "": hours = Array(arg("hours").split(",")).map(func(x: String) -> float: return float(x))
	if arg("q") != "": qs = Array(arg("q").split(",")).map(func(x: String) -> int: return int(x))
	if arg("places") != "": only = Array(arg("places").split(","))
	secs = float(arg("secs", "3"))
	pics = arg("pics")
	var s := GDScript.new()
	s.source_code = GAME
	s.reload()
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	g.set_script(s)
	root.add_child(g)
	root.position = Vector2i(-4000, 100)
	root.size = size
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 1000
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_tick)
	for i in 5: await process_frame
	g.autotest = true
	g.wanted.enabled = false
	g._police_on(false)
	g._street_events_off()
	g.daynight.frozen = true
	g.menu.visible = false
	g.playing = true
	if not "--people" in OS.get_cmdline_user_args(): g.pedestrians.set_density(0.0)
	set_q(qs[0])


func set_q(q: int) -> void:
	g.quality = q
	g._apply_quality()
	g.traffic.max_cars = 0


## Until every tile and model in reach is in, and nothing more has been asked for in the last second and a half. (Measuring sooner
## counts a half-built town: the first figures of 30 Dec 2026 did.)
func settle(limit := 90.0) -> void:
	var t0 := Time.get_ticks_msec()
	var quiet := t0
	while Time.get_ticks_msec() - quiet < 1500 and Time.get_ticks_msec() - t0 < limit * 1000.0:
		if g.jobs > 0 or g.model_jobs > 0 or g.attach_head < g.attach_queue.size() or not g.col_queue.is_empty(): quiet = Time.get_ticks_msec()
		await process_frame


## The car on the road at a place, facing it (turn 0) or away from it (1).
func stand(v: Array, turn: int) -> void:
	var p := Vector2(v[1], v[2])
	var way := (Vector2(v[3], v[4]) - p).normalized()
	var nr: Dictionary = g.nearest_road(p, 2, true)
	var at := p
	var h: float = g.spawn_point.y
	if not nr.is_empty():
		at = nr.point; h = nr.h
		var d := Vector2(nr.dir.x, nr.dir.y)
		way = d if d.dot(way) >= 0.0 else -d
	if turn == 1: way = -way
	g.car.freeze = false
	g.car.place(Vector3(at.x, h + 0.65, at.y), Vector3(way.x, 0, way.y))
	g.load_screen.visible = false
	for i in 90: await physics_frame       # it settles on its wheels, then it may not roll away down the hill
	g.car.freeze = true


func picture(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)


func finish() -> void:
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	print("SPEED END")
	quit(0)


func _run() -> void:
	await start_game()
	print("SPEED ON\t%s\t%s\tsize %s" % [RenderingServer.get_video_adapter_name(), ProjectSettings.get_setting("application/config/version"), root.size])
	if not "--drives" in OS.get_cmdline_user_args():
		for v in VIEWS:
			if not only.is_empty() and not v[0] in only: continue
			for q in qs:
				set_q(q)
				if q == qs[0]: await g._spawn_at(Vector2(v[1], v[2]))
				await settle()
				for turn in 2:
					await stand(v, turn)
					await wait(1.5)
					await settle()
					for h in hours:
						g.daynight.set_hour(h)
						await wait(1.0)
						begin()
						await wait(secs)
						say("%s_%s" % [v[0], "ab"[turn]], q, h, end())
						if pics != "": await picture("%s/%s_%s_%d_%d.png" % [pics, v[0], "ab"[turn], q, int(h)])
	else:
		for v in DRIVES:
			if not only.is_empty() and not v[0] in only: continue
			for q in qs:
				for h in hours:
					set_q(q)
					g.daynight.set_hour(h)
					var a := Vector2(v[1], v[2])
					await g._spawn_at(a)
					await settle()
					begin()
					var ok: bool = await g._drive_test(v[0], a, Vector2(v[3], v[4]), DRIVE_S)
					say(str(v[0]) + ("" if ok else "_cut"), q, h, end())
	finish()
