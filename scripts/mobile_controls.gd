extends CanvasLayer

## Sleek, view-preserving Mobile Touch & Desktop-Clickable Controls for Apex Pass.
## - Bottom-left: GT3 perforated leather Steering Wheel (drag left/right, rotates ±95°)
## - Bottom-right: Brushed billet-aluminum Brake & Gas pedals + compact DRIFT paddle
## - Multi-touch safe (tracks independent finger indices so you can steer + gas + drift simultaneously!)

var root_ctrl: Control
var wheel_rect: TextureRect
var gas_rect: TextureRect
var brake_rect: TextureRect
var drift_rect: TextureRect

var steer_value := 0.0       # -1.0 (left) to +1.0 (right)
var gas_value := 0.0         # 0.0 to 1.0
var brake_value := 0.0       # 0.0 to 1.0
var drift_pressed := false

var active_touches: Dictionary = {}  # finger_id (-1 for mouse) -> {"role": String, "origin_x": float}
var wheel_visual_angle := 0.0

var wheel_base_pos := Vector2.ZERO
var gas_base_pos := Vector2.ZERO
var brake_base_pos := Vector2.ZERO
var drift_base_pos := Vector2.ZERO


func _ready() -> void:
	layer = 22
	root_ctrl = Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	# Bottom-left: Compact GT3 steering wheel (118 x 118 px — thumb-friendly, keeps road view open!)
	wheel_rect = TextureRect.new()
	wheel_rect.texture = load("res://assets/textures_v16/steering_wheel.png")
	wheel_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wheel_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wheel_rect.size = Vector2(118, 118)
	wheel_rect.pivot_offset = Vector2(59, 59)
	wheel_rect.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	wheel_rect.offset_left = 24; wheel_rect.offset_right = 142
	wheel_rect.offset_top = -140; wheel_rect.offset_bottom = -22
	wheel_rect.modulate = Color(1, 1, 1, 0.88)
	wheel_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(wheel_rect)

	# Bottom-right: Compact brushed-metal GAS pedal (52 x 106 px)
	gas_rect = TextureRect.new()
	gas_rect.texture = load("res://assets/textures_v16/pedal_gas.png")
	gas_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gas_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gas_rect.size = Vector2(52, 106)
	gas_rect.pivot_offset = Vector2(26, 86)
	gas_rect.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	gas_rect.offset_left = -74; gas_rect.offset_right = -22
	gas_rect.offset_top = -126; gas_rect.offset_bottom = -20
	gas_rect.modulate = Color(1, 1, 1, 0.90)
	gas_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(gas_rect)

	# Bottom-right: Compact brushed-metal BRAKE pedal (58 x 82 px)
	brake_rect = TextureRect.new()
	brake_rect.texture = load("res://assets/textures_v16/pedal_brake.png")
	brake_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	brake_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brake_rect.size = Vector2(58, 82)
	brake_rect.pivot_offset = Vector2(29, 68)
	brake_rect.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	brake_rect.offset_left = -144; brake_rect.offset_right = -86
	brake_rect.offset_top = -102; brake_rect.offset_bottom = -20
	brake_rect.modulate = Color(1, 1, 1, 0.90)
	brake_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(brake_rect)

	# Bottom-right: Compact machined DRIFT paddle (50 x 50 px) just left of brake
	drift_rect = TextureRect.new()
	drift_rect.texture = load("res://assets/textures_v16/pedal_drift.png")
	drift_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	drift_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	drift_rect.size = Vector2(50, 50)
	drift_rect.pivot_offset = Vector2(25, 25)
	drift_rect.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	drift_rect.offset_left = -206; drift_rect.offset_right = -156
	drift_rect.offset_top = -74; drift_rect.offset_bottom = -24
	drift_rect.modulate = Color(1, 1, 1, 0.88)
	drift_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(drift_rect)


func _hit_role(pos: Vector2) -> String:
	if wheel_rect.get_global_rect().grow(22.0).has_point(pos): return "steer"
	if gas_rect.get_global_rect().grow(16.0).has_point(pos): return "gas"
	if brake_rect.get_global_rect().grow(16.0).has_point(pos): return "brake"
	if drift_rect.get_global_rect().grow(14.0).has_point(pos): return "drift"
	return ""


func _recompute_values() -> void:
	var g := 0.0; var b := 0.0; var d := false
	for fid in active_touches.keys():
		var info: Dictionary = active_touches[fid]
		match str(info["role"]):
			"gas": g = 1.0
			"brake": b = 1.0
			"drift": d = true
	gas_value = g
	brake_value = b
	drift_pressed = d
	var has_steer := false
	for fid in active_touches.keys():
		if str(active_touches[fid]["role"]) == "steer":
			has_steer = true
	if not has_steer:
		steer_value = 0.0


func _input(event: InputEvent) -> void:
	if not visible: return
	if event is InputEventScreenTouch:
		if event.pressed:
			var role := _hit_role(event.position)
			if role != "":
				active_touches[event.index] = {"role": role, "origin_x": event.position.x}
				if role == "steer":
					var center_x := wheel_rect.get_global_rect().get_center().x
					steer_value = clampf((event.position.x - center_x) / 56.0, -1.0, 1.0)
				_recompute_values()
		else:
			if active_touches.has(event.index):
				active_touches.erase(event.index)
				_recompute_values()
	elif event is InputEventScreenDrag:
		if active_touches.has(event.index) and str(active_touches[event.index]["role"]) == "steer":
			var center_x := wheel_rect.get_global_rect().get_center().x
			steer_value = clampf((event.position.x - center_x) / 56.0, -1.0, 1.0)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var role := _hit_role(event.position)
			if role != "":
				active_touches[-1] = {"role": role, "origin_x": event.position.x}
				if role == "steer":
					var center_x := wheel_rect.get_global_rect().get_center().x
					steer_value = clampf((event.position.x - center_x) / 56.0, -1.0, 1.0)
				_recompute_values()
		else:
			if active_touches.has(-1):
				active_touches.erase(-1)
				_recompute_values()
	elif event is InputEventMouseMotion:
		if active_touches.has(-1) and str(active_touches[-1]["role"]) == "steer":
			var center_x := wheel_rect.get_global_rect().get_center().x
			steer_value = clampf((event.position.x - center_x) / 56.0, -1.0, 1.0)


func set_visual_feedback(steer_in: float, gas_in: float, brake_in: float, drift_in: bool, delta: float) -> void:
	var target_ang := deg_to_rad(clampf(steer_in, -1.0, 1.0) * 95.0)
	wheel_visual_angle = lerpf(wheel_visual_angle, target_ang, clampf(delta * 14.0, 0.0, 1.0))
	wheel_rect.rotation = wheel_visual_angle
	wheel_rect.modulate = Color(1.0, 1.0, 1.0, 1.0 if absf(steer_in) > 0.05 else 0.86)

	var gs := lerpf(1.0, 0.90, clampf(gas_in, 0.0, 1.0))
	gas_rect.scale = Vector2(gs, gs)
	gas_rect.modulate = Color(0.86, 1.0, 0.92, 1.0) if gas_in > 0.1 else Color(1, 1, 1, 0.88)

	var bs := lerpf(1.0, 0.90, clampf(brake_in, 0.0, 1.0))
	brake_rect.scale = Vector2(bs, bs)
	brake_rect.modulate = Color(1.0, 0.82, 0.82, 1.0) if brake_in > 0.1 else Color(1, 1, 1, 0.88)

	var ds := 0.89 if drift_in else 1.0
	drift_rect.scale = Vector2(ds, ds)
	drift_rect.modulate = Color(1.0, 0.88, 0.56, 1.0) if drift_in else Color(1, 1, 1, 0.86)
