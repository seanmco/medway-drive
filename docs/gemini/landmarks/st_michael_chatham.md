# St Michael the Archangel RC church (1862-3, Henry Clutton), Hills Terrace, Chatham - Blender model

- Reference: `docs/gemini/landmarks/st_michael_chatham.png` (Gemini). Followed for the look (west gable with a
  big rose window over a small gabled porch, pinnacled buttresses flanking the rose and at the west corners,
  bands, tall lancets between stepped side buttresses, one big slate roof with ridge cresting and two small
  ridge ventilators, a bellcote on the nave east gable, lower chancel). The plan follows the mapped outline and
  the old box builder: one wide aisleless nave 27.8 x 18.8 m and a chancel off-centre to the south.
- Walls are yellow stock brick (`ch_stock_dk`) with dark brick bands (`ch_brick_brown`) and pale stone dressings.
  The Taking Stock survey of the church gives stock brick in English bond with dark brick bands and stone
  dressings, as the old builder (from photographs) has it; the Gemini image's stone rubble is wrong.
- Script: `tools/blender/lm_st_michael_chatham.py` (log `tools/blender/st_michael_chatham.log`)
- Model: `assets/models/st_michael_chatham.glb` - 7006 triangles, 9 materials
- Preview: `tools/blender/previews/st_michael_chatham.png` (from the south-west). Set env `SMC_CAM="x,y,z"`
  before running for another direction (e.g. `-1.0,-0.25,0.2` west front, `1.0,0.8,0.4` north-east).

## What is modelled

Nave walls to 7.6 m (eaves) under a slate roof rising 7.4 m (ridge 15.0 m, mapped `_hr` 14.8), stone plinth,
dark brick sill band (2.1 m) and springing band (5.0 m) and eaves course, iron gutters, coped gables with kneelers and crosses.
West front: rose window (r 2.15 m, centre 10.4 m) with hub, six bars and six foils; gabled porch 1.3 m deep with
pointed door, shafts and cross; two lancets; buttresses flanking the rose (to 8.6 m, pinnacles) and clasping pairs
at both corners (pinnacled on the west face). Sides: five lancets (1.0 x 4.0 m, hood-moulds and sills) between
stepped buttresses. Nave east gable: stone bellcote with a pointed opening, gabled cap and cross; a lancet each
side of the chancel. Chancel: eaves 6.0, ridge 10.6, stepped triple east lancet and a roundel, three lancets a
side, buttresses, vestry door on the south side. Ridge cresting and two louvred lead ventilators.
Materials: `ch_stock_dk`, `ch_brick_brown`, `ch_ashlar_lt`, `ch_slate`, `glass`, `#4a3426` (doors), `#26231f` (rose backing,
bellcote opening), `#6e7275` (lead), `#44474c` (cresting, gutters, finials).

## Placement

Origin = the old builder's kit origin, OX, OZ = -605.2, 1162.2. Ground Y0 = 22.7, from the LIDAR ground round the
walls (21.7 at the low middle of the north side, 22.3 at the nave NE, 22.8-23.0 along the west front and south
side, 23.5 at the chancel SE); walls and buttresses go 1.6 m below Y0, so the north side does not float. The old
builder's 21.4 (0.3 under the mapped `_g` 21.7) is not used: it put the west door 1.6 m and the vestry door
1.7 m under the ground. The west door sits 0.27 m and the vestry door 0.45 m above Y0, at the local ground. The
model is turned onto the outline's bearing in the mesh itself (u axis = game (0.997, 0.075)), so no node rotation.

```gdscript
out.append(func(): return _blender("st_michael_chatham.glb", "St Michaels Chatham", -605.2, 22.7, 1162.2, [-623.8, 1151.4, -624.4, 1159.0, -625.7, 1158.9, -625.9, 1162.4, -624.6, 1162.5, -625.2, 1170.1, -597.2, 1172.2, -597.0, 1169.4, -586.5, 1170.2, -585.7, 1161.0, -596.7, 1160.1, -596.2, 1153.5], 37.7))
```

- foot (game x, z): the mapped outline "St Michael's" (tile t_-1_1, `_g` 217, `_hw` 80, `_hr` 148) with a notch
  added round the west porch (between the first point and -625.2, 1170.1). The first point is still the mapped
  first point.
- top: 37.7 absolute = Y0 + 15.0 (nave ridge). Bellcote cross tip about Y0 + 19.1 (41.8).

## SKIP

First point of the mapped footprint: `Vector2(-623.8, 1151.4)`. It is **already** in `LmChatham.SKIP`
(scripts/lm_chatham.gd line 12, "St Michael's RC church"), so nothing to add.

## Builder lines to replace (scripts/lm_chatham.gd)

- In `factories()`, tile `"-1_1"` (line 207): replace `out.append(func(): return _st_michaels())` with the
  `_blender(...)` line above.
- The whole `static func _st_michaels() -> Node3D:` (lines 1051-1085, doc comment through
  `return Landmarks._batch(k, "St Michaels Chatham")`) then becomes unused and can be deleted.
