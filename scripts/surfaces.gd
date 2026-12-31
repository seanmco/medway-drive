extends RefCounted
## The layered surfaces of walls, roofs, roads and pavements (2.6.0): brick, render, tiles, slate, tarmac, slabs, kerbstones.
## The textures are in assets/surf, the shaders are shaders/surf_wall, surf_roof and surf_ground. Which surface a house or a
## road gets is worked out in the shaders from the colour the map gives it. Landmarks and hand-made streets keep their own.
##   main.gd _setup_world():     Surfaces.put_on(self)      (after layer_mats, wall_mat and tiles_mat are made)
##   main.gd _apply_quality():   Surfaces.quality(self)

const DIR := "res://assets/surf/"
const L_PAVE := 3        # tile_builder.gd
const L_MINOR := 5


## Gives the game's shared wall, roof, road and pavement materials their pictures. Roads and pavements change to the new
## ground shader here; fields, paths, markings and water stay as they are.
static func put_on(g: Node) -> void:
	# the pavement shared its material with the fields: it needs one of its own now (main.gd also cuts it over tunnels)
	var pave := (g.layer_mats[L_PAVE] as ShaderMaterial).duplicate() as ShaderMaterial
	pave.set_shader_parameter("kerb", true)
	g.layer_mats[L_PAVE] = pave
	var ground: Shader = load("res://shaders/surf_ground.gdshader")
	for m: ShaderMaterial in [pave, g.layer_mats[L_MINOR]]:
		m.shader = ground
		_pictures(m, "ground")
	for m: ShaderMaterial in [g.wall_mat, g.tiles_mat]:
		_pictures(m, "wall")
	quality(g)


## Low takes the simple version: colour only, one texture read.
static func quality(g: Node) -> void:
	if g.tiles_mat == null or g.layer_mats.is_empty():
		return               # the settings are read before the materials are made
	for m: ShaderMaterial in [g.layer_mats[L_PAVE], g.layer_mats[L_MINOR], g.wall_mat, g.tiles_mat]:
		m.set_shader_parameter("simple", g.quality == 0)


static func _pictures(m: ShaderMaterial, what: String) -> void:
	m.set_shader_parameter("ch", load(DIR + what + "_ch.webp"))
	m.set_shader_parameter("nra", load(DIR + what + "_nra.webp"))
