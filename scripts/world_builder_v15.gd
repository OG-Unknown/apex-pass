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

const ROAD_WIDTH := 16.0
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
var car_lat := 2.60
var car_pos_world := Vector3.ZERO
var car_heading := 0.0
var car_vel := Vector3.ZERO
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
var auto_gas_enabled := true
var show_touch_controls := false
var demo_physics_mode := false
var cur_lap := 1
var race_total_laps := 3
var race_mode := "race3"            # "race3", "sprint1", "freeroam"
var race_total_time := 0.0
var race_best_lap := 0.0
var lap_timer := 0.0
var best_lap := 0.0
var race_finished := false
var next_sector := 1
var rng := RandomNumberGenerator.new()

# Gran Turismo Career / Economy / Upgrade State
var gt_profile: GTProfile
var gt_menu: CanvasLayer
var gt_menu_open := false
var showcase_cli_mode := false
var showroom_cam: Camera3D
var showroom_orbit_ang := 0.62
var world_env: Environment
var sun_light: DirectionalLight3D
var rain_node: Node3D
var ai_mgr: AIRacerManager
var last_race_info: Dictionary = {}
var fast_mode_mats: Array[ShaderMaterial] = []
var _vis_chunks: Array[Dictionary] = []   # {"mmi": MultiMeshInstance3D, "med_end": float, "low_end": float}
var _fern_fast_mat: ShaderMaterial
var _shrub_fast_mat: ShaderMaterial
var _grass_fast_mat: ShaderMaterial
var post_rect: ColorRect
var post_mat: ShaderMaterial
var mirror_enabled := true
var _last_lod_flag := false
var cur_car_stats: Dictionary = {}
var _drift_combo_pts := 0.0
var _drift_idle_t := 0.0
var _race_drift_cr := 0
var _wall_hits := 0
var _wall_hit_cd := 0.0
var _menu_preview_car := ""

# Asphalt 8 Gameplay, Juice, Audio & Dynamic FX State
var nitro_charge := 0.60            # 0.0 .. 1.0 (starts at 60% so Nitro is ready fast!)
var nitro_active := false
var nitro_norm := 0.0
var _nitro_flame_root: Node3D
var _nitro_plumes: Array[MeshInstance3D] = []
var _nitro_halos: Array[MeshInstance3D] = []
var _nitro_flame_mat: ShaderMaterial
var _nitro_halo_mat: StandardMaterial3D
var _backfire_t := 0.0
var race_audio: Node
var gantry_light_mats: Array[StandardMaterial3D] = []
var countdown_timer := 0.0
var countdown_stage := -1           # 3, 2, 1, 0 (GO!), -1 (inactive)
var no_countdown_cli := false
var _last_player_pos := 4
var _near_miss_cd := 0.0
var _draft_stunt_cd := 0.0
var _speed_demon_cd := 0.0
var _cam_shake := 0.0
var _cam_sway := 0.0
var _cam_pull := 0.0
var _nitro_stunt_cd := 0.0
var _on_curb_rumble := 0.0
var demo_nitro_lock := false

const CAM_CONFIGS := [
	{"local_pos": Vector3(0.0, 2.55, 7.25), "look_local": Vector3(0.0, 0.90, -26.0), "fov": 60.0},
	{"local_pos": Vector3(-1.35, 0.96, 4.05), "look_local": Vector3(0.0, 0.62, 1.6), "fov": 36.0},
	{"local_pos": Vector3(-2.90, 1.08, -4.75), "look_local": Vector3(0.0, 0.62, 0.25), "fov": 41.0},
	{"local_pos": Vector3(2.5, 4.2, 11.8), "look_local": Vector3(0.8, 1.3, -18.0), "fov": 48.0},
	{"local_pos": Vector3(2.25, 0.58, 4.45), "look_local": Vector3(0.45, 0.42, 0.20), "fov": 36.0},
	{"local_pos": Vector3(-3.80, 1.85, 9.20), "look_local": Vector3(-6.80, 0.25, -14.00), "fov": 46.0},
]


func _ready() -> void:
	gt_profile = GTProfile.new()
	gt_profile.load_profile()
	var force_menu := false
	var cli_car_set := false
	var force_no_menu := false
	for a in OS.get_cmdline_user_args():
		if a == "--mobile":
			mobile_4gb_mode = true
		elif a == "--show-controls":
			show_touch_controls = true
		elif a == "--menu":
			force_menu = true
		elif a == "--no-menu":
			force_no_menu = true
		elif a == "--no-countdown":
			no_countdown_cli = true
		elif a == "--car=ferrari":
			active_car = "ferrari"; cli_car_set = true
		elif a == "--car=porsche":
			active_car = "porsche"; cli_car_set = true
		elif a == "--car=superbird":
			active_car = "superbird"; cli_car_set = true
		elif a == "--car=m4":
			active_car = "m4"; cli_car_set = true
		elif a == "--car=db12":
			active_car = "db12"; cli_car_set = true
		elif a == "--car=corvette":
			active_car = "corvette"; cli_car_set = true
		elif a == "--car=sc18":
			active_car = "sc18"; cli_car_set = true
	showcase_cli_mode = cli_car_set
	if not cli_car_set:
		active_car = gt_profile.active_car
	# Honor saved quality tier BEFORE building world meshes so LOW/MEDIUM never waste VRAM on Ultra flora!
	if OS.has_feature("mobile"):
		mobile_4gb_mode = true
	elif not mobile_4gb_mode:
		mobile_4gb_mode = (gt_profile.quality_tier != "ultra")
	_last_lod_flag = mobile_4gb_mode
	_refresh_car_stats()
	if mobile_4gb_mode or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
		show_touch_controls = true
	print("APEX_PASS_V18_MODE: ", gt_profile.quality_tier.to_upper(), " (", RenderingServer.get_current_rendering_method(), ") | CAR: ", active_car.to_upper(), " | CR: ", gt_profile.credits)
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
	_build_asphalt8_trackside()
	_build_active_car()
	_build_drift_fx()
	_place_car_on_track(car_s, car_lat)
	_build_cameras()
	if mobile_4gb_mode:
		_build_low_forest()
	else:
		_build_photogrammetry_nature()
		_build_rain_streaks()
		_build_planar_mirror()
	_build_hud()
	_build_touch_controls()
	_build_post_overlay()
	_build_ai_manager()
	_build_race_audio()
	_build_gt_menu()
	_apply_quality_tier()
	_apply_camera(0)
	_update_road_car_uniforms()
	_update_planar_mirror()
	# Launch directly into live-3D Motorsport Homepage on normal start!
	if force_menu or (not cli_car_set and not force_no_menu):
		_open_gt_menu("home")


func _build_closed_loop() -> void:
	# Compact punchy 0.60x Serpent's Clover (~2.00 km closed circuit, min clearance ~92.6m, 16m wide road!)
	var sc := 0.60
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
	sky_mat.set_shader_parameter("sky_tex", load(_tex_path("res://assets/textures_a8/sky_alps_golden_eq.jpg", "res://assets/textures_a8/sky_alps_golden_eq_m.jpg")))
	sky_mat.set_shader_parameter("sun_dir", env_sun_dir)
	sky_mat.set_shader_parameter("base_energy", 1.02)
	sky_mat.set_shader_parameter("hdr_sun_boost", 1.8 if mobile_4gb_mode else 2.2)

	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_512

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.sky_rotation = Vector3(0.0, deg_to_rad(-14.0), 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.88
	env.ambient_light_energy = 0.78 if mobile_4gb_mode else 0.74
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.99 if mobile_4gb_mode else 0.98
	env.tonemap_white = 3.10 if mobile_4gb_mode else 3.10

	if mobile_4gb_mode or RenderingServer.get_current_rendering_method() != "forward_plus":
		env.ssr_enabled = false
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.volumetric_fog_enabled = false
		env.glow_enabled = (gt_profile == null or gt_profile.quality_tier != "low")
		env.glow_intensity = 0.28
		env.glow_strength = 0.60
		env.glow_bloom = 0.06
		env.glow_hdr_threshold = 1.06
		env.fog_enabled = true
		env.fog_light_color = Color(0.58, 0.66, 0.80)
		env.fog_light_energy = 0.78
		env.fog_sun_scatter = 0.30
		env.fog_density = 0.00020
		env.fog_aerial_perspective = 0.16
		env.fog_sky_affect = 0.03
	else:
		env.ssr_enabled = false
		env.ssao_enabled = true
		env.ssao_radius = 1.15
		env.ssao_intensity = 0.65
		env.ssao_power = 1.20
		env.ssao_detail = 0.0
		env.ssao_horizon = 0.22
		env.ssil_enabled = false
		env.glow_enabled = true
		env.glow_intensity = 0.30
		env.glow_strength = 0.62
		env.glow_bloom = 0.06
		env.glow_hdr_threshold = 1.04
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		env.volumetric_fog_enabled = false
		env.fog_enabled = true
		env.fog_light_color = Color(0.58, 0.66, 0.80)
		env.fog_light_energy = 0.82
		env.fog_sun_scatter = 0.46
		env.fog_density = 0.00019
		env.fog_aerial_perspective = 0.24
		env.fog_sky_affect = 0.04

	world_env = env
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)

	var sun := DirectionalLight3D.new()
	sun_light = sun
	sun.light_color = Color(1.0, 0.89, 0.72)
	sun.light_energy = 1.72 if mobile_4gb_mode else 1.80
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.72
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 0.85
	sun.shadow_blur = 1.55
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if mobile_4gb_mode else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.24
	sun.directional_shadow_max_distance = 58.0 if mobile_4gb_mode else 135.0
	sun.look_at_from_position(env_sun_dir * 120.0, Vector3.ZERO, Vector3.UP)
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.58, 0.76, 1.0)
	fill.light_energy = 0.58 if mobile_4gb_mode else 0.62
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
	var cx := 167.0; var cz := -20.0
	var dx := px - cx; var dz := pz - cz
	var dist := sqrt(dx * dx + dz * dz)
	var roll := (_fbm2(px * 0.0052, pz * 0.0052, 4) - 0.5) * 34.0 + (_ridged_h(px, pz, 0.007) - 0.35) * 22.0
	# Smoothly blend valley elevation toward nearby elevated mountain lobes (eliminates vertical cake-slab walls!)
	var rim := smoothstep_val(340.0, 880.0, dist)
	var base_y := lerpf(-16.0, 22.0, rim) + roll * lerpf(0.32, 1.05, rim)
	var w_sum := 0.0
	var y_sum := 0.0
	var min_safe := 9999.0
	var cell_x := int(floorf(px / 16.0)); var cell_z := int(floorf(pz / 16.0))
	for ox in range(-5, 6):
		for oz in range(-5, 6):
			var key := Vector2i(cell_x + ox, cell_z + oz)
			if road_grid.has(key):
				for rp in road_grid[key]:
					var rpv: Vector3 = rp
					var d2: float = (px - rpv.x) * (px - rpv.x) + (pz - rpv.z) * (pz - rpv.z)
					if d2 < 90.0 * 90.0:
						var w: float = exp(-d2 / (46.0 * 46.0))
						w_sum += w
						y_sum += (rpv.y - 4.2) * w
					if d2 < 46.0 * 46.0:
						var sy: float = rpv.y - 4.2
						if sy < min_safe:
							min_safe = sy
	if w_sum > 0.001:
		var near_t := clampf(w_sum * 0.65, 0.0, 0.88)
		base_y = lerpf(base_y, y_sum / w_sum, near_t)
	if min_safe < 9000.0 and base_y > min_safe:
		base_y = min_safe
	return base_y


func smoothstep_val(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _build_valley_basin() -> void:
	# Sculpted continuous forested alpine valley floor rising cleanly into foothills (ZERO flat beige void!)
	var center := Vector3(167.0, 0.0, -20.0)
	var size := 3200.0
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
	fast_mode_mats.append(mmat)
	mmat.set_shader_parameter("is_valley", 1.0)
	mmat.set_shader_parameter("sun_dir", env_sun_dir)
	mmat.set_shader_parameter("needle_albedo", load("res://assets/textures_v18/forrest_ground_01/forrest_ground_01_diffuse.jpg"))
	mmat.set_shader_parameter("needle_normal", load("res://assets/textures_v18/forrest_ground_01/forrest_ground_01_nor_gl.jpg"))
	mmat.set_shader_parameter("moss_albedo", load("res://assets/textures_a8/alpine_grass_albedo.jpg"))
	mmat.set_shader_parameter("moss_normal", load("res://assets/textures_a8/alpine_grass_normal.jpg"))
	mmat.set_shader_parameter("scree_albedo", load("res://assets/textures_v18/forest_ground_04/forest_ground_04_diffuse.jpg"))
	mmat.set_shader_parameter("scree_normal", load("res://assets/textures_v18/forest_ground_04/forest_ground_04_nor_gl.jpg"))
	mmat.set_shader_parameter("rock_albedo", load(_tex_path("res://assets/textures_v10/mossy_rock_diffuse.jpg", "res://assets/textures_mobile/mossy_rock_diffuse.jpg")))
	mmat.set_shader_parameter("rock_normal", load(_tex_path("res://assets/textures_v10/mossy_rock_nor_gl.jpg", "res://assets/textures_mobile/mossy_rock_nor_gl.jpg")))
	var mi := MeshInstance3D.new(); mi.name = "ValleyBasin"; mi.mesh = st.commit(); mi.material_override = mmat
	mi.layers = 2  # Excluded from planar mirror camera so underside never occludes reflections!
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_alpine_massifs() -> void:
	# 2-layer hyper-realistic jagged North Cascades / Dolomites mountain rings surrounding the 2.0 km circuit!
	var center := Vector3(167.0, -30.0, -20.0)
	var rock_alb = load(_tex_path("res://assets/textures_v10/mossy_rock_diffuse.jpg", "res://assets/textures_mobile/mossy_rock_diffuse.jpg"))
	var rock_nrm = load(_tex_path("res://assets/textures_v10/mossy_rock_nor_gl.jpg", "res://assets/textures_mobile/mossy_rock_nor_gl.jpg"))

	var layers := [
		{"name": "FoothillRange", "foothill": 1.0, "r_in": 480.0, "r_out": 940.0, "h_base": 24.0, "h_peak": 155.0, "rings": 26 if mobile_4gb_mode else 30, "segs": 180 if mobile_4gb_mode else 220},
		{"name": "HighMassifs", "foothill": 0.0, "r_in": 760.0, "r_out": 1580.0, "h_base": 68.0, "h_peak": 460.0, "rings": 34 if mobile_4gb_mode else 46, "segs": 220 if mobile_4gb_mode else 280},
	]
	for cfg in layers:
		var mmat := ShaderMaterial.new()
		mmat.shader = load("res://shaders/mountain_peaks_v18.gdshader")
		fast_mode_mats.append(mmat)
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
	road_mat.set_shader_parameter("asphalt_albedo", load("res://assets/textures_a8/asphalt_race_albedo.jpg"))
	road_mat.set_shader_parameter("asphalt_normal", load("res://assets/textures_a8/asphalt_race_normal.jpg"))
	road_mat.set_shader_parameter("asphalt_rough", load("res://assets/textures_a8/asphalt_race_rough.jpg"))
	road_mat.set_shader_parameter("is_mobile", 1.0 if mobile_4gb_mode else 0.0)
	fast_mode_mats.append(road_mat)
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
	var is_paddock := (s < 126.0 or s > total_len - 52.0)
	if lat < -hw:
		var d := -lat - hw
		# Clean flat motorsport runoff shoulder / paddock terrace beside left red-white FIA curb!
		if is_paddock and d < 22.0:
			return -0.04
		if d < 2.2:
			return -0.04 - d * 0.02
		var bank := d - 2.2
		var rise := 6.6 * (1.0 - exp(-bank * 0.10))
		var taper := smoothstep_val(18.0, 34.0, bank) * 14.0
		return -0.08 + rise - taper + (n1 * 0.72 + n2 * 0.34) * clampf(bank / 6.0, 0.0, 1.0)
	elif lat > hw:
		var d := lat - hw
		if d < 2.0: return -0.02 - d * 0.03
		var drop := d - 2.0
		return -0.08 - 16.5 * (1.0 - exp(-drop * 0.058)) + (n1 * 0.78 + n2 * 0.36) * clampf(drop / 6.5, 0.0, 1.0)
	return -0.14


func _build_terrain() -> void:
	# Embankment offsets anchored cleanly to ROAD_WIDTH * 0.5 (8.0m) -> fits easily inside 92m clearance!
	var hw := ROAD_WIDTH * 0.5
	var lats := [-(hw + 46.0), -(hw + 32.0), -(hw + 22.0), -(hw + 14.5), -(hw + 9.2), -(hw + 5.6), -(hw + 3.4), -(hw + 2.55), -(hw + 2.15), -(hw + 1.80), -(hw + 1.22), -(hw + 0.60), -(hw + 0.28), -(hw - 0.05),
				  (hw - 0.05), (hw + 0.60), (hw + 1.70), (hw + 3.90), (hw + 7.80), (hw + 13.5), (hw + 21.0), (hw + 32.0), (hw + 46.0)]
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
			var y_off := _terrain_height_offset(s, lat)
			# Blend outermost embankment skirts smoothly down into the valley floor (no sudden vertical drop walls!)
			if j == 0 or j == cols - 1:
				var vx := c.x + r.x * lat
				var vz := c.z + r.z * lat
				var vy := _valley_height(vx, vz) - 1.5
				verts[idx] = Vector3(vx, minf(c.y - 10.5, vy), vz)
			elif j == 1 or j == cols - 2:
				var vx := c.x + r.x * lat
				var vz := c.z + r.z * lat
				var vy := _valley_height(vx, vz) + 1.2
				verts[idx] = Vector3(vx, lerpf(c.y + y_off, minf(c.y - 3.5, vy), 0.45), vz)
			else:
				verts[idx] = c + r * lat + Vector3.UP * y_off
			uvs[idx] = Vector2(lat * 0.35, s * 0.35)
			var ed := absf(lat) - hw
			var grav := clampf(1.0 - maxf(0.0, ed) / 1.55, 0.0, 1.0)
			if absf(lat) < hw: grav = 0.2
			var wet_bed := clampf(1.0 - absf(lat + (hw + 1.22)) / 0.96, 0.0, 1.0) if (lat < -(hw + 0.28) and lat > -(hw + 2.18)) else 0.0
			colors[idx] = Color(grav, clampf((ed - 2.0) / 5.0, 0.0, 1.0), wet_bed, 1.0)

	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in range(ring_cnt):
		var r1 := (ri + 1) % ring_cnt
		for j in range(cols - 1):
			if lats[j] == -(hw - 0.05) and lats[j + 1] == (hw - 0.05): continue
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
	fast_mode_mats.append(tmat)
	tmat.set_shader_parameter("is_valley", 0.0)
	tmat.set_shader_parameter("sun_dir", env_sun_dir)
	tmat.set_shader_parameter("needle_albedo", load("res://assets/textures_v18/forrest_ground_01/forrest_ground_01_diffuse.jpg"))
	tmat.set_shader_parameter("needle_normal", load("res://assets/textures_v18/forrest_ground_01/forrest_ground_01_nor_gl.jpg"))
	tmat.set_shader_parameter("moss_albedo", load("res://assets/textures_a8/alpine_grass_albedo.jpg"))
	tmat.set_shader_parameter("moss_normal", load("res://assets/textures_a8/alpine_grass_normal.jpg"))
	tmat.set_shader_parameter("scree_albedo", load("res://assets/textures_v18/forest_ground_04/forest_ground_04_diffuse.jpg"))
	tmat.set_shader_parameter("scree_normal", load("res://assets/textures_v18/forest_ground_04/forest_ground_04_nor_gl.jpg"))
	tmat.set_shader_parameter("rock_albedo", load(_tex_path("res://assets/textures_v10/mossy_rock_diffuse.jpg", "res://assets/textures_mobile/mossy_rock_diffuse.jpg")))
	tmat.set_shader_parameter("rock_normal", load(_tex_path("res://assets/textures_v10/mossy_rock_nor_gl.jpg", "res://assets/textures_mobile/mossy_rock_nor_gl.jpg")))

	var mi := MeshInstance3D.new(); mi.name = "TrackTerrain"; mi.mesh = st.commit(); mi.material_override = tmat
	mi.layers = 2  # Excluded from planar mirror camera!
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)


func _build_left_stone_curb() -> void:
	var hw := ROAD_WIDTH * 0.5
	var profile := [
		Vector2(-(hw - 0.02), -0.24), Vector2(-(hw - 0.02), 0.14), Vector2(-(hw + 0.03), 0.24),
		Vector2(-(hw + 0.43), 0.24), Vector2(-(hw + 0.48), 0.16), Vector2(-(hw + 0.48), -0.32),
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
	curb_mat.albedo_color = Color(1.0, 1.0, 1.0)
	curb_mat.albedo_texture = load("res://assets/textures_a8/curb_red_white_albedo.jpg")
	curb_mat.normal_enabled = true
	curb_mat.normal_texture = load("res://assets/textures_a8/curb_red_white_normal.jpg")
	curb_mat.normal_scale = 1.65; curb_mat.roughness = 0.72; curb_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	curb_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var curb_mi := MeshInstance3D.new(); curb_mi.name = "LeftStoneCurb"
	curb_mi.mesh = st.commit(); curb_mi.material_override = curb_mat
	curb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(curb_mi)

	# Matching crisp right-side FIA red/white motorsport rumble curb!
	var st_r := SurfaceTool.new(); st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_prof := [
		Vector2(hw - 0.04, -0.06), Vector2(hw + 0.02, 0.08),
		Vector2(hw + 0.68, 0.14), Vector2(hw + 0.78, -0.14),
	]
	for ri in range(ring_cnt):
		var i0 := (ri * step) % SAMPLE_N; var i1 := (((ri + 1) % ring_cnt) * step) % SAMPLE_N
		var c0 := loop_pts[i0]; var c1 := loop_pts[i1]
		var r0 := loop_right[i0]; var r1 := loop_right[i1]
		var s0 := loop_s[i0]; var s1 := (total_len if i1 == 0 else loop_s[i1])
		for k in range(r_prof.size() - 1):
			var pr0: Vector2 = r_prof[k]; var pr1: Vector2 = r_prof[k + 1]
			st_r.set_uv(Vector2(s0 * 0.24, float(k) / 3.0)); st_r.add_vertex(c0 + r0 * pr0.x + Vector3.UP * pr0.y)
			st_r.set_uv(Vector2(s0 * 0.24, float(k + 1) / 3.0)); st_r.add_vertex(c0 + r0 * pr1.x + Vector3.UP * pr1.y)
			st_r.set_uv(Vector2(s1 * 0.24, float(k + 1) / 3.0)); st_r.add_vertex(c1 + r1 * pr1.x + Vector3.UP * pr1.y)
			st_r.set_uv(Vector2(s0 * 0.24, float(k) / 3.0)); st_r.add_vertex(c0 + r0 * pr0.x + Vector3.UP * pr0.y)
			st_r.set_uv(Vector2(s1 * 0.24, float(k + 1) / 3.0)); st_r.add_vertex(c1 + r1 * pr1.x + Vector3.UP * pr1.y)
			st_r.set_uv(Vector2(s1 * 0.24, float(k) / 3.0)); st_r.add_vertex(c1 + r1 * pr0.x + Vector3.UP * pr0.y)
	st_r.generate_normals()
	var curb_r_mi := MeshInstance3D.new(); curb_r_mi.name = "RightFIACurb"
	curb_r_mi.mesh = st_r.commit(); curb_r_mi.material_override = curb_mat
	curb_r_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(curb_r_mi)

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
		# Skip redundant curb posts behind the solid Start/Finish TecPro paddock wall
		var is_pad := (s < 120.0 or s > total_len - 46.0)
		var b := Basis.looking_at(track_tangent(s), Vector3.UP)
		var base := track_center(s) + track_right(s) * -(hw + 0.56) + Vector3.UP * (0.16 if not is_pad else -20.0)
		pmm.set_instance_transform(i, Transform3D(b, base + Vector3.UP * 0.32))
		rmm.set_instance_transform(i, Transform3D(b, base + Vector3.UP * 0.54))
	var pmmi := MultiMeshInstance3D.new(); pmmi.name = "LeftCurbPosts"; pmmi.multimesh = pmm; pmmi.material_override = post_mat; pmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(pmmi)
	var rmmi := MultiMeshInstance3D.new(); rmmi.name = "LeftCurbReflectors"; rmmi.multimesh = rmm; rmmi.material_override = ref_mat; rmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(rmmi)


func _build_roadside_stream() -> void:
	# Replaced watery ditch strip with clean flat motorsport runoff apron along red/white FIA curb.
	return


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
	rail_mat.albedo_color = Color(0.66, 0.69, 0.73)
	rail_mat.metallic = 0.76; rail_mat.roughness = 0.34
	rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rail_mi := MeshInstance3D.new(); rail_mi.name = "RightGuardrail"; rail_mi.mesh = st.commit(); rail_mi.material_override = rail_mat
	rail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(rail_mi)

	var post_box := BoxMesh.new(); post_box.size = Vector3(0.14, 1.02, 0.14)
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.28, 0.31, 0.35)
	post_mat.metallic = 0.72; post_mat.roughness = 0.44
	var pspacing := 4.5 if mobile_4gb_mode else 3.2
	var count := int(total_len / pspacing)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = post_box; mm.instance_count = count
	var rbox := BoxMesh.new(); rbox.size = Vector3(0.036, 0.095, 0.024)
	var rmat := StandardMaterial3D.new(); rmat.albedo_color = Color(1.0, 0.62, 0.10)
	rmat.emission_enabled = true; rmat.emission = Color(1.0, 0.55, 0.08); rmat.emission_energy_multiplier = 2.0
	var rmm := MultiMesh.new(); rmm.transform_format = MultiMesh.TRANSFORM_3D; rmm.mesh = rbox; rmm.instance_count = int(count / 3)
	for i in range(count):
		var s := i * pspacing; var f := track_tangent(s); var r := track_right(s)
		var base := track_center(s) + r * (rail_lat + 0.16) + Vector3.UP * _terrain_height_offset(s, rail_lat + 0.16)
		mm.set_instance_transform(i, Transform3D(Basis.looking_at(f, Vector3.UP), base + Vector3.UP * 0.30))
		if i % 3 == 0 and (i / 3) < rmm.instance_count:
			var rp := track_center(s) + r * (rail_lat - 0.065) + Vector3.UP * (_terrain_height_offset(s, rail_lat) + 0.59)
			rmm.set_instance_transform(i / 3, Transform3D(Basis.looking_at(f, Vector3.UP), rp))
	var mmi := MultiMeshInstance3D.new(); mmi.name = "RightGuardrailPosts"; mmi.multimesh = mm; mmi.material_override = post_mat; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mmi)
	var rmmi := MultiMeshInstance3D.new(); rmmi.name = "RightGuardrailReflectors"; rmmi.multimesh = rmm; rmmi.material_override = rmat; rmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(rmmi)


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
	sign_mat.albedo_texture = load("res://assets/textures_a8/gantry_banner_a8.jpg")
	sign_mat.emission_enabled = true
	sign_mat.emission_texture = load("res://assets/textures_a8/gantry_banner_a8.jpg")
	sign_mat.emission_energy_multiplier = 0.62
	sign_mat.metallic = 0.25; sign_mat.roughness = 0.28; sign_mat.clearcoat_enabled = true; sign_mat.clearcoat = 0.40

	var amber_pod := StandardMaterial3D.new()
	amber_pod.albedo_color = Color(1.0, 0.78, 0.40); amber_pod.emission_enabled = true
	amber_pod.emission = Color(1.0, 0.76, 0.36); amber_pod.emission_energy_multiplier = 2.8

	var start_red := StandardMaterial3D.new()
	start_red.albedo_color = Color(0.95, 0.12, 0.08); start_red.emission_enabled = true
	start_red.emission = Color(1.0, 0.14, 0.06); start_red.emission_energy_multiplier = 2.6

	# Place truss towers cleanly OUTSIDE left curb and right guardrail of the 16m wide circuit
	var hw := ROAD_WIDTH * 0.5
	var lx := -(hw + 2.25); var rx := hw + 2.15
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

	# Horizontal overhead space-frame lattice truss spanning the road (taller clean proportions!)
	for dy in [5.55, 7.65]:
		for dz in [-0.42, 0.42]:
			_add_beam(g, Vector3(lx, dy, dz), Vector3(rx, dy, dz), 0.14, steel)
	var bays := 10
	for bi in range(bays):
		var x0 := lerpf(lx, rx, float(bi) / bays)
		var x1 := lerpf(lx, rx, float(bi + 1) / bays)
		for dz in [-0.42, 0.42]:
			_add_beam(g, Vector3(x0, 5.55, dz), Vector3(x0, 7.65, dz), 0.08, steel)
			_add_beam(g, Vector3(x0, 5.55, dz), Vector3(x1, 7.65, dz), 0.07, steel)
		_add_beam(g, Vector3(x0, 5.55, -0.42), Vector3(x0, 5.55, 0.42), 0.08, steel)
		_add_beam(g, Vector3(x0, 7.65, -0.42), Vector3(x0, 7.65, 0.42), 0.08, steel)

	# Double-sided naturally proportioned Asphalt 8 Start/Finish banner ("APEX PASS • ALPS CIRCUIT")!
	var back_plate := MeshInstance3D.new(); var bp_m := BoxMesh.new(); bp_m.size = Vector3(13.2, 2.86, 0.14)
	back_plate.mesh = bp_m; back_plate.position = Vector3(-0.05, 6.60, 0.48); back_plate.material_override = steel; g.add_child(back_plate)
	var sign_q := QuadMesh.new(); sign_q.size = Vector2(12.8, 2.74)
	var face_f := MeshInstance3D.new(); face_f.mesh = sign_q
	face_f.position = Vector3(-0.05, 6.60, 0.56); face_f.material_override = sign_mat; g.add_child(face_f)
	var face_b := MeshInstance3D.new(); face_b.mesh = sign_q
	face_b.position = Vector3(-0.05, 6.60, -0.56); face_b.rotation.y = PI; face_b.material_override = sign_mat; g.add_child(face_b)
	var back_plate_b := MeshInstance3D.new(); back_plate_b.mesh = bp_m
	back_plate_b.position = Vector3(-0.05, 6.60, -0.48); back_plate_b.material_override = steel; g.add_child(back_plate_b)

	# 5 subtle recessed warm amber racing downlight pods + F1-style start light housing
	var pod_mesh := BoxMesh.new(); pod_mesh.size = Vector3(0.46, 0.07, 0.22)
	for px in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		var pod := MeshInstance3D.new(); pod.mesh = pod_mesh
		pod.position = Vector3(px, 5.14, 0.0); pod.material_override = amber_pod; g.add_child(pod)
	# Compact overhead race start light bar mounted cleanly underneath signboard (5 independent F1 start lights!)
	var bar_box := MeshInstance3D.new(); var bbm := BoxMesh.new(); bbm.size = Vector3(2.8, 0.34, 0.18)
	bar_box.mesh = bbm; bar_box.position = Vector3(0.0, 4.78, 0.48); bar_box.material_override = steel; g.add_child(bar_box)
	var dot_m := CylinderMesh.new(); dot_m.top_radius = 0.085; dot_m.bottom_radius = 0.085; dot_m.height = 0.08
	gantry_light_mats.clear()
	for dx in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var lm := start_red.duplicate() as StandardMaterial3D
		gantry_light_mats.append(lm)
		var lt := MeshInstance3D.new(); lt.mesh = dot_m; lt.rotation.x = PI * 0.5
		lt.position = Vector3(dx, 4.78, 0.58); lt.material_override = lm; lt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(lt)
	# Merge static gantry beams/plates/signage by (material, cast_shadow) -> 107 draws down to ~6!
	_merge_static_children_by_material(g, gantry_light_mats)


func _merge_static_children_by_material(root_node: Node3D, skip_mats: Array = []) -> void:
	var buckets: Dictionary = {}
	var to_free: Array[MeshInstance3D] = []
	var skip_ids: Dictionary = {}
	for sm in skip_mats:
		if sm is Material:
			skip_ids[(sm as Material).get_rid().get_id()] = true
	var stack: Array[Node] = []
	for ch in root_node.get_children():
		stack.append(ch)
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var m: Mesh = mi.mesh
				var mat: Material = mi.material_override
				if mat == null and m.get_surface_count() > 0:
					mat = m.surface_get_material(0)
				if mat != null and skip_ids.has(mat.get_rid().get_id()):
					continue
				var casts := (mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
				var mid := str(mat.get_rid().get_id()) if mat != null else "null"
				var bkey := "%s_%d" % [mid, 1 if casts else 0]
				if not buckets.has(bkey):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					buckets[bkey] = {"st": st, "mat": mat, "casts": casts, "count": 0}
				var b: Dictionary = buckets[bkey]
				var st_b: SurfaceTool = b["st"]
				var rel_xf := Transform3D.IDENTITY
				var w: Node = mi
				while w != null and w != root_node:
					if w is Node3D:
						rel_xf = (w as Node3D).transform * rel_xf
					w = w.get_parent()
				for s in range(m.get_surface_count()):
					st_b.append_from(m, s, rel_xf)
				b["count"] = int(b["count"]) + 1
				to_free.append(mi)
		else:
			for ch in cur.get_children():
				stack.append(ch)
	if buckets.is_empty():
		return
	for mi in to_free:
		if is_instance_valid(mi):
			mi.get_parent().remove_child(mi)
			mi.queue_free()
	var idx := 0
	for bkey in buckets.keys():
		var b: Dictionary = buckets[bkey]
		if int(b["count"]) <= 0:
			continue
		var st_b: SurfaceTool = b["st"]
		var merged_mi := MeshInstance3D.new()
		merged_mi.name = "%s_Merged_%d" % [root_node.name, idx]
		merged_mi.mesh = st_b.commit()
		merged_mi.material_override = b["mat"]
		merged_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(b["casts"]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_node.add_child(merged_mi)
		idx += 1


func _build_corner_chevrons() -> void:
	# Authentic Asphalt 8 glowing amber-black corner chevron signs on anchored dark steel posts!
	var face_q := QuadMesh.new(); face_q.size = Vector2(1.92, 0.96)
	var post_m := BoxMesh.new(); post_m.size = Vector3(0.10, 2.35, 0.10)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_texture = load("res://assets/textures_a8/chevron_arrow_a8.jpg")
	cmat.emission_enabled = true
	cmat.emission_texture = load("res://assets/textures_a8/chevron_arrow_a8.jpg")
	cmat.emission_energy_multiplier = 0.95
	cmat.metallic = 0.22; cmat.roughness = 0.36; cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pmat := StandardMaterial3D.new(); pmat.albedo_color = Color(0.14, 0.15, 0.17); pmat.metallic = 0.80; pmat.roughness = 0.42
	var b_xfs: Array[Transform3D] = []; var p_xfs: Array[Transform3D] = []
	for k in range(0, SAMPLE_N, 7):
		var c_val := loop_curv[k]
		if absf(c_val) > 0.0110:
			var outside_lat := -(ROAD_WIDTH * 0.5 + 2.35) if c_val < 0.0 else (ROAD_WIDTH * 0.5 + 1.95)
			var g_y := _terrain_height_offset(loop_s[k], outside_lat)
			var base := loop_pts[k] + loop_right[k] * outside_lat + Vector3.UP * g_y
			var b := Basis.looking_at(loop_tan[k], Vector3.UP)
			var bx := b.scaled(Vector3(-1.0 if c_val < 0.0 else 1.0, 1.0, 1.0))
			b_xfs.append(Transform3D(bx, base + Vector3.UP * 2.02 - loop_tan[k] * 0.06))
			p_xfs.append(Transform3D(b, base + Vector3.UP * 0.98))
	if b_xfs.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = face_q; mm.instance_count = b_xfs.size()
	var pm := MultiMesh.new(); pm.transform_format = MultiMesh.TRANSFORM_3D; pm.mesh = post_m; pm.instance_count = p_xfs.size()
	for i in range(b_xfs.size()):
		mm.set_instance_transform(i, b_xfs[i])
		pm.set_instance_transform(i, p_xfs[i])
	var mmi := MultiMeshInstance3D.new(); mmi.name = "CornerChevrons"; mmi.multimesh = mm; mmi.material_override = cmat; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mmi)
	var pmmi := MultiMeshInstance3D.new(); pmmi.name = "ChevronPosts"; pmmi.multimesh = pm; pmmi.material_override = pmat; pmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(pmmi)


func _build_grandstand_at(s_mid: float, side: float, length_m: float, label: String) -> void:
	# ZERO fake 2D crowd photo walls! ZERO brutalist triangle wedge walls! ZERO neon cyan slab canopies!
	# Builds real Red Bull Ring x Asphalt 8 Alps 3D timber/dark-steel/glass motorsport architecture!
	var g := Node3D.new(); g.name = label
	var hw := ROAD_WIDTH * 0.5
	var lat := side * (hw + 6.8)
	var base := track_center(s_mid) + track_right(s_mid) * lat
	base.y += _terrain_height_offset(s_mid, lat)
	var face_n := -track_right(s_mid) * side
	face_n.y = 0.0; face_n = face_n.normalized()
	var right_a := Vector3.UP.cross(face_n).normalized()
	var basis := Basis(right_a, Vector3.UP, face_n)
	g.global_transform = Transform3D(basis, base)
	add_child(g)

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.11, 0.13, 0.16); steel.metallic = 0.80; steel.roughness = 0.34
	var slate := StandardMaterial3D.new()
	slate.albedo_color = Color(0.20, 0.22, 0.24); slate.roughness = 0.86
	var concrete := StandardMaterial3D.new()
	concrete.albedo_texture = load("res://assets/textures_a8/concrete_arch_a8.jpg")
	concrete.albedo_color = Color(0.68, 0.68, 0.66); concrete.roughness = 0.90
	concrete.uv1_scale = Vector3(maxf(3.0, roundf(length_m / 6.0)), 1.0, 1.0)
	var timber := StandardMaterial3D.new()
	timber.albedo_texture = load("res://assets/textures_v18/pine_bark/pine_bark_diffuse.jpg")
	timber.albedo_color = Color(0.76, 0.54, 0.36); timber.roughness = 0.78
	timber.uv1_scale = Vector3(3.0, 1.0, 1.0)
	var timber_warm := StandardMaterial3D.new()
	timber_warm.albedo_color = Color(0.56, 0.37, 0.22); timber_warm.roughness = 0.74
	var glass_dark := StandardMaterial3D.new()
	glass_dark.albedo_color = Color(0.08, 0.14, 0.20, 0.88)
	glass_dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_dark.metallic = 0.35; glass_dark.roughness = 0.08
	glass_dark.clearcoat_enabled = true; glass_dark.clearcoat = 0.90
	var glass_rail := StandardMaterial3D.new()
	glass_rail.albedo_color = Color(0.62, 0.78, 0.86, 0.30)
	glass_rail.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_rail.roughness = 0.06; glass_rail.metallic = 0.15
	var warm_glow := StandardMaterial3D.new()
	warm_glow.albedo_color = Color(0.86, 0.72, 0.48)
	warm_glow.emission_enabled = true; warm_glow.emission = Color(1.0, 0.76, 0.40); warm_glow.emission_energy_multiplier = 0.88
	var glass_lounge := StandardMaterial3D.new()
	glass_lounge.albedo_color = Color(0.06, 0.11, 0.16, 0.80)
	glass_lounge.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_lounge.metallic = 0.55; glass_lounge.roughness = 0.06
	glass_lounge.clearcoat_enabled = true; glass_lounge.clearcoat = 0.92
	var red_seat := StandardMaterial3D.new()
	red_seat.albedo_color = Color(0.58, 0.10, 0.10); red_seat.roughness = 0.68
	var seat_dark := StandardMaterial3D.new()
	seat_dark.albedo_color = Color(0.16, 0.18, 0.21); seat_dark.roughness = 0.70

	var steel_xfs: Array[Transform3D] = []
	var tread_xfs: Array[Transform3D] = []
	var _push_box := func(arr: Array[Transform3D], pos: Vector3, sz: Vector3):
		arr.append(Transform3D(Basis.from_scale(sz), pos))

	if "Main" in label:
		# === 1. Grounded Architectural Stone-Concrete Retaining Base (NO floating gap!) ===
		var plinth := MeshInstance3D.new(); var pm := BoxMesh.new(); pm.size = Vector3(length_m, 4.6, 8.8)
		plinth.mesh = pm; plinth.position = Vector3(0.0, -1.1, -4.1); plinth.material_override = concrete; g.add_child(plinth)
		# Dark anodized steel coping band along top edge of retaining wall
		var coping := MeshInstance3D.new(); var cpm := BoxMesh.new(); cpm.size = Vector3(length_m + 0.3, 0.22, 0.56)
		coping.mesh = cpm; coping.position = Vector3(0.0, 1.24, 0.18); coping.material_override = steel; g.add_child(coping)

		# Physical 3D seat bench rails alternating racing-red & dark slate (real geometric shading!)
		var num_rows := 7
		var row_depth := 0.82
		var row_rise := 0.46
		for ri in range(num_rows):
			var rz := -0.45 - float(ri) * row_depth
			var ry := 1.20 + float(ri) * row_rise
			var step_b := MeshInstance3D.new(); var sm := BoxMesh.new(); sm.size = Vector3(length_m - 0.8, 0.48, row_depth + 0.08)
			step_b.mesh = sm; step_b.position = Vector3(0.0, ry + 0.22, rz); step_b.material_override = slate; g.add_child(step_b)
			var seat_b := MeshInstance3D.new(); var sbm := BoxMesh.new(); sbm.size = Vector3(length_m - 1.8, 0.24, 0.32)
			seat_b.mesh = sbm; seat_b.position = Vector3(0.0, ry + 0.58, rz - 0.10)
			seat_b.material_override = red_seat if (ri == 2 or ri == 4) else seat_dark
			g.add_child(seat_b)
			# Crisp vertical steel seat-bay dividers (batched into 1 MultiMesh!)
			for di in range(9):
				var dx_s := lerpf(-length_m * 0.44, length_m * 0.44, float(di) / 8.0)
				_push_box.call(steel_xfs, Vector3(dx_s, ry + 0.59, rz - 0.09), Vector3(0.08, 0.30, 0.36))

		# Two REAL stepped concrete stair aisles (14 physical treads each — batched into 1 MultiMesh!)
		for ax in [-length_m * 0.18, length_m * 0.18]:
			for ti in range(14):
				var tf := float(ti) / 13.0
				_push_box.call(tread_xfs, Vector3(ax, lerpf(1.36, 4.46, tf), lerpf(-0.18, -5.50, tf)), Vector3(1.62, 0.24, 0.44))
			for hr_s in [-0.78, 0.78]:
				_add_beam(g, Vector3(ax + hr_s, 1.98, -0.18), Vector3(ax + hr_s, 5.12, -5.45), 0.052, steel)
				for pi in [0.0, 0.33, 0.66, 1.0]:
					var py_b := lerpf(1.36, 4.46, pi)
					var pz_b := lerpf(-0.18, -5.50, pi)
					_push_box.call(steel_xfs, Vector3(ax + hr_s, py_b + 0.34, pz_b), Vector3(0.042, 0.68, 0.042))

		# === 3. Sleek Front Glass Safety Balustrade ===
		var gr := MeshInstance3D.new(); var grm := BoxMesh.new(); grm.size = Vector3(length_m - 0.4, 0.86, 0.06)
		gr.mesh = grm; gr.position = Vector3(0.0, 1.76, 0.14); gr.material_override = glass_rail; g.add_child(gr)
		var hrail := MeshInstance3D.new(); var hrm := BoxMesh.new(); hrm.size = Vector3(length_m, 0.07, 0.10)
		hrail.mesh = hrm; hrail.position = Vector3(0.0, 2.22, 0.14); hrail.material_override = steel; g.add_child(hrail)

		# === 4. Upper VIP Alpine Timber & Smoked-Glass Hospitality Gallery ===
		var back_z := -6.35
		var gal_y := 4.45
		var gal_h := 3.55
		# Solid lower rear wall
		var wall_b := MeshInstance3D.new(); var wbm := BoxMesh.new(); wbm.size = Vector3(length_m + 0.4, 9.2, 1.4)
		wall_b.mesh = wbm; wall_b.position = Vector3(0.0, 3.6, back_z - 1.5); wall_b.material_override = slate; g.add_child(wall_b)
		# Warm alpine timber cladding fascia band right above top seating row
		var clad := MeshInstance3D.new(); var clm := BoxMesh.new(); clm.size = Vector3(length_m + 0.4, 0.90, 0.42)
		clad.mesh = clm; clad.position = Vector3(0.0, gal_y + gal_h - 0.15, back_z - 0.65); clad.material_override = timber; g.add_child(clad)
		# Warm golden glowing lounge interior plane + recessed architectural ceiling strips behind smoked glass!
		var glow_bg := MeshInstance3D.new(); var gbm := QuadMesh.new(); gbm.size = Vector2(length_m - 2.0, 2.45)
		glow_bg.mesh = gbm; glow_bg.position = Vector3(0.0, gal_y + 1.45, back_z - 0.82); glow_bg.material_override = warm_glow; g.add_child(glow_bg)
		# Dark interior room divider silhouettes (batched!)
		for icx in range(5):
			var ix := lerpf(-length_m * 0.36, length_m * 0.36, float(icx) / 4.0)
			_push_box.call(steel_xfs, Vector3(ix, gal_y + 1.45, back_z - 0.76), Vector3(0.85, 2.55, 0.14))
		# Warm lower hospitality fascia band (recessed lighting trough)
		var l_strip := MeshInstance3D.new(); var lstm := BoxMesh.new(); lstm.size = Vector3(length_m - 1.6, 0.18, 0.12)
		l_strip.mesh = lstm; l_strip.position = Vector3(0.0, gal_y + 2.56, back_z - 0.50); l_strip.material_override = warm_glow; g.add_child(l_strip)
		# Floor-to-ceiling smoked glass hospitality glazing + sleek dark horizontal transom bar + batched mullions!
		var glz := MeshInstance3D.new(); var glzm := BoxMesh.new(); glzm.size = Vector3(length_m - 1.2, 2.65, 0.10)
		glz.mesh = glzm; glz.position = Vector3(0.0, gal_y + 1.45, back_z - 0.56); glz.material_override = glass_lounge; g.add_child(glz)
		_push_box.call(steel_xfs, Vector3(0.0, gal_y + 2.05, back_z - 0.48), Vector3(length_m - 0.6, 0.14, 0.18))
		for gmi in range(13):
			var gx_m := lerpf(-length_m * 0.46, length_m * 0.46, float(gmi) / 12.0)
			_push_box.call(steel_xfs, Vector3(gx_m, gal_y + 1.45, back_z - 0.49), Vector3(0.12, 2.68, 0.18))

		# Steel structural I-beam columns + mullions + cantilevered roof trusses!
		var n_cols := 7
		var roof_z := -3.45
		var roof_y := 8.65
		var roof_d := 8.6
		var col_m := BoxMesh.new(); col_m.size = Vector3(0.32, 9.6, 0.42)
		var rib_m := BoxMesh.new(); rib_m.size = Vector3(0.24, 0.34, roof_d - 0.5)
		for ci in range(n_cols):
			var cx := lerpf(-length_m * 0.48, length_m * 0.48, float(ci) / float(n_cols - 1))
			var col := MeshInstance3D.new(); col.mesh = col_m
			col.position = Vector3(cx, 3.85, back_z - 0.48); col.material_override = steel; g.add_child(col)
			# Visible architectural front mullion strut rising behind parapet? No — clean unobstructed view!
			var rib := MeshInstance3D.new(); rib.mesh = rib_m
			rib.position = Vector3(cx, roof_y - 0.28, roof_z); rib.rotation.x = deg_to_rad(-4.5); rib.material_override = steel; g.add_child(rib)
			# Diagonal steel cantilever truss strut anchored into rear column
			_add_beam(g, Vector3(cx, gal_y + 1.5, back_z - 0.42), Vector3(cx, roof_y - 0.22, -1.35), 0.13, steel)

		# === 5. Clean Framed Side Architectural Screens (positive +29° matches seating slope!) ===
		for ex in [-length_m * 0.5 + 0.12, length_m * 0.5 - 0.12]:
			var sframe := MeshInstance3D.new(); var sfm := BoxMesh.new(); sfm.size = Vector3(0.28, 8.9, 2.0)
			sframe.mesh = sfm; sframe.position = Vector3(ex, 3.6, back_z - 0.8); sframe.material_override = timber; g.add_child(sframe)
			var srail := MeshInstance3D.new(); var srm := BoxMesh.new(); srm.size = Vector3(0.18, 0.65, 5.95)
			srail.mesh = srm; srail.position = Vector3(ex, 2.95, -2.92); srail.rotation.x = deg_to_rad(29.0); srail.material_override = steel; g.add_child(srail)

		# === 6. Sleek Dark-Slate Overhanging Roof + Warm Alpine Wood Soffit + Recessed Downlights ===
		var roof := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(length_m + 1.6, 0.34, roof_d)
		roof.mesh = rm; roof.position = Vector3(0.0, roof_y, roof_z); roof.rotation.x = deg_to_rad(-4.5)
		roof.material_override = steel; g.add_child(roof)
		var soffit := MeshInstance3D.new(); var sfm2 := BoxMesh.new(); sfm2.size = Vector3(length_m + 1.0, 0.10, roof_d - 0.6)
		soffit.mesh = sfm2; soffit.position = Vector3(0.0, roof_y - 0.20, roof_z); soffit.rotation.x = deg_to_rad(-4.5)
		soffit.material_override = timber_warm; g.add_child(soffit)
		var led_pod := BoxMesh.new(); led_pod.size = Vector3(0.75, 0.05, 0.18)
		for li in range(6):
			var lx := lerpf(-length_m * 0.42, length_m * 0.42, float(li) / 5.0)
			var pod := MeshInstance3D.new(); pod.mesh = led_pod
			pod.position = Vector3(lx, roof_y - 0.32, -1.6); pod.material_override = warm_glow; g.add_child(pod)

		# === 7. Slender Motorsport Roofline Flags (single vertex-colored MeshInstance3D = 1 draw call!) ===
		var mast_m := CylinderMesh.new(); mast_m.top_radius = 0.04; mast_m.bottom_radius = 0.06; mast_m.height = 3.8
		var flag_m := BoxMesh.new(); flag_m.size = Vector3(1.5, 0.92, 0.04)
		var flag_cols := [Color(0.86, 0.12, 0.12), Color(0.95, 0.95, 0.94), Color(0.08, 0.48, 0.72), Color(0.95, 0.72, 0.14), Color(0.86, 0.12, 0.12)]
		var flag_st := SurfaceTool.new(); flag_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for fi in range(5):
			var fx := lerpf(-length_m * 0.40, length_m * 0.40, float(fi) / 4.0)
			var mast := MeshInstance3D.new(); mast.mesh = mast_m
			mast.position = Vector3(fx, roof_y + 1.85, back_z - 1.2); mast.material_override = steel; g.add_child(mast)
			var f_arr := flag_m.surface_get_arrays(0)
			var fv: PackedVector3Array = f_arr[Mesh.ARRAY_VERTEX]
			var fn: PackedVector3Array = f_arr[Mesh.ARRAY_NORMAL]
			var fidx: PackedInt32Array = f_arr[Mesh.ARRAY_INDEX]
			var fxf := Transform3D(Basis(Vector3.UP, deg_to_rad(12.0)), Vector3(fx + 0.78, roof_y + 3.15, back_z - 1.2))
			var fc: Color = flag_cols[fi]
			for ii in range(fidx.size()):
				var vi := fidx[ii]
				flag_st.set_color(fc)
				flag_st.set_normal((fxf.basis * fn[vi]).normalized())
				flag_st.add_vertex(fxf * fv[vi])
		var fl_mat := StandardMaterial3D.new(); fl_mat.vertex_color_use_as_albedo = true; fl_mat.roughness = 0.80
		var fl_all := MeshInstance3D.new(); fl_all.mesh = flag_st.commit(); fl_all.material_override = fl_mat; g.add_child(fl_all)
	else:
		# === MODERN ALPINE GLASS RACE-CONTROL LODGE & TIMING TOWER (Replaces ugly dark wedge!) ===
		var bw := minf(length_m * 0.62, 20.0)
		var bd := 8.8
		# Grounded stone-concrete podium base
		var pod := MeshInstance3D.new(); var pdm := BoxMesh.new(); pdm.size = Vector3(bw, 5.2, bd)
		pod.mesh = pdm; pod.position = Vector3(0.0, -0.4, -bd * 0.5 + 0.6); pod.material_override = concrete; g.add_child(pod)
		# Lower floor timber slats & recessed dark doorway bay
		var l_tim := MeshInstance3D.new(); var ltm := BoxMesh.new(); ltm.size = Vector3(bw + 0.3, 1.4, bd + 0.3)
		l_tim.mesh = ltm; l_tim.position = Vector3(0.0, 2.35, -bd * 0.5 + 0.6); l_tim.material_override = timber; g.add_child(l_tim)
		# Cantilevered upper glass VIP Race Control box overlooking Turn 1!
		var up_glow := MeshInstance3D.new(); var ugm := BoxMesh.new(); ugm.size = Vector3(bw + 0.8, 2.8, bd - 0.8)
		up_glow.mesh = ugm; up_glow.position = Vector3(0.0, 4.45, -bd * 0.5 + 1.15); up_glow.material_override = warm_glow; g.add_child(up_glow)
		var up_glass := MeshInstance3D.new(); var ugl := BoxMesh.new(); ugl.size = Vector3(bw + 1.4, 3.0, bd)
		up_glass.mesh = ugl; up_glass.position = Vector3(0.0, 4.45, -bd * 0.5 + 1.2); up_glass.material_override = glass_lounge; g.add_child(up_glass)
		# Crisp dark-steel vertical mullions & horizontal transom wrapping ALL FOUR sides (batched into 1 MultiMesh!)
		for mi in range(7):
			var mx := lerpf(-(bw + 1.2) * 0.48, (bw + 1.2) * 0.48, float(mi) / 6.0)
			for mz in [1.22, -bd + 1.18]:
				_push_box.call(steel_xfs, Vector3(mx, 4.45, mz), Vector3(0.20, 3.15, 0.24))
		for smi in range(4):
			var mz_s := lerpf(-bd + 1.25, 1.15, float(smi) / 3.0)
			for sx_m in [-(bw + 1.42) * 0.5, (bw + 1.42) * 0.5]:
				_push_box.call(steel_xfs, Vector3(sx_m, 4.45, mz_s), Vector3(0.24, 3.15, 0.20))
		# Dark recessed concrete podium pilasters + vertical timber louvers on lower floor (batched!)
		for pi in range(5):
			var px_p := lerpf(-bw * 0.44, bw * 0.44, float(pi) / 4.0)
			_push_box.call(steel_xfs, Vector3(px_p, 0.65, -bd * 0.5 + 0.6), Vector3(0.32, 3.0, bd + 0.46))
		# Crisp mid-band cornice dividing podium & glass VIP deck
		_push_box.call(steel_xfs, Vector3(0.0, 2.98, -bd * 0.5 + 1.18), Vector3(bw + 1.75, 0.26, bd + 0.52))
		_push_box.call(steel_xfs, Vector3(0.0, 4.95, -bd * 0.5 + 1.2), Vector3(bw + 1.68, 0.16, bd + 0.30))
		_push_box.call(steel_xfs, Vector3(0.0, 3.85, -bd * 0.5 + 1.2), Vector3(bw + 1.68, 0.12, bd + 0.28))
		# Flat cantilevered Alpine slate roof + warm wood soffit
		var r_top := MeshInstance3D.new(); var rtm := BoxMesh.new(); rtm.size = Vector3(bw + 3.2, 0.42, bd + 2.4)
		r_top.mesh = rtm; r_top.position = Vector3(0.0, 6.20, -bd * 0.5 + 1.25); r_top.material_override = steel; g.add_child(r_top)
		var r_sof := MeshInstance3D.new(); var rsm := BoxMesh.new(); rsm.size = Vector3(bw + 2.8, 0.14, bd + 2.0)
		r_sof.mesh = rsm; r_sof.position = Vector3(0.0, 5.95, -bd * 0.5 + 1.25); r_sof.material_override = timber_warm; g.add_child(r_sof)
		# Sleek FIA-style Vertical Timing Tower Pylon anchored cleanly on near corner!
		var tx := -bw * 0.5 - 1.5
		var twr := MeshInstance3D.new(); var twm := BoxMesh.new(); twm.size = Vector3(2.2, 13.8, 2.2)
		twr.mesh = twm; twr.position = Vector3(tx, 5.4, 0.0); twr.material_override = steel; g.add_child(twr)
		var tw_wood := MeshInstance3D.new(); var twwm := BoxMesh.new(); twwm.size = Vector3(2.32, 12.2, 0.65)
		tw_wood.mesh = twwm; tw_wood.position = Vector3(tx, 5.9, -0.5); tw_wood.material_override = timber; g.add_child(tw_wood)
		# Subtle vertical warm amber/white position indicator LED bands on Timing Tower front
		var led_band := MeshInstance3D.new(); var lbm := BoxMesh.new(); lbm.size = Vector3(0.28, 8.6, 0.12)
		led_band.mesh = lbm; led_band.position = Vector3(tx - 0.55, 7.2, 1.12); led_band.material_override = warm_glow; g.add_child(led_band)
		var pos_colors := [Color(1.0, 0.84, 0.22), Color(0.92, 0.94, 0.96), Color(0.22, 0.86, 1.0), Color(0.95, 0.24, 0.20)]
		var tick_m := BoxMesh.new(); tick_m.size = Vector3(0.95, 0.34, 0.12)
		var tick_st := SurfaceTool.new(); tick_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for pi in range(4):
			var t_arr := tick_m.surface_get_arrays(0)
			var tv: PackedVector3Array = t_arr[Mesh.ARRAY_VERTEX]
			var tn: PackedVector3Array = t_arr[Mesh.ARRAY_NORMAL]
			var tidx: PackedInt32Array = t_arr[Mesh.ARRAY_INDEX]
			var tpos := Vector3(tx + 0.32, 10.6 - float(pi) * 1.45, 1.12)
			var tc: Color = pos_colors[pi] * 1.55
			for ii in range(tidx.size()):
				var vi := tidx[ii]
				tick_st.set_color(tc)
				tick_st.set_normal(tn[vi])
				tick_st.add_vertex(tpos + tv[vi])
		var tm_all := StandardMaterial3D.new(); tm_all.vertex_color_use_as_albedo = true; tm_all.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var tick_all := MeshInstance3D.new(); tick_all.mesh = tick_st.commit(); tick_all.material_override = tm_all; g.add_child(tick_all)

	# Flush batched architectural detail MultiMeshes (saves ~140 draw calls for mobile!)
	# Disable shadow casting on minor grandstand trim/glass/lights so only the hero roof/deck casts shadows!
	for gc in g.get_children():
		if gc is MeshInstance3D:
			var gmi := gc as MeshInstance3D
			var gsz := gmi.mesh.get_aabb().size if gmi.mesh != null else Vector3.ZERO
			var is_hero_slab := maxf(gsz.x, gsz.z) > 10.0 and gsz.y < 1.5 and (gmi.material_override == steel)
			gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if is_hero_slab else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var unit_box := BoxMesh.new(); unit_box.size = Vector3.ONE
	if not steel_xfs.is_empty():
		var mm_st := MultiMesh.new(); mm_st.transform_format = MultiMesh.TRANSFORM_3D; mm_st.mesh = unit_box; mm_st.instance_count = steel_xfs.size()
		for i in range(steel_xfs.size()): mm_st.set_instance_transform(i, steel_xfs[i])
		var mmi_st := MultiMeshInstance3D.new(); mmi_st.name = label + "_SteelDetails"; mmi_st.multimesh = mm_st; mmi_st.material_override = steel; mmi_st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(mmi_st)
	if not tread_xfs.is_empty():
		var mm_tr := MultiMesh.new(); mm_tr.transform_format = MultiMesh.TRANSFORM_3D; mm_tr.mesh = unit_box; mm_tr.instance_count = tread_xfs.size()
		for i in range(tread_xfs.size()): mm_tr.set_instance_transform(i, tread_xfs[i])
		var mmi_tr := MultiMeshInstance3D.new(); mmi_tr.name = label + "_StairTreads"; mmi_tr.multimesh = mm_tr; mmi_tr.material_override = concrete; mmi_tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(mmi_tr)
	# Merge static grandstand parts by (material, cast_shadow) -> 83 draws down to ~10!
	_merge_static_children_by_material(g)


func _build_asphalt8_trackside() -> void:
	# 1. Iconic Start/Finish Grandstand right behind the Home Screen & race start straight!
	_build_grandstand_at(24.0, -1.0, 44.0, "MainGrandstand")
	_build_grandstand_at(92.0, -1.0, 32.0, "Turn1Grandstand")

	var hw := ROAD_WIDTH * 0.5
	# 2. Solid 3D Red/White FIA TecPro Safety Barrier Walls (realistic 1.12m height + weathered tone!)
	var tp_mat := StandardMaterial3D.new()
	tp_mat.albedo_texture = load("res://assets/textures_a8/tecpro_barrier_a8.jpg")
	tp_mat.albedo_color = Color(0.82, 0.82, 0.84)
	tp_mat.normal_enabled = true
	tp_mat.normal_texture = load("res://assets/textures_a8/tecpro_barrier_normal.jpg")
	tp_mat.normal_scale = 1.35; tp_mat.roughness = 0.72; tp_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var st_tp := SurfaceTool.new(); st_tp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 2
	var thick := 0.56
	var cf_posts: Array[Transform3D] = []
	var cf_rails: Array[Transform3D] = []
	var last_i := (((SAMPLE_N / step) - 1) * step) % SAMPLE_N
	var prev_put_left := (loop_s[last_i] < 120.0 or loop_s[last_i] > total_len - 46.0 or loop_curv[last_i] < -0.0085)
	var prev_cap := {}
	var _add_tp_cap := func(p_b: Vector3, p_t: Vector3, b_t: Vector3, b_b: Vector3, flip: bool):
		if flip:
			st_tp.set_uv(Vector2(0.0, 1.0)); st_tp.add_vertex(p_b)
			st_tp.set_uv(Vector2(0.2, 1.0)); st_tp.add_vertex(b_b)
			st_tp.set_uv(Vector2(0.2, 0.0)); st_tp.add_vertex(b_t)
			st_tp.set_uv(Vector2(0.0, 1.0)); st_tp.add_vertex(p_b)
			st_tp.set_uv(Vector2(0.2, 0.0)); st_tp.add_vertex(b_t)
			st_tp.set_uv(Vector2(0.0, 0.0)); st_tp.add_vertex(p_t)
		else:
			st_tp.set_uv(Vector2(0.0, 1.0)); st_tp.add_vertex(b_b)
			st_tp.set_uv(Vector2(0.2, 1.0)); st_tp.add_vertex(p_b)
			st_tp.set_uv(Vector2(0.2, 0.0)); st_tp.add_vertex(p_t)
			st_tp.set_uv(Vector2(0.0, 1.0)); st_tp.add_vertex(b_b)
			st_tp.set_uv(Vector2(0.2, 0.0)); st_tp.add_vertex(p_t)
			st_tp.set_uv(Vector2(0.0, 0.0)); st_tp.add_vertex(b_t)

	for ri in range(SAMPLE_N / step):
		var i0 := (ri * step) % SAMPLE_N; var i1 := (((ri + 1) % (SAMPLE_N / step)) * step) % SAMPLE_N
		var s0 := loop_s[i0]; var s1 := (total_len if i1 == 0 else loop_s[i1])
		var on_paddock := (s0 < 120.0 or s0 > total_len - 46.0)
		var c_val := loop_curv[i0]
		var put_left := on_paddock or c_val < -0.0085
		if not put_left:
			if prev_put_left and not prev_cap.is_empty():
				_add_tp_cap.call(prev_cap["pb"], prev_cap["pt"], prev_cap["bt"], prev_cap["bb"], false)
			prev_put_left = false
			continue
		var lat := -(hw + 1.65)
		var g0 := _terrain_height_offset(s0, lat)
		var g1 := _terrain_height_offset(s1, lat)
		var p0b := loop_pts[i0] + loop_right[i0] * lat + Vector3.UP * (g0 - 0.14)
		var p0t := p0b + Vector3.UP * 1.12
		var p1b := loop_pts[i1] + loop_right[i1] * lat + Vector3.UP * (g1 - 0.14)
		var p1t := p1b + Vector3.UP * 1.12
		var b0t := p0t - loop_right[i0] * thick
		var b1t := p1t - loop_right[i1] * thick
		var b0b := p0b - loop_right[i0] * thick
		var b1b := p1b - loop_right[i1] * thick
		var u0 := s0 * 0.18; var u1 := s1 * 0.18
		# Cap start of each contiguous TecPro barrier wall so NO hollow black end gap shows!
		if not prev_put_left:
			_add_tp_cap.call(p0b, p0t, b0t, b0b, true)
		prev_put_left = true
		prev_cap = {"pb": p1b, "pt": p1t, "bt": b1t, "bb": b1b}
		if on_paddock:
			var b_cf := Basis.looking_at(loop_tan[i0], Vector3.UP)
			cf_posts.append(Transform3D(b_cf, p0t + Vector3.UP * 0.36 - loop_right[i0] * 0.16))
			var seg_len := p0t.distance_to(p1t)
			var mid_r := (p0t + p1t) * 0.5 + Vector3.UP * 0.68 - loop_right[i0] * 0.16
			cf_rails.append(Transform3D(Basis.looking_at((p1t - p0t).normalized(), Vector3.UP).scaled(Vector3(1.0, 1.0, seg_len + 0.05)), mid_r))
		# Front face (concrete plinth bottom + red/white molded blocks)
		st_tp.set_uv(Vector2(u0, 1.0)); st_tp.add_vertex(p0b)
		st_tp.set_uv(Vector2(u0, 0.0)); st_tp.add_vertex(p0t)
		st_tp.set_uv(Vector2(u1, 0.0)); st_tp.add_vertex(p1t)
		st_tp.set_uv(Vector2(u0, 1.0)); st_tp.add_vertex(p0b)
		st_tp.set_uv(Vector2(u1, 0.0)); st_tp.add_vertex(p1t)
		st_tp.set_uv(Vector2(u1, 1.0)); st_tp.add_vertex(p1b)
		# Top cap
		st_tp.set_uv(Vector2(u0, 0.04)); st_tp.add_vertex(p0t)
		st_tp.set_uv(Vector2(u0, 0.22)); st_tp.add_vertex(b0t)
		st_tp.set_uv(Vector2(u1, 0.22)); st_tp.add_vertex(b1t)
		st_tp.set_uv(Vector2(u0, 0.04)); st_tp.add_vertex(p0t)
		st_tp.set_uv(Vector2(u1, 0.22)); st_tp.add_vertex(b1t)
		st_tp.set_uv(Vector2(u1, 0.04)); st_tp.add_vertex(p1t)
		# Back face
		st_tp.set_uv(Vector2(u0, 0.0)); st_tp.add_vertex(b0t)
		st_tp.set_uv(Vector2(u0, 1.0)); st_tp.add_vertex(b0b)
		st_tp.set_uv(Vector2(u1, 1.0)); st_tp.add_vertex(b1b)
		st_tp.set_uv(Vector2(u0, 0.0)); st_tp.add_vertex(b0t)
		st_tp.set_uv(Vector2(u1, 1.0)); st_tp.add_vertex(b1b)
		st_tp.set_uv(Vector2(u1, 0.0)); st_tp.add_vertex(b1t)
	st_tp.generate_normals()
	var tp_mi := MeshInstance3D.new(); tp_mi.name = "TecProBarriers"; tp_mi.mesh = st_tp.commit(); tp_mi.material_override = tp_mat
	tp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tp_mi)

	var cf_mat := StandardMaterial3D.new(); cf_mat.albedo_color = Color(0.14, 0.16, 0.19); cf_mat.metallic = 0.85; cf_mat.roughness = 0.34
	if not cf_posts.is_empty():
		var cpm := BoxMesh.new(); cpm.size = Vector3(0.06, 0.72, 0.06)
		var mm_p := MultiMesh.new(); mm_p.transform_format = MultiMesh.TRANSFORM_3D; mm_p.mesh = cpm; mm_p.instance_count = cf_posts.size()
		for i in range(cf_posts.size()): mm_p.set_instance_transform(i, cf_posts[i])
		var mmi_p := MultiMeshInstance3D.new(); mmi_p.name = "CatchFencePosts"; mmi_p.multimesh = mm_p; mmi_p.material_override = cf_mat; mmi_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mmi_p)
	if not cf_rails.is_empty():
		var crm := BoxMesh.new(); crm.size = Vector3(0.06, 0.06, 1.0)
		var mm_r := MultiMesh.new(); mm_r.transform_format = MultiMesh.TRANSFORM_3D; mm_r.mesh = crm; mm_r.instance_count = cf_rails.size()
		for i in range(cf_rails.size()): mm_r.set_instance_transform(i, cf_rails[i])
		var mmi_r := MultiMeshInstance3D.new(); mmi_r.name = "CatchFenceRails"; mmi_r.multimesh = mm_r; mmi_r.material_override = cf_mat; mmi_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mmi_r)

	# 3. Sleek Asphalt 8 Motorsport Sponsor Billboards (never block MainGrandstand / Turn1Grandstand!)
	var sp_q := QuadMesh.new(); sp_q.size = Vector2(7.6, 1.92)
	var sp_post := BoxMesh.new(); sp_post.size = Vector3(0.14, 1.9, 0.14)
	var sp_mat_a := StandardMaterial3D.new()
	sp_mat_a.albedo_texture = load("res://assets/textures_a8/sponsor_apex_alps.jpg")
	sp_mat_a.albedo_color = Color(0.84, 0.84, 0.84)
	sp_mat_a.emission_enabled = true; sp_mat_a.emission_texture = sp_mat_a.albedo_texture; sp_mat_a.emission_energy_multiplier = 0.26
	sp_mat_a.roughness = 0.42; sp_mat_a.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sp_mat_b := StandardMaterial3D.new()
	sp_mat_b.albedo_texture = load("res://assets/textures_a8/sponsor_turbo_gp.jpg")
	sp_mat_b.albedo_color = Color(0.84, 0.84, 0.84)
	sp_mat_b.emission_enabled = true; sp_mat_b.emission_texture = sp_mat_b.albedo_texture; sp_mat_b.emission_energy_multiplier = 0.26
	sp_mat_b.roughness = 0.42; sp_mat_b.cull_mode = BaseMaterial3D.CULL_DISABLED
	var steel_mat := StandardMaterial3D.new(); steel_mat.albedo_color = Color(0.16, 0.18, 0.21); steel_mat.metallic = 0.78; steel_mat.roughness = 0.36

	var sp_a_xfs: Array[Transform3D] = []; var sp_b_xfs: Array[Transform3D] = []; var sp_p_xfs: Array[Transform3D] = []
	var sp_s := 52.0
	var sp_idx := 0
	while sp_s < total_len - 20.0:
		var side := -1.0 if (sp_idx % 2 == 0) else 1.0
		# Never place a floating billboard directly in front of MainGrandstand / Turn1Grandstand crowd!
		if sp_s < 118.0:
			side = 1.0
		var lat := side * (hw + 2.65)
		var g_y := _terrain_height_offset(sp_s, lat)
		var pos := track_center(sp_s) + track_right(sp_s) * lat + Vector3.UP * g_y
		var face_n := -track_right(sp_s) * side
		face_n.y = 0.0; face_n = face_n.normalized()
		var xr := Vector3.UP.cross(face_n).normalized()
		var basis := Basis(xr, Vector3.UP, face_n)
		var xf := Transform3D(basis, pos + Vector3.UP * 2.35)
		if sp_idx % 2 == 0: sp_a_xfs.append(xf)
		else: sp_b_xfs.append(xf)
		sp_p_xfs.append(Transform3D(basis, pos + xr * -2.9 + Vector3.UP * 0.95 - face_n * 0.14))
		sp_p_xfs.append(Transform3D(basis, pos + xr * 2.9 + Vector3.UP * 0.95 - face_n * 0.14))
		sp_s += 50.0
		sp_idx += 1

	var _spawn_simple_mm := func(mesh_r: Mesh, xfs: Array[Transform3D], m: Material, nm: String, vis_d: float = 360.0):
		if xfs.is_empty(): return
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh_r; mm.instance_count = xfs.size()
		for i in range(xfs.size()): mm.set_instance_transform(i, xfs[i])
		var mmi := MultiMeshInstance3D.new(); mmi.name = nm; mmi.multimesh = mm; mmi.material_override = m
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = vis_d
		add_child(mmi)
	_spawn_simple_mm.call(sp_q, sp_a_xfs, sp_mat_a, "SponsorBoardsApex", 380.0)
	_spawn_simple_mm.call(sp_q, sp_b_xfs, sp_mat_b, "SponsorBoardsTurbo", 380.0)
	_spawn_simple_mm.call(sp_post, sp_p_xfs, steel_mat, "SponsorBoardPosts", 240.0)

	# 4. Sleek Trackside Stadium Floodlight Masts (tapered pole + dark metal luminaire hood + aimed LED lens!)
	var base_m := BoxMesh.new(); base_m.size = Vector3(0.48, 0.85, 0.48)
	var pole_m := CylinderMesh.new(); pole_m.top_radius = 0.065; pole_m.bottom_radius = 0.12; pole_m.height = 9.8; pole_m.radial_segments = 8
	var arm_m := BoxMesh.new(); arm_m.size = Vector3(0.10, 0.10, 1.55)
	var hood_m := BoxMesh.new(); hood_m.size = Vector3(1.24, 0.14, 0.46)
	var lamp_m := BoxMesh.new(); lamp_m.size = Vector3(1.08, 0.06, 0.28)
	var conc_mat := StandardMaterial3D.new()
	conc_mat.albedo_texture = load("res://assets/textures_a8/concrete_arch_a8.jpg"); conc_mat.roughness = 0.88
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.92, 0.78)
	lamp_mat.emission_enabled = true; lamp_mat.emission = Color(1.0, 0.86, 0.62); lamp_mat.emission_energy_multiplier = 1.45
	var base_xfs: Array[Transform3D] = []; var pole_xfs: Array[Transform3D] = []
	var arm_xfs: Array[Transform3D] = []; var hood_xfs: Array[Transform3D] = []; var lamp_xfs: Array[Transform3D] = []
	var ls := 38.0
	var li := 0
	while ls < total_len - 18.0:
		var side := -1.0 if (li % 2 == 0) else 1.0
		if ls < 120.0:
			side = 1.0
		var lat := side * (hw + 2.95)
		var g_y := _terrain_height_offset(ls, lat)
		var pos := track_center(ls) + track_right(ls) * lat + Vector3.UP * g_y
		var face_n := -track_right(ls) * side; face_n.y = 0.0; face_n = face_n.normalized()
		var xr_l := Vector3.UP.cross(face_n).normalized()
		var basis := Basis(xr_l, Vector3.UP, face_n)
		var head_b := basis.rotated(xr_l, deg_to_rad(14.0))
		base_xfs.append(Transform3D(basis, pos + Vector3.UP * 0.18))
		pole_xfs.append(Transform3D(basis, pos + Vector3.UP * 4.85))
		arm_xfs.append(Transform3D(basis.rotated(xr_l, deg_to_rad(-12.0)), pos + Vector3.UP * 9.75 + face_n * 0.72))
		hood_xfs.append(Transform3D(head_b, pos + Vector3.UP * 9.95 + face_n * 1.40))
		lamp_xfs.append(Transform3D(head_b, pos + Vector3.UP * 9.86 + face_n * 1.40))
		ls += 72.0
		li += 1
	_spawn_simple_mm.call(base_m, base_xfs, conc_mat, "FloodlightBases", 260.0)
	_spawn_simple_mm.call(pole_m, pole_xfs, steel_mat, "FloodlightPoles", 400.0)
	_spawn_simple_mm.call(arm_m, arm_xfs, steel_mat, "FloodlightArms", 340.0)
	_spawn_simple_mm.call(hood_m, hood_xfs, steel_mat, "FloodlightHoods", 420.0)
	_spawn_simple_mm.call(lamp_m, lamp_xfs, lamp_mat, "FloodlightLamps", 420.0)

	# 5. Authentic Multi-Part Swiss/Austrian Alpine Chalets (stucco + timber + pitched A-frame gable roof + warm glowing windows!)
	var ch_base_m := BoxMesh.new(); ch_base_m.size = Vector3(11.6, 2.2, 8.6)
	var ch_timber_m := BoxMesh.new(); ch_timber_m.size = Vector3(12.2, 3.2, 9.2)
	var roof_st := SurfaceTool.new(); roof_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rx := 7.0; var rz := 5.6; var ry_eave := 0.0; var ry_peak := 3.4
	for tri in [
		[Vector3(-rx, ry_eave, rz), Vector3(rx, ry_eave, rz), Vector3(rx, ry_peak, 0.0)],
		[Vector3(-rx, ry_eave, rz), Vector3(rx, ry_peak, 0.0), Vector3(-rx, ry_peak, 0.0)],
		[Vector3(rx, ry_eave, -rz), Vector3(-rx, ry_eave, -rz), Vector3(-rx, ry_peak, 0.0)],
		[Vector3(rx, ry_eave, -rz), Vector3(-rx, ry_peak, 0.0), Vector3(rx, ry_peak, 0.0)],
		[Vector3(-rx, ry_eave, -rz), Vector3(-rx, ry_eave, rz), Vector3(-rx, ry_peak, 0.0)],
		[Vector3(rx, ry_eave, rz), Vector3(rx, ry_eave, -rz), Vector3(rx, ry_peak, 0.0)],
	]:
		roof_st.add_vertex(tri[0]); roof_st.add_vertex(tri[1]); roof_st.add_vertex(tri[2])
	roof_st.generate_normals()
	var chalet_roof := roof_st.commit()
	var win_m := BoxMesh.new(); win_m.size = Vector3(12.35, 0.72, 1.55)
	var body_mat := StandardMaterial3D.new(); body_mat.albedo_color = Color(0.88, 0.84, 0.76); body_mat.roughness = 0.88
	var timber_mat := StandardMaterial3D.new()
	timber_mat.albedo_texture = load("res://assets/textures_v18/pine_bark/pine_bark_diffuse.jpg")
	timber_mat.albedo_color = Color(0.68, 0.50, 0.36); timber_mat.roughness = 0.86
	var roof_mat := StandardMaterial3D.new(); roof_mat.albedo_color = Color(0.24, 0.16, 0.12); roof_mat.roughness = 0.84; roof_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.80, 0.44); win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.74, 0.34); win_mat.emission_energy_multiplier = 1.6

	var cb_xfs: Array[Transform3D] = []; var ct_xfs: Array[Transform3D] = []
	var cr_xfs: Array[Transform3D] = []; var cw_xfs: Array[Transform3D] = []
	for ch_s in [155.0, 290.0, 470.0, 660.0, 890.0, 1140.0, 1410.0, 1680.0, 1875.0]:
		var cs := _wrap_s(ch_s)
		var side_c := -1.0 if (int(ch_s) % 3 == 0) else 1.0
		var clat := side_c * (hw + 19.5)
		var cp := track_center(cs) + track_right(cs) * clat
		if _is_near_any_road(cp, hw + 13.0): continue
		cp.y += _terrain_height_offset(cs, clat) - 1.5
		var b := Basis.looking_at(track_tangent(cs), Vector3.UP)
		cb_xfs.append(Transform3D(b, cp + Vector3.UP * 1.1))
		ct_xfs.append(Transform3D(b, cp + Vector3.UP * 3.8))
		cr_xfs.append(Transform3D(b, cp + Vector3.UP * 5.25))
		cw_xfs.append(Transform3D(b, cp + Vector3.UP * 3.95 + b.z * 1.8))
		cw_xfs.append(Transform3D(b, cp + Vector3.UP * 3.95 - b.z * 1.8))
	_spawn_simple_mm.call(ch_base_m, cb_xfs, body_mat, "AlpineChalets", 680.0)
	_spawn_simple_mm.call(ch_timber_m, ct_xfs, timber_mat, "AlpineChaletTimbers", 680.0)
	_spawn_simple_mm.call(chalet_roof, cr_xfs, roof_mat, "AlpineChaletRoofs", 680.0)
	_spawn_simple_mm.call(win_m, cw_xfs, win_mat, "AlpineChaletWindows", 520.0)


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
		mat_override: Material, cast_sh: bool, label: String, per_name_mats: Dictionary = {}, vis_end: float = 0.0, layer_bits: int = 1,
		cell_sz: float = 190.0, aabb_pad: float = 6.0, low_vis_end: float = -1.0) -> void:
	if transforms.is_empty(): return
	if vis_end <= 0.0:
		for p in parts:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = p["mesh"]; mm.instance_count = transforms.size()
			var mn := Vector3(1e9, 1e9, 1e9); var mx := Vector3(-1e9, -1e9, -1e9)
			for i in range(transforms.size()):
				var xf := transforms[i] * (p["transform"] as Transform3D)
				mm.set_instance_transform(i, xf)
				mn = mn.min(xf.origin); mx = mx.max(xf.origin)
			var mmi := MultiMeshInstance3D.new(); mmi.name = "%s_%s" % [label, p["name"]]
			mmi.multimesh = mm
			mmi.layers = layer_bits
			mmi.custom_aabb = AABB(mn - Vector3.ONE * aabb_pad, (mx - mn) + Vector3.ONE * (aabb_pad * 2.0))
			if per_name_mats.has(p["name"]): mmi.material_override = per_name_mats[p["name"]]
			elif mat_override != null: mmi.material_override = mat_override
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
		return
	# Spatial sector chunking (~190m cells -> ~11 sectors around 2.0km loop) with tight custom_aabb for crisp frustum culling!
	var cells: Dictionary = {}
	for xf in transforms:
		var key := Vector2i(int(floorf(xf.origin.x / cell_sz)), int(floorf(xf.origin.z / cell_sz)))
		if not cells.has(key): cells[key] = []
		cells[key].append(xf)
	var eff_low := low_vis_end if low_vis_end > 0.0 else vis_end * 0.72
	for key in cells.keys():
		var bucket: Array = cells[key]
		for p in parts:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = p["mesh"]; mm.instance_count = bucket.size()
			var mn := Vector3(1e9, 1e9, 1e9); var mx := Vector3(-1e9, -1e9, -1e9)
			for i in range(bucket.size()):
				var xf := (bucket[i] as Transform3D) * (p["transform"] as Transform3D)
				mm.set_instance_transform(i, xf)
				mn = mn.min(xf.origin); mx = mx.max(xf.origin)
			var mmi := MultiMeshInstance3D.new(); mmi.name = "%s_%d_%d_%s" % [label, key.x, key.y, p["name"]]
			mmi.multimesh = mm
			mmi.layers = layer_bits
			mmi.custom_aabb = AABB(mn - Vector3.ONE * aabb_pad, (mx - mn) + Vector3.ONE * (aabb_pad * 2.0))
			if per_name_mats.has(p["name"]): mmi.material_override = per_name_mats[p["name"]]
			elif mat_override != null: mmi.material_override = mat_override
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = vis_end
			mmi.visibility_range_end_margin = minf(24.0, vis_end * 0.14)
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(mmi)
			_vis_chunks.append({"mmi": mmi, "med_end": vis_end, "low_end": eff_low})


func _spawn_variant_mm(variants: Array[Dictionary], transforms: Array[Transform3D],
		mat_override: Material, cast_sh: bool, label: String, vis_end: float = 0.0, layer_bits: int = 1,
		cell_sz: float = 190.0, aabb_pad: float = 3.5, low_vis_end: float = -1.0) -> void:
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
		_spawn_mm(single, buckets[vi], mat_override, cast_sh, "%s_V%d" % [label, vi], {}, vis_end, layer_bits, cell_sz, aabb_pad, low_vis_end)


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
	if not mirror_enabled:
		road_mat.set_shader_parameter("has_mirror", 0.0)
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


func _make_low_fir_card_mesh(height_m: float, width_m: float) -> Mesh:
	# Lean volumetric 3-plane crossed tree card (0°, 60°, 120° = ONLY 6 tris/tree, 25% faster & zero black sides!)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width_m * 0.5
	for pi in range(3):
		var ang := float(pi) * (PI / 3.0)
		var right := Vector3(cos(ang), 0.0, sin(ang)) * hw
		var n_up := Vector3(0.0, 1.0, 0.0)
		var p_bl := -right + Vector3(0.0, -0.35, 0.0)
		var p_br := right + Vector3(0.0, -0.35, 0.0)
		var p_tl := -right + Vector3(0.0, height_m, 0.0)
		var p_tr := right + Vector3(0.0, height_m, 0.0)
		st.set_normal(n_up); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p_bl)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p_br)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p_tr)
		st.set_normal(n_up); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p_bl)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p_tr)
		st.set_normal(n_up); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p_tl)
	return st.commit()


func _make_faceted_boulder_mesh(seed_val: int) -> Mesh:
	var r := RandomNumberGenerator.new(); r.seed = seed_val
	var sm := SphereMesh.new(); sm.radial_segments = 8; sm.rings = 5; sm.radius = 0.92; sm.height = 1.25
	var arr := sm.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	# Generate 5 random cleavage planes so each rock looks like chipped fractured granite!
	var planes: Array[Vector4] = []
	for _p in range(5):
		var pn := Vector3(r.randf_range(-1, 1), r.randf_range(-0.6, 1.0), r.randf_range(-1, 1)).normalized()
		planes.append(Vector4(pn.x, pn.y, pn.z, r.randf_range(0.46, 0.78)))
	var disp_v := PackedVector3Array(); disp_v.resize(verts.size())
	var f_key: Dictionary = {}
	for vi in range(verts.size()):
		var v := verts[vi]
		# Weld vertices sharing identical position so seams never split open!
		var key := Vector3i(roundi(v.x * 500.0), roundi(v.y * 500.0), roundi(v.z * 500.0))
		if not f_key.has(key):
			var p := v * Vector3(r.randf_range(0.84, 1.18), r.randf_range(0.76, 1.12), r.randf_range(0.84, 1.18))
			for pl in planes:
				var pn := Vector3(pl.x, pl.y, pl.z)
				var d := p.dot(pn)
				if d > pl.w:
					p -= pn * ((d - pl.w) * 0.78)
			f_key[key] = p
		disp_v[vi] = f_key[key]
	# Flat-faceted per-triangle normals + mossy top vertex color!
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ii in range(0, idxs.size(), 3):
		var v0 := disp_v[idxs[ii]]
		var v1 := disp_v[idxs[ii + 1]]
		var v2 := disp_v[idxs[ii + 2]]
		var fn := (v1 - v0).cross(v2 - v0).normalized()
		if fn.dot((v0 + v1 + v2) / 3.0) < 0.0:
			fn = -fn
		var moss_amt := clampf((fn.y - 0.35) * 1.45, 0.0, 1.0)
		var vc := Color(lerpf(0.72, 0.48, moss_amt), lerpf(0.74, 0.80, moss_amt), lerpf(0.76, 0.42, moss_amt), 1.0)
		st.set_normal(fn); st.set_color(vc); st.set_uv(Vector2(v0.x, v0.z) * 0.6); st.add_vertex(v0)
		st.set_normal(fn); st.set_color(vc); st.set_uv(Vector2(v1.x, v1.z) * 0.6); st.add_vertex(v1)
		st.set_normal(fn); st.set_color(vc); st.set_uv(Vector2(v2.x, v2.z) * 0.6); st.add_vertex(v2)
	return st.commit()


func _make_low_boulder_variants() -> Array[Dictionary]:
	return [
		{"name": "GraniteA", "mesh": _make_faceted_boulder_mesh(101), "transform": Transform3D.IDENTITY},
		{"name": "GraniteB", "mesh": _make_faceted_boulder_mesh(207), "transform": Transform3D.IDENTITY},
		{"name": "GraniteC", "mesh": _make_faceted_boulder_mesh(313), "transform": Transform3D.IDENTITY},
	]


func _spawn_tree_atlas_mm(mesh_r: Mesh, transforms: Array[Transform3D], custom_data: Array[Color],
		mat_override: Material, label: String, vis_end: float, cell_sz: float, aabb_pad: float, low_vis_end: float,
		vis_begin: float = 0.0, low_vis_begin: float = 0.0) -> void:
	# Batches ALL 4 distinct Alpine tree species into 1 material via INSTANCE_CUSTOM=(col, row, tint_bias, 0)!
	if transforms.is_empty(): return
	var cells: Dictionary = {}
	for i in range(transforms.size()):
		var xf := transforms[i]
		var key := Vector2i(int(floorf(xf.origin.x / cell_sz)), int(floorf(xf.origin.z / cell_sz)))
		if not cells.has(key): cells[key] = []
		cells[key].append(i)
	for key in cells.keys():
		var idxs: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh_r
		mm.instance_count = idxs.size()
		var mn := Vector3(1e9, 1e9, 1e9); var mx := Vector3(-1e9, -1e9, -1e9)
		for k in range(idxs.size()):
			var src_i := int(idxs[k])
			var xf := transforms[src_i]
			mm.set_instance_transform(k, xf)
			mm.set_instance_custom_data(k, custom_data[src_i])
			mn = mn.min(xf.origin); mx = mx.max(xf.origin)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [label, key.x, key.y]
		mmi.multimesh = mm
		mmi.layers = 1
		mmi.custom_aabb = AABB(mn - Vector3.ONE * aabb_pad, (mx - mn) + Vector3.ONE * (aabb_pad * 2.0))
		mmi.material_override = mat_override
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_begin = vis_begin
		mmi.visibility_range_begin_margin = 14.0 if vis_begin > 0.0 else 0.0
		mmi.visibility_range_end = vis_end
		mmi.visibility_range_end_margin = minf(28.0, vis_end * 0.12)
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)
		_vis_chunks.append({"mmi": mmi, "med_begin": vis_begin, "low_begin": low_vis_begin, "med_end": vis_end, "low_end": low_vis_end})


func _spawn_3d_tree_species_mm(glb_path: String, transforms: Array[Transform3D], bark_mat: Material,
		fol_mat: Material, label: String, vis_end: float, low_vis_end: float, cell_sz: float = 140.0) -> void:
	if transforms.is_empty(): return
	var sc := load(glb_path) as PackedScene
	if sc == null: return
	var inst := sc.instantiate()
	var trunk_mesh: Mesh = null; var trunk_xf := Transform3D.IDENTITY
	var fol_mesh: Mesh = null; var fol_xf := Transform3D.IDENTITY
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and cur.mesh != null:
			var cn := String(cur.name).to_lower()
			var rx := Transform3D.IDENTITY
			var w: Node = cur
			while w != null and w != inst:
				if w is Node3D: rx = (w as Node3D).transform * rx
				w = w.get_parent()
			if "trunk" in cn or "bark" in cn:
				trunk_mesh = cur.mesh; trunk_xf = rx
			else:
				fol_mesh = cur.mesh; fol_xf = rx
		for ch in cur.get_children():
			stack.append(ch)
	inst.free()
	var cells: Dictionary = {}
	for xf in transforms:
		var key := Vector2i(int(floorf(xf.origin.x / cell_sz)), int(floorf(xf.origin.z / cell_sz)))
		if not cells.has(key): cells[key] = []
		cells[key].append(xf)
	for key in cells.keys():
		var bucket: Array = cells[key]
		for pair in [[trunk_mesh, trunk_xf, bark_mat, "Trunk"], [fol_mesh, fol_xf, fol_mat, "Canopy"]]:
			var mr: Mesh = pair[0]
			if mr == null: continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mr
			mm.instance_count = bucket.size()
			var mn := Vector3(1e9, 1e9, 1e9); var mx := Vector3(-1e9, -1e9, -1e9)
			for i in range(bucket.size()):
				var xf := (bucket[i] as Transform3D) * (pair[1] as Transform3D)
				mm.set_instance_transform(i, xf)
				mn = mn.min(xf.origin); mx = mx.max(xf.origin)
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "%s_%s_%d_%d" % [label, str(pair[3]), key.x, key.y]
			mmi.multimesh = mm
			mmi.layers = 1
			mmi.custom_aabb = AABB(mn - Vector3(8.0, 2.0, 8.0), (mx - mn) + Vector3(16.0, 22.0, 16.0))
			mmi.material_override = pair[2]
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = vis_end
			mmi.visibility_range_end_margin = 16.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(mmi)
			_vis_chunks.append({"mmi": mmi, "med_begin": 0.0, "low_begin": 0.0, "med_end": vis_end, "low_end": low_vis_end})


func _build_low_forest() -> void:
	# Single 2x2 RGBA botanical atlas: (0,0) Norway Spruce | (1,0) Golden Larch | (0,1) Silver Birch | (1,1) Stone Pine
	var tree_atlas_mat := ShaderMaterial.new()
	tree_atlas_mat.shader = load("res://shaders/tree_card_low.gdshader")
	tree_atlas_mat.set_shader_parameter("albedo_tex", load("res://assets/textures_a8/trees_atlas_4sp.png"))
	tree_atlas_mat.set_shader_parameter("use_atlas_2x2", 1.0)
	tree_atlas_mat.set_shader_parameter("sun_dir", env_sun_dir)
	tree_atlas_mat.set_shader_parameter("tint_mod", Color(0.96, 0.99, 0.94))
	tree_atlas_mat.set_shader_parameter("alpha_cutoff", 0.40)
	tree_atlas_mat.set_shader_parameter("wind_strength", 0.018)
	var tree_card_mesh := _make_low_fir_card_mesh(17.5, 13.0)

	# Real CC0 Polyhaven mossy granite boulders (keeping authentic scanned 1K mossy rock PBR!)
	var ph_b1 := _extract_glb_meshes("res://assets/models_v18_lods/ph_boulder_01_lod.glb")
	var ph_b2 := _extract_glb_meshes("res://assets/models_v18_lods/ph_boulder_02_lod.glb")
	var ph_b3 := _extract_glb_meshes("res://assets/models_v18_lods/ph_boulder_03_lod.glb")
	var ph_scree := _extract_glb_centered("res://assets/models_v18_lods/rock_moss_set_01_lod.glb")
	var ph_ferns := _extract_glb_centered("res://assets/models_v18_lods/ph_fern_lod.glb")
	var ph_shrubs := _extract_glb_centered("res://assets/models_v18_lods/ph_shrub_lod.glb")
	var ph_grass := _extract_glb_centered("res://assets/models_v18_lods/ph_grass_lod.glb")

	# Lift mossy boulder diffuse slightly so scanned granite/moss detail pops vividly beside emerald ferns!
	var rock_mat_1 := StandardMaterial3D.new()
	rock_mat_1.albedo_texture = load("res://assets/models_v18_lods/ph_boulder_01_lod_rock_moss_set_01_diff_1k.jpg")
	rock_mat_1.albedo_color = Color(1.10, 1.09, 1.04)
	rock_mat_1.normal_enabled = true
	rock_mat_1.normal_texture = load("res://assets/models_v18_lods/ph_boulder_01_lod_rock_moss_set_01_nor_gl_1k.jpg")
	rock_mat_1.normal_scale = 1.75
	rock_mat_1.roughness = 0.86
	rock_mat_1.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	var rock_mat_2 := StandardMaterial3D.new()
	rock_mat_2.albedo_texture = load("res://assets/models_v18_lods/ph_boulder_03_lod_rock_moss_set_02_diff_1k.jpg")
	rock_mat_2.albedo_color = Color(1.10, 1.09, 1.04)
	rock_mat_2.normal_enabled = true
	rock_mat_2.normal_texture = load("res://assets/models_v18_lods/ph_boulder_03_lod_rock_moss_set_02_nor_gl_1k.jpg")
	rock_mat_2.normal_scale = 1.75
	rock_mat_2.roughness = 0.86
	rock_mat_2.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	var fast_fol := load("res://shaders/foliage_lod_fast.gdshader")
	var fern_mat := ShaderMaterial.new(); fern_mat.shader = fast_fol
	fern_mat.set_shader_parameter("albedo_tex", load("res://assets/models_v2/ph_fern_fern_02_diff_1k.png"))
	fern_mat.set_shader_parameter("sun_dir", env_sun_dir)
	fern_mat.set_shader_parameter("tint_mod", Color(0.76, 0.90, 0.72))
	fern_mat.set_shader_parameter("alpha_cutoff", 0.30)
	fern_mat.set_shader_parameter("wind_strength", 0.025)
	fern_mat.set_shader_parameter("local_height", 0.36)
	fern_mat.set_shader_parameter("fade_start", 60.0)
	fern_mat.set_shader_parameter("fade_end", 95.0)
	_fern_fast_mat = fern_mat

	var shrub_mat := ShaderMaterial.new(); shrub_mat.shader = fast_fol
	shrub_mat.set_shader_parameter("albedo_tex", load("res://assets/models_v2/ph_shrub_shrub_02_diff_1k.png"))
	shrub_mat.set_shader_parameter("sun_dir", env_sun_dir)
	shrub_mat.set_shader_parameter("tint_mod", Color(0.74, 0.86, 0.68))
	shrub_mat.set_shader_parameter("alpha_cutoff", 0.32)
	shrub_mat.set_shader_parameter("wind_strength", 0.028)
	shrub_mat.set_shader_parameter("local_height", 1.55)
	shrub_mat.set_shader_parameter("fade_start", 125.0)
	shrub_mat.set_shader_parameter("fade_end", 180.0)
	_shrub_fast_mat = shrub_mat

	var grass_mat := ShaderMaterial.new(); grass_mat.shader = fast_fol
	grass_mat.set_shader_parameter("albedo_tex", load("res://assets/models_v2/ph_grass_grass_medium_01_diff_1k.png"))
	grass_mat.set_shader_parameter("sun_dir", env_sun_dir)
	grass_mat.set_shader_parameter("tint_mod", Color(0.80, 0.92, 0.66))
	grass_mat.set_shader_parameter("alpha_cutoff", 0.30)
	grass_mat.set_shader_parameter("wind_strength", 0.020)
	grass_mat.set_shader_parameter("local_height", 0.16)
	grass_mat.set_shader_parameter("fade_start", 58.0)
	grass_mat.set_shader_parameter("fade_end", 95.0)
	_grass_fast_mat = grass_mat

	# Keep the 2 lushest variants per species -> slashes MMI draw calls in half while staying organic!
	var ph_ferns_lean: Array[Dictionary] = []
	for fp_item in ph_ferns:
		if "fern_02_b" in str(fp_item["name"]) or "fern_02_c" in str(fp_item["name"]):
			ph_ferns_lean.append(fp_item)
	if ph_ferns_lean.is_empty(): ph_ferns_lean = ph_ferns
	var ph_grass_lean: Array[Dictionary] = []
	for gp_item in ph_grass:
		if "large_a" in str(gp_item["name"]) or "large_c" in str(gp_item["name"]):
			ph_grass_lean.append(gp_item)
	if ph_grass_lean.is_empty(): ph_grass_lean = ph_grass
	var ph_scree_lean: Array[Dictionary] = []
	for sc_item in ph_scree:
		if "rock04" in str(sc_item["name"]) or "rock03" in str(sc_item["name"]):
			ph_scree_lean.append(sc_item)
	if ph_scree_lean.is_empty(): ph_scree_lean = ph_scree

	var road_tree_xfs: Array[Transform3D] = []; var road_tree_cd: Array[Color] = []
	var road_3d_xfs: Array = [[], [], [], []]  # Per-species transforms for genuine 3D close/mid trees!
	var val_tree_xfs: Array[Transform3D] = []; var val_tree_cd: Array[Color] = []
	var b1_xfs: Array[Transform3D] = []; var b2_xfs: Array[Transform3D] = []; var b3_xfs: Array[Transform3D] = []
	var scree_xfs: Array[Transform3D] = []
	var fern_xfs: Array[Transform3D] = []
	var shrub_xfs: Array[Transform3D] = []
	var grass_xfs: Array[Transform3D] = []

	var hw := ROAD_WIDTH * 0.5
	var _pick_species_cd := func(sp_id: int) -> Color:
		match sp_id:
			1: return Color(1.0, 0.0, 0.88, 0.0) # Golden Alpine Larch (warm golden bias)
			2: return Color(0.0, 1.0, 0.82, 0.0) # Silver Birch / Autumn Beech (warm copper-gold bias)
			3: return Color(1.0, 1.0, 0.25, 0.0) # Swiss Stone Pine (rich dark evergreen bias)
			_: return Color(0.0, 0.0, 0.18, 0.0) # Norway Spruce (cool blue-spruce bias)

	for i in range(1550):
		var s := rng.randf_range(0.0, total_len)
		var it := _sample_idx(s)
		var curv_abs := absf(float(loop_curv[int(it.x) % SAMPLE_N]))
		var is_paddock := (s < 155.0 or s > total_len - 85.0)
		var is_cliff_hairpin := (curv_abs > 0.013)
		var r_sp := rng.randf()
		var sp := 0
		if is_paddock:
			sp = 2 if r_sp < 0.45 else (1 if r_sp < 0.80 else 0)
		elif is_cliff_hairpin:
			sp = 3 if r_sp < 0.45 else (0 if r_sp < 0.85 else 1)
		else:
			sp = 0 if r_sp < 0.52 else (1 if r_sp < 0.82 else (2 if r_sp < 0.94 else 3))

		var min_clear := (hw + 8.0) if (sp == 2 or sp == 3) else (hw + 6.4)
		var is_left := rng.randf() < 0.62
		var lat := rng.randf_range(-(hw + 22.5), -min_clear) if is_left else rng.randf_range(min_clear + 0.8, hw + 22.5)
		if is_left and (s < 122.0 or s > total_len - 40.0) and lat > -(hw + 18.5):
			continue
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - 1.15
		if _is_near_any_road(p, min_clear - 0.6) or _is_near_cam(p, 6.0): continue
		var sc := rng.randf_range(0.84, 1.32)
		var sx := sc * (1.10 if sp == 2 else (1.16 if sp == 3 else 0.90))
		var sy := sc * (0.90 if sp == 2 else (1.02 if sp == 3 else (0.96 if sp == 1 else rng.randf_range(1.02, 1.24))))
		var lean_deg := rng.randf_range(2.2, 4.8) if sp == 3 else rng.randf_range(1.2, 3.4)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		b = b * Basis(Vector3.RIGHT, deg_to_rad(lean_deg * (1.0 if rng.randf() < 0.5 else -1.0)))
		b = b * Basis(Vector3.FORWARD, deg_to_rad(rng.randf_range(-lean_deg, lean_deg) * 0.6))
		var xf_t := Transform3D(b.scaled(Vector3(sx, sy, sx)), p)
		road_tree_xfs.append(xf_t)
		road_tree_cd.append(_pick_species_cd.call(sp))
		(road_3d_xfs[sp] as Array).append(xf_t)

	# Dramatic roadside hero framing right at Turn 1 & Start/Finish straight so Birch + Larch + Stone Pine shine immediately!
	var hero_trees := [
		[48.0,  hw + 8.6, 2, 1.16], # Golden Silver Birch right side past Start
		[62.0,  hw + 9.4, 1, 1.12], # Golden Alpine Larch
		[78.0,  hw + 9.2, 3, 1.18], # Wind-sculpted Swiss Stone Pine
		[112.0, -(hw + 11.2), 2, 1.22], # Silver Birch framing past Turn 1 Grandstand
		[130.0, hw + 9.8, 2, 1.14], # Broadleaf Birch cluster
		[145.0, -(hw + 9.4), 3, 1.24], # Dramatic Stone Pine silhouette
		[162.0, hw + 9.5, 1, 1.15], # Golden Larch
	]
	for ht in hero_trees:
		var hs := float(ht[0]); var hl := float(ht[1]); var hsp := int(ht[2]); var hsc := float(ht[3])
		var hp := track_center(hs) + track_right(hs) * hl
		hp.y += _terrain_height_offset(hs, hl) - 1.10
		if _is_near_any_road(hp, hw + 6.8): continue
		var hsx := hsc * (1.12 if hsp == 2 else (1.18 if hsp == 3 else 0.94))
		var hsy := hsc * (0.94 if hsp == 2 else (1.04 if hsp == 3 else 1.02))
		var hb := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		hb = hb * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-2.5, 2.5)))
		var hxf := Transform3D(hb.scaled(Vector3(hsx, hsy, hsx)), hp)
		road_tree_xfs.append(hxf)
		road_tree_cd.append(_pick_species_cd.call(hsp))
		(road_3d_xfs[hsp] as Array).append(hxf)

	for i in range(1250):
		var ang := rng.randf_range(0.0, TAU)
		var rad := lerpf(40.0, 540.0, pow(rng.randf(), 0.72))
		var vx := 167.0 + cos(ang) * rad
		var vz := -20.0 + sin(ang) * rad
		var vp := Vector3(vx, 0.0, vz)
		if _is_near_any_road(vp, hw + 22.0): continue
		vp.y = _valley_height(vx, vz) - 1.6
		# Clustered organic patches of all 4 species across the valley floor!
		var n_patch := sin(vx * 0.021) * cos(vz * 0.019) + sin((vx + vz) * 0.013) * 0.45
		var vsp := 0
		if n_patch > 0.55: vsp = 2 if rng.randf() < 0.65 else 1
		elif n_patch > 0.05: vsp = 1 if rng.randf() < 0.60 else 0
		elif n_patch > -0.45: vsp = 0 if rng.randf() < 0.72 else 3
		else: vsp = 3 if rng.randf() < 0.55 else 0
		var vsc := rng.randf_range(1.12, 1.82)
		var vsx := vsc * (1.12 if vsp == 2 else (1.16 if vsp == 3 else 0.96))
		var vsy := vsc * (0.94 if vsp == 2 else (1.04 if vsp == 3 else rng.randf_range(1.02, 1.24)))
		var vb := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		val_tree_xfs.append(Transform3D(vb.scaled(Vector3(vsx, vsy, vsx)), vp))
		val_tree_cd.append(_pick_species_cd.call(vsp))

	# Helper to check if inside flat Grandstand/Pavilion paddock terrace (keep right-side lush!)
	var _in_paddock_left := func(s_val: float, l_val: float) -> bool:
		return l_val < 0.0 and (s_val < 118.0 or s_val > total_len - 46.0) and l_val > -(hw + 16.5)

	# 1. REAL CC0 Polyhaven mossy granite boulders seated PROUDLY on BOTH slopes (center-origin GLBs!)
	for i in range(260):
		var s := rng.randf_range(0.0, total_len)
		var is_l := rng.randf() < 0.62
		var lat := rng.randf_range(-(hw + 11.5), -(hw + 2.8)) if is_l else rng.randf_range(hw + 2.3, hw + 8.5)
		if _in_paddock_left.call(s, lat): continue
		var sc := rng.randf_range(0.68, 1.42)
		var p := track_center(s) + track_right(s) * lat
		var g_here := _terrain_height_offset(s, lat)
		# Boulder GLB origin is near its center (pos.y ≈ -0.46..-0.66) -> seat flush at +sc*0.24 so mossy granite shows proudly!
		p.y += g_here + sc * 0.24
		if _is_near_any_road(p, hw + 1.9) or _is_near_cam(p, 2.8): continue
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.82, 1.15), sc)), p)
		var pk := i % 3
		if pk == 0: b1_xfs.append(xf)
		elif pk == 1: b2_xfs.append(xf)
		else: b3_xfs.append(xf)
		# Cluster 2 BIG lush real Polyhaven sword ferns (real 0.9–1.6m!) around every mossy boulder!
		for _fi in range(2):
			var fl := lat + rng.randf_range(-1.6, 1.6)
			var fs := _wrap_s(s + rng.randf_range(-2.4, 2.4))
			if absf(fl) < hw + 1.65 or _in_paddock_left.call(fs, fl): continue
			var fp := track_center(fs) + track_right(fs) * fl
			fp.y += _terrain_height_offset(fs, fl) - 0.04
			if _is_near_any_road(fp, hw + 1.55): continue
			var fsc := rng.randf_range(2.6, 4.4)
			fern_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(fsc, fsc * rng.randf_range(0.95, 1.35), fsc)), fp))

	# 2. REAL CC0 Polyhaven mossy scree stones hugging BOTH curb & guardrail slopes!
	for i in range(360):
		var s := rng.randf_range(0.0, total_len)
		var lat := rng.randf_range(-(hw + 6.5), -(hw + 2.0)) if rng.randf() < 0.56 else rng.randf_range(hw + 1.85, hw + 5.8)
		if _in_paddock_left.call(s, lat): continue
		var p := track_center(s) + track_right(s) * lat
		var sc := rng.randf_range(0.45, 0.96)
		p.y += _terrain_height_offset(s, lat) + sc * 0.12
		if _is_near_any_road(p, hw + 1.75): continue
		scree_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.75, 1.1), sc)), p))

	# 3. REAL CC0 Polyhaven lush sword ferns (2.5-4.3x -> real 0.95-1.65m height!) carpeting BOTH embankments!
	for i in range(2100):
		var s := rng.randf_range(0.0, total_len)
		var is_l := rng.randf() < 0.56
		var lat := rng.randf_range(-(hw + 11.8), -(hw + 2.0)) if is_l else rng.randf_range(hw + 1.85, hw + 10.5)
		if _in_paddock_left.call(s, lat): continue
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - 0.04
		if _is_near_any_road(p, hw + 1.65): continue
		var fsc := rng.randf_range(2.5, 4.3)
		fern_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(fsc, fsc * rng.randf_range(0.95, 1.38), fsc)), p))

	# 4. REAL CC0 Polyhaven woodland shrubs (real 1.3x1.7m!) anchoring bank toes & conifer skirts!
	for i in range(620):
		var s := rng.randf_range(0.0, total_len)
		var is_l := rng.randf() < 0.58
		var lat := rng.randf_range(-(hw + 16.0), -(hw + 4.2)) if is_l else rng.randf_range(hw + 3.6, hw + 14.5)
		if _in_paddock_left.call(s, lat): continue
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - 0.14
		if _is_near_any_road(p, hw + 3.1): continue
		var ssc := rng.randf_range(0.95, 1.72)
		shrub_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(ssc, ssc * rng.randf_range(0.9, 1.25), ssc)), p))

	# 5. REAL CC0 Polyhaven meadow grass tufts (2.8-4.8x -> real 0.45-0.80m!) hugging curbs, boulders & guardrails!
	for i in range(1600):
		var s := rng.randf_range(0.0, total_len)
		var is_l := rng.randf() < 0.52
		var lat := rng.randf_range(-(hw + 8.5), -(hw + 1.95)) if is_l else rng.randf_range(hw + 1.65, hw + 7.5)
		if _in_paddock_left.call(s, lat): continue
		var p := track_center(s) + track_right(s) * lat
		p.y += _terrain_height_offset(s, lat) - 0.03
		if _is_near_any_road(p, hw + 1.55): continue
		var gsc := rng.randf_range(2.8, 4.8)
		grass_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(gsc, gsc * rng.randf_range(0.95, 1.38), gsc)), p))

	# Extra hero framing ferns, mossy boulders & shrubs along Start/Finish right guardrail AND Curve 185m left bank!
	for hs in range(16, 102, 3):
		var fs := float(hs) + rng.randf_range(-0.9, 0.9)
		var fl := hw + rng.randf_range(1.9, 4.6)
		var fp := track_center(fs) + track_right(fs) * fl
		fp.y += _terrain_height_offset(fs, fl) - 0.03
		var fsc := rng.randf_range(3.0, 4.8)
		fern_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(fsc, fsc * 1.28, fsc)), fp))
		if hs % 6 == 0:
			var bl := hw + rng.randf_range(2.4, 4.4)
			var bp := track_center(fs) + track_right(fs) * bl
			var bsc := rng.randf_range(0.75, 1.18)
			bp.y += _terrain_height_offset(fs, bl) + bsc * 0.14
			b1_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(bsc, bsc * 0.95, bsc)), bp))
	for cs in range(175, 285, 3):
		var fs := float(cs) + rng.randf_range(-0.9, 0.9)
		var fl := -(hw + rng.randf_range(2.1, 6.2))
		var fp := track_center(fs) + track_right(fs) * fl
		fp.y += _terrain_height_offset(fs, fl) - 0.04
		var fsc := rng.randf_range(3.0, 4.9)
		fern_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(fsc, fsc * 1.32, fsc)), fp))
		if cs % 9 == 0:
			var bl := -(hw + rng.randf_range(2.9, 6.2))
			var bp := track_center(fs) + track_right(fs) * bl
			var bsc := rng.randf_range(0.85, 1.42)
			bp.y += _terrain_height_offset(fs, bl) + bsc * 0.26
			b3_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(bsc, bsc * 1.0, bsc)), bp))

	print("LOW_FOREST_COUNTS: road_trees=", road_tree_xfs.size(),
		" valley_trees=", val_tree_xfs.size(),
		" boulders=", b1_xfs.size() + b2_xfs.size() + b3_xfs.size(),
		" scree=", scree_xfs.size(), " ferns=", fern_xfs.size(),
		" shrubs=", shrub_xfs.size(), " grass=", grass_xfs.size())

	# 2-Tier Seamless Tree LOD:
	# Tier 1 (0..145m MEDIUM / 0..85m LOW): Genuine 3D multi-species volumetric trees (real trunks, forked limbs, curved canopies!)
	var bark_mat_3d := StandardMaterial3D.new()
	bark_mat_3d.albedo_texture = load("res://assets/textures_v9/alpine_bark_atlas.png")
	bark_mat_3d.roughness = 0.88
	bark_mat_3d.metallic = 0.0
	var sp_defs := [
		["res://assets/models_v9_trees/tree_spruce_3d.glb",     "res://assets/textures_v9/branch_spruce.png",     Color(0.90, 0.98, 0.90), "Tree3DSpruce"],
		["res://assets/models_v9_trees/tree_larch_3d.glb",      "res://assets/textures_v9/branch_larch.png",      Color(1.06, 0.98, 0.78), "Tree3DLarch"],
		["res://assets/models_v9_trees/tree_birch_3d.glb",      "res://assets/textures_v9/leaf_birch_gold.png",   Color(1.04, 0.94, 0.80), "Tree3DBirch"],
		["res://assets/models_v9_trees/tree_stone_pine_3d.glb", "res://assets/textures_v9/branch_stone_pine.png", Color(0.90, 0.98, 0.90), "Tree3DStonePine"],
	]
	for si in range(sp_defs.size()):
		var sd: Array = sp_defs[si]
		var ac := 0.26 if (si == 0 or si == 1) else 0.34
		var fm := _make_foliage_v18(str(sd[1]), "", "", 0.025, sd[2], 0.0, 0.0, ac, 0.0, 0.0, 0.84, 0.04)
		fast_mode_mats.append(fm)
		var arr_typed: Array[Transform3D] = []
		for x in road_3d_xfs[si]: arr_typed.append(x as Transform3D)
		_spawn_3d_tree_species_mm(str(sd[0]), arr_typed, bark_mat_3d, fm, str(sd[3]), 145.0, 85.0, 260.0)

	# Tier 2 (130..480m MEDIUM / 75..340m LOW): Distant 2x2 botanical cards + tightly chunked valley floor!
	_spawn_tree_atlas_mm(tree_card_mesh, road_tree_xfs, road_tree_cd, tree_atlas_mat, "LowFir4Sp", 480.0, 180.0, 22.0, 340.0, 130.0, 75.0)
	_spawn_tree_atlas_mm(tree_card_mesh, val_tree_xfs, val_tree_cd, tree_atlas_mat, "LowValleyFir4Sp", 900.0, 260.0, 26.0, 600.0, 0.0, 0.0)
	_spawn_mm(ph_b1, b1_xfs, rock_mat_1, false, "LowBoulderPH_A", {}, 260.0, 1, 240.0, 6.0, 170.0)
	_spawn_mm(ph_b2, b2_xfs, rock_mat_1, false, "LowBoulderPH_B", {}, 260.0, 1, 240.0, 6.0, 170.0)
	_spawn_mm(ph_b3, b3_xfs, rock_mat_2, false, "LowBoulderPH_C", {}, 260.0, 1, 240.0, 6.0, 170.0)
	_spawn_variant_mm(ph_scree_lean, scree_xfs, rock_mat_1, false, "LowScreePH", 180.0, 1, 220.0, 3.0, 120.0)
	_spawn_variant_mm(ph_ferns_lean, fern_xfs, fern_mat, false, "LowFernPH", 95.0, 1, 180.0, 2.5, 65.0)
	_spawn_variant_mm(ph_shrubs, shrub_xfs, shrub_mat, false, "LowShrubPH", 180.0, 1, 220.0, 3.5, 120.0)
	_spawn_variant_mm(ph_grass_lean, grass_xfs, grass_mat, false, "LowGrassPH", 95.0, 1, 180.0, 2.0, 65.0)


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
	rain_node = mmi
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


func _is_wheel_descendant(node: Node) -> bool:
	var cur: Node = node
	while cur != null:
		var nm := String(cur.name)
		if nm == "Wheel_FL" or nm == "Wheel_FR" or nm == "Wheel_RL" or nm == "Wheel_RR":
			return true
		cur = cur.get_parent()
	return false


func _batch_hero_subtree(root_node: Node3D, skip_wheels: bool) -> void:
	# Merges identical-material static surfaces into one ArrayMesh (HeroCar 89 draws -> ~18, shadow pass 162 -> ~18!)
	var groups: Dictionary = {}
	var to_clear: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var nm_mi := String(mi.name)
			if "ShadowHull" in nm_mi:
				# Smooth ~720-tri exterior shadow hull: curved golden-hour shadow, ZERO blocky corners or fender self-shadow!
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				mi.visible = true
				continue
			if mi.mesh != null and (not skip_wheels or not _is_wheel_descendant(mi)):
				var rel_xf := Transform3D.IDENTITY
				var walk: Node = mi
				while walk != null and walk != root_node:
					if walk is Node3D:
						rel_xf = (walk as Node3D).transform * rel_xf
					walk = walk.get_parent()
				var m: Mesh = mi.mesh
				var can_merge := true
				var surf_entries: Array[Dictionary] = []
				for s in range(m.get_surface_count()):
					var arr: Array = m.surface_get_arrays(s)
					if arr.size() <= Mesh.ARRAY_VERTEX or arr[Mesh.ARRAY_VERTEX] == null:
						continue
					var v_arr: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					var n_arr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
					if n_arr.size() != v_arr.size():
						can_merge = false; break
					var src_mat: Material = mi.get_surface_override_material(s)
					if src_mat == null: src_mat = m.surface_get_material(s)
					surf_entries.append({"mat": src_mat, "arr": arr})
				if can_merge and not surf_entries.is_empty():
					var n_basis := rel_xf.basis.inverse().transposed()
					for se in surf_entries:
						var src_mat: Material = se["mat"]
						var arr: Array = se["arr"]
						var mkey := str(src_mat.get_rid().get_id()) if src_mat != null else "null"
						if not groups.has(mkey):
							groups[mkey] = {
								"mat": src_mat,
								"verts": PackedVector3Array(),
								"norms": PackedVector3Array(),
								"uvs": PackedVector2Array(),
								"idxs": PackedInt32Array(),
							}
						var g: Dictionary = groups[mkey]
						var gv: PackedVector3Array = g["verts"]
						var gn: PackedVector3Array = g["norms"]
						var gu: PackedVector2Array = g["uvs"]
						var gi: PackedInt32Array = g["idxs"]
						var base_v := gv.size()
						var v_arr: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
						var n_arr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
						var uv_arr: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
						var idx_arr: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if (arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null) else PackedInt32Array()
						var has_uv := (uv_arr.size() == v_arr.size())
						for k in range(v_arr.size()):
							gv.append(rel_xf * v_arr[k])
							gn.append((n_basis * n_arr[k]).normalized())
							gu.append(uv_arr[k] if has_uv else Vector2.ZERO)
						if idx_arr.size() > 0:
							for ii in range(idx_arr.size()):
								gi.append(base_v + idx_arr[ii])
						else:
							for k in range(v_arr.size()):
								gi.append(base_v + k)
						g["verts"] = gv; g["norms"] = gn; g["uvs"] = gu; g["idxs"] = gi
					to_clear.append(mi)
		for ch in cur.get_children():
			stack.append(ch)
	for mi in to_clear:
		if is_instance_valid(mi):
			mi.visible = false
			mi.mesh = null
	if groups.is_empty(): return
	var am := ArrayMesh.new()
	var sidx := 0
	for mkey in groups.keys():
		var g: Dictionary = groups[mkey]
		var gv: PackedVector3Array = g["verts"]
		if gv.is_empty(): continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = gv
		arrays[Mesh.ARRAY_NORMAL] = g["norms"]
		arrays[Mesh.ARRAY_TEX_UV] = g["uvs"]
		arrays[Mesh.ARRAY_INDEX] = g["idxs"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if g["mat"] != null:
			am.surface_set_material(sidx, g["mat"])
		sidx += 1
	var batched_mi := MeshInstance3D.new()
	batched_mi.name = "HeroBatchedMesh"
	batched_mi.mesh = am
	# ShadowHull handles smooth curved directional shadows on LOW/MEDIUM (no blocky BoxMesh or self-shadow glitches!)
	batched_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (gt_profile != null and gt_profile.quality_tier == "ultra") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_node.add_child(batched_mi)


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
	# Batch static body & each wheel per material for massive mobile/iGPU draw-call & shadow-pass speedup!
	if car_body != null:
		_batch_hero_subtree(car_body, true)
		for wk in car_wheel_nodes.keys():
			var wn: Node3D = car_wheel_nodes[wk]
			if is_instance_valid(wn):
				_batch_hero_subtree(wn, false)
	_build_nitro_flames()


func _make_nitro_plume_mesh(radius_base: float, length_z: float) -> ArrayMesh:
	# Base-anchored tapered tube along +Z (Z = 0.0 inside exhaust bore -> Z = length_z at tip).
	# Scaling Z elongates the plume cleanly WITHOUT detaching the base from the tailpipe!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 12
	var rings := 7
	for ri in range(rings):
		var t0 := float(ri) / float(rings)
		var t1 := float(ri + 1) / float(rings)
		var r0 := radius_base * (1.0 - 0.10 * t0)
		var r1 := radius_base * (1.0 - 0.10 * t1)
		var z0 := t0 * length_z
		var z1 := t1 * length_z
		for si in range(segs):
			var a0 := TAU * float(si) / float(segs)
			var a1 := TAU * float(si + 1) / float(segs)
			var u0 := float(si) / float(segs)
			var u1 := float(si + 1) / float(segs)
			var p00 := Vector3(cos(a0) * r0, sin(a0) * r0, z0)
			var p10 := Vector3(cos(a1) * r0, sin(a1) * r0, z0)
			var p01 := Vector3(cos(a0) * r1, sin(a0) * r1, z1)
			var p11 := Vector3(cos(a1) * r1, sin(a1) * r1, z1)
			var n0 := Vector3(cos(a0), sin(a0), 0.14).normalized()
			var n1 := Vector3(cos(a1), sin(a1), 0.14).normalized()
			st.set_normal(n0); st.set_uv(Vector2(u0, t0)); st.add_vertex(p00)
			st.set_normal(n1); st.set_uv(Vector2(u1, t0)); st.add_vertex(p10)
			st.set_normal(n1); st.set_uv(Vector2(u1, t1)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, t0)); st.add_vertex(p00)
			st.set_normal(n1); st.set_uv(Vector2(u1, t1)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, t1)); st.add_vertex(p01)
	return st.commit()


func _make_exhaust_halo_tex() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var dx := (float(x) - 31.5) / 31.5
			var dy := (float(y) - 31.5) / 31.5
			var d := sqrt(dx * dx + dy * dy)
			var core := exp(-d * d * 8.5)
			var halo := exp(-d * d * 2.8) * 0.55
			var a := clampf(core + halo, 0.0, 1.0)
			img.set_pixel(x, y, Color(lerpf(0.16, 1.0, core), lerpf(0.76, 1.0, core), 1.0, a * (1.0 - smoothstep_val(0.72, 1.0, d))))
	return ImageTexture.create_from_image(img)


func _build_nitro_flames() -> void:
	if _nitro_flame_root != null and is_instance_valid(_nitro_flame_root):
		_nitro_flame_root.queue_free()
	_nitro_plumes.clear()
	_nitro_halos.clear()
	_nitro_flame_root = Node3D.new()
	_nitro_flame_root.name = "NitroFlames"
	_nitro_flame_root.visible = false
	car_tilt_pivot.add_child(_nitro_flame_root)

	_nitro_flame_mat = ShaderMaterial.new()
	_nitro_flame_mat.shader = load("res://shaders/nitro_flame.gdshader")
	_nitro_flame_mat.set_shader_parameter("intensity", 1.15)
	_nitro_flame_mat.set_shader_parameter("backfire", 0.0)

	_nitro_halo_mat = StandardMaterial3D.new()
	_nitro_halo_mat.albedo_texture = _make_exhaust_halo_tex()
	_nitro_halo_mat.albedo_color = Color(0.55, 0.92, 1.0, 0.92)
	_nitro_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_nitro_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_nitro_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_nitro_halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_nitro_halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Exact measured exhaust tip coordinates for all 7 vehicles (from GLB probe!)
	var tip_map := {
		"porsche":   [Vector3(-0.47, 0.257, 2.155), Vector3(0.47, 0.257, 2.155)],
		"superbird": [Vector3(-0.46, 0.288, 2.475), Vector3(0.46, 0.288, 2.475)],
		"ferrari":   [Vector3(-0.34, 0.295, 2.245), Vector3(0.34, 0.295, 2.245)],
		"m4":        [Vector3(-0.44, 0.285, 2.370), Vector3(0.44, 0.285, 2.370)],
		"db12":      [Vector3(-0.46, 0.278, 2.335), Vector3(0.46, 0.278, 2.335)],
		"corvette":  [Vector3(-0.56, 0.268, 2.310), Vector3(0.56, 0.268, 2.310)],
		"sc18":      [Vector3(-0.22, 0.360, 2.435), Vector3(0.22, 0.360, 2.435)],
	}
	var tips: Array = tip_map.get(active_car, [Vector3(-0.44, 0.27, 2.22), Vector3(0.44, 0.27, 2.22)])
	var plume_mesh := _make_nitro_plume_mesh(0.115, 1.32)
	var inner_mesh := _make_nitro_plume_mesh(0.068, 0.92)
	var halo_q := QuadMesh.new(); halo_q.size = Vector2(0.46, 0.46)

	for tp in tips:
		var tpos: Vector3 = tp
		var fo := MeshInstance3D.new(); fo.mesh = plume_mesh; fo.material_override = _nitro_flame_mat
		fo.position = tpos
		fo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_nitro_flame_root.add_child(fo)
		_nitro_plumes.append(fo)

		var fi := MeshInstance3D.new(); fi.mesh = inner_mesh; fi.material_override = _nitro_flame_mat
		fi.position = tpos
		fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_nitro_flame_root.add_child(fi)
		_nitro_plumes.append(fi)

		var h := MeshInstance3D.new(); h.mesh = halo_q; h.material_override = _nitro_halo_mat
		h.position = tpos + Vector3(0.0, 0.0, 0.06)
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_nitro_flame_root.add_child(h)
		_nitro_halos.append(h)


func _build_race_audio() -> void:
	race_audio = load("res://scripts/race_audio.gd").new()
	race_audio.name = "RaceAudio"
	add_child(race_audio)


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


func _make_car_paint_a8(shadow_col: Color, base_col: Color, crown_col: Color, metallic_v: float = 0.22, gloss_v: float = 1.05, rough_v: float = 0.08, livery_tex: Texture2D = null) -> ShaderMaterial:
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/car_paint_a8.gdshader")
	pm.set_shader_parameter("shadow_color", shadow_col)
	pm.set_shader_parameter("base_color", base_col)
	pm.set_shader_parameter("crown_color", crown_col)
	pm.set_shader_parameter("sun_dir", env_sun_dir)
	pm.set_shader_parameter("metallic_base", metallic_v)
	pm.set_shader_parameter("gloss_strength", gloss_v)
	pm.set_shader_parameter("paint_roughness", rough_v)
	if livery_tex != null:
		pm.set_shader_parameter("has_albedo_tex", 1.0)
		pm.set_shader_parameter("albedo_tex", livery_tex)
	else:
		pm.set_shader_parameter("has_albedo_tex", 0.0)
	return pm


func _build_porsche() -> void:
	var paint_mat := _make_car_paint_a8(
		Color(0.68, 0.38, 0.00), Color(0.98, 0.68, 0.00), Color(1.00, 0.84, 0.06), 0.26, 0.88, 0.065
	)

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
	var paint_mat := _make_car_paint_a8(
		Color(0.015, 0.21, 0.50), Color(0.040, 0.46, 0.82), Color(0.14, 0.66, 0.96), 0.24, 0.92, 0.065
	)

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
	var paint_mat := _make_car_paint_a8(
		Color(0.004, 0.032, 0.024), Color(0.012, 0.145, 0.098), Color(0.055, 0.360, 0.215), 0.34, 1.05, 0.06
	)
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
	var paint_mat := _make_car_paint_a8(
		Color(0.42, 0.46, 0.51), Color(0.74, 0.77, 0.81), Color(0.95, 0.97, 1.00), 0.28, 0.78, 0.065
	)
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
					var pm := _make_car_paint_a8(
						Color(0.18, 0.19, 0.21), Color(0.42, 0.44, 0.47), Color(0.64, 0.66, 0.70), 0.34, 1.08, 0.09, mat.albedo_texture
					)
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
	var paint_mat := _make_car_paint_a8(
		Color(0.006, 0.056, 0.060), Color(0.016, 0.225, 0.168), Color(0.062, 0.48, 0.35), 0.30, 0.96, 0.065
	)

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
	touch_controls.connect("auto_gas_toggled", _on_auto_gas_toggled)
	add_child(touch_controls)
	if gt_profile != null:
		auto_gas_enabled = gt_profile.auto_gas_default
		touch_controls.call("set_auto_gas", auto_gas_enabled)
		touch_controls.call("set_control_mode", gt_profile.control_mode)
	if hud: hud.call("set_controls_shown", show_touch_controls, gt_profile.control_mode if gt_profile != null else "wheel")


func _on_auto_gas_toggled(on: bool) -> void:
	auto_gas_enabled = on
	if gt_profile != null:
		gt_profile.auto_gas_default = on
		gt_profile.save_profile()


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


func _refresh_car_stats() -> void:
	if gt_profile != null:
		cur_car_stats = GTDatabase.compute_stats(active_car, gt_profile.get_upgrades(active_car))
	else:
		cur_car_stats = GTDatabase.compute_stats(active_car, {})


func _build_ai_manager() -> void:
	ai_mgr = AIRacerManager.new()
	ai_mgr.name = "AIRacers"
	ai_mgr.setup(self)
	add_child(ai_mgr)


func _apply_quality_tier() -> void:
	if gt_profile == null: return
	var tier := gt_profile.quality_tier
	var is_low := (tier == "low")
	var is_med := (tier == "medium")
	var is_ultra := (tier == "ultra")
	var qi: Dictionary = GTDatabase.QUALITY_INFO.get(tier, GTDatabase.QUALITY_INFO["ultra"])
	var vp := get_viewport()
	var is_fwd := RenderingServer.get_current_rendering_method() == "forward_plus"
	if vp != null:
		var ms := int(qi["msaa"])
		vp.msaa_3d = Viewport.MSAA_4X if ms >= 2 else (Viewport.MSAA_2X if ms == 1 else Viewport.MSAA_DISABLED)
		# FXAA only runs on Forward+/Mobile in Godot 4; skip on gl_compatibility to avoid warning!
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if (is_fwd and not is_low) else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.scaling_3d_scale = 0.72 if is_low else 1.0
	RenderingServer.directional_shadow_atlas_set_size(1024 if is_low else 2048, true)
	if world_env != null:
		world_env.ssao_enabled = is_ultra and is_fwd
		world_env.ssil_enabled = is_ultra and is_fwd
		world_env.glow_enabled = not is_low
		world_env.ssr_enabled = false
		world_env.ambient_light_energy = 0.80 if is_low else (0.76 if is_med else 0.74)
		world_env.tonemap_exposure = 0.96 if is_low else (0.94 if is_med else 0.94)
		world_env.tonemap_white = 3.20
		# Built-in hardware color grading replaces always-on screen-copy shader (HUGE mobile GPU speedup, zero quality loss!)
		world_env.adjustment_enabled = true
		world_env.adjustment_contrast = 1.06
		world_env.adjustment_saturation = 1.14
		world_env.adjustment_brightness = 1.00
		if is_low or is_med:
			world_env.fog_light_color = Color(0.56, 0.64, 0.78)
			world_env.fog_sun_scatter = 0.24
			world_env.fog_aerial_perspective = 0.14
			world_env.fog_density = 0.00022
	if sun_light != null:
		sun_light.light_energy = 1.52 if is_low else (1.58 if is_med else 1.68)
		sun_light.shadow_opacity = 0.72
		sun_light.shadow_bias = 0.03
		sun_light.shadow_normal_bias = 0.85
		sun_light.shadow_blur = 1.55
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if is_low else (DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if is_med else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS)
		sun_light.directional_shadow_split_1 = 0.24
		sun_light.directional_shadow_max_distance = 44.0 if is_low else (58.0 if is_med else 135.0)
	# Sync foliage & 3D tree LOD sector visibility ranges per quality tier!
	for vc in _vis_chunks:
		var mmi: MultiMeshInstance3D = vc["mmi"]
		if is_instance_valid(mmi):
			var target_end := float(vc["low_end"]) if is_low else float(vc["med_end"])
			var target_beg := float(vc.get("low_begin", 0.0)) if is_low else float(vc.get("med_begin", 0.0))
			mmi.visibility_range_begin = target_beg
			mmi.visibility_range_begin_margin = 14.0 if target_beg > 0.0 else 0.0
			mmi.visibility_range_end = target_end
			mmi.visibility_range_end_margin = minf(22.0, target_end * 0.14)
	if _fern_fast_mat != null:
		_fern_fast_mat.set_shader_parameter("fade_start", 40.0 if is_low else 60.0)
		_fern_fast_mat.set_shader_parameter("fade_end", 65.0 if is_low else 95.0)
	if _grass_fast_mat != null:
		_grass_fast_mat.set_shader_parameter("fade_start", 38.0 if is_low else 58.0)
		_grass_fast_mat.set_shader_parameter("fade_end", 65.0 if is_low else 95.0)
	if _shrub_fast_mat != null:
		_shrub_fast_mat.set_shader_parameter("fade_start", 82.0 if is_low else 125.0)
		_shrub_fast_mat.set_shader_parameter("fade_end", 120.0 if is_low else 180.0)
	if rain_node != null:
		rain_node.visible = bool(qi["rain"])

	# Fast shaders on LOW/MEDIUM (cuts 36+ texture taps & 40+ noise octaves per pixel down to 1-3 taps!)
	for fm in fast_mode_mats:
		if fm != null:
			var use_fast := is_low or (is_med and fm != road_mat)
			fm.set_shader_parameter("fast_mode", 1.0 if use_fast else 0.0)

	# Planar Mirror SubViewport: COMPLETELY OFF on LOW/MEDIUM (eliminates 1,861 draws & 1.28M tris/frame!)
	mirror_enabled = is_ultra and (mirror_vp_node != null)
	if mirror_vp_node != null:
		if mirror_enabled:
			mirror_vp_node.size = Vector2i(640, 360)
			mirror_vp_node.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		else:
			mirror_vp_node.size = Vector2i(4, 4)
			mirror_vp_node.render_target_update_mode = SubViewport.UPDATE_DISABLED
			if road_mat != null:
				road_mat.set_shader_parameter("has_mirror", 0.0)

	# Only adjust hero unchunked/chunked undergrowth if present (keep LowFir/LowValleyFir/LowBoulderPH/LowFernPH/LowScreePH visible!)
	# Switch post overlay to zero-copy shader on LOW/MEDIUM (no hint_screen_texture copy!)
	if post_mat != null and post_rect != null:
		var want_fast_post := (is_low or is_med)
		var target_shader := load("res://shaders/camera_post_fast.gdshader" if want_fast_post else "res://shaders/camera_post.gdshader")
		if post_mat.shader != target_shader:
			post_mat.shader = target_shader
			post_mat.set_shader_parameter("vignette_strength", 0.20 if want_fast_post else 0.22)
			if not want_fast_post:
				post_mat.set_shader_parameter("saturation_boost", 1.04)
				post_mat.set_shader_parameter("contrast_boost", 1.02)
				post_mat.set_shader_parameter("grain_strength", 0.0)
				post_mat.set_shader_parameter("chroma_strength", 0.0)
	# Ensure non-hero world child meshes (e.g. gantry lamps/signs/trims) don't bloat shadow pass
	for ch in get_children():
		if ch is MeshInstance3D:
			var wmi := ch as MeshInstance3D
			var wnm := wmi.name.to_lower()
			if "road" in wnm or "curb" in wnm or "terrain" in wnm or "mountain" in wnm or "peak" in wnm or "basin" in wnm or "apron" in wnm:
				wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif ch is Node3D and ch.name == "StartFinishGantry":
			for gc in ch.get_children():
				if gc is MeshInstance3D:
					var gsz := (gc as MeshInstance3D).mesh.get_aabb().size if (gc as MeshInstance3D).mesh != null else Vector3.ZERO
					(gc as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if maxf(gsz.x, gsz.z) > 6.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if ch is MultiMeshInstance3D:
			var nm := ch.name.to_lower()
			if "chevron" in nm or "rain" in nm or "lowfir" in nm or "lowvalley" in nm or "tree3d" in nm or "curb" in nm or "guardrail" in nm or "catchfence" in nm:
				ch.visible = true
				continue
			if "lowboulderph" in nm or "lowscreeph" in nm or "lowfernph" in nm:
				ch.visible = true
				ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				continue
			if "lowshrubph" in nm or "lowgrassph" in nm:
				ch.visible = not is_low
				ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				continue
			if "sponsor" in nm or "floodlight" in nm or "chalet" in nm:
				# On LOW tier skip secondary tiny bracket/base/window trim for genuine draw-call savings!
				if is_low and ("post" in nm or "base" in nm or "arm" in nm or "window" in nm):
					ch.visible = false
				else:
					ch.visible = true
				continue
			var is_tree := "fir" in nm or "valley" in nm or "tree" in nm
			var is_rock := "boulder" in nm or "rock" in nm
			if is_low:
				ch.visible = false
			elif is_med:
				ch.visible = is_tree or is_rock
				ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				ch.visible = true
				ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if is_tree else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Swap player car GLB cleanly to Mobile LOD on LOW/MEDIUM to prevent 1GB iGPU VRAM overflow!
	var want_mob := true if OS.has_feature("mobile") else bool(qi["use_mobile_lod"])
	if want_mob != _last_lod_flag and car_body != null:
		_last_lod_flag = want_mob
		mobile_4gb_mode = want_mob
		_build_active_car()
		_place_car_on_track(car_s, car_lat)
	else:
		_last_lod_flag = want_mob
		mobile_4gb_mode = want_mob

	for i in range(cameras.size()):
		if i < CAM_CONFIGS.size():
			cameras[i].fov = clampf(gt_profile.camera_fov + (float(CAM_CONFIGS[i]["fov"]) - 45.0), 32.0, 72.0)
		if cameras[i].attributes is CameraAttributesPractical:
			(cameras[i].attributes as CameraAttributesPractical).dof_blur_far_enabled = bool(qi["dof"]) and is_fwd
	if hud != null:
		hud.call("set_fps_visible", gt_profile.show_fps)
		hud.call("set_quality_label", tier)
		hud.call("set_controls_shown", show_touch_controls, gt_profile.control_mode)
	auto_gas_enabled = gt_profile.auto_gas_default
	if touch_controls != null:
		touch_controls.call("set_auto_gas", auto_gas_enabled)
		touch_controls.call("set_control_mode", gt_profile.control_mode)


func _build_gt_menu() -> void:
	gt_menu = load("res://scripts/gt_menu.gd").new()
	gt_menu.name = "GTMenu"
	gt_menu.visible = false
	gt_menu.call("setup", gt_profile)
	gt_menu.connect("start_race_requested", _on_gt_start_race)
	gt_menu.connect("car_selected", _on_gt_car_selected)
	gt_menu.connect("car_previewed", _on_gt_car_previewed)
	gt_menu.connect("upgrades_changed", _on_gt_upgrades_changed)
	gt_menu.connect("settings_changed", _apply_quality_tier)
	gt_menu.connect("menu_visibility_changed", _on_gt_menu_visibility)
	add_child(gt_menu)


func _open_gt_menu(tab: String = "home") -> void:
	if gt_menu == null: return
	_menu_preview_car = active_car
	if ai_mgr != null:
		ai_mgr.clear_rivals()
	car_speed = 0.0
	_reset_car_dynamics()
	_place_car_on_track(18.0, 2.60)
	_update_road_car_uniforms()
	gt_menu.call("open_menu", tab)


func _on_gt_menu_visibility(is_open: bool) -> void:
	gt_menu_open = is_open
	if race_audio:
		race_audio.call("set_muted", is_open)
	if hud:
		hud.visible = not is_open
		if not is_open and gt_profile != null:
			hud.call("set_credits", gt_profile.credits)
	if touch_controls:
		touch_controls.visible = (show_touch_controls and not is_open)
	if is_open:
		_update_showroom_cam(0.0)
	else:
		if _menu_preview_car != "" and gt_profile != null and active_car != gt_profile.active_car and not showcase_cli_mode:
			active_car = gt_profile.active_car
			_refresh_car_stats()
			_build_active_car()
		_apply_camera(active_cam_idx)


func _on_gt_car_selected(car_id: String) -> void:
	active_car = car_id
	_menu_preview_car = car_id
	_refresh_car_stats()
	_build_active_car()
	_place_car_on_track(18.0, 2.60)
	_update_road_car_uniforms()
	_update_planar_mirror()


func _on_gt_car_previewed(car_id: String) -> void:
	if car_id == active_car: return
	active_car = car_id
	_refresh_car_stats()
	_build_active_car()
	_place_car_on_track(18.0, 2.60)
	_update_road_car_uniforms()
	_update_planar_mirror()


func _on_gt_upgrades_changed(car_id: String) -> void:
	if car_id == active_car:
		_refresh_car_stats()
	if hud and gt_profile != null:
		hud.call("set_credits", gt_profile.credits)


func _on_gt_start_race(mode: String) -> void:
	race_mode = mode
	race_total_laps = 1 if mode == "sprint1" else (999 if mode == "freeroam" else 3)
	if gt_profile != null and active_car != gt_profile.active_car and not showcase_cli_mode:
		active_car = gt_profile.active_car
		_build_active_car()
	_refresh_car_stats()
	cur_lap = 1; lap_timer = 0.0; race_total_time = 0.0; race_best_lap = 0.0
	best_lap = float(gt_profile.best_laps.get(active_car, 0.0)) if gt_profile != null else 0.0
	next_sector = 1; race_finished = false; car_speed = 0.0
	_drift_combo_pts = 0.0; _drift_idle_t = 0.0; _race_drift_cr = 0
	_wall_hits = 0; _wall_hit_cd = 0.0
	nitro_charge = 0.60; nitro_active = false; nitro_norm = 0.0; _backfire_t = 0.0
	_cam_shake = 0.0; _cam_sway = 0.0; _cam_pull = 0.0
	_near_miss_cd = 0.0; _draft_stunt_cd = 0.0; _speed_demon_cd = 0.0; _nitro_stunt_cd = 0.0
	_last_player_pos = 4 if (gt_profile == null or gt_profile.quality_tier != "ultra") else 6
	if no_countdown_cli or mode == "freeroam":
		countdown_timer = 0.0; countdown_stage = -1
		_set_gantry_lights_green()
		if hud: hud.call("set_countdown", "")
	else:
		countdown_timer = 2.6; countdown_stage = 3
		_update_gantry_lights(1)
		if hud: hud.call("set_countdown", "3", Color(1.0, 0.24, 0.18))
		if race_audio: race_audio.call("trigger_beep", 520.0, 0.72)
	_reset_car_dynamics()
	if drift_fx: drift_fx.call("clear_marks")
	_place_car_on_track(18.0, 2.60)
	_update_road_car_uniforms()
	active_cam_idx = 0
	if ai_mgr != null:
		if mode != "freeroam":
			var is_low := (gt_profile == null or gt_profile.quality_tier == "low")
			var is_ultra := (gt_profile != null and gt_profile.quality_tier == "ultra")
			# MEDIUM keeps 3 AI rivals AND enables smooth curved ~720-tri ShadowHull directional shadows!
			ai_mgr.spawn_grid(active_car, 18.0, cur_car_stats, not is_ultra, not is_low)
		else:
			ai_mgr.clear_rivals()
	auto_gas_enabled = gt_profile.auto_gas_default if gt_profile != null else true
	if touch_controls:
		touch_controls.call("set_auto_gas", auto_gas_enabled)
		touch_controls.call("set_control_mode", gt_profile.control_mode if gt_profile != null else "wheel")
	if hud:
		hud.call("set_controls_shown", show_touch_controls, gt_profile.control_mode if gt_profile != null else "wheel")
	if gt_menu:
		gt_menu.call("close_menu")
	_apply_camera(0)
	_update_planar_mirror()


func _update_showroom_cam(delta: float) -> void:
	if showroom_cam == null or car_root == null: return
	showroom_orbit_ang += minf(delta, 0.05) * 0.16
	for c in cameras: c.current = false
	if aerial_cam: aerial_cam.current = false
	showroom_cam.current = true
	# Dramatic low 3/4 hero framing showcasing car + Start/Finish Grandstand + red/white curbs + Alps!
	var center := car_root.global_position + Vector3(0.0, 0.60, 0.0)
	var b := car_root.global_transform.basis
	var dist := 6.05
	var local_dir := Vector3(sin(showroom_orbit_ang), 0.14, cos(showroom_orbit_ang)).normalized()
	showroom_cam.global_position = center + b * (local_dir * dist)
	showroom_cam.look_at(center + Vector3(0.0, 0.24, 0.0), Vector3.UP)


func _set_active_car(car_name: String) -> void:
	if active_car == car_name and car_body != null: return
	active_car = car_name
	_refresh_car_stats()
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
	car_vel = Vector3.ZERO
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


func _project_to_track(pos: Vector3, hint_s: float) -> Vector2:
	# Projects true world position onto the spline (fast local window + full fallback). Returns (s, lat).
	var hint_idx := int(_sample_idx(hint_s).x)
	var best_i := hint_idx
	var best_d2 := 1e18
	for off in range(-48, 49):
		var ki := posmod(hint_idx + off, SAMPLE_N)
		var dp := pos - loop_pts[ki]
		var d2 := dp.x * dp.x + dp.z * dp.z
		if d2 < best_d2:
			best_d2 = d2; best_i = ki
	if best_d2 > 36.0 * 36.0:
		for ki in range(SAMPLE_N):
			var dp := pos - loop_pts[ki]
			var d2 := dp.x * dp.x + dp.z * dp.z
			if d2 < best_d2:
				best_d2 = d2; best_i = ki
	var p := loop_pts[best_i]
	var f := loop_tan[best_i]
	var rt := loop_right[best_i]
	var rel := pos - p
	var ds := rel.dot(f)
	var lat := rel.dot(rt)
	return Vector2(_wrap_s(loop_s[best_i] + ds), lat)


func _apply_car_world_transform() -> void:
	var c := track_center(car_s)
	var u := track_up(car_s)
	var crown := 0.045 * (1.0 - pow(clampf(car_lat / (ROAD_WIDTH * 0.5), -1.0, 1.0), 2.0))
	var fwd_flat := Vector3(-sin(car_heading), 0.0, -cos(car_heading))
	var fwd_road := (fwd_flat - u * fwd_flat.dot(u)).normalized()
	car_pos_world.y = c.y + crown
	car_root.global_transform = Transform3D(Basis.looking_at(fwd_road, u), car_pos_world)
	if car_tilt_pivot:
		car_tilt_pivot.rotation = Vector3(car_body_pitch, car_drift_angle, car_body_roll)


func _place_car_on_track(s: float, lat: float) -> void:
	car_s = _wrap_s(s); car_lat = lat
	var c := track_center(car_s); var r := track_right(car_s)
	var f := track_tangent(car_s); var u := track_up(car_s)
	var crown := 0.045 * (1.0 - pow(clampf(lat / (ROAD_WIDTH * 0.5), -1.0, 1.0), 2.0))
	car_pos_world = c + r * lat + u * crown
	# Initialize heading along track tangent ONLY at spawn/reset (never while driving!).
	car_heading = atan2(-f.x, -f.z)
	car_vel = Vector3.ZERO
	_apply_car_world_transform()


func _update_road_car_uniforms() -> void:
	var ref_node: Node3D = car_tilt_pivot if car_tilt_pivot != null else car_root
	var b := ref_node.global_transform.basis
	road_mat.set_shader_parameter("car_pos", ref_node.global_position)
	road_mat.set_shader_parameter("car_forward", -b.z.normalized())
	road_mat.set_shader_parameter("car_right", b.x.normalized())
	road_mat.set_shader_parameter("nitro_active", nitro_norm)


func _build_cameras() -> void:
	var cam_attr := CameraAttributesPractical.new()
	if not mobile_4gb_mode and RenderingServer.get_current_rendering_method() == "forward_plus":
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
	aerial_cam.global_position = Vector3(-90.0, 290.0, 390.0)
	aerial_cam.look_at(Vector3(167.0, 30.0, -20.0), Vector3.UP)

	# Live-3D orbiting showroom camera for Gran Turismo Menu / Garage / Tuning Shop!
	showroom_cam = Camera3D.new(); showroom_cam.name = "ShowroomCam"
	showroom_cam.fov = 40.0; showroom_cam.near = 0.1; showroom_cam.far = 3000.0
	add_child(showroom_cam)


func _build_hud() -> void:
	hud = load("res://scripts/race_hud.gd").new()
	add_child(hud)
	hud.connect("garage_requested", func(): _open_gt_menu("home"))
	hud.call("set_track_loop", loop_pts, total_len, mobile_4gb_mode)
	if gt_profile != null:
		hud.call("set_credits", gt_profile.credits)
	var b := car_root.global_transform.basis
	hud.call("update_state", cur_lap, race_total_laps, lap_timer, best_lap, car_speed, car_root.global_position, -b.z.normalized(), race_finished, _car_label(), false)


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
	post_rect = ColorRect.new(); post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_rect.visible = false # Hidden when idle/slow!
	post_mat = ShaderMaterial.new(); post_mat.shader = load("res://shaders/camera_post_fast.gdshader")
	post_mat.set_shader_parameter("vignette_strength", 0.20)
	post_mat.set_shader_parameter("speed_norm", 0.0)
	post_mat.set_shader_parameter("nitro_norm", 0.0)
	post_rect.material = post_mat
	layer.add_child(post_rect); add_child(layer)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_TAB:
			if gt_menu_open:
				gt_menu.call("close_menu")
			else:
				_open_gt_menu("home")
			return
		if gt_menu_open:
			return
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
				var pool: Array = GTDatabase.CAR_ORDER if showcase_cli_mode else gt_profile.owned_cars
				if pool.size() <= 1:
					if hud: hud.call("show_reward", "BUY MORE CARS IN GARAGE!", Color(1.0, 0.80, 0.34))
					return
				var idx := pool.find(active_car)
				var nxt := str(pool[(idx + 1) % pool.size()])
				active_car = nxt
				if not showcase_cli_mode and gt_profile != null:
					gt_profile.select_car(nxt)
				_refresh_car_stats()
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
				cur_lap = 1; lap_timer = 0.0; race_total_time = 0.0; race_best_lap = 0.0
				next_sector = 1; race_finished = false; car_speed = 0.0
				_drift_combo_pts = 0.0; _drift_idle_t = 0.0; _race_drift_cr = 0
				_wall_hits = 0; _wall_hit_cd = 0.0
				_reset_car_dynamics()
				if drift_fx: drift_fx.call("clear_marks")
				_place_car_on_track(18.0, 2.60); _update_road_car_uniforms()


func _update_gantry_lights(count_lit: int) -> void:
	for i in range(gantry_light_mats.size()):
		var lm := gantry_light_mats[i]
		if lm == null: continue
		if i < count_lit:
			lm.albedo_color = Color(1.0, 0.14, 0.08)
			lm.emission = Color(1.0, 0.14, 0.06)
			lm.emission_energy_multiplier = 3.6
		else:
			lm.albedo_color = Color(0.18, 0.06, 0.06)
			lm.emission_energy_multiplier = 0.08


func _set_gantry_lights_green() -> void:
	for lm in gantry_light_mats:
		if lm == null: continue
		lm.albedo_color = Color(0.14, 1.0, 0.42)
		lm.emission = Color(0.12, 1.0, 0.38)
		lm.emission_energy_multiplier = 3.8


func _step_physics(delta: float, gas: float, brake: float, steer_in: float, _legacy_hb: bool = false) -> void:
	# TRUE FREE 3D HEADING & MOMENTUM PHYSICS — the car NEVER turns on its own around corners!
	# Steering wheel controls real heading yaw rate; track spline is ONLY used for road surface height,
	# guardrails, lap checkpoints, and race standings!
	if cur_car_stats.is_empty():
		_refresh_car_stats()
	var is_awd := bool(cur_car_stats["is_awd"])
	var max_spd := float(cur_car_stats["max_spd"]) * (1.22 if nitro_active else 1.0)
	var base_accel := float(cur_car_stats["accel"]) * (1.36 if nitro_active else 1.0)
	var drag_k := (base_accel * 0.42) / (max_spd * max_spd)
	var num_gears := int(cur_car_stats["gears"])
	var shift_dur := float(cur_car_stats["shift_dur"])
	var max_slip_rad := float(cur_car_stats["max_slip_rad"])
	var grip_limit := float(cur_car_stats["grip"])
	var brake_power := float(cur_car_stats["brake"])
	var roll_scale := float(cur_car_stats["roll_scale"])
	var max_lat := ROAD_WIDTH * 0.5 - 1.15  # 6.85m usable half-width inside curb & guardrail!

	# 1. Humanly-playable progressive steering curve (precise near center, full bite at lock!)
	var spd_abs := absf(car_speed)
	var shaped_steer := signf(steer_in) * pow(absf(steer_in), 1.12)
	var steer_rate := 10.5 if absf(shaped_steer) > 0.03 else 12.0
	car_steer_angle = lerpf(car_steer_angle, shaped_steer, clampf(delta * steer_rate, 0.0, 1.0))

	# 2. Automatic transmission & engine torque curve w/ brief upshift torque cut + exhaust backfire pop!
	var target_gear := clampi(int((spd_abs / maxf(1.0, max_spd)) * float(num_gears)) + 1, 1, num_gears)
	if car_speed > 2.0 and target_gear > car_gear:
		car_gear = target_gear
		car_shift_timer = shift_dur
		_backfire_t = 0.14
		if race_audio and not demo_physics_mode:
			race_audio.call("trigger_shift_pop")
	elif target_gear < car_gear:
		car_gear = target_gear
	if car_shift_timer > 0.0:
		car_shift_timer = maxf(0.0, car_shift_timer - delta)
	if _backfire_t > 0.0:
		_backfire_t = maxf(0.0, _backfire_t - delta)

	# 3. Decompose real world velocity into car-local forward & lateral components
	var fwd := Vector3(-sin(car_heading), 0.0, -cos(car_heading))
	var rt := Vector3(cos(car_heading), 0.0, -sin(car_heading))
	var v_fwd := car_vel.dot(fwd)
	var v_lat := car_vel.dot(rt)
	var v_abs := absf(v_fwd)

	# 4. Longitudinal acceleration, hydraulic brakes, aero drag & engine braking
	var spd_ratio := clampf(v_abs / max_spd, 0.0, 1.05)
	var gear_torque := lerpf(1.12, 0.44, clampf(float(car_gear - 1) / float(maxi(1, num_gears - 1)), 0.0, 1.0))
	if car_shift_timer > 0.0:
		gear_torque *= 0.18
	var drive_acc := gas * base_accel * gear_torque * (1.0 - 0.18 * spd_ratio)
	var aero_drag := drag_k * v_fwd * v_abs
	var rolling_res := 0.85 * signf(v_fwd) if v_abs > 0.2 else 0.0
	var engine_brake := 2.4 * signf(v_fwd) if (gas < 0.05 and brake < 0.05 and v_abs > 0.4) else 0.0

	if brake > 0.02:
		if v_fwd > 1.2:
			v_fwd = maxf(0.0, v_fwd - (brake * (brake_power + 0.08 * v_abs) + aero_drag) * delta)
		else:
			v_fwd = maxf(-12.5, v_fwd - brake * 8.5 * delta)
	elif gas > 0.02:
		v_fwd = clampf(v_fwd + (drive_acc - aero_drag - rolling_res) * delta, -12.5, max_spd)
	else:
		v_fwd = move_toward(v_fwd, 0.0, (absf(aero_drag) + absf(rolling_res) + absf(engine_brake)) * delta)

	# 5. TRUE manual heading yaw rate (0.0 if you don't turn the steering wheel!)
	var speed_turn_gain := lerpf(1.62, 0.88, clampf(v_abs / max_spd, 0.0, 1.0))
	var low_spd_ramp := clampf(v_abs / 4.5, 0.0, 1.0)
	var dir_sign := 1.0 if v_fwd >= -0.05 else -1.0
	car_yaw_rate = car_steer_angle * speed_turn_gain * low_spd_ramp * dir_sign
	car_heading -= car_yaw_rate * delta

	# Recompute basis after manual heading change so lateral tire grip acts naturally!
	fwd = Vector3(-sin(car_heading), 0.0, -cos(car_heading))
	rt = Vector3(cos(car_heading), 0.0, -sin(car_heading))

	# Lateral tire grip (tight planted grip normally, controllable slide under hard cornering/trail-braking!)
	var rear_unload := brake * 0.36 + (gas * (0.10 if is_awd else 0.30) * absf(car_steer_angle))
	var lat_grip_rate := clampf((grip_limit * 1.15) * maxf(0.42, 1.0 - rear_unload), 3.0, 10.5)
	var prev_v_lat := car_vel.dot(rt)
	v_lat = move_toward(prev_v_lat, 0.0, lat_grip_rate * maxf(1.0, absf(prev_v_lat) * 0.38) * delta)
	car_vel = fwd * v_fwd + rt * v_lat
	car_speed = v_fwd
	car_vel_lat = v_lat

	# Natural slip & visual body lean
	var slip_rad := atan2(v_lat, maxf(4.0, absf(v_fwd)))
	car_drift_angle = lerpf(car_drift_angle, clampf(-slip_rad * 0.55, -max_slip_rad, max_slip_rad), clampf(delta * 8.0, 0.0, 1.0))
	var raw_slip := clampf(absf(slip_rad) / maxf(0.18, max_slip_rad), 0.0, 1.0) * clampf(absf(v_fwd) / 14.0, 0.0, 1.0)
	car_slip = lerpf(car_slip, raw_slip, clampf(delta * 8.5, 0.0, 1.0))

	var spd_fac := clampf(absf(v_fwd) / 16.0, 0.0, 1.0)
	var target_pitch := clampf((gas * 0.020 * (1.0 - 0.5 * spd_ratio) - brake * 0.032) * (0.4 + 0.6 * spd_fac) * roll_scale, -0.042, 0.028)
	var target_roll := clampf((car_yaw_rate * clampf(absf(v_fwd) * 0.04, 0.0, 1.0) * 0.055) * roll_scale, -0.095, 0.095)
	car_body_pitch = lerpf(car_body_pitch, target_pitch, clampf(delta * 7.8, 0.0, 1.0))
	car_body_roll = lerpf(car_body_roll, target_roll, clampf(delta * 8.2, 0.0, 1.0))

	# Wheel spin + front steering animation
	car_wheel_spin -= (car_speed / 0.340) * delta
	var front_steer_rad := -car_steer_angle * deg_to_rad(30.0)
	for wk in car_wheel_nodes.keys():
		var wn: Node3D = car_wheel_nodes[wk]
		if not is_instance_valid(wn): continue
		var sy := front_steer_rad if (wk == "FL" or wk == "FR") else 0.0
		wn.basis = Basis(Vector3.UP, sy) * Basis(Vector3.RIGHT, car_wheel_spin)

	if car_vel.length_squared() > 0.0025 or absf(car_yaw_rate) > 0.001:
		var prev_s := car_s
		car_pos_world.x += car_vel.x * delta
		car_pos_world.z += car_vel.z * delta

		# Project new world position onto spline strictly for boundaries, elevation, checkpoints & race rank!
		var proj := _project_to_track(car_pos_world, prev_s)
		car_s = proj.x
		car_lat = proj.y

		# Physical guardrail / stone curb wall deflection (NEVER teleports car to turn corners!)
		if _wall_hit_cd > 0.0:
			_wall_hit_cd = maxf(0.0, _wall_hit_cd - delta)
		if absf(car_lat) > max_lat:
			var side := signf(car_lat)
			var tc := track_center(car_s)
			var tr := track_right(car_s)
			var tf := track_tangent(car_s)
			var clamped_pos := tc + tr * (side * max_lat)
			car_pos_world.x = clamped_pos.x
			car_pos_world.z = clamped_pos.z
			car_lat = side * max_lat
			var vn := car_vel.dot(tr) * side
			if vn > 0.0:
				car_vel -= tr * (side * vn * 1.25)
				car_vel *= clampf(1.0 - minf(0.35, vn * 0.025), 0.65, 0.98)
				car_speed = car_vel.dot(fwd)
				if _wall_hit_cd <= 0.0 and vn > 3.0:
					_wall_hits += 1; _wall_hit_cd = 0.75
					_cam_shake = maxf(_cam_shake, clampf(vn * 0.045, 0.14, 0.42))
					if drift_fx:
						drift_fx.call("emit_sparks", car_pos_world + tr * (side * 0.95) + Vector3.UP * 0.42, -fwd)
					if race_audio:
						race_audio.call("trigger_impact", clampf(vn * 0.08, 0.35, 1.0))

		if ai_mgr != null and ai_mgr.active:
			var push: Vector2 = ai_mgr.soft_collide_player(car_s, car_lat, total_len)
			if push.length_squared() > 0.0001:
				var tr := track_right(car_s)
				car_pos_world += tr * push.y
				car_lat = clampf(car_lat + push.y, -max_lat, max_lat)
				car_vel *= 0.96
				car_speed = car_vel.dot(fwd)
				if _wall_hit_cd <= 0.0:
					_wall_hits += 1; _wall_hit_cd = 0.65
					_cam_shake = maxf(_cam_shake, 0.24)
					if drift_fx:
						drift_fx.call("emit_sparks", car_pos_world - tr * signf(push.y) * 0.95 + Vector3.UP * 0.45, -fwd)
					if race_audio:
						race_audio.call("trigger_impact", 0.68)

		_apply_car_world_transform()
		_update_road_car_uniforms()

		# Live Drift / Slide skill CR coin combo!
		if not demo_physics_mode and gt_profile != null and not race_finished:
			if car_slip > 0.30 and absf(car_speed) > 14.0:
				_drift_combo_pts += car_slip * absf(car_speed) * delta * 3.2
				_drift_idle_t = 0.0
			elif _drift_combo_pts > 0.0:
				_drift_idle_t += delta
				if _drift_idle_t >= 0.75:
					var bonus_cr := clampi(int(round(_drift_combo_pts / 10.0) * 10.0), 0, 1200)
					if bonus_cr >= 50:
						gt_profile.add_credits(bonus_cr, true)
						_race_drift_cr += bonus_cr
						if hud:
							hud.call("set_credits", gt_profile.credits)
							hud.call("show_reward", "+%s  DRIFT BONUS!" % GTDatabase.fmt_cr(bonus_cr), Color(1.0, 0.72, 0.28))
					_drift_combo_pts = 0.0; _drift_idle_t = 0.0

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
			drift_fx.call("update_wheels", wl, wr, road_u, car_vel, car_slip, car_speed, absf(car_lat) > (max_lat - 0.65))

		# 4-sector anti-cheat checkpoint progression + Gran Turismo CR Coin Payouts!
		var frac := car_s / total_len
		if next_sector == 1 and frac > 0.25 and frac < 0.45: next_sector = 2
		elif next_sector == 2 and frac > 0.50 and frac < 0.70: next_sector = 3
		elif next_sector == 3 and frac > 0.75 and frac < 0.95: next_sector = 4
		elif next_sector == 4 and prev_s > total_len * 0.85 and car_s < total_len * 0.15:
			var finished_lap_t := lap_timer
			if race_best_lap <= 0.0 or finished_lap_t < race_best_lap:
				race_best_lap = finished_lap_t
			var is_new_pb := false
			if not demo_physics_mode and gt_profile != null:
				is_new_pb = gt_profile.record_lap(active_car, finished_lap_t)
				if is_new_pb or best_lap <= 0.0 or finished_lap_t < best_lap:
					best_lap = finished_lap_t
			elif best_lap <= 0.0 or finished_lap_t < best_lap:
				best_lap = finished_lap_t
			lap_timer = 0.0; next_sector = 1; cur_lap += 1

			if not demo_physics_mode and gt_profile != null:
				if race_mode != "freeroam" and cur_lap > race_total_laps:
					race_finished = true; cur_lap = race_total_laps
					var place := int(last_race_info.get("player_pos", 1))
					gt_profile.record_race_result(place, race_total_time, race_total_laps)
					var pos_table: Array = GTDatabase.POSITION_CR_3 if race_total_laps >= 3 else GTDatabase.POSITION_CR_1
					var xp_table: Array = GTDatabase.POSITION_XP_3 if race_total_laps >= 3 else GTDatabase.POSITION_XP_1
					var pos_cr := int(pos_table[clampi(place - 1, 0, pos_table.size() - 1)])
					var xp_earned := int(xp_table[clampi(place - 1, 0, xp_table.size() - 1)])
					var pb_cr := GTDatabase.BEST_LAP_BONUS_CR if is_new_pb else 0
					var clean_cr := (4000 if race_total_laps >= 3 else 1500) if _wall_hits <= 2 else 0
					var payout_cr := pos_cr + pb_cr + clean_cr
					gt_profile.add_credits(payout_cr, false)
					var leveled_up := gt_profile.add_xp(xp_earned)
					var bd: Array = [["%s Place Finish" % GTDatabase.ordinal(place), pos_cr]]
					if pb_cr > 0: bd.append(["New Best Lap Bonus", pb_cr])
					if clean_cr > 0: bd.append(["Clean Driving Bonus", clean_cr])
					if _race_drift_cr > 0: bd.append(["Drift Skill Earned (Live)", _race_drift_cr])
					if hud: hud.call("set_credits", gt_profile.credits)
					if gt_menu:
						gt_menu.call("show_results", {
							"mode": race_mode,
							"place": place,
							"xp_earned": xp_earned,
							"leveled_up": leveled_up,
							"standings": last_race_info.get("standings", []),
							"breakdown": bd,
							"total_cr": payout_cr + _race_drift_cr,
						})
				else:
					var lap_cr := GTDatabase.LAP_COMPLETE_CR + (GTDatabase.BEST_LAP_BONUS_CR if is_new_pb else 0)
					gt_profile.add_credits(lap_cr, false)
					if hud:
						hud.call("set_credits", gt_profile.credits)
						var tag := "NEW BEST LAP!" if is_new_pb else ("LAP %d COMPLETE!" % (cur_lap - 1))
						hud.call("show_reward", "+%s  %s" % [GTDatabase.fmt_cr(lap_cr), tag], Color(0.42, 1.0, 0.72) if is_new_pb else Color(1.0, 0.88, 0.34))


func _process(delta: float) -> void:
	if demo_physics_mode: return
	if gt_menu_open:
		_update_showroom_cam(delta)
		_update_planar_mirror()
		return
	var dt := minf(delta, 0.05)
	if touch_controls:
		auto_gas_enabled = bool(touch_controls.get("auto_gas_enabled"))

	var kb_gas := 1.0 if Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W) else 0.0
	var kb_brake := 1.0 if Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S) else 0.0
	var kb_steer := (1.0 if Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A) else 0.0)
	var kb_nitro := Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_N)

	var tc_gas := float(touch_controls.get("gas_value")) if touch_controls and touch_controls.visible else 0.0
	var tc_brake := float(touch_controls.get("brake_value")) if touch_controls and touch_controls.visible else 0.0
	var tc_steer := float(touch_controls.get("steer_value")) if touch_controls and touch_controls.visible else 0.0
	var tc_nitro := bool(touch_controls.get("nitro_pressed")) if touch_controls and touch_controls.visible else false

	var brake := maxf(kb_brake, tc_brake)
	var raw_gas := maxf(kb_gas, tc_gas)
	var gas := 0.0 if brake > 0.06 else (1.0 if auto_gas_enabled else raw_gas)
	var steer_in := clampf(kb_steer + tc_steer, -1.0, 1.0)
	var want_nitro := (kb_nitro or tc_nitro or demo_nitro_lock) and brake < 0.06 and not race_finished

	# Cooldown timers for Asphalt 8 stunt callouts
	_near_miss_cd = maxf(0.0, _near_miss_cd - dt)
	_draft_stunt_cd = maxf(0.0, _draft_stunt_cd - dt)
	_speed_demon_cd = maxf(0.0, _speed_demon_cd - dt)
	_nitro_stunt_cd = maxf(0.0, _nitro_stunt_cd - dt)

	# 3-2-1-GO! Start Lights Countdown synced with StartFinishGantry!
	var held_on_grid := false
	if countdown_stage > 0:
		held_on_grid = true
		countdown_timer -= dt
		var new_stage := 3 if countdown_timer > 1.7 else (2 if countdown_timer > 0.85 else (1 if countdown_timer > 0.0 else 0))
		if new_stage != countdown_stage:
			countdown_stage = new_stage
			if countdown_stage > 0:
				# Authentic F1 start sequence counts UP: 1 -> 3 -> 5 red lights -> ALL GREEN!
				_update_gantry_lights((4 - countdown_stage) * 2 - 1)
				if hud: hud.call("set_countdown", str(countdown_stage), Color(1.0, 0.24 if countdown_stage == 3 else 0.72, 0.16))
				if race_audio: race_audio.call("trigger_beep", 520.0 + float(3 - countdown_stage) * 140.0, 0.72)
			else:
				_set_gantry_lights_green()
				if hud: hud.call("set_countdown", "GO!", Color(0.24, 1.0, 0.56))
				if race_audio: race_audio.call("trigger_beep", 1040.0, 0.90)
				# Perfect Launch boost if holding throttle as GO! flashes!
				if gas > 0.5:
					nitro_charge = minf(1.0, nitro_charge + 0.28)
					car_speed = maxf(car_speed, 16.0)
					var lf := Vector3(-sin(car_heading), 0.0, -cos(car_heading))
					car_vel = lf * car_speed
					_cam_shake = maxf(_cam_shake, 0.18)
					if hud: hud.call("show_stunt", "⚡ PERFECT LAUNCH!", Color(0.28, 1.0, 0.68))
				countdown_timer = 0.75
	elif countdown_stage == 0:
		countdown_timer -= dt
		if countdown_timer <= 0.0:
			countdown_stage = -1
			if hud: hud.call("set_countdown", "")

	# Asphalt 8 Nitro Boost logic (charges from speed, drifts, slipstream, overtakes & near misses!)
	if not held_on_grid and not race_finished:
		if want_nitro and (nitro_active or nitro_charge >= 0.22) and absf(car_speed) > 2.0:
			if not nitro_active and _nitro_stunt_cd <= 0.0:
				_nitro_stunt_cd = 1.6
				_cam_shake = maxf(_cam_shake, 0.16)
				if hud: hud.call("show_stunt", "⚡ NITRO BOOST!", Color(0.24, 0.92, 1.0))
			nitro_active = true
			nitro_charge = maxf(0.0, nitro_charge - dt * 0.28)
			if nitro_charge <= 0.01:
				nitro_active = false
		else:
			nitro_active = false
			if car_speed > 38.0:
				nitro_charge = minf(1.0, nitro_charge + dt * 0.032)
			if car_slip > 0.28 and absf(car_speed) > 14.0:
				nitro_charge = minf(1.0, nitro_charge + dt * 0.24 * car_slip)
	else:
		nitro_active = false
	nitro_norm = lerpf(nitro_norm, 1.0 if nitro_active else 0.0, clampf(dt * 12.0, 0.0, 1.0))

	if not race_finished and not held_on_grid:
		lap_timer += dt
		race_total_time += dt
	if held_on_grid:
		# Pin car solidly at its grid slot during 3-2-1 countdown (NEVER pass brake=1.0 into reverse gear!)
		car_vel = Vector3.ZERO
		car_speed = 0.0
		car_vel_lat = 0.0
		car_yaw_rate = 0.0
		car_steer_angle = 0.0
		car_gear = 1
		var rev_squat := clampf(gas * 0.014, 0.0, 0.018)
		car_body_pitch = lerpf(car_body_pitch, rev_squat, clampf(dt * 8.0, 0.0, 1.0))
		car_body_roll = lerpf(car_body_roll, 0.0, clampf(dt * 8.0, 0.0, 1.0))
		_apply_car_world_transform()
	else:
		_step_physics(dt, 1.0 if nitro_active else gas, brake, steer_in, false)

	if ai_mgr != null and ai_mgr.active:
		var prog := float(cur_lap - 1) * total_len + car_s
		last_race_info = ai_mgr.step(dt, prog, car_s, car_lat, race_total_time, total_len, race_total_laps, race_finished or held_on_grid)
		if not held_on_grid and not race_finished:
			var cur_pos := int(last_race_info["player_pos"])
			if cur_pos < _last_player_pos and race_total_time > 1.8:
				nitro_charge = minf(1.0, nitro_charge + 0.22)
				if gt_profile: gt_profile.add_credits(500, true)
				if hud:
					hud.call("set_credits", gt_profile.credits if gt_profile else 0)
					hud.call("show_stunt", "OVERTAKE!  P%d  +500 CR" % cur_pos, Color(1.0, 0.86, 0.24))
				if race_audio: race_audio.call("trigger_beep", 940.0, 0.55)
			_last_player_pos = cur_pos

			var stunts: Dictionary = ai_mgr.call("check_stunts", car_s, car_lat, car_speed, total_len)
			if bool(stunts["drafting"]):
				nitro_charge = minf(1.0, nitro_charge + dt * 0.26)
				if _draft_stunt_cd <= 0.0:
					_draft_stunt_cd = 2.8
					if hud: hud.call("show_stunt", "SLIPSTREAM!", Color(0.42, 0.94, 1.0))
			if bool(stunts["near_miss"]) and _near_miss_cd <= 0.0:
				_near_miss_cd = 2.4
				nitro_charge = minf(1.0, nitro_charge + 0.26)
				if gt_profile: gt_profile.add_credits(400, true)
				if hud:
					hud.call("set_credits", gt_profile.credits if gt_profile else 0)
					hud.call("show_stunt", "NEAR MISS!  +400 CR", Color(1.0, 0.62, 0.24))
				if race_audio: race_audio.call("trigger_beep", 1180.0, 0.52)
			if car_speed * 3.6 > 245.0 and _speed_demon_cd <= 0.0:
				_speed_demon_cd = 8.0
				if gt_profile: gt_profile.add_credits(300, true)
				if hud:
					hud.call("set_credits", gt_profile.credits if gt_profile else 0)
					hud.call("show_stunt", "SPEED DEMON!  +300 CR", Color(0.32, 1.0, 0.78))
	else:
		last_race_info = {"player_pos": 1, "total_racers": 1, "positions_2d": [], "standings": []}

	# Volumetric shader-driven plasma Nitro exhaust flames (base LOCKED at tailpipe Z=0!) + upshift backfire!
	if _nitro_flame_root != null:
		var show_fl := nitro_active or _backfire_t > 0.0
		_nitro_flame_root.visible = show_fl
		if show_fl:
			var t_fl := Time.get_ticks_msec() * 0.045
			var bf := clampf(_backfire_t / 0.14, 0.0, 1.0) if not nitro_active else 0.0
			if _nitro_flame_mat:
				_nitro_flame_mat.set_shader_parameter("intensity", 1.25 if nitro_active else (0.95 * bf + 0.15))
				_nitro_flame_mat.set_shader_parameter("backfire", bf)
			if _nitro_halo_mat:
				var h_col := Color(0.55, 0.92, 1.0, 0.92) if nitro_active else Color(1.0, 0.62, 0.22, 0.85 * bf)
				_nitro_halo_mat.albedo_color = h_col
			for pi in range(_nitro_plumes.size()):
				var pm := _nitro_plumes[pi]
				var ph := sin(t_fl * (1.7 + float(pi) * 0.25)) * 0.24
				var len_z := (2.15 if nitro_active else (0.58 * bf + 0.22)) + ph
				var xy_sc := 1.32 if nitro_active else 0.84
				pm.scale = Vector3(xy_sc, xy_sc, maxf(0.15, len_z))
			for hi in range(_nitro_halos.size()):
				var hs := (1.05 if nitro_active else (0.80 * bf + 0.20)) + sin(t_fl * 2.3 + float(hi)) * 0.12
				_nitro_halos[hi].scale = Vector3(hs, hs, 1.0)

	# Keep asphalt cyan Nitro bounce uniform live even during straightaway / zero-delta frames
	if road_mat != null:
		road_mat.set_shader_parameter("nitro_active", nitro_norm)

	_update_planar_mirror()

	# Silky Asphalt 8 Dynamic Chase Camera: FOV warp + corner lean + speed pullback + micro-shake!
	_cam_shake = move_toward(_cam_shake, 0.0, dt * 1.15)
	_on_curb_rumble = 1.0 if (absf(car_lat) > ROAD_WIDTH * 0.5 - 1.55 and absf(car_speed) > 10.0) else 0.0
	if active_cam_idx == 0 and cameras.size() > 0:
		var base_fov := clampf(gt_profile.camera_fov + (float(CAM_CONFIGS[0]["fov"]) - 45.0), 48.0, 74.0) if gt_profile != null else 60.0
		var spd_n := clampf(absf(car_speed) / 76.0, 0.0, 1.2)
		var target_fov := base_fov + spd_n * 9.5 + nitro_norm * 14.0
		cameras[0].fov = lerpf(cameras[0].fov, target_fov, clampf(dt * 5.8, 0.0, 1.0))
		var base_p: Vector3 = CAM_CONFIGS[0]["local_pos"]
		_cam_sway = lerpf(_cam_sway, car_steer_angle * 0.62 * clampf(absf(car_speed) / 36.0, 0.0, 1.0), clampf(dt * 6.0, 0.0, 1.0))
		_cam_pull = lerpf(_cam_pull, clampf(spd_n * 0.45, 0.0, 0.65) + nitro_norm * 0.45, clampf(dt * 5.0, 0.0, 1.0))
		var shk := _cam_shake + nitro_norm * 0.042 + _on_curb_rumble * 0.032
		var off_x := _cam_sway + (sin(Time.get_ticks_msec() * 0.08) * shk * 0.22)
		var off_y := -nitro_norm * 0.12 + (cos(Time.get_ticks_msec() * 0.11) * shk * 0.18)
		cameras[0].position = base_p + Vector3(off_x, off_y, _cam_pull)
		if post_mat != null and post_rect != null:
			var sn := smoothstep_val(0.32, 0.96, spd_n)
			var show_fx := (sn > 0.06 or nitro_norm > 0.04)
			post_rect.visible = show_fx
			if show_fx:
				post_mat.set_shader_parameter("speed_norm", sn)
				post_mat.set_shader_parameter("nitro_norm", nitro_norm)
	elif post_mat != null and post_rect != null:
		post_rect.visible = (nitro_norm > 0.04)
		if post_rect.visible:
			post_mat.set_shader_parameter("speed_norm", 0.0)
			post_mat.set_shader_parameter("nitro_norm", nitro_norm * 0.5)

	# RPM shift-light calculation & procedural engine audio telemetry
	var max_s := float(cur_car_stats.get("max_spd", 73.0))
	var n_gears := int(cur_car_stats.get("gears", 7))
	var g_span := 1.0 / maxf(1.0, float(n_gears))
	var s_rat := absf(car_speed) / maxf(1.0, max_s)
	var rpm_01 := clampf((s_rat - float(maxi(0, car_gear - 1)) * g_span * 0.85) / maxf(0.12, g_span * 1.15), 0.05, 1.0)
	if absf(car_speed) < 2.0:
		rpm_01 = 0.12 + gas * (0.72 if held_on_grid else 0.35)
	if race_audio:
		race_audio.call("set_telemetry", s_rat, car_gear, n_gears, gas, car_slip, nitro_norm, dt)

	if touch_controls and touch_controls.visible:
		touch_controls.call("set_visual_feedback", car_steer_angle, gas, brake, false, dt)
		touch_controls.call("set_nitro_feedback", nitro_charge, nitro_active)
	if hud:
		var b := car_root.global_transform.basis
		var shown_tot := cur_lap if race_mode == "freeroam" else race_total_laps
		hud.call("set_race_position", int(last_race_info["player_pos"]), int(last_race_info["total_racers"]), last_race_info["positions_2d"])
		hud.call("set_nitro_state", nitro_charge, nitro_active, rpm_01)
		hud.call("update_state", cur_lap, shown_tot, lap_timer, best_lap, car_speed, car_root.global_position, -b.z.normalized(), race_finished, _car_label(), car_slip > 0.34, auto_gas_enabled, car_gear)
