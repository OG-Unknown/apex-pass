"""
Apex Pass V11 — Organic Old-Growth Pacific Northwest Douglas Fir & Red Cedar Builder
Replaces pointy paper-cone trees with irregular, gnarled, richly-layered conifer silhouettes:
  - Slight organic trunk lean + root flare buttress at z=0
  - Bare dead lower branch stubs (authentic Douglas fir look!)
  - Irregular drooping curved primary branches with crossed multi-plane real needle-spray clusters
  - NO flat triangular spire cards sticking straight up! Rounded ragged conifer crown tip
  - Deep baked 3D Crown AO (COLOR_0) from inner dark core (0.14) to sunlit outer tips (1.0)
"""
import bpy, bmesh, math, random, os
from mathutils import Vector, Matrix, Euler

OUT_DIR = "/home/antigravity/apex_pass/assets/models_v11"
os.makedirs(OUT_DIR, exist_ok=True)
BARK_TEX = "/home/antigravity/apex_pass/assets/textures_v11/knotted_pine_bark_diffuse.jpg"
BARK_NOR = "/home/antigravity/apex_pass/assets/textures_v11/knotted_pine_bark_nor_gl.jpg"
BOUGH_TEX = "/home/antigravity/apex_pass/assets/textures_v2/ph_fir_bough_clean.png"

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def make_bark_mat():
    mat = bpy.data.materials.new("Bark")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    img = bpy.data.images.load(BARK_TEX, check_existing=True)
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img
    nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.85
    return mat

def make_foliage_mat():
    mat = bpy.data.materials.new("Foliage")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    img = bpy.data.images.load(BOUGH_TEX, check_existing=True)
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img
    nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tn.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.6
    return mat

def add_tube(bm, pts, radii, segs=8):
    rings = []
    uvl = bm.loops.layers.uv.verify()
    cum = 0.0
    for i, (pt, rad) in enumerate(zip(pts, radii)):
        if i > 0:
            cum += (pt - pts[i-1]).length
        if i < len(pts) - 1:
            fwd = (pts[i+1] - pt).normalized()
        else:
            fwd = (pt - pts[i-1]).normalized()
        ref = Vector((1, 0, 0)) if abs(fwd.x) < 0.8 else Vector((0, 1, 0))
        u = fwd.cross(ref).normalized()
        v = fwd.cross(u).normalized()
        ring = []
        for k in range(segs):
            a = 2.0 * math.pi * k / segs
            co = pt + (u * math.cos(a) + v * math.sin(a)) * rad
            ring.append(bm.verts.new(co))
        rings.append((ring, cum))
    for i in range(len(rings) - 1):
        r0, y0 = rings[i]
        r1, y1 = rings[i+1]
        for k in range(segs):
            k2 = (k + 1) % segs
            try:
                f = bm.faces.new([r0[k], r0[k2], r1[k2], r1[k]])
                u0, u1 = k / segs, (k + 1) / segs
                uvs = [(u0, y0 * 0.45), (u1, y0 * 0.45), (u1, y1 * 0.45), (u0, y1 * 0.45)]
                for loop, uv in zip(f.loops, uvs):
                    loop[uvl].uv = uv
            except ValueError:
                pass

def add_curved_bough_card(bm, uvl, col_l, origin, forward, right, up, length, width, droop, ao_base, ao_tip):
    """Adds a gently arched, V-folded 3D real needle spray card (2x3 grid) — NO flat stiff rectangles!"""
    rows = 3
    cols = 2
    grid = []
    for r in range(rows + 1):
        t = r / rows
        row_v = []
        arch_z = math.sin(t * math.pi) * (length * 0.08) - (t * t) * droop
        center = origin + forward * (length * t) + up * arch_z
        w_cur = width * (0.68 + 0.36 * math.sin(t * math.pi * 0.85))
        for c in range(cols + 1):
            s = (c / cols) * 2.0 - 1.0  # -1..1
            vfold = abs(s) * width * 0.14
            pos = center + right * (s * w_cur * 0.5) - up * vfold
            v = bm.verts.new(pos)
            # UV: V=1 base near trunk? In ph_fir_bough_clean.png stem is at bottom (V=0) -> tip at top (V=1)
            row_v.append((v, (c / cols, t), ao_base + (ao_tip - ao_base) * (0.35 * abs(s) + 0.65 * t)))
        grid.append(row_v)
    for r in range(rows):
        for c in range(cols):
            p00 = grid[r][c]
            p10 = grid[r][c+1]
            p11 = grid[r+1][c+1]
            p01 = grid[r+1][c]
            try:
                f = bm.faces.new([p00[0], p10[0], p11[0], p01[0]])
                for loop, data in zip(f.loops, [p00, p10, p11, p01]):
                    loop[uvl].uv = data[1]
                    a = max(0.14, min(1.0, data[2]))
                    loop[col_l] = (a, a, a, 1.0)
            except ValueError:
                pass

def build_conifer(out_file, seed, height, base_rad, max_spread, tiers, bare_frac, raggedness):
    clear_scene()
    rng = random.Random(seed)
    bm_bark = bmesh.new()
    bm_fol = bmesh.new()
    uvl_f = bm_fol.loops.layers.uv.new("UVMap")
    col_l = bm_fol.loops.layers.color.new("COLOR_0")

    # 1. Curved gnarled trunk with flared buttress root base
    segs_y = 14
    trunk_pts = []
    trunk_rads = []
    lean_x = rng.uniform(-0.45, 0.45)
    lean_y = rng.uniform(-0.45, 0.45)
    for i in range(segs_y + 1):
        t = i / segs_y
        z = t * height
        wob_x = lean_x * t * t + math.sin(t * 5.1 + seed) * 0.14 * t
        wob_y = lean_y * t * t + math.cos(t * 4.3 + seed * 1.7) * 0.14 * t
        flare = 1.48 if i == 0 else (1.18 if i == 1 else 1.0)
        rad = base_rad * ((1.0 - t * 0.90) ** 1.15) * flare
        trunk_pts.append(Vector((wob_x, wob_y, z)))
        trunk_rads.append(max(0.035, rad))
    add_tube(bm_bark, trunk_pts, trunk_rads, segs=9)

    def trunk_at(h_frac):
        idx_f = min(segs_y - 0.001, max(0.0, h_frac * segs_y))
        i0 = int(idx_f); frac = idx_f - i0
        return trunk_pts[i0].lerp(trunk_pts[i0+1], frac)

    # 2. Stubby bare dead lower branches (authentic Douglas fir trait!)
    for _ in range(rng.randint(5, 8)):
        hf = rng.uniform(0.11, bare_frac - 0.02)
        orig = trunk_at(hf)
        ang = rng.uniform(0, math.tau)
        d = Vector((math.cos(ang), math.sin(ang), rng.uniform(-0.28, -0.04))).normalized()
        ln = rng.uniform(0.9, 2.1)
        pts = [orig, orig + d * (ln * 0.55) + Vector((0, 0, -0.12)), orig + d * ln + Vector((0, 0, -0.26))]
        add_tube(bm_bark, pts, [0.065, 0.038, 0.016], segs=5)

    # 3. Rich irregular drooping whorls of curved branch arms + crossed needle-spray clusters
    golden_angle = 2.39996
    ang_acc = rng.uniform(0, math.tau)
    for ti in range(tiers):
        tf = ti / max(1, tiers - 1)  # 0 = lower canopy, 1 = top crown
        hf = bare_frac + tf * (0.97 - bare_frac)
        orig = trunk_at(hf)
        # Organic ragged envelope (wider lower-mid, rounded natural taper near top)
        env = math.pow(1.0 - tf * 0.88, 0.72) * (0.76 + 0.42 * rng.random() * raggedness + 0.24 * math.sin(tf * 3.1 + 0.3))
        b_len = max(0.85, max_spread * env)
        n_branches = 6 if tf < 0.35 else (5 if tf < 0.72 else 4)
        for bi in range(n_branches):
            if rng.random() < 0.14 * raggedness and tf < 0.85:
                continue  # occasional natural sky gap!
            ang_acc += golden_angle + rng.uniform(-0.36, 0.36)
            bl = b_len * rng.uniform(0.76, 1.24)
            # Lower branches droop heavier, upper branches lift slightly
            pitch = -0.34 + tf * 0.58 + rng.uniform(-0.14, 0.14)
            fwd = Vector((math.cos(ang_acc), math.sin(ang_acc), pitch)).normalized()
            side = fwd.cross(Vector((0, 0, 1))).normalized()
            up = side.cross(fwd).normalized()
            # Wooden branch arm (only visible inside lower/mid canopy)
            if bl > 1.8 and bi % 2 == 0:
                p0 = orig
                p1 = orig + fwd * (bl * 0.48) - Vector((0, 0, 0.22 * (1.0 - tf)))
                p2 = orig + fwd * (bl * 0.88) - Vector((0, 0, 0.36 * (1.0 - tf)))
                add_tube(bm_bark, [p0, p1, p2], [0.075 * (1.0 - tf * 0.5), 0.042, 0.015], segs=5)
            # Primary drooping needle spray + crossed lateral sprays (eliminates flat paper look!)
            ao_b = 0.16 + 0.30 * tf
            ao_t = 0.74 + 0.26 * tf
            add_curved_bough_card(
                bm_fol, uvl_f, col_l,
                orig + fwd * 0.25, fwd, side, up,
                bl * 1.05, bl * 0.76, droop=bl * (0.28 - 0.14 * tf), ao_base=ao_b, ao_tip=ao_t
            )
            # Tilted side-fan sub-spray for rich 3D volume from EVERY angle
            for sgn in (-1.0, 1.0):
                tilt_fwd = (fwd + side * (sgn * 0.38) - Vector((0, 0, 0.12))).normalized()
                tilt_side = tilt_fwd.cross(Vector((0, 0, 1))).normalized()
                tilt_up = tilt_side.cross(tilt_fwd).normalized()
                add_curved_bough_card(
                    bm_fol, uvl_f, col_l,
                    orig + fwd * (bl * 0.34), tilt_fwd, tilt_side, tilt_up,
                    bl * 0.72, bl * 0.58, droop=bl * 0.20, ao_base=ao_b * 1.15, ao_tip=ao_t
                )

    # 4. Rounded ragged apex tuft (NO sharp paper triangle cone!)
    top_p = trunk_pts[-1] - Vector((0, 0, 1.15))
    for k in range(5):
        a = k * (math.tau / 5.0) + rng.uniform(-0.2, 0.2)
        fwd = Vector((math.cos(a) * 0.55, math.sin(a) * 0.55, 0.84)).normalized()
        side = fwd.cross(Vector((0, 0, 1))).normalized()
        up = side.cross(fwd).normalized()
        add_curved_bough_card(bm_fol, uvl_f, col_l, top_p, fwd, side, up, 1.85, 1.25, droop=0.14, ao_base=0.58, ao_tip=0.98)

    # Create objects
    bark_mat = make_bark_mat()
    fol_mat = make_foliage_mat()

    m_bark = bpy.data.meshes.new("Trunk"); bm_bark.to_mesh(m_bark); bm_bark.free()
    o_bark = bpy.data.objects.new("Trunk", m_bark); o_bark.data.materials.append(bark_mat)
    for p in o_bark.data.polygons: p.use_smooth = True
    bpy.context.scene.collection.objects.link(o_bark)

    m_fol = bpy.data.meshes.new("Foliage"); bm_fol.to_mesh(m_fol); bm_fol.free()
    o_fol = bpy.data.objects.new("Foliage", m_fol); o_fol.data.materials.append(fol_mat)
    for p in o_fol.data.polygons: p.use_smooth = True
    bpy.context.scene.collection.objects.link(o_fol)

    out_path = os.path.join(OUT_DIR, out_file)
    bpy.ops.export_scene.gltf(filepath=out_path, export_format='GLB', export_apply=True)
    print("EXPORTED", out_path, os.path.getsize(out_path) // 1024, "KB")

build_conifer("cinema_fir_v11_a.glb", seed=101, height=24.5, base_rad=0.46, max_spread=5.1, tiers=22, bare_frac=0.22, raggedness=1.0)
build_conifer("cinema_fir_v11_b.glb", seed=207, height=20.0, base_rad=0.38, max_spread=4.4, tiers=19, bare_frac=0.20, raggedness=1.15)
build_conifer("cinema_fir_v11_c.glb", seed=319, height=16.5, base_rad=0.34, max_spread=4.8, tiers=17, bare_frac=0.14, raggedness=1.25)
