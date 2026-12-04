shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;
#include "sinking.gdshaderinc"
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 frame = vec4(0.0);    // Middle of her sprite in the sheet, and how much of the sheet a metre is.
uniform vec2 turn = vec2(1.0, 0.0);// Her heading, cosine and sine.
uniform vec2 head = vec2(1.0, 0.0);// The same, but not in steps.
uniform float soak = 0.0;          // How wet her sides are: 0 sails dry, 1 is in trouble.
uniform float look = 1.0;          // 1 wears the sprite, 0 wears her own paint in the light of the moment.
uniform vec3 team : source_color = vec3(0.25, 0.55, 1.0);
uniform float burnt[16];
uniform float sections = 12.0;
uniform float len = 150.0;
uniform float white = 0.0;
uniform float glow = 0.0;          // How hot the torn edge is.
uniform vec3 ray = vec3(0.0, 1.0, 0.0);  // Towards the camera, in model space.
uniform float murk = 12.0;         // Metres until the water hides her.
varying vec3 n0;
varying vec3 n1;

void vertex() { m = VERTEX; w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; n0 = NORMAL; n1 = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }

vec3 scorch(vec3 c, vec3 p) {
	float i = clamp((0.5 - p.x / len) * sections - 0.5, 0.0, sections - 1.0);
	float b = mix(burnt[int(i)], burnt[min(int(i) + 1, int(sections) - 1)], fract(i));
	if (keep != 0.0) b = max(b, 0.75 - abs(p.x - cut) / len * 7.0);
	vec2 q = p.xz + p.y * vec2(0.7, 0.4);
	float n = noise(q / 7.0 + seed) * 0.6 + noise(q / 2.6 - seed) * 0.4;
	return mix(c, vec3(0.006) + 0.08 * c, smoothstep(1.0 - b * 1.05, 1.25 - b * 1.05, n) * 0.92);
}

void fragment() {
	float d = keep == 0.0 ? 99.0 : torn(m);
	if (d < 0.0) discard;
	vec3 at = w, c, e = vec3(0.0);
	if (FRONT_FACING) {
		vec2 q = m.xz + m.y * vec2(0.3, 0.8);
		c = COLOR.rgb;
		float k = clamp((min(c.r, c.b) - c.g) / max(max(c.r, c.b), 0.01) * 1.7, 0.0, 1.0);
		c = mix(c * (0.82 + 0.3 * noise(q * 0.22) + 0.1 * noise(q * 0.9)), team * 0.5, k);      // Half, because the light comes on top.
		if (m.y > 1.5) c += 0.022 * (1.0 - smoothstep(0.0, 0.09, max(c.r, max(c.g, c.b))));      // The tar of the deck as grey as on the sprite.
		if (m.y < 1.5) c *= 0.75 + 0.5 * noise(vec2(m.x * 0.06, m.y * 0.7 + m.z * 0.1) + seed);          // Growth and rust on the bottom.
		// The sprite, thrown onto her from where the camera was while she floated level.
		vec2 g = vec2(m.x * turn.x - m.z * turn.y, m.x * turn.y + m.z * turn.x);
		vec4 t = texture(sheet, frame.xy + vec2(g.x, g.y * 0.809 - m.y * 0.588) * frame.zw);
		vec3 n = vec3(n0.x * turn.x - n0.z * turn.y, n0.y, n0.x * turn.y + n0.z * turn.x);
		float s = look * step(0.9, t.a) * smoothstep(0.0, 0.12, dot(n, vec3(0.0, 0.809, 0.588)));
		t.rgb *= leans(vec3(n0.x * head.x - n0.z * head.y, n0.y, n0.x * head.y + n0.z * head.x), n1);
		t.rgb *= 1.0 - 0.5 * soak * smoothstep(4.6, 0.6, w.y);
		float hi = max(t.r, t.b);
		t.rgb = mix(t.rgb, team * (0.35 + hi * 0.75), clamp((min(t.r, t.b) - t.g) / max(hi, 0.01) * 1.7, 0.0, 1.0));
		c = scorch(c, m); t.rgb = scorch(t.rgb, m);
		float hot = keep == 0.0 ? 0.0 : glow * (1.0 - smoothstep(0.3, 2.6, d));
		e = t.rgb * s + vec3(1.0, 0.28, 0.04) * hot * 1.4;
		c *= (1.0 - s) * (1.0 - hot);
		float wet = smoothstep(5.0, 0.5, w.y);
		c *= 1.0 - 0.35 * wet;
		ROUGHNESS = mix(0.75, 0.35, wet); SPECULAR = 0.3 * (1.0 - s);
	} else if (keep != 0.0) {
		// Looking into her: what the break laid open, drawn on the plane of the cut.
		NORMAL = -NORMAL;
		vec3 p = m + ray * ((cut - m.x) / (abs(ray.x) < 0.001 ? 0.001 : ray.x));
		at += (MODEL_MATRIX * vec4(p - m, 0.0)).xyz;
		vec2 u = vec2(p.z + 50.0, p.y + 20.0) / vec2(6.4, 3.4);
		vec2 room = floor(vec2(u.x + floor(u.y) * 0.37, u.y)), f = fract(vec2(u.x + floor(u.y) * 0.37, u.y));
		float wall = max(step(0.86, f.y), step(0.93, f.x));
		float r = hash(room + seed);
		float fire = glow * step(0.5, r) * (0.5 + 0.5 * noise(u * 2.0 + vec2(0.0, -TIME * 2.5)));
		c = mix(vec3(0.012) * (0.5 + r), vec3(0.1, 0.09, 0.08), wall);
		e = mix(vec3(1.0, 0.3, 0.05) * fire * (1.15 - f.y), vec3(0.5, 0.12, 0.02) * glow * 0.35, wall);
		ROUGHNESS = 0.9; SPECULAR = 0.0;
	} else {
		c = vec3(0.01);
	}
	float a = 1.0;
	float h = at.y + (noise(at.xz * 0.16 + vec2(TIME * 0.7, seed)) - 0.5) * 2.2 + (noise(at.xz * 0.5 - TIME) - 0.5) * 0.9;
	if (h < 0.0) {
		float under = clamp(0.6 - h / murk * 0.9, 0.0, 0.97);
		float foam = smoothstep(-2.2, -0.2, h) * 0.85;
		c = mix(c, vec3(0.0), max(under, foam));
		e = mix(mix(e, vec3(0.025, 0.19, 0.25), under), vec3(0.58, 0.8, 0.85), foam);
		SPECULAR = 0.0;
		a = 1.0 - smoothstep(0.15, 1.0, -h / murk);
	}
	ALBEDO = c;
	EMISSION = mix(e, vec3(1.0, 0.9, 0.7), white * 0.7);
	ALPHA = a;
}
