shader_type spatial;
// Foam where the sea washes along the side of a ship that lies deep or leans: a skirt around the hull, only there where it goes through the surface.
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;
#include "sinking.gdshaderinc"
uniform float soak = 0.0;
void vertex() {
	m = VERTEX;
	vec2 out_ = NORMAL.xz / max(length(NORMAL.xz), 0.2);
	VERTEX.xz += out_ * 1.7;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (keep != 0.0 && torn(m) < 0.0) discard;
	float n = noise(w.xz * 0.22 + vec2(TIME * 0.8, seed)) * 0.65 + noise(w.xz * 0.8 - TIME) * 0.35;
	float h = abs(w.y - (n - 0.5) * 1.6);
	ALBEDO = vec3(0.62, 0.82, 0.86);
	ALPHA = smoothstep(1.5, 0.3, h) * smoothstep(0.22, 0.62, n) * 0.9 * soak;
}
