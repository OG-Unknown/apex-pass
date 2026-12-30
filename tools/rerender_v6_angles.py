"""Fast V6.1 re-shoot directly from saved hero_douglas_fir_v6.blend (~2 min):
  1. hero_tree_full.png: gentle rolling grassy meadow (zero straight horizon sliver!)
  2. hero_tree_branch_macro.png + hero_tree_geometry_proof.png: sunlit outer 3/4 angle
     highlighting curved grooved rounded-tip 3D needles, waxy sheen & bright lime spring tips!
"""
import os, math
import bpy
from mathutils import Vector

BLEND_PATH = "/home/antigravity/apex_pass_export/assets/models_hero_tree/hero_douglas_fir_v6.blend"
OUT_IMG = "/home/antigravity/apex_pass_export/renders_hero_tree_v6"

bpy.ops.wm.open_mainfile(filepath=BLEND_PATH)
sc = bpy.context.scene
sc.cycles.use_denoising = False

# Slightly enrich meadow rolling hills & moss patch contrast to soften far horizon edge
ground = bpy.data.objects.get("AlpineClearing")
if ground is not None:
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

cam = sc.camera
if cam is None:
    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    sc.camera = cam

def aim(pos, target, lens=36.0, rx=840, ry=1100, samples=26):
    cam.location = Vector(pos)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    cam.data.lens = lens
    sc.render.resolution_x = rx
    sc.render.resolution_y = ry
    sc.cycles.samples = samples

# 1. Clean Hero Full Shot (tiny downward shift frames lush rolling meadow + dramatic golden sky!)
aim((0.0, -32.0, 9.6), (0.0, 0.0, 10.7), lens=36.0, rx=840, ry=1100, samples=26)
sc.render.filepath = os.path.join(OUT_IMG, "hero_tree_full.png")
bpy.ops.render.render(write_still=True); print("RERENDERED hero_tree_full.png")

# 2. Find a front-side (+X, -Y) sunlit outer sprig tip with cone for gorgeous top-lit 3/4 macro!
cands = []
for obj in bpy.data.objects:
    if obj.name.startswith("SC_"):
        p = obj.matrix_world.translation
        if 5.2 < p.z < 10.2 and p.y < -3.2 and p.x > 0.4:
            # Prefer rightmost-sunlit frontmost sprig so warm golden sun hits the grooved needle tops!
            cands.append((p.y - p.x * 0.65, obj))
cands.sort(key=lambda t: t[0])
if not cands:
    for obj in bpy.data.objects:
        if obj.name.startswith("SN_"):
            p = obj.matrix_world.translation
            if 5.2 < p.z < 10.2 and p.y < -3.4:
                cands.append((p.y - p.x * 0.6, obj))
    cands.sort(key=lambda t: t[0])

sprig_obj = cands[0][1]
fwd_w = (sprig_obj.matrix_world.to_3x3() @ Vector((0.0, 1.0, 0.0))).normalized()
up_w = (sprig_obj.matrix_world.to_3x3() @ Vector((0.0, 0.0, 1.0))).normalized()
base_p = sprig_obj.matrix_world.translation
tip_target = base_p + fwd_w * 0.62 + Vector((0.0, 0.0, 0.04))
out_xy = Vector((tip_target.x, tip_target.y, 0.0)).normalized()
# Camera positioned OUTSIDE, slightly ABOVE & to the sunlit side looking across the feathery upper spray!
cam_p = tip_target + out_xy * 0.72 + Vector((0.28, -0.18, 0.42))
print(f"MACRO TARGET: {sprig_obj.name} base={tuple(round(v,2) for v in base_p)} tip={tuple(round(v,2) for v in tip_target)}")

aim(cam_p, tip_target, lens=52.0, rx=1080, ry=810, samples=30)
sc.view_settings.exposure = 0.68
sc.render.filepath = os.path.join(OUT_IMG, "hero_tree_branch_macro.png")
bpy.ops.render.render(write_still=True); print("RERENDERED hero_tree_branch_macro.png")

clay = bpy.data.materials.get("ClayProof")
if clay is None:
    clay = bpy.data.materials.new("ClayProof"); clay.use_nodes = True
    bs = clay.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = (0.42, 0.42, 0.40, 1.0); bs.inputs["Roughness"].default_value = 0.68
sc.view_layers[0].material_override = clay
sc.view_settings.exposure = -0.05
sc.cycles.samples = 18
sc.render.filepath = os.path.join(OUT_IMG, "hero_tree_geometry_proof.png")
bpy.ops.render.render(write_still=True); print("RERENDERED hero_tree_geometry_proof.png")
sc.view_layers[0].material_override = None
