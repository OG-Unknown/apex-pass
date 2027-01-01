extends Node3D

## Stage 1 — Ultra-Smooth Locked 60+ FPS Bare Driving Sandbox
## Builds ONE wide (16m), flowing ~1.9 km closed motorsport circuit with ONLY 4 static meshes:
##   1. RoadRibbon (sandbox_asphalt.gdshader)
##   2. Curbs (single vertex-colored red/white FIA curb mesh)
##   3. Guardrails (brushed steel ribbons + posts merged into 1 mesh)
##   4. GroundApron (smooth dark-olive shoulder fading into golden horizon fog)
## Zero trees, ferns, grass, rocks, buildings, or AI cars!

const ROAD_WIDTH := 16.0
const SAMPLE_N := 360
const CURB_W := 1.05
const RAIL_OFFSET := 1.95

@onready var player_car: Node3D = $PlayerCar
@onready var chase_cam: Camera3D = $ChaseCamera
@onready var hud: CanvasLayer = $SandboxHUD

var _pts: Array[Vector3] = []
var _tan: Array[Vector3] = []
var _right: Array[Vector3] = []
var _up: Array[Vector3] = []
var _s_dist: Array[float] = []
var _total_len := 1900.0
var _controls: CanvasLayer = null
var _cam_mode := 0 # 0 = chase, 1 = close low chase
var _cam_pos := Vector3.ZERO
var _cam_look := Vector3.ZERO
var _cam_init := false


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if GameState.vsync_enabled else DisplayServer.VSYNC_DISABLED
	)
	_build_spline()
	_build_track_geometry()

	# Reuse existing mobile_controls.gd seamlessly!
	var mc_script := load("res://scripts/mobile_controls.gd") as Script
	if mc_script != null:
		_controls = mc_script.new()
		_controls.name = "MobileControls"
		add_child(_controls)
		_controls.call("set_auto_gas", GameState.auto_gas_default)
		_controls.call("set_control_mode", GameState.control_mode)
		_controls.connect("auto_gas_toggled", func(on: bool):
			GameState.auto_gas_default = on
		)

	if hud != null:
		hud.connect("garage_requested", _go_back_to_garage)
		hud.connect("camera_toggle_requested", _toggle_camera)

	if player_car != null:
		player_car.call("setup", self, _controls)
	_snap_camera()


func _build_spline() -> void:
	# Flowing closed motorsport loop (~1.9 km) with long sweeping corners & gentle elevation changes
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
	_pts.clear(); _tan.clear(); _right.clear(); _up.clear(); _s_dist.clear()
	var acc := 0.0
	for i in range(SAMPLE_N):
		var u := (float(i) / float(SAMPLE_N)) * float(nc)
		var seg: int = int(floor(u)) % nc
		var t: float = u - floor(u)
		var p0 := ctrl[(seg - 1 + nc) % nc]
		var p1 := ctrl[seg]
		var p2 := ctrl[(seg + 1) % nc]
		var p3 := ctrl[(seg + 2) % nc]
		var t2 := t * t; var t3 := t2 * t
		var pt := 0.5 * (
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
		_tan.append(f)
		_right.append(rt)
		_up.append(up)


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


func _build_track_geometry() -> void:
	var hw := ROAD_WIDTH * 0.5
	var road_st := SurfaceTool.new(); road_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curb_st := SurfaceTool.new(); curb_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_st := SurfaceTool.new(); rail_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var post_st := SurfaceTool.new(); post_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var apron_st := SurfaceTool.new(); apron_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var red_c := Color(0.76, 0.10, 0.08)
	var wht_c := Color(0.86, 0.87, 0.88)

	for i in range(SAMPLE_N):
		var j := (i + 1) % SAMPLE_N
		var c0 := _pts[i]; var c1 := _pts[j]
		var r0 := _right[i]; var r1 := _right[j]
		var u0 := _up[i]; var u1 := _up[j]
		var s0 := _s_dist[i]
		var s1 := _s_dist[j] if j > 0 else _total_len

		# 1. Asphalt Road Ribbon (CW front-face -> +UP normal under cull_back!)
		var l0 := c0 - r0 * hw; var ri0 := c0 + r0 * hw
		var l1 := c1 - r1 * hw; var ri1 := c1 + r1 * hw
		road_st.set_normal(u0); road_st.set_uv(Vector2(0.0, s0)); road_st.add_vertex(l0)
		road_st.set_normal(u1); road_st.set_uv(Vector2(0.0, s1)); road_st.add_vertex(l1)
		road_st.set_normal(u1); road_st.set_uv(Vector2(1.0, s1)); road_st.add_vertex(ri1)
		road_st.set_normal(u0); road_st.set_uv(Vector2(0.0, s0)); road_st.add_vertex(l0)
		road_st.set_normal(u1); road_st.set_uv(Vector2(1.0, s1)); road_st.add_vertex(ri1)
		road_st.set_normal(u0); road_st.set_uv(Vector2(1.0, s0)); road_st.add_vertex(ri0)

		# 2. Alternating Red/White FIA Curbs (single vertex-colored mesh!)
		var curb_col := red_c if (i % 2 == 0) else wht_c
		for side: float in [-1.0, 1.0]:
			var in0 := c0 + r0 * (side * hw) + u0 * 0.01
			var out0 := c0 + r0 * (side * (hw + CURB_W)) + u0 * 0.08
			var in1 := c1 + r1 * (side * hw) + u1 * 0.01
			var out1 := c1 + r1 * (side * (hw + CURB_W)) + u1 * 0.08
			if side < 0.0:
				curb_st.set_color(curb_col); curb_st.set_normal(u0); curb_st.add_vertex(out0)
				curb_st.set_color(curb_col); curb_st.set_normal(u1); curb_st.add_vertex(out1)
				curb_st.set_color(curb_col); curb_st.set_normal(u1); curb_st.add_vertex(in1)
				curb_st.set_color(curb_col); curb_st.set_normal(u0); curb_st.add_vertex(out0)
				curb_st.set_color(curb_col); curb_st.set_normal(u1); curb_st.add_vertex(in1)
				curb_st.set_color(curb_col); curb_st.set_normal(u0); curb_st.add_vertex(in0)
			else:
				curb_st.set_color(curb_col); curb_st.set_normal(u0); curb_st.add_vertex(in0)
				curb_st.set_color(curb_col); curb_st.set_normal(u1); curb_st.add_vertex(in1)
				curb_st.set_color(curb_col); curb_st.set_normal(u1); curb_st.add_vertex(out1)
				curb_st.set_color(curb_col); curb_st.set_normal(u0); curb_st.add_vertex(in0)
				curb_st.set_color(curb_col); curb_st.set_normal(u1); curb_st.add_vertex(out1)
				curb_st.set_color(curb_col); curb_st.set_normal(u0); curb_st.add_vertex(out0)

		# 3. Sleek Brushed Steel Guardrails (double-sided visual beam at edge + posts every 2 segments)
		for side: float in [-1.0, 1.0]:
			var ro := hw + RAIL_OFFSET
			var b0 := c0 + r0 * (side * ro) + u0 * 0.42
			var t0 := c0 + r0 * (side * ro) + u0 * 0.86
			var b1 := c1 + r1 * (side * ro) + u1 * 0.42
			var t1 := c1 + r1 * (side * ro) + u1 * 0.86
			var rn := -r0 * side
			rail_st.set_normal(rn); rail_st.add_vertex(b0)
			rail_st.set_normal(rn); rail_st.add_vertex(t0)
			rail_st.set_normal(rn); rail_st.add_vertex(t1)
			rail_st.set_normal(rn); rail_st.add_vertex(b0)
			rail_st.set_normal(rn); rail_st.add_vertex(t1)
			rail_st.set_normal(rn); rail_st.add_vertex(b1)
			if i % 2 == 0:
				var pbm := BoxMesh.new(); pbm.size = Vector3(0.11, 0.90, 0.11)
				var p_pos := c0 + r0 * (side * (ro + 0.08)) + u0 * 0.42
				post_st.append_from(pbm, 0, Transform3D(Basis.IDENTITY, p_pos))

		# 4. Wide Grounded Shoulder Apron sloping softly into horizon fog (zero floating track!)
		for side: float in [-1.0, 1.0]:
			var a_in0 := c0 + r0 * (side * (hw + CURB_W - 0.1)) + u0 * -0.02
			var a_out0 := c0 + r0 * (side * (hw + 95.0)) + Vector3.UP * -3.5
			var a_in1 := c1 + r1 * (side * (hw + CURB_W - 0.1)) + u1 * -0.02
			var a_out1 := c1 + r1 * (side * (hw + 95.0)) + Vector3.UP * -3.5
			if side < 0.0:
				apron_st.set_normal(Vector3.UP); apron_st.add_vertex(a_out0)
				apron_st.set_normal(Vector3.UP); apron_st.add_vertex(a_out1)
				apron_st.set_normal(Vector3.UP); apron_st.add_vertex(a_in1)
				apron_st.set_normal(Vector3.UP); apron_st.add_vertex(a_out0)
				apron_st.set_normal(Vector3.UP); apron_st.add_vertex(a_in1)
				apron_st.set_normal(Vector3.UP); apron_st.add_vertex(a_in0)
			else:
				apron_st.set_normal(Vector3.UP); apron_st.add_vertex(a_in0)
				apron_st.set_normal(Vector3.UP); apron_st.add_vertex(a_in1)
				apron_st.set_normal(Vector3.UP); apron_st.add_vertex(a_out1)
				apron_st.set_normal(Vector3.UP); apron_st.add_vertex(a_in0)
				apron_st.set_normal(Vector3.UP); apron_st.add_vertex(a_out1)
				apron_st.set_normal(Vector3.UP); apron_st.add_vertex(a_out0)

	# Commit all 4 static meshes (total track = 4 draw calls + 1 ground plane = 5!)
	var road_mat := ShaderMaterial.new()
	road_mat.shader = load("res://reboot/shaders/sandbox_asphalt.gdshader")
	road_mat.set_shader_parameter("road_width", ROAD_WIDTH)
	road_mat.set_shader_parameter("track_length", _total_len)
	_add_mesh("RoadRibbon", road_st.commit(), road_mat)

	var curb_mat := StandardMaterial3D.new()
	curb_mat.vertex_color_use_as_albedo = true
	curb_mat.roughness = 0.72
	_add_mesh("Curbs", curb_st.commit(), curb_mat)

	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.56, 0.60, 0.66)
	rail_mat.metallic = 0.85; rail_mat.roughness = 0.34
	rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh("Guardrails", rail_st.commit(), rail_mat)
	_add_mesh("GuardrailPosts", post_st.commit(), rail_mat)

	var apron_mat := StandardMaterial3D.new()
	apron_mat.albedo_color = Color(0.11, 0.145, 0.105)
	apron_mat.roughness = 0.96
	_add_mesh("GroundApron", apron_st.commit(), apron_mat)


func _add_mesh(nm: String, mesh: ArrayMesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _toggle_camera() -> void:
	_cam_mode = (_cam_mode + 1) % 2


func _go_back_to_garage() -> void:
	get_tree().change_scene_to_file(GameState.GARAGE_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_go_back_to_garage()
		elif event.keycode == KEY_C:
			_toggle_camera()


func _snap_camera() -> void:
	if player_car == null or chase_cam == null: return
	var b := player_car.global_transform.basis
	var p := player_car.global_position
	var back := 6.6 if _cam_mode == 0 else 5.2
	var up_h := 2.45 if _cam_mode == 0 else 1.55
	_cam_pos = p + b.z * back + Vector3.UP * up_h
	_cam_look = p + (-b.z) * 5.0 + Vector3.UP * 0.95
	chase_cam.look_at_from_position(_cam_pos, _cam_look, Vector3.UP)
	_cam_init = true


func _process(delta: float) -> void:
	if player_car == null or chase_cam == null: return
	var dt := minf(delta, 0.05)
	var b := player_car.global_transform.basis
	var p := player_car.global_position
	var nb := float(player_car.get("nitro_blend"))
	var spd := float(player_car.get("car_speed"))
	var gear := int(player_car.get("gear"))
	var nc := float(player_car.get("nitro_charge"))
	var n_on := bool(player_car.get("nitro_active"))

	var back := (6.6 if _cam_mode == 0 else 5.2) + nb * 0.55
	var up_h := (2.45 if _cam_mode == 0 else 1.55) - nb * 0.14
	var tgt_pos := p + b.z * back + Vector3.UP * up_h
	var tgt_look := p + (-b.z) * 5.5 + Vector3.UP * 0.92
	if not _cam_init:
		_cam_pos = tgt_pos; _cam_look = tgt_look; _cam_init = true
	else:
		var a := 1.0 - exp(-dt * 12.0)
		_cam_pos = _cam_pos.lerp(tgt_pos, a)
		_cam_look = _cam_look.lerp(tgt_look, a)

	chase_cam.look_at_from_position(_cam_pos, _cam_look, Vector3.UP)
	var base_fov := 56.0 + clampf(spd / 90.0, 0.0, 1.0) * 6.0
	chase_cam.fov = lerpf(chase_cam.fov, base_fov + nb * 12.0, 1.0 - exp(-dt * 8.0))

	if hud != null:
		hud.call("update_telemetry", spd, gear, nc, n_on, dt)
