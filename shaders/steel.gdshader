shader_type canvas_item;
// The command console: dark painted steel with rivets and a lit upper edge.
uniform vec2 size = vec2(1920.0, 240.0);
float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = floor(UV * size);
	float brushed = noise(vec2(p.x / 60.0, p.y * 1.3)) * 0.5 + noise(vec2(p.x / 9.0, p.y * 2.1)) * 0.25;
	float worn = noise(p / 46.0) * 0.6 + noise(p / 12.0) * 0.4;
	vec3 c = vec3(0.105, 0.145, 0.165) * (0.72 + 0.4 * brushed) * (1.15 - 0.5 * UV.y);
	c *= 0.82 + 0.3 * worn;
	c = mix(c, vec3(0.17, 0.125, 0.085), smoothstep(0.74, 0.9, worn) * 0.5);
	float top = p.y;
	c = mix(c, vec3(0.42, 0.53, 0.57), smoothstep(5.0, 0.0, top) * 0.8);
	c *= 1.0 - 0.6 * smoothstep(2.0, 0.0, abs(top - 8.0));
	vec2 r = vec2(mod(p.x + 24.0, 48.0) - 24.0, p.y - 5.0 - step(size.y * 0.5, p.y) * (size.y - 11.0));   // Rivets along both edges.
	float d = length(r);
	c = mix(c, vec3(0.30, 0.38, 0.41) * (0.9 - 0.16 * (r.x + r.y)), smoothstep(3.6, 2.6, d));
	COLOR = vec4(c, 1.0);
}
