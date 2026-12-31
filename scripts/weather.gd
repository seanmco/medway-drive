extends RefCounted
## The sky turns in a good minute, then rain comes and goes in three quarters of one, roads get wet in one to three minutes, dry in about eight; puddles fill and last longest.
## target: 0 dry, 0.3 light, 0.6 normal, 1 heavy. update(dt) every frame, then read rain, wet, pools, cloud.
var target := 0.0
var grey := 0.0                         # clouds without rain
var rain := 0.0
var wet := 0.0
var pools := 0.0
var cloud := 0.0
func jump(t: float, g := 0.0) -> void:  # at once, for a new game or a loaded one
	target = t; grey = g; rain = t; cloud = maxf(g, smoothstep(0.0, 0.3, t)); wet = smoothstep(0.0, 0.25, t); pools = clampf(0.35 + 0.75 * t, 0.0, 1.0) if t > 0.0 else 0.0; send()
func update(dt: float) -> void:
	cloud = move_toward(cloud, maxf(grey, smoothstep(0.0, 0.3, target)), dt / 75.0)                       # the sky goes first ...
	rain = move_toward(rain, target if cloud > 0.6 or target < rain else 0.0, dt / 45.0)      # ... and the rain follows
	if rain > 0.02: wet = move_toward(wet, 1.0, dt * (0.3 + rain) / 110.0)
	else: wet = move_toward(wet, 0.0, dt / 480.0)
	var full := clampf(0.35 + 0.75 * rain, 0.0, 1.0)
	if rain > 0.02 and pools < full: pools = move_toward(pools, full, dt * (0.2 + rain) / 200.0)
	elif rain <= 0.02: pools = move_toward(pools, 0.0, dt / 1100.0)
	send()
func send() -> void:
	for p in [["rain", rain], ["wet", wet], ["pools", pools], ["cloud_over", cloud]]: RenderingServer.global_shader_parameter_set(p[0], p[1])
## The light of a rainy sky: multiply the day and night cycle's own values with these.
func sun_k() -> float: return lerpf(1.0, 0.10, cloud)
func moon_k() -> float: return lerpf(1.0, 0.10, cloud)
func fog_begin(dry: float) -> float: return lerpf(dry, 40.0, rain)
func fog_end(dry: float) -> float: return lerpf(dry, 650.0, rain)
