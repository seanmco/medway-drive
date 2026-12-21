# Royal Engineers Museum (Ravelin Building, Brompton) - Blender model

- Reference: `docs/gemini/landmarks/re_museum.png` (Gemini), checked against the real 1905 building and the old box
  builder `LmMaritime._re_museum()` (which front faces the road: the east entrance front).
- Script: `tools/blender/lm_re_museum.py` (log `tools/blender/re_museum.log`). Optional env `RE_CAM="x,y,z"` and
  `RE_ZOOM` render the preview from another direction.
- Model: `assets/models/re_museum.glb` - 6070 triangles, 10 materials
- Preview: `tools/blender/previews/re_museum.png`

## What is modelled

The whole mapped block (about 56 x 49 m plus the back range and the entrance projection), two tall storeys of red
brick (`ch_brick_red`) banded with white stone (`ch_cream`) at sill, transom and head levels, a deeper string course,
cornice and stone coping; rough stone plinth (`ch_ashlar_base`); stone pilaster strips between every bay and at every
corner; white-framed windows with mullion and transom on every outside face. Entrance (east) front: two banded towers
(5.3 m square, 17.6 m) with crenellated corner piers, brick drums and white domes with finials; between them a porch
on four columns carrying a balustraded balcony, steps, door with fanlight, a great arched window with stone voussoirs
and keystone, and a raised centre parapet with a stone pediment. Four smaller domed corner turrets (two on the front,
two at the back corners). Slate roof ranges (`ch_slate`, ridge at the mapped roof height) round a lead flat with a
glazed lantern over the central hall; lead flats over the back range and the entrance block; six chimney stacks.

## Placement

Origin OX, OZ = 559.0, -241.85 (the old builder's kit centre, middle of the entrance front); Y0 = 31.4 (mapped
ground 31.7 m less 0.3 m; walls also go 0.5 m below Y0 so they never float). The mesh is built in world orientation
(u = game (0.401, -0.915) north along the front, v = (0.915, 0.401) east out of it), so no node rotation is needed.

```gdscript
LmChatham._blender("re_museum.glb", "Royal Engineers Museum", 559.0, 31.4, -241.85,
	[513.8, -285.1, 518.5, -283.2, 520.6, -288.0, 565.8, -269.0, 559.3, -253.9, 563.4, -252.2, 554.6, -231.5, 550.0, -233.4, 543.5, -218.1, 499.1, -236.8, 501.1, -241.6, 496.1, -243.7, 511.4, -279.5], 43.65)
```

- foot (game x, z, wall collision): the mapped OSM footprint "Ravelin Building" in tile `0_-1`
  (`_g` 317, `_hw` 98, `_hr` 117), closing duplicate point left out.
- top: 43.65 = slate ridge 12.25 above Y0 (mapped roof 11.7 m above ground). Parapet/coping top 10.25 above Y0 (41.65);
  front towers reach 21.5 above Y0 at the dome (52.9), finials 22.9 (54.3); corner turret domes 16.2 (47.6), finials 17.2.
- Entrance: three 0.15 m steps rise from the mapped ground (0.3 above Y0) to the door sill and porch floor 0.45 m
  above it; the steps go down to 0.5 below Y0, so they still meet the ground if it is up to 0.8 m lower there.
- Outside the collision outline: the porch, balcony and steps stand up to 4.6 m in front of the entrance (east) wall,
  and the towers/turrets stand 0.15-0.45 m proud of the outline.

## SKIP

First point of the mapped footprint: `Vector2(513.8, -285.1)`. It is **not** yet in `LmMaritime.SKIP` - add it
(e.g. `Vector2(513.8, -285.1),   # Royal Engineers Museum (Ravelin Building)`), otherwise the generic building is
drawn inside the model.

## Wiring it in (scripts/lm_maritime.gd)

- In `factories()`, case `"0_-1"`: replace `out.append(func(): return _re_museum())` with
  `out.append(func(): return LmChatham._blender("re_museum.glb", "Royal Engineers Museum", 559.0, 31.4, -241.85, [513.8, -285.1, 518.5, -283.2, 520.6, -288.0, 565.8, -269.0, 559.3, -253.9, 563.4, -252.2, 554.6, -231.5, 550.0, -233.4, 543.5, -218.1, 499.1, -236.8, 501.1, -241.6, 496.1, -243.7, 511.4, -279.5], 43.65))`
- Remove the box builder `static func _re_museum()` (doc comment and body, lines 786-827).

## Materials used

`ch_brick_red`, `ch_cream` (stone bands, dressings, porch; in `LmChatham.TEX`, flat in the Blender preview),
`ch_ashlar_base` (plinth), `ch_slate`, `glass`, and colours `#efece4` (window frames), `#50555a` (lead flats, ridges),
`#e4e3dd` (domes), `#3b2a22` (door), `#2a2826` (finials, lantern ribs).
