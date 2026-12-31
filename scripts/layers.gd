extends RefCounted
## Named collision layers, fixed once in 1.5.0 so later systems (people, ragdolls, climbing, boats, sight lines,
## shots, mission triggers) never hit the wrong shapes. The table and the rules are in docs/COLLISION_LAYERS.md.
##
## INTEGRATION
##   Use from any script with:  const Layers = preload("res://scripts/layers.gd")
##   Values are bit masks (already shifted), so assign them straight to collision_layer / collision_mask:
##       body.collision_layer = Layers.WORLD
##       car.collision_mask = Layers.CAR_MASK
##   Never write a bare number for a layer or mask again; add a named constant here and a row in the doc.
##   Godot's editor layer names are not used (no project.godot edit needed); NAMES / describe() give them for debug.
##
##   Exact edits for the integration agent (line numbers as of 20 Dec 2026; see docs/COLLISION_LAYERS.md).
##   Add `const Layers = preload("res://scripts/layers.gd")` to each file edited.
##   Step A, names only (same numbers, no behaviour change):
##     main.gd:798   cols.append([2, 0, piece])  ->  cols.append([Layers.TERRAIN, Layers.STATIC_MASK, piece])
##     main.gd:818, 886, 888   cols.append([1, 1, piece])  ->  cols.append([Layers.WORLD, Layers.STATIC_MASK, piece])
##     main.gd:1057-1058   unchanged (they take c[1], c[2])
##     main.gd:1508 (parked StaticBody3D "Parked")   add  body.collision_layer = Layers.WORLD   (= the default)
##     main.gd:2643 debug query 0xFFFF   unchanged
##     landmarks.gd:383, 1053 and lm_chatham.gd:771 StaticBody3D   optional  body.collision_layer = Layers.WORLD
##   Step B, cars move to CARS:
##     DONE  main.gd (setup)  car.collision_mask = Layers.CAR_MASK
##     DONE  main.gd (below-ground check)  car.collision_mask = Layers.CAR_MASK_BELOW if inside else Layers.CAR_MASK
##     DONE  traffic_car.gd _init  collision_layer = Layers.CARS / collision_mask = Layers.TRAFFIC_MASK
##     DONE  traffic_car.gd reuse()  collision_layer = Layers.CARS;  park_in_pool() keeps 0
##     TODO  main.gd (setup), on the line after  car.collision_mask = Layers.CAR_MASK  add:
##                   car.collision_layer = Layers.CARS
##           (until then the player's car stays on WORLD; it still hits traffic because its own mask has CARS,
##           and police.gd excludes it from sight rays by RID)
##   Test: tools/phone_director_test.gd (layers_same_behaviour_as_before), tools/traffic_test.gd,
##   tools/wanted_test.gd, then the drive test.
##
## Layer numbers (1-based, as the Godot inspector shows them) and what lives on each:
##   1 WORLD       roads, bridge decks, kerbs, buildings and roofs, walls, parked cars, landmarks (static solid)
##   2 TERRAIN     the ground mesh; kept apart from WORLD so a car under a bridge or in a cutting can ignore it
##   3 CARS        the player's car and traffic (moving vehicles); not in SIGHT_MASK, so cars never block sight
##   4 PEOPLE      on-foot player, pedestrians, mission characters (capsules)
##   5 RAGDOLLS    ragdoll bones; collide with WORLD, TERRAIN, CARS only, never people or each other
##   6 CLIMBABLE   ledge and climb-edge helper shapes (not solid for cars)
##   7 WATER       river and sea surface volumes, for boats and for drowning/respawn checks
##   8 SIGHTLINES  extra blockers for sight cones only (hedges, fences, fog banks): not solid for anything
##   9 SHOTS       hit boxes queried by shots and melee hits; nothing moves against them
##  10 TRIGGERS    Area3D mission triggers, checkpoints, prompts; monitor PEOPLE and CARS, block nothing
##  11 PAVING      the drawn top of pavements and footways, for people's feet only (paving.gd); cars never feel it
##  12 TRUNKS      tree trunks (greenery.gd): solid for cars and people, but no camera, sight line or ground probe meets them

const WORLD := 1 << 0
const TERRAIN := 1 << 1
const CARS := 1 << 2
const PEOPLE := 1 << 3
const RAGDOLLS := 1 << 4
const CLIMBABLE := 1 << 5
const WATER := 1 << 6
const SIGHTLINES := 1 << 7
const SHOTS := 1 << 8
const TRIGGERS := 1 << 9
const PAVING := 1 << 10
const TRUNKS := 1 << 11

## Everything solid a vehicle or a person stands on or bumps into.
const SOLID := WORLD | TERRAIN

# ---- masks: what each kind of body looks for ----

## Player's car on open ground (the old value 3 = WORLD | TERRAIN, plus CARS now traffic is on CARS).
const CAR_MASK := WORLD | TERRAIN | CARS | TRUNKS
## Player's car where the road runs below the ground mesh (cuttings, under-bridges): ignore TERRAIN (today's value 1).
const CAR_MASK_BELOW := WORLD | CARS | TRUNKS
## Traffic cars are kinematic (moved by transform) and detect nothing. Collisions with them still happen
## because Godot pairs two bodies when EITHER mask sees the other's layer: the player's car (CAR_MASK), people
## (PERSON_MASK) and ragdolls (RAGDOLL_MASK) all look for CARS. Two kinematic bodies never push each other
## whatever their masks, so a non-zero mask would only add broadphase pairs; traffic spacing is Traffic's
## queueing, and police chase units steer round WORLD | CARS with look-ahead rays (TrafficCar.avoid_mask).
const TRAFFIC_MASK := 0
## Static bodies never need a mask (they do not move); 0 is the clean value. Today's tile bodies use 1 or 0;
## both behave the same.
const STATIC_MASK := 0
## A person (on-foot player, pedestrian): stands on the world, is stopped by cars and other people.
const PERSON_MASK := WORLD | TERRAIN | CARS | PEOPLE | TRUNKS
## A ragdoll bone: falls onto the world and is pushed by cars, ignores people and other ragdolls (cheap).
const RAGDOLL_MASK := WORLD | TERRAIN | CARS
## A sight-cone ray: blocked by the world, the ground and sight-only blockers, not by cars or people.
const SIGHT_MASK := WORLD | TERRAIN | SIGHTLINES
## A shot or a melee hit ray: stops at the world and the ground, hits hit boxes and cars.
const SHOT_MASK := WORLD | TERRAIN | CARS | SHOTS
## A mission trigger Area3D watches people and cars.
const TRIGGER_MASK := PEOPLE | CARS
## Climb probes look for climb edges and the world.
const CLIMB_MASK := WORLD | CLIMBABLE
## Ground probes (place a marker, a spawn, a ragdoll get-up point).
const GROUND_MASK := WORLD | TERRAIN

## Layer number (1-based) to name, for debug output and docs.
const NAMES := {1: "world", 2: "terrain", 3: "cars", 4: "people", 5: "ragdolls", 6: "climbable", 7: "water",
	8: "sightlines", 9: "shots", 10: "triggers", 11: "paving", 12: "trunks"}


## Bit value for a 1-based layer number (what the inspector shows): bit(3) == CARS.
static func bit(layer_number: int) -> int:
	return 1 << (layer_number - 1)


## Combine 1-based layer numbers into one mask: mask_of([1, 2]) == SOLID.
static func mask_of(layer_numbers: Array) -> int:
	var m := 0
	for n in layer_numbers:
		m |= bit(int(n))
	return m


## Readable list of the layers in a mask, e.g. "world|terrain".
static func describe(mask: int) -> String:
	var parts: PackedStringArray = []
	for n in NAMES:
		if mask & bit(n):
			parts.append(NAMES[n])
	var rest := mask & ~((1 << NAMES.size()) - 1)
	if rest != 0:
		parts.append("0x%x" % rest)
	return "|".join(parts) if not parts.is_empty() else "none"


## True when Godot would make these two bodies collide (either one's mask sees the other's layer).
static func collides(layer_a: int, mask_a: int, layer_b: int, mask_b: int) -> bool:
	return (mask_a & layer_b) != 0 or (mask_b & layer_a) != 0
