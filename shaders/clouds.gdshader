shader_type canvas_item;
// Thin, broken clouds between the sea and the aircraft. They slide past faster than the sea, so you feel the height.
uniform vec2 size = vec2(1.0);
uniform vec2 eye = vec2(0.0);
uniform float now = 0.0;
uniform float power = 1.0;
uniform float thick = 1.0;
uniform vec3 tone = vec3(1.0);
uniform vec2 corner = vec2(0.0);
uniform vec4 sensors[96];          // As in water.gdshader: clouds over a sea that nobody sees are dark as well.
uniform int sensor_count = 0;

float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
const mat2 R = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));                  // Every layer is turned, or the squares of the noise show.
float cloud(vec2 p) {
	p += 120.0 * vec2(noise(p / 350.0 + 11.0), noise(R * p / 330.0 + 29.0));
	float where = noise(R * p / 1500.0 + 7.0) * 0.65 + noise(R * R * p / 700.0 + 3.0) * 0.35;
	where = smoothstep(0.53 - 0.25 * (thick - 1.0), 0.83 - 0.25 * (thick - 1.0), where);
	if (where <= 0.0) return 0.0;
	p += 36.0 * vec2(noise(p / 90.0 + 5.0), noise(R * p / 84.0 + 17.0));
	float n = noise(R * p / 260.0) * 0.40 + noise(R * R * p / 118.0 + 3.0) * 0.28 + noise(p / 53.0) * 0.18 + noise(R * p / 23.0) * 0.14;
	return smoothstep(0.62 - 0.32 * where, 0.92 - 0.30 * where, n);
}
void fragment() {
	vec2 p = UV * size + eye * 0.16 + vec2(now * 9.0, now * 3.0);
	float a = cloud(p);
	float sun = a - cloud(p + vec2(26.0, -20.0));
	vec3 c = vec3(0.80, 0.87, 0.91) + 0.22 * clamp(-sun, -0.5, 0.6);
	float lit = 1.0;
	if (a > 0.01) {
		vec2 w = UV * size + corner;
		lit = 0.0;
		for (int i = 0; i < sensor_count; i++) lit = max(lit, smoothstep(-60.0, 120.0, sensors[i].z - distance(w, sensors[i].xy)));
	}
	COLOR = vec4(c * tone * mix(vec3(0.20, 0.25, 0.31), vec3(1.0), lit), a * 0.46 * min(thick, 1.25) * power);
}
