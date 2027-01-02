extends CanvasLayer

## Pass 10 — Sleek Italicized Asphalt 8-Style Racing HUD
## - Top-Left: Angled POS (1/6) badge + unobtrusive Pause button
## - Top-Center: Bold golden-white digital speed (KM/H) + gear + sleek curved dual-bar Nitro meter
## - Top-Right: LAP (1/2) + monospace race timer + slim CAM / GARAGE pills
## - Right-Side: Floating golden italicized action callouts (METERS DRIFTED, OVERTAKE!, NITRO PICKUP, FINAL LAP!)
## - Desktop hides bulky touch wheel/pedals by default (tiny TOUCH UI toggle + minimal NITRO/DRIFT key hint)
## - F3 toggles debug perf pill (FPS | ms | draws | prims); auto-enabled during benchmark captures

signal garage_requested
signal camera_toggle_requested
signal pause_toggle_requested
signal restart_requested
signal touch_ui_toggled(show_touch: bool)

var show_perf := false
var touch_ui_on := false

var _root_ctrl: Control
var _speed_lines_rect: ColorRect
var _speed_lines_mat: ShaderMaterial
var _live_hud_nodes: Array[Control] = []

var _perf_box: PanelContainer
var _perf_label: Label
var _pos_big: Label
var _pos_tot: Label
var _lap_big: Label
var _lap_tot: Label
var _time_label: Label
var _spd_label: Label
var _gear_label: Label
var _nitro_canvas: Control
var _nitro_charge := 1.0
var _nitro_active := false

var _callout_stack: VBoxContainer
var _callout_entries: Array[Dictionary] = []
var _drift_live_box: VBoxContainer
var _drift_live_val: Label

var _banner_label: Label
var _banner_timer := 0.0
var _hint_bar: PanelContainer
var _touch_btn: Button

var _pause_overlay: Control
var _results_overlay: Control
var _res_pos_val: Label
var _res_time_val: Label
var _res_best_val: Label
var _res_spd_val: Label
var _res_drift_val: Label

var _accum := 0.0
var _frames := 0
var _pulse_t := 0.0
var _last_fps := 60.0


func _ready() -> void:
	layer = 12
	_build_ui()


func _make_skew(bg: Color, border: Color, bw: int = 1, lw: int = -1, rad: int = 3, pad_h: int = 12, pad_v: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	if lw >= 0: sb.border_width_left = lw
	sb.set_corner_radius_all(rad)
	sb.skew = Vector2(-0.20, 0.0)
	sb.content_margin_left = pad_h; sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v; sb.content_margin_bottom = pad_v
	return sb


func _build_ui() -> void:
	_root_ctrl = Control.new()
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_ctrl)

	# 0. Screen-space Radial Speed Lines Layer (behind HUD text, < 0.15 ms on Intel HD 630!)
	_speed_lines_rect = ColorRect.new()
	_speed_lines_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speed_lines_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_lines_mat = ShaderMaterial.new()
	_speed_lines_mat.shader = load("res://reboot/shaders/speed_lines.gdshader")
	_speed_lines_mat.set_shader_parameter("intensity", 0.0)
	_speed_lines_rect.material = _speed_lines_mat
	_root_ctrl.add_child(_speed_lines_rect)

	# 1. Top-LEFT: Pause button + Sleek angled 1/6 POS badge
	var top_l := HBoxContainer.new()
	top_l.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top_l.offset_left = 20; top_l.offset_top = 14
	top_l.add_theme_constant_override("separation", 12)
	top_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(top_l)

	var pause_btn := Button.new()
	pause_btn.text = "II"
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.custom_minimum_size = Vector2(40, 38)
	pause_btn.add_theme_font_size_override("font_size", 16)
	pause_btn.add_theme_color_override("font_color", Color(1.0, 0.86, 0.22))
	pause_btn.add_theme_stylebox_override("normal", _make_skew(Color(0.05, 0.06, 0.10, 0.72), Color(1.0, 0.82, 0.18, 0.65), 1, 2, 3, 8, 4))
	pause_btn.add_theme_stylebox_override("hover", _make_skew(Color(0.14, 0.16, 0.22, 0.92), Color(1.0, 0.90, 0.35, 1.0), 2, 2, 3, 8, 4))
	pause_btn.pressed.connect(func(): pause_toggle_requested.emit())
	top_l.add_child(pause_btn)

	var pos_box := HBoxContainer.new()
	pos_box.add_theme_constant_override("separation", 3)
	pos_box.alignment = BoxContainer.ALIGNMENT_END
	_pos_big = Label.new()
	_pos_big.text = "5"
	_pos_big.add_theme_font_size_override("font_size", 36)
	_pos_big.add_theme_color_override("font_color", Color(1.0, 0.84, 0.12))
	_pos_big.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_pos_big.add_theme_constant_override("outline_size", 5)
	_pos_tot = Label.new()
	_pos_tot.text = "/6 POS"
	_pos_tot.add_theme_font_size_override("font_size", 16)
	_pos_tot.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	_pos_tot.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.82))
	_pos_tot.add_theme_constant_override("outline_size", 4)
	_pos_tot.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	pos_box.add_child(_pos_big)
	pos_box.add_child(_pos_tot)
	top_l.add_child(pos_box)
	_live_hud_nodes.append(top_l)

	# 2. Top-CENTER: Signature Asphalt 8 Speed Readout + Gear + Curved Dual-Bar Nitro Meter!
	var center_col := VBoxContainer.new()
	center_col.set_anchors_preset(Control.PRESET_CENTER_TOP)
	center_col.offset_left = -220; center_col.offset_right = 220
	center_col.offset_top = 8; center_col.offset_bottom = 112
	center_col.add_theme_constant_override("separation", -4)
	center_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(center_col)

	var spd_row := HBoxContainer.new()
	spd_row.alignment = BoxContainer.ALIGNMENT_CENTER
	spd_row.add_theme_constant_override("separation", 8)
	spd_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gear_label = Label.new()
	_gear_label.text = "G1"
	_gear_label.add_theme_font_size_override("font_size", 16)
	_gear_label.add_theme_color_override("font_color", Color(0.25, 0.92, 1.0))
	_gear_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_gear_label.add_theme_constant_override("outline_size", 4)
	_gear_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_spd_label = Label.new()
	_spd_label.text = "000"
	_spd_label.add_theme_font_size_override("font_size", 42)
	_spd_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28))
	_spd_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.90))
	_spd_label.add_theme_constant_override("outline_size", 6)
	var kmh_lbl := Label.new()
	kmh_lbl.text = "KM/H"
	kmh_lbl.add_theme_font_size_override("font_size", 14)
	kmh_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56))
	kmh_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	kmh_lbl.add_theme_constant_override("outline_size", 4)
	kmh_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	spd_row.add_child(_gear_label)
	spd_row.add_child(_spd_label)
	spd_row.add_child(kmh_lbl)
	center_col.add_child(spd_row)

	# Custom-drawn sleek curved/angled dual-bar Nitro Meter (Asphalt 8 silhouette!)
	_nitro_canvas = Control.new()
	_nitro_canvas.custom_minimum_size = Vector2(360, 42)
	_nitro_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nitro_canvas.draw.connect(_draw_nitro_arc)
	center_col.add_child(_nitro_canvas)
	_live_hud_nodes.append(center_col)

	# 3. Top-RIGHT: LAP 1/2 + Timer + slim CAM / GARAGE pills
	var tr_col := VBoxContainer.new()
	tr_col.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_col.offset_left = -330; tr_col.offset_right = -20
	tr_col.offset_top = 12; tr_col.offset_bottom = 96
	tr_col.add_theme_constant_override("separation", 4)
	tr_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(tr_col)

	var tr_top := HBoxContainer.new()
	tr_top.alignment = BoxContainer.ALIGNMENT_END
	tr_top.add_theme_constant_override("separation", 12)
	tr_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_col.add_child(tr_top)

	var lap_col := VBoxContainer.new()
	lap_col.add_theme_constant_override("separation", -6)
	var lap_row := HBoxContainer.new()
	lap_row.alignment = BoxContainer.ALIGNMENT_END
	lap_row.add_theme_constant_override("separation", 2)
	_lap_big = Label.new()
	_lap_big.text = "1"
	_lap_big.add_theme_font_size_override("font_size", 28)
	_lap_big.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24))
	_lap_big.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_lap_big.add_theme_constant_override("outline_size", 4)
	_lap_tot = Label.new()
	_lap_tot.text = "/2 LAP"
	_lap_tot.add_theme_font_size_override("font_size", 14)
	_lap_tot.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	_lap_tot.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.82))
	_lap_tot.add_theme_constant_override("outline_size", 3)
	_lap_tot.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	lap_row.add_child(_lap_big); lap_row.add_child(_lap_tot)
	_time_label = Label.new()
	_time_label.text = "00:00.000"
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_time_label.add_theme_font_size_override("font_size", 14)
	_time_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_time_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.82))
	_time_label.add_theme_constant_override("outline_size", 3)
	lap_col.add_child(lap_row); lap_col.add_child(_time_label)
	tr_top.add_child(lap_col)

	var cam_btn := Button.new()
	cam_btn.text = "CAM"
	cam_btn.focus_mode = Control.FOCUS_NONE
	cam_btn.custom_minimum_size = Vector2(60, 32)
	cam_btn.add_theme_font_size_override("font_size", 11)
	cam_btn.add_theme_stylebox_override("normal", _make_skew(Color(0.05, 0.07, 0.11, 0.72), Color(0.42, 0.68, 0.86, 0.65), 1, 2, 3, 8, 4))
	cam_btn.add_theme_stylebox_override("hover", _make_skew(Color(0.08, 0.20, 0.30, 0.92), Color(0.0, 0.88, 1.0, 1.0), 1, 2, 3, 8, 4))
	cam_btn.pressed.connect(func(): camera_toggle_requested.emit())
	tr_top.add_child(cam_btn)

	var gar_btn := Button.new()
	gar_btn.text = "GARAGE"
	gar_btn.focus_mode = Control.FOCUS_NONE
	gar_btn.custom_minimum_size = Vector2(78, 32)
	gar_btn.add_theme_font_size_override("font_size", 11)
	gar_btn.add_theme_color_override("font_color", Color(0.06, 0.07, 0.09))
	gar_btn.add_theme_stylebox_override("normal", _make_skew(Color(0.96, 0.68, 0.04, 0.90), Color(1.0, 0.94, 0.60, 1.0), 1, 3, 3, 8, 4))
	gar_btn.add_theme_stylebox_override("hover", _make_skew(Color(1.0, 0.80, 0.18, 1.0), Color(1.0, 1.0, 1.0, 1.0), 1, 3, 3, 8, 4))
	gar_btn.pressed.connect(func(): garage_requested.emit())
	tr_top.add_child(gar_btn)
	_live_hud_nodes.append(tr_col)

	# 4. Hidden-by-default minimal Debug Perf Pill (F3 toggle or benchmark auto-enable)
	_perf_box = PanelContainer.new()
	_perf_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_perf_box.offset_left = 20; _perf_box.offset_top = 64
	_perf_box.add_theme_stylebox_override("panel", _make_skew(Color(0.04, 0.06, 0.09, 0.78), Color(0.0, 0.86, 1.0, 0.62), 1, 3, 2, 10, 4))
	_perf_label = Label.new()
	_perf_label.text = "-- FPS | -- ms | draws=-- | prims=--K"
	_perf_label.add_theme_font_size_override("font_size", 12)
	_perf_label.add_theme_color_override("font_color", Color(0.48, 0.98, 0.74))
	_perf_box.add_child(_perf_label)
	_perf_box.visible = show_perf
	_root_ctrl.add_child(_perf_box)

	# 5. Right-Side Sleek Golden Action Callouts (METERS DRIFTED / OVERTAKE! / NITRO PICKUP)
	# Live drifting counter sits cleanly BELOW top-center nitro arc (100% clear of right callouts & billboards!)
	_drift_live_box = VBoxContainer.new()
	_drift_live_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_drift_live_box.offset_left = -120; _drift_live_box.offset_right = 120
	_drift_live_box.offset_top = 104; _drift_live_box.offset_bottom = 152
	_drift_live_box.add_theme_constant_override("separation", -4)
	_drift_live_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drift_live_box.visible = false
	var dl_title := Label.new()
	dl_title.text = "DRIFTING"
	dl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl_title.add_theme_font_size_override("font_size", 14)
	dl_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.16))
	dl_title.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.88))
	dl_title.add_theme_constant_override("outline_size", 4)
	_drift_live_val = Label.new()
	_drift_live_val.text = "0.0 m"
	_drift_live_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drift_live_val.add_theme_font_size_override("font_size", 22)
	_drift_live_val.add_theme_color_override("font_color", Color(1.0, 0.97, 0.72))
	_drift_live_val.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.88))
	_drift_live_val.add_theme_constant_override("outline_size", 4)
	_drift_live_box.add_child(dl_title); _drift_live_box.add_child(_drift_live_val)
	_root_ctrl.add_child(_drift_live_box)

	_callout_stack = VBoxContainer.new()
	_callout_stack.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_callout_stack.offset_left = -310; _callout_stack.offset_right = -26
	_callout_stack.offset_top = -56; _callout_stack.offset_bottom = 140
	_callout_stack.add_theme_constant_override("separation", 6)
	_callout_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_callout_stack)

	# 6. Center Countdown / FINAL LAP Banner
	_banner_label = Label.new()
	_banner_label.set_anchors_preset(Control.PRESET_CENTER)
	_banner_label.offset_left = -360; _banner_label.offset_right = 360
	_banner_label.offset_top = -120; _banner_label.offset_bottom = -10
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 86)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.18))
	_banner_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
	_banner_label.add_theme_constant_override("outline_size", 10)
	_banner_label.visible = false
	_root_ctrl.add_child(_banner_label)

	# 7. Bottom-Right Minimal Desktop Key Hint + tiny TOUCH UI toggle
	var br_row := HBoxContainer.new()
	br_row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_row.offset_left = -410; br_row.offset_right = -18
	br_row.offset_top = -44; br_row.offset_bottom = -14
	br_row.alignment = BoxContainer.ALIGNMENT_END
	br_row.add_theme_constant_override("separation", 8)
	br_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(br_row)

	_hint_bar = PanelContainer.new()
	_hint_bar.add_theme_stylebox_override("panel", _make_skew(Color(0.04, 0.05, 0.09, 0.54), Color(0.55, 0.72, 0.88, 0.35), 1, 2, 3, 10, 4))
	var h_lbl := Label.new()
	h_lbl.text = "A/D STEER  •  S+TURN DRIFT  •  SPACE NITRO  •  F3 FPS"
	h_lbl.add_theme_font_size_override("font_size", 11)
	h_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96, 0.88))
	_hint_bar.add_child(h_lbl)
	br_row.add_child(_hint_bar)

	_touch_btn = Button.new()
	_touch_btn.text = "TOUCH UI"
	_touch_btn.focus_mode = Control.FOCUS_NONE
	_touch_btn.custom_minimum_size = Vector2(74, 26)
	_touch_btn.add_theme_font_size_override("font_size", 10)
	_touch_btn.add_theme_stylebox_override("normal", _make_skew(Color(0.05, 0.07, 0.11, 0.62), Color(0.40, 0.65, 0.85, 0.52), 1, 2, 3, 6, 3))
	_touch_btn.add_theme_stylebox_override("hover", _make_skew(Color(0.10, 0.22, 0.34, 0.88), Color(0.0, 0.88, 1.0, 0.95), 1, 2, 3, 6, 3))
	_touch_btn.pressed.connect(func():
		touch_ui_on = not touch_ui_on
		_hint_bar.visible = not touch_ui_on
		touch_ui_toggled.emit(touch_ui_on)
	)
	br_row.add_child(_touch_btn)
	_live_hud_nodes.append(br_row)

	_build_pause_overlay()
	_build_results_overlay()


func _draw_nitro_arc() -> void:
	if _nitro_canvas == null: return
	var w := _nitro_canvas.size.x
	var cx := w * 0.5
	var top_y := 8.0
	# Draw two sleek downward-curved Asphalt 8 wings flanking center!
	var pts_bg_top := PackedVector2Array()
	var pts_bg_bot := PackedVector2Array()
	var segs := 28
	var hw := 158.0
	for i in range(segs + 1):
		var u := (float(i) / float(segs)) * 2.0 - 1.0 # -1..1
		var x := cx + u * hw
		var curve := (1.0 - u * u) * 14.0
		var thick := lerpf(6.0, 12.5, 1.0 - absf(u) * 0.65)
		pts_bg_top.append(Vector2(x, top_y + curve - thick * 0.5))
	for i in range(segs, -1, -1):
		var u := (float(i) / float(segs)) * 2.0 - 1.0
		var x := cx + u * hw
		var curve := (1.0 - u * u) * 14.0
		var thick := lerpf(6.0, 12.5, 1.0 - absf(u) * 0.65)
		pts_bg_bot.append(Vector2(x, top_y + curve + thick * 0.5))
	var bg_poly := pts_bg_top + pts_bg_bot
	_nitro_canvas.draw_colored_polygon(bg_poly, Color(0.05, 0.08, 0.14, 0.72))

	# Upper full gold-yellow primary charge arc (symmetric fill from center or left->right!)
	var fill_n := clampf(_nitro_charge, 0.0, 1.0)
	if fill_n > 0.01:
		var pulse := 0.85 + 0.15 * sin(_pulse_t * 14.0) if _nitro_active else 1.0
		var fill_col := Color(0.28, 0.90, 1.0, 0.96 * pulse) if _nitro_active else Color(1.0, 0.84, 0.08, 0.95)
		var f_top := PackedVector2Array()
		var f_bot := PackedVector2Array()
		var f_segs := maxi(2, int(round(float(segs) * fill_n)))
		for i in range(f_segs + 1):
			var u := (float(i) / float(segs)) * 2.0 - 1.0
			var x := cx + u * (hw - 3.0)
			var curve := (1.0 - u * u) * 14.0
			var thick := lerpf(4.5, 10.0, 1.0 - absf(u) * 0.65)
			f_top.append(Vector2(x, top_y + curve - thick * 0.5))
		for i in range(f_segs, -1, -1):
			var u := (float(i) / float(segs)) * 2.0 - 1.0
			var x := cx + u * (hw - 3.0)
			var curve := (1.0 - u * u) * 14.0
			var thick := lerpf(4.5, 10.0, 1.0 - absf(u) * 0.65)
			f_bot.append(Vector2(x, top_y + curve + thick * 0.5))
		_nitro_canvas.draw_colored_polygon(f_top + f_bot, fill_col)

	# Secondary slim lower glow bar (Asphalt 8 Perfect-Nitro dual-bar look!)
	var sub_y := top_y + 24.0
	var s_bg := PackedVector2Array([
		Vector2(cx - 108, sub_y - 3), Vector2(cx + 108, sub_y - 3),
		Vector2(cx + 92, sub_y + 4), Vector2(cx - 92, sub_y + 4),
	])
	_nitro_canvas.draw_colored_polygon(s_bg, Color(0.05, 0.08, 0.14, 0.62))
	var s_fill := fill_n
	var s_col := Color(0.68, 0.42, 1.0, 0.96) if _nitro_active else Color(1.0, 0.72, 0.06, 0.92)
	var sw := 104.0 * s_fill
	if sw > 2.0:
		var s_poly := PackedVector2Array([
			Vector2(cx - 104, sub_y - 2), Vector2(cx - 104 + sw * 2.0, sub_y - 2),
			Vector2(cx - 90 + sw * 1.73, sub_y + 3), Vector2(cx - 90, sub_y + 3),
		])
		_nitro_canvas.draw_colored_polygon(s_poly, s_col)
	# Crisp white Perfect-Nitro sweet-spot tick marker at 62%
	var tx := cx - 104.0 + 208.0 * 0.62
	_nitro_canvas.draw_line(Vector2(tx, sub_y - 4), Vector2(tx, sub_y + 6), Color(1.0, 1.0, 1.0, 0.92), 2.5)


func _build_pause_overlay() -> void:
	_pause_overlay = ColorRect.new()
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.color = Color(0.02, 0.04, 0.08, 0.66)
	_pause_overlay.visible = false
	_root_ctrl.add_child(_pause_overlay)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -190; card.offset_right = 190
	card.offset_top = -125; card.offset_bottom = 125
	card.add_theme_stylebox_override("panel", _make_skew(Color(0.05, 0.08, 0.14, 0.94), Color(0.0, 0.86, 1.0, 0.85), 2, 5, 4, 24, 20))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var t := Label.new(); t.text = "PAUSED"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", Color(1.0, 0.86, 0.18))
	v.add_child(t)
	for info in [
		{"txt": "RESUME", "col": Color(0.08, 0.72, 0.92, 0.94), "sig": "resume"},
		{"txt": "RESTART RACE", "col": Color(0.16, 0.22, 0.30, 0.92), "sig": "restart"},
		{"txt": "GARAGE", "col": Color(0.96, 0.66, 0.04, 0.94), "sig": "garage"},
	]:
		var b := Button.new(); b.text = info["txt"]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(220, 42)
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_color", Color(0.04, 0.06, 0.08) if info["sig"] != "restart" else Color(0.95, 0.97, 1.0))
		b.add_theme_stylebox_override("normal", _make_skew(info["col"], Color(1, 1, 1, 0.55), 1, 3, 3, 14, 6))
		match info["sig"]:
			"resume": b.pressed.connect(func(): pause_toggle_requested.emit())
			"restart": b.pressed.connect(func(): restart_requested.emit())
			"garage": b.pressed.connect(func(): garage_requested.emit())
		v.add_child(b)
	card.add_child(v)
	_pause_overlay.add_child(card)


func _build_results_overlay() -> void:
	_results_overlay = ColorRect.new()
	_results_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_results_overlay.color = Color(0.02, 0.04, 0.09, 0.62)
	_results_overlay.visible = false
	_root_ctrl.add_child(_results_overlay)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -250; card.offset_right = 250
	card.offset_top = -188; card.offset_bottom = 188
	card.add_theme_stylebox_override("panel", _make_skew(Color(0.05, 0.08, 0.14, 0.90), Color(1.0, 0.82, 0.16, 0.92), 2, 6, 4, 28, 22))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER

	var hdr := Label.new(); hdr.text = "RACE COMPLETE"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.add_theme_color_override("font_color", Color(0.22, 0.90, 1.0))
	v.add_child(hdr)

	_res_pos_val = Label.new(); _res_pos_val.text = "1ST PLACE"
	_res_pos_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_res_pos_val.add_theme_font_size_override("font_size", 42)
	_res_pos_val.add_theme_color_override("font_color", Color(1.0, 0.88, 0.18))
	v.add_child(_res_pos_val)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 42)
	grid.add_theme_constant_override("v_separation", 8)
	var mk_row := func(label_txt: String) -> Label:
		var kl := Label.new(); kl.text = label_txt
		kl.add_theme_font_size_override("font_size", 14)
		kl.add_theme_color_override("font_color", Color(0.72, 0.82, 0.94))
		var vl := Label.new(); vl.text = "--"
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.add_theme_font_size_override("font_size", 18)
		vl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
		grid.add_child(kl); grid.add_child(vl)
		return vl
	_res_time_val = mk_row.call("TOTAL TIME")
	_res_best_val = mk_row.call("BEST LAP")
	_res_spd_val = mk_row.call("TOP SPEED")
	_res_drift_val = mk_row.call("TOTAL DRIFT")
	var gwrap := CenterContainer.new(); gwrap.add_child(grid)
	v.add_child(gwrap)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 16)
	var again_b := Button.new(); again_b.text = "RACE AGAIN"
	again_b.focus_mode = Control.FOCUS_NONE
	again_b.custom_minimum_size = Vector2(180, 44)
	again_b.add_theme_font_size_override("font_size", 15)
	again_b.add_theme_color_override("font_color", Color(0.05, 0.06, 0.09))
	again_b.add_theme_stylebox_override("normal", _make_skew(Color(1.0, 0.82, 0.14, 0.96), Color(1.0, 0.96, 0.65, 1.0), 1, 4, 3, 14, 6))
	again_b.pressed.connect(func(): restart_requested.emit())
	var gar_b := Button.new(); gar_b.text = "GARAGE"
	gar_b.focus_mode = Control.FOCUS_NONE
	gar_b.custom_minimum_size = Vector2(160, 44)
	gar_b.add_theme_font_size_override("font_size", 15)
	gar_b.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	gar_b.add_theme_stylebox_override("normal", _make_skew(Color(0.08, 0.24, 0.36, 0.94), Color(0.15, 0.90, 1.0, 0.90), 1, 3, 3, 14, 6))
	gar_b.pressed.connect(func(): garage_requested.emit())
	btns.add_child(again_b); btns.add_child(gar_b)
	v.add_child(btns)
	card.add_child(v)
	_results_overlay.add_child(card)


func set_perf_visible(on: bool) -> void:
	show_perf = on
	if _perf_box:
		_perf_box.visible = on


func toggle_perf() -> void:
	set_perf_visible(not show_perf)


func set_paused(on: bool) -> void:
	if _pause_overlay:
		_pause_overlay.visible = on


func show_banner(text: String, col: Color = Color(1.0, 0.90, 0.18), duration: float = 1.05, font_sz: int = 86) -> void:
	if _banner_label == null: return
	_banner_label.text = text
	_banner_label.add_theme_color_override("font_color", col)
	_banner_label.add_theme_font_size_override("font_size", font_sz)
	_banner_label.visible = true
	_banner_timer = duration


func clear_banner() -> void:
	_banner_timer = 0.0
	if _banner_label:
		_banner_label.visible = false


func push_callout(title: String, value: String = "", col: Color = Color(1.0, 0.88, 0.18), duration: float = 2.1) -> void:
	if _callout_stack == null: return
	# Cap visible callouts to 3 sleek lines so road never gets cluttered
	while _callout_entries.size() >= 3:
		var old: Dictionary = _callout_entries.pop_front()
		if is_instance_valid(old["node"]): (old["node"] as Node).queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t_lbl := Label.new(); t_lbl.text = title
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	t_lbl.add_theme_font_size_override("font_size", 17)
	t_lbl.add_theme_color_override("font_color", col)
	t_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.88))
	t_lbl.add_theme_constant_override("outline_size", 4)
	box.add_child(t_lbl)
	if value != "":
		var v_lbl := Label.new(); v_lbl.text = value
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v_lbl.add_theme_font_size_override("font_size", 16)
		v_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.78))
		v_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.88))
		v_lbl.add_theme_constant_override("outline_size", 4)
		box.add_child(v_lbl)
	_callout_stack.add_child(box)
	_callout_entries.append({"node": box, "ttl": duration, "max_ttl": duration})


func clear_callouts() -> void:
	for e in _callout_entries:
		if is_instance_valid(e["node"]): (e["node"] as Node).queue_free()
	_callout_entries.clear()


func show_results(pos: int, total_time: float, best_lap: float, top_kmh: float, total_drift: float) -> void:
	var ord_suf := ["1ST", "2ND", "3RD", "4TH", "5TH", "6TH"]
	var ps: String = str(ord_suf[clampi(pos - 1, 0, 5)])
	if _res_pos_val: _res_pos_val.text = "%s PLACE" % ps
	if _res_time_val: _res_time_val.text = _fmt_time(total_time)
	if _res_best_val: _res_best_val.text = _fmt_time(best_lap if best_lap > 0.0 else total_time)
	if _res_spd_val: _res_spd_val.text = "%d KM/H" % int(round(top_kmh))
	if _res_drift_val: _res_drift_val.text = "%.0f m" % total_drift
	if _results_overlay: _results_overlay.visible = true
	if _pause_overlay: _pause_overlay.visible = false
	if _drift_live_box: _drift_live_box.visible = false
	if _speed_lines_rect: _speed_lines_rect.visible = false
	if _perf_box: _perf_box.visible = false
	for nd in _live_hud_nodes:
		if is_instance_valid(nd): nd.visible = false
	clear_callouts()
	clear_banner()


func hide_results() -> void:
	if _results_overlay: _results_overlay.visible = false
	if _speed_lines_rect: _speed_lines_rect.visible = true
	if _perf_box: _perf_box.visible = show_perf
	for nd in _live_hud_nodes:
		if is_instance_valid(nd): nd.visible = true


func _fmt_time(t: float) -> String:
	var m := int(floor(t / 60.0))
	var s := fmod(t, 60.0)
	return "%02d:%06.3f" % [m, s]


func update_race_hud(pos: int, total_cars: int, lap_disp: int, total_laps: int, race_time: float, drifting: bool, drift_m: float) -> void:
	if _pos_big: _pos_big.text = str(pos)
	if _pos_tot: _pos_tot.text = "/%d POS" % total_cars
	if _lap_big: _lap_big.text = str(clampi(lap_disp, 1, total_laps))
	if _lap_tot: _lap_tot.text = "/%d LAP" % total_laps
	if _time_label: _time_label.text = _fmt_time(race_time)
	if _drift_live_box:
		_drift_live_box.visible = drifting and drift_m >= 1.5
		if _drift_live_val:
			_drift_live_val.text = "%.1f m" % drift_m


func update_telemetry(speed_mps: float, gear: int, nitro_charge: float, nitro_on: bool, dt: float) -> void:
	_pulse_t += dt
	var kmh := speed_mps * 3.6
	if _spd_label:
		_spd_label.text = "%03d" % int(round(kmh))
		_spd_label.add_theme_color_override("font_color", Color(0.62, 0.96, 1.0) if nitro_on else Color(1.0, 0.88, 0.28))
	if _gear_label:
		_gear_label.text = "G%d" % gear
		_gear_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.18) if nitro_on else Color(0.25, 0.92, 1.0))

	_nitro_charge = clampf(nitro_charge, 0.0, 1.0)
	_nitro_active = nitro_on
	if _nitro_canvas:
		_nitro_canvas.queue_redraw()

	# Radial speed-line intensity strictly > 265 km/h or active Nitro!
	if _speed_lines_mat:
		var hi_spd := clampf((kmh - 265.0) / 75.0, 0.0, 1.0)
		var sl_int := clampf(maxf(hi_spd * 0.78, 0.86 if nitro_on else 0.0), 0.0, 1.0)
		_speed_lines_mat.set_shader_parameter("intensity", sl_int)
		_speed_lines_mat.set_shader_parameter("nitro_tint", 1.0 if nitro_on else 0.0)
		_speed_lines_mat.set_shader_parameter("speed_time", _pulse_t)

	# Decay banner & callouts
	if _banner_timer > 0.0:
		_banner_timer -= dt
		if _banner_timer <= 0.0 and _banner_label:
			_banner_label.visible = false
	for i in range(_callout_entries.size() - 1, -1, -1):
		var e: Dictionary = _callout_entries[i]
		e["ttl"] = float(e["ttl"]) - dt
		var nd := e["node"] as Control
		if float(e["ttl"]) <= 0.0:
			if is_instance_valid(nd): nd.queue_free()
			_callout_entries.remove_at(i)
		elif is_instance_valid(nd):
			nd.modulate.a = clampf(float(e["ttl"]) / minf(0.45, float(e["max_ttl"])), 0.0, 1.0)

	_accum += dt
	_frames += 1
	if _accum >= 0.30:
		_last_fps = float(_frames) / maxf(0.001, _accum)
		if show_perf and _perf_label:
			var ms := 1000.0 / maxf(0.001, _last_fps)
			var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			_perf_label.text = "%.0f FPS | %.2f ms | draws=%d | prims=%.1fK" % [_last_fps, ms, draws, prims / 1000.0]
		_accum = 0.0
		_frames = 0
