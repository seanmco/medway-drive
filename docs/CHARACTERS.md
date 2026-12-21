# Characters (2.0.0): skinned, textured people from Blender

Low-poly people to replace figure.gd's capsule/box figures: one shared rigged body (male and female), mix-and-match
clothes, hair and hats skinned to the same skeleton, 13 animations, LOD1 meshes, textured far stand-ins and hand
props. References: `docs/gemini/characters/player_sam.png`, `docs/gemini/characters/pedestrians.png`; brief in
`docs/OWNER_REQUESTS_2_0.md` section 2.

**Status: assets only.** Nothing in the game uses them yet; figure.gd / pedestrians.gd / player.gd / car_entry.gd are
untouched. The integration steps are at the end of this file.

Second pass (21 Dec 2026): realism moved into textures (every mesh is UV-unwrapped and has a baked albedo and normal
map), hair cards instead of helmet caps, reworked faces (eyelids, texture brows, painted irises), lower budgets with an
explicit LOD1, a finger curl bone, coat-skirt weights, five new clips.

## Files

| File | What |
|---|---|
| `assets/models/char_base.glb` | Skeleton + `Body_M_*` and `Body_F_*` region meshes + all 13 animations |
| `assets/models/char_parts.glb` | Same skeleton + every clothing / hair / hat / glove mesh, LOD0 (no animations) |
| `assets/models/char_lod1.glb` | Same skeleton + LOD1 of everything a pedestrian shows: `Body_?_head_lod1`, `Body_?_hands_lod1`, `<part>_lod1` |
| `assets/models/char_sam.glb` | The player, Sam: own skeleton (same bones), body regions, `Sam_hoodie`, `Sam_jeans`, `Sam_trainers`, `Sam_short`, their `_lod1` copies, all 13 animations |
| `assets/models/char_far.glb` | Static 300-tri stand-ins `Far_<name>` for beyond 40 m, with a baked texture each |
| `assets/models/char_props.glb` | `prop_shopping_bag`, `prop_handbag`, `prop_walking_stick` (static, origin = hand grip; untextured) |
| `assets/models/char_pushchair.glb` | `pushchair` (static, origin on the ground under the handlebar middle, front toward glTF +Z; untextured) |
| `assets/textures/char/*.jpg, *.png` | All character textures (see Textures). The glbs reference them by relative URI `../textures/char/<file>`; nothing is embedded |
| `tools/blender/char_build.py` | Builds and exports all of the above (log `char_build.log`, about 7.5 min with the GPU) |
| `tools/blender/char_tex.py` | UV unwrap, rasteriser, Cycles bakes, procedural fabric / skin / hair painting, hair cards |
| `tools/blender/char_common.py` | Distance-field modelling, surface nets, skeleton, skin weights, pose/IK maths |
| `tools/blender/char_parts.py` | Clothing / hair / hat definitions (sizes in metres), budgets, LOD1 targets, hair-card styles |
| `tools/blender/char_render.py`, `char_preview.py` | Preview renders, made by re-importing the exported glbs |
| `tools/blender/previews/char_*.png` | `char_sam`, `char_sam_face`, `char_faces`, `char_lineup`, `char_lineup_34`, `char_lods`, `char_coat`, `char_anims`, `char_far` |

Rebuild: `blender-launcher.exe --background --python <abs>/tools/blender/char_build.py [-- sam | peds | props]`
(no stage = everything), then `... --python <abs>/tools/blender/char_preview.py [-- sam faces lineup lods coat anims far]`,
then a Godot `--headless --import` pass.

## How they are made

Each body, garment and prop is a signed distance field: smooth unions of ellipsoids, round cones and rounded boxes
with real dimensions (head 23 cm, hip joint 0.93 m, 1.78 m tall). The field is meshed with surface nets (the dense
"high" mesh), faces hidden inside the body are dropped (cut caps at cuffs / neck / waist, hair and hat undersides,
coat-skirt floors), then it is collapse-decimated to budget (the game mesh). Skin weights come from the same
primitives (max 4 bones, left and right never mixed).

Texturing (`char_tex.py`), per unit (a body's head + hands, the rest of a body, one garment, one hairstyle):
1. Smart UV project + pack (the eyes get 2.2x texel density).
2. A numpy rasteriser writes every texel's 3D position, normal and material slot.
3. The dense mesh gets fold displacement (soft wandering creases at elbows, inner arms, waist, crotch, knees,
   ankle stacking, coat-skirt drape), then Cycles bakes from it onto the game mesh: a tangent-space normal map
   (pockets, puffer baffles, quilting, lapels, folds, lids, lips that decimation removed) and ambient occlusion
   (baked on the dense mesh's vertices with the body as occluder, then transferred).
4. numpy paints each texel from its 3D position: fabric weaves and knits (jersey marl, denim slub + twill,
   canvas, herringbone tweed with flecks, wool heather, nylon ripstop, rib knit), seams with dashed topstitching,
   pockets, belt loops, flies, rivets, zips, buttons with holes, quilting and baffle stitching, hi-vis micro-prism
   tape with edge stitching, laces with eyelets, toe caps and perforations, tread, wear and dirt; skin mottling
   and pores, cheek / nose / ear redness, lips, mouth line, nostrils, eyebrows (texture, not geometry), lash
   lines, lid creases, under-eye tone, stubble (men), finger separations, nails and palm creases on the mitten,
   eyes (sclera, radial iris, limbal ring, pupil, catch-light), hair strands following the flow of the style.
   Its height detail becomes extra normal-map detail; AO is multiplied into the albedo.

## Axes, scale, rest pose

- glTF / Godot: the character faces **+Z** (glTF convention), up +Y, feet at y = 0. figure.gd faces **-Z**, so the
  imported scene needs `rotation.y = PI` under the figure node.
- Character's left = Godot +X in the glb (after the PI turn it is -X, which is figure.gd's `_l` side).
- Built at 1.78 m (figure.gd's `height` default). Scale the instance by `height / 1.78` like figure.gd's `k`
  (Sam is 1.76 m: scale 0.989). Build (stocky) = scale X and Z by `build`, as figure.gd does.
- Rest pose: A-pose, arms 35 degrees from vertical. Always play an animation (idle at least) so nobody stands in it.

## Skeleton (23 bones; names follow Godot's SkeletonProfileHumanoid where it has one)

| Bone | Parent | figure.gd joint it replaces |
|---|---|---|
| `Hips` (head 0.95 m) | root | `hips` (seat attach point; figure.gd hip_height 0.94) |
| `Spine` | Hips | `spine` |
| `Chest` | Spine | `chest` (carry attach point) |
| `Neck` | Chest | `neck` |
| `Head` | Neck | `head_bone` (head attach point) |
| `LeftShoulder` / `RightShoulder` | Chest | (clavicle, no equivalent) |
| `LeftUpperArm` / `RightUpperArm` | Shoulder | `shoulder_l` / `shoulder_r` |
| `LeftLowerArm` / `RightLowerArm` | UpperArm | `elbow_l` / `elbow_r` |
| `LeftHand` / `RightHand` | LowerArm | `wrist_l` / `wrist_r` (hand_l / hand_r attach points) |
| `LeftFingers` / `RightFingers` (new) | Hand | (none) one curl bone for the four mitten fingers, head at the knuckles |
| `LeftUpperLeg` / `RightUpperLeg` (head 0.93 m) | Hips | `hip_l` / `hip_r` |
| `LeftLowerLeg` / `RightLowerLeg` | UpperLeg | `knee_l` / `knee_r` |
| `LeftFoot` / `RightFoot` | LowerLeg | `ankle_l` / `ankle_r` (foot_l / foot_r attach points) |
| `LeftToes` / `RightToes` | Foot | (none) |

Arm lengths: upper arm 0.29 m, forearm 0.255 m (figure.gd 0.29 / 0.26). Thigh 0.425, shin 0.415. Hand bone 8.5 cm
(wrist to knuckles); hand grip point about 7.5 cm from the wrist along the hand bone (palm centre). The thumb stays
on the hand bone. Every clip keys the finger curl (relaxed 15-20 deg, grip 65-75, fist 95); to grip a prop in a
clip that does not, override `Left/RightFingers` rotation (positive curl about the bone's own bend axis) or blend
a pose.

**Long coats** (`quilted_coat`, `parka`, `long_coat`, `tweed_coat`, `office_coat`): below 0.93 m the coat is
weighted from the hips into both thighs (up to 80 %, the near thigh more), so the hem follows the legs when walking
and lies over the thighs when sitting; check `previews/char_coat.png`.

## Meshes, LODs and triangle budgets

Body (one set per sex in char_base.glb; Sam's own set in char_sam.glb). Covered regions are hidden in game.

| Region mesh | M / F tris | Sam tris | LOD1 (head, hands) | Shown when |
|---|---|---|---|---|
| `Body_?_head` (head + neck + front halves of the eyes) | 1139 / 1137 | 1928 | 300 / 460 (Sam) | always |
| `Body_?_hands` | 359 / 338 | 520 | 109 / 160 (Sam) | unless `gloves` |
| `Body_?_torso`, `_arms`, `_legs`, `_feet` | ~660, 530, 900, 260 | same | (no LOD1) | only with nothing over them |

Parts (char_parts.glb LOD0 tris; char_lod1.glb `<name>_lod1`):

| Kind | LOD0 / LOD1 tris |
|---|---|
| tops | `hoodie` 1348/420, `tracksuit_top` 1337/399, `hivis` 1618/449 (tape bands cut in), `puffer` 1500/449, `quilted_coat` 1398/1106 (its LOD1 decimation stalls; see Known limits), `parka` 1448/450, `long_coat` 1349/430, `tweed_coat` 1349/428, `office_coat` 1299/418 |
| bottoms | `jeans` 650/220, `work_trousers` 698/240, `tracksuit_bottoms` 599/209, `office_trousers` 597/208, `leggings` 520/190 |
| shoes | `trainers` 419/119, `boots` 398/120, `boots_tall` 449/139, `shoes` 380/109 |
| hair (cap + cards / LOD1 = cap only) | `short` 536/109 (46 cards), `short_full` 632/140 (52), `long` 879/263 (46), `bun` 443/129 (36), `braids` 650/220 (no cards), `beard` 268/138 (44); bald = no hair mesh |
| hats etc. | `beanie` 300/100, `flat_cap` 320/100, `scarf` 380/119, `gloves` 379/108 |

Visible triangles per reference pedestrian (body head [+ hands unless gloves] + parts):

| Name | Body | Parts | Prop | LOD0 (was) | LOD1 |
|---|---|---|---|---|---|
| older_woman | F | quilted_coat, office_trousers, shoes, short_full, scarf, gloves | prop_shopping_bag (R hand) | 4896 (8087) | 2082 |
| teen | M | tracksuit_top, tracksuit_bottoms, trainers, short | | 4382 (6580) | 1235 |
| worker | M | hivis, work_trousers, boots, beanie, beard, gloves | | 4786 (8820) | 1436 |
| young_woman | F | long_coat, leggings, boots_tall, long, scarf | prop_handbag (L hand) | 5046 (7291) | 1537 |
| elderly_man | M | tweed_coat, office_trousers, shoes, flat_cap, scarf | prop_walking_stick (R hand) | 4518 (6710) | 1362 |
| office_woman | F | office_coat, office_trousers, shoes, braids | prop_handbag (R hand) | 4392 (6390) | 1352 |
| stocky_man | M (build 1.14) | puffer, jeans, boots, beanie, beard | | 4604 (6863) | 1422 |
| mum | F | parka, jeans, boots, bun, gloves | pushchair (both hands) | 4445 (7336) | 1314 |
| Sam (player) | own | Sam_hoodie 1888, Sam_jeans 908, Sam_trainers 587, Sam_short 844 | | 6671 (9121) | 1742 |

Where the collapse decimation stalls (hivis, quilted_coat, long, beard) the LOD1 is rebuilt from the dense mesh
with its own UVs and the LOD0 colours baked onto it (`<name>_lod1_alb.jpg`, no normal map; hi-vis tape becomes
part of the `top` texture). LOD scheme: LOD0 within ~12 m, LOD1 12-40 m (`visibility_range_begin/end` on the MeshInstance3D nodes, or swap
meshes), far stand-in beyond 40 m. LOD1 meshes share the LOD0 textures and materials (same UVs). Godot's automatic
mesh LODs (import option) can stay on as well.

## Materials, textures and tinting

Surface material names (`resource_name`) are the tint keys, exactly like figure.gd's look keys:

| Material | Tint from look key | Used on |
|---|---|---|
| `skin` | `skin` | body |
| `hair` | `hair` | hair caps, hair cards, beard (one alpha-scissor material per hairstyle) |
| `top` | `top` | all tops |
| `legs` | `legs` | all bottoms |
| `shoes` | `shoes` | shoe uppers |
| `accessory` | new key `accessory` | hats, scarf, tracksuit chest panel, hi-vis lower navy band, props |
| `gloves` | new key `gloves` | gloves |
| fixed: `eye_white` (whole eye incl. painted iris), `sole` (light), `sole_dark`, `reflective` (hi-vis tape), `fur`, `metal` | keep as exported | |

(`eye_iris` is gone: the iris and pupil are painted on the eye. Brows are painted on the skin, so they no longer
take the hair tint; they are dark brown on every face.)

Every part has its **own** textures, so the same name (`top`) now appears on many different materials. Each
textured material is a StandardMaterial3D with `albedo_texture` (+ `normal_texture`); its `albedo_color` is the
glTF baseColorFactor = the default colour of that key.

**How to tint:** the albedo of a tinted material is a near-white multiplier (pattern, seams, AO), so tint =
`albedo_color`: `var m := src.duplicate(); m.albedo_color = colour` and use it as the surface override. Cache by
(source material, colour), not by colour alone, or every garment ends up with the first garment's texture. Do NOT
replace the material with figure.gd's `_mat(colour)`: that drops the textures. The textures average about 0.85, so
colours read slightly darker than the old flat ones; multiply the look colour by ~1.15 if you want the old
brightness. Fixed materials keep `albedo_color` white (their colour is in the texture).

Hair materials are alpha scissor (glTF MASK, cutoff 0.5) and double-sided; keep that in the duplicate.

Texture files (`assets/textures/char/`), `<unit>_alb` (sRGB albedo, AO multiplied in) + `<unit>_nrm` (OpenGL
tangent normal, Godot `normal_map` import flag on):

| Unit | Size | Notes |
|---|---|---|
| `body_m_head`, `body_f_head` | 1024 | head + eyes + hands (both hands share it) |
| `body_m_body`, `body_f_body` | 512 | torso, arms, legs, feet |
| `sam_head` / `sam_body` | 2048 / 1024 | |
| each top / bottom (`hoodie`, `jeans`, ...) | 1024 | `sam_hoodie`, `sam_jeans` 2048 |
| shoes, hats, scarf, gloves | 512 | `sam_trainers` 1024 |
| hair (`short`, `long`, ...) | 1024 x 512, `_alb.png` with alpha | left half = cap (strands, ragged hairline in alpha), right half = 4 card strand strips; `sam_short` 2048 x 1024 |
| `far_<name>_alb` | 256 | far stand-in colour bake (no normal map) |

All textures have hand-written `.import` files (VRAM compressed, mipmaps, normal maps flagged). VRAM: the whole
pedestrian set is about 60 textures (mostly 1024), roughly 30-40 MB compressed with mipmaps, shared by the crowd.

## The reference pedestrians (as in previews/char_lineup.png)

Colours used in the preview are in `tools/blender/char_preview.py` (`LOOKS`). A random pedestrian is: random sex,
one top, one bottom, one pair of shoes, one hair (or none), optionally beanie / flat cap / scarf / gloves / beard
(beard on M only; hats replace short hair or sit on bald; `long`, `bun` and `braids` show under nothing).

## Animations (in char_base.glb and char_sam.glb, 30 fps, sampled every frame)

| Name | Length | Loop | Notes |
|---|---|---|---|
| `idle` | 4.00 s | yes | breathing, weight shift, small head turn |
| `walk` | 1.00 s | yes | foot-planted IK gait; feet travel 1.35 m per cycle, so `speed_scale = speed / 1.35` |
| `run` | 0.73 s | yes | `speed_scale = speed / 3.6` |
| `sit` | 2.00 s | yes | driver pose, hands on the wheel (fingers gripping), reclined 14 degrees |
| `car_get_in` | 1.50 s | no | turn, lift the left leg in, duck, slide onto the seat, bring the right leg in, settle; ends exactly on `sit` |
| `car_get_out` | 1.50 s | no | `car_get_in` played backwards; starts exactly on `sit` |
| `punch` | 0.60 s | no | right straight from a guard (fists), back to guard (cross-fade 0.1 s in and out) |
| `fall` | 1.20 s | no | knees buckle, sits down, falls on the back; ends lying (hold the last frame for knocked_down) |
| `jump` (new) | 0.90 s | no | in place: crouch 0-0.12 s, take-off 0.24 s, tucked in the air 0.3-0.62 s, landing absorb 0.72 s, stand 0.9 s. The game moves the body vertically; for long airtime pause/slow the clip between 0.30 and 0.60 s |
| `block` (new) | 1.00 s | yes | forearms up in front of the face, fists, chin tucked, staggered stance; breathing loop (cross-fade in ~0.1 s) |
| `carry_heavy` (new) | 1.00 s | yes | two-handed carry while walking, shorter steps: feet travel 1.10 m per cycle, `speed_scale = speed / 1.10`. Grips at (±0.21 m, 0.35 m forward, 1.04 m up) in the 1.78 m model (times `k`); put the box (about 0.4 m wide) between the hands, e.g. a BoneAttachment on `LeftHand` with the box centred 0.21 m toward the body midline, or fixed to the model root at (0, 1.04 k, 0.35 k) since the hands barely move |
| `get_up` (new) | 1.80 s | no | starts exactly on the last frame of `fall` (lying on the back), sits up, feet under, rises; ends on the standing pose |
| `push_pushchair` (new) | 1.00 s | yes | walk with both hands on a handlebar: grips at (±0.22, 0.50 m forward, 0.96 m up) in the 1.78 m model; feet travel 1.23 m per cycle (`speed_scale = speed / 1.23`). Place the pushchair so its handlebar (1.0 m) meets the hands (scale its height by `0.96 * k`) |

Loop flags are not stored in glTF: set `anim.loop_mode = Animation.LOOP_LINEAR` for idle / walk / run / sit /
block / carry_heavy / push_pushchair after loading (or in the import dock). Locomotion is in place (no root motion);
walk/run bob the Hips. Footsteps: walk feet strike at 0.0 s (left) and 0.5 s (right) of the cycle; run at 0.0 / 0.367 s;
carry_heavy and push_pushchair as walk.

**Car clips frame.** `sit`, `car_get_in`, `car_get_out` are authored with the character's root placed so the rest
hip height lands on the seat: `root = seat_point - 0.93 m * k` (with the figure rotated to the car's heading). At the
start of `car_get_in` (and end of `car_get_out`) the Hips are 0.55 m to the character's RIGHT and 0.44 m higher, i.e.
standing on the ground outside a UK right-hand-drive driver's door with the seat 0.49 m above the ground. Feet in
`sit` rest 0.43 m below and 0.62 m ahead of the hip joint. For a seat at another height, move the root
vertically over the first 0.65 s (get in) so the feet stay on the kerb. For the passenger (left) side, mirror the
node (`scale.x = -1` on the model) or ask for mirrored clips.

## Integration steps (for whoever wires them in)

1. Import: run `--headless --import` after any rebuild. Done 21 Dec 2026 and checked headless: char_base 12
   meshes / 23 bones / 13 clips, char_parts 28 meshes, char_lod1 32, char_sam 16 meshes / 13 clips, char_far 9;
   every surface has its albedo texture (VRAM s3tc/bptc, normal maps imported as normal maps) and the material
   names are the plain tint keys.
2. **Shared resources, built once** (e.g. a `CharLib` autoload or static vars in figure.gd): load char_base,
   char_parts, char_lod1, char_far, char_props. Instantiate each once, pull out the `MeshInstance3D` nodes by name
   into a dictionary `{name: {mesh, skin}}`, and the `AnimationPlayer`'s `AnimationLibrary` (set the seven loop
   modes here). Then free the temporary instances.
3. **A person** (replaces figure.gd `_build()` when a new `use_skinned` flag is on):
   - `var model := base.instantiate()`; `model.rotation.y = PI`; `model.scale = Vector3(build*k, k, build*k)`; add
     under the figure node. Find its `Skeleton3D` (23 bones) and `AnimationPlayer`.
   - Delete the body meshes of the other sex and the covered regions: keep `Body_<sex>_head`, and `_hands` unless
     the outfit has `gloves`.
   - For each part (LOD0 from char_parts, LOD1 `<name>_lod1` from char_lod1, and `Body_<sex>_head_lod1` /
     `_hands_lod1`): `var mi := MeshInstance3D.new(); mi.mesh = lib[name].mesh; mi.skin = lib[name].skin;` add it as
     a child of the Skeleton3D, `mi.skeleton = NodePath("..")`. LOD0 nodes: `visibility_range_end = 12`; LOD1 nodes:
     `visibility_range_begin = 12`, `visibility_range_end = 40` (add a few metres of `visibility_range_*_margin`
     and fade if you like).
   - Tint: for every surface `s` of every MeshInstance3D, read `mesh.surface_get_material(s).resource_name`; if it
     is one of skin/hair/top/legs/shoes/accessory/gloves, use a cached duplicate of that material with
     `albedo_color = colour` (see "How to tint"). Leave the fixed materials.
   - Far stand-in: add `far.Far_<silhouette>` as figure.gd already does (`visibility_range_begin = 40`), tinted the
     same way (its materials carry the same key names and a baked texture whose tinted areas are near white). For
     random pedestrians pick the far mesh closest to the outfit (coat-length tops -> `Far_young_woman` /
     `Far_elderly_man`, puffer -> `Far_stocky_man`, short tops -> `Far_teen`, `Far_worker`, pushchair -> `Far_mum`).
4. **Driving it from figure.gd's state machine**: idle -> `idle`, walk -> `walk` (speed_scale = speed / 1.35),
   run -> `run` (speed / 3.6), `sit_drive` -> `sit`, `enter_car` -> `car_get_in`, `exit_car` -> `car_get_out`,
   `punch` -> `punch`, `knocked_down` -> `fall` (hold the end), `get_up` -> `get_up`, jump / fall-in-air -> `jump`,
   block -> `block`, carry -> `carry_heavy` (speed / 1.10), mum pushing -> `push_pushchair` (speed / 1.23). Use
   `AnimationPlayer.play(name, 0.15)` for cross-fades. figure.gd's `DUR` for enter_car / exit_car is 1.0 / 0.8 s;
   the clips are 1.5 s, so set `DUR["enter_car"] = 1.5`, `DUR["exit_car"] = 1.5` or `speed_scale` the clip.
5. **Attach points**: `BoneAttachment3D` on the skeleton: `hand_l` -> LeftHand, `hand_r` -> RightHand, `foot_l/r` ->
   Left/RightFoot, `head` -> Head, `seat` -> Hips, `carry` -> Chest. Props from char_props.glb hang from their
   origin: put them under the hand attachment with the origin at the palm (about 7.5 cm along the bone from the
   wrist) and keep them upright (they are modelled hanging along -Y); curl that hand's fingers to ~70 degrees.
6. **Player** (player.gd): instance `char_sam.glb` instead (it holds Sam's LOD0 and `_lod1` meshes; hide `Sam_torso`,
   `Sam_arms`, `Sam_legs`, `Sam_feet`, and the `_lod1` ones unless you LOD the player), scale 0.989.
7. **car_entry.gd**: before `car_get_in`, put the root at `seat - 0.93*k` (car heading, character facing forward),
   play the clip while the door hinges open (door open 0.0-0.3 s, close 1.25-1.5 s; reverse for get-out). For seats
   much lower or higher than 0.49 m above ground, lerp the root height over the first 0.65 s.
8. **Budget**: LOD0 4.4-5.0k tris per dressed pedestrian, LOD1 1.2-1.5k, far 300. 80 walkers with ~15 within 12 m,
   ~40 at 12-40 m and the rest far is about 75k + 60k + 8k ≈ 145k skinned tris (was ~600k worst case). One draw
   call per surface: a pedestrian is 6-9 surfaces at LOD0/LOD1.

## Known limits (second pass)

- Faces are still low-poly distance-field heads: better eyes, lids, brows and skin colouring than the first pass,
  but the cheek-to-jaw plane is visible and everyone shares one skull; women differ by scale, softer jaw and thinner
  brows only. Read as "game NPC", not as the photographic Gemini references.
- Hands are still mittens (finger separations and nails are painted), now with a working curl bone.
- Hair: short and full styles read as hair from game distance; close up, the cards show as separate flat clumps.
  Long hair hangs straight down; braids are textured tubes without cards. Brows do not follow hair colour.
- `quilted_coat` LOD1 will not decimate below ~1100 tris (the collapse stalls even from the dense mesh), so older_woman is 2.1k at LOD1; a voxel-remesh LOD1 would fix it.
- The scarf tails are a stiff block; props and the pushchair are untextured flat colours.
- No subsurface scattering in Godot's default material: set `subsurf_scatter` on the skin duplicate if the frame
  budget allows.
