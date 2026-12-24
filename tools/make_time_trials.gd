extends SceneTree
## Writes data/time_trials.json (2.1 time trials, scripts/time_trials.gd) from the real road network:
##   godot --headless --path . --script res://tools/make_time_trials.gd
## Each trial is a list of way points on named roads. The sat nav (scripts/nav.gd) routes between them, so the
## line follows the mapped carriageways and obeys the one-way streets; gates are dropped along it every `gap`
## metres, moved off bends, and the last one is the finish. Heights are the LIDAR ground (as tools/probe.gd);
## on the M2 bridge and in the Medway Tunnel the game takes the deck height from the loaded road instead.
## Medal times come from a point-mass lap of the line in the standard Sorrel Vantis (civic): cornering at
## 0.9 g, braking at 8 m/s2, the car's own power, drag and (Blue Bell Hill) the gradient.

const Spec = preload("res://scripts/vehicle_spec.gd")
const OUT := "res://data/time_trials.json"

const DEFS := [
	{"id": "blue_bell_hill", "name": "Blue Bell Hill climb", "suits": "turbo", "gap": 300.0, "grade": true,
		"blurb": "Up the A229 from the foot of the Downs to the summit. A hundred metres of climb: power counts, and a turbo earns its keep.",
		"way": [[-1245.0, 9250.0], [-1876.0, 6450.0]], "roads": ["A229"]},
	{"id": "m2_bridge", "name": "M2 Medway bridge sprint", "suits": "nitrous", "gap": 350.0, "grade": false,
		"blurb": "Coast-bound down the hill and flat out over the river. Top speed and a full bottle.",
		"way": [[-4526.0, 302.0], [-3411.0, 2045.0]], "roads": ["M2"]},
	{"id": "medway_tunnel", "name": "Medway Tunnel run", "suits": "exhaust", "gap": 260.0, "grade": false,
		"blurb": "Vanguard Way, under the river and out along Pier Road. A loud exhaust sounds its best down here.",
		"way": [[-990.0, -1270.0], [1276.6, -772.4]], "roads": ["A289 Vanguard Way", "A289 Medway Tunnel", "A289 Pier Road"]},
	{"id": "chatham_loop", "name": "Chatham one-way loop", "suits": "handling", "gap": 170.0, "grade": false,
		"blurb": "Down The Brook, round by Union Street, back along New Road, under it by New Cut and Railway Street, then Best Street. Tyres, brakes and ride height over power.",
		"way": [[-326.0, 498.0], [-24.0, 1208.0], [-480.0, 850.0], [-324.0, 529.0]],
		"roads": ["A231 The Brook", "A231 Union Street", "A2 New Road", "A2 New Road Avenue", "New Cut", "A230 Railway Street", "A231 Best Street"]},
]

const STEP := 5.0            # m between samples of the line
const BEND_MAX := 0.35       # rad over 20 m: a gate is not put on a bend sharper than this
const LAT_G := 8.8           # m/s2 the lap model corners at
const BRAKE := 8.0
const MEDALS := [1.1, 1.25, 1.5]   # gold, silver, bronze as multiples of the model's lap


func _init() -> void:
	Terrain.setup()
	var nav := Nav.new()
	nav.load_all()
	if not nav.ready:
		print("make_time_trials: no nav data")
		quit(1)
		return
	var out := []
	for def in DEFS:
		var t := build(nav, def)
		if t.is_empty():
			print("make_time_trials: FAILED ", def.id)
			quit(1)
			return
		out.append(t)
		print("%s: %.0f m, %d gates, lap model %.1f s, gold %.1f silver %.1f bronze %.1f" % [t.id, t.length,
			(t.gates as Array).size(), float(t.model_s), float(t.medals.gold), float(t.medals.silver), float(t.medals.bronze)])
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "trials": out}, "\t") + "\n")
	f.close()
	print("wrote ", OUT)
	quit()


static func build(nav: Nav, def: Dictionary) -> Dictionary:
	# the line: routed leg by leg, each leg starting the way the last one ended
	var line := PackedVector2Array()
	var fwd := Vector2.ZERO
	var way: Array = def.way
	for i in range(1, way.size()):
		var a := Vector2(float(way[i - 1][0]), float(way[i - 1][1]))
		var b := Vector2(float(way[i][0]), float(way[i][1]))
		var r: Dictionary = nav.route(a, fwd, b)
		if r.is_empty():
			print("  no route for leg ", i)
			return {}
		var pts: PackedVector2Array = r.pts
		for k in pts.size():
			if line.is_empty() or line[line.size() - 1].distance_to(pts[k]) > 0.05:
				line.append(pts[k])
		fwd = (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized()
	# drop the stub from the way point to its snapped point at either end
	line = _resample(line, STEP)
	var n := line.size()
	if n < 20:
		return {}
	var length := (n - 1) * STEP
	var gap: float = def.gap
	var gates := []
	var count := maxi(2, roundi(length / gap))
	for g in range(1, count + 1):
		var s := length * float(g) / float(count)
		var k := clampi(roundi(s / STEP), 4, n - 1)
		if g < count:
			# off the bends: move along until the line is straight enough either side
			var tries := 0
			while tries < 16 and _bend(line, k) > BEND_MAX:
				k = mini(k + 1, n - 5)
				tries += 1
		gates.append(_gate(nav, line, k))
	var start := _gate(nav, line, 0)
	var model := _lap(line, bool(def.grade))
	return {"id": def.id, "name": def.name, "blurb": def.blurb, "suits": def.suits, "roads": def.roads,
		"length": snappedf(length, 1.0), "start": start, "gates": gates, "model_s": snappedf(model, 0.1),
		"medals": {"gold": snappedf(model * MEDALS[0], 0.5), "silver": snappedf(model * MEDALS[1], 0.5), "bronze": snappedf(model * MEDALS[2], 0.5)},
		"line": _line_out(line)}


## The line at even spacing (so bends and the lap model are easy to work out).
static func _resample(line: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array([line[0]])
	var need := step
	for k in range(1, line.size()):
		var a := line[k - 1]
		var b := line[k]
		var d := a.distance_to(b)
		var at := 0.0
		while d - at >= need:
			at += need
			out.append(a.lerp(b, at / d))
			need = step
		need -= d - at
	return out


static func _dir(line: PackedVector2Array, k: int, reach := 2) -> Vector2:
	var a := line[maxi(k - reach, 0)]
	var b := line[mini(k + reach, line.size() - 1)]
	return (b - a).normalized()


## How far the line turns across sample k (radians between the 20 m before and the 20 m after).
static func _bend(line: PackedVector2Array, k: int) -> float:
	var a := (line[k] - line[maxi(k - 4, 0)]).normalized()
	var b := (line[mini(k + 4, line.size() - 1)] - line[k]).normalized()
	return absf(a.angle_to(b))


static func _gate(nav: Nav, line: PackedVector2Array, k: int) -> Dictionary:
	var p := line[k]
	var d := _dir(line, k)
	var sn: Dictionary = nav.snap(p, d)
	var cls := int(nav.e_cls[sn.e]) if not sn.is_empty() else 3
	return {"x": snappedf(p.x, 0.1), "z": snappedf(p.y, 0.1), "y": snappedf(Terrain.height(p.x, p.y), 0.1),
		"dx": snappedf(d.x, 0.001), "dz": snappedf(d.y, 0.001), "w": 13.0 if cls == 0 else 10.0,
		"road": String(nav.names[nav.e_name[sn.e]]) if not sn.is_empty() else ""}


## Every fourth sample (20 m), for the map and for the "left the route" check: [x, z, x, z, ...] in metres.
static func _line_out(line: PackedVector2Array) -> Array:
	var out := []
	for k in range(0, line.size(), 4):
		out.append(snappedf(line[k].x, 0.1))
		out.append(snappedf(line[k].y, 0.1))
	var last := line[line.size() - 1]
	out.append(snappedf(last.x, 0.1))
	out.append(snappedf(last.y, 0.1))
	return out


## Seconds for a standard civic to cover the line from rest: cornering speed by the line's radius, then a
## forward pass (power, drag, gradient) and a backward pass (braking).
static func _lap(line: PackedVector2Array, grade: bool) -> float:
	var sp: Spec = Spec.for_style("civic") as Spec
	var n := line.size()
	var vmax := PackedFloat32Array()
	vmax.resize(n)
	for k in n:
		var a := line[maxi(k - 3, 0)]
		var b := line[k]
		var c := line[mini(k + 3, n - 1)]
		var ang := absf((b - a).angle_to(c - b))
		var chord := a.distance_to(c)
		var radius := INF if ang < 0.002 else chord / (2.0 * sin(minf(ang, PI * 0.5)))
		vmax[k] = minf(sp.top_speed, sqrt(LAT_G * radius))
	var v := PackedFloat32Array()
	v.resize(n)
	v[0] = 0.0
	for k in range(1, n):
		var u := v[k - 1]
		var acc := minf(sp.launch_a, sp.power_w() / (sp.mass * maxf(u, 1.0))) - sp.drag_c() * u * u / sp.mass - 0.13
		if grade:
			var rise := Terrain.height(line[k].x, line[k].y) - Terrain.height(line[k - 1].x, line[k - 1].y)
			acc -= 9.81 * clampf(rise / STEP, -0.1, 0.1)
		v[k] = minf(vmax[k], sqrt(maxf(u * u + 2.0 * acc * STEP, 0.25)))
	for k in range(n - 2, -1, -1):
		v[k] = minf(v[k], sqrt(v[k + 1] * v[k + 1] + 2.0 * BRAKE * STEP))
	var t := 0.0
	for k in range(1, n):
		t += STEP / maxf((v[k] + v[k - 1]) * 0.5, 0.5)
	return t
