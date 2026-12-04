shader_type canvas_item;
render_mode blend_premul_alpha, unshaded, skip_vertex_transform;
// Streaks of smoke, vapour and foam. Every piece is the way something went in a moment; the ends move by themselves, so neighbours stay together.
// The matrix: from | to | when it was at each of them. INSTANCE_CUSTOM: the way of the piece before, seconds, width at the end, what (0 smoke, 1 wake, 2 vapour, 3 the end of smoke) + seed.
// COLOR.a over 1: a strong motor, which lights up its smoke.
uniform sampler2D wisps : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform float night = 0.0;
uniform float many = 0.0;                                              // How full the sky is.
uniform vec3 light = vec3(1.0);
uniform vec2 wind = vec2(46.0, -21.0);
varying vec4 tint;
varying vec3 at;                                                       // Along in seconds, across, how old from 0 to 1.
varying flat vec3 k;                                                   // What, seed, width.
varying float shade;
varying float hot;
varying vec2 world;
varying float tip;

void vertex() {
	vec2 a = MODEL_MATRIX[0].xy, b = MODEL_MATRIX[1].xy, when = MODEL_MATRIX[3].xy;
	float what = floor(INSTANCE_CUSTOM.w), life = INSTANCE_CUSTOM.y;
	tint = COLOR;
	k = vec3(what, fract(INSTANCE_CUSTOM.w), INSTANCE_CUSTOM.z);
	vec2 p = mix(a, b, UV.x), d = b - a;
	float born = mix(when.x, when.y, UV.x), t = clock - born, q = t / max(life, 0.01);
	if (COLOR.a <= 0.0 || clock - when.y >= life) { VERTEX = vec2(0.0); }
	else {
		q = clamp(q, 0.0, 1.0);
		float way = UV.x < 0.5 ? INSTANCE_CUSTOM.x : floor(atan(d.y, d.x + 1e-5) * 256.0 + 0.5) / 256.0;      // In the same steps as there, or there are gaps.
		vec2 n = vec2(-sin(way), cos(way));
		float w = k.z * 0.5;
		if (what == 1.0) w *= 0.10 + 0.5 * smoothstep(0.0, 0.16, q) + 0.4 * q;
		else {
			w *= 0.28 + 0.6 * sqrt(q) + 0.5 * q;
			p += wind * (what == 2.0 ? 0.5 : 0.75) * (t - (1.0 - exp(-1.2 * t)) / 1.2);
			float z = min(t * 0.55, 1.0) * k.z;
			float own = k.y * 61.0;
			p += (vec2(sin(p.x * 0.011 + p.y * 0.007 + own), cos(p.y * 0.012 - p.x * 0.009 + own * 1.7)) * 0.55
				+ vec2(sin(p.y * 0.031 + born * 0.9 + own * 2.3), cos(p.x * 0.026 - born * 1.1 - own * 1.3)) * 0.22
				+ vec2(sin(p.y * 0.083 + born * 2.9 + t), cos(p.x * 0.071 - born * 2.3 + own + t)) * 0.08) * z;
		}
		VERTEX = p + n * (UV.y - 0.5) * 2.0 * w;
		world = VERTEX;
		tip = what == 3.0 ? 1.0 - UV.x : 1.0;
		at = vec3(born, UV.y * 2.0 - 1.0, q);
		shade = dot(n * (UV.y - 0.5) * 2.0, vec2(-0.5, -0.8));
		hot = exp(-max(t, 0.0) * 7.0);
	}
}
void fragment() {
	float q = at.z, d = abs(at.y);
	float n = texture(wisps, vec2(at.x * 0.43 + k.y, at.y * 0.11 + k.y * 7.0)).r, m = texture(wisps, vec2(at.x * 1.1 - q * 0.2, at.y * 0.21 + k.y * 3.0)).g;
	if (k.x == 1.0) {                                                    // A wake: two edges that part, and foam between them that thins out.
		n = texture(wisps, world / 190.0).r;
		m = texture(wisps, world / vec2(118.0, 96.0) + k.y).g * 0.55 + m * 0.45;
		float e = (1.0 - smoothstep(0.0, 0.3, abs(d - 0.72))) * (1.0 - q), f = smoothstep(0.15 + 0.65 * q, 0.65 + 0.5 * q, m * 0.6 + n * 0.4 + 0.2 * (1.0 - d)) * (1.0 - smoothstep(0.55, 1.0, d));
		float a = tint.a * clamp(e * smoothstep(0.15, 0.7, m) + f, 0.0, 1.0) * (1.0 - q) * (0.75 + 0.25 * m);
		COLOR = vec4(tint.rgb * light * a, a);
	} else {
		float r = d + (n - 0.5) * mix(0.35, 1.15, sqrt(q)) + (m - 0.5) * mix(0.25, 0.75, sqrt(q));
		float a = (1.0 - smoothstep(mix(0.3, -0.25, sqrt(q)), 1.0, r)) * mix(1.3, 1.0 - 0.45 * many, smoothstep(0.0, 0.3, q)) * (1.0 - q) * (1.0 - 0.35 * q);
		a = clamp(a, 0.0, 1.0) * (1.0 - smoothstep(0.25, 1.0, q * (1.3 - 0.8 * n))) * min(tint.a, 1.0) * smoothstep(0.0, 1.0, tip);
		vec3 c = tint.rgb * light * (0.92 + 0.26 * shade + 0.28 * (n - 0.5));
		float glow = k.x == 2.0 ? 0.0 : hot * (0.22 + 0.9 * night) * (tint.a > 1.0 ? 1.0 : 0.6) * (1.0 - d * 0.6);
		COLOR = vec4((c + vec3(1.0, 0.5, 0.16) * glow) * a, a);
	}
}
