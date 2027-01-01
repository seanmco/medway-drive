extends SceneTree
## Car contact sounds (scripts/audio/contact_sound.gd) with the real Car and a hire kart on a made-up floor: the files, the
## right sound at the right moment and strength, no sound twice running, the limit on voices, nothing made per frame.
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 --script res://tools/contact_sound_test.gd      (own APPDATA)
## After `--`: show   prints what is heard
const AudioManager = preload("res://scripts/audio/audio_manager.gd")
const Contact = preload("res://scripts/audio/contact_sound.gd")
const Layers = preload("res://scripts/layers.gd")
const Kart = preload("res://scripts/karts/kart.gd")
const DT := 1.0 / 60.0

class LowGame extends Node:
	var quality := 0

var bad := 0
var g: Node3D
var m: Node
var va: Node
var c: Node
var car: Node3D
var most := 0                 # most voices of the car at once
var peak_sq := 0.0
var peak_sc := 0.0
var peak_br := 0.0
var t_sc := -1.0              # when scrub and squeal were first heard in this scene
var t_sq := -1.0
var clock := 0.0


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST contact_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func _initialize() -> void:
	_run.call_deferred()


func box(size: Vector3, at: Vector3, layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	var s := BoxShape3D.new()
	s.size = size
	var n := CollisionShape3D.new()
	n.shape = s
	b.add_child(n)
	b.position = at
	g.add_child(b)
	return b


func engine_on() -> int:
	var n := 0
	for p in va.engine.players:
		if p.playing: n += 1
	return n


func step(n: int) -> void:
	for i in n:
		await process_frame
		m.tick(DT, car.global_position + Vector3(0, 2, -6))
		clock += DT
		most = maxi(most, c.loops_on() + maxi(engine_on(), 2) + (1 if c.ev.playing else 0))
		peak_sq = maxf(peak_sq, c._squeal_l if c.squeal.playing else 0.0)
		peak_sc = maxf(peak_sc, c._scrub_l if c.scrub.playing else 0.0)
		peak_br = maxf(peak_br, c._brake_l if c.brake.playing else 0.0)
		if c.scrub.playing and t_sc < 0.0: t_sc = clock
		if c.squeal.playing and t_sq < 0.0: t_sq = clock


## The car on the floor, still, then set going at v m/s along +z; the counters start again.
func begin(v := 0.0, at := Vector3.ZERO, hold := 40) -> void:
	va.attach(null)
	car.throttle_in = 0.0
	car.brake_in = 0.0
	car.steer_in = 0.0
	car.handbrake = false
	car.repair()
	car.place(at + Vector3(0, 0.15, 0), Vector3(0, 0, 1))
	for i in hold: await process_frame
	car.linear_velocity = Vector3(0, 0, v)
	await process_frame
	va.attach(car)
	await step(2)
	c.ev.stop()
	c.heard.clear()
	peak_sq = 0.0
	peak_sc = 0.0
	peak_br = 0.0
	t_sc = -1.0
	t_sq = -1.0
	clock = 0.0


func n_of(s: String) -> int:
	return int(c.heard.get(s, 0))


func crashes() -> int:
	var n := 0
	for s: String in c.heard:
		if s.begins_with("tap") or s.begins_with("crunch") or s.begins_with("heavy") or s == "rubber" or s == "land": n += int(c.heard[s])
	return n


func say(what: String) -> void:
	if OS.get_cmdline_user_args().has("show"): print("   %s: %s squeal %.2f scrub %.2f brake %.2f most %d" % [what, str(c.heard), peak_sq, peak_sc, peak_br, most])


func _run() -> void:
	g = Node3D.new()
	root.add_child(g)
	box(Vector3(3000, 2, 3000), Vector3(0, -1, 0), Layers.WORLD)
	m = AudioManager.new()
	g.add_child(m)
	m.set_process(false)          # (after: a node with _process switches itself on as it comes into the tree)
	m.setup(null, false)
	m.place_sounds.dry = true
	va = m.vehicle_audio
	c = va.contact
	_files()
	_picks()
	car = Car.new()
	car.auto_input = true
	car.collision_mask = Layers.CAR_MASK      # as main.gd
	g.add_child(car)
	await _driving()
	await _surfaces()
	await _bumps()
	await _crashes()
	_doors()
	await _limit()
	await _cost()
	await _kart()
	va.attach(null)
	check("out_is_silent", c.loops_on() == 0)
	print("TEST contact %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	quit(1 if bad else 0)


## Every file decoded: there, no clipping, starts and ends at nothing, loops close without a jump.
func _files() -> void:
	var missing := []
	var wrong := []
	var worst := 0.0
	var bytes := 0
	var names: PackedStringArray = Contact.all_files()
	for n in names:
		var s: AudioStream = m.stream(n)
		if s == null:
			missing.append(n)
			continue
		bytes += FileAccess.get_file_as_bytes("res://assets/audio/%s.ogg" % n).size()
		var loop: bool = Contact.is_loop(n)
		if (s as AudioStreamOggVorbis).loop != loop: wrong.append(n + " loop flag")
		var len := int(s.get_length() * AudioServer.get_mix_rate())
		var pb := s.instantiate_playback()
		pb.start(0.0)
		var a := pb.mix_audio(1.0, len * 2 if loop else len)
		var top := 0.0
		var jump := 0.0
		for i in range(1, a.size()):
			top = maxf(top, absf(a[i].x))
			jump = maxf(jump, absf(a[i].x - a[i - 1].x))
		worst = maxf(worst, top)
		if top > 0.95 or top < 0.2: wrong.append("%s peak %.2f" % [n, top])
		if loop:
			var seam := 0.0
			var inside := 0.0
			for i in range(1, a.size()):
				var j := absf(a[i].x - a[i - 1].x)
				if absi(i - len) < 300: seam = maxf(seam, j)
				elif i < len - 300: inside = maxf(inside, j)
			if seam > inside * 1.05: wrong.append("%s seam %.3f over %.3f" % [n, seam, inside])
		else:
			var tail := 0.0
			for i in range(maxi(0, a.size() - 200), a.size()): tail = maxf(tail, absf(a[i].x))
			var head := 0.0
			for i in 4: head = maxf(head, absf(a[i].x))
			if head > 0.06 or tail > 0.02: wrong.append("%s head %.3f tail %.3f" % [n, head, tail])
	check("files", missing.is_empty() and wrong.is_empty(), "%d files, %.2f MB, loudest sample %.2f, missing %s, wrong %s" % [names.size(), bytes / 1048576.0, worst, str(missing), str(wrong)])
	check("small", bytes < 4 * 1048576)


func _picks() -> void:
	var twice := 0
	var unused := []
	for s: String in Contact.SETS:
		var seen := {}
		var was: AudioStream = null
		for i in 120:
			var p: AudioStream = c.pick(s)
			if p == was: twice += 1
			was = p
			seen[p] = true
		if seen.size() != int(Contact.SETS[s]): unused.append(s)
	check("never_twice_running", twice == 0 and unused.is_empty(), "%d sets, 120 each, repeats %d, unused %s" % [Contact.SETS.size(), twice, str(unused)])
	c.heard.clear()


func _driving() -> void:
	await begin(0.0)
	await step(60)
	check("still_is_silent", not c.scrub.playing and not c.squeal.playing and not c.brake.playing and c.heard.is_empty(), str(c.heard))
	await begin(15.0)
	await step(90)
	check("straight_no_slip", peak_sq == 0.0 and peak_sc < 0.05 and c.heard.is_empty(), "scrub %.2f %s" % [peak_sc, str(c.heard)])
	# a gentle stop: pads, no squeal, no tyres
	await begin(14.0)
	car.brake_in = 0.35
	await step(20)
	var soft: float = c.brake.volume_db
	await step(160)
	say("gentle stop")
	check("gentle_stop", peak_br > 0.2 and n_of("brake_squeal") == 0 and peak_sq == 0.0 and not c.brake.playing, "brake %.2f" % peak_br)
	# a hard one: louder pads, the tyres scrub before they squeal, one squeal of the brakes just before it stands
	await begin(25.0)
	car.brake_in = 1.0
	await step(20)
	var hard: float = c.brake.volume_db
	var at := -1.0
	for i in 200:
		await step(1)
		if at < 0.0 and n_of("brake_squeal") > 0: at = car.linear_velocity.length()
	say("hard stop")
	check("hard_stop", hard > soft + 4.0 and n_of("brake_squeal") == 1 and at > 0.3 and at < 2.6, "pads %.1f against %.1f dB, squeal once at %.1f m/s" % [hard, soft, at])
	check("hard_stop_tyres", t_sc >= 0.0 and t_sq > t_sc and peak_sq < 0.6, "scrub from %.2f s, squeal from %.2f s, at most %.2f" % [t_sc, t_sq, peak_sq])
	check("loops_stop", not c.scrub.playing and not c.squeal.playing and not c.brake.playing)
	# a bend near the limit
	await begin(16.0)
	car.throttle_in = 0.5
	car.steer_in = 0.35
	await step(80)
	var mild := peak_sq
	await begin(16.0)
	car.throttle_in = 0.5
	car.steer_in = 1.0
	await step(150)
	say("bend")
	check("bend", peak_sc > 0.3 and t_sc >= 0.0 and (t_sq < 0.0 or t_sq >= t_sc) and mild <= peak_sq and c.load_now > 1.05, "scrub %.2f squeal %.2f load %.2f" % [peak_sc, peak_sq, c.load_now])
	# the handbrake: ratchet, slide, release; at a standstill too
	await begin(18.0)
	car.handbrake = true
	await step(30)
	var p1: float = c.squeal.pitch_scale
	var lo := 9.0
	var hi := 0.0
	for i in 80:
		await step(1)
		lo = minf(lo, c.squeal.pitch_scale)
		hi = maxf(hi, c.squeal.pitch_scale)
	car.handbrake = false
	await step(40)
	say("handbrake")
	check("handbrake_moving", n_of("hand_on") == 1 and n_of("hand_off") == 1 and peak_sq > 0.5 and not c.squeal.playing, "%s squeal %.2f" % [str(c.heard), peak_sq])
	check("squeal_moves", hi - lo > 0.01 and p1 > 0.6, "pitch %.3f to %.3f" % [lo, hi])
	await begin(0.0)
	car.handbrake = true
	await step(60)
	car.handbrake = false
	await step(30)
	check("handbrake_still", n_of("hand_on") == 1 and n_of("hand_off") == 1 and peak_sq == 0.0, str(c.heard))


func _surfaces() -> void:
	var got := {}
	for s in ["asphalt", "cobble", "gravel", "grass", "wet"]:
		va.surface_probe = func(_p: Vector3) -> String: return "asphalt" if s == "wet" else s
		c.wet_override = 1.0 if s == "wet" else 0.0
		await begin(18.0)
		await step(40)
		car.handbrake = true
		await step(50)
		got[s] = [c.scrub.stream, peak_sq if c.squeal.playing else 0.0, c.squeal.volume_db if c.squeal.playing else -80.0, peak_sc]
	c.wet_override = 0.0
	va.surface_probe = Callable()
	va.surface = "asphalt"
	var kinds := {}
	var silent := []
	for s in got:
		kinds[got[s][0]] = true
		if got[s][3] < 0.3: silent.append(s)
	check("surfaces", kinds.size() == 5 and silent.is_empty(), "%d different, silent %s" % [kinds.size(), str(silent)])
	check("no_squeal_on_loose", got.gravel[1] == 0.0 and got.grass[1] == 0.0 and got.wet[2] < got.asphalt[2] - 4.0 and got.cobble[2] < got.asphalt[2] - 2.0,
		"asphalt %.1f cobble %.1f wet %.1f dB" % [got.asphalt[2], got.cobble[2], got.wet[2]])
	await begin(0.0)
	await step(40)


func _bumps() -> void:
	# one side up a 9 cm kerb; then both sides over a 6 cm ridge, slow and fast
	var k := box(Vector3(1.6, 0.18, 12), Vector3(1.05, 0, 14), Layers.WORLD)
	await begin(9.0)
	await step(110)
	say("kerb")
	check("kerb", n_of("kerb") >= 1 and crashes() == 0, str(c.heard))
	k.free()
	var r := box(Vector3(8, 0.12, 0.5), Vector3(0, 0, 10), Layers.WORLD)
	var vol := []
	for v in [4.0, 13.0]:
		await begin(v)
		var top := -80.0
		for i in int(18.0 / v * 60.0):
			await step(1)
			if c.ev.playing: top = maxf(top, c.ev.volume_db)
		say("ridge at %.0f" % v)
		vol.append(top)
		check("bump_%d" % int(v), n_of("bump") + n_of("kerb") >= 1 and crashes() == 0, str(c.heard))
	check("bump_by_strength", vol[1] > vol[0], "%.1f and %.1f dB" % vol)
	r.free()
	# dropped from 1.5 m
	await begin(0.0)
	car.global_position.y += 1.5
	await step(80)
	say("drop")
	check("drop", n_of("land") == 1 and n_of("heavy_car") == 0, str(c.heard))


func _crashes() -> void:
	for what in [["wall", Layers.WORLD], ["car", Layers.CARS], ["wood", Layers.TRUNKS]]:
		var w := box(Vector3(10, 4, 1) if what[0] != "wood" else Vector3(0.6, 5, 0.6), Vector3(0, 2, 8), what[1])
		var last := -99.0
		for v in [[4.5, "tap_"], [9.5, "crunch_"], [20.0, "heavy_"]]:
			var h0: int = va.hits
			await begin(v[0])
			var vol := -99.0
			for i in 130:
				await step(1)
				if va.hits > h0 and vol < -90.0: vol = c.ev.volume_db
			say("%s at %.1f, dv %.1f" % [what[0], v[0], va.last_hit_dv])
			check("crash_%s_%d" % [what[0], int(v[0])], n_of(v[1] + what[0]) >= 1 and va.hits > h0 and vol > last, "dv %.1f %s %.1f dB" % [va.last_hit_dv, str(c.heard), vol])
			last = vol
		w.free()
	# a light touch: heard, but no hit
	var w2 := box(Vector3(10, 4, 1), Vector3(0, 2, 5), Layers.WORLD)
	var h1: int = va.hits
	await begin(2.2)
	await step(120)
	check("touch", va.hits == h1 and crashes() >= 1 and crashes() <= 2, str(c.heard))
	w2.free()
	# a bump does not cut a crash off, a worse crash does
	await begin(0.0)
	c.crash(car.global_position, 18.0)
	var s: AudioStream = c.ev.stream
	c.event("bump", 0.0, 1.0, Contact.P_BUMP)
	var kept: bool = c.ev.stream == s
	c.crash(car.global_position, 25.0)
	check("crash_goes_first", kept and c.ev.stream != s)


func _doors() -> void:
	c.heard.clear()
	var p0: int = m.played
	for st in ["civic", "van", "suv", "mini"]:
		m.car_door(Vector3.ZERO, true, st)
		m.car_door(Vector3.ZERO, false, st)
	m.car_door(Vector3.ZERO, true)
	check("doors", m.played == p0 + 9 and n_of("door_open_std") == 2 and n_of("door_shut_std") == 1 and n_of("door_open_heavy") == 2 and n_of("door_shut_heavy") == 2
		and n_of("door_open_old") == 1 and n_of("door_shut_old") == 1, str(c.heard))


## Everything at once: horn, nitrous, whistle, scrape, wind, rolling, slide and brakes.
func _limit() -> void:
	for low in [false, true]:
		var lg := LowGame.new()
		await begin(40.0)
		if low: m.game = lg
		most = 0
		va.set_horn(true)
		va._whistle_to = 1.0
		car.nos_active = true
		car.scraping = true
		car.handbrake = true
		car.brake_in = 0.8
		for i in 60:
			await process_frame
			car.nos_active = true
			car.scraping = true
			va.update(DT)
			if i == 30: c.crash(car.global_position, 9.0)
			if i > 20: most = maxi(most, c.loops_on() + maxi(engine_on(), 2) + (1 if c.ev.playing else 0))
		check("voices_low" if low else "voices", most == (6 if low else 8) and va.horn.playing and c.squeal.playing, "at most %d" % most)
		va.set_horn(false)
		va._whistle_to = 0.0
		car.scraping = false
		car.nos_active = false
		m.game = null
		lg.free()


func _cost() -> void:
	await begin(20.0)
	car.steer_in = 0.6
	car.throttle_in = 0.6
	await step(60)
	var o0 := Performance.get_monitor(Performance.OBJECT_COUNT)
	var n0 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var p0: int = m.played
	var t0 := Time.get_ticks_usec()
	for i in 3000: va.update(DT)
	var us := (Time.get_ticks_usec() - t0) / 3000.0
	var made := Performance.get_monitor(Performance.OBJECT_COUNT) - o0
	check("nothing_made_per_frame", made <= m.played - p0 + 6 and Performance.get_monitor(Performance.OBJECT_NODE_COUNT) == n0, "objects %+d, one-shots %d in 3000 frames" % [made, m.played - p0])
	check("cost", us < 120.0, "vehicle_audio.update %.1f us a frame" % us)


func _kart() -> void:
	va.attach(null)
	car.queue_free()
	await process_frame
	car = Kart.new()
	car.auto_input = true
	g.add_child(car)
	car.driver_present = true
	await begin(0.0)
	await step(30)
	car.throttle_in = 1.0
	await step(240)
	var calm: bool = peak_sq == 0.0 and c.heard.is_empty()
	car.steer_in = 1.0
	await step(90)
	say("kart")
	check("kart_slides", calm and peak_sq > 0.2, "%s squeal %.2f" % [str(c.heard), peak_sq])
	var w := box(Vector3(10, 4, 1), Vector3(0, 2, 10), Layers.WORLD)
	await begin(10.0)
	await step(90)
	say("kart wall")
	check("kart_crash", n_of("rubber") >= 1 and crashes() == n_of("rubber") and n_of("brake_squeal") == 0 and n_of("hand_on") == 0, str(c.heard))
	w.free()
