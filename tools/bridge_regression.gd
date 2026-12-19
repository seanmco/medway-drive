extends SceneTree

# Adapted from Helium's station test. Exercise the production predicate,
# verify both directions, and fail explicitly even when asserts are disabled.
func _init() -> void:
	Terrain.setup()
	var counts:={7:0,8:0}
	var failures:=0
	var checks:=0
	var records:=0
	for key in LmBridges.DATA:
		for rec in LmBridges.DATA[key]:
			records+=1
			var kind:=int(rec[0])
			if not counts.has(kind): continue
			if rec.size()<7:
				failures+=1
				continue
			var b:=LmBridges._load(rec,false)
			if b==null:
				failures+=1
				continue
			counts[kind]+=1
			var offsets:=[0.0,-76.2,76.2]
			if kind==7: offsets.append_array([-171.6,171.6])
			for offset in offsets:
				var s:float=rec[6]+offset
				var p:=b.at(s)
				checks+=1
				if s<0 or s>b.length or not LmBridges.skip_pier(Vector2(p.x,p.z)):
					failures+=1
					printerr("Unexpected generic pier at ",key," ",p," station ",s)
			var outside:=b.at(float(rec[6])+230.0)
			if LmBridges.skip_pier(Vector2(outside.x,outside.z)): failures+=1
	if counts[7]!=2 or counts[8]!=2 or checks!=16: failures+=1
	# The baked inventory is per way, not per named crossing.
	if records!=FileAccess.get_file_as_string("res://docs/bridges/baked.tsv").strip_edges().split("\n").size():
		failures+=1
	print("BRIDGES records=",records," river paths=",counts," station tests=",checks," failures=",failures)
	quit(1 if failures else 0)

