extends SceneTree
## Records nine places, nine seconds each, inside the game's own mixer (headless: nothing is sent to the speakers).
##   Godot --headless --path . --script res://tools/places_record.gd -- out=<file.wav> [off]
## With `off` the sounds of places are switched off: how the same walk sounded before. Writes <file>.txt with the
## times. Single sounds come about four times as often as in the game, or nine seconds would hold too few.

const AudioManager = preload("res://scripts/audio/audio_manager.gd")
const Tour = preload("res://tools/places_test.gd")
const SECS := 9.0
## name, kind (NAN: found on the map as the tour does), x, z, hour, walking on (or "" standing)
const WALK := [
	["Rochester High Street as the cathedral strikes three", "old_town", -1770.0, 170.0, 14.999, "pavement"],
	["Chatham bus station, 11 in the morning", "centre", -380.0, 680.0, 11.0, "pavement"],
	["Docks and marina, noon", "docks", NAN, NAN, 12.0, "wood"],
	["The marshes, afternoon", "marsh", NAN, NAN, 15.0, "mud"],
	["Housing, afternoon", "housing", NAN, NAN, 14.0, "pavement"],
	["An industrial estate, morning", "industrial", NAN, NAN, 10.0, "pavement"],
	["Beside the M2", "motorway", NAN, NAN, 13.0, "grass"],
	["Chatham railway station: chime and train", "station", -611.0, 1062.0, 13.0, ""],
	["Woods at one in the morning", "woods", NAN, NAN, 1.0, "grass"],
]


class FakeGame extends Node:
	var cam_mode := 0


var _t0 := 0.0
var _clock: AudioStreamPlayer
var _lines := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


## Seconds of sound mixed so far, from a silent player: on a busy computer the mixing falls behind the real clock.
func _now() -> float:
	return _clock.get_playback_position() - _t0


func _run() -> void:
	var out := ""
	var off := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a == "off":
			off = true
	var g := FakeGame.new()
	root.add_child(g)
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.make_current()
	var m := AudioManager.new()
	g.add_child(m)
	m.set_process(false)      # after it is in the tree, which turns _process on
	m.setup(g, false)
	for b in ["Master", "Music", "SFX", "Voices", "Ambience", "Places"]:
		AudioManager.apply_volume(b, AudioManager.DEFAULT_VOLUMES[b])      # the sliders as a new player finds them
	var pl: Node = m.place_sounds
	pl.on = not off
	pl.seed_rng(11)
	pl.match_override = 0
	var finder: Object = Tour.new()
	var spots := []
	for w in WALK:
		spots.append(finder._spot(pl.map, w[1]) if is_nan(w[2]) else Vector2(w[2], w[3]))
	finder.free()
	pl.log_to = func(kind: String, file: String, db: float, d: float) -> void:
		if kind == "shot":
			_lines.append("  %5.1f s   %s, %.0f m off" % [_now(), file.substr(3), d])
	var quiet := AudioStreamWAV.new()
	quiet.format = AudioStreamWAV.FORMAT_16_BITS
	quiet.mix_rate = 1000
	var none := PackedByteArray()
	none.resize(1000 * 2 * 600)
	quiet.data = none
	_clock = AudioStreamPlayer.new()
	_clock.stream = quiet
	g.add_child(_clock)
	_clock.play()
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	for i in 20:
		await process_frame
	AudioServer.set_bus_volume_db(0, -60.0)
	rec.set_recording_active(true)
	_t0 = _clock.get_playback_position()
	for i in WALK.size():
		var w: Array = WALK[i]
		var at := Vector3(spots[i].x, 6.0, spots[i].y)
		cam.global_position = at
		pl.reset()
		pl.hour_override = w[4]
		m.ambience.night_override = 1.0 if w[4] < 5.0 or w[4] > 21.0 else 0.0
		_lines.append("%5.1f s  %s" % [_now(), w[0]])
		# run the fades on, so that the place is there from the first second
		pl._since_shot = -99.0
		for k in 60:
			m.tick(0.1, at)
		for n in pl._due:
			pl._due[n] = randf_range(0.5, 0.25 * float(pl.Table.SHOTS[n].get("gap", [40.0])[0]))
		pl._since_shot = 0.0
		if not off:
			_lines.append("           loops: " + ", ".join(PackedStringArray(pl.loops())))
			if w[1] == "station":
				pl._lis = at
				pl.send_train()
			if i == 0:
				pl.hour_override = 15.0
		var start := _now()
		var last := start
		var step := 0.4
		while _now() - start < SECS:
			await process_frame
			var t := _now()
			var dt := t - last
			last = t
			var x := t - start
			var fade := clampf(minf(x / 0.7, (SECS - x) / 0.7), 0.001, 1.0)
			AudioServer.set_bus_volume_db(0, linear_to_db(0.8 * fade))
			if w[5] != "" and x > step:
				step += 0.55
				m.footstep(at + Vector3(0, -1.6, -5.5), w[5])      # as far from the ear as the game's camera is
			m.tick(dt, at)
	_lines.append("%5.1f s  end" % _now())
	rec.set_recording_active(false)
	var s := rec.get_recording()
	var err := s.save_to_wav(out) if s != null else ERR_CANT_CREATE
	var f := FileAccess.open(out.get_basename() + ".txt", FileAccess.WRITE)
	f.store_string(("Before: the sounds of places switched off\n" if off else "After: with the sounds of places\n") + "\n".join(_lines) + "\n")
	f.close()
	print("RECORDED %.1f s, error %d, missed voices %d" % [s.get_length() if s != null else 0.0, err, m.stolen])
	quit(1 if err != OK else 0)
