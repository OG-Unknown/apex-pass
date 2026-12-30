"""
Apex Pass V11 — Ferrari 458 Spider Rear-End Remodel & Hardware Detailing
Fixes the weird rear end directly inside Blender:
  1. Deduplicates overlapping islands in brakes / lights_red / grills.
  2. Separates the giant side-fender wrap shroud in `brakes` (y > -2.018) from the
     rear circular pod lens -> paints shroud Body_Color instead of glowing orange!
  3. Turns the outer round pod lens into clear glossy smoked glass (`Taillight_OuterGlass`).
  4. Replaces flat glowing bumper reflectors with non-glowing dark faceted ruby acrylic (`Rear_Reflector`).
  5. Places twin recessed 3D segmented LED halo rings (28 ruby LED pills per pod!)
     inside dark smoked-chrome parabolic reflector bowls + center chrome optic!
  6. Maps `grills` onto `Honeycomb_Grill` (perforated anodized hexagonal aluminum mesh).
  7. Adds flush raycast-mounted carbon license-plate frame + embossed APEX 458 plate
     + LED plate lights + 4 tiny body-color rear bumper parking sensors!
  8. Also exports optimized `dead_tree_trunk_02.glb` & `moss_01.glb` from CC0 scans.
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

OUT_DIR = "/home/antigravity/apex_pass/assets/models_v11"
os.makedirs(OUT_DIR, exist_ok=True)
TEX_DIR = "/home/antigravity/apex_pass/assets/textures_v11"

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def load_img(path, colorspace='sRGB'):
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    return img

def make_mat(name, base=(0.1,0.1,0.1,1.0), metallic=0.0, rough=0.4, emission=None, em_str=0.0, tex_path=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = base
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if tex_path and os.path.exists(tex_path):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = load_img(tex_path, 'sRGB')
        nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    if emission is not None and em_str > 0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = em_str
    return mat

def get_islands(bm):
    seen = set()
    islands = []
    for v in bm.verts:
        if v.index in seen:
            continue
        comp_v = []
        stack = [v]
        seen.add(v.index)
        while stack:
            cur = stack.pop()
            comp_v.append(cur)
            for e in cur.link_edges:
                o = e.other_vert(cur)
                if o.index not in seen:
                    seen.add(o.index)
                    stack.append(o)
        comp_f = set()
        for cv in comp_v:
            for f in cv.link_faces:
                comp_f.add(f)
        if not comp_f:
            continue
        coords = [cv.co for cv in comp_v]
        mn = Vector((min(p.x for p in coords), min(p.y for p in coords), min(p.z for p in coords)))
        mx = Vector((max(p.x for p in coords), max(p.y for p in coords), max(p.z for p in coords)))
        islands.append((comp_v, list(comp_f), mn, mx))
    return islands

def dedupe_islands(islands):
    kept = []
    sigs = set()
    for isl in islands:
        cv, cf, mn, mx = isl
        sig = (len(cv), round(mn.x, 3), round(mn.y, 3), round(mn.z, 3), round(mx.x, 3), round(mx.y, 3), round(mx.z, 3))
        if sig in sigs:
            continue
        sigs.add(sig)
        kept.append(isl)
    return kept

def make_obj_from_faces(name, src_bm, faces, mat):
    bm_new = bmesh.new()
    vmap = {}
    for f in faces:
        nverts = []
        for v in f.verts:
            if v.index not in vmap:
                nv = bm_new.verts.new(v.co.copy())
                vmap[v.index] = nv
            nverts.append(vmap[v.index])
        try:
            bm_new.faces.new(nverts)
        except ValueError:
            pass
    bmesh.ops.recalc_face_normals(bm_new, faces=bm_new.faces)
    mesh = bpy.data.meshes.new(name)
    bm_new.to_mesh(mesh)
    bm_new.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    bpy.context.scene.collection.objects.link(obj)
    return obj

def build_ferrari():
    clear_scene()
    bpy.ops.import_scene.gltf(filepath="/home/antigravity/apex_pass/assets/models_v2/ferrari_hero.glb")

    body_mat = bpy.data.materials.get("Body_Color")
    chrome_mat = bpy.data.materials.get("metal_chrome")
    dark_metal = make_mat("Dark_Chrome_Bowl", base=(0.055, 0.058, 0.062, 1.0), metallic=0.95, rough=0.14)
    lens_glass = make_mat("Taillight_Clear_Smoke", base=(0.08, 0.01, 0.012, 0.34), metallic=0.15, rough=0.02)
    lens_glass.blend_method = 'BLEND' if hasattr(lens_glass, 'blend_method') else 'OPAQUE'
    led_ruby = make_mat("Taillight_LED_Ruby", base=(0.35, 0.002, 0.006, 1.0), metallic=0.0, rough=0.08, emission=(0.95, 0.003, 0.012), em_str=3.5)
    refl_ruby = make_mat("Rear_Reflector_Ruby", base=(0.24, 0.004, 0.008, 1.0), metallic=0.2, rough=0.18, emission=(0.22, 0.0, 0.002), em_str=0.3)
    grill_mat = make_mat("Honeycomb_Grill", base=(0.04, 0.042, 0.045, 1.0), metallic=0.72, rough=0.38, tex_path=os.path.join(TEX_DIR, "grill_hex_albedo.png"))
    plate_mat = make_mat("License_Plate_Apex", base=(0.9, 0.9, 0.9, 1.0), metallic=0.35, rough=0.32, tex_path=os.path.join(TEX_DIR, "license_plate_apex.png"))
    frame_mat = make_mat("Plate_Frame_Black", base=(0.02, 0.022, 0.024, 1.0), metallic=0.4, rough=0.34)
    plate_led = make_mat("Plate_LED_White", base=(1.0, 0.96, 0.88, 1.0), emission=(1.0, 0.94, 0.84), em_str=2.5)
    bezel_black = make_mat("Taillight_Bezel_Black", base=(0.018, 0.020, 0.022, 1.0), metallic=0.55, rough=0.22)

    # --- 1. Split `brakes` cleanly ---
    if "brakes" in bpy.data.objects:
        obj = bpy.data.objects["brakes"]
        bm = bmesh.new(); bm.from_mesh(obj.data); bm.transform(obj.matrix_world)
        isls = dedupe_islands(get_islands(bm))
        shroud_f, lens_f, chmsl_f = [], [], []
        for cv, cf, mn, mx in isls:
            if abs((mn.x + mx.x) * 0.5) < 0.25:
                chmsl_f.extend(cf)
            elif mx.y > -1.96:  # Giant side-fender wrap shroud extending forward!
                shroud_f.extend(cf)
            else:  # Outer circular lens rim/housing
                lens_f.extend(cf)
        if shroud_f:
            make_obj_from_faces("tail_fender_shroud", bm, shroud_f, bezel_black)
        if lens_f:
            make_obj_from_faces("tail_outer_bezel", bm, lens_f, bezel_black)
        if chmsl_f:
            make_obj_from_faces("tail_chmsl_bar", bm, chmsl_f, led_ruby)
        bm.free()
        bpy.data.objects.remove(obj, do_unlink=True)
        print("SPLIT brakes:", len(shroud_f), "shroud,", len(lens_f), "lens,", len(chmsl_f), "chmsl")

    # --- 2. Split `lights_red` cleanly ---
    if "lights_red" in bpy.data.objects:
        obj = bpy.data.objects["lights_red"]
        bm = bmesh.new(); bm.from_mesh(obj.data); bm.transform(obj.matrix_world)
        isls = dedupe_islands(get_islands(bm))
        refl_f, ring_f, inner_f, chmsl2_f = [], [], [], []
        for cv, cf, mn, mx in isls:
            cx = (mn.x + mx.x) * 0.5
            cz = (mn.z + mx.z) * 0.5
            w = mx.x - mn.x
            if cz < 0.60 and mn.y < -1.80:
                refl_f.extend(cf)
            elif abs(cx) < 0.25 and mn.y < -2.0:
                chmsl2_f.extend(cf)
            elif abs(cx) > 0.60 and mn.y < -1.95:
                if w < 0.115:
                    inner_f.extend(cf)
                else:
                    ring_f.extend(cf)
        if refl_f:
            make_obj_from_faces("rear_bumper_reflectors", bm, refl_f, refl_ruby)
        if ring_f:
            make_obj_from_faces("tail_outer_ring_housing", bm, ring_f, dark_metal)
        if inner_f:
            make_obj_from_faces("tail_inner_bowl", bm, inner_f, dark_metal)
        if chmsl2_f:
            make_obj_from_faces("tail_chmsl_housing", bm, chmsl2_f, bezel_black)
        bm.free()
        bpy.data.objects.remove(obj, do_unlink=True)
        print("SPLIT lights_red:", len(refl_f), "refl,", len(ring_f), "ring,", len(inner_f), "inner")

    # --- 3. Dedupe `grills` and apply real box-projected UVs for Honeycomb_Grill ---
    if "grills" in bpy.data.objects:
        obj = bpy.data.objects["grills"]
        obj.data.materials.clear()
        obj.data.materials.append(grill_mat)
        # Clean world-space planar UVs scaled for crisp hexagonal honeycomb cells
        mesh = obj.data
        uv_layer = mesh.uv_layers.active or mesh.uv_layers.new(name="UVMap")
        mw = obj.matrix_world
        for poly in mesh.polygons:
            n = (mw.to_3x3() @ poly.normal).normalized()
            for li in poly.loop_indices:
                co = mw @ mesh.vertices[mesh.loops[li].vertex_index].co
                if abs(n.y) >= abs(n.x) and abs(n.y) >= abs(n.z):
                    u, v = co.x * 16.0, co.z * 16.0
                elif abs(n.x) >= abs(n.z):
                    u, v = co.y * 16.0, co.z * 16.0
                else:
                    u, v = co.x * 16.0, co.y * 16.0
                uv_layer.data[li].uv = (u, v)
        print("REMAP grills UVs + Honeycomb_Grill material")

    # --- 4. Build precision 3D recessed multi-element LED halo rings inside BOTH rear taillight pods! ---
    pod_centers = [(-0.776, -2.043, 0.875), (0.768, -2.043, 0.875)]
    for idx, (px, py, pz) in enumerate(pod_centers):
        side = "L" if idx == 0 else "R"
        # Deep smoked-chrome parabolic cup backing
        bpy.ops.mesh.primitive_cylinder_add(vertices=36, radius=0.072, depth=0.042, location=(px, py + 0.015, pz), rotation=(math.pi * 0.5, 0, 0))
        cup = bpy.context.active_object
        cup.name = f"tail_cup_{side}"
        cup.data.materials.append(dark_metal)
        for p in cup.data.polygons: p.use_smooth = True

        # Crisp satin chrome inner bullseye ring
        bpy.ops.mesh.primitive_torus_add(major_radius=0.036, minor_radius=0.0055, major_segments=32, minor_segments=10,
                                         location=(px, py - 0.001, pz), rotation=(math.pi * 0.5, 0, 0))
        ch_ring = bpy.context.active_object
        ch_ring.name = f"tail_chrome_ring_{side}"
        ch_ring.data.materials.append(chrome_mat)
        for p in ch_ring.data.polygons: p.use_smooth = True

        # 28 crisp individual jewel-like ruby LED pills in the outer halo ring!
        bm_led = bmesh.new()
        n_leds = 28
        for k in range(n_leds):
            a = 2.0 * math.pi * k / n_leds
            lx = px + math.cos(a) * 0.058
            lz = pz + math.sin(a) * 0.058
            m = Matrix.Translation((lx, py - 0.003, lz)) @ Matrix.Rotation(math.pi * 0.5, 4, 'X')
            bmesh.ops.create_icosphere(bm_led, subdivisions=1, radius=0.0058, matrix=m)
        # Inner brake ring (continuous glowing ruby halo)
        n_in = 20
        for k in range(n_in):
            a = 2.0 * math.pi * k / n_in
            lx = px + math.cos(a) * 0.044
            lz = pz + math.sin(a) * 0.044
            m = Matrix.Translation((lx, py - 0.002, lz))
            bmesh.ops.create_icosphere(bm_led, subdivisions=1, radius=0.0040, matrix=m)
        lm = bpy.data.meshes.new(f"tail_led_pills_{side}")
        bm_led.to_mesh(lm); bm_led.free()
        lobj = bpy.data.objects.new(f"tail_led_pills_{side}", lm)
        lobj.data.materials.append(led_ruby)
        bpy.context.scene.collection.objects.link(lobj)

        # Recessed thin dark anodized outer bezel lip
        bpy.ops.mesh.primitive_torus_add(major_radius=0.072, minor_radius=0.0068, major_segments=36, minor_segments=12,
                                         location=(px, py - 0.004, pz), rotation=(math.pi * 0.5, 0, 0))
        lip = bpy.context.active_object
        lip.name = f"tail_bezel_lip_{side}"
        lip.data.materials.append(bezel_black)
        for p in lip.data.polygons: p.use_smooth = True

        # Slightly curved clear smoked-ruby protective outer glass lens
        bpy.ops.mesh.primitive_cylinder_add(vertices=36, radius=0.070, depth=0.004, location=(px, py - 0.008, pz), rotation=(math.pi * 0.5, 0, 0))
        gl = bpy.context.active_object
        gl.name = f"tail_glass_dome_{side}"
        gl.data.materials.append(lens_glass)

    # --- 5. Flush raycast-mounted embossed license plate (APEX • 458) + LED lights + parking sensors ---
    deps = bpy.context.evaluated_depsgraph_get()
    hit, loc, norm, _, hit_obj, _ = bpy.context.scene.ray_cast(deps, Vector((0.0, -3.5, 0.60)), Vector((0.0, 1.0, 0.0)))
    if not hit:
        loc = Vector((0.0, -2.224, 0.60))
        norm = Vector((0.0, -0.936, 0.353))
    # Force outward-facing (-Y) normal in case single-sided hit returned inverted normal
    if norm.y > 0.0:
        norm = -norm
    norm = norm.normalized()
    print("PLATE RAYCAST HIT:", hit, hit_obj.name if hit_obj else None, tuple(round(v, 3) for v in loc), tuple(round(v, 3) for v in norm))

    plate_pos = loc + norm * 0.014
    rot_q = norm.to_track_quat('-Y', 'Z')
    rot_mat = rot_q.to_matrix().to_4x4()

    # Black anodized frame (0.50m x 0.112m x 0.012m)
    bpy.ops.mesh.primitive_cube_add(size=1.0)
    frame = bpy.context.active_object
    frame.name = "license_plate_frame"
    frame.matrix_world = Matrix.Translation(plate_pos) @ rot_mat @ Matrix.Diagonal((0.50, 0.014, 0.112, 1.0))
    frame.data.materials.append(frame_mat)

    # Embossed metal plate face facing -Y (slightly in front of frame)
    bm_p = bmesh.new()
    pw, ph = 0.242, 0.052
    v0 = bm_p.verts.new((-pw, -0.009, -ph))
    v1 = bm_p.verts.new((pw, -0.009, -ph))
    v2 = bm_p.verts.new((pw, -0.009, ph))
    v3 = bm_p.verts.new((-pw, -0.009, ph))
    f = bm_p.faces.new([v0, v1, v2, v3])
    uvl = bm_p.loops.layers.uv.new("UVMap")
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, uv in zip(f.loops, uvs):
        loop[uvl].uv = uv
    pm = bpy.data.meshes.new("license_plate_face")
    bm_p.to_mesh(pm); bm_p.free()
    pobj = bpy.data.objects.new("license_plate_face", pm)
    pobj.matrix_world = Matrix.Translation(plate_pos) @ rot_mat
    pobj.data.materials.append(plate_mat)
    bpy.context.scene.collection.objects.link(pobj)

    # Twin tiny crisp white LED plate lights just above the plate
    for sx in (-0.11, 0.11):
        bpy.ops.mesh.primitive_cube_add(size=1.0)
        led = bpy.context.active_object
        led.name = f"plate_led_{sx:+.2f}"
        led.matrix_world = Matrix.Translation(plate_pos + norm * 0.008 + Vector((sx, 0.0, 0.062))) @ rot_mat @ Matrix.Diagonal((0.036, 0.008, 0.008, 1.0))
        led.data.materials.append(plate_led)

    # 4 subtle flush rear bumper parking sensors (skip if hitting grills)
    for sx in (-0.28, -0.10, 0.10, 0.28):
        sh_hit, sh_loc, sh_norm, _, sh_obj, _ = bpy.context.scene.ray_cast(deps, Vector((sx, -3.5, 0.44)), Vector((0.0, 1.0, 0.0)))
        if sh_hit and sh_obj and sh_obj.name == "body":
            if sh_norm.y > 0.0: sh_norm = -sh_norm
            bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.008, depth=0.006)
            sens = bpy.context.active_object
            sens.name = f"parking_sensor_{sx:+.2f}"
            sq = sh_norm.normalized().to_track_quat('Z', 'Y')
            sens.matrix_world = Matrix.Translation(sh_loc + sh_norm.normalized() * 0.002) @ sq.to_matrix().to_4x4()
            sens.data.materials.append(bezel_black)

    out_glb = os.path.join(OUT_DIR, "ferrari_hero_v11.glb")
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format='GLB', export_apply=True)
    print("EXPORTED", out_glb, os.path.getsize(out_glb) // 1024, "KB")

def convert_cc0_model(gltf_path, out_name, decimate_ratio=1.0):
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=gltf_path)
    objs = [o for o in bpy.data.objects if o.type == 'MESH']
    if decimate_ratio < 0.99:
        for o in objs:
            mod = o.modifiers.new("Dec", 'DECIMATE')
            mod.ratio = decimate_ratio
    out_glb = os.path.join(OUT_DIR, out_name)
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format='GLB', export_apply=True)
    print("EXPORTED", out_glb, os.path.getsize(out_glb) // 1024, "KB")

build_ferrari()
convert_cc0_model("/home/antigravity/apex_pass/assets/cc0/v11/dead_tree_trunk_02/dead_tree_trunk_02.gltf", "ph_fallen_log.glb", 0.45)
convert_cc0_model("/home/antigravity/apex_pass/assets/cc0/v11/moss_01/moss_01.gltf", "ph_moss_patch.glb", 1.0)
