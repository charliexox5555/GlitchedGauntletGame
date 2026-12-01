"""Arena portal: concept block-outs (step 1, before the owner picks). Live Blender only.

Send with tools/blender/lobby_v4/send.py --port 9876 --pid <pid>. 1 unit = 1 stud.
Axes: x = Roblox x, y = into the chasm (0 = the tunnel mouth, Roblox z -1660), z = up from the deck (Roblox y -1).
"""
import bpy, bmesh, math, random, os
from mathutils import Vector, Matrix

ROOT = r"C:\Users\charl\Documents\GauntletGame\GlitchedGauntletGame"
OUT = os.path.join(ROOT, "art-source", "lobby", "ArenaPortal", "concepts")
MAP = os.path.join(ROOT, "art-source", "ui", "mapvote", "release-v2", "CanyonOutpost.jpg")


def hexc(h):
    h = h.lstrip("#")
    c = [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    return [(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c] + [1]


def mat(name, col, rough=0.75, emit=0, metal=0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    if emit:
        e = nt.nodes.new("ShaderNodeEmission")
        e.inputs[0].default_value = hexc(col)
        e.inputs[1].default_value = emit
        nt.links.new(e.outputs[0], o.inputs[0])
    else:
        b = nt.nodes.new("ShaderNodeBsdfPrincipled")
        b.inputs["Base Color"].default_value = hexc(col)
        b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
        if "Specular IOR Level" in b.inputs:
            b.inputs["Specular IOR Level"].default_value = 0.2
        nt.links.new(b.outputs[0], o.inputs[0])
    return m


def coll(name):
    c = bpy.data.collections.get(name)
    if c:
        for o in list(c.objects):
            bpy.data.objects.remove(o, do_unlink=True)
    else:
        c = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(c)
    return c


def mesh(c, name, verts, faces, m, bevel=0, loc=(0, 0, 0), rot=None, mi=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([Vector(v) for v in verts], [], faces)
    ms = m if isinstance(m, (list, tuple)) else [m]
    for x in ms:
        me.materials.append(x)
    if mi:
        for p, i in zip(me.polygons, mi):
            p.material_index = i
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    o.location = loc
    if rot:
        o.rotation_euler = rot
    c.objects.link(o)
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width = bevel
        b.segments = 1
        b.limit_method = "ANGLE"
        b.angle_limit = math.radians(25)
    return o


def prism(c, name, poly, y0, y1, m, bevel=0.15, **k):
    """poly: list of (x, z), extruded y0..y1"""
    n = len(poly)
    v = [(x, y0, z) for x, z in poly] + [(x, y1, z) for x, z in poly]
    f = [list(range(n)), list(range(2 * n - 1, n - 1, -1))]
    f += [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    return mesh(c, name, v, f, m, bevel, **k)


def box(c, name, x0, x1, y0, y1, z0, z1, m, bevel=0.12, **k):
    return prism(c, name, [(x0, z0), (x1, z0), (x1, z1), (x0, z1)], y0, y1, m, bevel, **k)


def offset(poly, d):
    """mitred offset of a convex CCW polygon (positive = outward)"""
    n = len(poly)
    out = []
    for i in range(n):
        p0, p1, p2 = Vector(poly[i - 1]), Vector(poly[i]), Vector(poly[(i + 1) % n])
        a, b = (p1 - p0).normalized(), (p2 - p1).normalized()
        na, nb = Vector((a.y, -a.x)), Vector((b.y, -b.x))
        s = na + nb
        s = s / (1 + na.dot(nb))
        out.append((p1.x + s.x * d, p1.y + s.y * d))
    return out


def ring(c, name, poly, prof, m, loc=(0, 0, 0), rot=None):
    """sweep a closed profile [(out offset, y)] round the polygon"""
    n, k = len(poly), len(prof)
    v = []
    for d, y in prof:
        v += [(x, y, z) for x, z in offset(poly, d)]
    f = []
    for j in range(k):
        j2 = (j + 1) % k
        for i in range(n):
            i2 = (i + 1) % n
            f.append([j * n + i, j * n + i2, j2 * n + i2, j2 * n + i])
    return mesh(c, name, v, f, m, 0, loc, rot)


def cut(poly, r):
    """cut each corner of a convex polygon; r = per-corner amount"""
    n = len(poly)
    out = []
    for i in range(n):
        p0, p1, p2 = Vector(poly[i - 1]), Vector(poly[i]), Vector(poly[(i + 1) % n])
        q = r[i] if isinstance(r, (list, tuple)) else r
        if q <= 0:
            out.append((p1.x, p1.y))
        else:
            a, b = p1 + (p0 - p1).normalized() * q, p1 + (p2 - p1).normalized() * q
            out += [(a.x, a.y), (b.x, b.y)]
    return out


# ---------------------------------------------------------------- the room
M = {}


def mats():
    M["conc"] = mat("conc", "#A9A49B")
    M["hull"] = mat("hull", "#34363B", 0.6)
    M["hull2"] = mat("hull2", "#4A4D53", 0.6)
    M["dark"] = mat("dark", "#1E1F22", 0.7)
    M["steel"] = mat("steel", "#6E7177", 0.5)
    M["deck"] = mat("deck", "#5C544C", 0.6)
    M["rock"] = mat("rock", "#857062", 0.95)
    M["yellow"] = mat("yellow", "#E9B91D", 0.7)
    M["skin"] = mat("skin", "#E8C39E")
    M["shirt"] = mat("shirt", "#3E6FB0")
    M["pants"] = mat("pants", "#2B2D33")
    M["black"] = mat("black", "#08080A", 1)


def rock_wall(c, name, origin, u, v, nu, nv, jit, inward, seed):
    r = random.Random(seed)
    verts, faces = [], []
    o, u, v, inn = Vector(origin), Vector(u), Vector(v), Vector(inward)
    for j in range(nv + 1):
        for i in range(nu + 1):
            p = o + u * (i / nu) + v * (j / nv) + inn * r.uniform(0, jit)
            p += u.normalized() * r.uniform(-1, 1) * jit * 0.35 + v.normalized() * r.uniform(-1, 1) * jit * 0.35
            verts.append(p)
    w = nu + 1
    for j in range(nv):
        for i in range(nu):
            a, b, cc, d = j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i
            faces += [[a, b, cc], [a, cc, d]] if r.random() < 0.5 else [[a, b, d], [b, cc, d]]
    return mesh(c, name, verts, faces, M["rock"])


def dummy(c, x, y, z=0, ang=0):
    e = bpy.data.objects.new("dummy", None)
    c.objects.link(e)
    e.location = (x, y, z)
    e.rotation_euler = (0, 0, ang)
    parts = [
        (-0.95, -0.05, -0.45, 0.45, 0, 2, "pants"),
        (0.05, 0.95, -0.45, 0.45, 0, 2, "pants"),
        (-1, 1, -0.5, 0.5, 2, 4, "shirt"),
        (-1.95, -1.05, -0.45, 0.45, 2, 4, "skin"),
        (1.05, 1.95, -0.45, 0.45, 2, 4, "skin"),
        (-0.6, 0.6, -0.6, 0.6, 4.05, 5.2, "skin"),
    ]
    for p in parts:
        o = box(c, "d", *p[:6], M[p[6]], 0.12)
        o.parent = e


def room():
    c = coll("ROOM")
    for ix in range(-8, 8):
        for iy in range(3):
            box(c, "deck", ix * 12 + 0.05, ix * 12 + 11.95, iy * 12 + 0.05, iy * 12 + 11.95, -0.6, 0, M["deck"], 0.06)
    box(c, "under", -96, 96, -2, 36, -3.6, -0.7, M["dark"], 0)
    for i in range(-60, 60):
        prism(c, "haz", [(0, 0), (0.8, 0), (0.8, 0.03), (0, 0.03)], 35.0, 35.9, M["yellow"] if i % 2 else M["black"], 0, loc=(i * 0.8, 0, 0.01))
    rock_wall(c, "far", (-125, 108, -60), (250, 0, 0), (0, 0, 130), 22, 12, 9, (0, -1, 0), 3)
    rock_wall(c, "w", (-118, -5, -60), (0, 120, 0), (0, 0, 130), 9, 12, 9, (1, 0, 0), 5)
    rock_wall(c, "e", (118, -5, -60), (0, 120, 0), (0, 0, 130), 9, 12, 9, (-1, 0, 0), 6)
    rock_wall(c, "roof", (-125, -5, 60), (250, 0, 0), (0, 120, 0), 20, 9, 10, (0, 0, -1), 8)
    xs = (-82, -56, -32, 32, 56, 82)
    for x in xs:
        for y in (38, 58):
            box(c, "col", x - 1, x + 1, y - 1, y + 1, -60, 29, M["dark"], 0.15)
            box(c, "cap", x - 1.8, x + 1.8, y - 1.8, y + 1.8, 28, 29.6, M["hull"], 0.2)
        box(c, "x", x - 0.8, x + 0.8, 38, 58, 29.9, 31.3, M["dark"], 0)
    for s in (-1, 1):
        for y in (38, 58):
            a, b = sorted((s * 96, s * 31))
            box(c, "beam", a, b, y - 1, y + 1, 29.6, 31.6, M["hull2"], 0.1)
            box(c, "fl", a, b, y - 1.6, y + 1.6, 31.6, 32, M["dark"], 0)


def light(c, kind, name, loc, energy, col="#FFE2B8", size=2, rot=None, spot=None):
    ld = bpy.data.lights.new(name, kind)
    ld.energy = energy
    ld.color = hexc(col)[:3]
    if kind == "AREA":
        ld.size = size
    elif kind in ("POINT", "SPOT"):
        ld.shadow_soft_size = size
    if spot:
        ld.spot_size = math.radians(spot)
    o = bpy.data.objects.new(name, ld)
    o.location = loc
    if rot:
        o.rotation_euler = rot
    c.objects.link(o)
    return o


def room_lights():
    c = coll("ROOMLIGHT")
    for x in (-60, -22, 22, 60):
        light(c, "SPOT", "dl", (x, 22, 27), 26000, size=2, spot=100)
    for x in (-75, -38, 38, 75):
        light(c, "POINT", "up", (x, 96, -2), 7000, "#FFB98A", 3)
    light(c, "AREA", "fill", (0, -14, 24), 12000, "#FFD9A8", 30, (math.radians(75), 0, 0))
    light(c, "POINT", "roof", (0, 48, 46), 14000, "#FFC48A", 6)


# ---------------------------------------------------------------- shared
def slant(w, h, lean, cx=0, z0=0):
    """the Draft Duels card mark: a rectangle leaning right. CCW in (x, z)"""
    s = h * math.tan(math.radians(lean))
    return [(cx - w / 2 - s / 2, z0), (cx + w / 2 - s / 2, z0), (cx + w / 2 + s / 2, z0 + h), (cx - w / 2 + s / 2, z0 + h)]


def bridge(c, w, y0, y1, ac):
    box(c, "br", -w / 2, w / 2, y0, y1, -1.6, 0, M["hull2"], 0.15)
    box(c, "brin", -w / 2 + 2.2, w / 2 - 2.2, y0 + 0.4, y1, 0, 0.12, M["dark"], 0.05)
    for s in (-1, 1):
        prism(c, "kerb", [(s * (w / 2 - 1.5), 0), (s * (w / 2), 0), (s * (w / 2 + 0.3), 0.5), (s * (w / 2 - 0.2), 1.1), (s * (w / 2 - 1.0), 1.1)], y0, y1 + 3, M["conc"], 0.1)
        a, b = sorted((s * (w / 2 - 2.1), s * (w / 2 - 1.75)))
        box(c, "line", a, b, y0 + 0.5, y1 + 3, 0.1, 0.17, ac, 0)
    for i in range(int((y1 - y0) / 4)):
        y = y0 + 1.5 + i * 4
        for sx in (-1, 1):
            mesh(c, "chev", [(0, y + 1.6, 0.15), (0, y + 0.9, 0.15), (sx * 2.6, y - 0.4, 0.15), (sx * 2.6, y + 0.3, 0.15)], [[0, 1, 2, 3]], ac)


def empty(c, loc, rot):
    e = bpy.data.objects.new("e", None)
    c.objects.link(e)
    e.location = loc
    e.rotation_euler = rot
    return e


# ---------------------------------------------------------------- 1. THE DECK
def concept_deck():
    c = coll("C1_DECK")
    g = mat("gold", "#FFA51A", emit=2.2)
    g2 = mat("gold2", "#FFBE4A", emit=3.2)
    wh = mat("goldwhite", "#FFE6AE", emit=4.5)
    gd = mat("golddim", "#C87B10", emit=1.2)
    Y = 47
    bridge(c, 20, 36, Y + 2, gd)
    for a, px in ((-26, -17.5), (-9, -14.5), (17, 18.5), (33, 22.5)):
        back = 6.2 + (2.6 if abs(a) > 25 else 0)
        p = cut(slant(15, 29, 13), [1.8, 1.0, 2.8, 1.0])
        e = empty(c, (px, Y + back, -3), (0, math.radians(a), 0))
        for o in (
            prism(c, "card", offset(p, -1.2), 0.5, 1.2, M["dark"], 0.1),
            ring(c, "cardrim", p, [(0, 0.2), (0, 1.6), (-0.5, 1.9), (-1.7, 1.9), (-1.7, -0.2), (-0.5, -0.2)], M["hull2"]),
            ring(c, "cardline", offset(p, -2.3), [(0, 0.3), (0, 0.52), (-0.22, 0.52), (-0.22, 0.3)], gd),
            prism(c, "mark", cut(slant(5, 8, 13, 0, 11), [0.7, 0.35, 1.0, 0.35]), 0.3, 0.52, M["hull2"], 0.1),
        ):
            o.parent = e
    n = 9
    for i in range(n):
        t = i / (n - 1)
        w, h = 22 * (1 - 0.40 * t), 29 * (1 - 0.40 * t)
        y = Y + i * 4.4 + (0 if i == 0 else 2.2)
        p = cut(slant(w, h, 13, 1.6 * math.sin(i * 0.9) if i else 0, -0.2 + t * 2.2), [1.6, 0.8, 2.6, 0.8])
        if i == 0:
            prof = [(0, 0.6), (0.5, 0), (3.1, 0), (3.6, 0.7), (3.6, 4.6), (3.0, 5.4), (0.5, 5.4), (0, 4.8)]
            ring(c, "gate", p, prof, M["hull"], (0, y, 0))
            ring(c, "step", offset(p, 1.5), [(0, -0.4), (0, 0.4), (1.3, 0.4), (1.3, -0.1), (1.0, -0.4)], M["conc"], (0, y, 0))
            ring(c, "chan", offset(p, 0.7), [(0, -0.08), (0, 0.3), (0.45, 0.3), (0.45, -0.08)], g, (0, y, 0))
            ring(c, "inner", p, [(0.0, 1.2), (0.0, 1.5), (-0.14, 1.5), (-0.14, 1.2)], g2, (0, y, 0))
        else:
            ring(c, "leaf", p, [(0, 0.25), (0.25, 0), (1.5, 0), (1.9, 0.4), (1.9, 1.4), (0.2, 1.4), (0, 1.2)], M["hull"] if i % 2 else M["hull2"], (0, y, 0))
            mm = [gd, g, g, g2, g2, g2, wh, wh][i - 1]
            ring(c, "leafline", p, [(0.02, 0.35), (-0.16, 0.35), (-0.16, 0.95), (0.02, 0.95)], mm, (0, y, 0))
    ye = Y + n * 4.4 + 3
    prism(c, "end", slant(14, 19, 13, 0, 2), ye, ye + 0.1, wh, 0)
    r = random.Random(2)
    for i in range(46):
        d, a = r.uniform(5.2, 8.6), r.uniform(0, 2 * math.pi)
        x, z = math.cos(a) * d * 0.85, 13.2 + math.sin(a) * d * 1.15
        x += (z - 13) * 0.2
        y = r.uniform(Y + 6, ye - 6)
        L, s = r.uniform(1.5, 6), r.uniform(0.04, 0.1)
        mesh(c, "streak", [(x - s, y, z), (x + s, y, z), (x, y, z + s), (x, y + L, z)], [[0, 1, 2], [0, 1, 3], [1, 2, 3], [2, 0, 3]], r.choice([g, g2, wh]))
    for x, y, z, a, b in ((-5.4, Y + 3, 9, 0.5, -0.2), (6.4, Y + 5, 17, -0.6, 0.25), (-3.2, Y + 9, 19, 0.4, 0.3)):
        e = empty(c, (x, y, z), (0.1, b, a))
        p = cut(slant(2.4, 3.6, 13), [0.35, 0.2, 0.6, 0.2])
        for o in (prism(c, "lcard", p, 0, 0.22, M["conc"], 0.05), ring(c, "lrim", p, [(0.02, -0.05), (0.02, 0.27), (-0.28, 0.27), (-0.28, -0.05)], g2)):
            o.parent = e
    for s in (-1, 1):
        x = s * 11.6 - 3.2
        prism(c, "foot", [(x - 4.4, -1.6), (x + 4.4, -1.6), (x + 4.4, 1.0), (x + 3.2, 2.6), (x - 3.2, 2.6), (x - 4.4, 1.0)], Y - 1.4, Y + 7, M["conc"], 0.3)
        prism(c, "foot2", [(x - 5.2, -3), (x + 5.2, -3), (x + 5.2, -0.2), (x + 4.8, 0.2), (x - 4.8, 0.2), (x - 5.2, -0.2)], Y - 2.2, Y + 7.8, M["hull"], 0.2)
    light(c, "AREA", "glow", (0, Y - 0.6, 14), 5200, "#FFB648", 18, (math.radians(-90), 0, 0))
    light(c, "POINT", "in", (0, Y + 16, 13), 5000, "#FFC46A", 2)
    light(c, "POINT", "in2", (0, Y + 32, 13), 5000, "#FFE0A8", 2)


# ---------------------------------------------------------------- 2. THE BREACH
def concept_breach():
    c = coll("C2_BREACH")
    edge = mat("bedge", "#9FDCFF", emit=5)
    trim = mat("btrim", "#58C4FF", emit=3)
    face = mat("bface", "#B4AFA6")
    face2 = mat("bface2", "#9C978F")
    core = mat("bcore", "#6A645C")
    Y = 47
    bridge(c, 20, 36, Y + 1, trim)
    im = bpy.data.images.load(MAP, check_existing=True)
    m = bpy.data.materials.get("mapview") or bpy.data.materials.new("mapview")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    e = nt.nodes.new("ShaderNodeEmission")
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = im
    e.inputs[1].default_value = 1.5
    nt.links.new(t.outputs[0], e.inputs[0])
    nt.links.new(e.outputs[0], o.inputs[0])
    W, H, yb, zc = 44, 32, Y + 7, 14.8
    b = mesh(c, "view", [(-W / 2, yb, zc - H / 2), (W / 2, yb, zc - H / 2), (W / 2, yb, zc + H / 2), (-W / 2, yb, zc + H / 2)], [[0, 1, 2, 3]], m)
    uv = b.data.uv_layers.new()
    for lp in b.data.loops:
        co = b.data.vertices[lp.vertex_index].co
        uv.data[lp.index].uv = (co.x / (H * 16 / 9) + 0.46, (co.z - zc) / H + 0.5)
    r = random.Random(11)
    cx, cz = 0.4, 12.5
    nr, ns = 6, 20
    Wd, Ht = 22.5, 31.0

    def edge_pt(a):
        dx, dz = math.cos(a), math.sin(a)
        tx = Wd / abs(dx) if abs(dx) > 1e-6 else 1e9
        tz = ((Ht - cz) if dz > 0 else (cz + 1.5)) / abs(dz) if abs(dz) > 1e-6 else 1e9
        return min(tx, tz)

    rad = [0, 0.18, 0.36, 0.545, 0.72, 0.86, 1.0]
    pts = []
    for j in range(nr + 1):
        row = []
        for i in range(ns):
            a = 2 * math.pi * (i + (0.5 if j % 2 else 0)) / ns
            a2 = a + (r.uniform(-0.5, 0.5) * 0.18 if 0 < j < nr else 0)
            R = edge_pt(a2)
            q = rad[j] * R + (r.uniform(-1.1, 1.1) if 1 < j < nr else 0)
            row.append((cx + math.cos(a2) * q, cz + math.sin(a2) * q))
        pts.append(row)

    def cell(poly, hang, out, idx):
        mx = sum(p[0] for p in poly) / len(poly)
        mz = sum(p[1] for p in poly) / len(poly)
        dx, dz = mx - cx, mz - cz
        L = math.hypot(dx, dz) or 1
        sc = r.uniform(0.5, 0.85) if hang else 0.995
        loc = [((x - mx) * sc, (z - mz) * sc) for x, z in poly]
        th = 3.2
        n = len(loc)
        fr = [(x * 0.93, z * 0.93) for x, z in loc]
        v = [(x, 0, z) for x, z in fr] + [(x, 0.2, z) for x, z in loc] + [(x, th, z) for x, z in loc]
        f, mi = [list(range(n))], [0]
        for k in range(n):
            k2 = (k + 1) % n
            f.append([k, k2, n + k2, n + k])
            mi.append(0)
            f.append([n + k, n + k2, 2 * n + k2, 2 * n + k])
            mi.append(1)
        f.append(list(range(3 * n - 1, 2 * n - 1, -1)))
        mi.append(2)
        y, rot = Y, (0, 0, 0)
        if hang:
            y -= out * r.uniform(0.7, 1.2)
            mx += dx / L * out * 0.24
            mz += dz / L * out * 0.24
            rot = tuple(r.uniform(-0.5, 0.5) for _ in range(3))
        mesh(c, "shard" if hang else "wall", v, f, [face if idx % 3 else face2, core, edge if hang else core], 0, (mx, y, mz), rot, mi)

    k = 0
    for j in range(nr):
        for i in range(ns):
            k += 1
            i2 = (i + 1) % ns
            if j % 2 == 0:
                q = [pts[j][i], pts[j + 1][i - 1], pts[j + 1][i], pts[j][i2]]
            else:
                q = [pts[j][i], pts[j + 1][i], pts[j + 1][i2], pts[j][i2]]
            if j <= 2:
                qx, qz = sum(p[0] for p in q) / 4, sum(p[1] for p in q) / 4
                if abs(qx) < 8 and qz < 10:
                    continue
                if j and r.random() < (0.3 if j == 1 else 0.55):
                    cell(q[:3] if r.random() < 0.6 else q, True, r.uniform(2, 8) + (5 if j == 2 else 0), k)
                continue
            mx = sum(p[0] for p in q) / 4
            mz = sum(p[1] for p in q) / 4
            if abs(mx) < 7.5 and mz < 8:
                continue
            h = j == 3 and r.random() < 0.3
            cell(q, h, r.uniform(1, 4) if h else 0, k)
    fr = cut([(-Wd, -1.5), (Wd, -1.5), (Wd, Ht), (-Wd, Ht)], [0, 0, 4, 4])
    ring(c, "frame", fr, [(-0.6, -0.7), (0.4, -1.2), (2.2, -1.2), (2.8, -0.5), (2.8, 4.4), (2.2, 5), (0, 5), (-0.6, 4.4)], M["hull"], (0, Y, 0))
    ring(c, "frl", offset(fr, 0.9), [(0, -1.32), (0, -1.1), (0.35, -1.1), (0.35, -1.32)], trim, (0, Y, 0))
    for s in (-1, 1):
        for z in (6, 20):
            prism(c, "clamp", [(s * 20.2, z + 1.2), (s * 22, z), (s * 25.6, z), (s * 26, z + 0.6), (s * 26, z + 4.2), (s * 25.6, z + 4.8), (s * 22, z + 4.8), (s * 20.2, z + 3.6)], Y - 1.7, Y + 5.4, M["steel"], 0.22)
        prism(c, "foot", [(s * 18, -3), (s * 28, -3), (s * 28, 1), (s * 26.5, 2.6), (s * 20, 2.6), (s * 18, 1)], Y - 3, Y + 6.4, M["conc"], 0.3)
    light(c, "AREA", "glow", (0, Y - 1, 13), 9000, "#8FD2FF", 16, (math.radians(-90), 0, 0))
    light(c, "AREA", "back", (0, Y + 9, 13), 16000, "#BFE4FF", 16, (math.radians(-90), 0, 0))
    light(c, "SPOT", "face", (-16, 20, 26), 22000, "#FFE2B8", 2, (math.radians(62), 0, math.radians(-25)), 80)
    light(c, "SPOT", "face2", (18, 18, 24), 14000, "#FFE2B8", 2, (math.radians(62), 0, math.radians(28)), 80)


# ---------------------------------------------------------------- 3. THE SHAFT
def ngon(n, r, rot=0, cz=0):
    return [(math.cos(2 * math.pi * i / n + rot) * r, math.sin(2 * math.pi * i / n + rot) * r + cz) for i in range(n)]


def polar(Y, cz, ang, dist):
    """a frame on the ring: local +z points outward along ang"""
    return Matrix.Translation((0, Y, cz)) @ Matrix.Rotation(math.pi / 2 - ang, 4, "Y") @ Matrix.Translation((0, 0, dist))


def concept_shaft():
    c = coll("C3_SHAFT")
    a1 = mat("sred", "#FF3A1E", emit=2.4)
    ad = mat("sreddim", "#8E2413", emit=1.0)
    a2 = mat("sorange", "#FF7A3A", emit=3.2)
    wh = mat("swhite", "#FFC9A0", emit=4)
    Y, R, cz, N = 47, 13.5, 12.2, 12
    bridge(c, 16, 36, Y + 1, a1)
    base = ngon(N, R, math.pi / N)
    ring(c, "drum", base, [(0.3, 0.8), (1.0, 0), (3.2, -0.4), (4.4, 0.4), (4.9, 1.6), (4.9, 6.2), (4.2, 7.2), (0.6, 7.2), (0, 6.6), (0, 1.4)], M["hull"], (0, Y, cz))
    ring(c, "collar", offset(base, 0.6), [(0, -0.6), (0, 0.5), (0.9, 0.5), (0.9, -0.6)], M["conc"], (0, Y, cz))
    ap = R * math.cos(math.pi / N)
    for i in range(N):
        am = 2 * math.pi * i / N + math.pi / 2
        o = prism(c, "lamp", [(-2.0, -0.3), (2.0, -0.3), (2.25, 0.3), (-2.25, 0.3)], -0.75, 0, a1 if i < 8 else ad, 0.05)
        o.matrix_world = polar(Y, cz, am, ap + 2.6)
        k = prism(c, "claw", [(-1.5, -1.4), (-0.9, -2.2), (0.9, -2.2), (1.5, -1.4), (1.5, 0.9), (0.9, 1.7), (-0.9, 1.7), (-1.5, 0.9)], -1.0, 6.8, M["hull2"], 0.18)
        k.matrix_world = polar(Y, cz, am + math.pi / N, R + 3.4)
        poly = [(-4.4, 1.6), (-4.4, 0.4), (2.2, -3.9), (4.6, -4.4), (5.2, -3.6), (4.0, 0.2), (4.0, 1.6)]
        bl = prism(c, "blade", poly, 2.0, 2.7, M["steel"] if i % 2 else M["hull2"], 0.14)
        bl.matrix_world = polar(Y, cz, am, ap - 0.2) @ Matrix.Rotation(0.13, 4, "Z")
    n = 11
    for i in range(n):
        t = i / (n - 1)
        rr = (R - 1.0) * (1 - 0.34 * t)
        y = Y + 8 + i * 3.6
        p = ngon(N, rr, math.pi / N + math.radians(7.5) * i)
        ring(c, "sr", p, [(0, 0.3), (0.3, 0), (2.2, 0), (2.2, 2.2), (0.3, 2.2), (0, 1.9)], M["dark"] if i % 2 else M["hull"], (0, y, cz))
        mm = [ad, a1, a1, a1, a2, a2, a2, a2, wh, wh, wh][i]
        for k in range(N):
            if (k % 3) == 0 or i > 8:
                a, b = Vector(p[k]) * 0.995, Vector(p[(k + 1) % N]) * 0.995
                a2_, b2_ = a * 0.97, b * 0.97
                v = [(a.x, 0.4, a.y), (b.x, 0.4, b.y), (b.x, 1.8, b.y), (a.x, 1.8, a.y), (a2_.x, 0.6, a2_.y), (b2_.x, 0.6, b2_.y), (b2_.x, 1.6, b2_.y), (a2_.x, 1.6, a2_.y)]
                mesh(c, "sl", v, [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7]], mm, 0, (0, y, cz))
    prism(c, "end", ngon(N, 8.4, 0, cz), Y + 49, Y + 49.1, mat("send", "#FFB07A", emit=2.6), 0)
    box(c, "walk", -5.2, 5.2, Y, Y + 46, -1.2, -0.1, M["hull2"], 0.15)
    for s in (-1, 1):
        prism(c, "cradle", [(s * 6, -4), (s * 19, -4), (s * 20, -1), (s * 18.6, 4.5), (s * 16.2, 5.6), (s * 11.5, -0.4), (s * 7, -1.2)], Y - 1.8, Y + 8.4, M["conc"], 0.35)
    light(c, "AREA", "glow", (0, Y - 1, cz), 4200, "#FF6A42", 16, (math.radians(-90), 0, 0))
    light(c, "POINT", "in", (0, Y + 16, cz), 5000, "#FF7A4A", 2)
    light(c, "POINT", "in2", (0, Y + 34, cz), 7000, "#FFC09A", 2)


# ---------------------------------------------------------------- render
def setup():
    s = bpy.context.scene
    for n in ("Cube", "Light", "Camera"):
        if n in bpy.data.objects:
            bpy.data.objects.remove(bpy.data.objects[n], do_unlink=True)
    s.render.engine = "CYCLES"
    s.cycles.device = "GPU"
    s.cycles.samples = 96
    s.cycles.use_denoising = True
    s.cycles.max_bounces = 6
    s.view_settings.view_transform = "AgX"
    s.view_settings.look = "AgX - Medium High Contrast"
    s.view_settings.exposure = 0.3
    w = s.world or bpy.data.worlds.new("W")
    s.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = hexc("#5A4B3E")
    bg.inputs[1].default_value = 0.12
    cam = bpy.data.objects.get("CAM") or bpy.data.objects.new("CAM", bpy.data.cameras.new("CAM"))
    if cam.name not in s.collection.objects:
        s.collection.objects.link(cam)
    cam.data.sensor_fit = "VERTICAL"
    cam.data.clip_end = 1000
    s.camera = cam


def shot(name, pos, at, fov=60, res=(1600, 900), samples=None):
    s = bpy.context.scene
    cam = s.camera
    cam.location = pos
    cam.rotation_euler = (Vector(at) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    cam.data.angle = math.radians(fov)
    s.render.resolution_x, s.render.resolution_y = res
    s.render.resolution_percentage = 100
    if samples:
        s.cycles.samples = samples
    s.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
    return s.render.filepath


def only(*names):
    for c in bpy.context.scene.collection.children:
        if c.name.startswith(("C1_", "C2_", "C3_", "ROOM", "FIG")):
            c.hide_render = c.hide_viewport = c.name not in names


def build_all():
    setup()
    mats()
    room()
    room_lights()
    f = coll("FIG")
    dummy(f, -4.2, 33, 0, 0.1)
    dummy(f, 5.4, 41, 0.12, -0.15)
    concept_deck()
    concept_breach()
    concept_shaft()
