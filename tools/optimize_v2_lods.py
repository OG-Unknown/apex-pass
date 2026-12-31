import os, bpy

ROOT = "/home/antigravity/apex_pass_export"
SRC = os.path.join(ROOT, "assets/models_v2")
OUT = os.path.join(ROOT, "assets/models_v18_lods")
os.makedirs(OUT, exist_ok=True)

# (glb_name, max_tris_per_mesh, zero_bottom_y, keep_tex)
JOBS = [
    ("ph_fern.glb",       480,  True,  False),
    ("ph_grass.glb",      380,  True,  False),
    ("ph_shrub.glb",      950,  True,  False),
    ("ph_boulder_01.glb", 1400, False, True),
    ("ph_boulder_02.glb", 1400, False, True),
    ("ph_boulder_03.glb", 1400, False, True),
]

for fname, max_tris, zero_y, keep_tex in JOBS:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, fname))
    objs = [o for o in bpy.data.objects if o.type == "MESH"]
    tb = ta = 0
    for o in objs:
        bpy.ops.object.select_all(action='DESELECT')
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        o.location = (0.0, 0.0, 0.0)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        if zero_y:
            min_z = min(v.co.z for v in o.data.vertices)
            for v in o.data.vertices:
                v.co.z -= min_z
        xs = [v.co.x for v in o.data.vertices]
        ys = [v.co.y for v in o.data.vertices]
        cx = 0.5 * (min(xs) + max(xs))
        cy = 0.5 * (min(ys) + max(ys))
        for v in o.data.vertices:
            v.co.x -= cx
            v.co.y -= cy
        tris_now = sum(max(0, len(p.vertices) - 2) for p in o.data.polygons)
        tb += tris_now
        if tris_now > max_tris and tris_now > 0:
            ratio = max(0.06, min(1.0, float(max_tris) / float(tris_now)))
            mod = o.modifiers.new(name="Dec", type='DECIMATE')
            mod.decimate_type = 'COLLAPSE'
            mod.ratio = ratio
            mod.use_collapse_triangulate = True
            bpy.ops.object.modifier_apply(modifier=mod.name)
        ta += sum(max(0, len(p.vertices) - 2) for p in o.data.polygons)
        if not keep_tex:
            o.data.materials.clear()
    out_glb = os.path.join(OUT, fname.replace(".glb", "_lod.glb"))
    bpy.ops.export_scene.gltf(
        filepath=out_glb,
        export_format='GLB',
        export_apply=True,
        export_normals=True,
        export_texcoords=True,
        export_materials='EXPORT' if keep_tex else 'NONE',
        export_image_format='JPEG' if keep_tex else 'AUTO',
        export_jpeg_quality=88,
    )
    print(f"LOD {fname:18s}: {len(objs)} meshes | {tb:5d} -> {ta:4d} tris | {os.path.getsize(out_glb)//1024:4d} KB")
