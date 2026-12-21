extends Node
## Walk-in interiors for the story (roadmap 1.8.0 / 1.9.0, STORY_MODE missions 4, 7, 9, 10, 15): rooms behind
## doors, each a Blender model (assets/models/int_*.glb, made by tools/blender/int_*.py) with its own lights,
## its own interactable objects and named markers that missions can use.
##
##   warehouse   "Kessling Trade Supplies", an invented trade warehouse on Medway City Estate (mission 4): loading
##               bay, pallet racking, office with the cash pile. Door on the west wall of the big shed off
##               Anthonys Way.
##   havisham    "Dorne House", Havisham's house behind an invented big Victorian villa on Maidstone Road,
##               Rochester, south of the Vines (missions 7 and 15): hall, drawing room, dining room, study (the
##               safe), library; five clocks stopped at twenty to nine. Not modelled on any real house.
##   tunnels     the tunnels under Fort Amherst (mission 9): ~370 m of brick tunnel with right-angle turns, two
##               lockable doors, Brice's money chamber; in at the SallyPort marker of the bastion
##               (scripts/lm_maritime.gd _fort_bastion), out at a stair hut on the Great Lines.
##   dockyard    Brice's warehouse in the old dockyard (mission 10), inside the mapped footprint of an existing
##               brick shed (outline round (-195, -456)): crates, a cash cage, Brice's office, a side door.
##
## How it works. An interior is not built in the street: it sits in a "pocket" high above its door (POCKET_Y),
## so it never fights the terrain, the tiles or the streaming. Near a door (BUILD_R) the model is streamed in
## (threaded load from LOAD_R), built in its pocket with trimesh collision, lamps, markers and prompts; far away
## (FREE_R) it is freed again (its state is kept). Going through a door (the "E  Enter" prompt, or enter(id))
## puts the player on the inside spawn mark, swaps the WorldEnvironment for the interior's (no sky, no fog, its
## own ambient), takes the sun and moon off every visual layer and hides main's outside 3D nodes (tiles,
## terrain, water, cars); exit() undoes all of it and stands the player outside the door. The minimap keeps
## showing the door's place because the pocket sits above it.
##
## Objects (Blender objects named IA_<kind>_<n>), prompts registered with scripts/interact.gd:
##   cash / money / ledger   into the bag (3 / 6 / 1 kg)        pallet / crate   two hands (25 / 18 kg)
##   clock                   "Start the clock": all clocks going opens the safe's prompt (mission 7's puzzle)
##   safe                    "Open the safe": shows the ledger   door   lockable doors across the tunnels
## Taken things stay taken (per interior state, kept while the game runs; reset_state(id) puts them back).
##
## ======================================== INTEGRATION (main.gd) ========================================
## 1. With the other preloads and fields:
##        const Interiors = preload("res://scripts/interiors.gd")
##        var interiors: Node = null
## 2. In _setup_world(), AFTER player, interact and car_entry are made (player.gd INTEGRATION 2):
##        interiors = Interiors.new(); interiors.name = "Interiors"; add_child(interiors); interiors.setup(self)
##    setup(game) reads game.player, game.interact, game.car_entry (driving(), focus_position()), game.cam,
##    game.sun, game.env, game.daynight (moon) and finds main's WorldEnvironment among its children.
## 3. Menu return and every teleport (_show_menu, _spawn_at, _start, _start_story), first line:
##        if interiors: interiors.abort()     # back to the outside look; the caller places the player
## 4. Nothing per frame: streaming runs on its own 4 Hz tick. The below-ground respawn in main's _process
##    (player.gd INTEGRATION 8) is never triggered in a pocket (it is above the ground). Missions that spawn
##    people inside should parent them under a node main does not hide, or call interiors.keep_visible(node).
## No input actions (the prompts use "interact"). No command-line flags.
## Test: godot --headless --path . --script res://tools/interiors_test.gd
## Cost: a 4 Hz tick over 4 interiors (a few distance checks); 0 when nothing is near. Built interior: 3-5k
## triangles, 7-17 omni lights without shadows, one trimesh body; built only within BUILD_R of a door.
## =========================================================================================================
##
## API (for missions)
##   enter(id: String, portal := "") -> bool          stand inside at "spawn_<portal>" (false when driving)
##   exit(portal := "") -> bool                        out by that portal (default: the one used to come in)
##   abort() -> void                                   restore the outside look, player not moved
##   is_inside() -> String                             the interior id, "" outside
##   marker(id: String, name: String) -> Vector3       world position; works before the interior is built;
##                                                     Vector3(INF, INF, INF) when unknown
##   marker_transform(id: String, name: String) -> Transform3D
##   marker_names(id: String) -> PackedStringArray     inside markers, objects and outside markers
##   ids() -> PackedStringArray
##   object_node(id: String, obj: String) -> Node3D    a built interactable ("clock_hall", "pallet_1"), or null
##   prompt_id(id: String, obj: String) -> int         its interact.gd prompt id (-1 when none)
##   start_clock(id, obj) / clocks_running(id) -> int / clocks_total(id) -> int / open_safe(id) -> bool
##   set_door_locked(id, door, locked) / open_door(id, door, open := true) -> bool / door_open(id, door) -> bool
##   / door_locked(id, door) -> bool
##   set_portal_enabled(id, portal, on)               a shut entrance shows "Locked"
##   reset_state(id), ensure_built(id), is_built(id) -> bool, keep_visible(node)
##   Signals: entered(id, portal), exited(id, portal), object_used(id, obj), object_taken(id, obj),
##            door_changed(id, door, open, locked), safe_opened(id), built(id), freed(id)
## Marker names (inside): see MARKERS below; outside: "door_out_<portal>" for every portal plus OUTSIDE.

const Layers = preload("res://scripts/layers.gd")

signal entered(id: String, portal: String)
signal exited(id: String, portal: String)
signal object_used(id: String, obj: String)
signal object_taken(id: String, obj: String)
signal door_changed(id: String, door: String, open: bool, locked: bool)
signal safe_opened(id: String)
signal built(id: String)
signal freed(id: String)

const POCKET_Y := 1500.0
const LOAD_R := 110.0
const BUILD_R := 70.0
const FREE_R := 170.0
const TICK := 0.25
const FALL_LIMIT := 8.0
const DOOR_SLIDE := 1.45

## Interiors. Portals: "out" is the outside door point (x, z) about a metre off the wall, "in_dir" the way in
## (x, z). The first portal sets the pocket's turn, so its inside spawn faces the same way as the street door.
## "panel": what is built outside at the door ("door" a door leaf against the wall, "hut" a stair hut, "" none).
const DEFS := {
	"warehouse": {
		"title": "Kessling Trade Supplies",
		"model": "res://assets/models/int_warehouse.glb",
		"pocket": 0,
		"ambient": Color(0.62, 0.66, 0.7), "ambient_energy": 0.45,
		"light": Color(0.88, 0.93, 1.0), "light_energy": 2.2, "light_range": 17.0,
		"portals": {
			"main": {"out": Vector2(-827.1, -650.2), "in_dir": Vector2(0.977, 0.213), "panel": "door",
				"sign": "KESSLING TRADE SUPPLIES"},
		},
		# outside markers: [metres right of the door (facing in), metres out from the wall], first portal
		"outside": {"shutter_out": Vector2(-4.5, 1.5), "van_out": Vector2(-4.5, 8.0), "lookout_out": Vector2(6.0, 4.0)},
	},
	"havisham": {
		"title": "Dorne House",
		"model": "res://assets/models/int_havisham.glb",
		"pocket": 1,
		"ambient": Color(0.55, 0.48, 0.4), "ambient_energy": 0.3,
		"light": Color(1.0, 0.78, 0.52), "light_energy": 1.5, "light_range": 8.0,
		"portals": {
			"front": {"out": Vector2(-1883.9, 679.9), "in_dir": Vector2(-0.940, -0.340), "panel": "door",
				"sign": "DORNE HOUSE"},
		},
		"outside": {"gate_out": Vector2(0.0, 6.0), "car_out": Vector2(-3.0, 16.0)},
	},
	"tunnels": {
		"title": "Fort Amherst tunnels",
		"model": "res://assets/models/int_tunnels.glb",
		"pocket": 2,
		"ambient": Color(0.5, 0.46, 0.4), "ambient_energy": 0.22,
		"light": Color(1.0, 0.82, 0.55), "light_energy": 1.8, "light_range": 13.0,
		"portals": {
			# SallyPort marker of the bastion (lm_maritime.gd _fort_bastion) is at (-249.75, 347.12) and faces into
			# the rampart along (0.94, 0.34); the door point stands 1.5 m out from it
			"sally": {"out": Vector2(-251.16, 346.61), "in_dir": Vector2(0.94, 0.341), "panel": ""},
			"lines": {"out": Vector2(-100.0, 290.0), "in_dir": Vector2(-1.0, 0.0), "panel": "hut"},
		},
		"outside": {"sally_port": Vector2(0.0, 0.0), "ditch_out": Vector2(0.0, 10.0)},
	},
	"dockyard": {
		"title": "Brice's store",
		"model": "res://assets/models/int_dockstore.glb",
		"pocket": 3,
		"ambient": Color(0.6, 0.6, 0.62), "ambient_energy": 0.35,
		"light": Color(0.95, 0.9, 0.78), "light_energy": 2.0, "light_range": 16.0,
		"portals": {
			"main": {"out": Vector2(-186.99, -464.79), "in_dir": Vector2(-0.910, -0.414), "panel": "door",
				"sign": "BONDED STORE"},
		},
		"outside": {"van_out": Vector2(-0.9, 8.0), "kit_wait_out": Vector2(-10.0, 12.0)},
	},
}

## Inside markers every interior's model must carry (tools/interiors_test.gd checks them all). Missions may
## rely on these names.
const MARKERS := {
	"warehouse": ["door_main", "spawn_main", "loot_cash", "loot_pallet_1", "loot_pallet_2", "shutter", "office",
		"office_door", "fire_door", "guard_1", "guard_2", "guard_3", "rival_spawn_1", "rival_spawn_2",
		"rival_spawn_3", "cover_1", "cover_2", "cover_3", "cover_4"],
	"havisham": ["door_front", "spawn_front", "safe", "loot_ledger", "at_clock_hall", "at_clock_drawing",
		"at_clock_dining", "at_clock_study", "at_clock_library", "guard_post_1", "guard_post_2", "guard_route_1",
		"guard_route_2", "guard_route_3", "guard_route_4", "guard_route_5", "guard_route_6", "guard_route_7",
		"guard_route_8", "guard_route_9", "guard_route_10", "guard_route_11", "guard_route_12", "hide_1",
		"hide_2", "hide_3", "lady"],
	"tunnels": ["door_sally", "spawn_sally", "door_lines", "spawn_lines", "door_1_front", "door_1_back",
		"door_2_front", "door_2_back", "loot_money_1", "loot_money_2", "loot_money_3", "chamber", "guard_1",
		"guard_2", "guard_3", "soldier_1", "soldier_2", "soldier_3", "soldier_4", "soldier_5", "soldier_6",
		"soldier_7"],
	"dockyard": ["door_main", "spawn_main", "side_door", "guard_1", "guard_2", "guard_3", "guard_4",
		"rival_spawn_1", "rival_spawn_2", "police_spawn", "loot_cash_1", "loot_cash_2", "loot_crate_1",
		"loot_crate_2", "loot_crate_3", "loot_crate_4", "cage", "cage_gate", "office", "office_door", "crates",
		"cover_1", "cover_2", "cover_3"],
}

## What each kind of IA_ object does: prompt text, hold time, and bag / hands weight for things taken.
const KINDS := {
	"cash": {"text": "Take the cash", "hold": 1.0, "bag": 3.0, "item": "Cash"},
	"money": {"text": "Take the holdall", "hold": 1.0, "bag": 6.0, "item": "Holdall of notes"},
	"ledger": {"text": "Take the ledger", "hold": 0.6, "bag": 1.0, "item": "Ledger"},
	"pallet": {"text": "Lift the pallet", "hold": 0.8, "hands": 25.0, "item": "Pallet of boxes", "solid": true},
	"crate": {"text": "Lift the crate", "hold": 0.8, "hands": 18.0, "item": "Crate", "solid": true},
	"clock": {"text": "Start the clock", "hold": 1.5, "solid": true},
	"safe": {"text": "Open the safe", "hold": 2.0, "solid": true},
	"door": {"text": "Open the door", "hold": 0.5, "solid": true},
}

var game: Node = null
var player: Node3D = null
var interact: Node = null
var inside := ""
var _portal := ""
var _tick := 0.0
var _roots := {}            # id -> Node3D (built interiors)
var _objs := {}             # id -> {obj name -> {"node", "kind", "prompt", "body", "home": Transform3D}}
var _state := {}            # id -> {"taken": {}, "clocks": {}, "safe_open": bool, "doors": {}, "portals_off": {}}
var _cache := {}            # id -> {name -> local Transform3D} (inside markers and objects, read from the model)
var _requested := {}        # id -> true while a threaded load is pending
var _out_prompts := {}      # "id/portal" -> interact id
var _out_ground := {}       # "id/portal" -> ground height at the door
var _panels: Node3D = null
var _panel_bodies: Array[RID] = []
var _envs := {}             # id -> Environment
var _we: WorldEnvironment = null
var _saved_env: Environment = null
var _saved_masks := {}      # light -> cull mask
var _hidden: Array[Node3D] = []
var _keep: Array = []


func setup(g: Node) -> void:
	game = g
	player = g.get("player") as Node3D
	interact = g.get("interact")
	for id in DEFS:
		if not _state.has(id):
			reset_state(id)
	_build_outside()


func ids() -> PackedStringArray:
	return PackedStringArray(DEFS.keys())


func is_inside() -> String:
	return inside


func is_built(id: String) -> bool:
	return _roots.has(id)


func keep_visible(n: Node3D) -> void:
	if n != null and not _keep.has(n):
		_keep.append(n)


func reset_state(id: String) -> void:
	_state[id] = {"taken": {}, "clocks": {}, "safe_open": false, "doors": {}, "portals_off": {}}
	if _roots.has(id):
		if inside == id:
			# cannot rebuild under the player's feet: clocks, safe and doors follow the new state now, taken
			# things come back the next time the interior is built
			_apply_state(id)
		else:
			_free(id, true)


# ------------------------------------------------------------------------------------------- geometry

## The pocket's place and turn: above the first portal's door, rotated so heading 0 inside = the way in.
func _pocket_xf(id: String) -> Transform3D:
	var d: Dictionary = DEFS[id]
	var p: Dictionary = d.portals.values()[0]
	var o: Vector2 = p.out
	var dir: Vector2 = p.in_dir
	var h := atan2(-dir.x, -dir.y)
	return Transform3D(Basis(Vector3.UP, h), Vector3(o.x, POCKET_Y + 25.0 * float(d.pocket), o.y))


func _portal_def(id: String, portal: String) -> Dictionary:
	var ps: Dictionary = DEFS[id].portals
	if portal == "" or not ps.has(portal):
		return ps.values()[0]
	return ps[portal]


func _first_portal(id: String) -> String:
	return String(DEFS[id].portals.keys()[0])


## Ground height at an outside point: a physics ray when the world there is loaded, else the LIDAR terrain.
func _ground(x: float, z: float) -> float:
	var t := Terrain.height(x, z)
	var w := _world()
	if w != null:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, t + 6.0, z), Vector3(x, t - 6.0, z), Layers.SOLID)
		# not our own stair hut (its front face is on the door point) nor the player's car parked on the door
		var ex: Array[RID] = _panel_bodies.duplicate()
		var car = game.get("car") if game != null else null
		if car is CollisionObject3D and (car as Node).is_inside_tree():
			ex.append((car as CollisionObject3D).get_rid())
		q.exclude = ex
		var hit := w.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			return hit.position.y
	return t


func _world() -> World3D:
	if player != null and player.is_inside_tree():
		return player.get_world_3d()
	if is_inside_tree() and get_viewport() != null:
		return get_viewport().find_world_3d()
	return null


func _outside_point(id: String, name: String) -> Vector3:
	var d: Dictionary = DEFS[id]
	if name.begins_with("door_out_"):
		var pn := name.substr(9)
		if not d.portals.has(pn):
			return Vector3(INF, INF, INF)
		var o: Vector2 = d.portals[pn].out
		return Vector3(o.x, _door_y(id, pn), o.y)
	if not d.outside.has(name):
		return Vector3(INF, INF, INF)
	var p: Dictionary = d.portals.values()[0]
	var dir: Vector2 = (p.in_dir as Vector2).normalized()
	var right := Vector2(-dir.y, dir.x)
	var off: Vector2 = d.outside[name]
	var v: Vector2 = (p.out as Vector2) + right * off.x - dir * off.y
	return Vector3(v.x, _ground(v.x, v.y), v.y)


func _door_y(id: String, portal: String) -> float:
	var key := id + "/" + portal
	if _out_ground.has(key):
		return float(_out_ground[key])
	var o: Vector2 = DEFS[id].portals[portal].out
	return Terrain.height(o.x, o.y)


# ------------------------------------------------------------------------------------------- markers

## Local transforms of the model's markers and objects, read once from the scene file (no build needed).
func _markers_local(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var out := {}
	var ps := load(String(DEFS[id].model)) as PackedScene
	if ps != null:
		var inst := ps.instantiate() as Node3D
		for c in inst.get_children():
			var n3 := c as Node3D
			if n3 == null:
				continue
			var nm := String(c.name)
			if nm.begins_with("MK_"):
				out[nm.substr(3)] = n3.transform
			elif nm.begins_with("IA_"):
				out[nm.substr(3)] = n3.transform
		inst.free()
	_cache[id] = out
	return out


func marker_transform(id: String, name: String) -> Transform3D:
	if not DEFS.has(id):
		push_warning("interiors: no interior '%s'" % id)
		return Transform3D(Basis(), Vector3(INF, INF, INF))
	if _roots.has(id):
		var root: Node3D = _roots[id]
		var m := root.get_node_or_null("Markers/" + name) as Node3D
		if m != null:
			return m.global_transform
		if _objs.has(id) and _objs[id].has(name):
			var o: Dictionary = _objs[id][name]
			if is_instance_valid(o.node) and (o.node as Node3D).is_inside_tree():
				return Transform3D(Basis(), (o.node as Node3D).global_position)
	var loc := _markers_local(id)
	if loc.has(name):
		return _pocket_xf(id) * (loc[name] as Transform3D)
	var p := _outside_point(id, name)
	if p.is_finite():
		var dir: Vector2 = (_portal_def(id, "").in_dir as Vector2)
		return Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)), p)
	push_warning("interiors: no marker '%s' in '%s'" % [name, id])
	return Transform3D(Basis(), Vector3(INF, INF, INF))


func marker(id: String, name: String) -> Vector3:
	return marker_transform(id, name).origin


func marker_names(id: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not DEFS.has(id):
		return out
	for k in _markers_local(id):
		out.append(String(k))
	for p in DEFS[id].portals:
		out.append("door_out_" + String(p))
	for k in DEFS[id].outside:
		out.append(String(k))
	return out


# ------------------------------------------------------------------------------------------- streaming

func _physics_process(dt: float) -> void:
	_tick -= dt
	if _tick > 0.0:
		return
	_tick = TICK
	if player == null:
		return
	var f := _focus()
	for id in DEFS:
		if inside == id:
			continue
		var dmin := INF
		for pn in DEFS[id].portals:
			var o: Vector2 = DEFS[id].portals[pn].out
			dmin = minf(dmin, Vector2(f.x, f.z).distance_to(o))
		if dmin < LOAD_R and not _roots.has(id) and not _requested.has(id):
			if ResourceLoader.load_threaded_request(String(DEFS[id].model)) == OK:
				_requested[id] = true
		if dmin < BUILD_R:
			_refresh_door_ground(id)
			if not _roots.has(id):
				var st := ResourceLoader.load_threaded_get_status(String(DEFS[id].model))
				if st == ResourceLoader.THREAD_LOAD_LOADED or not _requested.has(id):
					ensure_built(id)
		elif dmin > FREE_R and _roots.has(id):
			_free(id)
	if inside != "":
		var root: Node3D = _roots.get(inside)
		if root != null and player.global_position.y < root.global_position.y - FALL_LIMIT:
			var t := marker_transform(inside, "spawn_" + _portal)
			player.call("place", t.origin + Vector3(0, 0.1, 0), _yaw_of(t.basis))


func _focus() -> Vector3:
	var ce = game.get("car_entry") if game != null else null
	if ce != null and ce.has_method("focus_position"):
		return ce.focus_position()
	return player.global_position


func ensure_built(id: String) -> void:
	if _roots.has(id) or not DEFS.has(id):
		return
	var path := String(DEFS[id].model)
	var ps: PackedScene = null
	if _requested.has(id):
		ps = ResourceLoader.load_threaded_get(path) as PackedScene
		_requested.erase(id)
	if ps == null:
		ps = load(path) as PackedScene
	if ps == null:
		push_warning("interiors: cannot load %s" % path)
		return
	_build(id, ps)


func _build(id: String, ps: PackedScene) -> void:
	var d: Dictionary = DEFS[id]
	var root := Node3D.new()
	root.name = "Interior_" + id
	root.transform = _pocket_xf(id)
	var inst := ps.instantiate() as Node3D
	inst.name = "Model"
	root.add_child(inst)
	var marks := Node3D.new()
	marks.name = "Markers"
	root.add_child(marks)
	var lamps := Node3D.new()
	lamps.name = "Lamps"
	root.add_child(lamps)
	_objs[id] = {}
	for c in inst.get_children():
		var nm := String(c.name)
		var n3 := c as Node3D
		if nm.begins_with("MK_"):
			var m := Marker3D.new()
			m.name = nm.substr(3)
			m.transform = n3.transform
			marks.add_child(m)
			c.queue_free()
		elif nm.begins_with("LT_"):
			var l := OmniLight3D.new()
			l.name = nm.substr(3)
			l.position = n3.position
			l.light_color = d.light
			l.light_energy = d.light_energy
			l.omni_range = d.light_range
			l.omni_attenuation = 1.2
			l.shadow_enabled = false
			lamps.add_child(l)
			c.queue_free()
		elif c is MeshInstance3D:
			_materials(c as MeshInstance3D)
			if nm.begins_with("IA_"):
				_setup_object(id, c as MeshInstance3D)
			else:
				(c as MeshInstance3D).create_trimesh_collision()
				for b in c.get_children():
					if b is StaticBody3D:
						(b as StaticBody3D).collision_layer = Layers.WORLD
						(b as StaticBody3D).collision_mask = Layers.STATIC_MASK
	root.visible = inside == id
	add_child(root)
	_roots[id] = root
	_apply_state(id)
	_register_inside_prompts(id)
	built.emit(id)


func _materials(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	for s in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(s)
		var nm0: String = src.resource_name if src else ""
		var key: String = LmChatham.BLENDER_MATS.get(nm0, nm0)
		if key != "":
			mi.set_surface_override_material(s, LmChatham._m(key))


func _free(id: String, keep_cache := true) -> void:
	if not _roots.has(id):
		return
	if inside == id:
		return
	if _objs.has(id) and interact != null:
		for o in _objs[id].values():
			if int(o.prompt) >= 0:
				interact.remove(int(o.prompt))
	_objs.erase(id)
	if interact != null:
		for k in _out_prompts.keys():
			if String(k).begins_with(id + "/in/"):
				interact.remove(int(_out_prompts[k]))
				_out_prompts.erase(k)
	var root: Node3D = _roots[id]
	_roots.erase(id)
	root.queue_free()
	if not keep_cache:
		_cache.erase(id)
	freed.emit(id)


# ------------------------------------------------------------------------------------------- objects

func _setup_object(id: String, mi: MeshInstance3D) -> void:
	var obj := String(mi.name).substr(3)
	var kind := obj.get_slice("_", 0)
	var st: Dictionary = _state[id]
	if st.taken.has(obj):
		mi.queue_free()
		return
	var k: Dictionary = KINDS.get(kind, {"text": "Use", "hold": 0.5})
	var rec := {"node": mi, "kind": kind, "prompt": -1, "body": null, "home": mi.transform}
	if k.get("solid", false):
		var body := StaticBody3D.new()
		body.name = "Solid"
		body.collision_layer = Layers.WORLD
		body.collision_mask = Layers.STATIC_MASK
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var ab := mi.get_aabb()
		bs.size = ab.size.max(Vector3(0.05, 0.05, 0.05))
		cs.shape = bs
		cs.position = ab.get_center()
		body.add_child(cs)
		mi.add_child(body)
		rec.body = body
	_objs[id][obj] = rec
	if interact == null:
		return
	var radius := 1.9 if kind in ["pallet", "crate", "door"] else 1.6
	var cb := func(_pid: int) -> void: _use(id, obj)
	rec.prompt = interact.add({"node": mi, "text": String(k.text), "hold": float(k.hold), "radius": radius,
		"callback": cb})


## Put every object in the state the interior's record says (clocks, safe, ledger, doors).
func _apply_state(id: String) -> void:
	if not _objs.has(id):
		return
	var st: Dictionary = _state[id]
	var total := clocks_total(id)
	for obj in _objs[id]:
		var o: Dictionary = _objs[id][obj]
		match String(o.kind):
			"clock":
				var going: bool = st.clocks.get(obj, false)
				_set_prompt(o, "The clock is going" if going else String(KINDS.clock.text), not going)
			"safe":
				if st.safe_open:
					_set_prompt(o, "The safe is open", false)
				elif clocks_running(id) < total:
					_set_prompt(o, "The safe will not open", true, 0.0)
				else:
					_set_prompt(o, String(KINDS.safe.text), true, float(KINDS.safe.hold))
			"ledger":
				(o.node as Node3D).visible = st.safe_open
				_set_prompt(o, String(KINDS.ledger.text), st.safe_open)
			"door":
				var ds: Dictionary = st.doors.get(obj, {"open": false, "locked": false})
				var node := o.node as Node3D
				var home: Transform3D = o.home
				var ab := (node as MeshInstance3D).get_aabb()
				var slide := Vector3(1, 0, 0) if ab.size.x > ab.size.z else Vector3(0, 0, 1)
				node.transform = home.translated_local(slide * DOOR_SLIDE) if ds.open else home
				if o.body != null:
					for cs in (o.body as Node).get_children():
						(cs as CollisionShape3D).disabled = ds.open
				if ds.locked:
					_set_prompt(o, "Locked", true, 0.0)
				elif ds.open:
					_set_prompt(o, "Shut the door", true, float(KINDS.door.hold))
				else:
					_set_prompt(o, String(KINDS.door.text), true, float(KINDS.door.hold))


func _set_prompt(o: Dictionary, text: String, on: bool, hold := -1.0) -> void:
	if interact == null or int(o.prompt) < 0:
		return
	var pid := int(o.prompt)
	interact.set_text(pid, text)
	interact.set_enabled(pid, on)
	if hold >= 0.0 and interact.items.has(pid):
		interact.items[pid].hold = hold


func _use(id: String, obj: String) -> void:
	if not _objs.has(id) or not _objs[id].has(obj):
		return
	var o: Dictionary = _objs[id][obj]
	var kind := String(o.kind)
	var k: Dictionary = KINDS.get(kind, {})
	match kind:
		"clock":
			start_clock(id, obj)
		"safe":
			open_safe(id)
		"door":
			var ds: Dictionary = _state[id].doors.get(obj, {"open": false, "locked": false})
			if not ds.locked:
				open_door(id, obj, not ds.open)
		_:
			if k.has("bag") or k.has("hands"):
				_take(id, obj)
	object_used.emit(id, obj)


func _take(id: String, obj: String) -> void:
	var o: Dictionary = _objs[id][obj]
	var k: Dictionary = KINDS[String(o.kind)]
	var node := o.node as Node3D
	var ok := false
	if interact != null:
		if k.has("hands"):
			# the collider goes only once it is really lifted (hands already full: it stays where it is, solid)
			ok = interact.hold_in_hands(String(k.item), float(k.hands), node)
			if ok and o.body != null and is_instance_valid(o.body):
				(o.body as Node).queue_free()
				o.body = null
		else:
			ok = interact.bag_add(String(k.item), float(k.bag))
			if ok:
				node.queue_free()
	if not ok:
		return
	if int(o.prompt) >= 0:
		interact.remove(int(o.prompt))
		o.prompt = -1
	_state[id].taken[obj] = true
	_objs[id].erase(obj)
	object_taken.emit(id, obj)


func object_node(id: String, obj: String) -> Node3D:
	if _objs.has(id) and _objs[id].has(obj) and is_instance_valid(_objs[id][obj].node):
		return _objs[id][obj].node
	return null


func prompt_id(id: String, obj: String) -> int:
	if _objs.has(id) and _objs[id].has(obj):
		return int(_objs[id][obj].prompt)
	return -1


func clocks_total(id: String) -> int:
	var n := 0
	for k in _markers_local(id):
		if String(k).begins_with("clock_"):
			n += 1
	return n


func clocks_running(id: String) -> int:
	return (_state[id].clocks as Dictionary).size() if _state.has(id) else 0


func start_clock(id: String, obj: String) -> void:
	if not _state.has(id) or _state[id].clocks.has(obj):
		return
	if not obj.begins_with("clock_") or not _markers_local(id).has(obj):
		push_warning("interiors: no clock '%s' in '%s'" % [obj, id])
		return
	_state[id].clocks[obj] = true
	_apply_state(id)


## Opens the safe once every clock is going (or at once if the interior has no clocks). True when open.
func open_safe(id: String) -> bool:
	if not _state.has(id):
		return false
	var st: Dictionary = _state[id]
	if st.safe_open:
		return true
	if clocks_running(id) < clocks_total(id):
		return false
	st.safe_open = true
	_apply_state(id)
	safe_opened.emit(id)
	return true


func set_door_locked(id: String, door: String, locked: bool) -> void:
	if not _state.has(id):
		return
	var ds: Dictionary = _state[id].doors.get(door, {"open": false, "locked": false})
	ds.locked = locked
	if locked:
		ds.open = false
	_state[id].doors[door] = ds
	_apply_state(id)
	door_changed.emit(id, door, ds.open, ds.locked)


func open_door(id: String, door: String, open := true) -> bool:
	if not _state.has(id):
		return false
	var ds: Dictionary = _state[id].doors.get(door, {"open": false, "locked": false})
	if ds.locked and open:
		return false
	ds.open = open
	_state[id].doors[door] = ds
	_apply_state(id)
	door_changed.emit(id, door, ds.open, ds.locked)
	return true


func door_open(id: String, door: String) -> bool:
	return _state.has(id) and bool(_state[id].doors.get(door, {}).get("open", false))


func door_locked(id: String, door: String) -> bool:
	return _state.has(id) and bool(_state[id].doors.get(door, {}).get("locked", false))


func set_portal_enabled(id: String, portal: String, on: bool) -> void:
	if not _state.has(id):
		return
	if on:
		_state[id].portals_off.erase(portal)
	else:
		_state[id].portals_off[portal] = true
	var key := id + "/" + portal
	if interact != null and _out_prompts.has(key):
		var pid := int(_out_prompts[key])
		interact.set_text(pid, ("Enter " + String(DEFS[id].title)) if on else "Locked")


# ------------------------------------------------------------------------------------------- doors

## Street-side door prompts and panels (made once, at setup).
func _build_outside() -> void:
	if _panels == null:
		_panels = Node3D.new()
		_panels.name = "DoorPanels"
		add_child(_panels)
	for idv in DEFS:
		var id := String(idv)
		for pn in DEFS[id].portals:
			var p: Dictionary = DEFS[id].portals[pn]
			var o: Vector2 = p.out
			var y := Terrain.height(o.x, o.y)
			var key := id + "/" + String(pn)
			_out_ground[key] = y
			if interact != null and not _out_prompts.has(key):
				var portal := String(pn)
				var iid := id
				var cb := func(_pid: int) -> void: _door_used(iid, portal)
				_out_prompts[key] = interact.add({"pos": Vector3(o.x, y + 1.0, o.y),
					"text": "Enter " + String(DEFS[id].title), "radius": 1.7, "callback": cb})
			_make_panel(id, String(pn), p, y)


func _make_panel(id: String, pn: String, p: Dictionary, y: float) -> void:
	var kind := String(p.get("panel", ""))
	if kind == "":
		return
	var o: Vector2 = p.out
	var dir: Vector2 = (p.in_dir as Vector2).normalized()
	var n := Node3D.new()
	n.name = "%s_%s" % [id, pn]
	n.position = Vector3(o.x, y, o.y)
	n.rotation.y = atan2(-dir.x, -dir.y)      # local -Z = into the building
	_panels.add_child(n)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.17, 0.15, 0.13)
	dark.roughness = 0.8
	if kind == "door":
		var leaf := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.1, 2.15, 0.08)
		leaf.mesh = bm
		leaf.material_override = dark
		leaf.position = Vector3(0, 1.075, -0.93)
		leaf.visibility_range_end = 300.0
		n.add_child(leaf)
	elif kind == "hut":
		var brick := LmChatham._m("ch_brick_old")
		for b in [[Vector3(2.4, 2.5, 2.6), Vector3(0, 1.25, -1.3)], [Vector3(2.7, 0.2, 2.9), Vector3(0, 2.6, -1.3)]]:
			var mi := MeshInstance3D.new()
			var bm2 := BoxMesh.new()
			bm2.size = b[0]
			mi.mesh = bm2
			mi.material_override = brick
			mi.position = b[1]
			mi.visibility_range_end = 400.0
			n.add_child(mi)
		var leaf2 := MeshInstance3D.new()
		var bm3 := BoxMesh.new()
		bm3.size = Vector3(1.0, 2.0, 0.06)
		leaf2.mesh = bm3
		leaf2.material_override = dark
		leaf2.position = Vector3(0, 1.0, -0.02)
		n.add_child(leaf2)
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.4, 2.7, 2.6)
		cs.shape = bs
		cs.position = Vector3(0, 1.35, -1.32)
		body.add_child(cs)
		n.add_child(body)
		_panel_bodies.append(body.get_rid())
	if p.has("sign"):
		var lab := Label3D.new()
		lab.text = String(p.sign)
		lab.font_size = 48
		lab.pixel_size = 0.006
		lab.modulate = Color(0.95, 0.93, 0.86)
		lab.outline_size = 8
		lab.position = Vector3(0, 2.55, -0.9)
		# a Label3D reads from its +Z side, which is the street here (local -Z is into the building): no turn
		# (a PI turn here showed the sign mirrored from the street, 2.0.0 shots)
		lab.visibility_range_end = 120.0
		n.add_child(lab)


## Prompts inside: "Leave" at every portal's door mark.
func _register_inside_prompts(id: String) -> void:
	if interact == null:
		return
	var root: Node3D = _roots[id]
	for pn in DEFS[id].portals:
		var m := root.get_node_or_null("Markers/door_" + String(pn)) as Node3D
		if m == null:
			continue
		var key := id + "/in/" + String(pn)
		var portal := String(pn)
		var cb := func(_pid: int) -> void: exit(portal)
		_out_prompts[key] = interact.add({"node": m, "text": "Leave", "radius": 1.7, "callback": cb})


func _refresh_door_ground(id: String) -> void:
	for pn in DEFS[id].portals:
		var key := id + "/" + String(pn)
		var o: Vector2 = DEFS[id].portals[pn].out
		var y := _ground(o.x, o.y)
		if absf(y - float(_out_ground.get(key, y))) > 0.01:
			_out_ground[key] = y
			if interact != null and _out_prompts.has(key) and interact.items.has(int(_out_prompts[key])):
				interact.items[int(_out_prompts[key])].pos = Vector3(o.x, y + 1.0, o.y)
			var panel := _panels.get_node_or_null("%s_%s" % [id, pn]) as Node3D
			if panel != null:
				panel.position.y = y


func _door_used(id: String, portal: String) -> void:
	if _state[id].portals_off.has(portal):
		return
	enter(id, portal)


# ------------------------------------------------------------------------------------------- in and out

func enter(id: String, portal := "") -> bool:
	if not DEFS.has(id) or player == null:
		return false
	var ce = game.get("car_entry") if game != null else null
	if ce != null and ce.has_method("driving") and ce.driving():
		return false
	if inside != "" and inside != id:
		var old := inside
		_set_outside_look(true)
		if _roots.has(old):
			(_roots[old] as Node3D).visible = false
		inside = ""
		exited.emit(old, "")
	if portal == "" or not DEFS[id].portals.has(portal):
		portal = _first_portal(id)
	ensure_built(id)
	if not _roots.has(id):
		return false
	var was := inside
	inside = id
	_portal = portal
	(_roots[id] as Node3D).visible = true
	if was == "":
		_set_outside_look(false)
	var t := marker_transform(id, "spawn_" + portal)
	player.call("place", t.origin + Vector3(0, 0.05, 0), _yaw_of(t.basis))
	entered.emit(id, portal)
	return true


func exit(portal := "") -> bool:
	if inside == "":
		return false
	var id := inside
	if portal == "" or not DEFS[id].portals.has(portal):
		portal = _portal
	var p: Dictionary = DEFS[id].portals[portal]
	var o: Vector2 = p.out
	var dir: Vector2 = (p.in_dir as Vector2).normalized()
	_set_outside_look(true)
	if _roots.has(id):
		(_roots[id] as Node3D).visible = false
	inside = ""
	var y := _ground(o.x, o.y)
	_out_ground[id + "/" + portal] = y
	player.call("place", Vector3(o.x, y + 0.05, o.y), atan2(dir.x, dir.y))
	exited.emit(id, portal)
	return true


## Back to the outside look at once (menu, teleports); the caller places the player.
func abort() -> void:
	if inside == "":
		return
	var id := inside
	_set_outside_look(true)
	if _roots.has(id):
		(_roots[id] as Node3D).visible = false
	inside = ""
	exited.emit(id, "")


static func _yaw_of(b: Basis) -> float:
	var f := -b.z
	return atan2(-f.x, -f.z)


## Outside look on / off: the WorldEnvironment, the sun and moon, main's outside 3D nodes.
func _set_outside_look(outside: bool) -> void:
	if _we == null and game != null:
		for c in game.get_children():
			if c is WorldEnvironment:
				_we = c
				break
	var lights: Array = []
	if game != null:
		for nm in ["sun"]:
			var l = game.get(nm)
			if l is Light3D:
				lights.append(l)
		var dn = game.get("daynight")
		if dn != null and dn.get("moon") is Light3D:
			lights.append(dn.get("moon"))
	if outside:
		if _we != null and _saved_env != null:
			_we.environment = _saved_env
		_saved_env = null
		for l in _saved_masks:
			if is_instance_valid(l):
				(l as Light3D).light_cull_mask = int(_saved_masks[l])
		_saved_masks.clear()
		for n in _hidden:
			if is_instance_valid(n):
				n.visible = true
		_hidden.clear()
		return
	if _we != null:
		_saved_env = _we.environment
		_we.environment = _env_for(inside)
	for l in lights:
		if not _saved_masks.has(l):
			_saved_masks[l] = (l as Light3D).light_cull_mask
		(l as Light3D).light_cull_mask = 0
	if game == null:
		return
	var keep: Array = [player, game.get("cam"), self, game.get("ragdolls"), game.get("pedestrians")]
	keep.append_array(_keep)
	for c in game.get_children():
		var n3 := c as Node3D
		if n3 == null or n3 in keep or n3 is Light3D or n3 is Camera3D or not n3.visible:
			continue
		if n3.is_in_group("interior_keep"):
			continue
		# anything standing up in the pockets (a pallet put down inside, a mission's guard parented to main)
		if n3.global_position.y > POCKET_Y - 100.0:
			continue
		n3.visible = false
		_hidden.append(n3)


func _env_for(id: String) -> Environment:
	if _envs.has(id):
		return _envs[id]
	var d: Dictionary = DEFS[id]
	var base = game.get("env") if game != null else null
	var e: Environment = (base as Environment).duplicate() as Environment if base is Environment else Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.015, 0.015, 0.018)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = d.ambient
	e.ambient_light_energy = d.ambient_energy
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.fog_enabled = false
	e.volumetric_fog_enabled = false
	# daynight.gd moves exposure and glow on game.env with the hour; the copy is cached, so pin them or the
	# interior would keep whatever the hour was on the first visit
	e.tonemap_exposure = 1.0
	e.glow_intensity = 0.3
	_envs[id] = e
	return e
