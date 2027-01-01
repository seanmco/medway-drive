extends Node
## Materials for the figures made with chars/kit (Sam Ash, Kit Coty and later ones): the entry "mats" in NEW_MODELS.
## It goes by the END of a material's name (SamA_skin, Kit_hair ...), so one script serves everybody.
## Files that belong beside it: cards.gdshader, cards_soft.gdshader, legs.gdshader, skin.gdshader.
const CARDS := preload("res://chars/cards.gdshader")
const SOFT := preload("res://chars/cards_soft.gdshader")
const LEGS := preload("res://chars/legs.gdshader")
const SKIN := preload("res://chars/skin.gdshader")
static var gain := 1.0
static var _mats := {}


func _material(src: Material, near: bool) -> Material:
	if src == null or src.resource_name == "":
		return src
	var id := src.resource_name + ("" if near else "_mid")
	if _mats.has(id):
		return _mats[id]
	var kind := src.resource_name.get_slice("_", src.resource_name.get_slice_count("_") - 1)
	var b := src as BaseMaterial3D
	var r: Material
	if kind in ["hair", "brow", "lash"]:
		var c := ShaderMaterial.new()
		c.shader = CARDS
		c.set_shader_parameter("strands", b.albedo_texture)
		c.set_shader_parameter("gain", gain)
		if kind != "hair":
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
	elif kind in ["jeans", "skin"]:
		var j := ShaderMaterial.new()
		j.shader = LEGS if kind == "jeans" else SKIN
		j.set_shader_parameter("albedo", b.albedo_texture)
		j.set_shader_parameter("bumps", b.normal_texture)
		j.set_shader_parameter("bump", b.normal_scale)
		j.set_shader_parameter("rough", b.roughness_texture)
		j.set_shader_parameter("gain", gain)
		r = j
	else:
		var d := b.duplicate() as StandardMaterial3D
		d.vertex_color_use_as_albedo = kind == "far"
		match kind:
			"cornea":
				d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				d.albedo_color = Color(1, 1, 1, 0.03)
				d.roughness = 0.03
				d.metallic_specular = 0.5
			"eye":
				d.roughness = 0.25
			_:
				d.metallic_specular = 0.3
				d.cull_mode = BaseMaterial3D.CULL_DISABLED
		if kind != "cornea":
			d.albedo_color = Color(d.albedo_color.r * gain, d.albedo_color.g * gain, d.albedo_color.b * gain, d.albedo_color.a)
		r = d
	_mats[id] = r
	return r
