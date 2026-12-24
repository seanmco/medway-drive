// Building walls: UV.x runs along the wall in window bays, UV.y counts floors from the ground.
// Vertex colour alpha below 0.75 marks a building with shops: shop windows and a fascia sign
// on the ground floor. Pale walls are render or pebbledash, darker ones brick.
shader_type spatial;

#include "res://shaders/noise.gdshaderinc"

uniform vec3 frame : source_color = vec3(0.92, 0.91, 0.88);
global uniform float night;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = fract(UV);
	vec2 cell = floor(UV);
	bool shop = COLOR.a < 0.75 && UV.y < 1.0;
	float win = step(0.24, g.x) * step(g.x, 0.76) * step(0.28, g.y) * step(g.y, 0.82);
	float sill = step(0.2, g.x) * step(g.x, 0.8) * step(0.22, g.y) * step(g.y, 0.28);
	float bars = step(abs(g.x - 0.5), 0.015) * win;
	float r = hash12(cell + floor(wpos.xz * 0.05) * 13.0);
	float closeup=1.-smoothstep(48.,120.,length(VERTEX));
	float lum = dot(COLOR.rgb, vec3(0.3, 0.55, 0.15));
	vec3 wall = COLOR.rgb * (0.85 + 0.2 * fbm(wpos.xz * 0.8 + wpos.y * 0.7));
	if (lum < 0.35) {
		// brick courses
		float course = wpos.y * 13.0;
		float brick = UV.x * 16.0 + 0.5 * mod(floor(course), 2.0);
		float mortar = max(1.0-smoothstep(0.06,0.15,fract(course)),1.0-smoothstep(0.02,0.055,fract(brick)));
		float detail = 1.0-smoothstep(0.15,0.75,fwidth(course));
		wall *= 1.0 + (hash12(floor(vec2(brick,course)))-0.5)*0.21*detail;
		wall = mix(wall,vec3(0.36,0.31,0.25),mortar*0.46*detail);
	} else {
		// render / pebbledash: fine speckle and streaks of weathering
		wall *= 0.93 + 0.1 * hash12(floor(vec2(wpos.x + wpos.z, wpos.y) * 40.0));
		wall *= 1.0 - 0.12 * smoothstep(0.55, 0.9, fbm(vec2((wpos.x + wpos.z) * 0.6, wpos.y * 0.08)));
	}
	vec3 glass = mix(vec3(0.03, 0.04, 0.05), vec3(0.16, 0.2, 0.24), r);
	glass *= 0.6 + 0.55*g.y;
	glass *= 1.0-0.36*step(0.72,g.y);
	bars = max(bars,win*step(abs(g.y-0.64),0.012));
	vec2 inset=abs(g-vec2(.5,.55))/vec2(.26,.27);
	float trim=(1.-smoothstep(1.05,1.12,max(inset.x,inset.y)))*(1.-win);
	vec3 reveal=mix(wall,frame*.64,trim*closeup);
	float net=step(.68,r)*smoothstep(.28,.43,abs(g.x-.5)*2.);
	glass=mix(glass,vec3(.31,.27,.21),net*(.65+.2*sin(g.x*120.)));
	glass *= .75+.55*smoothstep(.49,.78,g.y+.07*vnoise(wpos.xz*2.));
	vec3 col = mix(reveal, glass, win);
	float shade=step(.20,g.x)*step(g.x,.80)*smoothstep(.14,.22,g.y)*step(g.y,.22);
	col*=1.-.33*shade*closeup;
	col = mix(col, frame, max(sill, bars));
	// at night a bit under half the windows are lit, each by its own room: tungsten, warm white, through
	// orange curtains, or the blue of a television. Kept well under 1 so a close window never clips to white;
	// brighter near the ceiling lamp, dimmer at the sill and the reveals, and some with curtains half drawn.
	float on = step(0.56, hash12(cell * 1.37 + floor(wpos.xz * 0.05) * 7.1 + 3.3));
	float tone = hash12(cell + 9.1);
	// (linear colours: a pale linear value shows as near-white on screen)
	vec3 room = vec3(1.0, 0.4, 0.11);
	room = mix(room, vec3(1.0, 0.56, 0.24), step(0.42, tone));
	room = mix(room, vec3(0.9, 0.28, 0.07), step(0.74, tone));
	room = mix(room, vec3(0.22, 0.32, 0.72), step(0.92, tone));
	float level = mix(0.3, 0.78, fract(tone * 7.0));
	vec2 wl = vec2((g.x - 0.24) / 0.52, (g.y - 0.28) / 0.54);
	float fall = 0.55 + 0.45 * smoothstep(0.05, 0.95, wl.y);
	float reveal_dim = mix(0.6, 1.0, smoothstep(0.0, 0.14, wl.x) * smoothstep(0.0, 0.14, 1.0 - wl.x));
	float drawn = step(0.55, fract(tone * 13.0)) * (1.0 - smoothstep(0.16, 0.24, min(wl.x, 1.0 - wl.x)));
	vec3 night_glow = room * level * fall * reveal_dim * (1.0 - 0.65 * drawn) * win * (1.0 - bars) * on * night;
	// a window filling the view blooms paler than a far one: a little less light close to the camera
	night_glow *= mix(1.0, 0.72, closeup);
	float rough = mix(0.9, 0.05, win * (1.0 - bars));
	float metal = mix(0.0, 0.2, win);
	if (shop) {
		// wide shop window under a coloured fascia, a pilaster every bay
		float pane = step(0.06, g.x) * step(g.x, 0.94) * step(0.04, g.y) * step(g.y, 0.7);
		float fascia = step(0.74, g.y) * step(g.y, 0.95);
		float sr = hash12(vec2(floor(UV.x / 3.0), floor(wpos.x * 0.01 + wpos.z * 0.013)));
		vec3 sign=mix(vec3(.028,.065,.06),vec3(.082,.034,.023),step(.45,sr));
		sign=mix(sign,vec3(.057,.088,.135),step(.72,sr));
		sign=mix(sign,vec3(.46,.40,.31),step(.9,sr));
		float door=step(.72,hash12(cell+2.));
		float mullion=step(abs(g.x-.5),.015)+step(abs(g.y-.56),.018);
		float shelf=step(.91,fract(g.y*7.))*step(g.y,.39);
		float goods=hash12(floor(vec2(g.x*19.,g.y*7.)));
		vec3 interior=mix(vec3(.024,.019,.014),vec3(.27,.165,.075),goods*.54+shelf*.32);
		vec3 reflection=mix(vec3(.038,.055,.069),vec3(.26,.33,.4),smoothstep(.28,.61,g.y+.13*vnoise(wpos.xz*.8)));
		vec3 lit=mix(interior,reflection,.36+.46*g.y);
		float plinth=1.-step(.18-door*.13,g.y);
		float frame_mask=max(plinth,min(mullion,1.));
		col=mix(sign,lit,pane*(1.-frame_mask));
		col=mix(col,sign,fascia);
		col=mix(col,sign*1.7,step(.91,g.y));
		rough=mix(.86,.14,pane*(1.-frame_mask));
		metal=.06;
		EMISSION=interior*pane*.055+(vec3(1.,.62,.32)*(.12+.3*goods)+interior*1.2)*pane*(1.-frame_mask)*night*mix(.25,1.,step(.4,sr))+sign*fascia*night*2.;
		night_glow=vec3(0.);
	}
	// darker at street level, like grime and shade
	col *= mix(0.75, 1.0, smoothstep(0.0, 0.8, UV.y));
	EMISSION += night_glow;
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = mix(0.3, 0.8, win);
}
