extends Control
## Heading-up minimap: water, roads by class, the car in the middle.

var game: Node = null
const SCALE := 0.3   # pixels per metre


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.2, 0.23, 0.2, 0.92))
	if game == null or game.car == null:
		return
	var cp: Vector3 = _veh().global_position
	var f: Vector3 = _veh().fwd()
	var ang := atan2(f.x, -f.z)
	draw_set_transform(size * 0.5, -ang, Vector2(SCALE, SCALE))
	var m: Dictionary = game.meta
	draw_texture_rect(game.water_map_tex, Rect2(Vector2(m.x0 - cp.x, m.z0 - cp.z), Vector2(m.w, m.h)), false)
	if game.far_map != null and game.far_map.picture != null and game.air != null and game.air.airborne():
		# from the air, where no tile is loaded with its roads: the simple map's picture
		var ar: Rect2 = game.far_map.area
		draw_texture_rect(game.far_map.picture, Rect2(ar.position - Vector2(cp.x, cp.z), ar.size), false, Color(0.8, 0.8, 0.8))
		draw_texture_rect(game.water_map_tex, Rect2(Vector2(m.x0 - cp.x, m.z0 - cp.z), Vector2(m.w, m.h)), false)
	var R := size.length() * 0.5 / SCALE + 40.0
	var big := PackedVector2Array()
	var main := PackedVector2Array()
	var minor := PackedVector2Array()
	var track := PackedVector2Array()
	for t in game.tiles.values():
		if t.state != "ready":
			continue
		var segs: PackedFloat32Array = t.segs
		var roads: Array = t.roads
		for si in segs.size() / TileBuilder.SEG:
			var ax := segs[si * TileBuilder.SEG] - cp.x
			var az := segs[si * TileBuilder.SEG + 1] - cp.z
			if absf(ax) > R or absf(az) > R:
				continue
			var a := Vector2(ax, az)
			var b := Vector2(segs[si * TileBuilder.SEG + 2] - cp.x, segs[si * TileBuilder.SEG + 3] - cp.z)
			var ty: String = roads[int(segs[si * TileBuilder.SEG + 4])][2]
			if ty.begins_with("motorway") or ty.begins_with("trunk"):
				big.append(a); big.append(b)
			elif ty.begins_with("primary") or ty.begins_with("secondary"):
				main.append(a); main.append(b)
			elif ty == "track" or ty == "service" or ty == "pedestrian":
				track.append(a); track.append(b)
			else:
				minor.append(a); minor.append(b)
	if not track.is_empty():
		draw_multiline(track, Color(0.62, 0.62, 0.6), 4.0)
	if not minor.is_empty():
		draw_multiline(minor, Color(0.93, 0.93, 0.93), 8.0)
	if not main.is_empty():
		draw_multiline(main, Color(0.98, 0.82, 0.35), 12.0)
	if not big.is_empty():
		draw_multiline(big, Color(0.35, 0.62, 0.95), 16.0)
	var rp: PackedVector2Array = game.route_pts
	if rp.size() > 1:
		var local := PackedVector2Array()
		var c2 := Vector2(cp.x, cp.z)
		for q in rp.slice(0, mini(rp.size(), 300)):
			local.append(q - c2)
		draw_polyline(local, Color(0.2, 0.55, 1.0, 0.95), 14.0)
	if game.dest != null:
		var dq: Vector2 = game.dest - Vector2(cp.x, cp.z)
		draw_circle(dq, 22.0, Color(0.9, 0.15, 0.15))
	if game.traffic:
		for tc in game.traffic.cars:
			var q: Vector3 = tc.position - cp
			if absf(q.x) < R and absf(q.z) < R:
				draw_circle(Vector2(q.x, q.z), 9.0, Color(0.15, 0.15, 0.17))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var c := size * 0.5
	var arrow := PackedVector2Array([c + Vector2(0, -11), c + Vector2(8, 9), c + Vector2(0, 4), c + Vector2(-8, 9)])
	draw_colored_polygon(arrow, Color(0.95, 0.2, 0.2))
	draw_polyline(arrow + PackedVector2Array([arrow[0]]), Color.WHITE, 2.0)
	var npos := c + Vector2(0, -1).rotated(-ang) * (size.x * 0.5 - 16.0)
	draw_circle(npos, 11.0, Color(0, 0, 0, 0.6))
	draw_string(get_theme_default_font(), npos + Vector2(-6, 6), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE, false, 3.0)


## The car, or the boat the player is driving (main.map_vehicle(), 2.0.0).
func _veh() -> Node3D:
	return game.map_vehicle() if game.has_method("map_vehicle") else game.car
