extends Node
## The player's health (2.2): the bar, the red flash on the side a hit came from, and slow recovery out of danger.
##
## The number itself stays where it was: weapons.gd `player_hp`, with its player_hit / player_down. melee.gd keeps a
## second figure of its own for fists. In free roam and side jobs this module holds the two equal, so there is one
## health whatever hurt him; fists alone still only knock him down (melee.gd gets him up at 40, as before).
##
## - Recovery: QUIET_T s after the last hit and after the last shot by anybody else within SHOT_R of him, and never while
##   the police (officers, cars, helicopter) have him in sight, are after him on foot or are arresting him: RATE points a second. While he is wanted
##   it stops at CAP_WANTED: 60 is two carbine hits (24 each) to spare where full health is four, so a second shoot-out
##   is about three fifths as long as the first (12 to 20 s in the open). Not wanted: all the way.
## - Story missions (missions.active kind "story") keep the rules they had: the two figures stay apart, nothing
##   recovers by itself, and losing the police heals him at once. The bar (showing the lower figure) and flash still work.
## - Flash: a red arc round the middle of the screen, towards whoever did it, relative to the camera, on foot and in a
##   car (nobody in a car is hurt by a shot: there it means a hit on the car). It never brightens more often than once
##   in GAP s, however many hits land: hits from the same side hold it, one from another side waits its turn.
##   Setting "gameplay" / "reduce_flashes" (default off): dim, slow to come up, at most once in GAP_REDUCED s.
## - Bar: bottom left, over the key hints. Seen when hurt, with a weapon out or wanted; it fades otherwise.
##
##   const PlayerHealth = preload("res://scripts/player_health.gd")
##   player_health = PlayerHealth.new(); add_child(player_health); player_health.setup(self)
## setup(game) after weapons, melee, wanted, police_armed, missions and car_weapons; reads those and game.player, car_entry,
## police, cam, hud (all but weapons optional).
## API: hp(); restore() full health; refresh() after weapons were changed without a signal (a loaded save);
##   hurt(damage, from) for harm with no module of its own; reduced(), set_reduced(on) the setting.
##   Falls and crashes cost no health in this game and nothing here changes that.
## Cost: no _process at all at full health once the bar and the flash have settled; signals wake it.
## Integration: docs/INTEGRATE_2_2.md "Player health". Test: tools/player_health_test.gd

const Settings = preload("res://scripts/settings.gd")

const FULL := 100.0
const QUIET_T := 8.0
const RATE := 4.0             # points a second
const CAP_WANTED := 60.0
const SHOT_R := 80.0          # m: a shot fired this near keeps him in danger
const THINK := 0.25

const RISE := 0.08            # s
const HOLD := 0.15
const FALL := 0.7
const GAP := 0.6              # s between two brightenings: under two a second
const RISE_REDUCED := 0.35
const GAP_REDUCED := 1.5
const PEAK := 0.7
const PEAK_REDUCED := 0.25
const SAME_SIDE := 0.45       # rad

const BAR_POS := Vector2(20.0, -84.0)      # from the bottom left corner
const BAR_SIZE := Vector2(240.0, 36.0)
const BAR_IN := 0.2
const BAR_OUT := 0.8
const BAR_HOLD := 2.0

var game: Node = null
var weapons: Node = null
var melee: Node = null
var bar: Bar = null
var arc: Arc = null
var brightenings := 0         # for the test

var _reduced := false
var _hp := FULL               # the shared figure, and both sides as last seen
var _gun := FULL
var _fist := FULL
var _story := false
var _quiet := 0.0
var _think_t := 0.0
var _hold := 0.0
var _down_frame := -1
var _shot_from := Vector3.INF
var _shot_frame := -1

var _from := Vector3.INF
var _level := 0.0
var _peak := 0.0
var _rising := false
var _flash_hold := 0.0
var _since := 100.0
var _next_from := Vector3.INF
var _next_strength := 0.0
var _burst := 0.0             # points taken in the tick that began this flash
var _burst_frame := -1


## The panel, "Health" and the bar in it. Redrawn only when the filled part changes by a pixel.
class Bar extends Control:
	const BOX := Color(0.0, 0.0, 0.0, 0.55)
	const TROUGH := Color(1.0, 1.0, 1.0, 0.16)
	const GOOD := Color(0.45, 0.8, 0.45)
	const LOW := Color(1.0, 0.7, 0.2)
	const BAD := Color(1.0, 0.3, 0.2)
	var px := -1
	var share := 1.0
	var _box := StyleBoxFlat.new()

	func _init() -> void:
		name = "HealthBar"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.bg_color = BOX
		_box.set_corner_radius_all(8)
		anchor_top = 1.0
		anchor_bottom = 1.0
		offset_left = BAR_POS.x
		offset_top = BAR_POS.y
		offset_right = BAR_POS.x + BAR_SIZE.x
		offset_bottom = BAR_POS.y + BAR_SIZE.y
		modulate.a = 0.0
		visible = false

	func show_share(s: float) -> void:
		var p := ceili(clampf(s, 0.0, 1.0) * 150.0)
		if p != px:
			px = p
			share = s
			queue_redraw()

	func _draw() -> void:
		draw_style_box(_box, Rect2(Vector2.ZERO, size))
		draw_string(get_theme_default_font(), Vector2(12.0, 24.0), "Health", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.95, 0.95))
		var r := Rect2(76.0, 12.0, 150.0, 12.0)
		draw_rect(r, TROUGH)
		r.size.x = float(px)
		draw_rect(r, BAD if share <= 0.25 else (LOW if share <= 0.6 else GOOD))


## The arc, drawn once pointing up; it is turned and faded, never redrawn.
class Arc extends Control:
	const HALF := 0.6         # rad each side
	const STEPS := 20
	const R_IN := 230.0       # px on a screen 900 high
	const R_MID := 325.0
	const R_OUT := 352.0

	func _init() -> void:
		name = "HitFlash"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_CENTER)
		modulate.a = 0.0
		visible = false

	func _draw() -> void:
		for i in STEPS:
			var a := lerpf(-HALF, HALF, float(i) / STEPS)
			var b := lerpf(-HALF, HALF, float(i + 1) / STEPS)
			_quad(a, b, R_IN, R_MID, 0.0, 1.0)
			_quad(a, b, R_MID, R_OUT, 1.0, 0.0)

	func _quad(a: float, b: float, r0: float, r1: float, k0: float, k1: float) -> void:
		var da := Vector2(sin(a), -cos(a))
		var db := Vector2(sin(b), -cos(b))
		var ea := cos(a / HALF * PI * 0.5)
		var eb := cos(b / HALF * PI * 0.5)
		draw_primitive(PackedVector2Array([da * r0, da * r1, db * r1, db * r0]),
			PackedColorArray([_red(k0 * ea), _red(k1 * ea), _red(k1 * eb), _red(k0 * eb)]), PackedVector2Array())

	static func _red(a: float) -> Color:
		return Color(0.85, 0.06, 0.05, a)


func setup(g: Node) -> void:
	game = g
	weapons = g.get("weapons")
	melee = g.get("melee")
	_reduced = reduced()
	bar = Bar.new()
	arc = Arc.new()
	var hud: Node = g.get("hud")
	if hud == null:
		hud = self
	hud.add_child(arc)
	hud.move_child(arc, 0)            # behind every label and gauge
	hud.add_child(bar)
	weapons.hit.connect(_on_hit)
	weapons.shot.connect(_on_shot)
	weapons.player_hit.connect(func(_d: float, _left: float) -> void: _harmed())
	weapons.player_down.connect(_on_down)
	weapons.weapon_changed.connect(func(_id: String) -> void: _wake())
	if melee != null:
		melee.hit.connect(_on_fist)
	var w: Node = g.get("wanted")
	if w != null:
		w.level_changed.connect(func(_l: int, _old: int) -> void: _wake())
		w.cleared.connect(_on_cleared)
	var cw: Node = g.get("car_weapons")
	if cw != null:
		cw.took_hit.connect(_on_car_hit)
	var pa: Node = g.get("police_armed")
	if pa != null:
		pa.tyre_shot.connect(func(_wheel: int) -> void: _car_shot(Vector3.INF, 2.5))
	_wake()


# ---------- the setting ----------

static func reduced() -> bool:
	return bool(Settings.cfg().get_value("gameplay", "reduce_flashes", false))


func set_reduced(on: bool) -> void:
	Settings.set_value("gameplay", "reduce_flashes", on)
	_reduced = on


# ---------- the figure ----------

## What he has left: the shared figure, or in a story mission the lower of the two.
func hp() -> float:
	return minf(float(weapons.player_hp), _fists())


## Is he in melee.gd's list? Without it the guns' figure is the only one, and must not be counted twice.
func _has_fists() -> bool:
	return melee != null and int(melee.player_id) >= 0


func _fists() -> float:
	return float(melee.health(melee.player_id)) if _has_fists() else float(weapons.player_hp)


func in_story() -> bool:
	var m: Node = game.get("missions")
	return m != null and not (m.active as Dictionary).is_empty() and str(m.active.get("kind", "")) == "story"


func restore() -> void:
	weapons.heal_player()
	if _has_fists():
		melee.heal(melee.player_id, FULL)
	_agree(FULL)
	_end_flash()
	_wake()


func refresh() -> void:
	_wake()


## Harm from something that has no health rule of its own. from: where it came from (INF: no side to show).
func hurt(damage: float, from := Vector3.INF) -> void:
	if damage <= 0.0:
		return
	if from.is_finite():
		_flash(from, damage)
	weapons._hurt_player(damage)


func _agree(v: float) -> void:
	_hp = v
	_gun = float(weapons.player_hp)
	_fist = _fists()


## Fists and everything else take from, and give to, the same figure.
func _share() -> void:
	var gun := float(weapons.player_hp)
	var fist := _fists()
	if gun == _gun and fist == _fist:
		return
	if gun <= 0.0:                    # down: whoever handles player_down heals him
		_agree(0.0)
		return
	if not _has_fists():
		_set_both(gun)
		return
	var v := maxf(fist, _hp) if _fist <= 0.0 and fist > 0.0 else _hp + (gun - _gun) + (fist - _fist)
	_set_both(clampf(v, 1.0, FULL))


func _set_both(v: float) -> void:
	weapons.player_hp = v
	var fist := _fists()
	if _has_fists() and fist > 0.0:      # at 0 he is on the floor: melee.gd gets him up
		melee.heal(melee.player_id, v - fist)
	_agree(v)


# ---------- what happens to him ----------

func _harmed() -> void:
	_quiet = 0.0
	_wake()


func _on_hit(target: Node, _pos: Vector3, damage: float, shooter: Node) -> void:
	if target != game.get("player") or shooter == target or Engine.get_physics_frames() == _down_frame:
		return                        # after the shot that put him down he is already somewhere else
	if shooter is Node3D:
		_flash((shooter as Node3D).global_position, damage)


func _on_fist(attacker: int, target: int, damage: float, _kind: String) -> void:
	if target != int(melee.player_id) or damage <= 0.0:
		return
	_harmed()
	var b: Node3D = melee.body_of(attacker)
	if b != null:
		_flash(b.global_position, damage)


func _on_shot(shooter: Node, from: Vector3, _to: Vector3) -> void:
	if shooter == game.get("player"):
		return
	_shot_from = from
	_shot_frame = Engine.get_physics_frames()
	if is_processing() and from.distance_squared_to(_at()) < SHOT_R * SHOT_R:
		_quiet = 0.0


func _on_car_hit(amount: float, point: Vector3, attacker: Node, _kind: String) -> void:
	if attacker is Node3D and attacker != game.get("car"):
		_car_shot((attacker as Node3D).global_position, amount, true)
	else:
		_car_shot(point, amount)


## A round that met his car: unless the shooter is known, it came from the shot of this same tick, if there was one.
func _car_shot(from: Vector3, amount: float, known := false) -> void:
	if not _in_car():
		return                        # his empty car
	if not known and _shot_frame == Engine.get_physics_frames():
		from = _shot_from
	if from.is_finite():
		_quiet = 0.0
		_flash(from, amount)


func _on_down() -> void:
	_down_frame = Engine.get_physics_frames()
	_end_flash()
	if float(weapons.player_hp) > 0.0 and not in_story():
		_set_both(float(weapons.player_hp))      # main.gd has just healed him: what fists did goes too
	_wake()


func _on_cleared() -> void:
	if in_story():
		weapons.heal_player()
	_wake()


# ---------- the loop ----------

func _wake() -> void:
	set_process(true)


func _process(dt: float) -> void:
	tick(dt)


func tick(dt: float) -> void:
	if game.get("playing") == false:
		return
	var story := in_story()
	if story:
		_story = true
	else:
		if _story:                    # back in free roam: one figure again, the lower
			_story = false
			_set_both(maxf(hp(), 1.0))
		_share()
	_quiet += dt
	_think_t += dt
	if _think_t >= THINK:
		if not story:
			_recover(_think_t)
		_think_t = 0.0
	var left := hp()
	_tick_bar(dt, left)
	_tick_flash(dt)
	if left >= FULL and _level <= 0.0 and not _next_from.is_finite() and _since >= GAP_REDUCED and (bar.modulate.a == 1.0 if _wants_bar(left) else not bar.visible):
		set_process(false)


func _recover(dt: float) -> void:
	if _quiet < QUIET_T or _hp <= 0.0 or _fist <= 0.0:
		return
	var cap := CAP_WANTED if _wanted() > 0 else FULL
	if _hp < cap and not _threatened():
		_set_both(minf(_hp + RATE * dt, cap))


func _wanted() -> int:
	var w: Node = game.get("wanted")
	return int(w.level) if w != null else 0


## The police have him in sight (from a car or the helicopter too), are after him on foot, or are holding him.
func _threatened() -> bool:
	var pa: Node = game.get("police_armed")
	if pa != null and pa.active() and (pa.sees_player() or pa.surrendering()):
		return true
	if _wanted() <= 0:
		return false
	if game.wanted.is_seen():
		return true
	var p: Node = game.get("police")
	return p != null and (p.foot_count() > 0 or float(p.get("_bust_t")) > 0.0)


## At the wheel of game.car (a boat is driven too, but then the car is an empty one somewhere else).
func _in_car() -> bool:
	var ce: Node = game.get("car_entry")
	return ce != null and ce.driving() and not (ce.has_method("in_boat") and ce.in_boat())


func _at() -> Vector3:
	var n: Node3D = game.get("car") if _in_car() else game.get("player")
	return n.global_position if n != null else Vector3.ZERO


# ---------- the bar ----------

func _wants_bar(left: float) -> bool:
	return left < FULL or str(weapons.player_weapon) != "" or _wanted() > 0


func _tick_bar(dt: float, left: float) -> void:
	bar.show_share(left / FULL)
	if _wants_bar(left):
		_hold = BAR_HOLD
		if bar.modulate.a < 1.0:
			bar.visible = true
			bar.modulate.a = minf(bar.modulate.a + dt / BAR_IN, 1.0)
	elif bar.visible:
		_hold -= dt
		if _hold <= 0.0:
			bar.modulate.a = maxf(bar.modulate.a - dt / BAR_OUT, 0.0)
			bar.visible = bar.modulate.a > 0.0


# ---------- the flash ----------

## 0..1 for a hit: 0.3 for a round in the bodywork, 0.75 for a carbine round, 1 from 36 points up.
static func strength(damage: float) -> float:
	return clampf(0.25 + damage / 48.0, 0.0, 1.0)


## Which way `from` is, seen from `at`: radians clockwise from the top of the screen (0 ahead, PI/2 right, PI behind).
static func side_angle(from: Vector3, at: Vector3, view: Basis) -> float:
	var f := Vector2(-view.z.x, -view.z.z)
	if f.length_squared() < 0.01:
		f = Vector2(view.y.x, view.y.z)       # looking straight down or up
	var to := Vector2(from.x - at.x, from.z - at.z)
	return f.angle_to(to)


func _flash(from: Vector3, damage: float) -> void:
	_wake()
	var s := strength(damage)
	if _burst_frame == Engine.get_physics_frames() and _rising and _same_side(from):
		_burst += damage              # the pellets of one shotgun shell: one flash, as strong as all of them
		_peak = maxf(_peak, strength(_burst) * (PEAK_REDUCED if _reduced else PEAK))
		return
	if _since >= (GAP_REDUCED if _reduced else GAP):
		_brighten(from, s)
		_burst = damage
		_burst_frame = Engine.get_physics_frames()
		return
	# the flash of a moment ago stands for this hit too, if it can still be seen well
	if (_peak if _rising else _level) >= 0.5 * s * (PEAK_REDUCED if _reduced else PEAK) and _same_side(from):
		_flash_hold = HOLD            # no brighter, only longer
	else:
		_next_from = from
		_next_strength = s


func _same_side(from: Vector3) -> bool:
	var at := _at()
	return absf(Vector2(from.x - at.x, from.z - at.z).angle_to(Vector2(_from.x - at.x, _from.z - at.z))) < SAME_SIDE


func _brighten(from: Vector3, s: float) -> void:
	_from = from
	_peak = maxf(s * (PEAK_REDUCED if _reduced else PEAK), _level)
	_rising = true
	_flash_hold = HOLD
	_since = 0.0
	_next_from = Vector3.INF
	brightenings += 1


func _end_flash() -> void:
	_level = 0.0
	_rising = false
	_next_from = Vector3.INF
	arc.modulate.a = 0.0
	arc.visible = false


func _tick_flash(dt: float) -> void:
	_since += dt
	if _next_from.is_finite() and _since >= (GAP_REDUCED if _reduced else GAP):
		_brighten(_next_from, _next_strength)
	if _rising:
		_level = minf(_level + _peak * dt / (RISE_REDUCED if _reduced else RISE), _peak)
		_rising = _level < _peak
	elif _flash_hold > 0.0:
		_flash_hold -= dt
	elif _level > 0.0:
		_level = maxf(_level - _peak * dt / FALL, 0.0)
	var on := _level > 0.0
	if arc.visible != on:
		arc.visible = on
	if not on:
		return
	arc.modulate.a = _level
	var cam: Camera3D = game.get("cam")
	if cam != null:
		arc.rotation = side_angle(_from, _at(), cam.global_basis)
	var view := arc.get_viewport_rect().size
	arc.scale = Vector2.ONE * minf(view.x, view.y) / 900.0
