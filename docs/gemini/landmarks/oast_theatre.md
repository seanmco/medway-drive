# Oast Theatre (Oasthouse Theatre), Stratford Lane, Rainham - Blender model

- Reference: `docs/gemini/landmarks/oast_theatre.png` (Gemini). Its single **round** kiln with a conical roof and
  the weatherboarded upper storey are not followed: the mapped outline (tile t_5_3, "Oasthouse Theatre") has two
  7 m **square** kilns on the back of the stowage, and the old box builder (brick stowage, slate hipped roof, two
  square kilns under steep tiled pyramids with white cowls) agrees. The Gemini level of detail is kept (white
  framed casements with brick heads, plinth, floor band, fascias, cowls with fan boards, entrance canopy).
- Script: `tools/blender/lm_oast_theatre.py` (log `tools/blender/oast_theatre.log`)
- Model: `assets/models/oast_theatre.glb` - 4864 triangles, 13 materials
- Preview: `tools/blender/previews/oast_theatre.png` (from the lane, south-west). Set env `OT_CAM="0.5,1.0,0.5"`
  (a local direction: x along the lane southwards, y away from the lane) to render the kiln side.

## What is modelled

Stowage 35.4 x 11.6 m, two storeys, `ch_brick_old` walls to eaves 6.4 m with a projecting plinth, a red brick
(`ch_brick_red`) floor band, white eaves fascia and a hipped `ch_slate` roof (ridge 8.8 m) with dark ridge and hip
cappings. Lane front: seven bays of white casements with red brick heads and white sills, glazed double entrance
doors in the middle bay under a flat white canopy with a dark name fascia; windows on both ends and between the
kilns, back door. South block 6.1 x 11.6 m, eaves 4.6, hipped slate roof (ridge 6.6), fire exit and windows.
Two square kilns (7.3 x 6.8 and 7.1 x 7.1 m) to eaves 7.2 with corbelled red brick eaves and white fascia,
steep `ch_tile` pyramids (about 65 degrees) cut off at 14.0 m with hip cappings, each carrying a white cowl
(drum, conical cap, dark open mouth with cheeks, fan board on a stay, finial rod) to about 17.9 m; small kiln
lights. Walls go 1.2 m below Y0 for sloping ground.

Ground: the game terrain (data/terrain, sampled in the script with the same bilinear lookup as
scripts/terrain.gd) climbs about 1.5 m across the footprint: Y0 + 0.07 at the kiln backs, + 0.43 at the north end
of the lane front, + 0.93 at the entrance, + 1.54 at the south end of the lane front, + 1.33 outside the south
block's fire exit. So the stowage and south block sit on a floor F = Y0 + 0.93 (the entrance ground): plinth to
F + 0.45, ground-floor sills F + 0.95, floor band F + 2.7, upper sills F + 3.2, entrance door and canopy on F. The
back door and the fire exit stand on the ground outside them (Y0 + 0.54 and + 1.33). The preview's grey ground is
flat at the walls' foot (Y0 - 1.2), so the plinth looks taller there than it will in the game, where between 0
and about 1 m of it shows depending on the slope.
Materials: `ch_brick_old`, `ch_brick_red`, `ch_slate`, `ch_tile`, `glass`, `#e8e6df` / `#eeeeea` (white
joinery), `#24303c` (doors), `#1a1a1a` (cowl mouths), `#1f2a44` (name fascia), `#3a3a3a` (downpipes),
`#3c3f44` (ridges), `#2b2b2b` (finials).

## Placement

Origin = the old builder's kit origin OX, OZ = 5656.9, 3075.5 (the north-west corner of the mapped outline, its
last point); ground Y0 = 37.7 (tile `_g` 377, as the old builder). The model is turned onto the lane's bearing in
the mesh itself (local u along the lane = game (-0.372, 0.928), local e away from it = game (0.928, 0.372)), so no
node rotation.

```gdscript
return LmChatham._blender("oast_theatre.glb", "Oast House Theatre Rainham", 5656.9, 37.7, 3075.5,
	[5645.2, 3109.0, 5648.6, 3110.3, 5647.8, 3112.5, 5658.6, 3116.8, 5660.8, 3111.1, 5664.0, 3112.4, 5666.6, 3105.8, 5660.0, 3103.2, 5666.4, 3087.2, 5672.7, 3089.7, 5675.5, 3082.9, 5658.4, 3076.1], 46.5)
```

- foot (game x, z): the mapped outline (tile t_5_3, `_g` 377, `_hw` 64, `_hr` 85), except that the lane-side wall
  is set 1.6 m in from the mapped line, as the old builder did: the Stratford Lane centreline (t_5_3, residential,
  6.5 m wide plus pavements) runs about 2.25 m outside the mapped west wall, so its carriageway edge is about
  1.0 m inside that line and a wall on the mapped line would stand in the road (the inset wall clears the
  carriageway by about 0.6 m; the 1.3 m entrance canopy reaches over its edge at about 2.4 m above it; it has no collision). That moves
  the first and last points (mapped 5643.7, 3108.4 and 5656.9, 3075.5) to 5645.2, 3109.0 and 5658.4, 3076.1.
  Every other point is the mapped one (to 0.1 m).
- top: 46.5 absolute = Y0 + 8.8 (stowage ridge; `_hr` says 8.5). Kiln roofs reach Y0 + 14.0, cowl tops about
  Y0 + 17.9.

## SKIP

First point of the mapped footprint: `Vector2(5643.7, 3108.4)`. It is **already** in `LmRainham.SKIP` (line 20,
"Oasthouse Theatre, Stratford Lane"), so nothing to add.

## Builder lines to replace (scripts/lm_rainham.gd, `_oast_theatre()`)

- Replace the whole body, lines 508-537 (from `var k := _kit(Vector2(5656.9, 3075.5), Vector2(-0.372, 0.928), 37.7)`
  through `return _done(k, "Oast House Theatre Rainham")`), with the single `return LmChatham._blender(...)` line
  above. The doc comment on lines 504-506 can stay. The `"5_3"` entry in `factories()` (line 38) stays as it is.
