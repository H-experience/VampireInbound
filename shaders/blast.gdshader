shader_type canvas_item;
render_mode blend_premul_alpha, unshaded, skip_vertex_transform;
#include "fire.gdshaderinc"
// The films of real blasts, see art/blasts.py. Each one only says when it began; the rest happens here.
// The sky lights the smoke, the fire has its own light. Between two frames everything goes on moving the way it did.
uniform sampler2D films : filter_linear_mipmap, repeat_disable;       // Sun on the smoke, sky on it, heat, cover.
uniform sampler2D moves : filter_linear, repeat_disable;
uniform sampler2D list : filter_nearest, repeat_disable;              // What lies where.
uniform float now = 0.0;
uniform vec3 sun = vec3(1.0);
uniform vec3 sky = vec3(0.6);
uniform vec2 wind = vec2(46.0, -21.0);
const float MOST = 32.0;                                              // As in art/pack_blasts.py.
varying vec2 cell;
varying flat vec4 ra;                                                 // Where the two frames lie,
varying flat vec4 rb;
varying flat vec4 off;                                                // and where they belong in the whole picture.
varying flat vec2 f;                                                  // How far from one to the other, how far through the film.
varying vec4 tint;
varying vec2 rel;                                                     // Where in the cloud, however large it has grown.
varying float high;                                                   // Above the sea, in units.
varying flat vec4 more;                                               // How fast it lets go of the foot, how much detail, seed, seconds.

void vertex() {
	float age = mod(now - INSTANCE_CUSTOM.x + 80.0, 64.0) - 16.0;
	int film = int(abs(INSTANCE_CUSTOM.y)) - 1;
	tint = COLOR;
	vec4 h = texelFetch(list, ivec2(film, 0), 0), g = texelFetch(list, ivec2(film, 1), 0), e = texelFetch(list, ivec2(film, 2), 0);      // w, h, first, count | middle, pixels for a unit, seconds | bend, how much the wind takes it along, leans it, how fast it rises
	float t = age * INSTANCE_CUSTOM.z / g.w;
	if (tint.a <= 0.0 || film < 0 || t < 0.0 || t >= 1.0) { VERTEX = vec2(0.0); }
	else {
		float i = clamp(pow(t, 1.0 / e.x) * h.w - 0.35, 0.0, h.w - 1.001);
		f = vec2(fract(i), t);
		int a = int(h.z) + int(i);
		ra = texelFetch(list, ivec2(a & 255, 4 + (a >> 8) * 2), 0); off.xy = texelFetch(list, ivec2(a & 255, 5 + (a >> 8) * 2), 0).xy;
		a += 1;
		rb = texelFetch(list, ivec2(a & 255, 4 + (a >> 8) * 2), 0); off.zw = texelFetch(list, ivec2(a & 255, 5 + (a >> 8) * 2), 0).xy;
		vec2 lo = min(off.xy, off.zw) - 3.0, hi = max(off.xy + ra.zw, off.zw + rb.zw) + 3.0;      // Only as large as it has to be.
		cell = mix(lo, hi, UV);
		vec2 p = (cell - g.xy) / g.z;
		p.x *= sign(INSTANCE_CUSTOM.y);
		high = -p.y;
		more = vec4(texelFetch(list, ivec2(film, 3), 0).xy, INSTANCE_CUSTOM.w, t * g.w);
		rel = (cell - mix(off.xy, off.zw, f.x)) / max(mix(ra.zw, rb.zw, f.x), vec2(1.0)) * h.xy;
		float blown = more.w - 0.8 * (1.0 - exp(-more.w / 0.8));
		p.y -= e.w * blown;
		VERTEX = (MODEL_MATRIX * vec4(p, 0.0, 1.0)).xy + wind * blown * (e.y + e.z * high);
	}
}
vec4 film_at(vec4 r, vec2 o, vec2 q, float lod) {
	q -= o;
	if (any(lessThan(q, vec2(-2.0))) || any(greaterThan(q, r.zw + 2.0))) return vec4(0.0);
	return textureLod(films, (r.xy + q) / vec2(textureSize(films, 0)), lod);
}
vec2 move_at(vec4 r, vec2 o, vec2 q) { return (texture(moves, (r.xy + clamp(q - o, vec2(2.0), r.zw - 2.0)) / vec2(textureSize(films, 0))).rg - 0.50196) * 2.0 * MOST; }
void fragment() {
	vec2 d = fwidth(cell);
	float lod = clamp(log2(max(max(d.x, d.y), 1e-4)), 0.0, 3.0);
	vec4 a = film_at(ra, off.xy, cell - move_at(ra, off.xy, cell) * f.x, lod);
	vec4 b = film_at(rb, off.zw, cell + move_at(rb, off.zw, cell) * (1.0 - f.x), lod);
	vec4 c = mix(a, b, f.x);
	float close = smoothstep(0.9, 0.35, max(d.x, d.y)) * more.y;                      // Nearer than it was filmed: finer folds that go along with the cloud.
	if (close > 0.0 && c.a > 0.004) {
		vec2 q = rel / 8.0 + vec2(c.r - c.g, c.b) * 1.2 + more.z * 60.0;
		float n = noise2(q) * 0.5 + noise2(vec2(q.x * 0.8 + q.y * 0.6, q.y * 0.8 - q.x * 0.6) * 2.3 + more.w * 1.5) * 0.32 + noise2(q * 5.1) * 0.18 - 0.5;
		c.b *= max(0.0, 1.0 + 0.6 * close * n); c.rg *= 1.0 + 0.9 * close * n;
		float a1 = clamp(c.a + 2.2 * close * n * c.a * (1.0 - c.a), 0.0, 1.0); c.rgb *= a1 / c.a; c.a = a1;
	}
	float gone = smoothstep(0.62, 1.0, f.y);                                          // The thin parts go first,
	float left = tint.a * (1.0 - gone) * smoothstep(gone * 0.9 - 0.1, gone * 0.9 + 0.15, c.a + 0.05);
	if (more.x > 0.0) { float foot = more.x * (more.w - 0.45); left *= mix(1.0, smoothstep(foot - 0.28, foot + 0.1, high + 0.35 * (c.a - 0.6)), smoothstep(0.0, 0.25, foot)); }      // and what hides the ship.
	vec3 smoke = tint.rgb * (sun * c.r + sky * c.g);
	COLOR = vec4((smoke + ramp(c.b * c.b)) * left, c.a * left);
}
