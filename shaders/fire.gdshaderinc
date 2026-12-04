// The colours of heat, as in shaders/blast.gdshader, and cheap flicker.
vec3 ramp(float h) {
	vec3 c = mix(vec3(0.0), vec3(0.55, 0.05, 0.005), clamp(h / 0.22, 0.0, 1.0));
	c = mix(c, vec3(1.0, 0.33, 0.035), clamp((h - 0.16) / 0.29, 0.0, 1.0));
	c = mix(c, vec3(1.0, 0.72, 0.22), clamp((h - 0.42) / 0.32, 0.0, 1.0));
	return mix(c, vec3(1.0, 0.98, 0.86), clamp((h - 0.7) / 0.3, 0.0, 1.0));
}
float hash1(float n) { return fract(sin(n * 12.9898) * 43758.547); }
float hash2(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
// Unsteady light, 0 to 1.
float flicker(float t, float seed) { float i = floor(t), f = fract(t); return mix(hash1(mod(i, 997.0) + seed * 91.0), hash1(mod(i + 1.0, 997.0) + seed * 91.0), f * f * (3.0 - 2.0 * f)); }
