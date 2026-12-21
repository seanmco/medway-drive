# Fort Clarence, Maidstone Road, Rochester (Blender model)

- Reference: docs/gemini/landmarks/fort_clarence.png (Gemini). Layout follows the existing builder `LmRochester._fort_clarence()` and the mapped OSM outline (tile t_-3_0, `_g` 438, `_hw` 104, `_hr` 171).
- Script: tools/blender/lm_fort_clarence.py (log tools/blender/fort_clarence.log)
- Model: assets/models/fort_clarence.glb (5974 triangles, 7 materials)
- Preview: tools/blender/previews/fort_clarence.png (from the entrance / +u side). Set env `FC_CAM="x,y,z"` before running to render another direction (e.g. `-1.0,-0.6,0.45` shows the blunt salient).

## What is modelled

Four-storey tower of dark red-brown brick (`ch_brick_old`) on the mapped five-sided plan: a rectangle with a blunt
rounded salient (the outline's west end, -u in the builder frame). Round flanking turrets at the four main corners
(radius 2 m) rising a storey above the main parapet, each with a corbelled stone ring, crenellated top and musket
loops at every floor. Portland stone string courses (`ch_ashlar_lt`) at each floor, a grey stone plinth
(`ch_greystone`), a stone corbel table carrying the projecting battlemented parapet. Stone-framed windows, three a
floor on the long faces and the entrance face, two on each long salient face (the short apex faces are blind).
Entrance with stone surround and dark blue door in the middle of the +u face, its sill 2.8 m above Y0 where the
game's LIDAR ground meets that face (the ground under the tower slopes: 0.2-1.5 m above Y0 on the -v face, 1.8-2.2
on the +v face, 2.8-3.1 on the +u face, 4.6-6.4 at the salient, so the lower storeys are partly in the ground as
the tower is in its hillside; a door at Y0 would be buried). Lead flat with a low glazed barrel
roof (the flats conversion) visible over the parapet.

## Placement

- Origin OX, OZ = -2248.99, 932.62 (the box builder's kit centre); ground Y0 = 43.5 (as the builder; LIDAR ground 43.8, walls go 0.6 m below Y0).
- Turned in the mesh itself (no node rotation needed).
- Heights above Y0: corbel table 12.0, parapet 14.0, merlons 14.7, turret tops 16.0, turret merlons 16.8 (LIDAR `_hr` 17.1).

```gdscript
LmChatham._blender("fort_clarence.glb", "Fort Clarence", -2248.99, 43.5, 932.62,
	[-2258.5, 933.4, -2259.5, 933.7, -2260.4, 934.7, -2260.6, 936.2, -2254.2, 941.9, -2252.5, 942.9, -2250.6, 943.3, -2242.5, 942.3, -2241.0, 941.6, -2240.4, 940.1, -2241.1, 938.7, -2237.2, 925.5, -2239.2, 924.2, -2241.2, 924.1, -2242.5, 925.2, -2250.5, 923.0, -2251.1, 921.1, -2252.6, 920.4, -2253.6, 920.4, -2254.8, 921.4], 60.3)
```

- foot (game x,z): the mapped outline as is; the first point is the SKIP point.
- top: 60.3 absolute (Y0 43.5 + 16.8, turret merlons).

## SKIP

- First point of the mapped footprint: `Vector2(-2258.5, 933.4)`. It is **already** in `LmRochester.SKIP` (line 13), so nothing to add.

## Builder lines to replace when wiring in

- scripts/lm_rochester.gd: the body of `_fort_clarence()` (lines 715-738, from `var k := _kit(Vector2(-2248.99, 932.62) ...` to `return Landmarks._batch(k, "Fort Clarence")`). Either make it return the `LmChatham._blender(...)` call above, or change the `"-3_0"` entry in `factories()` (line 61, `out.append(func(): return _fort_clarence())`) to call `_blender` directly and delete the function (doc comment lines 712-713 too).
