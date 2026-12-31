// Writes how high a roof, bridge or tunnel top is, seen from above (rain_cover.gd).
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
global uniform vec4 rain_cover_rect;
varying float h;
void vertex() { h = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() { ALBEDO = vec3(max(h - rain_cover_rect.w, 0.01), 0.0, 0.0); }
