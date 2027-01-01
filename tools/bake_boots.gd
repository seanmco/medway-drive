extends SceneTree
## Which triangles of a baked car body (assets/cars/car_<style>.res) are its boot lid or its back doors: prints the table
## LIDS of scripts/car_boot.gd. tools/bake_cars.gd joins the .glb's nodes in order, so a lid is one run of indices in each
## surface. Run it again after bake_cars.gd and paste the table.
##   godot --headless --path . --script res://tools/bake_boots.gd

const Bake = preload("res://tools/bake_cars.gd")
const LID_NODES := ["Boot", "Door_BackL", "Door_BackR", "Tailgate"]


var start := {}


## The lamps are nodes of their own, but those that sit on the lid go up with it: every separate piece of a rear lamp that
## lies wholly within the lid goes into the lid's runs.
func _lamps(root: Node3D, _n: Dictionary, lids: Dictionary, box: Dictionary) -> void:
	for lid in ["Boot", "Door_BackL", "Door_BackR"]:
		if not lids.has(lid):
			continue
		var b: AABB = box[lid]
		b = AABB(b.position - Vector3(0.02, 0.03, 0.09), b.size + Vector3(0.04, 0.06, 0.18))
		for nm in ["Lights_Tail", "Lights_Reverse", "Lights_Indicator"]:
			var mi := root.find_child(nm, true, false) as MeshInstance3D
			if mi == null:
				continue
			for s in mi.mesh.get_surface_count():
				var a := mi.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = mi.transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
				var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				var up := {}
				var root_of := func(k: Vector3i) -> Vector3i:
					while up[k] != k:
						k = up[k]
					return k
				for q in range(0, ix.size(), 3):
					var ks: Array = []
					for w in 3:
						var k := Vector3i((v[ix[q + w]] * 2000.0).round())
						if not up.has(k): up[k] = k
						ks.append(root_of.call(k))
					for w in [1, 2]:
						up[root_of.call(ks[w])] = root_of.call(ks[0])
				var out := {}
				for p in v:
					if not b.has_point(p):
						out[root_of.call(Vector3i((p * 2000.0).round()))] = true
				var kind: String = start[nm][s][0]
				var a0: int = start[nm][s][1]
				if not lids[lid].runs.has(kind):
					lids[lid].runs[kind] = []
				var r: Array = lids[lid].runs[kind]
				for q in range(0, ix.size(), 3):
					if out.has(root_of.call(Vector3i((v[ix[q]] * 2000.0).round()))):
						continue
					if not r.is_empty() and r[-1] == a0 + q:
						r[-1] = a0 + q + 3
					else:
						r.append_array([a0 + q, a0 + q + 3])
				if r.is_empty():
					lids[lid].runs.erase(kind)


## The parcel shelf of a car with a tailgate, the strip behind it and the two thin sides of the space under it: all in the
## node Interior. They are left out while the boot is open. "at": half width at its back edge, height, z of its front edge
## (the back of the rear seats); "wide": half width in front; "z0": its back edge.
func _shelf(root: Node3D, lids: Dictionary, low: float) -> void:
	var mi := root.find_child("Interior", true, false) as MeshInstance3D
	if mi == null:
		return
	var tris := []                       # [surface, first index, corners]
	for s in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = mi.transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for q in range(0, ix.size(), 3):
			tris.append([s, q, [v[ix[q]], v[ix[q + 1]], v[ix[q + 2]]]])
	var box := AABB()
	for t in tris:
		var b := AABB(t[2][0], Vector3.ZERO).expand(t[2][1]).expand(t[2][2])
		t.append(b)
		t.append(((t[2][1] - t[2][0]) as Vector3).cross(t[2][2] - t[2][0]).normalized())
		if absf(t[4].y) > 0.9 and b.size.x > 1.0 and b.position.y > low + 0.15 and b.end.y < 1.2 and b.end.z < -1.2:
			box = b if box.size == Vector3.ZERO else box.merge(b)
	if box.size == Vector3.ZERO:
		return
	var runs := {}
	var wide := [0.0, 0.0]
	for t in tris:
		var b: AABB = t[3]
		var flat: bool = box.grow(0.002).encloses(b) and absf(t[4].y) > 0.9
		var strip: bool = b.end.z < box.position.z + 0.01 and b.position.y > low + 0.15 and b.end.y < box.end.y + 0.06
		var side: bool = absf(t[4].x) > 0.9 and b.end.z < box.end.z + 0.005 and b.end.y < box.end.y + 0.02 and maxf(absf(b.position.x), absf(b.end.x)) < 0.5 and b.position.z < box.end.z - 0.1
		if not (flat or strip or side):
			continue
		if flat:
			for p: Vector3 in t[2]:
				if p.z > box.end.z - 0.01: wide[0] = maxf(wide[0], absf(p.x))
				if p.z < box.position.z + 0.01: wide[1] = maxf(wide[1], absf(p.x))
		var kind: String = start["Interior"][t[0]][0]
		var i: int = start["Interior"][t[0]][1] + t[1]
		if not runs.has(kind): runs[kind] = []
		var r: Array = runs[kind]
		if not r.is_empty() and r[-1] == i: r[-1] = i + 3
		else: r.append_array([i, i + 3])
	lids["Shelf"] = {"at": Vector3(wide[1], box.position.y, box.end.z), "wide": snappedf(wide[0], 0.001), "z0": snappedf(box.position.z, 0.001), "runs": runs}


## A lid lined with one flat sheet well inside its skin (estate, police) shows it hanging loose when it is up: the run of that
## sheet, or nothing. scripts/car_boot.gd leaves it out and lines the skin itself.
func _lining(root: Node3D) -> Array:
	var mi := root.find_child("Boot", true, false) as MeshInstance3D
	for s in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(s).resource_name != "interior":
			continue
		var v: PackedVector3Array = mi.transform * (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var b := AABB(v[0], Vector3.ZERO)
		for p in v: b = b.expand(p)
		var skin := (mi.transform * mi.get_aabb()).position.z
		if b.size.z < 0.05 and b.size.x > 1.0 and b.position.z - skin > 0.1:
			var a: int = start["Boot"][s][1]
			return [start["Boot"][s][0], a, a + mi.mesh.surface_get_array_index_len(s)]
	return []


## A saloon's or coupe's boot under its lid: pieces of the cabin (the mini's seat back) and sheets on the middle line that stand
## in the space the load needs. They are left out while the boot is open.
func _inner(root: Node3D, lids: Dictionary, hw: float) -> void:
	var back: float = lids.Plate_R.at.z + 0.09
	var hinge: Vector3 = lids.Boot.at
	var room := AABB(Vector3(-hw + 0.25, hinge.y - 0.41, back + 0.07), Vector3(2.0 * hw - 0.5, 0.28, maxf(hinge.z - 0.03 - back - 0.06, 0.38) - 0.02))
	var runs := {}
	for nm in ["Body", "Interior"]:
		var mi := root.find_child(nm, true, false) as MeshInstance3D
		if mi == null:
			continue
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = mi.transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for q in range(0, ix.size(), 3):
				var b := AABB(v[ix[q]], Vector3.ZERO).expand(v[ix[q + 1]]).expand(v[ix[q + 2]])
				if nm == "Body" and maxf(absf(b.position.x), absf(b.end.x)) > 0.01 or not room.intersects(b.grow(0.0001)):
					continue
				var kind: String = start[nm][s][0]
				var i: int = start[nm][s][1] + q
				if not runs.has(kind): runs[kind] = []
				var r: Array = runs[kind]
				if not r.is_empty() and r[-1] == i: r[-1] = i + 3
				else: r.append_array([i, i + 3])
	if not runs.is_empty():
		lids["Inner"] = {"at": Vector3.ZERO, "runs": runs}


## The skin of the bumper under the opening: z at 7 places from the middle to the side of the load floor, at 4 heights.
## The lining over the sill keeps inside it.
func _sill(ms: Resource, lids: Dictionary, low: float, hw: float) -> Array:
	var near := []
	for s in ms.body.get_surface_count():
		var kind: String = ms.body.surface_get_name(s)
		var a: Array = ms.body.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var gone := {}
		for nm in lids:
			var r: Array = lids[nm].runs.get(kind, [])
			for k in range(0, r.size(), 2):
				for q in range(r[k], r[k + 1], 3): gone[q] = true
		for q in range(0, ix.size(), 3):
			var b := AABB(v[ix[q]], Vector3.ZERO).expand(v[ix[q + 1]]).expand(v[ix[q + 2]])
			if not gone.has(q) and b.position.z < -1.2 and b.end.y > low - 0.3 and b.position.y < low + 0.1:
				near.append([v[ix[q]], v[ix[q + 1]], v[ix[q + 2]]])
	var back: float = (lids.Plate_R.at as Vector3).z
	var out := []
	for dy: float in [0.03, -0.02, -0.09, -0.185]:
		var row := []
		for i in 7:
			var worst := -INF                      # the inner of the two sides
			for sg in [-1.0, 1.0]:
				var from := Vector3(sg * (hw - 0.24) * i / 6.0 + 0.0007, low + dy, -4.0)
				var hit := INF
				for t in near:
					var p = Geometry3D.ray_intersects_triangle(from, Vector3(0, 0, 1), t[0], t[1], t[2])
					if p != null: hit = minf(hit, p.z)
				worst = maxf(worst, hit)
			row.append(snappedf(worst, 0.001) if worst < back + 0.3 else 0.0)      # 0: nothing there
		out.append(row)
	return out


func _initialize() -> void:
	for style in CarModel.WHEEL_OF:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file("res://assets/models/car_%s.glb" % style, st) != OK:
			continue
		var root := doc.generate_scene(st) as Node3D
		var ms = load("res://assets/cars/car_%s.res" % style)
		var n := {"body": {}, "glass": {}}
		var lids := {}
		var box := {}
		start = {}
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var nm := String(mi.name)
			start[nm] = {}
			if nm in CarModel.DOOR_NODES.values() or nm.begins_with("Beacon_") or nm == "Exhaust":
				continue
			for s in mi.mesh.get_surface_count():
				var kind := Bake.kind_of(mi.mesh.surface_get_material(s), true)
				var into := "glass" if kind == "glass" else "body"
				var a: int = n[into].get(kind, 0)
				var c := (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
				n[into][kind] = a + c
				start[nm][s] = [kind, a]
				if nm in LID_NODES or nm == "Plate_R":
					if not lids.has(nm):
						lids[nm] = {"at": mi.position, "runs": {}}
						box[nm] = mi.transform * mi.get_aabb()
					if not lids[nm].runs.has(kind):
						lids[nm].runs[kind] = []
					var r: Array = lids[nm].runs[kind]
					if not r.is_empty() and r[-1] == a:
						r[-1] = a + c
					else:
						r.append_array([a, a + c])
		_lamps(root, n, lids, box)
		if lids.has("Boot") and lids.Boot.at.y - (box.Boot as AABB).position.y > 0.3:
			var low: float = box.Boot.position.y
			_shelf(root, lids, low)
			var lining := _lining(root)
			if not lining.is_empty():
				lids.Boot["lining"] = lining
			lids.Boot["sill"] = _sill(ms, lids, low, float(CarModel.spec(style).hw))
		elif lids.has("Boot"):
			_inner(root, lids, float(CarModel.spec(style).hw))
		var ok := true
		for into in n:
			var m: ArrayMesh = ms.body if into == "body" else ms.glass
			for kind in n[into]:
				var s := CarModel.surface_of(m, kind)
				ok = ok and s >= 0 and m.surface_get_array_index_len(s) == n[into][kind]
		print("%s	%s: %s," % ["" if ok else "MISMATCH ", var_to_str(String(style)), str(lids).replace("\n", " ")])
		for nm in box:
			print("#   %s %s" % [nm, box[nm]])
		root.free()
	quit()