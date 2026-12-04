shader_type canvas_item;
// Thin, broken clouds between the sea and the aircraft. They slide past faster than the sea, so you feel the height.
uniform vec2 size = vec2(1.0);
uniform vec2 eye = vec2(0.0);
uniform float now = 0.0;
uniform float power = 1.0;
uniform float thick = 1.0;
uniform vec3 tone = vec3(1.0);

float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float cloud(vec2 p) {
	float where = smoothstep(0.40 - 0.16 * (thick - 1.0), 0.72 - 0.16 * (thick - 1.0), noise(p / 1300.0 + 7.0));
	if (where <= 0.0) return 0.0;
	float n = noise(p / 310.0) * 0.5 + noise(p / 140.0 + 3.0) * 0.27 + noise(p / 62.0) * 0.15 + noise(p / 27.0) * 0.08;
	return smoothstep(0.42, 0.74, n) * where;
}
void fragment() {
	vec2 p = UV * size + eye * 0.16 + vec2(now * 9.0, now * 3.0);
	float a = cloud(p);
	float lit = a - cloud(p + vec2(26.0, -20.0));
	vec3 c = vec3(0.80, 0.87, 0.91) + 0.22 * clamp(-lit, -0.5, 0.6);
	COLOR = vec4(c * tone, a * 0.40 * min(thick, 1.25) * power);
}
