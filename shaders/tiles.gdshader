shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/noise.gdshaderinc"
varying vec3 world;
varying vec3 face;
void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 base = COLOR.rgb;
	float age = fbm(world.xz*.18);
	float light = 0.78+0.37*age;
	if (abs(face.y)<0.994 && abs(face.y)>.15) {
		vec2 along=normalize(vec2(-face.z,face.x));
		vec2 st=vec2(dot(along,world.xz)*4.3,world.y*6.4);
		float fade=1.-smoothstep(.28,.96,max(fwidth(st.x),fwidth(st.y)));
		st.x+=.5*mod(floor(st.y),2.);
		vec2 part=fract(st);
		float lip=smoothstep(.02,.16,part.y)*smoothstep(.0,.06,part.x);
		light*=mix(1.,(.81+.31*hash12(floor(st)))*(.68+.39*lip),fade);
	}else{
		light*=.94+.12*vnoise(world.xz*2.);
	}
	ALBEDO=base*light;
	ROUGHNESS=.87-.13*age;
	SPECULAR=.24;
}
