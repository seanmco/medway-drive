class_name CanterburyWalkers
## Canterbury Street: the walkers' lines keep clear of the garden walls, fences and railings of the three parts
## (lm_sv_canterbury_street, _mid, _top), which are solid since 2.5.0. Called in main.gd after WalkGraph.build().
## tools/satnav_walls_test.gd names any line that runs through a wall.

## Points of the lines, and where they go instead (x, z, new x, new z).
const MOVES := {
	"1_0": [[1003.57, 645.77, 1007.3, 646.3], [1051.42, 804.34, 1050.88, 804.61], [1046.31, 793.90, 1045.95, 794.08]],
	"1_1": [[1172.96, 1033.84, 1172.69, 1034.01], [1177.44, 1062.27, 1177.50, 1062.22], [1199.93, 1064.13, 1199.66, 1064.67], [1193.47, 1065.73, 1194.08, 1066.39],
		[1263.49, 1180.28, 1263.41, 1180.29], [1265.10, 1191.56, 1264.86, 1191.59], [1254.70, 1193.04, 1255.04, 1194.81], [1249.69, 1204.55, 1251.37, 1203.89],
		[1328.25, 1327.14, 1328.38, 1327.41], [1334.13, 1335.06, 1333.93, 1335.19], [1318.72, 1343.08, 1320.05, 1342.37], [1320.40, 1334.15, 1320.92, 1334.89],
		[1365.20, 1382.50, 1364.11, 1381.47], [1453.20, 1471.77, 1452.93, 1471.95], [1446.84, 1461.92, 1446.57, 1462.09], [1498.33, 1557.68, 1497.98, 1557.20],
		[1498.61, 1556.52, 1498.07, 1555.80], [1514.70, 1604.92, 1515.28, 1604.75], [1538.30, 1644.60, 1538.15, 1644.63], [1528.11, 1664.96, 1527.82, 1665.04]],
}
## Lines across the road through a guard railing: taken out (a real crossing is close by).
const CUTS := {
	"1_0": [Vector2(1025.552, 725.367), Vector2(1025.552, 725.38)],
	"1_1": [Vector2(1499.111, 1557.344)],
}


static func apply(key: String, graph: Object) -> void:
	if graph == null or not MOVES.has(key):
		return
	var cuts: Array[Vector2] = []
	cuts.assign(CUTS[key])
	LmSvBanks.cut(graph, cuts)
	for m: Array in MOVES[key]:
		for i in graph.pos.size():
			var p: Vector3 = graph.pos[i]
			if Vector2(p.x - m[0], p.z - m[1]).length() < 0.03:
				graph.pos[i] = Vector3(m[2], p.y, m[3])
