"""Building blocks for the unit models, and the renderer that turns them into sprite sheets.
Everything points along +x, +y is port (left), z is up, sizes are in metres. The waterline is z = 0."""
import bpy, bmesh, math, json, sys
import numpy as np
from mathutils import Matrix, Vector
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/units"; ICONS = ROOT / "assets/icons"; TMP = ROOT / "build/art"; TMP.mkdir(parents=True, exist_ok=True)
TILT = 36.0      # Degrees the camera leans away from straight down.
DIRS = 32

# ---------------------------------------------------------------- paint
_mats = {}
def mat(name, rgb, rough=0.6, metal=0.0, dirt=0.12, glow=0.0):
    if name in _mats: return _mats[name]
    m = bpy.data.materials.new(name); m.use_nodes = True; n = m.node_tree.nodes; l = m.node_tree.links; b = n["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if glow: b.inputs["Emission Color"].default_value = (*rgb, 1); b.inputs["Emission Strength"].default_value = glow
    if dirt:   # Uneven, weathered paint.
        tc = n.new("ShaderNodeTexCoord"); no = n.new("ShaderNodeTexNoise"); no.inputs["Scale"].default_value = 0.22; no.inputs["Detail"].default_value = 6
        mp = n.new("ShaderNodeMapRange"); mp.inputs["From Min"].default_value = 0.3; mp.inputs["From Max"].default_value = 0.7; mp.inputs["To Min"].default_value = 1 - dirt * 1.6; mp.inputs["To Max"].default_value = 1 + dirt
        mx = n.new("ShaderNodeMix"); mx.data_type = "RGBA"; mx.blend_type = "MULTIPLY"; mx.inputs["Factor"].default_value = 1; mx.inputs[6].default_value = (*rgb, 1)
        l.new(tc.outputs["Object"], no.inputs["Vector"]); l.new(no.outputs["Fac"], mp.inputs["Value"]); l.new(mp.outputs["Result"], mx.inputs[7]); l.new(mx.outputs[2], b.inputs["Base Color"])
    else: b.inputs["Base Color"].default_value = (*rgb, 1)
    _mats[name] = m; return m

TEAM = lambda: mat("team", (0.85, 0.0, 0.85), 0.5, dirt=0)      # Magenta: the game swaps it for the team colour.
BLACK = lambda: mat("black", (0.018, 0.02, 0.024), 0.5, dirt=0)
DARK = lambda: mat("dark", (0.06, 0.068, 0.078), 0.55)
WHITE = lambda: mat("white", (0.8, 0.82, 0.8), 0.5, dirt=0.03)
RED = lambda: mat("red", (0.75, 0.03, 0.025), 0.5, dirt=0)
CREAM = lambda: mat("cream", (0.86, 0.87, 0.82), 0.42, dirt=0.05)
YELLOW = lambda: mat("yellow", (0.85, 0.55, 0.06), 0.5, dirt=0.03)
GLASS = lambda: mat("glass", (0.02, 0.06, 0.09), 0.08, 0.3, dirt=0)
GOLDGLASS = lambda: mat("goldglass", (0.16, 0.12, 0.03), 0.06, 0.6, dirt=0)
STEEL = lambda: mat("steel", (0.28, 0.29, 0.3), 0.35, 0.8)
BURNT = lambda: mat("burnt", (0.13, 0.11, 0.10), 0.35, 0.8)

def paint(name, rgb, patches=(), cell=0.2, rough=0.5, soot=None, lines=(1.9, 1.45), blobs=()):
    """Aircraft paint: hard-edged camouflage patches [(colour, how much of the skin)], panel lines, stains, soot behind soot=(x from, x to)."""
    if name in _mats: return _mats[name]
    m = bpy.data.materials.new(name); m.use_nodes = True; n = m.node_tree.nodes; l = m.node_tree.links; b = n["Principled BSDF"]; b.inputs["Roughness"].default_value = rough
    pos = n.new("ShaderNodeTexCoord").outputs["Object"]
    def math_(op, a, c=None, d=None):
        x = n.new("ShaderNodeMath"); x.operation = op
        for i, v in enumerate((a, c, d)):
            if v is None: continue
            if isinstance(v, (int, float)): x.inputs[i].default_value = v
            else: l.new(v, x.inputs[i])
        return x.outputs[0]
    def mix(f, a, c, how="MIX"):
        x = n.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = how
        for i, v in ((0, f), (6, a), (7, c)):
            if isinstance(v, tuple): x.inputs[i].default_value = (*v, 1)
            elif isinstance(v, (int, float)): x.inputs[i].default_value = v
            else: l.new(v, x.inputs[i])
        return x.outputs[2]
    def noise(scale, detail):
        x = n.new("ShaderNodeTexNoise"); x.inputs["Scale"].default_value = scale; x.inputs["Detail"].default_value = detail; l.new(pos, x.inputs["Vector"]); return x
    c = rgb
    if patches:
        sep0 = n.new("ShaderNodeSeparateXYZ"); l.new(pos, sep0.inputs[0]); flat = n.new("ShaderNodeCombineXYZ")
        wob = noise(0.5, 1); w = math_("MULTIPLY", math_("SUBTRACT", wob.outputs["Fac"], 0.5), 2.4)
        l.new(math_("ADD", sep0.outputs[0], w), flat.inputs[0]); l.new(math_("SUBTRACT", sep0.outputs[1], w), flat.inputs[1]); l.new(math_("MULTIPLY", sep0.outputs[2], 0.6), flat.inputs[2])
        v = n.new("ShaderNodeTexVoronoi"); v.inputs["Scale"].default_value = cell; l.new(flat.outputs[0], v.inputs["Vector"]); sc = n.new("ShaderNodeSeparateColor"); l.new(v.outputs["Color"], sc.inputs[0]); at = 1.0
        for col, share in patches:
            at -= share; c = mix(math_("MULTIPLY", math_("GREATER_THAN", sc.outputs[0], at), math_("LESS_THAN", sc.outputs[0], at + share)), c, col)
    if blobs:      # Patches placed by hand: (x, y, half length, half width, colour), with wavy edges.
        s0 = n.new("ShaderNodeSeparateXYZ"); l.new(pos, s0.inputs[0]); w = math_("MULTIPLY", math_("SUBTRACT", noise(0.55, 1).outputs["Fac"], 0.5), 3.4)
        for x, y, rx, ry, col in blobs:
            dx = math_("DIVIDE", math_("ADD", math_("SUBTRACT", s0.outputs[0], x), w), rx); dy = math_("DIVIDE", math_("SUBTRACT", math_("SUBTRACT", s0.outputs[1], y), w), ry)
            c = mix(math_("LESS_THAN", math_("ADD", math_("MULTIPLY", dx, dx), math_("MULTIPLY", dy, dy)), 1.0), c, col)
    stain = n.new("ShaderNodeMapRange"); l.new(noise(0.3, 6).outputs["Fac"], stain.inputs["Value"])
    for k, v in (("From Min", .3), ("From Max", .7), ("To Min", .82), ("To Max", 1.1)): stain.inputs[k].default_value = v
    c = mix(1.0, c, stain.outputs[0], "MULTIPLY"); sep = n.new("ShaderNodeSeparateXYZ"); l.new(pos, sep.inputs[0])
    if lines:
        hit = None
        for axis, gap in zip((0, 1), lines):
            u = math_("FRACT", math_("DIVIDE", math_("ADD", sep.outputs[axis], 100 * gap + 0.4), gap)); h = math_("LESS_THAN", u, 0.085 / gap); hit = h if hit is None else math_("MAXIMUM", hit, h)
        c = mix(math_("MULTIPLY", hit, 0.42), c, (0.03, 0.04, 0.05))
    if soot:
        f = n.new("ShaderNodeMapRange"); l.new(sep.outputs[0], f.inputs["Value"]); f.inputs["From Min"].default_value = soot[0]; f.inputs["From Max"].default_value = soot[1]
        c = mix(math_("MULTIPLY", math_("MULTIPLY", f.outputs[0], noise(0.9, 4).outputs["Fac"]), 0.95), c, (0.06, 0.06, 0.06))
    l.new(c, b.inputs["Base Color"]); _mats[name] = m; return m

# ---------------------------------------------------------------- shapes
class Model:
    def __init__(self, name): self.name = name; self.parts = []
    def _add(self, bm, m, smooth=False, bevel=0.0):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel: bmesh.ops.bevel(bm, geom=[e for e in bm.edges if e.calc_length() > bevel * 2.2], offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free(); me.materials.append(m)
        if smooth:
            for p in me.polygons: p.use_smooth = True
        o = bpy.data.objects.new("p", me); bpy.context.collection.objects.link(o); self.parts.append(o); return o
    def rings(self, rings, m, smooth=False, cap=True, bevel=0.0):
        """Joins rings of points (same number each) into a skin."""
        bm = bmesh.new(); vs = [[bm.verts.new(p) for p in r] for r in rings]; n = len(rings[0])
        for a, b in zip(vs, vs[1:]):
            for i in range(n):
                q = [a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]]
                try: bm.faces.new(q)
                except ValueError: pass
        if cap:
            for r in (vs[0], vs[-1]):
                try: bm.faces.new(r)
                except ValueError: pass
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        return self._add(bm, m, smooth, bevel)
    def plate(self, pts, z0, z1, m, bevel=0.0, top=1.0, both=False):
        """An outline given height. top shrinks the upper edge towards the middle."""
        cx = sum(p[0] for p in pts) / len(pts); cy = sum(p[1] for p in pts) / len(pts)
        self.rings([[(x, y, z0) for x, y in pts], [(cx + (x - cx) * top, cy + (y - cy) * top, z1) for x, y in pts]], m, bevel=bevel)
        if both: self.plate([(x, -y) for x, y in pts], z0, z1, m, bevel, top)
    def box(self, c, s, m, bevel=0.0, top=(1, 1), shift=0.0, rot=0.0, both=False):
        """c is the middle of the bottom. top shrinks the roof in x and y, shift moves it along x."""
        x, y, z = c; l, w, h = s; co, si = math.cos(math.radians(rot)), math.sin(math.radians(rot))
        def ring(kx, ky, zz, dx): return [(x + (a * kx + dx) * co - b * ky * si, y + (a * kx + dx) * si + b * ky * co, zz) for a, b in ((-l / 2, -w / 2), (l / 2, -w / 2), (l / 2, w / 2), (-l / 2, w / 2))]
        self.rings([ring(1, 1, z, 0), ring(*top, z + h, shift)], m, bevel=bevel)
        if both: self.box((x, -y, z), s, m, bevel, top, shift, -rot)
    def tube(self, a, b, r0, m, r1=None, n=14, both=False, smooth=True):
        a, b = Vector(a), Vector(b); r1 = r0 if r1 is None else r1; d = (b - a).normalized(); u = d.orthogonal().normalized(); v = d.cross(u)
        self.rings([[tuple(p + (u * math.cos(t) + v * math.sin(t)) * max(r, 0.001)) for t in (i * math.tau / n for i in range(n))] for p, r in ((a, r0), (b, r1))], m, smooth)
        if both: self.tube((a.x, -a.y, a.z), (b.x, -b.y, b.z), r0, m, r1, n)
    def ball(self, c, r, m, both=False):
        bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=1)
        r = (r, r, r) if not hasattr(r, "__len__") else r; bmesh.ops.transform(bm, matrix=Matrix.Translation(c) @ Matrix.Diagonal((*r, 1)), verts=bm.verts); self._add(bm, m, True)
        if both: self.ball((c[0], -c[1], c[2]), r, m)
    def body(self, secs, m, n=20, power=2.0, y=0.0, both=False, cap=True):
        """A fuselage: sections (x, half width, half height, height of its middle[, sideways])."""
        rings = []
        for s in secs:
            x, w, h, zc = s[:4]; yc = y + (s[4] if len(s) > 4 else 0); r = []
            for i in range(n):
                t = i * math.tau / n; c, q = math.cos(t), math.sin(t)
                r.append((x, yc + math.copysign(abs(c) ** (2 / power), c) * max(w, 0.004), zc + math.copysign(abs(q) ** (2 / power), q) * max(h, 0.004)))
            rings.append(r)
        self.rings(rings, m, True, cap)
        if both: self.body([(*s[:4], -(s[4] if len(s) > 4 else 0)) for s in secs], m, n, power, -y, False, cap)
    def wing(self, root, tip, m, thick=0.3, z=(0, 0), both=True):
        """root and tip are (front x, rear x, y)."""
        def sec(s, zz, t): f, r, y = s; return [(f, y, zz), (f + (r - f) * 0.35, y, zz + t / 2), (r, y, zz + 0.02), (f + (r - f) * 0.35, y, zz - t / 2)]
        self.rings([sec(root, z[0], thick), sec(tip, z[1], thick * 0.35)], m)
        if both: self.wing((root[0], root[1], -root[2]), (tip[0], tip[1], -tip[2]), m, thick, z, False)
    def fin(self, root, tip, m, y=0.0, lean=0.0, thick=0.25, both=False):
        """Standing: root and tip are (front x, rear x, z); lean pushes the tip outwards."""
        def sec(s, yy, t): f, r, z = s; return [(f, yy, z), (f + (r - f) * 0.35, yy + t / 2, z), (r, yy, z), (f + (r - f) * 0.35, yy - t / 2, z)]
        self.rings([sec(root, y, thick), sec(tip, y + lean, thick * 0.4)], m)
        if both: self.fin(root, tip, m, -y, -lean, thick)
    def hull(self, half, m, deck, height, flare=0.8, red=None, sheer=0.0, bevel=0.0):
        """Ship's hull from half an outline [(x, half width)], bow first. flare is the width at the waterline."""
        fine = []
        for (xa, wa), (xb, wb) in zip(half, half[1:]):
            k = max(1, int(abs(xa - xb) / abs(half[0][0] - half[-1][0]) * 30)); fine += [(xa + (xb - xa) * i / k, wa + (wb - wa) * i / k) for i in range(k)]
        half = fine + [half[-1]]; x0 = half[0][0]; x1 = half[-1][0]; pts = [(x, w) for x, w in half] + [(x, -w) for x, w in reversed(half) if w > 0.01]
        def up(x): return height + sheer * max(0.0, (x - (x0 + x1) / 2) / (x0 - x1) * 2) ** 2
        def low(x, w, k): t = max(0.0, (x - x1) / (x0 - x1)); return (x1 + (x - x1) * (1 - 0.06 * k * t ** 3), w * (1 - (1 - flare) * k * (0.5 + 0.9 * t)))
        wl = [(*low(x, w, 1), 0.0) for x, w in pts]; mid = [(*low(x, w, 0.82), height * 0.16) for x, w in pts]; top = [(x, w, up(x)) for x, w in pts]
        if red: self.rings([wl, mid], red, cap=False); self.rings([mid, top], m, cap=False)
        else: self.rings([wl, top], m, cap=False)
        self.rings([[(x, w, up(x)), (x, -w, up(x)), (x, -w, up(x) - 0.4), (x, w, up(x) - 0.4)] for x, w in half], m)
        self.rings([[(x * 0.994, w * 0.93, up(x) + 0.14), (x * 0.994, -w * 0.93, up(x) + 0.14), (x * 0.994, -w * 0.93, up(x) - 0.2), (x * 0.994, w * 0.93, up(x) - 0.2)] for x, w in half], deck)
    def tubes(self, c, nx, ny, sx, sy, m=None, lid=0.72, h=0.5):
        """A field of vertical launch cells."""
        self.box((c[0], c[1], c[2]), (nx * sx + sx * 0.4, ny * sy + sy * 0.4, h * 0.5), DARK())
        for i in range(nx):
            for j in range(ny): self.box((c[0] + (i - (nx - 1) / 2) * sx, c[1] + (j - (ny - 1) / 2) * sy, c[2] + h * 0.4), (sx * lid, sy * lid, h * 0.5), m or mat("lid", (0.5, 0.52, 0.53), 0.5, dirt=0.05))
    def ring(self, c, r, w, m, n=28):
        x, y, z = c; o = [(x + r * math.cos(i * math.tau / n), y + r * math.sin(i * math.tau / n)) for i in range(n)]; q = [(x + (r - w) * math.cos(i * math.tau / n), y + (r - w) * math.sin(i * math.tau / n)) for i in range(n)]
        for i in range(n): j = (i + 1) % n; self.rings([[(*o[i], z), (*o[j], z), (*q[j], z), (*q[i], z)], [(*o[i], z + 0.1), (*o[j], z + 0.1), (*q[j], z + 0.1), (*q[i], z + 0.1)]], m)
    def line(self, a, b, w, z, m):
        a, b = Vector((*a, z)), Vector((*b, z)); d = (b - a).normalized(); s = Vector((-d.y, d.x, 0)) * w / 2; u = Vector((0, 0, 0.08)); r = [a + s, b + s, b - s, a - s]
        self.rings([[tuple(p) for p in r], [tuple(p + u) for p in r]], m)
    def star(self, c, r, m, z, n=5, inner=0.4, turn=0.0):
        pts = [(c[0] + math.cos(turn + i * math.pi / n) * r * (1 if i % 2 == 0 else inner), c[1] + math.sin(turn + i * math.pi / n) * r * (1 if i % 2 == 0 else inner)) for i in range(2 * n)]; bm = bmesh.new()
        mid = bm.verts.new((*c, z)); vs = [bm.verts.new((*p, z)) for p in pts]
        for i in range(2 * n): bm.faces.new((mid, vs[i], vs[(i + 1) % (2 * n)]))
        self._add(bm, m)
    def redstar(self, x, y, r, z):
        for s in (1, -1): self.star((x, y * s), r * 1.3, WHITE(), z); self.star((x, y * s), r, RED(), z + .03)
    def usstar(self, x, y, r, z):
        """Star in a disc with bars, in low contrast as on modern Navy jets; only on the left wing."""
        g = mat("insignia", (.12, .15, .19), dirt=0); k = [(x + r * math.cos(i * math.tau / 20), y + r * math.sin(i * math.tau / 20)) for i in range(20)]
        self.box((x, y, z), (r * .55, r * 3.9, .02), g); self.plate(k, z, z + .04, g); self.star((x, y), r * .95, WHITE(), z + .07)
    def mast(self, c, h, r, m, arms=((0.6, 3.0),)):
        x, y, z = c; self.tube((x, y, z), (x, y, z + h), r, m, r * 0.45, 8)
        for t, w in arms: self.box((x, y, z + h * t), (r * 1.1, w, r * 0.9), m)
    def join(self):
        for o in bpy.context.selected_objects: o.select_set(False)
        for o in self.parts: o.select_set(True)
        bpy.context.view_layer.objects.active = self.parts[0]; bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = self.name; return o

# ---------------------------------------------------------------- camera, light, film
def scene(w, h, span_x, samples=40, tilt=TILT, catcher=True, persp=False):
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = samples; s.cycles.use_denoising = False; s.cycles.max_bounces = 3; s.cycles.use_adaptive_sampling = True
    s.render.resolution_x = w; s.render.resolution_y = h; s.render.film_transparent = True; s.render.image_settings.color_mode = "RGBA"; s.render.image_settings.color_depth = "8"
    s.view_settings.view_transform = "Standard"; s.view_settings.look = "None"; s.cycles.pixel_filter_type = "BLACKMAN_HARRIS"; s.cycles.filter_width = 1.15
    try:
        p = bpy.context.preferences.addons["cycles"].preferences
        for kind in ("OPTIX", "CUDA"):
            try:
                p.compute_device_type = kind; p.get_devices()
                if any(d.type == kind for d in p.devices):
                    for d in p.devices: d.use = d.type == kind
                    s.cycles.device = "GPU"; break
            except TypeError: pass
    except KeyError: pass
    wo = bpy.data.worlds.new("w"); s.world = wo; wo.use_nodes = True; wo.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.56, 0.72, 1); wo.node_tree.nodes["Background"].inputs[1].default_value = 0.5
    def sun(d, e, c, soft):
        l = bpy.data.lights.new("sun", "SUN"); l.energy = e; l.color = c; l.angle = math.radians(soft); o = bpy.data.objects.new("sun", l); s.collection.objects.link(o); o.rotation_euler = Vector(d).to_track_quat("Z", "Y").to_euler()
    sun((-0.85, 0.55, 1.05), 3.3, (1.0, 0.93, 0.78), 1.5)
    sun((0.9, -0.8, 0.5), 0.55, (0.6, 0.75, 1.0), 20)
    c = bpy.data.cameras.new("cam"); o = bpy.data.objects.new("cam", c); s.collection.objects.link(o); s.camera = o
    t = math.radians(tilt); dist = span_x * 4; o.location = (0, -math.sin(t) * dist, math.cos(t) * dist); o.rotation_euler = (t, 0, 0); c.clip_end = dist * 4
    c.type = "ORTHO"; c.ortho_scale = span_x if w >= h else span_x * h / w
    if catcher:
        bpy.ops.mesh.primitive_plane_add(size=span_x * 6, location=(0, 0, -0.02)); p = bpy.context.object; p.is_shadow_catcher = True
    return s

def finish(path, out, levels=26, strength=1.0):
    """Firmer contrast and fewer shades with a fine dither, so the sheet looks like sprites and not like a photo."""
    im = bpy.data.images.load(str(path)); w, h = im.size; a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(h, w, 4); rgb, al = a[..., :3], a[..., 3:]
    c = np.clip((rgb - 0.5) * 1.14 + 0.5, 0, 1); grey = c.mean(2, keepdims=True); c = np.clip(grey + (c - grey) * 1.25, 0, 1)
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) / 16 - 0.47
    d = np.tile(bayer, (h // 4 + 1, w // 4 + 1))[:h, :w, None]; c = np.clip(np.round(c * levels + d * 0.55 * strength) / levels, 0, 1)
    al = np.where(al < 0.03, 0, al); al = np.where((rgb.max(2, keepdims=True) < 0.05) & (al < 0.99), al * 0.5, al);  # Softer shadows.
    a[..., :3] = c; a[..., 3:] = al; im.pixels.foreach_set(a.ravel()); im.filepath_raw = str(out); im.file_format = "PNG"; im.save(); bpy.data.images.remove(im)

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True); _mats.clear()

def sheet(name, build, length, px, poses=((0, (0,)),), shadow=True, dirs=DIRS, pad=1.16, samples=48, variants=None):
    """One picture with every direction. length is the longest side in metres, px how many pixels that gets.
    poses: [(how far the nose points up, the rolls that exist for it), ...] in degrees."""
    flat = [(p, b) for p, bs in poses for b in bs]
    clear(); cell = int(math.ceil(px * pad / 4) * 4); mpp = length / px; cols = 8 if len(flat) == 1 else (16 if len(flat) < 8 else 32); rows = dirs * len(flat) // cols; o = build(); o.hide_render = False
    s = scene(cols * cell, rows * cell, cols * cell * mpp, samples, catcher=shadow); ct = math.cos(math.radians(TILT)); k = 0
    for p, b in flat:
        for i in range(dirs):
            q = o if k == 0 else o.copy()
            if k: s.collection.objects.link(q)
            cx = (k % cols + 0.5 - cols / 2) * cell * mpp; cy = -(k // cols + 0.5 - rows / 2) * cell * mpp / ct
            q.matrix_world = Matrix.Translation((cx, cy, 0)) @ Matrix.Rotation(-i * math.tau / dirs, 4, "Z") @ Matrix.Rotation(math.radians(-p), 4, "Y") @ Matrix.Rotation(math.radians(b), 4, "X"); k += 1
    raw = TMP / f"{name}.png"; s.render.filepath = str(raw); bpy.ops.render.render(write_still=True); finish(raw, OUT / f"{name}.png")
    meta = OUT / "units.json"; j = json.loads(meta.read_text()) if meta.exists() else {}
    j[name] = {"cell": cell, "cols": cols, "dirs": dirs, "poses": [[p, len(b)] for p, b in poses], "px": px, "length": length}; meta.write_text(json.dumps(j, indent=1, sort_keys=True)); print("SHEET", name, cell * cols, cell * rows)

def icon(name, build, length, sea, w=440, h=270, yaw=-35, fit=1.14, low=0.0):
    """A colourful portrait for the buttons. low: how far it stands below the middle, so that a rotor has room above it."""
    clear(); o = build()
    if sea: yaw, fit = -24, 1.0
    s = scene(w, h, length * fit, 96, tilt=56, catcher=False); o.matrix_world = Matrix.Translation((0, 0, -low * length)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
    raw = TMP / f"icon_{name}.png"; s.render.filepath = str(raw); bpy.ops.render.render(write_still=True); finish(raw, ICONS / f"{name}.png", 40, 0.6)
