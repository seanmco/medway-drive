extends Control
## Stealth HUD (roadmap 2.0.0): a detection meter over each guard who has noticed something (a ring that fills
## white -> amber -> red, with an arrow at the screen edge when the guard is off screen), one status word at the
## top ("Unseen", "Suspicious", "Searching", "Spotted"), "Crouched" when crouching, and for a follow (mission 6)
## the distance to the person followed and their own meter while they glance back.
## Made and owned by scripts/stealth.gd (its own CanvasLayer, layer 4); main.gd calls nothing here.
## Redraws at most 15 times a second, and only while stealth is active.

const GOLD := Color(1.0, 0.82, 0.25)
const RED := Color(1.0, 0.25, 0.2)
const AMBER := Color(1.0, 0.62, 0.15)
const WHITE := Color(0.95, 0.95, 0.95)
const REDRAW := 1.0 / 15.0
const HEAD := 2.15
const STATE_TEXT := {"patrol": "Unseen", "suspicious": "Suspicious", "search": "Searching", "alert": "Spotted"}

var st = null
var _font: Font
var _t := 0.0


func setup(stealth) -> void:
	st = stealth
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()
	visible = false


## Called by stealth.gd after each AI tick and on begin / end.
func refresh() -> void:
	var on: bool = st != null and st.active and (not st.guards.is_empty() or st.follow_target_node() != null)
	if on != visible:
		visible = on
		queue_redraw()


func _process(dt: float) -> void:
	if not visible:
		return
	_t += dt
	if _t >= REDRAW:
		_t = 0.0
		queue_redraw()


static func meter_colour(m: float, state: String) -> Color:
	if state == "alert":
		return RED
	if state == "search":
		return AMBER
	return WHITE.lerp(GOLD, clampf(m / 0.6, 0.0, 1.0)).lerp(RED, clampf((m - 0.6) / 0.4, 0.0, 1.0))


func _draw() -> void:
	if st == null or not st.active:
		return
	var cam := get_viewport().get_camera_3d()
	var vs := get_viewport_rect().size
	var ws: String = st.worst_state()
	# status line
	var txt: String = STATE_TEXT.get(ws, "")
	if st.guards.is_empty():
		txt = ""
	if st.is_crouching():
		txt = (txt + "  -  " if txt != "" else "") + "Crouched"
	if txt != "":
		var col := meter_colour(st.max_meter(), ws)
		_text_centre(Vector2(vs.x * 0.5, 40.0), txt, 22, col)
	if cam == null:
		return
	for g in st.guards:
		if not is_instance_valid(g) or g.role != "guard" or not g.is_active():
			continue
		if g.meter < 0.02 and g.state == "patrol":
			continue
		_draw_meter(cam, vs, g.global_position + Vector3(0, HEAD, 0), g.meter, g.state)
	# follow
	var fn: Node3D = st.follow_target_node()
	var walk_over: bool = st.follow != null and is_instance_valid(st.follow) and st.follow.state == "done"
	if fn != null and is_instance_valid(fn) and not walk_over:
		var d: float = st.follow_distance()
		var max_d := float(st.follow_def.get("max_dist", 35.0))
		var warn_d := float(st.follow_def.get("warn_dist", 25.0))
		var who := str(st.follow_def.get("name", "Target"))
		var col := WHITE if d <= warn_d else (AMBER if d <= max_d else RED)
		var bw := 260.0
		var top := Vector2(vs.x * 0.5 - bw * 0.5, 74.0)
		draw_rect(Rect2(top, Vector2(bw, 10)), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(top, Vector2(bw * clampf(d / max_d, 0.0, 1.0), 10)), col)
		draw_line(top + Vector2(bw * warn_d / max_d, -3), top + Vector2(bw * warn_d / max_d, 13), AMBER, 2.0)
		_text_centre(Vector2(vs.x * 0.5, 104.0), "%s  %d m" % [who, int(round(d))], 18, col)
		var m: float = st.follow_meter()
		if m > 0.02 or (st.follow != null and st.follow.glancing()):
			_draw_meter(cam, vs, fn.global_position + Vector3(0, HEAD, 0), m, "suspicious" if m < 1.0 else "alert")


func _draw_meter(cam: Camera3D, vs: Vector2, wp: Vector3, m: float, state: String) -> void:
	var col := meter_colour(m, state)
	var behind := cam.is_position_behind(wp)
	var sp := cam.unproject_position(wp)
	var margin := 34.0
	var on_screen := not behind and sp.x > margin and sp.y > margin and sp.x < vs.x - margin and sp.y < vs.y - margin
	if on_screen:
		_ring(sp, 13.0, m, col)
		if state == "alert":
			_text_centre(sp + Vector2(0, -20), "!", 22, RED)
		elif state == "search":
			_text_centre(sp + Vector2(0, -20), "?", 20, AMBER)
		return
	# off screen: an arrow on an ellipse round the centre, pointing at the guard
	var c := vs * 0.5
	var dir := sp - c
	if behind:
		dir = -dir
	if dir.length() < 1.0:
		dir = Vector2(0, 1)
	dir = dir.normalized()
	var p := c + Vector2(dir.x * (vs.x * 0.5 - 60.0), dir.y * (vs.y * 0.5 - 60.0))
	_ring(p, 11.0, m, col)
	var tip := p + dir * 22.0
	var side := Vector2(-dir.y, dir.x) * 7.0
	draw_colored_polygon(PackedVector2Array([tip, p + dir * 13.0 + side, p + dir * 13.0 - side]), col)


func _ring(c: Vector2, r: float, m: float, col: Color) -> void:
	draw_circle(c, r + 3.0, Color(0, 0, 0, 0.5))
	draw_arc(c, r, 0.0, TAU, 28, Color(col, 0.3), 3.0, true)
	if m > 0.0:
		draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(m, 0.0, 1.0), 28, col, 3.5, true)
	draw_circle(c, 3.0, col)


func _text_centre(pos: Vector2, s: String, size: int, col: Color) -> void:
	if _font == null:
		return
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := pos - Vector2(w * 0.5, -size * 0.35)
	draw_string_outline(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.8))
	draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
