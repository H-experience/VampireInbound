shader_type canvas_item;
// A submarine seen through the water: blurred by the waves, blue-green, with a faint line of light around it so a black hull can be read.
uniform vec3 team : source_color = vec3(0.25, 0.55, 1.0);
uniform float deep = 1.0;          // 1 below, 0 at the surface
uniform float gone = 0.0;          // 1 sunk out of sight
uniform float glow = 0.5;
uniform float now = 0.0;
varying vec2 at;
varying vec4 tint;

void vertex() { at = VERTEX; tint = COLOR; }
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 w = vec2(sin(at.y * 0.21 + now * 1.9) + sin(at.y * 0.07 - now * 1.1), sin(at.x * 0.10 + now * 1.6)) * px * 1.3 * deep;
	vec4 t = texture(TEXTURE, UV + w);
	float hi = max(t.r, t.b);
	float k = clamp((min(t.r, t.b) - t.g) / max(hi, 0.01) * 1.7, 0.0, 1.0);
	vec3 c = mix(t.rgb, team * (0.4 + hi * 0.75), k);
	// Light moving over its back.
	float ray = smoothstep(0.55, 1.0, sin(at.x * 0.09 + at.y * 0.16 + now * 0.9 + sin(at.x * 0.05 - now * 0.7) * 1.6));
	c = mix(c, c * 0.62 + vec3(0.0, 0.028, 0.045) + ray * vec3(0.02, 0.07, 0.075), deep);
	float a = t.a * mix(1.0, 0.9, deep);
	float r = 3.2;
	float near = max(max(texture(TEXTURE, UV + w + vec2(r, 0.0) * px).a, texture(TEXTURE, UV + w - vec2(r, 0.0) * px).a),
		max(texture(TEXTURE, UV + w + vec2(0.0, r) * px).a, texture(TEXTURE, UV + w - vec2(0.0, r) * px).a));
	float rim = clamp(near - t.a, 0.0, 1.0) * deep;
	c = mix(c, mix(team, vec3(0.75, 0.95, 1.0), 0.45), rim);
	a = max(a, rim * glow);
	c = mix(c, vec3(0.02, 0.10, 0.14), gone);
	COLOR = vec4(c * tint.rgb, a * (1.0 - gone * gone) * tint.a);
}
