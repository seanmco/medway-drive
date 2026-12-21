# St Nicholas, Rochester - Blender model

- Reference: `docs/gemini/landmarks/st_nicholas_rochester.png` (Gemini). Used for the look and level of detail
  (ragstone with pale dressed quoins, Perpendicular windows, battlemented tower with a white cupola, low aisle
  roofs behind parapets, buttresses). The plan follows the mapped outline and the old box builder, not the image:
  the tower stands inside the north-west corner of the outline (not projecting), the nave is a single tall
  tiled range with a coped west gable over a five-light west window and west door, and the east end is a
  lower, wide chancel. The image's grey slate roofs are tiled here, as in the old builder: the Historic
  England listing (1299749) gives "coursed rubble ragstone" walls and a Kent tile roof, a three-stage
  north-west tower with a moulded west doorway, a plain parapet to the south aisle, and five-light west and
  east windows.
- Open question: the listing says the tower's parapet "has been removed" and does not mention a cupola; the
  battlements and white cupola follow the brief and the old builder and should be checked against a photo.
- Script: `tools/blender/lm_st_nicholas_rochester.py` (log `tools/blender/st_nicholas_rochester.log`; env
  `SN_CAM="x,y,z"` for another preview direction, e.g. `1.0,-0.1,0.5` from the north-east)
- Model: `assets/models/st_nicholas_rochester.glb` - 6138 triangles, 9 materials
- Preview: `tools/blender/previews/st_nicholas_rochester.png` (from the south-west, west front and south aisle)

## What is modelled

Ragstone (`ch_rag`) nave-and-aisles block 22.8 x 20.9 m, aisle walls to 7.4 m with plain coped parapets (to
8.2 m) and low lead lean-to roofs; nave walls to 8.3 m under a `ch_tile` roof with its ridge at 11.8 m (the
mapped `_hr`), coped west and east gables with kneelers and a cross on the west apex. Chancel 6.6 x 14.1 m, eaves
7.0, ridge 10.0, coped east gable with cross and five-light transomed east window, two-light side windows.
Three-light Perpendicular windows with hood moulds along both aisles, three-light south aisle west window,
five-light transomed west window over a four-centred west door, south door with a small window over,
two-light aisle east windows. Two-stage buttresses with stone set-offs along the aisles and at the corners;
dressed-stone (`ch_ashlar_lt`) plinth, string courses and alternating quoins.
Tower 5.6 m square in the north-west corner: body to 14.5 m, parapet to 15.1, merlons to 15.9; string courses,
corbel course, three-stage angle buttresses at the outer corner, a pointed west doorway, lancets in the lower stages and louvred two-light
belfry openings on all four faces; an octagonal white lantern cupola with a lead dome, gilt ball, cross and vane
(tip about 18.9 m above Y0).
Materials: `ch_rag`, `ch_ashlar_lt`, `ch_tile`, `glass`, `#4a3322` (doors), `#26231f` (louvres, lantern
interior, vane rod), `#6e7275` (lead), `#e9e7e0` (cupola), `#b9a24e` (ball, vane).

## Placement

Origin = the old builder's kit origin, OX, OZ = -1844.37, 65.92; ground Y0 = 7.2 (as the old builder; the tile
gives `_g` 75, walls go 1.2 m below Y0). The model is turned onto the outline's bearing in the mesh itself
(u axis = game (-0.6436, -0.7654), towards the west front on College Yard), so no node rotation.

```gdscript
return LmChatham._blender("st_nicholas_rochester.glb", "St Nicholas Church", -1844.37, 7.2, 65.92, [-1861.8, 61.4, -1845.9, 47.9, -1838.9, 56.3, -1831.4, 65.5, -1834.1, 67.7, -1831.2, 70.8, -1829.7, 72.6, -1840.3, 81.8, -1844.7, 76.9, -1847.0, 79.0], 19.0)
```

- foot (game x, z): the mapped outline exactly as in `data/tiles/t_-2_0.json` ("St Nicholas", `_g` 75, `_hw` 78,
  `_hr` 118). Buttresses stand up to 0.9 m outside it.
- top: 19.0 absolute = Y0 + 11.8 (nave ridge). Tower merlons reach Y0 + 15.9 (23.1), cupola vane about Y0 + 18.9.

## SKIP

First point of the mapped footprint: `Vector2(-1861.8, 61.4)`. It is **already** in `LmRochester.SKIP`
(scripts/lm_rochester.gd line 11, "St Nicholas"), so nothing to add.

## Builder lines to replace (scripts/lm_rochester.gd, `_st_nicholas()`)

- Replace the body of `_st_nicholas()`, lines 476-507 (from
  `var k := _kit(Vector2(-1844.37, 65.92), Vector2(-0.6436, -0.7654), 7.2)` through
  `return Landmarks._batch(k, "St Nicholas Church")`), with the single `return LmChatham._blender(...)` line above.
  The signature (line 475) and the `"-2_0"` entry in `factories()` (line 50) stay; the doc comment (lines 473-474)
  can be kept or trimmed. Keep the helpers (`_win`, `_win_u`, `_gable_u`, `_crown`): other builders use them.
