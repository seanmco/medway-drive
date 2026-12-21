# St John the Divine, Railway Street, Chatham

- Reference: `docs/gemini/landmarks/st_john_divine.png` (Gemini). The Gemini render shows a tall square
  west tower; the real 1821 Smirke church has only a small square bell turret on the roof near the south
  end, so the model follows the old box builder and the real building (small turret, no tower).
- Walls: grey Kentish rag (`ch_rag`), as in the old builder and the OSM tag `building:material=limestone`,
  with grey stone dressings (`ch_greystone`) and paler pilasters on the frontispiece (`ch_ashlar_lt`). If the
  walls should be yellow stock brick instead, change `WALL` at the top of the script to `"ch_stock_lt"` and
  rebuild.
- Blender script: `tools/blender/lm_st_john_divine.py` (log `tools/blender/st_john_divine.log`)
- Model: `assets/models/st_john_divine.glb`, 4112 triangles, 10 materials
- Preview: `tools/blender/previews/st_john_divine.png`

## Placement

Origin OX, OZ = -520.8, 856.3 (the centre the old box builder `_st_johns` used), ground height Y0 = 9.6
(mapped ground 9.9 m; the walls start 0.3 m lower so they never float). The model is built in the builder's
kit frame (u along (-0.521, 0.853), north pedimented end at -u, Railway Street on the -v side) and turned into
world axes in the script, so no rotation is needed in game.

```gdscript
out.append(func(): return _blender("st_john_divine.glb", "St Johns Church Chatham", -520.8, 9.6, 856.3,
		[-521.6, 878.3, -511.1, 861.2, -509.6, 862.1, -507.2, 858.2, -508.7, 857.2, -502.9, 847.8, -504.7, 846.7, -503.1, 844.0, -518.4, 834.7, -520.0, 837.3, -521.8, 836.2, -540.5, 866.8],
		24.9))
```

- `foot` (game x, z): the model's own outline (body, east porch, north frontispiece). The body lies on the
  mapped OSM footprint "St John's Church" in tile `-1_0` (`_g` 99, `_hw` 123, `_hr` 150) to within about
  1 m along the west and south sides. The north end does not match as closely. OSM maps the north projection
  only across kit v -6.9..1.6, with a curve back to the east wall. The model keeps the old builder's
  symmetric frontispiece (v -8.75..9.25), so its west half stands about 3 m beyond the OSM outline, on the
  mapped grass north of the church. The NE corner differs by about 2 m. The OSM east side is also skewed
  (v -11.0 at the south end to -8.9 near the north end); the model keeps it straight at v -10.8.
- Ground: the LIDAR terrain is not flat. It is about 0.3 m above Y0 at the north front, 0.75-0.95 m at the
  east porch and 1.9-2.2 m along the south end. The body therefore stands on a stone plinth up to 2.4 m
  (game 12.0). The lower windows start at 2.95 m, above the highest ground. The porch door is raised to 1.2 m,
  with two steps up from the pavement. The plinth's lower part and the step bottoms are meant to be buried in
  the rising ground.
- Collision top: 24.9 (roof ridge, = mapped roof height 9.9 + 15.0).
- Heights (game Y): cornice 22.2 (= mapped wall top), ridge and pediment 24.9-25.0, turret cap about 30.5,
  cross top 31.8.
- Body: kit u -16.6..19.2, v -10.8..11.3; frontispiece u -19.7..-16.6, v -8.75..9.25; porch at u -3.2 on
  the east side, out to v -12.6; turret centred at u 16.3.

## SKIP list

First point of the mapped footprint: `Vector2(-518.2, 873.2)`. It is already in `LmChatham.SKIP`
("St John's Church, Railway Street"), so nothing new is needed there.

## Builder lines to remove when wiring the model in

- In `factories("-1_0")`: replace `out.append(func(): return _st_johns())` with the `_blender(...)` line above.
- The whole `static func _st_johns() -> Node3D:` function (and its doc comment) in `scripts/lm_chatham.gd`
  becomes unused and can be deleted.

## Materials used

`ch_rag` (walls), `ch_greystone` (piers, bands, cornice, frontispiece, pediment, porch, turret, window
surrounds), `ch_ashlar_lt` (frontispiece pilasters), `ch_slate` (roof), `ch_conc` (steps), `glass`, and plain
colours `#e4e0d4` (glazing bars), `#3b2a22` (doors), `#2a2826` (belfry openings, cross), `#6b6e72` (lead:
turret cap, louvres, pediment top).
