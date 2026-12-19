shader_type sky;
#include "res://shaders/noise.gdshaderinc"
void sky(){
	vec3 eye=normalize(EYEDIR);
	float y=max(eye.y,0.);
	float sunward=clamp(dot(eye,normalize(vec3(-.61,.62,-.49))),0.,1.);
	vec3 haze=vec3(.60,.69,.76);
	vec3 blue=mix(haze,vec3(.105,.235,.43),pow(y,.44));
	vec2 layer=eye.xz/(y+.075)*1.36;
	float cotton=fbm(layer+fbm(layer*.68)*1.25);
	float high=fbm(layer*vec2(.63,2.3)+8.4);
	float clouds=smoothstep(.48,.73,cotton*.78+high*.22)*smoothstep(.003,.16,y);
	vec3 cloud=mix(vec3(.82,.84,.86),vec3(.46,.54,.64),smoothstep(.53,.82,cotton));
	blue=mix(blue,cloud,clouds*.89);
	blue+=vec3(1.,.86,.68)*pow(sunward,15.)*.17;
	COLOR=mix(vec3(.115,.127,.127),blue,smoothstep(-.21,.01,eye.y));
}
