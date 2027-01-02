class_name LandmarkSets
## Registry of the per-area landmark files.

const Airfield = preload("res://scripts/airfield.gd")     # Rochester Airport
static var _near := {}               # 4 m square -> the points of the lists that can be within 1.5 m of a place in it
static var _lock := Mutex.new()      # skipped() is asked by several tile workers, for every building


static func skipped(p0: Vector2) -> bool:
	if LmSvHooKnights.skipped(p0):
		return true
	_lock.lock()
	if _near.is_empty():
		var near := {}
		for list in [Airfield.SKIP, LmSvCanterburyStreet.SKIP, LmSvCanterburyMid.SKIP, LmSvCanterburyTop.SKIP, LmRochester.SKIP, LmRochA.SKIP, LmRochB.SKIP, LmRochC.SKIP, LmSvRochWest.SKIP, LmSvRochWest2.SKIP, LmSvRochEast.SKIP, LmSvRochEast2.SKIP, LmSvBanks.SKIP, LmSvBanks2.SKIP,
			FuelStations.skips(), LmChatham.SKIP, LmSvChathamFront.SKIP, LmSvChathamBrook.SKIP, LmMaritime.SKIP, LmGillingham.SKIP, LmStrood.SKIP, LmSvTunnelWest.SKIP, LmRainham.SKIP, LmBridges.SKIP, LmSvHooFronts.SKIP, LmSvBlueBoar.SKIP, LmSvGrainVillage.SKIP, LmSvGrainHomes.SKIP, LmSvGrainCoast.SKIP, LmSvGrainWorks.SKIP]:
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
	out.append_array(Airfield.factories(key))
	out.append_array(LmRochA.factories(key))
	out.append_array(LmRochD.factories(key))
	out.append_array(LmSvRochWest.factories(key))
	out.append_array(LmSvRochWest2.factories(key))
	out.append_array(LmSvRochEast.factories(key))
	out.append_array(LmSvRochEast2.factories(key))
	out.append_array(LmSvBanks.factories(key))
	out.append_array(LmSvBanks2.factories(key))
	out.append_array(FuelStations.factories(key))
	out.append_array(LmChatham.factories(key))
	out.append_array(LmSvChathamFront.factories(key))
	out.append_array(LmSvChathamBrook.factories(key))
	out.append_array(LmMaritime.factories(key))
	out.append_array(LmGillingham.factories(key))
	out.append_array(LmStrood.factories(key))
	out.append_array(LmSvTunnelWest.factories(key))
	out.append_array(LmRainham.factories(key))
	out.append_array(LmSvCanterburyStreet.factories(key))
	out.append_array(LmSvCanterburyMid.factories(key))
	out.append_array(LmSvCanterburyTop.factories(key))
	out.append_array(LmSvHooKnights.factories(key))
	out.append_array(LmSvHooFronts.factories(key))
	out.append_array(LmSvBlueBoar.factories(key))
	out.append_array(LmSvGrainVillage.factories(key))
	out.append_array(LmSvGrainHomes.factories(key))
	out.append_array(LmSvGrainCoast.factories(key))
	out.append_array(LmSvGrainWorks.factories(key))
	return out


## Lanterns on the fronts and in the yards of the High Street, Rochester Bridge to Chatham, in the shape of tile_builder's heads.
static func lamp_heads(key: String) -> Array:
	return LmRochC.lamp_heads(key) + Airfield.lamp_heads(key) \
		+ FuelStations.lamp_heads(key) \
		+ LmSvRochWest2.lamp_heads(key) \
		+ LmSvRochEast.lamp_heads(key) \
		+ LmSvRochEast2.lamp_heads(key) \
		+ LmSvBanks.lamp_heads(key) \
		+ LmSvBanks2.lamp_heads(key) \
		+ load("res://scripts/lm_strood_platform.gd").lamp_heads(key)
