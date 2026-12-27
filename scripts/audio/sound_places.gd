extends RefCounted
## What kind of place is this? Answers the seven questions the game's sound asks (ambience.gd, audio_manager.gd) from
## data/terrain/sound.bin, which tools/sound_places_bake.gd works out from the map: how big the roads near a point are,
## how far the river is, how marshy it is, where the pubs and railway bridges are, and what lies underfoot.
## Every answer is a look-up in a grid: 40 m squares for the first three (read between squares, so levels change
## smoothly), 2 m squares for the ground, which are read from the file one 1 km tile at a time (KEEP tiles are kept).

const FILE := "res://data/terrain/sound.bin"
const MAGIC := 0x31444e53      # "SND1"
const TILE := 1000.0
const N := 500                 # ground squares a side of a tile
const KEEP := 6
const POCKET := 1000.0         # rooms (scripts/interiors.gd) lie above this
const SOFT := 2.5              # m over or under the ground: a deck, a roof or a subway, never the grass beside it

## The kinds of ground in the file.
enum {ASPHALT, PAVEMENT, GRASS, GRAVEL, COBBLE, WOOD, METAL, BLOCK}
const TYRE := ["asphalt", "asphalt", "grass", "gravel", "cobble", "asphalt", "asphalt", "block"]
const FOOT := ["pavement", "pavement", "grass", "gravel", "pavement", "wood", "metal", "pavement"]
const ROOM_FLOOR := {"havisham": "wood"}      # the other rooms have hard floors

var ok := false
var game: Node = null
var x0 := 0.0
var z0 := 0.0
var cell := 40.0
var w := 0
var h := 0
var pubs := PackedVector3Array()
var bridges := PackedVector3Array()
var source := ""
var loads := 0                 # tiles read so far (tests)
var sync := false              # read a tile at once instead of on a worker (tests and tools)

var _road := PackedByteArray()
var _water := PackedByteArray()
var _marsh := PackedByteArray()
var _index := {}               # Vector2i -> Vector2i(offset, bytes)
var _tiles := {}               # Vector2i -> ground squares, oldest first
var _task := -1                # the worker reading a tile, which tile, and where it puts it
var _task_key := Vector2i.ZERO
var _task_out: Array = []
var _last := ASPHALT           # the last answer: given again while a tile is being read


## Read the file and answer for this AudioManager from now on. Without the file everything stays as it was.
func setup(audio: Node, g: Node) -> bool:
	game = g
	if not open(FILE):
		return false
	audio.ambience.road_probe = road
	audio.ambience.water_probe = water
	audio.ambience.marsh_probe = marsh
	audio.surface_probe = tyre_surface
	audio.foot_surface_probe = foot_surface
	for p in pubs:
		audio.ambience.add_pub(p)
	for i in range(0, bridges.size() - 1, 2):
		audio.ambience.add_rail_bridge(bridges[i], bridges[i + 1])
	return true


func open(path: String) -> bool:
	ok = false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 16 or f.get_32() != MAGIC:
		return false
	var head = bytes_to_var(f.get_buffer(f.get_32()))
	if not (head is Dictionary):
		return false
	x0 = head.x0
	z0 = head.z0
	cell = head.cell
	w = head.w
	h = head.h
	pubs = head.pubs
	bridges = head.bridges
	source = head.source
	_index = head.index
	var all := f.get_buffer(head.grids).decompress(w * h * 3, FileAccess.COMPRESSION_ZSTD)
	if all.size() != w * h * 3:
		return false
	_road = all.slice(0, w * h)
	_water = all.slice(w * h, w * h * 2)
	_marsh = all.slice(w * h * 2)
	ok = true
	return true


## 0..1: how big the roads round pos are and how near.
func road(pos: Vector3) -> float:
	return _read(_road, pos.x, pos.z) * (0.3 if pos.y > POCKET else 1.0)


## Metres to the Medway or the estuary (510 at most).
func water(pos: Vector3) -> float:
	return 510.0 if pos.y > POCKET else _read(_water, pos.x, pos.z) * 510.0


## 0..1: how open and marshy the ground round pos is.
func marsh(pos: Vector3) -> float:
	return 0.0 if pos.y > POCKET else _read(_marsh, pos.x, pos.z)


func _read(g: PackedByteArray, x: float, z: float) -> float:
	var fx := clampf((x - x0) / cell - 0.5, 0.0, w - 1.001)
	var fz := clampf((z - z0) / cell - 0.5, 0.0, h - 1.001)
	var a := int(fx)
	var b := int(fz)
	var k := b * w + a
	fx -= a
	fz -= b
	return lerpf(lerpf(g[k], g[k + 1], fx), lerpf(g[k + w], g[k + w + 1], fx), fz) / 255.0


func tyre_surface(pos: Vector3) -> String:
	return TYRE[ground_kind(pos)]


func foot_surface(pos: Vector3) -> String:
	if pos.y > POCKET:
		var rooms = game.get("interiors") if game != null else null
		return ROOM_FLOOR.get(rooms.is_inside(), "pavement") if rooms != null else "pavement"
	return FOOT[ground_kind(pos)]


## The kind of ground at pos (the constants above).
func ground_kind(pos: Vector3) -> int:
	var i := floori(pos.x / TILE)
	var j := floori(pos.z / TILE)
	var t := _tile(Vector2i(i, j))
	if t.is_empty():
		return _last
	var a := clampi(int((pos.x - i * TILE) * N / TILE), 0, N - 1)
	var b := clampi(int((pos.z - j * TILE) * N / TILE), 0, N - 1)
	var k := t[b * N + a]
	if (k == GRASS or k == GRAVEL) and absf(pos.y - Terrain.ground(pos.x, pos.z)) > SOFT:
		k = ASPHALT
	_last = k
	return k


## The ground squares of a tile; empty while a worker reads them (a few ms, now and then more on a busy disk).
func _tile(key: Vector2i) -> PackedByteArray:
	var got = _tiles.get(key)
	if got != null:
		return got
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return PackedByteArray()
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_keep(_task_key, _task_out[0])
		if _task_key == key:
			return _task_out[0]
	var at: Vector2i = _index.get(key, Vector2i.ZERO)
	if at.y == 0:
		_keep(key, PackedByteArray())
		return PackedByteArray()
	_task_out = [PackedByteArray()]
	if sync:
		_fetch(at, _task_out)
		_keep(key, _task_out[0])
		return _task_out[0]
	_task_key = key
	_task = WorkerThreadPool.add_task(_fetch.bind(at, _task_out), false, "sound: ground")
	return PackedByteArray()


func _keep(key: Vector2i, squares: PackedByteArray) -> void:
	if _tiles.size() >= KEEP:
		_tiles.erase(_tiles.keys()[0])
	_tiles[key] = squares
	loads += 1


## Runs on a worker. Static, and out is its own array: nothing of the game is touched, whatever happens meanwhile.
static func _fetch(at: Vector2i, out: Array) -> void:
	var f := FileAccess.open(FILE, FileAccess.READ)
	if f == null:
		return
	f.seek(at.x)
	var squares := f.get_buffer(at.y).decompress(N * N, FileAccess.COMPRESSION_ZSTD)
	if squares.size() == N * N:
		out[0] = squares
