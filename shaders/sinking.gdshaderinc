// A ship that goes down, in 3D. Model space: x to the bow, y up, z to starboard, metres. The sea is y = 0 in the world.
uniform float cut = 0.0;           // Where she broke, in metres from the middle.
uniform float keep = 0.0;          // Which side of it this half is: 1 bow, -1 stern, 0 whole.
uniform float seed = 0.0;
const vec3 SUN = vec3(-0.583, 0.720, -0.377);
varying vec3 m;
varying vec3 w;

float hash(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// How much light a surface gets when it leans, against how much it had on a level ship. A little more than in nature, so that it can be read.
float leans(vec3 level, vec3 now) {
	float k = (0.4 + 0.8 * max(dot(now, SUN), 0.0)) / (0.4 + 0.8 * max(dot(level, SUN), 0.0));
	return clamp(pow(k, 1.35), 0.4, 1.5);
}
// Torn plates: how far this spot is from the break.
float torn(vec3 p) {
	float q = noise(p.yz * 0.16 + seed) * 9.0 + noise(p.yz * 0.6 - seed) * 4.0 - 6.5;
	return (p.x - cut) * keep + q * keep;
}
