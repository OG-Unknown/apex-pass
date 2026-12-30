extends SceneTree

var main_node: Node
var is_mobile := false
var batch_mode := ""
var only_name := ""
var out_dir := "/home/antigravity/apex_pass/renders_v15"
var frame_idx := 0
var shot_idx := 0
var active_jobs: Array = []

var ultra_jobs := [
	{"name": "start_finish_hud.png", "s": -10.0, "lat": 1.48, "cam": 0, "hud": true},
	{"name": "hairpin_switchback.png", "s": 880.0, "lat": 1.48, "cam": 3, "hud": false},
	{"name": "summit_ridge_vista.png", "s": 1950.0, "lat": 1.48, "cam": 3, "hud": false},
	{"name": "aerial_full_circuit.png", "s": 18.0, "lat": 1.48, "cam": 99, "hud": false},
	{"name": "front_3q_mountains.png", "s": 18.0, "lat": 1.48, "cam": 2, "hud": false},
]

var mobile_jobs := [
	{"name": "mobile_start_hud.png", "s": -10.0, "lat": 1.48, "cam": 0, "hud": true},
	{"name": "mobile_detail_rear.png", "s": 18.0, "lat": 1.48, "cam": 1, "hud": false},
	{"name": "mobile_front_mountains.png", "s": 18.0, "lat": 1.48, "cam": 2, "hud": false},
	{"name": "mobile_summit_vista.png", "s": 1950.0, "lat": 1.48, "cam": 3, "hud": false},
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
		out_dir = "/home/antigravity/apex_pass/renders_v15_mobile"
	var base_jobs: Array = mobile_jobs if is_mobile else ultra_jobs
	if only_name != "":
		var wanted: PackedStringArray = only_name.split(",")
		for j in base_jobs:
			if str(j["name"]) in wanted:
				active_jobs.append(j)
	elif not is_mobile and batch_mode == "a":
		active_jobs = base_jobs.slice(0, 3)
	elif not is_mobile and batch_mode == "b":
		active_jobs = base_jobs.slice(3, base_jobs.size())
	else:
		active_jobs = base_jobs
	DirAccess.make_dir_recursive_absolute(out_dir)
	main_node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main_node)


func _process(_delta: float) -> bool:
	var jobs: Array = active_jobs
	if jobs.is_empty():
		print("NO_MATCHING_V15_SHOTS")
		return true
	frame_idx += 1
	if frame_idx == 2:
		var j: Dictionary = jobs[shot_idx]
		main_node.call("_set_hud_visible", bool(j["hud"]))
		main_node.call("_move_and_view", j["s"], j["lat"], j["cam"])
	if frame_idx == 5:
		var img: Image = root.get_viewport().get_texture().get_image()
		if img:
			var j2: Dictionary = jobs[shot_idx]
			var p: String = out_dir + "/" + str(j2["name"])
			img.save_png(p)
			print("SAVED_V15_SHOT: ", p, " (", img.get_width(), "x", img.get_height(), ")")
		shot_idx += 1
		if shot_idx >= jobs.size():
			print("ALL_V15_SHOTS_COMPLETE")
			return true
		var jn: Dictionary = jobs[shot_idx]
		main_node.call("_set_hud_visible", bool(jn["hud"]))
		main_node.call("_move_and_view", jn["s"], jn["lat"], jn["cam"])
		frame_idx = 2
	return false
