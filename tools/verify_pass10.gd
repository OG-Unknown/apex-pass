extends SceneTree

const SHOT_DIR := "D:/apex-pass-main/apex-pass-main/build_shots/pass_10_race_lods_ai_hud_drift/"
const ALL_CARS := ["porsche", "ferrari", "db12", "m4", "corvette", "sc18", "superbird"]

var _frames := 0
var _phase := 0
var _mode := "shots"
var _ts: Node = null
var _car: Node = null
var _cam: Camera3D = null
var _hud: CanvasLayer = null

var _bench_name := ""
var _bench_frames := 0
var _bench_dt_sum := 0.0
var _bench_draws := 0
var _bench_prims := 0

var _mot_prev_s := -1.0
var _mot_back := 0
var _mot_stalls := 0
var _mot_ds_min := 9999.0
var _mot_ds_max := 0.0
var _mot_dists: Array[float] = []
var _mot_d_steady: Array[float] = []
var _mot_proj: Array[Vector2] = []
var _mot_dt_sum := 0.0
var _mot_dt_max := 0.0

var _lod_idx := 0
var _ferrari_check: Node3D = null


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="):
			_mode = a.substr(5)
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)


func _clean_quit(code: int = 0) -> void:
	if _ferrari_check != null and is_instance_valid(_ferrari_check):
		_ferrari_check.free()
	_ferrari_check = null
	_ts = null
	_car = null
	_cam = null
	_hud = null
	quit(code)


func _load_track(car_id: String, vsync: bool) -> void:
	var gs := root.get_node_or_null("GameState")
	if gs != null:
		gs.set("selected_car", car_id)
		gs.set("vsync_enabled", vsync)
		gs.set("auto_gas_default", true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	var err := change_scene_to_file("res://reboot/scenes/track_sandbox.tscn")
	if err != OK:
		print("SCENE_LOAD_ERR=", err)
		_clean_quit(1)


func _bind_track() -> bool:
	_ts = current_scene
	if _ts == null: return false
	_car = _ts.get("player_car") as Node
	_cam = _ts.get("chase_cam") as Camera3D
	_hud = _ts.get("hud") as CanvasLayer
	return _car != null and _cam != null


func _save_shot(fname: String) -> void:
	await RenderingServer.frame_post_draw
	var vp := root.get_texture()
	if vp == null: return
	var img := vp.get_image()
	if img != null:
		img.save_jpg(SHOT_DIR + fname, 0.92)
		print("SAVED_SHOT ", fname, " ", img.get_width(), "x", img.get_height())
		img = null


func _count_node_mesh(root_n: Node) -> Vector2i:
	var surfs := 0
	var tris := 0
	var stk: Array[Node] = [root_n]
	while not stk.is_empty():
		var n: Node = stk.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).visible and (n as MeshInstance3D).mesh != null:
			var m := (n as MeshInstance3D).mesh
			surfs += m.get_surface_count()
			for si in range(m.get_surface_count()):
				var arr := m.surface_get_arrays(si)
				if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
					tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
					tris += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		for ch in n.get_children():
			stk.append(ch)
	return Vector2i(surfs, tris)


func _audit_tree() -> void:
	var colliders := 0
	var stk: Array[Node] = [_ts]
	while not stk.is_empty():
		var n: Node = stk.pop_back()
		if n is StaticBody3D or n is RigidBody3D or n is Area3D or n is CollisionShape3D:
			colliders += 1
		for ch in n.get_children():
			stk.append(ch)
	var p_stats := _count_node_mesh(_car)
	var ai_list: Array = _ts.get("ai_racers")
	var ai_s := 0; var ai_t := 0
	for ai in ai_list:
		if ai != null:
			var s2 := _count_node_mesh(ai)
			ai_s += s2.x; ai_t += s2.y
	print("AUDIT_COLLIDERS=%d | PLAYER_LOD1 surfs=%d tris=%d | AI_5_TOTAL count=%d surfs=%d tris=%d" % [
		colliders, p_stats.x, p_stats.y, ai_list.size(), ai_s, ai_t
	])


func _place_pack(player_s: float, player_lat: float, spd: float, nitro: bool, drift: bool, offsets: Array) -> void:
	var tl: float = float(_ts.call("get_length"))
	var ps := fmod(player_s, tl)
	if ps < 0.0: ps += tl
	_car.set("car_s", ps)
	_car.set("car_lat", player_lat)
	_car.set("car_speed", spd)
	_car.set("car_heading", deg_to_rad(-16.0) if drift else 0.0)
	_car.set("drift_active", drift)
	_car.set("force_drift", drift)
	_car.set("drift_dir", -1.0 if drift else 0.0)
	_car.set("drift_angle", deg_to_rad(-16.0) if drift else 0.0)
	_car.set("drift_meters", 48.6 if drift else 0.0)
	_car.set("steer_val", -0.65 if drift else 0.0)
	_car.set("force_nitro", nitro)
	_car.set("nitro_active", nitro)
	_car.set("nitro_blend", 1.0 if nitro else 0.0)
	_car.set("nitro_charge", 0.78 if nitro else 0.64)
	_car.call("_snap_to_track")
	# Sync player plasma nitro exhaust cones, speed wisps & desert dust wisps for deterministic shots
	var pfl: Array = _car.get("_flames")
	var pfm: Array = _car.get("_flame_mats")
	for k in range(pfl.size()):
		var fmi: MeshInstance3D = pfl[k]
		if is_instance_valid(fmi):
			fmi.visible = nitro
			if nitro:
				var st_z := clampf(spd / 85.0, 0.55, 1.12)
				fmi.scale = Vector3(1.06, 1.06, 2.68 * st_z)
				if k < pfm.size() and pfm[k] != null:
					(pfm[k] as ShaderMaterial).set_shader_parameter("intensity", 1.24)
					(pfm[k] as ShaderMaterial).set_shader_parameter("backfire", 0.0)
	var pw: Array = _car.get("_wisps")
	for k in range(pw.size()):
		var wmi: MeshInstance3D = pw[k]
		if is_instance_valid(wmi):
			wmi.visible = nitro
			if nitro:
				wmi.scale = Vector3(0.85, 1.35, 1.0)
				var wm := wmi.material_override as StandardMaterial3D
				if wm != null: wm.albedo_color = Color(0.68, 0.90, 1.0, 0.26)
	var pdw: Array = _car.get("_dust_wisps")
	var hi_spd := clampf((spd * 3.6 - 235.0) / 70.0, 0.0, 1.0)
	for k in range(pdw.size()):
		var dmi: MeshInstance3D = pdw[k]
		if is_instance_valid(dmi):
			dmi.visible = (nitro and hi_spd > 0.05)
			if dmi.visible:
				var dm := dmi.material_override as StandardMaterial3D
				if dm != null: dm.albedo_color = Color(0.96, 0.78, 0.52, hi_spd * 0.22)
				dmi.scale = Vector3(lerpf(0.75, 1.15, hi_spd), lerpf(0.7, 1.35, hi_spd), 1.0)

	var ai_list: Array = _ts.get("ai_racers")
	for i in range(mini(ai_list.size(), offsets.size())):
		var off: Dictionary = offsets[i]
		var ai: Node = ai_list[i]
		var as_pos := fmod(player_s + float(off["ds"]), tl)
		if as_pos < 0.0: as_pos += tl
		ai.set("car_s", as_pos)
		ai.set("car_lat", float(off["lat"]))
		ai.set("car_speed", spd * float(off.get("sm", 1.0)))
		ai.set("car_heading", 0.0)
		var anit := bool(off.get("nitro", false))
		ai.set("nitro_active", anit)
		ai.set("nitro_blend", 1.0 if anit else 0.0)
		var fl: Array = ai.get("_flames")
		for k in range(fl.size()):
			var fmi: MeshInstance3D = fl[k]
			if is_instance_valid(fmi):
				fmi.visible = anit
				if anit:
					fmi.scale = Vector3(0.95, 0.95, 2.05)
					var fm := fmi.material_override as ShaderMaterial
					if fm != null: fm.set_shader_parameter("intensity", 1.15)
		ai.call("snap_to_track")

	_ts.call("_update_tunnel_lighting", ps)
	_ts.call("_snap_camera")


func _start_bench(nm: String) -> void:
	_bench_name = nm
	_bench_frames = 0
	_bench_dt_sum = 0.0
	_bench_draws = 0
	_bench_prims = 0


func _tick_bench(dt: float, target_frames: int = 50) -> bool:
	_bench_frames += 1
	if _bench_frames > 12:
		_bench_dt_sum += dt
		_bench_draws = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		_bench_prims = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if _bench_frames >= 12 + target_frames:
		var avg_ms := (_bench_dt_sum / float(target_frames)) * 1000.0
		var fps := 1000.0 / maxf(0.01, avg_ms)
		var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
		print("BENCH %s | %.1f FPS | %.2f ms | draws=%d | prims=%.1fK | VRAM=%.1f MB" % [
			_bench_name, fps, avg_ms, _bench_draws, float(_bench_prims) / 1000.0, vram_mb
		])
		return true
	return false


func _process(delta: float) -> bool:
	_frames += 1
	match _mode:
		"lods": return _run_lod_audit()
		"bench": return _run_bench(delta)
		"garage": return _run_garage_bench(delta)
		"motion_on": return _run_motion(delta, true)
		"motion_off": return _run_motion(delta, false)
		"lodcheck": return _run_lod_quality_shot(delta)
		_: return _run_shots(delta)


func _free_car_clean(n: Node) -> void:
	if n == null or not is_instance_valid(n):
		return
	var stk: Array[Node] = [n]
	while not stk.is_empty():
		var cur: Node = stk.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					mi.set_surface_override_material(s, null)
		for ch in cur.get_children():
			stk.append(ch)
	n.free()


func _run_lod_audit() -> bool:
	if _phase == 0:
		var gs := root.get_node_or_null("GameState")
		if gs == null: return false
		var v0 := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
		print("LOD_AUDIT_BASE_VRAM=%.1f MB" % v0)
		for cid in ALL_CARS:
			var h: Node3D = gs.call("instantiate_hero_car", cid, true, false)
			var hs := _count_node_mesh(h)
			_free_car_clean(h)
			var l1: Node3D = gs.call("instantiate_track_car", cid, false, false)
			var l1s := _count_node_mesh(l1)
			var w1 := 0
			for wk in ["FL", "FR", "RL", "RR"]:
				if l1.find_child("Wheel_" + wk, true, false) != null: w1 += 1
			_free_car_clean(l1)
			var l2: Node3D = gs.call("instantiate_track_car", cid, true, false)
			var l2s := _count_node_mesh(l2)
			var w2 := 0
			for wk in ["FL", "FR", "RL", "RR"]:
				if l2.find_child("Wheel_" + wk, true, false) != null: w2 += 1
			_free_car_clean(l2)
			print("LOD_CAR %-10s | HERO=%2d/%6d | LOD1=%2d/%6d (w=%d) | LOD2=%2d/%6d (w=%d)" % [
				cid, hs.x, hs.y, l1s.x, l1s.y, w1, l2s.x, l2s.y, w2
			])
		var v1 := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
		print("LOD_AUDIT_END_VRAM=%.1f MB (delta=%.1f MB)" % [v1, v1 - v0])
		_clean_quit(0)
		return true
	return false


func _run_shots(delta: float) -> bool:
	if _phase == 0:
		_load_track("porsche", false)
		_phase = 1; return false
	if _phase == 1:
		if not _bind_track(): return false
		_audit_tree()
		_ts.call("start_race_immediately")
		_ts.set_process(false)
		if _hud != null: _hud.call("set_perf_visible", true)
		_phase = 2; _frames = 0; return false

	var tl: float = float(_ts.call("get_length"))
	var grid_offs := [
		{"ds": 16.5, "lat": -3.2, "nitro": false}, # P1
		{"ds": 13.0, "lat":  3.2, "nitro": false}, # P2
		{"ds": 8.5,  "lat": -0.6, "nitro": false}, # P3
		{"ds": 5.0,  "lat":  4.1, "nitro": false}, # P4
		{"ds": -3.5, "lat":  2.8, "nitro": false}, # P6
	]
	if _phase == 2:
		_place_pack(tl - 24.5, -2.8, 0.0, false, false, grid_offs)
		_ts.call("_set_gantry_pods_state", 3, false)
		_cam.fov = 60.0
		var p: Vector3 = (_car as Node3D).global_position
		var b: Basis = (_car as Node3D).global_transform.basis
		_cam.look_at_from_position(p + b.z * 6.35 + Vector3.UP * 2.28 + b.x * -0.45, p - b.z * 14.5 + Vector3.UP * 1.15, Vector3.UP)
		if _hud != null:
			_hud.call("update_race_hud", 5, 6, 1, 2, 0.0, false, 0.0)
			_hud.call("update_telemetry", 0.0, 1, 0.78, false, delta)
			_hud.call("show_banner", "3", Color(1.0, 0.24, 0.16), 2.0, 108)
		if _frames == 1: _start_bench("RACE_START_GRID_6CARS")
		if _tick_bench(delta, 40):
			_phase = 3; _frames = 0
		return false
	if _phase == 3:
		if _frames == 4:
			_save_shot("01_race_start_grid_6cars.jpg")
			if _hud != null: _hud.call("clear_banner")
			_phase = 4; _frames = 0
		return false

	# Shot 2: Canyon drift overtake with glowing nitro pickup + tire smoke + rivals ahead!
	var canyon_offs := [
		{"ds": 22.0, "lat":  2.4, "nitro": false},
		{"ds": 13.0, "lat": -2.8, "nitro": true},
		{"ds": 31.0, "lat":  0.4, "nitro": false},
		{"ds": 44.0, "lat": -1.6, "nitro": false},
		{"ds": -9.0, "lat":  2.2, "nitro": false},
	]
	if _phase == 4:
		if _frames == 1:
			_place_pack(796.0, -1.6, 68.0, false, true, canyon_offs)
			var p: Vector3 = (_car as Node3D).global_position
			var b: Basis = (_car as Node3D).global_transform.basis
			var cb_ref := b * Basis(Vector3.UP, deg_to_rad(18.0))
			_cam.look_at_from_position(p + cb_ref.z * 5.15 + Vector3.UP * 1.62, p + (-cb_ref.z) * 7.8 + Vector3.UP * 0.65, Vector3.UP)
			_cam.fov = 59.0
			for _k in range(14):
				_car.call("_update_drift_smoke", 0.038)
			_start_bench("RACE_CANYON_PACK")
		else:
			_car.call("_update_drift_smoke", 0.025)
		if _hud != null:
			_hud.call("update_race_hud", 4, 6, 1, 2, 24.482, true, 48.6)
			_hud.call("update_telemetry", 68.0, 5, 0.68, false, delta)
			if _frames == 2:
				_hud.call("push_callout", "OVERTAKE!", "4/6 POS", Color(0.28, 0.96, 1.0), 4.0)
		if _tick_bench(delta, 40):
			_phase = 5; _frames = 0
		return false
	if _phase == 5:
		_car.call("_update_drift_smoke", 0.016)
		if _frames == 4:
			_save_shot("02_canyon_drift_overtake.jpg")
			_phase = 6; _frames = 0
		return false

	# Shot 3: Tunnel pack nitro (315+ km/h + rival firing boost ahead inside warm-sodium tunnel!)
	var tun_offs := [
		{"ds": 16.0, "lat":  2.8, "nitro": true},
		{"ds": 34.0, "lat": -2.2, "nitro": false},
		{"ds": 50.0, "lat":  1.5, "nitro": true},
		{"ds": -8.0, "lat":  2.6, "nitro": false},
		{"ds": 68.0, "lat": -0.8, "nitro": false},
	]
	if _phase == 6:
		if _frames == 1:
			if _hud != null: _hud.call("clear_callouts")
			_place_pack(478.0, -1.8, 89.5, true, false, tun_offs)
			_cam.fov = 69.0
			if _hud != null:
				_hud.call("update_race_hud", 3, 6, 1, 2, 16.245, false, 0.0)
				_hud.call("update_telemetry", 89.5, 7, 0.84, true, delta)
			_start_bench("RACE_TUNNEL_PACK")
		if _tick_bench(delta, 40):
			_phase = 7; _frames = 0
		return false
	if _phase == 7:
		if _frames == 4:
			_save_shot("03_tunnel_pack_nitro.jpg")
			_phase = 8; _frames = 0
		return false

	# Shot 4: Bridge pack vista across H-frame suspension bridge over carved sandstone gorge!
	var br_offs := [
		{"ds": 19.0, "lat":  2.6, "nitro": true},
		{"ds": 9.5,  "lat": -3.1, "nitro": false},
		{"ds": 38.0, "lat":  0.5, "nitro": false},
		{"ds": 54.0, "lat": -2.0, "nitro": false},
		{"ds": -9.0, "lat":  1.8, "nitro": false},
	]
	if _phase == 8:
		if _frames == 1:
			if _hud != null: _hud.call("clear_callouts")
			_place_pack(1048.0, 0.2, 82.0, true, false, br_offs)
			_cam.fov = 66.0
			if _hud != null:
				_hud.call("update_race_hud", 2, 6, 1, 2, 34.812, false, 0.0)
				_hud.call("update_telemetry", 82.0, 6, 0.72, true, delta)
			_start_bench("RACE_BRIDGE_PACK")
		if _tick_bench(delta, 40):
			_phase = 9; _frames = 0
		return false
	if _phase == 9:
		if _frames == 4:
			_save_shot("04_bridge_pack_vista.jpg")
			_phase = 10; _frames = 0
		return false

	# Shot 6: Race Finish Results Overlay
	if _phase == 10:
		if _frames == 1:
			_place_pack(18.0, -1.2, 22.0, false, false, grid_offs)
			_hud.call("set_perf_visible", false)
			_hud.call("update_telemetry", 22.0, 2, 0.85, false, delta)
			_hud.call("show_results", 1, 61.428, 29.815, 334.0, 214.0)
			var p: Vector3 = (_car as Node3D).global_position
			_cam.look_at_from_position(p + Vector3(3.8, 2.0, 5.8), p + Vector3.UP * 0.72, Vector3.UP)
			_cam.fov = 50.0
		if _frames == 6:
			_save_shot("06_race_finish_results.jpg")
			print("SHOTS_MAIN_DONE")
			_clean_quit(0)
			return true
		return false
	return false


func _run_lod_quality_shot(_delta: float) -> bool:
	if _phase == 0:
		_load_track("porsche", false)
		_phase = 1; return false
	if _phase == 1:
		if not _bind_track(): return false
		_ts.set_process(false)
		if _hud != null: _hud.visible = false
		var mc := _ts.get_node_or_null("MobileControls") as CanvasLayer
		if mc != null: mc.visible = false
		var ai_list: Array = _ts.get("ai_racers")
		for ai in ai_list:
			if ai != null: ai.visible = false
		_place_pack(12.0, -1.95, 0.0, false, false, [])
		# Place Ferrari LOD1 side-by-side right next to Porsche LOD1!
		var gs := root.get_node_or_null("GameState")
		_ferrari_check = gs.call("instantiate_track_car", "ferrari", false, false) as Node3D
		_ferrari_check.name = "FerrariLOD1Check"
		_ts.add_child(_ferrari_check)
		var c: Vector3 = _ts.call("sample_center", 12.0)
		var rt: Vector3 = _ts.call("sample_right", 12.0)
		var f: Vector3 = _ts.call("sample_tangent", 12.0)
		var u: Vector3 = _ts.call("sample_up", 12.0)
		_ferrari_check.global_transform = Transform3D(Basis.looking_at(f, u), c + rt * 1.95 + u * 0.02)
		var fs := _count_node_mesh(_ferrari_check)
		print("LODCHECK_FERRARI pos=%s children=%d surfs=%d tris=%d vis=%s" % [
			str(_ferrari_check.global_position), _ferrari_check.get_child_count(), fs.x, fs.y, str(_ferrari_check.visible)
		])
		# Crisp rear-3/4 close-up framing BOTH Porsche 911 LOD1 (left) and Ferrari 458 LOD1 (right)!
		_cam.fov = 56.0
		_cam.look_at_from_position(c + rt * 0.25 - f * 7.6 + Vector3.UP * 1.72, c + f * 0.4 + Vector3.UP * 0.65, Vector3.UP)
		_ts.call("_update_tunnel_lighting", 12.0)
		_phase = 2; _frames = 0; return false
	if _phase == 2:
		if _frames == 8:
			_save_shot("05_lod1_car_quality_check.jpg")
		if _frames >= 14:
			print("LODCHECK_DONE")
			_clean_quit(0)
			return true
		return false
	return false


func _run_bench(delta: float) -> bool:
	if _phase == 0:
		_load_track("porsche", false)
		_phase = 1; return false
	if _phase == 1:
		if not _bind_track(): return false
		_audit_tree()
		_ts.call("start_race_immediately")
		_ts.set_process(false)
		var tl: float = float(_ts.call("get_length"))
		_place_pack(tl - 23.5, -2.6, 0.0, false, false, [
			{"ds": 15.5, "lat": -3.1}, {"ds": 12.0, "lat": 3.1},
			{"ds": 8.0, "lat": -3.1}, {"ds": 4.5, "lat": 3.1}, {"ds": -4.0, "lat": 3.1},
		])
		_start_bench("RACE_START_GRID_6CARS")
		_phase = 2; return false
	if _phase == 2:
		if _tick_bench(delta, 55):
			_place_pack(796.0, -1.6, 74.0, true, true, [
				{"ds": 22.0, "lat": 2.4}, {"ds": 13.0, "lat": -2.8, "nitro": true},
				{"ds": 31.0, "lat": 0.4}, {"ds": 44.0, "lat": -1.6}, {"ds": -9.0, "lat": 2.2},
			])
			_start_bench("RACE_CANYON_PACK")
			_phase = 3
		return false
	if _phase == 3:
		if _tick_bench(delta, 55):
			_place_pack(1048.0, 0.2, 82.0, true, false, [
				{"ds": 19.0, "lat": 2.6, "nitro": true}, {"ds": 9.5, "lat": -3.1},
				{"ds": 38.0, "lat": 0.5}, {"ds": 54.0, "lat": -2.0}, {"ds": -9.0, "lat": 1.8},
			])
			_start_bench("RACE_BRIDGE_PACK")
			_phase = 4
		return false
	if _phase == 4:
		if _tick_bench(delta, 55):
			_place_pack(478.0, -1.8, 89.5, true, false, [
				{"ds": 16.0, "lat": 2.8, "nitro": true}, {"ds": 34.0, "lat": -2.2},
				{"ds": 50.0, "lat": 1.5, "nitro": true}, {"ds": -8.0, "lat": 2.6}, {"ds": 68.0, "lat": -0.8},
			])
			_start_bench("RACE_TUNNEL_PACK")
			_phase = 5
		return false
	if _phase == 5:
		if _tick_bench(delta, 55):
			_clean_quit(0)
			return true
		return false
	return false


func _run_garage_bench(delta: float) -> bool:
	if _phase == 0:
		var gs := root.get_node_or_null("GameState")
		if gs != null:
			gs.set("selected_car", "porsche")
			gs.set("vsync_enabled", false)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		change_scene_to_file("res://reboot/scenes/garage_main.tscn")
		_phase = 1; _frames = 0; return false
	if _phase == 1:
		_bench_frames += 1
		if _bench_frames > 20:
			_bench_dt_sum += delta
			_bench_draws = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			_bench_prims = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if _bench_frames >= 80:
			var avg_ms := (_bench_dt_sum / 60.0) * 1000.0
			var fps := 1000.0 / maxf(0.01, avg_ms)
			var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
			print("BENCH GARAGE_HOME_PORSCHE | %.1f FPS | %.2f ms | draws=%d | prims=%.1fK | VRAM=%.1f MB" % [
				fps, avg_ms, _bench_draws, float(_bench_prims) / 1000.0, vram_mb
			])
			_clean_quit(0)
			return true
		return false
	return false


func _run_motion(delta: float, vsync: bool) -> bool:
	if _phase == 0:
		_load_track("porsche", vsync)
		_phase = 1; return false
	if _phase == 1:
		if not _bind_track(): return false
		_ts.call("start_race_immediately")
		_place_pack(410.0, 0.0, 42.0, false, false, [
			{"ds": 18.0, "lat":  3.6, "nitro": false},
			{"ds": 28.0, "lat": -3.6, "nitro": true},
			{"ds": 40.0, "lat":  3.8, "nitro": false},
			{"ds": -10.0, "lat": 3.4, "nitro": false},
			{"ds": 55.0, "lat": -3.8, "nitro": false},
		])
		_phase = 2; _frames = 0; return false
	if _phase == 2:
		if _frames >= 12:
			_phase = 3; _frames = 0
		return false
	if _phase == 3:
		_car.set("force_nitro", _frames >= 55 and _frames <= 215)
		var cs := float(_car.get("car_s"))
		var tl: float = float(_ts.call("get_length"))
		var d := (_car as Node3D).global_position.distance_to(_cam.global_position)
		var sp := _cam.unproject_position((_car as Node3D).global_position + Vector3.UP * 0.5)
		_mot_dt_sum += delta
		_mot_dt_max = maxf(_mot_dt_max, delta)
		_mot_dists.append(d)
		if _frames >= 110 and _frames <= 190:
			_mot_d_steady.append(d)
			_mot_proj.append(sp)
		if _mot_prev_s >= 0.0:
			var ds := cs - _mot_prev_s
			if ds < -tl * 0.5: ds += tl
			if ds < -0.001: _mot_back += 1
			elif ds < 0.05: _mot_stalls += 1
			_mot_ds_min = minf(_mot_ds_min, ds)
			_mot_ds_max = maxf(_mot_ds_max, ds)
		_mot_prev_s = cs
		if _frames >= 240:
			var max_d2 := 0.0
			for i in range(1, _mot_dists.size() - 1):
				max_d2 = maxf(max_d2, absf(_mot_dists[i + 1] - 2.0 * _mot_dists[i] + _mot_dists[i - 1]))
			var max_d2_st := 0.0
			for i in range(1, _mot_d_steady.size() - 1):
				max_d2_st = maxf(max_d2_st, absf(_mot_d_steady[i + 1] - 2.0 * _mot_d_steady[i] + _mot_d_steady[i - 1]))
			var mn_x := 99999.0; var mx_x := -99999.0
			var mn_y := 99999.0; var mx_y := -99999.0
			for pt in _mot_proj:
				mn_x = minf(mn_x, pt.x); mx_x = maxf(mx_x, pt.x)
				mn_y = minf(mn_y, pt.y); mx_y = maxf(mn_y, pt.y)
			var jx := mx_x - mn_x; var jy := mx_y - mn_y
			var jdiag := sqrt(jx * jx + jy * jy)
			var avg_ms := (_mot_dt_sum / 240.0) * 1000.0
			print("MOTION %s | %.1f FPS | avg_dt=%.2f ms | max_dt=%.2f ms | backward=%d | stalls=%d | ds=%.4f/%.4f | max_d2_all=%.5f m | max_d2_steady=%.5f m | proj_jitter=(%.2f, %.2f) diag=%.2f px" % [
				"VSYNC_ON" if vsync else "VSYNC_OFF", 1000.0 / maxf(0.01, avg_ms), avg_ms, _mot_dt_max * 1000.0,
				_mot_back, _mot_stalls, _mot_ds_min, _mot_ds_max, max_d2, max_d2_st, jx, jy, jdiag
			])
			_clean_quit(0)
			return true
		return false
	return false
