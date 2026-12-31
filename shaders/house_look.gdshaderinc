// What a house looks like, from the four numbers that house_types.gd gives each one:
// x = wall + 32 * dressing, y = roof + 8 * door, z = frame + 8 * garden wall + 64 * bin + 256 * the brick the row was built of, w = its own number 1..1000
const int WALL_KIND[20] = int[20](1, 1, 1, 0, 0, 0, 2, 2, 3, 3, 3, 5, 5, 4, 5, 0, 1, 2, 2, 2);   // 16 to 19: buff, brown, mixed red-brown, dark brown (types 4 and 5)
const vec3 WALL_COL[20] = vec3[20](vec3(0.40, 0.29, 0.155), vec3(0.34, 0.245, 0.135), vec3(0.43, 0.33, 0.20), vec3(0.27, 0.095, 0.058), vec3(0.23, 0.078, 0.052), vec3(0.31, 0.125, 0.078),
	vec3(0.19, 0.115, 0.075), vec3(0.24, 0.145, 0.085), vec3(0.72, 0.69, 0.62), vec3(0.62, 0.60, 0.50), vec3(0.48, 0.56, 0.60), vec3(0.68, 0.64, 0.54), vec3(0.60, 0.50, 0.36), vec3(0.46, 0.40, 0.32), vec3(0.58, 0.40, 0.36), vec3(0.25, 0.085, 0.055),
	vec3(0.40, 0.285, 0.175), vec3(0.265, 0.165, 0.105), vec3(0.255, 0.125, 0.080), vec3(0.165, 0.098, 0.066));
const vec3 DRESS_COL[8] = vec3[8](vec3(0.56, 0.50, 0.39), vec3(0.72, 0.70, 0.65), vec3(0.28, 0.095, 0.058), vec3(0.50, 0.46, 0.38), vec3(0.64, 0.60, 0.50),
	vec3(0.21, 0.080, 0.048), vec3(0.115, 0.062, 0.045), vec3(0.72, 0.71, 0.68));   // 2 is red brick; 5 red tiles, 6 dark tiles, 7 white boards
const int DRESS_KIND[8] = int[8](5, 5, 0, 5, 5, 9, 9, 6);
const int ROOF_KIND[8] = int[8](10, 10, 11, 11, 9, 11, 11, 11);
const vec3 ROOF_COL[8] = vec3[8](vec3(0.092, 0.102, 0.122), vec3(0.115, 0.115, 0.13), vec3(0.135, 0.092, 0.072), vec3(0.17, 0.085, 0.058), vec3(0.23, 0.075, 0.042), vec3(0.10, 0.092, 0.088), vec3(0.155, 0.148, 0.140), vec3(0.165, 0.110, 0.075));
const vec3 DOOR_COL[12] = vec3[12](vec3(0.014, 0.045, 0.16), vec3(0.012, 0.012, 0.014), vec3(0.15, 0.012, 0.016), vec3(0.014, 0.075, 0.035), vec3(0.72, 0.71, 0.68), vec3(0.045, 0.05, 0.14),
	vec3(0.22, 0.10, 0.04), vec3(0.09, 0.14, 0.17), vec3(0.28, 0.016, 0.014), vec3(0.42, 0.48, 0.40), vec3(0.74, 0.73, 0.71), vec3(0.08, 0.085, 0.09));
const vec3 FRAME_COL[5] = vec3[5](vec3(0.72, 0.72, 0.70), vec3(0.62, 0.60, 0.53), vec3(0.055, 0.058, 0.062), vec3(0.15, 0.065, 0.03), vec3(0.70, 0.69, 0.65));
const vec3 BIN_COL[4] = vec3[4](vec3(0.018, 0.019, 0.021), vec3(0.03, 0.045, 0.05), vec3(0.10, 0.05, 0.025), vec3(0.016, 0.06, 0.13));
int part_of(float v, int step_, int n) { return int(floor(v + 0.5)) / step_ % n; }
// which rooms are lit, and how: rgb x strength, 0 when dark. room: window number; the three lights of a bay are one room.
int room_of(int w) { return w == 14 || w == 15 ? 0 : w; }
vec3 room_light(float own, int room) {
	float r = fract(sin(own * 12.9898 + float(room) * 78.233) * 43758.5453); float t = fract(r * 57.31 + own * 0.137);
	vec3 c = mix(vec3(1.0, 0.4, 0.11), vec3(1.0, 0.56, 0.24), step(0.42, t)); c = mix(c, vec3(0.9, 0.28, 0.07), step(0.74, t)); c = mix(c, vec3(0.22, 0.32, 0.72), step(0.94, t));
	return c * mix(0.35, 0.80, fract(t * 7.0)) * step(0.52, r);
}
