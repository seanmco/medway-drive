extends Node
## In-car radio (2.0.0, owner request 7): three invented stations (music.gd STATIONS) playing original
## procedurally composed loops baked to assets/audio/radio_station_<i>.ogg. The stations keep "broadcasting"
## while you are not listening: each has a running clock, so tuning back in lands later in the loop.
## Plays on the Music bus, only while the player is in a vehicle; a burst of static between stations.
## next_station() cycles off -> 0 -> 1 -> 2 -> off; the "radio" input action does it when the integrator adds it.

const Music = preload("res://scripts/audio/music.gd")

signal station_changed(index: int, title: String)

var mgr: Node = null
var player: AudioStreamPlayer
var station := 0                  # -1 off
var in_vehicle := false
var streams: Array = [null, null, null]
var _clock := 0.0


func setup(manager: Node) -> void:
	mgr = manager
	name = "Radio"
	player = AudioStreamPlayer.new()
	player.bus = mgr.BUS_MUSIC
	player.volume_db = -4.0
	add_child(player)
	for i in Music.STATIONS.size():
		streams[i] = mgr.stream_file("radio_station_%d" % i)    # null when not baked: that station is silent


static func title(i: int) -> String:
	if i < 0 or i >= Music.STATIONS.size():
		return "Radio off"
	return "%s (%s)" % [Music.STATIONS[i].name, Music.STATIONS[i].genre]


func set_in_vehicle(on: bool) -> void:
	if on == in_vehicle:
		return
	in_vehicle = on
	_retune(false)


func next_station() -> void:
	station += 1
	if station >= Music.STATIONS.size():
		station = -1
	_retune(true)


func set_station(i: int) -> void:
	station = clampi(i, -1, Music.STATIONS.size() - 1)
	_retune(true)


func _retune(announce: bool) -> void:
	if not in_vehicle or station < 0 or streams[station] == null:
		player.stop()
	else:
		var s: AudioStream = streams[station]
		player.stream = s
		var length := s.get_length()
		player.play(fmod(_clock * (1.0 + 0.13 * station), length) if length > 0.0 else 0.0)
	if announce and in_vehicle:
		mgr.play_ui("radio_tune", -10.0)
		station_changed.emit(station, title(station))


func update(dt: float) -> void:
	_clock += dt
	# not in main.gd's aerial view, where N means "face north"
	var aerial: bool = mgr != null and mgr.game != null and mgr.game.get("aerial") == true
	if in_vehicle and not aerial and not _menu_open() and InputMap.has_action(&"radio") and Input.is_action_just_pressed(&"radio"):
		next_station()


## The pad's left arrow is "radio" and also moves about the tuning and lock-up menus.
func _menu_open() -> bool:
	for n in ["tuning", "garage", "karts"]:
		var m = mgr.game.get(n) if mgr != null and mgr.game != null else null
		if m is Node and is_instance_valid(m) and m.get("is_open") == true:
			return true
	return false
