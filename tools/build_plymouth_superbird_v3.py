"""
Apex Pass — 1970 Plymouth Road Runner Superbird (Petty Blue) — V3 CONCOURS BUILD
Rebuilt from scratch in Blender 5.3.1 using multi-angle studio reference sheets.
Preserves ALL Godot material names and wheel node names for drop-in Apex Pass compatibility!

Major V3 Concours Upgrades:
  1. True sculpted compound-curved aero nose cone w/ subtle center beak ridge & tucked lower valance.
  2. Deeply recessed trapezoidal front intake mouth w/ molded chrome perimeter bezel, horizontal black
     rubber bumper guard strip, dense radiator fin core, 6 crisp 3D chrome slats & outer fluted turn lamps.
  3. Flat satin-black chin spoiler mounted flush under the valance with 4 steel brackets (ZERO floating gap!).
  4. Compound-curved flush pop-up headlight doors w/ rounded outer lower corners + centered Road Runner decal.
  5. Sculpted hood power bulge, recessed cowl louvers, articulated dual chrome wipers, hood pins w/ lanyards.
  6. Sleek teardrop front fender-top air extractor scoops with 4 angled 3D matte-black louver slats.
  7. Authentic 1970 B-body sculpted rear-quarter cove pocket, rocker pinch seam & flared rolled wheel arches.
  8. True hardtop swept teardrop rear quarter window glass + cobra-grain vinyl C-pillar sail panel plug +
     recessed tunnel-back rear glass + continuous chrome drip rail / belt / trim moldings.
  9. Towering 24-in swept-back rear wing (~53 deg rake, inward camber, flared base pedestals w/ bolts,
     NACA airfoil blade, outward-reading circular Road Runner Superbird decals on BOTH struts).
 10. Concours rear tail panel: continuous chrome bezel, satin-black brushed panel, REAL 3D raised chrome
     'P L Y M O U T H' letters, recessed 3D dual-segment fluted ruby taillights, trunk keyhole lock,
     sculpted wraparound chrome bumper, recessed APEX • 70 plate + bolts, twin round backup lamps,
     tucked dual chrome exhaust tips + connected pipes/mufflers/axle/diff.
 11. True 3D pierced Mopar Rallye wheels: 5 real curved D-shaped cooling windows (seeing through to
     cross-drilled rotors & calipers!), deep chrome trim ring, conical center cap, 5 hex lug nuts,
     valve stem & Goodyear Polyglas GT F60-15 RWL tires reading outward on ALL 4 wheels.
 12. Detailed Rallye cockpit: woodgrain dash cluster w/ 5 gauges, 3-spoke brushed wheel, 3D pleated
     high-back bucket seats, walnut console (grain aligned front-to-back), Hurst pistol-grip shifter,
     pedals, door cards w/ armrests & handles, rearview mirror & visors.
"""
import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector, Matrix

ROOT = r"D:\apex-pass-main\apex-pass-main"
TEX_DIR = os.path.join(ROOT, "assets", "textures_superbird")
OUT_HERO = os.path.join(ROOT, "assets", "models_superbird")
OUT_BLEND = os.path.join(OUT_HERO, "source")
OUT_MOB = os.path.join(ROOT, "assets", "models_mobile")
OUT_REND = r"C:\Users\DELL\.gemini\antigravity\brain\2dd7fa6d-c812-4ccb-96b5-18c51182cb83"
os.makedirs(OUT_HERO, exist_ok=True)
os.makedirs(OUT_BLEND, exist_ok=True)
os.makedirs(OUT_MOB, exist_ok=True)
os.makedirs(OUT_REND, exist_ok=True)

# Exact historical 1970 Plymouth Superbird dimensions (meters; Blender +Y fwd -> Godot -Z fwd)
# Wheelbase: 2.941 m (115.8"), Track F/R: 1.536 / 1.516 m, Length: ~5.61 m (221"), Wing H: 1.56 m (61.4")
Y_FRONT = 1.630
Y_REAR = -1.311
X_TRACK_F = 0.768
X_TRACK_R = 0.758
R_TIRE = 0.340
W_TIRE = 0.252
Z_WC = 0.338
R_RIM = 0.198
R_ARCH = 0.386
Z_ARCH = 0.344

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
    """Preserve exact material names expected by scripts/world_builder_v15.gd!"""
    m = {}
    # Authentic Richard Petty #43 Corporate Blue high-gloss enamel matching reference richness
    m["paint"] = make_mat(
        "Superbird_Paint_PettyBlue",
        base=(0.014, 0.305, 0.680, 1.0),
        metallic=0.14, rough=0.072, coat=1.0, coat_rough=0.010, spec=0.92,
    )
    m["vinyl_roof"] = make_mat(
        "Superbird_Vinyl_Roof",
        base=(0.018, 0.020, 0.024, 1.0),
        metallic=0.03, rough=0.58, coat=0.08, coat_rough=0.40,
        normal_tex="superbird_vinyl_roof_normal.png", normal_str=0.95,
        rough_tex="superbird_vinyl_roof_rough.png", uv_scale=(10.0, 10.0),
    )
    m["chrome"] = make_mat(
        "Superbird_Chrome",
        base=(0.94, 0.96, 0.98, 1.0), metallic=1.0, rough=0.038, spec=1.0,
    )
    m["argent"] = make_mat(
        "Superbird_Rallye_Argent",
        base=(0.54, 0.56, 0.60, 1.0), metallic=0.86, rough=0.23, coat=0.38, coat_rough=0.12,
    )
    m["scoop_black"] = make_mat(
        "Superbird_Satin_Black",
        base=(0.018, 0.020, 0.024, 1.0), metallic=0.10, rough=0.34, coat=0.20, coat_rough=0.20,
    )
    m["rubber_trim"] = make_mat(
        "Superbird_Rubber_Trim",
        base=(0.014, 0.015, 0.018, 1.0), metallic=0.0, rough=0.70,
    )
    m["seam_dark"] = make_mat(
        "Superbird_Seam_Dark",
        base=(0.006, 0.007, 0.009, 1.0), metallic=0.0, rough=0.94,
    )
    m["window"] = make_mat(
        "Superbird_Window_Glass",
        base=(0.04, 0.075, 0.088, 1.0), metallic=0.10, rough=0.018,
        coat=0.88, coat_rough=0.010, alpha=0.28, spec=0.72,
    )
    m["headlight_lens"] = make_mat(
        "Superbird_TurnSignal_Clear",
        base=(0.75, 0.65, 0.48, 1.0), metallic=0.14, rough=0.06,
        albedo_tex="superbird_turnlamp_albedo.png",
        em_tex="superbird_turnlamp_emissive.png", em_str=1.6, coat=1.0, coat_rough=0.015,
    )
    m["side_amber"] = make_mat(
        "Superbird_SideMarker_Amber",
        base=(0.94, 0.34, 0.02, 1.0), rough=0.10, coat=1.0,
        emission=(1.0, 0.40, 0.03), em_str=0.9,
    )
    m["side_red"] = make_mat(
        "Superbird_SideMarker_Red",
        base=(0.76, 0.025, 0.035, 1.0), rough=0.10, coat=1.0,
        emission=(0.95, 0.05, 0.05), em_str=1.0,
    )
    m["reverse_lens"] = make_mat(
        "Superbird_Reverse_Lens",
        base=(0.88, 0.90, 0.94, 1.0), metallic=0.32, rough=0.09, coat=1.0, coat_rough=0.02,
    )
    m["tail_panel"] = make_mat(
        "Superbird_Tail_Panel",
        base=(0.04, 0.042, 0.048, 1.0), metallic=0.36, rough=0.34,
        albedo_tex="superbird_tail_plymouth.png",
    )
    m["taillight"] = make_mat(
        "Superbird_Taillight_Ruby",
        base=(0.62, 0.03, 0.04, 1.0), metallic=0.08, rough=0.05, coat=1.0, coat_rough=0.015,
        albedo_tex="superbird_taillight_albedo.png",
        em_tex="superbird_taillight_emissive.png", em_str=2.2,
    )
    m["nose_grille"] = make_mat(
        "Superbird_Nose_Grille",
        base=(0.08, 0.09, 0.10, 1.0), metallic=0.76, rough=0.30,
        albedo_tex="superbird_nose_grille.png",
    )
    m["plymouth_decal"] = make_mat(
        "Superbird_Plymouth_Decal",
        base=(1, 1, 1, 1), rough=0.16, coat=0.78,
        albedo_tex="superbird_plymouth_decal.png", alpha_tex=True,
    )
    m["wing_decal"] = make_mat(
        "Superbird_Wing_Decal",
        base=(1, 1, 1, 1), rough=0.16, coat=0.75,
        albedo_tex="superbird_wing_decal.png", alpha_tex=True,
    )
    m["plate"] = make_mat(
        "Superbird_Plate",
        base=(0.9, 0.9, 0.9, 1.0), metallic=0.30, rough=0.22, coat=0.55,
        albedo_tex="superbird_plate_apex70.png",
        normal_tex="superbird_plate_apex70_normal.png", normal_str=1.35,
    )
    m["tire_sidewall"] = make_mat(
        "Superbird_Tire_Sidewall",
        base=(0.030, 0.031, 0.035, 1.0), metallic=0.01, rough=0.68,
        albedo_tex="superbird_tire_sidewall_albedo.png",
        normal_tex="superbird_tire_sidewall_normal.png", normal_str=1.55,
    )
    m["tire_tread"] = make_mat(
        "Superbird_Tire_Tread",
        base=(0.024, 0.025, 0.028, 1.0), metallic=0.01, rough=0.62,
        albedo_tex="superbird_tire_tread_albedo.png",
        normal_tex="superbird_tire_tread_normal.png", normal_str=1.75,
        uv_scale=(1.0, 5.0),
    )
    m["rotor"] = make_mat("Superbird_Brake_Rotor", base=(0.48, 0.50, 0.53, 1.0), metallic=0.94, rough=0.24)
    m["caliper"] = make_mat("Superbird_Caliper", base=(0.16, 0.17, 0.19, 1.0), metallic=0.58, rough=0.42)
    m["exhaust_soot"] = make_mat("Superbird_Exhaust_Soot", base=(0.006, 0.006, 0.008, 1.0), metallic=0.04, rough=0.96)
    m["int_vinyl"] = make_mat("Superbird_Interior_Vinyl", base=(0.022, 0.024, 0.028, 1.0), metallic=0.02, rough=0.42, coat=0.16)
    m["int_wood"] = make_mat("Superbird_Interior_Wood", base=(0.3, 0.16, 0.07, 1.0), metallic=0.02, rough=0.20, coat=0.82, albedo_tex="superbird_woodgrain.png")
    m["int_dash"] = make_mat("Superbird_Interior_Dash", base=(0.1, 0.1, 0.1, 1.0), metallic=0.10, rough=0.32, albedo_tex="superbird_dash_gauges.png")
    m["steel_under"] = make_mat("Superbird_Underbody", base=(0.030, 0.033, 0.038, 1.0), metallic=0.42, rough=0.64)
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


# Exact 1970 Plymouth Superbird continuous Class-A longitudinal curves (rear -2.39 .. nose beak +3.165)
BODY_W_MAX = [
    (-2.39, 0.878), (-2.12, 0.916), (-1.75, 0.946), (-1.31, 0.968),
    (-0.86, 0.958), (-0.42, 0.934), (0.15, 0.922), (0.75, 0.930),
    (1.20, 0.946), (1.63, 0.962), (2.05, 0.948), (2.36, 0.928),
    (2.62, 0.900), (2.85, 0.858), (3.02, 0.790), (3.12, 0.695), (3.165, 0.560),
]
BODY_W_TOP = [
    (-2.39, 0.822), (-2.12, 0.852), (-1.75, 0.878), (-1.31, 0.892),
    (-0.86, 0.884), (-0.42, 0.862), (0.15, 0.854), (0.75, 0.858),
    (1.20, 0.872), (1.63, 0.886), (2.05, 0.874), (2.36, 0.852),
    (2.62, 0.822), (2.85, 0.778), (3.02, 0.708), (3.12, 0.618), (3.165, 0.490),
]
BODY_Z_BOT = [
    (-2.39, 0.345), (-2.00, 0.258), (-1.72, 0.214), (-0.86, 0.198),
    (0.0, 0.194), (0.85, 0.196), (1.20, 0.210), (2.06, 0.242),
    (2.36, 0.278), (2.60, 0.308), (2.84, 0.344), (3.02, 0.392),
    (3.12, 0.448), (3.165, 0.492),
]
BODY_Z_BELT = [
    (-2.39, 0.818), (-2.00, 0.862), (-1.55, 0.902), (-1.15, 0.922),
    (-0.65, 0.914), (0.0, 0.894), (0.65, 0.886), (1.15, 0.884),
    (1.63, 0.878), (2.05, 0.856), (2.36, 0.816),
    (2.62, 0.748), (2.85, 0.668), (3.02, 0.592), (3.12, 0.538), (3.165, 0.512),
]
BODY_Z_CROWN = [
    (-2.39, 0.848), (-2.00, 0.896), (-1.55, 0.936), (-1.15, 0.952),
    (-0.65, 0.942), (0.0, 0.922), (0.65, 0.916), (1.15, 0.914),
    (1.63, 0.908), (2.05, 0.886), (2.36, 0.842),
    (2.62, 0.770), (2.85, 0.688), (3.02, 0.608), (3.12, 0.548), (3.165, 0.518),
]
HOOD_EDGE_X = [
    (-2.39, 0.720), (-1.50, 0.740), (-0.75, 0.735), (0.0, 0.725),
    (1.00, 0.710), (1.63, 0.696), (2.10, 0.682), (2.36, 0.668),
]
NOSE_Z_CENTER = [
    (2.35, 0.880), (2.52, 0.832), (2.70, 0.770), (2.86, 0.702),
    (3.01, 0.628), (3.11, 0.568), (3.165, 0.526),
]


def nose_deck_z(x_abs, y):
    """Exact height of the upper compound nose surface at (|x|, y) so pop-up headlight doors hug flush!"""
    w_top = interp_table(y, BODY_W_TOP)
    z_belt = interp_table(y, BODY_Z_BELT)
    z_crown = interp_table(y, BODY_Z_CROWN)
    zc = interp_table(y, NOSE_Z_CENTER)
    x_outer = w_top - 0.044
    x_mid = w_top * 0.44
    if x_abs <= x_mid:
        t = x_abs / max(1e-5, x_mid)
        # Subtle center ridge fading softly outward
        return zc - 0.011 * (t ** 1.15)
    t = min(1.0, (x_abs - x_mid) / max(1e-5, x_outer - x_mid))
    z_m = zc - 0.011
    return z_m + (z_crown - z_m) * (t * t * (3.0 - 2.0 * t))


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


def set_normals_outward(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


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


def add_box(name, loc, size, mat, rot_euler=(0, 0, 0), bevel_w=0.0, bevel_seg=2):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot_euler)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel_w > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel_w
        mod.segments = bevel_seg
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(mat)
    smooth_all(obj)
    return obj


def add_cyl(name, loc, radius, depth, mat, rot_euler=(0, 0, 0), verts=28):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot_euler)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    smooth_all(obj)
    return obj


def add_tube(name, pts, rad, mat_t, res=5):
    curve = bpy.data.curves.new(name, type="CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = rad
    curve.bevel_resolution = res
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


def build_seamless_body_and_nose(mat_paint, mat_dark, mat_chrome):
    """ONE seamless Class-A outer body shell (-2.39 .. +3.165) with sculpted rear-quarter cove pocket & crisp nose ridge!"""
    ys_set = set([-2.39, -2.24, -2.08, -1.92, -1.76, -0.88, -0.76, -0.62, -0.46, -0.32,
                  -0.18, 0.05, 0.35, 0.65, 0.90, 1.04, 1.18, 2.06, 2.22, 2.36,
                  2.50, 2.66, 2.82, 2.96, 3.07, 3.13, 3.165])
    for ya in (Y_REAR, Y_FRONT):
        for k in range(17):
            ang = math.pi * (k / 16.0)
            ys_set.add(round(ya + math.cos(ang) * (R_ARCH * 0.996), 4))
    ys = sorted(ys_set)

    verts, faces, creases = [], [], {}
    rn = 10
    for i, y in enumerate(ys):
        w_max = interp_table(y, BODY_W_MAX)
        w_top = interp_table(y, BODY_W_TOP)
        z_bot = interp_table(y, BODY_Z_BOT)
        z_arch = arch_cut_z(y, z_bot)
        in_arch = z_arch > z_bot + 0.008
        z_belt = interp_table(y, BODY_Z_BELT)
        z_crown = interp_table(y, BODY_Z_CROWN)
        in_nose = y > 2.355

        flare = 0.018 if in_arch else 0.0

        # Sculpted 1970 Road Runner horizontal quarter faux-scoop cove pocket (y = -0.84 .. -0.32)!
        cove_mid = 0.0
        cove_up = 0.0
        cove_lo = 0.0
        if -0.84 < y < -0.32:
            t_c = (y - (-0.84)) / 0.52
            env = math.sin(min(1.0, t_c / 0.14) * math.pi * 0.5) if t_c < 0.14 else (1.0 - (t_c - 0.14) / 0.86) ** 0.78
            cove_mid = -0.052 * env
            cove_up = -0.032 * env
            cove_lo = -0.028 * env

        z_low = z_arch + (z_belt - z_arch) * 0.25
        z_mid = z_arch + (z_belt - z_arch) * 0.56
        z_hi = z_arch + (z_belt - z_arch) * 0.80
        if in_arch:
            z_low = min(z_belt - 0.082, z_arch + 0.028)
            z_mid = min(z_belt - 0.046, z_arch + 0.064)
            z_hi = min(z_belt - 0.020, z_arch + 0.092)

        if in_nose:
            zc = interp_table(y, NOSE_Z_CENTER)
            t_tuck = max(0.0, (y - 2.65) / 0.515)
            z_lip = z_bot + 0.008 * t_tuck
            pts = [
                Vector((0.0, y - 0.06 - 0.04 * t_tuck, z_lip - 0.004)),
                Vector((w_max * 0.58, y - 0.03, z_lip + 0.008)),
                Vector((w_max - 0.022, y - 0.01, z_low)),
                Vector((w_max - 0.002, y, z_mid)),
                Vector((w_max, y, z_hi)),
                Vector((w_max - 0.016, y, z_belt)),
                Vector((w_top + 0.022, y, z_belt + (z_crown - z_belt) * 0.65)),
                Vector((w_top - 0.044, y, z_crown)),
                Vector((w_top * 0.44, y + 0.010, zc - 0.011)),
                Vector((0.0, y + 0.016, zc)),
            ]
        else:
            x_seam = interp_table(y, HOOD_EDGE_X)
            pts = [
                Vector((w_max - 0.092 + flare, y, z_arch + (0.005 if in_arch else -0.010))),
                Vector((w_max - 0.034 + flare, y, z_arch)),
                Vector((w_max - 0.006 + flare * 0.5 + cove_lo * 0.5, y, z_low)),
                Vector((w_max + cove_mid, y, z_mid)),
                Vector((w_max - 0.004 + cove_up, y, z_hi)),
                Vector((w_max - 0.016, y, z_belt)),
                Vector((w_top + 0.024, y, z_belt + (z_crown - z_belt) * 0.65)),
                Vector((w_top - 0.046, y, z_crown)),
                Vector((x_seam, y, z_crown - 0.010)),
                Vector((x_seam - 0.012, y, z_crown - 0.034)),
            ]
        if not in_nose:
            for k in range(2, 6):
                if pts[k].z < pts[k - 1].z + 0.008:
                    pts[k].z = pts[k - 1].z + 0.008
        verts.extend([tuple(p) for p in pts])

    for i in range(len(ys) - 1):
        b0, b1 = i * rn, (i + 1) * rn
        y0, y1 = ys[i], ys[i + 1]
        is_trans = (y0 <= 2.355 < y1)
        j_start = 2 if is_trans else 0
        for j in range(j_start, rn - 1):
            if is_trans and j >= 8:
                continue
            faces.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
        for j_cr, wt in [(1, 0.78), (5, 0.66), (8, 0.72)]:
            creases[(min(b0 + j_cr, b1 + j_cr), max(b0 + j_cr, b1 + j_cr))] = wt
        if y0 > 2.355:
            creases[(min(b0 + 9, b1 + 9), max(b0 + 9, b1 + 9))] = 0.56
        elif -0.86 <= y0 <= -0.32:
            creases[(min(b0 + 4, b1 + 4), max(b0 + 4, b1 + 4))] = 0.45
            creases[(min(b0 + 2, b1 + 2), max(b0 + 2, b1 + 2))] = 0.38

    last = (len(ys) - 1) * rn
    tip_c = len(verts)
    verts.append((0.0, 3.178, 0.506))
    for j in range(rn - 1):
        faces.append((last + j, tip_c, last + j + 1))

    body = create_mesh_obj("Superbird_Body_Paint", verts, faces, mat_paint, creases=creases)
    add_mirror_subsurf(body, 2)

    # Crisp panel shut lines + rocker pinch-weld molding + quarter cove vent
    # (Nose-to-fender & hood-to-nose hairline seams are raycast directly onto the evaluated Subsurf-2 body!)
    for s in (-1.0, 1.0):
        add_box(f"DoorSeam_F_{s:+.0f}", (s * 0.935, 0.96, 0.548), (0.004, 0.004, 0.64), mat_dark)
        add_box(f"DoorSeam_R_{s:+.0f}", (s * 0.936, -0.32, 0.556), (0.004, 0.004, 0.64), mat_dark)
        add_box(f"Cove_Slot_{s:+.0f}", (s * 0.906, -0.785, 0.658), (0.010, 0.016, 0.175), mat_dark, bevel_w=0.003)
        add_box(f"RockerTrim_{s:+.0f}", (s * 0.902, 0.16, 0.214), (0.014, 1.98, 0.018), mat_chrome, bevel_w=0.004)
    return body


def build_hood_and_trunk(mat_paint, mat_dark):
    objs = []
    # Hood (+1.00 .. +2.38) with subtle gull-wing center power ridge matching nose crease!
    h_ys = [1.00, 1.24, 1.54, 1.84, 2.12, 2.38]
    verts, faces, creases = [], [], {}
    rn = 5
    for y in h_ys:
        w = interp_table(y, HOOD_EDGE_X) - 0.008
        z_edge = interp_table(y, BODY_Z_CROWN) - 0.004
        z_ctr = z_edge + 0.036 + (0.004 if y > 1.7 else 0.0)
        pts = [
            Vector((0.0, y, z_ctr + 0.008)),
            Vector((w * 0.20, y, z_ctr - 0.004)),
            Vector((w * 0.58, y, z_edge + 0.018)),
            Vector((w * 0.96, y, z_edge + 0.002)),
            Vector((w, y, z_edge - 0.024)),
        ]
        verts.extend([tuple(p) for p in pts])
    for i in range(len(h_ys) - 1):
        b0, b1 = i * rn, (i + 1) * rn
        for j in range(rn - 1):
            faces.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
        creases[(min(b0 + 3, b1 + 3), max(b0 + 3, b1 + 3))] = 0.74
        creases[(min(b0, b1), max(b0, b1))] = 0.58
    hood = create_mesh_obj("Superbird_Hood_Paint", verts, faces, mat_paint, creases=creases)
    add_mirror_subsurf(hood, 2)
    objs.append(hood)
    objs.append(add_box("Superbird_UnderHood_Dark", (0.0, 1.68, 0.81), (1.46, 1.38, 0.05), mat_dark))

    # Recessed cowl louver vent slats directly ahead of the windshield!
    for side in (-1.0, 1.0):
        for k in range(11):
            vx = side * (0.07 + k * 0.044)
            objs.append(add_box(f"CowlLouver_{side:+.0f}_{k}", (vx, 1.06, 0.916), (0.026, 0.048, 0.008), mat_dark, rot_euler=(math.radians(8), 0, 0)))

    # Trunk lid (-1.45 .. -2.37)
    t_ys = [-2.37, -2.18, -1.94, -1.68, -1.45]
    verts, faces, creases = [], [], {}
    for y in t_ys:
        w = interp_table(y, HOOD_EDGE_X) - 0.008
        z_edge = interp_table(y, BODY_Z_CROWN) - 0.006
        z_ctr = z_edge + 0.022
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
        creases[(min(b0 + 3, b1 + 3), max(b0 + 3, b1 + 3))] = 0.74
    trunk = create_mesh_obj("Superbird_Trunk_Paint", verts, faces, mat_paint, creases=creases)
    add_mirror_subsurf(trunk, 2)
    objs.append(trunk)
    objs.append(add_box("Superbird_Trunk_Pan_Dark", (0.0, -1.92, 0.70), (1.66, 0.96, 0.24), mat_dark))
    return objs


def build_vinyl_roof_and_greenhouse(mat_vinyl, mat_glass, mat_chrome, mat_dark):
    """Authentic 1970 hardtop swept teardrop quarter window + black cobra-grain vinyl C-pillar sail plug!"""
    objs = []
    # Roof dome + sloped C-pillar sail panel tucked EXACTLY behind the swept teardrop quarter-window chrome!
    r_info = [
        # (y, x_drip, z_drip, x_belt, z_belt, z_crown)
        (-1.54, 0.856, 0.942, 0.876, 0.922, 0.955),
        (-1.32, 0.822, 1.008, 0.884, 0.922, 1.032),
        (-1.04, 0.782, 1.124, 0.862, 0.930, 1.158),
        (-0.84, 0.752, 1.202, 0.798, 1.080, 1.242),  # stays strictly BEHIND chrome teardrop arc!
        (-0.62, 0.722, 1.280, 0.746, 1.220, 1.320),
        (-0.42, 0.700, 1.320, 0.706, 1.310, 1.358),
        (-0.18, 0.686, 1.334, 0.686, 1.334, 1.374),
        (0.12,  0.682, 1.328, 0.682, 1.328, 1.368),
        (0.38,  0.680, 1.316, 0.680, 1.316, 1.352),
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
            if j == 3 and r_info[i + 1][0] > -0.41:
                continue
            faces.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
        creases[(min(b0 + 3, b1 + 3), max(b0 + 3, b1 + 3))] = 0.76
        if i <= 4:
            creases[(min(b0 + 4, b1 + 4), max(b0 + 4, b1 + 4))] = 0.84

    roof = create_mesh_obj("Superbird_Vinyl_Roof", verts, faces, mat_vinyl, creases=creases)
    me = roof.data
    uvl = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uvl.data[li].uv = (co.x * 0.75 + co.z * 0.25, co.y * 0.75)
    add_mirror_subsurf(roof, 2)
    objs.append(roof)

    # Flush recessed fastback tunnel-back rear window glass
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

    # Authentic swept teardrop side door + quarter glass pane matching ref_superbird_side!
    for side in (-1.0, 1.0):
        sv = [
            (side * 0.822, 0.90, 0.892),   # 0 front lower
            (side * 0.835, 0.16, 0.904),   # 1 door mid lower
            (side * 0.846, -0.44, 0.914),  # 2 quarter mid lower
            (side * 0.850, -0.94, 0.930),  # 3 teardrop rear point!
            (side * 0.692, 0.48, 1.300),   # 4 front upper
            (side * 0.688, 0.10, 1.324),   # 5 mid upper
            (side * 0.706, -0.42, 1.306),  # 6 sweeping upper curve
            (side * 0.768, -0.72, 1.158),  # 7 curving down into teardrop tip
        ]
        sf = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6)]
        objs.append(create_mesh_obj(f"Superbird_Glass_Side_{'R' if side > 0 else 'L'}", sv, sf, mat_glass))

    # Continuous sculpted bright chrome greenhouse moldings matching swept teardrop profile!
    for s in (-1.0, 1.0):
        objs.append(add_tube(f"Chrome_APillar_{s:+.0f}", [
            (s * 0.790, 0.96, 0.892), (s * 0.736, 0.71, 1.115),
            (s * 0.680, 0.46, 1.304), (s * 0.684, 0.08, 1.334),
            (s * 0.706, -0.42, 1.312), (s * 0.742, -0.62, 1.224),
            (s * 0.792, -0.82, 1.092), (s * 0.854, -1.00, 0.936),
        ], 0.015, mat_chrome))
        objs.append(add_tube(f"Chrome_BeltWin_{s:+.0f}", [
            (s * 0.838, 0.96, 0.892), (s * 0.848, 0.16, 0.905),
            (s * 0.858, -0.48, 0.916), (s * 0.860, -0.88, 0.922),
            (s * 0.854, -1.00, 0.936),
        ], 0.011, mat_chrome))
        objs.append(add_tube(f"Chrome_VentPost_{s:+.0f}", [(s * 0.826, 0.62, 0.898), (s * 0.700, 0.48, 1.300)], 0.009, mat_chrome))
        objs.append(add_tube(f"Chrome_QtrPost_{s:+.0f}", [(s * 0.842, -0.24, 0.912), (s * 0.696, -0.24, 1.326)], 0.009, mat_chrome))
        objs.append(add_tube(f"Chrome_VinylSeam_{s:+.0f}", [
            (s * 0.856, -0.98, 0.936), (s * 0.875, -1.16, 0.928), (s * 0.860, -1.54, 0.938)
        ], 0.010, mat_chrome))
        objs.append(add_tube(f"Chrome_RearWinSide_{s:+.0f}", [
            (s * 0.628, -1.46, 0.976), (s * 0.600, -0.96, 1.184), (s * 0.564, -0.48, 1.350)
        ], 0.012, mat_chrome))

    objs.append(add_tube("Chrome_WSTop", [(-0.680, 0.46, 1.306), (-0.34, 0.48, 1.328), (0.0, 0.488, 1.335), (0.34, 0.48, 1.328), (0.680, 0.46, 1.306)], 0.013, mat_chrome))
    objs.append(add_tube("Chrome_WSBot", [(-0.790, 0.96, 0.892), (-0.38, 1.00, 0.912), (0.0, 1.015, 0.920), (0.38, 1.00, 0.912), (0.790, 0.96, 0.892)], 0.013, mat_chrome))
    objs.append(add_tube("Chrome_RWTop", [(-0.564, -0.48, 1.350), (0.0, -0.48, 1.368), (0.564, -0.48, 1.350)], 0.012, mat_chrome))
    objs.append(add_tube("Chrome_RWBot", [(-0.628, -1.46, 0.976), (0.0, -1.46, 0.992), (0.628, -1.46, 0.976)], 0.012, mat_chrome))
    objs.append(add_box("Superbird_Headliner_Dark", (0.0, -0.05, 1.305), (1.28, 0.86, 0.03), mat_dark))
    return objs


def build_aero_wing(mat_paint, mat_decal, mat_chrome):
    """Iconic 24-in swept-back rear wing (~53 deg rake, inward camber lean, flared bolted pedestals, NACA blade)."""
    objs = []

    def airfoil_pt(t, chord, thick, y_lead, z_mid, aoa_deg=-3.2):
        yt = 5.0 * thick * (0.2969 * math.sqrt(max(0.0, t)) - 0.1260 * t - 0.3516 * t**2 + 0.2843 * t**3 - 0.1015 * t**4)
        yc = 0.016 * math.sin(math.pi * t)
        dy_loc = (0.5 - t) * chord
        dz_loc = (yc + yt) * chord
        a = math.radians(aoa_deg)
        return (y_lead - chord * 0.5 + dy_loc * math.cos(a) - dz_loc * math.sin(a),
                z_mid + dy_loc * math.sin(a) + dz_loc * math.cos(a))

    blade_xs = [-0.752, -0.50, -0.25, 0.0, 0.25, 0.50, 0.752]
    n_af = 24
    verts, faces = [], []
    for x in blade_xs:
        for k in range(n_af):
            ang = math.tau * (k / n_af)
            t = 0.5 * (1.0 - math.cos(ang))
            sign = 1.0 if k < n_af // 2 else -1.0
            yc_p, zc_p = airfoil_pt(t, 0.36, 0.115 * sign, -2.18, 1.540, -3.2)
            verts.append((x, yc_p, zc_p))
    for i in range(len(blade_xs) - 1):
        b0, b1 = i * n_af, (i + 1) * n_af
        for k in range(n_af):
            kn = (k + 1) % n_af
            faces.append((b0 + k, b1 + k, b1 + kn, b0 + kn))
    objs.append(create_mesh_obj("Superbird_Wing_Blade", verts, faces, mat_paint))

    for side in (-1.0, 1.0):
        sv, sf = [], []
        # Swept-back ~53 deg leading edge + slight inward camber lean matching ref_superbird_side & ref_superbird_front!
        levels = [
            (0.865, side * 0.858, -1.48, -2.28, 0.056),  # flared bolted pedestal foot
            (0.925, side * 0.848, -1.56, -2.30, 0.046),
            (1.09,  side * 0.822, -1.76, -2.37, 0.040),
            (1.28,  side * 0.790, -1.97, -2.44, 0.036),
            (1.46,  side * 0.760, -2.12, -2.50, 0.034),
            (1.562, side * 0.742, -2.17, -2.52, 0.032),
        ]
        n_p = 18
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
        sv.append((side * 0.742, -2.345, 1.568))
        for k in range(n_p):
            sf.append((top_b + k, top_b + ((k + 1) % n_p), top_c))
        objs.append(create_mesh_obj(f"Superbird_Wing_Strut_{'R' if side > 0 else 'L'}", sv, sf, mat_paint))

        # Flanged mounting collar bolts on rear quarter deck
        for by in (-1.58, -1.82, -2.06, -2.22):
            objs.append(add_cyl(f"WingBolt_{side:+.0f}_{by:.2f}", (side * 0.902, by, 0.906), 0.008, 0.014, mat_chrome, rot_euler=(0, math.radians(side * 25), 0), verts=10))

        # Outward-reading upright circular Road Runner Superbird decal plaque
        if side < 0:
            dc_verts = [
                (side * 0.868, -1.86, 1.03),
                (side * 0.868, -2.20, 1.03),
                (side * 0.818, -2.39, 1.37),
                (side * 0.818, -2.05, 1.37),
            ]
        else:
            dc_verts = [
                (side * 0.868, -2.20, 1.03),
                (side * 0.868, -1.86, 1.03),
                (side * 0.818, -2.05, 1.37),
                (side * 0.818, -2.39, 1.37),
            ]
        decal = create_mesh_obj(f"Superbird_Wing_Decal_{'R' if side > 0 else 'L'}", dc_verts, [(0, 1, 2, 3)], mat_decal, smooth=False)
        uvl = decal.data.uv_layers.new(name="UVMap")
        for li, uv in zip(decal.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]):
            uvl.data[li].uv = uv
        objs.append(decal)
    return objs


def _raycast_top(obj_eval, x, y, fallback_z):
    """Raycast straight down onto the REAL evaluated Subsurf-2 surface for 0.0005m flush hardware seating!"""
    hit, loc, norm, _ = obj_eval.ray_cast(Vector((x, y, 2.2)), Vector((0.0, 0.0, -1.0)))
    if hit and loc.z > 0.35:
        return loc.z, norm.normalized()
    return fallback_z, Vector((0.0, 0.0, 1.0))


def _raycast_side(obj_eval, side, y, z):
    """Raycast horizontally from outside toward centerline onto REAL evaluated Subsurf-2 side skin!"""
    hit, loc, norm, _ = obj_eval.ray_cast(Vector((side * 1.5, y, z)), Vector((-side, 0.0, 0.0)))
    if hit:
        return loc
    return None


def _rounded_rect_loop(x_in, x_out, y_back, y_front, r_corner=0.024, n_arc=5):
    """Closed 2D loop (|x|, y) with softly rounded outer front/rear corners matching 1970 Superbird headlight doors!"""
    pts = []
    # Top-left (inner back) -> Top-right (outer back)
    pts.append((x_in, y_back))
    pts.append((x_out - r_corner * 0.5, y_back))
    for k in range(n_arc + 1):
        a = -math.pi * 0.5 + (math.pi * 0.5) * (k / n_arc)
        pts.append((x_out - r_corner * 0.5 + math.cos(a) * r_corner * 0.5, y_back + r_corner * 0.5 + math.sin(a) * r_corner * 0.5))
    # Outer edge curving forward to rounded front-outer corner
    for k in range(n_arc + 1):
        a = (math.pi * 0.5) * (k / n_arc)
        pts.append((x_out - r_corner + math.cos(a) * r_corner, y_front - r_corner + math.sin(a) * r_corner))
    # Front-inner sharp-ish corner
    pts.append((x_in + 0.010, y_front))
    pts.append((x_in, y_front - 0.010))
    pts.append((x_in, y_back))
    return pts


def build_front_nose_details(mats, body_obj):
    """V4 CONCOURS SOLID WRAPAROUND NOSE:
       - Watertight Petty-Blue painted lower valance wrapping cleanly DOWN & AROUND the recessed trapezoid intake!
       - Raycast-flush pop-up headlight door hairline groove (zero raised lid / double reflection!).
       - Recessed chrome trapezoid bezel, dense radiator fin core, 6 thin 3D chrome slats, fluted amber/clear turn lamps.
       - Tightly bolted satin-black chin spoiler + dark under-nose belly pan (zero floating gaps or see-through air!).
       - Raycast-seated hood pins/lanyards, contour-hugging nose-to-fender hairline seam, crisp louvered fender scoops.
    """
    objs = []
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    body_eval = body_obj.evaluated_get(deps)

    # 1. SOLID PAINTED PETTY-BLUE LOWER NOSE WRAPAROUND VALANCE (encloses intake mouth seamlessly!)
    # Sculpted profile curving from the nose beak underside (y=3.14, z=0.470) down around the trapezoid mouth to chin (y=3.02, z=0.312)
    # and wrapping backward along BOTH cheeks tightly into the lower front wheel arch!
    def build_lower_valance():
        # Front solid lower chin bar (underneath the intake mouth: z = 0.308 .. 0.354, x = -0.60 .. +0.60)
        cb_v, cb_f = [], []
        xs_c = [-0.62, -0.48, -0.32, -0.16, 0.0, 0.16, 0.32, 0.48, 0.62]
        # Cross-section: (dy_from_front, z) looping under-chin -> front-bottom -> front-top -> back-top lip
        prof_c = [(-0.22, 0.312), (-0.06, 0.306), (0.00, 0.314), (0.022, 0.334), (0.020, 0.354), (-0.12, 0.354)]
        for x in xs_c:
            # Slight graceful wrap-back curve at outer corners matching Superbird nose planform!
            y_cur = 3.072 - 0.11 * (abs(x) / 0.62) ** 2.2
            for dy, zz in prof_c:
                cb_v.append((x, y_cur + dy, zz))
        pn = len(prof_c)
        for i in range(len(xs_c) - 1):
            b0, b1 = i * pn, (i + 1) * pn
            for j in range(pn - 1):
                cb_f.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
        chin_bar = create_mesh_obj("Superbird_Nose_LowerChin", cb_v, cb_f, mats["paint"])
        set_normals_outward(chin_bar)
        ms = chin_bar.modifiers.new("Subsurf", "SUBSURF")
        ms.levels = 2; ms.render_levels = 2
        objs.append(chin_bar)

        # Solid painted Petty-Blue upper mouth brow connecting cleanly UP into the nose cone underside (z = 0.446 .. 0.518)
        ub_v, ub_f = [], []
        xs_u = [-0.68, -0.52, -0.34, -0.16, 0.0, 0.16, 0.34, 0.52, 0.68]
        prof_u = [(-0.14, 0.444), (0.015, 0.446), (0.036, 0.466), (0.040, 0.496), (-0.04, 0.518)]
        for x in xs_u:
            y_cur = 3.100 - 0.11 * (abs(x) / 0.68) ** 2.2
            for dy, zz in prof_u:
                ub_v.append((x, y_cur + dy, zz))
        pnu = len(prof_u)
        for i in range(len(xs_u) - 1):
            b0, b1 = i * pnu, (i + 1) * pnu
            for j in range(pnu - 1):
                ub_f.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
        up_brow = create_mesh_obj("Superbird_Nose_UpperBrow", ub_v, ub_f, mats["paint"])
        set_normals_outward(up_brow)
        msu = up_brow.modifiers.new("Subsurf", "SUBSURF")
        msu.levels = 2; msu.render_levels = 2
        objs.append(up_brow)

        # Left & Right solid painted cheek surrounds: flat-creased outer wall flush with body cheek,
        # ending cleanly ahead of front wheel arch (zero sausage bulge or arch protrusion!)
        for s in (-1.0, 1.0):
            ys_ck = [3.076, 2.98, 2.82, 2.60, 2.38, 2.16]
            ck_v, ck_f = [], []
            for idx, yc in enumerate(ys_ck):
                t_b = idx / (len(ys_ck) - 1)
                x_in = 0.505 + 0.045 * t_b
                x_out = min(interp_table(yc, BODY_W_MAX) - 0.022, 0.855)
                if idx == 0:
                    x_out = 0.655
                z_lo = 0.312 - 0.032 * t_b
                z_hi = 0.468 - 0.022 * t_b
                # 4-point sharp-creased cheek box wrapping smoothly into the upper nose underside
                ring = [
                    (s * x_in, yc, z_hi),
                    (s * x_out, yc - (0.045 if idx == 0 else 0.0), z_hi - 0.008),
                    (s * x_out, yc - (0.045 if idx == 0 else 0.0) - 0.015, z_lo + 0.006),
                    (s * x_in, yc - 0.015, z_lo),
                ]
                ck_v.extend(ring)
            for i in range(len(ys_ck) - 1):
                b0, b1 = i * 4, (i + 1) * 4
                for j in range(3):
                    if s > 0:
                        ck_f.append((b0 + j, b0 + j + 1, b1 + j + 1, b1 + j))
                    else:
                        ck_f.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
            # Flat closed front face wrapping right up to the chrome bezel outer edge
            ck_f.append((0, 3, 2, 1) if s > 0 else (0, 1, 2, 3))
            creases_ck = {}
            for i in range(len(ys_ck) - 1):
                b0, b1 = i * 4, (i + 1) * 4
                for j_cr in (0, 1, 2, 3):
                    creases_ck[(min(b0 + j_cr, b1 + j_cr), max(b0 + j_cr, b1 + j_cr))] = 0.65
            # Keep front outer rim crisp!
            for j_cr in range(4):
                jn = (j_cr + 1) % 4
                creases_ck[(min(j_cr, jn), max(j_cr, jn))] = 0.72
            ck = create_mesh_obj(f"Superbird_Nose_Cheek_{'R' if s > 0 else 'L'}", ck_v, ck_f, mats["paint"], creases=creases_ck)
            set_normals_outward(ck)
            msc = ck.modifiers.new("Subsurf", "SUBSURF")
            msc.levels = 1; msc.render_levels = 1
            objs.append(ck)

        # Solid matte-black inner intake tunnel box + tucked under-nose belly pan (NO protruding flat shelf!)
        objs.append(add_box("Superbird_Nose_IntakeRecess", (0.0, 2.94, 0.398), (1.08, 0.14, 0.105), mats["seam_dark"]))
        objs.append(add_box("Superbird_Nose_BellyPan", (0.0, 2.48, 0.312), (1.28, 0.88, 0.032), mats["seam_dark"]))

    build_lower_valance()

    # 2. Black horizontal rubber bumper guard strip hugging FLUSH against upper chrome bezel lip!
    objs.append(add_box("Superbird_Nose_RubberLip", (0.0, 3.092, 0.454), (1.12, 0.036, 0.020),
                        mats["rubber_trim"], rot_euler=(math.radians(5), 0, 0), bevel_w=0.006, bevel_seg=3))

    # 3. Continuous sculpted trapezoidal bright chrome grille bezel with SOFT ROUNDED OUTER CORNERS!
    bz_pts = [
        (-0.545, 3.076, 0.442), (-0.540, 3.080, 0.446), (0.540, 3.080, 0.446), (0.545, 3.076, 0.442),
        (0.515, 3.072, 0.362), (0.495, 3.070, 0.354), (-0.495, 3.070, 0.354), (-0.515, 3.072, 0.362),
        (-0.545, 3.076, 0.442),
    ]
    objs.append(add_tube("Intake_ChromeBezel", bz_pts, 0.0085, mats["chrome"], res=5))

    # Dense finned aluminum radiator core backing plate seated deep inside intake tunnel
    gv = [(-0.375, 3.025, 0.356), (0.375, 3.025, 0.356), (0.375, 3.032, 0.440), (-0.375, 3.032, 0.440)]
    g_obj = create_mesh_obj("Superbird_Nose_GrilleFace", gv, [(0, 1, 2, 3)], mats["nose_grille"], smooth=False)
    uvg = g_obj.data.uv_layers.new(name="UVMap")
    for li, uv in zip(g_obj.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        uvg.data[li].uv = uv
    objs.append(g_obj)

    # 6 razor-sharp 3D horizontal bright chrome grille slats + twin vertical divider mullions
    for sz in (0.366, 0.380, 0.394, 0.408, 0.422, 0.436):
        objs.append(add_box(f"Grille_Slat_{sz:.3f}", (0.0, 3.068, sz), (0.715, 0.032, 0.0042), mats["chrome"], bevel_w=0.001))
    for s in (-1.0, 1.0):
        objs.append(add_box(f"Grille_Mullion_{s:+.0f}", (s * 0.358, 3.072, 0.400), (0.014, 0.036, 0.090), mats["chrome"], bevel_w=0.002))
        # Recessed fluted amber/clear glass parking & turn signal lamps with custom PBR lens texture!
        objs.append(add_box(f"Front_TurnHousing_{s:+.0f}", (s * 0.444, 3.050, 0.400), (0.155, 0.030, 0.080), mats["seam_dark"], bevel_w=0.006))
        x_a, x_b = sorted([s * 0.370, s * 0.508])
        lv = [(x_a, 3.072, 0.362), (x_b, 3.072, 0.362), (x_b, 3.075, 0.438), (x_a, 3.075, 0.438)]
        l_obj = create_mesh_obj(f"Front_TurnLens_{s:+.0f}", lv, [(0, 1, 2, 3)], mats["headlight_lens"], smooth=False)
        uvl = l_obj.data.uv_layers.new(name="UVMap")
        for li, uv in zip(l_obj.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]):
            uvl.data[li].uv = uv
        objs.append(l_obj)

    # 4. Sleek tucked flat satin-black chin spoiler sitting directly underneath solid blue chin bar!
    objs.append(add_box("Superbird_Chin_Spoiler", (0.0, 2.995, 0.292), (1.02, 0.028, 0.056),
                        mats["scoop_black"], rot_euler=(math.radians(-26), 0, 0), bevel_w=0.004))
    for bx in (-0.40, -0.14, 0.14, 0.40):
        objs.append(add_box(f"ChinBracket_{bx:+.2f}", (bx, 2.955, 0.314), (0.016, 0.075, 0.032), mats["steel_under"]))

    # Subtle front suspension / sway bar silhouette tucked under chin
    objs.append(add_cyl("Front_SwayBar", (0.0, 1.98, 0.228), 0.016, 1.24, mats["steel_under"], rot_euler=(0, math.pi * 0.5, 0), verts=14))
    for s in (-1.0, 1.0):
        objs.append(add_box(f"Front_LowerArm_{s:+.0f}", (s * 0.44, 1.63, 0.222), (0.48, 0.085, 0.044), mats["steel_under"]))

    # 5. FLUSH RAYCAST-CONTOURED POP-UP HEADLIGHT DOOR HAIRLINE SEAM GROOVES (zero raised lid / double highlight!)
    for s in (-1.0, 1.0):
        loop_2d = _rounded_rect_loop(0.305, 0.655, 2.695, 2.968, r_corner=0.028, n_arc=6)
        seam_pts = []
        for xa, yy in loop_2d:
            zz, nm = _raycast_top(body_eval, s * xa, yy, nose_deck_z(xa, yy))
            seam_pts.append((s * xa, yy, zz + 0.0008))
        objs.append(add_tube(f"Headlight_Seam_{s:+.0f}", seam_pts, 0.0028, mats["seam_dark"], res=4))

    # Crisp circular Road Runner decal raycast-conformed UPRIGHT onto driver-side (-X) headlight door!
    hd_nx, hd_ny = 4, 4
    hd_vs, hd_fs = [], []
    for iy in range(hd_ny):
        yy = 2.775 + (2.895 - 2.775) * (iy / (hd_ny - 1))
        for ix in range(hd_nx):
            xx = -0.415 - (0.535 - 0.415) * (ix / (hd_nx - 1))
            zz, _ = _raycast_top(body_eval, xx, yy, nose_deck_z(abs(xx), yy))
            hd_vs.append((xx, yy, zz + 0.0028))
    for iy in range(hd_ny - 1):
        for ix in range(hd_nx - 1):
            i0 = iy * hd_nx + ix
            hd_fs.append((i0, i0 + 1, i0 + hd_nx + 1, i0 + hd_nx))
    hd_obj = create_mesh_obj("Superbird_Headlight_Decal_L", hd_vs, hd_fs, mats["wing_decal"])
    uvh = hd_obj.data.uv_layers.new(name="UVMap")
    for poly in hd_obj.data.polygons:
        for li in poly.loop_indices:
            vi = hd_obj.data.loops[li].vertex_index
            ix, iy = vi % hd_nx, vi // hd_nx
            # Standing in front facing -Y: x=-0.415 is LEFT (u=0), y=2.775 is TOP (v=1 -> AERO 70 upright!)
            uvh.data[li].uv = (ix / (hd_nx - 1), 1.0 - iy / (hd_ny - 1))
    objs.append(hd_obj)

    # 6. RAYCAST-CONTOURED CONTINUOUS HAIRLINE HOOD-TO-NOSE SEAM & NOSE-TO-FENDER SIDE SEAMS!
    hn_pts = []
    for k in range(29):
        xx = -0.66 + 1.32 * (k / 28.0)
        yy = 2.382
        zz, _ = _raycast_top(body_eval, xx, yy, interp_table(yy, BODY_Z_CROWN))
        hn_pts.append((xx, yy, zz + 0.0028))
    objs.append(add_tube("Superbird_HoodNose_Hairline", hn_pts, 0.0022, mats["seam_dark"], res=3))

    for s in (-1.0, 1.0):
        nf_pts = []
        for k in range(9):
            zz = 0.44 + (0.81 - 0.44) * (k / 8.0)
            hit_p = _raycast_side(body_eval, s, 2.345, zz)
            if hit_p is not None:
                nf_pts.append((hit_p.x + s * 0.0008, hit_p.y, hit_p.z))
        if len(nf_pts) >= 2:
            objs.append(add_tube(f"NoseSeam_S_{s:+.0f}", nf_pts, 0.0020, mats["seam_dark"], res=3))

    # 7. Chrome hood hold-down pins + braided steel lanyards draped flush onto REAL hood surface!
    for s in (-1.0, 1.0):
        px, py = s * 0.54, 2.26
        pz, _ = _raycast_top(body_eval, px, py, 0.878)
        pz += 0.010
        objs.append(add_cyl(f"HoodPin_Plate_{s:+.0f}", (px, py, pz), 0.036, 0.006, mats["chrome"], verts=28))
        objs.append(add_cyl(f"HoodPin_Post_{s:+.0f}", (px, py, pz + 0.018), 0.007, 0.034, mats["chrome"], verts=16))
        objs.append(add_cyl(f"HoodPin_Clip_{s:+.0f}", (px, py + 0.010, pz + 0.024), 0.013, 0.004, mats["chrome"], rot_euler=(math.pi * 0.5, 0, 0), verts=16))
        lan_pts = [(px + s * 0.012, py + 0.012, pz + 0.022)]
        for dx, dy in [(s * 0.044, 0.055), (s * 0.022, 0.115), (-s * 0.012, 0.145)]:
            lz, _ = _raycast_top(body_eval, px + dx, py + dy, pz - 0.02)
            lan_pts.append((px + dx, py + dy, lz + 0.010))
        objs.append(add_tube(f"HoodPin_Lanyard_{s:+.0f}", lan_pts, 0.0026, mats["chrome"], res=3))

    # 8. Crisp prouder teardrop front fender-top air extractor scoops w/ 5 angled matte-black louvers!
    for s in (-1.0, 1.0):
        sv = [
            (s * 0.690, 1.49, 0.892), (s * 0.860, 1.49, 0.880),
            (s * 0.698, 1.69, 0.902), (s * 0.852, 1.69, 0.890),
            (s * 0.716, 2.02, 0.884), (s * 0.834, 2.02, 0.872),
            (s * 0.700, 1.49, 0.978), (s * 0.850, 1.49, 0.968),
            (s * 0.710, 1.71, 0.974), (s * 0.840, 1.71, 0.964),
            (s * 0.728, 2.02, 0.898), (s * 0.822, 2.02, 0.888),
        ]
        sf = [(0, 2, 8, 6), (2, 4, 10, 8), (1, 7, 9, 3), (3, 9, 11, 5), (6, 8, 9, 7), (8, 10, 11, 9), (4, 5, 11, 10)]
        sc_obj = create_mesh_obj(f"Superbird_FenderScoop_{'R' if s > 0 else 'L'}", sv, sf, mats["scoop_black"])
        ms = sc_obj.modifiers.new("Subsurf", "SUBSURF")
        ms.levels = 2; ms.render_levels = 2
        objs.append(sc_obj)
        objs.append(add_box(f"Scoop_Vent_{s:+.0f}", (s * 0.775, 1.505, 0.930), (0.128, 0.024, 0.068), mats["seam_dark"]))
        for lk in range(5):
            lz = 0.904 + lk * 0.013
            objs.append(add_box(f"Scoop_Louver_{s:+.0f}_{lk}", (s * 0.775, 1.502, lz), (0.124, 0.018, 0.0038), mats["scoop_black"], rot_euler=(math.radians(24), 0, 0)))
    return objs


def build_3d_plymouth_letters(mat_chrome):
    """Real 3D beveled raised chrome P L Y M O U T H lettering on the rear tail panel (faces -Y, reads L->R from behind!)."""
    bpy.ops.object.text_add(location=(0.0, -2.415, 0.688), rotation=(math.pi * 0.5, 0.0, 0.0))
    txt_obj = bpy.context.active_object
    txt_obj.name = "Superbird_Rear3D_PLYMOUTH"
    td = txt_obj.data
    td.body = "PLYMOUTH"
    td.align_x = "CENTER"
    td.align_y = "CENTER"
    td.size = 0.044
    td.space_character = 1.62
    td.extrude = 0.0055
    td.bevel_depth = 0.0016
    td.bevel_resolution = 2
    td.resolution_u = 4
    bpy.ops.object.select_all(action="DESELECT")
    txt_obj.select_set(True)
    bpy.context.view_layer.objects.active = txt_obj
    bpy.ops.object.convert(target="MESH")
    txt_obj.data.materials.append(mat_chrome)
    smooth_all(txt_obj)
    return txt_obj


def build_rear_tail_and_bumper(mats):
    objs = []
    # Rear body closing bulkhead tucked inside Petty Blue rear quarters
    objs.append(add_box("Superbird_RearBulkhead", (0.0, -2.350, 0.665), (1.72, 0.09, 0.36), mats["paint"], bevel_w=0.018))
    # Continuous sculpted chrome perimeter bezel molding framing recessed black tail panel
    bezel_pts = [
        (-0.79, -2.404, 0.786), (0.79, -2.404, 0.786),
        (0.79, -2.404, 0.592), (-0.79, -2.404, 0.592),
        (-0.79, -2.404, 0.786),
    ]
    objs.append(add_tube("TailPanel_ChromeRing", bezel_pts, 0.012, mats["chrome"], res=4))

    # Brushed satin-black recessed tail panel (clean surface; real 3D chrome letters mount on top!)
    tv = [(-0.78, -2.406, 0.596), (0.78, -2.406, 0.596), (0.78, -2.406, 0.782), (-0.78, -2.406, 0.782)]
    tp = create_mesh_obj("Superbird_Tail_Panel", tv, [(0, 1, 2, 3)], mats["tail_panel"], smooth=False)
    uvt = tp.data.uv_layers.new(name="UVMap")
    for li, uv in zip(tp.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        uvt.data[li].uv = uv
    objs.append(tp)

    # Real 3D raised chrome PLYMOUTH letters + centered trunk keyhole lock cylinder!
    objs.append(build_3d_plymouth_letters(mats["chrome"]))
    objs.append(add_cyl("Trunk_Keyhole_Bezel", (0.0, -2.410, 0.746), 0.014, 0.014, mats["chrome"], rot_euler=(math.pi * 0.5, 0, 0), verts=20))
    objs.append(add_cyl("Trunk_Keyhole_Core", (0.0, -2.416, 0.746), 0.008, 0.008, mats["seam_dark"], rot_euler=(math.pi * 0.5, 0, 0), verts=16))

    # Sculpted 3D dual-segment fluted ruby taillights w/ raised outer chrome bezels!
    for s in (-1.0, 1.0):
        x0, x1 = sorted([s * 0.415, s * 0.755])
        cx_t = 0.5 * (x0 + x1)
        # Raised outer bezel ring framing each taillight housing
        objs.append(add_tube(f"Taillight_Bezel_{s:+.0f}", [
            (x0, -2.412, 0.752), (x1, -2.412, 0.752),
            (x1, -2.412, 0.624), (x0, -2.412, 0.624),
            (x0, -2.412, 0.752),
        ], 0.007, mats["chrome"], res=3))
        lv = [(x0, -2.412, 0.628), (x1, -2.412, 0.628), (x1, -2.412, 0.748), (x0, -2.412, 0.748)]
        tl = create_mesh_obj(f"Superbird_Taillight_{'R' if s > 0 else 'L'}", lv, [(0, 1, 2, 3)], mats["taillight"], smooth=False)
        uvl = tl.data.uv_layers.new(name="UVMap")
        uvs = [(0, 0), (1, 0), (1, 1), (0, 1)] if s > 0 else [(1, 0), (0, 0), (0, 1), (1, 1)]
        for li, uv in zip(tl.data.polygons[0].loop_indices, uvs):
            uvl.data[li].uv = uv
        objs.append(tl)

    # Full-width sculpted wraparound mirror-chrome rear bumper + plate pocket + reverse lights + bolts
    objs.append(add_box("Superbird_RearBumper_L", (-0.54, -2.418, 0.445), (0.68, 0.135, 0.175), mats["chrome"], bevel_w=0.026, bevel_seg=3))
    objs.append(add_box("Superbird_RearBumper_R", (0.54, -2.418, 0.445), (0.68, 0.135, 0.175), mats["chrome"], bevel_w=0.026, bevel_seg=3))
    objs.append(add_box("Superbird_RearBumper_TopBar", (0.0, -2.422, 0.508), (1.76, 0.140, 0.056), mats["chrome"], bevel_w=0.020, bevel_seg=3))
    objs.append(add_box("Superbird_RearBumper_BotBar", (0.0, -2.416, 0.376), (1.76, 0.125, 0.044), mats["chrome"], bevel_w=0.016, bevel_seg=3))
    for s in (-1.0, 1.0):
        objs.append(add_box(f"RearBumper_Side_{s:+.0f}", (s * 0.858, -2.30, 0.445), (0.075, 0.26, 0.172), mats["chrome"], bevel_w=0.022, bevel_seg=3))
        objs.append(add_cyl(f"RearReverse_Bezel_{s:+.0f}", (s * 0.252, -2.474, 0.445), 0.046, 0.028, mats["chrome"], rot_euler=(math.pi * 0.5, 0, 0), verts=28))
        objs.append(add_cyl(f"RearReverse_Lens_{s:+.0f}", (s * 0.252, -2.486, 0.445), 0.033, 0.016, mats["reverse_lens"], rot_euler=(math.pi * 0.5, 0, 0), verts=28))

    objs.append(add_box("RearPlate_Pocket", (0.0, -2.410, 0.442), (0.36, 0.04, 0.18), mats["seam_dark"]))
    pv = [(-0.155, -2.438, 0.382), (0.155, -2.438, 0.382), (0.155, -2.438, 0.512), (-0.155, -2.438, 0.512)]
    pl = create_mesh_obj("Superbird_Plate_Rear", pv, [(0, 1, 2, 3)], mats["plate"], smooth=False)
    uvp = pl.data.uv_layers.new(name="UVMap")
    for li, uv in zip(pl.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        uvp.data[li].uv = uv
    objs.append(pl)
    for bx, by in [(-0.125, 0.494), (0.125, 0.494), (-0.125, 0.398), (0.125, 0.398)]:
        objs.append(add_cyl(f"PlateBolt_{bx:+.2f}_{by:.2f}", (bx, -2.441, by), 0.005, 0.006, mats["chrome"], rot_euler=(math.pi * 0.5, 0, 0), verts=8))

    # Tucked sleek dual chrome exhaust tips hugging tightly underneath bumper corners + connected underbody
    for s in (-1.0, 1.0):
        ex_x = s * 0.46
        objs.append(add_box(f"Exhaust_Tip_{s:+.0f}", (ex_x, -2.34, 0.288), (0.106, 0.28, 0.048), mats["chrome"], bevel_w=0.015, bevel_seg=3))
        objs.append(add_box(f"Exhaust_Bore_{s:+.0f}", (ex_x, -2.476, 0.288), (0.088, 0.025, 0.032), mats["exhaust_soot"], bevel_w=0.009))
        objs.append(add_cyl(f"Exhaust_Pipe_{s:+.0f}", (ex_x * 0.85, -1.92, 0.286), 0.030, 0.72, mats["steel_under"], rot_euler=(math.pi * 0.5, 0, 0), verts=16))
        objs.append(add_box(f"Muffler_{s:+.0f}", (ex_x * 0.72, -1.62, 0.278), (0.20, 0.48, 0.10), mats["steel_under"], bevel_w=0.018))
    objs.append(add_cyl("Rear_AxleTube", (0.0, Y_REAR, 0.29), 0.044, 1.38, mats["steel_under"], rot_euler=(0, math.pi * 0.5, 0), verts=18))
    objs.append(add_cyl("Rear_Diff", (0.0, Y_REAR, 0.29), 0.135, 0.22, mats["steel_under"], rot_euler=(math.pi * 0.5, 0, 0), verts=24))
    return objs


def build_trim_and_decals(mats):
    objs = []
    # White factory 'Plymouth' rear quarter decals sized & placed cleanly matching ref_superbird_side!
    for s in (-1.0, 1.0):
        y_cols = [-1.52, -1.73, -1.94, -2.16] if s < 0 else [-2.16, -1.94, -1.73, -1.52]
        dv, df = [], []
        for idx, yc in enumerate(y_cols):
            xw = s * (interp_table(yc, BODY_W_MAX) + 0.016)
            zb = interp_table(yc, BODY_Z_BELT) - 0.315
            zt = interp_table(yc, BODY_Z_BELT) - 0.125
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

        # Chrome-bezel side markers, sculpted door handles/locks, bullet/round chrome mirrors
        objs.append(add_box(f"Marker_F_Bezel_{s:+.0f}", (s * 0.948, 2.16, 0.44), (0.026, 0.145, 0.056), mats["chrome"], bevel_w=0.005))
        objs.append(add_box(f"Marker_F_Lens_{s:+.0f}", (s * 0.957, 2.16, 0.44), (0.016, 0.125, 0.038), mats["side_amber"]))
        objs.append(add_box(f"Marker_R_Bezel_{s:+.0f}", (s * 0.922, -2.14, 0.45), (0.026, 0.140, 0.056), mats["chrome"], bevel_w=0.005))
        objs.append(add_box(f"Marker_R_Lens_{s:+.0f}", (s * 0.932, -2.14, 0.45), (0.016, 0.120, 0.038), mats["side_red"]))
        objs.append(add_box(f"DoorHandle_{s:+.0f}", (s * 0.952, -0.18, 0.805), (0.038, 0.145, 0.026), mats["chrome"], bevel_w=0.006))
        objs.append(add_cyl(f"DoorLock_{s:+.0f}", (s * 0.956, -0.25, 0.768), 0.011, 0.022, mats["chrome"], rot_euler=(0, math.pi * 0.5, 0), verts=18))
        objs.append(add_box(f"Mirror_Stalk_{s:+.0f}", (s * 0.892, 0.50, 0.940), (0.048, 0.044, 0.088), mats["chrome"], rot_euler=(0, -s * 0.36, 0), bevel_w=0.009))
        objs.append(add_cyl(f"Mirror_Head_{s:+.0f}", (s * 0.934, 0.50, 0.992), 0.062, 0.052, mats["chrome"], rot_euler=(math.pi * 0.5, 0, 0), verts=28))
        # Articulated chrome wiper arm + rubber squeegee blade
        wx = s * 0.25 - 0.18
        objs.append(add_cyl(f"Wiper_Pivot_{s:+.0f}", (wx - 0.18, 1.02, 0.916), 0.012, 0.018, mats["chrome"], verts=14))
        objs.append(add_box(f"Wiper_Arm_{s:+.0f}", (wx, 1.005, 0.922), (0.38, 0.012, 0.009), mats["chrome"], rot_euler=(0, 0, math.radians(-8)), bevel_w=0.002))
        objs.append(add_box(f"Wiper_Blade_{s:+.0f}", (wx + 0.04, 0.996, 0.917), (0.42, 0.008, 0.010), mats["rubber_trim"], rot_euler=(0, 0, math.radians(-8))))

    # Telescoping chrome front fender antenna
    objs.append(add_cyl("Antenna_Base", (0.76, 1.18, 0.922), 0.017, 0.022, mats["chrome"], verts=20))
    objs.append(add_cyl("Antenna_Mast", (0.76, 1.18, 1.32), 0.0030, 0.80, mats["chrome"], verts=12))
    objs.append(add_cyl("Antenna_Ball", (0.76, 1.18, 1.72), 0.006, 0.008, mats["chrome"], verts=12))
    return objs


def build_interior(mats):
    objs = []
    objs.append(add_box("Int_FloorPan", (0.0, 0.10, 0.235), (1.76, 2.35, 0.06), mats["steel_under"]))
    objs.append(add_box("Int_Firewall", (0.0, 1.04, 0.62), (1.68, 0.08, 0.66), mats["int_vinyl"]))
    objs.append(add_box("Int_RearBulkhead", (0.0, -1.36, 0.66), (1.64, 0.12, 0.68), mats["int_vinyl"]))
    for s in (-1.0, 1.0):
        objs.append(add_box(f"Int_DoorCard_{s:+.0f}", (s * 0.80, 0.15, 0.62), (0.08, 1.55, 0.56), mats["int_vinyl"]))
        objs.append(add_box(f"Int_Armrest_{s:+.0f}", (s * 0.74, 0.18, 0.61), (0.06, 0.42, 0.055), mats["int_vinyl"], bevel_w=0.014))
        objs.append(add_box(f"Int_Handle_{s:+.0f}", (s * 0.74, 0.36, 0.71), (0.02, 0.09, 0.018), mats["chrome"], bevel_w=0.004))

    objs.append(add_box("Int_Dash", (0.0, 0.82, 0.82), (1.58, 0.42, 0.24), mats["int_vinyl"], bevel_w=0.032))
    # Walnut woodgrain bezel + 5-gauge Rallye cluster
    objs.append(add_box("Int_DashWood", (0.0, 0.608, 0.825), (1.46, 0.018, 0.14), mats["int_wood"], bevel_w=0.005))
    gv = [(-0.62, 0.596, 0.770), (-0.06, 0.596, 0.770), (-0.06, 0.596, 0.888), (-0.62, 0.596, 0.888)]
    gd = create_mesh_obj("Int_Rallye_Gauges", gv, [(0, 1, 2, 3)], mats["int_dash"], smooth=False)
    uvg = gd.data.uv_layers.new(name="UVMap")
    for li, uv in zip(gd.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        uvg.data[li].uv = uv
    objs.append(gd)

    # Center console w/ longitudinal walnut woodgrain top + chrome trim rails
    objs.append(add_box("Int_Console", (0.0, 0.18, 0.45), (0.28, 1.24, 0.24), mats["int_vinyl"], bevel_w=0.018))
    objs.append(add_box("Int_Console_Wood", (0.0, 0.20, 0.576), (0.22, 1.06, 0.016), mats["int_wood"], bevel_w=0.004))
    for s in (-1.0, 1.0):
        objs.append(add_box(f"Int_ConsoleRail_{s:+.0f}", (s * 0.115, 0.20, 0.580), (0.012, 1.07, 0.014), mats["chrome"], bevel_w=0.003))
    # Pleated rubber shifter boot + curved Hurst shaft + woodgrain Pistol-Grip handle
    objs.append(add_cyl("Int_ShifterBoot", (0.0, 0.46, 0.61), 0.058, 0.068, mats["rubber_trim"], verts=20))
    objs.append(add_box("Int_Hurst_Shaft", (0.0, 0.42, 0.74), (0.016, 0.030, 0.26), mats["chrome"], rot_euler=(math.radians(-16), 0, 0), bevel_w=0.004))
    objs.append(add_box("Int_PistolGrip", (0.0, 0.37, 0.86), (0.032, 0.068, 0.11), mats["int_wood"], rot_euler=(math.radians(-28), 0, 0), bevel_w=0.012))

    # High-back pleated black vinyl bucket seats with REAL 3D tuck-and-roll pleat ribs + bolsters!
    for s in (-1.0, 1.0):
        sx = s * 0.41
        objs.append(add_box(f"Int_SeatBase_{s:+.0f}", (sx, 0.08, 0.42), (0.50, 0.54, 0.14), mats["int_vinyl"], bevel_w=0.030))
        objs.append(add_box(f"Int_SeatBack_{s:+.0f}", (sx, -0.18, 0.74), (0.48, 0.13, 0.58), mats["int_vinyl"], rot_euler=(math.radians(-16), 0, 0), bevel_w=0.032))
        objs.append(add_box(f"Int_Headrest_{s:+.0f}", (sx, -0.26, 1.06), (0.24, 0.10, 0.15), mats["int_vinyl"], rot_euler=(math.radians(-12), 0, 0), bevel_w=0.025))
        for pk in range(6):
            # 3D seat cushion ribs
            objs.append(add_cyl(f"SeatRibB_{s:+.0f}_{pk}", (sx, -0.12 + pk * 0.068, 0.492), 0.024, 0.36, mats["int_vinyl"], rot_euler=(0, math.pi * 0.5, 0), verts=10))
            # 3D seat backrest ribs
            objs.append(add_cyl(f"SeatRibK_{s:+.0f}_{pk}", (sx, -0.12 - pk * 0.016, 0.54 + pk * 0.072), 0.022, 0.34, mats["int_vinyl"], rot_euler=(0, math.pi * 0.5, 0), verts=10))

    # Rear bench seat + parcel shelf
    objs.append(add_box("Int_RearBase", (0.0, -0.86, 0.42), (1.42, 0.48, 0.14), mats["int_vinyl"], bevel_w=0.025))
    objs.append(add_box("Int_RearBack", (0.0, -1.16, 0.74), (1.42, 0.14, 0.52), mats["int_vinyl"], rot_euler=(math.radians(-18), 0, 0), bevel_w=0.025))
    objs.append(add_box("Int_ParcelShelf", (0.0, -1.38, 0.88), (1.42, 0.34, 0.05), mats["int_vinyl"]))

    # Floor pedals (clutch / brake / accelerator)
    for px, pw in [(-0.52, 0.055), (-0.42, 0.075), (-0.31, 0.042)]:
        objs.append(add_box(f"Int_Pedal_{px:.2f}", (px, 0.86, 0.40), (pw, 0.018, 0.085), mats["rubber_trim"], rot_euler=(math.radians(-24), 0, 0)))

    # 3-spoke classic brushed Mopar steering wheel + horn pad + rearview mirror
    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.186, minor_radius=0.015, major_segments=40, minor_segments=14,
        location=(-0.40, 0.44, 0.84), rotation=(math.radians(66), 0, 0)
    )
    sw = bpy.context.active_object
    sw.name = "Int_SteeringRim"
    sw.data.materials.append(mats["int_vinyl"])
    smooth_all(sw)
    objs.append(sw)
    objs.append(add_cyl("Int_SteerHub", (-0.40, 0.51, 0.81), 0.048, 0.12, mats["chrome"], rot_euler=(math.radians(66), 0, 0), verts=24))
    objs.append(add_cyl("Int_HornPad", (-0.40, 0.435, 0.842), 0.052, 0.022, mats["int_vinyl"], rot_euler=(math.radians(66), 0, 0), verts=24))
    for ang in (90, 210, 270):
        a = math.radians(ang)
        objs.append(add_box(f"Int_Spoke_{ang}", (-0.40 + math.sin(a) * 0.09, 0.46, 0.835 + math.cos(a) * 0.085),
                            (0.026, 0.010, 0.16), mats["chrome"], rot_euler=(math.radians(66), 0, a), bevel_w=0.002))
    objs.append(add_cyl("Int_MirrorStalk", (0.0, 0.53, 1.255), 0.006, 0.09, mats["chrome"], rot_euler=(math.radians(35), 0, 0), verts=10))
    objs.append(add_box("Int_RearviewMirror", (0.0, 0.56, 1.21), (0.20, 0.024, 0.056), mats["seam_dark"], bevel_w=0.005))
    return objs


def build_wheel_wells(mat_dark):
    objs = []
    for name, ya, xa in [("FL", Y_FRONT, -X_TRACK_F), ("FR", Y_FRONT, X_TRACK_F),
                         ("RL", Y_REAR, -X_TRACK_R), ("RR", Y_REAR, X_TRACK_R)]:
        s = 1.0 if xa > 0 else -1.0
        verts, faces = [], []
        segs = 24
        r_in = R_ARCH - 0.010
        x_out = s * (abs(xa) + 0.155)
        x_in = s * (abs(xa) - 0.220)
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
        objs.append(add_cyl(f"WheelWellWall_{name}", (x_in, ya, Z_ARCH + 0.06), r_in * 0.96, 0.03, mat_dark, rot_euler=(0, math.pi * 0.5, 0), verts=28))
    objs.append(add_box("Superbird_BellyPan", (0.0, 0.15, 0.22), (1.52, 4.10, 0.05), mat_dark))
    return objs


def build_pierced_rallye_disc(name, s, hw, mat_argent):
    """True 3D Mopar Rallye center disc with 5 REAL pierced curved D-shaped cooling windows!"""
    # Build polar sector mesh: 5 sectors x 8 angular subdivisions, skipping window band (r: 0.098..0.148, local sub-ang inside slot)
    n_sec = 5
    n_sub = 10
    n_tot = n_sec * n_sub
    radii = [0.048, 0.096, 0.148, 0.172]  # 3 radial bands; band 1 (0.096..0.148) gets real pierced D-slots!
    # Slight realistic concave dish profile toward center hub
    x_dish = [s * hw * 0.44, s * hw * 0.40, s * hw * 0.34, s * hw * 0.38]

    verts, faces = [], []
    # Front face vertices + back face vertices (solid 14 mm thickness)
    thick = -s * 0.014
    for layer_idx, dx_layer in enumerate([0.0, thick]):
        for r_i, rr in enumerate(radii):
            for k in range(n_tot):
                ang = math.tau * (k / n_tot) + 0.31
                verts.append((x_dish[r_i] + dx_layer, math.cos(ang) * rr, math.sin(ang) * rr))

    stride_r = n_tot
    stride_l = len(radii) * n_tot

    def is_slot(k_idx, r_band):
        if r_band != 1:
            return False
        sub = k_idx % n_sub
        return 3 <= sub <= 6  # 4-segment wide rounded D-slot per spoke sector!

    for r_band in range(len(radii) - 1):
        for k in range(n_tot):
            if is_slot(k, r_band):
                continue
            kn = (k + 1) % n_tot
            # Front
            f0 = r_band * stride_r + k
            f1 = r_band * stride_r + kn
            f2 = (r_band + 1) * stride_r + kn
            f3 = (r_band + 1) * stride_r + k
            faces.append((f0, f1, f2, f3) if s > 0 else (f0, f3, f2, f1))
            # Back
            b0, b1, b2, b3 = f0 + stride_l, f1 + stride_l, f2 + stride_l, f3 + stride_l
            faces.append((b0, b3, b2, b1) if s > 0 else (b0, b1, b2, b3))

    # Stitch recessed slot hole inner walls so the 5 D-slots have crisp solid metallic rim depth!
    for r_band in range(len(radii) - 1):
        for k in range(n_tot):
            if not is_slot(k, r_band):
                continue
            kn = (k + 1) % n_tot
            f0 = r_band * stride_r + k
            f1 = r_band * stride_r + kn
            f2 = (r_band + 1) * stride_r + kn
            f3 = (r_band + 1) * stride_r + k
            # Inner radius edge (always filled at r_band-1)
            faces.append((f0, f0 + stride_l, f1 + stride_l, f1))
            # Outer radius edge (always filled at r_band+1)
            faces.append((f3, f2, f2 + stride_l, f3 + stride_l))
            # Left/Right side edges of each slot
            if not is_slot((k - 1) % n_tot, r_band):
                faces.append((f0, f3, f3 + stride_l, f0 + stride_l))
            if not is_slot(kn, r_band):
                faces.append((f1, f1 + stride_l, f2 + stride_l, f2))

    obj = create_mesh_obj(name, verts, faces, mat_argent)
    set_normals_outward(obj)
    return obj


def build_rallye_wheel(name, center, mats, is_right):
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    root.location = center
    s = 1.0 if is_right else -1.0
    hw = W_TIRE * 0.5
    n_circ = 56

    # Tire tread (high-res 56 circumferential segments w/ rounded muscle-tire shoulder)
    tr_v, tr_f = [], []
    tr_prof = [(-hw * 0.89, R_TIRE - 0.015), (-hw * 0.72, R_TIRE), (0.0, R_TIRE + 0.006),
               (hw * 0.72, R_TIRE), (hw * 0.89, R_TIRE - 0.015)]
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

    # Molded Goodyear Polyglas GT F60-15 RWL sidewall (outward-reading on ALL 4 wheels!)
    sw_v, sw_f = [], []
    sw_prof_out = [(s * hw * 0.89, R_TIRE - 0.015), (s * hw * 1.00, (R_TIRE + R_RIM) * 0.56),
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
            u = 0.5 + (co.y / (R_TIRE * 2.02)) * (-1.0 if s < 0 else 1.0)
            v = 0.5 + (co.z / (R_TIRE * 2.02))
            uvs.data[li].uv = (u, v)
    sw_obj.parent = root

    # Deep stepped brushed-chrome Rallye trim ring & barrel
    ring_v, ring_f = [], []
    r_prof = [(s * hw * 0.85, R_RIM + 0.010), (s * hw * 0.80, R_RIM - 0.004),
              (s * hw * 0.64, R_RIM - 0.022), (s * hw * 0.44, R_RIM - 0.032),
              (s * -hw * 0.72, R_RIM - 0.032)]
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

    # TRUE 3D pierced Argent silver center disc (5 real D-shaped cooling windows!)
    disc = build_pierced_rallye_disc(f"{name}_ArgentDisc", s, hw, mats["argent"])
    disc.parent = root

    # Conical center dome hubcap + 5 hex chrome lug nuts + valve stem
    cap_base = add_cyl(f"{name}_HubCapBase", (s * hw * 0.52, 0.0, 0.0), 0.068, 0.044, mats["argent"], rot_euler=(0, math.pi * 0.5, 0), verts=32)
    cap_base.parent = root
    cap_cone = add_cyl(f"{name}_HubCapDome", (s * hw * 0.65, 0.0, 0.0), 0.052, 0.034, mats["chrome"], rot_euler=(0, math.pi * 0.5, 0), verts=32)
    cap_cone.parent = root
    for k in range(5):
        a = k * (math.tau / 5.0)
        lug = add_cyl(f"{name}_Lug_{k}", (s * hw * 0.54, math.cos(a) * 0.072, math.sin(a) * 0.072),
                      0.011, 0.030, mats["chrome"], rot_euler=(0, math.pi * 0.5, 0), verts=6)
        lug.parent = root
    val = add_cyl(f"{name}_Valve", (s * hw * 0.72, 0.0, -0.170), 0.005, 0.026, mats["chrome"], verts=8)
    val.parent = root
    rot = add_cyl(f"{name}_Rotor", (s * -0.015, 0.0, 0.0), 0.148, 0.026, mats["rotor"], rot_euler=(0, math.pi * 0.5, 0), verts=32)
    rot.parent = root
    cal = add_box(f"{name}_Caliper", (s * -0.015, -0.115, 0.055), (0.068, 0.072, 0.11), mats["caliper"], bevel_w=0.008)
    cal.parent = root
    return root


def build_superbird():
    clear_scene()
    mats = build_materials()
    body_obj = build_seamless_body_and_nose(mats["paint"], mats["seam_dark"], mats["chrome"])
    build_hood_and_trunk(mats["paint"], mats["seam_dark"])
    build_vinyl_roof_and_greenhouse(mats["vinyl_roof"], mats["window"], mats["chrome"], mats["seam_dark"])
    build_aero_wing(mats["paint"], mats["wing_decal"], mats["chrome"])
    build_front_nose_details(mats, body_obj)
    build_rear_tail_and_bumper(mats)
    build_trim_and_decals(mats)
    build_interior(mats)
    build_wheel_wells(mats["seam_dark"])
    build_rallye_wheel("Wheel_FL", (-X_TRACK_F, Y_FRONT, Z_WC), mats, is_right=False)
    build_rallye_wheel("Wheel_FR", (X_TRACK_F, Y_FRONT, Z_WC), mats, is_right=True)
    build_rallye_wheel("Wheel_RL", (-X_TRACK_R, Y_REAR, Z_WC), mats, is_right=False)
    build_rallye_wheel("Wheel_RR", (X_TRACK_R, Y_REAR, Z_WC), mats, is_right=True)

    # Guarantee 100% outward/upward normals for backface culling in Godot 4!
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
            set_normals_outward(obj)
    for obj in bpy.data.objects:
        if obj.type == "MESH" and (obj.name.startswith("Headlight_Door_") or obj.name.startswith("Headlight_Seam_") or obj.name == "Superbird_Headlight_Decal_L"):
            ps = obj.data.polygons
            if ps and ps[0].normal.z < 0:
                bm = bmesh.new(); bm.from_mesh(obj.data); bmesh.ops.reverse_faces(bm, faces=bm.faces); bm.to_mesh(obj.data); bm.free()

    blend_path = os.path.join(OUT_BLEND, "superbird_hero.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"SAVED MASTER V3 BLEND -> {blend_path}")


def setup_studio_and_render():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.02
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass

    bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0.0, 0.0, 0.0))
    fl = bpy.context.active_object
    fl.name = "_StudioFloor"
    fl.data.materials.append(make_mat("_StudioFloorMat", base=(0.06, 0.065, 0.072, 1.0), metallic=0.10, rough=0.34, coat=0.25))

    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.075, 0.085, 0.10, 1.0)
    bg.inputs["Strength"].default_value = 0.72

    lights = [
        ("KeySoftbox", (3.2, 4.2, 4.6),   (math.radians(38), 0, math.radians(144)), 6.0, 2.2, 700.0, (1.0, 0.98, 0.95)),
        ("TopStrip",   (1.0, 0.4, 5.2),   (0.0, math.radians(-12), 0.0),            7.0, 1.2, 500.0, (0.95, 0.98, 1.0)),
        ("RimBack",    (-3.6, -4.6, 3.4), (math.radians(48), 0, math.radians(-38)), 5.4, 1.7, 560.0, (0.92, 0.96, 1.0)),
        ("SideFillL",  (-4.8, 0.4, 1.4),  (math.radians(82), 0, math.radians(-88)), 5.4, 1.5, 320.0, (0.96, 0.97, 1.0)),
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
        ("v3_superbird_front3q.png",    (-5.2, 5.7, 1.25),   (0.0, 0.50, 0.68),   44.0, None),
        ("v3_superbird_rear3q.png",     (-4.7, -5.0, 1.46),  (0.0, -0.35, 0.78),  44.0, None),
        ("v3_superbird_side_ortho.png", (-8.4, 0.25, 0.78),  (0.0, 0.25, 0.78),   50.0, 6.35),
        ("v3_superbird_front.png",      (0.0, 6.4, 0.80),    (0.0, 1.0, 0.74),    50.0, None),
        ("v3_superbird_rear.png",       (0.0, -6.7, 1.02),   (0.0, -1.6, 0.82),   46.0, None),
        ("v3_superbird_wheel_nose.png", (-2.5, 2.75, 0.72),  (-0.55, 1.85, 0.48), 50.0, None),
        ("v3_superbird_tail_macro.png", (-1.15, -3.55, 0.78),(0.15, -2.40, 0.65), 60.0, None),
        ("v3_superbird_interior.png",   (0.26, -0.02, 1.05), (-0.28, 0.62, 0.72), 26.0, None),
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
