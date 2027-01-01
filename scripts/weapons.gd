extends Node
## Ranged combat for the 2.0.0 missions (roadmap 2.0.0, STORY_MODE: the rivals in Sales Centre and the Dockyard
## Job; Gillingham Front / mission 11's brawl stays fists only, so missions simply do not give weapons there).
##
## - Aimed shots are ray queries (one reused PhysicsRayQueryParameters3D, SHOT_RAY_MASK) with a cooldown per
##   shooter, a magazine and a reload time. The player aims through the camera: a ray from the camera finds the
##   aim point, the shot goes from the player's hand height to it, so walls between player and aim point block it.
## - Three generic weapon kinds (WEAPONS: pistol, shotgun, carbine). Plain descriptive names only; no names,
##   models or numbers taken from any other game or from real products.
## - Hits: the collider, or up to three of its parents, gets take_hit(damage, pos, dir, shooter) if it has it
##   (pedestrians, rivals, ragdoll triggers). Return true from take_hit when the hit downs the target; a downed
##   target hit by the player is reported as "kill". The signal hit(target, pos, damage, shooter) fires for all.
##   Shots that hit the on-foot player lower player_hp (unless the player has its own take_hit).
## - Blood: a pool of at most MAX_BLOOD (30) flat marks on the ground under a person who is hit (a lit quad with
##   a generated soft-edged texture, not a Decal, so it costs one draw call each and no projection), reused
##   oldest first. Gated by the "blood" setting: Settings section "world", key "blood" (bool, default true).
##   settings.gd is not edited: the key is read with Settings.cfg().has_section_key/get_value and written with
##   Settings.set_value("world", "blood", on) (or weapons.set_blood(on), which also clears the marks).
## - Muzzle flash: a pool of 4 (short omni light without shadows + a small glowing billboard), 60 ms each.
## - The player's shots are reported to the wanted level (wanted.report("shots"), at most once every 2 s).
## - Passers-by (pedestrians.gd keeps them as numbers, without bodies) are looked for along every shot, up to the first
##   solid thing: shoot_walker(), which the roof gun (car_weapons.gd) uses too. One who is hit goes down as from a
##   knock, whoever fired; only the player's own shots are reported ("kill", once per person). Everybody near a
##   shooter runs (frighten(), once a second a shooter).
##
## ======================================== INTEGRATION (main.gd) ========================================
## See scripts/wanted.gd steps 1 and 2:
##        weapons = Weapons.new(); weapons.name = "Weapons"; add_child(weapons); weapons.setup(self)
## setup(game) reads game.cam, game.player, game.car_entry (camera_on_foot()), game.wanted (all optional, read
## when needed). Its crosshair and ammo line are its own CanvasLayer (layer 4), shown only on foot and armed.
## Settings menu (main.gd, optional): a "Blood" CheckBox in the gameplay/world tab:
##        cb.button_pressed = Weapons.blood_on(); cb.toggled.connect(func(on): weapons.set_blood(on))
## On menu return and teleports: weapons.clear_marks() (optional; marks are also reused).
## Missions: weapons.give_weapon("pistol", 36); weapons.take_weapons(); weapons.player_hp / heal_player();
##   rivals: weapons.npc_fire(shooter_node, target_pos, "pistol", accuracy 0..1) every AI tick they want to
##   shoot (cooldown handled here); signals shot(shooter, from, to), hit(...), player_hit(damage, hp),
##   player_down, weapon_changed(id).
## Input actions (added at setup if missing, rebindable): "fire" (left mouse / right trigger), "aim" (right
##   mouse / left trigger: halves the spread), "weapon_next" (Tab / d-pad left; Q is melee "block"). Only read
##   when on foot (fire / aim only when armed; melee.gd stops reading punch / block then).
## No command-line flags. Headless test of the pool and the blood gate: tools/wanted_test.gd.
## Cost: nothing per frame unless armed on foot (three Input checks); 1-2 rays per shot (7 for a shotgun).
## =========================================================================================================

const Layers = preload("res://scripts/layers.gd")
const Settings = preload("res://scripts/settings.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")

signal shot(shooter: Node, from: Vector3, to: Vector3)
signal hit(target: Node, pos: Vector3, damage: float, shooter: Node)
signal player_hit(damage: float, hp: float)
signal player_down
signal weapon_changed(id: String)

## spread in degrees; damage per pellet; range in metres; cooldown and reload in seconds.
const WEAPONS := {
	"pistol": {"name": "Pistol", "damage": 34.0, "cooldown": 0.32, "range": 70.0, "spread": 1.4, "pellets": 1,
		"mag": 12, "reload": 1.4, "auto": false},
	"shotgun": {"name": "Pump shotgun", "damage": 15.0, "cooldown": 0.95, "range": 28.0, "spread": 5.5, "pellets": 7,
		"mag": 6, "reload": 2.6, "auto": false},
	"carbine": {"name": "Carbine", "damage": 24.0, "cooldown": 0.12, "range": 110.0, "spread": 2.2, "pellets": 1,
		"mag": 30, "reload": 2.1, "auto": true},
}
## Layers.SHOT_MASK plus PEOPLE, so people's capsules are hit even before they get their own hit boxes on SHOTS
## (the shooter's own body is excluded by RID).
const SHOT_RAY_MASK := Layers.SHOT_MASK | Layers.PEOPLE
const MAX_BLOOD := 30
const FLASHES := 4
const FLASH_T := 0.06
const SHOTS_REPORT_GAP := 2.0
const PLAYER_HP := 100.0
const SCARE_R := 40.0            # m: passers-by this near a shooter run
const SCARE_EVERY := 1.0         # s between frights from one shooter
## [action, label, keys, mouse buttons, joypad buttons, joypad axis [axis, sign] or []]: melee.gd's layout; the
## same rows are in Controls.ACTIONS (tools/controls_test.gd checks they match).
const ACTIONS := [
	["fire", "Fire", [], [MOUSE_BUTTON_LEFT], [], [JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	["aim", "Aim", [], [MOUSE_BUTTON_RIGHT], [], [JOY_AXIS_TRIGGER_LEFT, 1.0]],
	["weapon_next", "Next weapon", [KEY_TAB], [], [JOY_BUTTON_DPAD_LEFT], []],
]

var game: Node = null
var enabled := true
var player_weapon := ""                # "" = unarmed
var player_inv := {}                   # weapon id -> rounds in reserve
var player_hp := PLAYER_HP
var shots_fired := 0                   # counters for tests and stats
var hits_landed := 0
var blood_override := -1               # -1 follow the setting, 0 off, 1 on (tests)

var _rng := RandomNumberGenerator.new()
var _q: PhysicsRayQueryParameters3D
var _no_excl: Array[RID] = []
var _state := {}                       # shooter instance id -> {"cool": t, "mag": n, "reload": t}
var _clock := 0.0
var _last_report := -100.0
var _down := false
var _blood: Array[MeshInstance3D] = []
var _blood_i := 0
var _blood_mat: StandardMaterial3D
var _flashes: Array[Node3D] = []
var _flash_left: PackedFloat32Array = PackedFloat32Array()
var _flash_i := 0
var _flash_live := 0
var _layer: CanvasLayer
var _cross: Control
var _ammo: Label
var _hud_shown := false
var _ammo_key := -1


func setup(g: Node) -> void:
	game = g
	_rng.randomize()
	ensure_actions()
	_q = PhysicsRayQueryParameters3D.new()
	_q.collision_mask = SHOT_RAY_MASK
	_q.collide_with_areas = false
	_build_blood()
	_build_flashes()
	_build_hud()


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


# ---------- the blood setting (settings.gd is not edited; see the header) ----------

static func blood_on() -> bool:
	var c := Settings.cfg()
	if not c.has_section_key("world", "blood"):
		return true
	return bool(c.get_value("world", "blood", true))


## The setting, unless blood_override is 0 (off) or 1 (on): tests use it so they never touch the settings file.
func blood_enabled() -> bool:
	if blood_override >= 0:
		return blood_override == 1
	return blood_on()


func set_blood(on: bool) -> void:
	Settings.set_value("world", "blood", on)
	if not on:
		clear_marks()


func clear_marks() -> void:
	for m in _blood:
		m.visible = false


func blood_count() -> int:
	var n := 0
	for m in _blood:
		if m.visible:
			n += 1
	return n


# ---------- the player's weapons ----------

func give_weapon(id: String, rounds: int) -> void:
	if not WEAPONS.has(id):
		return
	player_inv[id] = int(player_inv.get(id, 0)) + rounds
	if player_weapon == "":
		select_weapon(id)


func take_weapons() -> void:
	player_inv.clear()
	player_weapon = ""
	weapon_changed.emit("")


func select_weapon(id: String) -> void:
	if id != "" and not player_inv.has(id):
		return
	player_weapon = id
	weapon_changed.emit(id)


func next_weapon() -> void:
	var ids: Array = player_inv.keys()
	if ids.is_empty():
		return
	ids.append("")              # holstered is one of the choices
	var i := ids.find(player_weapon)
	select_weapon(ids[(i + 1) % ids.size()])


func heal_player(hp := PLAYER_HP) -> void:
	player_hp = hp
	_down = false


## Rounds in the magazine of `shooter` for weapon id (a full magazine if it never fired).
func mag_of(shooter: Node, id: String) -> int:
	var st: Dictionary = _state.get(shooter.get_instance_id(), {})
	if st.is_empty() or st.get("id", "") != id:
		return int(WEAPONS[id].mag)
	return int(st.mag)


func _physics_process(dt: float) -> void:
	_clock += dt
	if _flash_live > 0:
		_tick_flashes(dt)
	if _layer == null:
		return
	var foot := _on_foot()
	if foot and not player_inv.is_empty() and Input.is_action_just_pressed("weapon_next"):
		next_weapon()
	var can := foot and player_weapon != ""
	if can != _hud_shown:
		_hud_shown = can
		_layer.visible = can
	var aim := PlaySettings.aiming(not can)      # held, or pressed once (settings)
	if not can:
		return
	var w: Dictionary = WEAPONS[player_weapon]
	var want := Input.is_action_pressed("fire") if w.auto else Input.is_action_just_pressed("fire")
	if want:
		player_fire(aim)
	var mag := mag_of(game.player, player_weapon)
	var res := int(player_inv.get(player_weapon, 0))
	var says := aim and PlaySettings.aim_press       # pressed once, nothing else shows that he is aiming
	var key := mag * 100003 + res * 7 + player_weapon.hash() + int(says)
	if key != _ammo_key:          # rebuild the string only when it changes
		_ammo_key = key
		_ammo.text = "%s%s  %d | %d" % ["Aiming   " if says else "", w.name, mag, res]


## The player is on foot in play (the only time the player's weapons are read). Not while player.control_enabled
## is false (a director cut-scene or knocked down), the same gate melee.gd uses: Controls context "armed" is
## never live in a cut-scene, where pad B / Enter skip it.
func _on_foot() -> bool:
	if not enabled or game == null or game.get("playing") == false:
		return false
	var pl = game.get("player")
	if pl == null or pl.get("control_enabled") == false:
		return false
	var ce = game.get("car_entry")
	return ce != null and ce.has_method("camera_on_foot") and ce.camera_on_foot()


## Shoot where the camera points. Returns fire()'s result ({} if it could not fire).
func player_fire(aiming := false) -> Dictionary:
	if player_weapon == "" or game.get("player") == null or game.get("cam") == null:
		return {}
	var w: Dictionary = WEAPONS[player_weapon]
	var pl: Node3D = game.player
	var cam: Camera3D = game.cam
	var space := _space()
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var far := eye + fwd * (float(w.range) + 6.0)
	var aim_pt := far
	# from level with the player on: what stands between the camera and him is not what he aims at
	var past := eye + fwd * maxf((pl.global_position - eye).dot(fwd) + 0.5, 0.0)
	if space != null:
		_q.from = past
		_q.to = far
		_q.exclude = _excl(pl)
		var r := space.intersect_ray(_q)
		if not r.is_empty():
			aim_pt = r.position
	# somebody under the crosshair, past the player: aim at them, not at the wall behind them
	var peds := _peds()
	if peds != null:
		if (aim_pt - past).dot(fwd) > 0.0:
			var w_on: Dictionary = peds.walker_on_line(past, aim_pt)
			if not w_on.is_empty():
				aim_pt = w_on.pos
	var chest := pl.global_position + Vector3.UP * 1.35
	var dir := aim_pt - chest
	if dir.length() < 0.5:
		dir = fwd
	dir = dir.normalized()
	return fire(pl, chest + dir * 0.45, dir, player_weapon, aiming)


## A rival (or any NPC) shoots at a point. accuracy 1 = as good as the player aiming, 0 = wild.
func npc_fire(shooter: Node3D, target: Vector3, id: String, accuracy := 0.5) -> Dictionary:
	var from := shooter.global_position + Vector3.UP * 1.35
	var dir := target - from
	if dir.length() < 0.1:
		return {}
	dir = dir.normalized()
	return fire(shooter, from + dir * 0.45, dir, id, false, (1.0 - clampf(accuracy, 0.0, 1.0)) * 7.0)


## One trigger pull. Returns {} when the cooldown, reload or ammo stops it, else
## {"hits": n, "end": Vector3 (first pellet's end point), "target": Node or null}.
func fire(shooter: Node3D, from: Vector3, dir: Vector3, id: String, aiming := false, extra_spread := 0.0) -> Dictionary:
	if not WEAPONS.has(id) or not enabled:
		return {}
	var w: Dictionary = WEAPONS[id]
	var key := shooter.get_instance_id()
	var st: Dictionary = _state.get(key, {})
	if st.is_empty() or st.get("id", "") != id:
		st = {"id": id, "cool": -100.0, "mag": int(w.mag), "reload": -100.0}
		_state[key] = st
		if _state.size() > 64:
			_prune_state()
	if _clock < float(st.cool) or _clock < float(st.reload):
		return {}
	var is_player: bool = game != null and shooter == game.get("player")
	if int(st.mag) <= 0:
		_start_reload(st, w, is_player, id)
		return {}
	st.mag = int(st.mag) - 1
	st.cool = _clock + float(w.cooldown)
	shots_fired += 1
	var space := _space()
	var spread := deg_to_rad(float(w.spread) * (0.5 if aiming else 1.0) + extra_spread)
	var res := {"hits": 0, "end": from + dir * float(w.range), "target": null}
	var excl := _excl(shooter)
	for k in int(w.pellets):
		var d := _jitter(dir, spread)
		var to := from + d * float(w.range)
		var end := to
		var r := {}
		if space != null:
			_q.from = from
			_q.to = to
			_q.exclude = excl
			r = space.intersect_ray(_q)
			if not r.is_empty():
				end = r.position
		var who := shoot_walker(from, end, d, is_player)
		if not who.is_empty():
			end = who.pos
			hits_landed += 1
			res.hits = int(res.hits) + 1
		elif not r.is_empty():
			var fall := clampf(1.0 - (from.distance_to(end) / float(w.range) - 0.5), 0.5, 1.0)
			var tgt := _apply_hit(r.collider, r.position, d, float(w.damage) * fall, shooter, is_player)
			if tgt != null:
				res.hits = int(res.hits) + 1
				if res.target == null:
					res.target = tgt
		if k == 0:
			res.end = end
	_muzzle(from, dir)
	shot.emit(shooter, from, res.end)
	if _clock - float(st.get("scare", -100.0)) >= SCARE_EVERY:
		st["scare"] = _clock
		frighten(from)
	if is_player and game.get("wanted") != null and _clock - _last_report > SHOTS_REPORT_GAP:
		_last_report = _clock
		game.wanted.report("shots", from)
	if int(st.mag) <= 0:
		_start_reload(st, w, is_player, id)
	return res


func _peds() -> Node:
	var p: Variant = game.get("pedestrians") if is_instance_valid(game) else null
	return p as Node if is_instance_valid(p) and (p as Node).has_method("walker_on_line") else null


## The one place where a bullet, from any gun on foot or on a car, meets passers-by. `to` is where the shot met something
## solid (or its range ran out). Returns {} or {"i": walker, "pos": where}: the shot ends there. They go down as from a
## knock and mostly get up again. by_player: the player pulled this trigger, so it is a crime of his; nobody else's
## bullets are. hurt false: only look (a copy of another PC's shot).
func shoot_walker(from: Vector3, to: Vector3, dir: Vector3, by_player: bool, hurt := true) -> Dictionary:
	var peds := _peds()
	if peds == null:
		return {}
	var who: Dictionary = peds.walker_on_line(from, to)
	if who.is_empty() or not hurt:
		return who
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	if not peds.knock(int(who.i), flat * 3.5 + Vector3.UP, who.pos, false):
		return {}
	add_blood(who.pos)             # does nothing with the blood setting off
	if by_player and peds.first_shot(int(who.i)) and game.get("wanted") != null:
		game.wanted.report("kill", who.pos)
	return who


## Passers-by near a gunshot run off.
func frighten(at: Vector3, radius := SCARE_R) -> void:
	var peds := _peds()
	if peds != null:
		peds.scare(at, radius)


func _start_reload(st: Dictionary, w: Dictionary, is_player: bool, id: String) -> void:
	if is_player:
		var have := int(player_inv.get(id, 0))
		if have <= 0:
			return
		var n := mini(have, int(w.mag))
		player_inv[id] = have - n
		st.mag = n
	else:
		st.mag = int(w.mag)
	st.reload = _clock + float(w.reload)


func _prune_state() -> void:
	for k in _state.keys():
		if not is_instance_id_valid(k):
			_state.erase(k)


func _jitter(dir: Vector3, cone: float) -> Vector3:
	if cone <= 0.0:
		return dir
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.01:
		side = dir.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(dir).normalized()
	var a := _rng.randf() * TAU
	var r := sqrt(_rng.randf()) * tan(cone)
	return (dir + (side * cos(a) + up * sin(a)) * r).normalized()


func _excl(shooter: Node) -> Array[RID]:
	var out: Array[RID] = []
	if shooter is CollisionObject3D:
		out.append((shooter as CollisionObject3D).get_rid())
	return out


func _space() -> PhysicsDirectSpaceState3D:
	var w: World3D = null
	if game is Node3D:
		w = (game as Node3D).get_world_3d()
	elif get_viewport() != null:
		w = get_viewport().world_3d
	return w.direct_space_state if w != null else null


## Hand a hit to whatever was hit. Returns the node that took it (or null for walls and ground).
func _apply_hit(collider: Object, pos: Vector3, dir: Vector3, dmg: float, shooter: Node, by_player: bool) -> Node:
	if not (collider is Node):
		return null
	var n := collider as Node
	var person := n.is_in_group("people")
	if n is CollisionObject3D and ((n as CollisionObject3D).collision_layer & (Layers.PEOPLE | Layers.SHOTS)) != 0:
		person = true
	var player = game.get("player") if game != null else null
	var tgt: Node = null
	var t := n
	for i in 4:
		if t == null:
			break
		if t.has_method("take_hit"):
			tgt = t
			break
		t = t.get_parent()
	var downed := false
	if tgt != null:
		downed = tgt.call("take_hit", dmg, pos, dir, shooter) == true
		person = person or tgt.is_in_group("people")
	if player != null and (n == player or tgt == player):
		person = true
		tgt = player
		if not player.has_method("take_hit"):
			_hurt_player(dmg)
	if tgt == null and not person:
		if n is TrafficCar:
			hit.emit(n, pos, dmg, shooter)
			return n
		return null
	if tgt == null:
		tgt = n
	hits_landed += 1
	hit.emit(tgt, pos, dmg, shooter)
	if person and blood_enabled():
		add_blood(pos)
	if downed and by_player and game.get("wanted") != null:
		game.wanted.report("kill", pos)
	return tgt


func _hurt_player(dmg: float) -> void:
	var dr = game.get("director") if game != null else null
	if _down or dr != null and is_instance_valid(dr) and dr.get("active") == true:      # nobody harms him in a scene
		return
	player_hp = maxf(player_hp - dmg, 0.0)
	player_hit.emit(dmg, player_hp)
	if player_hp <= 0.0:
		_down = true
		player_down.emit()


# ---------- blood marks (pooled, gated by the setting) ----------

func _build_blood() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.95))
	g.set_color(1, Color(1, 1, 1, 0.0))
	g.add_point(0.55, Color(1, 1, 1, 0.8))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	_blood_mat = StandardMaterial3D.new()
	_blood_mat.albedo_color = Color(0.32, 0.02, 0.03)
	_blood_mat.albedo_texture = tex
	_blood_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blood_mat.roughness = 0.25
	_blood_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	for i in MAX_BLOOD:
		var m := MeshInstance3D.new()
		m.mesh = pm
		m.material_override = _blood_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		_blood.append(m)


## A mark on the ground under pos (or at pos if nothing is found below). Returns false when blood is off.
func add_blood(pos: Vector3) -> bool:
	if not blood_enabled():
		return false
	var p := pos
	var nrm := Vector3.UP
	var space := _space()
	if space != null:
		var keep := _q.collision_mask
		_q.collision_mask = Layers.GROUND_MASK
		_q.from = pos + Vector3.UP * 0.2
		_q.to = pos + Vector3.DOWN * 3.0
		_q.exclude = _no_excl
		var r := space.intersect_ray(_q)
		_q.collision_mask = keep
		if not r.is_empty():
			p = r.position
			nrm = r.normal
	var m := _blood[_blood_i]
	_blood_i = (_blood_i + 1) % MAX_BLOOD
	var x := nrm.cross(Vector3.FORWARD)
	if x.length() < 0.01:
		x = nrm.cross(Vector3.RIGHT)
	x = x.normalized()
	var b := Basis(x, nrm, x.cross(nrm).normalized()).orthonormalized()
	b = b.rotated(nrm, _rng.randf() * TAU)
	var s := _rng.randf_range(0.45, 1.1)
	m.transform = Transform3D(b * Basis.from_scale(Vector3(s, 1.0, s * _rng.randf_range(0.7, 1.0))), p + nrm * 0.02)
	m.visible = true
	return true


# ---------- muzzle flash (pooled) ----------

func _build_flashes() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.75, 0.35)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.28, 0.28)
	_flash_left.resize(FLASHES)
	for i in FLASHES:
		var n := Node3D.new()
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.8, 0.45)
		l.light_energy = 2.5
		l.omni_range = 5.0
		l.shadow_enabled = false
		n.add_child(l)
		var q := MeshInstance3D.new()
		q.mesh = qm
		q.material_override = mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(q)
		n.visible = false
		add_child(n)
		_flashes.append(n)
		_flash_left[i] = 0.0


func _muzzle(at: Vector3, _dir: Vector3) -> void:
	var n := _flashes[_flash_i]
	if _flash_left[_flash_i] <= 0.0:
		_flash_live += 1
	_flash_left[_flash_i] = FLASH_T
	_flash_i = (_flash_i + 1) % FLASHES
	n.global_position = at
	n.visible = true


func _tick_flashes(dt: float) -> void:
	for i in FLASHES:
		if _flash_left[i] > 0.0:
			_flash_left[i] -= dt
			if _flash_left[i] <= 0.0:
				_flashes[i].visible = false
				_flash_live -= 1


# ---------- crosshair and ammo line ----------

class Cross extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var col := Color(1, 1, 1, 0.85)
		draw_arc(c, 7.0, 0.0, TAU, 20, col, 1.5, true)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * 10.0, c + d * 15.0, col, 2.0, true)


func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 4
	_layer.visible = false
	add_child(_layer)
	_cross = Cross.new()
	_cross.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_cross)
	_ammo = Label.new()
	_ammo.anchor_left = 1.0
	_ammo.anchor_right = 1.0
	_ammo.anchor_top = 1.0
	_ammo.anchor_bottom = 1.0
	_ammo.offset_left = -320
	_ammo.offset_right = -24
	_ammo.offset_top = -168         # above the speed
	_ammo.offset_bottom = -138
	_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ammo.add_theme_font_size_override("font_size", 20)
	_ammo.add_theme_color_override("font_outline_color", Color.BLACK)
	_ammo.add_theme_constant_override("outline_size", 6)
	_ammo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_ammo)
