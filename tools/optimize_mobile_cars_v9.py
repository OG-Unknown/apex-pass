"""
Apex Pass V9 — Phase 1A: Decimate Mobile Car GLBs (<= 30K tris), consolidate redundant minor materials,
and attach a smooth low-poly ShadowHull (~600-850 tris) to each car for curved directional shadows.
NEVER touches Hero GLBs (assets/models_*/*_hero.glb).
"""
import bpy
import bmesh
import mathutils
import os
import glob

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MOB_DIR = os.path.join(ROOT, "assets", "models_mobile")

TARGET_BODY_TRIS = 19500
TARGET_WHEEL_TRIS = 1850
SHADOW_HULL_TRIS = 720


def is_wheel_obj(obj):
    cur = obj
    while cur is not None:
        if cur.name in ("Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"):
            return True
        cur = cur.parent
    return False


def classify_minor_mat(mat_name: str):
    """Map redundant minor plastic/interior/screw materials into shared trim slots while preserving ALL hero slots."""
    ml = mat_name.lower()
    # ALWAYS keep hero painted, glass, lights, plates, decals, badges, tires, rims, rotors, calipers, carbon, grille
    keep_tokens = [
        "paint", "body_color", "main_decal", "second_decal", "mesheszx1mtl", "livery",
        "glass", "window", "windshield", "head", "tail", "light", "led", "ruby", "lamp", "marker", "reverse", "reflector", "turn",
        "plate", "decal", "badge", "crest", "logo", "roundel", "wings", "emblem", "cap",
        "tire", "rubber", "tread", "sidewall", "rim", "argent", "bronze", "chrome", "rotor", "caliper", "wheel",
        "carbon", "grill", "grille", "vinyl_roof", "leather_red", "ferrari_yellow", "coloured"
    ]
    for tk in keep_tokens:
        if tk in ml:
            return None
    # Collapse minor dark plastics / interior / seams / soot / screws / bolts into 1 dark trim material
    minor_tokens = [
        "plastic", "interior", "carpet", "seam", "soot", "full_black", "gloss_black",
        "bezel_black", "frame_black", "satin_black", "metal_gray", "exhaust_ti", "base",
        "wood", "dash", "leather"
    ]
    for tk in minor_tokens:
        if tk in ml:
            return "V9_Shared_DarkTrim"
    return None


def tri_count(obj):
    if obj.type != 'MESH' or obj.data is None:
        return 0
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def decimate_object(obj, ratio: float):
    if ratio >= 0.98 or tri_count(obj) < 40:
        return
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    # Remove unused shape keys if any
    if obj.data.shape_keys:
        try:
            bpy.ops.object.shape_key_remove(all=True)
        except Exception:
            pass
    mod = obj.modifiers.new(name="V9_Dec", type='DECIMATE')
    mod.decimate_type = 'COLLAPSE'
    mod.ratio = max(0.05, min(0.99, ratio))
    mod.use_collapse_triangulate = True
    try:
        bpy.ops.object.modifier_apply(modifier=mod.name)
    except Exception:
        try:
            obj.modifiers.remove(mod)
        except Exception:
            pass


def build_shadow_hull(mesh_objs, target_tris: int = SHADOW_HULL_TRIS):
    """Build a smooth closed low-poly exterior shadow silhouette hull (inset 2cm so it never pokes through)."""
    all_pts = []
    deps = bpy.context.evaluated_depsgraph_get()
    for o in mesh_objs:
        if o.type != 'MESH' or o.data is None:
            continue
        mw = o.matrix_world
        # Skip tiny badges/plates/lights? No, convex hull of body+wheels is very accurate
        me = o.data
        verts = me.vertices
        nv = len(verts)
        step = max(1, nv // 1600)
        for vi in range(0, nv, step):
            all_pts.append(mw @ verts[vi].co)
    if len(all_pts) < 16:
        return None

    # Create voxel-like smooth shrinkwrap shell from a subdivided capsule/cube? Even cleaner:
    # Build convex hull of exterior verts, subdivide slightly? Wait: a pure convex hull fills under the hood/windshield slightly
    # Better: build a smooth 2-slice silhouette (lower body hull + cabin greenhouse hull) joined into 1 smooth object!
    bm = bmesh.new()
    # Compute bounds
    xs = [p.x for p in all_pts]; ys = [p.y for p in all_pts]; zs = [p.z for p in all_pts]
    min_y, max_y = min(ys), max(ys)
    height = max(0.8, max_y - min_y)
    belt_y = min_y + height * 0.56

    lower_pts = [p for p in all_pts if p.y <= belt_y + 0.08]
    upper_pts = [p for p in all_pts if p.y >= belt_y - 0.14]

    def add_hull(pts):
        if len(pts) < 8:
            return
        tmp = bmesh.new()
        for p in pts:
            tmp.verts.new(p)
        tmp.verts.ensure_lookup_table()
        bmesh.ops.convex_hull(tmp, input=tmp.verts)
        # Slightly inset toward centroid to eliminate any poke-through
        cen = mathutils.Vector((0.0, 0.0, 0.0))
        for v in tmp.verts:
            cen += v.co
        cen /= max(1, len(tmp.verts))
        for v in tmp.verts:
            d = v.co - cen
            if d.length > 0.05:
                v.co = cen + d * 0.965
        # Copy into main bmesh
        vmap = {}
        for v in tmp.verts:
            vmap[v.index] = bm.verts.new(v.co)
        for f in tmp.faces:
            try:
                bm.faces.new([vmap[v.index] for v in f.verts])
            except ValueError:
                pass
        tmp.free()

    add_hull(lower_pts)
    add_hull(upper_pts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    me = bpy.data.meshes.new("ShadowHull_Mesh")
    bm.to_mesh(me)
    bm.free()
    # Smooth shading so curved directional shadow edges look crisp
    for poly in me.polygons:
        poly.use_smooth = True

    hull = bpy.data.objects.new("ShadowHull", me)
    bpy.context.scene.collection.objects.link(hull)
    cur_t = tri_count(hull)
    if cur_t > target_tris:
        decimate_object(hull, target_tris / float(cur_t))
    return hull


def consolidate_materials(mesh_objs):
    shared_cache = {}
    for o in mesh_objs:
        if o.type != 'MESH' or o.data is None:
            continue
        for i, slot in enumerate(o.material_slots):
            if slot.material is None:
                continue
            target_name = classify_minor_mat(slot.material.name)
            if target_name is None:
                continue
            if target_name not in shared_cache:
                nm = bpy.data.materials.get(target_name)
                if nm is None:
                    nm = bpy.data.materials.new(name=target_name)
                    nm.use_nodes = True
                    bsdf = nm.node_tree.nodes.get("Principled BSDF")
                    if bsdf:
                        bsdf.inputs["Base Color"].default_value = (0.045, 0.048, 0.055, 1.0)
                        bsdf.inputs["Roughness"].default_value = 0.58
                        bsdf.inputs["Metallic"].default_value = 0.25
                shared_cache[target_name] = nm
            o.data.materials[i] = shared_cache[target_name]


def optimize_car(glb_path: str):
    bn = os.path.basename(glb_path)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb_path)

    meshes = [o for o in bpy.data.objects if o.type == 'MESH' and o.data is not None and o.name != "ShadowHull"]
    before_tris = sum(tri_count(o) for o in meshes)
    before_mats = len({m.name for o in meshes for m in o.data.materials if m})

    body_meshes = [o for o in meshes if not is_wheel_obj(o)]
    wheel_meshes = [o for o in meshes if is_wheel_obj(o)]

    # Build smooth ShadowHull from original full-detail silhouette BEFORE decimation!
    hull = build_shadow_hull(meshes, SHADOW_HULL_TRIS)

    # Decimate body meshes proportionally to hit TARGET_BODY_TRIS
    cur_body_t = sum(tri_count(o) for o in body_meshes)
    if cur_body_t > TARGET_BODY_TRIS:
        ratio = TARGET_BODY_TRIS / float(cur_body_t)
        # Apply stronger ratio to huge parts, gentler to tiny plates/lights/badges
        for o in body_meshes:
            ot = tri_count(o)
            if ot < 160:
                continue
            r = max(0.08, min(0.95, ratio * (1.25 if ot < 1500 else 0.96)))
            decimate_object(o, r)

    # Decimate each wheel group cleanly to ~TARGET_WHEEL_TRIS per wheel
    for wname in ("Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"):
        wparts = [o for o in wheel_meshes if o.name == wname or (o.parent and o.parent.name == wname) or (o.parent and o.parent.parent and o.parent.parent.name == wname)]
        wt = sum(tri_count(o) for o in wparts)
        if wt > TARGET_WHEEL_TRIS:
            wr = TARGET_WHEEL_TRIS / float(wt)
            for o in wparts:
                ot = tri_count(o)
                if ot < 80:
                    continue
                decimate_object(o, max(0.12, min(0.92, wr)))

    # Consolidate minor redundant plastic/interior materials (keeps all hero slots intact!)
    consolidate_materials(meshes)

    after_tris = sum(tri_count(o) for o in meshes)
    hull_tris = tri_count(hull) if hull else 0
    after_mats = len({m.name for o in meshes for m in o.data.materials if m})

    # Export back to mobile LOD GLB (keeping all node transforms, hierarchy & textures)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format='GLB',
        use_selection=False,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials='EXPORT',
        export_yup=True,
    )
    mb = os.path.getsize(glb_path) / (1024.0 * 1024.0)
    print(f"OPT_CAR {bn:34s} | tris: {before_tris:7d} -> {after_tris:6d} (hull={hull_tris:3d}) | mats: {before_mats:2d} -> {after_mats:2d} | {mb:.2f} MB")


def main():
    glbs = sorted(glob.glob(os.path.join(MOB_DIR, "*.glb")))
    for p in glbs:
        optimize_car(p)


if __name__ == "__main__":
    main()
