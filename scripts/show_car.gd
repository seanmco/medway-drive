extends RefCounted
## A car to look at, not to drive (2.1): a CarModel body with its four wheels and no physics. The time-trial
## ghost (scripts/time_trials.gd) and the night meet's tuned cars (scripts/night_meet.gd) are made here.
## Use with:  const ShowCar = preload("res://scripts/show_car.gd")
## The root's origin is where a Car's origin would be (the body's own space), which at rest on standard
## suspension is origin_y above the road (a few centimetres under it): put the root at road height + origin_y.

const Spec = preload("res://scripts/vehicle_spec.gd")


## {"root": Node3D, "parts": what CarModel.body() returned, "origin_y": float, "half": Vector3 (half width,
## roof height, half length), "wheels": [Node3D x4]}. drop: metres the body sits lower than standard (the
## wheels stay on the road); camber: radians, negative leans the tops in.
static func make(style: String, col: Color, drop := 0.0, camber := 0.0, shiny := true) -> Dictionary:
	var st: Dictionary = CarModel.spec(style)
	var sp: Spec = Spec.for_style(style) as Spec
	if col.r < 0.0:
		col = Color.html(str(st.colour)).srgb_to_linear()
	var parts: Dictionary = CarModel.body(col, 1.0, shiny, style)
	var root: Node3D = parts.root
	var origin_y := sp.rest_origin_y() - drop
	var wheels: Array = []
	for wd in [[-1.0, sp.wheel_z_front], [1.0, sp.wheel_z_front], [-1.0, -sp.wheel_z_rear], [1.0, -sp.wheel_z_rear]]:
		var w: Node3D = CarModel.wheel(style, float(wd[0]))
		w.scale = Vector3.ONE * (sp.wheel_radius / 0.34)
		w.position = Vector3(float(wd[0]) * sp.wheel_x, sp.wheel_radius - origin_y, float(wd[1]))
		w.rotation.z = -camber * float(wd[0])
		root.add_child(w)
		wheels.append(w)
	return {"root": root, "parts": parts, "origin_y": origin_y, "wheels": wheels,
		"half": Vector3(float(st.hw), CarModel.roof_top(style), float(st.get("len", 4.2)) * 0.5)}


## Turn a made car into a see-through ghost: one material over every mesh, no shadows, no number plates.
static func ghostify(root: Node, mat: Material) -> void:
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Label3D:
			(n as Label3D).visible = false
		elif n is MeshInstance3D:
			# the one material goes on each surface in place of the car's own (not as material_override on
			# top of them: the body's paint and lamp materials are then let go here, while the mesh is alive)
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				for s in mi.mesh.get_surface_count():
					mi.set_surface_override_material(s, mat)
			if mi.material_override != null:
				mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n is Light3D:
			(n as Light3D).visible = false
		for ch in n.get_children():
			stack.append(ch)


static func ghost_material(col := Color(0.55, 0.85, 1.0, 0.3)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_BACK
	m.disable_receive_shadows = true
	return m
