# 1.1.4.5 development review

[Bridge and landmark inventory](bridges/INVENTORY.md) covers 628 mapped bridge ways, including 518 entries with baked visual detail, plus the per-area landmark calls. The 390 ways flagged by the original survey are a triage list. It includes intersections with steps, paths and proposed roads. No claim of 390 distinct faults or individually verified matches is warranted. Run tools/bridge-report.ps1 to regenerate the inventory.

## Visual checks

Run the [camera list](bridges/views115.json) with the instructions in the handoff. The notes below distinguish the initial visual pass from changes made in response.

| Camera | Reference | Review |
|---|---|---|
| medway, river_low | [River crossing photograph](https://mobile.x.com/iantokelove/status/1787896945970647136) | The M2 road decks and HS1 V supports span open water. The initial render had crowded approach piers. Generic supports are now suppressed near main and anchor piers. The concrete still needs more tonal variation. |
| rochester, arches | [Rochester bridge group](https://www.theconstructionindex.co.uk/news/view/rochester-refurb-1) | Three pale green arches, stone piers and a separate rail crossing. Extra supports under the spans prompted a second exclusion along the old and rail axes. Verify the newer carriageway separately. |
| avenue, underpass | [A2 New Road Avenue](https://www.geograph.org.uk/photo/7220333) | The deck has a cream edge. At Railway Street the original footway followed terrain. Its new 21.6 m deck and interpolated approaches are estimates based on adjoining road data. Check both end joins. |
| split, east | [Chatham bypass photograph](https://www.geograph.org.uk/photo/1382955) | Two carriageways and yellow edge lines. The first aerial view exposed grass through the asphalt. A terrain mask now follows this corridor. The planted divider and painted warnings remain incomplete. |
| watling | [Watling Street housing](https://www.zoopla.co.uk/for-sale/details/62880563/) | Broad road and pitched roofs. The render showed tree trunks in lanes, now filtered using measured ground height and lane width. Bay windows and front gardens remain generic. |
| priestfields | [Priestfields house](https://www.rightmove.co.uk/properties/173447513) | Detached houses and mature trees. The property photo is a typology reference only. Individually matching plots, gardens and driveways needs further evidence. |

The imagery is for visual reference only. The project uses generated geometry. See [the prior reference audit](REFERENCE_AUDIT.md) and [the original plan](AREA_PLAN.md) for sources. The game has no satellite texture layer.
## 1.1.4.5 Windows captures

| Captured view | Result and next check |
|---|---|
| [M2 and HS1 from the river](compare/1145/lm_river_low.png) | Open central span and V supports visible. The approaches still look dense. Check actual span spacing and vary the concrete finish. |
| [Old Bridge elevation](compare/1145/lm_arches.png) | Three trusses visible. Check the remaining thinner columns against the rear bridges before removing them. |
| [Railway Street underpass](compare/1145/lm_underpass.png) | Clear road beneath New Road Avenue. The abrupt banks and the green edge on the left need another pass. |
| [New Road split](compare/1145/lm_a2_split.png) | The large triangular intrusions are gone from the A2. Narrow seams remain by the divider and the nearby curved branch still has visual gaps. |
| [New Road east](compare/1145/lm_a2_east.png) | Continuous carriageway at the former tile failure. Review the grass against the right pavement and missing junction detail. |
| [Watling Street](compare/1145/lm_watling_clean.png) | The trunks in the traffic lanes were removed. Remaining trees sit mostly on the verge. Check the thin centre strip and sparse front gardens. |


