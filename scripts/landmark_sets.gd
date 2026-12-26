class_name LandmarkSets
## Registry of the per-area landmark files.

static var _near := {}               # 4 m square -> the points of the lists that can be within 1.5 m of a place in it
static var _lock := Mutex.new()      # skipped() is asked by several tile workers, for every building


static func skipped(p0: Vector2) -> bool:
	if LmSvHooKnights.skipped(p0):
		return true
	_lock.lock()
	if _near.is_empty():
		var near := {}
		for list in [LmRochester.SKIP, LmRochA.SKIP, LmRochB.SKIP, LmRochC.SKIP, LmChatham.SKIP, LmMaritime.SKIP, LmGillingham.SKIP, LmStrood.SKIP, LmRainham.SKIP, LmBridges.SKIP, LmSvHooFronts.SKIP, LmSvBlueBoar.SKIP]:
			for q: Vector2 in list:
				for x in range(floori((q.x - 1.6) / 4.0), floori((q.x + 1.6) / 4.0) + 1):
					for z in range(floori((q.y - 1.6) / 4.0), floori((q.y + 1.6) / 4.0) + 1):
						near.get_or_add(Vector2i(x, z), []).append(q)
		_near = near
	var here = _near.get(Vector2i(floori(p0.x / 4.0), floori(p0.y / 4.0)))
	_lock.unlock()
	if here != null:
		for q: Vector2 in here:
			if q.distance_to(p0) < 1.5:
				return true
	return false


static func factories(key: String) -> Array:
	var out: Array = []
	out.append_array(LmRochester.factories(key))
	out.append_array(LmRochA.factories(key))
	out.append_array(LmRochB.factories(key))
	out.append_array(LmRochC.factories(key))
	out.append_array(LmRochD.factories(key))
	out.append_array(LmChatham.factories(key))
	out.append_array(LmMaritime.factories(key))
	out.append_array(LmGillingham.factories(key))
	out.append_array(LmStrood.factories(key))
	out.append_array(LmRainham.factories(key))
	out.append_array(LmSvHooKnights.factories(key))
	out.append_array(LmSvHooFronts.factories(key))
	out.append_array(LmSvBlueBoar.factories(key))
	return out
