extends SceneTree
## Headless check of the Blender dockyard pack (tools/blender/dockyard.py, docs/ASSETS_DOCKYARD.md). The .glb files
## are read straight from disk with GLTFDocument, so no editor import is needed:
##   godot --headless --path . --script res://tools/test_dockyard_glb.gd
## Checks: every model loads as one mesh, stays in its triangle budget, has the documented height, and every
## material name resolves to a game material in LmChatham._blender(); the placed buildings (covered slip, the
## eight Ropery pieces, the guard house) land on their mapped footprints (data/tiles/t_-1_-1.json) at the
## documented positions and yaws, facing the documented way; the bastion's sally port and the cannon's muzzle
## are where the doc says. It also prints the LIDAR ground (Terrain.height) at each documented position and the
## water-mask state of the quay props, for the integrator.

const LmC = preload("res://scripts/lm_chatham.gd")
const Ter = preload("res://scripts/terrain.gd")

const DIR := "res://assets/models/"

## name -> [triangle budget, top (max y) m, tolerance m]
const MODELS := {
	"covered_slip": [6000, 20.0, 0.4],
	"ropery_section": [6000, 14.87, 0.3],
	"ropery_end": [6000, 14.2, 0.4],
	"dockyard_guard_house": [6000, 7.6, 0.2],
	"fort_amherst_bastion": [6000, 8.4, 0.2],
	"slipway_apron": [600, 0.10, 0.02],   # setts at 0.08, the granite gutter 2 cm proud
	"capstan": [600, 1.11, 0.06],
	"bollard_dock": [600, 0.72, 0.04],
	"anchor": [600, 4.4, 0.1],
	"cannon_on_carriage": [600, 1.23, 0.06],
	"dock_crane": [1000, 19.0, 0.6],
}

# Ropery: centreline start and direction (game x, z), section yaw (docs/ASSETS_DOCKYARD.md)
const RS := Vector2(-376.79, 26.82)
const RU := Vector2(0.24738, -0.96892)
const RYAW := 1.3209

var _fails := 0
var _models := {}     # name -> {mat: PackedVector3Array of vertices in model space}
var _water: Image
var _meta := {}


func _ok(cond: bool, what: String) -> void:
	if not cond:
		_fails += 1
		print("TEST dockyard_glb FAIL: ", what)


func _init() -> void:
	for nm: String in MODELS:
		_load(nm)
	_placements()
	_report_ground()
	if _fails == 0:
		print("TEST dockyard_glb (%d models, placements) PASS" % MODELS.size())
	else:
		print("TEST dockyard_glb FAIL (%d problems)" % _fails)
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


func _valid_key(key: String) -> bool:
	key = LmC.BLENDER_MATS.get(key, key)
	if key.begins_with("#"):
		return key.length() == 7 and key.substr(1).is_valid_hex_number()
	return LmC.TEX.has(key) or key in ["glass"]


func _load(nm: String) -> void:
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
	var by_mat := {}
	for s in im.get_surface_count():
		var mat := im.get_surface_material(s)
		var key: String = mat.resource_name if mat else ""
		_ok(_valid_key(key), "%s: material '%s' is not a game material key" % [nm, key])
		var arr := im.get_surface_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx = arr[Mesh.ARRAY_INDEX]
		tris += (idx.size() if idx != null and idx.size() > 0 else verts.size()) / 3
		var pts := PackedVector3Array()
		for v in verts:
			var w := xf * v
			lo = lo.min(w)
			hi = hi.max(w)
			pts.append(w)
		by_mat[key] = (by_mat.get(key, PackedVector3Array()) as PackedVector3Array) + pts
	_models[nm] = by_mat
	var spec: Array = MODELS[nm]
	_ok(tris > 0 and tris <= int(spec[0]), "%s: %d tris (budget %d)" % [nm, tris, spec[0]])
	_ok(absf(hi.y - float(spec[1])) <= float(spec[2]), "%s: top %.2f m, want %.2f" % [nm, hi.y, spec[1]])
	print("  %s: %d tris, %d materials, y %.2f..%.2f, x %.2f..%.2f, z %.2f..%.2f" % [nm, tris, by_mat.size(), lo.y, hi.y, lo.x, hi.x, lo.z, hi.z])


func _verts(nm: String, key: String) -> PackedVector3Array:
	var m: Dictionary = _models.get(nm, {})
	return m.get(key, PackedVector3Array())


func _mean(p: PackedVector3Array) -> Vector3:
	var s := Vector3.ZERO
	for v in p:
		s += v
	return s / maxf(1.0, float(p.size()))


## Model-space point to game x/z for an instance at (x, z) turned `yaw` (Node3D.rotation.y).
func _to_game(v: Vector3, pos: Vector2, yaw: float) -> Vector2:
	var r := Basis(Vector3.UP, yaw) * v
	return pos + Vector2(r.x, r.z)


func _footprint(tile: String, name: String) -> PackedVector2Array:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/%s.json" % tile))
	var out := PackedVector2Array()
	if data == null:
		return out
	for f in data:
		var t: Dictionary = f.get("t", {})
		if t.get("name", "") == name and t.has("building"):
			var p: Array = f["p"]
			for i in range(0, p.size(), 2):
				out.append(Vector2(float(p[i]) * 0.1, float(p[i + 1]) * 0.1))
			return out
	return out


## Share of the points inside the ring, or within `tol` metres of its edge.
func _share_on(pts: PackedVector2Array, ring: PackedVector2Array, tol: float) -> float:
	if pts.is_empty() or ring.size() < 3:
		return 0.0
	var good := 0
	for p in pts:
		if Geometry2D.is_point_in_polygon(p, ring):
			good += 1
			continue
		for i in ring.size():
			var c := Geometry2D.get_closest_point_to_segment(p, ring[i], ring[(i + 1) % ring.size()])
			if c.distance_to(p) <= tol:
				good += 1
				break
	return float(good) / float(pts.size())


## Ground-level vertices (model y < ymax) of one material, in game x/z.
func _ground_pts(nm: String, key: String, pos: Vector2, yaw: float, ymax: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in _verts(nm, key):
		if v.y < ymax:
			out.append(_to_game(v, pos, yaw))
	return out


func _placements() -> void:
	# --- covered slip: rotation baked, yaw 0, on the No. 3 footprint
	var slip := _footprint("t_-1_-1", "No. 3 Covered Slipway")
	_ok(slip.size() > 3, "No. 3 Covered Slipway footprint not found")
	var so := Vector2(-204.3, -720.2)
	_ok(Geometry2D.is_point_in_polygon(so, slip), "covered_slip origin outside its footprint")
	var share := _share_on(_ground_pts("covered_slip", "#6b5440", so, 0.0, 0.5), slip, 2.0)
	print("  covered_slip: %.0f%% of the post feet on the No. 3 footprint" % (share * 100.0))
	_ok(share >= 0.9, "covered_slip: only %.0f%% of the posts on the footprint" % (share * 100.0))
	var ax := Vector2(0.832, 0.555)
	var worst := 0.0
	for v in _verts("covered_slip", "#aeb3b6"):
		worst = maxf(worst, absf(Vector2(v.x, v.z).cross(ax)))
	_ok(worst < 1.0, "covered_slip: ridge cap strays %.2f m off the axis (0.832, 0.555)" % worst)
	_ok(slip.size() > 0 and slip[0].distance_to(Vector2(-168.1, -721.5)) < 1.5, "No. 3 slip first point is not LmMaritime.SKIP's")

	# --- Ropery: two ends and six sections on "The Victorian Ropery"
	var rope := _footprint("t_-1_-1", "The Victorian Ropery")
	_ok(rope.size() > 3, "Ropery footprint not found")
	var pieces := [["ropery_end", RS + RU * 6.0, RYAW + PI]]
	for i in 6:
		pieces.append(["ropery_section", RS + RU * (36.0 + 60.0 * i), RYAW])
	pieces.append(["ropery_end", RS + RU * 366.0, RYAW])
	var doc_pos := [Vector2(-375.31, 21.01), Vector2(-367.88, -8.06), Vector2(-353.04, -66.20), Vector2(-338.20, -124.33),
		Vector2(-323.36, -182.47), Vector2(-308.51, -240.60), Vector2(-293.67, -298.74), Vector2(-286.25, -327.81)]
	var all := PackedVector2Array()
	for i in pieces.size():
		var pc: Array = pieces[i]
		_ok((pc[1] as Vector2).distance_to(doc_pos[i]) < 0.05, "Ropery piece %d: doc position %s, centreline gives %s" % [i, doc_pos[i], pc[1]])
		all.append_array(_ground_pts(pc[0], "ch_brick_old", pc[1], pc[2], 0.5))
	share = _share_on(all, rope, 1.5)
	print("  ropery: %.0f%% of the wall feet on the Ropery footprint" % (share * 100.0))
	_ok(share >= 0.9, "ropery: only %.0f%% of the wall feet on the footprint" % (share * 100.0))
	# section model +x must run along u (north), the cart door (model +z) must face east (Dock Road)
	var fx := _to_game(Vector3(1, 0, 0), Vector2.ZERO, RYAW)
	_ok(fx.dot(RU) > 0.999, "ropery_section yaw does not turn +x onto u")
	var door := _mean(_verts("ropery_section", "#3b2f26"))
	_ok(door.z > 7.0, "ropery_section cart door at model z %.2f, want the +z (front) wall" % door.z)
	_ok(_to_game(door, Vector2.ZERO, RYAW).x > 0.0, "ropery cart door does not face east")
	var gdoor := _mean(_verts("ropery_end", "#3b2f26"))
	_ok(gdoor.x > 5.9, "ropery_end gable door at model x %.2f, want the +x gable" % gdoor.x)
	_ok(rope.size() > 0 and rope[0].distance_to(Vector2(-293.1, -332.3)) < 0.1, "Ropery first point moved: %s" % [rope[0] if rope.size() > 0 else "none"])

	# --- guard house on "The Guard House (Cafe)"
	var gh := _footprint("t_-1_-1", "The Guard House (Cafe)")
	_ok(gh.size() > 3, "Guard House (Cafe) footprint not found")
	var gp := Vector2(-261.5, -326.15)
	share = _share_on(_ground_pts("dockyard_guard_house", "ch_brick_old", gp, 1.2453, 0.5), gh, 1.0)
	share = minf(share, _share_on(_ground_pts("dockyard_guard_house", "ch_greystone", gp, 1.2453, 0.5), gh, 1.0))
	print("  dockyard_guard_house: %.0f%% of the plinth/wall feet on the footprint" % (share * 100.0))
	_ok(share >= 0.9, "dockyard_guard_house: only %.0f%% on the footprint" % (share * 100.0))
	var gd := _to_game(_mean(_verts("dockyard_guard_house", "#2f4a3a")), Vector2.ZERO, 1.2453)
	_ok(gd.x > 0.0 and absf(gd.normalized().dot(Vector2(0.9476, 0.3196))) > 0.9, "guard house door does not face east (%s)" % gd)
	_ok(gh.size() > 0 and gh[0].distance_to(Vector2(-263.6, -331.3)) < 0.1, "Guard House (Cafe) first point moved")

	# --- bastion: sally port and salient as documented (model space)
	var sp := _mean(_verts("fort_amherst_bastion", "#101112"))
	_ok(Vector2(sp.x, sp.z).distance_to(Vector2(-9.45, -5.84)) < 0.6, "bastion sally port at local (%.2f, %.2f), doc (-9.45, -5.84)" % [sp.x, sp.z])
	var lawn := _verts("fort_amherst_bastion", "ch_lawn")
	var zmin := INF
	for v in lawn:
		zmin = minf(zmin, v.z)
	_ok(zmin < -10.0, "bastion rampart should run back along model -z")

	# --- cannon muzzle toward model +z; crane hook at the jib head on +x
	var bar := _verts("cannon_on_carriage", "#1e2124")
	var zmax := -INF
	for v in bar:
		zmax = maxf(zmax, v.z)
	_ok(zmax > 2.0, "cannon muzzle does not reach model +z (max z %.2f)" % zmax)
	var hook := _mean(_verts("dock_crane", "#b08a2e"))
	_ok(absf(hook.x - 13.6) < 0.3 and absf(hook.z) < 0.3, "crane hook at %s, want x 13.6 on the jib axis" % hook)


func _water_at(x: float, z: float) -> bool:
	if _water == null:
		return false
	var u: float = (x - float(_meta.x0)) / float(_meta.w)
	var v: float = (z - float(_meta.z0)) / float(_meta.h)
	if u < 0.0 or v < 0.0 or u >= 1.0 or v >= 1.0:
		return false
	return _water.get_pixel(int(u * _water.get_width()), int(v * _water.get_height())).r > 0.5


const QUAY_MIN := 3.5   # quay top: LIDAR ground at least this high (Terrain.water_level is 1.0)

# Quay props as docs/ASSETS_DOCKYARD.md lists them (game x, z). The open slips between the quays are low ground
# (~1-2 m), so every point must be quay-high land with the river within 10 m to the west.
const BOLLARDS := [Vector2(-254, -683), Vector2(-265, -660), Vector2(-266, -650), Vector2(-266, -640), Vector2(-286, -608),
	Vector2(-286, -596), Vector2(-286, -584), Vector2(-298, -552), Vector2(-298, -540)]
const CAPSTANS := [Vector2(-264, -655), Vector2(-283, -602), Vector2(-295, -546)]
const CRANE := Vector2(-251.0, -672.0)
const CRANE_YAW := 2.785
const BASTION := Vector2(-252.0, 358.0)   # salient
const BASTION_YAW := -1.2208


func _report_ground() -> void:
	_meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/meta.json"))
	_water = Image.load_from_file(ProjectSettings.globalize_path("res://data/water_mask.png"))
	_ok(_water != null and not _water.is_empty(), "data/water_mask.png did not load")
	if _water != null and _water.is_compressed():
		_water.decompress()
	_ok(Ter.available(), "no terrain data")
	# --- covered slip: model ground is the inland level (~4.5); the river end falls to ~1.5 (posts reach -3.5)
	var line := "  ground along the No. 3 slip axis from the river end (every 10 m):"
	for i in 11:
		var p := Vector2(-231.3, -738.3) + Vector2(0.832, 0.555) * (10.0 * i)
		line += " %.1f" % Ter.height(p.x, p.y)
	print(line)
	var sg := Ter.height(-204.3, -720.2)
	_ok(absf(sg - 4.5) < 0.5, "covered_slip: ground at the origin %.2f, doc says 4.5" % sg)
	_ok(Ter.height(-231.3, -738.3) > sg - 3.5, "covered_slip: river end lower than the posts reach")
	# --- guard house and apron tiles
	print("  ground guard house %.2f (doc 8.7), apron mouth %.2f%s (doc 1.3, tile 3.3 m deep), aprons inland %.2f / %.2f" % [
		Ter.height(-261.5, -326.15), Ter.height(-239.6, -743.9), " water" if _water_at(-239.6, -743.9) else "",
		Ter.height(-143.5, -679.6), Ter.height(-126.9, -668.5)])
	_ok(absf(Ter.height(-261.5, -326.15) - 8.7) < 0.3, "guard house ground moved from 8.7")
	_ok(Ter.height(-239.6, -743.9) > 1.3 - 3.3, "apron mouth: tile not deep enough for the river bed there")
	# --- Ropery: per-piece y at the piece centre; the walls reach 1.6 m below it
	var worst := 0.0
	line = "  Ropery piece ground (centre):"
	for c: float in [3.0, 36.0, 96.0, 156.0, 216.0, 276.0, 336.0, 369.0]:
		var half := 3.0 if c < 10.0 or c > 360.0 else 30.0
		var pc := RS + RU * c
		var y := Ter.height(pc.x, pc.y)
		line += " %.2f" % y
		for e: float in [-half, half]:
			var pe := RS + RU * (c + e)
			worst = maxf(worst, y - Ter.height(pe.x, pe.y))
	print(line)
	print("  Ropery: worst drop from a piece's centre to its end %.2f m (walls reach 1.6 m down)" % worst)
	_ok(worst < 1.6, "Ropery: a piece end would float (%.2f m)" % worst)
	# --- bastion: salient on the flat at the scarp foot, rampart top level with the ground at the face ends
	var by := Ter.height(BASTION.x, BASTION.y)
	var fa := _to_game(Vector3(-16.85, 0, -14.14), BASTION, BASTION_YAW)
	var fb := _to_game(Vector3(16.85, 0, -14.14), BASTION, BASTION_YAW)
	var sp := _to_game(Vector3(-9.45, 0, -5.84), BASTION, BASTION_YAW)
	var back := _to_game(Vector3(0, 0, -24.14), BASTION, BASTION_YAW)
	print("  bastion at (%.0f, %.0f) yaw %.4f: y %.2f, rampart top %.2f, ground at face ends %.2f / %.2f, sally port (%.2f, %.2f) ground %.2f, rampart back %.2f" % [
		BASTION.x, BASTION.y, BASTION_YAW, by, by + 7.0, Ter.height(fa.x, fa.y), Ter.height(fb.x, fb.y), sp.x, sp.y,
		Ter.height(sp.x, sp.y), Ter.height(back.x, back.y)])
	_ok(absf(Ter.height(fa.x, fa.y) - (by + 7.0)) < 1.5 and absf(Ter.height(fb.x, fb.y) - (by + 7.0)) < 1.5,
		"bastion: face ends off the rampart level")
	_ok(absf(Ter.height(sp.x, sp.y) - by) < 1.0, "bastion: sally port not at ground level")
	# the part above ground: salient, face ends, back of the rampart top (the back slope is under the hill)
	var plan := PackedVector2Array()
	for l: Vector2 in [Vector2(0, 2.05), Vector2(-16.85, -14.14), Vector2(-16.85, -24.14), Vector2(16.85, -24.14), Vector2(16.85, -14.14)]:
		plan.append(_to_game(Vector3(l.x, 0, l.y), BASTION, BASTION_YAW))
	_ok(_clear_of_map("t_-1_0", plan, true), "bastion plan overlaps a mapped road or building")
	# --- quay props
	for q: Vector2 in BOLLARDS + CAPSTANS:
		var d := _quay_check(q, 1.0)
		print("  quay prop (%d, %d): ground %.2f, river %s m west" % [q.x, q.y, Ter.height(q.x, q.y), ("%.1f" % d) if d >= 0.0 else "none within 10"])
	# crane: four portal legs on the quay, jib head over the river
	var legs := ""
	for c in [Vector2(-3.5, -3.5), Vector2(3.5, -3.5), Vector2(-3.5, 3.5), Vector2(3.5, 3.5)]:
		var q: Vector2 = CRANE + c
		legs += " %.2f" % Ter.height(q.x, q.y)
		_ok(not _water_at(q.x, q.y) and Ter.height(q.x, q.y) >= QUAY_MIN, "dock_crane leg at %s not on the quay" % q)
	var head := _to_game(Vector3(13.6, 0, 0), CRANE, CRANE_YAW)
	print("  dock_crane at (%.0f, %.0f): ground under the legs%s; jib head over (%.1f, %.1f)%s" % [CRANE.x, CRANE.y, legs,
		head.x, head.y, " river" if _water_at(head.x, head.y) else " land"])
	_ok(_water_at(head.x, head.y), "dock_crane jib head not over the river")
	# anchors
	print("  ground anchors: main gate %.2f, by the slips %.2f" % [Ter.height(-240.0, -238.0), Ter.height(-150.0, -650.0)])
	# nothing mapped under the inland apron tiles, the anchors and the crane portal
	for a: Vector2 in [Vector2(-143.5, -679.6), Vector2(-126.9, -668.5)]:
		var sq := PackedVector2Array()
		for c: Vector2 in [Vector2(-10, -10), Vector2(10, -10), Vector2(10, 10), Vector2(-10, 10)]:
			sq.append(_to_game(Vector3(c.x, 0, c.y), a, -0.588))
		_ok(_clear_of_map("t_-1_-1", sq, false), "apron tile at %s overlaps a mapped building" % a)
	for a: Vector2 in [Vector2(-240.0, -238.0), Vector2(-150.0, -650.0), CRANE]:
		var r := 3.6 if a == CRANE else 1.8
		var sq := PackedVector2Array([a + Vector2(-r, -r), a + Vector2(r, -r), a + Vector2(r, r), a + Vector2(-r, r)])
		_ok(_clear_of_map("t_-1_-1", sq, true), "prop at %s overlaps a mapped building or road" % a)


## A quay prop spot: land, quay-high within `r` m round it, and the river within 10 m to the west.
## Returns the distance to the river.
func _quay_check(q: Vector2, r: float) -> float:
	for c in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		var p: Vector2 = q + c
		_ok(not _water_at(p.x, p.y) and Ter.height(p.x, p.y) >= QUAY_MIN, "quay prop at %s: %s is not quay-high land (%.2f)" % [q, p, Ter.height(p.x, p.y)])
	for s in 21:
		if _water_at(q.x - s * 0.5, q.y):
			return s * 0.5
	_ok(false, "quay prop at %s: no river within 10 m to the west" % q)
	return -1.0


## True when no mapped building outline (and, with `roads`, no road or path line) in the tile crosses the plan.
func _clear_of_map(tile: String, plan: PackedVector2Array, roads: bool) -> bool:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/%s.json" % tile))
	if data == null:
		return false
	var clear := true
	for f in data:
		var t: Dictionary = f.get("t", {})
		if not (t.has("building") or (roads and t.has("highway"))):
			continue
		var p: Array = f["p"]
		var pts := PackedVector2Array()
		for i in range(0, p.size(), 2):
			pts.append(Vector2(float(p[i]) * 0.1, float(p[i + 1]) * 0.1))
		var hit := false
		if t.has("building"):
			hit = not Geometry2D.intersect_polygons(pts, plan).is_empty()
		else:
			hit = not Geometry2D.intersect_polyline_with_polygon(pts, plan).is_empty()
		if hit:
			print("    plan %s meets %s '%s' at %s" % [plan[0], "building" if t.has("building") else t["highway"], t.get("name", ""), pts[0]])
			clear = false
	return clear


