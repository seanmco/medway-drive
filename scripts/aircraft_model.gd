extends RefCounted
## Looks and numbers of the aircraft (scripts/aircraft.gd flies them, scripts/air.gd looks after them). The models are our own
## designs, tools/blender/air_aircraft.py -> assets/models/air_<style>.glb (near), _lod1 (middle), _lod2 (far), origin on the
## ground under the centre of gravity, nose along +Z as a car's. The names are wading birds of the estuary.
##
## STYLES (metres, kg, m/s; local space, +Z nose, +X left, so the pilot's right-hand seat is at -X as in the cars):
##   legs        where each wheel (or skid end) touches the ground; the first is the nosewheel of a plane
##   stall, top  speeds; push: standing thrust as an acceleration; power: thrust x speed as acceleration x speed
##   seat, eye   hips and eyes of the pilot;  boxes: collision [centre, size]
##   letters     [z, height, half width there] of the registration on the body's sides

const STYLES := {
	"dunlin": {"name": "Dunlin trainer", "kind": "plane", "mass": 750.0, "len": 7.2, "hw": 0.75,
		"legs": [Vector3(0, 0, 1.58), Vector3(1.42, 0, -0.48), Vector3(-1.42, 0, -0.48)], "cg": Vector3(0, 0.85, 0.05),
		"stall": 21.0, "top": 58.0, "push": 3.4, "power": 98.0, "roll": 1.5,
		"seat": Vector3(-0.27, 1.09, -0.36), "eye": Vector3(-0.27, 1.78, -0.30), "radius": 0.9,
		"boxes": [[Vector3(0, 1.08, -1.2), Vector3(1.1, 0.8, 6.6)], [Vector3(0, 0.95, 0.1), Vector3(9.1, 0.22, 1.2)], [Vector3(0, 2.0, -4.0), Vector3(0.12, 1.1, 0.9)]],
		"letters": [-2.75, 1.27, 0.345, 0.15]},
	"whimbrel": {"name": "Whimbrel tourer", "kind": "plane", "mass": 1080.0, "len": 7.9, "hw": 0.8,
		"legs": [Vector3(0, 0, 1.96), Vector3(1.36, 0, -0.35), Vector3(-1.36, 0, -0.35)], "cg": Vector3(0, 1.05, 0.15),
		"stall": 23.0, "top": 62.0, "push": 3.0, "power": 100.0, "roll": 1.15,
		"seat": Vector3(-0.28, 1.16, 0.0), "eye": Vector3(-0.28, 1.87, 0.25), "radius": 0.95,
		"boxes": [[Vector3(0, 1.4, -1.2), Vector3(1.15, 1.35, 7.2)], [Vector3(0, 2.32, 0.1), Vector3(10.8, 0.22, 1.4)], [Vector3(0, 2.3, -4.5), Vector3(0.12, 1.2, 1.0)]],
		"letters": [-2.9, 1.42, 0.37, 0.14]},
	"turnstone": {"name": "Turnstone helicopter", "kind": "heli", "mass": 640.0, "len": 7.0, "hw": 1.0,
		"legs": [Vector3(0.92, 0, 1.25), Vector3(-0.92, 0, 1.25), Vector3(0.92, 0, -1.1), Vector3(-0.92, 0, -1.1)], "cg": Vector3(0, 1.1, 0.0),
		"stall": 0.0, "top": 50.0, "push": 0.0, "power": 0.0, "roll": 1.4,
		"seat": Vector3(-0.3, 1.0, -0.26), "eye": Vector3(-0.3, 1.66, -0.16), "radius": 3.9,
		"boxes": [[Vector3(0, 1.18, -0.2), Vector3(1.3, 1.35, 3.6)], [Vector3(0, 1.3, -3.8), Vector3(0.3, 0.6, 3.6)], [Vector3(0, 2.66, -0.2), Vector3(5.4, 0.1, 5.4)]],
		"letters": [-3.1, 1.28, 0.145, 0.03]},
}

## Colour schemes: the three paints of the models, and the letters' colour.
const SCHEMES := {
	"estuary": ["#eceae2", "#1f4f8f", "#c8202a", "#1f4f8f"],
	"marsh": ["#ebe5cf", "#2f6b3f", "#dd9a1e", "#24502f"],
	"sunrise": ["#f0b41c", "#1c1f24", "#c8202a", "#1c1f24"],
	"harbour": ["#a81c26", "#f0ede4", "#20305a", "#f0ede4"],
}

const MOVING := ["prop", "prop_disc", "ail_l", "ail_r", "flap_l", "flap_r", "elev", "rudder", "wheel_l", "wheel_r", "wheel_n", "leg_n", "stick_l", "stick_r",
	"rotor", "rotor_disc", "trotor", "trotor_disc", "nd_speed", "nd_alt", "nd_vsi", "nd_rpm", "nd_att"]
const LOD_AT := [75.0, 280.0, 1700.0]      # m: near up to the first, middle up to the second, far up to the third

static var _scenes := {}
static var _mats := {}


static func glb(style: String, lod: int) -> String:
	return "res://assets/models/air_%s%s.glb" % [style, "" if lod == 0 else "_lod%d" % lod]


## {"root", "lods": [Node3D x 3], "move": {name: [node or null for each lod]}, "rest": {name: Basis}, "paints": [3 materials],
##  "lamps": {red, green, white, beacon materials}, "from_glb"}
static func build(style: String, scheme := "estuary", letters := "") -> Dictionary:
	var st: Dictionary = STYLES.get(style, STYLES.dunlin)
	var cols: Array = SCHEMES.get(scheme, SCHEMES.estuary)
	var out := {"root": Node3D.new(), "lods": [], "move": {}, "rest": {}, "paints": [], "lamps": {}, "from_glb": true, "lod": -1}
	(out.root as Node3D).name = "Model"
	var own := {}
	for i in 3:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(cols[i])
		m.roughness = 0.32
		m.metallic_specular = 0.55
		m.cull_mode = BaseMaterial3D.CULL_DISABLED       # the cabin is seen from inside too
		own["paint_" + "abc"[i]] = m
		out.paints.append(m)
	for k in [["lamp_red", "#ff2a18"], ["lamp_green", "#18e050"], ["lamp_white", "#fff2d6"], ["lamp_beacon", "#ff2a10"]]:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(k[1]).darkened(0.35)
		m.emission_enabled = true
		m.emission = Color(k[1])
		m.emission_energy_multiplier = 0.0
		own[k[0]] = m
		out.lamps[k[0]] = m
	for lod in 3:
		var path := glb(style, lod)
		if not _scenes.has(path):
			_scenes[path] = load(path) if ResourceLoader.exists(path) else null
		var ps: PackedScene = _scenes[path]
		var n := Node3D.new()
		if ps == null:
			out.from_glb = false
			_stand_in(n, st, own.paint_a)
		else:
			var inst := ps.instantiate()
			n.add_child(inst)
			for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
				for s in mi.mesh.get_surface_count():
					var src := mi.mesh.surface_get_material(s)
					var key: String = src.resource_name if src else ""
					mi.set_surface_override_material(s, own[key] if own.has(key) else material(key))
				var nm := String(mi.name)
				if nm in MOVING:
					if not out.move.has(nm):
						out.move[nm] = [null, null, null]
						out.rest[nm] = mi.basis
					out.move[nm][lod] = mi
				if nm.ends_with("_disc") or nm.begins_with("nd_"):
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					if nm.ends_with("_disc"): mi.visible = false
		n.name = "Lod%d" % lod
		n.visible = false
		out.root.add_child(n)
		out.lods.append(n)
		if letters != "" and lod < 2:
			_letters(n, st, letters, Color(cols[3]))
	return out


## Which of the three is drawn, by the distance to the camera.
static func set_lod(parts: Dictionary, dist: float) -> void:
	var want := 3
	for i in 3:
		if dist < float(LOD_AT[i]) * (1.06 if int(parts.lod) == i else 1.0):
			want = i
			break
	if want == int(parts.lod):
		return
	parts.lod = want
	for i in 3:
		(parts.lods[i] as Node3D).visible = i == want


## Turn a moving part from its place at rest: `ang` about its own axis (Vector3.RIGHT along a hinge, and so on).
static func turn(parts: Dictionary, name: String, axis: Vector3, ang: float) -> void:
	if not parts.move.has(name):
		return
	var l := int(parts.lod)
	if l < 0 or l > 2:
		return
	var n: Node3D = parts.move[name][l]
	if n != null:
		n.basis = (parts.rest[name] as Basis) * Basis(axis, ang)


static func show_part(parts: Dictionary, name: String, on: bool) -> void:
	if parts.move.has(name):
		for n in parts.move[name]:
			if n != null:
				(n as Node3D).visible = on


## Paint gets dull and dark with damage, burnt black when wrecked, as CarModel.set_damage() does to a car.
static func set_damage(parts: Dictionary, scheme: String, dmg: float, wrecked: bool) -> void:
	var cols: Array = SCHEMES.get(scheme, SCHEMES.estuary)
	for i in 3:
		var m: StandardMaterial3D = parts.paints[i]
		var c := Color(cols[i])
		m.albedo_color = Color(0.05, 0.045, 0.04) if wrecked else c.lerp(Color(0.2, 0.18, 0.16), clampf(dmg / 100.0, 0.0, 1.0) * 0.55)
		m.roughness = 0.95 if wrecked else lerpf(0.32, 0.8, dmg / 100.0)


static func material(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.roughness = 0.75
	match key:
		"glass":
			m.albedo_color = Color(0.55, 0.68, 0.74, 0.16)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.05
			m.metallic_specular = 0.8
		"glass_far":
			m.albedo_color = Color("#26333d")
			m.roughness = 0.15
		"rubber":
			m.albedo_color = Color("#1a1a1c")
		"metal":
			m.albedo_color = Color("#a9adb2")
			m.metallic = 0.7
			m.roughness = 0.4
		"blur":
			m.albedo_color = Color(0.35, 0.36, 0.38, 0.13)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_:
			m.albedo_color = Color.html(key) if key.begins_with("#") and Color.html_is_valid(key) else Color(0.5, 0.5, 0.5)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			if key in ["#58d088", "#f2f2ec", "#ffffff"]:           # the dials glow a little, or nobody could read them at night
				m.emission_enabled = true
				m.emission = m.albedo_color
				m.emission_energy_multiplier = 0.35
	_mats[key] = m
	return m


static func _letters(n: Node3D, st: Dictionary, s: String, col: Color) -> void:
	var l: Array = st.letters
	for side in [-1.0, 1.0]:
		var t := Label3D.new()
		t.text = s
		t.font_size = 96
		t.outline_size = 0
		t.pixel_size = 0.0034 if st.kind == "plane" else 0.0019
		t.modulate = col
		t.shaded = true
		t.double_sided = false
		t.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		t.no_depth_test = false
		t.position = Vector3(side * (float(l[2]) + 0.012), float(l[1]), float(l[0]))
		# a label faces +Z: turned to the side, and in with the narrowing tail
		t.basis = Basis(Vector3.UP, side * (PI * 0.5 + float(l[3])))
		n.add_child(t)


static func _stand_in(n: Node3D, st: Dictionary, mat: Material) -> void:
	for b in st.boxes:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = b[1]
		mi.mesh = bm
		mi.position = b[0]
		mi.material_override = mat
		n.add_child(mi)
