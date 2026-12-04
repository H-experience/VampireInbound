shader_type canvas_item;
render_mode blend_premul_alpha, unshaded, skip_vertex_transform;
// Glowing pieces that fly in an arc, and what they leave in the air. One ribbon each, which works out its own way.
// The transform is no transform: x is the speed over the sea, y the speed upwards and the height at the start, the origin the place.
uniform float now = 0.0;
uniform vec3 light = vec3(1.0);
uniform float far = 1.0;              // Pixels of the map for one on the screen, so that nothing gets too thin to see.
const float DRAG = 0.9;               // As in game/blasts.gd.
const float PULL = 190.0;
varying vec2 at;                      // Seconds since the piece came by, how far from the middle.
varying flat vec4 is;                 // Age, smoke, seed, how hot.
varying float left;                   // Seconds until it is in the water.
varying float run;                    // Along the way in pixels.

vec3 way(vec2 o, vec2 v, vec2 up, float t) {      // Place on the screen, and height.
	float e = (1.0 - exp(-DRAG * t)) / DRAG, g = PULL / DRAG, z = max(0.0, up.y + (up.x + g) * e - g * t);
	return vec3(o + v * e - vec2(0.0, z), z);
}
void vertex() {
	float age = mod(now - INSTANCE_CUSTOM.x + 80.0, 64.0) - 16.0, life = INSTANCE_CUSTOM.y, hang = COLOR.a, size = INSTANCE_CUSTOM.z;
	vec2 o = MODEL_MATRIX[3].xy, v = MODEL_MATRIX[0].xy, up = MODEL_MATRIX[1].xy;
	if (age < 0.0 || age > life + hang || size <= 0.0) { VERTEX = vec2(0.0); }
	else {
		float to = min(age, life), from = max(0.0, age - hang), t = mix(to, from, UV.x), since = age - t;
		vec3 p = way(o, v, up, t), q = way(o, v, up, max(0.0, t - 0.02)), r = way(o, v, up, t + 0.02);
		vec2 along = normalize(r.xy - q.xy + vec2(1e-4, 0.0));
		float smoky = COLOR.r;
		float wide = mix(max(size, far * 0.8) * (1.0 - 0.7 * UV.x), size * (1.1 + 6.5 * sqrt(since)), smoky);
		p.xy += vec2(9.0, -5.0) * since * since * smoky;                        // The wind.
		VERTEX = p.xy + along.yx * vec2(-1.0, 1.0) * (UV.y - 0.5) * 2.0 * wide + along * (UV.x < 0.01 ? size * 0.6 : 0.0);
		at = vec2(since, UV.y * 2.0 - 1.0); is = vec4(age, smoky, INSTANCE_CUSTOM.w, COLOR.g);
		run = length(p.xy - o) / (6.0 + size * 2.0);
		left = life - t;
		COLOR = vec4(COLOR.b, hang, life, size);
	}
}
float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float hang = COLOR.g, d = abs(at.y), old = at.x / hang;
	float cool = is.w * exp(-is.x * 1.1);
	float glow = cool * exp(-at.x * (is.y > 0.5 ? 30.0 : 9.0)) * smoothstep(1.0, 0.15, d) * step(is.x, COLOR.b + 0.03);
	vec3 hot = mix(vec3(0.9, 0.16, 0.02), vec3(1.0, 0.62, 0.2), smoothstep(0.15, 0.5, glow));
	hot = mix(hot, vec3(1.0, 0.95, 0.75), smoothstep(0.5, 0.95, glow)) * min(1.0, glow * 2.5);
	float n = noise(vec2(run * 1.6, at.y * 1.7 + is.z * 40.0)) * 0.6 + noise(vec2(run * 4.1 + 5.0, at.y * 3.0 - is.z * 30.0)) * 0.4;
	float a = is.y * COLOR.r * smoothstep(1.0, 0.2, d + (n - 0.35) * 1.1) * pow(max(0.0, 1.0 - old), 1.6) * smoothstep(0.0, 0.05, at.x) * smoothstep(1.5, 6.0, run) * mix(1.0, smoothstep(0.0, 0.22, left + 0.1 * n), step(COLOR.b, is.x));
	vec3 smoke = vec3(0.195, 0.155, 0.135) * (0.7 + 0.8 * n * (0.8 - 0.5 * at.y)) * light;
	COLOR = vec4(smoke * a + hot, a);
}
