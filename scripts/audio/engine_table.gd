extends RefCounted
## Which engine every car style has (2.9.0). A name: its own recorded engine, assets/audio/engines/<name>*.res, played by
## engine_live.gd. SYNTH: still the computer-made loops of synth.gd (PROFILES), exactly as before. Every style of CarModel and
## the bus stands here; one that does not is a fault (tools/engine_families_test.gd). To add one: bake its files
## (tools/engine_loops_bake.gd) and put its name here. Karts and boats have no style here and keep their sound.
## Back to the 2.8.0 sound for one style: write SYNTH in place of its name, e.g. "wedge": SYNTH, and nothing else.
## The bus is traffic only (CarModel.TRAFFIC_ONLY): it has just its road loop, bus_road.res.

const SYNTH := ""
const STYLES := {
	"hatch": "hatch", "civic": "civic", "fiesta": "fiesta", "golf": "golf", "wedge": "wedge",
	"gt": "gt", "van": "van", "suv": "suv", "estate": "estate", "hothatch": "hothatch",
	"coupe": "coupe", "saloon": "saloon", "pickup": "pickup", "city": "city", "tuner": "tuner",
	"mini": "mini", "smallvan": "smallvan", "executive": "executive", "police": "police", "bus": "bus",
}
## Styles whose turbo has sounds of its own: fx_whistle_<style>, fx_blow_off_<style> in assets/audio.
const OWN_TURBO := ["tuner"]
const DIR := "res://assets/audio/engines/"


## The engine of a style, or SYNTH.
static func engine(style: String) -> String:
	if not STYLES.has(style):
		push_error("engine_table.gd: no engine named for the style '%s'" % style)
		return SYNTH
	return STYLES[style]


## The player's loops. low: one layer (the Low preset), else two (exhaust, engine bay).
static func file(engine_name: String, low: bool) -> String:
	return DIR + engine_name + ("_low.res" if low else ".res")


## The single loop traffic plays.
static func road_file(engine_name: String) -> String:
	return DIR + engine_name + "_road.res"
