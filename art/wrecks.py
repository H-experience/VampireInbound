"""blender -b --python art/wrecks.py -- [types]     the aircraft cut into pieces, tumbling. Afterwards python3 art/pack_wrecks.py
Pieces: hull (the left wing is gone, rolls over), front and back (broken behind the cockpit, tumble end over end),
core (the back without wings), wing, tail, the dome of the E-2, and engines (junk)."""
import sys; from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import random
from kit import *
import planes

# type: model, length, pixels, wing box (x from, x to, y of the root), where the back breaks, where the tail begins, headings and turns of the hull, of the halves
CUT = {
 "f14b": (planes.f14(38), 20.5, 72, (-6.4, 1.6, 3.0), 2.4, -5.6, (16, 16), (16, 12)), "fa18c": (planes.fa18, 17.5, 62, (-4.7, 1.0, 1.7), 1.6, -4.4, (16, 16), (16, 12)),
 "su33": (planes.su33, 22.4, 74, (-6.2, 1.0, 2.8), 2.2, -6.4, (16, 16), (16, 12)), "e2c": (planes.e2c, 24.8, 76, (-3.4, 5.0, 4.5), 2.2, -4.6, (16, 12), (16, 8)),
 "tu22m3": (planes.tu22, 43.5, 118, (-13.2, 2.6, 3.2), 6.5, -13.4, (16, 12), (16, 8)), "b52h": (planes.b52, 57, 150, (-15.4, 10, 3.6), 11.5, -14.8, (16, 12), (16, 8)),
 "ka31": (planes.ka31, 13, 50, None, -2.4, -2.4, None, (16, 8)), "ka27": (planes.ka27, 13, 50, None, -2.4, -2.4, None, (16, 8)), "sh60": (planes.sh60, 19.8, 76, None, -2.8, -2.8, None, (16, 8)),
}

def torn(): return mat("torn", (0.07, 0.055, 0.05), 0.8, dirt=0)
def ember(): return mat("ember", (1.0, 0.32, 0.06), 0.8, dirt=0, glow=1.6)

def cut(o, sides, name):
    """A copy of o with only what lies in front of every plane (point, normal, how ragged the edge is)."""
    bm = bmesh.new(); bm.from_mesh(o.data); me = bpy.data.meshes.new(name); slots = list(o.data.materials) + [torn(), ember()]; rnd = random.Random(name)
    for co, no, rip in sides:
        co = Vector(co); n = Vector(no).normalized()
        r = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=0.0005, plane_co=co, plane_no=n, clear_inner=True)
        edge = [e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        if not edge: continue
        if rip: bmesh.ops.subdivide_edges(bm, edges=edge, cuts=2)
        rim = [e for e in bm.edges if e.is_boundary and all(abs((v.co - co).dot(n)) < 0.01 for v in e.verts)]
        for f in bmesh.ops.holes_fill(bm, edges=rim, sides=0)["faces"]: f.material_index = len(slots) - (1 if rnd.random() < 0.35 else 2); f.smooth = False
        if rip:     # Ragged, not sawn off.
            for v in {v for e in rim for v in e.verts}: v.co += n * rip * (0.4 - 1.3 * rnd.random() ** 2)
    if not bm.faces: bm.free(); return None
    bm.to_mesh(me); bm.free()
    for m in slots: me.materials.append(m)
    p = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(p); return p

def join(name, ps):
    ps = [p for p in ps if p]
    for o in bpy.context.selected_objects: o.select_set(False)
    for p in ps: p.select_set(True)
    bpy.context.view_layer.objects.active = ps[0]
    if len(ps) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active; o.name = name; return o

def middle(o):
    v = np.array([tuple(p.center) for p in o.data.polygons]); w = np.array([p.area for p in o.data.polygons])[:, None]; return Vector((v * w).sum(0) / w.sum())

def film(name, o, mid, heads, turns, spin, mpp):
    """Every heading (columns) and turn (rows) around the axis spin, which is fixed to the piece."""
    r = max((v.co - mid).length for v in o.data.vertices); cell = int(math.ceil((2 * r / mpp + 6) / 4) * 4); cols, rows = (heads, turns) if heads > 1 else (8, (turns + 7) // 8)
    s = scene(cols * cell, rows * cell, cols * cell * mpp, 32, catcher=False); ct = math.cos(math.radians(TILT)); ax = Vector(spin).normalized()
    for k in range(heads * turns):
        i, j = (k % heads, k // heads) if heads > 1 else (0, k)
        q = o if k == 0 else o.copy()
        if k: s.collection.objects.link(q)
        q.matrix_world = Matrix.Translation(((k % cols + .5 - cols / 2) * cell * mpp, -(k // cols + .5 - rows / 2) * cell * mpp / ct, 0)) @ Matrix.Rotation(-i * math.tau / heads, 4, "Z") @ Matrix.Rotation(j * math.tau / turns, 4, ax) @ Matrix.Translation(-mid)
    raw = TMP / f"w_{name}_raw.png"; s.render.filepath = str(raw); bpy.ops.render.render(write_still=True); finish(raw, TMP / f"w_{name}.png")
    (TMP / f"w_{name}.json").write_text(json.dumps({"cell": cell, "cols": cols, "heads": heads, "turns": turns, "mid": [round(x, 2) for x in mid]})); print("PIECE", name, cell * cols, cell * rows, flush=True)

def engine():
    m = Model("engine"); m.tube((2.4, 0, 0), (.6, 0, 0), .56, STEEL(), .5); m.tube((2.42, 0, 0), (2.46, 0, 0), .5, BLACK()); m.tube((.6, 0, 0), (-.9, 0, 0), .44, BURNT(), .52); m.tube((-.9, 0, 0), (-2.5, 0, 0), .56, mat("can", (.42, .33, .24), .4, .7), .44)
    m.tube((-2.48, 0, 0), (-2.55, 0, 0), .38, ember())
    for x in (1.9, 1.2, .5, -.3, -1.2): m.tube((x, 0, 0), (x - .12, 0, 0), .6, DARK())
    m.box((.8, .3, .4), (1.6, .4, .3), DARK()); return m.join()

def pod():
    m = Model("pod"); d = paint("low", (0.20, 0.24, 0.27), lines=(3.6, 2.8))
    for k in (-.85, .85): m.body([(3.6, .78, .78, 0), (2.2, .95, .95, 0), (-1.2, .75, .75, .05), (-2.6, .5, .5, .1)], d, y=k); m.tube((3.55, k, 0), (3.75, k, 0), .62, BLACK()); m.tube((-2.6, k, .1), (-2.75, k, .1), .4, ember())
    m.box((-.4, 0, .5), (3.6, .3, .9), torn()); return m.join()

def parts(t):
    """name: (lists of planes, each list is one block of the piece; headings, turns, axis)"""
    _, l, px, wing, brk, tail, hull, half = CUT[t]; k = l / 22; X = (1, 0, 0); N = (-1, 0, 0); out = {}
    front = [((brk, 0, 0), X, .5 * k)]; back = [((brk, 0, 0), N, .5 * k)]; end = [((tail, 0, 0), X, .4 * k)]
    if wing:
        a, b, y = wing; slab = [((a, 0, 0), X, 0), ((b, 0, 0), N, 0)]; off = ((0, y, 0), (.2, 1, 0), .6 * k); no_l = ((0, y, 0), (-.2, -1, 0), .6 * k); no_r = ((0, -y, 0), (-.2, 1, 0), .6 * k)
        aft = [((a, 0, 0), N, 0)]; fore = [((b, 0, 0), X, 0)]
        out["hull"] = ([aft, fore, slab + [no_l]], *hull, X); out["wing"] = ([slab + [off]], 1, 16, (.35, 1, .1)); out["core"] = ([aft + end, fore + back, slab + end + back + [no_l, no_r]], 1, 16, (.3, 1, .2))
    out["front"] = ([front], *half, (.12, 1, 0)); out["back"] = ([back], *half, (-.1, 1, 0)); out["tail"] = ([[((tail, 0, 0), N, .4 * k)]], 1, 16, (.5, 1, .15))
    if t == "e2c":      # The dome always comes off.
        for n in out: out[n] = ([blk + [((0, 0, 2.4), (0, 0, -1), .1)] for blk in out[n][0]], *out[n][1:])
        out["dome"] = ([[((0, 0, 2.3), (0, 0, 1), .1)]], 1, 16, (.6, 1, 0))
    return out

if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for t in args or [*CUT, "junk"]:
        if t == "junk":
            for n, b, ax in (("engine", engine, (.2, 1, .1)), ("pod", pod, (.2, 1, .3))): clear(); o = b(); film(f"junk_{n}", o, Vector((0, 0, 0)), 1, 16, ax, 0.31)
            continue
        for n, (blocks, heads, turns, ax) in parts(t).items():
            clear(); whole = CUT[t][0](); ps = [cut(whole, p, f"{n}{i}") for i, p in enumerate(blocks)]; bpy.data.objects.remove(whole); o = join(n, ps)
            film(f"{t}_{n}", o, middle(o), heads, turns, ax, CUT[t][1] / CUT[t][2])
