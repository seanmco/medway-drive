extends Node
## Go-karts at Duckmore Park in the running game (2.8.0). main.gd makes one (`karts`) with the other street events.
## For the player: a marked box on the car park road by the circuit, and a sign beside it. Hold still in the box with the car, or
## walk up to the sign and press the "use" key, and the desk opens (kart_desk.gd: other drivers, laps). Start puts the circuit's
## kerbs, tyre walls, gantry and eight karts on the game's own tarmac and seats the player in one. The start key races again;
## the give-up key or the get-out key ends it, during a race as well: everything is taken away again and the player is where he
## was, in his car or on foot. The big map, the small map and the sat nav know the place; the menu's "Where to?" starts there.
## While it is on: tyres stand across the way in, cars that were left on the circuit are out of the way (the player's own is put
## by the box, others come back afterwards), the phone waits. None of it with a job on, a scene, a run or a meet sprint, or
## the police after him; if one of those comes up meanwhile the race is called off. Cost when away: a distance five times a second.
##
## For developers:  -- --karts [--kart-level=0..2] [--kart-laps=5] [--kart-number=8] [--kart-track=<file in data/karts>]
## begins a free-roam game at the circuit and seats the player at once, with practice laps (the give-up key) as well as races.

const Session = preload("res://scripts/karts/kart_session.gd")
const Track = preload("res://scripts/karts/kart_track.gd")
const Desk = preload("res://scripts/karts/kart_desk.gd")
const Controls = preload("res://scripts/controls.gd")
const Layers = preload("res://scripts/layers.gd")

const NAME := "Duckmore Park go-karts"
const FILE := "duckmore"
const NAV_NAME := "Duckmore Park Kart Circuit"      # data/places.json; its point is the middle of the circuit, no road goes there
const MAP_COLOUR := Color(0.3, 0.85, 1.0)
const ROAD := Vector2(-1905.0, 5060.0)         # the car park road beside the circuit: where a game begins here
const BOX := Vector2(-1903.8, 5063.0)          # the marked box on it,
const BOX_DIR := Vector2(-0.707, 0.707)        # the way it points: down to the circuit
const SIGN := Vector2(-1900.0, 5066.8)         # the sign on the verge
const GATE := [Vector2(-1948.6, 5103.4), Vector2(-1939.2, 5104.6)]      # tyres across the way in, end to end
const PLACE := Vector3(-1989.85, 150.0, 5151.79)      # a circuit with its own ground (developers): over the real one
const BOX_R := 5.0
const FACING := 0.5             # cosine: how squarely the car must stand along the road
const STILL := 0.6              # m/s
const HOLD := 1.5               # s still in the box before the desk opens
const REARM := 14.0             # m to leave the box by before it opens again
const NEAR := 350.0             # the box and the sign exist within this
const FAR := 450.0
const CLEAR := 4.0              # m past the edge of the track that is kept free of cars

var game: Node = null
var session: Session = null
var desk: Desk = null
var track: Track = null
var visit := false              # the player's own afternoon (not the developer start)
var _dev := 0                   # 0 no developer start, 1 the game is coming up, 2 loading the place
var _t := 0.0
var _check_t := 0.0
var _hold := 0.0
var _armed := true
var _prompt := -1
var _stand: Node3D = null       # the box and the sign
var _on_ground := false         # they have been set on the loaded ground
var _nav_done := false
var _arriving := false          # begin_here(): the loading screen is up
var _was := {}
var _since := 0.0              # s since the race was set up
var _car_held := false         # his car is frozen where it stands
var _away: Array = []           # [car left on the circuit, its collision layer]: hidden during the race
var _layer: CanvasLayer = null
var _words: Label = null
var _words_t := 0.0


## The panel is up (main.gd, car_entry.gd, unstick.gd and radio.gd ask this of everything that opens over the game).
var is_open: bool:
	get: return desk != null and desk.is_open


func _init() -> void:
	name = "Karts"


func setup(g: Node) -> void:
	game = g
	desk = Desk.new()
	desk.name = "Desk"
	add_child(desk)
	desk.setup(g)
	desk.title = NAME
	desk.refused = why_not
	desk.go.connect(start)
	track = _load_track(FILE)
	if track != null: desk.track_id = track.id
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	_words = _middle_words()
	_layer.add_child(_words)
	if "--karts" in OS.get_cmdline_user_args(): _dev = 1


## The middle words, as the time trials have them.
func _middle_words() -> Label:
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.offset_top = 132
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


func say(t: String, secs: float) -> void:
	_words.text = t
	_words_t = secs


static func option(key: String, other: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="): return a.substr(key.length() + 1)
	return other


func _load_track(file: String) -> Track:
	var d = JSON.parse_string(FileAccess.get_file_as_string(Track.DIR + file + ".json"))
	if not d is Dictionary:
		push_error("no kart circuit " + file)
		return null
	if str(d.get("ground", "build")) == "build": d.origin = [PLACE.x, PLACE.y, PLACE.z]
	var t: Track = Track.new()
	if t.read(d): return t
	push_error("kart circuit cannot be read: " + file)
	return null


# ---------- may he, and beginning ----------

func on() -> bool:
	return session != null


func _job() -> bool:
	var m = game.get("missions")
	if m != null and (not (m.active as Dictionary).is_empty() or str(m.state) in ["running", "failed"]): return true
	var d = game.get("director")
	return d != null and bool(d.active)


func _hunted() -> bool:
	var w = game.get("wanted")
	return w != null and int(w.level) > 0


## Why no race can begin now, or "".
func why_not() -> String:
	if track == null or not game.playing or game.waiting_spawn or game.get("aerial") == true or game.get("streaming_hold") == true: return "Not now."
	if _job(): return "Closed while you're on a job."
	if _hunted(): return "Closed while the police are after you."
	var tt = game.get("time_trials")
	var nm = game.get("night_meet")
	if (tt != null and tt.running()) or (nm != null and nm.racing()): return "Finish the other race first."
	return ""


## Off we go: from the desk, or a test. "" or why not.
func start(level: int, laps: int) -> String:
	if on(): return "Already racing."
	var why := why_not()
	if why != "": return why
	_open(track, level, laps, 8, true)
	return ""


func _open(t: Track, level: int, laps: int, number: int, as_visit: bool) -> void:
	desk.close()
	visit = as_visit
	_since = 0.0
	var ce = game.car_entry
	var p = game.player
	_was = {"foot": not ce.driving(), "at": p.global_position, "yaw": p.face_yaw, "camera": game.cam_mode}
	_clear_cars(t)
	session = Session.new()
	game.add_child(session)
	session.setup(t, {"game": game, "level": level, "laps": laps, "karts": number, "visit": visit})
	session.leave.connect(func() -> void: leave())
	if str(t.data.get("ground", "build")) == "world": _shut_way_in(t)
	if visit:
		var ph = game.get("phone")
		if ph != null:
			_was["phone"] = bool(ph.hold)
			ph.hold = true
	var k: Node3D = session.karts[session.me]
	game.boats.append(k)
	ce.start_in_boat(k)
	game._snap_camera()
	say("", 0.0)


## Three rows of tyres where the 4 m lane from the car park meets the pit lane. They go with the circuit.
func _shut_way_in(t: Track) -> void:
	var home := t.to_world.affine_inverse()
	var pts := []
	for q: Vector2 in GATE:
		var w: Vector3 = session.circuit.on_ground(Vector3(q.x, t.at(0.0).y, q.y))
		var l := home * w
		pts.append([l.x, l.y, l.z])
	session.circuit._make_wall({"points": pts, "high": 2})


## Is this spot on the lap, the pit lane or the way in behind the tyres?
func on_circuit(t: Track, p: Vector3) -> bool:
	var w := t.find(p)
	if absf(float(w.high)) > 6.0: return false
	if absf(float(w.off)) < t.half[w.i] + CLEAR: return true
	var q := Vector2(p.x, p.z)
	var line := t.line((t.data.get("pit", {}) as Dictionary).get("points", []))
	for i in line.size() - 1:
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(line[i].x, line[i].z), Vector2(line[i + 1].x, line[i + 1].z))) < 2.5 + CLEAR: return true
	return false


func _clear_cars(t: Track) -> void:
	_away.clear()
	if str(t.data.get("ground", "build")) != "world": return
	for s in game.car_entry.shells:
		if is_instance_valid(s) and on_circuit(t, s.global_position):
			_away.append([s, s.collision_layer])
			s.visible = false
			s.collision_layer = 0
	for c in game.traffic.cars:
		if is_instance_valid(c) and c.alive and on_circuit(t, c.global_position):
			c.alive = false              # (as car_entry.gd takes one out of the traffic)
			c.visible = false
			c.collision_layer = 0
	var car = game.car
	if on_circuit(t, car.global_position):
		# along the car park road, at the first place where no other car stands
		var free := BOX
		for back: float in [0.0, 6.5, -6.5]:
			var q := BOX - BOX_DIR * back
			free = q
			if not game.car_entry.shells.any(func(s: Node3D) -> bool: return is_instance_valid(s) and s.visible and Vector2(s.global_position.x, s.global_position.z).distance_to(q) < 5.0): break
		car.place(Vector3(free.x, _ground(free, car.global_position.y) + 0.35, free.y), Vector3(BOX_DIR.x, 0.0, BOX_DIR.y))
		_armed = false


# ---------- ending ----------

## It is over: the circuit and the karts go, the player is back in his car or where he stood. put false: the game is just
## putting him somewhere else (a teleport, the menu).
func leave(put := true) -> void:
	if session == null: return
	var k: Node3D = session.karts[session.me]
	var ce = game.car_entry
	var in_kart: bool = ce.vehicle == k
	var au = game.get("audio")
	if au != null and au.get("vehicle_audio") != null and au.vehicle_audio.vehicle == k: au.vehicle_audio.attach(null)     # (it keeps hold of a freed one)
	session.queue_free()
	session = null
	game.boats.erase(k)
	for a in _away:
		if is_instance_valid(a[0]):
			a[0].visible = true
			a[0].collision_layer = a[1]
	_away.clear()
	if visit:
		var ph = game.get("phone")
		if ph != null and _was.has("phone"): ph.hold = _was.phone
	game.cam_mode = _was.camera
	if _car_held and not game.car.ground_hold:
		# the wheels' spin of a car that was frozen is NaN (a fault of Godot's). car.gd makes new wheels in the car's own tick,
		# but a key ends the race after that tick and before the physics step, which then moved the wheels to NaN: so here too
		game.car.freeze = false
		if game.car.wheels.any(func(w: VehicleWheel3D) -> bool: return is_nan(w.get_rpm())): game.car._make_wheels()
	_car_held = false
	if in_kart or put:
		if put and _was.foot: ce.start_on_foot(_was.at, _was.yaw)
		else:
			ce.start_in_car()
			game.car.rest = true         # on a slope it stands until he drives
	if ce.vehicle == k: ce.vehicle = ce.car
	_armed = false
	_hold = 0.0
	if put: game._snap_camera()


## main.gd _clear_story_systems(): the menu, a teleport.
func cancel() -> void:
	_arriving = false
	if desk != null: desk.close()
	leave(false)
	_armed = true


# ---------- every frame ----------

func _physics_process(_dt: float) -> void:
	# the get-out key: car_entry.gd has begun to stop the kart; nobody climbs out on the track in the middle of a race
	if session != null and visit and game.car_entry.state != game.car_entry.DRIVE: leave()


func _process(dt: float) -> void:
	if game == null: return
	if _dev > 0:
		_dev_step(dt)
		if _dev > 0: return
	if _words_t > 0.0:
		_words_t -= dt
		if _words_t <= 0.0: _words.text = ""
	var h = game.get("hud")
	_layer.visible = h == null or h.visible
	_check_t -= dt
	if _check_t > 0.0: return
	var step := 0.2 - _check_t
	_check_t = 0.2
	if not _nav_done and game.nav != null and game.nav.ready: _nav_place()
	if session != null:
		_since += step
		if not _car_held and _since > 1.0 and not game.car.freeze and game.car.linear_velocity.length() < 0.15:
			_car_held = true         # on the slope of the car park an empty car creeps half a metre in a race
			game.car.freeze = true
		if not game.playing or game.waiting_spawn: leave(false)
		elif visit and (_job() or _hunted()):
			leave()
			game._message("The race is called off.")
		return
	if not game.playing or game.waiting_spawn: return
	if _arriving: _arrive()
	var focus: Vector3 = game.car_entry.focus_position()
	var d := Vector2(focus.x, focus.z).distance_to(BOX)
	_near(d, focus.y)
	if d > REARM: _armed = true
	if is_open or d > BOX_R:
		_hold = 0.0
		return
	_box_step(step)


## The sat nav's place goes to the box: the circuit's middle has no road, and the route ended wherever one happened to be near.
func _nav_place() -> void:
	_nav_done = true
	for p in game.nav.places:
		if p[0] == NAV_NAME:
			p[2] = BOX
			return


## With the car in the box: stand still and the desk opens, as a time trial begins.
func _box_step(dt: float) -> void:
	var ce = game.car_entry
	if not _armed or not ce.driving() or ce.in_boat() or game.big_map.visible or game.get("aerial") == true: return
	for n in ["tuning", "garage", "shop", "phone"]:
		var m = game.get(n)
		if m != null and m.is_open == true: return
	if game.inventory != null and game.inventory.is_open(): return
	var f: Vector3 = game.car.fwd()
	if absf(Vector2(f.x, f.z).normalized().dot(BOX_DIR)) < FACING: return
	var why := why_not()
	if why != "":
		say(NAME + "\n" + why, 0.5)
		_hold = 0.0
		return
	say(NAME + "\nHold still to start", 0.5)
	if game.car.linear_velocity.length() > STILL:
		_hold = 0.0
		return
	_hold += dt
	if _hold >= HOLD:
		_hold = 0.0
		_armed = false
		say("", 0.0)
		desk.open(true)


func _on_prompt(_id: int) -> void:
	if session == null and not is_open: desk.open(false)


# ---------- the box and the sign ----------

func _near(d: float, y: float) -> void:
	if d < NEAR and _stand == null:
		_stand = _make_stand()
		game.add_child(_stand)
		_on_ground = false
		_prompt = game.interact.add({"node": _stand.get_node("Sign/Use"), "text": "Race go-karts", "radius": 2.2, "callback": _on_prompt})
	elif d > FAR and _stand != null:
		game.interact.remove(_prompt)
		_stand.queue_free()
		_stand = null
	if _stand != null and not _on_ground and d < 120.0:
		# (made from afar on the survey's heights: now the tarmac is there)
		(_stand.get_node("Box") as Node3D).position.y = _ground(BOX, y)
		(_stand.get_node("Sign") as Node3D).position.y = _ground(SIGN, y)
		_on_ground = d < 60.0


func _ground(p: Vector2, _hint: float) -> float:
	var y := Terrain.ground(p.x, p.y)
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 4.0, p.y), Vector3(p.x, y - 4.0, p.y), Layers.TERRAIN | Layers.WORLD)
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(q)
	return float(hit.position.y) if not hit.is_empty() else y


static func _glow(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if col.a < 1.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## A painted box on the road with its name over it, as at a time trial, and a board on two posts at the roadside.
func _make_stand() -> Node3D:
	var root := Node3D.new()
	root.name = "KartStand"
	var box := Node3D.new()
	box.name = "Box"
	box.position = Vector3(BOX.x, Terrain.ground(BOX.x, BOX.y), BOX.y)
	box.rotation.y = atan2(BOX_DIR.x, BOX_DIR.y)
	root.add_child(box)
	_slab(box, Vector3(3.0, 0.02, 5.4), Vector3(0.0, 0.06, 0.0), _glow(Color(MAP_COLOUR, 0.4)))
	var over := _text("DUCKMORE PARK\nGO-KARTS", 96, 0.008, MAP_COLOUR)
	over.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	over.position.y = 4.2
	over.visibility_range_begin = 24.0        # close to, the box's own words are on the screen
	box.add_child(over)
	var sg := Node3D.new()
	sg.name = "Sign"
	sg.position = Vector3(SIGN.x, Terrain.ground(SIGN.x, SIGN.y), SIGN.y)
	var to := BOX - SIGN
	sg.rotation.y = atan2(to.x, to.y)         # its front (+Z) to the road
	root.add_child(sg)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#1d3a4a")
	dark.roughness = 0.7
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("#8b9094")
	steel.roughness = 0.6
	for x: float in [-0.8, 0.8]: _slab(sg, Vector3(0.07, 2.2, 0.07), Vector3(x, 1.0, -0.06), steel, true)
	_slab(sg, Vector3(1.9, 0.95, 0.05), Vector3(0.0, 1.6, 0.0), dark, true)
	var words := _text("DUCKMORE PARK\nGO-KARTS", 64, 0.0031, Color("#f4f2e8"))
	words.outline_size = 0
	words.position = Vector3(0.0, 1.6, 0.03)
	sg.add_child(words)
	var use := Marker3D.new()
	use.name = "Use"
	use.position = Vector3(0.0, 0.9, 0.5)
	sg.add_child(use)
	return root


static func _slab(to: Node3D, size: Vector3, at: Vector3, m: Material, shadow := false) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)


static func _text(t: String, px: int, k: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font_size = px
	l.pixel_size = k
	l.modulate = col
	l.outline_size = 14
	l.outline_modulate = Color(0.08, 0.08, 0.08)
	return l


# ---------- maps, menu ----------

func get_map_marker() -> Dictionary:
	return {"pos": BOX, "label": NAME, "color": MAP_COLOUR, "goal": false}


## The menu's "Where to?" and the developer start: free roam from the car park road.
func begin_here(words := "Go-kart circuit") -> void:
	game._start_at(ROAD, "Duckmore Park", words, "Duckmore Park")
	_arriving = true          # (last: the start itself has called cancel())


# ---------- developers ----------

## main.gd puts a car on the nearest road that traffic uses, which ends a few lengths before the car park road: on into the box.
func _arrive() -> void:
	_arriving = false
	game.car.place(Vector3(BOX.x, _ground(BOX, 0.0) + 0.35, BOX.y), Vector3(BOX_DIR.x, 0.0, BOX_DIR.y))
	game.car.rest = true
	game._snap_camera()


func _dev_step(dt: float) -> void:
	_t += dt
	if _dev == 1 and _t > 1.0 and game.get("car_entry") != null and not game.playing:
		_dev = 2
		begin_here("Kart circuit (developer start)")
	elif _dev == 2 and game.playing and not game.waiting_spawn:
		_dev = 0
		_arrive()
		var file := option("--kart-track", FILE)
		var t := track if file == FILE else _load_track(file)
		if t != null: _open(t, int(option("--kart-level", "1")), int(option("--kart-laps", str(t.laps))), int(option("--kart-number", "8")), false)
