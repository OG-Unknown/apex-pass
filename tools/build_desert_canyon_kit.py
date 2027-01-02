"""
Pass 08B — Sunlit Desert Canyon 3D Kit Generator (Blender 5.3.1).
Uses real CC0 Poly Haven cliff_side displacement heightmap (canyon_rock_disp_1k.jpg)
with Blender's Displace modifier + sharp horizontal sedimentary strata shelves +
QEM Decimate + baked crevice vertex AO (Col) to export crisp 1-material GLBs:
  - canyon_cliff_wall_a.glb (~3,100 tris, 58m wide x 28m tall)
  - canyon_cliff_wall_b.glb (~3,100 tris, 56m wide x 34m tall)
  - canyon_mesa_hero_a.glb  (~2,100 tris, 88m base x 64m tall flat-topped mesa)
  - canyon_mesa_hero_b.glb  (~2,100 tris, 72m base x 76m tall twin desert spire/butte)
  - canyon_tunnel_mountain_wrap.glb (~2,600 tris, massive portal mountain collar)
  - desert_scrub_a.glb & desert_scrub_b.glb (~200-260 tris each, dry sagebrush clumps)
"""
import os
import math
import random
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

REPO = r"D:\apex-pass-main\apex-pass-main"
TEX_DIR = os.path.join(REPO, r"reboot\assets\textures\desert")
OUT_DIR = os.path.join(REPO, r"reboot\assets\models\canyon")
DISP_PATH = os.path.join(TEX_DIR, "canyon_rock_disp_1k.jpg")
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_rock_mat():
    m = bpy.data.materials.new("canyon_rock")
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.85, 0.65, 0.48, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.88
    bsdf.inputs["Metallic"].default_value = 0.0
    return m


def make_scrub_mat():
    m = bpy.data.materials.new("desert_scrub")
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.36, 0.37, 0.24, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.92
    bsdf.inputs["Metallic"].default_value = 0.0
    return m


def apply_box_uv(obj, scale_u=0.055, scale_v=0.075, offset_u=0.0):
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv_layer = me.uv_layers.active.data
    for poly in me.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if az >= ax and az >= ay:
                uv_layer[li].uv = (co.x * scale_u + offset_u, co.y * scale_u)
            elif ax >= ay:
                uv_layer[li].uv = (co.y * scale_u + offset_u, co.z * scale_v)
            else:
                uv_layer[li].uv = (co.x * scale_u + offset_u, co.z * scale_v)


def apply_heightmap_displace(obj, strength=3.4, midlevel=0.5, scale=0.08):
    """Real heightmap displacement driven by canyon_rock_disp_1k.jpg."""
    img = bpy.data.images.load(DISP_PATH, check_existing=True)
    img.colorspace_settings.name = 'Non-Color'
    tex = bpy.data.textures.new("CanyonDispTex", type='IMAGE')
    tex.image = img
    tex.extension = 'REPEAT'

    mod = obj.modifiers.new("RockDisp", type='DISPLACE')
    mod.texture = tex
    mod.texture_coords = 'UV'
    mod.direction = 'NORMAL'
    mod.mid_level = midlevel
    mod.strength = strength

    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=mod.name)


def decimate_object(obj, target_tris):
    me = obj.data
    cur_tris = sum(max(1, len(p.vertices) - 2) for p in me.polygons)
    if cur_tris <= target_tris:
        return
    ratio = max(0.08, min(0.95, float(target_tris) / float(cur_tris)))
    mod = obj.modifiers.new("Decim", type='DECIMATE')
    mod.decimate_type = 'COLLAPSE'
    mod.ratio = ratio
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=mod.name)


def bake_canyon_vertex_ao(obj, top_z=28.0, bot_z=-5.0, seed=1):
    """Bake crisp horizontal strata + crevice darkening + warm sunlit caps into Col."""
    me = obj.data
    if me.color_attributes:
        me.color_attributes.remove(me.color_attributes[0])
    col_attr = me.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')
    for poly in me.polygons:
        n = poly.normal
        # Slight horizontal strata band variation
        up_dot = max(0.0, n.z)
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            h_t = max(0.0, min(1.0, (co.z - bot_z) / max(1.0, top_z - bot_z)))
            strata = 0.84 + 0.16 * math.sin(co.z * 0.72 + math.sin(co.x * 0.08 + seed) * 1.4)
            # Darken overhanging undersides & deep base crevices; warm sunlit ledges
            base_ao = 0.56 + 0.44 * math.pow(h_t, 0.55)
            overhang = 0.70 + 0.30 * max(-0.2, n.z + 0.45)
            lum = max(0.32, min(1.0, base_ao * strata * overhang))
            # Warm ochre-sunlit tops vs slightly cooler dusty shadows
            r = min(1.0, lum * (1.02 + 0.06 * up_dot))
            g = min(1.0, lum * (0.94 + 0.04 * up_dot))
            b = min(1.0, lum * (0.86 - 0.04 * up_dot))
            col_attr.data[li].color = (r, g, b, 1.0)


def export_glb(obj, filename):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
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
    me = obj.data
    tris = sum(max(1, len(p.vertices) - 2) for p in me.polygons)
    print(f"EXPORTED {filename}: {tris} tris, {os.path.getsize(out_path)} bytes")


def build_cliff_wall(filename, width=58.0, height=28.0, depth=22.0, seed=1, target_tris=3100, offset_u=0.0):
    """Subdivided sandstone cliff face with broad talus base skirt sunk to z=-5.5m & stratified overhang."""
    clear_scene()
    rng = random.Random(seed)
    bm = bmesh.new()
    nx, nz = 58, 28
    verts = []

    for iz in range(nz + 1):
        fz = iz / float(nz)  # 0=bottom skirt (-5.5m), 1=top plateau ridge
        z_raw = -5.5 + fz * (height + 5.5)
        row = []
        for ix in range(nx + 1):
            fx = ix / float(nx) - 0.5  # -0.5 .. +0.5
            x = fx * width
            # Organic stepped ridge silhouette tapering softly at side ends
            edge_t = 1.0 - max(0.0, (abs(fx) - 0.34) / 0.16) ** 1.6
            edge_t = max(0.18, min(1.0, edge_t))
            ridge_n = (
                math.sin(fx * 9.5 + seed * 1.7) * 0.11 +
                math.cos(fx * 19.0 - seed * 0.9) * 0.06 +
                math.sin(fx * 31.0 + seed * 2.3) * 0.03
            )
            z = -5.5 + (z_raw + 5.5) * edge_t * (0.94 + ridge_n) if fz > 0.18 else z_raw

            # Profile depth (front face is toward -Y in Blender -> faces +Z in Godot!)
            if fz < 0.24:
                # Broad sloping talus rock skirt pushing forward cleanly
                y_prof = -8.5 * (1.0 - fz / 0.24) - 1.2
            elif fz < 0.84:
                # Steep fractured vertical canyon wall with horizontal sandstone ledges!
                st_f = (fz - 0.24) / 0.60
                strata_step = math.sin(st_f * math.pi * (5.0 + (seed % 3))) * 0.95
                y_prof = -1.2 + st_f * 4.8 + strata_step + math.sin(fx * 14.0 + seed) * 1.4
                # Variant B gets a dramatic central vertical fracture alcove/chimney
                if seed % 2 == 0:
                    y_prof += 3.8 * math.exp(-((fx - 0.08) / 0.12) ** 2) * math.sin(st_f * math.pi)
                else:
                    y_prof -= 2.8 * math.exp(-((fx + 0.12) / 0.18) ** 2) * math.sin(st_f * math.pi)
            else:
                # Weathered mesa caprock rolling backward cleanly
                cap_f = (fz - 0.84) / 0.16
                y_prof = 3.6 + cap_f * (depth * 0.72)

            # Wrap left/right ends slightly backward so cliffs read solid from 3/4 angles
            end_wrap = max(0.0, (abs(fx) - 0.36) / 0.14) ** 2 * 9.5
            y = y_prof + end_wrap + rng.uniform(-0.18, 0.18)
            row.append(bm.verts.new((x, y, z)))
        verts.append(row)

    for iz in range(nz):
        for ix in range(nx):
            a = verts[iz][ix]
            b = verts[iz][ix + 1]
            c = verts[iz + 1][ix + 1]
            d = verts[iz + 1][ix]
            bm.faces.new((a, b, c, d))

    # Add back-cap skirt so side views never see thin paper edges
    back_z = -5.5
    back_y = depth * 0.88
    back_bot = [bm.verts.new(((ix / float(nx) - 0.5) * width, back_y, back_z)) for ix in range(nx + 1)]
    for ix in range(nx):
        bm.faces.new((verts[nz][ix], verts[nz][ix + 1], back_bot[ix + 1], back_bot[ix]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # Ensure front face points outward toward -Y
    avg_ny = sum(f.normal.y for f in bm.faces if f.calc_center_median().y < depth * 0.4)
    if avg_ny > 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)

    me = bpy.data.meshes.new(filename)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(filename, me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(make_rock_mat())

    apply_box_uv(obj, scale_u=0.052, scale_v=0.072, offset_u=offset_u)
    apply_heightmap_displace(obj, strength=2.8, midlevel=0.48)
    decimate_object(obj, target_tris)
    apply_box_uv(obj, scale_u=0.052, scale_v=0.072, offset_u=offset_u)
    bpy.ops.object.shade_smooth()
    bake_canyon_vertex_ao(obj, top_z=height, bot_z=-5.5, seed=seed)
    export_glb(obj, filename)


def build_mesa(filename, radius_x=44.0, radius_y=30.0, height=64.0, spire_mode=False, seed=10, target_tris=2100):
    """Iconic Monument Valley flat-topped desert mesa or twin desert spire/butte."""
    clear_scene()
    bm = bmesh.new()
    segs = 44
    rings = 20
    grid = []

    for ir in range(rings + 1):
        f = ir / float(rings)  # 0=wide talus base (-12m), 1=caprock plateau
        z = -12.0 + f * (height + 12.0)
        if not spire_mode:
            # Classic broad flaring talus -> sheer fluted cliff -> flat stepped plateau!
            if f < 0.34:
                t = f / 0.34
                r_sc = 1.0 - 0.36 * (t ** 0.72)
            elif f < 0.88:
                t = (f - 0.34) / 0.54
                strata = 0.045 * math.sin(t * math.pi * 7.0)
                r_sc = 0.64 - 0.08 * t + strata
            else:
                t = (f - 0.88) / 0.12
                r_sc = 0.56 * (1.0 - 0.86 * (t ** 1.4))
                z = height - 1.5 + math.sin(t * math.pi * 0.5) * 2.2
        else:
            # Dramatic taller stepped spire/butte silhouette
            if f < 0.32:
                t = f / 0.32
                r_sc = 1.0 - 0.44 * (t ** 0.78)
            elif f < 0.82:
                t = (f - 0.32) / 0.50
                strata = 0.055 * math.sin(t * math.pi * 6.0)
                r_sc = 0.56 - 0.24 * t + strata
            else:
                t = (f - 0.82) / 0.18
                r_sc = 0.32 * (1.0 - 0.88 * (t ** 1.25))

        row = []
        for isg in range(segs):
            a = (isg / float(segs)) * math.tau
            flute = (
                1.0
                + 0.16 * math.sin(a * 3.0 + seed * 1.3)
                + 0.09 * math.cos(a * 7.0 - seed * 0.8)
                + 0.05 * math.sin(a * 13.0 + f * 3.0)
            )
            rx = radius_x * r_sc * flute
            ry = radius_y * r_sc * flute
            if spire_mode and f > 0.36:
                # Subtle asymmetric shoulder lobe so silhouette feels iconic from every angle!
                z_mod = z + math.sin(a * 2.0 + seed) * 3.5 * ((f - 0.36) / 0.64)
            else:
                z_mod = z + math.sin(a * 5.0 + seed) * 1.1 * (1.0 - f * 0.5)
            row.append(bm.verts.new((math.cos(a) * rx, math.sin(a) * ry, z_mod)))
        grid.append(row)

    for ir in range(rings):
        for isg in range(segs):
            jn = (isg + 1) % segs
            bm.faces.new((grid[ir][isg], grid[ir][jn], grid[ir + 1][jn], grid[ir + 1][isg]))
    # Cap top cleanly
    top_c = bm.verts.new((0.0, 0.0, height + (1.2 if spire_mode else 0.8)))
    for isg in range(segs):
        jn = (isg + 1) % segs
        bm.faces.new((grid[rings][isg], grid[rings][jn], top_c))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(filename)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(filename, me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(make_rock_mat())

    apply_box_uv(obj, scale_u=0.032, scale_v=0.045, offset_u=seed * 0.17)
    apply_heightmap_displace(obj, strength=3.6, midlevel=0.50)
    decimate_object(obj, target_tris)
    apply_box_uv(obj, scale_u=0.032, scale_v=0.045, offset_u=seed * 0.17)
    bpy.ops.object.shade_smooth()
    bake_canyon_vertex_ao(obj, top_z=height, bot_z=-12.0, seed=seed)
    export_glb(obj, filename)


def build_tunnel_mountain_wrap():
    """Massive craggy sandstone mountainside collar wrapping BOTH sides and roof of tunnel portals!
       Opening matches tunnel_portal.glb cleanly (x in [-10.0, +10.0], z up to 7.65m) with ZERO sky gap
       and displacement clamped smoothly around the inner opening so rock NEVER pokes into the road!"""
    clear_scene()
    bm = bmesh.new()
    nu, nv = 48, 26
    width = 84.0
    max_h = 34.0
    depth = 26.0
    verts = []

    # Build thick horseshoe arch mountain face wrapping over top of portal (u along arch from left base -> crown -> right base)
    for iv in range(nv + 1):
        fv = iv / float(nv)  # 0=front lip meeting portal face (-Y), 1=back mountainside rolling away (+Y)
        row = []
        for iu in range(nu + 1):
            fu = iu / float(nu)  # 0=far left outer, 0.5=top crown, 1=far right outer
            ang = math.pi * (1.0 - fu)  # pi (left) -> pi/2 (top) -> 0 (right)
            # Inner portal ring clearance just outside tunnel opening (never intrudes on road!)
            in_rx = 10.65
            in_rz = 8.15
            # Outer craggy mountain silhouette sweeping far left/right/high!
            ridge_n = (
                0.14 * math.sin(fu * math.pi * 5.0 + 0.6)
                + 0.08 * math.cos(fu * math.pi * 11.0 - 0.4)
                + 0.04 * math.sin(fu * math.pi * 19.0 + 1.2)
            )
            out_rx = (width * 0.5) * (1.0 + ridge_n * 0.55)
            out_rz = max_h * (0.86 + ridge_n * 0.95)
            # Blend from portal lip ring (fv=0) outward/upward to mountain crest & back slope (fv=1)
            if fv < 0.28:
                t = fv / 0.28
                rx = in_rx + (in_rx * 1.18 - in_rx) * t
                rz = in_rz + (in_rz * 1.14 - in_rz) * t
                y = -1.8 + t * 2.6
            elif fv < 0.72:
                t = (fv - 0.28) / 0.44
                rx = in_rx * 1.18 + (out_rx - in_rx * 1.18) * (t ** 0.85)
                rz = in_rz * 1.14 + (out_rz - in_rz * 1.14) * (t ** 0.78)
                # Craggy sandstone cliff step pushing forward over portal roof like carved rock!
                overhang = -4.2 * math.sin(t * math.pi) * (0.55 + 0.45 * math.sin(ang))
                y = 0.8 + t * (depth * 0.35) + overhang
            else:
                t = (fv - 0.72) / 0.28
                rx = out_rx * (1.0 + 0.14 * t)
                rz = out_rz * (1.0 - 0.32 * t)
                y = depth * 0.35 + t * (depth * 0.65)

            x = math.cos(ang) * rx
            z = math.sin(ang) * rz - 0.35
            # Sink outer left & right bases deeply down to z = -7.5m so ZERO floating gap!
            if abs(math.cos(ang)) > 0.72:
                sink = ((abs(math.cos(ang)) - 0.72) / 0.28) ** 1.15
                z -= sink * 7.8
            # Extra rock shoulder height above corners so portal box roof disappears completely!
            if fv > 0.20:
                shoulder = math.sin(ang * 2.0) ** 2 * 4.2 * min(1.0, (fv - 0.20) / 0.4)
                z += shoulder
            row.append(bm.verts.new((x, y, z)))
        verts.append(row)

    for iv in range(nv):
        for iu in range(nu):
            a = verts[iv][iu]
            b = verts[iv][iu + 1]
            c = verts[iv + 1][iu + 1]
            d = verts[iv + 1][iu]
            bm.faces.new((a, b, c, d))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # Orient outward toward camera (-Y)
    avg_ny = sum(f.normal.y for f in bm.faces if f.calc_center_median().y < depth * 0.4)
    if avg_ny > 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)

    me = bpy.data.meshes.new("canyon_tunnel_mountain_wrap")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("canyon_tunnel_mountain_wrap", me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(make_rock_mat())

    # Vertex group protecting the inner portal opening ring from displacement poking onto road!
    vg = obj.vertex_groups.new(name="disp_mask")
    for v in obj.data.vertices:
        d_in = math.hypot(v.co.x / 10.65, max(0.0, v.co.z) / 8.15)
        w = max(0.0, min(1.0, (d_in - 1.06) / 0.38))
        vg.add([v.index], w, 'REPLACE')

    apply_box_uv(obj, scale_u=0.048, scale_v=0.068, offset_u=0.31)
    img = bpy.data.images.load(DISP_PATH, check_existing=True)
    img.colorspace_settings.name = 'Non-Color'
    tex = bpy.data.textures.new("WrapDispTex", type='IMAGE')
    tex.image = img
    tex.extension = 'REPEAT'
    mod = obj.modifiers.new("WrapDisp", type='DISPLACE')
    mod.texture = tex
    mod.texture_coords = 'UV'
    mod.direction = 'NORMAL'
    mod.mid_level = 0.50
    mod.strength = 3.2
    mod.vertex_group = "disp_mask"
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=mod.name)

    decimate_object(obj, 1350)
    apply_box_uv(obj, scale_u=0.048, scale_v=0.068, offset_u=0.31)
    bpy.ops.object.shade_smooth()
    bake_canyon_vertex_ao(obj, top_z=max_h, bot_z=-7.5, seed=7)
    export_glb(obj, "canyon_tunnel_mountain_wrap.glb")


def build_desert_scrub(filename, seed=1, lobes=7, radius=0.95, height=0.85):
    """Lightweight low-poly dry desert sagebrush clump (180-260 tris, vertex colors, 1 material)."""
    clear_scene()
    rng = random.Random(seed)
    bm = bmesh.new()

    for li in range(lobes):
        ang = (li / float(lobes)) * math.tau + rng.uniform(-0.35, 0.35)
        dist = radius * rng.uniform(0.18, 0.52) if li > 0 else 0.0
        cx = math.cos(ang) * dist
        cy = math.sin(ang) * dist
        cz = height * rng.uniform(0.32, 0.54)
        rx = radius * rng.uniform(0.32, 0.56)
        ry = radius * rng.uniform(0.30, 0.54)
        rz = height * rng.uniform(0.30, 0.50)

        ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
        for v in ret["verts"]:
            n = v.co.normalized()
            jag = 0.78 + 0.38 * rng.random()
            # Slightly flatten underside so scrub hugs sandy ground naturally
            vz = v.co.z * rz * jag
            if vz < -cz * 0.65:
                vz = -cz * 0.65
            v.co = Vector((cx + n.x * rx * jag, cy + n.y * ry * jag, cz + vz))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(filename)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(filename, me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(make_scrub_mat())

    # Bake dusty olive-sage vertex colors (darker woody brown base -> sunlit dry sage tips!)
    col_attr = me.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            ht = max(0.0, min(1.0, co.z / max(0.2, height)))
            # Base warm dusty shadow -> dry muted desert sage olive
            r = 0.30 + 0.44 * ht
            g = 0.28 + 0.46 * ht
            b = 0.18 + 0.24 * ht
            col_attr.data[li].color = (min(1.0, r), min(1.0, g), min(1.0, b), 1.0)

    export_glb(obj, filename)


if __name__ == "__main__":
    build_cliff_wall("canyon_cliff_wall_a.glb", width=58.0, height=28.0, depth=22.0, seed=11, target_tris=1450, offset_u=0.0)
    build_cliff_wall("canyon_cliff_wall_b.glb", width=56.0, height=34.0, depth=24.0, seed=24, target_tris=1500, offset_u=0.43)
    build_mesa("canyon_mesa_hero_a.glb", radius_x=46.0, radius_y=32.0, height=64.0, spire_mode=False, seed=31, target_tris=950)
    build_mesa("canyon_mesa_hero_b.glb", radius_x=38.0, radius_y=28.0, height=76.0, spire_mode=True,  seed=47, target_tris=950)
    build_tunnel_mountain_wrap()
    build_desert_scrub("desert_scrub_a.glb", seed=101, lobes=5, radius=1.05, height=0.80)
    build_desert_scrub("desert_scrub_b.glb", seed=202, lobes=4, radius=0.88, height=0.66)
    print("PASS08B_CANYON_KIT_DONE")
