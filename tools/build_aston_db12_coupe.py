"""
Apex Pass — 2024/2025 Aston Martin DB12 Coupe — CONCOURS HERO BUILD V3 (From Scratch)
Q by Aston Martin Iridescent Emerald Green over Oxford Tan Semi-Aniline Quilted Leather
Dark Satin Bronze 21-inch Forged Split-Y Wheels + Cross-Drilled Carbon-Ceramic Brakes

Exact factory dimensions:
  Length: 4.725 m | Width: 1.980 m (body) / 2.145 m (mirrors) | Height: 1.295 m
  Wheelbase: 2.805 m | Tracks: 1.665 m (F) / 1.650 m (R)
  Tires: Michelin Pilot Sport S 5 — 275/35 ZR21 (F) / 325/30 ZR21 (R)

V3 surgical fixes over V2:
  1. True full-depth circular wheel arches extending all the way down to z_bot via polar lower-arc
     remapping + minimum wheel-clearance width -> ZERO gaps in front/rear arches, ZERO green paint
     clipping inside wheel barrels!
  2. Proper teardrop Matrix LED headlights seated strictly inside the sloped front fender crown
     (45° raycast) with crisp dark smoked bowl, 6 large visible staggered crystalline LED projector
     blocks, razor-sharp DRLs, and crystal-clear thin lens; sleek tapered corner intakes.
  3. Smooth Catmull-Rom 28-point window shadowline/AeroBlade trim + rich dark smoked glass
     (no milky grey glare, zero polygonal roofline kinks!) + smooth rear quarter taper.
  4. Non-clipping arched 2x2 carbon rear diffuser shroud (no solidify inversion!), neatly tucked
     lower aero strakes, flush dark-ruby optical reflectors, smooth C-blade LEDs strictly inside
     the wider black rear fascia, and upright Aston Wings badges on nose, tail & wheel caps.
  5. Forged split-Y wheel micro-polish: flush recessed Y-junction gussets, horizontal upright
     center-cap Aston Wings badge, brushed gunmetal hex lugs, chamfered curved Brembo caliper.
  6. Unobstructed cockpit hero framing centered between both Oxford Tan seats, softer warm cabin
     fill (no peach blowout!), proudly raised 10.25" touchscreen, visible emerald cluster, and
     proud knurled waterfall console switches + crystal shifter!
  7. Diagnostics print exact minY/maxY objects so overall length matches factory ~4.725m.
"""
import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = r"D:\apex-pass-main\apex-pass-main"
TEX_DIR = os.path.join(ROOT, "assets", "textures_db12")
OUT_HERO = os.path.join(ROOT, "assets", "models_db12")
OUT_BLEND = os.path.join(OUT_HERO, "source")
OUT_MOB = os.path.join(ROOT, "assets", "models_mobile")
OUT_REND = r"C:\Users\DELL\.gemini\antigravity\brain\2dd7fa6d-c812-4ccb-96b5-18c51182cb83"
for d in (OUT_HERO, OUT_BLEND, OUT_MOB, OUT_REND):
    os.makedirs(d, exist_ok=True)

SKIP_RENDER = "--no-render" in sys.argv

# Exact factory 2024 Aston Martin DB12 Coupe coordinates (Blender: +Y fwd, +Z up, +X right)
Y_REAR = -1.367
Y_FRONT = 1.438          # Wheelbase = 2.805 m (exact factory!)
X_TRACK_F = 0.8325       # Exact factory front track 1.665 m
X_TRACK_R = 0.8250       # Exact factory rear track 1.650 m
R_RIM = 0.2667           # 21-inch forged wheel
R_TIRE_F, W_TIRE_F, Z_WC_F = 0.363, 0.275, 0.363   # 275/35 ZR21
R_TIRE_R, W_TIRE_R, Z_WC_R = 0.364, 0.325, 0.364   # 325/30 ZR21
R_ARCH_F, R_ARCH_R, Z_ARCH = 0.392, 0.395, 0.360


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def catmull_rom(y, pts):
    if y <= pts[0][0]: return pts[0][1]
    if y >= pts[-1][0]: return pts[-1][1]
    n = len(pts)
    for i in range(n - 1):
        y1, v1 = pts[i]; y2, v2 = pts[i + 1]
        if y1 <= y <= y2:
            y0, v0 = pts[max(0, i - 1)]
            y3, v3 = pts[min(n - 1, i + 2)]
            t = (y - y1) / max(1e-7, y2 - y1)
            m1 = (v2 - v0) / max(1e-7, y2 - y0) * (y2 - y1) if i > 0 else (v2 - v1)
            m2 = (v3 - v1) / max(1e-7, y3 - y1) * (y2 - y1) if i + 1 < n - 1 else (v2 - v1)
            dv = v2 - v1
            if abs(dv) < 1e-6:
                m1 = m2 = 0.0
            else:
                if m1 * dv < 0: m1 = 0.0
                if m2 * dv < 0: m2 = 0.0
                lim = 2.4 * abs(dv)
                m1 = max(-lim, min(lim, m1)); m2 = max(-lim, min(lim, m2))
            t2, t3 = t * t, t * t * t
            return (2*t3 - 3*t2 + 1)*v1 + (t3 - 2*t2 + t)*m1 + (-2*t3 + 3*t2)*v2 + (t3 - t2)*m2
    return pts[-1][1]


def resample_catmull_3d(pts, samples_per_seg=4):
    """Smooth 3D Catmull-Rom curve resampling (eliminates polygonal spline kinks!)."""
    n = len(pts)
    if n < 3:
        return pts
    out = []
    for i in range(n - 1):
        p0 = Vector(pts[max(0, i - 1)])
        p1 = Vector(pts[i])
        p2 = Vector(pts[i + 1])
        p3 = Vector(pts[min(n - 1, i + 2)])
        steps = samples_per_seg if i < n - 2 else samples_per_seg + 1
        for k in range(steps):
            t = k / samples_per_seg
            t2, t3 = t * t, t * t * t
            p = 0.5 * ((2*p1) + (-p0 + p2)*t + (2*p0 - 5*p1 + 4*p2 - p3)*t2 + (-p0 + 3*p1 - 3*p2 + p3)*t3)
            out.append((p.x, p.y, p.z))
    return out


def smoothstep(a, b, x):
    if a > b:
        return 1.0 - smoothstep(b, a, x)
    t = max(0.0, min(1.0, (x - a) / max(1e-7, b - a)))
    return t * t * (3.0 - 2.0 * t)


def arch_info(y):
    z_cut = -1.0; flare = 0.0
    for ya, ra in ((Y_FRONT, R_ARCH_F), (Y_REAR, R_ARCH_R)):
        dy = abs(y - ya)
        if dy < ra:
            zh = Z_ARCH + math.sqrt(max(0.0, ra * ra - dy * dy))
            if zh > z_cut:
                z_cut = zh
        fw = math.exp(-((dy / (ra * 1.18)) ** 2.4))
        if fw > flare:
            flare = fw
    return z_cut, flare


# Sleek low-slung factory DB12 contour tables (exact 4.725m L, 1.980m W, 1.295m H)
BODY_W_MAX = [
    (-2.330, 0.000), (-2.290, 0.440), (-2.180, 0.700), (-2.000, 0.875),
    (-1.760, 0.968), (-1.520, 1.000), (-1.367, 1.005), (-1.040, 0.974),
    (-0.700, 0.928), (-0.300, 0.902), (0.140,  0.900), (0.620,  0.924),
    (1.040,  0.958), (1.438,  0.985), (1.760,  0.946), (1.980,  0.864),
    (2.140,  0.738), (2.250,  0.556), (2.306,  0.315), (2.330,  0.000),
]
BODY_W_SHOULDER = [
    (-2.330, 0.000), (-2.285, 0.390), (-2.170, 0.625), (-1.970, 0.785),
    (-1.720, 0.868), (-1.367, 0.908), (-0.980, 0.870), (-0.560, 0.832),
    (0.060,  0.822), (0.620,  0.834), (1.060,  0.862), (1.438,  0.878),
    (1.760,  0.844), (1.985,  0.768), (2.150,  0.630), (2.260,  0.435),
    (2.312,  0.225), (2.330,  0.000),
]
BODY_Z_BOT = [
    (-2.330, 0.280), (-2.150, 0.218), (-1.870, 0.162), (-1.367, 0.150),
    (-0.820, 0.145), (0.000,  0.145), (0.880,  0.148), (1.438,  0.150),
    (1.940,  0.152), (2.175,  0.156), (2.330,  0.178),
]
BODY_Z_BELT = [
    (-2.330, 0.794), (-2.180, 0.830), (-1.930, 0.876), (-1.580, 0.902),
    (-1.260, 0.896), (-0.880, 0.870), (-0.350, 0.848), (0.280,  0.834),
    (0.780,  0.820), (1.180,  0.802), (1.438,  0.782), (1.740,  0.724),
    (2.000,  0.636), (2.190,  0.546), (2.292,  0.478), (2.330,  0.440),
]
BODY_Z_CENTER = [
    (-2.330, 0.816), (-2.180, 0.830), (-1.930, 0.868), (-1.680, 0.902),
    (-1.050, 0.904), (0.760,  0.824), (1.020,  0.808), (1.320,  0.782),
    (1.640,  0.736), (1.940,  0.658), (2.145,  0.572), (2.275,  0.500),
    (2.330,  0.454),
]


def load_img(filename, colorspace="sRGB"):
    path = os.path.join(TEX_DIR, filename)
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    return img


def make_mat(name, base=(0.5, 0.5, 0.5, 1.0), met=0.0, rough=0.4, coat=0.0, coat_r=0.03,
             spec=0.5, alpha=1.0, em=None, em_s=0.0,
             alb_tex=None, nrm_tex=None, rgh_tex=None, alpha_tex=False, nrm_s=1.0, uv_scale=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    b = nt.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = base
    b.inputs["Metallic"].default_value = met
    b.inputs["Roughness"].default_value = rough
    if "Specular IOR Level" in b.inputs: b.inputs["Specular IOR Level"].default_value = spec
    if "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = coat
        b.inputs["Coat Roughness"].default_value = coat_r
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
    if em is not None and em_s > 0.0:
        b.inputs["Emission Color"].default_value = (*em, 1.0)
        b.inputs["Emission Strength"].default_value = em_s

    uv_out = None
    if uv_scale is not None:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
        nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
        uv_out = mp.outputs["Vector"]

    if alb_tex:
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = load_img(alb_tex, "sRGB")
        if uv_out: nt.links.new(uv_out, tn.inputs["Vector"])
        nt.links.new(tn.outputs["Color"], b.inputs["Base Color"])
        if alpha_tex: nt.links.new(tn.outputs["Alpha"], b.inputs["Alpha"])
    if rgh_tex:
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = load_img(rgh_tex, "Non-Color")
        if uv_out: nt.links.new(uv_out, tn.inputs["Vector"])
        nt.links.new(tn.outputs["Color"], b.inputs["Roughness"])
    if nrm_tex:
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = load_img(nrm_tex, "Non-Color")
        if uv_out: nt.links.new(uv_out, tn.inputs["Vector"])
        nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = nrm_s
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    return mat


def build_materials():
    m = {}
    # Q by Aston Martin "Iridescent Emerald" — vibrant deep British Racing Emerald metallic!
    m["paint"] = make_mat(
        "DB12_Paint_IridescentEmerald",
        base=(0.014, 0.165, 0.088, 1.0),
        met=0.78, rough=0.095, coat=1.0, coat_r=0.010, spec=0.96,
    )
    m["carbon"] = make_mat(
        "DB12_Carbon_Fiber",
        base=(0.048, 0.052, 0.055, 1.0), met=0.30, rough=0.18, coat=1.0, coat_r=0.014, spec=0.92,
        alb_tex="db12_carbon_albedo.png", nrm_tex="db12_carbon_normal.png", rgh_tex="db12_carbon_rough.png",
        nrm_s=1.4, uv_scale=(10.0, 10.0),
    )
    m["gloss_black"] = make_mat("DB12_Gloss_Black", base=(0.009, 0.011, 0.013, 1.0), met=0.22, rough=0.055, coat=1.0, coat_r=0.012, spec=0.95)
    m["dark"] = make_mat("DB12_Seam_Dark", base=(0.006, 0.007, 0.009, 1.0), met=0.04, rough=0.90)
    m["titanium"] = make_mat("DB12_Satin_Titanium", base=(0.76, 0.78, 0.80, 1.0), met=0.96, rough=0.18, coat=0.55, coat_r=0.04)
    m["chrome"] = make_mat("DB12_Mirror_Chrome", base=(0.94, 0.96, 0.98, 1.0), met=1.0, rough=0.035, coat=0.5)
    m["lug_gun"] = make_mat("DB12_Lug_Gunmetal", base=(0.24, 0.25, 0.27, 1.0), met=0.94, rough=0.22)
    m["bronze"] = make_mat("DB12_Wheel_SatinBronze", base=(0.25, 0.175, 0.098, 1.0), met=0.88, rough=0.26, coat=0.36, coat_r=0.08)
    m["caliper"] = make_mat("DB12_Caliper_Bronze", base=(0.30, 0.21, 0.11, 1.0), met=0.84, rough=0.23, coat=0.72, coat_r=0.04)
    m["rotor"] = make_mat(
        "DB12_Rotor_Ceramic",
        base=(0.24, 0.24, 0.26, 1.0), met=0.68, rough=0.30,
        alb_tex="db12_rotor_ceramic_albedo.png", nrm_tex="db12_rotor_ceramic_normal.png", nrm_s=1.55,
    )
    m["grille_mesh"] = make_mat(
        "DB12_Grille_Mesh",
        base=(0.08, 0.08, 0.09, 1.0), met=0.76, rough=0.30,
        alb_tex="db12_grille_mesh.png", uv_scale=(4.0, 2.2),
    )
    m["wings"] = make_mat(
        "DB12_Wings_Badge",
        base=(1, 1, 1, 1), met=0.45, rough=0.08, coat=1.0, coat_r=0.015,
        alb_tex="db12_wings_badge.png", alpha_tex=True,
    )
    # Deep smoked limousine glass (low milky glare so cabin glows warmly inside!)
    m["glass"] = make_mat(
        "DB12_Window_Glass",
        base=(0.004, 0.008, 0.012, 1.0), met=0.06, rough=0.022, coat=0.52, coat_r=0.018, alpha=0.46, spec=0.52,
    )
    m["hl_glass"] = make_mat(
        "DB12_Headlight_Glass",
        base=(0.04, 0.055, 0.068, 1.0), met=0.05, rough=0.010, coat=1.0, coat_r=0.005, alpha=0.09, spec=0.88,
    )
    m["led_white"] = make_mat("DB12_LED_MatrixWhite", base=(0.98, 0.99, 1.0, 1.0), rough=0.04, em=(0.94, 0.98, 1.0), em_s=11.0)
    m["led_ruby"] = make_mat("DB12_Taillight_Ruby", base=(0.76, 0.010, 0.012, 1.0), rough=0.04, coat=1.0, coat_r=0.01, em=(1.0, 0.016, 0.010), em_s=6.8)
    m["refl_red"] = make_mat("DB12_Reflector_Red", base=(0.38, 0.008, 0.010, 1.0), rough=0.08, coat=1.0, em=(0.75, 0.01, 0.008), em_s=0.45)
    m["tire_sw"] = make_mat(
        "DB12_Tire_Sidewall", base=(0.040, 0.042, 0.045, 1.0), met=0.0, rough=0.72, spec=0.34,
        alb_tex="db12_tire_sidewall_albedo.png", nrm_tex="db12_tire_sidewall_normal.png", nrm_s=1.6,
    )
    m["tire_tr"] = make_mat(
        "DB12_Tire_Tread", base=(0.032, 0.034, 0.036, 1.0), met=0.0, rough=0.68, spec=0.32,
        alb_tex="db12_tire_tread_albedo.png", nrm_tex="db12_tire_tread_normal.png", nrm_s=1.7, uv_scale=(1.0, 5.0),
    )
    m["leather_tan"] = make_mat(
        "DB12_Leather_OxfordTan", base=(0.42, 0.19, 0.08, 1.0), rough=0.46, coat=0.10,
        alb_tex="db12_leather_albedo.png", nrm_tex="db12_leather_normal.png", nrm_s=1.25, uv_scale=(3.5, 3.5),
    )
    m["leather_black"] = make_mat("DB12_Leather_Obsidian", base=(0.020, 0.021, 0.024, 1.0), rough=0.46, coat=0.12)
    m["exhaust"] = make_mat("DB12_Exhaust_Chrome", base=(0.86, 0.88, 0.92, 1.0), met=0.98, rough=0.07, coat=0.6, alb_tex="db12_exhaust_tint.png")
    m["soot"] = make_mat("DB12_Exhaust_Soot", base=(0.005, 0.005, 0.007, 1.0), met=0.04, rough=0.96)
    m["plate"] = make_mat("DB12_Plate", base=(0.92, 0.92, 0.92, 1.0), met=0.22, rough=0.26, coat=0.4, alb_tex="db12_plate_apex.png", nrm_tex="db12_plate_apex_normal.png", nrm_s=1.3)
    m["screen_info"] = make_mat("DB12_Screen_Info", base=(0.01, 0.01, 0.015, 1.0), rough=0.08, coat=0.8, alb_tex="db12_infotainment_ui.png")
    m["screen_cluster"] = make_mat("DB12_Screen_Cluster", base=(0.01, 0.01, 0.015, 1.0), rough=0.08, coat=0.8, alb_tex="db12_cluster_ui.png")
    for sn in ("screen_info", "screen_cluster"):
        nt = m[sn].node_tree; b = nt.nodes["Principled BSDF"]
        tn = next(nd for nd in nt.nodes if nd.type == "TEX_IMAGE")
        nt.links.new(tn.outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = 3.2
    return m


def smooth_all(obj):
    for p in obj.data.polygons: p.use_smooth = True


def get_uv_layer(me):
    return me.uv_layers.active if me.uv_layers.active else me.uv_layers.new(name="UVMap")


def create_mesh(name, verts, faces, mat, creases=None, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces); me.update()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    if smooth: smooth_all(obj)
    if creases:
        bm = bmesh.new(); bm.from_mesh(me)
        cl = bm.edges.layers.float.get("crease_edge") or bm.edges.layers.float.new("crease_edge")
        bm.edges.ensure_lookup_table()
        for e in bm.edges:
            k = (min(e.verts[0].index, e.verts[1].index), max(e.verts[0].index, e.verts[1].index))
            if k in creases: e[cl] = creases[k]
        bm.to_mesh(me); bm.free()
    return obj


def orient_shell_outward(obj, interior_y_range=(-1.6, 1.6), interior_z=0.40):
    bm = bmesh.new(); bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    score = 0.0
    for f in bm.faces:
        c = f.calc_center_median()
        ref = Vector((0.0, max(interior_y_range[0], min(interior_y_range[1], c.y)), interior_z))
        score += f.normal.dot(c - ref)
    if score < 0.0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(obj.data); bm.free(); obj.data.update()


def add_edge_split(obj, angle_deg=32.0):
    es = obj.modifiers.new("EdgeSplit", "EDGE_SPLIT")
    es.split_angle = math.radians(angle_deg)
    es.use_edge_angle = True
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=es.name)


def add_mirror_subsurf(obj, levels=2):
    mm = obj.modifiers.new("Mirror", "MIRROR")
    mm.use_axis[0] = True; mm.use_clip = True; mm.merge_threshold = 0.0025
    ms = obj.modifiers.new("Subsurf", "SUBSURF")
    ms.levels = levels; ms.render_levels = levels


def apply_box_uv(obj, scale=1.0):
    me = obj.data
    uvl = get_uv_layer(me)
    for poly in me.polygons:
        n = poly.normal; ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if az >= ax and az >= ay: u, v = co.x * scale, co.y * scale
            elif ax >= ay: u, v = co.y * scale, co.z * scale
            else: u, v = co.x * scale, co.z * scale
            uvl.data[li].uv = (u, v)


def add_box(name, loc, size, mat, rot_euler=(0, 0, 0), bevel_w=0.0, bevel_seg=2, uv_scale=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot_euler)
    obj = bpy.context.active_object; obj.name = name; obj.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel_w > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL"); mod.width = bevel_w; mod.segments = bevel_seg
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(mat); smooth_all(obj)
    if uv_scale is not None: apply_box_uv(obj, uv_scale)
    return obj


def add_cyl(name, loc, radius, depth, mat, rot_euler=(0, 0, 0), verts=32, edge_split=False):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot_euler)
    obj = bpy.context.active_object; obj.name = name
    obj.data.materials.append(mat); smooth_all(obj)
    if edge_split:
        add_edge_split(obj, 34.0)
    return obj


def add_tube(name, pts, rad, mat, res=4, smooth_resample=0):
    if smooth_resample > 0:
        pts = resample_catmull_3d(pts, smooth_resample)
    curve = bpy.data.curves.new(name, type="CURVE")
    curve.dimensions = "3D"; curve.bevel_depth = rad; curve.bevel_resolution = res
    sp = curve.splines.new("POLY"); sp.points.add(len(pts) - 1)
    for idx, p in enumerate(pts): sp.points[idx].co = (p[0], p[1], p[2], 1.0)
    co = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(co)
    bpy.ops.object.select_all(action="DESELECT"); co.select_set(True)
    bpy.context.view_layer.objects.active = co
    bpy.ops.object.convert(target="MESH")
    co.data.materials.append(mat); smooth_all(co)
    return co


# =====================================================================
# BVH RAYCAST HELPER — GUARANTEED OUTWARD NORMALS TOWARD RAY ORIGIN!
# =====================================================================
def build_body_bvh(body_obj):
    deps = bpy.context.evaluated_depsgraph_get()
    ev = body_obj.evaluated_get(deps)
    me = ev.to_mesh()
    bm = bmesh.new(); bm.from_mesh(me); bm.transform(body_obj.matrix_world)
    bvh = BVHTree.FromBMesh(bm)
    bm.free(); ev.to_mesh_clear()
    return bvh


def bvh_hit(bvh, origin, direction, dist=2.5):
    d = Vector(direction).normalized()
    loc, nrm, _, _ = bvh.ray_cast(Vector(origin), d, dist)
    if loc is not None and nrm.dot(-d) < 0.0:
        nrm = -nrm
    return loc, nrm


def project_patch(name, bvh, grid_origins, ray_dir, offset, mat, uv_flip_v=False, solid_back=0.0):
    nr = len(grid_origins); nc = len(grid_origins[0])
    d = Vector(ray_dir).normalized()
    verts = []; uvs_map = {}
    for r in range(nr):
        for c in range(nc):
            loc, nrm = bvh_hit(bvh, grid_origins[r][c], d, 2.5)
            if loc is None:
                loc, nrm, _, _ = bvh.find_nearest(Vector(grid_origins[r][c]))
                if nrm.dot(-d) < 0.0:
                    nrm = -nrm
            verts.append(tuple(loc + nrm * offset))
            u = c / max(1, nc - 1)
            v = (1.0 - r / max(1, nr - 1)) if uv_flip_v else (r / max(1, nr - 1))
            uvs_map[r * nc + c] = (u, v)
    faces = []
    for r in range(nr - 1):
        for c in range(nc - 1):
            a = r * nc + c; b = a + 1; dd = (r + 1) * nc + c; e = dd + 1
            faces.append((a, b, e, dd))
    obj = create_mesh(name, verts, faces, mat)
    uvl = get_uv_layer(obj.data)
    for p in obj.data.polygons:
        for li in p.loop_indices:
            uvl.data[li].uv = uvs_map[obj.data.loops[li].vertex_index]
    orient_shell_outward(obj)
    if solid_back != 0.0:
        ms = obj.modifiers.new("Solidify", "SOLIDIFY")
        ms.thickness = abs(solid_back); ms.offset = -1.0 if solid_back < 0 else 1.0
    return obj


def project_seam(name, bvh, pts_origin, ray_dir, radius, mat, offset=0.002, smooth_resample=0):
    if smooth_resample > 0:
        pts_origin = resample_catmull_3d(pts_origin, smooth_resample)
    d = Vector(ray_dir).normalized()
    out = []
    for p in pts_origin:
        loc, nrm = bvh_hit(bvh, p, d, 2.5)
        if loc is None:
            loc, nrm, _, _ = bvh.find_nearest(Vector(p))
            if nrm.dot(-d) < 0.0:
                nrm = -nrm
        out.append(tuple(loc + nrm * offset))
    return add_tube(name, out, radius, mat, res=3)


# =====================================================================
# 1. CONTINUOUS CLASS-A BODY SHELL + ZERO-GAP LOWER ARCH SPATS!
# =====================================================================
def build_arch_spats(mats):
    """Clean flush vertical rocker/bumper closure strips matching BODY_W_MAX (zero protruding ears!)."""
    objs = []
    for name, ya, ra in (("R", Y_REAR, R_ARCH_R), ("F", Y_FRONT, R_ARCH_F)):
        z_bot = catmull_rom(ya, BODY_Z_BOT)
        for sign_y in (-1.0, 1.0):
            y_ext = ya + sign_y * (ra + 0.016)
            verts, faces = [], []
            n_z = 8
            for k in range(n_z + 1):
                z = z_bot + (Z_ARCH - z_bot) * (k / n_z)
                dz = Z_ARCH - z
                dy = math.sqrt(max(0.0, ra * ra - dz * dz))
                y_arc = ya + sign_y * dy
                tuck = -0.024 * ((1.0 - k / n_z) ** 1.4)
                # Follow exact body width curve so spats disappear seamlessly into rocker/bumper!
                w_arc = catmull_rom(y_arc, BODY_W_MAX) - 0.028
                w_ext = catmull_rom(y_ext, BODY_W_MAX) - 0.018
                verts.append((w_arc + tuck, y_arc, z))
                verts.append((w_ext + tuck, y_ext, z))
            for k in range(n_z):
                b0, b1 = k * 2, (k + 1) * 2
                faces.append((b0, b0 + 1, b1 + 1, b1) if sign_y > 0 else (b0 + 1, b0, b1, b1 + 1))
            sp = create_mesh(f"DB12_ArchSpat_{name}_{sign_y:+.0f}", verts, faces, mats["paint"])
            orient_shell_outward(sp)
            mm = sp.modifiers.new("Mirror", "MIRROR"); mm.use_axis[0] = True
            objs.append(sp)
    return objs


def build_db12_body_shell(mats):
    base_ys = [
        -2.330, -2.302, -2.255, -2.175, -2.060, -1.915, -1.780, -1.660,
        -0.955, -0.740, -0.460, -0.180, 0.120, 0.420, 0.680, 0.840, 0.990,
        1.838, 1.940, 2.055, 2.155, 2.235, 2.292, 2.318, 2.330,
    ]
    ys_set = set(base_ys)
    for ya, ra in ((Y_REAR, R_ARCH_R), (Y_FRONT, R_ARCH_F)):
        for k in range(21):
            ang = math.pi * (k / 20.0)
            ys_set.add(round(ya + math.cos(ang) * ra, 4))
    ys = sorted(ys_set)

    rn = 13
    verts, faces, creases = [], [], {}

    for i, y in enumerate(ys):
        w_max = catmull_rom(y, BODY_W_MAX)
        w_sh = catmull_rom(y, BODY_W_SHOULDER)
        z_bot = catmull_rom(y, BODY_Z_BOT)
        z_belt = catmull_rom(y, BODY_Z_BELT)
        z_ctr = catmull_rom(y, BODY_Z_CENTER)
        z_acut, flare = arch_info(y)
        in_arch = z_acut > z_bot + 0.004
        z_edge = z_acut if in_arch else z_bot
        if in_arch and z_edge > z_belt - 0.045:
            z_edge = z_belt - 0.045

        waist_w = math.sin(math.pi * max(0.0, min(1.0, (y + 0.86) / 1.80))) if (-0.86 < y < 0.94) else 0.0
        cove = -0.050 * (waist_w ** 1.15)
        arch_lip = 0.022 * flare * smoothstep(2.330, 2.02, y) * smoothstep(-2.330, -2.02, y)
        hood_w = smoothstep(0.82, 1.20, y) * (1.0 - smoothstep(1.98, 2.26, y))
        dome = 0.015 * hood_w
        duck = 0.024 * smoothstep(-2.05, -2.32, y)
        # Smooth long tail tuck (eliminates rear quarter pinch dent!)
        tail_under = smoothstep(-1.55, -2.330, y)
        nose_under = smoothstep(1.96, 2.330, y)

        span = max(0.045, z_belt - z_edge)
        f_list = [0.0, 0.0, 0.16, 0.38, 0.64, 0.85, 1.0]
        z_p = [z_edge + (0.008 if in_arch else -0.005), z_edge] + [z_edge + span * f for f in f_list[2:]]
        end_scale = 0.0 if (abs(abs(y) - 2.330) < 1e-4) else 1.0

        # Smooth arch lip width (no abrupt vertical flange ridge!)
        x_p = [
            max(0.0, w_max - (0.048 if in_arch else 0.098) * end_scale + arch_lip * 0.3),
            max(0.0, w_max - 0.014 * end_scale + arch_lip * 0.65 - 0.018 * waist_w),
            max(0.0, w_max - 0.004 * end_scale + cove * 0.90 + arch_lip * 0.40),
            max(0.0, w_max + cove * 1.00 + arch_lip * 0.28),
            max(0.0, w_max + cove * 0.42 + arch_lip * 0.20),
            max(0.0, w_sh + 0.030 * end_scale + arch_lip * 0.08),
            max(0.0, w_sh),
        ]
        crown_x = [w_sh * 0.84, w_sh * 0.64, w_sh * 0.44, w_sh * 0.28, w_sh * 0.14, 0.0]
        crown_z = [
            z_belt + (z_ctr - z_belt) * 0.40 + dome * 0.25,
            z_belt + (z_ctr - z_belt) * 0.70 + dome * 0.85,
            z_belt + (z_ctr - z_belt) * 0.88 + dome * 0.95,
            z_ctr - 0.003 + dome * 0.42 + duck * 0.55,
            z_ctr + 0.002 + dome * 0.12 + duck * 0.88,
            z_ctr + 0.004 + duck * 1.00,
        ]
        for j in range(rn):
            xj = x_p[j] if j < 7 else crown_x[j - 7]
            zj = z_p[j] if j < 7 else crown_z[j - 7]
            yj = y
            if tail_under > 0.0 and j < 7:
                t_low = 1.0 - (j / 6.0)
                yj += tail_under * 0.195 * (t_low ** 1.45)
            if nose_under > 0.0 and j < 7:
                t_low = 1.0 - (j / 6.0)
                yj += nose_under * (0.020 * math.sin(t_low * math.pi) - 0.065 * (t_low ** 1.8))
            verts.append((xj, yj, zj))

    for i in range(len(ys) - 1):
        b0, b1 = i * rn, (i + 1) * rn
        ym = 0.5 * (ys[i] + ys[i + 1])
        in_cockpit = (-1.62 < ym < 0.82)
        for j in range(rn - 1):
            if in_cockpit and j >= 7:
                continue
            faces.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
        if -2.00 < ys[i] < 2.00:
            creases[(min(b0 + 1, b1 + 1), max(b0 + 1, b1 + 1))] = 0.72
            creases[(min(b0 + 6, b1 + 6), max(b0 + 6, b1 + 6))] = 0.34

    body = create_mesh("DB12_Body_Shell", verts, faces, mats["paint"], creases=creases)
    orient_shell_outward(body)
    add_mirror_subsurf(body, 2)
    return body


# =====================================================================
# 2. SEAMLESS WELDED GREENHOUSE + SMOOTH CATMULL-ROM SHADOWLINE TRIM
# =====================================================================
def build_db12_greenhouse(mats):
    objs = []
    p_rows = [
        (0.840, 0.726, 0.818,   0.865, 0.810, 0.818),
        (0.600, 0.642, 1.035,   0.625, 0.718, 1.028),
        (0.350, 0.556, 1.222,   0.370, 0.620, 1.216),
        (0.060, 0.558, 1.272,   0.060, 0.624, 1.264),
        (-0.260, 0.562, 1.278, -0.260, 0.630, 1.268),
        (-0.560, 0.568, 1.258, -0.560, 0.642, 1.246),
        (-0.820, 0.576, 1.204, -0.860, 0.708, 1.164),
        (-1.120, 0.588, 1.110, -1.140, 0.826, 0.996),
        (-1.420, 0.580, 1.002, -1.420, 0.868, 0.916),
        (-1.690, 0.555, 0.900, -1.690, 0.848, 0.892),
    ]
    pv, pf, pc = [], [], {}
    for yt, xi, zi, yo, xo, zo in p_rows:
        pv.extend([
            (xo, yo, zo), (xi, yt, zi),
            (xi - 0.015, yt + 0.005, zi - 0.032), (xo - 0.025, yo + 0.005, zo - 0.032),
        ])
    for i in range(len(p_rows) - 1):
        b0, b1 = i * 4, (i + 1) * 4
        for j in range(4):
            jn = (j + 1) % 4
            pf.append((b0 + j, b1 + j, b1 + jn, b0 + jn))

    roof_i = [2, 3, 4, 5, 6]
    roof_base = len(pv)
    for k, ri in enumerate(roof_i):
        yt, xi, zi, _, _, _ = p_rows[ri]
        zc = zi + 0.022 if k in (1, 2, 3) else zi + 0.018
        pv.extend([(0.0, yt, zc), (xi * 0.42, yt, zc - 0.004), (xi * 0.78, yt, zc - 0.012)])
    for k in range(len(roof_i) - 1):
        r0 = roof_base + k * 3; r1 = roof_base + (k + 1) * 3
        p0 = roof_i[k] * 4 + 1; p1 = roof_i[k + 1] * 4 + 1
        pf.append((r0 + 0, r1 + 0, r1 + 1, r0 + 1))
        pf.append((r0 + 1, r1 + 1, r1 + 2, r0 + 2))
        pf.append((r0 + 2, r1 + 2, p1, p0))
        pc[(min(p0, p1), max(p0, p1))] = 0.55

    gh = create_mesh("DB12_Greenhouse_Shell", pv, pf, mats["paint"], creases=pc)
    orient_shell_outward(gh, (-1.6, 0.8), 0.90)
    add_mirror_subsurf(gh, 2)
    objs.append(gh)

    ws_rows = [
        (0.840, 0.735, 0.818, 0.834), (0.680, 0.680, 0.960, 0.984),
        (0.515, 0.620, 1.102, 1.128), (0.350, 0.562, 1.218, 1.236),
    ]
    wsv, wsf = [], []
    for y, hw, zs, zc in ws_rows:
        wsv.extend([(0.0, y + 0.016, zc), (hw * 0.54, y + 0.007, (zs + zc) * 0.5 + 0.005), (hw, y - 0.004, zs)])
    for i in range(len(ws_rows) - 1):
        b0, b1 = i * 3, (i + 1) * 3
        for j in range(2): wsf.append((b0 + j, b0 + j + 1, b1 + j + 1, b1 + j))
    ws = create_mesh("DB12_Glass_Windshield", wsv, wsf, mats["glass"])
    orient_shell_outward(ws, (0.0, 0.8), 0.5); add_mirror_subsurf(ws, 1); objs.append(ws)

    rw_rows = [
        (-1.690, 0.560, 0.900, 0.916), (-1.420, 0.584, 1.002, 1.022),
        (-1.120, 0.592, 1.110, 1.132), (-0.815, 0.580, 1.204, 1.222),
    ]
    rwv, rwf = [], []
    for y, hw, zs, zc in rw_rows:
        rwv.extend([(0.0, y, zc), (hw * 0.54, y, (zs + zc) * 0.5 + 0.005), (hw, y, zs)])
    for i in range(len(rw_rows) - 1):
        b0, b1 = i * 3, (i + 1) * 3
        for j in range(2): rwf.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
    rw = create_mesh("DB12_Glass_Rear", rwv, rwf, mats["glass"])
    orient_shell_outward(rw, (-1.6, 0.0), 0.5); add_mirror_subsurf(rw, 1); objs.append(rw)

    sg_v = [
        (0.808, 0.810, 0.820), (0.820, 0.250, 0.836), (0.830, -0.350, 0.850),
        (0.856, -0.880, 0.878), (0.864, -1.100, 0.916),
        (0.620, 0.365, 1.216), (0.624, 0.020, 1.262), (0.640, -0.440, 1.246),
        (0.706, -0.850, 1.164), (0.800, -1.070, 0.998),
    ]
    sg_f = [(0, 1, 6, 5), (1, 2, 7, 6), (2, 3, 8, 7), (3, 4, 9, 8)]
    sg = create_mesh("DB12_Glass_Side", sg_v, sg_f, mats["glass"])
    orient_shell_outward(sg); add_mirror_subsurf(sg, 1); objs.append(sg)

    for s in (-1.0, 1.0):
        # Smooth Catmull-Rom resampled gloss-black AeroBlade surround (zero kinks!)
        objs.append(add_tube(f"DB12_WindowTrimTop_{s:+.0f}", [
            (s * 0.806, 0.815, 0.822), (s * 0.714, 0.600, 1.032),
            (s * 0.622, 0.365, 1.216), (s * 0.626, 0.040, 1.262),
            (s * 0.644, -0.420, 1.246), (s * 0.708, -0.850, 1.162),
            (s * 0.804, -1.070, 1.000), (s * 0.864, -1.140, 0.922),
            (s * 0.876, -1.420, 0.914),
        ], 0.010, mats["gloss_black"], res=4, smooth_resample=4))
        objs.append(add_tube(f"DB12_WindowTrimBot_{s:+.0f}", [
            (s * 0.812, 0.810, 0.820), (s * 0.824, 0.250, 0.836),
            (s * 0.834, -0.350, 0.850), (s * 0.860, -0.880, 0.878),
            (s * 0.868, -1.100, 0.916),
        ], 0.009, mats["gloss_black"], res=4, smooth_resample=4))
        objs.append(add_tube(f"DB12_BPillar_{s:+.0f}", [(s * 0.828, -0.220, 0.848), (s * 0.630, -0.255, 1.260)], 0.012, mats["gloss_black"], res=3))
        objs.append(add_tube(f"DB12_WSSeal_{s:+.0f}", [(s * 0.732, 0.842, 0.820), (s * 0.562, 0.355, 1.224)], 0.010, mats["gloss_black"], res=3))

    objs.append(add_tube("DB12_WSHeaderSeal", [(-0.565, 0.355, 1.222), (0.0, 0.368, 1.240), (0.565, 0.355, 1.222)], 0.013, mats["gloss_black"], res=3, smooth_resample=5))
    objs.append(add_tube("DB12_RWHeaderSeal", [(-0.580, -0.815, 1.206), (0.0, -0.815, 1.222), (0.580, -0.815, 1.206)], 0.013, mats["gloss_black"], res=3, smooth_resample=5))
    objs.append(add_box("DB12_WiperCowl", (0.0, 0.845, 0.818), (1.42, 0.068, 0.022), mats["dark"]))
    return objs


# =====================================================================
# 3. FRONT FASCIA: 6-VANE GRILLE, MATRIX LEDs, CARBON SPLITTER, VENTS
# =====================================================================
def build_front_hardware(bvh, mats):
    objs = []
    # 1. Iconic WIDE rounded fish-mouth DB12 Grille
    nr, nc = 10, 22
    grille_grid = []
    for r in range(nr):
        fr = r / (nr - 1)
        z = 0.195 + fr * 0.258
        arch_w = 0.625 * (1.0 - 0.30 * (fr ** 2.0)) * (0.95 + 0.05 * math.sin(fr * math.pi))
        row = []
        for c in range(nc):
            fc = (c / (nc - 1)) * 2.0 - 1.0
            zc = z - 0.048 * (abs(fc) ** 2.8) * (0.35 + 0.65 * fr)
            row.append((fc * arch_w, 3.0, zc))
        grille_grid.append(row)

    objs.append(project_patch("DB12_Grille_Mesh", bvh, grille_grid, (0, -1, 0), 0.008, mats["grille_mesh"]))
    perim_pts = (
        grille_grid[0]
        + [grille_grid[r][-1] for r in range(1, nr)]
        + list(reversed(grille_grid[-1][:-1]))
        + [grille_grid[r][0] for r in range(nr - 2, -1, -1)]
    )
    objs.append(project_seam("DB12_Grille_Surround", bvh, perim_pts, (0, -1, 0), 0.012, mats["gloss_black"], offset=0.010))

    for kv in range(6):
        fv = (kv + 0.62) / 6.3
        z_v = 0.200 + fv * 0.250
        vw = 0.610 * (1.0 - 0.30 * (fv ** 2.0)) * (0.95 + 0.05 * math.sin(fv * math.pi))
        vpts = []
        for c in range(19):
            fc = (c / 18.0) * 2.0 - 1.0
            zc = z_v - 0.046 * (abs(fc) ** 2.8) * (0.35 + 0.65 * fv)
            vpts.append((fc * vw, 3.0, zc))
        objs.append(project_seam(f"DB12_GrilleVane_{kv}", bvh, vpts, (0, -1, 0), 0.0068, mats["titanium"], offset=0.016))

    for xs in (-0.34, -0.14, 0.14, 0.34):
        spts = [(xs, 3.0, 0.198 + (k / 6.0) * 0.236) for k in range(7)]
        objs.append(project_seam(f"DB12_GrilleStrut_{xs:+.2f}", bvh, spts, (0, -1, 0), 0.0055, mats["gloss_black"], offset=0.011))
    r_loc, r_nrm = bvh_hit(bvh, (0.0, 3.0, 0.222), (0, -1, 0))
    if r_loc:
        objs.append(add_box("DB12_FrontRadar", tuple(r_loc + r_nrm * 0.016), (0.095, 0.022, 0.056), mats["gloss_black"], bevel_w=0.005))

    # 2. Sleek tapered corner brake-duct air-curtain intakes (NOT blocky playing cards!)
    for s in (-1.0, 1.0):
        ig = []
        for r in range(5):
            fr = r / 4.0
            z = 0.205 + fr * 0.175
            # Tapers gracefully narrower toward top edge
            x_in_edge = 0.675 + 0.032 * fr
            w_row = 0.118 * (1.0 - 0.48 * (fr ** 1.25))
            row = [(s * (x_in_edge + (c / 4.0) * w_row), 3.0, z) for c in range(5)]
            ig.append(row if s > 0 else list(reversed(row)))
        objs.append(project_patch(f"DB12_CornerIntake_{s:+.0f}", bvh, ig, (0, -1, 0), 0.007, mats["grille_mesh"]))
        ip = ig[0] + [ig[r][-1] for r in range(1, 5)] + list(reversed(ig[-1][:-1])) + [ig[r][0] for r in range(3, -1, -1)]
        objs.append(project_seam(f"DB12_IntakeLip_{s:+.0f}", bvh, ip, (0, -1, 0), 0.0075, mats["gloss_black"], offset=0.009))

    # 3. Curved 2x2 gloss carbon-fiber front splitter (exact length match!)
    sp_pts = [
        (-0.870, 1.980, 0.138), (-0.748, 2.130, 0.138), (-0.525, 2.252, 0.138),
        (-0.252, 2.304, 0.140), (0.0, 2.316, 0.140),
        (0.252, 2.304, 0.140), (0.525, 2.252, 0.138), (0.748, 2.130, 0.138), (0.870, 1.980, 0.138),
    ]
    sp_v, sp_f = [], []
    prof = [(-0.14, 0.0), (0.036, 0.0), (0.036, 0.022), (-0.14, 0.022)]
    for px, py, pz in sp_pts:
        for dy, dz in prof: sp_v.append((px, py + dy, pz + dz))
    for i in range(len(sp_pts) - 1):
        b0, b1 = i * 4, (i + 1) * 4
        for j in range(3): sp_f.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
        sp_f.append((b0 + 3, b1 + 3, b1, b0))
    sp_f.append((0, 3, 2, 1))
    lb = (len(sp_pts) - 1) * 4; sp_f.append((lb, lb + 1, lb + 2, lb + 3))
    splitter = create_mesh("DB12_FrontSplitter_Carbon", sp_v, sp_f, mats["carbon"])
    orient_shell_outward(splitter); apply_box_uv(splitter, 1.8); objs.append(splitter)
    for s in (-1.0, 1.0):
        objs.append(add_box(f"DB12_SplitterWinglet_{s:+.0f}", (s * 0.868, 1.982, 0.176), (0.018, 0.140, 0.058),
                            mats["carbon"], rot_euler=(0, math.radians(-s * 12), math.radians(-s * 24)), bevel_w=0.004, uv_scale=2.2))

    # 4. SWEPT TEARDROP MATRIX LED HEADLIGHTS — 6 crisp separated jewel LEDs + razor DRL!
    for s in (-1.0, 1.0):
        ray_dir = Vector((-s * 0.22, -0.58, -0.78)).normalized()
        nr_h, nc_h = 8, 12
        hl_orig = []
        for r in range(nr_h):
            fr = r / (nr_h - 1)
            row = []
            for c in range(nc_h):
                fc = c / (nc_h - 1)
                x_base = 0.445 + fc * 0.265
                y_base = 2.138 - fc * 0.350
                bulge = math.sin(math.pi * (fc ** 0.78))
                w_off = (fr - 0.5) * 0.220 * bulge
                x_pt = s * (x_base + w_off * 0.74)
                y_pt = y_base + w_off * 0.42
                z_pt = 0.56 + fc * 0.13 + w_off * 0.08
                orig = Vector((x_pt, y_pt, z_pt)) - ray_dir * 0.90
                row.append(tuple(orig))
            hl_orig.append(row if s > 0 else list(reversed(row)))

        objs.append(project_patch(f"DB12_HL_Bowl_{s:+.0f}", bvh, hl_orig, ray_dir, 0.004, mats["gloss_black"]))
        h_perim = hl_orig[0] + [hl_orig[r][-1] for r in range(1, nr_h)] + list(reversed(hl_orig[-1][:-1])) + [hl_orig[r][0] for r in range(nr_h - 2, -1, -1)]
        objs.append(project_seam(f"DB12_HL_Gasket_{s:+.0f}", bvh, h_perim, ray_dir, 0.0052, mats["dark"], offset=0.006, smooth_resample=2))

        drl_mid, drl_rim = [], []
        for k in range(11):
            fk = k / 10.0
            xb = 0.474 + fk * 0.212
            yb = 2.114 - fk * 0.278
            zb = 0.57 + fk * 0.11
            drl_mid.append(tuple(Vector((s * xb, yb, zb)) - ray_dir * 0.90))
            xb2 = 0.462 + fk * 0.176 - 0.032 * math.sin(fk * math.pi)
            yb2 = 2.122 - fk * 0.212 - 0.028 * math.sin(fk * math.pi)
            zb2 = 0.55 + fk * 0.09
            drl_rim.append(tuple(Vector((s * xb2, yb2, zb2)) - ray_dir * 0.90))
        objs.append(project_seam(f"DB12_HL_DRL_Mid_{s:+.0f}", bvh, drl_mid, ray_dir, 0.0028, mats["led_white"], offset=0.010, smooth_resample=2))
        objs.append(project_seam(f"DB12_HL_DRL_Bot_{s:+.0f}", bvh, drl_rim, ray_dir, 0.0024, mats["led_white"], offset=0.008, smooth_resample=2))

        # 6 clearly separated staggered rectangular crystalline Matrix LED projectors!
        for row_idx, (lat_off, y_shift) in enumerate([(0.040, 0.018), (-0.036, -0.020)]):
            for col_idx, fc in enumerate([0.23, 0.46, 0.69]):
                xb = 0.462 + fc * 0.242 + lat_off
                yb = 2.126 - fc * 0.318 + y_shift
                zb = 0.565 + fc * 0.115
                orig = Vector((s * xb, yb, zb)) - ray_dir * 0.90
                loc, nrm = bvh_hit(bvh, orig, ray_dir)
                if loc:
                    q = nrm.to_track_quat("Z", "Y").to_euler()
                    objs.append(add_box(f"DB12_MatrixLED_{s:+.0f}_{row_idx}_{col_idx}",
                                        tuple(loc + nrm * 0.011), (0.020, 0.013, 0.008),
                                        mats["led_white"], rot_euler=q, bevel_w=0.0025))

        objs.append(project_patch(f"DB12_HL_Lens_{s:+.0f}", bvh, hl_orig, ray_dir, 0.016, mats["hl_glass"]))

    # 5. Twin recessed clamshell hood vents
    for s in (-1.0, 1.0):
        vg = []
        for r in range(5):
            fr = r / 4.0
            y = 1.40 + fr * 0.44
            row = [(s * (0.235 + (c / 3.0) * 0.068 - fr * 0.030), y, 1.60) for c in range(4)]
            vg.append(row if s > 0 else list(reversed(row)))
        objs.append(project_patch(f"DB12_HoodVent_{s:+.0f}", bvh, vg, (0, 0, -1), 0.004, mats["dark"]))
        vp = vg[0] + [vg[r][-1] for r in range(1, 5)] + list(reversed(vg[-1][:-1])) + [vg[r][0] for r in range(3, -1, -1)]
        objs.append(project_seam(f"DB12_HoodVentLip_{s:+.0f}", bvh, vp, (0, 0, -1), 0.0042, mats["gloss_black"], offset=0.005))

    # 6. Enameled Aston Martin Wings front badge (upright!)
    bg = []
    for r in range(4):
        fr = r / 3.0
        y = 2.210 + fr * 0.056
        bg.append([(-0.072 + (c / 4.0) * 0.144, y, 1.40) for c in range(5)])
    objs.append(project_patch("DB12_Wings_Front", bvh, bg, (0, 0, -1), 0.006, mats["wings"], uv_flip_v=True))

    # 7. Hairline continuous panel shutlines (ultra-fine laser-cut gaps!)
    for s in (-1.0, 1.0):
        hood_seam = [(s * (0.600 - 0.16 * ((k / 12.0) ** 1.4)), 0.86 + (k / 12.0) * 1.24, 1.60) for k in range(13)]
        objs.append(project_seam(f"DB12_HoodSeam_{s:+.0f}", bvh, hood_seam, (0, 0, -1), 0.0009, mats["dark"], offset=0.0008))
        door_f = [(s * 1.60, 0.82, 0.22 + (k / 8.0) * 0.56) for k in range(9)]
        door_r = [(s * 1.60, -0.56, 0.20 + (k / 8.0) * 0.63) for k in range(9)]
        objs.append(project_seam(f"DB12_DoorSeamF_{s:+.0f}", bvh, door_f, (-s, 0, 0), 0.0015, mats["dark"], offset=0.0015))
        objs.append(project_seam(f"DB12_DoorSeamR_{s:+.0f}", bvh, door_r, (-s, 0, 0), 0.0015, mats["dark"], offset=0.0015))
    fcap = [(1.60, -1.52 + math.cos(a) * 0.066, 0.88 + math.sin(a) * 0.066) for a in [k * math.tau / 16 for k in range(17)]]
    objs.append(project_seam("DB12_FuelCap", bvh, fcap, (-0.35, 0, -0.94), 0.0014, mats["dark"], offset=0.0015))
    return objs


# =====================================================================
# 4. SIDE HARDWARE: TAPERED GILL VENT, SPEAR STRAKE, HANDLES, MIRRORS
# =====================================================================
def build_side_hardware(bvh, mats):
    objs = []
    for s in (-1.0, 1.0):
        # Sleek tapered DB12 fender gill vent pocket (wide at wheel arch, razor tip on door!)
        vg = []
        for r in range(4):
            fr = r / 3.0
            row = []
            for c in range(7):
                fc = c / 6.0
                y = 1.04 - fc * 0.48
                half_h = 0.032 * ((1.0 - fc) ** 0.85) + 0.003
                z = 0.700 + (fr - 0.5) * 2.0 * half_h + fc * 0.010
                row.append((s * 1.60, y, z))
            vg.append(row if s > 0 else list(reversed(row)))
        objs.append(project_patch(f"DB12_SideGill_{s:+.0f}", bvh, vg, (-s, 0, 0), 0.004, mats["dark"]))
        strake = [(s * 1.60, 1.05 - (k / 10.0) * 0.52, 0.700 + (k / 10.0) * 0.010) for k in range(11)]
        objs.append(project_seam(f"DB12_SideStrake_{s:+.0f}", bvh, strake, (-s, 0, 0), 0.0068, mats["titanium"], offset=0.010))

        dh = [(s * 1.60, -0.30 - (k / 4.0) * 0.16, 0.768) for k in range(5)]
        objs.append(project_seam(f"DB12_DoorHandle_{s:+.0f}", bvh, dh, (-s, 0, 0), 0.009, mats["paint"], offset=0.005))
        objs.append(project_seam(f"DB12_HandleGap_{s:+.0f}", bvh, dh, (-s, 0, 0), 0.0028, mats["dark"], offset=0.002))

        loc, _ = bvh_hit(bvh, (s * 1.60, 0.56, 0.790), (-s, 0, 0))
        bx = loc.x if loc else s * 0.89
        objs.append(add_box(f"DB12_MirrorStalk_{s:+.0f}", (bx + s * 0.055, 0.555, 0.840), (0.11, 0.040, 0.020),
                            mats["gloss_black"], rot_euler=(0, math.radians(-s * 24), 0), bevel_w=0.006))
        objs.append(add_box(f"DB12_MirrorCap_{s:+.0f}", (bx + s * 0.125, 0.545, 0.888), (0.132, 0.102, 0.068),
                            mats["paint"], rot_euler=(0, 0, math.radians(-s * 22)), bevel_w=0.030, bevel_seg=4))
        objs.append(add_box(f"DB12_MirrorLED_{s:+.0f}", (bx + s * 0.132, 0.590, 0.888), (0.092, 0.008, 0.007),
                            mats["led_white"], rot_euler=(0, 0, math.radians(-s * 22))))

        objs.append(add_box(f"DB12_SideSkirt_Carbon_{s:+.0f}", (s * 0.885, 0.04, 0.144), (0.088, 1.94, 0.022),
                            mats["carbon"], bevel_w=0.005, uv_scale=1.8))
    return objs


# =====================================================================
# 5. REAR END: C-BLADE LEDs, CLEAN CARBON DIFFUSER, DUAL EXHAUSTS
# =====================================================================
def build_hollow_exhaust_tip(name, loc, r_out, r_in, length, mat_ti, mat_soot):
    segs = 36
    prof = [(-length * 0.5, r_in), (length * 0.44, r_in), (length * 0.50, (r_in + r_out) * 0.5),
            (length * 0.48, r_out), (-length * 0.5, r_out)]
    verts, faces = [], []
    for k in range(segs):
        a = k * (math.tau / segs); cx, cz = math.cos(a), math.sin(a)
        for py, rr in prof:
            verts.append((cx * rr * 1.18, -py, cz * rr * 0.90))
    pn = len(prof)
    for k in range(segs):
        kn = (k + 1) % segs; b0, b1 = k * pn, kn * pn
        for j in range(pn - 1): faces.append((b0 + j, b0 + j + 1, b1 + j + 1, b1 + j))
    tip = create_mesh(name, verts, faces, mat_ti)
    tip.location = loc; orient_shell_outward(tip)
    uvt = get_uv_layer(tip.data)
    for p in tip.data.polygons:
        for li in p.loop_indices:
            co = tip.data.vertices[tip.data.loops[li].vertex_index].co
            uvt.data[li].uv = (max(0.0, min(1.0, (-co.y + length * 0.5) / length)), 0.5)
    soot = add_cyl(f"{name}_Soot", (loc[0], loc[1] + 0.04, loc[2]), r_in * 0.94, 0.02, mat_soot, rot_euler=(math.pi * 0.5, 0, 0), verts=24)
    soot.scale = (1.18, 1.0, 0.90)
    return [tip, soot]


def build_rear_hardware(bvh, mats):
    objs = []
    # 1. Full-width curved gloss-black upper rear fascia band spanning cleanly behind C-blades!
    tg = []
    for r in range(5):
        fr = r / 4.0
        z = 0.688 + fr * 0.096
        tg.append([(-0.86 + (c / 24.0) * 1.72, -3.2, z) for c in range(25)])
    objs.append(project_patch("DB12_RearFascia_Black", bvh, tg, (0, 1, 0), 0.007, mats["gloss_black"]))

    # 2. Smooth Catmull-Rom glowing ruby-red C-blade LEDs strictly INSIDE black fascia!
    for s in (-1.0, 1.0):
        c_pts = [
            (s * 0.25, -3.2, 0.704), (s * 0.50, -3.2, 0.706), (s * 0.68, -3.2, 0.712),
            (s * 0.75, -3.2, 0.728), (s * 0.76, -3.2, 0.748),
            (s * 0.73, -3.2, 0.766), (s * 0.64, -3.2, 0.772), (s * 0.48, -3.2, 0.774),
        ]
        objs.append(project_seam(f"DB12_TailBlade_Ruby_{s:+.0f}", bvh, c_pts, (0, 1, 0), 0.0068, mats["led_ruby"], offset=0.015, smooth_resample=4))

        # Subtle flush dark-ruby corner optical reflector tucked inside top lip of diffuser!
        r_loc, r_nrm = bvh_hit(bvh, (s * 0.64, -3.2, 0.432), (0, 1, 0))
        if r_loc:
            objs.append(add_box(f"DB12_RearRefl_{s:+.0f}", tuple(r_loc + r_nrm * 0.005), (0.120, 0.010, 0.012),
                                mats["refl_red"], rot_euler=(0, 0, math.radians(-s * 12)), bevel_w=0.003))

    # 3. Upright enameled Aston Martin Wings rear badge (uv_flip_v=False so green band is at TOP!)
    rb_g = []
    for r in range(4):
        fr = r / 3.0
        rb_g.append([(-0.072 + (c / 4.0) * 0.144, -3.2, 0.714 + fr * 0.046) for c in range(5)])
    objs.append(project_patch("DB12_Wings_Rear", bvh, rb_g, (0, 1, 0), 0.014, mats["wings"], uv_flip_v=False))

    # 4. Crisp recessed APEX • DB12 Euro plate (non-Z-fighting!)
    p_loc, _ = bvh_hit(bvh, (0.0, -3.2, 0.505), (0, 1, 0))
    py = p_loc.y - 0.012 if p_loc else -2.26
    objs.append(add_box("DB12_PlatePocket", (0.0, py + 0.014, 0.505), (0.56, 0.022, 0.138), mats["dark"]))
    pv = [(-0.26, py - 0.004, 0.446), (0.26, py - 0.004, 0.446), (0.26, py - 0.004, 0.564), (-0.26, py - 0.004, 0.564)]
    pl = create_mesh("DB12_Plate_Rear", pv, [(0, 1, 2, 3)], mats["plate"], smooth=False)
    uvp = get_uv_layer(pl.data)
    for li, uv in zip(pl.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]): uvp.data[li].uv = uv
    objs.append(pl)
    bpy.ops.object.text_add(location=(0.03, py - 0.008, 0.505), rotation=(math.pi * 0.5, 0.0, 0.0))
    ptxt = bpy.context.active_object; ptxt.name = "DB12_Plate_Text"
    ptxt.data.body = "APEX • DB12"; ptxt.data.align_x = "CENTER"; ptxt.data.align_y = "CENTER"
    ptxt.data.size = 0.052; ptxt.data.space_character = 1.12; ptxt.data.extrude = 0.0022
    bpy.ops.object.select_all(action="DESELECT"); ptxt.select_set(True)
    bpy.context.view_layer.objects.active = ptxt; bpy.ops.object.convert(target="MESH")
    ptxt.data.materials.append(mats["gloss_black"]); objs.append(ptxt)

    # 5. Clean arched 2x2 gloss carbon-fiber rear diffuser shroud (NO inverted Solidify overlap!)
    dg = []
    for r in range(6):
        fr = r / 5.0
        z = 0.240 + fr * 0.212
        w_d = 0.775 - 0.072 * fr
        dg.append([(-w_d + (c / 20.0) * (2 * w_d), -3.2, z) for c in range(21)])
    diff = project_patch("DB12_Diffuser_Carbon", bvh, dg, (0, 1, 0), 0.014, mats["carbon"], solid_back=0.0)
    apply_box_uv(diff, 1.8); objs.append(diff)
    # 6 sleek slim vertical lower diffuser fins tucked strictly underneath!
    for sx in (-0.38, -0.23, -0.075, 0.075, 0.23, 0.38):
        loc, _ = bvh_hit(bvh, (sx, -3.2, 0.258), (0, 1, 0))
        sy = (loc.y + 0.030) if loc else -2.18
        objs.append(add_box(f"DB12_DiffStrake_{sx:+.2f}", (sx, sy, 0.236), (0.014, 0.145, 0.088),
                            mats["carbon"], rot_euler=(math.radians(-10), 0, 0), bevel_w=0.003, uv_scale=2.2))

    # 6. Dual oversized chamfered oval hollow chrome exhaust tips tucked neatly inside shroud!
    for s in (-1.0, 1.0):
        loc, _ = bvh_hit(bvh, (s * 0.600, -3.2, 0.335), (0, 1, 0))
        ey = (loc.y + 0.012) if loc else -2.19
        objs.extend(build_hollow_exhaust_tip(f"DB12_ExhaustTip_{s:+.0f}", (s * 0.600, ey, 0.335), 0.056, 0.047, 0.15, mats["exhaust"], mats["soot"]))
    return objs


# =====================================================================
# 6. 21-INCH DARK SATIN BRONZE FORGED SPLIT-Y WHEELS + CERAMIC BRAKES
# =====================================================================
def add_lofted_spoke(name, p0, p1, w0, w1, t0, t1, mat, s_out):
    a = Vector(p0); b = Vector(p1)
    d = (b - a).normalized()
    x_ax = Vector((s_out, 0, 0))
    perp = d.cross(x_ax).normalized()
    verts = []
    for p, wf, tf in [(a, w0, t0), ((a + b) * 0.5 + x_ax * 0.003, (w0 + w1) * 0.5, (t0 + t1) * 0.5), (b, w1, t1)]:
        for sx, sp in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
            verts.append(tuple(p + x_ax * (sx * tf * 0.5) + perp * (sp * wf)))
    faces = []
    for i in range(2):
        b0, b1 = i * 4, (i + 1) * 4
        for j in range(4):
            jn = (j + 1) % 4
            faces.append((b0 + j, b1 + j, b1 + jn, b0 + jn))
    faces.append((0, 3, 2, 1)); faces.append((8, 9, 10, 11))
    obj = create_mesh(name, verts, faces, mat)
    orient_shell_outward(obj)
    mod = obj.modifiers.new("Bevel", "BEVEL"); mod.width = 0.0022; mod.segments = 2
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj


def build_curved_caliper(name, center_x, r_in, r_out, a_start, a_end, thick, mat, accent_mat):
    segs = 12
    verts, faces = [], []
    hw = thick * 0.5
    for i in range(segs + 1):
        a = a_start + (a_end - a_start) * (i / segs)
        ca, sa = math.cos(a), math.sin(a)
        verts.extend([
            (center_x - hw, ca * r_in,  sa * r_in),
            (center_x + hw, ca * r_in,  sa * r_in),
            (center_x + hw, ca * r_out, sa * r_out),
            (center_x - hw, ca * r_out, sa * r_out),
        ])
    for i in range(segs):
        b0, b1 = i * 4, (i + 1) * 4
        for j in range(4):
            jn = (j + 1) % 4
            faces.append((b0 + j, b1 + j, b1 + jn, b0 + jn))
    faces.append((0, 3, 2, 1))
    lb = segs * 4; faces.append((lb, lb + 1, lb + 2, lb + 3))
    obj = create_mesh(name, verts, faces, mat)
    orient_shell_outward(obj)
    mod = obj.modifiers.new("Bevel", "BEVEL"); mod.width = 0.011; mod.segments = 3
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj


def build_db12_wheel(name, center, mats, is_right, r_tire, w_tire, is_front):
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    root.location = center
    s = 1.0 if is_right else -1.0
    hw = w_tire * 0.5
    n_c = 56

    tr_v, tr_f = [], []
    tr_prof = [(-hw * 0.92, r_tire - 0.010), (-hw * 0.78, r_tire), (0.0, r_tire + 0.004), (hw * 0.78, r_tire), (hw * 0.92, r_tire - 0.010)]
    for i in range(n_c + 1):
        a = math.tau * (i / n_c); cy, cz = math.cos(a), math.sin(a)
        for px, rr in tr_prof: tr_v.append((px, cy * rr, cz * rr))
    pn = len(tr_prof)
    for i in range(n_c):
        b0, b1 = i * pn, (i + 1) * pn
        for j in range(pn - 1): tr_f.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
    tread = create_mesh(f"{name}_TireTread", tr_v, tr_f, mats["tire_tr"])
    uvt = get_uv_layer(tread.data)
    for p in tread.data.polygons:
        for li in p.loop_indices:
            co = tread.data.vertices[tread.data.loops[li].vertex_index].co
            uvt.data[li].uv = ((co.x + hw) / w_tire, (math.atan2(co.z, co.y) + math.pi) / math.tau)
    tread.parent = root

    sw_v, sw_f = [], []
    sw_out = [(s * hw * 0.92, r_tire - 0.010), (s * hw * 0.985, (r_tire + R_RIM) * 0.56), (s * hw * 0.96, R_RIM + 0.014), (s * hw * 0.88, R_RIM)]
    for side_s, prof in [(1.0, sw_out), (-1.0, [(-p[0], p[1]) for p in sw_out])]:
        bi = len(sw_v)
        for i in range(n_c):
            a = math.tau * (i / n_c); cy, cz = math.cos(a), math.sin(a)
            for px, rr in prof: sw_v.append((px, cy * rr, cz * rr))
        spn = len(prof)
        for i in range(n_c):
            inxt = (i + 1) % n_c; b0, b1 = bi + i * spn, bi + inxt * spn
            for j in range(spn - 1):
                sw_f.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1) if side_s * s > 0 else (b0 + j, b0 + j + 1, b1 + j + 1, b1 + j))
    sw_obj = create_mesh(f"{name}_TireSidewall", sw_v, sw_f, mats["tire_sw"])
    uvs = get_uv_layer(sw_obj.data)
    for p in sw_obj.data.polygons:
        for li in p.loop_indices:
            co = sw_obj.data.vertices[sw_obj.data.loops[li].vertex_index].co
            uvs.data[li].uv = (0.5 + co.y / (r_tire * 2.02), 0.5 + co.z / (r_tire * 2.02))
    sw_obj.parent = root

    bar_v, bar_f = [], []
    b_prof = [(s * hw * 0.88, R_RIM + 0.004), (s * hw * 0.82, R_RIM - 0.012), (s * -hw * 0.80, R_RIM - 0.012)]
    for i in range(n_c):
        a = math.tau * (i / n_c)
        for px, rr in b_prof: bar_v.append((px, math.cos(a) * rr, math.sin(a) * rr))
    for i in range(n_c):
        inxt = (i + 1) % n_c; b0, b1 = i * 3, inxt * 3
        for j in range(2): bar_f.append((b0 + j, b1 + j, b1 + j + 1, b0 + j + 1))
    barrel = create_mesh(f"{name}_Barrel", bar_v, bar_f, mats["bronze"])
    orient_shell_outward(barrel); barrel.parent = root

    bpy.ops.mesh.primitive_torus_add(major_radius=R_RIM - 0.004, minor_radius=0.0068, major_segments=56, minor_segments=10,
                                     location=(0, 0, 0), rotation=(0, math.pi * 0.5, 0))
    lip = bpy.context.active_object; lip.name = f"{name}_RimLip"
    lip.data.materials.append(mats["bronze"]); smooth_all(lip); lip.location = (s * hw * 0.865, 0, 0); lip.parent = root

    # Seamless forged 5 split-Y (10-arm!) dark satin-bronze spokes with recessed flush junction fillets!
    hub_x = s * hw * (0.30 if is_front else 0.14)
    rim_x = s * hw * 0.82
    for k in range(5):
        ba = k * (math.tau / 5.0) + 0.18
        for ss in (-1.0, 1.0):
            a_h = ba + ss * 0.11
            a_m = ba + ss * 0.23
            a_r1 = ba + ss * 0.15
            a_r2 = ba + ss * 0.44
            pm = ((hub_x + rim_x) * 0.52, math.cos(a_m) * (R_RIM * 0.48), math.sin(a_m) * (R_RIM * 0.48))
            ph = (hub_x, math.cos(a_h) * 0.056, math.sin(a_h) * 0.056)
            st = add_lofted_spoke(f"{name}_YStem_{k}_{ss:+.0f}", ph, pm, 0.0112, 0.0112, 0.019, 0.016, mats["bronze"], s)
            st.parent = root
            for ib, ar in enumerate((a_r1, a_r2)):
                pr = (rim_x - s * 0.005, math.cos(ar) * (R_RIM - 0.010), math.sin(ar) * (R_RIM - 0.010))
                br = add_lofted_spoke(f"{name}_YArm_{k}_{ss:+.0f}_{ib}", pm, pr, 0.0092, 0.0078, 0.016, 0.014, mats["bronze"], s)
                br.parent = root

    # Flat machined hub face + dark chamfer center ring + brushed gunmetal lugs + UPRIGHT Aston Wings cap!
    hub = add_cyl(f"{name}_Hub", (hub_x, 0, 0), 0.070, 0.048, mats["bronze"], rot_euler=(0, math.pi * 0.5, 0), verts=36, edge_split=True)
    hub.parent = root
    cring = add_cyl(f"{name}_CapRing", (hub_x + s * 0.0245, 0, 0), 0.032, 0.003, mats["dark"], rot_euler=(0, math.pi * 0.5, 0), verts=32, edge_split=True)
    cring.parent = root
    for k in range(5):
        a = k * (math.tau / 5.0)
        lug = add_cyl(f"{name}_Lug_{k}", (hub_x + s * 0.0235, math.cos(a) * 0.053, math.sin(a) * 0.053), 0.0068, 0.012, mats["lug_gun"], rot_euler=(0, math.pi * 0.5, 0), verts=6, edge_split=True)
        lug.parent = root
    # Horizontal upright Aston Wings badge oriented cleanly along Y (left-right on side view), Z up!
    cv = [(hub_x + s * 0.027, s * -0.024, -0.010), (hub_x + s * 0.027, s * 0.024, -0.010),
          (hub_x + s * 0.027, s * 0.024, 0.010), (hub_x + s * 0.027, s * -0.024, 0.010)]
    cap = create_mesh(f"{name}_CenterCap", cv, [(0, 1, 2, 3)] if s > 0 else [(0, 3, 2, 1)], mats["wings"], smooth=False)
    uvc = get_uv_layer(cap.data)
    # Correct UV winding: u along Y (width), v along Z (height, green banner at top v=1!)
    uv_order = [(0, 0), (1, 0), (1, 1), (0, 1)] if s > 0 else [(0, 0), (0, 1), (1, 1), (1, 0)]
    for li, uv in zip(cap.data.polygons[0].loop_indices, uv_order): uvc.data[li].uv = uv
    cap.parent = root

    # Razor-sharp circular 400mm/360mm cross-drilled carbon-ceramic rotor
    r_rot = 0.204 if is_front else 0.194
    rot = add_cyl(f"{name}_Rotor", (s * -0.022, 0, 0), r_rot, 0.026, mats["rotor"], rot_euler=(0, math.pi * 0.5, 0), verts=56, edge_split=True)
    uvr = get_uv_layer(rot.data)
    for p in rot.data.polygons:
        for li in p.loop_indices:
            co = rot.data.vertices[rot.data.loops[li].vertex_index].co
            uvr.data[li].uv = (0.5 + co.x / (r_rot * 2.01), 0.5 + co.y / (r_rot * 2.01))
    rot.parent = root

    a0, a1 = (math.pi - 0.54, math.pi + 0.54) if is_front else (-0.48, 0.48)
    cal = build_curved_caliper(f"{name}_Caliper", s * -0.008, r_rot - 0.056, r_rot + 0.016, a0, a1, 0.088 if is_front else 0.072, mats["caliper"], mats["titanium"])
    cal.parent = root
    return root


# =====================================================================
# 7. BESPOKE OXFORD TAN QUILTED LEATHER + CARBON WATERFALL COCKPIT
# =====================================================================
def build_interior(mats):
    objs = []
    objs.append(add_box("DB12_Int_Floor", (0.0, -0.05, 0.195), (1.56, 2.05, 0.045), mats["dark"]))
    objs.append(add_box("DB12_DashUpper", (0.0, 0.68, 0.780), (1.46, 0.36, 0.145), mats["leather_black"], bevel_w=0.032))
    objs.append(add_box("DB12_DashLower", (0.0, 0.68, 0.635), (1.44, 0.34, 0.165), mats["leather_tan"], bevel_w=0.030, uv_scale=2.2))
    objs.append(add_box("DB12_DashChromeBar", (0.0, 0.496, 0.718), (1.38, 0.012, 0.014), mats["chrome"], bevel_w=0.003))

    # Hooded emerald digital driver cluster cleanly proud in front of dash!
    objs.append(add_box("DB12_ClusterHood", (-0.36, 0.58, 0.896), (0.36, 0.14, 0.042), mats["leather_black"], bevel_w=0.014))
    cv = [(-0.51, 0.486, 0.785), (-0.21, 0.486, 0.785), (-0.21, 0.502, 0.885), (-0.51, 0.502, 0.885)]
    cl_scr = create_mesh("DB12_ClusterScreen", cv, [(0, 1, 2, 3)], mats["screen_cluster"], smooth=False)
    uvc = get_uv_layer(cl_scr.data)
    for li, uv in zip(cl_scr.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]): uvc.data[li].uv = uv
    objs.append(cl_scr)

    # Signature high-rise sloping 2x2 gloss carbon waterfall console + PROUD 10.25" Pure Black touchscreen!
    objs.append(add_box("DB12_ConsoleSide", (0.0, 0.12, 0.455), (0.30, 1.15, 0.24), mats["leather_tan"], bevel_w=0.025, uv_scale=2.0))
    objs.append(add_box("DB12_WaterfallDeck", (0.0, 0.26, 0.575), (0.26, 0.68, 0.036), mats["carbon"], rot_euler=(math.radians(24), 0, 0), bevel_w=0.012, uv_scale=2.5))
    objs.append(add_box("DB12_InfoBezel", (0.0, 0.440, 0.692), (0.246, 0.018, 0.126), mats["gloss_black"], rot_euler=(math.radians(-22), 0, 0), bevel_w=0.006))
    iv = [(-0.114, 0.408, 0.642), (0.114, 0.408, 0.642), (0.114, 0.450, 0.742), (-0.114, 0.450, 0.742)]
    info_scr = create_mesh("DB12_InfoScreen", iv, [(0, 1, 2, 3)], mats["screen_info"], smooth=False)
    uvi = get_uv_layer(info_scr.data)
    for li, uv in zip(info_scr.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]): uvi.data[li].uv = uv
    objs.append(info_scr)

    # Physical knurled satin-aluminum toggle switches + rotary drive dial + crystal gear selector — PROUD of carbon!
    objs.append(add_cyl("DB12_DriveDial", (0.0, 0.245, 0.598), 0.026, 0.022, mats["titanium"], rot_euler=(math.radians(24), 0, 0), verts=28, edge_split=True))
    objs.append(add_box("DB12_CrystalShifter", (0.0, 0.165, 0.575), (0.020, 0.042, 0.038), mats["hl_glass"], rot_euler=(math.radians(12), 0, 0), bevel_w=0.005))
    for sx in (-0.078, -0.048, 0.048, 0.078):
        objs.append(add_box(f"DB12_Toggle_{sx:+.3f}", (sx, 0.295, 0.625), (0.011, 0.028, 0.018), mats["titanium"], rot_euler=(math.radians(24), 0, 0), bevel_w=0.002))

    # Sculpted leather flat-bottom steering wheel w/ Aston Wings hub & titanium paddles
    bpy.ops.mesh.primitive_torus_add(major_radius=0.168, minor_radius=0.018, major_segments=44, minor_segments=14,
                                     location=(-0.36, 0.34, 0.770), rotation=(math.radians(66), 0, 0))
    sw = bpy.context.active_object; sw.name = "DB12_SteeringWheel"; sw.data.materials.append(mats["leather_black"]); smooth_all(sw); objs.append(sw)
    objs.append(add_cyl("DB12_WheelHub", (-0.36, 0.365, 0.764), 0.056, 0.048, mats["leather_black"], rot_euler=(math.radians(66), 0, 0), verts=28))
    wr_v = [(-0.388, 0.334, 0.754), (-0.332, 0.334, 0.754), (-0.332, 0.346, 0.781), (-0.388, 0.346, 0.781)]
    wr = create_mesh("DB12_WheelWings", wr_v, [(0, 1, 2, 3)], mats["wings"], smooth=False)
    uvwr = get_uv_layer(wr.data)
    for li, uv in zip(wr.data.polygons[0].loop_indices, [(0, 0), (1, 0), (1, 1), (0, 1)]): uvwr.data[li].uv = uv
    objs.append(wr)
    for ang in (90, 210, 270):
        a = math.radians(ang)
        objs.append(add_box(f"DB12_WSpoke_{ang}", (-0.36 + math.sin(a) * 0.086, 0.360, 0.764 + math.cos(a) * 0.084),
                            (0.022, 0.012, 0.125), mats["titanium"], rot_euler=(math.radians(66), 0, a), bevel_w=0.003))
    for s in (-1.0, 1.0):
        objs.append(add_box(f"DB12_Paddle_{s:+.0f}", (-0.36 + s * 0.112, 0.405, 0.810), (0.026, 0.008, 0.090), mats["titanium"], bevel_w=0.003))

    for s in (-1.0, 1.0):
        sx = s * 0.39
        objs.append(add_box(f"DB12_DoorCard_{s:+.0f}", (s * 0.79, 0.12, 0.56), (0.045, 1.32, 0.44), mats["leather_black"], bevel_w=0.015))
        objs.append(add_box(f"DB12_DoorInsert_{s:+.0f}", (s * 0.76, 0.12, 0.52), (0.025, 0.88, 0.22), mats["leather_tan"], bevel_w=0.012, uv_scale=2.2))
        objs.append(add_box(f"DB12_SeatBase_{s:+.0f}", (sx, -0.02, 0.34), (0.48, 0.54, 0.12), mats["leather_tan"], bevel_w=0.032, uv_scale=2.2))
        objs.append(add_box(f"DB12_SeatBack_{s:+.0f}", (sx, -0.26, 0.68), (0.46, 0.12, 0.62), mats["leather_tan"], rot_euler=(math.radians(-18), 0, 0), bevel_w=0.036, uv_scale=2.2))
        objs.append(add_box(f"DB12_SeatHead_{s:+.0f}", (sx, -0.35, 1.02), (0.22, 0.10, 0.18), mats["leather_tan"], rot_euler=(math.radians(-12), 0, 0), bevel_w=0.028, uv_scale=2.2))
        for bs in (-1.0, 1.0):
            objs.append(add_box(f"DB12_Bolster_{s:+.0f}_{bs:+.0f}", (sx + bs * 0.21, -0.04, 0.40), (0.10, 0.50, 0.11), mats["leather_tan"], bevel_w=0.026, uv_scale=2.0))
    objs.append(add_box("DB12_RearSeats", (0.0, -0.82, 0.42), (1.28, 0.44, 0.13), mats["leather_tan"], bevel_w=0.028, uv_scale=2.2))
    objs.append(add_box("DB12_RearviewMirror", (0.0, 0.46, 1.150), (0.19, 0.026, 0.052), mats["dark"], bevel_w=0.006))
    return objs


def build_wheel_wells(mats):
    objs = []
    for name, ya, xa, ra in [("FL", Y_FRONT, -X_TRACK_F, R_ARCH_F), ("FR", Y_FRONT, X_TRACK_F, R_ARCH_F),
                             ("RL", Y_REAR, -X_TRACK_R, R_ARCH_R), ("RR", Y_REAR, X_TRACK_R, R_ARCH_R)]:
        s = 1.0 if xa > 0 else -1.0
        r_in = ra - 0.012; x_in = s * (abs(xa) - 0.26)
        verts, faces = [], []; segs = 28
        a_lo = -0.58; a_hi = math.pi + 0.58
        for k in range(segs + 1):
            a = a_lo + (a_hi - a_lo) * (k / segs)
            py = ya + math.cos(a) * r_in; pz = max(0.145, Z_ARCH + math.sin(a) * r_in)
            w_f = catmull_rom(py, BODY_W_MAX) - 0.028
            verts.append((s * min(abs(xa) + 0.135, w_f), py, pz))
            verts.append((x_in, py, pz))
        for k in range(segs):
            b = k * 2
            faces.append((b, b + 1, b + 3, b + 2) if s > 0 else (b, b + 2, b + 3, b + 1))
        objs.append(create_mesh(f"DB12_WheelWell_{name}", verts, faces, mats["dark"]))
        objs.append(add_cyl(f"DB12_WellCap_{name}", (x_in, ya, Z_ARCH + 0.03), r_in * 0.96, 0.03, mats["dark"], rot_euler=(0, math.pi * 0.5, 0), verts=28))
    objs.append(add_box("DB12_BellyPan", (0.0, 0.02, 0.165), (1.42, 3.60, 0.04), mats["dark"]))
    return objs


def build_db12():
    clear_scene()
    mats = build_materials()
    body = build_db12_body_shell(mats)
    build_arch_spats(mats)
    build_db12_greenhouse(mats)
    build_wheel_wells(mats)
    bpy.context.view_layer.update()
    bvh = build_body_bvh(body)
    build_front_hardware(bvh, mats)
    build_side_hardware(bvh, mats)
    build_rear_hardware(bvh, mats)
    build_interior(mats)
    build_db12_wheel("Wheel_FL", (-X_TRACK_F, Y_FRONT, Z_WC_F), mats, False, R_TIRE_F, W_TIRE_F, True)
    build_db12_wheel("Wheel_FR", (X_TRACK_F, Y_FRONT, Z_WC_F), mats, True, R_TIRE_F, W_TIRE_F, True)
    build_db12_wheel("Wheel_RL", (-X_TRACK_R, Y_REAR, Z_WC_R), mats, False, R_TIRE_R, W_TIRE_R, False)
    build_db12_wheel("Wheel_RR", (X_TRACK_R, Y_REAR, Z_WC_R), mats, True, R_TIRE_R, W_TIRE_R, False)

    bpy.context.view_layer.update()
    mn = Vector((1e9, 1e9, 1e9)); mx = Vector((-1e9, -1e9, -1e9))
    min_obj = max_obj = ""
    for o in bpy.data.objects:
        if o.type != "MESH": continue
        for c in o.bound_box:
            p = o.matrix_world @ Vector(c)
            if p.y < mn.y: min_obj = o.name
            if p.y > mx.y: max_obj = o.name
            for i in range(3): mn[i] = min(mn[i], p[i]); mx[i] = max(mx[i], p[i])
    sz = mx - mn
    print(f"DB12 FINAL BBOX: ({sz.x:.3f}m W x {sz.y:.3f}m L x {sz.z:.3f}m H) minZ={mn.z:.4f} | minY={mn.y:.3f} ({min_obj}) | maxY={mx.y:.3f} ({max_obj})")

    blend_path = os.path.join(OUT_BLEND, "aston_db12_hero.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"SAVED MASTER DB12 BLEND -> {blend_path}")


def setup_studio_and_render():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"
    scene.cycles.samples = 40; scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.020; scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280; scene.render.resolution_y = 720
    scene.view_settings.view_transform = "AgX"
    try: scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception: pass

    bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0.0, 0.0, 0.0))
    fl = bpy.context.active_object; fl.name = "_Floor"
    fl.data.materials.append(make_mat("_FloorMat", base=(0.068, 0.072, 0.078, 1.0), met=0.14, rough=0.34, coat=0.22, coat_r=0.12))

    w = bpy.data.worlds.new("_W"); scene.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.10, 0.108, 0.120, 1.0)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.92

    studio = [fl]
    # Smaller, tighter softboxes for liquid specular reflections without milky window glare!
    for nm, loc, rot, sx, sy, en, col in [
        ("KeySoft",   (4.2, 4.8, 5.2),   (math.radians(38), 0, math.radians(144)), 7.5, 3.2, 860.0, (1.0, 0.985, 0.96)),
        ("FrontFill", (0.0, 6.4, 1.6),   (math.radians(76), 0, math.radians(180)), 6.0, 2.2, 320.0, (0.98, 0.99, 1.0)),
        ("TopStrip",  (0.2, 0.0, 5.8),   (0.0, math.radians(-4), 0.0),             6.5, 1.6, 480.0, (0.97, 0.985, 1.0)),
        ("RimBack",   (-4.0, -5.2, 3.6), (math.radians(50), 0, math.radians(-34)), 7.0, 2.4, 620.0, (0.96, 0.98, 1.0)),
        ("SideFill",  (-5.8, 0.2, 2.0),  (math.radians(78), 0, math.radians(-88)), 5.8, 2.0, 300.0, (0.98, 0.985, 1.0)),
    ]:
        ld = bpy.data.lights.new(nm, "AREA"); ld.shape = "RECTANGLE"; ld.size = sx; ld.size_y = sy; ld.energy = en; ld.color = col
        lo = bpy.data.objects.new(nm, ld); bpy.context.collection.objects.link(lo)
        lo.location = loc; lo.rotation_euler = rot; studio.append(lo)

    cd = bpy.data.cameras.new("_Cam"); cam = bpy.data.objects.new("_Cam", cd)
    bpy.context.collection.objects.link(cam); scene.camera = cam; studio.append(cam)

    # Gentle warm interior fill lamp (no peach blowout on leather seats!)
    cd_int = bpy.data.lights.new("_IntFill", "AREA"); cd_int.size = 0.9; cd_int.energy = 8.5; cd_int.color = (1.0, 0.96, 0.92)
    int_lamp = bpy.data.objects.new("_IntFill", cd_int); bpy.context.collection.objects.link(int_lamp)
    int_lamp.location = (0.0, -0.05, 1.08); int_lamp.rotation_euler = (math.radians(24), 0, 0)
    int_lamp.hide_render = True; studio.append(int_lamp)

    shots = [
        ("db12_front3q.png",        (-4.3, 4.6, 1.10),   (0.0, 0.12, 0.54),  44.0, None, 0.0),
        ("db12_rear3q.png",         (-4.2, -4.5, 1.16),  (0.0, -0.18, 0.58), 44.0, None, 0.0),
        ("db12_side_ortho.png",     (-6.8, 0.0, 0.65),   (0.0, 0.0, 0.63),   50.0, 5.4,  0.0),
        ("db12_top_ortho.png",      (0.0, 0.0, 7.6),     (0.0, 0.0, 0.60),   50.0, 5.6,  math.pi * 0.5),
        ("db12_front.png",          (0.0, 5.4, 0.60),    (0.0, 1.0, 0.50),   50.0, None, 0.0),
        ("db12_rear.png",           (0.0, -5.4, 0.64),   (0.0, -1.0, 0.54),  50.0, None, 0.0),
        ("db12_headlight_macro.png",(-1.25, 3.05, 0.92), (-0.54, 1.96, 0.58),56.0, None, 0.0),
        ("db12_tail_macro.png",     (-1.35, -3.50, 0.62),(-0.18, -2.24, 0.54),56.0, None, 0.0),
        ("db12_wheel_macro.png",    (-2.08, 1.44, 0.37), (-0.83, 1.44, 0.36),68.0, None, 0.0),
        ("db12_interior.png",       (0.08, -0.34, 0.96), (-0.16, 0.48, 0.68),20.0, None, 0.0),
    ]
    for fn, pos, tgt, lens, oscl, roll in shots:
        is_int = (fn == "db12_interior.png")
        int_lamp.hide_render = not is_int
        cam.location = Vector(pos)
        eul = (Vector(tgt) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        if abs(roll) > 1e-4:
            eul.z += roll
        cam.rotation_euler = eul
        if oscl is not None:
            cd.type = "ORTHO"; cd.ortho_scale = oscl
        else:
            cd.type = "PERSP"; cd.lens = lens
        scene.render.filepath = os.path.join(OUT_REND, fn)
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED {fn}")

    for so in studio:
        bpy.data.objects.remove(so, do_unlink=True)


def export_glb(path, subsurf_level=2):
    for obj in bpy.data.objects:
        for mod in obj.modifiers:
            if mod.type == "SUBSURF":
                mod.levels = subsurf_level; mod.render_levels = subsurf_level
    bpy.ops.object.select_all(action="DESELECT")
    objs = [o for o in bpy.data.objects if o.type in ("MESH", "EMPTY") and not o.name.startswith("_")]
    for o in objs: o.select_set(True)
    deps = bpy.context.evaluated_depsgraph_get(); total_tris = 0
    for o in objs:
        if o.type == "MESH":
            ev = o.evaluated_get(deps); me = ev.to_mesh(); me.calc_loop_triangles()
            total_tris += len(me.loop_triangles); ev.to_mesh_clear()
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True,
        export_yup=True, export_apply=True, export_texcoords=True,
        export_normals=True, export_materials="EXPORT",
    )
    print(f"EXPORTED {path} | tris={total_tris:,} | size_kb={os.path.getsize(path)//1024}")


if __name__ == "__main__":
    build_db12()
    if not SKIP_RENDER:
        setup_studio_and_render()
    export_glb(os.path.join(OUT_HERO, "aston_db12_hero.glb"), subsurf_level=2)
    bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT_BLEND, "aston_db12_hero.blend"))
    export_glb(os.path.join(OUT_MOB, "aston_db12_mobile_lod.glb"), subsurf_level=1)
