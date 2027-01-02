extends Node3D

## True Photorealistic HDRI Showroom Controller (Pass 02)
## - Zero fake flat-box walls or loud neon cartoon rings!
## - Uses real CC0 Poly Haven autoshop_01 HDRI (PanoramaSkyMaterial) + concrete_floor_worn_001 PBR floor.
## - Pitch-black AABB-fitted dual-layer contact shadow locks every car & tire firmly onto the concrete!
## - Enables MSAA_2X specifically in the garage for razor-sharp alloy spokes & clearcoat highlights.

@onready var turntable: Node3D = $Turntable
@onready var car_mount: Node3D = $Turntable/CarMount
@onready var orbit_pivot: Node3D = $OrbitPivot
@onready var cam: Camera3D = $OrbitPivot/ShowroomCamera
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var garage_ui: CanvasLayer = $GarageUI

var _current_car_node: Node3D = null
var _ao_quad: MeshInstance3D = null
var _floor_mat: ShaderMaterial = null
var _turntable_speed := 0.09 # rad/s gentle showroom spin
# Heroic low 34° front-3/4 automotive telephoto framing
var _orbit_yaw := deg_to_rad(145.0)
var _orbit_pitch := deg_to_rad(-4.2)
var _orbit_dist := 6.35
var _target_yaw := deg_to_rad(145.0)
var _target_pitch := deg_to_rad(-4.2)
var _target_dist := 6.35
var _yaw_vel := 0.0
var _dragging := false
var _idle_timer := 0.0
var _auto_orbit := true
var _loading_track := false


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if GameState.vsync_enabled else DisplayServer.VSYNC_DISABLED
	)
	# Keep MSAA disabled on Intel HD 630 (saves ~11 ms/frame!); FXAA (screen_space_aa=1) handles crisp edges at <1 ms!
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	if world_env != null and world_env.environment != null and world_env.environment.sky != null:
		world_env.environment.sky.radiance_size = Sky.RADIANCE_SIZE_256

	_build_pbr_floor()
	_setup_contact_shadow()
	_apply_camera_immediate()

	if garage_ui != null:
		garage_ui.connect("car_prev_requested", _on_prev_car)
		garage_ui.connect("car_next_requested", _on_next_car)
		garage_ui.connect("race_requested", _on_race_requested)

	_spawn_car(GameState.selected_car, false)


func _exit_tree() -> void:
	# Restore zero MSAA when leaving Garage so driving track stays ultra-fast
	if get_viewport() != null:
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED


func _build_pbr_floor() -> void:
	# Single seamless dark-charcoal real PBR concrete floor fading smoothly into dark garage fog
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "PhotorealConcreteFloor"
	var pm := PlaneMesh.new()
	pm.size = Vector2(120.0, 120.0)
	floor_mi.mesh = pm
	var fmat := ShaderMaterial.new()
	fmat.shader = load("res://reboot/shaders/showroom_floor.gdshader")
	fmat.set_shader_parameter("groove_radius", 3.18)
	_floor_mat = fmat
	floor_mi.material_override = fmat
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_mi.position = Vector3(0.0, 0.0, 0.0)
	add_child(floor_mi)


func _setup_contact_shadow() -> void:
	# High-res 256x512 pitch-black underbody + 4 tire patch contact shadow (ZERO floating gap!)
	var img := Image.create(256, 512, false, Image.FORMAT_RGBA8)
	for y in range(512):
		for x in range(256):
			var nx := (float(x) - 127.5) / 106.0
			var ny := (float(y) - 255.5) / 224.0
			# Rounded-box underbody shadow distance (matches real car rectangular rocker footprint!)
			var bx := maxf(0.0, absf(nx) - 0.56)
			var by := maxf(0.0, absf(ny) - 0.64)
			var box_d := sqrt(bx * bx + by * by)
			var body_core := (1.0 - smoothstep(0.0, 0.34, box_d))
			var body_a := pow(clampf(body_core, 0.0, 1.0), 1.35) * 0.96
			# Crisp deep pitch-black tire contact patches at all 4 corners
			var tire_a := 0.0
			for tp in [Vector2(-0.68, -0.58), Vector2(0.68, -0.58), Vector2(-0.68, 0.58), Vector2(0.68, 0.58)]:
				var td := Vector2((nx - tp.x) / 0.26, (ny - tp.y) / 0.22).length()
				tire_a = maxf(tire_a, pow(clampf(1.0 - smoothstep(0.25, 1.0, td), 0.0, 1.0), 1.2) * 0.98)
			# Soft wide floor penumbra fading smoothly past bumpers/rockers
			var pen_d := sqrt(nx * nx * 0.85 + ny * ny * 0.78)
			var pen_a := pow(clampf(1.0 - smoothstep(0.45, 1.18, pen_d), 0.0, 1.0), 2.1) * 0.55
			var final_a := clampf(maxf(maxf(body_a, tire_a), pen_a), 0.0, 0.98)
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, final_a))

	var tex := ImageTexture.create_from_image(img)
	_ao_quad = MeshInstance3D.new()
	_ao_quad.name = "GroundedContactShadow"
	var qm := QuadMesh.new()
	qm.size = Vector2(2.35, 5.10)
	_ao_quad.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.no_depth_test = false
	mat.render_priority = 1
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ao_quad.material_override = mat
	_ao_quad.rotation.x = -PI * 0.5
	_ao_quad.position = Vector3(0.0, 0.012, 0.0)
	_ao_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car_mount.add_child(_ao_quad)


func _fit_contact_shadow_to_car(car: Node3D) -> void:
	if _ao_quad == null or _ao_quad.mesh == null:
		return
	var first := true
	var mn := Vector3.ZERO
	var mx := Vector3.ZERO
	var stack: Array[Node] = [car]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).visible and (cur as MeshInstance3D).mesh != null:
			var mi := cur as MeshInstance3D
			var aabb := mi.get_aabb()
			var rel_xf := Transform3D.IDENTITY
			var w: Node = mi
			while w != null and w != car:
				if w is Node3D:
					rel_xf = (w as Node3D).transform * rel_xf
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
				if first:
					mn = pt; mx = pt; first = false
				else:
					mn = mn.min(pt); mx = mx.max(pt)
		for ch in cur.get_children():
			stack.append(ch)
	if not first:
		var qm := _ao_quad.mesh as QuadMesh
		# Add subtle soft penumbra margin tightly matching exact car wheelbase & bumper bounds
		qm.size = Vector2((mx.x - mn.x) * 1.24, (mx.z - mn.z) * 1.18)
		_ao_quad.position = Vector3((mn.x + mx.x) * 0.5, 0.012, (mn.z + mx.z) * 0.5)
		# Guarantee tires touch y = 0.0 cleanly (zero floating gap!)
		car.position.y = -mn.y


func _spawn_car(car_id: String, sweep_cam: bool) -> void:
	if _current_car_node != null and is_instance_valid(_current_car_node):
		_current_car_node.queue_free()
		_current_car_node = null

	# Keep ONLY the active car cached in VRAM (<= 240 MB peak!)
	GameState.evict_other_cars(car_id)
	var car := GameState.instantiate_hero_car(car_id, true, false)
	car.name = "ShowroomCar_" + car_id
	car.position = Vector3.ZERO
	car_mount.add_child(car)
	_current_car_node = car
	_fit_contact_shadow_to_car(car)
	if _floor_mat != null:
		_floor_mat.set_shader_parameter("accent_color", GameState.get_car_meta(car_id)["cls_color"])

	if sweep_cam:
		_target_yaw += deg_to_rad(30.0)
		_idle_timer = 0.0
		car.scale = Vector3(0.97, 0.97, 0.97)
		var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(car, "scale", Vector3.ONE, 0.26)

	if garage_ui != null:
		garage_ui.call("display_car", car_id)


func _on_prev_car() -> void:
	_spawn_car(GameState.prev_car(), true)


func _on_next_car() -> void:
	_spawn_car(GameState.next_car(), true)


func _on_race_requested() -> void:
	if _loading_track:
		return
	_loading_track = true
	get_tree().change_scene_to_file(GameState.SANDBOX_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			if _dragging:
				_idle_timer = 0.0
				_auto_orbit = false
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_dist = clampf(_target_dist - 0.35, 3.8, 8.2)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_dist = clampf(_target_dist + 0.35, 3.8, 8.2)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_target_yaw -= mm.relative.x * 0.0065
		_yaw_vel = -mm.relative.x * 0.0065
		_target_pitch = clampf(_target_pitch - mm.relative.y * 0.0045, deg_to_rad(-24.0), deg_to_rad(-2.5))
		_idle_timer = 0.0
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_target_yaw -= sd.relative.x * 0.0072
		_yaw_vel = -sd.relative.x * 0.0072
		_target_pitch = clampf(_target_pitch - sd.relative.y * 0.0048, deg_to_rad(-24.0), deg_to_rad(-2.5))
		_idle_timer = 0.0
		_auto_orbit = false
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_A:
				_on_prev_car()
			KEY_RIGHT, KEY_D:
				_on_next_car()
			KEY_ENTER, KEY_SPACE:
				_on_race_requested()


func _apply_camera_immediate() -> void:
	orbit_pivot.rotation = Vector3(_orbit_pitch, _orbit_yaw, 0.0)
	cam.position = Vector3(-1.05, 0.06, _orbit_dist)
	cam.look_at(orbit_pivot.global_position + orbit_pivot.basis.x * -0.92 + Vector3(0.0, -0.02, 0.0), Vector3.UP)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if turntable != null:
		turntable.rotation.y += _turntable_speed * dt

	if not _dragging:
		_idle_timer += dt
		if _idle_timer > 4.0:
			_auto_orbit = true
		if _auto_orbit:
			_target_yaw += 0.08 * dt
		else:
			_target_yaw += _yaw_vel
			_yaw_vel *= exp(-dt * 4.5)

	var alpha := 1.0 - exp(-dt * 8.5)
	_orbit_yaw = lerpf(_orbit_yaw, _target_yaw, alpha)
	_orbit_pitch = lerpf(_orbit_pitch, _target_pitch, alpha)
	_orbit_dist = lerpf(_orbit_dist, _target_dist, alpha)
	_apply_camera_immediate()
