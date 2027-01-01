extends Node
## Rival crews and Sam's own crew for the story (STORY_MODE missions 4, 5, 10, 11 and 14): the Lantern Boys,
## Brice's men, Havisham's men and the Brook End Lot (hostile), Kit and Mags (friendly, follow and help) and the
## Gate Lads (bystanders who never fight). All invented; the Gate Lads and Gillingham's fans are never in a fight.
##
## - Arrival: a crew can come in a van (traffic.gd special vehicle, CarModel "van", in the crew's colour) that
##   drives itself to the fight point (TrafficCar "chase" mode on a marker), stops, and the crew get out of the
##   back one by one. Without game.traffic they appear on foot at the point.
## - Fists: members are figure.gd people on their own CharacterBody3D. Near a hostile (ENGAGE_R) a member is
##   registered with melee.gd (add_fighter, its team per crew) and melee's AI fights; with nobody hostile near
##   (DISENGAGE_R) it is taken out of melee again and this module walks it. So only members who are actually
##   fighting use one of melee's 13 slots; a member with no free slot waits ("wait") until one frees up. Rival
##   crews are hostile to the player, to Sam's crew and to each other (melee teams differ), so two crews in one
##   street fight each other too (mission 11). set_allied(a, b) makes two crews work together.
## - Guns: in "ranged" mode an armed crew (CREWS[..].weapon) shoots with weapons.gd's npc_fire() at the nearest
##   hostile in sight within RANGE_R (one sight ray per shooter per think), and closes to fists within CLOSE_R.
##   `fists_only = true` (mission 11, Gillingham Front) turns every gun off; the Brook End Lot and the Gate Lads
##   have none anyway. Shots hit members through take_hit() on their bodies.
## - Knocked out: a rival at 0 health stays down a few seconds (melee's 3 s plus DOWN_MIN..DOWN_MAX), gets up,
##   staggers away from the fight for STAGGER_T seconds and is removed. Kit and Mags get up and carry on.
## - Waves: spawn_waves() sends the next wave when the crew is down to `next_at` standing.
## - crew_defeated(name) fires once when a rival crew that had people has nobody standing, no van still arriving
##   and no wave still to come (never for Sam's crew, who get up again, or the Gate Lads). A handler may await it
##   and call clear() straight away.
## - Vans: vans(name) lists those still on their way or unloading; a parked van that traffic pools (the player
##   took it) is forgotten, so clear() never releases a pooled object traffic has since reused.
## - Unknown crew names: clear("typo"), members("typo") and vans("typo") do nothing / return [] (not "all").
##
## ======================================== INTEGRATION (main.gd) ========================================
## 1. Top of main.gd:   const Crews = preload("res://scripts/crews.gd")      field:   var crews: Node = null
## 2. In _setup_world(), AFTER player, ragdolls, pedestrians and melee are made (melee.gd INTEGRATION 2), and after
##    traffic and weapons exist:
##        crews = Crews.new(); crews.name = "Crews"; add_child(crews); crews.setup(self)
##    setup(game) reads game.melee (makes its own Melee if there is none), game.traffic, game.weapons,
##    game.player, game.car, game.car_entry (all optional; read again when needed).
## 3. Menu return, new game and teleports (with melee.clear_all(), either order; a member whose melee slot was
##    cleared behind its back re-registers):   crews.clear()
## 4. Nothing per frame: it runs its own _physics_process (think 5 times a second).
## Missions (scripts/missions.gd, when crew steps are added) call, for example:
##    mission 4:  crews.spawn_crew("lantern_boys", 4, bay_pos, "ranged", {"van_from": road_pos})
##    mission 10: crews.spawn_crew("player_crew", 1, kit_pos, "follow", {"members": ["mags"]})
##    mission 11: crews.fists_only = true
##                crews.spawn_waves("lantern_boys", [3, 3, 2], pub_pos, "melee", {"van_from": a, "next_at": 1})
##                crews.spawn_waves("brook_end", [3, 3, 2], pub_pos, "melee", {"van_from": b, "next_at": 1})
##                crews.spawn_crew("gate_lads", 4, pub_door, "bystander")
##                crews.escort("gate_lads", ["col", "doreen"], street_corner)
##                crews.block_road(redfern_turn, yaw, "brook_end")      # Big Col's minibus, the Lads beside it
##    then await crews.crew_defeated (or poll crews.alive(name)).
## API
##   setup(game)
##   spawn_crew(name, count, pos, mode := "", opts := {}) -> int     members on their way (0 if unknown crew)
##       name: "lantern_boys" | "brice" | "havisham" | "brook_end" | "player_crew" | "gate_lads" (aliases ok)
##       mode: "melee" | "ranged" | "follow" (friends: follow the player) | "guard" (hold a post) | "bystander";
##             "" = the crew's default (rivals melee, friends follow, Gate Lads bystander)
##       opts: van_from: Vector3 (arrive by van from there), chase: true (the van chases the player instead and
##             they get out when he is on foot near it or the van is blocked), van_speed (m/s, 15),
##             members: [cast ids] (friends / Lads: who), hp, weapon (override), accuracy, post: Vector3
##   spawn_waves(name, sizes: Array, pos, mode := "", opts := {})    opts.next_at (default 1)
##   spawn_member(name, cast_id, pos, mode := "", opts := {}) -> int handle (one named person, on foot now)
##   remove_member(h), member_body(h) -> Node3D, member_state(h) -> String, member_crew(h) -> String,
##   member_fighter(h) -> int (melee id),
##   members(name := "") -> Array[int], find_member(name, cast_id) -> int, alive(name) -> int,
##   is_defeated(name) -> bool, set_allied(a, b, allied := true), set_post(name, pos), walk_member(h, to, speed),
##   escort(name, cast_ids: Array, to, speed := 1.1) -> bool, block_road(pos, yaw, stop_crew := "") -> Node3D,
##   vans(name := "") -> Array, clear(name := "")
##   Fields: enabled, fists_only.   Signals: crew_defeated(name), crew_arrived(name), wave_started(name, wave),
##   member_down(name, handle), van_blocked(name)
## No input actions. No command-line flags. Test: godot --headless --path . --script res://tools/crews_test.gd
## Cost: think 5 Hz over at most MAX_MEMBERS members (<= 8 sight rays a think); one move_and_slide a physics
## frame per member not in melee; nothing when no crew is out.
## =========================================================================================================

const Figure = preload("res://scripts/figure.gd")
const Layers = preload("res://scripts/layers.gd")
const Melee = preload("res://scripts/melee.gd")

signal crew_defeated(name: String)
signal crew_arrived(name: String)
signal wave_started(name: String, wave: int)
signal member_down(name: String, handle: int)
signal van_blocked(name: String)

const CAST_FILE := "res://data/story/cast.json"

## role: rival | friend | bystander. team: melee team ("" never fights). look: used when the cast file has none.
const CREWS := {
	"lantern_boys": {"label": "The Lantern Boys", "team": "lantern", "role": "rival", "cast": "lantern_boys",
		"weapon": "pistol", "accuracy": 0.35, "hp": 90.0, "strength": 1.0, "aggression": 1.1, "block": 0.3,
		"van": "#c8282d"},
	"brook_end": {"label": "The Brook End Lot", "team": "brook", "role": "rival", "cast": "brook_end",
		"weapon": "", "accuracy": 0.0, "hp": 95.0, "strength": 1.05, "aggression": 1.0, "block": 0.35,
		"van": "#2f7d3a"},
	"brice": {"label": "Brice's men", "team": "brice", "role": "rival", "weapon": "carbine", "accuracy": 0.5,
		"hp": 110.0, "strength": 1.15, "aggression": 0.9, "block": 0.5, "van": "#1f2f52",
		"look": {"skin": "#c68a62", "hair": "#14161a", "hair_style": "short", "top": "#1f2f52", "legs": "#2a2d33",
			"shoes": "#151515", "height": 1.84, "build": 1.15, "sleeves": "long"}},
	"havisham": {"label": "Havisham's men", "team": "havisham", "role": "rival", "weapon": "shotgun",
		"accuracy": 0.45, "hp": 105.0, "strength": 1.1, "aggression": 1.0, "block": 0.45, "van": "#e8e0cf",
		"look": {"skin": "#e3b08b", "hair": "#3b2a1d", "hair_style": "short", "top": "#4a4440", "legs": "#1c1c1e",
			"shoes": "#151515", "height": 1.82, "build": 1.1, "sleeves": "long"}},
	"player_crew": {"label": "Sam's crew", "team": "crew", "role": "friend", "members": ["kit", "mags"],
		"weapon": "", "accuracy": 0.55, "hp": 120.0, "strength": 1.0, "aggression": 1.0, "block": 0.45},
	"gate_lads": {"label": "The Gate Lads", "team": "", "role": "bystander",
		"members": ["col", "spanner", "doreen", "ravi", "lad_5", "lad_6", "lad_7", "lad_8"], "weapon": ""},
}
const ALIASES := {
	"lantern": "lantern_boys", "lanterns": "lantern_boys", "brook": "brook_end", "brook_end_lot": "brook_end",
	"brices_men": "brice", "havishams_men": "havisham", "crew": "player_crew", "friends": "player_crew",
	"lads": "gate_lads",
}
## The four Gate Lads with no name of their own: blue and white, forties.
const LAD_LOOKS := {
	"lad_5": {"skin": "#e3b08b", "hair": "#6b4a2b", "hair_style": "short", "top": "#2b5fb3", "legs": "#2c3e5a", "shoes": "#151515", "height": 1.77, "build": 1.15},
	"lad_6": {"skin": "#f1c7a5", "hair": "#8c8c8c", "hair_style": "bald", "top": "#f0f0f0", "legs": "#20232a", "shoes": "#e6e6e6", "height": 1.74, "build": 1.2},
	"lad_7": {"skin": "#c68a62", "hair": "#14161a", "hair_style": "short", "top": "#2b5fb3", "legs": "#3c4a63", "shoes": "#151515", "height": 1.82, "build": 1.05},
	"lad_8": {"skin": "#f1c7a5", "hair": "#b04a28", "hair_style": "short", "top": "#f0f0f0", "legs": "#2c3e5a", "shoes": "#2a2d33", "height": 1.71, "build": 1.25},
}
const SKINS := ["#f1c7a5", "#e3b08b", "#c68a62", "#a86f4c", "#7d4f33", "#5a3825"]
const HAIRS := ["#14161a", "#1a1410", "#3b2a1d", "#6b4a2b", "#a87b45", "#8c8c8c"]
## Crew -> figure.gd CAST_OUTFITS key for the members' clothes (2.0.0 skinned characters).
const CREW_OUTFIT := {"lantern_boys": "lantern_boys", "brook_end": "brook_end", "brice": "brice_men",
	"havisham": "havisham_men", "gate_lads": "gate_lads"}

const MAX_MEMBERS := 40
const THINK := 0.2
const ENGAGE_R := 16.0        # a hostile this near: into melee
const DISENGAGE_R := 24.0     # nobody hostile this near: out of melee
const CLOSE_R := 3.5          # an armed member puts the gun away and uses fists this close
const RANGE_R := 38.0
const HUNT_R := 70.0          # rivals go after the player (or a hostile) this far from them
const FOLLOW_GAP := 3.0
const GUARD_R := 12.0
const WALK := 1.5
const RUN := 3.6
const DOWN_MIN := 1.0         # extra seconds lying down after melee's own 3 s
const DOWN_MAX := 2.5
const SHOT_DOWN := 4.0        # seconds down after a shot takes the last health
const GETUP_T := 1.25
const STAGGER_T := 7.0
const STAGGER_SPEED := 0.9
const ARRIVE_R := 14.0
const VAN_TIMEOUT := 90.0
const EXIT_GAP := 0.4
const BLOCK_R := 20.0
const GRAVITY := 9.8
const STANDING := ["free", "wait", "fight", "walk", "idle"]


## A crew member's body: weapons.gd calls take_hit on whatever a shot hits.
class Member extends CharacterBody3D:
	var crews: Node = null
	var handle := -1

	func take_hit(damage: float, _pos: Vector3, dir: Vector3, shooter: Node) -> bool:
		if crews == null:
			return false
		return crews._on_shot(handle, damage, dir, shooter)


var game: Node = null
var melee: Node = null
var enabled := true
var fists_only := false

var _m := {}                  # handle -> member Dictionary
var _next := 1
var _by_fid := {}             # melee fighter id -> handle
var _groups: Array = []       # vans on their way / unloading
var _waves := {}              # crew -> {"sizes", "next", "pos", "mode", "opts"}
var _crew := {}               # crew -> {"spawned": int, "defeated": bool, "post": Vector3}
var _allied := {}             # "a|b" -> true (teams)
var _blocks: Array = []       # [{"pos", "crew", "car"}]
var _parked: Array = []       # [{"crew", "van"}] vans that have unloaded and stay where they stopped
var _think := 0.0
var _rng := RandomNumberGenerator.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _own_melee := false

static var _cast := {}


func setup(g: Node) -> void:
	game = g
	_rng.randomize()
	_ray.collision_mask = Layers.WORLD | Layers.TERRAIN
	_load_cast()
	_find_melee()


func _find_melee() -> void:
	if melee != null and is_instance_valid(melee):
		return
	var ml = game.get("melee") if game != null else null
	if ml is Node:
		melee = ml
	else:
		melee = Melee.new()
		melee.name = "CrewMelee"
		add_child(melee)
		melee.setup(game)
		_own_melee = true
	melee.set_allies("player", "crew")
	if not melee.fighter_out.is_connected(_on_fighter_out):
		melee.fighter_out.connect(_on_fighter_out)
	_watch_traffic()


## Traffic pools a vehicle (the player took the parked van or Col's minibus, or it was released elsewhere) and
## may hand the same object out again later as someone else's car: forget it at once so clear() never releases
## a vehicle that is no longer ours.
func _watch_traffic() -> void:
	var tr = game.get("traffic") if game != null else null
	if tr is Node and tr.has_signal("car_pooled") and not tr.car_pooled.is_connected(_on_car_pooled):
		tr.car_pooled.connect(_on_car_pooled)


func _on_car_pooled(c) -> void:
	for g in _groups:
		if g.van == c:
			g.van = null
	for pv in _parked:
		if pv.van == c:
			pv.van = null
	for b in _blocks:
		if b.car == c:
			b.car = null


static func _load_cast() -> void:
	if not _cast.is_empty() or not FileAccess.file_exists(CAST_FILE):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(CAST_FILE))
	if d is Dictionary and d.get("cast") is Dictionary:
		_cast = d.cast


static func crew_key(name: String) -> String:
	var k := name.to_lower().strip_edges().replace(" ", "_").replace("'", "")
	if CREWS.has(k):
		return k
	return str(ALIASES.get(k, ""))


# ---------- spawning ----------

## Send `count` of crew `name` to pos (by van if opts.van_from). Returns how many are on their way.
func spawn_crew(name: String, count: int, pos: Vector3, mode := "", opts := {}) -> int:
	var key := crew_key(name)
	if key == "" or count <= 0:
		return 0
	var def: Dictionary = CREWS[key]
	if mode == "":
		mode = _default_mode(def)
	var cr := _crew_state(key)
	cr.defeated = false
	if not cr.has("post") or opts.has("post") or cr.post == null:
		cr.post = opts.get("post", pos)
	var tr = game.get("traffic") if game != null else null
	if opts.has("van_from") and tr is Node and tr.has_method("spawn_special"):
		_watch_traffic()
		var from: Vector3 = opts.van_from
		var head := pos - from
		var colour := Color.html(String(def.get("van", "#e8e8e8"))).srgb_to_linear()
		var van = tr.spawn_special("van", from, head if head.length() > 0.1 else Vector3.FORWARD, colour)
		if van != null:
			var mk := Node3D.new()
			mk.name = "CrewGoal_" + key
			add_child(mk)
			mk.global_position = pos
			van.chase_top = float(opts.get("van_speed", 15.0))
			var chase := bool(opts.get("chase", false))
			van.set_chase(_player_focus_node() if chase and _player_focus_node() != null else mk)
			_groups.append({"crew": key, "mode": mode, "left": count, "pos": pos, "opts": opts, "van": van,
				"marker": mk, "t": 0.0, "exit_t": 0.0, "state": "drive", "chase": chase, "i": 0, "dead": false})
			cr.spawned = int(cr.spawned) + count
			return count
	var names := _member_casts(key, count, opts)
	for i in count:
		var ang := TAU * float(i) / maxf(1.0, float(count)) + _rng.randf() * 0.4
		var r := 1.2 + 0.4 * floorf(i / 6.0)
		var at := pos + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		_make_member(key, names[i], at, mode, opts, _rng.randf() * TAU)
	return count


## Waves: the first now, each next one when the crew is down to opts.next_at (default 1) standing.
func spawn_waves(name: String, sizes: Array, pos: Vector3, mode := "", opts := {}) -> void:
	var key := crew_key(name)
	if key == "" or sizes.is_empty():
		return
	_waves[key] = {"sizes": sizes.duplicate(), "next": 1, "pos": pos, "mode": mode, "opts": opts}
	spawn_crew(key, int(sizes[0]), pos, mode, opts)
	wave_started.emit(key, 0)


## One named person (a cast id: "kit", "mags", "sam", "col" ...) on foot at pos now. Returns a handle (-1 if full).
func spawn_member(name: String, cast_id: String, pos: Vector3, mode := "", opts := {}) -> int:
	var key := crew_key(name)
	if key == "":
		return -1
	var def: Dictionary = CREWS[key]
	var cr := _crew_state(key)
	cr.defeated = false
	if cr.post == null:
		cr.post = opts.get("post", pos)
	return _make_member(key, cast_id, pos, mode if mode != "" else _default_mode(def), opts,
		float(opts.get("yaw", 0.0)))


func _default_mode(def: Dictionary) -> String:
	match String(def.role):
		"friend":
			return "follow"
		"bystander":
			return "bystander"
	return "melee"


func _crew_state(key: String) -> Dictionary:
	if not _crew.has(key):
		_crew[key] = {"spawned": 0, "defeated": false, "post": null}
	return _crew[key]


## Which cast ids (or "" for a nameless crew member) the next `count` people of a crew are.
func _member_casts(key: String, count: int, opts: Dictionary) -> Array:
	var def: Dictionary = CREWS[key]
	var pool: Array = opts.get("members", def.get("members", []))
	var out := []
	var used := {}
	for h in _m:
		used[_m[h].cast] = true
	for i in count:
		var pick := ""
		for c in pool:
			if not used.has(c):
				pick = str(c)
				used[pick] = true
				break
		out.append(pick)
	return out


func _look_for(key: String, cast_id: String) -> Dictionary:
	if cast_id != "":
		if _cast.has(cast_id) and (_cast[cast_id] as Dictionary).has("look"):
			return (_cast[cast_id].look as Dictionary).duplicate()
		if LAD_LOOKS.has(cast_id):
			var lad := (LAD_LOOKS[cast_id] as Dictionary).duplicate()
			lad["cast"] = "gate_lads"          # figure.gd CAST_OUTFITS: their clothes
			return lad
	var def: Dictionary = CREWS[key]
	var base := {}
	var ck := str(def.get("cast", ""))
	if ck != "" and _cast.has(ck) and (_cast[ck] as Dictionary).has("look"):
		base = (_cast[ck].look as Dictionary).duplicate()
	elif def.has("look"):
		base = (def.look as Dictionary).duplicate()
	else:
		return Figure.random_look(_rng)
	# same clothes, different people
	base.skin = SKINS[_rng.randi() % SKINS.size()]
	base.hair = HAIRS[_rng.randi() % HAIRS.size()]
	base.hair_style = ["short", "short", "bald", "long"][_rng.randi() % 4]
	base.height = float(base.get("height", 1.78)) + _rng.randf_range(-0.07, 0.06)
	base.build = clampf(float(base.get("build", 1.0)) + _rng.randf_range(-0.12, 0.12), 0.75, 1.4)
	# the crew's clothes on the skinned characters (figure.gd CAST_OUTFITS), whatever the person
	base["cast"] = CREW_OUTFIT.get(key, ck)
	if key == "havisham" and Figure.HAVISHAM_MEN == "new":          # the men in long cream coats, in turn, so that five together are never all alike
		base["model"] = ["havisham_man_a", "havisham_man_b", "havisham_man_c"][_next % 3]
	if Figure.CREW_MODELS.has(ck) and Figure.NEW_MODELS.has(Figure.CREW_MODELS[ck][_next % 3]):          # three different people in turn
		base["model"] = Figure.CREW_MODELS[ck][_next % 3]
	return base


func _make_member(key: String, cast_id: String, pos: Vector3, mode: String, opts: Dictionary, yaw: float) -> int:
	if _m.size() >= MAX_MEMBERS:
		return -1
	var def: Dictionary = CREWS[key]
	var body := Member.new()
	body.crews = self
	body.name = "Crew_%s_%d" % [key, _next]
	var bystander := String(def.role) == "bystander" or mode == "bystander"
	body.collision_layer = Layers.PEOPLE | (0 if bystander else Layers.SHOTS)
	body.collision_mask = Layers.PERSON_MASK
	body.floor_snap_length = 0.4
	body.floor_max_angle = deg_to_rad(46.0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position = Vector3(0, 0.875, 0)
	body.add_child(cs)
	var fig := Figure.new()
	fig.configure(_look_for(key, cast_id))
	body.add_child(fig)
	add_child(body)
	body.global_position = pos
	body.rotation.y = yaw
	var h := _next
	_next += 1
	body.handle = h
	var hp := float(opts.get("hp", def.get("hp", 100.0)))
	var weapon := str(opts.get("weapon", def.get("weapon", "")))
	var cr := _crew_state(key)
	_m[h] = {
		"h": h, "crew": key, "team": str(def.team), "role": "bystander" if bystander else str(def.role),
		"mode": mode, "cast": cast_id, "body": body, "fig": fig, "fid": -1, "state": "idle" if bystander else "free",
		"t": 0.0, "hp": hp, "max_hp": hp, "weapon": weapon, "acc": float(opts.get("accuracy", def.get("accuracy", 0.4))),
		"post": opts.get("post", cr.post if cr.post != null else pos), "goal": null, "speed": WALK, "stop_r": 0.6,
		"yaw": yaw, "vy": 0.0, "think": _rng.randf() * THINK, "away": Vector3.ZERO, "slow": cast_id == "doreen",
	}
	if not bystander:
		cr.spawned = int(cr.spawned) + 1
	return h


func remove_member(h: int) -> void:
	if not _m.has(h):
		return
	var m: Dictionary = _m[h]
	_leave_melee(m)
	var b: Node = m.body
	if is_instance_valid(b):
		b.queue_free()
	_m.erase(h)


## Remove every member, van and roadblock of one crew, or of all crews ("").
func clear(name := "") -> void:
	var key := crew_key(name) if name != "" else ""
	if name != "" and key == "":
		push_warning("crews.clear: unknown crew '%s'" % name)
		return   # a misspelt crew must not clear every crew
	for h in _m.keys():
		if key == "" or _m[h].crew == key:
			remove_member(h)
	var tr = game.get("traffic") if game != null else null
	for i in range(_groups.size() - 1, -1, -1):
		var g: Dictionary = _groups[i]
		if key == "" or g.crew == key:
			g.dead = true   # a van tick that emitted the signal we were called from stops there
			_drop_group(g, tr)
			_groups.remove_at(i)
	for i in range(_parked.size() - 1, -1, -1):
		var pv: Dictionary = _parked[i]
		if key == "" or pv.crew == key:
			if pv.van != null and is_instance_valid(pv.van) and tr is Node:
				tr.release(pv.van)
			_parked.remove_at(i)
	if key == "":
		for b in _blocks:
			if b.car != null and is_instance_valid(b.car) and tr is Node:
				tr.release(b.car)
		_blocks.clear()
		_waves.clear()
		_crew.clear()
	else:
		_waves.erase(key)
		_crew.erase(key)


## The vans stay parked where they stopped until clear(); here they go back to the traffic pool.
func _drop_group(g: Dictionary, tr) -> void:
	if g.van != null and is_instance_valid(g.van) and tr is Node:
		tr.release(g.van)
	if g.marker != null and is_instance_valid(g.marker):
		(g.marker as Node).queue_free()


# ---------- queries ----------

func members(name := "") -> Array[int]:
	var key := crew_key(name) if name != "" else ""
	var out: Array[int] = []
	if name != "" and key == "":
		return out
	for h in _m:
		if key == "" or _m[h].crew == key:
			out.append(h)
	return out


func find_member(name: String, cast_id: String) -> int:
	var key := crew_key(name)
	for h in _m:
		if _m[h].crew == key and _m[h].cast == cast_id:
			return h
	return -1


func member_body(h: int) -> Node3D:
	return _m[h].body if _m.has(h) else null


func member_state(h: int) -> String:
	return str(_m[h].state) if _m.has(h) else ""


func member_crew(h: int) -> String:
	return str(_m[h].crew) if _m.has(h) else ""


func member_fighter(h: int) -> int:
	return int(_m[h].fid) if _m.has(h) else -1


## People of the crew still standing, counting those still in an arriving van (not waves still to come).
func alive(name: String) -> int:
	var key := crew_key(name)
	var n := 0
	for h in _m:
		var m: Dictionary = _m[h]
		if m.crew == key and m.state in STANDING:
			n += 1
	for g in _groups:
		if g.crew == key:
			n += int(g.left)
	return n


func is_defeated(name: String) -> bool:
	var key := crew_key(name)
	return _crew.has(key) and bool(_crew[key].defeated)


func vans(name := "") -> Array:
	var key := crew_key(name) if name != "" else ""
	var out := []
	if name != "" and key == "":
		return out
	for g in _groups:
		if (key == "" or g.crew == key) and g.van != null and is_instance_valid(g.van):
			out.append(g.van)
	return out


## Two crews (or "player" / a crew) working together: they do not fight each other.
func set_allied(a: String, b: String, allied := true) -> void:
	var ta := _team_of(a)
	var tb := _team_of(b)
	if ta == "" or tb == "":
		return
	if allied:
		_allied[ta + "|" + tb] = true
		_allied[tb + "|" + ta] = true
	else:
		_allied.erase(ta + "|" + tb)
		_allied.erase(tb + "|" + ta)
	if melee != null:
		melee.set_allies(ta, tb, allied)


func _team_of(name: String) -> String:
	if name == "player":
		return "player"
	var key := crew_key(name)
	return str(CREWS[key].team) if key != "" else ""


func _hostile_teams(a: String, b: String) -> bool:
	if a == "" or b == "" or a == b:
		return false
	if (a == "player" and b == "crew") or (a == "crew" and b == "player"):
		return false
	return not _allied.has(a + "|" + b)


## Where a crew fights (rivals hunt from here, guards hold it).
func set_post(name: String, pos: Vector3) -> void:
	var key := crew_key(name)
	if key == "":
		return
	_crew_state(key).post = pos
	for h in _m:
		if _m[h].crew == key:
			_m[h].post = pos


# ---------- scripted moves (bystanders, story beats) ----------

func walk_member(h: int, to: Vector3, speed := WALK) -> void:
	if not _m.has(h):
		return
	var m: Dictionary = _m[h]
	m.goal = to
	m.speed = speed
	m.stop_r = 0.5
	if m.role == "bystander":
		m.state = "walk"


## Walk several named people of a crew to `to` together, at the slowest one's pace (Col gets Nan Doreen out).
func escort(name: String, cast_ids: Array, to: Vector3, speed := 1.1) -> bool:
	var hs: Array[int] = []
	for c in cast_ids:
		var h := find_member(name, str(c))
		if h >= 0:
			hs.append(h)
	if hs.is_empty():
		return false
	# _step slows a "slow" walker (Nan Doreen) to 0.62 of her speed: the others walk at that pace too
	var any_slow := false
	for h in hs:
		any_slow = any_slow or bool(_m[h].slow)
	for i in hs.size():
		var side := Vector3(float(i) - (hs.size() - 1) * 0.5, 0.0, 0.0) * 0.8
		var own := speed if bool(_m[hs[i]].slow) or not any_slow else speed * 0.62
		walk_member(hs[i], to + side, own)
	return true


## A vehicle stopped across the road at pos (Big Col's minibus). A van of `stop_crew` coming within BLOCK_R
## stops there and its crew get out (van_blocked). The Gate Lads, if out, are put beside it.
func block_road(pos: Vector3, yaw: float, stop_crew := "", style := "van") -> Node3D:
	var tr = game.get("traffic") if game != null else null
	var car: Node3D = null
	if tr is Node and tr.has_method("spawn_special"):
		_watch_traffic()
		car = tr.spawn_special(style, pos + Vector3(0, 0, 0), yaw, Color.html("#2b5fb3").srgb_to_linear())
		if car != null:
			car.stop_here()
			car.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)
			car.set("_yaw", yaw)
			car.speed = 0.0
	_blocks.append({"pos": pos, "crew": crew_key(stop_crew) if stop_crew != "" else "*", "car": car})
	var i := 0
	for h in members("gate_lads"):
		var side := Vector3(cos(yaw), 0.0, -sin(yaw))
		var at := pos + side * (3.0 + 0.9 * float(i % 4)) + Vector3(sin(yaw), 0.0, cos(yaw)) * (0.9 * floorf(i / 4.0))
		var m: Dictionary = _m[h]
		(m.body as Node3D).global_position = at
		m.goal = null
		m.state = "idle"
		i += 1
	return car


# ---------- running ----------

func _physics_process(dt: float) -> void:
	if not enabled or game == null:
		return
	if _m.is_empty() and _groups.is_empty() and not _pending():
		return
	var tr = game.get("traffic")
	for i in range(_groups.size() - 1, -1, -1):
		if i >= _groups.size():
			continue   # a signal handler cleared crews during the tick
		var g: Dictionary = _groups[i]
		if _tick_group(g, dt, tr):
			var at := _groups.find(g)
			if at >= 0:
				_groups.remove_at(at)
	_think -= dt
	if _think <= 0.0:
		_think = THINK
		for h in _m.keys():
			if _m.has(h):
				_ai(_m[h])
		_tick_waves()
		_check_defeat()
	for h in _m.keys():
		if _m.has(h):
			_step(_m[h], dt)


## A van on its way, then unloading. Returns true when the group is done (the van stays parked).
func _tick_group(g: Dictionary, dt: float, tr) -> bool:
	g.t = float(g.t) + dt
	var van = g.van
	if van == null or not is_instance_valid(van) or not (van as Node).is_inside_tree():
		# the van went (pooled, taken): whoever is left gets out where it was told to go
		_unload_at(g, g.pos, g.left)
		return true
	var vp: Vector3 = van.global_position
	if g.state == "drive":
		if g.chase:
			var fn := _player_focus_node()
			if fn != null and van.chase_target != fn:
				van.set_chase(fn)
		for b in _blocks:
			if (b.crew == "*" or b.crew == g.crew) and Vector2(vp.x, vp.z).distance_to(Vector2(b.pos.x, b.pos.z)) < BLOCK_R:
				van.stop_here()
				g.state = "exit"
				van_blocked.emit(g.crew)
				if g.dead or g.van == null:
					return true
				break
		if g.state == "drive":
			var arrived := false
			if g.chase:
				# the chasing van sits about 7 m off a moving target at its speed: a walking player never lets it
				# drop under 1 m/s, so near him on foot at walking pace counts
				var pl = _player_body()
				if pl != null and Vector2(vp.x, vp.z).distance_to(Vector2(pl.global_position.x, pl.global_position.z)) < ARRIVE_R and float(van.speed) < 2.5:
					arrived = true
			else:
				var d := Vector2(vp.x, vp.z).distance_to(Vector2(g.pos.x, g.pos.z))
				arrived = (d < ARRIVE_R and float(van.speed) < 0.8) or g.t > VAN_TIMEOUT
			if arrived:
				van.stop_here()
				g.state = "exit"
	if g.state == "exit":
		g.exit_t = float(g.exit_t) - dt
		if g.exit_t <= 0.0 and int(g.left) > 0:
			g.exit_t = EXIT_GAP
			# out of the sliding side door on the kerb side (left: local +X for a van facing +Z), spread along it,
			# so the van is not between them and the fight point
			var xf: Transform3D = van.global_transform
			var fwd := xf.basis.z.normalized()
			var side := xf.basis.x.normalized()
			var i := int(g.i)
			var at: Vector3 = vp + side * (float(van.half_w) + 0.75 + 0.6 * floorf(i / 3.0)) + fwd * (0.9 - 0.9 * float(i % 3))
			at.y = vp.y + 0.05
			var cast: Array = _member_casts(g.crew, 1, g.opts)
			if _make_member(g.crew, cast[0], at, g.mode, g.opts, atan2(fwd.x, fwd.z)) >= 0:
				_crew_state(g.crew).spawned = int(_crew_state(g.crew).spawned) - 1   # counted when the van left
			g.i = i + 1
			g.left = int(g.left) - 1
			if int(g.left) == 0:
				if g.marker != null and is_instance_valid(g.marker):
					(g.marker as Node).queue_free()
					g.marker = null
				# the van stays parked where it stopped (cover, and Sam can take it) until clear()
				if g.van != null:
					_parked.append({"crew": g.crew, "van": van})
				crew_arrived.emit(g.crew)
				return true
	return false


func _unload_at(g: Dictionary, pos: Vector3, n: int) -> void:
	for i in n:
		var cast: Array = _member_casts(g.crew, 1, g.opts)
		var at := pos + Vector3(cos(float(i)) * 1.5, 0.0, sin(float(i)) * 1.5)
		if _make_member(g.crew, cast[0], at, g.mode, g.opts, 0.0) >= 0:
			_crew_state(g.crew).spawned = int(_crew_state(g.crew).spawned) - 1
	g.left = 0
	if g.marker != null and is_instance_valid(g.marker):
		(g.marker as Node).queue_free()
	crew_arrived.emit(g.crew)


## A wave still to send, or a rival crew not yet beaten: keep thinking even with nobody out (members can be
## removed by mission code, and the next wave or crew_defeated must still come).
func _pending() -> bool:
	for key in _waves:
		if int(_waves[key].next) < (_waves[key].sizes as Array).size():
			return true
	for key in _crew:
		if String(CREWS[key].role) == "rival" and int(_crew[key].spawned) > 0 and not bool(_crew[key].defeated):
			return true
	return false


func _tick_waves() -> void:
	for key in _waves.keys():
		if not _waves.has(key):
			continue   # cleared by a wave_started handler
		var w: Dictionary = _waves[key]
		var nx := int(w.next)
		if nx >= (w.sizes as Array).size():
			continue
		if alive(key) <= int((w.opts as Dictionary).get("next_at", 1)):
			w.next = nx + 1
			spawn_crew(key, int(w.sizes[nx]), w.pos, w.mode, w.opts)
			wave_started.emit(key, nx)


## Rivals only: Kit and Mags (and a Sam stand-in) get up again, so "nobody standing" is not a defeat for them.
## Iterates a copy: a handler that awaits crew_defeated resumes inside emit() and may call clear().
func _check_defeat() -> void:
	for key in _crew.keys():
		if not _crew.has(key):
			continue
		var cr: Dictionary = _crew[key]
		if bool(cr.defeated) or int(cr.spawned) <= 0 or String(CREWS[key].role) != "rival":
			continue
		if alive(key) > 0:
			continue
		if _waves.has(key) and int(_waves[key].next) < (_waves[key].sizes as Array).size():
			continue
		cr.defeated = true
		crew_defeated.emit(key)


# ---------- the player ----------

func _player_body() -> Node3D:
	var pl = game.get("player") if game != null else null
	if pl is Node3D and pl.get("active") != false:
		return pl
	return null


## What a van chasing the player drives at: the car while he drives, else the person.
func _player_focus_node() -> Node3D:
	if game == null:
		return null
	var ce = game.get("car_entry")
	var car = game.get("car")
	if ce != null and ce.has_method("driving") and ce.driving() and car is Node3D:
		return car
	var pl = game.get("player")
	if pl is Node3D:
		return pl
	return car if car is Node3D else null


func _player_down() -> bool:
	if melee == null or int(melee.player_id) < 0:
		return false
	return melee.is_down(melee.player_id)


# ---------- thinking ----------

## The nearest hostile within r of `from` that is standing: {"pos", "fid", "body", "car"} or {}.
func _nearest_hostile(m: Dictionary, from: Vector3, r: float, cars := false) -> Dictionary:
	var best := {}
	var bd := r * r
	for h in _m:
		var o: Dictionary = _m[h]
		if o.h == m.h or not (o.state in ["free", "wait", "fight"]) or not _hostile_teams(m.team, o.team):
			continue
		var op: Vector3 = (o.body as Node3D).global_position
		var d := op.distance_squared_to(from)
		if d < bd:
			bd = d
			best = {"pos": op, "fid": o.fid, "body": o.body, "car": false}
	if _hostile_teams(m.team, "player"):
		var pl := _player_body()
		if pl != null and not _player_down():
			var d2 := pl.global_position.distance_squared_to(from)
			if d2 < bd:
				bd = d2
				best = {"pos": pl.global_position, "fid": melee.player_id if melee != null else -1, "body": pl, "car": false}
		elif pl == null and cars:
			var car = game.get("car")
			if car is Node3D:
				var d3 := (car as Node3D).global_position.distance_squared_to(from)
				if d3 < bd:
					best = {"pos": (car as Node3D).global_position, "fid": -1, "body": car, "car": true}
	return best


func _armed(m: Dictionary) -> bool:
	if fists_only or str(m.weapon) == "" or m.mode == "melee":
		return false
	var wp = game.get("weapons")
	return wp is Node and wp.get("enabled") != false


func _ai(m: Dictionary) -> void:
	_sync_fid(m)
	var st: String = m.state
	if not (st in ["free", "wait", "fight"]):
		return
	if int(m.fid) >= 0 and melee.is_down(m.fid):
		return   # lying down in melee (or getting up): melee.gd has them until they stand or are out
	var body: Node3D = m.body
	var p := body.global_position
	var armed := _armed(m)
	match String(m.role):
		"rival":
			if armed:
				_ai_ranged(m, p)
			else:
				var t := _nearest_hostile(m, p, ENGAGE_R)
				_fists(m, t, p)
				if int(m.fid) < 0 and t.is_empty():
					_hunt(m, p)
		"friend":
			var pl := _player_body()
			var t2 := _nearest_hostile(m, p, ENGAGE_R)
			if t2.is_empty() and pl != null and m.mode == "follow":
				t2 = _nearest_hostile(m, pl.global_position, ENGAGE_R * 0.8)
			if m.mode == "guard" and not t2.is_empty() and (t2.pos as Vector3).distance_to(m.post) > GUARD_R:
				t2 = {}
			if armed and not t2.is_empty() and p.distance_to(t2.pos) > CLOSE_R:
				_leave_melee(m)
				_shoot(m, t2, p)
			else:
				_fists(m, t2, p)
			if int(m.fid) < 0 and (t2.is_empty() or armed):
				if m.mode == "guard":
					_go(m, m.post, 0.8, WALK)
				elif pl != null:
					var pp := pl.global_position
					if p.distance_to(pp) > FOLLOW_GAP + 1.0:
						var back := (p - pp)
						back.y = 0.0
						var to := pp + back.normalized() * FOLLOW_GAP if back.length() > 0.01 else pp
						_go(m, to, 0.5, RUN if p.distance_to(pp) > 10.0 else WALK)
					elif t2.is_empty():
						m.goal = null
				else:
					var car = game.get("car")
					if car is Node3D and p.distance_to((car as Node3D).global_position) > 5.0:
						_go(m, (car as Node3D).global_position, 4.0, RUN)
					else:
						m.goal = null


## Into melee near a hostile, out of it when nobody is near.
func _fists(m: Dictionary, t: Dictionary, p: Vector3) -> void:
	if not t.is_empty():
		if int(m.fid) < 0:
			if not _enter_melee(m):
				m.state = "wait"
				_go(m, t.pos, 2.5, WALK)
				return
		if int(t.fid) >= 0:
			melee.set_target(m.fid, t.fid)
		return
	if int(m.fid) >= 0:
		if _nearest_hostile(m, p, DISENGAGE_R).is_empty():
			_leave_melee(m)
	elif m.state == "wait":
		m.state = "free"


## A rival with nobody near: go for the player (or anyone hostile) within HUNT_R, else back to the post.
func _hunt(m: Dictionary, p: Vector3) -> void:
	var t := _nearest_hostile(m, p, HUNT_R, true)
	if not t.is_empty():
		_go(m, t.pos, 1.5, RUN)
	elif m.post != null:
		_go(m, m.post, 2.0, WALK)


func _ai_ranged(m: Dictionary, p: Vector3) -> void:
	var t := _nearest_hostile(m, p, RANGE_R, true)
	if t.is_empty():
		_leave_melee(m)
		_hunt(m, p)
		return
	var d := p.distance_to(t.pos)
	if d < CLOSE_R and not t.car:
		_fists(m, t, p)
		return
	if int(m.fid) >= 0:
		if d < CLOSE_R + 3.0:
			return
		_leave_melee(m)
	_shoot(m, t, p)


## Stand, face and fire if the line is clear; else move up.
func _shoot(m: Dictionary, t: Dictionary, p: Vector3) -> void:
	var body: Node3D = m.body
	var tp: Vector3 = t.pos + Vector3(0, 0.8 if t.car else 1.2, 0)
	var dir := tp - p
	m.yaw = atan2(-dir.x, -dir.z)
	if not _clear_line(body, p + Vector3(0, 1.35, 0), tp, t.body):
		_go(m, t.pos, 3.0, RUN)
		return
	if p.distance_to(t.pos) > RANGE_R * 0.7:
		_go(m, t.pos, RANGE_R * 0.5, WALK)
	else:
		m.goal = null
	var wp = game.get("weapons")
	if wp is Node:
		wp.npc_fire(body, tp, str(m.weapon), float(m.acc))


func _clear_line(body: Node3D, from: Vector3, to: Vector3, target) -> bool:
	if not body.is_inside_tree():
		return false
	var space := body.get_world_3d().direct_space_state
	_ray.from = from
	_ray.to = to
	var ex: Array[RID] = [(body as CollisionObject3D).get_rid()]
	if target is CollisionObject3D:
		ex.append((target as CollisionObject3D).get_rid())
	_ray.exclude = ex
	return space.intersect_ray(_ray).is_empty()


func _go(m: Dictionary, to: Vector3, stop_r: float, speed: float) -> void:
	m.goal = to
	m.stop_r = stop_r
	m.speed = speed


func _enter_melee(m: Dictionary) -> bool:
	if melee == null:
		return false
	var body: CharacterBody3D = m.body
	var def: Dictionary = CREWS[m.crew]
	var fid: int = melee.add_fighter(body, m.fig, m.team, {"hp": m.max_hp, "strength": def.get("strength", 1.0),
		"aggression": def.get("aggression", 1.0), "block_skill": def.get("block", 0.35),
		"ko_out": m.role == "rival", "yaw": body.rotation.y})
	if fid < 0:
		return false
	if float(m.hp) < float(m.max_hp):
		melee.heal(fid, float(m.hp) - float(m.max_hp))
	m.fid = fid
	_by_fid[fid] = m.h
	m.state = "fight"
	m.goal = null
	return true


## melee.clear_all() (main.gd on teleport / new game) drops our fighters without telling us, and the slot may
## then hold someone else: forget a fighter id that is no longer this member's body.
func _sync_fid(m: Dictionary) -> void:
	var fid := int(m.fid)
	if fid < 0 or (melee != null and is_instance_valid(melee) and melee.body_of(fid) == m.body):
		return
	_by_fid.erase(fid)
	m.fid = -1
	if m.state == "fight":
		m.state = "free"
		(m.fig as Figure).play("")


func _leave_melee(m: Dictionary) -> void:
	_sync_fid(m)
	var fid := int(m.fid)
	if fid < 0:
		return
	if melee != null:
		m.hp = maxf(melee.health(fid), 1.0) if m.state == "fight" else 0.0
		melee.remove_fighter(fid)
	_by_fid.erase(fid)
	m.fid = -1
	if m.state == "fight":
		m.state = "free"
		(m.fig as Figure).play("")


func _on_fighter_out(fid: int) -> void:
	if not _by_fid.has(fid):
		return
	var h: int = _by_fid[fid]
	if not _m.has(h):
		_by_fid.erase(fid)
		return
	var m: Dictionary = _m[h]
	m.state = "down"   # before _leave_melee so it does not stand back up
	_leave_melee(m)
	m.hp = 0.0
	_go_down(m, _rng.randf_range(DOWN_MIN, DOWN_MAX))


func _on_shot(h: int, dmg: float, _dir: Vector3, _shooter: Node) -> bool:
	if not _m.has(h):
		return false
	var m: Dictionary = _m[h]
	_sync_fid(m)
	if m.role == "bystander" or not (m.state in ["free", "wait", "fight"]):
		return false
	if int(m.fid) >= 0:
		melee.heal(m.fid, -dmg)
		if melee.health(m.fid) > 0.0:
			return false
		m.state = "down"
		_leave_melee(m)
	else:
		m.hp = float(m.hp) - dmg
		if m.hp > 0.0:
			return false
	m.hp = 0.0
	_go_down(m, SHOT_DOWN + _rng.randf_range(0.0, 1.0))
	return true


func _go_down(m: Dictionary, t: float) -> void:
	m.state = "down"
	m.t = t
	m.goal = null
	var fig: Figure = m.fig
	if fig.action != "knocked_down":   # melee.gd already floored them: do not fall a second time
		fig.play("knocked_down")
	fig.visible = true
	(m.body as CollisionObject3D).collision_layer = 0
	member_down.emit(m.crew, m.h)


# ---------- moving ----------

func _step(m: Dictionary, dt: float) -> void:
	var st: String = m.state
	var body: CharacterBody3D = m.body
	if int(m.fid) >= 0 or not body.is_inside_tree():
		return   # melee moves fighters
	var fig: Figure = m.fig
	var v := Vector3.ZERO
	match st:
		"down":
			m.t = float(m.t) - dt
			if m.t <= 0.0:
				m.state = "getup"
				m.t = GETUP_T
				fig.play("get_up")
			fig.set_motion(0.0, true, 0.0)
			return
		"getup":
			m.t = float(m.t) - dt
			if m.t <= 0.0:
				if m.role == "rival":
					m.state = "stagger"
					m.t = STAGGER_T
					var c: Vector3 = m.post if m.post != null else body.global_position
					var pl := _player_body()
					if pl != null:
						c = pl.global_position
					var away := body.global_position - c
					away.y = 0.0
					m.away = away.normalized() if away.length() > 0.1 else Vector3(cos(float(m.h)), 0.0, sin(float(m.h)))
				else:
					m.hp = 0.4 * float(m.max_hp)
					m.state = "free"
					body.collision_layer = Layers.PEOPLE | Layers.SHOTS
				fig.play("")
			return
		"stagger":
			m.t = float(m.t) - dt
			if m.t <= 0.0:
				remove_member(m.h)
				return
			var wob := sin(float(m.t) * 3.1 + float(m.h)) * 0.55
			var dir := (m.away as Vector3).rotated(Vector3.UP, wob)
			v = dir * STAGGER_SPEED
			m.yaw = atan2(-dir.x, -dir.z)
		_:
			if m.goal != null:
				var to: Vector3 = m.goal - body.global_position
				to.y = 0.0
				var d := to.length()
				if d > float(m.stop_r):
					var spd := float(m.speed) * (0.62 if m.slow else 1.0)
					v = to / d * minf(spd, d * 4.0)
					m.yaw = atan2(-to.x, -to.z)
				else:
					m.goal = null
					if st == "walk":
						m.state = "idle"
	var vy := float(m.vy)
	if body.is_on_floor():
		vy = -0.5
	else:
		vy -= GRAVITY * dt
	body.velocity = Vector3(v.x, vy, v.z)
	body.move_and_slide()
	m.vy = body.velocity.y
	body.rotation.y = lerp_angle(body.rotation.y, float(m.yaw), minf(1.0, dt * 8.0))
	fig.set_motion(Vector2(body.velocity.x, body.velocity.z).length(), body.is_on_floor(), body.velocity.y)
