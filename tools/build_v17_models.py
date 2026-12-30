"""
Apex Pass V17 — Game-Ready Real-Time 3D Asset Builder (Blender 4.0.2)
Exports lean, crisp, high-detail GLBs for BOTH Ultra Vulkan & Mobile 4GB RAM parity:
  - fir_v17_a.glb / _b.glb / _c.glb: V6.2 Douglas Fir silhouette & J-curve boughs clothed
    in curved V-folded 3D sprig shells using our freshly baked V6.2 PBR sprig atlas!
    Separate 'Trunk' and 'Foliage' objects with baked vertex AO in COLOR_0!
  - rock_v17_a.glb / _b.glb / _c.glb + scree_cluster_v17.glb: angular fractured granite
    boulders & small roadside scree chip clusters (NO smooth potato blobs!)
  - fern_sword_v17.glb, fern_lady_v17.glb, fern_deer_v17.glb, shrub_salal_v17.glb,
    grass_fescue_v17.glb, grass_sedge_v17.glb: curved multi-segment 3D botanical clumps!
"""
import os, math, time
import numpy as np
import bpy
from mathutils import Vector

OUT_DIR = "/home/antigravity/apex_pass_export/assets/models_v17"
TEX_DIR = "/home/antigravity/apex_pass_export/assets/textures_v17"
BARK_DIFF = "/home/antigravity/apex_pass_export/assets/textures_v11/knotted_pine_bark_diffuse.jpg"
SPRIG_ALB = os.path.join(TEX_DIR, "fir_sprig_v17_albedo.png")
FERN_ALB = os.path.join(TEX_DIR, "ferns_v17_atlas.png")
GRASS_ALB = os.path.join(TEX_DIR, "grass_v17_atlas.png")
ROCK_DIFF = "/home/antigravity/apex_pass_export/assets/textures_v10/mossy_rock_diffuse.jpg"

os.makedirs(OUT_DIR, exist_ok=True)


def _ortho_basis(t):
    t = t / (np.linalg.norm(t) + 1e-9)
    ref = np.array([0.0, 0.0, 1.0], dtype=np.float32) if abs(t[2]) < 0.92 else np.array([1.0, 0.0, 0.0], dtype=np.float32)
    u = np.cross(t, ref); u /= (np.linalg.norm(u) + 1e-9)
    v = np.cross(t, u)
    return t, u, v


class MeshBuilder:
    def __init__(self):
        self.v = []; self.f = []; self.uv = []; self.c = []; self.off = 0

    def add(self, verts, faces, uvs=None, cols=None):
        nv = len(verts)
        if nv == 0 or len(faces) == 0: return
        self.v.append(np.asarray(verts, dtype=np.float32))
        self.f.append(np.asarray(faces, dtype=np.int32) + self.off)
        self.uv.append(np.zeros((nv, 2), dtype=np.float32) if uvs is None else np.asarray(uvs, dtype=np.float32))
        self.c.append(np.ones((nv, 4), dtype=np.float32) if cols is None else np.asarray(cols, dtype=np.float32))
        self.off += nv

    def to_object(self, name, material, smooth=True):
        verts = np.vstack(self.v); faces = np.vstack(self.f)
        uvs = np.vstack(self.uv); cols = np.vstack(self.c)
        mesh = bpy.data.meshes.new(name + "_Mesh")
        mesh.vertices.add(len(verts)); mesh.vertices.foreach_set("co", verts.ravel())
        nl = len(faces) * 3
        mesh.loops.add(nl); mesh.loops.foreach_set("vertex_index", faces.ravel())
        mesh.polygons.add(len(faces))
        mesh.polygons.foreach_set("loop_start", np.arange(0, nl, 3, dtype=np.int32))
        mesh.polygons.foreach_set("loop_total", np.full(len(faces), 3, dtype=np.int32))
        mesh.polygons.foreach_set("use_smooth", np.full(len(faces), smooth, dtype=bool))
        uvl = mesh.uv_layers.new(name="UVMap")
        uvl.data.foreach_set("uv", uvs[faces.ravel()].ravel())
        ca = mesh.color_attributes.new(name="Color", type='FLOAT_COLOR', domain='CORNER')
        ca.data.foreach_set("color", cols[faces.ravel()].ravel())
        mesh.update(calc_edges=True)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.data.materials.append(material)
        return obj


def _make_mat(name, img_path=None, alpha=False, rough=0.65):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree; bsdf = nt.nodes.get("Principled BSDF")
    if img_path:
        tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = bpy.data.images.load(img_path, check_existing=True)
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha:
            nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = rough
    return mat


def add_tube(mb, pts, radii, sides=7, uv_v_scale=0.55, uv_u_scale=2.0, rad_mod_fn=None, close_tip=True):
    n = len(pts); verts = []; uvs = []; cols = []; arc = 0.0
    ang_base = np.linspace(0.0, 2.0 * math.pi, sides + 1, dtype=np.float32)
    prev_u = None
    for i in range(n):
        if i > 0: arc += float(np.linalg.norm(pts[i] - pts[i - 1]))
        t = (pts[1] - pts[0]) if i == 0 else ((pts[-1] - pts[-2]) if i == n - 1 else (pts[i + 1] - pts[i - 1]))
        t, u, v = _ortho_basis(t)
        if prev_u is not None:
            pu = prev_u - t * float(np.dot(prev_u, t))
            if np.linalg.norm(pu) > 1e-4:
                u = pu / np.linalg.norm(pu); v = np.cross(t, u)
        prev_u = u
        r0 = float(radii[i]); tf = i / max(1, n - 1); zc = float(pts[i][2])
        for j in range(sides + 1):
            ang = float(ang_base[j])
            fl = rad_mod_fn(ang, zc, tf) if rad_mod_fn else 1.0
            p = pts[i] + (u * math.cos(ang) + v * math.sin(ang)) * (r0 * fl)
            verts.append(p); uvs.append([j / sides * uv_u_scale, arc * uv_v_scale])
            ao = 0.55 + 0.45 * min(1.0, tf * 2.5)
            cols.append([ao, ao, ao, 1.0])
    rw = sides + 1; faces = []
    for i in range(n - 1):
        b0 = i * rw; b1 = (i + 1) * rw
        for j in range(sides):
            faces.append([b0 + j, b0 + j + 1, b1 + j + 1])
            faces.append([b0 + j, b1 + j + 1, b1 + j])
    if close_tip:
        ti = len(verts); verts.append(pts[-1]); uvs.append([0.5, arc * uv_v_scale]); cols.append(cols[-1])
        lb = (n - 1) * rw
        for j in range(sides):
            faces.append([lb + j, lb + j + 1, ti])
    mb.add(verts, faces, uvs, cols)


def add_curved_sprig_card(mb, origin, fwd, width, length, ao_base, ao_tip, roll=0.0, cup=0.14, droop=0.18,
                          uv_box=(0.0, 0.0, 1.0, 1.0)):
    """
    3x3 curved, V-folded, gently drooping 3D frond shell (9 verts, 8 tris).
    Never looks like a rigid flat cardboard X-plane!
    """
    f = fwd / (np.linalg.norm(fwd) + 1e-9)
    up_ref = np.array([0.0, 0.0, 1.0], dtype=np.float32) if abs(f[2]) < 0.92 else np.array([1.0, 0.0, 0.0], dtype=np.float32)
    r = np.cross(f, up_ref); r /= (np.linalg.norm(r) + 1e-9)
    u = np.cross(r, f)
    if abs(roll) > 1e-4:
        cr, sr = math.cos(roll), math.sin(roll)
        rr = r * cr + u * sr; uu = -r * sr + u * cr
        r, u = rr, uu

    u0, v0, u1, v1 = uv_box
    verts = []; uvs = []; cols = []
    # Note: Blender UV V=0 is image bottom (stem base of fir_sprig_v17_albedo.png!), V=1 is top (tip!)
    for iy, fy in enumerate((0.0, 0.48, 1.0)):
        arch_z = -droop * (fy ** 1.85) * length + 0.07 * math.sin(fy * math.pi) * length
        ao = ao_base * (1.0 - fy) + ao_tip * fy
        for ix, fx in enumerate((-0.5, 0.0, 0.5)):
            cup_z = -cup * (abs(fx) * 2.0) * width
            p = origin + f * (fy * length) + r * (fx * width) + u * (arch_z + cup_z)
            verts.append(p)
            uu = u0 + (fx + 0.5) * (u1 - u0)
            vv = v0 + fy * (v1 - v0)
            uvs.append([uu, vv])
            cols.append([ao, ao, ao, 1.0])
    # 8 tris with consistent outward normal
    faces = [
        [0, 1, 4], [0, 4, 3], [1, 2, 5], [1, 5, 4],
        [3, 4, 7], [3, 7, 6], [4, 5, 8], [4, 8, 7],
    ]
    mb.add(verts, faces, uvs, cols)


def build_fir_variant(fname, seed, tree_h, base_r, width_mul, n_tiers, lower_z):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = np.random.default_rng(seed)
    bark_mat = _make_mat("TrunkMat", BARK_DIFF, alpha=False, rough=0.88)
    fol_mat = _make_mat("FoliageMat", SPRIG_ALB, alpha=True, rough=0.45)

    mb_t = MeshBuilder(); mb_f = MeshBuilder()

    def t_center(z):
        zf = max(0.0, z / tree_h)
        sx = math.sin(zf * math.pi * 1.35 + seed * 0.3) * 0.22 + (zf ** 1.8) * 0.18
        sy = math.cos(zf * math.pi * 1.05 + seed * 0.2) * 0.10 - 0.10
        return np.array([sx, sy, z], dtype=np.float32)

    # Fluted 7-lobe root-buttress trunk
    n_seg = 18; t_pts = []; t_rad = []
    for i in range(n_seg):
        zf = i / (n_seg - 1)
        z = -0.38 + zf * (tree_h + 0.38)
        t_pts.append(t_center(z))
        flare = 0.56 * math.exp(-max(0.0, z) * 1.15)
        t_rad.append(max(0.03, base_r * ((1.0 - zf * 0.945) ** 0.74) + flare))
    phases = [float(rng.uniform(0, 6.28)) for _ in range(7)]
    def lobe(ang, zc, tf):
        env = math.exp(-max(0.0, zc) * 0.85)
        if env < 0.01: return 1.0
        lb = sum(math.exp(-(math.atan2(math.sin(ang - (li * 2 * math.pi / 7 + 0.15 * math.sin(zc))), math.cos(ang - (li * 2 * math.pi / 7 + 0.15 * math.sin(zc)))) / 0.38) ** 2) for li in range(7))
        return 1.0 + env * 0.40 * lb
    add_tube(mb_t, t_pts, t_rad, sides=12, uv_v_scale=0.52, uv_u_scale=3.0, rad_mod_fn=lobe, close_tip=True)

    # Layered billowing asymmetric J-curve whorls clothed in curved V-folded V6.2 sprig shells!
    z_list = np.linspace(lower_z, tree_h - 0.95, n_tiers)
    lid = 0
    for zt in z_list:
        zf = float(zt / tree_h)
        h_f = (float(zt) - lower_z) / max(1.0, tree_h - 0.95 - lower_z)
        base_len = 5.4 * width_mul * ((1.0 - h_f) ** 0.76) * (0.88 + 0.18 * math.sin(min(1.0, h_f * 2.5) * math.pi * 0.55))
        base_len = max(0.55, base_len)
        n_limbs = 5 if h_f < 0.72 else 4
        for li in range(n_limbs):
            lid += 1
            ang = lid * 2.399963 + float(rng.uniform(-0.22, 0.22))
            dxy = np.array([math.cos(ang), math.sin(ang), 0.0], dtype=np.float32)
            perp = np.array([-dxy[1], dxy[0], 0.0], dtype=np.float32)
            L = base_len * float(rng.uniform(0.78, 1.24))
            z0 = float(zt) + float(rng.uniform(-0.26, 0.26))
            orig = t_center(z0) + dxy * (base_r * ((1.0 - zf * 0.90) ** 0.74) * 0.52)

            droop = 0.72 * (1.0 - zf * 0.70) * (L / 4.2)
            upt = (0.42 + zf * 0.62) * (L / 2.8)
            b_pts = []; b_rad = []
            for k in range(5):
                kf = k / 4.0
                zz = -math.sin(kf * math.pi * 0.85) * droop + (kf ** 2.2) * upt
                b_pts.append(orig + dxy * (kf * L) + perp * (math.sin(kf * math.pi) * 0.18 * (L / 4.0)) + np.array([0, 0, zz], dtype=np.float32))
                b_rad.append(max(0.015, 0.145 * (1.0 - zf * 0.72) * (1.0 - kf * 0.86)))
            add_tube(mb_t, b_pts, b_rad, sides=5, uv_v_scale=0.65, uv_u_scale=1.0, close_tip=True)

            # Broad overlapping V-folded V6.2 sprig clusters along primary bough + drooping side curtains!
            n_cl = max(2, int(L / 1.15) + 1)
            for ci in range(n_cl):
                cf = 0.18 + (ci / max(1, n_cl - 1)) * 0.72
                idx_s = min(3, int(cf * 4)); fr = cf * 4 - idx_s
                cp = b_pts[idx_s] * (1 - fr) + b_pts[idx_s + 1] * fr
                ct = b_pts[idx_s + 1] - b_pts[idx_s]; ct /= (np.linalg.norm(ct) + 1e-8)
                ao_b = 0.24 + 0.52 * cf
                ao_t = 0.56 + 0.44 * cf
                cw = float(rng.uniform(1.85, 2.55)) * (0.62 + 0.48 * (1.0 - h_f))
                cl = cw * float(rng.uniform(0.95, 1.18))

                # Center shelf frond
                add_curved_sprig_card(mb_f, cp - ct * 0.18, ct + np.array([0, 0, 0.14 + 0.22 * zf], dtype=np.float32),
                                      cw, cl, ao_b, ao_t, roll=float(rng.uniform(-0.22, 0.22)), cup=0.16, droop=0.18)
                # Flanking angled layered fronds giving rich 3D volume from EVERY angle (top, side, underneath!)
                if L > 1.35:
                    for sgn in (-1.0, 1.0):
                        sd = ct * 0.62 + perp * (sgn * 0.76) + np.array([0, 0, -0.34 * (1.0 - zf * 0.5)], dtype=np.float32)
                        add_curved_sprig_card(mb_f, cp + perp * (sgn * 0.18), sd,
                                              cw * 0.88, cl * 0.90, ao_b * 0.86, ao_t * 0.94,
                                              roll=sgn * float(rng.uniform(0.28, 0.56)), cup=0.20, droop=0.26)
                # Extra vertical crossed drape underneath lower/mid boughs so zero thin pancake gaps!
                if h_f < 0.72 and ci >= 1:
                    vd = ct * 0.72 + np.array([0, 0, -0.68], dtype=np.float32)
                    add_curved_sprig_card(mb_f, cp, vd, cw * 0.82, cl * 0.82,
                                          ao_b * 0.74, ao_t * 0.85, roll=math.pi * 0.5 + float(rng.uniform(-0.25, 0.25)),
                                          cup=0.14, droop=0.20)

    # Full lush crown spire apex (zero flat bald top!)
    for az_f in (0.90, 0.94, 0.97):
        ap = t_center(tree_h * az_f)
        for ai in range(4):
            aa = az_f * 11.0 + ai * (math.pi * 0.5)
            fd = np.array([math.cos(aa) * 0.45, math.sin(aa) * 0.45, 0.88], dtype=np.float32)
            add_curved_sprig_card(mb_f, ap, fd, 1.05, 1.35, 0.62, 1.0, roll=0.0, cup=0.18, droop=0.12)

    o_t = mb_t.to_object("Trunk", bark_mat, smooth=True)
    o_f = mb_f.to_object("Foliage", fol_mat, smooth=True)
    bpy.ops.object.select_all(action='DESELECT')
    o_t.select_set(True); o_f.select_set(True)
    out_p = os.path.join(OUT_DIR, fname)
    bpy.ops.export_scene.gltf(filepath=out_p, use_selection=True, export_format='GLB')
    print(f"EXPORTED {fname}: Trunk {sum(len(x) for x in mb_t.f):,}t + Foliage {sum(len(x) for x in mb_f.f):,}t ({os.path.getsize(out_p)//1024} KB)")


def build_rock_variants():
    specs = [
        ("rock_v17_a.glb", 101, (1.15, 0.88, 0.62), 3),
        ("rock_v17_b.glb", 202, (0.92, 1.24, 0.72), 3),
        ("rock_v17_c.glb", 303, (1.42, 0.96, 0.54), 3),
    ]
    for fname, seed, sc, sub in specs:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        rmat = _make_mat("RockMat", ROCK_DIFF, alpha=False, rough=0.84)
        rng = np.random.default_rng(seed)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1.0, location=(0, 0, 0))
        ob = bpy.context.active_object; ob.name = "Rock"
        # Angular planar fracture planes -> authentic fractured alpine granite, NOT round potatoes!
        planes = []
        for _ in range(9):
            pn = rng.normal(size=3).astype(np.float32); pn /= (np.linalg.norm(pn) + 1e-8)
            planes.append((pn, float(rng.uniform(0.55, 0.88))))
        for v in ob.data.vertices:
            p = np.array([v.co.x, v.co.y, v.co.z], dtype=np.float32)
            for pn, dist in planes:
                d = float(np.dot(p, pn))
                if d > dist:
                    p -= pn * (d - dist) * 0.86
            strata = 0.08 * math.sin(p[2] * 9.5 + p[0] * 2.1)
            crag = 0.07 * math.sin(p[0] * 6.2 + seed) * math.cos(p[1] * 5.8)
            v.co = Vector(((p[0] + crag) * sc[0], (p[1] + crag) * sc[1], (p[2] + strata) * sc[2]))
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.uv.smart_project(angle_limit=math.radians(66.0))
        bpy.ops.object.mode_set(mode='OBJECT')
        ob.data.update(); bpy.ops.object.shade_flat()
        ob.data.materials.append(rmat)
        out_p = os.path.join(OUT_DIR, fname)
        bpy.ops.export_scene.gltf(filepath=out_p, use_selection=True, export_format='GLB')
        print(f"EXPORTED {fname} ({os.path.getsize(out_p)//1024} KB)")

    # Small roadside scree & angular chip cluster (6–8 rocks together = crisp grounded shoulder realism!)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rmat = _make_mat("RockMat", ROCK_DIFF, alpha=False, rough=0.84)
    rng = np.random.default_rng(404)
    objs = []
    for i in range(8):
        ang = float(rng.uniform(0, 6.28)); rad = float(rng.uniform(0.05, 0.65))
        rs = float(rng.uniform(0.07, 0.21))
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.0, location=(math.cos(ang) * rad, math.sin(ang) * rad, rs * 0.35))
        rk = bpy.context.active_object; rk.name = f"Scree_{i}"
        rk.scale = (rs * float(rng.uniform(0.9, 1.5)), rs * float(rng.uniform(0.8, 1.3)), rs * float(rng.uniform(0.55, 0.85)))
        rk.rotation_euler = (float(rng.uniform(0, 3.14)), float(rng.uniform(0, 3.14)), float(rng.uniform(0, 6.28)))
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        for v in rk.data.vertices:
            v.co *= float(rng.uniform(0.78, 1.18))
        rk.data.materials.append(rmat)
        objs.append(rk)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.uv.smart_project(); bpy.ops.object.mode_set(mode='OBJECT')
    objs[0].name = "ScreeCluster"
    out_p = os.path.join(OUT_DIR, "scree_cluster_v17.glb")
    bpy.ops.export_scene.gltf(filepath=out_p, use_selection=True, export_format='GLB')
    print(f"EXPORTED scree_cluster_v17.glb ({os.path.getsize(out_p)//1024} KB)")


def build_undergrowth_models():
    """Builds 6 distinct curved multi-segment 3D botanical undergrowth GLBs from our baked atlases!"""
    # Ferns & Salal Shrub (2x2 ferns_v17_atlas.png — Blender V=0 is bottom!)
    specs_fern = [
        ("fern_sword_v17.glb", 13, 0.92, 0.36, 0.42, (0.01, 0.51, 0.49, 0.99), 0.32),
        ("fern_lady_v17.glb",  11, 0.86, 0.38, 0.44, (0.51, 0.51, 0.99, 0.99), 0.30),
        ("shrub_salal_v17.glb", 9, 0.72, 0.48, 0.38, (0.01, 0.01, 0.49, 0.49), 0.22),
        ("fern_deer_v17.glb",  14, 0.56, 0.26, 0.24, (0.51, 0.01, 0.99, 0.49), 0.26),
    ]
    for fname, n_fronds, flen, fwid, elev, uv_box, droop in specs_fern:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        rng = np.random.default_rng(abs(hash(fname)) % 99999)
        fmat = _make_mat("FoliageMat", FERN_ALB, alpha=True, rough=0.52)
        mb = MeshBuilder()
        for i in range(n_fronds):
            ang = i * (2.0 * math.pi / n_fronds) + float(rng.uniform(-0.18, 0.18))
            el = elev * float(rng.uniform(0.65, 1.25))
            fwd = np.array([math.cos(ang) * math.cos(el), math.sin(ang) * math.cos(el), math.sin(el)], dtype=np.float32)
            ln = flen * float(rng.uniform(0.76, 1.22))
            wd = fwid * float(rng.uniform(0.84, 1.18))
            add_curved_sprig_card(mb, np.array([math.cos(ang)*0.03, math.sin(ang)*0.03, 0.02], dtype=np.float32),
                                  fwd, wd, ln, 0.45, 1.0, roll=float(rng.uniform(-0.16, 0.16)),
                                  cup=0.14, droop=droop, uv_box=uv_box)
        ob = mb.to_object("Foliage", fmat, smooth=True)
        bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True)
        out_p = os.path.join(OUT_DIR, fname)
        bpy.ops.export_scene.gltf(filepath=out_p, use_selection=True, export_format='GLB')
        print(f"EXPORTED {fname} ({os.path.getsize(out_p)//1024} KB)")

    # Grass Clumps (2x1 grass_v17_atlas.png): multi-ring outward-curving arcs (NOT flat '+' cards!)
    for fname, uv_box, h_sc in (
        ("grass_fescue_v17.glb", (0.01, 0.01, 0.49, 0.99), 0.56),
        ("grass_sedge_v17.glb",  (0.51, 0.01, 0.99, 0.99), 0.62),
    ):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        rng = np.random.default_rng(abs(hash(fname)) % 99999)
        gmat = _make_mat("FoliageMat", GRASS_ALB, alpha=True, rough=0.62)
        mb = MeshBuilder()
        u0, v0, u1, v1 = uv_box
        for i in range(6):
            ang = i * (math.pi / 3.0) + float(rng.uniform(-0.22, 0.22))
            dx, dy = math.cos(ang), math.sin(ang)
            rad_off = float(rng.uniform(-0.08, 0.08))
            cx, cy = -dy * rad_off, dx * rad_off
            hh = h_sc * float(rng.uniform(0.80, 1.24))
            ww = 0.72 * float(rng.uniform(0.85, 1.18))
            lean = float(rng.uniform(-0.14, 0.14))
            # 3-row curved vertical ribbon fanning gracefully outward!
            verts = []; uvs = []; cols = []
            for fy in (0.0, 0.52, 1.0):
                out_p = lean * (fy ** 1.6)
                ao = 0.42 + 0.58 * fy
                for fx in (-0.5, 0.0, 0.5):
                    bow_n = -0.09 * (abs(fx) * 2.0) * ww * fy
                    p = [cx + dx * fx * ww - dy * (out_p + bow_n), cy + dy * fx * ww + dx * (out_p + bow_n), fy * hh]
                    verts.append(p)
                    uvs.append([u0 + (fx + 0.5) * (u1 - u0), v0 + fy * (v1 - v0)])
                    cols.append([ao, ao, ao, 1.0])
            faces = [[0, 1, 4], [0, 4, 3], [1, 2, 5], [1, 5, 4], [3, 4, 7], [3, 7, 6], [4, 5, 8], [4, 8, 7]]
            mb.add(verts, faces, uvs, cols)
        ob = mb.to_object("Foliage", gmat, smooth=True)
        bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True)
        out_p = os.path.join(OUT_DIR, fname)
        bpy.ops.export_scene.gltf(filepath=out_p, use_selection=True, export_format='GLB')
        print(f"EXPORTED {fname} ({os.path.getsize(out_p)//1024} KB)")


def main():
    t0 = time.time()
    build_fir_variant("fir_v17_a.glb", 11, 22.0, 0.68, 1.02, 16, 4.1)
    build_fir_variant("fir_v17_b.glb", 22, 18.8, 0.56, 0.88, 14, 3.6)
    build_fir_variant("fir_v17_c.glb", 33, 24.4, 0.74, 1.12, 17, 4.4)
    build_rock_variants()
    build_undergrowth_models()
    print(f"ALL V17 REAL-TIME GLBS BUILT in {time.time() - t0:.1f}s!")


if __name__ == "__main__":
    main()
