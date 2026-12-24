extends Node3D
## Car weapons (2.1): a roof gun (levels 1 to 3), a rocket rack, a mine dropper and a ram plate, fitted to any car.
## One node of this script hangs under the car it arms: the player's Car, a rival's Car or a TrafficCar.
##
##   const CarWeapons = preload("res://scripts/car_weapons.gd")
##   var w := CarWeapons.attach(car)            # makes the node, or returns the one the car already has
##   w.fit_from(state)                          # a Dictionary (see below), kept live: ammo is written back to it
##   w.fire_allowed = func() -> bool: ...       # the game's veto: story missions, menus, on foot
##   w.target_provider = func() -> Array: ...   # cars that can be locked on to (traffic.cars); armed cars always can
##   w.set_input(aim_point, trigger)            # every frame, from the mouse and pad (car_weapon_aim.gd), an AI
##   w.fire_secondary()                         # driver, or another PC: this script never reads Input itself
##
## Inputs, decisions and looks are apart, for network play (2.2): set_input() and fire_secondary() are all a remote
## driver sends; everything that hurts a car goes through the one static function apply_hit(); the looks are
## scripts/car_weapon_fx.gd. On a PC that only shows someone else's shots set `authority = false`: the gun aims,
## flashes and draws tracers but hurts nothing. `damage_gate` can veto or forward any hit.
##
## Damage uses what the cars already have:
##   Car (car.gd):     adds to car.damage and sets car.wrecked at 100, so dents, smoke, fire, the HUD bar and mission
##                     "wrecked" checks all follow by themselves (scripts/damage_fx.gd).
##   TrafficCar:       has no damage of its own, so it is kept in metas on the car and shown with
##                     CarModel.set_damage(); at 100 the car stops for good, burns, and is taken away once it is out
##                     of the way. Going back to the traffic's pool makes it whole again.
##   police cars:      are TrafficCars; a wrecked one is reported through traffic.car_pooled, which is how police.gd
##                     already learns that a unit's car is lost, so it drops the unit and sends another later.
##   anything else:    may have take_weapon_hit(amount, pos, dir, attacker) -> bool (true: that destroyed it).
##   people:           as the weapons on foot (scripts/weapons.gd): the gun's shots look for the same layers and hand
##                     a person to its _apply_hit() (take_hit, the blood setting, "kill" to the wanted level). Passers-by
##                     have no body to hit (scripts/pedestrians.gd keeps them as numbers), so they are looked for along
##                     the shot and go down through pedestrians.knock(), its own ragdoll. Firing makes them run.
##                     All of it needs `game` (main.gd). apply_hit() itself is for cars only and turns people down.
##
## State Dictionary (part of the car's mods, JSON-safe): {"gun": 0..3, "ammo": n, "rocket": 0..1, "rockets": n,
## "mine": 0..1, "mines": n, "ram": 0..1, "sel": "rocket"|"mine"}. The numbers are in data/car_weapons.json.
## Its "offered" list says which parts the game has: now ["gun"], so the state is {"gun": n, "ammo": n} and rockets,
## mines and the ram plate cannot be fitted, bought, fired, shown or saved. The code for them is all still here.
## A car left in the street keeps its gun to look at: attach() works on its shell (a StaticBody3D), which never fires.
##
## Cost: with nothing fitted there is no physics tick and no pool. Armed: some arithmetic a tick, one ray a shot,
## one ray ten times a second while the rocket rack looks for a lock. Rockets, mines and effects are pooled.
## Integration steps: docs/INTEGRATE_2_1.md, "Chain: car weapons". Test: tools/car_weapons_test.gd

const Layers = preload("res://scripts/layers.gd")
## This script, for the inner classes: they cannot call the outer class's static functions by bare name.
const Core = preload("res://scripts/car_weapons.gd")
const WeaponFx = preload("res://scripts/car_weapon_fx.gd")

const DATA_PATH := "res://data/car_weapons.json"
const PARTS := ["gun", "rocket", "mine", "ram"]
const GUN_MAX := 3
## What shots and aim rays stop at: what weapons.gd's SHOT_RAY_MASK has.
const HIT_MASK := Layers.SHOT_MASK | Layers.PEOPLE
const NOT_CARS := Layers.PEOPLE | Layers.RAGDOLLS | Layers.SHOTS
const LOCK_EVERY := 0.1            # s between looks for a rocket target
const PUBLIC_GAP := 2.0            # s between fired_in_public signals of one kind
const REAR_OUT := 1.1              # m behind the bumper that a mine lands
const RAM_HOLD := 0.2              # s after a frontal knock that the ram plate soaks up the car's own damage
const CLEAR_AFTER := 45.0          # s a wrecked traffic car stands before it may be taken away
const CLEAR_DIST := 90.0           # m from the camera before it goes
const COAST_DEC := 9.0             # m/s2: how a car wrecked on the move rolls to a stand
const SCARE_EVERY := 1.0           # s between frights given to passers-by while the gun fires
const PERSON_R := 0.3              # m: how near a passer-by's middle line a shot counts
const PERSON_H := 1.75
const WALKER_DOWN := 5             # pedestrians.gd S_DOWN

## What apply_hit() did.
const NONE := 0
const HIT := 1
const WRECKED := 2

signal fired(kind: String, from: Vector3, to: Vector3)       ## "gun" (to: where it ended), "rocket", "mine"
signal overheated(on: bool)                                  ## locked out / firing again
signal empty(kind: String)                                   ## the last round has gone, or an empty click
signal reloaded(kind: String, count: int)                    ## rounds were added (pick-up, lock-up); count now held
signal rocket_locked(target: Node3D)                         ## null: the lock was lost
signal secondary_changed(kind: String)
signal hit_confirm(target: Node3D, amount: float, point: Vector3, kind: String)   ## one of ours landed
signal wreck(target: Node3D, kind: String)                   ## ... and that finished it
signal took_hit(amount: float, point: Vector3, attacker: Node, kind: String)      ## we were hit
signal exploded(point: Vector3, kind: String)                ## one of our rockets or mines went off
## For the wanted level, only while public_place: kind is a Wanted.HEAT key ("shots", "hit_car", "hit_police").
signal fired_in_public(kind: String, pos: Vector3)

static var _data := {}
static var _scenes := {}           # model path -> PackedScene or null
static var _armed: Array = []      # every CarWeapons node in the tree
static var _fx: Node3D = null
static var _ord: Node3D = null
## Optional, for network play: called with (target, amount, point, dir, attacker, kind) before a hit counts.
## Return false to stop it here (a client sends it to the host instead).
static var damage_gate := Callable()

var car: Node3D = null
var gun := 0
var ammo := 0
var rocket := 0
var rockets := 0
var mine := 0
var mines := 0
var ram := 0
var selected := ""                 # "rocket", "mine" or "" (none fitted)
var heat := 0.0                    # 0..1
var is_overheated := false
var yaw := 0.0                     # turret, radians from the car's nose, + to the car's left
var pitch := 0.0
var aim_error := 0.0               # radians between the barrel and the aim point (for the crosshair)
var lock_target: Node3D = null     # what a rocket would follow if fired now
var lock_fraction := 0.0           # 0..1 while a lock builds

## Inputs.
var aim_point := Vector3.ZERO
var trigger := false

## main.gd: its weapons, pedestrians, wanted and player are what a shot at a person goes through. null: people are
## still in the way of a shot, and nothing happens to them.
var game: Node = null
var enabled := true
var authority := true              # false: a copy of another PC's car; shows shots, hurts nothing
var public_place := true           # false in an arena: nobody calls the police
var infinite_ammo := false
var fire_allowed := Callable()
var target_provider := Callable()
var shots := 0                     # rounds fired (tests, statistics)
var hits := 0
var people_hit := 0

var _live := {}                    # the Dictionary fit_from() was given
var _spec := {}                    # data().gun[gun]
var _style := ""
var _mount: Node3D = null          # on the roof; the model is under it
var _pivot := Vector3(0.0, 0.28, 0.0)   # the barrel's hinge, in the mount's space
var _yaw_n: Node3D = null
var _pitch_n: Node3D = null
var _yaw_rest := Basis()
var _pitch_rest := Basis()
var _pitch_sign := -1.0
var _muzzle: Node3D = null
var _ram_n: Node3D = null
var _dir := Vector3.FORWARD
var _aimed := false                # an aim point has been set
var _cool := 0.0
var _since_shot := 99.0
var _sec_cool := 0.0
var _dry := false                  # the empty click has been sounded for this pull of the trigger
var _lock_t := 0.0
var _seek: Node3D = null
var _locked := false
var _q: PhysicsRayQueryParameters3D = null
var _rng := RandomNumberGenerator.new()
var _scare_at := -99.0
var _public_at := {"shots": -99.0, "hit_car": -99.0, "hit_police": -99.0}
var _clock := 0.0
var _v_prev := Vector3.ZERO
var _ram_t := 0.0
var _dmg_seen := 0.0               # the car's damage at the last tick, or after the last hit it took
var _ram_last: Object = null
var _ram_last_t := -99.0


# ---------- getting one ----------

## The weapons node of a car, made if it has none.
static func attach(to: Node3D) -> Node3D:
	var have := of(to)
	if have != null:
		return have
	var w: Node3D = (load("res://scripts/car_weapons.gd") as GDScript).new()
	w.name = "CarWeapons"
	w.set("car", to)
	to.set_meta(&"car_weapons", w)
	to.add_child(w)
	return w


## The weapons node of a car, or null.
static func of(c: Object) -> Node3D:
	if c == null or not is_instance_valid(c) or not c.has_meta(&"car_weapons"):
		return null
	var w: Variant = c.get_meta(&"car_weapons")
	return w as Node3D if is_instance_valid(w) else null


func _init() -> void:
	_rng.randomize()
	set_physics_process(false)


## The engine switches _physics_process on by itself when a node is ready.
func _ready() -> void:
	set_physics_process(is_armed() and _runs())
	if is_physics_processing():
		_wake_pools()


func _enter_tree() -> void:
	if car == null:
		car = get_parent() as Node3D
	if car != null:
		car.set_meta(&"car_weapons", self)
	_armed.append(self)


func _exit_tree() -> void:
	_armed.erase(self)
	trigger = false


## The same shots from the same seed, so two PCs can draw the same spread.
func set_seed(s: int) -> void:
	_rng.seed = s


# ---------- the numbers ----------

static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(DATA_PATH, FileAccess.READ)
		var d: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		if d is Dictionary:
			_data = d
		else:
			push_error("car_weapons: cannot read " + DATA_PATH)
			_data = {"gun": [{}], "rocket": {}, "mine": {}, "ram": {}}
	return _data


static func _row(part: String, level: int) -> Dictionary:
	var d: Variant = data().get(part, {})
	if d is Array:
		return d[clampi(level, 0, (d as Array).size() - 1)]
	return d if level > 0 else {}


## Is this part in the game for now? (data/car_weapons.json "offered")
static func offered(part: String) -> bool:
	return part in (data().get("offered", PARTS) as Array)


static func max_level(part: String) -> int:
	if not offered(part):
		return 0
	return GUN_MAX if part == "gun" else 1


## Can this style carry the gun? Not the bus: nobody can drive one.
static func can_mount(style: String) -> bool:
	return CarModel.STYLES.has(style)


## The whole price of a level (0 for none); the lock-up charges the difference, as for the other parts.
static func price(part: String, level: int) -> int:
	return int(_row(part, level).get("price", 0)) if level > 0 else 0


static func level_name(part: String, level: int) -> String:
	return str(_row(part, level).get("name", "None")) if level > 0 else "None"


static func _count_key(part: String) -> String:
	return {"gun": "ammo", "rocket": "rockets", "mine": "mines"}.get(part, "")


static func full_load(part: String, level: int) -> int:
	return int(_row(part, level).get("ammo", 0)) if level > 0 else 0


static func _int(d: Dictionary, k: String) -> int:
	var v: Variant = d.get(k, 0)
	return int(v) if (v is int or v is float) and is_finite(float(v)) else 0


# ---------- the state Dictionary (used by the lock-up without a car) ----------

## A clean copy of a saved state: known keys, whole numbers, in range.
static func sanitised(d: Dictionary) -> Dictionary:
	var out := {}
	for p in PARTS:
		if not offered(p):
			continue
		var lv := clampi(_int(d, p), 0, max_level(p))
		out[p] = lv
		var k := _count_key(p)
		if k != "":
			out[k] = clampi(_int(d, k), 0, full_load(p, lv))
	if not offered("rocket") and not offered("mine"):
		return out
	var sel := str(d.get("sel", ""))
	if (sel != "rocket" and sel != "mine") or int(out.get(sel, 0)) == 0:
		sel = "rocket" if int(out.get("rocket", 0)) > 0 else ("mine" if int(out.get("mine", 0)) > 0 else "")
	out["sel"] = sel
	return out


static func is_stock_state(d: Dictionary) -> bool:
	for p in PARTS:
		if level_in(d, p) > 0:
			return false
	return true


static func level_in(d: Dictionary, part: String) -> int:
	return clampi(_int(d, part), 0, max_level(part))


## Fit a level of a part in a state Dictionary. A new or bigger part comes full.
static func set_level_in(d: Dictionary, part: String, level: int) -> void:
	if not offered(part):
		return
	level = clampi(level, 0, max_level(part))
	d[part] = level
	var k := _count_key(part)
	if k != "":
		d[k] = full_load(part, level)
	d.merge(sanitised(d), true)


## What filling every rack costs, in pounds, and doing it.
static func refill_cost(d: Dictionary) -> int:
	var each: Dictionary = data().get("ammo_price", {})
	var sum := 0.0
	for p in ["gun", "rocket", "mine"]:
		sum += float(each.get(p, 0.0)) * float(maxi(0, full_load(p, level_in(d, p)) - _int(d, _count_key(p))))
	return ceili(sum - 0.0001)


static func refill_in(d: Dictionary) -> void:
	for p in ["gun", "rocket", "mine"]:
		if offered(p):
			d[_count_key(p)] = full_load(p, level_in(d, p))


# ---------- fitting ----------

## Fit what a state Dictionary says ({}: nothing). The Dictionary is kept: ammunition is written back to it as it
## goes, the way the nitrous bottle is, so saving it saves the rounds left.
func fit_from(d: Dictionary) -> void:
	var s := sanitised(d)
	if car != null and not can_mount(_style_of(car)):
		s = {}
	gun = s.get("gun", 0)
	ammo = s.get("ammo", 0)
	rocket = s.get("rocket", 0)
	rockets = s.get("rockets", 0)
	mine = s.get("mine", 0)
	mines = s.get("mines", 0)
	ram = s.get("ram", 0)
	selected = s.get("sel", "")
	_live = d
	# an empty state stays empty: a car whose guns are off must still count as standard (VehicleModState.is_stock)
	if is_armed():
		for k in ["gun", "ammo", "rocket", "rockets", "mine", "mines", "ram", "sel"]:
			if s.has(k):
				d[k] = s[k]
			else:
				d.erase(k)
	_refit()


func to_dict() -> Dictionary:
	return sanitised({"gun": gun, "ammo": ammo, "rocket": rocket, "rockets": rockets, "mine": mine, "mines": mines, "ram": ram, "sel": selected})


## Fit one part on this car (a new part comes full).
func fit(part: String, level: int) -> void:
	set_level_in(_live, part, level)
	fit_from(_live)


## Take everything off. The Dictionary this was fitted from is let go, not emptied: it may belong to another car.
func strip() -> void:
	fit_from({})


func is_armed() -> bool:
	return gun > 0 or rocket > 0 or mine > 0 or ram > 0


func count(kind: String) -> int:
	match kind:
		"gun": return ammo
		"rocket": return rockets
		"mine": return mines
	return 0


func capacity(kind: String) -> int:
	return full_load(kind, {"gun": gun, "rocket": rocket, "mine": mine}.get(kind, 0))


## Rounds from a pick-up; returns how many went in (0: full, or no such part).
func add_ammo(kind: String, n: int) -> int:
	var had := count(kind)
	var now := clampi(had + maxi(n, 0), had, maxi(had, capacity(kind)))
	_set_count(kind, now)
	if now > had:
		reloaded.emit(kind, now)
	return now - had


## Every rack full and the gun cold.
func refill() -> void:
	for k in ["gun", "rocket", "mine"]:
		add_ammo(k, 100000)
	cool_down()


func cool_down() -> void:
	heat = 0.0
	_since_shot = 99.0
	if is_overheated:
		is_overheated = false
		overheated.emit(false)


func _set_count(kind: String, n: int) -> void:
	match kind:
		"gun":
			ammo = n
			_live["ammo"] = n
		"rocket":
			rockets = n
			_live["rockets"] = n
		"mine":
			mines = n
			_live["mines"] = n


func _take_round(kind: String) -> void:
	if infinite_ammo:
		return
	var n := count(kind) - 1
	_set_count(kind, n)
	if n <= 0:
		empty.emit(kind)


func next_secondary() -> void:
	var to := selected
	if selected == "rocket" and mine > 0:
		to = "mine"
	elif selected == "mine" and rocket > 0:
		to = "rocket"
	if to != selected:
		selected = to
		_live["sel"] = to
		_drop_lock()
		secondary_changed.emit(to)


func _refit() -> void:
	_spec = _row("gun", gun)
	_style = _style_of(car)
	trigger = false
	_cool = 0.0
	_sec_cool = 0.0
	_ram_t = 0.0
	yaw = 0.0
	pitch = 0.0
	aim_error = 0.0
	_aimed = false
	cool_down()
	_drop_lock()
	if _mount != null:
		_mount.free()
		_mount = null
	if _ram_n != null:
		_ram_n.free()
		_ram_n = null
	_yaw_n = null
	_pitch_n = null
	_muzzle = null
	var on := is_armed()
	set_physics_process(on and _runs())
	if not on or car == null:
		return
	_mount = Node3D.new()
	_mount.name = "Roof"
	_mount.position = roof_point(_style, _blender_body(car))
	add_child(_mount)
	if gun > 0:
		_build_gun()
	if rocket > 0:
		var rack := _model("res://assets/models/rg_launcher.glb")
		if rack == null:
			rack = _box_mesh(Vector3(0.2, 0.18, 0.6), Color(0.2, 0.22, 0.2))
			rack.position.y = 0.13
		rack.position.x = -0.36
		_mount.add_child(rack)
	if ram > 0:
		_build_ram()
	if car is RigidBody3D and ram > 0:
		var rb := car as RigidBody3D
		rb.contact_monitor = true
		rb.max_contacts_reported = maxi(rb.max_contacts_reported, 4)
		if not rb.body_entered.is_connected(_on_contact):
			rb.body_entered.connect(_on_contact)
		_v_prev = rb.linear_velocity
		_dmg_seen = damage_of(car)
	if is_inside_tree() and _runs():
		_wake_pools()


## A shell (a car left standing in the street) only shows its gun.
func _runs() -> bool:
	return car != null and not car is StaticBody3D


## The shared pools are made when a weapon is fitted, not at the first shot.
func _wake_pools() -> void:
	effects(self)
	if rocket > 0 or mine > 0:
		ordnance(self)


static func _style_of(c: Object) -> String:
	var s: Variant = c.get("style") if c != null else null
	if s == null and c != null and c.has_meta("style"):
		s = c.get_meta("style")             # a shell (car_entry.gd)
	return s if s is String else "hatch"


## The bodies made in Blender (assets/models/car_*.glb) have a node called Body; car_model.gd's own have none.
static func _blender_body(c: Node) -> bool:
	return c != null and c.find_child("Body", true, false) != null


## Where a gun stands on a style's roof, in the car's own space (+Z the nose). Measured on both kinds of body and
## kept in data/car_weapons.json "roof": [z, y on car_model.gd's body, y on the Blender body], the four rubber feet
## a few mm into the paint at the lowest and nothing else touching (tools/car_weapons_test.gd measures it again).
## A style that is not there yet: the middle of the roof panel, on the highest thing under the base.
static func roof_point(style: String, blender := false) -> Vector3:
	var row: Variant = (data().get("roof", {}) as Dictionary).get(style)
	if row is Array:
		return Vector3(0.0, float(row[2 if blender else 1]), float(row[0]))
	var st := CarModel.spec(style)
	var r: Array = st.roof
	var z := (float(r[r.size() - 1][0]) + float(r[r.size() - 2][0])) * 0.5
	var y := 0.0
	for off in [-0.2, 0.0, 0.2]:
		y = maxf(y, maxf(_top_at(r, z + off), _top_at(st.shell, z + off)))
	return Vector3(0.0, y - 0.01, z)


## The highest point of a side profile [[z, y], ...] at z (0 if it does not reach there).
static func _top_at(pts: Array, z: float) -> float:
	var hi := 0.0
	for i in pts.size():
		var a: Array = pts[i]
		var b: Array = pts[(i + 1) % pts.size()]
		var az := float(a[0])
		var bz := float(b[0])
		if (az - z) * (bz - z) > 0.0:
			continue
		if absf(bz - az) < 0.0001:
			hi = maxf(hi, maxf(float(a[1]), float(b[1])))
		else:
			hi = maxf(hi, lerpf(float(a[1]), float(b[1]), (z - az) / (bz - az)))
	return hi


static func _model(path: String) -> Node3D:
	if path == "":
		return null
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	var ps: Variant = _scenes[path]
	return (ps as PackedScene).instantiate() as Node3D if ps is PackedScene else null


## The Blender gun (nodes Base, Yaw, Pitch and a marker Muzzle, barrel along either +Z or -Z), or boxes until it is there.
func _build_gun() -> void:
	var m := _model(str(_spec.get("model", "")))
	if m != null:
		_yaw_n = m.find_child("Yaw", true, false) as Node3D
		_pitch_n = m.find_child("Pitch", true, false) as Node3D
		_muzzle = m.find_child("Muzzle", true, false) as Node3D
		if _yaw_n == null or _pitch_n == null or _muzzle == null:
			push_warning("car_weapons: %s lacks Yaw, Pitch or Muzzle; using the box gun" % _spec.model)
			m.free()
			m = null
	if m == null:
		m = _box_gun(int(_spec.get("barrels", 1)))
	_mount.add_child(m)
	# a flat export (three nodes side by side) still has to turn as one
	if not _yaw_n.is_ancestor_of(_pitch_n):
		_pitch_n.reparent(_yaw_n, true)
	if not _pitch_n.is_ancestor_of(_muzzle):
		_muzzle.reparent(_pitch_n, true)
	var hinge := _local_to(_mount, _pitch_n)
	if (_local_to(_mount, _muzzle).origin - hinge.origin).z < 0.0:
		m.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * m.transform
		hinge = _local_to(_mount, _pitch_n)
		_pitch_sign = 1.0
	else:
		_pitch_sign = -1.0
	_pivot = hinge.origin
	_yaw_rest = _yaw_n.basis
	_pitch_rest = _pitch_n.basis


static func _local_to(top: Node3D, n: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p != null and p != top:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


static func _box_mesh(size: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = 0.6
	m.roughness = 0.45
	b.material = m
	mi.mesh = b
	return mi


func _box_gun(barrels: int) -> Node3D:
	var root := Node3D.new()
	var dark := Color(0.13, 0.14, 0.15)
	var base := _box_mesh(Vector3(0.42, 0.08, 0.42), Color(0.25, 0.26, 0.27))
	base.name = "Base"
	base.position.y = 0.04
	root.add_child(base)
	_yaw_n = Node3D.new()
	_yaw_n.name = "Yaw"
	_yaw_n.position.y = 0.08
	root.add_child(_yaw_n)
	var post := _box_mesh(Vector3(0.24, 0.16, 0.24), Color(0.3, 0.31, 0.3))
	post.position.y = 0.08
	_yaw_n.add_child(post)
	_pitch_n = Node3D.new()
	_pitch_n.name = "Pitch"
	_pitch_n.position.y = 0.2
	_yaw_n.add_child(_pitch_n)
	var body := _box_mesh(Vector3(0.2, 0.16, 0.46), dark)
	_pitch_n.add_child(body)
	for i in barrels:
		var b := _box_mesh(Vector3(0.045, 0.045, 0.7), dark)
		b.position = Vector3((float(i) - float(barrels - 1) * 0.5) * 0.075, 0.0, 0.5)
		_pitch_n.add_child(b)
	_muzzle = Marker3D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position.z = 0.88
	_pitch_n.add_child(_muzzle)
	return root


func _build_ram() -> void:
	var st := CarModel.spec(_style)
	_ram_n = _model(str(_row("ram", 1).get("model", "")))
	if _ram_n == null:
		_ram_n = Node3D.new()
		var plate := _box_mesh(Vector3(float(st.hw) * 1.9, 0.34, 0.09), Color(0.3, 0.3, 0.32))
		plate.rotation.x = 0.3
		_ram_n.add_child(plate)
	else:
		_ram_n.scale.x = float(st.hw) / 0.9
	_ram_n.name = "Ram"
	var nose := 0.0
	for p in st.shell:
		nose = maxf(nose, float(p[0]))
	_ram_n.position = Vector3(0.0, 0.48, nose + 0.06)
	add_child(_ram_n)


# ---------- inputs ----------

## Where to point the gun (world) and whether the trigger is held. Safe to call every frame from anywhere.
func set_input(point: Vector3, hold: bool) -> void:
	if point.is_finite():
		aim_point = point
		_aimed = true
	trigger = hold


## May this car use its weapons now?
func can_fire() -> bool:
	if not enabled or not _runs() or not is_armed() or is_wrecked(car):
		return false
	if car is RigidBody3D and (car as RigidBody3D).freeze:
		return false
	if car.get("driver_present") == false:
		return false
	return not fire_allowed.is_valid() or bool(fire_allowed.call())


## Fire the chosen secondary weapon. "" when it went, else why not.
func fire_secondary() -> String:
	if not can_fire():
		return "Not here"
	if selected == "":
		return "Nothing fitted"
	if _sec_cool > 0.0:
		return "Not ready"
	if count(selected) <= 0 and not infinite_ammo:
		empty.emit(selected)
		return "Empty"
	var o := ordnance(self)
	if o == null or not o.is_inside_tree():
		return "Not ready"
	var row := _row(selected, 1)
	var from: Vector3
	var to: Vector3
	if selected == "rocket":
		var dir := aim_dir()
		from = global_transform * (roof_point(_style) + Vector3(-0.36, 0.2, 0.0)) + dir * 0.6
		to = from + dir * 40.0
		if not o.call("launch", self, from, dir, lock_target if is_target(lock_target) else null):
			return "Not ready"
	else:
		var half := float(CarModel.spec(_style).get("len", 4.2)) * 0.5
		from = global_transform * Vector3(0.0, 0.5, -half - REAR_OUT)
		to = from
		if not o.call("drop", self, from):
			return "Not ready"
	_sec_cool = float(row.get("cooldown", 1.0))
	fired.emit(selected, from, to)
	_public("shots", from)
	_take_round(selected)
	return ""


## The way the gun points now (the car's nose with no gun fitted), world space.
func aim_dir() -> Vector3:
	var b := global_transform.basis
	if gun <= 0:
		return b.z.normalized()
	return (b * Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))).normalized()


## The gun barrel's hinge (shots are traced from here, so a wall against the car is not shot through).
func pivot_point() -> Vector3:
	return _mount.global_transform * _pivot if _mount != null else global_position


func muzzle_point() -> Vector3:
	return _muzzle.global_position if _muzzle != null else pivot_point() + aim_dir() * 0.8


# ---------- every tick, while something is fitted ----------

func _physics_process(dt: float) -> void:
	if car == null or not is_armed():
		set_physics_process(false)
		return
	if _style != _style_of(car):
		strip()        # it has become another car (car.set_style): weapons belong to the car they were fitted to
		return
	_clock += dt
	if ram > 0:
		_step_ram(dt)
	_since_shot += dt
	_cool = maxf(_cool - dt, -dt)
	_sec_cool = maxf(_sec_cool - dt, 0.0)
	if gun > 0:
		if heat > 0.0 and _since_shot > float(_spec.cool_wait):
			heat = maxf(0.0, heat - float(_spec.cool) * dt)
		if is_overheated and heat <= float(_spec.reopen):
			is_overheated = false
			overheated.emit(false)
		_turn(dt)
		if trigger:
			_pull()
		else:
			_dry = false
	if rocket > 0:
		_lock_t -= dt
		if _lock_t <= 0.0:
			_lock_t += LOCK_EVERY
			_look_for_lock()


## Swing the turret towards the aim point, no faster than its motors allow.
func _turn(dt: float) -> void:
	var want_yaw := 0.0
	var want_pitch := 0.0
	if _aimed:
		var l := _mount.global_transform.affine_inverse() * aim_point - _pivot
		if l.length_squared() < 0.25:
			return
		want_yaw = atan2(l.x, l.z)
		want_pitch = atan2(l.y, Vector2(l.x, l.z).length())
	var lim := clampf(want_pitch, deg_to_rad(float(_data.pitch_min)), deg_to_rad(float(_data.pitch_max)))
	yaw = wrapf(rotate_toward(yaw, want_yaw, deg_to_rad(float(_spec.yaw_rate)) * dt), -PI, PI)
	pitch = move_toward(pitch, lim, deg_to_rad(float(_spec.pitch_rate)) * dt)
	aim_error = Vector2(angle_difference(yaw, want_yaw) * cos(want_pitch), want_pitch - pitch).length()
	_yaw_n.basis = _yaw_rest * Basis(Vector3.UP, yaw)
	_pitch_n.basis = _pitch_rest * Basis(Vector3.RIGHT, _pitch_sign * pitch)


func _pull() -> void:
	if is_overheated or _cool > 0.0 or not can_fire():
		return
	if ammo <= 0 and not infinite_ammo:
		if not _dry:
			_dry = true
			empty.emit("gun")
		return
	_cool += 1.0 / float(_spec.rate)
	_since_shot = 0.0
	_shoot()
	_take_round("gun")
	heat = minf(1.0, heat + float(_spec.heat))
	if heat >= 1.0:
		is_overheated = true
		overheated.emit(true)


func _shoot() -> void:
	var from := pivot_point()
	var dir := _spread(aim_dir(), deg_to_rad(float(_spec.spread) + float(_spec.spread_hot) * heat))
	var reach := float(_spec.range)
	var end := from + dir * reach
	var r := ray(from, end)
	shots += 1
	var fx := effects(self)
	var show := fx != null and fx.is_inside_tree()
	if not r.is_empty():
		end = r.position
	var who := _walker_on(from, end)
	if who[0] >= 0:
		end = who[1]
		if authority:
			_hit_walker(who[0], end, dir)
	elif not r.is_empty():
		var t := resolve(r.collider)
		if show and not _is_person(r.collider):
			fx.call("impact", end, r.normal, t != null)
		if t != null and authority:
			apply_hit(t, float(_spec.damage), end, dir, car, "gun")
		elif authority:
			_hit_other(r.collider, end, dir)
	var muz := muzzle_point()
	if show:
		fx.call("muzzle", muz, dir, 0.8 + 0.15 * float(gun))
		fx.call("tracer", muz, end)
	fired.emit("gun", muz, end)
	_public("shots", muz)
	if public_place and authority and _clock - _scare_at >= SCARE_EVERY:
		_scare_at = _clock
		var peds := _of_game("pedestrians")
		if peds != null and peds.has_method("scare"):
			peds.call("scare", muz, float(_data.get("scare_radius", 40.0)))


# ---------- people: scripts/weapons.gd and scripts/pedestrians.gd do the work ----------

func _of_game(what: String) -> Node:
	var n: Variant = game.get(what) if is_instance_valid(game) else null
	return n as Node if is_instance_valid(n) else null


## Something that is not a car: weapons.gd deals with it as it does with a shot fired on foot (nothing for walls).
func _hit_other(what: Object, at: Vector3, dir: Vector3) -> void:
	var wp := _of_game("weapons")
	if wp == null or not wp.has_method("_apply_hit"):
		return
	var dmg := float(_data.get("person_damage", 24.0))
	var by := _of_game("player")
	var got: Variant = wp.call("_apply_hit", what, at, dir, dmg, by if by != null else car, public_place)
	if got is Node3D:
		people_hit += 1
		hit_confirm.emit(got, dmg, at, "person")


## The nearest passer-by on the way from a to b: [index or -1, where].
func _walker_on(a: Vector3, b: Vector3) -> Array:
	var none := [-1, b]
	var peds := _of_game("pedestrians")
	if peds == null or not peds.has_method("walker_position") or not peds.has_method("knock"):
		return none
	var states: Variant = peds.get("_state")
	var best := a.distance_to(b)
	for i in int(peds.get("MAX_WALKERS")):
		var p: Vector3 = peds.call("walker_position", i)
		if not p.is_finite() or (states != null and int(states[i]) == WALKER_DOWN):
			continue
		var near := Geometry3D.get_closest_points_between_segments(a, b, p + Vector3.UP * PERSON_R, p + Vector3.UP * (PERSON_H - PERSON_R))
		if near[0].distance_squared_to(near[1]) > PERSON_R * PERSON_R:
			continue
		var d := a.distance_to(near[0])
		if d < best:
			best = d
			none = [i, near[0]]
	return none


## A passer-by goes down as from a knock (they mostly get up again), with what weapons.gd does for a person it downs.
func _hit_walker(i: int, at: Vector3, dir: Vector3) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	if not bool(_of_game("pedestrians").call("knock", i, flat * 3.5 + Vector3.UP, at, false)):
		return
	people_hit += 1
	var wp := _of_game("weapons")
	if wp != null and wp.has_method("add_blood"):
		wp.call("add_blood", at)             # does nothing with the blood setting off
	var wt := _of_game("wanted")
	if wt != null and public_place:
		wt.call("report", "kill", at)
	hit_confirm.emit(null, float(_data.get("person_damage", 24.0)), at, "person")


## Where a shot fired now, with no spread, would end.
func impact_point() -> Vector3:
	var from := pivot_point()
	var end := from + aim_dir() * float(_spec.get("range", 120.0))
	var r := ray(from, end)
	return end if r.is_empty() else r.position


func _spread(dir: Vector3, cone: float) -> Vector3:
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	var up := side.cross(dir)
	var a := _rng.randf() * TAU
	var k := sqrt(_rng.randf()) * tan(cone)
	return (dir + (side * cos(a) + up * sin(a)) * k).normalized()


## What a shot from this car would meet between two points ({}: nothing); not the car itself or its driver. Under a
## bridge or in a cutting the car ignores the ground mesh (main.gd takes TERRAIN off its mask) and so does this.
func ray(from: Vector3, to: Vector3) -> Dictionary:
	var w := get_world_3d() if is_inside_tree() else null
	if w == null:
		return {}
	if _q == null:
		_q = PhysicsRayQueryParameters3D.new()
		_q.collide_with_areas = false
		if car is CollisionObject3D:
			var not_us: Array[RID] = [(car as CollisionObject3D).get_rid()]
			var me := _of_game("player")
			if me is CollisionObject3D:
				not_us.append((me as CollisionObject3D).get_rid())
			_q.exclude = not_us
	_q.collision_mask = hit_mask()
	_q.from = from
	_q.to = to
	return w.direct_space_state.intersect_ray(_q)


func hit_mask() -> int:
	if car is RigidBody3D and ((car as RigidBody3D).collision_mask & Layers.CAR_MASK_BELOW) == Layers.CAR_MASK_BELOW \
			and ((car as RigidBody3D).collision_mask & Layers.TERRAIN) == 0:
		return HIT_MASK & ~Layers.TERRAIN
	return HIT_MASK


func _public(kind: String, pos: Vector3) -> void:
	if not public_place or _clock - float(_public_at[kind]) < PUBLIC_GAP:
		return
	_public_at[kind] = _clock
	fired_in_public.emit(kind, pos)


# ---------- rocket lock ----------

func _drop_lock() -> void:
	lock_fraction = 0.0
	_seek = null
	lock_target = null
	if _locked:            # a flag, not the target: that may have been freed
		_locked = false
		rocket_locked.emit(null)


func _look_for_lock() -> void:
	var row := _row("rocket", 1)
	if selected != "rocket" or (rockets <= 0 and not infinite_ammo) or not can_fire():
		_drop_lock()
		return
	var from := pivot_point()
	var t := best_target(from, aim_dir(), deg_to_rad(float(row.lock_cone)), float(row.lock_range))
	if t != null and not _clear_to(from, t):
		t = null
	if t == null:
		_drop_lock()
		return
	if t != _seek:
		# the lock starts again on another car; it is lost at once when the old one leaves the cone
		_drop_lock()
		_seek = t
		return
	lock_fraction = minf(1.0, lock_fraction + LOCK_EVERY / float(row.lock_time))
	if lock_fraction >= 1.0 and not _locked:
		lock_target = t
		_locked = true
		rocket_locked.emit(t)


func _clear_to(from: Vector3, t: Node3D) -> bool:
	var r := ray(from, target_point(t))
	return r.is_empty() or resolve(r.collider) != null


## The car nearest the middle of a cone (half-angle, radians), out of every armed car and the target provider's.
func best_target(from: Vector3, dir: Vector3, cone: float, reach: float) -> Node3D:
	var best: Node3D = null
	var best_cos := cos(cone)
	for w in _armed:
		var c: Node3D = w.car
		var k := _in_cone(c, from, dir, reach)
		if k > best_cos:
			best_cos = k
			best = c
	if target_provider.is_valid():
		var list: Variant = target_provider.call()
		if list is Array:
			for c in list:
				if not is_instance_valid(c) or not c is Node3D:
					continue
				var k := _in_cone(c, from, dir, reach)
				if k > best_cos:
					best_cos = k
					best = c
	return best


func _in_cone(c: Node3D, from: Vector3, dir: Vector3, reach: float) -> float:
	if c == car or c is StaticBody3D or not is_target(c):
		return -1.0
	var to := target_point(c) - from
	var d := to.length()
	if d > reach or d < 1.0:
		return -1.0
	return dir.dot(to) / d


# ---------- ram plate ----------

## Straight after a physics step in which the player's or a rival's car touched something. The velocities are
## already the ones after the knock, so the closing speed is worked back from what this car lost.
func _on_contact(other: Node) -> void:
	if ram <= 0 or car == null or not enabled or is_wrecked(car):
		return
	var rb := car as RigidBody3D
	if rb.freeze:
		return
	var row := _row("ram", 1)
	var f := rb.global_transform.basis.z
	var lost := _v_prev - rb.linear_velocity
	var t := resolve(other)
	if t == null:
		# a wall: frontal when what was lost was forward speed
		if other is Node and not _is_person(other) and lost.length() > 1.5 and lost.dot(f) > 0.75 * lost.length():
			_soak()
		return
	var off := t.global_position - car.global_position
	off.y = 0.0
	if off.length() < 0.1:
		return
	var n := off.normalized()
	if n.dot(f) < 0.62:
		return          # it hit us, or a side swipe
	var ov := velocity_of(t)
	if t is RigidBody3D and not (t as RigidBody3D).freeze:
		ov -= lost * rb.mass / maxf((t as RigidBody3D).mass, 1.0)
	var closing := (_v_prev - ov).dot(n)
	if closing < float(row.min_speed):
		return
	_soak()
	if _ram_last == t and _clock - _ram_last_t < 0.6:
		return
	_ram_last = t
	_ram_last_t = _clock
	if authority:
		var amount := (closing - float(row.min_speed)) * float(row.per_ms) * float(row.deal)
		var half := float(CarModel.spec(_style).get("len", 4.2)) * 0.5
		apply_hit(t, amount, car.global_position + f * half + Vector3.UP * 0.6, f, car, "ram")


## The plate takes the knock: for RAM_HOLD s, of what the car's own crash check (car.gd _track_damage) adds, only
## the share the plate lets through is kept.
func _soak() -> void:
	_ram_t = RAM_HOLD


## Runs straight after the car's own tick (a child ticks after its parent), so a knock is put right before
## anything else can read it: even one that would have wrecked the car.
func _step_ram(dt: float) -> void:
	_v_prev = velocity_of(car)
	if not (car is Car):
		return
	var c := car as Car
	if _ram_t > 0.0:
		_ram_t -= dt
		if c.damage > _dmg_seen:
			c.damage = _dmg_seen + (c.damage - _dmg_seen) * float(_row("ram", 1).take)
			if c.damage < 100.0 and c.global_transform.basis.y.y > 0.3:
				c.wrecked = false
	_dmg_seen = c.damage

# ---------- damage: the one way in ----------

## The car (or thing with take_weapon_hit) that a collider belongs to; null for the world, and always for people.
static func resolve(o: Variant) -> Node3D:
	if not is_instance_valid(o) or not o is Node:
		return null
	var n := o as Node
	for i in 4:
		if n == null or _is_person(n):
			return null
		if n is Car or n is TrafficCar or n.has_method(&"take_weapon_hit"):
			return n as Node3D
		n = n.get_parent()
	return null


static func _is_person(n: Node) -> bool:
	if n is CharacterBody3D or n.is_in_group(&"people"):
		return true
	return n is CollisionObject3D and ((n as CollisionObject3D).collision_layer & NOT_CARS) != 0


## Every hit on a car, from any weapon, on any PC, comes through here. Returns NONE, HIT or WRECKED (this hit
## finished it). amount is in car damage points for a standard car (100 wrecks it). kind: "gun", "rocket",
## "mine", "ram", or anything a game mode wants to call it. attacker is the car that did it (or null).
static func apply_hit(target: Object, amount: float, point: Vector3, dir: Vector3, attacker: Node = null, kind := "gun") -> int:
	var t := resolve(target)
	if t == null or not is_finite(amount) or amount <= 0.0 or is_wrecked(t):
		return NONE
	if t is RigidBody3D and (t as RigidBody3D).freeze:
		return NONE          # held still: a menu, a cut-scene, a countdown
	if not point.is_finite():
		point = t.global_position
	if damage_gate.is_valid() and not bool(damage_gate.call(t, amount, point, dir, attacker, kind)):
		return NONE
	var theirs := of(t)
	if theirs != null and int(theirs.ram) > 0 and kind != "mine" and dir.dot(t.global_transform.basis.z) < -0.7:
		amount *= float(_row("ram", 1).get("take_shots", 1.0))
	if not t.has_method(&"take_weapon_hit"):
		amount /= float((data().get("toughness", {}) as Dictionary).get(_style_of(t), 1.0))
	if attacker != null and attacker != t:
		t.set_meta(&"cw_by", attacker.get_instance_id())
		t.set_meta(&"cw_by_ms", Time.get_ticks_msec())
	var police := t.has_meta("police")
	var done := false
	if t is Car:
		var c := t as Car
		c.damage = minf(100.0, c.damage + amount)
		done = c.damage >= 100.0
		if done:
			c.wrecked = true
		if theirs != null:
			theirs._dmg_seen = c.damage
		if not c.has_node("Smoke"):          # damage_fx.gd follows this one and shows it by itself
			_show_damage(t, c._parts, c.damage, done)
	elif t is TrafficCar:
		var d := minf(100.0, float(t.get_meta(&"cw_damage", 0.0)) + amount)
		t.set_meta(&"cw_damage", d)
		done = d >= 100.0
		_watch_pool(t as TrafficCar)
		_show_damage(t, (t as TrafficCar).parts, d, done)
		if done:
			_wreck_traffic(t as TrafficCar)
	else:
		done = bool(t.call(&"take_weapon_hit", amount, point, dir, attacker))
	if theirs != null:
		theirs.took_hit.emit(amount, point, attacker, kind)
		if done:
			theirs.trigger = false
	var ours := of(attacker)
	if ours != null and attacker != t:
		ours.hits += 1
		ours.hit_confirm.emit(t, amount, point, kind)
		ours._public("hit_police" if police else "hit_car", point)
		if done:
			ours.wreck.emit(t, kind)
	if done:
		var fx := effects(t)
		if fx != null and fx.is_inside_tree():
			fx.call("explosion", t.global_position + Vector3.UP * 0.7, 3.5)
	return WRECKED if done else HIT


static func damage_of(c: Object) -> float:
	if c is Car:
		return (c as Car).damage
	return float(c.get_meta(&"cw_damage", 0.0)) if c != null else 0.0


static func is_wrecked(c: Object) -> bool:
	if c is Car:
		return (c as Car).wrecked
	return c != null and c.has_meta(&"cw_wrecked")


## Mend a car: all of it, or `amount` points of a car that still runs (a repair pick-up).
static func repair(c: Node3D, amount := 1000.0) -> void:
	if c is Car:
		var pc := c as Car
		if amount >= 100.0:
			pc.repair()
		elif not pc.wrecked:
			pc.damage = maxf(0.0, pc.damage - amount)
		if not pc.has_node("Smoke"):
			_show_damage(c, pc._parts, pc.damage, pc.wrecked)
	elif c is TrafficCar and (amount >= 100.0 or not is_wrecked(c)):
		var d := maxf(0.0, damage_of(c) - amount)
		c.remove_meta(&"cw_wrecked")
		c.set_meta(&"cw_damage", d)
		_show_damage(c, (c as TrafficCar).parts, d, false)


## Who last hit a car, if it was within the last `within` seconds: a crash that finishes a shot-up car can still
## count for the one who shot it.
static func last_attacker(c: Object, within := 6.0) -> Node:
	if c == null or not c.has_meta(&"cw_by") or Time.get_ticks_msec() - int(c.get_meta(&"cw_by_ms", 0)) > int(within * 1000.0):
		return null
	return instance_from_id(int(c.get_meta(&"cw_by"))) as Node


static func velocity_of(c: Object) -> Vector3:
	if c is RigidBody3D:
		return (c as RigidBody3D).linear_velocity
	if c is TrafficCar:
		var tc := c as TrafficCar
		return Vector3(tc.f2.x, 0.0, tc.f2.y) * tc.speed
	return Vector3.ZERO


## Something worth aiming at: a car in the world that still runs.
static func is_target(c: Variant) -> bool:
	if not is_instance_valid(c) or not c is Node3D:
		return false
	var n := c as Node3D
	if not n.is_inside_tree() or not n.visible or is_wrecked(n):
		return false
	return not (n is TrafficCar) or (n as TrafficCar).alive


## The middle of a car, about the height of its waistline.
static func target_point(c: Node3D) -> Vector3:
	return c.global_position + c.global_transform.basis.y * 0.75


static func _show_damage(c: Node3D, parts: Dictionary, d: float, done: bool) -> void:
	CarModel.set_damage(parts, d, done)
	var fx := effects(c)
	if fx == null or not fx.is_inside_tree():
		return
	if done or d >= 70.0:
		fx.call("burn", c, done)
	else:
		fx.call("burn_stop", c)


## A traffic or police car is finished: it stops where it is and burns.
static func _wreck_traffic(c: TrafficCar) -> void:
	var n := int(c.get_meta(&"cw_n", 0)) + 1
	c.set_meta(&"cw_n", n)
	c.set_meta(&"cw_wrecked", true)
	var v := c.speed
	c.stop_here()
	c.speed = 0.0
	_coast(c, v)
	if c.has_meta("police") and c.sys != null:
		# the police module is told as it is told of any other lost car; otherwise its next look would set the
		# wreck driving again. The car itself stays in the world.
		c.set_meta(&"cw_keep", true)
		c.sys.car_pooled.emit(c)
		c.remove_meta(&"cw_keep")
		c.remove_meta("police")
	_clear_later(c, n, CLEAR_AFTER)


## A wreck rolls to a stand instead of stopping dead, along its nose and never into anything. It is moved here, not by
## traffic_car.gd, whose "stop" mode would set a car on a hill level.
static func _coast(c: TrafficCar, v: float) -> void:
	if v < 1.0 or not c.is_inside_tree():
		return
	var from := c.global_position
	var f := c.global_transform.basis.z.normalized()
	var dist := minf(v * v / (2.0 * COAST_DEC), 16.0)
	var up := Vector3.UP * 0.8
	var side := c.global_transform.basis.x.normalized() * c.half_w * 0.9
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.WORLD | Layers.CARS | Layers.PEOPLE
	q.exclude = [c.get_rid()]
	for k in [-1.0, 0.0, 1.0]:
		q.from = from + up + side * k
		q.to = q.from + f * (dist + c.half_len + 0.4)
		var h := c.get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty():
			dist = minf(dist, q.from.distance_to(h.position) - c.half_len - 0.4)
	if dist < 0.2:
		return
	var to := from + f * dist
	if c.sys != null:
		var gy := c.sys.ground_at(Vector2(to.x, to.z), to.y)
		if absf(gy - to.y) < 1.0:
			to.y = gy
	var tw := c.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(c, "global_position", to, 2.0 * dist / v).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	c.set_meta(&"cw_coast", tw)


static func _clear_later(c: Node, n: int, secs: float) -> void:
	if c.is_inside_tree():
		c.get_tree().create_timer(secs, false).timeout.connect(_clear_wreck.bind(c.get_instance_id(), n))


## Take a burnt-out traffic car away so it does not block the road for ever, but not while it is being looked at.
static func _clear_wreck(id: int, n: int) -> void:
	var c := instance_from_id(id) as TrafficCar
	if c == null or not c.alive or not c.has_meta(&"cw_wrecked") or int(c.get_meta(&"cw_n", 0)) != n or not c.is_inside_tree():
		return
	var cam := c.get_viewport().get_camera_3d()
	if cam != null and cam.global_position.distance_to(c.global_position) < CLEAR_DIST:
		_clear_later(c, n, 8.0)
	elif c.special and c.sys != null:
		c.sys.release(c)
	else:
		c.alive = false


static func _watch_pool(c: TrafficCar) -> void:
	if c.sys != null and not c.sys.car_pooled.is_connected(_on_pooled):
		c.sys.car_pooled.connect(_on_pooled)


## Back in the traffic's pool: a whole car again for whoever gets it next.
static func _on_pooled(c: TrafficCar) -> void:
	if not is_instance_valid(c) or c.has_meta(&"cw_keep") or not c.has_meta(&"cw_damage"):
		return
	if c.has_meta(&"cw_coast"):
		(c.get_meta(&"cw_coast") as Tween).kill()
		c.remove_meta(&"cw_coast")
	c.remove_meta(&"cw_damage")
	if c.has_meta(&"cw_wrecked"):
		c.remove_meta(&"cw_wrecked")
	CarModel.set_damage(c.parts, 0.0, false)
	if is_instance_valid(_fx):
		_fx.call("burn_stop", c)


# ---------- the shared pools ----------

## The one effects node (scripts/car_weapon_fx.gd), made on first use beside the running scene.
static func effects(near: Node) -> Node3D:
	if not is_instance_valid(_fx):
		if not near.is_inside_tree():
			return null
		_fx = WeaponFx.new()
		_home(near).add_child.call_deferred(_fx)
	return _fx


static func ordnance(near: Node) -> Node3D:
	if not is_instance_valid(_ord):
		if not near.is_inside_tree():
			return null
		_ord = Ordnance.new()
		_home(near).add_child.call_deferred(_ord)
	return _ord


static func _home(near: Node) -> Node:
	var t := near.get_tree()
	return t.current_scene if t.current_scene != null else t.root


## Rockets in the air, mines on the ground and every effect gone at once (menu, teleport, end of a match).
static func clear_world() -> void:
	if is_instance_valid(_ord):
		_ord.call("clear")
	if is_instance_valid(_fx):
		_fx.call("clear")


class Rocket extends RefCounted:
	var on := false
	var node: Node3D
	var by: Node3D = null              # the CarWeapons that fired it
	var target: Node3D = null
	var dir := Vector3.FORWARD
	var speed := 0.0
	var life := 0.0
	var trail := -1


class Mine extends RefCounted:
	var on := false
	var node: Node3D
	var area: Area3D
	var by: Node3D = null
	var age := 0.0
	var armed := false
	var hit := false                   # something has driven over it


## Rockets and mines, pooled, for every armed car. Runs only while one of them is live.
class Ordnance extends Node3D:
	const ROCKETS := 8
	const MINES := 20

	var rockets: Array[Rocket] = []
	var mines: Array[Mine] = []
	var _q := PhysicsRayQueryParameters3D.new()
	var _sq := PhysicsShapeQueryParameters3D.new()
	var _ball := SphereShape3D.new()

	func _init() -> void:
		name = "CarOrdnance"
		set_physics_process(false)
		_q.collide_with_areas = false
		_sq.shape = _ball
		_sq.collision_mask = Layers.CARS | Layers.WORLD      # the player's car was on WORLD before 1.5.0
		_sq.collide_with_areas = false
		for i in ROCKETS:
			var r := Rocket.new()
			r.node = Core._model(str(Core._row("rocket", 1).get("model", "")))
			if r.node == null:
				r.node = Node3D.new()
				r.node.add_child(Core._box_mesh(Vector3(0.1, 0.1, 0.6), Color(0.75, 0.73, 0.68)))
			r.node.top_level = true
			r.node.visible = false
			add_child(r.node)
			rockets.append(r)
		var trig := SphereShape3D.new()
		trig.radius = float(Core._row("mine", 1).get("trigger", 1.7))
		for i in MINES:
			var m := Mine.new()
			m.node = Core._model(str(Core._row("mine", 1).get("model", "")))
			if m.node == null:
				m.node = Node3D.new()
				var disc := Core._box_mesh(Vector3(0.42, 0.1, 0.42), Color(0.2, 0.21, 0.18))
				disc.position.y = 0.05
				m.node.add_child(disc)
			m.node.top_level = true
			m.node.visible = false
			m.area = Area3D.new()
			m.area.collision_layer = 0
			m.area.collision_mask = Layers.CARS
			m.area.monitoring = false
			m.area.monitorable = false
			var cs := CollisionShape3D.new()
			cs.shape = trig
			cs.position.y = 0.4
			m.area.add_child(cs)
			m.area.body_entered.connect(_on_mine.bind(m))
			m.node.add_child(m.area)
			add_child(m.node)
			mines.append(m)

	func _ready() -> void:
		set_physics_process(false)

	func launch(by: Node3D, from: Vector3, dir: Vector3, target: Node3D) -> bool:
		for r in rockets:
			if r.on:
				continue
			var row := Core._row("rocket", 1)
			r.on = true
			r.by = by
			r.target = target
			r.dir = dir.normalized()
			# always quicker than the car that fires it, but not by its whole speed: a chasing rocket closes slowly
			# enough to be seen coming and driven round
			r.speed = maxf(float(row.speed), Core.velocity_of(by.car).dot(r.dir) + float(row.kick))
			r.life = float(row.life)
			_put(r, from)
			r.node.visible = true
			var fx := Core.effects(self)
			if fx != null and fx.is_inside_tree():
				r.trail = int(fx.call("trail_begin", from))
				fx.call("muzzle", from, r.dir, 1.6)
			set_physics_process(true)
			return true
		return false

	## Put a mine on the ground under `at`. With every mine in use the oldest is lifted and used again.
	func drop(by: Node3D, at: Vector3) -> bool:
		var m := mines[0]
		for k in mines:
			if not k.on:
				m = k
				break
			if k.age > m.age:
				m = k
		_q.collision_mask = int(by.call("hit_mask")) & Layers.SOLID
		_q.from = at + Vector3.UP * 0.3
		_q.to = at + Vector3.DOWN * 4.0
		_q.exclude = _no_one
		var g := get_world_3d().direct_space_state.intersect_ray(_q)
		var pos := at
		var up := Vector3.UP
		if not g.is_empty():
			pos = g.position
			up = g.normal
		else:
			pos.y -= 0.5
		var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		m.node.global_transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), pos)
		m.node.visible = true
		m.area.set_deferred("monitoring", false)
		m.on = true
		m.by = by
		m.age = 0.0
		m.armed = false
		m.hit = false
		set_physics_process(true)
		return true

	var _no_one: Array[RID] = []

	func live_rockets() -> int:
		var n := 0
		for r in rockets:
			n += 1 if r.on else 0
		return n

	func live_mines() -> int:
		var n := 0
		for m in mines:
			n += 1 if m.on else 0
		return n

	func clear() -> void:
		for r in rockets:
			_end_rocket(r)
		for m in mines:
			_end_mine(m)
		set_physics_process(false)

	func _physics_process(dt: float) -> void:
		var busy := false
		for r in rockets:
			if r.on:
				_fly(r, dt)
				busy = busy or r.on
		for m in mines:
			if m.on:
				_wait(m, dt)
				busy = busy or m.on
		if not busy:
			set_physics_process(false)

	func _put(r: Rocket, pos: Vector3) -> void:
		var up := Vector3.UP if absf(r.dir.y) < 0.95 else Vector3.RIGHT
		r.node.global_transform = Transform3D(Basis.looking_at(-r.dir, up), pos)

	## One tick of flight: turn towards the target, never faster than turn_rate, and stop at what is in the way.
	## A target that gets outside the seeker's cone is lost for good, so a hard turn across its path shakes it off.
	func _fly(r: Rocket, dt: float) -> void:
		var row := Core._row("rocket", 1)
		var pos := r.node.global_position
		r.life -= dt
		if not is_instance_valid(r.by):
			_end_rocket(r)         # the car that fired it has left the world
			return
		if r.life <= 0.0:
			_burst(r, pos, null)
			return
		if r.target != null:
			if not Core.is_target(r.target):
				r.target = null
			else:
				var to := Core.target_point(r.target) - pos
				var ang := r.dir.angle_to(to)
				if ang > deg_to_rad(float(row.seeker)):
					r.target = null
				elif ang > 0.0005:
					var axis := r.dir.cross(to).normalized()
					if axis.is_normalized():
						r.dir = r.dir.rotated(axis, minf(ang, deg_to_rad(float(row.turn_rate)) * dt)).normalized()
		r.speed = move_toward(r.speed, maxf(float(row.top), r.speed), float(row.accel) * dt)
		var next := pos + r.dir * r.speed * dt
		var h: Dictionary = r.by.call("ray", pos, next)
		if not h.is_empty():
			_burst(r, h.position, Core.resolve(h.collider))
			return
		_put(r, next)
		if r.trail >= 0 and is_instance_valid(Core._fx):
			Core._fx.call("trail_move", r.trail, next)

	func _burst(r: Rocket, pos: Vector3, direct: Node3D) -> void:
		var by := r.by
		var dir := r.dir
		_end_rocket(r)
		_blast(pos, dir, by, direct, Core._row("rocket", 1), "rocket")

	func _end_rocket(r: Rocket) -> void:
		if r.trail >= 0 and is_instance_valid(Core._fx):
			Core._fx.call("trail_end", r.trail)
		r.trail = -1
		r.on = false
		r.by = null
		r.target = null
		r.node.visible = false

	func _wait(m: Mine, dt: float) -> void:
		var row := Core._row("mine", 1)
		m.age += dt
		if not m.armed and m.age >= float(row.arm):
			m.armed = true
			m.area.monitoring = true
		if m.hit:
			var pos := m.node.global_position + m.node.global_transform.basis.y * 0.15
			var by: Node3D = m.by if is_instance_valid(m.by) else null
			_end_mine(m)
			_blast(pos, Vector3.UP, by, null, row, "mine")
		elif m.age >= float(row.life):
			_end_mine(m)

	## Only cars are looked for, and not the one that dropped it.
	func _on_mine(body: Node3D, m: Mine) -> void:
		if not m.on or not m.armed or m.hit:
			return
		var t := Core.resolve(body)
		if t == null or Core.is_wrecked(t) or (is_instance_valid(m.by) and t == m.by.car):
			return
		m.hit = true

	func _end_mine(m: Mine) -> void:
		m.on = false
		m.by = null
		m.hit = false
		m.armed = false
		m.node.visible = false
		m.area.set_deferred("monitoring", false)

	## An explosion: full damage to what was struck (a mine: the nearest car), less with distance to other cars
	## in the open, and a shove. Walls shelter. The one who fired it takes a share too.
	func _blast(pos: Vector3, dir: Vector3, by: Node3D, direct: Node3D, row: Dictionary, kind: String) -> void:
		var fx := Core.effects(self)
		var radius := float(row.radius)
		if fx != null and fx.is_inside_tree():
			fx.call("explosion", pos, radius)
		var attacker: Node3D = by.car if by != null else null
		if by != null:
			by.exploded.emit(pos, kind)
			if not bool(by.authority):
				return
		_ball.radius = radius
		_sq.transform = Transform3D(Basis(), pos)
		var near: Array[Node3D] = []
		for h in get_world_3d().direct_space_state.intersect_shape(_sq, 24):
			var t := Core.resolve(h.collider)
			if t != null and not near.has(t):
				near.append(t)
		if kind == "mine":
			var best := INF
			for t in near:
				var d := t.global_position.distance_to(pos)
				if t != attacker and not Core.is_wrecked(t) and d < best:
					best = d
					direct = t
		if direct != null:
			_shove(direct, pos, float(row.push), 1.0)
			Core.apply_hit(direct, float(row.damage), pos, dir, attacker, kind)
		for t in near:
			if t == direct:
				continue
			var at := Core.target_point(t)
			_q.collision_mask = Layers.SOLID
			_q.exclude = _no_one
			_q.from = pos + Vector3.UP * 0.4
			_q.to = at
			var wall := get_world_3d().direct_space_state.intersect_ray(_q)
			if not wall.is_empty() and Core.resolve(wall.collider) == null:
				continue
			# the box is about 1.5 m from its middle to its skin
			var k := 1.0 - clampf((at.distance_to(pos) - 1.5) / radius, 0.0, 1.0)
			if k <= 0.0:
				continue
			_shove(t, pos, float(row.push), k)
			Core.apply_hit(t, float(row.splash) * k * (float(Core.data().self_share) if t == attacker else 1.0), pos, (at - pos).normalized(), attacker, kind)

	## A knock on a car with real physics (traffic is moved along its route and cannot be pushed).
	func _shove(t: Node3D, pos: Vector3, push: float, k: float) -> void:
		var rb := t as RigidBody3D
		if rb == null or rb.freeze:
			return
		var away := Core.target_point(t) - pos
		away.y = 0.0
		away = (away.normalized() if away.length() > 0.1 else Vector3.ZERO) + Vector3.UP * 0.8
		rb.apply_central_impulse(away.normalized() * push * k * rb.mass)
