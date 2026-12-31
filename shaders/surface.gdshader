// Flat map layers (fields, pavements, roads, markings): vertex colour plus world-space grain.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/cuts.gdshaderinc"
#include "res://shaders/lamp_field.gdshaderinc"
#include "res://shaders/wet_mirror.gdshaderinc"
#include "res://shaders/rain_cover.gdshaderinc"
global uniform float wet;

uniform float grain = 0.3;
uniform float rough = 0.85;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// ground-level layers (fields, paths) are cut away over a cutting; the sunken road itself is lower
	if (abs(wpos.y) < 0.08 && in_cut(wpos.xz)) {
		discard;
	}
	float n = vnoise(wpos.xz * 0.15) * 0.5 + vnoise(wpos.xz * 1.3) * 0.3 + hash12(floor(wpos.xz * 12.0)) * 0.2;
	ALBEDO = COLOR.rgb * (1.0 - grain * 0.5 + grain * n);
	float near_detail = 1.0 - smoothstep(12.0,50.0,length(VERTEX));
	if (rough > 0.77 && rough < 0.79 && near_detail > 0.0) {
		float grit = hash12(floor(wpos.xz * 45.0))-0.5;
		float patch = smoothstep(0.55,0.72,vnoise(wpos.xz*0.37+vnoise(wpos.xz*1.5)*0.15));
		float mottling = fbm(wpos.xz*2.0);
		ALBEDO *= 1.0 + near_detail*(0.24*grit - 0.18*patch+0.34*(mottling-0.5));
	}
	// Alpha marks the finish, with world-aligned joints continuous across tiles.
	if(COLOR.a<0.91){
		vec2 p=mat2(vec2(.894,-.448),vec2(.448,.894))*wpos.xz;
		bool slab=COLOR.a<0.36;
		vec2 st=p/(slab?vec2(.6,.45):vec2(.21,.105));
		float fade=1.-smoothstep(.21,.92,max(fwidth(st.x),fwidth(st.y)));
		st.x+=.5*mod(floor(st.y),2.);
		vec2 edge=abs(fract(st)-.5);
		float joint=smoothstep(.442,.497,max(edge.x,edge.y));
		float variation=hash12(floor(st));
		ALBEDO*=mix(1.,(.88+.24*variation)*(1.-joint*.42),fade);
	}
	if(rough<.65) ALBEDO*=.76+.24*vnoise(wpos.xz*12.);
	ROUGHNESS = rough - 0.15 * n;
	SPECULAR = 0.35;
	float film = 0.0;
	if (wet > 0.0) {
		// rain: darker and shinier; painted lines lie in the same film of water as the road round them
		float wt = wet * open_soft(wpos);
		ALBEDO *= 1.0 - 0.30 * wt; ROUGHNESS = mix(ROUGHNESS, rough < 0.65 ? 0.34 : 0.62, wt);
		if (rough < 0.65) { film = 0.75 * wt * (0.02 + 0.98 * pow(1.0 - clamp(normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz).y, 0.0, 1.0), 5.0)); }
	}
	EMISSION = ALBEDO * lamp_ground(wpos);
	if (film > 0.0) { EMISSION += textureLod(wet_soft, SCREEN_UV, 0.0).rgb * film; }
}
