// The ground of the simple map that is always loaded (scripts/far_map.gd): one flat grid for every square kilometre, lifted here
// by a picture of the heights and coloured by one picture of the whole area. Colours as in terrain_body.gdshaderinc.
shader_type spatial;

#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/lamp_field.gdshaderinc"

uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask : filter_linear, repeat_disable;      // the water map
uniform vec4 rect;                   // x0, z0, width, height of the water map in metres
uniform vec4 area;                   // the same of this map
uniform float cell = 20.0;
varying vec3 wpos;
varying float shore;                 // beyond the edge of the map: 1 where the water goes on

float at(ivec2 c, ivec2 most) { return texelFetch(heights, clamp(c, ivec2(0), most), 0).r; }

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xyz;
	ivec2 most = textureSize(heights, 0) - ivec2(1);
	ivec2 c = ivec2(round((w.xz - area.xy) / cell));
	float y = at(c, most);
	NORMAL = normalize(vec3(at(c - ivec2(1, 0), most) - at(c + ivec2(1, 0), most), 2.0 * cell, at(c - ivec2(0, 1), most) - at(c + ivec2(0, 1), most)));
	shore = 0.0;
	VERTEX.y = y - 0.3 + VERTEX.y;       // (the skirts hang down from the edges)
	wpos = vec3(w.x, VERTEX.y, w.z);
}

void fragment() {
	vec2 uv = (wpos.xz - area.xy) / area.zw;
	vec3 col = texture(map, uv).rgb;
	float rough = 0.95;
	float big = vnoise(wpos.xz * 0.077);
	vec2 off = max(max(area.xy - wpos.xz, wpos.xz - area.xy - area.zw), vec2(0.0));
	float away = smoothstep(0.0, 250.0, max(off.x, off.y));
	if (away > 0.0) {
		// beyond the map: fields of some sort, or the sea going on
		vec2 f = floor(wpos.xz / vec2(310.0, 270.0) + vnoise(wpos.xz * 0.004) * 1.5);
		vec3 field = mix(vec3(0.125, 0.150, 0.050), vec3(0.235, 0.260, 0.095), hash12(f));
		float wet = smoothstep(0.35, 0.6, texture(mask, clamp((wpos.xz - rect.xy) / rect.zw, vec2(0.002), vec2(0.998))).r);
		col = mix(col, mix(field, vec3(0.020, 0.032, 0.034), wet), max(away, wet));
		rough = mix(rough, 0.3, wet);
	}
	float seen = length(VERTEX);
	float fine = vnoise(wpos.xz * 1.4);
	col *= 0.80 + 0.40 * mix(big * 0.6 + 0.2, big * 0.6 + fine * 0.4, 1.0 - smoothstep(300.0, 900.0, seen));
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
	EMISSION = col * lamp_ground(wpos);
}