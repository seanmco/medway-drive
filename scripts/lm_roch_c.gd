class_name LmRochC
## Rochester High Street from George Lane to College Yard, tables and helpers: the mapped outlines, walls and paved fronts of
## the buildings, whose models lm_sv_roch_west2.gd and lm_sv_roch_east.gd draw, and the lettering, lanterns and walls of all
## the parts of the street. Lettering is real text, so the models carry no pictures.

## First points of the mapped outlines these models replace. (-1851.9, -14.8) is shared by two of them, both here.
const SKIP: Array[Vector2] = [
	Vector2(-1852.0, -34.9),    # corner pub, George Lane
	Vector2(-1846.1, -28.6),    # antiques
	Vector2(-1883.4, -45.0),    # No. 36
	Vector2(-1866.9, -38.2),    # florist, one storey
	Vector2(-1885.6, -26.1),    # carved stone and brick front
	Vector2(-1862.5, -30.7),    # painted arches
	Vector2(-1854.3, -19.2),    # cream weatherboard
	Vector2(-1851.9, -14.8),    # white weatherboard, and the brown brick house beside it
	Vector2(-1841.6, -17.1),    # low cream restaurant, two outlines
	Vector2(-1839.7, -13.4),
	Vector2(-1837.5, 6.5),      # The Jolly Knight
	Vector2(-1848.3, 12.9),     # The King's Head
	Vector2(-1829.6, 1.5),      # cellar bar
	Vector2(-1824.8, 13.6),     # wine merchant
	Vector2(-1823.1, 16.4),     # fishmonger
	Vector2(-1814.8, 37.9),     # coffee house, corner of Northgate
	Vector2(-1826.0, 37.1),     # small gabled timber house
	Vector2(-1830.5, 56.3),     # low shop
	Vector2(-1814.3, 60.6),     # drapers, and the stone bank beside it
]

const NEAR_M := 170.0      # beyond this the far version stands in
const FAR_M := 1400.0

## Wall collision: [name, bottom, top, x, z, x, z, ...], the same outlines the generic buildings had. The gate has none, as
## before: people walk through it.
const RINGS := {
	"george": [
		["George Lane corner", 5.5, 21.0, -1852.0, -34.9, -1857.2, -44.1, -1834.3, -58.6, -1829.1, -49.7],
		["Antiques", 5.5, 21.0, -1846.1, -28.6, -1847.9, -27.5, -1852.0, -34.9, -1829.1, -49.7, -1824.5, -42.5],
		["Stone arch and two fronts", 5.5, 19.0, -1846.19, -28.54, -1844.27, -25.38, -1845.51, -24.63, -1841.13, -17.39, -1822.3, -29.3, -1824.5, -42.5]],
	"castle": [
		["No 36", 6.0, 21.0, -1883.4, -45.0, -1884.5, -46.2, -1874.3, -52.9, -1869.7, -43.7, -1868.9, -42.4, -1877.7, -37.3, -1878.5, -38.6, -1880.5, -42.2, -1881.5, -41.6],
		["Florist", 6.0, 11.5, -1866.9, -38.2, -1866.5, -38.7, -1868.9, -42.4, -1877.7, -37.3, -1879.6, -36.3, -1882.1, -34.8, -1879.2, -29.6, -1877.5, -30.5, -1870.5, -34.5, -1871.2, -35.6],
		["Carved front", 6.0, 20.0, -1885.6, -26.1, -1879.2, -29.6, -1877.5, -30.5, -1870.5, -34.5, -1871.2, -35.6, -1866.9, -38.2, -1862.5, -30.7, -1872.0, -24.6, -1871.3, -23.4, -1882.4, -17.0, -1885.1, -15.6, -1886.8, -19.2, -1883.1, -21.4],
		["Painted arches", 6.0, 20.0, -1862.5, -30.7, -1861.9, -31.0, -1858.0, -24.3, -1868.0, -18.0, -1872.9, -15.1, -1874.4, -16.9, -1880.3, -13.3, -1882.4, -17.0, -1871.3, -23.4, -1872.0, -24.6]],
	"boards": [
		["Cream weatherboard", 6.0, 17.5, -1854.3, -19.2, -1864.8, -12.2, -1865.9, -11.6, -1868.1, -15.6, -1856.5, -23.1, -1856.1, -23.4, -1854.0, -19.4],
		["White weatherboard", 6.0, 17.5, -1851.9, -14.8, -1862.8, -8.2, -1864.8, -12.2, -1854.3, -19.2, -1854.0, -19.4, -1853.6, -19.7, -1851.1, -15.3],
		["Boot repairs", 6.0, 18.5, -1851.9, -14.8, -1850.0, -11.3, -1849.8, -11.0, -1860.0, -3.5, -1862.8, -8.2]],
	"bistro": [
		["Grill room", 5.5, 13.5, -1841.6, -17.1, -1839.7, -13.4, -1839.2, -12.4, -1836.9, -8.7, -1817.4, -20.6, -1815.0, -22.2, -1817.2, -25.5, -1817.9, -26.6, -1820.2, -25.2, -1822.3, -29.3, -1827.0, -26.3, -1840.1, -18.1]],
	"pubs": [
		["The Jolly Knight", 5.8, 18.0, -1837.5, 6.5, -1840.9, 0.9, -1851.7, 7.3, -1849.9, 10.3, -1855.7, 13.7, -1857.2, 11.3, -1869.3, 18.4, -1865.7, 24.4, -1864.9, 24.0, -1860.5, 21.4, -1855.6, 18.5, -1853.6, 17.3, -1847.8, 13.9, -1848.3, 12.9],
		["The Kings Head", 5.8, 18.0, -1848.3, 12.9, -1837.5, 6.5, -1831.0, 19.6, -1848.6, 26.9, -1851.7, 20.6, -1853.6, 17.3, -1847.8, 13.9]],
	"row": [
		["Cellar bar", 5.0, 17.0, -1829.6, 1.5, -1831.1, 2.5, -1828.5, 7.1, -1821.8, 3.2, -1820.1, 2.2, -1818.8, 2.3, -1808.7, -3.1, -1811.0, -6.4, -1816.2, -3.7, -1817.4, -5.7],
		["Wine merchant", 5.0, 18.0, -1824.8, 13.6, -1828.5, 7.1, -1821.8, 3.2, -1818.1, 9.6],
		["Fishmonger", 5.0, 18.0, -1823.1, 16.4, -1824.8, 13.6, -1818.1, 9.6, -1804.9, 1.9, -1803.1, 5.4, -1801.9, 4.9, -1801.4, 6.0, -1820.9, 17.1],
		["Coffee house", 5.0, 18.0, -1814.8, 37.9, -1818.2, 31.0, -1799.0, 20.0, -1795.3, 26.6]],
	"gate": [
		["Tea house", 5.8, 16.0, -1826.0, 37.1, -1822.8, 42.5, -1834.8, 48.5, -1836.6, 44.2, -1833.0, 41.6],
		["Low shop", 5.8, 16.0, -1830.5, 56.3, -1818.7, 50.3, -1822.8, 42.5, -1834.8, 48.5, -1832.9, 51.8],
		["Drapers", 5.8, 18.0, -1814.3, 60.6, -1813.5, 60.1, -1815.3, 56.7, -1817.0, 53.5, -1818.7, 50.3, -1830.5, 56.3, -1833.3, 57.7, -1831.7, 60.6, -1831.3, 62.1, -1828.6, 60.9, -1827.7, 62.7, -1826.1, 66.1, -1824.0, 65.1]],
	# the bank is a group of its own, so that it can be left out when a newer model of the street draws it
	"bank": [
		["Stone bank", 5.0, 14.0, -1814.3, 60.6, -1810.6, 67.7, -1818.3, 71.7, -1819.12, 72.11, -1820.39, 70.25, -1825.41, 73.66, -1826.9, 71.2, -1829.7, 72.6, -1831.2, 70.8, -1823.1, 66.9, -1824.0, 65.1]],
}


## Street fronts (x, z, x, z) to be paved from the wall to the kerb: the ground builder paves up to the buildings it draws
## itself, and leaves bare earth in front of a landmark's. lm_roch_d.gd lays the slabs, with those of the other parts.
const APRONS := {
	"george": [[-1857.2, -44.1, -1852.0, -34.9], [-1852.0, -34.9, -1847.9, -27.5], [-1847.9, -27.5, -1841.6, -17.1], [-1834.3, -58.6, -1857.2, -44.1]],
	"castle": [[-1868.9, -42.4, -1874.3, -52.9], [-1866.5, -38.7, -1868.9, -42.4], [-1862.5, -30.7, -1866.9, -38.2], [-1858.0, -24.3, -1861.9, -31.0]],
	"boards": [[-1854.0, -19.4, -1856.1, -23.4], [-1851.1, -15.3, -1853.6, -19.7], [-1849.8, -11.0, -1851.9, -14.8]],
	"bistro": [[-1841.6, -17.1, -1836.9, -8.7]],
	"pubs": [[-1848.6, 26.9, -1831.0, 19.6]],      # the High Street kerb runs close under both fronts
	"row": [[-1831.1, 2.5, -1828.5, 7.1], [-1828.5, 7.1, -1824.8, 13.6], [-1824.8, 13.6, -1823.1, 16.4], [-1823.1, 16.4, -1820.9, 17.1], [-1820.9, 17.1, -1801.4, 6.0],
		[-1799.0, 20.0, -1818.2, 31.0], [-1818.2, 31.0, -1814.8, 37.9]],
	"gate": [[-1822.8, 42.5, -1826.0, 37.1], [-1818.7, 50.3, -1822.8, 42.5], [-1813.5, 60.1, -1818.7, 50.3]],
	"bank": [[-1810.6, 67.7, -1814.3, 60.6]],
}



## Lantern heads for DayNight's pooled night lights (the shape of tile_builder's `heads`): add them to the tile's own list.
static func lamp_heads(key: String) -> Array:
	return LmRochD.lights(key)


## One line of lettering: [text, x, y, z, facing x, facing z, letter height (m), colour, widest it may be (m)].
static func _lettering(s: Array) -> Label3D:
	var l := Label3D.new()
	l.text = s[0]
	l.font_size = 48
	l.outline_size = 0
	l.pixel_size = float(s[6]) / 34.5                       # capitals are about 34 px high at this size
	var wide := float(String(s[0]).length()) * 32.0
	if float(s[8]) > 0.0:
		l.pixel_size = minf(l.pixel_size, float(s[8]) / wide)
	l.modulate = Color(s[7])
	l.shaded = true
	l.double_sided = false
	l.visibility_range_end = clampf(l.pixel_size * 34.5 * 320.0, 28.0, 110.0)      # until capitals are about two pixels high
	l.transform = Transform3D(Basis.looking_at(-Vector3(s[4], 0.0, s[5]), Vector3.UP), Vector3(s[1], s[2], s[3]))
	return l


## The lanterns of a DATA table ([x, y, z, facing x, facing z]) as lamp heads.
static func heads(data: Dictionary, ids: Array) -> Array:
	var out: Array = []
	for id: String in ids:
		for l: Array in data[id].lamps:
			out.append([Vector3(l[0], l[1], l[2]), Vector2(-l[4], l[3]), 0.2, 0.2])
	return out


## Upright walls you cannot pass, from rows [name, bottom, top, x, z, x, z, ...]; an outline whose name begins with "-" is open.
static func walls(rows: Array) -> StaticBody3D:
	var faces := PackedVector3Array()
	for r: Array in rows:
		var n := (r.size() - 3) / 2
		for i in (n - 1 if String(r[0]).begins_with("-") else n):
			var j := (i + 1) % n
			var a0 := Vector3(r[3 + i * 2], r[1], r[4 + i * 2])
			var b0 := Vector3(r[3 + j * 2], r[1], r[4 + j * 2])
			var up := Vector3(0, float(r[2]) - float(r[1]), 0)
			faces.append_array([a0, b0, b0 + up, a0, b0 + up, a0 + up])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	var body := StaticBody3D.new()
	body.add_child(cs)
	return body
