extends Node3D
## The hand torch (OWNER_REQUESTS_2_0 section 3): a small torch body held in the figure's left hand (figure.gd
## attach point "hand_l"; the right hand is the weapon / punch hand) and a SpotLight3D that shines where the
## player faces, a little down. Made and driven by scripts/inventory.gd; nothing to wire by hand.
## Shadows only on High quality and up (main.gd quality >= 2); on Low and Medium the light casts none.
## Cost: one SpotLight3D (only while lit) and a few basis sums a frame while held.

const PITCH_DOWN := 0.14          # rad the beam points below level
const BODY_LEN := 0.2

var light: SpotLight3D
var body: MeshInstance3D
var lit := false
var shadows := false
## Level direction the beam points (the figure's facing, its -Z); set each frame by the inventory.
var forward := Vector3(0, 0, -1)
var _hand: Node3D = null


func _init() -> void:
	name = "Torch"
	body = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.022
	cm.bottom_radius = 0.018
	cm.height = BODY_LEN
	cm.radial_segments = 10
	cm.rings = 1
	body.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.1, 0.11)
	mat.roughness = 0.6
	body.material_override = mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body)
	light = SpotLight3D.new()
	light.name = "Beam"
	light.visible = false
	light.light_color = Color(1.0, 0.95, 0.84)
	light.light_energy = 3.2
	light.spot_range = 26.0
	light.spot_angle = 22.0
	light.spot_angle_attenuation = 0.8
	light.spot_attenuation = 1.2
	light.shadow_enabled = false
	light.light_specular = 0.4
	add_child(light)


## Light values from an items.json "light" entry: range, angle, energy, colour.
func configure(spec: Dictionary) -> void:
	light.spot_range = float(spec.get("range", light.spot_range))
	light.spot_angle = float(spec.get("angle", light.spot_angle))
	light.light_energy = float(spec.get("energy", light.light_energy))
	if spec.has("colour"):
		light.light_color = Color.html(str(spec.colour))


## The model of what is held: an id of data/items.json that is also a model of scripts/story_items.gd.
func set_model(id: String) -> void:
	var items: GDScript = load("res://scripts/story_items.gd")
	if items.has_model(id) and body.mesh != items.mesh(id):
		body.mesh = items.mesh(id)
		body.material_override = items.material()


## Hold it in this attach point (the figure's "hand_l"), or null to put it away (hidden, kept for reuse).
func hold(hand: Node3D) -> void:
	_hand = hand
	if get_parent() != null:
		get_parent().remove_child(self)
	if hand != null:
		hand.add_child(self)
		position = Vector3(0, -0.04, 0.03)
	visible = hand != null
	_apply()


func set_lit(on: bool) -> void:
	lit = on
	_apply()


## High quality (main.gd quality >= 2): the beam casts shadows; otherwise none.
func set_shadows(on: bool) -> void:
	shadows = on
	light.shadow_enabled = on


func held() -> bool:
	return _hand != null and is_instance_valid(_hand) and is_inside_tree()


func _apply() -> void:
	light.visible = lit and held()
	light.shadow_enabled = shadows


## Point the body and the beam along forward (the figure's arm swings; the beam should not).
func _process(_dt: float) -> void:
	if not held():
		return
	var fwd := Vector3(forward.x, 0.0, forward.z)
	if fwd.length_squared() < 0.0001:
		fwd = Vector3(0, 0, -1)
	fwd = fwd.normalized()
	var dir := (fwd * cos(PITCH_DOWN) + Vector3.DOWN * sin(PITCH_DOWN)).normalized()
	var b := Basis.looking_at(dir, Vector3.UP)       # -Z along dir (a SpotLight3D shines down its -Z)
	light.global_basis = b
	# the cylinder's axis is Y: lay it along the beam
	body.global_basis = b * Basis(Vector3.RIGHT, -PI * 0.5)
