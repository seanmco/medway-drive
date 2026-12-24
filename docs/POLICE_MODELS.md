# Police models for 2.2 (Blender)

Invented designs. The only words are POLICE, and STOP on the road sign. No force name, crest or number. Conventions
(space, nodes, markers, materials, LODs) are those of `docs/CAR_BODIES.md` and the police car in
`docs/CAR_BODIES_d.md`; only differences are written here. Not yet imported into Godot or seen in the game.

| File in assets/models | What | LOD0 tris | LOD1 | LOD2 |
|---|---|---|---|---|
| `pol_response.glb` | armed response car on STYLES["suv"] | 12,469 | 2,970 | 810 |
| `pol_van.glb` | armoured van on STYLES["van"] | 11,993 | 3,374 | 1,042 |
| `pol_heli.glb` | light twin-engine helicopter | 6,708 | 1,717 | none |
| `pol_spikes.glb` | spike strip, 6.0 m of pads, 6.5 m with end blocks and loops | 1,268 | | |
| `pol_spike_link.glb` | one 0.33 m link of the strip, for a MultiMesh | 58 | | |
| `pol_cone.glb` | cone, 0.75 m | 242 | | |
| `pol_barrier.glb` | barrier, 2.4 m wide, 1.18 m high | 436 | | |
| `pol_sign.glb` | folding board "POLICE STOP", both faces, 0.84 x 1.21 m | 324 | | |

LOD files are `_lod1` and `_lod2`. Textures: `assets/textures/pol/pol_response_ao.png`, `pol_van_ao.png` (1024 x 512).
Previews: `tools/blender/previews/pol_response.png`, `pol_van.png`, `pol_heli.png`, `pol_props.png`.

Rebuild: `blender-launcher.exe --background --python <abs>/tools/blender/pol_build.py [-- response van [quick]]`,
`pol_heli.py [-- quick]`, `pol_props.py [-- quick]`; each writes its own .log ending `DONE`. `pol_common.py` is a copy
of `car_common_d.py` (itself `car_common.py` plus the fixes the cutting tools need) and `pol_kit.py` of `car_kit_d.py`.

## Cars

| | response | van |
|---|---|---|
| Wheel position x, z; radius (game's) | 0.79, 1.37; 0.37 | 0.86, 1.70; 0.36 |
| Length over the guard | -2.263..2.324 | -2.696..2.668 |
| Top of the light bar (collision roof) | 1.76, aerials 1.86 (1.68) | 2.25 (2.13) |
| Door_FR hinge | -0.922, 0, 0.975 | -0.973, 0, 1.707 |
| Other doors | Door_RR -0.929, 0, -0.459 | Door_Slide 0.998, 0, 0.66; Door_BackL/R (+/-)0.781, 0, -2.601 |
| Beacon_L (Beacon_R mirrored) | 0.380, 1.725, -0.265 | 0.410, 2.187, 0.360 |
| ExhaustTip | -0.50, 0.33, -2.129 | -0.70, 0.30, -2.642 |
| Preview wheel | `Wheel_Vee7` (car_wheels_d.glb) | `Wheel_Bus` (car_wheels.glb) |

- No wheels are in the files. `Lightbar`, `Beacon_L`, `Beacon_R` as on car_police.glb; LOD1 and LOD2 are `Body` plus the
  two beacons. Beacons share the material `light_blue`: give each its own override to flash them in turn. The van's
  beacons include a lamp on each back corner of the roof. Fixed grille lamps use `light_blue` inside `Body`.
- Extra materials: `police_black`, `police_navy` (colour times the AO texture, like `police_white`: do not tint) and
  `glass_tint` (opaque; leave it opaque, there is no cabin behind it).
- The van's guards are part of the node behind them, so they swing with the doors. The sliding door moves as on
  car_van.glb. The bay has benches.
- To tell them apart at a distance: patrol car white with small square blocks; response car black bonnet and roof with
  one row of leaning blocks; van navy with a steel ram bar.

## Helicopter

Origin on the ground under the mast, skids at y = 0, nose +Z. 11.7 m long over the turning rotors, rotor 10.1 m across,
3.7 m high, body 2.5 m wide.

| Node | Origin | Use |
|---|---|---|
| `Body` | 0, 0, 0 | beacons `light_blue`, tail `light_red`, position lamps `light_red` (+X, port) and `light_green` |
| `MainRotor` | 0, 3.30, 0 | turn about Y; four blades |
| `TailRotor` | 0.27, 2.62, -5.72 | turn about X; four blades |
| `SearchPivot` | 0, 0.66, 1.85 | lamp shines along its own +Z at rest; a SpotLight3D child shines along -Z, so turn it by PI |
| `SearchLens` | child of SearchPivot, 0, 0, 0.18 | empty at the lens |

The windows are `glass_tint`, opaque: there is no cabin. `light_search` is the lens (raise its emission when lit).
There is no blurred rotor disc.

## Props

One node `Body` each, origin on the ground at the middle. `pol_spike_link`: surface 0 is the pad, white for an instance
colour, surface 1 the spikes; it lies along X like the strip. The strip lies along X, spikes up to 0.086 m, yellow and black
pads 0.4 m deep with white and red end blocks. Barrier and sign read from +Z and -Z. The barrier's lamps are
`light_blue`, one material for both.

## Known weak points

- Over the usual counts: the van's LOD1 and LOD2, from its guards and livery cuts.
- The van's tail lamps on LOD1 and LOD2 are plain red patches; both LOD2 bodies can catch one large highlight.
- The helicopter's windows have clipped corners, and its boom livery has a hard step where the colours meet.
- Surfaces per car are high (response 80, van 69 on LOD0, 16 and 17 on LOD1), as with the other modelled cars: use LOD1 early.
- Dents, broken lamps, brake lights and headlamps of the game's own body do not show on these models.

Test: `tools/pol_models_test.gd` (headless, needs no import).
