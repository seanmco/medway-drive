extends SceneTree
## Roads under the grass: for every ordinary (not bridge, not tunnel) car road in the given tiles, compare
## the road surface with the terrain at the road's two edges every 5 m. The road is drawn level across its
## width at the centre-line height, so where the ground rises to one side the grass stands above the tarmac.
##   godot --headless --script tools/road_check.gd -- [tile keys...]     (default: a spread of town tiles)
## Prints, per tile and in total, how many edge samples are buried by more than 5 cm and by more than 15 cm,
## and the worst places.

const WIDTH := {"motorway": 15.0, "trunk": 14.0, "primary": 11.0, "secondary": 10.0, "tertiary": 8.5,
	"unclassified": 6.5, "residential": 6.5, "living_street": 5.5, "service": 4.0}


func _init() -> void:
	Terrain.setup()
	var keys := Array(OS.get_cmdline_user_args())
	if keys.is_empty():
		keys = ["-2_0", "-2_-1", "-1_0", "-1_1", "0_0", "0_1", "1_0", "1_1", "2_0", "-3_-1", "5_2", "2_-4"]
	var total := 0
	var bad5 := 0
	var bad15 := 0
	var worst: Array = []
	for key in keys:
		var path := "res://data/tiles/t_%s.json" % key
		if not FileAccess.file_exists(path):
			print("ROADCHECK %s: no such tile" % key)
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		var n := 0
		var b5 := 0
		var b15 := 0
		for f in data:
			var t: Dictionary = f.get("t", {})
			var hw: String = t.get("highway", "")
			if not WIDTH.has(hw) or t.get("bridge", "no") != "no" or t.get("tunnel", "no") != "no" or t.get("area", "") == "yes":
				continue
			var es: Array = f.get("e", [])
			var raw: Array = f["p"]
			var half: float = WIDTH[hw] * 0.5
			for i in range(0, raw.size() - 3, 2):
				var a := Vector2(float(raw[i]) * 0.1, float(raw[i + 1]) * 0.1)
				var b := Vector2(float(raw[i + 2]) * 0.1, float(raw[i + 3]) * 0.1)
				var L := a.distance_to(b)
				if L < 1.0:
					continue
				var ha := Terrain.height(a.x, a.y)
				var hb := Terrain.height(b.x, b.y)
				if es.size() * 2 == raw.size():
					# surveyed heights: only stretches at ground level count; cuttings and embankments are built separately
					var ea := float(es[i / 2]) * 0.1
					var eb := float(es[i / 2 + 1]) * 0.1
					if absf(ea - ha) > 0.3 or absf(eb - hb) > 0.3:
						continue
					ha = ea
					hb = eb
				var nrm := Vector2(-(b.y - a.y), b.x - a.x) / L
				var steps := maxi(1, int(L / 5.0))
				for s in steps + 1:
					var u := float(s) / steps
					var c := a.lerp(b, u)
					var road := lerpf(ha, hb, u) + 0.03
					for side in [-1.0, 0.0, 1.0]:
						var q: Vector2 = c + nrm * side * (half - 0.3)
						var over: float = Terrain.height(q.x, q.y) - road
						n += 1
						if over > 0.05:
							b5 += 1
						if over > 0.15:
							b15 += 1
							worst.append([over, q, t.get("name", hw), key])
		print("ROADCHECK %s: %d samples, %.1f%% under grass by over 5 cm, %.1f%% by over 15 cm" % [key, n, 100.0 * b5 / maxi(n, 1), 100.0 * b15 / maxi(n, 1)])
		total += n
		bad5 += b5
		bad15 += b15
	worst.sort_custom(func(x, y): return x[0] > y[0])
	print("ROADCHECK total: %d samples, %.1f%% over 5 cm, %.1f%% over 15 cm" % [total, 100.0 * bad5 / maxi(total, 1), 100.0 * bad15 / maxi(total, 1)])
	for k in mini(12, worst.size()):
		var w: Array = worst[k]
		print("ROADCHECK worst: %.2f m at (%.0f, %.0f) on %s, tile %s" % [w[0], (w[1] as Vector2).x, (w[1] as Vector2).y, w[2], w[3]])
	quit(0)
