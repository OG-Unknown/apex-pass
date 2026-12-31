"""
Apex Pass — 2019 Lamborghini SC18 Alston — CONCOURS SHOWROOM BUILD
Base Model: Forza-grade "2019 Lamborghini SC18 Alston" (167,619 tris, 19 textures, 22 materials)

Showroom spec:
  - Strips stray Icosphere wrapper, scales cleanly to 4.940m length (+Y forward, -Z Godot, Z=0.000 ground)
  - Preserves iconic Grigio Daytona satin/liquid metallic paint & Squadra Corse #63 Rosso Alala livery!
  - Upgrades Carbon1 (gloss wet 2x2 twill) & Carbon1M/2M (satin forged/matte cockpit carbon)
  - Splits opaque GlassMtl -> smoked obsidian windows, crystal headlight lenses, & deep ruby taillight lenses
  - Splits grayscale LightA -> crisp icy xenon-white front LEDs (glTF-native PNG) & blazing ruby-red rear Y-blades
  - Gloss Rosso Alala brake calipers (fixed to chassis!) + Pirelli P ZERO red-wall tires on center-lock rims
  - Authentic matte Alcantara / leather interior, gleaming V12 engine bay, & crisp SC18 rear plate
  - Rigs Wheel_FL, Wheel_FR, Wheel_RL, Wheel_RR Empty axle pivots via exact vertex recentering
  - Exports Hero GLB (~168k tris) + optimized Mobile LOD GLB (~105k tris)
  - Renders 9 editorial 1280x720 Cycles AgX showroom & macro photographs
"""
import bpy
import math
import os
import sys
from mathutils import Vector

ROOT = r"D:\apex-pass-main\apex-pass-main"
SRC_GLB = os.path.join(ROOT, "assets", "models_sc18", "source", "source", "2019 Lamborghini SC18 Alston.glb")
OUT_HERO = os.path.join(ROOT, "assets", "models_sc18")
OUT_BLEND = os.path.join(OUT_HERO, "source")
OUT_MOB = os.path.join(ROOT, "assets", "models_mobile")
OUT_REND = r"C:\Users\DELL\.gemini\antigravity\brain\2dd7fa6d-c812-4ccb-96b5-18c51182cb83"
for d in (OUT_HERO, OUT_BLEND, OUT_MOB, OUT_REND):
    os.makedirs(d, exist_ok=True)

SKIP_RENDER = "--no-render" in sys.argv
TARGET_LEN = 4.940   # Exact Lamborghini SC18 Alston length (m)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def unlink_input(mat, input_name):
    if not mat or not mat.use_nodes:
        return None
    b = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if not b:
        return None
    inp = b.inputs.get(input_name)
    if inp and inp.is_linked:
        for lk in list(inp.links):
            mat.node_tree.links.remove(lk)
    return b


def set_bsdf(mat, base=None, met=None, rough=None, coat=None, coat_r=None, spec=None,
             alpha=None, em_str=None, em_col=None, force_unlink_base=False,
             force_unlink_mr=False, force_unlink_alpha=False, cull_off=False):
    if not mat or not mat.use_nodes:
        return
    b = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if not b:
        return
    if force_unlink_base:
        unlink_input(mat, "Base Color")
    if force_unlink_mr:
        unlink_input(mat, "Metallic"); unlink_input(mat, "Roughness")
    if force_unlink_alpha:
        unlink_input(mat, "Alpha")
    if base is not None and not b.inputs["Base Color"].is_linked:
        b.inputs["Base Color"].default_value = (*base, 1.0)
    if met is not None and not b.inputs["Metallic"].is_linked:
        b.inputs["Metallic"].default_value = met
    if rough is not None and not b.inputs["Roughness"].is_linked:
        b.inputs["Roughness"].default_value = rough
    if spec is not None and "Specular IOR Level" in b.inputs:
        b.inputs["Specular IOR Level"].default_value = spec
    if coat is not None and "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = coat
    if coat_r is not None and "Coat Roughness" in b.inputs:
        b.inputs["Coat Roughness"].default_value = coat_r
    if alpha is not None and not b.inputs["Alpha"].is_linked:
        b.inputs["Alpha"].default_value = alpha
    if em_col is not None and not b.inputs["Emission Color"].is_linked:
        b.inputs["Emission Color"].default_value = (*em_col, 1.0)
    if em_str is not None and "Emission Strength" in b.inputs:
        b.inputs["Emission Strength"].default_value = em_str
    if cull_off:
        mat.use_backface_culling = False


def make_tinted_emission_png(src_img, filename, r_mul, g_mul, b_mul, thresh=0.22):
    """Save & reload a permanently packed glTF-native tinted emission PNG from grayscale LightA."""
    out_path = os.path.join(OUT_BLEND, filename)
    w, h = src_img.size[:]
    new_img = bpy.data.images.new(filename + "_tmp", width=w, height=h, alpha=True)
    px = list(src_img.pixels)
    for i in range(0, len(px), 4):
        lum = max(px[i], px[i + 1], px[i + 2])
        if lum > thresh:
            t = min(1.0, (lum - thresh) / max(0.01, 1.0 - thresh))
            # Smooth highlight ramp so dark bezels stay black & LEDs blaze cleanly
            e = t ** 1.15
            px[i] = min(1.0, e * r_mul)
            px[i + 1] = min(1.0, e * g_mul)
            px[i + 2] = min(1.0, e * b_mul)
        else:
            px[i] = 0.0; px[i + 1] = 0.0; px[i + 2] = 0.0
    new_img.pixels[:] = px
    new_img.filepath_raw = out_path
    new_img.file_format = "PNG"
    new_img.save()
    saved = bpy.data.images.load(out_path, check_existing=False)
    saved.name = filename
    saved.pack()
    return saved


def upgrade_all_materials():
    for m in bpy.data.materials:
        n = m.name
        if n == "OEMPaint":
            # Iconic Grigio Daytona #63 Squadra Corse livery: silky satin-metallic titanium clearcoat!
            set_bsdf(m, met=0.38, rough=0.22, coat=0.78, coat_r=0.045, spec=0.90, force_unlink_mr=True)
        elif n == "Carbon1":
            # Wet liquid 2x2 twill exterior aero carbon fiber (wing, splitter, skirts, roof scoop, louvers!)
            set_bsdf(m, met=0.36, rough=0.11, coat=1.0, coat_r=0.008, spec=0.96, force_unlink_mr=True)
        elif n in ("Carbon1M", "Carbon2M"):
            # Authentic matte/satin forged carbon fiber (interior tub, seats, paddles, diffuser trim)
            set_bsdf(m, met=0.22, rough=0.30, coat=0.32, coat_r=0.18, spec=0.68, force_unlink_mr=True)
        elif n == "Coloured":
            # Gloss Rosso Alala / anodized accent trim (belts, vents, pins)
            set_bsdf(m, met=0.32, rough=0.12, coat=1.0, coat_r=0.012, spec=0.94, force_unlink_mr=True)
        elif n == "Base":
            set_bsdf(m, base=(0.014, 0.016, 0.020), met=0.12, rough=0.64, coat=0.08, force_unlink_mr=True)
        elif n == "CaliperGlossPaint":
            # Vivid glossy Rosso Alala Squadra Corse brake calipers
            set_bsdf(m, base=(0.74, 0.014, 0.018), met=0.58, rough=0.15, coat=1.0, coat_r=0.012,
                     spec=0.96, force_unlink_base=True, force_unlink_mr=True)
        elif n == "CaliperGloss":
            set_bsdf(m, met=0.68, rough=0.20, coat=0.92, coat_r=0.02, force_unlink_mr=True)
        elif n == "CaliperBadgeA":
            set_bsdf(m, met=0.80, rough=0.18, coat=0.90, coat_r=0.02, force_unlink_mr=True)
        elif n == "Wheel1A":
            # Preserve Pirelli P ZERO red sidewall + center-lock ring; velvety rubber & gleaming black spokes!
            set_bsdf(m, met=0.58, rough=0.34, coat=0.22, coat_r=0.14, spec=0.72, force_unlink_mr=True)
        elif n == "GlassMtl":
            # Smoked obsidian limousine glass for windshield, side & rear windows!
            set_bsdf(m, base=(0.006, 0.010, 0.015), met=0.10, rough=0.010,
                     coat=0.98, coat_r=0.004, spec=0.94, alpha=0.34,
                     force_unlink_base=True, force_unlink_alpha=True, cull_off=True)
        elif n == "GlassLivery":
            # Preserve SQUADRA CORSE windshield banner texture cleanly
            set_bsdf(m, met=0.08, rough=0.06, coat=0.85, coat_r=0.015, cull_off=True)
        elif n in ("Grille1A", "Grille2A"):
            set_bsdf(m, met=0.74, rough=0.24, coat=0.65, coat_r=0.035, cull_off=True, force_unlink_mr=True)
        elif n == "BadgeA":
            set_bsdf(m, met=0.95, rough=0.05, coat=1.0, coat_r=0.01, force_unlink_mr=True)
        elif n == "ManufacturerPlateA":
            set_bsdf(m, met=0.18, rough=0.20, coat=0.75, coat_r=0.04, force_unlink_mr=True)
        elif n == "EngineA":
            set_bsdf(m, met=0.80, rough=0.26, coat=0.55, coat_r=0.05, force_unlink_mr=True)
        elif n in ("InteriorColour1A", "InteriorColour2A", "InteriorTillingColourZoneA"):
            # Authentic matte Alcantara / Nero Ade & Rosso Alala contrast stitching
            set_bsdf(m, met=0.0, rough=0.58, coat=0.04, coat_r=0.40, spec=0.32, force_unlink_mr=True)
        elif n == "InteriorA":
            set_bsdf(m, met=0.12, rough=0.40, coat=0.20, coat_r=0.16, force_unlink_mr=True)


def split_glass_and_lights():
    """Split opaque GlassMtl headlight/taillight lenses & LightA xenon/ruby LED emission cleanly."""
    # 1. Split ChassisGlass headlight covers (clear polycarbonate) & taillight covers (ruby acrylic)
    cg = bpy.data.objects.get("ChassisGlass")
    mat_gm = bpy.data.materials.get("GlassMtl")
    if cg and cg.type == "MESH" and mat_gm:
        mat_hl_g = mat_gm.copy(); mat_hl_g.name = "SC18_Headlight_Glass"
        set_bsdf(mat_hl_g, base=(0.04, 0.05, 0.068), met=0.06, rough=0.006,
                 coat=1.0, coat_r=0.003, spec=0.98, alpha=0.13,
                 force_unlink_base=True, force_unlink_alpha=True, cull_off=True)
        mat_tl_g = mat_gm.copy(); mat_tl_g.name = "SC18_Taillight_Glass"
        set_bsdf(mat_tl_g, base=(0.70, 0.008, 0.010), met=0.12, rough=0.008,
                 coat=1.0, coat_r=0.004, spec=0.96, alpha=0.28,
                 force_unlink_base=True, force_unlink_alpha=True, cull_off=True)

        hl_idx = len(cg.data.materials); cg.data.materials.append(mat_hl_g)
        tl_idx = len(cg.data.materials); cg.data.materials.append(mat_tl_g)
        nh = 0; nt = 0
        for p in cg.data.polygons:
            if cg.data.materials[p.material_index].name != "GlassMtl":
                continue
            wpos = cg.matrix_world @ p.center
            if wpos.y > 1.25 and wpos.z < 0.72:
                p.material_index = hl_idx; nh += 1
            elif wpos.y < -1.85:
                p.material_index = tl_idx; nt += 1
        print(f"GLASS SPLIT: headlight={nh} polys (crystal clear), taillight={nt} polys (ruby acrylic)")

    # 2. Split ChassisLight into xenon-white front LEDs & scorching ruby-red rear Y-blades (glTF-native PNGs!)
    cl = bpy.data.objects.get("ChassisLight")
    mat_lt = bpy.data.materials.get("LightA")
    if cl and cl.type == "MESH" and mat_lt and mat_lt.use_nodes:
        b_src = next((n for n in mat_lt.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        src_img = None
        if b_src and b_src.inputs["Base Color"].is_linked and b_src.inputs["Base Color"].links[0].from_node.type == "TEX_IMAGE":
            src_img = b_src.inputs["Base Color"].links[0].from_node.image
        if src_img:
            xenon_img = make_tinted_emission_png(src_img, "sc18_headlight_xenon.png", 1.10, 1.15, 1.25, thresh=0.35)
            ruby_img = make_tinted_emission_png(src_img, "sc18_taillight_ruby.png", 1.85, 0.022, 0.012, thresh=0.06)

            def make_em_mat(name, em_img, base_col, em_str):
                mm = mat_lt.copy(); mm.name = name
                bb = next((n for n in mm.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
                if bb:
                    nt = mm.node_tree
                    tn = nt.nodes.new("ShaderNodeTexImage")
                    tn.image = em_img
                    nt.links.new(tn.outputs["Color"], bb.inputs["Emission Color"])
                    bb.inputs["Emission Strength"].default_value = em_str
                    set_bsdf(mm, base=base_col, met=0.65, rough=0.04, coat=1.0, coat_r=0.005,
                             force_unlink_base=True, force_unlink_mr=True)
                return mm

            mat_hl = make_em_mat("SC18_Headlight_LED", xenon_img, (0.85, 0.88, 0.92), 7.5)
            mat_tl = make_em_mat("SC18_Taillight_RubyLED", ruby_img, (0.28, 0.008, 0.010), 22.0)
            set_bsdf(mat_lt, met=0.60, rough=0.08, coat=1.0, coat_r=0.01, force_unlink_mr=True)

            cl.data.materials.clear()
            cl.data.materials.append(mat_lt)
            cl.data.materials.append(mat_hl)
            cl.data.materials.append(mat_tl)
            nf = 0; nr = 0
            for p in cl.data.polygons:
                wpos = cl.matrix_world @ p.center
                if wpos.y > 0.8:
                    p.material_index = 1; nf += 1
                elif wpos.y < -1.4:
                    p.material_index = 2; nr += 1
            print(f"LIGHT SPLIT: front xenon={nf} polys, rear ruby={nr} polys")


def import_normalize_and_rig():
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=SRC_GLB)

    for o in list(bpy.data.objects):
        if (o.type == "MESH" and (o.name == "Icosphere" or "sphere" in o.name.lower())) or o.type in ("LIGHT", "CAMERA"):
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.context.view_layer.update()

    mn = Vector((1e9, 1e9, 1e9)); mx = Vector((-1e9, -1e9, -1e9))
    for o in bpy.data.objects:
        if o.type != "MESH": continue
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            for i in range(3): mn[i] = min(mn[i], p[i]); mx[i] = max(mx[i], p[i])
    sz = mx - mn
    sc = TARGET_LEN / max(1e-5, max(sz.x, sz.y))

    # Rotate 180 deg around Z so nose faces +Y forward (-Z Godot, matching all other cars!)
    root = bpy.data.objects.new("_NormRoot", None)
    bpy.context.collection.objects.link(root)
    for o in list(bpy.data.objects):
        if o.parent is None and o != root: o.parent = root
    root.scale = (sc, sc, sc)
    root.rotation_euler = (0.0, 0.0, math.pi)
    bpy.context.view_layer.update()

    mn2 = Vector((1e9, 1e9, 1e9)); mx2 = Vector((-1e9, -1e9, -1e9))
    for o in bpy.data.objects:
        if o.type != "MESH": continue
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            for i in range(3): mn2[i] = min(mn2[i], p[i]); mx2[i] = max(mx2[i], p[i])
    root.location = (-(mn2.x + mx2.x) * 0.5, -(mn2.y + mx2.y) * 0.5, -mn2.z)
    bpy.context.view_layer.update()

    mesh_objs = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in mesh_objs:
        mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
    for o in list(bpy.data.objects):
        if o.type == "EMPTY": bpy.data.objects.remove(o, do_unlink=True)

    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs: o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.context.view_layer.update()

    # Rig Wheel_FL / FR / RL / RR Empty axle pivots via exact vertex recentering (calipers stay FIXED!)
    wmap = {"Wheel1A_LF": "Wheel_FR", "Wheel1A_RF": "Wheel_FL", "Wheel1A_LR": "Wheel_RR", "Wheel1A_RR": "Wheel_RL"}
    # Derive corner strictly from post-rotation world coordinates so sign can NEVER be wrong!
    for wname in ("Wheel1A_LF", "Wheel1A_RF", "Wheel1A_LR", "Wheel1A_RR"):
        wo = bpy.data.objects.get(wname)
        if not wo: continue
        pts = [wo.matrix_world @ v.co for v in wo.data.vertices]
        piv_pos = sum(pts, Vector()) / len(pts)
        # +Y forward -> F/R; +X right (driver right facing +Y) -> R/L
        key = ("F" if piv_pos.y > 0 else "R") + ("R" if piv_pos.x > 0 else "L")
        piv = bpy.data.objects.new(f"Wheel_{key}", None)
        bpy.context.collection.objects.link(piv)
        piv.location = piv_pos
        for v in wo.data.vertices:
            v.co -= piv_pos
        wo.data.update()
        wo.location = (0.0, 0.0, 0.0)
        wo.parent = piv
        print(f"RIGGED Wheel_{key} ({wname}) @ ({piv_pos.x:+.3f},{piv_pos.y:+.3f},{piv_pos.z:+.3f})")

    upgrade_all_materials()
    split_glass_and_lights()

    # Smooth bodywork & glass
    for o in mesh_objs:
        if any(k in o.name for k in ("Paint", "Glass", "Carbon1", "Spoiler")):
            for p in o.data.polygons: p.use_smooth = True

    mn = Vector((1e9, 1e9, 1e9)); mx = Vector((-1e9, -1e9, -1e9)); tris = 0
    for o in bpy.data.objects:
        if o.type != "MESH": continue
        o.data.calc_loop_triangles(); tris += len(o.data.loop_triangles)
        for c in o.bound_box:
            p = o.matrix_world @ Vector(c)
            for i in range(3): mn[i] = min(mn[i], p[i]); mx[i] = max(mx[i], p[i])
    sz = mx - mn
    print(f"LAMBORGHINI SC18 ALSTON FINAL: ({sz.x:.3f}m W x {sz.y:.3f}m L x {sz.z:.3f}m H) minZ={mn.z:.4f} | TRIS={tris:,}")

    blend_path = os.path.join(OUT_BLEND, "lamborghini_sc18_hero.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"SAVED MASTER BLEND -> {blend_path}")


def setup_studio_and_render():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"
    scene.cycles.samples = 36; scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.020; scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280; scene.render.resolution_y = 720
    scene.view_settings.view_transform = "AgX"
    try: scene.view_settings.look = "AgX - High Contrast"
    except Exception: pass

    # Sleek moody dark-slate Sant'Agata studio so Grigio Daytona & Rosso Alala glow dramatically!
    bpy.ops.mesh.primitive_plane_add(size=44.0, location=(0.0, 0.0, 0.0))
    fl = bpy.context.active_object; fl.name = "_Floor"
    fm = bpy.data.materials.new("_FloorMat"); fm.use_nodes = True
    fb = fm.node_tree.nodes["Principled BSDF"]
    fb.inputs["Base Color"].default_value = (0.028, 0.030, 0.036, 1.0)
    fb.inputs["Metallic"].default_value = 0.24; fb.inputs["Roughness"].default_value = 0.19
    if "Coat Weight" in fb.inputs: fb.inputs["Coat Weight"].default_value = 0.62; fb.inputs["Coat Roughness"].default_value = 0.055
    fl.data.materials.append(fm)

    w = bpy.data.worlds.new("_W"); scene.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.045, 0.050, 0.062, 1.0)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.90

    studio = [fl]
    for nm, loc, rot, sx, sy, en, col in [
        ("KeyStrip",   (3.9, 4.5, 4.6),    (math.radians(40), 0, math.radians(142)), 8.0, 1.8, 920.0, (1.0, 0.99, 0.96)),
        ("TopBank",    (0.0, 0.1, 5.4),    (0.0, 0.0, 0.0),                          9.4, 1.5, 580.0, (0.95, 0.975, 1.0)),
        ("FrontLow",   (0.0, 6.4, 1.30),   (math.radians(78), 0, math.radians(180)), 6.0, 1.3, 320.0, (0.96, 0.98, 1.0)),
        ("RimRearL",   (-4.4, -5.2, 2.9),  (math.radians(52), 0, math.radians(-36)), 6.8, 1.5, 760.0, (0.94, 0.97, 1.0)),
        ("SideRibbon", (-5.8, 0.2, 1.55),  (math.radians(84), 0, math.radians(-88)), 7.6, 1.1, 460.0, (0.98, 0.99, 1.0)),
    ]:
        ld = bpy.data.lights.new(nm, "AREA"); ld.shape = "RECTANGLE"; ld.size = sx; ld.size_y = sy; ld.energy = en; ld.color = col
        lo = bpy.data.objects.new(nm, ld); bpy.context.collection.objects.link(lo)
        lo.location = loc; lo.rotation_euler = rot; studio.append(lo)

    cd = bpy.data.cameras.new("_Cam"); cam = bpy.data.objects.new("_Cam", cd)
    bpy.context.collection.objects.link(cam); scene.camera = cam; studio.append(cam)

    wf = bpy.data.objects.get("Wheel_FL")
    wfx, wfy, wfz = tuple(wf.location) if wf else (-0.95, 1.21, 0.32)

    shots = [
        ("sc18_front3q.png",         (-4.15, 4.35, 1.08),  (0.0, 0.12, 0.48),    46.0, None),
        ("sc18_rear3q.png",          (-4.25, -4.50, 1.16), (0.0, -0.15, 0.54),   45.0, None),
        ("sc18_side_ortho.png",      (-6.8, 0.0, 0.58),    (0.0, 0.0, 0.56),     50.0, 5.45),
        ("sc18_front.png",           (0.0, 5.45, 0.58),    (0.0, 1.0, 0.44),     52.0, None),
        ("sc18_rear.png",            (0.0, -5.55, 0.68),   (0.0, -1.0, 0.52),    52.0, None),
        ("sc18_headlight_macro.png", (-1.55, 2.85, 0.88),  (-0.52, 1.72, 0.52),  58.0, None),
        ("sc18_tail_macro.png",      (-1.45, -3.70, 0.78), (-0.15, -2.18, 0.58), 54.0, None),
        ("sc18_wheel_macro.png",     (wfx - 1.18, wfy, wfz + 0.02), (wfx, wfy, wfz), 68.0, None),
        ("sc18_interior.png",        (-0.18, -0.22, 0.90), (-0.12, 0.62, 0.62),  26.0, None),
    ]
    for fn, pos, tgt, lens, oscl in shots:
        cam.location = Vector(pos)
        cam.rotation_euler = (Vector(tgt) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        if oscl is not None:
            cd.type = "ORTHO"; cd.ortho_scale = oscl
        else:
            cd.type = "PERSP"; cd.lens = lens
        scene.render.filepath = os.path.join(OUT_REND, fn)
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED {fn}")

    for so in studio: bpy.data.objects.remove(so, do_unlink=True)


def export_glb(path):
    bpy.ops.object.select_all(action="DESELECT")
    objs = [o for o in bpy.data.objects if o.type in ("MESH", "EMPTY") and not o.name.startswith("_")]
    for o in objs: o.select_set(True)
    tris = 0
    for o in objs:
        if o.type == "MESH":
            o.data.calc_loop_triangles(); tris += len(o.data.loop_triangles)
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True,
        export_yup=True, export_apply=True, export_texcoords=True,
        export_normals=True, export_materials="EXPORT",
    )
    print(f"EXPORTED {path} | tris={tris:,} | size_kb={os.path.getsize(path)//1024}")


def export_mobile_lod(path):
    for o in bpy.data.objects:
        if o.type != "MESH": continue
        o.data.calc_loop_triangles(); nt = len(o.data.loop_triangles)
        if nt < 2000: continue
        ratio = 0.45 if "Interior" in o.name or "Seat" in o.name else 0.62
        mod = o.modifiers.new("Decimate", "DECIMATE"); mod.ratio = ratio
        bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier=mod.name)
    export_glb(path)


if __name__ == "__main__":
    import_normalize_and_rig()
    if not SKIP_RENDER:
        setup_studio_and_render()
    export_glb(os.path.join(OUT_HERO, "lamborghini_sc18_hero.glb"))
    bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT_BLEND, "lamborghini_sc18_hero.blend"))
    export_mobile_lod(os.path.join(OUT_MOB, "lamborghini_sc18_mobile_lod.glb"))
