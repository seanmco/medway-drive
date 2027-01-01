extends SceneTree
## Records the game's own mix of one test drive (2.9.0), headless and in real time: nothing reaches the speakers.
##   Godot --headless --path . --script res://tools/engine_record.gd -- car=mini drive=<csv t,pedal,brake,v,gear,...> out=<wav> [solo] [low] [inside=from,to] [auto] [old] [off=s]
## solo: the engine alone; old: the sound of 2.8; auto: the game's own gear changes instead of the drive's. Writes <out>.csv with the revs.

const AudioManager = preload("res://scripts/audio/audio_manager.gd")
const Table = preload("res://scripts/audio/engine_table.gd")


class Entry extends Node:
	signal entered(car: Node)
	signal exited(car: Node)
	var state := 0
	var vehicle: Node3D
	var _drag := false
	func driving() -> bool: return state == 3
	func camera_on_foot() -> bool: return state != 3


class Game extends Node:
	var cam_mode := 0
	var quality := 2
	var playing := true
	var car_entry: Node


class V extends Node3D:
	var linear_velocity := Vector3.ZERO
	var driver_present := true
	var wrecked := false
	var throttle_in := 0.0
	var brake_in := 0.0
	var handbrake := false
	var top_speed := 50.0
	var style := "civic"
	var wheels: Array = []
	var gear := 0
	var box := true
	var reverse_ready := false
	func manual_box() -> bool: return box
	func fwd() -> Vector3: return -global_basis.z


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var o := {"off": "1e9"}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var d := []
	var f := FileAccess.open(o.drive, FileAccess.READ)
	f.get_line()
	while not f.eof_reached():
		var l := f.get_line().split_floats(",")
		if l.size() > 4: d.append(l)
	var g := Game.new()
	g.quality = 0 if o.has("low") else 2
	g.car_entry = Entry.new()
	g.add_child(g.car_entry)
	root.add_child(g)
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.make_current()
	var v := V.new()
	v.style = o.car
	v.box = not o.has("auto")
	v.top_speed = load("res://data/cars/%s.tres" % o.car).top_speed
	g.add_child(v)
	g.car_entry.vehicle = v
	var m := AudioManager.new()
	g.add_child(m)
	m.set_process(false)
	m.setup(g, false)
	for b in ["Master", "Music", "SFX", "Voices", "Ambience", "Places"]:
		AudioManager.apply_volume(b, AudioManager.DEFAULT_VOLUMES[b])
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)      # no radio
	var va: Node = m.vehicle_audio
	if o.has("old"): va.live.silence()
	m.watch_doors(v)
	var rec := AudioEffectRecord.new()
	rec.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0, rec)
	for i in 20: await process_frame
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < 400000: await process_frame
	rec.set_recording_active(true)
	# the mixer's own clock: on a busy computer it falls behind the real one
	var clock := AudioStreamPlayer.new()
	var hush := AudioStreamWAV.new()
	hush.format = AudioStreamWAV.FORMAT_8_BITS
	hush.mix_rate = 8000
	var zero := PackedByteArray()
	zero.resize(8000 * 200)
	hush.data = zero
	clock.stream = hush
	g.add_child(clock)
	clock.play()
	t0 = Time.get_ticks_usec()
	var t := 0.0
	var last := 0.0
	var end: float = d[-1][0]
	var off := float(o.off)
	var ins := PackedFloat64Array([1e9, 1e9])
	if o.has("inside"): ins = str(o.inside).split_floats(",")
	var log_ := PackedStringArray(["t,rpm,load,gear,voices,us"])
	g.car_entry.state = 3
	va.seated()      # (not the signal: this car has no doors to hear)
	while last < end:
		await process_frame
		var now := Time.get_ticks_usec()
		t += (now - t0) / 1e6
		t0 = now
		t += (clock.get_playback_position() + AudioServer.get_time_since_last_mix() - t) * 0.03
		if t <= last: continue
		var i := clampi(int(t * 60.0), 0, d.size() - 1)
		v.throttle_in = d[i][1]
		v.brake_in = clampf(d[i][2] / 7.0, 0.0, 1.0)
		v.linear_velocity = Vector3(0, 0, -d[i][3])
		v.gear = int(d[i][4])
		if t > off and g.car_entry.state == 3: g.car_entry.state = 5
		g.cam_mode = 1 if t > ins[0] and t < ins[1] else 0
		cam.global_position = v.global_position + (Vector3(0, 2.1, 6.2 + d[i][3] * 0.04) if g.cam_mode == 0 else Vector3(0.35, 1.5, -0.75))
		cam.look_at(v.global_position + Vector3(0, 1, -3) if g.cam_mode == 0 else cam.global_position + Vector3(0, 0, -9))
		var u := Time.get_ticks_usec()
		m._follow_game()
		va.update(t - last)
		u = Time.get_ticks_usec() - u
		last = t
		if o.has("solo"):
			va.wind.volume_db = -80.0
		elif va.vehicle != null:
			va._loop(va.tyre, clampf(d[i][3] / 22.0, 0.0, 1.0), clampf(0.6 + d[i][3] / 30.0, 0.5, 2.0))     # (no wheels here)
		log_.append("%.4f,%.1f,%.3f,%d,%d,%d" % [t, va.live.rpm if va.on_live else va.engine.rpm, va.live.engine_load, va.live.gear, va.live.voices(), u])
	rec.set_recording_active(false)
	rec.get_recording().save_to_wav(o.out)
	var w := FileAccess.open(str(o.out) + ".csv", FileAccess.WRITE)
	w.store_string("\n".join(log_))
	w.close()
	print("RECORDED ", o.out, " ", log_.size(), " frames, start at ", "%.3f" % last)
	quit()
