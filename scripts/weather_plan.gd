extends RefCounted
## When it rains: one kind of weather after another, by chance. Everything the owner may want to change is up here.
## Dry about three quarters of the time. All times are real minutes at the wheel; menus and pauses do not count.
const DRY := Vector2(12.0, 36.0)          # a dry time lasts from .. to ..
const WET := Vector2(4.0, 12.0)           # a time of rain lasts from .. to ..
const FIRST_DRY := 5.0                    # at the start of a game it stays dry at least this long
const PART := Vector2(4.0, 9.0)           # in a dry time clear and cloudy take turns this often
const CLOUDY := 0.45                      # share of the dry parts that are cloudy
const KINDS := {"light rain": 0.45, "rain": 0.40, "heavy rain": 0.15}      # how likely each is; must add up to 1
const TURNS := 0.5                        # chance that rain of over 6 minutes gets one step stronger or weaker half way
const RAIN := {"clear": 0.0, "cloudy": 0.0, "light rain": 0.3, "rain": 0.6, "heavy rain": 1.0}      # strength
const GREY := {"clear": 0.0, "cloudy": 0.62, "light rain": 0.85, "rain": 1.0, "heavy rain": 1.0}    # how grey the sky is

var kind := "clear"
var left := 0.0                           # s until the next change
var dry_left := 0.0                       # s of this dry time after the present part
var dry := false                          # the player wants no rain: one dry time after another
var rng := RandomNumberGenerator.new()
var _turn := 0.0                          # s of the second half of this rain, 0 if it stays as it is


## Clear at first. seed 0: another weather every time
func start(seed_: int) -> void:
	if seed_ != 0: rng.seed = seed_
	else: rng.randomize()
	dry_left = 60.0 * rng.randf_range(FIRST_DRY, DRY.y)
	_turn = 0.0
	_dry_part()
	kind = "clear"


## True when the weather has just changed.
func tick(dt: float) -> bool:
	left -= dt
	if left > 0.0: return false
	if RAIN[kind] <= 0.0:
		if dry_left > 1.0: _dry_part()
		elif dry: _dry_time()
		else: _rain()
	elif _turn > 0.0:
		left = _turn
		_turn = 0.0
		kind = {"light rain": "rain", "rain": "light rain" if rng.randf() < 0.7 else "heavy rain", "heavy rain": "rain"}[kind]
	else:
		_dry_time()
	return true


## A time of rain ends now. False if there is none.
func end_rain() -> bool:
	if RAIN[kind] <= 0.0: return false
	_turn = 0.0
	_dry_time()
	return true


func _dry_time() -> void:
	dry_left = 60.0 * rng.randf_range(DRY.x, DRY.y)
	_dry_part()


func _dry_part() -> void:
	var t := minf(60.0 * rng.randf_range(PART.x, PART.y), dry_left)
	if dry_left - t < 60.0 * PART.x * 0.5: t = dry_left
	left = t
	dry_left -= t
	kind = "cloudy" if rng.randf() < CLOUDY else "clear"


func _rain() -> void:
	var t := 60.0 * rng.randf_range(WET.x, WET.y)
	_turn = t * 0.5 if t > 360.0 and rng.randf() < TURNS else 0.0
	left = t - _turn
	var x := rng.randf()
	for k in KINDS:
		kind = k
		x -= KINDS[k]
		if x < 0.0: break


func to_save() -> Dictionary: return {"kind": kind, "left": left, "dry_left": dry_left, "turn": _turn}


func from_save(d: Dictionary) -> bool:
	if not RAIN.has(d.get("kind", "")): return false
	kind = d.kind
	left = clampf(float(d.left), 1.0, 60.0 * DRY.y)
	dry_left = clampf(float(d.dry_left), 0.0, 60.0 * DRY.y)
	_turn = clampf(float(d.turn), 0.0, 60.0 * WET.y)
	return true
