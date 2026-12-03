shader_type canvas_item;
// Shockwaves that bend the picture, a flash, and a red edge while missiles are inbound.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform vec4 waves[8];   // x, y (0 to 1), radius and strength, in screen heights.
uniform float aspect = 1.777;
uniform float flash = 0.0;
uniform float danger = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV; vec2 off = vec2(0.0); float shine = 0.0;
	for (int i = 0; i < 8; i++) {
		if (waves[i].w <= 0.0) continue;
		vec2 d = (uv - waves[i].xy) * vec2(aspect, 1.0);
		float l = length(d); float band = exp(-pow((l - waves[i].z) / 0.022, 2.0));
		off -= normalize(d + 1e-5) / vec2(aspect, 1.0) * band * waves[i].w;
		shine += band * waves[i].w * 5.0;
	}
	vec3 c = texture(screen, uv + off).rgb;
	float ca = length(off) * 0.5;
	c.r = texture(screen, uv + off * (1.0 + 0.5 * step(0.0001, ca))).r;
	c += shine * vec3(0.9, 0.95, 1.0) + flash * vec3(1.0, 0.85, 0.6);
	vec2 e = abs(uv - 0.5) * 2.0;
	c = mix(c, vec3(0.75, 0.06, 0.03), danger * smoothstep(0.72, 1.15, max(e.x, e.y)) * 0.55);
	COLOR = vec4(c, 1.0);
}
