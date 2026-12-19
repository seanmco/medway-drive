# Tested areas, by release

Each release drives streets no earlier release tested (`--drives --sample=N --seed=<seed>`; a new seed picks new
roads around every town) and compares screenshots of them with the real street by eye. This file is the record.

| Release | Seed | Roads driven | Compared with the real street |
|---|---|---|---|
| 1.1.3 | 1101 | Bridges, tunnels, viaduct, hills; New Road (A2) four stretches; two sampled roads per town | Not done |
| 1.1.4 | 1101 | Same fixed set (the baseline), plus Canterbury Street and Chaucer Road, Gillingham | Landmarks only (see `docs/compare/`) |
| 1.1.5 | 1105 | New sample: to be filled in from the test log | To be filled in |

Seeds for later releases: 1.2.0 uses 1200, 1.3.0 uses 1300, and so on, so the sets do not repeat.
