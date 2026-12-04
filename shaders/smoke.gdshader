shader_type canvas_item;
render_mode blend_premul_alpha, unshaded, skip_vertex_transform;
// Smoke and steam made of puffs that roll in themselves (art/fires.py), and embers and tracers. Each one only says where and how it begins, see game/pyro.gd.
// The matrix: speed | size at the end, and which part of it it begins with | place. INSTANCE_CUSTOM: born, seconds, how much the wind takes it, seed + ten times the light of the fire below.
#include "fire.gdshaderinc"
uniform sampler2D puffs : filter_linear_mipmap, repeat_disable;      // Sun, sky, light from below, cover.
uniform float now = 0.0;
uniform float night = 0.0;
uniform float far = 1.0;
uniform vec3 sun = vec3(1.0);
uniform vec3 sky = vec3(0.6);
uniform vec2 wind = vec2(46.0, -21.0);
const float SMOKE = 1.5, EMBER = 2.5;                                  // Up to here the wind says what it is.
varying vec2 ua;
varying vec2 ub;
varying flat vec4 k;                                                   // Between the frames, how old, light from below, what it is.
varying vec4 tint;
varying vec2 from_mid;

void vertex() {
	float t = mod(now - INSTANCE_CUSTOM.x + 80.0, 64.0) - 16.0, q = t / INSTANCE_CUSTOM.y, what = INSTANCE_CUSTOM.z;
	float seed = fract(INSTANCE_CUSTOM.w), lit = floor(INSTANCE_CUSTOM.w) * 0.1;
	vec2 v = MODEL_MATRIX[0].xy, p = MODEL_MATRIX[3].xy;
	float size = MODEL_MATRIX[1].x, from = MODEL_MATRIX[1].y;
	tint = COLOR;
	from_mid = UV * 2.0 - 1.0;
	if (COLOR.a <= 0.0 || q < 0.0 || q >= 1.0) { VERTEX = vec2(0.0); }
	else if (what < SMOKE) {
		float e = (1.0 - exp(-1.7 * t)) / 1.7;
		p += v * e + wind * what * (t - (1.0 - exp(-0.9 * t)) / 0.9) * (0.82 + 0.36 * seed);
		p.y -= what * 13.0 * e;
		p += vec2(sin(t * 0.9 + seed * 40.0), cos(t * 0.7 + seed * 23.0)) * size * 0.05 * q;
		float s = size * mix(from, 1.0, 1.0 - pow(1.0 - q, 1.8)), a = (fract(seed * 7.3) - 0.5) * 0.8 + (seed - 0.5) * t * 0.12;
		vec2 c = UV - 0.5;
		VERTEX = p + mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * c * s;
		float f = clamp(pow(q, 0.8) * 15.0, 0.0, 14.99), row = floor(seed * 3.999) * 2.0, i = floor(f);
		ua = (vec2(mod(i, 8.0), row + floor(i / 8.0)) + UV) / 8.0;
		i += 1.0;
		ub = (vec2(mod(i, 8.0), row + floor(i / 8.0)) + UV) / 8.0;
		k = vec4(f - i + 1.0, q, lit * (what > 0.95 ? 0.75 * exp(-t * 1.1) + 0.25 * exp(-t * 0.35) : exp(-t * 2.6)), 0.0);
	} else {
		bool ember = what < EMBER;
		float e = ember ? (1.0 - exp(-1.2 * t)) / 1.2 : t;
		p += v * e;
		vec2 w = v;
		if (ember) {
			p += wind * 1.5 * (t - e) + vec2(sin(t * 5.0 + seed * 50.0), cos(t * 4.1 + seed * 31.0)) * 5.0 * q;
			w = v * exp(-1.2 * t) + wind * 1.5 + vec2(cos(t * 5.0 + seed * 50.0), -sin(t * 4.1 + seed * 31.0)) * 20.0;
		}
		vec2 d = normalize(w + vec2(0.001, 0.0));
		float wide = size * max(1.0, far * 0.8), l = ember ? wide + length(w) * 0.035 : from;
		VERTEX = p + d * (UV.x - 0.5) * l + vec2(-d.y, d.x) * (UV.y - 0.5) * wide;
		k = vec4(0.0, q, ember ? 0.6 + 0.4 * sin(t * 31.0 + seed * 60.0) : 1.0, 1.0);
		ua = UV;
	}
}
void fragment() {
	if (k.w > 0.5) {
		vec2 d = abs(ua - 0.5) * 2.0;
		float a = max(0.0, 1.0 - d.x * d.x) * max(0.0, 1.0 - d.y), left = (1.0 - smoothstep(0.6, 1.0, k.y)) * k.z * tint.a;
		COLOR = vec4((tint.rgb * a + vec3(a * a * a * a)) * left, 0.0);
	} else {
		vec4 c = mix(texture(puffs, ua), texture(puffs, ub), k.x);
		float gone = smoothstep(0.2, 1.0, k.y);                          // The thin parts go first.
		float left = tint.a * smoothstep(0.0, 0.04, k.y) * (1.0 - gone) * mix(1.0, 0.45, smoothstep(0.1, 0.6, k.y)) * smoothstep(gone * 0.85 - 0.15, gone * 0.85 + 0.3, c.a);
		left *= 1.0 - smoothstep(mix(0.9, -0.1, gone), 1.15, length(from_mid));
		vec3 s = tint.rgb * (sun * c.r + sky * c.g);
		COLOR = vec4((s + vec3(1.0, 0.36, 0.07) * c.b * k.z * (0.35 + 0.65 * night)) * left, c.a * left);
	}
}
