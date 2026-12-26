extends RefCounted
## The surfaces of the Rochester High Street models (ra_*, rb_*, rc_*, rs_*, the Guildhall and the Corn Exchange): which of
## the Blender material names are drawn together, and in what colour. Every surface of a model is a draw call, and one
## more in each shadow ring, so the names are brought together into a few:
##   "roch"        everything without a photo: paint, metal, glass, lit rooms and lamps. One shader (SHADER); the colour is in the
##                 mesh, and the mesh colour's alpha says what kind of surface it is (KINDS)
##   "roch_..."    a photo texture at one scale (PHOTOS); each brick's or render's own tint is in the mesh colour
## Read by tools/roch_slim_import.gd when the models are imported, and by LmRochA in the game. No other script is named
## here, so that it can be read before the game's classes are known.
## After a change to TINTS or KINDS the models must be imported again (delete their .godot/imported files, then --import).

## Kinds of plain surface, by their number (the mesh colour's alpha x 15), as the shader knows them.
enum {PAINT, SMOOTH, PANE, ROOM, LAMP, MARBLE, LIT, OPAL, GLOW, GLASS}

## Blender material name -> [kind, own colour, or "" for the one in the mesh, is the mesh's own colour linear].
const KINDS := {
	"rc_paint": [SMOOTH, "", true], "rc_glass": [PANE, "", true], "rc_inside": [ROOM, "", true],
	"rc_lamp": [LAMP, "#ffffff", true], "rc_marble": [MARBLE, "#6d3a30", true],
	"ra_far": [PAINT, "", false], "ra_lit": [LIT, "#ffffff", false], "ra_lamp": [OPAL, "#ffffff", false],
	"glow_lamp": [GLOW, "#ffffff", false], "glass": [GLASS, "#1d2430", false],
	"#1b2228": [GLASS, "#1d2430", false], "#1e2a33": [GLASS, "#1d2430", false],      # as LmChatham.BLENDER_MATS
}

## Photo surfaces drawn as one: name -> [texture, repeats per metre, average colour of the photo, how the tint is worked out].
## "like": Landmarks.pbr_like() (three quarters of the way to the wanted colour); "mean": all the way, in linear light.
const PHOTOS := {
	"roch_brick7": ["Bricks097", 0.7, "#856a54", "like"], "roch_brick6": ["Bricks097", 0.6, "#856a54", "like"],
	"roch_plaster": ["Plaster001", 0.5, "#d7d3d0", "like"], "roch_board": ["weatherboard_gemini", 0.6, "#dcdcd8", "like"],
	"roch_tile": ["clay_roof_tiles_02", 0.5, "#91502b", "like"],
	"roch_wall": ["Bricks097", 0.6, "#645241", "mean"], "roch_red": ["brick_bridge_gemini", 0.55, "#60473c", "mean"],
	"roch_stock": ["stock_brick_gemini", 0.78, "#b09c77", "mean"], "roch_mansard": ["clay_roof_tiles_02", 0.5, "#97532d", "mean"],
	"roch_slate": ["roof_slates_02", 0.4, "#948979", "mean"],
}

## Blender material name -> [one of PHOTOS, the average colour wanted].
const TINTS := {
	"rc_brick_rb": ["roch_brick7", "#8c6654"], "rc_brick_or": ["roch_brick7", "#a57a5e"], "rc_brick_br": ["roch_brick7", "#80644f"],
	"rc_brick_red": ["roch_brick7", "#985845"], "rc_brick_grey": ["roch_brick7", "#81756a"], "rc_brick_worn": ["roch_brick6", "#86604b"],
	"rc_corn": ["roch_brick6", "#a05c42"], "rc_corn_dk": ["roch_brick6", "#7c4a38"],     # the last two: Corn Exchange
	"rc_carved": ["roch_plaster", "#c4b083"], "rc_ochre": ["roch_plaster", "#d6ac5c"], "rc_cream": ["roch_plaster", "#e8d6ab"],
	"rc_render": ["roch_plaster", "#eeece4"], "rc_pale": ["roch_plaster", "#d9dbe2"], "rc_grey": ["roch_plaster", "#aba08b"],
	"rc_brick_dk": ["roch_brick7", "#7d5442"], "rc_brick_soot": ["roch_brick7", "#85745a"], "rc_stone_pale": ["roch_plaster", "#dcd7c8"],      # the stone bank
	"rc_board_cream": ["roch_board", "#dccfaf"], "rc_board_white": ["roch_board", "#eceae4"], "rc_board_brown": ["roch_board", "#4b4139"],
	"rc_tile": ["roch_tile", "#5f4a3c"],
	"ra_wall": ["roch_wall", "#4f453b"], "ra_walldk": ["roch_wall", "#473d34"], "ra_ring": ["roch_wall", "#6e6759"],
	"ra_brown": ["roch_wall", "#54442f"], "ra_wing": ["roch_wall", "#6c4d3c"], "ra_guild": ["roch_wall", "#5c4335"], "ra_next": ["roch_wall", "#5f4a3b"],
	"ra_orange": ["roch_red", "#7f4f3f"], "ra_wallred": ["roch_red", "#8a5846"], "ra_tower": ["roch_red", "#623a2f"],
	"ra_buff": ["roch_stock", "#a89873"], "ra_buff2": ["roch_stock", "#b5a57e"],
	"ra_tile": ["roch_mansard", "#694a3d"], "ra_mansard": ["roch_mansard", "#4a3c36"], "ra_slate": ["roch_slate", "#4d5055"],
}

## See-through surfaces: they throw no shadow.
const CLEAR := ["rc_clear"]

const SHADER := "shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
global uniform float night;
varying flat int kind;
void vertex() {
	kind = int(COLOR.a * 15.0 + 0.5);
	COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.85;
	if (kind == 1) {             // smooth paint
		ROUGHNESS = 0.62;
	} else if (kind == 2) {      // window panes: dark by day; at night the rooms marked in the mesh colour are lit
		ALBEDO = vec3(0.022, 0.03, 0.042);
		METALLIC = 0.35;
		ROUGHNESS = 0.2;
		EMISSION = COLOR.rgb * night * 0.6;
	} else if (kind == 3) {      // what stands behind the shop windows, lit after dark
		ROUGHNESS = 0.9;
		EMISSION = COLOR.rgb * (vec3(0.05) + vec3(1.0, 0.72, 0.42) * night * 0.5);
	} else if (kind == 4) {      // shop lanterns
		ALBEDO = vec3(0.8, 0.76, 0.64);
		ROUGHNESS = 0.15;
		EMISSION = vec3(1.0, 0.7, 0.38) * 2.6 * night;
	} else if (kind == 5) {      // polished marble
		ROUGHNESS = 0.22;
	} else if (kind == 6) {      // dark glass by day, a warm room behind it after dark
		ALBEDO = vec3(0.011, 0.016, 0.021);
		ROUGHNESS = 0.12;
		EMISSION = vec3(1.0, 0.52, 0.2) * 0.45 * night;
	} else if (kind == 7) {      // opal lamps, pale by day and alight after dark
		ALBEDO = vec3(0.76, 0.72, 0.6);
		ROUGHNESS = 0.4;
		EMISSION = vec3(1.0, 0.68, 0.32) * 2.2 * night;
	} else if (kind == 8) {      // street lanterns and lamp heads
		ALBEDO = vec3(0.72, 0.7, 0.62);
		ROUGHNESS = 0.15;
		EMISSION = vec3(1.0, 0.72, 0.4) * 2.4 * night;
	} else if (kind == 9) {      // Landmarks' plain glass
		METALLIC = 0.3;
		ROUGHNESS = 0.38;
	}
}
"


## The colour a photo is multiplied by to come out as the wanted colour, in linear light (it may be over 1).
static func tint(key: String) -> Color:
	var p: Array = PHOTOS[TINTS[key][0]]
	var want := Color(TINTS[key][1])
	var mean := Color(p[2])
	if p[3] == "mean":
		want = want.srgb_to_linear()
		mean = mean.srgb_to_linear()
		return Color(want.r / mean.r, want.g / mean.g, want.b / mean.b)
	var t := Color(clampf(want.r / maxf(mean.r, 0.05), 0.2, 2.2), clampf(want.g / maxf(mean.g, 0.05), 0.2, 2.2), clampf(want.b / maxf(mean.b, 0.05), 0.2, 2.2))
	return t.lerp(Color.WHITE, 0.25).srgb_to_linear()


## The brightest of a photo surface's tints, channel by channel: the material's own colour. Mesh colours are parts of it, as
## they cannot go over 1.
static func base(photo: String) -> Color:
	var out := Color(0, 0, 0)
	for k: String in TINTS:
		if TINTS[k][0] == photo:
			var t := tint(k)
			out = Color(maxf(out.r, t.r), maxf(out.g, t.g), maxf(out.b, t.b))
	return out


## Where a Blender surface goes: [name it is drawn under, its mesh colour (sRGB, alpha = kind), is the colour in the mesh to be
## kept, is that one linear], or [] if it stays as it is.
static func place(key: String) -> Array:
	if TINTS.has(key):
		var t := tint(key)
		var b := base(TINTS[key][0])
		return [TINTS[key][0], Color(t.r / b.r, t.g / b.g, t.b / b.b).linear_to_srgb(), false, false]
	if KINDS.has(key):
		var c := Color(KINDS[key][1]) if KINDS[key][1] != "" else Color.WHITE
		return ["roch", Color(c, KINDS[key][0] / 15.0), KINDS[key][1] == "", KINDS[key][2]]
	if key.begins_with("#"):
		return ["roch", Color(Color(key), PAINT / 15.0), false, false]
	return []