"""
Apex Pass — 2024 Aston Martin DB12 Coupe — CONCOURS SHOWROOM ENHANCEMENT
Base Model Attribution (CC-BY-NC-SA 4.0):
  "2024 Aston Martin DB12" by ddiaz-design (Sketchfab: 8c4ca9512b5344b394df814642be2f3d)
  246,563 tris · 43 embedded textures · Full V8 engine bay · Full interior · Separate wheel/caliper rigs

Enhancements:
  - Strips stray Icosphere wrapper & scales cleanly to exact factory 4.725m length, grounded Z=0.000, +Y fwd
  - Upgrades paint to liquid Q by Aston Martin Iridescent Emerald Green metallic clearcoat
  - Fixes raw metallic-orange interior leather -> authentic matte/satin semi-aniline Oxford Tan cognac
  - Sharpens crystal-clear headlight/taillight optics, glowing Matrix LEDs & ruby C-blade emission
  - Deepens smoked obsidian window glass so warm Oxford Tan cabin glows cleanly through
  - Wet clearcoat piano-black trim, 2x2 carbon fiber, mirror-chrome Aston badges, glossy DB12 plate
  - Enriches 21" dark satin-bronze forged split-Y wheels, Michelin tires & anodized bronze calipers
  - Rigs Wheel_FL, Wheel_FR, Wheel_RL, Wheel_RR Empty axle pivots (calipers stay fixed to chassis!)
  - Exports Hero GLB (full 246k tris) + optimized Mobile LOD GLB (~110k tris)
  - Renders 9 editorial 1280x720 Cycles AgX showroom & macro photographs
"""
import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector

ROOT = r"D:\apex-pass-main\apex-pass-main"
SRC_GLB = os.path.join(ROOT, "assets", "models_db12", "source", "db12_ddiaz_base.glb")
OUT_HERO = os.path.join(ROOT, "assets", "models_db12")
OUT_BLEND = os.path.join(OUT_HERO, "source")
OUT_MOB = os.path.join(ROOT, "assets", "models_mobile")
OUT_REND = r"C:\Users\DELL\.gemini\antigravity\brain\2dd7fa6d-c812-4ccb-96b5-18c51182cb83"
for d in (OUT_HERO, OUT_BLEND, OUT_MOB, OUT_REND):
    os.makedirs(d, exist_ok=True)

SKIP_RENDER = "--no-render" in sys.argv
TARGET_LEN = 4.725   # Exact factory 2024 Aston Martin DB12 length (m)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_bsdf(mat, base=None, met=None, rough=None, coat=None, coat_r=None, spec=None,
             alpha=None, em_str=None, em_col=None, cull_off=False, alpha_mode=None):
    if not mat or not mat.use_nodes:
        return
    nt = mat.node_tree
    b = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if not b:
        return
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
    if alpha_mode is not None and hasattr(mat, "blend_method"):
        try:
            mat.blend_method = alpha_mode
        except Exception:
            pass


def tint_linked_base(mat, rgb_mult=(1.0, 1.0, 1.0)):
    """Optional subtle tint multiplier on texture-linked Base Color (keeps glTF export clean)."""
    if not mat or not mat.use_nodes:
        return
    nt = mat.node_tree
    b = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if not b or not b.inputs["Base Color"].is_linked:
        return
    src = b.inputs["Base Color"].links[0].from_socket
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"; mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    mix.inputs[7].default_value = (*rgb_mult, 1.0)
    nt.links.new(src, mix.inputs[6])
    nt.links.new(mix.outputs[2], b.inputs["Base Color"])


def upgrade_all_materials():
    """Transform raw GLB materials into Concours Showroom PBR (preserving all 43 textures!)."""
    for m in bpy.data.materials:
        n = m.name
        if "Paint_Material1" in n:
            # Deep liquid Q by Aston Martin "Iridescent Emerald Green" metallic clearcoat!
            set_bsdf(m, base=(0.008, 0.132, 0.064), met=0.84, rough=0.075,
                     coat=1.0, coat_r=0.006, spec=0.98)
        elif "Window_Material1" in n:
            # Sleek deep smoked obsidian glass (warm Oxford Tan cabin glows through!)
            set_bsdf(m, base=(0.006, 0.011, 0.015), met=0.10, rough=0.010,
                     coat=0.96, coat_r=0.005, spec=0.92, alpha=0.34, cull_off=True)
        elif n == "light_glass":
            # Crystal-clear polycarbonate headlight lens (zero haze!)
            set_bsdf(m, base=(0.04, 0.055, 0.07), met=0.06, rough=0.008,
                     coat=1.0, coat_r=0.004, spec=0.98, alpha=0.14, cull_off=True)
        elif n == "red_glass":
            # Deep optical ruby taillight acrylic lens
            set_bsdf(m, base=(0.62, 0.008, 0.010), met=0.12, rough=0.010,
                     coat=1.0, coat_r=0.004, spec=0.96, alpha=0.28, cull_off=True)
        elif "LightA_Material1" in n:
            # Razor-sharp Matrix LEDs + DRLs + ruby C-blade emission (from embedded map!)
            set_bsdf(m, met=0.55, rough=0.04, coat=1.0, coat_r=0.008, em_str=7.8)
        elif "Carbon1_Material1" in n:
            # Liquid wet gloss 2x2 twill carbon fiber
            set_bsdf(m, met=0.34, rough=0.14, coat=1.0, coat_r=0.010, spec=0.95)
        elif "Coloured_Material1" in n:
            # Piano-black gloss trim, diffuser, mirror stalks & aero blades
            set_bsdf(m, met=0.26, rough=0.075, coat=1.0, coat_r=0.012, spec=0.96)
        elif "Base_Material1" in n:
            # Satin dark anodized underbody & wheel-well liners
            set_bsdf(m, base=(0.018, 0.020, 0.023), met=0.08, rough=0.72)
        elif "BadgeA_Material1" in n:
            # Mirror-chrome Aston Wings & rear ASTON MARTIN script
            set_bsdf(m, met=0.94, rough=0.06, coat=1.0, coat_r=0.012)
        elif "ManufacturerPlateA_Material1" in n:
            # Glossy enameled DB12 rear plate (fixes raw chalk rough=1.0!)
            set_bsdf(m, met=0.18, rough=0.20, coat=0.75, coat_r=0.04)
        elif "Wheel1A_3D_3DWheel1A_Material1" in n:
            # Shared atlas (forged satin-bronze rim + ceramic rotor + Michelin rubber):
            # balanced satin sheen so rubber stays velvety while bronze spokes gleam!
            set_bsdf(m, met=0.68, rough=0.38, coat=0.16, coat_r=0.16, spec=0.72)
        elif "CalliperA_Zone_Material1" in n:
            # Anodized satin champagne-bronze 6-piston brake calipers (override dark 32x32 texture!)
            if m.use_nodes:
                b = next((nd for nd in m.node_tree.nodes if nd.type == "BSDF_PRINCIPLED"), None)
                if b and b.inputs["Base Color"].is_linked:
                    for lk in list(b.inputs["Base Color"].links):
                        m.node_tree.links.remove(lk)
                if b:
                    b.inputs["Base Color"].default_value = (0.48, 0.34, 0.16, 1.0)
                    for lk in list(b.inputs["Metallic"].links): m.node_tree.links.remove(lk)
                    for lk in list(b.inputs["Roughness"].links): m.node_tree.links.remove(lk)
                    b.inputs["Metallic"].default_value = 0.88
                    b.inputs["Roughness"].default_value = 0.20
            set_bsdf(m, coat=0.95, coat_r=0.025)
        elif "CalliperBadgeA_Material1" in n:
            set_bsdf(m, met=0.70, rough=0.24, coat=0.85, coat_r=0.03)
        elif "InteriorColourZoneA_Material1" in n or "InteriorTillingColourZoneA_Material1" in n:
            # Rich authentic Oxford Tan semi-aniline cognac leather (NOT raw metallic orange!)
            set_bsdf(m, base=(0.35, 0.140, 0.052), met=0.0, rough=0.45,
                     coat=0.08, coat_r=0.35, spec=0.42)
        elif "InteriorA_Material1" in n:
            # Full dashboard UI, switches & cabin leather (glows crisp screens!)
            set_bsdf(m, met=0.10, rough=0.36, coat=0.22, coat_r=0.14, em_str=3.0)
        elif "InteriorTillingA_Material1" in n or n == "int_Color":
            # Soft Alcantara / Obsidian leather cabin trim
            set_bsdf(m, met=0.05, rough=0.52, coat=0.05, coat_r=0.40)
        elif "EngineA_Material1" in n:
            # Crisp 4.0L twin-turbo V8 engine bay metals & carbon
            set_bsdf(m, met=0.78, rough=0.28, coat=0.50, coat_r=0.06)
        elif "GrilleAlpha" in n:
            # Crisp diamond mesh & perforated intakes
            set_bsdf(m, met=0.74, rough=0.24, coat=0.70, coat_r=0.035, cull_off=True)
        elif "GrilleNoAlpha" in n:
            # Signature 6-vane satin-titanium Aston grille & brightwork
            set_bsdf(m, met=0.88, rough=0.22, coat=0.82, coat_r=0.025)


def import_normalize_and_rig():
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=SRC_GLB)

    # Remove stray wrapper Icosphere / cameras / lights if any
    for o in list(bpy.data.objects):
        if o.name == "Icosphere" or o.type in ("LIGHT", "CAMERA"):
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.context.view_layer.update()

    # Measure true evaluated world bbox of all car meshes
    mn = Vector((1e9, 1e9, 1e9)); mx = Vector((-1e9, -1e9, -1e9))
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            for i in range(3):
                mn[i] = min(mn[i], p[i]); mx[i] = max(mx[i], p[i])
    sz = mx - mn
    sc = TARGET_LEN / max(1e-5, max(sz.x, sz.y))
    cx = (mn.x + mx.x) * 0.5; cy = (mn.y + mx.y) * 0.5

    # Wrap & apply exact factory scale, center X/Y, ground flush Z=0.000, orient +Y forward (-Z Godot)!
    root = bpy.data.objects.new("_NormRoot", None)
    bpy.context.collection.objects.link(root)
    for o in list(bpy.data.objects):
        if o.parent is None and o != root:
            o.parent = root
    root.scale = (sc, sc, sc)
    root.rotation_euler = (0.0, 0.0, math.pi)
    bpy.context.view_layer.update()
    # Re-measure after 180° flip so X/Y center & Z=0 ground stay millimeter-exact!
    mn2 = Vector((1e9, 1e9, 1e9)); mx2 = Vector((-1e9, -1e9, -1e9))
    for o in bpy.data.objects:
        if o.type != "MESH": continue
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            for i in range(3): mn2[i] = min(mn2[i], p[i]); mx2[i] = max(mx2[i], p[i])
    root.location = (-(mn2.x + mx2.x) * 0.5, -(mn2.y + mx2.y) * 0.5, -mn2.z)
    bpy.context.view_layer.update()

    # Flatten hierarchy safely onto world transforms while preserving mesh data
    mesh_objs = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in mesh_objs:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    for o in list(bpy.data.objects):
        if o.type == "EMPTY":
            bpy.data.objects.remove(o, do_unlink=True)

    # Apply transforms cleanly so Godot receives pure 1:1 scale & pivots
    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.context.view_layer.update()

    # Rig physical Wheel_FL / FR / RL / RR Empty axle parents cleanly via vertex re-centering!
    # (ZERO matrix_parent_inverse drift -> wheels stay millimeter-exact inside arches!)
    wheel_meshes = [o for o in mesh_objs if "Wheel1A" in o.name]
    for wo in wheel_meshes:
        pts = [wo.matrix_world @ v.co for v in wo.data.vertices]
        avg = sum(pts, Vector()) / len(pts)
        lr = "R" if avg.x > 0 else "L"
        fb = "F" if avg.y > 0 else "R"
        pivot_name = f"Wheel_{fb}{lr}"
        piv = bpy.data.objects.new(pivot_name, None)
        bpy.context.collection.objects.link(piv)
        piv.location = avg
        # Shift mesh vertices into local axle-centered coords so wo.location = (0,0,0)!
        for v in wo.data.vertices:
            v.co -= avg
        wo.data.update()
        wo.location = (0.0, 0.0, 0.0)
        wo.parent = piv
        print(f"RIGGED {pivot_name} -> {wo.name[:34]} @ ({avg.x:+.3f},{avg.y:+.3f},{avg.z:+.3f})")

    # Upgrade all 28 materials to showroom Concours PBR
    upgrade_all_materials()

    # Force smooth shading on curved bodywork meshes
    for o in mesh_objs:
        if any(k in o.name for k in ("Paint_Geo", "Coloured_Geo", "Window_Geo", "Carbon1_Geo")):
            for p in o.data.polygons:
                p.use_smooth = True

    # Final dimension & triangle report
    mn = Vector((1e9, 1e9, 1e9)); mx = Vector((-1e9, -1e9, -1e9))
    tris = 0
    for o in mesh_objs:
        o.data.calc_loop_triangles(); tris += len(o.data.loop_triangles)
        for c in o.bound_box:
            p = o.matrix_world @ Vector(c)
            for i in range(3):
                mn[i] = min(mn[i], p[i]); mx[i] = max(mx[i], p[i])
    sz = mx - mn
    print(f"DB12 SHOWROOM FINAL: ({sz.x:.3f}m W x {sz.y:.3f}m L x {sz.z:.3f}m H) minZ={mn.z:.4f} | TRIS={tris:,}")

    blend_path = os.path.join(OUT_BLEND, "aston_db12_hero.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"SAVED MASTER BLEND -> {blend_path}")


def setup_studio_and_render():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"
    scene.cycles.samples = 48; scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.018; scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280; scene.render.resolution_y = 720
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass

    # Seamless luxury Aston Martin dark-slate showroom floor w/ soft mirror sheen
    bpy.ops.mesh.primitive_plane_add(size=44.0, location=(0.0, 0.0, 0.0))
    fl = bpy.context.active_object; fl.name = "_Floor"
    fm = bpy.data.materials.new("_FloorMat"); fm.use_nodes = True
    fb = fm.node_tree.nodes["Principled BSDF"]
    fb.inputs["Base Color"].default_value = (0.045, 0.049, 0.055, 1.0)
    fb.inputs["Metallic"].default_value = 0.16
    fb.inputs["Roughness"].default_value = 0.24
    if "Coat Weight" in fb.inputs:
        fb.inputs["Coat Weight"].default_value = 0.42
        fb.inputs["Coat Roughness"].default_value = 0.08
    fl.data.materials.append(fm)

    w = bpy.data.worlds.new("_W"); scene.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.068, 0.075, 0.088, 1.0)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.90

    studio = [fl]
    # Editorial automotive light-box rig: dramatic sweeping reflections along Iridescent Emerald fenders!
    for nm, loc, rot, sx, sy, en, col in [
        ("KeyStrip",   (3.8, 4.4, 4.8),    (math.radians(40), 0, math.radians(142)), 7.2, 2.2, 1050.0, (1.0, 0.985, 0.96)),
        ("TopBank",    (0.0, 0.2, 5.4),    (0.0, 0.0, 0.0),                          8.6, 1.8, 620.0,  (0.97, 0.985, 1.0)),
        ("FrontLow",   (0.0, 6.2, 1.35),   (math.radians(78), 0, math.radians(180)), 5.4, 1.4, 340.0,  (0.98, 0.99, 1.0)),
        ("RimRearL",   (-4.2, -5.0, 3.0),  (math.radians(52), 0, math.radians(-36)), 6.2, 1.8, 760.0,  (0.95, 0.975, 1.0)),
        ("SideRibbon", (-5.6, 0.3, 1.75),  (math.radians(82), 0, math.radians(-88)), 6.8, 1.4, 380.0,  (0.98, 0.99, 1.0)),
    ]:
        ld = bpy.data.lights.new(nm, "AREA"); ld.shape = "RECTANGLE"; ld.size = sx; ld.size_y = sy
        ld.energy = en; ld.color = col
        lo = bpy.data.objects.new(nm, ld); bpy.context.collection.objects.link(lo)
        lo.location = loc; lo.rotation_euler = rot; studio.append(lo)

    cd = bpy.data.cameras.new("_Cam"); cam = bpy.data.objects.new("_Cam", cd)
    bpy.context.collection.objects.link(cam); scene.camera = cam; studio.append(cam)

    # Subtle warm interior accent light enabled ONLY during cabin macro shot
    id_int = bpy.data.lights.new("_IntFill", "AREA"); id_int.size = 0.8; id_int.energy = 14.0; id_int.color = (1.0, 0.96, 0.92)
    int_lamp = bpy.data.objects.new("_IntFill", id_int); bpy.context.collection.objects.link(int_lamp)
    int_lamp.location = (0.10, -0.05, 1.06); int_lamp.rotation_euler = (math.radians(24), 0, 0)
    int_lamp.hide_render = True; studio.append(int_lamp)

    # Measure true front wheel center for dead-center macro framing!
    wf = bpy.data.objects.get("Wheel_FL")
    wfx, wfy, wfz = tuple(wf.location) if wf else (-0.92, 1.44, 0.37)

    shots = [
        ("db12_front3q.png",        (-4.20, 4.35, 1.16),  (0.0, 0.08, 0.56),    46.0, None),
        ("db12_rear3q.png",         (-4.15, -4.40, 1.18), (0.0, -0.15, 0.58),   46.0, None),
        ("db12_side_ortho.png",     (-6.8, 0.0, 0.66),    (0.0, 0.0, 0.64),     50.0, 5.35),
        ("db12_front.png",          (0.0, 5.45, 0.66),    (0.0, 1.0, 0.52),     52.0, None),
        ("db12_rear.png",           (0.0, -5.45, 0.70),   (0.0, -1.0, 0.56),    52.0, None),
        ("db12_headlight_macro.png",(-1.55, 2.88, 0.88),  (-0.55, 1.85, 0.60),  58.0, None),
        ("db12_tail_macro.png",     (-1.42, -3.55, 0.72), (-0.15, -2.18, 0.58), 56.0, None),
        ("db12_wheel_macro.png",    (wfx - 1.18, wfy, wfz + 0.02), (wfx, wfy, wfz), 68.0, None),
        ("db12_interior.png",       (0.46, -0.30, 0.96),  (-0.24, 0.44, 0.66),  22.0, None),
    ]
    for fn, pos, tgt, lens, oscl in shots:
        int_lamp.hide_render = (fn != "db12_interior.png")
        cam.location = Vector(pos)
        cam.rotation_euler = (Vector(tgt) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        if oscl is not None:
            cd.type = "ORTHO"; cd.ortho_scale = oscl
        else:
            cd.type = "PERSP"; cd.lens = lens
        scene.render.filepath = os.path.join(OUT_REND, fn)
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED {fn}")

    for so in studio:
        bpy.data.objects.remove(so, do_unlink=True)


def export_glb(path):
    bpy.ops.object.select_all(action="DESELECT")
    objs = [o for o in bpy.data.objects if o.type in ("MESH", "EMPTY") and not o.name.startswith("_")]
    for o in objs:
        o.select_set(True)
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
    # Cleanly decimate heavy interior/engine/body meshes for 60fps mobile target (~105k-120k tris!)
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        o.data.calc_loop_triangles()
        nt = len(o.data.loop_triangles)
        if nt < 2500:
            continue
        ratio = 0.25 if "Engine" in o.name else (0.35 if "Interior" in o.name else 0.55)
        mod = o.modifiers.new("Decimate", "DECIMATE")
        mod.ratio = ratio
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=mod.name)
    export_glb(path)


if __name__ == "__main__":
    import_normalize_and_rig()
    if not SKIP_RENDER:
        setup_studio_and_render()
    export_glb(os.path.join(OUT_HERO, "aston_db12_hero.glb"))
    bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT_BLEND, "aston_db12_hero.blend"))
    export_mobile_lod(os.path.join(OUT_MOB, "aston_db12_mobile_lod.glb"))
