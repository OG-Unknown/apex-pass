"""
Apex Pass V9 — Phase 3A: Build 4 Genuine Volumetric 3D Low-Poly Alpine Tree .glb Models in Blender 5.3!
- tree_spruce_3d.glb     (Norway Spruce: tapered 6-sided trunk + 6 radial downward-sweeping branch whorls)
- tree_larch_3d.glb      (Golden Alpine Larch: airy spaced drooping whorls with visible sky gaps)
- tree_birch_3d.glb      (Silver Birch / Autumn Beech: pale forked 3D trunk + 14 puffy volumetric leaf clusters)
- tree_stone_pine_3d.glb (Swiss Stone Pine: curved bare cinnamon lower trunk + gnarled limbs + 7 umbrella pads)

Shading polish baked right inside Blender:
1. Smooth outward spherical/ellipsoid normals on foliage vertices (lush seamless sun wrap, zero flat card facets!).
2. Baked radial crown AO in vertex color layer "Col" (COLOR.r: 0.40 inner/lower -> 1.0 sunlit crown tips).
3. Shared bark material using alpine_bark_atlas.png (U strips: spruce 0..1/3, birch 1/3..2/3, pine 2/3..1).
"""
import bpy
import bmesh
import math
import random
from mathutils import Vector, Matrix, Euler
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX_DIR = os.path.join(ROOT, "assets", "textures_v9")
OUT_DIR = os.path.join(ROOT, "assets", "models_v9_trees")
os.makedirs(OUT_DIR, exist_ok=True)


def make_bark_mat():
    mat = bpy.data.materials.new("AlpineBarkAtlas")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(os.path.join(TEX_DIR, "alpine_bark_atlas.png"))
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.88
    return mat


def make_foliage_mat(mat_name: str, tex_file: str):
    mat = bpy.data.materials.new(mat_name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(os.path.join(TEX_DIR, tex_file))
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.78
    return mat


def add_tapered_tube(bm, uv_layer, pts, radii, sides=6, u_range=(0.02, 0.31), v_scale=0.35):
    rings = []
    acc_len = 0.0
    for i, p in enumerate(pts):
        if i > 0:
            acc_len += (p - pts[i - 1]).length
        if i < len(pts) - 1:
            tangent = (pts[i + 1] - p).normalized()
        else:
            tangent = (p - pts[i - 1]).normalized()
        ref = Vector((1.0, 0.0, 0.0)) if abs(tangent.x) < 0.85 else Vector((0.0, 1.0, 0.0))
        bx = tangent.cross(ref).normalized()
        by = tangent.cross(bx).normalized()
        r = radii[i]
        ring = []
        for s in range(sides):
            ang = (s / float(sides)) * math.tau
            v_pos = p + (bx * math.cos(ang) + by * math.sin(ang)) * r
            ring.append(bm.verts.new(v_pos))
        rings.append((ring, acc_len))

    for i in range(len(rings) - 1):
        r0, l0 = rings[i]
        r1, l1 = rings[i + 1]
        v0 = l0 * v_scale
        v1 = l1 * v_scale
        for s in range(sides):
            s2 = (s + 1) % sides
            u0 = u_range[0] + (u_range[1] - u_range[0]) * (s / float(sides))
            u1 = u_range[0] + (u_range[1] - u_range[0]) * ((s + 1) / float(sides))
            f = bm.faces.new((r0[s], r0[s2], r1[s2], r1[s]))
            f.smooth = True
            loops = f.loops
            loops[0][uv_layer].uv = (u0, v0)
            loops[1][uv_layer].uv = (u1, v0)
            loops[2][uv_layer].uv = (u1, v1)
            loops[3][uv_layer].uv = (u0, v1)


def add_curved_bough_card(bm, uv_layer, origin: Vector, yaw: float, pitch: float, roll: float,
                          length: float, width: float, droop: float = 0.35, arch: float = 0.16):
    """Add a 3D curved/arched 2x2-segment foliage bough card (8 tris) anchored at origin pointing along +X."""
    rot = Euler((roll, pitch, yaw), 'XYZ').to_matrix()
    grid = []
    segs_x = 2  # along branch length
    segs_y = 2  # across branch width (gentle V-fold!)
    for ix in range(segs_x + 1):
        tx = ix / float(segs_x)
        row = []
        for iy in range(segs_y + 1):
            ty = (iy / float(segs_y)) - 0.5
            lx = tx * length
            ly = ty * width
            # Gentle downward droop along length + convex arch across width (zero flat sheet look!)
            lz = -droop * (tx * tx) * length + arch * (1.0 - abs(ty) * 2.0) * width
            pos = origin + (rot @ Vector((lx, ly, lz)))
            row.append((bm.verts.new(pos), tx, iy / float(segs_y)))
        grid.append(row)

    for ix in range(segs_x):
        for iy in range(segs_y):
            v00, u00, w00 = grid[ix][iy]
            v10, u10, w10 = grid[ix + 1][iy]
            v11, u11, w11 = grid[ix + 1][iy + 1]
            v01, u01, w01 = grid[ix][iy + 1]
            f = bm.faces.new((v00, v10, v11, v01))
            f.smooth = True
            f.loops[0][uv_layer].uv = (u00, w00)
            f.loops[1][uv_layer].uv = (u10, w10)
            f.loops[2][uv_layer].uv = (u11, w11)
            f.loops[3][uv_layer].uv = (u01, w01)


def add_curved_leaf_cluster(bm, uv_layer, center: Vector, radius_xy: float, radius_z: float, yaw: float, pitch: float, roll: float):
    """Add a volumetric curved dome/cupped quad-patch (8 tris) for puffy broadleaf birch & umbrella pine pads."""
    rot = Euler((roll, pitch, yaw), 'XYZ').to_matrix()
    grid = []
    for ix in range(3):
        tx = (ix / 2.0) - 0.5
        row = []
        for iy in range(3):
            ty = (iy / 2.0) - 0.5
            lx = tx * radius_xy * 2.0
            ly = ty * radius_xy * 2.0
            # Dome bulge in center so foliage cluster reads puffy from every angle!
            r2 = tx * tx + ty * ty
            lz = (0.48 - r2 * 1.15) * radius_z
            pos = center + (rot @ Vector((lx, ly, lz)))
            row.append((bm.verts.new(pos), ix / 2.0, iy / 2.0))
        grid.append(row)
    for ix in range(2):
        for iy in range(2):
            v00, u00, w00 = grid[ix][iy]
            v10, u10, w10 = grid[ix + 1][iy]
            v11, u11, w11 = grid[ix + 1][iy + 1]
            v01, u01, w01 = grid[ix][iy + 1]
            f = bm.faces.new((v00, v10, v11, v01))
            f.smooth = True
            f.loops[0][uv_layer].uv = (u00, w00)
            f.loops[1][uv_layer].uv = (u10, w10)
            f.loops[2][uv_layer].uv = (u11, w11)
            f.loops[3][uv_layer].uv = (u01, w01)


def bake_crown_ao_and_normals(obj, crown_center: Vector, crown_rad_xy: float, crown_rad_z: float):
    """Bake radial crown AO into vertex color 'Col' (COLOR.r) and set smooth outward spherical normals!"""
    me = obj.data
    col_layer = me.color_attributes.get("Col")
    if col_layer is None:
        col_layer = me.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')

    # Compute smooth outward spherical normal per vertex
    v_norms = []
    for v in me.vertices:
        d = v.co - crown_center
        d_s = Vector((d.x / max(0.5, crown_rad_xy), d.y / max(0.5, crown_rad_xy), d.z / max(0.5, crown_rad_z)))
        if d_s.length < 0.05:
            d_s = Vector((0.0, 0.0, 1.0))
        else:
            d_s.normalize()
        # Bias slightly upward for rich sunlit crown wrap
        n = (d_s * 0.72 + Vector((0.0, 0.0, 0.45))).normalized()
        v_norms.append(n)

    for poly in me.polygons:
        poly.use_smooth = True
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            co = me.vertices[vi].co
            dx = (co.x - crown_center.x) / max(0.5, crown_rad_xy)
            dy = (co.y - crown_center.y) / max(0.5, crown_rad_xy)
            dz = (co.z - (crown_center.z - crown_rad_z * 0.85)) / max(0.5, crown_rad_z * 1.85)
            r_horiz = math.sqrt(dx * dx + dy * dy)
            ao = max(0.36, min(1.0, 0.34 + 0.42 * min(1.0, r_horiz) + 0.34 * max(0.0, min(1.0, dz))))
            col_layer.data[li].color = (ao, ao, ao, 1.0)

    try:
        me.normals_split_custom_set_from_vertices(v_norms)
    except Exception:
        pass


def finish_and_export(name: str, trunk_obj, fol_obj):
    tris_t = len(trunk_obj.data.polygons) * 2
    tris_f = len(fol_obj.data.polygons) * 2
    out_p = os.path.join(OUT_DIR, f"{name}.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_p,
        export_format='GLB',
        use_selection=False,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials='EXPORT',
        export_yup=True,
        export_attributes=True,
    )
    print(f"BUILT_3D_TREE {name:22s} | tris~{tris_t+tris_f:3d} (trunk={tris_t}, canopy={tris_f}) | {os.path.getsize(out_p)//1024} KB")


def build_spruce():
    rng = random.Random(11)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # 1. Tapered 6-sided spruce trunk (height 16.5m)
    bm_t = bmesh.new(); uv_t = bm_t.loops.layers.uv.new("UVMap")
    pts = [Vector((0, 0, -0.4)), Vector((0.08, 0.04, 4.0)), Vector((-0.05, 0.06, 9.2)), Vector((0.02, -0.02, 13.8)), Vector((0, 0, 16.6))]
    rads = [0.46, 0.30, 0.20, 0.10, 0.025]
    add_tapered_tube(bm_t, uv_t, pts, rads, sides=6, u_range=(0.02, 0.31), v_scale=0.25)
    me_t = bpy.data.meshes.new("BarkMesh"); bm_t.to_mesh(me_t); bm_t.free()
    trunk = bpy.data.objects.new("Trunk", me_t); trunk.data.materials.append(make_bark_mat())
    bpy.context.scene.collection.objects.link(trunk)

    # 2. 8 lush overlapping downward-sweeping radial conifer bough whorls + crossed inner fans (ZERO bare stick look!)
    bm_f = bmesh.new(); uv_f = bm_f.loops.layers.uv.new("UVMap")
    tiers = [
        (2.0,  8, 6.2, 5.2, 0.26, 0.34),
        (3.8,  8, 5.8, 4.9, 0.25, 0.34),
        (5.7,  7, 5.2, 4.4, 0.24, 0.32),
        (7.6,  7, 4.5, 3.9, 0.22, 0.30),
        (9.5,  6, 3.8, 3.4, 0.19, 0.26),
        (11.3, 5, 3.1, 2.8, 0.16, 0.22),
        (13.0, 5, 2.4, 2.2, 0.13, 0.16),
        (14.6, 4, 1.7, 1.6, 0.10, 0.08),
    ]
    for z, n, length, width, droop, pitch in tiers:
        phase = rng.uniform(0, math.tau)
        for k in range(n):
            yaw = phase + (k / float(n)) * math.tau + rng.uniform(-0.18, 0.18)
            orig = Vector((0, 0, z + rng.uniform(-0.24, 0.24)))
            roll_v = rng.choice([-1.0, 1.0]) * rng.uniform(0.36, 0.72)
            add_curved_bough_card(bm_f, uv_f, orig, yaw, pitch + rng.uniform(-0.08, 0.08),
                                  roll_v, length * rng.uniform(0.92, 1.12),
                                  width * rng.uniform(0.94, 1.14), droop=droop, arch=0.22)
    # Full upright crown leader tuft + vertical inner volume fans along upper trunk (reads dense from every angle!)
    for ay in [0.0, 1.05, 2.10]:
        add_curved_bough_card(bm_f, uv_f, Vector((0, 0, 13.8)), ay, -1.18, 0.0, 3.2, 2.35, droop=0.04)
    for vz, vw in [(5.2, 4.4), (9.0, 3.5), (12.2, 2.5)]:
        for ay in [0.2, 1.77]:
            add_curved_bough_card(bm_f, uv_f, Vector((0, 0, vz)), ay, -0.95, 0.45, vw * 0.9, vw * 0.85, droop=0.08)

    me_f = bpy.data.meshes.new("SpruceCanopy"); bm_f.to_mesh(me_f); bm_f.free()
    fol = bpy.data.objects.new("Canopy", me_f); fol.data.materials.append(make_foliage_mat("Fol_Spruce", "branch_spruce.png"))
    bpy.context.scene.collection.objects.link(fol)
    bake_crown_ao_and_normals(fol, Vector((0, 0, 8.6)), 5.0, 7.6)
    finish_and_export("tree_spruce_3d", trunk, fol)


def build_larch():
    rng = random.Random(22)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm_t = bmesh.new(); uv_t = bm_t.loops.layers.uv.new("UVMap")
    pts = [Vector((0, 0, -0.4)), Vector((-0.12, 0.06, 4.2)), Vector((0.08, -0.05, 8.8)), Vector((0.0, 0.04, 13.0)), Vector((0.0, 0.0, 15.2))]
    rads = [0.40, 0.26, 0.17, 0.09, 0.025]
    add_tapered_tube(bm_t, uv_t, pts, rads, sides=6, u_range=(0.69, 0.98), v_scale=0.28)
    me_t = bpy.data.meshes.new("BarkMesh"); bm_t.to_mesh(me_t); bm_t.free()
    trunk = bpy.data.objects.new("Trunk", me_t); trunk.data.materials.append(make_bark_mat())
    bpy.context.scene.collection.objects.link(trunk)

    # Lush golden drooping bough whorls + angled vertical inner tufts (zero bare pole / thin stick silhouette!)
    bm_f = bmesh.new(); uv_f = bm_f.loops.layers.uv.new("UVMap")
    tiers = [
        (2.6,  7, 5.8, 5.0, 0.30, 0.36),
        (4.6,  7, 5.3, 4.7, 0.28, 0.34),
        (6.6,  6, 4.7, 4.2, 0.26, 0.32),
        (8.6,  6, 4.1, 3.6, 0.22, 0.28),
        (10.5, 5, 3.4, 3.0, 0.18, 0.24),
        (12.4, 5, 2.6, 2.4, 0.15, 0.18),
        (14.0, 4, 1.8, 1.7, 0.11, 0.08),
    ]
    for z, n, length, width, droop, pitch in tiers:
        phase = rng.uniform(0, math.tau)
        for k in range(n):
            yaw = phase + (k / float(n)) * math.tau + rng.uniform(-0.22, 0.22)
            orig = Vector((rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08), z + rng.uniform(-0.28, 0.28)))
            roll_v = rng.choice([-1.0, 1.0]) * rng.uniform(0.38, 0.78)
            add_curved_bough_card(bm_f, uv_f, orig, yaw, pitch + rng.uniform(-0.08, 0.08),
                                  roll_v, length * rng.uniform(0.90, 1.14),
                                  width * rng.uniform(0.94, 1.16), droop=droop, arch=0.20)
    for ay in [0.0, 1.1, 2.2]:
        add_curved_bough_card(bm_f, uv_f, Vector((0, 0, 13.4)), ay, -1.14, 0.0, 3.0, 2.25, droop=0.05)
    # Crossed vertical golden needle core panels so looking straight through the trunk still reads rich & feathery!
    for vz, vw in [(4.2, 4.5), (7.6, 3.8), (10.8, 2.9)]:
        for ay in [0.4, 1.97]:
            add_curved_bough_card(bm_f, uv_f, Vector((0, 0, vz)), ay, -0.92, 0.50, vw * 0.92, vw * 0.88, droop=0.08)

    me_f = bpy.data.meshes.new("LarchCanopy"); bm_f.to_mesh(me_f); bm_f.free()
    fol = bpy.data.objects.new("Canopy", me_f); fol.data.materials.append(make_foliage_mat("Fol_Larch", "branch_larch.png"))
    bpy.context.scene.collection.objects.link(fol)
    bake_crown_ao_and_normals(fol, Vector((0, 0, 8.4)), 4.8, 6.8)
    finish_and_export("tree_larch_3d", trunk, fol)


def build_birch():
    rng = random.Random(33)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm_t = bmesh.new(); uv_t = bm_t.loops.layers.uv.new("UVMap")
    # Slender pale silver-white trunk forking into 3 main 3D limbs!
    main_pts = [Vector((0, 0, -0.4)), Vector((0.08, 0.02, 2.4)), Vector((-0.06, 0.08, 5.2)), Vector((0.0, 0.05, 6.8))]
    add_tapered_tube(bm_t, uv_t, main_pts, [0.36, 0.25, 0.20, 0.16], sides=6, u_range=(0.35, 0.64), v_scale=0.35)
    fork_origin = main_pts[-1]
    limb_specs = [
        [fork_origin, fork_origin + Vector((-1.2, -0.5, 2.2)), fork_origin + Vector((-2.4, -0.9, 4.4))],
        [fork_origin, fork_origin + Vector((1.3, -0.4, 2.4)), fork_origin + Vector((2.6, -0.8, 4.6))],
        [fork_origin, fork_origin + Vector((0.1, 1.1, 2.8)), fork_origin + Vector((0.2, 1.9, 5.2))],
        [fork_origin, fork_origin + Vector((0.1, -0.2, 3.0)), fork_origin + Vector((-0.3, 0.1, 5.8))],
    ]
    for lpts in limb_specs:
        add_tapered_tube(bm_t, uv_t, lpts, [0.14, 0.09, 0.04], sides=5, u_range=(0.35, 0.64), v_scale=0.45)

    me_t = bpy.data.meshes.new("BarkMesh"); bm_t.to_mesh(me_t); bm_t.free()
    trunk = bpy.data.objects.new("Trunk", me_t); trunk.data.materials.append(make_bark_mat())
    bpy.context.scene.collection.objects.link(trunk)

    # 15 puffy overlapping volumetric 3D curved leaf clusters (rounded broadleaf crown, ZERO X-seam!)
    bm_f = bmesh.new(); uv_f = bm_f.loops.layers.uv.new("UVMap")
    clusters = [
        (Vector((0.0, 0.0, 12.6)), 2.5, 1.6),
        (Vector((-2.3, -0.8, 10.6)), 2.3, 1.5),
        (Vector((2.4, -0.7, 10.8)), 2.4, 1.5),
        (Vector((0.2, 1.9, 11.4)), 2.3, 1.5),
        (Vector((-0.9, -2.0, 9.8)), 2.1, 1.4),
        (Vector((1.3, 1.4, 9.6)), 2.2, 1.4),
        (Vector((-1.9, 1.2, 9.4)), 2.1, 1.4),
        (Vector((2.2, 1.0, 8.8)), 2.0, 1.3),
        (Vector((-2.8, 0.2, 8.4)), 1.9, 1.3),
        (Vector((0.0, -2.2, 8.2)), 2.0, 1.3),
        (Vector((1.2, -1.6, 11.8)), 2.1, 1.3),
        (Vector((-1.3, 1.6, 11.6)), 2.1, 1.3),
        (Vector((0.0, 0.3, 9.6)), 2.6, 1.5),
        (Vector((2.8, -0.2, 8.9)), 1.8, 1.2),
        (Vector((-1.5, -1.4, 11.8)), 2.0, 1.3),
    ]
    for cpos, rxy, rz in clusters:
        add_curved_leaf_cluster(bm_f, uv_f, cpos, rxy, rz,
                                rng.uniform(0, math.tau),
                                rng.uniform(-0.75, 0.75),
                                rng.uniform(-0.75, 0.75))

    me_f = bpy.data.meshes.new("BirchCanopy"); bm_f.to_mesh(me_f); bm_f.free()
    fol = bpy.data.objects.new("Canopy", me_f); fol.data.materials.append(make_foliage_mat("Fol_Birch", "leaf_birch_gold.png"))
    bpy.context.scene.collection.objects.link(fol)
    bake_crown_ao_and_normals(fol, Vector((0, 0, 10.2)), 4.4, 3.8)
    finish_and_export("tree_birch_3d", trunk, fol)


def build_stone_pine():
    rng = random.Random(44)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm_t = bmesh.new(); uv_t = bm_t.loops.layers.uv.new("UVMap")
    # Wind-sculpted gracefully curving bare reddish-brown lower trunk (~55% exposed!)
    trunk_pts = [
        Vector((0.0, 0.0, -0.4)),
        Vector((-0.18, 0.06, 2.8)),
        Vector((0.12, -0.10, 6.2)),
        Vector((0.42, 0.14, 9.4)),
        Vector((0.28, 0.08, 11.4)),
    ]
    add_tapered_tube(bm_t, uv_t, trunk_pts, [0.48, 0.34, 0.27, 0.22, 0.16], sides=6, u_range=(0.69, 0.98), v_scale=0.30)
    top = trunk_pts[-1]
    # Gnarled spreading upper limbs supporting flat umbrella pine crown!
    limbs = [
        [top + Vector((0, 0, -1.2)), top + Vector((-2.0, -0.8, 0.6)), top + Vector((-3.8, -1.1, 1.4))],
        [top + Vector((0, 0, -1.0)), top + Vector((2.2, 0.7, 0.8)), top + Vector((3.9, 1.0, 1.6))],
        [top + Vector((0, 0, -0.6)), top + Vector((-0.6, 2.2, 1.2)), top + Vector((-1.1, 3.2, 1.9))],
        [top, top + Vector((0.3, -1.6, 1.6)), top + Vector((0.5, -2.5, 2.3))],
    ]
    for lpts in limbs:
        add_tapered_tube(bm_t, uv_t, lpts, [0.15, 0.10, 0.05], sides=5, u_range=(0.69, 0.98), v_scale=0.40)

    me_t = bpy.data.meshes.new("BarkMesh"); bm_t.to_mesh(me_t); bm_t.free()
    trunk = bpy.data.objects.new("Trunk", me_t); trunk.data.materials.append(make_bark_mat())
    bpy.context.scene.collection.objects.link(trunk)

    # 8 layered horizontal umbrella pine needle pads (wide asymmetric Scots/Stone Pine silhouette!)
    bm_f = bmesh.new(); uv_f = bm_f.loops.layers.uv.new("UVMap")
    pads = [
        (top + Vector((0.2, 0.0, 2.8)), 3.2, 1.35, 0.10),
        (top + Vector((-3.6, -1.0, 1.6)), 2.7, 1.15, 0.18),
        (top + Vector((3.7, 0.9, 1.9)), 2.8, 1.15, -0.14),
        (top + Vector((-1.0, 3.0, 2.1)), 2.6, 1.15, 0.12),
        (top + Vector((0.5, -2.4, 2.4)), 2.5, 1.10, -0.12),
        (top + Vector((-2.0, 1.1, 2.4)), 2.6, 1.15, 0.08),
        (top + Vector((2.1, -1.0, 2.2)), 2.5, 1.10, -0.10),
        (top + Vector((-0.2, 0.2, 1.8)), 3.0, 1.05, 0.05),
    ]
    for cpos, rxy, rz, tilt in pads:
        add_curved_leaf_cluster(bm_f, uv_f, cpos, rxy * 1.10, rz * 1.15, rng.uniform(0, math.tau), tilt, rng.uniform(-0.22, 0.22))
        # Two angled side/underside cross-pads so the umbrella crown reads plush from car eye height!
        add_curved_leaf_cluster(bm_f, uv_f, cpos - Vector((0, 0, 0.32)), rxy * 0.92, rz * 1.05, rng.uniform(0, math.tau), 0.56, rng.uniform(-0.4, 0.4))
        add_curved_leaf_cluster(bm_f, uv_f, cpos + Vector((0, 0, 0.22)), rxy * 0.80, rz * 0.95, rng.uniform(0, math.tau), -0.48, rng.uniform(-0.4, 0.4))

    me_f = bpy.data.meshes.new("StonePineCanopy"); bm_f.to_mesh(me_f); bm_f.free()
    fol = bpy.data.objects.new("Canopy", me_f); fol.data.materials.append(make_foliage_mat("Fol_StonePine", "branch_stone_pine.png"))
    bpy.context.scene.collection.objects.link(fol)
    bake_crown_ao_and_normals(fol, top + Vector((0.2, 0.0, 1.8)), 5.8, 2.5)
    finish_and_export("tree_stone_pine_3d", trunk, fol)


def main():
    build_spruce()
    build_larch()
    build_birch()
    build_stone_pine()


if __name__ == "__main__":
    main()
