"""
Apex Pass V9 — Phase 1B: Decimate Polyhaven undergrowth LOD GLBs in assets/models_v18_lods/
preserving UVs and normals cleanly.
"""
import bpy
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOD_DIR = os.path.join(ROOT, "assets", "models_v18_lods")

TARGETS = {
    "ph_fern_lod.glb": 125,          # per variant
    "ph_grass_lod.glb": 95,          # per variant
    "ph_shrub_lod.glb": 250,         # single/total
    "ph_boulder_01_lod.glb": 290,
    "ph_boulder_02_lod.glb": 290,
    "ph_boulder_03_lod.glb": 290,
    "rock_moss_set_01_lod.glb": 290, # per rock variant
}


def tri_count(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def main():
    for fn, tgt_per_obj in TARGETS.items():
        path = os.path.join(LOD_DIR, fn)
        if not os.path.isfile(path):
            print(f"SKIP_MISSING {fn}")
            continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=path)
        meshes = [o for o in bpy.data.objects if o.type == 'MESH' and o.data is not None]
        before = sum(tri_count(o) for o in meshes)
        for o in meshes:
            ct = tri_count(o)
            if ct <= tgt_per_obj:
                continue
            bpy.ops.object.select_all(action='DESELECT')
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            mod = o.modifiers.new(name="V9_Dec", type='DECIMATE')
            mod.ratio = max(0.08, tgt_per_obj / float(ct))
            mod.use_collapse_triangulate = True
            try:
                bpy.ops.object.modifier_apply(modifier=mod.name)
            except Exception:
                o.modifiers.remove(mod)
        after = sum(tri_count(o) for o in meshes)
        bpy.ops.export_scene.gltf(
            filepath=path,
            export_format='GLB',
            use_selection=False,
            export_apply=False,
            export_texcoords=True,
            export_normals=True,
            export_materials='EXPORT',
            export_yup=True,
        )
        print(f"OPT_LOD {fn:28s} | objs={len(meshes):2d} | tris: {before:5d} -> {after:4d} ({after/max(1,len(meshes)):.0f}/obj)")


if __name__ == "__main__":
    main()
