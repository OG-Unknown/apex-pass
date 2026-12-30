"""Instant V6.2 material polish directly on hero_douglas_fir_v6.blend (no geometry rebuild!):
Replaces the overly opaque frosty Backfacing color override on Fir_Needles_Hero with a
subtle natural glaucous stomatal tint (Factor=0.22 * deep blue-emerald) so every curved
3D needle keeps its rich emerald color, pale central midrib stripe, waxy sheen & lime tips!
"""
import os
import bpy
from mathutils import Vector

BLEND_PATH = "/home/antigravity/apex_pass_export/assets/models_hero_tree/hero_douglas_fir_v6.blend"
OUT_IMG = "/home/antigravity/apex_pass_export/renders_hero_tree_v6"

bpy.ops.wm.open_mainfile(filepath=BLEND_PATH)
sc = bpy.context.scene
sc.cycles.use_denoising = False

# Re-apply rolling meadow softening for clean horizon
ground = bpy.data.objects.get("AlpineClearing")
if ground is not None:
    import math
    for v in ground.data.vertices:
        d = math.hypot(v.co.x, v.co.y)
        if d > 28.0:
            v.co.z += math.sin(v.co.x * 0.032 + 0.6) * math.cos(v.co.y * 0.028) * 3.8 + max(0.0, (d - 95.0) * 0.04)
    ground.data.update()

gmat = bpy.data.materials.get("ForestFloorMoss")
if gmat and gmat.use_nodes:
    for n in gmat.node_tree.nodes:
        if n.type == 'TEX_NOISE':
            n.inputs["Scale"].default_value = 0.085
            n.inputs["Detail"].default_value = 8.0
        elif n.type == 'HUE_SAT':
            n.inputs["Saturation"].default_value = 1.32

# Fix the overly chalky mint Backfacing override on Fir_Needles_Hero!
nmat = bpy.data.materials.get("Fir_Needles_Hero")
if nmat and nmat.use_nodes:
    nnt = nmat.node_tree
    geom = next((n for n in nnt.nodes if n.type == 'NEW_GEOMETRY'), None)
    if geom is not None:
        # Find the Mix node whose Factor is driven by Backfacing
        for lk in list(nnt.links):
            if lk.from_node == geom and lk.from_socket.name == "Backfacing":
                stomata = lk.to_node
                nnt.links.remove(lk)
                # Multiply-style subtle glaucous emerald shift instead of opaque pale chalk!
                stomata.inputs["Factor"].default_value = 0.24
                stomata.blend_type = 'MIX'
                stomata.inputs[7].default_value = (0.048, 0.125, 0.056, 1.0)
                print("FIXED Fir_Needles_Hero Backfacing stomatal override -> rich glossy emerald!")
    # Slightly enrich saturation & lower roughness slightly for lush living waxy vibrancy
    for n in nnt.nodes:
        if n.type == 'HUE_SAT':
            n.inputs["Saturation"].default_value = 1.18
        elif n.type == 'BSDF_PRINCIPLED':
            if "Coat Weight" in n.inputs: n.inputs["Coat Weight"].default_value = 0.28
            if "Specular IOR Level" in n.inputs: n.inputs["Specular IOR Level"].default_value = 0.36

bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)

cam = sc.camera
if cam is None:
    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    sc.camera = cam
def aim(pos, target, lens=36.0, rx=840, ry=1100, samples=24):
    cam.location = Vector(pos)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    cam.data.lens = lens
    sc.render.resolution_x = rx
    sc.render.resolution_y = ry
    sc.cycles.samples = samples

sc.view_settings.exposure = 0.56
aim((0.0, -32.0, 9.6), (0.0, 0.0, 10.7), lens=36.0, rx=840, ry=1100, samples=24)
sc.render.filepath = os.path.join(OUT_IMG, "hero_tree_full.png")
bpy.ops.render.render(write_still=True); print("RENDERED_V62 hero_tree_full.png")

aim((7.8, -11.8, 6.2), (0.0, 0.0, 11.4), lens=32.0, rx=960, ry=720, samples=22)
sc.render.filepath = os.path.join(OUT_IMG, "hero_tree_mid_canopy.png")
bpy.ops.render.render(write_still=True); print("RENDERED_V62 hero_tree_mid_canopy.png")

aim((3.2, -7.2, 1.48), (0.0, 0.0, 1.75), lens=32.0, rx=960, ry=720, samples=22)
sc.render.filepath = os.path.join(OUT_IMG, "hero_tree_roots_bark.png")
bpy.ops.render.render(write_still=True); print("RENDERED_V62 hero_tree_roots_bark.png")

# Same sunlit upper 3/4 outer macro framing as before!
cands = []
for obj in bpy.data.objects:
    if obj.name.startswith("SC_"):
        p = obj.matrix_world.translation
        if 5.2 < p.z < 10.2 and p.y < -3.2 and p.x > 0.4:
            cands.append((p.y - p.x * 0.65, obj))
cands.sort(key=lambda t: t[0])
sprig_obj = cands[0][1]
fwd_w = (sprig_obj.matrix_world.to_3x3() @ Vector((0.0, 1.0, 0.0))).normalized()
base_p = sprig_obj.matrix_world.translation
tip_target = base_p + fwd_w * 0.62 + Vector((0.0, 0.0, 0.04))
out_xy = Vector((tip_target.x, tip_target.y, 0.0)).normalized()
cam_p = tip_target + out_xy * 0.72 + Vector((0.28, -0.18, 0.42))
sc.view_settings.exposure = 0.72
aim(cam_p, tip_target, lens=52.0, rx=1040, ry=780, samples=26)
sc.render.filepath = os.path.join(OUT_IMG, "hero_tree_branch_macro.png")
bpy.ops.render.render(write_still=True); print("RENDERED_V62 hero_tree_branch_macro.png")
