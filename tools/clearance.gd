extends SceneTree
# Write foreign lane samples near tile seams for collision clearance. The margin is wide because a building
# stored in one tile can reach far into the next (one at Castle Road, Chatham, reaches 80 m), and it must
# still be cut back from the neighbour's roads.
func _init():
	var lanes := {}
	for key in JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/index.json")):
		var path := "res://data/tiles/t_%s.json" % key
		if not FileAccess.file_exists(path): continue
		for f in JSON.parse_string(FileAccess.get_file_as_string(path)):
			var hw: String = f.t.get("highway","")
			if not TileBuilder.ROAD.has(hw) or not f.has("e") or f.t.has("tunnel"): continue
			if hw == "kartway": continue      # (each tile holds its own share of the circuit, seam and all)
			var st: Array = TileBuilder.ROAD[hw]
			var w: float = st[0]
			var n := int(f.t.get("lanes","0"))
			if n>0 and st[2]: w=maxf(w*0.7,n*3.4+1.0)
			if hw=="service" and f.t.get("service","") in ["driveway","parking_aisle"]: w=3.2
			for i in range(1,f.e.size()):
				var a := Vector2(f.p[2*i-2],f.p[2*i-1])*0.1
				var b := Vector2(f.p[2*i],f.p[2*i+1])*0.1
				var mid := (a+b)*0.5
				var home := Vector2i((mid/1000).floor())
				for x in range(home.x-1,home.x+2):
					for y in range(home.y-1,home.y+2):
						var dest := "%d_%d"%[x,y]
						if dest==key: continue
						if not Rect2(x*1000,y*1000,1000,1000).grow(250).has_point(mid): continue
						if not lanes.has(dest): lanes[dest]=PackedFloat32Array()
						lanes[dest].append_array(PackedFloat32Array([a.x,a.y,b.x,b.y,f.e[i-1]*0.1,f.e[i]*0.1,w*0.5]))
	for key in lanes:
		var file := FileAccess.open("res://data/terrain/lanes_%s.bin"%key,FileAccess.WRITE)
		file.store_buffer(lanes[key].to_byte_array())
	print("Neighbour lane files ",lanes.size())
	quit()
