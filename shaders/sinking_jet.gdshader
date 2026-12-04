shader_type spatial;
// An aircraft on the deck of a ship that leans or goes down, whole or a piece of one. Model space: x to its nose, y up, z to its right.
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
#include "sinking.gdshaderinc"
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 frame = vec4(0.0);    // As for the hull: it wears its sprite as long as look is above 0.
uniform vec2 turn = vec2(1.0, 0.0);
uniform vec2 head = vec2(1.0, 0.0);
uniform float look = 0.0;
uniform float belly = 2.3;         // Metres from its wheels to the middle of the sprite.
uniform vec3 tint = vec3(1.0);
uniform vec3 team : source_color = vec3(0.25, 0.55, 1.0);
uniform float burnt = 0.0;
uniform float white = 0.0;
varying vec3 n0;
varying vec3 n1;
void vertex() { m = VERTEX; w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; n0 = NORMAL; n1 = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
vec3 painted(vec3 c) {
	float hi = max(c.r, c.b);
	return mix(c, team * (0.35 + hi * 0.75), clamp((min(c.r, c.b) - c.g) / max(hi, 0.01) * 1.7, 0.0, 1.0));
}
vec3 scorched(vec3 c) {
	float n = noise(m.xz * 0.55 + seed) * 0.6 + noise(m.xz * 1.7 - seed) * 0.4;
	return mix(c, vec3(0.012) + 0.07 * c, smoothstep(1.0 - burnt * 1.15, 1.2 - burnt * 1.15, n) * 0.94);
}
void fragment() {
	vec3 c = scorched(painted(COLOR.rgb) * (0.86 + 0.26 * noise(m.xz * 0.7 + seed)));
	vec3 e = vec3(0.0);
	float s = 0.0;
	if (look > 0.0) {
		vec2 g = vec2(m.x * turn.x - m.z * turn.y, m.x * turn.y + m.z * turn.x);
		vec4 t = texture(sheet, frame.xy + vec2(g.x, g.y * 0.809 - (m.y - belly) * 0.588) * frame.zw);
		vec3 n = vec3(n0.x * head.x - n0.z * head.y, n0.y, n0.x * head.y + n0.z * head.x);
		s = look * step(0.9, t.a) * smoothstep(0.0, 0.12, dot(n, vec3(0.0, 0.809, 0.588)));
		e = scorched(painted(t.rgb * tint)) * leans(n, n1) * s;
		c *= 1.0 - s;
	}
	float a = 1.0;
	float h = w.y + (noise(w.xz * 0.5 - TIME) - 0.5) * 0.9;
	if (h < 0.0) {        // Below the surface, as the hull.
		float under = clamp(0.5 - h * 0.07, 0.0, 0.97);
		c = mix(c, vec3(0.0), under);
		e = mix(e, vec3(0.025, 0.19, 0.25), under);
		a = 1.0 - smoothstep(2.0, 14.0, -h);
	}
	ALBEDO = c;
	ROUGHNESS = 0.55; SPECULAR = h < 0.0 ? 0.0 : 0.3 * (1.0 - burnt) * (1.0 - s);
	EMISSION = mix(e, vec3(1.0, 0.9, 0.7), white * 0.5);
	ALPHA = a;
}
