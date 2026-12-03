shader_type spatial;
// Only fills the depth, so that of a hull you can see through in the water just the nearest skin is painted.
render_mode unshaded, depth_draw_always, cull_disabled, shadows_disabled;
#include "sinking.gdshaderinc"
void vertex() { m = VERTEX; }
void fragment() {
	if (keep != 0.0 && torn(m) < 0.0) discard;
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
