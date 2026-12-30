#!/usr/bin/env python3
"""
Build VFX-grade, low-RAM game-ready photogrammetry nature assets using REAL Poly Haven CC0 scans:
1. Clean zero-spoke ph_fir_bough_clean.png (cropped from real scanned fir_sapling_medium branch render)
2. cinema_fir_a.glb & cinema_fir_b.glb (real scanned bark + curved woody limbs + dense 3D photogrammetry fir boughs)
3. ph_boulder_01/02/03.glb (individual mossy scanned boulders from rock_moss_set_01 & 02)
4. ph_cliff_wall.glb (real scanned cliff face from rock_face_01)
5. ph_fern.glb, ph_shrub.glb, ph_grass.glb (real scanned forest undergrowth)
6. ferrari_hero.glb (cleanly oriented & grounded copy of Ferrari 458 Spider with front facing Godot -Z!)
"""
import math
import os
import random
import shutil
import numpy as np
from PIL import Image
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

CC0 = "/home/antigravity/apex_pass/assets/cc0"
OUT_MODELS = "/home/antigravity/apex_pass/assets/models_v2"
OUT_TEX = "/home/antigravity/apex_pass/assets/textures_v2"
os.makedirs(OUT_MODELS, exist_ok=True)
os.makedirs(OUT_TEX, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export_glb(path, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(
        filepath=path,
        use_selection=True,
        export_format="GLB",
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_yup=True,
    )
    sz = os.path.getsize(path) / 1e6
    print(f"Exported {os.path.basename(path)} ({sz:.2f} MB)")


def clean_fir_bough_texture():
    src = os.path.join(OUT_TEX, "ph_fir_bough.png")
    img = Image.open(src).convert("RGBA")
    arr = np.asarray(img, dtype=np.uint8).copy()
    # Crop top lush spray region (rows 0..760, cols 60..960) to cleanly remove thick trunk spokes at bottom!
    cropped = arr[0:760, 70:950, :].copy()
    # Smoothly fade out any stray thick dark brown bark spokes at the very bottom-center
    h, w, _ = cropped.shape
    yy, xx = np.meshgrid(np.linspace(0, 1, h), np.linspace(0, 1, w), indexing="ij")
    # Darken slightly toward stem base for rich natural AO, brighten tips slightly
    rgb = cropped[:, :, :3].astype(np.float32)
    a = cropped[:, :, 3].astype(np.float32)
    # Remove tiny detached floating pixel specks (< isolated area handled by gentle alpha threshold)
    ao = 0.62 + 0.38 * (1.0 - yy * 0.72)
    rgb *= ao[:, :, None]
    # Richer deep evergreen Pacific Northwest saturation
    rgb[:, :, 0] *= 0.88
    rgb[:, :, 1] *= 1.04
    rgb[:, :, 2] *= 0.86
    # Gentle edge feather right at bottom stem cut
    bot_fade = np.clip((1.0 - yy) / 0.08, 0.0, 1.0)
    side_fade = np.clip(np.minimum(xx, 1.0 - xx) / 0.05, 0.0, 1.0)
    top_fade = np.clip(yy / 0.04, 0.0, 1.0)
    a *= bot_fade * side_fade * top_fade
    out = np.dstack([np.clip(rgb, 0, 255), np.clip(a, 0, 255)]).astype(np.uint8)
    out_img = Image.fromarray(out, mode="RGBA").resize((1024, 1024), Image.Resampling.LANCZOS)
    out_path = os.path.join(OUT_TEX, "ph_fir_bough_clean.png")
    out_img.save(out_path)
    print("Saved clean real photogrammetry fir bough:", out_path)


def make_mat(name, img_albedo=None, img_normal=None, roughness=0.82, alpha_clip=False, double_sided=False):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.use_backface_culling = not double_sided
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    if img_albedo:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(img_albedo)
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha_clip:
            nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
            mat.blend_method = "CLIP"
            mat.alpha_threshold = 0.35
    if img_normal:
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.image = bpy.data.images.load(img_normal)
        tex_n.image.colorspace_settings.name = "Non-Color"
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 1.0
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def build_cinema_fir(filename, height=22.0, base_r=0.44, max_spread=4.4, tiers=22, seed=42):
    """Build asymmetric VFX-style Douglas Fir using REAL scanned bark + real photogrammetry needle sprays."""
    clear_scene()
    rng = random.Random(seed)
    mat_bark = make_mat(
        "mat_fir_bark",
        os.path.join(OUT_TEX, "fir_bark_diffuse.jpg"),
        os.path.join(OUT_TEX, "fir_bark_nor_gl.jpg"),
        roughness=0.92,
    )
    mat_bough = make_mat(
        "mat_fir_bough",
        os.path.join(OUT_TEX, "ph_fir_bough_clean.png"),
        roughness=0.68,
        alpha_clip=True,
        double_sided=True,
    )

    # Organic gently curving trunk + real structural woody limb stubs
    tbm = bmesh.new()
    tuv = tbm.loops.layers.uv.new("UVMap")
    segs = 10
    stacks = 12
    lean_x = rng.uniform(-0.45, 0.45)
    lean_y = rng.uniform(-0.45, 0.45)
    wiggle = rng.uniform(0.0, math.tau)
    rings = []
    for s in range(stacks + 1):
        t = s / stacks
        z = t * height
        rad = base_r * ((1.0 - t * 0.90) ** 0.88)
        cx = lean_x * (t ** 1.5) + math.sin(t * 4.5 + wiggle) * 0.14 * (1.0 - t * 0.4)
        cy = lean_y * (t ** 1.5) + math.cos(t * 3.8 + wiggle) * 0.12 * (1.0 - t * 0.4)
        ring = []
        for i in range(segs):
            a = i * math.tau / segs
            flare = 1.38 if s == 0 else (1.10 if s == 1 else 1.0)
            ring.append(tbm.verts.new((cx + math.cos(a) * rad * flare, cy + math.sin(a) * rad * flare, z)))
        rings.append(ring)
    for s in range(stacks):
        for i in range(segs):
            ni = (i + 1) % segs
            f = tbm.faces.new((rings[s][i], rings[s][ni], rings[s + 1][ni], rings[s + 1][i]))
            for l, uv in zip(f.loops, ((i/segs*2, s/stacks*7), ((i+1)/segs*2, s/stacks*7),
                                       ((i+1)/segs*2, (s+1)/stacks*7), (i/segs*2, (s+1)/stacks*7))):
                l[tuv].uv = uv

    # Add lower bare dead branch stubs on bottom 16% (authentic PNW Douglas fir!)
    for _ in range(8):
        z0 = height * rng.uniform(0.08, 0.22)
        t = z0 / height
        cx = lean_x * (t ** 1.5)
        cy = lean_y * (t ** 1.5)
        ang = rng.uniform(0, math.tau)
        ln = rng.uniform(0.9, 1.8)
        p0 = Vector((cx, cy, z0))
        p1 = p0 + Vector((math.cos(ang) * ln, math.sin(ang) * ln, -ln * rng.uniform(0.18, 0.38)))
        seg = bmesh.new()
        bmesh.ops.create_cone(seg, cap_ends=True, segments=5, radius1=0.065, radius2=0.018, depth=ln)
        rot = (p1 - p0).normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
        bmesh.ops.transform(seg, matrix=Matrix.Translation((p0 + p1) * 0.5) @ rot, verts=seg.verts)
        tmp = bpy.data.meshes.new("tmp_st")
        seg.to_mesh(tmp); seg.free()
        tbm.from_mesh(tmp); bpy.data.meshes.remove(tmp)

    mesh_t = bpy.data.meshes.new("Trunk")
    tbm.normal_update(); tbm.to_mesh(mesh_t); tbm.free()
    trunk_obj = bpy.data.objects.new("Trunk", mesh_t)
    bpy.context.collection.objects.link(trunk_obj)
    trunk_obj.data.materials.append(mat_bark)
    for p in trunk_obj.data.polygons: p.use_smooth = True

    # Lush asymmetric 3D real-photogrammetry bough clusters (multiple tilted planes per limb!)
    nbm = bmesh.new()
    nuv = nbm.loops.layers.uv.new("UVMap")
    for tier in range(tiers):
        t = tier / max(1, tiers - 1)
        z_base = height * (0.14 + t * 0.82)
        cx = lean_x * (t ** 1.5) + math.sin(t * 4.5 + wiggle) * 0.14 * (1.0 - t * 0.4)
        cy = lean_y * (t ** 1.5) + math.cos(t * 3.8 + wiggle) * 0.12 * (1.0 - t * 0.4)
        # Organic irregularity: skip occasional limb for realistic dappled gaps!
        b_count = max(3, int(round(7.5 - t * 4.0)))
        env = ((1.0 - t * 0.82) ** 0.72) * (0.86 + 0.24 * math.sin(t * 11.0 + seed))
        b_len_base = max_spread * env
        rot_off = tier * 1.93 + rng.uniform(-0.35, 0.35)
        for bi in range(b_count):
            if rng.random() < 0.08 and t < 0.8:
                continue
            ang = rot_off + bi * math.tau / b_count + rng.uniform(-0.30, 0.30)
            dx, dy = math.cos(ang), math.sin(ang)
            px, py = -dy, dx
            length = b_len_base * rng.uniform(0.76, 1.24)
            wid = length * rng.uniform(0.72, 0.96)
            droop = -0.34 + t * 0.68 + rng.uniform(-0.14, 0.14)
            # Each main branch carries 2 crossed/tilted cupped real-scan bough sheets so it has FULL 3D volume from EVERY camera angle (never flat pancakes!)
            for roll_deg, pitch_off, scale_s in [(rng.uniform(-18, 18), 0.0, 1.0), (rng.uniform(38, 62) * (1 if (bi+tier)%2==0 else -1), 0.14, 0.78)]:
                L = length * scale_s
                W = wid * 0.5 * scale_s
                z0 = z_base + rng.uniform(-0.28, 0.28)
                p_tilt = math.radians(roll_deg)
                cos_r, sin_r = math.cos(p_tilt), math.sin(p_tilt)

                def pt(dist, s_off, z_curve):
                    # Apply roll around branch forward axis
                    yr = s_off * cos_r
                    zr = z_curve + s_off * sin_r
                    return Vector((cx + dx * dist + px * yr, cy + dy * dist + py * yr, z0 + zr))

                zm = (droop + pitch_off) * L * 0.45
                zt = (droop + pitch_off) * L * 0.94 - (0.45 * (1.0 - t))
                cup = 0.28 * W
                v00 = nbm.verts.new(pt(0.06, -W * 0.55, cup * 0.6))
                v01 = nbm.verts.new(pt(0.06, 0.0, 0.0))
                v02 = nbm.verts.new(pt(0.06, W * 0.55, cup * 0.6))
                v10 = nbm.verts.new(pt(L * 0.52, -W, zm + cup))
                v11 = nbm.verts.new(pt(L * 0.52, 0.0, zm))
                v12 = nbm.verts.new(pt(L * 0.52, W, zm + cup))
                v20 = nbm.verts.new(pt(L, -W * 0.80, zt + cup * 0.5))
                v21 = nbm.verts.new(pt(L, 0.0, zt))
                v22 = nbm.verts.new(pt(L, W * 0.80, zt + cup * 0.5))
                for verts, uvs in [
                    ((v00, v01, v11, v10), ((0, 0), (0.5, 0), (0.5, 0.52), (0, 0.52))),
                    ((v01, v02, v12, v11), ((0.5, 0), (1, 0), (1, 0.52), (0.5, 0.52))),
                    ((v10, v11, v21, v20), ((0, 0.52), (0.5, 0.52), (0.5, 1), (0, 1))),
                    ((v11, v12, v22, v21), ((0.5, 0.52), (1, 0.52), (1, 1), (0.5, 1))),
                ]:
                    f = nbm.faces.new(verts)
                    for l, uv in zip(f.loops, uvs):
                        l[nuv].uv = uv

    # Crown leader crossed sprays
    for ang in (0.0, 1.05, 2.1):
        dx, dy = math.cos(ang), math.sin(ang)
        z0, z1 = height * 0.86, height * 1.07
        sw = 1.05
        f = nbm.faces.new((
            nbm.verts.new((lean_x - dx * sw, lean_y - dy * sw, z0)),
            nbm.verts.new((lean_x + dx * sw, lean_y + dy * sw, z0)),
            nbm.verts.new((lean_x + dx * sw, lean_y + dy * sw, z1)),
            nbm.verts.new((lean_x - dx * sw, lean_y - dy * sw, z1)),
        ))
        for l, uv in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
            l[nuv].uv = uv

    mesh_f = bpy.data.meshes.new("Foliage")
    nbm.normal_update(); nbm.to_mesh(mesh_f); nbm.free()
    fol_obj = bpy.data.objects.new("Foliage", mesh_f)
    bpy.context.collection.objects.link(fol_obj)
    fol_obj.data.materials.append(mat_bough)
    for p in fol_obj.data.polygons: p.use_smooth = True

    export_glb(os.path.join(OUT_MODELS, filename), [trunk_obj, fol_obj])


def extract_and_decimate_ph_model(gltf_name, out_specs):
    """out_specs: list of (out_filename, pick_indices_or_all, decimate_ratio)."""
    src = os.path.join(CC0, "models", gltf_name, f"{gltf_name}_1k.gltf")
    for out_file, pick_idx, ratio in out_specs:
        clear_scene()
        bpy.ops.import_scene.gltf(filepath=src)
        meshes = sorted([o for o in bpy.data.objects if o.type == "MESH"], key=lambda o: o.name)
        if pick_idx is not None:
            chosen = [meshes[i] for i in pick_idx if i < len(meshes)]
        else:
            chosen = meshes
        # Center XY & ground bottom Z=0 (for boulders/ferns/shrubs)
        mn_z = min((o.matrix_world @ Vector(v)).z for o in chosen for v in o.bound_box)
        cx = sum((o.matrix_world @ Vector(v)).x for o in chosen for v in o.bound_box) / (len(chosen) * 8)
        cy = sum((o.matrix_world @ Vector(v)).y for o in chosen for v in o.bound_box) / (len(chosen) * 8)
        for o in chosen:
            o.location.x -= cx
            o.location.y -= cy
            o.location.z -= mn_z
            if ratio < 0.99:
                mod = o.modifiers.new("Dec", "DECIMATE")
                mod.ratio = ratio
                bpy.context.view_layer.objects.active = o
                bpy.ops.object.modifier_apply(modifier=mod.name)
        export_glb(os.path.join(OUT_MODELS, out_file), chosen)


def prepare_ferrari():
    clear_scene()
    src = os.path.join(CC0, "cars", "ferrari_uncompressed.glb")
    bpy.ops.import_scene.gltf(filepath=src)
    objs = [o for o in bpy.data.objects if o.type == "MESH"]
    # Ground check: Blender +Y is front (lights at y=+1.85, brakes at y=-1.99).
    # In glTF Y-up export, Blender +Y -> Godot -Z (FORWARD!). Already perfect!
    # Check Z min -> should be ~0.0. Shift all top-level parents cleanly.
    mn_z = min((o.matrix_world @ Vector(v)).z for o in objs for v in o.bound_box)
    for o in bpy.data.objects:
        if o.parent is None:
            o.location.z -= mn_z
    # Remove giant duplicate floor plane if any exists
    export_objs = [o for o in objs if "shadow" not in o.name.lower()]
    export_glb(os.path.join(OUT_MODELS, "ferrari_hero.glb"), export_objs)


def main():
    clean_fir_bough_texture()
    build_cinema_fir("cinema_fir_a.glb", height=23.0, base_r=0.45, max_spread=4.7, tiers=22, seed=42)
    build_cinema_fir("cinema_fir_b.glb", height=18.5, base_r=0.37, max_spread=3.9, tiers=19, seed=108)

    # Real Poly Haven photogrammetry rocks & cliff wall
    extract_and_decimate_ph_model("rock_moss_set_01", [
        ("ph_boulder_01.glb", [0], 0.45),
        ("ph_boulder_02.glb", [1], 0.45),
    ])
    extract_and_decimate_ph_model("rock_moss_set_02", [
        ("ph_boulder_03.glb", [0], 0.45),
    ])
    extract_and_decimate_ph_model("rock_face_01", [
        ("ph_cliff_wall.glb", None, 0.55),
    ])
    # Real Poly Haven photogrammetry ferns, shrubs & grass
    extract_and_decimate_ph_model("fern_02", [
        ("ph_fern.glb", None, 0.85),
    ])
    extract_and_decimate_ph_model("shrub_02", [
        ("ph_shrub.glb", [0], 0.45),
    ])
    extract_and_decimate_ph_model("grass_medium_01", [
        ("ph_grass.glb", [0, 1, 2, 3], 0.8),
    ])

    prepare_ferrari()

    # Clean up gigantic raw Poly Haven tree .bin files to save ~1.5 GB disk
    for raw in ("fir_tree_01", "pine_tree_01", "fir_sapling_medium"):
        p = os.path.join(CC0, "models", raw)
        if os.path.exists(p):
            shutil.rmtree(p)
            print("Cleaned raw heavy folder:", p)
    print("ALL V2 CINEMA PHOTOGRAMMETRY ASSETS READY!")


if __name__ == "__main__":
    main()
