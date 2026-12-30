extends SceneTree
## Writes LmSvBanks.fix_feats() (the levels of the High Street under St Margaret's Banks and its yards, and the pavements
## that are part of the models) into the map file of tile -2_0. In the file and not in the game's loading job, because
## the tiles round it read that file too (TileBuilder._bx_tile). After tools/ground/patch_sv_banks.ps1; safe to run twice.
## Then bake the tile and the eight round it with tools/ld_bake.gd.
##   godot --headless --path . --script res://tools/ground/sv_banks_feats.gd
const FILE := "res://data/tiles/t_-2_0.json"

func _init() -> void:
	Terrain.setup()
	var old := FileAccess.get_file_as_string(FILE)
	var data = JSON.parse_string(old)
	var same := text(data) == old.strip_edges()
	var n: int = data.size()
	LmSvBanks.fix_feats("-2_0", data)
	var now := text(data)
	print("FEATS unchanged data gives the same text: ", same, "; ways ", n, " -> ", data.size(), "; changed: ", now != old.strip_edges())
	if not same and now != old.strip_edges():      # (a second run finds the file as it leaves it)
		quit(1)
		return
	if now != old.strip_edges():
		var f := FileAccess.open(FILE, FileAccess.WRITE)
		f.store_string(now + old.substr(old.strip_edges().length()))
		f.close()
	quit()


static func text(v) -> String:
	return JSON.stringify(whole(v), "", false).replace("'", "\\u0027").replace("&", "\\u0026")      # as the map files are written


static func whole(v):
	if v is float and v == floorf(v) and absf(v) < 1e15:
		return int(v)
	if v is float:
		return snappedf(v, 0.01)      # (what the correction adds, in decimetres: read back it is the same number)
	if v is Array:
		return v.map(func(x): return whole(x))
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = whole(v[k])
		return o
	return v