extends Node
class_name DayNight
const Settings = preload("res://scripts/settings.gd")
## Day and night (roadmap 1.5.0): the sun and moon move, the sky, fog and ambient light follow, house and shop
## windows light up through their own material (no light cost), street lamp heads glow, and a small pool of
## shadowless lights is moved to the lamps nearest the camera. Car lamps switch on by themselves at dusk.
##
## Shaders read three global values (declared in project.godot): `night` 0..1, `dusk` 0..1 (low sun, warm light)
## and `sun_dir` (unit vector towards the sun).

const DAY_DEFAULT_MIN := 48.0         # one in-game day in real minutes (settings: world/day_minutes)
const NOON_ELEV := 42.0               # degrees; Medway is at 51.4 N, between the winter and summer noon heights
const POOL := [10, 18, 28, 32]        # lamp lights by graphics preset (Low, Medium, High, Ultra)

var game: Node = null
var hour := 13.0
var frozen := false
var day_minutes := DAY_DEFAULT_MIN
var night := 0.0
var dusk := 0.0
var moon: DirectionalLight3D
var lamp_glow: StandardMaterial3D
var _lights: Array[OmniLight3D] = []
var _pick_t := 0.0
var _cars_lit := false
var _sun_shadows := true


func setup(g: Node) -> void:
	game = g
	day_minutes = float(Settings.get_value("world", "day_minutes"))
	hour = float(Settings.get_value("world", "start_hour"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hour="):
			hour = float(a.substr(7))
			frozen = true
	# tests and shot lists keep the light they were written for unless they ask for a time
	if not frozen and (g.autotest or "--bench" in OS.get_cmdline_user_args() or "--menushot" in OS.get_cmdline_user_args()):
		frozen = true
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.7, 0.92)
	moon.shadow_enabled = false
	moon.light_energy = 0.0
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	g.add_child(moon)
	lamp_glow = StandardMaterial3D.new()
	lamp_glow.albedo_color = Color(0.86, 0.85, 0.8)
	lamp_glow.emission_enabled = true
	lamp_glow.emission = Color(1.0, 0.8, 0.52)
	lamp_glow.emission_energy_multiplier = 0.0
	for i in 32:
		var ol := OmniLight3D.new()
		ol.light_color = Color(1.0, 0.82, 0.58)
		ol.omni_range = 21.0
		ol.omni_attenuation = 1.3
		ol.shadow_enabled = false
		ol.light_specular = 0.3
		ol.visible = false
		g.add_child(ol)
		_lights.append(ol)
	apply()


## Clock text for the HUD.
func clock() -> String:
	var m := int(fposmod(hour, 24.0) * 60.0)
	return "%02d:%02d" % [m / 60, m % 60]


func set_hour(h: float) -> void:
	hour = fposmod(h, 24.0)
	apply()


func _process(dt: float) -> void:
	if not frozen and day_minutes > 0.0:
		hour = fposmod(hour + dt * 24.0 / (day_minutes * 60.0), 24.0)
	apply()
	_pick_t -= dt
	if _pick_t <= 0.0:
		_pick_t = 0.35
		_place_lights()
		_car_lights()


## Sun height in degrees for an hour: rises at 6, highest at 13 (clock time), sets at 20, like a spring day.
static func sun_elev(h: float) -> float:
	var t := (h - 6.0) / 14.0
	if t >= 0.0 and t <= 1.0:
		return NOON_ELEV * sin(PI * t)
	# below the horizon: deepest at about 1 am
	var u := fposmod(h - 20.0, 24.0) / 10.0
	return -38.0 * sin(PI * clampf(u, 0.0, 1.0))


func apply() -> void:
	var elev := sun_elev(hour)
	# azimuth from north, clockwise: east at sunrise, south at 13:00, west at sunset
	var az := deg_to_rad(lerpf(80.0, 280.0, clampf((hour - 6.0) / 14.0, 0.0, 1.0)))
	if elev < 0.0:
		az = deg_to_rad(280.0 + 160.0 * fposmod(hour - 20.0, 24.0) / 10.0)
	var e := deg_to_rad(elev)
	var dir := Vector3(sin(az) * cos(e), sin(e), -cos(az) * cos(e)).normalized()
	night = 1.0 - smoothstep(-7.0, 3.0, elev)
	dusk = (1.0 - smoothstep(4.0, 16.0, elev)) * smoothstep(-6.0, 0.0, elev)
	RenderingServer.global_shader_parameter_set("night", night)
	RenderingServer.global_shader_parameter_set("dusk", dusk)
	RenderingServer.global_shader_parameter_set("sun_dir", dir)
	var sun: DirectionalLight3D = game.sun
	if dir.y > -0.2:
		sun.basis = Basis.looking_at(-dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.FORWARD)
	var day := smoothstep(-3.0, 8.0, elev)
	sun.light_energy = 1.5 * day
	sun.light_color = Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.62, 0.36), dusk)
	var want_shadows := day > 0.02
	if want_shadows != _sun_shadows:
		_sun_shadows = want_shadows
		sun.shadow_enabled = want_shadows
		sun.visible = want_shadows
	# the moon sits opposite the sun, a cool fill light with no shadows
	var md := -dir
	md.y = maxf(md.y, 0.35)
	moon.basis = Basis.looking_at(-md.normalized(), Vector3.UP)
	moon.light_energy = 0.16 * night
	moon.visible = night > 0.02
	var env: Environment = game.env
	env.ambient_light_color = Color(0.11, 0.13, 0.2)
	env.ambient_light_sky_contribution = lerpf(1.0, 0.25, night)
	env.ambient_light_energy = lerpf(0.9, 0.8, night)
	var fog_day := Color(0.66, 0.73, 0.8)
	var fog_dusk := Color(0.78, 0.62, 0.5)
	var fog_night := Color(0.07, 0.08, 0.11)
	env.fog_light_color = fog_day.lerp(fog_dusk, dusk * 0.7).lerp(fog_night, night)
	env.tonemap_exposure = lerpf(0.94, 1.35, night)
	env.glow_intensity = lerpf(0.22, 0.55, night)
	lamp_glow.emission_energy_multiplier = 9.0 * night


## Move the pooled lamp lights to the street lamps nearest the camera (in the loaded tiles around it).
func _place_lights() -> void:
	var n := 0 if night < 0.05 else int(POOL[clampi(game.quality, 0, POOL.size() - 1)])
	var cam: Camera3D = game.get_viewport().get_camera_3d()
	if n == 0 or cam == null:
		for l in _lights:
			l.visible = false
		return
	var p := cam.global_position
	var best: Array = []
	var ci := floori(p.x / 1000.0)
	var cj := floori(p.z / 1000.0)
	for di in [-1, 0, 1]:
		for dj in [-1, 0, 1]:
			var t: Dictionary = game.tiles.get("%d_%d" % [ci + di, cj + dj], {})
			if t.get("state", "") != "ready":
				continue
			for h in t.get("heads", []):
				var d: float = (h[0] as Vector3).distance_squared_to(p)
				if d < 140.0 * 140.0:
					best.append([d, h[0], h])
	best.sort_custom(func(a, b): return a[0] < b[0])
	for i in _lights.size():
		var l := _lights[i]
		if i < mini(n, best.size()):
			l.position = (best[i][1] as Vector3) + Vector3(0, -0.4, 0)
			# a head may bring its own reach in metres and strength: [place, axis, length, width, reach, strength]
			var h: Array = best[i][2]
			l.omni_range = float(h[4]) if h.size() > 4 else 21.0
			l.light_energy = 2.8 * night * (float(h[5]) if h.size() > 5 else 1.0)
			l.visible = true
		else:
			l.visible = false


## Head and tail lamps on at dusk and off in the morning, for the player's car and all traffic.
## The player can still switch their own with L in between.
func _car_lights() -> void:
	var want := night > 0.4
	if want == _cars_lit:
		return
	_cars_lit = want
	if game.car and game.car.has_method("set_lights"):
		game.car.set_lights(want)
	if game.traffic:
		for c in game.traffic.cars:
			CarModel.set_lights(c.parts, want)


## Whether new traffic should spawn with lights on.
func cars_lit() -> bool:
	return _cars_lit


## A tile's lamp-head glow: one multimesh of thin emissive plates just under each lantern.
func glow_for(heads: Array) -> MultiMeshInstance3D:
	if heads.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	mm.mesh = box
	mm.instance_count = heads.size()
	for i in heads.size():
		var h: Array = heads[i]
		var ax: Vector2 = h[1]
		var b := Basis(Vector3(ax.x, 0, ax.y) * float(h[2]), Vector3.UP * 0.035, Vector3(-ax.y, 0, ax.x) * float(h[3]))
		mm.set_instance_transform(i, Transform3D(b, h[0]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = lamp_glow
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 1200.0
	return mi
