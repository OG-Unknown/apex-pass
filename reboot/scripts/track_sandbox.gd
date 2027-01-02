extends Node3D

## Pass 07 — Asphalt 8 Reference-Matched 3D Tunnel Kit, Suspension Bridge,
## Pure Sunlit Sky, Smooth PBR 3D Mountains & Dense 3D Corridor (BOTH Sides!)
## Road dual-scale PBR, Garage, cars, controls & audio strictly untouched.

const ROAD_WIDTH := 16.0
const SAMPLE_N := 360
const CURB_W := 1.05
const RAIL_OFFSET := 1.95
const TUNNEL_START_S := 455.0
const TUNNEL_BAY_COUNT := 11
const TUNNEL_BAY_LEN := 14.0
const TUNNEL_END_S := TUNNEL_START_S + float(TUNNEL_BAY_COUNT) * TUNNEL_BAY_LEN # 609.0m
const BRIDGE_START_S := 1040.0
const BRIDGE_END_S := 1240.0
const TOTAL_LAPS := 2

enum RaceState { COUNTDOWN, RACING, FINISHED }

@onready var player_car: Node3D = $PlayerCar
@onready var chase_cam: Camera3D = $ChaseCamera
@onready var hud: CanvasLayer = $SandboxHUD
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunLight

var _pts: Array[Vector3] = []
var _tan: Array[Vector3] = []
var _right: Array[Vector3] = []
var _up: Array[Vector3] = []
var _s_dist: Array[float] = []
var _curv: Array[float] = []
var _total_len := 1900.0
var _controls: CanvasLayer = null
var _road_mat: ShaderMaterial = null
var _canyon_mat: StandardMaterial3D = null
var _rock_items: Array = []
var _conc_items: Array = []
var _steel_items: Array = []
var _wood_bark_st: SurfaceTool = null
var _chev_mat: StandardMaterial3D = null
var _exit_bloom_mat: StandardMaterial3D = null
var _cam_mode := 0
var _cam_look_lat := 0.0
var _cam_bank := 0.0
var _cam_back_cur := 4.85
var _cam_up_cur := 1.54
var _cam_init := false
var _shake_t := 0.0
var _pulse_t := 0.0
var _tun_blend := 0.0
var _tun_culled := false
var _tun_far_culled := false
var _br_far_culled := false
var _sf_far_culled := false
var _on_br_culled := false
var _outdoor_cull_nodes: Array[Node3D] = []
var _tunnel_far_nodes: Array[Node3D] = []
var _bridge_nodes: Array[Node3D] = []
var _start_nodes: Array[Node3D] = []
var _non_bridge_nodes: Array[Node3D] = []
var _base_amb := 0.55
var _base_sun := 2.15
var _base_exp := 1.02

# Pass 10: AI Rivals, Race Loop, Nitro Pickups & FX
var ai_racers: Array[Node3D] = []
var all_racers: Array[Node3D] = []
var race_state: int = RaceState.COUNTDOWN
var skip_countdown := false
var paused := false
var race_time := 0.0
var lap_start_time := 0.0
var best_lap_time := 0.0
var _last_player_lap := 0
var _last_player_pos := 5
var _countdown_t := 0.0
var _last_cd_step := -1
var _go_banner_done := false
var _last_drift_bank_serial := 0
var _bump_nudge := 0.0
var _bump_nudge_tgt := 0.0
var _contact_sides: Dictionary = {}
var _cam_yaw_blend := 0.0
var _victory_cam_t := 0.0
var _gantry_pod_mats: Array[StandardMaterial3D] = []
var _pickup_shell_mm: MultiMeshInstance3D = null
var _pickup_core_mm: MultiMeshInstance3D = null
var _pickups: Array[Dictionary] = []
var _spark_mm: MultiMeshInstance3D = null
var _spark_life := 0.0
var _spark_pos := Vector3.ZERO
var _shared_cone_mesh: ArrayMesh = null
var _shared_nitro_shader: Shader = null


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if GameState.vsync_enabled else DisplayServer.VSYNC_DISABLED
	)
	_build_spline()
	_build_track_and_terrain()
	_build_smooth_mountains()
	_build_desert_canyon_corridor()
	_build_start_gantry()
	_build_grandstand_and_pitwall()
	_build_signature_tunnel()
	_build_suspension_bridge()
	_build_barriers_and_guidance()
	_build_boulders_chunked()
	_build_desert_scrub_chunked()
	_build_joshua_trees_chunked()
	_commit_shared_batches()
	_build_nitro_pickups()
	_build_bump_sparks()
	_collect_outdoor_cull_nodes()

	var mc_script := load("res://scripts/mobile_controls.gd") as Script
	if mc_script != null:
		_controls = mc_script.new()
		_controls.name = "MobileControls"
		add_child(_controls)
		_controls.call("set_auto_gas", GameState.auto_gas_default)
		_controls.call("set_control_mode", GameState.control_mode)
		# Desktop keeps the gorgeous road 100% unobstructed by default; TOUCH UI toggle turns wheel/pedals on!
		_controls.visible = OS.has_feature("mobile")
		_controls.connect("auto_gas_toggled", func(on: bool):
			GameState.auto_gas_default = on
		)

	if hud != null:
		hud.connect("garage_requested", _go_back_to_garage)
		hud.connect("camera_toggle_requested", _toggle_camera)
		hud.connect("pause_toggle_requested", _toggle_pause)
		hud.connect("restart_requested", _restart_race)
		hud.connect("touch_ui_toggled", func(show_touch: bool):
			if _controls != null: _controls.visible = show_touch
		)

	if world_env != null and world_env.environment != null:
		_base_amb = world_env.environment.ambient_light_energy
		_base_exp = world_env.environment.tonemap_exposure
	if sun_light != null:
		_base_sun = sun_light.light_energy
	if player_car != null:
		player_car.call("setup", self, _controls)
	_spawn_ai_rivals()
	_setup_starting_grid()
	_snap_camera()


func _build_spline() -> void:
	var ctrl: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 1.0, -240.0),
		Vector3(120.0, 4.5, -420.0),
		Vector3(310.0, 6.0, -370.0),
		Vector3(390.0, 2.5, -180.0),
		Vector3(265.0, -1.5, -20.0),
		Vector3(345.0, 1.8, 175.0),
		Vector3(240.0, 3.2, 345.0),
		Vector3(45.0, 0.4, 305.0),
		Vector3(-22.0, -0.5, 160.0),
	]
	var nc := ctrl.size()
	_pts.clear(); _tan.clear(); _right.clear(); _up.clear(); _s_dist.clear(); _curv.clear()
	var acc := 0.0
	for i in range(SAMPLE_N):
		var u := (float(i) / float(SAMPLE_N)) * float(nc)
		var seg: int = int(floor(u)) % nc
		var t: float = u - floor(u)
		var p0 := ctrl[(seg - 1 + nc) % nc]
		var p1 := ctrl[seg]
		var p2 := ctrl[(seg + 1) % nc]
		var p3 := ctrl[(seg + 2) % nc]
		var t2: float = t * t
		var t3: float = t2 * t
		var pt: Vector3 = 0.5 * (
			(2.0 * p1) +
			(-p0 + p2) * t +
			(2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 +
			(-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
		)
		if i > 0:
			acc += pt.distance_to(_pts[i - 1])
		_pts.append(pt)
		_s_dist.append(acc)
	_total_len = acc + _pts[0].distance_to(_pts[SAMPLE_N - 1])

	for i in range(SAMPLE_N):
		var p_prev := _pts[(i - 1 + SAMPLE_N) % SAMPLE_N]
		var p_next := _pts[(i + 1) % SAMPLE_N]
		var f := (p_next - p_prev).normalized()
		var rt := f.cross(Vector3.UP).normalized()
		var up := rt.cross(f).normalized()
		_tan.append(f); _right.append(rt); _up.append(up)

	for i in range(SAMPLE_N):
		var f0 := _tan[(i - 2 + SAMPLE_N) % SAMPLE_N]
		var f1 := _tan[(i + 2) % SAMPLE_N]
		var cross_y := f0.cross(f1).y
		var ds := maxf(1.0, (_pts[(i + 2) % SAMPLE_N].distance_to(_pts[(i - 2 + SAMPLE_N) % SAMPLE_N])))
		_curv.append(cross_y / ds)


func get_length() -> float:
	return _total_len


func _lookup(s: float) -> Vector2:
	var sw := fmod(s, _total_len)
	if sw < 0.0: sw += _total_len
	var lo := 0; var hi := SAMPLE_N - 1
	while lo < hi:
		var mid := (lo + hi + 1) >> 1
		if _s_dist[mid] <= sw: lo = mid
		else: hi = mid - 1
	var s0 := _s_dist[lo]
	var s1 := _s_dist[(lo + 1) % SAMPLE_N] if lo < SAMPLE_N - 1 else _total_len
	var t := clampf((sw - s0) / maxf(0.001, s1 - s0), 0.0, 1.0)
	return Vector2(lo, t)


func sample_center(s: float) -> Vector3:
	var lk := _lookup(s); var i0 := int(lk.x); var i1 := (i0 + 1) % SAMPLE_N
	return _pts[i0].lerp(_pts[i1], lk.y)


func sample_tangent(s: float) -> Vector3:
	var lk := _lookup(s); var i0 := int(lk.x); var i1 := (i0 + 1) % SAMPLE_N
	return _tan[i0].lerp(_tan[i1], lk.y).normalized()


func sample_right(s: float) -> Vector3:
	var lk := _lookup(s); var i0 := int(lk.x); var i1 := (i0 + 1) % SAMPLE_N
	return _right[i0].lerp(_right[i1], lk.y).normalized()


func sample_up(s: float) -> Vector3:
	var lk := _lookup(s); var i0 := int(lk.x); var i1 := (i0 + 1) % SAMPLE_N
	return _up[i0].lerp(_up[i1], lk.y).normalized()


func sample_curvature(s: float) -> float:
	var lk := _lookup(s); var i0 := int(lk.x); var i1 := (i0 + 1) % SAMPLE_N
	return lerpf(_curv[i0], _curv[i1], lk.y)


func _add_quad_col_uv(st: SurfaceTool, v0: Vector3, v1: Vector3, v2: Vector3, v3: Vector3, n: Vector3, c: Color, u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2) -> void:
	st.set_color(c); st.set_normal(n); st.set_uv(u0); st.add_vertex(v0)
	st.set_color(c); st.set_normal(n); st.set_uv(u1); st.add_vertex(v1)
	st.set_color(c); st.set_normal(n); st.set_uv(u2); st.add_vertex(v2)
	st.set_color(c); st.set_normal(n); st.set_uv(u0); st.add_vertex(v0)
	st.set_color(c); st.set_normal(n); st.set_uv(u2); st.add_vertex(v2)
	st.set_color(c); st.set_normal(n); st.set_uv(u3); st.add_vertex(v3)


func _make_concrete_mat(use_vcol: bool = false, uv_sc: Vector3 = Vector3(1.8, 1.8, 1.0)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://reboot/assets/textures/world/concrete_diff_1k.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://reboot/assets/textures/world/concrete_nor_gl_1k.jpg")
	m.normal_scale = 1.05
	m.roughness_texture = load("res://reboot/assets/textures/world/concrete_rough_1k.jpg")
	m.roughness = 0.90
	m.metallic = 0.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if use_vcol:
		m.vertex_color_use_as_albedo = true
	m.uv1_scale = uv_sc
	return m


func _make_steel_mat(tint: Color = Color(0.24, 0.26, 0.30), met: float = 0.72, rgh: float = 0.40) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = load("res://reboot/assets/textures/world/metal_diff_1k.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://reboot/assets/textures/world/metal_nor_gl_1k.jpg")
	m.normal_scale = 0.85
	m.metallic = met
	m.roughness = rgh
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.uv1_scale = Vector3(2.2, 2.2, 1.0)
	return m


func _make_rock_mat(uv_sc: Vector3 = Vector3(1.6, 1.6, 1.0), use_vcol: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.42, 1.12, 0.88)
	m.albedo_texture = load("res://reboot/assets/textures/desert/canyon_rock_diff_1k.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://reboot/assets/textures/desert/canyon_rock_nor_gl_1k.jpg")
	m.normal_scale = 1.12
	m.roughness_texture = load("res://reboot/assets/textures/desert/canyon_rock_rough_1k.jpg")
	m.roughness = 0.90
	m.metallic = 0.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if use_vcol:
		m.vertex_color_use_as_albedo = true
	m.uv1_scale = uv_sc
	return m


func _make_desert_sand_mat(uv_sc: Vector3 = Vector3(1.2, 1.2, 1.0)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.38, 1.16, 0.90)
	m.albedo_texture = load("res://reboot/assets/textures/desert/desert_sand_diff_1k.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://reboot/assets/textures/desert/desert_sand_nor_gl_1k.jpg")
	m.normal_scale = 0.95
	m.roughness_texture = load("res://reboot/assets/textures/desert/desert_sand_rough_1k.jpg")
	m.roughness = 0.92
	m.metallic = 0.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.uv1_scale = uv_sc
	return m


func _build_track_and_terrain() -> void:
	var hw := ROAD_WIDTH * 0.5
	var road_st := SurfaceTool.new(); road_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curb_st := SurfaceTool.new(); curb_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_st := SurfaceTool.new(); rail_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grav_st := SurfaceTool.new(); grav_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var terr_st := SurfaceTool.new(); terr_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var red_c := Color(0.76, 0.14, 0.12)
	var wht_c := Color(0.84, 0.83, 0.80)
	var offsets := [hw + 1.4, hw + 6.0, hw + 13.5, hw + 26.0, hw + 54.0, hw + 108.0]

	for i in range(SAMPLE_N):
		var j := (i + 1) % SAMPLE_N
		var c0 := _pts[i]; var c1 := _pts[j]
		var r0 := _right[i]; var r1 := _right[j]
		var u0 := _up[i]; var u1 := _up[j]
		var s0 := _s_dist[i]
		var s1 := _s_dist[j] if j > 0 else _total_len
		var in_tun := (s0 >= TUNNEL_START_S - 4.0 and s0 <= TUNNEL_END_S + 4.0)
		var in_tun_cut := (s0 >= TUNNEL_START_S - 18.0 and s0 <= TUNNEL_END_S + 18.0)
		var in_br_deck := (s0 >= BRIDGE_START_S - 8.0 and s0 <= BRIDGE_END_S + 8.0)

		# 1. Asphalt Road Ribbon (Pass 06A dual-scale tarmac!)
		var l0 := c0 - r0 * hw; var ri0 := c0 + r0 * hw
		var l1 := c1 - r1 * hw; var ri1 := c1 + r1 * hw
		road_st.set_normal(u0); road_st.set_uv(Vector2(0.0, s0)); road_st.add_vertex(l0)
		road_st.set_normal(u1); road_st.set_uv(Vector2(0.0, s1)); road_st.add_vertex(l1)
		road_st.set_normal(u1); road_st.set_uv(Vector2(1.0, s1)); road_st.add_vertex(ri1)
		road_st.set_normal(u0); road_st.set_uv(Vector2(0.0, s0)); road_st.add_vertex(l0)
		road_st.set_normal(u1); road_st.set_uv(Vector2(1.0, s1)); road_st.add_vertex(ri1)
		road_st.set_normal(u0); road_st.set_uv(Vector2(1.0, s0)); road_st.add_vertex(ri0)

		# 2. Weathered Textured Concrete FIA Curbs
		var curb_col := red_c if (i % 2 == 0) else wht_c
		for side: float in [-1.0, 1.0]:
			var in0: Vector3 = c0 + r0 * (side * hw) + u0 * 0.01
			var out0: Vector3 = c0 + r0 * (side * (hw + CURB_W)) + u0 * 0.08
			var in1: Vector3 = c1 + r1 * (side * hw) + u1 * 0.01
			var out1: Vector3 = c1 + r1 * (side * (hw + CURB_W)) + u1 * 0.08
			if side < 0.0:
				_add_quad_col_uv(curb_st, out0, out1, in1, in0, u0, curb_col, Vector2(0, s0*0.2), Vector2(0, s1*0.2), Vector2(0.3, s1*0.2), Vector2(0.3, s0*0.2))
			else:
				_add_quad_col_uv(curb_st, in0, in1, out1, out0, u0, curb_col, Vector2(0, s0*0.2), Vector2(0, s1*0.2), Vector2(0.3, s1*0.2), Vector2(0.3, s0*0.2))

		# 3. Crushed Gravel/Rock Shoulder Strip (skipped in tunnel & over carved bridge gorge!)
		if not in_tun and not in_br_deck:
			for side: float in [-1.0, 1.0]:
				var g_in0: Vector3 = c0 + r0 * (side * (hw + CURB_W - 0.05)) + u0 * 0.02
				var g_out0: Vector3 = c0 + r0 * (side * (hw + 3.1)) - u0 * 0.05
				var g_in1: Vector3 = c1 + r1 * (side * (hw + CURB_W - 0.05)) + u1 * 0.02
				var g_out1: Vector3 = c1 + r1 * (side * (hw + 3.1)) - u1 * 0.05
				if side < 0.0:
					_add_quad_col_uv(grav_st, g_out0, g_out1, g_in1, g_in0, u0, Color.WHITE, Vector2(0, s0*0.18), Vector2(0, s1*0.18), Vector2(0.45, s1*0.18), Vector2(0.45, s0*0.18))
				else:
					_add_quad_col_uv(grav_st, g_in0, g_in1, g_out1, g_out0, u0, Color.WHITE, Vector2(0, s0*0.18), Vector2(0, s1*0.18), Vector2(0.45, s1*0.18), Vector2(0.45, s0*0.18))

		# 4. Double-Ribbed Galvanized Steel W-Beam Guardrails + Bolted I-Posts + Reflector Tabs!
		# (Skipped inside tunnel enclosure, on the bridge deck, and across Start Gantry pier footings!)
		var at_gantry_pier := (s0 < 3.0 or s0 > _total_len - 3.0)
		if not in_tun and not in_br_deck and not at_gantry_pier:
			for side: float in [-1.0, 1.0]:
				var ro := hw + RAIL_OFFSET
				var b0: Vector3 = c0 + r0 * (side * ro) + u0 * 0.42
				var m0: Vector3 = c0 + r0 * (side * (ro - 0.05)) + u0 * 0.65
				var t0: Vector3 = c0 + r0 * (side * ro) + u0 * 0.88
				var b1: Vector3 = c1 + r1 * (side * ro) + u1 * 0.42
				var m1: Vector3 = c1 + r1 * (side * (ro - 0.05)) + u1 * 0.65
				var t1: Vector3 = c1 + r1 * (side * ro) + u1 * 0.88
				var rn_lo: Vector3 = (-r0 * side + u0 * 0.25).normalized()
				var rn_hi: Vector3 = (-r0 * side - u0 * 0.25).normalized()
				# Lower & upper angled W-beam steel ribbons (strong metallic light catch — ZERO mixed append_from!)
				_add_quad_col_uv(rail_st, b0, b1, m1, m0, rn_lo, Color(0.84, 0.82, 0.78), Vector2(0.0, s0*0.18), Vector2(0.0, s1*0.18), Vector2(0.22, s1*0.18), Vector2(0.22, s0*0.18))
				_add_quad_col_uv(rail_st, m0, m1, t1, t0, rn_hi, Color(0.94, 0.92, 0.88), Vector2(0.22, s0*0.18), Vector2(0.22, s1*0.18), Vector2(0.45, s1*0.18), Vector2(0.45, s0*0.18))
				# Rear thickness flange on top edge so rail reads solid from angled shots
				var t0_bk: Vector3 = t0 + r0 * (side * 0.12)
				var t1_bk: Vector3 = t1 + r1 * (side * 0.12)
				_add_quad_col_uv(rail_st, t0, t1, t1_bk, t0_bk, u0, Color(0.80, 0.78, 0.74), Vector2(0.0, s0*0.18), Vector2(0.0, s1*0.18), Vector2(0.10, s1*0.18), Vector2(0.10, s0*0.18))
				if i % 2 == 0:
					var pc := c0 + r0 * (side * (ro + 0.09))
					var pw := _tan[i] * 0.075
					var pd := r0 * (side * 0.065)
					var pb0 := pc - pw - pd
					var pb1 := pc + pw - pd
					var pt0 := pb0 + u0 * 0.88
					var pt1 := pb1 + u0 * 0.88
					_add_quad_col_uv(rail_st, pb0, pb1, pt1, pt0, -r0 * side, Color(0.36, 0.35, 0.34), Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 0.4), Vector2(0, 0.4))
					_add_quad_col_uv(rail_st, pb1, pb1 + pd * 2.0, pt1 + pd * 2.0, pt1, _tan[i], Color(0.30, 0.29, 0.28), Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 0.4), Vector2(0, 0.4))
					_add_quad_col_uv(rail_st, pb0 + pd * 2.0, pb0, pt0, pt0 + pd * 2.0, -_tan[i], Color(0.30, 0.29, 0.28), Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 0.4), Vector2(0, 0.4))
				# Crisp amber/red reflector tabs every ~8-11m (merged right into Guardrails = 0 extra draws!)
				if i % 2 == 0:
					var ref_col := Color(1.0, 0.56, 0.08) if side > 0.0 else Color(0.95, 0.16, 0.12)
					var rc := c0 + r0 * (side * (ro - 0.06)) + u0 * 0.72
					var rw := _tan[i] * 0.11
					var rh := u0 * 0.065
					_add_quad_col_uv(rail_st, rc - rw - rh, rc + rw - rh, rc + rw + rh, rc - rw + rh, -r0 * side, ref_col, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)

		# 5. Sculpted PBR Terrain Skirt + Deep Carved Bridge Gorge (-28..-42m) + Tunnel Cutout!
		for side: float in [-1.0, 1.0]:
			var h_start0 := -6.2 if in_tun_cut else (-12.5 if in_br_deck else -0.04)
			var in_br_next := (s1 >= BRIDGE_START_S - 8.0 and s1 <= BRIDGE_END_S + 8.0)
			var h_start1 := -6.2 if (s1 >= TUNNEL_START_S - 18.0 and s1 <= TUNNEL_END_S + 18.0) else (-12.5 if in_br_next else -0.04)
			var prev_p0: Vector3 = c0 + r0 * (side * (hw + 1.8 if in_br_deck else float(offsets[0]))) + Vector3.UP * h_start0
			var prev_p1: Vector3 = c1 + r1 * (side * (hw + 1.8 if in_br_next else float(offsets[0]))) + Vector3.UP * h_start1
			for k in range(1, offsets.size()):
				var d: float = float(offsets[k])
				var h0: float = _terrain_y(s0, side, d)
				var h1: float = _terrain_y(s1, side, d)
				var np0: Vector3 = c0 + r0 * (side * d) + Vector3.UP * h0
				var np1: Vector3 = c1 + r1 * (side * d) + Vector3.UP * h1
				var n_est: Vector3 = ((np0 - prev_p0).cross(prev_p1 - prev_p0)).normalized()
				if n_est.y < 0.0: n_est = -n_est
				var uv_p0 := Vector2(prev_p0.x, prev_p0.z) * 0.16
				var uv_p1 := Vector2(prev_p1.x, prev_p1.z) * 0.16
				var uv_n0 := Vector2(np0.x, np0.z) * 0.16
				var uv_n1 := Vector2(np1.x, np1.z) * 0.16
				if side < 0.0:
					_add_quad_col_uv(terr_st, np0, np1, prev_p1, prev_p0, n_est, Color.WHITE, uv_n0, uv_n1, uv_p1, uv_p0)
				else:
					_add_quad_col_uv(terr_st, prev_p0, prev_p1, np1, np0, n_est, Color.WHITE, uv_p0, uv_p1, uv_n1, uv_n0)
				prev_p0 = np0; prev_p1 = np1

	# Commit core meshes
	_road_mat = ShaderMaterial.new()
	_road_mat.shader = load("res://reboot/shaders/sandbox_asphalt.gdshader")
	_road_mat.set_shader_parameter("diff_tex", load("res://reboot/assets/textures/road/road_diff_1k.jpg"))
	_road_mat.set_shader_parameter("nor_tex", load("res://reboot/assets/textures/road/road_nor_gl_1k.jpg"))
	_road_mat.set_shader_parameter("rough_tex", load("res://reboot/assets/textures/road/road_rough_1k.jpg"))
	_road_mat.set_shader_parameter("detail_diff_tex", load("res://reboot/assets/textures/road/road_detail_diff_1k.jpg"))
	_road_mat.set_shader_parameter("detail_nor_tex", load("res://reboot/assets/textures/road/road_detail_nor_gl_1k.jpg"))
	_road_mat.set_shader_parameter("detail_rough_tex", load("res://reboot/assets/textures/road/road_detail_rough_1k.jpg"))
	_road_mat.set_shader_parameter("road_width", ROAD_WIDTH)
	_road_mat.set_shader_parameter("track_length", _total_len)
	_road_mat.set_shader_parameter("tunnel_start_s", TUNNEL_START_S)
	_road_mat.set_shader_parameter("tunnel_end_s", TUNNEL_END_S)
	_add_mesh("RoadRibbon", road_st.commit(), _road_mat)

	# Shared concrete & steel batch buckets merged cleanly via add_surface_from_arrays (ZERO SurfaceTool format drops!)
	_conc_items.clear(); _steel_items.clear(); _rock_items.clear()
	var curb_m_part := curb_st.commit()
	if curb_m_part != null and curb_m_part.get_surface_count() > 0:
		_conc_items.append({"mesh": curb_m_part, "surf": 0, "xf": Transform3D.IDENTITY, "tint": Color.WHITE})
	var rail_m_part := rail_st.commit()
	if rail_m_part != null and rail_m_part.get_surface_count() > 0:
		_steel_items.append({"mesh": rail_m_part, "surf": 0, "xf": Transform3D.IDENTITY, "tint": Color(1.0, 1.0, 1.0)})
	var grav_mat := _make_desert_sand_mat(Vector3(1.0, 1.0, 1.0))
	_add_mesh("GravelShoulders", grav_st.commit(), grav_mat)

	var terr_mat := ShaderMaterial.new()
	terr_mat.shader = load("res://reboot/shaders/alpine_world.gdshader")
	terr_mat.set_shader_parameter("grass_diff_tex", load("res://reboot/assets/textures/desert/desert_sand_diff_1k.jpg"))
	terr_mat.set_shader_parameter("grass_nor_tex", load("res://reboot/assets/textures/desert/desert_sand_nor_gl_1k.jpg"))
	terr_mat.set_shader_parameter("rock_diff_tex", load("res://reboot/assets/textures/desert/canyon_rock_diff_1k.jpg"))
	terr_mat.set_shader_parameter("rock_nor_tex", load("res://reboot/assets/textures/desert/canyon_rock_nor_gl_1k.jpg"))
	terr_mat.set_shader_parameter("is_mountain_ring", false)
	terr_mat.set_shader_parameter("haze_color", Color(0.76, 0.80, 0.88))
	terr_mat.set_shader_parameter("haze_start", 195.0)
	terr_mat.set_shader_parameter("haze_end", 640.0)
	terr_mat.set_shader_parameter("haze_strength", 0.58)
	terr_st.index()
	terr_st.generate_normals()
	terr_st.generate_tangents()
	_add_mesh("AlpineTerrain", terr_st.commit(), terr_mat)


func _terrain_y(s: float, side: float, dist: float) -> float:
	var t := maxf(0.0, dist - (ROAD_WIDTH * 0.5 + 2.8))
	var wave := sin(s * 0.015 + side * 1.4) * 0.5 + cos(s * 0.031 - side * 0.7) * 0.35
	var s_edge := minf(s, _total_len - s)
	var flat_sf := 1.0 - smoothstep(0.0, 38.0, maxf(0.0, s_edge - 92.0))

	# COMPLETE tunnel ceiling/wall cutout (-6.2m underground!)
	var in_tun_cut := (s >= TUNNEL_START_S - 18.0 and s <= TUNNEL_END_S + 18.0)
	if in_tun_cut and dist < ROAD_WIDTH * 0.5 + 16.0:
		return -6.2

	# Smooth rolling desert floor beneath towering 3D Blender sandstone cliffs!
	# (Removing old synthetic cliff_h bump eliminates floating boulders/scrub on steep curve chords!)
	var h := 0.0
	if side > 0.0:
		h = clampf(t * 0.075 + wave * 2.2 - pow(maxf(0.0, t - 52.0) / 50.0, 1.45) * 12.0, -9.0, 8.0)
	else:
		h = clampf(-t * 0.065 + wave * 1.8, -12.0, 2.2)

	# Keep Start/Finish paddock flat & carve a DRAMATIC Canyon Gorge (-28m to -42m!) beneath the suspension bridge!
	h = lerpf(h, -0.08, flat_sf * (1.0 - smoothstep(26.0, 74.0, t)))
	var in_br := smoothstep(BRIDGE_START_S - 28.0, BRIDGE_START_S + 14.0, s) * (1.0 - smoothstep(BRIDGE_END_S - 14.0, BRIDGE_END_S + 28.0, s))
	if in_br > 0.01:
		var gorge_depth := -29.0 - 13.0 * smoothstep(2.0, 26.0, t) + wave * 2.6
		h = lerpf(h, gorge_depth, in_br * smoothstep(0.0, 6.5, t))
	if t > 74.0:
		h = lerpf(h, -16.5, smoothstep(74.0, 108.0, t))
	return h - 0.10


func _build_smooth_mountains() -> void:
	# Distant sunlit red-rock desert canyon rim (stepped flat-topped mesa silhouette!)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(184.0, -18.0, -38.0)
	var segs := 144
	var rings := 6
	var r_inner := 480.0
	var r_outer := 1060.0

	var grid: Array = []
	for rk in range(rings):
		var f := float(rk) / float(rings - 1)
		var ring_pts: Array[Vector3] = []
		for i in range(segs):
			var a := (float(i) / float(segs)) * TAU
			var rad := lerpf(r_inner, r_outer, f) + sin(a * 7.0 + f * 1.5) * 42.0 * f
			# Flat-topped stepped desert mesa profile along distant horizon
			var raw_w := sin(a * 4.0 + 0.3) * 0.45 + sin(a * 9.0 - 1.1) * 0.35 + cos(a * 17.0 + 0.7) * 0.20
			var mesa_step := clampf(raw_w * 1.55 + 0.55, 0.0, 1.0)
			mesa_step = floor(mesa_step * 3.0) * 0.22 + smoothstep(0.15, 0.85, mesa_step) * 0.56
			var peak_h := 56.0 + mesa_step * 112.0
			var env := clampf(sin(f * PI * 0.88) * 1.25, 0.0, 1.0)
			var h := -22.0 + peak_h * env * pow(f, 0.68)
			if rk == 0:
				h = -22.0
			ring_pts.append(center + Vector3(cos(a) * rad, h, sin(a) * rad))
		grid.append(ring_pts)

	# CW winding viewed from inside looking outward -> smooth averaged normals via index + generate_normals!
	for rk in range(rings - 1):
		for i in range(segs):
			var j := (i + 1) % segs
			var p00: Vector3 = grid[rk][i]
			var p10: Vector3 = grid[rk][j]
			var p11: Vector3 = grid[rk + 1][j]
			var p01: Vector3 = grid[rk + 1][i]
			st.add_vertex(p00); st.add_vertex(p11); st.add_vertex(p10)
			st.add_vertex(p00); st.add_vertex(p01); st.add_vertex(p11)
	st.index()
	st.generate_normals()

	var m := ShaderMaterial.new()
	m.shader = load("res://reboot/shaders/alpine_world.gdshader")
	m.set_shader_parameter("grass_diff_tex", load("res://reboot/assets/textures/desert/desert_sand_diff_1k.jpg"))
	m.set_shader_parameter("grass_nor_tex", load("res://reboot/assets/textures/desert/desert_sand_nor_gl_1k.jpg"))
	m.set_shader_parameter("rock_diff_tex", load("res://reboot/assets/textures/desert/canyon_rock_diff_1k.jpg"))
	m.set_shader_parameter("rock_nor_tex", load("res://reboot/assets/textures/desert/canyon_rock_nor_gl_1k.jpg"))
	m.set_shader_parameter("is_mountain_ring", true)
	m.set_shader_parameter("haze_color", Color(0.76, 0.80, 0.88))
	m.set_shader_parameter("haze_start", 440.0)
	m.set_shader_parameter("haze_end", 1180.0)
	m.set_shader_parameter("haze_strength", 0.56)
	_add_mesh("CanyonRimMountains", st.commit(), m)


func _build_desert_canyon_corridor() -> void:
	# Heightmap-displaced Blender 5.3.1 Desert Canyon 3D Kit (single shared canyon_rock PBR material!)
	var canyon_mat := _make_rock_mat(Vector3(1.0, 1.0, 1.0), true)
	_canyon_mat = canyon_mat
	var cliff_a := _extract_first_mesh(load("res://reboot/assets/models/canyon/canyon_cliff_wall_a.glb") as PackedScene)
	var cliff_b := _extract_first_mesh(load("res://reboot/assets/models/canyon/canyon_cliff_wall_b.glb") as PackedScene)
	var mesa_a := _extract_first_mesh(load("res://reboot/assets/models/canyon/canyon_mesa_hero_a.glb") as PackedScene)
	var mesa_b := _extract_first_mesh(load("res://reboot/assets/models/canyon/canyon_mesa_hero_b.glb") as PackedScene)
	var wrap_m := _extract_first_mesh(load("res://reboot/assets/models/canyon/canyon_tunnel_mountain_wrap.glb") as PackedScene)
	var hw := ROAD_WIDTH * 0.5

	# 1. Massive sandstone mountainside wraps tucked 2.4m behind BOTH portal concrete faces (ZERO overlap rim!)
	if wrap_m != null:
		var wrap_xfs: Array[Transform3D] = []
		var c_in := sample_center(TUNNEL_START_S + 2.4)
		var r_in := sample_right(TUNNEL_START_S + 2.4)
		var f_in := sample_tangent(TUNNEL_START_S + 2.4)
		var u_in := sample_up(TUNNEL_START_S + 2.4)
		wrap_xfs.append(Transform3D(Basis(r_in, u_in, -f_in).scaled(Vector3(1.06, 1.04, 1.02)), c_in - u_in * 0.45))

		var c_out := sample_center(TUNNEL_END_S - 2.4)
		var r_out := sample_right(TUNNEL_END_S - 2.4)
		var f_out := sample_tangent(TUNNEL_END_S - 2.4)
		var u_out := sample_up(TUNNEL_END_S - 2.4)
		wrap_xfs.append(Transform3D(Basis(-r_out, u_out, f_out).scaled(Vector3(1.06, 1.04, 1.02)), c_out - u_out * 0.45))
		_spawn_mm("CanyonPortalMountainWraps", wrap_m, canyon_mat, wrap_xfs)

	# 2. Towering 3D fractured sandstone cliff walls (merged with Boulders_All in _commit_shared_batches!)
	# Keep tunnel exit sightline (609..805) wide open so bright sunlit desert sky pours straight into tunnel!
	var rng := RandomNumberGenerator.new(); rng.seed = 202708
	var cliff_spans := [
		{"s0": 115.0, "s1": 430.0, "side": 1.0, "off": 24.0, "step": 52.0, "y": -1.6},
		{"s0": 175.0, "s1": 335.0, "side": -1.0, "off": 32.0, "step": 58.0, "y": -1.6},
		{"s0": 805.0, "s1": 995.0, "side": 1.0, "off": 25.0, "step": 52.0, "y": -1.6},
		{"s0": 825.0, "s1": 965.0, "side": -1.0, "off": 32.0, "step": 56.0, "y": -1.6},
		# Deep sandstone canyon gorge walls flanking the carved suspension bridge chasm!
		{"s0": 1035.0, "s1": 1245.0, "side": 1.0, "off": 50.0, "step": 54.0, "y": -20.0},
		{"s0": 1035.0, "s1": 1245.0, "side": -1.0, "off": 54.0, "step": 56.0, "y": -22.0},
		{"s0": 1300.0, "s1": 1615.0, "side": 1.0, "off": 26.0, "step": 54.0, "y": -1.6},
		{"s0": 1355.0, "s1": 1585.0, "side": -1.0, "off": 32.0, "step": 58.0, "y": -1.6},
		{"s0": 1690.0, "s1": 1860.0, "side": 1.0, "off": 28.0, "step": 56.0, "y": -1.6},
	]
	var ci_idx := 0
	for sp in cliff_spans:
		var s: float = float(sp["s0"])
		var s1: float = float(sp["s1"])
		var side: float = float(sp["side"])
		var base_off: float = float(sp["off"])
		var step_s: float = float(sp["step"])
		var base_y: float = float(sp["y"])
		while s <= s1:
			var c := sample_center(s)
			var r := sample_right(s)
			var off := hw + base_off + rng.randf_range(-2.5, 5.0)
			var pos := c + r * (side * off) + Vector3.UP * (base_y + rng.randf_range(-0.6, 1.0))
			var face_n := -r * side
			var b := Basis.looking_at(-face_n, Vector3.UP)
			b = b * Basis(Vector3.UP, rng.randf_range(-0.18, 0.18))
			var sx := rng.randf_range(0.95, 1.25)
			var sy := rng.randf_range(1.05, 1.42) if base_y < -10.0 else rng.randf_range(0.92, 1.32)
			var sz := rng.randf_range(0.95, 1.18)
			var xf := Transform3D(b.scaled(Vector3(sx, sy, sz)), pos)
			var cm := cliff_a if (ci_idx % 2 == 0) else cliff_b
			if cm != null:
				_rock_items.append({"mesh": cm, "surf": 0, "xf": xf, "tint": Color.WHITE})
			ci_idx += 1
			s += step_s

	# 3. Iconic Monument Valley Hero 3D Mesas & Spires (merged into CanyonCliffs_All = -1 draw everywhere!)
	var mesa_placements := [
		# Framing Start/Finish straight horizon (s=0 looks -Z)
		{"type": 0, "pos": Vector3(-165.0, -8.0, -490.0), "yaw": 0.4, "sc": Vector3(2.1, 1.85, 2.0)},
		{"type": 1, "pos": Vector3(95.0, -6.0, -620.0), "yaw": 1.7, "sc": Vector3(1.9, 2.05, 1.8)},
		{"type": 0, "pos": Vector3(270.0, -10.0, -560.0), "yaw": 2.4, "sc": Vector3(2.3, 1.75, 2.1)},
		# Pass 10 Phase 1B: Seal the far-left horizon void behind the grandstand & left cliff!
		{"type": 1, "pos": Vector3(-195.0, -14.0, -280.0), "yaw": 0.72, "sc": Vector3(2.45, 2.15, 2.35)},
		{"type": 0, "pos": Vector3(-128.0, -12.0, -205.0), "yaw": 1.25, "sc": Vector3(2.15, 1.85, 2.10)},
		{"type": 0, "pos": Vector3(-245.0, -14.0, -125.0), "yaw": 2.10, "sc": Vector3(2.20, 1.75, 2.10)},
		# Framing sweeping canyon highway & tunnel exit vista
		{"type": 1, "pos": Vector3(540.0, -10.0, -110.0), "yaw": 0.9, "sc": Vector3(2.0, 2.15, 2.0)},
		{"type": 0, "pos": Vector3(470.0, -12.0, 280.0), "yaw": 1.1, "sc": Vector3(2.4, 1.95, 2.2)},
		# Framing suspension bridge desert vista (s=1040..1240)
		{"type": 0, "pos": Vector3(-90.0, -12.0, 560.0), "yaw": 0.2, "sc": Vector3(2.5, 2.0, 2.2)},
		{"type": 1, "pos": Vector3(220.0, -10.0, 610.0), "yaw": 2.1, "sc": Vector3(2.1, 2.25, 2.0)},
		{"type": 0, "pos": Vector3(-280.0, -12.0, 210.0), "yaw": 1.5, "sc": Vector3(2.3, 1.85, 2.1)},
		{"type": 1, "pos": Vector3(-260.0, -10.0, -180.0), "yaw": 0.6, "sc": Vector3(1.8, 2.0, 1.9)},
		{"type": 0, "pos": Vector3(520.0, -12.0, -390.0), "yaw": 2.8, "sc": Vector3(2.0, 1.65, 1.9)},
	]
	for mp in mesa_placements:
		var b := Basis(Vector3.UP, float(mp["yaw"])).scaled(mp["sc"] as Vector3)
		var xf := Transform3D(b, mp["pos"] as Vector3)
		var mm_src := mesa_a if int(mp["type"]) == 0 else mesa_b
		if mm_src != null:
			_rock_items.append({"mesh": mm_src, "surf": 0, "xf": xf, "tint": Color.WHITE})


func _extract_first_mesh(ps: PackedScene) -> Mesh:
	if ps == null: return null
	var root_n := ps.instantiate()
	var found: Mesh = null
	var stk: Array[Node] = [root_n]
	while not stk.is_empty():
		var n: Node = stk.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			found = (n as MeshInstance3D).mesh
			break
		for ch in n.get_children(): stk.append(ch)
	root_n.free()
	return found


func _build_signature_tunnel() -> void:
	# Pass 08A — Bob v2.0 + Blender 5.3.1 Hero Asphalt 8 Tunnel Kit (STRICTLY <= 9 draw calls total!)
	var bay_std := _extract_first_mesh(load("res://reboot/assets/models/tunnel/tunnel_bay_14m.glb") as PackedScene)
	var bay_ext := _extract_first_mesh(load("res://reboot/assets/models/tunnel/tunnel_bay_14m_exit.glb") as PackedScene)
	var port_mesh := _extract_first_mesh(load("res://reboot/assets/models/tunnel/tunnel_portal.glb") as PackedScene)
	if bay_std == null:
		push_error("Missing tunnel_bay_14m.glb!")
		return

	# Batch ALL 11 curved bays + portals + sign frames into 7 semantic material SurfaceTools!
	var bucket_keys := ["concrete", "hazard", "wall_band", "dark", "rail", "lamp", "exit"]
	var sts: Dictionary = {}
	for k in bucket_keys:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts[k] = st

	var _map_key := func(m: Material) -> String:
		var mn := m.resource_name.to_lower() if m != null else ""
		if "hazard" in mn: return "hazard"
		if "wall_band" in mn or "band" in mn: return "wall_band"
		if "exit" in mn: return "exit"
		if "lamp" in mn: return "lamp"
		if "rail" in mn: return "rail"
		if "dark" in mn: return "dark"
		return "concrete"

	for bi in range(TUNNEL_BAY_COUNT):
		var sm := TUNNEL_START_S + TUNNEL_BAY_LEN * (float(bi) + 0.5)
		var c := sample_center(sm); var rt := sample_right(sm); var f := sample_tangent(sm); var up := sample_up(sm)
		var xf := Transform3D(Basis(rt, up, -f).scaled(Vector3(1.0, 1.0, 1.075)), c)
		# Alternate exit+fan super-bays at indices 2, 5, 8 (every 42m, visible right down the tunnel!)
		var bm_src: Mesh = bay_ext if (bay_ext != null and (bi == 2 or bi == 5 or bi == 8)) else bay_std
		for si in range(bm_src.get_surface_count()):
			var k: String = _map_key.call(bm_src.surface_get_material(si))
			(sts[k] as SurfaceTool).append_from(bm_src, si, xf)

	# Merge both heavy chamfered concrete portals overlapped 0.6m onto first/last bay collar (ZERO sky gap!)
	if port_mesh != null:
		for ps: float in [TUNNEL_START_S + 0.6, TUNNEL_END_S - 0.6]:
			var c := sample_center(ps); var rt := sample_right(ps); var f := sample_tangent(ps); var up := sample_up(ps)
			var xf := Transform3D(Basis(rt, up, -f).scaled(Vector3(1.0, 1.0, 1.055)), c)
			for si in range(port_mesh.get_surface_count()):
				var k: String = _map_key.call(port_mesh.surface_get_material(si))
				(sts[k] as SurfaceTool).append_from(port_mesh, si, xf)

	# 2 Slim recessed overhead APEX PASS tunnel banners (40% slimmer, mounted high against dark beam!)
	var sign_face_st := SurfaceTool.new(); sign_face_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ss: float in [TUNNEL_START_S + 49.0, TUNNEL_START_S + 105.0]:
		var sc := sample_center(ss); var sr := sample_right(ss); var sf := sample_tangent(ss); var su := sample_up(ss)
		var sb := Basis(sr, su, -sf)
		for rx: float in [-3.4, 3.4]:
			var bm_r := BoxMesh.new(); bm_r.size = Vector3(0.09, 0.85, 0.09)
			(sts["dark"] as SurfaceTool).append_from(bm_r, 0, Transform3D(sb, sc + sr * rx + su * 6.72))
		var bm_fr := BoxMesh.new(); bm_fr.size = Vector3(8.6, 1.24, 0.24)
		(sts["dark"] as SurfaceTool).append_from(bm_fr, 0, Transform3D(sb, sc + su * 5.95))
		var bm_dl := BoxMesh.new(); bm_dl.size = Vector3(6.4, 0.05, 0.12)
		(sts["lamp"] as SurfaceTool).append_from(bm_dl, 0, Transform3D(sb, sc + su * 5.31))
		for fz: float in [0.13, -0.13]:
			var l_rot := Basis.IDENTITY if fz > 0.0 else Basis(Vector3.UP, PI)
			var qm := QuadMesh.new(); qm.size = Vector2(8.3, 1.12)
			sign_face_st.append_from(qm, 0, Transform3D(sb * l_rot, sc + su * 5.95 + (-sf) * fz))

	# Bind shared VRAM-compressed PBR materials (cull_back + >=0.035m offsets = ZERO Z-fighting!)
	var conc_vault_m := _make_concrete_mat(true, Vector3(1.0, 1.0, 1.0))
	conc_vault_m.albedo_color = Color(0.96, 0.90, 0.82)
	conc_vault_m.cull_mode = BaseMaterial3D.CULL_BACK
	var hazard_m := StandardMaterial3D.new()
	hazard_m.albedo_texture = load("res://reboot/assets/textures/props/tunnel_hazard_stripe.png")
	hazard_m.vertex_color_use_as_albedo = true
	hazard_m.roughness = 0.78
	hazard_m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hazard_m.cull_mode = BaseMaterial3D.CULL_BACK
	var band_m := StandardMaterial3D.new()
	band_m.albedo_texture = load("res://reboot/assets/textures/props/tunnel_wall_band.png")
	band_m.vertex_color_use_as_albedo = true
	band_m.roughness = 0.84
	band_m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	band_m.cull_mode = BaseMaterial3D.CULL_BACK
	# Grimy weathered brushed gunmetal steel on Bob props & handrails (heavy metal, NOT bright silver!)
	var dark_m := StandardMaterial3D.new()
	dark_m.albedo_color = Color(0.42, 0.42, 0.44); dark_m.metallic = 0.65; dark_m.roughness = 0.38
	dark_m.vertex_color_use_as_albedo = true
	var rail_m := StandardMaterial3D.new()
	rail_m.albedo_color = Color(0.48, 0.48, 0.46); rail_m.metallic = 0.72; rail_m.roughness = 0.40
	rail_m.vertex_color_use_as_albedo = true
	var lamp_m := StandardMaterial3D.new()
	lamp_m.albedo_color = Color(1.0, 0.88, 0.66)
	lamp_m.emission_enabled = true; lamp_m.emission = Color(1.0, 0.84, 0.56); lamp_m.emission_energy_multiplier = 3.6
	var exit_m := StandardMaterial3D.new()
	var etex := load("res://reboot/assets/textures/props/tunnel_exit_sign.png") as Texture2D
	exit_m.albedo_texture = etex; exit_m.emission_enabled = true; exit_m.emission_texture = etex
	exit_m.emission_energy_multiplier = 2.0

	var mat_map := {
		"concrete": conc_vault_m, "hazard": hazard_m, "wall_band": band_m,
		"dark": dark_m, "rail": rail_m, "lamp": lamp_m, "exit": exit_m,
	}
	for k in bucket_keys:
		var m := (sts[k] as SurfaceTool).commit()
		if m != null and m.get_surface_count() > 0:
			_add_mesh("Tunnel_" + str(k), m, mat_map[k])

	var sign_m := StandardMaterial3D.new()
	var stex := load("res://reboot/assets/textures/props/tunnel_sign_apex.png") as Texture2D
	sign_m.albedo_texture = stex; sign_m.emission_enabled = true; sign_m.emission_texture = stex
	sign_m.emission_energy_multiplier = 0.92; sign_m.roughness = 0.42
	_add_mesh("Tunnel_SignFaces", sign_face_st.commit(), sign_m)

	# Super-soft subtle sun-haze rim at exit mouth (alpha <= 0.28, fades to 0.0 before 30m — NO opaque egg!)
	var bimg := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for by in range(128):
		for bx in range(128):
			var nx := (float(bx) - 63.5) / 63.5
			var ny := (float(by) - 63.5) / 63.5
			var d := sqrt(nx * nx + ny * ny)
			var a := pow(clampf(1.0 - smoothstep(0.0, 0.98, d), 0.0, 1.0), 2.6) * 0.28
			bimg.set_pixel(bx, by, Color(1.0, 0.94, 0.80, a))
	_exit_bloom_mat = StandardMaterial3D.new()
	_exit_bloom_mat.albedo_texture = ImageTexture.create_from_image(bimg)
	_exit_bloom_mat.albedo_color = Color(1.4, 1.25, 0.95, 0.28)
	_exit_bloom_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_exit_bloom_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_exit_bloom_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_exit_bloom_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_exit_bloom_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var ec := sample_center(TUNNEL_END_S - 1.5); var er := sample_right(TUNNEL_END_S - 1.5)
	var ef := sample_tangent(TUNNEL_END_S - 1.5); var eu := sample_up(TUNNEL_END_S - 1.5)
	var bloom_mi := MeshInstance3D.new()
	bloom_mi.name = "Tunnel_ExitBloom"
	var bq := QuadMesh.new(); bq.size = Vector2(21.5, 9.2)
	bloom_mi.mesh = bq
	bloom_mi.material_override = _exit_bloom_mat
	bloom_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bloom_mi.global_transform = Transform3D(Basis(er, eu, -ef), ec + eu * 3.85)
	add_child(bloom_mi)


func _build_suspension_bridge() -> void:
	# Pass 09 — Sculpted Bob+Blender H-Frame Cable-Stayed Canyon Suspension Bridge + Deck Parapets (4 draw calls!)
	var hw := ROAD_WIDTH * 0.5
	var pylon_m := _extract_first_mesh(load("res://reboot/assets/models/landmarks/canyon_bridge_pylon.glb") as PackedScene)
	var trim_m := _extract_first_mesh(load("res://reboot/assets/models/landmarks/canyon_bridge_deck_trim.glb") as PackedScene)
	var conc_st := SurfaceTool.new(); conc_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel_st := SurfaceTool.new(); steel_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cable_st := SurfaceTool.new(); cable_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var beacon_st := SurfaceTool.new(); beacon_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var _box := func(st: SurfaceTool, xf: Transform3D, sz: Vector3):
		var bm := BoxMesh.new(); bm.size = sz; st.append_from(bm, 0, xf)

	# 1. Batch sculpted H-frame pylons (at s = 1085, 1195) by semantic material slot!
	if pylon_m != null:
		for ts: float in [1085.0, 1195.0]:
			var c := sample_center(ts); var rt := sample_right(ts); var f := sample_tangent(ts); var up := sample_up(ts)
			var xf := Transform3D(Basis(rt, up, -f), c)
			for si in range(pylon_m.get_surface_count()):
				var mn := pylon_m.surface_get_material(si).resource_name.to_lower() if pylon_m.surface_get_material(si) != null else ""
				if "beacon" in mn:
					beacon_st.append_from(pylon_m, si, xf)
				elif "steel" in mn:
					steel_st.append_from(pylon_m, si, xf)
				else:
					conc_st.append_from(pylon_m, si, xf)

	# 2. Batch continuous beveled bridge deck parapets, under-deck fascia girder, railings & cable collars (s = 1020..1260)!
	if trim_m != null:
		var bs := 1020.0 + 10.0
		while bs <= 1260.0 - 9.0:
			var c := sample_center(bs); var rt := sample_right(bs); var f := sample_tangent(bs); var up := sample_up(bs)
			var xf := Transform3D(Basis(rt, up, -f), c)
			for si in range(trim_m.get_surface_count()):
				var mn := trim_m.surface_get_material(si).resource_name.to_lower() if trim_m.surface_get_material(si) != null else ""
				if "steel" in mn:
					steel_st.append_from(trim_m, si, xf)
				else:
					conc_st.append_from(trim_m, si, xf)
			bs += 20.0

	# 3. Taut steel stay-cable fans anchored DIRECTLY from tower cable saddles into deck anchor collars (ZERO floating!)
	# Deck trim chunks sit at bs = 1030, 1050, ... with collars at ay = +-5 -> s = 1025, 1035, 1045, 1055, ...
	# Tower s = 1085, 1195 -> offsets [10, 20, 30, 40] hit s = 1045..1125 / 1155..1235 DEAD-CENTER on every collar!
	var saddle_hs := [22.5, 27.5, 32.5, 36.2]
	var anchor_offs := [10.0, 20.0, 30.0, 40.0]
	for ts: float in [1085.0, 1195.0]:
		var c := sample_center(ts); var rt := sample_right(ts); var up := sample_up(ts)
		for side: float in [-1.0, 1.0]:
			var px: float = side * (hw + 3.4)
			for ci in range(4):
				var top_h: float = float(saddle_hs[ci]) + 0.85
				var off_d: float = float(anchor_offs[ci])
				for dir_s: float in [-1.0, 1.0]:
					var s_target: float = ts + dir_s * off_d
					var a_rt := sample_right(s_target)
					var a_f := sample_tangent(s_target)
					var a_up := sample_up(s_target)
					# Matches trim_m anchor collar at |x| = 10.15 + 0.68 = 10.83m, y = 1.22m!
					var ca := sample_center(s_target) + a_rt * (side * 10.83) + a_up * 1.18
					var ct := c + rt * px + up * top_h
					var mid := (ct + ca) * 0.5
					var dv := ca - ct
					var cb := Basis.looking_at(dv.normalized(), Vector3.UP)
					_box.call(cable_st, Transform3D(cb, mid), Vector3(0.15, 0.15, dv.length()))
					# Steel cable-anchor gusset boot seated visibly on the parapet cheek
					_box.call(cable_st, Transform3D(Basis(a_rt, a_up, -a_f), ca + a_up * 0.12 - a_rt * (side * 0.12)), Vector3(0.46, 0.50, 0.58))

	var br_cm := conc_st.commit()
	if br_cm != null and br_cm.get_surface_count() > 0:
		_conc_items.append({"mesh": br_cm, "surf": 0, "xf": Transform3D.IDENTITY, "tint": Color.WHITE})
	var br_sm := steel_st.commit()
	if br_sm != null and br_sm.get_surface_count() > 0:
		_steel_items.append({"mesh": br_sm, "surf": 0, "xf": Transform3D.IDENTITY, "tint": Color(0.46, 0.49, 0.54)})
	var br_cab := cable_st.commit()
	if br_cab != null and br_cab.get_surface_count() > 0:
		_steel_items.append({"mesh": br_cab, "surf": 0, "xf": Transform3D.IDENTITY, "tint": Color(0.24, 0.26, 0.30)})
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.14, 0.08); bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.12, 0.06); bmat.emission_energy_multiplier = 3.2
	_add_mesh("BridgeBeacons", beacon_st.commit(), bmat)


func _build_start_gantry() -> void:
	# Pass 09 — Hero Bob+Blender Open Lattice Steel Start/Finish Gantry (<= 4 draws!)
	var g := Node3D.new(); g.name = "StartFinishGantry"
	var c := sample_center(0.0); var rt := sample_right(0.0); var f := sample_tangent(0.0); var up := sample_up(0.0)
	g.global_transform = Transform3D(Basis(rt, up, -f), c)
	add_child(g)

	var gm := _extract_first_mesh(load("res://reboot/assets/models/landmarks/canyon_start_gantry.glb") as PackedScene)
	if gm == null:
		push_error("Missing canyon_start_gantry.glb!")
		return
	var conc_m := _make_concrete_mat(true, Vector3(1.0, 1.0, 1.0))
	conc_m.albedo_color = Color(1.06, 0.99, 0.89)
	var steel_m := _make_steel_mat(Color(0.28, 0.30, 0.34), 0.76, 0.38)
	steel_m.vertex_color_use_as_albedo = true
	var hmat := StandardMaterial3D.new()
	var htex := load("res://reboot/assets/textures/props/gantry_header.png") as Texture2D
	hmat.albedo_texture = htex; hmat.emission_enabled = true; hmat.emission_texture = htex; hmat.emission_energy_multiplier = 1.15; hmat.roughness = 0.36
	hmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	# 1. Start Gantry + Grandstand merged directly into TrackConcrete_All & TrackSteel_All!
	var g_xf := g.global_transform
	for si in range(gm.get_surface_count()):
		var mn := gm.surface_get_material(si).resource_name.to_lower() if gm.surface_get_material(si) != null else ""
		if "sign" in mn:
			var sm := SurfaceTool.new(); sm.begin(Mesh.PRIMITIVE_TRIANGLES); sm.append_from(gm, si, Transform3D.IDENTITY)
			var smi := MeshInstance3D.new(); smi.name = "GantrySign"; smi.mesh = sm.commit(); smi.material_override = hmat
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; smi.visibility_range_end = 330.0; g.add_child(smi)
		elif "pod" in mn:
			# Split the 5 hooded FIA start light pods by local X coordinate so 3-2-1-GO lights them sequentially!
			_build_gantry_light_pods(g, gm, si)
		elif "conc" in mn:
			_conc_items.append({"mesh": gm, "surf": si, "xf": g_xf, "tint": Color.WHITE})
		else:
			_steel_items.append({"mesh": gm, "surf": si, "xf": g_xf, "tint": Color(0.44, 0.46, 0.50)})


func _build_grandstand_and_pitwall() -> void:
	# Pass 09 — Hero Bob+Blender Desert Motorsport Grandstand w/ Ribbed Cantilevered Roof & VIP Box (<= 4 draws!)
	var g := Node3D.new(); g.name = "MainGrandstand"
	var s_mid := 52.0
	var hw := ROAD_WIDTH * 0.5
	var c := sample_center(s_mid); var rt := sample_right(s_mid); var f := sample_tangent(s_mid)
	g.global_transform = Transform3D(Basis(rt, Vector3.UP, -f), c - rt * (hw + 6.8))
	add_child(g)

	var gm := _extract_first_mesh(load("res://reboot/assets/models/landmarks/canyon_grandstand.glb") as PackedScene)
	if gm == null:
		push_error("Missing canyon_grandstand.glb!")
		return
	var conc_m := _make_concrete_mat(true, Vector3(1.0, 1.0, 1.0))
	conc_m.albedo_color = Color(1.06, 0.99, 0.89)
	var steel_m := _make_steel_mat(Color(0.36, 0.38, 0.42), 0.72, 0.36)
	steel_m.vertex_color_use_as_albedo = true
	var seat_m := StandardMaterial3D.new()
	seat_m.vertex_color_use_as_albedo = true
	seat_m.roughness = 0.74
	var bmat := StandardMaterial3D.new()
	bmat.albedo_texture = load("res://reboot/assets/textures/props/grandstand_banner.png")
	bmat.roughness = 0.52
	bmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var gs_xf := g.global_transform
	for si in range(gm.get_surface_count()):
		var mn := gm.surface_get_material(si).resource_name.to_lower() if gm.surface_get_material(si) != null else ""
		if "banner" in mn:
			var bm_st := SurfaceTool.new(); bm_st.begin(Mesh.PRIMITIVE_TRIANGLES); bm_st.append_from(gm, si, Transform3D.IDENTITY)
			var bmi := MeshInstance3D.new(); bmi.name = "GrandstandBanner"; bmi.mesh = bm_st.commit(); bmi.material_override = bmat
			bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; bmi.visibility_range_end = 330.0; g.add_child(bmi)
		elif "seat" in mn:
			var s_st := SurfaceTool.new(); s_st.begin(Mesh.PRIMITIVE_TRIANGLES); s_st.append_from(gm, si, Transform3D.IDENTITY)
			var smi := MeshInstance3D.new(); smi.name = "GrandstandSeats"; smi.mesh = s_st.commit(); smi.material_override = seat_m
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; smi.visibility_range_end = 330.0; g.add_child(smi)
		elif "conc" in mn:
			_conc_items.append({"mesh": gm, "surf": si, "xf": gs_xf, "tint": Color.WHITE})
		else:
			_steel_items.append({"mesh": gm, "surf": si, "xf": gs_xf, "tint": Color(0.48, 0.50, 0.54)})


func _build_barriers_and_guidance() -> void:
	# Pass 09 — Dense Desert Highway Hardware (all Bob+Blender meshes, batched & visibility-ranged!)
	var hw := ROAD_WIDTH * 0.5
	var chev_xfs: Array[Transform3D] = []
	var jersey_xfs: Array[Transform3D] = []
	var block_xfs: Array[Transform3D] = []
	var tire_xfs: Array[Transform3D] = []
	var lamp_xfs: Array[Transform3D] = []
	var bill_xfs: Array[Transform3D] = []
	var pole_xfs: Array[Transform3D] = []
	var wire_pts: Array = []

	var prev_pole_valid := false
	var prev_pole_c := Vector3.ZERO
	var prev_pole_r := Vector3.ZERO
	var prev_pole_top := 0.0

	for i in range(0, SAMPLE_N, 2):
		var s := _s_dist[i]
		if s >= TUNNEL_START_S - 6.0 and s <= TUNNEL_END_S + 6.0:
			prev_pole_valid = false
			continue
		var in_br := (s >= BRIDGE_START_S - 12.0 and s <= BRIDGE_END_S + 12.0)
		var c := _pts[i]; var r := _right[i]; var f := _tan[i]
		var cv := _curv[i]
		# Dense curving ribbon of glowing cyan corner chevrons on major turns!
		if absf(cv) > 0.0038:
			var side := -1.0 if cv > 0.0 else 1.0
			var pos := c + r * (side * (hw + 2.15)) + Vector3.UP * 1.48
			var b := Basis.looking_at(f, Vector3.UP)
			chev_xfs.append(Transform3D(b.scaled(Vector3(-side, 1.0, 1.0)), pos))
			if i % 4 == 0:
				block_xfs.append(Transform3D(Basis(r, Vector3.UP, -f), c + r * (side * (hw + 1.55)) + Vector3.UP * 0.44))
				if not in_br:
					tire_xfs.append(Transform3D(Basis(Vector3.UP, float(i) * 0.7), c + r * (side * (hw + 2.45)) + Vector3.UP * 0.05))
		# Beveled concrete F-shape Jersey barriers along Start/Finish paddock (bridge has its own parapets!)
		if s > 8.0 and s < 98.0:
			jersey_xfs.append(Transform3D(Basis(r, Vector3.UP, -f), c - r * (hw + 2.45) + Vector3.UP * 0.04))

		# Tapered galvanized cobra-head highway streetlamps around Start/Finish & bridge approaches
		if i % 14 == 0 and (s < 110.0 or s > 1840.0 or (s >= BRIDGE_START_S - 30.0 and s <= BRIDGE_END_S + 30.0)):
			for side: float in [-1.0, 1.0]:
				if side < 0.0 and s > 8.0 and s < 96.0: continue
				var p_off := hw + 2.85 if not in_br else hw + 3.05
				var p_base: Vector3 = c + r * (side * p_off)
				var yaw := PI if side > 0.0 else 0.0
				var pb := Basis(r, Vector3.UP, -f) * Basis(Vector3.UP, yaw)
				lamp_xfs.append(Transform3D(pb, p_base))

		# Weathered wooden desert utility poles + sagging overhead power lines every ~53m on open stretches!
		# NOTE: loop steps by 2, so i % 10 == 0 fires every 10 samples (~52.8m) instead of i % 9 (LCM 18 = 95m)!
		if in_br or (s < 42.0 or s > 1835.0):
			prev_pole_valid = false
		elif i % 10 == 0:
			var side_p := 1.0
			var off_p := hw + 4.35
			var hp := _terrain_y(s, side_p, off_p)
			var p_base := c + r * (side_p * off_p) + Vector3.UP * (hp - 0.15)
			var pb := Basis(r, Vector3.UP, -f)
			pole_xfs.append(Transform3D(pb, p_base))
			if prev_pole_valid and p_base.distance_to(prev_pole_c) < 78.0:
				wire_pts.append({"p0": prev_pole_c, "r0": prev_pole_r, "y0": prev_pole_top, "p1": p_base, "r1": r, "y1": hp - 0.15})
			prev_pole_valid = true
			prev_pole_c = p_base
			prev_pole_r = r
			prev_pole_top = hp - 0.15

	# Layered steel highway billboards at 5 open desert highway locations
	for bs in [175.0, 330.0, 745.0, 825.0, 1345.0, 1590.0]:
		var c := sample_center(bs); var r := sample_right(bs); var f := sample_tangent(bs)
		var off_b := hw + 5.2
		var hb := _terrain_y(bs, 1.0, off_b)
		bill_xfs.append(Transform3D(Basis(r, Vector3.UP, -f), c + r * off_b + Vector3.UP * (hb - 0.18)))

	# 1. Glowing cyan corner chevrons
	if not chev_xfs.is_empty():
		_chev_mat = StandardMaterial3D.new()
		var ctex := load("res://reboot/assets/textures/props/chevron_cyan_glow.png") as Texture2D
		_chev_mat.albedo_texture = ctex
		_chev_mat.albedo_color = Color(0.55, 0.96, 1.0, 0.92)
		_chev_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_chev_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_chev_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_chev_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var q := QuadMesh.new(); q.size = Vector2(4.2, 1.35)
		_spawn_mm("CornerChevronsCyan", q, _chev_mat, chev_xfs)

	# 2. Bob F-shape precast concrete Jersey barriers
	var jersey_m := _extract_first_mesh(load("res://reboot/assets/models/desert_props/jersey_barrier_bob.glb") as PackedScene)
	if jersey_m != null and not jersey_xfs.is_empty():
		var jm := StandardMaterial3D.new()
		jm.albedo_texture = load("res://reboot/assets/textures/props/jersey_stripe.png")
		jm.normal_enabled = true; jm.normal_texture = load("res://reboot/assets/textures/world/concrete_nor_gl_1k.jpg")
		jm.normal_scale = 0.72; jm.roughness = 0.86; jm.vertex_color_use_as_albedo = true
		var jmmi := _spawn_mm("JerseyBarriers", jersey_m, jm, jersey_xfs)
		jmmi.visibility_range_end = 280.0

	# 3. Yellow/black corner apex blocks + Bob 3-high barrier tire stacks
	if not block_xfs.is_empty():
		var bm := StandardMaterial3D.new()
		bm.albedo_texture = load("res://reboot/assets/textures/props/block_yellow_black.png")
		bm.roughness = 0.80
		var bmesh := BoxMesh.new(); bmesh.size = Vector3(0.62, 0.86, 2.2)
		_spawn_mm("CornerApexBlocks", bmesh, bm, block_xfs)

	var tire_m := _extract_first_mesh(load("res://reboot/assets/models/desert_props/tire_stack_bob.glb") as PackedScene)
	if tire_m != null and not tire_xfs.is_empty():
		var tm := StandardMaterial3D.new()
		tm.albedo_color = Color(0.14, 0.14, 0.15); tm.roughness = 0.88; tm.vertex_color_use_as_albedo = true
		_spawn_mm("TireStacks", tire_m, tm, tire_xfs)

	# 4-6. Batch highway steel frames directly into _steel_items!
	var hw_steel_st := SurfaceTool.new(); hw_steel_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_wood_bark_st = SurfaceTool.new(); _wood_bark_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 4. Bob tapered galvanized cobra-head highway streetlamps
	var lamp_m := _extract_first_mesh(load("res://reboot/assets/models/desert_props/highway_lamp_bob.glb") as PackedScene)
	if lamp_m != null and not lamp_xfs.is_empty():
		var l_head_st := SurfaceTool.new(); l_head_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for xf in lamp_xfs:
			for si in range(lamp_m.get_surface_count()):
				var mn := lamp_m.surface_get_material(si).resource_name.to_lower() if lamp_m.surface_get_material(si) != null else ""
				if "head" in mn: l_head_st.append_from(lamp_m, si, xf)
				else: hw_steel_st.append_from(lamp_m, si, xf)
		var lm := StandardMaterial3D.new(); lm.albedo_color = Color(1.0, 0.92, 0.76); lm.emission_enabled = true
		lm.emission = Color(1.0, 0.88, 0.66); lm.emission_energy_multiplier = 2.4
		var l2 := MeshInstance3D.new(); l2.name = "LampHeads"; l2.mesh = l_head_st.commit(); l2.material_override = lm
		l2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(l2)

	# 5. Bob weathered wooden desert utility poles (merged w/ JoshuaTreesBark!) + sagging power lines (merged w/ HighwaySteelFrames!)
	var pole_m := _extract_first_mesh(load("res://reboot/assets/models/desert_props/desert_utility_pole.glb") as PackedScene)
	if pole_m != null and not pole_xfs.is_empty():
		for xf in pole_xfs:
			_wood_bark_st.append_from(pole_m, 0, xf)
	if not wire_pts.is_empty():
		for wp in wire_pts:
			var p0: Vector3 = wp["p0"]; var r0: Vector3 = wp["r0"]
			var p1: Vector3 = wp["p1"]; var r1: Vector3 = wp["r1"]
			for ox: float in [-1.22, -0.46, 0.46, 1.22]:
				var a := p0 + r0 * ox + Vector3.UP * 8.14
				var b := p1 + r1 * ox + Vector3.UP * 8.14
				var segs := 4
				var prev := a
				for si in range(1, segs + 1):
					var t := float(si) / float(segs)
					var sag := -1.15 * 4.0 * t * (1.0 - t)
					var cur := a.lerp(b, t) + Vector3.UP * sag
					var dv := cur - prev
					var bm_w := BoxMesh.new(); bm_w.size = Vector3(0.036, 0.036, dv.length())
					hw_steel_st.append_from(bm_w, 0, Transform3D(Basis.looking_at(dv.normalized(), Vector3.UP), (prev + cur) * 0.5))
					prev = cur

	# 6. Bob layered steel highway billboards (desert_billboard_atlas.png)
	var bb_m := _extract_first_mesh(load("res://reboot/assets/models/desert_props/highway_billboard_bob.glb") as PackedScene)
	if bb_m != null and not bill_xfs.is_empty():
		var b_face_st := SurfaceTool.new(); b_face_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for xf in bill_xfs:
			for si in range(bb_m.get_surface_count()):
				var mn := bb_m.surface_get_material(si).resource_name.to_lower() if bb_m.surface_get_material(si) != null else ""
				if "face" in mn: b_face_st.append_from(bb_m, si, xf)
				else: hw_steel_st.append_from(bb_m, si, xf)
		var bfm := StandardMaterial3D.new()
		bfm.albedo_texture = load("res://reboot/assets/textures/props/desert_billboard_atlas.png")
		bfm.roughness = 0.46; bfm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var b2 := MeshInstance3D.new(); b2.name = "SponsorBoards"; b2.mesh = b_face_st.commit(); b2.material_override = bfm
		b2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(b2)

	# 7. Two Overhead Highway Route Sign Trusses spanning open canyon highway (s = 230, s = 855)!
	var rt_m := _extract_first_mesh(load("res://reboot/assets/models/desert_props/canyon_route_truss.glb") as PackedScene)
	if rt_m != null:
		var r_sign_st := SurfaceTool.new(); r_sign_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for rs: float in [230.0, 855.0]:
			var rc := sample_center(rs); var rr := sample_right(rs); var rf := sample_tangent(rs); var ru := sample_up(rs)
			var rxf := Transform3D(Basis(rr, ru, -rf), rc)
			for si in range(rt_m.get_surface_count()):
				var mn := rt_m.surface_get_material(si).resource_name.to_lower() if rt_m.surface_get_material(si) != null else ""
				if "sign" in mn: r_sign_st.append_from(rt_m, si, rxf)
				else: hw_steel_st.append_from(rt_m, si, rxf)
		var rfm := StandardMaterial3D.new()
		rfm.albedo_texture = load("res://reboot/assets/textures/props/highway_route_sign.png")
		rfm.roughness = 0.42; rfm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var rf_mi := MeshInstance3D.new(); rf_mi.name = "RouteTrussSign"; rf_mi.mesh = r_sign_st.commit(); rf_mi.material_override = rfm
		rf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(rf_mi)

	var hw_sm := hw_steel_st.commit()
	if hw_sm != null and hw_sm.get_surface_count() > 0:
		_steel_items.append({"mesh": hw_sm, "surf": 0, "xf": Transform3D.IDENTITY, "tint": Color(0.48, 0.50, 0.54)})


func _build_gantry_light_pods(g: Node3D, gm: Mesh, si: int) -> void:
	_gantry_pod_mats.clear()
	var arr := gm.surface_get_arrays(si)
	if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
		return
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var pod_xs := [-4.0, -2.0, 0.0, 2.0, 4.0]
	var sts: Array[SurfaceTool] = []
	for p in range(5):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts.append(st)
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(0.16, 0.94, 0.38)
		pm.emission_enabled = true
		pm.emission = Color(0.16, 0.94, 0.38)
		pm.emission_energy_multiplier = 2.8
		_gantry_pod_mats.append(pm)
	var tri_n := idxs.size() / 3 if not idxs.is_empty() else verts.size() / 3
	for t in range(tri_n):
		var i0 := idxs[t * 3] if not idxs.is_empty() else t * 3
		var i1 := idxs[t * 3 + 1] if not idxs.is_empty() else t * 3 + 1
		var i2 := idxs[t * 3 + 2] if not idxs.is_empty() else t * 3 + 2
		var cx := (verts[i0].x + verts[i1].x + verts[i2].x) / 3.0
		var best_p := 0; var best_d := 9999.0
		for p in range(5):
			var d := absf(cx - pod_xs[p])
			if d < best_d: best_d = d; best_p = p
		var st := sts[best_p]
		for vi in [i0, i1, i2]:
			if norms.size() == verts.size(): st.set_normal(norms[vi])
			if uvs.size() == verts.size(): st.set_uv(uvs[vi])
			st.add_vertex(verts[vi])
	for p in range(5):
		var m := sts[p].commit()
		if m != null and m.get_surface_count() > 0:
			var pmi := MeshInstance3D.new()
			pmi.name = "GantryPod_%d" % p
			pmi.mesh = m
			pmi.material_override = _gantry_pod_mats[p]
			pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pmi.visibility_range_end = 330.0
			g.add_child(pmi)


func _set_gantry_pods_state(lit_red_count: int, is_green: bool) -> void:
	for p in range(_gantry_pod_mats.size()):
		var pm := _gantry_pod_mats[p]
		if is_green:
			pm.albedo_color = Color(0.16, 0.96, 0.40)
			pm.emission = Color(0.16, 0.96, 0.40)
			pm.emission_energy_multiplier = 3.2
		elif p < lit_red_count:
			pm.albedo_color = Color(1.0, 0.14, 0.10)
			pm.emission = Color(1.0, 0.10, 0.08)
			pm.emission_energy_multiplier = 3.6
		else:
			pm.albedo_color = Color(0.18, 0.06, 0.06)
			pm.emission = Color(0.18, 0.04, 0.04)
			pm.emission_energy_multiplier = 0.25


func _build_boulders_chunked() -> void:
	# Artist-made CC0 Poly Haven boulders (01/02/03, ~400 tris each) sharing canyon_rock PBR maps!
	# Merged directly into CanyonCliffs_All (-1 draw call everywhere!) with white vertex AO safety.
	var b_meshes: Array[Mesh] = []
	for bp in [
		"res://reboot/assets/models/boulders/ph_boulder_01.glb",
		"res://reboot/assets/models/boulders/ph_boulder_02.glb",
		"res://reboot/assets/models/boulders/ph_boulder_03.glb",
	]:
		var m := _extract_first_mesh(load(bp) as PackedScene)
		if m != null:
			b_meshes.append(m)
	if b_meshes.is_empty(): return

	var rng := RandomNumberGenerator.new(); rng.seed = 202707
	var hw := ROAD_WIDTH * 0.5
	var b_xfs: Array[Transform3D] = []
	var b_idxs: Array[int] = []
	for i in range(0, SAMPLE_N, 6):
		var s := _s_dist[i]
		if s >= TUNNEL_START_S - 6.0 and s <= TUNNEL_END_S + 6.0: continue
		if s >= BRIDGE_START_S - 18.0 and s <= BRIDGE_END_S + 18.0: continue
		var c := _pts[i]; var r := _right[i]
		for side: float in [-1.0, 1.0]:
			if side < 0.0 and s > 4.0 and s < 98.0: continue # keep grandstand clear
			var cnt := 1 if rng.randf() < 0.85 else 0
			if (s > 160.0 and s < 395.0) or (s > 720.0 and s < 990.0) or (s < 110.0 and side > 0.0):
				cnt = 2
			for _k in range(cnt):
				var off := hw + rng.randf_range(3.3, 9.6)
				var h := _terrain_y(s, side, off)
				var pos := c + r * (side * off) + Vector3.UP * (h - rng.randf_range(0.45, 0.82))
				var sc := rng.randf_range(1.05, 2.25)
				var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.14, 0.14))
				b_xfs.append(Transform3D(b.scaled(Vector3(sc, sc * rng.randf_range(0.65, 1.02), sc * rng.randf_range(0.8, 1.22))), pos))
				b_idxs.append(rng.randi() % b_meshes.size())

	# Anchor heavy sandstone boulders tightly around BOTH tunnel portal flanks + Start Gantry/Sweeper right bank!
	for ps: float in [TUNNEL_START_S - 2.5, TUNNEL_END_S + 2.5]:
		var pc := sample_center(ps); var pr := sample_right(ps)
		for side: float in [-1.0, 1.0]:
			for bi in range(4):
				var off := hw + 5.2 + float(bi) * 3.4
				var pos := pc + pr * (side * off) + Vector3.UP * (-0.5 + float(bi) * 0.45)
				var sc := rng.randf_range(2.6, 4.2)
				var b := Basis(Vector3.UP, rng.randf() * TAU)
				b_xfs.append(Transform3D(b.scaled(Vector3(sc, sc * 0.85, sc * 1.02)), pos))
				b_idxs.append(bi % b_meshes.size())

	for hp in [
		{"s": 808.0, "side": 1.0, "off": hw + 3.6, "sc": 1.55},
		{"s": 824.0, "side": 1.0, "off": hw + 4.4, "sc": 1.85},
		{"s": 842.0, "side": 1.0, "off": hw + 3.8, "sc": 1.45},
		{"s": _total_len - 22.0, "side": 1.0, "off": hw + 4.2, "sc": 1.45},
		{"s": 16.0, "side": 1.0, "off": hw + 4.0, "sc": 1.35},
	]:
		var hs: float = float(hp["s"]); var hside: float = float(hp["side"]); var hoff: float = float(hp["off"])
		var hh := _terrain_y(hs, hside, hoff)
		var hpos := sample_center(hs) + sample_right(hs) * (hside * hoff) + Vector3.UP * (hh - 0.52)
		var hsc: float = float(hp["sc"])
		b_xfs.append(Transform3D(Basis(Vector3.UP, hs * 0.13).scaled(Vector3(hsc, hsc * 0.72, hsc * 1.1)), hpos))
		b_idxs.append(int(hs) % b_meshes.size())

	if not b_xfs.is_empty():
		for bi in range(b_xfs.size()):
			_rock_items.append({"mesh": b_meshes[b_idxs[bi]], "surf": 0, "xf": b_xfs[bi], "tint": Color(0.95, 0.90, 0.85)})


func _build_desert_scrub_chunked() -> void:
	# Pass 09 — Richer Alpha-Cutout Mojave Desert Scrub & Agave Clumps (dense 3D roadside framing!)
	var s_meshes: Array[Mesh] = []
	for sp in [
		"res://reboot/assets/models/desert_props/desert_scrub_v2_a.glb",
		"res://reboot/assets/models/desert_props/desert_scrub_v2_b.glb",
	]:
		var m := _extract_first_mesh(load(sp) as PackedScene)
		if m != null:
			s_meshes.append(m)
	if s_meshes.is_empty(): return

	var scrub_m := StandardMaterial3D.new()
	scrub_m.albedo_texture = load("res://reboot/assets/textures/props/desert_scrub_card.png")
	scrub_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	scrub_m.alpha_scissor_threshold = 0.42
	scrub_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	scrub_m.vertex_color_use_as_albedo = true
	scrub_m.roughness = 0.94
	scrub_m.metallic = 0.0
	scrub_m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var rng := RandomNumberGenerator.new(); rng.seed = 202709
	var hw := ROAD_WIDTH * 0.5
	var scrub_st := SurfaceTool.new(); scrub_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, SAMPLE_N, 2):
		var s := _s_dist[i]
		if s >= TUNNEL_START_S - 6.0 and s <= TUNNEL_END_S + 6.0: continue
		if s >= BRIDGE_START_S - 18.0 and s <= BRIDGE_END_S + 18.0: continue
		var c := _pts[i]; var r := _right[i]
		for side: float in [-1.0, 1.0]:
			if side < 0.0 and s > 4.0 and s < 98.0: continue
			var s_cnt := 1 if rng.randf() < 0.90 else 0
			if (s > 720.0 and s < 995.0) or (s > 130.0 and s < 410.0) or (s < 120.0 and side > 0.0):
				s_cnt = 2
			for sk in range(s_cnt):
				var off := hw + (rng.randf_range(2.3, 5.2) if sk == 0 else rng.randf_range(4.8, 10.6))
				var h := _terrain_y(s, side, off)
				var pos := c + r * (side * off) + Vector3.UP * (h - 0.16)
				var sc := rng.randf_range(0.92, 1.56)
				var b := Basis(Vector3.UP, rng.randf() * TAU)
				var sm := s_meshes[(i + sk) % s_meshes.size()]
				scrub_st.append_from(sm, 0, Transform3D(b.scaled(Vector3(sc, sc * rng.randf_range(0.84, 1.18), sc)), pos))

	var sm_out := scrub_st.commit()
	if sm_out != null and sm_out.get_surface_count() > 0:
		_add_mesh("DesertScrub_All", sm_out, scrub_m)


func _build_joshua_trees_chunked() -> void:
	# Pass 09 — Iconic Twisted Mojave Joshua Trees along desert highway shoulders (batched 2 materials!)
	var jt_meshes: Array[Mesh] = []
	for jp in [
		"res://reboot/assets/models/desert_props/joshua_tree_a.glb",
		"res://reboot/assets/models/desert_props/joshua_tree_b.glb",
	]:
		var m := _extract_first_mesh(load(jp) as PackedScene)
		if m != null:
			jt_meshes.append(m)
	if jt_meshes.is_empty(): return

	var bark_m := StandardMaterial3D.new()
	bark_m.albedo_texture = load("res://reboot/assets/textures/props/desert_bark_wood.png")
	bark_m.vertex_color_use_as_albedo = true; bark_m.roughness = 0.94
	bark_m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var leaf_m := StandardMaterial3D.new()
	leaf_m.albedo_texture = load("res://reboot/assets/textures/props/joshua_rosette_card.png")
	leaf_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaf_m.alpha_scissor_threshold = 0.40
	leaf_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf_m.vertex_color_use_as_albedo = true; leaf_m.roughness = 0.88
	leaf_m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var rng := RandomNumberGenerator.new(); rng.seed = 202799
	var hw := ROAD_WIDTH * 0.5
	var bark_st: SurfaceTool = _wood_bark_st if _wood_bark_st != null else SurfaceTool.new()
	if _wood_bark_st == null:
		bark_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf_st := SurfaceTool.new(); leaf_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(0, SAMPLE_N, 4):
		var s := _s_dist[i]
		if s >= TUNNEL_START_S - 12.0 and s <= TUNNEL_END_S + 12.0: continue
		if s >= BRIDGE_START_S - 22.0 and s <= BRIDGE_END_S + 22.0: continue
		var c := _pts[i]; var r := _right[i]
		for side: float in [-1.0, 1.0]:
			if side < 0.0 and s > 2.0 and s < 104.0: continue # keep grandstand open
			if rng.randf() > 0.68: continue
			var off := hw + rng.randf_range(4.2, 14.5)
			var h := _terrain_y(s, side, off)
			var pos := c + r * (side * off) + Vector3.UP * (h - 0.28)
			var sc := rng.randf_range(0.82, 1.28)
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.06, 0.06))
			var xf := Transform3D(b.scaled(Vector3(sc, sc * rng.randf_range(0.88, 1.15), sc)), pos)
			var jm := jt_meshes[rng.randi() % jt_meshes.size()]
			for si in range(jm.get_surface_count()):
				var mn := jm.surface_get_material(si).resource_name.to_lower() if jm.surface_get_material(si) != null else ""
				if "rosette" in mn or "leaf" in mn:
					leaf_st.append_from(jm, si, xf)
				else:
					bark_st.append_from(jm, si, xf)

	# Explicitly place hero framing Joshua trees at Start Gantry & Canyon Sweeper foreground!
	for hjt in [
		{"s": _total_len - 16.0, "side": 1.0, "off": hw + 5.2, "sc": 1.24, "yaw": 0.45, "idx": 0},
		{"s": 14.0, "side": 1.0, "off": hw + 5.8, "sc": 1.28, "yaw": 1.85, "idx": 1},
		{"s": 814.0, "side": 1.0, "off": hw + 4.8, "sc": 1.32, "yaw": 2.25, "idx": 0},
		{"s": 838.0, "side": -1.0, "off": hw + 5.4, "sc": 1.18, "yaw": 0.80, "idx": 1},
	]:
		var hs: float = float(hjt["s"])
		var hside: float = float(hjt["side"])
		var hoff: float = float(hjt["off"])
		var hh := _terrain_y(hs, hside, hoff)
		var hpos := sample_center(hs) + sample_right(hs) * (hside * hoff) + Vector3.UP * (hh - 0.30)
		var hxf := Transform3D(Basis(Vector3.UP, float(hjt["yaw"])).scaled(Vector3.ONE * float(hjt["sc"])), hpos)
		var hjm := jt_meshes[int(hjt["idx"]) % jt_meshes.size()]
		for si in range(hjm.get_surface_count()):
			var mn := hjm.surface_get_material(si).resource_name.to_lower() if hjm.surface_get_material(si) != null else ""
			if "rosette" in mn or "leaf" in mn: leaf_st.append_from(hjm, si, hxf)
			else: bark_st.append_from(hjm, si, hxf)

	var l_mesh := leaf_st.commit()
	if l_mesh != null and l_mesh.get_surface_count() > 0:
		var lmi := MeshInstance3D.new(); lmi.name = "JoshuaTreesLeaves"; lmi.mesh = l_mesh; lmi.material_override = leaf_m
		lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(lmi)


func _merge_items_to_array_mesh(items: Array) -> ArrayMesh:
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	var out_uv := PackedVector2Array()
	var out_c := PackedColorArray()
	var out_idx := PackedInt32Array()
	for it in items:
		var mesh: Mesh = it["mesh"] as Mesh
		if mesh == null: continue
		var si: int = int(it["surf"])
		if si < 0 or si >= mesh.get_surface_count(): continue
		var arr := mesh.surface_get_arrays(si)
		if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null: continue
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var vc := verts.size()
		if vc == 0: continue
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var xf: Transform3D = it["xf"] as Transform3D
		var tint: Color = it["tint"] as Color
		var nb := xf.basis.inverse().transposed()
		var has_n := norms.size() == vc
		var has_uv := uvs.size() == vc
		var has_c := cols.size() == vc
		var base_v := out_v.size()
		out_v.resize(base_v + vc)
		out_n.resize(base_v + vc)
		out_uv.resize(base_v + vc)
		out_c.resize(base_v + vc)
		for vi in range(vc):
			out_v[base_v + vi] = xf * verts[vi]
			out_n[base_v + vi] = (nb * norms[vi]).normalized() if has_n else Vector3.UP
			out_uv[base_v + vi] = uvs[vi] if has_uv else Vector2.ZERO
			var sc := cols[vi] if has_c else Color.WHITE
			out_c[base_v + vi] = Color(sc.r * tint.r, sc.g * tint.g, sc.b * tint.b, 1.0)
		var base_i := out_idx.size()
		if not idxs.is_empty():
			out_idx.resize(base_i + idxs.size())
			for k in range(idxs.size()):
				out_idx[base_i + k] = base_v + idxs[k]
		else:
			out_idx.resize(base_i + vc)
			for k in range(vc):
				out_idx[base_i + k] = base_v + k
	if out_v.is_empty() or out_idx.is_empty():
		return null
	var packed := []
	packed.resize(Mesh.ARRAY_MAX)
	packed[Mesh.ARRAY_VERTEX] = out_v
	packed[Mesh.ARRAY_NORMAL] = out_n
	packed[Mesh.ARRAY_TEX_UV] = out_uv
	packed[Mesh.ARRAY_COLOR] = out_c
	packed[Mesh.ARRAY_INDEX] = out_idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, packed)
	return am


func _commit_shared_batches() -> void:
	var cm_all := _merge_items_to_array_mesh(_conc_items)
	if cm_all != null:
		var curb_mat := _make_concrete_mat(true, Vector3(1.0, 1.0, 1.0))
		curb_mat.albedo_color = Color(1.02, 0.96, 0.88)
		curb_mat.roughness = 0.86
		_add_mesh("TrackConcrete_All", cm_all, curb_mat)
	_conc_items.clear()

	var sm_all := _merge_items_to_array_mesh(_steel_items)
	if sm_all != null:
		var steel_all_m := _make_steel_mat(Color(0.84, 0.84, 0.86), 0.74, 0.36)
		steel_all_m.vertex_color_use_as_albedo = true
		steel_all_m.normal_scale = 0.56
		steel_all_m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_add_mesh("TrackSteel_All", sm_all, steel_all_m)
	_steel_items.clear()

	var rm_all := _merge_items_to_array_mesh(_rock_items)
	if rm_all != null and _canyon_mat != null:
		_add_mesh("CanyonCliffs_All", rm_all, _canyon_mat)
	_rock_items.clear()

	if _wood_bark_st != null:
		var wm := StandardMaterial3D.new()
		wm.albedo_texture = load("res://reboot/assets/textures/props/desert_bark_wood.png")
		wm.vertex_color_use_as_albedo = true; wm.roughness = 0.94
		wm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var bm := _wood_bark_st.commit()
		if bm != null and bm.get_surface_count() > 0:
			var bmi := MeshInstance3D.new(); bmi.name = "JoshuaTreesBark"; bmi.mesh = bm; bmi.material_override = wm
			bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(bmi)
		_wood_bark_st = null


func _spawn_mm(nm: String, mesh: Mesh, mat: Material, xfs: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new(); mmi.name = nm; mmi.multimesh = mm; mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


func _add_mesh(nm: String, mesh: ArrayMesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm; mi.mesh = mesh; mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_nitro_pickups() -> void:
	var pm := _extract_first_mesh(load("res://reboot/assets/models/pickups/nitro_pickup_bob.glb") as PackedScene)
	if pm == null:
		push_error("Missing nitro_pickup_bob.glb!")
		return
	# 16 strategic floating glowing Nitro Canisters across straights, apexes, tunnel & bridge!
	# is_gold = true (+75% Nitro, amber-gold glow), else Cyan (+35% Nitro)
	var specs := [
		{"s": 135.0, "lat": -2.4, "gold": false},
		{"s": 265.0, "lat":  2.8, "gold": true},
		{"s": 378.0, "lat": -1.8, "gold": false},
		{"s": 495.0, "lat": -2.6, "gold": false},
		{"s": 548.0, "lat":  2.2, "gold": true},
		{"s": 660.0, "lat":  0.0, "gold": false},
		{"s": 775.0, "lat": -2.2, "gold": false},
		{"s": 832.0, "lat":  2.4, "gold": true},
		{"s": 945.0, "lat": -1.6, "gold": false},
		{"s": 1072.0, "lat": -2.6, "gold": false},
		{"s": 1152.0, "lat":  2.4, "gold": true},
		{"s": 1228.0, "lat":  0.0, "gold": false},
		{"s": 1355.0, "lat": -2.8, "gold": false},
		{"s": 1480.0, "lat":  2.2, "gold": true},
		{"s": 1620.0, "lat": -1.8, "gold": false},
		{"s": 1755.0, "lat":  2.0, "gold": false},
	]
	_pickups.clear()
	var shell_st := SurfaceTool.new(); shell_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var core_st := SurfaceTool.new(); core_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for si in range(pm.get_surface_count()):
		var mn := pm.surface_get_material(si).resource_name.to_lower() if pm.surface_get_material(si) != null else ""
		if "core" in mn:
			core_st.append_from(pm, si, Transform3D.IDENTITY)
		else:
			shell_st.append_from(pm, si, Transform3D.IDENTITY)
	var shell_m := shell_st.commit()
	var core_m := core_st.commit()
	if core_m == null or core_m.get_surface_count() == 0:
		core_m = shell_m

	var s_mat := StandardMaterial3D.new()
	s_mat.vertex_color_use_as_albedo = true
	s_mat.metallic = 0.72
	s_mat.roughness = 0.20
	var c_mat := StandardMaterial3D.new()
	c_mat.vertex_color_use_as_albedo = true
	c_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var n := specs.size()
	var mm_s := MultiMesh.new(); mm_s.transform_format = MultiMesh.TRANSFORM_3D; mm_s.use_colors = true; mm_s.mesh = shell_m; mm_s.instance_count = n
	var mm_c := MultiMesh.new(); mm_c.transform_format = MultiMesh.TRANSFORM_3D; mm_c.use_colors = true; mm_c.mesh = core_m; mm_c.instance_count = n
	for i in range(n):
		var sp: Dictionary = specs[i]
		var ps := float(sp["s"])
		var plat := float(sp["lat"])
		var pos := sample_center(ps) + sample_right(ps) * plat + Vector3.UP * 0.92
		var is_gold := bool(sp["gold"])
		_pickups.append({"s": ps, "lat": plat, "pos": pos, "gold": is_gold, "collected": false, "phase": float(i) * 0.9})
		var xf := Transform3D(Basis.IDENTITY, pos)
		mm_s.set_instance_transform(i, xf)
		mm_c.set_instance_transform(i, xf)
		mm_s.set_instance_color(i, Color(1.0, 0.86, 0.56) if is_gold else Color(0.76, 0.92, 1.0))
		mm_c.set_instance_color(i, Color(1.8, 1.25, 0.16) if is_gold else Color(0.18, 1.45, 1.85))
	_pickup_shell_mm = MultiMeshInstance3D.new(); _pickup_shell_mm.name = "NitroPickups_Shell"
	_pickup_shell_mm.multimesh = mm_s; _pickup_shell_mm.material_override = s_mat
	_pickup_shell_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pickup_shell_mm)
	_pickup_core_mm = MultiMeshInstance3D.new(); _pickup_core_mm.name = "NitroPickups_Core"
	_pickup_core_mm.multimesh = mm_c; _pickup_core_mm.material_override = c_mat
	_pickup_core_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pickup_core_mm)


func _respawn_pickups() -> void:
	for pk in _pickups:
		pk["collected"] = false


func _update_pickups(dt: float, player_pos: Vector3) -> void:
	if _pickup_shell_mm == null or _pickup_core_mm == null:
		return
	var mm_s := _pickup_shell_mm.multimesh
	var mm_c := _pickup_core_mm.multimesh
	var rot_t := _pulse_t * 2.2
	for i in range(_pickups.size()):
		var pk: Dictionary = _pickups[i]
		if bool(pk["collected"]):
			var hidden_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0, -50, 0))
			mm_s.set_instance_transform(i, hidden_xf)
			mm_c.set_instance_transform(i, hidden_xf)
			continue
		var bp: Vector3 = pk["pos"]
		if player_pos.distance_squared_to(bp) < 6.8: # ~2.6m generous high-speed pickup hitbox!
			pk["collected"] = true
			var is_gold := bool(pk["gold"])
			if player_car != null:
				player_car.call("add_nitro", 0.75 if is_gold else 0.35)
			if hud != null:
				hud.call("push_callout", "SUPER NITRO!" if is_gold else "NITRO PICKUP", "+75%" if is_gold else "+35%", Color(1.0, 0.84, 0.14) if is_gold else Color(0.24, 0.94, 1.0), 1.8)
			continue
		var ph := float(pk["phase"])
		var bob := sin(rot_t * 1.4 + ph) * 0.14
		var b := Basis(Vector3.UP, rot_t + ph)
		var xf := Transform3D(b, bp + Vector3.UP * bob)
		mm_s.set_instance_transform(i, xf)
		mm_c.set_instance_transform(i, xf)


func _build_bump_sparks() -> void:
	var qm := QuadMesh.new(); qm.size = Vector2(0.18, 0.18)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(1.0, 0.78, 0.24, 0.95)
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = qm; mm.instance_count = 6
	for i in range(6):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0, -50, 0)))
	_spark_mm = MultiMeshInstance3D.new(); _spark_mm.name = "BumpSparks"
	_spark_mm.multimesh = mm; _spark_mm.material_override = sm
	_spark_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spark_mm)


func _spawn_ai_rivals() -> void:
	for a in ai_racers:
		if is_instance_valid(a): a.queue_free()
	ai_racers.clear()
	all_racers.clear()
	if player_car != null:
		all_racers.append(player_car)
	var ai_script := load("res://reboot/scripts/ai_racer.gd") as Script
	if ai_script == null:
		return
	_shared_cone_mesh = player_car.call("_make_exhaust_cone_mesh") if player_car != null else ArrayMesh.new()
	_shared_nitro_shader = load("res://reboot/shaders/nitro_flame.gdshader") as Shader
	var ao_tex: Texture2D = GameState.get_contact_ao_texture()
	# Pick 5 distinct rival models from the remaining cars in roster!
	var rivals: Array[String] = []
	for cid in GameState.CAR_ORDER:
		if cid != GameState.selected_car:
			rivals.append(cid)
		if rivals.size() >= 5:
			break
	for i in range(rivals.size()):
		var ai := ai_script.new() as Node3D
		ai.name = "AIRacer_%d_%s" % [i, rivals[i]]
		add_child(ai)
		ai.call("setup", self, rivals[i], i, 0.0, 0.0, _shared_cone_mesh, ao_tex, _shared_nitro_shader)
		ai_racers.append(ai)
		all_racers.append(ai)


func _setup_starting_grid() -> void:
	# Staggered 3x2 motorsport grid behind Start/Finish line (s=0). Player starts P6 left or P5 wide so ALL 6 cars read cleanly!
	var grid_slots := [
		{"off": 8.0,  "lat": -3.2}, # P1
		{"off": 11.5, "lat":  3.2}, # P2
		{"off": 16.0, "lat": -0.6}, # P3 (staggered middle-left for dramatic 6-car vista!)
		{"off": 19.5, "lat":  4.1}, # P4
		{"off": 24.5, "lat": -2.8}, # P5 (Player!)
		{"off": 28.0, "lat":  2.8}, # P6
	]
	_respawn_pickups()
	var ai_slot_order := [0, 1, 2, 3, 5]
	for i in range(ai_racers.size()):
		var sl: Dictionary = grid_slots[ai_slot_order[i]]
		ai_racers[i].call("set_grid_state", _total_len - float(sl["off"]), float(sl["lat"]), 0.0)
	if player_car != null:
		var psl: Dictionary = grid_slots[4]
		player_car.call("reset_for_race", _total_len - float(psl["off"]), float(psl["lat"]))
	race_time = 0.0
	lap_start_time = 0.0
	best_lap_time = 0.0
	_last_player_lap = 0
	_last_player_pos = 5
	_countdown_t = 0.0
	_last_cd_step = -1
	_go_banner_done = false
	_bump_nudge = 0.0
	_bump_nudge_tgt = 0.0
	_contact_sides.clear()
	_victory_cam_t = 0.0
	paused = false
	get_tree().paused = false
	if hud != null:
		hud.call("hide_results")
		hud.call("set_paused", false)
		hud.call("clear_banner")
	if skip_countdown:
		race_state = RaceState.RACING
		if player_car != null: player_car.set("controls_locked", false)
		_set_gantry_pods_state(5, true)
	else:
		race_state = RaceState.COUNTDOWN
		if player_car != null: player_car.set("controls_locked", true)
		_set_gantry_pods_state(1, false)


func _restart_race() -> void:
	_setup_starting_grid()
	_snap_camera()


func _toggle_pause() -> void:
	if race_state == RaceState.FINISHED:
		return
	paused = not paused
	if hud != null:
		hud.call("set_paused", paused)


func _compute_player_pos() -> int:
	if player_car == null: return 1
	var p_d: float = float(player_car.call("total_dist"))
	var rank := 1
	for ai in ai_racers:
		if ai != null and float(ai.call("total_dist")) > p_d:
			rank += 1
	return rank


func _resolve_car_bumps(dt: float) -> void:
	if player_car == null: return
	var hw_road := ROAD_WIDTH * 0.5 - 1.4
	var ps := float(player_car.get("car_s"))
	var plat := float(player_car.get("car_lat"))
	var pw := float(player_car.get("half_w"))
	var pl := float(player_car.get("half_l"))
	var active_keys: Dictionary = {}

	for idx in range(ai_racers.size()):
		var ai: Node3D = ai_racers[idx]
		if ai == null: continue
		var as_pos := float(ai.get("car_s"))
		var ds := as_pos - ps
		if ds > _total_len * 0.5: ds -= _total_len
		elif ds < -_total_len * 0.5: ds += _total_len
		var min_l := pl + float(ai.get("half_l"))
		var alat := float(ai.get("car_lat"))
		var dlat := alat - plat
		var min_w := pw + float(ai.get("half_w")) + 0.14
		var ckey := "P_%d" % idx
		if absf(ds) < min_l and absf(dlat) < min_w:
			active_keys[ckey] = true
			# Latch contact side so push_dir NEVER ping-pongs left/right frame-to-frame!
			if not _contact_sides.has(ckey):
				_contact_sides[ckey] = 1.0 if dlat >= 0.0 else -1.0
			var push_dir: float = float(_contact_sides[ckey])
			var overlap := min_w - absf(dlat)
			var is_nose_tail := (absf(ds) > min_l * 0.62 and absf(dlat) < min_w * 0.55)
			if is_nose_tail:
				# Smooth longitudinal speed exchange + gentle lateral slide instead of 0.8m teleport!
				var p_spd := float(player_car.get("car_speed"))
				var a_spd := float(ai.get("car_speed"))
				if ds > 0.0:
					# Player rear-ended AI ahead -> nudge AI forward slightly, trim player slightly
					ai.set("car_speed", maxf(a_spd, p_spd * 0.96))
					player_car.set("car_speed", minf(p_spd, a_spd * 1.02))
				else:
					# AI caught player's tail -> AI backs off smoothly and shifts wide!
					ai.set("car_speed", minf(a_spd, p_spd * 0.92))
					ai.set("target_lat", clampf(plat + push_dir * (min_w + 1.4), -hw_road, hw_road))
				var gentle := minf(overlap * 0.15, 0.08)
				ai.set("car_lat", clampf(alat + push_dir * gentle, -hw_road, hw_road))
				_bump_nudge_tgt = clampf(-push_dir * 0.025, -0.04, 0.04)
			else:
				# Side-by-side rub: smooth capped separation (max 0.10 m/frame -> zero screen snap!)
				var step_lat := minf(overlap * 0.35, 0.10)
				player_car.set("car_lat", clampf(plat - push_dir * step_lat * 0.35, -hw_road, hw_road))
				ai.set("car_lat", clampf(alat + push_dir * step_lat * 0.65, -hw_road, hw_road))
				player_car.call("apply_bump", -push_dir * 0.95, 0.992)
				ai.call("apply_bump", push_dir * 1.85, 0.985)
				_bump_nudge_tgt = clampf(-push_dir * 0.042, -0.05, 0.05)
				plat = float(player_car.get("car_lat"))
			_spark_pos = (player_car.global_position + ai.global_position) * 0.5 + Vector3.UP * 0.55
			_spark_life = 0.22

	# AI-vs-AI soft lateral separation so rivals never clip inside each other!
	for i in range(ai_racers.size()):
		var a1: Node3D = ai_racers[i]
		if a1 == null: continue
		var s1 := float(a1.get("car_s"))
		var l1 := float(a1.get("car_lat"))
		for j in range(i + 1, ai_racers.size()):
			var a2: Node3D = ai_racers[j]
			if a2 == null: continue
			var ds := float(a2.get("car_s")) - s1
			if ds > _total_len * 0.5: ds -= _total_len
			elif ds < -_total_len * 0.5: ds += _total_len
			var ml := float(a1.get("half_l")) + float(a2.get("half_l"))
			var l2 := float(a2.get("car_lat"))
			var dl := l2 - l1
			var mw := float(a1.get("half_w")) + float(a2.get("half_w")) + 0.12
			if absf(ds) < ml and absf(dl) < mw:
				var ck := "A_%d_%d" % [i, j]
				active_keys[ck] = true
				if not _contact_sides.has(ck):
					_contact_sides[ck] = 1.0 if dl >= 0.0 else -1.0
				var pd: float = float(_contact_sides[ck])
				var step_l := minf((mw - absf(dl)) * 0.30, 0.09)
				a1.set("car_lat", clampf(l1 - pd * step_l * 0.5, -hw_road, hw_road))
				a2.set("car_lat", clampf(l2 + pd * step_l * 0.5, -hw_road, hw_road))
				l1 = float(a1.get("car_lat"))

	for k in _contact_sides.keys():
		if not active_keys.has(k):
			_contact_sides.erase(k)

	if _spark_mm != null:
		var mm := _spark_mm.multimesh
		if _spark_life > 0.0:
			_spark_life = maxf(0.0, _spark_life - dt)
			for i in range(6):
				var off := Vector3(sin(float(i) * 2.1 + _pulse_t * 30.0) * 0.35, cos(float(i) * 1.7) * 0.25 + 0.1, sin(float(i) * 3.3) * 0.35)
				mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (_spark_life * 5.2)), _spark_pos + off))
		else:
			for i in range(6):
				mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0, -50, 0)))


func start_race_immediately() -> void:
	skip_countdown = true
	race_state = RaceState.RACING
	if player_car != null: player_car.set("controls_locked", false)
	_set_gantry_pods_state(5, true)


func _toggle_camera() -> void:
	_cam_mode = (_cam_mode + 1) % 2


func _go_back_to_garage() -> void:
	get_tree().change_scene_to_file(GameState.GARAGE_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_P:
			_toggle_pause()
		elif event.keycode == KEY_C:
			_toggle_camera()
		elif event.keycode == KEY_F3 and hud != null:
			hud.call("toggle_perf")
		elif event.keycode == KEY_R and paused:
			_restart_race()


func _snap_camera() -> void:
	if player_car == null or chase_cam == null: return
	var b := player_car.global_transform.basis
	var p := player_car.global_position
	_cam_back_cur = 4.85 if _cam_mode == 0 else 4.05
	_cam_up_cur = 1.54 if _cam_mode == 0 else 1.24
	_cam_look_lat = 0.0
	_cam_bank = 0.0
	chase_cam.look_at_from_position(p + b.z * _cam_back_cur + Vector3.UP * _cam_up_cur, p + (-b.z) * 7.2 + Vector3.UP * 0.66, Vector3.UP)
	chase_cam.fov = 57.0
	_cam_init = true


func _collect_outdoor_cull_nodes() -> void:
	# Close-range outdoor props occluded while deep inside the solid concrete tunnel walls!
	# Also collect tunnel interior props to cull when car is > 150m away from the tunnel!
	_outdoor_cull_nodes.clear()
	_tunnel_far_nodes.clear()
	_bridge_nodes.clear()
	_start_nodes.clear()
	_non_bridge_nodes.clear()
	for ch in get_children():
		if not (ch is Node3D): continue
		var nm := String(ch.name)
		if (
			nm.begins_with("Boulders_")
			or nm.begins_with("DesertScrub_")
			or nm.begins_with("CanyonCliffs_")
			or nm == "Guardrails"
			or nm == "TrackSteel_All"
			or nm == "CornerApexBlocks"
			or nm == "CornerChevronsCyan"
			or nm == "JerseyBarriers"
			or nm == "TireStacks"
			or nm == "HighwaySteelFrames"
			or nm == "LampHeads"
			or nm == "DesertUtilityPoles"
			or nm == "DesertPowerLines"
			or nm == "SponsorBoards"
			or nm == "RouteTrussSign"
			or nm == "JoshuaTreesBark"
			or nm == "JoshuaTreesLeaves"
			or nm == "MainGrandstand"
			or nm == "StartFinishGantry"
			or nm == "StartComplexConcrete"
			or nm == "StartComplexSteel"
		):
			_outdoor_cull_nodes.append(ch as Node3D)
		if nm.begins_with("Tunnel_") or nm == "CanyonPortalMountainWraps":
			_tunnel_far_nodes.append(ch as Node3D)
		if nm.begins_with("Bridge"):
			_bridge_nodes.append(ch as Node3D)
		if nm == "StartFinishGantry" or nm == "MainGrandstand" or nm == "JerseyBarriers":
			_start_nodes.append(ch as Node3D)
		if nm == "RouteTrussSign" or nm == "SponsorBoards" or nm == "TireStacks" or nm == "JerseyBarriers" or nm == "GravelShoulders":
			_non_bridge_nodes.append(ch as Node3D)


func _update_tunnel_lighting(cs: float) -> void:
	# Smooth 14m portal ramp: dark moody tunnel interior -> real sunlit exit naturally blows out!
	var enter_t := smoothstep(TUNNEL_START_S - 4.0, TUNNEL_START_S + 10.0, cs)
	var exit_t := 1.0 - smoothstep(TUNNEL_END_S - 12.0, TUNNEL_END_S + 2.0, cs)
	_tun_blend = clampf(enter_t * exit_t, 0.0, 1.0)
	var should_cull := (_tun_blend > 0.90 and cs > TUNNEL_START_S + 14.0 and cs < TUNNEL_END_S - 32.0)
	var far_from_tun := (cs < TUNNEL_START_S - 180.0 or cs > TUNNEL_END_S + 180.0)
	var far_from_br := (cs < 320.0 or cs > 1680.0)
	var far_from_sf := (cs > 360.0 and cs < _total_len - 380.0)
	var on_br := (cs > BRIDGE_START_S - 6.0 and cs < BRIDGE_END_S + 6.0)
	if should_cull != _tun_culled or far_from_sf != _sf_far_culled or on_br != _on_br_culled:
		_tun_culled = should_cull
		_sf_far_culled = far_from_sf
		_on_br_culled = on_br
		for nd in _outdoor_cull_nodes:
			if is_instance_valid(nd):
				nd.visible = not should_cull
		if not should_cull:
			if far_from_sf:
				for nd in _start_nodes:
					if is_instance_valid(nd): nd.visible = false
			if on_br:
				for nd in _non_bridge_nodes:
					if is_instance_valid(nd): nd.visible = false
	if far_from_tun != _tun_far_culled:
		_tun_far_culled = far_from_tun
		for nd in _tunnel_far_nodes:
			if is_instance_valid(nd):
				nd.visible = not far_from_tun
	if far_from_br != _br_far_culled:
		_br_far_culled = far_from_br
		for nd in _bridge_nodes:
			if is_instance_valid(nd):
				nd.visible = not far_from_br
	if world_env != null and world_env.environment != null:
		world_env.environment.ambient_light_energy = lerpf(_base_amb, 0.09, _tun_blend)
		world_env.environment.tonemap_exposure = lerpf(_base_exp, _base_exp + 0.12, _tun_blend)
	if sun_light != null:
		sun_light.light_energy = lerpf(_base_sun, 0.12, _tun_blend)
		# Inside the solid concrete roofed tunnel, SunLight casts zero visible shadows (car keeps RoadContactShadow!).
		# Disabling the 2048x2048 PCF5 shadow pass while roofed recovers ~2.6 ms (+12 FPS) on Intel HD 630!
		sun_light.shadow_enabled = (_tun_blend <= 0.72)
	if _exit_bloom_mat != null:
		var d_exit := TUNNEL_END_S - cs
		var in_tun_view := (cs >= TUNNEL_START_S - 4.0 and d_exit > 0.0)
		var b_fade := smoothstep(30.0, 58.0, d_exit) if in_tun_view else 0.0
		_exit_bloom_mat.albedo_color = Color(2.4 * b_fade, 2.2 * b_fade, 1.85 * b_fade, b_fade * 0.28)


func _process(delta: float) -> void:
	if player_car == null or chase_cam == null: return
	if paused:
		return
	var dt := minf(delta, 0.05)

	# Countdown 3 - 2 - 1 - GO! synced with 5 FIA gantry light pods
	if race_state == RaceState.COUNTDOWN:
		_countdown_t += dt
		var step := int(floor(_countdown_t / 0.85))
		if step != _last_cd_step:
			_last_cd_step = step
			if step == 0:
				_set_gantry_pods_state(2, false)
				if hud != null: hud.call("show_banner", "3", Color(1.0, 0.24, 0.16), 0.82, 108)
			elif step == 1:
				_set_gantry_pods_state(4, false)
				if hud != null: hud.call("show_banner", "2", Color(1.0, 0.58, 0.12), 0.82, 108)
			elif step == 2:
				_set_gantry_pods_state(5, false)
				if hud != null: hud.call("show_banner", "1", Color(1.0, 0.88, 0.12), 0.82, 108)
			elif step >= 3:
				_set_gantry_pods_state(5, true)
				race_state = RaceState.RACING
				player_car.set("controls_locked", false)
				if hud != null: hud.call("show_banner", "GO!", Color(0.20, 1.0, 0.44), 0.85, 114)
	elif race_state == RaceState.RACING:
		race_time += dt

	# UNIFIED SINGLE-CLOCK UPDATE: step player + 5 AI rivals with EXACT SAME dt!
	player_car.call("step", dt)
	var p_dist := float(player_car.call("total_dist"))
	var ai_active := (race_state != RaceState.COUNTDOWN)
	for ai in ai_racers:
		if ai != null:
			ai.call("step", dt, ai_active, all_racers, p_dist, TOTAL_LAPS, race_time)

	if race_state == RaceState.RACING:
		_resolve_car_bumps(dt)

	_pulse_t += dt
	if _chev_mat != null:
		var pulse := 0.78 + 0.22 * sin(_pulse_t * 5.2)
		_chev_mat.albedo_color = Color(0.55, 0.96, 1.0, pulse)

	var b := player_car.global_transform.basis
	var p := player_car.global_position
	var cs := float(player_car.get("car_s"))
	var nb := float(player_car.get("nitro_blend"))
	var spd := float(player_car.get("car_speed"))
	var steer := float(player_car.get("steer_val"))
	var gear := int(player_car.get("gear"))
	var nc := float(player_car.get("nitro_charge"))
	var n_on := bool(player_car.get("nitro_active"))
	var brk := bool(player_car.get("braking_now"))
	var drifting := bool(player_car.get("drift_active"))
	var drift_m := float(player_car.get("drift_meters"))
	var p_lap := int(player_car.get("lap"))

	if race_state == RaceState.RACING:
		_update_pickups(dt, p)
		# Lap progression check (note: grid spawns behind line at s = total_len - 23, so crossing s=0 into lap 1 starts Lap 1!)
		if p_lap > _last_player_lap:
			# Crossing start line the FIRST time off the grid is lap 1 (starting race) -> ignore lap time for < 12s!
			if race_time > 12.0:
				var lt := race_time - lap_start_time
				if best_lap_time <= 0.0 or lt < best_lap_time:
					best_lap_time = lt
				lap_start_time = race_time
				_respawn_pickups()
				if p_lap == TOTAL_LAPS:
					if hud != null: hud.call("show_banner", "FINAL LAP!", Color(1.0, 0.84, 0.14), 1.6, 68)
				elif p_lap > TOTAL_LAPS:
					race_state = RaceState.FINISHED
					player_car.set("finished", true)
					player_car.set("controls_locked", true)
					var fin_pos := _compute_player_pos()
					if hud != null:
						hud.call("show_results", fin_pos, race_time, best_lap_time, float(player_car.get("top_speed_kmh")), float(player_car.get("total_drift_m")))
			_last_player_lap = p_lap

		# Drift banked callout
		var dbs := int(player_car.get("drift_bank_serial"))
		if dbs != _last_drift_bank_serial:
			_last_drift_bank_serial = dbs
			if hud != null:
				hud.call("push_callout", "METERS DRIFTED", "%.1f m" % float(player_car.get("last_drift_banked")), Color(1.0, 0.88, 0.18), 2.1)

	# Position & Overtake callout
	var cur_pos := _compute_player_pos()
	if race_state == RaceState.RACING and race_time > 2.5 and cur_pos < _last_player_pos:
		if hud != null:
			hud.call("push_callout", "OVERTAKE!", "%d/%d POS" % [cur_pos, all_racers.size()], Color(0.28, 0.96, 1.0), 1.6)
	_last_player_pos = cur_pos

	if _road_mat != null:
		_road_mat.set_shader_parameter("car_world_pos", p)
		_road_mat.set_shader_parameter("car_fwd_dir", -b.z)
		_road_mat.set_shader_parameter("nitro_glow", nb)
		_road_mat.set_shader_parameter("brake_glow", 1.0 if brk else 0.0)

	_update_tunnel_lighting(cs)

	# Camera modes: heroic countdown sweep / steady chase cam / victory orbit!
	_bump_nudge_tgt = lerpf(_bump_nudge_tgt, 0.0, 1.0 - exp(-dt * 9.0))
	_bump_nudge = lerpf(_bump_nudge, _bump_nudge_tgt, 1.0 - exp(-dt * 14.0))
	if race_state == RaceState.FINISHED:
		_victory_cam_t += dt
		var ang := deg_to_rad(28.0) + _victory_cam_t * 0.42
		var vpos := p + Vector3(sin(ang) * 6.4, 2.05, cos(ang) * 6.4)
		chase_cam.look_at_from_position(vpos, p + Vector3.UP * 0.72, Vector3.UP)
		chase_cam.fov = lerpf(chase_cam.fov, 50.0, 1.0 - exp(-dt * 4.0))
	else:
		var back_tgt := (4.85 if _cam_mode == 0 else 4.05) + nb * 0.22
		var up_tgt := (1.54 if _cam_mode == 0 else 1.24) - nb * 0.02
		if race_state == RaceState.COUNTDOWN:
			back_tgt = 5.45
			up_tgt = 1.72
		_cam_back_cur = lerpf(_cam_back_cur, back_tgt, 1.0 - exp(-dt * 9.0))
		_cam_up_cur = lerpf(_cam_up_cur, up_tgt, 1.0 - exp(-dt * 9.0))
		# Asphalt 8 Drift Camera: when power-sliding, trail behind the TRACK tangent instead of rigidly locking behind the rear bumper
		# so the dramatic +/-18-24 deg tail-out slip angle reads unmistakably on screen!
		var d_ang := float(player_car.get("drift_angle"))
		_cam_yaw_blend = lerpf(_cam_yaw_blend, d_ang * 0.72, 1.0 - exp(-dt * 8.0))
		var cb_ref := b * Basis(Vector3.UP, _cam_yaw_blend)
		var cam_pos := p + cb_ref.z * _cam_back_cur + Vector3.UP * _cam_up_cur + cb_ref.x * _bump_nudge
		if nb > 0.1:
			_shake_t += dt * 42.0
			cam_pos += cb_ref.x * (sin(_shake_t * 1.9) * 0.0018 * nb) + cb_ref.y * (cos(_shake_t * 2.3) * 0.0012 * nb)

		_cam_look_lat = lerpf(_cam_look_lat, steer * 0.55, 1.0 - exp(-dt * 8.0))
		var cam_look := p + (-cb_ref.z) * 7.2 + cb_ref.x * _cam_look_lat + Vector3.UP * 0.66
		var bank_tgt := -steer * deg_to_rad(2.8) * clampf(spd / 35.0, 0.0, 1.0)
		_cam_bank = lerpf(_cam_bank, bank_tgt, 1.0 - exp(-dt * 7.5))

		chase_cam.look_at_from_position(cam_pos, cam_look, Vector3.UP)
		chase_cam.rotate_object_local(Vector3.FORWARD, _cam_bank)

		var base_fov := 57.0 + clampf(spd / 95.0, 0.0, 1.0) * 3.0
		chase_cam.fov = lerpf(chase_cam.fov, base_fov + nb * 12.0, 1.0 - exp(-dt * 9.0))
	_cam_init = true

	if hud != null:
		var lap_disp := maxi(1, mini(TOTAL_LAPS, p_lap)) if race_time > 10.0 else 1
		hud.call("update_race_hud", cur_pos, all_racers.size(), lap_disp, TOTAL_LAPS, race_time, drifting, drift_m)
		hud.call("update_telemetry", spd, gear, nc, n_on, dt)
