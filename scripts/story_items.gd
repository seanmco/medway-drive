extends Node
## The things the story is about, drawn: what the player picks up, carries, loads, delivers or is told of. The models
## are one Blender file (assets/models/items/items.glb, tools/blender/items_build.py) with one painted material.
##
## NAMES is the one table from a mission's item name to its model; FLAGS does it for steps that have only a flag (parcels
## and goods taken on by car). A name that is in neither gets a taped box or a holdall and a warning, and
## tools/story_items_test.gd fails. A new item: a row here, and a model if none fits.
##
## What lies where is worked out from the mission's own state ten times a second, never remembered: a thing is on the
## ground while its step is still to come, gone once it is taken, and back after a retry or Continue because the step is.
##   on the ground    put down with a ray, along the slope; several at one place stand side by side and are stacked
##   at a depot       (pickup steps, by car) at the side of the road, or on the wall if it hangs there
##   delivered        put down by the kerb where the car stopped; the last one stays after the job until the player is
##                    LEFT_R away or starts another
##   boot             opens while something is to be loaded, shows all that the mission has put in that car, shuts when the
##                    step is done
##   buried           (prompt "Dig it out") half out of turned earth; the hole stays
## What is carried is scripts/carry_pose.gd's; the boot is scripts/car_boot.gd's.
##
## main.gd makes it after the missions: items = StoryItems.new(); add_child(items); items.setup(self).

const Layers = preload("res://scripts/layers.gd")
const FILE := "res://assets/models/items/items.glb"
const TEX := "res://assets/models/items/items_%s.jpg"
const TICK := 0.1
const SHOW_R := 170.0              # m from the player: nearer than this things are put out
const BOOT_R := 60.0
const LEFT_R := 60.0              # m: a finished job's last delivery is cleared away when the player is this far off

const NAMES := {
	"Holdall": "holdall", "Holdall of notes": "holdall_notes", "Traffic cone": "traffic_cone",
	"Box of trainers": "trainers_box", "Box of drills": "drills_box", "Pallet of drills": "pallet_drills",
	"Pallet of boxes": "pallet_drills", "Cash": "cash", "Cash box": "cash", "Ledger": "ledger", "Crate": "crate",
	"Biscuit tin of fivers": "biscuit_tin", "Bag of old sovereigns": "sovereigns",
	"Wrapped carriage clock": "carriage_clock", "Havisham's box": "havisham_box", "Oilskin packet": "oilskin_packet",
	"Parcel": "parcel", "Goods": "goods", "Lantern": "lantern",
	"Torch": "torch", "Big lamp torch": "lantern_torch", "Batteries": "batteries",
	"Pocket watch": "watch", "Note": "note", "Map": "map_page", "Paper": "debt_paper", "Key": "key",
}
const FLAGS := {"parcels": "Parcel", "cargo": "Goods", "lantern": "Lantern"}
## scripts/interiors.gd KINDS that are things (the rest are fittings of the room).
const KINDS := {"cash": "cash", "money": "holdall_notes", "ledger": "ledger", "pallet": "pallet_drills", "crate": "crate"}
const DEFAULT_HANDS := "parcel"
const DEFAULT_BAG := "holdall"
## Things only seen or told of: mission -> [first step, last step, model, where]. where: "boat:<id>" or "<interior>/<its safe>".
const TOLD := {
	"story_05": [[21, 23, "watch", "boat:mags_launch"]],
	"story_15": [[0, 26, "debt_paper", "havisham/safe"]],
}

## Things that are not on the ground: "<mission>/<item>" -> [x, height over the ground, z, tilt]. The cone is on
## Waghorn's head (scripts/lm_chatham.gd: 5.97 to 6.24 m), not at his feet where Sam stands to lift it off.
const UP_ON := {"story_02/Traffic cone": [-537.5, 6.215, 960.6, 0.08]}

static var _mesh := {}             # name -> Mesh
static var _mat: StandardMaterial3D = null
static var _mat2: StandardMaterial3D = null

var game: Node = null
var missions: Node = null
var pose: Node = null
var _root: Node3D = null
var _out := {}                     # key -> {"node", "at", "model", "settled"}
var _boot: Node3D = null
var _boot_car: Node3D = null
var _boot_n := -1
var _boot_t := 0.0
var _left: Array = []              # delivered things: [node]
var _over := false                 # the job they belong to is done
var _took := {}                    # "<id>:<step>" -> which things of a loot step were last seen in the car
var _in_boot: Array = []           # models drawn in the open boot
var _t := 0.0
var _last_i := -1
var _last_id := ""
var _depot := {}                   # "<id>:<step>" -> Transform3D


# =============================================================================================== models

static func _load() -> void:
	if not _mesh.is_empty():
		return
	var ps := load(FILE) as PackedScene
	if ps == null:
		_mesh["-"] = null
		push_warning("story_items: %s is missing" % FILE)
		return
	var n := ps.instantiate()
	for c in n.find_children("*", "MeshInstance3D", true, false):
		_mesh[String(c.name)] = (c as MeshInstance3D).mesh
	n.free()


static func has_model(m: String) -> bool:
	_load()
	return _mesh.get(m) is Mesh and _mesh.get(m + "_far") is Mesh


static func mesh(m: String) -> Mesh:
	_load()
	return _mesh.get(m)


static func box(m: String) -> AABB:
	var x := mesh(m)
	return x.get_aabb() if x != null else AABB(Vector3(-0.2, 0, -0.15), Vector3(0.4, 0.3, 0.3))


static func material(two_sided := false) -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_texture = load(TEX % "col")
		_mat.normal_enabled = true
		_mat.normal_texture = load(TEX % "nrm")
		var orm: Texture2D = load(TEX % "orm")
		_mat.roughness_texture = orm
		_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		_mat.metallic = 1.0
		_mat.metallic_texture = orm
		_mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		_mat.vertex_color_use_as_albedo = true
		_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mat2 = _mat.duplicate()
		_mat2.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat2 if two_sided else _mat


## Where on the painted sheet a strap's webbing is: metres along it, -1 or 1 across.
static func strap_uv(along: float, side: float) -> Vector2:
	return Vector2(0.5 + 0.125 + 0.12 * sin(along * 3.0), 0.0305 + side * 0.028)


static func known(item: String) -> bool:
	return NAMES.has(item)


static func model_for(item: String, kind := "hands") -> String:
	if NAMES.has(item):
		return NAMES[item]
	return DEFAULT_BAG if kind == "bag" else DEFAULT_HANDS


## A thing ready to stand somewhere: origin on the ground under its middle. held: the form with its handles up.
static func make(m: String, held := false) -> Node3D:
	var n := Node3D.new()
	n.name = "Item"
	var nm := m + "_held" if held and has_model(m + "_held") else m
	var size := box(nm).size
	var big := maxf(size.x, maxf(size.y, size.z))
	var near := clampf(big * 26.0, 6.0, 18.0)
	for far in [false, true]:
		var mi := MeshInstance3D.new()
		mi.name = "Far" if far else "Near"
		mi.mesh = mesh(nm + "_far" if far else nm)
		mi.material_override = material()
		if far:
			mi.visibility_range_begin = near
			mi.visibility_range_end = clampf(big * 200.0, 25.0, 130.0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.visibility_range_end = near
		n.add_child(mi)
	if m == "traffic_cone":
		n.set_meta("taper", 0.183)       # (rad) on its side it rests on its foot and its tip: car_boot.gd
	return n


## An interior's own object (interiors.gd, IA_<kind>) gets the item's model on the spot it stood on.
static func dress(mi: MeshInstance3D, kind: String) -> void:
	if not KINDS.has(kind) or not has_model(KINDS[kind]):
		return
	var low := mi.get_aabb().position.y
	mi.mesh = mesh(KINDS[kind])
	mi.material_override = material()
	mi.position += mi.basis * Vector3(0.0, low, 0.0)


## How a thing is turned in the hands: a cone lies along the arms, a book flat against him.
static func hold_turn(m: String) -> Basis:
	match m:
		"traffic_cone": return Basis(Vector3.BACK, 1.35)
	return Basis()


## Where a hand takes a thing that is not a box: a point of the model the palm lies under, or INF for "at its side".
static func hold_at(m: String, sd: String) -> Vector3:
	if m == "traffic_cone" and sd == "Right":
		return Vector3(0.0, 0.56, 0.0)           # under the thin end
	return Vector3.INF


## Havisham's safe (IA_safe, one solid block): open, it is a casing with a shelf and its door swung back; shut, the
## block again. The ledger or the paper on the shelf can then be seen.
static func safe_door(mi: MeshInstance3D, open: bool) -> void:
	if mi == null or mi.mesh == null:
		return
	if not open:
		if mi.has_meta("shut"):
			mi.mesh = mi.get_meta("shut")
			mi.remove_meta("shut")
		return
	if mi.has_meta("shut"):
		return
	var src := mi.mesh
	var all := src.get_aabb()
	var a := AABB(all.position, all.size - Vector3(0, 0, 0.03))      # without the dial, which is on the front (+z)
	var body := 0
	for s in src.get_surface_count():
		if src.surface_get_array_len(s) > 0 and _surface_box(src, s).get_volume() > _surface_box(src, body).get_volume():
			body = s
	var brass := src.get_surface_count() - 1 if body == 0 else 0
	var out := ArrayMesh.new()
	var w := 0.055
	var st := _pen(src, body)
	var p := a.position
	var e := a.end
	for b: AABB in [AABB(p, Vector3(a.size.x, a.size.y, w)), AABB(p, Vector3(w, a.size.y, a.size.z)), AABB(Vector3(e.x - w, p.y, p.z), Vector3(w, a.size.y, a.size.z)),
			AABB(p, Vector3(a.size.x, w, a.size.z)), AABB(Vector3(p.x, e.y - w, p.z), Vector3(a.size.x, w, a.size.z)), AABB(p + Vector3(w, 0.475, w), Vector3(a.size.x - 2.0 * w, 0.025, a.size.z - 2.0 * w))]:
		_block(st, b, Transform3D())
	var hinge := Transform3D(Basis(Vector3.UP, -1.95), Vector3(p.x + 0.02, p.y, e.z + 0.01))
	_block(st, AABB(Vector3(0, 0.01, -0.06), Vector3(a.size.x - 0.04, a.size.y - 0.02, 0.06)), hinge)
	st.commit(out)
	st = _pen(src, brass)
	_block(st, AABB(Vector3(a.size.x * 0.5 - 0.07, 0.45, 0.0), Vector3(0.14, 0.14, 0.03)), hinge)
	_block(st, AABB(Vector3(a.size.x * 0.5 + 0.2, 0.3, 0.0), Vector3(0.05, 0.3, 0.03)), hinge)
	st.commit(out)
	mi.set_meta("shut", src)
	mi.mesh = out


static func _surface_box(m: Mesh, s: int) -> AABB:
	var v: PackedVector3Array = m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
	var b := AABB(v[0], Vector3.ZERO)
	for q in v: b = b.expand(q)
	return b


## A SurfaceTool with the material and the colour of a surface.
static func _pen(m: Mesh, s: int) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m.surface_get_material(s))
	var c = m.surface_get_arrays(s)[Mesh.ARRAY_COLOR]
	if c is PackedColorArray and not (c as PackedColorArray).is_empty():
		st.set_color(c[0])
	return st


static func _block(st: SurfaceTool, b: AABB, t: Transform3D) -> void:
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = b.size[(ax + 1) % 3] * 0.5
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = b.size[(ax + 2) % 3] * 0.5 * sg
			var c := b.get_center() + n * b.size[ax] * 0.5
			for q: Vector3 in [c - u - v, c + u + v, c + u - v, c - u - v, c - u + v, c + u + v]:
				st.set_normal((t.basis * n).normalized())
				st.set_uv(Vector2(q[(ax + 1) % 3], q[(ax + 2) % 3]))
				st.add_vertex(t * q)


# =============================================================================================== in the game

func setup(g: Node) -> void:
	game = g
	missions = g.get("missions")
	if missions != null and missions.has_signal("mission_passed"):
		missions.mission_passed.connect(_passed)
	_root = Node3D.new()
	_root.name = "StoryItemsOut"
	if g is Node3D:
		g.add_child(_root)
	else:
		add_child(_root)
	var it = g.get("interact")
	if it != null and it.get("player") != null:
		pose = (load("res://scripts/carry_pose.gd") as GDScript).new()
		pose.name = "CarryPose"
		add_child(pose)
		pose.setup(g, it)


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = TICK
	update()


## Everything as the mission stands now (also called by the tests).
func update() -> void:
	if missions == null:
		return
	var on: bool = str(missions.state) == "running" and not (missions.active as Dictionary).is_empty()
	var id := str(missions.active.get("id", "")) if on else ""
	var i := int(missions.step_i) if on else -1
	if id != _last_id or i < _last_i:
		if on or not _over:                    # another mission, a retry, the end of one not done
			_clear_left()
		_depot.clear()
		_took.clear()
	elif on:
		_leave_upto(i, missions.active.steps)
	if _over and not on:
		var here: Vector3 = missions._pos3()
		for n in _left:
			if is_instance_valid(n) and (n as Node3D).global_position.distance_to(here) > LEFT_R:
				n.queue_free()
		_left = _left.filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion())
		_over = not _left.is_empty()
	_last_id = id
	_last_i = i
	var want := wanted() if on else {}
	for k in _out.keys():
		if not want.has(k) or not is_instance_valid(_out[k].node):
			if is_instance_valid(_out[k].node):
				(_out[k].node as Node).queue_free()
			_out.erase(k)
	for k in want:
		if not _out.has(k):
			var n := make(want[k].model)
			(want[k].on if want[k].has("on") else _root).add_child(n)
			_out[k] = {"node": n, "settled": 0}
		_place(_out[k], want[k])
	_boot_step(on)


func _clear_left() -> void:
	for n in _left:
		if is_instance_valid(n):
			n.queue_free()
	_left.clear()
	_over = false


## What was delivered since the last look, up to step i.
func _leave_upto(i: int, steps: Array) -> void:
	for j in range(maxi(_last_i, 0), i):
		var s: Dictionary = steps[j]
		if str(s.type) == "deliver" and FLAGS.has(str(s.get("flag", ""))):
			_leave(s)


## A job ends in the same tick as its last delivery: put that down now, and leave it lying. (missions.gd has already
## emptied `active` here.)
func _passed(id: String, _earned: int) -> void:
	var steps: Array = missions.catalog[id].steps if (missions.catalog as Dictionary).has(id) else []
	if id != _last_id:                       # (begun and done between two looks)
		_clear_left()
		_last_i = 0
	_leave_upto(steps.size(), steps)
	_last_id = ""
	_last_i = -1
	_over = not _left.is_empty()


func shown(key: String) -> Node3D:
	return _out[key].node if _out.has(key) else null


## key -> {"model", "at": Vector3 (y: about where the ground is), "yaw", "stack", "buried", "wall", "on"}: what should be out.
func wanted() -> Dictionary:
	var out := {}
	var steps: Array = missions.active.steps
	var now := int(missions.step_i)
	var here: Vector3 = missions._pos3()
	var spot := {}                            # the same place in several steps: how many still to come
	for j in range(steps.size() - 1, now - 1, -1):
		var s: Dictionary = steps[j]
		match str(s.type):
			"carry":
				var p := _at(s)
				if _far(here, p) or str(s.get("interior", s.get("inside", ""))) != "":
					continue
				if j == now and missions.get("_prompt_used") == true:
					continue                     # in his hands since this very tick
				var sk := "%s@%d,%d" % [s.get("item", ""), roundi(p.x), roundi(p.z)]
				spot[sk] = int(spot.get(sk, -1)) + 1
				out["carry:%d" % j] = {"model": model_for(str(s.get("item", "")), str(s.get("kind", "bag"))), "at": p,
					"yaw": _yaw(s, p), "stack": spot[sk]}
				var hi := "%s/%s" % [missions.active.id, s.get("item", "")]
				if UP_ON.has(hi):
					var q: Array = UP_ON[hi]
					out["carry:%d" % j].merge({"at": Vector3(q[0], Terrain.ground(q[0], q[2]) + float(q[1]), q[2]), "wall": true, "tilt": q[3]}, true)
			"loot":
				var got: Array = []
				if j == now and (missions.sys.st as Dictionary).get("state") is Array:
					got = missions.sys.st.state
				for k in (s.items as Array).size():
					var o: Dictionary = s.items[k]
					var p := _at(o)
					if o.has("object") or _far(here, p):
						continue
					var dig := str(o.get("prompt", s.get("prompt", ""))).to_lower().contains("dig")
					if dig and j != now:
						continue                  # still under the ground
					if dig:
						out["earth:%d:%d" % [j, k]] = {"model": "dug_earth", "at": p, "yaw": _yaw(o, p) + 0.8, "stack": 0}
					if k < got.size() and int(got[k]) != 0:
						continue
					out["loot:%d:%d" % [j, k]] = {"model": model_for(str(o.get("item", "")), str(o.get("kind", "bag"))), "at": p,
						"yaw": _yaw(o, p), "stack": 0, "buried": dig}
			"pickup":
				var p := _at(s)
				if _far(here, p) or not FLAGS.has(str(s.get("flag", ""))):
					continue
				var m: String = NAMES[FLAGS[str(s.flag)]]
				var tag := "%s:%d" % [missions.active.id, j]
				if not _depot.has(tag):
					_depot[tag] = _beside(p, m == "lantern")
				var d: Dictionary = _depot[tag]
				if d.is_empty():
					_depot.erase(tag)            # the street is not there yet
					continue
				for k in clampi(int(s.get("count", 1)), 1, 6):
					out["pick:%d:%d" % [j, k]] = {"model": m, "at": d.at, "yaw": d.yaw, "stack": k, "wall": d.wall}
	for k in out:
		if String(k).begins_with("loot:") or String(k).begins_with("carry:"):
			var alone := true
			for q in out:
				if q != k and (out[q].at as Vector3).distance_squared_to(out[k].at) < 1.7:
					alone = false
			out[k]["alone"] = alone
	for row in TOLD.get(str(missions.active.id), []):
		if now < int(row[0]) or now > int(row[1]):
			continue
		var w := str(row[3])
		if w.begins_with("boat:"):
			var b = missions.sys.boats.get(w.substr(5))
			if b is Node3D and is_instance_valid(b) and (now > int(row[0])):
				out["told:" + str(row[2])] = {"model": row[2], "at": Vector3(-0.38, 0.782, 0.32), "yaw": PI, "on": b, "stack": 0}
		else:
			var ints = game.get("interiors") if game != null else null
			if ints != null and str(ints.is_inside()) == w.get_slice("/", 0) and ints._roots.has(ints.is_inside()):
				var root: Node3D = ints._roots[ints.is_inside()]
				if bool(ints._state[ints.is_inside()].get("safe_open", false)):
					var q := Vector3.INF
					var sf = ints.object_node(w.get_slice("/", 0), w.get_slice("/", 1))
					if sf is MeshInstance3D:                 # on the shelf safe_door() puts in, half a metre up
						var sb: AABB = (sf.get_meta("shut") as Mesh).get_aabb() if sf.has_meta("shut") else (sf as MeshInstance3D).get_aabb()
						q = (sf as Node3D).global_transform * Vector3(sb.get_center().x, sb.position.y + 0.5, sb.get_center().z)
					var bk = ints.object_node(w.get_slice("/", 0), "ledger")     # in a new session the ledger is back: on top of it
					if bk is Node3D and (bk as Node3D).visible:
						q = (bk as Node3D).global_position + Vector3.UP * box("ledger").end.y
					if q.is_finite():
						out["told:" + str(row[2])] = {"model": row[2], "at": root.global_transform.affine_inverse() * q, "yaw": 0.3, "on": root, "stack": 0}
	return out


func _far(a: Vector3, b: Vector3) -> bool:
	return Vector2(a.x - b.x, a.z - b.z).length_squared() > SHOW_R * SHOW_R


func _at(s: Dictionary) -> Vector3:
	var x := float(s.x)
	var z := float(s.z)
	return Vector3(x, float(s.y) if s.has("y") else Terrain.ground(x, z), z)


static func _yaw(s: Dictionary, p: Vector3) -> float:
	return deg_to_rad(float(s.yaw)) if s.has("yaw") else fposmod(p.x * 12.9898 + p.z * 4.1414, 1.0) * 2.4 - 1.2


## Side by side in pairs, the next pair on top.
static func _in_stack(k: int, size: Vector3) -> Vector3:
	return Vector3(float(k % 2) * (size.x + 0.03), float(k / 2) * size.y, 0.012 * float(k % 3))


func _space() -> PhysicsDirectSpaceState3D:
	return _root.get_world_3d().direct_space_state if _root != null and _root.is_inside_tree() and _root.get_world_3d() != null else null


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var sp := _space()
	if sp == null:
		return {}
	var q := PhysicsRayQueryParameters3D.create(a, b, Layers.SOLID)
	var ex: Array[RID] = []
	var car = game.get("car") if game != null else null
	if car is CollisionObject3D:
		ex.append((car as CollisionObject3D).get_rid())
	q.exclude = ex
	return sp.intersect_ray(q)


func _place(rec: Dictionary, w: Dictionary) -> void:
	var n: Node3D = rec.node
	var size := box(w.model).size
	if w.has("on"):
		n.transform = Transform3D(Basis(Vector3.UP, float(w.yaw)), w.at)
		return
	# settled once the ground is there; looked at again now and then, for a street that is drawn later
	rec.settled = int(rec.settled) + 1
	if int(rec.settled) % (5 if int(rec.settled) < 60 else 20) != 1:
		return
	var at: Vector3 = w.at
	var turn := Basis(Vector3.UP, float(w.yaw))
	if w.get("wall", false):
		n.transform = Transform3D(turn * Basis(Vector3.BACK, float(w.get("tilt", 0.0))), at)
		return
	var k := int(w.stack)
	var off := _in_stack(k, size) if k > 0 else Vector3.ZERO
	var p := at + turn * Vector3(off.x, 0.0, off.z)
	var hit := _ray(p + Vector3.UP * 0.75, p + Vector3.DOWN * 3.0)
	if hit.is_empty():
		hit = _ray(p + Vector3.UP * 2.5, p + Vector3.DOWN * 0.5)
	var up := Vector3.UP
	if hit.is_empty():
		rec.settled = 0
	else:
		p.y = (hit.position as Vector3).y
		var r := _rest(p, turn, size, hit.normal)
		if float(r.gap) > 0.012 and w.get("alone", false) and not w.get("buried", false):
			# the edge of a path or a kerb under it: a hand's breadth or two to where it lies flat
			for d: float in [0.2, 0.4, 0.6]:
				for i in 8:
					var q := p + Vector3(sin(TAU * i / 8.0), 0.0, cos(TAU * i / 8.0)) * d
					var h := _ray(q + Vector3.UP * 0.4, q + Vector3.DOWN * 0.3)
					if h.is_empty() or not _ray(p + Vector3.UP * 0.3, (h.position as Vector3) + Vector3.UP * 0.3).is_empty():
						continue
					var x := _rest(h.position, turn, size, h.normal)
					if float(x.gap) + 0.006 < float(r.gap):
						r = x
				if float(r.gap) < 0.012:
					break
		up = r.up
		p = r.at
	p.y += off.y
	var b := Basis(Quaternion(Vector3.UP, up)) * turn
	if w.get("buried", false):
		b = b * Basis(Vector3(1, 0, 0.4).normalized(), 0.28)
		p.y -= size.y * 0.22
	# (grass is drawn up to 1.5 cm under its collision)
	n.transform = Transform3D(b, p - up * minf(0.012, size.y * 0.06))


## How a thing of this size lies at p: on the highest points of the ground under it, tilted the way that leaves the least
## air below. {"at", "up", "gap": m of air on average}.
func _rest(p: Vector3, turn: Basis, size: Vector3, normal: Vector3) -> Dictionary:
	var pts: Array[Vector3] = []             # ground under it, from p
	for i in 5:
		for j in 3:
			var e := p + turn * Vector3((i * 0.25 - 0.5) * 0.92 * size.x, 0.0, (j * 0.5 - 0.5) * 0.92 * size.z)
			var h := _ray(e + Vector3.UP * 0.35, e + Vector3.DOWN * 0.3)
			pts.append((h.position as Vector3) - p if not h.is_empty() else e - p + Vector3.DOWN * 0.3)
	var best := {}
	var ways: Array[Vector3] = [Vector3.UP, normal, (pts[2] - pts[0]).cross(pts[12] - pts[0]).normalized(), (pts[14] - pts[12]).cross(pts[14] - pts[2]).normalized(),
		(pts[7] - pts[6]).cross(pts[9] - pts[6]).normalized()]
	for nn in ways:
		if nn.y < 0.0:
			nn = -nn
		if nn.y < 0.86:
			continue
		var top := -INF
		var sum := 0.0
		for q in pts:
			var over := q.dot(nn) / nn.y         # height over the plane through p
			top = maxf(top, over)
			sum += over
		var gap := top - sum / pts.size()
		if best.is_empty() or gap < float(best.gap) - 0.001:
			# (sinks a third of an uneven bit into grass, never more than 1 cm)
			best = {"at": p + Vector3.UP * (top - minf(gap * 0.35, 0.01)), "up": nn, "gap": gap}
	return best

## A place for goods by a stop on the road: off the carriageway, level with it, nothing in the way. {} while the street
## has not been built. A thing that hangs (the lantern) goes on the nearest wall.
func _beside(p: Vector3, hang := false) -> Dictionary:
	var g := _ray(p + Vector3.UP * 3.0, p + Vector3.DOWN * 4.0)
	if g.is_empty():
		return {}
	var base: Vector3 = g.position
	if hang:
		var best := {}
		var bd := INF
		for k in 24:
			var d := Vector3(sin(TAU * k / 24.0), 0.0, cos(TAU * k / 24.0))
			var h := _ray(base + Vector3.UP * 1.7, base + Vector3.UP * 1.7 + d * 16.0)
			if h.is_empty() or absf((h.normal as Vector3).y) > 0.2:
				continue
			var dist := base.distance_to(h.position)
			if dist < bd:
				bd = dist
				best = h
		if not best.is_empty():
			var nn := Vector3(best.normal.x, 0.0, best.normal.z).normalized()
			return {"at": (best.position as Vector3) + nn * 0.1 - Vector3.UP * 0.32, "yaw": atan2(nn.x, nn.z), "wall": true}
	var found := {}
	var score := INF
	for r: float in [4.0, 5.5, 7.0, 8.5, 10.0]:
		for k in 16:
			var d := Vector3(sin(TAU * k / 16.0), 0.0, cos(TAU * k / 16.0))
			var q := base + d * r
			var h := _ray(q + Vector3.UP * 1.6, q + Vector3.DOWN * 1.2)
			if h.is_empty() or (h.normal as Vector3).y < 0.94 or absf((h.position as Vector3).y - base.y) > 0.5:
				continue
			if not _ray(base + Vector3.UP * 0.8, (h.position as Vector3) + Vector3.UP * 0.8).is_empty():
				continue                         # a wall between
			var road := 4.0
			if game != null and game.has_method("nearest_road"):
				var nr: Dictionary = game.nearest_road(Vector2(q.x, q.z), 1)
				road = float(nr.get("dist", nr.get("d", 4.0))) if not nr.is_empty() else 9.0
			var sc: float = r * 0.35 + maxf(0.0, 4.6 - road) * 3.0
			if sc < score:
				score = sc
				found = {"at": h.position, "yaw": atan2(-d.x, -d.z), "wall": false}
	if found.is_empty():
		found = {"at": base, "yaw": 0.0, "wall": false}
	return found


## A delivery stays where it was put down.
func _leave(s: Dictionary) -> void:
	var p: Vector3 = missions._pos3()
	if _space() == null:
		return
	var d := _beside(p)
	if d.is_empty():
		return
	var n := make(NAMES[FLAGS[str(s.flag)]])
	_root.add_child(n)
	n.global_transform = Transform3D(Basis(Vector3.UP, float(d.yaw)), d.at)
	_left.append(n)


# =============================================================================================== the boot

## The step that loads the car next, if the player is on foot until then: its number, or -1.
func _loading_step() -> int:
	var steps: Array = missions.active.steps
	for j in range(int(missions.step_i), steps.size()):
		var s: Dictionary = steps[j]
		var t := str(s.type)
		if t == "load_vehicle" or t == "loot":
			return j
		if t in ["goto", "drive_to", "pickup", "deliver", "boat_to", "chase"] and str(s.get("vehicle", "any")) != "foot":
			return -1
	return -1


## Models already in the boot for the step j: all that this mission has loaded into the same car so far.
func _loaded(j: int) -> Array:
	var out: Array = []
	var steps: Array = missions.active.steps
	var now := int(missions.step_i)
	for i in range(0, mini(now, j) + 1):
		var x: Dictionary = steps[i]
		var t := str(x.type)
		if (t != "load_vehicle" and t != "loot") or not _same_car(x, steps[j]):
			continue
		if t == "load_vehicle":
			if i < now:
				for n in int(x.get("count", 1)):
					out.append(_flag_model(str(x.flag), i))
			continue
		var tag := "%s:%d" % [missions.active.id, i]
		if i == now and (missions.sys.st as Dictionary).get("state") is Array:
			_took[tag] = range(missions.sys.st.state.size()).filter(func(k): return int(missions.sys.st.state[k]) == 2)
		var which: Array = _took.get(tag, [])
		if i < now and (int(x.get("required", (x.items as Array).size())) == (x.items as Array).size() or not _took.has(tag)):
			which = range(int(x.get("required", (x.items as Array).size())))
		for k in which:
			out.append(model_for(str(x.items[k].get("item", "")), str(x.items[k].get("kind", "bag"))))
	return out


## Two loading steps that mean one boot: both the player's car, or one place; never the seat or the glove box.
func _same_car(a: Dictionary, b: Dictionary) -> bool:
	if a == b:
		return true
	if str(a.get("into", "")) in ["glovebox", "car"] or str(b.get("into", "")) in ["glovebox", "car"]:
		return false
	if a.has("x") and b.has("x"):
		return Vector2(float(a.x), float(a.z)).distance_to(Vector2(float(b.x), float(b.z))) < 15.0
	return str(a.get("at", "")) == "car" and str(b.get("at", "")) == "car"

## What a flag stands for: the last thing taken under that name before step i.
func _flag_model(flag: String, i: int) -> String:
	var steps: Array = missions.active.steps
	for j in range(i, -1, -1):
		var s: Dictionary = steps[j]
		if str(s.get("flag", "")) != flag:
			continue
		if str(s.type) in ["carry", "search_objects"]:
			return model_for(str(s.get("item", "")), str(s.get("kind", "bag")))
		if str(s.type) == "take_object":
			return KINDS.get(str(s.object).get_slice("_", 0), DEFAULT_BAG)
	return DEFAULT_BAG


## The car, van or boat a loading step means: the nearest to its place.
func _vehicle(s: Dictionary) -> Node3D:
	if game == null:
		return null
	var ce = game.get("car_entry")
	var car = game.get("car")
	if str(s.get("at", "")) == "car" or not s.has("x"):
		return car if car is Node3D and (car as Node3D).visible else null
	var p := Vector2(float(s.x), float(s.z))
	var all: Array = [car] if car is Node3D and (car as Node3D).visible else []
	if ce != null:
		all.append_array(ce.shells)
	for b in missions.sys.boats.values():
		all.append(b)
	var best: Node3D = null
	var bd := 12.0
	for v in all:
		if v is Node3D and is_instance_valid(v) and (v as Node3D).is_inside_tree():
			var d := Vector2((v as Node3D).global_position.x, (v as Node3D).global_position.z).distance_to(p)
			if d < bd:
				bd = d
				best = v
	return best


func _boot_step(on: bool) -> void:
	var j := _loading_step() if on else -1
	var s: Dictionary = missions.active.steps[j] if j >= 0 else {}
	var v: Node3D = _vehicle(s) if j >= 0 else null
	if v != null and (missions._in_vehicle() or missions._pos2().distance_to(Vector2(v.global_position.x, v.global_position.z)) > BOOT_R
			or (str(s.get("into", "")) in ["glovebox", "car"] and missions.sys.inside() == "")):
		v = null
	if v is RigidBody3D and (v as RigidBody3D).linear_velocity.length() > 1.0 and not (missions.sys.boats as Dictionary).values().has(v):
		v = null
	if v == null:
		if _boot != null and is_instance_valid(_boot):
			_boot_t += TICK
			# just loaded: leave it open long enough to be seen lying there, and never while driving off
			if _boot_car != null and is_instance_valid(_boot_car) and on and not missions._in_vehicle() and _boot_t < 2.6:
				if _boot_t <= TICK and _boot_j >= 0 and _boot_j < (missions.active.steps as Array).size():
					_fill(_loaded(_boot_j))
				return
			if _boot.has_method("shut"):
				if missions._in_vehicle():
					_boot.close_now()
				else:
					_boot.shut()
			elif not on:
				_boot.queue_free()
		_boot = null
		_boot_car = null
		_boot_n = -1
		return
	_boot_t = 0.0
	if v != _boot_car or _boot == null or not is_instance_valid(_boot):
		if _boot != null and is_instance_valid(_boot):
			if _boot.has_method("shut"): _boot.shut()
			else: _boot.queue_free()
		_boot_car = v
		_boot_n = -1
		if (missions.sys.boats as Dictionary).values().has(v):
			_boot = Node3D.new()                 # on the bottom boards of a boat, before the engine
			_boot.name = "Aboard"
			v.add_child(_boot)
		else:
			_boot = load("res://scripts/car_boot.gd").open_on(v)
	_boot_j = j
	if _boot != null:
		_fill(_loaded(j))

var _boot_j := -1


func _fill(models: Array) -> void:
	if _boot_n < 0:
		_in_boot = []
	var more: Array = models.duplicate()      # what is not drawn yet, whatever order it was loaded in
	var gone := false
	for m in _in_boot:
		if more.has(m): more.erase(m)
		else: gone = true
	if gone:                                  # a retry: begin again
		more = models.duplicate()
		_in_boot = []
		for c in _boot.get_children():
			if c.has_meta("item"):
				_boot.remove_child(c)
				c.queue_free()
		if _boot.has_method("put_all"):
			_boot._things.clear()
			_boot._boxes.clear()
	var ns := []
	var sizes := []
	for m: String in more:
		var n := make(m)
		n.set_meta("item", m)
		if _boot.has_method("put_all"):
			ns.append(n)
			sizes.append(box(m).size)
		else:
			var k := _in_boot.size()
			n.position = Vector3(0.32, -0.12 + 0.29 * float(k / 3), 0.75 - 0.4 * float(k % 3))
			n.rotation.y = PI * 0.5 + 0.08 * float(k)
			_boot.add_child(n)
		_in_boot.append(m)
	if not ns.is_empty():
		_boot.put_all(ns, sizes)
	_boot_n = models.size()

## Where to stand to load it: behind the open boot (tests, pictures).
func boot() -> Node3D:
	return _boot if _boot != null and is_instance_valid(_boot) else null
