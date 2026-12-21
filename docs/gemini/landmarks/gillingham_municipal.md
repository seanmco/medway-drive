# Former Gillingham Municipal Buildings (Charing House), Canterbury Street - Blender model

- Reference: `docs/gemini/landmarks/gillingham_municipal.png` (Gemini), checked against the layout of the old box
  builder `_municipal` in `scripts/lm_gillingham.gd` (written from photographs) and the mapped outline.
- Script: `tools/blender/lm_gillingham_municipal.py` (log `tools/blender/gillingham_municipal.log`)
- Model: `assets/models/gillingham_municipal.glb` - 5504 triangles, 11 materials
- Preview: `tools/blender/previews/gillingham_municipal.png`

## What is modelled

1937 neo-Georgian civic block on the mapped footprint "Charing House Care Home" (tile `1_1`, `_g` 759, `_hw` 77,
`_hr` 114): red-brown brick (`ch_brick_old`) on a Portland stone plinth (`ch_ashlar_lt`), stone string course,
two-part stone eaves cornice, brick parapet with stone coping; two storeys of white six-over-six sashes with stone sills
in 3.4 m bays on every front (8 bays each wing on the north front, 9 on each end, 5 + 2 on each half of the south
front, 3 on the south centre projection). Hipped slate roofs (`ch_slate`, 31 degrees) as four double-pitched ranges
round a lead-floored inner court, ridge at the mapped roof height; a low hip over the south centre projection; small
roof vents. North (main) front: a taller three-storey five-bay centre block on the mapped 0.7 m projection with stone
quoins, its own cornice and parapet, a hipped/pyramid slate roof and a white clock cupola (four clock faces, open
octagonal lantern, green copper dome, finial); a stone porch on four columns carrying an iron-railed balcony, stone
platform and steps, tall balcony window with stone surround. Stone doorcases with hoods and steps in the second bay
from each end of the north wings; a doorcase with a small railed balcony at the middle of the west end (Canterbury
Street). Downpipes on the north front and the ends.

## Placement

Origin OX, OZ = 1587.99, 1609.88 (the kit centre of the old builder), Y0 = 75.6 (mapped ground 75.9 less 0.3; the
site rises from about 75.7 on the north to 76.4 on the south, so the walls go 0.6 m below Y0 and never float).
Axes: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0. The model is already turned to the
building's real orientation (-4.18 degrees in Blender), so no rotation is needed.

```gdscript
out.append(func(): return LmChatham._blender("gillingham_municipal.glb", "Former Municipal Buildings", 1587.99, 75.6, 1609.88, [1555.6, 1590.4, 1583.4, 1592.4, 1583.4, 1591.5, 1595.0, 1592.3, 1594.9, 1592.9, 1622.9, 1594.9, 1620.5, 1627.8, 1611.8, 1627.2, 1611.9, 1626.5, 1592.6, 1625.1, 1592.4, 1628.3, 1580.9, 1627.4, 1581.1, 1624.3, 1561.5, 1622.9, 1561.5, 1623.3, 1553.3, 1622.7], 84.62))
```

- `foot` (game x, z, wall collision): the mapped footprint exactly as in the tile.
- Wall collision top: 84.62 (Y0 + 9.02, top of the wing parapet coping).
- Heights above Y0: plinth 1.1, string course 4.35, eaves cornice 7.8-8.2, wing parapet 9.02, wing roof ridge 11.7
  (= mapped `_hr` 11.4 above ground); centre block cornice 10.9, parapet 12.12, roof ridge about 15.3, cupola clock
  stage 13.9-16.8, copper dome top 20.4, finial tip 21.55 (game Y about 97.15).
- The porch and steps stand up to 3.3 m out from the north centre wall; the doorcase steps 1.05 m out.

## SKIP

First point of the mapped footprint: `Vector2(1555.6, 1590.4)` - already in `LmGillingham.SKIP` ("former Municipal
Buildings, Canterbury Street"), so nothing new is needed there.

## Wiring it in (scripts/lm_gillingham.gd)

- In `factories()`, case `"1_1"`: replace `out.append(func(): return _municipal())` with the `_blender(...)` line above.
- The whole `static func _municipal() -> Node3D:` function and its doc comment become unused and can be deleted.
- The `CHARING` constant is the same outline and is not used by anything else (only kept for reference).

## Materials used

`ch_brick_old`, `ch_ashlar_lt`, `ch_slate`, `glass`, and plain colours `#eeeeea` (sash frames), `#5d6065` (lead
flats, vents), `#3b2a22` (doors), `#2a2826` (railings, downpipes, clock hands, lantern core), `#e9e7df` (cupola),
`#f4f2ea` (clock dials), `#6fa08f` (copper dome).
