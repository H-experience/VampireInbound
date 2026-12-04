shader_type spatial;
// An aircraft on the deck of a ship that goes down, whole or a piece of one. Model space: x to its nose, y up, z to its right.
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
#include "sinking.gdshaderinc"
uniform vec3 team : source_color = vec3(0.25, 0.55, 1.0);
uniform float burnt = 0.0;
uniform float white = 0.0;
void vertex() { m = VERTEX; w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = COLOR.rgb;
	float hi = max(c.r, c.b);
	c = mix(c, team * (0.35 + hi * 0.75), clamp((min(c.r, c.b) - c.g) / max(hi, 0.01) * 1.7, 0.0, 1.0));
	c *= 0.86 + 0.26 * noise(m.xz * 0.7 + seed);
	float n = noise(m.xz * 0.55 + seed) * 0.6 + noise(m.xz * 1.7 - seed) * 0.4;
	c = mix(c, vec3(0.012) + 0.07 * c, smoothstep(1.0 - burnt * 1.15, 1.2 - burnt * 1.15, n) * 0.94);
	vec3 e = vec3(0.0);
	float a = 1.0;
	float h = w.y + (noise(w.xz * 0.5 - TIME) - 0.5) * 0.9;
	if (h < 0.0) {        // Below the surface, as the hull.
		float under = clamp(0.5 - h * 0.07, 0.0, 0.97);
		c = mix(c, vec3(0.0), under);
		e = vec3(0.025, 0.19, 0.25) * under;
		a = 1.0 - smoothstep(2.0, 14.0, -h);
	}
	ALBEDO = c;
	ROUGHNESS = 0.55; SPECULAR = h < 0.0 ? 0.0 : 0.3 * (1.0 - burnt);
	EMISSION = mix(e, vec3(1.0, 0.9, 0.7), white * 0.5);
	ALPHA = a;
}
