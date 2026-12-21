# Upnor Castle: Blender model

- Reference image: `docs/gemini/landmarks/upnor_castle.png` (Gemini). The layout follows the real fort and the
  game's existing placement in `scripts/lm_strood.gd` `_upnor_castle()`, not the image. The image puts the towers
  against the main block; in the real fort and in the game they stand apart, at the river ends of the courtyard walls.
- Build script: `tools/blender/lm_upnor_castle.py` (log `tools/blender/upnor_castle.log`)
- Model: `assets/models/upnor_castle.glb`: one mesh, 7869 triangles, 14 materials
  (ch_rag, ch_brick_old, ch_ashlar_lt, ch_tile, ch_timber, ch_paving, glass, #2a2724 dark, #6f7479 lead,
  #ecebe6 white, #26282a iron, #5a4a2a bell, #b8963a finial, #c8102e flag)
- Preview: `tools/blender/previews/upnor_castle.png` (seen from the river; the preview-only LIDAR ground and
  water are not in the .glb)

## What is modelled

- Ragstone main block on the river front (26 x 11 m) with a string course, a battlemented parapet, a low hipped
  clay-tile roof, two brick chimneys and two round battlemented stair turrets on the river face. The river face has
  round gun ports and three arched doors onto the bastion, with two rows of stone-mullioned windows above. The
  courtyard face has windows and two doors.
- Triangular water bastion out to the point in the river. It has a stone-coped parapet with embrasures, gun loops,
  a paved gun deck (6.94 m above Y0) running back to the main block, and four cannon on carriages. The timber
  palisade stands in the river 6 m out.
- North and south towers: square to the land and round to the river, with battlements, a string course, windows
  and a door.
- Landward curtain wall (53 m) with a brick coping and a leaning timber palisade. The courtyard side walls step
  down the slope to the towers, with heights taken from the LIDAR.
- Gatehouse: ragstone up to the gate storey and red brick above, with stone quoins and a band course, a
  buttressed arched gate with timber doors, an arms panel and a clock. It also has gun loops and windows, a
  battlemented brick parapet, a taller stair turret at the rear corner, a white timber bell turret with a lead cap
  and finial, a flagstaff with a red flag, and the brick-walled bridge over the ditch. The ditch is not in the 5 m
  terrain and the ground rises away from the gate, so the bridge deck ramps from 12.93 to 13.33 m above Y0 to stay
  on top of the LIDAR ground (it was buried by up to 0.6 m when flat).

## Placement

Origin OX, OZ = -200.0, -1870.0. Ground Y0 = -1.4 (the footprint's `_g` and the old builder's `g`).
All heights come from LIDAR (`data/terrain/h_-1_-2.bin`, sampled the same way as `Terrain.height`):

- The courtyard (yard) is 12.83 m above Y0. The terrain at the gate is 11.43 m.
- The curtain wall top is 16.83 m above Y0.
- The main block parapet is 20.33 m above Y0, and its roof ridge is 23.73 m.
- The towers are 20.83 m above Y0.
- The gatehouse parapet is 25.83 m above Y0.
- The top of the bell turret is 29.68 m above Y0 (28.28 absolute). The flagstaff top is 33.2 m above Y0.

```gdscript
LmChatham._blender("upnor_castle.glb", "Upnor Castle", -200.0, -1.4, -1870.0,
	[-185.7, -1891.1, -212.6, -1900.3, -221.1, -1875.7, -229.9, -1850.2, -208.8, -1843.0, -203.3, -1841.1, -168.6, -1860.2], 28.3)
```

- `foot` is the mapped OSM outline of the whole enclosure (tile `t_-1_-2.json`, `historic=castle`,
  `name=Upnor Castle`, `_g -14, _hw 32, _hr 112`). That includes the courtyard and the bastion. `_blender` builds
  only vertical walls round `foot` (from Y0 up to `top`), so the courtyard is not filled, but the wall runs across the
  gate, so nobody can walk in through it. If the courtyard
  should stay open to walk into later, use the main block alone for collision instead:
  `[-191.55, -1878.76, -201.48, -1854.74, -211.65, -1858.94, -201.72, -1882.96]`.
- Roof top (`top`): 28.3 (absolute; the top of the bell turret cap).

## Wiring it in (scripts/lm_strood.gd)

- Add the mapped footprint's first point to `SKIP`:
  `Vector2(-185.7, -1891.1),   # Upnor Castle (Blender model)`
- In `factories()`, case `"-1_-2"`: replace `func(): return _upnor_castle()` with
  `func(): return LmChatham._blender("upnor_castle.glb", ...)` as above.
- Delete `static func _upnor_castle()` and its doc comment (lines 659-770). Also delete `static func _ring()`
  (lines 652-656), because only `_upnor_castle` uses it. Keep `_quoin`, `_disc`, `_tower_top`, `_face`, `_win`,
  `_swin` and `_arched`, which other builders use.
- `scripts/landmarks.gd` `_details()`, case `"Upnor Castle"` (lines 485-492): this adds the old box main block on
  the generic mapped building. It stops being used once the footprint is in `SKIP`, so it can be removed.
- `_upnor_fronts()` (High Street cottages) is unrelated. Keep it.
