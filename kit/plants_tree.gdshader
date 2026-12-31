shader_type spatial;
// Trees and bushes, near by and at middle distance: only the outer side of leaves is drawn.
// Lit corner by corner: the light of a crown changes slowly, and it saves a third of the cost. That mode knows no light
// through the leaves (BACKLIGHT), so the leaves are made a little lighter instead (sheen).
render_mode cull_back, vertex_lighting, specular_disabled, skip_vertex_transform, diffuse_lambert;
// Leaves seen at a flat angle have thinned out, so the dear sharp filter of the hedges is not needed.
#define PLAIN
#include "res://kit/plants.gdshaderinc"
