#!/usr/bin/env python3
"""
Blender 4.0 Python script to build:
1. Sculpted mid-engine hypercar (emerald-teal metallic, swan-neck wing, diffuser, twin Ti exhausts,
   recessed LED lightblade, glass canopy, wheel wells, separate 10-spoke concave bronze wheels + brakes)
2. Layered Douglas Fir & Alpine Cedar trees (curved bark trunks + curved drooping alpha branch cards)
3. Stratified mossy basalt boulders
4. Sword fern rosettes & mountain grass/lupine clumps

Blender (+X right, +Y forward, +Z up) -> glTF Y-up -> Godot (+X right, -Z forward, +Y up).
Run: blender --background --python /home/antigravity/apex_pass/tools/build_assets.py
"""
import math
import os
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

OUT_MODELS = "/home/antigravity/apex_pass/assets/models"
TEX_DIR = "/home/antigravity/apex_pass/assets/textures"
os.makedirs(OUT_MODELS, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, base_color=(0.5, 0.5, 0.5, 1.0), metallic=0.0, roughness=0.5,
             emission=None, emission_strength=0.0, alpha=1.0, img_albedo=None, img_normal=None,
             alpha_clip=False, double_sided=False):
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.use_backface_culling = not double_sided
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    if img_albedo:
        p = os.path.join(TEX_DIR, img_albedo)
        if os.path.exists(p):
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = bpy.data.images.load(p)
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
            if alpha_clip:
                nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
                mat.blend_method = "CLIP"
                mat.alpha_threshold = 0.42
    if img_normal:
        p = os.path.join(TEX_DIR, img_normal)
        if os.path.exists(p):
            tex_n = nt.nodes.new("ShaderNodeTexImage")
            tex_n.image = bpy.data.images.load(p)
            tex_n.image.colorspace_settings.name = "Non-Color"
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.inputs["Strength"].default_value = 0.85
            nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def set_smooth(obj, smooth=True):
    mesh = obj.data
    for p in mesh.polygons:
        p.use_smooth = smooth


def add_mirror_x(obj):
    mod = obj.modifiers.new("Mirror", "MIRROR")
    mod.use_axis[0] = True
    mod.use_clip = True
    mod.merge_threshold = 0.002
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)


def add_subsurf(obj, levels=2):
    mod = obj.modifiers.new("Subsurf", "SUBSURF")
    mod.levels = levels
    mod.render_levels = levels
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)


def create_mesh_obj(name, bm, mat=None, smooth=True):
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if mat:
        obj.data.materials.append(mat)
    set_smooth(obj, smooth)
    return obj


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
    print(f"Exported {path} ({len(objects)} objects)")


def build_loft_half(name, stations, mat, close_front=False, close_back=False):
    """
    Build right-half (+X) lofted surface from list of stations.
    Each station: (y, [(x, z), ...]) ordered consistently from bottom-center -> outer -> top-center.
    Mirrors across X=0 cleanly.
    """
    bm = bmesh.new()
    rings = []
    for y, pts in stations:
        ring = [bm.verts.new((x, y, z)) for (x, z) in pts]
        rings.append(ring)
    n_pts = len(rings[0])
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for j in range(n_pts - 1):
            bm.faces.new((r0[j], r0[j + 1], r1[j + 1], r1[j]))
    if close_back:
        r = rings[0]
        c = bm.verts.new((0.0, r[0].co.y, (r[0].co.z + r[-1].co.z) * 0.5))
        for j in range(n_pts - 1):
            bm.faces.new((r[j + 1], r[j], c))
    if close_front:
        r = rings[-1]
        c = bm.verts.new((0.0, r[0].co.y, (r[0].co.z + r[-1].co.z) * 0.5))
        for j in range(n_pts - 1):
            bm.faces.new((r[j], r[j + 1], c))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = create_mesh_obj(name, bm, mat, smooth=True)
    add_mirror_x(obj)
    return obj


# ==============================================================================
# HYPERCAR BUILDER
# ==============================================================================
def fender_bulge(y, center_y, half_len, peak):
    t = abs(y - center_y) / half_len
    if t >= 1.0:
        return 0.0
    c = 0.5 * (1.0 + math.cos(t * math.pi))
    return peak * (c ** 1.35)


def wheel_arch_lift(y, center_y, radius, margin=0.055):
    """Returns arch cutout height (bottom z) around wheel center."""
    r = radius + margin
    dy = abs(y - center_y)
    if dy >= r:
        return 0.0
    return math.sqrt(max(0.0, r * r - dy * dy))


def build_hypercar_body():
    mat_paint = make_mat("mat_body_paint", base_color=(0.02, 0.21, 0.19, 1.0), metallic=0.88, roughness=0.14)
    mat_carbon = make_mat("mat_carbon", base_color=(0.06, 0.065, 0.072, 1.0), metallic=0.25, roughness=0.22,
                          img_albedo="carbon_albedo.png", img_normal="carbon_normal.png")
    mat_glass = make_mat("mat_glass", base_color=(0.02, 0.035, 0.045, 1.0), metallic=0.35, roughness=0.04)
    mat_black = make_mat("mat_trim_black", base_color=(0.025, 0.027, 0.03, 1.0), metallic=0.15, roughness=0.58)
    mat_tail = make_mat("mat_taillight_red", base_color=(1.0, 0.08, 0.04, 1.0), roughness=0.1,
                        emission=(1.0, 0.07, 0.03, 1.0), emission_strength=16.0)
    mat_marker = make_mat("mat_side_marker", base_color=(0.95, 0.08, 0.04, 1.0), roughness=0.15,
                          emission=(1.0, 0.06, 0.02, 1.0), emission_strength=8.0)
    mat_head = make_mat("mat_headlight_white", base_color=(0.96, 0.98, 1.0, 1.0), roughness=0.08,
                        emission=(0.95, 0.98, 1.0, 1.0), emission_strength=12.0)
    mat_ti = make_mat("mat_exhaust_ti", base_color=(0.56, 0.58, 0.68, 1.0), metallic=0.96, roughness=0.18)

    objs = []

    # --- 1. Main Sculpted Lower + Fender Body Shell ---
    # 31 stations along Y from rear (-2.24) to nose (+2.24)
    ys = [
        -2.24, -2.18, -2.06, -1.90, -1.72, -1.56, -1.44, -1.36, -1.26, -1.12,
        -0.96, -0.78, -0.58, -0.36, -0.14,  0.08,  0.30,  0.52,  0.74,  0.94,
         1.10,  1.24,  1.36,  1.48,  1.62,  1.78,  1.94,  2.08,  2.18,  2.26
    ]
    stations = []
    for y in ys:
        # Overall planform width profile (tapers at nose & tail, wide haunches, wasp waist mid-door)
        if y < -1.36:
            t = (y + 2.24) / 0.88
            half_w = 0.80 + 0.24 * math.sin(t * math.pi * 0.5)
        elif y < 0.0:
            t = (y + 1.36) / 1.36
            half_w = 1.04 - 0.10 * math.sin(t * math.pi * 0.72)  # crisp wasp waist at side intake
        elif y < 1.36:
            t = y / 1.36
            half_w = 0.96 + 0.045 * math.sin(t * math.pi * 0.5)
        else:
            t = (y - 1.36) / 0.90
            half_w = 1.005 * (1.0 - 0.34 * (t ** 1.65))

        # Sculpted fender heights
        f_rear = fender_bulge(y, -1.34, 0.78, 0.14)
        f_front = fender_bulge(y, 1.36, 0.72, 0.13)

        # Base silhouette height
        if y < -1.95:
            z_top_center = 0.78 + (y + 2.24) * 0.28
        elif y < -0.5:
            t = (y + 1.95) / 1.45
            z_top_center = 0.86 + 0.09 * math.sin(t * math.pi * 0.5)
        elif y < 0.85:
            t = (y + 0.5) / 1.35
            z_top_center = 0.90 - 0.12 * t
        else:
            t = (y - 0.85) / 1.41
            z_top_center = 0.78 - 0.34 * (t ** 1.25)

        # Side shoulder crest (higher over fenders!)
        z_shoulder = z_top_center - 0.04 + f_rear + f_front
        if y < -1.92:
            z_shoulder = 0.79 + (y + 2.24) * 0.22
        if y > 1.85:
            z_shoulder = max(0.32, z_shoulder - (y - 1.85) * 0.28)

        # Bottom sill line + clean arch cutout over front & rear wheels
        z_bot = 0.135
        if y < -1.78:
            z_bot = 0.16 + (-1.78 - y) * 0.36  # rises cleanly over rear diffuser!
        elif y > 1.85:
            z_bot = 0.14 + (y - 1.85) * 0.18

        ar_r = wheel_arch_lift(y, -1.36, 0.355, 0.045)
        ar_f = wheel_arch_lift(y, 1.36, 0.335, 0.045)
        arch_z = max(ar_r * 0.98 + (0.355 if ar_r > 0 else 0.0),
                     ar_f * 0.98 + (0.335 if ar_f > 0 else 0.0))
        z_outer_bot = max(z_bot, arch_z)

        # Side waist indent for dramatic mid-engine air intake scoop (-0.65 .. +0.35)
        scoop = 0.0
        if -0.82 < y < 0.45:
            st = (y + 0.82) / 1.27
            scoop = 0.13 * math.sin(st * math.pi) ** 1.15

        # Flare outward slightly right above the wheel arches
        flare_r = fender_bulge(y, -1.36, 0.46, 0.045)
        flare_f = fender_bulge(y, 1.36, 0.42, 0.038)
        w_low = half_w - 0.045 - scoop * 0.65 + flare_r * 0.85 + flare_f * 0.85
        w_mid = half_w - scoop * 0.95 + flare_r + flare_f
        w_sh = half_w - 0.085 - scoop * 0.30 + flare_r * 0.55 + flare_f * 0.55
        w_deck = half_w * 0.62

        # Rear recessed fascia indent
        y_rear_lip = y
        if y < -2.18:
            z_mid = (z_outer_bot + z_shoulder) * 0.52
        else:
            z_mid = z_outer_bot + (z_shoulder - z_outer_bot) * 0.50

        # Ensure strictly ordered profile (bottom-center -> outer rocker -> mid -> fender crest -> hood/deck -> center)
        pts = [
            (0.0, z_bot + 0.03),
            (w_low * 0.58, z_bot + 0.02),
            (w_low, z_outer_bot),
            (w_mid, max(z_outer_bot + 0.05, z_mid)),
            (w_sh, max(z_outer_bot + 0.12, z_shoulder)),
            (w_deck, max(z_outer_bot + 0.13, z_top_center + (f_rear + f_front) * 0.42)),
            (w_deck * 0.42, max(z_outer_bot + 0.14, z_top_center + 0.015)),
            (0.0, max(z_outer_bot + 0.14, z_top_center)),
        ]
        stations.append((y_rear_lip, pts))

    body = build_loft_half("Hypercar_Body", stations, mat_paint, close_front=True, close_back=True)
    add_subsurf(body, levels=2)
    objs.append(body)

    # --- 2. Sculpted Teardrop Canopy / Greenhouse + Fastback Engine Cover ---
    canopy_ys = [-1.62, -1.40, -1.10, -0.78, -0.46, -0.16, 0.12, 0.40, 0.68, 0.94]
    c_stations = []
    for y in canopy_ys:
        if y < -0.16:
            t = (y + 1.62) / 1.46
            hw = 0.24 + 0.41 * math.sin(t * math.pi * 0.5) ** 0.72
            hz = 0.85 + 0.275 * math.sin(t * math.pi * 0.5) ** 0.78
            side_z = 0.84 + 0.05 * math.sin(t * math.pi)
        else:
            t = (y + 0.16) / 1.10
            hw = 0.65 * (1.0 - 0.52 * (t ** 1.4))
            hz = 1.125 - 0.365 * (t ** 1.45)
            side_z = 0.89 - 0.16 * (t ** 1.2)
        c_stations.append((y, [
            (0.0, side_z - 0.06),
            (hw, side_z - 0.04),
            (hw * 0.92, side_z + (hz - side_z) * 0.48),
            (hw * 0.56, hz - 0.015),
            (0.0, hz),
        ]))
    canopy = build_loft_half("Hypercar_Canopy_Glass", c_stations, mat_glass, close_front=True, close_back=True)
    add_subsurf(canopy, levels=2)
    objs.append(canopy)

    # Gloss carbon roof spine & overhead canopy arch cap
    roof_ys = [-1.18, -0.82, -0.44, -0.08, 0.24, 0.52]
    r_stations = []
    for y in roof_ys:
        if y < -0.16:
            t = (y + 1.62) / 1.46
            hw = 0.20 + 0.36 * math.sin(min(1.0, t) * math.pi * 0.5) ** 0.75
            hz = 0.855 + 0.285 * math.sin(min(1.0, t) * math.pi * 0.5) ** 0.78
        else:
            t = (y + 0.16) / 1.10
            hw = 0.56 * (1.0 - 0.45 * (t ** 1.35))
            hz = 1.14 - 0.35 * (t ** 1.45)
        r_stations.append((y, [
            (0.0, hz - 0.018),
            (hw * 0.84, hz - 0.025),
            (hw * 0.48, hz + 0.008),
            (0.0, hz + 0.016),
        ]))
    roof = build_loft_half("Hypercar_Roof_Carbon", r_stations, mat_carbon, close_front=True, close_back=True)
    add_subsurf(roof, levels=1)
    objs.append(roof)

    # Angled side engine-bay carbon louver vents (4 slats per side, matching ref_car_rear_detail)
    for side in (-1, 1):
        for i in range(4):
            y_c = -0.78 - i * 0.15
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=1.0)
            bmesh.ops.scale(bm, vec=(0.13, 0.075, 0.018), verts=bm.verts)
            bmesh.ops.rotate(bm, cent=(0, 0, 0),
                             matrix=Euler((math.radians(-10), math.radians(side * 28), math.radians(side * -14))).to_matrix(),
                             verts=bm.verts)
            bmesh.ops.translate(bm, vec=(side * (0.45 - i * 0.022), y_c, 0.99 - i * 0.032), verts=bm.verts)
            objs.append(create_mesh_obj(f"Hypercar_Louver_{side}_{i}", bm, mat_carbon, smooth=False))

    # --- 3. Carbon Fiber Front Splitter + Side Skirts + Rear Diffuser ---
    # Front splitter
    bm = bmesh.new()
    sp_pts = [
        (-0.88, 2.02), (-0.64, 2.26), (0.0, 2.34), (0.64, 2.26), (0.88, 2.02),
        (0.95, 1.82), (-0.95, 1.82),
    ]
    v_bot = [bm.verts.new((x, y, 0.095)) for (x, y) in sp_pts]
    v_top = [bm.verts.new((x, y, 0.125)) for (x, y) in sp_pts]
    bm.faces.new(v_bot[::-1])
    bm.faces.new(v_top)
    for i in range(len(sp_pts)):
        ni = (i + 1) % len(sp_pts)
        bm.faces.new((v_bot[i], v_bot[ni], v_top[ni], v_top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    objs.append(create_mesh_obj("Hypercar_Front_Splitter", bm, mat_carbon, smooth=False))

    # Side aero skirts with sharp rear shark-fin winglets
    for side in (-1, 1):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(0.14, 1.90, 0.032), verts=bm.verts)
        bmesh.ops.translate(bm, vec=(side * 0.94, 0.0, 0.115), verts=bm.verts)
        objs.append(create_mesh_obj(f"Hypercar_Skirt_{side}", bm, mat_carbon, smooth=False))
        # Shark-fin winglet ahead of rear wheel
        bm = bmesh.new()
        w_pts = [(0, -0.92, 0.11), (0, -0.58, 0.11), (0, -0.92, 0.31)]
        v0 = [bm.verts.new((side * 0.99, y, z)) for (_, y, z) in w_pts]
        v1 = [bm.verts.new((side * 1.015, y, z)) for (_, y, z) in w_pts]
        bm.faces.new(v0)
        bm.faces.new(v1[::-1])
        for i in range(3):
            ni = (i + 1) % 3
            bm.faces.new((v0[i], v0[ni], v1[ni], v1[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        objs.append(create_mesh_obj(f"Hypercar_Winglet_{side}", bm, mat_carbon, smooth=False))

    # Rear carbon diffuser panel tucked cleanly under the rear bumper curve
    diff_bm = bmesh.new()
    for sx in (-0.66, -0.40, -0.17, 0.17, 0.40, 0.66):
        pts_d = [
            (sx, -1.68, 0.125), (sx, -2.14, 0.165), (sx, -2.19, 0.34), (sx, -1.94, 0.28)
        ]
        th = 0.011
        va = [diff_bm.verts.new((x - th, y, z)) for (x, y, z) in pts_d]
        vb = [diff_bm.verts.new((x + th, y, z)) for (x, y, z) in pts_d]
        diff_bm.faces.new(va)
        diff_bm.faces.new(vb[::-1])
        for i in range(4):
            ni = (i + 1) % 4
            diff_bm.faces.new((va[i], va[ni], vb[ni], vb[i]))
    bmesh.ops.recalc_face_normals(diff_bm, faces=diff_bm.faces)
    objs.append(create_mesh_obj("Hypercar_Diffuser_Strakes", diff_bm, mat_carbon, smooth=False))

    # Curved flush rear diffuser shroud hugging the tail contour
    ds_bm = bmesh.new()
    d_xs = [-0.74, -0.52, -0.24, 0.0, 0.24, 0.52, 0.74]
    d_rings = []
    for x in d_xs:
        cy = -2.17 + 0.12 * (abs(x) / 0.74) ** 2.0
        d_rings.append([
            ds_bm.verts.new((x, cy + 0.26, 0.17)),
            ds_bm.verts.new((x, cy, 0.29)),
            ds_bm.verts.new((x, cy + 0.01, 0.49)),
            ds_bm.verts.new((x, cy + 0.14, 0.51)),
        ])
    for i in range(len(d_rings) - 1):
        r0, r1 = d_rings[i], d_rings[i + 1]
        for j in range(3):
            ds_bm.faces.new((r0[j], r1[j], r1[j + 1], r0[j + 1]))
    bmesh.ops.recalc_face_normals(ds_bm, faces=ds_bm.faces)
    objs.append(create_mesh_obj("Hypercar_Diffuser_Arch", ds_bm, mat_carbon, smooth=True))

    # Twin center-exit blued-titanium exhaust pipes recessed cleanly into diffuser
    for side in (-1, 1):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=False, segments=32, radius1=0.056, radius2=0.060, depth=0.16)
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler((math.radians(90), 0, 0)).to_matrix(), verts=bm.verts)
        bmesh.ops.translate(bm, vec=(side * 0.088, -2.185, 0.42), verts=bm.verts)
        objs.append(create_mesh_obj(f"Hypercar_Exhaust_{side}", bm, mat_ti, smooth=True))
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=0.050, radius2=0.050, depth=0.04)
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler((math.radians(90), 0, 0)).to_matrix(), verts=bm.verts)
        bmesh.ops.translate(bm, vec=(side * 0.088, -2.14, 0.42), verts=bm.verts)
        objs.append(create_mesh_obj(f"Hypercar_Exhaust_In_{side}", bm, mat_black, smooth=True))

    # --- 4. Swan-Neck Carbon Rear Wing + Sleek Carved Endplates ---
    wing_bm = bmesh.new()
    xs_w = [-0.90, -0.74, -0.42, 0.0, 0.42, 0.74, 0.90]
    airfoil = [(0.14, 0.014), (0.04, 0.024), (-0.11, 0.038), (-0.14, 0.026), (-0.09, -0.008), (0.04, -0.010)]
    w_rings = []
    for x in xs_w:
        sweep_y = -0.045 * (abs(x) / 0.90) ** 1.4
        camber_z = 0.022 * (1.0 - (abs(x) / 0.90) ** 2)
        ring = [wing_bm.verts.new((x, -2.02 + dy + sweep_y, 1.07 + dz + camber_z)) for (dy, dz) in airfoil]
        w_rings.append(ring)
    for i in range(len(w_rings) - 1):
        r0, r1 = w_rings[i], w_rings[i + 1]
        for j in range(len(airfoil)):
            nj = (j + 1) % len(airfoil)
            wing_bm.faces.new((r0[j], r1[j], r1[nj], r0[nj]))
    wing_bm.faces.new(w_rings[0][::-1])
    wing_bm.faces.new(w_rings[-1])
    bmesh.ops.recalc_face_normals(wing_bm, faces=wing_bm.faces)
    objs.append(create_mesh_obj("Hypercar_Rear_Wing", wing_bm, mat_carbon, smooth=True))

    for side in (-1, 1):
        bm = bmesh.new()
        ep = [(-1.86, 1.02), (-2.18, 0.99), (-2.22, 1.13), (-2.00, 1.17), (-1.84, 1.09)]
        v0 = [bm.verts.new((side * 0.90, y, z)) for (y, z) in ep]
        v1 = [bm.verts.new((side * 0.916, y, z)) for (y, z) in ep]
        bm.faces.new(v0)
        bm.faces.new(v1[::-1])
        for i in range(len(ep)):
            ni = (i + 1) % len(ep)
            bm.faces.new((v0[i], v0[ni], v1[ni], v1[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        objs.append(create_mesh_obj(f"Hypercar_Wing_Endplate_{side}", bm, mat_carbon, smooth=False))

        py_bm = bmesh.new()
        py_pts = [
            (side * 0.28, -1.64, 0.87),
            (side * 0.29, -1.81, 1.02),
            (side * 0.30, -1.97, 1.12),
            (side * 0.30, -2.08, 1.09),
        ]
        for k in range(len(py_pts) - 1):
            p0, p1 = Vector(py_pts[k]), Vector(py_pts[k + 1])
            mid = (p0 + p1) * 0.5
            d = p1 - p0
            seg = bmesh.new()
            bmesh.ops.create_cube(seg, size=1.0)
            bmesh.ops.scale(seg, vec=(0.022, d.length * 1.18, 0.054), verts=seg.verts)
            rot = d.normalized().to_track_quat("Y", "Z").to_matrix().to_4x4()
            bmesh.ops.transform(seg, matrix=Matrix.Translation(mid) @ rot, verts=seg.verts)
            tmp_mesh = bpy.data.meshes.new("tmp_py")
            seg.to_mesh(tmp_mesh)
            seg.free()
            py_bm.from_mesh(tmp_mesh)
            bpy.data.meshes.remove(tmp_mesh)
        objs.append(create_mesh_obj(f"Hypercar_Wing_Pylon_{side}", py_bm, mat_carbon, smooth=True))

    # --- 5. Flush Curved Taillight Recess & Full-Width Razor-Thin Crimson LED Blade ---
    th_bm = bmesh.new()
    tl_xs = [-0.79, -0.62, -0.36, 0.0, 0.36, 0.62, 0.79]
    th_rings = []
    for x in tl_xs:
        cy = -2.265 + 0.165 * (abs(x) / 0.79) ** 2.1
        cz = 0.728 + 0.018 * (abs(x) / 0.79) ** 2.0
        th_rings.append([
            th_bm.verts.new((x, cy + 0.12, cz - 0.038)),
            th_bm.verts.new((x, cy, cz - 0.032)),
            th_bm.verts.new((x, cy, cz + 0.032)),
            th_bm.verts.new((x, cy + 0.12, cz + 0.038)),
        ])
    for i in range(len(th_rings) - 1):
        r0, r1 = th_rings[i], th_rings[i + 1]
        for j in range(3):
            th_bm.faces.new((r0[j], r1[j], r1[j + 1], r0[j + 1]))
    bmesh.ops.recalc_face_normals(th_bm, faces=th_bm.faces)
    objs.append(create_mesh_obj("Hypercar_Taillight_Housing", th_bm, mat_black, smooth=True))

    tl_bm = bmesh.new()
    rings = []
    for x in tl_xs:
        curve_y = -2.282 + 0.165 * (abs(x) / 0.79) ** 2.1
        curve_z = 0.728 + 0.018 * (abs(x) / 0.79) ** 2.0
        rings.append([
            tl_bm.verts.new((x, curve_y + 0.012, curve_z - 0.015)),
            tl_bm.verts.new((x, curve_y - 0.012, curve_z)),
            tl_bm.verts.new((x, curve_y + 0.012, curve_z + 0.015)),
            tl_bm.verts.new((x, curve_y + 0.032, curve_z)),
        ])
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for j in range(4):
            nj = (j + 1) % 4
            tl_bm.faces.new((r0[j], r1[j], r1[nj], r0[nj]))
    bmesh.ops.recalc_face_normals(tl_bm, faces=tl_bm.faces)
    objs.append(create_mesh_obj("Hypercar_Taillight_LED", tl_bm, mat_tail, smooth=True))

    # --- 6. Recessed Dark Front Grille + Flush Slim Laser LED Headlight Blades ---
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(1.12, 0.24, 0.14), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(0.0, 2.08, 0.21), verts=bm.verts)
    objs.append(create_mesh_obj("Hypercar_Front_Grille", bm, mat_black, smooth=False))

    for side in (-1, 1):
        # Sleek flush LED brow blade hugging leading edge of front fender (no protruding box!)
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(0.24, 0.045, 0.022), verts=bm.verts)
        bmesh.ops.rotate(bm, cent=(0, 0, 0),
                         matrix=Euler((math.radians(-16), math.radians(side * 10), math.radians(side * -28))).to_matrix(),
                         verts=bm.verts)
        bmesh.ops.translate(bm, vec=(side * 0.61, 1.98, 0.48), verts=bm.verts)
        objs.append(create_mesh_obj(f"Hypercar_Headlight_{side}", bm, mat_head, smooth=True))

    # --- 7. Side Aero Mirrors ---
    for side in (-1, 1):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=8, radius=1.0)
        bmesh.ops.scale(bm, vec=(0.105, 0.062, 0.040), verts=bm.verts)
        bmesh.ops.translate(bm, vec=(side * 0.94, 0.48, 0.82), verts=bm.verts)
        objs.append(create_mesh_obj(f"Hypercar_Mirror_{side}", bm, mat_carbon, smooth=True))
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(0.14, 0.032, 0.016), verts=bm.verts)
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler((0, math.radians(side * -22), 0)).to_matrix(), verts=bm.verts)
        bmesh.ops.translate(bm, vec=(side * 0.85, 0.47, 0.79), verts=bm.verts)
        objs.append(create_mesh_obj(f"Hypercar_Mirror_Stalk_{side}", bm, mat_carbon, smooth=False))

    # --- 8. Tucked Inner Black Wheel-Well Liners + Underbody Floor ---
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(1.60, 3.70, 0.055), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(0.0, -0.02, 0.14), verts=bm.verts)
    objs.append(create_mesh_obj("Hypercar_Underbody", bm, mat_black, smooth=False))

    # Keep liners tucked strictly inboard (smaller radius & x offset inboard) so they NEVER poke out!
    for (wx, wy, rad) in [(-0.62, 1.36, 0.30), (0.62, 1.36, 0.30), (-0.64, -1.36, 0.32), (0.64, -1.36, 0.32)]:
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=rad, radius2=rad, depth=0.30)
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler((0, math.radians(90), 0)).to_matrix(), verts=bm.verts)
        bmesh.ops.translate(bm, vec=(wx, wy, rad + 0.02), verts=bm.verts)
        objs.append(create_mesh_obj(f"Hypercar_WheelWell_{wx:.2f}_{wy:.2f}", bm, mat_black, smooth=True))

    return objs


def build_wheel(name, radius=0.35, width=0.31, side=1):
    """Build detailed concave bronze 10-spoke forged wheel + tire + rotor + copper caliper."""
    mat_tire = make_mat("mat_tire", base_color=(0.032, 0.034, 0.036, 1.0), metallic=0.05, roughness=0.42,
                        img_normal="tire_tread_normal.png")
    mat_bronze = make_mat("mat_bronze_rim", base_color=(0.46, 0.33, 0.20, 1.0), metallic=0.92, roughness=0.22)
    mat_rotor = make_mat("mat_brake_disc", base_color=(0.30, 0.31, 0.32, 1.0), metallic=0.88, roughness=0.34)
    mat_caliper = make_mat("mat_caliper", base_color=(0.72, 0.30, 0.08, 1.0), metallic=0.75, roughness=0.25)

    parts = []
    rim_r = radius * 0.72
    hw = width * 0.5

    # Tire profile revolved around X axis
    bm = bmesh.new()
    segs = 36
    profile = [
        (-hw * 0.86, rim_r),
        (-hw * 0.98, rim_r + (radius - rim_r) * 0.45),
        (-hw * 0.94, radius - 0.018),
        (-hw * 0.72, radius),
        (hw * 0.72, radius),
        (hw * 0.94, radius - 0.018),
        (hw * 0.98, rim_r + (radius - rim_r) * 0.45),
        (hw * 0.86, rim_r),
        (hw * 0.78, rim_r - 0.015),
        (-hw * 0.78, rim_r - 0.015),
    ]
    rings = []
    for i in range(segs):
        ang = i * math.tau / segs
        ca, sa = math.cos(ang), math.sin(ang)
        rings.append([bm.verts.new((px, ca * pr, sa * pr)) for (px, pr) in profile])
    for i in range(segs):
        r0, r1 = rings[i], rings[(i + 1) % segs]
        for j in range(len(profile)):
            nj = (j + 1) % len(profile)
            bm.faces.new((r0[j], r1[j], r1[nj], r0[nj]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    tire = create_mesh_obj(f"{name}_Tire", bm, mat_tire, smooth=True)
    parts.append(tire)

    # Outer forged bronze rim barrel
    bm = bmesh.new()
    r_prof = [
        (side * hw * 0.84, rim_r),
        (side * hw * 0.86, rim_r - 0.022),
        (-side * hw * 0.68, rim_r - 0.032),
        (-side * hw * 0.68, rim_r - 0.010),
    ]
    rings = []
    for i in range(segs):
        ang = i * math.tau / segs
        ca, sa = math.cos(ang), math.sin(ang)
        rings.append([bm.verts.new((px, ca * pr, sa * pr)) for (px, pr) in r_prof])
    for i in range(segs):
        r0, r1 = rings[i], rings[(i + 1) % segs]
        for j in range(len(r_prof)):
            nj = (j + 1) % len(r_prof)
            bm.faces.new((r0[j], r1[j], r1[nj], r0[nj]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    parts.append(create_mesh_obj(f"{name}_Barrel", bm, mat_bronze, smooth=True))

    # 10 concave Y-spokes + center hub
    sp_bm = bmesh.new()
    for k in range(5):
        base_ang = k * math.tau / 5.0
        for branch in (-1, 1):
            a_in = base_ang + branch * 0.07
            a_out = base_ang + branch * 0.27
            p0 = Vector((side * hw * 0.24, math.cos(a_in) * 0.055, math.sin(a_in) * 0.055))
            p1 = Vector((side * hw * 0.78, math.cos(a_out) * (rim_r - 0.015), math.sin(a_out) * (rim_r - 0.015)))
            mid = (p0 + p1) * 0.5
            d = p1 - p0
            seg = bmesh.new()
            bmesh.ops.create_cube(seg, size=1.0)
            bmesh.ops.scale(seg, vec=(0.022, 0.018, d.length), verts=seg.verts)
            rot = d.normalized().to_track_quat("Z", "X").to_matrix().to_4x4()
            bmesh.ops.transform(seg, matrix=Matrix.Translation(mid) @ rot, verts=seg.verts)
            tmp = bpy.data.meshes.new("tmp_sp")
            seg.to_mesh(tmp)
            seg.free()
            sp_bm.from_mesh(tmp)
            bpy.data.meshes.remove(tmp)
    # Center-lock hub cap
    hub = bmesh.new()
    bmesh.ops.create_cone(hub, cap_ends=True, segments=20, radius1=0.068, radius2=0.054, depth=0.075)
    bmesh.ops.rotate(hub, cent=(0, 0, 0), matrix=Euler((0, math.radians(90 * side), 0)).to_matrix(), verts=hub.verts)
    bmesh.ops.translate(hub, vec=(side * hw * 0.28, 0, 0), verts=hub.verts)
    tmp = bpy.data.meshes.new("tmp_hub")
    hub.to_mesh(tmp)
    hub.free()
    sp_bm.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)
    parts.append(create_mesh_obj(f"{name}_Spokes", sp_bm, mat_bronze, smooth=True))

    # Drilled carbon-ceramic brake rotor
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=28, radius1=rim_r * 0.80, radius2=rim_r * 0.80, depth=0.032)
    bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler((0, math.radians(90), 0)).to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(-side * hw * 0.06, 0, 0), verts=bm.verts)
    parts.append(create_mesh_obj(f"{name}_Rotor", bm, mat_rotor, smooth=True))

    # 6-piston anodized copper caliper
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(0.075, 0.11, 0.17), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(-side * hw * 0.04, -rim_r * 0.62, 0.04), verts=bm.verts)
    parts.append(create_mesh_obj(f"{name}_Caliper", bm, mat_caliper, smooth=True))

    # Parent all parts into single joined object? No, keep wheel origin at center!
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    wheel_obj = bpy.context.view_layer.objects.active
    wheel_obj.name = name
    return wheel_obj


# ==============================================================================
# NATURE ASSETS (TREES, BOULDERS, FERNS, GRASS)
# ==============================================================================
def build_fir_tree(filename, height=19.0, base_radius=0.42, crown_width=3.6, tiers=14, seed=42):
    clear_scene()
    rng = random.Random(seed)
    mat_bark = make_mat("mat_bark", base_color=(0.24, 0.17, 0.13, 1.0), roughness=0.92,
                        img_albedo="bark_albedo.png", img_normal="bark_normal.png")
    mat_needles = make_mat("mat_pine_needles", base_color=(1, 1, 1, 1), roughness=0.68,
                           img_albedo="pine_branch.png", alpha_clip=True, double_sided=True)

    # Tapered slightly curved trunk
    bm = bmesh.new()
    segs = 8
    stacks = 10
    rings = []
    lean_x = rng.uniform(-0.35, 0.35)
    lean_y = rng.uniform(-0.35, 0.35)
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for s in range(stacks + 1):
        t = s / stacks
        z = t * height
        rad = base_radius * (1.0 - t * 0.88) ** 0.85
        cx = lean_x * (t ** 1.6)
        cy = lean_y * (t ** 1.6)
        ring = []
        for i in range(segs):
            a = i * math.tau / segs
            flare = 1.32 if s == 0 else (1.08 if s == 1 else 1.0)
            ring.append(bm.verts.new((cx + math.cos(a) * rad * flare, cy + math.sin(a) * rad * flare, z)))
        rings.append(ring)
    for s in range(stacks):
        for i in range(segs):
            ni = (i + 1) % segs
            f = bm.faces.new((rings[s][i], rings[s][ni], rings[s + 1][ni], rings[s + 1][i]))
            u0, u1 = i / segs * 2.0, (i + 1) / segs * 2.0
            v0, v1 = s / stacks * 6.0, (s + 1) / stacks * 6.0
            f.loops[0][uv_layer].uv = (u0, v0)
            f.loops[1][uv_layer].uv = (u1, v0)
            f.loops[2][uv_layer].uv = (u1, v1)
            f.loops[3][uv_layer].uv = (u0, v1)
    trunk = create_mesh_obj("Trunk", bm, mat_bark, smooth=True)

    # Layered drooping curved branch bough cards
    nbm = bmesh.new()
    nuv = nbm.loops.layers.uv.new("UVMap")
    for tier in range(tiers):
        t = tier / max(1, tiers - 1)
        z_base = height * (0.09 + t * 0.88)
        cx = lean_x * ((z_base / height) ** 1.6)
        cy = lean_y * ((z_base / height) ** 1.6)
        b_count = int(9 - t * 4.0) + (1 if rng.random() > 0.35 else 0)
        b_len = crown_width * (1.0 - t * 0.80) ** 0.68 * rng.uniform(0.90, 1.16)
        b_wid = b_len * rng.uniform(0.76, 0.96)
        rot_off = tier * 1.17 + rng.uniform(-0.2, 0.2)
        for bi in range(b_count):
            ang = rot_off + bi * math.tau / b_count + rng.uniform(-0.22, 0.22)
            dx, dy = math.cos(ang), math.sin(ang)
            px, py = -dy, dx
            droop = -0.35 + t * 0.62  # lower branches droop downward heavily, crown reaches up!
            length = b_len * rng.uniform(0.82, 1.12)
            wid = b_wid * 0.5
            # 3-segment curved V-cupped bough card for lush 3D volume from all angles!
            z0 = z_base + rng.uniform(-0.25, 0.25)
            z_mid = z0 + droop * length * 0.42
            z_tip = z0 + droop * length * 0.92 - (0.35 * (1.0 - t))
            cup = 0.22 * wid
            roll = rng.uniform(-0.18, 0.18)

            def pt(dist, side_s, z_val):
                return Vector((cx + dx * dist + px * side_s, cy + dy * dist + py * side_s, z_val + side_s * roll))

            v_0l = nbm.verts.new(pt(0.08, -wid * 0.6, z0 + cup))
            v_0c = nbm.verts.new(pt(0.08, 0.0, z0))
            v_0r = nbm.verts.new(pt(0.08, wid * 0.6, z0 + cup))
            v_1l = nbm.verts.new(pt(length * 0.55, -wid, z_mid + cup * 0.8))
            v_1c = nbm.verts.new(pt(length * 0.55, 0.0, z_mid))
            v_1r = nbm.verts.new(pt(length * 0.55, wid, z_mid + cup * 0.8))
            v_2l = nbm.verts.new(pt(length, -wid * 0.72, z_tip + cup * 0.5))
            v_2c = nbm.verts.new(pt(length, 0.0, z_tip))
            v_2r = nbm.verts.new(pt(length, wid * 0.72, z_tip + cup * 0.5))

            quads = [
                ((v_0l, v_0c, v_1c, v_1l), ((0.0, 0.0), (0.5, 0.0), (0.5, 0.55), (0.0, 0.55))),
                ((v_0c, v_0r, v_1r, v_1c), ((0.5, 0.0), (1.0, 0.0), (1.0, 0.55), (0.5, 0.55))),
                ((v_1l, v_1c, v_2c, v_2l), ((0.0, 0.55), (0.5, 0.55), (0.5, 1.0), (0.0, 1.0))),
                ((v_1c, v_1r, v_2r, v_2c), ((0.5, 0.55), (1.0, 0.55), (1.0, 1.0), (0.5, 1.0))),
            ]
            for verts, uvs in quads:
                f = nbm.faces.new(verts)
                for l, uv in zip(f.loops, uvs):
                    l[nuv].uv = uv
    # Top spire crossed cards
    for ang in (0.0, math.pi * 0.5):
        dx, dy = math.cos(ang), math.sin(ang)
        z0, z1 = height * 0.86, height * 1.06
        sw = 0.82
        f = nbm.faces.new((
            nbm.verts.new((lean_x - dx * sw, lean_y - dy * sw, z0)),
            nbm.verts.new((lean_x + dx * sw, lean_y + dy * sw, z0)),
            nbm.verts.new((lean_x + dx * sw, lean_y + dy * sw, z1)),
            nbm.verts.new((lean_x - dx * sw, lean_y - dy * sw, z1)),
        ))
        for l, uv in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
            l[nuv].uv = uv
    foliage = create_mesh_obj("Foliage", nbm, mat_needles, smooth=True)
    export_glb(os.path.join(OUT_MODELS, filename), [trunk, foliage])


def build_boulder(filename, scale_vec=(1.4, 1.1, 0.85), seed=10):
    clear_scene()
    mat_rock = make_mat("mat_boulder", base_color=(0.35, 0.36, 0.34, 1.0), roughness=0.88,
                        img_albedo="moss_rock_albedo.png", img_normal="moss_rock_normal.png")
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    rng = random.Random(seed)
    # Stratified rock fracture planes
    phases = [(rng.uniform(0, 6.28), rng.uniform(1.6, 3.8)) for _ in range(5)]
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for v in bm.verts:
        p = v.co
        n = 0.0
        for (ph, freq) in phases:
            n += math.sin(p.x * freq + ph) * math.cos(p.y * freq * 0.9 - ph) * 0.09
            n += math.sin(p.z * freq * 1.4 + ph) * 0.06
        strata = math.sin(p.z * 7.5 + p.x * 1.5) * 0.045
        factor = 1.0 + n + strata
        v.co = Vector((p.x * scale_vec[0] * factor, p.y * scale_vec[1] * factor,
                       max(-0.22 * scale_vec[2], p.z * scale_vec[2] * factor)))
    # Box-like UV projection
    for f in bm.faces:
        ax = f.normal
        for l in f.loops:
            c = l.vert.co
            if abs(ax.z) > 0.6:
                l[uv_layer].uv = (c.x * 0.45, c.y * 0.45)
            elif abs(ax.x) > abs(ax.y):
                l[uv_layer].uv = (c.y * 0.45, c.z * 0.45)
            else:
                l[uv_layer].uv = (c.x * 0.45, c.z * 0.45)
    rock = create_mesh_obj("Boulder", bm, mat_rock, smooth=True)
    export_glb(os.path.join(OUT_MODELS, filename), [rock])


def build_fern_clump(filename="fern_clump.glb"):
    clear_scene()
    mat_fern = make_mat("mat_fern", base_color=(1, 1, 1, 1), roughness=0.58,
                        img_albedo="fern_frond.png", alpha_clip=True, double_sided=True)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rng = random.Random(88)
    for i in range(11):
        ang = i * math.tau / 11.0 + rng.uniform(-0.18, 0.18)
        ln = rng.uniform(0.68, 1.08)
        wid = ln * 0.24
        pitch = rng.uniform(0.42, 0.85)
        dx, dy = math.cos(ang), math.sin(ang)
        px, py = -dy, dx
        segs = 3
        prev_l = prev_r = None
        for s in range(segs + 1):
            t = s / segs
            r = ln * t * math.cos(pitch * (1.0 - t * 0.45))
            z = ln * math.sin(pitch) * t - 0.34 * ln * (t ** 2.1) + 0.04
            wl = wid * (1.0 - t * 0.18)
            vl = bm.verts.new((dx * r - px * wl, dy * r - py * wl, z))
            vr = bm.verts.new((dx * r + px * wl, dy * r + py * wl, z))
            if prev_l is not None:
                f = bm.faces.new((prev_l, prev_r, vr, vl))
                v0, v1 = (s - 1) / segs, t
                for l, u in zip(f.loops, ((0, v0), (1, v0), (1, v1), (0, v1))):
                    l[uv].uv = u
            prev_l, prev_r = vl, vr
    fern = create_mesh_obj("FernClump", bm, mat_fern, smooth=True)
    export_glb(os.path.join(OUT_MODELS, filename), [fern])


def build_grass_tuft(filename="grass_tuft.glb"):
    clear_scene()
    mat_grass = make_mat("mat_grass", base_color=(1, 1, 1, 1), roughness=0.66,
                         img_albedo="grass_blade.png", alpha_clip=True, double_sided=True)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    for ang, h, w in [(0.0, 0.56, 0.42), (1.05, 0.48, 0.38), (2.10, 0.52, 0.40)]:
        dx, dy = math.cos(ang), math.sin(ang)
        f = bm.faces.new((
            bm.verts.new((-dx * w, -dy * w, -0.04)),
            bm.verts.new((dx * w, dy * w, -0.04)),
            bm.verts.new((dx * w, dy * w, h)),
            bm.verts.new((-dx * w, -dy * w, h)),
        ))
        for l, u in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
            l[uv].uv = u
    g = create_mesh_obj("GrassTuft", bm, mat_grass, smooth=False)
    export_glb(os.path.join(OUT_MODELS, filename), [g])


def main():
    # 1. Hypercar + separate rotating wheels
    clear_scene()
    body_objs = build_hypercar_body()
    export_glb(os.path.join(OUT_MODELS, "hypercar.glb"), body_objs)

    for (wname, rad, wid, side) in [
        ("wheel_fl", 0.335, 0.265, -1),
        ("wheel_fr", 0.335, 0.265, 1),
        ("wheel_rl", 0.355, 0.325, -1),
        ("wheel_rr", 0.355, 0.325, 1),
    ]:
        clear_scene()
        w = build_wheel(wname, radius=rad, width=wid, side=side)
        export_glb(os.path.join(OUT_MODELS, f"{wname}.glb"), [w])

    # 2. Nature assets — lush full Douglas Firs & Cedars
    build_fir_tree("fir_tree_a.glb", height=21.0, base_radius=0.45, crown_width=5.1, tiers=24, seed=42)
    build_fir_tree("fir_tree_b.glb", height=17.5, base_radius=0.38, crown_width=4.2, tiers=21, seed=99)
    build_boulder("boulder_a.glb", scale_vec=(1.5, 1.15, 0.90), seed=12)
    build_boulder("boulder_b.glb", scale_vec=(2.3, 1.6, 1.15), seed=55)
    build_fern_clump("fern_clump.glb")
    build_grass_tuft("grass_tuft.glb")
    print("ALL BLENDER ASSETS BUILT SUCCESSFULLY!")


if __name__ == "__main__":
    main()
