# Driving evidence

## Windows checkpoint 1.1.4.5

Eight targeted reruns after fixes. These do not constitute a complete rerun. The temporary wait measures real time while physics is accelerated.

```text
TEST drive medway_tunnel: PASS top speed 54 mph in 52.9 s, height -12.0..7.3 m, steepest 14%, biggest drop in one step 0.03 m
TEST drive west_tunnel: PASS top speed 53 mph in 52.6 s, height -12.4..6.9 m, steepest 20%, biggest drop in one step 0.04 m
TEST drive m2_viaduct: PASS top speed 68 mph in 47.7 s, height 35.2..39.9 m, steepest 5%, biggest drop in one step 0.03 m
TEST drive rochester_bridge: PASS top speed 52 mph in 26.5 s, height 3.3..12.0 m, steepest 27%, biggest drop in one step 0.04 m
TEST drive strood_rail_road_bridge: PASS top speed 53 mph in 25.5 s, height 3.3..11.8 m, steepest 25%, biggest drop in one step 0.04 m
TEST drive Pier approach: PASS top speed 53 mph in 24.4 s, height -10.6..6.7 m, steepest 9%, biggest drop in one step 0.03 m
STREAM waited 2322 ms at (-7.294123, 10.98118, 1204.112)
TEST drive New Road east: PASS top speed 52 mph in 99.7 s, height 8.6..26.4 m, steepest 23%, biggest drop in one step 0.03 m
TEST drive New Road west: PASS top speed 53 mph in 98.2 s, height 8.4..26.4 m, steepest 36%, biggest drop in one step 0.03 m
TEST drive-through summary: 8 of 8 passed
```

## Earlier development baseline

Full seed 1105 sample before fixing the two failures. Some sampled edges repeat. Reuse the seed for a like-for-like check. The fixed Pier approach has since been added alongside the random sample.

```text
TEST drive medway_tunnel: PASS top speed 54 mph in 52.9 s, height -12.0..7.3 m, steepest 14%, biggest drop in one step 0.03 m
TEST drive west_tunnel: PASS top speed 53 mph in 52.6 s, height -12.4..6.9 m, steepest 20%, biggest drop in one step 0.04 m
TEST drive m2_viaduct: PASS top speed 68 mph in 47.7 s, height 35.2..39.9 m, steepest 5%, biggest drop in one step 0.03 m
TEST drive rochester_bridge: PASS top speed 52 mph in 26.5 s, height 3.3..12.0 m, steepest 27%, biggest drop in one step 0.04 m
TEST drive strood_rail_road_bridge: PASS top speed 53 mph in 25.5 s, height 3.3..11.8 m, steepest 25%, biggest drop in one step 0.04 m
TEST drive New Road east: FAIL fell at (35.97684, 0.954389, 1211.152) top speed 60 mph in 91.0 s, height 1.0..26.4 m, steepest 63%, biggest drop in one step 0.12 m
TEST drive New Road west: PASS top speed 53 mph in 98.7 s, height 8.4..26.4 m, steepest 37%, biggest drop in one step 0.04 m
TEST drive Bicknor Lane: PASS top speed 34 mph in 82.6 s, height 116.2..121.1 m, steepest 8%, biggest drop in one step 0.03 m
TEST drive Bimbury Lane: PASS top speed 34 mph in 112.4 s, height 133.8..157.3 m, steepest 7%, biggest drop in one step 0.03 m
TEST drive Luton High Street: PASS top speed 38 mph in 24.6 s, height 21.3..30.1 m, steepest 13%, biggest drop in one step 0.03 m
TEST drive hill Scotby Avenue: PASS top speed 34 mph in 49.4 s, height 71.0..109.1 m, steepest 32%, biggest drop in one step 0.03 m
TEST drive hill Prince Charles Avenue: PASS top speed 44 mph in 29.2 s, height 70.9..109.1 m, steepest 34%, biggest drop in one step 0.03 m
TEST drive hill Sturla Road: PASS top speed 34 mph in 30.7 s, height 18.3..59.5 m, steepest 43%, biggest drop in one step 0.03 m
TEST drive hill Shorts Way: PASS top speed 44 mph in 44.2 s, height 8.2..49.0 m, steepest 27%, biggest drop in one step 0.03 m
TEST drive hill Brewers Road: PASS top speed 46 mph in 73.4 s, height 100.1..119.2 m, steepest 31%, biggest drop in one step 0.05 m
TEST drive hill Chalk Pit Hill: PASS top speed 34 mph in 20.0 s, height 32.6..54.8 m, steepest 38%, biggest drop in one step 0.03 m
TEST drive Rochester Priestfields 0: PASS top speed 35 mph in 15.6 s, height 58.7..63.3 m, steepest 12%, biggest drop in one step 0.03 m
TEST drive Rochester Roebuck Road 1: PASS top speed 34 mph in 23.1 s, height 28.9..31.1 m, steepest 8%, biggest drop in one step 0.03 m
TEST drive Rochester Rochester Avenue 2: PASS top speed 34 mph in 31.9 s, height 18.0..25.6 m, steepest 10%, biggest drop in one step 0.03 m
TEST drive Rochester A2 Watling Street 3: PASS top speed 51 mph in 10.2 s, height 38.5..44.9 m, steepest 11%, biggest drop in one step 0.03 m
TEST drive Rochester Clive Road 4: PASS top speed 34 mph in 12.8 s, height 36.8..46.6 m, steepest 10%, biggest drop in one step 0.03 m
TEST drive Rochester Gordon Road 5: PASS top speed 34 mph in 14.2 s, height 33.8..37.3 m, steepest 3%, biggest drop in one step 0.03 m
TEST drive Strood Love Lane 0: PASS top speed 34 mph in 19.5 s, height 16.3..19.6 m, steepest 21%, biggest drop in one step 0.03 m
TEST drive Strood Common Creek Wharf 1: PASS top speed 30 mph in 15.7 s, height 6.0..6.8 m, steepest 3%, biggest drop in one step 0.03 m
TEST drive Strood Esplanade 2: PASS top speed 43 mph in 9.2 s, height 4.4..5.3 m, steepest 2%, biggest drop in one step 0.03 m
TEST drive Strood Grasmere Grove 3: PASS top speed 34 mph in 14.3 s, height 32.5..38.4 m, steepest 11%, biggest drop in one step 0.03 m
TEST drive Strood Hilltop Road 4: PASS top speed 34 mph in 23.8 s, height 44.7..47.4 m, steepest 8%, biggest drop in one step 0.03 m
TEST drive Strood Columbine Road 5: PASS top speed 34 mph in 18.1 s, height 52.4..62.9 m, steepest 14%, biggest drop in one step 0.03 m
TEST drive Chatham Pagitt Street 0: PASS top speed 34 mph in 29.1 s, height 38.5..60.7 m, steepest 22%, biggest drop in one step 0.03 m
TEST drive Chatham Theodore Place 1: PASS top speed 31 mph in 20.2 s, height 37.8..41.2 m, steepest 8%, biggest drop in one step 0.03 m
TEST drive Chatham Albert Road 2: PASS top speed 34 mph in 11.5 s, height 36.0..39.9 m, steepest 38%, biggest drop in one step 0.03 m
TEST drive Chatham Pagitt Street 3: PASS top speed 34 mph in 11.1 s, height 61.5..67.4 m, steepest 13%, biggest drop in one step 0.03 m
TEST drive Chatham Park Crescent 4: PASS top speed 34 mph in 22.8 s, height 85.1..92.7 m, steepest 7%, biggest drop in one step 0.03 m
TEST drive Chatham Beaconsfield Road 5: PASS top speed 34 mph in 13.9 s, height 51.5..60.0 m, steepest 9%, biggest drop in one step 0.03 m
TEST drive Gillingham A289 Pier Road 0: FAIL stalled at (406.9185, -2.468543, -1113.358) top speed 53 mph in 22.1 s, height -2.6..6.7 m, steepest 6%, biggest drop in one step 0.03 m
TEST drive Gillingham A289 Pier Road 1: PASS top speed 53 mph in 19.5 s, height 5.0..6.8 m, steepest 2%, biggest drop in one step 0.03 m
TEST drive Gillingham Priestfield Road 2: PASS top speed 34 mph in 14.7 s, height 32.8..36.3 m, steepest 10%, biggest drop in one step 0.03 m
TEST drive Gillingham Castlemaine Avenue 3: PASS top speed 34 mph in 13.2 s, height 13.7..15.7 m, steepest 4%, biggest drop in one step 0.03 m
TEST drive Gillingham Luton Road 4: PASS top speed 43 mph in 11.4 s, height 15.5..17.9 m, steepest 3%, biggest drop in one step 0.03 m
TEST drive Gillingham King Street 5: PASS top speed 34 mph in 17.0 s, height 32.3..34.1 m, steepest 3%, biggest drop in one step 0.03 m
TEST drive Rainham Beacon Close 0: PASS top speed 34 mph in 10.4 s, height 75.0..75.8 m, steepest 2%, biggest drop in one step 0.03 m
TEST drive Rainham Woodpecker Glade 1: PASS top speed 33 mph in 16.7 s, height 94.8..97.4 m, steepest 5%, biggest drop in one step 0.03 m
TEST drive Rainham  2: PASS top speed 28 mph in 17.0 s, height 29.6..32.2 m, steepest 7%, biggest drop in one step 0.03 m
TEST drive Rainham B2004 Lower Rainham Road 3: PASS top speed 43 mph in 11.2 s, height 9.3..11.3 m, steepest 3%, biggest drop in one step 0.03 m
TEST drive Rainham William Street 4: PASS top speed 34 mph in 11.8 s, height 19.4..20.7 m, steepest 3%, biggest drop in one step 0.03 m
TEST drive Rainham Bendon Way 5: PASS top speed 34 mph in 12.3 s, height 76.1..81.1 m, steepest 4%, biggest drop in one step 0.03 m
TEST drive Walderslade  0: PASS top speed 52 mph in 11.6 s, height 158.8..165.9 m, steepest 8%, biggest drop in one step 0.03 m
TEST drive Walderslade Watson Avenue 1: PASS top speed 34 mph in 22.9 s, height 104.5..119.9 m, steepest 20%, biggest drop in one step 0.03 m
TEST drive Walderslade Walderslade Woods 2: PASS top speed 44 mph in 20.1 s, height 171.2..178.7 m, steepest 7%, biggest drop in one step 0.03 m
TEST drive Walderslade Madden Avenue 3: PASS top speed 34 mph in 21.2 s, height 98.9..104.6 m, steepest 8%, biggest drop in one step 0.03 m
TEST drive Walderslade  4: PASS top speed 34 mph in 54.3 s, height 118.6..157.0 m, steepest 21%, biggest drop in one step 0.03 m
TEST drive Walderslade  5: PASS top speed 52 mph in 8.9 s, height 146.1..154.0 m, steepest 7%, biggest drop in one step 0.03 m
TEST drive Hoo St Werburgh Miskin Road 0: PASS top speed 34 mph in 36.3 s, height 19.9..25.6 m, steepest 8%, biggest drop in one step 0.03 m
TEST drive Hoo St Werburgh Ratcliffe Highway 1: PASS top speed 34 mph in 32.5 s, height 49.1..63.8 m, steepest 20%, biggest drop in one step 0.03 m
TEST drive Hoo St Werburgh Jacobs Lane 2: PASS top speed 34 mph in 23.0 s, height 8.3..19.5 m, steepest 6%, biggest drop in one step 0.03 m
TEST drive Hoo St Werburgh Ratcliffe Highway 3: PASS top speed 34 mph in 12.0 s, height 58.9..61.9 m, steepest 3%, biggest drop in one step 0.03 m
TEST drive Hoo St Werburgh Main Road Hoo 4: PASS top speed 42 mph in 14.1 s, height 19.8..20.8 m, steepest 5%, biggest drop in one step 0.03 m
TEST drive Hoo St Werburgh Church Farm Close 5: PASS top speed 26 mph in 17.3 s, height 10.3..13.3 m, steepest 7%, biggest drop in one step 0.03 m
TEST drive Isle of Grain West Lane 0: PASS top speed 34 mph in 28.1 s, height 9.3..12.1 m, steepest 3%, biggest drop in one step 0.03 m
TEST drive Isle of Grain Chapel Road 1: PASS top speed 34 mph in 10.1 s, height 12.2..13.0 m, steepest 2%, biggest drop in one step 0.03 m
TEST drive Isle of Grain Chapel Road 2: PASS top speed 34 mph in 10.1 s, height 12.2..13.0 m, steepest 2%, biggest drop in one step 0.03 m
TEST drive Isle of Grain Chapel Road 3: PASS top speed 34 mph in 10.1 s, height 12.2..13.0 m, steepest 2%, biggest drop in one step 0.03 m
TEST drive Isle of Grain West Lane 4: PASS top speed 34 mph in 28.1 s, height 9.3..12.1 m, steepest 3%, biggest drop in one step 0.03 m
TEST drive-through summary: 61 of 63 passed
```
