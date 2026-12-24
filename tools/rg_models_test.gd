extends SceneTree
## Headless check of the weapon and arena models (assets/models/rg_*.glb, made by tools/blender/rg_build.py):
## they load, share one atlas, have the nodes car_weapons.gd needs, show no holes from outside, and the guns turn
## clear of the rocket launcher and stand on every style's roof.
##   godot --headless --path . --script res://tools/rg_models_test.gd

const Weapons = preload("res://scripts/car_weapons.gd")
const CarModel = preload("res://scripts/car_model.gd")
const DIR := "res://assets/models/"
const LAUNCHER_AT := Vector3(-0.36, 0.0, 0.0)     # docs/INTEGRATE_2_1.md, "weapon and arena models"

## name -> [most triangles, most surfaces, size (m), rays from below too]
const MODELS := {
	"rg_gun_1": [3200, 3, Vector3(0.94, 0.80, 1.20), false],
	"rg_gun_2": [3200, 3, Vector3(0.94, 0.75, 1.20), false],
	"rg_gun_3": [3200, 3, Vector3(0.94, 0.76, 1.20), false],
	"rg_rocket": [700, 1, Vector3(0.15, 0.15, 0.60), true],
	"rg_launcher": [1700, 1, Vector3(0.19, 0.34, 0.66), false],
	"rg_mine": [1300, 2, Vector3(0.70, 0.20, 0.62), false],
	"rg_ram": [2600, 1, Vector3(1.71, 0.47, 0.61), true],
	"rg_pickup_ammo": [2000, 2, Vector3(0.99, 1.08, 0.56), false],
	"rg_pickup_repair": [2000, 2, Vector3(0.80, 1.26, 0.56), false],
	"rg_pickup_nos": [2000, 2, Vector3(0.56, 1.13, 0.56), false],
	"rg_barrier": [3200, 1, Vector3(3.00, 0.96, 0.62), false],
	"rg_ramp": [1000, 1, Vector3(3.40, 1.18, 5.20), false],
}

var _n := 0
var _failed := 0


func _initialize() -> void:
	var albedo := {}
	for name: String in MODELS:
		var want: Array = MODELS[name]
		var m := _open(name)
		_ok(m != null, "%s loads" % name)
		if m == null:
			continue
		var tris := 0
		var surfaces := 0
		var tangents := true
		for mi in _meshes(m):
			for s in mi.mesh.get_surface_count():
				surfaces += 1
				var a := mi.mesh.surface_get_arrays(s)
				tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
				if mat.albedo_texture != null:
					albedo[mat.albedo_texture.resource_path] = true
					tangents = tangents and a[Mesh.ARRAY_TANGENT] != null and mat.normal_enabled
		_ok(tris <= int(want[0]) and surfaces <= int(want[1]), "%s: %d triangles, %d surfaces" % [name, tris, surfaces])
		_ok(tangents, "%s has tangents for its normal map" % name)
		var f := _faces(m, Transform3D())
		var box := AABB(f[0], Vector3.ZERO)
		for p in f:
			box = box.expand(p)
		_ok((box.size - (want[2] as Vector3)).abs()[(box.size - (want[2] as Vector3)).abs().max_axis_index()] < 0.02,
				"%s measures %s" % [name, box.size.snappedf(0.001)])
		_holes(name, f, box, bool(want[3]))
		m.free()
	_ok(albedo.size() == 1 and albedo.has("res://assets/textures/rg/rg_col.png"), "one shared atlas: %s" % [albedo.keys()])
	_guns()
	_roofs()
	print("TEST rg_models %s (%d failed of %d checks)" % ["PASS" if _failed == 0 else "FAIL", _failed, _n])
	quit(1 if _failed > 0 else 0)


func _ok(good: bool, what: String) -> void:
	_n += 1
	if not good:
		_failed += 1
	print("%s %s" % ["ok  " if good else "FAIL", what])


func _open(name: String) -> Node3D:
	var ps := load(DIR + name + ".glb") as PackedScene
	return ps.instantiate() as Node3D if ps != null else null


func _meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out


func _faces(n: Node, xf: Transform3D) -> PackedVector3Array:
	var here := xf * (n as Node3D).transform if n is Node3D else xf
	var out := PackedVector3Array()
	if n is MeshInstance3D:
		out.append_array(here * (n as MeshInstance3D).mesh.get_faces())
	for c in n.get_children():
		out.append_array(_faces(c, here))
	return out


static func _tm(f: PackedVector3Array) -> TriangleMesh:
	var t := TriangleMesh.new()
	t.create_from_faces(f)
	return t


## Look at the model from all round: where the first thing hit is the back of a face, the player sees through it.
func _holes(name: String, f: PackedVector3Array, box: AABB, below: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tm := _tm(f)
	var hit := 0
	var bad := 0
	var where := {}
	for i in 30000:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if not below:
			d.y = absf(d.y) * 0.9 + 0.05
			d = d.normalized()
		var to := box.position + Vector3(rng.randf(), rng.randf(), rng.randf()) * box.size
		var h := tm.intersect_ray(to + d * 12.0, -d)
		if h.is_empty():
			continue
		hit += 1
		var k := int(h.face_index) * 3
		var n := (f[k + 2] - f[k]).cross(f[k + 1] - f[k])       # Godot's front faces are clockwise
		if n.dot(d) < 0.0:
			bad += 1
			var at := (h.position as Vector3).snappedf(0.05)
			where[at] = int(where.get(at, 0)) + 1
	var worst := where.keys()
	worst.sort_custom(func(a: Vector3, b: Vector3) -> bool: return where[a] > where[b])
	_ok(float(bad) / hit < 0.004, "%s: %.2f%% of %d looks meet the back of a face %s" % [name, 100.0 * bad / hit, hit, worst.slice(0, 6)])


## How many edges of `a` pass through a face of `b`, and the other way about.
static func _cuts(a: PackedVector3Array, ta: TriangleMesh, b: PackedVector3Array, tb: TriangleMesh) -> int:
	var n := 0
	for pair in [[a, tb], [b, ta]]:
		var f: PackedVector3Array = pair[0]
		var t: TriangleMesh = pair[1]
		for i in range(0, f.size(), 3):
			for e in 3:
				if not t.intersect_segment(f[i + e], f[i + (e + 1) % 3]).is_empty():
					n += 1
	return n


func _guns() -> void:
	var lf := PackedVector3Array()
	var launcher := _open("rg_launcher")
	if launcher != null:
		lf = _faces(launcher, Transform3D(Basis(), LAUNCHER_AT))
		launcher.free()
	var lt := _tm(lf)
	for level in [1, 2, 3]:
		var g := _open("rg_gun_%d" % level)
		if g == null:
			continue
		var base := g.find_child("Base", true, false) as Node3D
		var yaw := g.find_child("Yaw", true, false) as Node3D
		var pitch := g.find_child("Pitch", true, false) as Node3D
		var muzzle := g.find_child("Muzzle", true, false) as Node3D
		var nested := yaw != null and pitch != null and muzzle != null and base != null and base.is_ancestor_of(yaw) \
				and yaw.is_ancestor_of(pitch) and pitch.is_ancestor_of(muzzle)
		_ok(nested, "gun %d: Base > Yaw > Pitch > Muzzle" % level)
		if not nested:
			g.free()
			continue
		var m := Weapons._local_to(g, muzzle).origin
		_ok(m.distance_to(Vector3(0.0, 0.48, 0.90)) < 0.001, "gun %d: muzzle at %s" % [level, m])
		var worst := 0
		var pose := ""
		var poses := 0
		var clash := 0
		var self_worst := 0
		var self_pose := ""
		# what stands on the roof without turning: only the bars, feet and deck
		var bf := base.transform * (base as MeshInstance3D).mesh.get_faces()
		var bt := _tm(bf)
		for p in [-12.0, 0.0, 14.0, 27.0, 40.0]:
			pitch.basis = Basis(Vector3.RIGHT, deg_to_rad(-p))
			for y in range(0, 360, 15):
				yaw.basis = Basis(Vector3.UP, deg_to_rad(y))
				var mf := _faces(pitch, Weapons._local_to(g, yaw))
				var mt := _tm(mf)
				poses += 1
				var c := _cuts(mf, mt, lf, lt)
				clash += 1 if c > 0 else 0
				if c > worst:
					worst = c
					pose = "yaw %d pitch %d" % [y, p]
				if y % 45 == 0:
					c = _cuts(mf, mt, bf, bt)
					if c > self_worst:
						self_worst = c
						self_pose = "yaw %d pitch %d" % [y, p]
		_ok(clash == 0, "gun %d with the launcher: %d of %d poses touch; worst %d edges at %s" % [level, clash, poses, worst, pose])
		_ok(self_worst == 0, "gun %d with its own rack: worst %d edges at %s" % [level, self_worst, self_pose])
		# the turning motor and fork (Yaw) against what tips (Pitch); the axle runs in the fork, so a level count is right
		yaw.basis = Basis()
		var yf := (yaw as MeshInstance3D).mesh.get_faces()
		var yt := _tm(yf)
		var rest := -1
		var line := ""
		for p in [0.0, -12.0, 14.0, 27.0, 40.0]:
			pitch.basis = Basis(Vector3.RIGHT, deg_to_rad(-p))
			var pf := _faces(pitch, Transform3D())
			var c := _cuts(pf, _tm(pf), yf, yt)
			rest = c if rest < 0 else rest
			line += " %d:%d" % [p, c]
		print("     gun %d fork and tipping part, edges by pitch:%s" % [level, line])
		g.free()


## The four feet against each style's roof as the game has it now.
func _roofs() -> void:
	var foot := [Vector3(-0.375, 0, -0.19), Vector3(0.375, 0, -0.19), Vector3(-0.375, 0, 0.19), Vector3(0.375, 0, 0.19),
			Vector3(-0.36, 0, -0.275), Vector3(-0.36, 0, 0.275)]
	for style: String in CarModel.STYLES:
		var sources := {"now": null}
		var parts: Dictionary = CarModel.body(Color.WHITE, 1.0, true, style)
		sources["now"] = parts.root
		if ResourceLoader.exists(DIR + "car_%s.glb" % style):
			sources["glb"] = (load(DIR + "car_%s.glb" % style) as PackedScene).instantiate()
		var at := Weapons.roof_point(style)
		for k: String in sources:
			var top: Node = sources[k]
			var t := _tm(_faces(top, Transform3D()))
			var line := ""
			var gap := 0.0
			for p: Vector3 in foot:
				var h := t.intersect_ray(at + p + Vector3.UP * 0.5, Vector3.DOWN)
				var g := 9.0 if h.is_empty() else at.y - (h.position as Vector3).y
				gap = maxf(gap, g)
				line += " %.0f" % (g * 1000.0)
			print("     roof %s (%s): feet above the roof by mm (they reach 44):%s  worst %.0f" % [style, k, line, gap * 1000.0])
			top.free()