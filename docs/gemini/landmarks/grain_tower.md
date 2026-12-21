# Grain Tower (mudflats off the Isle of Grain): Blender model

- Reference: `docs/gemini/landmarks/grain_tower.png` (Gemini), checked against what is known of the real tower. Layout follows the existing builder `LmRainham._grain_tower()` and the mapped OSM outline (tile `t_13_-7`, `_g` -60, `_hw` 153, `_hr` 233).
- Script: `tools/blender/lm_grain_tower.py` (log `tools/blender/grain_tower.log`)
- Model: `assets/models/grain_tower.glb` (5286 triangles, 10 materials)
- Preview: `tools/blender/previews/grain_tower.png` (from the south-west). Set env `GT_CAM="x,y,z"` before running to render another direction (for example `1.1,0.9,0.5` shows the stair and the landing stage).

## What is modelled

- Oval granite drum (`ch_greystone`, 20.4 x 19.6 m) on a battered, weed-stained base (`#5d5c50`), a rusted iron band low down, a granite cornice at 12.4-12.9 m, slit embrasures and upper windows with granite heads, rust streaks, and a door onto the landing stage.
- WW2 concrete works on top (`ch_conc`): roof slab and parapet (open where the barrack block abuts), a two-storey gun house / crew block over the west half, the square director tower with an observation cabin and overhanging roof slab (top 23.3 m), a steel zig-zag stair with landings and handrails up its east face, a low gun emplacement with steps on the south-east, and rail posts.
- The barrack block on the west-north-west: two storeys of brick (`ch_brick_old`) with concrete bands, lintels, floor and roof slabs (roof upstand at 15.3 m = `_hw`) on eight braced concrete legs (`ch_conc_dk`). Its long side butts against the drum as in the mapped outline. The south-west end has a door, a steel landing and a ladder down to the mud.
- The small concrete landing stage on legs on the north-east, the part of the outline that sticks out there, with parapets and a ladder.

## Placement

- Origin OX, OZ = 13973.2, -6798.4 (the centre of the drum). Ground Y0 = -6.0 (the mapped `_g` and the builder's ground). The base and legs go 1 m below it into the mud.
- No turn: the drum is modelled on the map axes, and the barrack block (55.6 degrees) and the stage are turned in the mesh itself.

```gdscript
LmChatham._blender("grain_tower.glb", "Grain Tower", 13973.2, -6.0, -6798.4,
	[13975.5, -6807.7, 13980.1, -6805.3, 13983.9, -6807.3, 13987.0, -6799.8, 13983.4, -6798.6, 13982.9, -6795.2, 13981.9, -6793.2, 13979.7, -6790.7, 13977.9, -6789.6, 13974.7, -6788.7, 13970.0, -6789.3, 13967.1, -6791.1, 13964.9, -6794.1, 13963.2, -6797.1, 13953.1, -6803.6, 13960.6, -6813.4, 13968.5, -6808.6, 13972.2, -6807.8], 17.3)
```

- foot (game x, z): the mapped outline as it is (drum, barrack block and landing stage in one ring). The first point is the SKIP point.
- top: 17.3 absolute (`_blender` takes an absolute Y), which is 23.3 m above Y0 (director tower roof slab, = `_hr`). Drum top 12.4, roof parapet 14.4, gun house roof 18.3, barrack block roof 15.3.

## SKIP

- First point of the mapped footprint: `Vector2(13975.5, -6807.7)`. It is **already** in `LmRainham.SKIP` (scripts/lm_rainham.gd line 21), so nothing to add.

## Builder lines to replace when wiring in (scripts/lm_rainham.gd)

- In `factories()`, case `"13_-7"` (line 63): replace `out.append(func(): return _grain_tower())` with
  `out.append(func(): return LmChatham._blender("grain_tower.glb", "Grain Tower", 13973.2, -6.0, -6798.4, [13975.5, -6807.7, 13980.1, -6805.3, 13983.9, -6807.3, 13987.0, -6799.8, 13983.4, -6798.6, 13982.9, -6795.2, 13981.9, -6793.2, 13979.7, -6790.7, 13977.9, -6789.6, 13974.7, -6788.7, 13970.0, -6789.3, 13967.1, -6791.1, 13964.9, -6794.1, 13963.2, -6797.1, 13953.1, -6803.6, 13960.6, -6813.4, 13968.5, -6808.6, 13972.2, -6807.8], 17.3))`
- Remove the box builder `static func _grain_tower()` (lines 789-807: doc comment and body).
- Note: the old builder had a 2500 m visibility range; `_blender` sets 1800 m. Raise it for this one if the tower should stay visible from the far shore.

## Known approximations

- The north-east landing stage's purpose and height (deck at 5.0 m) are guessed from the outline; the real structure there may differ.
- The arrangement of the roof works (gun house, director tower, emplacement) follows the Gemini image and general knowledge, not a measured survey.
