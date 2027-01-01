extends SceneTree
## Saves half an hour of baking when the kart circuit is laid over 2.7.0 and nothing else has touched tile_builder.gd. The stamp of
## tools/ld_bake.gd covers that whole script, so every tile's bake would count as OLD, although the circuit's lines in it only
## act on ways with highway=kartway. A bake whose own data files are unchanged gets the new stamp; the tiles at the circuit and
## round it (their data did change) stay OLD, for ld_bake.gd to make. If the script is any other than the one this was proved with
## (all 546 tiles baked anew and compared byte for byte), nothing is done and ld_bake.gd bakes everything.
## With other changes in the script as well: when the mend of the circuit is all that was done to it since the tiles were baked,
## give what it was before and what it is now (after.ps1 of the mend does): -- was=<md5> now=<md5>
##   godot --headless --path . --script res://tools/kart_restamp.gd
const WAS := "2cd5185ec4f4ed27347e40174e7fa5ff"      # tile_builder.gd in 2.7.0 and 2.7.1
const FIRST := "890dcec705d009848c4fe6ce2185bb00"    # with the circuit as it was first made (holes at two mouths)
const NOW := "53dd5063c678956275d02407b9379155"      # with the circuit
const CIRCUIT := ["-2_5", "-3_5"]                    # its own tiles: always baked anew
const Baker = preload("res://tools/ld_bake.gd")

func _init() -> void:
	var bakes = TileBuilder.TileBake
	var here := FileAccess.get_md5(bakes.SCRIPTS[0])
	var from := [WAS, FIRST]
	var now := NOW
	for a in OS.get_cmdline_user_args():
		if a.begins_with("was="): from.append(a.substr(4))
		if a.begins_with("now="): now = a.substr(4)
	if here != now or bakes.SCRIPTS.size() != 3:
		print("RESTAMP tile_builder.gd has other changes as well (", here, "): nothing done, all tiles need ld_bake.gd")
		quit()
		return
	var old := from.map(func(w: String) -> String: return (w + FileAccess.get_md5(bakes.SCRIPTS[1]) + FileAccess.get_md5(bakes.SCRIPTS[2])).md5_text())
	var done := 0
	var left := 0
	for f in DirAccess.get_files_at("res://data/terrain"):
		if not f.begins_with("b_") or not f.ends_with(".bin"): continue
		var k := f.get_basename().substr(2)
		var path := "res://data/terrain/" + f
		var d: Dictionary = bakes.unpack(FileAccess.get_file_as_bytes(path))
		if not k in CIRCUIT and d.get("stamp", "") in old and d.get("format", 0) == bakes.FORMAT and d.get("files", "") == Baker.source(k):
			d["stamp"] = bakes.stamp()
			var out := FileAccess.open(path, FileAccess.WRITE)
			out.store_buffer(bakes.pack(d))
			out.close()
			done += 1
		elif not bakes.fits(d) or d.get("files", "") != Baker.source(k): left += 1
	print("RESTAMP ", done, " tiles stamped, ", left, " left to bake")
	quit()