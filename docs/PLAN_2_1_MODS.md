# Plan: 2.1 to 2.4 (car mods, more cars, local-network multiplayer, motorbikes, realism)

Written 23 Dec 2026 from the group-chat wishlist. The wishlist numbers its stages v0.2 to v0.5; the game is already
at 2.0.0, so they become **2.1 (mods and cars), 2.2 (split-screen), 2.3 (motorbikes), 2.4 (realism)**.
Nothing here is built yet. 2.1 waits for the owner's sign-off, and for 2.0.1 to land (it edits the same files).

## Where the game is now (audit)

| Area | Today |
| --- | --- |
| Car | `scripts/car.gd` (`class_name Car`, a `VehicleBody3D` with four `VehicleWheel3D`). Stats (`power_w`, `top_speed`, `launch_a`, `drag_c`, `grip`, `engine_n`) are set in `_apply_stats()` from the style. Damage and wrecking exist. |
| Car shapes | `scripts/car_model.gd`: ten styles in a `STYLES` dictionary (hatch, civic, fiesta, golf, wedge, gt, van, suv, estate, bus). Bodies are lofted in code from those numbers, not loaded scenes; doors hinge open (`car_doors.gd`). Traffic, parked cars and the player share them. |
| Buying cars | `scripts/garage.gd`: Coty's Lock-up in Strood, prices per style, resprays, repairs, saved per story slot. |
| Input | `scripts/controls.gd`: one table of 36 actions with keys, mouse, pad buttons and axes, rebinding, a clash test. All pads act as one player; no per-device split. |
| Camera | One `Camera3D` made in `main.gd`, chase and driver views, on-foot spring arm in `player.gd`. One viewport. |
| Streaming | `main.gd` builds 1 km tiles on worker threads around one focus point (`_focus()`), with a load radius per quality preset; pedestrians, traffic, police and sound all pool around that one point. |
| Rendering | ACES tonemap, glow, four-split sun shadows, a custom sky shader with day and night (`daynight.gd`, `estuary.gdshader`), lamps and lit windows at night. Presets Low to Ultra set traffic, shadow distance, load radius, MSAA, render scale, SSR, SSAO, SSIL. |
| Sound | Engine note by rpm per style, tyres, wind, ambience, radio (`scripts/audio/`). |

## Blockers before 2.1

1. **2.0.1 first.** The half-second stalls and the shader warm-up must be fixed before anything that draws more
   (split-screen draws the world twice). 2.0.1 is also editing `main.gd` and `tile_builder.gd` right now.
2. **Car stats live in two places** (`car_model.gd` shapes, `car.gd` `_apply_stats`). They need one home before mods
   can change them cleanly. That is the first job of 2.1, below.
3. **`main.gd` is 186 KB and assumes one player** (one `car`, one `cam`, one `_focus()`). Not a blocker for 2.1, but
   2.2 needs it split: a `PlayerSlot` (car, camera, HUD, input device) that `main.gd` holds a list of.
4. **No RTX 3050 measurement yet.** Split-screen and the realism pass both need a real number on the floor machine.

## 2.1: car specs, mods (lowering, turbo, NOS) and more cars

### Design

- **`VehicleSpec`** (`scripts/vehicle_spec.gd`, a typed `Resource`): mass, power, top speed, launch, drag, grip,
  drive (FWD/RWD/AWD), gears and redline, suspension rest length, stiffness and damping, wheel radius and positions,
  price, class. One `.tres` per car in `data/cars/`. The body stays lofted from `CarModel.STYLES` (a spec names its
  style), so traffic, doors and parked cars keep working; a spec may instead name a Blender `.glb` body.
  `car.gd` `_apply_stats()` reads the spec and nothing else. A test checks every existing style drives exactly as
  before (same 0-60, top speed and turning circle as the 2.0.0 turning test).
- **`VehicleModState`** (`scripts/vehicle_mods.gd`, saved per owned car in the story save and in free roam):
  - **Ride height** −0.18 to +0.05 m: changes wheel rest length, stiffens springs and dampers as it drops, lowers
    the centre of mass (less roll), and adds a little negative camber on the wheel meshes. *Too low has a cost:*
    the sills scrape on speed humps and kerbs with sparks and a scrape sound, and take damage.
  - **Turbo stage** 0 to 3: boost pressure that spools with rpm and throttle (bigger turbo, more lag, more top-end),
    a torque multiplier on boost, spool whistle and a blow-off on lift (sound chain already has the buses), a boost
    gauge on the HUD. Stage 3 on a small engine hurts reliability: sustained boost builds heat, and overheating
    costs power until you back off.
  - **NOS**: bottle size, remaining and shot strength. Hold the button: extra drive force through the driven wheels
    (not a magic push, so it still spins the tyres), bottle drains, camera FOV eases out, exhaust flame particles,
    purge hiss. Refill costs money at the lock-up.
  - Also cheap to add on the same system: tyres (grip), brakes, exhaust (sound), a remap (small power), wheels and
    a respray (already there).
- **Tuning bay at Coty's Lock-up**: the existing garage menu gains a Tune tab (story mode: parts cost money earned
  from jobs, so there is something to spend on). Free roam: a tuning overlay on a key anywhere, everything free.
  A **rolling road** read-out in the menu: power, 0-60, top speed, so each part visibly does something.
- **More cars** (each a spec plus a style; shapes by the existing loft or Blender): hot hatch, RWD coupe, old
  saloon, pickup, small city car, estate (exists), a 90s Japanese-style coupe for the tuners, a classic Mini-style
  car. Invented names, no real badges. Traffic uses them too, so the streets look less samey.

### My additions for 2.1 (Medway-specific)

- **Speed humps and the lowered car:** the map data has traffic-calming on residential streets; build the humps
  and let a slammed car scrape them. It makes lowering a real trade-off rather than a free win.
- **Time trials that use the mods:** Blue Bell Hill climb (turbo), the M2 Medway bridge sprint (top speed and NOS),
  a Medway Tunnel run (the tunnel reverb on a loud exhaust), and a Chatham one-way loop (handling). Times saved per
  car; ghost of your best run.
- **Night meet on Medway City Estate:** on some nights tuned traffic cars gather on the industrial estate; pull up
  to start a sprint. Police take an interest in NOS flames and loud exhausts (a small wanted nudge near them).
- **Fixed speed cameras** on the A2 and A229: flash at night, a fine in story mode, a wanted star if you keep at it.

### Files

New: `scripts/vehicle_spec.gd`, `scripts/vehicle_mods.gd`, `scripts/tuning_ui.gd`, `scripts/boost.gd` (turbo and
NOS model), `scripts/time_trials.gd`, `data/cars/*.tres`, `tools/vehicle_spec_test.gd`, `tools/mods_test.gd`.
Edited: `car.gd` (read spec, apply mods, NOS and boost in the drive force), `car_model.gd` (new styles, camber,
flame and spark points), `garage.gd` (Tune tab, prices), `savegame.gd` (mods per car), `controls.gd` (NOS, tuning
overlay), `main.gd` (HUD boost and NOS gauges, hook-up only), `scripts/audio/` (whistle, blow-off, scrape, purge).

### Risks

- Changing `_apply_stats()` could alter how every car drives: guarded by the before/after test above and the
  64-drive suite.
- `VehicleBody3D` suspension gets unstable when very short and stiff: clamp the range, test on the steepest roads
  (the grade check lists 31 over 8.5%).
- NOS and stage 3 could outrun tile streaming: the load radius already scales with speed; test at the new top speed.
- Traffic must not pay for mods: traffic cars keep the plain spec, no mod state.

### Acceptance tests

1. Every 2.0.0 car: 0-60, top speed and turning circle unchanged within 2%.
2. Ride height −0.18 m: lower roll in a set corner; scrapes a hump at 20 mph; standard height does not.
3. Turbo stages: more power each stage, more lag each stage (time to full boost measured).
4. NOS: faster 30-70 mph, bottle empties in the set time, refill charges the right money.
5. Mods survive save and continue, per car, per slot.
6. Full drive suite on a new seed, the whole-story test, benchmarks on all presets: no regressions.

## 2.2: multiplayer over the local network (owner's call, 23 Dec: join by local IP, not split-screen)

- **Host and join:** one player picks Host game; the menu shows their local address (for example 192.168.1.20) and
  a port. Others on the same network pick Join and type it in; hosted games on the network are also listed
  automatically (a small broadcast), so usually nobody types anything. Up to 8 players to start with.
- **How it works:** Godot's built-in ENet multiplayer. Every PC runs its own copy of the game and streams its own
  map tiles around its own player, so the map never crosses the network (it is the same data on every PC) and
  nobody pays to draw the world twice. Only moving things are sent: each player's car or figure (position,
  speed, steering, lights, doors, mods, paint, damage), about 20 times a second, smoothed on the other PCs.
- **Who decides what:** each player's PC runs the physics for their own car (so driving feels as it does alone);
  the host runs traffic, pedestrians, police, the clock and weather, and sends the ones near each player.
  Car-to-car bumps between players are settled by the host so both see the same crash.
- **What you see:** other players' cars and on-foot figures with a name tag, dots on the minimap, a player list
  and text chat. Player two can ride as passenger in a friend's car.
- **Everyone must be on the same version** (checked on joining, with a plain message if not), and the first time
  Windows will ask the host to allow the game through the firewall on private networks.
- `main.gd` still needs its one-player assumptions loosened (other players' cars are extra `Car` nodes driven by
  the network instead of input), but not the camera, HUD or tile streaming, which stay one per PC.
- **My additions:** head-to-head sprints and the time trials as races with a countdown; **cops and robbers** (some
  players in police cars); a shared night meet at Medway City Estate; convoy cruises with a shared sat-nav
  destination. Story mode stays single-player. Free roam first, modes after.
- **Internet play is not in this stage.** The same code can do it later, but it needs port forwarding or a relay
  server, which is a separate decision.
- **Risks:** players seeing different traffic if the host's and guest's views drift (the host owns traffic to stop
  that); cheating does not matter on a home network; a guest far from the host needs the host to simulate traffic
  around them too, which costs the host CPU, so traffic near guests is capped.
- **Tests:** two copies of the game on this PC joined over 127.0.0.1 in the automatic suite (positions agree
  within a set error, a join and a drop mid-drive, version mismatch refused); then a real two-PC test on the
  owner's network.

## 2.3: motorbikes

- A dedicated `bike.gd`: two ray-cast wheels on a `RigidBody3D`, lean into turns by speed and steering, a
  stabiliser at low speed, counter-steer damping at high speed, wheelies under hard drive (more with turbo or NOS),
  stoppies under hard front brake. Falling off uses the ragdoll that already exists.
- The rider is the new character model with a helmet; getting on and off reuses car entry.
- Same `VehicleSpec` and `VehicleModState`, so bikes take lowering, turbo and NOS.
- Bikes: a 125 learner bike, a sports bike, a scooter. Traffic gets a few too.
- **My additions:** a **moped delivery side job** (takeaways across Gillingham against the clock, a natural fit
  for the existing side-job system), and filtering between queued traffic at lights.

## 2.4: realism and weather

- Weather: dry, overcast, rain, wet night, **estuary fog** on the Hoo marshes and the river at dawn. Wet roads
  reflect lamps and headlights and cut grip; spray behind cars; puddles in the dips the terrain pass already finds.
- Volumetric fog and screen-space reflections on High and above; clear-coat paint with dirt that builds up and
  washes off in rain; detail normals on tarmac.
- The sky stays the game's own shader (it already does day, night and stars) with clouds added, rather than
  swapping it out. SDFGI is measured before it is promised: it is costly with streamed tiles.
- A **Realism** preset above Ultra, and a photo mode (free camera, time of day, depth of field) for sharing shots.
- Faces and hair on the characters get their second art pass here.

## Playtester suggestions added 23 Dec 2026

A playtester suggested: house and shop samples, a roof gun option "like Twisted Metal", multiplayer, and different cars.

- **Different cars:** already 2.1 (eight new cars), and every car body is being rebuilt in Blender from Gemini
  reference sheets (owner's call, 23 Dec).
- **Multiplayer:** already 2.2 (join over the local network).
- **Roof gun (car combat):** a roof-mounted gun as a fitted part on the 2.1 mod system (so it saves per car and
  shows on the body), aimed with the mouse or right stick while driving, with ammo, overheating and a reticle.
  It belongs in its own mode rather than the story: **Demolition**, in free roam against AI cars and, from 2.2, in
  multiplayer arenas (the dockyard, Medway City Estate, the Strand car park) with car health from the existing
  damage system, pick-ups (ammo, repair, NOS) and a last-car-running or most-wrecks score. Pedestrians are off in
  arenas; in the open world firing it brings the police fast. Built after the mods (2.1) for single player, with
  the multiplayer arenas landing in 2.2.
- **House and shop samples:** read here as more variety in ordinary buildings: more house types (detached,
  bungalow, 1960s semi, new-build, council maisonette, flats over shops) and more shopfront types (newsagent,
  takeaway, barber, charity shop, bookmaker-style, chippy, corner shop), modelled in Blender from Gemini reference
  sheets and chosen by footprint size, street and era so streets stop repeating; and a handful of **enterable
  sample interiors** (a corner shop, a chippy, a terraced house) using the interiors system that already exists.
  If the playtester meant something else by "samples", this entry changes. Fits the 2.4 realism stage, with the
  first batch of house and shop types earlier if there is room.

## Order and sign-off

2.0.1 (in progress) → **2.1** → 2.2 → 2.3 → 2.4. Each gets its own plan file like this one's 2.1 section before
any code, its own tests, and the owner's yes before it is published.
