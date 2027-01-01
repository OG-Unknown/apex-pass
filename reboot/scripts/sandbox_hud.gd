extends CanvasLayer

## Minimal Skewed Asphalt 8-Style Sandbox HUD
## Shows live FPS / Frame ms / Draw Calls / Primitives, digital speedometer, gear, nitro bar, and GARAGE CTA.

signal garage_requested
signal camera_toggle_requested

var _perf_label: Label
var _spd_label: Label
var _gear_label: Label
var _nitro_bar: ProgressBar
var _accum := 0.0
var _frames := 0
var _car_name_label: Label


func _ready() -> void:
	layer = 12
	_build_ui()


func _make_skew(bg: Color, border: Color, bw: int = 1, lw: int = -1, rad: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	if lw >= 0: sb.border_width_left = lw
	sb.set_corner_radius_all(rad)
	sb.skew = Vector2(-0.18, 0.0)
	sb.content_margin_left = 14; sb.content_margin_right = 14
	sb.content_margin_top = 8; sb.content_margin_bottom = 8
	return sb


func _build_ui() -> void:
	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	# Top-LEFT: Live Smoothness Monitor (FPS / ms / draws / prims)
	var perf_box := PanelContainer.new()
	perf_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	perf_box.offset_left = 20; perf_box.offset_top = 16
	perf_box.add_theme_stylebox_override("panel", _make_skew(Color(0.05, 0.067, 0.102, 0.84), Color(0.0, 0.847, 1.0, 0.80), 1, 4, 3))
	var pv := VBoxContainer.new(); pv.add_theme_constant_override("separation", 2)
	_car_name_label = Label.new()
	var meta := GameState.get_car_meta()
	_car_name_label.text = "%s %s  •  STAGE 1 SANDBOX" % [str(meta["brand"]), str(meta["model"])]
	_car_name_label.add_theme_font_size_override("font_size", 11)
	_car_name_label.add_theme_color_override("font_color", Color(0.0, 0.847, 1.0))
	_perf_label = Label.new()
	_perf_label.text = "-- FPS | -- ms | draws=-- | prims=--K"
	_perf_label.add_theme_font_size_override("font_size", 13)
	_perf_label.add_theme_color_override("font_color", Color(0.45, 0.98, 0.72))
	pv.add_child(_car_name_label)
	pv.add_child(_perf_label)
	perf_box.add_child(pv)
	root_ctrl.add_child(perf_box)

	# Top-RIGHT: CAM toggle + GARAGE return button
	var top_r := HBoxContainer.new()
	top_r.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_r.offset_left = -260; top_r.offset_right = -20
	top_r.offset_top = 16; top_r.offset_bottom = 60
	top_r.alignment = BoxContainer.ALIGNMENT_END
	top_r.add_theme_constant_override("separation", 10)
	root_ctrl.add_child(top_r)

	var cam_btn := Button.new()
	cam_btn.text = "CAM [C]"
	cam_btn.focus_mode = Control.FOCUS_NONE
	cam_btn.custom_minimum_size = Vector2(96, 40)
	cam_btn.add_theme_font_size_override("font_size", 12)
	cam_btn.add_theme_stylebox_override("normal", _make_skew(Color(0.05, 0.067, 0.102, 0.86), Color(0.4, 0.62, 0.78, 0.80), 1, 2, 3))
	cam_btn.add_theme_stylebox_override("hover", _make_skew(Color(0.08, 0.18, 0.28, 0.94), Color(0.0, 0.847, 1.0, 1.0), 2, 3, 3))
	cam_btn.pressed.connect(func(): camera_toggle_requested.emit())
	top_r.add_child(cam_btn)

	var gar_btn := Button.new()
	gar_btn.text = "◀ GARAGE"
	gar_btn.focus_mode = Control.FOCUS_NONE
	gar_btn.custom_minimum_size = Vector2(124, 40)
	gar_btn.add_theme_font_size_override("font_size", 13)
	gar_btn.add_theme_stylebox_override("normal", _make_skew(Color(0.96, 0.64, 0.02, 0.92), Color(1.0, 0.92, 0.56, 1.0), 1, 4, 3))
	gar_btn.add_theme_stylebox_override("hover", _make_skew(Color(1.0, 0.76, 0.12, 1.0), Color(1.0, 1.0, 1.0, 1.0), 2, 4, 3))
	gar_btn.add_theme_color_override("font_color", Color(0.05, 0.06, 0.08))
	gar_btn.pressed.connect(func(): garage_requested.emit())
	top_r.add_child(gar_btn)

	# Upper-RIGHT tucked Speed + Gear + Nitro cluster (completely clear of mobile steering wheel!)
	var spd_box := PanelContainer.new()
	spd_box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	spd_box.offset_left = -224; spd_box.offset_right = -24
	spd_box.offset_top = -176; spd_box.offset_bottom = -66
	spd_box.add_theme_stylebox_override("panel", _make_skew(Color(0.05, 0.067, 0.102, 0.80), Color(0.0, 0.847, 1.0, 0.78), 1, 4, 3))
	var sv := VBoxContainer.new(); sv.add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10)
	_gear_label = Label.new(); _gear_label.text = "1"
	_gear_label.add_theme_font_size_override("font_size", 32)
	_gear_label.add_theme_color_override("font_color", Color(0.0, 0.85, 1.0))
	var sc := VBoxContainer.new(); sc.add_theme_constant_override("separation", -4)
	_spd_label = Label.new(); _spd_label.text = "000"
	_spd_label.add_theme_font_size_override("font_size", 38)
	_spd_label.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	var kmh := Label.new(); kmh.text = "KM/H"
	kmh.add_theme_font_size_override("font_size", 11)
	kmh.add_theme_color_override("font_color", Color(0.72, 0.82, 0.92))
	sc.add_child(_spd_label); sc.add_child(kmh)
	row.add_child(_gear_label); row.add_child(sc)
	sv.add_child(row)

	_nitro_bar = ProgressBar.new()
	_nitro_bar.min_value = 0.0; _nitro_bar.max_value = 100.0; _nitro_bar.value = 100.0
	_nitro_bar.show_percentage = false
	_nitro_bar.custom_minimum_size = Vector2(0, 10)
	var nb_bg := StyleBoxFlat.new(); nb_bg.bg_color = Color(0.10, 0.14, 0.20, 0.90); nb_bg.set_corner_radius_all(2)
	var nb_fg := StyleBoxFlat.new(); nb_fg.bg_color = Color(0.0, 0.86, 1.0); nb_fg.set_corner_radius_all(2)
	_nitro_bar.add_theme_stylebox_override("background", nb_bg)
	_nitro_bar.add_theme_stylebox_override("fill", nb_fg)
	sv.add_child(_nitro_bar)
	spd_box.add_child(sv)
	root_ctrl.add_child(spd_box)


func update_telemetry(speed_mps: float, gear: int, nitro_charge: float, nitro_on: bool, dt: float) -> void:
	if _spd_label:
		_spd_label.text = "%03d" % int(round(speed_mps * 3.6))
	if _gear_label:
		_gear_label.text = str(gear)
		_gear_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.18) if nitro_on else Color(0.0, 0.85, 1.0))
	if _nitro_bar:
		_nitro_bar.value = clampf(nitro_charge * 100.0, 0.0, 100.0)

	_accum += dt
	_frames += 1
	if _accum >= 0.30:
		var fps := float(_frames) / maxf(0.001, _accum)
		var ms := 1000.0 / maxf(0.001, fps)
		var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if _perf_label:
			_perf_label.text = "%.0f FPS | %.2f ms | draws=%d | prims=%.1fK" % [fps, ms, draws, prims / 1000.0]
		_accum = 0.0
		_frames = 0
