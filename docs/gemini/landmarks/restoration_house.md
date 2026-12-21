# Restoration House (Crow Lane, Rochester): Blender model

- Reference image: `docs/gemini/landmarks/restoration_house.png` (Gemini). Used for level of detail and look only;
  the massing follows the mapped OSM footprint (tile `-2_0`), which gives two gabled end wings, a stepped centre
  with a projecting porch bay and a forward block on the east side.
- Script: `tools/blender/lm_restoration_house.py` (log `tools/blender/restoration_house.log`)
- Model: `assets/models/restoration_house.glb` (6768 triangles, 9 materials)
- Preview: `tools/blender/previews/restoration_house.png` (set env `RH_VIEW=front` for a close front view)

## Placement

- Origin OX, OZ = -1777.11, 414.44 (the centre used by the old `_kit` call), ground Y0 = 10.7 (tile `_g` 107)
- Walls 10.6 m to the eaves (tile `_hw` 106), wing ridges 14.0 m, main ridge 13.6 m, chimney pots to about 17.6 m.
  Walls are taken 0.6 m below Y0 for the slope of Crow Lane.
- Materials: ch_brick_old (walls), ch_brick_red (string courses, pilasters, copings, gauged heads), ch_tile (roofs),
  ch_ashlar_lt (doorcase, sills, gable stones), glass, #ecebe6 (sashes), #5a3127 (plinth), #3b2618 (door), #a85c3e (pots).

```gdscript
LmChatham._blender("restoration_house.glb", "Restoration House", -1777.11, 10.7, 414.44,
	[-1778.9, 398.0, -1762.4, 406.7, -1775.3, 430.9, -1790.1, 423.1, -1787.4, 418.0, -1784.7, 419.4,
	 -1783.2, 416.6, -1780.5, 418.0, -1779.8, 416.7, -1777.5, 417.9, -1776.3, 415.8, -1778.4, 414.7,
	 -1776.4, 410.9, -1774.0, 412.2, -1773.1, 410.5, -1775.4, 409.3, -1774.4, 407.3, -1781.8, 403.4],
	24.7)
```

- foot (game x, z): the mapped footprint above, 18 points, exactly as in `data/tiles/t_-2_0.json`.
- top (collision wall top, an ABSOLUTE world height like the other `_blender` calls): 24.7 = ground 10.7 + 14.0 m
  wing ridges. (Passing 14.0 would give walls only 3.3 m tall.)

## Wiring in (scripts/lm_rochester.gd)

- Add to `SKIP`: `Vector2(-1778.9, 398.0),    # Restoration House` (first point of the mapped footprint).
- In `factories`, case `"-2_0"`: replace `out.append(func(): return _restoration_house())` with the `_blender` call above
  (wrapped in a lambda, as for the other Blender landmarks).
- Remove the box builder `_restoration_house()` (the doc comment and function, lines 510-537: roofs, gables,
  porch bay, windows and chimney boxes), since the model replaces all of it and the mapped block is skipped.
