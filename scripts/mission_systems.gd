extends RefCounted
## The story systems' step types for the mission engine (scripts/missions.gd owns one of these as `sys`):
## interiors, boats, stealth, ghosts, rival crews, the Sam / Kit switch, climbing, searching, chases, the clock
## puzzle, the heist loot loop, the police and optional challenges. Every step is data (docs/MISSIONS.md,
## "Story systems (2.0.0)"); this file turns it into calls on the game's modules, found by field name on the game
## (game.interiors, game.boats / spawn_boat(), game.stealth, game.ghosts, game.crews, game.crew_switch,
## game.climb, game.interact, game.wanted, game.police, game.weapons, game.car_entry). Each module is optional:
## without it (headless play-tests, game == null) a step falls back to "go to its x, z" so the play-tester's
## fake player can finish every mission, and the sim_* fields on the engine stand in for the world.
##
## Three things outlive a step and are re-made on a retry or a resumed save ("spans", keyed, recorded with each
## checkpoint): guards (stealth_zone), ghosts put in the world (ghost spawn / walk), crews sent in (spawn_crew,
## crew_action block_road / ally), the switch (switch_character) and mission boats (spawn_boat). Steps that put
## people or vehicles in the world wait for a load-screen spawn to finish before they run.

const Interiors = preload("res://scripts/interiors.gd")
const Climb = preload("res://scripts/climb.gd")
const Crews = preload("res://scripts/crews.gd")
const BoatModel = preload("res://scripts/boat_model.gd")

enum { NEXT, BLOCK }

const TYPES := ["enter_interior", "exit_interior", "interior_set", "take_object", "use_object", "set_clocks",
	"boat_to", "spawn_boat", "remove_boat", "stealth_zone", "stealth_end", "follow_unseen", "ghost", "ghost_lead",
	"photo", "spawn_crew", "defeat_crew", "survive_waves", "crew_action", "clear_crew", "switch_character",
	"switch_to", "switch_end", "climb_to", "search_objects", "loot", "chase", "wanted", "lose_police", "challenge"]
## Goal steps (a place to reach or use): x, z are filled in at load time when the data leaves them out.
const GOALS := ["enter_interior", "exit_interior", "boat_to", "climb_to", "follow_unseen", "ghost_lead", "photo",
	"search_objects", "take_object", "use_object", "set_clocks"]
## Goal steps played on foot ("vehicle" defaults to "foot").
const FOOT := ["enter_interior", "exit_interior", "climb_to", "follow_unseen", "ghost_lead", "photo",
	"search_objects", "take_object", "use_object", "set_clocks", "loot"]
## Steps that put people or vehicles into the world: they wait until a load-screen spawn has finished.
const WORLD := ["spawn_boat", "stealth_zone", "follow_unseen", "ghost", "ghost_lead", "spawn_crew", "survive_waves",
	"crew_action", "switch_character", "chase", "enter_interior", "loot", "search_objects"]
const CHALLENGES := ["no_alarms", "not_wanted", "take_over", "under_time", "no_damage"]
const CREW_ACTIONS := ["escort", "block_road", "ally", "post", "fists_only"]
const GHOST_DO := ["spawn", "walk", "lead", "passenger", "say", "vanish", "remove"]
const GHOST_KINDS := ["lady", "soldier", "boy", "hitchhiker"]
const RESPONSES := ["fail", "police", "rivals", "none"]
const CHASE_MODES := ["follow", "catch", "escape"]
const CHASE_BY := ["police", "crew", "boat"]
const BOAT_AI := ["follow", "ram", "goto"]

var m = null                  # the engine (missions.gd)
var spans := {}               # key -> step index: world state made by a step that outlives it
var st := {}                  # the current blocking step's runtime state
var alarms := 0               # stealth alarms raised in this mission (no_alarms)
var wanted_seen := false      # the wanted level went above 0 (not_wanted)
var challenges: Array = []    # armed: [{"kind", "value", "flag", "label", "reward", "t0"}]
var boats := {}               # mission boat id -> node
var _restore: Array = []      # step indices to re-make once the world is ready (after a retry or resume)
var _restore_inside := ""
var _restore_boat := ""
var _restore_on := false
var _ghost_ids := {}
var _crews_used := {}
var _switch_used := false
var _stealth_used := false
var _saved := {}              # module fields changed for the mission (weapons.enabled, police.enabled, fists_only)
var _prompts: Array[int] = [] # interact prompts made by the current step
var _marks: Array[String] = []
var _hooked := {}
var _tok := 0
var _restoring := false

static var _mk_cache := {}   # "interior|marker" -> Vector3, looked up at load time (no game needed)


func _init(engine = null) -> void:
	m = engine


# =============================================================================================== loading

## An interior marker's world position without a game: an Interiors node outside the tree, freed at once.
static func _marker(id: String, name: String) -> Vector3:
	var k := id + "|" + name
	if not _mk_cache.has(k):
		var ih: Node = Interiors.new()
		_mk_cache[k] = ih.marker(id, name)
		ih.free()
	return _mk_cache[k]


## Fill in the x, z (and y for points inside an interior) a step leaves out: interior doors and markers, climb
## surfaces, the end of a route or a path, the right object of a search. Returns errors.
static func resolve_step(s: Dictionary) -> PackedStringArray:
	var e := PackedStringArray()
	var t := str(s.get("type", ""))
	var iid := str(s.get("interior", s.get("inside", "")))
	if t in ["exit_interior", "take_object", "use_object", "set_clocks"] and iid == "" and t == "set_clocks":
		iid = "havisham"
		s["interior"] = iid
	if t in ["exit_interior", "take_object", "use_object", "set_clocks"]:
		if not Interiors.DEFS.has(iid):
			e.append("%s: no interior '%s'" % [t, iid])
			return e
		s["inside"] = iid
		if not s.has("marker"):
			match t:
				"exit_interior":
					var pn := str(s.get("portal", ""))
					if pn == "" or not Interiors.DEFS[iid].portals.has(pn):
						pn = str(Interiors.DEFS[iid].portals.keys()[0])
					s["marker"] = "door_" + pn
				"take_object", "use_object":
					s["marker"] = str(s.get("object", ""))
				"set_clocks":
					s["marker"] = "at_clock_hall"
	if t == "enter_interior":
		if not Interiors.DEFS.has(iid):
			e.append("enter_interior: no interior '%s'" % iid)
			return e
		if not (s.has("x") and s.has("z")):
			var ps: Dictionary = Interiors.DEFS[iid].portals
			var pn := str(s.get("portal", ""))
			var o: Vector2 = (ps[pn] if ps.has(pn) else ps.values()[0]).out
			s["x"] = o.x
			s["z"] = o.y
	# any step with a marker inside (or outside) an interior
	if s.has("marker") and not (s.has("x") and s.has("z")):
		var mid := str(s.get("inside", s.get("interior", "")))
		if not Interiors.DEFS.has(mid):
			e.append("%s: marker '%s' needs an interior" % [t, s.marker])
		else:
			var p: Vector3 = _marker(mid, str(s.marker))
			if not p.is_finite():
				e.append("%s: no marker '%s' in %s" % [t, s.marker, mid])
			else:
				s["x"] = snappedf(p.x, 0.01)
				s["z"] = snappedf(p.z, 0.01)
				if p.y > Interiors.POCKET_Y - 100.0:
					s["y"] = snappedf(p.y, 0.01)
	match t:
		"climb_to":
			if not (s.has("x") and s.has("z")):
				var id := str(s.get("surface", ""))
				var q := Vector2.INF
				if id == "waghorn":
					q = Climb.STATUE_C + Vector2(0.0, 2.15)
				elif Climb.CASTLE_WALLS.has(id):
					q = Climb.CASTLE_WALLS[id][0]
				if q == Vector2.INF:
					e.append("climb_to: surface '%s' needs x, z" % id)
				else:
					s["x"] = q.x
					s["z"] = q.y
		"follow_unseen", "ghost_lead":
			if not (s.has("x") and s.has("z")) and s.get("route") is Array and not (s.route as Array).is_empty():
				var last = s.route[s.route.size() - 1]
				var q3 := _point3(last, str(s.get("interior", "")), true)
				if not q3.is_finite():
					e.append("%s: the route's last point is not a place" % t)
				else:
					s["x"] = q3.x
					s["z"] = q3.z
		"chase":
			var tg = s.get("target", {})
			if str(s.get("mode", "")) in ["follow", "catch"] and tg is Dictionary and tg.get("path") is Array \
					and (tg.path as Array).size() >= 2 and not (s.has("x") and s.has("z")):
				var lp = tg.path[tg.path.size() - 1]
				s["x"] = float(lp[0])
				s["z"] = float(lp[lp.size() - 1])
		"search_objects":
			if s.get("objects") is Array:
				for o in s.objects:
					if o is Dictionary and o.has("marker") and not (o.has("x") and o.has("z")):
						var oid := str(o.get("interior", s.get("interior", "")))
						if Interiors.DEFS.has(oid):
							var p2: Vector3 = _marker(oid, str(o.marker))
							if p2.is_finite():
								o["x"] = snappedf(p2.x, 0.01)
								o["z"] = snappedf(p2.z, 0.01)
								o["y"] = snappedf(p2.y, 0.01)
				if s.has("interior") and not s.has("inside"):
					s["inside"] = str(s.interior)
				var r = s.get("right", 0)
				var k: int = int(r) if typeof(r) in [TYPE_INT, TYPE_FLOAT] else 0
				if not (s.has("x") and s.has("z")) and k >= 0 and k < (s.objects as Array).size() and s.objects[k] is Dictionary \
						and s.objects[k].has("x"):
					s["x"] = float(s.objects[k].x)
					s["z"] = float(s.objects[k].z)
		"loot":
			if s.get("items") is Array:
				for it in s.items:
					if it is Dictionary and it.has("object") and not (it.has("x") and it.has("z")):
						var lid := str(it.get("interior", s.get("interior", "")))
						if Interiors.DEFS.has(lid):
							var p3: Vector3 = _marker(lid, str(it.object))
							if p3.is_finite():
								it["x"] = snappedf(p3.x, 0.01)
								it["z"] = snappedf(p3.z, 0.01)
								it["y"] = snappedf(p3.y, 0.01)
			if str(s.get("at", "")) == "" and not (s.has("x") and s.has("z")) and s.has("van_marker"):
				var vid := str(s.get("interior", ""))
				if Interiors.DEFS.has(vid):
					var pv: Vector3 = _marker(vid, str(s.van_marker))
					if pv.is_finite():
						s["x"] = snappedf(pv.x, 0.01)
						s["z"] = snappedf(pv.z, 0.01)
	return e


## A route point: [x, z], [x, y, z], or an interior marker name (with `interior`). Vector3(INF, ...) if none.
static func _point3(p, interior: String, no_height := false) -> Vector3:
	if p is Vector3:
		return p
	if p is Array and (p as Array).size() >= 3:
		return Vector3(float(p[0]), float(p[1]), float(p[2]))
	if p is Array and (p as Array).size() == 2:
		var x := float(p[0])
		var z := float(p[1])
		return Vector3(x, 0.0 if no_height else Terrain.ground(x, z), z)
	if p is String and Interiors.DEFS.has(interior):
		return _marker(interior, p)
	return Vector3(INF, INF, INF)


## Structure checks for the story-system steps (called from Missions.validate). carried: flag -> count.
static func validate_step(t: String, s: Dictionary, i: int, e: PackedStringArray, carried: Dictionary) -> void:
	var pre := "step %d (%s): " % [i, t]
	match t:
		"enter_interior", "exit_interior", "interior_set", "take_object", "use_object":
			if not Interiors.DEFS.has(str(s.get("interior", ""))):
				e.append(pre + "interior must be one of " + ", ".join(Interiors.DEFS.keys()))
			if t in ["take_object", "use_object"] and str(s.get("object", "")) == "":
				e.append(pre + "needs object")
			if t == "take_object" and s.has("flag"):
				carried[s.flag] = int(carried.get(s.flag, 0)) + int(s.get("count", 1))
		"set_clocks":
			if s.has("interior") and not Interiors.DEFS.has(str(s.interior)):
				e.append(pre + "unknown interior")
		"spawn_boat":
			if not (s.has("id") and s.has("x") and s.has("z")):
				e.append(pre + "needs id, x, z")
			if not BoatModel.STYLES.has(str(s.get("style", "launch"))):
				e.append(pre + "style must be one of " + ", ".join(BoatModel.STYLES.keys()))
			if s.get("ai") is Dictionary and not (str(s.ai.get("mode", "follow")) in BOAT_AI):
				e.append(pre + "ai.mode must be follow, ram or goto")
		"remove_boat":
			if not s.has("id"): e.append(pre + "needs id")
		"stealth_zone":
			if not (s.get("guards") is Array) or (s.guards as Array).is_empty():
				e.append(pre + "needs guards (a list)")
			else:
				for g in s.guards:
					if not (g is Dictionary) or not (g.get("route") is Array) or (g.route as Array).is_empty():
						e.append(pre + "every guard needs a route")
						break
			if not (str(s.get("response", "fail")) in RESPONSES):
				e.append(pre + "response must be fail, police, rivals or none")
		"follow_unseen":
			if not (s.get("route") is Array) or (s.route as Array).size() < 2:
				e.append(pre + "needs a route of 2+ points")
		"ghost":
			var d := str(s.get("do", ""))
			if not (d in GHOST_DO):
				e.append(pre + "do must be one of " + ", ".join(GHOST_DO))
			if d != "passenger" and not s.has("id"):
				e.append(pre + "needs id")
			if d == "spawn" and (not (str(s.get("kind", "")) in GHOST_KINDS) or not (s.has("x") and s.has("z"))):
				e.append(pre + "spawn needs kind (lady, soldier, boy, hitchhiker), x, z")
			if d in ["walk", "lead"] and (not (s.get("route") is Array) or (s.route as Array).size() < 2):
				e.append(pre + d + " needs a route of 2+ points")
			if d in ["say", "passenger"] and str(s.get("text", "")) == "":
				e.append(pre + d + " needs text")
		"ghost_lead":
			if not s.has("id") or not (str(s.get("kind", "")) in GHOST_KINDS):
				e.append(pre + "needs id and kind")
			if not (s.get("route") is Array) or (s.route as Array).size() < 2:
				e.append(pre + "needs a route of 2+ points")
		"photo":
			if not (s.has("spot") and s.has("x") and s.has("z")):
				e.append(pre + "needs spot, x, z")
		"spawn_crew", "survive_waves":
			if Crews.crew_key(str(s.get("crew", ""))) == "":
				e.append(pre + "unknown crew '%s'" % s.get("crew", ""))
			if not (s.has("x") and s.has("z")):
				e.append(pre + "needs x, z")
			if t == "survive_waves" and (not (s.get("waves") is Array) or (s.waves as Array).is_empty()):
				e.append(pre + "needs waves (sizes)")
			if t == "spawn_crew" and not (s.get("waves") is Array) and int(s.get("count", 0)) <= 0 \
					and not (s.get("members") is Array):
				e.append(pre + "needs count > 0, waves or members")
		"defeat_crew":
			if Crews.crew_key(str(s.get("crew", ""))) == "":
				e.append(pre + "unknown crew '%s'" % s.get("crew", ""))
		"clear_crew":
			if s.has("crew") and Crews.crew_key(str(s.crew)) == "":
				e.append(pre + "unknown crew")
		"crew_action":
			var d2 := str(s.get("do", ""))
			if not (d2 in CREW_ACTIONS):
				e.append(pre + "do must be one of " + ", ".join(CREW_ACTIONS))
			if d2 in ["escort", "block_road", "post"] and not (s.has("x") and s.has("z")):
				e.append(pre + d2 + " needs x, z")
			if d2 in ["escort", "ally", "post"] and Crews.crew_key(str(s.get("crew", ""))) == "":
				e.append(pre + d2 + " needs a known crew")
			if d2 == "escort" and not (s.get("cast") is Array):
				e.append(pre + "escort needs cast (a list of cast ids)")
			if d2 == "ally" and Crews.crew_key(str(s.get("other", ""))) == "":
				e.append(pre + "ally needs other (a known crew)")
		"switch_character":
			for k in ["a", "b"]:
				var sl = s.get(k)
				if not (sl is Dictionary) or not sl.has("id") or not (str(sl.get("kind", "")) in ["foot", "car"]):
					e.append(pre + "%s needs id and kind (foot or car)" % k)
		"switch_to":
			if not s.has("id"): e.append(pre + "needs id")
		"climb_to":
			if str(s.get("surface", "")) == "": e.append(pre + "needs surface")
		"search_objects":
			var objs = s.get("objects")
			if not (objs is Array) or (objs as Array).size() < 2:
				e.append(pre + "needs objects (2 or more)")
			else:
				for o in objs:
					if not (o is Dictionary) or not (o.has("x") and o.has("z")):
						e.append(pre + "every object needs x, z (or marker with interior)")
						break
				var r = s.get("right", 0)
				if not (str(r) == "random" or (typeof(r) in [TYPE_INT, TYPE_FLOAT] and int(r) >= 0 and int(r) < (objs as Array).size())):
					e.append(pre + "right must be an object index or \"random\"")
			if not s.has("flag"):
				e.append(pre + "needs flag")
			else:
				carried[s.flag] = int(carried.get(s.flag, 0)) + int(s.get("count", 1))
			if s.has("kind") and not (s.kind in ["bag", "hands"]):
				e.append(pre + "kind must be bag or hands")
		"loot":
			var items = s.get("items")
			if not (items is Array) or (items as Array).is_empty():
				e.append(pre + "needs items")
			else:
				for it in items:
					if not (it is Dictionary) or not (it.has("x") and it.has("z")):
						e.append(pre + "every item needs x, z (or object with interior)")
						break
				if int(s.get("required", (items as Array).size())) > (items as Array).size() or int(s.get("required", 1)) < 1:
					e.append(pre + "required must be 1..items")
			if str(s.get("at", "")) != "car" and not (s.has("x") and s.has("z")):
				e.append(pre + "needs at: \"car\" or x, z (where the vehicle is loaded)")
		"chase":
			var md := str(s.get("mode", ""))
			if not (md in CHASE_MODES):
				e.append(pre + "mode must be follow, catch or escape")
			elif md in ["follow", "catch"]:
				var tg = s.get("target")
				if not (tg is Dictionary) or not (tg.get("path") is Array) or (tg.path as Array).size() < 2 \
						or float(tg.get("speed", 0.0)) <= 0.0:
					e.append(pre + "target needs a path of 2+ [x, z] points and speed > 0")
			else:
				var by := str(s.get("by", ""))
				if not (by in CHASE_BY):
					e.append(pre + "escape needs by: police, crew or boat")
				elif by == "crew" and Crews.crew_key(str(s.get("crew", ""))) == "":
					e.append(pre + "escape by crew needs a known crew")
				elif by == "boat" and not (s.get("from") is Array):
					e.append(pre + "escape by boat needs from [x, z]")
		"wanted":
			if not s.has("level") and not s.has("police"):
				e.append(pre + "needs level and/or police")
			elif s.has("level") and (int(s.level) < 0 or int(s.level) > 5):
				e.append(pre + "level 0..5")
		"lose_police":
			for k in ["head_start", "grace", "tire"]:
				if s.has(k) and float(s[k]) <= 0.0:
					e.append(pre + k + " must be over 0 seconds")
			if s.has("max_level") and (int(s.max_level) < 1 or int(s.max_level) > 5):
				e.append(pre + "max_level 1..5")
		"challenge":
			validate_challenge(s, pre, e)


static func validate_challenge(c: Dictionary, pre: String, e: PackedStringArray) -> void:
	var k := str(c.get("kind", ""))
	if not (k in CHALLENGES):
		e.append(pre + "challenge kind must be one of " + ", ".join(CHALLENGES))
	elif k == "take_over" and (not c.has("flag") or not c.has("value")):
		e.append(pre + "take_over needs flag and value")
	elif k == "under_time" and float(c.get("value", 0.0)) <= 0.0:
		e.append(pre + "under_time needs value (seconds) > 0")


# =============================================================================================== world

func _game() -> Node:
	if m == null or m.game == null or not is_instance_valid(m.game):
		return null
	return m.game


func _g(field: String) -> Object:
	var g := _game()
	if g == null:
		return null
	var n = g.get(field)
	if n is Object and is_instance_valid(n):
		return n
	return null


## True when people and vehicles can be put in the world (no load-screen spawn running, the player seated).
func world_ready() -> bool:
	var g := _game()
	if g == null:
		return true
	return g.get("waiting_spawn") != true and (m._pending_seat as Array).is_empty()


func inside() -> String:
	var ints = _g("interiors")
	if ints != null:
		return str(ints.is_inside())
	return m.sim_inside if _game() == null else ""


## In an aircraft (scripts/air.gd): neither the car nor the boat a step asks for.
func in_aircraft() -> bool:
	var air = m.game.get("air") if m.game != null else null
	return air != null and air.flying()


func in_boat() -> bool:
	if _game() == null:
		return m.sim_in_boat
	var ce = _g("car_entry")
	return ce != null and ce.has_method("in_boat") and ce.in_boat()


## The controlled crew member's id while the switch is set up, else "".
func controlled_as() -> String:
	if _game() == null:
		return m.sim_as
	var cs = _g("crew_switch")
	if cs != null and int(cs.controlled()) >= 0:
		return str(cs.controlled_id())
	return ""


func _flash(t: String) -> void:
	if m.ui and t != "":
		m.ui.flash(t)


func _hook(obj: Object, sig: String, cb: Callable) -> void:
	if obj == null or not obj.has_signal(sig):
		return
	var key := "%d:%s" % [obj.get_instance_id(), sig]
	if _hooked.has(key) and obj.is_connected(sig, cb):
		return
	obj.connect(sig, cb)
	_hooked[key] = true


# =============================================================================================== a mission

func begin(mission: Dictionary) -> void:
	spans.clear()
	st = {}
	alarms = 0
	wanted_seen = false
	challenges.clear()
	_restore.clear()
	_restore_on = false
	var c = mission.get("challenge")
	if c is Dictionary:
		_arm(c)
	elif c is Array:
		for x in c:
			if x is Dictionary:
				_arm(x)
	if bool(mission.get("fists_only", false)):
		_fists_only(true)


func _arm(c: Dictionary) -> void:
	var a := c.duplicate(true)
	a["t0"] = m.mission_t
	challenges.append(a)


func _fists_only(on: bool) -> void:
	var cr = _g("crews")
	if cr != null:
		if on and not _saved.has("fists"):
			_saved["fists"] = bool(cr.fists_only)
		cr.fists_only = on if on else bool(_saved.get("fists", false))
	var w = _g("weapons")
	if w != null:
		if on and not _saved.has("weapons"):
			_saved["weapons"] = bool(w.enabled)
		w.enabled = (not on) if on else bool(_saved.get("weapons", true))
	if not on:
		_saved.erase("fists")
		_saved.erase("weapons")


## What a checkpoint keeps (also written into save.resume["sys"]).
func snapshot() -> Dictionary:
	var chal: Array = []
	for c in challenges:
		chal.append(c.duplicate(true))
	return {"spans": spans.duplicate(), "inside": inside(), "alarms": alarms, "wanted_seen": wanted_seen,
		"chal": chal}


## A retry or a resume: take down what the failed attempt left, and re-make the checkpoint's world when ready.
func on_retry(snap: Dictionary, boat_id := "") -> void:
	_teardown(false)
	var ints = _g("interiors")
	if ints != null and str(ints.is_inside()) != "":
		ints.abort()
	spans = {}
	var sp = snap.get("spans", {})
	if sp is Dictionary:
		for k in sp:
			spans[str(k)] = int(sp[k])
	alarms = int(snap.get("alarms", 0))
	wanted_seen = bool(snap.get("wanted_seen", false))
	challenges.clear()
	for c in snap.get("chal", []):
		if c is Dictionary:
			challenges.append(c.duplicate(true))
	_restore = []
	for k in spans:
		if not (int(spans[k]) in _restore):
			_restore.append(int(spans[k]))
	_restore.sort()
	_restore_inside = str(snap.get("inside", ""))
	_restore_boat = boat_id
	_restore_on = not _restore.is_empty() or _restore_inside != "" or _restore_boat != ""
	if _game() == null:
		m.sim_inside = _restore_inside


func restore_pending() -> bool:
	return _restore_on


## Re-make the spans' world (guards, ghosts, crews, the switch, boats) and go back inside an interior.
func apply_restore() -> void:
	if not _restore_on:
		return
	_restore_on = false
	var keep := spans.duplicate()
	_restoring = true
	for i in _restore:
		if i >= 0 and i < m.active.steps.size():
			_world_step(m.active.steps[i], i)
	_restoring = false
	spans = keep
	_restore.clear()
	if _restore_inside != "":
		var ints = _g("interiors")
		if ints != null:
			ints.enter(_restore_inside)
		elif _game() == null:
			m.sim_inside = _restore_inside
	if _restore_boat != "":
		var b = boats.get(_restore_boat)
		var ce = _g("car_entry")
		if b != null and is_instance_valid(b) and ce != null and ce.has_method("start_in_boat"):
			ce.start_in_boat(b)
		elif _game() == null:
			m.sim_in_boat = true
	_restore_inside = ""
	_restore_boat = ""


func on_fail() -> void:
	_end_step()
	_teardown(false)


## Pass or give up: everything the mission put in the world goes (the boat the player is in stays).
func cleanup() -> void:
	_end_step()
	_teardown(true)
	spans.clear()
	challenges.clear()
	_restore.clear()
	_restore_on = false
	alarms = 0
	if _saved.has("fists") or _saved.has("weapons"):
		_fists_only(false)
	var po = _g("police")
	if po != null and _saved.has("police"):
		po.enabled = bool(_saved.police)
	_saved.erase("police")


func _teardown(keep_player_boat: bool) -> void:
	_tok += 1
	var stl = _g("stealth")
	if stl != null and _stealth_used:
		stl.end()
	_stealth_used = false
	var gh = _g("ghosts")
	if gh != null:
		for id in _ghost_ids:
			if gh.exists(id):
				gh.remove(id)
	_ghost_ids.clear()
	var cr = _g("crews")
	if cr != null:
		for c in _crews_used:
			cr.clear(c)
	_crews_used.clear()
	var cs = _g("crew_switch")
	if cs != null and _switch_used:
		cs.clear()
	_switch_used = false
	var ce = _g("car_entry")
	var mine = ce.get("vehicle") if ce != null else null
	for id in boats.keys():
		var b = boats[id]
		if b == null or not is_instance_valid(b):
			boats.erase(id)
			continue
		if b == mine and ce.has_method("in_boat") and ce.in_boat():
			if keep_player_boat:
				b.auto_input = false
				continue
			ce.start_in_car()
		_free_boat(b)
		boats.erase(id)


func _free_boat(b: Node) -> void:
	var g := _game()
	if g != null and g.get("boats") is Array:
		(g.boats as Array).erase(b)
	b.queue_free()


# =============================================================================================== steps

func handles(t: String) -> bool:
	return t in TYPES


## A step starts. NEXT: done at once (the engine moves on); BLOCK: it runs until run() says it is done.
func enter(s: Dictionary, i: int) -> int:
	_end_step()
	st = {"i": i, "t": 0.0, "held": 0.0, "done": false}
	var t := str(s.type)
	match t:
		"spawn_boat", "stealth_zone", "ghost", "spawn_crew", "switch_character", "interior_set":
			_world_step(s, i)
			return NEXT
		"crew_action":
			_world_step(s, i)
			return NEXT
		"remove_boat":
			var b = boats.get(str(s.id))
			spans.erase("boat:" + str(s.id))
			if b != null and is_instance_valid(b):
				var ce = _g("car_entry")
				if ce != null and ce.get("vehicle") == b and ce.in_boat():
					push_warning("missions: remove_boat %s: the player is in it; left in place" % s.id)
				else:
					_free_boat(b)
					boats.erase(str(s.id))
			return NEXT
		"stealth_end":
			var stl = _g("stealth")
			if stl != null:
				stl.end()
			spans.erase("stealth")
			return NEXT
		"clear_crew":
			var key := Crews.crew_key(str(s.get("crew", ""))) if s.has("crew") else ""
			var cr = _g("crews")
			if cr != null:
				cr.clear(key)
			for k in spans.keys():
				if str(k).begins_with("crew:" + key) or (key == "" and str(k).begins_with("crew")):
					spans.erase(k)
			return NEXT
		"switch_to":
			if _try_switch(str(s.id)):
				return NEXT
			return BLOCK
		"switch_end":
			var cs = _g("crew_switch")
			if cs != null:
				cs.clear()
			_switch_used = false
			spans.erase("switch")
			if _game() == null:
				m.sim_as = ""
			return NEXT
		"wanted":
			var w = _g("wanted")
			if s.has("level"):
				if w != null:
					w.set_level(int(s.level))
				elif _game() == null:
					m.sim_wanted = int(s.level)
				if int(s.level) > 0:
					wanted_seen = true
			if s.has("police"):
				var po = _g("police")
				if po != null:
					if not _saved.has("police"):
						_saved["police"] = bool(po.enabled)
					po.enabled = bool(s.police)
			return NEXT
		"challenge":
			_arm(s)
			return NEXT
		"lose_police":
			m._set_objective(str(s.get("label", "Lose the police")))
			_ease_begin(s)
			return BLOCK
		"defeat_crew":
			m._set_objective(str(s.get("label", "Beat them")))
			_escape_marker(s)
			return BLOCK
		"survive_waves":
			var cr2 = _g("crews")
			var key2 := Crews.crew_key(str(s.crew))
			if cr2 != null:
				cr2.spawn_waves(key2, s.waves, _pos3(s), str(s.get("mode", "")), _crew_opts(s))
				_crews_used[key2] = true
			elif _game() == null:
				m.sim_crews[key2] = true
			m._set_objective(str(s.get("label", "Hold them off")))
			_escape_marker(s)
			return BLOCK
		"loot":
			_loot_begin(s)
			return BLOCK
		"chase":
			_chase_begin(s)
			return BLOCK
	# goal steps
	var g: Dictionary = s
	match t:
		"set_clocks":
			g = s.duplicate()
		"follow_unseen", "ghost_lead", "search_objects":
			g = s.duplicate()
	m._set_goal(g)
	match t:
		"follow_unseen":
			var stl2 = _g("stealth")
			if stl2 != null:
				var d := s.duplicate(true)
				d["route"] = _route3(s.route, str(s.get("interior", "")))
				stl2.follow_begin(d)
				_stealth_used = true
				_hook(stl2, "follow_finished", _on_follow_finished)
				st["live"] = true
		"ghost_lead":
			var gh = _g("ghosts")
			if gh != null:
				var r := _route3(s.route, str(s.get("interior", "")))
				if not gh.exists(str(s.id)):
					var y0 := atan2(r[0].x - r[1].x, r[0].z - r[1].z) if r.size() > 1 else 0.0
					gh.spawn(str(s.id), str(s.kind), r[0], y0, {"look": s.get("look", {})})
				_ghost_ids[str(s.id)] = true
				gh.lead(str(s.id), r, s)
				_hook(gh, "arrived", _on_ghost_arrived)
				st["live"] = true
		"photo":
			var gh2 = _g("ghosts")
			if gh2 != null:
				var y := float(s.y) if s.has("y") else Terrain.ground(float(s.x), float(s.z)) + 1.2
				gh2.add_spot(str(s.spot), Vector3(float(s.x), y, float(s.z)), str(s.get("label", "")), float(s.get("max_dist", 60.0)))
				st["photo_spot"] = str(s.spot)
				gh2.photographed.erase(str(s.spot))      # Continue, a retry or the job again: the photo is wanted again
				_hook(gh2, "photo_taken", _on_photo)
				st["live"] = true
		"take_object", "use_object":
			var ints = _g("interiors")
			if ints != null:
				_hook(ints, "object_taken", _on_object_taken)
				_hook(ints, "object_used", _on_object_used)
				st["live"] = true
				if t == "take_object" and _taken(ints, str(s.interior), str(s.object)):
					st.done = true          # taken before (a retry): the flag still counts
		"set_clocks", "enter_interior", "exit_interior":
			if _g("interiors") != null:
				st["live"] = true
		"climb_to":
			var cl = _g("climb")
			if cl != null:
				_hook(cl, "climbed", _on_climbed)
				_hook(cl, "climbed_down", _on_climbed_down)
				st["live"] = true
				if not bool(s.get("down", false)) and cl.is_on(str(s.surface)):
					st.done = true
		"search_objects":
			_search_begin(s)
	return BLOCK


## Five times a second while the step runs. True when it is done (the engine completes the goal / moves on).
func run(s: Dictionary, dt: float) -> bool:
	st.t = float(st.get("t", 0.0)) + dt
	var t := str(s.type)
	var done := false
	match t:
		"switch_to":
			done = _try_switch(str(s.id)) or float(st.t) > 5.0
		"lose_police":
			var w = _g("wanted")
			done = (w == null and _game() != null) or (w != null and int(w.level) == 0) or (_game() == null and m.sim_wanted == 0)
			if _game() == null:
				m.sim_wanted = 0
				done = true
			if not done: _ease_run(s, dt)
		"defeat_crew", "survive_waves":
			done = _crew_done(s)
		"loot":
			done = _loot_run(s)
		"chase":
			done = _chase_run(s, dt)
		"enter_interior":
			if st.get("live", false):
				var ints = _g("interiors")
				if str(ints.is_inside()) == str(s.interior):
					done = true
				elif bool(s.get("auto", false)) and m._goal_met(m.goal):
					ints.enter(str(s.interior), str(s.get("portal", "")))
			elif _arrived():
				m.sim_inside = str(s.interior)
				done = true
		"exit_interior":
			if st.get("live", false):
				done = str(_g("interiors").is_inside()) == "" and float(st.t) > 0.0
			elif _arrived():
				m.sim_inside = ""
				done = true
		"set_clocks":
			if st.get("live", false):
				var ints2 = _g("interiors")
				var id := str(s.interior)
				var total := int(ints2.clocks_total(id))
				done = total > 0 and int(ints2.clocks_running(id)) >= total
				if not done:
					_clock_goal(ints2, id)
			else:
				done = _arrived()
		"follow_unseen", "ghost_lead", "photo", "take_object", "use_object", "climb_to":
			if st.get("live", false):
				done = bool(st.done)
				if not done:
					_track_goal(s)
			else:
				done = bool(st.done) or _arrived()
		"search_objects":
			done = bool(st.done) if st.get("live", false) else _arrived()
		_:
			done = bool(st.get("done", false)) or _arrived()
	if done:
		_finish_step(s)
	return done


## Every frame while running (in the game only): smooth motion for a chase target.
func frame(dt: float) -> void:
	if st.get("chase_live", false):
		_chase_move(dt)


## Five times a second while a mission runs (before the step): stand-ins for the world in the play-tester, the
## wanted level for not_wanted, pursuers locking on to the player's current vehicle.
func tick(_dt: float) -> void:
	var w = _g("wanted")
	if w != null and int(w.level) > 0:
		wanted_seen = true
	if _game() == null:
		if m.sim_wanted > 0:
			wanted_seen = true
		if m.sim_alarm:
			m.sim_alarm = false
			if spans.has("stealth"):
				alarms += 1
				var zs: Dictionary = m.active.steps[int(spans.stealth)]
				match str(zs.get("response", "fail")):
					"fail":
						m.fail(str(zs.get("fail_text", "You were seen.")))
					"police":
						m.sim_wanted = maxi(m.sim_wanted, int(zs.get("police_level", 2)))
						wanted_seen = true
		if m.sim_follow_lost and m.state == "running" and m.step_i >= 0 and str(m.active.steps[m.step_i].type) == "follow_unseen":
			m.sim_follow_lost = false
			m.fail(str(m.active.steps[m.step_i].get("lost_text", "You lost them.")))
		return
	var ce = _g("car_entry")
	for id in boats:
		var b = boats[id]
		if b != null and is_instance_valid(b) and b.get_meta("ai_player", false) and ce != null:
			b.ai_target = ce.focus_node() if ce.has_method("focus_node") else _game().get("player")


# =============================================================================================== world steps

## Steps whose result outlives them (re-run on a retry): recorded in `spans`.
func _world_step(s: Dictionary, i: int) -> void:
	var t := str(s.type)
	match t:
		"spawn_boat":
			var id := str(s.id)
			spans["boat:" + id] = i
			var old = boats.get(id)
			if old != null and is_instance_valid(old):
				_free_boat(old)
			boats.erase(id)
			var g := _game()
			if g != null and g.has_method("spawn_boat"):
				var b = g.spawn_boat(str(s.get("style", "launch")), Vector3(float(s.x), 0.0, float(s.z)),
					deg_to_rad(float(s.get("heading", 0.0))))
				if b != null:
					b.set_meta("mission_id", id)
					boats[id] = b
					_boat_ai(b, s.get("ai", {}))
		"stealth_zone":
			spans["stealth"] = i
			var stl = _g("stealth")
			if stl != null:
				stl.begin(_stealth_def(s))
				_stealth_used = true
				_hook(stl, "alarm", _on_alarm)
		"ghost":
			_ghost_step(s, i)
		"spawn_crew":
			var key := Crews.crew_key(str(s.crew))
			spans["crew:%s:%d" % [key, i]] = i
			var cr = _g("crews")
			if cr != null:
				if s.get("waves") is Array:
					cr.spawn_waves(key, s.waves, _pos3(s), str(s.get("mode", "")), _crew_opts(s))
				elif s.get("members") is Array and int(s.get("count", 0)) <= 0:
					for cid in s.members:
						cr.spawn_member(key, str(cid), _pos3(s), str(s.get("mode", "")), _crew_opts(s))
				else:
					cr.spawn_crew(key, int(s.get("count", 1)), _pos3(s), str(s.get("mode", "")), _crew_opts(s))
				_crews_used[key] = true
			elif _game() == null:
				m.sim_crews[key] = true
		"crew_action":
			var cr2 = _g("crews")
			var d := str(s.do)
			if d in ["block_road", "ally", "fists_only"]:
				spans["crewact:%d" % i] = i
			if d == "fists_only":
				_fists_only(bool(s.get("on", true)))
			elif cr2 != null:
				match d:
					"escort":
						var ids: Array = []
						for c in s.cast:
							ids.append(str(c))
						cr2.escort(Crews.crew_key(str(s.crew)), ids, _pos3(s), float(s.get("speed", 1.1)))
					"block_road":
						cr2.block_road(_pos3(s), deg_to_rad(float(s.get("heading", 0.0))),
							Crews.crew_key(str(s.get("stop_crew", ""))) if s.has("stop_crew") else "", str(s.get("style", "van")))
						_crews_used["gate_lads"] = true
					"ally":
						cr2.set_allied(Crews.crew_key(str(s.crew)), Crews.crew_key(str(s.other)), bool(s.get("allied", true)))
					"post":
						cr2.set_post(Crews.crew_key(str(s.crew)), _pos3(s))
		"switch_character":
			spans["switch"] = i
			var cs = _g("crew_switch")
			if cs != null:
				cs.setup(_slot(s.a), _slot(s.b), _game())
				_switch_used = true
			elif _game() == null:
				m.sim_as = str(s.a.id)
		"interior_set":
			if s.has("door") or s.has("portal") or s.has("clocks") or s.has("open_safe"):
				spans["intset:%d" % i] = i
			var ints = _g("interiors")
			if ints == null:
				return
			var iid := str(s.interior)
			if bool(s.get("reset", false)) and not _restoring:
				ints.reset_state(iid)
			if s.has("door"):
				if s.has("locked"):
					ints.set_door_locked(iid, str(s.door), bool(s.locked))
				if s.has("open"):
					ints.open_door(iid, str(s.door), bool(s.open))
			if s.has("portal"):
				ints.set_portal_enabled(iid, str(s.portal), bool(s.get("enabled", true)))
			if str(s.get("clocks", "")) == "all":
				for n in ints.marker_names(iid):
					if str(n).begins_with("clock_"):
						ints.start_clock(iid, str(n))
			if bool(s.get("open_safe", false)):
				ints.open_safe(iid)


func _ghost_step(s: Dictionary, i: int) -> void:
	var d := str(s.do)
	var id := str(s.get("id", "hitchhiker"))
	var gh = _g("ghosts")
	match d:
		"spawn":
			spans["ghost:" + id] = i
			_ghost_ids[id] = true
			if gh != null:
				gh.spawn(id, str(s.kind), _pos3(s), deg_to_rad(float(s.get("heading", 0.0))),
					{"look": s.get("look", {}), "keep": bool(s.get("keep", false))})
		"walk":
			spans["ghostwalk:" + id] = i
			if gh != null:
				gh.walk_route(id, _route3(s.route, str(s.get("interior", ""))), s)
		"lead":
			spans["ghostwalk:" + id] = i
			if gh != null:
				gh.lead(id, _route3(s.route, str(s.get("interior", ""))), s)
		"passenger":
			if gh != null:
				_ghost_ids[id] = true
				gh.ride_passenger(id, str(s.text), s)
			else:
				m._queue_sub(str(s.get("speaker", "Passenger")), str(s.text), float(s.get("line_secs", 3.0)))
		"say":
			if gh != null and gh.exists(id):
				gh.say(id, str(s.text), float(s.get("secs", 3.0)), str(s.get("speaker", "")))
			else:
				m._queue_sub(str(s.get("speaker", id)), str(s.text), float(s.get("secs", 3.0)))
		"vanish", "remove":
			spans.erase("ghost:" + id)
			spans.erase("ghostwalk:" + id)
			if gh != null and gh.exists(id):
				if d == "vanish":
					gh.vanish(id, float(s.get("secs", 1.5)))
				else:
					gh.remove(id)
			_ghost_ids.erase(id)


func _stealth_def(s: Dictionary) -> Dictionary:
	var d := s.duplicate(true)
	var iid := str(s.get("interior", ""))
	var gs: Array = []
	for g in s.get("guards", []):
		var gd: Dictionary = (g as Dictionary).duplicate(true)
		gd["route"] = _route3(g.get("route", []), str(g.get("interior", iid)))
		if iid != "" and not gd.has("snap_ground"):
			gd["snap_ground"] = true
		gs.append(gd)
	d["guards"] = gs
	return d


func _boat_ai(b: Node, ai) -> void:
	if not (ai is Dictionary) or (ai as Dictionary).is_empty():
		return
	b.auto_input = true
	b.ai_mode = str(ai.get("mode", "follow"))
	b.ai_gap = float(ai.get("gap", 9.0))
	b.ai_skill = float(ai.get("skill", 1.0))
	if ai.get("goal") is Array:
		b.ai_goal = Vector3(float(ai.goal[0]), 0.0, float(ai.goal[1]))
	var tg := str(ai.get("target", "player"))
	if tg == "player":
		b.set_meta("ai_player", true)
		var ce = _g("car_entry")
		b.ai_target = ce.focus_node() if ce != null and ce.has_method("focus_node") else _game().get("player")
	elif boats.has(tg) and is_instance_valid(boats[tg]):
		b.ai_target = boats[tg]


func _crew_opts(s: Dictionary) -> Dictionary:
	var o := {}
	for k in ["chase", "van_speed", "hp", "weapon", "accuracy", "next_at"]:
		if s.has(k):
			o[k] = s[k]
	if s.get("members") is Array:
		o["members"] = s.members
	for k in ["van_from", "post"]:
		if s.get(k) is Array and (s[k] as Array).size() >= 2:
			var a: Array = s[k]
			var x := float(a[0])
			var z := float(a[a.size() - 1])
			o[k] = Vector3(x, Terrain.ground(x, z), z)
	return o


func _slot(d: Dictionary) -> Dictionary:
	var o := {"id": str(d.id), "kind": str(d.kind)}
	if d.has("x") and d.has("z"):
		o["pos"] = Vector3(float(d.x), Terrain.ground(float(d.x), float(d.z)), float(d.z))
	if d.has("heading"):
		o["yaw"] = deg_to_rad(float(d.heading))
	if d.has("style"):
		o["style"] = str(d.style)
	if d.get("goal") is Array:
		o["goal"] = Vector3(float(d.goal[0]), 0.0, float(d.goal[1]))
	if d.get("look") is Dictionary:
		o["look"] = d.look
	return o


func _try_switch(id: String) -> bool:
	var cs = _g("crew_switch")
	if cs == null:
		if _game() == null:
			m.sim_as = id
		return true
	if str(cs.controlled_id()) == id:
		return true
	var slots: Array = cs.get("slots") if cs.get("slots") is Array else []
	for k in slots.size():
		if str(slots[k].get("id", "")) == id:
			return bool(cs.switch_to(k))
	return true


# =============================================================================================== goals

func _pos3(s: Dictionary, raw := false) -> Vector3:
	var x := float(s.get("x", 0.0))
	var z := float(s.get("z", 0.0))
	if s.has("y"):
		return Vector3(x, float(s.y), z)
	return Vector3(x, 0.0 if raw else Terrain.ground(x, z), z)


func _route3(route: Array, interior: String) -> Array:
	var out: Array = []
	for p in route:
		var q := _point3(p, interior)
		if q.is_finite():
			out.append(q)
	return out


## The engine's goal check with the step's "hold" seconds.
func _arrived() -> bool:
	if m.goal.is_empty():
		return true
	if m._goal_met(m.goal):
		st.held = float(st.get("held", 0.0)) + 0.2
		return float(st.held) + 0.001 >= float(m.goal.get("hold", 0.0))
	st.held = 0.0
	return false


## Move the goal marker onto a moving thing (the walker followed, the ghost leading).
func _track_goal(s: Dictionary) -> void:
	var n: Node3D = null
	match str(s.type):
		"follow_unseen":
			var stl = _g("stealth")
			if stl != null:
				n = stl.follow_target_node()
		"ghost_lead":
			var gh = _g("ghosts")
			if gh != null:
				n = gh.node(str(s.id))
	if n != null and is_instance_valid(n):
		_move_goal(n.global_position)


func _move_goal(p: Vector3) -> void:
	if m.goal.is_empty() or not m.markers.has("goal"):
		return
	m.goal["x"] = p.x
	m.goal["z"] = p.z
	if p.y > Interiors.POCKET_Y - 100.0:
		m.goal["y"] = p.y
	m.markers.goal.pos = Vector2(p.x, p.z)
	if m.goal.has("y"):
		m.markers.goal["y"] = float(m.goal.y)
	m._map_dirty = true


## Point the marker at the next clock that is not going yet.
func _clock_goal(ints, id: String) -> void:
	var st_d = ints.get("_state")
	var going: Dictionary = st_d[id].clocks if st_d is Dictionary and st_d.has(id) else {}
	for n in ints.marker_names(id):
		var nm := str(n)
		if nm.begins_with("clock_") and not going.has(nm):
			var p: Vector3 = ints.marker(id, "at_" + nm)
			if not p.is_finite():
				p = ints.marker(id, nm)
			if p.is_finite():
				_move_goal(p)
			return


func _taken(ints, id: String, obj: String) -> bool:
	var sd = ints.get("_state")
	return sd is Dictionary and sd.has(id) and (sd[id].taken as Dictionary).has(obj)


static func _item_of(obj: String) -> String:
	var kind := obj
	var us := obj.rfind("_")
	if us > 0 and obj.substr(us + 1).is_valid_int():
		kind = obj.substr(0, us)
	var k: Dictionary = Interiors.KINDS.get(kind, {})
	return str(k.get("item", ""))


func _on_object_taken(id: String, obj: String) -> void:
	var s := _cur()
	if s.is_empty() or str(s.type) != "take_object" or str(s.interior) != id or str(s.object) != obj:
		return
	var item := _item_of(obj)
	if item != "":
		m._carried_names.append(item)
	st.done = true


func _on_object_used(id: String, obj: String) -> void:
	var s := _cur()
	if s.is_empty() or str(s.type) != "use_object" or str(s.interior) != id or str(s.object) != obj:
		return
	if obj == "safe":
		var sd = _g("interiors").get("_state")
		if not (sd is Dictionary and bool(sd[id].get("safe_open", false))):
			return
	st.done = true


func _on_follow_finished() -> void:
	var s := _cur()
	if not s.is_empty() and str(s.type) == "follow_unseen":
		st.done = true


func _on_ghost_arrived(id: String) -> void:
	var s := _cur()
	if not s.is_empty() and str(s.type) == "ghost_lead" and str(s.id) == id:
		st.done = true


func _on_photo(spot: String, ok: bool, _reason: String) -> void:
	var s := _cur()
	if ok and not s.is_empty() and str(s.type) == "photo" and str(s.spot) == spot:
		st.done = true


func _on_climbed(id: String) -> void:
	var s := _cur()
	if not s.is_empty() and str(s.type) == "climb_to" and str(s.surface) == id and not bool(s.get("down", false)):
		st.done = true


func _on_climbed_down(id: String) -> void:
	var s := _cur()
	if not s.is_empty() and str(s.type) == "climb_to" and str(s.surface) == id and bool(s.get("down", false)):
		st.done = true


func _on_alarm(_pos: Vector3, _response: String) -> void:
	if m.state == "running":
		alarms += 1


## The step being played, or {}.
func _cur() -> Dictionary:
	if m.state != "running" or m.step_i < 0 or m.step_i >= m.active.steps.size() or int(st.get("i", -1)) != m.step_i:
		return {}
	return m.active.steps[m.step_i]


## A goal or blocking step is over (done, failed or the mission ended): flags, and take down what it made.
func _finish_step(s: Dictionary) -> void:
	match str(s.type):
		"take_object", "search_objects":
			# take_object always counts here; search_objects counted in _on_search when played with prompts
			if s.has("flag") and (str(s.type) == "take_object" or not st.get("live", false)):
				m.flags[str(s.flag)] = int(m.flags.get(str(s.flag), 0)) + int(s.get("count", 1))
		"defeat_crew", "survive_waves":
			var key := Crews.crew_key(str(s.crew))
			for k in spans.keys():
				if str(k).begins_with("crew:%s:" % key):
					spans.erase(k)
		"follow_unseen":
			if not bool(s.get("keep_walker", false)):
				var stl = _g("stealth")
				if stl != null:
					stl.follow_end()
	_end_step()


## Remove the current step's prompts, markers, spots and chase pieces.
func _end_step() -> void:
	var it = _g("interact")
	for p in _prompts:
		if it != null:
			it.remove(p)
	_prompts.clear()
	for k in _marks:
		m.markers.erase(k)
	if not _marks.is_empty():
		m._map_dirty = true
	_marks.clear()
	if st.get("photo_spot", "") != "":
		var gh = _g("ghosts")
		if gh != null:
			gh.remove_spot(str(st.photo_spot))
	if st.has("chase"):
		_chase_end()
	_ease_end()
	st = {}


## lose_police made easier for one mission (all optional): "head_start" s before the police come after him, "max_level" the
## wanted level cannot pass meanwhile, "grace" s of being chased before they can arrest him, "tire" s of it after which the level
## goes down by one.
func _ease_begin(s: Dictionary) -> void:
	var w = _g("wanted")
	if w == null or int(w.level) == 0:
		return
	if s.has("max_level"):
		st["ease_max"] = int(w.max_level)
		w.max_level = mini(int(w.max_level), int(s.max_level))
	var po = _g("police")
	if po != null and bool(po.enabled) and float(s.get("head_start", 0.0)) > 0.0:
		st["ease_held"] = true
		po.enabled = false
	if po != null and bool(po.can_bust) and float(s.get("grace", 0.0)) > 0.0:
		st["ease_grace"] = true
		po.can_bust = false


func _ease_run(s: Dictionary, dt: float) -> void:
	if st.get("ease_held", false) and float(st.t) >= float(s.head_start):
		st.erase("ease_held")
		_g("police").enabled = true
	var w = _g("wanted")
	if w == null or not w.engaged:
		return
	st["chased"] = float(st.get("chased", 0.0)) + dt
	if st.get("ease_grace", false) and float(st.chased) >= float(s.grace):
		st.erase("ease_grace")
		_g("police").can_bust = true
	st["tired"] = float(st.get("tired", 0.0)) + dt
	if s.has("tire") and float(st.tired) >= float(s.tire):
		st["tired"] = 0.0
		w.set_level(int(w.level) - 1)
		_flash("They're dropping back")


func _ease_end() -> void:
	if st.has("ease_held"):
		_g("police").enabled = true
	if st.has("ease_grace"):
		_g("police").can_bust = true
	if st.has("ease_max"):
		_g("wanted").max_level = int(st.ease_max)


# =============================================================================================== crews

func _escape_marker(s: Dictionary) -> void:
	if s.get("escape") is Dictionary and s.escape.has("x"):
		m.markers["escape"] = {"pos": Vector2(float(s.escape.x), float(s.escape.z)), "label": "Get away",
			"color": Color(0.6, 0.9, 1.0), "goal": false}
		_marks.append("escape")
		m._map_dirty = true


func _crew_done(s: Dictionary) -> bool:
	var key := Crews.crew_key(str(s.crew))
	if s.has("time") and float(st.t) >= float(s.time):
		return true
	if s.get("escape") is Dictionary:
		var e: Dictionary = s.escape
		if m._pos2().distance_to(Vector2(float(e.x), float(e.z))) > float(e.get("radius", 60.0)):
			if s.has("escaped_flag"):
				m.flags[str(s.escaped_flag)] = 1
			return true
	if _game() == null:
		return not bool(m.sim_crews_standing)
	var cr = _g("crews")
	if cr == null:
		return true
	if bool(cr.is_defeated(key)):
		return true
	# nobody of that crew out at all (never sent, or cleared) for 3 s running: nothing to beat
	st["zero"] = float(st.get("zero", 0.0)) + 0.2 if int(cr.alive(key)) == 0 and (cr.vans(key) as Array).is_empty() else 0.0
	return float(st.zero) >= 3.0


# =============================================================================================== search

func _search_begin(s: Dictionary) -> void:
	var n: int = (s.objects as Array).size()
	var r = s.get("right", 0)
	var right: int = randi() % n if str(r) == "random" else int(r)
	st["right"] = right
	var it = _g("interact")
	if it == null:
		var o: Dictionary = s.objects[right]
		m.goal["x"] = float(o.x)
		m.goal["z"] = float(o.z)
		m.markers.goal.pos = Vector2(float(o.x), float(o.z))
		m._map_dirty = true
		return
	st["live"] = true
	# the marker shows the search area (the middle of the objects); each object gets a small marker
	var c := Vector2.ZERO
	for k in n:
		var o: Dictionary = s.objects[k]
		c += Vector2(float(o.x), float(o.z))
		var y: float = float(o.y) + 0.9 if o.has("y") else Terrain.ground(float(o.x), float(o.z)) + 0.9
		_prompts.append(it.add({"pos": Vector3(float(o.x), y, float(o.z)), "text": str(o.get("prompt", s.get("prompt", "Search"))),
			"hold": float(o.get("hold", s.get("hold", 1.5))), "radius": float(s.get("radius", 1.8)),
			"callback": _on_search.bind(k, _tok)}))
		var mk := "search_%d" % k
		m.markers[mk] = {"pos": Vector2(float(o.x), float(o.z)), "label": str(o.get("label", "")),
			"color": Color(0.85, 0.5, 1.0), "goal": false}
		if o.has("y"):
			m.markers[mk]["y"] = float(o.y)
		_marks.append(mk)
	c /= float(n)
	_move_goal(Vector3(c.x, float(s.objects[0].get("y", 0.0)), c.y))
	m._map_dirty = true


func _on_search(id: int, k: int, tok: int) -> void:
	var s := _cur()
	if tok != _tok or s.is_empty() or str(s.type) != "search_objects" or bool(st.get("done", false)):
		return
	var it = _g("interact")
	if k != int(st.right):
		_flash(str(s.objects[k].get("wrong_text", s.get("wrong_text", "Nothing here."))))
		it.remove(id)
		_prompts.erase(id)
		m.markers.erase("search_%d" % k)
		m._map_dirty = true
		return
	var item := str(s.get("item", "Box"))
	var ok := false
	if str(s.get("kind", "bag")) == "hands":
		ok = it.hold_in_hands(item, float(s.get("weight", 10.0)))
		if not ok: _flash("Your hands are full")
	else:
		ok = it.bag_add(item, float(s.get("weight", 2.0)))
		if not ok: _flash("The bag is full")
	if not ok:
		return
	m._carried_names.append(item)
	m.flags[str(s.flag)] = int(m.flags.get(str(s.flag), 0)) + int(s.get("count", 1))
	_flash(str(s.get("right_text", "")))
	st.done = true


# =============================================================================================== loot (the heist loop)

## Items fetched in any order and loaded into the vehicle; done when everything is in, or when `required` items
## are in and the player drives off. Loaded items count in flag `into` and their value in `value_flag`.
func _loot_begin(s: Dictionary) -> void:
	var items: Array = s.items
	st["state"] = []
	for k in items.size():
		st.state.append(0)      # 0 there, 1 carried, 2 loaded
	st["phase"] = "item"
	st["next"] = 0
	var it = _g("interact")
	var ints = _g("interiors")
	m._set_objective(str(s.get("label", "Get the goods into the van")))
	if it == null:
		_loot_goal(s)
		return
	st["live"] = true
	if ints != null:
		_hook(ints, "object_taken", _on_loot_taken)
	for k in items.size():
		var o: Dictionary = items[k]
		var mk := "loot_%d" % k
		m.markers[mk] = {"pos": Vector2(float(o.x), float(o.z)), "label": str(o.get("item", "")),
			"color": Color(1.0, 0.85, 0.15), "goal": false}
		if o.has("y"):
			m.markers[mk]["y"] = float(o.y)
		_marks.append(mk)
		if o.has("object") and ints != null:
			if _taken(ints, str(o.get("interior", s.get("interior", ""))), str(o.object)):
				st.state[k] = 2 if bool(s.get("taken_counts", false)) else 1
			_prompts.append(-1)
			continue
		var y: float = float(o.y) + 0.9 if o.has("y") else Terrain.ground(float(o.x), float(o.z)) + 0.9
		_prompts.append(it.add({"pos": Vector3(float(o.x), y, float(o.z)),
			"text": str(o.get("prompt", "Take " + str(o.get("item", "it")).to_lower())), "hold": float(o.get("hold", 0.8)),
			"radius": float(o.get("radius", 1.8)), "callback": _on_loot_take.bind(k, _tok)}))
	# the load prompt sits on the vehicle (it can be moved: the prompt follows it)
	var lp := {"text": str(s.get("prompt", "Load it in")), "hold": float(s.get("hold", 0.6)), "radius": float(s.get("radius", 3.2)),
		"callback": _on_loot_load.bind(_tok)}
	var car = _game().get("car")
	if str(s.get("at", "")) == "car" and car is Node3D:
		lp["node"] = m.boot_node(car)
		lp["radius"] = minf(float(lp.radius), m.BOOT_R)
	else:
		lp["pos"] = Vector3(float(s.x), Terrain.ground(float(s.x), float(s.z)) + 1.0, float(s.z))
	st["load_prompt"] = it.add(lp)
	_prompts.append(int(st.load_prompt))
	m.markers.erase("goal")
	m.goal = {}
	_loot_refresh(s)


func _loot_point(s: Dictionary) -> Vector2:
	var car = _game().get("car") if _game() != null else null
	if str(s.get("at", "")) == "car" and car is Node3D:
		return Vector2((car as Node3D).global_position.x, (car as Node3D).global_position.z)
	return Vector2(float(s.get("x", 0.0)), float(s.get("z", 0.0)))


func _loot_counts() -> Array:
	var c := [0, 0, 0]
	for v in st.state:
		c[int(v)] += 1
	return c


func _loot_refresh(s: Dictionary) -> void:
	var c := _loot_counts()
	var total: int = (s.items as Array).size()
	var req := int(s.get("required", total))
	var t := "%s  (%d of %d in%s)" % [str(s.get("label", "Get the goods into the van")), c[2], total,
		"" if c[2] >= req or req == total else ", need %d" % req]
	if c[2] >= req and c[2] < total:
		t += "  - drive off to leave with it"
	m._set_objective(t)
	for k in total:
		if int(st.state[k]) != 0:
			m.markers.erase("loot_%d" % k)
	m._map_dirty = true


func _on_loot_take(id: int, k: int, tok: int) -> void:
	var s := _cur()
	if tok != _tok or s.is_empty() or str(s.type) != "loot" or int(st.state[k]) != 0:
		return
	var o: Dictionary = s.items[k]
	var it = _g("interact")
	var item := str(o.get("item", "Box"))
	var ok := false
	if str(o.get("kind", "bag")) == "hands":
		ok = it.hold_in_hands(item, float(o.get("weight", 18.0)))
		if not ok: _flash("Your hands are full")
	else:
		ok = it.bag_add(item, float(o.get("weight", 3.0)))
		if not ok: _flash("The bag is full")
	if not ok:
		return
	it.remove(id)
	m._carried_names.append(item)
	st.state[k] = 1
	_loot_refresh(s)


func _on_loot_taken(id: String, obj: String) -> void:
	var s := _cur()
	if s.is_empty() or str(s.type) != "loot":
		return
	for k in (s.items as Array).size():
		var o: Dictionary = s.items[k]
		if str(o.get("object", "")) == obj and str(o.get("interior", s.get("interior", ""))) == id and int(st.state[k]) == 0:
			var item := _item_of(obj)
			if item != "":
				m._carried_names.append(item)
			st.state[k] = 1
			_loot_refresh(s)
			return


func _on_loot_load(_id: int, tok: int) -> void:
	var s := _cur()
	if tok != _tok or s.is_empty() or str(s.type) != "loot":
		return
	var n := 0
	for k in (s.items as Array).size():
		if int(st.state[k]) == 1:
			n += 1
	if n == 0:
		_flash("Bring something to load")
		return
	m._take_carried(_g("interact"))
	st["load_at"] = m._pos2()
	_loot_load_carried(s)


func _loot_load_carried(s: Dictionary) -> void:
	var into := str(s.get("into", "loaded"))
	for k in (s.items as Array).size():
		if int(st.state[k]) == 1:
			st.state[k] = 2
			m.flags[into] = int(m.flags.get(into, 0)) + 1
			if s.has("value_flag"):
				var vf := str(s.value_flag)
				m.flags[vf] = int(m.flags.get(vf, 0)) + int(s.items[k].get("value", 0))
	_loot_refresh(s)


## Play-tester path: the next item, then the vehicle, until everything is in.
func _loot_goal(s: Dictionary) -> void:
	var c := _loot_counts()
	var g := {"type": "goto", "vehicle": "foot", "radius": 2.5}
	if c[1] > 0:
		var p := _loot_point(s)
		g["x"] = p.x
		g["z"] = p.y
		g["label"] = "Load it in"
	else:
		for k in st.state.size():
			if int(st.state[k]) == 0:
				g["x"] = float(s.items[k].x)
				g["z"] = float(s.items[k].z)
				g["label"] = str(s.items[k].get("item", "Take it"))
				if s.items[k].has("y"):
					g["y"] = float(s.items[k].y)
				break
	if g.has("x"):
		if s.has("inside") or s.items[0].has("y"):
			pass
		m.goal = g
		m.markers["goal"] = {"pos": Vector2(float(g.x), float(g.z)), "label": str(g.label), "color": Color(1.0, 0.85, 0.15), "goal": true}
		m._map_dirty = true


func _loot_run(s: Dictionary) -> bool:
	var total: int = (s.items as Array).size()
	var req := int(s.get("required", total))
	if not st.get("live", false):
		# the play-tester walks to each goal in turn
		if not m.goal.is_empty() and m._pos2().distance_to(Vector2(float(m.goal.x), float(m.goal.z))) <= float(m.goal.radius):
			if _loot_counts()[1] > 0:
				_loot_load_carried(s)
			else:
				for k in total:
					if int(st.state[k]) == 0:
						st.state[k] = 1
						break
		var c0 := _loot_counts()
		if c0[2] >= total:
			m.goal = {}
			m.markers.erase("goal")
			return true
		_loot_goal(s)
		return false
	var c := _loot_counts()
	if c[2] >= total:
		return true
	if c[2] >= req and m._in_vehicle() and m._pos2().distance_to(st.get("load_at", _loot_point(s))) > 25.0:
		return true
	return false


# =============================================================================================== chases

func _chase_begin(s: Dictionary) -> void:
	var md := str(s.mode)
	st["chase"] = true
	st["far"] = 0.0
	st["clear"] = 0.0
	st["caught"] = 0.0
	m._set_objective(str(s.get("label", {"follow": "Follow them", "catch": "Catch them", "escape": "Get away"}[md])))
	var live := _game() != null
	if md in ["follow", "catch"]:
		var tg: Dictionary = s.target
		var pts := PackedVector2Array()
		for q in tg.path:
			pts.append(Vector2(float(q[0]), float(q[q.size() - 1])))
		var cum := PackedFloat32Array()
		var hs := PackedFloat32Array()
		var L := 0.0
		for k in pts.size():
			if k > 0:
				L += pts[k - 1].distance_to(pts[k])
			cum.append(L)
			hs.append(m._road_height(pts[k]) if live else 0.0)
		st["pts"] = pts
		st["cum"] = cum
		st["hs"] = hs
		st["len"] = L
		st["d"] = 0.0
		if not live:
			m._set_goal({"type": "goto", "x": pts[pts.size() - 1].x, "z": pts[pts.size() - 1].y, "radius": float(s.get("radius", 20.0)),
				"vehicle": str(s.get("vehicle", "any")), "label": str(s.get("label", ""))})
			return
		var style := str(tg.get("style", "estate"))
		if BoatModel.STYLES.has(style):
			var b = _game().spawn_boat(style, Vector3(pts[0].x, 0.0, pts[0].y), atan2(pts[1].x - pts[0].x, pts[1].y - pts[0].y)) \
				if _game().has_method("spawn_boat") else null
			if b != null:
				b.auto_input = true
				b.ai_mode = "goto"
				b.ai_goal = Vector3(pts[1].x, 0.0, pts[1].y)
				boats["_chase"] = b
				st["boat"] = b
				st["wp"] = 1
		else:
			st["node"] = _chase_car(style, str(tg.get("paint", "")))
		st["chase_live"] = st.has("node")
		m.markers["goal"] = {"pos": pts[0], "label": str(s.get("label", "")), "color": Color(1.0, 0.85, 0.15), "goal": true}
		m._map_dirty = true
		_chase_move(0.0)
	else:
		var by := str(s.by)
		if s.has("x") and s.has("z"):
			m._set_goal({"type": "goto", "x": float(s.x), "z": float(s.z), "radius": float(s.get("radius", 25.0)),
				"vehicle": str(s.get("vehicle", "any")), "label": str(s.get("label", "Get away"))})
		if not live:
			return
		match by:
			"police":
				var w = _g("wanted")
				if w != null:
					w.set_level(int(s.get("level", 2)))
					wanted_seen = true
			"crew":
				var cr = _g("crews")
				if cr != null:
					var key := Crews.crew_key(str(s.crew))
					var o := _crew_opts(s)
					o["chase"] = true
					if not o.has("van_from") and s.get("from") is Array:
						o["van_from"] = Vector3(float(s.from[0]), 0.0, float(s.from[1]))
					var near: Vector3 = m._pos3()
					cr.spawn_crew(key, int(s.get("count", 3)), near, "melee", o)
					_crews_used[key] = true
					st["crew"] = key
			"boat":
				var n := int(s.get("count", 1))
				var bl: Array = []
				for k in n:
					var b2 = _game().spawn_boat(str(s.get("style", "rib")), Vector3(float(s.from[0]) + 8.0 * k, 0.0, float(s.from[1]) + 6.0 * k), 0.0) \
						if _game().has_method("spawn_boat") else null
					if b2 != null:
						boats["_pursuer_%d" % k] = b2
						_boat_ai(b2, {"mode": str(s.get("ai", "ram")), "target": "player", "skill": float(s.get("skill", 1.0))})
						bl.append(b2)
				st["pursuers"] = bl


func _chase_car(style: String, paint: String) -> Node3D:
	if not CarModel.has_style(style):
		style = "estate"
	var col := Color.html(paint).srgb_to_linear() if Color.html_is_valid(paint) else Color(0.12, 0.12, 0.13).srgb_to_linear()
	var parts: Dictionary = CarModel.body(col, 1.0, false, style)
	var root: Node3D = parts.root
	root.name = "ChaseCar"
	var spec: Dictionary = CarModel.spec(style)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var w := CarModel.wheel(style, sx)
			w.scale = Vector3.ONE * (float(spec.wr) / 0.34)
			w.position = Vector3(sx * (float(spec.hw) - 0.14), float(spec.wr), float(spec.wz) if sz > 0.0 else -CarModel.rear_axle(spec))
			root.add_child(w)
	_game().add_child(root)
	return root


## Where along the target's path it is (d metres) -> position and heading.
func _chase_at(d: float) -> Array:
	var pts: PackedVector2Array = st.pts
	var cum: PackedFloat32Array = st.cum
	var hs: PackedFloat32Array = st.hs
	d = clampf(d, 0.0, float(st.len))
	var k := 1
	while k < pts.size() - 1 and cum[k] < d:
		k += 1
	var seg := maxf(cum[k] - cum[k - 1], 0.001)
	var f := clampf((d - cum[k - 1]) / seg, 0.0, 1.0)
	var p := pts[k - 1].lerp(pts[k], f)
	return [Vector3(p.x, lerpf(hs[k - 1], hs[k], f), p.y), (pts[k] - pts[k - 1]).normalized()]


func _chase_target_pos() -> Vector3:
	if st.has("boat") and is_instance_valid(st.boat):
		return (st.boat as Node3D).global_position
	if st.has("pts"):
		return _chase_at(float(st.d))[0]
	return Vector3.INF


func _chase_move(dt: float) -> void:
	if not st.has("pts"):
		return
	var s := _cur()
	if s.is_empty():
		return
	var tg: Dictionary = s.target
	var me: Vector3 = m._pos3()
	var tp := _chase_target_pos()
	var dist := Vector2(me.x - tp.x, me.z - tp.z).length()
	# rubber band: the target eases off when the player falls behind, never stops
	var md := float(s.get("max_dist", 120.0))
	var k := 1.0 - clampf((dist - md * 0.4) / (md * 0.6), 0.0, 1.0) * 0.45
	st.d = minf(float(st.d) + float(tg.speed) * k * dt, float(st.len))
	var a := _chase_at(float(st.d))
	var n = st.get("node")
	if n != null and is_instance_valid(n):
		(n as Node3D).global_position = a[0]
		var dir: Vector2 = a[1]
		(n as Node3D).rotation = Vector3(0.0, atan2(dir.x, dir.y), 0.0)
	if m.markers.has("goal"):
		m.markers.goal.pos = Vector2(a[0].x, a[0].z)
		m._map_dirty = true


func _chase_run(s: Dictionary, dt: float) -> bool:
	var md := str(s.mode)
	if _game() == null:
		if md == "escape" and m.goal.is_empty():
			return true
		return _arrived()
	if md == "escape":
		if not m.goal.is_empty() and m._goal_met(m.goal):
			return true
		var by := str(s.by)
		if by == "police":
			var w = _g("wanted")
			return w == null or (int(w.level) == 0 and float(st.t) > 1.0 and m.goal.is_empty())
		var dmin := INF
		var me: Vector2 = m._pos2()
		var ps: Array = []
		if by == "boat":
			ps = st.get("pursuers", [])
		else:
			var cr = _g("crews")
			if cr != null:
				ps = (cr.vans(str(st.get("crew", ""))) as Array).duplicate()
				for h in cr.members(str(st.get("crew", ""))):
					var bd = cr.member_body(h)
					if bd != null:
						ps.append(bd)
		for p in ps:
			if p != null and is_instance_valid(p):
				var q: Vector3 = (p as Node3D).global_position
				dmin = minf(dmin, me.distance_to(Vector2(q.x, q.z)))
		if dmin > float(s.get("lose_dist", 150.0)):
			st.clear = float(st.clear) + dt
			if float(st.clear) >= float(s.get("hold", 5.0)) and m.goal.is_empty():
				return true
		else:
			st.clear = 0.0
		if dmin < float(s.get("catch_dist", 7.0)):
			st.caught = float(st.caught) + dt
			if float(st.caught) >= float(s.get("caught_time", 4.0)):
				m.fail(str(s.get("fail_text", "They caught you.")))
				return false
		else:
			st.caught = 0.0
		return false
	# follow / catch
	if st.has("boat") and is_instance_valid(st.boat):
		var b: Node3D = st.boat
		var pts: PackedVector2Array = st.pts
		var wp := int(st.wp)
		if Vector2(b.global_position.x, b.global_position.z).distance_to(pts[wp]) < 18.0:
			if wp < pts.size() - 1:
				st.wp = wp + 1
				b.set("ai_goal", Vector3(pts[wp + 1].x, 0.0, pts[wp + 1].y))
			else:
				st.d = float(st.len)
		if m.markers.has("goal"):
			m.markers.goal.pos = Vector2(b.global_position.x, b.global_position.z)
			m._map_dirty = true
	var tp := _chase_target_pos()
	var me3: Vector3 = m._pos3()
	var dist := Vector2(me3.x - tp.x, me3.z - tp.z).length()
	var at_end := float(st.d) >= float(st.len) - 0.5
	if md == "catch":
		if dist <= float(s.get("catch_dist", 8.0)):
			return true
		if at_end:
			m.fail(str(s.get("fail_text", "They got away.")))
			return false
	else:
		if at_end and dist <= float(s.get("max_dist", 120.0)):
			return true
	if dist > float(s.get("max_dist", 120.0)):
		st.far = float(st.far) + dt
		if float(st.far) >= float(s.get("lose_time", 8.0)):
			m.fail(str(s.get("lost_text", "You lost them.")))
	else:
		st.far = 0.0
	return false


func _chase_end() -> void:
	var n = st.get("node")
	if n != null and is_instance_valid(n):
		(n as Node).queue_free()
	for k in ["_chase", "_pursuer_0", "_pursuer_1", "_pursuer_2", "_pursuer_3"]:
		var b = boats.get(k)
		if b != null and is_instance_valid(b):
			_free_boat(b)
		boats.erase(k)
	if st.has("crew"):
		var cr = _g("crews")
		if cr != null:
			cr.clear(str(st.crew))
	st.erase("chase")
	st["chase_live"] = false


# =============================================================================================== challenges

## Score the armed challenges at the end of a passed mission: [{"kind", "label", "met", "reward"}].
func results(car_damage := 0.0) -> Array:
	var out: Array = []
	for c in challenges:
		var k := str(c.kind)
		var met := false
		match k:
			"no_alarms":
				met = alarms == 0
			"not_wanted":
				met = not wanted_seen
			"take_over":
				met = int(m.flags.get(str(c.flag), 0)) >= int(c.value)
			"under_time":
				met = m.mission_t - float(c.get("t0", 0.0)) <= float(c.value)
			"no_damage":
				met = car_damage <= float(c.get("value", 35.0))
		out.append({"kind": k, "label": str(c.get("label", _challenge_label(c))), "met": met, "reward": int(c.get("reward", 0))})
	return out


static func _challenge_label(c: Dictionary) -> String:
	match str(c.get("kind", "")):
		"no_alarms": return "No alarms"
		"not_wanted": return "No police"
		"take_over": return "Take over £%s" % str(c.get("value", ""))
		"under_time": return "Under %d:%02d" % [int(c.get("value", 0)) / 60, int(c.get("value", 0)) % 60]
		"no_damage": return "Car undamaged"
	return "Challenge"
