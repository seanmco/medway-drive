extends SceneTree
## The 2.1 sounds with the real Car's signals, and that getting out unhooks them.
const AudioManager = preload("res://scripts/audio/audio_manager.gd")
var bad := 0

class Heli extends Node3D:
	signal rotor_changed(on: bool)
	signal rotor_load(level: float)

class Game extends Node3D:
	var police_heli: Node3D
	var playing := true

func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST snd_%s %s %s" % [n, "PASS" if ok else "FAIL", d])

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var g := Game.new()
	g.police_heli = Heli.new()
	g.add_child(g.police_heli)
	root.add_child(g)
	var m := AudioManager.new()
	m.set_process(false)
	g.add_child(m)
	m.setup(g, false)
	var car: Car = Car.new()
	car.auto_input = true
	car.freeze = true
	g.add_child(car)
	var va: Node = m.vehicle_audio
	va.attach(car)
	va.update(0.1)
	check("standard_silent", not va.whistle.playing and not va.gas.playing and not va.scrape.playing and va.engine.volume_db == 0.0)
	var md = Car.Mods.new()
	md.turbo_stage = 3
	md.exhaust = 3
	md.nos_capacity = 14.0
	md.nos_remaining = 14.0
	car.set_mods(md)
	car.turbo_whistle.emit(0.8)
	car.nos_active = true
	car.scraping = true
	for i in 5: va.update(0.1)
	check("loops_on", va.whistle.playing and va.gas.playing and va.scrape.playing)
	check("exhaust", va.engine.volume_db > 3.0 and va.engine.players[0].attenuation_filter_cutoff_hz > 10000.0, "%.1f dB" % va.engine.volume_db)
	var p0: int = m.played
	car.turbo_blow_off.emit(1.0)
	car.nos_purge.emit()
	car.nos_empty.emit()
	car.overheated.emit(true)
	car.overheated.emit(false)
	check("one_shots", m.played == p0 + 4, str(m.played - p0))
	if car.get("tyres") is Object:
		p0 = m.played
		car.tyres.burst(1)
		check("burst", m.played == p0 + 1)
	else:
		print("TEST snd_burst SKIPPED (car.tyres not in yet)")
	car.turbo_whistle.emit(0.0)
	car.nos_active = false
	car.scraping = false
	for i in 10: va.update(0.1)
	check("loops_off", not va.whistle.playing and not va.gas.playing and not va.scrape.playing)
	# the lock-up swaps the car round the player: the engine changes with it
	car.set_style("pickup")
	va.update(0.1)
	var was: String = va.engine.pname
	car.set_style("civic")
	va.update(0.1)
	check("engine_swapped", was == "diesel" and va.engine.pname == "petrol", was + ", " + va.engine.pname)
	va.attach(null)
	p0 = m.played
	car.nos_purge.emit()
	check("unhooked", m.played == p0)
	va.attach(car)
	va.attach(null)
	va.attach(car)
	p0 = m.played
	car.nos_purge.emit()
	check("hooked_once", m.played == p0 + 1)
	g.police_heli.rotor_changed.emit(true)
	var on: bool = m._rotor.playing
	g.police_heli.rotor_changed.emit(false)
	check("rotor", on and not m._rotor.playing)
	print("TEST snd %s" % ("PASS" if bad == 0 else "FAIL"))
	quit(1 if bad else 0)
