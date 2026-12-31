extends RefCounted
## The ground as the graphics card likes it (30 Dec 2026, phase 2 point 8). The picture is the same to the pixel.
##
## The ground is not drawn under tarmac: its shader leaves those pixels out ('discard'). A card must then work out every
## pixel of the ground before it knows what stands behind it, and does so twice. But most of the ground has no road on it. So
## a tile's ground mesh is made of two surfaces: the cells that some tarmac touches, with the strips beside the roads and the
## skirts, drawn as before; and all the others, drawn by shaders/terrain_whole.gdshader, the same shader with nothing left
## out. Open cuttings (the tunnels' approaches) leave ground out as well: a tile that one reaches into draws
## both the old way (settle(), called by main.gd when a tile comes or goes).
##
## The ground of the whole map beyond the detailed tiles was one mesh of 338,000 triangles, drawn in every frame, most
## of it behind the camera, past the haze or under the tiles. Now it is in blocks, and those under the tiles are hidden.
##
## Laptop, Low, small Intel graphics, open road: 5.5 -> about 3.3 ms a frame.

const CELLS := 200               # cells of 5 m along a tile
const BLOCK := 32                # squares of 50 m along a block of the far ground


## 1 for every 5 m cell of a tile that no tarmac touches. asphalt: TileBuilder._asphalt_mask's picture, or null.
static func free_cells(asphalt: Image) -> PackedByteArray:
	var free := PackedByteArray()
	free.resize(CELLS * CELLS)
	free.fill(1)
	if asphalt == null:
		return free
	# an eighth of the size: a pixel of 4 m is over 0 where any of its 64 is well over half
	var im: Image = asphalt.duplicate()
	if im.get_format() != Image.FORMAT_R8:
		im.convert(Image.FORMAT_R8)
	im.generate_mipmaps()
	var w := im.get_width() >> 3
	var from := im.get_mipmap_offset(3)
	var px := im.get_data().slice(from, from + w * w)
	var m := 1000.0 / w              # metres a pixel
	var lo := PackedInt32Array()     # the first and last cell a column (or row) of pixels reaches into, half a metre more on
	var hi := PackedInt32Array()     # each side: the shader reads between pixels
	for x in w:
		lo.append(clampi(floori((x * m - 0.6) * CELLS / 1000.0), 0, CELLS - 1))
		hi.append(clampi(floori(((x + 1) * m + 0.6) * CELLS / 1000.0), 0, CELLS - 1))
	for y in w:
		var o := y * w
		for x in w:
			if px[o + x] != 0:
				for b in range(lo[y], hi[y] + 1):
					for a in range(lo[x], hi[x] + 1):
						free[b * CELLS + a] = 0
	return free


## One mesh of up to two surfaces out of the ground's arrays [vertices, normals, uvs, indices] (Terrain.mesh_from, whose first
## indices are the grid's, six a cell). step: 5 m cells along one of its cells. Returns [mesh, number of the whole surface or -1].
static func mesh(a: Array, step: int, free: PackedByteArray, cut_mat: Material, whole_mat: Material) -> Array:
	var c := CELLS / step
	var idx: PackedInt32Array = a[3]
	var cut := PackedInt32Array()
	var whole := PackedInt32Array()
	var ok := free
	if step > 1:
		ok = PackedByteArray()
		ok.resize(c * c)
		ok.fill(1)
		for k in CELLS * CELLS:
			if free[k] == 0:
				ok[(k / CELLS / step) * c + k % CELLS / step] = 0
	var m := c + 1
	for b in c:
		var o := b * c
		var x := 0
		while x < c:
			var x0 := x
			var is_free := ok[o + x]
			while x < c and ok[o + x] == is_free:
				x += 1
			var run := idx.slice((o + x0) * 6, (o + x) * 6)
			if is_free == 1 and _plain(run, b * m + x0, m):
				whole.append_array(run)
			else:
				cut.append_array(run)
	cut.append_array(idx.slice(c * c * 6))
	var am := ArrayMesh.new()
	for part: Array in [[cut, cut_mat, a[0], a[1], a[2]], [whole, whole_mat, a[0].slice(0, m * m), a[1].slice(0, m * m), a[2].slice(0, m * m)]]:
		if (part[0] as PackedInt32Array).is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = part[2]
		arr[Mesh.ARRAY_NORMAL] = part[3]
		arr[Mesh.ARRAY_TEX_UV] = part[4]
		arr[Mesh.ARRAY_INDEX] = part[0]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, part[1])
	return [am, -1 if whole.is_empty() else am.get_surface_count() - 1]


## Still the grid's own cells? (TileBuilder lays some again in half metres.)
static func _plain(run: PackedInt32Array, k: int, m: int) -> bool:
	for q in range(0, run.size(), 6):
		if run[q] != k or run[q + 1] != k + 1 or run[q + 2] != k + m or run[q + 4] != k + m + 1:
			return false
		k += 1
	return true


## Which tiles the open cuttings of one tile reach into. cuts: x, z, x, z, radius of each.
static func reach(cuts: PackedFloat32Array) -> Dictionary:
	var out := {}
	for o in range(0, cuts.size() - 4, 5):
		var r := cuts[o + 4] + 1.0
		for i in range(floori((minf(cuts[o], cuts[o + 2]) - r) / 1000.0), floori((maxf(cuts[o], cuts[o + 2]) + r) / 1000.0) + 1):
			for j in range(floori((minf(cuts[o + 1], cuts[o + 3]) - r) / 1000.0), floori((maxf(cuts[o + 1], cuts[o + 3]) + r) / 1000.0) + 1):
				out["%d_%d" % [i, j]] = true
	return out


## The tiles that an open cutting reaches into draw all their ground with the shader that leaves it out; the others do not.
static func settle(tiles: Dictionary) -> void:
	var over := {}
	for t: Dictionary in tiles.values():
		over.merge(t.get("cut_over", {}))
	for key in tiles:
		var t: Dictionary = tiles[key]
		if not t.has("grounds") or t.get("ground_cut", false) == over.has(key):
			continue
		t.ground_cut = over.has(key)
		for e: Array in t.grounds:
			if is_instance_valid(e[0]):
				(e[0] as MeshInstance3D).set_surface_override_material(e[1], e[2] if t.ground_cut else null)


## The far ground's arrays (w x h points) in blocks under one node. Each knows its box: hide() below reads it.
static func far_blocks(v: PackedVector3Array, nr: PackedVector3Array, uv: PackedVector2Array, w: int, h: int, mat: Material) -> Array:
	var out := []
	for bj in range(0, h - 1, BLOCK):
		for bi in range(0, w - 1, BLOCK):
			var nw := mini(BLOCK, w - 1 - bi) + 1
			var nh := mini(BLOCK, h - 1 - bj) + 1
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			var pv := PackedVector3Array()
			var pn := PackedVector3Array()
			var pu := PackedVector2Array()
			var ix := PackedInt32Array()
			for j in nh:
				var o := (bj + j) * w + bi
				pv.append_array(v.slice(o, o + nw))
				pn.append_array(nr.slice(o, o + nw))
				pu.append_array(uv.slice(o, o + nw))
			for j in nh - 1:
				for i in nw - 1:
					var k := j * nw + i
					ix.append_array(PackedInt32Array([k, k + 1, k + nw, k + 1, k + nw + 1, k + nw]))
			arr[Mesh.ARRAY_VERTEX] = pv
			arr[Mesh.ARRAY_NORMAL] = pn
			arr[Mesh.ARRAY_TEX_UV] = pu
			arr[Mesh.ARRAY_INDEX] = ix
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var mi := MeshInstance3D.new()
			mi.mesh = am
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.set_meta("box", Rect2(pv[0].x, pv[0].z, pv[pv.size() - 1].x - pv[0].x, pv[pv.size() - 1].z - pv[0].z))
			out.append(mi)
	return out


## Blocks that lie wholly within r of at are under the detailed tiles, where the shader leaves the far ground out.
static func hide(blocks: Array, at: Vector2, r: float) -> void:
	for mi: MeshInstance3D in blocks:
		var b: Rect2 = mi.get_meta("box")
		var far := Vector2(maxf(absf(b.position.x - at.x), absf(b.end.x - at.x)), maxf(absf(b.position.y - at.y), absf(b.end.y - at.y)))
		mi.visible = far.length() > r
