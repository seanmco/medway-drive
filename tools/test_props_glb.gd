extends SceneTree
## Headless check of the Blender street-furniture glb files (tools/blender/props.py), read straight from disk
## with GLTFDocument so no editor import is needed:
##   godot --headless --path . --script res://tools/test_props_glb.gd
## Checks per model: one mesh, material names exactly as catalogued (docs/ASSETS_PROPS.md), under the 600-tri
## prop budget, foot on the ground (min y about 0), height as catalogued, working face toward +Z, and signal
## lenses exported unlit.

const DIR := "res://assets/models/"
const TRI_BUDGET := 600

## name -> [height m, [material names]]
const MODELS := {
	"bus_shelter": [2.43, ["#3b4046", "#5a6068", "glass", "#e8e8e2", "glow_advert"]],
	"pillar_box": [1.58, ["#c41e24", "#a3181d", "#1d1f21", "#0f0f10", "#f2f2ee", "#d4b24a"]],
	"belisha_beacon": [2.98, ["#1d1f21", "#efefeb", "glow_amber"]],
	"wheelie_bin": [1.06, ["tint_bin", "#1d1f21"]],
	"telegraph_pole": [9.12, ["#4e3d2c", "#a7adb1", "#2a2c2e", "#e8e6de", "#d9d4c2"]],
	"chevron_board": [1.5, ["#1d1f21", "#efefeb", "#a7adb1"]],
	"keep_left_bollard": [1.19, ["#4a4d50", "glow_bollard", "glow_sign_blue", "#efefeb"]],
	"signal_head": [3.3, ["#555a5e", "#1d1f21", "#efefeb", "#d8d4c4", "sig_red", "sig_amber", "sig_green"]],
	"traffic_cone": [0.76, ["#1d1f21", "#ef5a1c", "#efefeb"]],
	"crowd_barrier": [1.12, ["#a7adb1"]],
	"road_barrier": [1.2, ["#d42a2a", "#efefeb", "#e9e9e4", "#2a2c2e"]],
	"litter_bin": [0.95, ["#1d1f21", "#c9a227", "#0b0b0c"]],
	"bench": [0.85, ["#22262a", "#8a6440"]],
	"victorian_lamp": [4.71, ["#1b1e20", "glow_lamp"]],
	"bollard_iron": [0.96, ["#1d1f21"]],
}

## Facing checks: [model, material, "gt"/"lt", value]: the mean z of that material's vertices must be
## greater / less than value (the working face is toward +Z).
const FACING := [
	["signal_head", "sig_red", "gt", 0.2],
	["pillar_box", "#0f0f10", "gt", 0.2],
	["keep_left_bollard", "glow_sign_blue", "gt", 0.1],
	["litter_bin", "#0b0b0c", "gt", 0.2],
	["bus_shelter", "glass", "lt", -0.3],
	["wheelie_bin", "#1d1f21", "lt", -0.1],
]

var _fails := 0


func _ok(cond: bool, what: String) -> void:
	if not cond:
		_fails += 1
		print("TEST props_glb FAIL: ", what)


func _init() -> void:
	for nm: String in MODELS:
		_check(nm)
	if _fails == 0:
		print("TEST props_glb (%d models) PASS" % MODELS.size())
	else:
		print("TEST props_glb FAIL (%d problems)" % _fails)
	quit(1 if _fails > 0 else 0)


func _node_xform(st: GLTFState, idx: int) -> Transform3D:
	var nodes := st.get_nodes()
	var t := Transform3D.IDENTITY
	var i := idx
	while i >= 0:
		var n: GLTFNode = nodes[i]
		t = n.xform * t
		i = n.parent
	return t


func _check(nm: String) -> void:
	var path := DIR + nm + ".glb"
	if not FileAccess.file_exists(path):
		_ok(false, "%s: missing %s" % [nm, path])
		return
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(path, st)
	if err != OK:
		_ok(false, "%s: GLTFDocument error %d" % [nm, err])
		return
	var mesh_nodes: Array[int] = []
	var nodes := st.get_nodes()
	for i in nodes.size():
		if (nodes[i] as GLTFNode).mesh >= 0:
			mesh_nodes.append(i)
	_ok(mesh_nodes.size() == 1, "%s: %d mesh nodes, want 1" % [nm, mesh_nodes.size()])
	if mesh_nodes.is_empty():
		return
	var xf := _node_xform(st, mesh_nodes[0])
	var gm: GLTFMesh = st.get_meshes()[(nodes[mesh_nodes[0]] as GLTFNode).mesh]
	var im: ImporterMesh = gm.mesh
	var tris := 0
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var names: Array[String] = []
	var mean_z := {}
	for s in im.get_surface_count():
		var mat := im.get_surface_material(s)
		var key: String = mat.resource_name if mat else ""
		names.append(key)
		var arr := im.get_surface_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		tris += (idx.size() if idx != null and idx.size() > 0 else verts.size()) / 3
		var zs := 0.0
		for v in verts:
			var w := xf * v
			lo = lo.min(w)
			hi = hi.max(w)
			zs += w.z
		mean_z[key] = zs / maxf(1.0, float(verts.size()))
		if key.begins_with("sig_") and mat is BaseMaterial3D:
			var bm := mat as BaseMaterial3D
			var lit := bm.emission_enabled and bm.emission.get_luminance() * bm.emission_energy_multiplier > 0.01
			_ok(not lit, "%s: %s is exported lit (should be the off state)" % [nm, key])
		if key.begins_with("glow_") and mat is BaseMaterial3D:
			_ok((mat as BaseMaterial3D).emission_enabled, "%s: %s has no emission fallback" % [nm, key])
	var want: Array = MODELS[nm][1]
	var got_sorted := names.duplicate()
	got_sorted.sort()
	var want_sorted := want.duplicate()
	want_sorted.sort()
	_ok(got_sorted == want_sorted, "%s: materials %s, want %s" % [nm, str(got_sorted), str(want_sorted)])
	_ok(tris > 0 and tris <= TRI_BUDGET, "%s: %d tris (budget %d)" % [nm, tris, TRI_BUDGET])
	_ok(lo.y > -0.25 and lo.y < 0.011, "%s: lowest point y=%.3f, want ground level" % [nm, lo.y])
	var h: float = MODELS[nm][0]
	_ok(absf(hi.y - h) < h * 0.08 + 0.02, "%s: height %.2f m, want %.2f" % [nm, hi.y, h])
	for f in FACING:
		if f[0] != nm:
			continue
		var z: float = mean_z.get(f[1], NAN)
		var good: bool = (z > f[3]) if f[2] == "gt" else (z < f[3])
		_ok(good, "%s: %s mean z %.3f, want %s %.2f (working face toward +Z)" % [nm, f[1], z, f[2], f[3]])
	print("  %s: %d tris, %d materials, y %.2f..%.2f, x %.2f..%.2f, z %.2f..%.2f" % [nm, tris, names.size(), lo.y, hi.y, lo.x, hi.x, lo.z, hi.z])
