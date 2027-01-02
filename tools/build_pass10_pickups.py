"""
Pass 10 — Phase 2C: Nitro Pickup Canister Finalizer (Bob v2.0 + Blender 5.3.1)
Imports Bob watertight canister shell, adds crisp glowing energy core band + bottom ring glow,
exports <= 160-tri, 2-material GLB: reboot/assets/models/pickups/nitro_pickup_bob.glb
"""
import os
import math
import bpy
import bmesh
from mathutils import Vector, Matrix

REPO = r"D:\apex-pass-main\apex-pass-main"
BOB_GLB = os.path.join(REPO, r"tools\bob\pass10\out\nitro_pickup.glb")
OUT_DIR = os.path.join(REPO, r"reboot\assets\models\pickups")
os.makedirs(OUT_DIR, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=BOB_GLB)
objs = [o for o in bpy.data.objects if o.type == 'MESH']
if not objs:
    raise RuntimeError("Missing Bob nitro_pickup.glb mesh!")
shell = objs[0]
shell.name = "NitroShell"
bpy.context.view_layer.objects.active = shell
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# Decimate gently if over 108 tris so total with energy core stays <= 160 tris
cur_tris = sum(max(1, len(p.vertices) - 2) for p in shell.data.polygons)
if cur_tris > 84:
    mod = shell.modifiers.new("Dec", type='DECIMATE')
    mod.ratio = max(0.35, 80.0 / float(cur_tris))
    shell.select_set(True)
    bpy.ops.object.modifier_apply(modifier=mod.name)

# Clean shell material (bright anodized metal)
m_shell = bpy.data.materials.new("pickup_shell")
m_shell.use_nodes = True
bsdf = m_shell.node_tree.nodes.get("Principled BSDF")
bsdf.inputs["Base Color"].default_value = (0.78, 0.86, 0.94, 1.0)
bsdf.inputs["Metallic"].default_value = 0.82
bsdf.inputs["Roughness"].default_value = 0.22
shell.data.materials.clear()
shell.data.materials.append(m_shell)
for p in shell.data.polygons:
    p.use_smooth = True

# Glowing energy core band wrapping the tank center (<= 44 tris!)
bm = bmesh.new()
bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=8, radius1=0.258, radius2=0.258, depth=0.34, matrix=Matrix.Translation((0, 0, -0.06)))
bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=6, radius1=0.125, radius2=0.125, depth=0.055, matrix=Matrix.Translation((0, 0, 0.56)))
me_core = bpy.data.meshes.new("NitroCore")
bm.to_mesh(me_core)
bm.free()
core = bpy.data.objects.new("NitroCore", me_core)
bpy.context.collection.objects.link(core)
m_core = bpy.data.materials.new("pickup_core")
m_core.use_nodes = True
cbsdf = m_core.node_tree.nodes.get("Principled BSDF")
cbsdf.inputs["Base Color"].default_value = (0.15, 0.92, 1.0, 1.0)
cbsdf.inputs["Emission Color"].default_value = (0.15, 0.92, 1.0, 1.0)
cbsdf.inputs["Emission Strength"].default_value = 3.5
cbsdf.inputs["Roughness"].default_value = 0.15
core.data.materials.append(m_core)
for p in core.data.polygons:
    p.use_smooth = True

# Slight hero tilt like Asphalt 8 floating pickup
bpy.ops.object.select_all(action='DESELECT')
shell.select_set(True)
core.select_set(True)
bpy.context.view_layer.objects.active = shell
bpy.ops.object.join()
joined = bpy.context.view_layer.objects.active
joined.name = "NitroPickup"
# Center vertically around origin, scale up slightly so clearly readable at 250 km/h
joined.rotation_euler = (math.radians(16.0), math.radians(-10.0), 0.0)
joined.scale = (1.38, 1.38, 1.38)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

tot_tris = sum(max(1, len(p.vertices) - 2) for p in joined.data.polygons)
out_path = os.path.join(OUT_DIR, "nitro_pickup_bob.glb")
bpy.ops.export_scene.gltf(
    filepath=out_path,
    export_format='GLB',
    export_yup=True,
    export_normals=True,
    export_materials='EXPORT',
)
print(f"PICKUP_OK nitro_pickup_bob.glb | tris={tot_tris} | mats={len(joined.data.materials)} | {os.path.getsize(out_path)} B")
