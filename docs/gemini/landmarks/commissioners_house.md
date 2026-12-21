# Commissioner's House (Historic Dockyard, Chatham) - Blender model

- Reference: `docs/gemini/landmarks/commissioners_house.png` (Gemini), checked against what is known of the real 1704 house.
- Script: `tools/blender/lm_commissioners_house.py` (log `tools/blender/commissioners_house.log`)
- Model: `assets/models/commissioners_house.glb` - 2922 triangles, 10 materials
- Preview: `tools/blender/previews/commissioners_house.png`

## What is modelled

Three storeys of red brick (`ch_brick_red`) on a stone plinth (`ch_ashlar_lt`) with basement lights; seven bays of
six-over-six white sashes with stone sills and rubbed-brick flat arches on both long fronts, two a floor on each end;
white stone bands at the first and second floors; darker brick corner pilasters (`ch_brick_old`); white cornice;
hipped slate roof (`ch_slate`, about 33 degrees) rising to a lead flat at the mapped roof height; five pedimented
dormers on each long slope; four tall end stacks with corbelled caps and pots; white porch on two columns with a lead
flat, panelled door with fanlight and stone steps on the entrance (west, river) front.

## Placement

Origin and ground (Y0 = mapped ground 5.5 m less 0.4 m so the plinth never floats, same as the box builder):

```gdscript
LmChatham._blender("commissioners_house.glb", "Commissioner's House", -231.25, 5.1, -396.2,
	[-231.8, -408.8, -220.4, -402.8, -230.7, -383.6, -242.1, -389.6], 19.7)
```

- OX, OZ = -231.25, -396.2 ; Y0 = 5.1
- foot (game x, z, wall collision) = `[-231.8, -408.8, -220.4, -402.8, -230.7, -383.6, -242.1, -389.6]`
- roof top (lead flat) = 14.6 m above Y0 = 19.7 absolute (mapped _hr 14.2 m above 5.5 m ground); eaves 11.7 above Y0;
  chimney pots reach 18.3 above Y0 (23.4 absolute); the porch and steps stand up to 3.0 m out from the west wall.

## SKIP

First point of the mapped footprint: `Vector2(-231.8, -408.8)` - already in `LmMaritime.SKIP` (keep it).

## Wiring it in (scripts/lm_maritime.gd)

- In `factories()`, case `"-1_-1"`: replace `out.append(func(): return _commissioners_house())` with
  `out.append(func(): return LmChatham._blender("commissioners_house.glb", "Commissioner's House", -231.25, 5.1, -396.2, [-231.8, -408.8, -220.4, -402.8, -230.7, -383.6, -242.1, -389.6], 19.7))`
- Remove the box builder `static func _commissioners_house()` (lines 407-454: doc comment and function body).
