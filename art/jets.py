"""blender -b --python art/jets.py -- [types]     the aircraft that stand on a deck as 3D models, whole and in pieces, for when the ship goes down.
Paint is in the vertex colours. Every piece lies where it belongs on the aircraft; the wheels stand at z = 0."""
import sys; from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy, bmesh, math
import kit, planes, wrecks
from kit import mat, Vector, Matrix

# type: whole model, how deep the wheels reach, nose wheel x, main wheels x and y
DECK = {"f14b": (planes.f14(50), 2.3, 6.2, -2.0, 2.4), "fa18c": (planes.fa18, 2.1, 4.8, -2.0, 1.5), "su33": (planes.su33, 2.4, 5.6, -1.6, 2.2), "e2c": (planes.e2c, 2.4, 5.8, -.8, 3.3),
        "ka31": (planes.ka31, 2.3, 3.6, -1.8, 1.6), "ka27": (planes.ka27, 2.3, 3.6, -1.8, 1.6), "sh60": (planes.sh60, 2.1, -7.2, 1.6, 1.4)}
spots = []
paint = kit.paint
def painted(name, rgb, *a, blobs=(), **k): spots.extend(blobs); return paint(name, rgb, *a, blobs=blobs, **k)
planes.paint = painted

def base(m):
    b = m.node_tree.nodes["Principled BSDF"].inputs["Base Color"]
    if b.is_linked:
        x = b.links[0].from_node
        while x.type == "MIX" and x.inputs[6].is_linked: x = x.inputs[6].links[0].from_node
        return tuple(x.inputs[6].default_value)[:3] if x.type == "MIX" else (0.4, 0.42, 0.44)
    return tuple(b.default_value)[:3]

def wheels(o, name, deep, nose, main, y):
    m = kit.Model("wheels"); g = mat("gear", (.6, .62, .62), dirt=0); k = kit.BLACK()
    for x, s in ((nose, 0), (main, y), (main, -y)):
        m.tube((x, s, -.4), (x, s, -deep + .4), .13, g, n=6)
        for w in (-.22, .22): m.tube((x, s + w - .13, -deep + .42), (x, s + w + .13, -deep + .42), .42, k, n=10)
    return wrecks.join(name, [o, m.join()])

def colours(o):
    me = o.data; top = [i for i, m in enumerate(me.materials) if m.name == "top"]
    if spots and top:      # Small faces where patches are painted on.
        bm = bmesh.new(); bm.from_mesh(me)
        for _ in range(3):
            bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > 1.1 and any(f.material_index in top and f.normal.z > .2 for f in e.link_faces)], cuts=1, use_grid_fill=True)
            bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bm.to_mesh(me); bm.free()
    cols = [base(m) for m in me.materials]; at = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    for p in me.polygons:
        c = cols[p.material_index]
        if p.material_index in top:
            for x, y, rx, ry, col in spots:
                if ((p.center.x - x) / rx) ** 2 + ((p.center.y - y) / ry) ** 2 < 1: c = col
        for li in p.loop_indices: at.data[li].color = (*c, 1)
        p.material_index = 0
    me.materials.clear()

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for t in args or DECK:
    build, deep, *legs = DECK[t]; kit.clear(); spots.clear()
    all_ = [("whole", wheels(build(), "whole", deep, *legs))]; kept = list(spots)
    for n, (blocks, *_) in wrecks.parts(t).items():
        if n not in ("front", "back", "hull", "wing"): continue
        src = build() if n in ("front", "back") else wrecks.CUT[t][0]()
        all_.append((n, wrecks.join(n, [wrecks.cut(src, p, f"{n}{i}") for i, p in enumerate(blocks)]))); bpy.data.objects.remove(src)
    spots[:] = kept; up = Vector((0, 0, deep))
    for n, o in all_:
        colours(o); mid = Vector((0, 0, -deep)) if n == "whole" else wrecks.middle(o)
        o.data.transform(Matrix.Translation(-mid)); o.location = mid + up; o.name = n
    for x in bpy.data.objects: x.select_set(x in [o for _, o in all_])
    out = kit.ROOT / f"assets/jets/{t}.glb"; out.parent.mkdir(exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", use_selection=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="NONE", export_texcoords=False, export_yup=True)
    print("JET", t, {n: len(o.data.polygons) for n, o in all_}, out.stat().st_size // 1024, "KB", flush=True)
