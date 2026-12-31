shader_type sky;
// Estuary sky: haze, blue and layered cloud by day; warm horizon at sunrise and sunset; at night a dark sky with
// stars, the moon opposite the sun, and the orange glow of the towns along the horizon. Driven by the global
// values the day and night cycle sets (scripts/daynight.gd).
#include "res://shaders/noise.gdshaderinc"
global uniform float night;
global uniform float dusk;
global uniform vec3 sun_dir;
global uniform float cloud_over;

void sky(){
	vec3 eye=normalize(EYEDIR);
	float y=max(eye.y,0.);
	vec3 sd=normalize(sun_dir);
	float sunward=clamp(dot(eye,sd),0.,1.);
	vec3 haze=vec3(.60,.69,.76);
	vec3 blue=mix(haze,vec3(.105,.235,.43),pow(y,.44));
	// sunrise and sunset: warm band along the horizon, strongest towards the sun
	float az=clamp(dot(normalize(eye.xz+vec2(1e-4)),normalize(sd.xz+vec2(1e-4)))*.5+.5,0.,1.);
	vec3 warm=mix(vec3(.92,.58,.42),vec3(1.,.66,.36),az);
	blue=mix(blue,warm,dusk*(1.-smoothstep(0.,.35,y))*(.45+.55*az));
	blue=mix(blue,blue*vec3(.82,.78,.9),dusk*.5);
	// night: deep blue above, town glow low down
	vec3 nsky=mix(vec3(.05,.045,.04),vec3(.006,.01,.024),smoothstep(0.,.3,y));
	nsky+=vec3(.06,.035,.015)*(1.-smoothstep(0.,.12,y));
	blue=mix(blue,nsky,night);
	vec2 layer=eye.xz/(y+.075)*1.36;
	float cotton=fbm(layer+fbm(layer*.68)*1.25);
	float high=fbm(layer*vec2(.63,2.3)+8.4);
	float clouds=smoothstep(.48,.73,cotton*.78+high*.22)*smoothstep(.003,.16,y);
	vec3 cloud=mix(vec3(.82,.84,.86),vec3(.46,.54,.64),smoothstep(.53,.82,cotton));
	cloud=mix(cloud,cloud*vec3(1.08,.72,.55),dusk*.8);
	// clouds at night: lit from below by the towns, dark above
	vec3 ncloud=mix(vec3(.05,.04,.035),vec3(.02,.022,.03),smoothstep(.0,.4,y));
	cloud=mix(cloud,ncloud,night);
	// rain: one low, heavy sheet of cloud
	float over=cloud_over;
	vec3 rcloud=mix(mix(vec3(.40,.43,.46),vec3(.20,.23,.26),smoothstep(0.,.5,y+.25*(cotton-.5))),mix(vec3(.060,.047,.036),vec3(.017,.017,.020),smoothstep(0.,.45,y+.3*(cotton-.5))),night);
	cloud=mix(cloud,rcloud,over); clouds=mix(clouds,1.12,over);
	// stars, hidden by cloud and near the horizon
	vec3 sp=eye*190.;
	vec3 cell=floor(sp);
	float h=fract(sin(dot(cell,vec3(12.9898,78.233,37.719)))*43758.5453);
	float star=step(.9965,h)*(1.-smoothstep(.0,.6,length(fract(sp)-.5)*2.));
	star*=night*smoothstep(.06,.3,y)*(1.-clouds);
	// moon: a small disc opposite the sun, held above the horizon
	vec3 md=-sd; md.y=max(md.y,.35); md=normalize(md);
	float mdot=dot(eye,md);
	float moon=smoothstep(.99955,.99975,mdot)*night;
	float mglow=pow(max(mdot,0.),180.)*night*.18;
	blue=mix(blue,cloud,clouds*.89);
	blue+=vec3(1.,.86,.68)*pow(sunward,15.)*.17*(1.-over)*(1.-night);
	blue+=vec3(1.,.7,.4)*pow(sunward,6.)*.25*(1.-over)*dusk;
	blue+=vec3(.85,.88,.95)*(1.-over)*(star*1.4+moon*(1.-clouds*.7)*1.6)+vec3(.5,.55,.65)*mglow*(1.-over);
	vec3 below=mix(vec3(.115,.127,.127),vec3(.012,.012,.014),night);
	COLOR=mix(below,blue,smoothstep(-.21,.01,eye.y));
}
