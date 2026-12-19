// Flat map layers (fields, pavements, roads, markings): vertex colour plus world-space grain.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/cuts.gdshaderinc"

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
}
