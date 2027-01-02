extends SceneTree

var main_node: Node
var phase := 0
var tick := 0
var start_s := 0.0
var start_lat := 0.0
var start_h := 0.0
var failures: Array[String] = []
var check_mode := "audit"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--verify":
			check_mode = "verify"
	main_node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main_node)


func _reset_straight(auto_gas: bool, ctrl_mode: String = "arrows") -> void:
	var p = main_node.get("gt_profile")
	if p != null:
		p.auto_gas_default = auto_gas
		p.control_mode = ctrl_mode
		p.quality_tier = "medium"
	main_node.set("no_countdown_cli", true)
	main_node.set("demo_physics_mode", false)
	main_node.set("show_touch_controls", true)
	main_node.call("_on_gt_start_race", "freeroam")
	main_node.set("countdown_stage", -1)
	main_node.set("countdown_timer", 0.0)
	main_node.set("auto_gas_enabled", auto_gas)
	var tc = main_node.get("touch_controls")
	if tc != null:
		tc.call("set_auto_gas", auto_gas)
		tc.call("set_control_mode", ctrl_mode)
	main_node.call("_place_car_on_track", 18.0, 0.0)
	main_node.set("car_speed", 30.0)
	var h := float(main_node.get("car_heading"))
	main_node.set("car_vel", Vector3(-sin(h), 0.0, -cos(h)) * 30.0)
	start_s = float(main_node.get("car_s"))
	start_lat = float(main_node.get("car_lat"))
	start_h = h


func _step_n(n: int, dt: float = 1.0 / 60.0) -> void:
	var tc = main_node.get("touch_controls")
	for _i in range(n):
		if tc != null:
			tc.call("_process", dt)
		main_node.call("_process", dt)


func _send_touch(idx: int, pos: Vector2, pressed: bool) -> void:
	var tc = main_node.get("touch_controls")
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = pos
	ev.pressed = pressed
	tc.call("_input", ev)


func _send_drag(idx: int, pos: Vector2) -> void:
	var tc = main_node.get("touch_controls")
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = pos
	tc.call("_input", ev)


func _send_mouse_btn(pos: Vector2, pressed: bool) -> void:
	var tc = main_node.get("touch_controls")
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.pressed = pressed
	tc.call("_input", ev)


func _count_scene_meshes() -> void:
	var total_mi := 0
	var total_mmi := 0
	var total_tris := 0
	var by_parent: Dictionary = {}
	var stack: Array = [main_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.visible and mi.mesh != null:
				total_mi += 1
				var t := 0
				for s in range(mi.mesh.get_surface_count()):
					var arr := mi.mesh.surface_get_arrays(s)
					if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
						t += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
					elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
						t += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
				total_tris += t
				var key := str(mi.get_parent().name)
				by_parent[key] = int(by_parent.get(key, 0)) + 1
		elif n is MultiMeshInstance3D:
			var mmi := n as MultiMeshInstance3D
			if mmi.visible and mmi.multimesh != null and mmi.multimesh.mesh != null:
				total_mmi += 1
				var per_t := 0
				var mm := mmi.multimesh
				for s in range(mm.mesh.get_surface_count()):
					var arr := mm.mesh.surface_get_arrays(s)
					if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
						per_t += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
					elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
						per_t += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
				var cnt := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
				print("  MMI: %-28s inst=%4d  tris/inst=%5d  total=%8d" % [mmi.name, cnt, per_t, cnt * per_t])
				total_tris += cnt * per_t
		for ch in n.get_children():
			stack.append(ch)
	print("SCENE_MESH_AUDIT: visible_MI=%d visible_MMI=%d est_raw_tris=%d" % [total_mi, total_mmi, total_tris])
	var keys := by_parent.keys()
	keys.sort_custom(func(a, b): return int(by_parent[a]) > int(by_parent[b]))
	for i in range(mini(10, keys.size())):
		print("  MI_GROUP: %-28s count=%d" % [keys[i], int(by_parent[keys[i]])])


func _assert_cond(ok: bool, msg: String) -> void:
	print(("  [PASS] " if ok else "  [FAIL] ") + msg)
	if not ok:
		failures.append(msg)


var _started := false


func _process(_delta: float) -> bool:
	tick += 1
	if tick < 2 or _started:
		return false
	_started = true
	_run_tests()
	return false


func _run_tests() -> void:
	print("=== STEERING & SCENE AUDIT (%s) ===" % check_mode)
	var tc = main_node.get("touch_controls")
	_count_scene_meshes()

	# TEST 1: Zero input on straightaway -> MUST go straight (zero self-turning!)
	_reset_straight(true, "arrows")
	_step_n(30)
	var d_lat_zero := float(main_node.get("car_lat")) - start_lat
	var d_h_zero := wrapf(float(main_node.get("car_heading")) - start_h, -PI, PI)
	var d_s_zero := float(main_node.get("car_s")) - start_s
	print("TEST 1 (Zero input, auto_gas=ON): d_s=%.2fm d_lat=%.3fm d_h=%.4frad spd=%.1f" % [d_s_zero, d_lat_zero, d_h_zero, float(main_node.get("car_speed"))])
	_assert_cond(absf(d_lat_zero) < 0.15, "Straightaway zero-input lateral drift < 0.15m (got %.3f)" % d_lat_zero)
	_assert_cond(absf(d_h_zero) < 0.01, "Straightaway zero-input heading drift < 0.01rad (got %.4f)" % d_h_zero)
	_assert_cond(d_s_zero > 10.0, "Auto-gas accelerates car forward (got d_s=%.2f)" % d_s_zero)

	# TEST 2: Arrow LEFT touch button
	_reset_straight(true, "arrows")
	var al_pos: Vector2 = tc.get("arrow_left_btn").get_global_rect().get_center()
	_send_touch(0, al_pos, true)
	_step_n(30)
	var d_lat_l := float(main_node.get("car_lat")) - start_lat
	var d_h_l := wrapf(float(main_node.get("car_heading")) - start_h, -PI, PI)
	_send_touch(0, al_pos, false)
	print("TEST 2 (Arrow LEFT touch): pos=%s d_lat=%.3fm d_h=%.4frad steer=%.3f" % [al_pos, d_lat_l, d_h_l, float(main_node.get("car_steer_angle"))])
	_assert_cond(d_lat_l < -1.0 and d_h_l > 0.08, "Arrow LEFT turns car LEFT (d_lat=%.3f, d_h=%.4f)" % [d_lat_l, d_h_l])

	# TEST 3: Arrow RIGHT touch button
	_reset_straight(true, "arrows")
	var ar_pos: Vector2 = tc.get("arrow_right_btn").get_global_rect().get_center()
	_send_touch(0, ar_pos, true)
	_step_n(30)
	var d_lat_r := float(main_node.get("car_lat")) - start_lat
	var d_h_r := wrapf(float(main_node.get("car_heading")) - start_h, -PI, PI)
	_send_touch(0, ar_pos, false)
	print("TEST 3 (Arrow RIGHT touch): pos=%s d_lat=%.3fm d_h=%.4frad steer=%.3f" % [ar_pos, d_lat_r, d_h_r, float(main_node.get("car_steer_angle"))])
	_assert_cond(d_lat_r > 1.0 and d_h_r < -0.08, "Arrow RIGHT turns car RIGHT (d_lat=%.3f, d_h=%.4f)" % [d_lat_r, d_h_r])

	# TEST 4: Wheel TAP left side (without drag!)
	_reset_straight(true, "wheel")
	var wc: Vector2 = tc.get("wheel_rect").get_global_rect().get_center()
	var w_left := wc + Vector2(-70.0, 0.0)
	_send_touch(0, w_left, true)
	_step_n(30)
	var d_lat_wl := float(main_node.get("car_lat")) - start_lat
	var d_h_wl := wrapf(float(main_node.get("car_heading")) - start_h, -PI, PI)
	_send_touch(0, w_left, false)
	print("TEST 4 (Wheel TAP LEFT): pos=%s d_lat=%.3fm d_h=%.4frad" % [w_left, d_lat_wl, d_h_wl])
	_assert_cond(d_lat_wl < -0.8 and d_h_wl > 0.06, "Wheel TAP LEFT steers LEFT (d_lat=%.3f, d_h=%.4f)" % [d_lat_wl, d_h_wl])

	# TEST 5: Wheel DRAG right
	_reset_straight(true, "wheel")
	wc = tc.get("wheel_rect").get_global_rect().get_center()
	_send_touch(0, wc, true)
	_send_drag(0, wc + Vector2(95.0, 0.0))
	_step_n(30)
	var d_lat_wd := float(main_node.get("car_lat")) - start_lat
	var d_h_wd := wrapf(float(main_node.get("car_heading")) - start_h, -PI, PI)
	_send_touch(0, wc + Vector2(95.0, 0.0), false)
	print("TEST 5 (Wheel DRAG RIGHT): d_lat=%.3fm d_h=%.4frad" % [d_lat_wd, d_h_wd])
	_assert_cond(d_lat_wd > 0.8 and d_h_wd < -0.06, "Wheel DRAG RIGHT steers RIGHT (d_lat=%.3f, d_h=%.4f)" % [d_lat_wd, d_h_wd])

	# TEST 6: Simulated emulate_mouse_from_touch on AUTO GAS button (touch + mouse button in same tap!)
	_reset_straight(true, "arrows")
	var ag_pos: Vector2 = tc.get("auto_btn").get_global_rect().get_center()
	_send_touch(0, ag_pos, true)
	_send_mouse_btn(ag_pos, true)
	_send_touch(0, ag_pos, false)
	_send_mouse_btn(ag_pos, false)
	var ag_after := bool(tc.get("auto_gas_enabled"))
	print("TEST 6 (AUTO GAS tap w/ emulated mouse): before=true after=%s" % ag_after)
	_assert_cond(not ag_after, "AUTO GAS toggles OFF cleanly even with emulate_mouse_from_touch (after=%s)" % ag_after)

	# TEST 7: Brake slows/stops car
	_reset_straight(true, "arrows")
	var brk_pos: Vector2 = tc.get("brake_rect").get_global_rect().get_center()
	_send_touch(0, brk_pos, true)
	_step_n(60)
	var spd_brk := float(main_node.get("car_speed"))
	_send_touch(0, brk_pos, false)
	print("TEST 7 (Brake pedal): start_spd=30.0 end_spd=%.2f" % spd_brk)
	_assert_cond(spd_brk < 14.0, "Brake pedal slows car strongly (end_spd=%.2f)" % spd_brk)

	# TEST 8: Nitro increases speed above normal
	_reset_straight(true, "arrows")
	main_node.set("nitro_charge", 1.0)
	var nit_pos: Vector2 = tc.get("nitro_btn").get_global_rect().get_center()
	_send_touch(0, nit_pos, true)
	_step_n(60)
	var spd_nit := float(main_node.get("car_speed"))
	var nit_on := bool(main_node.get("nitro_active"))
	_send_touch(0, nit_pos, false)
	_reset_straight(true, "arrows")
	main_node.set("nitro_charge", 1.0)
	_step_n(60)
	var spd_nonit := float(main_node.get("car_speed"))
	print("TEST 8 (Nitro): nitro_spd=%.2f (active=%s) vs base_spd=%.2f" % [spd_nit, nit_on, spd_nonit])
	_assert_cond(spd_nit > spd_nonit + 3.0, "Nitro visibly boosts speed (%.2f vs %.2f)" % [spd_nit, spd_nonit])

	# TEST 9: Keyboard steering (InputEventAction/Key via ui_left/ui_right)
	_reset_straight(true, "arrows")
	Input.action_press("ui_left")
	_step_n(30)
	var d_lat_kl := float(main_node.get("car_lat")) - start_lat
	Input.action_release("ui_left")
	print("TEST 9 (Keyboard ui_left): d_lat=%.3fm" % d_lat_kl)
	_assert_cond(d_lat_kl < -1.0, "Keyboard LEFT turns car LEFT (d_lat=%.3f)" % d_lat_kl)

	# TEST 10: Wall scrape stability (car driving at angle into guardrail must NOT pinball violently!)
	_reset_straight(true, "arrows")
	main_node.call("_place_car_on_track", 20.0, 6.2)
	main_node.set("car_heading", float(main_node.get("car_heading")) - 0.35) # Angled into right wall
	var h_w := float(main_node.get("car_heading"))
	main_node.set("car_speed", 40.0)
	main_node.set("car_vel", Vector3(-sin(h_w), 0.0, -cos(h_w)) * 40.0)
	_step_n(45)
	var end_lat_w := float(main_node.get("car_lat"))
	var end_spd_w := float(main_node.get("car_speed"))
	print("TEST 10 (Wall scrape @ 40m/s angled 20deg): end_lat=%.2f end_spd=%.2f" % [end_lat_w, end_spd_w])
	_assert_cond(end_spd_w > 22.0 and end_lat_w > 4.0, "Guardrail smoothly guides car along wall without stalling/pinballing (lat=%.2f spd=%.2f)" % [end_lat_w, end_spd_w])

	# TEST 11: Real Asphalt 8 Touch Steering Halves (left/right side of screen in Tap mode!)
	if check_mode == "verify":
		_reset_straight(true, "tap")
		_send_touch(0, Vector2(180.0, 360.0), true)
		_step_n(30)
		var d_lat_tl := float(main_node.get("car_lat")) - start_lat
		_send_touch(0, Vector2(180.0, 360.0), false)
		_reset_straight(true, "tap")
		_send_touch(0, Vector2(1100.0, 360.0), true)
		_step_n(30)
		var d_lat_tr := float(main_node.get("car_lat")) - start_lat
		_send_touch(0, Vector2(1100.0, 360.0), false)
		print("TEST 11 (Tap-Screen L/R): left=%.3f right=%.3f" % [d_lat_tl, d_lat_tr])
		_assert_cond(d_lat_tl < -1.0 and d_lat_tr > 1.0, "Tap-to-Steer screen halves steer L/R (%.3f / %.3f)" % [d_lat_tl, d_lat_tr])

		# TEST 12: emulate_mouse_from_touch MUST be true so Godot UI Buttons work on Android touchscreens!
		var emu_on := bool(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch"))
		print("TEST 12 (emulate_mouse_from_touch setting): %s" % emu_on)
		_assert_cond(emu_on, "ProjectSettings emulate_mouse_from_touch is true for Android UI buttons")

		# TEST 13: Emulated mouse event with STALE _last_touch_msec must STILL be ignored by mobile_controls!
		_reset_straight(true, "arrows")
		tc.set("_last_touch_msec", -99999)
		var emu_ev := InputEventMouseButton.new()
		emu_ev.button_index = MOUSE_BUTTON_LEFT
		emu_ev.device = InputEvent.DEVICE_ID_EMULATION
		emu_ev.position = tc.get("auto_btn").get_global_rect().get_center()
		emu_ev.pressed = true
		tc.call("_input", emu_ev)
		emu_ev.pressed = false
		tc.call("_input", emu_ev)
		var ag_stale := bool(tc.get("auto_gas_enabled"))
		print("TEST 13 (DEVICE_ID_EMULATION ignored w/ stale touch): auto_gas=%s" % ag_stale)
		_assert_cond(ag_stale, "mobile_controls ignores DEVICE_ID_EMULATION mouse clicks (auto_gas stays true)")

		# TEST 14: Real Viewport.push_input() click on gt_menu PLAY, GARAGE, OPTIONS buttons!
		var menu = main_node.get("gt_menu")
		if menu != null:
			menu.call("open_menu", "home")
			await process_frame
			await process_frame
			var play_btn: Button = null
			var stack_m: Array = [menu]
			while not stack_m.is_empty():
				var cur: Node = stack_m.pop_back()
				if cur is Button and "PLAY" in (cur as Button).text:
					play_btn = cur as Button
				for ch in cur.get_children():
					stack_m.append(ch)
			var found_play := play_btn != null
			var menu_clicked := false
			if found_play:
				var ppos := play_btn.get_global_rect().get_center()
				var dn := InputEventMouseButton.new()
				dn.button_index = MOUSE_BUTTON_LEFT
				dn.device = InputEvent.DEVICE_ID_EMULATION
				dn.position = ppos
				dn.global_position = ppos
				dn.pressed = true
				root.push_input(dn, true)
				await process_frame
				var up := InputEventMouseButton.new()
				up.button_index = MOUSE_BUTTON_LEFT
				up.device = InputEvent.DEVICE_ID_EMULATION
				up.position = ppos
				up.global_position = ppos
				up.pressed = false
				root.push_input(up, true)
				await process_frame
				menu_clicked = (str(menu.get("active_screen")) == "events")
			print("TEST 14 (gt_menu PLAY emulated touch): found=%s screen=%s" % [found_play, str(menu.get("active_screen"))])
			_assert_cond(menu_clicked, "gt_menu PLAY button opens events screen via emulated touch")

	print("=== STEERING RESULT: %d FAILURES ===" % failures.size())
	for f in failures:
		print("  FAILURE: ", f)
	quit(0 if failures.is_empty() else 1)
