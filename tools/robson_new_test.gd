extends SceneTree
## Headless test of Robson (scripts/robson.gd) with his own model: place, habits, lines, poses, day and night clothes, name,
## line and bubble clear of each other, the hop, a car against him, the player close by, streaming, distance levels, his light,
## the kit figure if his files are missing, and (with the figure.gd of 2.6.0 given) that everybody else is as before.
##   godot --headless --path . --fixed-fps 60 --script res://tools/robson_new_test.gd -- old=C:/MedwayWork/v260/game/scripts/figure.gd
const Robson = preload("res://scripts/robson.gd")
const Figure = preload("res://scripts/figure.gd")
const Layers = preload("res://scripts/layers.gd")
const DT := 1.0 / 60.0
const PLACE := Vector3(1010.385, 46.32212, 578.1176)      # measured in 2.6.0
const FRONT := Vector3(-0.97592, 0.0, 0.21815)
const LINES := {                                           # as in 2.6.0
	"arms": ["Mind the kerb!", "I'm only waiting.", "Not impressed. Yet.", "Lovely spot, this."],
	"think": ["Is it bucket o'clock yet?", "Could go a bucket.", "Large or extra large?"],
	"flex": ["Feel that. Solid.", "Been training.", "Look at that. All natural."],
	"peace": ["Peace, mate!", "All right, mate?", "Good to see you!"],
	"hop": ["Oi, watch it!", "Steady on!", "Mind the paint. And me!"],
}
const WINDOWS := [Vector2i(1024, 768), Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(3440, 1440)]


class Place extends Node3D:
	var robson: Node3D = null


class CarScript extends Node3D:
	var speed := 0.0


var fails := 0
var world: Place
var r: Node3D
var cam: Camera3D
var car: RigidBody3D                 # the player's; out of the way unless a test moves it
var traffic: Array = []
var hour := 13.0
var seen := {}                       # bone -> where it was in the last finished pose (skeleton space)


func _initialize() -> void:
	_watchdog()
	_run()


func _watchdog() -> void:
	await create_timer(400.0, true, false, true).timeout
	print("TEST robson_new_test FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


## Where a player d metres in front of him (and side metres to his left) has his eyes.
func out(d: float, side := 0.0) -> Vector3:
	return r.global_position + r.global_basis.z * d + r.global_basis.x * side + Vector3.UP


func ticks(n: int, at: Vector3, driving := false) -> void:
	for i in n:
		cam.global_position = at
		r.tick(DT, at, driving, car, traffic, hour)
		await process_frame


## The model may still be read by another thread, which does not go by the test's clock.
func build(at: Vector3, driving := true) -> int:
	var n := 0
	var t0 := Time.get_ticks_msec()
	while not r._built and Time.get_ticks_msec() - t0 < 60000:
		await ticks(1, at, driving)
		n += 1
	return n


func watch() -> void:
	var sk: Skeleton3D = r.fig.skeleton()
	sk.skeleton_updated.connect(func() -> void:
		for i in sk.get_bone_count():
			seen[sk.get_bone_name(i)] = sk.get_bone_global_pose(i).origin)


func shown() -> PackedStringArray:
	var o := PackedStringArray()
	for m in r.fig._parts:
		if m is MeshInstance3D and m.visible:
			o.append(str(m.name))
	return o


## Shape keys that are not 0.
func shapes() -> float:
	var most := 0.0
	for m in r.fig._parts:
		if m is MeshInstance3D and m.mesh != null:
			for i in m.get_blend_shape_count():
				most = maxf(most, absf(m.get_blend_shape_value(i)))
	return most


func pose_ok(p: String) -> bool:
	var lh: Vector3 = seen.LeftHand
	var rh: Vector3 = seen.RightHand
	match p:
		"arms": return absf(lh.x) < 0.15 and absf(rh.x) < 0.15 and lh.z > 0.15 and rh.z > 0.15 and lh.y > 1.1 and rh.y < 1.42
		"think": return (seen.RightIndex3 as Vector3).distance_to(Vector3(-0.025, 1.58, 0.165)) < 0.07 and lh.y > 1.08 and lh.z > 0.15
		"flex": return lh.y > 1.65 and rh.y > 1.65 and absf(lh.x) > 0.25 and absf(rh.x) > 0.25
		"peace":
			var ok := lh.y > 1.42 and rh.y > 1.42 and lh.z > 0.12 and rh.z > 0.12
			for s in ["Left", "Right"]:      # two fingers out, two folded
				var hand: Vector3 = seen[s + "Hand"]
				ok = ok and hand.distance_to(seen[s + "Index3"]) > hand.distance_to(seen[s + "Ring3"]) + 0.03
				ok = ok and hand.distance_to(seen[s + "Middle3"]) > hand.distance_to(seen[s + "Pinky3"]) + 0.03
			return ok
		"wave": return rh.y > 1.6 and lh.y < 1.1 and rh.distance_to(seen.RightRing3) > 0.11
	return false


func _run() -> void:
	await process_frame
	world = Place.new()
	root.add_child(world)
	cam = Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	car = RigidBody3D.new()
	car.gravity_scale = 0.0
	car.collision_layer = Layers.CARS
	car.collision_mask = Layers.CAR_MASK
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.8, 1.2, 4.2)
	cs.shape = bx
	car.add_child(cs)
	car.position = Vector3(0, -500, 0)
	root.add_child(car)
	await _place_and_streaming()
	await _far_first()
	await _clothes()
	await _poses()
	await _habits()
	await _near()
	await _hop()
	await _hit()
	await _layout()
	_levels()
	await _light()
	_no_skin_scatter()
	await _away_and_back()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("old="):
			await _others(a.substr(4))
	await _without_files()
	print("TEST robson_new_test %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


func _make() -> void:
	r = (LmSvCanterburyStreet.factories("1_0").back() as Callable).call()
	world.add_child(r)
	r._rng.seed = 11


func _place_and_streaming() -> void:
	_make()
	check("place", r.global_position.distance_to(PLACE) < 0.01 and r.global_basis.z.distance_to(FRONT) < 0.001, str(r.global_position))
	check("main_gets_him", world.robson == r)
	await ticks(60, out(130.0), true)
	check("nothing_built_far_off", r.fig == null and not r._built)
	var n := await build(out(100.0))
	check("built_at_100_m", r._built and r.own_model and r.fig.visible, "after %d frames, model %s" % [n, r.fig.outfit.get("model", "")])
	check("lines_unchanged", str(Robson.LINES) == str(LINES))
	watch()


func _far_first() -> void:
	await ticks(40, out(60.0), true)
	var y: float = seen.get("LeftHand", Vector3.UP * 9.0).y
	check("arms_down_when_first_seen_at_60_m", y < 1.35, "left hand at %.2f m" % y)      # (arms folded or hanging, not held out)
	check("silent_at_60_m", not r._says.visible and not r._bubble.visible and not r._mod.active)


func _clothes() -> void:
	var bad := PackedStringArray()
	r.frozen = true
	for q in 96:
		hour = q * 0.25
		await ticks(1, out(10.0))
		var dark := hour >= 20.0 or hour < 7.0
		var s := shown()
		var night_on := s.has("L0_puffer") and s.has("L1_puffer") and s.has("L2_night")
		var day_on := s.has("L0_shirt") and s.has("L0_arms") and s.has("L1_shirt") and s.has("L2_day")
		var any_night := s.has("L0_puffer") or s.has("L1_puffer") or s.has("L2_night")
		var any_day := s.has("L0_shirt") or s.has("L1_shirt") or s.has("L0_arms") or s.has("L1_arms") or s.has("L2_day")
		if r.jacket != dark or (dark and (not night_on or any_day)) or (not dark and (not day_on or any_night)):
			bad.append("%.2f" % hour)
	check("clothes_by_the_hour", bad.is_empty(), "wrong at " + ", ".join(bad) if not bad.is_empty() else "puffer from 20 to 7")
	check("look_table_untouched", not Robson.LOOK.has("night"))
	hour = 13.0


func _poses() -> void:
	r.frozen = true
	for h in [13.0, 22.0]:
		hour = h
		for p in ["arms", "think", "flex", "peace", "wave"]:
			r.take(p, 999.0)
			await ticks(150, out(20.0))
			var clip := "own/" + str(Robson.OWN[p]) + ("_night" if h > 20.0 else "")
			check("pose_%s_%d" % [p, int(h)], pose_ok(p) and r.fig._clip == clip, "%s  hands %s %s" % [r.fig._clip, seen.LeftHand, seen.RightHand])
	hour = 13.0
	r.take("think", 999.0)
	for side in [-5.0, 5.0]:             # the player walks past: chin stays on the finger
		await ticks(120, out(3.0, side))
		var chin: Vector3 = seen.Head
		check("finger_stays_at_chin_%d" % int(side), chin.distance_to(seen.RightIndex3) < 0.22 and absf(r._eyes.x) <= 0.301, "%.2f m" % chin.distance_to(seen.RightIndex3))
	r.frozen = false


## As if he had just been met: nothing done yet, his own remarks far off.
func fresh(at: Vector3, driving := false) -> void:
	r.frozen = true
	r.take("arms", 999.0)
	await ticks(30, out(60.0), true)
	await ticks(30, at, driving)
	r._waved = false
	r._flexed = false
	r._greeted = false
	r._still = 0.0
	r._says_t = 0.0
	r._quiet_t = 999.0
	r._hop_cool = 0.0
	r.pose = "arms"
	r.pose_t = 999.0
	r.frozen = false


func _habits() -> void:
	await fresh(out(43.0), true)
	await ticks(5, out(43.0), true)
	var before: bool = r.pose == "arms"
	await ticks(2, out(38.0), true)
	check("waves_at_a_driver", before and r.pose == "wave")
	await ticks(260, out(30.0), true)
	var once: bool = r.pose != "wave"
	r.pose_t = 999.0
	await ticks(60, out(20.0), true)
	check("waves_once", once and r.pose != "wave")
	await ticks(5, out(50.0), true)
	await ticks(2, out(38.0), true)
	check("waves_again_after_45_m", r.pose == "wave")

	await fresh(out(9.0))
	await ticks(3, out(7.0))
	before = r.pose == "arms"
	for i in 12:                         # walking up
		await ticks(1, out(7.0 - 0.1 * i))
	await ticks(1, out(5.5))
	check("flexes_when_you_come_near", before and r.pose == "flex" and r._says.text in LINES.flex and r._says_t > 0.0, r._says.text)
	for i in 40:
		await ticks(1, out(5.5 - 0.08 * i))
	before = r.pose != "peace"
	await ticks(50, out(2.3))
	check("peace_when_you_stand_by_him", before and r.pose == "peace" and r._says.text in LINES.peace, r._says.text)
	check("line_shows", r._says.visible)
	await ticks(240, out(2.3))
	check("line_goes_again", not r._says.visible)
	r.pose = "arms"
	r.pose_t = 999.0
	await ticks(120, out(2.3))
	check("peace_once", r.pose == "arms")
	for i in 60:
		await ticks(1, out(2.3 + 0.2 * i))
	for i in 60:
		await ticks(1, out(14.0 - 0.2 * i))
	await ticks(50, out(2.2))
	check("peace_again_after_12_m", r.pose == "peace")

	await fresh(out(18.0))
	var count := {}
	var spoke := {}
	for i in 60:
		r.pose_t = 0.0
		r._quiet_t = 0.0
		var was: String = r.pose
		await ticks(1, out(18.0))
		var now: String = r.pose
		count[was + ">" + now] = int(count.get(was + ">" + now, 0)) + 1
		spoke[now] = r._says.text in LINES[now] and spoke.get(now, true)
	check("folds_arms_and_thinks_by_turns", count.has("arms>think") and count.has("think>arms") and count.has("arms>flex") and not count.has("think>flex"), str(count))
	check("says_something_that_fits", not spoke.values().has(false) and spoke.size() == 3, str(spoke))
	r._says_t = 0.0
	r.take("arms", 0.0)
	r._quiet_t = 0.0
	await ticks(3, out(25.0))
	check("silent_beyond_20_m", r._says_t <= 0.0)

	await fresh(out(5.0, 2.5))
	r._flexed = true
	r._greeted = true
	await ticks(90, out(5.0, 2.5))
	check("looks_at_you", r._eyes.x > 0.3, "%.2f rad" % r._eyes.x)
	await ticks(90, out(9.0, 2.5))
	check("looks_ahead_again", absf(r._eyes.x) < 0.05)

	r.frozen = true
	r.take("think", 999.0)
	await ticks(60, out(6.0))
	check("bubble_when_thinking", r._bubble.visible and is_equal_approx(r._bubble.scale.x, 1.0))
	r.say("think", 3.5)
	var both := false
	for i in 200:
		await ticks(1, out(6.0))
		both = both or (r._says.visible and r._bubble.visible)
	check("bubble_hidden_while_he_speaks", not both and r._says.visible and not r._bubble.visible)
	await ticks(60, out(6.0))
	check("bubble_after_the_line", not r._says.visible and r._bubble.visible and is_equal_approx(r._bubble.scale.x, 1.0))
	r.take("arms", 999.0)
	await ticks(60, out(6.0))
	check("bubble_goes", not r._bubble.visible)


func _near() -> void:
	r.frozen = true
	for p in ["arms", "think", "peace"]:
		r.take(p, 999.0)
		await ticks(120, out(0.5, 0.1))
		var ok := pose_ok(p)
		for b in seen:
			ok = ok and (seen[b] as Vector3).is_finite()
		check("player_at_half_a_metre_" + p, ok and r.fig.visible)
	r.frozen = false


func _hop() -> void:
	await fresh(out(8.0))
	r._flexed = true
	r._greeted = true
	var slow := CarScript.new()
	slow.speed = 5.0
	world.add_child(slow)
	slow.global_transform = Transform3D(r.global_basis, out(5.0) - Vector3.UP)
	traffic = [slow]
	await ticks(10, out(8.0))
	check("slow_car_leaves_him_calm", r._hop < 0.0 and r._back == 0.0)
	slow.speed = 9.0
	var back := 0.0
	var up := 0.0
	await ticks(1, out(8.0))
	check("hop_line", r._says.text in LINES.hop and r.pose == "arms", r._says.text)
	var body: Node3D = r.find_children("*", "StaticBody3D", true, false)[0]
	var stood := body.global_position
	for i in 60:
		await ticks(1, out(8.0))
		back = maxf(back, -r.fig.position.z)
		up = maxf(up, r.fig.position.y)
	check("hops_back", absf(back - 0.55) < 0.01 and absf(up - 0.24) < 0.02, "%.2f back, %.2f up" % [back, up])
	check("his_body_stays", body.global_position == stood)
	traffic = []
	slow.queue_free()
	r.pose_t = 999.0
	await ticks(150, out(8.0))
	var stepping: bool = r._back > 0.0 and r.fig._clip == "walk"
	check("steps_forward", stepping and shapes() < 0.02, "%s, shape keys %.3f" % [r.fig._clip, shapes()])
	check("arms_kept_on_the_step", pose_ok("arms"), "%s %s" % [seen.LeftHand, seen.RightHand])
	await ticks(180, out(8.0))
	check("stands_where_he_stood", r._back == 0.0 and r.fig.position.is_zero_approx() and r.fig._clip == "own/arms_folded" and pose_ok("arms"), r.fig._clip)


func _hit() -> void:
	await fresh(out(8.0, 6.0))
	r._flexed = true
	r._greeted = true
	car.global_transform = Transform3D(r.global_basis, r.global_position + r.global_basis.z * 7.0 + Vector3.UP * 0.8)
	car.linear_velocity = -r.global_basis.z * 9.0
	var hopped := false
	var nearest := 99.0
	for i in 120:
		await physics_frame
		await ticks(1, out(8.0, 6.0))
		hopped = hopped or r._hop >= 0.0
		nearest = minf(nearest, (car.global_position - r.global_position).dot(r.global_basis.z))
	check("hops_from_the_players_car", hopped)
	check("car_is_stopped_by_him", nearest > 2.1 + 0.3 - 0.15, "its nose came to %.2f m from his middle" % (nearest - 2.1))
	check("he_is_still_there", r.fig.visible and r.global_position.distance_to(PLACE) < 0.01)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.global_position = Vector3(0, -500, 0)
	await ticks(400, out(8.0, 6.0))


# ---------- name, line and bubble ----------

## What is really inked of a one-line label, outline and all, in metres from its anchor (x right, y up).
func ink(lb: Label3D) -> Rect2:
	var ts := TextServerManager.get_primary_interface()
	var font: Font = lb.font if lb.font != null else ThemeDB.fallback_font
	var tl := TextLine.new()
	tl.add_string(lb.text, font, lb.font_size)
	var x := -tl.get_size().x * 0.5
	var base := (tl.get_line_ascent() - tl.get_line_descent()) * 0.5      # below the middle
	var all := Rect2()
	for g: Dictionary in ts.shaped_text_get_glyphs(tl.get_rid()):
		if (g.font_rid as RID).is_valid():
			for o in [0, lb.outline_size]:
				var size := Vector2i(g.font_size, o)
				ts.font_render_glyph(g.font_rid, size, g.index)
				var gs := ts.font_get_glyph_size(g.font_rid, size, g.index)
				if gs.x > 0.0 and gs.y > 0.0:
					var at: Vector2 = Vector2(x, base) + g.offset + ts.font_get_glyph_offset(g.font_rid, size, g.index)
					all = Rect2(at, gs) if all.size == Vector2.ZERO else all.merge(Rect2(at, gs))
		x += float(g.advance) * int(g.repeat)
	var k := lb.pixel_size
	return Rect2((all.position.x + lb.offset.x) * k, lb.offset.y * k - all.end.y * k, all.size.x * k, all.size.y * k)


func on_screen(c: Camera3D, anchor: Vector3, m: Rect2) -> Rect2:
	var a := c.unproject_position(anchor + c.global_basis.x * m.position.x + c.global_basis.y * m.position.y)
	var b := c.unproject_position(anchor + c.global_basis.x * m.end.x + c.global_basis.y * m.end.y)
	return Rect2(a, Vector2.ZERO).expand(b)


func _layout() -> void:
	r.frozen = true
	r.take("think", 999.0)
	await ticks(60, out(5.0))
	var b: Sprite3D = r._bubble
	var lb: Label3D = r._says
	var nm: Label3D = r._name
	check("one_anchor", b.position == Robson.HANG and lb.position == Robson.HANG and nm.position == Robson.HANG and nm.text == "Robson")
	check("all_turn_to_the_view", b.billboard == BaseMaterial3D.BILLBOARD_ENABLED and lb.billboard == b.billboard and nm.billboard == b.billboard)
	var low := b.offset * b.pixel_size
	var tex: Vector2 = b.texture.get_size()
	check("bubble_picture", tex == Robson.BUBBLE_SIZE, str(tex))
	var cl: Rect2 = Robson.BUBBLE_CLOUD
	var cloud := Rect2(low + Vector2(cl.position.x, tex.y - cl.end.y) * b.pixel_size, cl.size * b.pixel_size)
	var im := b.texture.get_image()             # is the cloud where the table says?
	var outside := 0
	for y in range(0, int(tex.y), 2):
		for x in range(int(cl.position.x) + 2, int(tex.x), 2):
			if im.get_pixel(x, y).a > 0.05 and not cl.has_point(Vector2(x, y)):
				outside += 1
	check("bubble_measure", outside == 0, "%d points outside" % outside)
	var rects := {"name": ink(nm)}
	for k in LINES:
		for t: String in LINES[k]:
			lb.text = t
			rects[t] = ink(lb)
	check("text_measured", (rects.name as Rect2).size.x > 0.5 and (rects.name as Rect2).size.x < 0.95, str(rects.name))
	var vp := SubViewport.new()
	root.add_child(vp)
	var c := Camera3D.new()
	vp.add_child(c)
	c.make_current()
	var bad := PackedStringArray()
	var least := INF
	var views := 0
	var anchor: Vector3 = r.to_global(Robson.HANG)
	for w: Vector2i in WINDOWS:
		vp.size = w
		for fov in [50.0, 70.0, 90.0]:
			c.fov = fov
			for d in [1.2, 2.5, 5.0, 10.0, 19.0]:
				for h in [0.6, 1.6, 3.0, 6.0]:
					for side in [-0.8, 0.0, 0.8]:
						c.global_position = r.global_position + r.global_basis.z * d + r.global_basis.x * d * side + Vector3.UP * h
						c.look_at(r.global_position + Vector3.UP * 1.6)
						views += 1
						var n := on_screen(c, anchor, rects.name)
						var bub := on_screen(c, anchor, cloud)
						if n.intersects(bub):
							bad.append("name/bubble")
						for t in rects:
							if t == "name":
								continue
							var l := on_screen(c, anchor, rects[t])
							if l.intersects(bub) or l.intersects(n):
								bad.append(str(t))
							least = minf(least, minf(minf(n.position.y, bub.position.y) - l.end.y, 9999.0))
	check("nothing_covers_anything", bad.is_empty(), "%d views in %d windows, smallest gap under a line %.1f px%s" % [views, WINDOWS.size(), least, "" if bad.is_empty() else ", overlaps: " + ", ".join(bad.slice(0, 8))])
	var head := 0.12                            # half a head with its hair
	check("bubble_beside_his_head", low.x > head and cloud.position.x > (rects.name as Rect2).end.x, "bubble from %.2f, cloud from %.2f, name to %.2f" % [low.x, cloud.position.x, (rects.name as Rect2).end.x])
	check("name_over_his_hair", Robson.HANG.y + (rects.name as Rect2).position.y > 1.82, "%.3f m" % (Robson.HANG.y + (rects.name as Rect2).position.y))
	vp.queue_free()
	r.take("arms", 999.0)
	await ticks(40, out(5.0))


func _levels() -> void:
	var want := {"L0": [0.0, 9.0], "L1": [9.0, 28.0], "L2": [28.0, Figure.FAR_END]}
	var bad := ""
	var n := {}
	for m in r.fig._parts:
		if m is MeshInstance3D:
			var l := str(m.name).left(2)
			if not want.has(l) or not is_equal_approx(m.visibility_range_begin, want[l][0]) or not is_equal_approx(m.visibility_range_end, want[l][1]):
				bad += str(m.name) + " "
			n[l] = int(n.get(l, 0)) + 1
	check("distance_levels", bad == "" and n.size() == 3, bad + str(n))


func _light() -> void:
	var on_him := true
	for m in r.fig._parts:
		if m is MeshInstance3D:
			on_him = on_him and m.layers == (1 | Robson.FILL_LAYER)
	var f: OmniLight3D = r._fill
	check("his_light_is_his_alone", on_him and f.light_cull_mask == Robson.FILL_LAYER and not f.shadow_enabled)
	var e := {}
	for h in [13.0, 0.5]:
		hour = h
		await ticks(3, out(6.0))
		e[h] = f.light_energy
	check("his_light_by_day_and_night", absf(e[13.0] - Robson.fill) < 0.01 and absf(e[0.5] - Robson.fill * Robson.FILL_NIGHT) < 0.01, str(e))
	var was: float = Robson.fill
	Robson.fill = 0.0
	await ticks(3, out(6.0))
	check("his_light_can_be_turned_off", not f.visible)
	Robson.fill = was
	hour = 13.0
	await ticks(3, out(56.0))
	check("his_light_ends", not f.visible)


func _away_and_back() -> void:
	await ticks(3, out(125.0), true)
	check("asleep_beyond_120_m", r.fig.process_mode == Node.PROCESS_MODE_DISABLED and not r._mod.active and not r._says.visible and not r._fill.visible)
	await ticks(60, out(10.0), true)
	check("awake_again", r.fig.process_mode != Node.PROCESS_MODE_DISABLED and r._mod.active and str(r.fig._clip).begins_with("own/"), str(r.fig._clip))
	var nodes := -1
	var old: Node3D = r
	for turn in 3:                       # his part of the map goes and comes
		r.queue_free()
		await process_frame
		await process_frame
		seen.clear()
		_make()
		await build(out(40.0))
		watch()
		r.frozen = true
		r.take("arms", 999.0)
		await ticks(120, out(20.0))
		var now := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		if turn == 0:
			nodes = now
		check("streamed_in_again_%d" % (turn + 1), not is_instance_valid(old) and world.robson == r and r.own_model and pose_ok("arms") and now == nodes, "%d nodes" % now)


# ---------- everybody else ----------

func state_of(f: Node3D) -> String:
	var o := PackedStringArray([str(f.height), str(f.outfit)])
	for m in f._parts:
		if m is MeshInstance3D:
			var cols := ""
			for s in (m.mesh.get_surface_count() if m.mesh != null else 0):
				var mat: Material = m.get_active_material(s)
				cols += str(mat.albedo_color) if mat is BaseMaterial3D else "-"
			var n := str(m.name)                 # (a second part of the same name gets a running number)
			if n.contains("@"):
				n = n.rstrip("0123456789")
			o.append("%s %s %s %s %d %s" % [n, m.visible, m.visibility_range_begin, m.visibility_range_end, m.layers, cols])
	return "\n".join(o)


## Both do the same things; the largest difference of any bone in any frame.
func _side_by_side(two: Array) -> float:
	var worst := 0.0
	for step in [["m", 0.0], ["m", 1.4], ["m", 4.5], ["p", "punch"], ["m", 0.0]]:
		for f in two:
			if step[0] == "m":
				f.set_motion(step[1], true, 0.0)
			else:
				f.play(step[1])
		for i in 40:
			await process_frame
			var a: Skeleton3D = two[0].skeleton()
			var b: Skeleton3D = two[1].skeleton()
			if a == null or b == null or a.get_bone_count() != b.get_bone_count():
				worst = 9.0
				break
			for j in a.get_bone_count():
				worst = maxf(worst, a.get_bone_pose_rotation(j).angle_to(b.get_bone_pose_rotation(j)))
				worst = maxf(worst, a.get_bone_pose_position(j).distance_to(b.get_bone_pose_position(j)))
	return worst


## The figure.gd of 2.6.0 beside this one: the same people, every bone in every frame.
func _others(path: String) -> void:
	var src := GDScript.new()
	src.source_code = FileAccess.get_file_as_string(path).replace("\r\n", "\n")
	if src.source_code.is_empty() or src.reload() != OK:
		check("others_unchanged", false, "cannot read " + path)
		return
	var looks := {"sam": {}, "kit_look": Robson.LOOK.duplicate(true)}
	(looks.kit_look as Dictionary).erase("model")
	for k in Figure.REF_LOOKS:
		looks[k] = Figure.REF_LOOKS[k]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 6:
		looks["random_%d" % i] = Figure.random_look(rng)
	cam.global_position = Vector3(0, 1.6, 6)
	for k: String in looks:
		var two := []
		for script in [src, Figure]:
			var f: Node3D = script.new()
			f.configure((looks[k] as Dictionary).duplicate(true))
			world.add_child(f)
			two.append(f)
		var worst := 0.0
		var diff := ""
		for turn in 2:                       # 0: just dressed, 1: after everything
			if turn == 1:
				worst = await _side_by_side(two)
			var x := state_of(two[0]).split("\n")
			var y := state_of(two[1]).split("\n")
			for i in maxi(x.size(), y.size()):
				var p := x[i] if i < x.size() else "-"
				var q := y[i] if i < y.size() else "-"
				if p != q and diff == "":
					diff = "  was: %s  is: %s" % [p, q]
		var plain := true
		for m in two[1]._parts:
			if m is MeshInstance3D:
				plain = plain and m.layers == 1      # Robson's light does not reach them
		check("unchanged_" + k, diff == "" and plain and worst < 0.002, "largest difference of a bone %.5f%s" % [worst, diff])
		for f in two:
			f.queue_free()
		await process_frame


## The model is not there: today's kit figure, same place, same habits.
func _without_files() -> void:
	r.queue_free()
	await process_frame
	await process_frame
	var d: Dictionary = Figure.NEW_MODELS.robson
	var file: String = d.file
	d.file = "res://robson/not_there.glb"
	Figure._new_lib.erase("robson")
	seen.clear()
	_make()
	await build(out(30.0))
	check("kit_figure_without_the_files", r._built and not r.own_model and r.fig.outfit.get("model", "") == "base" and r.fig.visible)
	r.frozen = true
	for p in ["arms", "peace", "think"]:
		r.take(p, 999.0)
		await ticks(60, out(5.0))
	hour = 22.0
	await ticks(5, out(5.0))
	check("kit_figure_has_the_habits", r._bubble.visible and r.jacket)
	hour = 13.0
	d.file = file
	Figure._new_lib.erase("robson")
	r.queue_free()
	await process_frame


## One material with subsurface scattering, on anybody, makes Godot build all shaders of the game twice (robson_hero.gd).
func _no_skin_scatter() -> void:
	var bad := []
	var looked := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m == null: continue
			looked += 1
			if m.subsurf_scatter_enabled: bad.append(String(mi.name))
	check("no material uses subsurface scattering", bad.is_empty() and looked > 5, "%d looked at %s" % [looked, bad])
