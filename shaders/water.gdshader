shader_type canvas_item;
// The sea, with the parts nobody of ours can see kept dark.
uniform float chart = 1.0;                                               // The lines of the map and the edge of what is seen.
uniform vec2 size;                 // World size in pixels.
uniform vec4 sensors[96];          // x, y, radius in world pixels.
uniform int sensor_count = 0;
uniform float now = 0.0;
uniform vec3 glint = vec3(0.0);    // The low sun or the moon on the waves.
uniform float rough = 0.0;         // 1: a storm.
varying vec2 wp;

float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// Height of the sea: a long swell from the north-west with shorter waves on top.
float sea(vec2 p) {
	float t = now;
	vec2 a = vec2(p.x * 0.80 + p.y * 0.60, p.y * 0.80 - p.x * 0.60);
	float h = noise(vec2(a.x / 150.0 - t * 0.22, a.y / 420.0)) * 1.5;
	h += noise(vec2(a.x / 58.0 - t * 0.42, a.y / 130.0 + t * 0.05)) * 0.85;
	vec2 b = vec2(p.x * 0.96 - p.y * 0.28, p.y * 0.96 + p.x * 0.28);
	h += noise(vec2(b.x / 23.0 - t * 0.7, b.y / 44.0 - t * 0.1)) * 0.42;
	h += noise(vec2(a.x / 10.0 - t * 0.9, b.y / 17.0)) * 0.17;
	return h;
}
void vertex() { wp = VERTEX - vec2(2500.0); }
void fragment() {
	vec2 p = wp;
	float big = noise(p / 1100.0 + 7.0) * 0.6 + noise(p / 370.0) * 0.4;
	vec3 deep = mix(vec3(0.018, 0.115, 0.19), vec3(0.03, 0.18, 0.245), big);
	vec3 shallow = mix(vec3(0.05, 0.27, 0.345), vec3(0.085, 0.36, 0.40), big);
	float h = sea(p), hx = sea(p + vec2(7.0, 0.0)), hy = sea(p + vec2(0.0, 7.0));
	vec2 g2 = vec2(hx - h, hy - h);
	float slope = dot(g2, vec2(0.75, 0.66)) * (3.2 + 1.5 * rough);                    // Lit from the top left.
	float crest = smoothstep(1.35, 2.15, h);
	vec3 col = mix(deep, shallow, clamp(0.36 + crest * 0.38 + slope * 0.62, 0.0, 1.0));
	col = mix(col, vec3(0.30, 0.50, 0.56), smoothstep(0.42, 0.85, slope) * 0.34);    // Sky on the bright side.
	float gust = smoothstep(0.42 - 0.3 * rough, 0.72 - 0.3 * rough, noise(p / 260.0 + vec2(now * 0.06, 3.0)));
	vec2 f = vec2(p.x * 0.80 + p.y * 0.60, p.y * 0.80 - p.x * 0.60);
	float line = noise(vec2(f.x / 13.0 - now * 0.5, f.y / 46.0)) * 0.6 + noise(vec2(f.x / 5.0 - now * 0.5, f.y / 15.0)) * 0.4;
	float cap = smoothstep(1.75 - 0.4 * rough, 2.15 - 0.3 * rough, h + slope * 0.4) * gust * smoothstep(0.60 - 0.06 * rough, 0.74, line);
	col = mix(col, vec3(dot(col, vec3(0.35, 0.45, 0.2))) * vec3(0.75, 1.0, 1.08), rough * 0.55);
	col += glint * smoothstep(0.12, 0.75, slope) * (0.35 + 0.65 * smoothstep(0.3, 0.8, noise(p / 620.0 + 3.0))) * 0.6;
	col = mix(col, vec3(0.74, 0.86, 0.88), cap * 0.75);                                       // White horses.
	vec3 s3 = fract((floor(wp / 3.0) + 17.0 * mod(floor(now * 3.0), 64.0)).xyx * 0.1031); s3 += dot(s3, s3.yzx + 33.33);
	float sparkle = step(0.994, fract((s3.x + s3.y) * s3.z)) * smoothstep(0.3, 0.7, slope) * smoothstep(1.6, 0.4, length(mod(wp, 3.0) - 1.5));
	col += vec3(0.35, 0.36, 0.30) * sparkle;
	float lit = 0.0, edge = 1e9;
	for (int i = 0; i < sensor_count; i++) {
		float d = sensors[i].z - distance(p, sensors[i].xy);
		lit = max(lit, smoothstep(-30.0, 90.0, d));
		edge = min(edge, -d);
	}
	col = mix(vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(0.27, 0.47, 0.64), col, lit);
	col += vec3(0.05, 0.16, 0.15) * smoothstep(7.0, 0.0, abs(edge)) * 0.7 * chart;
	vec2 g = abs(fract(wp / 960.0 + 0.5) - 0.5) * 960.0;
	col += vec3(0.012, 0.03, 0.033) * smoothstep(2.5, 0.5, min(g.x, g.y)) * chart;
	vec2 b = max(-wp, wp - size);
	if (max(b.x, b.y) > 0.0) col *= 0.35;
	COLOR = vec4(col, 1.0);
}
