extends CanvasLayer

## Minimalist AAA Racing HUD for Apex Pass V15 (toggle with H)
## Displays: Lap (1/3), Race/Lap timer, Speed (KM/H), Gear, and live Serpent's Clover Minimap.

var hud_root: Control
var lap_lbl: Label
var time_lbl: Label
var speed_lbl: Label
var gear_lbl: Label
var mode_lbl: Label
var map_ctrl: Control
var speed_panel: PanelContainer
var track_len_m := 4068.0
var is_mobile_mode := false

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

	# Top-left clean glass pill: Lap & Timer
	var tl := PanelContainer.new()
	tl.position = Vector2(24, 22)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.06, 0.62)
	sb.border_color = Color(0.22, 0.62, 0.48, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16; sb.content_margin_right = 16
	sb.content_margin_top = 10; sb.content_margin_bottom = 10
	tl.add_theme_stylebox_override("panel", sb)
	hud_root.add_child(tl)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	tl.add_child(v)

	lap_lbl = Label.new()
	lap_lbl.text = "LAP  1 / 3"
	lap_lbl.add_theme_font_size_override("font_size", 22)
	lap_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 0.96))
	v.add_child(lap_lbl)

	time_lbl = Label.new()
	time_lbl.text = "00:00.00   BEST --:--.--"
	time_lbl.add_theme_font_size_override("font_size", 14)
	time_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.82))
	v.add_child(time_lbl)

	mode_lbl = Label.new()
	mode_lbl.text = "SERPENT'S CLOVER  •  4.1 KM"
	mode_lbl.add_theme_font_size_override("font_size", 11)
	mode_lbl.add_theme_color_override("font_color", Color(0.55, 0.82, 0.70))
	v.add_child(mode_lbl)

	# Bottom-right clean Speedometer & Gear (moves cleanly above metal pedals when touch controls are visible!)
	speed_panel = PanelContainer.new()
	speed_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	speed_panel.offset_left = -202; speed_panel.offset_top = -102
	speed_panel.offset_right = -24; speed_panel.offset_bottom = -22
	speed_panel.add_theme_stylebox_override("panel", sb)
	hud_root.add_child(speed_panel)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	speed_panel.add_child(h)

	gear_lbl = Label.new()
	gear_lbl.text = "N"
	gear_lbl.add_theme_font_size_override("font_size", 32)
	gear_lbl.add_theme_color_override("font_color", Color(0.98, 0.72, 0.24))
	h.add_child(gear_lbl)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 0)
	h.add_child(sv)
	speed_lbl = Label.new()
	speed_lbl.text = "000"
	speed_lbl.add_theme_font_size_override("font_size", 28)
	speed_lbl.add_theme_color_override("font_color", Color(0.96, 0.99, 0.97))
	sv.add_child(speed_lbl)
	var unit := Label.new()
	unit.text = "KM/H"
	unit.add_theme_font_size_override("font_size", 10)
	unit.add_theme_color_override("font_color", Color(0.65, 0.78, 0.72))
	sv.add_child(unit)

	# Top-right live closed-circuit Minimap
	var mp := PanelContainer.new()
	mp.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mp.offset_left = -188; mp.offset_top = 22
	mp.offset_right = -24; mp.offset_bottom = 186
	mp.add_theme_stylebox_override("panel", sb)
	hud_root.add_child(mp)

	map_ctrl = Control.new()
	map_ctrl.custom_minimum_size = Vector2(132, 132)
	map_ctrl.draw.connect(_draw_minimap)
	mp.add_child(map_ctrl)


func set_controls_shown(shown: bool) -> void:
	if not speed_panel: return
	if shown:
		# Stack cleanly above bottom-RIGHT steering wheel (128x128 at -150..-22)
		speed_panel.offset_left = -186; speed_panel.offset_right = -24
		speed_panel.offset_top = -238; speed_panel.offset_bottom = -168
	else:
		speed_panel.offset_left = -186; speed_panel.offset_right = -24
		speed_panel.offset_top = -94; speed_panel.offset_bottom = -22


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
	mode_lbl.text = "SERPENT'S CLOVER • %.1f KM • %s" % [track_len_m / 1000.0, "MOBILE 4GB" if is_mobile else "ULTRA"]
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
	gear_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.24) if drift_active else (Color(0.32, 0.96, 0.68) if auto_gas else Color(0.98, 0.72, 0.24)))
	speed_lbl.text = "%03d" % int(cur_speed_kmh)
	lap_lbl.text = "FINISH!" if finished else ("LAP  %d / %d" % [mini(lap, tot), tot])
	var b_str := "--:--.--" if best_t <= 0.0 else _fmt_time(best_t)
	time_lbl.text = "%s   BEST %s" % [_fmt_time(lap_t), b_str]
	if car_label != "":
		var drift_tag := " • DRIFT" if drift_active else ""
		var auto_tag := " • AUTO" if auto_gas else ""
		mode_lbl.text = "%s • %.1f KM • %s%s%s" % [car_label, track_len_m / 1000.0, "MOBILE" if is_mobile_mode else "ULTRA", auto_tag, drift_tag]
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
	map_ctrl.draw_polyline(poly, Color(0.18, 0.32, 0.28, 0.85), 5.0, true)
	map_ctrl.draw_polyline(poly, Color(0.76, 0.86, 0.82, 0.95), 2.2, true)
	var sf := _to_map(track_pts_2d[0], sz)
	map_ctrl.draw_circle(sf, 3.8, Color(1.0, 0.32, 0.28))
	var cp := _to_map(car_pos_2d, sz)
	map_ctrl.draw_circle(cp, 4.5, Color(0.24, 0.98, 0.68))
	map_ctrl.draw_line(cp, cp + car_fwd_2d * 9.0, Color(1.0, 0.92, 0.45), 2.0)
