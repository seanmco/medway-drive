class_name VehicleModState
extends Resource
## What has been fitted to one owned car (2.1): ride height, turbo, nitrous, tyres, brakes, exhaust, remap.
## The player's car takes one with car.set_mods(state); traffic cars never have one. It is saved per owned car
## as a plain Dictionary: to_dict() / from_dict().
## Use from other scripts with:  const Mods = preload("res://scripts/vehicle_mods.gd")
##
## Ride height is in metres from standard: -0.18 (slammed) to +0.05 (raised). A car can only come down until
## MIN_CLEARANCE is left under its sills, so most cars bottom out before -0.18: drop(spec) is what the car
## really gets. Lower means shorter, stiffer suspension (less roll, the body and its weight sit lower) and
## negative camber, and sills that scrape on humps and kerbs.

const BoostModel = preload("res://scripts/boost.gd")

const RIDE_MIN := -0.18
const RIDE_MAX := 0.05
const MIN_CLEARANCE := 0.03        # m left under the sills at the lowest setting
const STIFFEN_PER_M := 9.0         # spring rate grows by this share per metre dropped
const DAMP_PER_M := 6.0            # and the dampers by this
const SOFTEN_PER_M := 2.0          # raised: softer by this share per metre
const CAMBER_MAX_DEG := 4.5        # negative camber at a 0.18 m drop
const TURBO_MAX := 3
const MAX_LEVEL := {"tyres": 3, "brakes": 3, "exhaust": 3, "remap": 2}
const TYRE_GRIP := [1.0, 1.05, 1.1, 1.16]
const BRAKE_FORCE := [1.0, 1.1, 1.2, 1.3]
const EXHAUST_POWER := [1.0, 1.01, 1.02, 1.03]
const EXHAUST_LOUD := [0.0, 0.35, 0.7, 1.0]
const REMAP_POWER := [1.0, 1.06, 1.1]
## Bottle sizes (seconds of flow) and shot strengths (kW at the road) the tuning bay can offer.
const NOS_BOTTLES := [0.0, 8.0, 14.0, 20.0]
const NOS_SHOTS := [35.0, 55.0, 75.0]

@export_range(-0.18, 0.05, 0.005) var ride_height_offset := 0.0
@export_range(0, 3) var turbo_stage := 0
@export var nos_capacity := 0.0        ## seconds of flow in a full bottle; 0: no nitrous fitted
@export var nos_remaining := 0.0
@export var nos_shot_kw := 55.0
@export_range(0, 3) var tyres := 0
@export_range(0, 3) var brakes := 0
@export_range(0, 3) var exhaust := 0
@export_range(0, 2) var remap := 0
## Car weapons (scripts/car_weapons.gd, its state Dictionary); {} with none. The car's CarWeapons node uses this very
## Dictionary while the state is fitted, so the rounds left are saved with the car.
var weapons := {}


## Clamp everything into range (after loading, or after a menu changed a field).
func sanitise() -> void:
	# a NaN passes straight through clampf(), and from here it would reach the suspension and the drive
	if not is_finite(ride_height_offset):
		ride_height_offset = 0.0
	if not is_finite(nos_capacity):
		nos_capacity = 0.0
	if not is_finite(nos_remaining):
		nos_remaining = 0.0
	if not is_finite(nos_shot_kw):
		nos_shot_kw = 55.0
	ride_height_offset = clampf(ride_height_offset, RIDE_MIN, RIDE_MAX)
	turbo_stage = clampi(turbo_stage, 0, TURBO_MAX)
	nos_capacity = clampf(nos_capacity, 0.0, 60.0)
	nos_remaining = clampf(nos_remaining, 0.0, nos_capacity)
	nos_shot_kw = clampf(nos_shot_kw, 0.0, 150.0)
	tyres = clampi(tyres, 0, int(MAX_LEVEL.tyres))
	brakes = clampi(brakes, 0, int(MAX_LEVEL.brakes))
	exhaust = clampi(exhaust, 0, int(MAX_LEVEL.exhaust))
	remap = clampi(remap, 0, int(MAX_LEVEL.remap))
	if not weapons.is_empty():
		# loaded when needed: car_weapons.gd names Car, which preloads this script
		var guns: GDScript = load("res://scripts/car_weapons.gd")
		weapons = guns.sanitised(weapons)
		if guns.is_stock_state(weapons):
			weapons = {}


func is_stock() -> bool:
	return ride_height_offset == 0.0 and turbo_stage == 0 and nos_capacity == 0.0 and tyres == 0 \
		and brakes == 0 and exhaust == 0 and remap == 0 and weapons.is_empty()


## For the save file (JSON-safe: numbers only).
func to_dict() -> Dictionary:
	var d := {"ride": ride_height_offset, "turbo": turbo_stage, "nos_cap": nos_capacity, "nos_left": nos_remaining,
		"nos_shot": nos_shot_kw, "tyres": tyres, "brakes": brakes, "exhaust": exhaust, "remap": remap}
	if not weapons.is_empty():
		d["weapons"] = weapons.duplicate()
	return d


## From a saved Dictionary (missing or wrong-typed keys give the stock value; JSON's floats are fine).
static func from_dict(d: Dictionary) -> Resource:
	var m: Resource = (load("res://scripts/vehicle_mods.gd") as GDScript).new()
	m.ride_height_offset = _num(d, "ride", 0.0)
	m.turbo_stage = int(_num(d, "turbo", 0.0))
	m.nos_capacity = _num(d, "nos_cap", 0.0)
	m.nos_remaining = _num(d, "nos_left", 0.0)
	m.nos_shot_kw = _num(d, "nos_shot", 55.0)
	m.tyres = int(_num(d, "tyres", 0.0))
	m.brakes = int(_num(d, "brakes", 0.0))
	m.exhaust = int(_num(d, "exhaust", 0.0))
	m.remap = int(_num(d, "remap", 0.0))
	if d.get("weapons") is Dictionary:
		m.weapons = (d.weapons as Dictionary).duplicate()
	m.sanitise()
	return m


static func _num(d: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = d.get(key, fallback)
	if v is float or v is int:
		return float(v) if is_finite(float(v)) else fallback
	return fallback


# ---------- ride height ----------

## How far this car's body really comes down, metres (negative: raised). Never below MIN_CLEARANCE under the sills.
func drop(spec: Resource) -> float:
	var most := maxf(0.0, float(spec.call("ground_clearance")) - MIN_CLEARANCE)
	return clampf(-ride_height_offset, -RIDE_MAX, minf(-RIDE_MIN, most))


func stiffness_mul(spec: Resource) -> float:
	var d := drop(spec)
	return 1.0 + d * (STIFFEN_PER_M if d > 0.0 else SOFTEN_PER_M)


func damping_mul(spec: Resource) -> float:
	var d := drop(spec)
	return 1.0 + d * (DAMP_PER_M if d > 0.0 else SOFTEN_PER_M)


## Wheel camber for the model, degrees (negative: the tops lean in).
func camber_deg(spec: Resource) -> float:
	return -CAMBER_MAX_DEG * maxf(drop(spec), 0.0) / -RIDE_MIN


# ---------- power, grip, brakes, sound ----------

func grip_mul() -> float:
	return float(TYRE_GRIP[clampi(tyres, 0, 3)])


func brake_mul() -> float:
	return float(BRAKE_FORCE[clampi(brakes, 0, 3)])


## Power from the exhaust and remap alone (always there, on or off boost).
func base_power_mul() -> float:
	return float(EXHAUST_POWER[clampi(exhaust, 0, 3)]) * float(REMAP_POWER[clampi(remap, 0, 2)])


## Power at full boost against the standard car (nitrous not counted).
func peak_power_mul() -> float:
	return base_power_mul() * BoostModel.peak_mul(turbo_stage)


## For the rolling road: flywheel kW at full boost.
func peak_power_kw(spec: Resource) -> float:
	return float(spec.get("power_kw")) * peak_power_mul()


## Top speed the power gives (drag grows with the cube of speed), m/s.
func top_speed(spec: Resource) -> float:
	return float(spec.get("top_speed")) * pow(peak_power_mul(), 1.0 / 3.0)


## Exhaust for the audio: 0 standard .. 1 straight-through. Loudness and tone (rasp) move together.
func exhaust_loudness() -> float:
	return float(EXHAUST_LOUD[clampi(exhaust, 0, 3)])


func exhaust_tone() -> float:
	return float(EXHAUST_LOUD[clampi(exhaust, 0, 3)])


# ---------- nitrous ----------

func has_nos() -> bool:
	return nos_capacity > 0.0


func nos_fraction() -> float:
	return nos_remaining / nos_capacity if nos_capacity > 0.0 else 0.0


## Fill the bottle; returns the seconds of gas added (0..nos_capacity), for the lock-up to charge by.
## On the car being driven use car.nos_refill(), which also fills the live bottle.
func nos_refill() -> float:
	var added := maxf(0.0, nos_capacity - nos_remaining)
	nos_remaining = nos_capacity
	return added
