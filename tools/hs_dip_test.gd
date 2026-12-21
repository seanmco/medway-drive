extends SceneTree
## Old High Street dip (docs/OWNER_REQUESTS_2_0.md section 5): headless checks of the road profile fix, the six
## Blender models (hs_*.glb) and their placement, and (once the tile builder integration below has landed) that
## no wall, verge or pavement stands in the High Street carriageway at the bottom of the dip.
##   godot --headless --path . --script res://tools/hs_dip_test.gd
## Prints "TEST hs_dip PASS (0 failed)" or "TEST hs_dip FAIL (n failed)".
##
## INTEGRATION (files owned by other chains; the same text is in docs/INTEGRATE_OWNER_REQUESTS.md, "Old High
## Street dip"):
##
## 1. scripts/tile_builder.gd, TileBuilder.survey_fix(): first line of the function body, before the
##    `if key != "-1_0" ...` return:
##        LmBridges.road_fix(key, t, p, hts)
##    (the High Street, its north-east footway and the Leech Court / Nags Head Lane end nodes follow the true
##    low point of the dip instead of the V to 0.1 m made by the Leech Court car park ramp's shared node).
##
## 2. scripts/tile_builder.gd, class Works, the brick wedge: in _bank(), replace the first six lines of the
##    `for s in [-1.0, 1.0]:` body
##        var e: Vector2 = nr * s * (half + 0.5)
##        var o: Vector2 = nr * s * half
##        var ra := maxf(ha - G(a + e), 0.0)
##        var rb := maxf(hb - G(b + e), 0.0)
##        var ea: Vector2 = nr * s * (half + 0.5 + ra * 1.6)
##        var eb: Vector2 = nr * s * (half + 0.5 + rb * 1.6)
##    with
##        # a bank beside a lower road stops short of that road's lanes, kerb included (St Margaret's Banks above
##        # the High Street dip stood its wall and verge 1.3 m into the carriageway)
##        var reach := half + 0.85
##        while reach > 1.5 and (_lane_below(a + nr * s * reach, ha) or _lane_below(b + nr * s * reach, hb) or _lane_below((a + b) * 0.5 + nr * s * reach, (ha + hb) * 0.5)):
##            reach -= 0.25
##        var e: Vector2 = nr * s * minf(half + 0.5, reach - 0.35)
##        var o: Vector2 = nr * s * minf(half, reach - 0.85)
##        var ra := maxf(ha - G(a + e), 0.0)
##        var rb := maxf(hb - G(b + e), 0.0)
##        var ea: Vector2 = e + nr * s * ra * 1.6
##        var eb: Vector2 = e + nr * s * rb * 1.6
##    in the retaining-wall branch replace `var w2: Vector2 = nr * s * (half + 0.85)` with
##        var w2: Vector2 = nr * s * reach
##    and add to class Works, just above `## embankment: grass verge, ...` / `func _bank(`:
##        ## True when another road's lane runs more than a metre below height top at q (its kerb 0.3 m wider).
##        func _lane_below(q: Vector2, top: float) -> bool:
##            return in_lane(q, top, -1.0, 14.0, -0.3, owner_id)
##
## 3. scripts/tile_builder.gd, build(): a road tagged sidewalk=left gets its pavement on that side only (St
##    Margaret's Banks' second pavement floated 1.1 m over the High Street lanes):
##        flats[L_PAVE].verge(p,w,hts,pave,kerb,0.1,a2 and oneway)
##    becomes
##        flats[L_PAVE].verge(p,w,hts,pave,kerb,0.1,(a2 and oneway) or sw == "left")
##
## Checked on a patched copy of tile_builder.gd (tile -2_0): faces standing in the High Street lanes at the dip
## went from 81 wall + 68 verge + 63 pavement triangles to 0. Nothing else is needed from main.gd or other files:
## the models load through LmRochester.factories("-2_0") and LmRochester.SKIP.

const MODELS := ["hs_rail_bridge", "hs_retaining_wall", "hs_warehouse", "hs_instruments", "hs_nags_head", "hs_flats"]
const NAMES := ["High Street railway bridge", "High Street retaining wall", "High Street warehouse range",
	"Instruments sign building", "The Nags Head", "Leech Court flats"]
const HS_HALF := 3.25

var failed := 0
var roads: Array = []      # [PackedVector2Array, PackedFloat32Array heights after road_fix, half width, name]


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


func _init() -> void:
	Terrain.setup()
	var data: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_-2_0.json"))
	_roads(data)
	_profile(data)
	_skips(data)
	var nodes := _models()
	_clearance(nodes)
	_wedge(data)
	for n in nodes:
		n.free()
	print("TEST hs_dip %s (%d failed)" % ["PASS" if failed == 0 else "FAIL", failed])
	quit(0 if failed == 0 else 1)


func _pts(f: Dictionary) -> PackedVector2Array:
	var p := PackedVector2Array()
	var a: Array = f["p"]
	for k in range(0, a.size() - 1, 2):
		p.append(Vector2(float(a[k]) * 0.1, float(a[k + 1]) * 0.1))
	return p


func _roads(data: Array) -> void:
	for f in data:
		var t: Dictionary = f["t"]
		if not t.has("highway") or not TileBuilder.ROAD.has(t["highway"]) or not f.has("e"):
			continue
		if t.get("tunnel", "no") != "no" or t.get("bridge", "no") != "no" or t.get("layer", "0") == "-1":
			continue
		var p := _pts(f)
		var near := false
		for q in p:
			if q.x > -1370 and q.x < -1190 and q.y > 580 and q.y < 720:
				near = true
		if not near:
			continue
		var h := PackedFloat32Array()
		for e in f["e"]:
			h.append(float(e) * 0.1)
		LmBridges.road_fix("-2_0", t, p, h)
		roads.append([p, h, TileBuilder.road_width(t, false) * 0.5, String(t.get("name", ""))])


## Nearest car road to q (of the names in only, if given): [distance from its centre line, its half width, its height there, name].
func _nearest(q: Vector2, only: Array = []) -> Array:
	var best := [INF, 0.0, 0.0, ""]
	for r in roads:
		if not only.is_empty() and not r[3] in only:
			continue
		var p: PackedVector2Array = r[0]
		var h: PackedFloat32Array = r[1]
		for i in p.size() - 1:
			var c := Geometry2D.get_closest_point_to_segment(q, p[i], p[i + 1])
			var d := c.distance_to(q)
			if d < best[0]:
				var t := c.distance_to(p[i]) / maxf(p[i].distance_to(p[i + 1]), 0.001)
				best = [d, r[2], lerpf(h[i], h[i + 1], t), r[3]]
	return best


func _profile(data: Array) -> void:
	print("road profile through the dip (LmBridges.road_fix)")
	var lo := INF
	var steep := 0.0
	var ends := {}
	for f in data:
		var t: Dictionary = f["t"]
		var nm: String = t.get("name", "")
		if not nm in ["High Street", "Leech Court", "Nags Head Lane"] or not f.has("e"):
			continue
		var p := _pts(f)
		var h := PackedFloat32Array()
		for e in f["e"]:
			h.append(float(e) * 0.1)
		LmBridges.road_fix("-2_0", t, p, h)
		for i in p.size():
			if p[i].distance_to(LmBridges.HS_DIP_LEECH) < 0.3 or p[i].distance_to(LmBridges.HS_DIP_NAGS) < 0.3:
				var k := "%.1f,%.1f" % [p[i].x, p[i].y]
				if not ends.has(k):
					ends[k] = []
				ends[k].append(h[i])
		if nm != "High Street" or t.get("highway", "") == "footway":
			continue
		for i in p.size():
			if p[i].x > -1345 and p[i].x < -1280 and p[i].y > 590 and p[i].y < 670:
				lo = minf(lo, h[i])
				if i > 0:
					steep = maxf(steep, absf(h[i] - h[i - 1]) / maxf(p[i].distance_to(p[i - 1]), 0.1))
	check(lo >= 1.6 and lo <= 1.8, "low point of the carriageway %.2f m (LIDAR at the kerb 1.6 to 2.0)" % lo)
	check(steep < 0.12, "steepest grade in the dip %.1f %%" % (steep * 100.0))
	var mism := 0.0
	for k in ends:
		var a: Array = ends[k]
		for v in a:
			mism = maxf(mism, absf(float(v) - float(a[0])))
	check(ends.size() == 2 and mism < 0.01, "shared end nodes (Leech Court, Nags Head Lane) agree: %d nodes, %.2f m apart" % [ends.size(), mism])
	check(LmBridges.hs_dip_foot(-1306.5) >= LmBridges.hs_dip_road(-1306.5) + 0.14, "north-east footway stays above the kerb")


func _skips(data: Array) -> void:
	print("mapped outlines replaced by the models")
	var hit: Array = []
	for f in data:
		var t: Dictionary = f["t"]
		if not t.has("building"):
			continue
		var p := _pts(f)
		for q: Vector2 in LmRochester.SKIP:
			if q.distance_to(p[0]) < 1.5 and p[0].x > -1360 and p[0].x < -1270 and p[0].y > 600 and p[0].y < 690:
				hit.append(p[0])
				break
	check(hit.size() == 8, "8 outlines skipped in the dip (5 warehouse, corner, pub, flats): %d" % hit.size())


func _models() -> Array:
	print("models")
	for m in MODELS:
		var ps: PackedScene = load("res://assets/models/%s.glb" % m)
		var tris := 0
		if ps:
			var inst := ps.instantiate()
			for mi in inst.find_children("*", "MeshInstance3D", true, false):
				tris += (mi as MeshInstance3D).mesh.get_faces().size() / 3
			inst.free()
		check(ps != null and tris > 500 and tris < 8000, "%s.glb loads, %d triangles (under 8000)" % [m, tris])
	var nodes: Array = []
	for maker in LmRochester.factories("-2_0"):
		var built = (maker as Callable).call()
		if built is Node and String(built.name) in NAMES:
			nodes.append(built)
		elif built is Node:
			built.free()
	var names: Array = []
	for n in nodes:
		names.append(String(n.name))
	check(nodes.size() == NAMES.size(), "LmRochester.factories(\"-2_0\") places all six: %s" % ", ".join(names))
	var unmatched := 0
	for n in nodes:
		for mi in (n as Node).find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			for s in m3.mesh.get_surface_count():
				if m3.get_surface_override_material(s) == null:
					unmatched += 1
	check(unmatched == 0, "every surface gets a game material (%d without)" % unmatched)
	return nodes


func _faces(n: Node, xf: Transform3D, out: PackedVector3Array) -> void:
	var x := xf
	if n is Node3D:
		x = xf * (n as Node3D).transform
	if n is MeshInstance3D:
		for v in (n as MeshInstance3D).mesh.get_faces():
			out.append(x * v)
	for c in n.get_children():
		_faces(c, x, out)


func _clearance(nodes: Array) -> void:
	print("carriageways kept clear")
	for n in nodes:
		var v := PackedVector3Array()
		_faces(n, Transform3D.IDENTITY, v)
		var worst := INF
		var where := ""
		var low_over := INF
		for i in range(0, v.size(), 3):
			var c := (v[i] + v[i + 1] + v[i + 2]) / 3.0
			# the High Street and Nags Head Lane are mapped at their real widths; St Margaret's Banks is mapped as
			# a 6.5 m road only 5 to 8 m from the High Street's centre line (really a narrow lane on the bank),
			# so it is not held to this
			var r := _nearest(Vector2(c.x, c.z), ["High Street", "Nags Head Lane"])
			var inside: bool = r[0] < float(r[1]) - 0.05
			if inside:
				var above: float = c.y - float(r[2])
				low_over = minf(low_over, above)
				if above < 4.7 and float(r[0]) < worst:
					worst = r[0]
					where = "%s at (%.1f, %.1f), %.2f m over it" % [r[3], c.x, c.z, above]
		if String(n.name) == "High Street railway bridge":
			check(low_over >= 4.7, "bridge: lowest steel over a carriageway %.2f m above the road (15'6\" = 4.72 m)" % low_over)
		check(worst == INF, "%s: nothing lower than 4.7 m inside a carriageway%s" % [n.name, "" if worst == INF else " (" + where + ")"])
	for c: Vector3 in LmRochester.HS_BRIDGE_COLS:
		var r := _nearest(Vector2(c.x, c.y), ["High Street"])
		check(float(r[0]) >= HS_HALF + 0.2 and String(r[3]) == "High Street", "bridge column at (%.1f, %.1f) stands %.2f m from the High Street centre line (kerb at %.2f)" % [c.x, c.y, r[0], HS_HALF])


## The brick wedge: faces of the generated tile standing in the High Street lanes at the bottom of the dip.
func _wedge(data: Array) -> void:
	print("tile builder: walls, verges and pavements in the High Street lanes at the dip")
	var src := FileAccess.get_file_as_string("res://scripts/tile_builder.gd")
	var landed := src.contains("LmBridges.road_fix") and src.contains("_lane_below") and src.contains("sw == \"left\"")
	var res: Dictionary = TileBuilder.build(data, "-2_0")
	var hs: Array = []
	var segs: PackedFloat32Array = res.segs
	for i in range(0, segs.size(), TileBuilder.SEG):
		var road: Array = res.roads[int(segs[i + 4])]
		if road[0] == "High Street" and segs[i] < -1290 and segs[i] > -1350 and segs[i + 1] > 600 and segs[i + 1] < 650:
			hs.append([Vector2(segs[i], segs[i + 1]), Vector2(segs[i + 2], segs[i + 3]), segs[i + 5], segs[i + 6]])
	var n := 0
	var parts: Array = [res["conc"][0], res["earth"][0]]
	for l in res.layers:
		parts.append(l[0])
	for v: PackedVector3Array in parts:
		for i in range(0, v.size() - 2, 3):
			var m := (v[i] + v[i + 1] + v[i + 2]) / 3.0
			var q := Vector2(m.x, m.z)
			for s in hs:
				var c := Geometry2D.get_closest_point_to_segment(q, s[0], s[1])
				if c.distance_to(q) < HS_HALF - 0.15:
					var t: float = c.distance_to(s[0]) / maxf((s[0] as Vector2).distance_to(s[1]), 0.01)
					if m.y > lerpf(s[2], s[3], t) + 0.4:
						n += 1
						break
	if landed:
		check(n <= 20, "faces standing in the lanes: %d (was 212 before the fix)" % n)
	else:
		print("  INFO tile_builder integration not landed yet (docs/INTEGRATE_OWNER_REQUESTS.md): %d faces stand in the lanes (0 to 16 with it)" % n)
