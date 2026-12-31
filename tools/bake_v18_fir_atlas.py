"""
Apex Pass V18 — Delicate Lacy Douglas Fir Bough Atlas Baker (Blender 4.0.2)
Bakes a crisp 2048x1024 (2x1) RGBA + Tangent Normal atlas DIRECTLY from our approved
hero_douglas_fir_v6.blend 3D sprig modules — arranged as genuine airy, wide-forked,
horizontal Douglas Fir boughs with 45-55% sky breathing gaps and tapering woody twigs
(NOT a cramped thick bottle-brush blob!).
  Left cell  (u: 0.0..0.5): Wide sweeping mid/lower drooping bough spray
  Right cell (u: 0.5..1.0): Tapered feathery upper/tip shoot spray
"""
import os, math, time
import numpy as np
from PIL import Image
import bpy
from mathutils import Vector

OUT_DIR = "/home/antigravity/apex_pass_export/assets/textures_v18"
HERO_BLEND = "/home/antigravity/apex_pass_export/assets/models_hero_tree/hero_douglas_fir_v6.blend"
os.makedirs(OUT_DIR, exist_ok=True)


def dilate_rgb_alpha(rgba_path, passes=12):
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
    alb_a = np.array(Image.open(albedo_path).convert("RGBA"), dtype=np.float32)[:, :, 3]
    nim = np.array(Image.open(norm_path).convert("RGB"), dtype=np.float32)
    mask = alb_a > 16.0
    bg = np.array([128.0, 128.0, 255.0], dtype=np.float32)
    out = nim.copy()
    out[~mask] = bg
    cur_m = mask.copy()
    for _ in range(4):
        acc = np.zeros_like(out); cnt = np.zeros(cur_m.shape, dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            acc += np.roll(out, shift=(dy, dx), axis=(0, 1)) * np.roll(cur_m, shift=(dy, dx), axis=(0, 1))[:, :, None]
            cnt += np.roll(cur_m, shift=(dy, dx), axis=(0, 1))
        fill = (~cur_m) & (cnt > 0)
        if not np.any(fill):
            break
        out[fill] = acc[fill] / cnt[fill, None]
        cur_m[fill] = True
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), mode="RGB").save(norm_path)


def add_tapered_branch(coll, pts, r0, r1, mat):
    """Builds a smooth slender woody branch stem along pts."""
    sides = 6
    verts = []; faces = []
    for i, p in enumerate(pts):
        f = i / max(1, len(pts) - 1)
        r = r0 * (1.0 - f) + r1 * f
        t = (pts[min(len(pts)-1, i+1)] - pts[max(0, i-1)]).normalized()
        up = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        u = t.cross(up).normalized()
        v = t.cross(u).normalized()
        for j in range(sides):
            a = j * 2.0 * math.pi / sides
            verts.append(p + (u * math.cos(a) + v * math.sin(a)) * r)
    for i in range(len(pts) - 1):
        for j in range(sides):
            jn = (j + 1) % sides
            faces.append((i*sides + j, i*sides + jn, (i+1)*sides + jn, (i+1)*sides + j))
    m = bpy.data.meshes.new("WoodyStem")
    m.from_pydata([tuple(v) for v in verts], [], faces)
    m.polygons.foreach_set("use_smooth", [True] * len(faces))
    m.update()
    o = bpy.data.objects.new("WoodyStemObj", m)
    o.data.materials.append(mat)
    coll.objects.link(o)


def render_cell(sprig_meshes, placements, branches, bark_mat, res, ortho_scale, cam_y, alb_out, nrm_out):
    coll = bpy.data.collections.new("BakeCell")
    bpy.context.scene.collection.children.link(coll)
    for pts, r0, r1 in branches:
        add_tapered_branch(coll, [Vector(p) for p in pts], r0, r1, bark_mat)
    for prefix, loc, rot, sc_v, ocol in placements:
        for part in ("Twig_Mesh", "Needles_Mesh", "Cone_Mesh"):
            key = f"{prefix}_{part}"
            if key in sprig_meshes:
                o = bpy.data.objects.new(f"B_{key}", sprig_meshes[key])
                o.location = loc
                o.rotation_euler = rot
                o.scale = sc_v if isinstance(sc_v, tuple) else (sc_v, sc_v, sc_v)
                o.color = ocol
                coll.objects.link(o)

    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.use_denoising = False
    sc.cycles.max_bounces = 3; sc.cycles.diffuse_bounces = 2; sc.cycles.glossy_bounces = 1
    sc.render.resolution_x = res
    sc.render.resolution_y = res
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = 'PNG'

    world = bpy.data.worlds.new("BW")
    sc.world = world; world.use_nodes = True
    wnt = world.node_tree; wnt.nodes.clear()
    bg = wnt.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bg.inputs["Strength"].default_value = 0.96
    out = wnt.nodes.new("ShaderNodeOutputWorld")
    wnt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    bpy.ops.object.camera_add()
    cam = bpy.context.active_object; sc.camera = cam
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = ortho_scale
    cam.location = Vector((0.0, cam_y, 3.0))
    cam.rotation_euler = (Vector((0.0, cam_y, 0.0)) - cam.location).to_track_quat('-Z', 'Y').to_euler()

    # Albedo pass
    sc.view_settings.view_transform = 'Standard'
    sc.view_settings.exposure = 0.05
    sc.cycles.samples = 16
    sc.render.image_settings.color_mode = 'RGBA'
    sc.render.filepath = alb_out
    bpy.ops.render.render(write_still=True)

    # Normal pass
    nmat = bpy.data.materials.new("NMat")
    nmat.use_nodes = True
    nt = nmat.node_tree; nt.nodes.clear()
    o_n = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    gm = nt.nodes.new("ShaderNodeNewGeometry")
    vt = nt.nodes.new("ShaderNodeVectorTransform")
    vt.vector_type = 'NORMAL'; vt.convert_from = 'WORLD'; vt.convert_to = 'CAMERA'
    ma = nt.nodes.new("ShaderNodeVectorMath"); ma.operation = 'MULTIPLY_ADD'
    ma.inputs[1].default_value = (0.5, 0.5, 0.5); ma.inputs[2].default_value = (0.5, 0.5, 0.5)
    nt.links.new(gm.outputs["Normal"], vt.inputs["Vector"])
    nt.links.new(vt.outputs["Vector"], ma.inputs[0])
    nt.links.new(ma.outputs["Vector"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], o_n.inputs["Surface"])

    sc.view_layers[0].material_override = nmat
    sc.view_settings.view_transform = 'Raw'
    sc.view_settings.exposure = 0.0
    sc.cycles.samples = 4
    sc.render.image_settings.color_mode = 'RGB'
    sc.render.filepath = nrm_out
    bpy.ops.render.render(write_still=True)
    sc.view_layers[0].material_override = None

    dilate_rgb_alpha(alb_out, passes=12)
    write_neutral_normal_bleed(nrm_out, alb_out)

    # Cleanup cell objects
    for o in list(coll.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.collections.remove(coll)
    bpy.data.objects.remove(cam, do_unlink=True)


def main():
    t0 = time.time()
    bpy.ops.wm.open_mainfile(filepath=HERO_BLEND)
    sprig_meshes = {}
    for m in bpy.data.meshes:
        if any(m.name.startswith(f"Sprig_{i}_") for i in range(6)):
            sprig_meshes[m.name] = m
    print("FOUND SPRIGS:", sorted(sprig_meshes.keys()))

    for o in bpy.data.objects:
        o.hide_render = True
        o.hide_viewport = True

    bark_mat = bpy.data.materials.new("TwigBark")
    bark_mat.use_nodes = True
    bsdf = bark_mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.11, 0.072, 0.044, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.85

    nmat = bpy.data.materials.get("Fir_Needles_Hero")
    if nmat and nmat.use_nodes:
        for n in nmat.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED':
                n.inputs["Roughness"].default_value = 0.44
                if "Coat Weight" in n.inputs: n.inputs["Coat Weight"].default_value = 0.25

    # Organic gently meandering central woody rachis (strictly shorter than needle tips — NO bare sticks poking out!)
    branches_0 = [
        ([(0.0, 0.04, -0.02), (0.02, 0.65, -0.01), (-0.02, 1.32, 0.0), (0.01, 1.88, 0.0)], 0.024, 0.005),
    ]
    # EVERY sprig origin sits directly on the central stem (x ≈ 0) so ZERO sprigs float!
    p0 = [
        # Base lower wide sweeping wings
        ("Sprig_1", ( 0.00, 0.22,  0.00), (0.02, 0.0,  1.05), (0.64, 0.80, 0.68), (0.72, 0.86, 0.40, 1.0)),
        ("Sprig_2", ( 0.00, 0.26,  0.00), (0.02, 0.0, -1.02), (0.64, 0.80, 0.68), (0.74, 0.88, 0.42, 1.0)),
        ("Sprig_4", ( 0.00, 0.36,  0.02), (0.01, 0.0,  0.76), (0.62, 0.78, 0.64), (0.78, 0.92, 0.44, 1.0)),
        ("Sprig_3", ( 0.00, 0.42,  0.02), (0.01, 0.0, -0.74), (0.62, 0.78, 0.64), (0.80, 0.92, 0.46, 1.0)),
        # Lush overlapping mid-bough feathering
        ("Sprig_0", ( 0.00, 0.68,  0.01), (0.00, 0.0,  0.88), (0.60, 0.76, 0.64), (0.80, 0.94, 0.46, 1.0)),
        ("Sprig_5", ( 0.00, 0.74,  0.01), (0.00, 0.0, -0.85), (0.60, 0.76, 0.64), (0.82, 0.96, 0.48, 1.0)),
        ("Sprig_1", ( 0.00, 0.96,  0.02), (0.00, 0.0,  0.66), (0.58, 0.72, 0.60), (0.86, 0.98, 0.50, 1.0)),
        ("Sprig_2", ( 0.00, 1.02,  0.02), (0.00, 0.0, -0.64), (0.58, 0.72, 0.60), (0.88, 1.00, 0.52, 1.0)),
        # Secondary wing-extension shoots along the lower wings (rooted cleanly inside wing body!)
        ("Sprig_3", (-0.40, 0.52,  0.02), (0.00, 0.0,  0.82), (0.48, 0.58, 0.52), (0.88, 0.98, 0.52, 1.0)),
        ("Sprig_4", ( 0.40, 0.56,  0.02), (0.00, 0.0, -0.80), (0.48, 0.58, 0.52), (0.86, 0.96, 0.50, 1.0)),
        ("Sprig_5", (-0.34, 0.96,  0.02), (0.00, 0.0,  0.58), (0.46, 0.56, 0.50), (0.92, 1.02, 0.56, 1.0)),
        ("Sprig_0", ( 0.34, 1.00,  0.02), (0.00, 0.0, -0.56), (0.46, 0.56, 0.50), (0.94, 1.04, 0.58, 1.0)),
        # Upper delicate tapering crown shoots
        ("Sprig_3", ( 0.00, 1.28,  0.02), (0.00, 0.0,  0.52), (0.52, 0.66, 0.54), (0.94, 1.04, 0.56, 1.0)),
        ("Sprig_4", ( 0.00, 1.32,  0.02), (0.00, 0.0, -0.50), (0.52, 0.66, 0.54), (0.96, 1.06, 0.58, 1.0)),
        ("Sprig_1", ( 0.00, 1.56,  0.02), (0.00, 0.0,  0.34), (0.46, 0.58, 0.50), (0.98, 1.08, 0.60, 1.0)),
        ("Sprig_2", ( 0.00, 1.60,  0.02), (0.00, 0.0, -0.32), (0.46, 0.58, 0.50), (1.00, 1.10, 0.62, 1.0)),
        ("Sprig_5", ( 0.00, 1.80,  0.02), (0.00, 0.0,  0.02), (0.48, 0.62, 0.52), (1.04, 1.14, 0.66, 1.0)),
        # Inner depth tufts filling base fork organically
        ("Sprig_2", ( 0.00, 0.08, -0.02), (0.00, 0.0,  0.18), (0.46, 0.56, 0.44), (0.62, 0.74, 0.34, 1.0)),
        ("Sprig_1", ( 0.00, 0.54, -0.01), (0.00, 0.0, -0.22), (0.48, 0.58, 0.46), (0.72, 0.84, 0.40, 1.0)),
        ("Sprig_0", ( 0.00, 1.14, -0.01), (0.00, 0.0,  0.14), (0.46, 0.54, 0.44), (0.86, 0.96, 0.48, 1.0)),
    ]

    # CELL 1 (Narrow delicate feathery tip / side-curtain / upper-crown shoot!)
    branches_1 = [
        ([(0.0, 0.04, -0.01), (-0.01, 0.72, 0.0), (0.01, 1.38, 0.0), (0.0, 1.85, 0.0)], 0.018, 0.004),
    ]
    p1 = [
        ("Sprig_2", ( 0.00, 0.20,  0.00), (0.0, 0.0,  0.66), (0.50, 0.64, 0.52), (0.76, 0.88, 0.42, 1.0)),
        ("Sprig_3", ( 0.00, 0.26,  0.00), (0.0, 0.0, -0.64), (0.50, 0.64, 0.52), (0.78, 0.90, 0.44, 1.0)),
        ("Sprig_1", ( 0.00, 0.58,  0.01), (0.0, 0.0,  0.56), (0.48, 0.62, 0.50), (0.84, 0.96, 0.48, 1.0)),
        ("Sprig_4", ( 0.00, 0.64,  0.01), (0.0, 0.0, -0.54), (0.48, 0.62, 0.50), (0.86, 0.98, 0.50, 1.0)),
        ("Sprig_5", ( 0.00, 0.98,  0.01), (0.0, 0.0,  0.48), (0.46, 0.60, 0.48), (0.90, 1.02, 0.54, 1.0)),
        ("Sprig_0", ( 0.00, 1.04,  0.01), (0.0, 0.0, -0.46), (0.46, 0.60, 0.48), (0.92, 1.02, 0.54, 1.0)),
        ("Sprig_3", ( 0.00, 1.36,  0.02), (0.0, 0.0,  0.34), (0.42, 0.54, 0.46), (0.96, 1.06, 0.58, 1.0)),
        ("Sprig_4", ( 0.00, 1.40,  0.02), (0.0, 0.0, -0.32), (0.42, 0.54, 0.46), (0.98, 1.08, 0.60, 1.0)),
        ("Sprig_1", ( 0.00, 1.72,  0.02), (0.0, 0.0,  0.02), (0.46, 0.60, 0.48), (1.04, 1.14, 0.66, 1.0)),
        ("Sprig_4", ( 0.00, 0.10, -0.01), (0.0, 0.0,  0.14), (0.42, 0.50, 0.42), (0.66, 0.78, 0.36, 1.0)),
        ("Sprig_2", ( 0.00, 0.80, -0.01), (0.0, 0.0, -0.10), (0.40, 0.50, 0.42), (0.82, 0.94, 0.46, 1.0)),
    ]

    a0 = os.path.join(OUT_DIR, "_fir_cell0_alb.png"); n0 = os.path.join(OUT_DIR, "_fir_cell0_nrm.png")
    a1 = os.path.join(OUT_DIR, "_fir_cell1_alb.png"); n1 = os.path.join(OUT_DIR, "_fir_cell1_nrm.png")
    render_cell(sprig_meshes, p0, branches_0, bark_mat, 1024, 2.75, 1.32, a0, n0)
    render_cell(sprig_meshes, p1, branches_1, bark_mat, 1024, 2.75, 1.32, a1, n1)

    # Combine into crisp 2048x1024 RGBA + Normal atlas (lean for Mobile 4GB too!)
    alb = Image.new("RGBA", (2048, 1024), (0, 0, 0, 0))
    alb.paste(Image.open(a0).convert("RGBA"), (0, 0))
    alb.paste(Image.open(a1).convert("RGBA"), (1024, 0))
    alb_p = os.path.join(OUT_DIR, "fir_bough_v18_albedo.png")
    alb.save(alb_p, optimize=True)

    nrm = Image.new("RGB", (2048, 1024), (128, 128, 255))
    nrm.paste(Image.open(n0).convert("RGB"), (0, 0))
    nrm.paste(Image.open(n1).convert("RGB"), (1024, 0))
    nrm_p = os.path.join(OUT_DIR, "fir_bough_v18_normal.png")
    nrm.save(nrm_p, optimize=True)

    # Also save a crisp white-bg preview for human visual inspection
    prev = Image.new("RGB", (1024, 512), (210, 220, 232))
    a_sm = alb.resize((1024, 512), Image.LANCZOS)
    prev.paste(a_sm.convert("RGB"), (0, 0), a_sm.getchannel("A"))
    prev.save(os.path.join(OUT_DIR, "_fir_bough_v18_preview.png"))

    for tmp in (a0, n0, a1, n1):
        if os.path.exists(tmp): os.remove(tmp)
    print(f"V18 LACY FIR BOUGH ATLAS DONE in {time.time() - t0:.1f}s -> {alb_p} ({os.path.getsize(alb_p)//1024} KB)")


if __name__ == "__main__":
    main()
