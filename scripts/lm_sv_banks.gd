class_name LmSvBanks
## The west half of the old High Street between Rochester and Chatham, with the raised pavement of St Margaret's
## Banks along its whole length, rebuilt from street pictures (looked at only) and the Environment Agency LIDAR heights.
## The models are made by tools/blender/sv_banks.py on the mapped outlines, in groups; each has a plain far version.
## Lettering is real text here, so the models carry no pictures. Shops have invented names or trade words.
##
## Joining (each is one line): SKIP goes with the lists of LandmarkSets.skipped, factories(key) with
## LandmarkSets.factories; fix_feats(key, data) is already in the map file of tile -2_0 (tools/ground/sv_banks_feats.gd); in main.gd's _job(),
## walk_feats(key, data) before WalkGraph.build(). The old hs_* models listed in REPLACES come out of LmRochester.HS_MODELS.

## Heights along the High Street by the centre line's x (x, height, ...): the road, and the raised pavement.
const LO: Array[float] = [-1500,4.8,-1441.6,5.1,-1420,5.1,-1398,5.15,-1388,5.2,-1358,5.35,-1343,5.4,-1332,5.5,-1320,5.55,-1312,5.6,-1304,5.75,-1297.5,5.95,-1289,5.95,-1278,6.05,-1268,6.05,-1255,6.2,-1244,6.4,-1233,6.5,-1222,6.45,-1211,6.2,-1198,6,-1187,5.95,-1174,6,-1159,6.25,-1146,6.4,-1132,6.6,-1119,6.55,-1105,6.4,-1092,6.3]
const UP: Array[float] = [-1446,5.4,-1441,5.75,-1434,6.2,-1429,6.4,-1418,6.95,-1406,7.25,-1394,7.65,-1383,8,-1370,8.1,-1345,8.1,-1339,7.95,-1329,7.6,-1318,7.3,-1312,7.1,-1308,6.85,-1304,6.6,-1300,6.4,-1293,6.45,-1288,6.7,-1282,7.2,-1277,7.55,-1262,7.65,-1241,7.7,-1236,7.3,-1229,6.95,-1221,6.95,-1213,7.25,-1207,7.5,-1197,7.85,-1186,8.05,-1176,8.05,-1158,8,-1145,7.85,-1130,7.6,-1117,7.3,-1109,6.95,-1104,6.7]
const REPLACES := ["hs_retaining_wall.glb", "hs_warehouse.glb", "hs_instruments.glb", "hs_nags_head.glb", "hs_flats.glb"]
## Nags Head Lane by z.
const NAGS: Array[float] = [643.0, 5.95, 647.0, 6.1, 650.6, 6.35, 654.3, 6.5, 659.2, 6.95, 664.0, 7.7, 671.2, 8.5, 677.3, 9.1, 681.6, 9.5, 685.5, 9.9, 690.0, 10.3, 694.7, 10.7, 699.7, 11.1, 703.5, 11.4]
## Bath Hard Lane by z, from the square beyond the viaduct to the High Street.
const LANE: Array[float] = [601.0, 6.2, 612.0, 6.0, 621.0, 5.5, 630.0, 5.1, 637.0, 5.1, 643.0, 5.2, 648.0, 5.3, 656.0, 5.5, 660.0, 5.85, 664.0, 6.1, 669.5, 6.2]

## First points of the mapped outlines these models replace.
const SKIP: Array[Vector2] = [
	Vector2(-1562.4, 507.8),    # old hall, Star Hill
	Vector2(-1532.9, 503.4),    # house, Star Hill
	Vector2(-1540.5, 492.7),    # 1930s shops, four outlines
	Vector2(-1534.4, 488.8),
	Vector2(-1529.2, 487.8),
	Vector2(-1524.9, 498.4),
	Vector2(-1521.9, 489.7),    # white shops with navy bays
	Vector2(-1506.1, 497.3),    # flats with yellow brick bands
	Vector2(-1452.7, 534.1),    # Victorian shop, two outlines
	Vector2(-1452.7, 542.4),
	Vector2(-1431.2, 554.8),    # white weatherboard house
	Vector2(-1429, 570),    # flats with a carriage opening
	Vector2(-1410.8, 579.6),    # long house behind a hedge
	Vector2(-1398.4, 580.6),    # the grand house
	Vector2(-1388.4, 587.4),    # Little Theatre
	Vector2(-1385.8, 597.2),
	Vector2(-1382.1, 599.7),    # mirrored pair
	Vector2(-1370.1, 602.8),    # terrace, 176 to 173
	Vector2(-1364.2, 606.3),
	Vector2(-1360.4, 609),
	Vector2(-1356.2, 612.1),
	Vector2(-1352.3, 615.9),    # modern infill, two outlines
	Vector2(-1349, 618.2),
	Vector2(-1344.4, 620.7),    # plum brick house with the bow
	Vector2(-1333.3, 629.7),    # terrace, 163 to 165; 164 and 161 share a point
	Vector2(-1338.6, 636.2),
	Vector2(-1334.5, 639.5),
	Vector2(-1325.8, 646.3),
	Vector2(-1316.6, 643),
	Vector2(-1307.5, 671.6),    # The Nags Head
	Vector2(-1291.1, 659),    # small blue shop
	Vector2(-1289.7, 666.9),    # charcoal boards, two outlines
	Vector2(-1279.4, 665.8),
	Vector2(-1281.7, 682.6),    # red pair, two outlines
	Vector2(-1270.2, 671.9),
	Vector2(-1265, 674.8),    # long white weatherboard
	Vector2(-1247.8, 683.9),    # white houses; 194 and 193 share a point
	Vector2(-1238.7, 688.4),    # gable with blue windows
	Vector2(-1199.4, 707.4),    # two outlines share a point
	Vector2(-1192.2, 709.7),    # red pair with stone quoins
	Vector2(-1183.9, 710.2),
	Vector2(-1472.4, 496),    # Victorian public building
	Vector2(-1438.6, 493),    # college range, three looks
	Vector2(-1405.5, 536.9),    # flats over a food shop
	Vector2(-1403.1, 548.7),    # striped gable; 143 and 141 share a point
	Vector2(-1396.3, 554.4),    # modern flats
	Vector2(-1385.9, 561.8),    # flats with a mansard
	Vector2(-1373.1, 576),    # white-lintel row, 188 to 185
	Vector2(-1369.9, 578.6),
	Vector2(-1366.2, 581.5),
	Vector2(-1362.2, 584.8),
	Vector2(-1358.7, 587.7),    # long yellow range
	Vector2(-1339, 602.9),    # dark yellow front, two outlines
	Vector2(-1335.1, 606),
	Vector2(-1282.7, 646.6),    # optical works
	Vector2(-1265.6, 626.1),    # viaduct, two outlines
	Vector2(-1245.8, 658.7),
	Vector2(-1212.3, 603.8),    # flats beyond the arch
	Vector2(-1237.4, 540.4),
	Vector2(-1270.9, 653.8),    # bus shelters
	Vector2(-1214.7, 691.9),
	Vector2(-1214.4, 518.5),    # new homes beyond the square
]

const NEAR_M := 150.0      # beyond this the far version stands in
const FAR_M := 1300.0





static func prof(t: Array[float], x: float) -> float:
	if x <= t[0]:
		return t[1]
	for i in range(2, t.size(), 2):
		if x <= t[i]:
			return lerpf(t[i - 1], t[i + 1], (x - t[i - 2]) / (t[i] - t[i - 2]))
	return t[t.size() - 1]


# ---------------------------------------------------------------------------------------------- the mapped ways

## Corrects the parsed features of tile -2_0: run once on the map file by tools/ground/sv_banks_feats.gd. The map's heights along here were read
## across the slope and dipped to 1.7 m where the LIDAR has a level road at 5.1 to 6.5 m; the raised pavement and its
## steps are models with their own surface, so their ways come out, and the Leech Court and Bath Hard Lane "tunnels"
## are openings through buildings at street level.
static func fix_feats(key: String, data: Variant) -> void:
	if key != "-2_0" or not data is Array:
		return
	_viaduct_ways(data)
	for i in range((data as Array).size() - 1, -1, -1):
		var f = data[i]
		if not f is Dictionary or not f.has("t") or not f.has("p") or not f["t"].has("highway"):
			continue
		var t: Dictionary = f["t"]
		var p: Array = f["p"]
		var nm := str(t.get("name", ""))
		var hw := str(t["highway"])
		var x0 := float(p[0]) * 0.1
		var z0 := float(p[1]) * 0.1
		if hw == "footway" and nm == "High Street" and Vector2(x0, z0).distance_to(Vector2(-1544.0, 495.7)) < 0.6:
			_stop_at(f, -1519.0)      # beyond this the pavement is one of the APRONS
			continue
		var west: bool = nm == "High Street" and t.has("lanes") and x0 > -1521.0 and x0 <= -1500.0 and z0 > 470.0
		if (x0 < -1500.0 and not west) or x0 > -1095.0 or (z0 < 480.0 and not west) or z0 > 740.0:
			continue
		var drop: bool = nm == "St Margaret's Banks" or (hw == "steps" and (Vector2(x0, z0).distance_to(Vector2(-1354.2, 604.4)) < 1.0 or Vector2(x0, z0).distance_to(Vector2(-1177.0, 706.7)) < 1.0))
		drop = drop or (hw == "footway" and nm == "" and (Vector2(x0, z0).distance_to(Vector2(-1184.4, 704.7)) < 1.0 or Vector2(x0, z0).distance_to(Vector2(-1174.6, 700.9)) < 1.0))
		drop = drop or (nm == "High Street" and hw == "footway" and x0 > -1200.0 and x0 < -1170.0)      # river-side pavement: part of the models
		for g: Vector2 in DROP:
			drop = drop or (hw == "footway" and Vector2(x0, z0).distance_to(g) < 0.6)
		if drop:
			(data as Array).remove_at(i)
			continue
		if nm == "" and hw == "footway" and z0 > 688.0 and z0 < 693.0 and x0 > -1232.0 and x0 < -1227.0 and (f.get("e", []) as Array).size() > 1:
			f["e"][0] = prof(UP, x0) * 10.0 - 1.0      # the two paths behind the railway bridge start at the raised pavement's level
		if nm == "Bourne Court" or (nm == "Lyon Court" and z0 < 566.0):       # both pass under buildings at street level, not in a tunnel
			_level_lane(f)
			continue
		if not nm in ["High Street", "Nags Head Lane", "Leech Court", "Bath Hard Lane"]:
			continue
		var e: Array = f.get("e", [])
		if nm == "Leech Court" or nm == "Bath Hard Lane":
			for k: String in ["tunnel", "layer", "_ps", "_pe"]:
				t.erase(k)
		if e.size() * 2 != p.size():
			e.resize(p.size() / 2)
			e.fill(0.0)
			for j in e.size():
				e[j] = Terrain.height(float(p[j * 2]) * 0.1, float(p[j * 2 + 1]) * 0.1) * 10.0
		for j in e.size():
			var q := Vector2(float(p[j * 2]), float(p[j * 2 + 1])) * 0.1
			if nm == "Nags Head Lane":
				if q.y < 704.0 and q.x > -1326.0:      # its lower half only: the lane turns back up the hill, 9 m higher at the same z
					e[j] = prof(NAGS, q.y) * 10.0
			elif nm == "Leech Court":
				e[j] = prof(LO, q.x) * 10.0 if q.y > 633.0 else (57.0 if q.y > 628.0 else Terrain.height(q.x, q.y) * 10.0)      # its first point is the street's
			elif nm == "Bath Hard Lane":
				e[j] = prof(LANE, q.y) * 10.0 if q.y > 601.0 else e[j]
			elif q.x > -1519.0 and q.x < -1100.0:
				e[j] = (prof(LO, q.x + (3.0 if hw == "footway" else 0.0)) + (0.05 if hw == "footway" else 0.0)) * 10.0
		f["e"] = e


## Footways that are part of the models: three short links to the twin steps, whose paving would lie on the carriageway,
## and the pavements of the street's west end (their walkers' lines are in WALKS).
const DROP: Array[Vector2] = [Vector2(-1354.4, 605.1), Vector2(-1351.3, 606.9), Vector2(-1356.8, 602.6),
	Vector2(-1459.2, 508.9), Vector2(-1482.7, 492.3), Vector2(-1468.5, 517.1), Vector2(-1473.0, 513.1), Vector2(-1495.2, 499.9), Vector2(-1494.6, 499.1), Vector2(-1455.0, 511.9)]


## The way's points up to the first one east of x.
static func _stop_at(f: Dictionary, x: float) -> void:
	var p: Array = f["p"]
	for j in p.size() / 2:
		if j > 1 and float(p[j * 2]) * 0.1 > x:
			p.resize(j * 2)
			if (f.get("e", []) as Array).size() > j:
				(f["e"] as Array).resize(j)
			return


## A lane that goes through an archway: no tunnel, on the ground, and its first length stops at the kerb line.
static func _level_lane(f: Dictionary) -> void:
	var t: Dictionary = f["t"]
	for k: String in ["tunnel", "layer", "_ps", "_pe", "covered"]:
		t.erase(k)
	var p: Array = f["p"]
	var e: Array = []
	if absf(float(p[0]) + 13483.0) < 6.0 and absf(float(p[1]) - 5956.0) < 6.0 and p.size() == 6:
		p[2] = -13496
		p[3] = 5973
		p.resize(4)
	for j in p.size() / 2:
		var q := Vector2(float(p[j * 2]), float(p[j * 2 + 1])) * 0.1
		e.append(maxf(Terrain.height(q.x, q.y), 4.2) * 10.0)
	f["e"] = e


## The ways through under the buildings: Bourne Court and Lyon Court [from, to], open for people. Nobody parks in them (LmRochD._park()).
const WAYS: Array[Vector2] = [Vector2(-1348.3, 595.6), Vector2(-1342.4, 587.8), Vector2(-1394.6, 557.0), Vector2(-1388.6, 548.5)]

static func in_way(q: Vector2) -> bool:
	for i in range(0, WAYS.size(), 2):
		if Geometry2D.get_closest_point_to_segment(q, WAYS[i], WAYS[i + 1]).distance_to(q) < 4.5:
			return true
	return false


## The railway west of Bath Hard Lane stands on arches, not on a grass bank: the last 45 m of each track before the mapped
## bridges become part of them.
static func _viaduct_ways(data: Array) -> void:
	var add: Array = []
	for f in data:
		if not f is Dictionary or not f.has("t") or not f.has("p") or not f["t"].has("railway") or f["t"].has("bridge"):
			continue
		var p: Array = f["p"]
		var e: Array = f.get("e", [])
		var n := p.size() / 2
		if n < 3 or e.size() != n:
			continue
		var inside := func(j: int) -> bool: return float(p[j * 2]) > -12850.0 and float(p[j * 2]) < -12480.0 and float(p[j * 2 + 1]) > 5860.0 and float(p[j * 2 + 1]) < 6370.0
		var a := 0
		while a < n and not inside.call(a):
			a += 1
		if a >= n - 1:
			continue
		var b := a
		while b < n - 1 and inside.call(b + 1):
			b += 1
		if b == a:
			continue
		var t: Dictionary = f["t"].duplicate()
		t["bridge"] = "yes"
		t["layer"] = "1"
		add.append({"t": t, "p": p.slice(a * 2, b * 2 + 2), "e": e.slice(a, b + 1)})
		if b < n - 1:
			add.append({"t": f["t"].duplicate(), "p": p.slice(b * 2), "e": e.slice(b)})
		f["p"] = p.slice(0, a * 2 + 2)
		f["e"] = e.slice(0, a + 1)
	for i in range(data.size() - 1, -1, -1):
		if data[i] is Dictionary and data[i].has("t") and data[i]["t"].has("railway") and (data[i].get("p", []) as Array).size() < 4:
			data.remove_at(i)
	data.append_array(add)


## The walkers' lines on the raised pavement, its steps, and the lane through the arch. Added after the tile is built and
## before the walking graph is: they are not drawn.
static func walk_feats(key: String, data: Variant) -> void:
	if key != "-2_0" or not data is Array:
		return
	for l: Array in WALKS:
		var p: Array = []
		var e: Array = []
		for i in range(0, l.size(), 3):
			p.append(roundi(l[i] * 10.0))
			p.append(roundi(l[i + 1] * 10.0))
			e.append(l[i + 2] * 10.0)
		(data as Array).append({"t": {"highway": "footway", "name": "St Margaret's Banks"}, "p": p, "e": e})


## Where the walking graph joins two pavements straight through a retaining wall, a railing or a shopfront of these models.
const CUTS: Array[Vector2] = [Vector2(-1172.98, 706.69), Vector2(-1309.22, 640.66), Vector2(-1529.71, 486.14), Vector2(-1529.98, 486.16),
	Vector2(-1521.95, 486.03), Vector2(-1444.69, 533.45), Vector2(-1236.57, 684.5), Vector2(-1293.54, 652.58), Vector2(-1295.51, 651.19),
	Vector2(-1257.52, 674.06), Vector2(-1193.87, 700.56), Vector2(-1172.91, 706.71), Vector2(-1528.41, 486.03), Vector2(-1357.88, 601.73),
	Vector2(-1297.5, 651.46), Vector2(-1175.9, 705.93), Vector2(-1356.04, 603.21), Vector2(-1351.8, 606.47), Vector2(-1177.94, 705.31)]

## Takes those links out of the graph. After WalkGraph.build().
static func unlink(wg: Object, key: String) -> void:
	if key == "-2_0":
		cut(wg, CUTS)


## Takes out of a walking graph every link that passes one of these points.
static func cut(wg: Object, cuts: Array[Vector2]) -> void:
	var start := PackedInt32Array()
	var adj := PackedInt32Array()
	var flags := PackedByteArray()
	var prof_at := PackedInt32Array()
	var prof_n := PackedInt32Array()
	var kerb0 := PackedFloat32Array()
	var kerb1 := PackedFloat32Array()
	for i in wg.pos.size():
		start.append(adj.size())
		var a := Vector2(wg.pos[i].x, wg.pos[i].z)
		for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
			var b := Vector2(wg.pos[wg.adj[k]].x, wg.pos[wg.adj[k]].z)
			if cuts.any(func(q: Vector2) -> bool: return Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) < 0.04):
				continue
			adj.append(wg.adj[k])
			flags.append(wg.adj_flag[k])
			prof_at.append(wg.adj_prof[k])
			prof_n.append(wg.adj_pn[k])
			kerb0.append(wg.adj_k0[k])
			kerb1.append(wg.adj_k1[k])
	start.append(adj.size())
	wg.adj_start = start
	wg.adj = adj
	wg.adj_flag = flags
	wg.adj_prof = prof_at      # each link's own heights go with it, else walkers step on another link's
	wg.adj_pn = prof_n
	wg.adj_k0 = kerb0          # ... and the places of its kerbs (2.3.0), else they stop for the road at another link's
	wg.adj_k1 = kerb1


# ---------------------------------------------------------------------------------------------- the models

static func factories(key: String) -> Array:
	var out: Array = []
	if key == "-2_0":
		for id: String in DATA:
			out.append(_group.bind(id))
		out.append(_collision)
		out.append(_aprons)
	return out


## Lantern heads for DayNight's pooled night lights (the shape of tile_builder's heads): add them to the tile's own list.
static func lamp_heads(key: String) -> Array:
	var out: Array = []
	if key == "-2_0":
		for id: String in DATA:
			for l: Array in DATA[id].lamps:
				out.append([Vector3(l[0], l[1], l[2]), Vector2(-l[4], l[3]), 0.2, 0.2])
	return out


## The heaviest near models are written in several files, each under 8000 triangles with its shadow (PARTS in sv_banks.py).
const MORE := {"deck3": ["sb_deck3_2", "sb_deck3_3", "sb_deck3_4"], "lintels": ["sb_lintels_2"]}

static func _group(id: String) -> Node3D:
	var d: Dictionary = DATA[id]
	var root: Node3D
	if MORE.has(id):
		var near := LmRochA.blender("sb_%s.glb" % id, "near", d.origin.x, 0.0, d.origin.y, [], 0.0)
		for f: String in MORE[id]:
			near.add_child(LmRochA.blender(f + ".glb", f, d.origin.x, 0.0, d.origin.y, [], 0.0))
		root = Node3D.new()
		root.name = "SvBanks_" + id
		LmRochA._near_far(root, [near, LmRochA.blender("sb_%s_far.glb" % id, "far", d.origin.x, 0.0, d.origin.y, [], 0.0)], NEAR_M, FAR_M)
	else:
		root = LmRochA.pair("sb_" + id, "SvBanks_" + id, d.origin, NEAR_M, FAR_M)
	for s: Array in d.signs:
		root.add_child(LmRochC._lettering(s))
	return root


## Paving laid on the ground from the west end's fronts to the kerb, and round the square beyond the arch.
const APRONS := [
	[-1529.5, 489.8, -1523.0, 491.4, -1509.0, 497.6, -1480.0, 512.6, -1473.6, 514.0, -1471.2, 519.3, -1457.9, 530.4, -1448.8, 536.4, -1446.0, 531.6, -1454.3, 524.9, -1459.8, 521.2, -1466.2, 516.6, -1473.4, 511.0, -1480.2, 506.6, -1488.0, 501.6, -1498.0, 496.0, -1504.0, 492.0, -1510.0, 488.0, -1516.0, 485.4, -1522.6, 485.2, -1530.0, 486.4],
	[-1243.5, 619.0, -1236.0, 604.0, -1222.0, 592.0, -1204.0, 579.0, -1198.0, 585.5, -1210.0, 601.0, -1226.0, 612.5, -1232.0, 623.0],
	[-1262.0, 661.8, -1248.2, 669.3, -1234.6, 675.9, -1232.6, 673.2, -1238.3, 672.0, -1245.8, 658.7, -1250.9, 651.6, -1261.0, 634.2, -1266.6, 638.0, -1268.0, 656.0],
	[-1518.4, 462.4, -1517.3, 471.0, -1513.6, 474.8, -1507.4, 478.3, -1495.1, 485.5, -1490.2, 488.5, -1484.6, 491.0, -1478.0, 493.6, -1472.4, 496.0, -1459.8, 505.2, -1462.6, 509.2, -1469.4, 503.8, -1476.2, 499.4, -1482.4, 495.6, -1490.2, 491.2, -1499.2, 485.8, -1504.4, 481.4, -1511.0, 477.6, -1516.8, 474.2, -1520.4, 468.8, -1521.6, 462.4],
	[-1486.0, 545.8, -1473.3, 554.1, -1469.1, 547.2, -1463.0, 538.3, -1457.8, 530.7, -1471.2, 519.3, -1472.7, 518.0, -1476.0, 524.0, -1480.8, 533.0],
	[-1518.65, 476.07, -1512.08, 479.96, -1505.40, 483.74, -1499.71, 486.94, -1493.99, 489.82, -1484.38, 495.77, -1476.59, 500.31, -1469.97, 504.49, -1465.39, 507.68, -1463.14, 504.75, -1467.74, 501.23, -1474.50, 496.96, -1482.46, 492.06, -1492.18, 486.59, -1497.79, 483.49, -1503.46, 480.30, -1510.09, 476.54, -1516.64, 472.67],
	[-1452.50, 517.40, -1445.24, 522.81, -1439.84, 526.61, -1437.57, 523.38, -1442.97, 519.57, -1450.38, 514.37],
	[-1521.75, 481.33, -1515.12, 485.24, -1508.40, 489.06, -1502.69, 492.26, -1497.21, 495.58, -1487.67, 500.95, -1479.81, 505.49, -1473.44, 509.50, -1465.87, 515.21, -1459.50, 520.26, -1448.75, 527.80, -1451.02, 531.03, -1461.85, 523.44, -1468.28, 518.34, -1475.70, 512.74, -1481.90, 508.84, -1489.54, 504.14, -1499.02, 498.81, -1504.61, 495.71, -1510.34, 492.50, -1517.11, 488.66, -1523.76, 484.73],
	[-1439.60, 526.41, -1428.71, 534.51, -1417.77, 542.53, -1406.83, 551.16, -1395.92, 559.67, -1385.80, 567.79, -1375.69, 575.89, -1365.97, 583.81, -1356.48, 591.70, -1345.86, 600.21, -1336.03, 610.05, -1325.07, 617.86, -1313.66, 625.84, -1301.82, 635.67, -1291.27, 643.57, -1280.88, 650.49, -1272.48, 655.73, -1264.33, 660.39, -1261.28, 655.06, -1269.32, 650.45, -1277.54, 645.33, -1287.71, 638.54, -1298.01, 630.85, -1309.92, 620.96, -1321.52, 612.84, -1332.05, 605.36, -1341.76, 595.63, -1352.60, 586.94, -1362.06, 579.06, -1371.83, 571.11, -1381.96, 562.99, -1392.11, 554.85, -1403.04, 546.33, -1414.04, 537.64, -1425.06, 529.56, -1435.93, 521.47],
	[-1233.55, 676.28, -1225.98, 679.92, -1215.62, 683.96, -1202.80, 688.64, -1192.30, 692.10, -1179.85, 695.79, -1179.24, 693.73, -1191.66, 690.05, -1202.09, 686.61, -1214.86, 681.95, -1225.13, 677.94, -1232.62, 674.34],
	[-1522.0, 484.5, -1515.0, 488.7, -1504.8, 494.4, -1493.0, 500.8, -1483.0, 506.0, -1484.8, 509.6, -1494.8, 504.4, -1507.0, 498.0, -1517.4, 492.4, -1524.0, 488.0],
	[-1452.0, 510.4, -1445.0, 516.0, -1441.0, 519.6, -1443.2, 522.4, -1449.6, 518.4, -1454.8, 514.8],
	[-1469.6, 504.4, -1461.6, 510.4, -1460.8, 510.2, -1457.4, 505.6, -1459.2, 505.4, -1466.0, 500.5],
	[-1455.6, 515.1, -1449.1, 519.7, -1441.0, 520.0, -1445.0, 515.6, -1452.0, 510.0],
	[-1461.5, 526.5, -1455.5, 525.2, -1452.6, 530.5, -1459.5, 540.5, -1464.0, 537.0],
]
## [lift, surface] of each.
const APRON_KIND := [[0.12, "sb_apron4"], [0.07, "sb_apron"], [0.06, "sb_apron2"], [0.12, "sb_apron4"], [0.05, "sb_apron3"], [0.17, "sb_apron4"], [0.2, "sb_apron4"], [0.15, "sb_apron4"], [0.09, "sb_apron4"], [0.09, "sb_apron4"], [0.13, "sb_apron4"], [0.12, "sb_apron4"], [0.2, "sb_apron4"], [0.24, "sb_apron4"], [0.34, "sb_apron3"]]

## The High Street's centre line at its west end (x, z, ...).
const WEST: Array[float] = [-1520.2, 478.7, -1513.6, 482.6, -1506.9, 486.4, -1501.2, 489.6, -1492.2, 494.7, -1484.7, 498.8, -1478.2, 502.9, -1471.7, 507.0,
	-1464.0, 512.8, -1457.7, 517.8, -1447.0, 525.3, -1441.6, 529.1, -1430.7, 537.2, -1419.8, 545.2]


## Height of the paving: just above the ground, and by the west end of the street never below the carriageway's edge,
## where the game's grass verge comes up to meet the road.
static func _lay_y(x: float, z: float, lift: float) -> float:
	var h := maxf(Terrain.height(x, z), LmRochD._ground(x, z)) + lift
	var best := 99.0
	for i in range(0, WEST.size() - 2, 2):
		best = minf(best, Vector2(x, z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(x, z), Vector2(WEST[i], WEST[i + 1]), Vector2(WEST[i + 2], WEST[i + 3]))))
	if best > 8.0:
		return h
	var road := prof(LO, x) + 0.05 + lift * 0.3
	return lerpf(maxf(h, road), h, clampf((best - 5.5) / 2.5, 0.0, 1.0))


static func _lay(k: Variant, pts: Array, lift: float, mat: String) -> void:
	var ring := PackedVector2Array()
	for i in range(0, pts.size(), 2):
		ring.append(Vector2(pts[i], pts[i + 1]))
	var idx := Geometry2D.triangulate_polygon(ring)
	var vs := PackedVector3Array()
	var work: Array = []
	for t in range(0, idx.size(), 3):
		work.append([ring[idx[t]], ring[idx[t + 1]], ring[idx[t + 2]]])
	while not work.is_empty():
		var tri: Array = work.pop_back()
		var far := 0
		for i in 3:
			if (tri[i] as Vector2).distance_to(tri[(i + 1) % 3]) > (tri[far] as Vector2).distance_to(tri[(far + 1) % 3]):
				far = i
		var a: Vector2 = tri[far]
		var b: Vector2 = tri[(far + 1) % 3]
		var c: Vector2 = tri[(far + 2) % 3]
		if a.distance_to(b) > 2.0:
			var m := (a + b) * 0.5
			work.append([a, m, c])
			work.append([m, b, c])
			continue
		var pa := Vector3(a.x, _lay_y(a.x, a.y, lift), a.y)
		var pb := Vector3(b.x, _lay_y(b.x, b.y, lift), b.y)
		var pc := Vector3(c.x, _lay_y(c.x, c.y, lift), c.y)
		vs.append_array([pa, pc, pb] if (pb - pa).cross(pc - pa).y > 0.0 else [pa, pb, pc])
	if vs.is_empty():
		return
	var ns := PackedVector3Array()
	ns.resize(vs.size())
	ns.fill(Vector3.UP)
	var mi := Landmarks.raw_part(vs, ns)
	mi.material_override = LmChatham._m(mat)
	k.root.add_child(mi)


static func _aprons() -> Node3D:
	Landmarks._mats["sb_apron2"] = Landmarks.pbr_like("PavingStones099", 0.5, Color("#6f6a64"))
	Landmarks._mats["sb_apron"] = Landmarks.pbr_like("PavingStones099", 0.5, Color("#a08a6c"))
	Landmarks._mats["sb_apron3"] = Landmarks.pbr_like("Concrete048", 0.3, Color("#46474a"))      # the car park's tarmac
	Landmarks._mats["sb_apron4"] = Landmarks.pbr_like("Concrete048", 0.35, Color("#857d70"))     # tarmac and concrete pavements, warm grey
	var k := Landmarks.Kit.new()
	for i in APRONS.size():
		_lay(k, APRONS[i], APRON_KIND[i][0], APRON_KIND[i][1])
	return Landmarks._batch(k, "SvBanks paving")

## Everything solid, from one plain mesh, in pieces small enough for the physics server.
static func _collision() -> Node3D:
	var root := Node3D.new()
	root.name = "SvBanks_solid"
	var ps: PackedScene = load("res://assets/models/sb_walk.glb")
	if ps == null:
		return root
	var inst := ps.instantiate()
	var faces := PackedVector3Array()
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		for v in mi.mesh.get_faces():
			faces.append(v + Vector3(-1300.0, 0.0, 640.0))
	inst.free()
	var body := StaticBody3D.new()
	var at := 0
	while at < faces.size():
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(faces.slice(at, at + 3000))
		cs.shape = sh
		body.add_child(cs)
		at += 3000
	root.add_child(body)
	return root


## The High Street railway bridge's steel is a weathered khaki, not green: repaints the old model's two greens.
static func weather_bridge(root: Node3D) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var nm: String = src.resource_name if src else ""
			if nm in ["#a3b89c", "#7d9378"]:
				mi.set_surface_override_material(s, LmChatham._m("#8b8364" if nm == "#a3b89c" else "#675f48"))


## Walkers' lines (x, z, height, ...).
const WALKS := [
	[-1446.5, 535.9, 5.71, -1441.1, 539.8, 6.07, -1435.7, 543.9, 6.33, -1430.2, 548.0, 6.59, -1424.9, 551.9, 6.86, -1419.6, 556.1, 7.04, -1414.0, 560.4, 7.18, -1408.6, 564.6, 7.34, -1403.2, 568.9, 7.52, -1398.3, 572.9, 7.68, -1393.2, 577.0, 7.84, -1388.2, 581.0, 8.00, -1383.1, 585.1, 8.04, -1378.1, 589.0, 8.08, -1373.5, 592.8, 8.10, -1368.8, 596.9, 8.10, -1364.0, 600.8, 8.10, -1359.3, 604.8, 8.10, -1356.7, 606.8, 8.10, -1353.7, 608.9, 8.10, -1349.1, 613.6, 8.06, -1343.6, 619.0, 7.92, -1337.5, 623.4, 7.73, -1331.8, 627.5, 7.55, -1326.1, 631.4, 7.39, -1320.9, 635.1, 7.22, -1314.9, 640.2, 6.94, -1309.1, 644.9, 6.60],
	[-1297.5, 652.3, 6.45, -1292.9, 655.6, 6.66, -1286.7, 659.5, 7.14, -1282.3, 662.3, 7.45, -1277.9, 665.0, 7.57, -1271.5, 668.6, 7.61, -1265.2, 672.3, 7.65, -1258.6, 676.0, 7.67, -1253.1, 678.8, 7.68, -1247.6, 681.6, 7.69, -1241.9, 684.3, 7.52],
	[-1236.1, 686.8, 7.15, -1229.9, 688.9, 6.95, -1224.4, 691.1, 6.95, -1219.1, 693.1, 7.11, -1214.1, 696.0, 7.31, -1206.2, 698.6, 7.61, -1200.9, 700.4, 7.79, -1195.5, 702.2, 7.92, -1189.1, 704.1, 8.03, -1182.8, 705.9, 8.05, -1176.6, 707.8, 8.05, -1173.0, 708.7, 8.04, -1167.1, 710.4, 8.02, -1161.2, 712.2, 8.00, -1155.1, 713.9, 7.94, -1148.3, 715.8, 7.87, -1141.4, 717.7, 7.76, -1134.5, 719.7, 7.65, -1127.7, 721.4, 7.51, -1120.9, 723.2, 7.35, -1113.9, 724.9, 7.09, -1107.2, 726.6, 6.77, -1102.3, 727.9, 6.70],
	[-1439.2, 525.8, 5.22, -1433.7, 529.8, 5.22, -1428.3, 533.9, 5.22, -1422.8, 537.9, 5.22, -1417.3, 541.9, 5.22, -1411.9, 546.3, 5.23, -1406.4, 550.6, 5.25, -1400.9, 554.8, 5.26, -1395.4, 559.1, 5.27, -1390.4, 563.1, 5.30, -1385.3, 567.2, 5.32, -1380.3, 571.2, 5.35, -1375.2, 575.3, 5.37, -1370.2, 579.3, 5.40, -1365.5, 583.3, 5.42, -1360.8, 587.2, 5.44, -1356.0, 591.1, 5.47, -1351.3, 595.1, 5.48, -1349.1, 596.8, 5.49, -1345.3, 599.7, 5.50, -1340.3, 604.8, 5.52, -1335.6, 609.5, 5.56, -1330.2, 613.3, 5.61, -1324.7, 617.2, 5.64, -1319.0, 621.1, 5.66, -1313.2, 625.3, 5.70, -1306.9, 630.5, 5.77, -1301.4, 635.1, 5.87, -1295.0, 639.9, 6.07, -1290.8, 643.0, 6.07, -1286.5, 646.0, 6.07, -1280.5, 649.8, 6.13, -1276.2, 652.5, 6.17, -1272.1, 655.1, 6.17, -1265.8, 658.6, 6.17, -1259.5, 662.3, 6.25, -1253.2, 665.9, 6.32, -1248.0, 668.5, 6.41, -1242.6, 671.2, 6.51, -1236.9, 673.9, 6.57, -1231.2, 676.6, 6.62, -1225.6, 679.2, 6.59, -1220.6, 681.3, 6.57, -1215.3, 683.3, 6.45, -1210.2, 685.3, 6.33, -1202.6, 687.9, 6.21, -1197.3, 689.7, 6.13, -1192.1, 691.4, 6.10, -1185.9, 693.3, 6.07, -1179.6, 695.1, 6.09, -1173.5, 697.0, 6.12],
	[-1301.9, 647.3, 6.5, -1297.5, 650.5, 6.45],
	[-1353.9, 607.2, 8.15, -1354.0, 603.9, 8.15, -1356.9, 601.6, 5.4],
	[-1354.0, 603.9, 8.15, -1351.3, 606.3, 5.4],
	[-1182.9, 706.0, 8.0, -1182.2, 703.5, 8.05, -1176.4, 705.1, 6.05],
	[-1459.2, 508.3, 4.95, -1466.6, 503.0, 4.9, -1473.2, 498.5, 4.85, -1479.7, 494.2, 4.8, -1486.8, 490.6, 4.8, -1495.9, 486.4, 4.8, -1502.1, 482.4, 4.8, -1508.2, 478.9, 4.8, -1514.4, 475.3, 4.8],
	[-1473.0, 512.4, 5.0, -1469.9, 515.2, 5.05, -1464.4, 520.6, 5.2, -1460.4, 524.0, 5.3, -1455.9, 527.6, 5.4, -1452.2, 530.5, 5.4, -1447.9, 533.8, 5.5],
]

# Written by tools/blender/sv_banks.py (sv_banks.json): group origins, lettering and lanterns ([x, y, z, facing x, facing z]).
const DATA := {
	"deck1": {"origin": Vector2(-1423.5, 542.5), "signs": [], "lamps": [[-1431.8, 10.3, 544.31, 0, 1]]},
	"deck2": {"origin": Vector2(-1379.5, 577.1), "signs": [], "lamps": [[-1398, 11.5, 570.49, 0, 1], [-1370.11, 11.95, 593.1, 0, 1]]},
	"deck3": {"origin": Vector2(-1330.1, 618.4), "signs": [], "lamps": [[-1339.96, 11.7, 619.2, 0, 1], [-1316.03, 10.95, 636.58, 0, 1]]},
	"deck4": {"origin": Vector2(-1269.8, 661.1), "signs": [], "lamps": [[-1287.46, 10.88, 657.86, 0, 1], [-1265.19, 13.5, 671.16, 0, 1]]},
	"deck5": {"origin": Vector2(-1218.0, 686.6), "signs": [], "lamps": [[-1246.8, 11.54, 680.85, 0, 1], [-1208.09, 11.38, 697.14, 0, 1]]},
	"deck6": {"origin": Vector2(-1145.5, 709.1), "signs": [], "lamps": [[-1171.71, 11.88, 708.28, 0, 1], [-1143.71, 11.65, 716.28, 0, 1], [-1117.57, 11.11, 723.17, 0, 1]]},
	"north": {"origin": Vector2(-1290.0, 640.0), "signs": [], "lamps": []},
	"banks_w": {"origin": Vector2(-1445.0, 555.0), "signs": [
		["FURNISHERS", -1455.115, 8.52, 532.328, 0.5547, -0.8321, 0.26, "#2f3a44", 4.79],
	], "lamps": []},
	"banks_w2": {"origin": Vector2(-1400.0, 590.0), "signs": [
		["LITTLE", -1387.852, 12.612, 585.977, 0.9487, 0.3162, 0.28, "#3a4450", 1.65],
		["THEATRE", -1387.852, 12.112, 585.977, 0.9487, 0.3162, 0.28, "#3a4450", 1.65],
	], "lamps": []},
	"banks_mid": {"origin": Vector2(-1360.0, 612.0), "signs": [], "lamps": []},
	"banks_e": {"origin": Vector2(-1328.0, 640.0), "signs": [
		["TEA & BREAD", -1313.433, 9.359, 644.829, 0.6452, -0.764, 0.26, "#4a4a48", 3.65],
	], "lamps": [[-1333.09, 10.7, 628.9, 0.636, -0.771], [-1315.69, 9.99, 642.12, 0.645, -0.764]]},
	"pub": {"origin": Vector2(-1290.0, 665.0), "signs": [
		["THE NAGS HEAD", -1293.926, 9.405, 656.987, 0.548, -0.8365, 0.3, "#c23a32", 5.96],
		["GROOM & CO", -1289.13, 9.527, 659.785, 0.5215, -0.8533, 0.24, "#eceae2", 3.63],
	], "lamps": []},
	"pair": {"origin": Vector2(-1273.0, 675.0), "signs": [], "lamps": [[-1274.79, 10.91, 668.19, 0.524, -0.852]]},
	"whites": {"origin": Vector2(-1250.0, 688.0), "signs": [
		["THE BANKS GALLERY", -1243.19, 10.219, 686.029, 0.4433, -0.8964, 0.26, "#3a4a66", 8.73],
	], "lamps": [[-1247.75, 11.39, 683.07, 0.473, -0.881], [-1231.57, 11.24, 691.63, 0.481, -0.876]]},
	"bridge_e": {"origin": Vector2(-1195.0, 712.0), "signs": [
		["BIKES & REPAIRS", -1201.823, 10.438, 706.46, 0.3129, -0.9498, 0.26, "#d9d5c8", 4.46],
		["STUDIO TATTOO", -1189.542, 10.82, 709.715, 0.0565, -0.9984, 0.26, "#e2dccb", 4.57],
		["NEWS & WINES", -1182.88, 10.82, 710.466, 0.1483, -0.9889, 0.26, "#efe6d0", 6.96],
	], "lamps": []},
	"starhill": {"origin": Vector2(-1525.0, 505.0), "signs": [
		["OFF LICENCE", -1537.523, 7.82, 490.636, -0.5387, -0.8425, 0.26, "#d9d5c8", 6.23],
		["CAFE", -1531.825, 7.82, 488.167, -0.1888, -0.982, 0.26, "#4a3728", 4.55],
		["PRINT & COPY", -1525.516, 7.82, 488.619, 0.2519, -0.9678, 0.26, "#2a4a8a", 6.49],
		["KEBAB & GRILL", -1542.414, 8.17, 495.427, -0.8412, -0.5408, 0.26, "#eeeade", 5.73],
		["RESTAURANT", -1510.789, 7.82, 493.216, 0.4551, -0.8904, 0.26, "#e6dfc9", 6.06],
		["UPHOLSTERY", -1517.388, 7.82, 489.843, 0.4551, -0.8904, 0.26, "#e6dfc9", 6.06],
	], "lamps": []},
	"north_w": {"origin": Vector2(-1450.0, 505.0), "signs": [
		["CARPETS & FLOORING", -1447.149, 8.866, 514.347, -0.6035, 0.7974, 0.32, "#8f98b0", 9.5],
		["SIXTH FORM", -1437.148, 8.946, 521.867, -0.6035, 0.7974, 0.36, "#6a6d72", 3.38],
		["ANNEXE", -1433.819, 8.946, 524.386, -0.6035, 0.7974, 0.36, "#6a6d72", 3.38],
	], "lamps": []},
	"modern": {"origin": Vector2(-1390.0, 555.0), "signs": [
		["FOOD STORE", -1406.681, 8.16, 546.158, -0.6036, 0.7973, 0.26, "#f0eee6", 7.55],
		["GALLERY", -1402.046, 8.326, 550.417, -0.5855, 0.8107, 0.26, "#dcd8cc", 2.65],
		["STUDIO", -1398.632, 8.326, 552.882, -0.5855, 0.8107, 0.26, "#dcd8cc", 4.18],
	], "lamps": []},
	"lintels": {"origin": Vector2(-1355.0, 588.0), "signs": [], "lamps": []},
	"newflats": {"origin": Vector2(-1318.0, 613.0), "signs": [], "lamps": []},
	"optical": {"origin": Vector2(-1292.0, 628.0), "signs": [
		["PRECISION WORKSHOPS", -1304.515, 12.87, 630.26, -0.5822, 0.8131, 0.4, "#e6e2d6", 7.37],
		["OPTICAL & SCIENTIFIC INSTRUMENTS", -1294.018, 10.07, 638.074, -0.6087, 0.7934, 0.46, "#e6e2d6", 13.02],
		["MANUFACTURERS", -1299.808, 11.5, 633.883, -0.5822, 0.8131, 0.36, "#e6e2d6", 3.7],
		["OF", -1293.844, 11.5, 638.207, -0.6087, 0.7934, 0.36, "#e6e2d6", 1.5],
	], "lamps": []},
	"viaduct": {"origin": Vector2(-1245.0, 648.0), "signs": [
		["11'9\"", -1248.533, 9.9, 655.281, -0.8122, 0.5834, 0.2, "#17181a", 0.42],
		["BANKS JOINERY WORKS", -1240.946, 8.1, 667.532, -0.8711, 0.4912, 0.3, "#eef0f0", 3.5],
	], "lamps": [[-1251.04, 8.72, 652.26, -0.812, 0.583]]},
	"lane": {"origin": Vector2(-1255.0, 658.0), "signs": [
		["BATH HARD LANE", -1260.951, 6.76, 660.022, 0.5433, 0.8396, 0.15, "#17181a", 1.35],
	], "lamps": []},
	"square": {"origin": Vector2(-1218.0, 590.0), "signs": [
		["QUAYSIDE CAFE", -1227.16, 9.1, 592.463, 0.685, 0.7285, 0.35, "#e6e6e2", 6],
	], "lamps": [[-1234.23, 11.27, 610.72, 0, 1], [-1218.06, 11.5, 593.84, 0, 1], [-1193.34, 11.5, 584.76, 0, 1]]},
	"court": {"origin": Vector2(-1203.0, 540.0), "signs": [], "lamps": []},
	"west": {"origin": Vector2(-1480.0, 505.0), "signs": [], "lamps": []},
}
