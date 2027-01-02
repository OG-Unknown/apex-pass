extends CanvasLayer

## Sleek Asphalt 8 Mobile Controls for Apex Pass
## Supports 3 instant, responsive, non-cluttered steering modes:
## - "arrows" (default): Bottom-LEFT sleek ◀ / ▶ steering pads; Bottom-RIGHT NITRO & BRAKE/DRIFT (+ optional GAS).
## - "tap":              Classic Asphalt 8! Tap anywhere on Left/Right screen halves to steer; corner NITRO & BRAKE.
## - "wheel":            Compact 212x212 GT3 Carbon Wheel (bottom-left) — works on BOTH tap left/right AND horizontal drag ±135°!
## Fully multi-touch safe AND guards against emulated mouse events double-firing touch buttons.

signal auto_gas_toggled(enabled: bool)

var root_ctrl: Control
var wheel_arc_ctrl: Control
var wheel_rect: TextureRect
var arrow_left_btn: Button
var arrow_right_btn: Button
var tap_left_hint: Label
var tap_right_hint: Label
var gas_rect: TextureRect
var brake_rect: TextureRect
var auto_btn: Button
var nitro_btn: Button

var control_mode := "arrows"   # "arrows", "tap", "wheel"
var steer_value := 0.0         # -1.0 (left) to +1.0 (right)
var gas_value := 0.0           # 0.0 to 1.0
var brake_value := 0.0         # 0.0 to 1.0
var nitro_pressed := false
var drift_pressed := false
var auto_gas_enabled := true

const WHEEL_SIZE := 212.0            # Sleek compact Asphalt-8 scale (no longer eats 25% of screen!)
const MAX_WHEEL_VISUAL_DEG := 135.0
const STEER_DRAG_SPAN_PX := 88.0
const STEER_DEADZONE := 0.025

var _raw_gas := 0.0
var _raw_brake := 0.0
var _arrow_left_held := false
var _arrow_right_held := false
var _tap_left_held := false
var _tap_right_held := false
var _steer_anchor_x := 0.0
var _steer_anchor_val := 0.0
var _steer_raw := 0.0
var _steer_held := false
var _steer_finger_id := -999
var _last_touch_msec := -10000
var _auto_toggle_cd_msec := -10000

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

	# --- LEFT SIDE: Steering (Arrows, Tap Hints, OR Compact Wheel) ---
	_sb_arrow_idle = StyleBoxFlat.new()
	_sb_arrow_idle.bg_color = Color(0.04, 0.08, 0.14, 0.56)
	_sb_arrow_idle.border_color = Color(0.32, 0.86, 1.0, 0.72)
	_sb_arrow_idle.set_border_width_all(2)
	_sb_arrow_idle.set_corner_radius_all(14)
	_sb_arrow_idle.skew = Vector2(-0.10, 0.0)

	_sb_arrow_active = StyleBoxFlat.new()
	_sb_arrow_active.bg_color = Color(0.06, 0.44, 0.62, 0.90)
	_sb_arrow_active.border_color = Color(0.45, 0.98, 1.0, 1.0)
	_sb_arrow_active.set_border_width_all(3)
	_sb_arrow_active.set_corner_radius_all(14)
	_sb_arrow_active.skew = Vector2(-0.10, 0.0)

	arrow_left_btn = Button.new()
	arrow_left_btn.text = "◀"
	arrow_left_btn.focus_mode = Control.FOCUS_NONE
	arrow_left_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow_left_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	arrow_left_btn.offset_left = 26; arrow_left_btn.offset_right = 132
	arrow_left_btn.offset_top = -126; arrow_left_btn.offset_bottom = -24
	arrow_left_btn.pivot_offset = Vector2(53, 51)
	arrow_left_btn.add_theme_font_size_override("font_size", 38)
	arrow_left_btn.add_theme_stylebox_override("normal", _sb_arrow_idle)
	arrow_left_btn.add_theme_stylebox_override("hover", _sb_arrow_idle)
	arrow_left_btn.add_theme_stylebox_override("pressed", _sb_arrow_active)
	arrow_left_btn.add_theme_color_override("font_color", Color(0.88, 0.98, 1.0))
	root_ctrl.add_child(arrow_left_btn)

	arrow_right_btn = Button.new()
	arrow_right_btn.text = "▶"
	arrow_right_btn.focus_mode = Control.FOCUS_NONE
	arrow_right_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow_right_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	arrow_right_btn.offset_left = 148; arrow_right_btn.offset_right = 254
	arrow_right_btn.offset_top = -126; arrow_right_btn.offset_bottom = -24
	arrow_right_btn.pivot_offset = Vector2(53, 51)
	arrow_right_btn.add_theme_font_size_override("font_size", 38)
	arrow_right_btn.add_theme_stylebox_override("normal", _sb_arrow_idle)
	arrow_right_btn.add_theme_stylebox_override("hover", _sb_arrow_idle)
	arrow_right_btn.add_theme_stylebox_override("pressed", _sb_arrow_active)
	arrow_right_btn.add_theme_color_override("font_color", Color(0.88, 0.98, 1.0))
	root_ctrl.add_child(arrow_right_btn)

	# Subtle translucent Tap-to-Steer screen hints (only visible in "tap" mode!)
	tap_left_hint = Label.new()
	tap_left_hint.text = "‹  TAP STEER"
	tap_left_hint.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	tap_left_hint.offset_left = 22; tap_left_hint.offset_right = 200
	tap_left_hint.offset_top = -16; tap_left_hint.offset_bottom = 16
	tap_left_hint.add_theme_font_size_override("font_size", 18)
	tap_left_hint.add_theme_color_override("font_color", Color(0.75, 0.96, 1.0, 0.42))
	tap_left_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tap_left_hint.visible = false
	root_ctrl.add_child(tap_left_hint)

	tap_right_hint = Label.new()
	tap_right_hint.text = "TAP STEER  ›"
	tap_right_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tap_right_hint.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	tap_right_hint.offset_left = -200; tap_right_hint.offset_right = -22
	tap_right_hint.offset_top = -16; tap_right_hint.offset_bottom = 16
	tap_right_hint.add_theme_font_size_override("font_size", 18)
	tap_right_hint.add_theme_color_override("font_color", Color(0.75, 0.96, 1.0, 0.42))
	tap_right_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tap_right_hint.visible = false
	root_ctrl.add_child(tap_right_hint)

	# Compact GT3 Steering Wheel (bottom-left! Works on TAP left/right AND horizontal drag!)
	wheel_arc_ctrl = Control.new()
	wheel_arc_ctrl.size = Vector2(WHEEL_SIZE + 12.0, WHEEL_SIZE + 12.0)
	wheel_arc_ctrl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	wheel_arc_ctrl.offset_left = 18; wheel_arc_ctrl.offset_right = 18 + WHEEL_SIZE + 12.0
	wheel_arc_ctrl.offset_top = -(WHEEL_SIZE + 26.0); wheel_arc_ctrl.offset_bottom = -14
	wheel_arc_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel_arc_ctrl.draw.connect(_draw_wheel_arc)
	wheel_arc_ctrl.visible = false
	root_ctrl.add_child(wheel_arc_ctrl)

	wheel_rect = TextureRect.new()
	wheel_rect.texture = load("res://assets/textures_v16/steering_wheel.png")
	wheel_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wheel_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wheel_rect.size = Vector2(WHEEL_SIZE, WHEEL_SIZE)
	wheel_rect.pivot_offset = Vector2(WHEEL_SIZE * 0.5, WHEEL_SIZE * 0.5)
	wheel_rect.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	wheel_rect.offset_left = 24; wheel_rect.offset_right = 24 + WHEEL_SIZE
	wheel_rect.offset_top = -(WHEEL_SIZE + 20.0); wheel_rect.offset_bottom = -20
	wheel_rect.modulate = Color(1, 1, 1, 0.88)
	wheel_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wheel_rect.visible = false
	root_ctrl.add_child(wheel_rect)

	# --- RIGHT SIDE: Pedals (Brake + optional Gas) & Electric NITRO Button ---
	brake_rect = TextureRect.new()
	brake_rect.texture = load("res://assets/textures_v16/pedal_brake.png")
	brake_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	brake_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brake_rect.size = Vector2(96, 126)
	brake_rect.pivot_offset = Vector2(48, 108)
	brake_rect.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	brake_rect.offset_left = -268; brake_rect.offset_right = -172
	brake_rect.offset_top = -146; brake_rect.offset_bottom = -20
	brake_rect.modulate = Color(1, 1, 1, 0.90)
	brake_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(brake_rect)

	gas_rect = TextureRect.new()
	gas_rect.texture = load("res://assets/textures_v16/pedal_gas.png")
	gas_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gas_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gas_rect.size = Vector2(82, 126)
	gas_rect.pivot_offset = Vector2(41, 108)
	gas_rect.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	gas_rect.offset_left = -108; gas_rect.offset_right = -26
	gas_rect.offset_top = -146; gas_rect.offset_bottom = -20
	gas_rect.modulate = Color(1, 1, 1, 0.90)
	gas_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(gas_rect)

	# Compact sleek Asphalt-8 NITRO trigger pill (right corner!)
	_sb_nitro_idle = StyleBoxFlat.new()
	_sb_nitro_idle.bg_color = Color(0.03, 0.06, 0.12, 0.62)
	_sb_nitro_idle.border_color = Color(0.28, 0.48, 0.62, 0.65)
	_sb_nitro_idle.set_border_width_all(2)
	_sb_nitro_idle.set_corner_radius_all(14)
	_sb_nitro_idle.skew = Vector2(-0.10, 0.0)

	_sb_nitro_ready = StyleBoxFlat.new()
	_sb_nitro_ready.bg_color = Color(0.02, 0.30, 0.52, 0.88)
	_sb_nitro_ready.border_color = Color(0.28, 0.94, 1.0, 1.0)
	_sb_nitro_ready.set_border_width_all(2)
	_sb_nitro_ready.set_corner_radius_all(14)
	_sb_nitro_ready.skew = Vector2(-0.10, 0.0)

	_sb_nitro_active = StyleBoxFlat.new()
	_sb_nitro_active.bg_color = Color(0.56, 0.22, 0.02, 0.94)
	_sb_nitro_active.border_color = Color(1.0, 0.84, 0.24, 1.0)
	_sb_nitro_active.set_border_width_all(3)
	_sb_nitro_active.set_corner_radius_all(14)
	_sb_nitro_active.skew = Vector2(-0.10, 0.0)

	nitro_btn = Button.new()
	nitro_btn.text = "⚡ NITRO"
	nitro_btn.focus_mode = Control.FOCUS_NONE
	nitro_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nitro_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	nitro_btn.offset_left = -158; nitro_btn.offset_right = -24
	nitro_btn.offset_top = -126; nitro_btn.offset_bottom = -24
	nitro_btn.pivot_offset = Vector2(67, 51)
	nitro_btn.add_theme_font_size_override("font_size", 18)
	nitro_btn.add_theme_stylebox_override("normal", _sb_nitro_idle)
	nitro_btn.add_theme_stylebox_override("hover", _sb_nitro_idle)
	nitro_btn.add_theme_stylebox_override("pressed", _sb_nitro_active)
	nitro_btn.add_theme_color_override("font_color", Color(0.76, 0.94, 1.0))
	root_ctrl.add_child(nitro_btn)

	# Compact AUTO GAS pill neatly above right pedals (easy toggle, zero clutter!)
	_sb_off = StyleBoxFlat.new()
	_sb_off.bg_color = Color(0.04, 0.06, 0.09, 0.68)
	_sb_off.border_color = Color(0.45, 0.56, 0.62, 0.72)
	_sb_off.set_border_width_all(1)
	_sb_off.set_corner_radius_all(8)
	_sb_off.skew = Vector2(-0.10, 0.0)
	_sb_off.content_margin_left = 10; _sb_off.content_margin_right = 10
	_sb_off.content_margin_top = 4; _sb_off.content_margin_bottom = 4

	_sb_on = StyleBoxFlat.new()
	_sb_on.bg_color = Color(0.04, 0.28, 0.20, 0.86)
	_sb_on.border_color = Color(0.24, 0.98, 0.68, 0.96)
	_sb_on.set_border_width_all(2)
	_sb_on.set_corner_radius_all(8)
	_sb_on.skew = Vector2(-0.10, 0.0)
	_sb_on.content_margin_left = 10; _sb_on.content_margin_right = 10
	_sb_on.content_margin_top = 4; _sb_on.content_margin_bottom = 4

	auto_btn = Button.new()
	auto_btn.text = "AUTO GAS: ON"
	auto_btn.focus_mode = Control.FOCUS_NONE
	auto_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	auto_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	auto_btn.offset_left = -172; auto_btn.offset_right = -24
	auto_btn.offset_top = -172; auto_btn.offset_bottom = -138
	auto_btn.add_theme_font_size_override("font_size", 11)
	auto_btn.add_theme_stylebox_override("normal", _sb_on)
	auto_btn.add_theme_stylebox_override("hover", _sb_on)
	auto_btn.add_theme_stylebox_override("pressed", _sb_on)
	auto_btn.add_theme_color_override("font_color", Color(0.68, 1.0, 0.86))
	root_ctrl.add_child(auto_btn)

	set_auto_gas(auto_gas_enabled)
	set_control_mode(control_mode)


func set_control_mode(mode: String) -> void:
	if mode == "wheel" or mode == "tap" or mode == "arrows":
		control_mode = mode
	else:
		control_mode = "arrows"
	var use_arrows := (control_mode == "arrows")
	var use_wheel := (control_mode == "wheel")
	var use_tap := (control_mode == "tap")
	if wheel_rect: wheel_rect.visible = use_wheel
	if wheel_arc_ctrl: wheel_arc_ctrl.visible = use_wheel
	if arrow_left_btn: arrow_left_btn.visible = use_arrows
	if arrow_right_btn: arrow_right_btn.visible = use_arrows
	if tap_left_hint: tap_left_hint.visible = use_tap
	if tap_right_hint: tap_right_hint.visible = use_tap
	active_touches.clear()
	_steer_held = false
	_arrow_left_held = false
	_arrow_right_held = false
	_tap_left_held = false
	_tap_right_held = false
	_steer_finger_id = -999
	_steer_raw = 0.0
	steer_value = 0.0
	if wheel_arc_ctrl: wheel_arc_ctrl.queue_redraw()
	_layout_right_controls()


func _layout_right_controls() -> void:
	if auto_gas_enabled:
		if gas_rect: gas_rect.visible = false
		if nitro_btn:
			nitro_btn.offset_left = -156; nitro_btn.offset_right = -24
			nitro_btn.offset_top = -126; nitro_btn.offset_bottom = -24
		if brake_rect:
			brake_rect.offset_left = -268; brake_rect.offset_right = -172
			brake_rect.offset_top = -142; brake_rect.offset_bottom = -18
		if auto_btn:
			auto_btn.offset_left = -170; auto_btn.offset_right = -24
			auto_btn.offset_top = -168; auto_btn.offset_bottom = -136
	else:
		if gas_rect:
			gas_rect.visible = true
			gas_rect.offset_left = -106; gas_rect.offset_right = -24
			gas_rect.offset_top = -142; gas_rect.offset_bottom = -18
		if brake_rect:
			brake_rect.offset_left = -214; brake_rect.offset_right = -118
			brake_rect.offset_top = -142; brake_rect.offset_bottom = -18
		if nitro_btn:
			nitro_btn.offset_left = -156; nitro_btn.offset_right = -24
			nitro_btn.offset_top = -222; nitro_btn.offset_bottom = -154
		if auto_btn:
			auto_btn.offset_left = -316; auto_btn.offset_right = -170
			auto_btn.offset_top = -204; auto_btn.offset_bottom = -172


func set_auto_gas(on: bool) -> void:
	auto_gas_enabled = on
	if auto_btn:
		auto_btn.text = "AUTO GAS: ON" if on else "AUTO GAS: OFF"
		auto_btn.add_theme_stylebox_override("normal", _sb_on if on else _sb_off)
		auto_btn.add_theme_stylebox_override("hover", _sb_on if on else _sb_off)
		auto_btn.add_theme_color_override("font_color", Color(0.68, 1.0, 0.86) if on else Color(0.84, 0.90, 0.94))
	if on:
		_raw_gas = 0.0
		gas_value = 0.0
	_layout_right_controls()


func toggle_auto_gas() -> void:
	var now := Time.get_ticks_msec()
	if now - _auto_toggle_cd_msec < 180:
		return
	_auto_toggle_cd_msec = now
	set_auto_gas(not auto_gas_enabled)
	auto_gas_toggled.emit(auto_gas_enabled)


func _hit_role(pos: Vector2) -> String:
	var vp_sz := root_ctrl.get_viewport_rect().size
	if auto_btn and auto_btn.get_global_rect().grow(10.0).has_point(pos): return "auto"
	if nitro_btn and nitro_btn.get_global_rect().grow(10.0).has_point(pos): return "nitro"
	if brake_rect and brake_rect.get_global_rect().grow(10.0).has_point(pos): return "brake"
	if gas_rect and gas_rect.visible and gas_rect.get_global_rect().grow(10.0).has_point(pos): return "gas"

	if control_mode == "arrows":
		if arrow_left_btn and arrow_left_btn.get_global_rect().grow_individual(18.0, 26.0, 6.0, 20.0).has_point(pos): return "arrow_left"
		if arrow_right_btn and arrow_right_btn.get_global_rect().grow_individual(6.0, 26.0, 18.0, 20.0).has_point(pos): return "arrow_right"
		# Also allow pressing near bottom-left half to avoid missing arrows on fast corners!
		if pos.x < vp_sz.x * 0.42 and pos.y > vp_sz.y * 0.56:
			var split_x := (arrow_left_btn.get_global_rect().end.x + arrow_right_btn.get_global_rect().position.x) * 0.5
			return "arrow_left" if pos.x < split_x else "arrow_right"
		return ""
	elif control_mode == "tap":
		# Classic Asphalt 8: ignore top HUD bar (pause/minimap), otherwise Left half = LEFT, Right half = RIGHT!
		if pos.y < vp_sz.y * 0.16:
			return ""
		return "tap_left" if pos.x < vp_sz.x * 0.5 else "tap_right"
	else:
		if wheel_rect and wheel_rect.get_global_rect().grow(24.0).has_point(pos): return "steer"
		if pos.x < vp_sz.x * 0.42 and pos.y > vp_sz.y * 0.44: return "steer"
		return ""


func _recompute_values() -> void:
	var g := 0.0; var b := 0.0; var has_steer := false; var has_nitro := false
	var has_left := false; var has_right := false
	var has_tap_l := false; var has_tap_r := false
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
			"tap_left": has_tap_l = true
			"tap_right": has_tap_r = true
			"nitro": has_nitro = true
	_raw_gas = g if not auto_gas_enabled else 0.0
	_raw_brake = b
	_steer_held = has_steer
	_arrow_left_held = has_left
	_arrow_right_held = has_right
	_tap_left_held = has_tap_l
	_tap_right_held = has_tap_r
	nitro_pressed = has_nitro


func set_nitro_feedback(charge_01: float, active_on: bool) -> void:
	if not nitro_btn: return
	if active_on:
		nitro_btn.text = "⚡ BOOST!"
		nitro_btn.add_theme_stylebox_override("normal", _sb_nitro_active)
		nitro_btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
		nitro_btn.scale = Vector2(1.06, 1.06)
	elif charge_01 >= 0.22:
		nitro_btn.text = "⚡ NITRO"
		nitro_btn.add_theme_stylebox_override("normal", _sb_nitro_ready)
		nitro_btn.add_theme_color_override("font_color", Color(0.58, 0.98, 1.0))
		nitro_btn.scale = Vector2.ONE
	else:
		nitro_btn.text = "NITRO\n%d%%" % int(round(charge_01 * 100.0))
		nitro_btn.add_theme_stylebox_override("normal", _sb_nitro_idle)
		nitro_btn.add_theme_color_override("font_color", Color(0.64, 0.76, 0.84))
		nitro_btn.scale = Vector2.ONE


func _process(delta: float) -> void:
	var target_brake := _raw_brake
	var target_gas := 0.0 if target_brake > 0.05 else (_raw_gas if _raw_gas > 0.05 else (1.0 if auto_gas_enabled else 0.0))
	gas_value = move_toward(gas_value, target_gas, (8.0 if target_gas > gas_value else 9.0) * delta)
	brake_value = move_toward(brake_value, target_brake, (10.5 if target_brake > brake_value else 12.0) * delta)

	if control_mode == "arrows":
		var tgt := (-1.0 if _arrow_left_held else 0.0) + (1.0 if _arrow_right_held else 0.0)
		var rate := 8.8 if absf(tgt) > 0.1 else 9.5
		steer_value = move_toward(steer_value, tgt, rate * delta)
	elif control_mode == "tap":
		var tgt := (-1.0 if _tap_left_held else 0.0) + (1.0 if _tap_right_held else 0.0)
		var rate := 8.8 if absf(tgt) > 0.1 else 9.5
		steer_value = move_toward(steer_value, tgt, rate * delta)
	elif not _steer_held:
		_steer_raw = move_toward(_steer_raw, 0.0, 7.5 * delta)
		steer_value = move_toward(steer_value, 0.0, 7.5 * delta)
	else:
		var dz := 0.0
		if absf(_steer_raw) > STEER_DEADZONE:
			dz = signf(_steer_raw) * ((absf(_steer_raw) - STEER_DEADZONE) / (1.0 - STEER_DEADZONE))
		steer_value = lerpf(steer_value, dz, clampf(delta * 24.0, 0.0, 1.0))


func _handle_press(fid: int, pos: Vector2) -> void:
	var role := _hit_role(pos)
	if role == "auto":
		toggle_auto_gas()
		return
	if role != "":
		if role == "steer":
			if _steer_finger_id != -999 and active_touches.has(_steer_finger_id):
				return
			_steer_finger_id = fid
			_steer_anchor_x = pos.x
			# Instant Asphalt-8 tap response on wheel: tapping left/right rim IMMEDIATELY steers that direction,
			# AND dragging smoothly adjusts lock from that point!
			var wr := wheel_rect.get_global_rect()
			var rel_x := (pos.x - wr.get_center().x) / maxf(40.0, wr.size.x * 0.42)
			if absf(rel_x) > 0.22:
				_steer_raw = clampf(rel_x, -1.0, 1.0)
			else:
				_steer_raw = 0.0
			_steer_anchor_val = _steer_raw
		active_touches[fid] = {"role": role}
		_recompute_values()


func _handle_release(fid: int) -> void:
	if active_touches.has(fid):
		active_touches.erase(fid)
		if fid == _steer_finger_id:
			_steer_finger_id = -999
			for other_fid in active_touches.keys():
				if str(active_touches[other_fid]["role"]) == "steer":
					_steer_finger_id = other_fid
					break
		_recompute_values()


func _draw_wheel_arc() -> void:
	if wheel_arc_ctrl == null: return
	var c := wheel_arc_ctrl.size * 0.5
	var rad := WHEEL_SIZE * 0.46
	var top := -PI * 0.5
	var max_rad := deg_to_rad(MAX_WHEEL_VISUAL_DEG)
	wheel_arc_ctrl.draw_arc(c, rad, top - max_rad, top + max_rad, 32, Color(0.05, 0.09, 0.14, 0.45), 5.0, true)
	wheel_arc_ctrl.draw_line(c + Vector2(0, -(rad - 6.0)), c + Vector2(0, -(rad + 6.0)), Color(0.96, 0.99, 1.0, 0.85), 2.5, true)
	var cur_a := wheel_visual_angle
	if absf(cur_a) > 0.03:
		var col := Color(0.24, 0.96, 1.0, 0.95) if _steer_held else Color(0.24, 0.90, 0.72, 0.65)
		wheel_arc_ctrl.draw_arc(c, rad, minf(top, top + cur_a), maxf(top, top + cur_a), 20, col, 4.0, true)


func _handle_drag(fid: int, pos: Vector2) -> void:
	if fid != _steer_finger_id:
		return
	if active_touches.has(fid) and str(active_touches[fid]["role"]) == "steer":
		var dx := pos.x - _steer_anchor_x
		var unclamped := _steer_anchor_val + dx / STEER_DRAG_SPAN_PX
		if unclamped > 1.0:
			_steer_anchor_x = pos.x - (1.0 - _steer_anchor_val) * STEER_DRAG_SPAN_PX
			_steer_raw = 1.0
		elif unclamped < -1.0:
			_steer_anchor_x = pos.x - (-1.0 - _steer_anchor_val) * STEER_DRAG_SPAN_PX
			_steer_raw = -1.0
		else:
			_steer_raw = unclamped


func _input(event: InputEvent) -> void:
	if not visible: return
	var now := Time.get_ticks_msec()
	if event is InputEventScreenTouch:
		_last_touch_msec = now
		if event.pressed: _handle_press(event.index, event.position)
		else: _handle_release(event.index)
	elif event is InputEventScreenDrag:
		_last_touch_msec = now
		_handle_drag(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# Ignore Godot's touch-to-mouse emulated events AND OS mouse echoes right after real touch!
		if event.device == InputEvent.DEVICE_ID_EMULATION or now - _last_touch_msec < 260:
			return
		if event.pressed: _handle_press(-1, event.position)
		else: _handle_release(-1)
	elif event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION or now - _last_touch_msec < 260:
			return
		_handle_drag(-1, event.position)


func set_visual_feedback(steer_in: float, gas_in: float, brake_in: float, _drift_ignored: bool, delta: float) -> void:
	if control_mode == "arrows":
		var l_on := _arrow_left_held or steer_in < -0.15
		var r_on := _arrow_right_held or steer_in > 0.15
		if arrow_left_btn:
			arrow_left_btn.add_theme_stylebox_override("normal", _sb_arrow_active if l_on else _sb_arrow_idle)
			arrow_left_btn.scale = Vector2(0.92, 0.92) if l_on else Vector2.ONE
		if arrow_right_btn:
			arrow_right_btn.add_theme_stylebox_override("normal", _sb_arrow_active if r_on else _sb_arrow_idle)
			arrow_right_btn.scale = Vector2(0.92, 0.92) if r_on else Vector2.ONE
	elif control_mode == "tap":
		if tap_left_hint:
			tap_left_hint.add_theme_color_override("font_color", Color(0.32, 0.98, 1.0, 0.95) if (_tap_left_held or steer_in < -0.15) else Color(0.75, 0.96, 1.0, 0.36))
		if tap_right_hint:
			tap_right_hint.add_theme_color_override("font_color", Color(0.32, 0.98, 1.0, 0.95) if (_tap_right_held or steer_in > 0.15) else Color(0.75, 0.96, 1.0, 0.36))
	else:
		var disp_steer := steer_value if _steer_held else clampf(steer_in, -1.0, 1.0)
		var target_ang := deg_to_rad(disp_steer * MAX_WHEEL_VISUAL_DEG)
		wheel_visual_angle = lerpf(wheel_visual_angle, target_ang, clampf(delta * 20.0, 0.0, 1.0))
		if wheel_rect:
			wheel_rect.rotation = wheel_visual_angle
			wheel_rect.modulate = Color(1.0, 1.0, 1.0, 0.98 if (_steer_held or absf(disp_steer) > 0.05) else 0.84)
		if wheel_arc_ctrl:
			wheel_arc_ctrl.queue_redraw()

	if gas_rect and gas_rect.visible:
		var gs := lerpf(1.0, 0.88, clampf(gas_in, 0.0, 1.0))
		gas_rect.scale = Vector2(gs, gs)
		gas_rect.modulate = Color(0.84, 1.0, 0.92, 1.0) if gas_in > 0.1 else Color(1, 1, 1, 0.88)

	if brake_rect:
		var bs := lerpf(1.0, 0.88, clampf(brake_in, 0.0, 1.0))
		brake_rect.scale = Vector2(bs, bs)
		brake_rect.modulate = Color(1.0, 0.72, 0.72, 1.0) if brake_in > 0.1 else Color(1, 1, 1, 0.88)
