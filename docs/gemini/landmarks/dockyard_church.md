# Royal Dockyard Church (Historic Dockyard, Chatham, 1808) - Blender model

- Reference: `docs/gemini/landmarks/dockyard_church.png` (Gemini), checked against what is known of the real church.
- Script: `tools/blender/lm_dockyard_church.py` (log `tools/blender/dockyard_church.log`; set env `DC_CAM="x,y,z"` to render another view)
- Model: `assets/models/dockyard_church.glb` - 4270 triangles, 10 materials
- Preview: `tools/blender/previews/dockyard_church.png` (from the south-east, entrance end)

## What is modelled

Yellow stock brick box (`ch_stock_g`) on a stone plinth (`ch_ashlar_lt`), 28.8 x 23.1 m on the mapped outline.
Two tiers of round-headed white sashes with stone sills and brick arch heads: seven bays on each long side, five on
each end (short lower windows below the galleries, tall upper ones). Stone band at gallery level, stone frieze and
projecting cornice, brick corner pilasters. Shallow slate gable roof (`ch_slate`, about 18 degrees) with a lead ridge
roll; full pediments on both ends with brick tympanum, stone raking cornices and a glazed oculus. Entrance (south,
towards the Main Gate) end: central doorway with stone surround, entablature, fanlight, double doors and two
half-round steps, plus two side doors with stone architraves, hoods and steps; one door in the north end. White bell
cupola on the ridge over the entrance end: square base, eight columns round a dark bell stage, lead dome, gilt ball
and weathervane.

## Placement

Origin and ground (Y0 = mapped ground 12.6 m less 0.4 m so the plinth never floats, same as the box builder):

```gdscript
LmChatham._blender("dockyard_church.glb", "Royal Dockyard Church", -216.6, 12.2, -282.6,
	[-222.2, -300.2, -201.0, -292.0, -210.5, -265.1, -221.9, -268.7, -232.6, -273.1], 29.0)
```

- OX, OZ = -216.6, -282.6 ; Y0 = 12.2
- foot (game x, z, wall collision) = the mapped outline `[-222.2, -300.2, -201.0, -292.0, -210.5, -265.1, -221.9, -268.7, -232.6, -273.1]`
  (the model is the rectangle A, B, C, E; point D lies 0.5 m off the C-E line)
- roof top (ridge) = 16.8 m above Y0 = 29.0 absolute (mapped _hr 16.4 m above 12.6 m ground); eaves 12.8 above Y0;
  the cupola weathervane reaches 23.05 above Y0 (35.25 absolute); steps stand up to 2.4 m out from the south end.

## SKIP

First point of the mapped footprint: `Vector2(-222.2, -300.2)` - already in `LmMaritime.SKIP` (keep it).

## Wiring it in (scripts/lm_maritime.gd)

- In `factories()`, case `"-1_-1"`: replace `out.append(func(): return _dockyard_church())` (line 36) with
  `out.append(func(): return LmChatham._blender("dockyard_church.glb", "Royal Dockyard Church", -216.6, 12.2, -282.6, [-222.2, -300.2, -201.0, -292.0, -210.5, -265.1, -221.9, -268.7, -232.6, -273.1], 29.0))`
- Remove the box builder `static func _dockyard_church()` (lines 457-498: doc comment and function body).
