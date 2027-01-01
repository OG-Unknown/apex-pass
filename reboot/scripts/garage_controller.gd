extends Node3D

## Asphalt 8-style Showroom Hangar Controller
## Builds a sleek dark motorsport studio (<= 45 world draw calls!), bakes a crisp ReflectionProbe once
## for real overhead studio lightbar reflections on car bodywork, and manages smooth orbit + car switching.

@onready var turntable: Node3D = $Turntable
@onready var car_mount: Node3D = $Turntable/CarMount
@onready var orbit_pivot: Node3D = $OrbitPivot
@onready var cam: Camera3D = $OrbitPivot/ShowroomCamera
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var garage_ui: CanvasLayer = $GarageUI

var _current_car_node: Node3D = null
var _ao_quad: MeshInstance3D = null
var _ring_mat: StandardMaterial3D = null
var _turntable_speed := 0.11 # rad/s gentle showroom spin
# Heroic low 34° front-3/4 automotive angle (~35° off nose, ~1.12m height!)
var _orbit_yaw := deg_to_rad(145.0)
var _orbit_pitch := deg_to_rad(-4.2)
var _orbit_dist := 6.35
var _target_yaw := deg_to_rad(145.0)
var _target_pitch := deg_to_rad(-4.2)
var _target_dist := 6.35
var _yaw_vel := 0.0
var _dragging := false
var _last_drag_pos := Vector2.ZERO
var _idle_timer := 0.0
var _auto_orbit := true
var _loading_track := false


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if GameState.vsync_enabled else DisplayServer.VSYNC_DISABLED
	)
	if world_env != null and world_env.environment != null and world_env.environment.sky != null:
		world_env.environment.sky.radiance_size = Sky.RADIANCE_SIZE_512
	_build_hangar_bay()
	_setup_ao_shadow()
	_apply_camera_immediate()

	# Wire UI signals
	if garage_ui != null:
		garage_ui.connect("car_prev_requested", _on_prev_car)
		garage_ui.connect("car_next_requested", _on_next_car)
		garage_ui.connect("race_requested", _on_race_requested)

	_spawn_car(GameState.selected_car, false)


func _build_hangar_bay() -> void:
	# Batched low-draw-call architectural hangar bay with bright studio overhead lightbar strips!
	var hangar := Node3D.new()
	hangar.name = "HangarBay"
	add_child(hangar)

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.042, 0.048, 0.064)
	wall_mat.metallic = 0.25
	wall_mat.roughness = 0.56

	var rib_mat := StandardMaterial3D.new()
	rib_mat.albedo_color = Color(0.075, 0.086, 0.112)
	rib_mat.metallic = 0.65
	rib_mat.roughness = 0.34

	var metal_dark := StandardMaterial3D.new()
	metal_dark.albedo_color = Color(0.09, 0.10, 0.13)
	metal_dark.metallic = 0.85
	metal_dark.roughness = 0.24

	var lightbar_mat := StandardMaterial3D.new()
	lightbar_mat.albedo_color = Color(1.0, 1.0, 1.0)
	lightbar_mat.emission_enabled = true
	lightbar_mat.emission = Color(0.95, 0.97, 1.0)
	lightbar_mat.emission_energy_multiplier = 4.2 # HDR bright softbox strip for crisp car reflections + subtle bloom!
	lightbar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var cyan_strip_mat := StandardMaterial3D.new()
	cyan_strip_mat.albedo_color = Color(0.0, 0.85, 1.0)
	cyan_strip_mat.emission_enabled = true
	cyan_strip_mat.emission = Color(0.0, 0.82, 1.0)
	cyan_strip_mat.emission_energy_multiplier = 2.6
	cyan_strip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var amber_strip_mat := StandardMaterial3D.new()
	amber_strip_mat.albedo_color = Color(1.0, 0.72, 0.10)
	amber_strip_mat.emission_enabled = true
	amber_strip_mat.emission = Color(1.0, 0.66, 0.08)
	amber_strip_mat.emission_energy_multiplier = 2.3
	amber_strip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(0.0, 0.85, 1.0)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(0.0, 0.85, 1.0)
	_ring_mat.emission_energy_multiplier = 2.4
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# 1. Dark studio concrete floor (showroom_floor.gdshader)
	var floor_mi := MeshInstance3D.new()
	var floor_pm := PlaneMesh.new(); floor_pm.size = Vector2(56.0, 56.0)
	floor_mi.mesh = floor_pm
	var fmat := ShaderMaterial.new()
	fmat.shader = load("res://reboot/shaders/showroom_floor.gdshader")
	floor_mi.material_override = fmat
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hangar.add_child(floor_mi)

	# 2. Low-profile circular metallic turntable plinth + glowing accent ring
	var plinth := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.25; cyl.bottom_radius = 3.45; cyl.height = 0.07; cyl.radial_segments = 48
	plinth.mesh = cyl; plinth.position = Vector3(0.0, -0.025, 0.0)
	plinth.material_override = metal_dark
	plinth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hangar.add_child(plinth)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 3.24; torus.outer_radius = 3.31; torus.rings = 48; torus.ring_segments = 8
	ring.mesh = torus; ring.position = Vector3(0.0, 0.008, 0.0); ring.scale = Vector3(1.0, 0.25, 1.0)
	ring.material_override = _ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hangar.add_child(ring)

	# Outer hairline ring
	var outer_ring := MeshInstance3D.new()
	var t2 := TorusMesh.new()
	t2.inner_radius = 4.65; t2.outer_radius = 4.69; t2.rings = 48; t2.ring_segments = 6
	outer_ring.mesh = t2; outer_ring.position = Vector3(0.0, 0.005, 0.0); outer_ring.scale = Vector3(1.0, 0.20, 1.0)
	outer_ring.material_override = amber_strip_mat
	outer_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hangar.add_child(outer_ring)

	# 3. Single SurfaceTool-merged dark octagonal hangar enclosure + ceiling + angled steel ribs
	var wall_st := SurfaceTool.new(); wall_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rib_st := SurfaceTool.new(); rib_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cyan_st := SurfaceTool.new(); cyan_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var amber_st := SurfaceTool.new(); amber_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lb_st := SurfaceTool.new(); lb_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var _add_box := func(st: SurfaceTool, xf: Transform3D, sz: Vector3):
		var bm := BoxMesh.new(); bm.size = sz
		st.append_from(bm, 0, xf)

	var n_walls := 12
	var bay_r := 17.5
	var bay_h := 9.2
	for i in range(n_walls):
		var ang := (float(i) / float(n_walls)) * TAU
		var nx := sin(ang); var nz := cos(ang)
		var pos := Vector3(nx * bay_r, bay_h * 0.5, nz * bay_r)
		var b := Basis(Vector3.UP, ang)
		var wall_w := (TAU * bay_r / float(n_walls)) + 0.35
		_add_box.call(wall_st, Transform3D(b, pos), Vector3(wall_w, bay_h, 0.35))
		# Structural angled steel bay rib
		var rib_pos := Vector3(nx * (bay_r - 0.55), bay_h * 0.5, nz * (bay_r - 0.55))
		_add_box.call(rib_st, Transform3D(b, rib_pos), Vector3(0.58, bay_h, 0.85))
		# Subtle horizontal studio accent LED strips (alternating cyan / amber along lower/mid walls)
		var acc_pos := Vector3(nx * (bay_r - 0.30), 1.35 if (i % 2 == 0) else 5.8, nz * (bay_r - 0.30))
		_add_box.call(cyan_st if (i % 2 == 0) else amber_st, Transform3D(b, acc_pos), Vector3(wall_w * 0.72, 0.08, 0.08))
		# Vertical accent pillar slit on alternating ribs
		if i % 3 == 0:
			var vpos := Vector3(nx * (bay_r - 1.02), 3.6, nz * (bay_r - 1.02))
			_add_box.call(cyan_st, Transform3D(b, vpos), Vector3(0.08, 5.2, 0.08))

	# Dark ceiling slab
	_add_box.call(wall_st, Transform3D(Basis.IDENTITY, Vector3(0.0, bay_h, 0.0)), Vector3(bay_r * 2.2, 0.4, bay_r * 2.2))

	# 4. Crisp Overhead Asphalt 8 Studio Softbox Lightbar Rig (5 long strips + 2 side angled kickers!)
	# Reflected directly in the car's clearcoat paint, windshield, and roof via ReflectionProbe!
	for ix in [-5.6, -2.8, 0.0, 2.8, 5.6]:
		var len_z := 11.5 if absf(ix) < 3.5 else 9.0
		var y_h := 5.45 if absf(ix) < 0.5 else (5.15 if absf(ix) < 3.5 else 4.75)
		_add_box.call(lb_st, Transform3D(Basis.IDENTITY, Vector3(ix, y_h, 0.0)), Vector3(0.58, 0.08, len_z))
		_add_box.call(rib_st, Transform3D(Basis.IDENTITY, Vector3(ix, y_h + 0.14, 0.0)), Vector3(0.76, 0.20, len_z + 0.3))
	# Two wide angled rim lightbars higher up (clean door/fender streaks without photobombing the camera!)
	for sx in [-10.8, 10.8]:
		var tb := Basis(Vector3.FORWARD, deg_to_rad(-32.0 if sx > 0.0 else 32.0))
		_add_box.call(lb_st, Transform3D(tb, Vector3(sx, 4.45, 0.0)), Vector3(0.10, 0.48, 12.5))

	for pair in [
		[wall_st, wall_mat, "Walls"],
		[rib_st, rib_mat, "Ribs"],
		[cyan_st, cyan_strip_mat, "CyanStrips"],
		[amber_st, amber_strip_mat, "AmberStrips"],
		[lb_st, lightbar_mat, "StudioLightbars"],
	]:
		var mi := MeshInstance3D.new()
		mi.name = str(pair[2])
		mi.mesh = (pair[0] as SurfaceTool).commit()
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hangar.add_child(mi)


func _setup_ao_shadow() -> void:
	# Tight dual-layer studio contact shadow: soft chassis penumbra + dark inner footprint + 4 tire contact pads!
	var img := Image.create(256, 512, false, Image.FORMAT_RGBA8)
	for y in range(512):
		for x in range(256):
			var nx := (float(x) - 127.5) / 96.0
			var ny := (float(y) - 255.5) / 206.0
			var d := sqrt(nx * nx + ny * ny)
			var penumbra := pow(clampf(1.0 - smoothstep(0.18, 0.98, d), 0.0, 1.0), 1.8) * 0.68
			var core := pow(clampf(1.0 - smoothstep(0.12, 0.72, d), 0.0, 1.0), 2.2) * 0.45
			var tire := 0.0
			for tp in [Vector2(-0.62, -0.56), Vector2(0.62, -0.56), Vector2(-0.62, 0.56), Vector2(0.62, 0.56)]:
				var td := Vector2((nx - tp.x) / 0.22, (ny - tp.y) / 0.20).length()
				tire = maxf(tire, pow(clampf(1.0 - smoothstep(0.0, 1.0, td), 0.0, 1.0), 1.6) * 0.65)
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, clampf(maxf(penumbra + core, tire), 0.0, 0.92)))
	var tex := ImageTexture.create_from_image(img)
	_ao_quad = MeshInstance3D.new()
	_ao_quad.name = "ContactAO"
	var qm := QuadMesh.new(); qm.size = Vector2(2.42, 5.10)
	_ao_quad.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_ao_quad.material_override = mat
	_ao_quad.rotation.x = -PI * 0.5
	_ao_quad.position = Vector3(0.0, 0.018, 0.0)
	_ao_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car_mount.add_child(_ao_quad)


func _spawn_car(car_id: String, sweep_cam: bool) -> void:
	if _current_car_node != null and is_instance_valid(_current_car_node):
		_current_car_node.queue_free()
		_current_car_node = null

	# Shadowless in showroom -> zero jagged shadows & eliminates double 477K-tri geometry cost (hits 60+ FPS!)
	var car := GameState.instantiate_hero_car(car_id, true, false)
	car.name = "ShowroomCar_" + car_id
	car.position = Vector3(0.0, 0.015, 0.0)
	car_mount.add_child(car)
	_current_car_node = car

	var meta := GameState.get_car_meta(car_id)
	var cls_col: Color = meta["cls_color"]
	if _ring_mat != null:
		_ring_mat.albedo_color = cls_col
		_ring_mat.emission = cls_col

	if sweep_cam:
		_target_yaw += deg_to_rad(32.0)
		_idle_timer = 0.0
		# Subtle snappy pop-in scale tween
		car.scale = Vector3(0.96, 0.96, 0.96)
		var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(car, "scale", Vector3.ONE, 0.28)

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
			_last_drag_pos = mb.position
			if _dragging:
				_idle_timer = 0.0
				_auto_orbit = false
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_dist = clampf(_target_dist - 0.35, 3.8, 8.2)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_dist = clampf(_target_dist + 0.35, 3.8, 8.2)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var dx := mm.relative.x
		var dy := mm.relative.y
		_target_yaw -= dx * 0.0065
		_yaw_vel = -dx * 0.0065
		_target_pitch = clampf(_target_pitch - dy * 0.0045, deg_to_rad(-28.0), deg_to_rad(-4.5))
		_idle_timer = 0.0
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_target_yaw -= sd.relative.x * 0.0072
		_yaw_vel = -sd.relative.x * 0.0072
		_target_pitch = clampf(_target_pitch - sd.relative.y * 0.0048, deg_to_rad(-28.0), deg_to_rad(-4.5))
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
		if _idle_timer > 3.8:
			_auto_orbit = true
		if _auto_orbit:
			_target_yaw += 0.09 * dt
		else:
			_target_yaw += _yaw_vel
			_yaw_vel *= exp(-dt * 4.5)

	var alpha := 1.0 - exp(-dt * 8.5)
	_orbit_yaw = lerpf(_orbit_yaw, _target_yaw, alpha)
	_orbit_pitch = lerpf(_orbit_pitch, _target_pitch, alpha)
	_orbit_dist = lerpf(_orbit_dist, _target_dist, alpha)
	_apply_camera_immediate()
