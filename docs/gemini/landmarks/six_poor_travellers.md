# The Six Poor Travellers' House (High Street, Rochester): Blender model

- Reference image: `docs/gemini/landmarks/six_poor_travellers.png` (Gemini). Used for level of detail and look;
  heights and massing follow the mapped OSM footprint (tile `-2_0`, "The Six Poor Travellers' House",
  `_g` 62, `_hw` 44, `_hr` 91) and the old box builder in `scripts/lm_rochester.gd`. The Gemini image shows three
  full storeys below the gables; the model keeps the real two storeys plus attics so the gable apexes land on the
  mapped 9.1 m roof height.
- Script: `tools/blender/lm_six_poor_travellers.py` (log `tools/blender/six_poor_travellers.log`; set env
  `SPT_EXTRA_VIEWS=<folder>` for extra front/back check renders)
- Model: `assets/models/six_poor_travellers.glb` (2630 triangles, 13 materials)
- Preview: `tools/blender/previews/six_poor_travellers.png`

## What is modelled

Front range 9.1 m wide x 6 m deep: pale render (ch_render) front of two storeys under three equal stone-coped gables
(apexes and main ridge 9.1 m, gable feet 6.4 m) with kneelers and finials; stone (ch_ashlar_lt) plinth, first-floor
string, cornice and pilaster strips; five two-light mullioned leaded casements with transoms, sills and label hoods,
small attic casements in the side gables and a carved roundel in the middle one; central panelled door in a stone
doorcase with a hood, the charity's inscribed tablet above it; rainwater pipes and hoppers at both ends; tiled
(ch_tile) roofs with the gable roofs running back into the main roof; rendered side gables. Behind it a lower brick
(ch_brick_old) rear range to the courtyard (eaves 5.0 m, ridge 7.6 m, ridge running back) with windows (upper back windows kept above the lean-to), and a
lean-to outshut at the back that follows the mapped slanted back line, its side walls cut to the roof slope.
Three brick stacks with pots (two on the party walls to 10.4 m, kept inside the side gables' faces).

## Placement

- Origin OX, OZ = -1754.8, 146.8 (the centre of the old `_front` kit, i.e. the middle of the street front),
  ground Y0 = 6.2 (tile `_g` 62). Walls go 0.6 m below Y0.
- Frame: +u = game (0.5496, 0.8354) along the front to the south, +v = game (-0.8354, 0.5496) out to the High
  Street. The model already carries that rotation: no extra rotation in Godot.
- top = 6.2 + 9.1 = 15.3 (absolute world height of the gable apexes / ridge; chimney pots reach about 17.2).

```gdscript
LmChatham._blender("six_poor_travellers.glb", "Six Poor Travellers House", -1754.8, 6.2, 146.8,
	[-1744.5, 134.7, -1742.2, 139.0, -1743.0, 139.9, -1740.8, 142.6, -1744.3, 145.0,
	 -1752.3, 150.6, -1757.3, 143.0, -1756.8, 142.7], 15.3)
```

foot = the mapped footprint exactly as in `data/tiles/t_-2_0.json` (game x, z).

## SKIP

Add to `LmRochester.SKIP` in `scripts/lm_rochester.gd` (it is not there yet):

```gdscript
	Vector2(-1744.5, 134.7),    # Six Poor Travellers' House
```

## Wiring in / lines to replace (scripts/lm_rochester.gd)

- In `factories`, case `"-2_0"` (line 48): replace `out.append(func(): return _six_poor_travellers())` with
  `out.append(func(): return LmChatham._blender(...))` using the call above.
- Remove the box builder `_six_poor_travellers()` with its doc comment (lines 421-445). Keep the helpers it used
  (`_win`, `_gable`, `_roof_v`): other builders in the file still call them.
