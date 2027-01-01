extends Node
## Fist fighting (roadmap 1.8.0 story systems): punch, shove, block, grab, knock down, recover. Fists only,
## no weapons, no blood (2.0.0 adds those rules elsewhere). Used by the player on foot, by mission characters
## and by the rival crews (simple fighter AI, teams that fight the player and each other).
## Hits are short sphere shape queries at the figure's hand points (scripts/figure.gd attach points) during
## the strike's active frames, against PEOPLE and SHOTS layers (scripts/layers.gd). A missed punch from the
## player can still land on a passer-by (pedestrians.hit_person). Knock-downs use the pooled ragdolls
## (scripts/ragdoll.gd) for AI fighters and the figure's knocked_down / get_up animation for the player.
## Cost: at most MAX_FIGHTERS (13: the player and 12 others, the roadmap's brawl cap); AI thinks 6 times a
## second, staggered; one reused shape query; no per-frame allocation except the query results on hit frames.
##
## ---------------------------------------------------------------------------------------------
## INTEGRATION (main.gd)
##  1. const Melee = preload("res://scripts/melee.gd");  var melee: Node
##  2. In _setup_world, after player, ragdolls and pedestrians are made:
##       melee = Melee.new(); melee.name = "Melee"; add_child(melee); melee.setup(self)
##     setup() registers the on-foot player (game.player) as fighter melee.player_id, team "player", and adds
##     the input actions below if missing.
##  3. Nothing per frame: melee runs its own _physics_process. It only reads player input while
##     game.player.active and game.player.control_enabled (on foot, not in a cut-scene), and while
##     melee.player_enabled (missions or settings may turn fighting off).
##  4. Rebinding: done. Controls.ACTIONS has these rows (context "fists", mouse column included); keep the two
##     tables the same (tools/controls_test.gd checks it).
##  5. New game / teleport: melee.clear_all() (keeps the player).
##  Input actions added in code if missing (setup -> ensure_actions()):
##     punch  Punch        mouse left,  gamepad right trigger
##     block  Block        Q, mouse right, gamepad left trigger
##     shove  Shove        V, gamepad right stick click (LB is missions "mission_start")
##     grab   Grab / hold  G, gamepad Back / View (d-pad down is "mission_abandon"; Back is reset_car only in a car)
##  The player's fists are not read while weapons.gd has a weapon out (mouse / triggers fire and aim then).
##  (On foot only: the triggers drive the car only while driving; main.gd's right-mouse camera orbit must
##   return early on foot, which the 1.6.0 integration already does.)
## API (for missions)
##   spawn_fighter(pos: Vector3, team: String, look := {}, opts := {}) -> int id (-1 when full)
##       opts: hp (100), strength (1.0: damage scale), aggression (1.0), block_skill (0..1, 0.35),
##       ko_out (true: stays down out of the fight at 0 health; false: gets up with 40%), yaw (0), ai (true)
##   add_fighter(body: CharacterBody3D, figure: Figure, team: String, opts := {}) -> int  (a body made elsewhere)
##   remove_fighter(id), clear_all(), set_team(id, team), set_allies(team_a, team_b, allied := true),
##   set_target(id, target_id), set_ai(id, on), heal(id, amount), health(id), max_health(id), is_down(id),
##   is_out(id), state_of(id), body_of(id), fighter_ids(team := "") -> Array[int], alive_count(team) -> int,
##   order(id, "punch" | "shove" | "grab" | "block" | "unblock") for scripted moves.
##   Fields: player_id, player_enabled, punch_people (player punches knock passers-by).
##   Signals: hit(attacker, target, damage, kind), knocked_down(id), recovered(id), fighter_out(id).
## Test: tools/crowd_test.gd (melee_brawl: a 2 v 2 fight to the end, headless).
## ---------------------------------------------------------------------------------------------

signal hit(attacker: int, target: int, damage: float, kind: String)
signal knocked_down(id: int)
signal recovered(id: int)
signal fighter_out(id: int)

const Figure = preload("res://scripts/figure.gd")
const Layers = preload("res://scripts/layers.gd")
const Ragdoll = preload("res://scripts/ragdoll.gd")

const MAX_FIGHTERS := 13
const HIT_R := 0.28
## AI fighters close to within REACH before striking (fists land up to about 1.1 m apart).
const REACH := 1.0
const GRAVITY := 9.8
const THINK := 1.0 / 6.0

## [action, label, keys, mouse buttons, joypad buttons, joypad axis [axis, sign] or []]
const ACTIONS := [
	["punch", "Punch", [], [MOUSE_BUTTON_LEFT], [], [JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	["block", "Block", [KEY_Q], [MOUSE_BUTTON_RIGHT], [], [JOY_AXIS_TRIGGER_LEFT, 1.0]],
	["shove", "Shove", [KEY_V], [], [JOY_BUTTON_RIGHT_STICK], []],
	["grab", "Grab / hold", [KEY_G], [], [JOY_BUTTON_BACK], []],
]

## strike: [total seconds, active from, active to, base damage]
const STRIKE := {"punch": [0.45, 0.12, 0.30, 12.0], "shove": [0.4, 0.10, 0.25, 4.0], "grab": [0.35, 0.08, 0.28, 0.0]}

var game: Node = null
var player_id := -1
var player_enabled := true
var punch_people := true
var ragdolls: Node = null

var _f: Array = []          # fighter Dictionaries; null for a free slot
var _by_body := {}          # body instance id -> fighter id
var _allies := {}           # "a|b" -> true
var _query := PhysicsShapeQueryParameters3D.new()
var _sphere := SphereShape3D.new()
var _rng := RandomNumberGenerator.new()
var _rd_map := {}           # ragdoll id -> fighter id
var _frame := 0
var last_us := 0
var worst_us := 0
var _us_sum := 0
var _us_n := 0


static func ensure_actions() -> void:
	for a in ACTIONS:
		var n: String = a[0]
		if InputMap.has_action(n):
			continue
		InputMap.add_action(n, 0.3)
		for k in a[2]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(n, ev)
		for mb in a[3]:
			var me := InputEventMouseButton.new()
			me.button_index = mb
			InputMap.action_add_event(n, me)
		for bt in a[4]:
			var jb := InputEventJoypadButton.new()
			jb.button_index = bt
			InputMap.action_add_event(n, jb)
		if not (a[5] as Array).is_empty():
			var jm := InputEventJoypadMotion.new()
			jm.axis = a[5][0]
			jm.axis_value = a[5][1]
			InputMap.action_add_event(n, jm)


func setup(g: Node) -> void:
	game = g
	_rng.randomize()
	ensure_actions()
	_sphere.radius = HIT_R
	_query.shape = _sphere
	_query.collision_mask = Layers.PEOPLE | Layers.SHOTS
	_query.collide_with_areas = true
	if _f.is_empty():
		_f.resize(MAX_FIGHTERS)
	if ragdolls == null and game != null:
		var r = game.get("ragdolls")
		if r is Node:
			ragdolls = r
	if ragdolls == null:
		ragdolls = Ragdoll.new()
		ragdolls.name = "Ragdolls"
		add_child(ragdolls)
		ragdolls.setup(game)
	if not ragdolls.finished.is_connected(_on_ragdoll_finished):
		ragdolls.finished.connect(_on_ragdoll_finished)
	if game != null and player_id < 0:
		var pl = game.get("player")
		if pl is CharacterBody3D and pl.get("figure") is Figure:
			player_id = add_fighter(pl, pl.get("figure"), "player", {"hp": 100.0, "ai": false, "ko_out": false})
			_f[player_id].player = true


# ---------- fighters ----------

func _new_fighter(body: CharacterBody3D, fig: Figure, team: String, opts: Dictionary, own: bool) -> int:
	if _f.is_empty():
		_f.resize(MAX_FIGHTERS)
	var id := _f.find(null)
	if id < 0:
		return -1
	var hp := float(opts.get("hp", 100.0))
	_f[id] = {
		"id": id, "body": body, "fig": fig, "team": team, "hp": hp, "max_hp": hp, "own": own,
		"ai": bool(opts.get("ai", true)), "player": false, "ko_out": bool(opts.get("ko_out", true)),
		"strength": float(opts.get("strength", 1.0)), "aggr": float(opts.get("aggression", 1.0)),
		"block_skill": float(opts.get("block_skill", 0.35)),
		"state": "ready", "t": 0.0, "dur": 0.0, "done": false, "cd": _rng.randf_range(0.3, 1.0),
		"combo": 0, "combo_t": 0.0, "target": -1, "think": _rng.randf() * THINK, "move": Vector3.ZERO,
		"run": false, "strafe": 1.0 if _rng.randf() < 0.5 else -1.0, "retreat": 0.0, "hold": -1,
		"carry_prev": 0, "holding_carry": false, "hold_keep": false, "block_t": 0.0, "rd": -1,
		"yaw": float(opts.get("yaw", 0.0)), "vy": 0.0, "push": Vector3.ZERO, "calm": 0.0,
	}
	_by_body[body.get_instance_id()] = id
	return id


## Register a body made elsewhere (a mission character). The body must be a CharacterBody3D on the PEOPLE
## layer with the figure as a descendant.
func add_fighter(body: CharacterBody3D, fig: Figure, team: String, opts := {}) -> int:
	return _new_fighter(body, fig, team, opts, false)


## Make a fighter (body, capsule and figure) at pos. Returns -1 if MAX_FIGHTERS are in play.
func spawn_fighter(pos: Vector3, team: String, look := {}, opts := {}) -> int:
	if _f.is_empty():
		_f.resize(MAX_FIGHTERS)
	if _f.find(null) < 0:
		return -1
	var body := CharacterBody3D.new()
	body.name = "Fighter_" + team
	body.collision_layer = Layers.PEOPLE | Layers.SHOTS
	body.collision_mask = Layers.PERSON_MASK
	body.floor_snap_length = 0.4
	body.floor_max_angle = deg_to_rad(46.0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position = Vector3(0, 0.875, 0)
	body.add_child(cs)
	var fig := Figure.new()
	if look.is_empty():
		fig.configure(Figure.random_look(_rng))
	else:
		fig.configure(look)
	body.add_child(fig)
	add_child(body)
	body.global_position = pos
	body.rotation.y = float(opts.get("yaw", 0.0))
	return _new_fighter(body, fig, team, opts, true)


func remove_fighter(id: int) -> void:
	var f = _fighter(id)
	if f == null:
		return
	if int(f.rd) >= 0:
		_rd_map.erase(f.rd)
		if ragdolls and ragdolls.is_active(f.rd):
			ragdolls.release(f.rd)
	_release_hold(f)
	_by_body.erase((f.body as Node).get_instance_id())
	if f.own:
		(f.body as Node).queue_free()
	_f[id] = null
	if id == player_id:
		player_id = -1


## Remove every fighter except the player (who is reset to full health and ready).
func clear_all() -> void:
	for id in MAX_FIGHTERS:
		if _f[id] != null and id != player_id:
			remove_fighter(id)
	if player_id >= 0:
		var p: Dictionary = _f[player_id]
		p.hp = p.max_hp
		_set_state(p, "ready")
		_player_control(true)


func _fighter(id: int) -> Variant:
	if id < 0 or id >= _f.size():
		return null
	return _f[id]


func set_team(id: int, team: String) -> void:
	var f = _fighter(id)
	if f != null:
		f.team = team


func set_allies(a: String, b: String, allied := true) -> void:
	if allied:
		_allies[a + "|" + b] = true
		_allies[b + "|" + a] = true
	else:
		_allies.erase(a + "|" + b)
		_allies.erase(b + "|" + a)


func hostile(a: Dictionary, b: Dictionary) -> bool:
	return a.team != b.team and not _allies.has(str(a.team) + "|" + str(b.team))


func set_target(id: int, target_id: int) -> void:
	var f = _fighter(id)
	if f != null:
		f.target = target_id


func set_ai(id: int, on: bool) -> void:
	var f = _fighter(id)
	if f != null:
		f.ai = on


func heal(id: int, amount: float) -> void:
	var f = _fighter(id)
	if f != null:
		f.hp = minf(float(f.hp) + amount, float(f.max_hp))


func health(id: int) -> float:
	var f = _fighter(id)
	return float(f.hp) if f != null else 0.0


func max_health(id: int) -> float:
	var f = _fighter(id)
	return float(f.max_hp) if f != null else 0.0


func state_of(id: int) -> String:
	var f = _fighter(id)
	return str(f.state) if f != null else ""


func is_down(id: int) -> bool:
	return state_of(id) in ["down", "getup", "out"]


func is_out(id: int) -> bool:
	return state_of(id) == "out"


func body_of(id: int) -> Node3D:
	var f = _fighter(id)
	return f.body if f != null else null


func fighter_ids(team := "") -> Array[int]:
	var out: Array[int] = []
	for f in _f:
		if f != null and (team == "" or f.team == team):
			out.append(f.id)
	return out


func alive_count(team: String) -> int:
	var n := 0
	for f in _f:
		if f != null and f.team == team and f.state != "out":
			n += 1
	return n


## Scripted moves for missions (and AI): punch, shove, grab, block, unblock.
func order(id: int, what: String) -> bool:
	var f = _fighter(id)
	if f == null:
		return false
	return _do(f, what)


# ---------- actions ----------

func _do(f: Dictionary, what: String) -> bool:
	var st: String = f.state
	match what:
		"block":
			if st == "ready":
				_set_state(f, "block")
				return true
		"unblock":
			if st == "block":
				_set_state(f, "ready")
				return true
		"punch", "shove", "grab":
			if st == "ready" or st == "block" or (st == "holding" and what == "punch"):
				if st == "holding":
					f.hold_keep = true
				_set_state(f, what)
				return true
	return false


func _set_state(f: Dictionary, s: String, dur := 0.0) -> void:
	var prev: String = f.state
	f.state = s
	f.t = 0.0
	f.done = false
	f.dur = dur
	var fig: Figure = f.fig
	if STRIKE.has(s):
		f.dur = STRIKE[s][0]
		fig.play("punch")
	elif s == "block":
		fig.play("block")
	elif s == "down":
		fig.play("knocked_down")
	elif s == "getup":
		fig.play("get_up")
		f.dur = 1.25
	elif s == "holding":
		if not f.holding_carry:
			f.carry_prev = fig.carry
			f.holding_carry = true
		fig.set_carry(2)
		fig.play("")
	elif s == "ready" or s == "stagger" or s == "grabbed":
		if prev != "ready" or fig.action != "":
			fig.play("")
	# arms out round the one being held only while holding (and punching from a hold)
	if f.holding_carry and s != "holding" and s != "punch":
		f.holding_carry = false
		fig.set_carry(int(f.carry_prev))


func _fwd(f: Dictionary) -> Vector3:
	var b: Node3D = f.fig
	var z := b.global_transform.basis.z
	var v := Vector3(-z.x, 0.0, -z.z)
	return v.normalized() if v.length_squared() > 0.0001 else Vector3.FORWARD


func _strike_point(f: Dictionary, kind: String) -> Vector3:
	var fig: Figure = f.fig
	var body: Node3D = f.body
	var fwd := _fwd(f)
	var base := body.global_position + Vector3(0, 1.3 * fig.height / 1.78, 0) + fwd * 0.6
	if kind == "punch":
		var h := fig.attach("hand_r")
		if h != null:
			var hp := h.global_position
			var flat := Vector3(hp.x - body.global_position.x, 0.0, hp.z - body.global_position.z)
			if flat.dot(fwd) > 0.35:
				return hp + fwd * 0.12
	elif kind == "shove" or kind == "grab":
		var l := fig.attach("hand_l")
		var r := fig.attach("hand_r")
		if l != null and r != null:
			var mid := (l.global_position + r.global_position) * 0.5
			var flat := Vector3(mid.x - body.global_position.x, 0.0, mid.z - body.global_position.z)
			if flat.dot(fwd) > 0.3:
				return mid + fwd * 0.12
	return base


## Who is at the strike point (nearest fighter body found by the shape query), or -1.
func _probe(f: Dictionary, at: Vector3) -> int:
	var body: CollisionObject3D = f.body
	var space := body.get_world_3d().direct_space_state
	_query.transform = Transform3D(Basis.IDENTITY, at)
	_query.exclude = [body.get_rid()]
	var res := space.intersect_shape(_query, 4)
	var best := -1
	var bd := INF
	for r in res:
		var col = r.get("collider")
		if col == null:
			continue
		var tid = _by_body.get((col as Object).get_instance_id())
		if tid == null or _f[tid] == null:
			continue
		var t: Dictionary = _f[tid]
		if t.state in ["down", "out", "getup"]:
			continue
		var d := (t.body as Node3D).global_position.distance_squared_to(at)
		if d < bd:
			bd = d
			best = tid
	return best


func _land(f: Dictionary, kind: String) -> void:
	var at := _strike_point(f, kind)
	var tid := _probe(f, at)
	var fwd := _fwd(f)
	if tid < 0:
		if kind == "punch" and f.player and punch_people and game != null:
			var peds = game.get("pedestrians")
			if peds is Node and (peds as Node).has_method("hit_person"):
				peds.hit_person(at, 0.55, fwd * 4.0 + Vector3(0, 1.2, 0))
		return
	f.done = true
	var t: Dictionary = _f[tid]
	var dr = game.get("director") if game != null else null
	if t.player and dr != null and is_instance_valid(dr) and dr.get("active") == true:
		return                          # a scene has the controls: he cannot defend himself
	f.calm = 0.0
	t.calm = 0.0
	var tfwd := _fwd(t)
	var facing := tfwd.dot(-fwd) > 0.35
	match kind:
		"punch":
			var dmg: float = STRIKE.punch[3] * float(f.strength) * _rng.randf_range(0.8, 1.2)
			var grabbed: bool = t.state == "grabbed"
			if t.state == "block" and facing and not grabbed:
				dmg *= 0.15
				hit.emit(f.id, tid, dmg, "blocked")
				_damage(t, dmg, fwd, false)
				_set_state(f, "stagger", 0.35)   # punching a guard knocks you back a little
				return
			if grabbed:
				dmg *= 1.6
			t.combo = int(t.combo) + 1 if float(t.combo_t) > 0.0 else 1
			t.combo_t = 2.0
			hit.emit(f.id, tid, dmg, "punch")
			var floored := _damage(t, dmg, fwd, int(t.combo) >= 3 or (grabbed and int(t.combo) >= 2))
			if not floored:
				_set_state(t, "stagger", 0.3)
				t.push = fwd * 1.6
		"shove":
			var dmg2: float = STRIKE.shove[3] * float(f.strength)
			hit.emit(f.id, tid, dmg2, "shove")
			var low := float(t.hp) < 0.3 * float(t.max_hp)
			if not _damage(t, dmg2, fwd, low):
				_set_state(t, "stagger", 0.55)
				t.push = fwd * 3.2
		"grab":
			if t.state == "block" and facing and _rng.randf() < 0.4:
				return
			_release_hold(t)
			_set_state(t, "grabbed", 1.6)
			t.hold = f.id
			_set_state(f, "holding", 1.6)
			f.hold = tid
			hit.emit(f.id, tid, 0.0, "grab")


## Take damage; knocks down when health runs out or `floor_it`. Returns true if knocked down.
func _damage(t: Dictionary, dmg: float, dir: Vector3, floor_it: bool) -> bool:
	t.hp = maxf(float(t.hp) - dmg, 0.0)
	if t.hp <= 0.0 or floor_it:
		_knock_down(t, dir)
		return true
	return false


func _knock_down(t: Dictionary, dir: Vector3) -> void:
	_release_hold(t)
	t.combo = 0
	t.move = Vector3.ZERO
	var body: CharacterBody3D = t.body
	var fig: Figure = t.fig
	if not t.player and ragdolls != null and t.own:
		var xf := Transform3D(Basis(Vector3.UP, (body.rotation.y)), body.global_position)
		var id: int = ragdolls.spawn(xf, fig.look, dir * 3.2 + Vector3(0, 1.4, 0), body.global_position + Vector3(0, 1.3, 0),
			_rng.randf_range(2.5, 4.0), not (t.ko_out and t.hp <= 0.0), fig)
		t.rd = id
		_rd_map[id] = t.id
		fig.visible = false
		body.collision_layer = 0
		body.collision_mask = 0
		_set_state(t, "down", 99.0)
	else:
		_set_state(t, "down", 3.0)
		if t.player:
			_player_control(false)
	knocked_down.emit(t.id)


func _release_hold(f: Dictionary) -> void:
	var h: int = f.hold
	if h < 0:
		return
	f.hold = -1
	if _f[h] != null:
		var o: Dictionary = _f[h]
		o.hold = -1
		if o.state == "grabbed" or o.state == "holding":
			_set_state(o, "ready")
	if f.state == "grabbed" or f.state == "holding":
		_set_state(f, "ready")


func _on_ragdoll_finished(rid: int, xf: Transform3D, got_up: bool) -> void:
	if not _rd_map.has(rid):
		return
	var id: int = _rd_map[rid]
	_rd_map.erase(rid)
	var f = _fighter(id)
	if f == null:
		return
	f.rd = -1
	var body: CharacterBody3D = f.body
	body.global_position = xf.origin
	body.rotation.y = xf.basis.get_euler().y
	body.velocity = Vector3.ZERO
	if not got_up or (f.ko_out and float(f.hp) <= 0.0):
		_set_state(f, "out")
		(f.fig as Node3D).visible = false
		fighter_out.emit(id)
		return
	body.collision_layer = Layers.PEOPLE | Layers.SHOTS
	body.collision_mask = Layers.PERSON_MASK
	(f.fig as Node3D).visible = true
	if float(f.hp) <= 0.0:
		f.hp = 0.4 * float(f.max_hp)
	_set_state(f, "getup")


func _player_control(on: bool) -> void:
	if game == null:
		return
	var pl = game.get("player")
	if pl is Node and pl.get("control_enabled") != null:
		pl.set("control_enabled", on)


# ---------- running ----------

func _physics_process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_frame += 1
	for f in _f:
		if f == null:
			continue
		_step(f, dt)
	last_us = Time.get_ticks_usec() - t0
	worst_us = maxi(worst_us, last_us)
	_us_sum += last_us
	_us_n += 1


## Average physics-step time in microseconds since reset_stats().
func avg_us() -> float:
	return float(_us_sum) / maxf(1.0, float(_us_n))


func reset_stats() -> void:
	_us_sum = 0
	_us_n = 0
	worst_us = 0


func _step(f: Dictionary, dt: float) -> void:
	f.t = float(f.t) + dt
	f.cd = maxf(float(f.cd) - dt, 0.0)
	if float(f.combo_t) > 0.0:
		f.combo_t = float(f.combo_t) - dt
		if f.combo_t <= 0.0:
			f.combo = 0
	var st: String = f.state
	if STRIKE.has(st):
		var s: Array = STRIKE[st]
		if not f.done and f.t >= s[1] and f.t <= s[2]:
			_land(f, st)
		if f.state == st and f.t >= s[0]:
			if st == "punch" and f.hold_keep and f.hold >= 0:
				f.hold_keep = false
				f.state = "holding"   # back to holding without resetting the hold
				f.t = 0.0
				(f.fig as Figure).play("")
			else:
				f.hold_keep = false
				if st == "punch" and f.hold >= 0:
					_release_hold(f)
				_set_state(f, "ready")
			f.cd = maxf(float(f.cd), 0.15)
	elif st == "stagger":
		if f.t >= f.dur:
			_set_state(f, "ready")
	elif st == "grabbed" or st == "holding":
		if f.t >= 1.6:
			_release_hold(f)
	elif st == "down":
		if int(f.rd) < 0 and f.t >= f.dur:
			if f.ko_out and float(f.hp) <= 0.0 and not f.player:
				_set_state(f, "out")
				fighter_out.emit(f.id)
			else:
				if float(f.hp) <= 0.0:
					f.hp = 0.4 * float(f.max_hp)
				_set_state(f, "getup")
	elif st == "getup":
		if f.t >= f.dur:
			_set_state(f, "ready")
			if f.player:
				_player_control(true)
			recovered.emit(f.id)
	if f.player:
		_player_input(f)
		return
	if f.ai:
		f.calm = float(f.calm) + dt
		f.think = float(f.think) - dt
		if f.think <= 0.0:
			f.think = THINK
			_ai(f)
	_move(f, dt)


func _player_input(f: Dictionary) -> void:
	if not player_enabled or game == null:
		return
	var pl = game.get("player")
	if not (pl is Node) or pl.get("active") != true or pl.get("control_enabled") != true:
		if f.state == "block":
			_set_state(f, "ready")
		return
	# both hands full (interact.gd two-handed carrying): no fighting until it is put down
	var it = game.get("interact")
	if it is Node and (it as Node).has_method("carrying") and int(it.carrying()) == 2:
		return
	# a weapon out: punch / block share the mouse buttons and triggers with fire / aim (Controls context "armed")
	var wp = game.get("weapons")
	if wp is Node and wp.get("enabled") == true and String(wp.get("player_weapon")) != "":
		if f.state == "block":
			_do(f, "unblock")
		return
	if Input.is_action_just_pressed("punch"):
		_do(f, "punch")
	elif Input.is_action_just_pressed("shove"):
		_do(f, "shove")
	elif Input.is_action_just_pressed("grab"):
		_do(f, "grab")
	if Input.is_action_pressed("block"):
		_do(f, "block")
	elif f.state == "block":
		_do(f, "unblock")


func _ai(f: Dictionary) -> void:
	var st: String = f.state
	if st in ["down", "out", "getup", "grabbed"]:
		f.move = Vector3.ZERO
		return
	var body: Node3D = f.body
	var p := body.global_position
	var tgt = _fighter(int(f.target))
	if tgt == null or tgt.state == "out" or not hostile(f, tgt) or not _reachable(tgt):
		tgt = null
		var bd := 40.0 * 40.0
		for o in _f:
			if o == null or o.id == f.id or o.state == "out" or not hostile(f, o) or not _reachable(o):
				continue
			var d := (o.body as Node3D).global_position.distance_squared_to(p)
			if o.state == "down":
				d += 400.0
			if d < bd:
				bd = d
				tgt = o
		f.target = tgt.id if tgt != null else -1
	if tgt == null:
		f.move = Vector3.ZERO
		if st == "block":
			_set_state(f, "ready")
		return
	var tp := (tgt.body as Node3D).global_position
	var to := Vector3(tp.x - p.x, 0.0, tp.z - p.z)
	var d := to.length()
	var dir := to / maxf(d, 0.01)
	f.yaw = atan2(-dir.x, -dir.z)
	if tgt.state in ["down", "getup"]:
		# do not kick people when they are down: wait nearby
		f.move = -dir * 0.6 if d < 1.6 else Vector3.ZERO
		f.run = false
		if st == "block":
			_set_state(f, "ready")
		return
	# defend
	if st == "ready" and STRIKE.has(tgt.state) and float(tgt.t) < 0.2 and d < 1.8 and _rng.randf() < float(f.block_skill):
		_set_state(f, "block")
		f.block_t = _rng.randf_range(0.4, 0.9)
	if st == "block":
		f.block_t = float(f.block_t) - THINK
		if f.block_t <= 0.0:
			_set_state(f, "ready")
		f.move = Vector3.ZERO
		return
	# retreat > 0: backing off; < 0: will not back off again until it counts up to 0
	if float(f.retreat) > 0.0:
		f.retreat = float(f.retreat) - THINK
		if f.retreat <= 0.0:
			f.retreat = -8.0
		f.move = -dir
		f.run = true
		return
	if float(f.retreat) < 0.0:
		f.retreat = minf(float(f.retreat) + THINK, 0.0)
	elif float(f.hp) < 0.25 * float(f.max_hp) and _rng.randf() < 0.05:
		f.retreat = 1.2
	var pressing := float(f.calm) > 8.0   # nothing has landed for a while: go straight in
	if d > REACH - 0.05 or (pressing and d > 0.75):
		f.move = dir
		f.run = d > 4.0
	elif d < 0.7:
		f.move = -dir * 0.7
		f.run = false
	else:
		if _rng.randf() < 0.15:
			f.strafe = -float(f.strafe)
		f.move = Vector3(-dir.z, 0.0, dir.x) * float(f.strafe) * 0.45
		f.run = false
	if (st == "ready" or st == "holding") and d <= REACH and f.cd <= 0.0:
		var r := _rng.randf()
		if st == "holding" or (tgt.state == "grabbed" and tgt.hold == f.id):
			_do(f, "punch")
		elif tgt.state == "block" and r < 0.55:
			_do(f, "shove")
		elif r < 0.07:
			_do(f, "grab")
		else:
			_do(f, "punch")
		f.cd = _rng.randf_range(0.6, 1.3) / maxf(float(f.aggr), 0.2)


## A fighter others can go for: not the player while riding in a car (player.active false: the body has no
## collision then and stands in the driver's seat).
func _reachable(o: Dictionary) -> bool:
	if not o.player:
		return true
	return (o.body as Node).get("active") != false


func _move(f: Dictionary, dt: float) -> void:
	var body: CharacterBody3D = f.body
	if not body.is_inside_tree():
		return
	var st: String = f.state
	var fig: Figure = f.fig
	if st == "out" or (st == "down" and int(f.rd) >= 0):
		return
	var v := Vector3.ZERO
	if st == "ready" or st == "block" or st == "holding":
		var spd := 3.6 if f.run else 1.7
		if st == "block" or st == "holding":
			spd = 1.0
		v = (f.move as Vector3) * spd
	var push: Vector3 = f.push
	if push != Vector3.ZERO:
		v += push
		f.push = push.move_toward(Vector3.ZERO, 9.0 * dt)
	if st == "grabbed" and int(f.hold) >= 0 and _f[f.hold] != null:
		# held at arm's length in front of the holder
		var h: Dictionary = _f[f.hold]
		var hb: Node3D = h.body
		var want := hb.global_position + _fwd(h) * 0.75
		var dv := want - body.global_position
		v = Vector3(dv.x, 0.0, dv.z) * 8.0
		f.yaw = atan2(_fwd(h).x, _fwd(h).z)
	var vy := float(f.vy)
	if body.is_on_floor():
		vy = -0.5
	else:
		vy -= GRAVITY * dt
	body.velocity = Vector3(v.x, vy, v.z)
	body.move_and_slide()
	f.vy = body.velocity.y
	body.rotation.y = lerp_angle(body.rotation.y, float(f.yaw), minf(1.0, dt * 10.0))
	var hs := Vector2(body.velocity.x, body.velocity.z).length()
	fig.set_motion(hs, body.is_on_floor(), body.velocity.y)
