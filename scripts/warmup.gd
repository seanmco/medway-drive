extends Node3D
## Shader warm-up behind the first loading screen (2.0.1).
##
## The first time a material is drawn the renderer has to compile its shader and build the pipelines for the
## mesh formats it is used with; on a fresh install nothing is in the shader cache yet, so the first minute of
## play used to hitch each time something new came into view (a pedestrian up close, a car door, a boat, a lit
## sign). This node draws one small copy of every kind of surface the game shows, a few frames each, in front
## of the camera while the loading screen still covers the picture:
##
##  1. census: every MeshInstance3D and MultiMeshInstance3D already in the scene when the spawn tiles are ready
##     (terrain, water, roads, walls, roofs, Blender houses, street furniture, trees, parked cars, the landmark
##     models that are in, the player's car with its doors, Sam, the pooled pedestrians with their LOD0, LOD1 and
##     far meshes and tinted clothes, the far crowd MultiMeshes, ragdolls), whether or not it is visible or in
##     range. One copy per "kind": the mesh format and shader of each surface, skinned or not, MultiMesh or not,
##     shadow casting or not. Colours and textures do not make a new kind (they are shader inputs).
##  2. things that are only made later: a body of every car style (doors, lamps, wheels; this also fills
##     CarModel's mesh cache, so the first traffic cars do not build their shapes mid-drive), both boats, the
##     glow, glass and sign materials, and every named landmark material (the lm_*.gd tables).
##  3. Blender models: every .glb in assets/models (landmarks, houses, props, interiors, boats) is loaded here
##     and kept loaded for the session (96 files, 8 MB imported), and one copy of each of its surfaces is drawn.
##     A landmark job that asks for one later gets it from the cache; loading it there, mid-drive, made the main
##     thread create the model's meshes and material shaders in one go (20 to 32 ms).
##  4. sounds: every stream the audio manager can play is loaded (or synthesised) here instead of on first use.
##
## main.gd calls tick() once a frame while its loading screen is up and the spawn tiles are ready, and holds the
## screen until `done`. Nothing runs with the headless (dummy) renderer or with --nowarm. A whole warm-up is
## capped at MAX_MS; whatever is left then is dropped (it will compile on first sight, as before).
## It prints one line: "WARMUP ...".

const BoatModel = preload("res://scripts/boat_model.gd")
const Figure = preload("res://scripts/figure.gd")

const CELL := 0.5                 # grid cell in front of the camera, metres
const COLS := 16
const ROWS := 8
const DIST := 5.0                 # metres in front of the camera
const SHOW_FRAMES := 3            # frames each batch stays up
const STEP_US := 8000             # work per frame, so the loading screen keeps moving ...
const STEP_MOST := 40000          # ... but a quarter of a frame that is long anyway (the workers' uploads), up to this
const MAX_MS := 9000
const LOCK_WAIT_MS := 4000        # patience for the workers' build lock (car shapes, landmark materials)
const MODEL_DIR := "res://assets/models"
## Scripts whose static tables hold shared materials (name -> Material), and the tables' names.
const MAT_SCRIPTS := ["res://scripts/landmarks.gd", "res://scripts/lm_bridges.gd", "res://scripts/lm_chatham.gd",
	"res://scripts/lm_gillingham.gd", "res://scripts/lm_maritime.gd", "res://scripts/lm_rainham.gd",
	"res://scripts/lm_rochester.gd", "res://scripts/lm_strood.gd", "res://scripts/house_kit.gd",
	"res://scripts/missions.gd", "res://scripts/ragdoll.gd", "res://scripts/figure.gd", "res://scripts/car_model.gd", "res://scripts/lm_sv_grain_coast.gd"]
const MAT_TABLES := ["_mats", "_tex_mats", "_surf_mats", "_patrol_mats", "_tints"]
## Functions that fill those tables (no arguments; each guards itself against running twice).
const MAT_FILLERS := {"res://scripts/lm_bridges.gd": "_materials", "res://scripts/lm_rochester.gd": "_materials",
	"res://scripts/lm_maritime.gd": "_materials", "res://scripts/lm_rainham.gd": "_mats", "res://scripts/lm_sv_grain_coast.gd": "_materials"}
## MORE (2.8.0): scripts that make shaders of their own. Compiled at the first model of the area they cost a stop of up to 0.26 s in play,
## drawn here they cost some 600 MB of memory: only where more_wanted() says so, everywhere else the warm-up is that of 2.7.1.
const MORE_MEMORY := 14 * 1024 * 1024 * 1024      # bytes; a PC with 16 GB reports a little less than 16
const MORE_SCRIPTS := [
	"res://scripts/lm_roch_a.gd", "res://scripts/lm_roch_d.gd", "res://scripts/lm_sv_chatham_front.gd", "res://scripts/lm_sv_chatham_brook.gd",
	"res://scripts/lm_sv_canterbury_street.gd", "res://scripts/lm_sv_canterbury_mid.gd", "res://scripts/lm_sv_canterbury_top.gd",
	"res://scripts/lm_sv_grain_homes.gd", "res://scripts/lm_sv_grain_village.gd", "res://scripts/lm_sv_grain_works.gd",
	"res://scripts/lm_sv_tunnel_west.gd", "res://scripts/lm_sv_blueboar.gd", "res://scripts/crossings.gd", "res://scripts/gfc_shop.gd", "res://scripts/lm_chatham.gd"]
const MORE_TABLES := ["_own", "_shaders", "_mat", "_plain", "_all", "_far", "_wire", "_slab_mat", "_lantern_mat", "_paint_mat"]      # (some hold one Material, not a table)
const MORE_FILLERS := {
	"res://scripts/lm_roch_a.gd": "_materials", "res://scripts/lm_roch_d.gd": "_flagstones",
	"res://scripts/lm_sv_chatham_front.gd": "_materials", "res://scripts/lm_sv_chatham_brook.gd": "_materials",
	"res://scripts/lm_sv_canterbury_street.gd": "_materials", "res://scripts/lm_sv_canterbury_mid.gd": "_materials", "res://scripts/lm_sv_canterbury_top.gd": "_materials",
	"res://scripts/lm_sv_grain_homes.gd": "_materials", "res://scripts/lm_sv_grain_village.gd": "_materials", "res://scripts/lm_sv_grain_works.gd": "_materials",
	"res://scripts/lm_sv_tunnel_west.gd": "_materials", "res://scripts/lm_sv_blueboar.gd": "_material", "res://scripts/crossings.gd": "material"}
## Shader files whose material is only made together with a model.
const SHADERS := ["walls", "tiles", "fuel", "fuel_marks", "sv_hoo_house", "sv_hoo_wall", "sv_hoo_leaf", "sv_hoo_lawn", "airfield_light",
	"res://chars/ghosts/ghost.gdshader", "res://chars/ghosts/ghost_depth.gdshader"]
## Kinds of Label3D on signs: [shaded, seen from behind, alpha cut, billboard]. The census copies meshes only.
const SIGNS := [[true, false, Label3D.ALPHA_CUT_DISABLED, BaseMaterial3D.BILLBOARD_DISABLED], [false, false, Label3D.ALPHA_CUT_DISABLED, BaseMaterial3D.BILLBOARD_DISABLED],
	[false, true, Label3D.ALPHA_CUT_DISABLED, BaseMaterial3D.BILLBOARD_DISABLED], [false, false, Label3D.ALPHA_CUT_DISCARD, BaseMaterial3D.BILLBOARD_DISABLED],
	[false, true, Label3D.ALPHA_CUT_DISABLED, BaseMaterial3D.BILLBOARD_ENABLED]]

## The StandardMaterial3D settings (besides its feature and flag switches) that change the generated shader.
const BASE_PROPS := ["shading_mode", "diffuse_mode", "specular_mode", "transparency", "blend_mode", "cull_mode",
	"depth_draw_mode", "billboard_mode", "texture_filter", "detail_blend_mode", "emission_operator",
	"distance_fade_mode", "proximity_fade_enabled", "grow", "uv1_triplanar", "uv2_triplanar", "heightmap_deep_parallax",
	"alpha_antialiasing_mode", "metallic_texture_channel", "roughness_texture_channel", "ao_texture_channel",
	"refraction_texture_channel"]

var game: Node = null
var done := false
var enabled := true
var stats := {"kinds": 0, "scene": 0, "cars": 0, "boats": 0, "models": 0, "materials": 0, "sounds": 0, "ms": 0, "pipelines": 0, "dropped": 0}
## The Blender models, kept loaded for the whole session (see 3 above).
static var _models: Array[PackedScene] = []
var _more := false                # more_wanted() at the start of the warm-up
static var _shader_mats: Array[Material] = []      # of SHADERS, kept for the session

var _started := false
var _t0 := 0
var _pipes0 := 0
var _stage: Node3D = null         # under the camera: the copies on show
var _holder: Node3D = null        # hidden: the things made only to be copied (car bodies, boats)
var _seen := {}                   # kind -> true
var _queue: Array[Node3D] = []    # copies waiting for a place on the grid
var _shown: Array[Node3D] = []
var _show_left := 0
var _steps: Array[Callable] = []
var _step := 0
var _scan: Array = []             # nodes still to look at (census)
var _scan_i := 0
var _styles: Array = []
var _sounds := PackedStringArray()
var _sound_i := 0
var _skels := {}                  # bone count -> stand-in Skeleton3D for skinned copies
var _quad: ArrayMesh = null
var _lock_ms := 0
var _model_paths: Array[String] = []
var _models_listed := false
var _loaded: Array = []           # [path, PackedScene] from _load_models(), waiting for this thread
var _load_lock := Mutex.new()
var _settle := 0
var _gate := 0                    # the first step that needs the spawn tiles
var _slice := STEP_US             # this frame's share of work
var _last := 0
var _fill_i := 0                  # ... the next of MAT_FILLERS
var _more_filled := false
var _filled := false              # _fill_tables has run
var _ids := {}                    # material's instance id -> _shader_id()
var _tiles_in := false


func setup(g: Node) -> void:
	game = g
	enabled = DisplayServer.get_name() != "headless" and not ("--nowarm" in OS.get_cmdline_user_args())
	done = not enabled


## Is there room for MORE? physical: OS.get_memory_info().physical in bytes (-1: unknown), quality: 0 Low to 3 Ultra.
static func more_wanted(physical: int, quality: int) -> bool:
	return physical >= MORE_MEMORY and quality > 0


func finished() -> bool:
	return done


## One frame of warm-up. Returns true when everything has been drawn. While the spawn tiles are still being made
## (tiles_in false) it does the steps that do not need them: the time limit counts from when they are in.
func tick(tiles_in := true) -> bool:
	if done:
		return true
	if not _started:
		_begin()
	if is_instance_valid(_stage):
		_stage.visible = true
	var t0 := Time.get_ticks_usec()
	_slice = clampi((t0 - _last) / 4, STEP_US, STEP_MOST) if _last > 0 else STEP_US
	_last = t0
	if tiles_in and not _tiles_in:
		_tiles_in = true
		_t0 = Time.get_ticks_msec()
	if _tiles_in and Time.get_ticks_msec() - _t0 > MAX_MS:
		stats.dropped = _queue.size() + (_steps.size() - _step)
		_finish()
		return true
	# the batch on show stays up a few frames, then makes way for the next
	if not _shown.is_empty():
		_show_left -= 1
		if _show_left > 0:
			return false
		for p in _shown:
			if is_instance_valid(p):
				p.queue_free()
		_shown.clear()
	# (all that the steps find is shown together: a batch for every few finds took four frames each, and while a landmark
	# job makes its models a frame is a tenth of a second)
	var most := _steps.size() if tiles_in else _gate
	if not _queue.is_empty() and (_step >= most or _queue.size() >= COLS * ROWS):
		_show_batch()
		return false
	while _step < most and Time.get_ticks_usec() - t0 < _slice and _queue.size() < COLS * ROWS:
		if (_steps[_step] as Callable).call():
			_step += 1
	if _step >= _steps.size() and _queue.is_empty() and _shown.is_empty():
		# a few empty frames for pipelines still compiling in the background
		_settle += 1
		if _settle >= 4:
			_finish()
			return true
	return false


## The game went on without the loading screen while a warm-up was part done (it carries on behind the next
## loading screen): nothing of it may be seen meanwhile.
func hold() -> void:
	if not done and is_instance_valid(_stage):
		_stage.visible = false


func _begin() -> void:
	_started = true
	_t0 = Time.get_ticks_msec()
	_pipes0 = _pipelines()
	var cam: Camera3D = game.get("cam")
	_stage = Node3D.new()
	_stage.name = "WarmStage"
	(cam if cam != null else self).add_child(_stage)
	_holder = Node3D.new()
	_holder.name = "WarmHolder"
	_holder.visible = false
	add_child(_holder)
	preload("res://scripts/house_swap.gd").samples(_holder)
	_steps = [_car_step, _fx_step, _boat_step, _model_step, _people_step, _made_start, _census_step, _sound_step, _fill_tables, _material_step,
		_census_start, _census_step, _late_materials]
	_gate = 10
	_more = more_wanted(int(OS.get_memory_info().get("physical", -1)), int(game.get("quality")))
	if _more:
		_steps.push_front(_sign_step)
		_gate += 1
	Figure.request_new()      # the people with a model of their own (Robson): large files, read by another thread from now on
	_styles = CarModel.STYLES.keys() + CarModel.TRAFFIC_ONLY.keys()


func _finish() -> void:
	for p in _shown + _queue:
		if is_instance_valid(p):
			p.queue_free()
	_shown.clear()
	_queue.clear()
	if is_instance_valid(_stage):
		_stage.queue_free()
	if is_instance_valid(_holder):
		_holder.queue_free()
	_skels.clear()
	_scan.clear()
	_ids.clear()
	stats.ms = Time.get_ticks_msec() - _t0
	stats.pipelines = _pipelines() - _pipes0
	stats.kinds = _seen.size()
	done = true
	print("WARMUP %d kinds of surface drawn (%d from the scene, %d car styles, %d boats, %d Blender models, %d shared materials), %d sounds loaded, %d pipelines compiled, %d ms%s" % [
		stats.kinds, stats.scene, stats.cars, stats.boats, stats.models, stats.materials, stats.sounds, stats.pipelines, stats.ms,
		(", %d left undone at the time limit" % stats.dropped) if int(stats.dropped) > 0 else ""])


static func _pipelines() -> int:
	return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS))


## The workers' lock is busy (a landmark job is making models). Waits a moment; true once the patience
## (LOCK_WAIT_MS over the whole warm-up) has run out.
func _lock_wait() -> bool:
	var now := Time.get_ticks_msec()
	if _lock_ms == 0:
		_lock_ms = now
	if now - _lock_ms > LOCK_WAIT_MS:
		return true
	OS.delay_usec(2000)
	return false


# ---------- steps (each returns true when it has finished) ----------

func _census_start() -> bool:
	_scan = game.find_children("*", "GeometryInstance3D", true, false)
	_scan_i = 0
	return true


func _made_start() -> bool:
	_scan = _holder.find_children("*", "GeometryInstance3D", true, false)
	_scan_i = 0
	return true


func _census_step() -> bool:
	var t0 := Time.get_ticks_usec()
	var from_scene: bool = _step >= _gate
	while _scan_i < _scan.size() and Time.get_ticks_usec() - t0 < _slice:
		var n = _scan[_scan_i]
		_scan_i += 1
		if not is_instance_valid(n) or (is_instance_valid(_stage) and _stage.is_ancestor_of(n)):
			continue
		var before := _queue.size()
		_copy(n as GeometryInstance3D)
		if from_scene:
			stats.scene += _queue.size() - before
	if _scan_i >= _scan.size():
		_scan.clear()
		return true
	return false


## One car style per call: a whole body with doors, lamps lit, and a wheel. CarModel's caches are shared with the
## tile workers (parked cars), so their lock is held; if one keeps it for long, the styles that are left are dropped.
func _car_step() -> bool:
	if _styles.is_empty():
		return true
	var lock: Mutex = game.get("park_lock")
	if lock != null and not lock.try_lock():
		if _lock_wait():
			stats.dropped = int(stats.dropped) + _styles.size()
			_styles.clear()
			return true
		return false
	var style: String = _styles.pop_back()
	var parts: Dictionary = CarModel.body(Color(0.45, 0.07, 0.08) if _styles.size() % 2 == 0 else Color(0.6, 0.62, 0.65), 1.0, true, style)
	if lock != null:
		lock.unlock()
	var root: Node3D = parts.get("root")
	if root != null:
		CarModel.set_lights(parts, true)
		var pol = game.get("police")
		if parts.has("beacons") and pol != null:
			(parts.beacons[0][0] as MeshInstance3D).material_override = pol.get("_mat_a")      # a lit beacon
		root.add_child(CarModel.wheel(style))
		var far := MeshInstance3D.new()      # as traffic shows it far off
		far.mesh = TrafficCar.far_mesh(style)
		if parts.get("glb", false):
			CarModel.dress(far, parts)
		root.add_child(far)
		_holder.add_child(root)
		stats.cars += 1
	return _styles.is_empty()


func _boat_step() -> bool:
	for n: Node in PlantKit.samples(): _holder.add_child(n)      # trees and hedges: none may stand near the start
	for style in BoatModel.STYLES:
		var b: Dictionary = BoatModel.build(style)
		if b.get("root") is Node3D:
			_holder.add_child(b.root)
			stats.boats += 1
	return true


## The car's particle effects (exhaust flame, sparks, nitrous purge: CarModel.fx_sample, if this build has it):
## one emitter of each kind, running in front of the camera until the warm-up ends, so their process and draw
## shaders are not compiled the first time the player fires the nitrous.
func _fx_step() -> bool:
	var scr: Script = load("res://scripts/car_model.gd")
	for m in scr.get_script_method_list():
		if m.name == "fx_sample" and (m.args as Array).is_empty():
			var fx = scr.call("fx_sample")
			if fx is Node3D and is_instance_valid(_stage):
				_stage.add_child(fx)
				(fx as Node3D).position = Vector3(-0.5, 0.0, -DIST + 1.5)
			break
	return true


## One sign of each kind in front of the camera until the warm-up ends.
func _sign_step() -> bool:
	for i in SIGNS.size():
		var l := Label3D.new()
		l.text = "A"
		l.font_size = 48
		l.outline_size = 0
		l.shaded = SIGNS[i][0]
		l.double_sided = SIGNS[i][1]
		l.alpha_cut = SIGNS[i][2]
		l.billboard = SIGNS[i][3]
		_stage.add_child(l)
		l.position = Vector3(float(i) - 2.0, 1.0, -DIST - 1.0)
	return true


## Every Blender model: loaded (and kept), one instance put in the hidden holder for the census that follows.
## In an exported game the folder lists "name.glb.import" (or "name.glb.remap"), so those endings are taken off.
func _model_step() -> bool:
	if _model_paths.is_empty() and not _models_listed:
		_models_listed = true
		var seen := {}
		for f in DirAccess.get_files_at(MODEL_DIR):
			var n := f.trim_suffix(".import").trim_suffix(".remap")
			if n.begins_with("car_"):
				continue      # the game shows these through assets/cars (_car_step), never the .glb itself
			if n.ends_with(".glb") and not seen.has(n):
				seen[n] = true
				_model_paths.append(MODEL_DIR + "/" + n)
		game._worker(_load_models.bind(_model_paths.duplicate()))
	var t0 := Time.get_ticks_usec()
	while not _model_paths.is_empty() and Time.get_ticks_usec() - t0 < _slice:
		_load_lock.lock()
		var got: Array = _loaded.pop_front() if not _loaded.is_empty() else []
		_load_lock.unlock()
		if got.is_empty():
			break              # not in yet: the next frame
		_model_paths.pop_back()
		var ps := got[1] as PackedScene
		if ps == null:
			continue
		_models.append(ps)
		var inst := ps.instantiate()
		if inst is Node:
			# only the surfaces are wanted: a model's own collision must not stand in the world at the holder's place
			for body in inst.find_children("*", "CollisionObject3D", true, false):
				body.free()
			_holder.add_child(inst)
			stats.models += 1
	return _model_paths.is_empty()


## One of each of the people with a model of their own, in the hidden holder: figure.gd's tables of them are filled here, and
## the census draws their skin, hair and cloth. Waits for the files asked for in _begin().
func _people_step() -> bool:
	for kind in Figure.always_new():
		if ResourceLoader.load_threaded_get_status(Figure.NEW_MODELS[kind].file) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			OS.delay_usec(1000)
			return false
	for kind in Figure.always_new():
		if Figure.load_new([kind]):
			var f: Node3D = Figure.new()
			f.configure({"model": kind})
			_holder.add_child(f)
	return true


## Worker: every model, one after another. Not on the main thread (until 2.3 it was): its load() can wait for a worker that
## has the same file in hand for a landmark, while that worker waits for the main thread to take its uploads, both for ever.
func _load_models(paths: Array) -> void:
	for path: String in paths:
		if game._closing: return
		var ps = load(path) if ResourceLoader.exists(path) else null
		_load_lock.lock()
		_loaded.append([path, ps])
		_load_lock.unlock()


## Ask the landmark scripts to make their named materials now (they would on their first model otherwise).
func _fill_tables() -> bool:
	if _filled and _more:
		return _more_filled or _fill_more()
	var lock: Mutex = game.get("build_lock")
	if lock != null and not lock.try_lock():
		return _lock_wait()
	for path in MAT_FILLERS:
		if not ResourceLoader.exists(path):
			continue
		var scr: Script = load(path)
		for m in scr.get_script_method_list():
			if m.name == MAT_FILLERS[path] and (m.args as Array).is_empty():
				scr.call(MAT_FILLERS[path])
				break
	_filled = true
	if lock != null:
		lock.unlock()
	return not _more or _fill_more()


## The same for MORE: one script a step, for each has its shaders to compile.
func _fill_more() -> bool:
	var lock: Mutex = game.get("build_lock")
	if lock != null and not lock.try_lock():
		return _lock_wait()
	var path: String = MORE_FILLERS.keys()[_fill_i]
	if ResourceLoader.exists(path):
		var scr: Script = load(path)
		for m in scr.get_script_method_list():
			if m.name == MORE_FILLERS[path] and (m.args as Array).is_empty():
				scr.call(MORE_FILLERS[path])
				break
	_fill_i += 1
	if _fill_i >= MORE_FILLERS.size():
		_fill_i = 0
		# some that are only made with their model
		var lamps := Node3D.new()
		LmChatham._fire_station_lamps(lamps)
		lamps.free()
		GfcShop._build(Transform3D.IDENTITY)
		LmGillingham._surf_mat(LmGillingham.S_STOCK)      # the ME7 house fronts: a photo and the flat paint
		LmGillingham._surf_mat(LmGillingham.S_PAINT)
		if _shader_mats.is_empty():
			for n: String in SHADERS:
				var m := ShaderMaterial.new()
				m.shader = load(n if n.begins_with("res://") else "res://shaders/%s.gdshader" % n)
				_shader_mats.append(m)
		_more_filled = true
	if lock != null:
		lock.unlock()
	return _more_filled


## Materials made since then by the landmark jobs of the tiles that are in. A job that is still busy is not waited for (it
## holds the lock for up to seconds, and the tables of all the landmark scripts are filled already).
func _late_materials() -> bool:
	if (not _filled or (_more and not _more_filled)) and not _fill_tables():
		return false
	var lock: Mutex = game.get("build_lock")
	if lock == null:
		return _material_step()
	if lock.try_lock():
		_material_step()
		lock.unlock()
	return true


## Every shared material on a small square: the game's own (glow, glass, signs, roofs, works) and the landmark,
## house, figure and car tables.
func _material_step() -> bool:
	var mats := []
	for k in ["glow_mat", "_glass_mat", "roof_mat", "works_mat", "earth_mat", "tube_mat", "tiles_mat", "wall_mat", "sign_mat"]:
		var m = game.get(k)
		if m is Material:
			mats.append(m)
	for k in ["glow_mats", "_sign_mats"]:
		var d = game.get(k)
		if d is Dictionary:
			for m in (d as Dictionary).values():
				if m is Material:
					mats.append(m)
	for path in MAT_SCRIPTS + MORE_SCRIPTS if _more else MAT_SCRIPTS:
		if not ResourceLoader.exists(path):
			continue
		var scr: Script = load(path)
		for tname in MAT_TABLES + MORE_TABLES if _more else MAT_TABLES:
			var d = scr.get(tname)
			if d is Dictionary:
				for m in (d as Dictionary).values():
					if m is Material:
						mats.append(m)
			elif _more and d is Material:
				mats.append(d)
	if _more:
		mats.append_array(_shader_mats)
	for m in mats:
		var key := "quad|" + _shader_id(m)
		if _seen.has(key):
			continue
		_seen[key] = true
		var mi := MeshInstance3D.new()
		mi.mesh = _square()
		mi.material_override = m
		mi.scale = Vector3.ONE * CELL * 0.8
		_queue.append(mi)
		stats.materials += 1
	return true


func _sound_step() -> bool:
	var audio = game.get("audio")
	if audio == null or not audio.has_method("preload_names"):
		return true
	if _sounds.is_empty():
		_sounds = audio.preload_names()
		_sound_i = 0
	var t0 := Time.get_ticks_usec()
	while _sound_i < _sounds.size() and Time.get_ticks_usec() - t0 < _slice:
		audio.stream(_sounds[_sound_i])
		_sound_i += 1
		stats.sounds += 1
	return _sound_i >= _sounds.size()


# ---------- copies ----------

func _shader_id(m: Material) -> String:
	if m == null:
		return "-"
	var id := m.get_instance_id()
	if not _ids.has(id):
		_ids[id] = _shader_kind(m)
	return _ids[id]


static func _shader_kind(m: Material) -> String:
	if m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		return "s%d" % (sh.get_rid().get_id() if sh != null else 0)
	if m is BaseMaterial3D:
		# materials with the same features share one generated shader: the features are the kind
		var b := m as BaseMaterial3D
		var bits := PackedStringArray()
		for prop in BASE_PROPS:
			var v = b.get(prop)
			bits.append(str(int(v)) if (v is bool or v is int) else str(v))
		for f in BaseMaterial3D.FEATURE_MAX:
			bits.append("1" if b.get_feature(f) else "0")
		for f in BaseMaterial3D.FLAG_MAX:
			bits.append("1" if b.get_flag(f) else "0")
		return "b" + "".join(bits) + ("o" if m is ORMMaterial3D else "")
	return "m%d" % m.get_instance_id()


func _mesh_kind(mesh: Mesh, gi: GeometryInstance3D, mi: MeshInstance3D) -> String:
	var parts := PackedStringArray()
	for s in mesh.get_surface_count():
		var fmt := 0
		if mesh is ArrayMesh:
			fmt = (mesh as ArrayMesh).surface_get_format(s) & 0x3FFFFFF
		var m: Material = gi.material_override
		if m == null and mi != null:
			m = mi.get_active_material(s)
		if m == null:
			m = mesh.surface_get_material(s)
		parts.append("%d:%s" % [fmt, _shader_id(m)])
	return "%s|%s|%s" % [mesh.get_class(), "|".join(parts), _shader_id(gi.material_overlay)]


func _copy(gi: GeometryInstance3D) -> void:
	if gi == null:
		return
	var p: GeometryInstance3D = null
	var box := AABB()
	if gi is MeshInstance3D:
		var src := gi as MeshInstance3D
		if src.mesh == null or src.mesh.get_surface_count() == 0:
			return
		var sk: Skeleton3D = null
		if src.skin != null and not src.skeleton.is_empty() and src.has_node(src.skeleton):
			sk = src.get_node(src.skeleton) as Skeleton3D
		var key := "mi|%s|%s|%s" % ["sk" if sk != null else "", "sh" if src.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else "", _mesh_kind(src.mesh, src, src)]
		if _seen.has(key):
			return
		_seen[key] = true
		var mi := MeshInstance3D.new()
		mi.mesh = src.mesh
		for s in src.mesh.get_surface_count():
			var ov := src.get_surface_override_material(s)
			if ov != null:
				mi.set_surface_override_material(s, ov)
		if sk != null:
			mi.skin = src.skin
			mi.set_meta(&"warm_skel", sk)
		box = src.mesh.get_aabb()
		p = mi
	elif gi is MultiMeshInstance3D:
		var mm: MultiMesh = (gi as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null or mm.mesh.get_surface_count() == 0:
			return
		var key := "mm|%d%d%d|%s|%s" % [int(mm.transform_format), int(mm.use_colors), int(mm.use_custom_data),
			"sh" if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else "", _mesh_kind(mm.mesh, gi, null)]
		if _seen.has(key):
			return
		_seen[key] = true
		var one := MultiMesh.new()
		one.transform_format = mm.transform_format
		one.use_colors = mm.use_colors
		one.use_custom_data = mm.use_custom_data
		one.mesh = mm.mesh
		one.instance_count = 1
		one.set_instance_transform(0, Transform3D.IDENTITY)
		if mm.use_colors:
			one.set_instance_color(0, Color.WHITE)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = one
		box = mm.mesh.get_aabb()
		p = mmi
	else:
		return
	p.material_override = gi.material_override
	p.material_overlay = gi.material_overlay
	p.cast_shadow = gi.cast_shadow
	var big := maxf(maxf(box.size.x, box.size.y), maxf(box.size.z, 0.001))
	var k := CELL * 0.8 / big
	p.scale = Vector3.ONE * k
	p.set_meta(&"warm_mid", box.get_center() * k)
	_queue.append(p)


## A skeleton with the same bones as src, for the skinned copies to hang on (a skinned surface is its own kind).
func _skeleton_like(src: Skeleton3D) -> Skeleton3D:
	var n := src.get_bone_count()
	if _skels.has(n) and is_instance_valid(_skels[n]):
		return _skels[n]
	var sk := Skeleton3D.new()
	for i in n:
		sk.add_bone(src.get_bone_name(i))
	for i in n:
		sk.set_bone_parent(i, src.get_bone_parent(i))
		sk.set_bone_rest(i, src.get_bone_rest(i))
	sk.reset_bone_poses()
	_stage.add_child(sk)
	_skels[n] = sk
	return sk


func _show_batch() -> void:
	var n := mini(_queue.size(), COLS * ROWS)
	for i in n:
		var p: Node3D = _queue[i]
		if not is_instance_valid(p):
			continue
		var cell := Vector3((i % COLS - COLS * 0.5 + 0.5) * CELL, (i / COLS - ROWS * 0.5 + 0.5) * CELL, -DIST)
		var mid: Vector3 = p.get_meta(&"warm_mid", Vector3.ZERO)
		if p.has_meta(&"warm_skel"):
			var src = p.get_meta(&"warm_skel")
			p.remove_meta(&"warm_skel")
			if is_instance_valid(src):
				var sk := _skeleton_like(src as Skeleton3D)
				sk.add_child(p)
				(p as MeshInstance3D).skeleton = NodePath("..")
			else:
				_stage.add_child(p)
		else:
			_stage.add_child(p)
		p.position = cell - mid
		_shown.append(p)
	_queue = _queue.slice(n)
	_show_left = SHOW_FRAMES


## A unit square with every vertex attribute a material might read (normal, tangent, colour, UV).
func _square() -> ArrayMesh:
	if _quad != null:
		return _quad
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, -0.5, 0), Vector3(0.5, -0.5, 0), Vector3(0.5, 0.5, 0), Vector3(-0.5, 0.5, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	a[Mesh.ARRAY_TANGENT] = PackedFloat32Array([1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1])
	a[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	_quad = ArrayMesh.new()
	_quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return _quad
