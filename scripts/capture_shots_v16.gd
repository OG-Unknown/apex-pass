extends SceneTree

var main_node: Node
var is_mobile := false
var batch_mode := ""
var only_name := ""
var out_dir := "/home/antigravity/apex_pass_export/renders_v16"
var frame_idx := 0
var shot_idx := 0
var active_jobs: Array = []

var ultra_jobs := [
	# Batch A: Porsche 911 Carrera 4S (all angles + controls + real drift FX)
	{"name": "porsche_start_controls.png", "car": "porsche", "s": -10.0, "lat": 1.48, "cam": 0, "hud": true, "ctrl": true, "drift": false},
	{"name": "porsche_detail_rear.png", "car": "porsche", "s": 18.0, "lat": 1.48, "cam": 1, "hud": false, "ctrl": false, "drift": false},
	{"name": "porsche_front_3q.png", "car": "porsche", "s": 18.0, "lat": 1.48, "cam": 2, "hud": false, "ctrl": false, "drift": false},
	{"name": "porsche_drift_action.png", "car": "porsche", "s": 830.0, "lat": -0.8, "cam": 3, "hud": true, "ctrl": true, "drift": true, "spd": 38.0, "steer": 0.92, "frames": 68},
	# Batch B: Ferrari 458 Spider + Track Overview
	{"name": "ferrari_detail_rear.png", "car": "ferrari", "s": 18.0, "lat": 1.48, "cam": 1, "hud": false, "ctrl": false, "drift": false},
	{"name": "ferrari_front_3q.png", "car": "ferrari", "s": 18.0, "lat": 1.48, "cam": 2, "hud": false, "ctrl": false, "drift": false},
	{"name": "ferrari_drift_action.png", "car": "ferrari", "s": 1915.0, "lat": -0.6, "cam": 3, "hud": true, "ctrl": true, "drift": true, "spd": 42.0, "steer": 0.96, "frames": 72},
	{"name": "aerial_full_circuit.png", "car": "porsche", "s": 18.0, "lat": 1.48, "cam": 99, "hud": false, "ctrl": false, "drift": false},
]

var mobile_jobs := [
	{"name": "mobile_porsche_controls.png", "car": "porsche", "s": -10.0, "lat": 1.48, "cam": 0, "hud": true, "ctrl": true, "drift": false},
	{"name": "mobile_porsche_drift.png", "car": "porsche", "s": 830.0, "lat": -0.8, "cam": 3, "hud": true, "ctrl": true, "drift": true, "spd": 38.0, "steer": 0.92, "frames": 68},
	{"name": "mobile_porsche_detail.png", "car": "porsche", "s": 18.0, "lat": 1.48, "cam": 1, "hud": false, "ctrl": false, "drift": false},
	{"name": "mobile_ferrari_detail.png", "car": "ferrari", "s": 18.0, "lat": 1.48, "cam": 1, "hud": false, "ctrl": false, "drift": false},
]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--mobile":
			is_mobile = true
		elif a.begins_with("--batch="):
			batch_mode = a.substr(8)
		elif a.begins_with("--only="):
			only_name = a.substr(7)
	if is_mobile:
		out_dir = "/home/antigravity/apex_pass_export/renders_v16_mobile"
	var base_jobs: Array = mobile_jobs if is_mobile else ultra_jobs
	if only_name != "":
		var want := only_name.split(",")
		for j in base_jobs:
			if str(j["name"]) in want:
				active_jobs.append(j)
	elif not is_mobile and batch_mode == "a":
		active_jobs = base_jobs.slice(0, 4)
	elif not is_mobile and batch_mode == "b":
		active_jobs = base_jobs.slice(4, base_jobs.size())
	else:
		active_jobs = base_jobs
	DirAccess.make_dir_recursive_absolute(out_dir)
	var gd_path := out_dir + "/.gdignore"
	if not FileAccess.file_exists(gd_path):
		var f := FileAccess.open(gd_path, FileAccess.WRITE)
		if f: f.close()
	main_node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main_node)


func _setup_job(j: Dictionary) -> void:
	main_node.call("_set_active_car", str(j["car"]))
	main_node.call("_set_hud_visible", bool(j["hud"]))
	main_node.call("_set_controls_visible", bool(j["ctrl"]))
	if bool(j["drift"]):
		main_node.call("_simulate_drift_demo", float(j["s"]), float(j["lat"]), float(j["spd"]), float(j["steer"]), int(j["frames"]), int(j["cam"]))
	else:
		main_node.call("_move_and_view", float(j["s"]), float(j["lat"]), int(j["cam"]))


func _process(_delta: float) -> bool:
	if active_jobs.is_empty():
		print("NO_V16_SHOTS")
		return true
	frame_idx += 1
	if frame_idx == 2:
		_setup_job(active_jobs[shot_idx])
	if frame_idx == 6:
		var img: Image = root.get_viewport().get_texture().get_image()
		if img:
			var p: String = out_dir + "/" + str(active_jobs[shot_idx]["name"])
			img.save_png(p)
			print("SAVED_V16_SHOT: ", p, " (", img.get_width(), "x", img.get_height(), ")")
		shot_idx += 1
		if shot_idx >= active_jobs.size():
			print("ALL_V16_SHOTS_COMPLETE")
			return true
		_setup_job(active_jobs[shot_idx])
		frame_idx = 2
	return false
