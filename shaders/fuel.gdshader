// The fuel stations: one painted sheet for everything, a second for the name. What glows does so faintly by day.
shader_type spatial;
#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/lamp_field.gdshaderinc"
#include "res://shaders/wet_mirror.gdshaderinc"
#include "res://shaders/rain_cover.gdshaderinc"

global uniform float night;
global uniform float wet;
global uniform float pools;

uniform sampler2D color_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glow_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool plain = false;          // the name's sheet has colour and glow only

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	ALBEDO = texture(color_tex, UV).rgb;
	if (plain) {
		ROUGHNESS = 0.35;
	} else {
		vec3 orm = texture(orm_tex, UV).rgb;
		ROUGHNESS = orm.g;
		METALLIC = orm.b;
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
	vec3 glow = texture(glow_tex, UV).rgb * mix(0.45, 2.2, night);
	if (wn.y > 0.7 && !plain) {      // the forecourt: street lamps too far off for a real light, and rain as on the road beside it, dry under the roof
		vec3 lit = lamp_ground(wpos);
		if (wet > 0.0) {
			float open = open_soft(wpos);
			float wt = wet * mix(0.12, 1.0, open);
			vec3 to = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
			float cv = clamp(to.y, 0.0, 1.0);
			float dip = 1.0 - (vnoise(wpos.xz * 0.55 + 2.0) * 0.62 + vnoise(wpos.xz * 1.7) * 0.26 + vnoise(wpos.xz * 5.0) * 0.12);
			float pud = smoothstep(-0.015, 0.03, dip - (1.0 - 0.6 * mix(0.72, 1.0, pools) * open * 0.48)) * smoothstep(0.0, 0.08, pools * open);
			ALBEDO *= (1.0 - 0.38 * wt) * (1.0 - 0.25 * pud);
			ROUGHNESS = mix(mix(ROUGHNESS, 0.42, wt), 0.08, pud);
			METALLIC *= 1.0 - wt;
			NORMAL_MAP_DEPTH = 1.0 - pud;
			vec2 ring = vec2(0.0);
			float near = 1.0 - smoothstep(9.0, 20.0, length(VERTEX));
			if (rain > 0.0 && near > 0.0) { ring = rain_rings(wpos.xz, mod(TIME, 600.0)) * near * open * (0.25 + 0.75 * pud); }
			vec2 uv = SCREEN_UV + vec2(ring.x, ring.y) * vec2(0.018, 0.03);
			vec3 sh = pud > 0.0 ? textureLod(wet_sharp, uv, 0.0).rgb : vec3(0.0);
			vec3 so = textureLod(wet_soft, uv, 0.0).rgb;
			float fres = 0.02 + 0.98 * pow(1.0 - cv, 5.0);
			float still = 0.05 + 0.95 * pow(1.0 - cv, 3.4);
			// by day a puddle shows the mirror picture and less than half of the engine's own sky (as in surf_ground.gdshader)
			float day = 1.0 - night;
			vec3 pool = (sh * mix(0.9, 0.75, day) + so * mix(0.35, 0.25, day) + vec3(0.050, 0.043, 0.038) * night) * mix(still, 0.06 + 0.94 * pow(1.0 - cv, 4.0), day);
			pool = max(pool, so * 0.37 * fres * day);
			SPECULAR *= 1.0 - 0.6 * pud * day;
			glow += wt * mix(so * 0.6 * mix(0.62, 1.0, night) * fres, pool, pud);
		}
		glow += ALBEDO * lit;
	}
	EMISSION = glow;
}
