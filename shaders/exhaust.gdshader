shader_type canvas_item;
render_mode blend_premul_alpha, unshaded, skip_vertex_transform;
// The motors of all missiles. Written once a tick, the way in between happens here.
// The matrix: where it was | where it is | direction, length. COLOR: the flame, and how strong. INSTANCE_CUSTOM: width, 1 + how much vapour is around it, seed, -.
#include "fire.gdshaderinc"
uniform sampler2D wisps : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform float part = 0.0;                                              // How much of the tick is over.
uniform float night = 0.0;
uniform float far = 1.0;
uniform vec3 light = vec3(1.0);
varying vec2 p;                                                        // In lengths of the missile: x forward from its middle.
varying vec4 tint;
varying flat vec4 k;                                                   // Power, width, vapour, seed.

void vertex() {
	float s = MODEL_MATRIX[3].y * far, a = MODEL_MATRIX[3].x, power = COLOR.a;
	vec2 d = vec2(cos(a), sin(a));
	tint = COLOR;
	k = vec4(power, INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.z);
	float back = max(0.8, 1.0 + 1.9 * power), side = max(0.75, 0.75 + 0.75 * power);
	p = vec2(mix(-back, 0.75, UV.x), (UV.y - 0.5) * 2.0 * side);
	VERTEX = power <= 0.0 && k.z <= 1.0 ? vec2(0.0) : mix(MODEL_MATRIX[0].xy, MODEL_MATRIX[1].xy, part) + (d * p.x + vec2(-d.y, d.x) * p.y) * s;
}
void fragment() {
	vec3 c = vec3(0.0);
	float alpha = 0.0;
	if (k.x > 0.0) {
		float f = flicker(clock * 34.0, k.w), x = -0.43 - p.x;             // Behind the nozzle.
		float l = (0.62 + 0.36 * f) * (0.25 + 0.75 * k.x) * 1.25, u = x / l;
		float n = texture(wisps, vec2(x * 0.35 - clock * 2.3 + k.w, p.y * 0.35 + k.w * 5.0)).g - 0.5;
		float w = k.y * (0.75 + 0.55 * sqrt(max(u, 0.0))) * smoothstep(-0.12, 0.05, u) * (1.0 - smoothstep(0.35, 1.0, u)), y = abs(p.y + n * 0.12 * u) / max(w, 0.001);
		float body = (1.0 - smoothstep(0.2, 1.0, y)) * step(0.001, w) * (1.0 + n * u), core = (1.0 - smoothstep(0.1, 0.62, y)) * (1.0 - smoothstep(0.05, 0.72, u)) * step(-0.06, u);
		vec2 g = vec2(p.x + 0.43 + 0.25 * l, p.y);
		float r = length(g * vec2(0.62, 1.0)), halo = pow(max(0.0, 1.0 - r / (0.62 + 0.62 * k.x)), 2.4) * (0.75 + 0.25 * f);
		c = tint.rgb * body * 1.1 + vec3(1.0, 0.96, 0.84) * core + mix(tint.rgb, vec3(1.0, 0.6, 0.25), 0.3) * halo * (0.30 + 0.65 * night);
		alpha = clamp(body * 0.35, 0.0, 1.0);
	}
	if (k.z > 1.0) {                                                     // Where the air is squeezed it turns white for a moment.
		float x = 0.16 - p.x, w = 0.10 + 0.95 * max(x, 0.0);
		float n = texture(wisps, vec2(p.y * 0.4 + k.w, x * 0.5 - clock * 3.0)).r, on = smoothstep(0.35, 0.75, flicker(clock * 5.0, k.w + 0.5));
		float y = abs(p.y) / w, a = smoothstep(0.0, 0.03, x) * (1.0 - smoothstep(0.1, 0.46, x)) * (1.0 - smoothstep(0.82, 1.0, y)) * (0.25 + 0.75 * smoothstep(0.3, 0.95, y)) * (0.4 + n) * (0.22 + 0.5 * on) * (k.z - 1.0);
		a = clamp(a, 0.0, 1.0);
		c = c * (1.0 - a) + vec3(0.94, 0.97, 1.0) * light * a;
		alpha = max(alpha, a);
	}
	COLOR = vec4(c, alpha);
}
