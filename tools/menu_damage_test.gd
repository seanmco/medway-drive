extends SceneTree
## Damaged settings and save files: the menu opens all the same, every screen of it, and without a script error.
## Headless, with an APPDATA of its own that is EMPTIED OF THE GAME'S FILES each time, one kind of damage a run:
##   godot --headless --path . --script res://tools/menu_damage_test.gd -- --kind=types|text|lists|saves|slots|junk|empty
##   --main=<file>   another main.gd (an older release, to compare): only counts its errors
##   --play          also goes on with Continue, if the menu offers it

const Settings = preload("res://scripts/settings.gd")
const SaveGame = preload("res://scripts/savegame.gd")

const TYPES := "[graphics]\npreset=\"high\"\nshadows=\"x\"\nfps_limit=[1, 2]\nbrightness=\"abc\"\nscale=99\naa=-4\nview={}\nshow_fps=\"yes\"\n[car]\nstyle=\"civic\"\npaint=9\n[gameplay]\ncam_distance=nan\nfov=\"wide\"\ndriving_help=77\ntorch_battery=\"no\"\nrandom_start=[]\nstill_menu={}\nreduce_flashes=\"x\"\n[accessibility]\nbig_text=99\ncolours=-3\n[controls]\npad_horn=7\npad_jump=[[\"b\"], [\"a\", 1], 5]\nmouse_speed=inf\nhorn=\"q\"\ndeadzone=0.12\n[display]\nmode=9\nresolution=\"huge\"\nvsync=true\n[world]\nstart_hour=\"noon\"\nday_minutes=-5\npedestrians=\"many\"\nblood=\"red\"\n[meta]\nversion=2\n"
const LISTS := "[graphics]\npreset=[2]\nfps_limit={}\nbrightness=[]\ntrees={\"a\": 1}\n[car]\nstyle=[\"civic\"]\npaint={}\n[sound]\nMaster=[]\nMusic={}\nSFX=[1]\nVoices=nan\nAmbience=null\nmute_unfocused=[]\n[story]\nsubtitles={}\nsubtitle_size=[2]\n[controls]\ndeadzone={}\nhorn={}\naccelerate=[{}, []]\npad_horn=[[\"b\", {}], [\"a\", [], 1]]\n[display]\nmode=[1]\nresolution=[1600, 900]\nvsync={}\n[world]\nstart_hour={}\nday_minutes=[]\npedestrians={}\nblood=[]\n[meta]\nversion={}\n"
const TEXT := "[graphics]\npreset=99\n[car]\nstyle=5\npaint=\"red\"\n[sound]\nMaster=\"loud\"\nMusic=-3\nmute_unfocused=\"x\"\n[story]\nsubtitles=\"x\"\nsubtitle_size=\"x\"\n[controls]\ndeadzone=\"x\"\naccelerate=\"w\"\n[display]\nmode=\"x\"\nresolution=5\nvsync=\"x\"\n[meta]\nversion=\"two\"\n"
const BAD_SAVE := "{\"version\":\"x\",\"place\":{\"x\":null,\"y\":[],\"z\":\"a\",\"yaw\":null,\"name\":null},\"car\":{\"style\":[],\"paint\":[\"a\",[],null],\"damage\":{},\"mods\":{\"turbo_stage\":\"lots\"}},\"hour\":\"late\",\"money\":null,\"story\":{\"slot\":[],\"mission\":\"x\",\"done\":5},\"weapons\":{\"current\":{},\"inv\":{\"pistol\":[]}},\"inventory\":7,\"trials\":[1]}"
const BAD_SLOT := "{\"mission\":null,\"money\":[],\"checkpoint\":{},\"garage\":[],\"side\":3,\"done\":{},\"time\":null,\"version\":[]}"


class Ears extends Logger:
	var said := {}
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _bt: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_SCRIPT:
			var k := "%s at %s:%d %s" % [rationale if rationale != "" else code, file.get_file(), line, function]
			said[k] = int(said.get(k, 0)) + 1
	func _log_message(_message: String, _error: bool) -> void: pass


var ears := Ears.new()
var g: Node3D
var m: CanvasLayer
var good := 0
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k): return a.substr(k.length() + 3)
	return ""


func ok(what: bool, name: String) -> void:
	if what: good += 1
	else:
		bad += 1
		print("FAIL ", name)


func put(name: String, t: String) -> void:
	var f := FileAccess.open("user://" + name, FileAccess.WRITE)
	f.store_string(t)
	f.close()


func _run() -> void:
	var kind := _arg("kind")
	for n in ["settings.cfg", "game_save.json", "game_save.json.bak", "story_1.json", "story_2.json", "story_3.json"]:
		if FileAccess.file_exists("user://" + n): DirAccess.remove_absolute("user://" + n)
	match kind:
		"types": put("settings.cfg", TYPES)
		"lists": put("settings.cfg", LISTS)
		"text": put("settings.cfg", TEXT)
		"saves": put("game_save.json", BAD_SAVE)
		"slots":
			for i in 3: put("story_%d.json" % (i + 1), [BAD_SLOT, "[]", "{\"mission\": 4, \"mon"][i])
		"empty":
			for n in ["settings.cfg", "game_save.json", "story_1.json"]: put(n, "")
		"junk":
			for n in ["settings.cfg", "game_save.json", "story_1.json"]: put(n, "\u0001\u0002 [[[ = {{ \"\"\" ]] = = \n[car\nstyle=\n")
	OS.add_logger(ears)
	AudioServer.set_bus_mute(0, true)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	if _arg("main") != "":
		var sc = load(_arg("main"))
		g.set_script(sc)
	root.add_child(g)
	root.size = Vector2i(1600, 900)
	for i in 8: await process_frame
	if _arg("main") != "":
		_say(kind + ", the other main.gd, start")
		if "--play" in OS.get_cmdline_user_args():
			ears.said.clear()
			if kind == "slots": g._start_story(1, false)
			else: g._continue_game()
			var t1 := Time.get_ticks_msec()
			while g.waiting_spawn and Time.get_ticks_msec() - t1 < 200000: await process_frame
			for i in 60: await physics_frame
			_say("%s, the other main.gd, going on (playing %s)" % [kind, g.playing])
		quit()
		return
	m = g.menus
	ok(m != null and m.screen == "start" and m.root.visible and m.focused() != null, "the start menu is open")
	for id in ["free", "story", "settings", "credits", "exit"]: ok(m._parts.has(id), "with " + id)
	for s in ["car", "place", "story", "credits", "settings"]:
		m.open_start()
		m.show_screen(s)
		for i in 3: await process_frame
		ok(m.screen == s and m.focused() != null and m._parts.has("done"), "the screen %s is whole" % s)
	for t in 5:
		m._open_tab(t)
		await process_frame
		var rows: Array = m._rows
		ok(rows.size() > 3 and m._parts.has("row_%d" % (rows.size() - 1)), "tab %s is whole" % m.Rows.TABS[t])
		for i in rows.size():
			var r: Dictionary = rows[i]
			if not r.has("get"): continue
			var v = r.get.call()
			ok((v is int or v is float or v is bool) and is_finite(float(v)), "%s has a value (%s)" % [r.text, v])
			if r.type == "slider": ok(float(v) >= r.lo - 0.001 and float(v) <= r.hi + 0.001, "%s is within its slider (%s)" % [r.text, v])
	if kind in ["types", "lists", "text"]:
		ok(g.quality >= 0 and g.quality < 4 and g.daynight.day_minutes >= 0.0 and is_finite(g.daynight.hour) and g.env.adjustment_brightness > 0.69, "what is in force is sound: %d %s %s %s" % [g.quality, g.daynight.day_minutes, g.daynight.hour, g.env.adjustment_brightness])
		for a in m.Controls.ACTIONS: ok(InputMap.has_action(a[0]), "the control %s is there" % a[0])
		ok(m.Controls.key_name("horn") == "H" and m.Controls.key_name("accelerate") == "W", "with its key")
	_say(kind + ", every screen")
	ok(ears.said.is_empty(), "no script error with damaged files")
	if "--play" in OS.get_cmdline_user_args():
		m.open_start()
		ears.said.clear()
		if m._parts.has("continue"): m.continue_game()
		else: m.start_story(1, false)
		var t0 := Time.get_ticks_msec()
		while g.waiting_spawn and Time.get_ticks_msec() - t0 < 200000: await process_frame
		for i in 60: await physics_frame
		ok(g.playing and not g.waiting_spawn, "and the game goes on from there")
		_say(kind + ", going on")
		ok(ears.said.is_empty(), "no script error going on")
	print("MENU DAMAGE TEST %s: %d checks, %d FAILED" % [kind, good + bad, bad])
	quit(1 if bad > 0 else 0)


func _say(what: String) -> void:
	print("SCRIPT ERRORS (%s): %d kinds" % [what, ears.said.size()])
	for k in ears.said: print("   %d x %s" % [ears.said[k], k])
