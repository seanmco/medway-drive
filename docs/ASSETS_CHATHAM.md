# Chatham and Gillingham buildings (Blender set `chatham_bits`)

Script: `tools/blender/chatham_bits.py` (run headless through blender-launcher, log in `tools/blender/chatham_bits.log`,
`-- name ...` builds only the named models). Models in `assets/models/<name>.glb`, previews in
`tools/blender/previews/<name>.png` (the fire station also has `old_fire_station_b.png`, seen from the north).

All six are original designs. Material names are game material keys ("ch_*" textures, "#rrggbb" colours,
"tint_door" for the shop fascia and flat door), so `LmChatham._blender()` gives them the game's textures as it does
for The Alexandra.

## Nodes inside the .glb files

Most of each model is one mesh. The sign boards and the parking marker are separate nodes, so the game can find them
with `inst.find_child("sign_tapntin", true, false)` and so on.

- **Sign boards** (`sign_*`) are flat boards centred on their node. The side with the lettering faces the node's
  local +Z in Godot. To label one, add a `Label3D` as a child of that node at local `(0, 0, t / 2 + 0.01)` with no
  rotation, where t is the board thickness: 0.1 m for `sign_tapntin` and `sign_gurkha` (so z = 0.06), 0.08 m for
  `sign_station` and `sign_pub` (z = 0.05), 0.05 m for `sign_pub_hang` (z = 0.035). Use `pixel_size` about 0.01,
  outline on, `double_sided = false`. `sign_pub_hang` hangs in the open, so give it a second Label3D at
  `(0, 0, -0.035)` turned `PI` about Y. Every board is "#1a1a1a" except `sign_station`, which is dark blue
  ("#1f2f7a"), so the station needs white text.
- `headless check`: `tools/test_chatham_bits.gd` reads the six .glb files straight from disk and checks every
  position, facing, material key and level given here against the map tiles and the LIDAR ground.
- **parking_spot** is an empty, so it imports as a `Node3D`. Its global position is the parking place. A car parked
  there faces the node's local -Z.

## 1. old_fire_station: the former Chatham fire station (Tap 'n' Tin, Gurkha Fire)

The building is red brick and two tall storeys high. Three appliance doors in stone arches with fanlights face Railway
Street, with a shaped gable and date panel over the middle bay. The roof over the front range is slate. The rest of
the building has a flat roof behind a parapet, and a hose tower with a slate pyramid roof stands in the south-west
corner, by the New Road Avenue embankment. The Gurkha Fire entrance (door, small canopy and board) is on the north
face, the 16 m face toward St John's, where the ground is level. The long south-west face backs onto the New Road
Avenue embankment (about 21 m in the LIDAR, 8 m above the building's floor), so in the game its lower storey is in
the ground: it has windows only.

- **Footprint:** the mapped outline "Tap 'n' Tin" (amenity=nightclub, OS outline) in tile `-1_0`. First point
  **(-524.8, 886.8)**. Full ring: `-524.8, 886.8, -541.9, 914.0, -544.5, 912.9, -563.3, 900.3, -553.4, 884.8,
  -545.3, 889.5, -538.5, 878.4`.
  - The task gave a position of about (-552, 903) to (-553, 927). The mapped building actually spans x -563 to -525
    and z 878 to 914, and its north face is about 7 m south of the New Road Avenue approach to the bridge. The model
    follows the mapped outline (frame check error 0.000 m).
- **Origin:** game **(-544.0, 896.0)**.
- **Level: place the model at y = 13.2, not at the footprint's `_g` of 11.6.** The game's LIDAR ground
  (`Terrain.height`) along the Railway Street front rises from 12.0 m at the north end to 13.7 m at the south end
  (12.87 at the middle door); the north face is level at 11.6-12.0. At 13.2 the south appliance door is buried by
  0.1 m and the small south side door by about 0.45 m, and every door (appliance doors, side doors, the restaurant door) is modelled down to the ground in front of
  it. The walls run down to -2.0 m (11.2 m), below the lowest corner (11.65).
- **Heights:** `_hw` 6.5 and `_hr` 13.0 in the map data. In the model the front eaves are at 8.4 m, the ridge at
  11.8 m, and the top of the tower roof at 14.9 m (28.1 m in the game). Use 27.0 for the top of the collision walls.
- **Collision bottom:** `_blender()` runs its walls from the model's y up. At the north face the ground is 1.6 m
  below 13.2, which a car could get under, so start the walls at **11.2** (see the wiring section).
- **Size:** 3773 triangles and 13 materials.
- **Sign nodes**, given as game position / the way the lettered side faces:
  - `sign_tapntin`: (-533.26, 19.95, 900.46), facing (0.847, 0.532), which is east-south-east onto Railway Street.
    The board is 5.2 x 1.3 x 0.1 m, over the middle appliance door.
  - `sign_gurkha`: (-531.60, 15.31, 882.52), facing (0.523, -0.853), north-north-east. It is on the north face,
    5.0 x 0.9 x 0.1 m, over the restaurant door.
- **Story parking spot (`parking_spot`):** game **(-530.53, 12.87, 902.17)**, 3.3 m out from the middle appliance door
  on the apron, 4.8 m from the Railway Street centreline (2 lanes), so the car stands just off the northbound lane.
  The node's y is the LIDAR ground there (`Terrain.height(-530.53, 902.17)` = 12.87). The car faces game direction
  (0.532, -0.847), north-north-east up Railway Street with the kerb on its left, which is yaw
  `atan2(-0.532, 0.847)` = **-0.561 rad** (Godot `rotation.y`, where a car's forward is -Z).

## 2. chatham_station: Chatham railway station street building

The building is single storey in yellow stock brick, with a red brick plinth and eaves band and round-headed windows
in red brick arches. It has a hipped slate roof with iron cresting and two chimneys, and a lower hipped wing. The
middle of the forecourt front is fully glazed (doors in a glass screen). Over it is a white canopy on cantilever
brackets with a valance, and the station name board stands on the canopy's front edge.

- **Footprint:** "Chatham Railway Station" (building=train_station, layer 2) in tile `-1_1`. First point
  **(-615.8, 1061.6)**. This point is **already in `LmChatham.SKIP`**. Full ring: `-615.8, 1061.6, -627.1, 1080.6,
  -615.1, 1088.5, -612.3, 1084.0, -600.4, 1065.6, -591.7, 1052.1, -608.3, 1041.8, -612.3, 1048.0, -613.0, 1049.1,
  -608.8, 1051.6, -614.3, 1060.4`.
  - The building is not inside x -600 to -560, z 880 to 930 as the task suggested. That area holds Wickes and the
    New Cut. The station is about 150 m further south, where the tags say it is.
- **Origin:** game **(-611.2, 1065.5)**. This is the same centre as `LmChatham._station()`. The forecourt front faces
  game (-0.859, -0.511).
- **Ground:** `_g` = **16.5 m**, which is the floor of the cutting. The building stands on the deck over the cutting,
  so place it at **y = 21.0**, the forecourt level `_station()` already uses, just under the mapped bridge decks at
  21.1 to 21.5.
- **Deck:** the model carries the 44 x 25 m concrete deck slab (`ch_conc`, local -0.5 to 0) that `_station()` had,
  centred 2.5 m forward of the origin toward the forecourt. Without it the cutting floor (16.7-19.2 m) would show
  under the walls. It is visual only, like the old one.
- **Size:** 3198 triangles and 14 materials. Eaves are at 4.4 m and the ridge at 7.4 m. Use 21.0 + 8.0 for the top
  of the collision walls. The only mapped road inside the outline is a layer -1 service road in the cutting (ground
  + 1.8 m is at most 18.7, under the 21.0 wall bottom), so the walls do not block any road.
- **Sign node `sign_station`:** game (-623.82, 24.72, 1069.69), facing (-0.859, -0.511), toward the forecourt. The
  board is 7.0 x 0.7 m and dark blue.
- **Integration:** this model replaces `LmChatham._station()`, the box-built station in the `"-1_1"` branch. Use it
  instead of that call, not as well as it. `_station()` had no collision; `_blender()` adds walls round the outline
  from 21.0 to 29.0, which `tools/test_chatham_bits.gd` checks against the mapped roads (none crosses at deck level).
  Check the taxi loop by driving it once in the game.

## 3. Repeatable back-street types

Each of these has its origin at the middle of the street front, at pavement level. The front faces local -y in
Blender, which is +Z in Godot, so turn each instance to face its street. The walls run down to -0.5 m.

| Model | Size (W x D, height) | Triangles | Notes |
| --- | --- | --- | --- |
| `corner_pub` | 10 x 11 m, 10.4 m to the cornice, 14.2 m to the chimney tops | 2388 | Three storeys. Green glazed tiles on the ground floor with big windows, black fascia, red brick and stone above, hipped slate roof. The 1.5 m corner splay is at local +x (Godot +X, +Z corner) with the door and a hanging board. The local -x side is a party wall. Nodes: `sign_pub`, the front fascia (8.1 x 0.62 m, Godot local (-0.75, 3.38, 0.30), facing +Z), and `sign_pub_hang`, the hanging board (0.9 x 1.2 m, Godot local (4.89, 4.25, -0.11), lettered side facing local (0.707, -0.707), so label both sides). |
| `shop_house` | 6 x 10 m, eaves 6.4, ridge 8.8 | 548 | Two storeys in yellow stock: a shopfront with a recessed door, and a side door to the flat over it. Repeat it every 6 m along a street (x -3 to +3). The fascia and the flat door are `tint_door`, so each instance is coloured differently. It has no separate sign node, so it can go in a MultiMesh. |
| `engine_shed` | 15 x 36 m, eaves 6.5, ridge 10.1 | 2236 | A two-road brick engine shed. The gable end faces the street, with two arched track openings (dark inside), a roundel, brick pilaster bays and round-headed windows along the sides, and a smoke vent along the ridge. The front is at y = 0 and the shed runs 36 m back. |
| `brick_warehouse` | 20 x 14 m, eaves 11.0, ridge 13.6 | 2296 | Three storeys in dark red brick, with a cart door and a stack of timber loading doors with landing plates up the middle. A gabled hoist housing with a beam and hook stands above them, with round-headed windows in brick arches on each side and windows in the gable ends. A candidate for the Medway City Estate warehouse (mission 4). |

## Wiring into scripts/lm_chatham.gd (integration agent)

The function that lists a tile's models is `LmChatham.factories(key)` (there is no `build`).

1. Add `Vector2(-524.8, 886.8),   # Old fire station (Tap 'n' Tin), Blender model` to `SKIP`. The station point
   (-615.8, 1061.6) is already there.
2. Give `_blender()` an optional bottom for its collision walls (default: the model's y, so The Alexandra is
   unchanged). Change its signature and the two bottom corners:

   ```gdscript
   static func _blender(file: String, nm: String, x: float, y: float, z: float, foot: Array, top: float, y_lo := NAN) -> Node3D:
   	...
   	var yb := y if is_nan(y_lo) else y_lo      # before the `for i in n:` loop
   	...
   		var a0 := Vector3(a.x, yb, a.y)
   		var b0 := Vector3(b.x, yb, b.y)
   ```

3. Add a sign-lettering helper next to `_blender()`:

   ```gdscript
   ## Lettering on a Blender sign board (a `sign_*` node): Label3D on the node's +Z face, `z` = half the board
   ## thickness + 0.01; `back` adds the same text on the -Z face (hanging signs).
   static func _sign_text(root: Node, node_name: String, text: String, z: float, font := 64, col := Color("#f2efe6"), back := false) -> void:
   	var s := root.find_child(node_name, true, false) as Node3D
   	if s == null:
   		return
   	for side in ([1.0, -1.0] if back else [1.0]):
   		var l := Label3D.new()
   		l.text = text
   		l.font_size = font
   		l.pixel_size = 0.01
   		l.outline_size = 6
   		l.modulate = col
   		l.double_sided = false
   		l.visibility_range_end = 350.0
   		l.position = Vector3(0, 0, z * side)
   		if side < 0.0:
   			l.rotation.y = PI
   		s.add_child(l)
   ```

4. Add the fire station as its own function and list it in the `"-1_0"` branch of `factories`:

   ```gdscript
   			out.append(func(): return _old_fire_station())
   ```

   ```gdscript
   ## The old Chatham fire station on Railway Street (Blender model, docs/ASSETS_CHATHAM.md). Stands at 13.2 (the
   ## LIDAR ground at the middle door is 12.87); collision from 11.2, below the north face's ground.
   static func _old_fire_station() -> Node3D:
   	var n := _blender("old_fire_station.glb", "Old Fire Station", -544.0, 13.2, 896.0,
   		[-524.8, 886.8, -541.9, 914.0, -544.5, 912.9, -563.3, 900.3, -553.4, 884.8, -545.3, 889.5, -538.5, 878.4], 27.0, 11.2)
   	_sign_text(n, "sign_tapntin", "TAP 'N' TIN", 0.06, 72)
   	_sign_text(n, "sign_gurkha", "GURKHA FIRE", 0.06, 56)
   	return n
   ```

5. In the `"-1_1"` branch, replace `out.append(func(): return _station())` with
   `out.append(func(): return _chatham_station())`, and add:

   ```gdscript
   ## Chatham station street building on its deck over the cutting (Blender model with the deck slab).
   static func _chatham_station() -> Node3D:
   	var n := _blender("chatham_station.glb", "Chatham Station", -611.2, 21.0, 1065.5,
   		[-615.8, 1061.6, -627.1, 1080.6, -615.1, 1088.5, -612.3, 1084.0, -600.4, 1065.6, -591.7, 1052.1, -608.3, 1041.8, -612.3, 1048.0, -613.0, 1049.1, -608.8, 1051.6, -614.3, 1060.4], 29.0)
   	_sign_text(n, "sign_station", "CHATHAM", 0.05, 56, Color.WHITE)
   	return n
   ```

   `_station()` can then be deleted (nothing else calls it).
6. The story parking spot: read it from the `parking_spot` node's `global_transform` once the tile is in the tree,
   or hard-code `Vector3(-530.53, 12.87, 902.17)`, yaw `-0.561` (same as `Terrain.height` there).
7. The four repeatable types are not placed anywhere yet. Matching them to footprints (pub on corners, shop-house rows
   on the Gillingham and Chatham back streets, sheds and warehouses on industrial footprints) is the 1.9.0 house-types
   work. A pub placed with `_blender()` gets its boards lettered with `_sign_text(n, "sign_pub", name, 0.05)` and
   `_sign_text(n, "sign_pub_hang", name, 0.035, 32, Color("#f2efe6"), true)`; note `_blender()` does not rotate, so
   these four need their own placement code that sets the instance's yaw.
