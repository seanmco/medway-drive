# Tested areas, by release

Each release drives streets no earlier release tested (`--drives --sample=N --seed=<seed>`; a new seed picks new
roads around every town) and compares screenshots of them with the real street by eye. This file is the record.

| Release | Seed | Roads driven | Compared with the real street |
|---|---|---|---|
| 1.1.3 | 1101 | Bridges, tunnels, viaduct, hills; New Road (A2) four stretches; two sampled roads per town | Not done |
| 1.1.4 | 1101 | Same fixed set (the baseline), plus Canterbury Street and Chaucer Road, Gillingham | Landmarks only (see `docs/compare/`) |
| 1.1.4.5 | 1105 | [Initial full run and checkpoint retests](bridges/DRIVES_1145.md). Initial 61/63. Both failures passed on targeted rerun, 8/8. | [Bridge and street views](COMPARE.md), including Priestfields and Watling Street. The other sampled streets still need references. |
| 1.1.5 | 1105 | Full suite on the merged code: 64 of 64 passed. New streets: York Avenue, Windmill Road and Marlborough Road (12 of 12 passed). Benchmark: M2 worst frame 49 ms, Rochester 46 ms, none over 100 ms. Turning circle: hatchback 11.4 m forwards, 11.3 m in reverse. | York Avenue, Windmill Road, Marlborough Road, May Road, Vicarage Road against Street View by eye ([sheet](compare/me7_york_avenue.jpg)); bridges ([sheet](compare/bridges_115.jpg)). York Avenue's own camera spots landed on roofs and need redoing. |

| 1.1.6 | 1106 | Full suite with raised bridges, new landmarks and road masks: 64 of 64 passed (first run 63 of 64: Castle Road, Chatham, blocked by a building from the next tile; fixed and re-driven). Benchmark: M2 worst 50 ms, Rochester 46 ms, none over 100 ms. | Every town's landmarks against photos ([sheets](compare/)); raised bridges ([sheet](compare/low_bridges_raised.jpg)). |

| 1.1.7 | 1107 | New sample: 64 of 64 passed (first run 63 of 64: a parked car on a bend in Laburnum Road, Rochester; fixed, re-run clean). Benchmark: M2 worst 50 ms, Rochester 44 ms; Rochester peak triangles down from 4.3 to 2.5 million. Start-up about 10 to 13 s (was 25). | Junctions after the lighter road surfaces; raised bridges with their decoration ([sheet](compare/r117.jpg)). |

| 1.1.8 | 1108 | New sample: 65 of 65 passed first time, spawn 3.9 s. New streets include Westmount Avenue, Cedar Road, Carton Close, Sir Thomas Longley Road (Rochester); Gordon Terrace, Berwick Way, Hawthorn Road, Cobb Close (Strood); Ethelbert Road, Lester Road, Trinity Road, St Margaret's Banks, Brompton Hill (Chatham); Samuels Tower, Knight Avenue, Court Lodge Road, South Side Three Road (Gillingham); Charlotte Drive, Tanker Hill, Mierscourt Close, Bettescombe Road (Rainham); Robin Hood Lane, Snodhurst Avenue, Dargets Road, Myrtle Crescent, Ashmead Close (Walderslade); Vicarage Lane, Baryntyne Crescent, Trubridge Road (Hoo); B2001 Grain Road, St James Road (Grain). Benchmark: M2 worst 47 ms, Rochester 49 ms, none over 100 ms, peak 1,170 draw calls, 955 MB video memory. Turning circles: civic 11.4/11.3 m, wedge and GT 12.7/12.6 m. | Not yet: the new streets still need Street View comparison by eye. |

Seeds for later releases: 1.2.0 uses 1200, 1.3.0 uses 1300, and so on, so the sets do not repeat.
