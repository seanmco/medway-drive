extends Control
## Boost gauge and nitrous bar for the driving HUD (plan 2.1). A round gauge with a needle for the turbo's
## pressure (full scale is the fitted stage's full boost), an amber-to-red arc for engine heat with HOT / CUT
## when a stage 3 turbo cooks a small engine, and beside it a bar for the nitrous left in the bottle that
## lights up while the gas is flowing. It shows only what the car has: no turbo, no gauge; no bottle, no bar;
## neither (every standard car), nothing at all.
##
## ======================================== INTEGRATION (main.gd) ========================================
## Exact lines are in docs/INTEGRATE_2_1.md ("Chain: tuning, HUD and street events"). In short, in the HUD
## builder after the "mph" label:
##       boost_hud = BoostHud.new()
##       boost_hud.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
##       boost_hud.offset_left = -560; boost_hud.offset_top = -168; boost_hud.offset_right = -320; boost_hud.offset_bottom = -18
##       hud.add_child(boost_hud)
##   and once the car exists:  boost_hud.car = car      (set it again if the car node is ever replaced)
## Reads from the car, as plain properties: mods (turbo_stage, has_nos()), boost_psi, heat, nos_fraction,
##   nos_active, gear, rpm, spec.redline_rpm. Nothing is written.
## Cost: a handful of property reads a frame; it redraws only when a shown value moves by a visible step,
##   and does nothing at all while the HUD is hidden or the car has neither part.
## =========================================================================================================

const BoostModel = preload("res://scripts/boost.gd")

const SIZE := Vector2(240, 150)
const SWEEP_FROM := deg_to_rad(150.0)      # needle at zero boost (angles clockwise from +x, y down)
const SWEEP := deg_to_rad(240.0)
const HEAT_WARN := 0.8
const PSI_STEP := 0.15                     # redraw when the pressure moves this far
const COL_FACE := Color(0.05, 0.06, 0.07, 0.72)
const COL_TICK := Color(0.85, 0.87, 0.9)
const COL_NEEDLE := Color(1.0, 0.45, 0.1)
const COL_NOS := Color(0.3, 0.7, 1.0)
const COL_NOS_ON := Color(0.75, 0.95, 1.0)
const COL_HOT := Color(1.0, 0.25, 0.15)
const COL_WARM := Color(1.0, 0.7, 0.2)

var car: Node = null:
	set(v):
		car = v
		_drawn = {}

var _drawn := {}          # what the last draw showed
var _now := {}


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## What the gauges show for a car right now. boost / nos: whether each is fitted; psi and full scale; heat
## 0..1 with hot (warning) and cut (power cut); nos 0..1 and whether it is flowing.
static func read(c: Node) -> Dictionary:
	var out := {"boost": false, "nos": false, "psi": 0.0, "full": 1.0, "frac": 0.0, "heat": 0.0, "hot": false, "cut": false,
		"nos_frac": 0.0, "nos_on": false, "gear": 0}
	if c == null or not is_instance_valid(c):
		return out
	var m = c.get("mods")
	if m == null:
		return out
	var stage := int(m.turbo_stage)
	if stage > 0:
		out.boost = true
		out.full = BoostModel.max_psi(stage)
		out.psi = float(c.get("boost_psi"))
		out.frac = clampf(float(out.psi) / float(out.full), 0.0, 1.0)
		out.heat = clampf(float(c.get("heat")), 0.0, 1.0)
		out.hot = float(out.heat) >= HEAT_WARN
		out.cut = float(out.heat) >= 1.0
	if m.has_nos():
		out.nos = true
		out.nos_frac = clampf(float(c.get("nos_fraction")), 0.0, 1.0)
		out.nos_on = bool(c.get("nos_active"))
	out.gear = int(c.get("gear")) if c.get("gear") != null else 0
	return out


## Needle angle (radians, clockwise from +x on screen) for a share 0..1 of full boost.
static func needle_angle(frac: float) -> float:
	return SWEEP_FROM + SWEEP * clampf(frac, 0.0, 1.0)


## True when what would be drawn differs visibly from what was last drawn.
static func changed(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return true
	if a.boost != b.boost or a.nos != b.nos or a.hot != b.hot or a.cut != b.cut or a.nos_on != b.nos_on or a.gear != b.gear:
		return true
	if absf(float(a.psi) - float(b.psi)) >= PSI_STEP or absf(float(a.heat) - float(b.heat)) >= 0.02:
		return true
	return absf(float(a.nos_frac) - float(b.nos_frac)) >= 0.01


func _process(_dt: float) -> void:
	var par := get_parent() as CanvasItem
	if car == null or (par != null and not par.is_visible_in_tree()):
		return
	if not is_instance_valid(car) or car.get("mods") == null:
		# a standard car: one test a frame, nothing read, nothing made
		if visible:
			visible = false
			_drawn = {}
		return
	_now = read(car)
	var show: bool = _now.boost or _now.nos
	if show != visible:
		visible = show
	if show and changed(_drawn, _now):
		_drawn = _now
		queue_redraw()


func _draw() -> void:
	var s: Dictionary = _drawn
	if s.is_empty():
		return
	var font := get_theme_default_font()
	var bar_w := 34.0 if s.nos else 0.0
	if s.boost:
		var r := 62.0
		var c := Vector2(size.x - bar_w - 14.0 - r - (10.0 if s.nos else 0.0), size.y - r - 12.0)
		draw_circle(c, r + 8.0, COL_FACE)
		draw_arc(c, r, SWEEP_FROM, SWEEP_FROM + SWEEP, 48, COL_TICK, 2.0, true)
		var full := float(s.full)
		var marks := int(full) if full <= 12.0 else int(full / 2.0)
		for i in marks + 1:
			var a := SWEEP_FROM + SWEEP * float(i) / float(marks)
			var dir := Vector2(cos(a), sin(a))
			draw_line(c + dir * (r - (9.0 if i % 2 == 0 else 5.0)), c + dir * r, COL_TICK, 2.0, true)
		# heat: an arc inside the scale, amber then red
		if float(s.heat) > 0.02:
			draw_arc(c, r - 14.0, SWEEP_FROM, SWEEP_FROM + SWEEP * float(s.heat), 32, COL_HOT if s.hot else COL_WARM, 5.0, true)
		var na := needle_angle(float(s.frac))
		draw_line(c - Vector2(cos(na), sin(na)) * 8.0, c + Vector2(cos(na), sin(na)) * (r - 6.0), COL_NEEDLE, 3.0, true)
		draw_circle(c, 5.0, COL_NEEDLE)
		_text(font, c + Vector2(0.0, 30.0), "%d psi" % roundi(float(s.psi)), 18, COL_TICK)
		_text(font, c + Vector2(0.0, -r - 12.0), "BOOST", 13, COL_TICK)
		_text(font, c + Vector2(r - 4.0, r - 2.0), str(roundi(full)), 12, COL_TICK)
		if s.cut:
			_text(font, c + Vector2(0.0, -18.0), "CUT", 20, COL_HOT)
		elif s.hot:
			_text(font, c + Vector2(0.0, -18.0), "HOT", 18, COL_WARM)
	if s.nos:
		var h := size.y - 44.0
		var box := Rect2(size.x - bar_w - 8.0, 26.0, bar_w, h)
		draw_rect(box.grow(4.0), COL_FACE)
		var frac := float(s.nos_frac)
		var col: Color = COL_NOS_ON if s.nos_on else COL_NOS
		var fill := Rect2(box.position.x, box.position.y + h * (1.0 - frac), bar_w, h * frac)
		if frac > 0.0:
			draw_rect(fill, col)
		draw_rect(box, COL_HOT if frac <= 0.0 else (col if s.nos_on else COL_TICK), false, 3.0 if s.nos_on else 2.0)
		for q in [0.25, 0.5, 0.75]:
			var y := box.position.y + h * (1.0 - float(q))
			draw_line(Vector2(box.position.x, y), Vector2(box.position.x + 8.0, y), COL_TICK, 1.0)
		_text(font, Vector2(box.position.x + bar_w * 0.5, 14.0), "N2O", 13, col if frac > 0.0 else COL_HOT)
		_text(font, Vector2(box.position.x + bar_w * 0.5, size.y - 6.0), "%d%%" % roundi(frac * 100.0), 12, COL_TICK)


func _text(font: Font, at: Vector2, t: String, sz: int, col: Color) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	draw_string(font, at - Vector2(w * 0.5, -sz * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
