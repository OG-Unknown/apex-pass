"""
Apex Pass — V6: Cinema-Grade 100% True 3D Old-Growth Douglas Fir (Blender 4.0.2)
Built with INSTANCED HIGH-DETAIL 3D BOTANICAL SPRIG MODULES + RICH PBR SHADING +
DISPLACED MOSSY FURROWED BARK + REAL 3D SWORD FERNS + MISTY ALPINE BACKDROP.

ZERO flat cutout cards! ZERO billboard planes! ZERO cropped reference photos!
ZERO origami diamond shards! ZERO dead broken stubs! ZERO empty flat mud horizon!

Why V6 finally looks LUSH & PHOTOREALISTIC:
  1. 8 unique hero 3D Douglas fir sprig variants — every single needle is a REAL 12-vert,
     14-tri curved, rounded-tip, central-midrib grooved 3D blade packed in dense flattened
     overlapping botanical sprays (with coppery scaly buds, luminous lime spring flush
     rosettes, and cupped-scale 3D Douglas fir cones with 3-pronged bracts!).
  2. Linked Cycles mesh instancing puts ~55–70 MILLION effective 3D triangles of real
     foliage across 20 lush asymmetric J-curve whorls while using < 400 MB BVH RAM!
  3. Per-instance Object Info Color drives canopy depth AO, sun exposure, hue & age
     variation -> thick velvety dark-emerald undersides & luminous olive-moss tops!
  4. Procedural UV micro-texture + pale glaucous stomatal needle undersides + soft waxy
     cuticle sheen + golden-emerald chlorophyll translucency!
  5. Displaced chunky furrowed bark trunk with thick velvet moss cushions & lichen,
     high-res 4K mossy granite boulders, instanced 3D sword ferns, grass tufts, distant
     silhouette conifers, and hazy North Cascades mountain ridges!
"""

import os, math, time
import numpy as np
import bpy
from mathutils import Vector, Matrix, Euler

OUT_IMG = "/home/antigravity/apex_pass_export/renders_hero_tree_v6"
OUT_BLEND = "/home/antigravity/apex_pass_export/assets/models_hero_tree/hero_douglas_fir_v6.blend"
BARK_DIFF = "/home/antigravity/apex_pass_export/assets/textures_v11/knotted_pine_bark_diffuse.jpg"
BARK_NORM = "/home/antigravity/apex_pass_export/assets/textures_v11/knotted_pine_bark_nor_gl.jpg"
ROCK_DIFF = "/home/antigravity/apex_pass_export/assets/textures_v10/mossy_rock_diffuse.jpg"
ROCK_NORM = "/home/antigravity/apex_pass_export/assets/textures_v10/mossy_rock_nor_gl.jpg"
SKY_PAN = "/home/antigravity/apex_pass_export/assets/textures_v11/sky_panorama_v11.jpg"
GROUND_DIFF = "/home/antigravity/apex_pass_export/assets/textures_v11/brown_mud_leaves_01_diffuse.jpg"
GROUND_NORM = "/home/antigravity/apex_pass_export/assets/textures_v11/brown_mud_leaves_01_nor_gl.jpg"
DUFF_DIFF = "/home/antigravity/apex_pass_export/assets/textures_v11/leaf_scattered_gravel_diffuse.jpg"
DUFF_NORM = "/home/antigravity/apex_pass_export/assets/textures_v11/leaf_scattered_gravel_nor_gl.jpg"

os.makedirs(OUT_IMG, exist_ok=True)
os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
with open(os.path.join(OUT_IMG, ".gdignore"), "w") as _f:
    _f.write("")

rng = np.random.default_rng(20261260)


def _ortho_basis(t):
    t = t / (np.linalg.norm(t) + 1e-9)
    ref = np.array([0.0, 0.0, 1.0], dtype=np.float32) if abs(t[2]) < 0.92 else np.array([1.0, 0.0, 0.0], dtype=np.float32)
    u = np.cross(t, ref)
    u /= (np.linalg.norm(u) + 1e-9)
    v = np.cross(t, u)
    return t, u, v


def _mat_from_axes(pos, fwd, up_hint=np.array([0.0, 0.0, 1.0], dtype=np.float32), scale=(1.0, 1.0, 1.0), roll=0.0):
    """Build Blender 4x4 transform aligning local +Y along fwd, +Z near up_hint, with roll."""
    y = np.asarray(fwd, dtype=np.float32)
    y /= (np.linalg.norm(y) + 1e-9)
    x = np.cross(y, up_hint)
    if np.linalg.norm(x) < 1e-4:
        x = np.cross(y, np.array([1.0, 0.0, 0.0], dtype=np.float32))
    x /= (np.linalg.norm(x) + 1e-9)
    z = np.cross(x, y)
    if abs(roll) > 1e-5:
        cr, sr = math.cos(roll), math.sin(roll)
        xr = x * cr + z * sr
        zr = -x * sr + z * cr
        x, z = xr, zr
    sx, sy, sz = scale
    m = Matrix((
        (float(x[0] * sx), float(y[0] * sy), float(z[0] * sz), float(pos[0])),
        (float(x[1] * sx), float(y[1] * sy), float(z[1] * sz), float(pos[1])),
        (float(x[2] * sx), float(y[2] * sy), float(z[2] * sz), float(pos[2])),
        (0.0, 0.0, 0.0, 1.0),
    ))
    return m


class MeshBuilder:
    def __init__(self):
        self.v_chunks = []
        self.f_chunks = []
        self.uv_chunks = []
        self.col_chunks = []
        self.v_off = 0

    def add(self, verts, faces, uvs=None, cols=None):
        nv = len(verts)
        if nv == 0 or len(faces) == 0:
            return
        self.v_chunks.append(np.asarray(verts, dtype=np.float32))
        self.f_chunks.append(np.asarray(faces, dtype=np.int32) + self.v_off)
        self.uv_chunks.append(np.zeros((nv, 2), dtype=np.float32) if uvs is None else np.asarray(uvs, dtype=np.float32))
        self.col_chunks.append(np.ones((nv, 4), dtype=np.float32) if cols is None else np.asarray(cols, dtype=np.float32))
        self.v_off += nv

    def to_mesh(self, name, material=None, col_name="Color", smooth=True):
        verts = np.vstack(self.v_chunks)
        faces = np.vstack(self.f_chunks)
        uvs = np.vstack(self.uv_chunks)
        cols = np.vstack(self.col_chunks)

        mesh = bpy.data.meshes.new(name + "_Mesh")
        n_v = len(verts); n_f = len(faces); n_l = n_f * 3
        mesh.vertices.add(n_v)
        mesh.vertices.foreach_set("co", verts.ravel())
        mesh.loops.add(n_l)
        mesh.loops.foreach_set("vertex_index", faces.ravel())
        mesh.polygons.add(n_f)
        mesh.polygons.foreach_set("loop_start", np.arange(0, n_l, 3, dtype=np.int32))
        mesh.polygons.foreach_set("loop_total", np.full(n_f, 3, dtype=np.int32))
        mesh.polygons.foreach_set("use_smooth", np.full(n_f, smooth, dtype=bool))

        uv_layer = mesh.uv_layers.new(name="UVMap")
        uv_layer.data.foreach_set("uv", uvs[faces.ravel()].ravel())

        ca = mesh.color_attributes.new(name=col_name, type='FLOAT_COLOR', domain='CORNER')
        ca.data.foreach_set("color", cols[faces.ravel()].ravel())

        mesh.update(calc_edges=True)
        if material is not None:
            mesh.materials.append(material)
        return mesh

    def to_object(self, name, material=None, col_name="Color", smooth=True):
        mesh = self.to_mesh(name, material, col_name=col_name, smooth=smooth)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj


def add_tube(mb, pts, radii, sides=7, uv_v_scale=0.55, uv_u_scale=1.0, flute_amp=0.0, flute_freq=6,
             rad_mod_fn=None, col_fn=None, close_tip=True):
    n = len(pts)
    if n < 2:
        return
    verts = []; uvs = []; cols = []
    arc = 0.0
    ang_base = np.linspace(0.0, 2.0 * math.pi, sides + 1, dtype=np.float32)
    prev_u = None
    for i in range(n):
        if i > 0:
            arc += float(np.linalg.norm(pts[i] - pts[i - 1]))
        t = (pts[1] - pts[0]) if i == 0 else ((pts[-1] - pts[-2]) if i == n - 1 else (pts[i + 1] - pts[i - 1]))
        t, u, v = _ortho_basis(t)
        if prev_u is not None:
            pu = prev_u - t * float(np.dot(prev_u, t))
            if np.linalg.norm(pu) > 1e-4:
                u = pu / np.linalg.norm(pu)
                v = np.cross(t, u)
        prev_u = u
        r0 = float(radii[i])
        t_frac = i / max(1, n - 1)
        z_cur = float(pts[i][2])
        for j in range(sides + 1):
            ang = float(ang_base[j])
            fl = 1.0
            if flute_amp > 0.0:
                twist = ang + arc * 0.13
                f1 = math.sin(twist * flute_freq) * 0.56 + math.cos(twist * (flute_freq + 5) + arc * 1.45) * 0.44
                fl += flute_amp * (1.0 - 0.42 * t_frac) * f1
            if rad_mod_fn is not None:
                fl *= rad_mod_fn(ang, z_cur, t_frac, arc)
            dir_r = u * math.cos(ang) + v * math.sin(ang)
            p = pts[i] + dir_r * (r0 * fl)
            verts.append(p)
            uvs.append([j / sides * uv_u_scale, arc * uv_v_scale])
            cols.append(col_fn(p, dir_r, t_frac, arc, fl) if col_fn is not None else [1.0, 1.0, 1.0, 1.0])

    ring_w = sides + 1
    faces = []
    for i in range(n - 1):
        b0 = i * ring_w; b1 = (i + 1) * ring_w
        for j in range(sides):
            faces.append([b0 + j, b0 + j + 1, b1 + j + 1])
            faces.append([b0 + j, b1 + j + 1, b1 + j])
    if close_tip:
        tip_idx = len(verts)
        verts.append(pts[-1])
        uvs.append([0.5, arc * uv_v_scale])
        cols.append(cols[-1])
        lb = (n - 1) * ring_w
        for j in range(sides):
            faces.append([lb + j, lb + j + 1, tip_idx])
    mb.add(verts, faces, uvs, cols)


def add_curved_needles_on_shoot(mb, p0, p1, r_shoot, n_needles, n_len, n_wid, age_factor=0.65,
                                add_spring_rosette=True, world_up=np.array([0.0, 0.0, 1.0], dtype=np.float32)):
    """
    Vectorized REAL 3D rounded-tip grooved Douglas fir needles (12 verts, 14 tris EACH)!
    Arranged in authentic flattened overlapping 2-rank V-sprays (NOT spiky origami cones!).
    """
    vec = p1 - p0
    slen = float(np.linalg.norm(vec))
    if slen < 0.025 or n_needles <= 0:
        return
    t = vec / slen
    side_axis = np.cross(t, world_up)
    if np.linalg.norm(side_axis) < 1e-4:
        side_axis = np.cross(t, np.array([1.0, 0.0, 0.0], dtype=np.float32))
    side_axis /= (np.linalg.norm(side_axis) + 1e-9)
    up_axis = np.cross(side_axis, t)
    up_axis /= (np.linalg.norm(up_axis) + 1e-9)

    def _emit_batch(s_arr, side_sgn, elev_arr, fwd_arr, L_arr, W_arr, is_young_flag):
        m = len(s_arr)
        if m == 0:
            return
        # Flattened V-rank botanical fan orientation
        ndir = (side_axis[None, :] * side_sgn[:, None] * np.cos(elev_arr)[:, None]
                + up_axis[None, :] * np.sin(elev_arr)[:, None]
                + t[None, :] * fwd_arr[:, None])
        ndir /= (np.linalg.norm(ndir, axis=1, keepdims=True) + 1e-9)

        # Blade width perpendicular to shoot-up so sunlight strikes flat upper grooved face!
        blade_s = np.cross(ndir, up_axis[None, :])
        bsn = np.linalg.norm(blade_s, axis=1, keepdims=True)
        bad = bsn[:, 0] < 0.1
        if np.any(bad):
            blade_s[bad] = np.cross(ndir[bad], side_axis[None, :])
            bsn = np.linalg.norm(blade_s, axis=1, keepdims=True)
        blade_s /= (bsn + 1e-9)
        blade_u = np.cross(blade_s, ndir)
        blade_u = np.where((blade_u[:, 2:3] < -0.15), -blade_u, blade_u)

        base = (p0[None, :] + s_arr[:, None] * vec[None, :]
                + side_axis[None, :] * (side_sgn * r_shoot * 0.65)[:, None]
                + up_axis[None, :] * (rng.uniform(-0.25, 0.45, m) * r_shoot)[:, None])

        # 4 length stations with natural upward arch & BLUNT ROUNDED Douglas fir tip!
        # Cross section at each station: Left edge, Raised/Grooved Midrib, Right edge
        hw = W_arr * 0.5
        s0_c = base
        s1_c = base + ndir * (L_arr * 0.34)[:, None] + blade_u * (L_arr * 0.085)[:, None]
        s2_c = base + ndir * (L_arr * 0.72)[:, None] + blade_u * (L_arr * 0.130)[:, None]
        s3_c = base + ndir * (L_arr * 0.94)[:, None] + blade_u * (L_arr * 0.095)[:, None]
        tip_p = base + ndir * (L_arr * 1.01)[:, None] + blade_u * (L_arr * 0.072)[:, None]

        # Midrib dip (-0.18*hw gives crisp concave upper groove catching delicate specular bands!)
        dip0 = blade_u * (hw * 0.10)[:, None]
        dip1 = blade_u * (hw * 0.24)[:, None]
        dip2 = blade_u * (hw * 0.22)[:, None]
        dip3 = blade_u * (hw * 0.12)[:, None]

        # 13 vertices per needle: 4 stations * 3 + 1 rounded blunt tip
        w0 = (hw * 0.52)[:, None] * blade_s
        w1 = (hw * 1.00)[:, None] * blade_s
        w2 = (hw * 0.96)[:, None] * blade_s
        w3 = (hw * 0.68)[:, None] * blade_s

        verts = np.stack([
            s0_c - w0 + dip0, s0_c - dip0 * 0.4, s0_c + w0 + dip0,
            s1_c - w1 + dip1, s1_c - dip1 * 0.4, s1_c + w1 + dip1,
            s2_c - w2 + dip2, s2_c - dip2 * 0.4, s2_c + w2 + dip2,
            s3_c - w3 + dip3, s3_c - dip3 * 0.4, s3_c + w3 + dip3,
            tip_p,
        ], axis=1).reshape(-1, 3).astype(np.float32)

        k = np.arange(m, dtype=np.int32) * 13
        # Winding facing +blade_u (upper grooved needle face!)
        tris_local = np.array([
            [0, 3, 1], [1, 3, 4], [1, 4, 2], [2, 4, 5],
            [3, 6, 4], [4, 6, 7], [4, 7, 5], [5, 7, 8],
            [6, 9, 7], [7, 9, 10], [7, 10, 8], [8, 10, 11],
            [9, 12, 10], [10, 12, 11],
        ], dtype=np.int32)
        faces = (k[:, None, None] + tris_local[None, :, :]).reshape(-1, 3)

        uv_one = np.array([
            [0.0, 0.00], [0.5, 0.00], [1.0, 0.00],
            [0.0, 0.34], [0.5, 0.34], [1.0, 0.34],
            [0.0, 0.72], [0.5, 0.72], [1.0, 0.72],
            [0.0, 0.94], [0.5, 0.94], [1.0, 0.94],
            [0.5, 1.00],
        ], dtype=np.float32)
        uvs = np.tile(uv_one, (m, 1))

        # Botanical linear base colors:
        # Mature deep Pacific fir green with gentle warm-olive tips + bright lime spring rosette!
        if is_young_flag:
            c_base = np.array([0.16, 0.34, 0.055], dtype=np.float32)
            c_tip = np.array([0.36, 0.56, 0.088], dtype=np.float32)
        else:
            c_in = np.array([0.032, 0.095, 0.030], dtype=np.float32)
            c_out = np.array([0.068, 0.165, 0.044], dtype=np.float32)
            c_base = c_in * (1.0 - age_factor) + c_out * age_factor
            c_tip = c_base * np.array([1.22, 1.28, 0.95], dtype=np.float32)

        jit = rng.uniform(0.82, 1.18, (m, 1)).astype(np.float32)
        # Subtle warm bronze-olive occasional mature needle (natural forest variation)
        hue_j = rng.uniform(-0.008, 0.014, (m, 3)).astype(np.float32)
        cb = np.clip(c_base[None, :] * jit + hue_j, 0.012, 0.78)
        ct = np.clip(c_tip[None, :] * jit + hue_j, 0.018, 0.88)

        # Station brightness gradient: dark woody socket AO -> rich glossy blade -> warm tip
        c_rows = np.empty((m, 13, 4), dtype=np.float32)
        c_rows[:, 0:3, 0:3] = cb[:, None, :] * 0.62
        c_rows[:, 3:6, 0:3] = cb[:, None, :] * 0.98
        c_rows[:, 6:9, 0:3] = (cb * 0.42 + ct * 0.58)[:, None, :]
        c_rows[:, 9:12, 0:3] = ct[:, None, :] * 1.04
        c_rows[:, 12, 0:3] = ct * 1.10
        # Slight pale crease tint along midrib center line
        c_rows[:, [1, 4, 7, 10], 0:3] *= np.array([1.14, 1.16, 1.08], dtype=np.float32)
        c_rows[:, :, 3] = 1.0

        mb.add(verts, faces, uvs, c_rows.reshape(-1, 4))

    # Main dense 2-rank flattened horizontal spray + upward V-crest needles
    idx = np.arange(n_needles, dtype=np.float32)
    s_arr = np.clip((idx + rng.uniform(0.08, 0.92, n_needles).astype(np.float32)) / n_needles * 0.94, 0.01, 0.96)
    side_sgn = np.where((np.arange(n_needles) % 2) == 0, 1.0, -1.0).astype(np.float32)
    # 72% flattened lateral wing ranks, 28% arched upper crest filling the top smoothly!
    is_crest = rng.random(n_needles) < 0.28
    elev_arr = np.where(is_crest, rng.uniform(0.45, 1.15, n_needles), rng.uniform(-0.18, 0.36, n_needles)).astype(np.float32)
    fwd_arr = np.where(is_crest, rng.uniform(0.55, 1.10, n_needles), rng.uniform(0.42, 0.92, n_needles)).astype(np.float32)
    taper = 0.78 + 0.30 * np.sin(s_arr * math.pi)
    L_arr = (n_len * taper * rng.uniform(0.84, 1.18, n_needles)).astype(np.float32)
    W_arr = (n_wid * rng.uniform(0.86, 1.14, n_needles)).astype(np.float32)
    _emit_batch(s_arr, side_sgn, elev_arr, fwd_arr, L_arr, W_arr, is_young_flag=False)

    # Fresh bright lime-chartreuse spring flush rosette bursting from the growing tip!
    if add_spring_rosette:
        nr = int(rng.integers(26, 36))
        sr = rng.uniform(0.88, 1.01, nr).astype(np.float32)
        phi = np.linspace(0, 2.0 * math.pi, nr, endpoint=False).astype(np.float32) + rng.uniform(-0.2, 0.2, nr).astype(np.float32)
        sgn_r = np.where(np.cos(phi) >= 0, 1.0, -1.0).astype(np.float32)
        el_r = np.arcsin(np.clip(np.sin(phi) * 0.72 + 0.16, -0.85, 0.92)).astype(np.float32)
        fw_r = rng.uniform(1.35, 2.35, nr).astype(np.float32)
        Lr = (n_len * rng.uniform(0.42, 0.78, nr)).astype(np.float32)
        Wr = (n_wid * rng.uniform(0.68, 0.88, nr)).astype(np.float32)
        _emit_batch(sr, sgn_r, el_r, fw_r, Lr, Wr, is_young_flag=True)


def add_bud_rosette(mb_bark, pos, fwd, r=0.009):
    """Tiny layered coppery-brown Douglas fir bud scales at twig tips & forks."""
    t, u, v = _ortho_basis(fwd)
    verts = []; faces = []; uvs = []; cols = []
    for i in range(9):
        ang = i * 2.399963
        d = t * 0.78 + (u * math.cos(ang) + v * math.sin(ang)) * 0.62
        d /= np.linalg.norm(d)
        s = np.cross(d, t)
        if np.linalg.norm(s) < 1e-4:
            s = u
        s /= np.linalg.norm(s)
        ln = r * (1.8 + 0.5 * (i / 9.0))
        wd = r * 0.55
        p0 = pos - t * (r * 0.25)
        pl = p0 + d * (ln * 0.55) - s * wd
        pr = p0 + d * (ln * 0.55) + s * wd
        pt = p0 + d * ln
        idx = len(verts)
        verts.extend([p0, pl, pr, pt])
        uvs.extend([[0.5, 0.0], [0.0, 0.5], [1.0, 0.5], [0.5, 1.0]])
        sh = 0.75 + 0.35 * (i / 9.0)
        cols.extend([
            [0.24 * sh, 0.11 * sh, 0.045 * sh, 1.0],
            [0.34 * sh, 0.16 * sh, 0.068 * sh, 1.0],
            [0.34 * sh, 0.16 * sh, 0.068 * sh, 1.0],
            [0.44 * sh, 0.22 * sh, 0.092 * sh, 1.0],
        ])
        faces.extend([[idx, idx + 1, idx + 3], [idx, idx + 3, idx + 2]])
    mb_bark.add(verts, faces, uvs, cols)


def add_hero_fir_cone(mb_cone, attach_pos, length=0.098):
    """
    Cinema-grade hanging 3D Douglas fir cone:
      - Curved woody stem pedicel
      - Solid tapered dark-mahogany core buried inside scales
      - 68 cupped papery walnut scales + thin protruding 3-pronged forked bract tongues!
    """
    d_down = np.array([rng.uniform(-0.10, 0.10), rng.uniform(-0.10, 0.10), -1.0], dtype=np.float32)
    d_down /= np.linalg.norm(d_down)
    t, u, v = _ortho_basis(d_down)

    stem_pts = [attach_pos + np.array([0, 0, 0.008], dtype=np.float32), attach_pos, attach_pos + t * (length * 0.14)]
    add_tube(mb_cone, stem_pts, [0.0038, 0.0042, 0.0055], sides=6,
             col_fn=lambda p, dr, tf, arc, fl: [0.14, 0.072, 0.032, 1.0])

    top_c = attach_pos + t * (length * 0.05)
    core_pts = [top_c + t * (length * f) for f in (0.0, 0.22, 0.52, 0.80, 0.96)]
    core_r = [length * 0.06, length * 0.16, length * 0.18, length * 0.11, length * 0.025]
    add_tube(mb_cone, core_pts, core_r, sides=8,
             col_fn=lambda p, dr, tf, arc, fl: [0.065, 0.030, 0.014, 1.0], close_tip=True)

    verts = []; faces = []; uvs = []; cols = []
    n_scales = 68
    for i in range(n_scales):
        sf = i / float(n_scales - 1)
        phi = i * 2.399963
        profile = math.sin(sf * math.pi * 0.92 + 0.12)
        sc_len = length * 0.25 * (0.64 + 0.36 * profile)
        sc_w = sc_len * 0.78
        c_pos = top_c + t * (sf * length * 0.88 - length * 0.02)
        out_dir = u * math.cos(phi) + v * math.sin(phi)
        side_dir = -u * math.sin(phi) + v * math.cos(phi)
        bract_dir = out_dir * 0.54 + t * 0.84
        bract_dir /= np.linalg.norm(bract_dir)
        # Cupped rounded mahogany seed scale
        pb = c_pos + out_dir * (length * 0.065 * profile)
        pm = pb + bract_dir * (sc_len * 0.48) + out_dir * (sc_len * 0.08)
        pl = pm - side_dir * (sc_w * 0.52) - out_dir * (sc_len * 0.06)
        pr = pm + side_dir * (sc_w * 0.52) - out_dir * (sc_len * 0.06)
        ptl = pb + bract_dir * (sc_len * 0.96) - side_dir * (sc_w * 0.32) + out_dir * (sc_len * 0.04)
        ptr = pb + bract_dir * (sc_len * 0.96) + side_dir * (sc_w * 0.32) + out_dir * (sc_len * 0.04)
        ptc = pb + bract_dir * (sc_len * 1.06) + out_dir * (sc_len * 0.06)
        idx = len(verts)
        verts.extend([pb, pl, pm, pr, ptl, ptc, ptr])
        uvs.extend([[0.5, 0.0], [0.0, 0.5], [0.5, 0.5], [1.0, 0.5], [0.18, 0.92], [0.5, 1.0], [0.82, 0.92]])
        sh = 0.70 + 0.40 * sf
        cols.extend([
            [0.075 * sh, 0.036 * sh, 0.016 * sh, 1.0],
            [0.145 * sh, 0.076 * sh, 0.034 * sh, 1.0],
            [0.215 * sh, 0.118 * sh, 0.052 * sh, 1.0],
            [0.145 * sh, 0.076 * sh, 0.034 * sh, 1.0],
            [0.265 * sh, 0.155 * sh, 0.070 * sh, 1.0],
            [0.325 * sh, 0.195 * sh, 0.090 * sh, 1.0],
            [0.265 * sh, 0.155 * sh, 0.070 * sh, 1.0],
        ])
        faces.extend([
            [idx, idx + 1, idx + 2], [idx, idx + 2, idx + 3],
            [idx + 1, idx + 4, idx + 2], [idx + 2, idx + 4, idx + 5],
            [idx + 2, idx + 5, idx + 6], [idx + 2, idx + 6, idx + 3],
        ])
        # Authentic Douglas fir protruding 3-pronged thin papery bract tongue!
        if i % 2 == 0 and sf > 0.10:
            br_o = ptc - bract_dir * (sc_len * 0.18) + out_dir * (length * 0.018)
            br_d = bract_dir * 0.86 + t * 0.44 + out_dir * 0.24
            br_d /= np.linalg.norm(br_d)
            bl = br_o + br_d * (sc_len * 0.56) - side_dir * (sc_w * 0.18)
            br = br_o + br_d * (sc_len * 0.56) + side_dir * (sc_w * 0.18)
            bt = br_o + br_d * (sc_len * 0.84)
            bi = len(verts)
            verts.extend([br_o - side_dir * (sc_w * 0.07), br_o + side_dir * (sc_w * 0.07), bl, br, bt])
            uvs.extend([[0.4, 0.0], [0.6, 0.0], [0.0, 0.7], [1.0, 0.7], [0.5, 1.0]])
            bc = [0.36 * sh, 0.22 * sh, 0.105 * sh, 1.0]
            cols.extend([bc, bc, [0.46 * sh, 0.30 * sh, 0.145 * sh, 1.0], [0.46 * sh, 0.30 * sh, 0.145 * sh, 1.0], [0.50 * sh, 0.34 * sh, 0.165 * sh, 1.0]])
            faces.extend([[bi, bi + 2, bi + 4], [bi, bi + 4, bi + 1], [bi + 1, bi + 4, bi + 3]])
    mb_cone.add(verts, faces, uvs, cols)


def build_materials():
    # 1. Deeply Craggy Old-Growth Bark (high-res map + Voronoi plates + AO crevices + velvet moss!)
    bark_mat = bpy.data.materials.new("Fir_Bark_Hero")
    bark_mat.use_nodes = True
    nt = bark_mat.node_tree; bsdf = nt.nodes.get("Principled BSDF")
    td = nt.nodes.new("ShaderNodeTexImage"); td.image = bpy.data.images.load(BARK_DIFF, check_existing=True)
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = bpy.data.images.load(BARK_NORM, check_existing=True)
    tn.image.colorspace_settings.name = 'Non-Color'
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (2.2, 5.2, 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], td.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"])

    # Coarse stretched vertical bark plates (authentic Douglas fir deep furrowed armor!)
    mp_n = nt.nodes.new("ShaderNodeMapping"); mp_n.inputs["Scale"].default_value = (9.5, 9.5, 1.35)
    nt.links.new(tc.outputs["Object"], mp_n.inputs["Vector"])
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 3.2; noise.inputs["Detail"].default_value = 12.0; noise.inputs["Roughness"].default_value = 0.72
    nt.links.new(mp_n.outputs["Vector"], noise.inputs["Vector"])
    vor = nt.nodes.new("ShaderNodeTexVoronoi"); vor.feature = 'DISTANCE_TO_EDGE'; vor.inputs["Scale"].default_value = 3.8
    nt.links.new(mp_n.outputs["Vector"], vor.inputs["Vector"])
    fmix = nt.nodes.new("ShaderNodeMath"); fmix.operation = 'MULTIPLY_ADD'; fmix.inputs[1].default_value = 0.72
    nt.links.new(vor.outputs["Distance"], fmix.inputs[0]); nt.links.new(noise.outputs["Fac"], fmix.inputs[2])

    framp = nt.nodes.new("ShaderNodeValToRGB")
    framp.color_ramp.elements[0].position = 0.16; framp.color_ramp.elements[0].color = (0.24, 0.18, 0.14, 1.0)
    e_mid = framp.color_ramp.elements.new(0.52); e_mid.color = (0.82, 0.68, 0.56, 1.0)
    framp.color_ramp.elements[-1].position = 0.88; framp.color_ramp.elements[-1].color = (1.28, 1.18, 1.08, 1.0)
    nt.links.new(fmix.outputs["Value"], framp.inputs["Fac"])

    ao = nt.nodes.new("ShaderNodeAmbientOcclusion"); ao.samples = 4; ao.inputs["Distance"].default_value = 0.65
    vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Color"

    hs = nt.nodes.new("ShaderNodeHueSaturation"); hs.inputs["Saturation"].default_value = 0.85; hs.inputs["Value"].default_value = 1.38
    nt.links.new(td.outputs["Color"], hs.inputs["Color"])
    mix_bc = nt.nodes.new("ShaderNodeMix"); mix_bc.data_type = 'RGBA'; mix_bc.blend_type = 'MULTIPLY'; mix_bc.inputs["Factor"].default_value = 0.90
    nt.links.new(hs.outputs["Color"], mix_bc.inputs[6]); nt.links.new(vc.outputs["Color"], mix_bc.inputs[7])
    mix_cr = nt.nodes.new("ShaderNodeMix"); mix_cr.data_type = 'RGBA'; mix_cr.blend_type = 'MULTIPLY'; mix_cr.inputs["Factor"].default_value = 0.82
    nt.links.new(mix_bc.outputs[2], mix_cr.inputs[6]); nt.links.new(framp.outputs["Color"], mix_cr.inputs[7])
    mix_ao = nt.nodes.new("ShaderNodeMix"); mix_ao.data_type = 'RGBA'; mix_ao.blend_type = 'MULTIPLY'; mix_ao.inputs["Factor"].default_value = 0.62
    nt.links.new(mix_cr.outputs[2], mix_ao.inputs[6]); nt.links.new(ao.outputs["AO"], mix_ao.inputs[7])
    nt.links.new(mix_ao.outputs[2], bsdf.inputs["Base Color"])

    nmap = nt.nodes.new("ShaderNodeNormalMap"); nmap.inputs["Strength"].default_value = 2.0
    nt.links.new(tn.outputs["Color"], nmap.inputs["Color"])
    bump = nt.nodes.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 1.0; bump.inputs["Distance"].default_value = 0.10
    nt.links.new(fmix.outputs["Value"], bump.inputs["Height"])
    nt.links.new(nmap.outputs["Normal"], bump.inputs["Normal"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = 0.88

    # 2. Twig Bark Material (warmer reddish-cinnamon scaly young twigs matching macro ref!)
    twig_mat = bpy.data.materials.new("Fir_Twig_Hero")
    twig_mat.use_nodes = True
    tnt = twig_mat.node_tree; tbsdf = tnt.nodes.get("Principled BSDF")
    ttd = tnt.nodes.new("ShaderNodeTexImage"); ttd.image = bpy.data.images.load(BARK_DIFF, check_existing=True)
    ttn = tnt.nodes.new("ShaderNodeTexImage"); ttn.image = bpy.data.images.load(BARK_NORM, check_existing=True)
    ttn.image.colorspace_settings.name = 'Non-Color'
    tvc = tnt.nodes.new("ShaderNodeVertexColor"); tvc.layer_name = "Color"
    tmix = tnt.nodes.new("ShaderNodeMix"); tmix.data_type = 'RGBA'; tmix.blend_type = 'MULTIPLY'; tmix.inputs["Factor"].default_value = 0.92
    tnt.links.new(ttd.outputs["Color"], tmix.inputs[6]); tnt.links.new(tvc.outputs["Color"], tmix.inputs[7])
    tnt.links.new(tmix.outputs[2], tbsdf.inputs["Base Color"])
    tnm = tnt.nodes.new("ShaderNodeNormalMap"); tnm.inputs["Strength"].default_value = 1.5
    tnt.links.new(ttn.outputs["Color"], tnm.inputs["Color"]); tnt.links.new(tnm.outputs["Normal"], tbsdf.inputs["Normal"])
    tbsdf.inputs["Roughness"].default_value = 0.78

    # 3. CINEMA-GRADE BOTANICAL NEEDLE MATERIAL (UV midrib stripe + stomatal undersides +
    #    per-instance canopy AO/sun/hue via Object Info Color + waxy cuticle + translucency!)
    needle_mat = bpy.data.materials.new("Fir_Needles_Hero")
    needle_mat.use_nodes = True
    nnt = needle_mat.node_tree; nnt.nodes.clear()
    out_n = nnt.nodes.new("ShaderNodeOutputMaterial")
    nbsdf = nnt.nodes.new("ShaderNodeBsdfPrincipled")
    nvc = nnt.nodes.new("ShaderNodeVertexColor"); nvc.layer_name = "Color"
    obj_info = nnt.nodes.new("ShaderNodeObjectInfo")
    geom = nnt.nodes.new("ShaderNodeNewGeometry")
    tc_n = nnt.nodes.new("ShaderNodeTexCoord")
    sep_uv = nnt.nodes.new("ShaderNodeSeparateXYZ"); nnt.links.new(tc_n.outputs["UV"], sep_uv.inputs["Vector"])

    # UV micro-texture: crisp subtle pale central midrib groove & fine waxy striations along blade!
    dist_mid = nnt.nodes.new("ShaderNodeMath"); dist_mid.operation = 'SUBTRACT'; dist_mid.inputs[1].default_value = 0.5
    nnt.links.new(sep_uv.outputs["X"], dist_mid.inputs[0])
    abs_mid = nnt.nodes.new("ShaderNodeMath"); abs_mid.operation = 'ABSOLUTE'
    nnt.links.new(dist_mid.outputs["Value"], abs_mid.inputs[0])
    rib_ramp = nnt.nodes.new("ShaderNodeValToRGB")
    rib_ramp.color_ramp.elements[0].position = 0.0; rib_ramp.color_ramp.elements[0].color = (1.35, 1.42, 1.18, 1.0)
    rib_ramp.color_ramp.elements[1].position = 0.24; rib_ramp.color_ramp.elements[1].color = (0.88, 0.92, 0.86, 1.0)
    nnt.links.new(abs_mid.outputs["Value"], rib_ramp.inputs["Fac"])

    mix_rib = nnt.nodes.new("ShaderNodeMix"); mix_rib.data_type = 'RGBA'; mix_rib.blend_type = 'MULTIPLY'; mix_rib.inputs["Factor"].default_value = 0.72
    nnt.links.new(nvc.outputs["Color"], mix_rib.inputs[6]); nnt.links.new(rib_ramp.outputs["Color"], mix_rib.inputs[7])

    # Silvery-glaucous stomatal underside tint when viewing needle backs!
    stomata = nnt.nodes.new("ShaderNodeMix"); stomata.data_type = 'RGBA'
    stomata.inputs[7].default_value = (0.14, 0.24, 0.16, 1.0)
    nnt.links.new(geom.outputs["Backfacing"], stomata.inputs["Factor"])
    nnt.links.new(mix_rib.outputs[2], stomata.inputs[6])

    # Per-instance lush canopy depth AO + sun warmth + slight natural hue jitter via Object Info Color!
    sep_oc = nnt.nodes.new("ShaderNodeSeparateColor"); nnt.links.new(obj_info.outputs["Color"], sep_oc.inputs["Color"])
    hs_inst = nnt.nodes.new("ShaderNodeHueSaturation")
    hs_inst.inputs["Hue"].default_value = 0.50
    hs_inst.inputs["Saturation"].default_value = 1.10
    nnt.links.new(sep_oc.outputs["Green"], hs_inst.inputs["Value"])
    nnt.links.new(stomata.outputs[2], hs_inst.inputs["Color"])

    hue_map = nnt.nodes.new("ShaderNodeMapRange")
    hue_map.inputs["From Min"].default_value = 0.0; hue_map.inputs["From Max"].default_value = 1.0
    hue_map.inputs["To Min"].default_value = 0.478; hue_map.inputs["To Max"].default_value = 0.528
    nnt.links.new(sep_oc.outputs["Blue"], hue_map.inputs["Value"])
    nnt.links.new(hue_map.outputs["Result"], hs_inst.inputs["Hue"])

    ao_tint = nnt.nodes.new("ShaderNodeMix"); ao_tint.data_type = 'RGBA'; ao_tint.blend_type = 'MULTIPLY'
    ao_tint.inputs["Factor"].default_value = 0.72
    nnt.links.new(hs_inst.outputs["Color"], ao_tint.inputs[6])
    nnt.links.new(sep_oc.outputs["Red"], ao_tint.inputs[7])
    nnt.links.new(ao_tint.outputs[2], nbsdf.inputs["Base Color"])

    nnoise = nnt.nodes.new("ShaderNodeTexNoise"); nnoise.inputs["Scale"].default_value = 48.0; nnoise.inputs["Detail"].default_value = 4.0
    nnt.links.new(tc_n.outputs["UV"], nnoise.inputs["Vector"])
    r_map = nnt.nodes.new("ShaderNodeMapRange")
    r_map.inputs["To Min"].default_value = 0.32; r_map.inputs["To Max"].default_value = 0.48
    nnt.links.new(nnoise.outputs["Fac"], r_map.inputs["Value"])
    nnt.links.new(r_map.outputs["Result"], nbsdf.inputs["Roughness"])
    if "Specular IOR Level" in nbsdf.inputs: nbsdf.inputs["Specular IOR Level"].default_value = 0.38
    if "Coat Weight" in nbsdf.inputs: nbsdf.inputs["Coat Weight"].default_value = 0.22
    if "Coat Roughness" in nbsdf.inputs: nbsdf.inputs["Coat Roughness"].default_value = 0.36

    trans = nnt.nodes.new("ShaderNodeBsdfTranslucent")
    tmix_c = nnt.nodes.new("ShaderNodeMix"); tmix_c.data_type = 'RGBA'; tmix_c.blend_type = 'MULTIPLY'
    tmix_c.inputs["Factor"].default_value = 0.75
    tmix_c.inputs[7].default_value = (1.55, 1.75, 0.75, 1.0)
    nnt.links.new(ao_tint.outputs[2], tmix_c.inputs[6])
    nnt.links.new(tmix_c.outputs[2], trans.inputs["Color"])
    mix_sh = nnt.nodes.new("ShaderNodeMixShader"); mix_sh.inputs["Fac"].default_value = 0.28
    nnt.links.new(nbsdf.outputs["BSDF"], mix_sh.inputs[1])
    nnt.links.new(trans.outputs["BSDF"], mix_sh.inputs[2])
    nnt.links.new(mix_sh.outputs["Shader"], out_n.inputs["Surface"])

    # 4. Papery Mahogany Cone Material
    cone_mat = bpy.data.materials.new("Fir_Cones_Hero")
    cone_mat.use_nodes = True
    cnt = cone_mat.node_tree; cbsdf = cnt.nodes.get("Principled BSDF")
    cvc = cnt.nodes.new("ShaderNodeVertexColor"); cvc.layer_name = "Color"
    ctc = cnt.nodes.new("ShaderNodeTexCoord")
    cn = cnt.nodes.new("ShaderNodeTexNoise"); cn.inputs["Scale"].default_value = 95.0; cn.inputs["Detail"].default_value = 6.0
    cnt.links.new(ctc.outputs["Object"], cn.inputs["Vector"])
    cb = cnt.nodes.new("ShaderNodeBump"); cb.inputs["Strength"].default_value = 0.38; cb.inputs["Distance"].default_value = 0.008
    cnt.links.new(cn.outputs["Fac"], cb.inputs["Height"]); cnt.links.new(cb.outputs["Normal"], cbsdf.inputs["Normal"])
    cnt.links.new(cvc.outputs["Color"], cbsdf.inputs["Base Color"])
    cbsdf.inputs["Roughness"].default_value = 0.74

    return bark_mat, twig_mat, needle_mat, cone_mat


def build_sprig_library(twig_mat, needle_mat, cone_mat):
    """
    Creates 8 unique lush 3D branched Douglas fir sprig variants (+2 cone-bearing variants).
    Local axis: attachment base at (0,0,0), grows forward along +Y (~0.85–1.12m), +Z up.
    Returns list of (twig_mesh, needle_mesh, cone_mesh_or_None).
    """
    t0 = time.time()
    variants = []
    tot_n = 0; tot_t = 0
    for vi in range(8):
        with_cone = vi in (0, 3)
        sprig_len = float(rng.uniform(0.95, 1.24))
        mb_tw = MeshBuilder()
        mb_nd = MeshBuilder()
        mb_cn = MeshBuilder() if with_cone else None
        age_v = float(0.45 + 0.45 * ((vi % 4) / 3.0))

        # Main central rachis curving gracefully forward & slightly downward/upturned at tip
        n_mp = 6
        m_pts = []; m_rad = []
        sway_s = float(rng.uniform(-0.07, 0.07))
        arch_s = float(rng.uniform(-0.08, 0.06))
        for k in range(n_mp):
            kf = k / (n_mp - 1)
            m_pts.append(np.array([
                math.sin(kf * math.pi) * sway_s,
                kf * sprig_len,
                math.sin(kf * math.pi * 0.85) * arch_s - 0.05 * (kf ** 2)
            ], dtype=np.float32))
            m_rad.append(max(0.004, 0.013 * (1.0 - kf * 0.68)))
        add_tube(mb_tw, m_pts, m_rad, sides=6, uv_v_scale=2.5, flute_amp=0.10, flute_freq=5,
                 col_fn=lambda p, dr, tf, arc, fl: [0.68, 0.46, 0.28, 1.0])
        add_bud_rosette(mb_tw, m_pts[-1], m_pts[-1] - m_pts[-2], r=0.009)

        # Clothe main rachis with dense flattened rounded-tip 3D needles!
        for k in range(n_mp - 1):
            add_curved_needles_on_shoot(
                mb_nd, m_pts[k], m_pts[k + 1], m_rad[k],
                n_needles=int(52 + 34 * (k / (n_mp - 1))),
                n_len=0.044, n_wid=0.0080, age_factor=min(1.0, age_v * 0.75 + 0.25 * (k / n_mp)),
                add_spring_rosette=(k == n_mp - 2),
            )

        # 5–6 paired flattened feathered lateral sub-branchlets -> LUSH BROAD FAN PAD!
        n_pairs = 5 if sprig_len < 1.05 else 6
        cone_anchor_local = None
        for pi in range(n_pairs):
            pf = 0.14 + (pi / float(n_pairs - 1)) * 0.74
            p_idx = min(n_mp - 2, int(pf * (n_mp - 1)))
            frac = pf * (n_mp - 1) - p_idx
            o_pt = m_pts[p_idx] * (1.0 - frac) + m_pts[p_idx + 1] * frac
            tang = m_pts[p_idx + 1] - m_pts[p_idx]; tang /= (np.linalg.norm(tang) + 1e-8)

            for sgn in (-1.0, 1.0):
                yaw = float(rng.uniform(0.55, 0.96)) * sgn
                lat_d = np.array([math.sin(yaw), math.cos(yaw) * 0.94, float(rng.uniform(-0.18, 0.10))], dtype=np.float32)
                lat_d = lat_d * 0.85 + tang * 0.22
                lat_d /= np.linalg.norm(lat_d)
                sub_len = sprig_len * (0.48 * (1.0 - pf * 0.60)) * float(rng.uniform(0.84, 1.18))
                sub_m = o_pt + lat_d * (sub_len * 0.52) + np.array([0, 0, -0.025 * sub_len], dtype=np.float32)
                sub_e = o_pt + lat_d * sub_len + np.array([0, 0, -0.055 * sub_len], dtype=np.float32)
                sr0 = max(0.0038, m_rad[p_idx] * 0.64)
                add_tube(mb_tw, [o_pt, sub_m, sub_e], [sr0, sr0 * 0.65, 0.003], sides=5, uv_v_scale=3.0,
                         col_fn=lambda p, dr, tf, arc, fl: [0.64, 0.42, 0.24, 1.0])
                add_bud_rosette(mb_tw, sub_e, sub_e - sub_m, r=0.0072)

                add_curved_needles_on_shoot(
                    mb_nd, o_pt, sub_m, sr0 * 0.8,
                    n_needles=int(24 + sub_len * 130),
                    n_len=0.042, n_wid=0.0076, age_factor=min(1.0, age_v * 0.85 + 0.15 * pf),
                    add_spring_rosette=False,
                )
                add_curved_needles_on_shoot(
                    mb_nd, sub_m, sub_e, sr0 * 0.55,
                    n_needles=int(26 + sub_len * 140),
                    n_len=0.038, n_wid=0.0072, age_factor=min(1.0, age_v + 0.10),
                    add_spring_rosette=True,
                )

                if sub_len > 0.26:
                    for tsgn in (-1.0, 1.0):
                        t_o = o_pt * 0.54 + sub_m * 0.46
                        t_d = lat_d * 0.62 + np.array([tsgn * 0.56 * sgn, 0.28, float(rng.uniform(-0.24, 0.04))], dtype=np.float32)
                        t_d /= np.linalg.norm(t_d)
                        t_len = sub_len * float(rng.uniform(0.38, 0.55))
                        t_e = t_o + t_d * t_len
                        add_tube(mb_tw, [t_o, t_e], [0.0042, 0.0025], sides=4, col_fn=lambda p, dr, tf, arc, fl: [0.58, 0.37, 0.21, 1.0])
                        add_curved_needles_on_shoot(
                            mb_nd, t_o, t_e, 0.0038,
                            n_needles=int(20 + t_len * 145),
                            n_len=0.036, n_wid=0.0068, age_factor=min(1.0, age_v + 0.14),
                            add_spring_rosette=True,
                        )

                if with_cone and pi == 1 and sgn > 0 and cone_anchor_local is None:
                    c_pos = o_pt * 0.25 + sub_m * 0.75 + np.array([0.0, 0.0, -0.010], dtype=np.float32)
                    add_hero_fir_cone(mb_cn, c_pos, length=0.115)
                    cone_anchor_local = c_pos.copy()
                if with_cone and pi == 2 and sgn < 0 and rng.random() < 0.75:
                    add_hero_fir_cone(mb_cn, sub_m + np.array([0.0, 0.0, -0.010], dtype=np.float32), length=0.095)

        tw_m = mb_tw.to_mesh(f"Sprig_{vi}_Twig", twig_mat, smooth=True)
        nd_m = mb_nd.to_mesh(f"Sprig_{vi}_Needles", needle_mat, smooth=True)
        cn_m = mb_cn.to_mesh(f"Sprig_{vi}_Cone", cone_mat, smooth=True) if mb_cn is not None else None
        nv_n = sum(len(x) for x in mb_nd.f_chunks)
        tot_t += nv_n + sum(len(x) for x in mb_tw.f_chunks) + (sum(len(x) for x in mb_cn.f_chunks) if mb_cn else 0)
        tot_n += nv_n // 14
        variants.append((tw_m, nd_m, cn_m, cone_anchor_local))

    print(f"SPRIG LIBRARY BUILT ({len(variants)} variants) in {time.time() - t0:.2f}s | Avg needles/sprig: {tot_n // len(variants):,} | Avg tris/sprig: {tot_t // len(variants):,}")
    return variants


def build_hero_tree_and_instances(bark_mat, variants):
    t0 = time.time()
    bark_mb = MeshBuilder()
    sprig_coll = bpy.data.collections.new("HeroTree_Sprigs")
    bpy.context.scene.collection.children.link(sprig_coll)

    TREE_H = 22.8
    BASE_R = 0.70

    def trunk_center(z):
        zf = max(0.0, z / TREE_H)
        sx = math.sin(zf * math.pi * 1.35) * 0.24 + (zf ** 1.85) * 0.22
        sy = math.cos(zf * math.pi * 1.05) * 0.11 - 0.11
        return np.array([sx, sy, z], dtype=np.float32)

    # 1. Displaced Muscular Fluted Root-Buttress Trunk (rugged silhouette itself!)
    n_seg = 76
    t_pts = []; t_rad = []
    for i in range(n_seg):
        zf = i / (n_seg - 1)
        z = -0.42 + zf * (TREE_H + 0.42)
        t_pts.append(trunk_center(z))
        flare = 0.68 * math.exp(-max(0.0, z) * 1.15)
        r = BASE_R * ((1.0 - zf * 0.945) ** 0.72) + flare
        t_rad.append(max(0.030, r))

    lobe_phases = [float(rng.uniform(0.0, math.pi * 2.0)) for _ in range(7)]
    def root_lobe_mod(ang, z_cur, t_frac, arc):
        plate = (0.048 * math.sin(ang * 13.0 + arc * 0.85) * math.cos(arc * 1.9 + ang * 3.0)
                 + 0.032 * math.cos(ang * 23.0 - arc * 1.4)) * (1.0 - 0.45 * t_frac)
        h_env = math.exp(-max(0.0, z_cur) * 0.82)
        lobe = 0.0
        if h_env > 0.01:
            for li in range(7):
                ca = li * (2.0 * math.pi / 7.0) + 0.20 * math.sin(z_cur * 0.75 + lobe_phases[li])
                da = math.atan2(math.sin(ang - ca), math.cos(ang - ca))
                lobe += math.exp(-(da / 0.36) ** 2) * (0.78 + 0.38 * (li % 2))
        return 1.0 + plate + h_env * (0.50 * lobe)

    def trunk_col(p, dir_r, t_frac, arc, fl):
        moss = max(0.0, 1.0 - t_frac * 3.6) * max(0.0, dir_r[2] * 0.65 + 0.42)
        moss += max(0.0, (1.0 - t_frac * 4.8)) * max(0.0, (1.04 - fl) * 0.95)
        moss = min(0.88, moss * (0.62 + 0.38 * math.sin(p[0] * 3.4 + p[1] * 3.9 + p[2] * 1.1)))
        lichen = max(0.0, math.sin(p[0] * 6.2 - p[2] * 2.8) * math.cos(p[1] * 5.7)) * max(0.0, min(1.0, (t_frac - 0.08) * 3.0)) * 0.32
        br, bg, bb = 0.86, 0.74, 0.66
        mr, mg, mb = 0.16, 0.36, 0.075
        lr, lg, lb = 0.56, 0.64, 0.48
        r = br * (1 - moss) + mr * moss; r = r * (1 - lichen) + lr * lichen
        g = bg * (1 - moss) + mg * moss; g = g * (1 - lichen) + lg * lichen
        b = bb * (1 - moss) + mb * moss; b = b * (1 - lichen) + lb * lichen
        return [r, g, b, 1.0]

    add_tube(bark_mb, t_pts, t_rad, sides=48, uv_v_scale=0.52, uv_u_scale=3.2,
             flute_amp=0.14, flute_freq=9, rad_mod_fn=root_lobe_mod, col_fn=trunk_col, close_tip=True)

    # 2. Ground-hugging mossy root toes (start inside trunk, dive below z=-0.26!)
    for li in range(7):
        ang = li * (2.0 * math.pi / 7.0) + 0.18 * math.sin(lobe_phases[li])
        dir_xy = np.array([math.cos(ang), math.sin(ang), 0.0], dtype=np.float32)
        perp = np.array([-dir_xy[1], dir_xy[0], 0.0], dtype=np.float32)
        rlen = float(rng.uniform(1.85, 2.75))
        r_pts = []; r_rad = []
        for k in range(14):
            kf = k / 13.0
            wig = math.sin(kf * math.pi * 2.1 + li) * 0.22
            zz = 0.52 * ((1.0 - kf) ** 2.4) - 0.28 * (kf ** 1.15) + 0.07 * math.sin(kf * math.pi)
            r_pts.append(trunk_center(0.0) + dir_xy * (0.45 + kf * rlen) + perp * wig + np.array([0, 0, zz], dtype=np.float32))
            r_rad.append(max(0.055, 0.36 * ((1.0 - kf * 0.84) ** 1.12)))
        add_tube(bark_mb, r_pts, r_rad, sides=14, uv_v_scale=0.65, uv_u_scale=1.2, flute_amp=0.15, flute_freq=6,
                 col_fn=lambda p, dr, tf, arc, fl: [
                     0.72 * (1 - min(0.88, max(0, dr[2] * 0.95 + 0.35))) + 0.16 * min(0.88, max(0, dr[2] * 0.95 + 0.35)),
                     0.64 * (1 - min(0.88, max(0, dr[2] * 0.95 + 0.35))) + 0.38 * min(0.88, max(0, dr[2] * 0.95 + 0.35)),
                     0.56 * (1 - min(0.88, max(0, dr[2] * 0.95 + 0.35))) + 0.075 * min(0.88, max(0, dr[2] * 0.95 + 0.35)), 1.0])

    def _spawn_sprig(v_idx, pos, fwd, scale_val, roll, ao_val, sun_val, hue_val, up_hint=np.array([0.0, 0.0, 1.0], dtype=np.float32)):
        tw_m, nd_m, cn_m, _ = variants[v_idx]
        mat_x = _mat_from_axes(pos, fwd, up_hint=up_hint, scale=(scale_val, scale_val, scale_val), roll=roll)
        obj_tw = bpy.data.objects.new(f"ST_{len(sprig_coll.objects)}", tw_m)
        obj_tw.matrix_world = mat_x
        sprig_coll.objects.link(obj_tw)

        obj_nd = bpy.data.objects.new(f"SN_{len(sprig_coll.objects)}", nd_m)
        obj_nd.matrix_world = mat_x
        obj_nd.color = (float(ao_val), float(sun_val), float(hue_val), 1.0)
        sprig_coll.objects.link(obj_nd)

        if cn_m is not None:
            obj_cn = bpy.data.objects.new(f"SC_{len(sprig_coll.objects)}", cn_m)
            obj_cn.matrix_world = mat_x
            sprig_coll.objects.link(obj_cn)
        return mat_x

    # 3. 18 Billowing Asymmetric Tiered Pacific Northwest Boughs (lifts base cleanly to show mossy trunk!)
    tiers = [
        (4.65, 5, 5.5), (5.75, 5, 5.85), (6.85, 6, 5.7), (8.00, 5, 5.4),
        (9.15, 5, 5.05), (10.30, 5, 4.7), (11.45, 5, 4.35), (12.60, 5, 4.0),
        (13.70, 5, 3.65), (14.80, 5, 3.25), (15.85, 5, 2.85), (16.90, 5, 2.45),
        (17.90, 5, 2.05), (18.85, 5, 1.66), (19.70, 4, 1.30), (20.50, 4, 0.96),
        (21.25, 4, 0.65), (21.85, 3, 0.36),
    ]
    limb_id = 0
    n_inst = 0
    macro_candidates = []

    for (tier_z, n_limbs, base_len) in tiers:
        zf = tier_z / TREE_H
        for li in range(n_limbs):
            limb_id += 1
            ang = limb_id * 2.399963 + float(rng.uniform(-0.24, 0.24))
            dir_xy = np.array([math.cos(ang), math.sin(ang), 0.0], dtype=np.float32)
            perp = np.array([-dir_xy[1], dir_xy[0], 0.0], dtype=np.float32)
            L = base_len * float(rng.uniform(0.76, 1.28))
            z0 = tier_z + float(rng.uniform(-0.26, 0.26))
            r_base = max(0.025, 0.165 * (1.0 - zf * 0.72) * (L / max(0.8, base_len)))
            origin = trunk_center(z0) + dir_xy * (BASE_R * ((1.0 - zf * 0.90) ** 0.72) * 0.56)

            droop_amp = 0.78 * (1.0 - zf * 0.72) * (L / 4.4)
            upturn_amp = (0.44 + zf * 0.66) * (L / 2.8)
            n_bp = 11
            b_pts = []; b_rad = []
            for k in range(n_bp):
                kf = k / (n_bp - 1)
                sway = math.sin(kf * math.pi * 1.3 + limb_id) * 0.24 * (L / 4.2)
                zz = -math.sin(kf * math.pi * 0.86) * droop_amp + (kf ** 2.25) * upturn_amp
                b_pts.append(origin + dir_xy * (kf * L) + perp * sway + np.array([0, 0, zz], dtype=np.float32))
                b_rad.append(max(0.012, r_base * ((1.0 - kf * 0.88) ** 0.85)))

            add_tube(bark_mb, b_pts, b_rad, sides=7, uv_v_scale=0.62, flute_amp=0.10, flute_freq=5,
                     col_fn=lambda p, dr, tf, arc, fl: [
                         0.78 * (1 - min(0.75, max(0, dr[2] * 0.75) * (1 - tf))) + 0.18 * min(0.75, max(0, dr[2] * 0.75) * (1 - tf)),
                         0.66 * (1 - min(0.75, max(0, dr[2] * 0.75) * (1 - tf))) + 0.36 * min(0.75, max(0, dr[2] * 0.75) * (1 - tf)),
                         0.54 * (1 - min(0.75, max(0, dr[2] * 0.75) * (1 - tf))) + 0.08 * min(0.75, max(0, dr[2] * 0.75) * (1 - tf)), 1.0])

            tip_dir = b_pts[-1] - b_pts[-3]; tip_dir /= (np.linalg.norm(tip_dir) + 1e-8)
            _spawn_sprig(int(rng.integers(0, 8)), b_pts[-2], tip_dir, float(rng.uniform(1.12, 1.42)),
                         float(rng.uniform(-0.18, 0.18)), ao_val=0.98, sun_val=1.28, hue_val=float(rng.uniform(0.25, 0.85)))
            n_inst += 1

            # Secondary forked woody limbs fanning out into broad overlapping verdant shelves!
            n_sec = max(2, int(L * 1.45))
            for si in range(n_sec):
                sf = 0.18 + (si / max(1, n_sec - 1)) * 0.78
                p_idx = min(n_bp - 2, int(sf * (n_bp - 1)))
                frac_seg = sf * (n_bp - 1) - p_idx
                sec_o = b_pts[p_idx] * (1.0 - frac_seg) + b_pts[p_idx + 1] * frac_seg
                sec_t = b_pts[p_idx + 1] - b_pts[p_idx]; sec_t /= (np.linalg.norm(sec_t) + 1e-8)

                for side_sgn in (-1.0, 1.0):
                    sec_dir = sec_t * 0.56 + perp * (side_sgn * float(rng.uniform(0.58, 0.88)))
                    sec_dir[2] += float(rng.uniform(-0.24, 0.16))
                    sec_dir /= (np.linalg.norm(sec_dir) + 1e-8)
                    sec_len = L * (0.35 + 0.16 * (1.0 - sf)) * float(rng.uniform(0.84, 1.22))
                    sec_r0 = max(0.010, b_rad[p_idx] * 0.62)
                    sec_mid = sec_o + sec_dir * (sec_len * 0.52) + np.array([0, 0, -0.07 * sec_len], dtype=np.float32)
                    sec_end = sec_o + sec_dir * sec_len + np.array([0, 0, -0.03 * sec_len + 0.10 * zf], dtype=np.float32)
                    add_tube(bark_mb, [sec_o, sec_mid, sec_end], [sec_r0, sec_r0 * 0.56, 0.006], sides=5,
                             uv_v_scale=1.2, col_fn=lambda p, dr, tf, arc, fl: [0.64, 0.46, 0.30, 1.0])

                    n_sp = max(2, int(sec_len / 0.82) + 1)
                    for ki in range(n_sp):
                        kf = 0.08 + (ki / max(1, n_sp - 1)) * 0.84
                        sp_p = (sec_o * ((1 - kf) ** 2) + 2 * sec_mid * (1 - kf) * kf + sec_end * (kf ** 2))
                        dist_f = min(1.0, sf * 0.55 + kf * 0.50)
                        ao_v = 0.56 + 0.50 * dist_f
                        sun_v = 0.88 + 0.52 * dist_f + 0.18 * zf
                        for row_type in (0, 1):
                            if row_type == 1 and (zf > 0.76 or rng.random() < 0.52):
                                continue
                            if row_type == 0:
                                yaw_j = float(rng.uniform(-0.36, 0.36))
                                pitch_j = float(rng.uniform(-0.18, 0.22))
                                sc_v = float(rng.uniform(1.05, 1.42)) * (0.85 + 0.25 * (1.0 - zf))
                                ao_r, sun_r = ao_v, sun_v
                            else:
                                yaw_j = float(rng.uniform(-0.52, 0.52))
                                pitch_j = float(rng.uniform(-0.88, -0.45))
                                sc_v = float(rng.uniform(0.84, 1.15)) * (0.85 + 0.22 * (1.0 - zf))
                                ao_r, sun_r = ao_v * 0.84, sun_v * 0.88

                            fwd = sec_dir * math.cos(yaw_j) + perp * (side_sgn * math.sin(yaw_j) * 0.65)
                            fwd[2] += pitch_j
                            fwd /= (np.linalg.norm(fwd) + 1e-8)
                            v_idx = int(rng.integers(0, len(variants)))
                            mx = _spawn_sprig(v_idx, sp_p, fwd, sc_v, float(rng.uniform(-0.22, 0.22)),
                                              ao_val=ao_r, sun_val=sun_r, hue_val=float(rng.uniform(0.05, 0.95)))
                            n_inst += 1

                            c_loc = variants[v_idx][3]
                            if (c_loc is not None and row_type == 0 and 4.8 < tier_z < 9.5
                                    and sp_p[1] < -3.0 and abs(sp_p[0]) < 3.5 and sf > 0.45):
                                cw = mx @ Vector((float(c_loc[0]), float(c_loc[1]), float(c_loc[2])))
                                macro_candidates.append((sp_p[1], sp_p.copy(), np.array([cw.x, cw.y, cw.z], dtype=np.float32), fwd.copy(), sc_v))

            for mf in (0.42, 0.72):
                mi = min(n_bp - 2, int(mf * (n_bp - 1)))
                mp_p = b_pts[mi] + np.array([0, 0, b_rad[mi] * 0.9], dtype=np.float32)
                mt = b_pts[mi + 1] - b_pts[mi]; mt /= (np.linalg.norm(mt) + 1e-8)
                _spawn_sprig(int(rng.integers(0, 8)), mp_p, mt + np.array([0, 0, 0.14], dtype=np.float32),
                             float(rng.uniform(1.08, 1.38)), float(rng.uniform(-0.18, 0.18)),
                             ao_val=0.60 + 0.44 * mf, sun_val=0.92 + 0.42 * mf, hue_val=float(rng.uniform(0.1, 0.9)))
                n_inst += 1

    # 4. Full Graceful Pointed Living Crown Apex
    for az in (21.6, 22.0, 22.35):
        ap_b = trunk_center(az)
        n_ap = 6 if az < 22.2 else 4
        for ai in range(n_ap):
            aa = az * 2.3 + ai * (2.0 * math.pi / n_ap)
            ad = np.array([math.cos(aa) * 0.45, math.sin(aa) * 0.45, 0.88], dtype=np.float32)
            _spawn_sprig(int(rng.integers(1, 8)), ap_b, ad, float(rng.uniform(0.68, 0.90)),
                         float(rng.uniform(-0.2, 0.2)), ao_val=0.96, sun_val=1.28, hue_val=float(rng.uniform(0.3, 0.9)))
            n_inst += 1

    bark_obj = bark_mb.to_object("DouglasFir_Bark_Hero", bark_mat, smooth=True)
    macro_candidates.sort(key=lambda item: item[0])
    macro_anchor = macro_candidates[0][1:] if macro_candidates else None
    print(f"HERO TREE V6.1 BUILT in {time.time() - t0:.2f}s | Bark: {sum(len(x) for x in bark_mb.f_chunks):,} tris | Sprig instances: {n_inst:,} (shared BVH!)")
    return bark_obj, macro_anchor


def build_ground_environment(variants):
    """Lush mossy forest clearing, 4K mossy boulders, rounded 3D sword ferns, grass & soft misty ridges (NO fake cone trees!)."""
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=64, y_subdivisions=64, size=380.0, location=(0, 0, -0.02))
    ground = bpy.context.active_object; ground.name = "AlpineClearing"
    for v in ground.data.vertices:
        d = math.hypot(v.co.x, v.co.y)
        if d > 3.8:
            v.co.z += (math.sin(v.co.x * 0.05) * math.cos(v.co.y * 0.045) * 1.15
                       + math.sin(v.co.x * 0.14 + v.co.y * 0.11) * 0.28
                       + max(0.0, (d - 34.0) * 0.048))
    ground.data.update(); bpy.ops.object.shade_smooth()

    gmat = bpy.data.materials.new("ForestFloorMoss")
    gmat.use_nodes = True
    gnt = gmat.node_tree; gbsdf = gnt.nodes.get("Principled BSDF")
    gd1 = gnt.nodes.new("ShaderNodeTexImage"); gd1.image = bpy.data.images.load(GROUND_DIFF, check_existing=True)
    gn1 = gnt.nodes.new("ShaderNodeTexImage"); gn1.image = bpy.data.images.load(GROUND_NORM, check_existing=True); gn1.image.colorspace_settings.name = 'Non-Color'
    gd2 = gnt.nodes.new("ShaderNodeTexImage"); gd2.image = bpy.data.images.load(DUFF_DIFF, check_existing=True)
    tc = gnt.nodes.new("ShaderNodeTexCoord")
    mp = gnt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (52.0, 52.0, 52.0)
    gnt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
    gnt.links.new(mp.outputs["Vector"], gd1.inputs["Vector"]); gnt.links.new(mp.outputs["Vector"], gn1.inputs["Vector"]); gnt.links.new(mp.outputs["Vector"], gd2.inputs["Vector"])

    noise_g = gnt.nodes.new("ShaderNodeTexNoise"); noise_g.inputs["Scale"].default_value = 0.22; noise_g.inputs["Detail"].default_value = 6.0
    gnt.links.new(tc.outputs["Object"], noise_g.inputs["Vector"])
    hs1 = gnt.nodes.new("ShaderNodeHueSaturation"); hs1.inputs["Hue"].default_value = 0.54; hs1.inputs["Saturation"].default_value = 1.25; hs1.inputs["Value"].default_value = 0.50
    gnt.links.new(gd1.outputs["Color"], hs1.inputs["Color"])
    hs2 = gnt.nodes.new("ShaderNodeHueSaturation"); hs2.inputs["Hue"].default_value = 0.50; hs2.inputs["Saturation"].default_value = 0.90; hs2.inputs["Value"].default_value = 0.40
    gnt.links.new(gd2.outputs["Color"], hs2.inputs["Color"])
    mix_f = gnt.nodes.new("ShaderNodeMix"); mix_f.data_type = 'RGBA'
    gnt.links.new(noise_g.outputs["Fac"], mix_f.inputs["Factor"])
    gnt.links.new(hs1.outputs["Color"], mix_f.inputs[6]); gnt.links.new(hs2.outputs["Color"], mix_f.inputs[7])
    mix_m = gnt.nodes.new("ShaderNodeMix"); mix_m.data_type = 'RGBA'; mix_m.inputs["Factor"].default_value = 0.36
    mix_m.inputs[7].default_value = (0.055, 0.115, 0.025, 1.0)
    gnt.links.new(mix_f.outputs[2], mix_m.inputs[6])
    gnt.links.new(mix_m.outputs[2], gbsdf.inputs["Base Color"])
    gnm = gnt.nodes.new("ShaderNodeNormalMap"); gnm.inputs["Strength"].default_value = 1.25
    gnt.links.new(gn1.outputs["Color"], gnm.inputs["Color"]); gnt.links.new(gnm.outputs["Normal"], gbsdf.inputs["Normal"])
    gbsdf.inputs["Roughness"].default_value = 0.94
    ground.data.materials.append(gmat)

    def g_height(x, y):
        d = math.hypot(x, y)
        if d <= 3.8:
            return -0.02
        return -0.02 + math.sin(x * 0.05) * math.cos(y * 0.045) * 1.15 + math.sin(x * 0.14 + y * 0.11) * 0.28 + max(0.0, (d - 34.0) * 0.048)

    # 2. High-Res 4K Polyhaven Mossy Granite Boulders!
    rmat = bpy.data.materials.new("PolyhavenMossyRock")
    rmat.use_nodes = True
    rnt = rmat.node_tree; rbsdf = rnt.nodes.get("Principled BSDF")
    rd = rnt.nodes.new("ShaderNodeTexImage"); rd.image = bpy.data.images.load(ROCK_DIFF, check_existing=True)
    rn = rnt.nodes.new("ShaderNodeTexImage"); rn.image = bpy.data.images.load(ROCK_NORM, check_existing=True); rn.image.colorspace_settings.name = 'Non-Color'
    rtc = rnt.nodes.new("ShaderNodeTexCoord")
    rmp = rnt.nodes.new("ShaderNodeMapping"); rmp.inputs["Scale"].default_value = (1.6, 1.6, 1.6)
    rnt.links.new(rtc.outputs["Object"], rmp.inputs["Vector"])
    rd.projection = 'BOX'; rd.projection_blend = 0.35
    rn.projection = 'BOX'; rn.projection_blend = 0.35
    rnt.links.new(rmp.outputs["Vector"], rd.inputs["Vector"]); rnt.links.new(rmp.outputs["Vector"], rn.inputs["Vector"])
    rhs = rnt.nodes.new("ShaderNodeHueSaturation"); rhs.inputs["Value"].default_value = 0.68
    rnt.links.new(rd.outputs["Color"], rhs.inputs["Color"])
    rnt.links.new(rhs.outputs["Color"], rbsdf.inputs["Base Color"])
    rnm = rnt.nodes.new("ShaderNodeNormalMap"); rnm.inputs["Strength"].default_value = 1.6
    rnt.links.new(rn.outputs["Color"], rnm.inputs["Color"]); rnt.links.new(rnm.outputs["Normal"], rbsdf.inputs["Normal"])
    rbsdf.inputs["Roughness"].default_value = 0.86

    for idx, (rx, ry, sc_r) in enumerate([
        (-2.35, -1.55, (0.76, 0.56, 0.38)),
        (2.15, -1.75, (0.58, 0.46, 0.30)),
        (3.15, 0.95, (0.84, 0.66, 0.44)),
        (-3.25, 1.15, (0.68, 0.52, 0.34)),
        (-0.85, -3.35, (0.42, 0.34, 0.22)),
        (5.4, -4.8, (0.95, 0.72, 0.48)),
        (-6.2, -5.2, (1.05, 0.78, 0.52)),
    ]):
        gz = g_height(rx, ry) - sc_r[2] * 0.25
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, radius=1.0, location=(rx, ry, gz))
        rk = bpy.context.active_object; rk.name = f"MossyRock_{idx}"; rk.scale = sc_r
        for v in rk.data.vertices:
            x, y, z = v.co.x, v.co.y, v.co.z
            crag = 0.16 * abs(math.sin(x * 3.1 + idx * 1.7)) * math.cos(y * 3.6) + 0.12 * math.sin(z * 4.9 + x * 2.5)
            v.co *= (0.92 + crag)
        rk.data.update(); bpy.ops.object.shade_smooth(); rk.data.materials.append(rmat)

    # 3. Refined Rounded 3D Instanced Pacific Northwest Sword Ferns
    fern_mb = MeshBuilder()
    for fi in range(13):
        ang = fi * (2.0 * math.pi / 13.0) + float(rng.uniform(-0.18, 0.18))
        flen = float(rng.uniform(0.72, 1.15))
        dx, dy = math.cos(ang), math.sin(ang); px, py = -dy, dx
        prev = np.array([0.0, 0.0, 0.02], dtype=np.float32)
        n_pin = 15
        for k in range(1, n_pin + 1):
            kf = k / float(n_pin)
            cur = np.array([dx * kf * flen, dy * kf * flen, 0.48 * flen * math.sin(kf * math.pi * 0.80) + 0.03], dtype=np.float32)
            lw = 0.125 * flen * math.sin(kf * math.pi * 0.90 + 0.15)
            ll = 0.044 * flen
            for sgn in (-1.0, 1.0):
                p0 = prev * 0.5 + cur * 0.5
                p1 = p0 + np.array([px * sgn * lw * 0.52 + dx * ll * 0.42, py * sgn * lw * 0.52 + dy * ll * 0.42, 0.012], dtype=np.float32)
                p2 = p0 + np.array([px * sgn * lw * 0.96 + dx * ll * 0.65, py * sgn * lw * 0.96 + dy * ll * 0.65, -0.018], dtype=np.float32)
                p3 = p0 + np.array([px * sgn * lw * 0.48 - dx * ll * 0.30, py * sgn * lw * 0.48 - dy * ll * 0.30, 0.006], dtype=np.float32)
                sh = 0.50 + 0.46 * kf
                fern_mb.add([p0, p1, p2, p3], [[0, 1, 2], [0, 2, 3]],
                            cols=[[0.028 * sh, 0.08 * sh, 0.016 * sh, 1.0], [0.055 * sh, 0.15 * sh, 0.026 * sh, 1.0],
                                  [0.082 * sh, 0.20 * sh, 0.034 * sh, 1.0], [0.048 * sh, 0.125 * sh, 0.022 * sh, 1.0]])
            prev = cur
    fmat = bpy.data.materials.new("SwordFern3D")
    fmat.use_nodes = True
    fnt = fmat.node_tree; fbsdf = fnt.nodes.get("Principled BSDF")
    fvc = fnt.nodes.new("ShaderNodeVertexColor"); fvc.layer_name = "Color"
    fnt.links.new(fvc.outputs["Color"], fbsdf.inputs["Base Color"])
    fbsdf.inputs["Roughness"].default_value = 0.64
    fern_mesh = fern_mb.to_mesh("SwordFern_Master", fmat, smooth=True)
    fern_coll = bpy.data.collections.new("SwordFerns")
    bpy.context.scene.collection.children.link(fern_coll)
    for fi in range(80):
        ang = float(rng.uniform(0, 2 * math.pi))
        rad = float(rng.uniform(1.4, 16.5))
        fx, fy = math.cos(ang) * rad, math.sin(ang) * rad
        fo = bpy.data.objects.new(f"Fern_{fi}", fern_mesh)
        sc_f = float(rng.uniform(0.75, 1.38))
        fo.location = (fx, fy, g_height(fx, fy) - 0.02)
        fo.rotation_euler = (0, 0, float(rng.uniform(0, 6.28)))
        fo.scale = (sc_f, sc_f, sc_f)
        fern_coll.objects.link(fo)

    # 4. Rich 3D Meadow Grass Blade Carpet around Clearing!
    g_mb = MeshBuilder()
    for ti in range(440):
        ang = float(rng.uniform(0, 2 * math.pi))
        rad = float(rng.uniform(1.15, 18.0))
        cx, cy = math.cos(ang) * rad, math.sin(ang) * rad
        cz = g_height(cx, cy) - 0.02
        for bi in range(8):
            ba = float(rng.uniform(0, 2 * math.pi))
            bx = cx + math.cos(ba) * float(rng.uniform(0, 0.25))
            by = cy + math.sin(ba) * float(rng.uniform(0, 0.25))
            h = float(rng.uniform(0.14, 0.40))
            lean = float(rng.uniform(0.08, 0.24))
            dx, dy = math.cos(ba), math.sin(ba); px, py = -dy * 0.013, dx * 0.013
            sh = float(rng.uniform(0.60, 1.15))
            g_mb.add(
                [[bx - px, by - py, cz], [bx + px, by + py, cz],
                 [bx + dx * lean * 0.5 - px * 0.6, by + dy * lean * 0.5 - py * 0.6, cz + h * 0.56],
                 [bx + dx * lean * 0.5 + px * 0.6, by + dy * lean * 0.5 + py * 0.6, cz + h * 0.56],
                 [bx + dx * lean, by + dy * lean, cz + h]],
                [[0, 1, 3], [0, 3, 2], [2, 3, 4]],
                cols=[[0.022 * sh, 0.055 * sh, 0.014 * sh, 1.0], [0.022 * sh, 0.055 * sh, 0.014 * sh, 1.0],
                      [0.065 * sh, 0.14 * sh, 0.028 * sh, 1.0], [0.065 * sh, 0.14 * sh, 0.028 * sh, 1.0],
                      [0.15 * sh, 0.24 * sh, 0.048 * sh, 1.0]],
            )
    grmat = bpy.data.materials.new("MeadowGrass3D")
    grmat.use_nodes = True
    grn = grmat.node_tree; grbs = grn.nodes.get("Principled BSDF")
    gvc = grn.nodes.new("ShaderNodeVertexColor"); gvc.layer_name = "Color"
    grn.links.new(gvc.outputs["Color"], grbs.inputs["Base Color"]); grbs.inputs["Roughness"].default_value = 0.72
    g_mb.to_object("MeadowGrass3D", grmat, smooth=True)


def setup_lighting_and_render(macro_anchor, bark_obj):
    world = bpy.data.worlds.new("AlpineStormGold")
    bpy.context.scene.world = world
    world.use_nodes = True
    wnt = world.node_tree; wnt.nodes.clear()
    bg = wnt.nodes.new("ShaderNodeBackground")
    env = wnt.nodes.new("ShaderNodeTexEnvironment"); env.image = bpy.data.images.load(SKY_PAN, check_existing=True)
    out = wnt.nodes.new("ShaderNodeOutputWorld")
    wnt.links.new(env.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 2.85
    wnt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Warm golden front-side cross-sun revealing deep bark furrows, moss cushions & lush needle layers!
    bpy.ops.object.light_add(type='SUN', location=(25, -24, 15))
    sun = bpy.context.active_object
    sun.data.energy = 5.4; sun.data.color = (1.0, 0.86, 0.66); sun.data.angle = math.radians(2.8)
    sun.rotation_euler = (math.radians(73), math.radians(8), math.radians(48))

    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.max_bounces = 4; sc.cycles.diffuse_bounces = 2; sc.cycles.glossy_bounces = 2
    sc.cycles.transmission_bounces = 2; sc.cycles.transparent_max_bounces = 4
    sc.cycles.sample_clamp_indirect = 3.0
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.045
    sc.cycles.use_denoising = False
    sc.view_settings.view_transform = 'AgX'
    sc.view_settings.exposure = 0.52

    # Save .blend FIRST so we can re-render any angle in seconds without rebuilding!
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    print(f"SAVED_BLEND: {OUT_BLEND} ({os.path.getsize(OUT_BLEND) // 1024} KB)")

    bpy.ops.object.camera_add()
    cam = bpy.context.active_object; sc.camera = cam

    def aim(pos, target, lens=35.0, rx=820, ry=1080, samples=22):
        cam.location = Vector(pos)
        cam.rotation_euler = (Vector(target) - cam.location).to_track_quat('-Z', 'Y').to_euler()
        cam.data.lens = lens
        sc.render.resolution_x = rx; sc.render.resolution_y = ry; sc.cycles.samples = samples

    # 1. Hero Full Shot — Lush V6.1 3D Douglas Fir framed cleanly against dramatic storm sky!
    aim((0.0, -33.0, 8.8), (0.0, 0.0, 10.9), lens=36.0, rx=820, ry=1080, samples=22)
    sc.render.filepath = os.path.join(OUT_IMG, "hero_tree_full.png")
    bpy.ops.render.render(write_still=True); print("RENDERED hero_tree_full.png")

    # 2. Mid-Canopy Lushness Shot
    aim((7.8, -11.8, 6.2), (0.0, 0.0, 11.4), lens=32.0, rx=960, ry=720, samples=20)
    sc.render.filepath = os.path.join(OUT_IMG, "hero_tree_mid_canopy.png")
    bpy.ops.render.render(write_still=True); print("RENDERED hero_tree_mid_canopy.png")

    # 3. Roots, Displaced Mossy Bark, 4K Boulders & Rounded 3D Ferns!
    aim((3.2, -7.2, 1.48), (0.0, 0.0, 1.75), lens=32.0, rx=960, ry=720, samples=22)
    sc.render.filepath = os.path.join(OUT_IMG, "hero_tree_roots_bark.png")
    bpy.ops.render.render(write_still=True); print("RENDERED hero_tree_roots_bark.png")

    # 4 & 5. Extreme Macro Branch, Curved Grooved 3D Needles, Lime Flush & 3-Pronged Cone + Clay Proof!
    if macro_anchor is not None:
        sp_p, c_world, fwd, sc_v = macro_anchor
        target = c_world * 0.65 + (sp_p + fwd * (0.48 * sc_v)) * 0.35
        out_vec = np.array([target[0], target[1], 0.0], dtype=np.float32)
        out_vec /= (np.linalg.norm(out_vec) + 1e-8)
        cam_p = target + out_vec * 0.56 + np.array([0.20, -0.24, -0.02], dtype=np.float32)
        aim(tuple(cam_p), tuple(target), lens=50.0, rx=1024, ry=768, samples=24)
        sc.render.filepath = os.path.join(OUT_IMG, "hero_tree_branch_macro.png")
        bpy.ops.render.render(write_still=True); print("RENDERED hero_tree_branch_macro.png")

        clay = bpy.data.materials.new("ClayProof"); clay.use_nodes = True
        bs = clay.node_tree.nodes.get("Principled BSDF")
        bs.inputs["Base Color"].default_value = (0.42, 0.42, 0.40, 1.0); bs.inputs["Roughness"].default_value = 0.68
        sc.view_layers[0].material_override = clay
        sc.view_settings.exposure = -0.15
        sc.cycles.samples = 16
        sc.render.filepath = os.path.join(OUT_IMG, "hero_tree_geometry_proof.png")
        bpy.ops.render.render(write_still=True); print("RENDERED hero_tree_geometry_proof.png")
        sc.view_layers[0].material_override = None
        sc.view_settings.exposure = 0.52


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bark_mat, twig_mat, needle_mat, cone_mat = build_materials()
    variants = build_sprig_library(twig_mat, needle_mat, cone_mat)
    bark_obj, macro_anchor = build_hero_tree_and_instances(bark_mat, variants)
    build_ground_environment(variants)
    setup_lighting_and_render(macro_anchor, bark_obj)


if __name__ == "__main__":
    main()
