extends Node
## In-car radio. Three kinds of station, all in the one list `stations`:
##   first    (off since 2.9.1, see `composed`) the three invented stations of 2.0.0 (music.gd STATIONS): loops baked to
##            assets/audio/radio_station_<i>.ogg
##   then     the stations of data/radio.json (2.9.0), which play recorded songs from assets/audio/radio/
##   last     "My music": the player's own MP3, OGG and WAV files in user://my_music. They are only read, never sent or
##            copied anywhere.
## A station with nothing to play is not shown: not in the wheel, not by the key.
##
## It plays on the Music bus, only while the player is in a vehicle, and a burst of static lies between stations. Stations
## keep "broadcasting" while nobody listens: coming back lands further on, perhaps some songs later. "My music" waits where
## it was. Songs come in random order; at least half of the station's songs lie between two playings of one.
##
## Keys (controls.gd): "radio" tapped is the next station, held it opens the wheel (audio/radio_ui.gd); "radio_next_song" and
## "radio_prev_song" in the car; "radio_wheel_next" and "radio_wheel_prev" while the wheel is open, for the gamepad, whose
## buttons all have a use in the car already. The wheel is pointed at with the mouse or the right stick.
##
## One song is in memory at a time. Files are read on a thread of their own, never in a frame.

const Music = preload("res://scripts/audio/music.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")
const RadioUi = preload("res://scripts/audio/radio_ui.gd")

signal station_changed(index: int, title: String)

## Where the stations and their songs are (the test has its own).
static var table := "res://data/radio.json"
static var songs_dir := "res://assets/audio/radio/"
static var my_dir := "user://my_music"
## The three composed stations of 2.0.0: gone for players since 2.9.1 (owner, 1 Jan 2027); the tests still use them.
static var composed := false

const HOLD := 0.3                 # s: shorter is a tap
const GAP := 0.8                  # s of quiet between two songs
const UNKNOWN := 210.0            # s: how long a song is taken to be until it has been read once
const LOUD := -2.0                # dB; the songs are at -14 LUFS, as loud to the ear as the stations of before, which stood at -4
const FADE := 2.5                 # a second: how fast a song comes up when it is joined in the middle
const DUCK_DB := -11.0            # while somebody talks, as voice_player.gd
const DUCK_SPEED := 30.0          # dB a second
const MAX_FILE := 400000000       # bytes of one of the player's files: a WAV lies in memory whole
const MAX_FILES := 3000
const MAX_DEEP := 4               # folders in folders

enum { QUIET, LOADING, PLAYING, WAITING }


class Station extends RefCounted:
	var id := ""
	var name := ""
	var freq := ""
	var genre := ""
	var loop := -1                # one of the three composed ones
	var own := false              # the player's files
	var songs: Array = []         # {file (full path), title, artist, explicit, seconds, bad}
	var order: Array[int] = []    # songs played and to come
	var at := 0
	var pos := 0.0                # s into the song
	var left := 0.0               # the clock when it was last listened to
	var tuned := false            # has been listened to

	func label() -> String:
		return name if freq == "" else "%s %s" % [name, freq]

	func song() -> Dictionary:
		return songs[order[at]] if at < order.size() and order[at] < songs.size() else {}


var mgr: Node = null
var player: AudioStreamPlayer
var stations: Array[Station] = []
var station := -1                 # -1 off, and off until the player picks one
var in_vehicle := false
var streams: Array = [null, null, null]
var state := QUIET
var ui: RadioUi = null
var wheel_open := false
var slots: Array[int] = []        # the wheel: -1 (off), then the stations that are shown
var slot := 0
var by_pad := false               # the wheel was opened with the gamepad
var scanned := false              # the player's folder has been looked through once

var _clock := 0.0
var _rng := RandomNumberGenerator.new()
var _fade := 1.0
var _duck := 0.0
var _gap := 0.0
var _down := false
var _down_t := 0.0
var _point := Vector2.ZERO        # where the mouse has gone since the wheel opened
var _took_mouse := false
var _thread: Thread = null
var _job := {}                    # what the thread reads
var _want := {}                   # what is wanted now
var _scan: Thread = null
var _scan_again := false
var _stop := false
var _later := ""                  # the saved station, until the player's folder has been looked through


func setup(manager: Node) -> void:
	mgr = manager
	name = "Radio"
	_rng.randomize()
	player = AudioStreamPlayer.new()
	player.bus = mgr.BUS_MUSIC
	player.volume_db = LOUD
	player.finished.connect(_ended)
	add_child(player)
	set_process_input(false)
	for i in Music.STATIONS.size() if composed else 0:
		streams[i] = mgr.stream_file("radio_station_%d" % i)    # null when not baked: that station is silent
		var s := Station.new()
		var words: PackedStringArray = String(Music.STATIONS[i].name).rsplit(" ", true, 1)
		s.id = "own_%d" % i
		s.name = words[0]
		s.freq = words[1]
		s.genre = Music.STATIONS[i].genre
		s.loop = i
		stations.append(s)
	for r: Dictionary in read_table():
		var s := Station.new()
		s.id = str(r.get("id", ""))
		s.name = str(r.get("name", ""))
		s.freq = str(r.get("frequency", ""))
		s.genre = str(r.get("kind", ""))
		for song: Dictionary in songs_of(r):
			var path := songs_dir + str(song.get("file", "")).get_file()
			if song.get("file", "") == "" or not (ResourceLoader.exists(path) or FileAccess.file_exists(path)): continue
			s.songs.append({"file": path, "title": str(song.get("title", "")), "artist": str(song.get("artist", "")),
				"explicit": song.get("explicit") == true, "seconds": float(song.seconds) if song.get("seconds") is float else 0.0, "bad": false})
		stations.append(s)
	var mine := Station.new()
	mine.id = "my_music"
	mine.name = "My music"
	mine.genre = "your own files"
	mine.own = true
	stations.append(mine)
	look_for_files()
	if mgr.game != null and mgr.game.get("hud") is Control:
		ui = RadioUi.new()
		ui.setup(self)
		mgr.game.hud.add_child(ui)


func _exit_tree() -> void:
	_stop = true
	for t in [_thread, _scan]:
		if t != null: t.wait_to_finish()
	_thread = null
	_scan = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_down = false
		_close_wheel(false)


# ---------- the table ----------

## The stations of data/radio.json; what is not as it should be is left out.
static func read_table() -> Array:
	if not FileAccess.file_exists(table): return []
	var d = JSON.parse_string(FileAccess.get_file_as_string(table))
	if not (d is Dictionary and d.get("stations") is Array):
		push_warning("radio: %s cannot be read" % table)
		return []
	return d.stations.filter(func(r) -> bool: return r is Dictionary)


static func songs_of(row: Dictionary) -> Array:
	var l = row.get("songs")
	return l.filter(func(s) -> bool: return s is Dictionary) if l is Array else []


## The songs for the credits page (main.gd _credits_text), as Markdown; "" while there are none.
static func credits_md() -> String:
	var out := ""
	for r: Dictionary in read_table():
		var list := ""
		for s: Dictionary in songs_of(r):
			list += "- %s, %s. %s. %s\n" % [s.get("title", ""), s.get("artist", ""), s.get("licence", ""), s.get("link", "")]
		if list != "": out += "\n**%s %s** (%s)\n\n%s" % [r.get("name", ""), r.get("frequency", ""), r.get("kind", ""), list]
	return "" if out == "" else "\n\n## Songs on the radio\n" + out


# ---------- which station ----------

func title(i: int) -> String:
	if i < 0 or i >= stations.size(): return "Radio off"
	return "%s (%s)" % [stations[i].label(), stations[i].genre]


## What is saved (savegame.gd "radio").
func station_id() -> String:
	if _later != "": return _later
	return "off" if station < 0 else stations[station].id


func restore(id: String) -> void:
	_later = ""
	if id == "": return                     # an older save
	if id == "off":
		_go(-1, false)
		return
	for i in stations.size():
		if stations[i].id == id:
			if shown(i): _go(i, false)
			elif stations[i].own and not scanned: _later = id
			return


func _can_play(s: Dictionary) -> bool:
	return not s.bad and not (s.explicit and PlaySettings.no_swearing)


func shown(i: int) -> bool:
	if i < 0 or i >= stations.size(): return false
	return stations[i].loop >= 0 or stations[i].songs.any(_can_play)


func set_in_vehicle(on: bool) -> void:
	if on == in_vehicle: return
	_keep_place()
	in_vehicle = on
	if on: look_for_files()
	else:
		_down = false
		_close_wheel(false)
	_retune(false)
	if on and station >= 0: _show()


func next_station() -> void:
	var i := station + 1
	while i < stations.size() and not shown(i): i += 1
	_go(i if i < stations.size() else -1, true)


func set_station(i: int) -> void:
	i = clampi(i, -1, stations.size() - 1)
	if i < 0 or shown(i): _go(i, true)


func _go(i: int, announce: bool) -> void:
	_later = ""
	_keep_place()
	station = i
	_retune(announce)


## Remember where the station was when the listener went away.
func _keep_place() -> void:
	if station < 0 or stations[station].loop >= 0 or not in_vehicle: return
	var s := stations[station]
	if state == PLAYING and player.playing: s.pos = player.get_playback_position()
	s.left = _clock


func _retune(announce: bool) -> void:
	player.stop()
	state = QUIET
	_want = {}
	if in_vehicle and station >= 0:
		var s := stations[station]
		if s.loop >= 0:
			var st: AudioStream = streams[s.loop]
			if st != null:
				player.stream = st
				_fade = 1.0
				_set_volume()
				var length := st.get_length()
				player.play(fmod(_clock * (1.0 + 0.13 * s.loop), length) if length > 0.0 else 0.0)
				state = PLAYING
		else:
			_tune_in(s)
	if announce and in_vehicle:
		mgr.play_ui("radio_tune", -10.0)
		_show()
		station_changed.emit(station, title(station))


# ---------- songs ----------

## Another lot of songs in random order on the end of the list. Those of the last half come in the second part, so that
## half the songs of a station lie between two playings of one.
func _deal(s: Station) -> void:
	var can: Array[int] = []
	for i in s.songs.size():
		if _can_play(s.songs[i]): can.append(i)
	var late: Array[int] = []
	var early: Array[int] = []
	var last := s.order.slice(maxi(0, s.order.size() - can.size() / 2)) if can.size() > 1 else []
	for i in can: (late if i in last else early).append(i)
	for l: Array[int] in [early, late]:
		for k in range(l.size() - 1, 0, -1):
			var j := _rng.randi_range(0, k)
			var x := l[k]
			l[k] = l[j]
			l[j] = x
		s.order.append_array(l)
	if s.order.size() > MAX_FILES * 3:
		var cut := mini(s.at, s.order.size() - MAX_FILES * 2)
		s.order = s.order.slice(cut)
		s.at -= cut


## To the next song that can be played. False: there is none.
func _step(s: Station) -> bool:
	if not s.songs.any(_can_play): return false
	s.pos = 0.0
	s.at += 1
	while true:
		if s.at >= s.order.size(): _deal(s)
		if _can_play(s.song()): return true
		s.at += 1
	return false


func _length(song: Dictionary) -> float:
	return song.seconds if song.seconds > 1.0 else UNKNOWN


func _tune_in(s: Station) -> void:
	if not s.songs.any(_can_play): return
	if s.order.is_empty(): _deal(s)
	if not _can_play(s.song()): _step(s)
	if not s.own:
		# what it has sent in the meantime; one never heard yet has been on the air for some time
		s.pos += fmod(_clock - s.left, 7200.0) if s.tuned else _rng.randf() * 600.0
	while s.pos >= _length(s.song()):
		var over := s.pos - _length(s.song()) - GAP
		if not _step(s): return
		s.pos = maxf(0.0, over)
	s.tuned = true
	s.left = _clock
	_load()


func _load() -> void:
	var s := stations[station]
	player.stop()
	player.stream = null                     # one song in memory at a time
	state = LOADING
	_want = s.song()
	if _thread == null: _start_reading()


func _start_reading() -> void:
	_job = _want
	_thread = Thread.new()
	_thread.start(_read.bind(String(_job.file), stations[station].own))


## On the thread: the song as a stream, or null.
static func _read(path: String, own: bool) -> AudioStream:
	var s: AudioStream = null
	if not own and ResourceLoader.exists(path):
		s = ResourceLoader.load(path, "AudioStream", ResourceLoader.CACHE_MODE_IGNORE) as AudioStream
	else:
		match kind_of(path):
			"ogg": s = AudioStreamOggVorbis.load_from_file(path)
			"mp3": s = AudioStreamMP3.load_from_file(path)
			"wav": s = _wav(path)
	if s == null or s.get_length() < 0.2: return null
	if s is AudioStreamOggVorbis or s is AudioStreamMP3: s.loop = false
	elif s is AudioStreamWAV: s.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return s


## Godot does not know the longer kind of WAV head, where "plain samples" is written further on: written where it looks for it.
static func _wav(path: String) -> AudioStream:
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() > 46 and b.decode_u16(20) == 0xFFFE: b.encode_u16(20, b.decode_u16(44))
	return AudioStreamWAV.load_from_buffer(b)


## What the thread has brought. Runs every frame; does nothing when there is no thread.
func _collect() -> void:
	if _thread == null or _thread.is_alive(): return
	var got = _thread.wait_to_finish()
	_thread = null
	var song := _job
	_job = {}
	if got == null: song.bad = true
	else: song.seconds = got.get_length()
	if state != LOADING: return
	if song.file != _want.file:
		_start_reading()                     # the listener has gone on meanwhile
		return
	var s := stations[station]
	if got == null:
		print("radio: cannot play ", String(song.file).get_file())
		if _step(s):
			_load()
			_show()
		else: _dead()
		return
	var from := s.pos if s.pos < song.seconds - 3.0 else 0.0
	player.stream = got
	_fade = 0.0 if from > 0.5 else 1.0
	_set_volume()
	player.play(from)
	state = PLAYING


## Nothing left to play on this station: the next one.
func _dead() -> void:
	state = QUIET
	player.stop()
	next_station()


func _ended() -> void:
	if state != PLAYING or station < 0: return
	var s := stations[station]
	if s.loop >= 0: return
	s.pos = _length(s.song())
	state = WAITING
	_gap = GAP


func next_song() -> void:
	_skip(1)


func prev_song() -> void:
	_skip(-1)


func _skip(by: int) -> void:
	if not in_vehicle or station < 0: return
	var s := stations[station]
	if s.loop < 0:
		if by > 0:
			if not _step(s): return
		else:
			# the song from its beginning; the one before it when it has only just begun
			var early := s.pos < 4.0 if state != PLAYING else player.get_playback_position() < 4.0
			var k := s.at - 1
			while k >= 0 and not _can_play(s.songs[s.order[k]]): k -= 1
			if early and k >= 0: s.at = k
			s.pos = 0.0
		_load()
	_show()


## "No swearing" has been switched (play_settings.gd).
func filter_changed() -> void:
	if station < 0 or stations[station].loop >= 0: return
	var s := stations[station]
	if not s.songs.any(_can_play):
		if in_vehicle: _dead()
		else: station = -1
	elif not s.song().is_empty() and not _can_play(s.song()):
		_step(s)
		if in_vehicle:
			_load()
			_show()


# ---------- the player's own files ----------

static func make_my_dir() -> void:
	DirAccess.make_dir_recursive_absolute(my_dir)


## The button in the settings: the folder in the computer's own file window.
func open_my_dir() -> void:
	make_my_dir()
	OS.shell_open(ProjectSettings.globalize_path(my_dir))


## Look through the folder, on a thread: at the start, when the player gets in, and when the wheel opens.
func look_for_files() -> void:
	if _scan != null:
		_scan_again = true
		return
	_scan = Thread.new()
	_scan.start(_list_files)


func _list_files() -> Array:
	make_my_dir()
	var out := []
	_list_in(my_dir, 0, out)
	return out


func _list_in(dir: String, deep: int, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if _stop or out.size() >= MAX_FILES: return
		var path := dir.path_join(f)
		if not f.get_extension().to_lower() in ["mp3", "ogg", "wav"] or kind_of(path) == "": continue
		var words := name_of(f)
		out.append({"file": path, "title": words[1], "artist": words[0], "explicit": false, "seconds": 0.0, "bad": false})
	if deep < MAX_DEEP:
		for d in DirAccess.get_directories_at(dir): _list_in(dir.path_join(d), deep + 1, out)


## [artist, title] from a file's name: "Artist - Title.mp3", or the whole name.
static func name_of(f: String) -> PackedStringArray:
	var t := f.get_basename().replace("_", " ").strip_edges()
	var k := t.find(" - ")
	return PackedStringArray([t.left(k).strip_edges(), t.substr(k + 3).strip_edges()]) if k > 0 and k < t.length() - 3 else PackedStringArray(["", t])


## "ogg", "mp3", "wav", or "" for anything that only has the name of one. It looks at what is in the file, so that a file that
## lies about itself never reaches the game's readers.
static func kind_of(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 200 or f.get_length() > MAX_FILE: return ""
	var b := f.get_buffer(64)
	var head := b.slice(0, 4).get_string_from_ascii()
	if head == "OggS": return "ogg" if b.slice(29, 35).get_string_from_ascii() == "vorbis" else ""
	if head == "RIFF": return "wav" if b.slice(8, 12).get_string_from_ascii() == "WAVE" and _wav_is_sound(f) else ""
	if head.begins_with("ID3") or b[0] == 0xFF and (b[1] & 0xE0) == 0xE0 and (b[1] >> 1) & 3 == 1: return "mp3"
	return ""


## Plain samples, and every part as long as it says: a wrong length there would have the reader ask for gigabytes.
static func _wav_is_sound(f: FileAccess) -> bool:
	var ok := false
	f.seek(12)
	while f.get_position() + 8 <= f.get_length():
		var what := f.get_buffer(4).get_string_from_ascii()
		var size := f.get_32()
		var from := f.get_position()
		if from + size > f.get_length(): return false
		if what == "fmt ":
			if size < 16: return false
			var kind := f.get_16()
			var channels := f.get_16()
			var rate := f.get_32()
			f.seek(from + 14)
			var bits := f.get_16()
			if kind == 0xFFFE and size >= 26 and from == 20:       # the longer kind of head, as 24 bit files have (see _wav)
				f.seek(from + 24)
				kind = f.get_16()
			ok = (kind == 1 and bits in [8, 16, 24, 32] or kind == 3 and bits == 32) and channels in [1, 2] and rate >= 4000 and rate <= 192000
			if not ok: return false
		elif what == "data": return ok and size > 0
		f.seek(from + size + (size & 1))
	return false


func _collect_files() -> void:
	if _scan == null or _scan.is_alive(): return
	var list: Array = _scan.wait_to_finish()
	_scan = null
	scanned = true
	var s: Station = stations[-1]
	var old := {}
	for song in s.songs: old[song.file] = song
	if old.size() != list.size() or not list.all(func(n: Dictionary) -> bool: return old.has(n.file)):
		var now := s.song()
		var songs := []
		for n: Dictionary in list: songs.append(old.get(n.file, n))
		s.songs = songs
		s.order.clear()
		s.at = 0
		var k := songs.find(now) if not now.is_empty() else -1
		if k >= 0: s.order.append(k)          # goes on with the song it was playing
		else: s.pos = 0.0
		if station == stations.size() - 1 and k < 0 and not now.is_empty():      # that file is gone
			if s.songs.any(_can_play):
				if in_vehicle: _retune(false)
			elif in_vehicle: _dead()
			else: station = -1
		if wheel_open: _fill_wheel()
	if _later != "":
		var id := _later
		_later = ""
		restore(id)
	if _scan_again:
		_scan_again = false
		look_for_files()


# ---------- every frame ----------

func update(dt: float) -> void:
	_clock += dt
	_collect()
	_collect_files()
	if state == WAITING:
		_gap -= dt
		if _gap <= 0.0 and _step(stations[station]):
			_load()
			_show()
	_keys(dt)
	_quieten(dt)
	if ui != null: ui.update(dt)


func _set_volume() -> void:
	player.volume_db = LOUD + linear_to_db(maxf(_fade, 0.001)) + _duck


## A song joined in the middle comes up softly, and everything is quieter while somebody talks. voice_player.gd does that
## already for recorded lines, on the whole Music bus: here only what is still missing, for lines that are only written.
func _quieten(dt: float) -> void:
	var v = mgr.game.get("voice") if mgr.game != null else null
	var done: float = v.duck_db() if v != null and is_instance_valid(v) else 0.0
	_duck = move_toward(_duck, minf(0.0, DUCK_DB - done) if talking() else 0.0, DUCK_SPEED * dt)
	_fade = move_toward(_fade, 1.0, FADE * dt)
	if state == PLAYING: _set_volume()


func talking() -> bool:
	var g: Node = mgr.game
	if g == null: return false
	var v = g.get("voice")
	if v != null and v.speaking(): return true
	var ph = g.get("phone")
	if ph != null and ph.state == ph.TALKING: return true
	var di = g.get("director")
	if di != null and di.active: return true
	var m = g.get("missions")
	return m != null and not (m.sub_now as Dictionary).is_empty()


# ---------- keys and the wheel ----------

static func _hit(a: StringName) -> bool:
	return InputMap.has_action(a) and Input.is_action_just_pressed(a)


func _keys(dt: float) -> void:
	if not in_vehicle or _menu_open():
		_down = false
		_close_wheel(false)
		return
	if _hit(&"radio_next_song"): next_song()
	elif _hit(&"radio_prev_song"): prev_song()
	if _hit(&"radio"):
		_down = true
		_down_t = 0.0
	if not _down: return
	_down_t += dt
	if not Input.is_action_pressed(&"radio"):
		_down = false
		if wheel_open: _close_wheel(true)
		else: next_station()
	elif wheel_open: _aim_stick()
	elif _down_t >= HOLD and ui != null: _open_wheel()


## Something else has the keys: the aerial view, where N means "face north"; the map, where a name may be typed; a scene; the
## tuning, lock-up and kart menus, where the pad's left arrow moves about.
func _menu_open() -> bool:
	var g: Node = mgr.game if mgr != null else null
	if g == null: return false
	if g.get("aerial") == true: return true
	var map = g.get("big_map")
	if map is Control and map.visible: return true
	var di = g.get("director")
	if di != null and di.active: return true
	for n in ["tuning", "garage", "karts"]:
		var m = g.get(n)
		if m is Node and is_instance_valid(m) and m.get("is_open") == true:
			return true
	return false


func _fill_wheel() -> void:
	var was: int = slots[slot] if slot < slots.size() else station
	slots = [-1]
	for i in stations.size():
		if shown(i): slots.append(i)
	slot = maxi(0, slots.find(was))


func _open_wheel() -> void:
	look_for_files()
	slots = []
	slot = 0
	_fill_wheel()
	_point = Vector2.ZERO
	by_pad = not InputMap.action_get_events(&"radio").any(func(e: InputEvent) -> bool: return e is InputEventKey and Input.is_physical_key_pressed(e.physical_keycode))
	wheel_open = true
	set_process_input(true)
	_took_mouse = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless"
	if _took_mouse: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	mgr.ui("switch")
	ui.show_wheel(true)


func _close_wheel(take: bool) -> void:
	if not wheel_open: return
	wheel_open = false
	set_process_input(false)
	# not when the player has just got out: on foot the mouse is the camera's
	if _took_mouse and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and in_vehicle: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_took_mouse = false
	ui.show_wheel(false)
	if take and slots[slot] != station: set_station(slots[slot])


## Off is at the bottom, the stations go round from there with the clock.
func slot_angle(k: int) -> float:
	return PI * 0.5 + TAU * k / slots.size()


func _aim(v: Vector2) -> void:
	var k := posmod(roundi((v.angle() - PI * 0.5) / (TAU / slots.size())), slots.size())
	if k != slot: _choose(k)


func _choose(k: int) -> void:
	slot = posmod(k, slots.size())
	mgr.ui("scroll")


func _aim_stick() -> void:
	if not InputMap.has_action(&"look_left"): return
	var v := Vector2(Input.get_axis(&"look_left", &"look_right"), Input.get_axis(&"look_up", &"look_down"))
	if v.length() > 0.5: _aim(v)


## Only while the wheel is open: what it uses goes nowhere else.
func _input(e: InputEvent) -> void:
	var mine := false
	if e is InputEventMouseMotion:
		mine = true
		_point = (_point + e.relative * PlaySettings.mouse_k()).limit_length(110.0)
		if _point.length() > 35.0: _aim(_point)
	elif e is InputEventMouseButton and e.button_index != MOUSE_BUTTON_RIGHT:
		mine = true
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _choose(slot + 1)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: _choose(slot - 1)
		if e.pressed: _point = Vector2.ZERO
	elif e.is_action(&"radio_wheel_next") or e.is_action(&"radio_wheel_prev"):
		mine = true
		if e.is_action_pressed(&"radio_wheel_next"): next_song()
		elif e.is_action_pressed(&"radio_wheel_prev"): prev_song()
	elif e.is_action(&"inventory"):
		mine = true            # it would open on top of the wheel and keep the mouse
	if mine: get_viewport().set_input_as_handled()


## Station, title and artist on the screen for a few seconds.
func _show() -> void:
	if ui != null: ui.show_line(line(station))


## [station, title, artist]
func line(i: int) -> PackedStringArray:
	if i < 0 or i >= stations.size(): return PackedStringArray(["Radio off", "", ""])
	var s := stations[i]
	if s.loop >= 0: return PackedStringArray([s.label(), s.genre, ""])
	var song := s.song()
	return PackedStringArray([s.label(), song.get("title", ""), song.get("artist", "")])
