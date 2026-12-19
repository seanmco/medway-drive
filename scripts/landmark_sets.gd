class_name LandmarkSets
## Registry of the per-area landmark files.

static func skipped(p0: Vector2) -> bool:
	for list in [LmRochester.SKIP, LmChatham.SKIP, LmMaritime.SKIP, LmGillingham.SKIP, LmStrood.SKIP, LmRainham.SKIP, LmBridges.SKIP]:
		for q in list:
			if q.distance_to(p0) < 1.5:
				return true
	return false


static func factories(key: String) -> Array:
	var out: Array = []
	out.append_array(LmRochester.factories(key))
	out.append_array(LmChatham.factories(key))
	out.append_array(LmMaritime.factories(key))
	out.append_array(LmGillingham.factories(key))
	out.append_array(LmStrood.factories(key))
	out.append_array(LmRainham.factories(key))
	return out
