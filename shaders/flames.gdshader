shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
// Whatever burns and shines and is put down anew in every frame, see game/flames.gd. INSTANCE_CUSTOM: what it is, strength, seed, one more.
#include "fire.gdshaderinc"
uniform sampler2D films : filter_linear_mipmap, repeat_disable;        // Heat and cover of the big fire, heat and cover of the small one.
uniform sampler2D wisps : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
uniform float night = 0.0;
uniform vec3 light = vec3(1.0);
varying flat vec4 k;
varying vec4 tint;
varying vec2 ua;
varying vec2 ub;
varying vec2 world;
varying flat float mixed;

void vertex() {
	k = INSTANCE_CUSTOM;
	tint = COLOR;
	VERTEX = UV - 0.5;                                                   // The mesh stands on its head.
	if (k.x < 1.5) {                                                     // The film stands on the middle of what burns, as it was filmed.
		VERTEX += k.x < 0.5 ? vec2(0.2067, -0.26) : vec2(0.2609, -0.3043);
		float f = mod(clock * k.w + k.z * 64.0, 64.0), i = floor(f), j = mod(i + 1.0, 64.0);
		mixed = f - i;
		ua = (vec2(mod(i, 8.0), floor(i / 8.0)) + UV) / 8.0;
		ub = (vec2(mod(j, 8.0), floor(j / 8.0)) + UV) / 8.0;
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	vec3 c = vec3(0.0);
	float a = 0.0;
	if (k.x < 1.5) {                                                     // FIRE, SMALL
		vec4 t = mix(texture(films, ua), texture(films, ub), mixed);
		vec2 h = k.x < 0.5 ? t.rg : t.ba;
		float e = h.x * h.x * k.y;
		c = ramp(e * 0.76) * (0.92 + 0.2 * e) + vec3(0.03, 0.028, 0.026) * h.y * light;
		a = max(h.y * (0.8 - 0.35 * clamp(e * 1.5, 0.0, 1.0)), c.r * 0.97);      // It covers most of what is behind it, or it turns green over foam.
		c *= tint.a;
		a *= tint.a;
	} else if (k.x < 2.5) {                                              // GLOW: strength is how much it flickers, the last one a white core.
		float f = 1.0 - k.y * flicker(clock * 9.0, k.z), g = max(0.0, 1.0 - r);
		c = (tint.rgb * (g * g + k.w * (1.0 - smoothstep(0.0, 0.35, r))) + vec3(1.0) * k.w * (1.0 - smoothstep(0.05, 0.22, r))) * tint.a * f;
	} else if (k.x < 3.5) {                                              // SHEEN: light on the water, broken by the waves.
		float f = 1.0 - k.y * flicker(clock * 7.0, k.z), g = max(0.0, 1.0 - r);
		vec2 w = vec2(world.x * 0.80 + world.y * 0.60, world.y * 0.80 - world.x * 0.60);
		float n = texture(wisps, vec2(w.x / 130.0 - clock * 0.17, w.y / 560.0)).g, m = texture(wisps, vec2(w.x / 47.0 - clock * 0.34, w.y / 230.0 + clock * 0.02)).g;
		float s = n * 0.55 + m * 0.6;
		s = s * s * (0.35 + 0.9 * smoothstep(0.62, 0.95, s));
		c = mix(tint.rgb, vec3(1.0, 0.62, 0.3), 0.35 * s * g) * tint.a * f * (0.38 * g * g + 1.5 * g * sqrt(g) * s);
	} else if (k.x < 4.5) {                                              // SHARD: a torn piece, glowing at its edges. strength is how hot.
		float w = atan(p.y, p.x), e = 0.50 + 0.22 * sin(w * 2.0 + k.z * 40.0) + 0.16 * sin(w * 5.0 + k.z * 90.0);
		a = 1.0 - smoothstep(-0.06, 0.02, r - e);
		c = mix(tint.rgb * light * (0.8 + 0.5 * p.y), ramp(0.38 + 0.4 * k.y), k.y * smoothstep(-0.34, -0.02, r - e)) * a;
	} else if (k.x < 5.5) {                                              // CHAFF: ten thousand strips that turn in the light.
		float w = k.z * 9.0;
		vec2 g = mat2(vec2(cos(w), sin(w)), vec2(-sin(w), cos(w))) * p * (24.0 + 8.0 * fract(k.z * 7.7)) + texture(wisps, p * 0.13 + k.z).rr * vec2(3.0, -3.0) + 60.0, q = floor(g), o = fract(g) - 0.5;
		float h = hash2(q), b = pow(max(0.0, sin(clock * (4.0 + 7.0 * h) + h * 60.0)), 9.0), keep = step(hash2(q + 7.0), 0.75 * max(0.0, 1.0 - r) * (1.15 - 0.5 * r));
		vec2 l = (o + vec2(h - 0.5, fract(h * 9.0) - 0.5) * 0.4) * (3.2 + 1.5 * fract(h * 17.0));
		float s = b * keep * exp(-2.2 * dot(l, l));
		float n = texture(wisps, p * 0.23 + k.z).r, haze = max(0.0, 1.0 - r) * smoothstep(0.2, 1.0, n) * 0.26;
		c = (vec3(0.86, 0.95, 1.0) * s * 0.85 * (0.4 + 0.6 * light) + vec3(0.78, 0.86, 0.92) * light * haze) * tint.a;
		a = haze * tint.a;
	} else if (k.x < 6.5) {                                              // BURNER: from right to left. The shocks stand still in it.
		float x = 0.5 - p.x * 0.5, y = abs(p.y), f = flicker(clock * 30.0, k.z), u = x / (0.82 + 0.18 * f);
		float n = texture(wisps, vec2(x * 0.7 - clock * 3.0, p.y * 0.2 + k.z)).g - 0.5;
		float w = 0.42 * (1.0 - 0.75 * u) * step(u, 1.0), b = (1.0 - smoothstep(0.1, 1.0, (y + n * 0.12 * u) / max(w, 0.001))) * max(0.0, 1.0 - u * u);
		float d = pow(0.5 + 0.5 * cos(u * 25.0 - 0.6), 3.0) * (1.0 - smoothstep(0.1, 0.75, u)) * (1.0 - smoothstep(0.0, 0.6, y / max(w, 0.001))), g = max(0.0, 1.0 - r);
		c = (tint.rgb * b + vec3(1.0, 0.9, 0.75) * (d * 0.9 + b * b * (1.0 - smoothstep(0.0, 0.3, u))) + tint.rgb * 0.30 * (0.25 + 0.75 * night) * g * g) * k.y * tint.a;
		a = b * 0.2;
	} else if (k.x < 7.5) {                                              // VAPOUR over the wings, torn off backwards (to the left).
		float n = texture(wisps, vec2(p.x * 0.22 + clock * 2.6, p.y * 0.35 + k.z)).g;
		float e = (1.0 - smoothstep(0.35, 1.0, abs(p.y))) * (1.0 - smoothstep(0.75, 1.0, p.x)) * smoothstep(-1.0, 0.5, p.x);
		a = e * smoothstep(0.25, 0.75, n + 0.25 * p.x) * k.y * tint.a;
		c = tint.rgb * light * a;
	} else {                                                             // HOSE: water in an arc, x goes along it.
		float x = UV.x, n = texture(wisps, vec2(x * 0.8 - clock * 1.9, k.z)).g, o = 1.0 - UV.y - 3.2 * x * (1.0 - x) - 0.05;
		float w = 0.07 + 0.22 * x * x * (0.5 + n);
		a = (1.0 - smoothstep(w * 0.3, w, abs(o + (n - 0.5) * 0.05 * x))) * (0.55 + 0.6 * n) * (1.0 - 0.45 * x) * tint.a;
		c = tint.rgb * light * a;
	}
	COLOR = vec4(c, a);
}
