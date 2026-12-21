extends RefCounted
## Looks and sizes of the drivable boats (2.0.0): Mags's open motor launch and the RIB Brice's men chase in.
## The models are Blender exports (tools/blender/boat_models.py -> assets/models/boat_launch.glb, boat_rib.glb)
## with their origin on the design waterline, midships, bow along +Z (the way a car's nose points). Material
## names in the .glb are "#rrggbb" colours or "glass"; they are swapped here for the game's own plain
## materials, double-sided (the open hull's inner skin is a single sheet). If a .glb is missing (not imported
## yet) a box-and-wedge stand-in of the same size is built instead, so physics and tests never depend on it.
##
## STYLES keys (metres, kg, kW, m/s; local space, +Z bow, -X starboard = the helm side, like a car's driver):
##   len, hw           hull length and half beam (for the RIB, out to the tubes)
##   keel, sheer       keel depth below the waterline (negative) and gunwale height above it, midships
##   mass, kw, top     all-up mass, engine power, flat-water top speed
##   push              static thrust as an acceleration (m/s2): thrust at low speed = mass * push
##   turn              yaw rate at full helm (rad/s) at cruising speed
##   seat              hips of the seated (or, on the RIB, straddling) driver
##   eye               driver's eye, for a first-person camera
##   prop              propeller position (thrust is only made while it is under water)
##   glb               model path

const STYLES := {
	"launch": {
		"name": "Motor launch", "len": 5.6, "hw": 1.0, "keel": -0.34, "sheer": 0.5,
		"mass": 650.0, "kw": 45.0, "top": 17.5, "push": 3.2, "turn": 0.95,
		"seat": Vector3(-0.42, 0.24, -0.45), "eye": Vector3(-0.42, 1.0, -0.35),
		"prop": Vector3(0.0, -0.75, -3.05), "glb": "res://assets/models/boat_launch.glb",
		"colour": "#27463c",
	},
	"rib": {
		"name": "RIB", "len": 6.4, "hw": 1.4, "keel": -0.42, "sheer": 0.56,
		"mass": 950.0, "kw": 110.0, "top": 22.0, "push": 3.8, "turn": 1.05,
		"seat": Vector3(0.0, 0.6, -0.55), "eye": Vector3(0.0, 1.45, -0.45),
		"prop": Vector3(0.0, -1.1, -3.5), "glb": "res://assets/models/boat_rib.glb",
		"colour": "#5b6066",
	},
}

static var _mats := {}
static var _scenes := {}


## The boat's look as a Node3D (origin on the waterline). from_glb tells whether the Blender model was used.
static func build(style: String) -> Dictionary:
	var st: Dictionary = STYLES.get(style, STYLES.launch)
	var root := Node3D.new()
	root.name = "BoatModel"
	var ps: PackedScene = null
	var path: String = st.glb
	if _scenes.has(path):
		ps = _scenes[path]
	elif ResourceLoader.exists(path):
		ps = load(path) as PackedScene
		_scenes[path] = ps
	if ps != null:
		var inst := ps.instantiate()
		root.add_child(inst)
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			m3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			for s in m3.mesh.get_surface_count():
				var src := m3.mesh.surface_get_material(s)
				m3.set_surface_override_material(s, material(src.resource_name if src else ""))
		return {"root": root, "from_glb": true}
	_stand_in(root, st)
	return {"root": root, "from_glb": false}


## A plain material for a Blender material name: "#rrggbb" or "glass"; anything else is a mid grey.
static func material(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.8
	if key == "glass":
		m.albedo_color = Color(0.12, 0.16, 0.2, 0.45)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.08
		m.metallic_specular = 0.9
	elif key.begins_with("#") and key.length() >= 7:
		m.albedo_color = Color.html(key.substr(0, 7))
	else:
		m.albedo_color = Color(0.5, 0.5, 0.5)
	_mats[key] = m
	return m


## Box hull with a wedge bow, the same size as the model.
static func _stand_in(root: Node3D, st: Dictionary) -> void:
	var L: float = st.len
	var hw: float = st.hw
	var k: float = st.keel
	var s: float = st.sheer
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(hw * 2.0, s - k, L * 0.7)
	body.mesh = bm
	body.position = Vector3(0, (s + k) * 0.5, -L * 0.15)
	body.material_override = material(str(st.colour))
	root.add_child(body)
	var bow := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(hw * 2.0, L * 0.3, s - k)
	bow.mesh = pm
	# the prism's apex (+Y) turned to point along +Z
	bow.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, (s + k) * 0.5, L * 0.35))
	bow.material_override = material(str(st.colour))
	root.add_child(bow)
	var eng := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.45, 0.6, 0.55)
	eng.mesh = em
	eng.position = Vector3(0, s + 0.1, -L * 0.5 - 0.25)
	eng.material_override = material("#1c1e21")
	root.add_child(eng)
