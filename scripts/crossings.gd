extends Node3D
## Draws the real crossings (2.3.2): paint, dropped kerbs, tactile paving, beacons, refuges, poles and lights. Places and
## behaviour: walk_graph.gd (data/crossings.json) and pedestrians.gd.
##
## Two halves. shapes() runs on the tile's worker thread, at the end of WalkGraph.build(), where the drawn road surface can
## still be asked for its height: it leaves triangles per CELL square in graph.shapes. The node itself hands the squares
## near the player to the renderer, one a frame, one mesh and one material each, and sets the lamps ten times a second.
## Nothing here has collision: cars and people go through.
##
## Hooks (main.gd): setup(self) once; add_tile(key, walk graph) when a tile is ready; remove_tile(key) when it goes.

const CELL := 250.0
const SEE := 300.0            # m: squares nearer than this are drawn ...
const DROP := 380.0           # ... and given back beyond this
const LAMP_R := 170.0
const MAX_HEADS := 48
const LIFT := 0.018           # paint above the road's surface (the builder's own markings lie at 0.006 to 0.012)
const HALF := 1.3             # half the length of a crossing along the road
const LINE := 3.5             # give-way and stop line before the middle of the crossing (pedestrians.gd must_give_way)

# walk_graph.gd X_...
const ZEBRA := 0
const SIGNALS := 1
const ISLAND := 2
const PLAIN := 3
const MARKED := 4

const WHITE := Color(0.79, 0.77, 0.71)
const BLACK := Color(0.012, 0.012, 0.013)
const TAR := Color(0.034, 0.038, 0.042)          # tile_builder.gd's colours for bigger roads ...
const TAR_SMALL := Color(0.039, 0.043, 0.048)    # ... and for streets
const RAMP := Color(0.17, 0.16, 0.145)
const KERB := Color(0.29, 0.28, 0.25)
const BUFF := Color(0.52, 0.36, 0.17)
const RED := Color(0.27, 0.07, 0.045)
const POLE := Color(0.045, 0.05, 0.052)
const AMBER := Color(1.0, 0.42, 0.03)

const SHADER := "shader_type spatial;
render_mode cull_disabled;
#include \"res://shaders/noise.gdshaderinc\"
#include \"res://shaders/lamp_field.gdshaderinc\"
#include \"res://shaders/wet_mirror.gdshaderinc\"
#include \"res://shaders/rain_cover.gdshaderinc\"
global uniform float wet;
// UV.x: 0 plain, 1 beacon (UV.y: when it flashes), 2 lit at night, 3 tactile paving (UV2 in metres), 4 paint
uniform float night = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h12(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	int k = int(UV.x + 0.5);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;      // (as given, whichever way round the triangle lies)
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	if (k == 1) {
		float on = step(0.5, fract(TIME * 0.8 + UV.y));
		EMISSION = COLOR.rgb * mix(0.12, mix(1.5, 2.6, night), on);
		ROUGHNESS = 0.3;
	} else if (k == 2) {
		EMISSION = COLOR.rgb * night * 0.7;
	} else if (k == 3) {
		vec2 g = fract(UV2 / 0.0667) - 0.5;
		float fade = 1.0 - smoothstep(0.2, 0.7, max(fwidth(UV2.x), fwidth(UV2.y)) / 0.0667);
		float d = length(g);
		ALBEDO *= mix(1.0, 0.86 + 0.32 * (1.0 - smoothstep(0.2, 0.32, d)) - 0.3 * smoothstep(0.3, 0.36, d) * (1.0 - smoothstep(0.36, 0.46, d)), fade);
		vec2 s = abs(fract(UV2 / 0.4) - 0.5);
		ALBEDO *= 1.0 - 0.35 * smoothstep(0.485, 0.495, max(s.x, s.y)) * fade;
		ROUGHNESS = 0.85;
	} else if (k == 5) {      // tarmac over old road lines, as shaders/surf_ground.gdshader shows it
		float close = 1.0 - smoothstep(2.5, 14.0, length(VERTEX));
		ALBEDO *= 0.92 + 0.3 * close * (h12(floor(wpos.xz * 90.0)) - 0.5);
		ROUGHNESS = 0.86;
	} else if (k == 4) {
		vec2 q = floor(wpos.xz * 14.0);
		ALBEDO *= 0.84 + 0.16 * h12(q);
		ROUGHNESS = 0.55;
	}
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	if (wn.y > 0.7 && k != 1 && k != 2) {      // paint and paving on the ground: lamp light and rain as on the road round them
		float film = 0.0;
		if (wet > 0.0) {
			float wt = wet * open_soft(wpos);
			ALBEDO *= 1.0 - (k == 5 ? 0.45 : 0.30) * wt; ROUGHNESS = mix(ROUGHNESS, 0.34, wt);
			film = 0.75 * wt * (0.02 + 0.98 * pow(1.0 - clamp((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).y, 0.0, 1.0), 5.0));
		}
		EMISSION += ALBEDO * lamp_ground(wpos);
		if (film > 0.0) { EMISSION += textureLod(wet_soft, SCREEN_UV, 0.0).rgb * film; }
	}
}
"

var game: Node3D = null
var tiles := {}               # key -> {"g": walk graph, "tile": Vector2i, "cells": {square: MeshInstance3D or null}, "sig": indices of signals}
var show := true
var last_us := 0
var worst_us := 0
var drawn := 0                # squares drawn now
static var _mat: ShaderMaterial = null
var _t := 0.0
var _posts: MultiMeshInstance3D = null
var _lamps: MultiMeshInstance3D = null
var _men: MultiMeshInstance3D = null
var _walks: MultiMeshInstance3D = null


func setup(g: Node3D) -> void:
	game = g


func add_tile(key: String, graph: RefCounted) -> void:
	remove_tile(key)
	if graph == null or graph.crossings.is_empty():
		return
	var ij := key.split("_")
	var sig := PackedInt32Array()
	for i in graph.crossings.size():
		if graph.crossings[i].has("men"):
			sig.append(i)
	var cells := {}
	for c in graph.shapes:
		cells[c] = null
	tiles[key] = {"g": graph, "tile": Vector2i(int(ij[0]), int(ij[1])), "cells": cells, "sig": sig}


func remove_tile(key: String) -> void:
	if not tiles.has(key):
		return
	for mi in tiles[key].cells.values():
		if mi != null:
			drawn -= 1
			(mi as Node).queue_free()
	tiles.erase(key)


func _process(dt: float) -> void:
	if game == null or tiles.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := Vector2(cam.global_position.x, cam.global_position.z)
	_t += dt
	if _t >= 0.1:
		_t = 0.0
		_light(cam.global_position)
	_squares(at)
	last_us = Time.get_ticks_usec() - t0
	worst_us = maxi(worst_us, last_us)


## Hand over the nearest square that is still missing; take away one that is far behind.
func _squares(at: Vector2) -> void:
	var best := SEE
	var bt: Dictionary = {}
	var bc := Vector2i.ZERO
	for t in tiles.values():
		if absf(at.x - t.tile.x * 1000.0 - 500.0) > 500.0 + DROP + CELL or absf(at.y - t.tile.y * 1000.0 - 500.0) > 500.0 + DROP + CELL:
			if not t.has("out"):
				t["out"] = true
				for c in t.cells:
					_take(t, c)
			continue
		t.erase("out")
		for c: Vector2i in t.cells:
			var d := Vector2(maxf(absf(at.x - (c.x + 0.5) * CELL) - CELL * 0.5, 0.0), maxf(absf(at.y - (c.y + 0.5) * CELL) - CELL * 0.5, 0.0)).length()
			if t.cells[c] == null:
				if show and d < best:
					best = d
					bt = t
					bc = c
			elif d > DROP or not show:
				_take(t, c)
	if bt.is_empty():
		return
	var s: Array = bt.g.shapes[bc]
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = s[0]
	arr[Mesh.ARRAY_NORMAL] = s[1]
	arr[Mesh.ARRAY_COLOR] = s[2]
	arr[Mesh.ARRAY_TEX_UV] = s[3]
	arr[Mesh.ARRAY_TEX_UV2] = s[4]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, material())
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(bc.x * CELL, 0.0, bc.y * CELL)
	add_child(mi)
	bt.cells[bc] = mi
	drawn += 1


func _take(t: Dictionary, c: Vector2i) -> void:
	if t.cells[c] != null:
		(t.cells[c] as Node).queue_free()
		t.cells[c] = null
		drawn -= 1


static func material() -> ShaderMaterial:
	if _mat == null:
		var sh := Shader.new()
		sh.code = SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = sh
	return _mat


# ---------- lights ----------

const LAMP_ON := [Color(3.0, 0.12, 0.06), Color(3.0, 1.3, 0.08), Color(0.15, 2.6, 0.9)]
const LAMP_OFF := [Color(0.16, 0.03, 0.02), Color(0.16, 0.1, 0.02), Color(0.02, 0.12, 0.05)]

func _light(cp: Vector3) -> void:
	var dn = game.get("daynight")
	material().set_shader_parameter("night", dn.night if dn != null else 0.0)
	var ped = game.get("pedestrians")
	if ped == null:
		return
	if _posts == null:
		_make_lights()
	var near := []
	if show:
		for t in tiles.values():
			if t.sig.is_empty() or absf(cp.x - t.tile.x * 1000.0 - 500.0) > 500.0 + LAMP_R or absf(cp.z - t.tile.y * 1000.0 - 500.0) > 500.0 + LAMP_R:
				continue
			var slot = ped._key_slot.get(t.tile)
			for i: int in t.sig:
				var x: Dictionary = t.g.crossings[i]
				var d: float = Vector2(x["pos"].x - cp.x, x["pos"].z - cp.z).length_squared()
				if d < LAMP_R * LAMP_R:
					near.append([d, x, ped.crossing_lights(slot, i) if slot != null else {"cars": 0, "people": false}])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var h := 0
	var m := 0
	for n in near:
		var x: Dictionary = n[1]
		var cars: int = n[2]["cars"]
		var walk: bool = n[2]["people"]
		for xf: Transform3D in x["heads"]:
			if h >= MAX_HEADS:
				break
			_posts.multimesh.set_instance_transform(h, xf)
			for l in 3:
				_lamps.multimesh.set_instance_transform(h * 3 + l, xf * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 3.2 - l * 0.3, 0.13)))
				_lamps.multimesh.set_instance_color(h * 3 + l, LAMP_ON[l] if l == [2, 1, 0][cars] else LAMP_OFF[l])
			h += 1
		for xf: Transform3D in x["men"]:
			if m >= MAX_HEADS:
				break
			_men.multimesh.set_instance_transform(m, xf)
			_men.multimesh.set_instance_color(m, LAMP_OFF[0] if walk else LAMP_ON[0])
			_walks.multimesh.set_instance_transform(m, xf * Transform3D(Basis(), Vector3(0.0, -0.29, 0.0)))
			_walks.multimesh.set_instance_color(m, LAMP_ON[2] if walk else LAMP_OFF[2])
			m += 1
	_posts.multimesh.visible_instance_count = h
	_lamps.multimesh.visible_instance_count = h * 3
	_men.multimesh.visible_instance_count = m
	_walks.multimesh.visible_instance_count = m


func _make_lights() -> void:
	var b := Shape.new()
	b.box(Transform3D(Basis(), Vector3(0.0, 1.35, 0.0)), Vector3(0.11, 2.7, 0.11), POLE)
	b.box(Transform3D(Basis(), Vector3(0.0, 2.9, 0.0)), Vector3(0.34, 1.0, 0.22), BLACK)
	b.box(Transform3D(Basis(), Vector3(0.0, 2.9, 0.0)), Vector3(0.56, 1.22, 0.02), BLACK)      # the backing board with its white edge
	b.box(Transform3D(Basis(), Vector3(0.0, 2.9, -0.012)), Vector3(0.62, 1.28, 0.02), WHITE)
	b.box(Transform3D(Basis(), Vector3(0.0, 2.9, -0.03)), Vector3(0.62, 1.28, 0.014), BLACK)
	for l in 3:
		b.box(Transform3D(Basis(), Vector3(0.0, 3.33 - l * 0.3, 0.17)), Vector3(0.24, 0.015, 0.14), BLACK)
	_posts = _multi(b.mesh(material()), MAX_HEADS, false)
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.vertex_color_use_as_albedo = true
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lamp := CylinderMesh.new()
	lamp.top_radius = 0.1
	lamp.bottom_radius = 0.1
	lamp.height = 0.03
	lamp.radial_segments = 12
	lamp.rings = 0
	lamp.material = lm
	_lamps = _multi(lamp, MAX_HEADS * 3, true)
	# the men: facing +z, 0.2 m high; one stands, one walks
	var stand := Shape.new()
	stand.ngon(Vector2(0.0, 0.082), 0.021)
	stand.flat([Vector2(-0.034, 0.054), Vector2(0.034, 0.054), Vector2(0.034, -0.022), Vector2(-0.034, -0.022)])
	stand.flat([Vector2(-0.028, -0.022), Vector2(-0.004, -0.022), Vector2(-0.004, -0.1), Vector2(-0.028, -0.1)])
	stand.flat([Vector2(0.004, -0.022), Vector2(0.028, -0.022), Vector2(0.028, -0.1), Vector2(0.004, -0.1)])
	_men = _multi(stand.mesh(lm), MAX_HEADS, true)
	var walk := Shape.new()
	walk.ngon(Vector2(0.006, 0.082), 0.021)
	walk.flat([Vector2(-0.02, 0.054), Vector2(0.024, 0.054), Vector2(0.018, -0.02), Vector2(-0.018, -0.02)])
	walk.flat([Vector2(-0.018, -0.015), Vector2(0.006, -0.02), Vector2(-0.04, -0.1), Vector2(-0.062, -0.094)])
	walk.flat([Vector2(-0.004, -0.02), Vector2(0.018, -0.015), Vector2(0.062, -0.094), Vector2(0.04, -0.1)])
	walk.flat([Vector2(0.018, 0.05), Vector2(0.026, 0.038), Vector2(0.064, 0.004), Vector2(0.054, -0.004)])
	walk.flat([Vector2(-0.018, 0.05), Vector2(-0.018, 0.034), Vector2(-0.058, -0.004), Vector2(-0.064, 0.008)])
	_walks = _multi(walk.mesh(lm), MAX_HEADS, true)


func _multi(m: Mesh, n: int, colours: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colours
	mm.mesh = m
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


# ---------- shapes (worker thread) ----------

class Shape:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var o := Vector3.ZERO           # everything is kept relative to this

	func tri(a: Vector3, b: Vector3, d: Vector3, nn: Vector3, col: Color, code := 0.0, phase := 0.0, m := PackedVector2Array()) -> void:
		v.append(a - o)
		v.append(b - o)
		v.append(d - o)
		for i in 3:
			n.append(nn)
			c.append(col)
			uv.append(Vector2(code, phase))
			uv2.append(m[i] if m.size() == 3 else Vector2.ZERO)

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nn: Vector3, col: Color, code := 0.0, phase := 0.0) -> void:
		tri(a, b, d, nn, col, code, phase)
		tri(a, d, e, nn, col, code, phase)

	func box(xf: Transform3D, s: Vector3, col: Color, code := 0.0) -> void:
		var h := s * 0.5
		for ax in 3:
			for sg: float in [-1.0, 1.0]:
				var nn := Vector3.ZERO
				nn[ax] = sg
				var u := Vector3.ZERO
				u[(ax + 1) % 3] = h[(ax + 1) % 3]
				var w := Vector3.ZERO
				w[(ax + 2) % 3] = h[(ax + 2) % 3]
				var m := nn * h[ax]
				quad(xf * (m - u - w), xf * (m + u - w), xf * (m + u + w), xf * (m - u + w), (xf.basis * nn).normalized(), col, code)

	func tube(p: Vector3, r: float, h0: float, h1: float, col: Color, sides := 8) -> void:
		for i in sides:
			var a := Vector3(cos(TAU * i / sides), 0.0, sin(TAU * i / sides))
			var b := Vector3(cos(TAU * (i + 1) / sides), 0.0, sin(TAU * (i + 1) / sides))
			quad(p + a * r + Vector3.UP * h0, p + b * r + Vector3.UP * h0, p + b * r + Vector3.UP * h1, p + a * r + Vector3.UP * h1, (a + b).normalized(), col)

	func ball(p: Vector3, r: float, col: Color, code: float, phase: float) -> void:
		for i in 5:
			for j in 10:
				var q := []
				for e in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
					var la: float = PI * e[0] / 5.0
					var lo: float = TAU * e[1] / 10.0
					q.append(Vector3(sin(la) * cos(lo), cos(la), sin(la) * sin(lo)))
				quad(p + q[0] * r, p + q[1] * r, p + q[2] * r, p + q[3] * r, (q[0] + q[2]).normalized(), col, code, phase)

	func flat(p: Array) -> void:
		var q := []
		for a: Vector2 in p:
			q.append(Vector3(a.x, a.y, 0.0))
		quad(q[0], q[1], q[2], q[3], Vector3.BACK, Color.WHITE)

	func ngon(m: Vector2, r: float) -> void:
		for i in 8:
			var a := m + Vector2.from_angle(TAU * i / 8.0) * r
			var b := m + Vector2.from_angle(TAU * (i + 1) / 8.0) * r
			tri(Vector3(m.x, m.y, 0.0), Vector3(a.x, a.y, 0.0), Vector3(b.x, b.y, 0.0), Vector3.BACK, Color.WHITE)

	func mesh(mat: Material) -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, mat)
		return m


## One crossing being drawn: d along the road, s across it (towards end b), both flat unit vectors; points are given as
## (metres along, metres across) from the middle.
class Pen:
	var g: RefCounted
	var out: Shape
	var m: Vector3
	var d: Vector2
	var s: Vector2
	var hw: float

	func at(u: float, w: float) -> Vector2:
		return Vector2(m.x, m.z) + d * u + s * w

	## The drawn surface there, lifted; INF where there is none near the crossing's height.
	func p(u: float, w: float, lift := LIFT) -> Vector3:
		var q := at(u, w)
		var far := 1.2 + 0.12 * (absf(u) + absf(w))      # (a hill of 12 in 100)
		var y: float = g._floor(q.x, q.y, m.y + far)
		return Vector3(q.x, y + lift, q.y) if absf(y - m.y) < far else Vector3.INF

	## A four-sided patch lying on the surface, corners in order, cut into pieces of about a metre so that it follows it.
	func lay(a: Vector2, b: Vector2, c: Vector2, e: Vector2, col: Color, code := 4.0, lift := LIFT, step := 1.0) -> void:
		var nu := maxi(1, ceili(maxf(a.distance_to(b), e.distance_to(c)) / step))
		var nw := maxi(1, ceili(maxf(b.distance_to(c), a.distance_to(e)) / step))
		var pt := PackedVector3Array()
		var mt := PackedVector2Array()
		for j in nw + 1:
			for i in nu + 1:
				var q := a.lerp(b, float(i) / nu).lerp(e.lerp(c, float(i) / nu), float(j) / nw)
				var r := p(q.x, q.y, lift)
				if r == Vector3.INF:
					return
				pt.append(r)
				mt.append(q)
		# over a hump the road rises between the corners: smaller pieces there
		if step > 0.12 and (nu > 1 or nw > 1 or a.distance_to(b) > step * 0.5 or b.distance_to(c) > step * 0.5):
			for j in nw:
				for i in nu:
					var k := j * (nu + 1) + i
					for f: int in [k + 1, k + nu + 1]:
						var q := (mt[k] + mt[f] + mt[k + nu + 2]) / 3.0
						if absf(p(q.x, q.y, lift).y - (pt[k].y + pt[f].y + pt[k + nu + 2].y) / 3.0) > 0.006:
							lay(a, b, c, e, col, code, lift, step * 0.45)
							return
		for j in nw:
			for i in nu:
				var k := j * (nu + 1) + i
				for f: Array in [[k, k + 1, k + nu + 2], [k, k + nu + 2, k + nu + 1]]:
					out.tri(pt[f[0]], pt[f[1]], pt[f[2]], Vector3.UP, col, code, 0.0, PackedVector2Array([mt[f[0]], mt[f[1]], mt[f[2]]]))

	func rect(u0: float, u1: float, w0: float, w1: float, col: Color, code := 4.0, lift := LIFT) -> void:
		lay(Vector2(u0, w0), Vector2(u1, w0), Vector2(u1, w1), Vector2(u0, w1), col, code, lift)

	func frame(pos: Vector3, face: Vector2) -> Transform3D:     # +z looks along `face`
		return Transform3D(Basis(Vector3(face.y, 0.0, -face.x), Vector3.UP, Vector3(face.x, 0.0, face.y)), pos)


## Everything for the crossings of one tile. Called by WalkGraph.build() while its floor is still open.
static func shapes(g: RefCounted) -> Dictionary:
	var by := {}
	for x: Dictionary in g.crossings:
		var p: Vector3 = x["pos"]
		var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		if not by.has(c):
			by[c] = Shape.new()
			by[c].o = Vector3(c.x * CELL, 0.0, c.y * CELL)
		_one(g, x, by[c])
	var out := {}
	for c in by:
		if not by[c].v.is_empty():
			out[c] = [by[c].v, by[c].n, by[c].c, by[c].uv, by[c].uv2]
	return out


static func _one(g: RefCounted, x: Dictionary, out: Shape) -> void:
	var pen := Pen.new()
	pen.g = g
	pen.out = out
	pen.m = x["pos"]
	pen.d = x["dir"]
	pen.s = Vector2(pen.d.y, -pen.d.x)
	pen.hw = x["hw"]
	var hw := pen.hw
	var kind: int = x["kind"]
	var one: int = x["one"]
	if kind == SIGNALS:
		x["heads"] = []
		x["men"] = []
	if x["own"]:
		return
	var y: float = g._floor(pen.m.x, pen.m.z, pen.m.y + 1.2)
	if absf(y - pen.m.y) > 1.2:
		return
	# (over both halves of a dual carriageway: lines, but no zigzags)
	var room := {1.0: LINE + 0.5, -1.0: LINE + 0.5} if x["dual"] else {1.0: g.free_ahead(pen.m, pen.d, hw), -1.0: g.free_ahead(pen.m, -pen.d, hw)}
	x["room"] = [room[1.0], room[-1.0]]
	var isl: float = clampf(hw * 0.5 - 1.15, 0.0, 0.9) if (kind == ISLAND or x["isl"]) and one == 0 else 0.0
	if isl < 0.5:
		isl = 0.0

	var tar := TAR_SMALL if hw < 4.4 else TAR

	# across the road
	if kind == ZEBRA:
		var n := maxi(5, roundi(hw * 2.0 / 0.6)) | 1
		for i in n:
			var w0 := -hw + 0.06 + (hw * 2.0 - 0.12) * i / n
			var w1 := -hw + 0.06 + (hw * 2.0 - 0.12) * (i + 1) / n
			pen.rect(-HALF, HALF, w0, w1, WHITE if i % 2 == 1 else BLACK)
	elif kind == SIGNALS or kind == MARKED:
		for u: float in [-HALF, HALF]:
			var n := int(hw * 2.0 / 0.6)
			for i in n:
				var w := -hw + (i + 0.5) * hw * 2.0 / n
				if absf(w) > isl:
					pen.rect(u - 0.06, u + 0.06, w - 0.06, w + 0.06, WHITE)

	# the road's own middle line stops short of it
	if (kind == ZEBRA or kind == SIGNALS) and one == 0 and isl == 0.0:
		for e: float in [1.0, -1.0]:
			pen.rect(e * (HALF + 0.12), e * minf(LINE + 0.4, room[e]), -0.12, 0.12, tar, 5.0, LIFT - 0.004)
		if kind == SIGNALS:
			pen.rect(-HALF + 0.08, HALF - 0.08, -0.12, 0.12, tar, 5.0, LIFT - 0.004)

	# lines before it, for each way that traffic comes
	for e: float in [1.0, -1.0]:
		if one != 0 and one != int(e):
			continue
		var lo := (-hw + 0.3) if one != 0 else (isl + 0.12 if isl > 0.0 else 0.12)
		var hi := hw - 0.3
		if room[-e] < LINE:
			continue
		if kind == ZEBRA:
			var n := maxi(2, roundi((hi - lo) / 0.75))
			for i in n:
				var a := lo + (hi - lo) * i / n
				pen.rect(-e * (LINE - 0.3), -e * (LINE - 0.1), e * a, e * (a + 0.5), WHITE)
		elif kind == SIGNALS:
			pen.rect(-e * (LINE - 0.3), -e * LINE, e * lo, e * hi, WHITE)

	# zigzags, where there is room for three marks or more
	if kind == ZEBRA or (kind == SIGNALS and x["jn"] == null):
		for e: float in [1.0, -1.0]:
			var n := mini(8, int((room[e] - LINE - 0.5) / 2.0))
			if n < 3:
				continue
			var ws := [hw - 0.72, -hw + 0.72]
			if one == 0 and hw > 2.4:
				ws.append(0.0)
				pen.rect(e * (LINE + 0.4), e * (LINE + 0.6 + n * 2.0), -0.22, 0.22, tar, 5.0, LIFT - 0.004)
			for w: float in ws:
				for i in n:
					var u0 := e * (LINE + 0.5 + i * 2.0)
					var u1 := u0 + e * 1.9
					var a := 0.13 if i % 2 == 0 else -0.13
					pen.lay(Vector2(u0, w - a - 0.05), Vector2(u1, w + a - 0.05), Vector2(u1, w + a + 0.05), Vector2(u0, w - a + 0.05), WHITE)

	# the refuge
	if isl > 0.0:
		for e: float in [1.0, -1.0]:
			_refuge(pen, e, isl)
		if x["tac"]:
			pen.rect(-1.1, 1.1, -isl + 0.05, isl - 0.05, RED if kind <= SIGNALS else BUFF, 3.0)

	# kerbs, paving, posts at either end
	var phase := fposmod(pen.m.x * 0.37 + pen.m.z * 0.71, 1.0)
	for e: float in [1.0, -1.0]:
		var road := pen.p(0.0, e * (hw - 0.3), 0.0)
		var pave := pen.p(0.0, e * (hw + 0.5), 0.0)
		if road == Vector3.INF or pave == Vector3.INF:
			continue
		var up := pave.y - road.y
		if up > 0.03 and up < 0.3:
			_dropped(pen, e)
			if x["tac"]:
				pen.rect(-1.2, 1.2, e * (hw + 0.3), e * (hw + 1.1), RED if kind <= SIGNALS else BUFF, 3.0, 0.014)
		if kind != ZEBRA and kind != SIGNALS:
			continue
		var foot := pen.p(e * -1.75, e * (hw + 0.5), 0.0)
		if foot == Vector3.INF or absf(foot.y - road.y) > 0.6:
			foot = pave + Vector3(pen.d.x, 0.0, pen.d.y) * (e * -1.75)
		if kind == ZEBRA:
			for i in 8:
				out.tube(foot, 0.055, i * 0.3, (i + 1) * 0.3, WHITE if i % 2 == 1 else BLACK)
			out.tube(foot, 0.07, 2.4, 2.46, BLACK)
			out.ball(foot + Vector3.UP * 2.62, 0.17, AMBER, 1.0, phase)
			continue
		# the pole with the man, who looks over the road, and the button box
		out.tube(foot, 0.055, 0.0, 2.75, POLE)
		var over := pen.s * -e
		var hb := pen.frame(foot + Vector3(over.x, 0.0, over.y) * 0.13 + Vector3.UP * 2.35, over)
		out.box(hb, Vector3(0.3, 0.62, 0.18), BLACK)
		for l in 2:
			out.box(hb * Transform3D(Basis(), Vector3(0.0, 0.27 - l * 0.29, 0.14)), Vector3(0.24, 0.012, 0.11), BLACK)
		(x["men"] as Array).append(hb * Transform3D(Basis(), Vector3(0.0, 0.145, 0.096)))
		# on the side the walkers come from
		var bb := pen.frame(foot + Vector3(pen.d.x, 0.0, pen.d.y) * e * 0.11 + Vector3.UP * 1.05, pen.d * e)
		out.box(bb, Vector3(0.13, 0.27, 0.1), Color(0.55, 0.4, 0.03))
		out.box(bb * Transform3D(Basis(), Vector3(0.0, 0.05, 0.052)), Vector3(0.1, 0.12, 0.008), BLACK)
		out.box(bb * Transform3D(Basis(), Vector3(0.0, -0.07, 0.056)), Vector3(0.045, 0.045, 0.02), Color(0.6, 0.6, 0.58))

	# heads for the cars, unless the junction has the game's own
	if kind == SIGNALS and x["jn"] == null:
		for e: float in [1.0, -1.0]:
			if one != 0 and one != int(e):
				continue
			for w: float in ([1.0, -1.0] if one != 0 else [1.0]):
				var f := pen.p(-e * (LINE + 0.1), e * w * (hw + 0.55), 0.0)
				if f == Vector3.INF:
					f = pen.p(0.0, e * w * (hw + 0.5), 0.0)
				if f != Vector3.INF:
					(x["heads"] as Array).append(pen.frame(f, pen.d * -e))


## A dropped kerb: a slope in kerb colour laid over the kerbstone, 2.6 m wide, with a flare either side.
static func _dropped(pen: Pen, e: float) -> void:
	var hw := pen.hw
	var last := []
	for i in 7:
		var u := -1.8 + i * 0.6
		var end := i == 0 or i == 6
		var low := pen.p(u, e * (hw - 0.05), 0.01)
		var top := pen.p(u, e * (hw + 0.22), 0.01)
		if low == Vector3.INF or top == Vector3.INF:
			last = []
			continue
		if end:      # where the kerb is at its full height
			low = pen.p(u, e * (hw - 0.01), 0.004)
			top = pen.p(u, e * (hw + 0.22), 0.004)
			if low == Vector3.INF or top == Vector3.INF:
				continue
		if not last.is_empty() and absf(top.y - low.y) < 0.35:
			var nn := (low - last[0] as Vector3).cross(top - low).normalized()
			pen.out.quad(last[0], low, top, last[1], nn if nn.y > 0.0 else -nn, RAMP)
		last = [low, top]


## Half a refuge: a kerbed block beside the way through, with a lit bollard on it.
static func _refuge(pen: Pen, e: float, r: float) -> void:
	var rim := [Vector2(1.25, -r), Vector2(2.5, -r), Vector2(2.95, -r * 0.55), Vector2(2.95, r * 0.55), Vector2(2.5, r), Vector2(1.25, r)]
	var low := []
	var top := []
	for q: Vector2 in rim:
		var a := pen.p(e * q.x, q.y, 0.0)
		if a == Vector3.INF:
			return
		low.append(a)
		top.append(a + Vector3.UP * 0.12)
	for i in rim.size():
		var j := (i + 1) % rim.size()
		var nn := (low[j] - low[i] as Vector3).cross(Vector3.UP).normalized()
		pen.out.quad(low[i], low[j], top[j], top[i], nn if nn.dot(low[i] - pen.p(e * 2.1, 0.0, 0.0)) > 0.0 else -nn, KERB)
	for i in range(1, rim.size() - 1):
		pen.out.tri(top[0], top[i], top[i + 1], Vector3.UP, KERB * 0.8)
	var f := pen.p(e * 2.2, 0.0, 0.12)
	var fr := pen.frame(f, pen.d * e)
	pen.out.box(fr * Transform3D(Basis(), Vector3(0.0, 0.05, 0.0)), Vector3(0.44, 0.1, 0.26), BLACK)
	pen.out.box(fr * Transform3D(Basis(), Vector3(0.0, 0.52, 0.0)), Vector3(0.38, 0.86, 0.2), Color(0.8, 0.8, 0.76), 2.0)
	# keep left: a white arrow on a blue disc, seen by those who come towards it
	var face := fr * Transform3D(Basis(), Vector3(0.0, 0.68, 0.104))
	for i in 12:
		var a := Vector3(cos(TAU * i / 12.0), sin(TAU * i / 12.0), 0.0) * 0.145
		var b := Vector3(cos(TAU * (i + 1) / 12.0), sin(TAU * (i + 1) / 12.0), 0.0) * 0.145
		pen.out.tri(face.origin, face * a, face * b, fr.basis.z, Color(0.01, 0.1, 0.5), 2.0)
	var ar := face * Transform3D(Basis(Vector3.BACK, -PI * 0.25), Vector3(0.0, 0.0, 0.004))      # (the arrow points down to the driver's left)
	pen.out.quad(ar * Vector3(-0.02, -0.03, 0), ar * Vector3(-0.02, 0.095, 0), ar * Vector3(0.02, 0.095, 0), ar * Vector3(0.02, -0.03, 0), fr.basis.z, WHITE, 2.0)
	pen.out.tri(ar * Vector3(-0.06, -0.02, 0), ar * Vector3(0.06, -0.02, 0), ar * Vector3(0.0, -0.1, 0), fr.basis.z, WHITE, 2.0)
