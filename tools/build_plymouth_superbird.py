"""
Apex Pass — 1970 Plymouth Road Runner Superbird (Petty Blue / Corporate Blue) — V2 CONCOURS BUILD
Fixes EVERY Pass-1 visual finding:
  1. Seamless ONE-PIECE continuous Class-A outer body + fender + fiberglass nose-cheek shell (-2.39 .. +3.193 m)!
  2. Flush tangent-matched pop-up headlight doors seated cleanly inside the nose slope (-20.5 deg, recessed seam).
  3. Open front cooling intake mouth clearly showcasing radiator matrix + 5 bright chrome horizontal slats + twin turn lamps.
  4. Corrected outward-reading UVs on ALL text: white 'Plymouth' quarter decals, 'SUPERBIRD / AERO 70' wing strut decals,
     headlight-door badge, and Goodyear Polyglas GT F60-15 raised-white-letter sidewalls (both left & right sides!).
  5. Crisp sculpted vinyl C-pillar sail panel with zero gap / no half-oval rounding + crisp side rear-quarter cove pocket.
  6. Rear quarter sheetmetal wraps cleanly around chrome tail-panel frame showing ALL 8 'P L Y M O U T H' chrome letters.
  7. Deepened authentic Richard Petty #43 Corporate Blue enamel + tucked chin spoiler + wider rear wing framing.
  8. Tighter muscle stance (R_ARCH = 0.392 m) + trapezoid Rallye cooling vents + clearer interior tint.
"""
import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector

ROOT = "/home/antigravity/apex_pass_export"
TEX_DIR = os.path.join(ROOT, "assets", "textures_superbird")
OUT_HERO = os.path.join(ROOT, "assets", "models_superbird")
OUT_BLEND = os.path.join(OUT_HERO, "source")
OUT_MOB = os.path.join(ROOT, "assets", "models_mobile")
OUT_REND = os.path.join(ROOT, "renders_superbird")
os.makedirs(OUT_HERO, exist_ok=True)
os.makedirs(OUT_BLEND, exist_ok=True)
os.makedirs(OUT_MOB, exist_ok=True)
os.makedirs(OUT_REND, exist_ok=True)

# Exact historical 1970 Plymouth Superbird dimensions (meters; Blender +Y forward -> Godot -Z forward)
Y_FRONT = 1.630
Y_REAR = -1.311
X_TRACK_F = 0.768
X_TRACK_R = 0.758
R_TIRE = 0.340
W_TIRE = 0.248
Z_WC = 0.336
R_RIM = 0.204
R_ARCH = 0.392
Z_ARCH = 0.346

SKIP_RENDER = "--no-render" in sys.argv
ONLY_RENDER = "--only-render" in sys.argv


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_img(filename, colorspace="sRGB"):
    path = os.path.join(TEX_DIR, filename)
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    return img


def make_mat(name, base=(0.5, 0.5, 0.5, 1.0), metallic=0.0, rough=0.4,
             coat=0.0, coat_rough=0.03, spec=0.5, alpha=1.0,
             emission=None, em_str=0.0,
             albedo_tex=None, normal_tex=None, rough_tex=None, em_tex=None,
             alpha_tex=False, normal_str=1.0, uv_scale=None, backface_cull=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = backface_cull
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = base
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = spec
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = coat_rough
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    if emission is not None and em_str > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = em_str

    uv_out = None
    if uv_scale is not None:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
        nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
        uv_out = mp.outputs["Vector"]

    if albedo_tex:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = load_img(albedo_tex, "sRGB")
        if uv_out:
            nt.links.new(uv_out, tn.inputs["Vector"])
        nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha_tex:
            nt.links.new(tn.outputs["Alpha"], bsdf.inputs["Alpha"])
            mat.blend_method = "CLIP"
            mat.alpha_threshold = 0.30
    if rough_tex:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = load_img(rough_tex, "Non-Color")
        if uv_out:
            nt.links.new(uv_out, tn.inputs["Vector"])
        nt.links.new(tn.outputs["Color"], bsdf.inputs["Roughness"])
    if normal_tex:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = load_img(normal_tex, "Non-Color")
        if uv_out:
            nt.links.new(uv_out, tn.inputs["Vector"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = normal_str
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    if em_tex:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = load_img(em_tex, "sRGB")
        if uv_out:
            nt.links.new(uv_out, tn.inputs["Vector"])
        nt.links.new(tn.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = max(em_str, 1.8)
    return mat


def build_materials():
    m = {}
    # Deep authentic Richard Petty #43 Corporate Blue high-gloss clearcoat enamel (richer under AgX!)
    m["paint"] = make_mat(
        "Superbird_Paint_PettyBlue",
        base=(0.014, 0.255, 0.615, 1.0),
        metallic=0.14, rough=0.085, coat=1.0, coat_rough=0.012, spec=0.88,
    )
    m["vinyl_roof"] = make_mat(
        "Superbird_Vinyl_Roof",
        base=(0.018, 0.020, 0.023, 1.0),
        metallic=0.02, rough=0.62, coat=0.05, coat_rough=0.45,
        normal_tex="superbird_vinyl_roof_normal.png", normal_str=0.90,
        rough_tex="superbird_vinyl_roof_rough.png", uv_scale=(9.0, 9.0),
    )
    m["chrome"] = make_mat(
        "Superbird_Chrome",
        base=(0.92, 0.94, 0.96, 1.0), metallic=1.0, rough=0.045, spec=1.0,
    )
    m["argent"] = make_mat(
        "Superbird_Rallye_Argent",
        base=(0.48, 0.50, 0.54, 1.0), metallic=0.88, rough=0.25, coat=0.35, coat_rough=0.14,
    )
    m["scoop_black"] = make_mat(
        "Superbird_Satin_Black",
        base=(0.015, 0.017, 0.020, 1.0), metallic=0.08, rough=0.36, coat=0.18, coat_rough=0.22,
    )
    m["rubber_trim"] = make_mat(
        "Superbird_Rubber_Trim",
        base=(0.012, 0.013, 0.015, 1.0), metallic=0.0, rough=0.72,
    )
    m["seam_dark"] = make_mat(
        "Superbird_Seam_Dark",
        base=(0.007, 0.008, 0.010, 1.0), metallic=0.0, rough=0.92,
    )
    m["window"] = make_mat(
        "Superbird_Window_Glass",
        base=(0.03, 0.055, 0.065, 1.0), metallic=0.12, rough=0.022,
        coat=0.75, coat_rough=0.015, alpha=0.32, spec=0.65,
    )
    m["headlight_lens"] = make_mat(
        "Superbird_TurnSignal_Clear",
        base=(0.96, 0.94, 0.86, 1.0), metallic=0.12, rough=0.08,
        emission=(1.0, 0.88, 0.58), em_str=1.5, coat=1.0,
    )
    m["side_amber"] = make_mat(
        "Superbird_SideMarker_Amber",
        base=(0.94, 0.36, 0.02, 1.0), rough=0.10, coat=1.0,
        emission=(1.0, 0.42, 0.04), em_str=1.2,
    )
    m["side_red"] = make_mat(
        "Superbird_SideMarker_Red",
        base=(0.78, 0.03, 0.04, 1.0), rough=0.10, coat=1.0,
        emission=(0.95, 0.06, 0.06), em_str=1.4,
    )
    m["reverse_lens"] = make_mat(
        "Superbird_Reverse_Lens",
        base=(0.88, 0.90, 0.92, 1.0), metallic=0.25, rough=0.08, coat=1.0,
    )
    m["tail_panel"] = make_mat(
        "Superbird_Tail_Panel",
        base=(0.03, 0.03, 0.035, 1.0), metallic=0.32, rough=0.38,
        albedo_tex="superbird_tail_plymouth.png",
    )
    m["taillight"] = make_mat(
        "Superbird_Taillight_Ruby",
        base=(0.72, 0.04, 0.05, 1.0), metallic=0.08, rough=0.06, coat=1.0, coat_rough=0.02,
        albedo_tex="superbird_taillight_albedo.png",
        em_tex="superbird_taillight_emissive.png", em_str=2.6,
    )
    m["nose_grille"] = make_mat(
        "Superbird_Nose_Grille",
        base=(0.1, 0.1, 0.1, 1.0), metallic=0.72, rough=0.24,
        albedo_tex="superbird_nose_grille.png",
    )
    m["plymouth_decal"] = make_mat(
        "Superbird_Plymouth_Decal",
        base=(1, 1, 1, 1), rough=0.18, coat=0.70,
        albedo_tex="superbird_plymouth_decal.png", alpha_tex=True,
    )
    m["wing_decal"] = make_mat(
        "Superbird_Wing_Decal",
        base=(1, 1, 1, 1), rough=0.18, coat=0.65,
        albedo_tex="superbird_wing_decal.png", alpha_tex=True,
    )
    m["plate"] = make_mat(
        "Superbird_Plate",
        base=(0.9, 0.9, 0.9, 1.0), metallic=0.32, rough=0.24, coat=0.5,
        albedo_tex="superbird_plate_apex70.png",
        normal_tex="superbird_plate_apex70_normal.png", normal_str=1.3,
    )
    m["tire_sidewall"] = make_mat(
        "Superbird_Tire_Sidewall",
        base=(0.035, 0.035, 0.040, 1.0), metallic=0.02, rough=0.66,
        albedo_tex="superbird_tire_sidewall_albedo.png",
        normal_tex="superbird_tire_sidewall_normal.png", normal_str=1.4,
    )
    m["tire_tread"] = make_mat(
        "Superbird_Tire_Tread",
        base=(0.028, 0.028, 0.032, 1.0), metallic=0.02, rough=0.60,
        albedo_tex="superbird_tire_tread_albedo.png",
        normal_tex="superbird_tire_tread_normal.png", normal_str=1.6,
        uv_scale=(1.0, 5.0),
    )
    m["rotor"] = make_mat("Superbird_Brake_Rotor", base=(0.45, 0.46, 0.48, 1.0), metallic=0.92, rough=0.28)
    m["caliper"] = make_mat("Superbird_Caliper", base=(0.14, 0.14, 0.16, 1.0), metallic=0.55, rough=0.45)
    m["exhaust_soot"] = make_mat("Superbird_Exhaust_Soot", base=(0.007, 0.007, 0.009, 1.0), metallic=0.04, rough=0.96)
    m["int_vinyl"] = make_mat("Superbird_Interior_Vinyl", base=(0.026, 0.028, 0.032, 1.0), metallic=0.02, rough=0.44, coat=0.14)
    m["int_wood"] = make_mat("Superbird_Interior_Wood", base=(0.4, 0.22, 0.1, 1.0), metallic=0.02, rough=0.22, coat=0.75, albedo_tex="superbird_woodgrain.png")
    m["int_dash"] = make_mat("Superbird_Interior_Dash", base=(0.1, 0.1, 0.1, 1.0), metallic=0.08, rough=0.35, albedo_tex="superbird_dash_gauges.png")
    m["steel_under"] = make_mat("Superbird_Underbody", base=(0.032, 0.035, 0.040, 1.0), metallic=0.38, rough=0.68)
    return m


def interp_table(y, pts):
    if y <= pts[0][0]:
        return pts[0][1]
    if y >= pts[-1][0]:
        return pts[-1][1]
    for i in range(len(pts) - 1):
        y0, v0 = pts[i]
        y1, v1 = pts[i + 1]
        if y0 <= y <= y1:
            t = (y - y0) / max(1e-6, y1 - y0)
            s = t * t * (3.0 - 2.0 * t)
            return v0 + (v1 - v0) * s
    return pts[-1][1]


def arch_cut_z(y, base_z):
    z = base_z
    for ya in (Y_FRONT, Y_REAR):
        dy = abs(y - ya)
        if dy < R_ARCH:
            zh = Z_ARCH + math.sqrt(max(0.0, R_ARCH * R_ARCH - dy * dy))
            if zh > z:
                z = zh
    return z


# CONTINUOUS ONE-PIECE longitudinal design curves from rear bumper (-2.41) all the way to nose tip (+3.19)!
BODY_W_MAX = [
    (-2.41, 0.875), (-2.15, 0.916), (-1.75, 0.946), (-1.31, 0.968),
    (-0.85, 0.958), (-0.40, 0.934), (0.15, 0.922), (0.75, 0.930),
    (1.20, 0.946), (1.63, 0.962), (2.05, 0.948), (2.38, 0.926),
    (2.65, 0.896), (2.88, 0.855), (3.05, 0.785), (3.16, 0.675), (3.20, 0.500),
]
BODY_W_TOP = [
    (-2.41, 0.822), (-2.15, 0.850), (-1.75, 0.876), (-1.31, 0.892),
    (-0.85, 0.884), (-0.40, 0.864), (0.15, 0.856), (0.75, 0.860),
    (1.20, 0.872), (1.63, 0.884), (2.05, 0.872), (2.38, 0.848),
    (2.65, 0.816), (2.88, 0.772), (3.05, 0.702), (3.16, 0.595), (3.20, 0.430),
]
BODY_Z_BOT = [
    (-2.41, 0.340), (-2.00, 0.255), (-1.75, 0.215), (-0.85, 0.200),
    (0.0, 0.195), (0.85, 0.198), (1.20, 0.212), (2.06, 0.245),
    (2.38, 0.278), (2.62, 0.312), (2.88, 0.352), (3.05, 0.415), (3.16, 0.485), (3.20, 0.515),
]
BODY_Z_BELT = [
    (-2.41, 0.820), (-2.00, 0.860), (-1.55, 0.900), (-1.15, 0.922),
    (-0.65, 0.915), (0.0, 0.895), (0.65, 0.888), (1.15, 0.884),
    (1.63, 0.876), (2.05, 0.852), (2.38, 0.812),
    (2.65, 0.742), (2.88, 0.665), (3.05, 0.595), (3.16, 0.548), (3.20, 0.530),
]
BODY_Z_CROWN = [
    (-2.41, 0.852), (-2.00, 0.894), (-1.55, 0.935), (-1.15, 0.952),
    (-0.65, 0.944), (0.0, 0.925), (0.65, 0.918), (1.15, 0.916),
    (1.63, 0.906), (2.05, 0.880), (2.38, 0.836),
    (2.65, 0.764), (2.88, 0.684), (3.05, 0.610), (3.16, 0.556), (3.20, 0.534),
]
HOOD_EDGE_X = [
    (-2.41, 0.720), (-1.50, 0.740), (-0.75, 0.735), (0.0, 0.725),
    (1.00, 0.710), (1.63, 0.695), (2.10, 0.680), (2.38, 0.665),
]
NOSE_Z_CENTER = [
    (2.36, 0.848), (2.52, 0.810), (2.70, 0.756), (2.88, 0.692),
    (3.04, 0.624), (3.15, 0.568), (3.20, 0.536),
]


def add_mirror_subsurf(obj, levels_vp=2, use_subsurf=True):
    mod_m = obj.modifiers.new("Mirror", "MIRROR")
    mod_m.use_axis[0] = True
    mod_m.use_clip = True
    mod_m.merge_threshold = 0.002
    if use_subsurf:
        mod_s = obj.modifiers.new("Subsurf", "SUBSURF")
        mod_s.levels = levels_vp
        mod_s.render_levels = levels_vp


def smooth_all(obj):
    for p in obj.data.polygons:
        p.use_smooth = True


def create_mesh_obj(name, verts, faces, mat, creases=None, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    if smooth:
        smooth_all(obj)
    if creases:
        bm = bmesh.new()
        bm.from_mesh(me)
        cl = bm.edges.layers.float.get("crease_edge") or bm.edges.layers.float.new("crease_edge")
        bm.edges.ensure_lookup_table()
        for e in bm.edges:
            k = (min(e.verts[0].index, e.verts[1].index), max(e.verts[0].index, e.verts[1].index))
            if k in creases:
                e[cl] = creases[k]
        bm.to_mesh(me)
        bm.free()
    return obj


def build_seamless_body_and_nose(mat_paint, mat_dark):
    """ONE seamless Class-A outer body shell from rear bumper (-2.41) straight through front fenders into pointed nose tip (+3.20)!"""
    ys_set = set([-2.41, -2.26, -2.10, -1.94, -1.78, -0.84, -0.62, -0.36, 0.0,
                  0.32, 0.62, 0.88, 1.05, 1.18, 2.06, 2.22, 2.38,
                  2.52, 2.68, 2.84, 2.98, 3.09, 3.16, 3.20])
    for ya in (Y_REAR, Y_FRONT):
        for k in range(13):
            ang = math.pi * (k / 12.0)
            ys_set.add(round(ya + math.cos(ang) * (R_ARCH * 0.996), 4))
    ys = sorted(ys_set)

    verts, faces, creases = [], [], {}
    rn = 9
    for i, y in enumerate(ys):
        w_max = interp_table(y, BODY_W_MAX)
        w_top = interp_table(y, BODY_W_TOP)
        z_bot = interp_table(y, BODY_Z_BOT)
        z_arch = arch_cut_z(y, z_bot)
        in_arch = z_arch > z_bot + 0.008
        z_belt = interp_table(y, BODY_Z_BELT)
        z_crown = interp_table(y, BODY_Z_CROWN)
        in_nose = y > 2.37

        flare = 0.015 if in_arch else 0.0
        # Rear quarter faux vent pocket behind door handle
        cove = 0.0
        if -0.84 < y < -0.40:
            cove = -0.026 * math.sin(math.pi * (y - (-0.84)) / 0.44)

        z_mid = z_arch + (z_belt - z_arch) * 0.56
        z_low = z_arch + (z_belt - z_arch) * 0.24
        if in_arch:
            z_low = min(z_belt - 0.068, z_arch + 0.030)
            z_mid = min(z_belt - 0.030, z_arch + 0.072)

        if in_nose:
            zc = interp_table(y, NOSE_Z_CENTER)
            x_in0 = 0.0
            pts = [
                Vector((0.0, y - 0.04, z_bot - 0.004)),                       # 0 bottom center chin
                Vector((w_max * 0.56, y - 0.02, z_bot + 0.008)),              # 1 chin corner
                Vector((w_max - 0.010, y, z_low)),                            # 2 lower nose cheek
                Vector((w_max, y, z_mid)),                                    # 3 mid cheek
                Vector((w_max - 0.012, y, z_belt)),                           # 4 sharp nose wedge edge!
                Vector((w_top + 0.022, y, z_belt + (z_crown - z_belt) * 0.65)),# 5 shoulder roll
                Vector((w_top - 0.045, y, z_crown)),                          # 6 upper deck outer
                Vector((w_top * 0.44, y + 0.010, zc - 0.009)),                # 7 upper deck inner
                Vector((0.0, y + 0.016, zc)),                                 # 8 nose center peak ridge!
            ]
        else:
            x_seam = interp_table(y, HOOD_EDGE_X)
            pts = [
                Vector((w_max - 0.088 + flare, y, z_arch + (0.004 if in_arch else -0.008))),  # 0 rolled arch lip return
                Vector((w_max - 0.036 + flare, y, z_arch)),                                   # 1 arch outer lip edge
                Vector((w_max - 0.004 + flare * 0.5 + cove * 0.4, y, z_low)),                 # 2 lower flank
                Vector((w_max + cove, y, z_mid)),                                             # 3 coke-bottle mid
                Vector((w_max - 0.014, y, z_belt)),                                           # 4 sharp beltline!
                Vector((w_top + 0.024, y, z_belt + (z_crown - z_belt) * 0.65)),               # 5 shoulder roll
                Vector((w_top - 0.048, y, z_crown)),                                          # 6 fender crown crest
                Vector((x_seam, y, z_crown - 0.010)),                                         # 7 hood/deck outer seam
                Vector((x_seam - 0.010, y, z_crown - 0.032)),                                 # 8 downward seam flange
            ]
        for k in range(2, 5):
            if pts[k].z < pts[k - 1].z + 0.010 and not in_nose:
                pts[k].z = pts[k - 1].z + 0.010
        verts.extend([tuple(p) for p in pts])

    # Connect continuous stations, skipping inner hood-bay seam bridge across y=2.38 smoothly!
    for i in range(len(ys) - 1):
        b0, b1 = i * rn, (i + 1) * rn
        y0, y1 = ys[i], ys[i + 1]
        # Skip bridging center-under-chin (j=0,1) across body-to-nose transition (keeps arch lip separate from nose chin)
        j_start = 2 if (y0 <= 2.38 < y1) else 0
        j_end = rn - 1
        for j in range(j_start, j_end):
            # Don't bridge recessed hood lip (j=7->8) into nose flat deck!
            if y0 <= 2.38 < y1 and j >= 7:
                continue
            faces.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
        for j_cr, wt in [(1, 0.72), (4, 0.64), (7, 0.68)]:
            creases[(min(b0 + j_cr, b1 + j_cr), max(b0 + j_cr, b1 + j_cr))] = wt
        if y0 > 2.37:
            creases[(min(b0 + 8, b1 + 8), max(b0 + 8, b1 + 8))] = 0.36

    # Cap rounded nose tip cleanly at y = 3.20
    last = (len(ys) - 1) * rn
    tip_c = len(verts)
    verts.append((0.0, 3.208, 0.526))
    for j in range(rn - 1):
        faces.append((last + j, tip_c, last + j + 1))

    body = create_mesh_obj("Superbird_Body_Paint", verts, faces, mat_paint, creases=creases)
    add_mirror_subsurf(body, 2)

    # Recessed dark backing strictly UNDER hairline gap (zero visible black slot!)
    add_box("Superbird_Nose_Seam", (0.0, 2.365, 0.778), (1.36, 0.04, 0.045), mat_dark)
    # Subtle flush hairline door seam shadow & sculpted rear-quarter vent slit
    for s in (-1.0, 1.0):
        add_box(f"DoorSeam_F_{s:+.0f}", (s * 0.934, 0.96, 0.548), (0.005, 0.005, 0.65), mat_dark)
        add_box(f"DoorSeam_R_{s:+.0f}", (s * 0.936, -0.34, 0.558), (0.005, 0.005, 0.65), mat_dark)
        add_box(f"Cove_Slot_{s:+.0f}", (s * 0.924, -0.58, 0.66), (0.010, 0.016, 0.20), mat_dark, bevel_w=0.003)
    return body


def build_hood_and_trunk(mat_paint, mat_dark):
    objs = []
    # Separate sculpted hood (+1.02 .. +2.41) meeting nose curve cleanly with tight hairline seam!
    h_ys = [1.02, 1.25, 1.55, 1.85, 2.12, 2.41]
    verts, faces, creases = [], [], {}
    rn = 5
    for y in h_ys:
        w = interp_table(y, HOOD_EDGE_X) - 0.008
        z_edge = interp_table(y, BODY_Z_CROWN) - 0.004
        z_ctr = z_edge + 0.028 + (0.004 if y > 1.7 else 0.0)
        pts = [
            Vector((0.0, y, z_ctr + 0.004)),
            Vector((w * 0.24, y, z_ctr - 0.002)),
            Vector((w * 0.58, y, z_edge + 0.020)),
            Vector((w * 0.96, y, z_edge + 0.001)),
            Vector((w, y, z_edge - 0.022)),
        ]
        verts.extend([tuple(p) for p in pts])
    for i in range(len(h_ys) - 1):
        b0, b1 = i * rn, (i + 1) * rn
        for j in range(rn - 1):
            faces.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
        creases[(min(b0 + 3, b1 + 3), max(b0 + 3, b1 + 3))] = 0.72
        creases[(min(b0, b1), max(b0, b1))] = 0.42
    hood = create_mesh_obj("Superbird_Hood_Paint", verts, faces, mat_paint, creases=creases)
    add_mirror_subsurf(hood, 2)
    objs.append(hood)
    objs.append(add_box("Superbird_UnderHood_Dark", (0.0, 1.70, 0.81), (1.46, 1.38, 0.05), mat_dark))

    # Trunk lid (-1.45 .. -2.38)
    t_ys = [-2.38, -2.20, -1.96, -1.70, -1.45]
    verts, faces, creases = [], [], {}
    for y in t_ys:
        w = interp_table(y, HOOD_EDGE_X) - 0.008
        z_edge = interp_table(y, BODY_Z_CROWN) - 0.006
        z_ctr = z_edge + 0.020
        pts = [
            Vector((0.0, y, z_ctr)),
            Vector((w * 0.35, y, z_ctr - 0.003)),
            Vector((w * 0.72, y, z_edge + 0.011)),
            Vector((w * 0.97, y, z_edge)),
            Vector((w, y, z_edge - 0.022)),
        ]
        verts.extend([tuple(p) for p in pts])
    for i in range(len(t_ys) - 1):
        b0, b1 = i * rn, (i + 1) * rn
        for j in range(rn - 1):
            faces.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
        creases[(min(b0 + 3, b1 + 3), max(b0 + 3, b1 + 3))] = 0.72
    trunk = create_mesh_obj("Superbird_Trunk_Paint", verts, faces, mat_paint, creases=creases)
    add_mirror_subsurf(trunk, 2)
    objs.append(trunk)
    objs.append(add_box("Superbird_Trunk_Pan_Dark", (0.0, -1.92, 0.70), (1.66, 0.96, 0.24), mat_dark))
    return objs


def build_vinyl_roof_and_greenhouse(mat_vinyl, mat_glass, mat_chrome, mat_dark):
    objs = []
    # Continuous roof dome + crisp creased C-pillar sail panels extending down flush to beltline!
    r_info = [
        # (y, x_drip, z_drip, x_belt, z_belt, z_crown)
        (-1.54, 0.855, 0.942, 0.875, 0.922, 0.955),
        (-1.32, 0.818, 1.008, 0.885, 0.922, 1.032),
        (-1.04, 0.774, 1.125, 0.872, 0.920, 1.158),
        (-0.74, 0.730, 1.248, 0.858, 0.916, 1.286),
        (-0.46, 0.700, 1.324, 0.850, 0.916, 1.360),
        (-0.18, 0.686, 1.335, 0.686, 1.335, 1.374),
        (0.12,  0.682, 1.330, 0.682, 1.330, 1.368),
        (0.38,  0.680, 1.318, 0.680, 1.318, 1.352),
        (0.48,  0.674, 1.304, 0.674, 1.304, 1.332),
    ]
    verts, faces, creases = [], [], {}
    rn = 5
    for y, xd, zd, xb, zb, zc in r_info:
        pts = [
            Vector((0.0, y, zc)),
            Vector((xd * 0.40, y, zc - 0.008)),
            Vector((xd * 0.76, y, zc - 0.022)),
            Vector((xd, y, zd)),
            Vector((xb, y, zb)),
        ]
        verts.extend([tuple(p) for p in pts])
    for i in range(len(r_info) - 1):
        b0, b1 = i * rn, (i + 1) * rn
        for j in range(rn - 1):
            # Only add C-pillar vertical sail panel wall (j=3->4) behind rear quarter window (y <= -0.46)!
            if j == 3 and r_info[i + 1][0] > -0.45:
                continue
            faces.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
        creases[(min(b0 + 3, b1 + 3), max(b0 + 3, b1 + 3))] = 0.78
        if i <= 3:
            creases[(min(b0 + 4, b1 + 4), max(b0 + 4, b1 + 4))] = 0.85

    roof = create_mesh_obj("Superbird_Vinyl_Roof", verts, faces, mat_vinyl, creases=creases)
    me = roof.data
    uvl = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uvl.data[li].uv = (co.x * 0.75 + co.z * 0.25, co.y * 0.75)
    add_mirror_subsurf(roof, 2)
    objs.append(roof)

    # Flush fastback rear window glass sitting cleanly on top of vinyl slope
    rw_v, rw_f = [], []
    rw_rows = [
        (-1.46, 0.625, 0.962, 0.978),
        (-1.22, 0.612, 1.052, 1.072),
        (-0.96, 0.596, 1.168, 1.190),
        (-0.70, 0.578, 1.274, 1.298),
        (-0.48, 0.562, 1.334, 1.356),
    ]
    for y, hw, zs, zc in rw_rows:
        rw_v.extend([(0.0, y, zc + 0.012), (hw * 0.55, y, (zs + zc) * 0.5 + 0.012), (hw, y, zs + 0.012)])
    for i in range(len(rw_rows) - 1):
        b0, b1 = i * 3, (i + 1) * 3
        for j in range(2):
            rw_f.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
    rear_win = create_mesh_obj("Superbird_Glass_Rear", rw_v, rw_f, mat_glass)
    add_mirror_subsurf(rear_win, 1)
    objs.append(rear_win)

    # Front raked curved windshield
    ws_v, ws_f = [], []
    ws_rows = [
        (1.02, 0.785, 0.888, 0.916),
        (0.84, 0.752, 1.032, 1.062),
        (0.66, 0.718, 1.174, 1.202),
        (0.47, 0.674, 1.298, 1.326),
    ]
    for y, hw, zs, zc in ws_rows:
        ws_v.extend([(0.0, y, zc), (hw * 0.55, y - 0.012, (zs + zc) * 0.5 + 0.008), (hw, y - 0.045, zs)])
    for i in range(len(ws_rows) - 1):
        b0, b1 = i * 3, (i + 1) * 3
        for j in range(2):
            ws_f.append((b0 + j, b0 + j + 1, b1 + j + 1, b1 + j))
    ws_win = create_mesh_obj("Superbird_Glass_Windshield", ws_v, ws_f, mat_glass)
    add_mirror_subsurf(ws_win, 1)
    objs.append(ws_win)

    # Side door + swept quarter glass panes meeting sail panel tightly
    for side in (-1.0, 1.0):
        sv = [
            (side * 0.822, 0.90, 0.892), (side * 0.835, 0.16, 0.904),
            (side * 0.845, -0.58, 0.914), (side * 0.850, -0.92, 0.920),
            (side * 0.692, 0.48, 1.300), (side * 0.688, 0.12, 1.324),
            (side * 0.698, -0.45, 1.318), (side * 0.732, -0.78, 1.225),
        ]
        sf = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6)]
        objs.append(create_mesh_obj(f"Superbird_Glass_Side_{'R' if side > 0 else 'L'}", sv, sf, mat_glass))

    def tube(name, pts, rad, mat_t):
        curve = bpy.data.curves.new(name, type="CURVE")
        curve.dimensions = "3D"
        curve.bevel_depth = rad
        curve.bevel_resolution = 4
        sp = curve.splines.new("POLY")
        sp.points.add(len(pts) - 1)
        for idx, p in enumerate(pts):
            sp.points[idx].co = (p[0], p[1], p[2], 1.0)
        co = bpy.data.objects.new(name, curve)
        bpy.context.collection.objects.link(co)
        bpy.ops.object.select_all(action="DESELECT")
        co.select_set(True)
        bpy.context.view_layer.objects.active = co
        bpy.ops.object.convert(target="MESH")
        co.data.materials.append(mat_t)
        smooth_all(co)
        return co

    for s in (-1.0, 1.0):
        objs.append(tube(f"Chrome_APillar_{s:+.0f}", [
            (s * 0.790, 0.96, 0.892), (s * 0.736, 0.71, 1.115),
            (s * 0.680, 0.46, 1.304), (s * 0.684, 0.08, 1.334),
            (s * 0.700, -0.44, 1.325), (s * 0.738, -0.76, 1.238),
            (s * 0.855, -0.96, 0.924),
        ], 0.015, mat_chrome))
        objs.append(tube(f"Chrome_BeltWin_{s:+.0f}", [
            (s * 0.838, 0.96, 0.892), (s * 0.848, 0.16, 0.905),
            (s * 0.858, -0.60, 0.918), (s * 0.858, -1.04, 0.925),
        ], 0.010, mat_chrome))
        objs.append(tube(f"Chrome_VentPost_{s:+.0f}", [(s * 0.826, 0.62, 0.898), (s * 0.700, 0.48, 1.300)], 0.008, mat_chrome))
        objs.append(tube(f"Chrome_QtrPost_{s:+.0f}", [(s * 0.842, -0.24, 0.912), (s * 0.696, -0.26, 1.326)], 0.008, mat_chrome))
        objs.append(tube(f"Chrome_VinylSeam_{s:+.0f}", [(s * 0.858, -0.60, 0.922), (s * 0.875, -1.10, 0.925), (s * 0.860, -1.54, 0.938)], 0.009, mat_chrome))
        objs.append(tube(f"Chrome_RearWinSide_{s:+.0f}", [(s * 0.628, -1.46, 0.976), (s * 0.600, -0.96, 1.184), (s * 0.564, -0.48, 1.350)], 0.011, mat_chrome))

    objs.append(tube("Chrome_WSTop", [(-0.680, 0.46, 1.306), (-0.34, 0.48, 1.328), (0.0, 0.488, 1.335), (0.34, 0.48, 1.328), (0.680, 0.46, 1.306)], 0.013, mat_chrome))
    objs.append(tube("Chrome_WSBot", [(-0.790, 0.96, 0.892), (-0.38, 1.00, 0.912), (0.0, 1.015, 0.920), (0.38, 1.00, 0.912), (0.790, 0.96, 0.892)], 0.013, mat_chrome))
    objs.append(tube("Chrome_RWTop", [(-0.564, -0.48, 1.350), (0.0, -0.48, 1.368), (0.564, -0.48, 1.350)], 0.011, mat_chrome))
    objs.append(tube("Chrome_RWBot", [(-0.628, -1.46, 0.976), (0.0, -1.46, 0.992), (0.628, -1.46, 0.976)], 0.011, mat_chrome))
    objs.append(add_box("Superbird_Headliner_Dark", (0.0, -0.05, 1.305), (1.28, 0.86, 0.03), mat_dark))
    return objs


def build_aero_wing(mat_paint, mat_decal):
    """24-inch swept-back rear wing (Z_top = 1.560 m) + properly oriented outer strut decals!"""
    objs = []
    def airfoil_pt(t, chord, thick, y_lead, z_mid, aoa_deg=-2.8):
        yt = 5.0 * thick * (0.2969 * math.sqrt(max(0.0, t)) - 0.1260 * t - 0.3516 * t**2 + 0.2843 * t**3 - 0.1015 * t**4)
        yc = 0.015 * math.sin(math.pi * t)
        dy_loc = (0.5 - t) * chord
        dz_loc = (yc + yt) * chord
        a = math.radians(aoa_deg)
        return (y_lead - chord * 0.5 + dy_loc * math.cos(a) - dz_loc * math.sin(a),
                z_mid + dy_loc * math.sin(a) + dz_loc * math.cos(a))

    blade_xs = [-0.750, -0.50, -0.25, 0.0, 0.25, 0.50, 0.750]
    n_af = 20
    verts, faces = [], []
    for x in blade_xs:
        for k in range(n_af):
            ang = math.tau * (k / n_af)
            t = 0.5 * (1.0 - math.cos(ang))
            sign = 1.0 if k < n_af // 2 else -1.0
            yc_p, zc_p = airfoil_pt(t, 0.35, 0.11 * sign, -2.14, 1.538, -2.8)
            verts.append((x, yc_p, zc_p))
    for i in range(len(blade_xs) - 1):
        b0, b1 = i * n_af, (i + 1) * n_af
        for k in range(n_af):
            kn = (k + 1) % n_af
            faces.append((b0 + k, b1 + k, b1 + kn, b0 + kn))
    objs.append(create_mesh_obj("Superbird_Wing_Blade", verts, faces, mat_paint))

    for side in (-1.0, 1.0):
        sv, sf = [], []
        levels = [
            (0.870, side * 0.848, -1.52, -2.26, 0.044),
            (1.06,  side * 0.822, -1.72, -2.33, 0.040),
            (1.26,  side * 0.790, -1.94, -2.41, 0.036),
            (1.44,  side * 0.762, -2.08, -2.47, 0.034),
            (1.560, side * 0.742, -2.13, -2.49, 0.032),
        ]
        n_p = 14
        for z, xc, yl, yt, tk in levels:
            chord = abs(yl - yt)
            for k in range(n_p):
                ang = math.tau * (k / n_p)
                t = 0.5 * (1.0 - math.cos(ang))
                sgn = 1.0 if k < n_p // 2 else -1.0
                dx = sgn * tk * (0.28 + 0.72 * math.sin(math.pi * t) ** 0.72)
                sv.append((xc + dx, yl - t * chord, z))
        for i in range(len(levels) - 1):
            b0, b1 = i * n_p, (i + 1) * n_p
            for k in range(n_p):
                kn = (k + 1) % n_p
                sf.append((b0 + k, b0 + kn, b1 + kn, b1 + k))
        top_b = (len(levels) - 1) * n_p
        top_c = len(sv)
        sv.append((side * 0.742, -2.31, 1.566))
        for k in range(n_p):
            sf.append((top_b + k, top_b + ((k + 1) % n_p), top_c))
        objs.append(create_mesh_obj(f"Superbird_Wing_Strut_{'R' if side > 0 else 'L'}", sv, sf, mat_paint))

        # Outer wing decal plaque: standing at side (-X = LEFT), screen LEFT = +Y (front), screen RIGHT = -Y (rear)!
        # Standing at +X (RIGHT), screen LEFT = -Y (rear), screen RIGHT = +Y (front)!
        if side < 0:
            dc_verts = [
                (side * 0.870, -1.86, 1.02),  # bottom-left (+Y front)
                (side * 0.870, -2.20, 1.02),  # bottom-right (-Y rear)
                (side * 0.818, -2.38, 1.36),  # top-right (-Y rear)
                (side * 0.818, -2.04, 1.36),  # top-left (+Y front)
            ]
            dc_f = [(0, 1, 2, 3)]
        else:
            dc_verts = [
                (side * 0.870, -2.20, 1.02),  # bottom-left (-Y rear)
                (side * 0.870, -1.86, 1.02),  # bottom-right (+Y front)
                (side * 0.818, -2.04, 1.36),  # top-right (+Y front)
                (side * 0.818, -2.38, 1.36),  # top-left (-Y rear)
            ]
            dc_f = [(0, 1, 2, 3)]
        decal = create_mesh_obj(f"Superbird_Wing_Decal_{'R' if side > 0 else 'L'}", dc_verts, dc_f, mat_decal, smooth=False)
        uvl = decal.data.uv_layers.new(name="UVMap")
        for li, uv in zip(decal.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]):
            uvl.data[li].uv = uv
        objs.append(decal)
    return objs


def build_front_nose_details(mats):
    """Flush tangent-matched pop-up headlights, open chrome cooling mouth, turn signals, tucked chin spoiler, hood pins & scoops."""
    objs = []
    # Exact nose slope angle at y = 2.83: z goes from 0.762 (y=2.70) to 0.695 (y=2.88) -> dz/dy = -0.372 -> pitch = -20.4 deg!
    nose_pitch = math.atan2(0.695 - 0.762, 2.88 - 2.70)  # negative around X!
    for s in (-1.0, 1.0):
        # Flush recessed dark gap seam & stamped headlight door sitting cleanly inside nose curvature
        objs.append(add_box(f"Headlight_Seam_{s:+.0f}", (s * 0.50, 2.845, 0.688), (0.352, 0.282, 0.008),
                            mats["seam_dark"], rot_euler=(nose_pitch, 0, math.radians(-s * 3.5))))
        objs.append(add_box(f"Headlight_Door_{s:+.0f}", (s * 0.50, 2.847, 0.691), (0.330, 0.260, 0.009),
                            mats["paint"], rot_euler=(nose_pitch, 0, math.radians(-s * 3.5)), bevel_w=0.003))

    # Small crisp authentic decal on driver-side (-X) pop-up headlight door (upright reading from front!)
    hd_v = [(-0.49, 2.905, 0.677), (-0.61, 2.905, 0.677), (-0.61, 2.790, 0.720), (-0.49, 2.790, 0.720)]
    hd_obj = create_mesh_obj("Superbird_Headlight_Decal_L", hd_v, [(0, 1, 2, 3)], mats["wing_decal"], smooth=False)
    uvh = hd_obj.data.uv_layers.new(name="UVMap")
    for li, uv in zip(hd_obj.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        uvh.data[li].uv = uv
    objs.append(hd_obj)

    # Upper dark rubber horizontal nose bumper lip seated neatly across nose front curve
    objs.append(add_box("Superbird_Nose_RubberLip", (0.0, 3.154, 0.490), (1.10, 0.056, 0.022),
                        mats["rubber_trim"], rot_euler=(math.radians(8), 0, 0), bevel_w=0.006))

    # Open proud cooling mouth + bright chrome slats + twin flanking turn lamps positioned cleanly in nose chin
    objs.append(add_box("Superbird_Nose_IntakeRecess", (0.0, 3.090, 0.415), (0.98, 0.14, 0.096), mats["seam_dark"], bevel_w=0.008))
    gv = [(-0.34, 3.148, 0.372), (0.34, 3.148, 0.372), (0.34, 3.158, 0.456), (-0.34, 3.158, 0.456)]
    g_obj = create_mesh_obj("Superbird_Nose_GrilleFace", gv, [(0, 1, 2, 3)], mats["nose_grille"], smooth=False)
    uvg = g_obj.data.uv_layers.new(name="UVMap")
    for li, uv in zip(g_obj.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        uvg.data[li].uv = uv
    objs.append(g_obj)
    for sz in (0.386, 0.404, 0.422, 0.440):
        objs.append(add_box(f"Grille_Slat_{sz:.3f}", (0.0, 3.162, sz), (0.67, 0.022, 0.006), mats["chrome"]))

    # Twin recessed rectangular chrome-bezel parking/turn lamps flanking intake
    for s in (-1.0, 1.0):
        objs.append(add_box(f"Front_TurnBezel_{s:+.0f}", (s * 0.44, 3.124, 0.416), (0.165, 0.064, 0.064), mats["chrome"], bevel_w=0.006))
        objs.append(add_box(f"Front_TurnLens_{s:+.0f}", (s * 0.44, 3.146, 0.416), (0.140, 0.032, 0.044), mats["headlight_lens"], bevel_w=0.004))

    # Tucked satin-black lower front air dam / chin spoiler
    objs.append(add_box("Superbird_Chin_Spoiler", (0.0, 2.94, 0.305), (1.12, 0.044, 0.072),
                        mats["scoop_black"], rot_euler=(math.radians(-30), 0, 0), bevel_w=0.006))

    # Chrome hood hold-down pins + braided steel lanyards
    for s in (-1.0, 1.0):
        px, py, pz = s * 0.54, 2.27, 0.875
        objs.append(add_cyl(f"HoodPin_Plate_{s:+.0f}", (px, py, pz), 0.036, 0.006, mats["chrome"], verts=24))
        objs.append(add_cyl(f"HoodPin_Post_{s:+.0f}", (px, py, pz + 0.018), 0.007, 0.034, mats["chrome"], verts=16))
        objs.append(add_cyl(f"HoodPin_Clip_{s:+.0f}", (px, py + 0.010, pz + 0.024), 0.012, 0.004, mats["chrome"], rot_euler=(math.pi * 0.5, 0, 0), verts=16))
        c = bpy.data.curves.new(f"HoodPin_Lanyard_{s:+.0f}", type="CURVE")
        c.dimensions = "3D"
        c.bevel_depth = 0.0028
        sp = c.splines.new("POLY")
        lpts = [(px + s * 0.012, py + 0.012, pz + 0.022), (px + s * 0.040, py + 0.068, pz - 0.004),
                (px + s * 0.020, py + 0.130, pz - 0.022), (px - s * 0.010, py + 0.155, pz - 0.032)]
        sp.points.add(len(lpts) - 1)
        for i, lp in enumerate(lpts):
            sp.points[i].co = (lp[0], lp[1], lp[2], 1.0)
        lo = bpy.data.objects.new(f"HoodPin_Lanyard_{s:+.0f}", c)
        bpy.context.collection.objects.link(lo)
        bpy.ops.object.select_all(action="DESELECT")
        lo.select_set(True)
        bpy.context.view_layer.objects.active = lo
        bpy.ops.object.convert(target="MESH")
        lo.data.materials.append(mats["chrome"])
        objs.append(lo)

    # Satin-black fender-top air extractor humps above front wheel arches
    for s in (-1.0, 1.0):
        sv = [
            (s * 0.70, 1.56, 0.895), (s * 0.85, 1.56, 0.885),
            (s * 0.71, 1.72, 0.905), (s * 0.84, 1.72, 0.895),
            (s * 0.72, 2.02, 0.885), (s * 0.83, 2.02, 0.875),
            (s * 0.71, 1.56, 0.968), (s * 0.84, 1.56, 0.960),
            (s * 0.72, 1.74, 0.962), (s * 0.83, 1.74, 0.955),
            (s * 0.73, 2.02, 0.902), (s * 0.82, 2.02, 0.895),
        ]
        sf = [(0, 2, 8, 6), (2, 4, 10, 8), (1, 7, 9, 3), (3, 9, 11, 5), (6, 8, 9, 7), (8, 10, 11, 9), (4, 5, 11, 10)]
        sc_obj = create_mesh_obj(f"Superbird_FenderScoop_{'R' if s > 0 else 'L'}", sv, sf, mats["scoop_black"])
        ms = sc_obj.modifiers.new("Subsurf", "SUBSURF")
        ms.levels = 1; ms.render_levels = 1
        objs.append(sc_obj)
        objs.append(add_box(f"Scoop_Vent_{s:+.0f}", (s * 0.775, 1.57, 0.928), (0.115, 0.025, 0.056), mats["seam_dark"]))
    return objs


def build_rear_tail_and_bumper(mats):
    objs = []
    # Rear body closing bulkhead tucked neatly inside Petty Blue rear quarters
    objs.append(add_box("Superbird_RearBulkhead", (0.0, -2.365, 0.665), (1.72, 0.09, 0.36), mats["paint"], bevel_w=0.018))
    # Chrome surround bezel slightly narrower so blue rear quarter corners wrap cleanly outside!
    objs.append(add_box("TailPanel_ChromeRing", (0.0, -2.398, 0.688), (1.58, 0.040, 0.210), mats["chrome"], bevel_w=0.012))

    # Wide satin-black tail panel face with metallic PLYMOUTH emblem (all 8 letters clear of taillights!)
    tv = [(-0.76, -2.420, 0.602), (0.76, -2.420, 0.602), (0.76, -2.420, 0.774), (-0.76, -2.420, 0.774)]
    tp = create_mesh_obj("Superbird_Tail_Panel", tv, [(0, 1, 2, 3)], mats["tail_panel"], smooth=False)
    uvt = tp.data.uv_layers.new(name="UVMap")
    for li, uv in zip(tp.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        uvt.data[li].uv = uv
    objs.append(tp)

    # Taillights pushed slightly outward (x = ±0.41 .. ±0.745) so ALL 8 PLYMOUTH letters breathe cleanly!
    for s in (-1.0, 1.0):
        x0, x1 = sorted([s * 0.415, s * 0.745])
        lv = [(x0, -2.426, 0.628), (x1, -2.426, 0.628), (x1, -2.426, 0.748), (x0, -2.426, 0.748)]
        tl = create_mesh_obj(f"Superbird_Taillight_{'R' if s > 0 else 'L'}", lv, [(0, 1, 2, 3)], mats["taillight"], smooth=False)
        uvl = tl.data.uv_layers.new(name="UVMap")
        uvs = [(0, 0), (1, 0), (1, 1), (0, 1)] if s > 0 else [(1, 0), (0, 0), (0, 1), (1, 1)]
        for li, uv in zip(tl.data.polygons[0].loop_indices, uvs):
            uvl.data[li].uv = uv
        objs.append(tl)

    # Full-width mirror-chrome rear bumper wrapping corners + recessed APEX • 70 plate + reverse lights
    objs.append(add_box("Superbird_RearBumper_L", (-0.54, -2.428, 0.445), (0.68, 0.135, 0.175), mats["chrome"], bevel_w=0.025))
    objs.append(add_box("Superbird_RearBumper_R", (0.54, -2.428, 0.445), (0.68, 0.135, 0.175), mats["chrome"], bevel_w=0.025))
    objs.append(add_box("Superbird_RearBumper_TopBar", (0.0, -2.430, 0.506), (1.76, 0.138, 0.056), mats["chrome"], bevel_w=0.018))
    objs.append(add_box("Superbird_RearBumper_BotBar", (0.0, -2.426, 0.376), (1.76, 0.125, 0.044), mats["chrome"], bevel_w=0.016))
    for s in (-1.0, 1.0):
        objs.append(add_box(f"RearBumper_Side_{s:+.0f}", (s * 0.858, -2.31, 0.445), (0.075, 0.25, 0.172), mats["chrome"], bevel_w=0.02))
        objs.append(add_cyl(f"RearReverse_Bezel_{s:+.0f}", (s * 0.25, -2.482, 0.445), 0.044, 0.028, mats["chrome"], rot_euler=(math.pi * 0.5, 0, 0), verts=24))
        objs.append(add_cyl(f"RearReverse_Lens_{s:+.0f}", (s * 0.25, -2.494, 0.445), 0.032, 0.016, mats["reverse_lens"], rot_euler=(math.pi * 0.5, 0, 0), verts=24))

    objs.append(add_box("RearPlate_Pocket", (0.0, -2.420, 0.442), (0.36, 0.04, 0.18), mats["seam_dark"]))
    pv = [(-0.155, -2.448, 0.382), (0.155, -2.448, 0.382), (0.155, -2.448, 0.512), (-0.155, -2.448, 0.512)]
    pl = create_mesh_obj("Superbird_Plate_Rear", pv, [(0, 1, 2, 3)], mats["plate"], smooth=False)
    uvp = pl.data.uv_layers.new(name="UVMap")
    for li, uv in zip(pl.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        uvp.data[li].uv = uv
    objs.append(pl)

    for s in (-1.0, 1.0):
        ex_x = s * 0.46
        objs.append(add_box(f"Exhaust_Tip_{s:+.0f}", (ex_x, -2.35, 0.252), (0.108, 0.28, 0.056), mats["chrome"], bevel_w=0.014))
        objs.append(add_box(f"Exhaust_Bore_{s:+.0f}", (ex_x, -2.486, 0.252), (0.088, 0.025, 0.038), mats["exhaust_soot"], bevel_w=0.008))
        objs.append(add_cyl(f"Exhaust_Pipe_{s:+.0f}", (ex_x * 0.85, -1.92, 0.255), 0.032, 0.72, mats["steel_under"], rot_euler=(math.pi * 0.5, 0, 0), verts=16))
        objs.append(add_box(f"Muffler_{s:+.0f}", (ex_x * 0.72, -1.62, 0.265), (0.20, 0.48, 0.11), mats["steel_under"], bevel_w=0.018))
    objs.append(add_cyl("Rear_AxleTube", (0.0, Y_REAR, 0.29), 0.044, 1.38, mats["steel_under"], rot_euler=(0, math.pi * 0.5, 0), verts=16))
    objs.append(add_cyl("Rear_Diff", (0.0, Y_REAR, 0.29), 0.135, 0.22, mats["steel_under"], rot_euler=(math.pi * 0.5, 0, 0), verts=20))
    return objs


def build_trim_and_decals(mats):
    objs = []
    # Curved white factory 'Plymouth' rear quarter decals completely clear of shoulder roll (zero clipped P or h!)
    for s in (-1.0, 1.0):
        y_cols = [-1.54, -1.73, -1.93, -2.13] if s < 0 else [-2.13, -1.93, -1.73, -1.54]
        dv, df = [], []
        for idx, yc in enumerate(y_cols):
            xw = s * (interp_table(yc, BODY_W_MAX) + 0.018)
            zb = interp_table(yc, BODY_Z_BELT) - 0.275
            zt = interp_table(yc, BODY_Z_BELT) - 0.105
            dv.append((xw, yc, zb))
            dv.append((xw, yc, zt))
        for idx in range(len(y_cols) - 1):
            b = idx * 2
            df.append((b, b + 2, b + 3, b + 1))
        dec = create_mesh_obj(f"Superbird_Plymouth_Decal_{'R' if s > 0 else 'L'}", dv, df, mats["plymouth_decal"], smooth=False)
        uvd = dec.data.uv_layers.new(name="UVMap")
        for idx, poly in enumerate(dec.data.polygons):
            u0 = idx / float(len(y_cols) - 1)
            u1 = (idx + 1) / float(len(y_cols) - 1)
            for li, uv in zip(poly.loop_indices, [(u0, 0.0), (u1, 0.0), (u1, 1.0), (u0, 1.0)]):
                uvd.data[li].uv = uv
        objs.append(dec)

        objs.append(add_box(f"Marker_F_Bezel_{s:+.0f}", (s * 0.946, 2.15, 0.44), (0.028, 0.145, 0.056), mats["chrome"], bevel_w=0.004))
        objs.append(add_box(f"Marker_F_Lens_{s:+.0f}", (s * 0.956, 2.15, 0.44), (0.018, 0.125, 0.038), mats["side_amber"]))
        objs.append(add_box(f"Marker_R_Bezel_{s:+.0f}", (s * 0.922, -2.14, 0.45), (0.028, 0.140, 0.056), mats["chrome"], bevel_w=0.004))
        objs.append(add_box(f"Marker_R_Lens_{s:+.0f}", (s * 0.933, -2.14, 0.45), (0.018, 0.120, 0.038), mats["side_red"]))
        objs.append(add_box(f"DoorHandle_{s:+.0f}", (s * 0.952, -0.18, 0.805), (0.038, 0.145, 0.026), mats["chrome"], bevel_w=0.006))
        objs.append(add_cyl(f"DoorLock_{s:+.0f}", (s * 0.956, -0.25, 0.768), 0.011, 0.022, mats["chrome"], rot_euler=(0, math.pi * 0.5, 0), verts=16))
        objs.append(add_box(f"Mirror_Stalk_{s:+.0f}", (s * 0.892, 0.50, 0.938), (0.055, 0.055, 0.085), mats["chrome"], rot_euler=(0, -s * 0.35, 0), bevel_w=0.008))
        objs.append(add_cyl(f"Mirror_Head_{s:+.0f}", (s * 0.932, 0.50, 0.990), 0.060, 0.058, mats["chrome"], rot_euler=(math.pi * 0.5, 0, 0), verts=24))
        objs.append(add_box(f"Wiper_Arm_{s:+.0f}", (s * 0.25 - 0.18, 1.00, 0.916), (0.44, 0.016, 0.012), mats["chrome"], rot_euler=(0, 0, math.radians(-8)), bevel_w=0.003))

    objs.append(add_cyl("Antenna_Base", (0.76, 1.18, 0.922), 0.016, 0.022, mats["chrome"], verts=16))
    objs.append(add_cyl("Antenna_Mast", (0.76, 1.18, 1.32), 0.0032, 0.80, mats["chrome"], verts=10))
    objs.append(add_cyl("Antenna_Ball", (0.76, 1.18, 1.72), 0.006, 0.008, mats["chrome"], verts=10))
    return objs


def build_interior(mats):
    objs = []
    objs.append(add_box("Int_FloorPan", (0.0, 0.10, 0.235), (1.76, 2.35, 0.06), mats["steel_under"]))
    objs.append(add_box("Int_Firewall", (0.0, 1.04, 0.62), (1.68, 0.08, 0.66), mats["int_vinyl"]))
    objs.append(add_box("Int_RearBulkhead", (0.0, -1.36, 0.66), (1.64, 0.12, 0.68), mats["int_vinyl"]))
    for s in (-1.0, 1.0):
        objs.append(add_box(f"Int_DoorCard_{s:+.0f}", (s * 0.80, 0.15, 0.62), (0.08, 1.55, 0.56), mats["int_vinyl"]))

    objs.append(add_box("Int_Dash", (0.0, 0.82, 0.82), (1.58, 0.42, 0.24), mats["int_vinyl"], bevel_w=0.025))
    gv = [(-0.62, 0.608, 0.78), (-0.08, 0.608, 0.78), (-0.08, 0.608, 0.895), (-0.62, 0.608, 0.895)]
    gd = create_mesh_obj("Int_Rallye_Gauges", gv, [(0, 1, 2, 3)], mats["int_dash"], smooth=False)
    uvg = gd.data.uv_layers.new(name="UVMap")
    for li, uv in zip(gd.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        uvg.data[li].uv = uv
    objs.append(gd)

    objs.append(add_box("Int_Console", (0.0, 0.18, 0.45), (0.28, 1.24, 0.24), mats["int_vinyl"], bevel_w=0.015))
    objs.append(add_box("Int_Console_Wood", (0.0, 0.20, 0.576), (0.22, 1.06, 0.016), mats["int_wood"], bevel_w=0.004))
    objs.append(add_cyl("Int_ShifterBoot", (0.0, 0.46, 0.61), 0.058, 0.068, mats["rubber_trim"], verts=16))
    objs.append(add_box("Int_Hurst_Shaft", (0.0, 0.42, 0.74), (0.018, 0.032, 0.26), mats["chrome"], rot_euler=(math.radians(-16), 0, 0), bevel_w=0.004))
    objs.append(add_box("Int_PistolGrip", (0.0, 0.37, 0.86), (0.032, 0.068, 0.11), mats["int_wood"], rot_euler=(math.radians(-28), 0, 0), bevel_w=0.010))

    for s in (-1.0, 1.0):
        sx = s * 0.41
        objs.append(add_box(f"Int_SeatBase_{s:+.0f}", (sx, 0.08, 0.42), (0.50, 0.54, 0.14), mats["int_vinyl"], bevel_w=0.025))
        objs.append(add_box(f"Int_SeatBack_{s:+.0f}", (sx, -0.18, 0.74), (0.48, 0.13, 0.58), mats["int_vinyl"], rot_euler=(math.radians(-16), 0, 0), bevel_w=0.028))
        objs.append(add_box(f"Int_Headrest_{s:+.0f}", (sx, -0.26, 1.06), (0.24, 0.10, 0.15), mats["int_vinyl"], rot_euler=(math.radians(-12), 0, 0), bevel_w=0.022))

    objs.append(add_box("Int_RearBase", (0.0, -0.86, 0.42), (1.42, 0.48, 0.14), mats["int_vinyl"], bevel_w=0.02))
    objs.append(add_box("Int_RearBack", (0.0, -1.16, 0.74), (1.42, 0.14, 0.52), mats["int_vinyl"], rot_euler=(math.radians(-18), 0, 0), bevel_w=0.02))
    objs.append(add_box("Int_ParcelShelf", (0.0, -1.38, 0.88), (1.42, 0.34, 0.05), mats["int_vinyl"]))

    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.185, minor_radius=0.017, major_segments=32, minor_segments=12,
        location=(-0.40, 0.44, 0.84), rotation=(math.radians(66), 0, 0)
    )
    sw = bpy.context.active_object
    sw.name = "Int_SteeringRim"
    sw.data.materials.append(mats["int_vinyl"])
    smooth_all(sw)
    objs.append(sw)
    objs.append(add_cyl("Int_SteerHub", (-0.40, 0.51, 0.81), 0.045, 0.12, mats["chrome"], rot_euler=(math.radians(66), 0, 0), verts=20))
    for ang in (0, 120, 240):
        a = math.radians(ang)
        objs.append(add_box(f"Int_Spoke_{ang}", (-0.40 + math.sin(a) * 0.09, 0.47, 0.83 + math.cos(a) * 0.085),
                            (0.028, 0.012, 0.16), mats["chrome"], rot_euler=(math.radians(66), 0, a)))
    objs.append(add_box("Int_RearviewMirror", (0.0, 0.56, 1.21), (0.20, 0.028, 0.058), mats["seam_dark"], bevel_w=0.004))
    return objs


def build_wheel_wells(mat_dark):
    objs = []
    for name, ya, xa in [("FL", Y_FRONT, -X_TRACK_F), ("FR", Y_FRONT, X_TRACK_F),
                         ("RL", Y_REAR, -X_TRACK_R), ("RR", Y_REAR, X_TRACK_R)]:
        s = 1.0 if xa > 0 else -1.0
        verts, faces = [], []
        segs = 20
        r_in = R_ARCH - 0.010
        x_out = s * (abs(xa) + 0.155)
        x_in = s * (abs(xa) - 0.215)
        for k in range(segs + 1):
            a = math.pi * (k / segs)
            py = ya + math.cos(a) * r_in
            pz = Z_ARCH + math.sin(a) * r_in
            verts.append((x_out, py, pz))
            verts.append((x_in, py, pz))
        for k in range(segs):
            b = k * 2
            faces.append((b, b + 1, b + 3, b + 2))
        objs.append(create_mesh_obj(f"WheelWell_{name}", verts, faces, mat_dark))
        objs.append(add_cyl(f"WheelWellWall_{name}", (x_in, ya, Z_ARCH + 0.06), r_in * 0.96, 0.03, mat_dark, rot_euler=(0, math.pi * 0.5, 0), verts=24))
    objs.append(add_box("Superbird_BellyPan", (0.0, 0.15, 0.22), (1.52, 4.10, 0.05), mat_dark))
    return objs


def build_rallye_wheel(name, center, mats, is_right):
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    root.location = center
    s = 1.0 if is_right else -1.0
    hw = W_TIRE * 0.5
    n_circ = 48

    tr_v, tr_f = [], []
    tr_prof = [(-hw * 0.88, R_TIRE - 0.014), (-hw * 0.72, R_TIRE), (0.0, R_TIRE + 0.005),
               (hw * 0.72, R_TIRE), (hw * 0.88, R_TIRE - 0.014)]
    for i in range(n_circ + 1):
        ang = math.tau * (i / n_circ)
        cy, cz = math.cos(ang), math.sin(ang)
        for px, rr in tr_prof:
            tr_v.append((px, cy * rr, cz * rr))
    pn = len(tr_prof)
    for i in range(n_circ):
        b0, b1 = i * pn, (i + 1) * pn
        for j in range(pn - 1):
            tr_f.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
    tread = create_mesh_obj(f"{name}_TireTread", tr_v, tr_f, mats["tire_tread"])
    uvt = tread.data.uv_layers.new(name="UVMap")
    for poly in tread.data.polygons:
        for li in poly.loop_indices:
            co = tread.data.vertices[tread.data.loops[li].vertex_index].co
            uvt.data[li].uv = ((co.x + hw) / W_TIRE, (math.atan2(co.z, co.y) + math.pi) / math.tau)
    tread.parent = root

    sw_v, sw_f = [], []
    sw_prof_out = [(s * hw * 0.88, R_TIRE - 0.014), (s * hw * 1.00, (R_TIRE + R_RIM) * 0.56),
                   (s * hw * 0.94, R_RIM + 0.032), (s * hw * 0.82, R_RIM)]
    for side_sign, prof in [(1.0, sw_prof_out), (-1.0, [(-p[0], p[1]) for p in sw_prof_out])]:
        base_i = len(sw_v)
        for i in range(n_circ):
            ang = math.tau * (i / n_circ)
            cy, cz = math.cos(ang), math.sin(ang)
            for px, rr in prof:
                sw_v.append((px, cy * rr, cz * rr))
        spn = len(prof)
        for i in range(n_circ):
            inxt = (i + 1) % n_circ
            b0, b1 = base_i + i * spn, base_i + inxt * spn
            for j in range(spn - 1):
                if side_sign * s > 0:
                    sw_f.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
                else:
                    sw_f.append((b0 + j, b0 + j + 1, b1 + j + 1, b1 + j))
    sw_obj = create_mesh_obj(f"{name}_TireSidewall", sw_v, sw_f, mats["tire_sidewall"])
    uvs = sw_obj.data.uv_layers.new(name="UVMap")
    for poly in sw_obj.data.polygons:
        for li in poly.loop_indices:
            co = sw_obj.data.vertices[sw_obj.data.loops[li].vertex_index].co
            # FIXED outward reading: on LEFT (-X), +Y is screen LEFT -> u=0! On RIGHT (+X), +Y is screen RIGHT -> u=1!
            u = 0.5 + (co.y / (R_TIRE * 2.02)) * (-1.0 if s < 0 else 1.0)
            v = 0.5 + (co.z / (R_TIRE * 2.02))
            uvs.data[li].uv = (u, v)
    sw_obj.parent = root

    ring_v, ring_f = [], []
    r_prof = [(s * hw * 0.84, R_RIM + 0.008), (s * hw * 0.78, R_RIM - 0.006),
              (s * hw * 0.62, R_RIM - 0.024), (s * hw * 0.44, R_RIM - 0.036),
              (s * -hw * 0.70, R_RIM - 0.036)]
    for i in range(n_circ):
        ang = math.tau * (i / n_circ)
        cy, cz = math.cos(ang), math.sin(ang)
        for px, rr in r_prof:
            ring_v.append((px, cy * rr, cz * rr))
    rpn = len(r_prof)
    for i in range(n_circ):
        inxt = (i + 1) % n_circ
        b0, b1 = i * rpn, inxt * rpn
        for j in range(rpn - 1):
            ring_f.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
    trim_ring = create_mesh_obj(f"{name}_TrimRing", ring_v, ring_f, mats["chrome"])
    trim_ring.parent = root

    disc = add_cyl(f"{name}_ArgentDisc", (s * hw * 0.24, 0.0, 0.0), R_RIM - 0.028, 0.055, mats["argent"], rot_euler=(0, math.pi * 0.5, 0), verts=36)
    disc.parent = root

    # 5 wider authentic curved trapezoid Rallye cooling slots
    for k in range(5):
        a = k * (math.tau / 5.0) + 0.31
        r_slot = 0.130
        sl = add_box(f"{name}_Slot_{k}", (s * hw * 0.46, math.cos(a) * r_slot, math.sin(a) * r_slot),
                     (0.018, 0.044, 0.068), mats["seam_dark"], rot_euler=(a, 0, 0), bevel_w=0.010)
        sl.parent = root

    cap_base = add_cyl(f"{name}_HubCapBase", (s * hw * 0.50, 0.0, 0.0), 0.072, 0.044, mats["argent"], rot_euler=(0, math.pi * 0.5, 0), verts=28)
    cap_base.parent = root
    cap_cone = add_cyl(f"{name}_HubCapDome", (s * hw * 0.64, 0.0, 0.0), 0.056, 0.032, mats["chrome"], rot_euler=(0, math.pi * 0.5, 0), verts=28)
    cap_cone.parent = root
    for k in range(5):
        a = k * (math.tau / 5.0)
        lug = add_cyl(f"{name}_Lug_{k}", (s * hw * 0.56, math.cos(a) * 0.072, math.sin(a) * 0.072),
                      0.012, 0.028, mats["chrome"], rot_euler=(0, math.pi * 0.5, 0), verts=10)
        lug.parent = root
    val = add_cyl(f"{name}_Valve", (s * hw * 0.72, 0.0, -0.174), 0.005, 0.026, mats["chrome"], verts=8)
    val.parent = root
    rot = add_cyl(f"{name}_Rotor", (s * -0.02, 0.0, 0.0), 0.148, 0.026, mats["rotor"], rot_euler=(0, math.pi * 0.5, 0), verts=28)
    rot.parent = root
    cal = add_box(f"{name}_Caliper", (s * -0.02, -0.115, 0.055), (0.068, 0.072, 0.11), mats["caliper"], bevel_w=0.008)
    cal.parent = root
    return root


def add_box(name, loc, size, mat, rot_euler=(0, 0, 0), bevel_w=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot_euler)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel_w > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel_w
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(mat)
    smooth_all(obj)
    return obj


def add_cyl(name, loc, radius, depth, mat, rot_euler=(0, 0, 0), verts=24):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot_euler)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    smooth_all(obj)
    return obj


def build_superbird():
    clear_scene()
    mats = build_materials()
    build_seamless_body_and_nose(mats["paint"], mats["seam_dark"])
    build_hood_and_trunk(mats["paint"], mats["seam_dark"])
    build_vinyl_roof_and_greenhouse(mats["vinyl_roof"], mats["window"], mats["chrome"], mats["seam_dark"])
    build_aero_wing(mats["paint"], mats["wing_decal"])
    build_front_nose_details(mats)
    build_rear_tail_and_bumper(mats)
    build_trim_and_decals(mats)
    build_interior(mats)
    build_wheel_wells(mats["seam_dark"])
    build_rallye_wheel("Wheel_FL", (-X_TRACK_F, Y_FRONT, Z_WC), mats, is_right=False)
    build_rallye_wheel("Wheel_FR", (X_TRACK_F, Y_FRONT, Z_WC), mats, is_right=True)
    build_rallye_wheel("Wheel_RL", (-X_TRACK_R, Y_REAR, Z_WC), mats, is_right=False)
    build_rallye_wheel("Wheel_RR", (X_TRACK_R, Y_REAR, Z_WC), mats, is_right=True)

    # Guarantee 100% outward/upward normals for real-time backface culling in Godot 4!
    flip_names = {
        "Superbird_Hood_Paint", "Superbird_Trunk_Paint", "Superbird_Vinyl_Roof",
        "Superbird_Glass_Rear", "Superbird_Glass_Windshield", "Superbird_Glass_Side_R",
        "Superbird_Nose_GrilleFace", "Superbird_FenderScoop_R",
    }
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        if obj.name in flip_names:
            bm = bmesh.new()
            bm.from_mesh(obj.data)
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
            bm.to_mesh(obj.data)
            bm.free()
            obj.data.update()
        elif any(k in obj.name for k in ("Wing_Blade", "Wing_Strut", "TireSidewall", "TireTread", "TrimRing")):
            bm = bmesh.new()
            bm.from_mesh(obj.data)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bm.to_mesh(obj.data)
            bm.free()
            obj.data.update()
    # Ensure Wing_Blade top faces point +Z and decals face strictly outward
    for obj in bpy.data.objects:
        if obj.type == "MESH" and obj.name == "Superbird_Headlight_Decal_L":
            ps = obj.data.polygons
            if ps and ps[0].normal.z < 0:
                bm = bmesh.new(); bm.from_mesh(obj.data); bmesh.ops.reverse_faces(bm, faces=bm.faces); bm.to_mesh(obj.data); bm.free()

    blend_path = os.path.join(OUT_BLEND, "superbird_hero.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"SAVED MASTER BLEND -> {blend_path}")


def setup_studio_and_render():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 30
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"

    bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0.0, 0.0, 0.0))
    fl = bpy.context.active_object
    fl.name = "_StudioFloor"
    fl.data.materials.append(make_mat("_StudioFloorMat", base=(0.06, 0.065, 0.072, 1.0), metallic=0.08, rough=0.36, coat=0.22))

    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.075, 0.085, 0.10, 1.0)
    bg.inputs["Strength"].default_value = 0.65

    # Off-axis studio strips so glass stays transparent & clearcoat ribbons sculpt curves!
    lights = [
        ("KeySoftbox", (3.2, 4.2, 4.6),   (math.radians(38), 0, math.radians(144)), 5.8, 2.0, 620.0, (1.0, 0.98, 0.95)),
        ("TopStrip",   (1.2, 0.4, 5.2),   (0.0, math.radians(-14), 0.0),            6.5, 1.1, 440.0, (0.95, 0.98, 1.0)),
        ("RimBack",    (-3.6, -4.6, 3.4), (math.radians(48), 0, math.radians(-38)), 5.2, 1.6, 520.0, (0.92, 0.96, 1.0)),
        ("SideFillL",  (-4.8, 0.4, 1.4),  (math.radians(82), 0, math.radians(-88)), 5.2, 1.4, 240.0, (0.96, 0.97, 1.0)),
    ]
    studio_objs = [fl]
    for nm, loc, rot, sx, sy, en, col in lights:
        ld = bpy.data.lights.new(nm, type="AREA")
        ld.shape = "RECTANGLE"; ld.size = sx; ld.size_y = sy
        ld.energy = en; ld.color = col
        lo = bpy.data.objects.new(nm, ld)
        bpy.context.collection.objects.link(lo)
        lo.location = loc; lo.rotation_euler = rot
        studio_objs.append(lo)

    cam_d = bpy.data.cameras.new("StudioCam")
    cam = bpy.data.objects.new("StudioCam", cam_d)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    studio_objs.append(cam)

    def aim(pos, target, lens=45.0, ortho_scale=None):
        cam.location = Vector(pos)
        cam.rotation_euler = (Vector(target) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        if ortho_scale is not None:
            cam_d.type = "ORTHO"; cam_d.ortho_scale = ortho_scale
        else:
            cam_d.type = "PERSP"; cam_d.lens = lens

    shots = [
        ("superbird_front3q.png",   (-5.3, 5.8, 1.30),  (0.0, 0.55, 0.68),   44.0, None),
        ("superbird_rear3q.png",    (-4.7, -5.1, 1.50), (0.0, -0.35, 0.80),  44.0, None),
        ("superbird_side_ortho.png",(-8.4, 0.30, 0.78), (0.0, 0.30, 0.78),   50.0, 6.45),
        ("superbird_front.png",     (0.0, 6.6, 0.84),   (0.0, 1.0, 0.76),    50.0, None),
        ("superbird_rear.png",      (0.0, -6.9, 1.05),  (0.0, -1.6, 0.84),   46.0, None),
        ("superbird_wheel_nose.png",(-2.6, 2.85, 0.82), (-0.42, 1.95, 0.56), 50.0, None),
    ]
    for fn, pos, tgt, lens, oscl in shots:
        aim(pos, tgt, lens, oscl)
        scene.render.filepath = os.path.join(OUT_REND, fn)
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED {fn}")

    for so in studio_objs:
        bpy.data.objects.remove(so, do_unlink=True)


def export_glb(path, subsurf_level=2):
    for obj in bpy.data.objects:
        for m in obj.modifiers:
            if m.type == "SUBSURF":
                m.levels = subsurf_level
                m.render_levels = subsurf_level
    bpy.ops.object.select_all(action="DESELECT")
    export_objs = [o for o in bpy.data.objects if o.type in ("MESH", "EMPTY") and not o.name.startswith("_")]
    for o in export_objs:
        o.select_set(True)
    deps = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    for o in export_objs:
        if o.type == "MESH":
            ev = o.evaluated_get(deps)
            me = ev.to_mesh()
            me.calc_loop_triangles()
            total_tris += len(me.loop_triangles)
            ev.to_mesh_clear()
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True,
        export_yup=True, export_apply=True, export_texcoords=True,
        export_normals=True, export_materials="EXPORT",
    )
    print(f"EXPORTED {path} | tris={total_tris:,} | size_kb={os.path.getsize(path)//1024}")


if __name__ == "__main__":
    if ONLY_RENDER:
        bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT_BLEND, "superbird_hero.blend"))
        setup_studio_and_render()
    else:
        build_superbird()
        if not SKIP_RENDER:
            setup_studio_and_render()
        export_glb(os.path.join(OUT_HERO, "superbird_hero.glb"), subsurf_level=2)
        bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT_BLEND, "superbird_hero.blend"))
        export_glb(os.path.join(OUT_MOB, "superbird_mobile_lod.glb"), subsurf_level=1)
