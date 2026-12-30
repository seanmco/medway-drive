class_name LmSvBanks2
## The east half of the old High Street between Rochester and Chatham, from the church centre at x -1154 to the bend at
## x -572: both sides, rebuilt from street pictures (looked at only) and the Environment Agency LIDAR heights. The models
## are made by tools/blender/sv_banks2.py on the mapped outlines, in groups; each has a plain far version. Lettering is
## real text here, so the models carry no pictures. Shops have invented names or trade words.
##
## Joining (each is one line): SKIP goes with the lists of LandmarkSets.skipped, factories(key) with
## LandmarkSets.factories, lamp_heads(key) onto the tile's "heads" in main.gd's _job() (optional), and
## LmChatham's "_anchorage()" line comes out: this file builds that slab on its true outline.

## First points of the mapped outlines these models replace.
const SKIP: Array[Vector2] = [
	Vector2(-1147.3, 681.8),
	Vector2(-1140.8, 704),
	Vector2(-1132.2, 706.4),
	Vector2(-1128.2, 707.5),
	Vector2(-1123.3, 708.8),
	Vector2(-1119, 709.9),
	Vector2(-1108.5, 703.9),
	Vector2(-1083.7, 719.1),
	Vector2(-1072.7, 712),
	Vector2(-1069.9, 723.7),
	Vector2(-1066.2, 724.4),
	Vector2(-1061.7, 725.3),
	Vector2(-1055.3, 724.8),
	Vector2(-1041.2, 730.7),
	Vector2(-1029.6, 735.4),
	Vector2(-1009.8, 724.8),
	Vector2(-990.6, 738.7),
	Vector2(-963.6, 745.2),
	Vector2(-951.2, 748.2),
	Vector2(-939.6, 749.4),
	Vector2(-895, 747.7),
	Vector2(-895, 744.5),
	Vector2(-894.9, 741),
	Vector2(-894.9, 737.7),
	Vector2(-894.8, 731.3),
	Vector2(-888.3, 751),
	Vector2(-888.3, 747.7),
	Vector2(-888.3, 744.6),
	Vector2(-888.3, 741.2),
	Vector2(-888.3, 737.8),
	Vector2(-888.3, 731.3),
	Vector2(-881.9, 731.3),
	Vector2(-833.7, 747.4),
	Vector2(-787.7, 740.2),
	Vector2(-780.7, 738.5),
	Vector2(-769.7, 736),
	Vector2(-754.1, 656.3),
	Vector2(-727, 672.7),
	Vector2(-700.9, 715.3),
	Vector2(-696.9, 713.8),
	Vector2(-697.1, 701),
	Vector2(-673.8, 704.8),
	Vector2(-666.7, 703.2),
	Vector2(-661.3, 701.4),
	Vector2(-622.8, 676.9),
	Vector2(-615.8, 694.1),
	Vector2(-610.5, 693.5),
	Vector2(-604.8, 692.7),
	Vector2(-592.7, 690.7),
	Vector2(-583.1, 690.7),
	Vector2(-569.5, 693.1),
	Vector2(-1154.3, 719.6),
	Vector2(-1143.5, 749.3),
	Vector2(-1107.2, 731.2),
	Vector2(-1094.7, 752.1),
	Vector2(-1077.4, 736.6),
	Vector2(-1072.4, 737.6),
	Vector2(-1070.4, 755.1),
	Vector2(-1063.7, 749.4),
	Vector2(-1055.6, 740.9),
	Vector2(-1050, 741.8),
	Vector2(-1046.3, 756.7),
	Vector2(-1042.9, 753.5),
	Vector2(-997.9, 771.2),
	Vector2(-979.2, 755.6),
	Vector2(-972.7, 756.3),
	Vector2(-967.9, 756.9),
	Vector2(-944.6, 782.4),
	Vector2(-911.9, 775.1),
	Vector2(-880.6, 764.1),
	Vector2(-874.7, 763.9),
	Vector2(-871.2, 763.6),
	Vector2(-866.8, 763.3),
	Vector2(-859, 762.9),
	Vector2(-854.5, 762.5),
	Vector2(-839.5, 760.7),
	Vector2(-833.5, 759.9),
	Vector2(-827.9, 759.2),
	Vector2(-822, 758.4),
	Vector2(-816.2, 757.7),
	Vector2(-809.7, 755.9),
	Vector2(-804.1, 766.4),
	Vector2(-804.9, 754.7),
	Vector2(-780.4, 748.7),
	Vector2(-773.3, 747),
	Vector2(-756.4, 759.1),
	Vector2(-749.8, 740.8),
	Vector2(-744.6, 739.4),
	Vector2(-739.5, 738),
	Vector2(-734.4, 736.4),
	Vector2(-728.9, 735),
	Vector2(-723.6, 733.4),
	Vector2(-719, 732.1),
	Vector2(-714.1, 730.5),
	Vector2(-709.7, 729.4),
	Vector2(-705.3, 728.1),
	Vector2(-700.2, 726.6),
	Vector2(-695.3, 725.2),
	Vector2(-690.6, 723.8),
	Vector2(-685.3, 722.3),
	Vector2(-680.6, 720.9),
	Vector2(-662, 737.9),
	Vector2(-661.8, 715.5),
	Vector2(-656.5, 714.1),
	Vector2(-633.3, 736.7),
	Vector2(-628.1, 733.3),
	Vector2(-634.3, 709),
	Vector2(-613.6, 730),
	Vector2(-611.1, 704.2),
	Vector2(-597.5, 727.1),
]

const NEAR_M := 150.0      # beyond this the far version stands in
const FAR_M := 1300.0
## Along the middle of the road in tile -1_0.
const GLOW: Array[Vector2] = [Vector2(-996, 745.2), Vector2(-975, 748), Vector2(-953.5, 750.6), Vector2(-936, 752.5), Vector2(-920, 754.2), Vector2(-901, 755.2), Vector2(-883, 756),
	Vector2(-863, 755.4), Vector2(-843.4, 754.6), Vector2(-823, 751.6), Vector2(-802.7, 748.5), Vector2(-780, 743), Vector2(-758.8, 737.9), Vector2(-737, 731.6),
	Vector2(-715.8, 725.3), Vector2(-697, 720), Vector2(-679.3, 714.7), Vector2(-657, 709), Vector2(-636.1, 703.9)]




static func factories(key: String) -> Array:
	var out: Array = []
	for id: String in DATA:
		if (DATA[id].origin.x < -1000.0) == (key == "-2_0") and key in ["-2_0", "-1_0"]:
			out.append(_group.bind(id))
	if key == "-1_0":
		out.append(_collision.bind(false))
	elif key == "-2_0":
		out.append(_collision.bind(true))
	return out


## Lantern heads for DayNight's pooled night lights (the shape of tile_builder's heads): add them to the tile's own list.
static func lamp_heads(key: String) -> Array:
	var out: Array = []
	for id: String in DATA:
		for l: Array in DATA[id].lamps:
			if (l[0] < -1000.0) == (key == "-2_0") and key in ["-2_0", "-1_0"]:
				out.append([Vector3(l[0], l[1], l[2]), Vector2(-l[4], l[3]), 0.2, 0.2])
	if key == "-1_0":      # the columns here are so tall that the pool's lights end over the road: light only, as LmRochD.JUNCTIONS
		for q: Vector2 in GLOW:
			out.append([Vector3(q.x, Terrain.height(q.x, q.y) + 5.4, q.y), Vector2(1, 0), 0.0, 0.0])
	return out


static func _group(id: String) -> Node3D:
	var d: Dictionary = DATA[id]
	var root := LmRochA.pair("s2_" + id, "SvBanks2_" + id, d.origin, NEAR_M, FAR_M)
	for s: Array in d.signs:
		root.add_child(LmRochC._lettering(s))
	return root


## Everything solid, from one plain mesh, in pieces small enough for the physics server; each tile takes its own side of x -1000.
static func _collision(west: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "SvBanks2_solid"
	var ps: PackedScene = load("res://assets/models/s2_solid.glb")
	if ps == null:
		return root
	var inst := ps.instantiate()
	var faces := PackedVector3Array()
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		var all := mi.mesh.get_faces()
		for i in range(0, all.size(), 3):
			if ((all[i].x + all[i + 1].x + all[i + 2].x) / 3.0 - 900.0 < -1000.0) == west:
				for j in 3:
					faces.append(all[i + j] + Vector3(-900.0, 0.0, 720.0))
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


# Written by tools/blender/sv_banks2.py (sv_banks2.json): group origins, lettering and lanterns ([x, y, z, facing x, facing z]).
const DATA := {
	"n1": {"origin": Vector2(-1127.0, 690.0), "signs": [
		["RIVERSIDE", -1113.085, 11.36, 711.642, -0.2701, 0.9628, 0.2, "#e6dccb", 1.3],
		["KITCHEN", -1113.085, 10.96, 711.642, -0.2701, 0.9628, 0.2, "#e6dccb", 1.3],
	], "lamps": []},
	"n2": {"origin": Vector2(-1062.0, 715.0), "signs": [
		["THE NORTH FORELAND", -1085.947, 11.31, 718.606, -0.2485, 0.9686, 0.2, "#c9b98a", 2.1],
		["THE NORTH FORELAND", -1088.362, 11.43, 718.931, -0.9686, -0.2485, 0.13, "#d8b45a", 0.65],
		["THE NORTH FORELAND", -1088.275, 11.43, 718.954, 0.9686, 0.2485, 0.13, "#d8b45a", 0.65],
		["LANTERN KITCHEN", -1081.514, 9.82, 720.605, -0.5547, 0.8321, 0.3, "#b89a52", 4.62],
		["FOOT CARE", -1072.429, 9.4, 723.282, -0.2149, 0.9766, 0.3, "#2a3a80", 4.3],
		["BEAUTY ROOM", -1068.075, 9.43, 724.183, -0.1859, 0.9826, 0.3, "#7a2030", 3.14],
		["OLD STREET STUDIO", -1063.976, 9.43, 724.982, -0.1961, 0.9806, 0.3, "#d8c890", 3.84],
		["HAIR LOUNGE", -1058.726, 9.5, 726.032, -0.1961, 0.9806, 0.3, "#4a5a50", 5.16],
		["OLD HIGH STREET ARTS", -1050.325, 9.44, 725.883, -0.1867, 0.9824, 0.42, "#5a665f", 8.65],
		["PIER HOUSE STUDIO", -1036.952, 9.67, 731.785, -0.2175, 0.9761, 0.3, "#d8b45a", 7.43],
	], "lamps": [[-1083.79, 10.02, 719.46, -0.555, 0.832], [-1079.19, 10.02, 722.52, -0.555, 0.832]]},
	"n3": {"origin": Vector2(-990.0, 735.0), "signs": [
		["THE SHIP INN", -1025.241, 12.61, 733.828, -0.2169, 0.9762, 0.46, "#3d4a5c", 5.16],
		["THE SHIP INN", -1024.463, 9.54, 734.134, -0.2169, 0.9762, 0.34, "#d8b45a", 3.44],
		["CHATHAM HOUSE", -1007.501, 9.837, 736.126, -0.2005, 0.9797, 0.2, "#4a4236", 2],
		["BICYCLES & REPAIRS", -980.273, 9.115, 740.583, -0.1667, 0.986, 0.4, "#b02a24", 17.95],
		["RIVERSIDE OFFICES", -959.898, 10.01, 745.825, -0.1309, 0.9914, 0.3, "#4b5a52", 6.35],
		["CENTRAL WHARF", -946.409, 10.26, 746.415, -0.1042, 0.9946, 0.26, "#f7f3e4", 3.2],
	], "lamps": [[-1028.64, 10.51, 733.76, -0.217, 0.976], [-1025.39, 11.46, 734.48, -0.217, 0.976], [-1016.25, 10.56, 736.38, -0.211, 0.977]]},
	"n4": {"origin": Vector2(-910.0, 745.0), "signs": [
		["FLOWERS", -935.902, 10.17, 747.403, -0.1193, 0.9929, 0.3, "#4d5c4c", 5.8],
		["BAKERY", -928.998, 10.17, 748.178, -0.1039, 0.9946, 0.3, "#c0653a", 5.94],
		["RECRUITMENT", -921.83, 10.17, 748.904, -0.098, 0.9952, 0.3, "#8a90a8", 6.24],
		["ACCOUNTS", -914.824, 10.17, 749.532, -0.0795, 0.9968, 0.3, "#efe8dc", 5.65],
		["WHARF CLINIC", -908.323, 10.17, 750.007, -0.0659, 0.9978, 0.3, "#d8b45a", 5.35],
	], "lamps": []},
	"n5": {"origin": Vector2(-815.0, 740.0), "signs": [
		["PRINCE OF ORANGE", -829.439, 11.265, 747.33, 0.0587, 0.9983, 0.46, "#827a66", 7.49],
		["ACCOUNTANTS", -784.168, 9.98, 739.481, 0.236, 0.9718, 0.3, "#2a3a6a", 6.09],
		["DANCE STUDIO", -775.17, 10.38, 737.382, 0.2216, 0.9751, 0.32, "#d9d5c8", 9.6],
		["SUPPER CLUB", -766.026, 10.74, 735.456, 0.2311, 0.9729, 0.5, "#f0e6d0", 4.93],
	], "lamps": []},
	"n6": {"origin": Vector2(-737.0, 672.0), "signs": [], "lamps": []},
	"n7": {"origin": Vector2(-670.0, 700.0), "signs": [
		["FUNERAL DIRECTORS", -698.853, 10.09, 714.676, 0.3511, 0.9363, 0.3, "#f0eef6", 3.57],
		["LETTINGS", -694.904, 10.222, 713.227, 0.3379, 0.9412, 0.3, "#cfcfd4", 3.46],
		["CHARTERED SURVEYORS", -687.825, 10.445, 710.755, 0.3344, 0.9424, 0.3, "#a8455a", 5.92],
		["LOANS & SAVINGS", -670.22, 10.615, 704.132, 0.2198, 0.9755, 0.3, "#d8c08a", 6.16],
		["SPORTS & COUNTRY", -664.572, 10.495, 702.744, 0.3162, 0.9487, 0.3, "#e9e7df", 2.85],
		["RIVERSIDE LEARNING", -649.362, 10.295, 698.264, 0.2208, 0.9753, 0.26, "#e8dfc6", 4],
	], "lamps": []},
	"n8": {"origin": Vector2(-598.0, 685.0), "signs": [
		["CAFE BAR", -613.135, 10.92, 693.934, 0.1125, 0.9937, 0.3, "#e8d9a8", 4.48],
		["TEA ROOMS", -607.631, 11.01, 693.234, 0.139, 0.9903, 0.3, "#3a2f58", 4.85],
		["DENTAL CARE", -598.698, 11.52, 692.016, 0.1631, 0.9866, 0.5, "#7f9a4a", 6.13],
		["RIVER ROOMS", -587.9, 11.384, 690.835, 0, 1, 0.3, "#9a8f78", 8.15],
		["HAIR & BEAUTY", -580.53, 11.415, 690.935, -0.0388, 0.9992, 0.3, "#d84a6a", 4.33],
		["CRAFT WORKSHOP", -575.38, 11.415, 691.135, -0.0388, 0.9992, 0.3, "#f0f2f6", 4.33],
		["NAIL STUDIO", -566.534, 11.365, 693.452, -0.0729, 0.9973, 0.42, "#2f4a9a", 5.03],
		["HIGH STREET", -566.529, 13.475, 693.377, -0.0729, 0.9973, 0.18, "#23262b", 1.8],
		["CHARITY SHOP", -560.585, 11.29, 693.902, -0.0779, 0.997, 0.45, "#c03a30", 5.03],
	], "lamps": []},
	"s1": {"origin": Vector2(-1120.0, 728.0), "signs": [
		["CHURCH CENTRE", -1149.415, 10.52, 718.53, 0.2196, -0.9756, 0.42, "#9a9a96", 5.02],
		["PIZZA KITCHEN", -1137.953, 10.22, 723.41, -0.3923, -0.9198, 0.36, "#f4ece2", 3.95],
		["ASIAN GROCER", -1102.826, 9.63, 731.867, 0.1809, -0.9835, 0.42, "#24404c", 7.5],
		["OFF LICENCE", -1084.346, 9.49, 735.103, 0.1909, -0.9816, 0.3, "#f2f4f4", 3.18],
		["OFF LICENCE", -1087.946, 9.49, 734.403, 0.1909, -0.9816, 0.3, "#f2f4f4", 2.92],
	], "lamps": []},
	"s2": {"origin": Vector2(-1065.0, 742.0), "signs": [
		["CRAFT BAR", -1079.924, 9.4, 735.968, 0.1924, -0.9813, 0.3, "#e8ece8", 4.37],
		["SPICE ROOM", -1074.874, 9.441, 736.968, 0.1961, -0.9806, 0.3, "#cfcfcc", 4.28],
		["PIZZERIA", -1069.725, 9.465, 737.967, 0.1854, -0.9827, 0.3, "#e6e6e2", 4.54],
		["PARTY EVENTS", -1064.373, 9.5, 739.018, 0.1996, -0.9799, 0.3, "#5a2438", 4.64],
		["DENTAL PRACTICE", -1058.624, 9.565, 740.168, 0.193, -0.9812, 0.3, "#5b8a6a", 5.24],
		["GRILL HOUSE", -1052.779, 9.61, 741.217, 0.1587, -0.9873, 0.3, "#f3ead8", 4.77],
		["CURRY GARDEN", -1046.779, 9.7, 742.167, 0.1544, -0.988, 0.3, "#8a3a30", 5.47],
	], "lamps": []},
	"s3": {"origin": Vector2(-1000.0, 755.0), "signs": [
		["DENTAL PRACTICE", -1000.149, 10.46, 754.324, -0.8773, -0.48, 0.24, "#33383c", 2.4],
		["TAVERN", -975.936, 10.025, 755.816, 0.1071, -0.9943, 0.3, "#d5d3cb", 5.52],
	], "lamps": []},
	"s4": {"origin": Vector2(-930.0, 762.0), "signs": [
		["ART ROOM", -944.259, 10.24, 759.277, 0.1034, -0.9946, 0.3, "#6f8b9a", 4.69],
		["GALLERY", -950.464, 10.24, 758.632, 0.1034, -0.9946, 0.3, "#6f8b9a", 5.83],
		["CORNER STORE", -959.637, 9.19, 757.683, 0.1017, -0.9948, 0.2, "#f2d9a0", 1.6],
		["CANTINA HOUSE", -932.605, 10.39, 760.524, 0.1073, -0.9942, 0.3, "#f0ead2", 8.54],
	], "lamps": []},
	"s5": {"origin": Vector2(-860.0, 763.0), "signs": [
		["LILAC KITCHEN", -883.95, 9.912, 763.965, 0, -1, 0.3, "#7d2f7a", 5.66],
		["ISLAND KITCHEN", -877.655, 10.155, 763.865, -0.0339, -0.9994, 0.3, "#24452a", 4.97],
		["FLOWER BAR", -872.962, 10.115, 763.615, -0.0854, -0.9963, 0.3, "#3a2a22", 2.92],
		["HAIR FASHIONS", -869.009, 10.108, 763.315, -0.068, -0.9977, 0.3, "#f0f2ea", 3.69],
		["PRINT SHOP", -856.762, 10.015, 762.566, -0.0885, -0.9961, 0.3, "#2f5f7a", 3.78],
		["ADVICE CENTRE", -841.99, 9.265, 760.878, -0.1252, -0.9921, 0.3, "#f0eee6", 4.18],
		["GLASS & GLAZING", -852.111, 9.265, 762.109, -0.1062, -0.9943, 0.3, "#f0eee6", 4.05],
		["NIGHT ROOM", -836.518, 9.945, 760.166, -0.1322, -0.9912, 0.3, "#e6dfe8", 5.1],
		["HOT FOOD", -831.188, 9.945, 759.475, -0.124, -0.9923, 0.3, "#e4c46a", 3.93],
	], "lamps": []},
	"s6": {"origin": Vector2(-790.0, 755.0), "signs": [
		["SECURITY SERVICES", -819.116, 9.956, 757.916, -0.1198, -0.9928, 0.3, "#f0e4e4", 4.92],
		["NOODLE HOUSE", -812.986, 10.12, 756.67, -0.2669, -0.9637, 0.4, "#d8a83a", 5.7],
		["FOOD & WINE", -807.333, 10, 755.169, -0.2425, -0.9701, 0.45, "#f2f4f6", 4.15],
		["1859", -796.073, 19.05, 753.284, 0.6852, -0.7284, 0.24, "#4a4238", 0.7],
		["CONVENIENCE STORE", -782.864, 10.095, 749.126, -0.2233, -0.9748, 0.3, "#7a2a22", 4.19],
		["BLUE ANCHOR CAFE", -778.372, 10.23, 748.076, -0.2329, -0.9725, 0.3, "#f0ecdc", 3.54],
		["PUZZLE ROOMS", -765.434, 10.42, 745.017, -0.2233, -0.9747, 0.4, "#c0483a", 6.34],
		["GIFT ROOM", -771.21, 10.22, 746.361, -0.2326, -0.9726, 0.3, "#55585a", 3.65],
	], "lamps": []},
	"s7": {"origin": Vector2(-728.0, 738.0), "signs": [
		["DRESSMAKER", -752.738, 10.71, 741.52, -0.2813, -0.9596, 0.3, "#2b4a6a", 5.09],
		["SEASIDE GRILL", -747.235, 9.78, 739.97, -0.26, -0.9656, 0.3, "#26282a", 4.53],
		["SUPPER ROOM", -742.086, 9.78, 738.57, -0.2647, -0.9643, 0.3, "#c9a24a", 4.45],
		["CURTAINS & FABRICS", -731.683, 9.89, 735.569, -0.2467, -0.9691, 0.3, "#d8d6cf", 4.78],
		["DRESS AGENCY", -726.289, 9.92, 734.071, -0.289, -0.9573, 0.3, "#e6e6ea", 4.66],
		["NOTARY & WILLS", -721.337, 9.93, 732.62, -0.272, -0.9623, 0.3, "#4a5a6a", 4.01],
		["ESTATE AGENTS", -716.592, 10.14, 731.172, -0.3104, -0.9506, 0.3, "#c9cdd0", 4.33],
		["CURRY LOUNGE", -711.933, 9.855, 729.819, -0.2425, -0.9701, 0.4, "#2a4a9a", 3.8],
		["TAPAS BAR", -707.538, 9.92, 728.621, -0.2833, -0.959, 0.3, "#c9a24a", 3.84],
		["MUSIC BAR", -702.788, 10.08, 727.22, -0.2822, -0.9594, 0.36, "#d0522e", 4.47],
	], "lamps": []},
	"s8": {"origin": Vector2(-672.0, 722.0), "signs": [
		["BOOKS", -697.787, 10.23, 725.77, -0.2747, -0.9615, 0.3, "#e8e4d4", 4.28],
		["COFFEE ROOMS", -692.989, 10.37, 724.371, -0.2855, -0.9584, 0.3, "#c9a24a", 4.11],
		["POST & PACKING", -687.987, 10.29, 722.92, -0.2723, -0.9622, 0.3, "#f0f2f6", 4.63],
		["BARBER", -682.989, 10.385, 721.471, -0.2855, -0.9584, 0.42, "#f0eee8", 4.11],
		["SOLICITORS", -677.987, 10.42, 720.02, -0.2723, -0.9622, 0.3, "#6a5a3a", 4.63],
		["CHARCOAL KITCHEN", -670.74, 10.395, 717.891, -0.2873, -0.9578, 0.36, "#cfccc2", 6],
		["BATHS & TILES", -664.608, 10.86, 716.038, -0.2631, -0.9648, 0.22, "#8a7a58", 3.14],
		["BAKES & CAKES", -659.184, 10.48, 714.669, -0.2554, -0.9668, 0.3, "#cfc9ba", 4.61],
	], "lamps": []},
	"s9": {"origin": Vector2(-610.0, 708.0), "signs": [
		["ANATOLIAN KITCHEN", -651.134, 10.88, 712.569, -0.251, -0.968, 0.4, "#c9a24a", 9.49],
		["SEAFRONT DINER", -642.825, 10.73, 710.617, -0.1863, -0.9825, 0.42, "#d0362e", 4.97],
		["GIFTS & LINENS", -637.128, 10.855, 709.468, -0.2095, -0.9778, 0.3, "#c9b98a", 4.82],
		["DELICATESSEN", -625.927, 11.005, 707.145, -0.2019, -0.9794, 0.42, "#b8322e", 4.81],
		["COMMUNITY HALL", -631.527, 11.03, 708.295, -0.2004, -0.9797, 0.3, "#2a3a80", 4.81],
		["MARKET GROCER", -620.078, 10.995, 705.918, -0.2084, -0.978, 0.5, "#b8322e", 5.26],
		["COFFEE HOUSE", -614.077, 11.17, 704.668, -0.1993, -0.9799, 0.3, "#3a2c26", 5.07],
		["BUFFET ROOMS", -608.584, 11.17, 703.631, -0.1692, -0.9856, 0.5, "#b9bcc0", 4.33],
		["BUFFET ROOMS", -592.856, 11.17, 701.921, 0.0322, -0.9995, 0.5, "#b9bcc0", 4.47],
	], "lamps": []},
	"p1": {"origin": Vector2(-1080.0, 728.0), "signs": [], "lamps": [[-1154.4, 12.43, 703.6, -0.273, 0.962]]},
	"p2": {"origin": Vector2(-900.0, 755.0), "signs": [], "lamps": []},
	"p3": {"origin": Vector2(-680.0, 715.0), "signs": [], "lamps": [[-763.3, 13.85, 742.1, -0.239, -0.971], [-633.19, 14.26, 706.28, -0.236, -0.972]]},
}
