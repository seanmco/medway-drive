extends Node
## Car damage you can see (roadmap 2.0.0: "car damage has no visuals or HUD yet"). Reads the player's car
## (scripts/car.gd: damage 0..100, wrecked) ten times a second and shows it:
##   - the body: CarModel.set_damage() darkens and dulls the paint with every point, swaps in dented copies of
##     the shell and roof at 12 / 35 / 70 (crumpled nose and tail, rippled doors), breaks a head lamp and a tail
##     lamp and crazes the glass from 70, and burns the car black when wrecked;
##   - smoke from the bonnet above SMOKE_FROM (70), thicker and darker as damage rises;
##   - fire and a flickering orange light when wrecked, for BURN_TIME seconds, then black smoke;
##   - a small "Car" condition bar on the HUD (bottom right, above the speed), shown only while driving.
## Repairing (car.repair(), or car.place() on a new start / reset / taking another car) clears all of it, and a
## new body (car.set_style, car_entry taking another car) gets the current damage at the next check.
##
## ======================================== INTEGRATION (main.gd) ========================================
## 1. Preload and field:   const DamageFx = preload("res://scripts/damage_fx.gd")      var damage_fx: Node
## 2. In _setup_story() (main.gd:3733), after `missions.setup(self)` (needs `car` and `hud`, both made by then):
##        damage_fx = DamageFx.new(); damage_fx.name = "DamageFx"; add_child(damage_fx); damage_fx.setup(self)
##    setup() reads game.car, game.hud (adds its bar under it: anchored bottom right, offsets -300/-172/-30/-138,
##    just above main's speed label, main.gd:2183) and game.car_entry (driving(): bar only while driving).
##    Nothing else: no per-frame call, no input, no flags. If main ever replaces the `car` node itself, call
##    damage_fx.attach(car) again.
## 3. Optional: hide the bar with the rest of the HUD in director scenes: nothing to do, it lives under `hud`.
## Headless test: godot --headless --path . --script res://tools/garage_test.gd   (prints TEST damage_fx ...)
## Cost: one property read every 0.1 s; materials and meshes change only when the damage changes (meshes only
## at a new stage, built once per style and stage); particles are CPUParticles3D (<= 64 quads) only while on.
## =========================================================================================================

const SMOKE_FROM := 70.0
const BURN_TIME := 25.0
const CHECK_DT := 0.1

var game: Node = null
var car: Node3D = null
var stage := 0
var shown_damage := -1.0
var shown_wrecked := false
var burn_t := 0.0                      # seconds the car has been burning
var smoke: CPUParticles3D
var fire: CPUParticles3D
var fire_light: OmniLight3D
var hud_box: Control = null
var hud_bar: ProgressBar = null
var hud_lbl: Label = null
var _fill: StyleBoxFlat
var _root: Node = null                 # the car body last shown (a new one after set_style)
var _t := 0.0
var _clock := 0.0

static var _puff_tex: Texture2D = null


func setup(g: Node, c: Node3D = null) -> void:
	game = g
	attach(c if c != null else g.get("car"))
	var hud = g.get("hud")
	if hud is Control and hud_box == null:
		(hud as Control).add_child(make_hud())


## Follow this car from now on (the particles move to it).
func attach(c: Node3D) -> void:
	if car == c:
		return
	_free_fx()
	car = c
	_root = null
	shown_damage = -1.0
	stage = 0
	burn_t = 0.0
	if car == null:
		return
	smoke = _make_smoke()
	fire = _make_fire()
	fire_light = OmniLight3D.new()
	fire_light.name = "FireLight"
	fire_light.light_color = Color(1.0, 0.5, 0.16)
	fire_light.omni_range = 7.0
	fire_light.light_energy = 0.0
	fire_light.shadow_enabled = false
	fire_light.visible = false
	for n in [smoke, fire, fire_light]:
		car.add_child(n)
	_place_fx()
	refresh(true)


func _free_fx() -> void:
	for n in [smoke, fire, fire_light]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	smoke = null
	fire = null
	fire_light = null


func _exit_tree() -> void:
	_free_fx()


func _process(dt: float) -> void:
	if car == null or not is_instance_valid(car):
		return
	_t -= dt
	if _t <= 0.0:
		_t = CHECK_DT
		refresh()
	if shown_wrecked:
		burn_t += dt
		_clock += dt
		var burning := burn_t < BURN_TIME
		if fire.emitting != burning:
			fire.emitting = burning
			fire_light.visible = burning
		if burning:
			# flicker: two sines of unrelated speeds, a little brighter at night is left to the light's range
			fire_light.light_energy = 2.2 + 0.7 * sin(_clock * 17.0) * sin(_clock * 5.3 + 1.0)
	_update_hud()


## Read the car and show what changed. force: redo everything (new car, new body).
func refresh(force := false) -> void:
	if car == null or not is_instance_valid(car):
		return
	var parts = car.get("_parts")
	if not parts is Dictionary:
		return
	var d := float(car.get("damage")) if car.get("damage") != null else 0.0
	var w := bool(car.get("wrecked")) if car.get("wrecked") != null else false
	var root = (parts as Dictionary).get("root")
	if root != _root:
		_root = root
		force = true
		_place_fx()
	if not force and absf(d - shown_damage) < 0.5 and w == shown_wrecked:
		return
	if w and not shown_wrecked:
		burn_t = 0.0
	shown_damage = d
	shown_wrecked = w
	stage = CarModel.set_damage(parts, d, w)
	_set_smoke(d, w)
	if not w:
		fire.emitting = false
		fire_light.visible = false
		fire_light.light_energy = 0.0
	elif burn_t < BURN_TIME:
		fire.emitting = true
		fire_light.visible = true


## Smoke: none below SMOKE_FROM; grey and growing to 100; thick black when wrecked.
func _set_smoke(d: float, w: bool) -> void:
	var on := w or d >= SMOKE_FROM
	smoke.emitting = on
	if not on:
		return
	var u := 1.0 if w else clampf((d - SMOKE_FROM) / (100.0 - SMOKE_FROM), 0.0, 1.0)
	smoke.initial_velocity_max = lerpf(1.2, 2.2, u)
	var g := lerpf(0.55, 0.12, u) if not w else 0.06
	smoke.color = Color(g, g, g, 1.0)
	smoke.scale_amount_max = lerpf(1.2, 2.2, u)


## Over the engine: the front of the body, just above the bonnet.
func _place_fx() -> void:
	if car == null or smoke == null:
		return
	var style := str(car.get("style")) if car.get("style") != null else "hatch"
	var st := CarModel.spec(style)
	var front := 1.0
	var parts = car.get("_parts")
	if parts is Dictionary:
		front = float((parts as Dictionary).get("front", 1.0))
	var nose := float(st.get("len", 4.2)) * 0.5
	var bonnet := Vector3(0.0, 0.95, (nose - 0.7) * front)
	smoke.position = bonnet
	fire.position = bonnet + Vector3(0.0, -0.1, -0.4 * front)
	fire.emission_box_extents = Vector3(float(st.hw) * 0.7, 0.15, 0.9)
	fire_light.position = bonnet + Vector3(0.0, 0.8, -0.6 * front)


static func puff_texture() -> Texture2D:
	if _puff_tex != null:
		return _puff_tex
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var r := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length() / (n * 0.5)
			var a := clampf(1.0 - r, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
	_puff_tex = ImageTexture.create_from_image(img)
	return _puff_tex


func _make_smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.amount = 28
	p.lifetime = 2.4
	p.emitting = false
	p.local_coords = false          # the smoke trails behind a moving car
	p.direction = Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0.0, 0.5, 0.0)
	p.damping_min = 0.4
	p.damping_max = 0.8
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = sc
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.55))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = puff_texture()
	m.disable_receive_shadows = true
	q.material = m
	p.mesh = q
	return p


func _make_fire() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Fire"
	p.amount = 36
	p.lifetime = 0.7
	p.emitting = false
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.6, 0.15, 0.9)
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.4
	p.gravity = Vector3(0.0, 1.5, 0.0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 1.0))
	sc.add_point(Vector2(1.0, 0.2))
	p.scale_amount_curve = sc
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.35, 0.95))
	ramp.add_point(0.45, Color(1.0, 0.42, 0.08, 0.8))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.5, 0.08, 0.02, 0.0))
	p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.9)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = puff_texture()
	m.disable_receive_shadows = true
	q.material = m
	p.mesh = q
	return p


# ---------- HUD ----------

## The condition bar: "Car" and a bar from green (whole) through amber to red; "Wrecked" when wrecked.
func make_hud() -> Control:
	hud_box = PanelContainer.new()
	hud_box.name = "CarDamage"
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	bg.set_corner_radius_all(6)
	bg.content_margin_left = 8
	bg.content_margin_right = 8
	bg.content_margin_top = 3
	bg.content_margin_bottom = 3
	hud_box.add_theme_stylebox_override("panel", bg)
	hud_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hud_box.offset_left = -300
	hud_box.offset_top = -172
	hud_box.offset_right = -30
	hud_box.offset_bottom = -138
	hud_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hud_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_box.add_child(hb)
	hud_lbl = Label.new()
	hud_lbl.text = "Car"
	hud_lbl.add_theme_font_size_override("font_size", 16)
	hud_lbl.custom_minimum_size = Vector2(70, 0)
	hb.add_child(hud_lbl)
	hud_bar = ProgressBar.new()
	hud_bar.min_value = 0.0
	hud_bar.max_value = 100.0
	hud_bar.value = 100.0
	hud_bar.show_percentage = false
	hud_bar.custom_minimum_size = Vector2(160, 12)
	hud_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.15, 0.15, 0.15, 0.8)
	back.set_corner_radius_all(3)
	_fill = StyleBoxFlat.new()
	_fill.bg_color = condition_colour(100.0)
	_fill.set_corner_radius_all(3)
	hud_bar.add_theme_stylebox_override("background", back)
	hud_bar.add_theme_stylebox_override("fill", _fill)
	hb.add_child(hud_bar)
	hud_box.visible = false
	return hud_box


## Bar colour for a condition 0..100 (100 = undamaged).
static func condition_colour(cond: float) -> Color:
	var u := clampf(cond / 100.0, 0.0, 1.0)
	if u > 0.5:
		return Color(0.95, 0.75, 0.15).lerp(Color(0.3, 0.85, 0.35), (u - 0.5) * 2.0)
	return Color(0.9, 0.15, 0.1).lerp(Color(0.95, 0.75, 0.15), u * 2.0)


func _update_hud() -> void:
	if hud_box == null:
		return
	var vis := car != null and is_instance_valid(car)
	var ce = game.get("car_entry") if game != null else null
	if vis and ce != null and ce.has_method("driving"):
		vis = ce.driving()
	if hud_box.visible != vis:
		hud_box.visible = vis
	if not vis:
		return
	var cond := 0.0 if shown_wrecked else 100.0 - maxf(shown_damage, 0.0)
	if absf(hud_bar.value - cond) > 0.25:
		hud_bar.value = cond
		_fill.bg_color = condition_colour(cond)
	var t := "Wrecked" if shown_wrecked else "Car"
	if hud_lbl.text != t:
		hud_lbl.text = t
