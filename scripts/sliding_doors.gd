extends Node3D
## A pair of glass doors that slide apart when somebody comes near and shut again behind them. Origin: middle of the
## opening on the floor, x along the wall, z out of it. The leaves are solid, so shut doors stop you.
const W := 1.1
const H := 2.34
const SPEED := 1.6
const NEAR := 2.6
var _leaf: Array[AnimatableBody3D] = []
var _area: Area3D
var _open := 0.0
var held := false          # tests and pictures: keep them open


func _ready() -> void:
	for s in [-1.0, 1.0]:
		var a := AnimatableBody3D.new()
		a.sync_to_physics = false
		for p in [[Vector3(W - 0.08, H, 0.03), Vector3.ZERO, "st_glass"], [Vector3(0.06, H, 0.06), Vector3(-W * 0.5 + 0.03, 0, 0), "st_frame"], [Vector3(0.06, H, 0.06), Vector3(W * 0.5 - 0.03, 0, 0), "st_frame"],
				[Vector3(W, 0.08, 0.06), Vector3(0, -H * 0.5 + 0.04, 0), "st_frame"], [Vector3(W, 0.08, 0.06), Vector3(0, H * 0.5 - 0.04, 0), "st_frame"]]:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new(); bm.size = p[0]; mi.mesh = bm; mi.position = p[1]
			mi.material_override = Landmarks.mat(p[2])
			a.add_child(mi)
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(W, H, 0.08); cs.shape = bs
		a.add_child(cs); add_child(a); _leaf.append(a)
	_area = Area3D.new(); _area.collision_layer = 0; _area.collision_mask = 0xFFFFFFFF; _area.monitorable = false
	var c2 := CollisionShape3D.new(); var b2 := BoxShape3D.new(); b2.size = Vector3(W * 2.4, 1.6, NEAR * 2.0); c2.shape = b2; c2.position.y = 1.1
	_area.add_child(c2); add_child(_area)
	_place()


func is_open() -> bool:
	return _open > 0.95


func _physics_process(dt: float) -> void:
	var want := held
	if not want:
		for b in _area.get_overlapping_bodies():
			if b is CharacterBody3D or (b is AnimatableBody3D and not _leaf.has(b)):
				want = true
				break
	var t := move_toward(_open, 1.0 if want else 0.0, dt * SPEED)
	if t != _open:
		_open = t
		_place()


func _place() -> void:
	for i in 2:
		_leaf[i].position = Vector3((-1.0 if i == 0 else 1.0) * W * (0.5 + 0.94 * _open), H * 0.5, -0.24)
