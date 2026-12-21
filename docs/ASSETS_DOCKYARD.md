# Dockyard and defence asset pack (Chatham Historic Dockyard, Fort Amherst)

Built by `tools/blender/dockyard.py` (Blender, headless). The models are in `assets/models/<name>.glb` and the
previews in `tools/blender/previews/<name>.png`. The log is `tools/blender/dockyard.log`.

Rebuild all models, or only the ones you name (the launcher detaches: wait for the log to end with `DONE`):

    blender-launcher.exe --background --python tools/blender/dockyard.py [-- covered_slip ropery_section ...]

Check the models and every placement below, headless (no import needed; reads the .glb files, the tile data,
the LIDAR terrain and the water mask):

    godot --headless --path . --script res://tools/test_dockyard_glb.gd      -> "TEST dockyard_glb (...) PASS"

Material names are game material keys: `ch_*` textures, `#rrggbb` colours and `glass`. `#1b2228` already maps to
glass through `LmChatham.BLENDER_MATS`. No new keys are needed.

## INTEGRATION (exact)

This pack is assets only: no new scripts, no `setup(game)`, no input actions, no `--test` flags, nothing in
`scripts/main.gd`. The integrator edits **`scripts/lm_maritime.gd`** only:

1. Run the Godot import once (the new .glb files have no `.import` yet; `load()` returns null until then and
   `LmChatham._blender()` then returns an empty node).
2. `LmMaritime.SKIP`: add the first points of the two mapped footprints the models replace (this drops both the
   tile extrusion and the `landmarks.gd` site dressing, which runs after the SKIP test in `tile_builder.gd`):

   ```gdscript
   	Vector2(-293.1, -332.3),   # The Victorian Ropery (Blender model)
   	Vector2(-263.6, -331.3),   # The Guard House (Cafe) (Blender model)
   ```

   The No. 3 slip footprint is already in SKIP (`Vector2(-168.1, -721.5)`). Do not edit `landmarks.gd`.
3. `LmMaritime.factories()`, `"-1_-1"` branch: replace `out.append(func(): return _slip3())` with
   `out.append(func(): return _dockyard())`. Add a new branch to the `match`:

   ```gdscript
   		"-1_0":
   			out.append(func(): return _fort_bastion())
   ```

   (`_slip3()` can stay in the file unused or be deleted.)
4. Paste this block into `lm_maritime.gd` (parse-checked with Godot 4.8 `--check-only`):

```gdscript
## Dockyard pack (docs/ASSETS_DOCKYARD.md): Ropery centreline, Guard House (Cafe) outline, quay props.
const ROPE_S := Vector2(-376.79, 26.82)
const ROPE_U := Vector2(0.24738, -0.96892)
const ROPE_YAW := 1.3209
const ROPE_FOOT := [-384.30, 24.90, -369.28, 28.74, -277.25, -331.70, -292.27, -335.54]
const GUARD_FOOT := [-263.6, -331.3, -256.7, -329.0, -259.4, -321.0, -266.3, -323.3]
const DOCK_BOLLARDS: Array[Vector2] = [Vector2(-254, -683), Vector2(-265, -660), Vector2(-266, -650), Vector2(-266, -640),
	Vector2(-286, -608), Vector2(-286, -596), Vector2(-286, -584), Vector2(-298, -552), Vector2(-298, -540)]
const DOCK_CAPSTANS: Array[Vector2] = [Vector2(-264, -655), Vector2(-283, -602), Vector2(-295, -546)]
const PROP_VIS := 280.0


## A Blender model turned `yaw` about its origin (LmChatham._blender has no rotation); `vis` > 0 shortens its draw
## distance (props).
static func _dock(file: String, nm: String, x: float, y: float, z: float, yaw: float, foot: Array = [], top := 0.0, vis := 0.0) -> Node3D:
	var n := LmChatham._blender(file, nm, x, y, z, foot, top)
	if n.get_child_count() > 0:
		var inst := n.get_child(0) as Node3D
		inst.rotation.y = yaw
		if vis > 0.0:
			for mi in inst.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).visibility_range_end = vis
	return n


## Tile -1_-1: No. 3 Covered Slip, the Ropery, the Guard House (Cafe), slip aprons, quay props, crane, anchor.
static func _dockyard() -> Node3D:
	var root := Node3D.new()
	root.name = "Dockyard pack"
	root.add_child(_dock("covered_slip.glb", "No. 3 Covered Slip", -204.3, Terrain.height(-204.3, -720.2), -720.2, 0.0))
	root.add_child(_ropery())
	root.add_child(_dock("dockyard_guard_house.glb", "The Guard House (Cafe)", -261.5, Terrain.height(-261.5, -326.15), -326.15,
		1.2453, GUARD_FOOT, Terrain.height(-261.5, -326.15) + 4.4))
	root.add_child(_dock("slipway_apron.glb", "No. 3 slip mouth", -239.6, 1.3, -743.9, -0.588, [], 0.0, 600.0))
	for a: Vector2 in [Vector2(-143.5, -679.6), Vector2(-126.9, -668.5)]:
		root.add_child(_dock("slipway_apron.glb", "Slip hard standing", a.x, Terrain.height(a.x, a.y), a.y, -0.588, [], 0.0, 600.0))
	for b: Vector2 in DOCK_BOLLARDS:
		root.add_child(_dock("bollard_dock.glb", "Quay bollard", b.x, Terrain.height(b.x, b.y), b.y, 0.0, [], 0.0, PROP_VIS))
	for c: Vector2 in DOCK_CAPSTANS:
		root.add_child(_dock("capstan.glb", "Quay capstan", c.x, Terrain.height(c.x, c.y), c.y, 0.0, [], 0.0, PROP_VIS))
	root.add_child(_dock("dock_crane.glb", "Quay crane", -251.0, Terrain.height(-251.0, -672.0), -672.0, 2.785, [], 0.0, 900.0))
	root.add_child(_dock("anchor.glb", "Anchor, Main Gate", -240.0, Terrain.height(-240.0, -238.0), -238.0, 0.0, [], 0.0, PROP_VIS))
	root.add_child(_dock("anchor.glb", "Anchor, slips", -150.0, Terrain.height(-150.0, -650.0), -650.0, 0.0, [], 0.0, PROP_VIS))
	return root


## The Ropery: south end, six 60 m sections, north end, each at the ground under its own centre. Wall collision
## round the whole run hangs on the north end (the lowest ground), up to the south end's ground + 15.5 m.
static func _ropery() -> Node3D:
	var root := Node3D.new()
	root.name = "The Victorian Ropery"
	var top := Terrain.height(ROPE_S.x, ROPE_S.y) + 15.5
	# [distance of the origin along the centreline, distance of the centre, file, yaw]
	var pieces: Array = [[6.0, 3.0, "ropery_end.glb", ROPE_YAW + PI]]
	for i in 6:
		pieces.append([36.0 + 60.0 * i, 36.0 + 60.0 * i, "ropery_section.glb", ROPE_YAW])
	pieces.append([366.0, 369.0, "ropery_end.glb", ROPE_YAW])
	for k in pieces.size():
		var pc: Array = pieces[k]
		var p: Vector2 = ROPE_S + ROPE_U * float(pc[0])
		var c: Vector2 = ROPE_S + ROPE_U * float(pc[1])
		var foot: Array = ROPE_FOOT if k == pieces.size() - 1 else []
		root.add_child(_dock(String(pc[2]), "Ropery %d" % k, p.x, Terrain.height(c.x, c.y), p.y, float(pc[3]), foot, top))
	return root


## Tile -1_0: the Fort Amherst bastion on the scarp, its four guns, a sally port marker (mission 9) and trimesh
## collision so the rampart can be walked.
static func _fort_bastion() -> Node3D:
	var x := -252.0
	var z := 358.0
	var n := _dock("fort_amherst_bastion.glb", "Fort Amherst bastion", x, Terrain.height(x, z), z, -1.2208)
	if n.get_child_count() == 0:
		return n
	var model := n.get_child(0) as Node3D
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).create_trimesh_collision()
	for g: Vector4 in [Vector4(-3.67, 7.0, -7.26, -0.698), Vector4(-9.07, 7.0, -11.78, -0.698),
			Vector4(3.67, 7.0, -7.26, 0.698), Vector4(9.07, 7.0, -11.78, 0.698)]:
		model.add_child(_dock("cannon_on_carriage.glb", "Bastion gun", g.x, g.y, g.z, g.w, [], 0.0, PROP_VIS))
	var sally := Marker3D.new()
	sally.name = "SallyPort"
	sally.position = Vector3(-9.45, 0.0, -5.84)
	sally.rotation.y = atan2(-0.643, 0.766)
	model.add_child(sally)
	return n
```

Cost: about 20 extra draw-call nodes, all static, built once when the tile loads; nothing per frame. Props draw to
280 m, the aprons to 600 m, the crane to 900 m, the buildings to 1800 m (set by `_blender`).

## Conventions

- All positions are game metres: x east, z south, y up. Model axes: Blender x = game x, Blender -y = game +z.
- **Yaw** is `rotation.y` of the model instance (the first child of the node `_blender()` returns; `_dock` sets it).
  To turn a model's local +x onto a game direction (dx, dz): `yaw = atan2(-dz, dx)`. To turn its front (model +z,
  Blender -y) onto (dx, dz): `yaw = atan2(dx, dz)`.
- Ground is `Terrain.height(x, z)` (LIDAR), **not** the footprint's `_g`: at the slip the `_g` (1.3) is the river-end
  level and the inland ground is 4.5; at the Ropery `_g` is 6.4 but the ground runs 9.9 (south) to 6.8 (north).
- Collision: `_blender(..., foot, top)` builds vertical walls round the closed ring `foot` (flat `[x0, z0, x1, z1, ...]`
  game coordinates) from the instance y up to `top`. Open structures and props get none.

## Models

| Model | Size (m) | Tris | Origin and orientation |
|---|---|---|---|
| covered_slip | 92 x 43, 20.0 high | 2556 | Map origin, rotation baked in (yaw 0). Posts and slip bed reach 3.5 m below the origin |
| ropery_section | 60 x 15.5, 14.9 high (vents) | 3106 | Centre, ground level. Runs along local +x; ends open. Walls reach 1.6 m below the origin |
| ropery_end | 6 (+0.4 overhang) x 15.5 | 1274 | x = 0 joins a section, gable end at local +x = 6. Walls reach 1.6 m below |
| dockyard_guard_house | 8.4 x 7.2, 7.6 high (chimney) | 896 | Centre of the plan. The colonnade faces model +z |
| fort_amherst_bastion | 35 x 45, 8.4 above / 4 below origin | 398 | Salient corner at ground level, pointing model +z; rampart runs back along -z |
| slipway_apron | 20 x 20, 3.3 deep | 24 | Centre. Setts at +0.08, granite gutter along local x at +0.10 |
| capstan | 1.24 dia, 1.1 high | 446 | Centre of the base |
| bollard_dock | 0.64 dia, 0.72 high | 156 | Centre of the base |
| anchor | 3.4 x 3.6, 4.4 high, on a plinth | 400 | Centre of the plinth |
| cannon_on_carriage | 1.0 x 3.1, 1.23 high | 476 | Centre of the carriage. The muzzle points model +z |
| dock_crane | 18 x 6, 18.9 high | 904 | Centre of the portal. The jib reaches local +x (13.6 m out); track along x |

## Placements (all verified by `tools/test_dockyard_glb.gd`)

### No. 3 Covered Slip

- `covered_slip` at `(-204.3, Terrain.height, -720.2)` (ground 4.50), yaw 0. 96% of the post feet fall on the
  mapped "No. 3 Covered Slipway" footprint; the ridge runs along (0.832, 0.555). The river end ground drops to 1.5,
  which the posts and the deep granite slip bed reach.
- The footprint is already in `LmMaritime.SKIP`. The model replaces `LmMaritime._slip3()`.
- Open sides, no collision. Optional post boxes: 11 frames 7.05 m apart from the river end, at ±12.5 m and ±21 m
  from the axis.

### The Ropery (Double Ropehouse)

- Centreline S = (-376.79, 26.82), direction u = (0.24738, -0.96892); 6 + 6 x 60 + 6 = 372 m. Sections yaw 1.3209;
  the south end yaw 4.4625 (1.3209 + PI). Origins: south end S + 6u = (-375.31, 21.01); sections at S + (36 + 60k)u
  = (-367.88, -8.06), (-353.04, -66.20), (-338.20, -124.33), (-323.36, -182.47), (-308.51, -240.60),
  (-293.67, -298.74); north end S + 366u = (-286.25, -327.81).
- Each piece sits at the ground under its centre (9.90, 9.72, 9.40, 9.09, 8.75, 7.48, 7.00, 6.75 south to north).
  The worst fall from a piece's centre to its end is 1.2 m, inside the 1.6 m the walls reach down. Neighbouring
  pieces step by up to 1.3 m at the roofline (sections 4/5).
- Cart doors face east (model +z), towards Dock Road. 93% of the wall feet fall on the mapped footprint.
- Collision: `ROPE_FOOT` is the model's own outline (S and S + 372u, ±7.75 m), on the north end piece, whose y is
  the lowest ground on the run.

### Dockyard guard house

- `dockyard_guard_house` at `(-261.5, Terrain.height, -326.15)` (ground 8.73), yaw 1.2453, on "The Guard House
  (Cafe)" (100% of the wall feet on the footprint). The colonnade faces east. `foot` = `GUARD_FOOT`, top ground + 4.4.
- The long "The Guard House" by the Main Gate (50 x 6 m) is a different building; this model does not fit it.

### Fort Amherst bastion

- The fort has no mapped outline. The bastion stands on the scarp south of "The Cannon Café": salient at
  `(-252, Terrain.height, 358)` (ground 26.38), yaw -1.2208, salient pointing west-south-west. Here the ground at
  both face ends (33.1 / 33.3) is level with the rampart top (33.4), the sally port opens at ground level (26.7),
  the back of the rampart runs into the hill (37.8), and no mapped road, path or building crosses the part above
  ground. (The earlier suggestion, (-255, 315) yaw -PI/2, put the rampart 4 m under the hill, buried the sally
  port 5 m deep and crossed a mapped building, a service road and three paths.)
- Sally port: local `(-9.45, 0, -5.84)`, 2.8 m wide, 3.8 m to the crown, facing local (-0.643, 0, 0.766). Visual
  only (dark recess, iron gate): `_fort_bastion()` adds a `SallyPort` Marker3D there for mission 9's door.
- Guns: four `cannon_on_carriage` as children of the model node (so the bastion yaw applies), local
  `(-3.67, 7, -7.26)` and `(-9.07, 7, -11.78)` yaw -0.698, `(3.67, 7, -7.26)` and `(9.07, 7, -11.78)` yaw 0.698.
- Collision: trimesh from the model mesh (398 tris), not a `foot` ring (a ring would close across the rampart and
  make an invisible wall on it).

### Slipway apron (stone setts)

- Slip mouth, partly awash: `(-239.6, 1.3, -743.9)`, yaw -0.588 (the river bed there is at -1.6; the tile is 3.3 m
  deep). It sits below the granite face at the river end of the slip bed.
- Hard standing beyond the apse, butted 20 m apart along the slip axis: `(-143.5, gy, -679.6)` and
  `(-126.9, gy, -668.5)`, yaw -0.588, ground from `Terrain.height`. Neither touches a mapped building.

### Quayside props (river wall west of the slips)

The quay between the open slips is ground 4.4 to 4.6; the open slips (low ground, 1 to 2 m) run north-east from
the river between z -700 and -650, -634 and -586, -574 and -544. Every point below is quay-high land with the river
3.5 to 8.5 m to the west (checked against `data/water_mask.png` and the LIDAR). Use them as they are; no runtime
snapping.

- `bollard_dock`, yaw 0: (-254, -683), (-265, -660), (-266, -650), (-266, -640), (-286, -608), (-286, -596),
  (-286, -584), (-298, -552), (-298, -540)
- `capstan`, yaw 0: (-264, -655), (-283, -602), (-295, -546)
- `dock_crane`: `(-251, gy, -672)`, yaw 2.785: all four portal legs on the quay (4.4 to 4.5), jib head over the
  river at (-263.7, -676.7).
- `anchor` displays, yaw 0: `(-240, gy, -238)` inside the Main Gate (clear of Maingate Road), and
  `(-150, gy, -650)` landward of the slips.

## Budget notes

- All buildings are under 6000 tris and all props under 600; the crane is 904. About 30 instances in all, so no
  MultiMesh is needed. Props get `visibility_range_end` 280 m through `_dock(..., vis)`.
