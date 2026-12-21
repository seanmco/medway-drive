# St Margaret's Church, Rainham High Street (A2) - Blender model

- Reference: `docs/gemini/landmarks/st_margarets_rainham.png` (Gemini). Its south lean-to aisle with a parapet is
  not followed: the plan follows the mapped outline and the old box builder (north aisle and nave under two
  parallel tiled roofs, chancel and north chapel with twin east gables).
- Script: `tools/blender/lm_st_margarets_rainham.py` (log `tools/blender/st_margarets_rainham.log`)
- Model: `assets/models/st_margarets_rainham.glb` - 4988 triangles, 9 materials
- Preview: `tools/blender/previews/st_margarets_rainham.png` (from the south-west, like the Gemini image). Set env
  `SM_CAM="x,y,z"` before running to render another direction (e.g. `-0.6,1.0,0.5` for the A2 side).

## What is modelled

Pale ragstone west tower (`ch_greystone`) 8.2 x 9.55 m, body to 24.4 m, parapet to 25.0 and merlons to 25.8, with
plinth, two dressed string courses, corbel course, lead flat and flagstaff; three-stage angle buttresses at both
west corners and a clasping buttress at the north-east corner; pointed west door with label, three-light west
window, small middle-stage lancets, two-light louvred belfry openings on all four faces. Octagonal stair turret at
the south-east corner rising to 27.4 m with its own battlements (28.25 m) and stair slits.
Flint-and-rubble (`ch_rag`) north aisle (eaves 6.3, ridge 10.7) and nave (eaves 7.0, ridge 12.2), north chapel
(eaves 5.8, ridge 9.7) and chancel (eaves 6.0, ridge 10.1), all under `ch_tile` with stone eaves and plinth
courses; coped east gables with cross finials over two big three-light east windows; two-light pointed windows
with stone surrounds, mullions and sills; priest's door; two-stage buttresses with sloping stone set-offs;
north porch (towards the A2) and south porch with coped gables, crosses and pointed doorways.
Materials: `ch_rag`, `ch_greystone`, `ch_ashlar_lt`, `ch_tile`, `glass`, `#4a3322` (doors), `#26231f` (louvres,
slits), `#6e7275` (lead), `#e8e8e4` (flagstaff).

## Placement

Origin = the old builder's kit origin, OX, OZ = 5483.6, 2984.5 (the north-west corner of the north aisle, second
point of the mapped outline); ground Y0 = 40.9 (as the old builder; walls go 1.2 m below it). The model is turned
onto the outline's bearing in the mesh itself (u axis = game (0.990, 0.140)), so no node rotation.

```gdscript
var root := LmChatham._blender("st_margarets_rainham.glb", "St Margarets Church Rainham", 5483.6, 40.9, 2984.5,
	[5507.0, 2987.8, 5496.8, 2986.4, 5497.3, 2982.9, 5492.7, 2982.3, 5492.2, 2985.7, 5483.6, 2984.5, 5482.4, 2993.3, 5474.2, 2992.1, 5472.9, 3001.6, 5484.3, 3003.2, 5483.8, 3006.6, 5488.4, 3007.3, 5488.8, 3003.8, 5504.4, 3006.0, 5504.8, 3003.3, 5516.8, 3005.0, 5518.8, 2990.9, 5506.8, 2989.3], 53.1)
```

- foot (game x, z): the mapped outline (tile t_5_2, `_g` 409, `_hw` 71, `_hr` 151) with notches added round the
  north porch (between 5496.8, 2986.4 and 5492.2, 2985.7) and the south porch (between 5484.3, 3003.2 and
  5488.8, 3003.8). The first point is still the mapped first point.
- top: 53.1 absolute = Y0 + 12.2 (nave ridge). Tower parapet merlons reach Y0 + 25.8 (66.7), turret merlons
  Y0 + 28.25 (69.15), flagstaff tip Y0 + 30.4.

## SKIP

First point of the mapped footprint: `Vector2(5507.0, 2987.8)`. It is **already** in `LmRainham.SKIP` (line 9,
"St Margaret's, Rainham"), so nothing to add.

## Builder lines to replace (scripts/lm_rainham.gd, `_st_margarets()`)

- Replace lines 387-426 (from `var k := _kit(Vector2(5483.6, 2984.5), Vector2(0.990, 0.140), 40.9)` through
  `var root := _done(k, "St Margarets Church Rainham", 1500.0)`) with the single `var root := LmChatham._blender(...)`
  line above.
- Keep lines 427-437: the flint churchyard wall with its brick coping and gate piers along the A2 is still built
  there and added to `root`. The `"5_2"` entry in `factories()` (line 33) stays as it is.
