shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/noise.gdshaderinc"
varying vec3 world;
varying float top;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	top=clamp(VERTEX.y*.18-.37,0.,1.);
}
void fragment(){
	vec2 uv=world.xz+vec2(.49,.85)*world.y;
	float patch=vnoise(uv*1.2);
	float leaves=vnoise(uv*6.1);
	float fade=1.-smoothstep(20.,155.,length(VERTEX));
	float detail=mix(.5,leaves,fade);
	vec3 leaf=mix(vec3(.016,.040,.009),vec3(.14,.206,.048),top*.58+patch*.42);
	leaf*=mix(.72,1.28,detail)*COLOR.rgb;
	ALBEDO=leaf;
	BACKLIGHT=leaf*.33;
	ROUGHNESS=.89;
	SPECULAR=.17;
}
