"""
Pass 08A-v2 — Asphalt 8 Chiaroscuro Modular Tunnel Kit (Blender 5.3.1 + Bob v2.0 props).
Key fixes vs Pass 08A:
  1. Dark brooding ceiling & upper rafters (Col = 0.06, 0.06, 0.07) — NEVER flat bright beige!
  2. Warm sodium-ochre side wall light cones (1.05, 0.84, 0.56) splashing downward from chamfer lights.
  3. Low realistic 0.45m weathered red/white concrete curb face (replaces 0.95m neon candy-cane wall!).
  4. All stripes/bands offset >= 0.035m inward with proper inward winding & cull_back (ZERO Z-fighting!).
  5. Weathered brushed gunmetal steel shading on Bob props (top/rim warm catch — ZERO flat black cutouts!).
  6. Twin jet fans tucked cleanly higher into the dark ceiling coffers (never dangling into center view!).
  7. Solid concrete upper fascia backing plate added to tunnel_portal.glb (seals blue sky roof gap 100%!).
"""
import os
import math
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

REPO = r"D:\apex-pass-main\apex-pass-main"
BOB_OUT = os.path.join(REPO, r"tools\bob\out")
TUN_OUT = os.path.join(REPO, r"reboot\assets\models\tunnel")
os.makedirs(TUN_OUT, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, base_color, metallic=0.0, roughness=0.7, emission=None, emit_strength=0.0):
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emit_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return m


def add_box(bm, center, size, mat_idx, uv_layer, uv_scale=(0.22, 0.22), rot_euler=None):
    mat = Matrix.Translation(Vector(center))
    if rot_euler is not None:
        mat = mat @ Euler(rot_euler, 'XYZ').to_matrix().to_4x4()
    mat = mat @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    faces = list({f for v in ret["verts"] for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv_layer].uv = (co.x * uv_scale[0], co.y * uv_scale[1])
            elif ax >= ay:
                loop[uv_layer].uv = (co.y * uv_scale[0], co.z * uv_scale[1])
            else:
                loop[uv_layer].uv = (co.x * uv_scale[0], co.z * uv_scale[1])
    return faces


def import_bob_into_bmesh(bm, uv_layer, glb_name, loc, rot_euler, scale, mat_idx):
    path = os.path.join(BOB_OUT, glb_name)
    if not os.path.exists(path):
        print("MISSING_BOB_GLB:", path)
        return
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new_objs = [o for o in bpy.context.scene.objects if o not in before]
    xf = Matrix.Translation(Vector(loc)) @ Euler(rot_euler, 'XYZ').to_matrix().to_4x4() @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    for o in new_objs:
        if o.type == 'MESH':
            me = o.data.copy()
            me.transform(xf @ o.matrix_world)
            temp_bm = bmesh.new()
            temp_bm.from_mesh(me)
            v_map = {v.index: bm.verts.new(v.co) for v in temp_bm.verts}
            for f in temp_bm.faces:
                try:
                    nf = bm.faces.new([v_map[v.index] for v in f.verts])
                    nf.material_index = mat_idx
                    n = nf.normal
                    ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
                    for lp in nf.loops:
                        co = lp.vert.co
                        if az >= ax and az >= ay:
                            lp[uv_layer].uv = (co.x * 0.4, co.y * 0.4)
                        elif ax >= ay:
                            lp[uv_layer].uv = (co.y * 0.4, co.z * 0.4)
                        else:
                            lp[uv_layer].uv = (co.x * 0.4, co.z * 0.4)
                except ValueError:
                    pass
            temp_bm.free()
            bpy.data.meshes.remove(me)
    for o in new_objs:
        bpy.data.objects.remove(o, do_unlink=True)


def bake_a8_chiaroscuro_lighting(mesh_obj):
    """True Asphalt 8 chiaroscuro vertex lighting (Col):
       - Brooding dark ceiling & upper rafters: (0.06, 0.06, 0.07) — ZERO bright beige ceiling!
       - Warm sodium-ochre side wall light cones: (1.05, 0.84, 0.56) splashing downward!
       - Deep shadow troughs (0.14) between bays + dark exhaust soot on bottom 0.5m.
       - Brushed gunmetal steel catch on Bob props so fans/housings NEVER turn into flat black cutouts!"""
    me = mesh_obj.data
    col_attr = me.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')
    for poly in me.polygons:
        mi = poly.material_index
        n = poly.normal
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            if mi in (5, 6):
                col_attr.data[li].color = (1.0, 1.0, 1.0, 1.0)
                continue
            d_lamp = min(abs(v.y), abs(abs(v.y) - 14.0))
            pool = math.exp(-(d_lamp / 3.4) ** 2)
            if mi == 3:
                # Brushed gunmetal steel Bob props: warm rim/underside light catch so flanges/rings read clearly!
                rim = 0.45 + 0.55 * max(0.0, 0.55 - n.z * 0.5)
                lum = (0.48 + 0.52 * pool) * rim
                col_attr.data[li].color = (min(1.0, lum * 1.04), min(1.0, lum * 0.96), min(1.0, lum * 0.88), 1.0)
                continue
            if mi == 4:
                # Weathered gunmetal handrails catching warm side light pools
                lum = 0.42 + 0.52 * pool
                col_attr.data[li].color = (min(1.0, lum * 1.02), min(1.0, lum * 0.94), min(1.0, lum * 0.84), 1.0)
                continue
            if mi == 1:
                # Low 0.45m dirty crimson/white curb face bathed in warm pools vs dark troughs
                lum = 0.30 + 0.72 * pool
                col_attr.data[li].color = (min(1.0, lum * 1.04), min(1.0, lum * 0.88), min(1.0, lum * 0.72), 1.0)
                continue
            if mi == 2:
                # Lower wall maintenance band catching warm sodium bounce
                end_ao = 1.0 - 0.38 * max(0.0, (abs(v.y) - 5.0) / 2.0)
                lum = (0.20 + 0.78 * pool) * end_ao
                col_attr.data[li].color = (min(1.0, lum * 1.05), min(1.0, lum * 0.86), min(1.0, lum * 0.64), 1.0)
                continue
            # Concrete vault & rafters: DARK brooding ceiling (0.06, 0.06, 0.07) vs warm sodium side walls!
            ceil_mask = max(0.0, min(1.0, (v.z - 4.35) / 1.95)) # 0=side walls, 1=upper ceiling/crown
            soot = 0.45 + 0.55 * max(0.0, min(1.0, v.z / 0.85))
            end_ao = 1.0 - 0.38 * max(0.0, (abs(v.y) - 4.9) / 2.1)
            # Side wall warm sodium cone
            wall_lum = (0.14 + 0.90 * pool) * end_ao * soot
            wall_r = min(1.0, wall_lum * (0.88 + 0.17 * pool))
            wall_g = min(1.0, wall_lum * (0.82 + 0.06 * pool))
            wall_b = min(1.0, wall_lum * (0.76 - 0.16 * pool))
            # Ceiling brooding dark shadow (tiny subtle warm rim strictly right beside light strip)
            ceil_r = 0.06 + 0.10 * pool * max(0.0, 1.0 - abs(v.x) / 5.5)
            ceil_g = 0.06 + 0.08 * pool * max(0.0, 1.0 - abs(v.x) / 5.5)
            ceil_b = 0.07 + 0.06 * pool * max(0.0, 1.0 - abs(v.x) / 5.5)
            r = wall_r * (1.0 - ceil_mask) + ceil_r * ceil_mask
            g = wall_g * (1.0 - ceil_mask) + ceil_g * ceil_mask
            b = wall_b * (1.0 - ceil_mask) + ceil_b * ceil_mask
            col_attr.data[li].color = (min(1.0, r), min(1.0, g), min(1.0, b), 1.0)


def build_tunnel_bay(with_exit_and_fans=False, out_name="tunnel_bay_14m.glb"):
    clear_scene()
    m_conc = make_mat("concrete_vault", (0.76, 0.75, 0.72), metallic=0.0, roughness=0.88)
    m_haz  = make_mat("hazard_stripe",  (0.90, 0.90, 0.90), metallic=0.0, roughness=0.76)
    m_band = make_mat("wall_band",      (0.88, 0.88, 0.88), metallic=0.0, roughness=0.82)
    m_dark = make_mat("steel_dark",     (0.28, 0.30, 0.33), metallic=0.65, roughness=0.38)
    m_rail = make_mat("steel_rail",     (0.46, 0.48, 0.52), metallic=0.72, roughness=0.40)
    m_lamp = make_mat("lamp_emit",      (1.0, 0.88, 0.66), metallic=0.0, roughness=0.18,
                      emission=(1.0, 0.84, 0.56), emit_strength=3.6)
    m_exit = make_mat("exit_emit",      (0.14, 0.88, 0.40), metallic=0.0, roughness=0.22,
                      emission=(0.14, 0.88, 0.40), emit_strength=2.2)

    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Chamfered box-vault cross-section (Blender X=right, Y=along tunnel [-7..+7], Z=up)
    prof = [
        (-9.85, -0.35),
        (-9.85,  3.65),
        (-7.70,  5.85),
        (-3.60,  6.95),
        ( 0.00,  7.22),
        ( 3.60,  6.95),
        ( 7.70,  5.85),
        ( 9.85,  3.65),
        ( 9.85, -0.35),
    ]
    ys = [-7.42, -4.5, -2.0, 0.0, 2.0, 4.5, 7.42]
    rings = [[bm.verts.new((px, y, pz)) for (px, pz) in prof] for y in ys]
    arc_d = [0.0]
    for i in range(1, len(prof)):
        arc_d.append(arc_d[-1] + math.hypot(prof[i][0] - prof[i-1][0], prof[i][1] - prof[i-1][1]))

    for r_i in range(len(ys) - 1):
        v0 = (ys[r_i] + 7.0) * 0.16
        v1 = (ys[r_i + 1] + 7.0) * 0.16
        for p_i in range(len(prof) - 1):
            a, b = rings[r_i][p_i], rings[r_i][p_i + 1]
            c, d = rings[r_i + 1][p_i + 1], rings[r_i + 1][p_i]
            f = bm.faces.new((a, d, c, b))
            f.material_index = 0
            u0, u1 = arc_d[p_i] * 0.18, arc_d[p_i + 1] * 0.18
            for lp, uvc in zip(f.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]):
                lp[uv].uv = uvc

    # Heavy transverse concrete rafters at ends + slimmer mid-bay arch rib (tightly overlapped on curves!)
    for ry, thick, depth in [(-6.68, 0.66, 1.15), (6.68, 0.66, 1.15), (0.0, 0.30, 0.46)]:
        for p_i in range(len(prof) - 1):
            if p_i == 0 or p_i == len(prof) - 2:
                sx = -9.54 if p_i == 0 else 9.54
                add_box(bm, (sx, ry, 1.95), (thick, depth, 4.00), 0, uv, (0.20, 0.20))
            else:
                p0 = Vector((prof[p_i][0], ry, prof[p_i][1]))
                p1 = Vector((prof[p_i+1][0], ry, prof[p_i+1][1]))
                mid = (p0 + p1) * 0.5
                seg = p1 - p0
                ang = math.atan2(seg.z, seg.x)
                in_n = Vector((seg.z, 0.0, -seg.x)).normalized()
                if in_n.dot(Vector((0.0, 0.0, 2.0)) - Vector((mid.x, 0.0, mid.z))) < 0.0:
                    in_n = -in_n
                c_pos = mid + in_n * (thick * 0.46)
                add_box(bm, (c_pos.x, c_pos.y, c_pos.z), (seg.length + 0.18, depth, thick), 0, uv, (0.22, 0.22), rot_euler=(0.0, -ang, 0.0))

    # Longitudinal steel conduit pipes along upper chamfered walls + Bob clamp brackets
    for side in (-1.0, 1.0):
        add_box(bm, (side * 8.38, 0.0, 4.92), (0.17, 14.0, 0.17), 3, uv, (0.3, 0.15))
        add_box(bm, (side * 8.02, 0.0, 5.26), (0.17, 14.0, 0.17), 3, uv, (0.3, 0.15))
        for by in (-4.2, 4.2):
            rot_z = 0.0 if side < 0 else math.pi
            import_bob_into_bmesh(bm, uv, "tunnel_wall_bracket_pipe.glb",
                                  (side * 8.62, by, 4.95), (0.0, side * 0.72, rot_z), (1.0, 1.0, 1.0), 3)

    # Low realistic 0.45m weathered red/white concrete walkways + dirty wall maintenance band (>=0.035m offset, ZERO Z-fight!)
    for side in (-1.0, 1.0):
        # Concrete walkway deck (top at z = 0.45m, overlapped on outer curves)
        wx = side * 9.18
        add_box(bm, (wx, 0.0, 0.20), (1.36, 14.84, 0.50), 0, uv, (0.24, 0.24))
        # Diagonal weathered crimson/off-white curb face offset 0.04m inward (x = +-8.46, z in [0.02, 0.45])
        hx = side * 8.46
        v0 = bm.verts.new((hx, -7.42, 0.02))
        v1 = bm.verts.new((hx,  7.42, 0.02))
        v2 = bm.verts.new((hx,  7.42, 0.45))
        v3 = bm.verts.new((hx, -7.42, 0.45))
        hf = bm.faces.new((v0, v3, v2, v1) if side > 0 else (v1, v2, v3, v0))
        hf.material_index = 1
        for lp, uvc in zip(hf.loops, [(0.0, 0.0), (0.0, 1.0), (3.0, 1.0), (3.0, 0.0)] if side > 0 else [(3.0, 0.0), (3.0, 1.0), (0.0, 1.0), (0.0, 0.0)]):
            lp[uv].uv = uvc

        # Grimy horizontal wall maintenance stripe offset 0.04m inward from concrete wall
        bx = side * 9.79
        bv0 = bm.verts.new((bx, -7.42, 0.55))
        bv1 = bm.verts.new((bx,  7.42, 0.55))
        bv2 = bm.verts.new((bx,  7.42, 1.55))
        bv3 = bm.verts.new((bx, -7.42, 1.55))
        bf = bm.faces.new((bv0, bv3, bv2, bv1) if side > 0 else (bv1, bv2, bv3, bv0))
        bf.material_index = 2
        for lp, uvc in zip(bf.loops, [(0.0, 0.0), (0.0, 1.0), (2.5, 1.0), (2.5, 0.0)] if side > 0 else [(2.5, 0.0), (2.5, 1.0), (0.0, 1.0), (0.0, 0.0)]):
            lp[uv].uv = uvc

        # Weathered gunmetal steel safety handrails rising from 0.45m walkway deck (z = 0.45..1.42)
        rx = side * 8.60
        add_box(bm, (rx, 0.0, 1.40), (0.075, 14.0, 0.075), 4, uv, (0.5, 0.5))
        add_box(bm, (rx, 0.0, 0.94), (0.055, 14.0, 0.055), 4, uv, (0.5, 0.5))
        for py in (-5.25, -1.75, 1.75, 5.25):
            add_box(bm, (rx, py, 0.92), (0.08, 0.08, 0.96), 4, uv, (0.5, 0.5))

    # Bob beveled LED housings + warm sodium-white diffuser strips flush along side chamfers + center ceiling
    for lx, lz, ry_rot, sc_x in [(0.0, 6.96, 0.0, 2.05), (-4.75, 6.46, 0.25, 1.05), (4.75, 6.46, -0.25, 1.05)]:
        import_bob_into_bmesh(bm, uv, "tunnel_light_housing.glb",
                              (lx, 0.0, lz), (0.0, ry_rot, 0.0), (sc_x, 1.0, 1.0), 3)
        add_box(bm, (lx, 0.0, lz - 0.09), (1.90 * sc_x, 0.42, 0.05), 5, uv, (0.5, 0.5), rot_euler=(0.0, ry_rot, 0.0))

    # Alternate super-bay: twin Bob jet ventilation fans TUCKED HIGHER into ceiling coffers + recessed exit door!
    if with_exit_and_fans:
        for fx in (-2.55, 2.55):
            import_bob_into_bmesh(bm, uv, "tunnel_jet_fan.glb",
                                  (fx, -3.5, 6.26), (0.0, 0.0, 0.0), (0.86, 0.92, 0.86), 3)
        import_bob_into_bmesh(bm, uv, "tunnel_exit_door.glb",
                              (9.66, 3.2, 0.44), (0.0, 0.0, math.pi * 0.5), (1.0, 1.0, 1.0), 3)
        ex_x = 9.45
        ev0 = bm.verts.new((ex_x, 2.84, 2.89))
        ev1 = bm.verts.new((ex_x, 3.56, 2.89))
        ev2 = bm.verts.new((ex_x, 3.56, 3.15))
        ev3 = bm.verts.new((ex_x, 2.84, 3.15))
        ef = bm.faces.new((ev0, ev3, ev2, ev1))
        ef.material_index = 6
        for lp, uvc in zip(ef.loops, [(0.0, 0.0), (0.0, 1.0), (1.0, 1.0), (1.0, 0.0)]):
            lp[uv].uv = uvc

    me = bpy.data.meshes.new("TunnelBay")
    bm.to_mesh(me)
    bm.free()

    obj = bpy.data.objects.new("TunnelBay", me)
    bpy.context.collection.objects.link(obj)
    mats = [m_conc, m_haz, m_band, m_dark, m_rail, m_lamp, m_exit] if with_exit_and_fans else [m_conc, m_haz, m_band, m_dark, m_rail, m_lamp]
    for m in mats:
        obj.data.materials.append(m)

    bake_a8_chiaroscuro_lighting(obj)

    bpy.ops.object.select_all(action='SELECT')
    out_path = os.path.join(TUN_OUT, out_name)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_texcoords=True,
        export_normals=True,
        export_vertex_color='ACTIVE',
        export_apply=True,
    )
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    print(f"EXPORTED {out_name}: {tris} tris, {os.path.getsize(out_path)} bytes, mats={len(mats)}")


def build_tunnel_portal():
    """Heavy chamfered concrete portal with SOLID upper fascia backing plate (seals blue sky roof gap 100%!)."""
    clear_scene()
    m_conc = make_mat("concrete_vault", (0.76, 0.75, 0.72), metallic=0.0, roughness=0.86)
    m_dark = make_mat("steel_dark",     (0.24, 0.26, 0.29), metallic=0.65, roughness=0.40)

    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")

    # Heavy piers & buttresses
    for side in (-1.0, 1.0):
        add_box(bm, (side * 10.95, 0.0, 4.40), (2.80, 4.20, 9.80), 0, uv, (0.20, 0.20))
        add_box(bm, (side * 13.10, 0.45, 2.55), (2.40, 2.60, 5.80), 0, uv, (0.20, 0.20), rot_euler=(0.0, side * 0.22, 0.0))
        # Triangular upper corner spandrel fills sealing chamfer shoulders completely!
        add_box(bm, (side * 8.65, 0.0, 6.75), (3.40, 4.00, 2.50), 0, uv, (0.18, 0.18))
    # SOLID deep overhead lintel & fascia backing plate extending down to z=5.85 at corners / 6.75 center (ZERO sky gap!)
    add_box(bm, (0.0, 0.0, 8.20), (24.80, 4.20, 2.95), 0, uv, (0.18, 0.18))
    add_box(bm, (0.0, 0.0, 7.12), (21.60, 3.80, 0.90), 0, uv, (0.18, 0.18))
    # Dark steel brow fascias & parapet cap
    add_box(bm, (0.0, 2.12, 6.92), (21.40, 0.44, 0.62), 1, uv, (0.25, 0.25))
    add_box(bm, (0.0, -2.12, 6.92), (21.40, 0.44, 0.62), 1, uv, (0.25, 0.25))
    add_box(bm, (0.0, 0.0, 9.75), (25.60, 4.50, 0.44), 1, uv, (0.22, 0.22))

    me = bpy.data.meshes.new("TunnelPortal")
    bm.to_mesh(me)
    bm.free()

    obj = bpy.data.objects.new("TunnelPortal", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(m_conc)
    obj.data.materials.append(m_dark)

    col_attr = me.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')
    for poly in me.polygons:
        mi = poly.material_index
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            if mi == 1:
                # Weathered dark gunmetal steel brow fascia & parapet cap
                col_attr.data[li].color = (0.24, 0.23, 0.22, 1.0)
            else:
                # Desert-weathered warm sandstone-dust concrete with soot/crevice gradient
                h_t = max(0.0, min(1.0, (v.z + 0.5) / 9.8))
                soot = 0.52 + 0.48 * (h_t ** 0.55)
                var = 0.90 + 0.10 * math.sin(v.x * 0.45 + v.z * 0.72)
                lum = soot * var
                col_attr.data[li].color = (
                    min(1.0, 0.74 * lum),
                    min(1.0, 0.58 * lum),
                    min(1.0, 0.45 * lum),
                    1.0,
                )

    bpy.ops.object.select_all(action='SELECT')
    out_path = os.path.join(TUN_OUT, "tunnel_portal.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_texcoords=True,
        export_normals=True,
        export_vertex_color='ACTIVE',
        export_apply=True,
    )
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    print(f"EXPORTED tunnel_portal.glb: {tris} tris, {os.path.getsize(out_path)} bytes")


if __name__ == "__main__":
    build_tunnel_bay(with_exit_and_fans=False, out_name="tunnel_bay_14m.glb")
    build_tunnel_bay(with_exit_and_fans=True,  out_name="tunnel_bay_14m_exit.glb")
    build_tunnel_portal()
    print("PASS08A_V2_BLENDER_DONE")
