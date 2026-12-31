"""
Apex Pass — Showroom PBR & Wheel-Rig Upgrade for Porsche 911, Ferrari 458 Spider & Plymouth Superbird
Brings ALL 3 cars up to the BMW M4 Competition showroom standard:
  - Ferrari 458 Spider (351K tris): fixes flat matte met=0.2/rgh=0.8 plastic -> liquid-mirror Rosso Corsa,
    dark-tinted glass, clear smoked headlights w/ LEDs, 2x2 wet carbon fiber, gunmetal forged wheels,
    rich Pirelli rubber, mirror chrome triple exhausts, ruby 3D LED halo taillights, rigged Wheel_FL/FR/RL/RR!
  - Porsche 911 Carrera 4S (477K tris): rich deep liquid Porsche Racing Yellow, dark-smoked glass,
    crystal PDLS+ headlights w/ blazing LEDs, ruby lightbar, wet carbon aero, satin rubber, rigged Wheel_FL/FR/RL/RR!
  - 1970 Plymouth Superbird (75K tris): deep wet Petty Blue clearcoat, mirror showroom chrome,
    dark-tinted glass, richer vinyl roof & Goodyear rubber, glowing ruby/amber lamps!
"""
import bpy
import math
import os
from mathutils import Vector

ROOT = r"D:\apex-pass-main\apex-pass-main"
TEX_M4 = os.path.join(ROOT, "assets", "textures_m4")
OUT_REND = r"C:\Users\DELL\.gemini\antigravity\brain\2dd7fa6d-c812-4ccb-96b5-18c51182cb83"


def get_bsdf(mat):
    mat.use_nodes = True
    nt = mat.node_tree
    b = nt.nodes.get("Principled BSDF")
    if b is None:
        b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    return nt, b


def set_b(b, base=None, met=None, rough=None, coat=None, coat_r=None, spec=None, alpha=None, em=None, em_s=None):
    if base is not None: b.inputs["Base Color"].default_value = base
    if met is not None: b.inputs["Metallic"].default_value = met
    if rough is not None: b.inputs["Roughness"].default_value = rough
    if spec is not None and "Specular IOR Level" in b.inputs: b.inputs["Specular IOR Level"].default_value = spec
    if coat is not None and "Coat Weight" in b.inputs: b.inputs["Coat Weight"].default_value = coat
    if coat_r is not None and "Coat Roughness" in b.inputs: b.inputs["Coat Roughness"].default_value = coat_r
    if alpha is not None: b.inputs["Alpha"].default_value = alpha
    if em is not None and "Emission Color" in b.inputs: b.inputs["Emission Color"].default_value = (*em, 1.0)
    if em_s is not None and "Emission Strength" in b.inputs: b.inputs["Emission Strength"].default_value = em_s


def apply_carbon_tex(nt, b, scale=8.0):
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (scale, scale, 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
    for fn, sock, cs in [
        ("m4_carbon_albedo.png", "Base Color", "sRGB"),
        ("m4_carbon_rough.png", "Roughness", "Non-Color"),
    ]:
        p = os.path.join(TEX_M4, fn)
        if os.path.exists(p):
            tn = nt.nodes.new("ShaderNodeTexImage")
            tn.image = bpy.data.images.load(p, check_existing=True)
            tn.image.colorspace_settings.name = cs
            nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"])
            nt.links.new(tn.outputs["Color"], b.inputs[sock])
    np_p = os.path.join(TEX_M4, "m4_carbon_normal.png")
    if os.path.exists(np_p):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = bpy.data.images.load(np_p, check_existing=True)
        tn.image.colorspace_settings.name = "Non-Color"
        nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = 1.1
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])


def render_studio(tag, samples=32):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.025
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass

    mn_z = min(
        (o.matrix_world @ Vector(c)).z
        for o in bpy.data.objects if o.type == "MESH"
        for c in o.bound_box
    )
    bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0, 0, mn_z))
    fl = bpy.context.active_object; fl.name = "_StudioFloor"
    fm = bpy.data.materials.new("_FloorMat")
    _, fb = get_bsdf(fm)
    set_b(fb, base=(0.048, 0.052, 0.060, 1.0), met=0.16, rough=0.28, coat=0.35, coat_r=0.08)
    fl.data.materials.append(fm)

    w = bpy.data.worlds.new("_W"); scene.world = w; w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.068, 0.074, 0.088, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    studio = [fl]
    for nm, loc, rot, sx, sy, en, col in [
        ("KeySoft",   (3.6, 4.4, 4.6),   (math.radians(40), 0, math.radians(144)), 6.2, 2.4, 880.0, (1.0, 0.98, 0.95)),
        ("FrontFill", (0.0, 5.6, 1.2),   (math.radians(78), 0, math.radians(180)), 4.6, 1.3, 280.0, (0.98, 0.99, 1.0)),
        ("TopStrip",  (0.4, 0.0, 5.2),   (0.0, math.radians(-6), 0.0),             7.2, 1.2, 460.0, (0.96, 0.98, 1.0)),
        ("RimBack",   (-3.4, -4.8, 3.0), (math.radians(52), 0, math.radians(-34)), 5.6, 1.8, 660.0, (0.95, 0.97, 1.0)),
        ("SideFill",  (-4.8, 0.4, 1.5),  (math.radians(80), 0, math.radians(-88)), 5.4, 1.4, 290.0, (0.98, 0.98, 1.0)),
    ]:
        ld = bpy.data.lights.new(nm, "AREA")
        ld.shape = "RECTANGLE"; ld.size = sx; ld.size_y = sy; ld.energy = en; ld.color = col
        lo = bpy.data.objects.new(nm, ld); bpy.context.collection.objects.link(lo)
        lo.location = loc; lo.rotation_euler = rot; studio.append(lo)

    cd = bpy.data.cameras.new("_Cam"); cam = bpy.data.objects.new("_Cam", cd)
    bpy.context.collection.objects.link(cam); scene.camera = cam; cd.lens = 44.0; studio.append(cam)

    for sfx, pos, tgt in [
        ("front3q", (-4.2, 4.6, 1.20),  (0.0, 0.12, 0.62)),
        ("rear3q",  (-4.1, -4.5, 1.26), (0.0, -0.10, 0.66)),
    ]:
        cam.location = Vector(pos)
        cam.rotation_euler = (Vector(tgt) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(OUT_REND, f"upg_{tag}_{sfx}.png")
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED upg_{tag}_{sfx}.png")

    for o in studio:
        bpy.data.objects.remove(o, do_unlink=True)


def export_glb(path, decimate_ratio=None, min_dec_polys=600):
    if decimate_ratio is not None:
        for o in bpy.data.objects:
            if o.type != "MESH" or o.name.startswith("_"): continue
            if len(o.data.polygons) < min_dec_polys: continue
            mod = o.modifiers.new("LOD_Dec", "DECIMATE")
            mod.ratio = decimate_ratio
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier=mod.name)

    bpy.ops.object.select_all(action="DESELECT")
    objs = [o for o in bpy.data.objects if o.type in ("MESH", "EMPTY") and not o.name.startswith("_")]
    for o in objs: o.select_set(True)
    deps = bpy.context.evaluated_depsgraph_get()
    tris = 0
    for o in objs:
        if o.type == "MESH":
            ev = o.evaluated_get(deps); me = ev.to_mesh(); me.calc_loop_triangles()
            tris += len(me.loop_triangles); ev.to_mesh_clear()

    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True,
        export_yup=True, export_apply=True, export_texcoords=True,
        export_normals=True, export_materials="EXPORT",
    )
    print(f"EXPORTED {path} | tris={tris:,} | size_kb={os.path.getsize(path)//1024}")


def split_lr(obj, prefix_l, prefix_r):
    """Split a symmetric axle mesh along X=0 into left and right objects."""
    me_src = obj.data
    mats = [ms.material for ms in obj.material_slots]
    uv_src = me_src.uv_layers.active
    out = {}
    for side, pred, nm in [("L", lambda x: x < 0, prefix_l), ("R", lambda x: x >= 0, prefix_r)]:
        nv, nf, nuv, vmap = [], [], [], {}
        mat_idx = []
        for poly in me_src.polygons:
            cx = (obj.matrix_world @ poly.center).x
            if not pred(cx): continue
            fi = []
            for li in poly.loop_indices:
                vi = me_src.loops[li].vertex_index
                if vi not in vmap:
                    vmap[vi] = len(nv)
                    nv.append(tuple(obj.matrix_world @ me_src.vertices[vi].co))
                fi.append(vmap[vi])
                if uv_src: nuv.append(tuple(uv_src.data[li].uv))
            nf.append(tuple(fi)); mat_idx.append(poly.material_index)
        if not nf: continue
        me = bpy.data.meshes.new(nm)
        me.from_pydata(nv, [], nf); me.update()
        if uv_src and nuv:
            uvl = me.uv_layers.new(name="UVMap")
            for li, uv in enumerate(nuv): uvl.data[li].uv = uv
        for p, mi in zip(me.polygons, mat_idx):
            p.use_smooth = True; p.material_index = mi
        o_new = bpy.data.objects.new(nm, me)
        bpy.context.collection.objects.link(o_new)
        for m in mats: o_new.data.materials.append(m)
        out[side] = o_new
    bpy.data.objects.remove(obj, do_unlink=True)
    return out


# =====================================================================
# 1. FERRARI 458 SPIDER — ROSSO CORSA SHOWROOM OVERHAUL + WHEEL RIGGING
# =====================================================================
def upgrade_ferrari():
    print("\n================ UPGRADING FERRARI 458 SPIDER ================")
    src = os.path.join(ROOT, "assets", "models_v11", "ferrari_hero_v11.glb")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)

    # Apply transforms cleanly so wheel pivot local math is exact
    bpy.ops.object.select_all(action="DESELECT")
    for o in list(bpy.data.objects):
        if o.type == "MESH": o.select_set(True)
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Remove any old empty nodes
    for o in list(bpy.data.objects):
        if o.type == "EMPTY": bpy.data.objects.remove(o, do_unlink=True)

    # Upgrade all 26 flat chalky plastic materials into liquid-mirror Ferrari showroom PBR!
    for m in bpy.data.materials:
        nt, b = get_bsdf(m)
        n = m.name
        if n == "Body_Color":
            set_b(b, base=(0.56, 0.010, 0.008, 1.0), met=0.38, rough=0.075, coat=1.0, coat_r=0.008, spec=0.98)
        elif n == "Carbon_Fiber":
            set_b(b, base=(0.06, 0.065, 0.072, 1.0), met=0.28, rough=0.18, coat=1.0, coat_r=0.014, spec=0.92)
            apply_carbon_tex(nt, b, scale=10.0)
        elif n == "Glass_Gray":
            set_b(b, base=(0.012, 0.018, 0.024, 1.0), met=0.14, rough=0.015, coat=0.96, coat_r=0.008, alpha=0.46, spec=0.88)
        elif n == "Projector_Glass":
            set_b(b, base=(0.05, 0.065, 0.085, 1.0), met=0.08, rough=0.010, coat=1.0, coat_r=0.005, alpha=0.20, spec=0.95)
            m.use_backface_culling = False
        elif n == "Turn_Signal_LED":
            set_b(b, base=(0.98, 0.99, 1.0, 1.0), met=0.0, rough=0.05, em=(0.95, 0.98, 1.0), em_s=6.5)
        elif n == "Taillight_LED_Ruby":
            set_b(b, base=(0.82, 0.01, 0.01, 1.0), met=0.0, rough=0.04, em=(1.0, 0.018, 0.010), em_s=4.5)
        elif n == "Taillight_Clear_Smoke":
            set_b(b, base=(0.06, 0.008, 0.010, 1.0), met=0.10, rough=0.014, coat=1.0, coat_r=0.006, alpha=0.28)
        elif n == "Taillight_Glass":
            set_b(b, base=(0.58, 0.008, 0.010, 1.0), met=0.12, rough=0.02, coat=1.0, coat_r=0.008, em=(0.95, 0.015, 0.008), em_s=1.4)
        elif n == "Rear_Reflector_Ruby":
            set_b(b, base=(0.48, 0.006, 0.008, 1.0), met=0.22, rough=0.08, coat=1.0, coat_r=0.01, em=(0.85, 0.015, 0.010), em_s=0.6)
        elif n == "metal_chrome":
            set_b(b, base=(0.92, 0.94, 0.96, 1.0), met=1.0, rough=0.04, coat=0.7)
        elif n == "metal_gray":
            # Forged dark gunmetal 5-spoke Ferrari wheels & brake rotors!
            set_b(b, base=(0.30, 0.32, 0.35, 1.0), met=0.94, rough=0.16, coat=0.82, coat_r=0.03)
        elif n == "Ferrari_Yellow":
            set_b(b, base=(0.94, 0.66, 0.005, 1.0), met=0.18, rough=0.12, coat=1.0, coat_r=0.015)
        elif n == "Tires":
            set_b(b, base=(0.022, 0.023, 0.026, 1.0), met=0.0, rough=0.72, spec=0.35)
        elif n == "plastic_gray":
            set_b(b, base=(0.028, 0.030, 0.035, 1.0), met=0.18, rough=0.28, coat=0.45)
        elif n == "Interior_dark" or n == "Leather" or n == "Carpet":
            set_b(b, base=(0.025, 0.026, 0.030, 1.0), met=0.03, rough=0.52, coat=0.08)
        elif n == "Interior_light":
            # Keep deep charcoal Alcantara (shared with Ferrari inner wheel-well liners!)
            set_b(b, base=(0.045, 0.048, 0.055, 1.0), met=0.02, rough=0.58, coat=0.06)
        elif n == "Leather_red":
            set_b(b, base=(0.44, 0.028, 0.024, 1.0), met=0.03, rough=0.44, coat=0.14)
        elif n == "Dark_Chrome_Bowl":
            set_b(b, base=(0.05, 0.055, 0.062, 1.0), met=0.96, rough=0.12, coat=0.9)
        elif n == "Taillight_Bezel_Black":
            set_b(b, base=(0.014, 0.015, 0.018, 1.0), met=0.22, rough=0.08, coat=1.0)
        elif n == "Plate_LED_White":
            set_b(b, base=(0.98, 0.99, 1.0, 1.0), em=(0.96, 0.98, 1.0), em_s=3.2)

    # Rig 4 exact-pivot Wheel_* hierarchies so wheels spin & steer live in Godot!
    groups = {
        "FL": ["wheel.002", "rim_fl", "tire.002", "brake.002", "centre.002", "nuts.002"],
        "FR": ["wheel.003", "rim_fr", "tire.003", "brake.003", "centre.003", "nuts.003"],
        "RL": ["wheel.001", "rim_rl", "tire.001", "brake.001", "centre.001", "nuts.001"],
        "RR": ["wheel",     "rim_rr", "tire",     "brake",     "centre",     "nuts"],
    }
    for q, names in groups.items():
        objs = [bpy.data.objects[nm] for nm in names if nm in bpy.data.objects]
        tire = objs[2]  # tire object defines exact center
        mn = Vector((min(v.co.x for v in tire.data.vertices), min(v.co.y for v in tire.data.vertices), min(v.co.z for v in tire.data.vertices)))
        mx = Vector((max(v.co.x for v in tire.data.vertices), max(v.co.y for v in tire.data.vertices), max(v.co.z for v in tire.data.vertices)))
        wctr = (mn + mx) * 0.5
        piv = bpy.data.objects.new(f"Wheel_{q}", None)
        bpy.context.collection.objects.link(piv); piv.location = wctr
        for part in objs:
            for v in part.data.vertices: v.co -= wctr
            part.data.update()
            part.parent = piv
        print(f"RIGGED Ferrari Wheel_{q} @ ({wctr.x:+.3f}, {wctr.y:+.3f}, {wctr.z:+.3f})")

    os.makedirs(os.path.join(ROOT, "assets", "models_v11", "source"), exist_ok=True)
    blend_p = os.path.join(ROOT, "assets", "models_v11", "source", "ferrari_hero_v11.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_p)
    render_studio("ferrari", samples=32)
    export_glb(os.path.join(ROOT, "assets", "models_v11", "ferrari_hero_v11.glb"), decimate_ratio=None)
    bpy.ops.wm.open_mainfile(filepath=blend_p)
    export_glb(os.path.join(ROOT, "assets", "models_mobile", "ferrari_mobile_lod.glb"), decimate_ratio=0.38)


# =====================================================================
# 2. PORSCHE 911 CARRERA 4S — DEEP RACING YELLOW + WHEEL RIGGING
# =====================================================================
def upgrade_porsche():
    print("\n================ UPGRADING PORSCHE 911 CARRERA 4S ================")
    src = os.path.join(ROOT, "assets", "models_porsche", "porsche_911_hero.glb")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)

    bpy.ops.object.select_all(action="DESELECT")
    for o in list(bpy.data.objects):
        if o.type == "MESH": o.select_set(True)
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in list(bpy.data.objects):
        if o.type == "EMPTY": bpy.data.objects.remove(o, do_unlink=True)

    for m in bpy.data.materials:
        nt, b = get_bsdf(m)
        n = m.name
        if n == "Porsche_Paint_Yellow":
            # Deep rich saturated Porsche Racing Yellow Metallic clearcoat (kills pale custard look!)
            set_b(b, base=(0.86, 0.44, 0.002, 1.0), met=0.22, rough=0.075, coat=1.0, coat_r=0.008, spec=0.98)
        elif n == "Porsche_Window_Glass":
            set_b(b, base=(0.010, 0.016, 0.022, 1.0), met=0.14, rough=0.015, coat=0.95, coat_r=0.008, alpha=0.62, spec=0.82)
        elif n == "Porsche_Glass_Clear":
            set_b(b, base=(0.05, 0.065, 0.08, 1.0), met=0.10, rough=0.010, coat=1.0, coat_r=0.005, alpha=0.16, spec=0.95)
        elif n == "Porsche_Headlight_LED":
            set_b(b, base=(0.98, 0.99, 1.0, 1.0), em=(0.95, 0.98, 1.0), em_s=7.0)
        elif n == "Porsche_Lightbar_Ruby":
            set_b(b, rough=0.03, coat=1.0, coat_r=0.01, em_s=3.2)
        elif n == "Porsche_Dark_Chrome_Bowl":
            set_b(b, base=(0.028, 0.032, 0.038, 1.0), met=0.96, rough=0.12, coat=0.95)
        elif n == "Porsche_Caliper_Yellow":
            set_b(b, base=(0.90, 0.50, 0.002, 1.0), met=0.20, rough=0.12, coat=1.0, coat_r=0.015)
        elif n == "Porsche_Rim_Forged":
            set_b(b, base=(0.20, 0.21, 0.24, 1.0), met=0.96, rough=0.16, coat=0.85, coat_r=0.03)
        elif n == "Porsche_Tire_Rubber":
            set_b(b, met=0.0, rough=0.72, spec=0.35)
        elif n == "Porsche_Carbon":
            set_b(b, met=0.28, rough=0.18, coat=1.0, coat_r=0.014, spec=0.92)
        elif n == "Porsche_Gloss_Black":
            set_b(b, base=(0.012, 0.014, 0.018, 1.0), met=0.20, rough=0.07, coat=1.0, coat_r=0.012)

    # Split axle wheel meshes into exact Wheel_FL/FR/RL/RR (keeping calipers Cylinder.000_3 / .001_3 fixed!)
    rr_rim = split_lr(bpy.data.objects["Cylinder.000_0"], "P_Rim_RL", "P_Rim_RR")
    rr_rot = split_lr(bpy.data.objects["Cylinder.000_1"], "P_Rot_RL", "P_Rot_RR")
    rr_tir = split_lr(bpy.data.objects["Cylinder.000_2"], "P_Tir_RL", "P_Tir_RR")
    fr_rim = split_lr(bpy.data.objects["Cylinder.001_0"], "P_Rim_FL", "P_Rim_FR")
    fr_rot = split_lr(bpy.data.objects["Cylinder.001_1"], "P_Rot_FL", "P_Rot_FR")
    fr_tir = split_lr(bpy.data.objects["Cylinder.001_2"], "P_Tir_FL", "P_Tir_FR")

    wmap = {
        "FL": (fr_tir["L"], fr_rim["L"], fr_rot["L"], bpy.data.objects["wheel_cap_FL"], bpy.data.objects["wheel_lugs_FL"]),
        "FR": (fr_tir["R"], fr_rim["R"], fr_rot["R"], bpy.data.objects["wheel_cap_FR"], bpy.data.objects["wheel_lugs_FR"]),
        "RL": (rr_tir["L"], rr_rim["L"], rr_rot["L"], bpy.data.objects["wheel_cap_RL"], bpy.data.objects["wheel_lugs_RL"]),
        "RR": (rr_tir["R"], rr_rim["R"], rr_rot["R"], bpy.data.objects["wheel_cap_RR"], bpy.data.objects["wheel_lugs_RR"]),
    }
    for q, parts in wmap.items():
        tire = parts[0]
        mn = Vector((min(v.co.x for v in tire.data.vertices), min(v.co.y for v in tire.data.vertices), min(v.co.z for v in tire.data.vertices)))
        mx = Vector((max(v.co.x for v in tire.data.vertices), max(v.co.y for v in tire.data.vertices), max(v.co.z for v in tire.data.vertices)))
        wctr = (mn + mx) * 0.5
        piv = bpy.data.objects.new(f"Wheel_{q}", None)
        bpy.context.collection.objects.link(piv); piv.location = wctr
        for part in parts:
            for v in part.data.vertices: v.co -= wctr
            part.data.update()
            part.parent = piv
        print(f"RIGGED Porsche Wheel_{q} @ ({wctr.x:+.3f}, {wctr.y:+.3f}, {wctr.z:+.3f})")

    os.makedirs(os.path.join(ROOT, "assets", "models_porsche", "source"), exist_ok=True)
    blend_p = os.path.join(ROOT, "assets", "models_porsche", "source", "porsche_911_hero.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_p)
    render_studio("porsche", samples=32)
    export_glb(os.path.join(ROOT, "assets", "models_porsche", "porsche_911_hero.glb"), decimate_ratio=None)
    bpy.ops.wm.open_mainfile(filepath=blend_p)
    export_glb(os.path.join(ROOT, "assets", "models_mobile", "porsche_911_mobile_lod.glb"), decimate_ratio=0.30)


# =====================================================================
# 3. 1970 PLYMOUTH ROAD RUNNER SUPERBIRD — SHOWROOM PBR POLISH
# =====================================================================
def upgrade_superbird():
    print("\n================ UPGRADING PLYMOUTH SUPERBIRD ================")
    blend_p = os.path.join(ROOT, "assets", "models_superbird", "source", "superbird_hero.blend")
    bpy.ops.wm.open_mainfile(filepath=blend_p)

    for m in bpy.data.materials:
        nt, b = get_bsdf(m)
        n = m.name
        if n == "Superbird_Paint_PettyBlue":
            # Deep rich liquid-mirror Petty Blue clearcoat!
            set_b(b, base=(0.032, 0.25, 0.68, 1.0), met=0.40, rough=0.070, coat=1.0, coat_r=0.008, spec=0.98)
        elif n == "Superbird_Chrome":
            set_b(b, base=(0.95, 0.96, 0.98, 1.0), met=1.0, rough=0.025, coat=0.6)
        elif n == "Superbird_Window_Glass":
            set_b(b, base=(0.012, 0.018, 0.024, 1.0), met=0.14, rough=0.012, coat=0.95, coat_r=0.008, alpha=0.58, spec=0.80)
        elif n == "Superbird_Vinyl_Roof":
            set_b(b, base=(0.018, 0.019, 0.022, 1.0), met=0.02, rough=0.58, spec=0.38)
        elif n == "Superbird_Rallye_Argent":
            set_b(b, base=(0.64, 0.66, 0.70, 1.0), met=0.92, rough=0.18, coat=0.7)
        elif n == "Superbird_Tire_Sidewall" or n == "Superbird_Tire_Tread":
            set_b(b, met=0.0, rough=0.74, spec=0.32)
        elif n == "Superbird_Taillight_Ruby":
            set_b(b, rough=0.04, coat=1.0, coat_r=0.01, em_s=3.4)
        elif n == "Superbird_TurnSignal_Clear":
            set_b(b, rough=0.06, coat=1.0, coat_r=0.01, em_s=2.6)

    bpy.ops.wm.save_as_mainfile(filepath=blend_p)
    render_studio("superbird", samples=32)
    export_glb(os.path.join(ROOT, "assets", "models_superbird", "superbird_hero.glb"), decimate_ratio=None)
    bpy.ops.wm.open_mainfile(filepath=blend_p)
    export_glb(os.path.join(ROOT, "assets", "models_mobile", "superbird_mobile_lod.glb"), decimate_ratio=0.55)


if __name__ == "__main__":
    upgrade_ferrari()
    print("\nFERRARI WHEEL-WELL FIX COMPLETE!")
