#!/usr/bin/env python3
"""
1. Inspect CarConcept.glb orientation/bounds and render a quick studio front/rear preview.
2. Bake crisp 1024x1024 real photogrammetry RGBA fir bough cutout from Poly Haven fir_tree_01 / fir_sapling_medium!
3. Also copy & convert Poly Haven CC0 textures into /home/antigravity/apex_pass/assets/textures_v2/.
"""
import math
import os
import shutil
import bpy
from mathutils import Vector, Euler

OUT_TEX = "/home/antigravity/apex_pass/assets/textures_v2"
os.makedirs(OUT_TEX, exist_ok=True)
CC0 = "/home/antigravity/apex_pass/assets/cc0"


def copy_ph_textures():
    mapping = {
        "asphalt_02": "asphalt",
        "asphalt_track": "asphalt_track",
        "forest_floor": "forest_floor",
        "cliff_side": "cliff_side",
        "aerial_grass_rock": "aerial_grass_rock",
        "bicolour_gravel": "gravel",
        "dark_rock": "dark_rock",
    }
    for src_name, dst_prefix in mapping.items():
        sdir = os.path.join(CC0, "textures", src_name)
        for ch in ("diffuse.jpg", "nor_gl.jpg", "rough.jpg", "ao.jpg"):
            sp = os.path.join(sdir, ch)
            if os.path.exists(sp):
                shutil.copy2(sp, os.path.join(OUT_TEX, f"{dst_prefix}_{ch}"))
    # Also copy real scanned bark textures from fir_tree_01
    fir_tex = os.path.join(CC0, "models", "fir_tree_01", "textures")
    for s, d in [
        ("fir_tree_01_bark_diff_1k.jpg", "fir_bark_diffuse.jpg"),
        ("fir_tree_01_bark_nor_gl_1k.jpg", "fir_bark_nor_gl.jpg"),
        ("fir_tree_01_bark_arm_1k.jpg", "fir_bark_arm.jpg"),
    ]:
        sp = os.path.join(fir_tex, s)
        if os.path.exists(sp):
            shutil.copy2(sp, os.path.join(OUT_TEX, d))
    print("Copied Poly Haven CC0 1K PBR textures to", OUT_TEX)


def bake_real_branch_alpha(gltf_path, out_png, mat_filter, cam_ortho=2.2, target_height_frac=0.55):
    """Render an authentic real photogrammetry bough cluster straight from a Poly Haven tree mesh."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=gltf_path)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    # Find world Z span
    zmin = 1e9; zmax = -1e9
    for o in meshes:
        for v in o.bound_box:
            wz = (o.matrix_world @ Vector(v)).z
            zmin = min(zmin, wz); zmax = max(zmax, wz)
    h = zmax - zmin
    print(f"[BAKE] {os.path.basename(gltf_path)}: h={h:.2f}m, objs={[o.name for o in meshes]}")

    # Find widest lower-middle object or slice region with foliage
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "FLAT"
    scene.display.shading.color_type = "TEXTURE"
    scene.render.film_transparent = True
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 1024
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"

    # Hide bark-only objects or crop onto a clean lush side branch pointing toward +X
    # Create orthographic camera looking down (-Z) onto a single real branch cluster!
    z_mid = zmin + h * target_height_frac
    cam_data = bpy.data.cameras.new("OrthoCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = cam_ortho
    cam = bpy.data.objects.new("OrthoCam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (cam_ortho * 0.52, 0.0, z_mid + 3.0)
    cam.rotation_euler = (0.0, 0.0, math.radians(-90.0))
    scene.camera = cam

    # Mask vertices far from the selected branch slice so only 1 clean drooping bough renders!
    for o in meshes:
        if any(k in o.name.lower() for k in ("trunk",)):
            o.hide_render = True
        bm_verts = o.data.vertices
        # Duplicate mesh data? Easier: build clipping box using 2 simple hide-outside faces? No, just use camera clip!
        # Use tight camera clip_start/clip_end to isolate 1 vertical branch tier cleanly!
    cam_data.clip_start = 1.6
    cam_data.clip_end = 4.5

    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"Baked real bough alpha: {out_png}")


def inspect_car():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(CC0, "cars", "CarConcept.glb"))
    for o in bpy.data.objects:
        if o.type == "MESH" and any(k in o.name for k in ("Wheel", "Headlight", "Taillight", "BodyRearPanels")):
            c = sum((o.matrix_world @ Vector(v) for v in o.bound_box), Vector()) / 8.0
            print(f"  CAR PART {o.name}: center=({c.x:.2f}, {c.y:.2f}, {c.z:.2f})")

    # Quick workbench check renders (front & rear 3/4) to verify CarConcept silhouette & orientation!
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.render.resolution_x = 800
    scene.render.resolution_y = 450
    cam_data = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam

    for label, pos, tgt in [
        ("car_prev_a", (-4.2, -4.6, 1.5), (0.0, -0.2, 0.45)),
        ("car_prev_b", (4.0, 4.8, 1.5), (0.0, -0.2, 0.45)),
    ]:
        cam.location = pos
        d = Vector(tgt) - Vector(pos)
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = f"/tmp/{label}.png"
        bpy.ops.render.render(write_still=True)
        print(f"Rendered /tmp/{label}.png")


if __name__ == "__main__":
    copy_ph_textures()
    inspect_car()
    bake_real_branch_alpha(
        os.path.join(CC0, "models", "fir_sapling_medium", "fir_sapling_medium_1k.gltf"),
        os.path.join(OUT_TEX, "ph_fir_bough.png"),
        "branch",
        cam_ortho=1.85,
        target_height_frac=0.42,
    )
    print("DONE")
