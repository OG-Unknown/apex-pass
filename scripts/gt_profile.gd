class_name GTProfile
extends RefCounted

## Persistent Apex Pass player profile (user://apex_pass_gt_save.json)
## Tracks Driver Name, Avatar, Level/XP, Wins/Podiums, CR wallet, Garage, 8-Part Upgrades, and Settings/Quality Tier.

const SAVE_PATH := "user://apex_pass_gt_save.json"
const STARTING_CR := 25000

var driver_name := "DRIVER ONE"
var avatar_idx := 0
var xp := 0
var level := 1
var wins := 0
var podiums := 0

var credits := STARTING_CR
var total_earned_cr := STARTING_CR
var owned_cars: Array[String] = ["porsche"]
var active_car := "porsche"
var upgrades: Dictionary = {}
var best_laps: Dictionary = {}
var overall_best_lap := 0.0
var overall_best_race3 := 0.0
var races_completed := 0
var laps_completed := 0
var total_drift_cr := 0

# Game Settings (saved permanently!)
var quality_tier := "medium"       # "low", "medium", "ultra"
var show_fps := false
var auto_gas_default := true       # ON by default (gas pedal hidden when ON; toggle in race or Settings)
var control_mode := "arrows"       # "arrows" (default L/R pads), "tap" (screen halves), or "wheel" (compact tap+drag GT3 wheel)
var camera_fov := 52.0
var sfx_volume := 0.85


func _init() -> void:
	_ensure_defaults()


func _ensure_defaults() -> void:
	if driver_name.strip_edges() == "":
		driver_name = "DRIVER ONE"
	avatar_idx = clampi(avatar_idx, 0, GTDatabase.AVATAR_COLORS.size() - 1)
	level = maxi(1, level)
	if not (quality_tier in GTDatabase.QUALITY_TIERS):
		quality_tier = "medium"
	if control_mode != "wheel" and control_mode != "arrows" and control_mode != "tap":
		control_mode = "arrows"
	if not ("porsche" in owned_cars):
		owned_cars.append("porsche")
	if not GTDatabase.CARS.has(active_car):
		active_car = "porsche"
	for cid in GTDatabase.CAR_ORDER:
		if not upgrades.has(cid) or not (upgrades[cid] is Dictionary):
			upgrades[cid] = {}
		var u: Dictionary = upgrades[cid]
		for pid in GTDatabase.PART_ORDER:
			if not u.has(pid): u[pid] = 0
			u[pid] = clampi(int(u[pid]), 0, 4)
		if not best_laps.has(cid):
			best_laps[cid] = 0.0


func load_profile() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		quality_tier = "medium"
		_ensure_defaults()
		save_profile()
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		_ensure_defaults(); return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		_ensure_defaults(); return
	var d := parsed as Dictionary
	driver_name = str(d.get("driver_name", "DRIVER ONE"))
	avatar_idx = int(d.get("avatar_idx", 0))
	xp = maxi(0, int(d.get("xp", 0)))
	level = maxi(1, int(d.get("level", 1)))
	wins = maxi(0, int(d.get("wins", 0)))
	podiums = maxi(0, int(d.get("podiums", 0)))
	credits = maxi(0, int(d.get("credits", STARTING_CR)))
	total_earned_cr = maxi(credits, int(d.get("total_earned_cr", STARTING_CR)))
	owned_cars.clear()
	for x in d.get("owned_cars", ["porsche"]):
		var cs := str(x)
		if GTDatabase.CARS.has(cs) and not (cs in owned_cars):
			owned_cars.append(cs)
	active_car = str(d.get("active_car", "porsche"))
	upgrades = d.get("upgrades", {})
	best_laps = d.get("best_laps", {})
	overall_best_lap = float(d.get("overall_best_lap", 0.0))
	overall_best_race3 = float(d.get("overall_best_race3", 0.0))
	races_completed = maxi(0, int(d.get("races_completed", 0)))
	laps_completed = maxi(0, int(d.get("laps_completed", 0)))
	total_drift_cr = maxi(0, int(d.get("total_drift_cr", 0)))
	quality_tier = str(d.get("quality_tier", "medium"))
	show_fps = bool(d.get("show_fps", false))
	auto_gas_default = bool(d.get("auto_gas_default", true))
	control_mode = str(d.get("control_mode", "arrows"))
	camera_fov = clampf(float(d.get("camera_fov", 52.0)), 42.0, 68.0)
	sfx_volume = clampf(float(d.get("sfx_volume", 0.85)), 0.0, 1.0)
	_ensure_defaults()


func save_profile() -> void:
	_ensure_defaults()
	var payload := {
		"driver_name": driver_name, "avatar_idx": avatar_idx,
		"xp": xp, "level": level, "wins": wins, "podiums": podiums,
		"credits": credits, "total_earned_cr": total_earned_cr,
		"owned_cars": owned_cars, "active_car": active_car,
		"upgrades": upgrades, "best_laps": best_laps,
		"overall_best_lap": overall_best_lap, "overall_best_race3": overall_best_race3,
		"races_completed": races_completed, "laps_completed": laps_completed,
		"total_drift_cr": total_drift_cr,
		"quality_tier": quality_tier, "show_fps": show_fps,
		"auto_gas_default": auto_gas_default, "control_mode": control_mode,
		"camera_fov": camera_fov,
		"sfx_volume": sfx_volume,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


func reset_profile() -> void:
	xp = 0; level = 1; wins = 0; podiums = 0
	credits = STARTING_CR; total_earned_cr = STARTING_CR
	owned_cars = ["porsche"]; active_car = "porsche"
	upgrades = {}; best_laps = {}
	overall_best_lap = 0.0; overall_best_race3 = 0.0
	races_completed = 0; laps_completed = 0; total_drift_cr = 0
	_ensure_defaults()
	save_profile()


func is_owned(car_id: String) -> bool:
	return car_id in owned_cars


func get_upgrades(car_id: String) -> Dictionary:
	_ensure_defaults()
	return upgrades[car_id]


func get_part_stage(car_id: String, part_id: String) -> int:
	return int(get_upgrades(car_id).get(part_id, 0))


func add_credits(amount: int, is_drift: bool = false) -> void:
	if amount <= 0: return
	credits += amount
	total_earned_cr += amount
	if is_drift: total_drift_cr += amount
	save_profile()


func add_xp(amount: int) -> bool:
	if amount <= 0: return false
	xp += amount
	var leveled := false
	while xp >= GTDatabase.xp_for_level(level):
		xp -= GTDatabase.xp_for_level(level)
		level += 1
		leveled = true
	save_profile()
	return leveled


func buy_car(car_id: String) -> bool:
	if not GTDatabase.CARS.has(car_id) or is_owned(car_id): return false
	var price := int(GTDatabase.CARS[car_id]["price"])
	if credits < price: return false
	credits -= price
	owned_cars.append(car_id)
	active_car = car_id
	save_profile()
	return true


func select_car(car_id: String) -> bool:
	if not is_owned(car_id): return false
	active_car = car_id
	save_profile()
	return true


func buy_part_upgrade(car_id: String, part_id: String) -> bool:
	if not is_owned(car_id): return false
	var cur := get_part_stage(car_id, part_id)
	if cur >= 4: return false
	var cost := GTDatabase.part_cost(car_id, part_id, cur + 1)
	if credits < cost: return false
	credits -= cost
	upgrades[car_id][part_id] = cur + 1
	save_profile()
	return true


func record_lap(car_id: String, lap_t: float) -> bool:
	laps_completed += 1
	var is_new_best := false
	var prev := float(best_laps.get(car_id, 0.0))
	if prev <= 0.0 or lap_t < prev:
		best_laps[car_id] = lap_t
		is_new_best = true
	if overall_best_lap <= 0.0 or lap_t < overall_best_lap:
		overall_best_lap = lap_t
		is_new_best = true
	save_profile()
	return is_new_best


func record_race_result(place: int, total_t: float, laps: int) -> void:
	races_completed += 1
	if place == 1: wins += 1
	if place <= 3: podiums += 1
	if laps >= 3 and (overall_best_race3 <= 0.0 or total_t < overall_best_race3):
		overall_best_race3 = total_t
	save_profile()


func total_installed_parts() -> int:
	var n := 0
	for cid in GTDatabase.CAR_ORDER:
		for pid in GTDatabase.PART_ORDER:
			n += get_part_stage(cid, pid)
	return n
