extends RefCounted
## A computer driver for one kart (2.8.0). It drives the same kart as the player with the same pedals and wheel: no extra grip,
## no extra power, no catching up. It follows the quick line of the circuit (kart_track.gd racing_line) at the speeds that its
## skill lets it take, goes round slower karts on the side with more room, leaves room for one beside it, and never aims at
## another. Now and then it makes a small mistake: brakes late, or turns in wide.

const Kart = preload("res://scripts/karts/kart.gd")
const Track = preload("res://scripts/karts/kart_track.gd")

## grip: share of the kart's cornering it uses, brake: of its brakes, drive: of its engine out of bends, slip: s between mistakes,
## wake: s to see the green light.
const SKILLS := [
	{"name": "Easy", "grip": 0.62, "brake": 0.55, "drive": 0.86, "slip": 13.0, "wake": 0.55},
	{"name": "Medium", "grip": 0.76, "brake": 0.70, "drive": 0.95, "slip": 20.0, "wake": 0.38},
	{"name": "Hard", "grip": 0.90, "brake": 0.85, "drive": 1.0, "slip": 32.0, "wake": 0.25},
]
const WIDE := 1.55            # m between the middles of two karts side by side
const GETS_ON := 4.0          # m along the track that he must gain in NOWHERE seconds, else he is put back
const NOWHERE := 6.0
const LONG := 2.3             # m between their middles nose to tail

static var _lines := {}       # track id -> racing line
var kart: Kart = null
var track: Track = null
var skill := {}
var line: PackedFloat32Array
var pace: PackedFloat32Array
var off := 0.0                # m from the quick line it is keeping now (going round somebody)
var hold_s := 0.0             # hold still for so long (the green light)
var stuck := 0.0
var slip_t := 0.0             # a mistake is going on
var slip_kind := 0
var mistakes := 0
var cool := false             # after the flag: slowly
var _next_slip := 0.0
var _rng := RandomNumberGenerator.new()
var _back_t := 0.0
var _mark := INF              # the furthest he has got (s), and how long ago
var _mark_t := 0.0


func setup(k: Kart, t: Track, level: int, seed_no: int) -> void:
	kart = k
	track = t
	_rng.seed = seed_no
	skill = (SKILLS[clampi(level, 0, SKILLS.size() - 1)] as Dictionary).duplicate()
	var form := _rng.randf_range(-0.075, 0.03)      # nobody is exactly as good as the next
	skill.grip += form
	skill.brake += form
	if not _lines.has(t.id + str(t.length)): _lines[t.id + str(t.length)] = t.racing_line(0.95)
	line = _lines[t.id + str(t.length)]
	var sp := k.spec
	pace = t.speeds(line, sp.front_slip * 9.8 * 0.80 * skill.grip, sp.brake_a * skill.brake,
		func(v: float) -> float: return (sp.push_at(v) - sp.drag_c() * v * v) / sp.mass - sp.roll_a, sp.top_speed)
	_next_slip = _rng.randf_range(0.5, 1.5) * skill.slip


func reset() -> void:
	off = 0.0
	stuck = 0.0
	slip_t = 0.0
	cool = false
	_mark = INF
	_mark_t = 0.0
	_back_t = 0.0


## The seconds its own plan needs for a lap.
func plan_time() -> float:
	return track.time_of(line, pace)


func _at(a: PackedFloat32Array, s: float) -> float:
	var f := track.ring(s) / track.step
	var i := int(f) % a.size()
	return lerpf(a[i], a[(i + 1) % a.size()], f - int(f))


## One tick. where: the kart's place (kart_track.gd find); others: [[place, velocity along the track], ...] of every other kart.
func drive(dt: float, where: Dictionary, others: Array) -> void:
	if hold_s > 0.0:
		hold_s -= dt
		kart.throttle_in = 0.0
		kart.brake_in = 0.0
		return
	var s: float = where.s
	var v := kart.linear_velocity.dot(kart.fwd())
	var here: float = where.off
	var limit := INF
	# mistakes: small ones, and not in the first seconds of a race
	_next_slip -= dt
	slip_t = maxf(0.0, slip_t - dt)
	if _next_slip <= 0.0:
		_next_slip = _rng.randf_range(0.6, 1.4) * skill.slip
		slip_t = _rng.randf_range(0.5, 1.0)
		slip_kind = _rng.randi() % 2
		mistakes += 1

	# who is in the way
	var go := 0.0                 # m from the quick line that would be right now
	var side := 0.0
	var look := clampf(v * 0.7, 3.0, 11.0)
	var chase := false            # close behind somebody: he tries a little harder (within the grip that he otherwise leaves unused)
	for o in others:
		var ow: Dictionary = o[0]
		var ds := track.ahead(s, ow.s)
		var dv: float = v - float(o[1])
		var gap_off: float = float(ow.off) - here
		if ds > 0.0 and ds < look + LONG and (dv > -0.4 or ds < 4.0):
			# ahead of him and no quicker: which side has more room past him?
			chase = true
			var h := track.half_at(ow.s) - 0.75
			var room_l: float = h - (float(ow.off) + WIDE)
			var room_r: float = (float(ow.off) - WIDE) + h
			var pick := 1.0 if room_l > room_r else -1.0
			if absf(gap_off) > 0.9: pick = -signf(gap_off)          # half beside him already: stay on that side
			if (room_l if pick > 0.0 else room_r) > -0.15:
				var want: float = float(ow.off) + pick * (WIDE + 0.1) - _at(line, ow.s)
				if absf(want) > absf(go) or side == 0.0:
					# only if the quick line would run into him
					if absf(_at(line, ow.s) + off - float(ow.off)) < WIDE or absf(gap_off) < WIDE:
						go = want
						side = pick
			if absf(gap_off) < WIDE - 0.25:
				# straight behind: never faster than lets him stop closing before he touches
				var free := maxf(ds - LONG, 0.0)
				limit = minf(limit, float(o[1]) + sqrt(2.0 * 2.2 * free) * 0.75)
		if absf(ds) < LONG + 0.3 and absf(gap_off) < WIDE + 0.35:
			# side by side: leave him his room, and lift if there is none
			var away := -signf(gap_off) if absf(gap_off) > 0.05 else 1.0
			var want: float = float(ow.off) + away * (WIDE + 0.25) - _at(line, s)
			go = want
			side = away
			if absf(here) > track.half_at(s) - 0.7 and ds > -0.4: limit = minf(limit, float(o[1]) - 0.6)
	off = move_toward(off, go, dt * (2.6 if side != 0.0 else 1.1))

	# where to steer: a point ahead on that line, inside the track
	var reach := 2.2 + v * 0.30
	var t := s + reach
	var e := track.half_at(t) - 0.85
	var aim_off := clampf(_at(line, t) + off, -e, e)
	if slip_t > 0.0 and slip_kind == 1: aim_off = clampf(aim_off - signf(_at(line, t)) * 1.3, -e, e)
	var aim := kart.global_transform.affine_inverse() * track.at(t, aim_off)
	var d2 := maxf(aim.x * aim.x + aim.z * aim.z, 1.0)
	var bend := 2.0 * aim.x / d2
	var steer := atan(kart.spec.wheelbase() * bend)
	# pure pursuit asks for an angle; the kart takes a share of what its tyres allow at this speed
	var lim := minf(deg_to_rad(kart.spec.lock_deg), atan(kart.spec.wheelbase() * kart.spec.hold_a / maxf(v * v, 1.0)) * 1.12)
	kart.steer_in = clampf(steer / maxf(lim, 0.01) * 1.08, -1.0, 1.0)

	# how fast: the plan a little ahead, slower where he is off the quick line in a bend
	var plan := minf(_at(pace, s + v * 0.12), _at(pace, s + v * 0.3) + 0.6)
	var miss := absf(here - _at(line, s))
	if chase: plan *= 1.045
	plan *= 1.0 - clampf(miss * 0.035, 0.0, 0.14) * (0.35 if side != 0.0 else 1.0) * (1.0 if plan < kart.spec.top_speed * 0.92 else 0.0)
	if slip_t > 0.0 and slip_kind == 0: plan *= 1.09
	if cool: plan = minf(plan * 0.6, 8.0)
	plan = minf(plan, limit)
	if aim.z < 0.0: plan = minf(plan, 3.0)
	var dv := plan - v
	kart.throttle_in = clampf(dv * 1.4 + 0.25, 0.0, 1.0) * (1.0 if v > 14.0 or dv > 3.0 else float(skill.drive))
	kart.brake_in = clampf(-dv * 0.55 - 0.12, 0.0, 1.0)
	if kart.brake_in > 0.0: kart.throttle_in = 0.0

	# against a wall or another kart: back off, steer the other way; after that it is put back like anybody else
	if _back_t > 0.0:
		_back_t -= dt
		kart.throttle_in = 0.0
		kart.brake_in = 1.0
		kart.steer_in = -kart.steer_in
	stuck = stuck + dt if absf(v) < 0.7 and plan > 2.0 else maxf(0.0, stuck - dt * 2.0)
	if stuck > 1.5 and _back_t <= 0.0 and stuck < 4.0:
		_back_t = 1.0
		stuck = 2.6
	# to and fro at a tyre wall or on a bank is no way on either: `stuck` never fills up there, each reversing empties it again
	_mark_t += dt
	if not is_finite(_mark) or track.ahead(_mark, s) > GETS_ON:
		_mark = s
		_mark_t = 0.0
	if stuck > 5.0 or _mark_t > NOWHERE:
		stuck = 0.0
		_mark = INF
		_mark_t = 0.0
		kart.put_back.emit(kart)
