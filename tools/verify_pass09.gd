extends SceneTree

const SHOT_DIR := "D:/apex-pass-main/apex-pass-main/build_shots/pass_09_landmarks_parallax_polish/"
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
var _mot_spd_min := 9999.0
var _mot_spd_max := 0.0

var _allcar_idx := 0


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="):
			_mode = a.substr(5)
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)


func _clean_quit(code: int = 0) -> void:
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


func _audit_tree() -> void:
	var colliders := 0
	var car_surfs := 0
	var car_tris := 0
	var tun_draws := 0
	var tun_tris := 0
	var canyon_draws := 0
	var canyon_tris := 0
	var landmark_draws := 0
	var landmark_tris := 0
	var prop_draws := 0
	var prop_tris := 0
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
				car_surfs += sc; car_tris += tris
			elif nm.begins_with("Tunnel_"):
				tun_draws += sc; tun_tris += tris
			elif nm.begins_with("Bridge") or nm == "GantryMesh" or nm == "GrandstandMesh" or nm.begins_with("StartComplex") or nm.begins_with("Gantry") or nm.begins_with("Grandstand"):
				landmark_draws += sc; landmark_tris += tris
			elif nm.begins_with("Canyon") or nm.begins_with("Boulders_") or nm.begins_with("DesertScrub_"):
				canyon_draws += sc; canyon_tris += tris
			else:
				prop_draws += sc; prop_tris += tris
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
					canyon_draws += 1; canyon_tris += tris * mm.instance_count
				else:
					prop_draws += 1; prop_tris += tris * mm.instance_count
		for ch in n.get_children():
			stk.append(ch)
	print("AUDIT_COLLIDERS=", colliders)
	print("AUDIT_SPLIT car_surfs=%d car_tris=%d | tunnel=%d/%d | landmarks=%d/%d | canyon=%d/%d | props=%d/%d" % [
		car_surfs, car_tris, tun_draws, tun_tris, landmark_draws, landmark_tris,
		canyon_draws, canyon_tris, prop_draws, prop_tris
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


func _tick_bench(dt: float, hold_s: float, hold_spd: float, hold_nit: bool, target_frames: int = 55) -> bool:
	_place_car(hold_s, hold_spd, hold_nit)
	_bench_frames += 1
	if _bench_frames > 14:
		_bench_dt_sum += dt
		_bench_draws = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		_bench_prims = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if _bench_frames >= 14 + target_frames:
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
	match _mode:
		"motion_on": return _run_motion(delta, true)
		"motion_off": return _run_motion(delta, false)
		"garage": return _run_garage_bench(delta)
		"parallax": return _run_parallax_shot(delta)
		"bench": return _run_bench_only(delta)
		"allcars": return _run_all_cars(delta)
		"diag": return _run_diag(delta)
		_: return _run_shots_main(delta)


func _run_shots_main(delta: float) -> bool:
	if _phase == 0:
		_load_track("porsche", false)
		_phase = 1
		return false
	if _phase == 1:
		if not _bind_track(): return false
		_audit_tree()
		_phase = 2
		_frames = 0
		return false
	# Shot 1: Start Gantry + Grandstand + charcoal tarmac + Joshua trees/scrub + full nitro tail!
	if _phase == 2:
		var tl: float = float(_ts.call("get_length"))
		var ss := tl - 36.0
		if _frames == 1: _start_bench("TRACK_START_GANTRY")
		if _tick_bench(delta, ss, 78.0, true, 45):
			_place_car(ss, 78.0, true, 0.0)
			_phase = 3; _frames = 0
		return false
	if _phase == 3:
		var tl: float = float(_ts.call("get_length"))
		_place_car(tl - 36.0, 78.0, true, 0.0)
		if _frames == 6:
			_save_shot("01_start_gantry_grandstand.jpg")
			_phase = 4; _frames = 0
		return false
	# Shot 2: Cable-stayed suspension bridge + deep carved canyon gorge!
	if _phase == 4:
		if _frames == 1: _start_bench("TRACK_BRIDGE_VISTA")
		if _tick_bench(delta, 1042.0, 78.0, true, 45):
			_place_car(1042.0, 78.0, true, 0.0)
			_phase = 5; _frames = 0
		return false
	if _phase == 5:
		_place_car(1042.0, 78.0, true, 0.0)
		if _frames == 6:
			_save_shot("02_bridge_gorge_vista.jpg")
			_phase = 6; _frames = 0
		return false
	# Shot 4: Tunnel hero nitro (verify Pass 08B intact + cleaner 4.85m full-tail framing!)
	if _phase == 6:
		if _frames == 1: _start_bench("TRACK_TUNNEL_NITRO")
		if _tick_bench(delta, 472.0, 88.0, true, 45):
			_place_car(472.0, 88.0, true, 0.0)
			_phase = 7; _frames = 0
		return false
	if _phase == 7:
		_place_car(472.0, 88.0, true, 0.0)
		if _frames == 6:
			_save_shot("04_tunnel_hero_nitro.jpg")
			_phase = 8; _frames = 0
		return false
	# Shot 5: Tunnel portal canyon entrance
	if _phase == 8:
		if _frames == 1: _start_bench("TRACK_TUNNEL_EXIT")
		if _tick_bench(delta, 560.0, 82.0, false, 40):
			_phase = 9; _frames = 0
		return false
	if _phase == 9:
		_place_car(428.0, 62.0, true, 1.8)
		if _frames == 6:
			_save_shot("05_tunnel_portal_canyon.jpg")
			_phase = 10; _frames = 0
		return false
	# Shot 6: Close-up angled audit of Bob+Blender lattice gantry, grandstand roof truss, Joshua tree & utility pole!
	if _phase == 10:
		if _frames == 1:
			_ts.set_process(false)
			if _hud != null: _hud.visible = false
			var mc := _ts.get_node_or_null("MobileControls") as CanvasLayer
			if mc != null: mc.visible = false
			_ts.call("_update_tunnel_lighting", 0.0)
			_place_car(14.0, 0.0, false, 2.2)
		var c: Vector3 = _ts.call("sample_center", 0.0)
		var r: Vector3 = _ts.call("sample_right", 0.0)
		var f: Vector3 = _ts.call("sample_tangent", 0.0)
		_cam.fov = 60.0
		_cam.look_at_from_position(c + r * 7.8 - f * 25.5 + Vector3.UP * 4.6, c - r * 1.5 + f * 22.0 + Vector3.UP * 6.0, Vector3.UP)
		if _frames == 8:
			_save_shot("06_landmark_closeup_audit.jpg")
		if _frames >= 12:
			print("SHOTS_MAIN_DONE")
			_clean_quit(0)
			return true
		return false
	return false


func _run_parallax_shot(delta: float) -> bool:
	if _phase == 0:
		_load_track("ferrari", false)
		_phase = 1
		return false
	if _phase == 1:
		if not _bind_track(): return false
		_place_car(792.0, 84.0, true, -1.0)
		_phase = 2; _frames = 0
		return false
	if _phase == 2:
		if _frames == 1: _start_bench("TRACK_CANYON_SWEEPER")
		if _tick_bench(delta, 792.0, 84.0, true, 50):
			_place_car(792.0, 84.0, true, -1.0)
			_phase = 3; _frames = 0
		return false
	if _phase == 3:
		_place_car(792.0, 84.0, true, -1.0)
		if _frames == 6:
			_save_shot("03_canyon_highway_parallax.jpg")
			print("PARALLAX_DONE")
			_clean_quit(0)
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
		_start_bench("TRACK_START_GANTRY")
		_phase = 2
		return false
	if _phase == 2:
		var tl: float = float(_ts.call("get_length"))
		if _tick_bench(delta, tl - 36.0, 78.0, true, 60):
			_start_bench("TRACK_BRIDGE_VISTA")
			_phase = 3
		return false
	if _phase == 3:
		if _tick_bench(delta, 1042.0, 78.0, true, 60):
			_start_bench("TRACK_TUNNEL_NITRO")
			_phase = 4
		return false
	if _phase == 4:
		if _tick_bench(delta, 472.0, 88.0, true, 60):
			_start_bench("TRACK_TUNNEL_EXIT")
			_phase = 5
		return false
	if _phase == 5:
		if _tick_bench(delta, 560.0, 82.0, false, 60):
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
		_phase = 1; _frames = 0
		return false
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
		_phase = 1
		return false
	if _phase == 1:
		if not _bind_track(): return false
		_place_car(410.0, 42.0, false, 0.0)
		_phase = 2; _frames = 0
		return false
	if _phase == 2:
		if _frames >= 12:
			_phase = 3; _frames = 0
		return false
	if _phase == 3:
		_car.set("force_nitro", _frames >= 55 and _frames <= 215)
		var cs := float(_car.get("car_s"))
		var spd := float(_car.get("car_speed"))
		var tl: float = float(_ts.call("get_length"))
		var d := (_car as Node3D).global_position.distance_to(_cam.global_position)
		var sp := _cam.unproject_position((_car as Node3D).global_position + Vector3.UP * 0.5)
		_mot_dt_sum += delta
		_mot_dt_max = maxf(_mot_dt_max, delta)
		_mot_spd_min = minf(_mot_spd_min, spd)
		_mot_spd_max = maxf(_mot_spd_max, spd)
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
				mn_y = minf(mn_y, pt.y); mx_y = maxf(mx_y, pt.y)
			var jx := mx_x - mn_x
			var jy := mx_y - mn_y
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


func _run_diag(_delta: float) -> bool:
	if _phase == 0:
		_load_track("porsche", false); _phase = 1; return false
	if _phase == 1:
		if not _bind_track(): return false
		var tl: float = float(_ts.call("get_length"))
		_place_car(tl - 36.0, 78.0, true, 0.0)
		_phase = 2; _frames = 0; return false
	if _phase == 2:
		if _frames == 10:
			var cp := _cam.global_position
			print("--- PER-NODE TRIS ---")
			for ch in _ts.get_children():
				if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
					var m := (ch as MeshInstance3D).mesh
					var t := 0
					for si in range(m.get_surface_count()):
						var arr := m.surface_get_arrays(si)
						if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
							t += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
						elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
							t += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
					print("  MI %-24s vis=%s tris=%d sc=%d" % [String(ch.name), str((ch as MeshInstance3D).visible), t, m.get_surface_count()])
				elif ch is MultiMeshInstance3D and (ch as MultiMeshInstance3D).multimesh != null:
					var mm := (ch as MultiMeshInstance3D).multimesh
					var t := 0
					if mm.mesh != null:
						for si in range(mm.mesh.get_surface_count()):
							var arr := mm.mesh.surface_get_arrays(si)
							if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
								t += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
							elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
								t += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
					print("  MM %-24s vis=%s inst=%d tris_ea=%d tot=%d" % [String(ch.name), str((ch as MultiMeshInstance3D).visible), mm.instance_count, t, t * mm.instance_count])
			print("--- VISIBLE AT START GANTRY (cam=%s) ---" % str(cp))
			var tot_s := 0
			for ch in _ts.get_children():
				if ch is GeometryInstance3D and (ch as GeometryInstance3D).visible:
					var gi := ch as GeometryInstance3D
					var a := gi.get_aabb()
					var dist := (gi.global_position + a.get_center()).distance_to(cp)
					var vr := gi.visibility_range_end
					if vr <= 0.0 or dist <= vr + a.size.length() * 0.5:
						var sc := 1
						if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
							sc = (gi as MeshInstance3D).mesh.get_surface_count()
						print("  VIS %s sc=%d dist=%.0f vr=%.0f" % [String(gi.name), sc, dist, vr])
						tot_s += sc
				elif ch is Node3D and (ch as Node3D).visible:
					for sub in ch.get_children():
						if sub is MeshInstance3D and (sub as MeshInstance3D).visible:
							var smi := sub as MeshInstance3D
							var ssc := smi.mesh.get_surface_count() if smi.mesh != null else 0
							if String(ch.name) != "PlayerCar":
								print("  VIS %s/%s sc=%d" % [String(ch.name), String(smi.name), ssc])
								tot_s += ssc
			print("  NON-CAR VIS SURFS=", tot_s)
			print("  RS_TOTAL_DRAWS=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			print("  RS_TOTAL_PRIMS=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			_place_car(1042.0, 78.0, true, 0.0)
			_phase = 3; _frames = 0; return false
		return false
	if _phase == 3:
		if _frames == 10:
			var cp := _cam.global_position
			print("--- VISIBLE AT BRIDGE VISTA (cam=%s) ---" % str(cp))
			var tot_s := 0
			for ch in _ts.get_children():
				if ch is GeometryInstance3D and (ch as GeometryInstance3D).visible:
					var gi := ch as GeometryInstance3D
					var a := gi.get_aabb()
					var dist := (gi.global_position + a.get_center()).distance_to(cp)
					var vr := gi.visibility_range_end
					if vr <= 0.0 or dist <= vr + a.size.length() * 0.5:
						var sc := 1
						if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
							sc = (gi as MeshInstance3D).mesh.get_surface_count()
						print("  VIS %s sc=%d dist=%.0f vr=%.0f" % [String(gi.name), sc, dist, vr])
						tot_s += sc
				elif ch is Node3D and (ch as Node3D).visible:
					for sub in ch.get_children():
						if sub is MeshInstance3D and (sub as MeshInstance3D).visible:
							var smi := sub as MeshInstance3D
							var ssc := smi.mesh.get_surface_count() if smi.mesh != null else 0
							if String(ch.name) != "PlayerCar":
								print("  VIS %s/%s sc=%d" % [String(ch.name), String(smi.name), ssc])
								tot_s += ssc
			print("  NON-CAR VIS SURFS=", tot_s)
			print("  RS_TOTAL_DRAWS=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			print("  RS_TOTAL_PRIMS=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			_clean_quit(0); return true
		return false
	return false


func _run_all_cars(_delta: float) -> bool:
	if _phase == 0:
		_load_track(ALL_CARS[_allcar_idx], false)
		_phase = 1; _frames = 0
		return false
	if _phase == 1:
		if not _bind_track(): return false
		_place_car(24.0, 62.0, true, 0.0)
		_phase = 2; _frames = 0
		return false
	if _phase == 2:
		if _frames >= 6:
			var cid: String = ALL_CARS[_allcar_idx]
			var flames: Array = _car.get("_flames")
			var ao: MeshInstance3D = _car.get("_ao_quad") as MeshInstance3D
			var ao_sz := (ao.mesh as QuadMesh).size if (ao != null and ao.mesh is QuadMesh) else Vector2.ZERO
			var ex_ok := flames.size() >= 2
			var ao_ok := ao_sz.x > 1.5 and ao_sz.y > 3.5
			print("ALLCAR %s | flames=%d ex_ok=%s | ao_quad=(%.2fx%.2f) ao_ok=%s" % [
				cid, flames.size(), str(ex_ok), ao_sz.x, ao_sz.y, str(ao_ok)
			])
			_allcar_idx += 1
			if _allcar_idx >= ALL_CARS.size():
				print("ALL_CARS_DONE")
				_clean_quit(0)
				return true
			_phase = 0; _frames = 0
		return false
	return false
