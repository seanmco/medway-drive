extends RefCounted
## The surfaces of the models along the High Street from Rochester Bridge to Chatham (ra_*, rb_*, rc_*, rs_*, sw_*, sx_*, sv_re_*,
## se2_*, sb_*, s2_*, the Guildhall and the Corn Exchange). Every surface of a model is a draw call, and one more in each shadow
## ring, so all of a building's Blender surfaces are drawn as ONE, "roch", with one shader (SHADER) and one texture array of
## the photos (assets/tex/roch_array, made by tools/make-roch-array.ps1). The mesh carries what differs: the mesh colour is the
## surface's average colour, its alpha x 255 says what the surface is (a number of the enum, or 32 + layer + 20 x style), and
## the UVs run along each wall and up it, or along the street for paving. Only see-through glass stays a surface of its own.
## Read by tools/roch_slim_import.gd when the models are imported, and by LmRochA in the game. No other script is named
## here, so that it can be read before the game's classes are known.
## After a change to SURF, KINDS or DRAWN the models must be imported again (delete their .godot/imported files, then --import).

const ARRAY := "res://assets/tex/roch_array/"

## Kinds of plain surface, as the shader knows them.
enum {PAINT, SMOOTH, PANE, ROOM, LAMP, MARBLE, LIT, OPAL, GLOW, GLASS, SKYPANE, LEADED, COLOURLIGHT, WINDOW, SHOPWINDOW}

## Blender material name -> [kind, own colour, or "" for the one in the mesh, is the mesh's own colour linear].
const KINDS := {
	"rc_paint": [SMOOTH, "", true], "rc_glass": [PANE, "", true], "rc_inside": [ROOM, "", true],
	"rc_lamp": [LAMP, "#ffffff", true], "rc_marble": [MARBLE, "#6d3a30", true],
	"se_paint": [SMOOTH, "", true], "se_glass": [PANE, "", true], "se_inside": [ROOM, "", true], "se_lamp": [LAMP, "#ffffff", true],
	"ra_far": [PAINT, "", false], "ra_lit": [LIT, "#ffffff", false], "ra_lamp": [OPAL, "#ffffff", false],
	"rb_paint": [SMOOTH, "", false], "rb_glass": [WINDOW, "#ffffff", false], "rb_shop": [SHOPWINDOW, "#ffffff", false],
	"glow_lamp": [GLOW, "#ffffff", false], "glass": [GLASS, "#1d2430", false],
	"#1b2228": [GLASS, "#1d2430", false], "#1e2a33": [GLASS, "#1d2430", false],      # as LmChatham.BLENDER_MATS
	"sx_glass": [SKYPANE, "", true], "se2_lead_lit": [LEADED, "#ffffff", false], "sb_glow": [COLOURLIGHT, "", true],
}

## The layers of the texture array and each photo's average colour in linear light (printed by tools/make-roch-array.ps1).
const LAYERS := {
	"Bricks097": [0, 0.2536, 0.1685, 0.1054], "stock_brick_gemini": [1, 0.4322, 0.3313, 0.1829], "brick_bridge_gemini": [2, 0.1156, 0.0631, 0.0453],
	"Plaster001": [3, 0.6797, 0.6532, 0.6300], "weatherboard_gemini": [4, 0.6734, 0.6708, 0.6545], "clay_roof_tiles_02": [5, 0.3108, 0.0864, 0.0269],
	"roof_slates_02": [6, 0.2947, 0.2516, 0.1925], "slate_gemini": [7, 0.1028, 0.1165, 0.1382], "castle_wall_slates": [8, 0.2782, 0.2300, 0.1528],
	"large_sandstone_blocks_01": [9, 0.2999, 0.2448, 0.1491], "flint_gemini": [10, 0.2245, 0.2103, 0.1954], "Concrete048": [11, 0.3627, 0.3147, 0.2435],
	"PavingStones099": [12, 0.2527, 0.2535, 0.2303], "yellow_brick": [13, 0.4021, 0.2767, 0.1734], "grass_bank_gemini": [14, 0.1360, 0.1437, 0.0562],
}
enum {BLOCKS = 15, SETTS, HUNG, HERRINGBONE, PLAIN}

## Average colours the game's Landmarks.TEX_MEAN gives these photos: the tints below were chosen against them.
const TEX_MEAN := {"castle_wall_slates": "#8a7e66", "large_sandstone_blocks_01": "#928568", "yellow_brick": "#a5896b",
	"Bricks097": "#856a54", "roof_slates_02": "#908675", "clay_roof_tiles_02": "#91502b", "Plaster001": "#d7d3d0", "Concrete048": "#a29887",
	"PavingStones099": "#898982", "flint_gemini": "#75716e", "slate_gemini": "#595f66", "weatherboard_gemini": "#dcdcd8",
	"brick_bridge_gemini": "#5d4438", "stock_brick_gemini": "#ab9873", "grass_bank_gemini": "#5f6339"}

## Styles: [contrast of the photo, how much of its own colour is kept, roughness, depth of its relief].
enum {PHOTO, BRICK, SOFTBRICK, SOFTPLASTER, SOFTROUGH, PAINTED, GLAZED, GLAZEDBRICK, CUT, GLAZEDTILE, VAULT}
const STYLES := [[1.0, 1.0, 0.95, 0.5], [1.0, 1.0, 0.95, 0.3], [0.52, 0.6, 0.9, 0.5], [0.7, 0.6, 0.9, 0.5], [0.8, 0.6, 0.9, 0.5], [0.12, 0.6, 0.85, 0.35],
	[0.2, 0.6, 0.25, 0.4], [1.0, 1.0, 0.3, 0.3], [1.0, 1.0, 0.88, 0.4], [1.0, 1.0, 0.16, 0.3], [1.0, 1.0, 0.9, 0.3]]

## Photo surfaces: Blender material name -> [photo, repeats a metre, colour wanted, how: as Landmarks.pbr_like(), three quarters
## of the way to the colour (nothing said); "mean": all the way; "div": as sv_roch_east; "raw": the colour multiplies the photo].
const SURF := {
	"rc_brick_rb": ["Bricks097", 0.7, "#8c6654"], "rc_brick_or": ["Bricks097", 0.7, "#a57a5e"], "rc_brick_br": ["Bricks097", 0.7, "#80644f"],
	"rc_brick_red": ["Bricks097", 0.7, "#985845"], "rc_brick_grey": ["Bricks097", 0.7, "#81756a"], "rc_brick_worn": ["Bricks097", 0.6, "#86604b"],
	"rc_corn": ["Bricks097", 0.6, "#a05c42"], "rc_corn_dk": ["Bricks097", 0.6, "#7c4a38"], "rc_carved": ["Plaster001", 0.5, "#c4b083"],
	"rc_ochre": ["Plaster001", 0.5, "#d6ac5c"], "rc_cream": ["Plaster001", 0.5, "#e8d6ab"], "rc_render": ["Plaster001", 0.5, "#eeece4"],
	"rc_pale": ["Plaster001", 0.5, "#d9dbe2"], "rc_grey": ["Plaster001", 0.5, "#aba08b"], "rc_brick_dk": ["Bricks097", 0.7, "#7d5442"],
	"rc_brick_soot": ["Bricks097", 0.7, "#85745a"], "rc_stone_pale": ["Plaster001", 0.5, "#dcd7c8"], "rc_board_cream": ["weatherboard_gemini", 0.6, "#dccfaf"],
	"rc_board_white": ["weatherboard_gemini", 0.6, "#eceae4"], "rc_board_brown": ["weatherboard_gemini", 0.6, "#4b4139"], "rc_tile": ["clay_roof_tiles_02", 0.5, "#5f4a3c"],
	"ra_wall": ["Bricks097", 0.6, "#4f453b", "mean"], "ra_walldk": ["Bricks097", 0.6, "#473d34", "mean"], "ra_ring": ["Bricks097", 0.6, "#6e6759", "mean"],
	"ra_brown": ["Bricks097", 0.6, "#54442f", "mean"], "ra_wing": ["Bricks097", 0.6, "#6c4d3c", "mean"], "ra_guild": ["Bricks097", 0.6, "#5c4335", "mean"],
	"ra_next": ["Bricks097", 0.6, "#5f4a3b", "mean"], "ra_orange": ["brick_bridge_gemini", 0.55, "#7f4f3f", "mean"],
	"ra_wallred": ["brick_bridge_gemini", 0.55, "#8a5846", "mean"], "ra_tower": ["brick_bridge_gemini", 0.55, "#623a2f", "mean"],
	"ra_buff": ["stock_brick_gemini", 0.78, "#a89873", "mean"], "ra_buff2": ["stock_brick_gemini", 0.78, "#b5a57e", "mean"],
	"ra_tile": ["clay_roof_tiles_02", 0.5, "#694a3d", "mean"], "ra_mansard": ["clay_roof_tiles_02", 0.5, "#4a3c36", "mean"],
	"ra_slate": ["roof_slates_02", 0.4, "#4d5055", "mean"],
	"rc_ashlar": ["large_sandstone_blocks_01", 0.75, "#8a7f69"], "rc_rubble": ["castle_wall_slates", 0.5, "#8a7b61"], "rc_flint": ["flint_gemini", 0.8, "#6e6556"],
	"sw_crown": ["stock_brick_gemini", 0.78, "#b8a580", "mean"], "sw_block": ["stock_brick_gemini", 0.78, "#bba883", "mean"],
	"sw_pub": ["brick_bridge_gemini", 0.55, "#c08259", "mean"], "sw_mews": ["brick_bridge_gemini", 0.55, "#ab7458", "mean"],
	"sw_yellow": ["stock_brick_gemini", 0.78, "#a08c68", "mean"], "sw_pantile": ["clay_roof_tiles_02", 0.5, "#8c4a33", "mean"],
	"sw_tower": ["brick_bridge_gemini", 0.55, "#85533f", "mean"], "sw_quoin": ["brick_bridge_gemini", 0.55, "#9c4c34", "mean"],
	"sw_ring": ["stock_brick_gemini", 0.78, "#8a744f", "mean"], "sw_wall": ["Bricks097", 0.6, "#43372c", "mean"], "sw_wing": ["brick_bridge_gemini", 0.55, "#bb9c82", "mean"],
	"sw_rear": ["stock_brick_gemini", 0.78, "#8b6a52", "mean"], "sw_skirt": ["stock_brick_gemini", 0.78, "#a28a68", "mean"], "sw_next": ["Bricks097", 0.6, "#6d4836", "mean"],
	"sw_guild": ["Bricks097", 0.6, "#66483a", "mean"],
	"sx_taupe": ["weatherboard_gemini", 0.6, "#c6a68e"], "sx_brown": ["weatherboard_gemini", 0.6, "#5d4636"], "sx_rubble": ["castle_wall_slates", 0.5, "#957c5b"],
	"sx_honey": ["Plaster001", 0.6, "#efd2a6"], "sx_bank": ["Plaster001", 0.6, "#e8c298"], "sx_hotel": ["Plaster001", 0.5, "#f6e4c2"],
	"sx_flank": ["Plaster001", 0.35, "#a99d84"], "sx_flank_dk1": ["Plaster001", 0.35, "#a0947b"], "sx_flank_dk2": ["Plaster001", 0.35, "#978b73"],
	"sx_buff": ["Plaster001", 0.5, "#ccb78f"], "sx_buff2": ["Plaster001", 0.5, "#a28f6e"], "sx_red36": ["Bricks097", 0.7, "#8d4c3b"], "sx_stock": ["Bricks097", 0.7, "#79583f"],
	"sx_gold": ["Bricks097", 0.7, "#957448"], "sx_orange": ["Bricks097", 0.7, "#c65a34"], "sx_orange2": ["Bricks097", 0.7, "#ab5a3c"], "sx_fish": ["Bricks097", 0.7, "#bd754a"],
	"se_red": ["stock_brick_gemini", 0.7, "#a05e48", "div"], "se_plain": ["stock_brick_gemini", 0.7, "#9a654e", "div"], "se_pale": ["stock_brick_gemini", 0.7, "#a67a62", "div"],
	"se_patch": ["Bricks097", 0.8, "#a07157", "div"], "se_orange": ["stock_brick_gemini", 0.7, "#a06a50", "div"], "se_chequer": ["Bricks097", 0.8, "#8b5b46", "div"],
	"se_brown": ["stock_brick_gemini", 0.7, "#7d5442", "div"], "se_dark": ["stock_brick_gemini", 0.7, "#7c4c3a", "div"],
	"se_soft": ["stock_brick_gemini", 0.65, "#985f49", "div"], "se_redbrown": ["stock_brick_gemini", 0.7, "#7f5842", "div"],
	"se_dkbrown": ["stock_brick_gemini", 0.7, "#6d5342", "div"], "se_yellow": ["stock_brick_gemini", 0.7, "#8f6f4e", "div"],
	"se_ystock": ["stock_brick_gemini", 0.7, "#8e784f", "div"], "se_range": ["stock_brick_gemini", 0.7, "#a5674c", "div"],
	"se_brew": ["stock_brick_gemini", 0.7, "#9b6b52", "div"], "se_soot": ["stock_brick_gemini", 0.7, "#85745a", "div"], "se_stock": ["stock_brick_gemini", 0.9, "#b8945f", "div"],
	"se_modern": ["stock_brick_gemini", 0.8, "#a97557", "div"], "se_modred": ["stock_brick_gemini", 0.8, "#965c44", "div"],
	"se_rub": ["stock_brick_gemini", 1.1, "#a5573f", "div"], "se_board": ["weatherboard_gemini", 0.6, "#6f655a", "div"],
	"se_board_white": ["weatherboard_gemini", 0.6, "#eceae4", "div"], "se_render": ["Plaster001", 0.5, "#e6e4dd", "div"], "se_cream": ["Plaster001", 0.5, "#ecd9b0", "div"],
	"se_offwhite": ["Plaster001", 0.5, "#eae4d6", "div"], "se_ashlar": ["Plaster001", 0.6, "#dcd7c8", "div"], "se_rubble": ["Concrete048", 0.5, "#9c9078", "div"],
	"se_tile": ["clay_roof_tiles_02", 0.5, "#66493a", "div"], "se_paving": ["PavingStones099", 0.5, "#a8a294", "div"], "se_flags": ["PavingStones099", 0.4, "#8f8b82", "div"],
	"se_setts": ["PavingStones099", 1.6, "#7f7a72", "div"],
	"se2_stock": ["stock_brick_gemini", 0.7, "#98866c"], "se2_stock_dk": ["stock_brick_gemini", 0.7, "#6f604d"], "se2_stock_gold": ["stock_brick_gemini", 0.7, "#a08a63"],
	"se2_red": ["Bricks097", 0.7, "#985b45"], "se2_redbrown": ["Bricks097", 0.7, "#7a4a3a"], "se2_red_worn": ["Bricks097", 0.6, "#9c6350"],
	"se2_orange": ["Bricks097", 0.7, "#b8562f"], "se2_po": ["Bricks097", 0.7, "#6b5241"], "se2_dark": ["Bricks097", 0.7, "#6a3c32"], "se2_office": ["Bricks097", 0.7, "#b39f7a"],
	"se2_green": ["stock_brick_gemini", 0.9, "#98a53a"], "se2_cream": ["Plaster001", 0.5, "#e6dcc2"], "se2_villa": ["Plaster001", 0.4, "#b9b0a2"],
	"se2_buff": ["Plaster001", 0.6, "#c4aa7c"], "se2_plaster": ["Plaster001", 0.5, "#efece4"], "se2_moss": ["clay_roof_tiles_02", 0.5, "#5f5647"],
	"se2_hung": ["roof_slates_02", 0.8, "#b5573a"], "se2_eg_brick": ["Bricks097", 0.7, "#985840"], "se2_eg_wash": ["Bricks097", 0.7, "#c9ae9a"],
	"se2_eg_tower": ["Bricks097", 0.7, "#ad6243"], "se2_board_brown": ["weatherboard_gemini", 0.6, "#66564a", "raw"], "se2_ochre": ["weatherboard_gemini", 0.6, "#b98a45"],
	"se2_board_black": ["weatherboard_gemini", 0.6, "#33363c", "raw"],
	"sb_wall": ["stock_brick_gemini", 0.7, "#4f433c"], "sb_wall_dk": ["stock_brick_gemini", 0.7, "#352e2b"], "sb_cope": ["large_sandstone_blocks_01", 0.5, "#8d867a"],
	"sb_tar": ["Concrete048", 0.4, "#3c3e41"], "sb_kerb": ["Concrete048", 0.5, "#8b8982"], "sb_brown": ["stock_brick_gemini", 0.8, "#86643f"],
	"sb_dark": ["stock_brick_gemini", 0.8, "#54443a"], "sb_yellow": ["stock_brick_gemini", 0.8, "#987649"], "sb_lime": ["stock_brick_gemini", 0.8, "#b9a27c"],
	"sb_ochre": ["stock_brick_gemini", 0.8, "#93603f"], "sb_dkbrown": ["stock_brick_gemini", 0.8, "#6b4f38"], "sb_ybrick": ["yellow_brick", 0.6, "#ad9058"],
	"sb_whitebrick": ["Plaster001", 0.4, "#cfcdc6"], "sb_buff": ["stock_brick_gemini", 0.8, "#9c7c50"], "sb_red": ["brick_bridge_gemini", 0.55, "#ad7558"],
	"sb_redbrown": ["brick_bridge_gemini", 0.55, "#7a5142"], "sb_orange": ["brick_bridge_gemini", 0.55, "#c9805e"], "sb_viad": ["stock_brick_gemini", 0.7, "#3b322e"],
	"sb_plum": ["brick_bridge_gemini", 0.55, "#7a5a52"], "sb_band": ["brick_bridge_gemini", 0.55, "#4e3330"], "sb_stone": ["Plaster001", 0.6, "#d9ccab"],
	"sb_white": ["Plaster001", 0.5, "#ebeae4"], "sb_cream": ["Plaster001", 0.5, "#dccda4"], "sb_tan": ["Plaster001", 0.4, "#a98f70"],
	"sb_greyren": ["Plaster001", 0.4, "#c9c9c4"], "sb_blue": ["Plaster001", 0.5, "#8b9aa6"], "sb_board": ["weatherboard_gemini", 0.6, "#e9e8e2"],
	"sb_char": ["weatherboard_gemini", 0.6, "#2f343b"], "sb_tile": ["clay_roof_tiles_02", 0.5, "#4f3d33"], "sb_slate": ["slate_gemini", 0.45, "#4b4f56"],
	"sb_flat": ["Concrete048", 0.3, "#5c5d5e"], "s2_flat": ["Concrete048", 0.3, "#5c5d5e"], "sb_hedge": ["grass_bank_gemini", 0.6, "#41592c"],
	"ch_ashlar_lt": ["large_sandstone_blocks_01", 0.75, "#e2d6b8"], "ch_ashlar_base": ["large_sandstone_blocks_01", 0.4, "#a39a84"], "ch_rag": ["castle_wall_slates", 0.33, "#857f72"],
	"ch_slate": ["roof_slates_02", 0.4, "#585c64"], "ch_tile": ["clay_roof_tiles_02", 0.5, "#7a4a36"], "ch_render": ["Plaster001", 0.5, "#ecebe4"],
	"ch_paving": ["PavingStones099", 0.5, "#9a9a92"], "eg_plaster": ["Plaster001", 0.5, "#f3f0e8"],
}
## Photo surfaces whose colour is in the mesh: [photo, repeats a metre, brightness of the photo, or 0 if the mesh has the average
## colour itself, style, is the mesh's colour linear].
const OWN := {
	"rb_brick": ["Bricks097", 0.8, 1.3, BRICK, false], "rb_stock": ["stock_brick_gemini", 0.8, 1.2, BRICK, false], "rb_plaster": ["Plaster001", 0.5, 1.25, PHOTO, false],
	"rb_stone": ["Plaster001", 0.3, 1.25, PHOTO, false], "rb_tile": ["clay_roof_tiles_02", 0.5, 1.3, PHOTO, false], "rb_slate": ["slate_gemini", 0.45, 1.3, PHOTO, false],
	"rb_board": ["weatherboard_gemini", 0.5, 1.15, PHOTO, false],
	"s2_brick": ["Bricks097", 0.7, 0.0, SOFTBRICK, true], "s2_stock": ["Bricks097", 0.7, 0.0, SOFTBRICK, true], "s2_rend": ["Plaster001", 0.5, 0.0, SOFTPLASTER, true],
	"s2_rough": ["Concrete048", 0.8, 0.0, SOFTROUGH, true], "s2_ptd": ["Bricks097", 0.7, 0.0, PAINTED, true], "s2_glaze": ["Bricks097", 0.7, 0.0, GLAZED, true],
	"s2_tile": ["clay_roof_tiles_02", 0.5, 0.0, SOFTPLASTER, true], "s2_slate": ["slate_gemini", 0.45, 0.0, SOFTROUGH, true], "s2_flint": ["flint_gemini", 0.5, 0.0, PHOTO, true],
	"s2_rag": ["castle_wall_slates", 0.45, 0.0, SOFTROUGH, true], "s2_leaf": ["grass_bank_gemini", 0.9, 0.0, PHOTO, true], "s2_board": ["weatherboard_gemini", 0.6, 0.0, PHOTO, true],
}
## Drawn patterns: [layer, style, size of one stone along and up (m), its colour in linear light, "" on a wall or "street" on the
## ground, where the mesh colour's red and green are the street's direction], and for paving a second row for where blue is high.
const DRAWN := {
	"rc_glaze": [[BLOCKS, GLAZEDTILE, 0.22, 0.15, Color(0.09, 0.024, 0.016), ""]],
	"se_stone": [[BLOCKS, CUT, 0.82, 0.36, Color(0.597, 0.539, 0.407), ""]],
	"se_hung": [[HUNG, CUT, 0.17, 0.115, Color(0.165, 0.074, 0.05), ""]],
	"se_blue": [[BLOCKS, PAINTED, 0.225, 0.075, Color(0.114, 0.165, 0.238), ""]],
	"se_greyblue": [[BLOCKS, PAINTED, 0.225, 0.075, Color(0.367, 0.392, 0.407), ""]],
	"sb_vault": [[BLOCKS, VAULT, 0.23, 0.075, Color(0.085, 0.052, 0.037), ""]],
	"sb_flag": [[BLOCKS, CUT, 0.6, 0.6, Color(0.24, 0.219, 0.187), "street"], [BLOCKS, CUT, 0.2, 0.1, Color(0.3, 0.236, 0.173), "street"]],
	"s2_flag": [[BLOCKS, CUT, 0.75, 0.6, Color(0.262, 0.24, 0.207), "street"]],
	"sb_sett": [[SETTS, CUT, 0.16, 0.112, Color(0.153, 0.153, 0.153), "street"], [SETTS, CUT, 0.16, 0.112, Color(0.178, 0.137, 0.101), "street"]],
	"sb_herring": [[HERRINGBONE, CUT, 0.1, 0.1, Color(0.143, 0.079, 0.059), "street"]],
}
const CELLS := 16                        # stones across one repeat of a drawn pattern

## See-through surfaces, all drawn as "rc_clear": they throw no shadow. And what is behind them: nor does that.
const CLEAR := ["rc_clear", "se_clear"]
const INSIDE := ["rc_inside", "se_inside"]

const SHADER := "shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
global uniform float night;
uniform sampler2DArray photos : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray reliefs : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 styles[11];
varying flat int kind;
float h(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	kind = int(COLOR.a * 255.0 + 0.5);
	COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	TANGENT = abs(NORMAL.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : normalize(vec3(NORMAL.z, 0.0, -NORMAL.x));
	BINORMAL = cross(NORMAL, TANGENT);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.85;
	NORMAL_MAP = vec3(0.5, 0.5, 1.0);
	if (kind >= 32) {            // photos and drawn patterns
		int style = (kind - 32) / 20;
		vec3 uv = vec3(UV, float((kind - 32) % 20));
		vec4 st = styles[style];
		vec3 c = texture(photos, uv).rgb * 2.0;
		vec3 wall = style == 10 ? vec3(0.085, 0.052, 0.037) : COLOR.rgb;
		ALBEDO = wall * mix(vec3(1.0), mix(vec3(dot(c, vec3(0.3333))), c, st.y), st.x);
		NORMAL_MAP = texture(reliefs, uv).rgb;
		NORMAL_MAP_DEPTH = st.w;
		ROUGHNESS = st.z;
		if (style == 10) {       // the railway arch, washed blue from inside at night: red is how strongly
			EMISSION = vec3(0.03, 0.12, 1.0) * night * COLOR.r * (0.35 + 0.32 * c.r);
		}
	} else if (kind == 1) {      // smooth paint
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
	} else if (kind == 10) {     // tall panes that show the sky
		ALBEDO = vec3(0.13, 0.175, 0.23) * mix(1.0, 0.25, night);
		METALLIC = 0.2;
		ROUGHNESS = 0.22;
		EMISSION = COLOR.rgb * night * 0.6;
	} else if (kind == 11) {     // old leaded lights with a room lit behind them
		ALBEDO = vec3(0.044, 0.058, 0.07);
		ROUGHNESS = 0.35;
		EMISSION = vec3(1.0, 0.62, 0.3) * night * 0.55;
	} else if (kind == 12) {     // coloured lights that burn after dark
		ALBEDO = COLOR.rgb * 0.4 + 0.25;
		EMISSION = COLOR.rgb * 5.0 * night;
	} else if (kind >= 13) {     // UV.x: whole part = the window's number, rest = place across it; UV.y runs down from the top
		float id = floor(UV.x);
		vec2 g = vec2((fract(UV.x) - 0.02) / 0.96, 1.0 - UV.y);
		float r = h(id + 0.5);
		float r2 = h(id + 7.5);
		if (kind == 14) {        // two shelves of goods: a dark item of its own height and width in each place
			vec2 q = vec2(g.x * 11.0, g.y * 5.0);
			vec2 c = floor(q);
			vec2 f = fract(q);
			float lower = 1.0 - step(0.6, g.y);
			float item = step(f.y, 0.25 + 0.6 * h2(c + id)) * step(abs(f.x - 0.5), 0.2 + 0.25 * h2(c + id + 3.1)) * lower;
			float goods = lower * (1.0 - item);
			float shelf = step(0.94, f.y) * lower;
			vec3 inside = mix(vec3(0.020, 0.017, 0.014), vec3(0.17, 0.11, 0.06), item * 0.35 + shelf * 0.2);
			vec3 sky = mix(vec3(0.03, 0.04, 0.045), vec3(0.17, 0.21, 0.25), smoothstep(0.35, 1.0, g.y + 0.12 * r));
			ALBEDO = mix(inside, sky, 0.35 + 0.35 * g.y);
			float on = step(0.3, r2);
			EMISSION = (vec3(1.0, 0.60, 0.29) * (0.10 + 0.13 * goods - 0.05 * shelf + 0.16 * smoothstep(0.55, 1.0, g.y)) + inside) * night * mix(0.12, 1.0, on);
		} else {                 // a dark room with a sky reflection and some net curtains; at night under half are lit
			vec3 glass = mix(vec3(0.03, 0.036, 0.044), vec3(0.15, 0.18, 0.21), r * 0.6 + 0.4 * g.y);
			float net = step(0.55, r2) * smoothstep(0.2, 0.42, abs(g.x - 0.5));
			glass = mix(glass, vec3(0.40, 0.37, 0.31), net * 0.75);
			float blind = step(0.8, r) * step(0.62, g.y);
			glass = mix(glass, vec3(0.46, 0.43, 0.36), blind * 0.8);
			ALBEDO = glass;
			float on = step(0.58, h(id * 1.7 + 3.0));
			vec3 room = mix(vec3(1.0, 0.42, 0.13), vec3(1.0, 0.58, 0.27), step(0.45, r2));
			EMISSION = room * mix(0.28, 0.62, r) * (0.55 + 0.45 * g.y) * (1.0 - 0.6 * net) * on * night;
		}
		ROUGHNESS = 0.08;
		METALLIC = 0.1;
		SPECULAR = 0.7;
	}
}
"


static func _photo_mean(photo: String) -> Color:
	var a: Array = LAYERS[photo]
	return Color(a[1], a[2], a[3])


## The average colour a SURF surface comes out with, in linear light.
static func average(key: String) -> Color:
	var s: Array = SURF[key]
	var how: String = s[3] if s.size() > 3 else "like"
	var want := Color(s[2])
	if how == "mean":
		return want.srgb_to_linear()
	var mean := Color(TEX_MEAN[s[0]])
	var t := want
	if how != "raw":
		t = Color(want.r / maxf(mean.r, 0.05), want.g / maxf(mean.g, 0.05), want.b / maxf(mean.b, 0.05))
	if how == "like":
		t = Color(clampf(t.r, 0.2, 2.2), clampf(t.g, 0.2, 2.2), clampf(t.b, 0.2, 2.2)).lerp(Color.WHITE, 0.25)
	return t.srgb_to_linear() * _photo_mean(s[0])


static func number(layer: int, style: int) -> float:
	return (32 + layer + 20 * style) / 255.0


static func _solid(lin: Color, a: float) -> Color:
	var c := Color(clampf(lin.r, 0.0, 1.0), clampf(lin.g, 0.0, 1.0), clampf(lin.b, 0.0, 1.0)).linear_to_srgb()
	return Color(c, a)


## How a Blender surface is drawn, or {} if it stays as it is:
##   col: its mesh colour (sRGB, alpha = number); own: the colour in the mesh is kept, times gain (linear); lin: that one is linear
##   uv: "" none, "keep" the mesh's own, "wall" along and up each wall, "street" along the direction in the mesh colour
##   per: repeats a metre along and up; turn: the pattern is laid at 45 degrees; blue: the row for where the mesh colour's blue is high
static func surface(key: String) -> Dictionary:
	if SURF.has(key):
		var s: Array = SURF[key]
		var brick: bool = s[0] in ["Bricks097", "stock_brick_gemini", "brick_bridge_gemini"]
		return {"col": _solid(average(key), number(LAYERS[s[0]][0], GLAZEDBRICK if key == "se2_green" else (BRICK if brick else PHOTO))), "own": false, "uv": "wall", "per": Vector2(s[1], s[1])}
	if OWN.has(key):
		var o: Array = OWN[key]
		var gain := Color.WHITE
		if o[2] > 0.0:
			gain = Color(o[2], o[2], o[2]).srgb_to_linear() * _photo_mean(o[0])
		return {"col": Color(1, 1, 1, number(LAYERS[o[0]][0], o[3])), "own": true, "gain": gain, "lin": o[4], "uv": "wall", "per": Vector2(o[1], o[1])}
	if DRAWN.has(key):
		var out := _drawn(DRAWN[key][0])
		if key == "sb_vault":                # red says how strongly the light washes it
			out.merge({"own": true, "gain": Color.WHITE, "lin": true}, true)
		if (DRAWN[key] as Array).size() > 1:
			out["blue"] = _drawn(DRAWN[key][1])
		return out
	if KINDS.has(key):
		var k: Array = KINDS[key]
		return {"col": Color(Color(k[1]) if k[1] != "" else Color.WHITE, k[0] / 255.0), "own": k[1] == "", "gain": Color.WHITE, "lin": k[2],
			"uv": "keep" if k[0] in [WINDOW, SHOPWINDOW] else ""}
	if key.begins_with("#"):
		return {"col": Color(Color(key), PAINT / 255.0), "own": false, "uv": ""}
	return {}


static func _drawn(d: Array) -> Dictionary:
	return {"col": _solid(d[4], number(d[0], d[1])), "own": false, "uv": "street" if d[5] == "street" else "wall",
		"per": Vector2(1.0 / (CELLS * float(d[2])), 1.0 / (CELLS * float(d[3]))), "turn": d[0] == HERRINGBONE}
