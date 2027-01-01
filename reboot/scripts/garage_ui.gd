extends CanvasLayer

## Asphalt 8-Style Skewed Motorsport Garage Homepage UI
## Dark obsidian translucent panels, cyan/amber accent edges, animated stat bars, and Settings drawer.

signal car_prev_requested
signal car_next_requested
signal race_requested

var _cls_badge: PanelContainer
var _cls_label: Label
var _brand_label: Label
var _model_label: Label
var _specs_label: Label
var _credits_label: Label
var _pips_row: HBoxContainer
var _stat_bars: Dictionary = {}
var _stat_vals: Dictionary = {}
var _settings_panel: PanelContainer
var _btn_auto_gas: Button
var _btn_ctrl_mode: Button
var _btn_vsync: Button
var _btn_quality: Button
var _fps_label: Label
var _fps_accum := 0.0
var _fps_frames := 0


func _ready() -> void:
	layer = 10
	_build_ui()
	display_car(GameState.selected_car)


func _make_skew_style(bg: Color, border: Color, border_w: int = 2, left_w: int = -1, rad: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	if left_w >= 0:
		sb.border_width_left = left_w
	sb.set_corner_radius_all(rad)
	sb.skew = Vector2(-0.18, 0.0)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _build_ui() -> void:
	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	# === TOP BAR: APEX PASS logo (left) | Credits + Settings (right) ===
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 28; top_bar.offset_right = -28
	top_bar.offset_top = 20; top_bar.offset_bottom = 72
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(top_bar)

	var logo_box := PanelContainer.new()
	logo_box.add_theme_stylebox_override("panel", _make_skew_style(Color(0.05, 0.067, 0.102, 0.86), Color(0.0, 0.847, 1.0, 0.92), 1, 5, 3))
	var logo_row := HBoxContainer.new()
	logo_row.add_theme_constant_override("separation", 10)
	var logo_title := Label.new()
	logo_title.text = "APEX PASS"
	logo_title.add_theme_font_size_override("font_size", 24)
	logo_title.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	var logo_sub := Label.new()
	logo_sub.text = "SHOWROOM"
	logo_sub.add_theme_font_size_override("font_size", 11)
	logo_sub.add_theme_color_override("font_color", Color(0.0, 0.847, 1.0))
	logo_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	logo_row.add_child(logo_title)
	logo_row.add_child(logo_sub)
	logo_box.add_child(logo_row)
	top_bar.add_child(logo_box)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(spacer)

	var cr_box := PanelContainer.new()
	cr_box.add_theme_stylebox_override("panel", _make_skew_style(Color(0.05, 0.067, 0.102, 0.86), Color(1.0, 0.72, 0.0, 0.90), 1, 4, 3))
	_credits_label = Label.new()
	_credits_label.text = "★ " + GTDatabase.fmt_cr(GameState.credits)
	_credits_label.add_theme_font_size_override("font_size", 17)
	_credits_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.24))
	cr_box.add_child(_credits_label)
	top_bar.add_child(cr_box)

	var gap := Control.new(); gap.custom_minimum_size = Vector2(12, 0); top_bar.add_child(gap)

	var set_btn := Button.new()
	set_btn.text = "⚙ SETTINGS"
	set_btn.focus_mode = Control.FOCUS_NONE
	set_btn.custom_minimum_size = Vector2(126, 44)
	set_btn.add_theme_font_size_override("font_size", 13)
	set_btn.add_theme_stylebox_override("normal", _make_skew_style(Color(0.05, 0.067, 0.102, 0.86), Color(0.32, 0.56, 0.72, 0.80), 1, 1, 3))
	set_btn.add_theme_stylebox_override("hover", _make_skew_style(Color(0.08, 0.14, 0.22, 0.95), Color(0.0, 0.847, 1.0, 1.0), 2, 2, 3))
	set_btn.add_theme_stylebox_override("pressed", _make_skew_style(Color(0.0, 0.30, 0.42, 0.95), Color(0.0, 0.847, 1.0, 1.0), 2, 2, 3))
	set_btn.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0))
	set_btn.pressed.connect(_toggle_settings)
	top_bar.add_child(set_btn)

	# Tiny unobtrusive FPS pill tucked beneath logo
	_fps_label = Label.new()
	_fps_label.text = "-- FPS"
	_fps_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_fps_label.offset_left = 34; _fps_label.offset_top = 76
	_fps_label.add_theme_font_size_override("font_size", 12)
	_fps_label.add_theme_color_override("font_color", Color(0.45, 0.90, 0.75, 0.78))
	root_ctrl.add_child(_fps_label)

	# === LEFT PANEL: CAR CARD (Class Badge + Name + 4 Animated Stat Bars) ===
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	card.offset_left = 26; card.offset_right = 318
	card.offset_top = -152; card.offset_bottom = 160
	var card_sb := _make_skew_style(Color(0.05, 0.067, 0.102, 0.84), Color(0.0, 0.847, 1.0, 0.72), 1, 4, 4)
	card_sb.skew = Vector2(-0.10, 0.0)
	card_sb.content_margin_left = 20; card_sb.content_margin_right = 20
	card_sb.content_margin_top = 14; card_sb.content_margin_bottom = 14
	card.add_theme_stylebox_override("panel", card_sb)
	root_ctrl.add_child(card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 12)
	_cls_badge = PanelContainer.new()
	_cls_badge.custom_minimum_size = Vector2(54, 46)
	_cls_badge.add_theme_stylebox_override("panel", _make_skew_style(Color(0.0, 0.847, 1.0, 0.22), Color(0.0, 0.847, 1.0, 1.0), 2, 2, 3))
	_cls_label = Label.new()
	_cls_label.text = "S"
	_cls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cls_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cls_label.add_theme_font_size_override("font_size", 22)
	_cls_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	_cls_badge.add_child(_cls_label)
	head_row.add_child(_cls_badge)

	var name_col := VBoxContainer.new()
	name_col.add_theme_constant_override("separation", 0)
	_brand_label = Label.new()
	_brand_label.text = "PORSCHE"
	_brand_label.add_theme_font_size_override("font_size", 12)
	_brand_label.add_theme_color_override("font_color", Color(0.0, 0.847, 1.0))
	_model_label = Label.new()
	_model_label.text = "911 CARRERA 4S"
	_model_label.add_theme_font_size_override("font_size", 21)
	_model_label.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	name_col.add_child(_brand_label)
	name_col.add_child(_model_label)
	head_row.add_child(name_col)
	cv.add_child(head_row)

	_specs_label = Label.new()
	_specs_label.text = "443 HP  •  0-100: 3.4s  •  308 KM/H"
	_specs_label.add_theme_font_size_override("font_size", 12)
	_specs_label.add_theme_color_override("font_color", Color(0.72, 0.80, 0.90))
	cv.add_child(_specs_label)

	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 1)
	div.color = Color(0.0, 0.847, 1.0, 0.30)
	cv.add_child(div)

	# 4 Sleek Animated Horizontal Stat Bars
	for entry in [
		["spd", "TOP SPEED", Color(0.0, 0.85, 1.0)],
		["acc", "ACCELERATION", Color(1.0, 0.72, 0.0)],
		["hnd", "HANDLING", Color(0.18, 0.94, 0.62)],
		["nit", "NITRO", Color(0.32, 0.68, 1.0)],
	]:
		var key: String = entry[0]
		var lbl_row := HBoxContainer.new()
		var sl := Label.new(); sl.text = str(entry[1])
		sl.add_theme_font_size_override("font_size", 11)
		sl.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92))
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sv := Label.new(); sv.text = "80"
		sv.add_theme_font_size_override("font_size", 12)
		sv.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
		lbl_row.add_child(sl); lbl_row.add_child(sv)
		cv.add_child(lbl_row)

		var pb := ProgressBar.new()
		pb.min_value = 0.0; pb.max_value = 100.0; pb.value = 70.0
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0, 9)
		var bg_sb := StyleBoxFlat.new()
		bg_sb.bg_color = Color(0.12, 0.16, 0.22, 0.90)
		bg_sb.set_corner_radius_all(2)
		bg_sb.skew = Vector2(-0.14, 0.0)
		var fg_sb := StyleBoxFlat.new()
		fg_sb.bg_color = entry[2]
		fg_sb.set_corner_radius_all(2)
		fg_sb.skew = Vector2(-0.14, 0.0)
		pb.add_theme_stylebox_override("background", bg_sb)
		pb.add_theme_stylebox_override("fill", fg_sb)
		cv.add_child(pb)
		_stat_bars[key] = pb
		_stat_vals[key] = sv

	# === BOTTOM CENTER: < PREV / PIPS / NEXT > ===
	var switch_row := HBoxContainer.new()
	switch_row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	switch_row.alignment = BoxContainer.ALIGNMENT_CENTER
	switch_row.offset_top = -90; switch_row.offset_bottom = -28
	switch_row.add_theme_constant_override("separation", 18)
	switch_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(switch_row)

	var prev_btn := Button.new()
	prev_btn.text = "◀  PREV"
	prev_btn.focus_mode = Control.FOCUS_NONE
	prev_btn.custom_minimum_size = Vector2(128, 48)
	prev_btn.add_theme_font_size_override("font_size", 14)
	prev_btn.add_theme_stylebox_override("normal", _make_skew_style(Color(0.05, 0.067, 0.102, 0.86), Color(0.0, 0.847, 1.0, 0.72), 1, 3, 3))
	prev_btn.add_theme_stylebox_override("hover", _make_skew_style(Color(0.07, 0.16, 0.24, 0.96), Color(0.0, 0.847, 1.0, 1.0), 2, 4, 3))
	prev_btn.add_theme_stylebox_override("pressed", _make_skew_style(Color(0.0, 0.34, 0.48, 0.96), Color(1.0, 1.0, 1.0, 1.0), 2, 4, 3))
	prev_btn.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	prev_btn.pressed.connect(func(): car_prev_requested.emit())
	switch_row.add_child(prev_btn)

	_pips_row = HBoxContainer.new()
	_pips_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_pips_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pips_row.add_theme_constant_override("separation", 8)
	for _i in range(GameState.CAR_ORDER.size()):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(20, 6)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.color = Color(0.32, 0.40, 0.50, 0.65)
		_pips_row.add_child(pip)
	switch_row.add_child(_pips_row)

	var next_btn := Button.new()
	next_btn.text = "NEXT  ▶"
	next_btn.focus_mode = Control.FOCUS_NONE
	next_btn.custom_minimum_size = Vector2(128, 48)
	next_btn.add_theme_font_size_override("font_size", 14)
	next_btn.add_theme_stylebox_override("normal", _make_skew_style(Color(0.05, 0.067, 0.102, 0.86), Color(0.0, 0.847, 1.0, 0.72), 1, 1, 3))
	next_btn.add_theme_stylebox_override("hover", _make_skew_style(Color(0.07, 0.16, 0.24, 0.96), Color(0.0, 0.847, 1.0, 1.0), 2, 2, 3))
	next_btn.add_theme_stylebox_override("pressed", _make_skew_style(Color(0.0, 0.34, 0.48, 0.96), Color(1.0, 1.0, 1.0, 1.0), 2, 2, 3))
	next_btn.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	next_btn.pressed.connect(func(): car_next_requested.emit())
	switch_row.add_child(next_btn)

	# === BOTTOM RIGHT: LARGE GLOWING AMBER "RACE" PRIMARY CTA ===
	var race_btn := Button.new()
	race_btn.text = "RACE  ▶"
	race_btn.focus_mode = Control.FOCUS_NONE
	race_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	race_btn.offset_left = -256; race_btn.offset_right = -34
	race_btn.offset_top = -102; race_btn.offset_bottom = -28
	race_btn.add_theme_font_size_override("font_size", 24)
	race_btn.add_theme_stylebox_override("normal", _make_skew_style(Color(0.98, 0.64, 0.02, 0.96), Color(1.0, 0.92, 0.56, 1.0), 2, 6, 4))
	race_btn.add_theme_stylebox_override("hover", _make_skew_style(Color(1.0, 0.78, 0.12, 1.0), Color(1.0, 1.0, 1.0, 1.0), 3, 6, 4))
	race_btn.add_theme_stylebox_override("pressed", _make_skew_style(Color(0.82, 0.48, 0.0, 1.0), Color(1.0, 0.90, 0.40, 1.0), 2, 6, 4))
	race_btn.add_theme_color_override("font_color", Color(0.05, 0.06, 0.08))
	race_btn.pressed.connect(func(): race_requested.emit())
	root_ctrl.add_child(race_btn)

	# === COMPACT SETTINGS POPUP (Top-right, hidden by default) ===
	_settings_panel = PanelContainer.new()
	_settings_panel.visible = false
	_settings_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_settings_panel.offset_left = -310; _settings_panel.offset_right = -28
	_settings_panel.offset_top = 80; _settings_panel.offset_bottom = 300
	_settings_panel.add_theme_stylebox_override("panel", _make_skew_style(Color(0.05, 0.067, 0.102, 0.94), Color(0.0, 0.847, 1.0, 0.88), 1, 3, 4))
	root_ctrl.add_child(_settings_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(sv)
	var st_lbl := Label.new(); st_lbl.text = "SETTINGS"
	st_lbl.add_theme_font_size_override("font_size", 14)
	st_lbl.add_theme_color_override("font_color", Color(0.0, 0.847, 1.0))
	sv.add_child(st_lbl)

	_btn_auto_gas = _make_setting_btn(sv, func():
		GameState.auto_gas_default = not GameState.auto_gas_default
		_refresh_settings_labels()
	)
	_btn_ctrl_mode = _make_setting_btn(sv, func():
		GameState.control_mode = "arrows" if GameState.control_mode == "wheel" else "wheel"
		_refresh_settings_labels()
	)
	_btn_quality = _make_setting_btn(sv, func():
		var tiers := ["low", "medium", "ultra"]
		var idx := (tiers.find(GameState.quality_tier) + 1) % tiers.size()
		GameState.quality_tier = tiers[idx]
		_refresh_settings_labels()
	)
	_btn_vsync = _make_setting_btn(sv, func():
		GameState.vsync_enabled = not GameState.vsync_enabled
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if GameState.vsync_enabled else DisplayServer.VSYNC_DISABLED
		)
		_refresh_settings_labels()
	)
	_refresh_settings_labels()


func _make_setting_btn(parent: Node, cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 36)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_stylebox_override("normal", _make_skew_style(Color(0.09, 0.12, 0.18, 0.90), Color(0.28, 0.44, 0.58, 0.72), 1, 2, 2))
	b.add_theme_stylebox_override("hover", _make_skew_style(Color(0.12, 0.22, 0.30, 0.95), Color(0.0, 0.847, 1.0, 1.0), 1, 3, 2))
	b.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _toggle_settings() -> void:
	_settings_panel.visible = not _settings_panel.visible


func _refresh_settings_labels() -> void:
	if _btn_auto_gas:
		_btn_auto_gas.text = "AUTO GAS: " + ("ON" if GameState.auto_gas_default else "OFF")
	if _btn_ctrl_mode:
		_btn_ctrl_mode.text = "CONTROLS: " + ("WHEEL" if GameState.control_mode == "wheel" else "ARROWS")
	if _btn_quality:
		_btn_quality.text = "QUALITY: " + GameState.quality_tier.to_upper()
	if _btn_vsync:
		_btn_vsync.text = "VSYNC: " + ("ON" if GameState.vsync_enabled else "OFF (UNCAPPED)")


func display_car(car_id: String) -> void:
	var meta := GameState.get_car_meta(car_id)
	var cls_col: Color = meta["cls_color"]
	if _cls_label: _cls_label.text = str(meta["cls"])
	if _cls_badge:
		_cls_badge.add_theme_stylebox_override("panel", _make_skew_style(Color(cls_col.r, cls_col.g, cls_col.b, 0.22), cls_col, 2, 2, 3))
	if _brand_label:
		_brand_label.text = str(meta["brand"])
		_brand_label.add_theme_color_override("font_color", cls_col)
	if _model_label:
		_model_label.text = str(meta["model"])
	if _specs_label:
		_specs_label.text = "%d HP  •  0-100: %.1fs  •  %d KM/H" % [int(meta["hp"]), float(meta["zero_100"]), int(meta["top_kmh"])]
	if _credits_label:
		_credits_label.text = "★ " + GTDatabase.fmt_cr(GameState.credits)

	# Smoothly tween all 4 stat bars
	for key in ["spd", "acc", "hnd", "nit"]:
		var tgt := float(meta["stat_" + key]) * 100.0
		var pb: ProgressBar = _stat_bars.get(key)
		var sv: Label = _stat_vals.get(key)
		if pb != null:
			var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			tw.tween_property(pb, "value", tgt, 0.34)
		if sv != null:
			sv.text = str(int(round(tgt)))

	# Highlight active car pip
	var active_idx := GameState.CAR_ORDER.find(car_id)
	if _pips_row != null:
		for i in range(_pips_row.get_child_count()):
			var pip := _pips_row.get_child(i) as ColorRect
			if pip == null: continue
			if i == active_idx:
				pip.custom_minimum_size = Vector2(34, 6)
				pip.color = Color(1.0, 0.72, 0.0, 1.0)
			else:
				pip.custom_minimum_size = Vector2(16, 6)
				pip.color = Color(0.32, 0.42, 0.56, 0.58)


func _process(delta: float) -> void:
	_fps_accum += delta
	_fps_frames += 1
	if _fps_accum >= 0.35:
		var fps := float(_fps_frames) / maxf(0.001, _fps_accum)
		var ms := 1000.0 / maxf(0.001, fps)
		if _fps_label:
			_fps_label.text = "%.0f FPS • %.1f ms" % [fps, ms]
		_fps_accum = 0.0
		_fps_frames = 0
