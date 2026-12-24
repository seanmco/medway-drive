# Plan: open-world depth (after 2.1)

Owner, 23 Dec 2026: "remember this game is meant to be like GTA"; tougher police first; "all are good ideas" to the
five below. That means the same kind of open-world sandbox. Names, characters, map, look and sounds stay original to
Medway; no real force's name or crest, no real firms.

**Rule for all of it:** everything happens in the one open world. No separate modes or menus, and nothing added that
the owner has not asked for without asking first.

**Order (24 Dec 2026):** 2.1 goes out first, without the ground fix. Then the ground fix (section 0), tougher police
with the health bar, flying (section 6), the other four with the robbery ideas (sections 2 to 5 and 7), then network
multiplayer with playable police (section 8), motorbikes, realism.

## 0. Ground fix (first job after 2.1; owner, 24 Dec 2026)

Close the places where ground and road do not meet, without digging banks away under bridges or leaving pits. The
work so far is in work/terrain_next. It must not land until: no bridge bank is lower than in the released game, no new
pits show from the road, and two separate reviews agree. Also open: grass lips up to 40 cm at some road edges, sheer
grass walls, and people walking in mid-air at Chatham Hill.

## 1. Tougher police (first)

The owner's earlier complaint stands: police were "too op, they drive too fast and just ram you". They get tougher by
wanted level, never by cheating on speed or grip. Levels 1 and 2 stay as gentle as they are in 2.0.

| Level | What the police do |
| --- | --- |
| 1 | One car follows with lights and siren and tries to pull you over. No ramming. |
| 2 | More cars, boxing you in when you stop. No ramming. |
| 3 | Roadblocks ahead of you, spike strips that burst tyres, the warned spin-out move. |
| 4 | Armed response cars: officers get out, take cover, shoot at you and your tyres. A helicopter with a searchlight. |
| 5 | Armoured vans, double roadblocks with a gap you can just get through, bridges and tunnel closed off. |

- **Always a way out:** every roadblock has a weak spot, spike strips are visible in time to react, the helicopter
  loses you in the Medway Tunnel, under bridges and in covered parking. Changing or respraying the car out of sight
  lowers the level.
- **Roadblock places:** real pinch points (Rochester Bridge, tunnel mouths, Blue Bell Hill, the A2) plus any suitable
  road ahead of the player; never spawned in view, never within a set distance.
- **Burst tyres:** grip and steering suffer per wheel, sparks from the rim, fixed at a garage or by changing car.
- **Vehicles (Blender):** armed response car, armoured van, helicopter. The single word POLICE only.

## 2. Stealing cars with a reaction

Drivers fight back, run, chase you, or ring the police, depending on the driver. Parked cars can have alarms. A
stolen car is known to the police until it is resprayed or left.

## 3. Places to own

A flat or garage in each town: save there, store cars, change clothes, lie low until the police give up. Bought with
story and side-job money.

## 4. Shops you can rob

Walk in, threaten the till, take the cash, get out before the police arrive. Invented shops only. Uses the interiors
system; the first ones are a corner shop, a chippy and a petrol station kiosk.

## 5. Random street events

A mugging, a street race, a breakdown, a police stop on somebody else, a runaway vehicle: help, join in or drive past.
Placed by area and time of day, rare enough to stay a surprise.

## 6. Flying from Rochester Airport (owner's request, 24 Dec 2026; approved: start once 2.1 is out)

Small planes and helicopters you can take and fly, in the open world like any other vehicle.

- **What the map has now** (tile -2_4, about x -1850, z 4212, ground 120 to 126 m): the control tower, a hangar,
  flying school buildings, the cafe and a taxiway crossing. No runway, taxiway or apron: the map data in the game was
  built without its airfield shapes, so they must be fetched or drawn.
- **Airfield:** runways, taxiways, apron, markings, windsock, fence with a gate you can drive through, lights at night.
- **Aircraft (Blender, invented designs, no real makes or operators):** a two-seat trainer, a four-seat tourer, a small
  helicopter; perhaps an old biplane. Parked on the apron, engines off, doors that open.
- **Flying:** easy, forgiving controls on keyboard, mouse and pad; take off, land anywhere flat enough; stalls that
  warn first; crash damage from the existing damage system; get out in the air with a parachute only if the owner
  asks for it.
- **World from the air:** faster and further tile streaming, simpler far tiles, haze that hides the edge of the map,
  a soft turn-back at the map's border. This is the hard part and needs its own frame-rate tests.
- **Consequences:** taking an aircraft raises the wanted level a little; the police helicopter can follow; landing on
  roads is allowed and causes chaos.
- **Real organisations:** the air ambulance and flying school names on nearby buildings stay as small scenery at most;
  no liveries or emergency aircraft based on them.

## 7. Robberies in full (owner, 24 Dec 2026: "add all to the plan")

Ideas common to cops-and-robbers games, done our own way. Nothing is taken from Rob Run or any other game: no models,
maps, names, text, sounds, screen layouts or look. Show the owner a detailed plan before building.

- **Shops:** builds on section 4. Put on a mask, empty the till or crack the safe, and get out once the alarm brings
  the police. Without a mask you are recognised sooner. Invented shop names only.
- **Bigger jobs:** a few harder targets with better safes, all in the open world. Invented businesses only.
- **The fence:** stolen goods are worth nothing until driven to a dealer across town, so every robbery ends in a
  getaway. Being caught loses the goods.
- **Hideouts:** the flats and garages in section 3 also store goods and can be upgraded.
- **Left out:** clans, and bases other players can raid. They need many players online and a permanent server.

## 8. Playable police (needs network multiplayer first)

Over local IP, each player chooses to be police or criminal, in the same open world. Police players are paid for
arrests and use the game's own police cars. The rules for fair chases in section 1 still apply.
