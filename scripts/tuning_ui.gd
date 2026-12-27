extends Node
## The tuning bay (plan 2.1): fit parts to the player's car and see what they do on the rolling road.
## Story mode: a Tune button in Coty's Lock-up (scripts/garage.gd) opens it with charge on, so parts cost the
## story slot's money. Free roam: the "tune" key opens it anywhere with the car stopped, everything free.
## Parts: ride height (a slider, -0.18 to +0.05 m), turbo stage, nitrous bottle, jets and refill, tyres,
## brakes, exhaust, remap. Each change goes into the car's VehicleModState (scripts/vehicle_mods.gd) and is
## fitted with car.set_mods(); the lock-up's owned-car entry gets the same state so it is saved.
## The rolling road (power, 0-60, 30-70, top speed) is worked out from the VehicleSpec and the mod state with
## the car's own sums: the state's power, top-speed and grip functions, the Boost model stepped tick by tick,
## and the drive force, nitrous and wheelspin lines of scripts/car.gd (rolling_road() below; checked against
## the driven car's measured figures in tools/tuning_test.gd).
##
## ======================================== INTEGRATION ========================================
## Exact lines are in docs/INTEGRATE_2_1.md ("Chain: tuning, HUD and street events"). In short:
##   main.gd:    const TuningUi = preload("res://scripts/tuning_ui.gd")      var tuning: Node = null
##               in _setup_story() AFTER the garage (so Esc reaches this menu first):
##                   tuning = TuningUi.new(); tuning.name = "Tuning"; add_child(tuning); tuning.setup(self)
##               wherever inventory.set_story_mode(x) is called:  tuning.set_story_mode(x)
##               _show_menu() and every teleport:  tuning.close()
##   garage.gd:  a "Tune" button on the "Your car" row that calls  game.tuning.open(true)
##   controls.gd: ["tune", "Tuning (free roam)", [KEY_U], [], [JOY_BUTTON_RIGHT_STICK], [], "drive"]
## Reads (all optional): game.car (set_mods, mods, spec, style, nos_refill, damage, wrecked), game.garage
##   (money, _set_money, _save, busy, car_here, data, _refresh_ui), game.missions (money when there is no
##   garage), game.car_entry.driving(), game.audio.ui(), game.playing.
## Headless test: godot --headless --path . --script res://tools/tuning_test.gd
## Cost: nothing per frame (no _process; _physics_process runs only for 1.5 s after a part is fitted); the
##   menu exists only while open; the rolling road is about 2000 steps of arithmetic each time it is redrawn.
## =============================================================================================

const Spec = preload("res://scripts/vehicle_spec.gd")
const Mods = preload("res://scripts/vehicle_mods.gd")
const BoostModel = preload("res://scripts/boost.gd")
const Guns = preload("res://scripts/car_weapons.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")

signal opened
signal closed
signal fitted(part: String, level: int, cost: int)
signal refilled(seconds: float, cost: int)

## What the bay sells. Each level's price is the whole price of that level; going up from a fitted level costs
## the difference, going back down is free (no refunds). Mission payouts run £7 to £150, cars £400 to £18,000.
const PARTS := [
	{"id": "turbo", "name": "Turbo", "levels": ["None", "Stage 1", "Stage 2", "Stage 3"], "prices": [0, 450, 1100, 2400],
		"note": "More boost each stage, and more lag. Stage 3 runs hot on an engine under 2.5 litres."},
	{"id": "nos_bottle", "name": "Nitrous bottle", "levels": ["None", "Small, 8 s", "Medium, 14 s", "Large, 20 s"], "prices": [0, 180, 320, 520],
		"note": "Seconds of gas. A new bottle comes full."},
	{"id": "nos_shot", "name": "Nitrous jets", "levels": ["35 kW", "55 kW", "75 kW"], "prices": [0, 140, 320],
		"note": "How hard the gas pushes. Too much spins the tyres off the line."},
	{"id": "tyres", "name": "Tyres", "levels": ["Standard", "Road", "Sport", "Semi-slick"], "prices": [0, 90, 220, 480],
		"note": "Grip: cornering and traction."},
	{"id": "brakes", "name": "Brakes", "levels": ["Standard", "Fast-road pads", "Big discs", "Race kit"], "prices": [0, 80, 190, 420],
		"note": "Shorter stops."},
	{"id": "exhaust", "name": "Exhaust", "levels": ["Standard", "Sports back box", "Cat-back", "Straight-through"], "prices": [0, 70, 180, 390],
		"note": "A little power and a lot of noise. The police notice the loud ones."},
	{"id": "remap", "name": "Engine map", "levels": ["Standard", "Stage 1 map", "Stage 2 map"], "prices": [0, 150, 380],
		"note": "A little more power everywhere."},
	{"id": "gun", "name": "Roof gun", "levels": ["None", "Light", "Medium", "Heavy"], "prices": [0, 600, 1400, 2900],
		"note": "Comes with a full belt. Fire it in the street and the police come fast."},
]
const RIDE_SETUP := 120           # £ each time the ride height is changed in story mode
const REFILL_PER_S := 5           # £ per second of nitrous
const RIDE_STEP := 0.01           # m: the slider's step
const STOPPED := 1.0              # m/s: the free-roam overlay opens below this
const KW_TO_BHP := 1.341
const MPH := 2.23694
const V30 := 13.4112              # m/s
const V60 := 26.8224
const V70 := 31.2928
const KMH_MARKS := [50.0 / 3.6, 100.0 / 3.6, 110.0 / 3.6]     # the same three when speed is in km/h
const ROAD_DT := 1.0 / 120.0      # the game's physics tick
const ROAD_MAX_S := 90.0
const SETTLE_S := 1.5             # s after a fit that the settling body cannot take damage

var game: Node = null
var is_open := false
var charge := false               # parts cost money (the lock-up); false: the free overlay
var free_enabled := true          # the "tune" key opens the free overlay (off in story mode)
var wallet := 0                   # money when there is neither a garage nor a mission engine (tests)
var message := ""
var _layer: CanvasLayer = null
var _list: VBoxContainer = null
var _title: Label = null
var _msg: Label = null
var _road: Label = null
var _ride_lbl: Label = null
var _slider: HSlider = null
var _first: Control = null
var _std: Button = null           # "Back to standard"
var _shut: Button = null          # "Done"
var _row := ""                    # the part whose row was used last (the focus goes back to it)
var _row_lv := -1
var _ask := ""                    # the change waiting for a second press (see _sure)
var _in_car := false
var _saved_auto := false
var _saved_mouse := Input.MOUSE_MODE_VISIBLE
var _saved_hold := false          # phone.gd hold, as it was
var _quiet_until := 0
var _hold_damage := -1.0
var _hold_t := 0.0


func _ready() -> void:
	set_physics_process(false)


func setup(g: Node) -> void:
	game = g


## Only for SETTLE_S after a fit: the car's damage is held where it was while the body settles.
func _physics_process(dt: float) -> void:
	_hold_t -= dt
	var c := _car()
	if c != null and _hold_damage >= 0.0 and not bool(c.get("wrecked")) and float(c.get("damage")) > _hold_damage:
		c.set("damage", _hold_damage)
	if _hold_t <= 0.0 or c == null:
		_hold_damage = -1.0
		set_physics_process(false)


## Story mode on: the free overlay key is off (the lock-up is where you tune, and it costs).
func set_story_mode(on: bool) -> void:
	free_enabled = not on
	if on and is_open and not charge:
		close()


# ---------- the rolling road ----------

## A standing start on a level road with the throttle flat, worked through tick by tick as the car would:
## {"zero_sixty", "thirty_seventy"} in seconds (-1: never got there), {"top_run"} m/s reached at the end.
## nos true: the nitrous button held from the start.
static func sprint(spec: Spec, mods: Mods = null, nos := false) -> Dictionary:
	var mass := spec.mass
	var power := spec.power_w()
	var top := spec.top_speed
	var drag := spec.drag_c()
	var boost: BoostModel = null
	if mods != null:
		power *= mods.base_power_mul()
		top = mods.top_speed(spec)
		if mods.turbo_stage > 0 or mods.has_nos():
			boost = BoostModel.new()
			boost.setup(mods.turbo_stage, spec.is_small_engine(), mods.nos_capacity, mods.nos_capacity, mods.nos_shot_kw)
	var marks: Array = KMH_MARKS if PlaySettings.kmh else [V30, V60, V70]
	var red := spec.redline_rpm
	var last := spec.gear_tops.size() - 1
	var gear := 0
	var rpm := spec.idle_rpm
	var v := 0.0
	var t := 0.0
	var t30 := -1.0
	var t60 := -1.0
	var t70 := -1.0
	while t < ROAD_MAX_S and t70 < 0.0:
		# engine speed and gear: Car._update_rpm with the throttle down
		var wheel_rpm := v / (maxf(top, 5.0) * spec.gear_tops[gear]) * red
		if gear < last and wheel_rpm > red * 0.9:
			gear += 1
		elif gear > 0 and wheel_rpm < red * 0.38:
			gear -= 1
		wheel_rpm = v / (maxf(top, 5.0) * spec.gear_tops[gear]) * red
		var target := wheel_rpm
		if gear == 0 and v < 3.0:
			target = lerpf(wheel_rpm, maxf(wheel_rpm, spec.idle_rpm + (red * 0.55 - spec.idle_rpm)), 1.0 - v / 3.0)
		target = clampf(target, spec.idle_rpm, red)
		rpm += (target - rpm) * minf(1.0, ROAD_DT * (10.0 if target > rpm else 7.0))
		# drive: Car._physics_process
		var pmul := 1.0
		var push := 0.0
		if boost != null:
			boost.step(rpm / red, 1.0, nos, ROAD_DT)
			pmul = boost.mul
			if boost.nos_w > 0.0:
				push = minf(boost.nos_w / maxf(v, Car.NOS_V_MIN), mass * Car.NOS_LAUNCH_A)
		var eng := minf(mass * spec.launch_a, power * pmul / maxf(v, 1.0))
		if push > 0.0:
			var grip_n := mass * spec.launch_a * Car.TRACTION
			var spin := clampf((eng + push - grip_n) / grip_n, 0.0, 1.0)
			eng = (eng + push) * (1.0 - Car.SPIN_LOSS * spin)
		var force := eng - drag * v * v
		if v > 0.3:
			force -= mass * 0.13          # tyre rolling resistance
		v = maxf(0.0, v + force / mass * ROAD_DT)
		t += ROAD_DT
		if t30 < 0.0 and v >= marks[0]:
			t30 = t
		if t60 < 0.0 and v >= marks[1]:
			t60 = t
		if t70 < 0.0 and v >= marks[2]:
			t70 = t
	return {"zero_sixty": t60, "thirty_seventy": (t70 - t30) if t70 >= 0.0 and t30 >= 0.0 else -1.0, "top_run": v}


## Everything the read-out shows for a car with these mods (null: standard).
static func rolling_road(spec: Spec, mods: Mods = null) -> Dictionary:
	var s := sprint(spec, mods, false)
	var out := {
		"power_kw": spec.power_kw, "power_bhp": spec.power_kw * KW_TO_BHP,
		"top_ms": spec.top_speed, "top_mph": spec.top_speed * MPH,
		"zero_sixty": float(s.zero_sixty), "thirty_seventy": float(s.thirty_seventy),
		"boost_psi": 0.0, "spool_s": 0.0, "drop_mm": 0.0, "camber_deg": 0.0, "grip": 1.0, "brakes": 1.0,
		"nos_kw": 0.0, "nos_s": 0.0, "nos_thirty_seventy": -1.0, "loud": 0.0, "runs_hot": false,
	}
	if mods == null:
		return out
	out.power_kw = mods.peak_power_kw(spec)
	out.power_bhp = float(out.power_kw) * KW_TO_BHP
	out.top_ms = mods.top_speed(spec)
	out.top_mph = float(out.top_ms) * MPH
	out.boost_psi = BoostModel.max_psi(mods.turbo_stage)
	out.spool_s = BoostModel.spool_time(mods.turbo_stage)
	out.drop_mm = mods.drop(spec) * 1000.0
	out.camber_deg = mods.camber_deg(spec)
	out.grip = mods.grip_mul()
	out.brakes = mods.brake_mul()
	out.loud = mods.exhaust_loudness()
	out.runs_hot = mods.turbo_stage >= 3 and spec.is_small_engine()
	if mods.has_nos():
		out.nos_kw = mods.nos_shot_kw
		out.nos_s = mods.nos_capacity
		out.nos_thirty_seventy = float(sprint(spec, mods, true).thirty_seventy)
	return out


## The read-out as text: the standard car's figure and, where a part has changed it, the tuned one.
static func rolling_text(spec: Spec, mods: Mods = null) -> String:
	var a := rolling_road(spec, null)
	var b := rolling_road(spec, mods)
	var lines := PackedStringArray()
	lines.append("Rolling road: %s\n" % spec.display_name)
	lines.append("Power:  " + _pair("%d bhp" % roundi(a.power_bhp), "%d bhp" % roundi(b.power_bhp)))
	var pull := "50-110" if PlaySettings.kmh else "30-70"
	var u := PlaySettings.unit()
	lines.append("0-%s %s:  " % ["100" if PlaySettings.kmh else "60", u] + _pair(_secs(a.zero_sixty), _secs(b.zero_sixty)))
	lines.append("%s %s:  " % [pull, u] + _pair(_secs(a.thirty_seventy), _secs(b.thirty_seventy)))
	lines.append("Top speed:  " + _pair("%d %s" % [roundi(PlaySettings.from_mph(a.top_mph)), u], "%d %s" % [roundi(PlaySettings.from_mph(b.top_mph)), u]))
	var extra := PackedStringArray()
	if float(b.boost_psi) > 0.0:
		extra.append("Boost %d psi, full in %.1f s%s" % [roundi(b.boost_psi), float(b.spool_s), " (runs hot)" if b.runs_hot else ""])
	if float(b.nos_s) > 0.0:
		extra.append("Nitrous %d kW for %d s: %s in %s" % [roundi(b.nos_kw), roundi(b.nos_s), pull, _secs(b.nos_thirty_seventy)])
	if absf(float(b.drop_mm)) >= 1.0:
		extra.append("Ride %+d mm, camber %.1f deg" % [-roundi(b.drop_mm), float(b.camber_deg)])
	if float(b.grip) > 1.0:
		extra.append("Grip +%d%%" % roundi((float(b.grip) - 1.0) * 100.0))
	if float(b.brakes) > 1.0:
		extra.append("Braking +%d%%" % roundi((float(b.brakes) - 1.0) * 100.0))
	if not extra.is_empty():
		lines.append("")
		lines.append_array(extra)
	return "\n".join(lines)


static func _pair(std: String, now: String) -> String:
	return std if std == now else "%s  ->  %s" % [std, now]


static func _secs(s: float) -> String:
	return "%.1f s" % s if s >= 0.0 else "-"


# ---------- parts and prices ----------

static func part(id: String) -> Dictionary:
	for p in PARTS:
		if str(p.id) == id:
			return p
	return {}


static func _nearest(list: Array, v: float) -> int:
	var best := 0
	for i in list.size():
		if absf(float(list[i]) - v) < absf(float(list[best]) - v):
			best = i
	return best


## The level of a part on a mod state (0 = standard / none).
static func level_of(m: Mods, id: String) -> int:
	if m == null:
		return 0
	match id:
		"turbo": return m.turbo_stage
		"tyres": return m.tyres
		"brakes": return m.brakes
		"exhaust": return m.exhaust
		"remap": return m.remap
		"nos_bottle": return _nearest(Mods.NOS_BOTTLES, m.nos_capacity)
		"nos_shot": return _nearest(Mods.NOS_SHOTS, m.nos_shot_kw) if m.has_nos() else 0
		"gun": return Guns.level_in(m.weapons, id)
	return 0


static func apply_level(m: Mods, id: String, level: int) -> void:
	match id:
		"turbo": m.turbo_stage = level
		"tyres": m.tyres = level
		"brakes": m.brakes = level
		"exhaust": m.exhaust = level
		"remap": m.remap = level
		"nos_bottle":
			var had := m.has_nos()
			m.nos_capacity = float(Mods.NOS_BOTTLES[clampi(level, 0, Mods.NOS_BOTTLES.size() - 1)])
			m.nos_remaining = m.nos_capacity       # a new bottle comes full
			if not had:
				m.nos_shot_kw = float(Mods.NOS_SHOTS[0])
		"nos_shot": m.nos_shot_kw = float(Mods.NOS_SHOTS[clampi(level, 0, Mods.NOS_SHOTS.size() - 1)])
		"gun": Guns.set_level_in(m.weapons, id, level)
	m.sanitise()


## What going from one level of a part to another costs at the lock-up (0 going down, or for the same level).
static func step_price(id: String, from: int, to: int) -> int:
	var p := part(id)
	if p.is_empty():
		return 0
	var pr: Array = p.prices
	if to <= from or to < 0 or to >= pr.size():
		return 0
	return int(pr[to]) - int(pr[clampi(from, 0, pr.size() - 1)])


static func refill_price(seconds: float) -> int:
	return ceili(maxf(seconds, 0.0) * float(REFILL_PER_S) - 0.0001)


## What a change costs right now (0 in the free overlay).
func price(id: String, level: int) -> int:
	return step_price(id, level_of(state(), id), level) if charge else 0


# ---------- the car and the money ----------

func _car() -> Node:
	if game == null:
		return null
	var c = game.get("car")
	return c if c is Node and is_instance_valid(c) and c.has_method("set_mods") else null


func _garage() -> Node:
	var g = game.get("garage") if game != null else null
	return g if g is Node and is_instance_valid(g) and g.has_method("money") else null


## The lock-up's entry for the car being driven ({} when it is not one of the player's own, or there is no
## lock-up). Read only: unlike garage.sync_current() it changes nothing.
func _owned_entry() -> Dictionary:
	var g := _garage()
	var c := _car()
	if g == null or c == null:
		return {}
	var d: Dictionary = g.data()
	var list = d.get("owned")
	# car_entry.gd marks which of ours the car is (-1: one taken in the street, however like ours it looks)
	var i := int(c.get_meta("lockup_i")) if c.has_meta("lockup_i") else int(d.get("current", -1))
	if not (list is Array) or i < 0 or i >= (list as Array).size() or not (list[i] is Dictionary):
		return {}
	return list[i] if str(list[i].get("style", "")) == str(c.get("style")) else {}


## A story slot has just been started or continued: the car carries what that slot's lock-up says it has (the
## parts fitted for nothing in free roam do not ride into the story), and a car that is not the slot's own is
## standard. Does nothing where there is no lock-up.
func refit_owned() -> void:
	var c := _car()
	if c == null or _garage() == null:
		return
	# cars left in the street before now belong to another slot, or to free roam
	var ce = game.get("car_entry")
	if ce != null and ce.has_method("disown_shells"):
		ce.disown_shells()
	if c.has_meta("lockup_i"):
		_garage().data()["current"] = int(c.get_meta("lockup_i"))
	_fit_owned()


## Fit what the lock-up's list says the car has (nothing, on a car that is not the player's own). The "lockup_parts"
## mark says the parts on the car are the list's: only then does garage.sync_current() write them back to it.
func _fit_owned() -> void:
	var c := _car()
	var e := _owned_entry()
	var md = e.get("mods")
	var have = c.get("mods")
	var paid := bool(c.get_meta(&"lockup_parts", false))
	_mark_owned_parts(not e.is_empty())
	if md is Dictionary and not (md as Dictionary).is_empty():
		var want := Mods.from_dict(md) as Mods
		if have != null and paid:
			# the same parts already (a saved game put them back): the bottle stays as the car has it. Not so for free
			# roam's parts, however alike: their gas and rounds cost nothing
			var a: Dictionary = have.to_dict()
			var b: Dictionary = want.to_dict()
			a.erase("nos_left")
			b.erase("nos_left")
			for q in [a, b]:
				if q.has("weapons"):
					q.weapons.erase("ammo")
			if a.hash() == b.hash():
				e["mods"] = have.to_dict()
				return
		c.set_mods(want)
	elif have != null:
		c.set_mods(null)


func _mark_owned_parts(on: bool) -> void:
	var c := _car()
	if on:
		c.set_meta(&"lockup_parts", true)
	elif c.has_meta(&"lockup_parts"):
		c.remove_meta(&"lockup_parts")


## The car's mod state, or a new standard one if nothing is fitted yet (not fitted until something changes).
func state() -> Mods:
	var c := _car()
	if c != null and c.get("mods") != null:
		return c.get("mods") as Mods
	return Mods.new()


func spec() -> Spec:
	var c := _car()
	if c != null and c.get("spec") != null:
		return c.get("spec") as Spec
	return Spec.for_style(str(c.get("style")) if c != null else "civic") as Spec


func money() -> int:
	var g := _garage()
	if g != null:
		return int(g.money())
	var ms = game.get("missions") if game != null else null
	if ms is Node and ms.has_method("money"):
		return int(ms.money())
	return wallet


func _spend(n: int) -> void:
	if n <= 0:
		return
	var g := _garage()
	var ms = game.get("missions") if game != null else null
	if g != null:
		g._set_money(g.money() - n)
	elif ms is Node and ms.has_method("_set_money"):
		ms._set_money(int(ms.money()) - n)
	else:
		wallet -= n


func _driving() -> bool:
	var ce = game.get("car_entry") if game != null else null
	if ce != null and ce.has_method("driving"):
		return ce.driving() and not (ce.has_method("in_boat") and ce.in_boat())
	return true


## "" when work can be done on the car now, else why not.
func can_work() -> String:
	var c := _car()
	if c == null:
		return "No car"
	if bool(c.get("wrecked")):
		return "Repair it first"
	if charge:
		var g := _garage()
		if g != null:
			if g.busy():
				return "Not during a job"
			if not g.car_here():
				return "Bring the car to the lock-up"
			if _owned_entry().is_empty():
				# parts are kept with an owned car; on a car taken in the street the money would be thrown away
				return "Only a car from your lock-up can be tuned"
	elif c is RigidBody3D and (c as RigidBody3D).linear_velocity.length() > STOPPED:
		return "Stop the car first"
	return ""


## Fit a changed state to the car and keep it with the owned car (story) so it is saved.
func _commit(m: Mods) -> void:
	var c := _car()
	if c == null:
		return
	m.sanitise()
	# a body dropped onto new springs touches its sills on the road for a moment: that is not damage
	_hold_damage = float(c.get("damage"))
	_hold_t = SETTLE_S
	set_physics_process(true)
	c.set_mods(null if m.is_stock() else m)
	# the lock-up's list is the story slot's: the free overlay never writes to it
	_mark_owned_parts(charge)
	var g := _garage()
	if g != null and charge:
		if g.has_method("sync_current"):
			g.sync_current()
		var e := _owned_entry()
		if not e.is_empty():
			e["mods"] = {} if m.is_stock() else m.to_dict()
		if g.has_method("_save"):
			g._save()


## Fit a level of a part. Returns "" or the reason it cannot be done.
func fit(id: String, level: int) -> String:
	var p := part(id)
	if p.is_empty() or level < 0 or level >= (p.levels as Array).size():
		return "No such part"
	var why := can_work()
	if why != "":
		return why
	var m := state()
	var from := level_of(m, id)
	if level == from:
		return "Already fitted"
	if id == "nos_shot" and not m.has_nos():
		return "Fit a bottle first"
	var cost := price(id, level)
	if money() < cost:
		return "Not enough money (£%d)" % cost
	_spend(cost)
	apply_level(m, id, level)
	_commit(m)
	message = "%s: %s%s" % [p.name, (p.levels as Array)[level], " for £%d" % cost if cost > 0 else ""]
	fitted.emit(id, level, cost)
	return ""


## Set the ride height (metres from standard, -0.18 to +0.05). Returns "" or the reason.
func set_ride(offset: float) -> String:
	var why := can_work()
	if why != "":
		return why
	var m := state()
	offset = clampf(snappedf(offset, RIDE_STEP), Mods.RIDE_MIN, Mods.RIDE_MAX)
	if is_equal_approx(offset, m.ride_height_offset):
		return "Already set"
	var cost := RIDE_SETUP if charge else 0
	if money() < cost:
		return "Not enough money (£%d)" % cost
	_spend(cost)
	m.ride_height_offset = offset
	_commit(m)
	message = "Ride height %+d mm%s" % [roundi(offset * 1000.0), " for £%d" % cost if cost > 0 else ""]
	fitted.emit("ride", roundi(offset * 1000.0), cost)
	return ""


## What a refill would cost now (0 with a full bottle or none).
func refill_cost() -> int:
	var m := state()
	return refill_price(m.nos_capacity - m.nos_remaining) if charge and m.has_nos() else 0


## Fill the nitrous bottle, charged by the second of gas added. Returns "" or the reason.
func refill() -> String:
	var why := can_work()
	if why != "":
		return why
	var c := _car()
	var m := state()
	if not m.has_nos() or c.get("mods") == null:
		return "No bottle fitted"
	var need := m.nos_capacity - m.nos_remaining
	if need <= 0.001:
		return "The bottle is full"
	var cost := refill_price(need) if charge else 0
	if money() < cost:
		return "Not enough money (£%d)" % cost
	var added: float = c.nos_refill()
	_spend(cost)
	_commit(m)
	message = "Bottle filled%s" % (" for £%d" % cost if cost > 0 else "")
	refilled.emit(added, cost)
	return ""


## What filling the belt would cost now (0 when full, unarmed or free).
func rounds_cost() -> int:
	return Guns.refill_cost(state().weapons) if charge else 0


## Fill the belt. Returns "" or the reason.
func buy_rounds() -> String:
	var why := can_work()
	if why != "":
		return why
	var m := state()
	if m.weapons.is_empty():
		return "No gun fitted"
	if Guns.refill_cost(m.weapons) <= 0:
		return "The belt is full"
	var cost := rounds_cost()
	if money() < cost:
		return "Not enough money (£%d)" % cost
	_spend(cost)
	Guns.refill_in(m.weapons)
	_commit(m)
	message = "Belt filled%s" % (" for £%d" % cost if cost > 0 else "")
	return ""


## Take everything off (free; nothing is refunded).
func strip() -> String:
	var why := can_work()
	if why != "":
		return why
	_commit(Mods.new())
	message = "Back to standard"
	fitted.emit("standard", 0, 0)
	return ""


# ---------- the menu ----------

func open(charge_money := false) -> void:
	if is_open or _car() == null:
		return
	charge = charge_money
	is_open = true
	message = ""
	_ask = ""
	_row = ""
	var c := _car()
	# over the lock-up's own menu the car is already held by the lock-up, which hands it back itself; this menu
	# then leaves the car's controls alone, and shuts when the lock-up's menu does (a teleport, its Close button)
	var g := _garage()
	var under: bool = charge and g != null and g.get("is_open") == true
	if under and g.has_signal("closed") and not g.is_connected("closed", close):
		g.connect("closed", close)
	if under and g.has_method("menu_buttons"):
		for b in g.menu_buttons():
			(b as Button).focus_mode = Control.FOCUS_NONE      # keys and pad stay in this menu (close() undoes it)
	# parts fitted for nothing in free roam cannot be kept by buying one more: the car goes back to what was paid for
	if charge and not bool(c.get_meta(&"lockup_parts", false)) and not _owned_entry().is_empty():
		var had: bool = c.get("mods") != null
		_fit_owned()
		if had:
			message = "Free-roam parts are off. This is the car as the lock-up has it."
	_in_car = _driving() and not under
	if _in_car:
		_saved_auto = bool(c.get("auto_input"))
		c.set("auto_input", true)
		c.set("throttle_in", 0.0)
		c.set("steer_in", 0.0)
		c.set("brake_in", 1.0)
		c.set("handbrake", true)
	if DisplayServer.get_name() != "headless":
		_saved_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# the pad's arrows walk through this menu: they must not open the phone as well (it waits, as in a scene)
	var ph = game.get("phone")
	if ph is Node and is_instance_valid(ph) and "hold" in ph:
		_saved_hold = bool(ph.get("hold"))
		ph.set("hold", true)
	_build_ui()
	opened.emit()


func close() -> void:
	if not is_open:
		return
	is_open = false
	if _layer != null:
		_layer.queue_free()
		_layer = null
		_list = null
		_slider = null
	var c := _car()
	if c != null and _in_car:
		c.set("auto_input", _saved_auto)
		if not _saved_auto:
			c.set("brake_in", 0.0)
			c.set("handbrake", false)
	if DisplayServer.get_name() != "headless" and not charge:
		# at the wheel only the roof gun takes the mouse, and it does so itself: it may have been taken off in here
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _in_car else _saved_mouse
	_in_car = false
	var ph = game.get("phone") if game != null else null
	if ph is Node and is_instance_valid(ph) and "hold" in ph:
		ph.set("hold", _saved_hold)
	var g := _garage()
	if g != null and g.has_signal("closed") and g.is_connected("closed", close):
		g.disconnect("closed", close)
	if charge and g != null and g.get("is_open") == true and g.has_method("_refresh_ui"):
		if g.has_method("menu_buttons"):
			for b in g.menu_buttons():
				(b as Button).focus_mode = Control.FOCUS_ALL
		g._refresh_ui()             # the lock-up's menu underneath shows the money
	closed.emit()


## The free-roam key: open when the car is stopped, shut if open.
func toggle_free() -> String:
	if is_open:
		close()
		return ""
	if not free_enabled:
		return "Tune at the lock-up"
	if not _driving():
		return "Get in the car"
	charge = false
	var why := can_work()
	if why != "":
		return why
	open(false)
	return ""


func _input(e: InputEvent) -> void:
	if is_open:
		if e.is_action_pressed("ui_cancel") or (InputMap.has_action(&"tune") and e.is_action_pressed(&"tune")) \
				or (InputMap.has_action(&"pause") and e.is_action_pressed(&"pause")):
			_ui("back")
			close()
			get_viewport().set_input_as_handled()
		return
	if game == null or not InputMap.has_action(&"tune") or not e.is_action_pressed(&"tune") or e.is_echo():
		return
	if game.get("playing") == false or game.get("waiting_spawn") == true or game.get("aerial") == true:
		return
	var dr = game.get("director")
	if dr is Node and is_instance_valid(dr) and dr.get("active") == true:
		return              # a scene
	var inv = game.get("inventory")
	if inv is Node and is_instance_valid(inv) and inv.has_method("is_open") and inv.is_open():
		return
	for panel in ["pause_menu", "settings_panel", "big_map"]:
		var pn = game.get(panel)
		if pn is CanvasItem and (pn as CanvasItem).visible:
			return          # another screen is up
	for menu in ["garage", "shop"]:
		var mn = game.get(menu)
		if mn is Node and is_instance_valid(mn) and mn.get("is_open") == true:
			return          # so is a shop's menu
	var why := toggle_free()
	if why != "" and game.has_method("_message"):
		game.call("_message", why)
	get_viewport().set_input_as_handled()


## What the menu itself had no use for goes no further: no map, camera change, inventory or reset behind it.
## (This comes after the menu's own controls and before every _unhandled_input.)
func _shortcut_input(_e: InputEvent) -> void:
	if is_open:
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 7
	_layer.name = "TuningMenu"
	add_child(_layer)
	# over the whole screen: the lock-up's menu underneath is dimmed and cannot be clicked through the gaps
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(dim)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.08, 0.95)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	# all the parts fit without scrolling from 1280 x 720 up
	var view := get_viewport().get_visible_rect().size
	panel.custom_minimum_size = Vector2(minf(1220.0, view.x - 40.0), minf(720.0, view.y - 30.0))
	_layer.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 26)
	vb.add_child(_title)
	_msg = Label.new()
	_msg.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_msg)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 20)
	vb.add_child(cols)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true          # keys and pad: the row in use is always on the screen
	cols.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	sc.add_child(_list)
	_road = Label.new()
	_road.add_theme_font_size_override("font_size", 17)
	_road.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	_road.custom_minimum_size = Vector2(310, 0)
	_road.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_road.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_road.size_flags_vertical = Control.SIZE_FILL
	cols.add_child(_road)
	var shut := Button.new()
	shut.text = "Done"
	shut.pressed.connect(close)
	_hook(shut, "back")
	_dress(shut)
	vb.add_child(shut)
	_shut = shut
	_refresh_ui()


func _refresh_ui() -> void:
	if _list == null:
		return
	_quiet_until = Time.get_ticks_msec() + 250
	for ch in _list.get_children():
		ch.queue_free()
	_first = null
	_slider = null
	_std = null
	var m := state()
	var sp := spec()
	var stop := can_work()
	_title.text = ("Tuning bay    £%d" % money()) if charge else "Tuning (free roam: everything is free)"
	_msg.text = message if stop == "" or message != "" else stop
	# ride height
	_ride_lbl = Label.new()
	var hb := _part_row("Ride height", _ride_lbl)
	_slider = HSlider.new()
	_slider.min_value = Mods.RIDE_MIN
	_slider.max_value = Mods.RIDE_MAX
	_slider.step = RIDE_STEP
	_slider.value = m.ride_height_offset
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.custom_minimum_size = Vector2(220, 24)
	_slider.editable = stop == ""
	_slider.value_changed.connect(_on_slider)
	# a slider has no focus edge of its own
	var sl := _slider
	sl.focus_entered.connect(func() -> void: sl.modulate = Color(1.0, 0.85, 0.4))
	sl.focus_exited.connect(func() -> void: sl.modulate = Color.WHITE)
	hb.add_child(_slider)
	if charge:
		var fitb := Button.new()
		fitb.text = "Set up £%d" % RIDE_SETUP
		fitb.disabled = stop != "" or money() < RIDE_SETUP
		fitb.pressed.connect(func() -> void: _act(set_ride(_slider.value)))
		_hook(fitb)
		_dress(fitb)
		hb.add_child(fitb)
	_ride_text(m.ride_height_offset)
	# parts
	for p in PARTS:
		var id := str(p.id)
		var cur := level_of(m, id)
		var levels: Array = p.levels
		var note := Label.new()
		note.text = str(p.note)
		var row := _part_row(str(p.name), note)

		for lv in levels.size():
			var b := Button.new()
			var cost := price(id, lv)
			b.text = str(levels[lv]) + (("  £%d" % cost) if cost > 0 else "")
			b.disabled = lv == cur or stop != "" or money() < cost or (id == "nos_shot" and not m.has_nos())
			b.toggle_mode = false
			_dress(b, lv == cur)
			b.pressed.connect(func() -> void:
				_row = id
				_row_lv = lv
				# taking a paid part off is free but nothing comes back: ask twice
				if lv >= cur or step_price(id, lv, cur) <= 0 or _sure("%s:%d" % [id, lv]):
					_act(fit(id, lv)))
			_hook(b)
			row.add_child(b)
			# the focus goes back to the button that was last pressed (greyed or not), else to the first upgrade that
			# can be had; never to one that would take something off: a second press of A must not strip the part
			if (id == _row and lv == _row_lv) or (_first == null and lv > cur and not b.disabled):
				_first = b
		if id == "nos_bottle" and m.has_nos():
			var rb := Button.new()
			var rc := refill_cost()
			var full := m.nos_remaining >= m.nos_capacity - 0.001
			rb.text = "Bottle full" if full else ("Refill £%d" % rc if charge else "Refill")
			rb.disabled = full or stop != "" or money() < rc
			rb.pressed.connect(func() -> void:
				_row = "refill"
				_act(refill()))
			if _row == "refill":
				_first = rb
			_hook(rb)
			_dress(rb)
			row.add_child(rb)
		if id == "gun" and not m.weapons.is_empty():
			var ab := Button.new()
			var ac := rounds_cost()
			var loaded := Guns.refill_cost(m.weapons) <= 0
			ab.text = "Belt full" if loaded else ("Rounds £%d" % ac if charge else "Rounds")
			ab.disabled = loaded or stop != "" or money() < ac
			ab.pressed.connect(func() -> void:
				_row = "rounds"
				_act(buy_rounds()))
			if _row == "rounds":
				_first = ab
			_hook(ab)
			_dress(ab)
			row.add_child(ab)
	var std := Button.new()
	std.text = "Back to standard"
	std.disabled = stop != "" or m.is_stock()
	std.pressed.connect(func() -> void:
		_row = "standard"
		if _sure("standard"):
			_act(strip()))
	_hook(std)
	_dress(std)
	_list.add_child(std)
	_std = std
	if _row == "standard" and not std.disabled:
		_first = std
	_road.text = rolling_text(sp, null if m.is_stock() else m)
	if _first == null:
		_first = _shut
	if _first != null and DisplayServer.get_name() != "headless":
		_first.grab_focus.call_deferred()


func _ride_text(offset: float) -> void:
	if _ride_lbl == null:
		return
	var sp := spec()
	var most := maxf(0.0, sp.ground_clearance() - Mods.MIN_CLEARANCE)
	var t := "Standard" if is_zero_approx(offset) else "%+d mm" % roundi(offset * 1000.0)
	if -offset > most + 0.0005:
		t += "  (this car bottoms out at -%d mm)" % roundi(most * 1000.0)
	_ride_lbl.text = t


## Free overlay: the slider fits as it moves. At the lock-up it only previews until "Set up" is pressed.
func _on_slider(v: float) -> void:
	_ride_text(v)
	if charge:
		var m := state()
		var preview := Mods.from_dict(m.to_dict()) as Mods
		preview.ride_height_offset = v
		_road.text = rolling_text(spec(), preview)
		return
	var err := set_ride(v)
	if err != "" and err != "Already set":
		message = err
	_msg.text = message
	var now := state()
	_road.text = rolling_text(spec(), null if now.is_stock() else now)
	if _std != null and is_instance_valid(_std):
		_std.disabled = can_work() != "" or now.is_stock()


func _act(err: String) -> void:
	_ask = ""
	if err != "":
		message = err
		_ui("error")
	_refresh_ui()


## At the lock-up, taking off something that was paid for needs the same button pressed twice (nothing is
## refunded). True when the change may go ahead; the free overlay never asks.
func _sure(key: String) -> bool:
	if not charge or _ask == key:
		_ask = ""
		return true
	_ask = key
	message = "Nothing is refunded for parts taken off. Press again to do it"
	_refresh_ui()
	return false


func _ui(kind: String) -> void:
	var a = game.get("audio") if game != null else null
	if a != null and is_instance_valid(a) and a.has_method("ui"):
		a.ui(kind)


func _hook(b: BaseButton, kind := "click") -> void:
	if b.has_meta(&"ui_sound"):
		return
	b.set_meta(&"ui_sound", true)
	b.pressed.connect(_ui.bind(kind))
	b.focus_entered.connect(_focus_tick)


func _focus_tick() -> void:
	if Time.get_ticks_msec() >= _quiet_until and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_ui("select")


## One part: its name on the left; on the right a line for its buttons (returned) with a small note under it.
func _part_row(t: String, note: Label) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.text = t
	l.custom_minimum_size = Vector2(120, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(0.35, 0.9, 0.6))
	line.add_child(l)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 0)
	line.add_child(right)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	right.add_child(row)
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", Color(0.72, 0.75, 0.78))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(note)
	_list.add_child(line)
	return row


static var _boxes := {}


## Buttons that look like buttons on the dark panel; the fitted level has a green edge.
static func _dress(b: Button, fitted_one := false) -> void:
	if _boxes.is_empty():
		_boxes["normal"] = _flat(Color(0.2, 0.22, 0.25), Color(0.36, 0.39, 0.43))
		_boxes["hover"] = _flat(Color(0.3, 0.33, 0.37), Color(0.6, 0.64, 0.7))
		_boxes["pressed"] = _flat(Color(0.12, 0.13, 0.15), Color(0.6, 0.64, 0.7))
		_boxes["disabled"] = _flat(Color(0.1, 0.11, 0.12), Color(0.17, 0.18, 0.2))
		_boxes["fitted"] = _flat(Color(0.08, 0.2, 0.13), Color(0.35, 0.9, 0.6))
		_boxes["focus"] = _flat(Color(0, 0, 0, 0), Color(1.0, 0.85, 0.4))
	for k in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(k, _boxes[k])
	b.add_theme_stylebox_override("disabled", _boxes["fitted" if fitted_one else "disabled"])
	b.add_theme_stylebox_override("focus", _boxes["focus"])
	if fitted_one:
		b.add_theme_color_override("font_disabled_color", Color(0.55, 1.0, 0.7))


static func _flat(bg: Color, edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(2)
	s.set_corner_radius_all(5)
	s.content_margin_left = 10.0
	s.content_margin_right = 10.0
	s.content_margin_top = 3.0
	s.content_margin_bottom = 3.0
	return s


## Buttons in the open menu (tests and automation).
func menu_buttons() -> Array:
	var out: Array = []
	if _layer == null:
		return out
	var stack: Array = [_layer]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button and not n.is_queued_for_deletion():
			out.append(n)
		for ch in n.get_children():
			if not ch.is_queued_for_deletion():
				stack.append(ch)
	return out


## The open menu's button with exactly this text, else the first whose text starts with it, or null.
func button(text: String) -> Button:
	var starts: Button = null
	for b in menu_buttons():
		var bt := str((b as Button).text)
		if bt == text:
			return b
		if starts == null and bt.begins_with(text):
			starts = b
	return starts


func ride_slider() -> HSlider:
	return _slider
