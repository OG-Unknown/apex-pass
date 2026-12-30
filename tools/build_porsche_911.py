"""
Apex Pass — Porsche 911 Carrera 4S (Racing Yellow) V2 EXTREME DETAILING Builder
Base geometry: "Free Porsche 911 Carrera 4S" by Karol Miklas (Sketchfab, CC-BY)
Remodeled & upgraded in Blender 5.3.1 with AAA motorsport hardware:
  1. Strips 177K-poly duplicate `coat` shell (`boot.011_0` / `boot.011_0.001`).
  2. Straightens steered front wheels (+20.0 deg -> 90.00 deg exact axis alignment) & mirrors axle.
  3. Orients +Y forward (-> -Z Godot), grounds Z=0.0000, scales to exact 4.491 m real length.
  4. Splits & UV-maps cross-drilled brushed steel brake rotors (1024x1024 albedo/normal/rough).
  5. Adds 4-point Porsche PDLS+ Matrix LED DRL pills + smoked dark-chrome headlight bowls.
  6. Adds high-gloss Black-Optics window surround trim + heat-tinted titanium quad exhaust tips
     with deep matte-soot interior bores.
  7. Adds sculpted satin-carbon aero package: contoured front chin lip splitter, side-skirt
     blades, and 4 vertical rear diffuser strakes between the quad exhausts.
  8. Adds bolted anodized front & rear license-plate frames + twin cool-white rear LED plate lamps.
  9. Adds 4 enameled Porsche-crest wheel center caps + 20 gleaming chrome lug bolts.
 10. Exports BOTH Ultra Hero GLB and 4 GB RAM Mobile LOD GLB.
"""
import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix

SCRATCH_GLB = r"C:\Users\DELL\.gemini\antigravity\brain\c91e8ee4-5ef1-4363-8e33-5669d6934484\scratch\cand1\911-draco.glb"
ROOT = r"d:\Car Game"
TEX_DIR = os.path.join(ROOT, "assets", "textures_porsche")
TEX_SHARED = os.path.join(ROOT, "assets", "textures")
OUT_HERO = os.path.join(ROOT, "assets", "models_porsche")
OUT_MOB = os.path.join(ROOT, "assets", "models_mobile")
os.makedirs(OUT_HERO, exist_ok=True)
os.makedirs(OUT_MOB, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_img(path, colorspace='sRGB'):
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    return img


def make_mat(name, base=(0.5, 0.5, 0.5, 1.0), metallic=0.0, rough=0.4,
             coat=0.0, coat_rough=0.04, alpha=1.0,
             emission=None, em_str=0.0,
             albedo_tex=None, normal_tex=None, rough_tex=None, mr_tex=None, em_tex=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = base
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = coat_rough
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
    if emission is not None and em_str > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = em_str
    if albedo_tex and os.path.exists(albedo_tex):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = load_img(albedo_tex, 'sRGB')
        nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    if rough_tex and os.path.exists(rough_tex):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = load_img(rough_tex, 'Non-Color')
        nt.links.new(tn.outputs["Color"], bsdf.inputs["Roughness"])
    if mr_tex and os.path.exists(mr_tex):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = load_img(mr_tex, 'Non-Color')
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(tn.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    if normal_tex and os.path.exists(normal_tex):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = load_img(normal_tex, 'Non-Color')
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = 1.0
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    if em_tex and os.path.exists(em_tex):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = load_img(em_tex, 'sRGB')
        nt.links.new(tn.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = max(em_str, 1.2)
    return mat


def bake_world_and_unparent(objs):
    for o in objs:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
        o.data.transform(mw)
        o.data.update()


def straighten_front_wheels(wheel_objs, tire_obj, rear_tire_obj, car_center_x):
    r_left = [v.co for v in rear_tire_obj.data.vertices if v.co.x < car_center_x]
    r_right = [v.co for v in rear_tire_obj.data.vertices if v.co.x >= car_center_x]
    rear_y = 0.5 * ((sum(r_left, Vector()) / len(r_left)).y + (sum(r_right, Vector()) / len(r_right)).y)

    side_info = {}
    for side, cond in [('L', lambda x: x < car_center_x), ('R', lambda x: x >= car_center_x)]:
        pts = [v.co for v in tire_obj.data.vertices if cond(v.co.x)]
        c = sum(pts, Vector()) / len(pts)
        cxx = sum((p.x - c.x) ** 2 for p in pts) / len(pts)
        cyy = sum((p.y - c.y) ** 2 for p in pts) / len(pts)
        cxy = sum((p.x - c.x) * (p.y - c.y) for p in pts) / len(pts)
        ang = 0.5 * math.atan2(2.0 * cxy, cxx - cyy)
        delta = (math.pi * 0.5 - ang) if ang > 0 else (-math.pi * 0.5 - ang)
        side_info[side] = (c, delta)

    target_y = 0.5 * (side_info['L'][0].y + side_info['R'][0].y)
    half_x = 0.5 * (abs(side_info['L'][0].x - car_center_x) + abs(side_info['R'][0].x - car_center_x))
    target_x = {'L': car_center_x - half_x, 'R': car_center_x + half_x}

    for obj in wheel_objs:
        me = obj.data
        for v in me.vertices:
            side = 'L' if v.co.x < car_center_x else 'R'
            c, delta = side_info[side]
            rel = v.co - c
            rot = Matrix.Rotation(delta, 3, 'Z') @ rel
            v.co = Vector((target_x[side] + rot.x, target_y + rot.y, c.z + rot.z))
        me.update()
    print(f"FRONT WHEELS STRAIGHTENED | wheelbase(pre-scale)={abs(target_y - rear_y):.4f} m")


def split_rotor_from_wheel_inner(obj, tire_obj, car_center_x, mat_rotor, mat_inner):
    centers = {}
    for side, cond in [('L', lambda x: x < car_center_x), ('R', lambda x: x >= car_center_x)]:
        pts = [v.co for v in tire_obj.data.vertices if cond(v.co.x)]
        centers[side] = sum(pts, Vector()) / len(pts)

    me = obj.data
    me.materials.clear()
    me.materials.append(mat_inner)  # slot 0
    me.materials.append(mat_rotor)  # slot 1

    rim_max = {
        'L': max(abs(v.co.x - car_center_x) for v in me.vertices if v.co.x < car_center_x),
        'R': max(abs(v.co.x - car_center_x) for v in me.vertices if v.co.x >= car_center_x),
    }
    uv_layer = me.uv_layers.active or me.uv_layers.new(name="UVMap")
    rotor_count = 0
    for poly in me.polygons:
        pc = poly.center
        side = 'L' if pc.x < car_center_x else 'R'
        wc = centers[side]
        dy = pc.y - wc.y
        dz = pc.z - wc.z
        rad = math.sqrt(dy * dy + dz * dz)
        depth_from_face = rim_max[side] - abs(pc.x - car_center_x)
        if 0.080 < rad < 0.215 and 0.036 < depth_from_face < 0.118:
            poly.material_index = 1
            rotor_count += 1
            # Planar radial UV mapping onto 1024x1024 cross-drilled rotor disc!
            for li in poly.loop_indices:
                co = me.vertices[me.loops[li].vertex_index].co
                u = 0.5 + (co.y - wc.y) / 0.42
                v = 0.5 + (co.z - wc.z) / 0.42
                uv_layer.data[li].uv = (u, v)
        else:
            poly.material_index = 0
    me.update()
    print(f"ROTOR SPLIT + DRILLED UV {obj.name}: {rotor_count}/{len(me.polygons)} polys")


def split_boot009_trim(obj, m_chrome, m_exhaust_ti, m_gloss_black):
    """Split shared silver mesh into: heat-tinted quad exhausts, high-gloss black window trim, and chrome."""
    me = obj.data
    me.materials.clear()
    me.materials.append(m_chrome)       # 0
    me.materials.append(m_exhaust_ti)   # 1
    me.materials.append(m_gloss_black)  # 2
    uv_layer = me.uv_layers.active or me.uv_layers.new(name="UVMap")
    c_ex = c_blk = 0
    for poly in me.polygons:
        pc = poly.center
        if pc.y < -2.02 and pc.z < 0.36:
            poly.material_index = 1
            c_ex += 1
            # Map depth along pipe Y (-2.224 = tip edge -> v=0, -2.06 = inner -> v=1)
            for li in poly.loop_indices:
                co = me.vertices[me.loops[li].vertex_index].co
                t = max(0.0, min(1.0, (co.y - (-2.225)) / 0.15))
                uv_layer.data[li].uv = (0.5, 1.0 - t)
        elif pc.y > -1.35 and pc.z > 0.72:
            poly.material_index = 2
            c_blk += 1
        else:
            poly.material_index = 0
    me.update()
    print(f"TRIM SPLIT boot.009_0: exhaust_ti={c_ex}, gloss_black={c_blk}, chrome={len(me.polygons)-c_ex-c_blk}")


def remap_plate_uvs(obj, face_normal_y_sign):
    me = obj.data
    xs = [v.co.x for v in me.vertices]
    zs = [v.co.z for v in me.vertices]
    mnx, mxx = min(xs), max(xs)
    mnz, mxz = min(zs), max(zs)
    w = max(0.001, mxx - mnx)
    h = max(0.001, mxz - mnz)
    uv_layer = me.uv_layers.active or me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            u = (co.x - mnx) / w if face_normal_y_sign < 0 else (mxx - co.x) / w
            v = (co.z - mnz) / h
            uv_layer.data[li].uv = (u, v)
    me.update()


def add_box(name, loc, size, mat, rot_euler=(0, 0, 0), bevel_w=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot_euler)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel_w > 0.0:
        mod = obj.modifiers.new("Bevel", 'BEVEL')
        mod.width = bevel_w
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def add_cylinder(name, loc, radius, depth, mat, rot_euler=(0, 0, 0), verts=32):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot_euler)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def add_detail_hardware(mats):
    added = []
    deps = bpy.context.evaluated_depsgraph_get()

    # 1. Exhaust matte-soot interior bore plugs (4 pipes)
    for nm, (px, py, pz) in [
        ("exhaust_soot_LO", (-0.516, -2.125, 0.257)),
        ("exhaust_soot_LI", (-0.427, -2.150, 0.257)),
        ("exhaust_soot_RI", (0.427, -2.150, 0.257)),
        ("exhaust_soot_RO", (0.516, -2.125, 0.257)),
    ]:
        added.append(add_cylinder(nm, (px, py, pz), 0.036, 0.085, mats["soot"], rot_euler=(math.pi * 0.5, 0, 0), verts=28))

    # 2. Flush Satin-Carbon Rear Diffuser Strakes tucked cleanly into lower rear valance
    for fx in (-0.245, -0.082, 0.082, 0.245):
        added.append(add_box(f"diffuser_fin_{fx:+.2f}", (fx, -2.025, 0.238), (0.014, 0.15, 0.072), mats["carbon"], rot_euler=(math.radians(6), 0, 0), bevel_w=0.003))
    added.append(add_box("diffuser_tray", (0.0, -2.020, 0.210), (0.68, 0.15, 0.014), mats["carbon"], bevel_w=0.004))

    # 3. Contoured Front Satin-Carbon Chin Lip Splitter (multi-segment curve hugging front bumper!)
    bm_lip = bmesh.new()
    xs = [-0.82, -0.72, -0.58, -0.40, -0.20, 0.0, 0.20, 0.40, 0.58, 0.72, 0.82]
    front_ys = []
    for tx in xs:
        hit, loc, _, _, _, _ = bpy.context.scene.ray_cast(deps, Vector((tx, 2.8, 0.195)), Vector((0, -1, 0)))
        fy = loc.y if hit else 2.10
        front_ys.append(fy + 0.028)  # subtle 2.8 cm protruding motorsport splitter edge
    top_z, bot_z = 0.156, 0.136
    rings = []
    for tx, fy in zip(xs, front_ys):
        by = fy - 0.18
        v_fb = bm_lip.verts.new((tx, fy, bot_z))
        v_ft = bm_lip.verts.new((tx, fy, top_z))
        v_bt = bm_lip.verts.new((tx, by, top_z))
        v_bb = bm_lip.verts.new((tx, by, bot_z))
        rings.append((v_fb, v_ft, v_bt, v_bb))
    for i in range(len(rings) - 1):
        a = rings[i]; b = rings[i + 1]
        for k in range(4):
            kn = (k + 1) % 4
            bm_lip.faces.new([a[k], a[kn], b[kn], b[k]])
    bm_lip.faces.new([rings[0][3], rings[0][2], rings[0][1], rings[0][0]])
    bm_lip.faces.new([rings[-1][0], rings[-1][1], rings[-1][2], rings[-1][3]])
    bmesh.ops.recalc_face_normals(bm_lip, faces=bm_lip.faces)
    uv_l = bm_lip.loops.layers.uv.new("UVMap")
    for f in bm_lip.faces:
        for lp in f.loops:
            lp[uv_l].uv = (lp.vert.co.x * 2.5, lp.vert.co.y * 2.5)
    lip_mesh = bpy.data.meshes.new("front_carbon_splitter")
    bm_lip.to_mesh(lip_mesh); bm_lip.free()
    lip_obj = bpy.data.objects.new("front_carbon_splitter", lip_mesh)
    lip_obj.data.materials.append(mats["carbon"])
    for p in lip_obj.data.polygons: p.use_smooth = True
    bpy.context.scene.collection.objects.link(lip_obj)
    added.append(lip_obj)

    # 4. Side-Skirt Satin-Carbon Aero Blades tucked flush beneath rocker sills
    for sx in (-1.0, 1.0):
        added.append(add_box(f"side_skirt_carbon_{'L' if sx<0 else 'R'}",
                             (sx * 0.855, -0.025, 0.150), (0.048, 1.54, 0.016),
                             mats["carbon"], bevel_w=0.004))

    # 5. Subtle Satin-Carbon Rear Gurney Lip Spoiler across the decklid edge
    bm_sp = bmesh.new()
    sxs = [-0.56, -0.42, -0.24, 0.0, 0.24, 0.42, 0.56]
    s_rings = []
    for sx in sxs:
        t = abs(sx) / 0.56
        wy = -1.945 - (1.0 - t * t) * 0.045
        wz = 0.858 - t * t * 0.012
        # Hit actual body height along decklid trailing edge
        hit, loc, _, _, obj, _ = bpy.context.scene.ray_cast(deps, Vector((sx, wy, 1.25)), Vector((0, 0, -1)))
        if hit and loc.z > 0.72:
            wz = loc.z + 0.004
        v0 = bm_sp.verts.new((sx, wy + 0.045, wz - 0.002))
        v1 = bm_sp.verts.new((sx, wy - 0.032, wz + 0.024))
        v2 = bm_sp.verts.new((sx, wy - 0.038, wz + 0.011))
        v3 = bm_sp.verts.new((sx, wy + 0.038, wz - 0.008))
        s_rings.append((v0, v1, v2, v3))
    for i in range(len(s_rings) - 1):
        a = s_rings[i]; b = s_rings[i + 1]
        for k in range(4):
            kn = (k + 1) % 4
            bm_sp.faces.new([a[k], a[kn], b[kn], b[k]])
    bm_sp.faces.new([s_rings[0][3], s_rings[0][2], s_rings[0][1], s_rings[0][0]])
    bm_sp.faces.new([s_rings[-1][0], s_rings[-1][1], s_rings[-1][2], s_rings[-1][3]])
    bmesh.ops.recalc_face_normals(bm_sp, faces=bm_sp.faces)
    uv_s = bm_sp.loops.layers.uv.new("UVMap")
    for f in bm_sp.faces:
        for lp in f.loops:
            lp[uv_s].uv = (lp.vert.co.x * 2.5, lp.vert.co.y * 2.5)
    sp_mesh = bpy.data.meshes.new("rear_gurney_carbon")
    bm_sp.to_mesh(sp_mesh); bm_sp.free()
    sp_obj = bpy.data.objects.new("rear_gurney_carbon", sp_mesh)
    sp_obj.data.materials.append(mats["carbon"])
    for p in sp_obj.data.polygons: p.use_smooth = True
    bpy.context.scene.collection.objects.link(sp_obj)
    added.append(sp_obj)

    # 6. Tilt-matched Bolted Anodized License-Plate Frames + Twin White LED Plate Lamps
    # Compute exact plate tilt & center from Plane.005_0 (rear) and Plane.006_0 (front) so ZERO clipping!
    for label, pnm, back_dir in [("rear", "Plane.005_0", Vector((0, 1, 0))), ("front", "Plane.006_0", Vector((0, -1, 0)))]:
        pobj = bpy.data.objects.get(pnm)
        if not pobj:
            continue
        pts = [v.co for v in pobj.data.vertices]
        pc = sum(pts, Vector()) / len(pts)
        # Average face normal pointing outward
        n_avg = sum((p.normal for p in pobj.data.polygons), Vector()).normalized()
        if n_avg.dot(back_dir) > 0:
            n_avg = -n_avg
        rot_q = n_avg.to_track_quat('Y', 'Z')
        f_obj = add_box(f"plate_frame_{label}", pc - n_avg * 0.010, (0.526, 0.012, 0.130), mats["plate_frame"], rot_euler=rot_q.to_euler(), bevel_w=0.003)
        added.append(f_obj)
        if label == "rear":
            for lx in (-0.115, 0.115):
                added.append(add_box(f"plate_led_{lx:+.2f}", (lx, pc.y + 0.004, pc.z + 0.072), (0.036, 0.010, 0.008), mats["plate_led"]))

    # 7. 4-Point Porsche PDLS+ Matrix LED DRL Pills arranged cleanly OUTSIDE the central projector!
    for sx in (-1.0, 1.0):
        side = "L" if sx < 0 else "R"
        cx, cy, cz = sx * 0.703, 1.718, 0.710
        hnorm = Vector((sx * 0.278, 0.633, 0.722)).normalized()
        rot_m = hnorm.to_track_quat('Z', 'Y').to_matrix().to_4x4()
        # 4 iconic floating Porsche PDLS+ LED pills seated strictly INSIDE the smoked glass dome!
        offsets = [
            (Vector((-0.056,  0.030, -0.004)), (0.022, 0.009, 0.007)),
            (Vector(( 0.056,  0.030, -0.004)), (0.022, 0.009, 0.007)),
            (Vector((-0.052, -0.034, -0.004)), (0.020, 0.009, 0.007)),
            (Vector(( 0.052, -0.034, -0.004)), (0.020, 0.009, 0.007)),
        ]
        bm_pd = bmesh.new()
        for off, dim in offsets:
            m = Matrix.Translation(Vector((cx, cy, cz)) + (rot_m.to_3x3() @ off)) @ rot_m @ Matrix.Diagonal((*dim, 1.0))
            bmesh.ops.create_cube(bm_pd, size=1.0, matrix=m)
        pm = bpy.data.meshes.new(f"pdls_drl_{side}")
        bm_pd.to_mesh(pm); bm_pd.free()
        pobj = bpy.data.objects.new(f"pdls_drl_{side}", pm)
        pobj.data.materials.append(mats["head_led"])
        bpy.context.scene.collection.objects.link(pobj)
        added.append(pobj)

    # 8. 4 Enameled Porsche-Crest Wheel Center Caps + 20 Gleaming Chrome Lug Bolts!
    wheel_specs = [
        ("RL", -1.0, -1.276, 0.834),
        ("RR",  1.0, -1.276, 0.834),
        ("FL", -1.0,  1.227, 0.824),
        ("FR",  1.0,  1.227, 0.824),
    ]
    for label, sx, wy, wx_abs in wheel_specs:
        # Center cap circular disc with exact planar UVs mapped to wheel_center_cap.png!
        bm_cap = bmesh.new()
        segs = 32
        r_cap = 0.036
        cx_out = sx * (wx_abs + 0.004)
        vs = []
        for k in range(segs):
            a = 2.0 * math.pi * k / segs
            vs.append(bm_cap.verts.new((cx_out, wy + math.cos(a) * r_cap, 0.337 + math.sin(a) * r_cap)))
        if sx < 0:
            vs.reverse()
        f = bm_cap.faces.new(vs)
        uv_c = bm_cap.loops.layers.uv.new("UVMap")
        for lp in f.loops:
            dy = (lp.vert.co.y - wy) / (2.0 * r_cap)
            dz = (lp.vert.co.z - 0.337) / (2.0 * r_cap)
            u = 0.5 + (-dy if sx > 0 else dy)
            v = 0.5 + dz
            lp[uv_c].uv = (u, v)
        cm = bpy.data.meshes.new(f"wheel_cap_{label}")
        bm_cap.to_mesh(cm); bm_cap.free()
        cobj = bpy.data.objects.new(f"wheel_cap_{label}", cm)
        cobj.data.materials.append(mats["wheel_cap"])
        bpy.context.scene.collection.objects.link(cobj)
        added.append(cobj)

        # 5 Chrome Lug Bolts arranged around hub bolt circle (r = 0.056m)
        bm_lugs = bmesh.new()
        for k in range(5):
            a = 2.0 * math.pi * k / 5.0
            ly = wy + math.cos(a) * 0.056
            lz = 0.337 + math.sin(a) * 0.056
            lx = sx * (wx_abs - 0.007)
            m = Matrix.Translation((lx, ly, lz)) @ Matrix.Rotation(math.pi * 0.5, 4, 'Y')
            bmesh.ops.create_cone(bm_lugs, cap_ends=True, cap_tris=False, segments=6, radius1=0.0095, radius2=0.0095, depth=0.016, matrix=m)
        lm = bpy.data.meshes.new(f"wheel_lugs_{label}")
        bm_lugs.to_mesh(lm); bm_lugs.free()
        lobj = bpy.data.objects.new(f"wheel_lugs_{label}", lm)
        lobj.data.materials.append(mats["chrome"])
        bpy.context.scene.collection.objects.link(lobj)
        added.append(lobj)

    print(f"ADDED {len(added)} V2 HARDWARE DETAIL OBJECTS")
    return added


def build_hero_and_mobile():
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=SCRATCH_GLB)

    # 1. Strip duplicate 177K-poly clearcoat shells
    for o in list(bpy.data.objects):
        if o.type == 'MESH' and (o.name.startswith("boot.011") or any(s.material and s.material.name == "coat" for s in o.material_slots)):
            bpy.data.objects.remove(o, do_unlink=True)

    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    bake_world_and_unparent(meshes)
    for o in list(bpy.data.objects):
        if o.type != 'MESH':
            bpy.data.objects.remove(o, do_unlink=True)

    body_obj = bpy.data.objects["boot.008_0"]
    b_xs = [v.co.x for v in body_obj.data.vertices]
    car_center_x = 0.5 * (min(b_xs) + max(b_xs))

    # 2. Straighten front wheels
    front_objs = [bpy.data.objects[n] for n in ("Cylinder.001_0", "Cylinder.001_1", "Cylinder.001_2", "Cylinder.001_3") if n in bpy.data.objects]
    straighten_front_wheels(front_objs, bpy.data.objects["Cylinder.001_2"], bpy.data.objects["Cylinder.000_2"], car_center_x)

    # 3. Rotate +180 deg Z (+Y forward -> -Z Godot), ground Z=0, scale to exact 4.491 m
    rot_z = Matrix.Rotation(math.pi, 4, 'Z')
    for o in meshes:
        o.data.transform(rot_z)
        o.data.update()

    mn = Vector((min(v.co.x for o in meshes for v in o.data.vertices),
                 min(v.co.y for o in meshes for v in o.data.vertices),
                 min(v.co.z for o in meshes for v in o.data.vertices)))
    mx = Vector((max(v.co.x for o in meshes for v in o.data.vertices),
                 max(v.co.y for o in meshes for v in o.data.vertices),
                 max(v.co.z for o in meshes for v in o.data.vertices)))
    sc = 4.491 / (mx.y - mn.y)
    shift = Vector((-(mn.x + mx.x) * 0.5, -(mn.y + mx.y) * 0.5, -mn.z))
    xform = Matrix.Scale(sc, 4) @ Matrix.Translation(shift)
    for o in meshes:
        o.data.transform(xform)
        o.data.update()

    # 4. Materials
    mats = {
        "paint": make_mat("Porsche_Paint_Yellow", base=(1.0, 0.66, 0.004, 1.0), metallic=0.32, rough=0.075, coat=1.0, coat_rough=0.009),
        "lightbar": make_mat("Porsche_Lightbar_Ruby", base=(0.12, 0.006, 0.010, 1.0), metallic=0.25, rough=0.032, coat=1.0, coat_rough=0.012,
                             albedo_tex=os.path.join(TEX_DIR, "tex_shiny_baseColor.png"),
                             em_tex=os.path.join(TEX_DIR, "tex_shiny_emissive.png"), em_str=2.6),
        "crest": make_mat("Porsche_Crest", base=(1.0, 1.0, 1.0, 1.0), metallic=0.58, rough=0.14, coat=1.0, coat_rough=0.02,
                          albedo_tex=os.path.join(TEX_DIR, "logo_baseColor.png")),
        "plate": make_mat("Porsche_Plate", base=(0.86, 0.88, 0.87, 1.0), metallic=0.34, rough=0.30, coat=0.40, coat_rough=0.12,
                          albedo_tex=os.path.join(TEX_DIR, "license_plate_apex_911.png"),
                          normal_tex=os.path.join(TEX_DIR, "license_plate_apex_911_normal.png")),
        "plate_frame": make_mat("Porsche_Plate_Frame", base=(0.020, 0.022, 0.026, 1.0), metallic=0.42, rough=0.30),
        "plate_led": make_mat("Porsche_Plate_LED", base=(0.85, 0.90, 0.98, 1.0), emission=(0.95, 0.97, 1.0), em_str=2.2),
        "tire": make_mat("Porsche_Tire_Rubber", base=(0.022, 0.024, 0.028, 1.0), metallic=0.04, rough=0.29,
                         normal_tex=os.path.join(TEX_DIR, "rubber_normal.png"),
                         mr_tex=os.path.join(TEX_DIR, "rubber_metallicRoughness.png")),
        "rim": make_mat("Porsche_Rim_Forged", base=(0.24, 0.25, 0.275, 1.0), metallic=0.95, rough=0.18, coat=0.65, coat_rough=0.07),
        "rotor": make_mat("Porsche_Brake_Rotor", base=(0.56, 0.58, 0.61, 1.0), metallic=0.92, rough=0.22,
                          albedo_tex=os.path.join(TEX_DIR, "rotor_drilled_albedo.png"),
                          normal_tex=os.path.join(TEX_DIR, "rotor_drilled_normal.png"),
                          rough_tex=os.path.join(TEX_DIR, "rotor_drilled_rough.png")),
        "caliper": make_mat("Porsche_Caliper_Yellow", base=(1.0, 0.64, 0.002, 1.0), metallic=0.10, rough=0.12, coat=1.0, coat_rough=0.02),
        "chrome": make_mat("Porsche_Chrome", base=(0.92, 0.94, 0.96, 1.0), metallic=1.0, rough=0.05),
        "exhaust_ti": make_mat("Porsche_Exhaust_Ti", base=(0.82, 0.80, 0.78, 1.0), metallic=0.98, rough=0.14,
                               albedo_tex=os.path.join(TEX_DIR, "titanium_exhaust_tint.png")),
        "soot": make_mat("Porsche_Exhaust_Soot", base=(0.008, 0.008, 0.009, 1.0), metallic=0.05, rough=0.95),
        "gloss_black": make_mat("Porsche_Gloss_Black", base=(0.015, 0.017, 0.020, 1.0), metallic=0.62, rough=0.08, coat=1.0, coat_rough=0.015),
        "dark_bowl": make_mat("Porsche_Dark_Chrome_Bowl", base=(0.048, 0.052, 0.058, 1.0), metallic=0.96, rough=0.14),
        "carbon": make_mat("Porsche_Carbon", base=(0.18, 0.19, 0.20, 1.0), metallic=0.28, rough=0.16, coat=1.0, coat_rough=0.04,
                           albedo_tex=os.path.join(TEX_SHARED, "carbon_albedo.png"),
                           normal_tex=os.path.join(TEX_SHARED, "carbon_normal.png")),
        "wheel_cap": make_mat("Porsche_Wheel_Cap", base=(1.0, 1.0, 1.0, 1.0), metallic=0.52, rough=0.16, coat=1.0, coat_rough=0.03,
                              albedo_tex=os.path.join(TEX_DIR, "wheel_center_cap.png")),
        "head_led": make_mat("Porsche_Headlight_LED", base=(0.96, 0.98, 1.0, 1.0), rough=0.04, emission=(0.94, 0.97, 1.0), em_str=5.5),
        "glass_clear": make_mat("Porsche_Glass_Clear", base=(0.86, 0.90, 0.94, 0.18), metallic=0.22, rough=0.012, coat=1.0, coat_rough=0.008, alpha=0.18),
        "window": make_mat("Porsche_Window_Glass", base=(0.024, 0.038, 0.048, 0.62), metallic=0.48, rough=0.016, coat=1.0, coat_rough=0.008, alpha=0.62),
        "plastic": make_mat("Porsche_Plastic_Satin", base=(0.026, 0.028, 0.032, 1.0), metallic=0.14, rough=0.35),
        "black": make_mat("Porsche_Full_Black", base=(0.012, 0.014, 0.016, 1.0), metallic=0.04, rough=0.88),
    }

    mat_map = {
        "paint": mats["paint"], "tex_shiny": mats["lightbar"], "logo": mats["crest"],
        "license": mats["plate"], "rubber": mats["tire"], "silver": mats["chrome"],
        "Material.001": mats["caliper"], "lights": mats["head_led"], "glass": mats["glass_clear"],
        "window": mats["window"], "plastic": mats["plastic"], "full_black": mats["black"],
    }

    for o in meshes:
        if len(o.data.materials) == 0:
            continue
        old_name = o.data.materials[0].name
        nm = o.name
        if nm in ("Cylinder.000_0", "Cylinder.001_0"):
            o.data.materials[0] = mats["rim"]
        elif nm == "bumper_front.004_0":
            # Smoked black-optic PDLS+ headlight reflector bowl!
            o.data.materials[0] = mats["dark_bowl"]
        elif nm == "boot.009_0":
            split_boot009_trim(o, mats["chrome"], mats["exhaust_ti"], mats["gloss_black"])
        elif nm in ("Plane.002_0", "Plane.003_0"):
            o.data.materials[0] = mats["gloss_black"]
        elif nm in ("Cylinder.000_1", "Cylinder.001_1"):
            tire_ref = bpy.data.objects["Cylinder.000_2" if "000" in nm else "Cylinder.001_2"]
            split_rotor_from_wheel_inner(o, tire_ref, 0.0, mats["rotor"], mats["plastic"])
        elif old_name in mat_map:
            o.data.materials[0] = mat_map[old_name]
        for p in o.data.polygons:
            p.use_smooth = True

    if "Plane.005_0" in bpy.data.objects:
        remap_plate_uvs(bpy.data.objects["Plane.005_0"], -1.0)
    if "Plane.006_0" in bpy.data.objects:
        remap_plate_uvs(bpy.data.objects["Plane.006_0"], +1.0)

    # 5. Add ALL V2 Extreme 3D Hardware Details!
    added_hw = add_detail_hardware(mats)
    all_meshes = meshes + added_hw

    total_hero_polys = sum(len(o.data.polygons) for o in all_meshes)
    hero_glb = os.path.join(OUT_HERO, "porsche_911_hero.glb")
    bpy.ops.export_scene.gltf(filepath=hero_glb, export_format='GLB', export_apply=True)
    print(f"EXPORTED V2 HERO: {hero_glb} | {len(all_meshes)} meshes | {total_hero_polys} polys | {os.path.getsize(hero_glb)//1024} KB")

    blend_path = r"C:\Users\DELL\.gemini\antigravity\brain\c91e8ee4-5ef1-4363-8e33-5669d6934484\scratch\porsche_911_hero_v2.blend"
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)

    # 6. Export smart 4 GB Mobile LOD (keep ALL new hardware details at 100% crisp!)
    after_polys = 0
    for o in all_meshes:
        p = len(o.data.polygons)
        nm = o.name.lower()
        mat_nm = o.data.materials[0].name if o.data.materials else ""
        keep_full = (
            o in added_hw
            or mat_nm in ("Porsche_Plate", "Porsche_Crest", "Porsche_Lightbar_Ruby", "Porsche_Headlight_LED", "Porsche_Glass_Clear", "Porsche_Carbon")
            or p < 1200
        )
        if keep_full:
            after_polys += p
            continue
        if "cylinder" in nm:
            ratio = 0.28
        elif mat_nm == "Porsche_Paint_Yellow":
            ratio = 0.34
        elif mat_nm == "Porsche_Plastic_Satin":
            ratio = 0.26
        elif mat_nm == "Porsche_Window_Glass":
            ratio = 0.38
        else:
            ratio = 0.32
        mod = o.modifiers.new("MobileLOD", 'DECIMATE')
        mod.ratio = ratio
        mod.use_collapse_triangulate = True
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=mod.name)
        after_polys += len(o.data.polygons)

    mob_glb = os.path.join(OUT_MOB, "porsche_911_mobile_lod.glb")
    bpy.ops.export_scene.gltf(filepath=mob_glb, export_format='GLB', export_apply=True)
    print(f"EXPORTED V2 MOBILE LOD: {mob_glb} | {total_hero_polys} -> {after_polys} polys | {os.path.getsize(mob_glb)//1024} KB")


build_hero_and_mobile()
