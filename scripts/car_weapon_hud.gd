extends Control
## The roof gun's part of the HUD (2.1): a crosshair where the shots really land, the gun's heat, the rounds left and
## a mark when a shot tells. Seen only at the wheel of an armed car, when the gun may be used.
##
##   const GunHud = preload("res://scripts/car_weapon_hud.gd")
##   var gun_hud := GunHud.new()
##   hud.add_child(gun_hud)                       # full size, hidden; it takes no mouse input
##   gun_hud.watch(car_weapons)                   # once: hears about hits, wrecks and the empty click
##   gun_hud.refresh(dt, cam, car_aim, car_weapons)   # each frame, straight after car_aim.tick()
##
## Two marks, because the gun sits on the roof and takes time to swing: a dot where the player points (the reticle of
## car_weapon_aim.gd), and the crosshair on the first thing the barrel would hit now. Level with each other they are
## one mark. The crosshair turns amber on a car or a person and red while the gun is too hot to fire.
## The rounds and the heat bar are bottom right, above the car's condition bar. No _process: when nobody calls refresh() it costs
## nothing, and refresh() on a car whose gun is not in use is one test. In use: one ray a frame.
## Test: tools/car_weapon_hud_test.gd

const HIT_T := 0.14
const WRECK_T := 0.5
const LOW := 0.15                    # share of the belt at which the count turns amber
const PANEL := Vector2(210.0, 46.0)
const PANEL_AT := Vector2(-30.0, -182.0)     # its bottom right corner from the screen's: above the "Car" bar (damage_fx.gd)
const JOINED := 7.0                  # px between dot and crosshair under which only the crosshair is drawn

const WHITE := Color(1.0, 1.0, 1.0, 0.9)
const AMBER := Color(1.0, 0.75, 0.2, 0.95)
const RED := Color(1.0, 0.3, 0.2, 0.95)
const EDGE := Color(0.0, 0.0, 0.0, 0.75)

## What is drawn (read by the test).
var dot := Vector2.ZERO              # where the player points, px
var cross := Vector2.ZERO            # where a shot would land, px
var cross_on := false                # false: the barrel points off the screen
var on_target := false
var heat := 0.0
var hot := false
var rounds := 0
var capacity := 0
var gun_name := ""
var hit_t := 0.0
var wreck_t := 0.0
var dry_t := 0.0                     # the empty click: the count flashes
var lock := 0.0                      # rockets only, while they are in the game
var lock_at := Vector2.ZERO


func _init() -> void:
	name = "GunHud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func watch(weapons: Node3D) -> void:
	if weapons.is_connected("hit_confirm", _on_hit):
		return
	weapons.connect("hit_confirm", _on_hit)
	weapons.connect("wreck", _on_wreck)
	weapons.connect("empty", _on_empty)


func _on_hit(_target: Node3D, _amount: float, _at: Vector3, _kind: String) -> void:
	hit_t = HIT_T


func _on_wreck(_target: Node3D, _kind: String) -> void:
	wreck_t = WRECK_T


func _on_empty(_kind: String) -> void:
	dry_t = 0.4


func refresh(dt: float, cam: Camera3D, aim: RefCounted, weapons: Node3D) -> void:
	var on: bool = cam != null and aim != null and is_instance_valid(weapons) and bool(aim.get("active"))
	if visible != on:
		visible = on
		hit_t = 0.0
		wreck_t = 0.0
		dry_t = 0.0
	if not on:
		return
	hit_t = maxf(0.0, hit_t - dt)
	wreck_t = maxf(0.0, wreck_t - dt)
	dry_t = maxf(0.0, dry_t - dt)
	var full := size if size.x > 1.0 else cam.get_viewport().get_visible_rect().size
	var view := cam.get_viewport().get_visible_rect().size
	var k := full / view
	dot = aim.call("reticle_px", full)
	heat = float(weapons.get("heat"))
	hot = bool(weapons.get("is_overheated"))
	var gun := int(weapons.get("gun"))
	rounds = int(weapons.call("count", "gun"))
	capacity = int(weapons.call("capacity", "gun"))
	gun_name = str(weapons.call("level_name", "gun", gun)) if gun > 0 else ""
	on_target = aim.get("on_target") != null
	cross_on = false
	if gun > 0:
		var p: Vector3 = weapons.call("impact_point")
		if not cam.is_position_behind(p):
			cross = cam.unproject_position(p) * k
			cross_on = Rect2(Vector2.ZERO, full).has_point(cross)
	lock = float(weapons.get("lock_fraction")) if str(weapons.get("selected")) == "rocket" else 0.0
	if lock > 0.0:
		lock_at = dot
		var t: Variant = weapons.get("lock_target")
		if is_instance_valid(t):
			var tp: Vector3 = weapons.call("target_point", t)
			if cam.is_position_behind(tp):
				lock = 0.0
			else:
				lock_at = cam.unproject_position(tp) * k
	queue_redraw()


func joined() -> bool:
	return cross_on and dot.distance_to(cross) < JOINED


func _draw() -> void:
	var col := RED if hot else (AMBER if on_target else WHITE)
	# dark edges: it has to show against a pale sky as well as against tarmac
	if not joined():
		draw_circle(dot, 4.0, EDGE)
		draw_circle(dot, 2.5, col)
	if cross_on:
		var gap := 7.0 + 8.0 * heat
		draw_circle(cross, 3.5, EDGE)
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			draw_line(cross + d * (gap - 1.5), cross + d * (gap + 12.5), EDGE, 6.0)
			draw_line(cross + d * gap, cross + d * (gap + 11.0), col, 3.0)
		draw_circle(cross, 2.0, col)
		var at := cross
		if hit_t > 0.0 or wreck_t > 0.0:
			var big := wreck_t > 0.0
			var c := Color(RED, wreck_t / WRECK_T) if big else Color(1, 1, 1, hit_t / HIT_T)
			var far := 17.0 if big else 11.0
			for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_line(at + d * 5.0, at + d * far, c, 3.0 if big else 2.0, true)
	if lock > 0.0:
		var r := lerpf(34.0, 16.0, lock)
		var lc := RED if lock >= 1.0 else WHITE
		var c4 := [Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0)]
		for i in 4:
			draw_line(lock_at + c4[i], lock_at + c4[(i + 1) % 4], lc, 2.0, true)
	if capacity <= 0:
		return
	var box := Rect2(size + PANEL_AT - PANEL, PANEL)
	var font := get_theme_default_font()
	var tint := WHITE
	if rounds <= 0 or dry_t > 0.0:
		tint = RED
	elif rounds <= capacity * LOW:
		tint = AMBER
	draw_string_outline(font, box.position + Vector2(0, 22), gun_name, HORIZONTAL_ALIGNMENT_LEFT, 140, 14, 5, Color(0, 0, 0, 0.8))
	draw_string(font, box.position + Vector2(0, 22), gun_name, HORIZONTAL_ALIGNMENT_LEFT, 140, 14, WHITE)
	draw_string_outline(font, box.position + Vector2(0, 24), str(rounds), HORIZONTAL_ALIGNMENT_RIGHT, box.size.x, 26, 6, Color(0, 0, 0, 0.8))
	draw_string(font, box.position + Vector2(0, 24), str(rounds), HORIZONTAL_ALIGNMENT_RIGHT, box.size.x, 26, tint)
	var bar := Rect2(box.position + Vector2(0, 34), Vector2(box.size.x, 7))
	draw_rect(bar, Color(0, 0, 0, 0.55))
	if heat > 0.0:
		var hc := RED if hot else Color(1.0, 0.85 - 0.5 * heat, 0.25, 0.9)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * heat, bar.size.y)), hc)
