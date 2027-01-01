extends Node3D
## A car's boot (or a van's back doors, a pickup's tailgate) open, with things lying in it. The baked bodies
## (assets/cars/car_<style>.res) have the lid joined into the body; LIDS says which triangles it is, so while the boot is
## open the near body is drawn without them and the lid as a piece of its own on its hinge. Shut again, the car has its
## own meshes back. Looks only: the collision box does not change, and nothing is drawn or worked out for shut boots.
##
##   var b := CarBoot.open_on(car_or_shell)     # null: no doors, a lofted body, a bus
##   b.put(node, size)                          # lay a thing in it (kept clear of what is there); put_all() for several
##   b.shut()                                   # swings to, then puts the car back as it was and frees itself
##   b.floor_world()                            # where things lie
## The parcel shelf ("Shelf") and the two thin panels under it are left out while the boot is open: the load needs the room. So is "Inner", what stands in a saloon's boot.
## The table is printed by tools/bake_boots.gd (after tools/bake_cars.gd).

const SWING := 0.7
const LIDS := {
	"hatch": {"Boot": {"at": Vector3(0, 1.373, -1.43), "runs": {"paint": [10572, 11478], "glass": [0, 420], "trim": [7104, 7980, 15186, 15426]}, "sill": [[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], [-1.982, -1.981, -1.978, -1.971, -1.964, -1.953, -1.938], [-2.019, -2.017, -2.014, -2.007, -2.0, -1.989, -1.972], [-2.019, -2.017, -2.014, -2.007, -2.0, -1.989, -1.971]]}, "Plate_R": {"at": Vector3(0, 0.721, -1.988), "runs": {"trim": [15498, 15570]}}, "Shelf": {"at": Vector3(0.716, 0.868, -1.493), "wide": 0.79, "z0": -1.78, "runs": {"trim": [10842, 10848, 13074, 13086]}}},
	"civic": {"Boot": {"at": Vector3(0, 1.366, -1.05), "runs": {"paint": [8994, 10068], "glass": [0, 624], "trim": [6540, 7584, 16266, 16506, 15822, 16206], "tail": [0, 744]}, "sill": [[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], [-2.263, -2.261, -2.258, -2.251, -2.243, -2.231, -2.212], [-2.265, -2.263, -2.259, -2.252, -2.244, -2.232, -2.212], [-2.267, -2.264, -2.261, -2.254, -2.246, -2.234, -2.214]]}, "Plate_R": {"at": Vector3(0, 0.76, -2.229), "runs": {"trim": [16578, 16650]}}, "Shelf": {"at": Vector3(0.735, 0.895, -1.55), "wide": 0.823, "z0": -2.0, "runs": {"trim": [10626, 10632, 12858, 12870]}}},
	"fiesta": {"Boot": {"at": Vector3(0, 1.398, -1.42), "runs": {"paint": [12117, 12768], "glass": [0, 240], "trim": [5640, 5916]}, "sill": [[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], [-2.0, -1.998, -1.995, -1.989, -1.981, -1.97, -1.957], [-2.007, -2.005, -2.001, -1.995, -1.987, -1.976, -1.964], [-2.007, -2.003, -1.999, -1.995, -1.986, -1.975, -1.939]]}, "Plate_R": {"at": Vector3(0, 0.746, -1.975), "runs": {"trim": [14376, 14448]}}, "Shelf": {"at": Vector3(0.719, 0.944, -1.51), "wide": 0.791, "z0": -1.77, "runs": {"trim": [6144, 6150]}}},
	"golf": {"Boot": {"at": Vector3(0, 1.439, -1.6), "runs": {"paint": [8040, 9180], "glass": [0, 180], "trim": [8664, 9708, 18318, 18486, 18018, 18258], "tail": [0, 456]}, "sill": [[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], [-2.081, -2.114, -2.079, -2.077, -2.073, -2.068, -2.063], [-2.117, -2.116, -2.114, -2.111, -2.108, -2.103, -2.097], [-2.121, -2.12, -2.118, -2.115, -2.111, -2.106, -2.101]]}, "Plate_R": {"at": Vector3(0, 0.77, -2.091), "runs": {"trim": [18558, 18630]}}, "Shelf": {"at": Vector3(0.783, 0.854, -1.43), "wide": 0.82, "z0": -1.91, "runs": {"trim": [12546, 12552, 14778, 14790]}}},
	"wedge": {"Boot": {"at": Vector3(0, 0.861, -1.79), "runs": {"paint": [11700, 12276], "trim": [6546, 6762]}}, "Plate_R": {"at": Vector3(0, 0.491, -2.381), "runs": {"trim": [14502, 14574]}}},
	"gt": {"Boot": {"at": Vector3(0, 0.929, -1.88), "runs": {"paint": [14805, 15033]}}, "Plate_R": {"at": Vector3(0, 0.56, -2.349), "runs": {"trim": [14376, 14448]}}},
	"van": {"Door_BackL": {"at": Vector3(0.778, 0, -2.596), "runs": {"paint": [12930, 13206], "trim": [7584, 7620, 9300, 9306]}}, "Door_BackR": {"at": Vector3(-0.778, 0, -2.596), "runs": {"paint": [13206, 13482], "trim": [9366, 9372]}}, "Plate_R": {"at": Vector3(0, 0.545, -2.694), "runs": {"trim": [9690, 9762]}}},
	"suv": {"Boot": {"at": Vector3(0, 1.584, -1.74), "runs": {"paint": [8385, 8931], "glass": [0, 324], "trim": [11631, 11931]}, "sill": [[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -2.153], [-2.234, -2.233, -2.229, -2.222, -2.207, -2.186, -2.156], [-2.265, -2.264, -2.26, -2.252, -2.238, -2.216, -2.187], [-2.272, -2.271, -2.266, -2.258, -2.244, -2.223, -2.194]]}, "Plate_R": {"at": Vector3(0, 0.89, -2.239), "runs": {"trim": [14349, 14421]}}, "Shelf": {"at": Vector3(0.73, 1.128, -1.409), "wide": 0.86, "z0": -2.05, "runs": {"trim": [12417, 12423]}}},
	"estate": {"Boot": {"at": Vector3(0, 1.398, -1.99), "runs": {"paint": [11814, 12852], "glass": [0, 48], "trim": [5442, 5718]}, "lining": ["trim", 5706, 5718], "sill": [[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -2.284], [-2.331, -2.33, -2.329, -2.324, -2.318, -2.307, -2.289], [-2.338, -2.337, -2.336, -2.331, -2.324, -2.312, -2.294], [-2.338, -2.337, -2.335, -2.332, -2.322, -2.312, -2.294]]}, "Plate_R": {"at": Vector3(0, 0.766, -2.329), "runs": {"trim": [13602, 13674]}}, "Shelf": {"at": Vector3(0.73, 0.884, -1.429), "wide": 0.83, "z0": -2.16, "runs": {"trim": [6108, 6114]}}},
	"hothatch": {"Boot": {"at": Vector3(0, 1.382, -1.34), "runs": {"paint": [13779, 14730], "glass": [0, 336], "trim": [7983, 8307, 14553, 14613, 14457, 14553], "tail": [0, 336]}, "sill": [[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], [-2.034, -2.033, -2.031, -2.026, -2.02, -2.013, -2.003], [-2.041, -2.039, -2.037, -2.032, -2.026, -2.018, -2.009], [-2.049, -2.047, -2.045, -2.04, -2.034, -2.026, -2.017]]}, "Plate_R": {"at": Vector3(0, 0.801, -2.002), "runs": {"trim": [14685, 14757]}}, "Shelf": {"at": Vector3(0.755, 0.945, -1.42), "wide": 0.81, "z0": -1.78, "runs": {"trim": [8913, 8919]}}},
	"coupe": {"Boot": {"at": Vector3(0, 0.962, -1.6), "runs": {"paint": [13992, 14520]}}, "Plate_R": {"at": Vector3(0, 0.56, -2.228), "runs": {"trim": [14868, 14940]}}, "Inner": {"at": Vector3(0, 0, 0), "runs": {"trim": [1956, 1962]}}},
	"tuner": {"Boot": {"at": Vector3(0, 0.956, -1.7), "runs": {"paint": [14064, 14352]}}, "Plate_R": {"at": Vector3(0, 0.566, -2.309), "runs": {"trim": [14886, 14958]}}, "Inner": {"at": Vector3(0, 0, 0), "runs": {"trim": [1890, 1896]}}},
	"saloon": {"Boot": {"at": Vector3(0, 0.972, -1.43), "runs": {"paint": [8190, 8490], "trim": [9690, 9840, 16362, 16374, 16557, 16572]}}, "Plate_R": {"at": Vector3(0, 0.7, -2.166), "runs": {"trim": [16935, 17007]}}},
	"city": {"Boot": {"at": Vector3(0, 1.447, -1.15), "runs": {"paint": [7485, 8889], "glass": [0, 240], "trim": [10587, 11679, 18453, 18753, 18153, 18453], "tail": [192, 264, 456, 834, 948, 984]}, "sill": [[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], [-1.75, -1.747, -1.744, -1.736, -1.727, -1.714, -1.701], [-1.754, -1.751, -1.749, -1.74, -1.732, -1.72, -1.707], [-1.751, -1.746, -1.741, -1.737, -1.727, -1.714, -1.701]]}, "Plate_R": {"at": Vector3(0, 0.776, -1.744), "runs": {"trim": [18825, 18897]}}, "Shelf": {"at": Vector3(0.66, 0.961, -1.29), "wide": 0.738, "z0": -1.47, "runs": {"trim": [13473, 13515]}}},
	"mini": {"Boot": {"at": Vector3(0, 0.869, -1.13), "runs": {"paint": [7704, 8112], "trim": [11337, 11445]}}, "Plate_R": {"at": Vector3(0, 0.491, -1.53), "runs": {"trim": [17877, 17949]}}, "Inner": {"at": Vector3(0, 0, 0), "runs": {"trim": [13275, 13293, 15111, 15114, 15123, 15138, 15147, 15159, 15162, 15165, 15171, 15183, 15186, 15189, 15195, 15351, 15375, 15399]}}},
	"pickup": {"Plate_R": {"at": Vector3(0, 0.566, -2.551), "runs": {"trim": [16638, 16710]}}, "Tailgate": {"at": Vector3(0, 0.7, -2.445), "runs": {"paint": [10524, 11094], "trim": [16710, 17220]}}},
	"smallvan": {"Door_BackL": {"at": Vector3(0.746, 0, -2.099), "runs": {"paint": [10668, 11040], "glass": [0, 36], "trim": [7392, 7872]}}, "Door_BackR": {"at": Vector3(-0.746, 0, -2.099), "runs": {"paint": [11040, 11412], "glass": [36, 72], "trim": [7872, 8412]}}, "Plate_R": {"at": Vector3(0, 0.394, -2.156), "runs": {"trim": [16644, 16716]}}},
	"executive": {"Boot": {"at": Vector3(0, 1.032, -2.07), "runs": {"paint": [12204, 13062], "trim": [4668, 4788, 11892, 11952]}, "sill": [[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -2.4], [-2.465, -2.464, -2.462, -2.456, -2.447, -2.432, -2.407], [-2.478, -2.477, -2.474, -2.468, -2.459, -2.442, -2.416], [-2.481, -2.48, -2.479, -2.472, -2.459, -2.445, -2.422]]}, "Plate_R": {"at": Vector3(0, 0.786, -2.458), "runs": {"trim": [12552, 12624]}}, "Shelf": {"at": Vector3(0.783, 0.92, -1.499), "wide": 0.865, "z0": -2.0, "runs": {"trim": [5334, 5340]}}},
	"police": {"Boot": {"at": Vector3(0, 1.398, -1.99), "runs": {"paint": [12444, 14106], "glass": [0, 48], "trim": [5742, 5934, 13278, 13338]}, "lining": ["trim", 5922, 5934], "sill": [[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -2.284], [-2.331, -2.33, -2.329, -2.324, -2.318, -2.307, -2.289], [-2.338, -2.337, -2.336, -2.331, -2.324, -2.312, -2.294], [-2.333, -2.329, -2.3, -2.296, -2.287, -2.275, -2.258]]}, "Plate_R": {"at": Vector3(0, 0.781, -2.327), "runs": {"trim": [13794, 13866]}}, "Shelf": {"at": Vector3(0.73, 0.884, -1.429), "wide": 0.83, "z0": -2.16, "runs": {"trim": [6312, 6318]}}},
}
## Opening angle (rad) by kind of lid, and how much room there is inside: half width, depth, height of the sides.
const HATCH := 1.35
const DECK := 1.05
const DOORS := 1.9
const TAIL := 1.5

static var _cut := {}          # style -> {"body", "glass", "lids": {node -> [ArrayMesh, hinge]}, "plate": bool, "low", "shelf_off"}

var style := ""
var _hold: Node3D              # the car's "Model" node: body space, nose +Z
var _body: MeshInstance3D
var _glass: MeshInstance3D
var _was: Array = []
var _lids: Array = []          # [Node3D, axis, angle]
var _label: Node3D = null
var _t := 0.0
var _dir := 1.0
var _things: Array = []
var _boxes: Array = []         # AABBs of what is shown, in body space
var _high := 0.4               # how high a thing may reach over the floor with the lid shut
var _floor := AABB()           # the load floor: x, z extents; position.y its height, size.y the room above


static func can(st: String) -> bool:
	return LIDS.has(st)


## The boot of a car.gd car, a shell or a body root, opened (or the one already open).
static func open_on(car: Node) -> Node3D:
	var cd := CarDoors.of(car)
	if cd == null or not LIDS.has(cd.style):
		return null
	var hold := cd.get_parent().get_node_or_null("Model") as Node3D
	if hold == null:
		return null
	var old := hold.get_node_or_null("OpenBoot")
	if old != null and not old.is_queued_for_deletion():
		old.set("_dir", 1.0)
		old.set_process(true)
		return old
	var b: Node3D = (load("res://scripts/car_boot.gd") as GDScript).new()
	b.name = "OpenBoot"
	b.style = cd.style
	hold.add_child(b)
	if not b._begin(hold):
		b.free()
		return null
	return b


static func _pieces(st: String, ms: Resource) -> Dictionary:
	if _cut.has(st):
		return _cut[st]
	var out := {"lids": {}}
	var row: Dictionary = LIDS[st]
	var lid_low := INF
	for nm in row:
		if nm in ["Boot", "Door_BackL", "Door_BackR", "Tailgate"]:
			for kind in row[nm].runs:
				var src: ArrayMesh = ms.glass if kind == "glass" else ms.body
				var a := src.surface_get_arrays(CarModel.surface_of(src, kind))
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				var r: Array = row[nm].runs[kind]
				for k in range(0, r.size(), 2):
					for q in range(r[k], r[k + 1]):
						lid_low = minf(lid_low, v[ix[q]].y)
	# a number plate that sits on the lid goes up with it
	var plate: bool = row.has("Plate_R") and row.has("Boot") and (row.Plate_R.at as Vector3).y > lid_low + 0.03
	out["plate"] = plate
	out["low"] = lid_low
	# (a saloon's shelf is the deck under a window that stays where it is)
	var shelf_off: bool = row.has("Shelf") and row.Boot.runs.has("glass")
	out["shelf_off"] = shelf_off
	for which in ["body", "glass"]:
		var m: ArrayMesh = ms.get(which)
		var rest := ArrayMesh.new()
		var parts := {}
		for s in m.get_surface_count():
			var kind := m.surface_get_name(s)
			var a := m.surface_get_arrays(s)
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var gone := PackedByteArray()
			gone.resize(ix.size())
			for nm in row:
				if (nm == "Plate_R" and not plate) or (nm == "Shelf" and not shelf_off) or not (row[nm].runs as Dictionary).has(kind):
					continue
				var to: String = "Boot" if nm == "Plate_R" else nm
				var pick := PackedInt32Array()
				var r: Array = row[nm].runs[kind]
				for k in range(0, r.size(), 2):
					pick.append_array(ix.slice(r[k], r[k + 1]))
					for q in range(r[k], r[k + 1]):
						gone[q] = 1
				if nm == "Boot" and row.Boot.has("lining") and str(row.Boot.lining[0]) == kind:
					var keep := PackedInt32Array()             # without its loose inner sheet
					for k in range(0, r.size(), 2):
						for q in range(r[k], r[k + 1]):
							if q < int(row.Boot.lining[1]) or q >= int(row.Boot.lining[2]): keep.append(ix[q])
					pick = keep
				if nm == "Shelf" or nm == "Inner":
					continue
				if not parts.has(to):
					parts[to] = []
				parts[to].append([kind, a, pick])
			var left := PackedInt32Array()
			for q in ix.size():
				if gone[q] == 0:
					left.append(ix[q])
			if not left.is_empty():
				var b := a.duplicate()
				b[Mesh.ARRAY_INDEX] = left
				rest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
				rest.surface_set_name(rest.get_surface_count() - 1, kind)
		out[which] = rest
		for nm in parts:
			if not out.lids.has(nm):
				out.lids[nm] = [ArrayMesh.new(), row[nm].at]
			var lm: ArrayMesh = out.lids[nm][0]
			var by := {}
			for p in parts[nm]:
				if by.has(p[0]):
					(by[p[0]][1] as Array).append(p[2])
				else:
					by[p[0]] = [p[1], [p[2]]]
			for kind in by:
				_add_part(lm, kind, by[kind][0], by[kind][1], row[nm].at)
	if row.has("Boot") and row.Boot.has("lining"):
		out["lining"] = _inside_out(out.lids.Boot[0])
	_cut[st] = out
	return out


## The painted skin of a lid again, 1.2 cm further in and facing the boot.
static func _inside_out(lid: ArrayMesh) -> ArrayMesh:
	var a := lid.surface_get_arrays(CarModel.surface_of(lid, "paint"))
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in range(0, ix.size(), 3):
		if nn[ix[q]].z > -0.4 or nn[ix[q + 1]].z > -0.4 or nn[ix[q + 2]].z > -0.4:
			continue
		for w in [0, 2, 1]:
			s.set_normal(-nn[ix[q + w]])
			s.add_vertex(v[ix[q + w]] - nn[ix[q + w]] * 0.012)
	return s.commit()


## Only the corners the lid uses, about its hinge.
static func _add_part(m: ArrayMesh, kind: String, a: Array, picks: Array, at: Vector3) -> void:
	var seen := {}
	var from := PackedInt32Array()
	var ix := PackedInt32Array()
	for p in picks:
		for q: int in p:
			if not seen.has(q):
				seen[q] = from.size()
				from.append(q)
			ix.append(seen[q])
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	for ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if a[ch] == null:
			continue
		var o = a[ch].duplicate()
		o.resize(from.size())
		for i in from.size():
			o[i] = a[ch][from[i]] - at if ch == Mesh.ARRAY_VERTEX else a[ch][from[i]]
		b[ch] = o
	b[Mesh.ARRAY_INDEX] = ix
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	m.surface_set_name(m.get_surface_count() - 1, kind)


func _begin(hold: Node3D) -> bool:
	_hold = hold
	_body = hold.get_node_or_null("Body") as MeshInstance3D
	_glass = hold.get_node_or_null("Glass") as MeshInstance3D
	var ms := CarModel.model(style)
	if _body == null or _glass == null or ms == null or _body.mesh != ms.body or _glass.mesh != ms.glass:
		return false                    # (another piece of code has changed this car's body: leave it alone)
	var cut := _pieces(style, ms)
	for mi: MeshInstance3D in [_body, _glass]:
		var mats := {}
		for s in mi.mesh.get_surface_count():
			mats[(mi.mesh as ArrayMesh).surface_get_name(s)] = mi.get_surface_override_material(s)
		_was.append([mi, mi.mesh, mats])
	var mats: Dictionary = (_was[0][2] as Dictionary).merged(_was[1][2])
	_body.mesh = cut.body
	_glass.mesh = cut.glass
	for mi: MeshInstance3D in [_body, _glass]:
		_paint(mi, mats)
	for nm in cut.lids:
		var piv := Node3D.new()
		piv.position = cut.lids[nm][1]
		add_child(piv)
		var mi := MeshInstance3D.new()
		mi.mesh = cut.lids[nm][0]
		mi.custom_aabb = AABB(_body.custom_aabb.position - piv.position, _body.custom_aabb.size)
		mi.visibility_range_end = _body.visibility_range_end
		_paint(mi, mats)
		piv.add_child(mi)
		if nm == "Boot" and cut.has("lining"):
			var li := MeshInstance3D.new()
			li.mesh = cut.lining
			var dark := StandardMaterial3D.new()
			dark.albedo_color = Color(0.085, 0.085, 0.095)
			dark.roughness = 0.85
			li.material_override = dark
			li.visibility_range_end = _body.visibility_range_end
			piv.add_child(li)
		match nm:
			"Boot": _lids.append([piv, Vector3.RIGHT, HATCH if _is_hatch(cut, piv.position) else DECK])
			"Tailgate": _lids.append([piv, Vector3.RIGHT, -TAIL])
			"Door_BackL": _lids.append([piv, Vector3.UP, -DOORS])
			"Door_BackR": _lids.append([piv, Vector3.UP, DOORS])
	if cut.plate:
		for c in hold.get_children():
			if c is Label3D and (c as Label3D).position.z < 0.0:
				_label = c
				_label.reparent(_lids[0][0], true)
	_tub(cut)
	set_process(true)
	return true


static func _is_hatch(cut: Dictionary, hinge: Vector3) -> bool:
	return hinge.y - float(cut.low) > 0.3


func _paint(mi: MeshInstance3D, mats: Dictionary) -> void:
	for s in mi.mesh.get_surface_count():
		mi.set_surface_override_material(s, mats.get((mi.mesh as ArrayMesh).surface_get_name(s)))


## The inside of the boot: a lined box, so that the open lid does not look into an empty shell.
func _tub(cut: Dictionary) -> void:
	var st: Dictionary = CarModel.spec(style)
	var row: Dictionary = LIDS[style]
	var hw := float(st.hw)
	var hinge: Vector3 = _lids[0][0].position
	var back := (row.Plate_R.at as Vector3).z + 0.09
	var low: float = cut.low
	var wall := 0.34
	if style == "pickup":
		_floor = AABB(Vector3(-0.6, low + 0.02, back + 0.12), Vector3(1.2, 0.45, 1.2))
		_high = 1.0
		return
	var van: bool = row.has("Door_BackL")
	var hatch: bool = not van and _is_hatch(cut, hinge)
	if van:
		var deep := 1.9 if style == "van" else 1.0
		_floor = AABB(Vector3(-hw + 0.17, low + 0.03, back), Vector3(2.0 * hw - 0.34, 1.0, deep))
		wall = 1.1 if style == "van" else 0.95
		_high = wall - 0.05
	elif hatch:
		# as deep as the back of the rear seats, and lined up to where the parcel shelf lies
		var sh: Vector3 = row.Shelf.at
		var y := low + 0.035 + float(RAISE.get(style, 0.0))
		_high = hinge.y - 0.08 - y
		if not cut.shelf_off:                # a saloon whose boot lid reaches down to the bumper: the deck stays, the floor is lower
			y = sh.y - 0.36
			_high = 0.35
		wall = sh.y - y - 0.006
		_floor = AABB(Vector3(-hw + 0.24, y, back + 0.03), Vector3(2.0 * hw - 0.48, 0.5, sh.z - 0.012 - back - 0.03))
	else:
		var f := hinge.z - 0.03
		wall = 0.3
		_floor = AABB(Vector3(-hw + 0.24, hinge.y - 0.12 - wall, back + 0.06), Vector3(2.0 * hw - 0.48, wall, maxf(f - back - 0.06, 0.38)))
		_high = wall + 0.14
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := _floor.position
	var b := a + Vector3(_floor.size.x, wall, _floor.size.z)
	var quads := [
		[Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), Vector3.UP],
		[Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z), Vector3.RIGHT],
		[Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z), Vector3.LEFT],
		[Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3.FORWARD]]
	if not hatch and not van:
		quads.append([Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, a.y, a.z), Vector3.BACK])
	if hatch and row.Boot.has("sill"):
		_sill(quads, row.Boot.sill, a, b.x, low, back)
	if hatch and cut.shelf_off:             # the ledges the shelf lay on
		var sh: Vector3 = row.Shelf.at
		for sg: float in [-1.0, 1.0]:
			var q := [Vector3(sg * b.x, b.y, row.Shelf.z0), Vector3(sg * maxf(sh.x, b.x), b.y, row.Shelf.z0), Vector3(sg * float(row.Shelf.wide), b.y, b.z), Vector3(sg * b.x, b.y, b.z)]
			if sg < 0.0: q.reverse()
			quads.append(q + [Vector3.UP])
	for q in quads:
		for i in [0, 1, 2, 0, 2, 3]:
			var p: Vector3 = q[i]
			var sh := 0.55 + 0.45 * clampf((p.y - a.y) / wall, 0.0, 1.0)      # darker down in the corners
			s.set_normal(q[4])
			s.set_color(Color(sh, sh, sh))
			s.add_vertex(p)
	var mi := MeshInstance3D.new()
	mi.name = "Tub"
	mi.mesh = s.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.37, 0.38) if van else Color(0.15, 0.152, 0.16)
	m.roughness = 0.95
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.visibility_range_end = _body.visibility_range_end
	add_child(mi)


## The lining over the sill and down behind the bumper: it follows the bumper's skin (LIDS "sill") 1.5 cm inside it.
static func _sill(quads: Array, rows: Array, a: Vector3, half: float, low: float, back: float) -> void:
	var line := []                             # rows of points, from the load floor outwards and down
	var first := []
	for i in 7: first.append(Vector3(half * i / 6.0, a.y, a.z))
	line.append(first)
	var hs := [0.03, -0.02, -0.09, -0.185]
	for r in rows.size():
		var out := []
		for i in 7:
			var z := float(rows[r][i])
			for d in range(r + 1, rows.size()):          # no skin at this height: straight up from the next one below
				if z != 0.0: break
				z = float(rows[d][i])
			if r == 0:
				z = maxf(z, float(rows[1][i]))
			out.append(Vector3(half * i / 6.0, low + float(hs[r]), (z if z != 0.0 else back) + 0.015))
		line.append(out)
	for r in line.size() - 1:
		for i in 6:
			for sg: float in [-1.0, 1.0]:
				var q := []
				# (wound alike on both sides, or one half would be lit from below)
				for p: Vector3 in ([line[r + 1][i], line[r + 1][i + 1], line[r][i + 1], line[r][i]] if sg > 0.0 else [line[r + 1][i + 1], line[r + 1][i], line[r][i], line[r][i + 1]]):
					q.append(Vector3(p.x * sg, p.y, p.z))
				q.append(Vector3.UP if r == 0 else Vector3.FORWARD)
				quads.append(q)


func floor_world() -> Vector3:
	var c := _floor.position + Vector3(_floor.size.x * 0.5, 0.0, minf(_floor.size.z * 0.5, 0.45))
	return global_transform * c


## Lay a thing down (its origin under its middle, longest along X). `size` is used if it has no mesh to measure.
func put(n: Node3D, size: Vector3) -> void:
	put_all([n], [size])


const GAP := 0.025
## A load floor that has to be over the tops of the wheel arches.
const RAISE := {"estate": 0.07, "police": 0.07}
## Wheel boxes inside: inner side, from z, to z, top.
const ARCH := {"van": [0.54, -2.2, -1.2, 0.96], "smallvan": [0.47, -1.73, -0.87, 0.71], "pickup": [0.47, -2.04, -1.06, 0.88]}

## Lay several things down together: every one by its own size, side by side on the floor if they fit any way round (all
## across the car or all lengthways), else on top of what carries them. What has no room under the lid is not shown.
func put_all(ns: Array, sizes: Array) -> void:
	var best := []
	var least := INF
	for along in [false, true]:
		var taken: Array = _boxes.duplicate()
		var plan := []
		var cost := 0.0
		for k in ns.size():
			var at := []
			for way in [along, not along]:
				var o := _lay(ns[k], sizes[k], way)
				var p := _spot((o[1] as AABB).size, taken)
				if p.is_finite() and (at.is_empty() or p.y < (at[1] as Vector3).y - 0.01):
					at = [o, p]
			plan.append(at)
			if at.is_empty():
				cost += 10.0
			else:
				cost += (at[1] as Vector3).y - _floor.position.y
				taken.append(AABB(at[1], (at[0][1] as AABB).size))
		if cost < least - 0.001:
			least = cost
			best = plan
	for k in ns.size():
		var n: Node3D = ns[k]
		if n.get_parent() != null:
			n.reparent(self, false)
		else:
			add_child(n)
		n.visible = not best[k].is_empty()
		if n.visible:
			var o: Array = best[k][0]
			var p: Vector3 = best[k][1]
			var turn := Basis(Vector3.UP, 0.03 * sin(float(_things.size()) * 2.3 + 1.0))
			var mid := Vector3((o[1] as AABB).get_center().x, 0.0, (o[1] as AABB).get_center().z)
			var c := p + Vector3((o[1] as AABB).size.x * 0.5, 0.004 - (o[1] as AABB).position.y, (o[1] as AABB).size.z * 0.5)
			n.transform = Transform3D(turn * (o[0] as Basis), c - turn * mid)
			_boxes.append(AABB(p, (o[1] as AABB).size))
		_things.append(n)


## A thing's turn and the box it then fills, about its origin. What is too tall for the lid lies on its side.
func _lay(n: Node3D, size: Vector3, along: bool) -> Array:
	var near := n.get_node_or_null("Near") as MeshInstance3D
	var a := near.mesh.get_aabb() if near != null and near.mesh != null else AABB(Vector3(-size.x * 0.5, 0.0, -size.z * 0.5), size)
	var b := Basis(Vector3.UP, PI * 0.5 if along else PI)
	if a.size.y > _high and minf(a.size.x, a.size.z) < a.size.y - 0.05:
		b = b * Basis(Vector3.BACK, PI * 0.5 + float(n.get_meta("taper", 0.0)))
		if near != null and near.mesh != null:
			var vs := PackedVector3Array()
			for s in near.mesh.get_surface_count():
				vs.append_array(near.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
			var r := AABB(b * vs[0], Vector3.ZERO)
			for v in vs: r = r.expand(b * v)
			return [b, r]
	return [b, Transform3D(b, Vector3.ZERO) * a]


## The best free corner for a box of this size: lowest, then nearest the opening, then nearest the middle. INF: none.
func _spot(d: Vector3, taken: Array) -> Vector3:
	var f := _floor
	var cx := f.get_center().x
	var across := int((f.size.x + GAP) / (d.x + GAP))
	if across < 1:
		return Vector3.INF
	var xs := [cx - (across * (d.x + GAP) - GAP) * 0.5, cx - d.x * 0.5]      # a full row, or in the middle
	var zs := [f.position.z + clampf(f.size.z - d.z, 0.0, 0.02), f.position.z, f.end.z - d.z]
	var ys := [f.position.y]
	for t: AABB in taken:
		xs.append_array([t.end.x + GAP, t.position.x - GAP - d.x, t.position.x, t.get_center().x - d.x * 0.5])
		zs.append_array([t.end.z + GAP, t.position.z])
		ys.append(t.end.y + 0.003)
	var solid: Array = taken.duplicate()
	if ARCH.has(style):
		var w: Array = ARCH[style]
		for sg in [-1.0, 1.0]:
			solid.append(AABB(Vector3(w[0] if sg > 0.0 else -w[0] - 0.4, f.position.y - 0.1, w[1]), Vector3(0.4, w[3] - f.position.y + 0.1, w[2] - w[1])))
	var best := Vector3.INF
	var least := INF
	for y: float in ys:
		if y > f.position.y and y + d.y > f.position.y + _high:
			continue
		for z: float in zs:
			if z < f.position.z - 0.08 or z + d.z > f.end.z + 0.005:
				continue
			for x: float in xs:
				var score := (y - f.position.y) * 10.0 + (z - f.position.z) + absf(x + d.x * 0.5 - cx) * 0.3
				if x == xs[1] and across > 1 and ARCH.has(style):            # (in the middle it would take up two places)
					score += 0.4
				if score >= least or x < f.position.x - 0.005 or x + d.x > f.end.x + 0.005:
					continue
				var box := AABB(Vector3(x, y, z), d)
				var free := true
				var under := 0.0
				for i in solid.size():
					var t: AABB = solid[i]
					if box.intersects(t.grow(-0.025 if i >= taken.size() else -0.001)):
						free = false
						break
					if absf(t.end.y + 0.003 - y) < 0.005:
						under += maxf(minf(box.end.x, t.end.x) - maxf(x, t.position.x), 0.0) * maxf(minf(box.end.z, t.end.z) - maxf(z, t.position.z), 0.0)
				if free and (y <= f.position.y or under > 0.6 * d.x * d.z):
					least = score
					best = box.position
	return best

func things() -> int:
	return _things.size()


func openness() -> float:
	return _t * _t * (3.0 - 2.0 * _t)


func shut() -> void:
	_dir = -1.0
	set_process(true)


## The car back as it was, at once.
func close_now() -> void:
	if _was.is_empty():
		return
	for w in _was:
		if is_instance_valid(w[0]):
			(w[0] as MeshInstance3D).mesh = w[1]
			_paint(w[0], w[2])
	_was.clear()
	if _label != null and is_instance_valid(_label):
		for l in _lids:
			(l[0] as Node3D).rotation = Vector3.ZERO
		_label.reparent(_hold, true)
	queue_free()


func _process(dt: float) -> void:
	_t = clampf(_t + _dir * dt / SWING, 0.0, 1.0)
	for l in _lids:
		(l[0] as Node3D).basis = Basis(l[1], float(l[2]) * openness())
	if _dir < 0.0 and _t <= 0.0:
		close_now()
	elif _t >= 1.0:
		set_process(false)