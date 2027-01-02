extends Node3D

## Smooth Single-Clock AI Rival Supercar Controller (Pass 10)
## - Uses lightweight <car_id>_ai_lod2.glb (16K-24K tris, <= 10 surfaces)
## - Spinning wheels, AABB-fitted underbody contact shadow, twin plasma nitro cones
## - Cornering speed profile, dynamic overtaking lane shifts, tunnel nitro bursts, fair rubberbanding

var track: Node3D = null
var car_id := "ferrari"
var display_name := "FERRARI 458"
var slot_idx := 0
var is_player := false

var car_s := 0.0
var car_lat := 0.0
var car_speed := 0.0
var car_heading := 0.0
var wheel_spin := 0.0
var lap := 0
var finished := false
var finish_time := 0.0

var base_lat := 0.0
var target_lat := 0.0
var skill := 1.0
var max_spd := 82.0
var accel := 18.0
var half_w := 1.02
var half_l := 2.28

var nitro_charge := 0.75
var nitro_active := false
var nitro_blend := 0.0
var _nitro_timer := 0.0
var _nitro_cooldown := 4.0
var _lane_timer := 0.0
var _bump_lat_vel := 0.0

var _car_node: Node3D = null
var _tilt_pivot: Node3D = null
var _wheels: Dictionary = {}
var _ao_quad: MeshInstance3D = null
var _flames: Array[MeshInstance3D] = []
var _flame_mats: Array[ShaderMaterial] = []
var _rng := RandomNumberGenerator.new()


func setup(track_ref: Node3D, cid: String, idx: int, start_s: float, start_lat: float, shared_cone_mesh: ArrayMesh, shared_ao_tex: Texture2D, shared_nitro_shader: Shader) -> void:
	track = track_ref
	car_id = cid
	slot_idx = idx
	_rng.seed = 202710 + idx * 7919

	var meta := GameState.get_car_meta(cid)
	display_name = "%s %s" % [str(meta["brand"]), str(meta["model"]).split(" ")[0]]
	# Slight competitive pace spread across the 5 rivals
	skill = clampf(0.91 + float(idx) * 0.032 + _rng.randf_range(-0.015, 0.015), 0.88, 1.06)
	max_spd = (float(meta["top_kmh"]) / 3.6) * 0.94 * skill
	accel = lerpf(15.5, 21.5, float(meta["stat_acc"])) * (0.94 + float(idx) * 0.025)

	car_s = start_s
	car_lat = start_lat
	base_lat = start_lat
	target_lat = start_lat
	car_speed = 0.0
	car_heading = 0.0
	lap = 0
	finished = false
	finish_time = 0.0
	_nitro_cooldown = _rng.randf_range(2.2, 6.5)

	_tilt_pivot = Node3D.new()
	_tilt_pivot.name = "TiltPivot"
	add_child(_tilt_pivot)

	_car_node = GameState.instantiate_track_car(cid, true, false)
	_car_node.name = "AIModel_" + cid
	_tilt_pivot.add_child(_car_node)

	_wheels.clear()
	for wk in ["FL", "FR", "RL", "RR"]:
		var wn := _car_node.find_child("Wheel_" + wk, true, false)
		if wn is Node3D:
			_wheels[wk] = wn

	# Fit AABB for tire grounding, contact shadow & soft bump box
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

	# Grounded underbody + 4-tire contact shadow (shares pre-baked texture across all 5 AI!)
	_ao_quad = MeshInstance3D.new()
	_ao_quad.name = "AIContactShadow"
	var qm := QuadMesh.new()
	qm.size = Vector2(car_w * 1.24, car_l * 1.18)
	_ao_quad.mesh = qm
	var amat := StandardMaterial3D.new()
	amat.albedo_texture = shared_ao_tex
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	amat.render_priority = 1
	amat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ao_quad.material_override = amat
	_ao_quad.rotation.x = -PI * 0.5
	_ao_quad.position = Vector3(car_cx, 0.024, car_cz)
	_ao_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ao_quad)

	# Lightweight twin plasma nitro exhaust cones
	_flames.clear(); _flame_mats.clear()
	for ex in meta["exhausts"]:
		var fmi := MeshInstance3D.new()
		fmi.mesh = shared_cone_mesh
		fmi.position = ex as Vector3
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fm := ShaderMaterial.new()
		fm.shader = shared_nitro_shader
		fm.set_shader_parameter("intensity", 0.0)
		fm.set_shader_parameter("backfire", 0.0)
		fmi.material_override = fm
		fmi.visible = false
		_tilt_pivot.add_child(fmi)
		_flames.append(fmi)
		_flame_mats.append(fm)

	snap_to_track()


func total_dist() -> float:
	if track == null:
		return car_s
	return float(lap) * float(track.call("get_length")) + car_s


func snap_to_track() -> void:
	if track == null: return
	var c: Vector3 = track.call("sample_center", car_s)
	var rt: Vector3 = track.call("sample_right", car_s)
	var f: Vector3 = track.call("sample_tangent", car_s)
	var u: Vector3 = track.call("sample_up", car_s)
	var b := Basis.looking_at(f, u) * Basis(Vector3.UP, -car_heading)
	global_transform = Transform3D(b, c + rt * car_lat + u * 0.015)


func apply_bump(lat_push: float, spd_mul: float) -> void:
	_bump_lat_vel = clampf(_bump_lat_vel + lat_push, -6.0, 6.0)
	car_speed = maxf(10.0, car_speed * spd_mul)


func set_grid_state(s_pos: float, lat_pos: float, start_spd: float = 0.0) -> void:
	car_s = s_pos
	car_lat = lat_pos
	base_lat = lat_pos
	target_lat = lat_pos
	car_speed = start_spd
	car_heading = 0.0
	lap = 0
	finished = false
	finish_time = 0.0
	_bump_lat_vel = 0.0
	nitro_active = false
	nitro_blend = 0.0
	nitro_charge = 0.72
	_nitro_timer = 0.0
	_nitro_cooldown = _rng.randf_range(2.2, 6.2)
	for fmi in _flames:
		if is_instance_valid(fmi): fmi.visible = false
	snap_to_track()


func step(dt: float, race_active: bool, all_cars: Array, player_dist: float, total_laps: int, race_time: float) -> void:
	if track == null or not race_active:
		# Subtle idle rev shake off the line
		return

	var total_len: float = float(track.call("get_length"))
	var hw := float(track.get("ROAD_WIDTH")) * 0.5 - 1.85

	# Look-ahead curvature to slow smoothly on tight sweepers
	var cv_ahead := absf(float(track.call("sample_curvature", car_s + 26.0)))
	var cv_near := absf(float(track.call("sample_curvature", car_s + 8.0)))
	var cv_max := maxf(cv_ahead, cv_near)
	var corner_factor := clampf(1.0 - cv_max * 28.0, 0.72, 1.0)

	# Subtle fair rubberbanding so the 6-car pack stays lively & close!
	var gap := total_dist() - player_dist # positive = AI ahead of player
	var rubber := 1.0
	if gap > 75.0:
		rubber = clampf(1.0 - (gap - 75.0) / 360.0, 0.87, 1.0)
	elif gap < -55.0:
		rubber = clampf(1.0 + (-gap - 55.0) / 280.0, 1.0, 1.11)

	# Occasional straightaway Nitro burst (and ALWAYS exciting chance inside tunnel!)
	var in_tun: bool = (car_s >= float(track.get("TUNNEL_START_S")) - 8.0 and car_s <= float(track.get("TUNNEL_END_S")) - 22.0)
	_nitro_cooldown -= dt
	if nitro_active:
		_nitro_timer -= dt
		nitro_charge = maxf(0.0, nitro_charge - 0.24 * dt)
		if _nitro_timer <= 0.0 or nitro_charge <= 0.04 or cv_max > 0.0085:
			nitro_active = false
			_nitro_cooldown = _rng.randf_range(4.2, 8.5)
	else:
		nitro_charge = minf(1.0, nitro_charge + 0.095 * dt)
		var want_burst := (_nitro_cooldown <= 0.0 and nitro_charge > 0.45 and cv_max < 0.0048)
		if in_tun and nitro_charge > 0.30 and _nitro_cooldown <= 2.2:
			want_burst = true
		if want_burst:
			nitro_active = true
			_nitro_timer = _rng.randf_range(1.6, 3.0)

	nitro_blend = lerpf(nitro_blend, 1.0 if nitro_active else 0.0, 1.0 - exp(-dt * 10.0))

	# Dynamic racing line + smooth overtaking around slower cars ahead (never plow into another car's lane!)
	_lane_timer -= dt
	if _lane_timer <= 0.0:
		_lane_timer = _rng.randf_range(2.2, 4.0)
		var drift_off := _rng.randf_range(-hw * 0.72, hw * 0.72)
		target_lat = clampf(lerpf(base_lat, drift_off, 0.45), -hw, hw)

	var avoid_lat := target_lat
	var best_threat_ds := 999.0
	for other in all_cars:
		if other == self or other == null: continue
		var o_s: float = float(other.get("car_s"))
		var ds := o_s - car_s
		if ds > total_len * 0.5: ds -= total_len
		elif ds < -total_len * 0.5: ds += total_len
		if ds > -2.5 and ds < 30.0:
			var o_lat: float = float(other.get("car_lat"))
			var safe_gap := half_w + float(other.get("half_w")) + 1.35
			if absf(o_lat - avoid_lat) < safe_gap or absf(o_lat - car_lat) < safe_gap:
				if ds < best_threat_ds:
					best_threat_ds = ds
					# Pick the clearer/wider side away from the obstacle car
					var left_room := o_lat - (-hw)
					var right_room := hw - o_lat
					var shift_dir := -1.0 if (left_room > right_room and o_lat >= -1.2) or o_lat > 1.8 else 1.0
					if absf(o_lat) < 1.2:
						shift_dir = -1.0 if car_lat <= o_lat else 1.0
					avoid_lat = clampf(o_lat + shift_dir * (safe_gap + 0.9), -hw, hw)

	var lat_err := avoid_lat - car_lat
	var lat_speed := clampf(lat_err * 2.8, -8.2, 8.2) + _bump_lat_vel
	_bump_lat_vel = lerpf(_bump_lat_vel, 0.0, 1.0 - exp(-dt * 9.0))
	car_lat = clampf(car_lat + lat_speed * dt, -hw, hw)

	var tgt_spd := max_spd * corner_factor * rubber * (1.20 if nitro_active else 1.0)
	if finished:
		tgt_spd = max_spd * 0.58
	if car_speed < tgt_spd:
		var ratio := clampf(car_speed / maxf(1.0, tgt_spd), 0.0, 1.0)
		var eff_acc := accel * (1.35 if nitro_active else 1.0) * rubber
		car_speed = minf(tgt_spd, car_speed + eff_acc * (1.0 - pow(ratio, 2.0) * 0.55) * dt)
	else:
		car_speed = lerpf(car_speed, tgt_spd, 1.0 - exp(-dt * 2.2))

	var prev_s := car_s
	car_s += car_speed * dt
	if car_s >= total_len:
		car_s -= total_len
		if prev_s > total_len * 0.5:
			lap += 1
			if not finished and lap >= total_laps:
				finished = true
				finish_time = race_time

	var yaw_tgt := clampf(lat_speed * 0.022, -deg_to_rad(9.0), deg_to_rad(9.0))
	car_heading = lerpf(car_heading, yaw_tgt, 1.0 - exp(-dt * 7.5))
	if _tilt_pivot != null:
		_tilt_pivot.rotation.z = lerpf(_tilt_pivot.rotation.z, -clampf(lat_speed * 0.008, -0.04, 0.04), 1.0 - exp(-dt * 8.0))

	wheel_spin -= (car_speed / 0.340) * dt
	for wk in _wheels.keys():
		var wn: Node3D = _wheels[wk]
		if is_instance_valid(wn):
			wn.basis = Basis(Vector3.RIGHT, wheel_spin)

	for i in range(_flames.size()):
		var fmi := _flames[i]
		var fm := _flame_mats[i]
		if nitro_blend > 0.06:
			fmi.visible = true
			var spd_stretch := clampf(car_speed / 82.0, 0.55, 1.08)
			fmi.scale = Vector3(0.95, 0.95, lerpf(0.60, 2.20 * spd_stretch, nitro_blend))
			fm.set_shader_parameter("intensity", nitro_blend * 1.15)
			fm.set_shader_parameter("backfire", 0.0)
		else:
			fmi.visible = false

	snap_to_track()
