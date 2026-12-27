extends Control
## The stats in the corner while playing (docs/PLAN_2_2_OPEN_WORLD.md section 13.1): each is off, a number, a line of the
## last seconds, or both. main.gd makes it, inside its HUD: it comes and goes with the speed and the map.
##
## What is off costs nothing: with all of them off nothing runs here, and the graphics card's and the processor's times
## are only measured by the engine while one of those two is on the screen.
##
## Where the numbers come from: frame times are taken with the clock from one frame to the next. Processor: the game's own
## work in a frame (physics, scripts, up to the drawing) and the engine's work of drawing it; waiting for the screen, the
## graphics card or a limit is not in it. (Performance.TIME_PROCESS has that wait in it and is the worst of a second.)
## Graphics card: the engine's own time stamps on the card. Memory: all that is in use in the computer, as Windows says it;
## the engine counts the game's own share only in a copy for developers, not in the one people play.

const Settings = preload("res://scripts/settings.gd")
const Look = preload("res://scripts/menu_look.gd")

const OFF := 0
const TEXT := 1
const GRAPH := 2
const BOTH := 3
const MODES := ["Off", "Text", "Graph", "Both"]
## name in the settings file -> [on the screen, the widest its number gets, name in the settings, what it is]
const STATS := {
	"fps": ["FPS", "888", "FPS", "How many frames are drawn in a second."],
	"frame": ["Frame time", "88.8 ms", "Frame time", "How long one frame takes. An even line is a smooth game."],
	"low": ["Slowest 1%", "888 FPS", "Slowest 1% of frames", "How many frames a second the slowest one in a hundred would make. Far below the FPS means the game stutters."],
	"cpu": ["Processor", "88.8 ms", "Processor time", "How long the processor works on one frame. Fewer people and less traffic help."],
	"gpu": ["Graphics card", "88.8 ms", "Graphics card time", "How long the graphics card works on one frame. A lower resolution scale helps."],
	"mem": ["PC memory", "88.8 GB", "PC memory", "How much of the computer's memory is in use, by all programs together."],
	"vmem": ["Graphics memory", "88.8 GB", "Graphics memory", "How much memory the game uses on the graphics card."]}
const STANDARD := {"fps": TEXT, "frame": OFF, "low": OFF, "cpu": OFF, "gpu": OFF, "mem": OFF, "vmem": OFF}

const STEP := 0.1                # seconds a point of a line stands for
const POINTS := 61               # six seconds
const TEXT_EVERY := 5            # points from one new number to the next
const LOW_SPAN := 5.0            # the slowest 1 % is of the last 5 to 10 seconds
const AT := Vector2(20, 64)      # under the name of the place (main.gd)
const WIDE := 214.0              # with a line in it, at 1280 x 720
const ROW := 19.0
const LINE_H := 24.0

var game: Node = null
var mode := {}
var value := {}                  # the numbers as they are now
var building := 0                # places being built (main.gd): said beside the FPS, as before
var lines := {}                  # name -> PackedFloat32Array, for those with a line
var rows: Array = []             # [name, y, height of its line], in units of `k`
var k := 1.0                     # how large it is drawn
var measuring := false           # the engine measures the drawing now
var _graphs := Control.new()
var _box := StyleBoxFlat.new()
var _last := 0
var _sums := {}                  # since the last point: frames, ms, worst, cpu, gpu
var _t := 0.0
var _say := {}                   # since the last number: the same
var _points := 0
var _new: PackedFloat32Array = []
var _old: PackedFloat32Array = []
var _low_t := 0.0
var _low_at := 0
var _from := 0
var _work := 0.0                 # ms of the game's own work in the last frame


func setup(g: Node) -> void:
	game = g
	name = "Stats"
	process_priority = 800                   # after whatever shows or hides a message in the same frame
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_graphs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_graphs.draw.connect(_draw_lines)
	add_child(_graphs)
	_box.bg_color = Color(Look.INK, 0.68)
	set_process(false)
	visibility_changed.connect(_wake)
	get_viewport().size_changed.connect(_lay_out)
	refresh()


static func read(id: String) -> int:
	return clampi(int(Settings.read("stats", id, STANDARD[id])), OFF, BOTH)


## The player's choice: kept, and on the screen at once.
func put(id: String, m: int) -> void:
	Settings.set_value("stats", id, clampi(m, OFF, BOTH))
	refresh()


func refresh() -> void:
	for id in STATS:
		mode[id] = read(id)
		if mode[id] >= GRAPH:
			if not lines.has(id): lines[id] = PackedFloat32Array()
		else: lines.erase(id)
	if mode.low == OFF:
		_new = PackedFloat32Array()
		_old = PackedFloat32Array()
	visible = STATS.keys().any(func(id: String) -> bool: return mode[id] != OFF)
	_lay_out()
	_wake()
	if is_processing(): _slow_values()       # memory just switched on has its number at once


func _exit_tree() -> void:
	_measure(false)


# ---------- measuring ----------

func _wake() -> void:
	var on := is_inside_tree() and is_visible_in_tree()
	_measure(on and (mode.cpu != OFF or mode.gpu != OFF))
	if on == is_processing(): return
	set_process(on)
	_last = 0
	if on:
		_clear(_sums)
		_clear(_say)
		_t = 0.0
		for id in lines: lines[id] = PackedFloat32Array()      # a gap is not a line
		_slow_values()


func _measure(on: bool) -> void:
	if on == measuring: return
	measuring = on
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), on)
	for s: Signal in [get_tree().physics_frame, get_tree().process_frame]:
		if on: s.connect(_work_from)
		else: s.disconnect(_work_from)
	if on: RenderingServer.frame_pre_draw.connect(_work_to)
	else: RenderingServer.frame_pre_draw.disconnect(_work_to)
	_from = 0


## The first of these in a frame is where its work begins: a physics step if there is one, else the scripts.
func _work_from() -> void:
	if _from == 0: _from = Time.get_ticks_usec()


func _work_to() -> void:
	if _from > 0: _work = (Time.get_ticks_usec() - _from) / 1000.0
	_from = 0


static func _clear(d: Dictionary) -> void:
	for id in ["n", "ms", "worst", "cpu", "gpu"]: d[id] = 0.0


func _process(_dt: float) -> void:
	_make_way()
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	var first := _last == 0
	_last = now
	if first: return
	_sums.n += 1.0
	_sums.ms += ms
	_sums.worst = maxf(_sums.worst, ms)
	if measuring:
		var vp := get_viewport().get_viewport_rid()
		_sums.cpu += _work + RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		_sums.gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	if mode.low != OFF:
		_new.append(ms)
		_low_t += ms / 1000.0
		if _low_t > LOW_SPAN:
			_low_t = 0.0
			_old = _new
			_new = PackedFloat32Array()
	_t += ms / 1000.0
	if _t >= STEP: _point(mini(int(_t / STEP), POINTS))


## A tenth of a second is over (or n of them, in one long frame): the next point of every line, and now and then new numbers.
func _point(n: int) -> void:
	_t = fmod(_t, STEP)
	for id in _sums: _say[id] = maxf(_say[id], _sums[id]) if id == "worst" else _say[id] + _sums[id]
	_points += n
	var says := _points >= TEXT_EVERY
	if says:
		_points = 0
		value["fps"] = _say.n * 1000.0 / _say.ms
		value["frame"] = _say.ms / _say.n
		value["cpu"] = _say.cpu / _say.n
		value["gpu"] = _say.gpu / _say.n
		_clear(_say)
		_slow_values()
	for id: String in lines:
		var v := 0.0
		match id:
			"fps": v = _sums.n * 1000.0 / _sums.ms
			"frame": v = _sums.worst             # the longest one: a single hitch is what the line is there to show
			"cpu", "gpu": v = _sums[id] / _sums.n
			_: v = value.get(id, 0.0)
		var l: PackedFloat32Array = lines[id]
		for i in n: l.append(v)
		if l.size() > POINTS: l = l.slice(l.size() - POINTS)
		lines[id] = l
	_clear(_sums)
	if says: queue_redraw()
	if not lines.is_empty(): _graphs.queue_redraw()


## What does not change from frame to frame.
func _slow_values() -> void:
	if mode.low != OFF:
		_low_at -= 1
		if _low_at <= 0 or not value.has("low"):
			_low_at = 2
			value["low"] = slowest(_old + _new)
	if mode.mem != OFF:
		var m := OS.get_memory_info()
		value["mem"] = maxf(0.0, float(m.physical) - float(m.free)) / 1073741824.0
	if mode.vmem != OFF: value["vmem"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1073741824.0


## Frames a second of the slowest hundredth of these frame times (ms).
static func slowest(all: PackedFloat32Array) -> float:
	if all.is_empty(): return 0.0
	all.sort()
	var n := maxi(1, roundi(all.size() / 100.0))
	var sum := 0.0
	for i in n: sum += all[all.size() - 1 - i]
	return n * 1000.0 / maxf(sum, 0.001)


# ---------- drawing ----------

func says(id: String) -> String:
	var v := float(value.get(id, 0.0))
	match id:
		"fps": return "%d" % roundi(v) if v > 0.0 else "-"
		"low": return "%d FPS" % roundi(v) if v > 0.0 else "-"
		"mem", "vmem": return "%.1f GB" % v
	return "%.1f ms" % v if v > 0.0 else "-"


func _wide(t: String, fs: int) -> float:
	return Look.font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## Size and rows. It grows with the window (half as fast) and with larger text, but stays left of the subtitles and over the health.
func _lay_out() -> void:
	if not is_inside_tree(): return
	var room := get_viewport_rect().size
	var grow := minf(room.x / 1280.0, room.y / 720.0)
	k = maxf(1.0, 0.5 + grow * 0.5) * (1.0 + 0.35 * (get_window().content_scale_factor - 1.0))
	rows.clear()
	var y := 6.0
	var wide := WIDE if not lines.is_empty() else 0.0
	for id: String in STATS:
		if mode[id] == OFF: continue
		if y > 6.0: y += 3.0
		rows.append([id, y])
		y += ROW + (LINE_H + 2.0 if mode[id] == BOTH else 0.0)
		if lines.is_empty(): wide = maxf(wide, (_wide(STATS[id][0], 140) + _wide(STATS[id][1], 140)) / 10.0 + 34.0)
	y += 6.0
	k = clampf(minf((room.x * 0.5 - 400.0 - AT.x) / WIDE, (room.y - 100.0 - 180.0) / y), 0.6, k)
	size = Vector2(wide, y) * k
	_graphs.size = size
	_box.set_corner_radius_all(roundi(8 * k))
	_make_way()
	queue_redraw()
	_graphs.queue_redraw()


## A text message, a long objective or the notice across the top may reach over to it: it stands under them until they go.
func _make_way() -> void:
	var at := AT
	var ui = game.missions.ui if game.missions != null else null
	var clear := true
	if ui != null:
		clear = not ui.phone_box.visible      # the list of jobs has this whole side
		for b: Control in [ui.obj_box, ui.toast_box]: at.y = _under(b, at)
	at.y = _under(game.msg_lbl, at)
	modulate.a = 1.0 if clear else 0.0
	if position != at: position = at


func _under(b: Control, at: Vector2) -> float:
	if b == null or not b.is_visible_in_tree(): return at.y
	var r := b.get_global_rect()
	return r.end.y + 6.0 if r.intersects(Rect2(at, size)) else at.y


func _draw() -> void:
	draw_style_box(_box, Rect2(Vector2.ZERO, size))
	var f := Look.font()
	var fs := roundi(14 * k)
	var left := 10.0 * k
	var up := (f.get_ascent(fs) - f.get_descent(fs)) * 0.5
	for r in rows:
		var id: String = r[0]
		var y: float = (r[1] + ROW * 0.5) * k + up
		draw_string(f, Vector2(left, y), STATS[id][0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Look.SOFT)
		if mode[id] == GRAPH: continue
		var t := says(id)
		draw_string(f, Vector2(size.x - left - _wide(t, fs), y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Look.TEXT)
	if building > 0 and mode.fps != OFF: _draw_building(f, fs, up)


func _draw_building(f: Font, fs: int, up: float) -> void:
	var small := roundi(fs * 0.86)
	var t := "building %d" % building
	var at := Vector2(size.x + 8.0 * k, (rows[0][1] + ROW * 0.5) * k + up)
	draw_string(f, at + Vector2(0, 1.5 * k), t, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(0, 0, 0, 0.7))
	draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Look.TEXT)


## Where a row's line stands: under its words, or beside its name when there is no number.
func line_rect(r: Array) -> Rect2:
	var beside: bool = mode[r[0]] == GRAPH
	var x := 136.0 if beside else 10.0
	return Rect2(x * k, (r[1] + (1.0 if beside else ROW + 1.0)) * k, (WIDE - 10.0 - x) * k, ((ROW - 2.0) if beside else LINE_H - 3.0) * k)


const TOPS := {"fps": [30, 60, 90, 120, 144, 165, 240, 360, 500, 1000, 5000], "mem": [8, 16, 32, 64, 128, 256, 1024], "vmem": [1, 2, 4, 6, 8, 12, 16, 24, 32, 64]}

static func _top(kind: String, most: float) -> float:
	for t in TOPS[kind]:
		if most <= t * 1.02: return t * 1.08
	return most * 1.08


func _draw_lines() -> void:
	# the three times have one scale, so that they can be compared
	var ms := 20.0
	for id in ["frame", "cpu", "gpu"]:
		if lines.has(id):
			for v in lines[id]: ms = maxf(ms, v * 1.08)
	var thick := maxf(1.0, 1.3 * k)
	for r in rows:
		var id: String = r[0]
		if not lines.has(id): continue
		var b := line_rect(r)
		_graphs.draw_rect(Rect2(b.position.x, b.end.y, b.size.x, maxf(1.0, k * 0.8)), Look.LINE)
		var l: PackedFloat32Array = lines[id]
		if l.size() < 2: continue
		var top := ms
		if not id in ["frame", "cpu", "gpu"]:
			var most := 0.0
			for v in l: most = maxf(most, v)
			top = _top("fps" if id == "low" else id, most)
		var pts := PackedVector2Array()
		pts.resize(l.size())
		var x0 := POINTS - l.size()
		for i in l.size():
			pts[i] = Vector2(b.position.x + b.size.x * (x0 + i) / (POINTS - 1.0), b.end.y - b.size.y * clampf(l[i] / top, 0.0, 1.0))
		_graphs.draw_polyline(pts, Look.ACCENT, thick, true)
