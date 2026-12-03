shader_type canvas_item;
// Sprites of ships, jets and missiles: magenta becomes the team colour; ships also flash, scorch and break.
uniform vec3 team : source_color = vec3(0.25, 0.55, 1.0);
uniform float white = 0.0;
uniform float hurt = 0.0;          // 0 new, 1 wreck
uniform float heading = 0.0;
uniform float seed = 0.0;
uniform float drown = 0.0;         // 0 afloat, 1 gone
uniform vec3 cut = vec3(0.0);      // Direction along the hull, and which side to keep (-1, 1; 0 is whole).
varying vec2 at;
varying vec4 tint;

float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { at = VERTEX; tint = COLOR; }
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float hi = max(t.r, t.b);
	float k = clamp((min(t.r, t.b) - t.g) / max(hi, 0.01) * 1.7, 0.0, 1.0);
	vec3 c = mix(t.rgb, team * (0.35 + hi * 0.75), k);
	bool body = t.a > 0.9;
	if (hurt > 0.0 && body) {
		vec2 p = at / vec2(1.0, 0.81);
		p = vec2(p.x * cos(heading) + p.y * sin(heading), p.y * cos(heading) - p.x * sin(heading));
		float n = noise(p / 26.0 + seed) * 0.55 + noise(p / 9.0 - seed) * 0.3 + noise(p / 3.0) * 0.15;
		float s = smoothstep(0.92 - hurt * 0.62, 1.22 - hurt * 0.62, n);
		c = mix(c, vec3(0.05, 0.045, 0.04) + 0.12 * c, s * 0.9) * (1.0 - 0.18 * hurt);
	}
	float a = t.a;
	if (cut.z != 0.0) {
		float d = dot(at, cut.xy) + (noise(at / 5.0 + seed) - 0.5) * 16.0;
		if (d * cut.z < 0.0) a = 0.0;
		else if (d * cut.z < 6.0) c = mix(vec3(1.0, 0.5, 0.15), vec3(0.06), smoothstep(1.0, 6.0, d * cut.z));
	}
	c = mix(c, vec3(1.0, 0.95, 0.85), body ? white : 0.0);
	c = mix(c, vec3(0.04, 0.16, 0.22), drown * 0.85);
	a *= body ? 1.0 - drown * drown : 1.0 - min(1.0, drown * 2.5);
	COLOR = vec4(c * tint.rgb, a * tint.a);
}
