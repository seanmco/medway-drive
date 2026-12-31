shader_type spatial;
// The shadow of hedges: only the body of the piece, without holes, so the card has nothing to look up.
render_mode cull_disabled, unshaded;
void fragment() { ALBEDO = vec3(0.1); }