class_name Boost
extends RefCounted
## Turbo and nitrous model for the player's car (2.1). scripts/car.gd makes one only when the car's mods
## (scripts/vehicle_mods.gd) fit a turbo or a bottle, and calls step() once a physics tick; traffic never has one.
## Use from other scripts with:  const BoostModel = preload("res://scripts/boost.gd")
##
## Turbo: boost pressure builds towards the stage's full pressure once the engine is in the turbo's rev band and
## the throttle is down, on a time constant that grows with the stage (a bigger turbo lags more and gives
## more). mul is what the engine's power is multiplied by: a little under 1 off boost (a turbo engine is lazier
## until it spools), up to 1 + GAIN at full boost. Lifting off dumps the pressure and sends blow_off.
## Heat: a stage 3 turbo on a small engine heats up while it holds high boost; at 1.0 the engine protects itself
## (power cut, boost held low) for as long as the driver keeps the throttle down; backed off, it cools, and
## below COOL_CLEAR the cut ends.
## Nitrous: while the button is held with the throttle down, nos_w extra watts go to the driven wheels and the
## bottle drains one second of capacity a second. A press with the throttle up is a purge (a hiss, a little gas).
## step() allocates nothing; signals are sent only when something changes.

signal whistle(level: float)          ## turbo whistle loudness 0..1, sent when it moves by WHISTLE_STEP
signal blow_off(strength: float)      ## 0..1: the driver lifted with this share of full boost in the pipes
signal overheated(on: bool)           ## the engine has cut power to protect itself / has recovered
signal nos_flame(on: bool)            ## nitrous flowing (exhaust flame on / off)
signal nos_purge()                    ## a purge puff
signal nos_empty()                    ## the bottle ran out

## By turbo stage 0..3.
const PSI := [0.0, 7.0, 12.0, 18.0]             # full boost pressure
const GAIN := [0.0, 0.22, 0.42, 0.68]           # power added at full boost
const OFF_BOOST := [1.0, 0.98, 0.95, 0.91]      # power off boost
const SPOOL_TAU := [0.1, 0.2, 0.42, 0.75]       # s: time constant of the spool
const RPM_ON := [0.0, 0.26, 0.34, 0.44]         # share of redline where boost starts to build
const RPM_FULL := [0.0, 0.46, 0.58, 0.72]       # share of redline where the turbo can make full boost
const DUMP_TAU := 0.1                           # s: how fast pressure falls on lifting off
const BLOW_OFF_MIN := 0.35                      # share of full boost needed for a blow-off
const THR_HOLD := 0.2                           # s the throttle takes to count as fully lifted (pad triggers)
const WHISTLE_STEP := 0.05

const HEAT_ON := 0.75          # share of full boost above which a hot set-up heats
const HEAT_UP_T := 14.0        # s at high boost from cold to the cut
const COOL_T := 7.0            # s to cool fully; in the cut it only cools with the throttle backed off
const COOL_THROTTLE := 0.5     # "backed off" is below this
const COOL_CLEAR := 0.5        # heat below which the cut ends
const CUT_POWER := 0.55        # power in the cut
const CUT_BOOST := 0.3         # share of full boost the wastegate allows in the cut

const NOS_THROTTLE := 0.5      # throttle needed for the nitrous to flow
const PURGE_COST := 0.25       # s of bottle a purge uses

var stage := 0
var runs_hot := false          # stage 3 on a small engine
var psi := 0.0
var mul := 1.0                 # multiply the engine's power by this
var heat := 0.0                # 0..1
var cut := false               # overheated: power cut until it cools
var whistle_level := 0.0

var nos_capacity := 0.0        # s of flow in a full bottle (0: none fitted)
var nos_remaining := 0.0
var nos_shot_w := 0.0          # watts at the road while flowing
var nos_w := 0.0               # watts being added this tick
var nos_active := false

var _whistle_sent := 0.0
var _thr_prev := 0.0
var _nos_prev := false


func setup(turbo_stage: int, small_engine: bool, bottle_s: float, remaining_s: float, shot_kw: float) -> void:
	stage = clampi(turbo_stage, 0, 3)
	runs_hot = stage >= 3 and small_engine
	# (a NaN passes straight through maxf() and clampf())
	nos_capacity = maxf(bottle_s, 0.0) if is_finite(bottle_s) else 0.0
	nos_remaining = clampf(remaining_s, 0.0, nos_capacity) if is_finite(remaining_s) else 0.0
	nos_shot_w = maxf(shot_kw, 0.0) * 1000.0 if is_finite(shot_kw) else 0.0
	reset()


## Cold and off boost (a new start, a repair).
func reset() -> void:
	psi = 0.0
	mul = float(OFF_BOOST[stage])
	heat = 0.0
	if cut:
		cut = false
		overheated.emit(false)
	if nos_active:
		nos_active = false
		nos_flame.emit(false)
	nos_w = 0.0
	whistle_level = 0.0
	_thr_prev = 0.0
	_nos_prev = false
	if _whistle_sent != 0.0:
		_whistle_sent = 0.0
		whistle.emit(0.0)


static func max_psi(turbo_stage: int) -> float:
	return float(PSI[clampi(turbo_stage, 0, 3)])


## Power multiplier at full boost.
static func peak_mul(turbo_stage: int) -> float:
	return 1.0 + float(GAIN[clampi(turbo_stage, 0, 3)])


## Seconds from flooring it in the rev band to 95% of full boost.
static func spool_time(turbo_stage: int) -> float:
	return 3.0 * float(SPOOL_TAU[clampi(turbo_stage, 0, 3)]) if turbo_stage > 0 else 0.0


func nos_fraction() -> float:
	return nos_remaining / nos_capacity if nos_capacity > 0.0 else 0.0


## Fill the bottle; returns the seconds of gas added (the lock-up charges by it).
func nos_refill() -> float:
	var added := nos_capacity - nos_remaining
	nos_remaining = nos_capacity
	return added


## One physics tick. rpm_frac: engine speed as a share of the redline; throttle 0..1; nos_pressed: the button.
func step(rpm_frac: float, throttle: float, nos_pressed: bool, dt: float) -> void:
	# a bad number from outside must not get into the pressure or the bottle (it would never leave)
	if not is_finite(rpm_frac):
		rpm_frac = 0.0
	throttle = clampf(throttle, 0.0, 1.0) if is_finite(throttle) else 0.0
	dt = clampf(dt, 0.0, 0.25) if is_finite(dt) else 0.0
	# the throttle "was down" for THR_HOLD s after it starts to come up, so a pad trigger let go over a few
	# ticks still counts as lifting off (a key goes from 1 to 0 in one)
	_thr_prev = maxf(throttle, _thr_prev - dt / THR_HOLD)
	if stage > 0:
		var full: float = PSI[stage]
		var band := smoothstep(float(RPM_ON[stage]), float(RPM_FULL[stage]), rpm_frac)
		var target := full * band * throttle
		if cut:
			target = minf(target, full * CUT_BOOST)
		if target >= psi:
			psi += (target - psi) * (1.0 - exp(-dt / float(SPOOL_TAU[stage])))
		else:
			if _thr_prev > 0.3 and throttle < 0.1 and psi > full * BLOW_OFF_MIN:
				_thr_prev = throttle          # once per lift
				blow_off.emit(psi / full)
			psi += (target - psi) * (1.0 - exp(-dt / DUMP_TAU))
		psi = clampf(psi, 0.0, full)
		var share := psi / full
		mul = float(OFF_BOOST[stage]) + (1.0 + float(GAIN[stage]) - float(OFF_BOOST[stage])) * share
		if runs_hot:
			if share > HEAT_ON and not cut:
				heat = minf(1.0, heat + dt / HEAT_UP_T)
				if heat >= 1.0:
					cut = true
					overheated.emit(true)
			else:
				if not (cut and throttle > COOL_THROTTLE):
					heat = maxf(0.0, heat - dt / COOL_T)
				if cut and heat < COOL_CLEAR:
					cut = false
					overheated.emit(false)
			if cut:
				mul *= CUT_POWER
		whistle_level = share * (0.35 + 0.65 * clampf(rpm_frac, 0.0, 1.0))
		if absf(whistle_level - _whistle_sent) >= WHISTLE_STEP or (whistle_level < 0.01 and _whistle_sent != 0.0):
			_whistle_sent = whistle_level if whistle_level >= 0.01 else 0.0
			whistle.emit(_whistle_sent)
	# nitrous
	if nos_capacity > 0.0:
		var flow := nos_pressed and throttle > NOS_THROTTLE and nos_remaining > 0.0
		if nos_pressed and not _nos_prev and throttle <= NOS_THROTTLE and nos_remaining > 0.0:
			nos_remaining = maxf(0.0, nos_remaining - PURGE_COST)
			nos_purge.emit()
		if flow:
			nos_remaining = maxf(0.0, nos_remaining - dt)
			if nos_remaining <= 0.0:
				flow = false
				nos_empty.emit()
		if flow != nos_active:
			nos_active = flow
			nos_flame.emit(flow)
		nos_w = nos_shot_w if flow else 0.0
	_nos_prev = nos_pressed
