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

float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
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
	vec2 px = floor(map / 2.0) * 2.0;
	if (kind < 0.5) {                 // The blast runs over the water and tears spray off it.
		float r = 0.96 * (1.0 - pow(1.0 - age, 2.2)) + 0.02, w = atan(q.y, q.x);
		float ray = noise(vec2(w * 5.0 + seed * 50.0, age * 1.5)) * 0.5 + noise(px / 13.0) * 0.5;
		float in_ = r - d * (1.0 + 0.07 * (noise(px / 40.0 + seed * 20.0) - 0.5) + 0.05 * (noise(px / 11.0) - 0.5));
		float edge = smoothstep(-0.012, 0.004, in_) * smoothstep(0.03 + 0.08 * ray, 0.0, in_) * smoothstep(0.2, 0.75, ray);
		float tail = smoothstep(0.0, 0.02, in_) * smoothstep(0.42, 0.0, in_) * smoothstep(0.5, 0.85, noise(px / vec2(8.0, 5.0)) * 0.6 + ray * 0.45);
		a = (edge * 0.75 + tail * 0.42) * (1.0 - age) * (1.0 - age * 0.5);
		c *= 0.9 + 0.2 * ray;
	} else if (kind < 1.5) {          // Its light on the waves.
		vec2 u = vec2(px.x * 0.8 + px.y * 0.6, px.y * 0.8 - px.x * 0.6);                          // Along the swell.
		float n = noise(vec2(u.x / 7.0 - now * 1.6, u.y / 21.0)) * 0.55 + noise(vec2(u.x / 19.0 - now, u.y / 60.0)) * 0.45;
		float fall = pow(max(0.0, 1.0 - d), 1.6), l = fall * fall * 0.6 + fall * smoothstep(0.5, 0.85, n + fall * 0.15) * 1.1;
		COLOR = vec4(tint.rgb * l * tint.a * pow(1.0 - age, 1.5) * (0.88 + 0.12 * sin(now * 61.0 + seed * 9.0)), 0.0);
	} else if (kind < 2.5) {          // White water that stays and falls apart.
		float n = noise(px / 11.0 + seed * 60.0) * 0.5 + noise(px / 5.0 - seed * 30.0 + age) * 0.3 + noise(px / 29.0) * 0.4;
		a = smoothstep(0.25, 0.55, n + 0.75 - d * (0.95 + 0.2 * n) - age * 0.95) * (1.0 - age * 0.7);
		a *= smoothstep(0.0, 0.06, age) * (0.45 + 0.75 * smoothstep(0.3, 0.75, noise(px / vec2(7.0, 4.0) + age * 2.0) * 0.6 + noise(px / 17.0) * 0.4 + 0.25 * (1.0 - age) * (1.0 - d)));
	} else if (kind < 3.5) {          // A piece falls in: a little crown and a ring.
		float up = smoothstep(0.12 + 0.06 * noise(vec2(q.y * 9.0, seed * 50.0)), 0.02, abs(q.x + 0.05 * sin(seed * 90.0) * q.y)) * step(q.y, 0.05) * step(-0.95 * sin(min(1.0, age * 1.4) * 3.14), q.y);
		float r = length(q * vec2(1.0, 1.25));
		a = max(up * 0.95, 0.8 * smoothstep(0.12, 0.0, abs(r - 0.15 - 0.7 * sqrt(age))) * (1.0 - age));
	} else {                          // Scorched pieces that float for a while.
		vec2 s = abs(vec2(q.x * cos(seed * 44.0) + q.y * sin(seed * 44.0), q.y * cos(seed * 44.0) - q.x * sin(seed * 44.0)));
		float piece = step(s.x + 0.25 * s.y * sin(seed * 70.0), 0.55) * step(s.y, 0.16 + 0.2 * fract(seed * 13.0)) ;
		a = piece; c = mix(c, vec3(0.75, 0.85, 0.88) * light, smoothstep(0.1, 0.0, abs(q.y - 0.42) ) * step(s.x, 0.6) * 0.0);
		a = max(a, 0.35 * smoothstep(0.75, 0.5, d)); c = mix(vec3(0.62, 0.75, 0.78) * light, c, piece);
		a *= smoothstep(1.0, 0.8, age) * smoothstep(0.0, 0.03, age);
	}
	if (kind < 0.5 || kind > 1.5) COLOR = vec4(c, 1.0) * clamp(a * tint.a, 0.0, 1.0);
}
