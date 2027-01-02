extends Node
## Flying (docs/PLAN_FULL.md "Airports and planes"): keeps the aircraft of Rochester Airport where they stand, hands the
## player the camera, dials, sound and keys while he flies one, and sees that nothing goes wrong round the edges.
##
## main.gd: `air = Air.new(); add_child(air); air.setup(self)` at the end of _setup_story(). Everything else reads the game
## from here, so main.gd, car_entry.gd and the tile code know nothing of aircraft: they are in game.boats, which car_entry
## already looks through. Tests: tools/air_test.gd (physics on a flat field), tools/air_game_test.gd (the real map).
##
## While he flies: camera modes 0 outside, 1 cockpit, 2 further out (the "camera" key, as in a car); right mouse looks round;
## E is refused in the air; the haze moves out as he climbs (far_view) so the towns can be seen; at the edge of the map the
## aircraft turns itself back; in water, or left as a wreck, it is home and whole again once he is away from it.
##
## POLICE HOOK: nothing answers yet. `taken(aircraft)` is sent when he gets into one, and `police_answer`, if somebody sets it,
## is called with (aircraft) once a second while he is in the air.

const Aircraft = preload("res://scripts/aircraft.gd")
const AircraftModel = preload("res://scripts/aircraft_model.gd")
const Airfield = preload("res://scripts/airfield.gd")
const AirHud = preload("res://scripts/air_hud.gd")
const Synth = preload("res://scripts/audio/synth.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")
const Controls = preload("res://scripts/controls.gd")

signal taken(aircraft: Node3D)
signal landed(aircraft: Node3D)

const SPAWN_R := 1500.0
const DROP_R := 2300.0
const EDGE := 700.0                  # m inside the edge of the map where it begins to turn back
const CEILING := 900.0               # m over the ground: above it the climb fades
var far_view := [4000.0, 5500.0, 7500.0, 9000.0]       # m the haze may move out to when high, Low to Ultra (the simple map reaches everywhere)
const NO_MAP := [1500.0, 2200.0, 3400.0, 4200.0]       # ... without the simple map
## Full tiles from the air (main.gd _full_r()): all of them below LOW m over the ground, none started above HIGH, where the simple
## map (far_map.gd) does. The height counted is the one he will have in DOWN_T s if he is coming down; speed over 35 m/s counts as
## more height, for at speed they come too late to be of use.
const LOW := 70.0
const HIGH := 260.0
const DOWN_T := 14.0
const SPEED_K := 2.0
const LIFE := 170.0                  # m: above it no traffic and no people are made; they come back 30 m lower
const MOUSE_K := 0.0042
const WET_OUT := 3.0                 # s afloat before he is brought ashore
const WET_FAR := 6.0                 # s: no bank found at all: back to his car
## The start from the menu, on foot beside the aircraft: Airfield.FIELDS has the places; these are Rochester's.
const START := Vector2(-1795.0, 4628.0)
const ARRIVE := Vector2(-1793.0, 4630.5)
const ACTIONS := [
	["air_power", [KEY_W], [JOY_AXIS_TRIGGER_RIGHT, 1.0]], ["air_less", [KEY_S], [JOY_AXIS_TRIGGER_LEFT, 1.0]],
	["air_left", [KEY_A, KEY_LEFT], [JOY_AXIS_LEFT_X, -1.0]], ["air_right", [KEY_D, KEY_RIGHT], [JOY_AXIS_LEFT_X, 1.0]],
	["air_up", [KEY_DOWN], [JOY_AXIS_LEFT_Y, 1.0]], ["air_down", [KEY_UP], [JOY_AXIS_LEFT_Y, -1.0]],
	["air_brake", [KEY_SPACE], []],
]

var game: Node = null
var hud: Control = null
var police_answer := Callable()
var mouse_flying := true
var fleet := {}                      # id -> {id, style, scheme, letters, home: Vector3 (y unknown), home_yaw, node, pos, yaw, damage, away}
var me: Node3D = null                # the aircraft he is in
var _t := 0.0
var _night := -1.0
var _cam_dir := Vector3.BACK
var _cam_up := 0.0
var _have_cam := false
var _view_moved := false
var _board := ""                     # after a load: get into this one once it stands there
var _board_t := 0.0
var _warn: AudioStreamPlayer = null
var _rotor: AudioStreamPlayer3D = null
var _fx: Node = null
var _wind_t := 0.0
var _said_edge := 0.0
var _police_t := 0.0
var _wet_t := 0.0
var _held := []                      # the aerial view is open: [speed, spin] of the aircraft, which waits
var _busy := false
var _arriving := false
var _field := "rochester"            # where he starts
var _hinted := ""
var _life_off := false


func setup(g: Node) -> void:
	game = g
	process_priority = 5             # after main.gd has set its camera
	process_physics_priority = -5    # before car_entry.gd reads the key
	_ensure_actions()
	for s in Airfield.STANDS:
		fleet[s[0]] = {"id": s[0], "style": s[1], "scheme": s[2], "letters": s[3], "home": Vector2(s[4], s[5]), "home_yaw": float(s[6]),
			"node": null, "pos": Vector3(s[4], NAN, s[5]), "yaw": float(s[6]), "damage": 0.0, "away": false}
	hud = AirHud.new()
	hud.name = "AirHud"
	var under = g.get("hud")
	if under is Control: (under as Control).add_child(hud)
	else: add_child(hud)
	hud.visible = false
	if g.get("car_entry") != null:
		g.car_entry.entered.connect(_on_entered)
		g.car_entry.exited.connect(_on_exited)
	_warn = AudioStreamPlayer.new()
	_warn.bus = "SFX"
	_warn.stream = _warn_tone()
	_warn.volume_db = -14.0
	add_child(_warn)
	_rotor = AudioStreamPlayer3D.new()
	_rotor.bus = "SFX"
	_rotor.unit_size = 14.0
	_rotor.max_distance = 600.0
	add_child(_rotor)


## The rows of controls.gd make these (and let him change them); without them the standard keys are made here.
static func _ensure_actions() -> void:
	for a in ACTIONS:
		if InputMap.has_action(a[0]): continue
		InputMap.add_action(a[0], 0.12)
		for k in a[1]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a[0], e)
		if not (a[2] as Array).is_empty():
			var j := InputEventJoypadMotion.new()
			j.axis = a[2][0]
			j.axis_value = a[2][1]
			InputMap.action_add_event(a[0], j)


## A stall horn: a plain reedy tone, made here.
static func _warn_tone() -> AudioStreamWAV:
	var n := 2205
	var d := PackedByteArray()
	d.resize(n * 2)
	for i in n:
		var p := fposmod(i * 440.0 / 22050.0, 1.0)
		d.encode_s16(i * 2, int((0.35 if p < 0.3 else -0.15) * 14000.0 + sin(TAU * i * 880.0 / 22050.0) * 3000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.data = d
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	return w


func flying() -> bool:
	return me != null and is_instance_valid(me)


func airborne() -> bool:
	return flying() and not me.on_ground and me.agl > 0.6


func _key(p: Vector3) -> String:
	return "%d_%d" % [floori(p.x / 1000.0), floori(p.z / 1000.0)]


## How far round p the far ground may be left out: up to the nearest tile that is not ready. (The far ground has a hole where
## the detailed tiles are; from the air a tile that was not there yet showed as a flat grey gap.)
func hole(p: Vector3, most: float) -> float:
	for i in range(floori((p.x - most) / 1000.0), floori((p.x + most) / 1000.0) + 1):
		for k in range(floori((p.z - most) / 1000.0), floori((p.z + most) / 1000.0) + 1):
			var key := "%d_%d" % [i, k]
			if game.index.has(key) and game.tiles.get(key, {}).get("state", "") != "ready": most = minf(most, game._rect_dist(i, k, p))
	return maxf(most, 0.0)


## How far round the aircraft full tiles are started; most: as far as on the ground.
func full_reach(most: float) -> float:
	var h: float = me.agl
	var down := -minf(me.linear_velocity.y, 0.0)
	h = h - down * DOWN_T + maxf(me.airspeed - 35.0, 0.0) * SPEED_K * smoothstep(LOW * 0.6, LOW, h)
	var r := most * (1.0 - smoothstep(LOW, HIGH, h))
	return r if r > 150.0 else -1.0


## No traffic, no people while he is high up.
func _street_life() -> void:
	var off: bool = airborne() and not game.aerial and me.agl > (LIFE - 30.0 if _life_off else LIFE)
	if off == _life_off: return
	_life_off = off
	game.traffic.resting = off
	game.pedestrians.resting = off


## Aircraft are for free roam: not while a job runs (the steps of a job ask for the car or a boat).
func allowed() -> bool:
	var m = game.get("missions")
	return m == null or (m.active as Dictionary).is_empty()


## An action's key, or the gamepad's button if that was used last.
func _key_of(a: String) -> String:
	var mn = game.get("menus")
	return Controls.pad_name(a) if mn != null and mn.by_pad else Controls.key_name(a)


## Free roam from the apron, on foot beside the aircraft (menu.gd start_flying()).
func begin_here(field := "rochester") -> void:
	_field = field if Airfield.FIELDS.has(field) else "rochester"
	var f: Dictionary = Airfield.FIELDS[_field]
	game._start_at(f.start, f.name, "Aeroplanes and helicopters", f.name)
	_arriving = true


func _arrive() -> void:
	_arriving = false
	var f: Dictionary = Airfield.FIELDS[_field]
	var at: Vector2 = f.arrive
	game.car_entry.start_on_foot(Vector3(at.x, Terrain.ground(at.x, at.y) + 0.1, at.y), f.look)
	game._snap_camera()


## Beside an aircraft, said once each time he walks up to one.
func _hint() -> void:
	var ce: Node = game.car_entry
	if ce.state != ce.FOOT:
		_hinted = ""
		return
	var p: Vector3 = game.player.global_position
	var near := ""
	for id in fleet:
		var n = fleet[id].node
		if n == null or not is_instance_valid(n) or n.wrecked: continue
		if n.gap(p) < 2.4: near = id
		elif id == _hinted and n.gap(p) < 8.0 and near == "": near = id
	if near != "" and near != _hinted:
		var f: Dictionary = fleet[near]
		game._message("%s: fly the %s %s" % [_key_of("enter_car"), String(f.style).capitalize(), f.letters] if allowed() else "Finish the job first, then you can fly.")
	_hinted = near


## The aerial view stops the game round him: the aircraft waits where it is and flies on afterwards.
func _hold(on: bool) -> void:
	if on != _held.is_empty(): return
	if on:
		_held = [me.linear_velocity, me.angular_velocity]
		me.freeze = true
		me.set_physics_process(false)
	else:
		me.set_physics_process(true)
		me.freeze = false
		me.linear_velocity = _held[0]
		me.angular_velocity = _held[1]
		_held = []


## Is something open over the game that has the keys or the mouse?
func _something_open() -> bool:
	if game.big_map.visible or game.aerial or (game.director != null and game.director.active): return true
	var iv = game.get("inventory")
	return iv != null and iv.is_open()


func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED and me != null: _mouse_back.call_deferred()


## Is the solid ground of that place in?
func ground_ready(p: Vector3) -> bool:
	var t: Dictionary = game.tiles.get(_key(p), {})
	return t.get("state", "") == "ready"


# ---------- where they stand ----------

func _tend() -> void:
	if not game.playing or game.waiting_spawn or game.aerial: return
	var at: Vector3 = game.car_entry.focus_position()
	for id in fleet:
		var f: Dictionary = fleet[id]
		var n: Node3D = f.node if f.node != null and is_instance_valid(f.node) else null
		if n == null:
			f.node = null
			var d := Vector2(at.x - f.pos.x, at.z - f.pos.z).length()
			if d < SPAWN_R and ground_ready(f.pos): _bring(f)
			continue
		if n == me: continue
		f.pos = n.global_position
		f.yaw = atan2(n.fwd().x, n.fwd().z)
		f.damage = n.damage
		var far := at.distance_to(f.pos)
		var lost: bool = n.wrecked or n.in_water or f.pos.y < Terrain.height(f.pos.x, f.pos.z) - 20.0
		if (lost and far > 250.0) or (f.away and not n.freeze and not n.on_ground and n.since_ground > 20.0):
			send_home(id)
		elif far > DROP_R or not ground_ready(f.pos):
			_put_away(f)


func _bring(f: Dictionary) -> void:
	var p: Vector3 = f.pos
	if is_nan(p.y) or not f.away:
		p.y = Terrain.ground(p.x, p.z)
		if f.id == "tourer_2": p.y = Airfield.floor_of("hangar_c") + 0.05
	var n: Node3D = Aircraft.spawn(game, f.style, p, f.yaw, f.scheme, f.letters)
	n.ground_ready = ground_ready
	n.may_board = allowed
	n.damage = f.damage
	n.reset_wanted.connect(_on_reset.bind(f.id))
	n.wrecked_now.connect(_on_wreck.bind(f.id))
	n.crashed.connect(_on_crash.bind(f.id))
	n.set_meta("air_id", f.id)
	f.node = n
	game.boats.append(n)
	if game.daynight != null and game.daynight.night > 0.4 and f.away: n.set_lights(true)


func _put_away(f: Dictionary) -> void:
	var n = f.node
	f.node = null
	if n != null and is_instance_valid(n):
		game.boats.erase(n)
		if _fx != null and _fx.car == n: _fx.attach(null)
		n.queue_free()


## Back on its stand, whole.
func send_home(id: String) -> void:
	var f: Dictionary = fleet[id]
	if f.node == me: me = null
	_put_away(f)
	f.pos = Vector3(f.home.x, NAN, f.home.y)
	f.yaw = f.home_yaw
	f.damage = 0.0
	f.away = false


func _on_reset(id: String) -> void:
	# R in the air, on the ground or in a wreck: home and whole with him in it, as a car goes back to the road. Too far from
	# the airfield it is refused in the air (it flies on), and on the ground it is set on its wheels where it is.
	# Called from the aircraft's physics step (aircraft.gd unstick()).
	var f: Dictionary = fleet[id]
	var n: Node3D = f.node
	if n == null: return
	if n != me: return
	var p := Vector3(f.home.x, 0.0, f.home.y)
	if n.global_position.distance_to(Vector3(p.x, n.global_position.y, p.z)) < 900.0 and ground_ready(p):
		p.y = Terrain.ground(p.x, p.z)
		if id == "tourer_2": p.y = Airfield.floor_of("hangar_c") + 0.05
		n.place(p, Vector3(sin(f.home_yaw), 0.0, cos(f.home_yaw)))
		_have_cam = false
		game._message("Back on its stand.")
	elif n.on_ground or (n.get_contact_count() > 0 and n.airspeed < 3.0):
		n.place(Vector3(n.global_position.x, n._under + 0.05, n.global_position.z), n.fwd())
		game._message("Back on its wheels.")
	else:
		game._message("Land first, or fly nearer to the airfield.")


func _on_crash(points: float, id: String) -> void:
	var n: Node3D = fleet[id].node
	if n == null or n != me: return
	if points >= 4.0 and not n.wrecked: game._message("Hard knock: %d%% damage" % roundi(n.damage))


func _on_wreck(id: String) -> void:
	if me != null and fleet[id].node == me:
		game._message("In the water!" if me.in_water else "Wrecked. Get out!")


# ---------- him in it ----------

func _on_entered(v: Node) -> void:
	if v == null or v.get("IS_AIRCRAFT") == null:
		return
	me = v
	var f: Dictionary = fleet.get(str(v.get_meta("air_id", "")), {})
	if not f.is_empty(): f.away = true
	_have_cam = false
	hud.watch(me)
	game.player.capture_mouse(true)
	if me.is_heli():
		game._message("Hold %s to climb, %s to come down; %s to fly. %s gets out on the ground." % [_key_of("air_power"), _key_of("air_less"), "left stick" if game.menus.by_pad else "arrows or mouse", _key_of("enter_car")])
	else:
		game._message("Hold %s for power; at %d %s pull back (%s). %s gets out on the ground." % [_key_of("air_power"), roundi(PlaySettings.speed(25.0)), "km/h" if PlaySettings.kmh else "mph", "left stick" if game.menus.by_pad else "%s or mouse" % _key_of("air_up"), _key_of("enter_car")])
	taken.emit(me)


func _on_exited(v: Node) -> void:
	if v == me and me != null: _leave()


func _leave() -> void:
	if not _held.is_empty() and is_instance_valid(me): me.set_physics_process(true)
	_held = []
	_busy = false
	if is_instance_valid(me):
		me.hands_off = false
		me.cabin(false)
	me = null
	hud.visible = false
	_warn.stop()
	_rotor.stop()
	_view_back()
	_wet_t = 0.0
	if is_instance_valid(game.player.figure): game.player.figure.visible = true


func _physics_process(dt: float) -> void:
	if game == null: return
	var ce: Node = game.car_entry
	var v = ce.vehicle
	# seated without the signal (a loaded game), or taken out of it by a scene, a menu or a new start
	if me == null and ce.driving() and v != null and is_instance_valid(v) and v.get("IS_AIRCRAFT") != null: _on_entered(v)
	elif me != null and (not is_instance_valid(me) or v != me or ce.state == ce.FOOT):
		var left = me if is_instance_valid(me) else null
		_leave()
		if left != null and not left.on_ground: send_home(str(left.get_meta("air_id")))
	if me == null: return
	if not game.playing:
		me.freeze = true
		return
	_hold(game.aerial)
	if game.aerial: return
	me.hands_off = _something_open()
	# getting out only on the ground
	if ce.state == ce.EXIT_WAIT and not me.on_ground and not me.wrecked:
		ce.state = ce.DRIVE
		me.driver_present = true
		game._message("Land first.")
	elif ce.state == ce.EXIT_WAIT and me.wrecked and me.linear_velocity.length() < 3.0 and not me.in_water:
		ce._begin_exit()
	_edge(dt)
	# in the water: after a moment he is on the nearest road, the aircraft goes home
	_wet_t = _wet_t + dt if me.in_water else 0.0
	if _wet_t > WET_OUT: _swim_out()
	if airborne():
		_police_t -= dt
		if _police_t <= 0.0:
			_police_t = 1.0
			if police_answer.is_valid(): police_answer.call(me)


func _swim_out() -> void:
	var p := me.global_position
	var id := str(me.get_meta("air_id"))
	# the nearest dry bank, and from there the nearest road that is dry too (some paths run over the mud)
	var ashore := Vector3.INF
	for k in range(1, 170):
		for j in 16:
			var q := Vector2(p.x, p.z) + Vector2.from_angle(TAU * j / 16.0) * 15.0 * k
			if game._water_at(q.x, q.y) or not ground_ready(Vector3(q.x, 0, q.y)) or Terrain.ground(q.x, q.y) < game.water_level + 1.0: continue
			var n: Dictionary = game.nearest_road(q, 4, false)
			if n.is_empty() or n.h < game.water_level + 1.0 or game._water_at(n.point.x, n.point.y): continue
			if ashore == Vector3.INF or p.distance_to(Vector3(n.point.x, n.h, n.point.y)) < p.distance_to(ashore): ashore = Vector3(n.point.x, n.h, n.point.y)
		if ashore != Vector3.INF: break
	if ashore == Vector3.INF:
		if _wet_t < WET_FAR: return                # the land there may still be loading
		_wet_t = 0.0
		_leave()
		game.car_entry.start_in_car()
		send_home(id)
		game._message("Splash! Fished out, and back in your car.")
		return
	_wet_t = 0.0
	var node := me
	_leave()
	game.car_entry.vehicle = game.car
	game.car_entry.start_on_foot(ashore + Vector3.UP * 0.3, 0.0)
	if is_instance_valid(node): send_home(id)
	game._message("Splash! Back on dry land.")


## Softly round at the edge of the map, and no higher than CEILING.
func _edge(dt: float) -> void:
	var m: Dictionary = game.meta
	var p := me.global_position
	var x0 := float(m.x0) + EDGE
	var z0 := float(m.z0) + EDGE
	var x1 := float(m.x0) + float(m.w) - EDGE
	var z1 := float(m.z0) + float(m.h) - EDGE
	var out := Vector2(minf(p.x - x0, 0.0) + maxf(p.x - x1, 0.0), minf(p.z - z0, 0.0) + maxf(p.z - z1, 0.0))
	_said_edge -= dt
	if out == Vector2.ZERO:
		me.turn_back = move_toward(me.turn_back, 0.0, dt)
	else:
		var home := Vector3(clampf(p.x, x0 + 400.0, x1 - 400.0) - p.x, 0.0, clampf(p.z, z0 + 400.0, z1 - 400.0) - p.z).normalized()
		var f: Vector3 = me.fwd()
		f.y = 0.0
		var ang := f.normalized().signed_angle_to(home, Vector3.UP)
		var k := clampf(out.length() / 250.0, 0.25, 1.0)
		me.turn_back = move_toward(me.turn_back, clampf(ang * 1.6, -1.0, 1.0) * k if absf(ang) > 0.25 else 0.0, dt * 1.5)
		if _said_edge <= 0.0:
			_said_edge = 12.0
			game._message("Edge of the map: turning back.")
	# a helicopter also goes backwards and sideways: pushed back in, the harder the further out and the faster it leaves
	if out != Vector2.ZERO and me.is_heli():
		var inward := Vector3(-out.x, 0.0, -out.y).normalized()
		var away := maxf(-me.linear_velocity.dot(inward), 0.0)
		me.apply_central_force(inward * me.mass * clampf(out.length() / 250.0, 0.0, 1.5) * (3.5 + away * 0.4))
	if me.agl > CEILING: me.apply_central_force(Vector3.DOWN * me.mass * clampf((me.agl - CEILING) * 0.03, 0.0, 6.0))


# ---------- mouse ----------

func _input(e: InputEvent) -> void:
	if me == null or not is_instance_valid(me) or not game.playing or get_tree().paused: return
	var au = game.get("audio")
	if au != null and au.radio != null and au.radio.wheel_open: return      # the mouse is choosing a station
	if e is InputEventMouseMotion and mouse_flying and not game.orbit_held and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		me.mouse_stick += Vector2(-e.relative.x, e.relative.y) * MOUSE_K * PlaySettings.mouse_k()
		me.mouse_stick = me.mouse_stick.limit_length(1.0)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and not e.pressed:
		_mouse_back.call_deferred()


func _mouse_back() -> void:
	if me != null and game.playing and not get_tree().paused and not game.big_map.visible: game.player.capture_mouse(true)


# ---------- every frame ----------

func _process(dt: float) -> void:
	if game == null: return
	var night: float = game.daynight.night if game.daynight != null else 0.0
	if absf(night - _night) > 0.01:
		_night = night
		Airfield.set_night(night)
	if _arriving and not game.playing: _arriving = false      # he went back to the menu
	if _arriving and not game.waiting_spawn: _arrive()
	_t -= dt
	if _t <= 0.0:
		_t = 0.4
		_tend()
		if game.playing and not game.waiting_spawn: _hint()
		_socks()
		if _board != "": _try_board(0.4)
	var cp: Vector3 = game.cam.global_position if game.cam != null else Vector3.ZERO
	for id in fleet:
		var n = fleet[id].node
		if n != null and is_instance_valid(n): n.set_lod(0.0 if n == me else cp.distance_to(n.global_position))
	_street_life()
	if me == null or not is_instance_valid(me): return
	if not game.playing or game.waiting_spawn: return
	var open := _something_open()
	if _busy and not open: _mouse_back()
	_busy = open
	if game.aerial: return
	# the mouse's part of the stick goes back to the middle by itself
	me.mouse_stick = me.mouse_stick.lerp(Vector2.ZERO, 1.0 - exp(-dt * (1.1 if mouse_flying else 20.0)))
	if game.director == null or not game.director.active:
		_camera(dt)
	hud.visible = game.hud.visible and not game.big_map.visible
	hud.cockpit = game.cam_mode == 1
	hud.refresh(dt)
	var df = game.get("damage_fx")
	if df != null and df.hud_box != null: df.hud_box.visible = false      # that bar is the parked car's
	_view_out()
	_sound(dt)


func _camera(dt: float) -> void:
	if game.aerial or game.car_entry.camera_on_foot(): return
	var cam: Camera3D = game.cam
	var b := me.global_transform.basis.orthonormalized()
	var p := me.global_transform * Vector3(0, 1.1, 0)
	var seen := true
	me.cabin(game.cam_mode == 1 and _night > 0.35)
	var oy: float = game.orbit_yaw
	var op: float = game.orbit_pitch
	if game.cam_mode == 1:
		seen = false
		var look := b.z.rotated(b.y, oy)
		look = look.rotated(look.cross(b.y).normalized(), op * 0.8 - 0.07)
		cam.global_transform = Transform3D(Basis.looking_at(look, b.y), me.to_global(me.eye_local()))
		cam.fov = 74.0 + PlaySettings.fov
	else:
		var f := b.z
		if me.airspeed > 12.0 and not me.on_ground: f = f.lerp(me.linear_velocity.normalized(), 0.5)
		var flat := Vector3(f.x, 0.0, f.z)
		flat = flat.normalized() if flat.length() > 0.1 else _cam_dir
		var k := 1.0 if not _have_cam else 1.0 - exp(-dt * 3.2)
		_cam_dir = _cam_dir.lerp(flat, k).normalized() if _cam_dir.dot(flat) > -0.98 else flat
		_cam_up = lerpf(_cam_up, clampf(f.y, -0.6, 0.6), k)
		var far: float = (11.5 if game.cam_mode == 0 else 24.0) * PlaySettings.cam_far * (1.0 + me.airspeed * 0.002)
		var dir := _cam_dir.rotated(Vector3.UP, oy)
		var up := (0.24 if game.cam_mode == 0 else 0.34) * PlaySettings.cam_high + op * 0.8 - _cam_up * 0.55
		var at := p - dir * far * cos(up) + Vector3.UP * far * sin(up)
		at.y = maxf(at.y, maxf(Terrain.ground(at.x, at.z), game.water_level) + 0.7)
		cam.global_position = at
		cam.look_at(p + _cam_dir * 5.0 * (1.0 - minf(absf(oy), 1.0)) + Vector3.UP * (0.4 + _cam_up * 3.0), Vector3.UP)
		cam.fov = 66.0 + minf(me.airspeed, 65.0) * 0.14 + PlaySettings.fov
		_have_cam = true
	var fig: Node3D = game.player.figure
	if is_instance_valid(fig) and fig.visible != seen: fig.visible = seen
	if PlaySettings.shake > 0.0 and game.play_settings != null: game.play_settings.shake_camera(cam, me.airspeed)


## Higher up the haze stands further off and the far ground shows to it: he should see where he is going. Back to the
## graphics setting's own figures on the way down.
func _view_out() -> void:
	var k := smoothstep(25.0, 260.0, me.agl)
	if k <= 0.0:
		_view_back()
		return
	_view_moved = true
	var q: Array = game.QUALITY[game.quality]
	var env: Environment = game.env
	var end0: float = game.load_r - 250.0
	env.fog_depth_end = lerpf(end0, maxf(end0, float((far_view if game.far_map != null else NO_MAP)[clampi(game.quality, 0, 3)])), k)
	game.water.scale = Vector3(3.0, 1.0, 3.0)      # the sea, 27 km of it
	env.fog_depth_begin = lerpf(minf(q[4], end0 * 0.5), env.fog_depth_end * 0.22, k)
	# in the rain he sees no further up here than down there
	var ra = game.get("rain")
	if ra != null and ra.grey:
		env.fog_depth_begin = lerpf(env.fog_depth_begin, ra.weather.fog_begin(env.fog_depth_begin), ra._haze)
		env.fog_depth_end = lerpf(env.fog_depth_end, minf(ra.weather.fog_end(env.fog_depth_end), env.fog_depth_end), ra._haze)
	game.cam.far = env.fog_depth_end + 500.0


func _view_back() -> void:
	if not _view_moved: return
	_view_moved = false
	var q: Array = game.QUALITY[game.quality]
	game.water.scale = Vector3.ONE
	game.env.fog_depth_end = game.load_r - 250.0
	game.env.fog_depth_begin = minf(q[4], game.env.fog_depth_end * 0.5)
	game.cam.far = game.load_r + 200.0


func _socks() -> void:
	_wind_t += 0.4
	for s in get_tree().get_nodes_in_group("airfield_sock"):
		if not s.has_meta("rest"): s.set_meta("rest", s.basis)
		s.basis = Basis(Vector3.UP, 0.7 + 0.16 * sin(_wind_t * 0.6) + 0.05 * sin(_wind_t * 1.9)) * Basis(Vector3.RIGHT, 0.16 + 0.05 * sin(_wind_t * 1.1))


# ---------- sound ----------

func _sound(dt: float) -> void:
	var on: bool = me.stall_warning and not get_tree().paused
	if _warn.playing != on:
		if on: _warn.play()
		else: _warn.stop()
	var au = game.get("audio")
	var va = au.get("vehicle_audio") if au != null else null
	if va == null or va.vehicle != me: return
	# a slow six-cylinder note for the piston engine: the bus's loops, turned up to a propeller's 2,500 a minute
	if va.engine.pname != "bus": va.engine.set_profile("bus", au.engine_streams("bus"))
	va.engine.set_rpm(lerpf(600.0, 2550.0, me.rpm if not me.is_heli() else me.rpm * 0.8), me.throttle_in)
	if me.is_heli():
		if _rotor.stream == null: _rotor.stream = au.stream("fx_rotor")
		if not _rotor.playing: _rotor.play()
		_rotor.global_position = me.global_position + Vector3.UP * 2.5
		_rotor.volume_db = linear_to_db(clampf(me.rpm, 0.001, 1.0)) - 3.0
		_rotor.pitch_scale = clampf(0.3 + 0.7 * me.rpm + 0.05 * me.lever, 0.2, 1.2)
	if _fx == null:
		_fx = load("res://scripts/damage_fx.gd").new()
		_fx.name = "AircraftDamageFx"
		add_child(_fx)
	if _fx.car != me:
		_fx.attach(me)
		var nose: float = float(me.stats().len) * 0.24
		if me.is_heli(): nose = -1.0
		_fx.smoke.position = Vector3(0, 1.35, nose)
		_fx.fire.position = Vector3(0, 1.2, nose)
		_fx.fire_light.position = Vector3(0, 2.0, nose)


# ---------- saving ----------

## May the game be saved now? Not in the air.
func can_save() -> bool:
	return not airborne()


func to_save() -> Dictionary:
	var out := {"in": "", "list": []}
	for id in fleet:
		var f: Dictionary = fleet[id]
		var n = f.node
		if n != null and is_instance_valid(n):
			f.pos = n.global_position
			f.yaw = atan2(n.fwd().x, n.fwd().z)
			f.damage = n.damage
			if n == me: out["in"] = id
			if n.wrecked or n.in_water: continue           # a wreck is home again after a load
		if f.away and not is_nan(f.pos.y):
			out.list.append({"id": id, "x": f.pos.x, "y": f.pos.y, "z": f.pos.z, "yaw": f.yaw, "damage": f.damage})
	return out


func from_save(d: Dictionary) -> void:
	me = null
	for id in fleet: send_home(id)
	var l = d.get("list", [])
	if l is Array:
		for e in l:
			if not e is Dictionary or not fleet.has(str(e.get("id", ""))): continue
			var bad := false
			for k in ["x", "y", "z", "yaw", "damage"]: bad = bad or not (e.get(k) is float or e.get(k) is int) or not is_finite(float(e.get(k)))
			if bad: continue
			var f: Dictionary = fleet[str(e.id)]
			f.pos = Vector3(e.x, e.y, e.z)
			f.yaw = float(e.yaw)
			f.damage = clampf(float(e.damage), 0.0, 99.0)
			f.away = true
	_board = str(d.get("in", ""))
	if not fleet.has(_board) or not fleet[_board].away: _board = ""
	_board_t = 0.0


func _try_board(dt: float) -> void:
	if game.waiting_spawn or not game.playing: return
	_board_t += dt
	var n = fleet[_board].node
	if n != null and is_instance_valid(n) and game.car_entry.state in [game.car_entry.DRIVE, game.car_entry.FOOT]:
		_board = ""
		game.car_entry.start_in_boat(n)
		_on_entered(n)
	elif _board_t > 30.0: _board = ""
