extends CanvasLayer

## Realistic Mobile Touch & Desktop-Clickable Controls for Apex Pass.
## - Bottom-RIGHT: GT3 perforated leather Steering Wheel (drag left/right, smooth self-centering ±110°)
## - Bottom-LEFT:  Real-car Brake (left) & Gas (right) pedals — NO drift button!
## - Above Pedals: Sleek AUTO GAS toggle button so the car cruises & holds top speed automatically.
## - Multi-touch safe (independent finger tracking so you can steer + brake/gas simultaneously).

var root_ctrl: Control
var wheel_rect: TextureRect
var gas_rect: TextureRect
var brake_rect: TextureRect
var auto_btn: Button

var steer_value := 0.0         # -1.0 (left) to +1.0 (right)
var gas_value := 0.0           # 0.0 to 1.0 (smooth progressive pedal pressure)
var brake_value := 0.0         # 0.0 to 1.0 (smooth progressive pedal pressure)
var drift_pressed := false     # Kept false for backwards compatibility (no drift button)
var auto_gas_enabled := false  # Cruise / auto-throttle lock to hold top speed

var _raw_gas := 0.0
var _raw_brake := 0.0
var _steer_grab_x := 0.0
var _steer_grab_val := 0.0
var _sb_off: StyleBoxFlat
var _sb_on: StyleBoxFlat

var active_touches: Dictionary = {}  # finger_id (-1 for mouse) -> {"role": String}
var wheel_visual_angle := 0.0


func _ready() -> void:
	layer = 22
	root_ctrl = Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	# Bottom-RIGHT: GT3 Steering Wheel (128 x 128 px)
	wheel_rect = TextureRect.new()
	wheel_rect.texture = load("res://assets/textures_v16/steering_wheel.png")
	wheel_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wheel_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wheel_rect.size = Vector2(128, 128)
	wheel_rect.pivot_offset = Vector2(64, 64)
	wheel_rect.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	wheel_rect.offset_left = -152; wheel_rect.offset_right = -24
	wheel_rect.offset_top = -150; wheel_rect.offset_bottom = -22
	wheel_rect.modulate = Color(1, 1, 1, 0.90)
	wheel_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(wheel_rect)

	# Bottom-LEFT: Real-car BRAKE pedal (left of gas, 58 x 84 px)
	brake_rect = TextureRect.new()
	brake_rect.texture = load("res://assets/textures_v16/pedal_brake.png")
	brake_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	brake_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brake_rect.size = Vector2(58, 84)
	brake_rect.pivot_offset = Vector2(29, 70)
	brake_rect.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	brake_rect.offset_left = 24; brake_rect.offset_right = 82
	brake_rect.offset_top = -106; brake_rect.offset_bottom = -22
	brake_rect.modulate = Color(1, 1, 1, 0.90)
	brake_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(brake_rect)

	# Bottom-LEFT: Real-car GAS pedal (right of brake, 54 x 112 px)
	gas_rect = TextureRect.new()
	gas_rect.texture = load("res://assets/textures_v16/pedal_gas.png")
	gas_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gas_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gas_rect.size = Vector2(54, 112)
	gas_rect.pivot_offset = Vector2(27, 94)
	gas_rect.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	gas_rect.offset_left = 94; gas_rect.offset_right = 148
	gas_rect.offset_top = -134; gas_rect.offset_bottom = -22
	gas_rect.modulate = Color(1, 1, 1, 0.90)
	gas_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(gas_rect)

	# Bottom-LEFT above pedals: Sleek AUTO GAS toggle pill
	_sb_off = StyleBoxFlat.new()
	_sb_off.bg_color = Color(0.04, 0.06, 0.07, 0.72)
	_sb_off.border_color = Color(0.45, 0.56, 0.52, 0.65)
	_sb_off.set_border_width_all(1)
	_sb_off.set_corner_radius_all(8)
	_sb_off.content_margin_left = 8; _sb_off.content_margin_right = 8
	_sb_off.content_margin_top = 4; _sb_off.content_margin_bottom = 4

	_sb_on = StyleBoxFlat.new()
	_sb_on.bg_color = Color(0.05, 0.24, 0.16, 0.88)
	_sb_on.border_color = Color(0.24, 0.96, 0.64, 0.95)
	_sb_on.set_border_width_all(2)
	_sb_on.set_corner_radius_all(8)
	_sb_on.content_margin_left = 8; _sb_on.content_margin_right = 8
	_sb_on.content_margin_top = 4; _sb_on.content_margin_bottom = 4

	auto_btn = Button.new()
	auto_btn.text = "AUTO GAS: OFF"
	auto_btn.focus_mode = Control.FOCUS_NONE
	auto_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	auto_btn.offset_left = 24; auto_btn.offset_right = 148
	auto_btn.offset_top = -176; auto_btn.offset_bottom = -144
	auto_btn.add_theme_font_size_override("font_size", 11)
	auto_btn.add_theme_stylebox_override("normal", _sb_off)
	auto_btn.add_theme_stylebox_override("hover", _sb_off)
	auto_btn.add_theme_stylebox_override("pressed", _sb_on)
	auto_btn.add_theme_color_override("font_color", Color(0.84, 0.92, 0.88))
	root_ctrl.add_child(auto_btn)


func set_auto_gas(on: bool) -> void:
	auto_gas_enabled = on
	if auto_btn:
		auto_btn.text = "AUTO GAS: ON" if on else "AUTO GAS: OFF"
		auto_btn.add_theme_stylebox_override("normal", _sb_on if on else _sb_off)
		auto_btn.add_theme_stylebox_override("hover", _sb_on if on else _sb_off)
		auto_btn.add_theme_color_override("font_color", Color(0.62, 1.0, 0.84) if on else Color(0.84, 0.92, 0.88))


func toggle_auto_gas() -> void:
	set_auto_gas(not auto_gas_enabled)


func _hit_role(pos: Vector2) -> String:
	if auto_btn.get_global_rect().grow(10.0).has_point(pos): return "auto"
	if wheel_rect.get_global_rect().grow(24.0).has_point(pos): return "steer"
	if gas_rect.get_global_rect().grow(16.0).has_point(pos): return "gas"
	if brake_rect.get_global_rect().grow(16.0).has_point(pos): return "brake"
	return ""


func _recompute_values() -> void:
	var g := 0.0; var b := 0.0; var has_steer := false
	for fid in active_touches.keys():
		var role := str(active_touches[fid]["role"])
		match role:
			"gas": g = 1.0
			"brake": b = 1.0
			"steer": has_steer = true
	_raw_gas = g
	_raw_brake = b
	if not has_steer:
		steer_value = 0.0


func _process(delta: float) -> void:
	# Smooth progressive real-pedal travel (brake bites crisp, throttle builds & releases naturally)
	var target_brake := _raw_brake
	var target_gas := 0.0 if target_brake > 0.05 else (_raw_gas if _raw_gas > 0.05 else (1.0 if auto_gas_enabled else 0.0))
	var g_rate := 5.8 if target_gas > gas_value else 7.2
	var b_rate := 9.0 if target_brake > brake_value else 11.0
	gas_value = move_toward(gas_value, target_gas, g_rate * delta)
	brake_value = move_toward(brake_value, target_brake, b_rate * delta)


func _handle_press(fid: int, pos: Vector2) -> void:
	var role := _hit_role(pos)
	if role == "auto":
		toggle_auto_gas()
		return
	if role != "":
		active_touches[fid] = {"role": role}
		if role == "steer":
			# Grab relative to touch point so wheel never snaps violently on initial contact!
			_steer_grab_x = pos.x
			_steer_grab_val = steer_value
		_recompute_values()


func _handle_release(fid: int) -> void:
	if active_touches.has(fid):
		active_touches.erase(fid)
		_recompute_values()


func _handle_drag(fid: int, pos: Vector2) -> void:
	if active_touches.has(fid) and str(active_touches[fid]["role"]) == "steer":
		var dx := pos.x - _steer_grab_x
		steer_value = clampf(_steer_grab_val + dx / 68.0, -1.0, 1.0)


func _input(event: InputEvent) -> void:
	if not visible: return
	if event is InputEventScreenTouch:
		if event.pressed: _handle_press(event.index, event.position)
		else: _handle_release(event.index)
	elif event is InputEventScreenDrag:
		_handle_drag(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed: _handle_press(-1, event.position)
		else: _handle_release(-1)
	elif event is InputEventMouseMotion:
		_handle_drag(-1, event.position)


func set_visual_feedback(steer_in: float, gas_in: float, brake_in: float, _drift_ignored: bool, delta: float) -> void:
	var target_ang := deg_to_rad(clampf(steer_in, -1.0, 1.0) * 110.0)
	wheel_visual_angle = lerpf(wheel_visual_angle, target_ang, clampf(delta * 14.0, 0.0, 1.0))
	wheel_rect.rotation = wheel_visual_angle
	wheel_rect.modulate = Color(1.0, 1.0, 1.0, 1.0 if absf(steer_in) > 0.05 else 0.88)

	var gs := lerpf(1.0, 0.88, clampf(gas_in, 0.0, 1.0))
	gas_rect.scale = Vector2(gs, gs)
	if auto_gas_enabled and brake_in < 0.05:
		gas_rect.modulate = Color(0.72, 1.0, 0.86, 1.0)
	else:
		gas_rect.modulate = Color(0.86, 1.0, 0.92, 1.0) if gas_in > 0.1 else Color(1, 1, 1, 0.88)

	var bs := lerpf(1.0, 0.88, clampf(brake_in, 0.0, 1.0))
	brake_rect.scale = Vector2(bs, bs)
	brake_rect.modulate = Color(1.0, 0.78, 0.78, 1.0) if brake_in > 0.1 else Color(1, 1, 1, 0.88)
