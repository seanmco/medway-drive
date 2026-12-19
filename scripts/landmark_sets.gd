class_name LandmarkSets
## Registry of the per-area landmark files.

static func skipped(p0: Vector2) -> bool:
	for list in [LmRochester.SKIP, LmChatham.SKIP, LmMaritime.SKIP, LmGillingham.SKIP, LmStrood.SKIP, LmRainham.SKIP, LmBridges.SKIP]:
		for q in list:
			if q.distance_to(p0) < 1.5:
				return true
	return false


static func build(key: String) -> Array:
	var out: Array = []
	out.append_array(LmRochester.build(key))
	out.append_array(LmChatham.build(key))
	out.append_array(LmMaritime.build(key))
	out.append_array(LmGillingham.build(key))
	out.append_array(LmStrood.build(key))
	out.append_array(LmRainham.build(key))
	# bridge dressing is switched on in 1.1.5, once it has been rendered and checked
	#out.append_array(LmBridges.build(key))
	return out
