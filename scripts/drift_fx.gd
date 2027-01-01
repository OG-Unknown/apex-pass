extends Node3D

## Persistent drift tire skid marks + realistic golden-lit tire smoke & shoulder dust FX.
## Uses MultiMesh quads (up to 6,000 segments, lasting until race reset/end) + CPUParticles3D
## so it runs identically on BOTH Vulkan Forward+ AND GL Compatibility (4 GB RAM Mobile).

const MAX_MARKS := 6000
const MARK_WIDTH := 0.30

var mark_mm: MultiMesh
var mark_mmi: MultiMeshInstance3D
var mark_count := 0
var has_prev := [false, false]
var prev_wheel: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

var smoke_emitters: Array[CPUParticles3D] = []
var dust_emitters: Array[CPUParticles3D] = []
var spark_emitter: CPUParticles3D
var _spark_cd := 0.0


func _process(delta: float) -> void:
	if _spark_cd > 0.0:
		_spark_cd = maxf(0.0, _spark_cd - delta)


func _ready() -> void:
	_setup_skid_marks()
	_setup_particles()
	_setup_sparks()


func _setup_skid_marks() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/skid_mark.gdshader")
	mat.render_priority = 2

	mark_mm = MultiMesh.new()
	mark_mm.transform_format = MultiMesh.TRANSFORM_3D
	mark_mm.use_colors = true
	mark_mm.mesh = q
	mark_mm.instance_count = MAX_MARKS
	mark_mm.visible_instance_count = 0

	mark_mmi = MultiMeshInstance3D.new()
	mark_mmi.name = "PersistentSkidMarks"
	mark_mmi.multimesh = mark_mm
	mark_mmi.material_override = mat
	mark_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark_mmi.extra_cull_margin = 2000.0
	add_child(mark_mmi)


func _make_smoke_mat(tex: Texture2D, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _make_emitter(p_name: String, tex: Texture2D, tint: Color, amount: int, lifetime: float, sc_min: float, sc_max: float, peak_a: float) -> CPUParticles3D:
	var ep := CPUParticles3D.new()
	ep.name = p_name
	ep.emitting = false
	ep.amount = amount
	ep.lifetime = lifetime
	ep.one_shot = false
	ep.local_coords = false
	ep.randomness = 0.45

	var q := QuadMesh.new(); q.size = Vector2(1.0, 1.0)
	ep.mesh = q
	ep.material_override = _make_smoke_mat(tex, tint)
	ep.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	ep.emission_sphere_radius = 0.24
	ep.direction = Vector3(0.0, 0.48, 1.0)
	ep.spread = 38.0
	ep.gravity = Vector3(0.0, 0.55, 0.0)
	ep.initial_velocity_min = 0.9
	ep.initial_velocity_max = 2.8
	ep.damping_min = 1.4
	ep.damping_max = 2.6
	ep.scale_amount_min = sc_min
	ep.scale_amount_max = sc_max
	ep.angular_velocity_min = -24.0
	ep.angular_velocity_max = 24.0

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.97, 0.92, 0.0))
	grad.add_point(0.16, Color(1.0, 0.95, 0.88, peak_a))
	grad.add_point(0.55, Color(0.90, 0.87, 0.82, peak_a * 0.52))
	grad.set_color(grad.get_point_count() - 1, Color(0.75, 0.76, 0.78, 0.0))
	ep.color_ramp = grad
	var sc_curve := Curve.new()
	sc_curve.add_point(Vector2(0.0, 0.55))
	sc_curve.add_point(Vector2(0.45, 1.15))
	sc_curve.add_point(Vector2(1.0, 1.95))
	ep.scale_amount_curve = sc_curve
	add_child(ep)
	return ep


func _setup_particles() -> void:
	var puff_tex: Texture2D = load("res://assets/textures_v16/tire_dust_puff.png")
	# Realistic golden-hour backlit tire smoke (subtle yet unmistakably visible!)
	smoke_emitters.append(_make_emitter("TireSmokeRL", puff_tex, Color(0.92, 0.89, 0.84, 0.88), 40, 1.05, 0.85, 1.55, 0.70))
	smoke_emitters.append(_make_emitter("TireSmokeRR", puff_tex, Color(0.92, 0.89, 0.84, 0.88), 40, 1.05, 0.85, 1.55, 0.70))
	# Warm tan roadside gravel/dust flecks kicked up during slides & near shoulders
	dust_emitters.append(_make_emitter("TireDustRL", puff_tex, Color(0.74, 0.64, 0.48, 0.78), 24, 0.88, 0.62, 1.18, 0.58))
	dust_emitters.append(_make_emitter("TireDustRR", puff_tex, Color(0.74, 0.64, 0.48, 0.78), 24, 0.88, 0.62, 1.18, 0.58))


func clear_marks() -> void:
	mark_count = 0
	mark_mm.visible_instance_count = 0
	has_prev = [false, false]
	for e in smoke_emitters: e.emitting = false
	for d in dust_emitters: d.emitting = false
	if spark_emitter: spark_emitter.emitting = false
	_spark_cd = 0.0


func _stamp_segment(p0: Vector3, p1: Vector3, up_n: Vector3, opacity: float) -> void:
	var diff := p1 - p0
	var seg_len := diff.length()
	if seg_len < 0.14 or seg_len > 6.5:
		return
	var fwd := diff / seg_len
	var side := fwd.cross(up_n).normalized()
	if side.length_squared() < 0.1:
		return
	var mid := (p0 + p1) * 0.5 + up_n * 0.032
	# QuadMesh lies in XY plane (+Z normal) -> rotate local +Z to up_n, local Y to fwd, local X to side
	var bx := side * MARK_WIDTH
	var by := fwd * (seg_len + 0.06)
	var bz := up_n
	var idx := mark_count % MAX_MARKS
	mark_mm.set_instance_transform(idx, Transform3D(Basis(bx, by, bz), mid))
	mark_mm.set_instance_color(idx, Color(1.0, 1.0, 1.0, clampf(opacity, 0.0, 0.80)))
	if mark_count < MAX_MARKS:
		mark_count += 1
		mark_mmi.multimesh.visible_instance_count = mark_count


func update_wheels(wheel_l: Vector3, wheel_r: Vector3, road_up: Vector3, car_vel_world: Vector3,
		slip_intensity: float, speed_mps: float, near_shoulder: bool) -> void:
	var wheels := [wheel_l, wheel_r]
	var spd := absf(speed_mps)
	var lay_mark := slip_intensity > 0.22 and spd > 5.0

	for i in range(2):
		var wp: Vector3 = wheels[i]
		# Update particle positions & tasteful emission rates
		var sm := smoke_emitters[i]
		sm.global_position = wp + road_up * 0.18
		sm.direction = (-car_vel_world.normalized() + road_up * 0.42).normalized() if spd > 1.0 else road_up
		sm.emitting = lay_mark
		if lay_mark:
			sm.initial_velocity_min = 0.6 + spd * 0.04
			sm.initial_velocity_max = 1.8 + spd * 0.07

		var dm := dust_emitters[i]
		dm.global_position = wp + road_up * 0.12
		dm.direction = (-car_vel_world.normalized() + road_up * 0.35).normalized() if spd > 1.0 else road_up
		dm.emitting = (near_shoulder and spd > 6.0) or (slip_intensity > 0.35 and spd > 9.0)

		if lay_mark:
			if has_prev[i]:
				if prev_wheel[i].distance_to(wp) >= 0.26:
					var op := clampf((slip_intensity - 0.18) * 0.92, 0.22, 0.80)
					_stamp_segment(prev_wheel[i], wp, road_up, op)
					prev_wheel[i] = wp
			else:
				prev_wheel[i] = wp
				has_prev[i] = true
		else:
			has_prev[i] = false


func _setup_sparks() -> void:
	spark_emitter = CPUParticles3D.new()
	spark_emitter.name = "DriftSparks"
	spark_emitter.emitting = false
	spark_emitter.one_shot = true
	spark_emitter.amount = 22
	spark_emitter.lifetime = 0.36
	spark_emitter.explosiveness = 0.85
	spark_emitter.local_coords = false
	var q := BoxMesh.new(); q.size = Vector3(0.035, 0.035, 0.26)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(1.0, 0.82, 0.28)
	sm.emission_enabled = true
	sm.emission = Color(1.0, 0.68, 0.16)
	sm.emission_energy_multiplier = 4.2
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_emitter.mesh = q
	spark_emitter.material_override = sm
	spark_emitter.direction = Vector3(0.0, 0.32, 1.0)
	spark_emitter.spread = 36.0
	spark_emitter.gravity = Vector3(0.0, -9.8, 0.0)
	spark_emitter.initial_velocity_min = 6.0
	spark_emitter.initial_velocity_max = 15.0
	add_child(spark_emitter)


func emit_sparks(world_pos: Vector3, back_dir: Vector3) -> void:
	if spark_emitter == null or _spark_cd > 0.0: return
	_spark_cd = 0.22
	spark_emitter.global_position = world_pos
	spark_emitter.direction = (back_dir + Vector3(0.0, 0.28, 0.0)).normalized()
	spark_emitter.emitting = true
	spark_emitter.restart()


func burst_smoke_preview() -> void:
	for e in smoke_emitters:
		e.preprocess = 0.55
		e.emitting = true
		e.restart()
	for d in dust_emitters:
		d.preprocess = 0.45
		d.emitting = true
		d.restart()
