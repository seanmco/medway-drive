extends SceneTree
## Frame limits and stats (2.3.1). In a window, off the screen, with an APPDATA of its own that is emptied of settings:
##   godot --path . --position -4000,100 --resolution 1600x900 --script res://tools/menu_stats_test.gd -- --part=first
##   ... -- --part=again                 with the same APPDATA: everything "first" has left is still there
##   ... -- --part=truth                 only: do the processor's and the graphics card's times follow their work?
##   ... -- --part=cost                  what the stats cost, off and on
##   ... -- --part=shots --out=<folder>  pictures
## --preset=0 to 3: the graphics to measure with. --gpu-index 1 (before the --) takes another graphics card.
## "first": settings files of older releases; every limit by the frame rate that comes out, in the start menu, the pause
## menu, play and with another window in front, with V-sync on and off; every stat in every mode; where the block stands
## from 1280 x 720 to 3840 x 2160 and with the largest text. A line "M ..." is a measured value.

const Settings = preload("res://scripts/settings.gd")
const PS = preload("res://scripts/play_settings.gd")
const Stats = preload("res://scripts/stats.gd")
const GAME := "extends \"res://scripts/main.gd\"\nfunc _apply_display() -> void:\n\tpass\n"

var g: Node3D
var m: CanvasLayer
var good := 0
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _arg(n: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % n): return a.substr(n.length() + 3)
	return ""


func ok(what: bool, name: String) -> void:
	if what: good += 1
	else:
		bad += 1
		print("FAIL ", name)


func frames(n: int) -> void:
	for i in n: await process_frame


func wait(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0: await process_frame


func row(id: String) -> Dictionary:
	for t in m.Rows.TABS:
		for r in m.Rows.rows(t, g, m):
			if r.id == id: return r
	ok(false, "no row " + id)
	return {}


func put(id: String, v: int) -> void:
	row(id).set.call(v)


func limit(id: String, n: int) -> void:
	put(id, m.Rows.LIMITS.find(n))


func rate(s := 2.0) -> float:
	await wait(0.4)
	var n := 0
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < s * 1000000.0:
		await process_frame
		n += 1
	return n * 1000000.0 / (Time.get_ticks_usec() - t0)


func behind(on: bool) -> void:
	root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT if on else NOTIFICATION_APPLICATION_FOCUS_IN)


func vsync(on: bool) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)


func built() -> void:
	var t0 := Time.get_ticks_msec()
	while (not m.view.ready_now or g.play_settings.limits.building()) and Time.get_ticks_msec() - t0 < 200000: await process_frame
	ok(m.view.ready_now, "the town behind the menu is built")
	await wait(2.0)


func play() -> void:
	m.set_play_hour(13.0)
	m.start_at(0)
	await process_frame
	ok(g.waiting_spawn and Engine.max_fps == g.play_settings.limits.own, "no new limit while a place loads")
	behind(true)
	ok(Engine.max_fps == g.play_settings.limits.own, "nor when it loads in the background")
	behind(false)
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 200000: await process_frame
	ok(not g.waiting_spawn, "the place loaded")
	g.traffic.clear()
	g.traffic.set_physics_process(false)
	t0 = Time.get_ticks_msec()
	while (g.jobs > 0 or g.model_jobs > 0) and Time.get_ticks_msec() - t0 < 120000: await process_frame
	await wait(3.0)


func _run() -> void:
	var part := _arg("part")
	if part != "again":
		if FileAccess.file_exists(Settings.PATH): DirAccess.remove_absolute(Settings.PATH)
	if part == "first": _old_files()
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.position = Vector2i(-4000, 100)
	AudioServer.set_bus_mute(0, true)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var s := GDScript.new()
	s.source_code = GAME
	s.reload()
	g.set_script(s)
	root.add_child(g)
	root.size = Vector2i(1600, 900)
	root.position = Vector2i(-4000, 100)
	m = g.menus
	vsync(false)
	g._auto_done = true
	if _arg("preset") != "": put("preset", int(_arg("preset")))
	await frames(5)
	match part:
		"first": await _first()
		"again": await _again()
		"truth":
			limit("menu_limit", 0)
			await play()
			await _truth()
		"cost": await _cost()
		"shots": await _shots()
	print("MENU STATS TEST %s: %d checks, %d FAILED" % [part, good + bad, bad])
	quit(1 if bad > 0 else 0)


# ---------- settings files of older releases ----------

func _old_files() -> void:
	for t in [["", 1, "no file"], ["[graphics]\nshow_fps=false\n[meta]\nversion=2\n", 0, "shown: off"], ["[graphics]\nshow_fps=true\nfps_limit=90\n[meta]\nversion=2\n", 1, "shown: on"], ["[graphics]\npreset=1\n[meta]\nversion=2\n", 1, "never touched"],
			["[graphics]\nshow_fps=\"yes\"\nmenu_limit=\"x\"\nback_limit=[]\n[stats]\ncpu={}\ngpu=7\nmem=nan\n[meta]\nversion=2\n", 1, "damaged"], ["[graphics]\nshow_fps=false\n[stats]\nfps=3\n[meta]\nversion=2\n", 3, "already moved"]]:
		if t[0] == "": DirAccess.remove_absolute(Settings.PATH)
		else:
			var f := FileAccess.open(Settings.PATH, FileAccess.WRITE)
			f.store_string(t[0])
			f.close()
		Settings._cfg = null
		ok(Stats.read("fps") == t[1], "old file (%s): FPS is %s" % [t[2], Stats.MODES[Stats.read("fps")]])
		for id in Stats.STATS:
			if id != "fps": ok(Stats.read(id) == 0, "old file (%s): %s is off" % [t[2], id])
		ok(PS.FrameLimit._of("menu_limit") == 60 and PS.FrameLimit._of("back_limit") == 30, "old file (%s): 60 in menus, 30 behind" % t[2])
		if t[2] == "shown: on": ok(int(Settings.read("graphics", "fps_limit", 0)) == 90, "the old frame limit is kept")
	DirAccess.remove_absolute(Settings.PATH)
	Settings._cfg = null


## A limit that is not in the list, typed into the file: the row says what is used, and steps on from there.
func _typed() -> void:
	var l = g.play_settings.limits
	for t in [["fps_limit", 75, 75], ["menu_limit", 45, 45], ["back_limit", 5, 10]]:
		Settings.set_value("graphics", t[0], t[1])
		l.reload()
		var r := row(t[0])
		ok(r.options[r.get.call()] == str(t[2]) and {"fps_limit": l.own, "menu_limit": l.menus, "back_limit": l.back}[t[0]] == t[2], "%s of %d typed by hand: the row says %s" % [t[0], t[1], r.options[r.get.call()]])
		r.set.call(r.get.call() + 1)
		ok(int(Settings.read("graphics", t[0], 0)) in m.Rows.LIMITS and row(t[0]).options.size() == m.Rows.LIMITS.size(), t[0] + ": the next one is from the list")
		r.set.call(r.def)
		ok(PS.FrameLimit._of(t[0]) == PS.FrameLimit.LIMITS[t[0]], t[0] + ": and back to standard")


## With V-sync on, a limit of the screen's own pace stands a little over it; every other limit is as chosen.
func _beat() -> void:
	var hz := DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	print("M the screen: %.2f pictures a second" % hz)
	for sync in [true, false]:
		vsync(sync)
		for n in m.Rows.LIMITS:
			limit("menu_limit", n)
			var near: bool = sync and n > hz * 0.9 and n < hz * 1.1
			ok(Engine.max_fps == (roundi(hz * 1.1) if near else n), "V-sync %s, %d in menus: %d is set" % [sync, n, Engine.max_fps])
	limit("menu_limit", 60)


# ---------- limits ----------

## One place, V-sync on and off: [frame limit, in menus, behind, another window in front, what must come out (0: free)].
func _limits(where: String, cases: Array) -> void:
	for sync in [false, true]:
		vsync(sync)
		limit("fps_limit", 0); limit("menu_limit", 0); limit("back_limit", 0)
		var free := await rate()
		print("M %s, V-sync %s, no limit: %.1f frames a second" % [where, "on" if sync else "off", free])
		ok(Engine.max_fps == 0, where + ": no limit is no limit")
		for c in cases:
			limit("fps_limit", c[0]); limit("menu_limit", c[1]); limit("back_limit", c[2])
			behind(c[3])
			var r := await rate()
			var want := float(c[4]) if c[4] > 0 else free
			# too few frames may be another program's doing: what does this computer make without a limit at this moment?
			for i in 3:
				if r > minf(want, free) * 0.85: break
				Engine.max_fps = 0
				g.play_settings.limits.set_process(false)
				free = await rate(1.5)
				g.play_settings.limits.set_process(true)
				g.play_settings.limits.decide()
				if c[4] == 0: want = free
				r = await rate()
			behind(false)
			print("M %s, V-sync %s, frame limit %d, menus %d, background %d%s: %.1f frames a second (%s)" % [where, "on" if sync else "off", c[0], c[1], c[2], ", another window in front" if c[3] else "", r, str(c[4]) if c[4] > 0 else "free"])
			var least := minf(want, free)
			ok(r > least * 0.85, "%s: at least %.0f, was %.1f" % [where, least * 0.85, r])
			if c[4] > 0: ok(r < want * 1.04, "%s: at most %d, was %.1f" % [where, c[4], r])
	vsync(false)
	for id in PS.FrameLimit.LIMITS: limit(id, PS.FrameLimit.LIMITS[id])


func _first() -> void:
	ok(Engine.max_fps == 60, "a new player: 60 in the start menu")
	# while the town is built a lower limit counts as 60; afterwards as what it is
	limit("menu_limit", 30)
	while not g.play_settings.limits.building(): await process_frame
	ok(Engine.max_fps == 60, "not under 60 while the town is built")
	behind(true)
	await process_frame
	ok(Engine.max_fps == 60 or not g.play_settings.limits.building(), "nor behind another window")
	behind(false)
	limit("menu_limit", 60)
	await built()
	ok(Engine.max_fps == 60, "a new player: 60 once the town is built (%d)" % Engine.max_fps)
	_typed()
	_beat()
	await _limits("start menu", [[0, 60, 30, false, 60], [0, 30, 30, false, 30], [30, 60, 0, false, 30], [90, 60, 30, true, 30], [0, 60, 0, true, 60], [0, 0, 30, true, 30], [0, 0, 30, false, 0]])
	# a limit of 30 must not be taken for a slow computer
	limit("menu_limit", 30)
	m._slow = 0.0
	var worst := 0.0
	for sync in [false, true]:
		vsync(sync)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 8000:
			await process_frame
			worst = maxf(worst, m._slow)
	print("M start menu with a limit of 30 for 16 s: counted as too slow for at most %.2f s (5 would end the live town)" % worst)
	ok(not m._keep_still and worst < 1.0 and m.back_still.modulate.a == 0.0, "the live town stays with a limit of 30")
	ok(PS.FrameLimit.too_few(24.0) < 23.0 and PS.FrameLimit.too_few(38.0) < 23.0, "30 is not few when 30 is the limit")
	vsync(false)
	# a computer that really makes only 12 still counts
	m._slow = 0.0
	for i in 20:
		OS.delay_msec(85)
		await process_frame
	ok(m._slow > 1.0, "a computer that is too slow is still noticed (%.2f)" % m._slow)
	m._slow = 0.0
	# somebody else's limit
	limit("menu_limit", 60)
	Engine.max_fps = 45
	await frames(3)
	ok(Engine.max_fps == 45, "a limit from the command line is left alone in the menu")
	behind(true)
	await frames(2)
	ok(Engine.max_fps == 45, "and behind another window")
	behind(false)
	limit("fps_limit", 90)
	ok(Engine.max_fps == 90, "the player's own frame limit goes over it")
	limit("fps_limit", 0)
	ok(Engine.max_fps == 45, "and gives it back")
	Engine.max_fps = 0
	await frames(3)
	ok(Engine.max_fps == 60, "without it the menus' limit is back (%d)" % Engine.max_fps)
	ok(not g.stats.is_processing() and not g.stats.measuring, "no stat is worked out in the start menu")
	await play()
	ok(Engine.max_fps == 0, "driving is not limited")
	await _limits("play", [[0, 60, 30, false, 0], [0, 30, 30, true, 30], [60, 30, 30, false, 60], [30, 0, 0, false, 30], [0, 0, 0, true, 0]])
	# the switch to simpler graphics must not come from a limit
	limit("fps_limit", 30)
	var q: int = g.quality
	g._slow_t = 0.0
	g._auto_done = false
	worst = 0.0
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 9000:
		await process_frame
		worst = maxf(worst, g._slow_t)
	limit("fps_limit", 0)
	behind(true)
	t1 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 9000:
		await process_frame
		worst = maxf(worst, g._slow_t)
	behind(false)
	print("M play with 30 frames as the limit, 18 s: counted as too slow for at most %.1f s (6 would lower the graphics)" % worst)
	ok(g.quality == q and worst < 2.5, "a limit does not lower the graphics")
	g._auto_done = true
	g._pause()
	await frames(5)
	ok(Engine.max_fps == 60, "60 in the pause menu")
	ok(not g.stats.is_processing(), "no stat is worked out while paused")
	await _limits("pause menu", [[0, 60, 30, false, 60], [0, 30, 0, false, 30], [30, 60, 30, false, 30], [0, 60, 30, true, 30], [0, 0, 30, false, 0]])
	m.resume()
	await frames(3)
	ok(Engine.max_fps == 0, "and free again after it")
	await _stats()
	await _places()
	await _follows()
	# left for the next run
	for id in Stats.STATS: put("stat_" + id, (Stats.STATS.keys().find(id) + 2) % 4)
	limit("menu_limit", 90)
	limit("back_limit", 0)


# ---------- stats ----------

func _stats() -> void:
	for id in Stats.STATS: put("stat_" + id, 0)
	await frames(2)
	ok(not g.stats.visible and not g.stats.is_processing() and not g.stats.measuring and g.stats.lines.is_empty(), "all off: nothing runs")
	for id: String in Stats.STATS:
		for md in [1, 2, 3, 0]:
			put("stat_" + id, md)
			await wait(1.3)
			var st: Control = g.stats
			var what := "%s as %s" % [id, Stats.MODES[md]]
			ok(int(row("stat_" + id).get.call()) == md and int(Settings.cfg().get_value("stats", id)) == md, what + ": kept")
			if md == 0:
				ok(not st.visible and not st.is_processing() and not st.measuring and not st.lines.has(id), what + ": gone")
				continue
			ok(st.is_visible_in_tree() and st.rows.size() == 1 and st.rows[0][0] == id, what + ": on the screen alone")
			ok(st.lines.has(id) == (md >= 2) and (md < 2 or (st.lines[id].size() >= 8 and st.lines[id][-1] > 0.0)), what + ": its line")
			ok(st.measuring == (id in ["cpu", "gpu"]), what + ": times are measured only when needed")
			ok(float(st.value.get(id, 0.0)) > 0.0 and st.says(id) != "-", what + ": has a number")
			ok(st.size.x > 30.0 and st.size.y > 18.0, what + ": has a size")
			if md == 1: print("M %s: %s" % [Stats.STATS[id][2], st.says(id)])
	# are the numbers right?
	for id in Stats.STATS: put("stat_" + id, 3)
	for n in [30, 60, 0]:
		limit("fps_limit", n)
		await wait(11.0)
		var r := await rate(2.0)
		var v: Dictionary = g.stats.value
		print("M with a limit of %d: counted here %.1f; stats say %.1f FPS, frame %.2f ms, slowest 1%% %.1f FPS, processor %.2f ms, graphics card %.2f ms, memory %.2f GB, graphics memory %.2f GB" % [n, r, v.fps, v.frame, v.low, v.cpu, v.gpu, v.mem, v.vmem])
		ok(absf(v.fps / r - 1.0) < 0.12 and absf(v.frame * v.fps - 1000.0) < 1.0, "FPS and frame time are right with a limit of %d" % n)
		ok(v.low <= v.fps * 1.02 and v.low > 0.0, "the slowest are not quicker than all")
		ok(v.cpu > 0.05 and v.cpu < v.frame * 1.1 and v.gpu > 0.05 and v.gpu < v.frame * 1.25, "processor and graphics card fit into the frame")
	await _truth()
	var f := PackedFloat32Array()
	for i in 200: f.append(10.0 if i % 100 != 7 else 50.0)
	ok(is_equal_approx(Stats.slowest(f), 20.0), "slowest 1 %% of a known row: %.2f" % Stats.slowest(f))


## Do the two times follow the work, and nothing else? Two states take turns, since other programs may be busy as well.
func _truth() -> void:
	var st: Control = g.stats
	st.put("cpu", 3)
	st.put("gpu", 3)
	# 8 ms of real work in every frame, at a limit that leaves room for it: the wait for the limit gets shorter instead
	limit("fps_limit", 30)
	var burnt := [0.0, 0]
	var burn := func() -> void:
		var t0 := Time.get_ticks_usec()
		while Time.get_ticks_usec() - t0 < 8000: pass
		burnt[0] += (Time.get_ticks_usec() - t0) / 1000.0
		burnt[1] += 1
	var v := {"cpu0": [], "cpu1": [], "gpu0": [], "gpu1": [], "ms0": [], "ms1": []}
	for i in 5:
		for on in 2:
			if on == 1: process_frame.connect(burn)
			await wait(1.6)
			v["cpu%d" % on].append(st.value.cpu)
			if on == 1: process_frame.disconnect(burn)
	for n in v: v[n].sort()
	print("M processor: %.2f ms; with %.2f ms of work more a frame %.2f ms; frame limit 30 both times; all %s" % [v.cpu0[2], burnt[0] / burnt[1], v.cpu1[2], v])
	ok(absf(v.cpu1[2] - v.cpu0[2] - burnt[0] / burnt[1]) < 3.0, "the processor's time is the work, not the wait")
	limit("fps_limit", 0)
	for i in 5:
		for on in 2:
			put("scale", 4 if on == 1 else 1)
			put("aa", 4 if on == 1 else 1)
			await wait(2.0)
			v["gpu%d" % on].append(st.value.gpu)
			v["ms%d" % on].append(st.value.frame)
	put("scale", 0)
	put("aa", 0)
	for n in v: v[n].sort()
	print("M graphics card: %.2f ms at half the resolution, %.2f ms at full with 8x edges; frames %.2f and %.2f ms; all %s" % [v.gpu0[2], v.gpu1[2], v.ms0[2], v.ms1[2], v])
	ok(v.gpu1[2] > v.gpu0[2] * 1.3, "the graphics card's time follows its work")
	ok(v.gpu1[2] < v.ms1[2] * 1.1, "and fits into the frame")


## Where the block stands: inside the window and over nothing else, at every size.
func _places() -> void:
	var ui = g.missions.ui
	for sz in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(3840, 2160)]:
		for big in [0, 3]:
			root.size = sz
			PS.put("big_text", big, g)
			await frames(4)
			ui.toast("Mags", "Mind the bridge, it is all roadworks from Strood to Frindsbury, and the lights are out again.")
			ui.obj_lbl.text = "Follow the van from the Cooling marshes to the old fire station without being seen by the driver or his friends"
			ui.obj_box.visible = true
			ui.sub_lbl.text = "[center]Mind the bridge, it is all roadworks from Strood to Frindsbury.[/center]"
			g.phone._panel.visible = true
			await wait(0.7)
			var st: Control = g.stats
			var r: Rect2 = st.get_global_rect()
			var name := "%dx%d%s" % [sz.x, sz.y, ", largest text" if big > 0 else ""]
			var px: float = 14.01 * st.k * root.content_scale_factor
			print("M %s: block %.0f x %.0f of %.0f x %.0f at %.0f, %.0f; words %.0f pixels high" % [name, r.size.x, r.size.y, root.get_visible_rect().size.x, root.get_visible_rect().size.y, r.position.x, r.position.y, px])
			ok(root.get_visible_rect().encloses(r), name + ": inside the window")
			ok(px >= maxf(14.0, sz.y * 0.0125), name + ": large enough to read")
			var others := {"map": g.minimap, "speed": g.speed_lbl, "place": g.place_lbl, "phone": g.phone._panel, "phone's message": g.phone._toast, "subtitles": ui.sub_lbl, "objective": ui.obj_box, "message": ui.toast_box, "money": ui.money_lbl, "clock": g.clock_lbl, "turns": g.nav_box}
			for o in others: ok(not r.intersects((others[o] as Control).get_global_rect()), "%s: over the %s" % [name, o])
			ok(r.end.y < root.get_visible_rect().size.y - 90.0, name + ": over the health bar")
			for line in st.rows:
				var f: Font = m.Look.font()
				var fs := roundi(14 * st.k)
				var w := f.get_string_size(Stats.STATS[line[0]][0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + f.get_string_size(Stats.STATS[line[0]][1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				ok(w + 26.0 * st.k <= st.size.x, "%s: %s has room for its words" % [name, line[0]])
				ok(f.get_string_size(Stats.STATS[line[0]][0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= 125.0 * st.k, "%s: %s ends before a line beside it" % [name, line[0]])
				ok(st.line_rect(line).end.y <= st.size.y and st.line_rect(line).end.x <= st.size.x, "%s: %s keeps its line inside" % [name, line[0]])
			ui.toast_box.visible = false
			ui.obj_box.visible = false
			g.msg_lbl.visible = false
			await wait(0.7)
			ok(st.position == Stats.AT, name + ": back in its corner")
			g.phone._panel.visible = false
			ui.sub_lbl.text = ""
	PS.put("big_text", 0, g)
	root.size = Vector2i(1600, 900)
	await frames(4)


## The block makes way for a message, and comes back, within two frames.
func _follows() -> void:
	var ui = g.missions.ui
	var st: Control = g.stats
	for sz in [Vector2i(1280, 720), Vector2i(1600, 900)]:
		root.size = sz
		await wait(0.5)
		var most := [0, 0]
		for i in 20:
			for on in 2:
				if on == 1: ui.toast("Mags", "Mind the bridge, it is all roadworks from Strood to Frindsbury, and the lights are out again.")
				else: ui.toast_box.visible = false
				var n := 0
				while n < 60:
					await RenderingServer.frame_post_draw
					n += 1
					if on == 1 and not st.get_global_rect().intersects(ui.toast_box.get_global_rect()): break
					if on == 0 and st.position == Stats.AT: break
				most[on] = maxi(most[on], n)
				await wait(0.07)
		print("M %s: out of the way of a message in frame %d, back in frame %d at the latest" % [sz, most[1], most[0]])
		ok(most[0] <= 2 and most[1] <= 2, "%s: the block follows a message at once" % sz)
	root.size = Vector2i(1600, 900)
	await frames(4)
	var a := Time.get_ticks_usec()
	for i in 2000: st._make_way()
	print("M looking for messages, every frame: %.4f ms" % ((Time.get_ticks_usec() - a) / 2000.0 / 1000.0))


func _again() -> void:
	for id in Stats.STATS:
		var want: int = (Stats.STATS.keys().find(id) + 2) % 4
		ok(int(row("stat_" + id).get.call()) == want and g.stats.mode[id] == want, "kept after a restart: %s as %s" % [id, Stats.MODES[want]])
	ok(g.play_settings.limits.menus == 90 and g.play_settings.limits.back == 0, "kept after a restart: limits")
	for t in ["Display", "Stats"]:
		m.open_start()
		m.show_screen("settings")
		m._open_tab(m.Rows.TABS.find(t))
		m._reset_tab()
		await frames(2)
		m._parts["say_0"].pressed.emit()
		await frames(2)
	for id in Stats.STATS: ok(Stats.read(id) == Stats.STANDARD[id], "back to standard: " + id)
	ok(g.play_settings.limits.menus == 60 and g.play_settings.limits.back == 30 and g.play_settings.limits.own == 0, "back to standard: limits")


# ---------- cost ----------

func _cost() -> void:
	limit("menu_limit", 0)
	await built()
	await play()
	g.pedestrians.set_density(0.0)
	await wait(4.0)
	var all := func(md: int) -> void:
		for id in Stats.STATS: g.stats.put(id, md)
	var t := {"off": [], "one": [], "all": []}
	for i in 10:
		for k in ["off", "one", "all"]:
			all.call(3 if k == "all" else 0)
			if k == "one": g.stats.put("fps", 1)
			await wait(0.5)
			var ms := PackedFloat32Array()
			var was := Time.get_ticks_usec()
			var t0 := was
			while Time.get_ticks_usec() - t0 < 2000000:
				await process_frame
				var n := Time.get_ticks_usec()
				ms.append((n - was) / 1000.0)
				was = n
			ms.sort()
			t[k].append(ms[ms.size() / 2])
	for k in t:
		t[k].sort()
		print("M middle frame with %s: %.3f ms (%.3f to %.3f)" % [{"off": "all stats off", "one": "FPS as text", "all": "all as both"}[k], (t[k][4] + t[k][5]) * 0.5, t[k][0], t[k][9]])
	all.call(3)
	await wait(3.0)
	var st: Control = g.stats
	var a := Time.get_ticks_usec()
	for i in 200: st._slow_values()
	print("M memory and slowest 1%%, twice a second: %.3f ms" % ((Time.get_ticks_usec() - a) / 200.0 / 1000.0))
	all.call(0)
	await wait(0.5)
	ok(not st.is_processing() and not st.measuring and not st.visible and st._new.is_empty() and st.lines.is_empty(), "off: nothing runs, nothing is measured, nothing is kept")


# ---------- pictures ----------

func shot(name: String) -> void:
	await frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_arg("out") + "/" + name + ".jpg", 0.93)


func _shots() -> void:
	await built()
	m.show_screen("settings")
	m._enter_rows()
	m._parts["row_4"].grab_focus()
	await wait(0.4)
	await shot("settings_display")
	m._parts["tab_3"].grab_focus()
	m._enter_rows()
	await wait(0.4)
	await shot("settings_stats")
	m.back()
	m.back()
	limit("fps_limit", 60)
	await play()
	g.traffic.set_physics_process(true)
	await wait(8.0)
	await shot("play_fps_text")
	for id in Stats.STATS: g.stats.put(id, 3)
	await wait(9.0)
	await shot("play_all_both")
	for id in Stats.STATS: g.stats.put(id, 2)
	await wait(7.0)
	await shot("play_all_graph")
	for id in Stats.STATS: g.stats.put(id, 1)
	await wait(1.0)
	await shot("play_all_text")
	for id in Stats.STATS: g.stats.put(id, 3)
	for sz in [Vector2i(1280, 720), Vector2i(3840, 2160)]:
		root.size = sz
		await wait(7.0)
		await shot("play_%d" % sz.x)
	root.size = Vector2i(1920, 1080)
	PS.put("big_text", 3, g)
	await wait(7.0)
	await shot("play_1920_large_text")
	PS.put("big_text", 0, g)
	root.size = Vector2i(1600, 900)
	await wait(1.0)
	g._pause()
	await wait(1.0)
	await shot("pause")
