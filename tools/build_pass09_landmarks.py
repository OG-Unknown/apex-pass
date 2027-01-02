"""
Pass 09 — Phase 1 Hero Architectural Landmarks (Bob v2.0 + Blender 5.3.1).
Exports into reboot/assets/models/landmarks/:
  - canyon_start_gantry.glb      (<= 2,200 tris, 4 materials: gantry_concrete, gantry_steel, gantry_sign, gantry_pod)
  - canyon_grandstand.glb        (<= 2,600 tris, 4 materials: gs_concrete, gs_steel, gs_seats, gs_banner)
  - canyon_bridge_pylon.glb      (<= 1,600 tris, 3 materials: br_concrete, br_steel, br_beacon)
  - canyon_bridge_deck_trim.glb  (<= 700 tris,  2 materials: br_concrete, br_steel)
"""
import os
import math
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

REPO = r"D:\apex-pass-main\apex-pass-main"
BOB_DIR = os.path.join(REPO, r"tools\bob\pass09\out")
OUT_DIR = os.path.join(REPO, r"reboot\assets\models\landmarks")
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color=(0.7, 0.7, 0.7, 1.0), metallic=0.0, roughness=0.8):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
    return m


def import_bob_mesh(filename, target_tris=0):
    path = os.path.join(BOB_DIR, filename)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new_objs = [o for o in bpy.data.objects if o not in before and o.type == 'MESH']
    if not new_objs:
        raise RuntimeError(f"No mesh imported from {path}")
    # Join if multiple and return a single mesh datablock with baked transform
    if len(new_objs) > 1:
        bpy.ops.object.select_all(action='DESELECT')
        for o in new_objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = new_objs[0]
        bpy.ops.object.join()
    obj = new_objs[0]
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if target_tris > 0:
        cur = sum(max(1, len(p.vertices) - 2) for p in obj.data.polygons)
        if cur > target_tris:
            mod = obj.modifiers.new("Dec", type='DECIMATE')
            mod.ratio = max(0.18, min(0.95, float(target_tris) / float(cur)))
            obj.select_set(True)
            bpy.ops.object.modifier_apply(modifier=mod.name)
    # Remove any non-mesh parent empties
    me = obj.data.copy()
    bpy.data.objects.remove(obj, do_unlink=True)
    for o in list(bpy.data.objects):
        if o not in before and o.type != 'MESH':
            bpy.data.objects.remove(o, do_unlink=True)
    return me


def bm_add_box(bm, center, size, rot_euler=(0.0, 0.0, 0.0)):
    sx, sy, sz = size
    mat = Matrix.Translation(Vector(center)) @ Euler(rot_euler, 'XYZ').to_matrix().to_4x4() @ Matrix.Diagonal((sx, sy, sz, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat)


def bm_add_strut(bm, p0, p1, w=0.16, h=0.16):
    v0 = Vector(p0)
    v1 = Vector(p1)
    dv = v1 - v0
    length = dv.length
    if length < 1e-4:
        return
    mid = (v0 + v1) * 0.5
    z_axis = dv.normalized()
    ref = Vector((0, 0, 1)) if abs(z_axis.z) < 0.92 else Vector((0, 1, 0))
    x_axis = ref.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()
    rot = Matrix((
        (x_axis.x, y_axis.x, z_axis.x, 0.0),
        (x_axis.y, y_axis.y, z_axis.y, 0.0),
        (x_axis.z, y_axis.z, z_axis.z, 0.0),
        (0.0,      0.0,      0.0,      1.0),
    ))
    mat = Matrix.Translation(mid) @ rot @ Matrix.Diagonal((w, h, length, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat)


def bm_add_mesh_copy(bm, mesh_data, loc=(0, 0, 0), rot_euler=(0, 0, 0), scale=(1, 1, 1)):
    temp = bmesh.new()
    temp.from_mesh(mesh_data)
    xform = Matrix.Translation(Vector(loc)) @ Euler(rot_euler, 'XYZ').to_matrix().to_4x4() @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    bmesh.ops.transform(temp, matrix=xform, verts=temp.verts)
    tmp_me = bpy.data.meshes.new("_tmp_bob")
    temp.to_mesh(tmp_me)
    temp.free()
    bm.from_mesh(tmp_me)
    bpy.data.meshes.remove(tmp_me)


def finalize_part(name, bm, mat, uv_scale=(0.32, 0.32), col_fn=None):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)

    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv_layer = me.uv_layers.active.data
    su, sv = uv_scale
    for poly in me.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if az >= ax and az >= ay:
                uv_layer[li].uv = (co.x * su, co.y * sv)
            elif ax >= ay:
                uv_layer[li].uv = (co.y * su, co.z * sv)
            else:
                uv_layer[li].uv = (co.x * su, co.z * sv)

    if me.color_attributes:
        me.color_attributes.remove(me.color_attributes[0])
    col_attr = me.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')
    for poly in me.polygons:
        n = poly.normal
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if col_fn is not None:
                c = col_fn(co, n)
            else:
                # Subtle architectural height AO + bottom darkening + warm sky bounce
                ao = max(0.54, min(1.0, 0.68 + 0.03 * co.z + 0.14 * n.z))
                c = (ao, ao * 0.99, ao * 0.97, 1.0)
            col_attr.data[li].color = c
    return obj


def join_and_export(objs, filename):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    root_obj = objs[0]
    root_obj.name = os.path.splitext(filename)[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_texcoords=True,
        export_normals=True,
        export_vertex_color='ACTIVE',
        export_apply=True,
    )
    me = root_obj.data
    tris = sum(max(1, len(p.vertices) - 2) for p in me.polygons)
    mats = [m.name for m in me.materials]
    print(f"EXPORTED {filename}: {tris} tris, {len(mats)} mats {mats}, {os.path.getsize(out_path)} bytes")


def make_quad_uv_mesh(name, quads, mat):
    """quads: list of ((v0, v1, v2, v3), (uv0, uv1, uv2, uv3))"""
    bm = bmesh.new()
    uv_lay = bm.loops.layers.uv.new("UVMap")
    col_lay = bm.loops.layers.color.new("Col")
    for (v0, v1, v2, v3), (u0, u1, u2, u3) in quads:
        verts = [bm.verts.new(v) for v in (v0, v1, v2, v3)]
        f = bm.faces.new(verts)
        for loop, uv in zip(f.loops, (u0, u1, u2, u3)):
            loop[uv_lay].uv = uv
            loop[col_lay] = (1.0, 1.0, 1.0, 1.0)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


# =====================================================================
# 1. HERO LATTICE STEEL START / FINISH GANTRY
# =====================================================================
def build_start_gantry():
    clear_scene()
    m_pier = import_bob_mesh("gantry_pier_footing.glb", target_tris=72)
    m_pod = import_bob_mesh("gantry_start_light_pod.glb", target_tris=58)
    m_flood = import_bob_mesh("gantry_floodlight_rig.glb", target_tris=96)

    mat_conc = make_mat("gantry_concrete", (0.78, 0.74, 0.68, 1.0), 0.0, 0.88)
    mat_steel = make_mat("gantry_steel", (0.24, 0.26, 0.30, 1.0), 0.76, 0.38)
    mat_sign = make_mat("gantry_sign", (0.95, 0.95, 0.95, 1.0), 0.0, 0.35)
    mat_pod = make_mat("gantry_pod", (0.14, 0.95, 0.38, 1.0), 0.0, 0.25)

    bm_conc = bmesh.new()
    bm_steel = bmesh.new()
    bm_pod = bmesh.new()

    # Twin heavy beveled concrete pier footings (at x = +-10.2m, sunk -0.35m)
    for sx in (-10.2, 10.2):
        bm_add_mesh_copy(bm_conc, m_pier, loc=(sx, 0.0, -0.35), scale=(1.0, 1.0, 1.0))

    # Twin tapered open-lattice steel support towers (z = 2.05m .. 9.35m)
    for sx in (-10.2, 10.2):
        sgn = 1.0 if sx > 0 else -1.0
        # 4 main vertical corner legs leaning slightly inward
        leg_pairs = []
        for ox in (-0.65, 0.65):
            for oy in (-0.88, 0.88):
                p_bot = (sx + ox, oy, 2.15)
                p_top = (sx + ox - sgn * 0.42, oy * 0.92, 9.25)
                bm_add_strut(bm_steel, p_bot, p_top, w=0.18, h=0.18)
                leg_pairs.append((p_bot, p_top))
        # Horizontal & X-bracing bays up each tower
        n_bays = 3
        for bi in range(n_bays):
            t0 = bi / float(n_bays)
            t1 = (bi + 1) / float(n_bays)
            pts0 = [Vector(a).lerp(Vector(b), t0) for a, b in leg_pairs]
            pts1 = [Vector(a).lerp(Vector(b), t1) for a, b in leg_pairs]
            # Ring struts at t1
            bm_add_strut(bm_steel, pts1[0], pts1[1], 0.12, 0.12)
            bm_add_strut(bm_steel, pts1[2], pts1[3], 0.12, 0.12)
            bm_add_strut(bm_steel, pts1[0], pts1[2], 0.12, 0.12)
            bm_add_strut(bm_steel, pts1[1], pts1[3], 0.12, 0.12)
            # Front/back diagonal bracing
            bm_add_strut(bm_steel, pts0[0], pts1[2], 0.10, 0.10)
            bm_add_strut(bm_steel, pts0[1], pts1[3], 0.10, 0.10)
        # Angled knee brace gusset struts tying tower to main truss bottom chord
        bm_add_strut(bm_steel, (sx - sgn * 0.72, -0.78, 5.25), (sx - sgn * 2.55, -0.78, 7.10), 0.18, 0.18)
        bm_add_strut(bm_steel, (sx - sgn * 0.72,  0.78, 5.25), (sx - sgn * 2.55,  0.78, 7.10), 0.18, 0.18)
        # Outer sponsor wing cantilevered frames
        wx_in = sx + sgn * 0.45
        wx_out = sx + sgn * 3.10
        bm_add_strut(bm_steel, (wx_in, 0.0, 8.70), (wx_out, 0.0, 8.70), 0.16, 0.16)
        bm_add_strut(bm_steel, (wx_in, 0.0, 7.15), (wx_out, 0.0, 7.15), 0.16, 0.16)
        bm_add_strut(bm_steel, (wx_out, 0.0, 7.08), (wx_out, 0.0, 8.78), 0.16, 0.16)
        bm_add_strut(bm_steel, (wx_in, 0.0, 7.15), (wx_out, 0.0, 8.70), 0.10, 0.10)

    # Open 3D box steel lattice truss span (x = -10.3..+10.3, y = +-0.96, z = 7.05..9.25)
    x_min, x_max = -10.35, 10.35
    y_h = 0.96
    z_bot, z_top = 7.05, 9.25
    for cy in (-y_h, y_h):
        for cz in (z_bot, z_top):
            bm_add_strut(bm_steel, (x_min, cy, cz), (x_max, cy, cz), 0.22, 0.22)
    n_seg = 10
    xs = [x_min + (x_max - x_min) * (i / float(n_seg)) for i in range(n_seg + 1)]
    for i in range(n_seg):
        x0, x1 = xs[i], xs[i + 1]
        # Verticals on both faces + top/bottom lateral ties
        bm_add_strut(bm_steel, (x0, -y_h, z_bot), (x0, -y_h, z_top), 0.12, 0.12)
        bm_add_strut(bm_steel, (x0,  y_h, z_bot), (x0,  y_h, z_top), 0.12, 0.12)
        bm_add_strut(bm_steel, (x0, -y_h, z_top), (x0,  y_h, z_top), 0.11, 0.11)
        bm_add_strut(bm_steel, (x0, -y_h, z_bot), (x0,  y_h, z_bot), 0.11, 0.11)
        # Warren diagonal bracing on front & back truss chords (crisp open steel lattice!)
        if i % 2 == 0:
            bm_add_strut(bm_steel, (x0, -y_h, z_bot), (x1, -y_h, z_top), 0.10, 0.10)
            bm_add_strut(bm_steel, (x0,  y_h, z_bot), (x1,  y_h, z_top), 0.10, 0.10)
            bm_add_strut(bm_steel, (x0, -y_h, z_top), (x1,  y_h, z_top), 0.08, 0.08)
        else:
            bm_add_strut(bm_steel, (x0, -y_h, z_top), (x1, -y_h, z_bot), 0.10, 0.10)
            bm_add_strut(bm_steel, (x0,  y_h, z_top), (x1,  y_h, z_bot), 0.10, 0.10)
            bm_add_strut(bm_steel, (x0,  y_h, z_top), (x1, -y_h, z_top), 0.08, 0.08)

    # Recessed fascia backing frame around APEX PASS sign board (depth frame)
    bm_add_box(bm_steel, (0.0, 0.0, 8.15), (15.4, 2.24, 2.02))
    bm_add_box(bm_steel, (0.0, -1.16, 9.18), (15.8, 0.18, 0.16))
    bm_add_box(bm_steel, (0.0, -1.16, 7.12), (15.8, 0.18, 0.16))

    # 5 hooded cylindrical Bob FIA start light pods mounted underneath!
    bm_add_strut(bm_steel, (-4.6, -0.78, 6.92), (4.6, -0.78, 6.92), 0.14, 0.14)
    for pi in range(5):
        px = -4.0 + pi * 2.0
        bm_add_mesh_copy(bm_steel, m_pod, loc=(px, -0.82, 6.26), scale=(0.95, 0.95, 0.95))
        # Twin glowing green lenses nested cleanly inside hooded cowls
        for lz in (6.03, 6.49):
            mat_l = Matrix.Translation(Vector((px, -1.03, lz))) @ Euler((math.pi * 0.5, 0, 0)).to_matrix().to_4x4()
            bmesh.ops.create_cone(bm_pod, cap_ends=True, cap_tris=False, segments=8, radius1=0.145, radius2=0.145, depth=0.06, matrix=mat_l)

    # Twin Bob stadium floodlight rigs perched on top of the main truss (sturdy steel masts + white halogen lenses!)
    for fx in (-5.6, 5.6):
        bm_add_strut(bm_steel, (fx, -0.45, 9.20), (fx, -0.45, 10.65), 0.22, 0.22)
        bm_add_strut(bm_steel, (fx - 0.95, -0.45, 10.62), (fx + 0.95, -0.45, 10.62), 0.16, 0.16)
        bm_add_mesh_copy(bm_steel, m_flood, loc=(fx, -0.45, 9.32), scale=(1.1, 1.1, 1.1))
        bm_add_box(bm_conc, (fx - 0.64, -0.64, 10.95), (0.64, 0.10, 0.34), rot_euler=(math.radians(18), 0, 0))
        bm_add_box(bm_conc, (fx + 0.64, -0.64, 10.95), (0.64, 0.10, 0.34), rot_euler=(math.radians(18), 0, 0))

    o_conc = finalize_part("GantryConc", bm_conc, mat_conc, (0.45, 0.45),
                           col_fn=lambda co, n: (1.0, 0.96, 0.88, 1.0) if co.z > 9.5 else (max(0.58, min(1.0, 0.68 + 0.05 * co.z + 0.12 * n.z)),) * 3 + (1.0,))
    o_steel = finalize_part("GantrySteel", bm_steel, mat_steel, (0.35, 0.35),
                            col_fn=lambda co, n: (max(0.45, min(0.95, 0.62 + 0.03 * co.z + 0.14 * n.z)),) * 3 + (1.0,))
    cur_s = sum(max(1, len(p.vertices) - 2) for p in o_steel.data.polygons)
    if cur_s > 1680:
        mod = o_steel.modifiers.new("Dec", type='DECIMATE')
        mod.ratio = 1650.0 / float(cur_s)
        bpy.context.view_layer.objects.active = o_steel
        o_steel.select_set(True)
        bpy.ops.object.modifier_apply(modifier=mod.name)
    o_pod = finalize_part("GantryPods", bm_pod, mat_pod, (1.0, 1.0),
                          col_fn=lambda co, n: (1.0, 1.0, 1.0, 1.0))

    # Dual-sided sign face quads (x = -7.5..7.5, z = 7.22..9.08, facing -Y and +Y)
    quads = [
        (((-7.5, -1.14, 7.22), (7.5, -1.14, 7.22), (7.5, -1.14, 9.08), (-7.5, -1.14, 9.08)),
         ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0))),
        (((7.5, 1.14, 7.22), (-7.5, 1.14, 7.22), (-7.5, 1.14, 9.08), (7.5, 1.14, 9.08)),
         ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0))),
    ]
    o_sign = make_quad_uv_mesh("GantrySign", quads, mat_sign)
    join_and_export([o_conc, o_steel, o_pod, o_sign], "canyon_start_gantry.glb")


# =====================================================================
# 2. HERO DESERT MOTORSPORT GRANDSTAND (RIBBED CANTILEVERED TRUSS ROOF!)
# =====================================================================
def build_grandstand():
    clear_scene()
    mat_conc = make_mat("gs_concrete", (0.78, 0.74, 0.67, 1.0), 0.0, 0.88)
    mat_steel = make_mat("gs_steel", (0.28, 0.30, 0.34, 1.0), 0.72, 0.36)
    mat_seats = make_mat("gs_seats", (0.85, 0.85, 0.85, 1.0), 0.0, 0.74)
    mat_banner = make_mat("gs_banner", (0.95, 0.95, 0.95, 1.0), 0.0, 0.48)

    bm_conc = bmesh.new()
    bm_steel = bmesh.new()
    bm_seats = bmesh.new()

    len_y = 74.0  # runs along track (Godot Z)
    # Front parapet wall facing +X (toward road!)
    bm_add_box(bm_conc, (-4.2, 0.0, -0.55), (9.8, len_y, 2.9))
    bm_add_box(bm_conc, (0.78, 0.0, 0.85), (0.48, len_y + 1.6, 1.55))
    # Rear concourse shear wall
    bm_add_box(bm_conc, (-8.8, 0.0, 4.3), (0.72, len_y, 8.8))

    # 7 Stepped concrete bleacher decks + stair aisles
    seat_rows = []
    for ri in range(7):
        rx = -0.35 - ri * 1.12
        rz = 1.15 + ri * 0.68
        bm_add_box(bm_conc, (rx, 0.0, rz), (1.22, len_y - 0.6, 0.66))
        seat_rows.append((rx + 0.14, rz + 0.46, ri))

    # Segmented colored seating rows leaving 4 stair aisles with handrails!
    aisle_ys = [-24.0, -8.0, 8.0, 24.0]
    seg_ranges = [(-35.2, -25.4), (-22.6, -9.4), (-6.6, 6.6), (9.4, 22.6), (25.4, 35.2)]
    for rx, rz, ri in seat_rows:
        for y0, y1 in seg_ranges:
            bm_add_box(bm_seats, (rx, (y0 + y1) * 0.5, rz), (0.46, y1 - y0, 0.28))

    # Galvanized tubular handrails up each stair aisle
    for ay in aisle_ys:
        bm_add_strut(bm_steel, (0.25, ay, 2.15), (-7.25, ay, 6.95), 0.08, 0.08)
        bm_add_strut(bm_steel, (0.25, ay, 1.65), (0.25, ay, 2.15), 0.06, 0.06)
        bm_add_strut(bm_steel, (-3.50, ay, 3.85), (-3.50, ay, 4.55), 0.06, 0.06)
        bm_add_strut(bm_steel, (-7.25, ay, 6.15), (-7.25, ay, 6.95), 0.06, 0.06)

    # Dark-tinted glass VIP race-control / press box perched at rear (upper deck!)
    # Structural frame + crisp mullions + dark glossy recess panes (uses steel slot with low vertex color!)
    bm_add_box(bm_conc, (-7.4, 0.0, 6.35), (3.4, 26.0, 0.48))  # floor slab
    bm_add_box(bm_conc, (-7.4, 0.0, 8.85), (3.8, 27.0, 0.44))  # ceiling cornice
    bm_add_box(bm_steel, (-6.2, 0.0, 7.60), (1.15, 25.0, 2.05)) # tinted dark VIP glass body
    for my in range(-12, 13, 4):
        bm_add_strut(bm_steel, (-5.58, float(my), 6.58), (-5.58, float(my), 8.64), 0.14, 0.18)

    # Sweeping cantilevered steel truss roof with 9 exposed tapered structural ribs underneath (matches 04_ref!)
    rib_ys = [-len_y * 0.46 + i * (len_y * 0.92 / 8.0) for i in range(9)]
    for ry in rib_ys:
        # Rear steel column anchoring into concourse wall
        bm_add_strut(bm_steel, (-8.5, ry, 0.8), (-8.5, ry, 10.6), 0.42, 0.42)
        # Tapered upper & lower sweeping cantilevered roof truss chords!
        bm_add_strut(bm_steel, (-9.0, ry, 10.6), (2.4, ry, 12.15), 0.30, 0.28)
        bm_add_strut(bm_steel, (-8.5, ry, 8.65), (2.2, ry, 11.75), 0.22, 0.22)
        # Diagonal knee bracing strut + inner web diagonal
        bm_add_strut(bm_steel, (-8.5, ry, 7.20), (-5.0, ry, 9.65), 0.18, 0.18)
        bm_add_strut(bm_steel, (-4.6, ry, 9.80), (-2.2, ry, 11.45), 0.14, 0.14)
        bm_add_strut(bm_steel, (-2.0, ry, 10.52), (0.2, ry, 11.88), 0.12, 0.12)

    # Continuous roof canopy deck shell angled slightly skyward toward track
    bm_add_box(bm_steel, (-3.1, 0.0, 11.42), (12.2, len_y + 2.4, 0.32), rot_euler=(0.0, math.radians(-8.2), 0.0))
    # Front roof fascia lip
    bm_add_box(bm_steel, (2.68, 0.0, 12.18), (0.34, len_y + 2.4, 0.56))

    # Color seats into alternating motorsport red / charcoal / sand tiers!
    def seat_col(co, n):
        row = int(round((co.z - 1.61) / 0.68)) % 3
        ao = 0.72 + 0.26 * max(0.0, n.z)
        if row == 0:
            return (0.72 * ao, 0.13 * ao, 0.11 * ao, 1.0)
        elif row == 1:
            return (0.20 * ao, 0.21 * ao, 0.24 * ao, 1.0)
        else:
            return (0.76 * ao, 0.62 * ao, 0.42 * ao, 1.0)

    def steel_col(co, n):
        # Darken VIP tinted glass bay (x ~ -6.2..-5.6, z ~ 6.6..8.6)
        if -6.85 < co.x < -5.60 and 6.58 < co.z < 8.62 and abs(co.y) < 12.5:
            return (0.08, 0.12, 0.18, 1.0)
        ao = max(0.46, min(0.96, 0.64 + 0.025 * co.z + 0.16 * n.z))
        return (ao, ao * 0.99, ao * 0.98, 1.0)

    o_conc = finalize_part("GSConc", bm_conc, mat_conc, (0.24, 0.24))
    o_steel = finalize_part("GSSteel", bm_steel, mat_steel, (0.28, 0.28), col_fn=steel_col)
    o_seats = finalize_part("GSSeats", bm_seats, mat_seats, (0.4, 0.4), col_fn=seat_col)

    # Crisp repeating sponsor banner ribbon along the front concrete parapet (+X face)
    quads = []
    for bi in range(4):
        y0 = -36.0 + bi * 18.0
        y1 = y0 + 18.0
        quads.append((
            ((1.05, y0, 0.20), (1.05, y1, 0.20), (1.05, y1, 1.56), (1.05, y0, 1.56)),
            ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)),
        ))
    o_banner = make_quad_uv_mesh("GSBanner", quads, mat_banner)
    join_and_export([o_conc, o_steel, o_seats, o_banner], "canyon_grandstand.glb")


# =====================================================================
# 3. HERO CABLE-STAYED CANYON SUSPENSION BRIDGE PYLON & DECK TRIM
# =====================================================================
def build_bridge_pylon():
    clear_scene()
    m_saddle = import_bob_mesh("bridge_cable_saddle.glb", target_tris=120)

    mat_conc = make_mat("br_concrete", (0.82, 0.78, 0.71, 1.0), 0.0, 0.86)
    mat_steel = make_mat("br_steel", (0.26, 0.29, 0.34, 1.0), 0.78, 0.35)
    mat_beacon = make_mat("br_beacon", (1.0, 0.14, 0.08, 1.0), 0.0, 0.25)

    bm_conc = bmesh.new()
    bm_steel = bmesh.new()
    bm_beacon = bmesh.new()

    leg_x = 11.4  # hw(8.0) + 3.4m
    # Tapered sculptural H-frame concrete bridge pylons plunging down into the carved -40m canyon gorge!
    for sgn in (-1.0, 1.0):
        px = sgn * leg_x
        # Deep canyon gorge foundation pier (z = -44m .. +2.0m, stepped chamfered buttress!)
        bm_add_box(bm_conc, (px, 0.0, -21.0), (3.4, 4.6, 46.0))
        bm_add_box(bm_conc, (px, 0.0, -3.5), (4.2, 5.4, 11.0))
        # Tapered upper twin concrete spire legs built from 3 stepped chamfered tiers (z = 2.0 .. 38.0m)
        bm_add_box(bm_conc, (px, 0.0, 8.2), (2.95, 3.85, 13.0))
        bm_add_box(bm_conc, (px, 0.0, 20.5), (2.45, 3.25, 12.6))
        bm_add_box(bm_conc, (px, 0.0, 32.0), (2.05, 2.75, 11.6))
        # Decorative vertical chamfer buttress ribs front & back
        for by in (-1.75, 1.75):
            bm_add_box(bm_conc, (px, by, 14.5), (1.15, 0.58, 28.0))
        # Architectural stepped concrete crown cap
        bm_add_box(bm_conc, (px, 0.0, 38.1), (2.55, 3.15, 0.95))
        # Glowing red aviation warning beacon mast on tower peak
        bm_add_strut(bm_steel, (px, 0.0, 38.5), (px, 0.0, 40.3), 0.14, 0.14)
        bm_add_box(bm_beacon, (px, 0.0, 40.55), (0.58, 0.58, 0.62))

        # Cast-steel Bob cable anchor saddles mounted along inner upper tower faces (matching cable fan heights!)
        for sz in (22.5, 27.5, 32.5, 36.2):
            bm_add_mesh_copy(bm_steel, m_saddle, loc=(px, 0.0, sz), scale=(0.86, 0.72, 0.55))

        # Steel maintenance access platform ring around lower portal level
        bm_add_box(bm_steel, (px, 0.0, 14.8), (3.55, 4.45, 0.28))

    # Dual structural steel X-braced cross portals tying H-frame pylons rigidly together
    for z0, z1 in ((15.0, 18.8), (28.0, 32.2)):
        bm_add_strut(bm_steel, (-leg_x + 1.0, 0.0, z0), (leg_x - 1.0, 0.0, z0), 1.05, 1.25)
        bm_add_strut(bm_steel, (-leg_x + 1.0, 0.0, z1), (leg_x - 1.0, 0.0, z1), 1.05, 1.25)
        # 4 X-braced portal bays
        for bi in range(4):
            x0 = -leg_x + 1.2 + (2.0 * (leg_x - 1.2)) * (bi / 4.0)
            x1 = -leg_x + 1.2 + (2.0 * (leg_x - 1.2)) * ((bi + 1) / 4.0)
            bm_add_strut(bm_steel, (x0, 0.0, z0), (x1, 0.0, z1), 0.34, 0.38)
            bm_add_strut(bm_steel, (x0, 0.0, z1), (x1, 0.0, z0), 0.34, 0.38)

    o_conc = finalize_part("BrPylonConc", bm_conc, mat_conc, (0.14, 0.14),
                           col_fn=lambda co, n: (max(0.42, min(1.0, 0.72 + 0.008 * co.z + 0.10 * n.z)),) * 3 + (1.0,))
    o_steel = finalize_part("BrPylonSteel", bm_steel, mat_steel, (0.28, 0.28))
    o_beacon = finalize_part("BrPylonBeacon", bm_beacon, mat_beacon, (1.0, 1.0),
                             col_fn=lambda co, n: (1.0, 1.0, 1.0, 1.0))
    join_and_export([o_conc, o_steel, o_beacon], "canyon_bridge_pylon.glb")


def build_bridge_deck_trim():
    """20m modular bridge deck parapet, under-deck fascia girder, steel safety railing & cable anchor collars!"""
    clear_scene()
    mat_conc = make_mat("br_concrete", (0.80, 0.76, 0.70, 1.0), 0.0, 0.88)
    mat_steel = make_mat("br_steel", (0.28, 0.31, 0.36, 1.0), 0.78, 0.35)

    bm_conc = bmesh.new()
    bm_steel = bmesh.new()

    len_y = 20.4  # slight overlap so curved bridge segments seal tightly
    for sgn in (-1.0, 1.0):
        px = sgn * 10.15  # outside curb (hw=8 + curb=1.05 + shoulder margin)
        # Beveled heavy concrete deck parapet + deep under-deck concrete box girder fascia!
        bm_add_box(bm_conc, (px, 0.0, 0.42), (0.76, len_y, 0.96))
        bm_add_box(bm_conc, (px + sgn * 0.18, 0.0, -1.05), (1.18, len_y, 2.25))
        bm_add_box(bm_conc, (px + sgn * 0.06, 0.0, 0.94), (0.88, len_y, 0.14))
        # Galvanized steel outer safety railings (top + mid rail + vertical posts every 5m — open sightline to deep canyon gorge!)
        bm_add_strut(bm_steel, (px + sgn * 0.22, -len_y * 0.5, 1.62), (px + sgn * 0.22, len_y * 0.5, 1.62), 0.08, 0.08)
        bm_add_strut(bm_steel, (px + sgn * 0.22, -len_y * 0.5, 1.28), (px + sgn * 0.22, len_y * 0.5, 1.28), 0.06, 0.06)
        for py in (-7.5, -2.5, 2.5, 7.5):
            bm_add_strut(bm_steel, (px + sgn * 0.22, py, 1.00), (px + sgn * 0.22, py, 1.66), 0.08, 0.08)
        # Steel stay-cable anchor collars mounted solidly into outer parapet cheek every 10m
        for ay in (-5.0, 5.0):
            bm_add_box(bm_steel, (px + sgn * 0.62, ay, 0.72), (0.68, 0.92, 0.80))
            bm_add_box(bm_steel, (px + sgn * 0.68, ay, 1.22), (0.44, 0.52, 0.42))

    # Solid concrete under-deck roadbed soffit plate spanning underside so gorge views look rock-solid!
    bm_add_box(bm_conc, (0.0, 0.0, -0.78), (20.4, len_y, 1.25))

    o_conc = finalize_part("BrDeckConc", bm_conc, mat_conc, (0.18, 0.18))
    o_steel = finalize_part("BrDeckSteel", bm_steel, mat_steel, (0.35, 0.35))
    join_and_export([o_conc, o_steel], "canyon_bridge_deck_trim.glb")


if __name__ == "__main__":
    build_start_gantry()
    build_grandstand()
    build_bridge_pylon()
    build_bridge_deck_trim()
    print("ALL PASS 09 LANDMARKS BUILT SUCCESSFULLY.")
