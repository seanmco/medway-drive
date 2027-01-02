extends Control
## The dials while flying (scripts/air.gd): speed with the slow end marked red, a small horizon, height, climb, power and the
## heading, along the bottom in the middle. Words only when something matters: STALL, wreck, damage.

const PlaySettings = preload("res://scripts/play_settings.gd")
const R := 54.0
const GAPS := 122.0

var a: Node3D = null
var cockpit := false                 # seen from the seat: the panel's own dials work, so only one line of words here
var _vsi := 0.0
var _t := 0.0
var _blink := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)      # (the plain preset would keep its size of nothing)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func watch(n: Node3D) -> void:
	a = n
	_vsi = 0.0


func refresh(dt: float) -> void:
	if a == null or not is_instance_valid(a): return
	_vsi = lerpf(_vsi, a.linear_velocity.y, minf(1.0, dt * 4.0))
	_blink += dt
	_t -= dt
	if _t <= 0.0:
		_t = 1.0 / 30.0
		queue_redraw()


func _dial(c: Vector2, words: String) -> void:
	draw_circle(c, R, Color(0.03, 0.04, 0.05, 0.62))
	draw_arc(c, R, 0, TAU, 48, Color(1, 1, 1, 0.35), 2.0, true)
	_words(c + Vector2(0, R * 0.62), words, 11, Color(1, 1, 1, 0.65))


func _words(at: Vector2, s: String, sz: int, col: Color) -> void:
	var f := get_theme_default_font()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string_outline(f, at + Vector2(-w * 0.5, sz * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(0, 0, 0, 0.6))
	draw_string(f, at + Vector2(-w * 0.5, sz * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _needle(c: Vector2, t: float) -> void:
	var ang := deg_to_rad(135.0 + 270.0 * clampf(t, 0.0, 1.0))
	draw_line(c, c + Vector2(cos(ang), sin(ang)) * R * 0.8, Color(1, 0.95, 0.85), 3.0, true)
	draw_circle(c, 4.0, Color(1, 0.95, 0.85))


func _band(c: Vector2, from: float, to: float, col: Color) -> void:
	draw_arc(c, R - 5.0, deg_to_rad(135.0 + 270.0 * from), deg_to_rad(135.0 + 270.0 * to), 24, col, 4.0, true)


func _draw() -> void:
	if a == null or not is_instance_valid(a): return
	var heli: bool = a.is_heli()
	var n := 4
	var y := size.y - R - 22.0
	var x := size.x * 0.5 - GAPS * (n - 1) * 0.5
	if cockpit:
		_line(heli)
		_alarms(heli)
		return
	# speed: the game's own unit
	var c := Vector2(x, y)
	_dial(c, "KM/H" if PlaySettings.kmh else "MPH")
	var full := 75.0
	if not heli:
		var st: float = a.stats().stall
		_band(c, 0.0, st / full, Color(0.9, 0.2, 0.15, 0.9))
		_band(c, st / full, st * 1.18 / full, Color(0.95, 0.75, 0.2, 0.9))
		_band(c, st * 1.18 / full, float(a.stats().top) / full, Color(0.3, 0.8, 0.4, 0.8))
	_needle(c, a.airspeed / full)
	_words(c + Vector2(0, R * 0.32), str(roundi(PlaySettings.speed(a.airspeed))), 18, Color.WHITE)
	# horizon
	c.x += GAPS
	_horizon(c)
	# height over the ground
	c.x += GAPS
	var w := height_words(a.agl)
	_dial(c, "HEIGHT " + w[1])
	_needle(c, a.agl / 900.0)
	_words(c + Vector2(0, R * 0.32), w[0], 18, Color.WHITE)
	# climb
	c.x += GAPS
	w = climb_words(_vsi)
	_dial(c, "CLIMB " + w[1])
	_needle(c, 0.5 + _vsi / 24.0)
	_words(c + Vector2(0, R * 0.32), w[0], 18, Color.WHITE)
	# power at the left, heading over the dials
	var px := x - R - 26.0
	draw_rect(Rect2(px - 7, y - R, 14, R * 2.0), Color(0.03, 0.04, 0.05, 0.62))
	var k: float = a.lever if not heli else a.rpm
	draw_rect(Rect2(px - 5, y + R - 2 - (R * 2.0 - 4) * k, 10, (R * 2.0 - 4) * k), Color(0.95, 0.75, 0.25) if k < 0.97 else Color(0.4, 0.85, 0.45))
	_words(Vector2(px, y + R + 10), "ROTOR" if heli else "POWER", 11, Color(1, 1, 1, 0.7))
	_words(Vector2(size.x * 0.5, y - R - 14), _heading(), 16, Color.WHITE)
	if a.damage >= 1.0:
		_words(Vector2(size.x * 0.5, y - R - 36), "Damage %d%%" % roundi(a.damage), 14, Color(1.0, 0.8, 0.4) if a.damage < 70.0 else Color(1.0, 0.4, 0.3))
	_alarms(heli)


## Height over the ground in the player's units, [number, unit]: feet with miles (to the nearest 10), metres with kilometres.
func height_words(m: float) -> Array:
	m = maxf(m, 0.0)
	return [str(roundi(m)), "m"] if PlaySettings.kmh else [str(snappedi(m * 3.28084, 10)), "ft"]


## Climb, [number with its sign, unit]: feet a minute (to the nearest 50) or metres a second.
func climb_words(ms: float) -> Array:
	var n := roundi(ms) if PlaySettings.kmh else snappedi(ms * 196.85, 50)
	return ["%+d" % n if n != 0 else "0", "m/s" if PlaySettings.kmh else "ft/min"]


func _heading() -> String:
	var f: Vector3 = a.fwd()
	var hd := posmod(roundi(rad_to_deg(atan2(f.x, -f.z))), 360)
	return "%03d°  %s" % [hd, ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][posmod(roundi(hd / 45.0), 8)]]


## In the cockpit: height, climb, power and heading in one line under the panel (the speed is in the corner as ever).
func _line(heli: bool) -> void:
	var h := height_words(a.agl)
	var v := climb_words(_vsi)
	var s := "Height %s %s    Climb %s %s    %s %d%%    %s" % [h[0], h[1], v[0], v[1], "Rotor" if heli else "Power",
		roundi((a.rpm if heli else a.lever) * 100.0), _heading()]
	if a.damage >= 1.0: s += "    Damage %d%%" % roundi(a.damage)
	_words(Vector2(size.x * 0.5, size.y - 24.0), s, 17, Color.WHITE)


## Words only when something matters.
func _alarms(heli: bool) -> void:
	var mid := Vector2(size.x * 0.5, size.y * 0.27)
	if a.wrecked: pass
	elif a.stalled: _words(mid, "STALL: nose down, more power", 30, Color(1.0, 0.3, 0.22))
	elif a.stall_warning and fmod(_blink, 0.5) < 0.32: _words(mid, "TOO SLOW", 26, Color(1.0, 0.75, 0.25))
	elif heli and a.on_ground and a.rpm < 0.85 and a.driver_present: _words(mid, "Rotor starting", 18, Color(1, 1, 1, 0.8))


func _horizon(c: Vector2) -> void:
	var up := deg_to_rad(-90.0)
	var roll: float = a.bank
	var off := clampf(a.pitch / 0.7, -0.85, 0.85)
	# the horizon line cuts the disc; sky over it, ground under it, turned against the bank
	draw_circle(c, R, Color(0.36, 0.25, 0.16, 0.9))
	var d := off * R
	var half := acos(clampf(-d / R, -1.0, 1.0))
	var pts := PackedVector2Array()
	for i in 33:
		var an := up + roll + lerpf(-half, half, i / 32.0)
		pts.append(c + Vector2(cos(an), sin(an)) * R)
	if half > 0.05: draw_colored_polygon(pts, Color(0.25, 0.5, 0.75, 0.95))
	draw_line(pts[0], pts[32], Color.WHITE, 2.0, true)
	draw_arc(c, R, 0, TAU, 48, Color(1, 1, 1, 0.35), 2.0, true)
	draw_line(c + Vector2(-R * 0.6, 0), c + Vector2(-R * 0.2, 0), Color(1.0, 0.75, 0.2), 3.0)
	draw_line(c + Vector2(R * 0.2, 0), c + Vector2(R * 0.6, 0), Color(1.0, 0.75, 0.2), 3.0)
	draw_circle(c, 3.0, Color(1.0, 0.75, 0.2))
