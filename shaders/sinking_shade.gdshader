shader_type spatial;
// Her shadow on the sea: the hull pressed flat along the light. The stencil keeps every spot from getting dark twice.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
stencil_mode read, write, compare_not_equal, 1;
#include "sinking.gdshaderinc"
uniform float strength = 0.3;
void vertex() {
	m = VERTEX; w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 p = w - vec3(-0.85, 1.05, -0.55) * (w.y / 1.05);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	if (w.y < 0.0 || (keep != 0.0 && torn(m) < 0.0)) discard;
	ALBEDO = vec3(0.0, 0.006, 0.012);
	ALPHA = strength;
}
