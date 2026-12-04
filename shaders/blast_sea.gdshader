shader_type canvas_item;
render_mode blend_premul_alpha, unshaded, skip_vertex_transform;
// What a blast does to the sea around it. All of it lies flat on the water, below the ships.
uniform float now = 0.0;
uniform vec3 light = vec3(1.0);
varying float age;                    // From 0 to 1.
varying flat float kind;
varying flat float seed;
varying vec2 map;
varying vec4 tint;

float hash(vec2 p) { vec3 q = fract(p.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// The way the swell runs, and across it, as in shaders/water.gdshader.
vec2 swell(vec2 p) { return vec2(p.x * 0.8 + p.y * 0.6, p.y * 0.8 - p.x * 0.6); }
// Foam is a net of bubbles: thick where it is new, then holes, then threads along the waves.
float net(vec2 p, float old) {
	vec2 u = swell(p) + 5.0 * vec2(noise(p / 14.0), noise(p / 14.0 + 40.0)); u.y /= 1.0 + 2.2 * old;
	float a = 1.0 - abs(2.0 * noise(u / 8.5) - 1.0), c = 1.0 - abs(2.0 * noise(u / 4.1 + 9.0) - 1.0), e = noise(u / 2.0 + 30.0);
	return a * 0.5 + c * 0.32 + e * 0.18;
}
void vertex() {
	float t = mod(now - INSTANCE_CUSTOM.x + 80.0, 64.0) - 16.0;
	age = t / INSTANCE_CUSTOM.y; kind = INSTANCE_CUSTOM.z; seed = INSTANCE_CUSTOM.w; tint = COLOR;
	if (age < 0.0 || age >= 1.0 || tint.a <= 0.0) { VERTEX = vec2(0.0); }
	else {
		vec2 p = VERTEX;
		if (kind > 3.5) p += vec2(0.0, 0.06 * sin(t * 1.7 + seed * 40.0)) ;                 // It bobs.
		map = (MODEL_MATRIX * vec4(p, 0.0, 1.0)).xy;
		if (kind > 3.5) map += vec2(1.6, 1.1) * t;
		VERTEX = map;
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float d = length(q), a = 0.0; vec3 c = tint.rgb * light;
	vec2 px = map;
	if (kind < 0.5) {                 // The blast runs over the water and tears spray off it.
		float r = 0.88 * (1.0 - pow(1.0 - age, 2.2)) + 0.02, w = atan(q.y, q.x);
		float ray = noise(vec2(w * 5.0 + seed * 50.0, age * 1.5)) * 0.5 + noise(px / 13.0) * 0.5;
		float in_ = r - d * (1.0 + 0.07 * (noise(px / 40.0 + seed * 20.0) - 0.5) + 0.05 * (noise(px / 11.0) - 0.5));
		float edge = smoothstep(-0.02, 0.012, in_) * smoothstep(0.04 + 0.08 * ray, 0.0, in_) * smoothstep(0.15, 0.8, ray);
		float tail = smoothstep(0.0, 0.03, in_) * smoothstep(0.42, 0.0, in_) * smoothstep(0.42, 0.95, net(px * 0.8, 0.4) * 0.7 + ray * 0.4);
		a = (edge * 0.7 + tail * 0.4) * (1.0 - age) * (1.0 - age * 0.5);
		c *= 0.9 + 0.2 * ray;
	} else if (kind < 1.5) {          // Its light on the waves.
		vec2 u = swell(px);
		float n = noise(vec2(u.x / 6.0 - now * 1.6, u.y / 17.0)) * 0.45 + noise(vec2(u.x / 15.0 - now, u.y / 42.0)) * 0.4 + noise(vec2(u.x / 2.6 - now * 2.1, u.y / 7.0)) * 0.15;
		float fall = pow(max(0.0, 1.0 - d), 1.6), l = fall * fall * 0.75 + fall * smoothstep(0.36, 0.92, n + fall * 0.15) * 0.85;
		COLOR = vec4(tint.rgb * l * tint.a * (1.0 - age) * (0.88 + 0.12 * sin(now * 61.0 + seed * 9.0)), 0.0);
	} else if (kind < 2.5) {          // White water that stays and falls apart.
		float big = noise(px / 31.0 + seed * 60.0) * 0.6 + noise(px / 13.0 - seed * 30.0) * 0.4, thick = smoothstep(1.05, 0.1, d + 0.75 * (big - 0.5)) * (1.0 - 0.15 * age);
		float n = net(px + seed * 90.0, age), hole = mix(0.3, 0.82, pow(age, 0.5)) + 0.45 * (1.0 - thick);
		a = smoothstep(hole - 0.2, hole + 0.28, n + 0.12 * thick) * thick * smoothstep(0.0, 0.06, age) * smoothstep(1.0, 0.45, age) * (0.45 + 0.55 * n) + 0.14 * thick * thick * (1.0 - age);
		c *= 0.82 + 0.25 * n;
	} else if (kind < 3.5) {          // A piece falls in: a little crown and a ring.
		float tall = 0.95 * sin(min(1.0, age * 1.4) * 3.14), hi = clamp((0.05 - q.y) / max(tall, 0.05), 0.0, 1.0);
		float up = smoothstep(1.0, 0.0, abs(q.x + 0.1 * sin(seed * 90.0) * hi) / (0.14 + 0.2 * hi)) * smoothstep(0.1, 0.0, q.y) * smoothstep(1.0, 0.35, hi) * (0.55 + 0.45 * noise(q * vec2(9.0, 3.0) + seed * 50.0));
		float r = length(q * vec2(1.0, 1.25));
		a = max(up * 0.95, 0.6 * smoothstep(0.2, 0.0, abs(r - 0.1 - 0.6 * sqrt(age))) * (1.0 - age) * smoothstep(0.25, 0.7, noise(q * 5.0 + seed * 30.0)));
	} else {                          // Scorched pieces that float for a while.
		vec2 s = abs(vec2(q.x * cos(seed * 44.0) + q.y * sin(seed * 44.0), q.y * cos(seed * 44.0) - q.x * sin(seed * 44.0)));
		float piece = step(s.x + 0.25 * s.y * sin(seed * 70.0), 0.55) * step(s.y, 0.16 + 0.2 * fract(seed * 13.0)) ;
		a = max(piece, 0.3 * smoothstep(0.75, 0.4, d)); c = mix(vec3(0.62, 0.75, 0.78) * light, c, piece);
		a *= smoothstep(1.0, 0.8, age) * smoothstep(0.0, 0.03, age);
	}
	if (kind < 0.5 || kind > 1.5) COLOR = vec4(c, 1.0) * clamp(a * tint.a, 0.0, 1.0);
}
