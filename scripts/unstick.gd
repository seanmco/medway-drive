extends Node
## R on foot: "back onto the path". A player on foot who is wedged (a low subway, between a bank and a wall) is put on
## the nearest pavement or mapped path with room to stand, or, where there is none, on the edge of the nearest road.
## Where that is further than NEAR, he goes back a few steps instead, to the last place he stood on well (player.gd keeps
## them), or to open ground close by; if the key comes again soon near there, that did not help and it is the path after all.
## main.gd calls press() from _unhandled_input when "reset_car" is pressed and nobody is at the wheel.
##
## Where he may be put: open sky above (so not in a building, a subway or a tunnel), solid ground, room for the whole
## body there and one step further along, off every carriageway, out of the water. The nearest such place counts,
## height double, up to REACH metres; REACH_WANTED with the police after him or in a stealth job. Never more than RISE
## up unless something is over his head (then he comes up out of a subway).
## When nothing happens: see refused().

const Layers = preload("res://scripts/layers.gd")
const Controls = preload("res://scripts/controls.gd")
const REACH := 60.0
const REACH_WANTED := 5.0
const NEAR := 8.0
const AGAIN := 60.0            # s, and AGAIN_R metres, in which a second press counts as "that did not help"
const AGAIN_R := 20.0
const STEPS := 2.0             # so far back at least
const OPEN := 15.0             # so far open ground is looked for
const RISE := 3.0
const CALM := 8.0              # s since the last shot near him or blow he gave or took
const SHOT_NEAR := 60.0
const FOE_NEAR := 25.0
const OFFICER_NEAR := 8.0
const HEAD := 1.95             # m of free height a place must have

var game: Node = null
var _t := 0.0
var _hot_at := -100.0
var _back_t := -1000.0         # when and where he was last sent back a few steps
var _back_at := Vector3.INF
var _path := Vector3.INF         # and the path he would have been put on
var _shape := CapsuleShape3D.new()


func setup(g: Node) -> void:
	game = g
	_shape.radius = 0.36
	_shape.height = HEAD - 0.4
	if game.weapons != null:
		game.weapons.shot.connect(_on_shot)
	if game.melee != null:
		game.melee.hit.connect(_on_blow)


func _process(dt: float) -> void:
	_t += dt


func _on_shot(shooter: Node, from: Vector3, _to: Vector3) -> void:
	if shooter == game.player or from.distance_to(game.player.global_position) < SHOT_NEAR:
		_hot_at = _t


func _on_blow(attacker: int, target: int, _damage: float, _kind: String) -> void:
	if game.melee.player_id in [attacker, target]:
		_hot_at = _t


## The key. Only a key: the gamepad's button for it is "grab" on foot. A key the player has given to something else on
## foot as well does only that.
func press(e: InputEvent) -> void:
	if not e is InputEventKey:
		return
	for a in Controls.ACTIONS:
		if a[0] != "reset_car" and not a[6] in ["drive", "scene"] and e.is_action(a[0]):
			return
	var why := refused()
	if why == "":
		var p: Vector3 = game.player.global_position
		var at := find()
		var back := []
		var again: bool = _t - _back_t < AGAIN and _back_at.distance_to(p) < AGAIN_R
		if again and not at.is_finite():
			at = _path
		if not again and (not at.is_finite() or at.distance_to(p) > NEAR):
			back = steps_back()
			if back.is_empty():
				back = open_ground(p, minf(OPEN, at.distance_to(p) - STEPS) if at.is_finite() else OPEN)
		if not back.is_empty():
			_back_t = _t
			_back_at = back[0]
			_path = at
			game.player.set_below(back[1])
			game.player.place(back[0], game.player.yaw)
			game._message("Back a few steps.")
		elif at.is_finite():
			game.player.set_below(_below(at, _bands(at, 1.0, "below")))
			game.player.place(at, game.player.yaw)
			game._message("Back on the path.")
		else:
			game._message("No path close by.")
	elif why == "danger":
		game._message("Not now.")


## Why the key does nothing now, or "".
func refused() -> String:
	var g := game
	var p: CharacterBody3D = g.player
	if not g.playing or g.waiting_spawn or g.aerial or g.big_map.visible:
		return "screen"
	if g.car_entry.state != g.car_entry.FOOT or not p.active or not p.control_enabled or p.climbing or p.auto_move != Vector3.ZERO:
		return "busy"
	if g.inventory != null and g.inventory.is_open():
		return "screen"
	for k in ["garage", "shop", "phone", "tuning", "karts"]:
		var m = g.get(k)
		if m != null and m.is_open:
			return "screen"
	if g.interiors != null and g.interiors.is_inside() != "":
		return "inside"
	if (g.director != null and g.director.active) or (g.phone != null and g.phone.busy()):
		return "scene"
	if g.missions != null and (g.missions._in_cutscene() or not (g.missions.sub_now as Dictionary).is_empty()):
		return "scene"
	if not p.grounded and p.get_real_velocity().y < -3.0:
		return "falling"
	if _t - _hot_at < CALM or _held() or _foe_near(p.global_position):
		return "danger"
	return ""


## An officer beside him, or giving himself up.
func _held() -> bool:
	if game.police_armed != null and game.police_armed.surrendering():
		return true
	if game.police != null and game.wanted.level > 0:
		for f in game.police._foot:
			if f.on and (f.node as Node3D).global_position.distance_to(game.player.global_position) < OFFICER_NEAR:
				return true
	return false


func _foe_near(at: Vector3) -> bool:
	var m: Node = game.melee
	var me = m._fighter(m.player_id) if m != null else null
	if me == null:
		return false
	if me.state != "ready":
		return true
	for f in m._f:
		if f != null and int(f.target) == int(m.player_id) and m.hostile(f, me) and not m.is_down(f.id) and (f.body as Node3D).global_position.distance_to(at) < FOE_NEAR:
			return true
	return false


## The last place he walked over that is STEPS away, off the carriageways, with room and a way out: [place, below], or [].
func steps_back() -> Array:
	var pl: CharacterBody3D = game.player
	var p := pl.global_position
	var reach := REACH_WANTED if game.wanted.level > 0 or (game.stealth != null and game.stealth.active) else REACH
	var was: bool = pl.below
	var out := []
	for k in range(pl._safe.size() - 1, -1, -1):
		var at: Vector3 = pl._safe[k][0]
		var d := at.distance_to(p)
		if d < STEPS or d > reach or absf(at.y - p.y) > RISE:
			continue
		var road := false
		for w in game.pedestrians._graphs:
			road = road or (w != null and w.on_carriageway(Vector2(at.x, at.z), 0.2))
		if road:
			continue
		pl.set_below(pl._safe[k][1])
		if pl._room(at) and pl._way_out(at):
			out = [at, pl._safe[k][1]]
			break
	pl.set_below(was)
	return out


## The nearest open ground beside the roads within far, a place with a step to go on and a way out: [place, below], or [].
func open_ground(p: Vector3, far: float) -> Array:
	var pl: CharacterBody3D = game.player
	if game.wanted.level > 0 or (game.stealth != null and game.stealth.active):
		far = minf(far, REACH_WANTED)
	var graphs := []
	for w in game.pedestrians._graphs:
		if w != null:
			graphs.append(w)
	var below := _bands(p, far + 2.0, "below")
	var tubes := _bands(p, far + 2.0, "tubes")
	var was: bool = pl.below
	var out := []
	var r := STEPS
	while r <= far and out.is_empty():
		for k in 16:
			var d := Vector3(cos(TAU * k / 16.0), 0.0, sin(TAU * k / 16.0))
			var q := p + d * r
			# (the ground may lie up to RISE higher or lower there; _stand looks from 1 m over a place to 0.6 m under it)
			for dy: float in [0.0, 1.2, -1.2, 2.4, -2.4]:
				var at := _stand(q + Vector3(0, dy, 0), graphs, below, tubes)
				if not at.is_finite() or absf(at.y - p.y) > RISE:
					continue
				var on := _stand(at + d, graphs, below, tubes)
				if not on.is_finite() or absf(on.y - at.y) > 0.6:
					continue
				var b := _below(at, below)
				pl.set_below(b)
				if pl._room(at) and pl._way_out(at):
					out = [at, b]
				break
			if not out.is_empty():
				break
		r += 1.0
	pl.set_below(was)
	return out


## The nearest place to stand, or Vector3.INF.
func find() -> Vector3:
	var p: Vector3 = game.player.global_position
	var reach := REACH_WANTED if game.wanted.level > 0 or (game.stealth != null and game.stealth.active) else REACH
	var graphs := []
	for w in game.pedestrians._graphs:
		if w != null:
			graphs.append(w)
	var spots := []                   # [score, place, one step further]
	for w in graphs:
		_from_graph(w, p, reach, spots)
	var below := _bands(p, reach, "below")
	var tubes := _bands(p, reach, "tubes")
	var at := _first(spots, p, graphs, below, tubes)
	if at.is_finite():
		return at
	spots.clear()
	_from_road(p, reach, spots)
	return _first(spots, p, graphs, below, tubes)


func _offer(spots: Array, p: Vector3, reach: float, a: Vector3, b: Vector3) -> void:
	if a.distance_to(p) <= reach:
		spots.append([Vector3(a.x - p.x, (a.y - p.y) * 2.0, a.z - p.z).length(), a, b])


## A place every metre along the pavements and paths, crossings left out.
func _from_graph(w: RefCounted, p: Vector3, reach: float, spots: Array) -> void:
	var r := reach + 12.0             # a link is up to about 14 m long: one of its ends is this near
	var cs: float = w.CELL
	for cx in range(floori((p.x - r) / cs), floori((p.x + r) / cs) + 1):
		for cz in range(floori((p.z - r) / cs), floori((p.z + r) / cs) + 1):
			for i in w.grid.get(Vector2i(cx, cz), PackedInt32Array()):
				for k in range(w.adj_start[i], w.adj_start[i + 1]):
					if w.adj_flag[k] & w.F_ROAD:
						continue
					var a: Vector3 = w.pos[i]
					var b: Vector3 = w.pos[w.adj[k]]
					var n := maxi(1, ceili(Vector2(b.x - a.x, b.z - a.z).length()))
					for s in n:
						var u := a.lerp(b, float(s) / n)
						var v := a.lerp(b, float(s + 1) / n)
						u.y = w.foot_y(i, k, float(s) / n)
						v.y = w.foot_y(i, k, float(s + 1) / n)
						_offer(spots, p, reach, u, v)


## No pavement or path: the two edges of the nearest road (not a motorway).
func _from_road(p: Vector3, reach: float, spots: Array) -> void:
	var n: Dictionary = game.nearest_road(Vector2(p.x, p.z), 2, false, p.y)
	if n.is_empty() or str(n.road[2]).begins_with("motorway") or str(n.road[2]).begins_with("trunk"):
		return
	var d := Vector3(n.dir.x, 0.0, n.dir.y)
	for side in [-1.0, 1.0]:
		var e: Vector3 = Vector3(n.point.x, n.h, n.point.y) + Vector3(-d.z, 0.0, d.x) * side * (float(n.road[3]) * 0.5 + 0.8)
		for s in range(-6, 7):
			_offer(spots, p, reach, e + d * s * 2.0, e + d * (s * 2.0 + 1.0))


func _first(spots: Array, p: Vector3, graphs: Array, below: Array, tubes: Array) -> Vector3:
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var covered := _covered(p + Vector3(0, 0.5, 0), Layers.WORLD | Layers.TERRAIN)
	for s in spots:
		var at := _stand(s[1], graphs, below, tubes)
		if not at.is_finite() or (at.y - p.y > RISE and not covered):
			continue
		var on := _stand(s[2], graphs, below, tubes)
		if on.is_finite() and absf(on.y - at.y) < 0.6:
			return at
	return Vector3.INF


## The ground at c if he may be put there, or Vector3.INF.
func _stand(c: Vector3, graphs: Array, below: Array, tubes: Array) -> Vector3:
	var c2 := Vector2(c.x, c.z)
	if game._water_at(c.x, c.z) and c.y < game.water_level + 1.0:
		return Vector3.INF
	for w in graphs:
		if w.on_carriageway(c2, 0.2):
			return Vector3.INF
	for b in tubes:                   # (ax az bx bz half ha hb)
		var q := Geometry2D.get_closest_point_to_segment(c2, Vector2(b[0], b[1]), Vector2(b[2], b[3]))
		if c2.distance_to(q) < b[4] + 1.0 and c.y < maxf(b[5], b[6]) + game.OVER_TUNNEL:
			return Vector3.INF
	var solid := Layers.WORLD if _below(c, below) else Layers.SOLID
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.0, 0), c - Vector3(0, 0.6, 0), solid)
	q.hit_back_faces = true
	var hit := space.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.8:
		return Vector3.INF
	var at: Vector3 = hit.position
	if _covered(at + Vector3(0, 0.5, 0), Layers.WORLD):
		return Vector3.INF
	var s := PhysicsShapeQueryParameters3D.new()
	s.shape = _shape
	s.transform = Transform3D(Basis(), at + Vector3(0, 0.4 + _shape.height * 0.5, 0))
	s.collision_mask = solid | Layers.CARS | Layers.PEOPLE | Layers.TRUNKS
	s.exclude = [game.player.get_rid()]
	return at + Vector3(0, 0.03, 0) if space.intersect_shape(s, 1).is_empty() else Vector3.INF


## Is anything over this point?
func _covered(at: Vector3, mask: int) -> bool:
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3(0, 90, 0), mask)
	q.hit_back_faces = true
	return not game.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## The cuttings ("below", 5 numbers each) or tunnels ("tubes", 7) of the loaded tiles near p, each with its tile's tubes last.
func _bands(p: Vector3, reach: float, what: String) -> Array:
	var out := []
	var p2 := Vector2(p.x, p.z)
	var n := 5 if what == "below" else 7
	for t in game.tiles.values():
		if t.state != "ready" or not t.has(what):
			continue
		var b: PackedFloat32Array = t[what]
		for i in range(0, b.size(), n):
			var c := Geometry2D.get_closest_point_to_segment(p2, Vector2(b[i], b[i + 1]), Vector2(b[i + 2], b[i + 3]))
			if p2.distance_to(c) < b[i + 4] + reach + 2.0:
				out.append(Array(b.slice(i, i + n)) + [t.tubes])
	return out


## Is the ground left out at p, as main.gd _physics_process works it out for him?
func _below(p: Vector3, bands: Array) -> bool:
	if not (p.y < Terrain.height(p.x, p.z) + 4.0 or (p.x > 220 and p.x < 530 and p.z < -1000 and p.z > -1200)):
		return false
	var p2 := Vector2(p.x, p.z)
	for b in bands:
		var u := Vector2(b[0], b[1])
		var v := Vector2(b[2], b[3])
		var c := Geometry2D.get_closest_point_to_segment(p2, u, v)
		if p2.distance_to(c) < b[4] and not game._over_tunnel(b[5], u, v, c, p.y):
			return true
	return false
