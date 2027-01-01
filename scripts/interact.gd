extends Node
## Interaction prompts and carrying, general for missions and side jobs (roadmap 1.6.0, STORY_MODE "How
## missions play" 2 and 3). Walk up to something and a prompt shows ("E  Take cash"); press the interact
## key, or hold it while a bar fills. Loot goes in a bag on the back (by weight: a heavy bag slows walking
## and stops sprinting, then jumping) or is carried in two hands (slow, no sprint, no jump, nothing else in
## the hands), and can be taken out again to load a vehicle.
##
## INTEGRATION: main.gd makes it in step 2 of the block in scripts/player.gd:
##     interact = Interact.new(); interact.name = "Interact"; add_child(interact); interact.setup(self)
## It reads game.player. The prompt is its own CanvasLayer (layer 5); nothing else to wire. Missions use:
##   var id := interact.add({"pos": Vector3(...), "text": "Take cash", "hold": 1.2,
##                           "callback": func(id): ..., "radius": 1.6, "once": true})
##       or "node": some_node3d instead of "pos" (the prompt follows the node)
##   interact.add_pickup(pos_or_node, "Cash box", 4.0, "bag")          # into the bag, then gone
##   interact.add_pickup(pallet_node, "Pallet of boxes", 25.0, "hands")  # carried in two hands, prop held
##   interact.remove(id); interact.set_enabled(id, on); interact.set_text(id, text)
##   interact.bag_items(), bag_take_all() (loading a van), hold_in_hands(), drop_hands(), carrying()
##   signals used(id), carry_changed()
## Input: "interact" (E, pad X), added by player.gd's ensure_actions(); car_entry gives way to interact
## whenever a prompt is showing (has_focus()).
## Cost: the nearest prompt is looked for ten times a second over the registered items; nothing per frame.

const Controls = preload("res://scripts/controls.gd")
const StoryItems = preload("res://scripts/story_items.gd")

signal used(id: int)
signal carry_changed

const SCAN_DT := 0.1
const BAG_CAPACITY := 30.0      # kg
const HANDS_SPEED := 0.62

var game: Node = null
var player: Node = null
var enabled := true
var items := {}                 # id -> definition
var focus_id := -1
var bag: Array = []             # [{"name", "weight"}]
var bag_weight := 0.0
var hands := {}                 # {} or {"name", "weight", "prop"}
var layer: CanvasLayer
var panel: PanelContainer
var label: Label
var bar: ProgressBar

var _next := 1
var _scan_t := 0.0
var _hold := 0.0
var _need_release := false
var _used_frame := -1


func setup(g: Node, p: Node = null) -> void:
	game = g
	player = p if p != null else g.get("player")
	if not InputMap.has_action("interact"):
		InputMap.add_action("interact", 0.2)
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_E
		InputMap.action_add_event("interact", ev)
		var jb := InputEventJoypadButton.new()
		jb.button_index = JOY_BUTTON_X
		InputMap.action_add_event("interact", jb)
	if layer == null:
		_build_ui()


func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.08, 0.72)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -170
	panel.offset_right = 170
	panel.offset_top = -150
	panel.offset_bottom = -96
	panel.visible = false
	layer.add_child(panel)
	var vb := VBoxContainer.new()
	panel.add_child(vb)
	label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	vb.add_child(label)
	bar = ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	vb.add_child(bar)


# ---------- prompts ----------

## Register something to interact with. Keys: pos (Vector3) or node (Node3D), text, hold (seconds, 0 = a
## press), radius (m, 1.6), callback (Callable taking the id), enabled (true), once (false: removed after use).
func add(def: Dictionary) -> int:
	var d := def.duplicate()
	d["id"] = _next
	if not d.has("radius"):
		d["radius"] = 1.6
	if not d.has("hold"):
		d["hold"] = 0.0
	if not d.has("enabled"):
		d["enabled"] = true
	if not d.has("text"):
		d["text"] = "Use"
	items[_next] = d
	_next += 1
	return d.id


func remove(id: int) -> void:
	items.erase(id)
	if focus_id == id:
		_set_focus(-1)


func set_enabled(id: int, on: bool) -> void:
	if items.has(id):
		items[id].enabled = on


func set_text(id: int, text: String) -> void:
	if items.has(id):
		items[id].text = text
		if focus_id == id:
			_show(items[id])


## True while a prompt is showing, and for the rest of the physics frame in which one was used (a "once"
## item is gone by the time car_entry looks, and the same key press must not also start getting in a car).
func has_focus() -> bool:
	return focus_id != -1 or _used_frame == Engine.get_physics_frames()


## A thing to pick up: kind "bag" (into the bag) or "hands" (carried; prop, if given, is held in front).
func add_pickup(where, item_name: String, weight: float, kind := "bag", prop: Node3D = null, text := "", hold := 0.0) -> int:
	var d := {"text": text if text != "" else "Take " + item_name.to_lower(), "hold": hold, "once": false}
	if where is Node3D:
		d["node"] = where
	else:
		d["pos"] = where
	var cb := func(id: int) -> void:
		var ok := false
		if kind == "hands":
			ok = hold_in_hands(item_name, weight, prop)
		else:
			ok = bag_add(item_name, weight)
			if ok and prop != null and is_instance_valid(prop):
				prop.queue_free()
		if ok:
			remove(id)
	d["callback"] = cb
	return add(d)


func _item_pos(it: Dictionary) -> Vector3:
	if it.has("node"):
		var n = it.node
		if is_instance_valid(n):
			return (n as Node3D).global_position
		return Vector3(INF, INF, INF)
	return it.get("pos", Vector3(INF, INF, INF))


func _physics_process(dt: float) -> void:
	if player == null:
		return
	var on_foot: bool = enabled and player.active and player.control_enabled
	_scan_t -= dt
	if not on_foot and focus_id != -1:
		_set_focus(-1)     # got in a car, a cut-scene began: the prompt goes at once, not at the next scan
	if _scan_t <= 0.0:
		_scan_t = SCAN_DT
		_scan(on_foot)
	if not Input.is_action_pressed("interact"):
		_need_release = false
	if focus_id == -1 or not items.has(focus_id):
		_hold = 0.0
		return
	var it: Dictionary = items[focus_id]
	if float(it.hold) <= 0.0:
		if Input.is_action_just_pressed("interact"):
			_use(focus_id)
		return
	if Input.is_action_pressed("interact") and not _need_release:
		_hold += dt
		bar.value = _hold / float(it.hold)
		if _hold >= float(it.hold):
			_hold = 0.0
			bar.value = 0.0
			_need_release = true
			_use(focus_id)
	else:
		_hold = 0.0
		bar.value = 0.0


func _scan(on_foot: bool) -> void:
	var best := -1
	if on_foot:
		var p: Vector3 = player.global_position
		var fy: float = player.face_yaw
		var facing := Vector3(-sin(fy), 0.0, -cos(fy))
		var bd := INF
		for id in items:
			var it: Dictionary = items[id]
			if not it.enabled:
				continue
			var q := _item_pos(it)
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d > float(it.radius) or absf(q.y - p.y - 0.9) > 2.0:
				continue
			# a little in front of the player counts as nearer than behind
			var to := Vector3(q.x - p.x, 0.0, q.z - p.z)
			var score := d - (0.4 * facing.dot(to / d) if d > 0.01 else 0.4)
			if it.get("first", false):
				score -= 10.0          # what the job wants now goes before anything else in reach (the cone before "Climb down")
			if score < bd:
				bd = score
				best = id
	if best != focus_id:
		_set_focus(best)


func _set_focus(id: int) -> void:
	focus_id = id
	_hold = 0.0
	if panel == null:
		return
	if id == -1:
		panel.visible = false
	else:
		_show(items[id])


func _show(it: Dictionary) -> void:
	if panel == null:
		return
	var key := Controls.key_name("interact")
	label.text = "%s   %s" % [key, it.text]
	bar.visible = float(it.hold) > 0.0
	bar.value = 0.0
	panel.visible = true


func _use(id: int) -> void:
	_used_frame = Engine.get_physics_frames()
	var it: Dictionary = items[id]
	if it.has("callback") and (it.callback as Callable).is_valid():
		(it.callback as Callable).call(id)
	used.emit(id)
	if it.get("once", false):
		remove(id)


# ---------- carrying ----------

func carrying() -> int:
	return 2 if not hands.is_empty() else (1 if not bag.is_empty() else 0)


func bag_items() -> Array:
	return bag


func bag_add(item_name: String, weight: float) -> bool:
	if bag_weight + weight > BAG_CAPACITY + 0.001:
		return false
	bag.append({"name": item_name, "weight": weight})
	bag_weight += weight
	_apply()
	return true


## Empty the bag (to load a vehicle); returns what was in it.
func bag_take_all() -> Array:
	var out := bag
	bag = []
	bag_weight = 0.0
	_apply()
	return out


func hold_in_hands(item_name: String, weight: float, prop: Node3D = null) -> bool:
	if not hands.is_empty():
		return false
	if prop == null and player != null and player.get("figure") != null:
		prop = StoryItems.make(StoryItems.model_for(item_name))
	hands = {"name": item_name, "weight": weight, "prop": prop}
	if prop != null and is_instance_valid(prop):
		var at: Node3D = player.figure.attach("carry")
		if prop.is_inside_tree():
			prop.reparent(at, false)
		else:
			at.add_child(prop)
		prop.transform = Transform3D.IDENTITY
	_apply()
	return true


## Put down what is in the hands, in front of the player (put_down false: the caller takes the prop, e.g. into a
## van). Returns {"name", "weight", "prop"} or {}.
func drop_hands(put_down := true) -> Dictionary:
	var h := hands
	hands = {}
	var prop = h.get("prop")
	if put_down and prop != null and is_instance_valid(prop):
		var world: Node = player.get_parent()
		var fy: float = player.face_yaw
		var spot: Vector3 = player.global_position + Vector3(-sin(fy), 0.0, -cos(fy)) * 0.7
		(prop as Node3D).reparent(world, false)
		(prop as Node3D).global_transform = Transform3D(Basis(Vector3.UP, fy), spot)
	_apply()
	return h


func _apply() -> void:
	if player == null:
		return
	if not hands.is_empty():
		player.speed_scale = HANDS_SPEED
		player.can_sprint = false
		player.can_jump = false
	else:
		var f := clampf(bag_weight / BAG_CAPACITY, 0.0, 1.0)
		player.speed_scale = 1.0 - 0.3 * f
		player.can_sprint = f < 0.6
		player.can_jump = f < 0.85
	player.figure.set_carry(carrying())
	carry_changed.emit()
