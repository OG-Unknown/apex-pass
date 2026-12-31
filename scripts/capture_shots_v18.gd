extends SceneTree

var main_node: Node
var is_mobile := false
var batch_mode := ""
var out_dir := "/home/antigravity/apex_pass_export/renders_v18"
var frame_idx := 0
var shot_idx := 0
var active_jobs: Array = []

var jobs := [
	# Batch A: Start/Puddle 1, Both Cars Front 3/4 (showing planar mirror!), Dry Asphalt Closeup
	{"name": "porsche_start_puddle.png", "car": "porsche", "s": -10.0, "lat": 1.48, "cam": 0, "hud": true, "ctrl": true, "drift": false},
	{"name": "porsche_front_3q.png", "car": "porsche", "s": 18.0, "lat": 1.48, "cam": 2, "hud": false, "ctrl": false, "drift": false},
	{"name": "ferrari_front_3q.png", "car": "ferrari", "s": 18.0, "lat": 1.48, "cam": 2, "hud": false, "ctrl": false, "drift": false},
	{"name": "dry_asphalt_closeup.png", "car": "porsche", "s": 420.0, "lat": 1.2, "cam": 0, "hud": false, "ctrl": false, "drift": false},
	# Batch B: Drift Puddle 2, Drift Puddle 3, Roadside Macro (real CC0 flora!), Aerial Overview
	{"name": "porsche_drift_puddle2.png", "car": "porsche", "s": 830.0, "lat": -0.8, "cam": 3, "hud": true, "ctrl": true, "drift": true, "spd": 38.0, "steer": 0.92, "frames": 68},
	{"name": "ferrari_drift_puddle3.png", "car": "ferrari", "s": 1915.0, "lat": -0.6, "cam": 3, "hud": true, "ctrl": true, "drift": true, "spd": 42.0, "steer": 0.96, "frames": 72},
	{"name": "nature_roadside_detail.png", "car": "porsche", "s": 1240.0, "lat": -1.5, "cam": 5, "hud": false, "ctrl": false, "drift": false},
	{"name": "aerial_full_circuit.png", "car": "porsche", "s": 18.0, "lat": 1.48, "cam": 99, "hud": false, "ctrl": false, "drift": false},
]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--mobile":
			is_mobile = true
		elif a.begins_with("--batch="):
			batch_mode = a.substr(8)
	if is_mobile:
		out_dir = "/home/antigravity/apex_pass_export/renders_v18_mobile"
	if batch_mode == "a":
		active_jobs = jobs.slice(0, 4)
	elif batch_mode == "b":
		active_jobs = jobs.slice(4, jobs.size())
	elif batch_mode == "quick":
		active_jobs = [jobs[0], jobs[1], jobs[6], jobs[4]]
	elif batch_mode == "nature":
		active_jobs = [jobs[6]]
	elif batch_mode == "mirror":
		active_jobs = [jobs[0], jobs[1], jobs[2]]
	elif batch_mode == "check":
		active_jobs = [jobs[0], jobs[1], jobs[6], jobs[4], jobs[7]]
	else:
		active_jobs = jobs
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
		return true
	frame_idx += 1
	if frame_idx == 2:
		_setup_job(active_jobs[shot_idx])
	# Wait 2 full settle frames so SubViewport planar mirror renders fresh frame cleanly!
	if frame_idx == 4:
		var jname := str(active_jobs[shot_idx]["name"])
		var img: Image = root.get_viewport().get_texture().get_image()
		if img:
			var prefix := "mobile_" if is_mobile else ""
			var p: String = out_dir + "/" + prefix + jname
			img.save_png(p)
			print("SAVED_V18_SHOT: ", p, " (", img.get_width(), "x", img.get_height(), ")")
		shot_idx += 1
		if shot_idx >= active_jobs.size():
			print("ALL_V18_SHOTS_COMPLETE")
			return true
		_setup_job(active_jobs[shot_idx])
		frame_idx = 2
	return false
