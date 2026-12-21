# Clocktower Building (Historic Dockyard, Chatham, 1723) - Blender model

- Reference: `docs/gemini/landmarks/dockyard_clocktower.png` (Gemini), corrected against photos of the real building
  (Geograph 8037607 and 2516039) and the Grade II* listing (Historic England 1268241).
- Script: `tools/blender/lm_dockyard_clocktower.py` (log `tools/blender/dockyard_clocktower.log`; set env `CT_CAM="x,y,z"` to render another view)
- Model: `assets/models/dockyard_clocktower.glb` - 5104 triangles, 14 materials
- Preview: `tools/blender/previews/dockyard_clocktower.png` (from the north-west, river front)

## What is modelled

Long narrow three-storey brick storehouse, 56.3 x 9.8 m on the mapped outline. The listing: begun 1723 as a store,
mould loft and saw pits; upper storeys rebuilt and encased in brick in 1802 (when the clock tower was added);
ground floor, first open to the saw pits, bricked in about 1830. As it stands today:

- Plain red-brown brick (`ch_brick_old`) on the two upper storeys, darker greyer brick (`ch_brick_brown`) on the
  ground storey; no stone bands, no plinth, no chimneys.
- A 16-window range of six-over-six white sashes on every floor of the long fronts (ground-floor ones a little
  smaller), three a floor on the ends, with stone sills and segmental brick heads. Teal doors with fanlights and
  stone steps in place of three ground-floor windows (two on the west front, one on the east) and one at the south
  end; door positions are illustrative.
- Plain pale eaves board and a hipped slate roof (`ch_slate`, about 22 degrees) with lead hip and ridge rolls.
- The 1802 clock tower on the middle of the ridge, all white: lead flashing, a low base stage with mullion windows,
  a sloped copper-coloured weathering, a square clock stage with corner pilasters and a black dial with gilt ring,
  hour marks and hands on each face, a cornice, then four curved brackets carrying a small swept lead cap with
  the bell hanging beneath it, a gilt ball, compass arms and gilt arrow vane.

## Placement

Origin and ground (Y0 = mapped ground 4.6 m less 0.4 m so the walls never float, same as the other dockyard models):

```gdscript
LmChatham._blender("dockyard_clocktower.glb", "Clocktower Building", -170.95, 4.2, -515.45,
	[-159.7, -541.7, -151.5, -536.4, -182.2, -489.2, -190.4, -494.5], 15.8)
```

- OX, OZ = -170.95, -515.45 (centre of the mapped outline); Y0 = 4.2
- foot (game x, z, wall collision) = `[-159.7, -541.7, -151.5, -536.4, -182.2, -489.2, -190.4, -494.5]`
- roof top (ridge) = 11.6 m above Y0 = 15.8 absolute (mapped _hr 11.2 m above 4.6 m ground); eaves 9.4 above Y0
  (mapped _hw 9.0 m); the tower vane reaches 20.76 above Y0 (24.96 absolute), the clock dials are centred 14.5
  above Y0; door steps stand 0.4 m out from the walls.

## SKIP

First point of the mapped footprint: `Vector2(-159.7, -541.7)` - NOT yet in `LmMaritime.SKIP` (the old builder laid
its facing over the generic block). Add it:

```gdscript
	Vector2(-159.7, -541.7),   # Clocktower Building
```

## Wiring it in (scripts/lm_maritime.gd)

- In `factories()`, case `"-1_-1"`: replace `out.append(func(): return _clocktower())` (line 37) with
  `out.append(func(): return LmChatham._blender("dockyard_clocktower.glb", "Clocktower Building", -170.95, 4.2, -515.45, [-159.7, -541.7, -151.5, -536.4, -182.2, -489.2, -190.4, -494.5], 15.8))`
- Remove the box builder `static func _clocktower()` (lines 501-537: doc comment and function body).
- Add the SKIP entry above.
