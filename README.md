# Medway Drive

[Roadmap](docs/ROADMAP.md) · [Bridge comparison](docs/COMPARE.md) · [Credits](docs/CREDITS.md)

Version 2.2.0 rebuilds Rochester High Street from the bridge to College Yard and Knights Road in Hoo, and improves the ground, the roads and the traffic. The links below point to the public release.

[Download Medway Drive for Windows](https://github.com/seanmco/medway-drive/releases/latest/download/MedwayDrive.exe) or [browse releases](https://github.com/seanmco/medway-drive/releases).

Explore Rochester, Strood, Chatham, Gillingham, Rainham, Walderslade, Hoo and Grain. Choose a car and starting town, then open the map and search for a street, shop or landmark. Try searching for Robson, or for GFC (Gillingham Fried Chicken), the chicken shop he waits outside.

## Controls

| Key | Action |
| --- | --- |
| W / Up | Accelerate |
| S / Down | Brake. Release and press again to reverse. |
| A and D / Left and Right | Steer |
| Space | Handbrake |
| Hold right mouse and drag | Look around the car |
| C | Change camera |
| M | Open or close the map. Click to route, drag to pan and scroll to zoom. |
| B | Toggle aerial view. Left-drag to pan, right-drag to rotate and tilt, scroll to zoom, N to reset orientation. |
| R | Return to a road |
| E | Get out of the car or into one |
| W A S D, Shift, Space (on foot) | Walk, run, jump |
| J | Start a job |
| P | Phone |
| I | Inventory |
| L | Torch (on foot) |
| H | Horn |
| N | Radio station |
| U | Tuning (free roam) |
| F5 | Save |
| F | Switch graphics quality |
| Esc | Menu |

## Run from source

Open project.godot in Godot 4.8 and run the project. The game includes the processed map. No survey downloads are needed to play. Set the URL in update.cfg to an empty string for an offline development copy. The release build checks for updates at startup and mounts a newer downloaded pack on the next launch.

The game uses survey elevations, mapped footprints and procedural scenery. Building details, shop placement, traffic behaviour and some road gradients are approximations. This is a game, unsuitable for real-world navigation.

## Development

From the project root with Godot 4.8 on PATH, run the following commands.

~~~sh
godot --headless --import
godot --headless --script tools/regression.gd
godot --headless --fixed-fps 20 -- --autotest --drives --sample=1
godot -- --autotest --smoke
~~~

The drive suite covers crossings, hills and roads sampled around each starting town. Use --sample=6 for wider coverage. The graphics check writes screenshots to shots/.

To regenerate the map on Windows, use tools/build-tiles.ps1 with -Pbf pointing to the Kent OSM extract, -Out pointing to a staging data/tiles directory, -Cache for the Environment Agency LIDAR cache and -OsZip for the OS OpenMap Local TQ archive. Copy the generated data into the project, then run godot --headless --script tools/clearance.gd to regenerate the cross-tile road files. The raw downloads are excluded.

For Windows export, install Godot 4.8 export templates and copy windows_debug_x86_64.exe and windows_release_x86_64.exe into tools/export_templates/. The build script expects the WinGet install of Godot. See [release instructions](RELEASING.md) and the [area plan and reference list](docs/AREA_PLAN.md).

## Data and engine credits

- Map data (c) [OpenStreetMap contributors](https://www.openstreetmap.org/copyright). The derived map database in data/ is available under the [Open Database License](https://opendatacommons.org/licenses/odbl/1-0/).
- Contains Environment Agency information (c) Environment Agency and/or database right. Contains OS data (c) Crown copyright and database right 2026. [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/).
- Made with [Godot Engine](https://godotengine.org/license/).
