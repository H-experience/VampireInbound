shader_type canvas_item;
render_mode blend_mix, unshaded;
// Smoke, fire, foam and flashes. Each particle only says when it was born; the rest happens here.
uniform float now = 0.0;
uniform vec3 light = vec3(1.0);     // What the sky gives. Fire has its own.
varying float age;
varying flat float kind;
varying flat float seed;
varying vec4 tint;

float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	age = mod(now - INSTANCE_CUSTOM.x + 32.0, 32.0) / INSTANCE_CUSTOM.y;
	kind = INSTANCE_CUSTOM.z; seed = INSTANCE_CUSTOM.w;
	tint = COLOR;
	float grow = kind < 0.5 ? mix(0.3, 1.0, sqrt(clamp(age, 0.0, 1.0)))
		: kind < 1.5 ? mix(0.45, 1.0, pow(clamp(age, 0.0, 1.0), 0.35))
		: kind < 2.5 ? mix(0.15, 1.0, pow(clamp(age, 0.0, 1.0), 0.5))
		: mix(1.0, 0.5, clamp(age, 0.0, 1.0));
	VERTEX *= (age >= 1.0 || tint.a <= 0.0) ? 0.0 : grow;
	if (fract(kind) > 0.1) VERTEX += vec2(1.15, -0.62) * age * (1.5 + seed);     // With the wind, as the swell, and up.
}
void fragment() {
	float chunk = kind > 1.5 ? 90.0 : 26.0;
	vec2 uv = floor(UV * chunk + 0.5) / chunk;   // A little chunky, on purpose.
	float d = length(uv - 0.5) * 2.0;
	float n = noise(uv * 4.0 + seed * 41.0 + age * 0.8) * 0.65 + noise(uv * 9.0 - seed * 17.0) * 0.35;
	float a; vec3 c = tint.rgb;
	if (kind < 0.5) {          // Smoke
		a = smoothstep(1.0, 0.35, d + (n - 0.35) * 0.7) * pow(1.0 - age, 1.3);
		c *= (0.72 + 0.5 * (1.0 - uv.y) * n * 1.4) * light;
	} else if (kind < 1.5) {   // Fireball
		float h = clamp(1.25 - age * 1.35 - d * 0.55 + (n - 0.5) * 0.9, 0.0, 1.0);
		c = mix(vec3(0.10, 0.07, 0.06), vec3(0.85, 0.22, 0.04), smoothstep(0.08, 0.35, h));
		c = mix(c, vec3(1.0, 0.72, 0.2), smoothstep(0.35, 0.65, h));
		c = mix(c, vec3(1.0, 0.97, 0.8), smoothstep(0.65, 0.95, h));
		a = smoothstep(1.0, 0.7, d + (n - 0.4) * 0.6) * smoothstep(1.0, 0.65, age);
	} else if (kind < 2.5) {   // Ring
		a = 0.7 * smoothstep(0.13, 0.0, abs(d - 0.82) + (n - 0.5) * 0.16) * (1.0 - age) * (1.0 - age);
		c *= light;
	} else {                   // Glow
		a = pow(max(0.0, 1.0 - d), 2.0) * (1.0 - age);
	}
	COLOR = vec4(c, a * tint.a);
}
