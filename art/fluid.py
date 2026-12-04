"""A small solver for hot gas and flying water on the graphics card, and a camera that films it from where the game looks.
x points right, y away from the viewer, z up. The sea is at z = 0. Lengths are in units of the blast, times in seconds."""
import numpy as np
from gpu import Tex, Buf, Shader
TILT, RISE = 0.809, 0.588
HEAD = "layout(local_size_x=8,local_size_y=8,local_size_z=4) in;\nuniform float dt, h; uniform vec3 o;\n#define I ivec3(gl_GlobalInvocationID)\n"
NOISE = """
float hash(vec3 p) { p = fract(p * vec3(.1031, .1030, .0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float noise(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + 1.), f.x), f.y), f.z); }
float fbm(vec3 p) { return .5 * noise(p) + .28 * noise(p * 2.1 + 7.) + .15 * noise(p * 4.3 + 3.) + .07 * noise(p * 8.7); }
"""
# s: temperature, fuel, soot, steam. v: velocity and, in w, how much the gas wants to expand.
EMIT = Shader(HEAD + NOISE + """
uniform sampler3D V, S; writeonly uniform image3D VO, SO; uniform int n; uniform float t; uniform vec4 e[160];
void main() {
	vec4 v = texelFetch(V, I, 0), s = texelFetch(S, I, 0); vec3 p = (vec3(I) + .5) * h + o; v.w = 0.;
	for (int i = 0; i < n; i++) {
		vec4 a = e[i * 5], b = e[i * 5 + 1], c = e[i * 5 + 2], d = e[i * 5 + 3], g = e[i * 5 + 4];   // place, size | speed, outwards | fuel, heat, soot, steam | from, to, expand, rough | seed, flat
		if (t < d.x || t > d.y) continue;
		vec3 q = p - a.xyz; q.z *= g.y; float r = length(q) / a.w;
		float w = smoothstep(1., .35, r + (fbm(q / a.w * 1.7 + g.x * 17.) - .5) * d.w);
		if (w <= 0.) continue;
		float lump = 1. + (fbm(q / a.w * 2.6 + g.x * 31.) - .5) * 2. * d.w;
		float k = 1. - exp(-dt * 60. * w);
		s.x = max(s.x, c.y * w); s.y = mix(s.y, max(s.y, c.x * lump), k); s.z = mix(s.z, max(s.z, c.z * lump), k); s.w = mix(s.w, max(s.w, c.w), k);
		v.xyz = mix(v.xyz, (b.xyz + normalize(q + 1e-6) * b.w) * lump, k * step(1e-4, length(b)));
		v.w += d.z * w * lump;
	}
	imageStore(VO, I, v); imageStore(SO, I, s);
}""")
FIRE = Shader(HEAD + """
uniform sampler3D V, S; writeonly uniform image3D VO, SO; uniform float burn, cool, rad, expand, lift, sink, sooty, gone, drag, gain; uniform vec3 wind;
void main() {
	vec4 v = texelFetch(V, I, 0), s = texelFetch(S, I, 0);
	float b = min(s.y, burn * dt * (.15 + s.y)) * smoothstep(.06, .2, s.x);
	s.y -= b; s.x = min(s.x + b * gain, 1.3); s.z += b * sooty; v.w += b / dt * expand;
	s.x = max(0., s.x - dt * (cool * s.x + rad * s.x * s.x * s.x * s.x)); s.z *= exp(-gone * dt); s.w *= exp(-gone * 1.5 * dt);
	v.z += dt * (lift * s.x - sink * (s.z + s.w)); v.xyz = mix(wind * smoothstep(0., .5, I.z * h), v.xyz, exp(-drag * dt));
	imageStore(VO, I, v); imageStore(SO, I, s);
}""")
CURL = Shader(HEAD + """
uniform sampler3D V; writeonly uniform image3D CO;
vec3 at(ivec3 q) { return texelFetch(V, clamp(q, ivec3(0), textureSize(V, 0) - 1), 0).xyz; }
void main() { ivec3 x = ivec3(1,0,0), y = ivec3(0,1,0), z = ivec3(0,0,1); vec3 dx = at(I + x) - at(I - x), dy = at(I + y) - at(I - y), dz = at(I + z) - at(I - z);
	vec3 c = vec3(dy.z - dz.y, dz.x - dx.z, dx.y - dy.x) / (2. * h); imageStore(CO, I, vec4(c, length(c))); }""")
SWIRL = Shader(HEAD + """
uniform sampler3D V, C, S; writeonly uniform image3D VO; uniform float eps, most;
float at(ivec3 q) { return texelFetch(C, clamp(q, ivec3(0), textureSize(V, 0) - 1), 0).w; }
void main() { ivec3 x = ivec3(1,0,0), y = ivec3(0,1,0), z = ivec3(0,0,1); vec4 v = texelFetch(V, I, 0), s = texelFetch(S, I, 0);
	vec3 g = vec3(at(I + x) - at(I - x), at(I + y) - at(I - y), at(I + z) - at(I - z)); float l = length(g);
	if (l > 1e-5) v.xyz += clamp(cross(g / l, texelFetch(C, I, 0).xyz) * eps * h * dt * smoothstep(0., .1, s.x + s.z + s.w), -most, most);
	imageStore(VO, I, v); }""")
DIV = Shader(HEAD + """
uniform sampler3D V; writeonly uniform image3D DO;
void main() { ivec3 m = textureSize(V, 0) - 1; vec3 a = vec3(0), b = vec3(0);
	for (int k = 0; k < 3; k++) { ivec3 d = ivec3(0); d[k] = 1; a[k] = texelFetch(V, min(I + d, m), 0)[k]; b[k] = texelFetch(V, max(I - d, ivec3(0)), 0)[k]; }
	if (I.z == 0) b.z = -texelFetch(V, I, 0).z;
	imageStore(DO, I, vec4(dot(a - b, vec3(.5 / h)) - texelFetch(V, I, 0).w)); }""")
HALF = Shader(HEAD + """uniform sampler3D D; writeonly uniform image3D DO;
void main() { imageStore(DO, I, vec4(textureLod(D, (vec3(I) + .5) / vec3(imageSize(DO)), 0.).x)); }""")
SOR = Shader(HEAD + """
uniform sampler3D D; layout(r32f) uniform image3D P; uniform int red; uniform float om;
void main() { ivec3 q = ivec3(I.x * 2, I.yz), m = imageSize(P); q.x += (q.y + q.z + red) & 1; if (q.x >= m.x) return;
	float c = imageLoad(P, q).x, s = imageLoad(P, q + ivec3(1,0,0)).x + imageLoad(P, q - ivec3(1,0,0)).x + imageLoad(P, q + ivec3(0,1,0)).x + imageLoad(P, q - ivec3(0,1,0)).x
		+ imageLoad(P, q + ivec3(0,0,1)).x + (q.z > 0 ? imageLoad(P, q - ivec3(0,0,1)).x : c);
	imageStore(P, q, vec4(mix(c, (s - h * h * texelFetch(D, q, 0).x) / 6., om))); }""")
UP = Shader(HEAD + """uniform sampler3D A; writeonly uniform image3D P; void main() { imageStore(P, I, vec4(textureLod(A, (vec3(I) + .5) / vec3(imageSize(P)), 0.).x)); }""")
PROJ = Shader(HEAD + """
uniform sampler3D V, P; writeonly uniform image3D VO;
float at(ivec3 q) { ivec3 m = textureSize(P, 0); if (q.z < 0) q.z = 0; return any(greaterThanEqual(q, m)) || any(lessThan(q, ivec3(0))) ? 0. : texelFetch(P, q, 0).x; }
void main() { ivec3 x = ivec3(1,0,0), y = ivec3(0,1,0), z = ivec3(0,0,1); vec4 v = texelFetch(V, I, 0);
	v.xyz -= vec3(at(I + x) - at(I - x), at(I + y) - at(I - y), at(I + z) - at(I - z)) * .5 / h; if (I.z == 0) v.z = max(0., v.z); imageStore(VO, I, v); }""")
# MacCormack: there, back again, and half of the error taken off. Clamped, so that nothing overshoots.
ADV = Shader(HEAD + """
uniform sampler3D V, F; writeonly uniform image3D FO; uniform float way;
void main() { vec3 m = vec3(textureSize(V, 0)), q = vec3(I) + .5; vec3 v = texelFetch(V, I, 0).xyz * way * dt / h;
	vec3 k = q - .5 * v; v = textureLod(V, k / m, 0.).xyz * way * dt / h; imageStore(FO, I, textureLod(F, (q - v) / m, 0.)); }""")
FIX = Shader(HEAD + """
uniform sampler3D V, F, A, B; writeonly uniform image3D FO; uniform float sharp; uniform int field;
void main() { ivec3 m = textureSize(V, 0); vec3 q = vec3(I) + .5; vec3 v = texelFetch(V, I, 0).xyz * dt / h; v = textureLod(V, (q - .5 * v) / vec3(m), 0.).xyz * dt / h;
	vec4 r = texelFetch(A, I, 0) + .5 * sharp * (texelFetch(F, I, 0) - texelFetch(B, I, 0)), lo = vec4(1e9), hi = vec4(-1e9); ivec3 c = ivec3(floor(q - v - .5));
	for (int i = 0; i < 8; i++) { vec4 w = texelFetch(F, clamp(c + ivec3(i & 1, i >> 1 & 1, i >> 2), ivec3(0), m - 1), 0); lo = min(lo, w); hi = max(hi, w); }
	r = clamp(r, lo, hi); vec3 e = min(q, vec3(m) - q); float edge = smoothstep(0., 6., min(e.x, min(e.y, I.z > m.z / 2 ? e.z : 99.)));
	if (field == 1) r = max(r, 0.) * edge; imageStore(FO, I, r); }""")
# Every bit of gas remembers where it was a moment ago. Noise looked up there is torn and rolled along with it, finer than the cells are.
MARK = Shader(HEAD + """writeonly uniform image3D FO; void main() { imageStore(FO, I, vec4((vec3(I) + .5) * h + o, 1.)); }""")
CARRY = Shader(HEAD + """uniform sampler3D V, F; writeonly uniform image3D FO;
void main() { vec3 m = vec3(imageSize(FO)), u = (vec3(I) + .5) / m, s = dt / (h * m); vec3 v = textureLod(V, u - .5 * s * textureLod(V, u, 0.).xyz, 0.).xyz; imageStore(FO, I, textureLod(F, u - s * v, 0.)); }""")
# How much of the sun and of the sky gets to a place, and how much the fire lights it.
LIGHT = Shader(HEAD + """
uniform sampler3D S, G; writeonly uniform image3D LO; uniform vec3 sun, k; uniform vec3 size;
float dens(vec3 p) { vec3 u = (p - o) / size; if (any(lessThan(u, vec3(0))) || any(greaterThan(u, vec3(1)))) return 0.; vec4 s = textureLod(S, u, 0.); return s.z * k.x + s.w * k.y; }
float way(vec3 p, vec3 d, float l, int n) { float a = 0.; for (int i = 0; i < n; i++) { float x = (float(i) + .5) / n; a += dens(p + d * l * x * x) * 2. * x * l / n; } return a; }
void main() { vec3 p = (vec3(I) + .5) / vec3(imageSize(LO)) * size + o; float l = max(size.x, size.z) * .8, a = way(p, sun, l, 28), b = 0.;
	for (int i = 0; i < 6; i++) { float f = i * 1.0472; b += exp(-.55 * way(p, normalize(vec3(cos(f), sin(f), .75)), l * .6, 10)); }
	b = (b + 2. * exp(-.55 * way(p, vec3(0,0,1), l * .6, 12))) / 8.;
	imageStore(LO, I, vec4(.62 * exp(-a) + .38 * exp(-.22 * a), b, textureLod(G, (p - o) / size, 0.).x, 1.)); }""")
# The light of the fire spreads through the smoke.
GLOW = Shader(HEAD + """
uniform sampler3D S, G; writeonly uniform image3D GO; uniform int first;
void main() { vec3 m = vec3(imageSize(GO)), q = (vec3(I) + .5) / m, d = 1. / m; float t = textureLod(S, q, 0.).x; float e = t * t * t * t;
	if (first == 1) { imageStore(GO, I, vec4(e)); return; } float a = 0.;
	for (int i = 0; i < 3; i++) { vec3 w = vec3(0); w[i] = d[i] * 1.5; a += textureLod(G, q + w, 0.).x + textureLod(G, q - w, 0.).x; } imageStore(GO, I, vec4(max(e, a / 6. * .97))); }""")
# One picture: sun, sky, heat, cover, and where everything is moving.
FILM = Shader("layout(local_size_x=8,local_size_y=8) in;\n" + NOISE + """
uniform sampler3D S, V, L, Q0, Q1; writeonly uniform image2D A, M; uniform vec3 o, size, k, hot, sun; uniform vec4 win[1]; uniform int ss, torn; uniform float bright, fine, t, grain, veil; uniform vec2 turn, share;
const mat3 R = mat3(.36, .48, -.8, -.8, .6, 0., .48, .64, .6);      // Turned for every size, or the grid of the noise shows.
float folds(vec3 p) { float a = 0., w = .5; for (int i = 0; i < 4; i++) { a += w * (1. - abs(2. * noise(p) - 1.)); p = R * p * 2.13 + 11.; w *= .52; } return a; }      // About 0.2 to 0.9, sharp creases.
vec2 torn_at(vec3 u, vec3 by) { vec2 a = vec2(0); for (int i = 0; i < 2; i++) { vec3 q = ((i == 0 ? textureLod(Q0, u, 0.).xyz : textureLod(Q1, u, 0.).xyz) + by) * grain; q = R * (q + .35 * sin(q.yzx * 1.3 + 2.)) + turn[i] * 17.3; a += share[i] * vec2(folds(q), fbm(q * .55 + 31.)); } return a; }
void main() { vec2 px = vec2(gl_GlobalInvocationID.xy), res = vec2(imageSize(A)); vec4 sum = vec4(0); vec3 mv = vec3(0);
	vec3 up = vec3(0, .809, .588), see = vec3(0, .588, -.809); float dens = 0.;
	for (int j = 0; j < ss * ss; j++) { vec2 uv = (px + (vec2(j % ss, j / ss) + .5) / ss) / res, w = win[0].xy + vec2(uv.x, 1. - uv.y) * win[0].zw;
		vec3 p = vec3(w.x, 0, 0) + up * w.y; float a = (size.z + o.z - p.z) / see.z;                       // Start at the top of the box.
		p += see * a; float far = (size.z + .0) / .809, st = size.z / 170.; vec4 c = vec4(0); float tr = 1.; p += see * st * hash(vec3(px, j));
		for (float x = 0.; x < far && tr > .004; x += st, p += see * st) { vec3 u = (p - o) / size; if (any(lessThan(u, vec3(0))) || any(greaterThan(u, vec3(1)))) continue;
			vec4 s = textureLod(S, u, 0.); if (s.x + s.z + s.w < .002) continue;
			if (fine > 0.) { float n = fbm(p * 11. - vec3(0, 0, t * .8)); s.x *= 1. + fine * .9 * (n - .55); s.zw = max(s.zw * (1. + fine * (n - .5) * 2.) - fine * .03 * n, 0.); }
			vec3 l = textureLod(L, u, 0.).xyz, v = textureLod(V, u, 0.).xyz; float lit = 1., heat = 1.;
			if (torn == 1) {      // Soot lies in folds, and it is cooler there.
				vec2 n = torn_at(u, vec3(0)), m = torn_at(u, sun * .35 / grain); float c = smoothstep(.42, .75, n.x), b = smoothstep(.28, .62, n.y); heat = mix(1., .06 + 1.5 * c * (.2 + b), veil);
				s.x *= mix(1., .62 + .42 * c * (.45 + .75 * b), veil); s.z *= mix(1., .12 + 2.6 * (1. - c) * (1.25 - b), veil); lit = clamp(1. + 2.2 * (n.x - m.x) + .8 * (n.y - m.y), .35, 1.7); }
			float f = smoothstep(hot.x, hot.y, s.x), sg = s.z * k.x + s.w * k.y + f * k.z, q = exp(-sg * st), al = 1. - q;
			float e = heat * f * f * (.05 + 1.35 * s.x * s.x * s.x * s.x) * hot.z * f * k.z / max(sg, 1e-4) + l.z * bright * (s.z * k.x) / max(sg, 1e-4); l.xy *= vec2(lit, mix(1., lit, .5));
			c += tr * al * vec4(l.x * mix(1., .3, f), l.y * mix(1., .3, f), e, 1.); mv += tr * al * vec3(v.x, dot(v, up), 1.); tr *= q; }
		sum += c; }
	sum /= ss * ss; imageStore(A, ivec2(px), sum); imageStore(M, ivec2(px), vec4(mv.xy / max(mv.z, 1e-4), mv.z / (ss * ss), 1.)); }""")


class Gas:
    """size: the box in units, res: cells for one unit. The origin is in the middle of the floor unless mid says otherwise."""
    def __init__(g, size, res, mid=(0, 0)):
        g.n = [int(round(a * res / 16)) * 16 for a in size]; g.h = 1.0 / res; g.size = [a / res for a in g.n]; g.o = (mid[0] - g.size[0] / 2, mid[1] - g.size[1] / 2, 0.0)
        T = lambda f, k=1: Tex(f, *[a // k for a in g.n])
        g.v, g.v2, g.a, g.b = T("rgba16f"), T("rgba16f"), T("rgba16f"), T("rgba16f"); g.s, g.s2 = T("rgba16f"), T("rgba16f")
        g.d = [T("r32f", 1 << k) for k in range(4)]; g.p = [T("r32f", 1 << k) for k in range(4)]
        g.l, g.g, g.g2 = T("rgba16f", 2), T("r16f", 4), T("r16f", 4); g.t = 0.0; g.q = [T("rgba16f", 2), T("rgba16f", 2)]; g.q2 = T("rgba16f", 2); g.born = [-9.0, -9.0]; g.turn = [0, 0]; g.share = [0.5, 0.5]

    def step(g, dt, emit, **c):
        n, h, kw = g.n, g.h, {"dt": dt, "h": g.h}
        e = np.array([x for x in emit if x[12] <= g.t <= x[13]], np.float32).reshape(-1, 20)
        EMIT(n, V=g.v, S=g.s, VO=(g.v2, "w"), SO=(g.s2, "w"), n=len(e), t=g.t, o=g.o, **({"e": e} if len(e) else {}), **kw); g.v, g.v2, g.s, g.s2 = g.v2, g.v, g.s2, g.s
        FIRE(n, V=g.v, S=g.s, VO=(g.v2, "w"), SO=(g.s2, "w"), **{k: c[k] for k in ("burn", "cool", "rad", "expand", "lift", "sink", "sooty", "gone", "drag", "gain", "wind")}, **kw); g.v, g.v2, g.s, g.s2 = g.v2, g.v, g.s2, g.s
        if c["swirl"]:
            CURL(n, V=g.v, CO=(g.a, "w"), **kw); SWIRL(n, V=g.v, C=g.a, S=g.s, VO=(g.v2, "w"), eps=c["swirl"], most=h / dt, **kw); g.v, g.v2 = g.v2, g.v
        DIV(n, V=g.v, DO=(g.d[0], "w"), **kw)
        for k in range(1, 4): HALF([a >> k for a in n], D=g.d[k - 1], DO=(g.d[k], "w"), **kw)
        g.p[3].clear()
        for k, it in ((3, 50), (2, 16), (1, 10), (0, 8)):
            m = [a >> k for a in n]
            if k < 3: UP(m, A=g.p[k + 1], P=(g.p[k], "w"))
            for i in range(it * 2): SOR((m[0] // 2 + 1, m[1], m[2]), D=g.d[k], P=(g.p[k], "rw"), red=i & 1, om=1.7 if k == 3 else 1.45, h=h * (1 << k))
        PROJ(n, V=g.v, P=g.p[0], VO=(g.v2, "w"), **kw); g.v, g.v2 = g.v2, g.v
        for f in (0, 1):
            src = g.s if f else g.v
            ADV(n, V=g.v, F=src, FO=(g.a, "w"), way=1.0, **kw); ADV(n, V=g.v, F=g.a, FO=(g.b, "w"), way=-1.0, **kw)
            FIX(n, V=g.v, F=src, A=g.a, B=g.b, FO=(g.s2 if f else g.v2, "w"), sharp=0.95, field=f, **kw)
        half = [a // 2 for a in n]; last = 0.03 + 0.4 * min(g.t, 0.6)      # So long a pattern holds before it is stretched too far. The other one takes over meanwhile.
        for i in (0, 1):
            if g.t - g.born[i] >= last and (g.t - g.born[1 - i] >= last * 0.5 or g.born[i] < 0): MARK(half, FO=(g.q[i], "w"), h=h * 2, o=g.o); g.born[i] = g.t - (last * 0.5 if g.t == 0 and i else 0); g.turn[i] += 1 + i
            CARRY(half, V=g.v, F=g.q[i], FO=(g.q2, "w"), dt=dt, h=h * 2); g.q[i], g.q2 = g.q2, g.q[i]
        a = [max(1e-3, 1 - abs(2 * (g.t - b) / last - 1)) for b in g.born]; g.share = [x / sum(a) for x in a]
        g.v, g.v2, g.s, g.s2 = g.v2, g.v, g.s2, g.s; g.t += dt

    def film(g, w, h, win, k=(9.0, 6.0, 2.5), hot=(0.12, 0.6, 1.0), bright=0.8, fine=0.0, ss=3, spread=9, soft=1.0, sun=(-0.52, 0.42, 0.74), grain=0.0, veil=1.0):
        """win: x, y of the lower left corner on the screen, then width and height, all in units."""
        q = [a // 4 for a in g.n]; GLOW(q, S=g.s, G=g.g, GO=(g.g2, "w"), first=1); g.g, g.g2 = g.g2, g.g
        for i in range(spread): GLOW(q, S=g.s, G=g.g, GO=(g.g2, "w"), first=0); g.g, g.g2 = g.g2, g.g
        LIGHT([a // 2 for a in g.n], S=g.s, G=g.g, LO=(g.l, "w"), sun=sun, k=[a * soft for a in k], size=g.size, o=g.o)
        a, m = Tex("rgba16f", w, h), Tex("rgba16f", w, h)
        FILM((w, h), S=g.s, V=g.v, L=g.l, A=(a, "w"), M=(m, "w"), o=g.o, size=g.size, k=k, hot=hot, win=np.array(win), ss=ss, bright=bright, fine=fine, t=g.t, sun=sun, grain=grain, veil=veil, torn=int(grain > 0), **(dict(Q0=g.q[0], Q1=g.q[1], turn=g.turn, share=g.share) if grain else {}))
        return a.read(), m.read()[..., :3]


def src(at, r, vel=(0, 0, 0), out=0.0, fuel=0.0, heat=0.0, soot=0.0, steam=0.0, t=(0.0, 0.05), expand=0.0, rough=0.9, seed=0.0, flat=1.0):
    return [*at, r, *vel, out, fuel, heat, soot, steam, *t, expand, rough, seed, flat, 0, 0]


# Water flies on its own. A clump is a place and a time, a speed and how much the air holds it back, then: how far its drops part, seconds it lasts, weight, drops blown along.
DROPS = Shader("""layout(local_size_x=256) in;
layout(std430, binding=0) readonly buffer Clumps { vec4 c[]; }; layout(r32i) uniform iimage3D N, X, Y, Z; uniform vec3 o; uniform float h, t, grav, wind; uniform int each;
uint seed; float rnd() { seed = seed * 747796405u + 2891336453u; uint w = ((seed >> ((seed >> 28u) + 4u)) ^ seed) * 277803737u; return float((w >> 22u) ^ w) / 4294967295.; }
void main() { uint i = gl_GlobalInvocationID.x, k = i / uint(each); if (k * 3u >= uint(c.length())) return; vec4 a = c[k * 3u], b = c[k * 3u + 1u], d = c[k * 3u + 2u]; seed = i * 1973u + 9277u; rnd(); float age = t - a.w; if (age < 0. || age > d.y) return;
	vec3 r = vec3(rnd(), rnd(), rnd()) * 2. - 1.; float l = length(r); r *= l > 1. ? 1. / (l * l) : 1.; vec3 v = b.xyz * (1. + .16 * (rnd() - .5)) + r * d.x; float q = b.w * exp((rnd() - .5) * 1.2), e = (1. - exp(-q * age)) / q, g = grav / q;
	vec3 p = a.xyz + r * .012; p.xy += v.xy * e + vec2(wind, wind * .5) * (age - e); p.z += (v.z + g) * e - g * age; if (p.z < 0.) return;
	ivec3 u = ivec3((p - o) / h); if (any(lessThan(u, ivec3(0))) || any(greaterThanEqual(u, imageSize(N)))) return;
	float w = d.z * smoothstep(1., .5, age / d.y) * 256.; vec3 s = vec3(v.xy * exp(-q * age), (v.z + g) * exp(-q * age) - g);
	imageAtomicAdd(N, u, int(w)); imageAtomicAdd(X, u, int(w * s.x)); imageAtomicAdd(Y, u, int(w * s.y)); imageAtomicAdd(Z, u, int(w * s.z)); }""")
SETTLE = Shader(HEAD + """
uniform isampler3D N, X, Y, Z; writeonly uniform image3D SO, VO; uniform float unit;
void main() { vec4 a = vec4(0); float g = 0.; for (int i = 0; i < 27; i++) { ivec3 d = ivec3(i % 3, i / 3 % 3, i / 9) - 1, q = I + d; if (any(lessThan(q, ivec3(0))) || any(greaterThanEqual(q, textureSize(N, 0)))) continue;
		float w = 1. / float(1 << (abs(d.x) + abs(d.y) + abs(d.z))); a += w * vec4(texelFetch(X, q, 0).x, texelFetch(Y, q, 0).x, texelFetch(Z, q, 0).x, texelFetch(N, q, 0).x); }
	imageStore(SO, I, vec4(0, 0, 0, a.w / 8. / 256. * unit)); imageStore(VO, I, vec4(a.w > 0. ? a.xyz / a.w : vec3(0), 0)); }""")


class Water(Gas):
    def __init__(g, size, res, mid, clumps, each, grav, mass, wind=0.0):
        super().__init__(size, res, mid); g.c = Buf(clumps.astype(np.float32)); g.m = len(clumps) * each; g.each, g.grav, g.wind, g.mass = each, grav, wind, mass; g.i = [Tex("r32i", *g.n) for _ in range(4)]

    def at(g, t):
        for x in g.i: x.clear()
        g.t = t; N, X, Y, Z = g.i
        DROPS((g.m,), Clumps=g.c, N=(N, "rw"), X=(X, "rw"), Y=(Y, "rw"), Z=(Z, "rw"), o=g.o, h=g.h, t=t, grav=g.grav, wind=g.wind, each=g.each)
        SETTLE(g.n, N=N, X=X, Y=Y, Z=Z, SO=(g.s, "w"), VO=(g.v, "w"), unit=g.mass / (g.m * g.h ** 3), h=g.h)


def clump(at, t, vel, drag, part, life, weight): return [*at, t, *vel, drag, part, life, weight, 0]
