extends Node3D
## Falling rain and splashes round the camera. amount: 0 none, 0.3 light, 0.6 normal, 1 heavy. update() every frame.
const DROPS := [2500, 5000, 7500, 10000]
const SPLASH := [0, 250, 500, 800]
var quality := 2
var amount := 0.0
var _d := MultiMeshInstance3D.new()
var _s := MultiMeshInstance3D.new()
var _drift := Vector3.ZERO
var _last := Vector3.INF
var _v := Vector3.ZERO
const FALL := Vector3(0.9, -8.5, 0.4)
const BOX := Vector3(22, 12, 22)
func _init() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	for k in 2:
		var mi: MultiMeshInstance3D = [_d, _s][k]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
		var q := QuadMesh.new(); q.size = Vector2(1, 1); mm.mesh = q; mm.instance_count = [10000, 800][k]
		for i in mm.instance_count: mm.set_instance_transform(i, Transform3D.IDENTITY); mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		mi.multimesh = mm; var m := ShaderMaterial.new(); m.shader = load("res://shaders/" + ["rain_drop", "rain_splash"][k] + ".gdshader"); mi.material_override = m
		mi.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
## The car's own room (its body's place, half width, height, half length): no drop is drawn in there.
func keep_out(body: Transform3D, size: Vector3) -> void:
	var m: ShaderMaterial = _d.material_override
	m.set_shader_parameter("car", Projection(body.affine_inverse()))
	m.set_shader_parameter("car_size", size)
## ground: height under the camera, slope along x and z
func update(cam: Vector3, ground: Vector3, now: float, dt: float) -> void:
	visible = amount > 0.01
	if not visible: _last = cam; return
	_drift = (_drift + FALL * dt).posmodv(BOX)
	if _last != Vector3.INF and dt > 0.0: _v = _v.lerp(((cam - _last) / dt).limit_length(45.0), 0.3)
	_last = cam; _d.multimesh.visible_instance_count = DROPS[quality]; _s.multimesh.visible_instance_count = SPLASH[quality]
	_d.material_override.set_shader_parameter("drift", _drift); _d.material_override.set_shader_parameter("cam_v", _v)
	_s.material_override.set_shader_parameter("ground", ground); _s.material_override.set_shader_parameter("t", fposmod(now, 3600.0))
