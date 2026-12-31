extends SceneTree

var main_node: Node
var is_mobile := false
var batch_mode := ""
var out_dir := "/home/antigravity/apex_pass_export/renders_superbird_game"
var frame_idx := 0
var shot_idx := 0
var active_jobs: Array = []

var jobs := [
	{"name": "superbird_start_puddle.png", "s": -10.0, "lat": 1.48, "cam": 0, "hud": true, "ctrl": true, "drift": false},
	{"name": "superbird_front_3q.png", "s": 18.0, "lat": 1.48, "cam": 2, "hud": false, "ctrl": false, "drift": false},
	{"name": "superbird_rear_detail.png", "s": 18.0, "lat": 1.48, "cam": 1, "hud": false, "ctrl": false, "drift": false},
	{"name": "superbird_wheel_stance.png", "s": 18.0, "lat": 1.48, "cam": 4, "hud": false, "ctrl": false, "drift": false},
	{"name": "superbird_drift_puddle2.png", "s": 830.0, "lat": -0.8, "cam": 3, "hud": true, "ctrl": true, "drift": true, "spd": 42.0, "steer": 0.94, "frames": 72},
]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--mobile":
			is_mobile = true
		elif a.begins_with("--batch="):
			batch_mode = a.substr(8)
	if is_mobile:
		out_dir = "/home/antigravity/apex_pass_export/renders_superbird_mobile"
	if batch_mode == "polish":
		active_jobs = [jobs[1], jobs[3], jobs[4]]
	elif batch_mode == "ultra":
		active_jobs = [jobs[0], jobs[1], jobs[2]]
	else:
		active_jobs = jobs
	DirAccess.make_dir_recursive_absolute(out_dir)
	var gd_path := out_dir + "/.gdignore"
	if not FileAccess.file_exists(gd_path):
		var f := FileAccess.open(gd_path, FileAccess.WRITE)
		if f: f.close()
	main_node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main_node.set("active_car", "superbird")
	root.add_child(main_node)


func _setup_job(j: Dictionary) -> void:
	main_node.call("_set_active_car", "superbird")
	main_node.call("_set_hud_visible", bool(j["hud"]))
	main_node.call("_set_controls_visible", bool(j["ctrl"]))
	if bool(j["drift"]):
		main_node.call("_simulate_drift_demo", float(j["s"]), float(j["lat"]), float(j["spd"]), float(j["steer"]), int(j["frames"]), int(j["cam"]))
	else:
		main_node.call("_move_and_view", float(j["s"]), float(j["lat"]), int(j["cam"]))


func _process(_delta: float) -> bool:
	frame_idx += 1
	if frame_idx == 2:
		_setup_job(active_jobs[shot_idx])
	if frame_idx == 4:
		var img: Image = root.get_viewport().get_texture().get_image()
		if img:
			var prefix := "mobile_" if is_mobile else ""
			var p := out_dir + "/" + prefix + str(active_jobs[shot_idx]["name"])
			img.save_png(p)
			print("SAVED_SUPERBIRD_SHOT: ", p, " (", img.get_width(), "x", img.get_height(), ")")
		shot_idx += 1
		if shot_idx >= active_jobs.size():
			print("ALL_SUPERBIRD_SHOTS_COMPLETE")
			return true
		_setup_job(active_jobs[shot_idx])
		frame_idx = 2
	return false
