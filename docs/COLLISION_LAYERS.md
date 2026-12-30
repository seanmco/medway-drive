# Collision layers

Fixed in 1.5.0 (roadmap: "the collision layers are fixed once and written down") so that people, ragdolls,
climbing, boats, sight lines, shots and mission triggers never hit the wrong shapes. The constants are in
`scripts/layers.gd`; use them through `const Layers = preload("res://scripts/layers.gd")` and never write a bare
number for a layer or mask again.

## The table

Layer numbers are 1-based, as the Godot inspector shows them; the value is the bit to assign.

| # | Name | Value | What is on it | Who looks for it |
|---|---|---|---|---|
| 1 | `WORLD` | 1 | Roads and bridge decks, kerbs, buildings and roofs, walls, parked cars, landmarks: all static solid | Cars, people, ragdolls, sight and shot rays, climb and ground probes |
| 2 | `TERRAIN` | 2 | The ground mesh of each tile | Cars (except where the road runs below the ground mesh), people, ragdolls, rays |
| 3 | `CARS` | 4 | The player's car and traffic | The player's car, people, ragdolls, shot rays, triggers |
| 4 | `PEOPLE` | 8 | On-foot player, pedestrians, mission characters (capsules) | People, triggers |
| 5 | `RAGDOLLS` | 16 | Ragdoll bones (at most 8 ragdolls, pooled) | Nothing: ragdolls look for the world and cars, nothing looks for them |
| 6 | `CLIMBABLE` | 32 | Ledge and climb-edge helper shapes | Climb probes only |
| 7 | `WATER` | 64 | River and sea surface volumes | Boats, drowning and respawn checks |
| 8 | `SIGHTLINES` | 128 | Sight-only blockers: hedges, fences, fog banks | Sight-cone rays only |
| 9 | `SHOTS` | 256 | Hit boxes for shots and melee hits | Shot and melee rays only |
| 10 | `TRIGGERS` | 512 | `Area3D` mission triggers, checkpoints, prompts | Nothing; triggers monitor people and cars |
| 11 | `PAVING` | 1024 | The drawn tops of pavements and footways near the on-foot player (`scripts/paving.gd`) | The on-foot player's ground rays only |

## Masks

| Constant | Value | Used by |
|---|---|---|
| `SOLID` | `WORLD \| TERRAIN` = 3 | Shorthand for everything solid |
| `CAR_MASK` | `WORLD \| TERRAIN \| CARS` = 7 | The player's car on open ground |
| `CAR_MASK_BELOW` | `WORLD \| CARS` = 5 | The player's car where the road is below the ground mesh (cuttings, under bridges) |
| `TRAFFIC_MASK` | 0 | Traffic cars (kinematic, detect nothing; others look for `CARS`, see step B below) |
| `STATIC_MASK` | 0 | Static bodies (they never move, so their mask never matters) |
| `PERSON_MASK` | `WORLD \| TERRAIN \| CARS \| PEOPLE` | On-foot player and pedestrians |
| `RAGDOLL_MASK` | `WORLD \| TERRAIN \| CARS` | Ragdoll bones: no ragdoll-ragdoll or ragdoll-person contacts (cheap) |
| `SIGHT_MASK` | `WORLD \| TERRAIN \| SIGHTLINES` | Sight cones: cars and people do not block sight |
| `SHOT_MASK` | `WORLD \| TERRAIN \| CARS \| SHOTS` | Shots and melee hits |
| `TRIGGER_MASK` | `PEOPLE \| CARS` | Mission trigger areas |
| `CLIMB_MASK` | `WORLD \| CLIMBABLE` | Climb probes |
| `GROUND_MASK` | `WORLD \| TERRAIN` | Placing markers, spawns, get-up points |

Rule from Godot: two bodies touch when either one's mask contains the other's layer. So a body that moves only
needs its own mask set; static bodies keep mask 0.

## What the game used before 1.5.0, and how it maps

Read from the code on 20 Dec 2026. Every existing use fits the table with no change in behaviour.

| Where | Today | Meaning | Becomes |
|---|---|---|---|
| `scripts/main.gd` `_prebuild`, ground pieces (`cols.append([2, 0, piece])`) | layer 2, mask 0 | Tile ground | `[Layers.TERRAIN, Layers.STATIC_MASK, piece]` |
| `scripts/main.gd` `_prebuild`, walls and roofs (`cols.append([1, 1, piece])`) | layer 1, mask 1 | Buildings | `[Layers.WORLD, Layers.STATIC_MASK, piece]` |
| `scripts/main.gd` `_prebuild`, `res.col` (roads, decks, kerbs) | layer 1, mask 1 | Road works | `[Layers.WORLD, Layers.STATIC_MASK, piece]` |
| `scripts/main.gd` `_prebuild`, `res.parkcol` | layer 1, mask 1 | Parked cars | `[Layers.WORLD, Layers.STATIC_MASK, piece]` |
| `scripts/main.gd` `_pump_collision` (`body.collision_layer = c[1]`, `collision_mask = c[2]`) | from the list | | unchanged (takes the values above) |
| `scripts/main.gd` parked-car `StaticBody3D` "Parked" (default) | layer 1, mask 1 | Parked cars | add `body.collision_layer = Layers.WORLD` (same value, now explicit) |
| `scripts/landmarks.gd` `finish()` and the statue body; `scripts/lm_chatham.gd` body (defaults) | layer 1, mask 1 | Landmarks | add `collision_layer = Layers.WORLD` (same value) |
| `scripts/main.gd` `car.collision_mask = 3` | mask 3 | Car sees world and ground | `Layers.CAR_MASK` (adds CARS, see below) |
| `scripts/main.gd` `car.collision_mask = 1 if inside else 3` | mask 1 / 3 | Below the ground mesh, ignore it | `Layers.CAR_MASK_BELOW if inside else Layers.CAR_MASK` |
| `scripts/car.gd` player car layer (default) | layer 1 | | `collision_layer = Layers.CARS` |
| `scripts/traffic_car.gd` `_init` (lines 82-83) `collision_layer = 1`, `collision_mask = 0` | layer 1, mask 0 | Traffic on the world layer | `Layers.CARS`, `Layers.TRAFFIC_MASK` |
| `scripts/traffic_car.gd` `reuse()` (line 144) `collision_layer = 1` | layer 1 | A pooled car back in the world | `Layers.CARS` (must change together with line 82, or reused cars drop back to WORLD) |
| `scripts/traffic_car.gd` `park_in_pool()` (line 151) `collision_layer = 0` | none | In the pool | unchanged (0 = touches nothing) |
| `scripts/main.gd` debug query `q.collision_mask = 0xFFFF` | all | Debug only | unchanged (or `0x3FF`) |

The car move (player and traffic from layer 1 to `CARS`) keeps behaviour: the player's car mask gains `CARS`, so it
still hits traffic; traffic has mask 0 and static bodies do not move, so nothing else ever looked for layer 1 to
find a car. `tools/phone_director_test.gd` checks this pair by pair (`layers_same_behaviour_as_before`).
The player's wheel rays (VehicleBody3D) use the car body's own mask, so they keep seeing WORLD, TERRAIN (not below
ground) and traffic exactly as before. No Area3D, RayCast3D or ray query in the game today relies on a car being
on layer 1 (checked 20 Dec 2026); anything new that must find the player's car looks for `CARS`.
The change can be made in two steps: first the pure renames (same numbers), then the car move, each followed by
the drive test.

### Step B status (20 Dec 2026)

- Done: traffic is on `CARS` with `TRAFFIC_MASK` (`traffic_car.gd` `_init` and `reuse()`; `park_in_pool()` keeps 0).
  The player's car mask is `CAR_MASK` / `CAR_MASK_BELOW` in `main.gd`, so it still hits traffic.
- Left for `main.gd`: one line after `car.collision_mask = Layers.CAR_MASK` in the setup:
  `car.collision_layer = Layers.CARS`. Until then the player's car stays on `WORLD`; `police.gd` excludes it from
  sight rays by RID, so nothing breaks either way.
- Why traffic keeps mask 0: traffic cars are `AnimatableBody3D` moved by transform, so they get no contact
  response whatever their mask, and two kinematic bodies never push each other. A pair exists when either mask
  sees the other's layer, so the player's car, people and ragdolls (all looking for `CARS`) still collide with
  traffic. Traffic-to-traffic spacing is the traffic queueing in `traffic.gd`.
- Sight: `SIGHT_MASK` has no `CARS`, so other traffic (and the units themselves) never blocks a police sight ray.
- Police chase driving: each chasing unit casts two look-ahead rays with `WORLD | CARS`
  (`TrafficCar.avoid_mask`, set by `police.gd`), ignoring near-flat hits (road decks, slopes), and steers away
  from the nearer hit; the player's car is left out of these rays while it is the car being chased.

## Rules for later systems

- New bodies take a layer and a mask from `layers.gd`; a new kind of thing gets a new row here and a constant there.
- Rays are made once and reused (`PhysicsRayQueryParameters3D` kept on the system), with a named mask.
- Ragdolls never collide with each other or with people (budget: at most 8, inside the pedestrian budget).
- Triggers are `Area3D` with `monitorable = false`; mission steps poll them a few times a second.
- Water volumes are not solid for cars; a car that enters `WATER` is handled by the reset logic, not by physics.
