extends Node
## Wanted level (roadmap 2.0.0): 0 to 5. Crimes add "heat"; the level is read from the heat. Crimes nobody
## official saw (people phoning it in) can raise you to level 2 at most; a crime a police unit sees counts double
## and has no cap. While any police unit has you in its sight line the level holds; once you are out of sight
## for long enough (longer at higher levels) the heat drains and the level falls step by step to 0. Until a unit
## has seen you at all (police still on their way), the wait is longer (lose_after()).
## Gunfire alone (GUNFIRE kinds: shots, and bullets in cars, from any of the player's guns) gives level 2 at once when a
## unit sees it and level 3 after about FIRE_TO_3 seconds of it in sight, never more: levels 4 and 5 need people or
## police hurt, or police cars wrecked (owner, 23 Dec 2026).
##
## The HUD indicator is five small original badge shapes (a shield outline with a notch), top right, that
## flash while you are seen and glow steady while the police are searching. Not copied from any game.
##
## ======================================== INTEGRATION (main.gd) ========================================
## 1. Preloads and fields near the top of main.gd:
##        const Wanted = preload("res://scripts/wanted.gd")
##        const Police = preload("res://scripts/police.gd")
##        const Weapons = preload("res://scripts/weapons.gd")
##        const SaveGame = preload("res://scripts/savegame.gd")
##        var wanted: Node = null
##        var police: Node = null
##        var weapons: Node = null
## 2. In _setup_world(), AFTER traffic is added and AFTER the on-foot module (player/car_entry, see player.gd
##    step 2), add:
##        wanted = Wanted.new(); wanted.name = "Wanted"; add_child(wanted); wanted.setup(self)
##        police = Police.new(); police.name = "Police"; add_child(police); police.setup(self)
##        weapons = Weapons.new(); weapons.name = "Weapons"; add_child(weapons); weapons.setup(self)
##    wanted.setup() connects to game.car (contact monitor on, body_entered) so hitting traffic, police cars
##    and people while driving is reported by itself. Its HUD is its own CanvasLayer (layer 4); it hides
##    itself whenever game.hud is hidden.
## 3. Other modules report crimes through one call (pos = where it happened):
##        game.wanted.report("hit_person", pos)    # pedestrians module: a person knocked down by the player
##        game.wanted.report("assault", pos)       # melee module: the player punched someone
##        game.wanted.report("shots", pos)         # weapons.gd does this itself for the player's shots
##        game.wanted.report("hit_car" | "hit_police" | "kill", pos)
##        game.wanted.report("shot_car" | "shot_police" | "wreck_police", pos)   # the roof gun (car_weapons.gd)
##    Kinds and weights: HEAT below; unknown kinds count as "hit_car".
## 4. On going back to the menu (_show_menu) and on every teleport/spawn (_start, _spawn_at, and the new
##    _start_at for Continue): `wanted.clear(); police.clear(); weapons.clear_marks()`. (If traffic.clear() runs
##    without police.clear(), police drops its units by itself through traffic.car_pooled.)
## 5. Missions: wanted.set_level(n) for a scripted level, wanted.max_level = n to cap it (The Cone: 1),
##    wanted.frozen = true to hold it during scenes; signals level_changed(level, old), cleared, crime(kind, pos).
## 6. Consequences (none built in): connect `police.busted` (e.g. a fine via missions._set_money(money()-100) or
##    a mission fail, then _spawn_at somewhere) and `weapons.player_down` (respawn + weapons.heal_player()).
## 7. Automated drive suites (--autotest, --bench, --roundabouts and the like): set
##    `wanted.enabled = false; police.enabled = false; police.clear()` at their start, or a bump into
##    traffic during the drive raises a level and police cars join the measured traffic.
## 8. Car contacts are only crimes while game.car_entry.driving() (if car_entry exists): traffic touching
##    the player's empty, parked car is not reported. A contact with a police car that is mid-PIT, or that
##    drove into the player (police_at_fault()), is never the player's crime (owner requests 2.0, section 1).
## No input actions. No command-line flags. Headless test (with the save round trip):
##        godot --headless --path . --script res://tools/wanted_test.gd
## Cost: a few float operations per frame; HUD redraw only on change or while flashing (8 times a second).
## =========================================================================================================

signal level_changed(level: int, old: int)
signal cleared
signal crime(kind: String, pos: Vector3)

## Heat for each kind of crime (before the double-when-seen rule).
const HEAT := {"hit_car": 6.0, "hit_police": 25.0, "hit_person": 30.0, "assault": 18.0, "shots": 35.0, "kill": 70.0,
	"shot_car": 35.0, "shot_police": 35.0, "wreck_police": 70.0}
## Kinds that are only shooting: _gunfire() counts them.
const GUNFIRE := ["shots", "shot_car", "shot_police"]
const FIRE_TO_3 := 15.0      # s of firing in sight of a unit from level 2 to level 3
const FIRE_GAP := 2.5        # s: the most that one report of gunfire stands for (they come every 2 s)
## Heat at which each level starts (index = level).
const LEVEL_AT := [0.0, 10.0, 55.0, 120.0, 210.0, 320.0]
const HEAT_MAX := 400.0
const SEEN_MULT := 2.0
## Crimes that no police unit saw raise the level to this at most.
const UNSEEN_CAP := 2
## Seconds out of sight before the heat starts to drain, by level.
const LOSE_AFTER := [0.0, 6.0, 10.0, 14.0, 20.0, 26.0]
const ENGAGE_WAIT_MULT := 2.0
const ENGAGE_WAIT_ADD := 12.0
## Heat drained per second once lost.
const DRAIN := 16.0
## Being seen lasts this long after the last sighting (police check sight a few times a second).
const SEEN_HOLD := 0.8
## The same car bumped again within this time is not a new crime.
const BUMP_GAP := 2.0
const BUMP_SPEED := 3.0      # m/s relative speed for a car contact to count
const PERSON_SPEED := 2.5    # m/s for a person contact to count

var game: Node = null
var level := 0
var heat := 0.0
var max_level := 5
var frozen := false
var enabled := true
var last_known := Vector3.INF     # where the police think you are (last sighting or last reported crime)
var unseen_t := 0.0               # seconds since you were last seen (while wanted)
var crimes := 0                   # crimes counted this session (stats / tests)
var engaged := false              # a police unit has seen you since you became wanted

var _t := 0.0
var _seen_at := -100.0
var _fire_at := -100.0            # when gunfire was last reported
var _bumps := {}                  # instance id -> time of last counted contact
var _hud: Control = null
var _layer: CanvasLayer = null
var _hud_t := 0.0


func setup(g: Node) -> void:
	game = g
	if g != null and g.get("car") != null:
		watch_car(g.car)
	_build_hud()


## Count crimes from a RigidBody's contacts (the player's car): traffic, police cars, people.
func watch_car(body: Node) -> void:
	if not (body is RigidBody3D):
		return
	var rb := body as RigidBody3D
	rb.contact_monitor = true
	rb.max_contacts_reported = maxi(rb.max_contacts_reported, 4)
	if not rb.has_meta("wanted_watch"):
		rb.set_meta("wanted_watch", true)
		rb.body_entered.connect(_on_car_contact.bind(rb))


func _on_car_contact(other: Node, rb: RigidBody3D) -> void:
	if not enabled or other == null:
		return
	# only while someone drives it: traffic nudging the player's empty car is not the player's crime
	var ce = game.get("car_entry") if game != null else null
	if ce != null and ce.has_method("driving") and not ce.driving():
		return
	var other_v := Vector3.ZERO
	if other is TrafficCar:
		var tc := other as TrafficCar
		other_v = Vector3(tc.f2.x, 0.0, tc.f2.y) * tc.speed
	elif other is RigidBody3D:
		other_v = (other as RigidBody3D).linear_velocity
	elif other is CharacterBody3D:
		other_v = (other as CharacterBody3D).velocity
	var rel := (rb.linear_velocity - other_v).length()
	if other is Node3D and other.has_meta("police") and police_at_fault(other as Node3D, other_v, rb.global_position, rb.linear_velocity):
		return
	var person: bool = other.is_in_group("people") or (other is CollisionObject3D and ((other as CollisionObject3D).collision_layer & 8) != 0 and not (other is TrafficCar))
	if game != null and game.get("player") != null and other == game.player:
		return
	if person:
		if rel < PERSON_SPEED:
			return
	elif not (other is TrafficCar) or rel < BUMP_SPEED:
		return
	var id := other.get_instance_id()
	if _t - float(_bumps.get(id, -100.0)) < BUMP_GAP:
		return
	if _bumps.size() > 32:
		_bumps.clear()
	_bumps[id] = _t
	var kind := "hit_person" if person else ("hit_police" if other.has_meta("police") else "hit_car")
	report(kind, rb.global_position)


## A contact between a police car and the player's car is the police's doing (not a crime) when the police car
## is mid-PIT (police.gd sets the meta "pit_until", a Time.get_ticks_msec() / 1000 deadline) or was closing on
## the player faster than the player was closing on it.
static func police_at_fault(pol: Node3D, pol_v: Vector3, car_pos: Vector3, car_v: Vector3) -> bool:
	if pol.has_meta("pit_until") and Time.get_ticks_msec() / 1000.0 < float(pol.get_meta("pit_until")):
		return true
	var n := car_pos - pol.global_position
	n.y = 0.0
	if n.length() < 0.01:
		return false
	n = n.normalized()
	return pol_v.dot(n) > car_v.dot(-n) + 0.5


## A crime happened at pos. Returns the heat it added.
func report(kind: String, pos: Vector3) -> float:
	if not enabled or frozen:
		return 0.0
	var w: float = HEAT.get(kind, HEAT.hit_car)
	var seen := is_seen()
	var add := w * (SEEN_MULT if seen else 1.0)
	var before := heat
	if kind in GUNFIRE:
		_gunfire(add, seen)
	elif seen:
		heat = minf(heat + add, HEAT_MAX)
	else:
		# phoned in by people: never past the top of UNSEEN_CAP, but never lowers what you already have
		heat = maxf(heat, minf(heat + add, LEVEL_AT[UNSEEN_CAP + 1] - 0.01))
	heat = minf(heat, _cap_heat())
	crimes += 1
	last_known = pos
	unseen_t = 0.0
	crime.emit(kind, pos)
	_set_level(maxi(level, _level_for(heat)))
	return heat - before


## Firing: up to level 2 like any crime; past that it is the time spent firing in sight that counts, whatever the gun and
## whatever it hits, and it stops at level 3. Never lowers the heat.
func _gunfire(add: float, seen: bool) -> void:
	var gap := clampf(_t - _fire_at, 0.0, FIRE_GAP)
	_fire_at = _t
	if heat < LEVEL_AT[2]:
		heat = minf(heat + add, LEVEL_AT[2])
	elif seen and heat < LEVEL_AT[3]:
		heat = minf(heat + (LEVEL_AT[3] - LEVEL_AT[2]) / FIRE_TO_3 * gap, LEVEL_AT[3])


## A police unit can see the player at pos right now (police.gd calls this a few times a second).
func note_seen(pos: Vector3) -> void:
	_seen_at = _t
	if level > 0:
		last_known = pos
		unseen_t = 0.0
		engaged = true


func is_seen() -> bool:
	return _t - _seen_at < SEEN_HOLD


## Set a level directly (missions): heat goes to the middle of that level.
func set_level(n: int) -> void:
	n = clampi(n, 0, mini(max_level, 5))
	heat = 0.0 if n == 0 else (LEVEL_AT[n] + (LEVEL_AT[n + 1] if n < 5 else HEAT_MAX)) * 0.5
	unseen_t = 0.0
	_set_level(n)


func clear() -> void:
	heat = 0.0
	unseen_t = 0.0
	last_known = Vector3.INF
	engaged = false
	_bumps.clear()
	_set_level(0)


## Seconds out of sight before the heat drains at this level. Until a police unit has seen you since you became
## wanted (engaged), they are still on their way, so the wait is longer: ENGAGE_WAIT_MULT x + ENGAGE_WAIT_ADD.
func lose_after() -> float:
	var w: float = LOSE_AFTER[level]
	return w if engaged else w * ENGAGE_WAIT_MULT + ENGAGE_WAIT_ADD


## Seconds left before the heat starts to drain (0 when draining) - for the HUD and tests.
func lose_in() -> float:
	if level == 0 or is_seen():
		return lose_after()
	return maxf(lose_after() - unseen_t, 0.0)


## The whole rule, one step. _process calls it; tests call it directly.
func tick(dt: float) -> void:
	_t += dt
	if frozen or level == 0 and heat <= 0.0:
		return
	if is_seen():
		unseen_t = 0.0
		return
	unseen_t += dt
	if unseen_t > lose_after():
		heat = maxf(heat - DRAIN * dt, 0.0)
		var l := _level_for(heat)
		if l < level:
			_set_level(l)
			unseen_t = 0.0 if l > 0 else unseen_t   # each step down waits its own (shorter) time


func _process(dt: float) -> void:
	if game != null and game.get("playing") == false:
		return
	var dr = game.get("director") if game != null else null
	if dr != null and is_instance_valid(dr) and dr.get("active") == true:
		return                    # a scene: the chase waits, he is not forgotten meanwhile
	tick(dt)
	_hud_t -= dt
	if _hud_t <= 0.0:
		_hud_t = 0.125
		_update_hud()


func _cap_heat() -> float:
	return HEAT_MAX if max_level >= 5 else LEVEL_AT[max_level + 1] - 0.01


func _level_for(h: float) -> int:
	var l := 0
	for i in range(5, 0, -1):
		if h >= LEVEL_AT[i]:
			l = i
			break
	return mini(l, max_level)


func _set_level(n: int) -> void:
	if n == level:
		return
	var old := level
	level = n
	level_changed.emit(n, old)
	if n == 0:
		heat = 0.0
		engaged = false
		cleared.emit()
	_update_hud()


# ---------- HUD ----------

class Badges extends Control:
	var lit := 0
	var flash := false
	var on := false
	var dim := Color(0.08, 0.09, 0.11, 0.55)
	var rim := Color(0.85, 0.86, 0.88, 0.9)
	var glow := Color(0.98, 0.76, 0.18)
	var glow2 := Color(0.35, 0.62, 1.0)
	var _pts := PackedVector2Array()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(5 * 34, 40)
		# one badge: a shield with a flat top, a notch in the top edge and a point at the bottom (unit box)
		for p in [Vector2(0.0, 0.08), Vector2(0.36, 0.08), Vector2(0.5, 0.22), Vector2(0.64, 0.08), Vector2(1.0, 0.08),
				Vector2(1.0, 0.55), Vector2(0.5, 1.0), Vector2(0.0, 0.55)]:
			_pts.append(p)

	func _draw() -> void:
		var s := 28.0
		var tmp := PackedVector2Array()
		tmp.resize(_pts.size())
		for i in 5:
			var o := Vector2(size.x - (5 - i) * 34.0, 4.0)
			for k in _pts.size():
				tmp[k] = o + _pts[k] * s
			var filled := i < lit
			var col := dim
			if filled:
				col = glow2 if flash else glow
			draw_colored_polygon(tmp, col)
			for k in tmp.size():
				draw_line(tmp[k], tmp[(k + 1) % tmp.size()], rim if filled else Color(rim, 0.35), 2.0, true)


func _build_hud() -> void:
	if _layer != null:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 4
	add_child(_layer)
	var b := Badges.new()
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.offset_left = -5 * 34 - 24
	b.offset_right = -24
	b.offset_top = 314         # under the minimap and the money (mission_ui.gd), not on the map
	b.offset_bottom = 354
	b.visible = false
	_layer.add_child(b)
	_hud = b


func _update_hud() -> void:
	if _hud == null:
		return
	var b := _hud as Badges
	var hud_on := true
	if game != null and game.get("hud") != null:
		hud_on = (game.hud as CanvasItem).visible
	var show := hud_on and level > 0
	var fl := is_seen() and not b.flash
	if show != b.visible:
		b.visible = show
	if not show:
		return
	if b.lit != level or fl != b.flash or is_seen():
		b.lit = level
		b.flash = fl if is_seen() else false
		b.queue_redraw()
