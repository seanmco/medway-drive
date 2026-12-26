# Medway Drive: street furniture of Rochester High Street and the bridge junction (part D of the Rochester work).
# One glb each, prefix rs_: wall lantern, flower bowls, iron bollard with its pale band, telephone box, railings with
# an open gate, board signs, topiary and planters, cafe table and chairs, stone pier and low wall, brown welcome
# sign, tall lamp columns, cream bridge lamp, balustrade.
#
# Conventions as props.py: origin on the ground, face to Blender -y = game +z, material names are game keys
# ("#rrggbb", "ch_*", "glass", "glow_lamp"). Own designs, seen from the street only: no crown, crest, logo, shop name
# or telephone number. The words on the boards are plain trade words.
#
# Run: blender-launcher.exe --background --python <abs>/tools/blender/rochester_street.py [-- name name ...]
# Output folder: MD_MODELS and MD_PREVIEWS in the environment, else the project's own. Log: rochester_street.log.
import bpy, bmesh, math, os, sys, traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, poly, cyl, prism, finish, reset
from props import lathe, _prep, disc_y

kit.MODELS = os.environ.get("MD_MODELS", kit.MODELS)
kit.PREVIEWS = os.environ.get("MD_PREVIEWS", kit.PREVIEWS)
kit.TEXDIR = os.environ.get("MD_TEX", kit.TEXDIR)
LOG = os.path.join(kit.HERE, "rochester_street.log")

BLACK, IRON, PALE = "#17181a", "#1d1f21", "#d8d2c0"
RED, WHITE, CREAM = "#b3191c", "#efeee8", "#ded8bf"
LEAF, LEAF2, OLIVE = "#33502a", "#446336", "#6d7a55"
STEEL, BROWN = "#33383c", "#5b3a20"


def text(key, s, x, y, z, size, width=None, back=False, depth=0.0):
	"""Flat lettering standing in the x-z plane at y, facing -y (or +y with back). x, z = its middle."""
	cu = bpy.data.curves.new("t", "FONT")
	cu.body = s
	cu.size = size
	cu.align_x, cu.align_y = "CENTER", "CENTER"
	cu.resolution_u = 3
	ob = bpy.data.objects.new("t", cu)
	bpy.context.collection.objects.link(ob)
	bpy.context.view_layer.update()
	me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
	bpy.data.objects.remove(ob, do_unlink=True)
	xs = [v.co.x for v in me.vertices]
	k = 1.0
	if width and max(xs) - min(xs) > width:
		k = width / (max(xs) - min(xs))
	for v in me.vertices:
		a, b = v.co.x * k, v.co.y * k
		v.co = (x - a if back else x + a, y, z + b)
	bm = bmesh.new()
	bm.from_mesh(me)
	bmesh.ops.dissolve_limit(bm, angle_limit=0.02, verts=bm.verts, edges=bm.edges)
	bm.normal_update()
	want = 1.0 if back else -1.0
	bad = [f for f in bm.faces if f.normal.y * want < 0]
	bmesh.ops.reverse_faces(bm, faces=bad)
	return kit._obj("text", bm, key)


def frustum(key, cx, cy, z0, h, a, b, cap=True):
	"""Four-sided taper: half width a at the bottom, b at the top."""
	v = [(cx + sx * a, cy + sy * a, z0) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
	v += [(cx + sx * b, cy + sy * b, z0 + h) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
	f = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
	if cap:
		f += [(3, 2, 1, 0), (4, 5, 6, 7)]
	return poly(key, v, f)


def lantern(cx, cy, z, s=1.0):
	"""The town's four-sided lantern: glass wider at the top, corner bars, two-stage roof and finial."""
	a, b, h = 0.125 * s, 0.215 * s, 0.44 * s
	frustum(BLACK, cx, cy, z, 0.05 * s, 0.07 * s, a + 0.02 * s)
	frustum("glow_lamp", cx, cy, z + 0.05 * s, h, a, b, False)
	for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
		beam(BLACK, (cx + sx * a, cy + sy * a, z + 0.05 * s), (cx + sx * b, cy + sy * b, z + 0.05 * s + h), 0.024 * s)
	t = z + 0.05 * s + h
	frustum(BLACK, cx, cy, t, 0.035 * s, b + 0.035 * s, b + 0.03 * s)
	frustum(BLACK, cx, cy, t + 0.035 * s, 0.15 * s, b, 0.085 * s, False)
	frustum(BLACK, cx, cy, t + 0.185 * s, 0.07 * s, 0.1 * s, 0.05 * s)
	lathe(BLACK, [(0.02 * s, 0), (0.035 * s, 0.05 * s), (0.012 * s, 0.09 * s), (0.0, 0.17 * s)], cx, cy, 5, t + 0.255 * s)


def rs_lantern_wall():
	"""Wall lantern on a curved bracket. Origin on the wall at the foot of the bracket plate, arm toward -y."""
	box(BLACK, 0, -0.02, 0.0, 0.1, 0.04, 0.62)
	beam(BLACK, (0, 0, 0.42), (0, -0.7, 0.42), 0.035)
	pts = [(0, -0.03, 0.06), (0, -0.2, 0.1), (0, -0.36, 0.2), (0, -0.5, 0.36), (0, -0.55, 0.42)]
	for a, b in zip(pts, pts[1:]):
		beam(BLACK, a, b, 0.028)
	ring = [(0, -0.14 + 0.07 * math.cos(t * math.pi / 3), 0.3 + 0.07 * math.sin(t * math.pi / 3)) for t in range(7)]
	for a, b in zip(ring, ring[1:]):
		beam(BLACK, a, b, 0.02)
	cyl(BLACK, 0, -0.68, 0.36, 0.14, 0.035, 6)
	lantern(0, -0.68, 0.5, 1.1)
	return finish("rs_lantern_wall", cam=(1.0, -0.9, 0.25), lens=55)


def rs_flower_bowl():
	"""Two half-round baskets of red flowers either side of a lamp post, hung from a hoop. Origin at bowl height
	on the post's axis (the game sets it about 2.6 m up)."""
	for s in (-1, 1):
		beam(BLACK, (0, 0, 0.22), (s * 0.36, 0, 0.22), 0.03)
		beam(BLACK, (s * 0.36, 0, 0.22), (s * 0.36, 0, 0.05), 0.02)
		lathe(BLACK, [(0.0, -0.2), (0.15, -0.14), (0.21, 0.0)], s * 0.33, 0, 8)
		lathe(LEAF, [(0.2, -0.07), (0.29, 0.03), (0.2, 0.16), (0.0, 0.2)], s * 0.33, 0, 7)
		for i in range(11):
			a = i * 2.4
			r = 0.27 - 0.018 * i
			z = 0.0 + 0.02 * i
			o = (s * 0.33 + r * math.cos(a), r * math.sin(a), z)
			c = 0.075
			poly("#c4201f" if i % 3 else "#d9486a", [(o[0] - c, o[1], o[2]), (o[0], o[1] - c, o[2]), (o[0] + c, o[1], o[2]),
				(o[0], o[1] + c, o[2]), (o[0], o[1], o[2] + c), (o[0], o[1], o[2] - c)],
				[(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5)])
	return finish("rs_flower_bowl")


def rs_bollard():
	"""Black cast-iron bollard, 1.0 m: plain tapering shaft, pale painted band under a domed cap."""
	lathe(BLACK, [(0.115, -0.25), (0.115, 0.06), (0.1, 0.09), (0.082, 0.76)], seg=10)
	lathe(PALE, [(0.084, 0.76), (0.083, 0.815)], seg=10)
	lathe(BLACK, [(0.098, 0.815), (0.098, 0.85), (0.09, 0.9), (0.055, 0.955), (0.0, 0.975)], seg=10)
	return finish("rs_bollard")


def rs_phone_box():
	"""Red telephone box 0.9 x 0.9 x 2.45 m: plinth, corner posts, three glazed sides of small panes, a lit
	word panel under a shallow domed roof. No crown."""
	W, H = 0.9, 2.08
	h = W / 2
	box("#6f6d68", 0, 0, -0.2, W + 0.06, W + 0.06, 0.24)
	for sx in (-1, 1):
		for sy in (-1, 1):
			box(RED, sx * (h - 0.05), sy * (h - 0.05), 0.04, 0.1, 0.1, H - 0.04)
	box(RED, 0, h - 0.04, 0.04, W - 0.2, 0.05, H - 0.04)      # solid back
	box("#c9cbc8", 0, h - 0.12, 0.95, 0.34, 0.1, 0.5)         # the telephone's own back board
	box(BLACK, 0.02, h - 0.19, 1.05, 0.2, 0.06, 0.28)
	for k in range(3):       # front, left, right
		def P(a, b, z):
			return [(a, -b, z), (-b, a, z), (b, a, z)][k]
		def bar(a, b, z, w, d, hh, key=RED):
			p = P(a, b, z)
			box(key, p[0], p[1], z, w if k == 0 else d, d if k == 0 else w, hh)
		bar(0, h - 0.05, 0.04, W - 0.2, 0.05, 0.3)
		bar(0, h - 0.05, H - 0.16, W - 0.2, 0.05, 0.16)
		bar(0, h - 0.075, 0.34, W - 0.2, 0.012, H - 0.5, "glass")
		for i in range(1, 8):
			bar(0, h - 0.05, 0.34 + (H - 0.5) * i / 8.0 - 0.011, W - 0.2, 0.035, 0.022)
		for x in (-0.2, 0.2):
			bar(x, h - 0.05, 0.34, 0.024, 0.035, H - 0.5)
	box(RED, 0, 0, H, W + 0.06, W + 0.06, 0.05)
	box(RED, 0, 0, H + 0.05, W, W, 0.2)
	for k in range(4):
		c, s = [(0, -1), (1, 0), (0, 1), (-1, 0)][k]
		box("glow_lamp", c * (h + 0.004), s * (h + 0.004), H + 0.075, 0.66 if c == 0 else 0.012, 0.012 if c == 0 else 0.66, 0.14)
	text(BLACK, "TELEPHONE", 0, -h - 0.013, H + 0.145, 0.13, 0.6)
	z = H + 0.25
	frustum(RED, 0, 0, z, 0.03, h + 0.03, h + 0.02)
	n, rr = 3, h + 0.0
	for i in range(n):
		a0, a1 = i / n, (i + 1) / n
		f = lambda t: (rr * math.cos(t * math.pi / 2 * 0.86), 0.13 * math.sin(t * math.pi / 2))
		(r0, z0), (r1, z1) = f(a0), f(a1)
		frustum(RED, 0, 0, z + 0.03 + z0, z1 - z0, r0, r1, i == n - 1)
	return finish("rs_phone_box", cam=(0.8, -1.25, 0.35))


def rs_railings():
	"""Black railings across a 5 m gap with the double gate standing open: 1.25 m of fence each end, a post with a
	lantern each side of the 2.4 m opening, the leaves folded back (toward +y) clear of the way through."""
	def fence(p, q, n, h=1.95):
		p, q = kit.Vector((p[0], p[1], 0)), kit.Vector((q[0], q[1], 0))
		for z in (0.18, h - 0.32):
			beam(BLACK, (p.x, p.y, z), (q.x, q.y, z), 0.045)
		for i in range(n):
			o = p.lerp(q, (i + 0.5) / n)
			v = [(o.x - 0.011, o.y - 0.011, 0.08), (o.x + 0.011, o.y - 0.011, 0.08), (o.x, o.y + 0.014, 0.08)]
			t = h if i % 2 else h - 0.12
			w = [(a, b, t - 0.1) for a, b, _ in v] + [(o.x, o.y, t)]
			poly(BLACK, v + w, [(0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5), (3, 4, 6), (4, 5, 6), (5, 3, 6)])
	for s in (-1, 1):
		fence((s * 2.5, 0), (s * 1.27, 0), 9)
		fence((s * 1.2, 0.07), (s * 1.2, 1.12), 8)
		box(BLACK, s * 1.24, 0, -0.2, 0.11, 0.11, 2.45)
		frustum(BLACK, s * 1.24, 0, 2.25, 0.06, 0.09, 0.045)
		box(BLACK, s * 2.5, 0, -0.2, 0.07, 0.07, 2.2)
		lantern(s * 1.24, 0, 2.31, 1.0)
	return finish("rs_railings", cam=(0.5, -1.3, 0.35))


def _board(name, frame, panel, ink, lines):
	"""A-frame board, 0.6 wide and 1.05 high, lettering on both faces."""
	W, H, SP = 0.6, 1.05, 0.24
	for s in (-1, 1):
		top, foot = (0, 0.02 * s, H), (0, SP * s, 0)
		for x in (-W / 2 + 0.02, W / 2 - 0.02):
			beam(frame, (x, foot[1], 0.0), (x, top[1], H), 0.04, 0.03)
		dy = (SP - 0.02) / H
		def on(z, o):
			return s * (SP - dy * z + o)
		for z0, z1, o, key, w in ((0.13, H - 0.04, 0.0, panel, W - 0.06), (H - 0.1, H - 0.02, 0.008, frame, W - 0.02), (0.1, 0.16, 0.008, frame, W - 0.02)):
			v = [(-w / 2, on(z0, o), z0), (w / 2, on(z0, o), z0), (w / 2, on(z1, o), z1), (-w / 2, on(z1, o), z1)]
			poly(key, v, [(0, 1, 2, 3) if s < 0 else (3, 2, 1, 0)])
		z = 0.9 - 0.02
		for ln in lines:
			if ln[0] == "-":        # a chalked line
				w = ln[1]
				zz = z - 0.03
				v = [(-w / 2, on(zz, 0.006), zz), (w / 2, on(zz, 0.006), zz), (w / 2, on(zz + 0.018, 0.006), zz + 0.018), (-w / 2, on(zz + 0.018, 0.006), zz + 0.018)]
				poly(ink, v, [(0, 1, 2, 3) if s < 0 else (3, 2, 1, 0)])
				z -= 0.075
				continue
			t = text(ink, ln[0], 0, 0, z - ln[1] * 0.45, ln[1], 0.48, back=s > 0)
			for v in t.data.vertices:
				v.co.y = on(v.co.z, 0.006)
			z -= ln[1] * 0.95
	return finish(name, cam=(0.6, -1.3, 0.3))


def rs_board_books():
	return _board("rs_board_books", "#3b3a1c", "#2c3a22", "#d9b64a", [("BOOKS", 0.2), ("OPEN", 0.15), ("-", 0.36), ("-", 0.3), ("-", 0.34)])


def rs_board_menu():
	return _board("rs_board_menu", BLACK, "#22262a", "#e9e4d4", [("LUNCH", 0.17), ("-", 0.4), ("-", 0.34), ("-", 0.42), ("-", 0.3), ("-", 0.38), ("-", 0.26)])


def rs_board_tea():
	return _board("rs_board_tea", "#6a4a2c", "#1f2322", "#f0ead8", [("TEA", 0.19), ("ROOM", 0.17), ("-", 0.3), ("-", 0.38), ("-", 0.34)])


def rs_board_pale():
	return _board("rs_board_pale", "#a98a5c", "#eae6da", "#3a3f43", [("OPEN", 0.18), ("-", 0.4), ("-", 0.36), ("-", 0.3), ("-", 0.4)])


def blob(key, cx, cy, cz, rx, ry, rz, seed=0, sub=1):
	"""A lumpy leaf mass."""
	bm = bmesh.new()
	bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
	for i, v in enumerate(bm.verts):
		k = 0.84 + 0.3 * abs(math.sin(i * 12.9898 + seed * 78.233) * 43758.5453 % 1.0)
		v.co = kit.Vector((cx + v.co.x * rx * k, cy + v.co.y * ry * k, cz + v.co.z * rz * k))
	return kit._obj("blob", bm, key)


def rs_topiary():
	"""Spiral clipped bush in a black square planter, 1.75 m (either side of a hotel or bank door)."""
	frustum(BLACK, 0, 0, -0.1, 0.55, 0.2, 0.24)
	box("#3b2f25", 0, 0, 0.42, 0.42, 0.42, 0.035)
	cyl("#4d3b2a", 0, 0, 0.44, 0.2, 0.025, 5)
	n, turns = 26, 3.4
	prev = None
	bm = bmesh.new()
	for i in range(n + 1):
		t = i / n
		a = t * turns * math.tau
		R = 0.2 * (1 - t) + 0.02
		w = 0.12 * (1 - t) + 0.035
		z = 0.62 + 1.1 * t
		c, s = math.cos(a), math.sin(a)
		ring = [bm.verts.new((c * (R - w * 0.6), s * (R - w * 0.6), z)), bm.verts.new((c * R, s * R, z + w)),
			bm.verts.new((c * (R + w * 0.6), s * (R + w * 0.6), z)), bm.verts.new((c * R, s * R, z - w))]
		if prev:
			for k in range(4):
				bm.faces.new([prev[k], prev[(k + 1) % 4], ring[(k + 1) % 4], ring[k]])
		else:
			bm.faces.new(ring)
		prev = ring
	bm.faces.new(prev[::-1])
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	kit._obj("spiral", bm, LEAF)
	frustum(LEAF, 0, 0, 0.6, 1.12, 0.1, 0.02)
	return finish("rs_topiary")


def rs_planter_box():
	"""Black slatted square planter 0.95 m with a dark shrub (start of the High Street)."""
	box(BLACK, 0, 0, -0.1, 0.92, 0.92, 0.88)
	for i in range(4):
		for s in (-1, 1):
			box(IRON, -0.345 + i * 0.23, s * 0.465, 0.05, 0.2, 0.03, 0.72)
			box(IRON, s * 0.465, -0.345 + i * 0.23, 0.05, 0.03, 0.2, 0.72)
	box("#3b2f25", 0, 0, 0.74, 0.86, 0.86, 0.03)
	blob(LEAF, -0.12, 0.05, 0.98, 0.36, 0.36, 0.3, 1)
	blob(LEAF2, 0.18, -0.1, 0.94, 0.28, 0.3, 0.24, 2)
	blob("#5a4b3a", 0.05, 0.14, 1.14, 0.2, 0.2, 0.22, 3)
	return finish("rs_planter_box")


def rs_olive():
	"""Olive tree in a grey metal tub, 2.3 m high, tub 0.56 m across so it fits the kerb line."""
	lathe("#8b8f90", [(0.2, -0.06), (0.21, 0.0), (0.27, 0.46), (0.29, 0.47), (0.29, 0.5), (0.25, 0.5)], seg=12)
	cyl("#3b2f25", 0, 0, 0.42, 0.04, 0.255, 10)
	beam("#6d6048", (0, 0, 0.44), (0.05, 0.02, 1.25), 0.035, verts=5)
	for i, (x, y, z) in enumerate(((0.3, 0.1, 1.7), (-0.22, 0.18, 1.75), (-0.05, -0.25, 1.65), (0.08, 0.05, 2.0))):
		beam("#6d6048", (0.05, 0.02, 1.2), (x, y, z), 0.018, verts=4)
	for i, (x, y, z, r) in enumerate(((0.28, 0.1, 1.68, 0.27), (-0.24, 0.16, 1.74, 0.29), (-0.02, -0.24, 1.6, 0.26), (0.06, 0.04, 2.02, 0.28), (0.12, -0.06, 1.78, 0.24))):
		blob(OLIVE if i % 2 else "#7c8a64", x, y, z, r, r, r * 0.85, i + 5)
	return finish("rs_olive")


def rs_trough():
	"""Black trough on legs, 1.1 x 0.34 m, full of ivy with pink flowers (pavement edge by the restaurant)."""
	for x in (-0.48, 0.48):
		for y in (-0.13, 0.13):
			box(BLACK, x, y, -0.05, 0.05, 0.05, 0.4)
	box(BLACK, 0, 0, 0.33, 1.1, 0.34, 0.36)
	box("#2a2d30", 0, -0.175, 0.38, 1.0, 0.012, 0.26)
	box("#2a2d30", 0, 0.175, 0.38, 1.0, 0.012, 0.26)
	for i in range(5):
		x = -0.42 + i * 0.21
		blob(LEAF if i % 2 else LEAF2, x, 0.02 * (-1) ** i, 0.76, 0.17, 0.18, 0.15, i)
	for i in range(3):
		blob(LEAF2, -0.36 + i * 0.36, -0.19, 0.6, 0.1, 0.05, 0.16, i + 11, 0)
	for i in range(7):
		blob("#c23a6a" if i % 2 else "#d86a90", -0.42 + i * 0.14, 0.05 * math.sin(i * 2.1), 0.9, 0.05, 0.05, 0.05, i, 0)
	return finish("rs_trough")


def rs_cafe_set():
	"""Round table 0.56 m with a chair at each end, all within 0.56 m of depth so it stands along a shopfront.
	The chairs are material tint_chair (the game gives each group its colour)."""
	cyl("#b08a5e", 0, 0, 0.71, 0.03, 0.28, 14)
	cyl(IRON, 0, 0, 0.02, 0.69, 0.025, 6)
	lathe(IRON, [(0.2, 0.0), (0.19, 0.02), (0.03, 0.05)], seg=8)
	for s in (-1, 1):
		x = s * 0.58
		box("tint_chair", x, 0, 0.43, 0.4, 0.42, 0.03)
		for a in (-0.17, 0.17):
			for b in (-0.18, 0.18):
				beam("tint_chair", (x + a * 1.1, b * 1.1, 0), (x + a, b, 0.44), 0.022)
		bx = x + s * 0.19
		for b in (-0.18, 0.18):
			beam("tint_chair", (bx, b, 0.44), (bx + s * 0.07, b, 0.86), 0.022)
		for i in range(4):
			beam("tint_chair", (bx + s * (0.015 + 0.0175 * i), -0.18, 0.54 + i * 0.105), (bx + s * (0.015 + 0.0175 * i), 0.18, 0.54 + i * 0.105), 0.02, 0.05)
	return finish("rs_cafe_set")


def rs_pier():
	"""Square stone gate pier 0.8 m, 2.85 m high, slate panel in its head (open space by the Corn Exchange)."""
	box("ch_ashlar_base", 0, 0, -0.4, 0.8, 0.8, 2.35)
	box("ch_ashlar_base", 0, 0, -0.4, 0.92, 0.92, 0.62)
	box("#4b4b4a", 0, 0, 1.95, 0.76, 0.76, 0.8)
	box("#6e675b", 0, 0, 2.75, 0.84, 0.84, 0.1)
	return finish("rs_pier")


def rs_lowwall():
	"""Low stone wall with a coping, 2.0 m long, 0.75 m high."""
	box("ch_ashlar_base", 0, 0, -0.4, 2.0, 0.42, 1.07)
	box("#8d8371", 0, 0, 0.67, 2.02, 0.54, 0.1)
	return finish("rs_lowwall")


def rs_sign_historic():
	"""Brown welcome sign on two posts: a white outline of a keep and spire over the words. Own drawing."""
	W = 1.9
	for x in (-W / 2 + 0.25, W / 2 - 0.25):
		cyl("#5d6165", x, 0.05, -0.3, 3.75, 0.045, 8)
	box(BROWN, 0, 0, 1.75, W, 0.04, 1.7)
	box("#6a6e70", 0, 0.03, 1.72, W - 0.04, 0.03, 1.76)
	y = -0.022
	for x, z, w, h in ((0, 1.78, W - 0.06, 0.025), (0, 3.395, W - 0.06, 0.025)):
		box(WHITE, x, y, z, w, 0.01, h)
	for x in (-W / 2 + 0.04, W / 2 - 0.04):
		box(WHITE, x, y, 1.78, 0.025, 0.01, 1.64)
	# the keep (four turrets seen from the front) and a church spire, as flat white shapes
	def flat(pts):
		n = [(px, y - 0.006, pz) for px, pz in pts]
		ob = poly(WHITE, n, [tuple(range(len(n)))])
		if ob.data.polygons[0].normal.y > 0:
			kit._flip(ob)
	flat([(-0.62, 2.72), (0.02, 2.72), (0.02, 3.06), (-0.62, 3.06)])
	for x in (-0.62, -0.12):
		flat([(x, 3.05), (x + 0.14, 3.05), (x + 0.14, 3.25), (x, 3.25)])
	flat([(0.22, 2.72), (0.7, 2.72), (0.7, 2.88), (0.22, 2.88)])
	flat([(0.36, 2.88), (0.56, 2.88), (0.56, 3.0), (0.36, 3.0)])
	flat([(0.34, 3.0), (0.58, 3.0), (0.46, 3.34)])
	box(BROWN, -0.3, y - 0.012, 2.72, 0.1, 0.004, 0.16)
	text(WHITE, "Welcome to", 0, y - 0.006, 2.56, 0.2, 1.5)
	text(WHITE, "HISTORIC", 0, y - 0.006, 2.3, 0.29, 1.6)
	text(WHITE, "ROCHESTER", 0, y - 0.006, 1.99, 0.29, 1.65)
	return finish("rs_sign_historic", cam=(0.5, -1.4, 0.2))


def _column(name, arms):
	"""Tall dark street-lighting column, 9 m, with one or two short arms and flat lamp heads."""
	lathe(STEEL, [(0.11, -0.3), (0.11, 1.3), (0.075, 1.42), (0.055, 8.9), (0.0, 8.95)], seg=8)
	for s in arms:
		beam(STEEL, (0, 0, 8.82), (0, -0.55 * s, 9.0), 0.06)
		box(STEEL, 0, -0.95 * s, 8.96, 0.3, 0.85, 0.09)
		box("glow_lamp", 0, -1.0 * s, 8.945, 0.2, 0.6, 0.015)
	return finish(name, cam=(1.0, -1.0, 0.2))


def rs_column1():
	return _column("rs_column1", (1,))


def rs_column2():
	return _column("rs_column2", (1, -1))


def rs_lamp_cream():
	"""Cream painted column with an eight-sided glazed lantern, 5.6 m (bridge end and Esplanade)."""
	lathe(CREAM, [(0.2, -0.2), (0.2, 0.12), (0.15, 0.2), (0.13, 0.95), (0.17, 1.02), (0.11, 1.12), (0.075, 4.3), (0.12, 4.36), (0.12, 4.42), (0.06, 4.5)], seg=10)
	lathe(CREAM, [(0.06, 4.5), (0.17, 4.62)], seg=8)
	bm = bmesh.new()
	r = [[bm.verts.new((q * math.cos(math.tau * i / 8), q * math.sin(math.tau * i / 8), z)) for i in range(8)] for q, z in ((0.15, 4.62), (0.21, 5.12))]
	for i in range(8):
		bm.faces.new([r[0][i], r[0][(i + 1) % 8], r[1][(i + 1) % 8], r[1][i]])
	kit._obj("glass", bm, "glow_lamp")
	for i in range(8):
		a = math.tau * i / 8
		beam(CREAM, (0.155 * math.cos(a), 0.155 * math.sin(a), 4.62), (0.215 * math.cos(a), 0.215 * math.sin(a), 5.12), 0.02)
	lathe(CREAM, [(0.25, 5.12), (0.25, 5.17), (0.12, 5.3), (0.06, 5.36), (0.03, 5.46), (0.0, 5.6)], seg=8)
	return finish("rs_lamp_cream", cam=(1.0, -1.0, 0.2))


def rs_balustrade():
	"""One 3 m bay of the bridge-end balustrade: a pale stone pier at the left end and white tube rails."""
	box("ch_conc", -1.5, 0, -0.4, 0.62, 0.62, 1.5)
	box("ch_conc", -1.5, 0, 1.1, 0.76, 0.76, 0.14)
	box("ch_conc", 0.15, 0, -0.4, 2.7, 0.4, 0.62)
	for z in (0.45, 0.72, 1.0):
		beam("#e4e4de", (-1.2, 0, z), (1.2, 0, z), 0.04 if z < 1 else 0.055, verts=6)
	for x in (-0.4, 0.5):
		box("#e4e4de", x, 0, 0.2, 0.06, 0.1, 0.82)
	return finish("rs_balustrade")


def rs_lantern_post():
	"""Cast-iron lamp post, 4.5 m, with the same broad four-sided lantern as the wall brackets (the pictures show a
	wider head than props.py's victorian_lamp): stepped base, slender shaft with rings, ladder bar."""
	lathe(BLACK, [(0.17, -0.25), (0.17, 0.14), (0.14, 0.2), (0.125, 0.8), (0.15, 0.84), (0.15, 0.9), (0.075, 1.02)], seg=8)
	lathe(BLACK, [(0.066, 1.02), (0.047, 3.55)], seg=8)
	for z, r in ((1.3, 0.09), (2.85, 0.078), (3.3, 0.07)):
		lathe(BLACK, [(r, z - 0.025), (r, z + 0.025)], seg=8)
	beam(BLACK, (-0.3, 0, 3.2), (0.3, 0, 3.2), 0.028)
	for x in (-0.3, 0.3):
		box(BLACK, x, 0, 3.17, 0.06, 0.06, 0.06)
	lathe(BLACK, [(0.047, 3.55), (0.1, 3.68)], seg=8)
	lantern(0, 0, 3.66, 1.2)
	return finish("rs_lantern_post", cam=(0.9, -1.3, 0.3))


def rs_keepleft():
	"""Yellow keep-left bollard of the junction islands, 1.05 m: a rounded yellow plate with a dark edge, white head
	disc, blue disc with a white arrow toward -y."""
	box("#4a4d50", 0, 0, -0.1, 0.5, 0.3, 0.16)
	def plate(key, w, z0, z1, d, y=0.0):
		r = w / 2
		pts = [(-r, z0), (r, z0)] + [(r * math.cos(a * math.pi / 8), z1 - r + r * math.sin(a * math.pi / 8)) for a in range(9)]
		v = [(x, y - d / 2, z) for x, z in pts] + [(x, y + d / 2, z) for x, z in pts]
		n = len(pts)
		poly(key, v, [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)])
	plate(BLACK, 0.46, 0.06, 1.08, 0.13)
	plate("#e2b714", 0.39, 0.11, 1.045, 0.15)
	for s in (-1, 1):
		disc_y(WHITE, 0, s * 0.086, 0.85, 0.165, -s * 0.012, 14)
	disc_y("#1f55b0", 0, -0.1, 0.85, 0.135, 0.012, 14)
	beam(WHITE, (0.07, -0.104, 0.92), (-0.03, -0.104, 0.82), 0.006, 0.035)
	v = [(-0.085, -0.107, 0.765), (0.01, -0.107, 0.785), (-0.065, -0.107, 0.86)]
	poly(WHITE, v, [(0, 1, 2)])
	return finish("rs_keepleft", cam=(0.7, -1.3, 0.3))


ALL = [rs_lantern_post, rs_keepleft, rs_lantern_wall, rs_flower_bowl, rs_bollard, rs_phone_box, rs_railings, rs_board_books, rs_board_menu, rs_board_tea,
	rs_board_pale, rs_topiary, rs_planter_box, rs_olive, rs_trough, rs_cafe_set, rs_pier, rs_lowwall, rs_sign_historic,
	rs_column1, rs_column2, rs_lamp_cream, rs_balustrade]

if __name__ == "__main__":
	want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	with open(LOG, "w", encoding="utf-8", newline="\n") as f:
		for fn in ALL:
			if want and fn.__name__ not in want:
				continue
			try:
				reset()
				_prep()
				f.write(fn() + "\n")
			except Exception:
				f.write(fn.__name__ + " FAILED\n" + traceback.format_exc() + "\n")
			f.flush()
		f.write("DONE\n")
