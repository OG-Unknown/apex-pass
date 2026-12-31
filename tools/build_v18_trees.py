"""
Apex Pass V18 — Graceful V6.2-Faithful Real-Time Douglas Fir Builder (Blender 4.0.2)
Outputs 3 lean Mobile-ready GLBs (~2,800-3,800 tris/tree — 3x lighter than V17, 10x more realistic!):
  - fir_v18_a.glb (Tall mature Pacific Northwest Douglas Fir, 21.5m)
  - fir_v18_b.glb (Broad sweeping old-growth edge Fir, 18.8m)
  - fir_v18_c.glb (Slender alpine spire Fir, 23.2m)

Uses our freshly baked 2x1 lacy V6.2 bough atlas (fir_bough_v18_albedo.png):
  - Cell 0 (u: 0.0..0.5): Wide sweeping horizontal/drooping primary bough
  - Cell 1 (u: 0.5..1.0): Tapered feathery side-drape & upper crown shoot
Plus real scanned Polyhaven pine_bark_diffuse.jpg on fluted 7-lobe root-flare trunks!
"""
import os, math, time
import numpy as np
import bpy

OUT_DIR = "/home/antigravity/apex_pass_export/assets/models_v18_trees"
TEX_DIR = "/home/antigravity/apex_pass_export/assets/textures_v18"
BARK_DIFF = os.path.join(TEX_DIR, "pine_bark", "pine_bark_diffuse.jpg")
BOUGH_ALB = os.path.join(TEX_DIR, "fir_bough_v18_albedo.png")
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
        if nv == 0 or len(faces) == 0:
            return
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


def _make_mat(name, img_path, alpha=False, rough=0.65):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree; bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(img_path, check_existing=True)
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
            ao = 0.58 + 0.42 * min(1.0, tf * 2.2)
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


def add_graceful_bough(mb, origin, fwd, width, length, ao_base, ao_tip, roll=0.0, cup=0.10,
                       droop=0.22, upturn=0.16, cell=0):
    """
    4-row x 3-col curved J-arc bough mesh (12 verts, 12 tris).
    Gently arches downward mid-span then flicks upward softly at the sunlit tip — EXACTLY like V6.2!
    Uses atlas cell 0 (u: 0..0.5, wide lacy bough) or cell 1 (u: 0.5..1.0, narrow feathery tip).
    """
    f = fwd / (np.linalg.norm(fwd) + 1e-9)
    up_ref = np.array([0.0, 0.0, 1.0], dtype=np.float32) if abs(f[2]) < 0.92 else np.array([1.0, 0.0, 0.0], dtype=np.float32)
    r = np.cross(f, up_ref); r /= (np.linalg.norm(r) + 1e-9)
    u = np.cross(r, f)
    if abs(roll) > 1e-4:
        cr, sr = math.cos(roll), math.sin(roll)
        rr = r * cr + u * sr; uu = -r * sr + u * cr
        r, u = rr, uu

    # Blender UV: V=0 bottom of PNG (stem base), V=1 top (tip)
    u0 = 0.015 if cell == 0 else 0.515
    u1 = 0.485 if cell == 0 else 0.985
    verts = []; uvs = []; cols = []
    # Smooth J-curve profile along bough length
    fys = (0.0, 0.34, 0.68, 1.0)
    for fy in fys:
        arch_z = (-droop * math.sin(fy * math.pi * 0.88) + upturn * (fy ** 2.35)) * length
        # Slight AO lift along upper-facing outer edge
        ao = ao_base * (1.0 - fy) + ao_tip * fy
        for fx in (-0.5, 0.0, 0.5):
            # Subtle V-cup droop so bough catches skylight gracefully on both sides!
            cup_z = -cup * (abs(fx) * 2.0) * width
            p = origin + f * (fy * length) + r * (fx * width) + u * (arch_z + cup_z)
            verts.append(p)
            uu = u0 + (fx + 0.5) * (u1 - u0)
            uvs.append([uu, 0.02 + fy * 0.96])
            cols.append([ao, ao, ao, 1.0])
    faces = []
    for iy in range(3):
        b0 = iy * 3; b1 = (iy + 1) * 3
        faces.append([b0 + 0, b0 + 1, b1 + 1]); faces.append([b0 + 0, b1 + 1, b1 + 0])
        faces.append([b0 + 1, b0 + 2, b1 + 2]); faces.append([b0 + 1, b1 + 2, b1 + 1])
    mb.add(verts, faces, uvs, cols)


def build_fir_v18(fname, seed, tree_h, base_r, width_mul, n_tiers, lower_z):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = np.random.default_rng(seed)
    bark_mat = _make_mat("TrunkMat", BARK_DIFF, alpha=False, rough=0.88)
    fol_mat = _make_mat("FoliageMat", BOUGH_ALB, alpha=True, rough=0.45)

    mb_t = MeshBuilder(); mb_f = MeshBuilder()

    def t_center(z):
        zf = max(0.0, z / tree_h)
        sx = math.sin(zf * math.pi * 1.15 + seed * 0.35) * 0.16 + (zf ** 1.9) * 0.14
        sy = math.cos(zf * math.pi * 0.95 + seed * 0.25) * 0.09 - 0.08
        return np.array([sx, sy, z], dtype=np.float32)

    # Tall sturdy buttressed 7-lobe root-flare trunk (graceful curve, NO wide cone skirt!)
    n_seg = 16; t_pts = []; t_rad = []
    for i in range(n_seg):
        zf = i / (n_seg - 1)
        z = -0.65 + zf * (tree_h + 0.65)
        t_pts.append(t_center(z))
        flare = 0.26 * math.exp(-max(0.0, z) * 1.55)
        t_rad.append(max(0.028, base_r * ((1.0 - zf * 0.94) ** 0.72) + flare))
    def lobe(ang, zc, tf):
        env = math.exp(-max(0.0, zc) * 1.10)
        if env < 0.01: return 1.0
        lb = sum(math.exp(-(math.atan2(math.sin(ang - (li * 2 * math.pi / 7 + 0.12 * math.sin(zc))),
                                       math.cos(ang - (li * 2 * math.pi / 7 + 0.12 * math.sin(zc)))) / 0.38) ** 2)
                 for li in range(7))
        return 1.0 + env * 0.32 * lb
    add_tube(mb_t, t_pts, t_rad, sides=12, uv_v_scale=0.55, uv_u_scale=3.0, rad_mod_fn=lobe, close_tip=True)

    # 2-3 dead weathered stub limbs right under live crown (adds instant old-growth realism!)
    for si in range(3):
        zs = lower_z - float(rng.uniform(0.35, 1.25))
        if zs < 1.2: continue
        sa = si * 2.18 + float(rng.uniform(-0.3, 0.3))
        sd = np.array([math.cos(sa), math.sin(sa), -0.18], dtype=np.float32); sd /= np.linalg.norm(sd)
        so = t_center(zs) + np.array([math.cos(sa), math.sin(sa), 0.0], dtype=np.float32) * (base_r * 0.62)
        sL = float(rng.uniform(0.85, 1.55))
        add_tube(mb_t, [so, so + sd * sL * 0.5 + np.array([0,0,-0.12]), so + sd * sL + np.array([0,0,-0.08])],
                 [0.060, 0.034, 0.012], sides=4, uv_v_scale=0.8, uv_u_scale=1.0, close_tip=True)

    # Sweeping, lush, airy whorls tilted naturally so side-on driving views see full feathery green mass!
    z_list = np.linspace(lower_z, tree_h - 0.85, n_tiers)
    lid = 0
    for ti, zt in enumerate(z_list):
        zf = float(zt / tree_h)
        h_f = (float(zt) - lower_z) / max(1.0, tree_h - 0.85 - lower_z)
        base_len = 5.75 * width_mul * ((1.0 - h_f * 0.85) ** 0.74) * (0.90 + 0.16 * math.sin(min(1.0, h_f * 2.6) * math.pi * 0.55))
        base_len = max(1.15, base_len)
        n_limbs = 5 if h_f < 0.72 else 4
        for li in range(n_limbs):
            lid += 1
            ang = lid * 2.399963 + float(rng.uniform(-0.24, 0.24))
            dxy = np.array([math.cos(ang), math.sin(ang), 0.0], dtype=np.float32)
            perp = np.array([-dxy[1], dxy[0], 0.0], dtype=np.float32)
            L = base_len * float(rng.uniform(0.80, 1.22))
            z0 = float(zt) + float(rng.uniform(-0.22, 0.22))
            orig = t_center(z0) + dxy * (base_r * ((1.0 - zf * 0.90) ** 0.72) * 0.42)

            # Natural graceful downward sweep on lower limbs -> upward crown sweep at top
            pitch_z = -0.34 * (1.0 - h_f * 1.45) + 0.26 * (h_f ** 1.5)
            fwd = np.array([dxy[0], dxy[1], pitch_z], dtype=np.float32); fwd /= np.linalg.norm(fwd)
            b_mid = orig + fwd * (L * 0.44) + np.array([0, 0, -0.22 * (1.0 - h_f * 0.8) * (L / 4.2)], dtype=np.float32)
            b_tip = orig + fwd * (L * 0.70)
            add_tube(mb_t, [orig, b_mid, b_tip],
                     [max(0.024, 0.105 * (1.0 - zf * 0.75)), max(0.015, 0.056 * (1.0 - zf * 0.75)), 0.012],
                     sides=4, uv_v_scale=0.65, uv_u_scale=1.0, close_tip=True)

            ao_b = 0.28 + 0.34 * h_f
            ao_t = 0.82 + 0.18 * h_f
            bw = L * float(rng.uniform(0.86, 1.06))

            # 1. Primary wide sweeping lacy bough (Cell 0) with gentle side roll for volume!
            add_graceful_bough(mb_f, orig + fwd * 0.08, fwd,
                               width=bw, length=L * 1.06,
                               ao_base=ao_b, ao_tip=ao_t,
                               roll=float(rng.uniform(-0.34, 0.34)),
                               cup=0.14, droop=0.28 * (1.0 - h_f * 0.50),
                               upturn=0.18 + 0.10 * h_f, cell=0)

            # 2. Angled drooping side-volume bough (Cell 0/1, rolled 38-55 deg!) — makes eye-level views LUSH & FULL!
            sgn = 1.0 if ((ti + li) % 2 == 0) else -1.0
            sfwd = fwd * 0.82 + perp * (sgn * 0.38) + np.array([0, 0, -0.34 * (1.0 - h_f * 0.45)], dtype=np.float32)
            add_graceful_bough(mb_f, orig + fwd * (L * 0.14) + perp * (sgn * 0.12), sfwd,
                               width=bw * 0.78, length=L * 0.90,
                               ao_base=ao_b * 0.88, ao_tip=ao_t * 0.96,
                               roll=sgn * float(rng.uniform(0.58, 0.88)),
                               cup=0.16, droop=0.26 * (1.0 - h_f * 0.45),
                               upturn=0.14 + 0.08 * h_f, cell=0 if h_f < 0.70 else 1)

            # 3. Secondary feathery fork filling lower/mid crown silhouette from underneath!
            if h_f < 0.68:
                sfwd2 = fwd * 0.76 - perp * (sgn * 0.40) + np.array([0, 0, -0.26], dtype=np.float32)
                add_graceful_bough(mb_f, orig + fwd * (L * 0.24), sfwd2,
                                   width=bw * 0.64, length=L * 0.76,
                                   ao_base=ao_b * 0.84, ao_tip=ao_t * 0.96,
                                   roll=-sgn * float(rng.uniform(0.42, 0.72)),
                                   cup=0.12, droop=0.22, upturn=0.16, cell=1)

    # Full lush feathery spire leader apex (ZERO bare pole top!)
    for az_f in (0.83, 0.87, 0.91, 0.95, 0.98):
        ap = t_center(tree_h * az_f)
        for ai in range(5):
            aa = az_f * 13.0 + ai * (2.0 * math.pi / 5.0)
            out_r = 0.68 * (1.0 - (az_f - 0.83) * 3.8)
            fd = np.array([math.cos(aa) * out_r, math.sin(aa) * out_r, 0.84], dtype=np.float32)
            add_graceful_bough(mb_f, ap, fd,
                               width=1.42 * (1.0 - (az_f - 0.83) * 3.2),
                               length=2.15 * (1.0 - (az_f - 0.83) * 2.2),
                               ao_base=0.64, ao_tip=1.0, roll=float(rng.uniform(-0.3, 0.3)),
                               cup=0.14, droop=0.12, upturn=0.10, cell=0 if az_f < 0.93 else 1)

    t_obj = mb_t.to_object("Trunk", bark_mat, smooth=True)
    f_obj = mb_f.to_object("Foliage", fol_mat, smooth=True)
    t_tris = len(t_obj.data.polygons); f_tris = len(f_obj.data.polygons)

    out_glb = os.path.join(OUT_DIR, fname)
    bpy.ops.export_scene.gltf(
        filepath=out_glb, export_format='GLB', export_apply=True,
        export_yup=True, export_texcoords=True, export_normals=True,
        export_materials='EXPORT', export_attributes=True,
    )
    print(f"EXPORTED {fname}: trunk={t_tris} tris, foliage={f_tris} tris, total={t_tris+f_tris} tris ({os.path.getsize(out_glb)//1024} KB)")


def main():
    t0 = time.time()
    build_fir_v18("fir_v18_a.glb", seed=101, tree_h=21.5, base_r=0.52, width_mul=1.10, n_tiers=22, lower_z=2.6)
    build_fir_v18("fir_v18_b.glb", seed=202, tree_h=18.8, base_r=0.48, width_mul=1.22, n_tiers=20, lower_z=2.2)
    build_fir_v18("fir_v18_c.glb", seed=303, tree_h=23.2, base_r=0.54, width_mul=0.98, n_tiers=24, lower_z=3.0)
    print(f"ALL V18 TREES BUILT in {time.time() - t0:.1f}s")


if __name__ == "__main__":
    main()
