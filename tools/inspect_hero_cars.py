import os, bpy

REPO = r"D:\apex-pass-main\apex-pass-main"
CARS = {
    "porsche":   r"assets\models_porsche\porsche_911_hero.glb",
    "ferrari":   r"assets\models_v11\ferrari_hero_v11.glb",
    "db12":      r"assets\models_db12\aston_db12_hero.glb",
    "m4":        r"assets\models_m4\bmw_m4_hero.glb",
    "corvette":  r"assets\models_corvette\corvette_c8_hero.glb",
    "sc18":      r"assets\models_sc18\lamborghini_sc18_hero.glb",
    "superbird": r"assets\models_superbird\superbird_hero.glb",
}

for cid, rel in CARS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    path = os.path.join(REPO, rel)
    bpy.ops.import_scene.gltf(filepath=path)
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    wheels = [o.name for o in bpy.data.objects if o.name.startswith("Wheel_")]
    tot_tris = 0
    mats = set()
    tex_sizes = []
    for o in meshes:
        me = o.data
        tot_tris += sum(max(0, len(p.vertices) - 2) for p in me.polygons)
        for m in me.materials:
            if m:
                mats.add(m.name)
    for img in bpy.data.images:
        if img.size[0] > 0:
            tex_sizes.append((img.name, img.size[0], img.size[1]))
    max_tex = max((max(w, h) for _, w, h in tex_sizes), default=0)
    big_tex = [(n, w, h) for n, w, h in tex_sizes if max(w, h) >= 1024]
    print(f"CAR {cid:10s} | objs={len(meshes):3d} | tris={tot_tris:7d} | mats={len(mats):2d} | wheels={wheels} | imgs={len(tex_sizes):2d} max={max_tex} big={len(big_tex)}")
    print(f"    mats_sample: {sorted(list(mats))[:18]}")
    if len(mats) > 18:
        print(f"    mats_rest:   {sorted(list(mats))[18:40]}")
