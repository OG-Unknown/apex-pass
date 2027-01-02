"""
Pass 09 — Phase 2 Desert Roadside Props, Twisted Joshua Trees, Richer Scrub & Highway Hardware.
Exports into reboot/assets/models/desert_props/:
  - joshua_tree_a.glb         (~460-580 tris, 2 mats: bark, rosette_leaf)
  - joshua_tree_b.glb         (~440-560 tris, 2 mats: bark, rosette_leaf)
  - desert_scrub_v2_a.glb     (~140-200 tris, 1 mat: scrub_card)
  - desert_scrub_v2_b.glb     (~140-190 tris, 1 mat: scrub_card)
  - desert_utility_pole.glb   (<= 160 tris,   1 mat: wood_pole)
  - highway_lamp_bob.glb      (<= 240 tris,   2 mats: lamp_steel, lamp_head)
  - highway_billboard_bob.glb (<= 340 tris,   2 mats: bb_steel, bb_face)
  - canyon_route_truss.glb    (<= 480 tris,   2 mats: rt_steel, rt_sign)
  - jersey_barrier_bob.glb    (<= 160 tris,   1 mat: jersey_concrete)
  - tire_stack_bob.glb        (<= 260 tris,   1 mat: tire_rubber)
"""
import os
import math
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

REPO = r"D:\apex-pass-main\apex-pass-main"
BOB_DIR = os.path.join(REPO, r"tools\bob\pass09\out")
OUT_DIR = os.path.join(REPO, r"reboot\assets\models\desert_props")
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color=(0.7, 0.7, 0.7, 1.0), metallic=0.0, roughness=0.88):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
    return m


def import_bob_mesh(filename):
    path = os.path.join(BOB_DIR, filename)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new_objs = [o for o in bpy.data.objects if o not in before and o.type == 'MESH']
    if not new_objs:
        raise RuntimeError(f"No mesh imported from {path}")
    if len(new_objs) > 1:
        bpy.ops.object.select_all(action='DESELECT')
        for o in new_objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = new_objs[0]
        bpy.ops.object.join()
    obj = new_objs[0]
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    me = obj.data.copy()
    bpy.data.objects.remove(obj, do_unlink=True)
    for o in list(bpy.data.objects):
        if o not in before and o.type != 'MESH':
            bpy.data.objects.remove(o, do_unlink=True)
    return me


def box_uv_and_ao(obj, uv_scale=(0.35, 0.35), z_min=0.0, z_max=5.0, ao_floor=0.55):
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv_lay = me.uv_layers.active.data
    su, sv = uv_scale
    for poly in me.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if az >= ax and az >= ay:
                uv_lay[li].uv = (co.x * su, co.y * sv)
            elif ax >= ay:
                uv_lay[li].uv = (co.y * su, co.z * sv)
            else:
                uv_lay[li].uv = (co.x * su, co.z * sv)
    if me.color_attributes:
        me.color_attributes.remove(me.color_attributes[0])
    ca = me.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')
    for poly in me.polygons:
        n = poly.normal
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            ht = max(0.0, min(1.0, (co.z - z_min) / max(0.1, z_max - z_min)))
            lum = max(ao_floor, min(1.0, ao_floor + (1.0 - ao_floor) * (0.65 * ht + 0.35 * max(0.0, n.z * 0.5 + 0.5))))
            ca.data[li].color = (lum, lum * 0.99, lum * 0.97, 1.0)


def decimate_if_needed(obj, target_tris):
    me = obj.data
    cur = sum(max(1, len(p.vertices) - 2) for p in me.polygons)
    if cur <= target_tris:
        return
    ratio = max(0.25, min(0.95, float(target_tris) / float(cur)))
    mod = obj.modifiers.new("Dec", type='DECIMATE')
    mod.ratio = ratio
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=mod.name)


def export_objs(objs, filename):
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


def add_branch_tube(bm, uv_lay, col_lay, points, radii, segs=6):
    rings = []
    acc_len = 0.0
    prev_p = Vector(points[0])
    for i, (pt, rad) in enumerate(zip(points, radii)):
        p = Vector(pt)
        if i > 0:
            acc_len += (p - prev_p).length
        prev_p = p
        if i < len(points) - 1:
            tan = (Vector(points[i + 1]) - p).normalized()
        else:
            tan = (p - Vector(points[i - 1])).normalized()
        ref = Vector((1, 0, 0)) if abs(tan.x) < 0.85 else Vector((0, 1, 0))
        u_ax = tan.cross(ref).normalized()
        v_ax = tan.cross(u_ax).normalized()
        ring = []
        for s in range(segs):
            a = (s / float(segs)) * math.tau
            v = bm.verts.new(p + (u_ax * math.cos(a) + v_ax * math.sin(a)) * rad)
            ring.append((v, s / float(segs), acc_len * 0.55))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            v00, u0, t0 = r0[s]
            v10, u1, _ = r0[sn]
            v11, _, t1 = r1[sn]
            v01, _, _ = r1[s]
            u1_eff = 1.0 if sn == 0 else u1
            f = bm.faces.new((v00, v10, v11, v01))
            f.smooth = True
            for loop, uv in zip(f.loops, ((u0, t0), (u1_eff, t0), (u1_eff, t1), (u0, t1))):
                loop[uv_lay].uv = uv
                h = loop.vert.co.z
                ao = max(0.50, min(1.0, 0.58 + 0.08 * h))
                loop[col_lay] = (ao, ao * 0.96, ao * 0.90, 1.0)


def add_rosette_cluster(bm, uv_lay, col_lay, tip_pos, tip_dir, radius=0.92, seed=1):
    """Multi-card spiky Joshua tree rosette head oriented outward along branch tip."""
    rng = random.Random(seed)
    c = Vector(tip_pos)
    d = Vector(tip_dir).normalized()
    ref = Vector((1, 0, 0)) if abs(d.x) < 0.85 else Vector((0, 1, 0))
    ax = d.cross(ref).normalized()
    ay = d.cross(ax).normalized()

    # 3 intersecting flared spiky cards + 1 cap card forming a convincing 3D Mojave crown from all angles!
    cards = [
        (ax, d * 0.85 + ay * 0.35, radius, radius * 1.05, 0.0),
        (ay, d * 0.85 - ax * 0.35, radius, radius * 1.05, 0.0),
        ((ax + ay).normalized(), (ax - ay).normalized() * 0.4 + d * 0.72, radius * 0.96, radius * 0.96, 0.08),
        ((ax - ay).normalized(), (ax + ay).normalized() * 0.35 + d * 0.75, radius * 0.94, radius * 0.94, -0.05),
        (ax, ay, radius * 0.88, radius * 0.88, 0.16),
    ]
    for ux, uy, sx, sy, off_d in cards:
        u = ux.normalized() * sx * rng.uniform(0.92, 1.08)
        v = uy.normalized() * sy * rng.uniform(0.92, 1.08)
        cc = c + d * off_d
        vs = [
            bm.verts.new(cc - u - v),
            bm.verts.new(cc + u - v),
            bm.verts.new(cc + u + v),
            bm.verts.new(cc - u + v),
        ]
        f = bm.faces.new(vs)
        for loop, uv in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
            loop[uv_lay].uv = uv
            ao = max(0.68, min(1.0, 0.78 + 0.04 * loop.vert.co.z))
            loop[col_lay] = (ao, ao, ao * 0.96, 1.0)


def build_joshua_tree(filename, branches, seed=1):
    clear_scene()
    mat_bark = make_mat("jt_bark", (0.58, 0.48, 0.36, 1.0), 0.0, 0.94)
    mat_leaf = make_mat("jt_rosette", (0.95, 0.96, 0.88, 1.0), 0.0, 0.86)

    bm_b = bmesh.new()
    uv_b = bm_b.loops.layers.uv.new("UVMap")
    col_b = bm_b.loops.layers.color.new("Col")

    bm_l = bmesh.new()
    uv_l = bm_l.loops.layers.uv.new("UVMap")
    col_l = bm_l.loops.layers.color.new("Col")

    for bi, (pts, rads, ros_r) in enumerate(branches):
        add_branch_tube(bm_b, uv_b, col_b, pts, rads, segs=8)
        if ros_r > 0.0:
            tip = Vector(pts[-1])
            tdir = (tip - Vector(pts[-2])).normalized()
            add_rosette_cluster(bm_l, uv_l, col_l, tip + tdir * 0.14, tdir, radius=ros_r, seed=seed * 31 + bi)

    me_b = bpy.data.meshes.new("JTBark")
    bm_b.to_mesh(me_b)
    bm_b.free()
    o_b = bpy.data.objects.new("JTBark", me_b)
    bpy.context.collection.objects.link(o_b)
    o_b.data.materials.append(mat_bark)

    me_l = bpy.data.meshes.new("JTLeaf")
    bm_l.to_mesh(me_l)
    bm_l.free()
    o_l = bpy.data.objects.new("JTLeaf", me_l)
    bpy.context.collection.objects.link(o_l)
    o_l.data.materials.append(mat_leaf)

    export_objs([o_b, o_l], filename)


def build_desert_scrub_v2(filename, width=1.45, height=1.22, n_cards=7, seed=10):
    """Fuller grounded olive-sage creosote/agave tuft built from crossed & tilted alpha-scissor cards."""
    clear_scene()
    rng = random.Random(seed)
    mat_sc = make_mat("scrub_card", (0.95, 0.94, 0.88, 1.0), 0.0, 0.92)
    bm = bmesh.new()
    uv_l = bm.loops.layers.uv.new("UVMap")
    col_l = bm.loops.layers.color.new("Col")

    for i in range(n_cards):
        ang = (i / float(n_cards)) * math.pi + rng.uniform(-0.18, 0.18)
        tilt = rng.uniform(-0.22, 0.22)
        ox = rng.uniform(-0.22, 0.22)
        oy = rng.uniform(-0.22, 0.22)
        cw = width * rng.uniform(0.76, 1.08)
        ch = height * rng.uniform(0.74, 1.12)
        rot = Euler((tilt, rng.uniform(-0.16, 0.16), ang), 'XYZ').to_matrix()
        # Slightly arched 2-segment card for nicer 3D volume from overhead chase camera
        p0 = Vector((ox, oy, -0.18))
        u = rot @ Vector((cw * 0.5, 0.0, 0.0))
        v_mid = rot @ Vector((0.0, 0.0, ch * 0.55))
        v_top = rot @ Vector((0.0, 0.12 if i % 2 == 0 else -0.12, ch))
        vs_b = [bm.verts.new(p0 - u), bm.verts.new(p0 + u)]
        vs_m = [bm.verts.new(p0 - u * 1.08 + v_mid), bm.verts.new(p0 + u * 1.08 + v_mid)]
        vs_t = [bm.verts.new(p0 - u * 0.92 + v_top), bm.verts.new(p0 + u * 0.92 + v_top)]
        for (a, b, c, d), (va, vb) in [
            ((vs_b[0], vs_b[1], vs_m[1], vs_m[0]), (0.0, 0.55)),
            ((vs_m[0], vs_m[1], vs_t[1], vs_t[0]), (0.55, 1.0)),
        ]:
            f = bm.faces.new((a, b, c, d))
            for loop, uv in zip(f.loops, ((0, va), (1, va), (1, vb), (0, vb))):
                loop[uv_l].uv = uv
                ao = 0.58 + 0.42 * uv[1]
                loop[col_l] = (ao, ao, ao * 0.95, 1.0)

    me = bpy.data.meshes.new(filename)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(filename, me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_sc)
    export_objs([obj], filename)


def build_utility_pole():
    clear_scene()
    me = import_bob_mesh("desert_utility_pole.glb")
    obj = bpy.data.objects.new("UtilityPole", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.clear()
    obj.data.materials.append(make_mat("wood_pole", (0.52, 0.42, 0.32, 1.0), 0.0, 0.92))
    decimate_if_needed(obj, 158)
    box_uv_and_ao(obj, (0.45, 0.25), -0.8, 8.8, 0.56)
    export_objs([obj], "desert_utility_pole.glb")


def build_highway_lamp():
    clear_scene()
    me = import_bob_mesh("highway_lamp_bob.glb")
    obj = bpy.data.objects.new("HighwayLamp", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.clear()
    obj.data.materials.append(make_mat("lamp_steel", (0.40, 0.42, 0.45, 1.0), 0.78, 0.38))
    decimate_if_needed(obj, 188)
    box_uv_and_ao(obj, (0.45, 0.45), -0.35, 8.0, 0.58)

    # Small crisp glowing cobra luminaire lens pad under the head
    bm_l = bmesh.new()
    bmesh.ops.create_cube(bm_l, size=1.0, matrix=Matrix.Translation(Vector((1.96, 0.0, 7.77))) @ Matrix.Diagonal((0.56, 0.26, 0.06, 1.0)))
    me_l = bpy.data.meshes.new("LampGlow")
    bm_l.to_mesh(me_l)
    bm_l.free()
    o_l = bpy.data.objects.new("LampGlow", me_l)
    bpy.context.collection.objects.link(o_l)
    o_l.data.materials.append(make_mat("lamp_head", (1.0, 0.90, 0.72, 1.0), 0.0, 0.2))
    box_uv_and_ao(o_l, (1.0, 1.0), 7.5, 8.0, 1.0)
    export_objs([obj, o_l], "highway_lamp_bob.glb")


def build_billboard():
    clear_scene()
    me = import_bob_mesh("billboard_truss_frame.glb")
    obj = bpy.data.objects.new("BBTruss", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.clear()
    obj.data.materials.append(make_mat("bb_steel", (0.26, 0.28, 0.32, 1.0), 0.76, 0.38))
    decimate_if_needed(obj, 280)
    box_uv_and_ao(obj, (0.35, 0.35), -0.5, 5.2, 0.56)

    # Dual-sided billboard sign face panel (faces -Y toward oncoming cars!)
    bm_f = bmesh.new()
    uv_l = bm_f.loops.layers.uv.new("UVMap")
    col_l = bm_f.loops.layers.color.new("Col")
    quads = [
        (((-3.82, -0.32, 2.52), (3.82, -0.32, 2.52), (3.82, -0.32, 5.18), (-3.82, -0.32, 5.18)), ((0, 0), (1, 0), (1, 1), (0, 1))),
        (((3.82, -0.05, 2.52), (-3.82, -0.05, 2.52), (-3.82, -0.05, 5.18), (3.82, -0.05, 5.18)), ((0, 0), (1, 0), (1, 1), (0, 1))),
    ]
    for verts_co, uvs in quads:
        f = bm_f.faces.new([bm_f.verts.new(v) for v in verts_co])
        for loop, uv in zip(f.loops, uvs):
            loop[uv_l].uv = uv
            loop[col_l] = (1.0, 1.0, 1.0, 1.0)
    me_f = bpy.data.meshes.new("BBFace")
    bm_f.to_mesh(me_f)
    bm_f.free()
    o_f = bpy.data.objects.new("BBFace", me_f)
    bpy.context.collection.objects.link(o_f)
    o_f.data.materials.append(make_mat("bb_face", (0.95, 0.95, 0.95, 1.0), 0.0, 0.45))
    export_objs([obj, o_f], "highway_billboard_bob.glb")


def bm_add_strut(bm, p0, p1, w=0.14, h=0.14):
    v0 = Vector(p0)
    v1 = Vector(p1)
    dv = v1 - v0
    if dv.length < 1e-4:
        return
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
    mat = Matrix.Translation((v0 + v1) * 0.5) @ rot @ Matrix.Diagonal((w, h, dv.length, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat)


def build_canyon_route_truss():
    """Overhead highway steel lattice sign truss spanning across canyon road (<= 450 tris, 2 mats)."""
    clear_scene()
    bm_s = bmesh.new()
    # Twin side tubular/box truss legs + bases (sunk -0.6m)
    for sx in (-10.4, 10.4):
        bm_add_strut(bm_s, (sx, -0.45, -0.6), (sx, -0.45, 9.0), 0.24, 0.24)
        bm_add_strut(bm_s, (sx,  0.45, -0.6), (sx,  0.45, 9.0), 0.24, 0.24)
        for z in (1.5, 4.0, 6.5):
            bm_add_strut(bm_s, (sx, -0.45, z), (sx, 0.45, z + 2.2), 0.10, 0.10)
    # Overhead truss span chords (z = 7.0..8.85)
    for cy in (-0.45, 0.45):
        bm_add_strut(bm_s, (-10.6, cy, 7.0), (10.6, cy, 7.0), 0.18, 0.18)
        bm_add_strut(bm_s, (-10.6, cy, 8.85), (10.6, cy, 8.85), 0.18, 0.18)
    # Minimal crisp Warren lattice diagonals along span
    for i in range(6):
        x0 = -10.4 + i * (20.8 / 6.0)
        x1 = x0 + (20.8 / 6.0)
        bm_add_strut(bm_s, (x0, -0.45, 7.0), (x1, -0.45, 8.85), 0.10, 0.10)
        bm_add_strut(bm_s, (x0,  0.45, 7.0), (x1,  0.45, 8.85), 0.10, 0.10)

    me_s = bpy.data.meshes.new("RTSteel")
    bm_s.to_mesh(me_s)
    bm_s.free()
    o_s = bpy.data.objects.new("RTSteel", me_s)
    bpy.context.collection.objects.link(o_s)
    o_s.data.materials.append(make_mat("rt_steel", (0.34, 0.36, 0.40, 1.0), 0.78, 0.38))
    box_uv_and_ao(o_s, (0.35, 0.35), -0.6, 9.0, 0.56)

    # Dual-sided highway interstate green route sign panel
    bm_f = bmesh.new()
    uv_l = bm_f.loops.layers.uv.new("UVMap")
    col_l = bm_f.loops.layers.color.new("Col")
    quads = [
        (((-5.8, -0.58, 6.75), (5.8, -0.58, 6.75), (5.8, -0.58, 9.25), (-5.8, -0.58, 9.25)), ((0, 0), (1, 0), (1, 1), (0, 1))),
        (((5.8, 0.58, 6.75), (-5.8, 0.58, 6.75), (-5.8, 0.58, 9.25), (5.8, 0.58, 9.25)), ((0, 0), (1, 0), (1, 1), (0, 1))),
    ]
    for verts_co, uvs in quads:
        f = bm_f.faces.new([bm_f.verts.new(v) for v in verts_co])
        for loop, uv in zip(f.loops, uvs):
            loop[uv_l].uv = uv
            loop[col_l] = (1.0, 1.0, 1.0, 1.0)
    me_f = bpy.data.meshes.new("RTSign")
    bm_f.to_mesh(me_f)
    bm_f.free()
    o_f = bpy.data.objects.new("RTSign", me_f)
    bpy.context.collection.objects.link(o_f)
    o_f.data.materials.append(make_mat("rt_sign", (0.95, 0.95, 0.95, 1.0), 0.0, 0.42))
    export_objs([o_s, o_f], "canyon_route_truss.glb")


def build_jersey_barrier():
    clear_scene()
    me = import_bob_mesh("jersey_barrier_bob.glb")
    obj = bpy.data.objects.new("JerseyBarrier", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.clear()
    obj.data.materials.append(make_mat("jersey_concrete", (0.85, 0.84, 0.82, 1.0), 0.0, 0.86))
    # Map Y along barrier length (-2.4..2.4 -> U 0..1) so red/white stripe tiles cleanly!
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv_l = me.uv_layers.active.data
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uv_l[li].uv = ((co.y + 2.4) / 4.8, (co.z + 0.05) / 0.97)
    if me.color_attributes:
        me.color_attributes.remove(me.color_attributes[0])
    ca = me.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            ao = 0.65 + 0.35 * max(0.0, min(1.0, (co.z + 0.05) / 0.97))
            ca.data[li].color = (ao, ao, ao, 1.0)
    export_objs([obj], "jersey_barrier_bob.glb")


def build_tire_stack():
    clear_scene()
    me = import_bob_mesh("tire_stack_bob.glb")
    obj = bpy.data.objects.new("TireStack", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.clear()
    obj.data.materials.append(make_mat("tire_rubber", (0.14, 0.14, 0.16, 1.0), 0.0, 0.88))
    decimate_if_needed(obj, 180)
    box_uv_and_ao(obj, (1.2, 1.2), -0.15, 0.70, 0.48)
    export_objs([obj], "tire_stack_bob.glb")


if __name__ == "__main__":
    # Hero Joshua Tree A: iconic tall Y-branching Mojave silhouette (~5.4m tall)
    jt_a = [
        ([(0.0, 0.0, -0.35), (0.08, 0.04, 1.10), (-0.12, 0.08, 2.35), (-0.04, 0.02, 3.25)], [0.30, 0.24, 0.20, 0.17], 0.0),
        ([(-0.04, 0.02, 3.15), (-0.82, 0.18, 3.72), (-1.28, 0.30, 4.48), (-1.18, 0.28, 5.15)], [0.16, 0.13, 0.11, 0.10], 0.96),
        ([(-0.92, 0.22, 3.92), (-1.58, -0.12, 4.35), (-1.85, -0.18, 4.88)], [0.12, 0.10, 0.09], 0.78),
        ([(-0.04, 0.02, 3.12), (0.76, -0.14, 3.65), (1.22, -0.22, 4.42), (1.14, -0.12, 5.38)], [0.16, 0.13, 0.11, 0.10], 0.98),
        ([(0.84, -0.16, 3.78), (1.62, 0.22, 4.22), (1.82, 0.34, 4.78)], [0.12, 0.10, 0.09], 0.76),
        ([(-0.06, 0.04, 2.55), (0.58, 0.62, 3.18), (0.72, 0.92, 3.95)], [0.13, 0.10, 0.09], 0.82),
    ]
    # Hero Joshua Tree B: leaning gnarled double-forked desert tree (~4.5m tall)
    jt_b = [
        ([(0.0, 0.0, -0.35), (0.22, -0.06, 0.95), (0.48, -0.10, 2.05), (0.36, 0.04, 2.95)], [0.28, 0.23, 0.19, 0.16], 0.0),
        ([(0.36, 0.04, 2.85), (1.02, 0.18, 3.50), (1.25, 0.22, 4.35)], [0.15, 0.12, 0.10], 0.94),
        ([(0.36, 0.04, 2.75), (-0.42, -0.26, 3.35), (-0.86, -0.45, 4.05), (-0.82, -0.42, 4.62)], [0.14, 0.12, 0.10, 0.09], 0.88),
        ([(0.44, -0.08, 1.85), (-0.38, 0.42, 2.38), (-0.65, 0.62, 3.12)], [0.13, 0.11, 0.09], 0.78),
        ([(0.95, 0.16, 3.45), (1.58, -0.28, 3.92)], [0.11, 0.09], 0.72),
    ]
    build_joshua_tree("joshua_tree_a.glb", jt_a, seed=11)
    build_joshua_tree("joshua_tree_b.glb", jt_b, seed=22)
    build_desert_scrub_v2("desert_scrub_v2_a.glb", width=1.68, height=1.38, n_cards=4, seed=31)
    build_desert_scrub_v2("desert_scrub_v2_b.glb", width=1.82, height=1.12, n_cards=4, seed=42)
    build_utility_pole()
    build_highway_lamp()
    build_billboard()
    build_canyon_route_truss()
    build_jersey_barrier()
    build_tire_stack()
    print("ALL PASS 09 DESERT PROPS BUILT SUCCESSFULLY.")
