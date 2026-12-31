extends Node3D
## Robson, hero figure: near, middle and far model, day and night clothes, poses.
## play("arms_folded") etc.; night = true puts the navy jacket on.
const GLB := preload("res://robson/robson_hero.glb")
const CARDS := preload("res://robson/cards.gdshader")
const SOFT := preload("res://robson/cards_soft.gdshader")
const NEAR_END := 9.0
const MID_END := 28.0
const POSES := ["idle", "arms_folded", "finger_on_chin", "flexing", "asleep_in_chair", "walk"]
const WALK_SPEED := 1.275   ## metres a second at which the feet do not slide
@export var night := false: set = set_night
@export var pose := "idle"
@export var start_at := 0.0
@export_range(-1, 2) var only_model := -1   ## -1 = by distance, 0 near, 1 middle, 2 far (for tests)
static var gain := 1.0   ## all his colours times this, in Godot only (the blend and the textures keep theirs)
static var _mats := {}
var anim: AnimationPlayer
var _parts: Array[MeshInstance3D] = []

func _ready() -> void:
	var g := GLB.instantiate()
	add_child(g)
	g.rotation.y = 0.0
	anim = g.find_child("AnimationPlayer", true, false)
	for n in anim.get_animation_list():
		anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for m in g.find_children("*", "MeshInstance3D", true, false):
		_parts.append(m)
		for s in m.mesh.get_surface_count():
			m.set_surface_override_material(s, _material(m.mesh.surface_get_material(s), not String(m.name).begins_with("L2")))
		m.lod_bias = 100.0
		var l := int(String(m.name).substr(1, 1))
		if only_model < 0:
			m.visibility_range_begin = [0.0, NEAR_END, MID_END][l]
			m.visibility_range_end = [NEAR_END, MID_END, 0.0][l]
			m.visibility_range_begin_margin = 0.0 if l == 0 else 0.4
			m.visibility_range_end_margin = 0.4 if l < 2 else 0.0
		if l == 2 or String(m.name).contains("eyelash") or String(m.name).contains("brows"):
			m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	set_night(night)
	play(pose, 0.0)
	anim.seek(start_at, true)

func play(p: String, blend := 0.35) -> void:
	pose = p
	if anim:
		anim.play(p + ("_night" if night else ""), blend)

func set_night(v: bool) -> void:
	night = v
	for m in _parts:
		var n := String(m.name)
		var on := true
		if n.contains("puffer") or n.contains("_night"):
			on = v
		elif n.contains("shirt") or n.contains("arms") or n.contains("_day"):
			on = not v
		if only_model >= 0 and int(n.substr(1, 1)) != only_model:
			on = false
		m.visible = on
	if anim and anim.is_playing():
		var t := anim.current_animation_position
		play(pose, 0.0)
		anim.seek(t, true)

func _material(src: Material, near: bool) -> Material:
	var n := src.resource_name
	var id := n + ("" if near else "_mid")
	if _mats.has(id):
		return _mats[id]
	var b := src as BaseMaterial3D
	var r: Material
	if n in ["Robson_hair", "Robson_beard", "Robson_brow", "Robson_lash"]:
		var c := ShaderMaterial.new()
		c.shader = CARDS
		c.set_shader_parameter("strands", b.albedo_texture)
		if n != "Robson_hair":
			c.set_shader_parameter("back", 0.04)
			c.set_shader_parameter("rough", 0.75)
		if near:
			var f := c.duplicate() as ShaderMaterial
			f.shader = SOFT
			c.next_pass = f
		else:
			c.set_shader_parameter("cut", 0.40)
			c.set_shader_parameter("mip_gain", 0.25)
		r = c
	else:
		var d := b.duplicate() as StandardMaterial3D
		d.vertex_color_use_as_albedo = n == "Robson_far"
		match n:
			"Robson_skin":
				# (no subsurface scattering: one such material makes Godot build a second, four times larger set of ALL shaders of the
				# game, which cost 0.6 s stops on the first drive into town; his face looks the same without)
				d.metallic_specular = 0.4
				d.backlight_enabled = true
				d.backlight = Color(0.10, 0.022, 0.012)
			"Robson_cornea":
				d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				d.albedo_color = Color(1, 1, 1, 0.03)
				d.roughness = 0.03
				d.metallic_specular = 0.5
			"Robson_eye":
				d.roughness = 0.25
			_:
				d.metallic_specular = 0.3
				d.cull_mode = BaseMaterial3D.CULL_DISABLED
		r = d
	if r is StandardMaterial3D and n != "Robson_cornea":
		r.albedo_color = Color(r.albedo_color.r * gain, r.albedo_color.g * gain, r.albedo_color.b * gain, r.albedo_color.a)
	elif r is ShaderMaterial:
		r.set_shader_parameter("gain", gain)
		if r.next_pass: r.next_pass.set_shader_parameter("gain", gain)
	_mats[id] = r
	return r
