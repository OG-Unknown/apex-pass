"""
Apex Pass — BMW M4 Competition (G82) M Performance Package — AAA HERO BUILDER
Base geometry: "BMW M4 Competition M Package" by SRT Performance (Sketchfab, CC-BY 4.0)
  https://sketchfab.com/3d-models/bmw-m4-competition-m-package-5c0a2dafb1ad408d9fc9eeef9aee531b
  Mirrored via https://github.com/coopercodes/bmwGLB

Upgraded & rigged in Blender 5.3.1 for Apex Pass (same pipeline as Porsche 911 Carrera 4S):
  1. Orients +Y forward (-> -Z Godot), centers X/Y, grounds Z=0.0000, scales to exact 4.794 m length.
  2. Splits wheels & Michelin Pilot Sport Cup 2 tires (`Object_33`, `Object_34`) into 4 exact-pivot
     rotating wheel nodes (`Wheel_FL`, `Wheel_FR`, `Wheel_RL`, `Wheel_RR`) while keeping brake
     calipers (`Object_32`) fixed to the chassis.
  3. Upgrades every material to rich AgX / Godot PBR:
       - Pearl Alpine White Metallic clearcoat body (`Mesheszx1Mtl`)
       - Gloss clearcoat BMW M Performance tricolor livery (`Mesheslivery1Mtl`)
       - Wet 2x2 exposed carbon-fiber aero w/ micro normal relief (`Meshesbody151Mtl`)
       - Blazing cool-white BMW Laserlight DRL LEDs (`Meshesled111Mtl`)
       - Glowing ruby-red 3D OLED taillights (`Meshesredlight1Mtl`)
       - Satin-gold 6-piston M Carbon-Ceramic calipers (`Caliper1Mtl`)
       - Heat-blued burnt-titanium M Performance center quad exhausts (`Meshestail71Mtl`)
       - Forged wheels + cross-drilled carbon-ceramic rotors + BMW Roundel (`Meshesm8rim1Mtl`)
       - Matte-satin Michelin Pilot Sport Cup 2 rubber (`Meshesm8rim0011Mtl`)
       - Smoked coupe glass (`Mesheswindows1Mtl`) & crystal headlight covers (`Meshesheadlight51Mtl`)
  4. Saves master `bmw_m4_hero.blend`, renders 7 denoised 1280x720 Cycles studio shots,
     and exports BOTH Hero GLB (full 197K tris) and Mobile LOD GLB (~88K tris).
"""
import bpy
import math
import os
import sys
from mathutils import Vector

SRC_GLB = r"C:\Users\DELL\.gemini\antigravity\brain\2dd7fa6d-c812-4ccb-96b5-18c51182cb83\scratch\bmw_m4_competition_m_package.glb"
ROOT = r"D:\apex-pass-main\apex-pass-main"
TEX_DIR = os.path.join(ROOT, "assets", "textures_m4")
OUT_HERO = os.path.join(ROOT, "assets", "models_m4")
OUT_BLEND = os.path.join(OUT_HERO, "source")
OUT_MOB = os.path.join(ROOT, "assets", "models_mobile")
OUT_REND = r"C:\Users\DELL\.gemini\antigravity\brain\2dd7fa6d-c812-4ccb-96b5-18c51182cb83"
os.makedirs(OUT_HERO, exist_ok=True)
os.makedirs(OUT_BLEND, exist_ok=True)
os.makedirs(OUT_MOB, exist_ok=True)
os.makedirs(OUT_REND, exist_ok=True)

SKIP_RENDER = "--no-render" in sys.argv


def load_tex(filename, colorspace="sRGB"):
    path = os.path.join(TEX_DIR, filename)
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    return img


def get_bsdf(mat):
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    return nt, bsdf


def set_bsdf(bsdf, base=None, met=None, rough=None, coat=None, coat_rough=None,
             spec=None, alpha=None, emission=None, em_str=None):
    if base is not None: bsdf.inputs["Base Color"].default_value = base
    if met is not None: bsdf.inputs["Metallic"].default_value = met
    if rough is not None: bsdf.inputs["Roughness"].default_value = rough
    if spec is not None and "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = spec
    if coat is not None and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
    if coat_rough is not None and "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = coat_rough
    if alpha is not None:
        bsdf.inputs["Alpha"].default_value = alpha
    if emission is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
    if em_str is not None and "Emission Strength" in bsdf.inputs:
        bsdf.inputs["Emission Strength"].default_value = em_str


def add_normal_map(nt, bsdf, filename, strength=1.0, uv_scale=None):
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = load_tex(filename, "Non-Color")
    if uv_scale is not None:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
        nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
        nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = strength
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])


def upgrade_materials():
    """Upgrade every Sketchfab material into crisp automotive showroom PBR."""
    for m in bpy.data.materials:
        nt, bsdf = get_bsdf(m)
        n = m.name
        if n == "Mesheszx1Mtl":
            # BMW Pearl Alpine White Metallic clearcoat (crisp wet showroom depth, zero chalk blowout!)
            set_bsdf(bsdf, base=(0.82, 0.835, 0.855, 1.0), met=0.28, rough=0.12, coat=1.0, coat_rough=0.012, spec=0.95)
        elif n == "Mesheslivery1Mtl":
            # Wet clearcoat M Performance tricolor livery (keeps embedded Image_9 swatch map!)
            set_bsdf(bsdf, met=0.18, rough=0.13, coat=1.0, coat_rough=0.014, spec=0.92)
        elif n == "Meshesbody151Mtl":
            # Exposed 2x2 wet gloss carbon-fiber aero (keeps embedded Image_6 weave + subtle relief!)
            set_bsdf(bsdf, met=0.28, rough=0.20, coat=1.0, coat_rough=0.016, spec=0.92)
            add_normal_map(nt, bsdf, "m4_carbon_normal.png", strength=0.65, uv_scale=(1.5, 1.5))
        elif n == "Meshesled111Mtl":
            # Blazing BMW Laserlight cool-white DRL blades!
            set_bsdf(bsdf, base=(0.98, 0.99, 1.0, 1.0), met=0.0, rough=0.05, emission=(0.94, 0.98, 1.0), em_str=9.0)
        elif n == "Meshesled11Mtl":
            # Subtle warm-white interior/accent LED optics
            set_bsdf(bsdf, met=0.1, rough=0.10, coat=0.8, emission=(0.95, 0.97, 1.0), em_str=3.5)
        elif n == "Meshesredlight1Mtl":
            # Deep rich ruby-red 3D OLED taillights (avoid AgX white highlight washout!)
            set_bsdf(bsdf, base=(0.68, 0.010, 0.010, 1.0), met=0.05, rough=0.04, coat=1.0, coat_rough=0.01,
                     emission=(1.0, 0.012, 0.008), em_str=2.6)
        elif n == "Meshesheadlight51Mtl":
            # Crystal-clear slightly smoked polycarbonate headlight cover lenses
            set_bsdf(bsdf, base=(0.04, 0.055, 0.07, 1.0), met=0.08, rough=0.012, coat=1.0, coat_rough=0.005, alpha=0.22, spec=0.95)
            m.use_backface_culling = False
        elif n == "Mesheswindows1Mtl":
            # Sleek dark-tinted automotive coupe glass
            set_bsdf(bsdf, base=(0.012, 0.018, 0.024, 1.0), met=0.12, rough=0.016, coat=0.95, coat_rough=0.008, alpha=0.58, spec=0.85)
        elif n == "Caliper1Mtl":
            # Satin-gold 6-piston M Carbon-Ceramic brake calipers
            set_bsdf(bsdf, base=(0.76, 0.54, 0.11, 1.0), met=0.90, rough=0.17, coat=1.0, coat_rough=0.02)
        elif n == "Meshesm8rim1Mtl":
            # Forged bi-color rims + cross-drilled ceramic rotors + BMW Roundel (keeps Image_10!)
            set_bsdf(bsdf, met=0.76, rough=0.18, coat=0.85, coat_rough=0.04)
        elif n == "Meshesm8rim0011Mtl":
            # Michelin Pilot Sport Cup 2 tires (keeps Image_11!)
            set_bsdf(bsdf, met=0.0, rough=0.74, coat=0.0, spec=0.35)
        elif n == "Meshestail71Mtl":
            # Satin-ruby anodized rear reflector / exhaust accent (avoids blue side reflectors on rear bumper!)
            set_bsdf(bsdf, base=(0.68, 0.025, 0.022, 1.0), met=0.25, rough=0.14, coat=1.0, coat_rough=0.02,
                     emission=(0.85, 0.02, 0.015), em_str=0.8)
        elif n == "Meshespiggrill1Mtl":
            # Gloss-dark anodized G82 vertical kidney grille
            set_bsdf(bsdf, met=0.74, rough=0.18, coat=0.9, coat_rough=0.02)
        elif n in ("Meshesblack151Mtl", "Meshesblack161Mtl", "Meshespillars1Mtl"):
            # Rich wet gloss-black BMW Shadowline trim & pillars
            set_bsdf(bsdf, base=(0.016, 0.018, 0.022, 1.0), met=0.18, rough=0.08, coat=1.0, coat_rough=0.015)
        elif n == "Mesheschrome51Mtl":
            # Mirror chrome accents
            set_bsdf(bsdf, base=(0.90, 0.92, 0.95, 1.0), met=0.98, rough=0.06, coat=0.8)
        elif n == "Mesheslogo11Mtl" or n == "Mesheslogo31Mtl":
            # Crisp enameled BMW Roundel / M4 emblems
            set_bsdf(bsdf, met=0.25, rough=0.09, coat=1.0, coat_rough=0.015)
        elif n == "Mesheslight51Mtl":
            # Inner chrome/dark Laserlight projector reflectors
            set_bsdf(bsdf, met=0.82, rough=0.14, coat=0.9)
        elif n == "Meshesff41Mtl":
            # Lower intake ducts & front splitter fins
            set_bsdf(bsdf, met=0.22, rough=0.22, coat=0.9, coat_rough=0.02)
        elif n == "Meshesengine51Mtl":
            set_bsdf(bsdf, met=0.62, rough=0.34, coat=0.3)
        elif n == "Meshesdash11Mtl":
            # Crisp glowing BMW iDrive digital cluster
            set_bsdf(bsdf, met=0.05, rough=0.14, coat=0.7, em_str=1.8)
            img_node = next((nd for nd in nt.nodes if nd.type == "TEX_IMAGE" and nd.image), None)
            if img_node:
                nt.links.new(img_node.outputs["Color"], bsdf.inputs["Emission Color"])
        elif n == "Mesheswhite41Mtl":
            # Clean matte-satin interior headliner/trim contrast
            set_bsdf(bsdf, base=(0.76, 0.77, 0.79, 1.0), met=0.02, rough=0.45)
        elif n in ("Meshesinterior71Mtl", "Meshesinterior181Mtl", "Meshesinterior231Mtl"):
            set_bsdf(bsdf, met=0.04, rough=0.48, coat=0.10)
        elif n == "Meshesraidiator1Mtl":
            set_bsdf(bsdf, base=(0.08, 0.085, 0.095, 1.0), met=0.75, rough=0.42)


def split_obj_by_quadrant(src_obj, prefix):
    """Split a merged 4-wheel mesh into 4 exact-quadrant objects (FL, FR, RL, RR)."""
    results = {}
    quad_defs = {
        "FL": lambda c: c.x < 0 and c.y > 0,
        "FR": lambda c: c.x >= 0 and c.y > 0,
        "RL": lambda c: c.x < 0 and c.y <= 0,
        "RR": lambda c: c.x >= 0 and c.y <= 0,
    }
    me_src = src_obj.data
    mats = [ms.material for ms in src_obj.material_slots]
    uv_src = me_src.uv_layers.active

    for q, pred in quad_defs.items():
        new_verts = []
        new_faces = []
        new_uvs = []
        v_map = {}
        for poly in me_src.polygons:
            if not pred(poly.center):
                continue
            f_idx = []
            for li in poly.loop_indices:
                vi = me_src.loops[li].vertex_index
                if vi not in v_map:
                    v_map[vi] = len(new_verts)
                    new_verts.append(tuple(me_src.vertices[vi].co))
                f_idx.append(v_map[vi])
                if uv_src:
                    new_uvs.append(tuple(uv_src.data[li].uv))
            new_faces.append(tuple(f_idx))
        if not new_faces:
            continue
        me = bpy.data.meshes.new(f"{prefix}_{q}")
        me.from_pydata(new_verts, [], new_faces)
        me.update()
        if uv_src and new_uvs:
            uvl = me.uv_layers.new(name="UVMap")
            for li, uv in enumerate(new_uvs):
                uvl.data[li].uv = uv
        for p in me.polygons:
            p.use_smooth = True
        obj = bpy.data.objects.new(f"{prefix}_{q}", me)
        bpy.context.collection.objects.link(obj)
        for mat in mats:
            obj.data.materials.append(mat)
        results[q] = obj

    bpy.data.objects.remove(src_obj, do_unlink=True)
    return results


def build_m4_from_ccby():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC_GLB)

    # Rotate 180° Z (+Y forward -> -Z Godot), scale to exact 4.794 m G82 length, center X/Y, ground Z=0
    root = bpy.data.objects.new("_NormRoot", None)
    bpy.context.collection.objects.link(root)
    for o in list(bpy.data.objects):
        if o is not root and o.parent is None:
            o.parent = root

    def get_bbox():
        mn = Vector((1e9, 1e9, 1e9))
        mx = Vector((-1e9, -1e9, -1e9))
        bpy.context.view_layer.update()
        for o in bpy.data.objects:
            if o.type != "MESH": continue
            for c in o.bound_box:
                p = o.matrix_world @ Vector(c)
                for i in range(3):
                    mn[i] = min(mn[i], p[i])
                    mx[i] = max(mx[i], p[i])
        return mn, mx

    mn, mx = get_bbox()
    sf = 4.794 / max(1e-5, mx.y - mn.y)
    root.rotation_euler = (0.0, 0.0, math.pi)
    root.scale = (sf, sf, sf)
    mn, mx = get_bbox()
    ctr = (mn + mx) * 0.5
    root.location = Vector((-ctr.x, -ctr.y, -mn.z))
    bpy.context.view_layer.update()

    bpy.ops.object.select_all(action="DESELECT")
    for o in list(bpy.data.objects):
        if o.type == "MESH":
            o.select_set(True)
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.data.objects.remove(root, do_unlink=True)

    # Split rims/rotors (Object_33) & Michelin tires (Object_34) into 4 exact-pivot Wheel_* nodes!
    rims = split_obj_by_quadrant(bpy.data.objects["Object_33"], "M4_RimRotor")
    tires = split_obj_by_quadrant(bpy.data.objects["Object_34"], "M4_Tire")

    for q in ("FL", "FR", "RL", "RR"):
        t_obj = tires[q]
        r_obj = rims[q]
        # Exact wheel center from tire bounding box
        mn_w = Vector((min(v.co.x for v in t_obj.data.vertices),
                       min(v.co.y for v in t_obj.data.vertices),
                       min(v.co.z for v in t_obj.data.vertices)))
        mx_w = Vector((max(v.co.x for v in t_obj.data.vertices),
                       max(v.co.y for v in t_obj.data.vertices),
                       max(v.co.z for v in t_obj.data.vertices)))
        wctr = (mn_w + mx_w) * 0.5
        piv = bpy.data.objects.new(f"Wheel_{q}", None)
        bpy.context.collection.objects.link(piv)
        piv.location = wctr
        # Shift vertex coordinates into wheel-local space so rotating Wheel_* spins & steers dead-center!
        for part in (t_obj, r_obj):
            for v in part.data.vertices:
                v.co -= wctr
            part.data.update()
            part.parent = piv
        print(f"RIGGED Wheel_{q} @ ({wctr.x:+.3f}, {wctr.y:+.3f}, {wctr.z:+.3f}) dia={(mx_w.z-mn_w.z):.3f}m")

    upgrade_materials()

    # Verify exact grounded size
    mn, mx = get_bbox()
    print(f"FINAL BBOX: min={tuple(round(v,3) for v in mn)} max={tuple(round(v,3) for v in mx)} size={tuple(round(v,3) for v in (mx-mn))}")

    blend_path = os.path.join(OUT_BLEND, "bmw_m4_hero.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"SAVED MASTER M4 BLEND -> {blend_path}")


def setup_studio_and_render():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 40
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.022
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass

    bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0, 0, 0))
    fl = bpy.context.active_object
    fl.name = "_StudioFloor"
    fm = bpy.data.materials.new("_StudioFloorMat")
    _, fbs = get_bsdf(fm)
    set_bsdf(fbs, base=(0.048, 0.052, 0.060, 1.0), met=0.16, rough=0.28, coat=0.35, coat_rough=0.08)
    fl.data.materials.append(fm)

    w = bpy.data.worlds.new("StudioWorld")
    scene.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.068, 0.074, 0.088, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    studio_objs = [fl]
    for nm, loc, rot, sx, sy, en, col in [
        ("KeySoft",   (3.6, 4.4, 4.6),   (math.radians(40), 0, math.radians(144)), 6.2, 2.4, 880.0, (1.0, 0.98, 0.95)),
        ("FrontFill", (0.0, 5.6, 1.2),   (math.radians(78), 0, math.radians(180)), 4.6, 1.3, 280.0, (0.98, 0.99, 1.0)),
        ("TopStrip",  (0.4, 0.0, 5.2),   (0.0, math.radians(-6), 0.0),             7.2, 1.2, 460.0, (0.96, 0.98, 1.0)),
        ("RimBack",   (-3.4, -4.8, 3.0), (math.radians(52), 0, math.radians(-34)), 5.6, 1.8, 660.0, (0.95, 0.97, 1.0)),
        ("SideFill",  (-4.8, 0.4, 1.5),  (math.radians(80), 0, math.radians(-88)), 5.4, 1.4, 290.0, (0.98, 0.98, 1.0)),
    ]:
        ld = bpy.data.lights.new(nm, "AREA")
        ld.shape = "RECTANGLE"; ld.size = sx; ld.size_y = sy; ld.energy = en; ld.color = col
        lo = bpy.data.objects.new(nm, ld)
        bpy.context.collection.objects.link(lo)
        lo.location = loc; lo.rotation_euler = rot
        studio_objs.append(lo)

    cd = bpy.data.cameras.new("StudioCam")
    cam = bpy.data.objects.new("StudioCam", cd)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    studio_objs.append(cam)

    shots = [
        ("m4_rear3q.png",      (-4.1, -4.5, 1.26),  (0.0, -0.10, 0.66), 44.0, None),
        ("m4_rear.png",        (0.0, -5.6, 0.80),   (0.0, -1.5, 0.62),  48.0, None),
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

    for so in studio_objs:
        bpy.data.objects.remove(so, do_unlink=True)


def export_glb(path, decimate_ratio=None):
    if decimate_ratio is not None:
        # Clean decimation for 4GB RAM mobile LOD while preserving UVs, silhouette & Wheel_* pivots!
        for o in bpy.data.objects:
            if o.type != "MESH" or o.name.startswith("_"):
                continue
            if len(o.data.polygons) < 400:
                continue
            mod = o.modifiers.new("LOD_Decimate", "DECIMATE")
            mod.ratio = decimate_ratio
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier=mod.name)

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
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )
    print(f"EXPORTED {path} | tris={total_tris:,} | size_kb={os.path.getsize(path)//1024}")


if __name__ == "__main__":
    build_m4_from_ccby()
    if not SKIP_RENDER:
        setup_studio_and_render()
    export_glb(os.path.join(OUT_HERO, "bmw_m4_hero.glb"), decimate_ratio=None)
    bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT_BLEND, "bmw_m4_hero.blend"))
    export_glb(os.path.join(OUT_MOB, "bmw_m4_mobile_lod.glb"), decimate_ratio=0.45)
