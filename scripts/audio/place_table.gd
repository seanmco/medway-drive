extends RefCounted
## The one list of the sounds of places (plan section 14): what is heard where, when, how loud and how often.
## scripts/audio/places.gd plays it; tools/places_test.gd checks it and writes the readable list from it.
## Files: assets/audio/pl_<name>.ogg, or pl_<name>_0.. when "n" is given (never the same one twice running).
##
## BEDS are loops, SPOTS loops that stand somewhere, SHOTS single sounds. Fields:
##   in     kind of place (place_map.gd KINDS) -> how much of it belongs there, 0..1. "any" = everywhere.
##   h      hours it is heard, from and to (may run over midnight), or a list of such pairs; left out = always
##   db     loudness, where the file is levelled to -24 (loops) or about -20..-26 LUFS (singles)
##   near   [point kind, reach m]: louder the nearer that is, silent beyond the reach
##   gap    seconds between two of them, least and most (only counted while it could be heard)
##   d      metres away, least and most; with `at`, the reach is the second
##   at     comes from the nearest point of this kind;  on: from a random spot whose ground is one of these kinds
##   up     metres above the listener
##   beyond with `at`: silent when that point is nearer than this (the near version of the same sound plays there)
##   if     match | school | rain | dry | tunnel | car_park | still (not when driving fast) | event (played by code, not by the clock)
##   water  metres: full within a third of this from the river, silent beyond it
##   tip    metres: also heard this near a rubbish tip (TIPS), whatever the ground
##   hush   how much of it goes where the roads are biggest, 0..1
##   open   how much more of it there is on open marsh, 0..1
##   not    a bed that has the same thing in it: silent while that one plays
##   how    how it was made: S synthesis, K layered from Kenney CC0 recordings, SK both, R a real recording (CC0,
##          docs/CREDITS.md).  doubt: true = listen first

const HOUSES := {"housing": 1.0, "school": 0.6, "graveyard": 0.5}
const SHOPS := {"high_street": 1.0, "centre": 1.0, "old_town": 0.7, "retail": 0.6}
const GREEN := {"woods": 1.0, "park": 0.8, "graveyard": 0.6, "housing": 0.35, "farmland": 0.4}
const WET := {"river": 1.0, "docks": 1.0, "shore": 1.0}
## Rubbish tips of the map tiles (x, z): Cuxton Waste & Recycling Centre, Shakespeare Farm Landfill.
const TIPS: Array[Vector2] = [Vector2(-4470, 1294), Vector2(5547, -8450)]

const BEDS := {
	"bed_crowd": {"in": {"high_street": 0.8, "centre": 1.0, "old_town": 0.45}, "h": [9.0, 18.0], "db": -15.0, "how": "R", "what": "High street: steps and voices"},
	"bed_dawn": {"in": {"housing": 1.0, "park": 1.0, "graveyard": 0.9, "woods": 0.7, "school": 0.7, "farmland": 0.3}, "h": [4.0, 7.0], "hush": 0.5, "db": -17.0, "how": "R", "what": "Blackbirds at dawn, all round"},
	"bed_spring_wood": {"in": {"woods": 1.0, "park": 0.4}, "h": [5.0, 19.0], "if": "dry", "hush": 0.5, "db": -16.0, "how": "R", "what": "Spring wood: birds near and far, air in the leaves"},
	"bed_crowd_few": {"in": {"high_street": 0.8, "centre": 0.8, "old_town": 0.8, "retail": 0.5}, "h": [18.0, 23.5], "db": -20.0, "how": "S", "doubt": true, "what": "A few people out in the evening, no words"},
	"bed_crowd_hall": {"in": {"station": 1.0}, "near": ["platform", 90.0], "h": [6.5, 20.0], "db": -21.0, "how": "S", "doubt": true, "what": "People waiting under a station roof, no words"},
	"bed_stadium": {"in": {"any": 1.0}, "near": ["stadium", 700.0], "h": [14.6, 17.0], "if": "match", "db": -9.0, "how": "R", "what": "Match-day crowd, heard from streets away"},
	"bed_water_wall": {"in": {"docks": 1.0, "river": 0.8}, "db": -12.0, "how": "S", "what": "Water slapping and gurgling on a wall"},
	"bed_shore": {"in": {"shore": 1.0, "river": 0.35}, "db": -15.0, "how": "S", "what": "Small waves on shingle and mud"},
	"bed_rigging": {"in": {"docks": 0.9}, "near": ["masts", 220.0], "db": -14.0, "how": "S", "what": "Wind in the rigging, halyards tapping on masts"},
	"bed_stream": {"in": {"any": 1.0}, "near": ["stream", 28.0], "db": -14.0, "how": "S", "what": "A stream trickling"},
	"bed_reeds": {"in": {"marsh": 1.0, "shore": 0.4}, "db": -13.0, "how": "S", "what": "Wind in the reeds"},
	"bed_leaves": {"in": {"woods": 1.0, "park": 0.6, "graveyard": 0.5}, "not": "bed_spring_wood", "db": -15.0, "how": "S", "what": "Leaves in the wind"},
	"bed_wind_hill": {"in": {"farmland": 0.7, "open": 0.7, "marsh": 0.5}, "db": -17.0, "how": "S", "what": "Wind over open ground"},
	"bed_wind_bridge": {"in": {"motorway": 0.5, "main_road": 0.3, "river": 0.5}, "if": "high", "db": -13.0, "how": "S", "what": "Wind singing past a high bridge"},
	"bed_crickets": {"in": {"farmland": 0.8, "marsh": 0.6, "park": 0.4, "open": 0.7}, "h": [20.0, 3.0], "if": "dry", "db": -24.0, "how": "S", "what": "Bush crickets on a warm night"},
	"bed_road": {"in": {"any": 1.0}, "near": ["mainroad", 170.0], "h": [6.0, 23.0], "db": -14.0, "how": "S", "what": "Tyre roar of a main road"},
	"bed_motorway": {"in": {"any": 1.0}, "near": ["motorway", 650.0], "db": -10.0, "how": "S", "what": "The M2, heard long before it is seen"},
	"bed_town_night": {"in": {"housing": 1.0, "high_street": 1.0, "centre": 1.0, "old_town": 1.0, "retail": 1.0, "industrial": 0.8, "school": 0.8, "park": 0.6, "graveyard": 0.6, "main_road": 0.6, "car_park": 0.6, "station": 0.9, "stadium": 1.0}, "h": [22.0, 6.0], "db": -20.0, "how": "S", "what": "The quiet of a town at night: a far, low hush"},
	"bed_flag": {"in": {"any": 1.0}, "near": ["flag", 90.0], "db": -17.0, "how": "S", "what": "The flag at Rochester Castle"},
	"bed_fans": {"in": {"industrial": 0.9, "retail": 0.35, "car_park": 0.6}, "db": -17.0, "how": "S", "what": "Extractor fans and vents"},
	"bed_factory": {"in": {"industrial": 0.8}, "h": [7.0, 18.5], "db": -17.0, "how": "S", "what": "Machines behind a factory wall"},
	"bed_far_works": {"in": {"marsh": 0.8, "shore": 0.5, "docks": 0.4}, "db": -18.0, "how": "S", "what": "Far industrial hum across the marsh"},
	"bed_train_idle": {"in": {"station": 0.6}, "near": ["platform", 60.0], "h": [5.5, 23.8], "db": -23.0, "how": "S", "what": "Electric hum of a waiting train"},
	"bed_tunnel": {"in": {"any": 1.0}, "if": "tunnel", "db": -12.0, "how": "S", "what": "Boom of a tunnel or subway"},
	"bed_rain_road": {"in": {"housing": 1.0, "high_street": 1.0, "centre": 1.0, "old_town": 1.0, "retail": 1.0, "main_road": 1.0, "motorway": 1.0, "station": 1.0, "industrial": 1.0, "stadium": 1.0, "school": 1.0, "car_park": 1.0, "docks": 0.6}, "if": "rain", "db": -10.0, "how": "S", "what": "Rain on road and pavement (waits for weather)"},
	"bed_rain_leaves": {"in": {"woods": 1.0, "park": 0.8, "farmland": 0.7, "open": 0.7, "marsh": 0.6, "graveyard": 0.8, "shore": 0.4}, "if": "rain", "db": -11.0, "how": "S", "what": "Rain on leaves and grass (waits for weather)"},
	"bed_rain_water": {"in": {"river": 1.0, "docks": 0.7, "shore": 0.7, "marsh": 0.4}, "if": "rain", "db": -11.0, "how": "S", "what": "Rain on the river (waits for weather)"},
	"bed_rain_roof": {"in": {"any": 1.0}, "if": "rain_car", "db": -8.0, "how": "S", "what": "Rain on the car roof (waits for weather)"},
}

const SPOTS := {
	"bed_boat": {"in": WET, "h": [7.0, 20.0], "at": "masts", "d": [20.0, 260.0], "unit": 45.0, "db": -14.0, "how": "S", "what": "A boat's diesel ticking over at the moorings"},
	"bed_bus_idle": {"in": {"any": 1.0}, "h": [5.5, 23.5], "at": "bus_stop", "d": [5.0, 150.0], "unit": 14.0, "db": -11.0, "how": "S", "what": "Buses ticking over at Chatham bus station"},
	"bed_mower": {"in": {"housing": 0.8, "park": 0.6, "school": 0.4}, "h": [10.0, 17.5], "if": "dry", "on": ["housing", "park"], "d": [70.0, 130.0], "unit": 100.0, "stay": [25.0, 60.0], "gap": [60.0, 200.0], "db": -16.0, "how": "R", "what": "A mower a few gardens away"},
	"bed_pub": {"in": {"any": 1.0}, "h": [17.0, 23.5], "at": "bar", "d": [3.0, 45.0], "unit": 6.0, "db": -9.0, "how": "R", "what": "Pub chatter in the evening"},
	"bed_playground": {"in": {"any": 1.0}, "h": [[10.4, 10.8], [12.2, 13.1]], "if": "school", "at": "school", "d": [10.0, 140.0], "unit": 35.0, "db": -16.0, "how": "R", "what": "School playground at break, near"},
	"bed_playground_far": {"in": {"any": 1.0}, "h": [[10.4, 10.8], [12.2, 13.1]], "if": "school", "at": "school", "beyond": 140.0, "d": [140.0, 300.0], "unit": 120.0, "db": -20.0, "how": "R", "what": "School playground at break, a murmur streets away"},
	"bed_skylark": {"in": {"farmland": 1.0, "marsh": 0.8}, "h": [5.0, 19.0], "if": "dry", "open": 0.5, "on": ["farmland", "marsh"], "up": 60.0, "d": [30.0, 90.0], "unit": 60.0, "stay": [30.0, 90.0], "gap": [30.0, 120.0], "db": -19.0, "how": "R", "what": "A skylark singing high over the field"},
	"bed_ducks": {"in": {"docks": 0.8, "shore": 0.9, "river": 0.9}, "h": [5.5, 21.0], "water": 160.0, "on": ["river", "docks", "shore"], "d": [20.0, 60.0], "unit": 30.0, "stay": [25.0, 70.0], "gap": [50.0, 180.0], "db": -18.0, "how": "R", "what": "Ducks on the water"},
	"bed_strimmer": {"in": {"housing": 0.5, "park": 0.4, "graveyard": 0.5}, "h": [10.0, 17.0], "if": "dry", "on": ["housing", "park", "graveyard"], "d": [80.0, 150.0], "unit": 115.0, "stay": [12.0, 30.0], "gap": [120.0, 320.0], "db": -20.0, "how": "S", "what": "A strimmer, now and then"},
	"bed_tractor": {"in": {"farmland": 1.0}, "h": [7.0, 19.0], "on": ["farmland"], "d": [120.0, 220.0], "unit": 160.0, "stay": [30.0, 80.0], "gap": [40.0, 140.0], "db": -17.0, "how": "S", "what": "A tractor in the next field"},
	"bed_bass": {"in": SHOPS, "h": [20.5, 1.5], "at": "bar", "d": [4.0, 60.0], "unit": 9.0, "db": -16.0, "how": "S", "doubt": true, "what": "A bass line of our own through a bar's closed door"},
}

const SHOTS := {
	# people and shops
	"shop_bell": {"n": 2, "in": SHOPS, "h": [8.5, 18.0], "at": "shop", "d": [4.0, 45.0], "unit": 10.0, "gap": [14.0, 40.0], "if": "still", "db": -13.0, "how": "SK", "what": "Shop door bell"},
	"shop_door": {"n": 2, "in": SHOPS, "h": [8.0, 21.0], "at": "shop", "d": [4.0, 45.0], "unit": 9.0, "gap": [12.0, 35.0], "if": "still", "db": -11.0, "how": "K", "what": "Shop door closing"},
	"shutter": {"in": SHOPS, "h": [17.2, 18.8], "at": "shop", "d": [8.0, 80.0], "unit": 22.0, "gap": [40.0, 110.0], "db": -10.0, "how": "SK", "what": "Shutters coming down at closing time"},
	"crossing": {"in": {"high_street": 1.0, "centre": 1.0, "retail": 0.4, "main_road": 0.3}, "h": [6.5, 22.0], "at": "street", "d": [15.0, 70.0], "unit": 25.0, "gap": [35.0, 90.0], "db": -14.0, "how": "S", "what": "Pelican crossing's pips"},
	"trolley": {"n": 2, "in": {"retail": 1.0, "centre": 0.3}, "h": [8.0, 21.0], "d": [15.0, 50.0], "gap": [18.0, 60.0], "if": "still", "db": -13.0, "how": "SK", "what": "Shopping trolley over tarmac, and into the row"},
	"bike_bell": {"in": {"high_street": 0.6, "old_town": 0.6, "park": 0.6, "docks": 0.5}, "h": [8.0, 19.0], "d": [10.0, 35.0], "gap": [80.0, 240.0], "if": "still", "db": -14.0, "how": "S", "what": "Bicycle bell"},
	"bike_pass": {"in": {"high_street": 0.6, "old_town": 0.5, "park": 0.8, "housing": 0.5, "docks": 0.4}, "h": [7.0, 20.0], "d": [4.0, 10.0], "gap": [60.0, 200.0], "if": "still", "db": -13.0, "how": "S", "what": "A freewheel ticking past"},
	"skate": {"in": {"centre": 0.7, "park": 0.5, "docks": 0.5}, "h": [10.0, 20.0], "d": [20.0, 50.0], "gap": [80.0, 220.0], "if": "still", "db": -15.0, "how": "S", "what": "A skateboard over paving joints"},
	"ice_cream": {"in": {"housing": 0.7, "park": 0.7, "shore": 0.5}, "h": [13.0, 18.5], "if": "dry", "on": ["housing", "park", "shore"], "d": [150.0, 260.0], "gap": [200.0, 480.0], "db": -16.0, "how": "S", "what": "Ice-cream van a few streets off, playing a tune of our own"},
	# bells and schools
	"bell_hour": {"in": {"any": 1.0}, "h": [5.8, 23.2], "at": "cathedral", "d": [0.0, 1000.0], "unit": 170.0, "if": "event", "db": -15.0, "how": "S", "what": "Rochester Cathedral striking the hour"},
	"bell_parish": {"n": 3, "in": {"any": 1.0}, "h": [7.8, 21.2], "at": "church", "d": [0.0, 380.0], "unit": 80.0, "if": "event", "db": -10.0, "how": "R", "what": "A parish church striking the hour (one church in three)"},
	"bell_peal": {"in": {"any": 1.0}, "h": [18.5, 20.0], "at": "cathedral", "d": [0.0, 1200.0], "unit": 260.0, "gap": [45.0, 90.0], "db": -12.0, "how": "S", "what": "Six bells at evening practice, changes of our own"},
	"school_bell": {"in": {"any": 1.0}, "h": [8.6, 15.6], "at": "school", "d": [0.0, 260.0], "unit": 90.0, "if": "event", "db": -14.0, "how": "S", "what": "School bell at 8.45 and a quarter past three"},
	# animals (real recordings)
	"dog_bark": {"n": 3, "in": {"housing": 1.0, "farmland": 0.4, "park": 0.4}, "h": [7.0, 22.5], "on": ["housing", "farmland", "park"], "d": [40.0, 110.0], "gap": [45.0, 150.0], "db": -16.0, "how": "R", "what": "A dog barking a few gardens off"},
	"dogs_far": {"n": 3, "in": {"housing": 0.8, "farmland": 1.0, "marsh": 0.5}, "h": [21.5, 4.5], "on": ["housing", "farmland"], "d": [180.0, 400.0], "gap": [90.0, 280.0], "db": -20.0, "how": "R", "what": "Dogs answering each other far off at night"},
	"fox": {"n": 3, "in": {"housing": 0.6, "woods": 1.0, "farmland": 0.6, "graveyard": 0.6}, "h": [23.0, 4.5], "on": ["woods", "housing", "farmland"], "d": [70.0, 200.0], "gap": [110.0, 360.0], "db": -18.0, "how": "R", "what": "A fox's cry in the night"},
	"sheep": {"n": 3, "in": {"farmland": 1.0, "marsh": 0.7}, "h": [5.0, 21.5], "open": 0.5, "on": ["farmland", "marsh"], "d": [35.0, 120.0], "gap": [25.0, 90.0], "db": -17.0, "how": "R", "what": "Sheep in a field"},
	"gull_call": {"n": 2, "in": {"river": 1.0, "docks": 1.0, "shore": 1.0, "old_town": 0.5, "centre": 0.2}, "h": [4.5, 21.5], "water": 400.0, "tip": 320.0, "up": 14.0, "d": [25.0, 90.0], "gap": [20.0, 70.0], "db": -16.0, "how": "R", "what": "Herring gull, one bird"},
	"gull_long": {"n": 3, "in": {"river": 1.0, "docks": 1.0, "shore": 0.8, "old_town": 0.6, "high_street": 0.2}, "h": [4.5, 21.5], "water": 400.0, "tip": 320.0, "up": 12.0, "d": [40.0, 140.0], "gap": [35.0, 120.0], "db": -16.0, "how": "R", "what": "Herring gull, the long call"},
	"duck_takeoff": {"n": 2, "in": {"docks": 0.6, "river": 0.6, "shore": 0.6, "park": 0.2}, "h": [5.5, 20.5], "if": "still", "water": 160.0, "on": ["river", "docks", "shore"], "d": [12.0, 40.0], "gap": [90.0, 300.0], "db": -17.0, "how": "R", "what": "A duck getting up off the water"},
	"blackbird": {"n": 3, "in": {"housing": 1.0, "park": 1.0, "graveyard": 0.8, "woods": 0.6, "school": 0.6}, "h": [4.0, 21.0], "if": "still", "not": "bed_dawn", "hush": 0.5, "up": 8.0, "d": [15.0, 50.0], "gap": [16.0, 55.0], "db": -17.0, "how": "R", "what": "A blackbird's phrase from a roof or tree"},
	"robin": {"n": 3, "in": {"woods": 1.0, "park": 0.8, "graveyard": 0.8, "housing": 0.4}, "h": [5.0, 19.0], "if": "still", "hush": 0.5, "up": 4.0, "d": [10.0, 35.0], "gap": [20.0, 70.0], "db": -20.0, "how": "R", "what": "A robin's phrase"},
	"crow": {"n": 3, "in": {"farmland": 1.0, "woods": 0.8, "graveyard": 0.7, "marsh": 0.3, "park": 0.3}, "h": [5.5, 19.5], "on": ["farmland", "woods", "graveyard"], "up": 10.0, "d": [50.0, 150.0], "gap": [22.0, 80.0], "db": -17.0, "how": "R", "what": "Crows"},
	# water and birds
	"ship_horn": {"n": 2, "in": {"docks": 1.0, "river": 1.0, "shore": 1.0, "marsh": 0.6, "old_town": 0.2}, "on": ["river"], "d": [250.0, 900.0], "gap": [110.0, 320.0], "db": -12.0, "how": "S", "what": "A ship's horn far down the river"},
	"buoy_bell": {"n": 2, "in": {"river": 0.8, "shore": 0.7, "docks": 0.3}, "on": ["river"], "d": [120.0, 300.0], "gap": [50.0, 140.0], "db": -19.0, "how": "S", "what": "Bell buoy rolling"},
	"halyard": {"n": 3, "in": {"docks": 1.0}, "at": "masts", "d": [5.0, 160.0], "unit": 30.0, "gap": [9.0, 30.0], "if": "still", "db": -17.0, "how": "S", "what": "A halyard knocking on its mast"},
	"mooring_creak": {"n": 2, "in": {"docks": 1.0}, "d": [8.0, 25.0], "on": ["river", "docks"], "gap": [18.0, 60.0], "if": "still", "db": -17.0, "how": "K", "what": "Mooring rope taking the strain"},
	"chain": {"in": {"docks": 0.8, "industrial": 0.3}, "h": [7.0, 19.0], "d": [20.0, 60.0], "gap": [50.0, 150.0], "db": -17.0, "how": "S", "what": "Chain running over an edge"},
	"dock_clang": {"n": 2, "in": {"docks": 0.8, "industrial": 0.4}, "h": [6.5, 20.0], "on": ["docks", "industrial"], "d": [120.0, 350.0], "gap": [30.0, 110.0], "db": -15.0, "how": "SK", "what": "Steel dropped far off across the docks"},
	"curlew": {"n": 2, "in": {"marsh": 1.0, "shore": 0.8, "river": 0.3}, "on": ["marsh", "shore", "river"], "d": [80.0, 220.0], "gap": [22.0, 75.0], "db": -14.0, "how": "S", "what": "Curlew"},
	"oystercatcher": {"n": 2, "in": {"marsh": 0.8, "shore": 1.0, "river": 0.5, "docks": 0.3}, "h": [4.5, 22.5], "on": ["shore", "river", "marsh"], "d": [60.0, 180.0], "gap": [25.0, 80.0], "db": -16.0, "how": "S", "what": "Oystercatchers piping"},
	"redshank": {"n": 2, "in": {"marsh": 1.0, "shore": 0.7}, "h": [4.5, 22.0], "on": ["marsh", "shore"], "d": [60.0, 180.0], "gap": [28.0, 90.0], "db": -16.0, "how": "S", "what": "Redshank, the warden of the marsh"},
	"owl": {"n": 2, "in": {"woods": 1.0, "park": 0.7, "graveyard": 0.9, "farmland": 0.4, "housing": 0.2}, "h": [21.0, 4.5], "on": ["woods", "park", "graveyard"], "up": 8.0, "d": [60.0, 200.0], "gap": [28.0, 90.0], "db": -14.0, "how": "S", "what": "Tawny owl"},
	"wood_pigeon": {"n": 2, "in": {"housing": 0.8, "park": 1.0, "woods": 1.0, "graveyard": 1.0, "farmland": 0.6, "school": 0.7, "old_town": 0.4, "stadium": 0.6}, "h": [5.0, 20.0], "up": 7.0, "d": [20.0, 60.0], "gap": [18.0, 60.0], "db": -15.0, "how": "S", "what": "Wood pigeon"},
	"collared_dove": {"n": 2, "in": {"housing": 1.0, "school": 0.6, "old_town": 0.5, "farmland": 0.3, "stadium": 0.6}, "h": [5.0, 20.0], "up": 7.0, "d": [20.0, 60.0], "gap": [25.0, 80.0], "db": -16.0, "how": "S", "what": "Collared dove on an aerial"},
	"cuckoo": {"in": {"woods": 0.6, "farmland": 0.3, "marsh": 0.3}, "h": [5.0, 12.0], "not": "bed_spring_wood", "on": ["woods"], "d": [120.0, 260.0], "gap": [90.0, 260.0], "db": -17.0, "how": "R", "what": "A cuckoo, mornings only"},
	"great_tit": {"n": 2, "in": GREEN, "h": [5.5, 17.0], "up": 5.0, "d": [15.0, 45.0], "gap": [16.0, 55.0], "db": -18.0, "how": "S", "doubt": true, "what": "Great tit's two notes"},
	"chiffchaff": {"n": 2, "in": {"woods": 1.0, "park": 0.6, "graveyard": 0.4}, "h": [5.0, 18.0], "on": ["woods", "park"], "up": 8.0, "d": [20.0, 60.0], "gap": [18.0, 60.0], "db": -19.0, "how": "S", "doubt": true, "what": "Chiffchaff"},
	"woodpecker": {"n": 2, "in": {"woods": 1.0, "park": 0.3}, "h": [6.0, 17.0], "on": ["woods"], "up": 8.0, "d": [60.0, 160.0], "gap": [20.0, 70.0], "db": -13.0, "how": "S", "what": "Woodpecker drumming"},
	"wings": {"in": {"centre": 0.6, "old_town": 0.8, "high_street": 0.5, "station": 0.6, "woods": 0.5}, "h": [6.0, 20.0], "up": 4.0, "d": [6.0, 20.0], "gap": [45.0, 150.0], "if": "still", "db": -15.0, "how": "S", "what": "Pigeons getting up"},
	# roads
	"car_pass": {"n": 3, "in": {"housing": 0.5, "main_road": 0.3, "farmland": 0.3, "old_town": 0.3, "graveyard": 0.3, "stadium": 0.4, "motorway": 0.3}, "at": "road", "d": [20.0, 160.0], "unit": 45.0, "gap": [25.0, 90.0], "if": "still", "db": -17.0, "how": "S", "what": "A car going by one street over"},
	"lorry_pass": {"n": 2, "in": {"industrial": 0.8, "main_road": 0.5, "docks": 0.3, "motorway": 0.9}, "h": [5.0, 21.0], "at": "road", "d": [15.0, 150.0], "unit": 40.0, "gap": [35.0, 110.0], "if": "still", "db": -14.0, "how": "SK", "what": "Lorry with a rattling load"},
	"motorbike_far": {"in": {"housing": 0.8, "main_road": 0.6, "high_street": 0.4, "farmland": 0.4, "motorway": 0.6}, "h": [8.0, 1.0], "on": ["main_road", "housing", "motorway"], "d": [150.0, 300.0], "gap": [90.0, 280.0], "db": -17.0, "how": "S", "what": "Motorbike going up through the gears, streets away"},
	"horn_far": {"n": 2, "in": {"high_street": 0.7, "centre": 0.8, "main_road": 0.8, "old_town": 0.3, "motorway": 0.3}, "h": [7.0, 22.0], "at": "road", "d": [60.0, 220.0], "unit": 110.0, "gap": [40.0, 140.0], "db": -15.0, "how": "S", "what": "Someone else's horn"},
	"car_alarm_far": {"in": {"housing": 0.5, "centre": 0.4, "car_park": 0.6, "retail": 0.4}, "d": [150.0, 300.0], "gap": [240.0, 700.0], "db": -18.0, "how": "S", "what": "Car alarm, far off"},
	"siren_far": {"in": {"housing": 0.5, "high_street": 0.6, "centre": 0.7, "main_road": 0.6, "industrial": 0.4}, "d": [400.0, 700.0], "gap": [200.0, 600.0], "if": "calm", "db": -20.0, "how": "S", "what": "Siren across town (never while the player is wanted)"},
	"bus_brake": {"n": 2, "in": {"centre": 1.0}, "h": [5.5, 23.5], "at": "bus_stop", "d": [5.0, 160.0], "unit": 20.0, "gap": [18.0, 50.0], "db": -13.0, "how": "S", "what": "A bus pulling up: squeal and air (also at real buses in the traffic)"},
	"air_brake": {"n": 2, "in": {"industrial": 0.8, "centre": 0.5, "main_road": 0.3}, "h": [6.0, 21.0], "at": "road", "d": [10.0, 120.0], "unit": 30.0, "gap": [30.0, 100.0], "db": -15.0, "how": "S", "what": "Air brakes"},
	"bus_doors": {"in": {"centre": 0.9}, "h": [5.5, 23.5], "at": "bus_stop", "d": [5.0, 110.0], "unit": 14.0, "gap": [24.0, 70.0], "if": "still", "db": -14.0, "how": "SK", "what": "Bus doors and their bleeps"},
	"bus_pull_away": {"in": {"centre": 1.0}, "h": [5.5, 23.5], "at": "bus_stop", "d": [5.0, 160.0], "unit": 22.0, "gap": [30.0, 80.0], "db": -13.0, "how": "S", "what": "A bus pulling away"},
	"splash_pass": {"in": {"main_road": 1.0, "housing": 0.5, "high_street": 0.6, "centre": 0.6}, "at": "road", "d": [8.0, 70.0], "unit": 18.0, "gap": [10.0, 35.0], "if": "rain", "db": -13.0, "how": "S", "what": "Tyres through standing water (waits for weather)"},
	# houses, gardens, farms, sky
	"gate": {"n": 2, "in": {"housing": 1.0, "graveyard": 0.7, "park": 0.4}, "h": [7.0, 23.0], "d": [10.0, 35.0], "gap": [40.0, 130.0], "if": "still", "db": -16.0, "how": "K", "what": "Garden gate"},
	"house_door": {"n": 2, "in": {"housing": 1.0, "old_town": 0.5}, "h": [6.5, 23.5], "d": [12.0, 40.0], "gap": [35.0, 110.0], "if": "still", "db": -16.0, "how": "K", "what": "Front door"},
	"car_door_far": {"n": 2, "in": {"housing": 0.9, "retail": 1.0, "car_park": 0.9, "station": 0.5, "industrial": 0.4, "stadium": 0.7}, "h": [6.5, 23.5], "d": [15.0, 60.0], "gap": [25.0, 90.0], "if": "still", "db": -15.0, "how": "K", "what": "A car door, and sometimes its alarm bleeping on"},
	"wheelie_bin": {"in": {"housing": 0.7, "old_town": 0.4, "high_street": 0.3}, "h": [6.5, 21.0], "d": [12.0, 40.0], "gap": [90.0, 260.0], "if": "still", "db": -15.0, "how": "SK", "what": "Wheelie bin over the pavement"},
	"football": {"n": 2, "in": {"housing": 0.5, "park": 0.9, "school": 0.8, "stadium": 0.7}, "h": [10.0, 20.0], "if": "dry", "d": [25.0, 60.0], "gap": [35.0, 110.0], "db": -16.0, "how": "SK", "what": "A football against a wall"},
	"shears": {"in": {"housing": 0.6, "graveyard": 0.5}, "h": [9.5, 17.5], "if": "dry", "d": [12.0, 30.0], "gap": [70.0, 200.0], "db": -18.0, "how": "K", "what": "Shears on a hedge"},
	"wind_chime": {"n": 2, "in": {"housing": 0.5}, "d": [10.0, 28.0], "gap": [60.0, 180.0], "if": "still", "db": -20.0, "how": "S", "what": "Wind chimes in a garden"},
	"farm_gate": {"in": {"farmland": 0.8}, "h": [6.0, 20.0], "on": ["farmland"], "d": [50.0, 130.0], "gap": [70.0, 220.0], "db": -17.0, "how": "S", "what": "Metal field gate swinging shut"},
	"plane_high": {"in": {"any": 0.7}, "h": [6.0, 23.0], "up": 900.0, "d": [300.0, 900.0], "gap": [140.0, 420.0], "db": -18.0, "how": "S", "what": "Airliner, very high"},
	"plane_light": {"in": {"farmland": 0.8, "park": 0.6, "housing": 0.5, "woods": 0.6, "marsh": 0.4}, "h": [9.0, 18.0], "up": 300.0, "d": [200.0, 500.0], "gap": [150.0, 420.0], "if": "dry", "db": -18.0, "how": "S", "what": "Light aircraft from Rochester Airport"},
	# industry
	"reverse_beep": {"n": 2, "in": {"industrial": 1.0, "retail": 0.5, "docks": 0.4}, "h": [6.5, 19.0], "at": "works", "d": [15.0, 200.0], "unit": 60.0, "gap": [22.0, 70.0], "db": -18.0, "how": "S", "what": "Reversing beeper"},
	"forklift": {"in": {"industrial": 1.0, "docks": 0.3}, "h": [7.0, 18.5], "at": "works", "d": [10.0, 130.0], "unit": 40.0, "gap": [30.0, 90.0], "db": -16.0, "how": "SK", "what": "Forklift whirring over a threshold"},
	"metal_drop": {"n": 3, "in": {"industrial": 1.0, "docks": 0.4}, "h": [7.0, 18.5], "at": "works", "d": [15.0, 160.0], "unit": 50.0, "gap": [22.0, 80.0], "db": -17.0, "how": "SK", "what": "Metal sheet or bar dropped"},
	"pallet": {"n": 2, "in": {"industrial": 1.0, "retail": 0.4}, "h": [6.5, 18.5], "at": "works", "d": [12.0, 130.0], "unit": 40.0, "gap": [30.0, 100.0], "db": -16.0, "how": "K", "what": "Pallet put down"},
	"hammering": {"n": 2, "in": {"industrial": 0.7, "docks": 0.6, "housing": 0.3, "farmland": 0.2}, "h": [8.5, 17.5], "d": [60.0, 160.0], "gap": [45.0, 150.0], "db": -17.0, "how": "SK", "what": "Hammering, on metal or wood"},
	"grinder": {"n": 2, "in": {"industrial": 0.8, "docks": 0.6}, "h": [8.0, 17.5], "d": [60.0, 160.0], "gap": [45.0, 140.0], "db": -18.0, "how": "S", "what": "Angle grinder"},
	"air_wrench": {"n": 2, "in": {"industrial": 0.7}, "h": [8.0, 18.0], "at": "works", "d": [10.0, 120.0], "unit": 40.0, "gap": [40.0, 120.0], "db": -17.0, "how": "S", "what": "Air wrench in a garage"},
	"roller_door": {"in": {"industrial": 0.7, "docks": 0.2}, "at": "works", "d": [12.0, 130.0], "unit": 40.0, "gap": [100.0, 300.0], "db": -15.0, "how": "SK", "what": "Roller door"},
	# railway (trains are sent by code so that the rails, the train and its doors come in order)
	"train_pass": {"n": 2, "in": {"any": 1.0}, "h": [5.3, 0.6], "at": "rail", "d": [0.0, 260.0], "unit": 32.0, "if": "event", "db": -4.0, "how": "R", "what": "A train going through"},
	"rail_sing": {"in": {"any": 1.0}, "h": [5.3, 0.6], "at": "rail", "d": [0.0, 45.0], "unit": 10.0, "if": "event", "db": -14.0, "how": "S", "what": "The rails singing before it comes"},
	"train_far": {"in": {"housing": 0.7, "marsh": 0.6, "farmland": 0.6, "park": 0.4, "docks": 0.5, "old_town": 0.5}, "h": [22.0, 0.6], "d": [400.0, 600.0], "gap": [90.0, 260.0], "db": -19.0, "how": "S", "what": "A late train, a long way off"},
	"train_horn": {"in": {"station": 0.5, "marsh": 0.4, "farmland": 0.4, "docks": 0.3, "old_town": 0.3}, "h": [6.0, 23.0], "at": "rail", "d": [100.0, 700.0], "unit": 300.0, "gap": [100.0, 300.0], "db": -17.0, "how": "S", "what": "Two-tone train horn"},
	"station_chime": {"in": {"station": 1.0}, "h": [5.5, 23.8], "at": "platform", "d": [0.0, 110.0], "unit": 25.0, "if": "event", "db": -13.0, "how": "S", "what": "Station chime of our own, with no announcement after it"},
	"train_doors": {"in": {"station": 1.0}, "h": [5.5, 23.8], "at": "platform", "d": [0.0, 90.0], "unit": 18.0, "if": "event", "db": -13.0, "how": "SK", "what": "Train doors"},
	# match day
	"stadium_roar": {"n": 2, "in": {"any": 1.0}, "h": [15.0, 16.9], "at": "stadium", "d": [0.0, 1000.0], "unit": 300.0, "gap": [18.0, 60.0], "if": "match", "db": -14.0, "how": "R", "what": "The ground roaring at a chance or a goal"},
	"whistle_ref": {"n": 2, "in": {"any": 1.0}, "h": [15.0, 16.9], "at": "stadium", "d": [0.0, 450.0], "unit": 180.0, "gap": [20.0, 70.0], "if": "match", "db": -19.0, "how": "S", "what": "The referee's whistle"},
	# closed places and weather
	"drip": {"n": 3, "in": {"any": 1.0}, "d": [4.0, 14.0], "gap": [3.0, 11.0], "if": "tunnel", "db": -15.0, "how": "S", "what": "Water dripping in a tunnel or subway"},
	"carpark_squeal": {"n": 2, "in": {"car_park": 1.0}, "h": [7.0, 23.0], "d": [20.0, 45.0], "gap": [20.0, 70.0], "db": -15.0, "how": "S", "what": "Tyres squeaking on a car park's painted floor"},
	"thunder": {"n": 3, "in": {"any": 1.0}, "up": 300.0, "d": [600.0, 1500.0], "gap": [35.0, 110.0], "if": "storm", "db": -9.0, "how": "S", "what": "Thunder (waits for weather)"},
}

## Played by scripts/audio/details.gd and audio_manager.footstep(), not by place: when, and what each is.
const DETAILS := {
	"handbrake_on": {"db": -12.0, "how": "K", "what": "Handbrake ratchet", "when": "handbrake pulled below 3 m/s"},
	"handbrake_off": {"db": -13.0, "how": "K", "what": "Handbrake let down", "when": "handbrake released below 3 m/s"},
	"gear_stick": {"n": 2, "db": -14.0, "how": "K", "what": "Gear stick going home", "when": "every change of gear"},
	"belt_click": {"db": -13.0, "how": "SK", "what": "Seat belt", "when": "1.2 s after getting in a car"},
	"bump": {"n": 3, "db": -8.0, "how": "SK", "what": "Suspension thump", "when": "the car is jolted up or down, louder with the jolt"},
	"joint": {"n": 2, "db": -13.0, "how": "S", "what": "Two axles over an expansion joint", "when": "every 24 m on the motorway and on high bridges"},
	"stone_ping": {"n": 3, "db": -10.0, "how": "S", "what": "Stones under the arches", "when": "driving on gravel, more often with speed"},
	"step_puddle": {"n": 4, "db": -12.0, "how": "SK", "what": "Step in water", "when": "every other step on hard ground in rain (waits for weather)"},
	"step_mud": {"n": 4, "db": -11.0, "how": "SK", "what": "Step in marsh mud", "when": "on foot on the marsh"},
	"step_metal": {"n": 4, "db": -10.0, "how": "SK", "what": "Step on a metal footbridge", "when": "surface metal"},
	"step_shingle": {"n": 4, "db": -10.0, "how": "SK", "what": "Step on shingle", "when": "on foot by the water's edge"},
}


static func files(name: String) -> PackedStringArray:
	var o := PackedStringArray()
	for t in [BEDS, SPOTS, SHOTS, DETAILS]:
		if t.has(name):
			var n := int(t[name].get("n", 1))
			for i in n:
				o.append("pl_" + name + ("_%d" % i if n > 1 else ""))
	return o


static func all_files() -> PackedStringArray:
	var o := PackedStringArray()
	for t in [BEDS, SPOTS, SHOTS, DETAILS]:
		for name in t:
			o.append_array(files(name))
	return o


## Loops, for the loader (audio_manager.gd sets the loop flag on .ogg files by name).
static func is_loop(file: String) -> bool:
	return file.begins_with("pl_bed_")
