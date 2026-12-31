import os, bpy

ROOT = "/home/antigravity/apex_pass_export"
SRC = os.path.join(ROOT, "assets/models_v18")
OUT = os.path.join(ROOT, "assets/models_v18_lods")
os.makedirs(OUT, exist_ok=True)

# (folder, gltf_name, target_ratio_or_tris, zero_bottom_y)
JOBS = [
    ("bark_debris_01",   "bark_debris_01_1k.gltf",   1200,  False),
    ("rock_moss_set_01", "rock_moss_set_01_1k.gltf", 1500,  False),
    ("nettle_plant",     "nettle_plant_1k.gltf",     1100,  True),
    ("periwinkle_plant", "periwinkle_plant_1k.gltf", 1200,  True),
    ("grass_medium_02",  "grass_medium_02_1k.gltf",  520,   True),
    ("shrub_03",         "shrub_03_1k.gltf",         780,   True),
    ("grass_bermuda_01", "grass_bermuda_01_1k.gltf", 99999, True),
    ("moss_01",          "moss_01_1k.gltf",          99999, True),
]

for folder, gltf_name, max_tris, zero_y in JOBS:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    path = os.path.join(SRC, folder, gltf_name)
    bpy.ops.import_scene.gltf(filepath=path)
    objs = [o for o in bpy.data.objects if o.type == "MESH"]
    # Keep materials clean (external textures loaded in Godot shader, except keep UVs & native PBR for rock/bark!)
    keep_tex = folder in ("bark_debris_01", "rock_moss_set_01")
    out_objs = []
    tot_before = 0
    tot_after = 0
    for o in objs:
        bpy.ops.object.select_all(action='DESELECT')
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        # Zero world XY translation, optionally ground min_z (Blender Z-up)
        o.location = (0.0, 0.0, 0.0)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        if zero_y:
            min_z = min(v.co.z for v in o.data.vertices)
            for v in o.data.vertices:
                v.co.z -= min_z
        # Center XY bounds cleanly around origin
        xs = [v.co.x for v in o.data.vertices]
        ys = [v.co.y for v in o.data.vertices]
        cx = 0.5 * (min(xs) + max(xs))
        cy = 0.5 * (min(ys) + max(ys))
        for v in o.data.vertices:
            v.co.x -= cx
            v.co.y -= cy
        tris_now = sum(max(0, len(p.vertices) - 2) for p in o.data.polygons)
        tot_before += tris_now
        if tris_now > max_tris and tris_now > 0:
            ratio = max(0.025, min(1.0, float(max_tris) / float(tris_now)))
            mod = o.modifiers.new(name="Dec", type='DECIMATE')
            mod.decimate_type = 'COLLAPSE'
            mod.ratio = ratio
            mod.use_collapse_triangulate = True
            bpy.ops.object.modifier_apply(modifier=mod.name)
        tris_after = sum(max(0, len(p.vertices) - 2) for p in o.data.polygons)
        tot_after += tris_after
        if not keep_tex:
            # Strip embedded material textures from foliage LODs (Godot binds crisp 1K RGBA PNG shader!)
            o.data.materials.clear()
        out_objs.append(o)

    out_glb = os.path.join(OUT, f"{folder}_lod.glb")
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
    sz_kb = os.path.getsize(out_glb) // 1024
    print(f"LOD {folder:18s}: {len(out_objs):2d} meshes | {tot_before:6d} -> {tot_after:5d} tris | {sz_kb:4d} KB")
