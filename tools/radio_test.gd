extends SceneTree
## The radio (2.9.0, scripts/audio/radio.gd) in the whole running game: the table, which stations show, songs in random order,
## the gap, stations that run on, the keys and the gamepad, the wheel, the player's own files with broken ones among them,
## "No swearing", quieter while people talk, saves old and new, the credits, and what loading and a frame cost. It makes its own
## songs (tones, by ffmpeg) in user://radio_test and never touches data/radio.json. Needs an APPDATA of its own.
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . --script res://tools/radio_test.gd
##   ... -- --break     the radio gets no frames: to see that the checks can fail
## Songs run in real time here, whatever --fixed-fps says: that is why it waits by the clock.

const SaveGame = preload("res://scripts/savegame.gd")
const Settings = preload("res://scripts/settings.gd")
const Controls = preload("res://scripts/controls.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")
const Radio = preload("res://scripts/audio/radio.gd")
const DIR := "user://radio_test/"
const KINDS := ["indie rock", "rock", "pop", "grime", "rap", "blues", "modern blues", "reggae"]

var g
var r
var bad := 0
var n := 0
var broken := false
var heard: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(what: String, good: bool, more := "") -> void:
	n += 1
	if not good: bad += 1
	print("  ", "PASS  " if good else "FAIL  ", what, ("" if more == "" else "   (%s)" % more))


func frames(k: int) -> void:
	for i in k: await process_frame


func until(f: Callable, secs := 6.0) -> bool:
	var t := Time.get_ticks_msec()
	while not f.call():
		if Time.get_ticks_msec() - t > (400.0 if broken else secs * 1000.0): return false
		await process_frame
	return true


func send(e: InputEvent, down: bool) -> void:
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func key(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	send(e, down)


func pad(b: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	send(e, down)


func stick(x: float, y: float) -> void:
	for a in [[JOY_AXIS_RIGHT_X, x], [JOY_AXIS_RIGHT_Y, y]]:
		var e := InputEventJoypadMotion.new()
		e.axis = a[0]
		e.axis_value = a[1]
		Input.parse_input_event(e)
	Input.flush_buffered_events()


func mouse(v: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = v
	e.position = Vector2(400, 300)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func tap(k: int) -> void:
	key(k, true)
	await frames(3)
	key(k, false)
	await frames(3)


func at(id: String) -> int:
	for i in r.stations.size():
		if r.stations[i].id == id: return i
	return -1


func song() -> String:
	return String(r.stations[r.station].song().get("title", "")) if r.station >= 0 else ""


func playing() -> bool:
	return r.state == r.PLAYING and r.player.playing


func tone(name: String, hz: int, secs: float, how: Array) -> void:
	var args := ["-y", "-loglevel", "error", "-f", "lavfi", "-i", "sine=frequency=%d:duration=%s" % [hz, secs], "-ac", "2"]
	args.append_array(how)
	args.append(ProjectSettings.globalize_path(name))
	OS.execute("ffmpeg", args)


func store(path: String, b: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()


func clear_dir(d: String) -> void:
	for f in DirAccess.get_files_at(d): DirAccess.remove_absolute(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		clear_dir(d.path_join(s))
		DirAccess.remove_absolute(d.path_join(s))


const OGG := ["-c:a", "libvorbis", "-q:a", "3"]
const MP3 := ["-c:a", "libmp3lame", "-b:a", "192k"]

func _make() -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	for i in 6: tone(DIR + "a%d.ogg" % i, 200 + i * 40, 2.5, OGG)
	for i in 3: tone(DIR + "b%d.mp3" % i, 300 + i * 40, 2.5, MP3)
	tone(DIR + "long.ogg", 220, 240.0, OGG)
	tone(DIR + "long.mp3", 220, 240.0, MP3)
	store(DIR + "broken.ogg", "This is not music at all. ".repeat(40).to_utf8_buffer())
	var rows := []
	var sg := func(file: String, t: String, more := {}) -> Dictionary:
		return {"file": file, "title": t, "artist": "The Test Tones", "licence": "CC0", "link": "https://example.org/" + file, "explicit": false}.merged(more, true)
	rows.append({"id": "t_rock", "name": "Test Rock", "frequency": "101.1", "kind": "rock", "songs": range(6).map(func(i): return sg.call("a%d.ogg" % i, "Rock %d" % i))})
	rows.append({"id": "t_empty", "name": "Nothing", "frequency": "102.1", "kind": "pop", "songs": []})
	rows.append({"id": "t_lost", "name": "Lost", "frequency": "102.2", "kind": "pop", "songs": [sg.call("not_there.ogg", "Lost")]})
	rows.append({"id": "t_grime", "name": "Test Grime", "frequency": "103.1", "kind": "grime", "songs": [sg.call("b0.mp3", "Clean"), sg.call("b1.mp3", "Rude", {"explicit": true}), sg.call("b2.mp3", "Clean too")]})
	rows.append({"id": "t_rude", "name": "Only Rude", "frequency": "104.1", "kind": "rap", "songs": [sg.call("b1.mp3", "Rude", {"explicit": true})]})
	rows.append({"id": "t_broken", "name": "Broken", "frequency": "105.1", "kind": "blues", "songs": [sg.call("broken.ogg", "Broken")]})
	rows.append({"id": "t_long", "name": "Long", "frequency": "106.1", "kind": "blues", "songs": [sg.call("long.ogg", "Long one", {"seconds": 240.0}), sg.call("long.mp3", "Long two", {"seconds": 240.0})]})
	store(DIR + "radio.json", JSON.stringify({"stations": rows}).to_utf8_buffer())
	return FileAccess.file_exists(DIR + "a5.ogg") and FileAccess.file_exists(DIR + "b2.mp3") and FileAccess.file_exists(DIR + "long.mp3")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	SaveGame.path = "user://radio_test_save.json"
	Settings.slot_prefix = "user://radio_test_slot"
	broken = "--break" in OS.get_cmdline_user_args()
	_shipped()
	check("the test's own songs are made (ffmpeg)", _make())
	check("the three composed stations are gone for players", not Radio.composed)
	Radio.composed = true      # the tests below still use them
	Radio.table = DIR + "radio.json"
	Radio.songs_dir = DIR
	Radio.my_dir = DIR + "mine"
	DirAccess.make_dir_recursive_absolute(Radio.my_dir)
	clear_dir(Radio.my_dir)
	DirAccess.remove_absolute(Radio.my_dir)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await frames(10)
	g.autotest = true
	g.load_r = 1000.0
	g.unload_r = 1500.0
	g.traffic.max_cars = 0
	g.wanted.enabled = false
	g._police_on(false)
	g._street_events_off()
	g.menu.visible = false
	g.hud.visible = true
	while not g.nav.ready: await process_frame
	g.playing = true
	r = g.audio.radio
	check("off until a station is picked", r.station == -1)
	if broken: g.audio.set_process(false)
	await g._spawn_at(g.spot_at(0))
	await frames(5)
	PlaySettings.put("no_swearing", true, g)
	await _stations()
	await _songs()
	await _runs_on()
	await _keys()
	await _wheel()
	await _swearing()
	await _my_music()
	await _talk()
	await _vehicles()
	await _saves()
	_credits()
	await _cost()
	print("TEST radio %s: %d checks, %d failed" % ["PASS" if bad == 0 else "FAIL", n, bad])
	SaveGame.delete_save()
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad else 0)


## data/radio.json as it ships: whatever songs are in it must be complete and there.
func _shipped() -> void:
	print("== the table that ships ==")
	var rows: Array = Radio.read_table()
	check("eight stations, one of each kind", rows.map(func(x): return x.get("kind")) == KINDS, str(rows.map(func(x): return x.get("kind"))))
	var ids := {}
	var freqs := {}
	var poor := []
	var songs := 0
	for x: Dictionary in rows:
		ids[x.id] = 1
		freqs[x.frequency] = 1
		for s: Dictionary in Radio.songs_of(x):
			songs += 1
			for k in ["file", "title", "artist", "licence", "link"]:
				if not s.get(k) is String or s[k] == "": poor.append("%s: no %s" % [s.get("file", "?"), k])
			if not s.get("explicit") is bool: poor.append("%s: explicit true or false?" % s.get("file", "?"))
			if not s.get("seconds") is float: poor.append("%s: no seconds" % s.get("file", "?"))
			if not ResourceLoader.exists("res://assets/audio/radio/" + str(s.get("file", ""))): poor.append("%s: not there, or not imported" % s.get("file", "?"))
	check("names and frequencies of their own", ids.size() == 8 and freqs.size() == 8 and rows.all(func(x): return x.name != ""))
	check("every song has its file, title, artist, licence, link, length and mark", poor.is_empty(), "%d songs %s" % [songs, poor])
	check("the table goes into the game's package", FileAccess.get_file_as_string("res://export_presets.cfg").contains("data/radio.json"))


func _stations() -> void:
	print("== stations ==")
	check("the three of before are first and show", r.shown(0) and r.shown(1) and r.shown(2) and r.title(0).begins_with("Tideline 97.3") and r.title(2).begins_with("Hulk Beats 88.6"))
	check("one with songs shows", r.shown(at("t_rock")) and r.shown(at("t_grime")))
	check("one without songs does not", not r.shown(at("t_empty")))
	check("nor one whose files are missing", not r.shown(at("t_lost")))
	check("nor My music while the folder is empty", not r.shown(at("my_music")))
	await until(func(): return r.scanned)
	check("the folder for My music is made", DirAccess.dir_exists_absolute(Radio.my_dir))
	check("in the car the radio is on", r.in_vehicle)
	r.set_station(0)
	await frames(2)
	check("a station of before plays its loop", r.player.playing and r.player.stream == r.streams[0])
	var seen := []
	for i in 12:
		r.next_station()
		seen.append("off" if r.station < 0 else r.stations[r.station].id)
		if r.station < 0: break
	check("one after the other, then off", seen == ["own_1", "own_2", "t_rock", "t_grime", "t_broken", "t_long", "off"], str(seen))


func _songs() -> void:
	print("== songs ==")
	r.set_station(at("t_rock"))
	check("it says so at once", r.ui.box.visible and r.ui.words[0].text == "Test Rock 101.1")
	check("a song plays", await until(playing))
	check("title and artist on the screen", r.ui.words[1].text == song() and song().begins_with("Rock") and r.ui.words[2].text == "The Test Tones", r.ui.words[1].text)
	check("on the Music bus", r.player.bus == &"Music")
	heard.clear()
	var gaps := 0
	var was := ""
	var t := Time.get_ticks_msec()
	while heard.size() < 9 and Time.get_ticks_msec() - t < (500 if broken else 45000):
		await process_frame
		if r.state == r.WAITING and was != "gap":
			gaps += 1
			was = "gap"
		elif playing() and was != "on":
			heard.append(song())
			was = "on"
	check("songs follow by themselves, with a gap between", heard.size() == 9 and gaps >= 8, "%d songs, %d gaps" % [heard.size(), gaps])
	var near := 99
	for i in heard.size():
		for k in range(i + 1, heard.size()):
			if heard[i] == heard[k]: near = mini(near, k - i)
	check("none comes again within half the station", near >= 4 and heard.size() > 1, "%d apart: %s" % [near, heard])
	# the same over very many
	var s = Radio.Station.new()
	for i in 20: s.songs.append({"file": "", "title": str(i), "explicit": false, "bad": false, "seconds": 9.0})
	r._deal(s)
	var last := {}
	var count := {}
	near = 99
	for i in 2000:
		var x: int = s.order[s.at]
		if last.has(x): near = mini(near, i - int(last[x]))
		last[x] = i
		count[x] = int(count.get(x, 0)) + 1
		r._step(s)
	check("2000 songs of a station of 20", near >= 11 and count.size() == 20 and count.values().min() == 100, "%d apart at least, each %d to %d times" % [near, count.values().min(), count.values().max()])
	# a file that cannot be read
	r.set_station(at("t_broken"))
	check("a station of broken files is left for the next, without a crash", await until(func(): return r.station == at("t_long")) and not r.shown(at("t_broken")))


func _runs_on() -> void:
	print("== stations run on ==")
	var l: Dictionary = {}
	r.set_station(at("t_long"))
	await until(playing)
	l = r.stations[r.station].song()
	r.stations[r.station].pos = 20.0
	r._load()
	await until(playing)
	check("joined in the middle", r.player.get_playback_position() > 18.0 and r.player.get_playback_position() < 24.0, "%.1f s" % r.player.get_playback_position())
	r.set_station(0)
	r._clock += 60.0
	r.set_station(at("t_long"))
	await until(playing)
	check("a minute later it is a minute on", song() == l.get("title") and absf(r.player.get_playback_position() - 81.0) < 5.0, "%.1f s" % r.player.get_playback_position())
	r.set_in_vehicle(false)
	check("outside the car it is off", not r.player.playing)
	r._clock += 200.0
	r.set_in_vehicle(true)
	await until(playing)
	check("longer away: the next song", song() != l.get("title") and r.player.get_playback_position() > 30.0, "%s %.1f s" % [song(), r.player.get_playback_position()])
	paused = true
	await frames(30)
	var p: float = r.player.get_playback_position()
	OS.delay_msec(300)
	await frames(10)
	var q: float = r.player.get_playback_position()
	paused = false
	check("the game paused: the song waits", absf(p - q) < 0.1, "%.2f, %.2f" % [p, q])
	check("and goes on", await until(func(): return playing() and r.player.get_playback_position() > q + 0.2))


func _keys() -> void:
	print("== keys ==")
	check("full stop and comma are the songs, N the station", Controls.row("radio_next_song")[2] == [KEY_PERIOD] and Controls.row("radio_prev_song")[2] == [KEY_COMMA] and Controls.row("radio")[2] == [KEY_N] and Controls.row("radio")[4] == [JOY_BUTTON_DPAD_LEFT])
	var clash := []
	for a in Controls.ACTIONS:
		if not String(a[0]).begins_with("radio"): continue
		for b in Controls.ACTIONS:
			if not Controls.clash(a[0], b[0]): continue
			for c in [2, 3, 4]:
				for x in a[c]:
					if x in b[c]: clash.append("%s/%s" % [a[0], b[0]])
	check("none of them is another's", clash.is_empty(), str(clash))
	r.set_station(0)
	await tap(KEY_N)
	check("N tapped: next station", r.station == 1)
	pad(JOY_BUTTON_DPAD_LEFT, true)
	await frames(3)
	pad(JOY_BUTTON_DPAD_LEFT, false)
	await frames(3)
	check("the gamepad's left arrow too", r.station == 2)
	r.set_station(at("t_rock"))
	await until(playing)
	var one := song()
	await tap(KEY_PERIOD)
	await until(playing)
	var two := song()
	check("full stop: another song", two != one, "%s, %s" % [one, two])
	check("from its beginning", r.player.get_playback_position() < 1.0)
	await tap(KEY_COMMA)
	await until(playing)
	check("comma: the one before", song() == one and one != two)
	r.set_station(0)
	await tap(KEY_PERIOD)
	check("a station of one loop has no other song, and plays on", r.station == 0 and r.player.playing)
	g.toggle_big_map()
	await tap(KEY_N)
	check("not with the map open, where a name may be typed", r.station == 0)
	g.toggle_big_map()
	g.aerial = true
	await tap(KEY_N)
	g.aerial = false
	check("not in the aerial view, where N is north", r.station == 0)


func _wheel() -> void:
	print("== the wheel ==")
	r.set_station(0)
	key(KEY_N, true)
	check("N held opens it", await until(func(): return r.wheel_open) and r.ui.wheel.visible)
	check("off and every station that shows", r.slots.size() == 7 and r.slots.has(-1) and not r.slots.has(at("t_empty")), str(r.slots))
	check("it begins at what is on", r.slots[r.slot] == 0 if not r.slots.is_empty() else false)
	var k: int = r.slots.find(at("t_grime"))
	for i in 6: mouse(Vector2.from_angle(r.slot_angle(k)) * 20.0 if k >= 0 else Vector2.ZERO)
	await frames(2)
	check("pointed at with the mouse", r.slot == k)
	check("nothing changes until it is let go", r.station == 0)
	key(KEY_N, false)
	await frames(3)
	check("let go: that station", r.station == at("t_grime") and not r.wheel_open and not r.ui.wheel.visible)
	# the gamepad
	await until(playing)
	pad(JOY_BUTTON_DPAD_LEFT, true)
	await until(func(): return r.wheel_open)
	var was := song()
	var job: Variant = g.missions.active.duplicate()
	g.car_weapons.fit_from({"gun": 2, "ammo": 360})
	await frames(20)
	pad(JOY_BUTTON_RIGHT_SHOULDER, true)
	await frames(20)
	check("the roof gun waits while the wheel is open", r.wheel_open and g.car_aim.active and not g.car_weapons.trigger)
	pad(JOY_BUTTON_RIGHT_SHOULDER, false)
	await frames(2)
	g.car_weapons.fit_from({})
	await until(playing)
	check("the right shoulder button is the next song", song() != was)
	pad(JOY_BUTTON_LEFT_SHOULDER, true)
	await frames(2)
	pad(JOY_BUTTON_LEFT_SHOULDER, false)
	await until(playing)
	check("the left one the song before, and starts no job", song() == was and g.missions.active == job and was != "")
	stick(0.0, 1.0)
	await frames(3)
	check("the right stick points: down is off", not r.slots.is_empty() and r.slots[r.slot] == -1)
	pad(JOY_BUTTON_DPAD_LEFT, false)
	stick(0.0, 0.0)
	await frames(3)
	check("off", r.station == -1 and not r.player.playing)
	# shut without choosing
	r.set_station(1)
	key(KEY_N, true)
	await until(func(): return r.wheel_open)
	r.slot = 0
	paused = true
	await frames(2)
	check("a pause shuts it", not r.wheel_open)
	key(KEY_N, false)
	paused = false
	await frames(4)
	check("and changes nothing", r.station == 1)
	key(KEY_N, true)
	var opened: bool = await until(func(): return r.wheel_open)
	r.set_in_vehicle(false)
	check("getting out shuts it", opened and not r.wheel_open)
	key(KEY_N, false)
	await frames(4)
	check("the radio comes on again in the car", r.station == 1 and r.in_vehicle)
	key(KEY_N, true)
	await until(func(): return r.wheel_open)
	key(KEY_I, true)
	await frames(2)
	key(KEY_I, false)
	check("the inventory does not open on top of it", r.wheel_open and not g.inventory.is_open())
	key(KEY_N, false)
	await frames(4)


func _swearing() -> void:
	print("== no swearing ==")
	check("off from the start", PlaySettings.standard("no_swearing") == false)
	PlaySettings.put("no_swearing", true, g)
	check("a station of nothing else does not show", not r.shown(at("t_rude")))
	r.set_station(at("t_grime"))
	var all := {}
	for i in 12:
		await until(playing)
		all[song()] = 1
		r.next_song()
	check("the marked song never comes", all.size() == 2 and not all.has("Rude"), str(all.keys()))
	var row: Dictionary = g.menus.Rows.rows("Sound", g, g.menus).filter(func(x): return x.id == "no_swearing")[0]
	row.set.call(0)
	check("switched off in the settings", not PlaySettings.no_swearing and Settings.cfg().get_value("gameplay", "no_swearing") == false)
	check("now that station shows", r.shown(at("t_rude")))
	all.clear()
	for i in 12:
		await until(playing)
		all[song()] = 1
		r.next_song()
	check("and the song comes", all.size() == 3, str(all.keys()))
	r.set_station(at("t_rude"))
	check("it plays", await until(playing) and song() == "Rude")
	row.set.call(1)
	check("switched on while it plays: gone at once", r.station != at("t_rude") and song() != "Rude")


func _my_music() -> void:
	print("== my music ==")
	var d: String = Radio.my_dir
	DirAccess.make_dir_recursive_absolute(d + "/An album")
	tone(d + "/The Band - A Song.mp3", 400, 2.5, MP3)
	tone(d + "/An album/second_song.ogg", 440, 2.5, OGG)
	tone(d + "/third.wav", 480, 2.5, ["-c:a", "pcm_s16le"])
	tone(d + "/fourth.WAV", 480, 2.5, ["-c:a", "pcm_s24le"])
	var good := {"A Song": 1, "second song": 1, "third": 1, "fourth": 1}
	# not music, or not music this game can play
	tone(d + "/opus.ogg", 300, 2.0, ["-c:a", "libopus"])
	tone(d + "/adpcm.wav", 300, 2.0, ["-c:a", "adpcm_ms"])
	store(d + "/notes.txt", "hello".to_utf8_buffer())
	store(d + "/empty.mp3", PackedByteArray())
	store(d + "/text.mp3", "words ".repeat(200).to_utf8_buffer())
	var junk := PackedByteArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 20000: junk.append(rng.randi() & 255)
	store(d + "/junk.wav", junk)
	store(d + "/id3junk.mp3", "ID3".to_utf8_buffer() + junk)
	var b := FileAccess.get_file_as_bytes(d + "/An album/second_song.ogg")
	store(d + "/headonly.ogg", b.slice(0, 260) + junk)
	var cut := b.slice(0, b.size() / 2)
	store(d + "/cut.ogg", cut)
	var spoiled := b.duplicate()
	for i in range(5000, spoiled.size(), 7): spoiled[i] = junk[i % junk.size()]
	store(d + "/spoiled.ogg", spoiled)
	var w := FileAccess.get_file_as_bytes(d + "/third.wav")
	store(d + "/cut.wav", w.slice(0, w.size() / 2))
	var huge := w.duplicate()
	for i in range(40, 44): huge[i] = 255
	huge.encode_u32(4, 0xFFFFFFFF)
	store(d + "/huge.wav", huge)
	var m := FileAccess.get_file_as_bytes(d + "/The Band - A Song.mp3")
	store(d + "/cut.mp3", m.slice(0, m.size() / 2))
	store(d + "/really_an_mp3.ogg", m)
	r.look_for_files()
	var me := at("my_music")
	check("the folder is found to have music", await until(func(): return r.shown(me) and r._scan == null))
	var files: Array = r.stations[me].songs.map(func(s): return String(s.file).get_file())
	check("what is not music is not in the list", not ["notes.txt", "empty.mp3", "text.mp3", "junk.wav", "opus.ogg", "adpcm.wav", "huge.wav", "cut.wav"].any(func(x): return x in files), str(files))
	r.set_station(me)
	var got := {}
	for i in 24:
		await until(playing, 8.0)
		got[song()] = 1
		r.next_song()
	check("all four good ones play, MP3, OGG and two WAVs", got.has_all(good.keys()), str(got.keys()))
	var bads: Array = r.stations[me].songs.filter(func(s): return s.bad).map(func(s): return String(s.file).get_file())
	check("the broken ones were passed over and the game goes on", playing() or r.state == r.LOADING, "could not be played: %s" % [bads])
	check("name and artist come from the file's name", Radio.name_of("The Band - A Song.mp3") == PackedStringArray(["The Band", "A Song"]) and Radio.name_of("a_b.ogg") == PackedStringArray(["", "a b"]) and Radio.name_of(" - .mp3")[1] != "")
	# it waits where it was
	for i in 30:
		r.next_song()
		await until(playing)
		if song() == "third": break
	await until(func(): return r.player.get_playback_position() > 0.5, 3.0)
	r.set_station(0)
	r._clock += 500.0
	r.set_station(me)
	await until(playing)
	check("My music goes on where it was left", song() == "third" and r.player.get_playback_position() < 2.5, "%s %.1f" % [song(), r.player.get_playback_position()])
	# a file added, and the one that plays taken away
	tone(d + "/new.ogg", 500, 2.5, OGG)
	DirAccess.remove_absolute(d + "/third.wav")
	key(KEY_N, true)
	await until(func(): return r.wheel_open)
	key(KEY_N, false)
	await until(func(): return r._scan == null and r.stations[me].songs.any(func(s): return s.title == "new"))
	check("looked through again when the wheel opens", r.stations[me].songs.any(func(s): return s.title == "new") and not r.stations[me].songs.any(func(s): return s.title == "third"))
	check("the song that is gone gives way", await until(func(): return playing() and song() != "third"))
	clear_dir(d)
	r.look_for_files()
	check("the folder emptied: the next, that is off", await until(func(): return r.station == -1 and not r.shown(me)))
	var row: Dictionary = g.menus.Rows.rows("Sound", g, g.menus).filter(func(x): return x.id == "my_music")[0]
	check("a button in the settings for the folder", row.type == "do" and row.press is Callable and ProjectSettings.globalize_path("user://my_music").is_absolute_path())


func _talk() -> void:
	print("== while people talk ==")
	r.set_station(at("t_long"))
	await until(playing)
	await until(func(): return r._fade == 1.0)
	var loud: float = r.player.volume_db + g.voice.duck_db()
	check("as loud as before", is_equal_approx(r.player.volume_db, Radio.LOUD), str(r.player.volume_db))
	g.missions.set_process(false)          # it would take the words away again
	g.missions.sub_now = {"speaker": "Sam", "text": "A line without a recording"}
	await frames(60)
	check("a story line that is only written: quieter", absf(loud - r.player.volume_db - g.voice.duck_db() - 11.0) < 0.3, "%.1f dB" % (loud - r.player.volume_db - g.voice.duck_db()))
	g.missions.sub_now = {}
	g.missions.set_process(true)
	await frames(60)
	check("and back", is_equal_approx(r.player.volume_db, loud))
	g.phone.phone_call("Kit", ["One line, said on the phone, long enough to measure.", "And another one of these."])
	await until(func(): return g.phone.state == g.phone.RINGING)
	g.phone._answer()
	await frames(60)
	check("on the phone: quieter", g.phone.state == g.phone.TALKING and absf(loud - r.player.volume_db - g.voice.duck_db() - 11.0) < 0.3, "%.1f dB" % (loud - r.player.volume_db - g.voice.duck_db()))
	g.phone._hang_up()
	await frames(90)
	# a recorded line: voice_player.gd turns the bus down, and this must not come on top
	var id: String = g.voice.manifest.keys()[0] if g.voice.get("manifest") is Dictionary and not g.voice.manifest.is_empty() else ""
	if id != "":
		g.voice.play_id(id)
		await frames(45)
		var less: float = loud - r.player.volume_db - g.voice.duck_db()
		check("a recorded line: quieter once, not twice", g.voice.speaking() and absf(less - 11.0) < 0.3, "%.1f dB, bus %.1f" % [less, g.voice.duck_db()])
		g.voice.stop()
		await frames(60)
	else: check("a recorded line was found to play", false)
	Settings.set_volume("Music", 0.3)
	check("the Music slider is its volume", absf(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))) - 0.3) < 0.01)
	Settings.set_volume("Music", 0.7)


func _vehicles() -> void:
	print("== in what ==")
	r.set_station(at("t_rock"))
	await until(playing)
	g.car_entry.start_on_foot(g.car.global_position + Vector3(3, 1, 0))
	await frames(4)
	check("on foot: off", not r.in_vehicle and not r.player.playing)
	g.car_entry.start_in_car()
	await frames(4)
	check("in the car again: on, and says what", r.in_vehicle and await until(playing) and r.ui.box.visible)
	g.car.set_style("police")
	await frames(4)
	check("a police car has it, as before", r.in_vehicle and r.station == at("t_rock"))
	g.playing = false
	await frames(3)
	check("not on the start menu", not r.in_vehicle and not r.player.playing)
	g.playing = true
	await frames(3)


func _saves() -> void:
	print("== saves ==")
	r.set_station(at("t_grime"))
	var d: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(g)))
	check("the station is in the save", d.get("radio") == "t_grime")
	r.set_station(0)
	SaveGame.apply(g, d, false)
	check("and comes back", r.station == at("t_grime") and await until(playing))
	r.set_station(-1)
	var o: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(g)))
	r.set_station(1)
	SaveGame.apply(g, o, false)
	check("off too", r.station == -1)
	r.set_station(1)
	d.erase("radio")
	SaveGame.apply(g, d.duplicate(true), false)
	check("a save from before: as it is", r.station == 1)
	d["radio"] = "gone_since"
	SaveGame.apply(g, d.duplicate(true), false)
	check("a station that is no more: as it is", r.station == 1)
	d["radio"] = [3]
	SaveGame.apply(g, d.duplicate(true), false)
	check("a damaged one: as it is", r.station == 1)
	# My music, before the folder has been looked through
	tone(String(Radio.my_dir) + "/mine.ogg", 500, 2.5, OGG)
	r.scanned = false
	r.restore("my_music")
	r.look_for_files()
	check("My music comes back as soon as its folder is read", r.station_id() == "my_music" and await until(func(): return r.station == at("my_music")))
	clear_dir(Radio.my_dir)


func _credits() -> void:
	print("== credits ==")
	var t: String = g.credits_bbcode(g._credits_text())
	check("songs, artists, licences and links", t.contains("Songs on the radio") and t.contains("Rock 3, The Test Tones. CC0. https://example.org/a3.ogg") and t.contains("Test Rock 101.1"))
	Radio.table = "res://data/radio.json"
	var any := Radio.read_table().any(func(x): return not Radio.songs_of(x).is_empty())
	check("no heading while there are no songs", String(g._credits_text()).contains("Songs on the radio") == any)
	Radio.table = DIR + "radio.json"


func _cost() -> void:
	print("== what it costs ==")
	# the game's frames without the radio's work: only the calls on the main thread are timed
	var worst := {"ogg": 0, "mp3": 0}
	r.set_station(at("t_long"))
	for i in 16:
		r.next_song()
		r.stations[r.station].pos = 150.0
		var most := 0
		var t := Time.get_ticks_msec()
		while not playing() and Time.get_ticks_msec() - t < (100 if broken else 5000):
			var t0 := Time.get_ticks_usec()
			r._collect()
			most = maxi(most, Time.get_ticks_usec() - t0)
			await process_frame
		var k := String(r.stations[r.station].song().file).get_extension()
		worst[k] = maxi(worst[k], most)
	check("bringing in a four minute song and joining it late", worst.ogg < 8000 and worst.mp3 < 8000, "longest on the main thread: OGG %d us, MP3 %d us" % [worst.ogg, worst.mp3])
	check("both kinds were measured", worst.ogg > 0 and worst.mp3 > 0)
	var s: AudioStream = Radio._read("res://assets/audio/radio_station_1.ogg", false)
	check("a song inside the game's package is read too", s is AudioStreamOggVorbis and not s.loop and r.streams[1].loop)
	s = null
	await until(playing)
	await until(func(): return r.ui.left <= 0.0, 12.0)
	var us := 1e9
	for k in 5:
		var t0 := Time.get_ticks_usec()
		for i in 2000: r.update(0.00001)
		us = minf(us, (Time.get_ticks_usec() - t0) / 2000.0)
	check("a frame takes a few millionths of a second", us < 30.0, "%.1f us" % us)
