extends Node3D
## Pedestrians (roadmap 1.7.0, knocks 1.8.0): pooled walkers on the per-tile walking graphs
## (scripts/walk_graph.gd) within about 150 m of the player. They walk the pavements and footpaths, wait at
## crossings for a gap in the traffic (or for cars to stop at marked crossings), cross briskly, step back on to
## the kerb or jump aside when a car comes at them, stop now and then (window shopping), and run off when
## someone near them is knocked down. A car that hits one at speed turns them into a ragdoll
## (scripts/ragdoll.gd); they get up after a few seconds, or are cleared.
## Density follows the setting, the time of day (DayNight.hour) and the place (shops and cafes nearby,
## from data/places.json).
##
## Cost: walkers are plain packed arrays (no node each). The nearest NEAR_FIGS (24) within 40 m of the camera
## get a full scripts/figure.gd figure from a pool of POOL_FIGS (64, two of each look); everyone else is one instance of a single MultiMesh (one
## draw call, colours from a palette in the shader). Each walker thinks 5 times a second (staggered: 1/12 of
## them each frame); moving them is a few float operations a frame. Car hit tests run each physics step only
## for walkers next to a moving car. Feet follow the drawn surface through the heights the walking graph keeps along
## its links (2.1.1): one array read a frame. Only the few links that no graph holds (over a tile's edge, getting
## up after a knock) are sampled with rays, once, when they are taken. No per-frame allocation (people_near() returns a new array per call).
## 2.0.0 skinned characters (docs/CHARACTERS.md): the looks are the eight reference pedestrians
## (figure.gd REF_LOOKS), 12 variations of them and 12 random outfits, each with its outfit, props and far
## stand-in set explicitly; the near figures are the Blender characters (LOD0 within 12 m, LOD1 to 40 m); the far
## crowd is 8 MultiMeshes, one per textured far stand-in (8 draw calls), tinted per look in the shader. A car or
## fist knock starts the ragdoll in the walker's figure pose. Windowed budget check:
##   godot --path . --script res://tools/crowd_test.gd -- --budget [--capsule]
##
## ---------------------------------------------------------------------------------------------
## INTEGRATION (main.gd; the integration agent does this)
##  1. Preloads and fields:
##       const Pedestrians = preload("res://scripts/pedestrians.gd")
##       const WalkGraph = preload("res://scripts/walk_graph.gd")
##       var pedestrians: Node3D
##     (ragdolls first: see scripts/ragdoll.gd; `var ragdolls` must exist on main before pedestrians.setup)
##  2. In _setup_world, after the traffic, player/car_entry and ragdolls are made:
##       pedestrians = Pedestrians.new(); pedestrians.name = "Pedestrians"; add_child(pedestrians)
##       pedestrians.setup(self)
##       traffic.set_people_provider(pedestrians.people_near)
##       pedestrians.set_density(<settings pedestrian density, 0..2, default 1.0>)
##  3. In _job(key) (worker thread), right after `var res := TileBuilder.build(data if data is Array else [], key)`:
##       res["walk"] = WalkGraph.new().build(res, data if data is Array else [], key)
##     (about 30-70 ms per town-centre tile on the worker, measured by tools/walk_graph_real.gd).
##     Skip for key == "global".
##  4. In _tile_ready(key), after `t.state = "ready"`:
##       if res.has("walk"): pedestrians.add_tile(key, res.walk)
##       else: pedestrians.add_tile(key, t)     # builds from segs/roads only (no footways) on a worker task
##  5. At both `tiles.erase(key)` sites (just before them): pedestrians.remove_tile(key)
##  6. On teleport / new game / restart: pedestrians.clear(); ragdolls.clear_all()
##  7. Settings screen: the "pedestrian density" setting calls pedestrians.set_density(f) (0 = none).
##     Quality presets may lower pedestrians.max_count (default 160, low preset 80).
##  8. --autotest: pedestrians.enabled = false keeps the drive test identical (or leave on to test it);
##     the 1.7.0 benchmark reads pedestrians.avg_us() and pedestrians.worst_us.
##  Reads (all optional, checked with get()): game.car_entry.focus_position()/driving(), game.car,
##  game.player, game.traffic.cars, game.daynight.hour, game.ragdolls, game.cam (else the viewport camera).
##  No input actions. Test: godot --headless --path . --script res://tools/crowd_test.gd
## API
##   setup(game), set_density(f 0..2), add_tile(key, graph_or_tile_dict), remove_tile(key), clear()
##   people_near(pos: Vector3, r: float) -> PackedVector3Array   (feet positions: walkers, ragdolls, and the
##       on-foot player; for Traffic.set_people_provider)
##   walker_count(), knock(i, push: Vector3, hit_point := Vector3.INF, by_car := false) -> bool
##   hit_person(centre: Vector3, radius: float, push: Vector3) -> int  (melee: knock whoever is there, -1 none)
##   scare(pos: Vector3, radius: float)  (everyone near runs off for a few seconds)
##   walker_on_line(a, b) -> {} or {"i", "pos"}  (the first walker a bullet from a to b meets; weapons.gd shoot_walker())
##   first_shot(i) -> bool  (true once per walker: their shooting is reported to the police once)
##   walker_position(i), walker_look(i) -> Dictionary, take_walker(i) -> {"pos","yaw","look"} and frees the
##   slot (missions turn a passer-by into a character)
##   signal knocked(index, by_car, speed)
##   Crossings (2.3.2; the list and its kinds: walk_graph.gd set_crossings()):
##   must_give_way(p: Vector3, fwd: Vector2, look: float, speed: float) -> float   (for the traffic: metres along fwd from p
##       to the line where a vehicle has to stand for the next real crossing within look, or INF when it may go on. Zebra:
##       somebody waits or walks, the player on foot too; signals: amber (if it can still stop) and red; island and plain:
##       only while somebody is on the road. Take off half the car's length and brake as for a red light.)
##   crossing_lights(slot, idx) -> {"cars": L_GREEN / L_AMBER / L_RED, "people": bool green man}
##   crossings_near(p: Vector3, r: float) -> Array of {"slot", "idx", "pos", "kind", "a", "b", "dir", "hw"}   (to draw them)
##   Fields: enabled, density, max_count, target_override (-1 auto), focus_override (Vector3.INF: auto),
##   cars_provider (Callable returning an Array of car Node3Ds; default player car + traffic cars),
##   include_player, last_us, worst_us, avg_us().
## ---------------------------------------------------------------------------------------------

signal knocked(index: int, by_car: bool, speed: float)

const WalkGraph = preload("res://scripts/walk_graph.gd")
const Figure = preload("res://scripts/figure.gd")
const Ragdoll = preload("res://scripts/ragdoll.gd")
const Layers = preload("res://scripts/layers.gd")

const MAX_WALKERS := 160
const BASE_COUNT := 110.0
const RADIUS := 150.0
const DRAW_R := 165.0
const FAR_R := 185.0             # new walkers also come in from DRAW_R to here, where nobody is drawn yet
const DESPAWN := 200.0
const CAR_R := 100.0             # walkers dodge the cars this near the player ...
const CAR_LOOK := 190.0          # ... and look out for these before they step on to a road
const NEAR_CARS := 64            # places for the near ones in the car arrays; the far ones come after them
const MAX_CARS := 128
const NEAR_FIGS := 24
## Figures made at set-up: two of every look, so a walker who comes near nearly always finds one already dressed
## (2.0.1; no more than NEAR_FIGS are out at once, the rest are hidden and switched off and cost nothing).
const POOL_FIGS := NLOOKS * 2
const GIVE_PER_FRAME := 3
const LOD := 40.0
const TICK_DIV := 12
const SPAWN_PER_FRAME := 3
const NLOOKS := 32
const HOT_R := 10.0
const SHOT_R := 0.3              # m: how near a walker's middle line a bullet counts
const SHOT_H := 1.75             # m: how tall a walker is to a bullet

const RAY_STEP := 1.5            # m between the ground rays along a link that no graph holds
const SIDE_EASE := 0.6           # m/s: how quickly walkers leave a side of the pavement they cannot use

## Traffic lights of a signal crossing, and how long each part lasts (s).
const L_GREEN := 0
const L_AMBER := 1
const L_RED := 2
const T_REST := 18.0             # green for the cars at least, between two green men
const T_PUSH := 2.5              # from the button to amber, at least
const T_AMBER := 3.0
const T_RED := 1.5               # red before the green man
const T_CLEAR := 3.0             # ... at a junction, which has to empty first
const T_REST_J := 50.0           # as T_REST, at a junction: more than a whole turn of its lights
const T_MAN := 7.0

const S_FREE := 0
const S_WALK := 1
const S_WAIT := 2
const S_CROSS := 3
const S_IDLE := 4
const S_DOWN := 5
const S_GETUP := 6

# the same palettes as Figure.random_look(), indexed so the far shader can colour by index
const SKINS := ["#f1c7a5", "#e3b08b", "#c68a62", "#a86f4c", "#7d4f33", "#5a3825"]
const HAIRS := ["#1a1410", "#3b2a1d", "#6b4a2b", "#a87b45", "#d8c08a", "#8c8c8c", "#b04a28"]
const TOPS := ["#2b4a7a", "#7a1d22", "#e8e6e0", "#2f5d3a", "#d9a21b", "#3a3a40", "#5d3d6b", "#c45c26", "#1d6f80",
	"#9aa3ad", "#14161a", "#b8325a"]
const LEGS := ["#1f2a3d", "#2b2b2b", "#4a4a4a", "#3c4a63", "#6b5a44", "#20232a", "#55606b"]
const SHOES := ["#151515", "#e6e6e6", "#4a3322", "#2a2d33"]

## Far crowd with the skinned characters (2.0.0): one MultiMesh per far stand-in (figure.gd far_key_mesh), its
## baked texture tinted per material key from a per-look palette (NLOOKS x 8 colours, key 7 = untinted).
const FAR_NAMES := ["Far_older_woman", "Far_teen", "Far_worker", "Far_young_woman", "Far_elderly_man",
	"Far_office_woman", "Far_stocky_man", "Far_mum"]
const FAR_TEX_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 pal[256];
varying vec3 col;
void vertex() {
	int lk = clamp(int(INSTANCE_CUSTOM.r + 0.5), 0, 31);
	int key = clamp(int(COLOR.r * 10.0 + 0.5), 0, 7);
	col = pal[lk * 8 + key];
}
void fragment() {
	ALBEDO = texture(tex, UV).rgb * col;
	ROUGHNESS = 0.85;
}
"""
## Extra winter colours for the variations of the reference pedestrians.
const COATS := ["#2c3753", "#1b1c1f", "#2b2b2e", "#4a4632", "#1c1c20", "#3b4532", "#5a2a3a", "#6b2f2a", "#3a4a5a",
	"#5a5048", "#2f3b2f", "#7a6a50", "#23303f", "#4a3a5a"]

const FAR_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform vec3 tops[12];
uniform vec3 legs[7];
uniform vec3 skins[6];
varying vec3 col;
void vertex() {
	int t = clamp(int(INSTANCE_CUSTOM.r + 0.5), 0, 11);
	int l = clamp(int(INSTANCE_CUSTOM.g + 0.5), 0, 6);
	int s = clamp(int(INSTANCE_CUSTOM.b + 0.5), 0, 5);
	col = COLOR.r * legs[l] + COLOR.g * tops[t] + COLOR.b * skins[s];
}
void fragment() {
	ALBEDO = col;
	ROUGHNESS = 0.85;
}
"""

var game: Node = null
var enabled := true
var density := 1.0
var max_count := MAX_WALKERS
var resting := false               # the player flies high up (air.gd): nobody in the streets, until he comes down
var target_override := -1
var focus_override := Vector3.INF
var cars_provider := Callable()
var include_player := true
var ragdolls: Node = null

# timing (microseconds)
var last_us := 0
var worst_us := 0
var _us_sum := 0
var _us_n := 0
var _phys_us := 0
## Part of last_us spent running rendering commands that worker threads had queued (tile uploads: whoever calls
## the renderer next runs them all), part spent handing over the far crowd's buffers (normally well under 0.1 ms;
## it seems to wait while a worker is uploading), and the worst tick without the two: the crowd's own work.
var last_wait_us := 0
var last_upload_us := 0
var worst_own_us := 0
var _wait_rid := RID()
var _trace := false                      # --perftrace: a "PERF crowd" line for every tick over 2.5 ms

# graphs
var _graphs: Array = []          # slot -> walk graph or null
var _key_slot := {}              # Vector2i tile -> slot
var _tasks := {}                 # Vector2i tile -> WorkerThreadPool task id

# walkers (struct of arrays)
var _state := PackedByteArray()
var _g := PackedInt32Array()     # graph slot of node b (the node being walked to)
var _ga := PackedInt32Array()    # graph slot of node a
var _a := PackedInt32Array()
var _b := PackedInt32Array()
var _flag := PackedByteArray()   # flags of the current link
var _pa := PackedVector3Array()
var _pb := PackedVector3Array()
var _dir := PackedVector2Array()
var _len := PackedFloat32Array()
var _t := PackedFloat32Array()
var _spd := PackedFloat32Array()     # personal walking speed
var _cur := PackedFloat32Array()     # speed this frame (for the figure)
var _lat := PackedFloat32Array()
var _latc := PackedFloat32Array()    # _lat as used now: eased to nothing where the pavement is not level across
var _so := PackedVector2Array()      # where the walker was when the link began, off its line: gone by its end (a pavement only)
var _hd := PackedVector2Array()      # the way really walked along the link
var _lim := PackedFloat32Array()     # how far to the side the current link lets anybody walk
var _k0 := PackedFloat32Array()      # where along the current link the road begins (walk_graph.gd adj_k0) ...
var _k1 := PackedFloat32Array()      # ... and ends; 2, 2: no road
var _xi := PackedInt32Array()        # the real crossing the link is (slot * 4096 + index), or -1
var _ps := PackedInt32Array()        # heights along the current link: start in the graph's prof, or -1: _own
var _pn := PackedInt32Array()        # ... steps (negative: read backwards), 0: a straight slope
var _own: Array[PackedFloat32Array] = []
var _off := PackedVector2Array()
var _offt := PackedVector2Array()
var _dodge := PackedFloat32Array()
var _flee := PackedFloat32Array()
var _xclock := PackedFloat32Array()  # when they last came over a road (_clock), and which way: nobody turns round and
var _xway := PackedVector2Array()     # crosses straight back
var recrossed := 0                    # how often somebody did all the same within 30 s (tests)
var _timer := PackedFloat32Array()
var _minwait := PackedFloat32Array()
var _last := PackedFloat32Array()
var _pos := PackedVector3Array()
var _yaw := PackedFloat32Array()
var _look := PackedInt32Array()
var _fig := PackedInt32Array()
var _rd := PackedInt32Array()
var _hot := PackedByteArray()
var _shot := PackedByteArray()       # 1: shot by the player already (stays when they get up)
var _hot_car: Array = []
var _count := 0

var _rng := RandomNumberGenerator.new()
var _clock := 0.0
var _frame := 0
var _target := 0
var _place_k := 1.0
var _shops := {}                 # Vector2i(100 m cell) -> count of shops, cafes, pubs
var _looks: Array[Dictionary] = []
var _look_pal := PackedInt32Array()  # per look: top, legs, skin indices
var _look_k := PackedFloat32Array()  # per look: height scale, build
var _rd_map := {}                    # ragdoll id -> walker index

# figures
var _figs: Array = []
var _fig_owner := PackedInt32Array()
var _fig_look := PackedInt32Array()      # -1 while it is being re-dressed
var _fig_hold := PackedInt32Array()      # walker lying as a ragdoll whose figure this was (kept for getting up), or -1
var _dress_f := -1                       # figure being re-dressed, a few pieces a frame
var _dress_look := -1
var _assign_more := false                # walkers near the camera still wait for a figure: look again next frame
var _sort := PackedInt64Array()
var _want := PackedByteArray()

# far crowd
var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _buf := PackedFloat32Array()
var _far_mms: Array[MultiMesh] = []      # per FAR_NAMES group (textured stand-ins); empty: the box crowd (_mm)
var _far_bufs: Array[PackedFloat32Array] = []   # per group: its own whole instance buffer, made once (2.0.1)
var _look_far := PackedInt32Array()      # per look: far group
var _gcount := PackedInt32Array()

# cars near the focus (refreshed every other frame)
var _cars: Array = []
var _car_p := PackedVector3Array()
var _car_v := PackedVector3Array()
var _car_hl := PackedFloat32Array()
var _car_hw := PackedFloat32Array()
var _ncar := 0
var _nfar := 0                   # those out to CAR_LOOK, from place NEAR_CARS on; looked up every eighth frame

var _shut := {}                  # slot << 20 | node: it lies on a road that only the next square knows of
## Links with something solid across them (_walls()): slot << 24 | link -> until when it holds (tenths of a second) * 8 + what.
## The graphs know the mapped roads and paths; the houses, landmarks and garden walls that came to stand on them, only the world does.
var _wall := {}
var _wall_q: PhysicsRayQueryParameters3D = null
var _wall_no: Array[RID] = []    # parked cars met on the way: people squeeze past those
const W_NEG := 1                 # shut on the side below 0 of the line (as F_OFF_NEG), ...
const W_POS := 2                 # ... on the other side ...
const W_MID := 4                 # ... and in the middle: nobody goes there
const W_CHEST := 0.95            # m over the feet that is looked at: over kerbs, steps and low walls
const W_KEEP := 200              # tenths of a second until a link is looked at again: landmarks arrive after the graph
# real crossings in use: slot * 4096 + index -> ...
var _xwait := {}                 # ... when somebody was last seen waiting there (_clock)
var _xon := {}                   # ... when somebody was last seen on the road
var _xsig := {}                  # signals, by _sig_of(): [phase 0 green, 1 amber, 2 red, 3 green man, 4 clearing; since; pushed at]
var _xmem := {}                  # ... and the crossings (slot * 4096 + index) that change with it
var _xz := {}                    # zebras in use: [since, last seen in use, cars go first until]
## Junctions of the game's own lights where people have pushed the button: Traffic.jkey() -> phase as in _xsig. Traffic holds
## every arm at red meanwhile (Traffic.ped_stage).
var junction_stage := {}
const Z_LONG := 16.0             # s: after so long a stream of people over a zebra ...
const Z_CARS := 6.0              # ... those who come next let the cars go for this long

var _filling := true             # after a start or a jump the streets fill at once, behind the loading screen
var _fill_end := 0.0
var _focus_was := Vector3.INF
var _rays := 0


func setup(g: Node) -> void:
	game = g
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perftrace"):
			_trace = true
	if ragdolls == null and game != null:
		var r = game.get("ragdolls")
		if r is Node:
			ragdolls = r
	if ragdolls == null:
		ragdolls = Ragdoll.new()
		ragdolls.name = "Ragdolls"
		add_child(ragdolls)
		ragdolls.setup(game)
	if not ragdolls.finished.is_connected(_on_ragdoll_finished):
		ragdolls.finished.connect(_on_ragdoll_finished)
	if _state.is_empty():
		_alloc()
		_make_looks()
		_make_figures()
		_make_far()
		_load_places()


func _ready() -> void:
	if _state.is_empty():
		setup(game)


func set_density(f: float) -> void:
	density = clampf(f, 0.0, 2.0)


func walker_count() -> int:
	return _count


func avg_us() -> float:
	return float(_us_sum) / maxf(1.0, float(_us_n))


func reset_stats() -> void:
	_us_sum = 0
	_us_n = 0
	worst_us = 0
	worst_own_us = 0


# ---------- tiles ----------

static func _tile_of(key: String) -> Vector2i:
	var p := key.split("_")
	if p.size() != 2 or not p[0].is_valid_int() or not p[1].is_valid_int():
		return Vector2i(-99999, -99999)
	return Vector2i(int(p[0]), int(p[1]))


## Add a tile's walking graph (a walk_graph.gd object), or a tile Dictionary with "segs" and "roads" (the
## graph is then built on a worker thread, without footways).
func add_tile(key: String, src: Variant) -> void:
	var k := _tile_of(key)
	if k.x == -99999 or src == null:
		return
	if src is Dictionary:
		var d: Dictionary = src
		if not d.has("segs") or not d.has("roads"):
			return
		var data := {"segs": d.segs, "roads": d.roads}
		_tasks[k] = WorkerThreadPool.add_task(_build_task.bind(key, data))
		return
	if src is RefCounted and (src as RefCounted).has_method("nearest"):
		_attach(key, src)


func _build_task(key: String, data: Dictionary) -> void:
	var g = WalkGraph.new().build(data, [], key)
	_attach_from_task.call_deferred(key, g)


func _attach_from_task(key: String, g: RefCounted) -> void:
	var k := _tile_of(key)
	if not _tasks.has(k):
		return   # removed meanwhile
	WorkerThreadPool.wait_for_task_completion(_tasks[k])
	_tasks.erase(k)
	_attach(key, g)


func _attach(key: String, g: RefCounted) -> void:
	var k := _tile_of(key)
	if _key_slot.has(k):
		remove_tile(key)
	var slot := _graphs.find(null)
	if slot < 0:
		slot = _graphs.size()
		_graphs.append(g)
	else:
		_graphs[slot] = g
	_key_slot[k] = slot
	_forget_crossings(slot)
	for x in g.crossings.size():
		if int(g.crossings[x]["kind"]) == WalkGraph.X_SIGNALS:
			var sk := _sig_of(slot * 4096 + x)
			if not _xmem.has(sk):
				_xmem[sk] = PackedInt32Array()
			_xmem[sk].append(slot * 4096 + x)
	_shut_nodes(k, slot)


func remove_tile(key: String) -> void:
	var k := _tile_of(key)
	if _tasks.has(k):
		WorkerThreadPool.wait_for_task_completion(_tasks[k])
		_tasks.erase(k)
	if not _key_slot.has(k):
		return
	var slot: int = _key_slot[k]
	for i in MAX_WALKERS:
		if _state[i] != S_FREE and (_g[i] == slot or _ga[i] == slot):
			_free(i)
	_graphs[slot] = null
	_key_slot.erase(k)
	for w: int in _wall.keys():
		if w >> 24 == slot:
			_wall.erase(w)
	_forget_crossings(slot)


func graph_at(x: float, z: float) -> RefCounted:
	var s = _key_slot.get(Vector2i(floori(x / 1000.0), floori(z / 1000.0)))
	return _graphs[s] if s != null else null


## Remove every walker (teleports, new game). Graphs stay.
func clear() -> void:
	for i in MAX_WALKERS:
		if _state[i] != S_FREE:
			_free(i)
	_filling = true
	_fill_end = _clock + 1.0


func _exit_tree() -> void:
	for k in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[k])
	_tasks.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _wait_rid.is_valid():
		RenderingServer.free_rid(_wait_rid)


# ---------- set-up ----------

func _alloc() -> void:
	# (packed arrays are resized one by one: a cast or an array literal would resize a copy)
	var n := MAX_WALKERS
	_state.resize(n)
	_state.fill(S_FREE)
	_flag.resize(n)
	_flag.fill(0)
	_hot.resize(n)
	_hot.fill(0)
	_shot.resize(n)
	_shot.fill(0)
	_want.resize(n)
	_want.fill(0)
	_g.resize(n)
	_ga.resize(n)
	_a.resize(n)
	_b.resize(n)
	_look.resize(n)
	_fig.resize(n)
	_fig.fill(-1)
	_rd.resize(n)
	_rd.fill(-1)
	_look.fill(0)
	_len.resize(n)
	_len.fill(1.0)
	_t.resize(n)
	_spd.resize(n)
	_cur.resize(n)
	_lat.resize(n)
	_latc.resize(n)
	_so.resize(n)
	_hd.resize(n)
	_lim.resize(n)
	_k0.resize(n)
	_k0.fill(2.0)
	_k1.resize(n)
	_k1.fill(2.0)
	_xi.resize(n)
	_xi.fill(-1)
	_ps.resize(n)
	_pn.resize(n)
	_own.resize(n)
	_dodge.resize(n)
	_flee.resize(n)
	_xclock.resize(n)
	_xway.resize(n)
	_timer.resize(n)
	_minwait.resize(n)
	_last.resize(n)
	_yaw.resize(n)
	_pa.resize(n)
	_pb.resize(n)
	_pos.resize(n)
	_dir.resize(n)
	_off.resize(n)
	_offt.resize(n)
	_hot_car.resize(n)
	_sort.resize(n)


## The crowd's NLOOKS looks: the eight reference pedestrians (figure.gd REF_LOOKS), then variations of them
## (other colours, people, hair, props), then random outfits (figure.gd outfit_for). Every look carries its
## outfit, sex and far stand-in explicitly, so the figure, the ragdoll and the far crowd agree.
func _make_looks() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1807
	_looks.clear()
	_look_pal.resize(NLOOKS * 3)
	_look_k.resize(NLOOKS * 2)
	_look_far.resize(NLOOKS)
	var refs: Array = Figure.REF_LOOKS.keys()
	for i in NLOOKS:
		var t := r.randi() % TOPS.size()
		var l := r.randi() % LEGS.size()
		var s := r.randi() % SKINS.size()
		var lk: Dictionary
		if i < refs.size():
			lk = (Figure.REF_LOOKS[refs[i]] as Dictionary).duplicate(true)
		elif i < 20:
			# a variation: same clothes, someone else in them, other colours
			lk = (Figure.REF_LOOKS[refs[i % refs.size()]] as Dictionary).duplicate(true)
			lk.skin = SKINS[s]
			lk.top = COATS[r.randi() % COATS.size()] if str(lk.outfit[0]) != "hivis" else lk.top
			lk.legs = LEGS[l]
			lk.hair = HAIRS[r.randi() % HAIRS.size()]
			lk.accessory = TOPS[r.randi() % TOPS.size()]
			lk.height = clampf(float(lk.height) + r.randf_range(-0.07, 0.07), 1.52, 1.95)
			lk.build = clampf(float(lk.get("build", 1.0)) + r.randf_range(-0.08, 0.08), 0.85, 1.2)
			var parts: Array = lk.outfit
			if lk.sex == "F":
				for hp in ["long", "bun", "braids", "short_full"]:
					if parts.has(hp):
						parts[parts.find(hp)] = ["long", "bun", "braids", "short_full"][r.randi() % 4]
						break
			if lk.has("prop") and str(lk.prop) != "pushchair" and r.randf() < 0.5:
				lk.erase("prop")
			lk.cast = "none"
		else:
			lk = {"skin": SKINS[s], "hair": HAIRS[r.randi() % HAIRS.size()], "top": (TOPS + COATS)[r.randi() % (TOPS.size() + COATS.size())],
				"legs": LEGS[l], "shoes": SHOES[r.randi() % SHOES.size()],
				"height": clampf(r.randfn(1.72, 0.08), 1.55, 1.95), "build": clampf(r.randfn(1.0, 0.08), 0.85, 1.2),
				"hair_style": ["short", "short", "long", "bald"][r.randi() % 4],
				"sleeves": "short" if r.randf() < 0.2 else "long", "accessory": TOPS[r.randi() % TOPS.size()],
				"cast": "none"}
			var o := Figure.outfit_for(lk)
			lk.sex = o.sex
			lk.outfit = o.parts
			lk.far = o.far
			if r.randf() < 0.15:
				lk.prop = ["prop_shopping_bag", "prop_handbag"][r.randi() % 2]
				lk.hand = "R" if r.randf() < 0.6 else "L"
				lk.prop_colour = ["#b49a6a", "#3a2e28", "#e8e6e0", "#2a2a2c"][r.randi() % 4]
		_looks.append(lk)
		var h := float(lk.get("height", 1.74))
		var b := float(lk.get("build", 1.0))
		_look_pal[i * 3] = t
		_look_pal[i * 3 + 1] = l
		_look_pal[i * 3 + 2] = s
		_look_k[i * 2] = h / 1.78
		_look_k[i * 2 + 1] = b
		_look_far[i] = maxi(FAR_NAMES.find(str(lk.get("far", "Far_teen"))), 0)


func _make_figures() -> void:
	_fig_owner.resize(POOL_FIGS)
	_fig_owner.fill(-1)
	_fig_hold.resize(POOL_FIGS)
	_fig_hold.fill(-1)
	_fig_look.resize(POOL_FIGS)
	for f in POOL_FIGS:
		var fig := Figure.new()
		fig.name = "Walker%d" % f
		fig.configure(_looks[f % NLOOKS])
		_fig_look[f] = f % NLOOKS
		fig.visible = false
		fig.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(fig)
		_figs.append(fig)


func _make_far() -> void:
	_buf.resize(MAX_WALKERS * 16)
	_buf.fill(0.0)
	if Figure.use_skinned and _make_far_textured():
		return
	_make_far_boxes()


## One MultiMesh per far stand-in (8 draw calls), tinted per look in the shader.
func _make_far_textured() -> bool:
	var meshes: Array[ArrayMesh] = []
	for n in FAR_NAMES:
		var m := Figure.far_key_mesh(n)
		if m == null:
			return false
		meshes.append(m)
	var sh := Shader.new()
	sh.code = FAR_TEX_SHADER
	var pal := PackedVector3Array()
	pal.resize(256)
	pal.fill(Vector3.ONE)
	for i in mini(NLOOKS, 32):
		var cols: Dictionary = Figure.look_colours(_looks[i])
		for k in Figure.TINT_KEYS.size():
			var c: Color = (cols[Figure.TINT_KEYS[k]] as Color).srgb_to_linear()
			pal[i * 8 + k] = Vector3(c.r, c.g, c.b)
	_gcount.resize(FAR_NAMES.size())
	# one buffer per group, each the size its MultiMesh wants: handed to the renderer as it is, every frame, so
	# nothing is allocated per frame (2.0.0 cut eight slices out of one long buffer each frame)
	_far_bufs.clear()
	for g in FAR_NAMES.size():
		var fb := PackedFloat32Array()
		fb.resize(MAX_WALKERS * 16)
		fb.fill(0.0)
		_far_bufs.append(fb)
	for g in FAR_NAMES.size():
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("tex", Figure.far_texture(FAR_NAMES[g]))
		mat.set_shader_parameter("pal", pal)
		var mesh: ArrayMesh = meshes[g].duplicate()
		mesh.surface_set_material(0, mat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = MAX_WALKERS
		mm.visible_instance_count = 0
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "FarCrowd_" + str(FAR_NAMES[g]).trim_prefix("Far_")
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.top_level = true
		mmi.custom_aabb = AABB(Vector3(-60000, -500, -60000), Vector3(120000, 2000, 120000))
		add_child(mmi)
		_far_mms.append(mm)
	# _mm stays the first group so older callers (tests) still see a far crowd MultiMesh
	_mm = _far_mms[0]
	_mmi = get_child(get_child_count() - FAR_NAMES.size()) as MultiMeshInstance3D
	return true


func _make_far_boxes() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var arr := box.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var parts := [
		[Color(1, 0, 0), Vector3(0.13, 0.9, 0.16), Vector3(-0.09, 0.45, 0)],
		[Color(1, 0, 0), Vector3(0.13, 0.9, 0.16), Vector3(0.09, 0.45, 0)],
		[Color(0, 1, 0), Vector3(0.4, 0.56, 0.23), Vector3(0, 1.2, 0)],
		[Color(0, 1, 0), Vector3(0.09, 0.58, 0.1), Vector3(-0.25, 1.16, 0)],
		[Color(0, 1, 0), Vector3(0.09, 0.58, 0.1), Vector3(0.25, 1.16, 0)],
		[Color(0, 0, 1), Vector3(0.2, 0.26, 0.22), Vector3(0, 1.62, 0)],
	]
	for p in parts:
		var sc: Vector3 = p[1]
		var at: Vector3 = p[2]
		for k in idx:
			st.set_color(p[0])
			st.set_normal(norms[k])
			st.add_vertex(verts[k] * sc + at)
	var mesh := st.commit()
	var sh := Shader.new()
	sh.code = FAR_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var tops := PackedVector3Array()
	for c in TOPS:
		var l := Color.html(c).srgb_to_linear()
		tops.append(Vector3(l.r, l.g, l.b))
	var legs := PackedVector3Array()
	for c in LEGS:
		var l := Color.html(c).srgb_to_linear()
		legs.append(Vector3(l.r, l.g, l.b))
	var skins := PackedVector3Array()
	for c in SKINS:
		var l := Color.html(c).srgb_to_linear()
		skins.append(Vector3(l.r, l.g, l.b))
	mat.set_shader_parameter("tops", tops)
	mat.set_shader_parameter("legs", legs)
	mat.set_shader_parameter("skins", skins)
	mesh.surface_set_material(0, mat)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = mesh
	_mm.instance_count = MAX_WALKERS
	_mm.visible_instance_count = 0
	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "FarCrowd"
	_mmi.multimesh = _mm
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.top_level = true
	_mmi.custom_aabb = AABB(Vector3(-60000, -500, -60000), Vector3(120000, 2000, 120000))
	add_child(_mmi)


func _load_places() -> void:
	var path := "res://data/places.json"
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Array):
		return
	for p in data:
		if not (p is Array) or (p as Array).size() < 4:
			continue
		if str(p[1]) not in ["shop", "food", "shopping", "station"]:
			continue
		var c := Vector2i(floori(float(p[2]) * 0.1 / 100.0), floori(float(p[3]) * 0.1 / 100.0))
		_shops[c] = int(_shops.get(c, 0)) + 1


## 0.35 (no shops near) .. 1.5 (a busy high street), from the shops and cafes within about 150 m.
func place_factor(x: float, z: float) -> float:
	if _shops.is_empty():
		return 1.0
	var cx := floori(x / 100.0)
	var cz := floori(z / 100.0)
	var n := 0
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			n += int(_shops.get(Vector2i(cx + dx, cz + dz), 0))
	return 0.35 + minf(n / 25.0, 1.0) * 1.15


## People about at this hour, 0..1.
static func time_factor(hour: float) -> float:
	var h := fposmod(hour, 24.0)
	const K := [0.06, 0.04, 0.03, 0.03, 0.04, 0.08, 0.25, 0.6, 0.85, 0.8, 0.9, 1.0, 1.0, 1.0, 1.0, 1.0, 0.95,
		0.95, 0.85, 0.65, 0.5, 0.38, 0.25, 0.12]
	var i := int(h)
	return lerpf(K[i], K[(i + 1) % 24], h - i)


# ---------- frame ----------

func _focus() -> Vector3:
	if focus_override != Vector3.INF:
		return focus_override
	if game != null:
		var ce = game.get("car_entry")
		if ce is Node and (ce as Node).has_method("focus_position"):
			return ce.focus_position()
		var car = game.get("car")
		if car is Node3D:
			return (car as Node3D).global_position
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_position if cam else Vector3.ZERO


func _camera() -> Camera3D:
	if game != null:
		var c = game.get("cam")
		if c is Camera3D:
			return c
	return get_viewport().get_camera_3d() if is_inside_tree() else null


func _process(dt: float) -> void:
	if _state.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	last_upload_us = 0
	_clock += dt
	_frame += 1
	if not enabled or resting:
		if _count > 0:
			clear()
		_mm.visible_instance_count = 0
		for mm in _far_mms:
			mm.visible_instance_count = 0
		return
	var focus := _focus()
	var cam := _camera()
	var cpos := cam.global_position if cam else focus
	var cfwd := -cam.global_transform.basis.z if cam else Vector3.ZERO
	if _frame % 2 == 0:
		_update_cars(focus)
	if _frame % 30 == 1:
		_update_target(focus)
	if _frame % 6 == 2:
		_run_crossings(focus)
	_spawn(focus, cpos, cfwd)
	var t1 := Time.get_ticks_usec()
	var tick := _frame % TICK_DIV
	for i in MAX_WALKERS:
		if _state[i] == S_FREE:
			continue
		if i % TICK_DIV == tick:
			_think(i, focus, cpos, cfwd)
			if _state[i] == S_FREE:
				continue
		_move(i, dt)
	# ten times a second, and every frame while someone near is still without a figure. A figure that has to change
	# clothes does so a few pieces a frame, hidden, while its walker stays a far stand-in (2.0.1)
	var t2 := Time.get_ticks_usec()
	_run_queued()
	var t3 := Time.get_ticks_usec()
	last_wait_us = t3 - t2
	if _dress_f >= 0:
		_dress_tick()
	if _frame % 6 == 3 or _assign_more:
		_assign_figures(cpos)
	var t4 := Time.get_ticks_usec()
	_draw(cpos)
	var t5 := Time.get_ticks_usec()
	var us := t5 - t0 + _phys_us
	if _trace and us > 2500:
		print("PERF crowd %.1f ms (%d of %d walkers): workers' queue %.1f, spawn %.1f, move %.1f, figures %.1f, draw %.1f, upload %.1f, physics %.1f" % [
			us / 1000.0, _count, _target, last_wait_us / 1000.0, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t4 - t3) / 1000.0,
			(t5 - t4 - last_upload_us) / 1000.0, last_upload_us / 1000.0, _phys_us / 1000.0])
	_phys_us = 0
	last_us = us
	worst_us = maxi(worst_us, us)
	worst_own_us = maxi(worst_own_us, us - last_wait_us - last_upload_us)
	_us_sum += us
	_us_n += 1


## Any call to the renderer first runs what the worker threads have queued for it: do that here, where it is timed.
func _run_queued() -> void:
	if not _wait_rid.is_valid():
		_wait_rid = RenderingServer.instance_create()
	RenderingServer.instance_set_visible(_wait_rid, false)


func _update_target(focus: Vector3) -> void:
	if target_override >= 0:
		_target = mini(target_override, mini(max_count, MAX_WALKERS))
		return
	var hour := 13.0
	if game != null:
		var dn = game.get("daynight")
		if dn is Object and dn.get("hour") != null:
			hour = float(dn.get("hour"))
	_place_k = place_factor(focus.x, focus.z)
	_target = clampi(int(BASE_COUNT * density * time_factor(hour) * _place_k), 0, mini(max_count, MAX_WALKERS))


## Can the player see somebody at p? In the picture (or nearly), near enough to be drawn, and no wall between.
func _seen(p: Vector3, cpos: Vector3, cfwd: Vector3) -> bool:
	if cfwd == Vector3.ZERO:
		return false
	var to := p + Vector3.UP * 1.5 - cpos
	var d := to.length()
	if d > DRAW_R + 3.0 or (d > 4.0 and to.dot(cfwd) < 0.25 * d):
		return false
	var world := get_world_3d() if is_inside_tree() else null
	if world == null or world.direct_space_state == null:
		return true
	_rays += 1
	return world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cpos, cpos + to, Layers.SIGHT_MASK)).is_empty()


func _spawn(focus: Vector3, cpos: Vector3, cfwd: Vector3) -> void:
	# the whole street at once only where nobody can see it happen: behind a loading screen, or as the player is moved
	if _focus_was == Vector3.INF or focus.distance_squared_to(_focus_was) > 120.0 * 120.0:
		_filling = true
		_fill_end = _clock + 1.0
	_focus_was = focus
	var hidden: bool = game != null and (game.get("waiting_spawn") == true or game.get("playing") == false)
	if hidden:
		_filling = true
		_fill_end = _clock + 0.3
	elif _filling and _clock > _fill_end and (_count >= _target or (game != null and game.get("waiting_spawn") != null)):
		_filling = false
	if _count >= _target or _key_slot.is_empty():
		return
	var initial := _filling
	var rmin := 12.0 if initial else 45.0
	var made := 0
	_rays = 0
	for attempt in SPAWN_PER_FRAME * 3:
		if made >= SPAWN_PER_FRAME or _count >= _target or _rays >= 3:
			break
		var ang := _rng.randf() * TAU
		var r := sqrt(lerpf(rmin * rmin, RADIUS * RADIUS, _rng.randf()))
		if not initial and _rng.randf() < 0.3:
			r = _rng.randf_range(DRAW_R + 8.0, FAR_R)
		var x := focus.x + cos(ang) * r
		var z := focus.z + sin(ang) * r
		var slot = _key_slot.get(Vector2i(floori(x / 1000.0), floori(z / 1000.0)))
		if slot == null:
			continue
		var g = _graphs[slot]
		var cell: PackedInt32Array = g.cell_at(x, z)
		if cell.is_empty():
			continue
		var n: int = cell[_rng.randi() % cell.size()]
		var w: float = g.weight[n]
		if w <= 0.0 or g.degree(n) == 0 or _shut.has(int(slot) << 20 | n):
			continue
		if _rng.randf() > clampf(w * place_factor(x, z) * 0.6, 0.08, 1.0):
			continue
		var p: Vector3 = g.pos[n]
		if absf(p.y - focus.y) > 40.0 or not _any_way(slot, n):
			continue
		var i := _spawn_at(slot, n)
		if i >= 0 and _state[i] != S_FREE and not initial and _seen(_pos[i], cpos, cfwd):
			_free(i)       # nobody pops up in view (this one was never drawn)
			continue
		made += 1


func _spawn_at(slot: int, n: int) -> int:
	var i := _state.find(S_FREE)
	if i < 0:
		return -1
	var g = _graphs[slot]
	_state[i] = S_WALK
	_count += 1
	_look[i] = _rng.randi() % NLOOKS
	_spd[i] = clampf(_rng.randfn(1.35, 0.17), 0.9, 1.85)
	var k: int = g.kind[n]
	_lat[i] = _rng.randf_range(-0.55, 0.55) if k == WalkGraph.K_PAVE else (_rng.randf_range(-1.8, 1.8) if k == WalkGraph.K_PED else _rng.randf_range(-0.25, 0.25))
	_latc[i] = _lat[i]
	_off[i] = Vector2.ZERO
	_offt[i] = Vector2.ZERO
	_dodge[i] = 0.0
	_flee[i] = 0.0
	_xclock[i] = -1000.0
	_timer[i] = 0.0
	_fig[i] = -1
	_rd[i] = -1
	_hot[i] = 0
	_shot[i] = 0
	_hot_car[i] = null
	_last[i] = _clock - _rng.randf() * 0.2
	_g[i] = slot
	_ga[i] = slot
	_a[i] = -1
	_b[i] = n
	_dir[i] = Vector2.from_angle(_rng.randf() * TAU)
	_pos[i] = g.pos[n]
	_pick_next(i, n, -1, false)
	_so[i] = Vector2.ZERO            # (placed, not walked here)
	_hd[i] = _dir[i]
	_len[i] = maxf(Vector2(_pb[i].x - _pa[i].x, _pb[i].z - _pa[i].z).length(), 0.05)
	if _state[i] == S_WALK:
		_t[i] = _rng.randf() * 0.9 * minf(_k0[i], 1.0)   # start part way along, on this side of any road
	_off[i] = Vector2.ZERO
	_lat[i] = clampf(_lat[i], -_lim[i], _lim[i])
	if (_lat[i] < 0.0 and _flag[i] & WalkGraph.F_OFF_NEG) or (_lat[i] > 0.0 and _flag[i] & WalkGraph.F_OFF_POS):
		_latc[i] = 0.0
	else:
		_latc[i] = _lat[i]
	_pos[i] = _pa[i].lerp(_pb[i], _t[i]) + Vector3(-_dir[i].y, 0.0, _dir[i].x) * _latc[i]
	if _pn[i] != 0:
		_pos[i].y = _foot_y(i, _t[i])
	_yaw[i] = atan2(-_dir[i].x, -_dir[i].y)
	return i


func _free(i: int) -> void:
	if _state[i] == S_FREE:
		return
	if _fig[i] >= 0:
		_release_fig(_fig[i])
	_unhold(i)
	if _rd[i] >= 0:
		_rd_map.erase(_rd[i])
		if ragdolls and ragdolls.is_active(_rd[i]):
			ragdolls.release(_rd[i])
		_rd[i] = -1
	_state[i] = S_FREE
	_hot[i] = 0
	_hot_car[i] = null
	_count -= 1


# ---------- walking ----------

## k: the link's index in slot_a's graph, for the heights along it; -1 when it is in no graph.
## Nobody jumps: the walker stays where they are, and what that place differs from the new line is walked off (_keep_place).
func _set_link(i: int, slot_a: int, a: int, slot_b: int, b: int, flag: int, k := -1) -> void:
	var gb = _graphs[slot_b]
	var was := _dir[i]
	var pa: Vector3 = _pos[i] if a < 0 else (_graphs[slot_a].pos[a] as Vector3)
	var pb: Vector3 = gb.pos[b]
	_ga[i] = slot_a
	_a[i] = a
	_g[i] = slot_b
	_b[i] = b
	_flag[i] = flag
	_pa[i] = pa
	_pb[i] = pb
	var d := Vector2(pb.x - pa.x, pb.z - pa.z)
	var l := d.length()
	_len[i] = maxf(l, 0.05)
	if l > 0.01:
		_dir[i] = d / l
	_t[i] = 0.0
	_k0[i] = 2.0
	_k1[i] = 2.0
	_xi[i] = -1
	var kb: int = gb.kind[b]
	_lim[i] = 0.55 if kb == WalkGraph.K_PAVE else 0.25
	if k >= 0:
		var ga = _graphs[slot_a]
		_ps[i] = ga.adj_prof[k]
		_pn[i] = ga.adj_pn[k]
		if kb == WalkGraph.K_PED and ga.kind[a] == WalkGraph.K_PED:
			_lim[i] = 1.3
		if flag & WalkGraph.F_ROAD:
			_k0[i] = ga.adj_k0[k]
			_k1[i] = ga.adj_k1[k]
			if flag & WalkGraph.F_REAL:
				_xi[i] = slot_a * 4096 + int(ga.xlink.get((mini(a, b) << 20) | maxi(a, b), -1 - slot_a * 4096))
		if absf(fposmod(pb.x + 500.0, 1000.0) - 500.0) < WalkGraph.EDGE or absf(fposmod(pb.z + 500.0, 1000.0) - 500.0) < WalkGraph.EDGE:
			_span_over_edge(i, slot_a, Vector2(pa.x, pa.z), Vector2(pb.x, pb.z))
	else:
		_pn[i] = 0
		_ray_link(i, l)
		# a way that no graph holds can lead over a road too: then it is crossed like any other
		var a2 := Vector2(pa.x, pa.z)
		var b2 := Vector2(pb.x, pb.z)
		var sp: Vector2 = gb.road_span(a2, b2)
		if slot_a != slot_b and _graphs[slot_a] != null:
			var s2: Vector2 = _graphs[slot_a].road_span(a2, b2)
			if s2.x <= 1.0:
				sp = Vector2(minf(sp.x, s2.x), s2.y if sp.x > 1.0 else maxf(sp.y, s2.y))
		if sp.x <= 1.0:
			_flag[i] = flag | WalkGraph.F_ROAD
			_k0[i] = maxf(sp.x - 0.35 / _len[i], 0.0)
			_k1[i] = minf(sp.y + 0.35 / _len[i], 1.0)
	if was.dot(_dir[i]) < -0.5:
		_lat[i] = -_lat[i]        # the other way along: the same side of the pavement has the other sign
		_latc[i] = -_latc[i]
	if k >= 0:
		var w := _walls(slot_a, a, k)
		_flag[i] = _flag[i] | (WalkGraph.F_OFF_NEG if w & W_NEG else 0) | (WalkGraph.F_OFF_POS if w & W_POS else 0)      # off a side that is shut
		# their own line may still meet a post or the corner of a house between those three: then down the middle
		var own := clampf(_lat[i], -_lim[i], _lim[i])
		if absf(own) > 0.05 and not _flag[i] & (WalkGraph.F_OFF_NEG if own < 0.0 else WalkGraph.F_OFF_POS) and is_inside_tree() and get_world_3d().direct_space_state != null \
				and _line_shut(get_world_3d(), _graphs[slot_a], a, k, Vector3(-_dir[i].y, 0.0, _dir[i].x) * own):
			_flag[i] = _flag[i] | WalkGraph.F_OFF_NEG | WalkGraph.F_OFF_POS
	_from_here(i)


## A link at the rim of its square: the road over it may be one of the next square's.
func _span_over_edge(i: int, slot: int, a: Vector2, b: Vector2) -> void:
	for s in _graphs.size():
		if s == slot or _graphs[s] == null:
			continue
		var sp: Vector2 = _graphs[s].road_span(a, b)
		if sp.x > 1.0:
			continue
		var m := 0.35 / _len[i]
		_k0[i] = minf(_k0[i], maxf(sp.x - m, 0.0))
		_k1[i] = minf(sp.y + m, 1.0) if _k1[i] > 1.0 else maxf(_k1[i], minf(sp.y + m, 1.0))
		_flag[i] |= WalkGraph.F_ROAD


## Where two squares meet, a pavement of one can end on a road that only the other has: nobody goes to such a node.
func _shut_nodes(k: Vector2i, slot: int) -> void:
	for key: int in _shut.keys():
		if key >> 20 == slot:
			_shut.erase(key)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var other = _key_slot.get(k + Vector2i(dx, dz))
			if other == null or other == slot:
				continue
			for two: Array in [[slot, other, k + Vector2i(dx, dz)], [other, slot, k]]:
				var g = _graphs[two[0]]
				var near := Rect2(Vector2(two[2]) * 1000.0, Vector2(1000.0, 1000.0)).grow(40.0)
				for n: int in g.edge_nodes:
					if near.has_point(Vector2(g.pos[n].x, g.pos[n].z)) and _graphs[two[1]].on_carriageway(Vector2(g.pos[n].x, g.pos[n].z), 0.2):
						_shut[int(two[0]) << 20 | n] = true


## On a pavement a walker goes from where they stand straight to the end of the link, on their own side: the length and the
## way they face are those of that line, so no foot slides at a corner. Over a road they keep to the link's own line
## (_keep_place), because the kerbs are measured along that.
func _from_here(i: int) -> void:
	var t := maxf(_t[i], 0.0)
	if _flag[i] & WalkGraph.F_ROAD or t > 0.85:
		_keep_place(i)
		return
	var side := Vector2(-_dir[i].y, _dir[i].x) * _latc[i]
	var q := Vector2(_pos[i].x, _pos[i].z) - _off[i]
	var at := _pa[i].lerp(_pb[i], t)
	var so := (q - Vector2(at.x, at.z) - side) / (1.0 - t)
	if so.length() > 6.0:
		_keep_place(i)
		return
	_so[i] = so
	var way := Vector2(_pb[i].x - _pa[i].x, _pb[i].z - _pa[i].z) - so
	var l := way.length()
	_len[i] = maxf(l, 0.05)
	_hd[i] = way / l if l > 0.2 else _dir[i]


func _keep_place(i: int) -> void:
	_so[i] = Vector2.ZERO
	_hd[i] = _dir[i]
	_len[i] = maxf(Vector2(_pb[i].x - _pa[i].x, _pb[i].z - _pa[i].z).length(), 0.05)
	var p := _pa[i].lerp(_pb[i], clampf(_t[i], 0.0, 1.0))
	var d := _dir[i]
	var o := Vector2(_pos[i].x - p.x + d.y * _latc[i], _pos[i].z - p.z - d.x * _latc[i])
	_offt[i] += o - _off[i]
	_off[i] = o


## Height of the feet at t along walker i's link (only when _pn[i] is not 0).
func _foot_y(i: int, t: float) -> float:
	var n := _pn[i]
	if n < 0:
		n = -n
		t = 1.0 - t
	var f := clampf(t, 0.0, 1.0) * n
	var a := mini(int(f), n - 1)
	f -= a
	if _ps[i] < 0:
		var h := _own[i]
		return lerpf(h[a], h[a + 1], f)
	a += _ps[i]
	var pr: PackedFloat32Array = _graphs[_g[i]].prof
	return lerpf(pr[a], pr[a + 1], f)


## Heights along a link that no graph holds: a ray every RAY_STEP metres, once.
func _ray_link(i: int, l: float) -> void:
	if l < RAY_STEP or not is_inside_tree():
		return
	var world := get_world_3d()
	if world == null or world.direct_space_state == null:
		return
	var n := mini(ceili(l / RAY_STEP), 14)
	var h := PackedFloat32Array()
	h.resize(n + 1)
	h[0] = _pa[i].y
	h[n] = _pb[i].y
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.GROUND_MASK
	for s in range(1, n):
		var p := _pa[i].lerp(_pb[i], float(s) / n)
		q.from = p + Vector3.UP * 1.0
		q.to = p + Vector3.DOWN * 3.0
		var hit := world.direct_space_state.intersect_ray(q)
		h[s] = p.y if hit.is_empty() else (hit["position"] as Vector3).y
	_own[i] = h
	_ps[i] = -1
	_pn[i] = n


## What is solid across link k of a graph, which starts at node a: W_... together. Three lines at chest height, one down the
## middle and one on each side as far out as people walk; kept for W_KEEP. Without a world (tests) nothing is.
func _walls(slot: int, a: int, k: int) -> int:
	var key := slot << 24 | k
	var now := int(_clock * 10.0)
	var kept: int = _wall.get(key, -1)
	if kept >= 0 and kept >> 3 > now:
		return kept & 7
	var world := get_world_3d() if is_inside_tree() else null
	if world == null or world.direct_space_state == null:
		return 0
	var g = _graphs[slot]
	var b: int = g.adj[k]
	var pa: Vector3 = g.pos[a]
	var pb: Vector3 = g.pos[b]
	var d := Vector2(pb.x - pa.x, pb.z - pa.z)
	var out := 0
	if d.length() > 0.1:
		d = d.normalized()
		var side := Vector3(-d.y, 0.0, d.x) * (0.6 if g.kind[b] == WalkGraph.K_PAVE else (1.3 if g.kind[a] == WalkGraph.K_PED and g.kind[b] == WalkGraph.K_PED else 0.25))
		for w: int in [W_MID, W_NEG, W_POS]:
			if _line_shut(world, g, a, k, side * (0.0 if w == W_MID else (-1.0 if w == W_NEG else 1.0))):
				out |= w
	_wall[key] = (now + W_KEEP + k % 50) << 3 | out
	return out


## Is anything solid on the line beside link k that is `o` off its middle? It follows the heights along the link.
func _line_shut(world: World3D, g, a: int, k: int, o: Vector3) -> bool:
	var pa: Vector3 = g.pos[a]
	var pb: Vector3 = g.pos[g.adj[k]]
	var steps := 1 if g.adj_pn[k] == 0 else clampi(ceili(pa.distance_to(pb) / 3.0), 1, 6)
	o.y += W_CHEST
	var from := pa + o
	for s in range(1, steps + 1):
		var to := pa.lerp(pb, float(s) / steps)
		if s < steps:
			to.y = g.foot_y(a, k, float(s) / steps)
		to += o
		if _solid_between(world, from, to):
			return true
		from = to
	return false


## Is there a wall, a fence or a house between two places in the air?
func _solid_between(world: World3D, from: Vector3, to: Vector3) -> bool:
	if _wall_q == null:
		_wall_q = PhysicsRayQueryParameters3D.new()
		_wall_q.collision_mask = Layers.WORLD
		_wall_q.hit_back_faces = true
	_wall_q.from = from
	_wall_q.to = to
	for tries in 4:
		_wall_q.exclude = _wall_no
		var hit := world.direct_space_state.intersect_ray(_wall_q)
		if hit.is_empty():
			return false
		if not (hit.collider is Node) or not String((hit.collider as Node).name).contains("Parked"):
			return true
		if _wall_no.size() > 60:
			_wall_no.clear()
		_wall_no.append(hit.rid)
	return false


## Does any way lead on from node n with nothing across its middle? (Nobody is put down inside a house.)
func _any_way(slot: int, n: int) -> bool:
	var g = _graphs[slot]
	for k in range(g.adj_start[n], g.adj_start[n + 1]):
		if not _walls(slot, n, k) & W_MID:
			return true
	return false
## Choose where to go from node `cur` (in graph _g[i]), not back to `prev` unless it is a dead end.
func _pick_next(i: int, cur: int, prev: int, avoid_cross: bool) -> void:
	var slot := _g[i]
	var g = _graphs[slot]
	if g == null:
		_free(i)
		return
	var lo: int = g.adj_start[cur]
	var hi: int = g.adj_start[cur + 1]
	var cp: Vector3 = g.pos[cur]
	var din := _dir[i]
	var total := 0.0
	for k in range(lo, hi):
		var j: int = g.adj[k]
		if (j == prev and hi - lo > 1) or _shut.has(slot << 20 | j) or _walls(slot, cur, k) & W_MID:
			continue
		total += _link_w(g, k, cp, j, din, avoid_cross) * _back_over(i, g, k, cp, j)
	if total <= 0.0 or (hi - lo == 1 and g.adj[lo] == prev):
		# dead end: step across to a neighbouring tile's graph if one is right here, else turn round
		if _hop(i, slot, cur, cp):
			return
		if hi - lo >= 1:
			if _flee[i] <= 0.0 and _clock - _xclock[i] < 1.0:
				_stand_at(i, slot, cur, _rng.randf_range(25.0, 60.0))   # just came over the road to a pavement that ends here
				return
			var k0 := -1
			for k in range(lo, hi):
				if not _walls(slot, cur, k) & W_MID and (k0 < 0 or g.adj[k] == prev):
					k0 = k         # back the way they came, or any way that is open
			if k0 < 0:
				_stand_at(i, slot, cur, W_KEEP * 0.1)   # walls all round (they arrived after the walker): wait and look again
				return
			_set_link(i, slot, cur, slot, g.adj[k0], g.adj_flag[k0], k0)
			_start_link(i)
			return
		_stand_at(i, slot, cur, 3.0)
		return
	var r := _rng.randf() * total
	var take := lo
	for k in range(lo, hi):
		var j: int = g.adj[k]
		if (j == prev and hi - lo > 1) or _shut.has(slot << 20 | j) or _walls(slot, cur, k) & W_MID:
			continue
		take = k
		r -= _link_w(g, k, cp, j, din, avoid_cross) * _back_over(i, g, k, cp, j)
		if r <= 0.0:
			break
	_set_link(i, slot, cur, slot, g.adj[take], g.adj_flag[take], take)
	_start_link(i)


func _link_w(g: RefCounted, k: int, cp: Vector3, j: int, din: Vector2, avoid_cross: bool) -> float:
	var q: Vector3 = g.pos[j]
	var d := Vector2(q.x - cp.x, q.z - cp.z).normalized()
	var w := maxf(1.25 + din.dot(d), 0.08)
	var f: int = g.adj_flag[k]
	if f & WalkGraph.F_ROAD:
		if avoid_cross:
			w *= 0.02
		elif f & (WalkGraph.F_REAL | WalkGraph.F_MARKED):
			w *= 3.0
		else:
			w *= 0.02 if f & (WalkGraph.F_MID | WalkGraph.F_NEARX) else 0.22
	return w


## Hardly ever straight back over a road crossed less than two minutes ago, nor over one to a pavement that leads nowhere.
func _back_over(i: int, g: RefCounted, k: int, cp: Vector3, j: int) -> float:
	if not (g.adj_flag[k] & WalkGraph.F_ROAD):
		return 1.0
	var w := 0.02 if g.adj_start[j + 1] - g.adj_start[j] <= 1 else 1.0
	if _clock - _xclock[i] < 120.0:
		var q: Vector3 = g.pos[j]
		if Vector2(q.x - cp.x, q.z - cp.z).normalized().dot(_xway[i]) < -0.5:
			w *= 0.002
	return w


func _start_link(i: int) -> void:
	if _flag[i] & WalkGraph.F_ROAD and _clock - _xclock[i] < 30.0 and _dir[i].dot(_xway[i]) < -0.5:
		recrossed += 1
	if _flag[i] & WalkGraph.F_ROAD and _k0[i] * _len[i] < 0.1:
		_at_kerb(i)
	else:
		_state[i] = S_WALK         # (up to the kerb first, where there is a road to cross: _move)


## Stop and look.
func _at_kerb(i: int) -> void:
	_state[i] = S_WAIT
	_timer[i] = 0.0
	_minwait[i] = _rng.randf_range(0.3, 2.2) if _flee[i] <= 0.0 else 0.0


func _hop(i: int, slot: int, cur: int, cp: Vector3) -> bool:
	for s in _graphs.size():
		if s == slot or _graphs[s] == null:
			continue
		var n: int = _graphs[s].nearest(cp, 12.0)
		if n >= 0 and _graphs[s].degree(n) > 0 and not _shut.has(s << 20 | n) \
				and not (is_inside_tree() and get_world_3d() != null and get_world_3d().direct_space_state != null \
				and _solid_between(get_world_3d(), cp + Vector3(0.0, W_CHEST, 0.0), _graphs[s].pos[n] + Vector3(0.0, W_CHEST, 0.0))):
			_set_link(i, slot, cur, s, n, 0)
			_start_link(i)
			return true
	return false


func _arrive(i: int) -> void:
	var slot := _g[i]
	var g = _graphs[slot]
	if g == null:
		_free(i)
		return
	var cur := _b[i]
	var prev := _a[i] if _ga[i] == slot else -1
	if _flag[i] & WalkGraph.F_ROAD:
		_xclock[i] = _clock
		_xway[i] = _dir[i]
	if _state[i] == S_WALK and _flee[i] <= 0.0 and _rng.randf() < 0.025 and g.kind[cur] != WalkGraph.K_FOOT:
		# stop for a while (a shop window, a phone call)
		_stand_at(i, slot, cur, _rng.randf_range(2.0, 7.0))
		return
	_pick_next(i, cur, prev, false)


## Stand still at node n of graph slot for `secs` (IDLE); _resume() walks on from there.
func _stand_at(i: int, slot: int, n: int, secs: float) -> void:
	var p: Vector3 = _graphs[slot].pos[n]
	_pa[i] = p
	_pb[i] = p
	_t[i] = 0.0
	_a[i] = n
	_ga[i] = slot
	_b[i] = n
	_g[i] = slot
	_flag[i] = 0
	_k0[i] = 2.0
	_k1[i] = 2.0
	_xi[i] = -1
	_pn[i] = 0
	_state[i] = S_IDLE
	_timer[i] = secs
	_keep_place(i)


func _resume(i: int) -> void:
	if _a[i] >= 0 and _ga[i] == _g[i] and _pa[i].is_equal_approx(_pb[i]):
		_pick_next(i, _a[i], -1, false)
	else:
		_state[i] = S_WALK


func _move(i: int, dt: float) -> void:
	var st := _state[i]
	var p: Vector3
	if st == S_WALK or st == S_CROSS:
		var spd := _spd[i] * (1.3 if st == S_CROSS else 1.0)
		if _flee[i] > 0.0:
			spd = maxf(spd, 3.6)
			_flee[i] -= dt
		_cur[i] = spd
		var t0 := _t[i]
		_t[i] += spd * dt / _len[i]
		if st == S_CROSS:
			if _t[i] >= _k1[i]:
				_state[i] = S_WALK       # over the road
		elif t0 < _k0[i] and _t[i] >= _k0[i]:
			_t[i] = _k0[i]
			_at_kerb(i)
		if _t[i] >= 1.0 and _state[i] != S_WAIT:
			_arrive(i)
			if _state[i] == S_FREE:
				return
			if _state[i] == S_WALK and not _flag[i] & WalkGraph.F_ROAD:
				_t[i] = minf(spd * dt / _len[i], 0.9)    # no standstill at the corner
		p = _pa[i].lerp(_pb[i], minf(_t[i], 1.0))
	else:
		_cur[i] = 0.0
		if _flee[i] > 0.0:
			_flee[i] -= dt
		p = _pa[i].lerp(_pb[i], _t[i])
	if _pn[i] != 0:
		p.y = _foot_y(i, _t[i])
	# keep to one side of the pavement, plus any jump aside
	var o := _off[i]
	if _dodge[i] > 0.0:
		_dodge[i] -= dt
		o = o.move_toward(_offt[i], 3.8 * dt)
	elif o != Vector2.ZERO and (_cur[i] > 0.0 or o.length_squared() > 0.9):      # (standing still, nobody slides, but one who jumped aside steps back)
		_cur[i] = maxf(_cur[i], 0.7)
		o = o.move_toward(Vector2.ZERO, 0.7 * dt)
	_off[i] = o
	var d := _dir[i]
	var l := clampf(_lat[i], -_lim[i], _lim[i])
	if (l < 0.0 and _flag[i] & WalkGraph.F_OFF_NEG) or (l > 0.0 and _flag[i] & WalkGraph.F_OFF_POS):
		l = 0.0
	if absf(p.y - _pos[i].y) > 6.0 * dt:
		p.y = move_toward(_pos[i].y, p.y, 6.0 * dt)       # (up a step, not in one frame)
	if _cur[i] <= 0.0:
		l = _latc[i]
	elif l != _latc[i]:
		l = move_toward(_latc[i], l, SIDE_EASE * dt)
		_latc[i] = l
	var so := _so[i] * (1.0 - clampf(_t[i], 0.0, 1.0))
	p.x += -d.y * l + o.x + so.x
	p.z += d.x * l + o.y + so.y
	_pos[i] = p
	if st == S_WALK or st == S_CROSS or st == S_WAIT:
		var hd := _hd[i] if st != S_WAIT else d
		_yaw[i] = lerp_angle(_yaw[i], atan2(-hd.x, -hd.y), minf(1.0, dt * 7.0))


# ---------- thinking (5 times a second each) ----------

func _think(i: int, focus: Vector3, cpos: Vector3, cfwd: Vector3) -> void:
	var dt := _clock - _last[i]
	_last[i] = _clock
	var p := _pos[i]
	var fd2 := Vector2(p.x - focus.x, p.z - focus.z).length_squared()
	if fd2 > DESPAWN * DESPAWN or absf(p.y - focus.y) > 60.0:
		_free(i)
		return
	if _count > _target + 8 and fd2 > 60.0 * 60.0:
		var to := p - cpos
		if cfwd == Vector3.ZERO or to.dot(cfwd) < 0.0:
			_free(i)
			return
	var st := _state[i]
	if st == S_DOWN:
		return
	if st == S_IDLE:
		_timer[i] -= dt
		if _timer[i] <= 0.0:
			_resume(i)
	elif st == S_GETUP:
		_timer[i] -= dt
		if _timer[i] <= 0.0:
			_state[i] = S_WALK
	elif st == S_WAIT:
		_timer[i] += dt
		if _timer[i] >= _minwait[i] and _crossing_clear(i):
			_state[i] = S_CROSS
		elif _off[i].length_squared() < 0.3 and _dodge[i] <= 0.0 and (_xi[i] < 0 or _timer[i] < 10.0) and _car_wants_room(i):
			# a car going round the corner: a step back from the kerb, or each waits for the other
			_offt[i] = -_dir[i] * 0.94
			_dodge[i] = 0.4
		elif _timer[i] > (20.0 if _xi[i] < 0 else (65.0 if _timer[i] < 10.0 or not _holds_up(i) else 0.0)):
			# gave up waiting: go another way
			if _k0[i] <= 0.02 and _a[i] >= 0 and _a[i] != _b[i] and _ga[i] == _g[i]:
				_pick_next(i, _a[i], _b[i], true)
			else:
				_timer[i] = 0.0
				if _graphs[_ga[i]] != null:
					_turn_round(i)
		if _xi[i] >= 0 and _state[i] == S_WAIT:
			_xwait[_xi[i]] = _clock
	if _xi[i] >= 0 and _state[i] == S_CROSS:
		_xon[_xi[i]] = _clock
	_danger(i)
	# the on-foot player: make room
	if include_player and game != null:
		var pl = game.get("player")
		if pl is Node3D and (pl as Node3D).visible and pl.get("active") == true:
			var pp: Vector3 = (pl as Node3D).global_position
			var away := Vector2(p.x - pp.x, p.z - pp.z)
			var ad := away.length()
			if ad < 1.0 and absf(pp.y - p.y) < 1.5:
				_offt[i] = _off[i] + (away / maxf(ad, 0.01) if ad > 0.01 else Vector2.RIGHT) * (1.1 - ad)
				_dodge[i] = 0.5


## Cars: jump aside, step back on to the kerb, and keep the physics hit test on while one is close.
func _danger(i: int) -> void:
	var p := _pos[i]
	var st := _state[i]
	_hot[i] = 0
	_hot_car[i] = null
	var best_t := 99.0
	var marked := st == S_CROSS and (_flag[i] & WalkGraph.F_MARKED) != 0
	for c in _ncar:
		var cp := _car_p[c]
		if absf(cp.y - p.y) > 3.0:
			continue
		var rel := Vector2(p.x - cp.x, p.z - cp.z)
		var v := Vector2(_car_v[c].x, _car_v[c].z)
		var sp := v.length()
		var dist := rel.length()
		if dist < HOT_R + sp * 0.5 and sp > 0.5:
			_hot[i] = 1
			_hot_car[i] = _cars[c]
		if sp < 1.5:
			continue
		var vd := v / sp
		var along := rel.dot(vd)
		if along < -_car_hl[c] or along > sp * 1.8 + _car_hl[c] + 2.0:
			continue
		var side := rel.x * -vd.y + rel.y * vd.x
		var reach := _car_hw[c] + 1.0
		if absf(side) > reach:
			continue
		var tt := maxf(along - _car_hl[c], 0.0) / sp
		if tt > best_t or (marked and along - _car_hl[c] > sp * sp / 12.0 + 1.0):
			continue       # (on a crossing: it can still stop, and will)
		best_t = tt
		if st == S_CROSS and _t[i] < lerpf(_k0[i], minf(_k1[i], 1.0), 0.4) and tt > 0.35 and _a[i] >= 0:
			# back on to the kerb
			_turn_round(i)
			_flee[i] = 0.6
			st = S_WALK
			continue
		if tt < 0.45:
			continue   # too late to react: frozen to the spot
		# jump aside, away from the car's line; but nobody jumps off the pavement into the road (the car is only going round
		# a bend)
		var perp := Vector2(-vd.y, vd.x) * (1.0 if side >= 0.0 else -1.0)
		var need := reach + 0.6 - absf(side)
		if st != S_CROSS:
			var p2 := Vector2(p.x, p.z)
			var gr = graph_at(p.x, p.z)
			# (nor from its very edge, where a pavement's line runs a little over the kerb)
			if gr != null and not gr.on_carriageway(p2, -0.6) and gr.on_carriageway(p2 + perp * clampf(need, 0.6, 2.8), 0.0):
				continue
		_offt[i] = _off[i] + perp * clampf(need, 0.6, 2.8)
		_dodge[i] = 0.9
		if st == S_CROSS:
			_flee[i] = 1.5   # hurry across


## Does somebody who waits at the kerb stand in the way of a car that has stopped for them? Then both would wait for ever.
func _holds_up(i: int) -> bool:
	for c in _ncar:
		var car = _cars[c] if c < _cars.size() else null
		if not is_instance_valid(car) or not (car.get("f2") is Vector2) or absf(_car_p[c].y - _pos[i].y) > 3.0 or _car_v[c].length_squared() > 0.3:
			continue
		var r := Vector2(_pos[i].x - _car_p[c].x, _pos[i].z - _car_p[c].z)
		var a := r.dot(car.f2)
		if a > 0.0 and a < _car_hl[c] + 4.5 and absf(r.cross(car.f2)) < _car_hw[c] + 1.0:
			return true
	return false


## Does a slow car stand or creep right by somebody who waits at the kerb, with pavement behind them to step back on?
func _car_wants_room(i: int) -> bool:
	var p := Vector2(_pos[i].x, _pos[i].z)
	for c in _ncar:
		if absf(_car_p[c].y - _pos[i].y) > 3.0 or Vector2(_car_v[c].x, _car_v[c].z).length_squared() > 16.0:
			continue
		if Vector2(_car_p[c].x, _car_p[c].z).distance_to(p) < _car_hl[c] + 3.0:
			var gr = graph_at(p.x, p.y)
			return gr != null and not gr.on_carriageway(p - _dir[i] * 0.94, 0.0)
	return false


## Look both ways: is there time to get to the other kerb before any car could be there?
func _crossing_clear(i: int) -> bool:
	var a := _pa[i].lerp(_pb[i], minf(_k0[i], 1.0))
	var b := _pa[i].lerp(_pb[i], minf(_k1[i], 1.0))
	var m := (a + b) * 0.5
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var half := a2.distance_to(b2) * 0.5
	var need := half * 2.0 / maxf(_spd[i] * 1.3, 0.5) + 2.0
	var marked := (_flag[i] & WalkGraph.F_MARKED) != 0
	if _xi[i] >= 0 and int(_graphs[_ga[i]].crossings[_xi[i] & 4095]["kind"]) == WalkGraph.X_SIGNALS:
		var s = _xsig.get(_sig_of(_xi[i]))
		if s == null or int(s[0]) != 3 or _clock - float(s[1]) > T_MAN - 1.0:
			return false       # no green man
	if _xi[i] >= 0 and _xz.has(_xi[i]) and _clock < float(_xz[_xi[i]][2]):
		return false           # the cars' turn
	for c in NEAR_CARS + _nfar:
		if c >= _ncar and c < NEAR_CARS:
			continue
		var cp := _car_p[c]
		if absf(cp.y - m.y) > 3.0:
			continue
		var c2 := Vector2(cp.x, cp.z)
		var rel := Vector2(m.x, m.z) - c2
		var dist := rel.length()
		if dist > half + 160.0:
			continue
		var v := Vector2(_car_v[c].x, _car_v[c].z)
		var sp := v.length()
		if dist < 6.0 + _car_hl[c]:
			# close by: only one that stands clear of a crossing lets people go
			if not marked or sp > 0.8 or c2.distance_to(Geometry2D.get_closest_point_to_segment(c2, a2, b2)) < _car_hl[c] + 0.8:
				return false
			continue
		if sp < 0.8:
			continue
		var along := rel.dot(v) / sp
		if along <= 0.0:
			continue
		var lateral := absf(rel.x * -v.y + rel.y * v.x) / sp
		var room := dist - half - _car_hl[c]
		if lateral > half + 4.0:
			# on another road, or round a bend: it may be turning this way
			if room / maxf(sp, 5.0) < 2.5 and lateral < along * 2.0:
				return false
			continue
		if marked and sp < 3.0 and along - _car_hl[c] > 2.5:
			continue           # stopping for them
		# a slow car may be pulling away
		if maxf(along - _car_hl[c] - 1.0, 0.0) / maxf(sp, minf(sp + 3.0, 9.0)) < need:
			return false
	return true


# ---------- real crossings ----------

func _forget_crossings(slot: int) -> void:
	for d: Dictionary in [_xwait, _xon, _xsig, _xz]:
		for k: int in d.keys():
			if k >= 0 and k >> 12 == slot:
				d.erase(k)
	for sk: int in _xmem.keys():
		var left := PackedInt32Array()
		for k in _xmem[sk]:
			if k >> 12 != slot:
				left.append(k)
		if left.is_empty():
			_xmem.erase(sk)
			_xsig.erase(sk)
		else:
			_xmem[sk] = left


## Signals that change together share one key, below 0; one on its own has the crossing's.
func _sig_of(k: int) -> int:
	var g = _graphs[k >> 12]
	var n := -1 if g == null else int(g.crossings[k & 4095]["grp"])
	return k if n < 0 else -1 - n


## Is a car in traffic standing or driving on a crossing of this group, or just coming off it? No green man until it has gone.
func _strip_busy(sk: int) -> bool:
	var tr = game.get("traffic") if game != null else null
	if tr == null:
		return false
	for k: int in _xmem.get(sk, PackedInt32Array()):
		var x: Dictionary = _graphs[k >> 12].crossings[k & 4095]
		var m: Vector3 = x["pos"]
		for c in tr.cars:
			var p: Vector3 = c.position
			if absf(p.x - m.x) > 45.0 or absf(p.z - m.z) > 45.0 or absf(p.y - m.y) > 4.0:
				continue
			var f: Vector2 = c.f2
			var r := Vector2(m.x - p.x, m.z - p.z)
			var ahead := r.dot(f)          # how far in front of the car's middle the crossing lies
			var turned := absf(f.cross(x["dir"]))
			var still: float = c.speed * c.speed / 9.0 if turned < 0.7 else 0.0      # one that could not stop any more comes first
			if absf(r.cross(x["dir"])) > float(x["hw"]) + 1.5 + turned * c.half_len or ahead > c.half_len + 2.7 + still or ahead < -c.half_len - 1.7 - turned * 2.0:
				continue
			return true
	return false


## Ten times a second: the player on foot at a crossing, and the lights of the signal crossings in use.
func _run_crossings(focus: Vector3) -> void:
	if include_player and game != null:
		var pl = game.get("player")
		if pl is Node3D and (pl as Node3D).visible and pl.get("active") == true:
			var p: Vector3 = (pl as Node3D).global_position
			for x in crossings_near(p, 20.0):
				if absf(p.y - x["pos"].y) > 3.0:
					continue
				var r := Vector2(p.x - x["pos"].x, p.z - x["pos"].z)
				var across := absf(r.cross(x["dir"]))
				if absf(r.dot(x["dir"])) > 1.8 or across > x["hw"] + 1.4:
					continue
				(_xon if across < x["hw"] else _xwait)[int(x["slot"]) * 4096 + int(x["idx"])] = _clock
	var want := {}
	var walk := {}
	for k: int in _xwait:
		if _clock - float(_xwait[k]) < 0.5 and _graphs[k >> 12] != null \
				and int(_graphs[k >> 12].crossings[k & 4095]["kind"]) == WalkGraph.X_SIGNALS:
			var sk := _sig_of(k)
			want[sk] = true
			if not _xsig.has(sk):
				_xsig[sk] = [0, _clock - T_REST_J, _clock]
	for k: int in _xon:
		if _clock - float(_xon[k]) >= 0.5 or _graphs[k >> 12] == null:
			continue
		var kind := int(_graphs[k >> 12].crossings[k & 4095]["kind"])
		if kind == WalkGraph.X_SIGNALS:
			walk[_sig_of(k)] = true
		elif kind == WalkGraph.X_ZEBRA:
			var z = _xz.get(k)
			if z == null or _clock - float(z[1]) > 4.0:
				z = [_clock, _clock, 0.0]
				_xz[k] = z
			z[1] = _clock
			if _clock - float(z[0]) > Z_LONG and _clock > float(z[2]) + Z_LONG:
				z[2] = _clock + Z_CARS
	for k: int in _xsig.keys():
		var s: Array = _xsig[k]
		var t: float = _clock - float(s[1])
		var phase: int = s[0]
		var waits: bool = want.has(k)
		var on: bool = walk.has(k)
		var jn = null
		if _xmem.has(k):
			jn = _graphs[_xmem[k][0] >> 12].crossings[_xmem[k][0] & 4095]["jn"]
		match phase:
			0:
				if waits and s[2] < 0.0:
					s[2] = _clock
				if s[2] >= 0.0 and t >= (T_REST if jn == null else T_REST_J) and _clock - float(s[2]) >= T_PUSH:
					phase = 1
				elif not waits and t > T_REST_J:
					_xsig.erase(k)       # nobody there any more
					continue
			1:
				if t >= T_AMBER: phase = 2
			2:
				if t >= (T_RED if jn == null else T_CLEAR):
					if not _strip_busy(k): phase = 3
					elif t > 14.0: phase = 4      # a queue stands on it: no green man this time
			3:
				if t >= T_MAN: phase = 4
			4:
				if t >= 1.5 and (not on or t > 15.0):
					phase = 0
					s[2] = -1.0
		if phase != int(s[0]):
			s[0] = phase
			s[1] = _clock
			if jn != null:
				if phase == 0: junction_stage.erase(jn)
				else: junction_stage[jn] = phase
	for jk in junction_stage.keys():       # its square has gone
		var lives := false
		for k: int in _xsig:
			lives = lives or (_xmem.has(k) and _graphs[_xmem[k][0] >> 12].crossings[_xmem[k][0] & 4095]["jn"] == jk)
		if not lives:
			junction_stage.erase(jk)


## The lights of a signal crossing now (see the API at the top).
func crossing_lights(slot: int, idx: int) -> Dictionary:
	var s = _xsig.get(_sig_of(slot * 4096 + idx))
	var p := 0 if s == null else int(s[0])
	return {"cars": L_GREEN if p == 0 else (L_AMBER if p == 1 else L_RED), "people": p == 3}


## The real crossings within r of p (at most 100 m), to draw them or to look for one.
func crossings_near(p: Vector3, r: float) -> Array:
	var out := []
	r = minf(r, 100.0)
	for k in _key_slot:
		if p.x < k.x * 1000.0 - r or p.x > k.x * 1000.0 + 1000.0 + r or p.z < k.y * 1000.0 - r or p.z > k.y * 1000.0 + 1000.0 + r:
			continue
		var slot: int = _key_slot[k]
		var g = _graphs[slot]
		if g.crossings.is_empty():
			continue
		var got := {}
		for cx in range(floori((p.x - r) / WalkGraph.XCELL), floori((p.x + r) / WalkGraph.XCELL) + 1):
			for cz in range(floori((p.z - r) / WalkGraph.XCELL), floori((p.z + r) / WalkGraph.XCELL) + 1):
				for i: int in g.xgrid.get(Vector2i(cx, cz), PackedInt32Array()):
					var x: Dictionary = g.crossings[i]
					if got.has(i) or Vector2(x["pos"].x - p.x, x["pos"].z - p.z).length_squared() > r * r:
						continue
					got[i] = true
					out.append({"slot": slot, "idx": i, "pos": x["pos"], "kind": x["kind"], "a": x["a"], "b": x["b"], "dir": x["dir"], "hw": x["hw"]})
	return out


## For the traffic (see the API at the top). No allocation but the look-ups; one or two grid cells a call.
func must_give_way(p: Vector3, fwd: Vector2, look: float, speed: float) -> float:
	var best := INF
	var s := 0.0
	var last := Vector2i(-99999, 0)
	while true:
		var q := Vector2(p.x + fwd.x * s, p.z + fwd.y * s)
		var cell := Vector2i(floori(q.x / WalkGraph.XCELL), floori(q.y / WalkGraph.XCELL))
		if cell != last:
			last = cell
			var slot = _key_slot.get(Vector2i(floori(q.x / 1000.0), floori(q.y / 1000.0)))
			var ids = null if slot == null else _graphs[slot].xgrid.get(cell)
			if ids != null:
				for i: int in ids:
					var x: Dictionary = _graphs[slot].crossings[i]
					var c: Vector3 = x["pos"]
					var r := Vector2(c.x - p.x, c.z - p.z)
					var along := r.dot(fwd)
					if along <= 1.5 or along > look + 3.5 or along >= best + 3.5 or absf(r.cross(fwd)) > float(x["hw"]) + 2.0 \
							or absf(c.y - p.y) > 4.0 or absf(fwd.dot(x["dir"])) < 0.7:
						continue
					var line := maxf(along - 3.5, 0.0)       # the give-way line, 3.5 m before the middle of the crossing
					if _held(int(slot) * 4096 + i, x, line, speed, fwd):
						best = minf(best, line)
		if s >= look:
			break
		s = minf(s + 20.0, look)
	return best


func _held(key: int, x: Dictionary, line: float, speed: float, fwd: Vector2) -> bool:
	if _clock - float(_xon.get(key, -99.0)) < 0.4:
		return true
	var kind: int = x["kind"]
	if kind == WalkGraph.X_SIGNALS:
		var s = _xsig.get(_sig_of(key))
		var phase := 0 if s == null else int(s[0])
		if x["jn"] != null:
			var j := Vector2(x["jn"]) * 0.25
			if (j.x - x["pos"].x) * fwd.x + (j.y - x["pos"].z) * fwd.y < 0.0:
				return phase == 3        # those leaving the junction clear it first
			var tr = game.get("traffic") if game != null else null
			if tr != null and tr.has_method("signal_for"):
				# the junction's own red holds them here too, not on the crossing
				var st: int = tr.signal_on_arm(x["jn"], Vector2(x["pos"].x, x["pos"].z)) if tr.has_method("signal_on_arm") else tr.signal_for(x["jn"], fwd)
				return st == 2 or (st == 1 and line > speed * speed / 7.0)
		return phase > 1 or (phase == 1 and line > speed * speed / 7.0)
	if kind != WalkGraph.X_ZEBRA or (_xz.has(key) and _clock < float(_xz[key][2])):
		return false
	return _clock - float(_xwait.get(key, -99.0)) < 0.4 and line + 1.0 > speed * speed / 12.0


# ---------- cars ----------

func _update_cars(focus: Vector3) -> void:
	_cars.clear()
	var look := _frame % 8 == 0
	if _car_p.size() < MAX_CARS:
		_car_p.resize(MAX_CARS)
		_car_v.resize(MAX_CARS)
		_car_hl.resize(MAX_CARS)
		_car_hw.resize(MAX_CARS)
	if look:
		_nfar = 0
	if cars_provider.is_valid():
		var got = cars_provider.call()
		if got is Array:
			for c in got:
				if c is Node3D:
					_cars.append(c)
	elif game != null:
		var car = game.get("car")
		if car is Node3D and (car as Node3D).is_inside_tree():
			_cars.append(car)
		var tr = game.get("traffic")
		if tr is Node:
			var list = tr.get("cars")
			if list is Array:
				for c in list:
					if not is_instance_valid(c):
						continue
					var d2 := (c as Node3D).global_position.distance_squared_to(focus)
					if d2 < CAR_R * CAR_R:
						_cars.append(c)
					if look and d2 >= (CAR_R - 5.0) * (CAR_R - 5.0) and d2 < CAR_LOOK * CAR_LOOK and _nfar < MAX_CARS - NEAR_CARS:
						_note_car(NEAR_CARS + _nfar, c)
						_nfar += 1
	_ncar = mini(_cars.size(), NEAR_CARS)
	for c in _ncar:
		_note_car(c, _cars[c])


func _note_car(c: int, n: Node3D) -> void:
	_car_p[c] = n.global_position
	_car_v[c] = _vel_of(n)
	var hl = n.get("half_len")
	var hw = n.get("half_w")
	_car_hl[c] = float(hl) if hl != null else 2.2
	_car_hw[c] = float(hw) if hw != null else 0.9


static func _vel_of(n: Node3D) -> Vector3:
	if n is RigidBody3D:
		return (n as RigidBody3D).linear_velocity
	var f2 = n.get("f2")
	if f2 is Vector2:
		var s = n.get("speed")
		var sp := float(s) if s != null else 0.0
		return Vector3(f2.x, 0.0, f2.y) * sp
	var v = n.get("velocity")
	if v is Vector3:
		return v
	return Vector3.ZERO


func _physics_process(_dt: float) -> void:
	if _state.is_empty() or not enabled:
		return
	var t0 := Time.get_ticks_usec()
	for i in MAX_WALKERS:
		if _hot[i] == 0:
			continue
		var st := _state[i]
		if st == S_FREE or st == S_DOWN:
			_hot[i] = 0
			continue
		var c = _hot_car[i]
		if c == null or not is_instance_valid(c):
			_hot[i] = 0
			continue
		var car: Node3D = c
		var v := _vel_of(car)
		var v2 := Vector2(v.x, v.z)
		var sp := v2.length()
		if sp < 0.6:
			continue
		var p := _pos[i]
		var cp := car.global_position
		if absf(cp.y - (p.y + 0.8)) > 2.2:
			continue
		var hl = car.get("half_len")
		var hw = car.get("half_w")
		var half_len := float(hl) if hl != null else 2.2
		var half_w := float(hw) if hw != null else 0.9
		var dirv := v2 / sp
		var c2 := Vector2(cp.x, cp.z)
		var ax := dirv * maxf(half_len - half_w * 0.5, 0.1)
		var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), c2 - ax, c2 + ax)
		var d := q.distance_to(Vector2(p.x, p.z))
		if d > half_w + 0.3:
			continue
		if sp > 3.0:
			var push := v * 1.05 + Vector3(0.0, minf(sp * 0.3, 6.0), 0.0)
			knock(i, push, Vector3(q.x, p.y + 0.9, q.y), true)
		else:
			var away := Vector2(p.x, p.z) - q
			if away.length_squared() < 0.0001:
				away = Vector2(-dirv.y, dirv.x)
			_offt[i] = _off[i] + away.normalized() * (half_w + 0.6 - d)
			_dodge[i] = 0.4
			_flee[i] = 2.5
	_phys_us += Time.get_ticks_usec() - t0


# ---------- knocks ----------

## Turn walker i into a ragdoll pushed by `push` (velocity change, m/s). Returns false if it could not.
func knock(i: int, push: Vector3, hit_point := Vector3.INF, by_car := false) -> bool:
	if i < 0 or i >= MAX_WALKERS or _state[i] == S_FREE or _state[i] == S_DOWN or ragdolls == null:
		return false
	var lk := _look[i]
	var xf := Transform3D(Basis(Vector3.UP, _yaw[i]), _pos[i])
	var get_up := _rng.randf() < (0.85 if push.length() < 14.0 else 0.6)
	# the ragdoll starts in the figure's pose when there is one (copied at knock-down)
	var src: Node3D = _figs[_fig[i]] if _fig[i] >= 0 else null
	var id: int = ragdolls.spawn(xf, _looks[lk], push, hit_point, _rng.randf_range(3.0, 5.5), get_up, src)
	if _fig[i] >= 0:
		_fig_hold[_fig[i]] = i     # they get up in the same figure
		_release_fig(_fig[i])
	_state[i] = S_DOWN
	_rd[i] = id
	_rd_map[id] = i
	_hot[i] = 0
	_hot_car[i] = null
	knocked.emit(i, by_car, push.length())
	scare(_pos[i], 22.0)
	return true


## The first walker on the way of a bullet from a to b: {"i": index, "pos": where it meets them}, or {}. Only called
## when a shot is fired. Walkers have no body, so the caller stops b at the first solid thing.
func walker_on_line(a: Vector3, b: Vector3) -> Dictionary:
	var best := -1
	var at := b
	var way := Vector2(b.x - a.x, b.z - a.z).normalized()       # zero for a shot straight up or down
	var wx := way.x
	var wz := way.y
	var nearest := a.distance_squared_to(b)
	for i in MAX_WALKERS:
		var st := _state[i]
		if st == S_FREE or st == S_DOWN:
			continue
		var p := _pos[i]
		if absf((p.x - a.x) * wz - (p.z - a.z) * wx) > SHOT_R:
			continue          # to the side of the line: nearly everybody
		var near := Geometry3D.get_closest_points_between_segments(a, b, p + Vector3.UP * SHOT_R, p + Vector3.UP * (SHOT_H - SHOT_R))
		if near[0].distance_squared_to(near[1]) > SHOT_R * SHOT_R:
			continue
		var d := a.distance_squared_to(near[0])
		if d < nearest:
			nearest = d
			best = i
			at = near[0]
	return {} if best < 0 else {"i": best, "pos": at}


## True the first time it is asked about a walker, false after that (until somebody new takes the slot).
func first_shot(i: int) -> bool:
	if _shot[i] == 1:
		return false
	_shot[i] = 1
	return true


## Everyone within radius runs off for a few seconds (away from pos).
func scare(at: Vector3, radius: float) -> void:
	for i in MAX_WALKERS:
		var st := _state[i]
		if st == S_FREE or st == S_DOWN:
			continue
		var p := _pos[i]
		var d := Vector2(p.x - at.x, p.z - at.z)
		if d.length_squared() > radius * radius:
			continue
		_flee[i] = _rng.randf_range(3.0, 6.0)
		if st == S_IDLE or st == S_GETUP:
			_resume(i)
		elif st == S_WALK and _dir[i].dot(-d) > 0.3 * d.length() and _a[i] >= 0:
			# walking toward the spot: turn round
			_turn_round(i)


## Walk back the way they came along the current link, from where they are now.
func _turn_round(i: int) -> void:
	var a := _a[i]
	if a < 0 or (a == _b[i] and _ga[i] == _g[i]):
		return      # (getting up: on the way to the nearest node, not along a link)
	# the same link the other way, with the same heights read backwards and the same side of the pavement
	var fl := _flag[i]
	if (fl & (WalkGraph.F_OFF_NEG | WalkGraph.F_OFF_POS)) in [WalkGraph.F_OFF_NEG, WalkGraph.F_OFF_POS]:
		fl ^= WalkGraph.F_OFF_NEG | WalkGraph.F_OFF_POS
	_reverse_link(i, fl)
	_t[i] = 1.0 - clampf(_t[i], 0.0, 1.0)
	_pn[i] = -_pn[i]
	_lat[i] = -_lat[i]
	_latc[i] = -_latc[i]
	if _k0[i] <= 1.0:
		var k := _k0[i]
		_k0[i] = 1.0 - _k1[i]
		_k1[i] = 1.0 - k
	_from_here(i)
	_state[i] = S_WALK


func _reverse_link(i: int, flag: int) -> void:
	var p := _pa[i]
	_pa[i] = _pb[i]
	_pb[i] = p
	var n := _a[i]
	_a[i] = _b[i]
	_b[i] = n
	n = _ga[i]
	_ga[i] = _g[i]
	_g[i] = n
	_dir[i] = -_dir[i]
	_flag[i] = flag

## Melee: knock whoever stands within radius of centre (the nearest). Returns the walker index or -1.
func hit_person(centre: Vector3, radius: float, push: Vector3) -> int:
	var best := -1
	var bd := radius * radius
	for i in MAX_WALKERS:
		var st := _state[i]
		if st == S_FREE or st == S_DOWN:
			continue
		var p := _pos[i] + Vector3(0, 1.0, 0)
		var d := p.distance_squared_to(centre)
		if d < bd:
			bd = d
			best = i
	if best >= 0:
		knock(best, push, centre, false)
	return best


func _on_ragdoll_finished(id: int, xf: Transform3D, got_up: bool) -> void:
	if not _rd_map.has(id):
		return
	var i: int = _rd_map[id]
	_rd_map.erase(id)
	_rd[i] = -1
	if _state[i] != S_DOWN:
		return
	var at := xf.origin
	var cam := _camera()
	if not got_up and (cam == null or not _seen(at, cam.global_position, -cam.global_transform.basis.z)):
		_free(i)       # (nobody vanishes while the player looks: then they get up after all)
		return
	var slot = _key_slot.get(Vector2i(floori(at.x / 1000.0), floori(at.z / 1000.0)))
	var n := -1
	if slot != null:
		n = _graphs[slot].nearest(at, 18.0)
		if n < 0:
			n = _graphs[slot].nearest(at, 80.0)
	if n < 0:
		_free(i)
		return
	_pos[i] = at
	_off[i] = Vector2.ZERO
	_set_link(i, slot, -1, slot, n, 0)
	_a[i] = n
	_yaw[i] = xf.basis.get_euler().y
	_state[i] = S_GETUP
	_timer[i] = 1.3
	_flee[i] = 2.5
	_assign_one(i)
	if _fig[i] >= 0:
		var fig: Figure = _figs[_fig[i]]
		fig.play("get_up")


# ---------- missions ----------

func walker_position(i: int) -> Vector3:
	return _pos[i] if i >= 0 and i < MAX_WALKERS and _state[i] != S_FREE else Vector3.INF


func walker_look(i: int) -> Dictionary:
	return _looks[_look[i]] if i >= 0 and i < MAX_WALKERS and _state[i] != S_FREE else {}


## Hand a passer-by to a mission (it becomes a character there): returns where they were and their look,
## and removes them from the crowd.
func take_walker(i: int) -> Dictionary:
	if i < 0 or i >= MAX_WALKERS or _state[i] == S_FREE or _state[i] == S_DOWN:
		return {}
	var out := {"pos": _pos[i], "yaw": _yaw[i], "look": _looks[_look[i]]}
	_free(i)
	return out


func people_near(centre: Vector3, r: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var r2 := r * r
	for i in MAX_WALKERS:
		var st := _state[i]
		if st == S_FREE or st == S_DOWN:
			continue
		var p := _pos[i]
		if (p.x - centre.x) * (p.x - centre.x) + (p.z - centre.z) * (p.z - centre.z) < r2:
			out.append(p)
	if ragdolls:
		for q in ragdolls.positions():
			if q.distance_squared_to(centre) < r2:
				out.append(q)
	if include_player and game != null:
		var pl = game.get("player")
		if pl is Node3D and pl.get("active") == true and (pl as Node3D).visible:
			var pp: Vector3 = (pl as Node3D).global_position
			if pp.distance_squared_to(centre) < r2:
				out.append(pp)
	return out


# ---------- figures and drawing ----------

func _release_fig(f: int) -> void:
	var o := _fig_owner[f]
	if o >= 0:
		_fig[o] = -1
	_fig_owner[f] = -1
	var fig: Node3D = _figs[f]
	fig.visible = false
	fig.process_mode = Node.PROCESS_MODE_DISABLED


func _unhold(i: int) -> void:
	var f := _fig_hold.find(i)
	if f >= 0:
		_fig_hold[f] = -1


func _assign_one(i: int) -> void:
	_unhold(i)
	if _fig[i] >= 0:
		return
	var cam := _camera()
	if cam and cam.global_position.distance_squared_to(_pos[i]) > LOD * LOD:
		return
	var free := -1
	for f in POOL_FIGS:
		if _fig_owner[f] < 0 and _fig_hold[f] < 0 and _fig_look[f] >= 0:
			free = f
			if _fig_look[f] == _look[i]:
				break
	if free < 0:
		return
	_give_fig(i, free)


func _give_fig(i: int, f: int) -> void:
	var fig: Figure = _figs[f]
	if _fig_look[f] != _look[i]:
		fig.configure(_looks[_look[i]])
		_fig_look[f] = _look[i]
	_fig_owner[f] = i
	_fig[i] = f
	fig.process_mode = Node.PROCESS_MODE_INHERIT
	fig.visible = true
	fig.position = _pos[i]
	fig.rotation = Vector3(0.0, _yaw[i], 0.0)
	fig.play("")


func _assign_figures(cpos: Vector3) -> void:
	var n := 0
	var lim := (LOD + 3.0) * (LOD + 3.0)
	for i in MAX_WALKERS:
		_want[i] = 0
		var st := _state[i]
		if st == S_FREE or st == S_DOWN:
			continue
		var d := cpos.distance_squared_to(_pos[i])
		if d < lim:
			_sort[n] = (int(d * 4.0) << 9) | i
			n += 1
	for k in range(n, MAX_WALKERS):
		_sort[k] = 0x7FFFFFFFFFFFFFFF
	_sort.sort()
	var keep := mini(n, NEAR_FIGS)
	for k in keep:
		_want[_sort[k] & 511] = 1
	for f in POOL_FIGS:
		var o := _fig_owner[f]
		if o >= 0 and _want[o] == 0:
			_release_fig(f)
	var gives := GIVE_PER_FRAME
	_assign_more = false
	for k in keep:
		var i := int(_sort[k] & 511)
		if _fig[i] >= 0:
			continue
		if gives == 0:
			_assign_more = true
			break
		var same := -1
		for f in POOL_FIGS:
			if _fig_look[f] == _look[i] and _fig_owner[f] < 0 and _fig_hold[f] < 0:
				same = f
				break
		if same >= 0:
			_give_fig(i, same)
			gives -= 1
		elif _dress_f < 0:
			_dress_start(_look[i])


## Every figure with this look is out: start changing a spare one (of the look with the most spares).
func _dress_start(lk: int) -> void:
	var best := -1
	var most := 0
	for f in POOL_FIGS:
		if _fig_owner[f] >= 0 or _fig_hold[f] >= 0:
			continue
		var n := 0
		for q in POOL_FIGS:
			if _fig_look[q] == _fig_look[f] and _fig_owner[q] < 0:
				n += 1
		if n > most:
			most = n
			best = f
	if best < 0:
		return
	_dress_f = best
	_dress_look = lk
	_fig_look[best] = -1
	(_figs[best] as Figure).dress_begin(_looks[lk])


## A few pieces of the change of clothes: three a frame at most, no more once 0.4 ms have gone.
func _dress_tick() -> void:
	var fig: Figure = _figs[_dress_f]
	var t0 := Time.get_ticks_usec()
	for k in 3:
		if fig.dress_step():
			_fig_look[_dress_f] = _dress_look
			_dress_f = -1
			_assign_more = true
			return
		if Time.get_ticks_usec() - t0 > 400:
			return

func _draw(cpos: Vector3) -> void:
	var m := 0
	var r2 := DRAW_R * DRAW_R
	_gcount.fill(0)
	# written straight into the member array (no local alias, so no chance of a copy-on-write copy per frame)
	for i in MAX_WALKERS:
		var st := _state[i]
		if st == S_FREE or st == S_DOWN:
			continue
		var p := _pos[i]
		var f := _fig[i]
		if f >= 0:
			var fig: Figure = _figs[f]
			fig.position = p
			fig.rotation.y = _yaw[i]
			fig.set_motion(_cur[i], true, 0.0)
			continue
		if cpos.distance_squared_to(p) > r2:
			continue
		var lk := _look[i]
		var hk := _look_k[lk * 2]
		var bk := _look_k[lk * 2 + 1] * hk
		var c := cos(_yaw[i])
		var s := sin(_yaw[i])
		var o := m * 16
		if not _far_mms.is_empty():
			# textured stand-ins: group by far mesh, the look index in custom.r
			# (a packed array held in an Array is shared, not copied: fb is the group's own buffer. Elements 1, 4, 6,
			# 9 and 13 to 15 are zero from the start and are never written.)
			var g := _look_far[lk]
			var fb: PackedFloat32Array = _far_bufs[g]
			o = _gcount[g] * 16
			_gcount[g] += 1
			fb[o] = c * bk
			fb[o + 2] = s * bk
			fb[o + 3] = p.x
			fb[o + 5] = hk
			fb[o + 7] = p.y
			fb[o + 8] = -s * bk
			fb[o + 10] = c * bk
			fb[o + 11] = p.z
			fb[o + 12] = lk
			m += 1
			continue
		_buf[o] = c * bk
		_buf[o + 1] = 0.0
		_buf[o + 2] = s * bk
		_buf[o + 3] = p.x
		_buf[o + 4] = 0.0
		_buf[o + 5] = hk
		_buf[o + 6] = 0.0
		_buf[o + 7] = p.y
		_buf[o + 8] = -s * bk
		_buf[o + 9] = 0.0
		_buf[o + 10] = c * bk
		_buf[o + 11] = p.z
		_buf[o + 12] = _look_pal[lk * 3]
		_buf[o + 13] = _look_pal[lk * 3 + 1]
		_buf[o + 14] = _look_pal[lk * 3 + 2]
		_buf[o + 15] = 0.0
		m += 1
	var t0 := Time.get_ticks_usec()
	if not _far_mms.is_empty():
		for g in _far_mms.size():
			var mm := _far_mms[g]
			if _gcount[g] > 0:
				RenderingServer.multimesh_set_buffer(mm.get_rid(), _far_bufs[g])
			if mm.visible_instance_count != _gcount[g]:
				mm.visible_instance_count = _gcount[g]
		last_upload_us = Time.get_ticks_usec() - t0
		return
	RenderingServer.multimesh_set_buffer(_mm.get_rid(), _buf)
	_mm.visible_instance_count = m
	last_upload_us = Time.get_ticks_usec() - t0


# ---------- debugging and tests ----------

func state_counts() -> Dictionary:
	var out := {"walk": 0, "wait": 0, "cross": 0, "idle": 0, "down": 0, "getup": 0, "figures": 0}
	var names := ["", "walk", "wait", "cross", "idle", "down", "getup"]
	for i in MAX_WALKERS:
		if _state[i] != S_FREE:
			out[names[_state[i]]] += 1
			if _fig[i] >= 0:
				out["figures"] += 1
	return out
