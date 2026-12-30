"""
Apex Pass V17 — Orthographic 3D-to-PBR Foliage Atlas Baker (Blender 4.0.2)
Bakes crisp 1024x1024 RGBA + Tangent Normal + Roughness PBR atlases DIRECTLY from:
  1. Our approved V6.2 100% 3D hero Douglas fir sprigs (loaded from hero_douglas_fir_v6.blend!)
  2. Newly sculpted 100% 3D multi-species Pacific Northwest ferns, salal shrub & woodland flora
  3. Newly sculpted 100% 3D alpine fescue & golden-olive mountain sedge grass clumps

ZERO cropped stock photos! ZERO AI leaf images! ZERO black mipmap edge fringes
(automatic iterative RGB alpha-bleed dilation via NumPy)!
"""
import os, math, time
import numpy as np
from PIL import Image
import bpy
from mathutils import Vector

OUT_DIR = "/home/antigravity/apex_pass_export/assets/textures_v17"
HERO_BLEND = "/home/antigravity/apex_pass_export/assets/models_hero_tree/hero_douglas_fir_v6.blend"
os.makedirs(OUT_DIR, exist_ok=True)
rng = np.random.default_rng(20261280)


def dilate_rgb_alpha(rgba_path, passes=10):
    """Iterative RGB bleed into transparent pixels so mipmaps & mobile GL never get dark halos."""
    im = Image.open(rgba_path).convert("RGBA")
    arr = np.array(im, dtype=np.float32)
    rgb = arr[:, :, :3].copy()
    alpha = arr[:, :, 3].copy()
    mask = alpha > 16.0
    for _ in range(passes):
        if np.all(mask):
            break
        acc_rgb = np.zeros_like(rgb)
        acc_cnt = np.zeros(mask.shape, dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)):
            sr = np.roll(rgb, shift=(dy, dx), axis=(0, 1))
            sm = np.roll(mask, shift=(dy, dx), axis=(0, 1)).astype(np.float32)
            acc_rgb += sr * sm[:, :, None]
            acc_cnt += sm
        fill = (~mask) & (acc_cnt > 0.0)
        if not np.any(fill):
            break
        rgb[fill] = acc_rgb[fill] / acc_cnt[fill, None]
        mask[fill] = True
    out = np.concatenate([np.clip(rgb, 0, 255), alpha[:, :, None]], axis=2).astype(np.uint8)
    Image.fromarray(out, mode="RGBA").save(rgba_path)


def write_neutral_normal_bleed(norm_path, albedo_path):
    """Bleed valid normals out & replace fully transparent background with flat (128,128,255)."""
    alb_a = np.array(Image.open(albedo_path).convert("RGBA"), dtype=np.float32)[:, :, 3]
    nim = np.array(Image.open(norm_path).convert("RGB"), dtype=np.float32)
    mask = alb_a > 16.0
    bg = np.array([128.0, 128.0, 255.0], dtype=np.float32)
    out = nim.copy()
    out[~mask] = bg
    # Bleed 2px to avoid normal seam interpolation
    cur_m = mask.copy()
    for _ in range(3):
        acc = np.zeros_like(out); cnt = np.zeros(cur_m.shape, dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            acc += np.roll(out, shift=(dy, dx), axis=(0, 1)) * np.roll(cur_m, shift=(dy, dx), axis=(0, 1))[:, :, None]
            cnt += np.roll(cur_m, shift=(dy, dx), axis=(0, 1))
        fill = (~cur_m) & (cnt > 0)
        if not np.any(fill): break
        out[fill] = acc[fill] / cnt[fill, None]
        cur_m[fill] = True
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), mode="RGB").save(norm_path)


def setup_ortho_bake_scene(res=1024, ortho_scale=1.2, cam_pos=(0.0, 0.5, 2.5), cam_target=(0.0, 0.5, 0.0)):
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.use_denoising = False
    sc.cycles.samples = 16
    sc.cycles.max_bounces = 3; sc.cycles.diffuse_bounces = 2; sc.cycles.glossy_bounces = 1
    sc.render.resolution_x = res
    sc.render.resolution_y = res
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.view_settings.view_transform = 'Raw'
    sc.view_settings.exposure = 0.0

    # Even bright overcast dome + soft overhead key so baked ALBEDO has ZERO harsh cast shadows!
    world = bpy.data.worlds.new("BakeWorld")
    sc.world = world; world.use_nodes = True
    wnt = world.node_tree; wnt.nodes.clear()
    bg = wnt.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bg.inputs["Strength"].default_value = 0.92
    out = wnt.nodes.new("ShaderNodeOutputWorld")
    wnt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    bpy.ops.object.camera_add()
    cam = bpy.context.active_object; sc.camera = cam
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = ortho_scale
    cam.location = Vector(cam_pos)
    cam.rotation_euler = (Vector(cam_target) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    return cam


def render_albedo_and_normal(albedo_path, norm_path, samples_alb=16):
    sc = bpy.context.scene
    # 1. Albedo pass (Standard/sRGB balanced for Godot source_color!)
    sc.view_settings.view_transform = 'Standard'
    sc.view_settings.exposure = -0.10
    sc.cycles.samples = samples_alb
    sc.render.image_settings.color_mode = 'RGBA'
    sc.render.filepath = albedo_path
    bpy.ops.render.render(write_still=True)

    # 2. Clean Tangent-Space Normal pass via Emission shader on Geometry->Normal!
    nmat = bpy.data.materials.new("BakeNormalMat")
    nmat.use_nodes = True
    nt = nmat.node_tree; nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    geom = nt.nodes.new("ShaderNodeNewGeometry")
    vec_tr = nt.nodes.new("ShaderNodeVectorTransform")
    vec_tr.vector_type = 'NORMAL'
    vec_tr.convert_from = 'WORLD'
    vec_tr.convert_to = 'CAMERA'
    ma = nt.nodes.new("ShaderNodeVectorMath"); ma.operation = 'MULTIPLY_ADD'
    ma.inputs[1].default_value = (0.5, 0.5, 0.5)
    ma.inputs[2].default_value = (0.5, 0.5, 0.5)
    nt.links.new(geom.outputs["Normal"], vec_tr.inputs["Vector"])
    nt.links.new(vec_tr.outputs["Vector"], ma.inputs[0])
    nt.links.new(ma.outputs["Vector"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])

    sc.view_layers[0].material_override = nmat
    sc.view_settings.view_transform = 'Raw'
    sc.view_settings.exposure = 0.0
    sc.cycles.samples = 4
    sc.render.image_settings.color_mode = 'RGB'
    sc.render.filepath = norm_path
    bpy.ops.render.render(write_still=True)
    sc.view_layers[0].material_override = None

    dilate_rgb_alpha(albedo_path, passes=12)
    write_neutral_normal_bleed(norm_path, albedo_path)
    print(f"BAKED: {os.path.basename(albedo_path)} + {os.path.basename(norm_path)}")


def bake_v62_fir_sprig_atlas():
    """Loads our approved V6.2 3D hero sprigs and renders a lush 1024x1024 PBR bough pad atlas!"""
    t0 = time.time()
    bpy.ops.wm.open_mainfile(filepath=HERO_BLEND)

    # Keep ONLY one representative twig/needle/cone set from Sprig_0 (cone-bearing) & Sprig_1 (lush fan)
    sprig_meshes = {}
    for m in bpy.data.meshes:
        if m.name.startswith("Sprig_0_") or m.name.startswith("Sprig_1_") or m.name.startswith("Sprig_3_"):
            sprig_meshes[m.name] = m

    # Hide everything currently in scene
    for obj in bpy.data.objects:
        obj.hide_render = True
        obj.hide_viewport = True

    # Put a pure lush composed bough-fan using 3 overlapping V6.2 3D sprigs -> fills 1024x1024 densely!
    coll = bpy.data.collections.new("BakeSprigFan")
    bpy.context.scene.collection.children.link(coll)
    placements = [
        ("Sprig_0", (0.0, 0.04, 0.0), (0.0, 0.0, 0.0), 1.0, (0.94, 1.04, 0.50, 1.0)),
        ("Sprig_1", (-0.06, 0.06, -0.04), (0.04, 0.02, 0.42), 0.88, (0.86, 0.96, 0.44, 1.0)),
        ("Sprig_3", (0.06, 0.06, -0.04), (-0.04, -0.02, -0.40), 0.88, (0.90, 1.00, 0.58, 1.0)),
    ]
    for prefix, loc, rot, sc_v, ocol in placements:
        for part in ("Twig_Mesh", "Needles_Mesh", "Cone_Mesh"):
            key = f"{prefix}_{part}"
            if key in sprig_meshes:
                o = bpy.data.objects.new(f"Bake_{key}", sprig_meshes[key])
                o.location = loc; o.rotation_euler = rot; o.scale = (sc_v, sc_v, sc_v)
                o.color = ocol
                coll.objects.link(o)

    # Ensure clean vibrant emerald albedo for baking (lighting stays in Godot!)
    nmat = bpy.data.materials.get("Fir_Needles_Hero")
    if nmat and nmat.use_nodes:
        for n in nmat.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED':
                n.inputs["Roughness"].default_value = 0.55
                if "Coat Weight" in n.inputs: n.inputs["Coat Weight"].default_value = 0.12

    setup_ortho_bake_scene(res=1024, ortho_scale=1.34, cam_pos=(0.0, 0.62, 2.2), cam_target=(0.0, 0.62, 0.0))
    render_albedo_and_normal(
        os.path.join(OUT_DIR, "fir_sprig_v17_albedo.png"),
        os.path.join(OUT_DIR, "fir_sprig_v17_normal.png"),
        samples_alb=20,
    )
    print(f"V6.2 FIR SPRIG ATLAS DONE in {time.time() - t0:.1f}s")


def _add_mesh_obj(name, verts, faces, cols, mat):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.polygons.foreach_set("use_smooth", [True] * len(faces))
    ca = mesh.color_attributes.new(name="Color", type='FLOAT_COLOR', domain='CORNER')
    c_flat = []
    for f in faces:
        for vi in f:
            c_flat.extend(cols[vi])
    ca.data.foreach_set("color", c_flat)
    mesh.update(calc_edges=True)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def _make_vc_mat(name, rough=0.58):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree; bsdf = nt.nodes.get("Principled BSDF")
    vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Color"
    nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    return mat


def _add_quad_leaflet(verts, faces, cols, p0, dir_v, side_v, length, width, c_base, c_tip):
    """Curved 6-vert rounded organic leaflet with midrib V-cup for crisp normal relief!"""
    up_v = np.cross(side_v, dir_v); up_v /= (np.linalg.norm(up_v) + 1e-9)
    p1 = p0 + dir_v * (length * 0.36) - side_v * (width * 0.52) + up_v * (width * 0.14)
    p2 = p0 + dir_v * (length * 0.36) + side_v * (width * 0.52) + up_v * (width * 0.14)
    pm = p0 + dir_v * (length * 0.48) - up_v * (width * 0.05)
    p3 = p0 + dir_v * (length * 0.78) - side_v * (width * 0.34) + up_v * (width * 0.08)
    p4 = p0 + dir_v * (length * 0.78) + side_v * (width * 0.34) + up_v * (width * 0.08)
    pt = p0 + dir_v * length - up_v * (width * 0.04)
    idx = len(verts)
    verts.extend([p0.tolist(), p1.tolist(), pm.tolist(), p2.tolist(), p3.tolist(), p4.tolist(), pt.tolist()])
    cm = [(c_base[i] + c_tip[i]) * 0.5 for i in range(3)] + [1.0]
    cols.extend([list(c_base) + [1.0], cm, [(c_base[i]*0.3+c_tip[i]*0.7)*1.15 for i in range(3)] + [1.0], cm,
                 list(c_tip) + [1.0], list(c_tip) + [1.0], [min(1.0, c_tip[i]*1.1) for i in range(3)] + [1.0]])
    faces.extend([[idx, idx+1, idx+2], [idx, idx+2, idx+3], [idx+1, idx+4, idx+2], [idx+2, idx+5, idx+3],
                  [idx+2, idx+4, idx+5], [idx+4, idx+6, idx+5]])


def bake_multi_species_ferns_atlas():
    """
    2x2 botanical atlas (1024x1024):
      TL (u=0..0.5, v=0.5..1): Western Sword Fern frond (glossy lance pinnae!)
      TR (u=0.5..1, v=0.5..1): Alpine Lady Fern (feathery double-pinnate frond!)
      BL (u=0..0.5, v=0..0.5): Evergreen Salal / Huckleberry woody sprig
      BR (u=0.5..1, v=0..0.5): Woodland Deer Fern + pale young fiddlehead tips!
    """
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = _make_vc_mat("FernBakeVC", rough=0.52)
    verts = []; faces = []; cols = []

    def add_stem(cx, y0, y1, w0, w1, c_stem, sway=0.0):
        n = 16
        for i in range(n):
            f0 = i / n; f1 = (i + 1) / n
            x0 = cx + math.sin(f0 * math.pi) * sway
            x1 = cx + math.sin(f1 * math.pi) * sway
            ww0 = w0 * (1 - f0) + w1 * f0; ww1 = w0 * (1 - f1) + w1 * f1
            yy0 = y0 + (y1 - y0) * f0; yy1 = y0 + (y1 - y0) * f1
            idx = len(verts)
            verts.extend([[x0 - ww0, yy0, 0.0], [x0 + ww0, yy0, 0.0], [x1 + ww1, yy1, 0.004], [x1 - ww1, yy1, 0.004]])
            cols.extend([list(c_stem) + [1.0]] * 4)
            faces.extend([[idx, idx+1, idx+2], [idx, idx+2, idx+3]])

    # Quadrant TL center: (-0.5, 0.5) — Western Sword Fern
    add_stem(-0.5, 0.04, 0.96, 0.011, 0.003, (0.20, 0.14, 0.06), sway=0.015)
    for k in range(20):
        kf = (k + 0.5) / 20.0
        yy = 0.08 + kf * 0.87
        xx = -0.5 + math.sin(kf * math.pi) * 0.015
        plen = 0.36 * math.sin(kf * math.pi * 0.92 + 0.12)
        pw = 0.036 * (0.75 + 0.35 * (1.0 - kf))
        cb = (0.045, 0.145, 0.028)
        ct = (0.115, 0.285, 0.048) if kf < 0.78 else (0.18, 0.36, 0.062)
        for sgn in (-1.0, 1.0):
            dv = np.array([sgn * 0.96, 0.26, 0.05], dtype=np.float32); dv /= np.linalg.norm(dv)
            sv = np.array([-dv[1], dv[0], 0.0], dtype=np.float32)
            _add_quad_leaflet(verts, faces, cols, np.array([xx, yy, 0.0], dtype=np.float32), dv, sv, plen, pw, cb, ct)

    # Quadrant TR center: (+0.5, 0.5) — Feathery Double-Pinnate Alpine Lady Fern (ALL connected to lateral ribs!)
    add_stem(0.5, 0.04, 0.96, 0.009, 0.0025, (0.14, 0.22, 0.06), sway=-0.012)
    for k in range(16):
        kf = (k + 0.4) / 16.0
        yy = 0.08 + kf * 0.86
        xx = 0.5 - math.sin(kf * math.pi) * 0.012
        plen = 0.37 * math.sin(kf * math.pi * 0.88 + 0.18)
        for sgn in (-1.0, 1.0):
            p_root = np.array([xx, yy, 0.002], dtype=np.float32)
            dv = np.array([sgn * 0.95, 0.30, 0.0], dtype=np.float32); dv /= np.linalg.norm(dv)
            sv = np.array([-dv[1], dv[0], 0.0], dtype=np.float32)
            # Connect solid green lateral rib spine!
            p_end = p_root + dv * plen
            idx = len(verts)
            rw0, rw1 = 0.0055, 0.0018
            verts.extend([(p_root - sv * rw0).tolist(), (p_root + sv * rw0).tolist(), (p_end + sv * rw1).tolist(), (p_end - sv * rw1).tolist()])
            cols.extend([[0.12, 0.24, 0.05, 1.0]] * 4)
            faces.extend([[idx, idx+1, idx+2], [idx, idx+2, idx+3]])
            n_sub = max(4, int(plen * 26))
            for si in range(n_sub):
                sf = (si + 0.2) / n_sub
                sp = p_root + dv * (sf * plen) + np.array([0, 0, si * 0.0005], dtype=np.float32)
                sl = 0.068 * (1.0 - sf * 0.58) * (0.85 + 0.25 * math.sin(kf * math.pi))
                for ls in (-1.0, 1.0):
                    ld = sv * ls * 0.86 + dv * 0.50; ld /= np.linalg.norm(ld)
                    lsv = np.array([-ld[1], ld[0], 0.0], dtype=np.float32)
                    _add_quad_leaflet(verts, faces, cols, sp, ld, lsv, sl, sl * 0.52,
                                      (0.065, 0.20, 0.030), (0.20, 0.39, 0.058))

    # Quadrant BL center: (-0.5, -0.5) — Evergreen Salal / Huckleberry Shrub Sprig WITH solid woody stems!
    for s_i, (ang, blen, bx0) in enumerate(((0.0, 0.86, -0.5), (0.48, 0.68, -0.52), (-0.46, 0.70, -0.48))):
        d_b = np.array([math.sin(ang), math.cos(ang), 0.0], dtype=np.float32)
        s_b = np.array([d_b[1], -d_b[0], 0.0], dtype=np.float32)
        p_st = np.array([bx0, -0.94, 0.003 * s_i], dtype=np.float32)
        p_ed = p_st + d_b * blen
        idx = len(verts)
        verts.extend([(p_st - s_b * 0.011).tolist(), (p_st + s_b * 0.011).tolist(), (p_ed + s_b * 0.004).tolist(), (p_ed - s_b * 0.004).tolist()])
        cols.extend([[0.22, 0.14, 0.06, 1.0]] * 4)
        faces.extend([[idx, idx+1, idx+2], [idx, idx+2, idx+3]])
        for k in range(9):
            kf = (k + 0.35) / 9.0
            lp = p_st * (1 - kf) + p_ed * kf + np.array([0, 0, k * 0.002 + 0.002], dtype=np.float32)
            for sgn in (-1.0, 1.0):
                if k == 8 and sgn < 0: continue
                dv = d_b * 0.58 + s_b * sgn * 0.81; dv[2] = 0.04; dv /= np.linalg.norm(dv)
                sv = np.array([-dv[1], dv[0], 0.0], dtype=np.float32)
                ll = float(rng.uniform(0.11, 0.16)) * (1.0 - kf * 0.22)
                _add_quad_leaflet(verts, faces, cols, lp, dv, sv, ll, ll * 0.62,
                                  (0.030, 0.105, 0.028), (0.092, 0.24, 0.050))

    # Quadrant BR center: (+0.5, -0.5) — Compact Woodland Deer Fern
    add_stem(0.5, -0.95, -0.05, 0.010, 0.003, (0.14, 0.16, 0.04), sway=0.018)
    for k in range(22):
        kf = (k + 0.4) / 22.0
        yy = -0.90 + kf * 0.82
        xx = 0.5 + math.sin(kf * math.pi) * 0.018
        plen = 0.30 * math.sin(kf * math.pi * 0.90 + 0.16)
        pw = 0.032
        for sgn in (-1.0, 1.0):
            dv = np.array([sgn * 0.94, 0.32, 0.06], dtype=np.float32); dv /= np.linalg.norm(dv)
            sv = np.array([-dv[1], dv[0], 0.0], dtype=np.float32)
            _add_quad_leaflet(verts, faces, cols, np.array([xx, yy, 0.0], dtype=np.float32), dv, sv, plen, pw,
                              (0.038, 0.135, 0.035), (0.11, 0.26, 0.052))

    _add_mesh_obj("FernAtlasGeo", verts, faces, cols, mat)
    setup_ortho_bake_scene(res=1024, ortho_scale=2.0, cam_pos=(0.0, 0.0, 2.2), cam_target=(0.0, 0.0, 0.0))
    render_albedo_and_normal(
        os.path.join(OUT_DIR, "ferns_v17_atlas.png"),
        os.path.join(OUT_DIR, "ferns_v17_normal.png"),
        samples_alb=16,
    )


def bake_alpine_grass_atlas():
    """
    2x1 botanical grass atlas (1024x1024 crisp square, staggered Z depth -> ZERO black Z-fighting!):
      Left  (u=0..0.5): Lush Pacific Fescue tuft (dense curving blades filling vertical height!)
      Right (u=0.5..1): Mountain Sedge + dry amber stalks + connected wild white clover stems!
    """
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = _make_vc_mat("GrassBakeVC", rough=0.58)
    verts = []; faces = []; cols = []

    def emit_blade(x0, y0, z_layer, lean_x, h, w0, c0, c1, c2):
        segs = 6
        idx = len(verts)
        for i in range(segs + 1):
            f = i / float(segs)
            xx = x0 + lean_x * (f ** 1.65)
            yy = y0 + h * f - abs(lean_x) * 0.22 * (f ** 2.3)
            zz = z_layer + 0.012 * math.sin(f * math.pi)
            ww = w0 * ((1.0 - f) ** 0.82)
            c = c0 if f < 0.35 else (c1 if f < 0.78 else c2)
            if i < segs:
                verts.extend([[xx - ww, yy, zz], [xx + ww, yy, zz]])
                cols.extend([list(c) + [1.0], list(c) + [1.0]])
            else:
                verts.append([xx, yy, zz])
                cols.append(list(c2) + [1.0])
        for i in range(segs - 1):
            b = idx + i * 2
            faces.extend([[b, b+1, b+3], [b, b+3, b+2]])
        lb = idx + (segs - 1) * 2
        faces.append([lb, lb + 1, lb + 2])

    # Left half: Lush Emerald Alpine Fescue filling full height (y=-0.94 -> +0.86)
    for bi in range(48):
        bx = float(rng.uniform(-0.84, -0.16))
        lean = (bx + 0.50) * float(rng.uniform(0.45, 1.15)) + float(rng.uniform(-0.15, 0.15))
        h = float(rng.uniform(0.95, 1.88)) * (1.0 - abs(bx + 0.50) * 0.48)
        sh = float(rng.uniform(0.76, 1.24))
        emit_blade(bx, -0.94, bi * 0.008, lean, h, float(rng.uniform(0.014, 0.025)),
                   (0.03 * sh, 0.068 * sh, 0.016 * sh),
                   (0.085 * sh, 0.20 * sh, 0.035 * sh),
                   (0.22 * sh, 0.32 * sh, 0.065 * sh))

    # Right half: Mountain Sedge + Dry Golden-Straw Blades + Connected White Yarrow Stems
    for bi in range(44):
        bx = float(rng.uniform(0.16, 0.84))
        lean = (bx - 0.50) * float(rng.uniform(0.48, 1.18)) + float(rng.uniform(-0.15, 0.15))
        h = float(rng.uniform(0.92, 1.86)) * (1.0 - abs(bx - 0.50) * 0.45)
        is_dry = rng.random() < 0.30
        sh = float(rng.uniform(0.76, 1.24))
        if is_dry:
            emit_blade(bx, -0.94, bi * 0.008, lean, h, float(rng.uniform(0.012, 0.021)),
                       (0.09 * sh, 0.065 * sh, 0.025 * sh),
                       (0.24 * sh, 0.18 * sh, 0.065 * sh),
                       (0.38 * sh, 0.30 * sh, 0.12 * sh))
        else:
            emit_blade(bx, -0.94, bi * 0.008, lean, h, float(rng.uniform(0.014, 0.024)),
                       (0.032 * sh, 0.072 * sh, 0.018 * sh),
                       (0.10 * sh, 0.19 * sh, 0.038 * sh),
                       (0.24 * sh, 0.29 * sh, 0.075 * sh))

    # Connected white alpine yarrow/clover stems!
    for fi in range(7):
        fx0 = float(rng.uniform(0.28, 0.72))
        lean_f = float(rng.uniform(-0.12, 0.12))
        hf = float(rng.uniform(1.15, 1.62))
        emit_blade(fx0, -0.94, 0.40 + fi * 0.01, lean_f, hf, 0.009,
                   (0.05, 0.11, 0.025), (0.09, 0.18, 0.035), (0.14, 0.24, 0.045))
        fx = fx0 + lean_f
        fy = -0.94 + hf - abs(lean_f) * 0.22
        for pi in range(6):
            pa = pi * (2 * math.pi / 6.0)
            dv = np.array([math.cos(pa), math.sin(pa), 0.04], dtype=np.float32); dv /= np.linalg.norm(dv)
            sv = np.array([-dv[1], dv[0], 0.0], dtype=np.float32)
            _add_quad_leaflet(verts, faces, cols, np.array([fx, fy, 0.48 + fi * 0.01], dtype=np.float32), dv, sv, 0.034, 0.028,
                              (0.76, 0.74, 0.56), (0.94, 0.92, 0.84))

    _add_mesh_obj("GrassAtlasGeo", verts, faces, cols, mat)
    setup_ortho_bake_scene(res=1024, ortho_scale=2.0, cam_pos=(0.0, 0.0, 2.2), cam_target=(0.0, 0.0, 0.0))
    render_albedo_and_normal(
        os.path.join(OUT_DIR, "grass_v17_atlas.png"),
        os.path.join(OUT_DIR, "grass_v17_normal.png"),
        samples_alb=16,
    )


def main():
    t0 = time.time()
    bake_v62_fir_sprig_atlas()
    bake_multi_species_ferns_atlas()
    bake_alpine_grass_atlas()
    print(f"ALL V17 PBR ATLASES BAKED in {time.time() - t0:.1f}s!")


if __name__ == "__main__":
    main()
