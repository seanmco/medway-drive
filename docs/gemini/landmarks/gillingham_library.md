# Old Gillingham Library, High Street - Blender model

- Reference: `docs/gemini/landmarks/gillingham_library.png` (Gemini), checked against the old box builder `_library`
  in `scripts/lm_gillingham.gd` (written from photographs: seven bays, centre doorcase) and the mapped outline.
- Script: `tools/blender/lm_gillingham_library.py` (log `tools/blender/gillingham_library.log`)
- Model: `assets/models/gillingham_library.glb` - 6583 triangles, 13 materials
- Preview: `tools/blender/previews/gillingham_library.png`

## What is modelled

Two tall storeys of dark red-brown brick (`ch_brick_old`) on the mapped footprint "Gillingham Library" (tile `0_0`,
`_g` 358, `_hw` 60, `_hr` 110). Rusticated stone plinth (`ch_ashlar_lt`) with joint lines and a moulded cap, stone
string course at first-floor level, stone frieze band, three-step moulded cornice with modillions along the front.
Street front (20 m, facing the High Street): seven bays of white six-over-six sashes in broad stone surrounds with
keystones and sills (slim enough that brick shows between the storeys and under the frieze, as in the reference);
corniced hoods on the ground floor, small brackets under the first-floor sills; long-and-short stone
quoins at both front corners. Centre bay: stone doorcase on two columns with an entablature and a curved
(segmental) pediment with a cartouche, panelled double doors under a glazed fanlight, three stone steps. Parapet:
balustrade between brick piers with stone caps along the front and the first 5.4 m of each return, a solid brick
panel with a stone tablet over the door, urns on the corner piers; plain brick parapet with stone coping elsewhere.
Low hipped slate roof (`ch_slate`) behind the parapet, lead flat round it, two brick chimney stacks on the party
walls. The two long sides stand against Bell House and Davis, Simmonds & Donaghey and are plain brick; the back
walls have plain sashes with stone sills and brick heads.

## Placement

Origin OX, OZ = 890.13, 137.92 (the kit centre of the old builder), Y0 = 35.5 (LIDAR ground along the front is
35.65-35.95; the site rises to about 37.2 at the back, so the walls go 0.8 m below Y0 and the back plinth is partly
buried rather than floating). Axes: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0. The
model is already turned to the building's real orientation, so no rotation is needed.

```gdscript
out.append(func(): return LmChatham._blender("gillingham_library.glb", "Gillingham Library", 890.13, 35.5, 137.92, [906.8, 138.5, 894.7, 122.6, 884.0, 130.7, 883.4, 129.8, 874.4, 136.6, 877.0, 139.8, 875.9, 140.7, 884.5, 151.9, 886.2, 150.6, 888.2, 153.2], 45.2))
```

- `foot` (game x, z, wall collision): the mapped footprint exactly as in the tile.
- Wall collision top: 45.2 (Y0 + 9.7, top of the parapet rail).
- Heights above Y0: plinth 1.3 (cap 1.45), door threshold 0.8 (three 0.18 m steps up from the pavement at Y0 + 0.25, LIDAR 35.73-35.75), string course 4.6, cornice 8.2-8.7, parapet rail
  9.7, pier caps 9.8, urn tops about 10.7, roof ridge 11.3 (= mapped `_hr` 11.0 above ground 35.8), chimneys 11.85.
- The doorcase steps stand 2.0 m out from the front wall; the cornice projects 0.46 m.

## SKIP

First point of the mapped footprint: `Vector2(906.8, 138.5)` - already in `LmGillingham.SKIP` ("Gillingham
Library, High Street"), so nothing new is needed there.

## Wiring it in (scripts/lm_gillingham.gd)

- In `factories()`, case `"0_0"`: replace `out.append(func(): return _library())` with the `_blender(...)` line above.
- The whole `static func _library() -> Node3D:` function and its doc comment become unused and can be deleted.

## Materials used

`ch_brick_old`, `ch_ashlar_lt`, `ch_slate`, `glass`, and plain colours `#eeeeea` (sash frames, fanlight), `#5d6065`
(lead flat), `#5b4027` / `#4a3320` (door and its panels), `#2a2826` (door meeting line), `#a49b88` (plinth joints),
`#bfb49c` (tympanum), `#6a3a2c` (rubbed-brick heads at the back), `#8a5a40` (chimney pots).
