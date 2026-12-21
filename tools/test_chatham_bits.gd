extends SceneTree
## Headless check of the Blender set tools/blender/chatham_bits.py (docs/ASSETS_CHATHAM.md). The .glb files are
## read straight from disk with GLTFDocument, so no editor import is needed:
##   godot --headless --path . --script res://tools/test_chatham_bits.gd
## Checks: every model loads, stays under the 6000-triangle building budget, every material name resolves to a
## game material in LmChatham._blender(); the two landmarks sit on their mapped footprints (data/tiles) at the
## documented origin; the sign and parking_spot nodes are where docs/ASSETS_CHATHAM.md says, facing the documented
## way; the parking spot is on the carriageway edge of a road and level with the ground; the repeatable types have
## their origin at the street front.

const LmC = preload("res://scripts/lm_chatham.gd")
const Ter = preload("res://scripts/terrain.gd")

const DIR := "res://assets/models/"
const TRI_BUDGET := 6000

## Landmarks: name -> [origin x, y, z, footprint ring (game x, z pairs), tile file]
const LANDMARKS := {
	"old_fire_station": [-544.0, 13.2, 896.0, [-524.8, 886.8, -541.9, 914.0, -544.5, 912.9, -563.3, 900.3, -553.4, 884.8, -545.3, 889.5, -538.5, 878.4], "t_-1_0"],
	"chatham_station": [-611.2, 21.0, 1065.5, [-615.8, 1061.6, -627.1, 1080.6, -615.1, 1088.5, -612.3, 1084.0, -600.4, 1065.6, -591.7, 1052.1, -608.3, 1041.8, -612.3, 1048.0, -613.0, 1049.1, -608.8, 1051.6, -614.3, 1060.4], "t_-1_1"],
}

## Nodes: model -> {node: [game (or local for the repeatable types) position, facing (x, z) of the node's +Z]}
const NODES := {
	"old_fire_station": {
		"sign_tapntin": [Vector3(-533.26, 19.95, 900.46), Vector2(0.847, 0.532)],
		"sign_gurkha": [Vector3(-531.60, 15.31, 882.52), Vector2(0.523, -0.853)],
		# the car faces the node's -Z: (0.532, -0.847), so its +Z is the opposite
		"parking_spot": [Vector3(-530.53, 12.87, 902.17), Vector2(-0.532, 0.847)],
	},
	"chatham_station": {"sign_station": [Vector3(-623.82, 24.72, 1069.69), Vector2(-0.859, -0.511)]},
	"corner_pub": {
		"sign_pub": [Vector3(-0.75, 3.38, 0.30), Vector2(0.0, 1.0)],
		"sign_pub_hang": [Vector3(4.89, 4.25, -0.11), Vector2(0.707, -0.707)],
	},
	"shop_house": {},
	"engine_shed": {},
	"brick_warehouse": {},
}

const PARK_YAW := -0.561

var _fails := 0


func _ok(cond: bool, what: String) -> void:
	if not cond:
		_fails += 1
		print("TEST chatham_bits FAIL: ", what)


func _init() -> void:
	for nm: String in NODES:
		_check(nm)
	_check_skip()
	if _fails == 0:
		print("TEST chatham_bits (%d models) PASS" % NODES.size())
	else:
		print("TEST chatham_bits FAIL (%d problems)" % _fails)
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


func _mat_ok(key: String) -> bool:
	var k: String = LmC.BLENDER_MATS.get(key, key)
	return k.begins_with("#") or LmC.TEX.has(k) or k == "glass"


func _check(nm: String) -> void:
	var path := DIR + nm + ".glb"
	if not FileAccess.file_exists(path):
		_ok(false, "%s: missing %s" % [nm, path])
		return
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		_ok(false, "%s: GLTFDocument could not read it" % nm)
		return
	var lm: Array = LANDMARKS.get(nm, [])
	var org := Vector3(lm[0], lm[1], lm[2]) if not lm.is_empty() else Vector3.ZERO
	var nodes := st.get_nodes()
	var tris := 0
	var mats := {}
	var main_verts := PackedVector3Array()
	var main_count := 0
	var named := {}
	for i in nodes.size():
		var gn: GLTFNode = nodes[i]
		var xf := _node_xform(st, i)
		named[String(gn.resource_name)] = xf
		if gn.mesh < 0:
			continue
		var is_sign := String(gn.resource_name).begins_with("sign_")
		if not is_sign:
			main_count += 1
		var im: ImporterMesh = (st.get_meshes()[gn.mesh] as GLTFMesh).mesh
		for s in im.get_surface_count():
			var mat := im.get_surface_material(s)
			var key: String = mat.resource_name if mat else ""
			mats[key] = true
			var arr := im.get_surface_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			tris += (idx.size() if idx != null and idx.size() > 0 else verts.size()) / 3
			if not is_sign:
				for v in verts:
					main_verts.append(org + xf * v)
	_ok(main_count == 1, "%s: %d main mesh nodes, want 1" % [nm, main_count])
	_ok(tris > 0 and tris <= TRI_BUDGET, "%s: %d tris (budget %d)" % [nm, tris, TRI_BUDGET])
	for key: String in mats:
		_ok(_mat_ok(key), "%s: material '%s' is not a game material key" % [nm, key])
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for v in main_verts:
		lo = lo.min(v)
		hi = hi.max(v)
	print("  %s: %d tris, %d materials, x %.1f..%.1f y %.1f..%.1f z %.1f..%.1f" % [nm, tris, mats.size(), lo.x, hi.x, lo.y, hi.y, lo.z, hi.z])
	# documented nodes
	var want: Dictionary = NODES[nm]
	for nn: String in want:
		if not named.has(nn):
			_ok(false, "%s: node %s missing" % [nm, nn])
			continue
		var xf: Transform3D = named[nn]
		var p := org + xf.origin
		var f3 := xf.basis.z.normalized()
		var f := Vector2(f3.x, f3.z)
		var wp: Vector3 = want[nn][0]
		var wf: Vector2 = want[nn][1]
		_ok(p.distance_to(wp) < 0.05, "%s: %s at %s, documented %s" % [nm, nn, str(p), str(wp)])
		_ok(f.distance_to(wf) < 0.02 and absf(f3.y) < 0.02, "%s: %s +Z faces %s, documented %s" % [nm, nn, str(f), str(wf)])
		print("    %s: (%.2f, %.2f, %.2f) +Z toward (%.3f, %.3f)" % [nn, p.x, p.y, p.z, f.x, f.y])
	if lm.is_empty():
		# repeatable types: origin at the middle of the street front, at pavement level, walls down to -0.5
		_ok(absf(lo.y + 0.5) < 0.15, "%s: lowest point y=%.2f, want -0.5" % [nm, lo.y])
		_ok(absf(lo.x + hi.x) < 0.6, "%s: not centred on x (%.2f..%.2f)" % [nm, lo.x, hi.x])
		_ok(lo.z < -5.0 and hi.z > 0.0 and hi.z < 3.0, "%s: front not at z=0 facing +Z (z %.2f..%.2f)" % [nm, lo.z, hi.z])
		return
	# landmarks: every footprint corner is a corner of the model, nothing strays far outside the outline
	var foot: Array = lm[3]
	var flo := Vector2(INF, INF)
	var fhi := -flo
	for i in range(0, foot.size(), 2):
		var q := Vector2(foot[i], foot[i + 1])
		flo = flo.min(q)
		fhi = fhi.max(q)
		var best := INF
		for v in main_verts:
			best = minf(best, Vector2(v.x, v.z).distance_to(q))
		_ok(best < 0.1, "%s: footprint corner %s is %.2f m from the model" % [nm, str(q), best])
	# the station carries its 44 x 25 m deck slab, which runs out under the forecourt
	var spill := 10.0 if nm == "chatham_station" else 4.0
	_ok(lo.x > flo.x - spill and hi.x < fhi.x + spill and lo.z > flo.y - spill and hi.z < fhi.y + spill,
		"%s: model spills more than %.0f m outside the footprint box" % [nm, spill])
	var gmin := INF
	var gmax := -INF
	for i in range(0, foot.size(), 2):
		var g := Ter.height(foot[i], foot[i + 1])
		gmin = minf(gmin, g)
		gmax = maxf(gmax, g)
	print("    LIDAR ground at the corners %.2f..%.2f, model base %.2f" % [gmin, gmax, lo.y])
	if nm == "old_fire_station":
		_ok(lo.y <= gmin + 0.05, "%s: base %.2f floats over the ground (lowest corner %.2f)" % [nm, lo.y, gmin])
		# the Railway Street front (appliance doors) and the north face (restaurant door): the ground must stay
		# between the bottom of the walls and 0.45 m above the model level, so no door is buried or left hanging
		for seg in [[Vector2(-524.8, 886.8), Vector2(-541.9, 914.0), Vector2(0.847, 0.532), 0.9], [Vector2(-538.5, 878.4), Vector2(-524.8, 886.8), Vector2(0.523, -0.853), 1.0]]:
			for k in 11:
				var q: Vector2 = seg[0].lerp(seg[1], k / 10.0 * seg[3]) + seg[2] * 0.6
				var g := Ter.height(q.x, q.y) - org.y
				_ok(g > lo.y - org.y and g < 0.5,"%s: ground at %s is %+.2f m from the model level" % [nm, str(q), g])
		_check_parking(org, named)
	if nm == "chatham_station":
		# it stands on its own deck slab over the cutting: the slab must be there and clear of the cutting floor
		_ok(absf(lo.y - (org.y - 0.5)) < 0.05 and lo.y > gmax, "%s: deck underside %.2f, cutting up to %.2f" % [nm, lo.y, gmax])
		_check_station_roads(foot, org.y)


## Collision walls go round the station outline from the deck (y0) up: no carriageway may run through it at deck
## level, and one passing under it (layer < 0, in the cutting) must clear the bottom of the walls.
func _check_station_roads(foot: Array, y0: float) -> void:
	var ring := PackedVector2Array()
	for i in range(0, foot.size(), 2):
		ring.append(Vector2(foot[i], foot[i + 1]))
	var hits := 0
	for w: Dictionary in _ways("t_-1_1") + _ways("t_-1_0"):
		var t: Dictionary = w.t
		var hw: String = t.get("highway", "")
		if hw in ["", "footway", "pedestrian", "steps", "path", "cycleway", "platform"] or t.get("area", "") == "yes":
			continue
		var pts: Array = w.p
		for i in range(0, pts.size() - 2, 2):
			var a := Vector2(pts[i], pts[i + 1]) * 0.1
			var b := Vector2(pts[i + 2], pts[i + 3]) * 0.1
			var inside := Geometry2D.is_point_in_polygon(a, ring) or Geometry2D.is_point_in_polygon(b, ring)
			for j in ring.size():
				if inside:
					break
				inside = Geometry2D.segment_intersects_segment(a, b, ring[j], ring[(j + 1) % ring.size()]) != null
			if inside:
				var layer := int(t.get("layer", "0"))
				var top := maxf(Ter.height(a.x, a.y), Ter.height(b.x, b.y)) + 1.8
				print("    road through the station outline: %s %s (layer %d), ground + 1.8 m = %.2f, walls from %.2f" % [hw, t.get("name", ""), layer, top, y0])
				if layer >= 0 or top > y0:
					hits += 1
				break
	_ok(hits == 0, "chatham_station: %d roads cross the outline the collision walls follow" % hits)


## The parking spot: on the ground, on a road's edge, facing along it with the kerb on the car's left.
func _check_parking(org: Vector3, named: Dictionary) -> void:
	if not named.has("parking_spot"):
		return
	var xf: Transform3D = named["parking_spot"]
	var p := org + xf.origin
	var fwd3 := -xf.basis.z.normalized()
	var fwd := Vector2(fwd3.x, fwd3.z)
	var yaw := atan2(-fwd.x, -fwd.y)
	_ok(absf(yaw - PARK_YAW) < 0.01, "parking_spot yaw %.3f, documented %.3f" % [yaw, PARK_YAW])
	var g := Ter.height(p.x, p.z)
	print("    parking_spot ground %.2f (node y %.2f)" % [g, p.y])
	_ok(absf(g - p.y) < 1.0, "parking_spot y %.2f but the ground there is %.2f" % [p.y, g])
	var best := INF
	var bdir := Vector2.ZERO
	var bname := ""
	var bkind := ""
	for w: Dictionary in _ways("t_-1_0"):
		var t: Dictionary = w.t
		var hw: String = t.get("highway", "")
		if hw in ["", "footway", "pedestrian", "steps", "path", "cycleway", "service"] or t.get("area", "") == "yes":
			continue
		var pts: Array = w.p
		for i in range(0, pts.size() - 2, 2):
			var a := Vector2(pts[i], pts[i + 1]) * 0.1
			var b := Vector2(pts[i + 2], pts[i + 3]) * 0.1
			var c := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), a, b)
			var d := c.distance_to(Vector2(p.x, p.z))
			if d < best:
				best = d
				bdir = (b - a).normalized()
				bname = t.get("name", "?")
				bkind = hw
	var along := absf(bdir.dot(fwd))
	print("    parking_spot: nearest road %s (%s) %.1f m away, heading %.2f of the way along it" % [bname, bkind, best, along])
	_ok(best < 6.0, "parking_spot is %.1f m from the nearest road centreline" % best)
	_ok(along > 0.9, "parking_spot heading is not along the road (cos %.2f)" % along)


func _ways(tile: String) -> Array:
	var txt := FileAccess.get_file_as_string("res://data/tiles/%s.json" % tile)
	var data = JSON.parse_string(txt)
	return data if data is Array else []


## The fire station's first mapped point must be the one to add to LmChatham.SKIP; the station's is there already.
func _check_skip() -> void:
	for nm: String in LANDMARKS:
		var lm: Array = LANDMARKS[nm]
		var p0 := Vector2(lm[3][0], lm[3][1])
		var found := false
		for w: Dictionary in _ways(lm[4]):
			var pts: Array = w.p
			if w.t.has("building") and pts.size() >= 2 and Vector2(pts[0], pts[1]).distance_to(p0 * 10.0) < 2.0:
				found = true
				break
		_ok(found, "%s: no mapped building starts at %s in %s" % [nm, str(p0), lm[4]])
	var has_station := false
	for q in LmC.SKIP:
		if q.distance_to(Vector2(-615.8, 1061.6)) < 1.5:
			has_station = true
	_ok(has_station, "chatham_station: (-615.8, 1061.6) missing from LmChatham.SKIP")
