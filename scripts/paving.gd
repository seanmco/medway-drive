extends RefCounted
## A solid top on pavements and footways, for people only (2.2, "Running on foot feels slidy"). The pavements are drawn
## up to 10 cm above the ground that cars and people stood on, so feet were buried in them. Cars must not feel them, so
## they are on a layer of their own (Layers.PAVING) that only the player's ground rays look for.
## Nothing is made while driving: a tile keeps the drawn triangles by 50 m square, and the squares round the player get
## their collision while on foot, one a physics tick, and lose it again when left behind.
##   main.gd _prebuild():        ... "paving": Paving.squares(res.layers)
##   main.gd _tile_ready():      t.paving = res.pre.get("paving", {})
##   main.gd _physics_process(): Paving.follow(tiles, player.global_position)     (on foot only)

const Layers = preload("res://scripts/layers.gd")
const CELL := 50.0
const LAYERS := [3, 4]         # tile_builder.gd L_PAVE, L_FOOT
const KEEP := 2                # squares this far away (in squares) keep their collision
const OFFS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1),
	Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]

static var _wait := 0
static var _on: Array = []     # [square, paving dictionary, body]


## The pavement and footway triangles of a built tile by square (safe on a worker thread).
static func squares(layers: Array) -> Dictionary:
	var out := {}
	for li: int in LAYERS:
		if li >= layers.size():
			continue
		var v: PackedVector3Array = layers[li][0]
		var last := Vector2i(1 << 30, 0)
		var part := PackedVector3Array()
		for i in range(0, v.size() - 2, 3):
			var a := v[i]
			var b := v[i + 1]
			var c := v[i + 2]
			if (b - a).cross(c - a).length_squared() < 1e-6:
				continue               # a sliver has no normal
			var k := Vector2i(floori((a.x + b.x + c.x) / (3.0 * CELL)), floori((a.z + b.z + c.z) / (3.0 * CELL)))
			if k != last:
				if not part.is_empty():
					_put(out, last, part)
				part = PackedVector3Array()
				last = k
			part.append(a); part.append(b); part.append(c)
		if not part.is_empty():
			_put(out, last, part)
	return out


static func _put(out: Dictionary, k: Vector2i, part: PackedVector3Array) -> void:
	if out.has(k):
		var all: PackedVector3Array = out[k]
		all.append_array(part)
		out[k] = all
	else:
		out[k] = part


## Collision for the squares round `at`, at most one new one a call. Call it every physics tick while on foot.
static func follow(tiles: Dictionary, at: Vector3) -> void:
	_wait -= 1
	if _wait > 0:
		return
	var here := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	for i in range(_on.size() - 1, -1, -1):
		var e: Array = _on[i]
		if not is_instance_valid(e[2]):
			_on.remove_at(i)           # its tile has gone
			continue
		var d: Vector2i = (e[0] as Vector2i) - here
		if maxi(absi(d.x), absi(d.y)) > KEEP:
			(e[2] as Node).queue_free()
			_on.remove_at(i)
	for o in OFFS:
		var k := here + o
		for t: Dictionary in tiles.values():
			var pv = t.get("paving")
			if pv == null or not (pv as Dictionary).has(k) or t.get("state", "") != "ready" or _made(k, pv):
				continue
			_on.append([k, pv, body(pv[k], t.node)])
			return                     # (the next one on the next tick)
	_wait = 12


static func _made(k: Vector2i, pv: Dictionary) -> bool:
	for e: Array in _on:
		if e[0] == k and is_same(e[1], pv):
			return true
	return false


static func body(faces: PackedVector3Array, parent: Node) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.PAVING
	b.collision_mask = Layers.STATIC_MASK
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	b.add_child(cs)
	parent.add_child(b)
	return b
