extends SceneTree
# The height of what the game itself draws along the old High Street (fitted ground, pavements, footways, roads), on a
# 0.5 m grid in centimetres, for the paving of lm_sv_banks2 to lie on: writes tools/blender/s2_surf.json. Run it again
# when tile_builder.gd or terrain.gd change.
#   Godot --headless --path . --script res://tools/s2_surf.gd
const X0 := -1172.0
const Z0 := 674.0
const NX := 1220
const NZ := 200

var g := PackedFloat32Array()

func _init() -> void:
	g.resize(NX * NZ)
	g.fill(-99.0)
	var earth := []
	for key: String in ["-2_0", "-1_0"]:
		var res := TileBuilder.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key)), key)
		var near: Array = res.ground.near
		var v: PackedVector3Array = near[0]
		var ix: PackedInt32Array = near[3]
		for i in range(0, ix.size(), 3):
			_tri(v[ix[i]], v[ix[i + 1]], v[ix[i + 2]])
		earth.append(res.earth[0])
		for li in [3, 4, 5, 6]:
			var w: PackedVector3Array = res.layers[li][0]
			for i in range(0, w.size(), 3):
				_tri(w[i], w[i + 1], w[i + 2])
	# the grass sides the game gives raised ways, kept apart: only the hand-laid patches of paving look at them
	var base := g.duplicate()
	for e: PackedVector3Array in earth:
		for i in range(0, e.size(), 3):
			_tri(e[i], e[i + 1], e[i + 2])
	var banks := []
	for k in g.size():
		if g[k] > base[k] + 0.02:
			banks.append([k % NX, k / NX, roundi(g[k] * 100.0)])
	g = base
	var rows := []
	for j in NZ:
		var r := []
		for i in NX:
			r.append(roundi(g[j * NX + i] * 100.0))
		rows.append(r)
	var f := FileAccess.open("res://tools/blender/s2_surf.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"x0": X0, "z0": Z0, "step": 0.5, "rows": rows, "banks": banks}))
	f.close()
	quit()


func _tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	var x0 := maxi(0, ceili((minf(a.x, minf(b.x, c.x)) - X0) * 2.0))
	var x1 := mini(NX - 1, floori((maxf(a.x, maxf(b.x, c.x)) - X0) * 2.0))
	var z0 := maxi(0, ceili((minf(a.z, minf(b.z, c.z)) - Z0) * 2.0))
	var z1 := mini(NZ - 1, floori((maxf(a.z, maxf(b.z, c.z)) - Z0) * 2.0))
	if x1 < x0 or z1 < z0:
		return
	var d := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
	if absf(d) < 0.000001:
		return
	for i in range(x0, x1 + 1):
		for j in range(z0, z1 + 1):
			var x := X0 + i * 0.5
			var z := Z0 + j * 0.5
			var u := ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / d
			var w := ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / d
			if u < -0.001 or w < -0.001 or u + w > 1.001:
				continue
			g[j * NX + i] = maxf(g[j * NX + i], a.y * u + b.y * w + c.y * (1.0 - u - w))