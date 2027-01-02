extends Node3D

## Crisp Asphalt 8-Style Arcade Vehicle Controller (Pass 05)
## - Full untouched Hero car visual fidelity (cast_shadow = OFF on 477K-tri mesh!)
## - Smooth curved low-poly Capsule shadow-caster proxy (SHADOWS_ONLY, zero box corners/self-shadow!)
## - Tight AABB-fitted pitch-black underbody + 4-tire contact shadow quad (y = 0.025)
## - Dramatic twin cyan-white plasma nitro plumes (~1.6m behind exhausts!)

@onready var tilt_pivot: Node3D = $TiltPivot
@onready var nitro_group: Node3D = $TiltPivot/NitroFlames

var track: Node3D = null
var audio: RaceAudio = null
var controls: CanvasLayer = null

var is_player := true
var controls_locked := false
var lap := 0
var finished := false
var finish_time := 0.0
var top_speed_kmh := 0.0
var total_drift_m := 0.0
var total_nitro_m := 0.0
var half_w := 1.02
var half_l := 2.28

var car_s := 18.0
var car_lat := 0.0
var car_speed := 0.0
var car_heading := 0.0
var steer_val := 0.0
var wheel_spin := 0.0
var pitch_angle := 0.0
var roll_angle := 0.0
var gear := 1
var max_gears := 7
var nitro_charge := 1.0
var nitro_active := false
var nitro_blend := 0.0
var braking_now := false
var force_nitro := false
var force_drift := false
var drift_active := false
var drift_dir := 0.0
var drift_angle := 0.0
var drift_meters := 0.0
var last_drift_banked := 0.0
var drift_bank_serial := 0
var _drift_boost_timer := 0.0
var _prev_brk := false
var _bump_lat_vel := 0.0
var _smoke_mm: MultiMeshInstance3D = null
var _smoke_life: Array[float] = []
var _smoke_pos: Array[Vector3] = []
var _smoke_vel: Array[Vector3] = []
var _smoke_scale: Array[float] = []
var _smoke_spawn_acc := 0.0
var _smoke_cursor := 0
const SMOKE_COUNT := 14

var _max_spd := 85.0
var _accel := 18.0
var _brake := 28.0
var _wheels: Dictionary = {}
var _flames: Array[MeshInstance3D] = []
var _flame_mats: Array[ShaderMaterial] = []
var _wisps: Array[MeshInstance3D] = []
var _wisp_mats: Array[StandardMaterial3D] = []
var _dust_wisps: Array[MeshInstance3D] = []
var _dust_mats: Array[StandardMaterial3D] = []
var _car_node: Node3D = null
var _ao_quad: MeshInstance3D = null
var _shadow_proxy: MeshInstance3D = null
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
	_accel = lerpf(16.0, 24.0, float(meta["stat_acc"]))
	_brake = 29.0

	# Track Gameplay LOD1 (<car_id>_track_lod1.glb, 55K-80K tris, <= 22 surfaces — Garage keeps untouched Hero GLB!)
	_car_node = GameState.instantiate_track_car(cid, false, false)
	_car_node.name = "TrackLOD1_" + cid
	tilt_pivot.add_child(_car_node)

	_wheels.clear()
	for wk in ["FL", "FR", "RL", "RR"]:
		var wn := _car_node.find_child("Wheel_" + wk, true, false)
		if wn is Node3D:
			_wheels[wk] = wn

	# Measure exact AABB to ground tires cleanly at y=0, fit contact AO quad & smooth shadow capsule!
	var mn := Vector3(-0.95, 0.0, -2.25)
	var mx := Vector3(0.95, 1.32, 2.25)
	var first := true
	var stack: Array[Node] = [_car_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).visible and (cur as MeshInstance3D).mesh != null:
			var mi := cur as MeshInstance3D
			var aabb := mi.get_aabb()
			var rel_xf := Transform3D.IDENTITY
			var w: Node = mi
			while w != null and w != _car_node:
				if w is Node3D: rel_xf = (w as Node3D).transform * rel_xf
				w = w.get_parent()
			for corner in [
				aabb.position,
				aabb.position + Vector3(aabb.size.x, 0, 0),
				aabb.position + Vector3(0, aabb.size.y, 0),
				aabb.position + Vector3(0, 0, aabb.size.z),
				aabb.position + Vector3(aabb.size.x, aabb.size.y, 0),
				aabb.position + Vector3(aabb.size.x, 0, aabb.size.z),
				aabb.position + Vector3(0, aabb.size.y, aabb.size.z),
				aabb.position + aabb.size,
			]:
				var pt: Vector3 = rel_xf * corner
				if first: mn = pt; mx = pt; first = false
				else: mn = mn.min(pt); mx = mx.max(pt)
		for ch in cur.get_children():
			stack.append(ch)
	_car_node.position.y = -mn.y
	var car_w := mx.x - mn.x
	var car_l := mx.z - mn.z
	var car_cx := (mn.x + mx.x) * 0.5
	var car_cz := (mn.z + mx.z) * 0.5
	half_w = clampf(car_w * 0.48, 0.90, 1.15)
	half_l = clampf(car_l * 0.48, 2.05, 2.85)
	_setup_drift_smoke(car_w, car_l)

	# 1. Pitch-black underbody + 4-tire contact shadow quad (ZERO floating gap!)
	if _ao_quad == null:
		var img := Image.create(256, 512, false, Image.FORMAT_RGBA8)
		for y in range(512):
			for x in range(256):
				var nx := (float(x) - 127.5) / 106.0
				var ny := (float(y) - 255.5) / 224.0
				var bx := maxf(0.0, absf(nx) - 0.56)
				var by := maxf(0.0, absf(ny) - 0.64)
				var body_a := pow(clampf(1.0 - smoothstep(0.0, 0.34, sqrt(bx * bx + by * by)), 0.0, 1.0), 1.35) * 0.94
				var tire_a := 0.0
				for tp in [Vector2(-0.68, -0.58), Vector2(0.68, -0.58), Vector2(-0.68, 0.58), Vector2(0.68, 0.58)]:
					var td := Vector2((nx - tp.x) / 0.26, (ny - tp.y) / 0.22).length()
					tire_a = maxf(tire_a, pow(clampf(1.0 - smoothstep(0.25, 1.0, td), 0.0, 1.0), 1.2) * 0.96)
				var pen_a := pow(clampf(1.0 - smoothstep(0.45, 1.18, sqrt(nx * nx * 0.85 + ny * ny * 0.78)), 0.0, 1.0), 2.1) * 0.52
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, clampf(maxf(maxf(body_a, tire_a), pen_a), 0.0, 0.96)))
		_ao_quad = MeshInstance3D.new()
		_ao_quad.name = "RoadContactShadow"
		var qm := QuadMesh.new()
		_ao_quad.mesh = qm
		var amat := StandardMaterial3D.new()
		amat.albedo_texture = ImageTexture.create_from_image(img)
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		amat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		amat.render_priority = 1
		amat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ao_quad.material_override = amat
		_ao_quad.rotation.x = -PI * 0.5
		_ao_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ao_quad)
	(_ao_quad.mesh as QuadMesh).size = Vector2(car_w * 1.24, car_l * 1.18)
	_ao_quad.position = Vector3(car_cx, 0.025, car_cz)

	# 2. Smooth low-poly pill shadow proxy (~192 tris, inset cleanly — NEVER self-shadows fenders!)
	if _shadow_proxy == null:
		_shadow_proxy = MeshInstance3D.new()
		_shadow_proxy.name = "SmoothShadowProxy"
		var cap := CapsuleMesh.new()
		cap.radial_segments = 12
		cap.rings = 4
		_shadow_proxy.mesh = cap
		_shadow_proxy.rotation.x = PI * 0.5
		_shadow_proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		tilt_pivot.add_child(_shadow_proxy)
	var cap_m := _shadow_proxy.mesh as CapsuleMesh
	cap_m.radius = minf(car_w * 0.38, 0.72)
	cap_m.height = maxf(cap_m.radius * 2.1, car_l * 0.84)
	_shadow_proxy.scale = Vector3(1.0, 1.0, 0.68) # flattened oval teardrop silhouette
	_shadow_proxy.position = Vector3(car_cx, 0.58, car_cz)

	# 3. 3-Layer explosive plasma nitro exhaust cones + low wheel-level speed wisps!
	for f in _flames:
		if is_instance_valid(f): f.queue_free()
	_flames.clear(); _flame_mats.clear()
	for w in _wisps:
		if is_instance_valid(w): w.queue_free()
	_wisps.clear(); _wisp_mats.clear()
	for dw in _dust_wisps:
		if is_instance_valid(dw): dw.queue_free()
	_dust_wisps.clear(); _dust_mats.clear()
	var nshader := load("res://reboot/shaders/nitro_flame.gdshader") as Shader
	var cone_mesh := _make_exhaust_cone_mesh()
	for ex in meta["exhausts"]:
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

	# Low wheel-level translucent speed wisps flanking rear tires during active Nitro
	var wimg := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	for wy in range(128):
		for wx in range(64):
			var nx := (float(wx) - 31.5) / 31.5
			var ny := float(wy) / 127.0
			var wa := (1.0 - nx * nx) * sin(ny * PI) * (1.0 - ny * 0.45)
			wimg.set_pixel(wx, wy, Color(0.68, 0.90, 1.0, clampf(wa * 0.34, 0.0, 0.42)))
	var wtex := ImageTexture.create_from_image(wimg)
	var wqm := QuadMesh.new(); wqm.size = Vector2(0.38, 2.95)
	for side: float in [-1.0, 1.0]:
		var wmi := MeshInstance3D.new()
		wmi.mesh = wqm
		wmi.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		wmi.position = Vector3(side * (car_w * 0.48), 0.12, car_cz + car_l * 0.62)
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var wm := StandardMaterial3D.new()
		wm.albedo_texture = wtex
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		wm.cull_mode = BaseMaterial3D.CULL_DISABLED
		wmi.material_override = wm
		wmi.visible = false
		add_child(wmi)
		_wisps.append(wmi)
		_wisp_mats.append(wm)

	# Pass 09: Subtle high-speed golden desert dust / heat wisps skimming off rear tires (> 240 km/h + Nitro!)
	var dimg := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	for dy in range(128):
		for dx in range(64):
			var nx := (float(dx) - 31.5) / 31.5
			var ny := float(dy) / 127.0
			var da := (1.0 - nx * nx) * sin(ny * PI) * (1.0 - ny * 0.55)
			dimg.set_pixel(dx, dy, Color(0.96, 0.78, 0.52, clampf(da * 0.28, 0.0, 0.30)))
	var dtex := ImageTexture.create_from_image(dimg)
	var dqm := QuadMesh.new(); dqm.size = Vector2(0.46, 2.35)
	for side: float in [-1.0, 1.0]:
		var dmi := MeshInstance3D.new()
		dmi.name = "RearDustWisp_" + ("L" if side < 0.0 else "R")
		dmi.mesh = dqm
		dmi.rotation = Vector3(-PI * 0.44, 0.0, 0.0)
		dmi.position = Vector3(side * (car_w * 0.46), 0.14, car_cz + car_l * 0.58)
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var dm := StandardMaterial3D.new()
		dm.albedo_texture = dtex
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		dm.cull_mode = BaseMaterial3D.CULL_DISABLED
		dmi.material_override = dm
		dmi.visible = false
		add_child(dmi)
		_dust_wisps.append(dmi)
		_dust_mats.append(dm)


func _make_exhaust_cone_mesh() -> ArrayMesh:
	# Outer tapered plasma cone + crossed internal longitudinal '+' flame ribbons (full thickness from straight behind!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 8
	var rings := 5
	for r in range(rings):
		var t0 := float(r) / float(rings)
		var t1 := float(r + 1) / float(rings)
		var rad0 := lerpf(0.098, 0.018, pow(t0, 0.80))
		var rad1 := lerpf(0.098, 0.018, pow(t1, 0.80))
		for s in range(segs):
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			var a0 := u0 * TAU; var a1 := u1 * TAU
			var p00 := Vector3(cos(a0) * rad0, sin(a0) * rad0, t0)
			var p10 := Vector3(cos(a1) * rad0, sin(a1) * rad0, t0)
			var p11 := Vector3(cos(a1) * rad1, sin(a1) * rad1, t1)
			var p01 := Vector3(cos(a0) * rad1, sin(a0) * rad1, t1)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(u0, t0)); st.add_vertex(p00)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(u1, t0)); st.add_vertex(p10)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(u1, t1)); st.add_vertex(p11)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(u0, t0)); st.add_vertex(p00)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(u1, t1)); st.add_vertex(p11)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(u0, t1)); st.add_vertex(p01)
	# Crossed internal longitudinal flame ribbons ('+' cross-planes, sleeker & lower overdraw!)
	var r_hw := 0.145
	for ang_deg: float in [0.0, 90.0]:
		var ang := deg_to_rad(ang_deg)
		var dx := cos(ang) * r_hw; var dy := sin(ang) * r_hw
		for r in range(rings):
			var t0 := float(r) / float(rings)
			var t1 := float(r + 1) / float(rings)
			var s0 := lerpf(1.0, 0.22, t0)
			var s1 := lerpf(1.0, 0.22, t1)
			var a := Vector3(-dx * s0, -dy * s0, t0)
			var b := Vector3( dx * s0,  dy * s0, t0)
			var c := Vector3( dx * s1,  dy * s1, t1)
			var d := Vector3(-dx * s1, -dy * s1, t1)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, t0)); st.add_vertex(a)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, t0)); st.add_vertex(b)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, t1)); st.add_vertex(c)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, t0)); st.add_vertex(a)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, t1)); st.add_vertex(c)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, t1)); st.add_vertex(d)
	return st.commit()


func _setup_drift_smoke(_car_w: float, _car_l: float) -> void:
	if _smoke_mm != null and is_instance_valid(_smoke_mm):
		return
	var simg := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for sy in range(64):
		for sx in range(64):
			var nx := (float(sx) - 31.5) / 31.5
			var ny := (float(sy) - 31.5) / 31.5
			var d := sqrt(nx * nx + ny * ny)
			var a := pow(clampf(1.0 - smoothstep(0.08, 0.96, d), 0.0, 1.0), 1.65) * 0.46
			simg.set_pixel(sx, sy, Color(0.92, 0.89, 0.84, a))
	var stex := ImageTexture.create_from_image(simg)
	var sqm := QuadMesh.new()
	sqm.size = Vector2(1.0, 1.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = stex
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.vertex_color_use_as_albedo = true
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = sqm
	mm.instance_count = SMOKE_COUNT
	_smoke_life.resize(SMOKE_COUNT)
	_smoke_pos.resize(SMOKE_COUNT)
	_smoke_vel.resize(SMOKE_COUNT)
	_smoke_scale.resize(SMOKE_COUNT)
	for i in range(SMOKE_COUNT):
		_smoke_life[i] = 0.0
		_smoke_pos[i] = Vector3(0.0, -50.0, 0.0)
		_smoke_vel[i] = Vector3.ZERO
		_smoke_scale[i] = 0.0
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0, -50, 0)))
		mm.set_instance_color(i, Color(1, 1, 1, 0))
	_smoke_mm = MultiMeshInstance3D.new()
	_smoke_mm.name = "DriftTireSmoke"
	_smoke_mm.multimesh = mm
	_smoke_mm.material_override = smat
	_smoke_mm.top_level = true
	_smoke_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_smoke_mm)


func _update_drift_smoke(dt: float) -> void:
	if _smoke_mm == null or not is_instance_valid(_smoke_mm):
		return
	var mm := _smoke_mm.multimesh
	var emitting := (drift_active or force_drift) and car_speed > 24.0
	if emitting:
		_smoke_spawn_acc += dt * 26.0
		var b := global_transform.basis
		var p := global_position
		while _smoke_spawn_acc >= 1.0:
			_smoke_spawn_acc -= 1.0
			for side: float in [-1.0, 1.0]:
				var idx := _smoke_cursor
				_smoke_cursor = (_smoke_cursor + 1) % SMOKE_COUNT
				_smoke_life[idx] = 0.68
				_smoke_pos[idx] = p + b.x * (side * half_w * 0.78) + b.z * (half_l * 0.90) + Vector3.UP * 0.16
				_smoke_vel[idx] = b.x * (side * 1.15 - drift_dir * 2.4) + Vector3.UP * (0.95 + randf() * 0.85) + b.z * 7.2
				_smoke_scale[idx] = 0.56 + randf() * 0.30
	for i in range(SMOKE_COUNT):
		if _smoke_life[i] > 0.0:
			_smoke_life[i] = maxf(0.0, _smoke_life[i] - dt)
			var t := 1.0 - (_smoke_life[i] / 0.68)
			_smoke_pos[i] += _smoke_vel[i] * dt
			var sc := _smoke_scale[i] * (0.85 + t * 2.35)
			var a := sin(minf(1.0, t * 2.6) * PI * 0.5) * (1.0 - t) * 0.64
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(sc, sc, sc)), _smoke_pos[i]))
			mm.set_instance_color(i, Color(0.95, 0.92, 0.88, a))
		else:
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0, -50, 0)))
			mm.set_instance_color(i, Color(1, 1, 1, 0))


func reset_for_race(start_s: float, start_lat: float) -> void:
	car_s = start_s
	car_lat = start_lat
	car_speed = 0.0
	car_heading = 0.0
	steer_val = 0.0
	pitch_angle = 0.0
	roll_angle = 0.0
	nitro_charge = 0.75
	nitro_active = false
	nitro_blend = 0.0
	force_nitro = false
	force_drift = false
	drift_active = false
	drift_dir = 0.0
	drift_angle = 0.0
	drift_meters = 0.0
	last_drift_banked = 0.0
	_drift_boost_timer = 0.0
	_bump_lat_vel = 0.0
	lap = 0
	finished = false
	finish_time = 0.0
	top_speed_kmh = 0.0
	total_drift_m = 0.0
	total_nitro_m = 0.0
	_prev_gear = 1
	for i in range(SMOKE_COUNT):
		if i < _smoke_life.size():
			_smoke_life[i] = 0.0
	_snap_to_track()


func apply_bump(lat_push: float, spd_mul: float) -> void:
	_bump_lat_vel = clampf(_bump_lat_vel + lat_push, -6.8, 6.8)
	car_speed = maxf(10.0, car_speed * spd_mul)


func add_nitro(amount: float) -> void:
	nitro_charge = clampf(nitro_charge + amount, 0.0, 1.0)


func total_dist() -> float:
	if track == null:
		return car_s
	return float(lap) * float(track.call("get_length")) + car_s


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


func step(delta: float) -> void:
	# Driven directly from track_sandbox._process(delta) -> ZERO physics/render clock desync!
	if track == null:
		return
	var dt := minf(delta, 0.05)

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

	if controls_locked:
		in_steer = 0.0
		in_brk = 0.0
		in_gas = 0.0
		braking_now = false
		nitro_active = false
		drift_active = false
		car_speed = maxf(0.0, car_speed - 14.0 * dt) if finished else 0.0
		nitro_blend = lerpf(nitro_blend, 0.0, 1.0 - exp(-dt * 12.0))
		drift_angle = lerpf(drift_angle, 0.0, 1.0 - exp(-dt * 10.0))
		_update_drift_smoke(dt)
		for fmi in _flames:
			if is_instance_valid(fmi): fmi.visible = false
		if audio != null:
			audio.set_telemetry(0.18 if not finished else 0.1, 1, max_gears, 0.45 if not finished else 0.0, 0.0, 0.0, dt)
		_snap_to_track()
		return

	var brk_pressed := (in_brk > 0.15)
	var brk_tapped := (brk_pressed and not _prev_brk)
	_prev_brk = brk_pressed
	braking_now = brk_pressed and not drift_active

	# Asphalt 8 Tap-Brake-to-Drift!
	if force_drift:
		drift_active = true
		drift_dir = -1.0 if in_steer <= 0.05 else 1.0
		if absf(in_steer) < 0.1:
			in_steer = drift_dir * 0.72
	elif not drift_active:
		if brk_tapped and absf(in_steer) > 0.18 and car_speed >= 31.5:
			drift_active = true
			drift_dir = signf(in_steer)
			drift_meters = 0.0
	else:
		# Snap cleanly out of drift when counter-steering hard, hitting Nitro, or dropping below 88 km/h
		var want_exit := (car_speed < 24.4) or ((kb_nit or t_nit) and nitro_charge > 0.08) or (in_steer * drift_dir < -0.58)
		if want_exit:
			if drift_meters >= 8.0:
				last_drift_banked = drift_meters
				drift_bank_serial += 1
				_drift_boost_timer = 0.55
			drift_active = false
			drift_meters = 0.0

	var want_nit := (kb_nit or t_nit or force_nitro) and nitro_charge > 0.04 and (not brk_pressed or drift_active)
	nitro_active = want_nit
	if nitro_active:
		nitro_charge = maxf(0.0, nitro_charge - (0.0 if force_nitro else 0.19 * dt))
		in_gas = 1.0
		total_nitro_m += car_speed * dt
		if drift_active and not force_drift:
			if drift_meters >= 8.0:
				last_drift_banked = drift_meters
				drift_bank_serial += 1
				_drift_boost_timer = 0.65
			drift_active = false
			drift_meters = 0.0
	elif drift_active:
		drift_meters += car_speed * dt
		total_drift_m += car_speed * dt
		nitro_charge = minf(1.0, nitro_charge + 0.27 * dt)
	else:
		nitro_charge = minf(1.0, nitro_charge + (0.075 + absf(in_steer) * 0.13 * clampf(car_speed / 30.0, 0.0, 1.0)) * dt)

	_drift_boost_timer = maxf(0.0, _drift_boost_timer - dt)
	nitro_blend = lerpf(nitro_blend, 1.0 if nitro_active else 0.0, 1.0 - exp(-dt * 12.0))

	var boost_mul := 1.26 if nitro_active else (1.08 if _drift_boost_timer > 0.0 else 1.0)
	var drift_drag := 0.91 if (drift_active and not force_drift) else 1.0
	var eff_max := _max_spd * boost_mul * drift_drag
	var eff_acc := _accel * (1.48 if nitro_active else (1.28 if _drift_boost_timer > 0.0 else 1.0))
	var accel_now := 0.0
	if braking_now and in_brk > 0.05:
		accel_now = -_brake * in_brk
	elif in_gas > 0.05:
		var spd_ratio := clampf(car_speed / maxf(1.0, eff_max), 0.0, 1.0)
		accel_now = eff_acc * in_gas * (1.0 - pow(spd_ratio, 1.8) * 0.72)
	else:
		accel_now = -3.8 - car_speed * 0.09
	car_speed = clampf(car_speed + accel_now * dt, 0.0, eff_max)
	top_speed_kmh = maxf(top_speed_kmh, car_speed * 3.6)

	steer_val = lerpf(steer_val, in_steer, 1.0 - exp(-dt * 11.0))
	var spd_norm := clampf(car_speed / 24.0, 0.0, 1.0)
	var lat_gain := 1.24 if drift_active else 1.0
	var lat_vel := steer_val * lerpf(6.5, 13.8, spd_norm) * lat_gain * (0.28 + 0.72 * spd_norm) + _bump_lat_vel
	_bump_lat_vel = lerpf(_bump_lat_vel, 0.0, 1.0 - exp(-dt * 9.0))
	car_lat += lat_vel * dt

	var total_len: float = float(track.call("get_length"))
	var hw := float(track.get("ROAD_WIDTH")) * 0.5 - 1.35
	if absf(car_lat) > hw:
		car_lat = clampf(car_lat, -hw, hw)
		car_speed *= (1.0 - 0.16 * dt)
		_bump_lat_vel *= -0.25
		if audio != null: audio.trigger_impact(0.28)

	var target_slip := (drift_dir * deg_to_rad(18.5) + steer_val * deg_to_rad(5.5)) if drift_active else 0.0
	drift_angle = lerpf(drift_angle, target_slip, 1.0 - exp(-dt * 9.5))
	var yaw_tgt := steer_val * deg_to_rad(11.0) * spd_norm + drift_angle
	car_heading = lerpf(car_heading, yaw_tgt, 1.0 - exp(-dt * 8.5))

	car_s += car_speed * dt
	if car_s >= total_len:
		car_s -= total_len
		lap += 1
	elif car_s < 0.0:
		car_s += total_len

	var p_tgt := clampf(-accel_now * 0.0020, -0.042, 0.036)
	var r_tgt := -steer_val * spd_norm * (0.068 if drift_active else 0.045)
	pitch_angle = lerpf(pitch_angle, p_tgt, 1.0 - exp(-dt * 10.0))
	roll_angle = lerpf(roll_angle, r_tgt, 1.0 - exp(-dt * 10.0))
	tilt_pivot.rotation = Vector3(pitch_angle, 0.0, roll_angle)
	_update_drift_smoke(dt)

	wheel_spin -= (car_speed / 0.340) * dt
	var fs := -steer_val * deg_to_rad(22.0)
	for wk in _wheels.keys():
		var wn: Node3D = _wheels[wk]
		if is_instance_valid(wn):
			wn.basis = Basis(Vector3.UP, fs if (wk == "FL" or wk == "FR") else 0.0) * Basis(Vector3.RIGHT, wheel_spin)

	# Full-thickness plasma nitro cones + crossed ribbons (3.0-3.8m dynamic stretch) + sharp tire air streaks!
	for i in range(_flames.size()):
		var fmi := _flames[i]
		var fm := _flame_mats[i]
		if nitro_blend > 0.04:
			fmi.visible = true
			var spd_stretch := clampf(car_speed / 85.0, 0.55, 1.12)
			fmi.scale = Vector3(1.06, 1.06, lerpf(0.72, 2.68 * spd_stretch, nitro_blend))
			fm.set_shader_parameter("intensity", nitro_blend * 1.24)
			fm.set_shader_parameter("backfire", 0.0)
		else:
			fmi.visible = false
	for i in range(_wisps.size()):
		var wmi := _wisps[i]
		var wm := _wisp_mats[i]
		if nitro_blend > 0.08:
			wmi.visible = true
			wm.albedo_color = Color(0.68, 0.90, 1.0, nitro_blend * 0.26)
			wmi.scale = Vector3(0.85, lerpf(0.6, 1.35, nitro_blend), 1.0)
		else:
			wmi.visible = false
	var hi_spd := clampf((car_speed * 3.6 - 235.0) / 70.0, 0.0, 1.0)
	var dust_a := nitro_blend * hi_spd * 0.22
	for i in range(_dust_wisps.size()):
		var dmi := _dust_wisps[i]
		var dm := _dust_mats[i]
		if dust_a > 0.02:
			dmi.visible = true
			dm.albedo_color = Color(0.96, 0.78, 0.52, dust_a)
			dmi.scale = Vector3(lerpf(0.75, 1.15, hi_spd), lerpf(0.7, 1.35, hi_spd), 1.0)
		else:
			dmi.visible = false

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
