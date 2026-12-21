# Crimean War Memorial Arch (Brompton Barracks) - Blender model

- Reference: `docs/gemini/landmarks/crimean_arch.png` (Gemini). Its low wing walls, iron gates and railings
  are not modelled (they lie outside the arch and the gates would block the openings); the body follows the real
  1860-61 Portland-stone arch and the sizes of the old box builder.
- Script: `tools/blender/lm_crimean_arch.py` (log `tools/blender/crimean_arch.log`)
- Model: `assets/models/crimean_arch.glb` - 4662 triangles, 4 materials
- Preview: `tools/blender/previews/crimean_arch.png`. Set env `CA_CAM="x,y,z"` before running to render another
  direction.

## What is modelled

Free-standing pale stone triumphal arch, 13.6 m wide and 4.2 m deep (`ch_ashlar_lt`), on a grey stone plinth
(`ch_greystone`). Tall round-headed centre opening 4.4 m wide (springing 5.3, crown 7.5 m) with a ribbed vault,
archivolt, keystone, imposts and spandrel roundels; two round-headed side openings 1.9 m wide (springing 3.5, crown
4.45 m) with archivolts and keystones. Engaged Corinthian columns on pedestals either side of the centre arch on
both faces, pilasters on the outer piers, sunk panels with laurel wreaths above the side arches, tall sunk panels on
the end faces. Full entablature (architrave, frieze, modillioned cornice) breaking forward over the columns; attic
storey with an inscription panel (bronze letter bands) on both faces and wreathed end blocks over the outer piers;
attic cornice and a crowning block with its own cornice. Smooth dressed mouldings, columns and archivolts use the
flat colour `#d9d1bf`; lettering `#4d463c`.

## Placement

Origin = the old builder's kit centre (the arch is not in the map data, tile t_0_-1 has no footprint for it):
OX, OZ = 262.1, -351.4. Ground Y0 = 37.9 = LIDAR ground at the centre (38.10) less 0.2, as the old builder
(`Terrain.height(c) - 0.2`); the corners read 38.05-38.18 and the piers go 0.4 m below Y0. The model is turned
onto the builder's u axis, game (0.400, -0.916), in the mesh itself, so no node rotation.

```gdscript
LmChatham._blender("crimean_arch.glb", "Crimean War Memorial Arch", 262.1, 37.9, -351.4,
	[257.3, -346.0, 258.0, -347.5, 262.0, -345.8, 261.4, -344.2], 50.5)
```

- foot (game x, z): `_blender` walls a single ring, and any single ring round more than one pier would wall off an
  opening. So `foot` is the first pier only (outer pier at u -6.9..-5.2, v +-2.2, plinth included); the other three
  piers get the same walls from the small loop below, which keeps the centre opening (4.2 m clear) drivable and both
  side openings (1.7 m clear) walkable, as the old builder did.
  - pier 2 (inner, u -3.5..-2.1, v +-2.7 to take in the column pedestals and bases, which stand 0.5 m proud of
    the pier faces): `[258.2, -349.3, 258.8, -350.6, 263.7, -348.4, 263.2, -347.1]`
  - pier 3 (inner, u 2.1..3.5, v +-2.7): `[260.5, -354.4, 261.0, -355.7, 266.0, -353.5, 265.4, -352.2]`
  - pier 4 (outer, u 5.2..6.9): `[262.2, -357.0, 262.8, -358.6, 266.9, -356.8, 266.2, -355.3]`
- top: 50.5 absolute = Y0 + 12.56 (top of the crowning block's cornice). Attic cornice Y0 + 11.52, entablature
  top Y0 + 9.4, piers Y0 + 8.0.

## SKIP

None. The arch is not a mapped building (no footprint in `data/tiles/t_0_-1.json`), so nothing generic is built
there and no `SKIP` entry is needed in `LmMaritime.SKIP`.

## Wiring it in (scripts/lm_maritime.gd)

`factories()` case `"0_-1"` keeps `out.append(func(): return _crimean_arch())`. Replace the whole function,
lines 833-854 (from the `static func _crimean_arch() -> Node3D:` line to
`return _done(k, "Crimean War Memorial Arch")`; the doc comment on lines 830-832 can say "Blender model") with:

```gdscript
static func _crimean_arch() -> Node3D:
	var root := LmChatham._blender("crimean_arch.glb", "Crimean War Memorial Arch", 262.1, 37.9, -351.4,
		[257.3, -346.0, 258.0, -347.5, 262.0, -345.8, 261.4, -344.2], 50.5)
	# _blender walls one ring (pier 1); the other three piers get their own walls so the openings stay open
	var faces := PackedVector3Array()
	for foot: Array in [[258.2, -349.3, 258.8, -350.6, 263.7, -348.4, 263.2, -347.1],
			[260.5, -354.4, 261.0, -355.7, 266.0, -353.5, 265.4, -352.2],
			[262.2, -357.0, 262.8, -358.6, 266.9, -356.8, 266.2, -355.3]]:
		for i in 4:
			var a := Vector2(foot[i * 2], foot[i * 2 + 1])
			var b := Vector2(foot[(i + 1) % 4 * 2], foot[(i + 1) % 4 * 2 + 1])
			faces.append_array([Vector3(a.x, 37.9, a.y), Vector3(b.x, 37.9, b.y), Vector3(b.x, 50.5, b.y),
					Vector3(a.x, 37.9, a.y), Vector3(b.x, 50.5, b.y), Vector3(a.x, 50.5, a.y)])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	var body := StaticBody3D.new()
	body.add_child(cs)
	root.add_child(body)
	return root
```

`mt_ashlar` in `_materials()` is then unused by this file (harmless to keep).
