"""Arena portal, the card gate ("The Deck"): the hero model. Live Blender only.

1 unit = 1 stud. x = Roblox x, y = into the chasm (Roblox -z), z = up. Origin = the middle of the threshold's front.
Each piece: shells -> boolean union -> cutters -> one-segment bevel -> weighted normals -> split by material role,
so every join is a real merged corner and every role exports as its own mesh (<Piece>_<role>).
Pieces: Gate (the standing frame), Leaf (one riffled card frame, reused at eight sizes), Card (a filled card: the fan,
the closed deck), Mini (the loose power cards), Brace (the prop on the side the gate leans to), Foot (the clamp foot).
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

ROOT = r"C:\Users\charl\Documents\GauntletGame\GlitchedGauntletGame"
DIR = os.path.join(ROOT, "art-source", "lobby", "ArenaPortal")
FBX = os.path.join(ROOT, "art-source", "lobby", "Exports")

W, H, LEAN = 16.5, 21.5, 12.0  # the opening
CUT = [1.5, 0.9, 2.6, 0.9]  # corner cuts: bottom left, bottom right, top right, top left
COLL = "GATE"

ROLES = {
    "hull": "#34363A",
    "hull2": "#4B4E54",
    "bone": "#D6D2C8",
    "steel": "#686A6E",
    "glow": "#FFB430",
    "ink": "#17181B",
}


def hexc(h):
    h = h.lstrip("#")
    c = [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    return [(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c] + [1]


def mat(role):
    n = "AP_" + role
    m = bpy.data.materials.get(n)
    if m:
        return m
    m = bpy.data.materials.new(n)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = hexc(ROLES[role])
    b.inputs["Roughness"].default_value = 0.6
    b.inputs["Specular IOR Level"].default_value = 0.2
    if role == "glow":
        b.inputs["Emission Color"].default_value = hexc(ROLES[role])
        b.inputs["Emission Strength"].default_value = 2.4
    return m


def coll():
    c = bpy.data.collections.get(COLL)
    if not c:
        c = bpy.data.collections.new(COLL)
        bpy.context.scene.collection.children.link(c)
    return c


# ---------------------------------------------------------------- outlines
def slant(w, h, lean=LEAN, cx=0, z0=0):
    s = h * math.tan(math.radians(lean))
    return [(cx - w / 2 - s / 2, z0), (cx + w / 2 - s / 2, z0), (cx + w / 2 + s / 2, z0 + h), (cx - w / 2 + s / 2, z0 + h)]


def cut(poly, r):
    n = len(poly)
    out = []
    for i in range(n):
        p0, p1, p2 = Vector(poly[i - 1]), Vector(poly[i]), Vector(poly[(i + 1) % n])
        q = r[i] if isinstance(r, (list, tuple)) else r
        a, b = p1 + (p0 - p1).normalized() * q, p1 + (p2 - p1).normalized() * q
        out += [(a.x, a.y), (b.x, b.y)]
    return out


def normals(poly, closed=True):
    n = len(poly)
    ns = []
    for i in range(n):
        p1 = Vector(poly[i])
        prev = Vector(poly[i - 1]) if closed or i else None
        nxt = Vector(poly[(i + 1) % n]) if closed or i < n - 1 else None
        a = (p1 - prev).normalized() if prev is not None else None
        b = (nxt - p1).normalized() if nxt is not None else None
        na = Vector((a.y, -a.x)) if a else None
        nb = Vector((b.y, -b.x)) if b else None
        if na is None:
            s = nb
        elif nb is None:
            s = na
        else:
            s = na + nb
            s = s / (1 + na.dot(nb))
        ns.append(s)
    return ns


def offset(poly, d):
    return [((Vector(p) + s * d).x, (Vector(p) + s * d).y) for p, s in zip(poly, normals(poly))]


# ---------------------------------------------------------------- shells
def obj(name, verts, faces, role):
    me = bpy.data.meshes.new(name)
    me.from_pydata([Vector(v) for v in verts], [], faces)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat(role))
    o = bpy.data.objects.new(name, me)
    coll().objects.link(o)
    return o


def loft(name, loops, role, closed=True, cap=False):
    n, k = len(loops[0]), len(loops)
    v = [p for lp in loops for p in lp]
    f = []
    for j in range(k if closed else k - 1):
        j2 = (j + 1) % k
        for i in range(n):
            i2 = (i + 1) % n
            f.append([j * n + i, j * n + i2, j2 * n + i2, j2 * n + i])
    if cap:
        f += [list(range(n)), list(range((k - 1) * n, k * n))[::-1]]
    return obj(name, v, f, role)


def ring(name, poly, prof, role):
    return loft(name, [[(x, y, z) for x, z in offset(poly, d)] for d, y in prof], role)


def prism(name, poly, y0, y1, role, taper=0):
    """a solid plate; taper > 0 pulls the front edge in"""
    a = offset(poly, -taper) if taper else poly
    return loft(name, [[(x, y0, z) for x, z in a], [(x, y1, z) for x, z in poly]], role, closed=False, cap=True)


def strip(name, path, prof, role, skew=0.0):
    """sweep a closed profile [(offset, y)] along an open path; the ends are cut at an angle (skew)"""
    ns = normals(path, closed=False)
    loops = []
    last = len(path) - 1
    for i, (p, s) in enumerate(zip(path, ns)):
        t = Vector((0, 0))
        if i == 0:
            t = (Vector(path[0]) - Vector(path[1])).normalized()
        elif i == last:
            t = (Vector(path[last]) - Vector(path[last - 1])).normalized()
        dmin = min(d for d, _ in prof)
        lp = []
        for d, y in prof:
            q = Vector(p) + s * d + t * (skew * (d - dmin))
            lp.append((q.x, y, q.y))
        loops.append(lp)
    return loft(name, loops, role, closed=False, cap=True)


def hexbolt(name, x, z, y0, y1, r, role):
    p = [(x + math.cos(math.pi / 3 * i + 0.3) * r, z + math.sin(math.pi / 3 * i + 0.3) * r) for i in range(6)]
    return prism(name, p, y0, y1, role, r * 0.22)


# ---------------------------------------------------------------- the piece: union, cut, bevel, split
def apply(o):
    bpy.context.view_layer.objects.active = o
    for x in bpy.context.selected_objects:
        x.select_set(False)
    o.select_set(True)
    for m in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def join(objs):
    for x in bpy.context.selected_objects:
        x.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    return objs[0]


def union(objs):
    """one solid from overlapping shells (exact, materials kept)"""
    base = objs[0]
    for o in objs[1:]:
        m = base.modifiers.new("u", "BOOLEAN")
        m.operation = "UNION"
        m.solver = "MANIFOLD"
        m.object = o
        if hasattr(m, "material_mode"):
            m.material_mode = "TRANSFER"
        apply(base)
        bpy.data.objects.remove(o, do_unlink=True)
    return base


def carve(base, cutters):
    for c in cutters:
        m = base.modifiers.new("c", "BOOLEAN")
        m.operation = "DIFFERENCE"
        m.solver = "MANIFOLD"
        m.object = c
        if hasattr(m, "material_mode"):
            m.material_mode = "TRANSFER"
        apply(base)
        bpy.data.objects.remove(c, do_unlink=True)
    return base


def clean(o):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.002)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.004)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(1), verts=bm.verts, edges=bm.edges, delimit={"MATERIAL"})
    bm.to_mesh(o.data)
    bm.free()


def finish(o, name, bevel, extra=(), merge=None):
    clean(o)
    shells, nonman = check(o)
    if bevel:
        b = o.modifiers.new("bevel", "BEVEL")
        b.width = bevel
        b.segments = 1
        b.limit_method = "ANGLE"
        b.angle_limit = math.radians(28)
        b.use_clamp_overlap = True
        b.harden_normals = False
        apply(o)
    for e in extra:
        if e.modifiers:
            apply(e)
    o = join([o] + list(extra))
    for p in o.data.polygons:
        p.use_smooth = False
    o.name = name
    if merge:  # fewer moving parts: a small role takes a bigger one's material
        for a, b in merge.items():
            ia = next((i for i, m in enumerate(o.data.materials) if m.name == "AP_" + a), None)
            ib = next((i for i, m in enumerate(o.data.materials) if m.name == "AP_" + b), None)
            for p in o.data.polygons:
                if p.material_index == ia:
                    p.material_index = ib
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    # split by role
    for x in bpy.context.selected_objects:
        x.select_set(False)
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="MATERIAL")
    bpy.ops.object.mode_set(mode="OBJECT")
    out = {}
    for x in list(bpy.context.selected_objects):
        if not x.data.polygons:
            bpy.data.objects.remove(x, do_unlink=True)
            continue
        mt = x.data.materials[x.data.polygons[0].material_index]
        role = mt.name.replace("AP_", "")
        x.data.materials.clear()
        x.data.materials.append(mt)
        x.name = x.data.name = f"{name}_{role}"
        out[role] = sum(len(p.vertices) - 2 for p in x.data.polygons)
    return {"piece": name, "tris": tris, "shells": shells, "nonmanifold": nonman, "roles": out}


def check(o):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    non = sum(1 for e in bm.edges if not e.is_manifold)
    seen, shells = set(), 0
    for v in bm.verts:
        if v in seen:
            continue
        shells += 1
        st = [v]
        seen.add(v)
        while st:
            a = st.pop()
            for e in a.link_edges:
                w = e.other_vert(a)
                if w not in seen:
                    seen.add(w)
                    st.append(w)
    bm.free()
    return shells, non


# ---------------------------------------------------------------- pieces
def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def at(p, q, d):
    v = (Vector(q) - Vector(p)).normalized() * d
    return (p[0] + v.x, p[1] + v.y)


def gate():
    p = cut(slant(W, H), CUT)
    # the frame: a thick outer band, a step down to an inner collar, a light channel between, a deep reveal
    prof = [
        (0.0, 1.5), (0.55, 0.95), (1.05, 0.95), (1.05, 1.35), (1.4, 1.35), (1.4, 0.35), (1.75, 0.0), (3.3, 0.0), (3.85, 0.55),
        (3.85, 4.6), (3.3, 5.2), (0.6, 5.2), (0.0, 4.6), (0.0, 3.55), (0.28, 3.35), (0.28, 2.95), (0.0, 2.75),
    ]
    body = ring("g_body", p, prof, "hull")
    parts = [body]
    # a light step that frames the outside: the bone lip the owner's lobby trims use
    parts.append(ring("g_lip", p, [(1.62, 0.3), (1.62, -0.22), (1.85, -0.42), (2.25, -0.42), (2.48, -0.22), (2.48, 0.3)], "bone"))
    # corner armour: wraps front, outside and back, ends cut at an angle
    prof_cap = [(1.9, -0.55), (3.55, -0.55), (4.25, 0.15), (4.25, 5.05), (3.6, 5.6), (1.9, 5.6)]
    reach = [(4.2, 5.2), (3.4, 4.2), (5.6, 6.8), (3.6, 3.4)]  # along the edge before / after each corner
    for k in range(4):
        a, b = p[2 * k], p[2 * k + 1]
        prv, nxt = p[2 * k - 1], p[(2 * k + 2) % 8]
        path = [at(a, prv, reach[k][0]), a, b, at(b, nxt, reach[k][1])]
        parts.append(strip("g_cap", path, prof_cap, "steel", -0.45))
    # side clamps half way up, so the long sides read as plates bolted together
    for (i, j, t) in ((3, 4, 0.50), (3, 4, 0.27), (7, 0, 0.30), (7, 0, 0.56)):
        a, b = p[i], p[(j) % 8]
        c = lerp(a, b, t)
        parts.append(strip("g_clamp", [at(c, a, 0.8), at(c, b, 0.8)], [(1.95, -0.5), (3.5, -0.5), (4.12, 0.12), (4.12, 5.0), (3.5, 5.5), (1.95, 5.5)], "hull2", -0.1))
    body = union(parts)
    cutters = []
    # recessed panels in the outer band between the clamps and the caps
    seg = [(3, 4, 0.34, 0.43), (3, 4, 0.57, 0.64), (7, 0, 0.21, 0.24), (7, 0, 0.375, 0.485), (7, 0, 0.635, 0.72), (5, 6, 0.50, 0.62)]
    for i, j, t0, t1 in seg:
        a, b = p[i], p[j]
        c0, c1 = lerp(a, b, t0), lerp(a, b, t1)
        cutters.append(strip("c_pan", [c0, c1], [(2.72, -1.0), (3.28, -1.0), (3.28, 0.26), (2.72, 0.26)], "ink", 0.6))
    # vent slots through the outer faces
    for i, j, t0, n in ((3, 4, 0.33, 4), (7, 0, 0.37, 4)):
        a, b = p[i], p[j]
        for s in range(n):
            c0 = lerp(a, b, t0 + s * 0.031)
            c1 = lerp(a, b, t0 + s * 0.031 + 0.015)
            cutters.append(strip("c_vent", [c0, c1], [(3.5, 1.5), (4.6, 1.5), (4.6, 4.0), (3.5, 4.0)], "ink", 0))
    # a groove round each corner cap, following it
    for k in range(4):
        a, b = p[2 * k], p[2 * k + 1]
        prv, nxt = p[2 * k - 1], p[(2 * k + 2) % 8]
        cutters.append(strip("c_notch", [at(a, prv, reach[k][0] * 0.5), a, b, at(b, nxt, reach[k][1] * 0.5)], [(2.6, -1.2), (3.05, -1.2), (3.05, -0.37), (2.6, -0.37)], "ink", 0.6))
    body = carve(body, cutters)
    # the lights sit inside their channels (a 0.06 shadow gap all round)
    ex = [
        ring("g_glow", p, [(1.11, 1.36), (1.11, 1.12), (1.17, 1.06), (1.28, 1.06), (1.34, 1.12), (1.34, 1.36)], "glow"),
        ring("g_glow2", p, [(0.29, 3.29), (0.16, 3.22), (0.16, 3.08), (0.29, 3.01)], "glow"),
    ]
    for k in range(4):
        a, b = p[2 * k], p[2 * k + 1]
        prv, nxt = p[2 * k - 1], p[(2 * k + 2) % 8]
        for c, d, rr in ((a, prv, reach[k][0]), (b, nxt, reach[k][1])):
            q = at(c, d, rr * 0.8)
            n = Vector((-(Vector(d) - Vector(c)).normalized().y, (Vector(d) - Vector(c)).normalized().x))
            mid = Vector(((W / 2) * 0, H / 2))
            if (Vector(q) - mid).dot(n) < 0:
                n = -n
            s = Vector(q) + n * 2.82
            ex.append(hexbolt("g_bolt", s.x, s.y, -0.78, -0.4, 0.3, "hull2"))
    return finish(body, "Gate", 0.075, ex)


def leaf():
    p = cut(slant(W, H), CUT)
    prof = [(0.0, 0.45), (0.35, 0.0), (1.75, 0.0), (2.3, 0.55), (2.3, 1.35), (1.85, 1.8), (0.3, 1.8), (0.0, 1.5), (0.0, 1.2), (0.2, 1.05), (0.2, 0.75), (0.0, 0.62)]
    parts = [ring("l_body", p, prof, "hull")]
    cap = [(1.2, -0.2), (2.05, -0.2), (2.55, 0.3), (2.55, 1.6), (2.1, 2.0), (1.2, 2.0)]
    for k in range(4):
        a, b = p[2 * k], p[2 * k + 1]
        prv, nxt = p[2 * k - 1], p[(2 * k + 2) % 8]
        r = 2.6 if k == 2 else 1.7
        parts.append(strip("l_cap", [at(a, prv, r), a, b, at(b, nxt, r)], cap, "hull2", -0.4))
    body = union(parts)
    cutters = []
    for i, j in ((3, 4), (7, 0), (5, 6)):
        a, b = p[i], p[j]
        for t0, t1 in ((0.3, 0.47), (0.53, 0.7)):
            cutters.append(strip("lc", [lerp(a, b, t0), lerp(a, b, t1)], [(1.15, -1), (1.6, -1), (1.6, 0.14), (1.15, 0.14)], "ink", 0.5))
    # the light faces you: a line in a groove on the front, and one in the reveal
    cutters.append(ring("lg", p, [(0.5, -0.3), (0.5, 0.2), (0.92, 0.2), (0.92, -0.3)], "ink"))
    body = carve(body, cutters)
    ex = [
        ring("l_glow", p, [(0.21, 1.02), (0.06, 0.96), (0.06, 0.84), (0.21, 0.78)], "glow"),
        ring("l_glow2", p, [(0.56, 0.21), (0.56, 0.08), (0.62, 0.03), (0.8, 0.03), (0.86, 0.08), (0.86, 0.21)], "glow"),
    ]
    return finish(body, "Leaf", 0, ex, {"ink": "hull"})  # eight of them: its chamfers are in the profile, no bevel on top


def card():
    """a filled card, the opening's own outline"""
    raw = offset(slant(W, H), -1.5)
    q = cut(raw, [0.9, 0.5, 1.5, 0.5])  # the inner outline: offsets go outward from it
    body = ring("k_rim", q, [(0.0, 0.35), (0.3, 0.0), (1.2, 0.0), (1.5, 0.3), (1.5, 1.1), (1.2, 1.4), (0.0, 1.4)], "hull2")
    panel = prism("k_panel", offset(q, 0.4), 0.42, 1.31, "hull")
    body = union([body, panel])
    parts = [body]
    o15 = offset(q, 1.5)
    cap = [(-0.95, -0.2), (-0.1, -0.2), (0.28, 0.18), (0.28, 1.2), (-0.1, 1.58), (-0.95, 1.58)]
    for k in range(4):
        a, b = o15[2 * k], o15[2 * k + 1]
        prv, nxt = o15[2 * k - 1], o15[(2 * k + 2) % 8]
        rr = 3.0 if k == 2 else 1.8
        parts.append(strip("k_cap", [at(a, prv, rr), a, b, at(b, nxt, rr)], cap, "steel", -0.35))
    # the Draft mark: two slanted cards, one behind the other, raised from the panel
    back = cut(slant(5.0, 7.6, LEAN, 1.2, 8.1), [0.5, 0.35, 1.1, 0.35])
    front = cut(slant(5.0, 7.6, LEAN, -1.0, 6.1), [0.5, 0.35, 1.1, 0.35])
    parts.append(prism("k_mark1", back, 0.24, 0.8, "hull2", 0.12))
    parts.append(prism("k_mark2", front, 0.1, 0.8, "bone", 0.12))
    body = union(parts)
    gq = cut(offset(slant(W, H), -2.7), [0.6, 0.4, 1.2, 0.4])
    cutters = [prism("kc_mark", cut(slant(2.6, 4.9, LEAN, -1.0, 7.45), [0.3, 0.2, 0.6, 0.2]), -0.5, 0.3, "ink")]
    # the light groove and two pip rows at opposite corners, like a card's index
    cutters.append(ring("kc_groove", gq, [(0, -0.2), (0, 0.6), (0.34, 0.6), (0.34, -0.2)], "ink"))
    s = math.tan(math.radians(LEAN))
    for j in range(3):
        for (x0, z0, d) in ((-4.0, 16.4, -1), (4.0, 4.0, 1)):
            z = z0 + d * j * 1.25
            x = x0 + (z - H / 2) * s
            cutters.append(prism("kc_pip", cut(slant(0.95, 0.8, LEAN, x, z), 0.16), -0.5, 0.56, "ink"))
    body = carve(body, cutters)
    ex = [ring("k_glow", offset(gq, 0.06), [(0, 0.62), (0, 0.4), (0.05, 0.36), (0.17, 0.36), (0.22, 0.4), (0.22, 0.62)], "glow")]
    return finish(body, "Card", 0.06, ex)


def mini():
    """a loose power card, 2.4 x 3.2, seen close: a bone rim, an ink face the icon sits on, a thin light edge"""
    q = cut(slant(1.75, 2.55, LEAN, 0, -1.275), [0.12, 0.08, 0.3, 0.08])
    body = ring("m_rim", q, [(0.0, 0.02), (0.06, -0.04), (0.24, -0.04), (0.3, 0.02), (0.3, 0.2), (0.24, 0.26), (0.06, 0.26), (0.0, 0.2)], "bone")
    panel = prism("m_panel", offset(q, 0.1), 0.035, 0.185, "ink")
    body = union([body, panel])
    ex = [ring("m_glow", offset(q, 0.3), [(-0.02, 0.07), (0.05, 0.09), (0.05, 0.13), (-0.02, 0.15)], "glow")]
    return finish(body, "Mini", 0.025, ex)


def foot():
    """the clamp foot: one each side, let into the platform, holding the frame's lower corner"""
    res = []
    # left: a low wedge that hugs the leaning side from outside
    s = math.tan(math.radians(LEAN))
    xl = -W / 2 - H * s / 2  # the opening's bottom left corner
    q = [(xl - 8.6, -0.6), (xl - 2.7, -0.6), (xl - 2.7 + 4.6 * s, 4.6), (xl - 4.9 + 5.8 * s, 5.8), (xl - 6.4, 4.4), (xl - 8.6, 1.1)]
    a = prism("f_main", q, -1.5, 6.4, "bone")
    b = prism("f_step", [(xl - 10.2, -1.2), (xl - 2.2, -1.2), (xl - 2.2, 0.4), (xl - 2.8, 0.9), (xl - 9.4, 0.9), (xl - 10.2, 0.3)], -2.6, 7.4, "hull")
    body = union([a, b])
    cs = [prism("fc", [(xl - 7.0, 1.7), (xl - 4.6, 1.7), (xl - 3.8, 3.9), (xl - 5.4, 3.9)], -2.4, -1.15, "ink")]
    for i in range(3):
        cs.append(prism("fc", [(xl - 9.4 + i * 1.5, 0.05), (xl - 8.5 + i * 1.5, 0.05), (xl - 8.35 + i * 1.5, 0.5), (xl - 9.25 + i * 1.5, 0.5)], -3.2, -2.35, "ink"))
    body = carve(body, cs)
    ex = [hexbolt("fb", xl - 3.7, 1.7, -1.8, -1.4, 0.34, "steel"), hexbolt("fb", xl - 3.3, 3.6, -1.8, -1.4, 0.34, "steel")]
    res.append(finish(body, "FootL", 0.12, ex))
    xr = W / 2 - H * s / 2  # bottom right corner
    q = [(xr + 2.7, -0.6), (xr + 9.4, -0.6), (xr + 9.4, 1.2), (xr + 8.0, 2.6), (xr + 5.2 + 3.4 * s, 3.4), (xr + 2.7 + 3.4 * s, 3.4)]
    a = prism("f_main", q, -1.5, 6.4, "bone")
    b = prism("f_step", [(xr + 2.2, -1.2), (xr + 14.4, -1.2), (xr + 14.4, 0.3), (xr + 13.6, 0.9), (xr + 2.8, 0.9), (xr + 2.2, 0.4)], -2.6, 7.4, "hull")
    body = union([a, b])
    cs = []
    for i in range(3):
        cs.append(prism("fc", [(xr + 8.7 + i * 1.5, 0.05), (xr + 9.6 + i * 1.5, 0.05), (xr + 9.75 + i * 1.5, 0.5), (xr + 8.85 + i * 1.5, 0.5)], -3.2, -2.35, "ink"))
    cs.append(prism("fc", [(xr + 4.2, 1.4), (xr + 7.6, 1.4), (xr + 6.9, 2.5), (xr + 4.5, 2.5)], -2.4, -1.2, "ink"))
    body = carve(body, cs)
    res.append(finish(body, "FootR", 0.12, []))
    # the prop: from the right foot's outer end up to the frame's leaning side
    zt = 11.6
    xt = xr + zt * s + 3.7
    d = Vector((xt - (xr + 11.6), zt - 0.4)).normalized()
    n = Vector((d.y, -d.x))
    base, top = Vector((xr + 11.6, 0.3)), Vector((xt + 0.2, zt))
    def bar(w0, w1, y0, y1, role, a0=0.0, a1=1.0):
        A, B = base + (top - base) * a0, base + (top - base) * a1
        return prism("b", [tuple(A - n * w0), tuple(A + n * w0), tuple(B + n * w1), tuple(B - n * w1)], y0, y1, role)
    core = bar(1.0, 0.85, 1.2, 4.0, "hull2")
    parts = [core]
    parts.append(bar(1.35, 1.2, 0.8, 4.4, "steel", 0.08, 0.24))
    parts.append(bar(1.25, 1.15, 0.8, 4.4, "steel", 0.62, 0.76))
    parts.append(prism("shoe", [(xr + 9.8, 0.6), (xr + 13.4, 0.6), (xr + 13.4, 1.6), (xr + 12.7, 2.5), (xr + 10.8, 2.5), (xr + 9.8, 1.6)], 0.5, 4.7, "hull"))
    ht = Vector((xt, zt))
    parts.append(prism("head", [(ht.x - 0.9, ht.y - 2.6), (ht.x + 1.2, ht.y - 1.7), (ht.x + 1.7, ht.y + 0.1), (ht.x + 1.2, ht.y + 1.5), (ht.x + 0.1, ht.y + 2.6)], 0.5, 4.7, "hull"))
    body = union(parts)
    cs = [bar(0.42, 0.36, 0.0, 1.45, "ink", 0.3, 0.56)]
    body = carve(body, cs)
    ex = [hexbolt("bb", xr + 11.6, 1.5, 0.2, 0.7, 0.42, "steel"), hexbolt("bb", ht.x + 0.7, ht.y + 0.1, 0.2, 0.7, 0.42, "steel")]
    res.append(finish(body, "Brace", 0.09, ex))
    return res


def wipe():
    c = coll()
    for o in list(c.objects):
        bpy.data.objects.remove(o, do_unlink=True)


def build():
    wipe()
    r = [gate(), leaf(), card(), mini()] + foot()
    return r


def export(names=None):
    """one FBX for the whole kit: every <Piece>_<role> mesh about the piece's own origin"""
    for x in bpy.context.selected_objects:
        x.select_set(False)
    for o in coll().objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = coll().objects[0]
    path = os.path.join(FBX, "ArenaPortal.fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, apply_scale_options="FBX_SCALE_UNITS", bake_anim=False)
    return path
