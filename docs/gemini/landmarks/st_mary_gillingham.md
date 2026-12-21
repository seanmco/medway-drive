# St Mary Magdalene, Gillingham Green - Blender model

- Reference: `docs/gemini/landmarks/st_mary_gillingham.png` (Gemini). Followed for the look (battlemented tower
  with a turret spirelet, battlemented aisles and clerestory, gabled south porch, red-tiled east gables). The plan
  follows the mapped outline and the old box builder instead of the image: the aisles run west alongside the
  tower's east half, and the east end is three parallel tiled ranges (north chapel, chancel, south chapel), not a
  transept. The churchyard, wall, trees and tombs in the image are not modelled.
- Script: `tools/blender/lm_st_mary_gillingham.py` (log `tools/blender/st_mary_gillingham.log`)
- Model: `assets/models/st_mary_gillingham.glb` - 6036 triangles, 10 materials
- Preview: `tools/blender/previews/st_mary_gillingham.png` (from the south-west, like the Gemini image). Set env
  `SM_CAM="x,y,z"` before running to render another direction (e.g. `0.9,-0.7,0.5` south-east, `-0.5,1.0,0.45`
  north-west).

## What is modelled

Grey ragstone west tower (`ch_ashlar_base`, the darker grey-buff ashlar, closer to the reference than the pale
`ch_greystone`) 8.0 x 9.5 m on the mapped west projection, body to 20.0 m, parapet to
20.6 and merlons to 21.4, with plinth, two string courses (6.4, 12.9), corbel course and lead flat; three-stage
angle buttresses at both west corners; pointed west door with label, two-light west window (kept below the 6.4 m
string course), gilt-rimmed clock
dial on the west face (10.1 m), small lancets, two-light louvred belfry openings on all four faces. Octagonal
stair turret at the south-east corner to 22.4 m under a lead spirelet with a cross/vane (tip about 26.4 m).
Flint-and-rubble (`ch_rag`) aisles 18.1 m across, walls to 5.4 m with battlemented parapets (to 6.4) and flat lead
roofs, running from the tower's mid-depth to the chancel; battlemented clerestory (to 8.4, merlons to 9.4) with four
two-light windows a side under a low lead roof; south porch with tiled roof, coped gable, cross and pointed door.
Chancel (eaves 6.0, ridge 10.2), north chapel (5.2 / 8.2) and south chapel (5.0 / 7.7) under `ch_tile` with stone
eaves and plinth courses, coped east gables, cross on the chancel gable and a three-light east window; priest's
door; battlemented flat-roofed vestry (3.4 m) along the north chapel; two-stage buttresses with stone set-offs.
Materials: `ch_rag`, `ch_ashlar_base`, `ch_ashlar_lt`, `ch_tile`, `glass`, `#4a3322` (doors), `#26231f` (louvres,
slits, vane), `#6e7275` (lead), `#b9a24e` (clock rim, hands), `#1c2027` (clock face).

## Placement

Origin = the old builder's kit origin, OX, OZ = 2245.15, -39.14; ground Y0 = 32.0 (as the old builder; the tile
gives `_g` 32.3, walls go 1.2 m below Y0 so either is covered). The model is turned onto the outline's bearing in
the mesh itself (u axis = game (0.9792, 0.2030)), so no node rotation.

```gdscript
return LmChatham._blender("st_mary_gillingham.glb", "St Mary Magdalene", 2245.15, 32.0, -39.14, [2228.6, -46.4, 2232.4, -45.6, 2233.4, -50.1, 2250.6, -46.5, 2250.9, -48.0, 2262.2, -45.6, 2261.9, -44.1, 2264.2, -43.6, 2261.4, -30.2, 2258.1, -30.9, 2257.2, -26.6, 2241.8, -29.8, 2241.2, -27.1, 2237.7, -27.8, 2238.3, -30.5, 2229.7, -32.3, 2230.6, -36.3, 2226.6, -37.1], 42.2)
```

- foot (game x, z): the mapped outline (tile t_2_-1, `_g` 323, `_hw` 69, `_hr` 128) with a notch added round the
  south porch (between 2257.2, -26.6 and 2229.7, -32.3). The first point is still the mapped first point.
- top: 42.2 absolute = Y0 + 10.2 (chancel ridge). Tower merlons reach Y0 + 21.4 (53.4), turret spirelet tip about
  Y0 + 26.4.

## SKIP

First point of the mapped footprint: `Vector2(2228.6, -46.4)`. It is **already** in `LmGillingham.SKIP`
(scripts/lm_gillingham.gd line 8, "St Mary Magdalene, Gillingham Green"), so nothing to add.

## Builder lines to replace (scripts/lm_gillingham.gd, `_st_mary()`)

- Replace the body of `_st_mary()`, lines 422-503 (from `var k := _kit(Vector2(2245.15, -39.14), Vector2(0.9792, 0.2030), 32.0)`
  through `return Landmarks._batch(k, "St Mary Magdalene")`), with the single `return LmChatham._blender(...)` line
  above. The function signature (line 421, `-> Node3D`) and the `"2_-1"` entry in `factories()` (line 168) stay as
  they are; the doc comment above it (lines ~410-420) can be kept or trimmed.
