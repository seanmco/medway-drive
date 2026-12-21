# Temple Manor, Knight Road, Strood (Blender model)

- Reference: docs/gemini/landmarks/temple_manor.png (Gemini). Layout follows the existing builder `LmStrood._temple_manor()` and the mapped OSM outline (tile t_-3_0, `_g` 56, `_hw` 47, `_hr` 92).
- Script: tools/blender/lm_temple_manor.py (log tools/blender/temple_manor.log)
- Model: assets/models/temple_manor.glb (3136 triangles, 13 materials)
- Preview: tools/blender/previews/temple_manor.png (from the north-west, lawn side). Set env `TM_CAM="x,y,z"` before running to render another direction.

## Placement

- Origin OX, OZ = -2813.7, 63.7; ground Y0 = 5.6 (walls go 0.6 m below it for the slope).
- Turned by the outline's skew in the mesh itself (no node rotation needed).

```gdscript
LmChatham._blender("temple_manor.glb", "Temple Manor", -2813.7, 5.6, 63.7,
	[-2823.8, 58.9, -2819.3, 58.94, -2819.3, 57.22, -2813.5, 57.3, -2813.5, 59.0, -2803.5, 59.1, -2803.6, 68.6, -2823.9, 68.3], 9.9)
```

- foot (game x,z): the mapped outline `[-2823.8, 58.9, -2803.5, 59.1, -2803.6, 68.6, -2823.9, 68.3]` with a notch pushed 1.7 m north (to game z ~57.2) between x -2819.3 and -2813.5, so the timber porch and stair on the lawn side are inside the collision too. The first point is still the SKIP point.
- top: 9.9 m above Y0 (west block ridge). Hall ridge 9.2, east block hip 7.2, chimney pots reach 12.25.
- Porch posts, stair stringers and newels go down to -0.6 like the walls, so they stay grounded on the slope.

## SKIP

- First point of the mapped footprint: `Vector2(-2823.8, 58.9)`. It is **already** in `LmStrood.SKIP` (line 11), so nothing to add.

## Builder lines to remove when wiring in

- scripts/lm_strood.gd: the whole body of `_temple_manor()` (lines 511-565, from `var k := _kit(Vector2(-2813.70, 63.70) ...` to `return Landmarks._batch(k, "Temple Manor")`). Either make it return `LmChatham._blender(...)` (the call above), or change the `"-3_0"` entry in `factories()` (line 76) to call `_blender` directly and delete the function.
