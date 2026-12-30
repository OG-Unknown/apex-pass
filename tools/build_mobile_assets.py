"""
Apex Pass — 4 GB RAM / Mobile Asset Optimizer
1. Smartly decimates ferrari_hero_v11.glb (~351K polys -> ~65K polys, ~12.3MB -> ~2.5-3.5MB)
   while keeping rear LED halo pills, chrome bullseye rings, honeycomb grills,
   license plate, reflectors, and exterior body silhouette razor-sharp!
2. Builds optimized 1K compressed JPEG/PNG textures in assets/textures_mobile/
   (2K sky dome, 1K road/rock/leaf/bark maps) slashing GPU VRAM by ~70% while
   preserving full PBR normal/roughness/AO/displacement quality on mobile screens.
"""
import bpy, os, shutil
from PIL import Image

OUT_MODELS = "/home/antigravity/apex_pass/assets/models_mobile"
OUT_TEX = "/home/antigravity/apex_pass/assets/textures_mobile"
os.makedirs(OUT_MODELS, exist_ok=True)
os.makedirs(OUT_TEX, exist_ok=True)

def build_ferrari_mobile_lod():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath="/home/antigravity/apex_pass/assets/models_v11/ferrari_hero_v11.glb")

    before = 0
    after = 0
    for obj in bpy.data.objects:
        if obj.type != 'MESH':
            continue
        p = len(obj.data.polygons)
        before += p
        nm = obj.name.lower()

        # Keep hero rear hardware & emblems at 100% full detail!
        keep_full = any(k in nm for k in (
            "tail_led", "tail_chrome", "tail_bezel", "tail_glass", "tail_cup",
            "license_plate", "plate_led", "parking_sensor", "grills", "lights",
            "rear_bumper_reflectors", "tail_chmsl"
        ))
        if keep_full or p < 400:
            after += p
            continue

        # Aggressive decimation on dense hidden interior / medium on wheels & chrome / light on exterior body
        if "interior" in nm or "carpet" in nm or "steering_column" in nm:
            ratio = 0.08
        elif "leather" in nm or "steering_" in nm:
            ratio = 0.14
        elif "brake" in nm:
            ratio = 0.25
        elif "wheel" in nm or "rim" in nm or "tire" in nm:
            ratio = 0.34
        elif "chrome" in nm or "plastic_gray" in nm or "tail_outer_bezel" in nm or "tail_inner_bowl" in nm:
            ratio = 0.28
        elif "body" in nm:
            ratio = 0.34
        elif "glass" in nm:
            ratio = 0.35
        else:
            ratio = 0.32

        mod = obj.modifiers.new("MobileLOD", 'DECIMATE')
        mod.ratio = ratio
        mod.use_collapse_triangulate = True
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
        after += len(obj.data.polygons)

    out_glb = os.path.join(OUT_MODELS, "ferrari_mobile_lod.glb")
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format='GLB', export_apply=True)
    print(f"FERRARI_MOBILE_LOD: {before} -> {after} polys ({after*100.0/max(1,before):.1f}%) | {os.path.getsize(out_glb)//1024} KB")

def downscale_tex(src, dst_name, max_dim=1024, quality=86):
    img = Image.open(src)
    w, h = img.size
    if max(w, h) > max_dim:
        sc = max_dim / float(max(w, h))
        img = img.resize((max(1, int(w * sc)), max(1, int(h * sc))), Image.LANCZOS)
    dst = os.path.join(OUT_TEX, dst_name)
    if dst_name.endswith(".jpg") or dst_name.endswith(".jpeg"):
        img.convert("RGB").save(dst, quality=quality, optimize=True)
    else:
        img.save(dst, optimize=True)
    print(f"TEX {dst_name}: {w}x{h} -> {img.size[0]}x{img.size[1]} ({os.path.getsize(dst)//1024} KB)")

build_ferrari_mobile_lod()

# Downscale sky & 2K PBR sets to lean mobile budget
downscale_tex("/home/antigravity/apex_pass/assets/textures_v11/sky_panorama_v11.jpg", "sky_panorama_m.jpg", 2048, 88)
for name in ("asphalt_04_diffuse.jpg", "asphalt_04_nor_gl.jpg", "asphalt_04_rough.jpg", "asphalt_04_ao.jpg", "asphalt_04_displacement.jpg",
             "mossy_rock_diffuse.jpg", "mossy_rock_nor_gl.jpg", "mossy_rock_displacement.jpg"):
    downscale_tex(f"/home/antigravity/apex_pass/assets/textures_v10/{name}", name, 1024, 85)
for name in ("brown_mud_leaves_01_diffuse.jpg", "brown_mud_leaves_01_nor_gl.jpg",
             "leaf_scattered_gravel_diffuse.jpg", "leaf_scattered_gravel_nor_gl.jpg",
             "knotted_pine_bark_diffuse.jpg", "knotted_pine_bark_nor_gl.jpg"):
    downscale_tex(f"/home/antigravity/apex_pass/assets/textures_v11/{name}", name, 1024, 84)
for name in ("rain_droplets_normal.png", "rain_droplets_mask.png"):
    downscale_tex(f"/home/antigravity/apex_pass/assets/textures_v12/{name}", name, 512)
shutil.copy("/home/antigravity/apex_pass/assets/textures_v11/grill_hex_albedo.png", os.path.join(OUT_TEX, "grill_hex_albedo.png"))
shutil.copy("/home/antigravity/apex_pass/assets/textures_v11/grill_hex_normal.png", os.path.join(OUT_TEX, "grill_hex_normal.png"))
shutil.copy("/home/antigravity/apex_pass/assets/textures_v11/grill_hex_rough.png", os.path.join(OUT_TEX, "grill_hex_rough.png"))
shutil.copy("/home/antigravity/apex_pass/assets/textures_v11/license_plate_apex.png", os.path.join(OUT_TEX, "license_plate_apex.png"))
print("MOBILE_ASSETS_DONE")
