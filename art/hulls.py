"""blender -b --python art/hulls.py -- [names]     the ships as 3D models for the sinkings, with their paint as vertex colours and everything that is under water"""
import sys; from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy, math
import kit, ships, subs
from kit import mat

DRAFT = {"nimitz": 12.5, "kuznetsov": 11.5, "kirov": 9.5}
AXIS = {"losangeles": -3.4, "oscar": -3.6}
SCREWS = {"nimitz": (4, 3.6), "kuznetsov": (4, 3.4)}
calls = []
real = kit.Model.hull
def hull(self, half, m, deck, height, flare=0.8, red=None, sheer=0.0, bevel=0.0):
    calls.append((self, half, flare)); real(self, half, m, deck, height, flare, red, sheer, bevel)
kit.Model.hull = hull
join = kit.Model.join

def under(self):
    """Bottom, bulb, shafts, screws and rudders."""
    name = self.sort; mine = [c for c in calls if c[0] is self]
    if name in AXIS:      # A submarine is whole already, and lies deep.
        o = join(self); o.data.transform(kit.Matrix.Translation((0, 0, AXIS[name]))); return o
    _, half, flare = max(mine, key=lambda c: c[1][0][0] - c[1][-1][0])
    d = DRAFT.get(name, 7.5); x0 = half[0][0]; x1 = half[-1][0]; span = x0 - x1
    red = mat("bottom", (0.3, 0.035, 0.025), dirt=0.2); bronze = mat("bronze", (0.5, 0.3, 0.08), dirt=0); grey = mat("shaft", (0.2, 0.2, 0.2), dirt=0)
    def width(x):
        for (a, wa), (c, wc) in zip(half, half[1:]):
            if c <= x <= a: return wa + (wc - wa) * (a - x) / max(a - c, 1e-6)
        return half[-1][1]
    rings = []
    for i in range(49):
        u = i / 48; x = x1 + span * (1 - u ** 1.25); t = max(0.0, (x - x1) / span); w = max(0.05, width(x) * (1 - (1 - flare) * (0.5 + 0.9 * t)))
        xx = x1 + (x - x1) * (1 - 0.06 * t ** 3)
        aft = max(0.0, 1 - t / 0.2); deep = d * (1 - 0.82 * aft ** 1.6); fine = 1 - 0.55 * max(0.0, (t - 0.62) / 0.38) - 0.35 * aft   # The stern rises to the screws, the bow gets thin.
        ring = []
        for k in range(17):
            a = math.pi * k / 16; c, s = math.cos(a), math.sin(a); n = 0.55
            ring.append((xx - 0.02 * span * t ** 6 * s, math.copysign(abs(c) ** n, c) * w * (1 - (1 - fine) * s), -deep * abs(s) ** n))
        rings.append(ring)
    self.rings(rings, red, smooth=True)
    self.ball((x0 * 0.86, 0, -d * 0.74), d * 0.24, red)
    n, r = SCREWS.get(name, (2, 2.6)); b = width(x1 + span * 0.06) * 0.8
    for j in range(n):
        y = (j - (n - 1) / 2) * 2 * b / n * 1.05; x = x1 + span * (0.045 if j in (0, n - 1) else 0.03); z = -d * 0.62
        self.tube((x, y, z), (x + span * 0.11, y * 0.9, -d * 0.55), r * 0.14, grey); self.tube((x - r * 0.3, y, z), (x + r * 0.2, y, z), r * 0.22, bronze)
        for q in range(5):
            a = q * math.tau / 5; c, s = math.cos(a), math.sin(a)
            p = [(x + r * 0.14, y + c * r * 0.15, z + s * r * 0.15), (x + r * 0.2, y + math.cos(a - .45) * r * 0.75, z + math.sin(a - .45) * r * 0.75), (x, y + c * r, z + s * r), (x - r * 0.2, y + math.cos(a + .45) * r * 0.75, z + math.sin(a + .45) * r * 0.75)]
            self.rings([p, [(v[0] - 0.12, v[1], v[2]) for v in p]], bronze)
    for s in (1, -1): self.box((x1 + span * 0.012, s * b * 0.4, -d * 0.55), (span * 0.018, 0.7, d * 0.6), red)
    return join(self)
kit.Model.join = under

def base(m):
    b = m.node_tree.nodes["Principled BSDF"].inputs["Base Color"]
    if b.is_linked:
        x = b.links[0].from_node
        while x.type == "MIX" and x.inputs[6].is_linked: x = x.inputs[6].links[0].from_node
        return tuple(x.inputs[6].default_value)[:3] if x.type == "MIX" else (0.4, 0.42, 0.44)
    return tuple(b.default_value)[:3]

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for name, (build, length, px) in {**ships.ALL, **subs.ALL}.items():
    if args and name not in args: continue
    kit.clear(); calls.clear(); kit.Model.sort = name; o = build(); me = o.data
    cols = [base(m) for m in me.materials]; at = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    for p in me.polygons:
        for li in p.loop_indices: at.data[li].color = (*cols[p.material_index], 1)
    for p in me.polygons: p.material_index = 0
    me.materials.clear()
    for x in bpy.context.selected_objects: x.select_set(False)
    o.select_set(True); bpy.context.view_layer.objects.active = o; o.name = "hull"
    out = kit.ROOT / f"assets/hulls/{name}.glb"; out.parent.mkdir(exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", use_selection=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="NONE", export_texcoords=False, export_yup=True)
    v = [q.co for q in me.vertices]
    print("HULL", name, len(me.polygons), "faces", out.stat().st_size // 1024, "KB  x", round(min(q.x for q in v), 1), round(max(q.x for q in v), 1), "z", round(min(q.z for q in v), 1), round(max(q.z for q in v), 1), flush=True)
