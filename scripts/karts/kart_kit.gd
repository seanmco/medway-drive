extends RefCounted
## Builds the kart and the circuit parts from their .glb files: every mesh is joined to one surface with one shared
## material (shaders/kart_kit.gdshader), so a kart is 6 draw calls near and the parts are one each.
const DIR := "res://assets/karts/"
const LOD_NEAR := 12.0                # m: the near kart up to here
const LOD_MID := 45.0                 # m: the middle one up to here, then the far one
const LOD_PART := {"start_gantry": 90.0, "flood_mast": 90.0, "pit_board": 30.0, "pit_sign": 40.0}      # m: circuit parts; the others 35
const COLOURS := {"red": Color("#b3161a"), "blue": Color("#1b50a8"), "yellow": Color("#e3ac10"), "green": Color("#1c7a3c"), "orange": Color("#dd5a12"), "white": Color("#dcdcd6")}
const MOVING := ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR", "SteeringWheel"]
static var _scenes := {}
static var _mat: ShaderMaterial

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new(); _mat.shader = load("res://shaders/kart_kit.gdshader")
	return _mat

static func joined(m: Mesh) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var ix := PackedInt32Array()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s); var bm := m.surface_get_material(s) as BaseMaterial3D; var o := v.size()
		var name := bm.resource_name; var col := bm.albedo_color; col.a = 1.0 if name == "paint" else 0.0
		var k: int = a[Mesh.ARRAY_VERTEX].size(); v.append_array(a[Mesh.ARRAY_VERTEX]); n.append_array(a[Mesh.ARRAY_NORMAL])
		var sh = a[Mesh.ARRAY_COLOR]
		for i in k:
			c.append(col); uv.append(Vector2(bm.metallic, bm.roughness)); uv2.append(Vector2(sh[i].r if sh != null else 1.0, 1.0 if name.begins_with("lamp_") else 0.0))
		for i in a[Mesh.ARRAY_INDEX]: ix.append(o + i)
	var r := []; r.resize(Mesh.ARRAY_MAX); r[Mesh.ARRAY_VERTEX] = v; r[Mesh.ARRAY_NORMAL] = n; r[Mesh.ARRAY_COLOR] = c; r[Mesh.ARRAY_TEX_UV] = uv; r[Mesh.ARRAY_TEX_UV2] = uv2; r[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r); am.surface_set_material(0, material()); return am

## file name -> {node name: [ArrayMesh or null, Transform3D]}
static func parts_of(file: String) -> Dictionary:
	if not _scenes.has(file):
		var d := {}; var root: Node = (load(DIR + file + ".glb") as PackedScene).instantiate()
		for c in root.find_children("*", "Node3D", true, false):
			var mi := c as MeshInstance3D
			d[String(c.name)] = [joined(mi.mesh) if mi != null else null, (c as Node3D).transform]
		root.free(); _scenes[file] = d
	return _scenes[file]

static func _ranged(mesh: Mesh, name: String, from: float, to: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.name = name; mi.mesh = mesh; mi.visibility_range_begin = from; mi.visibility_range_end = to; return mi

## A kart, nose +Z, origin on the ground between the axles. The nodes Wheel_FL, _FR, _RL, _RR and SteeringWheel hold all
## three levels of detail, so turn those. `only`: 0, 1 or 2 shows one level at every distance (for looking at it).
static func kart(colour: Color, only := -1) -> Node3D:
	var root := Node3D.new(); root.name = "Kart"; var files := ["kart", "kart_lod1", "kart_lod2"]; var lim := [0.0, LOD_NEAR, LOD_MID, 0.0]
	for n in ["Body"] + MOVING:
		var hold := Node3D.new(); hold.name = n; hold.transform = parts_of("kart")[n][1]; root.add_child(hold)
		for q in 3:
			if only >= 0 and q != only: continue
			var mi := _ranged(parts_of(files[q])[n][0], ["Near", "Mid", "Far"][q], 0.0 if only >= 0 else lim[q], 0.0 if only >= 0 else lim[q + 1])
			mi.custom_aabb = AABB(hold.transform.affine_inverse() * Vector3(-0.7, 0, -1), Vector3.ZERO).expand(hold.transform.affine_inverse() * Vector3(0.7, 0.7, 1))
			hold.add_child(mi)
	for n in parts_of("kart"):
		if parts_of("kart")[n][0] == null:
			var m := Marker3D.new(); m.name = n; m.transform = parts_of("kart")[n][1]; root.add_child(m)
	paint(root, colour); return root

static func paint(node: Node, colour: Color) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false): mi.set_instance_shader_parameter("paint", colour)

## steer: radians, + = left (as in the game). roll: radians the wheels have rolled forwards.
static func pose(k: Node3D, steer: float, roll: float) -> void:
	var home := parts_of("kart")
	for n in MOVING:
		var t: Transform3D = home[n][1]; var b := t.basis
		if n == "SteeringWheel": b = b * Basis(Vector3.UP, steer * 3.0)
		else: b = (Basis(Vector3.UP, steer) if n in ["Wheel_FL", "Wheel_FR"] else Basis()) * Basis(Vector3.RIGHT, roll)
		(k.get_node(n) as Node3D).basis = b

## A circuit part with its far model. Nodes keep their names; a node "X_far" is what is drawn instead of the others far off.
static func part(file: String, colour := Color("#b3161a"), only := -1) -> Node3D:
	var root := Node3D.new(); root.name = file; var d := parts_of(file); var lim: float = LOD_PART.get(file, 35.0)
	for n in d:
		if d[n][0] == null: continue
		var far: bool = n.ends_with("_far")
		if only >= 0 and far != (only == 1): continue
		var mi := _ranged(d[n][0], n, lim if far and only < 0 else 0.0, 0.0 if far or only >= 0 or not d.has("Part_far") else lim); mi.transform = d[n][1]; root.add_child(mi)
		if d.has("Part_far") and only < 0: mi.custom_aabb = (d["Part"][0] as Mesh).get_aabb().merge((d["Part_far"][0] as Mesh).get_aabb()) if d[n][1].origin == Vector3.ZERO else AABB()
	paint(root, colour); return root
