extends CanvasLayer

## Asphalt 8-inspired Sleek Motorsport HUD for Apex Pass GT Edition (toggle with H)
## Displays: Position, Lap/Timer, CR Wallet + live stunt/event banner, RPM shift lights,
## glowing Nitro Boost gauge, 3-2-1-GO countdown overlay, Gear/Speedometer, and Minimap.

signal garage_requested

var hud_root: Control
var lap_lbl: Label
var pos_lbl: Label
var fps_lbl: Label
var time_lbl: Label
var speed_lbl: Label
var gear_lbl: Label
var mode_lbl: Label
var cr_lbl: Label
var reward_lbl: Label
var stunt_lbl: Label
var countdown_lbl: Label
var garage_btn: Button
var map_ctrl: Control
var speed_panel: PanelContainer
var nitro_bar_fill: ColorRect
var nitro_bar_lbl: Label
var rpm_leds: Array[ColorRect] = []
var track_len_m := 2000.0
var is_mobile_mode := false
var quality_label := "MEDIUM"
var show_fps := false
var rival_dots_2d: Array[Vector2] = []
var _reward_t := 0.0
var _stunt_t := 0.0
var _pulse_t := 0.0

var track_pts_2d: PackedVector2Array = PackedVector2Array()
var map_min := Vector2.ZERO
var map_max := Vector2.ONE
var car_pos_2d := Vector2.ZERO
var car_fwd_2d := Vector2(0, -1)
var cur_lap := 1
var total_laps := 3
var cur_time := 0.0
var best_lap := 0.0
var cur_speed_kmh := 0.0
var cur_gear := 1
var race_finished := false


func _ready() -> void:
	layer = 20
	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_root)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.09, 0.72)
	sb.border_color = Color(0.20, 0.78, 0.96, 0.62)
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(6)
	sb.skew = Vector2(-0.14, 0.0)
	sb.content_margin_left = 18; sb.content_margin_right = 18
	sb.content_margin_top = 9; sb.content_margin_bottom = 9

	var sb_map := StyleBoxFlat.new()
	sb_map.bg_color = Color(0.03, 0.05, 0.09, 0.68)
	sb_map.border_color = Color(0.20, 0.78, 0.96, 0.50)
	sb_map.set_border_width_all(1)
	sb_map.set_corner_radius_all(8)
	sb_map.content_margin_left = 10; sb_map.content_margin_right = 10
	sb_map.content_margin_top = 10; sb_map.content_margin_bottom = 10

	# Top-left sleek slanted Motorsport Pill: Position, Lap & Timer
	var tl := PanelContainer.new()
	tl.position = Vector2(22, 16)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_theme_stylebox_override("panel", sb)
	hud_root.add_child(tl)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(v)

	var top_r := HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 12)
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top_r)

	pos_lbl = Label.new()
	pos_lbl.text = "P1 / 4"
	pos_lbl.add_theme_font_size_override("font_size", 30)
	pos_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.22))
	pos_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	pos_lbl.add_theme_constant_override("shadow_offset_y", 2)
	top_r.add_child(pos_lbl)

	lap_lbl = Label.new()
	lap_lbl.text = "LAP  1 / 3"
	lap_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lap_lbl.add_theme_font_size_override("font_size", 15)
	lap_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	top_r.add_child(lap_lbl)

	time_lbl = Label.new()
	time_lbl.text = "00:00.00   BEST --:--.--"
	time_lbl.add_theme_font_size_override("font_size", 12)
	time_lbl.add_theme_color_override("font_color", Color(0.68, 0.90, 1.0))
	v.add_child(time_lbl)

	mode_lbl = Label.new()
	mode_lbl.text = "SERPENT'S CLOVER • 2.0 KM • MEDIUM"
	mode_lbl.add_theme_font_size_override("font_size", 10)
	mode_lbl.add_theme_color_override("font_color", Color(0.46, 0.86, 1.0))
	v.add_child(mode_lbl)

	# Sleek Speedometer + Gear + RPM shift lights + Nitro charge bar
	speed_panel = PanelContainer.new()
	speed_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	speed_panel.offset_left = -200; speed_panel.offset_top = -108
	speed_panel.offset_right = -22; speed_panel.offset_bottom = -18
	speed_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_panel.add_theme_stylebox_override("panel", sb)
	hud_root.add_child(speed_panel)

	var sv_outer := VBoxContainer.new()
	sv_outer.add_theme_constant_override("separation", 3)
	sv_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_panel.add_child(sv_outer)

	# 8-LED RPM shift light bar
	var led_row := HBoxContainer.new()
	led_row.add_theme_constant_override("separation", 3)
	sv_outer.add_child(led_row)
	rpm_leds.clear()
	for i in range(8):
		var led := ColorRect.new()
		led.custom_minimum_size = Vector2(18, 4)
		led.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		led.color = Color(0.14, 0.20, 0.26, 0.70)
		led_row.add_child(led)
		rpm_leds.append(led)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	sv_outer.add_child(h)

	gear_lbl = Label.new()
	gear_lbl.text = "N"
	gear_lbl.add_theme_font_size_override("font_size", 34)
	gear_lbl.add_theme_color_override("font_color", Color(0.24, 0.90, 1.0))
	h.add_child(gear_lbl)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", -2)
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sv)
	speed_lbl = Label.new()
	speed_lbl.text = "000"
	speed_lbl.add_theme_font_size_override("font_size", 30)
	speed_lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	sv.add_child(speed_lbl)
	var unit := Label.new()
	unit.text = "KM/H"
	unit.add_theme_font_size_override("font_size", 10)
	unit.add_theme_color_override("font_color", Color(0.56, 0.80, 0.94))
	sv.add_child(unit)

	# Glowing Asphalt 8 Nitro Bar integrated neatly along bottom of speedo card
	var nb_bg := ColorRect.new()
	nb_bg.custom_minimum_size = Vector2(148, 8)
	nb_bg.color = Color(0.08, 0.14, 0.20, 0.88)
	sv_outer.add_child(nb_bg)

	nitro_bar_fill = ColorRect.new()
	nitro_bar_fill.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	nitro_bar_fill.anchor_right = 0.35
	nitro_bar_fill.color = Color(0.14, 0.86, 1.0, 0.95)
	nb_bg.add_child(nitro_bar_fill)

	nitro_bar_lbl = Label.new()
	nitro_bar_lbl.text = "NITRO  [SHIFT]"
	nitro_bar_lbl.add_theme_font_size_override("font_size", 9)
	nitro_bar_lbl.add_theme_color_override("font_color", Color(0.52, 0.88, 1.0))
	sv_outer.add_child(nitro_bar_lbl)

	# Top-right live closed-circuit Minimap
	var mp := PanelContainer.new()
	mp.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mp.offset_left = -180; mp.offset_top = 16
	mp.offset_right = -22; mp.offset_bottom = 174
	mp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp.add_theme_stylebox_override("panel", sb_map)
	hud_root.add_child(mp)

	map_ctrl = Control.new()
	map_ctrl.custom_minimum_size = Vector2(132, 132)
	map_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_ctrl.draw.connect(_draw_minimap)
	mp.add_child(map_ctrl)

	# Top-center sleek CR Wallet pill + HOME button
	var tc := HBoxContainer.new()
	tc.set_anchors_preset(Control.PRESET_TOP_WIDE)
	tc.alignment = BoxContainer.ALIGNMENT_CENTER
	tc.offset_top = 20; tc.offset_bottom = 54
	tc.add_theme_constant_override("separation", 10)
	tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(tc)

	var sb_gold := StyleBoxFlat.new()
	sb_gold.bg_color = Color(0.14, 0.10, 0.02, 0.82)
	sb_gold.border_color = Color(1.0, 0.78, 0.22, 0.88)
	sb_gold.set_border_width_all(1)
	sb_gold.set_corner_radius_all(6)
	sb_gold.skew = Vector2(-0.14, 0.0)
	sb_gold.content_margin_left = 14; sb_gold.content_margin_right = 14
	sb_gold.content_margin_top = 5; sb_gold.content_margin_bottom = 5

	var cr_panel := PanelContainer.new()
	cr_panel.add_theme_stylebox_override("panel", sb_gold)
	cr_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr_lbl = Label.new()
	cr_lbl.text = "25,000 CR"
	cr_lbl.add_theme_font_size_override("font_size", 14)
	cr_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
	cr_panel.add_child(cr_lbl)
	tc.add_child(cr_panel)

	garage_btn = Button.new()
	garage_btn.text = "❚❚  HOME"
	garage_btn.focus_mode = Control.FOCUS_NONE
	garage_btn.add_theme_font_size_override("font_size", 12)
	garage_btn.add_theme_color_override("font_color", Color(0.94, 0.99, 1.0))
	garage_btn.add_theme_stylebox_override("normal", sb)
	garage_btn.add_theme_stylebox_override("hover", sb_gold)
	garage_btn.add_theme_stylebox_override("pressed", sb_gold)
	garage_btn.pressed.connect(func(): garage_requested.emit())
	tc.add_child(garage_btn)

	fps_lbl = Label.new()
	fps_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fps_lbl.offset_left = -180; fps_lbl.offset_right = -24
	fps_lbl.offset_top = 182; fps_lbl.offset_bottom = 204
	fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_lbl.add_theme_font_size_override("font_size", 12)
	fps_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.72))
	fps_lbl.visible = false
	hud_root.add_child(fps_lbl)

	# Floating live +CR reward toast
	reward_lbl = Label.new()
	reward_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	reward_lbl.offset_top = 60; reward_lbl.offset_bottom = 90
	reward_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward_lbl.add_theme_font_size_override("font_size", 17)
	reward_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.32))
	reward_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.78))
	reward_lbl.add_theme_constant_override("shadow_offset_y", 2)
	reward_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reward_lbl.visible = false
	hud_root.add_child(reward_lbl)

	# Punchy Asphalt 8 center-top Stunt/Event callout (OVERTAKE, NEAR MISS, SLIPSTREAM, NITRO!)
	stunt_lbl = Label.new()
	stunt_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	stunt_lbl.offset_top = 92; stunt_lbl.offset_bottom = 132
	stunt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stunt_lbl.add_theme_font_size_override("font_size", 24)
	stunt_lbl.add_theme_color_override("font_color", Color(0.28, 0.94, 1.0))
	stunt_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.82))
	stunt_lbl.add_theme_constant_override("shadow_offset_y", 3)
	stunt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stunt_lbl.visible = false
	hud_root.add_child(stunt_lbl)

	# Centered 3-2-1-GO! Race Start Countdown overlay
	countdown_lbl = Label.new()
	countdown_lbl.set_anchors_preset(Control.PRESET_CENTER)
	countdown_lbl.offset_left = -200; countdown_lbl.offset_right = 200
	countdown_lbl.offset_top = -90; countdown_lbl.offset_bottom = 30
	countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	countdown_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	countdown_lbl.add_theme_font_size_override("font_size", 86)
	countdown_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24))
	countdown_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	countdown_lbl.add_theme_constant_override("shadow_offset_y", 5)
	countdown_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	countdown_lbl.visible = false
	hud_root.add_child(countdown_lbl)


func _process(delta: float) -> void:
	_pulse_t += delta
	if show_fps and fps_lbl:
		fps_lbl.text = "%d FPS" % Engine.get_frames_per_second()
	if _reward_t > 0.0:
		_reward_t -= delta
		if reward_lbl:
			reward_lbl.modulate.a = clampf(_reward_t / 0.55, 0.0, 1.0)
			if _reward_t <= 0.0:
				reward_lbl.visible = false
	if _stunt_t > 0.0:
		_stunt_t -= delta
		if stunt_lbl:
			stunt_lbl.modulate.a = clampf(_stunt_t / 0.45, 0.0, 1.0)
			var pop_s := 1.0 + maxf(0.0, _stunt_t - 1.42) * 0.65
			stunt_lbl.scale = Vector2(pop_s, pop_s)
			if _stunt_t <= 0.0:
				stunt_lbl.visible = false
				stunt_lbl.scale = Vector2.ONE


func set_fps_visible(on: bool) -> void:
	show_fps = on
	if fps_lbl:
		fps_lbl.visible = on


func set_countdown(text_val: String, col: Color = Color(1.0, 0.86, 0.22)) -> void:
	if not countdown_lbl: return
	if text_val == "":
		countdown_lbl.visible = false
	else:
		countdown_lbl.text = text_val
		countdown_lbl.add_theme_color_override("font_color", col)
		countdown_lbl.visible = true


func show_stunt(msg: String, col: Color = Color(0.28, 0.94, 1.0)) -> void:
	if not stunt_lbl: return
	stunt_lbl.text = msg
	stunt_lbl.add_theme_color_override("font_color", col)
	stunt_lbl.pivot_offset = stunt_lbl.size * 0.5
	stunt_lbl.scale = Vector2(1.14, 1.14)
	stunt_lbl.modulate.a = 1.0
	stunt_lbl.visible = true
	_stunt_t = 1.65


func set_nitro_state(charge_01: float, active_on: bool, rpm_01: float) -> void:
	var c := clampf(charge_01, 0.0, 1.0)
	if nitro_bar_fill:
		nitro_bar_fill.anchor_right = maxf(0.01, c)
		if active_on:
			var flash := 0.88 + sin(_pulse_t * 28.0) * 0.12
			nitro_bar_fill.color = Color(1.0, 0.72 * flash + 0.16, 0.16, 1.0)
		elif c >= 0.98:
			nitro_bar_fill.color = Color(0.28, 1.0, 0.86, 1.0)
		else:
			nitro_bar_fill.color = Color(0.14, 0.82, 1.0, 0.95)
	if nitro_bar_lbl:
		var ready_txt := "⚡ NITRO READY" if is_mobile_mode else "⚡ NITRO READY  [SHIFT]"
		nitro_bar_lbl.text = "⚡ NITRO ACTIVE!" if active_on else (ready_txt if c >= 0.25 else "NITRO %d%%" % int(round(c * 100.0)))
		nitro_bar_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34) if active_on else (Color(0.46, 0.96, 1.0) if c >= 0.25 else Color(0.56, 0.72, 0.82)))
	# Update 8 RPM shift-light LEDs
	for i in range(rpm_leds.size()):
		var thr := float(i + 1) / float(rpm_leds.size())
		if rpm_01 >= thr - 0.04:
			if i >= 6:
				var blink := (sin(_pulse_t * 32.0) > 0.0) if rpm_01 > 0.93 else true
				rpm_leds[i].color = Color(1.0, 0.22, 0.18, 1.0) if blink else Color(0.25, 0.08, 0.08, 0.7)
			elif i >= 4:
				rpm_leds[i].color = Color(1.0, 0.78, 0.14, 1.0)
			else:
				rpm_leds[i].color = Color(0.18, 0.95, 0.62, 1.0)
		else:
			rpm_leds[i].color = Color(0.12, 0.18, 0.24, 0.65)


func set_race_position(pos: int, total: int, rival_dots: Array) -> void:
	if pos_lbl:
		pos_lbl.text = "P%d / %d" % [pos, total] if total > 1 else "SOLO"
		pos_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.22) if pos == 1 else (Color(0.86, 0.92, 0.98) if pos == 2 else (Color(0.96, 0.62, 0.32) if pos == 3 else Color(0.96, 0.99, 1.0))))
	rival_dots_2d.clear()
	for d in rival_dots:
		if d is Vector2:
			rival_dots_2d.append(d)


func set_credits(cr: int) -> void:
	if cr_lbl:
		cr_lbl.text = GTDatabase.fmt_cr(cr)


func show_reward(msg: String, col: Color = Color(1.0, 0.88, 0.32)) -> void:
	if not reward_lbl: return
	reward_lbl.text = msg
	reward_lbl.add_theme_color_override("font_color", col)
	reward_lbl.modulate.a = 1.0
	reward_lbl.visible = true
	_reward_t = 2.4


func set_controls_shown(shown: bool, _ctrl_mode: String = "arrows") -> void:
	if not speed_panel: return
	if shown:
		# Dock compactly under the top-right minimap — zero overlap with pedals, arrows, tap zones, or wheel at ANY phone ratio!
		speed_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		speed_panel.offset_left = -196; speed_panel.offset_right = -22
		speed_panel.offset_top = 186; speed_panel.offset_bottom = 282
		if fps_lbl:
			fps_lbl.offset_top = 288; fps_lbl.offset_bottom = 310
	else:
		speed_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		speed_panel.offset_left = -200; speed_panel.offset_right = -22
		speed_panel.offset_top = -108; speed_panel.offset_bottom = -18
		if fps_lbl:
			fps_lbl.offset_top = 182; fps_lbl.offset_bottom = 204


func set_quality_label(tier: String) -> void:
	quality_label = tier.to_upper()
	if mode_lbl:
		mode_lbl.text = "SERPENT'S CLOVER • %.1f KM • %s" % [track_len_m / 1000.0, quality_label]


func set_track_loop(pts: Array[Vector3], total_len_m_in: float, is_mobile: bool) -> void:
	track_len_m = total_len_m_in
	is_mobile_mode = is_mobile
	track_pts_2d.clear()
	var mn := Vector2(1e9, 1e9); var mx := Vector2(-1e9, -1e9)
	for i in range(0, pts.size(), 4):
		var v := Vector2(pts[i].x, pts[i].z)
		track_pts_2d.append(v)
		mn.x = minf(mn.x, v.x); mn.y = minf(mn.y, v.y)
		mx.x = maxf(mx.x, v.x); mx.y = maxf(mx.y, v.y)
	map_min = mn; map_max = mx
	mode_lbl.text = "SERPENT'S CLOVER • %.1f KM • %s" % [track_len_m / 1000.0, quality_label]
	if map_ctrl: map_ctrl.queue_redraw()


func update_state(lap: int, tot: int, lap_t: float, best_t: float, spd_mps: float, pos3: Vector3, fwd3: Vector3, finished: bool, car_label: String = "", drift_active: bool = false, auto_gas: bool = false, gear_override: int = 0) -> void:
	cur_lap = lap; total_laps = tot; cur_time = lap_t; best_lap = best_t
	cur_speed_kmh = absf(spd_mps) * 3.6
	race_finished = finished
	car_pos_2d = Vector2(pos3.x, pos3.z)
	car_fwd_2d = Vector2(fwd3.x, fwd3.z).normalized()
	if cur_speed_kmh < 2.0: gear_lbl.text = "N"
	elif spd_mps < -0.5: gear_lbl.text = "R"
	elif gear_override > 0: gear_lbl.text = str(gear_override)
	else: gear_lbl.text = str(clampi(int(cur_speed_kmh / 36.0) + 1, 1, 7))
	gear_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.18) if drift_active else (Color(0.28, 0.96, 0.72) if auto_gas else Color(0.24, 0.90, 1.0)))
	speed_lbl.text = "%03d" % int(cur_speed_kmh)
	lap_lbl.text = "FINISH!" if finished else ("LAP  %d / %d" % [mini(lap, tot), tot])
	var b_str := "--:--.--" if best_t <= 0.0 else _fmt_time(best_t)
	time_lbl.text = "%s   BEST %s" % [_fmt_time(lap_t), b_str]
	if car_label != "":
		var drift_tag := " • DRIFT" if drift_active else ""
		var auto_tag := " • AUTO" if auto_gas else ""
		mode_lbl.text = "%s • %.1f KM • %s%s%s" % [car_label, track_len_m / 1000.0, quality_label, auto_tag, drift_tag]
	if map_ctrl: map_ctrl.queue_redraw()


func _fmt_time(t: float) -> String:
	var mins := int(t / 60.0)
	var secs := int(fmod(t, 60.0))
	var cs := int(fmod(t * 100.0, 100.0))
	return "%02d:%02d.%02d" % [mins, secs, cs]


func _to_map(v: Vector2, sz: Vector2) -> Vector2:
	var span := maxf(map_max.x - map_min.x, map_max.y - map_min.y) + 1.0
	var pad := 10.0
	var sc := (minf(sz.x, sz.y) - pad * 2.0) / span
	var mid := (map_min + map_max) * 0.5
	return sz * 0.5 + (v - mid) * sc


func _draw_minimap() -> void:
	if track_pts_2d.size() < 4: return
	var sz := map_ctrl.size
	var poly := PackedVector2Array()
	for v in track_pts_2d:
		poly.append(_to_map(v, sz))
	poly.append(poly[0])
	map_ctrl.draw_polyline(poly, Color(0.08, 0.34, 0.44, 0.72), 6.0, true)
	map_ctrl.draw_polyline(poly, Color(0.72, 0.94, 1.0, 0.94), 2.2, true)
	var sf := _to_map(track_pts_2d[0], sz)
	map_ctrl.draw_circle(sf, 4.0, Color(1.0, 0.86, 0.24))
	for rd in rival_dots_2d:
		map_ctrl.draw_circle(_to_map(rd, sz), 3.6, Color(1.0, 0.26, 0.32))
	var cp := _to_map(car_pos_2d, sz)
	var side := Vector2(-car_fwd_2d.y, car_fwd_2d.x)
	var tri := PackedVector2Array([cp + car_fwd_2d * 8.0, cp - car_fwd_2d * 4.5 + side * 4.5, cp - car_fwd_2d * 4.5 - side * 4.5])
	map_ctrl.draw_colored_polygon(tri, Color(0.20, 1.0, 0.76))
