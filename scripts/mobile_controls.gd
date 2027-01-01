extends CanvasLayer

## Humanly-Playable Big-Thumb Mobile Touch Controls for Apex Pass.
## - Bottom-RIGHT: Large photorealistic GT3 Steering Wheel (236x236, rock-solid horizontal drag ±135°, zero atan2 jitter!)
## - Bottom-LEFT:  Oversized CNC Brake (left) & Gas (right) pedals + generous AUTO GAS toggle
## - Next to Wheel: Big ergonomic NITRO button (NO drift button!)
## - Multi-touch safe (independent finger tracking so you can steer + gas/brake + nitro simultaneously).

signal auto_gas_toggled(enabled: bool)

var root_ctrl: Control
var wheel_arc_ctrl: Control
var wheel_rect: TextureRect
var arrow_left_btn: Button
var arrow_right_btn: Button
var gas_rect: TextureRect
var brake_rect: TextureRect
var auto_btn: Button
var nitro_btn: Button

var control_mode := "wheel"    # "wheel" (GT3 drag wheel) or "arrows" (big ◀ ▶ buttons)
var steer_value := 0.0         # -1.0 (left) to +1.0 (right) — smooth, deadzoned, zero flicker
var gas_value := 0.0           # 0.0 to 1.0 (smooth progressive pedal pressure)
var brake_value := 0.0         # 0.0 to 1.0 (smooth progressive pedal pressure)
var nitro_pressed := false     # Asphalt 8 Nitro boost trigger (NO drift button!)
var drift_pressed := false     # Kept false for backwards compatibility (no drift button)
var auto_gas_enabled := true   # ON by default; hides gas pedal when enabled!

const WHEEL_SIZE := 354.0            # 1.5x bigger than 236px for effortless big-thumb control!
const MAX_WHEEL_VISUAL_DEG := 135.0  # Clean, realistic max visual wheel turn (never flips 360°!)
const STEER_DRAG_MIN_PX := 112.0     # Matches 354px wheel rim smoothly with zero screen-edge trap
const STEER_DRAG_MAX_PX := 146.0
const STEER_DEADZONE := 0.030        # Tiny thumb-wobble filter without dead center feel

var _raw_gas := 0.0
var _raw_brake := 0.0
var _arrow_left_held := false
var _arrow_right_held := false
var _steer_anchor_x := 0.0
var _steer_anchor_val := 0.0
var _steer_raw := 0.0
var _steer_held := false
var _steer_finger_id := -999         # Primary steering finger lock (prevents palm hijacking)
var _sb_off: StyleBoxFlat
var _sb_on: StyleBoxFlat
var _sb_arrow_idle: StyleBoxFlat
var _sb_arrow_active: StyleBoxFlat
var _sb_nitro_idle: StyleBoxFlat
var _sb_nitro_ready: StyleBoxFlat
var _sb_nitro_active: StyleBoxFlat

var active_touches: Dictionary = {}  # finger_id (-1 for mouse) -> {"role": String}
var wheel_visual_angle := 0.0


func _ready() -> void:
	layer = 22
	root_ctrl = Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	# Subtle Motorsport steering-angle LED arc around the 1.5x wheel (shows exact lock + TDC center!)
	wheel_arc_ctrl = Control.new()
	wheel_arc_ctrl.size = Vector2(WHEEL_SIZE + 12.0, WHEEL_SIZE + 12.0)
	wheel_arc_ctrl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	wheel_arc_ctrl.offset_left = -384; wheel_arc_ctrl.offset_right = -18
	wheel_arc_ctrl.offset_top = -368; wheel_arc_ctrl.offset_bottom = -2
	wheel_arc_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel_arc_ctrl.draw.connect(_draw_wheel_arc)
	root_ctrl.add_child(wheel_arc_ctrl)

	# Bottom-RIGHT: 1.5x Oversized Pro GT3 Carbon Steering Wheel (354 x 354 px, zero-overshoot horizontal drag ±135°)
	wheel_rect = TextureRect.new()
	wheel_rect.texture = load("res://assets/textures_v16/steering_wheel.png")
	wheel_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wheel_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wheel_rect.size = Vector2(WHEEL_SIZE, WHEEL_SIZE)
	wheel_rect.pivot_offset = Vector2(WHEEL_SIZE * 0.5, WHEEL_SIZE * 0.5)
	wheel_rect.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	wheel_rect.offset_left = -378; wheel_rect.offset_right = -24
	wheel_rect.offset_top = -362; wheel_rect.offset_bottom = -8
	wheel_rect.modulate = Color(1, 1, 1, 0.94)
	wheel_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(wheel_rect)

	# Bottom-RIGHT alternative: Big Ergonomic LEFT / RIGHT Arrow Buttons (118 x 112 px each!)
	_sb_arrow_idle = StyleBoxFlat.new()
	_sb_arrow_idle.bg_color = Color(0.03, 0.06, 0.10, 0.78)
	_sb_arrow_idle.border_color = Color(0.32, 0.76, 0.94, 0.76)
	_sb_arrow_idle.set_border_width_all(2)
	_sb_arrow_idle.set_corner_radius_all(16)

	_sb_arrow_active = StyleBoxFlat.new()
	_sb_arrow_active.bg_color = Color(0.06, 0.30, 0.42, 0.94)
	_sb_arrow_active.border_color = Color(0.30, 0.94, 1.0, 1.0)
	_sb_arrow_active.set_border_width_all(3)
	_sb_arrow_active.set_corner_radius_all(16)

	arrow_left_btn = Button.new()
	arrow_left_btn.text = "◀"
	arrow_left_btn.focus_mode = Control.FOCUS_NONE
	arrow_left_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow_left_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	arrow_left_btn.offset_left = -282; arrow_left_btn.offset_right = -164
	arrow_left_btn.offset_top = -140; arrow_left_btn.offset_bottom = -28
	arrow_left_btn.pivot_offset = Vector2(59, 56)
	arrow_left_btn.add_theme_font_size_override("font_size", 44)
	arrow_left_btn.add_theme_stylebox_override("normal", _sb_arrow_idle)
	arrow_left_btn.add_theme_stylebox_override("hover", _sb_arrow_idle)
	arrow_left_btn.add_theme_stylebox_override("pressed", _sb_arrow_active)
	arrow_left_btn.add_theme_color_override("font_color", Color(0.84, 0.96, 1.0))
	arrow_left_btn.visible = false
	root_ctrl.add_child(arrow_left_btn)

	arrow_right_btn = Button.new()
	arrow_right_btn.text = "▶"
	arrow_right_btn.focus_mode = Control.FOCUS_NONE
	arrow_right_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow_right_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	arrow_right_btn.offset_left = -150; arrow_right_btn.offset_right = -32
	arrow_right_btn.offset_top = -140; arrow_right_btn.offset_bottom = -28
	arrow_right_btn.pivot_offset = Vector2(59, 56)
	arrow_right_btn.add_theme_font_size_override("font_size", 44)
	arrow_right_btn.add_theme_stylebox_override("normal", _sb_arrow_idle)
	arrow_right_btn.add_theme_stylebox_override("hover", _sb_arrow_idle)
	arrow_right_btn.add_theme_stylebox_override("pressed", _sb_arrow_active)
	arrow_right_btn.add_theme_color_override("font_color", Color(0.84, 0.96, 1.0))
	arrow_right_btn.visible = false
	root_ctrl.add_child(arrow_right_btn)

	# Bottom-LEFT: 1.5x Big-Thumb Photorealistic CNC GT3 BRAKE pedal (144 x 189 px)
	brake_rect = TextureRect.new()
	brake_rect.texture = load("res://assets/textures_v16/pedal_brake.png")
	brake_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	brake_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brake_rect.size = Vector2(144, 189)
	brake_rect.pivot_offset = Vector2(72, 162)
	brake_rect.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	brake_rect.offset_left = 36; brake_rect.offset_right = 180
	brake_rect.offset_top = -205; brake_rect.offset_bottom = -16
	brake_rect.modulate = Color(1, 1, 1, 0.94)
	brake_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(brake_rect)

	# Bottom-LEFT: Matching CNC GT3 GAS pedal (102 x 186 px — hidden whenever Auto Gas is ON!)
	gas_rect = TextureRect.new()
	gas_rect.texture = load("res://assets/textures_v16/pedal_gas.png")
	gas_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gas_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gas_rect.size = Vector2(102, 186)
	gas_rect.pivot_offset = Vector2(51, 158)
	gas_rect.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	gas_rect.offset_left = 174; gas_rect.offset_right = 276
	gas_rect.offset_top = -202; gas_rect.offset_bottom = -16
	gas_rect.modulate = Color(1, 1, 1, 0.94)
	gas_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(gas_rect)

	# Bottom-LEFT above pedals: Larger AUTO GAS toggle pill (194 x 42 px)
	_sb_off = StyleBoxFlat.new()
	_sb_off.bg_color = Color(0.04, 0.06, 0.07, 0.78)
	_sb_off.border_color = Color(0.45, 0.56, 0.52, 0.72)
	_sb_off.set_border_width_all(1)
	_sb_off.set_corner_radius_all(10)
	_sb_off.content_margin_left = 10; _sb_off.content_margin_right = 10
	_sb_off.content_margin_top = 6; _sb_off.content_margin_bottom = 6

	_sb_on = StyleBoxFlat.new()
	_sb_on.bg_color = Color(0.05, 0.24, 0.16, 0.92)
	_sb_on.border_color = Color(0.24, 0.96, 0.64, 0.98)
	_sb_on.set_border_width_all(2)
	_sb_on.set_corner_radius_all(10)
	_sb_on.content_margin_left = 10; _sb_on.content_margin_right = 10
	_sb_on.content_margin_top = 6; _sb_on.content_margin_bottom = 6

	auto_btn = Button.new()
	auto_btn.text = "AUTO GAS: OFF"
	auto_btn.focus_mode = Control.FOCUS_NONE
	auto_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	auto_btn.offset_left = 20; auto_btn.offset_right = 214
	auto_btn.offset_top = -260; auto_btn.offset_bottom = -218
	auto_btn.add_theme_font_size_override("font_size", 13)
	auto_btn.add_theme_stylebox_override("normal", _sb_off)
	auto_btn.add_theme_stylebox_override("hover", _sb_off)
	auto_btn.add_theme_stylebox_override("pressed", _sb_on)
	auto_btn.add_theme_color_override("font_color", Color(0.84, 0.92, 0.88))
	root_ctrl.add_child(auto_btn)

	# Big ergonomic Asphalt-8 NITRO trigger pill left of steering wheel (136 x 68 px)
	_sb_nitro_idle = StyleBoxFlat.new()
	_sb_nitro_idle.bg_color = Color(0.03, 0.06, 0.10, 0.68)
	_sb_nitro_idle.border_color = Color(0.26, 0.44, 0.56, 0.65)
	_sb_nitro_idle.set_border_width_all(1)
	_sb_nitro_idle.set_corner_radius_all(12)

	_sb_nitro_ready = StyleBoxFlat.new()
	_sb_nitro_ready.bg_color = Color(0.02, 0.22, 0.34, 0.88)
	_sb_nitro_ready.border_color = Color(0.18, 0.88, 1.0, 0.98)
	_sb_nitro_ready.set_border_width_all(2)
	_sb_nitro_ready.set_corner_radius_all(12)

	_sb_nitro_active = StyleBoxFlat.new()
	_sb_nitro_active.bg_color = Color(0.32, 0.16, 0.02, 0.94)
	_sb_nitro_active.border_color = Color(1.0, 0.78, 0.22, 1.0)
	_sb_nitro_active.set_border_width_all(2)
	_sb_nitro_active.set_corner_radius_all(12)

	nitro_btn = Button.new()
	nitro_btn.text = "⚡ NITRO"
	nitro_btn.focus_mode = Control.FOCUS_NONE
	nitro_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nitro_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	nitro_btn.offset_left = -536; nitro_btn.offset_right = -400
	nitro_btn.offset_top = -94; nitro_btn.offset_bottom = -26
	nitro_btn.pivot_offset = Vector2(68, 34)
	nitro_btn.add_theme_font_size_override("font_size", 16)
	nitro_btn.add_theme_stylebox_override("normal", _sb_nitro_idle)
	nitro_btn.add_theme_stylebox_override("hover", _sb_nitro_idle)
	nitro_btn.add_theme_stylebox_override("pressed", _sb_nitro_active)
	nitro_btn.add_theme_color_override("font_color", Color(0.68, 0.88, 0.98))
	root_ctrl.add_child(nitro_btn)
	set_auto_gas(auto_gas_enabled)
	set_control_mode(control_mode)


func set_control_mode(mode: String) -> void:
	control_mode = "arrows" if mode == "arrows" else "wheel"
	var use_arrows := (control_mode == "arrows")
	if wheel_rect: wheel_rect.visible = not use_arrows
	if wheel_arc_ctrl: wheel_arc_ctrl.visible = not use_arrows
	if arrow_left_btn: arrow_left_btn.visible = use_arrows
	if arrow_right_btn: arrow_right_btn.visible = use_arrows
	if nitro_btn:
		if use_arrows:
			nitro_btn.offset_left = -434; nitro_btn.offset_right = -298
		else:
			nitro_btn.offset_left = -536; nitro_btn.offset_right = -400
	# Clear held steer touches cleanly when switching modes
	_steer_held = false
	_arrow_left_held = false
	_arrow_right_held = false
	_steer_finger_id = -999
	_steer_raw = 0.0
	steer_value = 0.0
	if wheel_arc_ctrl: wheel_arc_ctrl.queue_redraw()


func set_auto_gas(on: bool) -> void:
	auto_gas_enabled = on
	if auto_btn:
		auto_btn.text = "AUTO GAS: ON" if on else "AUTO GAS: OFF"
		auto_btn.add_theme_stylebox_override("normal", _sb_on if on else _sb_off)
		auto_btn.add_theme_stylebox_override("hover", _sb_on if on else _sb_off)
		auto_btn.add_theme_color_override("font_color", Color(0.62, 1.0, 0.84) if on else Color(0.84, 0.92, 0.88))
	# Hide gas pedal when Auto Gas is ON, and frame the 1.5x Brake pedal cleanly under AUTO GAS!
	if gas_rect:
		gas_rect.visible = not on
		if on:
			_raw_gas = 0.0
			gas_value = 0.0
	if brake_rect:
		if on:
			brake_rect.offset_left = 36; brake_rect.offset_right = 180
		else:
			brake_rect.offset_left = 18; brake_rect.offset_right = 162
	if auto_btn:
		if on:
			auto_btn.offset_left = 20; auto_btn.offset_right = 214
		else:
			auto_btn.offset_left = 18; auto_btn.offset_right = 276


func toggle_auto_gas() -> void:
	set_auto_gas(not auto_gas_enabled)
	auto_gas_toggled.emit(auto_gas_enabled)


func _hit_role(pos: Vector2) -> String:
	# Tight non-overlapping hitboxes so big thumbs never trigger the wrong neighboring control!
	if auto_btn.get_global_rect().grow_individual(14.0, 12.0, 14.0, 6.0).has_point(pos): return "auto"
	if nitro_btn and nitro_btn.get_global_rect().grow_individual(14.0, 14.0, 6.0, 14.0).has_point(pos): return "nitro"
	if brake_rect.get_global_rect().grow_individual(18.0, 12.0, 18.0 if auto_gas_enabled else 4.0, 16.0).has_point(pos): return "brake"
	if gas_rect.visible and gas_rect.get_global_rect().grow_individual(4.0, 4.0, 16.0, 16.0).has_point(pos): return "gas"
	if control_mode == "arrows":
		if arrow_left_btn and arrow_left_btn.get_global_rect().grow_individual(8.0, 26.0, 4.0, 22.0).has_point(pos): return "arrow_left"
		if arrow_right_btn and arrow_right_btn.get_global_rect().grow_individual(4.0, 26.0, 24.0, 22.0).has_point(pos): return "arrow_right"
		return ""
	# Generous big-thumb steering wheel zone across lower-right side so thumbs never miss the wheel!
	var vp_sz := root_ctrl.get_viewport_rect().size
	if wheel_rect.get_global_rect().grow_individual(12.0, 28.0, 24.0, 12.0).has_point(pos): return "steer"
	if pos.x > vp_sz.x * 0.64 and pos.y > vp_sz.y * 0.44: return "steer"
	return ""


func _recompute_values() -> void:
	var g := 0.0; var b := 0.0; var has_steer := false; var has_nitro := false
	var has_left := false; var has_right := false
	for fid in active_touches.keys():
		var role := str(active_touches[fid]["role"])
		match role:
			"gas": g = 1.0
			"brake": b = 1.0
			"steer":
				if fid == _steer_finger_id:
					has_steer = true
			"arrow_left": has_left = true
			"arrow_right": has_right = true
			"nitro": has_nitro = true
	_raw_gas = g if not auto_gas_enabled else 0.0
	_raw_brake = b
	_steer_held = has_steer
	_arrow_left_held = has_left
	_arrow_right_held = has_right
	nitro_pressed = has_nitro


func set_nitro_feedback(charge_01: float, active_on: bool) -> void:
	if not nitro_btn: return
	if active_on:
		nitro_btn.text = "⚡ BOOST!"
		nitro_btn.add_theme_stylebox_override("normal", _sb_nitro_active)
		nitro_btn.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
		nitro_btn.scale = Vector2(1.05, 1.05)
	elif charge_01 >= 0.25:
		nitro_btn.text = "⚡ NITRO"
		nitro_btn.add_theme_stylebox_override("normal", _sb_nitro_ready)
		nitro_btn.add_theme_color_override("font_color", Color(0.54, 0.96, 1.0))
		nitro_btn.scale = Vector2.ONE
	else:
		nitro_btn.text = "NITRO %d%%" % int(round(charge_01 * 100.0))
		nitro_btn.add_theme_stylebox_override("normal", _sb_nitro_idle)
		nitro_btn.add_theme_color_override("font_color", Color(0.60, 0.72, 0.80))
		nitro_btn.scale = Vector2.ONE


func _process(delta: float) -> void:
	# Smooth progressive real-pedal travel (brake bites crisp, throttle builds & releases naturally)
	var target_brake := _raw_brake
	var target_gas := 0.0 if target_brake > 0.05 else (_raw_gas if _raw_gas > 0.05 else (1.0 if auto_gas_enabled else 0.0))
	var g_rate := 6.0 if target_gas > gas_value else 7.4
	var b_rate := 9.2 if target_brake > brake_value else 11.2
	gas_value = move_toward(gas_value, target_gas, g_rate * delta)
	brake_value = move_toward(brake_value, target_brake, b_rate * delta)

	# Rock-solid filtered steering (supports both horizontal-drag WHEEL and crisp LEFT/RIGHT ARROWS!)
	if control_mode == "arrows":
		var tgt := (-1.0 if _arrow_left_held else 0.0) + (1.0 if _arrow_right_held else 0.0)
		var rate := 6.8 if absf(tgt) > 0.1 else 7.8
		steer_value = move_toward(steer_value, tgt, rate * delta)
	elif not _steer_held:
		_steer_raw = move_toward(_steer_raw, 0.0, 5.8 * delta)
		steer_value = move_toward(steer_value, 0.0, 5.8 * delta)
	else:
		var dz := 0.0
		if absf(_steer_raw) > STEER_DEADZONE:
			dz = signf(_steer_raw) * ((absf(_steer_raw) - STEER_DEADZONE) / (1.0 - STEER_DEADZONE))
		steer_value = lerpf(steer_value, dz, clampf(delta * 20.0, 0.0, 1.0))


func _wheel_center() -> Vector2:
	return wheel_rect.get_global_rect().get_center()


func _handle_press(fid: int, pos: Vector2) -> void:
	var role := _hit_role(pos)
	if role == "auto":
		toggle_auto_gas()
		return
	if role != "":
		if role == "steer":
			# Only lock the first active steering finger so accidental palm/second touches never hijack steering!
			if _steer_finger_id != -999 and active_touches.has(_steer_finger_id):
				return
			_steer_finger_id = fid
			_steer_anchor_x = pos.x
			_steer_anchor_val = _steer_raw
		active_touches[fid] = {"role": role}
		_recompute_values()


func _handle_release(fid: int) -> void:
	if active_touches.has(fid):
		active_touches.erase(fid)
		if fid == _steer_finger_id:
			_steer_finger_id = -999
			# Promote another finger already holding steer zone if present
			for other_fid in active_touches.keys():
				if str(active_touches[other_fid]["role"]) == "steer":
					_steer_finger_id = other_fid
					break
		_recompute_values()


func _draw_wheel_arc() -> void:
	if wheel_arc_ctrl == null: return
	var c := wheel_arc_ctrl.size * 0.5
	var rad := WHEEL_SIZE * 0.455
	var top := -PI * 0.5
	var max_rad := deg_to_rad(MAX_WHEEL_VISUAL_DEG)
	# Subtle dark guide track spanning exact ±135° lock range
	wheel_arc_ctrl.draw_arc(c, rad, top - max_rad, top + max_rad, 48, Color(0.05, 0.09, 0.14, 0.46), 6.0, true)
	# Crisp white Top-Dead-Center tick (straight ahead reference)
	var p_in := c + Vector2(0, -(rad - 7.0))
	var p_out := c + Vector2(0, -(rad + 7.0))
	wheel_arc_ctrl.draw_line(p_in, p_out, Color(0.96, 0.99, 1.0, 0.85), 2.5, true)
	# Live glowing steering arc from 12 o'clock to current wheel angle
	var cur_a := wheel_visual_angle
	if absf(cur_a) > 0.03:
		var a0 := minf(top, top + cur_a)
		var a1 := maxf(top, top + cur_a)
		var col := Color(0.24, 0.94, 1.0, 0.92) if _steer_held else Color(0.24, 0.90, 0.72, 0.65)
		wheel_arc_ctrl.draw_arc(c, rad, a0, a1, 28, col, 4.5, true)


func _handle_drag(fid: int, pos: Vector2) -> void:
	if fid != _steer_finger_id:
		return
	if active_touches.has(fid) and str(active_touches[fid]["role"]) == "steer":
		var dx := pos.x - _steer_anchor_x
		# Zero-overshoot horizontal steering: reversing direction responds on pixel #1 even after full lock!
		var vp_w := maxf(800.0, root_ctrl.get_viewport_rect().size.x)
		var drag_span := clampf(vp_w * 0.092, STEER_DRAG_MIN_PX, STEER_DRAG_MAX_PX)
		var unclamped := _steer_anchor_val + dx / drag_span
		if unclamped > 1.0:
			_steer_anchor_x = pos.x - (1.0 - _steer_anchor_val) * drag_span
			_steer_raw = 1.0
		elif unclamped < -1.0:
			_steer_anchor_x = pos.x - (-1.0 - _steer_anchor_val) * drag_span
			_steer_raw = -1.0
		else:
			_steer_raw = unclamped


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
	if control_mode == "arrows":
		if arrow_left_btn:
			arrow_left_btn.add_theme_stylebox_override("normal", _sb_arrow_active if _arrow_left_held else _sb_arrow_idle)
			arrow_left_btn.scale = Vector2(0.93, 0.93) if _arrow_left_held else Vector2.ONE
			arrow_left_btn.add_theme_color_override("font_color", Color(0.42, 0.98, 1.0) if _arrow_left_held else Color(0.84, 0.96, 1.0))
		if arrow_right_btn:
			arrow_right_btn.add_theme_stylebox_override("normal", _sb_arrow_active if _arrow_right_held else _sb_arrow_idle)
			arrow_right_btn.scale = Vector2(0.93, 0.93) if _arrow_right_held else Vector2.ONE
			arrow_right_btn.add_theme_color_override("font_color", Color(0.42, 0.98, 1.0) if _arrow_right_held else Color(0.84, 0.96, 1.0))
	else:
		# Smooth realistic ±135° visual lock — directly matches car steering rack with ZERO crazy 360° jitter!
		var disp_steer := steer_value if _steer_held else clampf(steer_in, -1.0, 1.0)
		var target_ang := deg_to_rad(disp_steer * MAX_WHEEL_VISUAL_DEG)
		wheel_visual_angle = lerpf(wheel_visual_angle, target_ang, clampf(delta * 18.0, 0.0, 1.0))
		wheel_rect.rotation = wheel_visual_angle
		wheel_rect.modulate = Color(1.0, 1.0, 1.0, 1.0 if (_steer_held or absf(disp_steer) > 0.05) else 0.90)
		if wheel_arc_ctrl:
			wheel_arc_ctrl.queue_redraw()

	if gas_rect.visible:
		var gs := lerpf(1.0, 0.88, clampf(gas_in, 0.0, 1.0))
		gas_rect.scale = Vector2(gs, gs)
		gas_rect.modulate = Color(0.86, 1.0, 0.92, 1.0) if gas_in > 0.1 else Color(1, 1, 1, 0.88)

	var bs := lerpf(1.0, 0.88, clampf(brake_in, 0.0, 1.0))
	brake_rect.scale = Vector2(bs, bs)
	brake_rect.modulate = Color(1.0, 0.78, 0.78, 1.0) if brake_in > 0.1 else Color(1, 1, 1, 0.88)
