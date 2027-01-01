extends SceneTree
## Every thing in the missions has a model, lies where the mission says, is gone when taken and back after a retry; what is
## carried hangs from the hands and stays clear of the body; every car's boot opens and shuts and leaves the car as it was.
##   godot --headless --path . --fixed-fps 60 --script res://tools/story_items_test.gd
## Last line: "TEST story_items PASS (0 failed)".

const Items = preload("res://scripts/story_items.gd")
const CarryPose = preload("res://scripts/carry_pose.gd")
const Boot = preload("res://scripts/car_boot.gd")
const Player = preload("res://scripts/player.gd")
const Interact = preload("res://scripts/interact.gd")
const Interiors = preload("res://scripts/interiors.gd")
const Layers = preload("res://scripts/layers.gd")

class FakeGame extends Node3D:
	var player: CharacterBody3D
	var interact: Node = null
	var car_entry: Node = null
	var missions: Node = null
	var interiors: Node = null
	var car: Node3D = null
	var cam: Camera3D
	var playing := true
	var on_foot := true

## One room of interiors.gd: the study with its safe and the ledger in it.
class FakeRooms extends Node:
	var _roots := {}
	var _state := {"havisham": {"safe_open": true}}
	var things := {}
	func is_inside() -> String:
		return "havisham"
	func object_node(_id: String, o: String) -> Node3D:
		return things.get(o)

var bad := 0
var loads_done := 0
var g: FakeGame
var pl: CharacterBody3D


func check(n: String, ok: bool, d := "") -> void:
	if not ok:
		bad += 1
	print("TEST items_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run.call_deferred()


func _names() -> Dictionary:
	var out := {}
	for fn in DirAccess.get_files_at("res://data/missions"):
		if not fn.ends_with(".json"):
			continue
		var m = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/" + fn))
		for s in m.steps:
			for o in [s] + (s.get("items", []) if s.get("items") is Array else []):
				if o.has("item"):
					out[str(o.item)] = fn
			if str(s.type) in ["pickup", "deliver"]:
				if not Items.FLAGS.has(str(s.get("flag", ""))):
					out["flag " + str(s.get("flag", ""))] = fn
				else:
					out[Items.FLAGS[str(s.flag)]] = fn
	return out


func _tables() -> void:
	var none := []
	var names := _names()
	for n in names:
		if not Items.known(n) or not Items.has_model(Items.NAMES.get(n, "")):
			none.append("%s (%s)" % [n, names[n]])
	check("every_mission_item_has_a_model", none.is_empty() and names.size() >= 14, "%d names; without: %s" % [names.size(), none])
	none = []
	for k in Interiors.KINDS:
		var d: Dictionary = Interiors.KINDS[k]
		if (d.has("bag") or d.has("hands")) and (not Items.KINDS.has(k) or not Items.has_model(Items.KINDS[k]) or not Items.known(str(d.item))):
			none.append(k)
	var js = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	for it in js.items:
		for n in it.get("match", [it.name]):
			if not Items.known(str(n)):
				none.append(n)
		if it.has("equip") and not Items.has_model(str(it.id)):
			none.append(it.id)
	check("rooms_and_shop_have_models", none.is_empty(), str(none))
	none = []
	var tris := 0
	for n in Items.NAMES:
		var m: String = Items.NAMES[n]
		var a := Items.box(m)
		var far := Items.mesh(m + "_far")
		if not Items.has_model(m) or a.size.length() < 0.05 or a.size.length() > 1.2 or far == null or far.get_aabb().size.distance_to(a.size) > 0.08:
			none.append("%s %s %s" % [n, a, far.get_aabb() if far != null else null])
		if not m.contains("torch") and absf(a.position.y) > 0.012:
			none.append(n + " does not stand on its origin")
	for m in Items.TOLD.values():
		for r in m:
			if not Items.has_model(r[2]): none.append(r[2])
	check("sizes", none.is_empty(), str(none))
	check("a_new_name_still_gets_something", Items.model_for("Left-handed screwdriver") == "parcel" and Items.model_for("x", "bag") == "holdall")
	# Havisham's safe: hollow when open, as it was when shut again
	var ps: Node = (load(Interiors.DEFS.havisham.model) as PackedScene).instantiate()
	var safe := ps.find_children("IA_safe", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var was := safe.mesh
	Items.safe_door(safe, true)
	var ray := func(m: Mesh) -> float:                 # from the front, over the shelf: how deep one sees in
		var c := was.get_aabb().get_center() + Vector3(0, 0.15, 2.0)
		var fs := m.get_faces()
		var best := INF
		for i in range(0, fs.size(), 3):
			var x = Geometry3D.ray_intersects_triangle(c, Vector3(0, 0, -1), fs[i], fs[i + 1], fs[i + 2])
			if x != null: best = minf(best, c.z - x.z)
		return best
	var deep: float = ray.call(safe.mesh) - ray.call(was)
	Items.safe_door(safe, false)
	check("safe_opens_and_shuts", deep > 0.5 and safe.mesh == was, "%.2f m" % deep)
	ps.free()
	none = []
	for m in ["note", "map_page", "debt_paper", "watch"]:
		for x in [m, m + "_far"]:
			var a := Items.mesh(x).surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var up := 0.0                                # m2 of it that is seen from above
			for i in range(0, ix.size(), 3):
				up += maxf(0.0, -0.5 * (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]]).y)
			if up < 0.8 * Items.box(m).size.x * Items.box(m).size.z: none.append("%s %.4f" % [x, up])
	check("papers_seen_from_above", none.is_empty(), str(none))
	var mt := Items.material()
	check("painted", mt.albedo_texture != null and mt.normal_texture != null and mt.roughness_texture != null)


func _world() -> void:
	g = FakeGame.new()
	g.name = "Main"
	root.add_child(g)
	g.cam = Camera3D.new()
	g.add_child(g.cam)
	pl = Player.new()
	g.add_child(pl)
	pl.setup(g)
	g.player = pl
	g.interact = Interact.new()
	g.add_child(g.interact)
	g.interact.setup(g)
	g.missions = (load("res://scripts/missions.gd") as GDScript).new()
	g.add_child(g.missions)
	g.missions.setup(g)
	g.missions.set_process(false)


func _floor(x: float, y: float, z: float, tilt := 0.0) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(30, 1, 30)
	cs.shape = bs
	sb.add_child(cs)
	g.add_child(sb)
	sb.global_transform = Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(x, y, z)) * Transform3D(Basis(), Vector3(0, -0.5, 0))


func _run() -> void:
	_tables()
	_world()
	var M: Node = g.missions
	var si: Node = Items.new()
	si.name = "StoryItems"
	g.add_child(si)
	si.setup(g)
	si.set_process(false)
	# mission 1's holdall, on a slope of 1 in 10
	var m: Dictionary = M.catalog["story_01"]
	var c := -1
	for i in m.steps.size():
		if str(m.steps[i].type) == "carry":
			c = i
			break
	var s: Dictionary = m.steps[c]
	var y := Terrain.ground(float(s.x), float(s.z))
	_floor(float(s.x), y, float(s.z), 0.1)
	pl.place(Vector3(float(s.x) + 1.2, y + 0.1, float(s.z)), 0.0)
	pl.set_active(true)
	pl.control_enabled = true
	await frames(20)
	M.active = m
	M.state = "running"
	M.step_i = 1
	for i in 3: si.update()
	var key := "carry:%d" % c
	var n: Node3D = si.shown(key)
	check("bag_waits_before_its_step", n != null)
	if n != null:
		var low := INF
		var high := -INF
		var a := Items.box("holdall")
		for k in 4:
			var p: Vector3 = n.global_transform * (a.position + Vector3(a.size.x * (k & 1), 0, a.size.z * (k >> 1)))
			var h: Dictionary = si._ray(p + Vector3.UP, p + Vector3.DOWN)
			var gap := p.y - (h.position as Vector3).y
			low = minf(low, gap)
			high = maxf(high, gap)
		check("bag_on_the_ground", low > -0.02 and high < 0.02, "corners %.3f .. %.3f m off it" % [low, high])
	var under := {}
	for v in Items.mesh("holdall").surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var d := roundi(v.x * 10.0)
		under[d] = minf(under.get(d, INF), v.y)
	check("bag_flat_underneath", under.values().max() < 0.012, str(under.values().max()))
	# the edge of a paved strip, 8 cm high, under one end of a thing: it moves over and lies flat
	_floor(300.0, 50.0, 300.0)
	_floor(315.05, 50.08, 300.0)
	await frames(3)
	var tn: Node3D = Items.make("holdall")
	g.add_child(tn)
	si._place({"node": tn, "settled": 0}, {"model": "holdall", "at": Vector3(300, 50, 300), "yaw": 0.0, "stack": 0, "alone": true})
	var tr := tn.global_transform
	check("off_the_edge_of_a_path", tr.basis.y.y > 0.999 and tr.origin.distance_to(Vector3(300, 50, 300)) < 0.65
		and (tr.origin.x < 299.76 and absf(tr.origin.y - 50.0) < 0.02 or tr.origin.x > 300.35 and absf(tr.origin.y - 50.08) < 0.02), str(tr.origin))
	tn.free()
	M._enter(c)
	si.update()
	check("prompt", M._prompt_id >= 0 and si.shown(key) != null)
	M._on_prompt(M._prompt_id, M._wait_tok)
	si.update()
	check("gone_when_taken", si.shown(key) == null and g.interact.bag.size() == 1)
	M._complete_goal(M.goal if not M.goal.is_empty() else s)
	si.update()
	check("still_gone", si.shown(key) == null and M.step_i == c + 1)
	await frames(30)
	await _carried(si)
	M.cp = {"step": -1, "flags": {}, "timers": {}, "money": 0, "earned": 0, "pos": Vector2.INF, "rules": {}, "markers": {}, "sys": {}}
	M.fail("test")
	si.update()
	check("nothing_after_a_fail", g.interact.bag.is_empty() and si._out.is_empty())
	M.state = "running"
	M.step_i = 1
	si.update()
	check("back_after_a_retry", si.shown(key) != null)
	M.abort(false)
	si.update()
	check("cleared_away_at_the_end", si._out.is_empty())
	_stack(si, M)
	await _hands()
	await _stairs()
	await _last_delivery(si, M)
	_boots()
	if loads_done < 70:                      # (a script error ends a function without a word)
		check("all_loads_looked_at", false, str(loads_done))
	print("TEST story_items %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	quit(0 if bad == 0 else 1)


## Mission 3: three boxes at one place, one fewer each time.
func _stack(si: Node, M: Node) -> void:
	var m: Dictionary = M.catalog["story_03"]
	var at: Array = []
	for i in m.steps.size():
		if str(m.steps[i].type) == "carry":
			at.append(i)
	var s: Dictionary = m.steps[at[0]]
	pl.global_position = Vector3(float(s.x), Terrain.ground(float(s.x), float(s.z)), float(s.z))
	M.active = m
	M.state = "running"
	var got: Array = []
	for i in at:
		M.step_i = i
		si.update()
		var k := 0
		var spots := {}
		for q in si._out:
			if String(q).begins_with("carry:"):
				k += 1
				spots[(si._out[q].node as Node3D).position.snapped(Vector3.ONE * 0.05)] = true
		got.append(k if spots.size() == k else -1)
	M.step_i = at[-1] + 1
	si.update()
	got.append(si._out.size())
	var hit := 0
	for k in 6:
		for q in k:
			var sz := Items.box("trainers_box").size
			var d := (Items._in_stack(k, sz) - Items._in_stack(q, sz)).abs()
			if d.x < sz.x - 0.001 and d.y < sz.y - 0.001 and d.z < sz.z - 0.001: hit += 1
	check("boxes_not_in_each_other", hit == 0, str(hit))
	# mission 2: the cone is on the statue's head
	M.active = M.catalog["story_02"]
	M.step_i = 1
	pl.global_position = Vector3(-535, Terrain.ground(-535, 965), 965)
	si.update()
	var cone: Array = si._out.values().filter(func(r): return is_instance_valid(r.node) and r.node.global_position.distance_to(Vector3(-537.5, Terrain.ground(-537.5, 960.6) + 6.215, 960.6)) < 0.05)
	check("cone_on_his_head", cone.size() == 1, str(si._out.keys()))
	# mission 15: the paper lies in the safe, on the ledger if that is there, until he has it
	var rooms := FakeRooms.new()
	var house: Node3D = (load(Interiors.DEFS.havisham.model) as PackedScene).instantiate()
	g.add_child(rooms)
	g.add_child(house)
	house.position = Vector3(0, 900, 0)
	rooms._roots["havisham"] = house
	for o in ["safe", "ledger"]:
		rooms.things[o] = house.find_children("IA_" + o, "MeshInstance3D", true, false)[0]
	Items.dress(rooms.things.ledger, "ledger")
	var safe: MeshInstance3D = rooms.things.safe
	var room := safe.global_transform * safe.get_aabb()
	Items.safe_door(safe, true)
	g.interiors = rooms
	M.active = M.catalog["story_15"]
	var use := -1
	for i in M.active.steps.size():
		if str(M.active.steps[i].type) == "use_object": use = i
	M.step_i = use
	var high := []
	for there in [true, false]:
		(rooms.things.ledger as Node3D).visible = there
		si.update()
		var paper: Node3D = si.shown("told:debt_paper")
		high.append(paper.global_position.y - room.position.y if paper != null and room.has_point(paper.global_position + Vector3.UP * 0.01) else -1.0)
	M.step_i = use + 1
	si.update()
	check("paper_in_the_safe", high[0] > high[1] + 0.02 and absf(high[1] - 0.5) < 0.02 and si.shown("told:debt_paper") == null, str(high))
	g.interiors = null
	house.free()
	rooms.free()
	M.active = m
	M.step_i = at[-1] + 1
	check("boxes_run_out", got == [3, 2, 1, 0], str(got))
	check("van_gets_them", si._loaded(at[-1] + 1).size() == 2 and si._loaded(at[-1] + 1)[0] == "trainers_box", str(si._loaded(at[-1] + 1)))
	# mission 14: the box loaded first is still in the van when the rest goes in; the seat and the boat are not the boot
	M.active = M.catalog["story_14"]
	var loot := -1
	for i in M.active.steps.size():
		if str(M.active.steps[i].type) == "loot": loot = i
	M.step_i = loot
	var was = M.sys.st
	M.sys.st = {"state": [0, 2, 0]}
	var a: Array = si._loaded(loot)
	M.sys.st = {"state": [2, 2, 0]}
	var b: Array = si._loaded(loot)
	M.step_i = loot + 1
	M.sys.st = {}
	var c: Array = si._loaded(loot)
	M.sys.st = was
	check("loaded_before_is_still_there", a == ["havisham_box", "biscuit_tin"] and b == ["havisham_box", "sovereigns", "biscuit_tin"] and c == b, str([a, b, c]))
	M.state = "idle"
	M.active = {}
	si.update()


## Nearest any leg or trunk bone comes to a box in the box's own space (m; below 0: inside it).
func _clear(n: Node3D, a: AABB, bones: Array, r: float) -> float:
	var sk: Skeleton3D = pl.figure.skeleton()
	var inv := n.global_transform.affine_inverse()
	var best := INF
	for pair in bones:
		var p := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(pair[0])).origin
		var q := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(pair[1])).origin
		for k in 7:
			var x: Vector3 = inv * p.lerp(q, k / 6.0)
			var out := Vector3(maxf(maxf(a.position.x - x.x, x.x - a.end.x), 0), maxf(maxf(a.position.y - x.y, x.y - a.end.y), 0), maxf(maxf(a.position.z - x.z, x.z - a.end.z), 0))
			best = minf(best, out.length() - r)
	return best


const LEGS := [["LeftUpperLeg", "LeftLowerLeg"], ["LeftLowerLeg", "LeftFoot"], ["RightUpperLeg", "RightLowerLeg"], ["RightLowerLeg", "RightFoot"]]
const TRUNK := [["Hips", "Spine"], ["Spine", "Chest"], ["Chest", "Head"]]


func _moves(what: Node3D, a: AABB, legs: float, trunk: float) -> Array:
	var worst := [INF, INF]
	for mv in [[], ["move_forward"], ["move_forward", "sprint"], ["move_back"]]:
		for k in mv: Input.action_press(k)
		for i in 60:
			await physics_frame
			await process_frame
			worst[0] = minf(worst[0], _clear(what, a, LEGS, legs))
			worst[1] = minf(worst[1], _clear(what, a, TRUNK, trunk))
		for k in mv: Input.action_release(k)
	pl.crouching = true
	for i in 40:
		await process_frame
		worst[1] = minf(worst[1], _clear(what, a, TRUNK, trunk))
	pl.crouching = false
	await frames(30)
	return worst


## The bag on the move: in the hand, off the legs, off the ground.
func _carried(si: Node) -> void:
	var cp: Node = si.pose
	check("one_bag_drawn", cp._bags.size() == 1 and cp._bags[0].visible and not pl.figure._bag.visible)
	if cp._bags.is_empty():
		return
	var bag: Node3D = cp._bags[0]
	var hand: float = bag.global_position.distance_to((pl.figure.attach("hand_r") as Node3D).global_position)
	check("in_the_hand", hand < 0.05, "grip %.3f m from the hand" % hand)
	var a := Items.box("holdall_held")
	a = AABB(a.position, Vector3(a.size.x, a.size.y - 0.13, a.size.z))      # the canvas, without the handles over it
	var w: Array = await _moves(bag, a, 0.06, 0.1)
	check("bag_clear_of_the_body", w[0] > -0.015 and w[1] > 0.0, "legs %.3f, trunk %.3f m" % w)
	pl.figure.play("block")
	await frames(20)
	check("on_the_back_in_a_fight", (bag.get_node("Back") as Node3D).visible and cp._strap != null and cp._strap.visible)
	w = [_clear(bag, Items.box("holdall"), TRUNK, 0.09)]
	check("back_bag_outside_the_back", w[0] > 0.0, "%.3f" % w[0])
	pl.figure.play("")
	await frames(20)
	pl.figure.play("enter_car")
	await frames(45)
	check("out_of_sight_in_a_car", not bag.visible)
	pl.figure.play("")
	await frames(10)
	check("back_in_hand_after", bag.visible)


func _hands() -> void:
	pl.global_position = Vector3(0, 0, 0)
	_floor(0, Terrain.ground(0, 0), 0)
	pl.place(Vector3(0, Terrain.ground(0, 0) + 0.1, 8), 0.0)
	await frames(20)
	var done := {}
	for n in _names():
		var m: String = Items.NAMES.get(n, "")
		if m == "" or done.has(m) or m in ["holdall", "holdall_notes", "ledger", "oilskin_packet", "cash"]:
			continue
		done[m] = true
		g.interact.hold_in_hands(n, 4.0)
		await frames(30)
		var prop = g.interact.hands.get("prop")
		if not (prop is Node3D):
			check("held_" + m, false, "nothing in the hands")
			continue
		var w: Array = await _moves(prop, Items.box(m), 0.05, 0.09)
		var gap := 0.0
		var each := ""
		for h in ["hand_l", "hand_r"]:
			var x: Vector3 = (prop as Node3D).global_transform.affine_inverse() * (pl.figure.attach(h) as Node3D).global_position
			var a := Items.box(m)
			if m == "traffic_cone":                      # not a box: the nearest bit of the thing itself
				var near := INF
				var fs := Items.mesh(m).get_faces()
				for i in range(0, fs.size(), 3):
					for b in 45:                         # points spread over the triangle
						var u := float(b % 9) / 8.0
						var v := float(b / 9) / 4.0 * (1.0 - u)
						near = minf(near, x.distance_to(fs[i] + (fs[i + 1] - fs[i]) * u + (fs[i + 2] - fs[i]) * v))
				each += " %s %.3f" % [h, near]
				gap = maxf(gap, near - 0.05)             # (the wrist is a palm from it)
			else:
				gap = maxf(gap, x.distance_to(x.clamp(a.position, a.end)))
		check("held_" + m, w[0] > -0.02 and w[1] > 0.0 and gap < 0.08, "legs %.3f, trunk %.3f, hands %.3f m from it" % [w[0], w[1], gap] + each)
		var d: Dictionary = g.interact.drop_hands()
		check("put_down_" + m, d.prop.get_parent() == g and pl.speed_scale > 0.99)
		d.prop.free()
		pl.place(Vector3(0, Terrain.ground(0, 0) + 0.1, 8), 0.0)
	check("held_something", done.size() >= 8, str(done.keys()))


## Up a flight of stairs with the crate, then with the bag: no knee through either.
func _stairs() -> void:
	var y := Terrain.ground(0, 0)
	for i in 9:
		var sb := StaticBody3D.new()
		sb.collision_layer = Layers.WORLD
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(4, 0.17 * (i + 1), 0.29 if i < 8 else 4.0)
		cs.shape = bs
		sb.add_child(cs)
		g.add_child(sb)
		sb.position = Vector3(0, y + bs.size.y * 0.5, 4.0 - 0.29 * i if i < 8 else 4.0 - 0.29 * 7.5 - 2.0)
	for what in ["Crate", "Holdall"]:
		pl.place(Vector3(0, y + 0.05, 5.6), 0.0)
		var a := Items.box("crate")
		var n: Node3D
		if what == "Crate":
			g.interact.hold_in_hands(what, 4.0)
			n = g.interact.hands.prop
		else:
			g.interact.bag_add(what, 4.0)
			n = g.get_node("StoryItems").pose._bags[0]
			a = Items.box("holdall_held")
			a = AABB(a.position, Vector3(a.size.x, a.size.y - 0.13, a.size.z))
		await frames(20)
		var worst := INF
		var top := -INF
		Input.action_press("move_forward")
		for i in 150:
			await physics_frame
			await process_frame
			worst = minf(worst, _clear(n, a, LEGS, 0.055))
			top = maxf(top, pl.global_position.y - y)
		Input.action_release("move_forward")
		check("stairs_" + what, top > 1.2 and worst > -0.02, "up %.2f m, legs %.3f m clear" % [top, worst])
		if what == "Crate": (g.interact.drop_hands(false).prop as Node).free()
		else: g.interact.bag_take_all()


func _boots() -> void:
	var none := []
	for st in CarModel.WHEEL_OF:
		var parts := CarModel.body(Color(0.3, 0.3, 0.4), 1.0, true, st)
		var r: Node3D = parts.root
		g.add_child(r)
		var ms := CarModel.model(st)
		var b: Node3D = Boot.open_on(r)
		if b == null:
			if st != "bus": none.append(st + " does not open")
			r.free()
			continue
		var tri := 0
		for q in [ms.body, ms.glass]:
			for k in q.get_surface_count(): tri += q.surface_get_array_index_len(k)
		var now := 0
		for q in [parts.shell_mi.mesh, parts.glass_mi.mesh]:
			for k in q.get_surface_count(): now += q.surface_get_array_index_len(k)
		for l in b._lids:
			var q: Mesh = (l[0].get_child(0) as MeshInstance3D).mesh
			for k in q.get_surface_count(): now += q.surface_get_array_index_len(k)
		if b._cut[st].get("shelf_off", false):
			now += _count(Boot.LIDS[st].Shelf.runs)
		if Boot.LIDS[st].get("Boot", {}).has("lining"): now += Boot.LIDS[st].Boot.lining[2] - Boot.LIDS[st].Boot.lining[1]
		if Boot.LIDS[st].has("Inner"): now += _count(Boot.LIDS[st].Inner.runs)
		if now != tri: none.append("%s loses %d corners" % [st, tri - now])
		b.put(Items.make("holdall"), Items.box("holdall").size)
		var f: AABB = b._floor
		if f.size.x < 0.62 or not ms.box.grow(0.05).encloses(AABB(f.position, Vector3(f.size.x, 0.1, f.size.z))): none.append(st + " floor " + str(f))
		b._process(2.0)
		if b.openness() < 1.0: none.append(st + " stays shut")
		b.shut()
		b._process(2.0)
		if parts.shell_mi.mesh != ms.body or parts.glass_mi.mesh != ms.glass or parts.shell_mi.get_surface_override_material(0) != parts.paint:
			none.append(st + " is not put back")
		r.free()
	check("boots", none.is_empty(), str(none))
	_loads()


func _count(runs: Dictionary) -> int:
	var n := 0
	for r in runs.values():
		for k in range(0, r.size(), 2): n += r[k + 1] - r[k]
	return n


## What is loaded into every car, as a player behind the open boot sees it: nothing of the car (its parcel shelf, its
## seats, its skin) goes through a thing, no two things are in each other, and of each a good part is seen.
func _loads() -> void:
	var cut := []
	var hid := []
	var into := []
	var out := []
	var n := 0
	var jobs := []
	for st in Boot.LIDS:
		for one in ["holdall", "traffic_cone", "trainers_box", "cash"]:
			if st != "mini" or one != "trainers_box": jobs.append([st, [[one]]])      # (2 cm too tall for it; no job asks)
	# as the missions load them, one after the other or together
	jobs.append_array([["estate", [["holdall_notes", "holdall_notes", "holdall_notes"]]], ["van", [["trainers_box"], ["trainers_box"], ["trainers_box"]]],
		["van", [["cash"], ["pallet_drills"], ["pallet_drills"]]], ["van", [["cash"], ["cash"], ["crate"], ["crate"], ["crate"], ["crate"]]],
		["van", [["havisham_box"], ["sovereigns"], ["biscuit_tin"], ["carriage_clock"]]], ["van", [["crate"], ["trainers_box"]]]])
	for job in jobs:
		var st: String = job[0]
		var parts := CarModel.body(Color(0.3, 0.3, 0.4), 1.0, true, st)
		g.add_child(parts.root)
		var b: Node3D = Boot.open_on(parts.root)
		if b == null:
			continue
		var things := []
		for lot in job[1]:
			var ns := []
			var sizes := []
			for m in lot:
				var t: Node3D = Items.make(m)
				t.set_meta("item", m)
				ns.append(t)
				sizes.append(Items.box(m).size)
			if b.has_method("put_all"): b.put_all(ns, sizes)
			else:
				for k in ns.size(): b.put(ns[k], sizes[k])
			things.append_array(ns)
		b._process(2.0)
		var solid := []                           # [TriangleMesh, its place in the car]
		for mi: MeshInstance3D in [parts.shell_mi, b.get_node_or_null("Tub")]:
			if mi != null: solid.append([mi.mesh.generate_triangle_mesh(), Transform3D(), mi.mesh.get_faces()])
		for l in b._lids:
			solid.append([(l[0].get_child(0) as MeshInstance3D).mesh.generate_triangle_mesh(), (l[0] as Node3D).transform, null])
		var back: float = (Boot.LIDS[st].Plate_R.at as Vector3).z
		var deck: bool = b.get("_high") != null and b._high < 0.5              # one leans over a low boot
		var eye := Vector3(0.3, 1.75, back - 0.45) if deck else Vector3(0.45, 1.7, back - 1.1)
		var skin: AABB = CarModel.model(st).box
		for k in things.size():
			var t: Node3D = things[k]
			var nm := "%s %s %d" % [st, t.get_meta("item"), k]
			n += 1
			if not t.visible:
				hid.append(nm + " not shown")
				continue
			var mesh := (t.get_node("Near") as MeshInstance3D).mesh
			var vs := PackedVector3Array()
			for s in mesh.get_surface_count(): vs.append_array(t.transform * (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			var a := AABB(vs[0], Vector3.ZERO)
			for v in vs: a = a.expand(v)
			if a.position.z < back - 0.02 or a.position.x < skin.position.x + 0.08 or a.end.x > skin.end.x - 0.08: out.append(nm)
			var core := a.grow(-0.03)
			var through := 0
			for s in solid:
				if s[2] != null: through += _through(s[2], core)
			if through > 0: print("#   ", nm)
			if through > 0: cut.append("%s by %d faces" % [nm, through])
			for q in k:
				var o: Node3D = things[q]
				if o.visible and core.intersects((o.transform * (o.get_node("Near") as MeshInstance3D).mesh.get_aabb()).grow(-0.03)): into.append("%s in %d" % [nm, q])
			var seen := 0
			var of := 0
			for i in range(0, vs.size(), maxi(vs.size() / 80, 1)):
				of += 1
				var p := eye.lerp(vs[i], 0.985)
				var free := true
				for s in solid:
					var inv: Transform3D = (s[1] as Transform3D).affine_inverse()
					if not (s[0] as TriangleMesh).intersect_segment(inv * eye, inv * p).is_empty(): free = false
				for q in things.size():
					if q != k and (things[q] as Node3D).visible and free:
						var inv: Transform3D = (things[q] as Node3D).transform.affine_inverse()
						if not ((things[q].get_node("Near") as MeshInstance3D).mesh.generate_triangle_mesh() as TriangleMesh).intersect_segment(inv * eye, inv * p).is_empty(): free = false
				if free: seen += 1
			if seen < 0.15 * of: hid.append("%s %d of %d" % [nm, seen, of])
		b.close_now()
		parts.root.free()
	check("load_not_cut_by_the_car", cut.is_empty(), "%d things; %s" % [n, cut])
	check("load_seen", hid.is_empty(), str(hid))
	check("load_not_in_each_other", into.is_empty(), str(into))
	check("load_inside_the_car", out.is_empty(), str(out))
	loads_done = n


## How many triangles of a mesh (its faces) reach into a box.
func _through(faces: PackedVector3Array, a: AABB) -> int:
	var hits := 0
	for i in range(0, faces.size(), 3):
		var lo := faces[i].min(faces[i + 1]).min(faces[i + 2])
		var hi := faces[i].max(faces[i + 1]).max(faces[i + 2])
		if lo.x > a.end.x or lo.y > a.end.y or lo.z > a.end.z or hi.x < a.position.x or hi.y < a.position.y or hi.z < a.position.z:
			continue
		var poly := PackedVector3Array([faces[i], faces[i + 1], faces[i + 2]])
		for ax in 3:
			for sg in [-1.0, 1.0]:
				var nn := Vector3.ZERO
				nn[ax] = sg
				if not poly.is_empty(): poly = Geometry3D.clip_polygon(poly, Plane(nn, a.end[ax] if sg > 0.0 else -a.position[ax]))
		if poly.size() >= 3:
			hits += 1
			if hits < 4: print("#     face %s .. %s in %s" % [lo, hi, a])
	return hits


## The last delivery of a job lies there after the job is over, until the player is 60 m off or takes another.
func _last_delivery(si: Node, M: Node) -> void:
	var m: Dictionary = M.catalog["parcel_strood"]
	var last: int = m.steps.size() - 1
	while str(m.steps[last].type) != "deliver": last -= 1
	var s: Dictionary = m.steps[last]
	var at := Vector3(float(s.x), Terrain.ground(float(s.x), float(s.z)), float(s.z))
	_floor(at.x, at.y, at.z)
	var got := []
	for how in ["walks off", "another job"]:
		pl.place(at + Vector3.UP * 0.1, 0.0)
		await frames(3)
		M._begin(m)
		M.flags = {str(s.flag): 1}
		M.step_i = last
		si.update()
		got.append(si._left.size())
		M.flags = {str(s.flag): 0}
		M._enter(m.steps.size())                       # done: the mission ends in this very tick
		for i in 3: si.update()
		got.append(si._left.size() if M.state != "running" and si._left.all(func(n): return n.global_position.distance_to(at) < 14.0) else -1)
		if how == "walks off":
			pl.global_position = at + Vector3(45, 0, 0)
			si.update()
			got.append(si._left.size())
			pl.global_position = at + Vector3(75, 0, 0)
		else:
			M._finish_cleanup()
			si.update()
			got.append(si._left.size())
			M._begin(M.catalog["parcel_hoo"])
			M.step_i = 1
		si.update()
		got.append(si._left.size())
		if not M.active.is_empty(): M.abort(false)
		si.update()
	check("last_delivery_stays", got == [0, 1, 1, 0, 0, 1, 1, 0], str(got))