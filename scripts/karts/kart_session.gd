extends Node3D
## An afternoon at Duckmore Park (2.8.0): the circuit, the karts with their drivers, practice and races. The test scene
## (tools/kart_scene.gd) and the game (kart_event.gd, developer argument only) both run this; `game` is null in the first.
##   s.setup(Track, {"karts": 8, "level": 1, "laps": 5, "game": main or null, "looks": true})    s.practice()   s.race_now()
## Keys (controls.gd's own actions): start / retry job = race, give up job = practice, "back onto the road" = back on the track.

const Track = preload("res://scripts/karts/kart_track.gd")
const Circuit = preload("res://scripts/karts/kart_circuit.gd")
const Kart = preload("res://scripts/karts/kart.gd")
const Kit = preload("res://scripts/karts/kart_kit.gd")
const Race = preload("res://scripts/karts/kart_race.gd")
const Ai = preload("res://scripts/karts/kart_ai.gd")
const Driver = preload("res://scripts/karts/kart_driver.gd")
const Hud = preload("res://scripts/karts/kart_hud.gd")
const Times = preload("res://scripts/karts/kart_times.gd")
const Figure = preload("res://scripts/figure.gd")
const EngineSound = preload("res://scripts/audio/engine_sound.gd")
const Controls = preload("res://scripts/controls.gd")

signal race_over(rows: Array)
signal leave                  ## a visitor has had enough (visit only)

const NAMES := ["You", "Tilly", "Marcus", "Priya", "Joe", "Hannah", "Wes", "Gita"]
const OUT := 26.0             # m from the track: put back
const WAIT := 0.7             # s a kart that was put back stands still

var game: Node = null
var track: Track = null
var circuit: Circuit = null
var race: Race = null
var hud: Hud = null
var karts: Array[Kart] = []
var ais: Array[Ai] = []
var level := 1
var laps := 5
var me := 0
var autopilot := false        # a computer driver has the player's kart as well (tests, the drive after the flag)
var looks := true
var visit := false            # a player who came for a race: no practice, the give-up key goes back to his car (kart_event.gd)
var resets := 0
var tick_us := 0              # what a tick of this costs (tests)
var _figs: Array = []         # [figure, driver] of the computer drivers (and of the player when there is no game)
var _sounds: Array[EngineSound] = []
var _me_driver: Driver = null
var _wait: PackedFloat32Array
var _green_t := 0.0


func setup(t: Track, o := {}) -> void:
	name = "KartSession"
	track = t
	game = o.get("game")
	level = clampi(int(o.get("level", 1)), 0, Ai.SKILLS.size() - 1)
	laps = int(o.get("laps", t.laps))
	looks = bool(o.get("looks", true))
	visit = bool(o.get("visit", false))
	circuit = Circuit.new()
	add_child(circuit)
	circuit.build(t)
	race = Race.new()
	race.setup(t)
	race.rng.randomize()
	var n := clampi(int(o.get("karts", t.data.get("karts", 8))), 1, mini(t.slots(), NAMES.size()))
	_wait.resize(n)
	var cols: Array = Kit.COLOURS.values()
	cols.append(Color("#3b4148"))         # (the kit has seven colours; nobody else has the player's)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2808
	for i in n:
		race.add(NAMES[i], i == me)
		var k := Kart.new()
		k.name = "Kart%d" % i
		k.paint = cols[i % cols.size()]
		k.auto_input = i != me
		k.driver_present = i != me or game == null
		add_child(k)
		k.ground_of = _ground.bind(i)
		k.put_back.connect(func(_k: Node3D) -> void: put_back(i))
		karts.append(k)
		var a := Ai.new()
		a.setup(k, t, level, 77 + i * 13)
		ais.append(a)
		if looks and (i != me or game == null):
			var f: Node3D = Figure.new()
			f.configure(Figure.random_look(rng) if i != me else {})
			k.add_child(f)
			f.transform = Driver.root_in(k, f)
			f.play("sit_drive")
			var d := Driver.new()
			d.sit(f, k, true)
			_figs.append([f, d])
		if looks and (i != me or game == null):
			var e := EngineSound.new()
			var st := []
			for q in 3: st.append(load("res://assets/audio/engine_petrol_%d.res" % q))
			e.setup("petrol", st, &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master", 5.0)
			e.volume_db = -5.0
			k.add_child(e)
			_sounds.append(e)
		else: _sounds.append(null)
	hud = Hud.new()
	hud.own_speed = game == null
	add_child(hud)
	race.lamps.connect(_on_lamps)
	race.false_start.connect(func(i: int) -> void:
		if i == me: hud.say("False start", "%d seconds are added to your time" % int(Race.PENALTY), 3.0))
	race.lap_done.connect(_on_lap)
	race.missed.connect(func(i: int) -> void:
		if i != me or autopilot or race.karts[i].lap == 0: put_back(i))      # (without the start line nothing of his would count)
	race.finished.connect(_on_finished)
	race.over.connect(_on_over)
	practice()
	if visit: race_now()


func _ground(_p: Vector3, i: int) -> int:
	var w: Dictionary = race.karts[i].where
	return circuit.ground_at(karts[i].global_position, w) if not w.is_empty() else Kart.TRACK


func driving() -> bool:
	if game == null: return true
	var ce = game.get("car_entry")
	return ce != null and ce.driving() and ce.vehicle == karts[me]


func _key(a: String) -> String:
	return Controls.key_name(a)


# ---------- practice, race ----------

func _put_on(i: int, s: float, off: float) -> void:
	var xf := track.stand(s, off)
	karts[i].place(xf.origin, xf.basis.z, xf.basis.y)
	race.moved(i)
	ais[i].reset()


## The player has the track to himself; the other karts wait in the pit lane.
func practice() -> void:
	hud.result([])
	hud.lamps_off()
	var stand: Array = (track.data.get("pit", {}) as Dictionary).get("stand", [])
	var s0 := track.s_of(stand) if not stand.is_empty() else 0.0
	for i in karts.size():
		if stand.is_empty():
			var g := track.grid(i)
			_put_on(i, g[0], g[1])
		else:
			# in a row along the pit lane beside the track, the player in front
			var s := track.ring(s0 - i * 2.7 - (2.5 if i > 0 else 0.0))
			var w := track.to_world * Vector3(stand[0], 0.0, stand[1])
			var off := track.left[int(s0 / track.step) % track.count()].dot(w - track.at(s0))
			var y := circuit.on_ground(track.at(s, off))
			karts[i].place(y + Vector3.UP * 0.02, track.along(s))
			race.moved(i)
			ais[i].reset()
		_wait[i] = 0.0
	race.practice()
	hud.lamps_off()
	hud.say("Practice", "%s: race against %s drivers" % [_key("mission_start"), String(Ai.SKILLS[level].name).to_lower()], 6.0)
	hud.hint("%s race    %s practice    %s back on the track    %s camera" % [_key("mission_start"), _key("mission_abandon"), _key("reset_car"), _key("camera")])


## Everyone to the grid; the player starts from the sixth place (the last one if there are fewer).
func race_now() -> void:
	hud.result([])
	var mine := mini(5, karts.size() - 1)
	var slot := 0
	for i in karts.size():
		var q := mine
		if i != me:
			if slot == mine: slot += 1
			q = slot
			slot += 1
		var g := track.grid(q)
		_put_on(i, g[0], g[1])
		_wait[i] = 0.0
		ais[i].hold_s = 0.0
	race.grid_up(laps)
	hud.say("%d laps" % race.laps, "Wait for the green light", 3.0)
	if visit: hud.hint("%s start again    %s leave    %s back on the track    %s camera" % [_key("mission_start"), _key("mission_abandon"), _key("reset_car"), _key("camera")])


func set_level(l: int) -> void:
	level = clampi(l, 0, Ai.SKILLS.size() - 1)
	for i in ais.size(): ais[i].setup(karts[i], track, level, 77 + i * 13)


## Back on the track where it was left (before a checkpoint that was missed), at a place where nobody stands.
func put_back(i: int) -> void:
	if race.state == "lights": return
	resets += 1
	var r := race.reset_point(i)
	var s: float = r[0]
	for k in 8:
		var free := true
		for j in karts.size():
			if j != i and karts[j].global_position.distance_to(track.at(s, float(r[1]))) < 2.6: free = false
		if free: break
		s = track.ring(s - 3.0)
	_put_on(i, s, r[1])
	_wait[i] = WAIT


func _on_lamps(r: int, g: bool) -> void:
	circuit.lights(r, g)
	if race.state == "practice" or race.state == "idle": return
	hud.lights(r, g)
	if g:
		_green_t = 1.2
		hud.say("GO", "", 1.0)
		for i in ais.size(): ais[i].hold_s = float(ais[i].skill.wake) * race.rng.randf_range(0.8, 1.3)


func _on_lap(i: int, lap: int, secs: float, _best: bool) -> void:
	if i != me or autopilot: return
	if Times.put(track.id, 0, secs): hud.say(Hud.clock(secs), "New best lap", 3.0)
	elif race.state == "race" and lap == race.laps - 1: hud.say("Last lap", Hud.clock(secs), 2.5)
	else: hud.say("", Hud.clock(secs), 2.5)


func _on_finished(i: int, place: int, secs: float) -> void:
	ais[i].cool = true
	if i != me: return
	var new := not autopilot and Times.put(track.id, race.laps, secs)
	# with a penalty the place is not known before the others are home
	var words := "Finished" if race.karts[i].penalty > 0.0 and race.state != "over" else "Finished %d%s" % [place, ["th", "st", "nd", "rd"][place if place < 4 else 0]]
	hud.say(words, Hud.clock(secs) + ("    New best race" if new else ""), 6.0)


func rows() -> Array:
	var out := []
	for q in race.order.size():
		var k: Dictionary = race.karts[race.order[q]]
		out.append([q + 1, k.name, Hud.clock(k.total) if k.done else "not home", Hud.clock(k.best), race.order[q] == me])
	return out


func _on_over() -> void:
	var r := rows()
	hud.result([["", "", "Time", "Best lap", false]] + r)
	hud.say("", "%s: again    %s: %s" % [_key("mission_start"), _key("mission_abandon"), "leave" if visit else "practice"], 600.0 if visit else 60.0)
	race_over.emit(r)


# ---------- every tick ----------

func _physics_process(dt: float) -> void:
	if race == null: return
	if game != null and game.get("playing") == false: return
	var t0 := Time.get_ticks_usec()
	var at := []
	var vel := []
	for k in karts:
		at.append(k.global_position)
		vel.append(k.linear_velocity)
	race.step(dt, at, vel)
	var seen := []
	for i in karts.size(): seen.append([race.karts[i].where, race.karts[i].along])
	for i in karts.size():
		var k := karts[i]
		var w: Dictionary = race.karts[i].where
		if float(w.high) < -5.0 or absf(w.off) > track.half[w.i] + OUT: put_back(i)
		var by_ai: bool = i != me or autopilot
		k.auto_input = i != me or by_ai
		if not by_ai:
			# the grid slopes: whoever leaves the throttle alone is held at the lights, or he would roll into a false start
			k.brake_hold = _wait[i] > 0.0 or (race.state == "lights" and Input.get_action_strength(&"accelerate") < 0.05)
			_wait[i] = maxf(0.0, _wait[i] - dt)
			continue
		if race.state == "lights" or _wait[i] > 0.0 or (race.state == "practice" and i != me):
			_wait[i] = maxf(0.0, _wait[i] - dt)
			k.throttle_in = 0.0
			k.brake_in = 0.0
			k.steer_in = 0.0
			k.brake_hold = true
			continue
		k.brake_hold = false
		var others := []
		for j in karts.size():
			if j != i: others.append(seen[j])
		ais[i].drive(dt, w, others)
	tick_us = Time.get_ticks_usec() - t0


func _process(dt: float) -> void:
	if race == null: return
	for i in karts.size():
		var e := _sounds[i]
		if e != null:
			var nt := karts[i].engine_note()
			e.set_rpm(nt[0], nt[1])
	var in_it := driving()
	hud.visible = in_it and (game == null or game.get("hud") == null or game.hud.visible)
	_game_hud(in_it)
	if game != null and game.get("daynight") != null: circuit.floods(game.daynight.night)
	hud.tick(dt, race, me, Times.lap(track.id), karts[me].linear_velocity.length())
	if _green_t > 0.0:
		_green_t -= dt
		if _green_t <= 0.0: hud.lamps_off()
	# in the game the player's own figure sits in it
	if game != null and game.get("player") != null:
		if in_it and _me_driver == null:
			_me_driver = Driver.new()
			_me_driver.sit(game.player.figure, karts[me])
		elif not in_it and _me_driver != null:
			_me_driver.leave()
			_me_driver = null


## The game's own things on the screen: the car's condition is nobody's business here, and the laps stand under the figures of
## the statistics (stats.gd) if the player has them on.
func _game_hud(in_it: bool) -> void:
	if game == null: return
	var fx = game.get("damage_fx")
	if fx != null and fx.get("hud_box") != null: fx.hud_box.modulate.a = 0.0 if in_it else 1.0
	var nb = game.get("nav_box")          # the sat nav led here, in a car: it has nothing to say on the circuit
	if is_instance_valid(nb): nb.modulate.a = 0.0 if in_it else 1.0
	var st = game.get("stats")
	var y := 66.0
	if st is Control and st.is_visible_in_tree(): y = maxf(y, st.get_global_rect().end.y + 8.0)
	hud.at_height(y)


func _exit_tree() -> void:
	_game_hud(false)
	if _me_driver != null: _me_driver.leave()


func _input(e: InputEvent) -> void:
	if race == null or e.is_echo() or not e.is_pressed() or not driving(): return
	if game != null and (game.get("playing") == false or get_tree().paused): return
	if e.is_action_pressed(&"mission_start"): race_now()
	elif e.is_action_pressed(&"mission_abandon"):
		if visit: leave.emit.call_deferred()
		else: practice()
	elif game == null and e.is_action_pressed(&"reset_car"): put_back(me)
	else: return
	get_viewport().set_input_as_handled()
