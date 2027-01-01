extends Node3D

## Crisp Asphalt 8-Style Arcade Vehicle Controller
## Supports keyboard (W/A/S/D / Arrows, Space/Shift Nitro) AND existing mobile_controls.gd seamlessly!

@onready var tilt_pivot: Node3D = $TiltPivot
@onready var nitro_group: Node3D = $TiltPivot/NitroFlames

var track: Node3D = null
var audio: RaceAudio = null
var controls: CanvasLayer = null

var car_s := 18.0
var car_lat := 0.0
var car_speed := 0.0        # m/s
var car_heading := 0.0      # radians offset relative to track tangent
var steer_val := 0.0
var wheel_spin := 0.0
var pitch_angle := 0.0
var roll_angle := 0.0
var gear := 1
var max_gears := 7
var nitro_charge := 1.0     # starts full for instant sandbox fun!
var nitro_active := false
var nitro_blend := 0.0
var force_nitro := false    # used by verification screenshot script

var _max_spd := 85.0
var _accel := 18.0
var _brake := 28.0
var _wheels: Dictionary = {}
var _flames: Array[MeshInstance3D] = []
var _flame_mats: Array[ShaderMaterial] = []
var _car_node: Node3D = null
var _ao_quad: MeshInstance3D = null
var _prev_gear := 1


func setup(track_ref: Node3D, controls_ref: CanvasLayer) -> void:
	track = track_ref
	controls = controls_ref
	_build_vehicle()
	_setup_audio()
	_snap_to_track()


func _build_vehicle() -> void:
	if _car_node != null and is_instance_valid(_car_node):
		_car_node.queue_free()
	var cid := GameState.selected_car
	var meta := GameState.get_car_meta(cid)
	_max_spd = float(meta["top_kmh"]) / 3.6
	_accel = lerpf(15.0, 23.0, float(meta["stat_acc"]))
	_brake = 29.0

	_car_node = GameState.instantiate_hero_car(cid, true)
	_car_node.name = "HeroModel_" + cid
	tilt_pivot.add_child(_car_node)

	_wheels.clear()
	for wk in ["FL", "FR", "RL", "RR"]:
		var wn := _car_node.find_child("Wheel_" + wk, true, false)
		if wn is Node3D:
			_wheels[wk] = wn

	# Grounded contact AO shadow blob beneath tires/chassis
	if _ao_quad == null:
		_ao_quad = MeshInstance3D.new()
		var qm := QuadMesh.new(); qm.size = Vector2(2.35, 4.90)
		_ao_quad.mesh = qm
		var amat := StandardMaterial3D.new()
		amat.albedo_texture = GameState.get_contact_ao_texture()
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		amat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_ao_quad.material_override = amat
		_ao_quad.rotation.x = -PI * 0.5
		_ao_quad.position = Vector3(0.0, 0.032, 0.0)
		_ao_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ao_quad)

	# Build twin volumetric cyan plasma nitro cones anchored directly at exhaust bores!
	for f in _flames:
		if is_instance_valid(f): f.queue_free()
	_flames.clear(); _flame_mats.clear()
	var nshader := load("res://shaders/nitro_flame.gdshader") as Shader
	var cone_mesh := _make_exhaust_cone_mesh()
	var exhausts: Array = meta["exhausts"]
	for ex in exhausts:
		var fmi := MeshInstance3D.new()
		fmi.mesh = cone_mesh
		fmi.position = ex as Vector3
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fm := ShaderMaterial.new()
		fm.shader = nshader
		fm.set_shader_parameter("intensity", 0.0)
		fm.set_shader_parameter("backfire", 0.0)
		fmi.material_override = fm
		fmi.visible = false
		nitro_group.add_child(fmi)
		_flames.append(fmi)
		_flame_mats.append(fm)


func _make_exhaust_cone_mesh() -> ArrayMesh:
	# Open tapered cone extending from local Z = 0.0 (nozzle) to Z = 1.0 (plume tip)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 14
	var rings := 6
	for r in range(rings):
		var t0 := float(r) / float(rings)
		var t1 := float(r + 1) / float(rings)
		var rad0 := lerpf(0.095, 0.018, t0)
		var rad1 := lerpf(0.095, 0.018, t1)
		for s in range(segs):
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			var a0 := u0 * TAU; var a1 := u1 * TAU
			var p00 := Vector3(cos(a0) * rad0, sin(a0) * rad0, t0)
			var p10 := Vector3(cos(a1) * rad0, sin(a1) * rad0, t0)
			var p11 := Vector3(cos(a1) * rad1, sin(a1) * rad1, t1)
			var p01 := Vector3(cos(a0) * rad1, sin(a0) * rad1, t1)
			var n0 := Vector3(cos(a0), sin(a0), 0.1).normalized()
			var n1 := Vector3(cos(a1), sin(a1), 0.1).normalized()
			st.set_normal(n0); st.set_uv(Vector2(u0, t0)); st.add_vertex(p00)
			st.set_normal(n1); st.set_uv(Vector2(u1, t0)); st.add_vertex(p10)
			st.set_normal(n1); st.set_uv(Vector2(u1, t1)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, t0)); st.add_vertex(p00)
			st.set_normal(n1); st.set_uv(Vector2(u1, t1)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, t1)); st.add_vertex(p01)
	return st.commit()


func _setup_audio() -> void:
	audio = RaceAudio.new()
	audio.name = "RaceAudio"
	add_child(audio)
	audio.set_muted(false)


func _snap_to_track() -> void:
	if track == null: return
	var c: Vector3 = track.call("sample_center", car_s)
	var rt: Vector3 = track.call("sample_right", car_s)
	var f: Vector3 = track.call("sample_tangent", car_s)
	var u: Vector3 = track.call("sample_up", car_s)
	var b := Basis.looking_at(f, u) * Basis(Vector3.UP, -car_heading)
	global_transform = Transform3D(b, c + rt * car_lat + u * 0.015)


func _physics_process(delta: float) -> void:
	if track == null:
		return
	var dt := minf(delta, 0.05)

	# Unified Keyboard + Mobile Touch input
	var kb_steer := Input.get_axis("ui_left", "ui_right")
	if Input.is_key_pressed(KEY_A): kb_steer = -1.0
	if Input.is_key_pressed(KEY_D): kb_steer = 1.0
	var kb_gas := 1.0 if (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) else 0.0
	var kb_brk := 1.0 if (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) else 0.0
	var kb_nit := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_SHIFT)

	var t_steer := float(controls.get("steer_value")) if controls != null else 0.0
	var t_gas := float(controls.get("gas_value")) if controls != null else 0.0
	var t_brk := float(controls.get("brake_value")) if controls != null else 0.0
	var t_nit := bool(controls.get("nitro_pressed")) if controls != null else false
	var auto_gas := bool(controls.get("auto_gas_enabled")) if controls != null else GameState.auto_gas_default

	var in_steer := clampf(kb_steer + t_steer, -1.0, 1.0)
	var in_brk := maxf(kb_brk, t_brk)
	var in_gas := maxf(kb_gas, t_gas)
	if auto_gas and in_brk < 0.08:
		in_gas = 1.0

	var want_nit := (kb_nit or t_nit or force_nitro) and nitro_charge > 0.04 and in_brk < 0.25
	nitro_active = want_nit
	if nitro_active:
		nitro_charge = maxf(0.0, nitro_charge - (0.0 if force_nitro else 0.20 * dt))
		in_gas = 1.0
	else:
		# Generous recharge on driving & cornering for arcade fun
		nitro_charge = minf(1.0, nitro_charge + (0.08 + absf(in_steer) * 0.14 * clampf(car_speed / 30.0, 0.0, 1.0)) * dt)

	nitro_blend = lerpf(nitro_blend, 1.0 if nitro_active else 0.0, 1.0 - exp(-dt * 12.0))

	# Longitudinal acceleration + nitro surge + drag
	var eff_max := _max_spd * (1.26 if nitro_active else 1.0)
	var eff_acc := _accel * (1.48 if nitro_active else 1.0)
	var accel_now := 0.0
	if in_brk > 0.05:
		accel_now = -_brake * in_brk
	elif in_gas > 0.05:
		var spd_ratio := clampf(car_speed / maxf(1.0, eff_max), 0.0, 1.0)
		accel_now = eff_acc * in_gas * (1.0 - pow(spd_ratio, 1.8) * 0.72)
	else:
		accel_now = -3.8 - car_speed * 0.09
	car_speed = clampf(car_speed + accel_now * dt, 0.0, eff_max)

	# Smooth Asphalt-style steering & lateral drift feel
	steer_val = lerpf(steer_val, in_steer, 1.0 - exp(-dt * 11.0))
	var spd_norm := clampf(car_speed / 24.0, 0.0, 1.0)
	var lat_vel := steer_val * lerpf(6.5, 13.5, spd_norm) * (0.28 + 0.72 * spd_norm)
	car_lat += lat_vel * dt

	var total_len: float = float(track.call("get_length"))
	var hw := float(track.get("ROAD_WIDTH")) * 0.5 - 1.35
	if absf(car_lat) > hw:
		car_lat = clampf(car_lat, -hw, hw)
		car_speed *= (1.0 - 0.18 * dt) # soft guardrail scrape
		if audio != null: audio.trigger_impact(0.28)

	# Slight natural drift yaw angle visually
	var yaw_tgt := steer_val * deg_to_rad(11.0) * spd_norm
	car_heading = lerpf(car_heading, yaw_tgt, 1.0 - exp(-dt * 8.0))

	# Advance along smooth closed loop
	car_s = fmod(car_s + car_speed * dt, total_len)
	if car_s < 0.0: car_s += total_len

	# Subtle suspension pitch (squat on boost, dive on brake) & body roll
	var p_tgt := clampf(-accel_now * 0.0020, -0.042, 0.036)
	var r_tgt := -steer_val * spd_norm * 0.045
	pitch_angle = lerpf(pitch_angle, p_tgt, 1.0 - exp(-dt * 10.0))
	roll_angle = lerpf(roll_angle, r_tgt, 1.0 - exp(-dt * 10.0))
	tilt_pivot.rotation = Vector3(pitch_angle, 0.0, roll_angle)

	# Wheels spin & front steering
	wheel_spin -= (car_speed / 0.340) * dt
	var fs := -steer_val * deg_to_rad(22.0)
	for wk in _wheels.keys():
		var wn: Node3D = _wheels[wk]
		if is_instance_valid(wn):
			wn.basis = Basis(Vector3.UP, fs if (wk == "FL" or wk == "FR") else 0.0) * Basis(Vector3.RIGHT, wheel_spin)

	# Twin plasma nitro plumes
	for i in range(_flames.size()):
		var fmi := _flames[i]
		var fm := _flame_mats[i]
		if nitro_blend > 0.04:
			fmi.visible = true
			fmi.scale = Vector3(1.25, 1.25, lerpf(0.25, 2.05, nitro_blend))
			fm.set_shader_parameter("intensity", nitro_blend * 1.35)
			fm.set_shader_parameter("backfire", 0.0)
		else:
			fmi.visible = false

	# Gears & audio
	var ratio := clampf(car_speed / maxf(1.0, _max_spd), 0.0, 1.25)
	gear = clampi(int(floor(ratio * float(max_gears - 1))) + 1, 1, max_gears)
	if gear > _prev_gear and audio != null:
		audio.trigger_shift_pop()
	_prev_gear = gear

	if audio != null:
		var slip := clampf(absf(steer_val) * spd_norm * 0.72, 0.0, 1.0)
		audio.set_telemetry(ratio, gear, max_gears, in_gas, slip, nitro_blend, dt)

	if controls != null:
		controls.call("set_nitro_feedback", nitro_charge, nitro_active)

	_snap_to_track()
