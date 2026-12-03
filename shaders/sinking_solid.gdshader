shader_type spatial;
// What throws shadows on the ship itself.
render_mode unshaded, cull_disabled;
#include "sinking.gdshaderinc"
void vertex() { m = VERTEX; }
void fragment() {
	if (keep != 0.0 && torn(m) < 0.0) discard;
	ALBEDO = vec3(0.0);
}
