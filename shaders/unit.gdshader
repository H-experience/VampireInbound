shader_type canvas_item;
// Sprites of ships, jets and missiles: magenta becomes the team colour; ships also flash, scorch and break.
uniform vec3 team : source_color = vec3(0.25, 0.55, 1.0);
uniform float white = 0.0;
uniform float hurt = 0.0;          // 0 new, 1 wreck
uniform float heading = 0.0;
uniform vec2 halfsize = vec2(100.0, 12.0);   // Half the length and half the beam, in pixels of the sheet.
uniform float burnt[16];           // Per section from the bow, 0 to 1.
uniform float hot[16];             // The light of the fires on her, per section. See game/pyro.gd.
uniform float sections = 0.0;
uniform vec3 float_ = vec3(0.0);   // How far it leans to starboard, how far the bow hangs down, how deep it lies. At 1 the sea reaches that edge.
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
	if (sections > 0.0) {
		vec2 p = at / vec2(1.0, 0.81);
		p = vec2(p.x * cos(heading) + p.y * sin(heading), p.y * cos(heading) - p.x * sin(heading)) / halfsize;
		if (body) {
			float i = clamp((0.5 - p.x * 0.5) * sections - 0.5, 0.0, sections - 1.0);
			float b = mix(burnt[int(i)], burnt[min(int(i) + 1, int(sections) - 1)], fract(i));
			float n = noise(at / 11.0 + seed) * 0.6 + noise(at / 4.0 - seed) * 0.4;
			c = mix(c, vec3(0.045, 0.04, 0.037) + 0.1 * c, smoothstep(1.0 - b * 1.05, 1.25 - b * 1.05, n) * 0.92);
			float h = mix(hot[int(i)], hot[min(int(i) + 1, int(sections) - 1)], fract(i));
			c += (c + 0.02) * vec3(2.6, 1.0, 0.28) * h * (0.82 + 0.18 * sin(TIME * 13.0 + p.x * 5.0) * sin(TIME * 7.7));
		}
		// The low side turns away from the light, and the sea comes over it.
		c *= 1.0 - 0.35 * clamp(float_.x * p.y, -0.6, 1.0);
		float deep = float_.x * p.y + float_.y * p.x + float_.z - 1.0 + (noise(at / 7.0 + vec2(TIME * 0.7, 0.0)) - 0.5) * 0.16;
		if (deep > 0.0) {
			float foam = 1.0 - smoothstep(0.02, 0.11, deep);
			c = mix(mix(c, vec3(0.03, 0.17, 0.23), clamp(0.5 + deep * 1.3, 0.0, 0.95)), vec3(0.8, 0.92, 0.94), foam * 0.75);
			a *= 1.0 - smoothstep(0.35, 0.95, deep);
		}
	}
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
