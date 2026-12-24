extends Node3D
## Pooled effects for the car weapons (scripts/car_weapons.gd): muzzle flash, tracers, sparks and dust, explosions,
## rocket smoke trails, and smoke or fire on cars that scripts/damage_fx.gd does not follow (it follows one car,
## the player's). Looks only: nothing here deals damage or decides anything, so a networked copy of a shot can
## call the same functions.
##
## One node serves every armed car. car_weapons.gd makes it the first time a weapon is fitted (CarWeapons.effects());
## until then it does not exist. All nodes are made once; a busy moment reuses the oldest. _process runs only while
## something is showing (it switches itself off), and allocates nothing.
##
## Warm-up (optional): sample() gives one of each, running, for scripts/warmup.gd to draw behind the loading screen.
## Use from other scripts with:  const WeaponFx = preload("res://scripts/car_weapon_fx.gd")

const DamageFx = preload("res://scripts/damage_fx.gd")

const FLASHES := 4
const FLASH_T := 0.05
const TRACERS := 24
const TRACER_V := 260.0          # m/s, slow enough to see
const TRACER_LEN := 7.0
const SPARKS := 10
const BLASTS := 4
const BLAST_T := 0.45            # s the light and the flash ball last
const TRAILS := 8
const BURNS := 8
const BURN_TIME := 20.0          # s of fire on a wreck, then BURN_SMOKE s of smoke
const BURN_SMOKE := 20.0

var _flash: Array[Node3D] = []
var _flash_light: Array[OmniLight3D] = []
var _flash_t := PackedFloat32Array()
var _flash_i := 0

var _tracers: MultiMeshInstance3D
var _tr_from := PackedVector3Array()
var _tr_dir := PackedVector3Array()
var _tr_len := PackedFloat32Array()     # metres from muzzle to hit; 0 = free
var _tr_at := PackedFloat32Array()      # metres flown
var _tr_i := 0

var _spark: Array[CPUParticles3D] = []
var _dust: Array[CPUParticles3D] = []
var _spark_i := 0
var _dust_i := 0

var _blast: Array[Node3D] = []
var _blast_ball: Array[MeshInstance3D] = []
var _blast_light: Array[OmniLight3D] = []
var _blast_fire: Array[CPUParticles3D] = []
var _blast_smoke: Array[CPUParticles3D] = []
var _blast_bits: Array[CPUParticles3D] = []
var _blast_t := PackedFloat32Array()
var _blast_r := PackedFloat32Array()
var _blast_i := 0

var _trail: Array[CPUParticles3D] = []
var _trail_used := PackedByteArray()

var _burn_on: Array = []                # the car burning in each slot, or null
var _burn_t := PackedFloat32Array()
var _burn_hot := PackedByteArray()      # 1: a wreck (fire), 0: smoke only
var _burn_smoke: Array[CPUParticles3D] = []
var _burn_fire: Array[CPUParticles3D] = []

var _hidden := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
## Counters for tests.
var shown := {"flash": 0, "tracer": 0, "spark": 0, "blast": 0}


func _init() -> void:
	name = "CarWeaponFx"
	_build_flashes()
	_build_tracers()
	for i in SPARKS:
		var s := make_spark()
		add_child(s)
		_spark.append(s)
		var d := make_dust()
		add_child(d)
		_dust.append(d)
	_build_blasts()
	for i in TRAILS:
		var t := make_trail()
		add_child(t)
		_trail.append(t)
	_trail_used.resize(TRAILS)
	for i in BURNS:
		_burn_on.append(null)
		var s := make_burn_smoke()
		var f := make_burn_fire()
		add_child(s)
		add_child(f)
		_burn_smoke.append(s)
		_burn_fire.append(f)
	_burn_t.resize(BURNS)
	_burn_hot.resize(BURNS)


func _ready() -> void:
	set_process(false)      # the engine switches it on when a node is ready


# ---------- what the weapons call ----------

## A shot leaves the barrel at `pos`.
func muzzle(pos: Vector3, dir: Vector3, size := 1.0) -> void:
	var n := _flash[_flash_i]
	_flash_t[_flash_i] = FLASH_T
	_flash_light[_flash_i].light_energy = 2.0 + size
	_flash_i = (_flash_i + 1) % FLASHES
	n.global_position = pos + dir * 0.12
	n.scale = Vector3.ONE * size
	n.visible = true
	shown.flash += 1
	set_process(true)


## A bright streak from the muzzle to where the shot ended.
func tracer(from: Vector3, to: Vector3) -> void:
	var d := from.distance_to(to)
	if d < 2.0:
		return
	_tr_from[_tr_i] = from
	_tr_dir[_tr_i] = (to - from) / d
	_tr_len[_tr_i] = d
	_tr_at[_tr_i] = 0.0
	_tr_i = (_tr_i + 1) % TRACERS
	shown.tracer += 1
	set_process(true)


## Where a shot landed: bright sparks off a car, dust off the ground or a wall.
func impact(pos: Vector3, normal: Vector3, metal: bool) -> void:
	var p: CPUParticles3D
	if metal:
		p = _spark[_spark_i]
		_spark_i = (_spark_i + 1) % SPARKS
	else:
		p = _dust[_dust_i]
		_dust_i = (_dust_i + 1) % SPARKS
	p.global_position = pos + normal * 0.03
	p.direction = normal if normal.length_squared() > 0.1 else Vector3.UP
	p.restart()
	p.emitting = true
	shown.spark += 1


func explosion(pos: Vector3, radius: float) -> void:
	var i := _blast_i
	_blast_i = (_blast_i + 1) % BLASTS
	_blast[i].global_position = pos
	_blast[i].visible = true
	_blast_t[i] = BLAST_T
	_blast_r[i] = radius
	for p in [_blast_fire[i], _blast_smoke[i], _blast_bits[i]]:
		(p as CPUParticles3D).restart()
		(p as CPUParticles3D).emitting = true
	shown.blast += 1
	set_process(true)


## A smoke trail for a rocket: returns a slot to pass to trail_move() and trail_end(), or -1 with none free.
func trail_begin(pos: Vector3) -> int:
	for i in TRAILS:
		if _trail_used[i] == 0:
			_trail_used[i] = 1
			_trail[i].global_position = pos
			_trail[i].restart()
			_trail[i].emitting = true
			return i
	return -1


func trail_move(slot: int, pos: Vector3) -> void:
	if slot >= 0:
		_trail[slot].global_position = pos


func trail_end(slot: int) -> void:
	if slot >= 0:
		_trail_used[slot] = 0
		_trail[slot].emitting = false


## Smoke (hot false: badly damaged) or fire and black smoke (hot true: wrecked) on a car, following it.
func burn(on: Node3D, hot: bool) -> void:
	var slot := -1
	var oldest := 0
	for i in BURNS:
		if is_instance_valid(_burn_on[i]) and _burn_on[i] == on:
			slot = i
			break
		if not is_instance_valid(_burn_on[i]):
			if slot < 0:
				slot = i
		elif _burn_t[i] > _burn_t[oldest]:
			oldest = i
	if slot < 0:
		slot = oldest
	if is_instance_valid(_burn_on[slot]) and _burn_on[slot] == on and _burn_hot[slot] == (1 if hot else 0):
		return
	_burn_on[slot] = on
	_burn_t[slot] = 0.0
	_burn_hot[slot] = 1 if hot else 0
	var g := 0.07 if hot else 0.4
	_burn_smoke[slot].color = Color(g, g, g, 1.0)
	_move_burn(slot, on)
	_burn_smoke[slot].restart()
	_burn_smoke[slot].emitting = true
	_burn_fire[slot].emitting = hot
	set_process(true)


## The car was repaired, or has gone back to the traffic's pool.
func burn_stop(on: Object) -> void:
	for i in BURNS:
		if is_instance_valid(_burn_on[i]) and _burn_on[i] == on:
			_free_burn(i)


func burning(on: Object) -> bool:
	for i in BURNS:
		if is_instance_valid(_burn_on[i]) and _burn_on[i] == on:
			return true
	return false


## Everything off at once (menu, teleport, end of a match).
func clear() -> void:
	for i in FLASHES:
		_flash[i].visible = false
		_flash_t[i] = 0.0
	for i in TRACERS:
		_tr_len[i] = 0.0
		_tracers.multimesh.set_instance_transform(i, _hidden)
	_tracers.visible = false
	for i in BLASTS:
		_blast[i].visible = false
		_blast_t[i] = 0.0
	for i in TRAILS:
		trail_end(i)
	for i in BURNS:
		_free_burn(i)
	set_process(false)


# ---------- running ----------

func _process(dt: float) -> void:
	var busy := false
	for i in FLASHES:
		if _flash_t[i] > 0.0:
			_flash_t[i] -= dt
			busy = true
			if _flash_t[i] <= 0.0:
				_flash[i].visible = false
	var tr := false
	for i in TRACERS:
		if _tr_len[i] <= 0.0:
			continue
		var a := _tr_at[i]
		var l := _tr_len[i]
		if a >= l:
			_tr_len[i] = 0.0
			_tracers.multimesh.set_instance_transform(i, _hidden)
			continue
		tr = true
		var head := minf(a + TRACER_LEN, l)
		var d := _tr_dir[i]
		var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
		var b := Basis.looking_at(d, up)
		b.z *= maxf(head - a, 0.05)
		_tracers.multimesh.set_instance_transform(i, Transform3D(b, _tr_from[i] + d * (a + head) * 0.5))
		_tr_at[i] = a + TRACER_V * dt
	if _tracers.visible != tr:
		_tracers.visible = tr
	busy = busy or tr
	for i in BLASTS:
		if _blast_t[i] <= 0.0:
			continue
		busy = true
		_blast_t[i] -= dt
		var u := clampf(_blast_t[i] / BLAST_T, 0.0, 1.0)
		_blast_light[i].light_energy = 9.0 * u * u
		var ball := _blast_ball[i]
		ball.scale = Vector3.ONE * lerpf(_blast_r[i] * 0.55, 0.3, u)
		ball.transparency = 1.0 - u * u
		if _blast_t[i] <= 0.0:
			# the smoke goes on by itself: only the ball and the light are over
			ball.visible = false
			_blast_light[i].visible = false
		else:
			ball.visible = true
			_blast_light[i].visible = true
	for i in BURNS:
		var who: Variant = _burn_on[i]
		if not is_instance_valid(who):
			if _burn_smoke[i].emitting:
				_free_burn(i)
			continue
		busy = true
		_burn_t[i] += dt
		var n := who as Node3D
		if not n.is_inside_tree() or not n.visible or _burn_t[i] > BURN_TIME + BURN_SMOKE:
			_free_burn(i)
			continue
		if _burn_hot[i] == 1 and _burn_t[i] > BURN_TIME and _burn_fire[i].emitting:
			_burn_fire[i].emitting = false
		_move_burn(i, n)
	if not busy:
		set_process(false)


func _move_burn(i: int, n: Node3D) -> void:
	if not n.is_inside_tree():
		return
	var p := n.global_position + n.global_transform.basis.z * 1.2 + n.global_transform.basis.y * 0.95
	_burn_smoke[i].global_position = p
	_burn_fire[i].global_position = p


func _free_burn(i: int) -> void:
	_burn_on[i] = null
	_burn_t[i] = 0.0
	_burn_smoke[i].emitting = false
	_burn_fire[i].emitting = false


# ---------- making the pools ----------

func _build_flashes() -> void:
	var mat := glow_mat(Color(1.0, 0.78, 0.38))
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = DamageFx.puff_texture()
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	q.material = mat
	_flash_t.resize(FLASHES)
	for i in FLASHES:
		var n := Node3D.new()
		var m := MeshInstance3D.new()
		m.mesh = q
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(m)
		var l := _light(Color(1.0, 0.8, 0.45), 7.0)
		n.add_child(l)
		n.visible = false
		add_child(n)
		_flash.append(n)
		_flash_light.append(l)


func _build_tracers() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.035, 0.035, 1.0)
	box.material = glow_mat(Color(1.0, 0.82, 0.45))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = TRACERS
	# the streaks are anywhere in the world: a box round the map, so the renderer never culls them by mistake
	mm.custom_aabb = AABB(Vector3(-20000, -500, -20000), Vector3(40000, 2000, 40000))
	_tr_from.resize(TRACERS)
	_tr_dir.resize(TRACERS)
	_tr_len.resize(TRACERS)
	_tr_at.resize(TRACERS)
	for i in TRACERS:
		mm.set_instance_transform(i, _hidden)
	_tracers = MultiMeshInstance3D.new()
	_tracers.multimesh = mm
	_tracers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tracers.top_level = true
	_tracers.visible = false
	add_child(_tracers)


func _build_blasts() -> void:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 16
	sm.rings = 8
	sm.material = glow_mat(Color(1.0, 0.6, 0.22))
	_blast_t.resize(BLASTS)
	_blast_r.resize(BLASTS)
	for i in BLASTS:
		var n := Node3D.new()
		var ball := MeshInstance3D.new()
		ball.mesh = sm
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ball.visible = false
		n.add_child(ball)
		var l := _light(Color(1.0, 0.62, 0.28), 18.0)
		l.position.y = 0.8
		l.visible = false
		n.add_child(l)
		var f := make_blast_fire()
		var s := make_blast_smoke()
		var b := make_spark(22, 9.0)
		b.lifetime = 0.9
		b.spread = 80.0
		for p in [f, s, b]:
			n.add_child(p)
		n.visible = false
		add_child(n)
		_blast.append(n)
		_blast_ball.append(ball)
		_blast_light.append(l)
		_blast_fire.append(f)
		_blast_smoke.append(s)
		_blast_bits.append(b)


static func _light(c: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = reach
	l.light_energy = 0.0
	l.shadow_enabled = false
	return l


static func glow_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.disable_receive_shadows = true
	return m


static func _puff_mat(add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = DamageFx.puff_texture()
	m.disable_receive_shadows = true
	return m


static func _ramp(a: Color, mid: Color, b: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, a)
	g.add_point(0.4, mid)
	g.set_color(g.get_point_count() - 1, b)
	return g


static func _grow(from: float, to: float) -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, from))
	c.add_point(Vector2(1.0, to))
	return c


static func _particles(amount: int, life: float, size: float, add: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = _puff_mat(add)
	p.mesh = q
	return p


static func make_spark(amount := 8, speed := 6.0) -> CPUParticles3D:
	var p := _particles(amount, 0.35, 0.07, true)
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 45.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.0, -9.8, 0.0)
	p.color_ramp = _ramp(Color(1.0, 0.95, 0.7, 1.0), Color(1.0, 0.65, 0.2, 1.0), Color(0.8, 0.2, 0.05, 0.0))
	return p


static func make_dust() -> CPUParticles3D:
	var p := _particles(6, 0.6, 0.45, false)
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0.0, -1.0, 0.0)
	p.scale_amount_curve = _grow(0.35, 1.0)
	p.color_ramp = _ramp(Color(0.6, 0.57, 0.5, 0.5), Color(0.6, 0.57, 0.5, 0.3), Color(0.6, 0.57, 0.5, 0.0))
	return p


static func make_trail() -> CPUParticles3D:
	var p := _particles(40, 0.9, 0.5, false)
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.5
	p.gravity = Vector3(0.0, 0.3, 0.0)
	p.scale_amount_curve = _grow(0.4, 1.6)
	p.color_ramp = _ramp(Color(0.95, 0.85, 0.7, 0.7), Color(0.75, 0.75, 0.75, 0.4), Color(0.7, 0.7, 0.7, 0.0))
	return p


static func make_blast_fire() -> CPUParticles3D:
	var p := _particles(18, 0.55, 1.7, true)
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 90.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 7.0
	p.damping_min = 4.0
	p.damping_max = 8.0
	p.gravity = Vector3(0.0, 2.0, 0.0)
	p.scale_amount_curve = _grow(1.0, 0.3)
	p.color_ramp = _ramp(Color(1.0, 0.9, 0.5, 1.0), Color(1.0, 0.45, 0.1, 0.8), Color(0.5, 0.08, 0.02, 0.0))
	return p


static func make_blast_smoke() -> CPUParticles3D:
	var p := _particles(14, 1.8, 2.2, false)
	p.one_shot = true
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.5
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.gravity = Vector3(0.0, 0.8, 0.0)
	p.scale_amount_curve = _grow(0.4, 1.4)
	p.color_ramp = _ramp(Color(0.2, 0.18, 0.16, 0.8), Color(0.16, 0.15, 0.14, 0.5), Color(0.1, 0.1, 0.1, 0.0))
	return p


static func make_burn_smoke() -> CPUParticles3D:
	var p := _particles(20, 2.2, 0.9, false)
	p.direction = Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = 0.9
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0.0, 0.5, 0.0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.8
	p.scale_amount_curve = _grow(0.35, 1.0)
	p.color_ramp = _ramp(Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0.0))
	return p


static func make_burn_fire() -> CPUParticles3D:
	var p := _particles(20, 0.65, 0.8, true)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.6, 0.12, 0.6)
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0.0, 1.5, 0.0)
	p.scale_amount_curve = _grow(1.0, 0.2)
	p.color_ramp = _ramp(Color(1.0, 0.85, 0.35, 0.95), Color(1.0, 0.42, 0.08, 0.8), Color(0.5, 0.08, 0.02, 0.0))
	return p


## One of each effect, showing, for the shader warm-up to draw once.
static func sample() -> Node3D:
	var root := Node3D.new()
	var x := 0.0
	for p in [make_spark(), make_dust(), make_trail(), make_blast_fire(), make_blast_smoke(), make_burn_smoke(), make_burn_fire()]:
		var e := p as CPUParticles3D
		e.one_shot = false
		e.emitting = true
		e.position.x = x
		root.add_child(e)
		x += 0.3
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.1, 0.1, 0.1)
	b.material = glow_mat(Color(1.0, 0.8, 0.4))
	m.mesh = b
	root.add_child(m)
	return root
