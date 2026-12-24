extends SceneTree
## Headless check of the police models (docs/POLICE_MODELS.md), read straight from disk with GLTFDocument, so no editor
## import is needed:
##   godot --headless --path . --script res://tools/pol_models_test.gd
## Checks: the nodes and origins the scripts rely on, hinges, seats and size against CarModel's "suv" and "van", the
## wheels' room at full bump, triangle and surface counts, rotors that clear the machine, the light's direction, feet
## on the ground, the strip link's surface order. Prints "TEST pol_models PASS/FAIL (n failed)". Writes nothing.
## Before the editor import it also prints "Failed loading resource" for the two AO textures: harmless here.

const DIR := "res://assets/models/"
const CARS := {"response": "suv", "van": "van"}
## file -> most triangles, most surfaces
const LIMITS := {
	"pol_response": [13000, 85], "pol_response_lod1": [3400, 16], "pol_response_lod2": [1100, 14],
	"pol_van": [13000, 85], "pol_van_lod1": [3400, 17], "pol_van_lod2": [1100, 14],
	"pol_heli": [7000, 22], "pol_heli_lod1": [1800, 20],
	"pol_spikes": [1400, 5], "pol_spike_link": [80, 2], "pol_cone": [300, 4], "pol_barrier": [500, 7], "pol_sign": [400, 5],
}
const DOOR_NODE := {"driver": "Door_FR", "passenger": "Door_FL", "rear_driver": "Door_RR", "rear_passenger": "Door_RL"}
const WHEEL_W := 0.23         # the game's tyre at radius 0.34

var fails := 0


func check(n: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [n, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func _initialize() -> void:
	for f: String in LIMITS:
		var m := _open(f)
		if m.is_empty():
			check(f + "_loads", false)
			continue
		check(f + "_cost", m.tris <= LIMITS[f][0] and m.surf <= LIMITS[f][1], "%d tris, %d surfaces" % [m.tris, m.surf])
	for k: String in CARS:
		_car(k, CARS[k])
	_heli("pol_heli")
	_heli("pol_heli_lod1")
	_props()
	print("TEST pol_models %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


## {"pos": node -> origin, "v": node -> vertices in the model's space, "mats": node -> [names], "mat_v": material ->
## vertices, "alpha": material -> bool, "tris", "surf"}
func _open(f: String) -> Dictionary:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(DIR + f + ".glb"), st) != OK:
		return {}
	var o := {"pos": {}, "v": {}, "mats": {}, "mat_v": {}, "alpha": {}, "tris": 0, "surf": 0}
	var nodes := st.get_nodes()
	for i in nodes.size():
		var t := Transform3D.IDENTITY
		var j := i
		while j >= 0:
			t = (nodes[j] as GLTFNode).xform * t
			j = (nodes[j] as GLTFNode).parent
		var nm: String = (nodes[i] as GLTFNode).original_name
		o.pos[nm] = t.origin
		var mi: int = (nodes[i] as GLTFNode).mesh
		if mi < 0:
			continue
		var im: ImporterMesh = (st.get_meshes()[mi] as GLTFMesh).mesh
		var all := PackedVector3Array()
		var names := []
		for s in im.get_surface_count():
			var a := im.get_surface_arrays(s)
			var v: PackedVector3Array = t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			all.append_array(v)
			o.surf += 1
			o.tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var mat := im.get_surface_material(s) as BaseMaterial3D
			var mn := mat.resource_name if mat != null else ""
			names.append(mn)
			if mat != null:
				o.alpha[mn] = mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			var had: PackedVector3Array = o.mat_v.get(mn, PackedVector3Array())
			had.append_array(v)
			o.mat_v[mn] = had
		o.v[nm] = all
		o.mats[nm] = names
	return o


static func _box(v: PackedVector3Array) -> AABB:
	var b := AABB(v[0], Vector3.ZERO)
	for p in v:
		b = b.expand(p)
	return b


func _all(m: Dictionary) -> PackedVector3Array:
	var r := PackedVector3Array()
	for n in m.v:
		r.append_array(m.v[n])
	return r


func _car(k: String, style: String) -> void:
	var m := _open("pol_" + k)
	if m.is_empty():
		return
	var st := CarModel.spec(style)
	var want := ["Body", "Bonnet", "Glass", "Interior", "Door_FL", "Door_FR", "Lights_Head", "Lights_Tail", "Lights_Indicator",
		"Lights_Reverse", "Lightbar", "Beacon_L", "Beacon_R", "Seat_Driver", "Seat_Passenger", "Sill_L", "Sill_R", "ExhaustTip"]
	want.append_array(["Door_Slide", "Door_BackL", "Door_BackR"] if k == "van" else ["Door_RL", "Door_RR", "Boot"])
	var missing := want.filter(func(n: String) -> bool: return not m.pos.has(n))
	check(k + "_nodes", missing.is_empty(), str(missing))
	if not missing.is_empty():
		return
	# doors and seats where the game's own are
	var worst := 0.0
	var doors := CarModel.doors_of(style)
	for i in doors.size():
		var h := CarModel.door_hinge(style, i, 1.0)
		var at: Vector3 = m.pos[DOOR_NODE[doors[i].name]]
		worst = maxf(worst, h.distance_to(at))
	check(k + "_hinges", worst < 0.02, "%.3f m off at most" % worst)
	var seat: float = CarModel.seat_point(style, -1.0).distance_to(m.pos["Seat_Driver"])
	check(k + "_seat", seat < 0.02 and m.pos["Door_FR"].x < 0.0, "%.3f m off" % seat)
	# the driver's door swings out, not into the car, with the +1.05 rad police_armed.gd gives it
	var out := INF
	var hinge: Vector3 = m.pos["Door_FR"]
	for p: Vector3 in m.v["Door_FR"]:
		if p.z < hinge.z - 0.8:
			out = minf(out, hinge.x - (hinge + (p - hinge).rotated(Vector3.UP, 1.05)).x)
	check(k + "_door_way", out > 0.3, "back edge %.2f m out" % out)
	# size against the collision box
	var b := _box(_all(m))
	check(k + "_size", absf(b.size.z - float(st.len)) < 0.12 and absf(b.get_center().z) < 0.06 and b.position.y > 0.1,
		"%.2f m long (box %.2f), lowest %.2f" % [b.size.z, float(st.len), b.position.y])
	# the tyres' room: nothing of the body inside a wheel standing still, or 3 cm further up
	var bad := 0
	var r := float(st.wr)
	var hw := WHEEL_W * r / 0.34 * 0.5
	for p: Vector3 in m.v["Body"]:
		for wz: float in [float(st.wz), -CarModel.rear_axle(st)]:
			var side := absf(absf(p.x) - (float(st.hw) - 0.14))
			for up: float in [0.0, 0.03]:
				if side < hw - 0.005 and Vector2(p.y - r - up, p.z - wz).length() < r - 0.005:
					bad += 1
	check(k + "_arches", bad == 0, "%d points inside a tyre" % bad)
	check(k + "_glass", m.alpha.get("glass", false) and not m.alpha.get("glass_tint", false))
	for lod in ["_lod1", "_lod2"]:
		var l := _open("pol_" + k + lod)
		if l.is_empty():
			continue
		var lb := _box(_all(l))
		var ok: bool = l.v.size() == 3 and l.v.has("Body") and l.v.has("Beacon_L") and l.v.has("Beacon_R")
		var lamps: float = _box(l.v["Beacon_L"]).get_center().distance_to(_box(m.v["Beacon_L"]).get_center()) if ok else INF
		check(k + lod, ok and lamps < 0.1 and lb.position.distance_to(b.position) < 0.25 and lb.end.distance_to(b.end) < 0.25 \
			and not l.alpha.get("glass", false), "beacons %.2f m off, corners %.2f and %.2f m off" % [lamps, lb.position.distance_to(b.position), lb.end.distance_to(b.end)])
		var tail: PackedVector3Array = l.mat_v.get("light_tail", PackedVector3Array())
		var tb := _box(tail) if not tail.is_empty() else AABB()
		check(k + lod + "_tail_lamps", tb.end.z < -1.9 and tb.size.x > 1.2, "%.2f m apart at z %.2f" % [tb.size.x, tb.end.z])


func _heli(f: String) -> void:
	var m := _open(f)
	if m.is_empty():
		return
	var ok := true
	for n in {"Body": Vector3.ZERO, "MainRotor": Vector3(0, 3.3, 0), "TailRotor": Vector3(0.27, 2.62, -5.72), "SearchPivot": Vector3(0, 0.66, 1.85)}.keys():
		ok = ok and m.v.has(n)
	ok = ok and m.pos.has("SearchLens")
	check(f + "_nodes", ok)
	if not ok:
		return
	var body: PackedVector3Array = m.v["Body"]
	check(f + "_stands", absf(_box(body).position.y) < 0.02, "skids at %.3f m" % _box(body).position.y)
	# turning rotors: nothing of the body in the main disc outside the hub, or in the tail disc
	var hub: Vector3 = m.pos["MainRotor"]
	var rad := 0.0
	var low := INF
	for p: Vector3 in m.v["MainRotor"]:
		var d := Vector2(p.x - hub.x, p.z - hub.z).length()
		rad = maxf(rad, d)
		if d > 0.4:
			low = minf(low, p.y)
	var hit := 0
	for p in body:
		var d := Vector2(p.x - hub.x, p.z - hub.z).length()
		if d > 0.4 and d < rad + 0.05 and p.y > low - 0.1:
			hit += 1
	check(f + "_main_rotor", hit == 0 and rad > 4.8, "radius %.2f, lowest blade %.2f" % [rad, low])
	var th: Vector3 = m.pos["TailRotor"]
	var x0 := INF
	for p: Vector3 in m.v["TailRotor"]:
		if Vector2(p.y - th.y, p.z - th.z).length() > 0.15:
			x0 = minf(x0, p.x)
	hit = 0
	for p in body:
		if Vector2(p.y - th.y, p.z - th.z).length() < 0.95 and Vector2(p.y - th.y, p.z - th.z).length() > 0.15 and p.x > x0 - 0.02 and p.x < 0.6:
			hit += 1
	check(f + "_tail_rotor", hit == 0, "blades from x %.2f, %d points in the way" % [x0, hit])
	var lens: Vector3 = m.pos["SearchLens"] - m.pos["SearchPivot"]
	check(f + "_light", lens.z > 0.1 and Vector2(lens.x, lens.y).length() < 0.01 and m.mats["SearchPivot"].has("light_search"), str(lens))


func _props() -> void:
	for f in ["pol_spikes", "pol_spike_link", "pol_cone", "pol_barrier", "pol_sign"]:
		var m := _open(f)
		if m.is_empty():
			continue
		var b := _box(_all(m))
		var c := b.get_center()
		check(f, m.v.size() == 1 and m.v.has("Body") and absf(b.position.y) < 0.01 and absf(c.x) < 0.01 and absf(c.z) < 0.01, str(b.size))
	var l := _open("pol_spike_link")
	if not l.is_empty():
		var w := _box(l.v["Body"]).size.x
		check("spike_link_fits", l.mats["Body"][0] == "reflect_white" and w > 0.3 and w < 0.35, "pad first, %.2f m of a 0.35 m step" % w)
