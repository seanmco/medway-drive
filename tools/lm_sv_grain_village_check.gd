extends SceneTree
# offline check of the package against the built tiles: ground under paving and houses, trees, lamps and parked cars in walls
var cells := {}
func gh(x: float, z: float) -> float:
	var best := -INF
	for t in cells.get(Vector2i(floori(x / 5.0), floori(z / 5.0)), []):
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var d := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(d) < 1e-9: continue
		var u := ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / d
		var v := ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / d
		if u < -0.001 or v < -0.001 or u + v > 1.001: continue
		best = maxf(best, a.y * u + b.y * v + c.y * (1.0 - u - v))
	return best
func add(f: PackedVector3Array) -> void:
	for i in range(0, f.size(), 3):
		if f[i].x < 12300 or f[i].x > 13150 or f[i].z < -7800 or f[i].z > -6850: continue
		var x0 := floori(minf(f[i].x, minf(f[i+1].x, f[i+2].x)) / 5.0)
		var x1 := floori(maxf(f[i].x, maxf(f[i+1].x, f[i+2].x)) / 5.0)
		var z0 := floori(minf(f[i].z, minf(f[i+1].z, f[i+2].z)) / 5.0)
		var z1 := floori(maxf(f[i].z, maxf(f[i+1].z, f[i+2].z)) / 5.0)
		for x in range(x0, x1 + 1):
			for z in range(z0, z1 + 1):
				var k := Vector2i(x, z)
				if not cells.has(k): cells[k] = []
				cells[k].append([f[i], f[i+1], f[i+2]])
func LmSvGrainVillage_local(p: Vector2, b: Array) -> Vector2:
	var q := p - Vector2(b[0], b[1])
	var bs := Basis(Vector3.UP, b[2])
	return Vector2(q.x * bs.x.x + q.y * bs.x.z, q.x * bs.z.x + q.y * bs.z.z)
func _init() -> void:
	Terrain.setup()
	var boxes := []
	var res := {}
	for key: String in LmSvGrainVillage.DATA:
		boxes.append_array(LmSvGrainVillage.DATA[key]["boxes"])
		res[key] = TileBuilder.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key)), key)
		var nm: Array = res[key]["ground"]["near"]         # the drawn mesh with its strips along the road edges
		var f := PackedVector3Array()
		for k: int in nm[3]: f.append(nm[0][k])
		add(f)
	var st := {}
	for key: String in LmSvGrainVillage.DATA:
		for e: Array in LmSvGrainVillage.DATA[key]["paves"]:
			var L := Vector2(e[0], e[1]).distance_to(Vector2(e[2], e[3]))
			for i in 9:
				var q := Vector2(e[0], e[1]).lerp(Vector2(e[2], e[3]), i / 8.0)
				var d := gh(q.x, q.y) - LmSvGrainVillage.ground(q.x, q.y)
				var b := snappedf(d, 0.05)
				st[b] = st.get(b, 0) + 1
	var ks := st.keys(); ks.sort()
	print("rendered ground minus Terrain.height at paving points:")
	for k in ks: print("  ", k, " ", st[k])
	var lifts := {}
	for key: String in LmSvGrainVillage.DATA:
		for e: Array in LmSvGrainVillage.DATA[key]["paves"]:
			var a := Vector2(e[0], e[1]); var b := Vector2(e[2], e[3])
			var sd := (b - a).normalized().orthogonal() * float(e[4]) * 0.5
			var row := []
			for i in 5:
				var best := -1.0
				for j in [-1.0, -0.5, 0.0, 0.5, 1.0]:
					for w in [-0.09, 0.0, 0.09]:
						var q: Vector2 = a.lerp(b, clampf(i / 4.0 + w, 0.0, 1.0)) + sd * j
						best = maxf(best, gh(q.x, q.y) - LmSvGrainVillage.ground(q.x, q.y))
				row.append(snappedf(best, 0.01))
			lifts["%.2f %.2f %.2f %.2f" % [e[0], e[1], e[2], e[3]]] = row
	var out := FileAccess.open("user://lifts.json", FileAccess.WRITE)
	out.store_string(JSON.stringify(lifts)); out.close()
	print("lifts written to ", ProjectSettings.globalize_path("user://lifts.json"))
	var bad := 0
	for b: Array in boxes:
		var v := Basis(Vector3.UP, b[2]).z
		var u := Basis(Vector3.UP, b[2]).x
		var lo := INF; var hi := -INF
		for s in [-1, 0, 1]:
			for r in [-1, 1]:
				var p: Vector3 = Vector3(b[0], 0, b[1]) + u * s * b[3] * 0.5 + v * r * (b[4] * 0.5 + 0.2)
				var h := gh(p.x, p.z); lo = minf(lo, h); hi = maxf(hi, h)
		var gb: Vector3 = Basis(Vector3.UP, b[2]).z * 4.5
		var g: float = LmSvGrainVillage._floor(["", b[0], b[1], b[5] + 0.6, b[2]])
		if hi > g + 0.2 or lo < g - 0.45: bad += 1; print("house ground ", b[0], ",", b[1], " floor ", g, " ground ", snappedf(lo, .01), " to ", snappedf(hi, .01))
	print("boxes with ground off: ", bad, " of ", boxes.size())
	var near := INF
	for key in res:
		var r: Dictionary = res[key]
		var pts := []
		var ts: PackedFloat32Array = r["trees"]
		for k in range(0, ts.size(), 5): pts.append(["tree", Vector2(ts[k], ts[k + 1]), 0.6])
		for h in r["heads"]: pts.append(["lamp", Vector2(h[0].x, h[0].z), 0.1])
		var pk: PackedFloat32Array = r["parked"]
		if key == "12_-8": print("parked stride sample ", pk.slice(0, 12), " n ", pk.size())
		for k in range(0, pk.size(), 6): pts.append(["parked", Vector2(pk[k], pk[k + 2] if absf(pk[k + 1]) < 100 else pk[k + 1]), 1.0])
		print(key, " trees, lamps, parked cars tried: ", pts.size())
		for p in pts:
			for b: Array in boxes:
				if absf(p[1].x - b[0]) < 60 and absf(p[1].y - b[1]) < 60: near = minf(near, maxf(absf(LmSvGrainVillage_local(p[1], b).x) - b[3] * 0.5, absf(LmSvGrainVillage_local(p[1], b).y) - b[4] * 0.5))
				var q: Vector2 = p[1] - Vector2(b[0], b[1])
				if q.length() > 60: continue
				var bs := Basis(Vector3.UP, b[2])
				var u: float = absf(q.x * bs.x.x + q.y * bs.x.z)
				var v: float = absf(q.x * bs.z.x + q.y * bs.z.z)
				if u < b[3] * 0.5 + p[2] and v < b[4] * 0.5 + p[2]: print("IN WALL ", p[0], " ", p[1], " box ", b[0], ",", b[1])
			for k2 in res:
				for e: Array in LmSvGrainVillage.DATA[k2]["fences"] + LmSvGrainVillage.DATA[k2]["paves"].filter(func(x): return x[5] == 2 and false):
					if Vector2(e[0], e[1]).distance_to(p[1]) < 1.6: print("AT FENCE ", p[0], " ", p[1])
	print("nearest tree, lamp or car middle to a wall: ", near)
	var hf := FileAccess.open("user://heights.csv", FileAccess.WRITE)
	hf.store_line("name,x,z,mapped height,ground height there now,height used")
	for key: String in LmSvGrainVillage.DATA:
		for e: Array in LmSvGrainVillage.DATA[key]["models"]:
			hf.store_line("%s,%.2f,%.2f,%.2f,%.2f,%.2f" % ["lm_sv_grain_village_" + e[0], e[1], e[2], e[3], LmSvGrainVillage.ground(e[1], e[2]), LmSvGrainVillage._floor(e)])
	hf.close()
	var made := 0
	var surf := 0
	for key: String in LmSvGrainVillage.DATA:
		for f: Callable in LmSvGrainVillage.factories(key):
			var t0 := Time.get_ticks_usec()
			var nd: Node3D = f.call()
			made += 1
			var ns := 0
			for c in nd.get_children():
				if c is MeshInstance3D and c.mesh != null: ns += c.mesh.get_surface_count()
			surf += ns
			print("square ", nd.name, " children ", nd.get_child_count(), " mesh surfaces ", ns, " ms ", (Time.get_ticks_usec() - t0) / 1000)
			nd.free()
	print("squares made: ", made, " mesh surfaces ", surf)
	print("points tried against walls and fences: done")
	quit()
