extends SceneTree

const SHOT_DIR := "D:/apex-pass-main/apex-pass-main/build_shots/pass_08b_overnight_tunnel_motion_canyon/"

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

var _mot_samples: Array[Dictionary] = []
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
var _mot_spd_min := 9999.0
var _mot_spd_max := 0.0


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="):
			_mode = a.substr(5)
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)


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
		quit(1)


func _bind_track() -> bool:
	_ts = current_scene
	if _ts == null: return false
	_car = _ts.get("player_car") as Node
	_cam = _ts.get("chase_cam") as Camera3D
	_hud = _ts.get("hud") as CanvasLayer
	return _car != null and _cam != null


func _save_shot(fname: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		img.save_jpg(SHOT_DIR + fname, 0.92)
		print("SAVED_SHOT ", fname, " ", img.get_width(), "x", img.get_height())


func _audit_tree() -> void:
	var colliders := 0
	var car_surfs := 0
	var car_tris := 0
	var tun_draws := 0
	var tun_tris := 0
	var canyon_draws := 0
	var canyon_tris := 0
	var stk: Array[Node] = [_ts]
	while not stk.is_empty():
		var n: Node = stk.pop_back()
		if n is StaticBody3D or n is RigidBody3D or n is Area3D or n is CollisionShape3D:
			colliders += 1
		if n is MeshInstance3D and (n as MeshInstance3D).visible and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			var tris := 0
			var sc := mi.mesh.get_surface_count()
			for si in range(sc):
				var arr := mi.mesh.surface_get_arrays(si)
				if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
					tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
					tris += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			var nm := String(mi.name)
			if _car != null and (_car == mi or _car.is_ancestor_of(mi)):
				car_surfs += sc
				car_tris += tris
			elif nm.begins_with("Tunnel_"):
				tun_draws += sc
				tun_tris += tris
			elif nm.begins_with("Canyon") or nm.begins_with("Boulders_") or nm.begins_with("DesertScrub_"):
				canyon_draws += sc
				canyon_tris += tris
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).visible and (n as MultiMeshInstance3D).multimesh != null:
			var mmi := n as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mm.mesh != null:
				var tris := 0
				for si in range(mm.mesh.get_surface_count()):
					var arr := mm.mesh.surface_get_arrays(si)
					if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
						tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
					elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
						tris += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
				var nm := String(mmi.name)
				if nm.begins_with("Canyon") or nm.begins_with("Boulders_") or nm.begins_with("DesertScrub_"):
					canyon_draws += 1
					canyon_tris += tris * mm.instance_count
		for ch in n.get_children():
			stk.append(ch)
	print("AUDIT_COLLIDERS=", colliders)
	print("AUDIT_SPLIT car_surfs=%d car_tris=%d | tunnel_draws=%d tunnel_tris=%d | canyon_nodes_draws=%d canyon_total_tris=%d" % [
		car_surfs, car_tris, tun_draws, tun_tris, canyon_draws, canyon_tris
	])


func _place_car(s: float, speed: float, nitro: bool, lat: float = 0.0) -> void:
	_car.set("car_s", s)
	_car.set("car_lat", lat)
	_car.set("car_speed", speed)
	_car.set("car_heading", 0.0)
	_car.set("steer_val", 0.0)
	_car.set("force_nitro", nitro)
	_car.set("nitro_active", nitro)
	_car.set("nitro_blend", 1.0 if nitro else 0.0)
	_car.set("nitro_charge", 1.0)
	_car.call("_snap_to_track")
	_ts.call("_update_tunnel_lighting", s)
	_ts.call("_snap_camera")


func _start_bench(nm: String) -> void:
	_bench_name = nm
	_bench_frames = 0
	_bench_dt_sum = 0.0
	_bench_draws = 0
	_bench_prims = 0


func _tick_bench(dt: float, hold_s: float, hold_spd: float, hold_nit: bool, target_frames: int = 60) -> bool:
	_place_car(hold_s, hold_spd, hold_nit)
	_bench_frames += 1
	if _bench_frames > 12:
		_bench_dt_sum += dt
		_bench_draws = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		_bench_prims = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if _bench_frames >= 12 + target_frames:
		var n := float(target_frames)
		var avg_ms := (_bench_dt_sum / n) * 1000.0
		var fps := 1000.0 / maxf(0.01, avg_ms)
		var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
		print("BENCH %s | %.1f FPS | %.2f ms | draws=%d | prims=%.1fK | VRAM=%.1f MB" % [
			_bench_name, fps, avg_ms, _bench_draws, float(_bench_prims) / 1000.0, vram_mb
		])
		return true
	return false


func _process(delta: float) -> bool:
	_frames += 1
	if _mode == "motion_on" or _mode == "motion_off":
		return _run_motion(delta, _mode == "motion_on")
	elif _mode == "garage":
		return _run_garage_bench(delta)
	elif _mode == "sweeper":
		return _run_sweeper_shot(delta)
	elif _mode == "prop":
		return _run_prop_shot(delta)
	elif _mode == "bench_only":
		return _run_bench_only(delta)
	else:
		return _run_shots_and_bench(delta)


func _run_shots_and_bench(delta: float) -> bool:
	if _phase == 0:
		_load_track("porsche", false)
		_phase = 1
		return false
	if _phase == 1:
		if not _bind_track(): return false
		_audit_tree()
		_place_car(472.0, 88.0, true, 0.0)
		_phase = 2
		_frames = 0
		return false
	if _phase == 2:
		if _frames == 1:
			_start_bench("TRACK_TUNNEL_NITRO_s472")
		if _tick_bench(delta, 472.0, 88.0, true, 50):
			_place_car(472.0, 88.0, true, 0.0)
			_phase = 3
			_frames = 0
		return false
	if _phase == 3:
		_place_car(472.0, 88.0, true, 0.0)
		if _frames == 4:
			_save_shot("01_tunnel_hero_nitro.jpg")
			_phase = 4
			_frames = 0
		return false
	if _phase == 4:
		# Shot 2: True tunnel prop close-up (pause TrackSandbox _process and set cam AFTER _place_car!)
		if _frames == 1:
			_ts.set_process(false)
			_place_car(542.0, 52.0, false, -1.6)
			if _hud != null: _hud.visible = false
		var c: Vector3 = _ts.call("sample_center", 476.0)
		var rt: Vector3 = _ts.call("sample_right", 476.0)
		var look_c: Vector3 = _ts.call("sample_center", 495.0)
		var look_rt: Vector3 = _ts.call("sample_right", 495.0)
		_cam.fov = 60.0
		_cam.look_at_from_position(c - rt * 3.8 + Vector3.UP * 2.2, look_c + look_rt * 2.2 + Vector3.UP * 3.4, Vector3.UP)
		_ts.call("_update_tunnel_lighting", 482.0)
		if _frames == 5:
			_save_shot("02_tunnel_prop_closeup.jpg")
		if _frames >= 9:
			if _hud != null: _hud.visible = true
			_ts.set_process(true)
			_phase = 5
			_frames = 0
		return false
	if _phase == 5:
		# Bench tunnel exit approach
		if _frames == 1:
			_start_bench("TRACK_TUNNEL_EXIT_s560")
		if _tick_bench(delta, 560.0, 82.0, false, 45):
			_phase = 6
			_frames = 0
		return false
	if _phase == 6:
		# Shot 3: Tunnel portal entrance framed inside massive 3D sandstone canyon mountain wrap!
		_place_car(428.0, 62.0, true, 1.8)
		_ts.call("_update_tunnel_lighting", 428.0)
		if _frames == 6:
			_save_shot("03_tunnel_portal_canyon.jpg")
			_phase = 7
			_frames = 0
		return false
	if _phase == 7:
		# Shot 5: Suspension bridge desert vista
		if _frames == 1:
			_start_bench("TRACK_BRIDGE_VISTA_s1042")
		if _tick_bench(delta, 1042.0, 78.0, true, 45):
			_place_car(1042.0, 78.0, true, 0.0)
			_phase = 8
			_frames = 0
		return false
	if _phase == 8:
		_place_car(1042.0, 78.0, true, 0.0)
		if _frames == 5:
			_save_shot("05_bridge_desert_vista.jpg")
			_phase = 9
			_frames = 0
		return false
	if _phase == 9:
		# Shot 6: Start/Finish gantry framed by desert canyon cliffs, mesas, grandstand & roaring Nitro!
		var tl: float = float(_ts.call("get_length"))
		var ss := tl - 34.0
		if _frames == 1:
			_start_bench("TRACK_START_GANTRY")
		if _tick_bench(delta, ss, 76.0, true, 45):
			_place_car(ss, 76.0, true, 0.0)
			_phase = 10
			_frames = 0
		return false
	if _phase == 10:
		var tl: float = float(_ts.call("get_length"))
		_place_car(tl - 34.0, 76.0, true, 0.0)
		if _frames == 5:
			_save_shot("06_start_gantry_canyon.jpg")
			print("SHOTS_MAIN_DONE")
			quit(0)
			return true
		return false
	return false


func _run_sweeper_shot(delta: float) -> bool:
	if _phase == 0:
		_load_track("ferrari", false)
		_phase = 1
		return false
	if _phase == 1:
		if not _bind_track(): return false
		_place_car(792.0, 84.0, true, -1.2)
		_phase = 2
		_frames = 0
		return false
	if _phase == 2:
		if _frames == 1:
			_start_bench("TRACK_CANYON_SWEEPER_s792_FERRARI")
		if _tick_bench(delta, 792.0, 84.0, true, 55):
			_place_car(792.0, 84.0, true, -1.2)
			_phase = 3
			_frames = 0
		return false
	if _phase == 3:
		_place_car(792.0, 84.0, true, -1.2)
		if _frames == 5:
			_save_shot("04_canyon_highway_sweeper.jpg")
			print("SWEEPER_DONE")
			quit(0)
			return true
		return false
	return false


func _run_prop_shot(_delta: float) -> bool:
	if _phase == 0:
		_load_track("porsche", false)
		_phase = 1
		return false
	if _phase == 1:
		if not _bind_track(): return false
		_ts.set_process(false)
		_place_car(542.0, 52.0, false, -1.6)
		if _hud != null: _hud.visible = false
		_phase = 2
		_frames = 0
		return false
	if _phase == 2:
		var c: Vector3 = _ts.call("sample_center", 476.0)
		var rt: Vector3 = _ts.call("sample_right", 476.0)
		var look_c: Vector3 = _ts.call("sample_center", 495.0)
		var look_rt: Vector3 = _ts.call("sample_right", 495.0)
		_cam.fov = 60.0
		_cam.look_at_from_position(c - rt * 3.8 + Vector3.UP * 2.2, look_c + look_rt * 2.4 + Vector3.UP * 3.5, Vector3.UP)
		_ts.call("_update_tunnel_lighting", 482.0)
		if _frames == 8:
			_save_shot("02_tunnel_prop_closeup.jpg")
			_phase = 3
			_frames = 0
		return false
	if _phase == 3:
		if _frames >= 4:
			quit(0)
			return true
		return false
	return false


func _run_bench_only(delta: float) -> bool:
	if _phase == 0:
		_load_track("porsche", false)
		_phase = 1
		return false
	if _phase == 1:
		if not _bind_track(): return false
		_audit_tree()
		_start_bench("TRACK_TUNNEL_NITRO_s472")
		_phase = 2
		return false
	if _phase == 2:
		if _tick_bench(delta, 472.0, 88.0, true, 65):
			_start_bench("TRACK_TUNNEL_EXIT_s560")
			_phase = 3
		return false
	if _phase == 3:
		if _tick_bench(delta, 560.0, 82.0, false, 60):
			_start_bench("TRACK_BRIDGE_VISTA_s1042")
			_phase = 4
		return false
	if _phase == 4:
		if _tick_bench(delta, 1042.0, 78.0, true, 60):
			_start_bench("TRACK_START_GANTRY")
			_phase = 5
		return false
	if _phase == 5:
		var tl: float = float(_ts.call("get_length"))
		if _tick_bench(delta, tl - 34.0, 76.0, true, 60):
			quit(0)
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
		_phase = 1
		_frames = 0
		return false
	if _phase == 1:
		_bench_frames += 1
		if _bench_frames > 18:
			_bench_dt_sum += delta
			_bench_draws = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			_bench_prims = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if _bench_frames >= 18 + 50:
			var avg_ms := (_bench_dt_sum / 50.0) * 1000.0
			var fps := 1000.0 / maxf(0.01, avg_ms)
			var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
			print("BENCH GARAGE_HOME_PORSCHE | %.1f FPS | %.2f ms | draws=%d | prims=%.1fK | VRAM=%.1f MB" % [
				fps, avg_ms, _bench_draws, float(_bench_prims) / 1000.0, vram_mb
			])
			quit(0)
			return true
		return false
	return false


func _run_motion(delta: float, vsync: bool) -> bool:
	if _phase == 0:
		_load_track("porsche", vsync)
		_phase = 1
		return false
	if _phase == 1:
		if not _bind_track(): return false
		_place_car(410.0, 40.0, false, 0.0)
		_phase = 2
		_frames = 0
		return false
	if _phase == 2:
		# Warmup 8 frames
		if _frames >= 8:
			_phase = 3
			_frames = 0
			_mot_prev_s = float(_car.get("car_s"))
		return false
	if _phase == 3:
		# 240-frame live drive test: enter tunnel, ignite Nitro frames 55..215, slight steer, exit tunnel!
		var fidx := _frames
		_car.set("force_nitro", fidx >= 55 and fidx <= 215)
		var cs := float(_car.get("car_s"))
		var spd := float(_car.get("car_speed"))
		var cp: Vector3 = _car.global_position
		var dist := _cam.global_position.distance_to(cp)
		var prj := _cam.unproject_position(cp + Vector3.UP * 0.65)
		if fidx > 1:
			var ds := cs - _mot_prev_s
			if ds < -500.0:
				ds += float(_ts.call("get_length"))
			if ds < -0.0001:
				_mot_back += 1
			if ds <= 0.0001:
				_mot_stalls += 1
			_mot_ds_min = minf(_mot_ds_min, ds)
			_mot_ds_max = maxf(_mot_ds_max, ds)
		_mot_prev_s = cs
		_mot_dt_sum += delta
		_mot_dt_max = maxf(_mot_dt_max, delta)
		_mot_spd_min = minf(_mot_spd_min, spd)
		_mot_spd_max = maxf(_mot_spd_max, spd)
		_mot_dists.append(dist)
		if fidx >= 80 and fidx <= 210:
			_mot_d_steady.append(dist)
			_mot_proj.append(prj)
		if fidx >= 240:
			var max_d2_all := 0.0
			for i in range(1, _mot_dists.size() - 1):
				max_d2_all = maxf(max_d2_all, absf(_mot_dists[i + 1] - 2.0 * _mot_dists[i] + _mot_dists[i - 1]))
			var max_d2_st := 0.0
			for i in range(1, _mot_d_steady.size() - 1):
				max_d2_st = maxf(max_d2_st, absf(_mot_d_steady[i + 1] - 2.0 * _mot_d_steady[i] + _mot_d_steady[i - 1]))
			var min_p := Vector2(9999, 9999)
			var max_p := Vector2(-9999, -9999)
			for p in _mot_proj:
				min_p = min_p.min(p)
				max_p = max_p.max(p)
			var jp := max_p - min_p
			var avg_ms := (_mot_dt_sum / 240.0) * 1000.0
			var avg_fps := 1000.0 / maxf(0.01, avg_ms)
			print("MOTION %s | frames=240 | s=%.1f->%.1f | spd=%.1f->%.1f m/s | avg=%.2f ms (%.1f FPS) | max_dt=%.2f ms | backward=%d | stalls=%d | ds=%.4f/%.4f | max_d2_all=%.5f | max_d2_steady=%.5f | proj_jitter=(%.2f, %.2f) diag=%.2f px" % [
				"VSYNC_ON" if vsync else "VSYNC_OFF",
				410.0, cs, _mot_spd_min, _mot_spd_max, avg_ms, avg_fps, _mot_dt_max * 1000.0,
				_mot_back, _mot_stalls, _mot_ds_min, _mot_ds_max, max_d2_all, max_d2_st,
				jp.x, jp.y, jp.length()
			])
			quit(0)
			return true
		return false
	return false
