# Corn Exchange (1706), High Street, Rochester: Blender model

- Reference image: `docs/gemini/landmarks/corn_exchange.png` (Gemini). Used for the level of detail and look only. The Gemini side wing and right-hand neighbour are not part of this model.
- Layout follows the old box builder `LmRochester._corn_exchange()`: 12.5 m frontage, ground 6.0, cornice 9.4. It is laid across two mapped OSM outlines in tile `-2_-1`:
  - "Olé Rochester" (`_g` 60, `_hw` 42, `_hr` 93)
  - its narrow unnamed neighbour (`_g` 61, `_hw` 36, `_hr` 78)
- Script: `tools/blender/lm_corn_exchange.py` (log `tools/blender/corn_exchange.log`). Set env `CX_CAM="a,d,z"` to render the preview from another direction (a along the front, d into the building).
- Model: `assets/models/corn_exchange.glb` (4418 triangles, 13 materials)
- Preview: `tools/blender/previews/corn_exchange.png`

## What is modelled

- **Front, 12.5 m wide, facing the High Street to the west-south-west (game -x, +z):**
  - Red brick with white rusticated quoins (with short returns), a stone plinth and a stone band between the floors.
  - Central round-arched doorway:
    - white panelled double doors under a radial fanlight
    - stone arch with a keystone, between Doric pilasters
    - entablature, swan-necked pediment, and a medallion/tablet with a leaf above it
  - A round-headed window either side on the ground floor, and four tall 6-over-6 sashes with keystones on the first floor.
  - White modillion cornice.
  - Full-width pediment with a brick tympanum, raking cornices and a glazed oculus.
- **Clock:** the round white clock on its scrolled iron bracket, about 2.1 m out over the pavement and centred above the door, at dial centre 8.8 m.
  - Two dials face up and down the street, with black rims, hour marks and hands.
  - Gilded crest and finials.
- **Roof and cupola:**
  - Slate roof behind the pediment.
  - Cupola on the ridge: lead-clad base, white open lantern with a bell, lead dome, gilded ball and a weather vane.
- **Hall behind:** brick, 7.0 m walls, on the rest of the mapped outline.
  - Slate gable roof (ridge 9.3 = tile `_hr` 93) with a brick back gable and three windows.
  - Flat lead roof over the irregular back part.

## Placement

- Origin OX, OZ = -1820.0, -10.0; ground Y0 = 6.0. Walls go 0.6 m below Y0.
- The front runs from (-1836.9, -8.7) to (-1829.6, 1.5). Along the front is (0.582, 0.813) in game x, z; into the building is (0.813, -0.582). The rotation is built into the mesh, so the node needs no rotation.
- Heights above Y0:
  - cornice 9.4 to 9.85
  - pediment apex 12.45
  - hall eaves 7.0, hall ridge 9.3
  - cupola dome top about 15.7, vane about 16.9
- Materials: ch_brick_red (front), ch_brick_old (hall), ch_ashlar_lt, ch_slate, glass, #ecebe4, #e4e0d4, #f4f1e6, #4a4f55, #c9a227, #1b1b1d, #2b2622, #7a6440.

```gdscript
LmChatham._blender("corn_exchange.glb", "Corn Exchange", -1820.0, 6.0, -10.0,
	[-1836.9, -8.7, -1829.6, 1.5, -1817.4, -5.7, -1805.5, -11.9, -1802.2, -13.8, -1806.0, -20.4,
	 -1808.5, -19.3, -1810.5, -22.2, -1816.2, -18.5, -1817.4, -20.6],
	15.85)
```

- foot (game x, z): the union of the two mapped outlines.
  - Where the two outlines meet the street they jog by up to 1 m, at (-1834.4, -3.4) and (-1832.8, -4.4). That jog is straightened to the facade line from (-1836.9, -8.7) to (-1829.6, 1.5).
  - The two front corners are the old builder's `_front` points.
- top (absolute, for the collision walls): 15.85. That is Y0 + 9.85, the front cornice; the hall walls are lower, at 13.0 absolute.

## SKIP

Add both mapped footprints to `LmRochester.SKIP` in `scripts/lm_rochester.gd`, using the first point of each:

```gdscript
	Vector2(-1832.8, -4.4),     # Corn Exchange (Olé Rochester outline)
	Vector2(-1817.4, -20.6),    # Corn Exchange (narrow neighbour outline)
```

## Builder lines to replace

In `scripts/lm_rochester.gd`:

- In `factories`, case `"-2_-1"`, line 45: replace `out.append(func(): return _corn_exchange())` with `out.append(func(): return LmChatham._blender(...))`, using the call above.
- Delete `_corn_exchange()` with its doc comment and the two blank lines after it (lines 1145-1229), so that the `_guildhall_front` doc comment (lines 1142-1144, keep them) sits directly on `static func _guildhall_front()`. Deleting only 1145-1227 would leave that comment cut off from its function by two blank lines.
- Side effect: SKIP also drops the generic buildings' shop and name signs (the "Olé Rochester" sign).
