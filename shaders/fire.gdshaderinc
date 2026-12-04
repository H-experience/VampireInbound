// The colours of heat, as film sees them: brown, orange, pale yellow, white, and never one flat colour. And cheap flicker.
vec3 ramp(float h) { return 1.0 - exp(-8.0 * pow(max(h, 0.0), 1.25) * mix(vec3(1.0, 0.225, 0.03), vec3(1.0, 0.53, 0.24), h)); }
float hash1(float n) { return fract(sin(n * 12.9898) * 43758.547); }
float hash2(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
// Unsteady light, 0 to 1.
float flicker(float t, float seed) { float i = floor(t), f = fract(t); return mix(hash1(mod(i, 997.0) + seed * 91.0), hash1(mod(i + 1.0, 997.0) + seed * 91.0), f * f * (3.0 - 2.0 * f)); }
float noise2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y); }
