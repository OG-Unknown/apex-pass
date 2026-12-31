extends Node3D

## Apex Pass V15 — Complete ~4.07 km Closed Circuit ("Serpent's Clover") + 3-Lap Race
## - Hyper-real 2-layer ridged multifractal North Cascades massifs with tri-planar rock normals,
##   scree gullies, snow couloirs, golden-sun/blue-shadow snow, and continuous valley basin floor
## - Closed non-intersecting 4.07 km spline loop (min self-clearance ~93m, max grade ~7.0%)
##   with banking, wet checkered Start/Finish line, alpine steel truss gantry, corner chevrons,
##   solid mossy left granite curb + amber guide posts, sunken dark creek, and closed 3D right rail
## - Fast 2D spatial hash ensuring ZERO trees/boulders ever overlap neighboring track lobes!
## - Playable 3-lap race controller with sector checkpoints, best-lap timer, HUD & minimap
## - Dual quality preset (`--mobile` CLI flag): Ultra Forward+ Vulkan vs 4 GB RAM Mobile GL Compatibility
##   (full-detail car body normals + LEDs/grills/plate + near-identical wet puddle reflections!)

const ROAD_WIDTH := 9.8
const TOTAL_LAPS := 3
const SAMPLE_N := 1024

@export var mobile_4gb_mode := false
@export var active_car := "porsche"  # "porsche" (Racing Yellow 911 Carrera 4S) or "ferrari" (458 Spider)

var loop_pts: Array[Vector3] = []
var loop_tan: Array[Vector3] = []
var loop_right: Array[Vector3] = []
var loop_up: Array[Vector3] = []
var loop_bank: Array[float] = []
var loop_curv: Array[float] = []
var loop_s: Array[float] = []
var total_len := 4070.0
var road_grid: Dictionary = {}  # 2D spatial hash (16m cells) for fast zero-overlap prop culling

var car_root: Node3D
var car_tilt_pivot: Node3D
var car_body: Node3D
var road_mat: ShaderMaterial
var mirror_vp_node: SubViewport
var mirror_cam: Camera3D
var hud: CanvasLayer
var touch_controls: CanvasLayer
var drift_fx: Node3D
var env_sun_dir := Vector3(0.46, 0.24, -0.85).normalized()

var cameras: Array[Camera3D] = []
var aerial_cam: Camera3D
var cam_world_positions: Array[Vector3] = []
var active_cam_idx := 0

var car_s := 18.0
var car_lat := 1.48
var car_speed := 0.0
var car_vel_lat := 0.0
var car_drift_angle := 0.0
var car_yaw_rate := 0.0
var car_body_roll := 0.0
var car_body_pitch := 0.0
var car_slip := 0.0
var car_steer_angle := 0.0
var car_gear := 1
var car_shift_timer := 0.0
var car_wheel_spin := 0.0
var car_wheel_nodes: Dictionary = {}
var auto_gas_enabled := false
var show_touch_controls := false
var demo_physics_mode := false
var cur_lap := 1
var lap_timer := 0.0
var best_lap := 0.0
var race_finished := false
var next_sector := 1
var rng := RandomNumberGenerator.new()

const CAM_CONFIGS := [
	{"local_pos": Vector3(1.65, 1.42, 5.55), "look_local": Vector3(0.38, 0.85, -18.0), "fov": 45.0},
	{"local_pos": Vector3(-1.35, 0.96, 4.05), "look_local": Vector3(0.0, 0.62, 1.6), "fov": 36.0},
	{"local_pos": Vector3(-2.90, 1.08, -4.75), "look_local": Vector3(0.0, 0.62, 0.25), "fov": 41.0},
	{"local_pos": Vector3(2.5, 4.2, 11.8), "look_local": Vector3(0.8, 1.3, -18.0), "fov": 48.0},
	{"local_pos": Vector3(2.25, 0.58, 4.45), "look_local": Vector3(0.45, 0.42, 0.20), "fov": 36.0},
	{"local_pos": Vector3(-3.80, 1.85, 9.20), "look_local": Vector3(-6.80, 0.25, -14.00), "fov": 46.0},
]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--mobile":
			mobile_4gb_mode = true
		elif a == "--show-controls":
			show_touch_controls = true
		elif a == "--car=ferrari":
			active_car = "ferrari"
		elif a == "--car=porsche":
			active_car = "porsche"
		elif a == "--car=superbird":
			active_car = "superbird"
		elif a == "--car=m4":
			active_car = "m4"
		elif a == "--car=db12":
			active_car = "db12"
		elif a == "--car=corvette":
			active_car = "corvette"
		elif a == "--car=sc18":
			active_car = "sc18"
	if mobile_4gb_mode or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
		show_touch_controls = true
	print("APEX_PASS_V18_MODE: ", "MOBILE_4GB (GL Compatibility / Planar Mirror)" if mobile_4gb_mode else "ULTRA (Forward+ Vulkan / Planar Mirror)", " | CAR: ", active_car.to_upper())
	rng.seed = 20261231
	_build_closed_loop()
	_setup_environment()
	_build_valley_basin()
	_build_alpine_massifs()
	_build_road()
	_build_terrain()
	_build_left_stone_curb()
	_build_roadside_stream()
	_build_guardrail()
	_build_start_finish_gantry()
	_build_corner_chevrons()
	_build_active_car()
	_build_drift_fx()
	_place_car_on_track(car_s, car_lat)
	_build_cameras()
	_build_photogrammetry_nature()
	if not mobile_4gb_mode:
		_build_rain_streaks()
	_build_planar_mirror()
	_build_hud()
	_build_touch_controls()
	_build_post_overlay()
	_apply_camera(0)
	_update_road_car_uniforms()
	_update_planar_mirror()


func _build_closed_loop() -> void:
	# Scaled 1.22x Serpent's Clover (~4.07 km closed circuit, min clearance ~93m, max grade ~7.0%)
	var sc := 1.22
	var raw := [
		Vector3(0, 0, 0),
		Vector3(0, 4, -170),
		Vector3(12, 12, -340),
		Vector3(105, 22, -470),
		Vector3(255, 32, -490),
		Vector3(360, 40, -370),
		Vector3(280, 46, -250),
		Vector3(195, 50, -165),
		Vector3(270, 54, -55),
		Vector3(430, 58, -90),
		Vector3(560, 62, -210),
		Vector3(680, 66, -120),
		Vector3(670, 62, 60),
		Vector3(520, 52, 165),
		Vector3(370, 42, 95),
		Vector3(265, 30, 195),
		Vector3(310, 22, 360),
		Vector3(195, 14, 455),
		Vector3(45, 8, 390),
		Vector3(-10, 3, 210),
	]
	var ctrl: Array[Vector3] = []
	for p in raw:
		ctrl.append(Vector3(p.x * sc, p.y, p.z * sc))

	var m := ctrl.size()
	loop_pts.resize(SAMPLE_N)
	for k in range(SAMPLE_N):
		var u := (float(k) / float(SAMPLE_N)) * float(m)
		var i := int(u) % m
		var t := u - float(int(u))
		var p0 := ctrl[(i - 1 + m) % m]; var p1 := ctrl[i]
		var p2 := ctrl[(i + 1) % m]; var p3 := ctrl[(i + 2) % m]
		var t2 := t * t; var t3 := t2 * t
		loop_pts[k] = 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)

	# Arc lengths, tangents, curvature & banking
	loop_s.resize(SAMPLE_N); loop_tan.resize(SAMPLE_N); loop_right.resize(SAMPLE_N)
	loop_up.resize(SAMPLE_N); loop_bank.resize(SAMPLE_N); loop_curv.resize(SAMPLE_N)
	var acc := 0.0
	for k in range(SAMPLE_N):
		loop_s[k] = acc
		acc += loop_pts[k].distance_to(loop_pts[(k + 1) % SAMPLE_N])
		var cell := Vector2i(int(floor(loop_pts[k].x / 16.0)), int(floor(loop_pts[k].z / 16.0)))
		if not road_grid.has(cell): road_grid[cell] = []
		road_grid[cell].append(loop_pts[k])
	total_len = acc

	for k in range(SAMPLE_N):
		var pm := loop_pts[(k - 1 + SAMPLE_N) % SAMPLE_N]
		var pn := loop_pts[(k + 1) % SAMPLE_N]
		var f := (pn - pm).normalized()
		var r := f.cross(Vector3.UP).normalized()
		# Signed horizontal curvature
		var f_prev := (loop_pts[k] - pm).normalized()
		var f_next := (pn - loop_pts[k]).normalized()
		var dlen := maxf(0.1, loop_pts[k].distance_to(pm))
		var signed_c := f_prev.cross(f_next).y / dlen
		loop_curv[k] = signed_c
		var bank_ang := clampf(signed_c * 3.8, deg_to_rad(-4.0), deg_to_rad(4.0))
		loop_bank[k] = bank_ang
		var r_b := r.rotated(f, bank_ang).normalized()
		loop_tan[k] = f
		loop_right[k] = r_b
		loop_up[k] = r_b.cross(f).normalized()
	print("CLOSED_LOOP_LENGTH: %.1f m (%.2f km)" % [total_len, total_len / 1000.0])


func _wrap_s(s: float) -> float:
	var w := fmod(s, total_len)
	return w + total_len if w < 0.0 else w


func _sample_idx(s: float) -> Vector2:
	var ws := _wrap_s(s)
	var lo := 0; var hi := SAMPLE_N - 1
	while lo < hi:
		var mid := (lo + hi + 1) >> 1
		if loop_s[mid] <= ws: lo = mid
		else: hi = mid - 1
	var nxt := (lo + 1) % SAMPLE_N
	var seg_l := (total_len - loop_s[lo]) if nxt == 0 else (loop_s[nxt] - loop_s[lo])
	var t := clampf((ws - loop_s[lo]) / maxf(0.001, seg_l), 0.0, 1.0)
	return Vector2(float(lo), t)


func track_center(s: float) -> Vector3:
	var it := _sample_idx(s); var i := int(it.x); var nxt := (i + 1) % SAMPLE_N
	return loop_pts[i].lerp(loop_pts[nxt], it.y)


func track_tangent(s: float) -> Vector3:
	var it := _sample_idx(s); var i := int(it.x); var nxt := (i + 1) % SAMPLE_N
	return loop_tan[i].lerp(loop_tan[nxt], it.y).normalized()


func track_right(s: float) -> Vector3:
	var it := _sample_idx(s); var i := int(it.x); var nxt := (i + 1) % SAMPLE_N
	return loop_right[i].lerp(loop_right[nxt], it.y).normalized()


func track_up(s: float) -> Vector3:
	var it := _sample_idx(s); var i := int(it.x); var nxt := (i + 1) % SAMPLE_N
	return loop_up[i].lerp(loop_up[nxt], it.y).normalized()


func _is_near_any_road(p: Vector3, min_d: float) -> bool:
	var cx := int(floor(p.x / 16.0)); var cz := int(floor(p.z / 16.0))
	var r := int(ceil(min_d / 16.0))
	var md2 := min_d * min_d
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var key := Vector2i(cx + dx, cz + dz)
			if road_grid.has(key):
				for rp in road_grid[key]:
					var ex: float = p.x - rp.x; var ez: float = p.z - rp.z
					if ex * ex + ez * ez < md2:
						return true
	return false


func _is_near_cam(p: Vector3, min_d: float) -> bool:
	for cp in cam_world_positions:
		if p.distance_to(cp) < min_d:
			return true
	return false


func _tex_path(ultra: String, mob: String) -> String:
	return mob if mobile_4gb_mode else ultra


func _setup_environment() -> void:
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky_v11.gdshader")
	sky_mat.set_shader_parameter("sky_tex", load(_tex_path("res://assets/textures_v11/sky_panorama_v11.jpg", "res://assets/textures_mobile/sky_panorama_m.jpg")))
	sky_mat.set_shader_parameter("sun_dir", env_sun_dir)
	sky_mat.set_shader_parameter("base_energy", 1.12)
	sky_mat.set_shader_parameter("hdr_sun_boost", 4.6 if mobile_4gb_mode else 4.9)

	var sky := Sky.new()
	sky.sky_material = sky_mat
	# Same crisp 512 radiance cube on Mobile 4GB (~3 MB VRAM) so car paint & windshields gleam!
	sky.radiance_size = Sky.RADIANCE_SIZE_512

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.sky_rotation = Vector3(0.0, deg_to_rad(-8.0), 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.92
	env.ambient_light_energy = 1.24 if mobile_4gb_mode else 1.16
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.04 if mobile_4gb_mode else 1.05
	env.tonemap_white = 1.48 if mobile_4gb_mode else 1.52

	if mobile_4gb_mode:
		env.ssr_enabled = false
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.volumetric_fog_enabled = false
		env.glow_enabled = true
		env.glow_intensity = 0.24
		env.glow_strength = 0.56
		env.glow_bloom = 0.04
		env.glow_hdr_threshold = 1.24
		env.fog_enabled = true
		env.fog_light_color = Color(0.24, 0.30, 0.40)
		env.fog_light_energy = 0.68
		env.fog_sun_scatter = 0.52
		env.fog_density = 0.00024
		env.fog_aerial_perspective = 0.36
		env.fog_sky_affect = 0.02
	else:
		# Planar mirror replaces SSR -> ZERO barcode stripes, razor-sharp real reflections & faster!
		env.ssr_enabled = false
		env.ssao_enabled = true
		env.ssao_radius = 1.15
		env.ssao_intensity = 0.72
		env.ssao_power = 1.20
		env.ssao_detail = 0.0
		env.ssao_horizon = 0.22
		env.ssil_enabled = false
		env.glow_enabled = true
		env.glow_intensity = 0.24
		env.glow_strength = 0.56
		env.glow_bloom = 0.04
		env.glow_hdr_threshold = 1.24
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.00014
		env.volumetric_fog_albedo = Color(0.64, 0.72, 0.82)
		env.volumetric_fog_emission = Color(0.008, 0.014, 0.028)
		env.volumetric_fog_anisotropy = 0.68
		env.volumetric_fog_length = 240.0
		env.fog_enabled = true
		env.fog_light_color = Color(0.24, 0.30, 0.40)
		env.fog_light_energy = 0.56
		env.fog_sun_scatter = 0.48
		env.fog_density = 0.00018
		env.fog_aerial_perspective = 0.30
		env.fog_sky_affect = 0.02

	var we := WorldEnvironment.new(); we.environment = env; add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.78, 0.50)
	sun.light_energy = 2.45 if mobile_4gb_mode else 2.55
	sun.light_volumetric_fog_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_bias = 0.07 if mobile_4gb_mode else 0.05
	sun.shadow_normal_bias = 2.0 if mobile_4gb_mode else 1.85
	sun.shadow_blur = 1.25
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if mobile_4gb_mode else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 110.0 if mobile_4gb_mode else 135.0
	sun.look_at_from_position(env_sun_dir * 120.0, Vector3.ZERO, Vector3.UP)
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.56, 0.72, 0.96)
	fill.light_energy = 0.92 if mobile_4gb_mode else 0.98
	fill.shadow_enabled = false
	fill.look_at_from_position(Vector3(-60.0, 62.0, 60.0), Vector3.ZERO, Vector3.UP)
	add_child(fill)


func _hash21(px: float, pz: float) -> float:
	var h := sin(px * 127.1 + pz * 311.7) * 43758.5453123
	return h - floor(h)


func _vnoise(px: float, pz: float) -> float:
	var ix: float = floorf(px); var iz: float = floorf(pz)
	var fx: float = px - ix; var fz: float = pz - iz
	var ux: float = fx * fx * (3.0 - 2.0 * fx)
	var uz: float = fz * fz * (3.0 - 2.0 * fz)
	var a: float = _hash21(ix, iz); var b: float = _hash21(ix + 1.0, iz)
	var c: float = _hash21(ix, iz + 1.0); var d: float = _hash21(ix + 1.0, iz + 1.0)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uz)


func _fbm2(px: float, pz: float, octs: int = 4) -> float:
	var v := 0.0; var a := 0.5; var x := px; var z := pz
	for _o in range(octs):
		v += a * _vnoise(x, z)
		var nx := 0.80 * x - 0.60 * z
		var nz := 0.60 * x + 0.80 * z
		x = nx * 2.07; z = nz * 2.07; a *= 0.5
	return v


func _ridged_h(px: float, pz: float, freq: float) -> float:
	var h := 0.0; var amp := 0.52; var wt := 1.0
	var x := px * freq; var z := pz * freq
	for _o in range(5):
		var n := 1.0 - absf(_vnoise(x, z) * 2.0 - 1.0)
		n = n * n * wt
		wt = clampf(n * 1.9, 0.25, 1.0)
		h += amp * n
		var nx := 0.80 * x - 0.60 * z
		var nz := 0.60 * x + 0.80 * z
		x = nx * 2.13; z = nz * 2.13; amp *= 0.49
	return h


func _valley_height(px: float, pz: float) -> float:
	var cx := 340.0; var cz := -40.0
	var dx := px - cx; var dz := pz - cz
	var dist := sqrt(dx * dx + dz * dz)
	var roll := (_fbm2(px * 0.0042, pz * 0.0042, 4) - 0.5) * 34.0 + (_ridged_h(px, pz, 0.006) - 0.35) * 22.0
	# Keep central circuit basin low below road (-18..-34m) then rise into rolling forested hills approaching foothills!
	var rim := smoothstep_val(560.0, 1180.0, dist)
	var base_y := lerpf(-22.0, 18.0, rim) + roll * lerpf(0.28, 1.05, rim)
	# Dip safely underneath any nearby track sample so basin NEVER pokes through road/creek!
	var cell_x := int(floorf(px / 16.0)); var cell_z := int(floorf(pz / 16.0))
	for ox in range(-2, 3):
		for oz in range(-2, 3):
			var key := Vector2i(cell_x + ox, cell_z + oz)
			if road_grid.has(key):
				for rp in road_grid[key]:
					var rpv: Vector3 = rp
					var d2: float = (px - rpv.x) * (px - rpv.x) + (pz - rpv.z) * (pz - rpv.z)
					if d2 < 34.0 * 34.0:
						var safe_y: float = rpv.y - 4.8
						if base_y > safe_y:
							base_y = safe_y
	return base_y


func smoothstep_val(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _build_valley_basin() -> void:
	# Sculpted continuous forested alpine valley floor rising cleanly into foothills (ZERO flat beige void!)
	var center := Vector3(340.0, 0.0, -40.0)
	var size := 4200.0
	var grid_n := 72 if mobile_4gb_mode else 108
	var verts := PackedVector3Array(); verts.resize((grid_n + 1) * (grid_n + 1))
	for iz in range(grid_n + 1):
		var pz := center.z + (float(iz) / grid_n - 0.5) * size
		for ix in range(grid_n + 1):
			var px := center.x + (float(ix) / grid_n - 0.5) * size
			verts[iz * (grid_n + 1) + ix] = Vector3(px, _valley_height(px, pz), pz)

	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(grid_n):
		for ix in range(grid_n):
			var a := iz * (grid_n + 1) + ix; var b := a + 1
			var c_i := (iz + 1) * (grid_n + 1) + ix; var d_i := c_i + 1
			st.set_uv(Vector2(verts[a].x, verts[a].z) * 0.05); st.add_vertex(verts[a])
			st.set_uv(Vector2(verts[b].x, verts[b].z) * 0.05); st.add_vertex(verts[b])
			st.set_uv(Vector2(verts[d_i].x, verts[d_i].z) * 0.05); st.add_vertex(verts[d_i])
			st.set_uv(Vector2(verts[a].x, verts[a].z) * 0.05); st.add_vertex(verts[a])
			st.set_uv(Vector2(verts[d_i].x, verts[d_i].z) * 0.05); st.add_vertex(verts[d_i])
			st.set_uv(Vector2(verts[c_i].x, verts[c_i].z) * 0.05); st.add_vertex(verts[c_i])
	st.generate_normals()
	st.generate_tangents()

	var mmat := ShaderMaterial.new()
	mmat.shader = load("res://shaders/alpine_terrain_v18.gdshader")
	mmat.set_shader_parameter("is_valley", 1.0)
	mmat.set_shader_parameter("sun_dir", env_sun_dir)
	mmat.set_shader_parameter("needle_albedo", load("res://assets/textures_v18/forrest_ground_01/forrest_ground_01_diffuse.jpg"))
	mmat.set_shader_parameter("needle_normal", load("res://assets/textures_v18/forrest_ground_01/forrest_ground_01_nor_gl.jpg"))
	mmat.set_shader_parameter("moss_albedo", load("res://assets/textures_v18/aerial_grass_rock/aerial_grass_rock_diffuse.jpg"))
	mmat.set_shader_parameter("moss_normal", load("res://assets/textures_v18/aerial_grass_rock/aerial_grass_rock_nor_gl.jpg"))
	mmat.set_shader_parameter("scree_albedo", load("res://assets/textures_v18/forest_ground_04/forest_ground_04_diffuse.jpg"))
	mmat.set_shader_parameter("scree_normal", load("res://assets/textures_v18/forest_ground_04/forest_ground_04_nor_gl.jpg"))
	mmat.set_shader_parameter("rock_albedo", load(_tex_path("res://assets/textures_v10/mossy_rock_diffuse.jpg", "res://assets/textures_mobile/mossy_rock_diffuse.jpg")))
	mmat.set_shader_parameter("rock_normal", load(_tex_path("res://assets/textures_v10/mossy_rock_nor_gl.jpg", "res://assets/textures_mobile/mossy_rock_nor_gl.jpg")))
	mmat.set_shader_parameter("rock_disp", load(_tex_path("res://assets/textures_v10/mossy_rock_displacement.jpg", "res://assets/textures_mobile/mossy_rock_displacement.jpg")))
	var mi := MeshInstance3D.new(); mi.name = "ValleyBasin"; mi.mesh = st.commit(); mi.material_override = mmat
	mi.layers = 2  # Excluded from planar mirror camera so underside never occludes reflections!
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_alpine_massifs() -> void:
	# 2-layer hyper-realistic jagged North Cascades / Dolomites mountain rings surrounding the 4.07 km circuit!
	var center := Vector3(340.0, -30.0, -40.0)
	var rock_alb = load(_tex_path("res://assets/textures_v10/mossy_rock_diffuse.jpg", "res://assets/textures_mobile/mossy_rock_diffuse.jpg"))
	var rock_nrm = load(_tex_path("res://assets/textures_v10/mossy_rock_nor_gl.jpg", "res://assets/textures_mobile/mossy_rock_nor_gl.jpg"))

	var layers := [
		{"name": "FoothillRange", "foothill": 1.0, "r_in": 740.0, "r_out": 1280.0, "h_base": 24.0, "h_peak": 165.0, "rings": 26 if mobile_4gb_mode else 30, "segs": 180 if mobile_4gb_mode else 220},
		{"name": "HighMassifs", "foothill": 0.0, "r_in": 1080.0, "r_out": 2120.0, "h_base": 68.0, "h_peak": 560.0, "rings": 34 if mobile_4gb_mode else 46, "segs": 220 if mobile_4gb_mode else 280},
	]
	for cfg in layers:
		var mmat := ShaderMaterial.new()
		mmat.shader = load("res://shaders/mountain_peaks_v18.gdshader")
		mmat.set_shader_parameter("rock_albedo", rock_alb)
		mmat.set_shader_parameter("rock_normal", rock_nrm)
		mmat.set_shader_parameter("sun_dir", env_sun_dir)
		mmat.set_shader_parameter("is_foothill", float(cfg["foothill"]))

		var rings: int = cfg["rings"]; var segs: int = cfg["segs"]
		var r_in: float = cfg["r_in"]; var r_out: float = cfg["r_out"]
		var is_fh: bool = float(cfg["foothill"]) > 0.5
		var verts := PackedVector3Array(); verts.resize(rings * segs)
		for ri in range(rings):
			var rf := float(ri) / float(rings - 1)
			var rad := lerpf(r_in, r_out, rf)
			var arch := pow(sin(rf * PI), 0.62)
			for si in range(segs):
				var ang := (float(si) / float(segs)) * TAU
				var px := center.x + cos(ang) * rad
				var pz := center.z + sin(ang) * rad
				# Domain warp for asymmetric twisted alpine ridgelines & cirques (no smooth cones!)
				var wx := (_fbm2(px * 0.0018, pz * 0.0018, 3) - 0.5) * 380.0
				var wz := (_fbm2(px * 0.0018 + 7.4, pz * 0.0018 + 3.1, 3) - 0.5) * 380.0
				var crag_macro := _ridged_h(px + wx, pz + wz, 0.0016 if not is_fh else 0.0024)
				var crag_mid := _ridged_h(px * 1.15 - wz * 0.4, pz * 1.15 + wx * 0.4, 0.0044)
				var crag_fine := _ridged_h(px, pz, 0.011)
				# Sharp alpine spire shaping via power curve on main ridges + jagged sub-arêtes
				var ridge_spine := pow(clampf(crag_macro * 1.05, 0.0, 1.0), 1.45) * 0.64 + crag_mid * 0.28 + crag_fine * 0.08
				# Dramatic asymmetric amphitheater: slightly lower southern pass behind camera, towering North Cascades spires ahead!
				var south_scale := lerpf(1.0, 0.72, smoothstep_val(0.18, 0.96, sin(ang)))
				var h_val := (float(cfg["h_base"]) * (0.55 + crag_mid * 0.65) + float(cfg["h_peak"]) * ridge_spine) * south_scale
				# Cut dramatic valley saddles between peak clusters
				var saddle := 0.52 + 0.48 * clampf(_fbm2(cos(ang) * 2.8 + 1.3, sin(ang) * 2.8 - 0.7, 3) * 1.35, 0.0, 1.0)
				verts[ri * segs + si] = Vector3(px, center.y + arch * h_val * saddle, pz)

		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ri in range(rings - 1):
			for si in range(segs):
				var s2 := (si + 1) % segs
				var a := ri * segs + si; var b := ri * segs + s2
				var c_i := (ri + 1) * segs + si; var d_i := (ri + 1) * segs + s2
				st.set_uv(Vector2(float(si) * 0.25, float(ri) * 0.25)); st.add_vertex(verts[a])
				st.set_uv(Vector2(float(si) * 0.25, float(ri + 1) * 0.25)); st.add_vertex(verts[c_i])
				st.set_uv(Vector2(float(si + 1) * 0.25, float(ri + 1) * 0.25)); st.add_vertex(verts[d_i])
				st.set_uv(Vector2(float(si) * 0.25, float(ri) * 0.25)); st.add_vertex(verts[a])
				st.set_uv(Vector2(float(si + 1) * 0.25, float(ri + 1) * 0.25)); st.add_vertex(verts[d_i])
				st.set_uv(Vector2(float(si + 1) * 0.25, float(ri) * 0.25)); st.add_vertex(verts[b])
		st.generate_normals()
		st.generate_tangents()
		var mi := MeshInstance3D.new(); mi.name = cfg["name"]
		mi.mesh = st.commit(); mi.material_override = mmat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _build_road() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 1024; var cols := 10
	for i in range(steps):
		var i1 := (i + 1) % steps
		var c0 := loop_pts[i]; var c1 := loop_pts[i1]
		var r0 := loop_right[i]; var r1 := loop_right[i1]
		var u0 := loop_up[i]; var u1 := loop_up[i1]
		var s0 := loop_s[i]; var s1 := (total_len if i1 == 0 else loop_s[i1])
		var v0 := s0 / 6.5; var v1 := s1 / 6.5
		for j in range(cols):
			var fx0 := float(j) / cols; var fx1 := float(j + 1) / cols
			var ox0 := (fx0 - 0.5) * ROAD_WIDTH; var ox1 := (fx1 - 0.5) * ROAD_WIDTH
			var cr0 := 0.045 * (1.0 - pow((fx0 - 0.5) * 2.0, 2.0))
			var cr1 := 0.045 * (1.0 - pow((fx1 - 0.5) * 2.0, 2.0))
			var p00 := c0 + r0 * ox0 + u0 * cr0
			var p10 := c0 + r0 * ox1 + u0 * cr1
			var p01 := c1 + r1 * ox0 + u1 * cr0
			var p11 := c1 + r1 * ox1 + u1 * cr1
			st.set_normal(u0); st.set_uv(Vector2(fx0, v0)); st.add_vertex(p00)
			st.set_normal(u1); st.set_uv(Vector2(fx0, v1)); st.add_vertex(p01)
			st.set_normal(u1); st.set_uv(Vector2(fx1, v1)); st.add_vertex(p11)
			st.set_normal(u0); st.set_uv(Vector2(fx0, v0)); st.add_vertex(p00)
			st.set_normal(u1); st.set_uv(Vector2(fx1, v1)); st.add_vertex(p11)
			st.set_normal(u0); st.set_uv(Vector2(fx1, v0)); st.add_vertex(p10)
	st.generate_tangents()

	road_mat = ShaderMaterial.new()
	road_mat.shader = load("res://shaders/asphalt_v18.gdshader")
	road_mat.set_shader_parameter("asphalt_albedo", load("res://assets/textures_v18/asphalt_02/asphalt_02_diffuse.jpg"))
	road_mat.set_shader_parameter("asphalt_normal", load("res://assets/textures_v18/asphalt_02/asphalt_02_nor_gl.jpg"))
	road_mat.set_shader_parameter("asphalt_rough", load("res://assets/textures_v18/asphalt_02/asphalt_02_rough.jpg"))
	road_mat.set_shader_parameter("asphalt_ao", load("res://assets/textures_v18/asphalt_02/asphalt_02_ao.jpg"))
	road_mat.set_shader_parameter("asphalt_disp", load("res://assets/textures_v18/asphalt_02/asphalt_02_displacement.jpg"))
	road_mat.set_shader_parameter("leaves_albedo", load("res://assets/textures_v18/forest_floor/forest_floor_diffuse.jpg"))
	road_mat.set_shader_parameter("leaves_normal", load("res://assets/textures_v18/forest_floor/forest_floor_nor_gl.jpg"))
	road_mat.set_shader_parameter("sky_panorama", load(_tex_path("res://assets/textures_v11/sky_panorama_v11.jpg", "res://assets/textures_mobile/sky_panorama_m.jpg")))
	road_mat.set_shader_parameter("is_mobile", 1.0 if mobile_4gb_mode else 0.0)
	road_mat.set_shader_parameter("mirror_flip_y", 0.0)
	road_mat.set_shader_parameter("sun_dir", env_sun_dir)
	road_mat.set_shader_parameter("total_track_len", total_len)

	var mi := MeshInstance3D.new(); mi.name = "RoadMesh"; mi.mesh = st.commit(); mi.material_override = road_mat
	mi.layers = 2  # Excluded from planar mirror camera!
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _terrain_height_offset(s: float, lat: float) -> float:
	var hw := ROAD_WIDTH * 0.5
	var n1 := sin(s * 0.055 + lat * 0.11) * cos(s * 0.032 - lat * 0.08)
	var n2 := sin(s * 0.15 - lat * 0.22) * 0.40
	if lat < -hw:
		var d := -lat - hw
		if d < 0.48: return -0.06
		elif d < 2.35:
			return -0.06 - sin(((d - 0.48) / 1.87) * PI) * 0.40
		var bank := d - 2.35
		# Smooth rounded mossy knoll (NO sharp linear cliff edge ramp behind trees!)
		var rise := 7.2 * (1.0 - exp(-bank * 0.11))
		var taper := smoothstep_val(18.0, 34.0, bank) * 14.5
		return -0.06 + rise - taper + (n1 * 0.90 + n2 * 0.42) * clampf(bank / 5.5, 0.0, 1.0)
	elif lat > hw:
		var d := lat - hw
		if d < 1.85: return -0.01 - d * 0.04
		var drop := d - 1.85
		return -0.08 - 17.5 * (1.0 - exp(-drop * 0.062)) + (n1 * 0.85 + n2 * 0.40) * clampf(drop / 6.0, 0.0, 1.0)
	return -0.14


func _build_terrain() -> void:
	# Width stays within +-38m (< 93m min self-clearance!) so neighboring loop arms NEVER overlap!
	var lats := [-38.0, -30.0, -23.0, -17.5, -13.0, -9.8, -8.2, -7.45, -7.05, -6.70, -6.12, -5.50, -5.18, -4.85,
				  4.85, 5.5, 6.6, 8.8, 12.2, 17.0, 23.0, 30.0, 38.0]
	var step := 1 if not mobile_4gb_mode else 2
	var ring_cnt := SAMPLE_N / step
	var cols := lats.size()
	var verts := PackedVector3Array(); verts.resize(ring_cnt * cols)
	var colors := PackedColorArray(); colors.resize(ring_cnt * cols)
	var uvs := PackedVector2Array(); uvs.resize(ring_cnt * cols)
	for ri in range(ring_cnt):
		var ki := (ri * step) % SAMPLE_N
		var c := loop_pts[ki]; var r := loop_right[ki]; var s := loop_s[ki]
		for j in range(cols):
			var lat: float = lats[j]; var idx := ri * cols + j
			verts[idx] = c + r * lat + Vector3.UP * _terrain_height_offset(s, lat)
			uvs[idx] = Vector2(lat * 0.35, s * 0.35)
			var ed := absf(lat) - ROAD_WIDTH * 0.5
			var grav := clampf(1.0 - maxf(0.0, ed) / 1.55, 0.0, 1.0)
			if absf(lat) < ROAD_WIDTH * 0.5: grav = 0.2
			var wet_bed := clampf(1.0 - absf(lat + 6.12) / 0.96, 0.0, 1.0) if (lat < -5.18 and lat > -7.08) else 0.0
			colors[idx] = Color(grav, clampf((ed - 2.0) / 5.0, 0.0, 1.0), wet_bed, 1.0)

	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in range(ring_cnt):
		var r1 := (ri + 1) % ring_cnt
		for j in range(cols - 1):
			if lats[j] == -4.85 and lats[j + 1] == 4.85: continue
			var a := ri * cols + j; var b := a + 1; var c_i := r1 * cols + j; var d_i := c_i + 1
			st.set_color(colors[a]); st.set_uv(uvs[a]); st.add_vertex(verts[a])
			st.set_color(colors[c_i]); st.set_uv(uvs[c_i]); st.add_vertex(verts[c_i])
			st.set_color(colors[d_i]); st.set_uv(uvs[d_i]); st.add_vertex(verts[d_i])
			st.set_color(colors[a]); st.set_uv(uvs[a]); st.add_vertex(verts[a])
			st.set_color(colors[d_i]); st.set_uv(uvs[d_i]); st.add_vertex(verts[d_i])
			st.set_color(colors[b]); st.set_uv(uvs[b]); st.add_vertex(verts[b])
	st.generate_normals()
	st.generate_tangents()

	var tmat := ShaderMaterial.new()
	tmat.shader = load("res://shaders/alpine_terrain_v18.gdshader")
	tmat.set_shader_parameter("is_valley", 0.0)
	tmat.set_shader_parameter("sun_dir", env_sun_dir)
	tmat.set_shader_parameter("needle_albedo", load("res://assets/textures_v18/forrest_ground_01/forrest_ground_01_diffuse.jpg"))
	tmat.set_shader_parameter("needle_normal", load("res://assets/textures_v18/forrest_ground_01/forrest_ground_01_nor_gl.jpg"))
	tmat.set_shader_parameter("moss_albedo", load("res://assets/textures_v18/aerial_grass_rock/aerial_grass_rock_diffuse.jpg"))
	tmat.set_shader_parameter("moss_normal", load("res://assets/textures_v18/aerial_grass_rock/aerial_grass_rock_nor_gl.jpg"))
	tmat.set_shader_parameter("scree_albedo", load("res://assets/textures_v18/forest_ground_04/forest_ground_04_diffuse.jpg"))
	tmat.set_shader_parameter("scree_normal", load("res://assets/textures_v18/forest_ground_04/forest_ground_04_nor_gl.jpg"))
	tmat.set_shader_parameter("rock_albedo", load(_tex_path("res://assets/textures_v10/mossy_rock_diffuse.jpg", "res://assets/textures_mobile/mossy_rock_diffuse.jpg")))
	tmat.set_shader_parameter("rock_normal", load(_tex_path("res://assets/textures_v10/mossy_rock_nor_gl.jpg", "res://assets/textures_mobile/mossy_rock_nor_gl.jpg")))
	tmat.set_shader_parameter("rock_disp", load(_tex_path("res://assets/textures_v10/mossy_rock_displacement.jpg", "res://assets/textures_mobile/mossy_rock_displacement.jpg")))

	var mi := MeshInstance3D.new(); mi.name = "TrackTerrain"; mi.mesh = st.commit(); mi.material_override = tmat
	mi.layers = 2  # Excluded from planar mirror camera!
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)


func _build_left_stone_curb() -> void:
	var profile := [
		Vector2(-4.88, -0.24), Vector2(-4.88, 0.14), Vector2(-4.93, 0.24),
		Vector2(-5.33, 0.24), Vector2(-5.38, 0.16), Vector2(-5.38, -0.32),
	]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 2; var ring_cnt := SAMPLE_N / step
	for ri in range(ring_cnt):
		var i0 := (ri * step) % SAMPLE_N; var i1 := (((ri + 1) % ring_cnt) * step) % SAMPLE_N
		var c0 := loop_pts[i0]; var c1 := loop_pts[i1]
		var r0 := loop_right[i0]; var r1 := loop_right[i1]
		var s0 := loop_s[i0]; var s1 := (total_len if i1 == 0 else loop_s[i1])
		for k in range(profile.size() - 1):
			var pr0: Vector2 = profile[k]; var pr1: Vector2 = profile[k + 1]
			var p00: Vector3 = c0 + r0 * pr0.x + Vector3.UP * pr0.y
			var p10: Vector3 = c0 + r0 * pr1.x + Vector3.UP * pr1.y
			var p01: Vector3 = c1 + r1 * pr0.x + Vector3.UP * pr0.y
			var p11: Vector3 = c1 + r1 * pr1.x + Vector3.UP * pr1.y
			st.set_uv(Vector2(s0 * 0.55, float(k) / 5.0)); st.add_vertex(p00)
			st.set_uv(Vector2(s0 * 0.55, float(k + 1) / 5.0)); st.add_vertex(p10)
			st.set_uv(Vector2(s1 * 0.55, float(k + 1) / 5.0)); st.add_vertex(p11)
			st.set_uv(Vector2(s0 * 0.55, float(k) / 5.0)); st.add_vertex(p00)
			st.set_uv(Vector2(s1 * 0.55, float(k + 1) / 5.0)); st.add_vertex(p11)
			st.set_uv(Vector2(s1 * 0.55, float(k) / 5.0)); st.add_vertex(p01)
	st.generate_normals()
	st.generate_tangents()

	var curb_mat := StandardMaterial3D.new()
	curb_mat.albedo_color = Color(0.22, 0.23, 0.21)
	curb_mat.albedo_texture = load(_tex_path("res://assets/textures_v10/mossy_rock_diffuse.jpg", "res://assets/textures_mobile/mossy_rock_diffuse.jpg"))
	curb_mat.normal_enabled = true
	curb_mat.normal_texture = load(_tex_path("res://assets/textures_v10/mossy_rock_nor_gl.jpg", "res://assets/textures_mobile/mossy_rock_nor_gl.jpg"))
	curb_mat.normal_scale = 2.0; curb_mat.roughness = 0.90; curb_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	curb_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var curb_mi := MeshInstance3D.new(); curb_mi.name = "LeftStoneCurb"
	curb_mi.mesh = st.commit(); curb_mi.material_override = curb_mat
	curb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(curb_mi)

	var post_box := BoxMesh.new(); post_box.size = Vector3(0.085, 0.68, 0.052)
	var post_mat := StandardMaterial3D.new(); post_mat.albedo_color = Color(0.14, 0.15, 0.16); post_mat.roughness = 0.52; post_mat.metallic = 0.35
	var ref_box := BoxMesh.new(); ref_box.size = Vector3(0.088, 0.11, 0.056)
	var ref_mat := StandardMaterial3D.new(); ref_mat.albedo_color = Color(0.95, 0.58, 0.12)
	ref_mat.emission_enabled = true; ref_mat.emission = Color(0.95, 0.52, 0.08); ref_mat.emission_energy_multiplier = 1.4
	var pcount := int(total_len / 18.0)
	var pmm := MultiMesh.new(); pmm.transform_format = MultiMesh.TRANSFORM_3D; pmm.mesh = post_box; pmm.instance_count = pcount
	var rmm := MultiMesh.new(); rmm.transform_format = MultiMesh.TRANSFORM_3D; rmm.mesh = ref_box; rmm.instance_count = pcount
	for i in range(pcount):
		var s := i * 18.0 + 6.0
		var b := Basis.looking_at(track_tangent(s), Vector3.UP)
		var base := track_center(s) + track_right(s) * -5.13 + Vector3.UP * 0.24
		pmm.set_instance_transform(i, Transform3D(b, base + Vector3.UP * 0.32))
		rmm.set_instance_transform(i, Transform3D(b, base + Vector3.UP * 0.54))
	var pmmi := MultiMeshInstance3D.new(); pmmi.multimesh = pmm; pmmi.material_override = post_mat; add_child(pmmi)
	var rmmi := MultiMeshInstance3D.new(); rmmi.multimesh = rmm; rmmi.material_override = ref_mat; add_child(rmmi)


func _build_roadside_stream() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 2; var ring_cnt := SAMPLE_N / step
	var lat_l := -6.78; var lat_r := -5.54; var water_y := -0.24
	for ri in range(ring_cnt):
		var i0 := (ri * step) % SAMPLE_N; var i1 := (((ri + 1) % ring_cnt) * step) % SAMPLE_N
		var c0 := loop_pts[i0]; var c1 := loop_pts[i1]
		var r0 := loop_right[i0]; var r1 := loop_right[i1]
		var u0 := loop_up[i0]; var u1 := loop_up[i1]
		var v0 := loop_s[i0] * 0.25; var v1 := (total_len if i1 == 0 else loop_s[i1]) * 0.25
		var p00 := c0 + r0 * lat_l + Vector3.UP * water_y
		var p10 := c0 + r0 * lat_r + Vector3.UP * water_y
		var p01 := c1 + r1 * lat_l + Vector3.UP * water_y
		var p11 := c1 + r1 * lat_r + Vector3.UP * water_y
		st.set_normal(u0); st.set_uv(Vector2(0.0, v0)); st.add_vertex(p00)
		st.set_normal(u1); st.set_uv(Vector2(0.0, v1)); st.add_vertex(p01)
		st.set_normal(u1); st.set_uv(Vector2(1.0, v1)); st.add_vertex(p11)
		st.set_normal(u0); st.set_uv(Vector2(0.0, v0)); st.add_vertex(p00)
		st.set_normal(u1); st.set_uv(Vector2(1.0, v1)); st.add_vertex(p11)
		st.set_normal(u0); st.set_uv(Vector2(1.0, v0)); st.add_vertex(p10)

	var smat := ShaderMaterial.new()
	smat.shader = load("res://shaders/stream_water_v13.gdshader")
	smat.set_shader_parameter("sky_panorama", load(_tex_path("res://assets/textures_v11/sky_panorama_v11.jpg", "res://assets/textures_mobile/sky_panorama_m.jpg")))
	smat.set_shader_parameter("sun_dir", env_sun_dir)
	var mi := MeshInstance3D.new(); mi.name = "RunoffStream"; mi.mesh = st.commit(); mi.material_override = smat
	mi.layers = 2  # Excluded from planar mirror camera!
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_guardrail() -> void:
	var rail_lat := ROAD_WIDTH * 0.5 + 1.25  # 6.15
	var profile := [
		Vector2(0.00, 0.44), Vector2(-0.095, 0.49), Vector2(-0.095, 0.54),
		Vector2(-0.020, 0.59), Vector2(-0.095, 0.64), Vector2(-0.095, 0.69),
		Vector2(0.00, 0.74), Vector2(0.085, 0.74), Vector2(0.085, 0.44), Vector2(0.00, 0.44)
	]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 2; var ring_cnt := SAMPLE_N / step
	for ri in range(ring_cnt):
		var i0 := (ri * step) % SAMPLE_N; var i1 := (((ri + 1) % ring_cnt) * step) % SAMPLE_N
		var s0 := loop_s[i0]; var s1 := (total_len if i1 == 0 else loop_s[i1])
		var c0 := loop_pts[i0] + loop_right[i0] * rail_lat + Vector3.UP * _terrain_height_offset(s0, rail_lat)
		var c1 := loop_pts[i1] + loop_right[i1] * rail_lat + Vector3.UP * _terrain_height_offset(s1, rail_lat)
		var r0 := loop_right[i0]; var r1 := loop_right[i1]
		for k in range(profile.size() - 1):
			var pr0: Vector2 = profile[k]; var pr1: Vector2 = profile[k + 1]
			var p00: Vector3 = c0 + r0 * pr0.x + Vector3.UP * pr0.y
			var p10: Vector3 = c0 + r0 * pr1.x + Vector3.UP * pr1.y
			var p01: Vector3 = c1 + r1 * pr0.x + Vector3.UP * pr0.y
			var p11: Vector3 = c1 + r1 * pr1.x + Vector3.UP * pr1.y
			st.set_uv(Vector2(s0 * 0.4, float(k) / profile.size())); st.add_vertex(p00)
			st.set_uv(Vector2(s0 * 0.4, float(k + 1) / profile.size())); st.add_vertex(p10)
			st.set_uv(Vector2(s1 * 0.4, float(k + 1) / profile.size())); st.add_vertex(p11)
			st.set_uv(Vector2(s0 * 0.4, float(k) / profile.size())); st.add_vertex(p00)
			st.set_uv(Vector2(s1 * 0.4, float(k + 1) / profile.size())); st.add_vertex(p11)
			st.set_uv(Vector2(s1 * 0.4, float(k) / profile.size())); st.add_vertex(p01)
	st.generate_normals()

	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.56, 0.59, 0.62)
	rail_mat.metallic = 0.80; rail_mat.roughness = 0.30
	rail_mat.clearcoat_enabled = true; rail_mat.clearcoat = 0.45; rail_mat.clearcoat_roughness = 0.20
	rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rail_mi := MeshInstance3D.new(); rail_mi.name = "RightGuardrail"; rail_mi.mesh = st.commit(); rail_mi.material_override = rail_mat
	rail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(rail_mi)

	var post_box := BoxMesh.new(); post_box.size = Vector3(0.16, 1.06, 0.16)
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.46, 0.40, 0.34)
	post_mat.albedo_texture = load("res://assets/textures_v18/pine_bark/pine_bark_diffuse.jpg")
	post_mat.normal_enabled = true
	post_mat.normal_texture = load("res://assets/textures_v18/pine_bark/pine_bark_nor_gl.jpg")
	post_mat.roughness = 0.88
	var pspacing := 4.5 if mobile_4gb_mode else 3.2
	var count := int(total_len / pspacing)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = post_box; mm.instance_count = count
	var rbox := BoxMesh.new(); rbox.size = Vector3(0.032, 0.09, 0.022)
	var rmat := StandardMaterial3D.new(); rmat.albedo_color = Color(1.0, 0.62, 0.10)
	rmat.emission_enabled = true; rmat.emission = Color(1.0, 0.55, 0.08); rmat.emission_energy_multiplier = 2.0
	var rmm := MultiMesh.new(); rmm.transform_format = MultiMesh.TRANSFORM_3D; rmm.mesh = rbox; rmm.instance_count = int(count / 3)
	for i in range(count):
		var s := i * pspacing; var f := track_tangent(s); var r := track_right(s)
		var base := track_center(s) + r * (rail_lat + 0.16) + Vector3.UP * _terrain_height_offset(s, rail_lat + 0.16)
		mm.set_instance_transform(i, Transform3D(Basis.looking_at(f, Vector3.UP), base + Vector3.UP * 0.34))
		if i % 3 == 0 and (i / 3) < rmm.instance_count:
			var rp := track_center(s) + r * (rail_lat - 0.055) + Vector3.UP * (_terrain_height_offset(s, rail_lat) + 0.59)
			rmm.set_instance_transform(i / 3, Transform3D(Basis.looking_at(f, Vector3.UP), rp))
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = post_mat; add_child(mmi)
	var rmmi := MultiMeshInstance3D.new(); rmmi.multimesh = rmm; rmmi.material_override = rmat; add_child(rmmi)


func _add_beam(parent: Node3D, p0: Vector3, p1: Vector3, thick: float, mat: Material) -> void:
	var diff := p1 - p0; var ln := diff.length()
	if ln < 0.01: return
	var bm := BoxMesh.new(); bm.size = Vector3(thick, thick, ln)
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = mat
	mi.position = (p0 + p1) * 0.5
	mi.look_at_from_position(mi.position, p1, Vector3.UP if absf(diff.normalized().y) < 0.96 else Vector3.RIGHT)
	parent.add_child(mi)


func _build_start_finish_gantry() -> void:
	# Architectural dark-anodized steel lattice truss Start/Finish bridge with crisp motorsport signage!
	var g := Node3D.new(); g.name = "StartFinishGantry"
	var c := track_center(1.2); var f := track_tangent(1.2)
	g.global_transform = Transform3D(Basis.looking_at(f, Vector3.UP), c)
	add_child(g)

	var steel := StandardMaterial3D.new(); steel.albedo_color = Color(0.11, 0.13, 0.15); steel.metallic = 0.88; steel.roughness = 0.30
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.32, 0.33, 0.32); concrete.roughness = 0.88
	concrete.albedo_texture = load(_tex_path("res://assets/textures_v10/mossy_rock_diffuse.jpg", "res://assets/textures_mobile/mossy_rock_diffuse.jpg"))

	var sign_mat := StandardMaterial3D.new()
	sign_mat.albedo_texture = load("res://assets/textures_v15/gantry_sign_apex.png")
	sign_mat.metallic = 0.35; sign_mat.roughness = 0.32; sign_mat.clearcoat_enabled = true; sign_mat.clearcoat = 0.45

	var amber_pod := StandardMaterial3D.new()
	amber_pod.albedo_color = Color(1.0, 0.78, 0.40); amber_pod.emission_enabled = true
	amber_pod.emission = Color(1.0, 0.76, 0.36); amber_pod.emission_energy_multiplier = 2.8

	var start_red := StandardMaterial3D.new()
	start_red.albedo_color = Color(0.95, 0.12, 0.08); start_red.emission_enabled = true
	start_red.emission = Color(1.0, 0.14, 0.06); start_red.emission_energy_multiplier = 2.6

	# Place truss towers cleanly OUTSIDE left curb (-5.38) and right guardrail (+6.15)
	var lx := -7.15; var rx := 7.05
	for sx in [lx, rx]:
		var ground_y := _terrain_height_offset(1.2, sx)
		# Poured concrete plinth footing seated deep into ground
		var foot := MeshInstance3D.new(); var fbm := BoxMesh.new(); fbm.size = Vector3(1.15, 1.8, 1.55)
		foot.mesh = fbm; foot.position = Vector3(sx, ground_y + 0.15, 0.0); foot.material_override = concrete; g.add_child(foot)
		# Twin steel truss tower columns + diagonal cross-bracing
		var top_y := 6.85
		for dz in [-0.42, 0.42]:
			_add_beam(g, Vector3(sx, ground_y + 0.85, dz), Vector3(sx, top_y, dz), 0.16, steel)
		for bay in range(5):
			var y0 := lerpf(ground_y + 1.0, top_y, float(bay) / 5.0)
			var y1 := lerpf(ground_y + 1.0, top_y, float(bay + 1) / 5.0)
			_add_beam(g, Vector3(sx, y0, -0.42), Vector3(sx, y0, 0.42), 0.10, steel)
			_add_beam(g, Vector3(sx, y0, -0.42), Vector3(sx, y1, 0.42), 0.08, steel)
		_add_beam(g, Vector3(sx, top_y, -0.42), Vector3(sx, top_y, 0.42), 0.12, steel)

	# Horizontal overhead space-frame lattice truss spanning the road
	for dy in [5.55, 6.75]:
		for dz in [-0.42, 0.42]:
			_add_beam(g, Vector3(lx, dy, dz), Vector3(rx, dy, dz), 0.14, steel)
	var bays := 10
	for bi in range(bays):
		var x0 := lerpf(lx, rx, float(bi) / bays)
		var x1 := lerpf(lx, rx, float(bi + 1) / bays)
		for dz in [-0.42, 0.42]:
			_add_beam(g, Vector3(x0, 5.55, dz), Vector3(x0, 6.75, dz), 0.08, steel)
			_add_beam(g, Vector3(x0, 5.55, dz), Vector3(x1, 6.75, dz), 0.07, steel)
		_add_beam(g, Vector3(x0, 5.55, -0.42), Vector3(x0, 5.55, 0.42), 0.08, steel)
		_add_beam(g, Vector3(x0, 6.75, -0.42), Vector3(x0, 6.75, 0.42), 0.08, steel)

	# Double-sided brushed aluminum motorsport signboard ("APEX PASS • SERPENT'S CLOVER") using full-UV QuadMesh!
	var back_plate := MeshInstance3D.new(); var bp_m := BoxMesh.new(); bp_m.size = Vector3(11.4, 1.56, 0.14)
	back_plate.mesh = bp_m; back_plate.position = Vector3(-0.05, 6.18, 0.48); back_plate.material_override = steel; g.add_child(back_plate)
	var sign_q := QuadMesh.new(); sign_q.size = Vector2(11.2, 1.50)
	var face_f := MeshInstance3D.new(); face_f.mesh = sign_q
	face_f.position = Vector3(-0.05, 6.18, 0.56); face_f.material_override = sign_mat; g.add_child(face_f)
	var face_b := MeshInstance3D.new(); face_b.mesh = sign_q
	face_b.position = Vector3(-0.05, 6.18, -0.56); face_b.rotation.y = PI; face_b.material_override = sign_mat; g.add_child(face_b)
	var back_plate_b := MeshInstance3D.new(); back_plate_b.mesh = bp_m
	back_plate_b.position = Vector3(-0.05, 6.18, -0.48); back_plate_b.material_override = steel; g.add_child(back_plate_b)

	# 5 subtle recessed warm amber racing downlight pods + F1-style start light housing
	var pod_mesh := BoxMesh.new(); pod_mesh.size = Vector3(0.46, 0.07, 0.22)
	for px in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		var pod := MeshInstance3D.new(); pod.mesh = pod_mesh
		pod.position = Vector3(px, 5.44, 0.0); pod.material_override = amber_pod; g.add_child(pod)
	# Compact overhead race start light bar mounted cleanly underneath signboard
	var bar_box := MeshInstance3D.new(); var bbm := BoxMesh.new(); bbm.size = Vector3(2.8, 0.34, 0.18)
	bar_box.mesh = bbm; bar_box.position = Vector3(0.0, 5.04, 0.48); bar_box.material_override = steel; g.add_child(bar_box)
	var dot_m := CylinderMesh.new(); dot_m.top_radius = 0.085; dot_m.bottom_radius = 0.085; dot_m.height = 0.08
	for dx in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var lt := MeshInstance3D.new(); lt.mesh = dot_m; lt.rotation.x = PI * 0.5
		lt.position = Vector3(dx, 5.04, 0.58); lt.material_override = start_red; g.add_child(lt)


func _build_corner_chevrons() -> void:
	# Authentic bolted matte-black & reflective amber chevron boards using full-UV QuadMesh on anchored dark steel posts!
	var face_q := QuadMesh.new(); face_q.size = Vector2(1.06, 0.66)
	var post_m := BoxMesh.new(); post_m.size = Vector3(0.08, 1.45, 0.08)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_texture = load("res://assets/textures_v15/chevron_board.png")
	cmat.metallic = 0.25; cmat.roughness = 0.38; cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pmat := StandardMaterial3D.new(); pmat.albedo_color = Color(0.14, 0.15, 0.16); pmat.metallic = 0.80; pmat.roughness = 0.42
	var b_xfs: Array[Transform3D] = []; var p_xfs: Array[Transform3D] = []
	for k in range(0, SAMPLE_N, 7):
		var c_val := loop_curv[k]
		if absf(c_val) > 0.0115:
			# f_prev.cross(f_next).y < 0 means right-hand turn -> outside bank is LEFT (-7.25)
			var outside_lat := -7.25 if c_val < 0.0 else 6.85
			var g_y := _terrain_height_offset(loop_s[k], outside_lat)
			var base := loop_pts[k] + loop_right[k] * outside_lat + Vector3.UP * g_y
			var b := Basis.looking_at(loop_tan[k], Vector3.UP)
			var bx := b.scaled(Vector3(-1.0 if c_val < 0.0 else 1.0, 1.0, 1.0))
			b_xfs.append(Transform3D(bx, base + Vector3.UP * 1.18 - loop_tan[k] * 0.06))
			p_xfs.append(Transform3D(b, base + Vector3.UP * 0.56))
	if b_xfs.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = face_q; mm.instance_count = b_xfs.size()
	var pm := MultiMesh.new(); pm.transform_format = MultiMesh.TRANSFORM_3D; pm.mesh = post_m; pm.instance_count = p_xfs.size()
	for i in range(b_xfs.size()):
		mm.set_instance_transform(i, b_xfs[i])
		pm.set_instance_transform(i, p_xfs[i])
	var mmi := MultiMeshInstance3D.new(); mmi.name = "CornerChevrons"; mmi.multimesh = mm; mmi.material_override = cmat; add_child(mmi)
	var pmmi := MultiMeshInstance3D.new(); pmmi.name = "ChevronPosts"; pmmi.multimesh = pm; pmmi.material_override = pmat; add_child(pmmi)


func _extract_glb_meshes(path: String) -> Array[Dictionary]:
	var inst := (load(path) as PackedScene).instantiate()
	var results: Array[Dictionary] = []
	_collect_meshes(inst, results, false)
	inst.queue_free()
	return results


func _extract_glb_centered(path: String, skip_substrs: Array[String] = []) -> Array[Dictionary]:
	var inst := (load(path) as PackedScene).instantiate()
	var results: Array[Dictionary] = []
	_collect_meshes(inst, results, true, skip_substrs)
	inst.queue_free()
	return results


func _collect_meshes(node: Node, out_list: Array[Dictionary], zero_origin: bool, skip_substrs: Array[String] = []) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var nm_low := String(node.name).to_lower()
		var skip := false
		for sub in skip_substrs:
			if sub in nm_low:
				skip = true; break
		if not skip:
			var t: Transform3D = node.transform
			if zero_origin:
				t.origin = Vector3.ZERO
			out_list.append({"name": node.name, "mesh": node.mesh, "transform": t})
	for ch in node.get_children():
		_collect_meshes(ch, out_list, zero_origin, skip_substrs)


func _spawn_mm(parts: Array[Dictionary], transforms: Array[Transform3D],
		mat_override: Material, cast_sh: bool, label: String, per_name_mats: Dictionary = {}, vis_end: float = 0.0, layer_bits: int = 1) -> void:
	if transforms.is_empty(): return
	if vis_end <= 0.0:
		for p in parts:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = p["mesh"]; mm.instance_count = transforms.size()
			for i in range(transforms.size()):
				mm.set_instance_transform(i, transforms[i] * (p["transform"] as Transform3D))
			var mmi := MultiMeshInstance3D.new(); mmi.name = "%s_%s" % [label, p["name"]]
			mmi.multimesh = mm
			mmi.layers = layer_bits
			if per_name_mats.has(p["name"]): mmi.material_override = per_name_mats[p["name"]]
			elif mat_override != null: mmi.material_override = mat_override
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
		return
	# Spatial 150m chunking so visibility_range_end culls distant cells cleanly for blazing 4GB Mobile speed!
	var cells: Dictionary = {}
	for xf in transforms:
		var key := Vector2i(int(floorf(xf.origin.x / 150.0)), int(floorf(xf.origin.z / 150.0)))
		if not cells.has(key): cells[key] = []
		cells[key].append(xf)
	for key in cells.keys():
		var bucket: Array = cells[key]
		for p in parts:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = p["mesh"]; mm.instance_count = bucket.size()
			for i in range(bucket.size()):
				mm.set_instance_transform(i, (bucket[i] as Transform3D) * (p["transform"] as Transform3D))
			var mmi := MultiMeshInstance3D.new(); mmi.name = "%s_%d_%d_%s" % [label, key.x, key.y, p["name"]]
			mmi.multimesh = mm
			mmi.layers = layer_bits
			if per_name_mats.has(p["name"]): mmi.material_override = per_name_mats[p["name"]]
			elif mat_override != null: mmi.material_override = mat_override
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = vis_end
			mmi.visibility_range_end_margin = 30.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(mmi)


func _spawn_variant_mm(variants: Array[Dictionary], transforms: Array[Transform3D],
		mat_override: Material, cast_sh: bool, label: String, vis_end: float = 0.0, layer_bits: int = 1) -> void:
	if variants.is_empty() or transforms.is_empty(): return
	var nv := variants.size()
	var buckets: Array = []
	for _vi in range(nv):
		var arr: Array[Transform3D] = []
		buckets.append(arr)
	for i in range(transforms.size()):
		(buckets[i % nv] as Array[Transform3D]).append(transforms[i])
	for vi in range(nv):
		var single: Array[Dictionary] = [variants[vi]]
		_spawn_mm(single, buckets[vi], mat_override, cast_sh, "%s_V%d" % [label, vi], {}, vis_end, layer_bits)


func _make_foliage_v18(tex_path: String, norm_path: String, arm_path: String, wind: float, tint: Color,
		ground_plant: float = 0.0, norm_depth: float = 0.40, alpha_cut: float = 0.34,
		alpha_luma: float = 0.0, desat_flw: float = 0.0, rough_base: float = 0.72, spec_base: float = 0.06) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/foliage_v18.gdshader")
	sm.set_shader_parameter("albedo_tex", load(tex_path))
	if norm_path != "":
		sm.set_shader_parameter("normal_tex", load(norm_path))
		sm.set_shader_parameter("has_normal", 1.0)
	else:
		sm.set_shader_parameter("has_normal", 0.0)
	if arm_path != "":
		sm.set_shader_parameter("arm_tex", load(arm_path))
		sm.set_shader_parameter("has_arm", 1.0)
	else:
		sm.set_shader_parameter("has_arm", 0.0)
	sm.set_shader_parameter("normal_depth", norm_depth)
	sm.set_shader_parameter("sun_dir", env_sun_dir)
	sm.set_shader_parameter("wind_strength", wind)
	sm.set_shader_parameter("tint_mod", tint)
	sm.set_shader_parameter("alpha_cutoff", alpha_cut)
	sm.set_shader_parameter("is_ground_plant", ground_plant)
	sm.set_shader_parameter("alpha_from_luma", alpha_luma)
	sm.set_shader_parameter("desaturate_flowers", desat_flw)
	sm.set_shader_parameter("roughness_base", rough_base)
	sm.set_shader_parameter("spec_base", spec_base)
	return sm


func save_mirror_debug(path: String) -> void:
	if mirror_vp_node == null: return
	var img := mirror_vp_node.get_texture().get_image()
	if img:
		img.save_png(path)
		print("SAVED_MIRROR_DEBUG: ", path, " (", img.get_width(), "x", img.get_height(), ")")


func _build_planar_mirror() -> void:
	# Real-time SubViewport planar mirror for the 5 curated puddles -> ZERO SSR stripes & real car/gantry reflections on 4GB Mobile!
	mirror_vp_node = SubViewport.new()
	mirror_vp_node.name = "PlanarMirrorVP"
	mirror_vp_node.size = Vector2i(512, 288) if mobile_4gb_mode else Vector2i(640, 360)
	mirror_vp_node.world_3d = get_viewport().world_3d
	mirror_vp_node.transparent_bg = false
	mirror_vp_node.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	mirror_vp_node.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	mirror_vp_node.msaa_3d = Viewport.MSAA_DISABLED
	mirror_vp_node.scaling_3d_scale = 1.0
	add_child(mirror_vp_node)

	mirror_cam = Camera3D.new()
	mirror_cam.name = "PlanarMirrorCam"
	# Layer 1 ONLY: cars, gantry, guardrails, curb, chevrons, boulders, fir trees, mountains & sky!
	# Excludes layer 2 (roads/terrain) & layer 3 (tiny undergrowth) -> ~85% faster Mobile planar mirror!
	mirror_cam.cull_mask = 1
	mirror_cam.near = 0.15
	mirror_cam.far = 2800.0
	mirror_cam.current = true
	mirror_vp_node.add_child(mirror_cam)

	if road_mat != null:
		road_mat.set_shader_parameter("mirror_tex", mirror_vp_node.get_texture())


func _update_planar_mirror() -> void:
	if mirror_cam == null or mirror_vp_node == null or road_mat == null:
		return
	var active_cam: Camera3D = null
	if aerial_cam != null and aerial_cam.current:
		road_mat.set_shader_parameter("has_mirror", 0.0)
		return
	for c in cameras:
		if c.current:
			active_cam = c
			break
	if active_cam == null:
		road_mat.set_shader_parameter("has_mirror", 0.0)
		return

	var n := track_up(car_s).normalized()
	var p_plane := track_center(car_s) + n * 0.03
	var cam_pos := active_cam.global_position
	var d_cam := (cam_pos - p_plane).dot(n)
	if d_cam < 0.08:
		road_mat.set_shader_parameter("has_mirror", 0.0)
		return
	var refl_pos := cam_pos - n * (2.0 * d_cam)
	var fwd := -active_cam.global_transform.basis.z.normalized()
	var refl_fwd := (fwd - n * (2.0 * fwd.dot(n))).normalized()

	mirror_cam.fov = active_cam.fov
	mirror_cam.near = active_cam.near
	mirror_cam.far = active_cam.far
	mirror_cam.look_at_from_position(refl_pos, refl_pos + refl_fwd, Vector3.UP)
	mirror_cam.force_update_transform()

	var view_inv := Projection(mirror_cam.global_transform.affine_inverse())
	var mirror_proj_view := mirror_cam.get_camera_projection() * view_inv
	road_mat.set_shader_parameter("mirror_vp", mirror_proj_view)
	road_mat.set_shader_parameter("has_mirror", 1.0)


func _build_photogrammetry_nature() -> void:
	# V18 Bark: real scanned deeply furrowed cinnamon-mossy conifer bark (pine_bark)!
	var bark_mat := StandardMaterial3D.new()
	bark_mat.albedo_texture = load("res://assets/textures_v18/pine_bark/pine_bark_diffuse.jpg")
	bark_mat.normal_enabled = true
	bark_mat.normal_texture = load("res://assets/textures_v18/pine_bark/pine_bark_nor_gl.jpg")
	bark_mat.normal_scale = 2.0; bark_mat.albedo_color = Color(0.84, 0.78, 0.72); bark_mat.roughness = 0.88

	# Approved V6.2-baked DELICATE LACY Douglas Fir boughs (velvety matte emerald — ZERO silver glare!)
	var bough_alb := "res://assets/textures_v18/fir_bough_v18_albedo.png"
	var bough_nrm := "res://assets/textures_v18/fir_bough_v18_normal.png"
	var bough_a := _make_foliage_v18(bough_alb, bough_nrm, "", 0.044, Color(0.82, 1.00, 0.72), 0.0, 0.38, 0.34, 0.0, 0.0, 0.76, 0.05)
	var bough_b := _make_foliage_v18(bough_alb, bough_nrm, "", 0.050, Color(0.72, 0.92, 0.66), 0.0, 0.38, 0.34, 0.0, 0.0, 0.78, 0.05)
	var bough_c := _make_foliage_v18(bough_alb, bough_nrm, "", 0.038, Color(0.78, 0.96, 0.68), 0.0, 0.38, 0.34, 0.0, 0.0, 0.76, 0.05)

	# 100% REAL CC0 POLYHAVEN PHOTOGRAMMETRIC UNDERGROWTH (ZERO cartoon triangle plants!)
	var ph_fern_mat := _make_foliage_v18(
		"res://assets/models_v2/ph_fern_fern_02_diff_1k.png",
		"res://assets/models_v2/ph_fern_fern_02_nor_gl_1k.jpg",
		"res://assets/models_v2/ph_fern_fern_02_arm_1k.jpg",
		0.050, Color(0.86, 1.04, 0.70), 1.0, 0.65, 0.01, 0.0, 0.0, 0.60, 0.10)
	var ph_shrub_mat := _make_foliage_v18(
		"res://assets/models_v2/ph_shrub_shrub_02_diff_1k.png",
		"res://assets/models_v2/ph_shrub_shrub_02_nor_gl_1k.jpg",
		"res://assets/models_v2/ph_shrub_shrub_02_arm_1k.jpg",
		0.036, Color(0.80, 0.96, 0.68), 1.0, 0.62, 0.01, 0.0, 0.0, 0.64, 0.08)
	var ph_grass_mat := _make_foliage_v18(
		"res://assets/models_v2/ph_grass_grass_medium_01_diff_1k.png",
		"res://assets/models_v2/ph_grass_grass_medium_01_nor_gl_1k.jpg",
		"res://assets/models_v2/ph_grass_grass_medium_01_arm_1k.jpg",
		0.072, Color(0.88, 1.02, 0.68), 1.0, 0.56, 0.22, 1.0, 0.0, 0.66, 0.08)
	var shrub03_mat := _make_foliage_v18(
		"res://assets/models_v18/shrub_03/textures/shrub_03_rgba_1k.png",
		"res://assets/models_v18/shrub_03/textures/shrub_03_nor_gl_1k.jpg",
		"res://assets/models_v18/shrub_03/textures/shrub_03_arm_1k.jpg",
		0.034, Color(0.84, 0.98, 0.70), 1.0, 0.58, 0.34, 0.0, 0.0, 0.64, 0.08)
	var grass02_mat := _make_foliage_v18(
		"res://assets/models_v18/grass_medium_02/textures/grass_medium_02_rgba_1k.png",
		"res://assets/models_v18/grass_medium_02/textures/grass_medium_02_nor_gl_1k.jpg",
		"res://assets/models_v18/grass_medium_02/textures/grass_medium_02_arm_1k.jpg",
		0.078, Color(0.92, 1.04, 0.70), 1.0, 0.54, 0.34, 0.0, 0.0, 0.66, 0.08)
	var bermuda_mat := _make_foliage_v18(
		"res://assets/models_v18/grass_bermuda_01/textures/grass_bermuda_01_rgba_1k.png",
		"res://assets/models_v18/grass_bermuda_01/textures/grass_bermuda_01_nor_gl_1k.jpg",
		"res://assets/models_v18/grass_bermuda_01/textures/grass_bermuda_01_arm_1k.jpg",
		0.064, Color(0.92, 1.04, 0.68), 1.0, 0.52, 0.32, 0.0, 0.0, 0.68, 0.07)
	var moss_mat := _make_foliage_v18(
		"res://assets/models_v18/moss_01/textures/moss_01_rgba_1k.png",
		"res://assets/models_v18/moss_01/textures/moss_01_nor_gl_1k.jpg",
		"res://assets/models_v18/moss_01/textures/moss_01_arm_1k.jpg",
		0.015, Color(0.76, 1.02, 0.56), 1.0, 0.68, 0.26, 0.0, 0.0, 0.78, 0.06)
	var nettle_mat := _make_foliage_v18(
		"res://assets/models_v18/nettle_plant/textures/nettle_plant_rgba_1k.png",
		"res://assets/models_v18/nettle_plant/textures/nettle_plant_nor_gl_1k.jpg",
		"res://assets/models_v18/nettle_plant/textures/nettle_plant_arm_1k.jpg",
		0.048, Color(0.82, 0.98, 0.68), 1.0, 0.60, 0.34, 0.0, 0.0, 0.66, 0.08)
	var peri_mat := _make_foliage_v18(
		"res://assets/models_v18/periwinkle_plant/textures/periwinkle_plant_rgba_1k.png",
		"res://assets/models_v18/periwinkle_plant/textures/periwinkle_plant_nor_gl_1k.jpg",
		"res://assets/models_v18/periwinkle_plant/textures/periwinkle_plant_arm_1k.jpg",
		0.042, Color(0.88, 0.98, 0.80), 1.0, 0.58, 0.34, 0.0, 1.0, 0.62, 0.09)

	# Load V18 real-time Douglas Firs + ultra-lean centered CC0 Polyhaven LOD GLBs!
	var fir_a := _extract_glb_meshes("res://assets/models_v18_trees/fir_v18_a.glb")
	var fir_b := _extract_glb_meshes("res://assets/models_v18_trees/fir_v18_b.glb")
	var fir_c := _extract_glb_meshes("res://assets/models_v18_trees/fir_v18_c.glb")
	var b1m := _extract_glb_meshes("res://assets/models_v18_lods/ph_boulder_01_lod.glb")
	var b2m := _extract_glb_meshes("res://assets/models_v18_lods/ph_boulder_02_lod.glb")
	var b3m := _extract_glb_meshes("res://assets/models_v18_lods/ph_boulder_03_lod.glb")
	var rock_lod := _extract_glb_centered("res://assets/models_v18_lods/rock_moss_set_01_lod.glb")
	var bark_lod := _extract_glb_centered("res://assets/models_v18_lods/bark_debris_01_lod.glb")
	var ph_ferns_v := _extract_glb_centered("res://assets/models_v18_lods/ph_fern_lod.glb")
	var ph_shrubs_v := _extract_glb_centered("res://assets/models_v18_lods/ph_shrub_lod.glb")
	var shrub03_v := _extract_glb_centered("res://assets/models_v18_lods/shrub_03_lod.glb")
	var ph_grass_v := _extract_glb_centered("res://assets/models_v18_lods/ph_grass_lod.glb")
	var grass02_v := _extract_glb_centered("res://assets/models_v18_lods/grass_medium_02_lod.glb")
	var bermuda_v := _extract_glb_centered("res://assets/models_v18_lods/grass_bermuda_01_lod.glb", ["dead", "seedling"])
	var moss_v := _extract_glb_centered("res://assets/models_v18_lods/moss_01_lod.glb")
	var nettle_v := _extract_glb_centered("res://assets/models_v18_lods/nettle_plant_lod.glb")
	var peri_v := _extract_glb_centered("res://assets/models_v18_lods/periwinkle_plant_lod.glb")

	var tr_a: Array[Transform3D] = []; var tr_b: Array[Transform3D] = []; var tr_c: Array[Transform3D] = []
	var vt_a: Array[Transform3D] = []; var vt_b: Array[Transform3D] = []; var vt_c: Array[Transform3D] = []
	var b1: Array[Transform3D] = []; var b2: Array[Transform3D] = []; var b3: Array[Transform3D] = []
	var scr: Array[Transform3D] = []; var bkd: Array[Transform3D] = []
	var pf: Array[Transform3D] = []; var ps: Array[Transform3D] = []; var s3: Array[Transform3D] = []
	var pg: Array[Transform3D] = []; var g2: Array[Transform3D] = []; var gb: Array[Transform3D] = []
	var ms: Array[Transform3D] = []; var nt: Array[Transform3D] = []; var pw: Array[Transform3D] = []

	# Tight 150m chunks + ultra-lean LODs let Mobile 4GB render an INSANELY lush Hoh-Rainforest carpet!
	var n_trees := 1850 if mobile_4gb_mode else 2250
	var n_valley_trees := 1650 if mobile_4gb_mode else 2200
	var n_boulders := 1550 if mobile_4gb_mode else 2000
	var n_scree := 3400 if mobile_4gb_mode else 4400
	var n_bark := 680 if mobile_4gb_mode else 900
	var n_ph_ferns := 8600 if mobile_4gb_mode else 11200
	var n_shrubs_each := 1900 if mobile_4gb_mode else 2500
	var n_ph_grass := 6200 if mobile_4gb_mode else 8200
	var n_grass02 := 8800 if mobile_4gb_mode else 11200
	var n_bermuda := 7200 if mobile_4gb_mode else 9000
	var n_moss := 8600 if mobile_4gb_mode else 11000
	var n_nettle := 3200 if mobile_4gb_mode else 4200
	var n_peri := 2600 if mobile_4gb_mode else 3600

	for i in range(n_trees):
		var s := rng.randf_range(0.0, total_len)
		var is_left := rng.randf() < 0.60
		var lat := rng.randf_range(-34.0, -11.4) if is_left else rng.randf_range(15.0, 35.5)
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - 0.85
		if _is_near_any_road(p, 11.2) or _is_near_cam(p, 5.5): continue
		var sc := rng.randf_range(0.78, 1.40)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc * 0.96, sc * rng.randf_range(0.98, 1.24), sc * 0.96)), p)
		var pk := rng.randi() % 3
		if pk == 0: tr_a.append(xf)
		elif pk == 1: tr_b.append(xf)
		else: tr_c.append(xf)

	# Dense valley floor evergreen forest sea (cast_sh=false -> zero shadow-map cost!)
	for i in range(n_valley_trees):
		var ang := rng.randf_range(0.0, TAU)
		var rad := lerpf(60.0, 780.0, pow(rng.randf(), 0.72))
		var vx := 340.0 + cos(ang) * rad
		var vz := -40.0 + sin(ang) * rad
		var vp := Vector3(vx, 0.0, vz)
		if _is_near_any_road(vp, 40.0): continue
		vp.y = _valley_height(vx, vz) - 1.2
		var vsc := rng.randf_range(0.98, 1.65)
		var vxf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(vsc * 1.05, vsc * rng.randf_range(1.00, 1.28), vsc * 1.05)), vp)
		var vpk := rng.randi() % 3
		if vpk == 0: vt_a.append(vxf)
		elif vpk == 1: vt_b.append(vxf)
		else: vt_c.append(vxf)

	# Real CC0 Polyhaven mossy granite boulders (keeping native 1K PBR mossy rock material!)
	for i in range(n_boulders):
		var s := rng.randf_range(0.0, total_len)
		var lat := 0.0; var sc := 0.0; var sink := 0.0
		if i < int(n_boulders * 0.45):
			lat = rng.randf_range(-8.8, -5.50) if rng.randf() < 0.80 else rng.randf_range(6.45, 8.60)
			sc = rng.randf_range(0.28, 0.65); sink = sc * 0.44
		else:
			lat = rng.randf_range(-19.5, -8.8) if rng.randf() < 0.85 else rng.randf_range(8.0, 14.5)
			sc = rng.randf_range(0.85, 1.90); sink = sc * 0.56
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - sink
		if _is_near_any_road(p, 5.25) or _is_near_cam(p, 2.2): continue
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc * rng.randf_range(0.95, 1.32), sc * rng.randf_range(0.75, 1.15), sc * rng.randf_range(0.95, 1.32))), p)
		var pick := rng.randi() % 3
		if pick == 0: b1.append(xf)
		elif pick == 1: b2.append(xf)
		else: b3.append(xf)

	# Real CC0 Polyhaven rock_moss_set_01 small angular scree & shoulder stones hugging BOTH curb & guardrail!
	for i in range(n_scree):
		var s := rng.randf_range(0.0, total_len)
		var lat := rng.randf_range(-12.2, -5.28) if rng.randf() < 0.72 else rng.randf_range(5.28, 9.4)
		var p := track_center(s) + track_right(s) * lat
		var sc := rng.randf_range(0.12, 0.30)
		p.y += _terrain_height_offset(s, lat) - sc * 0.30
		if _is_near_any_road(p, 5.12) or _is_near_cam(p, 1.9): continue
		scr.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc * rng.randf_range(0.85, 1.25), sc * rng.randf_range(0.72, 1.05), sc * rng.randf_range(0.85, 1.25))), p))

	# Real CC0 fallen weathered conifer bark debris chunks near mossy toes!
	for i in range(n_bark):
		var s := rng.randf_range(0.0, total_len)
		var lat := rng.randf_range(-13.8, -6.95) if rng.randf() < 0.82 else rng.randf_range(6.6, 10.5)
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - 0.01
		if _is_near_any_road(p, 6.15) or _is_near_cam(p, 2.0): continue
		var sc := rng.randf_range(1.15, 2.25)
		bkd.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * 0.90, sc)), p))

	# Real CC0 Polyhaven sword ferns (ph_fern_02_a..d) -> DENSE interlocking bank carpet!
	for i in range(n_ph_ferns):
		var s := rng.randf_range(0.0, total_len)
		var is_left := rng.randf() < 0.78
		var lat := rng.randf_range(-14.6, -6.90) if is_left else rng.randf_range(6.35, 11.2)
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - 0.02
		if _is_near_any_road(p, 6.15) or _is_near_cam(p, 2.0): continue
		var sc := rng.randf_range(1.85, 3.20)
		pf.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.92, 1.32), sc)), p))

	# Real CC0 woodland shrubs (ph_shrub_02 + shrub_03) anchoring bank slopes & boulder toes!
	for i in range(n_shrubs_each * 2):
		var s := rng.randf_range(0.0, total_len)
		var is_left := rng.randf() < 0.78
		var lat := rng.randf_range(-16.5, -6.88) if is_left else rng.randf_range(6.75, 12.8)
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - 0.05
		if _is_near_any_road(p, 6.35) or _is_near_cam(p, 2.2): continue
		if i % 2 == 0:
			var sc := rng.randf_range(1.18, 2.05)
			ps.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), p))
		else:
			var sc3 := rng.randf_range(2.85, 4.65)
			s3.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc3, sc3 * rng.randf_range(0.90, 1.20), sc3)), p))

	# Real CC0 meadow & alpine grasses carpeting left slopes AND hugging right guardrail posts!
	for i in range(n_ph_grass):
		var s := rng.randf_range(0.0, total_len)
		var is_left := rng.randf() < 0.74
		var lat := rng.randf_range(-14.6, -6.80) if is_left else rng.randf_range(5.45, 10.6)
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - 0.02
		if _is_near_any_road(p, 5.25) or _is_near_cam(p, 1.9): continue
		var sc := rng.randf_range(2.05, 3.35) if is_left else rng.randf_range(1.25, 1.95)
		pg.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc * rng.randf_range(0.95, 1.28), sc * rng.randf_range(0.90, 1.26), sc)), p))

	for i in range(n_grass02):
		var s := rng.randf_range(0.0, total_len)
		var is_left := rng.randf() < 0.70
		var lat := rng.randf_range(-14.8, -5.58) if is_left else rng.randf_range(5.35, 10.4)
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - 0.02
		if _is_near_any_road(p, 5.20) or _is_near_cam(p, 1.9): continue
		var sc := rng.randf_range(2.55, 4.35) if is_left else rng.randf_range(1.35, 2.15)
		g2.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc * rng.randf_range(0.95, 1.28), sc * rng.randf_range(0.88, 1.24), sc)), p))

	for i in range(n_bermuda):
		var s := rng.randf_range(0.0, total_len)
		var is_left := rng.randf() < 0.62
		var lat := rng.randf_range(-12.5, -5.55) if is_left else rng.randf_range(5.20, 8.6)
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - 0.01
		if _is_near_any_road(p, 5.15) or _is_near_cam(p, 1.8): continue
		var sc := rng.randf_range(3.1, 4.9) if is_left else rng.randf_range(2.1, 3.2)
		gb.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc * rng.randf_range(1.0, 1.35), sc * rng.randf_range(0.85, 1.18), sc)), p))

	# Real CC0 lush velvety moss cushions densely lining ditch rims, banks & right shoulder (clear of curb concrete!)
	for i in range(n_moss):
		var s := rng.randf_range(0.0, total_len)
		var lat := rng.randf_range(-12.8, -5.56) if rng.randf() < 0.74 else rng.randf_range(5.24, 8.4)
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - 0.01
		if _is_near_any_road(p, 5.16) or _is_near_cam(p, 1.8): continue
		var sc := rng.randf_range(18.0, 32.0)
		ms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc * rng.randf_range(0.9, 1.35), sc * rng.randf_range(0.68, 1.12), sc)), p))

	# Real CC0 woodland stinging nettle + periwinkle alpine blooms (lavender-white desaturated petals!)
	for i in range(n_nettle):
		var s := rng.randf_range(0.0, total_len)
		var lat := rng.randf_range(-14.2, -6.92) if rng.randf() < 0.78 else rng.randf_range(6.45, 10.6)
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - 0.02
		if _is_near_any_road(p, 6.18) or _is_near_cam(p, 2.0): continue
		var sc := rng.randf_range(3.4, 5.5)
		nt.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.92, 1.22), sc)), p))

	for i in range(n_peri):
		var s := rng.randf_range(0.0, total_len)
		var lat := rng.randf_range(-13.8, -6.92) if rng.randf() < 0.80 else rng.randf_range(6.55, 9.8)
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - 0.02
		if _is_near_any_road(p, 6.18) or _is_near_cam(p, 2.0): continue
		var sc := rng.randf_range(2.4, 3.7)
		pw.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.90, 1.18), sc)), p))

	# Tri-planar dark damp mossy basalt granite material for rocks & scree (eliminates ALL decimation UV seams!)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.28, 0.32, 0.27)
	rock_mat.albedo_texture = load(_tex_path("res://assets/textures_v10/mossy_rock_diffuse.jpg", "res://assets/textures_mobile/mossy_rock_diffuse.jpg"))
	rock_mat.normal_enabled = true
	rock_mat.normal_texture = load(_tex_path("res://assets/textures_v10/mossy_rock_nor_gl.jpg", "res://assets/textures_mobile/mossy_rock_nor_gl.jpg"))
	rock_mat.normal_scale = 2.4; rock_mat.roughness = 0.84; rock_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	rock_mat.uv1_triplanar = true; rock_mat.uv1_scale = Vector3(0.55, 0.55, 0.55)

	var ug_vis := 165.0 if mobile_4gb_mode else 260.0
	var micro_vis := 125.0 if mobile_4gb_mode else 210.0
	print("V18_FLORA_COUNTS: trees=", tr_a.size()+tr_b.size()+tr_c.size(),
		" valley_trees=", vt_a.size()+vt_b.size()+vt_c.size(),
		" boulders=", b1.size()+b2.size()+b3.size(), " scree=", scr.size(), " bark=", bkd.size(),
		" ferns=", pf.size(), " shrubs=", ps.size()+s3.size(),
		" grass=", pg.size()+g2.size()+gb.size(), " moss=", ms.size(),
		" nettle=", nt.size(), " periwinkle=", pw.size())

	# Layer 1: hero roadside trees & boulders (visible in both main camera AND planar puddle mirror!)
	_spawn_mm(fir_a, tr_a, null, true, "FirV18_A", {"Trunk": bark_mat, "Foliage": bough_a}, 0.0, 1)
	_spawn_mm(fir_b, tr_b, null, true, "FirV18_B", {"Trunk": bark_mat, "Foliage": bough_b}, 0.0, 1)
	_spawn_mm(fir_c, tr_c, null, true, "FirV18_C", {"Trunk": bark_mat, "Foliage": bough_c}, 0.0, 1)
	# Distant valley canopy trees (NO shadow-map cost -> rich endless alpine forest on 4GB Mobile!)
	_spawn_mm(fir_a, vt_a, null, false, "ValleyFir_A", {"Trunk": bark_mat, "Foliage": bough_a}, 0.0, 4)
	_spawn_mm(fir_b, vt_b, null, false, "ValleyFir_B", {"Trunk": bark_mat, "Foliage": bough_b}, 0.0, 4)
	_spawn_mm(fir_c, vt_c, null, false, "ValleyFir_C", {"Trunk": bark_mat, "Foliage": bough_c}, 0.0, 4)
	_spawn_mm(b1m, b1, rock_mat, true, "BoulderPH_A", {}, 0.0, 1)
	_spawn_mm(b2m, b2, rock_mat, true, "BoulderPH_B", {}, 0.0, 1)
	_spawn_mm(b3m, b3, rock_mat, true, "BoulderPH_C", {}, 0.0, 1)
	# Layer 3 (4): lush rainforest undergrowth (main camera ONLY -> 85% lighter planar mirror!)
	_spawn_variant_mm(rock_lod, scr, rock_mat, false, "ScreePH", ug_vis, 4)
	_spawn_variant_mm(bark_lod, bkd, null, false, "BarkPH", micro_vis, 4)
	_spawn_variant_mm(ph_ferns_v, pf, ph_fern_mat, false, "FernPH", ug_vis, 4)
	_spawn_variant_mm(ph_shrubs_v, ps, ph_shrub_mat, false, "ShrubPH02", ug_vis + 50.0, 1)
	_spawn_variant_mm(shrub03_v, s3, shrub03_mat, false, "ShrubPH03", ug_vis + 50.0, 4)
	_spawn_variant_mm(ph_grass_v, pg, ph_grass_mat, false, "GrassPH01", micro_vis + 40.0, 4)
	_spawn_variant_mm(grass02_v, g2, grass02_mat, false, "GrassPH02", micro_vis + 40.0, 4)
	_spawn_variant_mm(bermuda_v, gb, bermuda_mat, false, "GrassBermudaPH", micro_vis, 4)
	_spawn_variant_mm(moss_v, ms, moss_mat, false, "MossPH", micro_vis, 4)
	_spawn_variant_mm(nettle_v, nt, nettle_mat, false, "NettlePH", micro_vis + 25.0, 4)
	_spawn_variant_mm(peri_v, pw, peri_mat, false, "PeriwinklePH", micro_vis + 25.0, 4)


func _build_rain_streaks() -> void:
	var q := QuadMesh.new(); q.size = Vector2(1.0, 1.0)
	var rmat := ShaderMaterial.new(); rmat.shader = load("res://shaders/rain_streak_v12.gdshader")
	rmat.set_shader_parameter("streak_tex", load("res://assets/textures_v12/rain_streak.png"))
	rmat.set_shader_parameter("opacity", 0.11)
	var count := 90
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q; mm.instance_count = count
	for i in range(count):
		var s := rng.randf_range(0.0, 65.0)
		var p := track_center(s) + track_right(s) * rng.randf_range(-8.5, 8.5) + Vector3.UP * rng.randf_range(0.6, 8.5)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
	var mmi := MultiMeshInstance3D.new(); mmi.name = "RainStreaks"
	mmi.multimesh = mm; mmi.material_override = rmat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _upgrade_ferrari_materials(node: Node, mats: Dictionary) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var m: Mesh = node.mesh; var nm: String = node.name.to_lower()
		for s in range(m.get_surface_count()):
			var sm: Material = m.surface_get_material(s)
			var mname: String = sm.resource_name if sm else ""
			if "Body_Color" in mname: node.set_surface_override_material(s, mats["paint"])
			elif "Carbon" in mname: node.set_surface_override_material(s, mats["carbon"])
			elif "Honeycomb_Grill" in mname: node.set_surface_override_material(s, mats["grill"])
			elif "Taillight_LED_Ruby" in mname: node.set_surface_override_material(s, mats["led_ruby"])
			elif "Taillight_Clear_Smoke" in mname: node.set_surface_override_material(s, mats["tail_glass"])
			elif "Rear_Reflector_Ruby" in mname: node.set_surface_override_material(s, mats["refl_ruby"])
			elif "Dark_Chrome_Bowl" in mname: node.set_surface_override_material(s, mats["dark_chrome"])
			elif "Taillight_Bezel_Black" in mname: node.set_surface_override_material(s, mats["bezel_black"])
			elif "License_Plate_Apex" in mname: node.set_surface_override_material(s, mats["plate"])
			elif "Plate_Frame_Black" in mname: node.set_surface_override_material(s, mats["trim_black"])
			elif "Plate_LED_White" in mname: node.set_surface_override_material(s, mats["plate_led"])
			elif "Glass" in mname and "Taillight" not in mname and "Projector" not in mname: node.set_surface_override_material(s, mats["glass"])
			elif "Taillight_Glass" in mname: node.set_surface_override_material(s, mats["led_ruby"])
			elif "Projector_Glass" in mname: node.set_surface_override_material(s, mats["head"])
			elif "Tires" in mname: node.set_surface_override_material(s, mats["tire"])
			elif "metal_gray" in mname:
				if "rim" in nm or "wheel" in nm: node.set_surface_override_material(s, mats["bronze"])
				elif "brake" in nm: node.set_surface_override_material(s, mats["rotor"])
				else: node.set_surface_override_material(s, mats["dark_metal"])
			elif "metal_chrome" in mname: node.set_surface_override_material(s, mats["chrome"])
			elif "Ferrari_Yellow" in mname: node.set_surface_override_material(s, mats["yellow"])
			elif "Leather_red" in mname: node.set_surface_override_material(s, mats["leather_tan"])
			elif "Leather" in mname or "Interior" in mname or "Carpet" in mname: node.set_surface_override_material(s, mats["interior_dark"])
			elif "plastic_gray" in mname: node.set_surface_override_material(s, mats["trim_black"])
	for ch in node.get_children():
		_upgrade_ferrari_materials(ch, mats)


func _build_active_car() -> void:
	car_wheel_nodes.clear()
	if car_body != null and is_instance_valid(car_body):
		car_body.queue_free()
		car_body = null
	if car_root == null:
		car_root = Node3D.new(); car_root.name = "HeroCar"; add_child(car_root)
		car_tilt_pivot = Node3D.new(); car_tilt_pivot.name = "CarTiltPivot"; car_root.add_child(car_tilt_pivot)
		var sp_shader := load("res://shaders/mist_card.gdshader")
		for side in [-1.0, 1.0]:
			var sm := ShaderMaterial.new(); sm.shader = sp_shader
			sm.set_shader_parameter("fog_color", Color(0.76, 0.80, 0.86))
			sm.set_shader_parameter("warm_color", Color(0.96, 0.86, 0.74))
			sm.set_shader_parameter("opacity", 0.055)
			sm.set_shader_parameter("warm_mix", 0.20)
			var q := QuadMesh.new(); q.size = Vector2(0.82, 0.36)
			var mi := MeshInstance3D.new(); mi.mesh = q
			mi.position = Vector3(side * 0.90, 0.14, 2.55)
			mi.rotation.y = deg_to_rad(side * 16.0)
			mi.material_override = sm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			car_tilt_pivot.add_child(mi)
	if active_car == "porsche":
		_build_porsche()
	elif active_car == "superbird":
		_build_superbird()
	elif active_car == "m4":
		_build_m4()
	elif active_car == "db12":
		_build_db12()
	elif active_car == "corvette":
		_build_corvette()
	elif active_car == "sc18":
		_build_sc18()
	else:
		_build_ferrari()
	if car_body != null and car_body.get_parent() == car_root:
		car_root.remove_child(car_body)
		car_tilt_pivot.add_child(car_body)


func _upgrade_porsche_materials(node: Node, mats: Dictionary) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var m: Mesh = node.mesh; var nm: String = node.name.to_lower()
		for s in range(m.get_surface_count()):
			var sm: Material = m.surface_get_material(s)
			var mname: String = sm.resource_name if sm else ""
			if "boot.003" in nm or "boot_003" in nm:
				node.set_surface_override_material(s, mats["rear_badge"])
			elif "Porsche_Paint_Yellow" in mname: node.set_surface_override_material(s, mats["paint"])
			elif "Porsche_Lightbar_Ruby" in mname: node.set_surface_override_material(s, mats["lightbar"])
			elif "Porsche_Crest" in mname: node.set_surface_override_material(s, mats["crest"])
			elif "Porsche_Plate_Frame" in mname: node.set_surface_override_material(s, mats["plate_frame"])
			elif "Porsche_Plate_LED" in mname: node.set_surface_override_material(s, mats["plate_led"])
			elif "Porsche_Plate" in mname: node.set_surface_override_material(s, mats["plate"])
			elif "Porsche_Tire_Rubber" in mname: node.set_surface_override_material(s, mats["tire"])
			elif "Porsche_Rim_Forged" in mname: node.set_surface_override_material(s, mats["rim"])
			elif "Porsche_Brake_Rotor" in mname: node.set_surface_override_material(s, mats["rotor"])
			elif "Porsche_Caliper_Yellow" in mname: node.set_surface_override_material(s, mats["caliper"])
			elif "Porsche_Exhaust_Ti" in mname: node.set_surface_override_material(s, mats["exhaust_ti"])
			elif "Porsche_Exhaust_Soot" in mname: node.set_surface_override_material(s, mats["soot"])
			elif "Porsche_Gloss_Black" in mname: node.set_surface_override_material(s, mats["gloss_black"])
			elif "Porsche_Dark_Chrome_Bowl" in mname: node.set_surface_override_material(s, mats["dark_bowl"])
			elif "Porsche_Carbon" in mname: node.set_surface_override_material(s, mats["carbon"])
			elif "Porsche_Wheel_Cap" in mname: node.set_surface_override_material(s, mats["wheel_cap"])
			elif "Porsche_Chrome" in mname: node.set_surface_override_material(s, mats["chrome"])
			elif "Porsche_Headlight_LED" in mname: node.set_surface_override_material(s, mats["head"])
			elif "Porsche_Glass_Clear" in mname: node.set_surface_override_material(s, mats["glass_clear"])
			elif "Porsche_Window_Glass" in mname: node.set_surface_override_material(s, mats["window"])
			elif "Porsche_Plastic_Satin" in mname: node.set_surface_override_material(s, mats["plastic"])
			elif "Porsche_Full_Black" in mname: node.set_surface_override_material(s, mats["black"])
	for ch in node.get_children():
		_upgrade_porsche_materials(ch, mats)


func _build_porsche() -> void:
	var paint_mat := ShaderMaterial.new()
	paint_mat.shader = load("res://shaders/car_paint_porsche_yellow.gdshader")
	paint_mat.set_shader_parameter("rain_normal", load(_tex_path("res://assets/textures_v12/rain_droplets_normal.png", "res://assets/textures_mobile/rain_droplets_normal.png")))
	paint_mat.set_shader_parameter("rain_mask", load(_tex_path("res://assets/textures_v12/rain_droplets_mask.png", "res://assets/textures_mobile/rain_droplets_mask.png")))

	var tex_shiny_base := load("res://assets/textures_porsche/tex_shiny_baseColor.png")
	var tex_shiny_em := load("res://assets/textures_porsche/tex_shiny_emissive.png")

	var lightbar_mat := ShaderMaterial.new()
	lightbar_mat.shader = load("res://shaders/porsche_taillight.gdshader")
	lightbar_mat.set_shader_parameter("base_tex", tex_shiny_base)
	lightbar_mat.set_shader_parameter("emissive_tex", tex_shiny_em)
	lightbar_mat.set_shader_parameter("emission_strength", 3.1)

	# Floating satin-black Porsche SportDesign lettering straight on Racing Yellow paint!
	var rear_badge_mat := StandardMaterial3D.new()
	rear_badge_mat.albedo_color = Color(0.055, 0.058, 0.065)
	rear_badge_mat.albedo_texture = tex_shiny_base
	rear_badge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	rear_badge_mat.alpha_scissor_threshold = 0.28
	rear_badge_mat.metallic = 0.72; rear_badge_mat.roughness = 0.22
	rear_badge_mat.clearcoat_enabled = true; rear_badge_mat.clearcoat = 0.85; rear_badge_mat.clearcoat_roughness = 0.08
	rear_badge_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var crest_mat := StandardMaterial3D.new()
	crest_mat.albedo_texture = load("res://assets/textures_porsche/logo_baseColor.png")
	crest_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	crest_mat.alpha_scissor_threshold = 0.35
	crest_mat.metallic = 0.58; crest_mat.roughness = 0.14
	crest_mat.clearcoat_enabled = true; crest_mat.clearcoat = 1.0; crest_mat.clearcoat_roughness = 0.02

	var plate_mat := StandardMaterial3D.new()
	plate_mat.albedo_color = Color(0.84, 0.86, 0.85)
	plate_mat.albedo_texture = load("res://assets/textures_porsche/license_plate_apex_911.png")
	plate_mat.normal_enabled = true
	plate_mat.normal_texture = load("res://assets/textures_porsche/license_plate_apex_911_normal.png")
	plate_mat.normal_scale = 1.25
	plate_mat.metallic = 0.36; plate_mat.roughness = 0.28
	plate_mat.clearcoat_enabled = true; plate_mat.clearcoat = 0.45; plate_mat.clearcoat_roughness = 0.10

	var plate_frame := StandardMaterial3D.new()
	plate_frame.albedo_color = Color(0.018, 0.020, 0.024); plate_frame.metallic = 0.45; plate_frame.roughness = 0.28
	plate_frame.clearcoat_enabled = true; plate_frame.clearcoat = 0.65; plate_frame.clearcoat_roughness = 0.14

	var plate_led := StandardMaterial3D.new()
	plate_led.albedo_color = Color(0.75, 0.80, 0.88); plate_led.emission_enabled = true
	plate_led.emission = Color(0.95, 0.96, 1.0); plate_led.emission_energy_multiplier = 1.8

	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.020, 0.022, 0.026)
	tire_mat.normal_enabled = true
	tire_mat.normal_texture = load("res://assets/textures_porsche/rubber_normal.png")
	tire_mat.normal_scale = 1.5
	tire_mat.roughness_texture = load("res://assets/textures_porsche/rubber_metallicRoughness.png")
	tire_mat.roughness = 0.26; tire_mat.metallic = 0.05

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.54, 0.56, 0.60)  # Crisp Porsche Satin Silver-Platinum forged alloy
	rim_mat.metallic = 0.96; rim_mat.roughness = 0.16
	rim_mat.clearcoat_enabled = true; rim_mat.clearcoat = 0.78; rim_mat.clearcoat_roughness = 0.05

	var rotor_mat := StandardMaterial3D.new()
	rotor_mat.albedo_color = Color(1.25, 1.25, 1.30)
	rotor_mat.albedo_texture = load("res://assets/textures_porsche/rotor_drilled_albedo.png")
	rotor_mat.normal_enabled = true
	rotor_mat.normal_texture = load("res://assets/textures_porsche/rotor_drilled_normal.png")
	rotor_mat.normal_scale = 1.35
	rotor_mat.roughness_texture = load("res://assets/textures_porsche/rotor_drilled_rough.png")
	rotor_mat.metallic = 0.88; rotor_mat.roughness = 0.30

	var caliper_mat := StandardMaterial3D.new()
	caliper_mat.albedo_color = Color(1.0, 0.76, 0.005)
	caliper_mat.metallic = 0.08; caliper_mat.roughness = 0.11
	caliper_mat.clearcoat_enabled = true; caliper_mat.clearcoat = 1.0; caliper_mat.clearcoat_roughness = 0.015

	var exhaust_ti := StandardMaterial3D.new()
	exhaust_ti.albedo_texture = load("res://assets/textures_porsche/titanium_exhaust_tint.png")
	exhaust_ti.metallic = 0.98; exhaust_ti.roughness = 0.13
	exhaust_ti.clearcoat_enabled = true; exhaust_ti.clearcoat = 0.55; exhaust_ti.clearcoat_roughness = 0.06

	var soot_mat := StandardMaterial3D.new()
	soot_mat.albedo_color = Color(0.007, 0.007, 0.008); soot_mat.roughness = 0.95; soot_mat.metallic = 0.04

	var gloss_black := StandardMaterial3D.new()
	gloss_black.albedo_color = Color(0.014, 0.016, 0.020); gloss_black.metallic = 0.62; gloss_black.roughness = 0.075
	gloss_black.clearcoat_enabled = true; gloss_black.clearcoat = 1.0; gloss_black.clearcoat_roughness = 0.014

	var dark_bowl := StandardMaterial3D.new()
	dark_bowl.albedo_color = Color(0.045, 0.049, 0.056); dark_bowl.metallic = 0.96; dark_bowl.roughness = 0.13

	var carbon_mat := StandardMaterial3D.new()
	carbon_mat.albedo_texture = load("res://assets/textures/carbon_albedo.png")
	carbon_mat.normal_enabled = true; carbon_mat.normal_texture = load("res://assets/textures/carbon_normal.png")
	carbon_mat.normal_scale = 1.25; carbon_mat.uv1_scale = Vector3(6, 6, 6)
	carbon_mat.metallic = 0.30; carbon_mat.roughness = 0.15
	carbon_mat.clearcoat_enabled = true; carbon_mat.clearcoat = 1.0; carbon_mat.clearcoat_roughness = 0.035

	var wheel_cap := StandardMaterial3D.new()
	wheel_cap.albedo_texture = load("res://assets/textures_porsche/wheel_center_cap.png")
	wheel_cap.metallic = 0.54; wheel_cap.roughness = 0.15
	wheel_cap.clearcoat_enabled = true; wheel_cap.clearcoat = 1.0; wheel_cap.clearcoat_roughness = 0.025

	var chrome_mat := StandardMaterial3D.new()
	chrome_mat.albedo_color = Color(0.90, 0.92, 0.95); chrome_mat.metallic = 1.0; chrome_mat.roughness = 0.06

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.95, 0.98, 1.0); head_mat.emission_enabled = true
	head_mat.emission = Color(0.94, 0.97, 1.0); head_mat.emission_energy_multiplier = 4.8; head_mat.roughness = 0.04

	var glass_clear := StandardMaterial3D.new()
	glass_clear.albedo_color = Color(0.86, 0.90, 0.94, 0.20); glass_clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_clear.metallic = 0.22; glass_clear.roughness = 0.015
	glass_clear.clearcoat_enabled = true; glass_clear.clearcoat = 1.0; glass_clear.clearcoat_roughness = 0.01

	var window_mat := StandardMaterial3D.new()
	window_mat.albedo_color = Color(0.03, 0.045, 0.055, 0.56); window_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	window_mat.normal_enabled = true
	window_mat.normal_texture = load(_tex_path("res://assets/textures_v12/rain_droplets_normal.png", "res://assets/textures_mobile/rain_droplets_normal.png"))
	window_mat.normal_scale = 0.28; window_mat.uv1_scale = Vector3(3.5, 3.5, 3.5)
	window_mat.metallic = 0.46; window_mat.roughness = 0.018
	window_mat.clearcoat_enabled = true; window_mat.clearcoat = 1.0; window_mat.clearcoat_roughness = 0.01

	var plastic_mat := StandardMaterial3D.new()
	plastic_mat.albedo_color = Color(0.028, 0.030, 0.034); plastic_mat.metallic = 0.14; plastic_mat.roughness = 0.36
	plastic_mat.clearcoat_enabled = true; plastic_mat.clearcoat = 0.35; plastic_mat.clearcoat_roughness = 0.20

	var black_mat := StandardMaterial3D.new()
	black_mat.albedo_color = Color(0.015, 0.017, 0.020); black_mat.roughness = 0.72

	var mats := {
		"paint": paint_mat, "lightbar": lightbar_mat, "rear_badge": rear_badge_mat,
		"crest": crest_mat, "plate": plate_mat, "plate_frame": plate_frame, "plate_led": plate_led,
		"tire": tire_mat, "rim": rim_mat, "rotor": rotor_mat, "caliper": caliper_mat,
		"exhaust_ti": exhaust_ti, "soot": soot_mat, "gloss_black": gloss_black,
		"dark_bowl": dark_bowl, "carbon": carbon_mat, "wheel_cap": wheel_cap,
		"chrome": chrome_mat, "head": head_mat, "glass_clear": glass_clear,
		"window": window_mat, "plastic": plastic_mat, "black": black_mat,
	}
	var car_path := "res://assets/models_mobile/porsche_911_mobile_lod.glb" if mobile_4gb_mode else "res://assets/models_porsche/porsche_911_hero.glb"
	car_body = (load(car_path) as PackedScene).instantiate()
	_upgrade_porsche_materials(car_body, mats)
	car_root.add_child(car_body)
	_cache_car_wheels(car_body)


func _upgrade_superbird_materials(node: Node, mats: Dictionary) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var m: Mesh = node.mesh
		for s in range(m.get_surface_count()):
			var sm: Material = m.surface_get_material(s)
			var mname: String = sm.resource_name if sm else ""
			if "Superbird_Paint_PettyBlue" in mname: node.set_surface_override_material(s, mats["paint"])
			elif "Superbird_Vinyl_Roof" in mname: node.set_surface_override_material(s, mats["vinyl_roof"])
			elif "Superbird_Chrome" in mname: node.set_surface_override_material(s, mats["chrome"])
			elif "Superbird_Rallye_Argent" in mname: node.set_surface_override_material(s, mats["argent"])
			elif "Superbird_Satin_Black" in mname: node.set_surface_override_material(s, mats["scoop_black"])
			elif "Superbird_Rubber_Trim" in mname: node.set_surface_override_material(s, mats["rubber_trim"])
			elif "Superbird_Seam_Dark" in mname: node.set_surface_override_material(s, mats["seam_dark"])
			elif "Superbird_Window_Glass" in mname: node.set_surface_override_material(s, mats["window"])
			elif "Superbird_TurnSignal_Clear" in mname: node.set_surface_override_material(s, mats["turn_clear"])
			elif "Superbird_SideMarker_Amber" in mname: node.set_surface_override_material(s, mats["side_amber"])
			elif "Superbird_SideMarker_Red" in mname: node.set_surface_override_material(s, mats["side_red"])
			elif "Superbird_Reverse_Lens" in mname: node.set_surface_override_material(s, mats["reverse"])
			elif "Superbird_Tail_Panel" in mname: node.set_surface_override_material(s, mats["tail_panel"])
			elif "Superbird_Taillight_Ruby" in mname: node.set_surface_override_material(s, mats["taillight"])
			elif "Superbird_Nose_Grille" in mname: node.set_surface_override_material(s, mats["nose_grille"])
			elif "Superbird_Plymouth_Decal" in mname: node.set_surface_override_material(s, mats["plymouth_decal"])
			elif "Superbird_Wing_Decal" in mname: node.set_surface_override_material(s, mats["wing_decal"])
			elif "Superbird_Plate" in mname: node.set_surface_override_material(s, mats["plate"])
			elif "Superbird_Tire_Sidewall" in mname: node.set_surface_override_material(s, mats["tire_sidewall"])
			elif "Superbird_Tire_Tread" in mname: node.set_surface_override_material(s, mats["tire_tread"])
			elif "Superbird_Interior_Vinyl" in mname: node.set_surface_override_material(s, mats["int_vinyl"])
			elif "Superbird_Interior_Wood" in mname: node.set_surface_override_material(s, mats["int_wood"])
			elif "Superbird_Interior_Dash" in mname: node.set_surface_override_material(s, mats["int_dash"])
			elif "Superbird_Exhaust_Soot" in mname: node.set_surface_override_material(s, mats["soot"])
	for ch in node.get_children():
		_upgrade_superbird_materials(ch, mats)


func _build_superbird() -> void:
	var paint_mat := ShaderMaterial.new()
	paint_mat.shader = load("res://shaders/car_paint_superbird_blue.gdshader")
	paint_mat.set_shader_parameter("rain_normal", load(_tex_path("res://assets/textures_v12/rain_droplets_normal.png", "res://assets/textures_mobile/rain_droplets_normal.png")))
	paint_mat.set_shader_parameter("rain_mask", load(_tex_path("res://assets/textures_v12/rain_droplets_mask.png", "res://assets/textures_mobile/rain_droplets_mask.png")))

	var vinyl_roof := StandardMaterial3D.new()
	vinyl_roof.albedo_color = Color(0.036, 0.038, 0.044)
	vinyl_roof.normal_enabled = true
	vinyl_roof.normal_texture = load("res://assets/textures_superbird/superbird_vinyl_roof_normal.png")
	vinyl_roof.normal_scale = 1.15
	vinyl_roof.roughness_texture = load("res://assets/textures_superbird/superbird_vinyl_roof_rough.png")
	vinyl_roof.roughness = 0.68; vinyl_roof.metallic = 0.05; vinyl_roof.uv1_scale = Vector3(9.0, 9.0, 1.0)

	var chrome_mat := StandardMaterial3D.new()
	chrome_mat.albedo_color = Color(0.95, 0.96, 0.98); chrome_mat.metallic = 0.96; chrome_mat.roughness = 0.075
	chrome_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var argent := StandardMaterial3D.new()
	argent.albedo_color = Color(0.68, 0.70, 0.74); argent.metallic = 0.78; argent.roughness = 0.28
	argent.clearcoat_enabled = true; argent.clearcoat = 0.55; argent.clearcoat_roughness = 0.12

	var scoop_black := StandardMaterial3D.new()
	scoop_black.albedo_color = Color(0.022, 0.024, 0.028); scoop_black.metallic = 0.12; scoop_black.roughness = 0.34
	scoop_black.clearcoat_enabled = true; scoop_black.clearcoat = 0.38; scoop_black.clearcoat_roughness = 0.22

	var rubber_trim := StandardMaterial3D.new()
	rubber_trim.albedo_color = Color(0.018, 0.019, 0.022); rubber_trim.roughness = 0.74

	var seam_dark := StandardMaterial3D.new()
	seam_dark.albedo_color = Color(0.008, 0.009, 0.011); seam_dark.roughness = 0.94

	var window_mat := StandardMaterial3D.new()
	window_mat.albedo_color = Color(0.04, 0.068, 0.082, 0.44); window_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	window_mat.normal_enabled = true
	window_mat.normal_texture = load(_tex_path("res://assets/textures_v12/rain_droplets_normal.png", "res://assets/textures_mobile/rain_droplets_normal.png"))
	window_mat.normal_scale = 0.22; window_mat.uv1_scale = Vector3(3.5, 3.5, 3.5)
	window_mat.metallic = 0.40; window_mat.roughness = 0.022
	window_mat.clearcoat_enabled = true; window_mat.clearcoat = 1.0; window_mat.clearcoat_roughness = 0.01

	var turn_clear := StandardMaterial3D.new()
	turn_clear.albedo_texture = load("res://assets/textures_superbird/superbird_turnlamp_albedo.png")
	turn_clear.emission_enabled = true
	turn_clear.emission_texture = load("res://assets/textures_superbird/superbird_turnlamp_emissive.png")
	turn_clear.emission_energy_multiplier = 2.2; turn_clear.roughness = 0.06
	turn_clear.clearcoat_enabled = true; turn_clear.clearcoat = 1.0

	var side_amber := StandardMaterial3D.new()
	side_amber.albedo_color = Color(0.94, 0.36, 0.02); side_amber.emission_enabled = true
	side_amber.emission = Color(1.0, 0.42, 0.04); side_amber.emission_energy_multiplier = 1.8; side_amber.roughness = 0.12

	var side_red := StandardMaterial3D.new()
	side_red.albedo_color = Color(0.78, 0.03, 0.04); side_red.emission_enabled = true
	side_red.emission = Color(0.98, 0.06, 0.06); side_red.emission_energy_multiplier = 2.0; side_red.roughness = 0.12

	var reverse_l := StandardMaterial3D.new()
	reverse_l.albedo_color = Color(0.88, 0.90, 0.94); reverse_l.metallic = 0.32; reverse_l.roughness = 0.08
	reverse_l.clearcoat_enabled = true; reverse_l.clearcoat = 1.0

	var tail_panel := StandardMaterial3D.new()
	tail_panel.albedo_texture = load("res://assets/textures_superbird/superbird_tail_plymouth.png")
	tail_panel.metallic = 0.36; tail_panel.roughness = 0.38

	var taillight := StandardMaterial3D.new()
	taillight.albedo_texture = load("res://assets/textures_superbird/superbird_taillight_albedo.png")
	taillight.emission_enabled = true
	taillight.emission_texture = load("res://assets/textures_superbird/superbird_taillight_emissive.png")
	taillight.emission_energy_multiplier = 3.4
	taillight.roughness = 0.06; taillight.clearcoat_enabled = true; taillight.clearcoat = 1.0

	var nose_grille := StandardMaterial3D.new()
	nose_grille.albedo_texture = load("res://assets/textures_superbird/superbird_nose_grille.png")
	nose_grille.metallic = 0.72; nose_grille.roughness = 0.24

	var plymouth_decal := StandardMaterial3D.new()
	plymouth_decal.albedo_texture = load("res://assets/textures_superbird/superbird_plymouth_decal.png")
	plymouth_decal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	plymouth_decal.alpha_scissor_threshold = 0.35
	plymouth_decal.roughness = 0.16; plymouth_decal.clearcoat_enabled = true; plymouth_decal.clearcoat = 0.95
	plymouth_decal.cull_mode = BaseMaterial3D.CULL_DISABLED

	var wing_decal := StandardMaterial3D.new()
	wing_decal.albedo_texture = load("res://assets/textures_superbird/superbird_wing_decal.png")
	wing_decal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	wing_decal.alpha_scissor_threshold = 0.35
	wing_decal.roughness = 0.16; wing_decal.clearcoat_enabled = true; wing_decal.clearcoat = 0.95
	wing_decal.cull_mode = BaseMaterial3D.CULL_DISABLED

	var plate_mat := StandardMaterial3D.new()
	plate_mat.albedo_texture = load("res://assets/textures_superbird/superbird_plate_apex70.png")
	plate_mat.normal_enabled = true
	plate_mat.normal_texture = load("res://assets/textures_superbird/superbird_plate_apex70_normal.png")
	plate_mat.normal_scale = 1.3; plate_mat.metallic = 0.34; plate_mat.roughness = 0.24
	plate_mat.clearcoat_enabled = true; plate_mat.clearcoat = 0.55

	var tire_sw := StandardMaterial3D.new()
	tire_sw.albedo_texture = load("res://assets/textures_superbird/superbird_tire_sidewall_albedo.png")
	tire_sw.normal_enabled = true
	tire_sw.normal_texture = load("res://assets/textures_superbird/superbird_tire_sidewall_normal.png")
	tire_sw.normal_scale = 1.4; tire_sw.roughness = 0.84; tire_sw.metallic = 0.0; tire_sw.metallic_specular = 0.22

	var tire_tr := StandardMaterial3D.new()
	tire_tr.albedo_texture = load("res://assets/textures_superbird/superbird_tire_tread_albedo.png")
	tire_tr.normal_enabled = true
	tire_tr.normal_texture = load("res://assets/textures_superbird/superbird_tire_tread_normal.png")
	tire_tr.normal_scale = 1.6; tire_tr.roughness = 0.80; tire_tr.metallic = 0.0; tire_tr.metallic_specular = 0.22
	tire_tr.uv1_scale = Vector3(1.0, 5.0, 1.0)

	var int_vinyl := StandardMaterial3D.new()
	int_vinyl.albedo_color = Color(0.024, 0.026, 0.030); int_vinyl.roughness = 0.48

	var int_wood := StandardMaterial3D.new()
	int_wood.albedo_texture = load("res://assets/textures_superbird/superbird_woodgrain.png")
	int_wood.roughness = 0.22; int_wood.clearcoat_enabled = true; int_wood.clearcoat = 0.78

	var int_dash := StandardMaterial3D.new()
	int_dash.albedo_texture = load("res://assets/textures_superbird/superbird_dash_gauges.png")
	int_dash.roughness = 0.35

	var soot := StandardMaterial3D.new()
	soot.albedo_color = Color(0.007, 0.007, 0.009); soot.roughness = 0.96

	var mats := {
		"paint": paint_mat, "vinyl_roof": vinyl_roof, "chrome": chrome_mat,
		"argent": argent, "scoop_black": scoop_black, "rubber_trim": rubber_trim,
		"seam_dark": seam_dark, "window": window_mat, "turn_clear": turn_clear,
		"side_amber": side_amber, "side_red": side_red, "reverse": reverse_l,
		"tail_panel": tail_panel, "taillight": taillight, "nose_grille": nose_grille,
		"plymouth_decal": plymouth_decal, "wing_decal": wing_decal, "plate": plate_mat,
		"tire_sidewall": tire_sw, "tire_tread": tire_tr, "int_vinyl": int_vinyl,
		"int_wood": int_wood, "int_dash": int_dash, "soot": soot,
	}
	var car_path := "res://assets/models_mobile/superbird_mobile_lod.glb" if mobile_4gb_mode else "res://assets/models_superbird/superbird_hero.glb"
	car_body = (load(car_path) as PackedScene).instantiate()
	_upgrade_superbird_materials(car_body, mats)
	car_root.add_child(car_body)
	_cache_car_wheels(car_body)


func _upgrade_m4_materials(node: Node, rain_nrm: Texture2D) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var m: Mesh = node.mesh
		for s in range(m.get_surface_count()):
			var sm: Material = m.surface_get_material(s)
			if not (sm is StandardMaterial3D):
				continue
			var mat := sm as StandardMaterial3D
			var mname: String = mat.resource_name
			if "Mesheszx1Mtl" in mname:
				# BMW Pearl Alpine White Metallic clearcoat (crisp wet showroom depth!)
				mat.albedo_color = Color(0.84, 0.855, 0.875)
				mat.metallic = 0.28; mat.roughness = 0.12
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.012
			elif "Mesheslivery1Mtl" in mname:
				# Wet clearcoat M Performance tricolor livery (PRESERVES embedded swatch texture!)
				mat.metallic = 0.18; mat.roughness = 0.13
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.014
			elif "Meshesbody151Mtl" in mname:
				# Wet gloss 2x2 exposed carbon-fiber aero (PRESERVES embedded weave texture!)
				mat.metallic = 0.28; mat.roughness = 0.20
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.016
			elif "Meshesled111Mtl" in mname:
				mat.albedo_color = Color(0.98, 0.99, 1.0)
				mat.emission_enabled = true; mat.emission = Color(0.94, 0.98, 1.0); mat.emission_energy_multiplier = 7.5
				mat.roughness = 0.05
			elif "Meshesled11Mtl" in mname:
				mat.emission_enabled = true; mat.emission = Color(0.95, 0.97, 1.0); mat.emission_energy_multiplier = 3.0
			elif "Meshesredlight1Mtl" in mname:
				mat.albedo_color = Color(0.68, 0.010, 0.010)
				mat.emission_enabled = true; mat.emission = Color(1.0, 0.012, 0.008); mat.emission_energy_multiplier = 2.6
				mat.roughness = 0.04; mat.clearcoat_enabled = true; mat.clearcoat = 1.0
			elif "Meshesheadlight51Mtl" in mname:
				mat.albedo_color = Color(0.04, 0.055, 0.07, 0.22)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.metallic = 0.08; mat.roughness = 0.012
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.005
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif "Mesheswindows1Mtl" in mname:
				mat.albedo_color = Color(0.012, 0.018, 0.024, 0.56)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				if rain_nrm != null:
					mat.normal_enabled = true; mat.normal_texture = rain_nrm
					mat.normal_scale = 0.22; mat.uv1_scale = Vector3(3.5, 3.5, 3.5)
				mat.metallic = 0.14; mat.roughness = 0.016
				mat.clearcoat_enabled = true; mat.clearcoat = 0.95; mat.clearcoat_roughness = 0.008
			elif "Caliper1Mtl" in mname:
				mat.albedo_color = Color(0.76, 0.54, 0.11)
				mat.metallic = 0.90; mat.roughness = 0.17
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.02
			elif "Meshesm8rim1Mtl" in mname:
				mat.metallic = 0.76; mat.roughness = 0.18
				mat.clearcoat_enabled = true; mat.clearcoat = 0.85; mat.clearcoat_roughness = 0.04
			elif "Meshesm8rim0011Mtl" in mname:
				mat.metallic = 0.0; mat.roughness = 0.74
			elif "Meshestail71Mtl" in mname:
				mat.albedo_color = Color(0.68, 0.025, 0.022)
				mat.metallic = 0.25; mat.roughness = 0.14
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.02
				mat.emission_enabled = true; mat.emission = Color(0.85, 0.02, 0.015); mat.emission_energy_multiplier = 0.8
			elif "Meshespiggrill1Mtl" in mname:
				mat.metallic = 0.74; mat.roughness = 0.18
				mat.clearcoat_enabled = true; mat.clearcoat = 0.9
			elif "Meshesblack151Mtl" in mname or "Meshesblack161Mtl" in mname or "Meshespillars1Mtl" in mname:
				mat.albedo_color = Color(0.016, 0.018, 0.022)
				mat.metallic = 0.18; mat.roughness = 0.08
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.015
			elif "Meshesdash11Mtl" in mname and mat.albedo_texture != null:
				mat.emission_enabled = true; mat.emission_texture = mat.albedo_texture
				mat.emission_energy_multiplier = 1.8
	for ch in node.get_children():
		_upgrade_m4_materials(ch, rain_nrm)


func _build_m4() -> void:
	if car_root == null:
		car_root = Node3D.new(); car_root.name = "HeroCar"; add_child(car_root)
	var rain_nrm: Texture2D = load(_tex_path("res://assets/textures_v12/rain_droplets_normal.png", "res://assets/textures_mobile/rain_droplets_normal.png"))
	var car_path := "res://assets/models_mobile/bmw_m4_mobile_lod.glb" if mobile_4gb_mode else "res://assets/models_m4/bmw_m4_hero.glb"
	car_body = (load(car_path) as PackedScene).instantiate()
	_upgrade_m4_materials(car_body, rain_nrm)
	car_root.add_child(car_body)
	_cache_car_wheels(car_body)


func _upgrade_db12_materials(node: Node, paint_mat: ShaderMaterial, rain_nrm: Texture2D) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var m: Mesh = node.mesh
		for s in range(m.get_surface_count()):
			var sm: Material = m.surface_get_material(s)
			if not (sm is StandardMaterial3D):
				continue
			var mat := sm as StandardMaterial3D
			var mname: String = mat.resource_name
			if "Paint_Material1" in mname:
				# Q by Aston Martin Iridescent Emerald Green metallic tri-coat flop + rain beads!
				node.set_surface_override_material(s, paint_mat)
			elif "Window_Material1" in mname:
				mat.albedo_color = Color(0.006, 0.011, 0.015, 0.34)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				if rain_nrm != null:
					mat.normal_enabled = true; mat.normal_texture = rain_nrm
					mat.normal_scale = 0.20; mat.uv1_scale = Vector3(3.5, 3.5, 3.5)
				mat.metallic = 0.10; mat.roughness = 0.010
				mat.clearcoat_enabled = true; mat.clearcoat = 0.96; mat.clearcoat_roughness = 0.005
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname == "light_glass":
				mat.albedo_color = Color(0.04, 0.055, 0.07, 0.14)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.metallic = 0.06; mat.roughness = 0.008
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.004
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname == "red_glass":
				mat.albedo_color = Color(0.62, 0.008, 0.010, 0.28)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.metallic = 0.12; mat.roughness = 0.010
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.004
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif "LightA_Material1" in mname:
				mat.metallic = 0.55; mat.roughness = 0.04
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.008
				if mat.emission_texture != null:
					mat.emission_enabled = true; mat.emission_energy_multiplier = 5.5
			elif "Carbon1_Material1" in mname:
				mat.metallic = 0.34; mat.roughness = 0.14
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.010
			elif "Coloured_Material1" in mname:
				mat.metallic = 0.26; mat.roughness = 0.075
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.012
			elif "Base_Material1" in mname:
				mat.albedo_color = Color(0.018, 0.020, 0.023)
				mat.metallic = 0.08; mat.roughness = 0.72
			elif "BadgeA_Material1" in mname:
				mat.metallic = 0.94; mat.roughness = 0.06
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.012
			elif "ManufacturerPlateA_Material1" in mname:
				mat.metallic = 0.18; mat.roughness = 0.20
				mat.clearcoat_enabled = true; mat.clearcoat = 0.75; mat.clearcoat_roughness = 0.04
			elif "Wheel1A_3D_3DWheel1A_Material1" in mname:
				mat.metallic = 0.68; mat.roughness = 0.38
				mat.clearcoat_enabled = true; mat.clearcoat = 0.16; mat.clearcoat_roughness = 0.16
			elif "CalliperA_Zone_Material1" in mname:
				mat.albedo_texture = null
				mat.albedo_color = Color(0.48, 0.34, 0.16)
				mat.metallic = 0.88; mat.roughness = 0.20
				mat.clearcoat_enabled = true; mat.clearcoat = 0.95; mat.clearcoat_roughness = 0.025
			elif "CalliperBadgeA_Material1" in mname:
				mat.metallic = 0.70; mat.roughness = 0.24
				mat.clearcoat_enabled = true; mat.clearcoat = 0.85; mat.clearcoat_roughness = 0.03
			elif "InteriorColourZoneA_Material1" in mname or "InteriorTillingColourZoneA_Material1" in mname:
				mat.albedo_color = Color(0.35, 0.140, 0.052)
				mat.metallic = 0.0; mat.roughness = 0.45
				mat.clearcoat_enabled = true; mat.clearcoat = 0.08; mat.clearcoat_roughness = 0.35
			elif "InteriorA_Material1" in mname:
				mat.metallic = 0.10; mat.roughness = 0.36
				mat.clearcoat_enabled = true; mat.clearcoat = 0.22; mat.clearcoat_roughness = 0.14
				if mat.emission_texture != null:
					mat.emission_enabled = true; mat.emission_energy_multiplier = 2.4
			elif "InteriorTillingA_Material1" in mname or mname == "int_Color":
				mat.metallic = 0.05; mat.roughness = 0.52
				mat.clearcoat_enabled = true; mat.clearcoat = 0.05; mat.clearcoat_roughness = 0.40
			elif "EngineA_Material1" in mname:
				mat.metallic = 0.78; mat.roughness = 0.28
				mat.clearcoat_enabled = true; mat.clearcoat = 0.50; mat.clearcoat_roughness = 0.06
			elif "GrilleAlpha" in mname:
				mat.metallic = 0.74; mat.roughness = 0.24
				mat.clearcoat_enabled = true; mat.clearcoat = 0.70; mat.clearcoat_roughness = 0.035
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif "GrilleNoAlpha" in mname:
				mat.metallic = 0.88; mat.roughness = 0.22
				mat.clearcoat_enabled = true; mat.clearcoat = 0.82; mat.clearcoat_roughness = 0.025
	for ch in node.get_children():
		_upgrade_db12_materials(ch, paint_mat, rain_nrm)


func _build_db12() -> void:
	if car_root == null:
		car_root = Node3D.new(); car_root.name = "HeroCar"; add_child(car_root)
	var rain_nrm: Texture2D = load(_tex_path("res://assets/textures_v12/rain_droplets_normal.png", "res://assets/textures_mobile/rain_droplets_normal.png"))
	var rain_mask: Texture2D = load(_tex_path("res://assets/textures_v12/rain_droplets_mask.png", "res://assets/textures_mobile/rain_droplets_mask.png"))
	var paint_mat := ShaderMaterial.new()
	paint_mat.shader = load("res://shaders/car_paint_aston_db12_green.gdshader")
	paint_mat.set_shader_parameter("rain_normal", rain_nrm)
	paint_mat.set_shader_parameter("rain_mask", rain_mask)
	var car_path := "res://assets/models_mobile/aston_db12_mobile_lod.glb" if mobile_4gb_mode else "res://assets/models_db12/aston_db12_hero.glb"
	car_body = (load(car_path) as PackedScene).instantiate()
	_upgrade_db12_materials(car_body, paint_mat, rain_nrm)
	car_root.add_child(car_body)
	_cache_car_wheels(car_body)


func _upgrade_corvette_materials(node: Node, paint_mat: ShaderMaterial, rain_nrm: Texture2D) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var m: Mesh = node.mesh
		for s in range(m.get_surface_count()):
			var sm: Material = m.surface_get_material(s)
			if not (sm is StandardMaterial3D):
				continue
			var mat := sm as StandardMaterial3D
			var mname: String = mat.resource_name
			if mname in ["Main_Decal", "Second_Decal"]:
				# Liquid Ceramic Matrix Gray Metallic clearcoat + rain beads!
				node.set_surface_override_material(s, paint_mat)
			elif mname == "C8_RearBay_Bulkhead":
				mat.albedo_color = Color(0.010, 0.011, 0.014)
				mat.metallic = 0.20; mat.roughness = 0.58
				mat.clearcoat_enabled = true; mat.clearcoat = 0.12; mat.clearcoat_roughness = 0.25
			elif mname == "C8_Plate_TextDark":
				mat.albedo_color = Color(0.015, 0.018, 0.024)
				mat.metallic = 0.45; mat.roughness = 0.18
				mat.clearcoat_enabled = true; mat.clearcoat = 0.80; mat.clearcoat_roughness = 0.03
			elif mname == "wing_paint":
				mat.albedo_texture = null
				mat.albedo_color = Color(0.010, 0.011, 0.014)
				mat.metallic = 0.18; mat.roughness = 0.15
				mat.clearcoat_enabled = true; mat.clearcoat = 0.96; mat.clearcoat_roughness = 0.012
			elif mname in ["Carbon", "int_Carbon"]:
				mat.metallic = 0.34; mat.roughness = 0.12
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.008
			elif mname == "caliper_color":
				mat.albedo_texture = null
				mat.albedo_color = Color(0.72, 0.014, 0.016)
				mat.metallic = 0.58; mat.roughness = 0.16
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.015
			elif "CalliperBadge" in mname or "CallipersCalliperBa" in mname:
				mat.metallic = 0.75; mat.roughness = 0.20
				mat.clearcoat_enabled = true; mat.clearcoat = 0.90; mat.clearcoat_roughness = 0.02
			elif "CalliperGl" in mname or "CallipersCalliperGl" in mname:
				mat.metallic = 0.68; mat.roughness = 0.22
				mat.clearcoat_enabled = true; mat.clearcoat = 0.95; mat.clearcoat_roughness = 0.02
			elif mname == "rimFL_1SG1":
				mat.albedo_color = Color(0.010, 0.011, 0.013)
				mat.metallic = 0.90; mat.roughness = 0.10
				mat.clearcoat_enabled = true; mat.clearcoat = 0.95; mat.clearcoat_roughness = 0.02
			elif mname == "rimFL_1SG3":
				mat.albedo_color = Color(0.016, 0.017, 0.020)
				mat.metallic = 0.88; mat.roughness = 0.20
				mat.clearcoat_enabled = true; mat.clearcoat = 0.88; mat.clearcoat_roughness = 0.03
			elif mname == "rimFL_1SG7":
				mat.metallic = 1.0; mat.roughness = 0.05
				mat.clearcoat_enabled = true; mat.clearcoat = 0.80; mat.clearcoat_roughness = 0.01
			elif "TireBlur" in mname:
				mat.metallic = 0.0; mat.roughness = 0.72
				mat.clearcoat_enabled = false
			elif "BrakeDisc" in mname:
				mat.metallic = 0.86; mat.roughness = 0.26
				mat.clearcoat_enabled = true; mat.clearcoat = 0.25; mat.clearcoat_roughness = 0.12
			elif mname in ["windows", "Int_glass"]:
				mat.albedo_texture = null
				mat.albedo_color = Color(0.008, 0.014, 0.020, 0.40)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				if rain_nrm != null:
					mat.normal_enabled = true; mat.normal_texture = rain_nrm
					mat.normal_scale = 0.20; mat.uv1_scale = Vector3(3.5, 3.5, 3.5)
				mat.metallic = 0.10; mat.roughness = 0.012
				mat.clearcoat_enabled = true; mat.clearcoat = 0.96; mat.clearcoat_roughness = 0.005
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname == "glass_surr":
				mat.albedo_texture = null
				mat.albedo_color = Color(0.010, 0.012, 0.015)
				mat.metallic = 0.18; mat.roughness = 0.06
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.010
			elif mname == "Light_glass":
				mat.albedo_color = Color(0.04, 0.055, 0.070, 0.14)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.metallic = 0.06; mat.roughness = 0.008
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.004
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname == "red_glas":
				mat.albedo_color = Color(0.74, 0.008, 0.010, 0.38)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.metallic = 0.12; mat.roughness = 0.010
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.004
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname == "orange_glass":
				mat.albedo_color = Color(0.76, 0.22, 0.01, 0.34)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.metallic = 0.08; mat.roughness = 0.012
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname == "C8_Taillight_RubyLED":
				mat.albedo_texture = null
				mat.albedo_color = Color(0.18, 0.008, 0.010)
				mat.metallic = 0.65; mat.roughness = 0.04
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.005
				if mat.emission_texture != null:
					mat.emission_enabled = true; mat.emission_energy_multiplier = 7.2
			elif mname == "Light":
				mat.metallic = 0.60; mat.roughness = 0.04
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.006
				if mat.emission_texture != null:
					mat.emission_enabled = true; mat.emission_energy_multiplier = 5.4
			elif mname in ["CarP_Trim", "trim_plas_S", "Plas_S"]:
				mat.albedo_color = Color(0.010, 0.012, 0.015)
				mat.metallic = 0.22; mat.roughness = 0.075
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.012
			elif mname in ["Plast_R", "chassis"]:
				mat.albedo_texture = null
				mat.albedo_color = Color(0.016, 0.018, 0.022)
				mat.metallic = 0.14; mat.roughness = 0.62
				mat.clearcoat_enabled = true; mat.clearcoat = 0.08
			elif mname in ["Alum_R", "AlumB_R", "niquel", "chrome_B_S"]:
				mat.albedo_texture = null
				mat.albedo_color = Color(0.065, 0.072, 0.082)
				mat.metallic = 0.88; mat.roughness = 0.28
				mat.clearcoat_enabled = true; mat.clearcoat = 0.45; mat.clearcoat_roughness = 0.05
			elif mname in ["grilla_c", "grilleB"]:
				mat.metallic = 0.72; mat.roughness = 0.26
				mat.clearcoat_enabled = true; mat.clearcoat = 0.65; mat.clearcoat_roughness = 0.04
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname in ["Badges", "Chorme_S"]:
				mat.metallic = 0.96; mat.roughness = 0.05
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.01
			elif mname == "mirror":
				mat.albedo_color = Color(0.96, 0.97, 0.99)
				mat.metallic = 1.0; mat.roughness = 0.01
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0
			elif mname == "NFSphong6SG1":
				mat.metallic = 1.0; mat.roughness = 0.06
				mat.clearcoat_enabled = true; mat.clearcoat = 0.75; mat.clearcoat_roughness = 0.015
			elif mname == "NFSphong7SG1":
				mat.albedo_color = Color(0.24, 0.28, 0.56)
				mat.metallic = 1.0; mat.roughness = 0.14
				mat.clearcoat_enabled = true; mat.clearcoat = 0.85; mat.clearcoat_roughness = 0.025
			elif mname == "Interior":
				mat.metallic = 0.12; mat.roughness = 0.42
				mat.clearcoat_enabled = true; mat.clearcoat = 0.14; mat.clearcoat_roughness = 0.24
				if mat.emission_texture != null:
					mat.emission_enabled = true; mat.emission_energy_multiplier = 1.35
			elif mname == "plate":
				mat.albedo_color = Color(0.90, 0.91, 0.93)
				mat.metallic = 0.16; mat.roughness = 0.22
				mat.clearcoat_enabled = true; mat.clearcoat = 0.65; mat.clearcoat_roughness = 0.04
	for ch in node.get_children():
		_upgrade_corvette_materials(ch, paint_mat, rain_nrm)


func _build_corvette() -> void:
	if car_root == null:
		car_root = Node3D.new(); car_root.name = "HeroCar"; add_child(car_root)
	var rain_nrm: Texture2D = load(_tex_path("res://assets/textures_v12/rain_droplets_normal.png", "res://assets/textures_mobile/rain_droplets_normal.png"))
	var rain_mask: Texture2D = load(_tex_path("res://assets/textures_v12/rain_droplets_mask.png", "res://assets/textures_mobile/rain_droplets_mask.png"))
	var paint_mat := ShaderMaterial.new()
	paint_mat.shader = load("res://shaders/car_paint_corvette_white.gdshader")
	paint_mat.set_shader_parameter("rain_normal", rain_nrm)
	paint_mat.set_shader_parameter("rain_mask", rain_mask)
	var car_path := "res://assets/models_mobile/corvette_c8_mobile_lod.glb" if mobile_4gb_mode else "res://assets/models_corvette/corvette_c8_hero.glb"
	car_body = (load(car_path) as PackedScene).instantiate()
	_upgrade_corvette_materials(car_body, paint_mat, rain_nrm)
	car_root.add_child(car_body)
	_cache_car_wheels(car_body)


func _upgrade_sc18_materials(node: Node, rain_nrm: Texture2D, rain_mask: Texture2D) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var m: Mesh = node.mesh
		for s in range(m.get_surface_count()):
			var sm: Material = m.surface_get_material(s)
			if not (sm is StandardMaterial3D):
				continue
			var mat := sm as StandardMaterial3D
			var mname: String = mat.resource_name
			if mname == "OEMPaint":
				# Preserve Grigio Daytona #63 Squadra Corse livery + metallic clearcoat & rain beads!
				if mat.albedo_texture != null:
					var pm := ShaderMaterial.new()
					pm.shader = load("res://shaders/car_paint_sc18_grigio.gdshader")
					pm.set_shader_parameter("albedo_tex", mat.albedo_texture)
					pm.set_shader_parameter("rain_normal", rain_nrm)
					pm.set_shader_parameter("rain_mask", rain_mask)
					node.set_surface_override_material(s, pm)
				else:
					mat.metallic = 0.38; mat.roughness = 0.22
					mat.clearcoat_enabled = true; mat.clearcoat = 0.78; mat.clearcoat_roughness = 0.045
			elif mname == "Carbon1":
				mat.metallic = 0.36; mat.roughness = 0.11
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.008
			elif mname in ["Carbon1M", "Carbon2M"]:
				mat.metallic = 0.22; mat.roughness = 0.30
				mat.clearcoat_enabled = true; mat.clearcoat = 0.32; mat.clearcoat_roughness = 0.18
			elif mname == "Coloured":
				mat.metallic = 0.32; mat.roughness = 0.12
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.012
			elif mname == "Base":
				mat.albedo_color = Color(0.014, 0.016, 0.020)
				mat.metallic = 0.12; mat.roughness = 0.64
			elif mname == "CaliperGlossPaint":
				mat.albedo_texture = null
				mat.albedo_color = Color(0.74, 0.014, 0.018)
				mat.metallic = 0.58; mat.roughness = 0.15
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.012
			elif mname == "CaliperGloss":
				mat.metallic = 0.68; mat.roughness = 0.20
				mat.clearcoat_enabled = true; mat.clearcoat = 0.92; mat.clearcoat_roughness = 0.02
			elif mname == "CaliperBadgeA":
				mat.metallic = 0.80; mat.roughness = 0.18
				mat.clearcoat_enabled = true; mat.clearcoat = 0.90; mat.clearcoat_roughness = 0.02
			elif mname == "Wheel1A":
				mat.metallic = 0.58; mat.roughness = 0.34
				mat.clearcoat_enabled = true; mat.clearcoat = 0.22; mat.clearcoat_roughness = 0.14
			elif mname == "GlassMtl":
				mat.albedo_texture = null
				mat.albedo_color = Color(0.005, 0.009, 0.014, 0.34)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				if rain_nrm != null:
					mat.normal_enabled = true; mat.normal_texture = rain_nrm
					mat.normal_scale = 0.20; mat.uv1_scale = Vector3(3.5, 3.5, 3.5)
				mat.metallic = 0.08; mat.roughness = 0.012
				mat.clearcoat_enabled = true; mat.clearcoat = 0.94; mat.clearcoat_roughness = 0.005
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname == "SC18_Headlight_Glass":
				mat.albedo_texture = null
				mat.albedo_color = Color(0.04, 0.05, 0.068, 0.13)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.metallic = 0.06; mat.roughness = 0.006
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.003
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname == "SC18_Taillight_Glass":
				mat.albedo_texture = null
				mat.albedo_color = Color(0.70, 0.008, 0.010, 0.28)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.metallic = 0.12; mat.roughness = 0.008
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.004
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname == "GlassLivery":
				mat.metallic = 0.08; mat.roughness = 0.06
				mat.clearcoat_enabled = true; mat.clearcoat = 0.85; mat.clearcoat_roughness = 0.015
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname == "SC18_Headlight_LED":
				mat.albedo_texture = null
				mat.albedo_color = Color(0.85, 0.88, 0.92)
				mat.metallic = 0.65; mat.roughness = 0.04
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.005
				if mat.emission_texture != null:
					mat.emission_enabled = true; mat.emission_energy_multiplier = 6.2
			elif mname == "SC18_Taillight_RubyLED":
				mat.albedo_texture = null
				mat.albedo_color = Color(0.30, 0.008, 0.010)
				mat.metallic = 0.60; mat.roughness = 0.04
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.005
				if mat.emission_texture != null:
					mat.emission_enabled = true; mat.emission_energy_multiplier = 12.5
			elif mname == "LightA":
				mat.metallic = 0.60; mat.roughness = 0.08
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.01
			elif mname in ["Grille1A", "Grille2A"]:
				mat.metallic = 0.74; mat.roughness = 0.24
				mat.clearcoat_enabled = true; mat.clearcoat = 0.65; mat.clearcoat_roughness = 0.035
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mname == "BadgeA":
				mat.metallic = 0.95; mat.roughness = 0.05
				mat.clearcoat_enabled = true; mat.clearcoat = 1.0; mat.clearcoat_roughness = 0.01
			elif mname == "ManufacturerPlateA":
				mat.metallic = 0.18; mat.roughness = 0.20
				mat.clearcoat_enabled = true; mat.clearcoat = 0.75; mat.clearcoat_roughness = 0.04
			elif mname == "EngineA":
				mat.metallic = 0.80; mat.roughness = 0.26
				mat.clearcoat_enabled = true; mat.clearcoat = 0.55; mat.clearcoat_roughness = 0.05
			elif mname in ["InteriorColour1A", "InteriorColour2A", "InteriorTillingColourZoneA"]:
				mat.metallic = 0.0; mat.roughness = 0.58
				mat.clearcoat_enabled = true; mat.clearcoat = 0.04; mat.clearcoat_roughness = 0.40
			elif mname == "InteriorA":
				mat.metallic = 0.12; mat.roughness = 0.40
				mat.clearcoat_enabled = true; mat.clearcoat = 0.20; mat.clearcoat_roughness = 0.16
	for ch in node.get_children():
		_upgrade_sc18_materials(ch, rain_nrm, rain_mask)


func _build_sc18() -> void:
	if car_root == null:
		car_root = Node3D.new(); car_root.name = "HeroCar"; add_child(car_root)
	var rain_nrm: Texture2D = load(_tex_path("res://assets/textures_v12/rain_droplets_normal.png", "res://assets/textures_mobile/rain_droplets_normal.png"))
	var rain_mask: Texture2D = load(_tex_path("res://assets/textures_v12/rain_droplets_mask.png", "res://assets/textures_mobile/rain_droplets_mask.png"))
	var car_path := "res://assets/models_mobile/lamborghini_sc18_mobile_lod.glb" if mobile_4gb_mode else "res://assets/models_sc18/lamborghini_sc18_hero.glb"
	car_body = (load(car_path) as PackedScene).instantiate()
	_upgrade_sc18_materials(car_body, rain_nrm, rain_mask)
	car_root.add_child(car_body)
	_cache_car_wheels(car_body)


func _build_ferrari() -> void:
	if car_root == null:
		car_root = Node3D.new(); car_root.name = "HeroCar"; add_child(car_root)
	var paint_mat := ShaderMaterial.new(); paint_mat.shader = load("res://shaders/car_paint_v12.gdshader")
	paint_mat.set_shader_parameter("rain_normal", load(_tex_path("res://assets/textures_v12/rain_droplets_normal.png", "res://assets/textures_mobile/rain_droplets_normal.png")))
	paint_mat.set_shader_parameter("rain_mask", load(_tex_path("res://assets/textures_v12/rain_droplets_mask.png", "res://assets/textures_mobile/rain_droplets_mask.png")))

	var carbon_mat := StandardMaterial3D.new()
	carbon_mat.albedo_texture = load("res://assets/textures/carbon_albedo.png")
	carbon_mat.normal_enabled = true; carbon_mat.normal_texture = load("res://assets/textures/carbon_normal.png")
	carbon_mat.uv1_scale = Vector3(8, 8, 8); carbon_mat.metallic = 0.28; carbon_mat.roughness = 0.16
	carbon_mat.clearcoat_enabled = true; carbon_mat.clearcoat = 1.0; carbon_mat.clearcoat_roughness = 0.04

	var grill_mat := StandardMaterial3D.new()
	grill_mat.albedo_texture = load(_tex_path("res://assets/textures_v11/grill_hex_albedo.png", "res://assets/textures_mobile/grill_hex_albedo.png"))
	grill_mat.normal_enabled = true
	grill_mat.normal_texture = load(_tex_path("res://assets/textures_v11/grill_hex_normal.png", "res://assets/textures_mobile/grill_hex_normal.png"))
	grill_mat.normal_scale = 2.1
	grill_mat.roughness_texture = load(_tex_path("res://assets/textures_v11/grill_hex_rough.png", "res://assets/textures_mobile/grill_hex_rough.png"))
	grill_mat.metallic = 0.74; grill_mat.roughness = 0.85

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.03, 0.05, 0.06, 0.50); glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.normal_enabled = true
	glass_mat.normal_texture = load(_tex_path("res://assets/textures_v12/rain_droplets_normal.png", "res://assets/textures_mobile/rain_droplets_normal.png"))
	glass_mat.normal_scale = 0.26; glass_mat.uv1_scale = Vector3(3.5, 3.5, 3.5)
	glass_mat.metallic = 0.46; glass_mat.roughness = 0.02; glass_mat.clearcoat_enabled = true; glass_mat.clearcoat = 1.0

	var tail_glass := StandardMaterial3D.new()
	tail_glass.albedo_color = Color(0.10, 0.008, 0.012, 0.28); tail_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tail_glass.metallic = 0.20; tail_glass.roughness = 0.015; tail_glass.clearcoat_enabled = true; tail_glass.clearcoat = 1.0

	var led_ruby := ShaderMaterial.new(); led_ruby.shader = load("res://shaders/taillight_ruby.gdshader")
	var refl_ruby := StandardMaterial3D.new()
	refl_ruby.albedo_color = Color(0.24, 0.004, 0.008); refl_ruby.metallic = 0.25; refl_ruby.roughness = 0.14
	refl_ruby.clearcoat_enabled = true; refl_ruby.clearcoat = 1.0
	var dark_chrome := StandardMaterial3D.new()
	dark_chrome.albedo_color = Color(0.075, 0.080, 0.088); dark_chrome.metallic = 0.96; dark_chrome.roughness = 0.14
	var bezel_black := StandardMaterial3D.new()
	bezel_black.albedo_color = Color(0.022, 0.024, 0.028); bezel_black.metallic = 0.55; bezel_black.roughness = 0.22
	bezel_black.clearcoat_enabled = true; bezel_black.clearcoat = 0.85

	var plate_mat := StandardMaterial3D.new()
	plate_mat.albedo_texture = load(_tex_path("res://assets/textures_v11/license_plate_apex.png", "res://assets/textures_mobile/license_plate_apex.png"))
	plate_mat.metallic = 0.32; plate_mat.roughness = 0.34; plate_mat.clearcoat_enabled = true; plate_mat.clearcoat = 0.35

	var plate_led := StandardMaterial3D.new()
	plate_led.albedo_color = Color(0.32, 0.30, 0.28); plate_led.emission_enabled = true
	plate_led.emission = Color(1.0, 0.90, 0.72); plate_led.emission_energy_multiplier = 0.65
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.95, 0.98, 1.0); head_mat.emission_enabled = true
	head_mat.emission = Color(0.94, 0.97, 1.0); head_mat.emission_energy_multiplier = 4.6; head_mat.roughness = 0.05
	var bronze_mat := StandardMaterial3D.new()
	bronze_mat.albedo_color = Color(0.60, 0.44, 0.25); bronze_mat.metallic = 0.95; bronze_mat.roughness = 0.19
	var tire_mat := StandardMaterial3D.new(); tire_mat.albedo_color = Color(0.026, 0.028, 0.032); tire_mat.roughness = 0.26; tire_mat.metallic = 0.05
	var rotor_mat := StandardMaterial3D.new(); rotor_mat.albedo_color = Color(0.34, 0.35, 0.37); rotor_mat.metallic = 0.90; rotor_mat.roughness = 0.26
	var chrome_mat := StandardMaterial3D.new(); chrome_mat.albedo_color = Color(0.88, 0.90, 0.92); chrome_mat.metallic = 1.0; chrome_mat.roughness = 0.07
	var dark_metal := StandardMaterial3D.new(); dark_metal.albedo_color = Color(0.14, 0.15, 0.16); dark_metal.metallic = 0.85; dark_metal.roughness = 0.30
	var yellow_mat := StandardMaterial3D.new(); yellow_mat.albedo_color = Color(0.95, 0.78, 0.08); yellow_mat.roughness = 0.24; yellow_mat.clearcoat_enabled = true
	var leather_tan := StandardMaterial3D.new(); leather_tan.albedo_color = Color(0.045, 0.048, 0.055); leather_tan.roughness = 0.62
	var interior_dark := StandardMaterial3D.new(); interior_dark.albedo_color = Color(0.06, 0.065, 0.07); interior_dark.roughness = 0.76
	var trim_black := StandardMaterial3D.new(); trim_black.albedo_color = Color(0.035, 0.038, 0.042); trim_black.roughness = 0.46

	var mats := {
		"paint": paint_mat, "carbon": carbon_mat, "grill": grill_mat,
		"glass": glass_mat, "tail_glass": tail_glass, "led_ruby": led_ruby,
		"refl_ruby": refl_ruby, "dark_chrome": dark_chrome, "bezel_black": bezel_black,
		"plate": plate_mat, "plate_led": plate_led, "head": head_mat,
		"bronze": bronze_mat, "tire": tire_mat, "rotor": rotor_mat,
		"chrome": chrome_mat, "dark_metal": dark_metal, "yellow": yellow_mat,
		"leather_tan": leather_tan, "interior_dark": interior_dark, "trim_black": trim_black,
	}
	var car_path := "res://assets/models_mobile/ferrari_mobile_lod.glb" if mobile_4gb_mode else "res://assets/models_v11/ferrari_hero_v11.glb"
	car_body = (load(car_path) as PackedScene).instantiate()
	_upgrade_ferrari_materials(car_body, mats)
	car_root.add_child(car_body)
	_cache_car_wheels(car_body)


func _build_drift_fx() -> void:
	drift_fx = load("res://scripts/drift_fx.gd").new()
	drift_fx.name = "DriftFX"
	add_child(drift_fx)


func _build_touch_controls() -> void:
	touch_controls = load("res://scripts/mobile_controls.gd").new()
	touch_controls.name = "TouchControls"
	touch_controls.visible = show_touch_controls
	add_child(touch_controls)
	if hud: hud.call("set_controls_shown", show_touch_controls)


func _car_label() -> String:
	if active_car == "superbird":
		return "PLYMOUTH SUPERBIRD"
	elif active_car == "m4":
		return "BMW M4 COMPETITION"
	elif active_car == "db12":
		return "ASTON MARTIN DB12"
	elif active_car == "corvette":
		return "CORVETTE C8 GT3"
	elif active_car == "sc18":
		return "LAMBORGHINI SC18"
	return "PORSCHE 911 4S" if active_car == "porsche" else "FERRARI 458 SPIDER"


func _set_active_car(car_name: String) -> void:
	if active_car == car_name and car_body != null: return
	active_car = car_name
	_build_active_car()
	_reset_car_dynamics()
	_place_car_on_track(car_s, car_lat)
	_update_road_car_uniforms()
	_update_planar_mirror()


func _set_controls_visible(vis: bool) -> void:
	show_touch_controls = vis
	if touch_controls: touch_controls.visible = vis
	if hud: hud.call("set_controls_shown", vis)


func _cache_car_wheels(root_node: Node) -> void:
	car_wheel_nodes.clear()
	if root_node == null: return
	for key in ["FL", "FR", "RL", "RR"]:
		var n := root_node.find_child("Wheel_" + key, true, false)
		if n is Node3D:
			car_wheel_nodes[key] = n


func _reset_car_dynamics() -> void:
	car_vel_lat = 0.0
	car_drift_angle = 0.0
	car_yaw_rate = 0.0
	car_body_roll = 0.0
	car_body_pitch = 0.0
	car_slip = 0.0
	car_steer_angle = 0.0
	car_gear = 1
	car_shift_timer = 0.0
	if car_tilt_pivot:
		car_tilt_pivot.rotation = Vector3.ZERO


func _place_car_on_track(s: float, lat: float) -> void:
	car_s = _wrap_s(s); car_lat = lat
	var c := track_center(car_s); var r := track_right(car_s)
	var f := track_tangent(car_s); var u := track_up(car_s)
	var crown := 0.045 * (1.0 - pow(lat / (ROAD_WIDTH * 0.5), 2.0))
	car_root.global_transform = Transform3D(Basis.looking_at(f, u), c + r * lat + u * crown)
	if car_tilt_pivot:
		car_tilt_pivot.rotation = Vector3(car_body_pitch, car_drift_angle, car_body_roll)


func _update_road_car_uniforms() -> void:
	var ref_node: Node3D = car_tilt_pivot if car_tilt_pivot != null else car_root
	var b := ref_node.global_transform.basis
	road_mat.set_shader_parameter("car_pos", ref_node.global_position)
	road_mat.set_shader_parameter("car_forward", -b.z.normalized())
	road_mat.set_shader_parameter("car_right", b.x.normalized())


func _build_cameras() -> void:
	var cam_attr := CameraAttributesPractical.new()
	if not mobile_4gb_mode:
		cam_attr.dof_blur_far_enabled = true
		cam_attr.dof_blur_far_distance = 1050.0
		cam_attr.dof_blur_far_transition = 280.0
		cam_attr.dof_blur_amount = 0.004

	cam_world_positions.clear()
	for i in range(CAM_CONFIGS.size()):
		var cfg: Dictionary = CAM_CONFIGS[i]
		var cam := Camera3D.new(); cam.name = "Cam_%d" % i
		cam.fov = cfg["fov"]; cam.near = 0.1; cam.far = 3200.0
		if not mobile_4gb_mode: cam.attributes = cam_attr
		car_root.add_child(cam); cam.position = cfg["local_pos"]
		cam.look_at(car_root.to_global(cfg["look_local"]), Vector3.UP)
		cameras.append(cam); cam_world_positions.append(cam.global_position)

	# Full-circuit high bird's-eye overview showing the entire Serpent's Clover loop + jagged mountain amphitheater!
	aerial_cam = Camera3D.new(); aerial_cam.name = "AerialCam"
	aerial_cam.fov = 54.0; aerial_cam.near = 1.0; aerial_cam.far = 3800.0
	add_child(aerial_cam)
	aerial_cam.global_position = Vector3(-130.0, 415.0, 690.0)
	aerial_cam.look_at(Vector3(340.0, 35.0, -50.0), Vector3.UP)


func _build_hud() -> void:
	hud = load("res://scripts/race_hud.gd").new()
	add_child(hud)
	hud.call("set_track_loop", loop_pts, total_len, mobile_4gb_mode)
	var b := car_root.global_transform.basis
	hud.call("update_state", cur_lap, TOTAL_LAPS, lap_timer, best_lap, car_speed, car_root.global_position, -b.z.normalized(), race_finished, _car_label(), false)


func _set_hud_visible(vis: bool) -> void:
	if hud: hud.visible = vis


func _apply_camera(idx: int) -> void:
	if idx == 99:
		for c in cameras: c.current = false
		aerial_cam.current = true
		_update_planar_mirror()
		return
	aerial_cam.current = false
	active_cam_idx = posmod(idx, cameras.size())
	for i in range(cameras.size()): cameras[i].current = (i == active_cam_idx)
	_update_planar_mirror()


func _move_and_view(s: float, lat: float, cam_idx: int) -> void:
	demo_physics_mode = false
	_reset_car_dynamics()
	car_speed = 0.0
	_place_car_on_track(s, lat)
	_update_road_car_uniforms()
	_apply_camera(cam_idx)
	_update_planar_mirror()
	if touch_controls:
		touch_controls.call("set_visual_feedback", 0.0, 0.0, 0.0, false, 1.0)
	if hud:
		var b := car_root.global_transform.basis
		hud.call("update_state", cur_lap, TOTAL_LAPS, lap_timer, best_lap, car_speed, car_root.global_position, -b.z.normalized(), race_finished, _car_label(), false)


func _simulate_drift_demo(s_start: float, lat_start: float, initial_spd: float, steer_val: float, frames: int, cam_idx: int) -> void:
	# Runs REAL drift physics + skid-mark stamping + dust emission so QA renders prove the live gameplay FX!
	demo_physics_mode = true
	if drift_fx: drift_fx.call("clear_marks")
	_reset_car_dynamics()
	car_speed = initial_spd
	_place_car_on_track(s_start, lat_start)
	_apply_camera(cam_idx)
	for _i in range(frames):
		_step_physics(1.0 / 60.0, 1.0, 0.0, steer_val, true)
	_update_planar_mirror()
	if drift_fx:
		drift_fx.call("burst_smoke_preview")
	if touch_controls:
		touch_controls.call("set_visual_feedback", steer_val, 1.0, 0.0, true, 1.0)
	if hud:
		var b := car_root.global_transform.basis
		hud.call("update_state", cur_lap, TOTAL_LAPS, lap_timer + 14.25, best_lap, car_speed, car_root.global_position, -b.z.normalized(), race_finished, _car_label(), true)


func _build_post_overlay() -> void:
	var layer := CanvasLayer.new(); layer.layer = 10
	var rect := ColorRect.new(); rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pmat := ShaderMaterial.new(); pmat.shader = load("res://shaders/camera_post.gdshader")
	pmat.set_shader_parameter("vignette_strength", 0.14)
	pmat.set_shader_parameter("grain_strength", 0.0)
	pmat.set_shader_parameter("chroma_strength", 0.0)
	rect.material = pmat
	layer.add_child(rect); add_child(layer)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_1: _apply_camera(0)
			KEY_2: _apply_camera(1)
			KEY_3: _apply_camera(2)
			KEY_4: _apply_camera(3)
			KEY_5: _apply_camera(4)
			KEY_6: _apply_camera(5)
			KEY_7: _apply_camera(99)
			KEY_C: _apply_camera(active_cam_idx + 1)
			KEY_V:
				if active_car == "porsche":
					active_car = "ferrari"
				elif active_car == "ferrari":
					active_car = "superbird"
				elif active_car == "superbird":
					active_car = "m4"
				elif active_car == "m4":
					active_car = "db12"
				elif active_car == "db12":
					active_car = "corvette"
				elif active_car == "corvette":
					active_car = "sc18"
				else:
					active_car = "porsche"
				print("SWITCHED CAR TO: ", active_car.to_upper())
				_build_active_car()
			KEY_T:
				_set_controls_visible(not show_touch_controls)
			KEY_G:
				auto_gas_enabled = not auto_gas_enabled
				if touch_controls:
					touch_controls.call("set_auto_gas", auto_gas_enabled)
				print("AUTO GAS: ", "ON" if auto_gas_enabled else "OFF")
			KEY_H:
				if hud: hud.visible = not hud.visible
			KEY_R:
				cur_lap = 1; lap_timer = 0.0; next_sector = 1; race_finished = false; car_speed = 0.0
				_reset_car_dynamics()
				if drift_fx: drift_fx.call("clear_marks")
				_place_car_on_track(18.0, 1.48); _update_road_car_uniforms()


func _step_physics(delta: float, gas: float, brake: float, steer_in: float, _legacy_hb: bool = false) -> void:
	# Realistic drivetrain, aero drag, weight-transfer & friction-circle tire physics (NO drift button!).
	# Cars: Porsche 911 4S (7-spd AWD), Ferrari 458 Spider (7-spd RWD), Superbird (4-spd 426 Hemi), BMW M4 Comp (8-spd M xDrive), Aston Martin DB12 (8-spd RWD twin-turbo V8), Corvette C8 GT3 (8-spd DCT mid-engine V8 RWD), Lamborghini SC18 Alston (7-spd ISR V12 AWD)
	var is_sc18 := active_car == "sc18"
	var is_awd := active_car == "porsche" or active_car == "m4" or is_sc18
	var is_bird := active_car == "superbird"
	var is_m4 := active_car == "m4"
	var is_db12 := active_car == "db12"
	var is_c8 := active_car == "corvette"
	var max_spd := 98.6 if is_sc18 else (86.7 if is_c8 else (90.3 if is_db12 else (80.5 if is_m4 else (73.0 if is_awd else (86.0 if is_bird else 78.0)))))
	var base_accel := 17.4 if is_sc18 else (16.0 if is_c8 else (15.2 if is_db12 else (15.6 if is_m4 else (14.8 if is_awd else (13.4 if is_bird else 14.2)))))
	var drag_k := (base_accel * 0.42) / (max_spd * max_spd)
	var num_gears := 7 if is_sc18 else (8 if (is_m4 or is_db12 or is_c8) else (4 if is_bird else 7))
	var shift_dur := 0.055 if is_sc18 else (0.065 if is_c8 else (0.085 if is_db12 else (0.075 if is_m4 else (0.14 if is_bird else 0.09))))
	var max_slip_rad := deg_to_rad(34.0 if is_sc18 else (37.0 if is_c8 else (36.0 if is_db12 else (33.0 if is_m4 else (28.0 if is_awd else (38.0 if is_bird else 35.0))))))

	# 1. Real steering rack with speed-sensitive damping & caster self-centering return
	var spd_abs := absf(car_speed)
	var steer_spd_scale := lerpf(1.0, 0.52, clampf(spd_abs / max_spd, 0.0, 1.0))
	var steer_rate := (5.8 if absf(steer_in) > 0.04 else 6.8) # slightly quicker self-centering return
	car_steer_angle = lerpf(car_steer_angle, steer_in * steer_spd_scale, clampf(delta * steer_rate, 0.0, 1.0))

	# 2. Automatic transmission & engine torque curve w/ brief upshift torque cut
	var target_gear := clampi(int((spd_abs / max_spd) * float(num_gears)) + 1, 1, num_gears)
	if car_speed > 2.0 and target_gear > car_gear:
		car_gear = target_gear
		car_shift_timer = shift_dur
	elif target_gear < car_gear:
		car_gear = target_gear
	if car_shift_timer > 0.0:
		car_shift_timer = maxf(0.0, car_shift_timer - delta)

	# 3. Longitudinal forces: engine torque, aero drag, rolling resistance, engine braking & hydraulic brakes
	var spd_ratio := clampf(spd_abs / max_spd, 0.0, 1.05)
	var gear_torque := lerpf(1.12, 0.42, clampf(float(car_gear - 1) / float(maxi(1, num_gears - 1)), 0.0, 1.0))
	if car_shift_timer > 0.0:
		gear_torque *= 0.18 # authentic brief shift dip!
	var drive_force := gas * base_accel * gear_torque * (1.0 - 0.18 * spd_ratio)
	var aero_drag := drag_k * car_speed * spd_abs
	var rolling_res := 0.85 * signf(car_speed) if spd_abs > 0.2 else 0.0
	var engine_brake := 2.6 * signf(car_speed) if (gas < 0.05 and brake < 0.05 and spd_abs > 0.4) else 0.0

	if brake > 0.02:
		if car_speed > 1.2:
			# Progressive hydraulic braking (stronger at high speed w/ slight aero assist)
			var brake_dec := brake * (21.5 + 0.08 * spd_abs)
			car_speed = maxf(0.0, car_speed - (brake_dec + aero_drag) * delta)
		else:
			# Smooth reverse gear once vehicle has come to rest
			car_speed = maxf(-12.5, car_speed - brake * 8.5 * delta)
	elif gas > 0.02:
		car_speed = clampf(car_speed + (drive_force - aero_drag - rolling_res) * delta, -12.5, max_spd)
	else:
		car_speed = move_toward(car_speed, 0.0, (absf(aero_drag) + absf(rolling_res) + absf(engine_brake)) * delta)

	# 4. Natural tire friction-circle & weight-transfer oversteer (trail-braking + power-out)
	var spd_fac := clampf(spd_abs / 16.0, 0.0, 1.0)
	var cur_idx := int(_sample_idx(car_s).x)
	var road_c := loop_curv[cur_idx]
	var cent_acc := -road_c * car_speed * car_speed
	var steer_turn_force := car_steer_angle * clampf(spd_abs * 0.24, 0.0, 9.2)
	var grip_limit := 11.2 if is_awd else (9.2 if is_bird else 10.2)
	# Trail-braking shifts load off rear tires; heavy RWD throttle also loosens rear traction!
	var rear_unload := brake * 0.34 + (gas * (0.08 if is_awd else 0.28) * clampf(absf(car_steer_angle) * 1.4, 0.0, 1.0))
	var eff_grip := maxf(0.45, 1.0 - rear_unload)
	var lat_demand := absf(cent_acc * 0.14 + steer_turn_force) / (grip_limit * eff_grip)
	var oversteer_excess := clampf((lat_demand - 0.82) * 1.35, 0.0, 1.0)

	# Natural tail angle from real slip (countersteering smoothly catches & reduces slip!)
	var natural_slip := -car_steer_angle * (deg_to_rad(6.0) + max_slip_rad * oversteer_excess) * spd_fac
	var yaw_resp := 3.6 if oversteer_excess > 0.2 else 6.4
	car_drift_angle = lerpf(car_drift_angle, natural_slip, clampf(delta * yaw_resp, 0.0, 1.0))

	# Lateral motion follows real steering angle + centrifugal corner throw + slide momentum
	var lat_target := steer_turn_force + clampf(cent_acc * (0.13 if is_awd else 0.16), -6.5, 6.5)
	var lat_resp := lerpf(8.8, 3.2, oversteer_excess)
	car_vel_lat = lerpf(car_vel_lat, lat_target, clampf(delta * lat_resp, 0.0, 1.0))

	# Slip intensity (0..1) drives skid marks & tire smoke purely from real tire breakaway!
	var raw_slip := clampf(oversteer_excess * 0.92 + (absf(car_drift_angle) / maxf(0.01, max_slip_rad)) * 0.45, 0.0, 1.0) * spd_fac
	car_slip = lerpf(car_slip, raw_slip, clampf(delta * 8.5, 0.0, 1.0))

	# Weight transfer pitch (squat under throttle, nose dive under braking) & body roll
	var target_pitch := clampf((gas * 0.020 * (1.0 - 0.5 * spd_ratio) - brake * 0.032) * (0.4 + 0.6 * spd_fac), -0.038, 0.024)
	var target_roll := clampf(car_vel_lat * 0.012 + car_drift_angle * 0.048, -0.080, 0.080)
	car_body_pitch = lerpf(car_body_pitch, target_pitch, clampf(delta * 7.8, 0.0, 1.0))
	car_body_roll = lerpf(car_body_roll, target_roll, clampf(delta * 8.2, 0.0, 1.0))

	# Physical wheel spin + front-wheel steering visual animation (for Superbird GLB!)
	car_wheel_spin -= (car_speed / 0.340) * delta
	var front_steer_rad := -car_steer_angle * deg_to_rad(28.0)
	for wk in car_wheel_nodes.keys():
		var wn: Node3D = car_wheel_nodes[wk]
		if not is_instance_valid(wn): continue
		var sy := front_steer_rad if (wk == "FL" or wk == "FR") else 0.0
		wn.basis = Basis(Vector3.UP, sy) * Basis(Vector3.RIGHT, car_wheel_spin)

	if spd_abs > 0.05 or absf(car_vel_lat) > 0.05:
		var prev_s := car_s
		car_s = _wrap_s(car_s + car_speed * delta)
		car_lat += car_vel_lat * delta
		# Soft physical pushback against left granite curb & right steel guardrail
		if car_lat > 3.78:
			car_lat = 3.78; car_vel_lat = minf(car_vel_lat, -0.4); car_speed *= 0.992
		elif car_lat < -3.78:
			car_lat = -3.78; car_vel_lat = maxf(car_vel_lat, 0.4); car_speed *= 0.992
		_place_car_on_track(car_s, car_lat)
		_update_road_car_uniforms()

		# Emit persistent skid marks + realistic tire smoke/dust from exact rear wheel contact points!
		if drift_fx and car_tilt_pivot:
			var road_u := track_up(car_s)
			var wl := car_tilt_pivot.to_global(Vector3(-0.84, 0.0, 1.32))
			var wr := car_tilt_pivot.to_global(Vector3(0.84, 0.0, 1.32))
			var rc := track_center(car_s)
			var rr := track_right(car_s)
			for wp_idx in range(2):
				var wp: Vector3 = wl if wp_idx == 0 else wr
				var lat_w := (wp - rc).dot(rr)
				var crown_w := 0.045 * (1.0 - pow(clampf(lat_w / (ROAD_WIDTH * 0.5), -1.0, 1.0), 2.0))
				wp = rc + rr * lat_w + road_u * crown_w
				if wp_idx == 0: wl = wp
				else: wr = wp
			var vel_w := track_tangent(car_s) * car_speed + rr * car_vel_lat
			drift_fx.call("update_wheels", wl, wr, road_u, vel_w, car_slip, car_speed, absf(car_lat) > 3.15)

		# 4-sector anti-cheat checkpoint progression for 3-lap race!
		var frac := car_s / total_len
		if next_sector == 1 and frac > 0.25 and frac < 0.45: next_sector = 2
		elif next_sector == 2 and frac > 0.50 and frac < 0.70: next_sector = 3
		elif next_sector == 3 and frac > 0.75 and frac < 0.95: next_sector = 4
		elif next_sector == 4 and prev_s > total_len * 0.85 and car_s < total_len * 0.15:
			if best_lap <= 0.0 or lap_timer < best_lap: best_lap = lap_timer
			lap_timer = 0.0; next_sector = 1; cur_lap += 1
			if cur_lap > TOTAL_LAPS:
				race_finished = true; cur_lap = TOTAL_LAPS


func _process(delta: float) -> void:
	if demo_physics_mode: return
	# Keep auto-gas toggle synced between touch button & G key
	if touch_controls:
		auto_gas_enabled = bool(touch_controls.get("auto_gas_enabled"))

	var kb_gas := 1.0 if Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W) else 0.0
	var kb_brake := 1.0 if Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S) else 0.0
	var kb_steer := (1.0 if Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A) else 0.0)

	var tc_gas := float(touch_controls.get("gas_value")) if touch_controls and touch_controls.visible else 0.0
	var tc_brake := float(touch_controls.get("brake_value")) if touch_controls and touch_controls.visible else 0.0
	var tc_steer := float(touch_controls.get("steer_value")) if touch_controls and touch_controls.visible else 0.0

	var brake := maxf(kb_brake, tc_brake)
	var raw_gas := maxf(kb_gas, tc_gas)
	# Auto-gas locks throttle to 1.0 to hold top speed; pressing brake temporarily cuts gas like a real car!
	var gas := 0.0 if brake > 0.06 else (1.0 if auto_gas_enabled else raw_gas)
	var steer_in := clampf(kb_steer + tc_steer, -1.0, 1.0)

	if not race_finished:
		lap_timer += delta
	_step_physics(minf(delta, 0.05), gas, brake, steer_in, false)
	_update_planar_mirror()

	if touch_controls and touch_controls.visible:
		touch_controls.call("set_visual_feedback", car_steer_angle, gas, brake, false, delta)
	if hud:
		var b := car_root.global_transform.basis
		hud.call("update_state", cur_lap, TOTAL_LAPS, lap_timer, best_lap, car_speed, car_root.global_position, -b.z.normalized(), race_finished, _car_label(), car_slip > 0.34, auto_gas_enabled, car_gear)
