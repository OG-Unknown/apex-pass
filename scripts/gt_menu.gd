extends CanvasLayer

## Apex Pass — AAA Mobile Motorsport UI (Real Racing 3 × Asphalt × Gran Turismo 7 style)
## Full-bleed live-3D car hero showcase with angled motorsport buttons, zero SaaS/website boxes!

signal start_race_requested(mode: String)     # "race3", "sprint1", "freeroam"
signal car_selected(car_id: String)
signal car_previewed(car_id: String)
signal upgrades_changed(car_id: String)
signal settings_changed()
signal menu_visibility_changed(is_open: bool)

var profile: GTProfile
var active_screen := "home"                   # "home", "events", "garage", "tuning", "profile", "settings", "results"
var garage_idx := 0
var hovered_part := "engine"
var _reset_armed := false
var _toast_t := 0.0

var root_ctrl: Control
var top_bar: HBoxContainer
var screen_layer: Control
var toast_lbl: Label

var _sb_chip: StyleBoxFlat
var _sb_chip_gold: StyleBoxFlat
var _sb_chip_red: StyleBoxFlat
var _sb_play: StyleBoxFlat
var _sb_play_hov: StyleBoxFlat
var _sb_nav: StyleBoxFlat
var _sb_nav_hi: StyleBoxFlat
var _sb_panel: StyleBoxFlat
var _sb_card: StyleBoxFlat
var _sb_card_hi: StyleBoxFlat
var _sb_dis: StyleBoxFlat
var _sb_danger: StyleBoxFlat


func setup(p: GTProfile) -> void:
	profile = p
	garage_idx = maxi(0, GTDatabase.CAR_ORDER.find(profile.active_car))
	if root_ctrl != null:
		_render_current()


func _ready() -> void:
	layer = 30
	_init_styles()

	root_ctrl = Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root_ctrl)

	# Subtle bottom cinema gradient so the bottom dock pops while keeping the 3D car crystal clear!
	var bot_grad := Gradient.new()
	bot_grad.colors = PackedColorArray([Color(0.02, 0.03, 0.05, 0.0), Color(0.02, 0.03, 0.05, 0.86)])
	var bot_tex := GradientTexture2D.new()
	bot_tex.gradient = bot_grad
	bot_tex.fill_from = Vector2(0.5, 0.0)
	bot_tex.fill_to = Vector2(0.5, 1.0)
	var bot_rect := TextureRect.new()
	bot_rect.texture = bot_tex
	bot_rect.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_rect.offset_top = -260
	bot_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(bot_rect)

	# Subtle top vignette for profile/wallet readability
	var top_grad := Gradient.new()
	top_grad.colors = PackedColorArray([Color(0.02, 0.03, 0.05, 0.78), Color(0.02, 0.03, 0.05, 0.0)])
	var top_tex := GradientTexture2D.new()
	top_tex.gradient = top_grad
	top_tex.fill_from = Vector2(0.5, 0.0)
	top_tex.fill_to = Vector2(0.5, 1.0)
	var top_rect := TextureRect.new()
	top_rect.texture = top_tex
	top_rect.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_rect.offset_bottom = 110
	top_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(top_rect)

	screen_layer = Control.new()
	screen_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(screen_layer)

	top_bar = HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 20; top_bar.offset_right = -20
	top_bar.offset_top = 14; top_bar.offset_bottom = 70
	top_bar.add_theme_constant_override("separation", 10)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(top_bar)

	toast_lbl = Label.new()
	toast_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast_lbl.offset_top = 78; toast_lbl.offset_bottom = 108
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_font_size_override("font_size", 16)
	toast_lbl.add_theme_color_override("font_color", Color(0.32, 1.0, 0.68))
	toast_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	toast_lbl.add_theme_constant_override("shadow_offset_y", 2)
	toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_lbl.visible = false
	root_ctrl.add_child(toast_lbl)

	if profile != null:
		_render_current()


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		if toast_lbl:
			toast_lbl.modulate.a = clampf(_toast_t / 0.5, 0.0, 1.0)
			if _toast_t <= 0.0: toast_lbl.visible = false


func _mk(bg: Color, bdr: Color, b_all: int, b_bot: int, rad: int, sk: float, px: int, py: int, sh: int = 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bdr
	s.set_border_width_all(b_all)
	s.border_width_bottom = maxi(b_all, b_bot)
	s.set_corner_radius_all(rad)
	s.skew = Vector2(sk, 0.0)
	s.content_margin_left = px; s.content_margin_right = px
	s.content_margin_top = py; s.content_margin_bottom = py
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = sh
	s.shadow_offset = Vector2(0, 3)
	return s


func _init_styles() -> void:
	_sb_chip      = _mk(Color(0.03, 0.05, 0.08, 0.88), Color(0.28, 0.42, 0.54, 0.72), 1, 2, 4, -0.16, 14, 8, 6)
	_sb_chip_gold = _mk(Color(0.14, 0.09, 0.02, 0.94), Color(1.00, 0.76, 0.14, 0.98), 1, 3, 4, -0.16, 16, 8, 6)
	_sb_chip_red  = _mk(Color(0.76, 0.08, 0.16, 0.96), Color(1.00, 0.34, 0.42, 0.98), 1, 3, 4, -0.16, 14, 8, 6)
	_sb_play      = _mk(Color(0.04, 0.68, 0.42, 1.00), Color(0.45, 1.00, 0.76, 1.00), 1, 4, 5, -0.18, 28, 12, 10)
	_sb_play_hov  = _mk(Color(0.08, 0.82, 0.52, 1.00), Color(0.72, 1.00, 0.88, 1.00), 2, 4, 5, -0.18, 28, 12, 12)
	_sb_nav       = _mk(Color(0.05, 0.08, 0.12, 0.90), Color(0.32, 0.46, 0.58, 0.68), 1, 3, 4, -0.16, 18, 10, 6)
	_sb_nav_hi    = _mk(Color(0.08, 0.24, 0.28, 0.95), Color(0.18, 0.94, 0.68, 0.98), 2, 4, 4, -0.16, 18, 10, 8)
	_sb_panel     = _mk(Color(0.03, 0.05, 0.08, 0.90), Color(0.24, 0.40, 0.50, 0.72), 1, 3, 6, 0.0, 18, 14, 12)
	_sb_card      = _mk(Color(0.05, 0.07, 0.11, 0.92), Color(0.26, 0.36, 0.48, 0.65), 1, 3, 5, -0.06, 14, 10, 6)
	_sb_card_hi   = _mk(Color(0.05, 0.18, 0.16, 0.95), Color(0.14, 0.94, 0.62, 1.00), 2, 4, 5, -0.06, 14, 10, 8)
	_sb_dis       = _mk(Color(0.06, 0.07, 0.09, 0.76), Color(0.24, 0.28, 0.32, 0.45), 1, 2, 4, -0.12, 14, 10, 2)
	_sb_danger    = _mk(Color(0.42, 0.06, 0.10, 0.94), Color(1.00, 0.28, 0.34, 0.95), 1, 3, 4, -0.12, 16, 10, 6)


func _lbl(txt: String, sz: int, col: Color, shadow: bool = true) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if shadow:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
		l.add_theme_constant_override("shadow_offset_y", 2)
	return l


func _btn(txt: String, norm: StyleBoxFlat, hov: StyleBoxFlat, sz: int = 14, col: Color = Color(0.97, 0.99, 1.0)) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", sz)
	b.add_theme_color_override("font_color", col)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.54, 0.58, 0.62))
	b.add_theme_stylebox_override("normal", norm)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("disabled", _sb_dis)
	return b


func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


func _toast(msg: String, col: Color = Color(0.32, 1.0, 0.68)) -> void:
	if toast_lbl == null: return
	toast_lbl.text = msg
	toast_lbl.add_theme_color_override("font_color", col)
	toast_lbl.modulate.a = 1.0
	toast_lbl.visible = true
	_toast_t = 2.6


func open_menu(screen: String = "home") -> void:
	visible = true
	active_screen = screen
	_reset_armed = false
	if profile != null:
		garage_idx = maxi(0, GTDatabase.CAR_ORDER.find(profile.active_car))
	_render_current()
	menu_visibility_changed.emit(true)


func close_menu() -> void:
	visible = false
	menu_visibility_changed.emit(false)


func _go(screen: String) -> void:
	active_screen = screen
	_reset_armed = false
	if screen == "garage" and profile != null:
		garage_idx = maxi(0, GTDatabase.CAR_ORDER.find(profile.active_car))
	_render_current()


func _render_current() -> void:
	if profile == null: return
	_build_top_bar()
	_clear(screen_layer)
	match active_screen:
		"home": _render_home()
		"events": _render_events()
		"garage": _render_garage()
		"tuning": _render_tuning()
		"profile": _render_profile()
		"settings": _render_settings()


func _build_top_bar() -> void:
	_clear(top_bar)

	# Back button on sub-screens OR Player Profile badge on Home!
	if active_screen != "home" and active_screen != "results":
		var back := _btn("◀  HOME", _sb_nav, _sb_nav_hi, 13)
		back.custom_minimum_size = Vector2(126, 46)
		back.pressed.connect(func():
			car_selected.emit(profile.active_car)
			_go("home")
		)
		top_bar.add_child(back)

		var ttl := PanelContainer.new()
		ttl.add_theme_stylebox_override("panel", _sb_chip)
		var t_map := {"events": "RACE EVENTS", "garage": "GARAGE & SHOWROOM", "tuning": "PERFORMANCE TUNING", "profile": "DRIVER PROFILE", "settings": "GAME SETTINGS"}
		ttl.add_child(_lbl(str(t_map.get(active_screen, "")), 16, Color(0.96, 0.99, 1.0)))
		top_bar.add_child(ttl)
	else:
		# Iconic Player Profile Badge (Avatar Crest + Driver Name + LV + XP Bar)
		var av: Dictionary = GTDatabase.AVATAR_COLORS[clampi(profile.avatar_idx, 0, GTDatabase.AVATAR_COLORS.size() - 1)]
		var prof_btn := _btn("", _sb_chip, _sb_nav_hi, 12)
		prof_btn.custom_minimum_size = Vector2(252, 52)
		prof_btn.pressed.connect(func(): _go("profile"))
		var ph := HBoxContainer.new()
		ph.set_anchors_preset(Control.PRESET_FULL_RECT)
		ph.offset_left = 10; ph.offset_right = -12
		ph.add_theme_constant_override("separation", 10)
		ph.alignment = BoxContainer.ALIGNMENT_CENTER
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		prof_btn.add_child(ph)

		var crest := PanelContainer.new()
		crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crest.custom_minimum_size = Vector2(36, 36)
		crest.add_theme_stylebox_override("panel", _mk(Color(0.05, 0.08, 0.12), av["color"], 2, 2, 18, 0.0, 2, 2, 0))
		var cl := _lbl(str(av["tag"]), 13, av["color"], false)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		crest.add_child(cl)
		ph.add_child(crest)

		var pv := VBoxContainer.new()
		pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pv.add_theme_constant_override("separation", 2)
		pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pv.add_child(_lbl(profile.driver_name.to_upper(), 13, Color(0.98, 0.99, 1.0)))
		var lv_row := HBoxContainer.new()
		lv_row.add_theme_constant_override("separation", 6)
		lv_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lv_row.add_child(_lbl("LV %d" % profile.level, 10, av["color"]))
		lv_row.add_child(_lbl(GTDatabase.rank_for_level(profile.level), 10, Color(0.76, 0.84, 0.90)))
		pv.add_child(lv_row)
		var xp_bg := ColorRect.new(); xp_bg.custom_minimum_size = Vector2(0, 4); xp_bg.color = Color(0.14, 0.18, 0.24)
		xp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var xp_fg := ColorRect.new(); xp_fg.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		xp_fg.anchor_right = clampf(float(profile.xp) / float(GTDatabase.xp_for_level(profile.level)), 0.04, 1.0)
		xp_fg.color = av["color"]
		xp_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		xp_bg.add_child(xp_fg)
		pv.add_child(xp_bg)
		ph.add_child(pv)
		top_bar.add_child(prof_btn)

	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sp.mouse_filter = Control.MOUSE_FILTER_IGNORE; top_bar.add_child(sp)

	# Wallet CR Pill
	var cr_p := PanelContainer.new()
	cr_p.add_theme_stylebox_override("panel", _sb_chip_gold)
	cr_p.add_child(_lbl("★  " + GTDatabase.fmt_cr(profile.credits), 15, Color(1.0, 0.88, 0.30)))
	top_bar.add_child(cr_p)

	# Quick Quality Tier Pill
	var qi: Dictionary = GTDatabase.QUALITY_INFO[profile.quality_tier]
	var q_btn := _btn("GFX: " + str(qi["label"]), _sb_chip, _sb_nav_hi, 12, Color(0.45, 0.96, 1.0))
	q_btn.custom_minimum_size = Vector2(106, 46)
	q_btn.pressed.connect(func():
		var i := GTDatabase.QUALITY_TIERS.find(profile.quality_tier)
		profile.quality_tier = str(GTDatabase.QUALITY_TIERS[(i + 1) % GTDatabase.QUALITY_TIERS.size()])
		profile.save_profile()
		settings_changed.emit()
		_toast("Graphics Tier: %s" % str(GTDatabase.QUALITY_INFO[profile.quality_tier]["label"]), Color(0.45, 0.96, 1.0))
		_build_top_bar()
	)
	top_bar.add_child(q_btn)

	# Settings Gear Button
	var set_b := _btn("⚙  OPTIONS", _sb_chip, _sb_nav_hi, 12)
	set_b.custom_minimum_size = Vector2(114, 46)
	set_b.pressed.connect(func(): _go("settings"))
	top_bar.add_child(set_b)


func _render_home() -> void:
	# 100% unobstructed live-3D car hero shot in the center!
	var cid := profile.active_car
	var c: Dictionary = GTDatabase.CARS[cid]
	var st := GTDatabase.compute_stats(cid, profile.get_upgrades(cid))

	# Bottom-left bold motorsport title & active car badge
	var bl := VBoxContainer.new()
	bl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl.offset_left = 30; bl.offset_right = 520
	bl.offset_top = -178; bl.offset_bottom = -26
	bl.add_theme_constant_override("separation", 4)
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_layer.add_child(bl)

	var tag_row := HBoxContainer.new(); tag_row.add_theme_constant_override("separation", 8)
	var cls_b := PanelContainer.new()
	cls_b.add_theme_stylebox_override("panel", _mk(Color(0.05, 0.08, 0.12, 0.94), c["cls_color"], 2, 2, 3, -0.18, 10, 3, 4))
	cls_b.add_child(_lbl(str(c["cls"]), 12, c["cls_color"]))
	tag_row.add_child(cls_b)
	tag_row.add_child(_lbl("PP %d   •   %d HP   •   %d KM/H" % [int(st["pp"]), int(st["hp"]), int(st["top_kmh"])], 13, Color(0.84, 0.94, 0.98)))
	bl.add_child(tag_row)

	var car_lbl := _lbl(str(c["name"]).to_upper(), 30, Color(0.98, 0.99, 1.0))
	bl.add_child(car_lbl)

	var brand_row := HBoxContainer.new(); brand_row.add_theme_constant_override("separation", 8)
	brand_row.add_child(_lbl("APEX PASS", 18, Color(0.18, 0.96, 0.66)))
	brand_row.add_child(_lbl("•  SERPENT'S CLOVER  •  ALPS CIRCUIT", 12, Color(0.76, 0.84, 0.90)))
	bl.add_child(brand_row)

	# Bottom-right Play Store thumb-ready angled Action Dock + huge PLAY button!
	var dock := HBoxContainer.new()
	dock.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	dock.offset_left = -740; dock.offset_right = -28
	dock.offset_top = -94; dock.offset_bottom = -24
	dock.alignment = BoxContainer.ALIGNMENT_END
	dock.add_theme_constant_override("separation", 10)
	screen_layer.add_child(dock)

	for pair in [["garage", "GARAGE"], ["tuning", "TUNING"], ["events", "EVENTS"], ["profile", "PROFILE"]]:
		var target: String = pair[0]
		var nb := _btn(pair[1], _sb_nav, _sb_nav_hi, 14)
		nb.custom_minimum_size = Vector2(118, 56)
		nb.pressed.connect(func(): _go(target))
		dock.add_child(nb)

	var play_b := _btn("PLAY  ▶", _sb_play, _sb_play_hov, 22, Color(0.02, 0.10, 0.06))
	play_b.custom_minimum_size = Vector2(204, 66)
	play_b.pressed.connect(func(): _go("events"))
	dock.add_child(play_b)


func _render_events() -> void:
	# Dramatic slanted Motorsport Event Cards over the live wet alpine pass!
	var cen := HBoxContainer.new()
	cen.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	cen.offset_left = 30; cen.offset_right = -30
	cen.offset_top = -238; cen.offset_bottom = -28
	cen.add_theme_constant_override("separation", 14)
	screen_layer.add_child(cen)

	var events := [
		{
			"badge": "VS 5 AI RIVALS", "badge_col": Color(1.0, 0.24, 0.34),
			"title": "CHAMPIONSHIP", "sub": "3-LAP RACE  •  SERPENT'S CLOVER",
			"reward": "1ST: +28,000 CR  •  +900 XP",
			"cta": "START RACE  ▶", "mode": "race3", "locked": false,
		},
		{
			"badge": "QUICK BATTLE", "badge_col": Color(1.0, 0.78, 0.16),
			"title": "SPRINT DUEL", "sub": "1-LAP VS AI PACK",
			"reward": "1ST: +12,000 CR  •  +380 XP",
			"cta": "RACE NOW  ▶", "mode": "sprint1", "locked": false,
		},
		{
			"badge": "PRACTICE", "badge_col": Color(0.18, 0.94, 0.66),
			"title": "FREE ROAM", "sub": "SOLO  •  DRIFT & LAP COINS",
			"reward": "+1,200 CR / LAP  +  DRIFT BONUS",
			"cta": "DRIVE  ▶", "mode": "freeroam", "locked": false,
		},
		{
			"badge": "COMING SOON", "badge_col": Color(0.45, 0.62, 0.98),
			"title": "MULTIPLAYER", "sub": "ONLINE PVP LOBBIES",
			"reward": "READY FOR PHASE 2 EXPANSION",
			"cta": "LOCKED", "mode": "", "locked": true,
		},
	]
	for ev in events:
		var locked := bool(ev["locked"])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _sb_dis if locked else _sb_card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		card.add_child(v)

		var bt := _lbl(str(ev["badge"]), 11, ev["badge_col"])
		v.add_child(bt)
		v.add_child(_lbl(str(ev["title"]), 22, Color(0.65, 0.70, 0.76) if locked else Color(0.98, 0.99, 1.0)))
		v.add_child(_lbl(str(ev["sub"]), 11, Color(0.68, 0.78, 0.86)))
		var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(sp)
		v.add_child(_lbl(str(ev["reward"]), 11, Color(1.0, 0.84, 0.28) if not locked else Color(0.55, 0.60, 0.68)))

		var b := _btn(str(ev["cta"]), _sb_dis if locked else _sb_play, _sb_play_hov, 14, Color(0.02, 0.10, 0.06) if not locked else Color(0.55, 0.60, 0.66))
		b.disabled = locked
		b.custom_minimum_size = Vector2(0, 44)
		if not locked:
			var m_id := str(ev["mode"])
			b.pressed.connect(func(): start_race_requested.emit(m_id))
		v.add_child(b)
		cen.add_child(card)


func _render_garage() -> void:
	# Forza / Real Racing 3 full-screen 3D car dead center + bottom horizontal carousel!
	var cid := str(GTDatabase.CAR_ORDER[clampi(garage_idx, 0, GTDatabase.CAR_ORDER.size() - 1)])
	var c: Dictionary = GTDatabase.CARS[cid]
	var owned := profile.is_owned(cid)
	var equipped: bool = (profile.active_car == cid)
	var st := GTDatabase.compute_stats(cid, profile.get_upgrades(cid))
	var price := int(c["price"])

	# Left/Right giant thumb-friendly carousel arrows
	var prev_b := _btn("◀", _sb_nav, _sb_nav_hi, 28)
	prev_b.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	prev_b.offset_left = 24; prev_b.offset_right = 82
	prev_b.offset_top = -36; prev_b.offset_bottom = 36
	prev_b.pressed.connect(func():
		garage_idx = posmod(garage_idx - 1, GTDatabase.CAR_ORDER.size())
		car_previewed.emit(str(GTDatabase.CAR_ORDER[garage_idx]))
		_render_garage()
	)
	screen_layer.add_child(prev_b)

	var next_b := _btn("▶", _sb_nav, _sb_nav_hi, 28)
	next_b.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	next_b.offset_left = -82; next_b.offset_right = -24
	next_b.offset_top = -36; next_b.offset_bottom = 36
	next_b.pressed.connect(func():
		garage_idx = posmod(garage_idx + 1, GTDatabase.CAR_ORDER.size())
		car_previewed.emit(str(GTDatabase.CAR_ORDER[garage_idx]))
		_render_garage()
	)
	screen_layer.add_child(next_b)

	# Bottom compact Forza-style car info + action bar
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 28; bar.offset_right = -28
	bar.offset_top = -152; bar.offset_bottom = -22
	bar.add_theme_stylebox_override("panel", _sb_panel)
	screen_layer.add_child(bar)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(h)

	# Class Emblem
	var cb := PanelContainer.new()
	cb.custom_minimum_size = Vector2(72, 72)
	cb.add_theme_stylebox_override("panel", _mk(Color(0.05, 0.08, 0.12), c["cls_color"], 3, 3, 6, -0.14, 8, 6, 6))
	var cl := _lbl(str(c["cls"]), 24, c["cls_color"])
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cb.add_child(cl)
	h.add_child(cb)

	# Car Title & Dots
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 3)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(_lbl("CAR %d / %d   •   %s   •   %s" % [garage_idx + 1, GTDatabase.CAR_ORDER.size(), str(c["drivetrain"]), "OWNED" if owned else "LOCKED"], 11, Color(0.32, 0.96, 0.72) if owned else Color(1.0, 0.78, 0.24)))
	tv.add_child(_lbl(str(c["name"]).to_upper(), 26, Color(0.98, 0.99, 1.0)))
	var stat_row := HBoxContainer.new(); stat_row.add_theme_constant_override("separation", 16)
	stat_row.add_child(_lbl("PP  %d" % int(st["pp"]), 14, Color(0.32, 1.0, 0.72)))
	stat_row.add_child(_lbl("%d HP" % int(st["hp"]), 14, Color(0.90, 0.96, 1.0)))
	stat_row.add_child(_lbl("%d KG" % int(st["kg"]), 14, Color(0.84, 0.90, 0.96)))
	stat_row.add_child(_lbl("%d KM/H" % int(st["top_kmh"]), 14, Color(0.84, 0.90, 0.96)))
	stat_row.add_child(_lbl("PARTS %d/32" % int(st["total_stages"]), 13, Color(1.0, 0.84, 0.30)))
	tv.add_child(stat_row)
	h.add_child(tv)

	# Action buttons
	if owned:
		var tune_b := _btn("TUNE", _sb_nav, _sb_nav_hi, 14)
		tune_b.custom_minimum_size = Vector2(118, 56)
		tune_b.pressed.connect(func():
			profile.select_car(cid)
			car_selected.emit(cid)
			_go("tuning")
		)
		h.add_child(tune_b)

	var act: Button
	if equipped:
		act = _btn("EQUIPPED  ✓", _sb_nav_hi, _sb_nav_hi, 15, Color(0.32, 1.0, 0.72))
		act.disabled = true
	elif owned:
		act = _btn("SELECT CAR", _sb_play, _sb_play_hov, 15, Color(0.02, 0.10, 0.06))
		act.pressed.connect(func():
			profile.select_car(cid)
			car_selected.emit(cid)
			_toast("Equipped %s!" % str(c["name"]))
			_render_current()
		)
	else:
		var can_buy := profile.credits >= price
		act = _btn("BUY  " + GTDatabase.fmt_cr(price), _sb_chip_gold if can_buy else _sb_dis, _sb_play_hov, 15, Color(1.0, 0.88, 0.32) if can_buy else Color(0.55, 0.58, 0.62))
		act.disabled = not can_buy
		act.pressed.connect(func():
			if profile.buy_car(cid):
				car_selected.emit(cid)
				_toast("PURCHASED %s!" % str(c["name"]).to_upper(), Color(1.0, 0.88, 0.32))
				_render_current()
		)
	act.custom_minimum_size = Vector2(210, 60)
	h.add_child(act)


func _render_tuning() -> void:
	var cid := profile.active_car
	var cur_upg: Dictionary = profile.get_upgrades(cid)
	var cur_st := GTDatabase.compute_stats(cid, cur_upg)
	var prv_upg := cur_upg.duplicate()
	var can_prv := hovered_part != "" and int(prv_upg.get(hovered_part, 0)) < 4
	if can_prv: prv_upg[hovered_part] = int(prv_upg[hovered_part]) + 1
	var prv_st := GTDatabase.compute_stats(cid, prv_upg)

	# Compact floating left Stat Gauge (leaves whole center/right 3D car visible!)
	var sg := PanelContainer.new()
	sg.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sg.offset_left = 24; sg.offset_right = 278
	sg.offset_top = 86; sg.offset_bottom = 350
	sg.add_theme_stylebox_override("panel", _sb_panel)
	screen_layer.add_child(sg)
	var sv := VBoxContainer.new(); sv.add_theme_constant_override("separation", 6); sg.add_child(sv)
	sv.add_child(_lbl(str(GTDatabase.CARS[cid]["short_name"]), 13, Color(0.76, 0.88, 0.92)))
	var ppd := ("  +%d" % (int(prv_st["pp"]) - int(cur_st["pp"]))) if (can_prv and int(prv_st["pp"]) > int(cur_st["pp"])) else ""
	sv.add_child(_lbl("PP  %d%s" % [int(cur_st["pp"]), ppd], 26, Color(0.24, 1.0, 0.68)))
	for row_d in [
		["HP", "%d" % int(cur_st["hp"]), "+%d" % (int(prv_st["hp"]) - int(cur_st["hp"])) if (can_prv and int(prv_st["hp"]) > int(cur_st["hp"])) else ""],
		["WEIGHT", "%d KG" % int(cur_st["kg"]), "%d" % (int(prv_st["kg"]) - int(cur_st["kg"])) if (can_prv and int(prv_st["kg"]) < int(cur_st["kg"])) else ""],
		["TOP SPD", "%d KM/H" % int(cur_st["top_kmh"]), "+%d" % (int(prv_st["top_kmh"]) - int(cur_st["top_kmh"])) if (can_prv and int(prv_st["top_kmh"]) > int(cur_st["top_kmh"])) else ""],
		["0-100", "%.2f s" % float(cur_st["zero_100"]), "%.2f" % (float(prv_st["zero_100"]) - float(cur_st["zero_100"])) if (can_prv and float(prv_st["zero_100"]) < float(cur_st["zero_100"])) else ""],
		["GRIP", "%.1f" % float(cur_st["grip"]), "+%.1f" % (float(prv_st["grip"]) - float(cur_st["grip"])) if (can_prv and float(prv_st["grip"]) > float(cur_st["grip"])) else ""],
		["BRAKE", "%.1f" % float(cur_st["brake"]), "+%.1f" % (float(prv_st["brake"]) - float(cur_st["brake"])) if (can_prv and float(prv_st["brake"]) > float(cur_st["brake"])) else ""],
		["SHIFT", "%d ms" % int(round(float(cur_st["shift_dur"]) * 1000.0)), ""],
	]:
		var rh := HBoxContainer.new()
		rh.add_child(_lbl(row_d[0], 11, Color(0.68, 0.78, 0.86)))
		var esp := Control.new(); esp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; rh.add_child(esp)
		rh.add_child(_lbl(row_d[1], 13, Color(0.98, 0.99, 1.0)))
		if row_d[2] != "":
			rh.add_child(_lbl(" " + row_d[2], 12, Color(0.28, 1.0, 0.64)))
		sv.add_child(rh)

	# Bottom compact horizontal 8-Part Upgrade Strip (Mobile thumb-friendly!)
	var strip := HBoxContainer.new()
	strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	strip.offset_left = 20; strip.offset_right = -20
	strip.offset_top = -182; strip.offset_bottom = -18
	strip.add_theme_constant_override("separation", 8)
	screen_layer.add_child(strip)

	for pid in GTDatabase.PART_ORDER:
		var p: Dictionary = GTDatabase.PARTS[pid]
		var stg := profile.get_part_stage(cid, pid)
		var maxed := stg >= 4
		var cost := GTDatabase.part_cost(cid, pid, stg + 1)
		var afford := (not maxed) and profile.credits >= cost

		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.add_theme_stylebox_override("panel", _sb_card_hi if hovered_part == pid else _sb_card)
		var pv := VBoxContainer.new(); pv.add_theme_constant_override("separation", 5); pc.add_child(pv)

		pv.add_child(_lbl(str(p["name"]), 12, Color(0.98, 0.99, 1.0)))
		pv.add_child(_lbl(GTDatabase.STAGE_LABELS[stg], 10, Color(1.0, 0.84, 0.28) if maxed else Color(0.30, 0.98, 0.70)))

		var pips := HBoxContainer.new(); pips.add_theme_constant_override("separation", 3)
		for i in range(4):
			var pip := ColorRect.new(); pip.custom_minimum_size = Vector2(0, 8); pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pip.color = Color(0.18, 0.96, 0.62) if i < stg else Color(0.16, 0.22, 0.28)
			pips.add_child(pip)
		pv.add_child(pips)

		var gt := _lbl("MAXED" if maxed else GTDatabase.part_gain_text(pid, stg + 1), 9, Color(1.0, 0.84, 0.28) if maxed else Color(0.68, 0.94, 0.82))
		gt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pv.add_child(gt)
		var vsp := Control.new(); vsp.size_flags_vertical = Control.SIZE_EXPAND_FILL; pv.add_child(vsp)

		var ub := _btn("MAX" if maxed else GTDatabase.fmt_cr(cost), _sb_chip_gold if maxed else (_sb_play if afford else _sb_dis), _sb_play_hov, 11, Color(1.0, 0.88, 0.30) if maxed else (Color(0.02, 0.10, 0.06) if afford else Color(0.55, 0.58, 0.62)))
		ub.disabled = maxed or (not afford)
		ub.custom_minimum_size = Vector2(0, 38)
		ub.pressed.connect(func():
			if profile.buy_part_upgrade(cid, pid):
				upgrades_changed.emit(cid)
				_toast("%s → %s!" % [str(p["name"]), GTDatabase.STAGE_LABELS[stg + 1]])
				_render_current()
		)
		pv.add_child(ub)
		pc.mouse_entered.connect(func():
			if hovered_part != pid:
				hovered_part = pid
				_render_tuning()
		)
		strip.add_child(pc)


func _render_profile() -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -360; card.offset_right = 360
	card.offset_top = -220; card.offset_bottom = 250
	card.add_theme_stylebox_override("panel", _sb_panel)
	screen_layer.add_child(card)

	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); card.add_child(v)
	v.add_child(_lbl("DRIVER PROFILE", 22, Color(0.98, 0.99, 1.0)))

	# Editable Driver Name + Avatar color picker
	var nh := HBoxContainer.new(); nh.add_theme_constant_override("separation", 12)
	var ne := LineEdit.new()
	ne.text = profile.driver_name
	ne.max_length = 16
	ne.placeholder_text = "Enter driver name"
	ne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ne.add_theme_font_size_override("font_size", 16)
	ne.text_submitted.connect(func(nt: String):
		profile.driver_name = nt.strip_edges().to_upper() if nt.strip_edges() != "" else "DRIVER ONE"
		profile.save_profile()
		_toast("Driver name saved!")
		_build_top_bar()
	)
	var save_nb := _btn("SAVE NAME", _sb_play, _sb_play_hov, 12, Color(0.02, 0.10, 0.06))
	save_nb.pressed.connect(func():
		profile.driver_name = ne.text.strip_edges().to_upper() if ne.text.strip_edges() != "" else "DRIVER ONE"
		profile.save_profile()
		_toast("Driver name saved!")
		_build_top_bar()
	)
	nh.add_child(ne); nh.add_child(save_nb)
	v.add_child(nh)

	var ah := HBoxContainer.new(); ah.add_theme_constant_override("separation", 8)
	ah.add_child(_lbl("AVATAR:", 12, Color(0.72, 0.82, 0.90)))
	for i in range(GTDatabase.AVATAR_COLORS.size()):
		var av: Dictionary = GTDatabase.AVATAR_COLORS[i]
		var sel: bool = (i == profile.avatar_idx)
		var ab := _btn(str(av["tag"]), _mk(Color(0.05, 0.08, 0.12), av["color"], 3 if sel else 1, 3 if sel else 1, 18, 0.0, 6, 4, 2), _sb_nav_hi, 12, av["color"])
		ab.custom_minimum_size = Vector2(48, 38)
		ab.pressed.connect(func():
			profile.avatar_idx = i
			profile.save_profile()
			_render_current()
		)
		ah.add_child(ab)
	v.add_child(ah)

	# Level & Stats Grid
	var grid := GridContainer.new(); grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8)
	for t in [
		["LEVEL", "LV %d  (%s)" % [profile.level, GTDatabase.rank_for_level(profile.level)]],
		["WINS / PODIUMS", "%d  /  %d" % [profile.wins, profile.podiums]],
		["RACES / LAPS", "%d  /  %d" % [profile.races_completed, profile.laps_completed]],
		["BEST LAP", GTDatabase.fmt_time(profile.overall_best_lap)],
		["WALLET", GTDatabase.fmt_cr(profile.credits)],
		["TOTAL EARNED", GTDatabase.fmt_cr(profile.total_earned_cr)],
		["CARS OWNED", "%d / 7" % profile.owned_cars.size()],
		["PARTS FITTED", "%d / 224" % profile.total_installed_parts()],
	]:
		var tc := PanelContainer.new(); tc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tc.add_theme_stylebox_override("panel", _sb_card)
		var tv := VBoxContainer.new(); tv.add_theme_constant_override("separation", 2)
		tv.add_child(_lbl(t[0], 10, Color(0.62, 0.74, 0.84)))
		tv.add_child(_lbl(t[1], 14, Color(0.98, 0.99, 1.0)))
		tc.add_child(tv); grid.add_child(tc)
	v.add_child(grid)

	var rb := _btn("CONFIRM RESET ALL PROGRESS?" if _reset_armed else "RESET SAVE DATA", _sb_danger, _sb_danger, 12)
	rb.pressed.connect(func():
		if not _reset_armed:
			_reset_armed = true; _render_profile()
		else:
			_reset_armed = false
			profile.reset_profile()
			car_selected.emit(profile.active_car)
			_toast("Profile reset to 25,000 CR starter.", Color(1.0, 0.74, 0.30))
			_render_current()
	)
	v.add_child(rb)


func _render_settings() -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -390; card.offset_right = 390
	card.offset_top = -258; card.offset_bottom = 282
	card.add_theme_stylebox_override("panel", _sb_panel)
	screen_layer.add_child(card)

	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 11); card.add_child(v)
	v.add_child(_lbl("VISUAL QUALITY TIER  (MOBILE & DESKTOP)", 15, Color(0.32, 0.96, 0.72)))

	var qh := HBoxContainer.new(); qh.add_theme_constant_override("separation", 10); v.add_child(qh)
	for raw_tier in GTDatabase.QUALITY_TIERS:
		var tier := str(raw_tier)
		var qi: Dictionary = GTDatabase.QUALITY_INFO[tier]
		var sel: bool = (profile.quality_tier == tier)
		var qb := PanelContainer.new(); qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.add_theme_stylebox_override("panel", _sb_card_hi if sel else _sb_card)
		var qv := VBoxContainer.new(); qv.add_theme_constant_override("separation", 4); qb.add_child(qv)
		qv.add_child(_lbl(str(qi["label"]), 20, Color(0.28, 1.0, 0.68) if sel else Color(0.96, 0.99, 1.0)))
		qv.add_child(_lbl(str(qi["tag"]), 10, Color(1.0, 0.84, 0.30)))
		var qd := _lbl(str(qi["desc"]), 10, Color(0.76, 0.84, 0.90))
		qd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; qv.add_child(qd)
		var btn_q := _btn("ACTIVE ✓" if sel else "SELECT", _sb_nav_hi if sel else _sb_nav, _sb_play_hov, 12)
		btn_q.pressed.connect(func():
			profile.quality_tier = tier
			profile.save_profile()
			settings_changed.emit()
			_toast("Applied %s visual quality!" % str(qi["label"]), Color(0.42, 0.96, 1.0))
			_render_current()
		)
		qv.add_child(btn_q)
		qh.add_child(qb)

	v.add_child(_lbl("STEERING CONTROLS", 15, Color(0.32, 0.96, 0.72)))

	var ch := HBoxContainer.new(); ch.add_theme_constant_override("separation", 10); v.add_child(ch)
	var ctrl_opts := [
		["arrows", "ARROWS (◀ ▶)", "Instant corner steer pads + Nitro/Brake"],
		["tap", "TAP SIDES", "Asphalt 8 style: tap left/right screen"],
		["wheel", "STEER WHEEL", "Compact wheel: tap side or drag ±135°"],
	]
	for co in ctrl_opts:
		var cid := str(co[0])
		var sel_c: bool = (profile.control_mode == cid)
		var cb := PanelContainer.new(); cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.add_theme_stylebox_override("panel", _sb_card_hi if sel_c else _sb_card)
		var cv := VBoxContainer.new(); cv.add_theme_constant_override("separation", 3); cb.add_child(cv)
		cv.add_child(_lbl(str(co[1]), 14, Color(0.28, 1.0, 0.68) if sel_c else Color(0.96, 0.99, 1.0)))
		cv.add_child(_lbl(str(co[2]), 10, Color(0.76, 0.84, 0.90)))
		var btn_c := _btn("ACTIVE ✓" if sel_c else "SELECT", _sb_nav_hi if sel_c else _sb_nav, _sb_play_hov, 11)
		btn_c.pressed.connect(func():
			profile.control_mode = cid
			profile.save_profile()
			settings_changed.emit()
			_toast("Controls: %s" % str(co[1]), Color(0.42, 0.96, 1.0))
			_render_current()
		)
		cv.add_child(btn_c)
		ch.add_child(cb)

	v.add_child(_lbl("GAMEPLAY & DISPLAY", 15, Color(0.32, 0.96, 0.72)))

	var fps_chk := CheckButton.new()
	fps_chk.text = "Show Live FPS Counter"
	fps_chk.button_pressed = profile.show_fps
	fps_chk.toggled.connect(func(on: bool):
		profile.show_fps = on; profile.save_profile(); settings_changed.emit()
	)
	v.add_child(fps_chk)

	var ag_chk := CheckButton.new()
	ag_chk.text = "Auto-Gas ON (hides gas pedal when enabled)"
	ag_chk.button_pressed = profile.auto_gas_default
	ag_chk.toggled.connect(func(on: bool):
		profile.auto_gas_default = on; profile.save_profile(); settings_changed.emit()
	)
	v.add_child(ag_chk)

	var fov_row := HBoxContainer.new(); fov_row.add_theme_constant_override("separation", 12)
	var fov_l := _lbl("Camera FOV: %d°" % int(profile.camera_fov), 13, Color(0.92, 0.96, 1.0))
	fov_l.custom_minimum_size = Vector2(140, 0)
	var fov_s := HSlider.new(); fov_s.min_value = 38; fov_s.max_value = 62; fov_s.step = 1; fov_s.value = profile.camera_fov
	fov_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fov_s.value_changed.connect(func(val: float):
		profile.camera_fov = val; fov_l.text = "Camera FOV: %d°" % int(val)
		profile.save_profile(); settings_changed.emit()
	)
	fov_row.add_child(fov_l); fov_row.add_child(fov_s); v.add_child(fov_row)

	var vol_row := HBoxContainer.new(); vol_row.add_theme_constant_override("separation", 12)
	var vol_l := _lbl("Audio Volume: %d%%" % int(profile.sfx_volume * 100), 13, Color(0.92, 0.96, 1.0))
	vol_l.custom_minimum_size = Vector2(140, 0)
	var vol_s := HSlider.new(); vol_s.min_value = 0; vol_s.max_value = 100; vol_s.step = 5; vol_s.value = profile.sfx_volume * 100
	vol_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_s.value_changed.connect(func(val: float):
		profile.sfx_volume = val / 100.0; vol_l.text = "Audio Volume: %d%%" % int(val)
		profile.save_profile()
	)
	vol_row.add_child(vol_l); vol_row.add_child(vol_s); v.add_child(vol_row)


func show_results(payload: Dictionary) -> void:
	visible = true
	active_screen = "results"
	_build_top_bar()
	_clear(screen_layer)

	var dim := ColorRect.new(); dim.set_anchors_preset(Control.PRESET_FULL_RECT); dim.color = Color(0.01, 0.02, 0.04, 0.68)
	screen_layer.add_child(dim)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -380; card.offset_right = 380
	card.offset_top = -255; card.offset_bottom = 265
	card.add_theme_stylebox_override("panel", _sb_panel)
	screen_layer.add_child(card)

	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); card.add_child(v)
	var place := int(payload.get("place", 1))
	var pcol := Color(1.0, 0.84, 0.22) if place == 1 else (Color(0.84, 0.90, 0.96) if place == 2 else (Color(0.92, 0.60, 0.34) if place == 3 else Color(0.45, 0.84, 1.0)))
	var htop := HBoxContainer.new()
	htop.add_child(_lbl(GTDatabase.ordinal(place) + " PLACE", 34, pcol))
	var hsp := Control.new(); hsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; htop.add_child(hsp)
	var lvl_txt := "+%d XP%s" % [int(payload.get("xp_earned", 0)), ("  •  LEVEL UP!" if bool(payload.get("leveled_up", false)) else "")]
	htop.add_child(_lbl(lvl_txt, 16, Color(0.32, 1.0, 0.72)))
	v.add_child(htop)

	# Full 6-Car Standings Table
	var st_p := PanelContainer.new(); st_p.add_theme_stylebox_override("panel", _sb_card)
	var stv := VBoxContainer.new(); stv.add_theme_constant_override("separation", 3); st_p.add_child(stv)
	for ent in payload.get("standings", []):
		var is_loc := bool(ent.get("is_local", false))
		var r := HBoxContainer.new()
		var col := Color(0.28, 1.0, 0.68) if is_loc else Color(0.86, 0.92, 0.96)
		var pos_l := _lbl("%d." % int(ent.get("position", 1)), 13, col); pos_l.custom_minimum_size = Vector2(28, 0)
		var nm_l := _lbl(str(ent.get("name", "")) + ("  (YOU)" if is_loc else ""), 13, col); nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var car_l := _lbl(str(ent.get("car_name", "")), 12, Color(0.68, 0.78, 0.86)); car_l.custom_minimum_size = Vector2(180, 0)
		var ft := float(ent.get("finish_time", 0.0))
		var t_l := _lbl(GTDatabase.fmt_time(ft) if ft > 0.0 else "RACING", 12, col); t_l.custom_minimum_size = Vector2(90, 0); t_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(pos_l); r.add_child(nm_l); r.add_child(car_l); r.add_child(t_l)
		stv.add_child(r)
	v.add_child(st_p)

	# Payout Breakdown
	var bd_p := PanelContainer.new(); bd_p.add_theme_stylebox_override("panel", _sb_card)
	var bv := VBoxContainer.new(); bv.add_theme_constant_override("separation", 3); bd_p.add_child(bv)
	for it in payload.get("breakdown", []):
		var r := HBoxContainer.new()
		r.add_child(_lbl(str(it[0]), 12, Color(0.82, 0.90, 0.94)))
		var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(sp)
		r.add_child(_lbl("+" + GTDatabase.fmt_cr(int(it[1])), 12, Color(1.0, 0.86, 0.30)))
		bv.add_child(r)
	v.add_child(bd_p)

	var tr := HBoxContainer.new()
	tr.add_child(_lbl("TOTAL REWARD", 16, Color(0.98, 0.99, 1.0)))
	var sp2 := Control.new(); sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tr.add_child(sp2)
	tr.add_child(_lbl("+" + GTDatabase.fmt_cr(int(payload.get("total_cr", 0))), 22, Color(0.28, 1.0, 0.68)))
	v.add_child(tr)

	var br := HBoxContainer.new(); br.add_theme_constant_override("separation", 10)
	var again := _btn("RACE AGAIN  ▶", _sb_play, _sb_play_hov, 14, Color(0.02, 0.10, 0.06))
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL; again.custom_minimum_size = Vector2(0, 48)
	again.pressed.connect(func(): start_race_requested.emit(str(payload.get("mode", "race3"))))
	var tun := _btn("TUNING", _sb_nav, _sb_nav_hi, 14); tun.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tun.custom_minimum_size = Vector2(0, 48)
	tun.pressed.connect(func(): _go("tuning"))
	var hm := _btn("HOME", _sb_nav, _sb_nav_hi, 14); hm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hm.custom_minimum_size = Vector2(0, 48)
	hm.pressed.connect(func(): _go("home"))
	br.add_child(again); br.add_child(tun); br.add_child(hm)
	v.add_child(br)
	menu_visibility_changed.emit(true)
