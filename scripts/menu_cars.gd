extends RefCounted
## What the car screen says about each car, all of it worked out from data/cars/<style>.tres (scripts/vehicle_spec.gd).
## Nothing is typed in here. The bars run from empty to full across the cars that can be chosen:
##   Speed         the car's top speed against the fastest car's (half as fast = half a bar)
##   Acceleration  0 to 60 mph worked out from launch_a, power, weight and drag as car.gd uses them; the quickest car's
##                 time against this one's (twice the time = half a bar)
##   Grip          the spec's grip, from the least grippy car (an eighth of a bar) to the most (full)
##   Weight        the car's mass against the heaviest car's

const Spec = preload("res://scripts/vehicle_spec.gd")
const MPH := 2.23694
const PlaySettings = preload("res://scripts/play_settings.gd")

static var _all := {}


## The cars on offer, in the order of the lock-up's prices (cheapest first): the list main.gd's own picker has.
static func styles() -> Array:
	var out := []
	for k in CarModel.STYLES:
		if k != "hatch" and not CarModel.STYLES[k].get("unlisted", false):
			out.append(k)
	out.sort_custom(func(a, b) -> bool: return Spec.for_style(a).price < Spec.for_style(b).price)
	return out


static func name_of(style: String) -> String:
	return String(Spec.for_style(style).display_name)


static func class_of(style: String) -> String:
	return _sentence(String(Spec.for_style(style).car_class))


static func _sentence(t: String) -> String:
	t = t.replace("_", " ")
	if t.to_upper() == "SUV": return "SUV"
	return t.left(1).to_upper() + t.substr(1)


## Seconds from rest to 60 mph: the tyres' limit, the engine's power at the road, and the air.
static func to_sixty(sp: Spec, upto := 60.0 / MPH) -> float:
	var v := 0.1
	var t := 0.0
	while v < upto and t < 60.0:
		var a := minf(sp.launch_a, sp.power_w() / (sp.mass * v)) - sp.drag_c() * v * v / sp.mass
		v += maxf(a, 0.05) * 0.02
		t += 0.02
	return t


## [[label, 0..1, value in words], ...] for a style.
static func bars(style: String) -> Array:
	if _all.is_empty():
		var top := 0.0; var quick := INF; var lo := INF; var hi := 0.0; var heavy := 0.0
		for k in styles():
			var c: Spec = Spec.for_style(k)
			top = maxf(top, c.top_speed)
			quick = minf(quick, to_sixty(c))
			lo = minf(lo, c.grip)
			hi = maxf(hi, c.grip)
			heavy = maxf(heavy, c.mass)
		_all = {"top": top, "quick": quick, "lo": lo, "hi": hi, "heavy": heavy}
	var sp: Spec = Spec.for_style(style)
	var t60 := to_sixty(sp)
	return [
		["Speed", sp.top_speed / _all.top, "%d %s" % [roundi(PlaySettings.from_mph(sp.top_speed * MPH)), PlaySettings.unit()]],
		["Acceleration", _all.quick / t60, "0 to 100 in %.1f s" % to_sixty(sp, 100.0 / 3.6) if PlaySettings.kmh else "0 to 60 in %.1f s" % t60],
		["Grip", 0.125 + 0.875 * (sp.grip - _all.lo) / maxf(_all.hi - _all.lo, 0.01), "%d%%" % roundi(sp.grip * 100.0)],
		["Weight", sp.mass / _all.heavy, "%d kg" % roundi(sp.mass)],
	]