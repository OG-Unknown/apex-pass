"""
Apex Pass — Chevrolet Corvette C8 Widebody GT3 Edition — CONCOURS SHOWROOM BUILD
Base Model: "Harlow's Chevrolet Corvette Stingray (NFS Unbound)" (160,752 tris, 37 textures, 39 materials)

Custom photo-matched spec:
  - Strips stray Icosphere wrapper & scales cleanly to 4.630m length (+Y forward, -Z Godot, Z=0.000 ground)
  - Replaces black-and-white Guizio doodle wrap w/ liquid-wet Arctic White Pearl tri-coat clearcoat
  - Projects razor-sharp Electric/Navy Blue tapered Hood Stinger Stripe + Twin Edge-Red Rear Hash Stripes
    via outward BVHTree raycasting directly onto the sculpted C8 bodywork
  - Gloss piano-black / wet 2x2 carbon GT3 wing, splitter rods, dive-plane canards, skirts & diffuser
  - Edge Red 6-piston Brembo calipers (fixed to chassis!) behind deep-dish gloss-black forged wheels w/
    chrome beadlock rivets & cross-drilled forged brake discs
  - Crystal-clear headlight optics, ruby boomerang taillights, burnt-titanium quad exhausts & smoked glass
  - Custom high-contrast raised APEX • C8 license plate
  - Rigs Wheel_FL, Wheel_FR, Wheel_RL, Wheel_RR Empty axle pivots via exact vertex recentering
  - Exports Hero GLB (~161k tris) + optimized Mobile LOD GLB (~95k tris)
  - Renders 9 editorial 1280x720 Cycles AgX showroom & macro photographs
"""
import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = r"D:\apex-pass-main\apex-pass-main"
SRC_GLB = os.path.join(ROOT, "assets", "models_corvette", "source", "corvette_c8_nfs_base.glb")
OUT_HERO = os.path.join(ROOT, "assets", "models_corvette")
OUT_BLEND = os.path.join(OUT_HERO, "source")
OUT_MOB = os.path.join(ROOT, "assets", "models_mobile")
OUT_REND = r"C:\Users\DELL\.gemini\antigravity\brain\2dd7fa6d-c812-4ccb-96b5-18c51182cb83"
for d in (OUT_HERO, OUT_BLEND, OUT_MOB, OUT_REND):
    os.makedirs(d, exist_ok=True)

SKIP_RENDER = "--no-render" in sys.argv
TARGET_LEN = 4.680   # Exact Corvette C8 Z06 / E-Ray widebody length (m)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def unlink_input(mat, input_name):
    if not mat or not mat.use_nodes:
        return None
    b = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if not b:
        return None
    inp = b.inputs.get(input_name)
    if inp and inp.is_linked:
        for lk in list(inp.links):
            mat.node_tree.links.remove(lk)
    return b


def set_bsdf(mat, base=None, met=None, rough=None, coat=None, coat_r=None, spec=None,
             alpha=None, em_str=None, em_col=None, force_unlink_base=False,
             force_unlink_mr=False, force_unlink_alpha=False, cull_off=False):
    if not mat or not mat.use_nodes:
        return
    b = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if not b:
        return
    if force_unlink_base:
        unlink_input(mat, "Base Color")
    if force_unlink_mr:
        unlink_input(mat, "Metallic"); unlink_input(mat, "Roughness")
    if force_unlink_alpha:
        unlink_input(mat, "Alpha")
    if base is not None and not b.inputs["Base Color"].is_linked:
        b.inputs["Base Color"].default_value = (*base, 1.0)
    if met is not None and not b.inputs["Metallic"].is_linked:
        b.inputs["Metallic"].default_value = met
    if rough is not None and not b.inputs["Roughness"].is_linked:
        b.inputs["Roughness"].default_value = rough
    if spec is not None and "Specular IOR Level" in b.inputs:
        b.inputs["Specular IOR Level"].default_value = spec
    if coat is not None and "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = coat
    if coat_r is not None and "Coat Roughness" in b.inputs:
        b.inputs["Coat Roughness"].default_value = coat_r
    if alpha is not None and not b.inputs["Alpha"].is_linked:
        b.inputs["Alpha"].default_value = alpha
    if em_col is not None and not b.inputs["Emission Color"].is_linked:
        b.inputs["Emission Color"].default_value = (*em_col, 1.0)
    if em_str is not None and "Emission Strength" in b.inputs:
        b.inputs["Emission Strength"].default_value = em_str
    if cull_off:
        mat.use_backface_culling = False


def make_mat(name, base, met=0.0, rough=0.1, coat=1.0, coat_r=0.008, spec=0.95):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    set_bsdf(m, base=base, met=met, rough=rough, coat=coat, coat_r=coat_r, spec=spec)
    return m


def upgrade_all_materials():
    """Photo-match every NFS Unbound C8 material to Arctic White Pearl / Carbon / Edge Red / Tension Blue."""
    for m in bpy.data.materials:
        n = m.name
        if n in ("Main_Decal", "Second_Decal"):
            # Rich liquid Ceramic Matrix Gray Metallic clearcoat (sculpts every crease without blowing out!)
            set_bsdf(m, base=(0.74, 0.77, 0.81), met=0.58, rough=0.072,
                     coat=1.0, coat_r=0.006, spec=0.98,
                     force_unlink_base=True, force_unlink_mr=True)
        elif n == "wing_paint":
            # Aggressive gloss obsidian carbon-black dorsal shark fin matching GT3 rear wing
            set_bsdf(m, base=(0.010, 0.011, 0.014), met=0.18, rough=0.15,
                     coat=0.96, coat_r=0.012, spec=0.94, force_unlink_base=True)
        elif n in ("Carbon", "int_Carbon"):
            # Wet liquid 2x2 twill carbon fiber aero (splitter, canards, skirts, diffuser, endplates!)
            set_bsdf(m, met=0.34, rough=0.12, coat=1.0, coat_r=0.008, spec=0.96)
        elif n == "caliper_color":
            # Signature Chevrolet Edge Red 6-piston Brembo brake calipers!
            set_bsdf(m, base=(0.72, 0.014, 0.016), met=0.58, rough=0.16,
                     coat=1.0, coat_r=0.015, spec=0.98,
                     force_unlink_base=True, force_unlink_mr=True)
        elif "CalliperBadge" in n or "CallipersCalliperBa" in n:
            set_bsdf(m, met=0.75, rough=0.20, coat=0.9, coat_r=0.02)
        elif "CalliperGl" in n or "CallipersCalliperGl" in n:
            set_bsdf(m, met=0.68, rough=0.22, coat=0.95, coat_r=0.02)
        elif n == "rimFL_1SG1":
            # Gloss obsidian inner barrel
            set_bsdf(m, base=(0.010, 0.011, 0.013), met=0.90, rough=0.10, coat=0.95, coat_r=0.02)
        elif n == "rimFL_1SG3":
            # Deep satin/gloss forged black spokes matching user's photo!
            set_bsdf(m, base=(0.016, 0.017, 0.020), met=0.88, rough=0.20, coat=0.88, coat_r=0.03)
        elif n == "rimFL_1SG7":
            # Mirror-chrome beadlock lip rivets & center emblem ring
            set_bsdf(m, met=1.0, rough=0.05, coat=0.8, coat_r=0.01)
        elif "TireBlur" in n:
            # Velvety satin-matte Michelin Pilot Sport Cup 2 R rubber (zero wet plastic glare!)
            set_bsdf(m, met=0.0, rough=0.72, coat=0.0, spec=0.28, force_unlink_mr=True)
        elif "BrakeDisc" in n:
            # Forged cross-drilled carbon-ceramic/steel rotor
            set_bsdf(m, met=0.86, rough=0.26, coat=0.25, coat_r=0.12)
        elif n in ("windows", "Int_glass"):
            # Deep liquid smoked obsidian limousine glass (unlink noisy texture!)
            set_bsdf(m, base=(0.008, 0.014, 0.020), met=0.10, rough=0.012,
                     coat=0.96, coat_r=0.005, spec=0.92, alpha=0.40,
                     force_unlink_base=True, force_unlink_alpha=True, cull_off=True)
        elif n == "glass_surr":
            set_bsdf(m, base=(0.010, 0.012, 0.015), met=0.18, rough=0.06,
                     coat=1.0, coat_r=0.010, force_unlink_base=True)
        elif n == "Light_glass":
            # Crystal-clear headlight polycarbonate cover
            set_bsdf(m, base=(0.04, 0.055, 0.070), met=0.06, rough=0.008,
                     coat=1.0, coat_r=0.004, spec=0.98, alpha=0.14,
                     force_unlink_alpha=True, cull_off=True)
        elif n == "red_glas":
            # Deep optical ruby taillight acrylic
            set_bsdf(m, base=(0.74, 0.008, 0.010), met=0.12, rough=0.010,
                     coat=1.0, coat_r=0.004, spec=0.96, alpha=0.38,
                     force_unlink_alpha=True, cull_off=True)
        elif n == "orange_glass":
            set_bsdf(m, base=(0.76, 0.22, 0.01), met=0.08, rough=0.012,
                     coat=1.0, coat_r=0.006, alpha=0.34, force_unlink_alpha=True, cull_off=True)
        elif n == "Light":
            # Bright glowing C8 blade DRLs, projector LEDs & ruby boomerang taillights
            set_bsdf(m, met=0.60, rough=0.04, coat=1.0, coat_r=0.006, em_str=5.8)
        elif n in ("CarP_Trim", "trim_plas_S", "Plas_S"):
            set_bsdf(m, base=(0.010, 0.012, 0.015), met=0.22, rough=0.075, coat=1.0, coat_r=0.012)
        elif n in ("Plast_R", "chassis"):
            set_bsdf(m, base=(0.016, 0.018, 0.022), met=0.14, rough=0.62, coat=0.08, force_unlink_base=True)
        elif n in ("Alum_R", "AlumB_R", "niquel", "chrome_B_S"):
            # Unified dark anodized gunmetal/titanium for clean rear crash bar & hardware
            set_bsdf(m, base=(0.065, 0.072, 0.082), met=0.88, rough=0.28, coat=0.45, coat_r=0.05, force_unlink_base=True)
        elif n in ("grilla_c", "grilleB"):
            set_bsdf(m, met=0.72, rough=0.26, coat=0.65, coat_r=0.04, cull_off=True)
        elif n in ("Badges", "Chorme_S"):
            set_bsdf(m, met=0.96, rough=0.05, coat=1.0, coat_r=0.01)
        elif n == "mirror":
            set_bsdf(m, base=(0.96, 0.97, 0.99), met=1.0, rough=0.01, coat=1.0)
        elif n == "NFSphong6SG1":
            # Mirror-chrome / titanium quad exhaust lip
            set_bsdf(m, met=1.0, rough=0.06, coat=0.75, coat_r=0.015)
        elif n == "NFSphong7SG1":
            # Subtle heat-blued burnt titanium exhaust weld ring!
            set_bsdf(m, base=(0.24, 0.28, 0.56), met=1.0, rough=0.14, coat=0.85, coat_r=0.025)
        elif n == "Interior":
            # Keep detailed buttons/screens intact while softening leather sheen & avoiding blown-out cabin glow
            set_bsdf(m, met=0.12, rough=0.42, coat=0.14, coat_r=0.24, em_str=1.35)
        elif n == "plate":
            # Crisp satin white backing (paired with raised APEX • C8 chrome text!)
            set_bsdf(m, base=(0.90, 0.91, 0.93), met=0.16, rough=0.22, coat=0.65, coat_r=0.04)


def build_body_bvh(obj_list):
    bm = bmesh.new()
    deps = bpy.context.evaluated_depsgraph_get()
    for o in obj_list:
        ev = o.evaluated_get(deps); me = ev.to_mesh()
        b_tmp = bmesh.new(); b_tmp.from_mesh(me); b_tmp.transform(o.matrix_world)
        # Copy into combined bmesh
        vmap = {}
        for v in b_tmp.verts:
            vmap[v.index] = bm.verts.new(v.co)
        for f in b_tmp.faces:
            try:
                bm.faces.new([vmap[v.index] for v in f.verts])
            except Exception:
                pass
        b_tmp.free(); ev.to_mesh_clear()
    bm.normal_update()
    bvh = BVHTree.FromBMesh(bm)
    bm.free()
    return bvh


def project_decal_strip(name, bvh, grid_origins, ray_dir, offset, mat):
    d = Vector(ray_dir).normalized()
    nr = len(grid_origins); nc = len(grid_origins[0])
    verts = []; faces = []
    valid = []
    for r in range(nr):
        vrow = []
        for c in range(nc):
            loc, nrm, _, _ = bvh.ray_cast(Vector(grid_origins[r][c]), d, 2.0)
            if loc is not None:
                if nrm.dot(-d) < 0.0:
                    nrm = -nrm
                idx = len(verts)
                verts.append(tuple(loc + nrm * offset))
                vrow.append(idx)
            else:
                vrow.append(-1)
        valid.append(vrow)
    for r in range(nr - 1):
        for c in range(nc - 1):
            a, b, dd, e = valid[r][c], valid[r][c + 1], valid[r + 1][c], valid[r + 1][c + 1]
            if min(a, b, dd, e) >= 0:
                faces.append((a, b, e, dd))
    if not faces:
        return None
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    obj = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    for p in obj.data.polygons: p.use_smooth = True
    return obj


def apply_carbon_mirrors_and_ruby_taillights(mesh_objs):
    """Dedicated fiery ruby-red rear taillight emission (keeps mirrors clean body-colored Arctic White)."""
    lt = bpy.data.objects.get("NFS:car_chevrolet_corvettec8_2020_taillights_seta_mesh_lod0_M_LBucket_Max_Light_0")
    mat_light = bpy.data.materials.get("Light")
    if lt and mat_light and mat_light.use_nodes:
        # Duplicate Light -> C8_Taillight_RubyLED with ruby-tinted copy of emission texture (glTF native!)
        mat_ruby = bpy.data.materials.get("C8_Taillight_RubyLED") or mat_light.copy()
        mat_ruby.name = "C8_Taillight_RubyLED"
        b = next((n for n in mat_ruby.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if b:
            em_inp = b.inputs["Emission Color"]
            if em_inp.is_linked and em_inp.links[0].from_node.type == "TEX_IMAGE":
                tex_node = em_inp.links[0].from_node
                src_img = tex_node.image
                if src_img:
                    ruby_img = src_img.copy()
                    ruby_img.name = f"{src_img.name}_ruby_tail"
                    ruby_path = os.path.join(OUT_BLEND, "corvette_c8_taillight_ruby.png")
                    px = list(ruby_img.pixels)
                    for i in range(0, len(px), 4):
                        r, g, bl = px[i], px[i + 1], px[i + 2]
                        lum = max(r, g, bl)
                        # Preserve dark housing black; light up glowing blades blazing ruby-red!
                        if lum > 0.08:
                            px[i] = min(1.0, lum * 1.35)
                            px[i + 1] = lum * 0.022
                            px[i + 2] = lum * 0.012
                    ruby_img.pixels[:] = px
                    ruby_img.filepath_raw = ruby_path
                    ruby_img.file_format = "PNG"
                    ruby_img.save()
                    # Reload from saved PNG so packed bytes are 100% the ruby-tinted pixels!
                    ruby_saved = bpy.data.images.load(ruby_path, check_existing=False)
                    ruby_saved.name = "corvette_c8_taillight_ruby.png"
                    ruby_saved.pack()
                    tex_node.image = ruby_saved
            if "Emission Strength" in b.inputs:
                b.inputs["Emission Strength"].default_value = 9.5
            # Deepen ruby lens/bucket sheen
            if b.inputs["Base Color"].is_linked:
                for lk in list(b.inputs["Base Color"].links):
                    mat_ruby.node_tree.links.remove(lk)
            b.inputs["Base Color"].default_value = (0.18, 0.008, 0.010, 1.0)
            b.inputs["Metallic"].default_value = 0.65
            b.inputs["Roughness"].default_value = 0.04
            if "Coat Weight" in b.inputs:
                b.inputs["Coat Weight"].default_value = 1.0
                b.inputs["Coat Roughness"].default_value = 0.005
        if len(lt.data.materials) < 2:
            lt.data.materials.append(mat_ruby)
        else:
            lt.data.materials[1] = mat_ruby
        rear_count = 0
        for p in lt.data.polygons:
            if (lt.matrix_world @ p.center).y < -1.2:
                p.material_index = 1
                rear_count += 1
        print(f"RUBY TAILLIGHTS: assigned {rear_count} rear LED polygons -> C8_Taillight_RubyLED")


def add_photo_matched_liveries_and_plate(mesh_objs):
    """Add exact blue hood stinger stripe, twin red rear hash marks & APEX • C8 plate!"""
    paint_objs = [o for o in mesh_objs if not o.name.startswith("C8_") and not o.name.startswith("mirrors:")
                  and any(m.name in ("Main_Decal", "Second_Decal") for m in o.data.materials if m)]
    bvh = build_body_bvh(paint_objs)

    mat_blue = make_mat("C8_Stripe_StingerBlue", (0.012, 0.068, 0.28), met=0.72, rough=0.065, coat=1.0, coat_r=0.006)
    mat_red = make_mat("C8_Stripe_EdgeRed", (0.76, 0.016, 0.020), met=0.38, rough=0.072, coat=1.0, coat_r=0.007)
    mat_txt = make_mat("C8_Plate_TextDark", (0.015, 0.018, 0.024), met=0.45, rough=0.18, coat=0.8)

    # 1. Signature tapered Navy/Electric Blue Hood Stinger Stripe (windshield cowl y=1.21 -> nose badge y=2.07!)
    hood_grid = []
    nr_s, nc_s = 40, 17
    for r in range(nr_s):
        fr = r / (nr_s - 1)   # 0 = rear cowl, 1 = front nose just behind emblem
        y = 1.215 + fr * 0.845
        # Sleek tapered stinger stripe matching the user's photo (0.245m half-width -> 0.056m point)
        hw = 0.245 * (1.0 - 0.77 * (fr ** 1.38))
        hood_grid.append([(-hw + (c / (nc_s - 1)) * (2.0 * hw), y, 1.80) for c in range(nc_s)])
    project_decal_strip("C8_HoodStinger_Blue", bvh, hood_grid, (0, 0, -1), 0.0032, mat_blue)

    # 2. Twin bold angled Edge-Red Rear Quarter Fender Hash Stripes wrapping cleanly over the haunch crown!
    for s in (-1.0, 1.0):
        for idx, y_front in enumerate((-1.21, -1.36)):
            hg = []
            nr_h, nc_h = 22, 10
            for r in range(nr_h):
                fr = r / (nr_h - 1)   # 0 = upper inner shoulder crown -> 1 = lower outer arch edge
                ax = 0.725 + fr * 0.228
                row = []
                for c in range(nc_h):
                    fc = c / (nc_h - 1)
                    # Crisp wide parallel diagonal slash sweeping backward down the haunch
                    y = y_front - fr * 0.145 - fc * 0.082
                    row.append((s * ax, y, 1.65))
                hg.append(row if s > 0 else list(reversed(row)))
            project_decal_strip(f"C8_RearHash_Red_{s:+.0f}_{idx}", bvh, hg, (0, 0, -1), 0.0034, mat_red)

    # 3. Crisp raised "APEX • C8" lettering on rear plate!
    pl_obj = next((o for o in mesh_objs if any(m.name == "plate" for m in o.data.materials if m)), None)
    if pl_obj:
        pts = [pl_obj.matrix_world @ v.co for v in pl_obj.data.vertices]
        avg = sum(pts, Vector()) / len(pts)
        bpy.ops.object.text_add(location=(avg.x, avg.y - 0.008, avg.z), rotation=(math.pi * 0.5, 0.0, 0.0))
        ptxt = bpy.context.active_object; ptxt.name = "C8_Plate_Text"
        ptxt.data.body = "APEX • C8"; ptxt.data.align_x = "CENTER"; ptxt.data.align_y = "CENTER"
        ptxt.data.size = 0.056; ptxt.data.space_character = 1.12; ptxt.data.extrude = 0.003
        bpy.ops.object.select_all(action="DESELECT"); ptxt.select_set(True)
        bpy.context.view_layer.objects.active = ptxt; bpy.ops.object.convert(target="MESH")
        ptxt.data.materials.append(mat_txt)


def import_normalize_and_rig():
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=SRC_GLB)

    for o in list(bpy.data.objects):
        if (o.type == "MESH" and (o.name == "Icosphere" or "sphere" in o.name.lower())) or o.type in ("LIGHT", "CAMERA"):
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.context.view_layer.update()

    mn = Vector((1e9, 1e9, 1e9)); mx = Vector((-1e9, -1e9, -1e9))
    for o in bpy.data.objects:
        if o.type != "MESH": continue
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            for i in range(3): mn[i] = min(mn[i], p[i]); mx[i] = max(mx[i], p[i])
    sz = mx - mn
    sc = TARGET_LEN / max(1e-5, max(sz.x, sz.y))

    # Scale, orient +Y forward (-Z Godot, matches all 5 cars!), ground Z=0.000
    root = bpy.data.objects.new("_NormRoot", None)
    bpy.context.collection.objects.link(root)
    for o in list(bpy.data.objects):
        if o.parent is None and o != root: o.parent = root
    root.scale = (sc, sc, sc)
    root.rotation_euler = (0.0, 0.0, math.pi)
    bpy.context.view_layer.update()

    mn2 = Vector((1e9, 1e9, 1e9)); mx2 = Vector((-1e9, -1e9, -1e9))
    for o in bpy.data.objects:
        if o.type != "MESH": continue
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            for i in range(3): mn2[i] = min(mn2[i], p[i]); mx2[i] = max(mx2[i], p[i])
    root.location = (-(mn2.x + mx2.x) * 0.5, -(mn2.y + mx2.y) * 0.5, -mn2.z)
    bpy.context.view_layer.update()

    mesh_objs = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in mesh_objs:
        mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
    for o in list(bpy.data.objects):
        if o.type == "EMPTY": bpy.data.objects.remove(o, do_unlink=True)

    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs: o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.context.view_layer.update()

    # Rig Wheel_FL / FR / RL / RR Empty axle pivots (group rim + tire + brake disc per corner!)
    # Calipers (polySurface515/538/561/586/611..614) stay FIXED on chassis!
    corners = {"FL": [], "FR": [], "RL": [], "RR": []}
    for o in mesh_objs:
        if any(k in o.name for k in ("TireBlur", "BrakeDisc", "rim:FL 1", "FL 1_rim", "FL 2_rim")):
            pts = [o.matrix_world @ v.co for v in o.data.vertices]
            avg = sum(pts, Vector()) / len(pts)
            key = ("F" if avg.y > 0 else "R") + ("R" if avg.x > 0 else "L")
            corners[key].append(o)

    for key, objs in corners.items():
        tire_obj = next((o for o in objs if "TireBlur" in o.name), objs[0])
        pts = [tire_obj.matrix_world @ v.co for v in tire_obj.data.vertices]
        piv_pos = sum(pts, Vector()) / len(pts)
        piv = bpy.data.objects.new(f"Wheel_{key}", None)
        bpy.context.collection.objects.link(piv)
        piv.location = piv_pos
        for o in objs:
            for v in o.data.vertices:
                v.co -= piv_pos
            o.data.update()
            o.location = (0.0, 0.0, 0.0)
            o.parent = piv
        print(f"RIGGED Wheel_{key}: {len(objs)} parts @ ({piv_pos.x:+.3f},{piv_pos.y:+.3f},{piv_pos.z:+.3f})")

    upgrade_all_materials()
    apply_carbon_mirrors_and_ruby_taillights(mesh_objs)
    add_photo_matched_liveries_and_plate(mesh_objs)

    # Smooth bodywork
    for o in mesh_objs:
        if any(k in o.name for k in ("Main_Decal", "Second_Decal", "Carbon", "wing_paint", "Light_glass", "windows")):
            for p in o.data.polygons: p.use_smooth = True

    mn = Vector((1e9, 1e9, 1e9)); mx = Vector((-1e9, -1e9, -1e9)); tris = 0
    for o in bpy.data.objects:
        if o.type != "MESH": continue
        o.data.calc_loop_triangles(); tris += len(o.data.loop_triangles)
        for c in o.bound_box:
            p = o.matrix_world @ Vector(c)
            for i in range(3): mn[i] = min(mn[i], p[i]); mx[i] = max(mx[i], p[i])
    sz = mx - mn
    print(f"CORVETTE C8 SHOWROOM FINAL: ({sz.x:.3f}m W x {sz.y:.3f}m L x {sz.z:.3f}m H) minZ={mn.z:.4f} | TRIS={tris:,}")

    blend_path = os.path.join(OUT_BLEND, "corvette_c8_hero.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"SAVED MASTER BLEND -> {blend_path}")


def setup_studio_and_render():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"
    scene.cycles.samples = 40; scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.020; scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280; scene.render.resolution_y = 720
    scene.view_settings.view_transform = "AgX"
    try: scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception: pass

    # Dark moody graphite studio cyclorama so Arctic White Pearl pops like diamonds!
    bpy.ops.mesh.primitive_plane_add(size=44.0, location=(0.0, 0.0, 0.0))
    fl = bpy.context.active_object; fl.name = "_Floor"
    fm = bpy.data.materials.new("_FloorMat"); fm.use_nodes = True
    fb = fm.node_tree.nodes["Principled BSDF"]
    fb.inputs["Base Color"].default_value = (0.036, 0.039, 0.045, 1.0)
    fb.inputs["Metallic"].default_value = 0.18; fb.inputs["Roughness"].default_value = 0.24
    if "Coat Weight" in fb.inputs: fb.inputs["Coat Weight"].default_value = 0.44; fb.inputs["Coat Roughness"].default_value = 0.08
    fl.data.materials.append(fm)

    w = bpy.data.worlds.new("_W"); scene.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.055, 0.062, 0.075, 1.0)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.85

    studio = [fl]
    for nm, loc, rot, sx, sy, en, col in [
        ("KeyStrip",   (3.8, 4.4, 4.8),    (math.radians(40), 0, math.radians(142)), 7.2, 2.2, 920.0, (1.0, 0.99, 0.97)),
        ("TopBank",    (0.0, 0.2, 5.4),    (0.0, 0.0, 0.0),                          8.6, 1.8, 520.0, (0.97, 0.985, 1.0)),
        ("FrontLow",   (0.0, 6.2, 1.35),   (math.radians(78), 0, math.radians(180)), 5.4, 1.4, 280.0, (0.98, 0.99, 1.0)),
        ("RimRearL",   (-4.2, -5.0, 3.0),  (math.radians(52), 0, math.radians(-36)), 6.2, 1.8, 680.0, (0.95, 0.975, 1.0)),
        ("SideRibbon", (-5.6, 0.3, 1.75),  (math.radians(82), 0, math.radians(-88)), 6.8, 1.4, 340.0, (0.98, 0.99, 1.0)),
    ]:
        ld = bpy.data.lights.new(nm, "AREA"); ld.shape = "RECTANGLE"; ld.size = sx; ld.size_y = sy; ld.energy = en; ld.color = col
        lo = bpy.data.objects.new(nm, ld); bpy.context.collection.objects.link(lo)
        lo.location = loc; lo.rotation_euler = rot; studio.append(lo)

    cd = bpy.data.cameras.new("_Cam"); cam = bpy.data.objects.new("_Cam", cd)
    bpy.context.collection.objects.link(cam); scene.camera = cam; studio.append(cam)

    wf = bpy.data.objects.get("Wheel_FL")
    wfx, wfy, wfz = tuple(wf.location) if wf else (-0.84, 1.19, 0.32)

    shots = [
        ("c8_front3q.png",        (-4.05, 4.15, 1.08),  (0.0, 0.12, 0.50),    46.0, None),
        ("c8_rear3q.png",         (-4.15, -4.35, 1.18), (0.0, -0.15, 0.56),   45.0, None),
        ("c8_side_ortho.png",     (-6.6, 0.0, 0.62),    (0.0, 0.0, 0.58),     50.0, 5.25),
        ("c8_front.png",          (0.0, 5.25, 0.62),    (0.0, 1.0, 0.46),     52.0, None),
        ("c8_rear.png",           (0.0, -5.35, 0.72),   (0.0, -1.0, 0.54),    52.0, None),
        ("c8_headlight_macro.png",(-1.45, 2.75, 0.90),  (-0.42, 1.55, 0.56),  56.0, None),
        ("c8_tail_macro.png",     (-1.45, -3.55, 0.76), (-0.15, -2.05, 0.52), 54.0, None),
        ("c8_wheel_macro.png",    (wfx - 1.15, wfy, wfz + 0.02), (wfx, wfy, wfz), 68.0, None),
    ]
    for fn, pos, tgt, lens, oscl in shots:
        cam.location = Vector(pos)
        cam.rotation_euler = (Vector(tgt) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        if oscl is not None:
            cd.type = "ORTHO"; cd.ortho_scale = oscl
        else:
            cd.type = "PERSP"; cd.lens = lens
        scene.render.filepath = os.path.join(OUT_REND, fn)
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED {fn}")

    for so in studio: bpy.data.objects.remove(so, do_unlink=True)


def export_glb(path):
    bpy.ops.object.select_all(action="DESELECT")
    objs = [o for o in bpy.data.objects if o.type in ("MESH", "EMPTY") and not o.name.startswith("_")]
    for o in objs: o.select_set(True)
    tris = 0
    for o in objs:
        if o.type == "MESH":
            o.data.calc_loop_triangles(); tris += len(o.data.loop_triangles)
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True,
        export_yup=True, export_apply=True, export_texcoords=True,
        export_normals=True, export_materials="EXPORT",
    )
    print(f"EXPORTED {path} | tris={tris:,} | size_kb={os.path.getsize(path)//1024}")


def export_mobile_lod(path):
    for o in bpy.data.objects:
        if o.type != "MESH": continue
        o.data.calc_loop_triangles(); nt = len(o.data.loop_triangles)
        if nt < 2000: continue
        ratio = 0.45 if "Interior" in o.name or "Carbon" in o.name else 0.62
        mod = o.modifiers.new("Decimate", "DECIMATE"); mod.ratio = ratio
        bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier=mod.name)
    export_glb(path)


if __name__ == "__main__":
    import_normalize_and_rig()
    if not SKIP_RENDER:
        setup_studio_and_render()
    export_glb(os.path.join(OUT_HERO, "corvette_c8_hero.glb"))
    bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT_BLEND, "corvette_c8_hero.blend"))
    export_mobile_lod(os.path.join(OUT_MOB, "corvette_c8_mobile_lod.glb"))
