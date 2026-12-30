#!/usr/bin/env python3
"""
V7 Cinema Douglas Fir Builder:
- Real Poly Haven fir_bark diffuse + normal
- Real Poly Haven scanned fir needle spray (ph_fir_bough_clean.png)
- ZERO rectangular crown leader cards! Uses delicate tapered triangular apex boughs.
- Bakes deep volumetric 3D CROWN AMBIENT OCCLUSION into vertex colors (COLOR_0):
  inner dark pine shadow (0.18) -> bright sunlit outer tips (1.0).
- Much fuller, asymmetric, drooping Pacific Northwest Douglas fir silhouette!
"""
import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Matrix

OUT_MODELS = "/home/antigravity/apex_pass/assets/models_v7"
OUT_TEX = "/home/antigravity/apex_pass/assets/textures_v2"
os.makedirs(OUT_MODELS, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, img_albedo, img_normal=None, roughness=0.80, alpha_clip=False):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.use_backface_culling = not alpha_clip
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(img_albedo)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha_clip:
        nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
        mat.blend_method = "CLIP"
        mat.alpha_threshold = 0.35
    if img_normal:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = bpy.data.images.load(img_normal)
        tn.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def build_fir_v7(filename, height=24.0, base_r=0.46, max_spread=5.2, tiers=26, seed=42):
    clear_scene()
    rng = random.Random(seed)
    mat_bark = make_mat("mat_fir_bark_v7", os.path.join(OUT_TEX, "fir_bark_diffuse.jpg"),
                        os.path.join(OUT_TEX, "fir_bark_nor_gl.jpg"), roughness=0.94)
    mat_bough = make_mat("mat_fir_bough_v7", os.path.join(OUT_TEX, "ph_fir_bough_clean.png"),
                         roughness=0.66, alpha_clip=True)

    # Organic tapering slightly curved trunk
    tbm = bmesh.new()
    tuv = tbm.loops.layers.uv.new("UVMap")
    segs, stacks = 10, 14
    lean_x, lean_y = rng.uniform(-0.42, 0.42), rng.uniform(-0.42, 0.42)
    wig = rng.uniform(0.0, math.tau)
    rings = []
    for s in range(stacks + 1):
        t = s / stacks
        z = t * height * 0.98
        rad = base_r * ((1.0 - t * 0.92) ** 0.90)
        cx = lean_x * (t ** 1.5) + math.sin(t * 4.2 + wig) * 0.14 * (1.0 - t * 0.4)
        cy = lean_y * (t ** 1.5) + math.cos(t * 3.5 + wig) * 0.12 * (1.0 - t * 0.4)
        ring = []
        for i in range(segs):
            a = i * math.tau / segs
            fl = 1.42 if s == 0 else (1.12 if s == 1 else 1.0)
            ring.append(tbm.verts.new((cx + math.cos(a) * rad * fl, cy + math.sin(a) * rad * fl, z)))
        rings.append(ring)
    for s in range(stacks):
        for i in range(segs):
            ni = (i + 1) % segs
            f = tbm.faces.new((rings[s][i], rings[s][ni], rings[s + 1][ni], rings[s + 1][i]))
            for l, uv in zip(f.loops, ((i/segs*2, s/stacks*7), ((i+1)/segs*2, s/stacks*7),
                                       ((i+1)/segs*2, (s+1)/stacks*7), (i/segs*2, (s+1)/stacks*7))):
                l[tuv].uv = uv

    # Lower bare mossy dead twigs near trunk base
    for _ in range(10):
        z0 = height * rng.uniform(0.06, 0.18)
        t = z0 / height
        cx, cy = lean_x * (t ** 1.5), lean_y * (t ** 1.5)
        ang = rng.uniform(0, math.tau)
        ln = rng.uniform(1.0, 2.1)
        p0 = Vector((cx, cy, z0))
        p1 = p0 + Vector((math.cos(ang) * ln, math.sin(ang) * ln, -ln * rng.uniform(0.22, 0.45)))
        seg = bmesh.new()
        bmesh.ops.create_cone(seg, cap_ends=True, segments=5, radius1=0.06, radius2=0.014, depth=ln)
        rot = (p1 - p0).normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
        bmesh.ops.transform(seg, matrix=Matrix.Translation((p0 + p1) * 0.5) @ rot, verts=seg.verts)
        tmp = bpy.data.meshes.new("tmp")
        seg.to_mesh(tmp); seg.free(); tbm.from_mesh(tmp); bpy.data.meshes.remove(tmp)

    mesh_t = bpy.data.meshes.new("Trunk")
    tbm.normal_update(); tbm.to_mesh(mesh_t); tbm.free()
    trunk_obj = bpy.data.objects.new("Trunk", mesh_t)
    bpy.context.collection.objects.link(trunk_obj)
    trunk_obj.data.materials.append(mat_bark)
    for p in trunk_obj.data.polygons: p.use_smooth = True

    # Lush drooping asymmetric 3D photogrammetry bough clusters with baked VERTEX COLOR AO!
    nbm = bmesh.new()
    nuv = nbm.loops.layers.uv.new("UVMap")
    ncol = nbm.loops.layers.color.new("Color")

    for tier in range(tiers):
        t = tier / max(1, tiers - 1)
        z_base = height * (0.11 + t * 0.87)
        cx = lean_x * (t ** 1.5) + math.sin(t * 4.2 + wig) * 0.14 * (1.0 - t * 0.4)
        cy = lean_y * (t ** 1.5) + math.cos(t * 3.5 + wig) * 0.12 * (1.0 - t * 0.4)
        b_count = max(3, int(round(8.0 - t * 4.5)))
        # Classic graceful tapering Douglas Fir spire silhouette!
        env = ((1.0 - t * 0.90) ** 0.78) * (0.88 + 0.22 * math.sin(t * 13.0 + seed))
        b_len_base = max(0.55, max_spread * env)
        rot_off = tier * 2.15 + rng.uniform(-0.32, 0.32)
        for bi in range(b_count):
            if rng.random() < 0.06 and t < 0.85:
                continue
            ang = rot_off + bi * math.tau / b_count + rng.uniform(-0.28, 0.28)
            dx, dy = math.cos(ang), math.sin(ang)
            px, py = -dy, dx
            length = b_len_base * rng.uniform(0.78, 1.20)
            wid = length * rng.uniform(0.68, 0.92)
            # Lower branches droop gracefully; upper apex branches sweep cleanly upward to a point!
            droop = -0.38 + t * 0.96 + rng.uniform(-0.10, 0.10)
            # Deep interior AO toward trunk & bottom of crown; sunlit outer tips!
            ao_inner = 0.22 + 0.26 * t
            ao_mid = 0.56 + 0.22 * t
            ao_tip = 0.88 + 0.12 * t
            for roll_deg, pitch_off, scale_s in [(rng.uniform(-16, 16), 0.0, 1.0),
                                                 (rng.uniform(34, 56) * (1 if (bi+tier)%2==0 else -1), 0.16, 0.76)]:
                L = length * scale_s
                W = wid * 0.5 * scale_s
                z0 = z_base + rng.uniform(-0.24, 0.24)
                rt = math.radians(roll_deg)
                cr, sr = math.cos(rt), math.sin(rt)

                def pt(dist, s_off, z_curve):
                    return Vector((cx + dx * dist + px * (s_off * cr),
                                   cy + dy * dist + py * (s_off * cr),
                                   z0 + z_curve + s_off * sr))

                zm = (droop + pitch_off) * L * 0.44
                zt = (droop + pitch_off) * L * 0.95 - (0.50 * (1.0 - t))
                cup = 0.28 * W
                v00 = nbm.verts.new(pt(0.05, -W * 0.52, cup * 0.5))
                v01 = nbm.verts.new(pt(0.05, 0.0, 0.0))
                v02 = nbm.verts.new(pt(0.05, W * 0.52, cup * 0.5))
                v10 = nbm.verts.new(pt(L * 0.52, -W, zm + cup))
                v11 = nbm.verts.new(pt(L * 0.52, 0.0, zm))
                v12 = nbm.verts.new(pt(L * 0.52, W, zm + cup))
                # Taper outer tip narrower for natural feathery evergreen silhouette!
                tip_w = W * (0.48 if t > 0.72 else 0.72)
                v20 = nbm.verts.new(pt(L, -tip_w, zt + cup * 0.4))
                v21 = nbm.verts.new(pt(L, 0.0, zt))
                v22 = nbm.verts.new(pt(L, tip_w, zt + cup * 0.4))

                # Blender UV (0,0)=bottom base, (0,1)=outer tip -> glTF flips V automatically!
                quads = [
                    ((v00, v01, v11, v10), ((0, 0.0), (0.5, 0.0), (0.5, 0.52), (0, 0.52)),
                     (ao_inner, ao_inner*0.85, ao_mid*0.92, ao_mid)),
                    ((v01, v02, v12, v11), ((0.5, 0.0), (1, 0.0), (1, 0.52), (0.5, 0.52)),
                     (ao_inner*0.85, ao_inner, ao_mid, ao_mid*0.92)),
                    ((v10, v11, v21, v20), ((0, 0.52), (0.5, 0.52), (0.5, 1.0), (0, 1.0)),
                     (ao_mid, ao_mid*0.92, ao_tip, ao_tip*0.92)),
                    ((v11, v12, v22, v21), ((0.5, 0.52), (1, 0.52), (1, 1.0), (0.5, 1.0)),
                     (ao_mid*0.92, ao_mid, ao_tip*0.92, ao_tip)),
                ]
                for verts, uvs, aos in quads:
                    f = nbm.faces.new(verts)
                    for l, uv, ao in zip(f.loops, uvs, aos):
                        l[nuv].uv = uv
                        l[ncol] = (ao, ao, ao, 1.0)

    # Delicate POINTED TRIANGULAR crown spire (NO vertical flat rectangles!)
    for bi in range(6):
        ang = bi * math.tau / 6.0
        dx, dy = math.cos(ang), math.sin(ang)
        px, py = -dy, dx
        z_bot = height * 0.90
        z_top = height * 1.06
        hw = 0.58
        v0 = nbm.verts.new((lean_x - px * hw, lean_y - py * hw, z_bot))
        v1 = nbm.verts.new((lean_x + px * hw, lean_y + py * hw, z_bot))
        v2 = nbm.verts.new((lean_x + dx * 0.08, lean_y + dy * 0.08, z_top))
        f = nbm.faces.new((v0, v1, v2))
        for l, uv, ao in zip(f.loops, ((0.1, 0.0), (0.9, 0.0), (0.5, 1.0)), (0.55, 0.55, 1.0)):
            l[nuv].uv = uv
            l[ncol] = (ao, ao, ao, 1.0)

    mesh_f = bpy.data.meshes.new("Foliage")
    nbm.normal_update(); nbm.to_mesh(mesh_f); nbm.free()
    fol_obj = bpy.data.objects.new("Foliage", mesh_f)
    bpy.context.collection.objects.link(fol_obj)
    fol_obj.data.materials.append(mat_bough)
    for p in fol_obj.data.polygons: p.use_smooth = True

    bpy.ops.object.select_all(action="DESELECT")
    trunk_obj.select_set(True); fol_obj.select_set(True)
    bpy.context.view_layer.objects.active = trunk_obj
    path = os.path.join(OUT_MODELS, filename)
    bpy.ops.export_scene.gltf(
        filepath=path, use_selection=True, export_format="GLB",
        export_apply=True, export_texcoords=True, export_normals=True,
        export_colors=True, export_materials="EXPORT", export_yup=True,
    )
    print(f"Exported {filename} ({os.path.getsize(path)/1e6:.2f} MB)")


if __name__ == "__main__":
    build_fir_v7("cinema_fir_v7_a.glb", height=24.0, base_r=0.46, max_spread=5.2, tiers=26, seed=42)
    build_fir_v7("cinema_fir_v7_b.glb", height=19.5, base_r=0.38, max_spread=4.4, tiers=22, seed=137)
    print("V7 CROWN-AO FIR TREES DONE")
