extends SceneTree
## Weather that changes by itself (scripts/weather_plan.gd, weather.gd, rain.gd): shares and lengths, the same seed gives the same
## weather, tests stay dry, the sky turns before the drops and the drops before the road, nothing jumps, saved games, F9, and the
## player's setting "Always dry".
## Run: godot --headless --path . --script res://tools/weather_test.gd

const Plan := preload("res://scripts/weather_plan.gd")
const Weather := preload("res://scripts/weather.gd")
const SaveGame := preload("res://scripts/savegame.gd")
const Settings := preload("res://scripts/settings.gd")
const PS := preload("res://scripts/play_settings.gd")
var bad := 0


func _initialize() -> void: _run.call_deferred()


func _check(what: String, ok: bool) -> void:
	bad += 0 if ok else 1
	print("TEST weather %s %s" % [what, "PASS" if ok else "FAIL"])


func _story(seed_: int, hours: float) -> Array:
	var p := Plan.new()
	p.start(seed_)
	var out: Array = []
	var t := 0.0
	while t < hours * 3600.0:
		out.append([p.kind, p.left])
		t += p.left
		p.tick(p.left)
	return out


## Until the loading screen has gone, as main.gd does it.
func _load(g: Node) -> void:
	g.load_screen.visible = true
	g.waiting_spawn = true
	for i in 2000:
		await process_frame
		if not g.waiting_spawn: break
	for i in 3: await process_frame


## Settings, Gameplay, Weather: "Changing" or "Always dry".
func _always_dry(g: Node, r: Node) -> void:
	var row: Dictionary = g.menus.Rows.rows("Gameplay", g, g.menus).filter(func(e): return e.id == "always_dry")[0]
	_check("the weather setting is there and stands at Changing", row.options == ["Changing", "Always dry"] and row.def == 0 and row.get.call() == 0 and not r.plan.dry)
	# the plan alone: a hundred hours without a drop, and the same weather as ever where it is not chosen
	var p := Plan.new()
	p.dry = true
	p.start(5)
	var seen := {}
	var t := 0.0
	while t < 360000.0:
		seen[p.kind] = true
		t += p.left
		p.tick(p.left)
	_check("always dry: clear and cloudy only", seen.size() == 2 and seen.has("clear") and seen.has("cloudy"))
	p.dry = false
	while t < 720000.0:
		seen[p.kind] = true
		t += p.left
		p.tick(p.left)
	_check("changing again: rain comes again", seen.size() > 3)
	# chosen in heavy rain: it ends by itself, nothing jumps
	r.by_itself(3)
	r.plan.kind = "heavy rain"
	r.plan.left = 300.0
	r._follow(true)
	for i in 3: await process_frame
	var w: Weather = r.weather
	var o := [w.rain, w.wet, w.pools, w.cloud]
	row.set.call(1)
	_check("always dry in the rain: the rain is told to end at once", r.plan.dry and w.target == 0.0 and Plan.RAIN[r.plan.kind] == 0.0)
	_check("... and nothing has jumped", o == [w.rain, w.wet, w.pools, w.cloud] and r.on)
	var step := 0.0
	var falls := 0.0
	var dries := 0.0
	for i in 20000:
		var a := [w.rain, w.wet, w.pools]
		w.update(0.1)
		for k in 3: step = maxf(step, a[k] - [w.rain, w.wet, w.pools][k])
		if w.rain > 0.0: falls = i * 0.1
		if w.wet > 0.0: dries = i * 0.1
	print("always dry in heavy rain: the last drop after %.0f s, the road dry after %.0f s" % [falls, dries])
	_check("... the rain stops within a minute, the road dries in minutes", falls > 20.0 and falls < 60.0 and dries > 120.0 and dries < 700.0 and step < 0.01)
	r.plan.kind = "clear"
	r._follow()
	w.cloud = 0.0
	for i in 5: await process_frame
	_check("... and then all wet things are gone", not r.on and r.mirror == null)
	# games saved in the rain, and a new one
	var wet := {"kind": "rain", "left": 200.0, "dry_left": 0.0, "turn": 0.0, "rain": 0.6, "wet": 1.0, "pools": 0.8, "cloud": 1.0}
	r.from_save(wet)
	for i in 5: await process_frame
	_check("always dry: a game saved in the rain goes on dry", not r.on and w.rain == 0.0 and w.wet == 0.0 and Plan.RAIN[r.plan.kind] == 0.0)
	_check("... and is saved dry", Plan.RAIN[SaveGame.capture(g).weather.kind] == 0.0)
	r.new_game()
	r._rehearsal = 0
	await _load(g)
	_check("always dry: the rehearsal runs and leaves nothing", r._rehearsal == -1 and not r.on and r.mirror == null and w.wet == 0.0)
	# the file: kept, and a file from before has none
	Settings._cfg = null
	PS.always_dry = false
	PS.load_all()
	_check("the setting is in the file", PS.always_dry)
	var f := ConfigFile.new()
	f.load(Settings.PATH)
	f.erase_section_key("world", "always_dry")
	f.save(Settings.PATH)
	Settings._cfg = null
	PS.load_all()
	_check("an older settings file means Changing", not PS.always_dry)
	f.set_value("world", "always_dry", "frogs")
	f.save(Settings.PATH)
	Settings._cfg = null
	PS.load_all()
	_check("a damaged one too", not PS.always_dry)
	row.set.call(0)
	_check("back to Changing", not r.plan.dry and row.get.call() == 0)
	r.from_save(wet)
	for i in 3: await process_frame
	_check("changing: the game saved in the rain has its rain", r.on and w.rain > 0.5)
	r.by_itself(3)


func _run() -> void:
	var wet := 0.0
	var all := 0.0
	var heavy := 0.0
	var spell := 0.0
	var low := 1e9
	var high := 0.0
	for e in _story(5, 1000.0):
		all += e[1]
		if Plan.RAIN[e[0]] > 0.0:
			wet += e[1]
			spell += e[1]
			if e[0] == "heavy rain": heavy += e[1]
		elif spell > 0.0:
			low = minf(low, spell)
			high = maxf(high, spell)
			spell = 0.0
	print("rain %.1f%%, heavy %.1f%% of the time, spells from %.1f to %.1f min" % [100 * wet / all, 100 * heavy / all, low / 60, high / 60])
	_check("dry about three quarters of the time", wet / all > 0.2 and wet / all < 0.3)
	_check("heavy rain is rare", heavy / all < 0.07)
	_check("rain lasts 4 to 12 minutes", low >= 239.0 and high <= 721.0)
	_check("a seed gives the same weather again", str(_story(7, 20.0)) == str(_story(7, 20.0)) and str(_story(7, 20.0)) != str(_story(8, 20.0)))
	var early := 1e9
	for s in range(1, 200):
		var t := 0.0
		for e in _story(s, 1.0):
			if Plan.RAIN[e[0]] > 0.0: break
			t += e[1]
		early = minf(early, t)
	_check("no rain in the first five minutes", early >= 299.0)

	# from clear to rain and back, a tenth of a second at a time
	var w := Weather.new()
	var step := 0.0
	var at := {}
	w.target = 0.6
	for i in 30000:
		if i == 6000: w.target = 0.0
		var o := [w.cloud, w.rain, w.wet, w.pools]
		w.update(0.1)
		var n := [w.cloud, w.rain, w.wet, w.pools]
		for k in 4:
			step = maxf(step, absf(n[k] - o[k]))
			if not at.has(k) and n[k] >= 0.3: at[k] = i * 0.1
			if i > 6000 and not at.has(k + 10) and n[k] <= 0.01: at[k + 10] = i * 0.1 - 600.0
	print("reaches 0.3: cloud %.0f s, drops %.0f s, road %.0f s; gone after: drops %.0f s, cloud %.0f s, road %.0f s, puddles %.0f s" % [at[0], at[1], at[2], at[11], at[10], at[12], at[13]])
	_check("sky first, then drops, then the road", at[0] < at[1] and at[1] < at[2])
	_check("the road dries slowly afterwards", at[12] > 300.0 and at[13] >= at[12])
	_check("nothing jumps", step < 0.01)

	var g: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.autotest = true
	g.daynight.frozen = true
	g.menu.visible = false
	g.playing = true
	await g._spawn_at(Vector2(2136, 480))
	var r: Node = g.rain
	_check("a test run stays dry", not r.auto and not r.may_auto and not r.on and not r.grey)
	_check("a dry run saves no weather", SaveGame.capture(g).weather.kind == "")
	# the first loading screen of a real start: a new game, the rehearsal, then a Continue on a drying road
	r.may_auto = true
	r.auto = true
	r._seed = 3
	r._was_playing = false
	g.load_screen.visible = true
	await _load(g)
	_check("a new game starts dry and clear", r.plan.kind == "clear" and r.plan.left + r.plan.dry_left >= 299.0 and not r.on and not r.grey and r.weather.wet == 0.0)
	_check("the rehearsal has run and left nothing", r._rehearsal == -1 and r.mirror == null and not r._mine and r._tiles.is_empty())
	var dry := {"kind": "clear", "left": 200.0, "dry_left": 600.0, "turn": 0.0, "rain": 0.0, "wet": 0.6, "pools": 0.8, "cloud": 0.3}
	for before in 2:                 # the save read before the rehearsal, and in the middle of it
		r._end()
		r._rehearsal = 0
		if before == 0: r.from_save(dry)
		else:
			g.waiting_spawn = true
			r.rehearsed()
			r.from_save(dry)
		await _load(g)
		_check("Continue on a drying road keeps it wet (%d)" % before, r._rehearsal == -1 and r.on and r.weather.wet > 0.55 and r.weather.pools > 0.75 and r.plan.kind == "clear")
	# another place without a new game: the weather goes on
	await g._spawn_at(Vector2(2380, 900))
	_check("travelling leaves the weather alone", r.weather.wet > 0.5)
	# reflections on a wet road: High none, stepping down none, Ultra its own; the player's own choice wins
	var want: Array = []
	for q in [2, 1, 0, 3, 2]:
		g.quality = q
		g._apply_quality()
		await process_frame
		await process_frame
		want.append(g.env.ssr_enabled)
	_check("reflections by preset while wet %s" % str(want), want == [false, false, false, true, false])
	r._end()
	_check("reflections back when High is dry", g.env.ssr_enabled == r._reflections())
	r._follow(true)
	r.now(1.0)
	r.auto = true
	for i in 3: await process_frame
	var low_haze: float = g.env.fog_depth_end
	g.aerial_open(Vector2(2380, 900))
	for i in 3: await process_frame
	_check("the view from above keeps its own haze", g.env.fog_depth_begin >= 300.0 and not r.fall.visible)
	g.aerial_close()
	for i in 3: await process_frame
	_check("and the rain's haze is back below", absf(g.env.fog_depth_end - low_haze) < 5.0)
	r._sky(0.0)
	r.sheltered = 1.0
	r._shelter_t = 99.0
	for i in 20: r._sky(0.1)
	_check("no grey haze in a tunnel", is_equal_approx(g.env.fog_depth_end, r._dry_fog.y))
	r._shelter_t = 0.0
	r.new_game()
	_check("a new story after rain starts dry", not r.on and not r.grey and r.plan.kind == "clear")
	r.by_itself(3)
	r.plan.kind = "cloudy"
	r._follow()
	for i in 20: await process_frame
	_check("cloudy makes no wet things", r.grey and not r.on and r.mirror == null)
	r.plan.kind = "rain"
	r.plan.left = 200.0
	r._follow(true)
	for i in 5: await process_frame
	_check("rain by the plan", r.on and r.weather.rain > 0.55 and r.weather.wet > 0.9)
	var d: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(g)))
	var h := float(g.daynight.hour)
	g.daynight.set_hour(4.0)
	for i in 3: await process_frame
	_check("at night the mirror has no sky", r.mirror.sky == Color.BLACK)
	_check("changing the hour leaves the weather alone", r.weather.rain > 0.55 and r.plan.kind == "rain")
	g.daynight.set_hour(13.0)
	for i in 3: await process_frame
	_check("by day the road mirrors a grey sky", r.mirror.sky.r > 0.3 and absf(r.mirror.sky.b - r.mirror.sky.r) < 0.1)
	g.daynight.set_hour(h)
	r._end()
	r.plan.kind = "clear"
	r.from_save(SaveGame.upgrade(d).weather)
	_check("a saved game brings its rain back at once", r.on and r.plan.kind == "rain" and absf(r.weather.rain - 0.6) < 0.05 and r.weather.wet > 0.9 and r.plan.left < 201.0 and r.plan.left > 190.0)
	var old: Dictionary = d.duplicate(true)
	old.erase("weather")
	r.from_save(SaveGame.upgrade(old).weather)
	await process_frame
	await process_frame
	_check("an older save starts dry and clear", not r.on and r.weather.rain == 0.0 and r.weather.cloud == 0.0 and r.auto)
	var broken: Dictionary = d.duplicate(true)
	broken.weather = {"kind": "frogs", "left": "x"}
	r.from_save(SaveGame.upgrade(broken).weather)
	_check("a damaged save does no harm", not r.on and Plan.RAIN.has(r.plan.kind))
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F9
	key.pressed = true
	_check("F9 is off for players", not r.test_keys and not r.keys_wanted(PackedStringArray(["--quality=2"]), false))
	_check("F9 is on with --test-keys or from the editor", r.keys_wanted(PackedStringArray(["--test-keys"]), false) and r.keys_wanted(PackedStringArray(), true))
	var before_msg: String = g.msg_lbl.text
	var before_t: float = r.weather.target
	for i in 4: r._unhandled_key_input(key)
	_check("without it F9 does nothing and shows nothing", r.auto and r.weather.target == before_t and g.msg_lbl.text == before_msg)
	_check("and the save has the weather", SaveGame.capture(g).weather.kind == r.plan.kind)
	r.test_keys = true
	r._unhandled_key_input(key)
	_check("weather by hand is saved too", SaveGame.capture(g).weather.kind == r.plan.kind and not r.auto)
	var f9: bool = not r.auto and is_equal_approx(r.weather.target, 0.3)
	r.plan.left = 0.0
	for i in 5: await process_frame
	_check("F9 wins over the plan", f9 and is_equal_approx(r.weather.target, 0.3))
	for i in 3: r._unhandled_key_input(key)
	_check("after heavy rain F9 gives back to the plan", r.auto)
	await _always_dry(g, r)
	r.auto = false
	r.now(0.0)
	await process_frame
	_check("dry again, everything is taken away", not r.on and not r.grey and r.mirror == null)
	print("TEST weather %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad > 0 else 0)
