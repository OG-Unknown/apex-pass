class_name GTDatabase
extends RefCounted

## Single source of truth for Apex Pass Motorsport Edition:
## - 7 hero cars (prices, classes, base specs, drivetrain)
## - 8 separate upgradeable parts × 4 stages (Stock -> Street -> Sport -> Race -> Pro)
## - 3 mobile/desktop Visual Quality Tiers (LOW / MEDIUM / ULTRA)
## - AI rival roster, XP/Level progression & podium payouts

const CAR_ORDER := ["porsche", "superbird", "m4", "ferrari", "db12", "corvette", "sc18"]

const CARS := {
	"porsche": {
		"name": "Porsche 911 Carrera 4S",
		"short_name": "PORSCHE 911 4S",
		"cls": "S",
		"cls_color": Color(0.16, 0.80, 1.0),
		"price": 0,
		"drivetrain": "AWD",
		"is_awd": true,
		"base_hp": 443,
		"base_kg": 1565,
		"base_max_spd": 73.0,
		"base_accel": 14.8,
		"base_grip": 11.2,
		"base_brake": 21.5,
		"base_gears": 7,
		"base_shift": 0.090,
		"base_max_slip_deg": 28.0,
		"base_roll_scale": 1.0,
		"accent": Color(1.0, 0.80, 0.10),
	},
	"superbird": {
		"name": "1970 Plymouth Superbird",
		"short_name": "PLYMOUTH SUPERBIRD",
		"cls": "A+",
		"cls_color": Color(0.24, 0.68, 1.0),
		"price": 42000,
		"drivetrain": "RWD",
		"is_awd": false,
		"base_hp": 425,
		"base_kg": 1740,
		"base_max_spd": 86.0,
		"base_accel": 13.4,
		"base_grip": 9.2,
		"base_brake": 18.8,
		"base_gears": 4,
		"base_shift": 0.140,
		"base_max_slip_deg": 38.0,
		"base_roll_scale": 1.24,
		"accent": Color(0.18, 0.68, 1.0),
	},
	"m4": {
		"name": "BMW M4 Competition",
		"short_name": "BMW M4 COMP",
		"cls": "S",
		"cls_color": Color(0.16, 0.80, 1.0),
		"price": 54000,
		"drivetrain": "AWD",
		"is_awd": true,
		"base_hp": 503,
		"base_kg": 1725,
		"base_max_spd": 80.5,
		"base_accel": 15.6,
		"base_grip": 11.4,
		"base_brake": 22.0,
		"base_gears": 8,
		"base_shift": 0.075,
		"base_max_slip_deg": 33.0,
		"base_roll_scale": 1.02,
		"accent": Color(0.95, 0.22, 0.26),
	},
	"ferrari": {
		"name": "Ferrari 458 Spider",
		"short_name": "FERRARI 458",
		"cls": "S+",
		"cls_color": Color(1.0, 0.34, 0.22),
		"price": 68000,
		"drivetrain": "RWD",
		"is_awd": false,
		"base_hp": 562,
		"base_kg": 1430,
		"base_max_spd": 78.0,
		"base_accel": 14.2,
		"base_grip": 10.4,
		"base_brake": 21.8,
		"base_gears": 7,
		"base_shift": 0.090,
		"base_max_slip_deg": 35.0,
		"base_roll_scale": 0.94,
		"accent": Color(1.0, 0.18, 0.18),
	},
	"db12": {
		"name": "Aston Martin DB12",
		"short_name": "ASTON DB12",
		"cls": "GT",
		"cls_color": Color(0.14, 0.92, 0.56),
		"price": 88000,
		"drivetrain": "RWD",
		"is_awd": false,
		"base_hp": 671,
		"base_kg": 1685,
		"base_max_spd": 90.3,
		"base_accel": 15.2,
		"base_grip": 10.6,
		"base_brake": 22.6,
		"base_gears": 8,
		"base_shift": 0.085,
		"base_max_slip_deg": 36.0,
		"base_roll_scale": 0.96,
		"accent": Color(0.12, 0.80, 0.48),
	},
	"corvette": {
		"name": "Corvette C8 GT3",
		"short_name": "CORVETTE C8",
		"cls": "GT3",
		"cls_color": Color(1.0, 0.72, 0.16),
		"price": 115000,
		"drivetrain": "RWD",
		"is_awd": false,
		"base_hp": 670,
		"base_kg": 1460,
		"base_max_spd": 86.7,
		"base_accel": 16.0,
		"base_grip": 11.4,
		"base_brake": 23.8,
		"base_gears": 8,
		"base_shift": 0.065,
		"base_max_slip_deg": 37.0,
		"base_roll_scale": 0.82,
		"accent": Color(0.84, 0.90, 0.96),
	},
	"sc18": {
		"name": "Lamborghini SC18",
		"short_name": "LAMBO SC18",
		"cls": "X",
		"cls_color": Color(1.0, 0.20, 0.42),
		"price": 240000,
		"drivetrain": "AWD",
		"is_awd": true,
		"base_hp": 770,
		"base_kg": 1525,
		"base_max_spd": 98.6,
		"base_accel": 17.4,
		"base_grip": 12.2,
		"base_brake": 25.0,
		"base_gears": 7,
		"base_shift": 0.055,
		"base_max_slip_deg": 34.0,
		"base_roll_scale": 0.78,
		"accent": Color(1.0, 0.18, 0.26),
	},
}

const PART_ORDER := ["engine", "turbo", "transmission", "weight", "tires", "suspension", "brakes", "aero"]
const STAGE_LABELS := ["STOCK", "STREET", "SPORT", "RACE", "PRO"]

const PARTS := {
	"engine": {
		"name": "ENGINE",
		"icon": "ENG",
		"costs": [2800, 6200, 12500, 24000],
		"stage_names": ["Factory Block", "Sport ECU & Intake", "Forged Cams", "Race Blueprint", "Titanium GT3"],
		"hp_pct": [0.0, 0.07, 0.15, 0.25, 0.36],
		"accel_add": [0.0, 0.65, 1.40, 2.30, 3.35],
		"spd_add": [0.0, 1.4, 3.0, 5.0, 7.2],
	},
	"turbo": {
		"name": "TURBO",
		"icon": "TRB",
		"costs": [3400, 7400, 14800, 28000],
		"stage_names": ["Base Induction", "Street Boost", "High-Flow IC", "Twin-Scroll Race", "Anti-Lag Pro"],
		"hp_pct": [0.0, 0.08, 0.17, 0.28, 0.42],
		"accel_add": [0.0, 0.80, 1.75, 2.85, 4.10],
		"spd_add": [0.0, 2.2, 4.6, 7.4, 10.5],
	},
	"transmission": {
		"name": "GEARBOX",
		"icon": "GBX",
		"costs": [2200, 5000, 10200, 19500],
		"stage_names": ["Factory Ratios", "Short-Throw", "Close-Ratio", "Race DCT", "Carbon Paddle"],
		"shift_mul": [1.0, 0.82, 0.66, 0.48, 0.34],
		"accel_add": [0.0, 0.30, 0.65, 1.10, 1.55],
		"spd_add": [0.0, 1.5, 3.2, 5.2, 7.5],
		"gear_add": [0, 0, 0, 1, 1],
	},
	"weight": {
		"name": "WEIGHT",
		"icon": "WGT",
		"costs": [2400, 5600, 11400, 21500],
		"stage_names": ["Full Interior", "Lightened Trim", "Carbon Panels", "Lexan Race", "Full Monocoque"],
		"kg_pct": [0.0, -0.04, -0.085, -0.135, -0.19],
		"accel_add": [0.0, 0.42, 0.90, 1.50, 2.15],
		"grip_add": [0.0, 0.22, 0.48, 0.80, 1.15],
		"brake_add": [0.0, 0.6, 1.3, 2.2, 3.2],
	},
	"tires": {
		"name": "TIRES",
		"icon": "TIR",
		"costs": [2000, 4800, 9600, 18500],
		"stage_names": ["Street Compound", "Sport Soft", "Semi-Slick", "Racing Medium", "Quali Soft"],
		"grip_add": [0.0, 0.85, 1.80, 2.95, 4.25],
		"accel_add": [0.0, 0.25, 0.55, 0.90, 1.25],
		"brake_add": [0.0, 1.1, 2.4, 3.8, 5.2],
	},
	"suspension": {
		"name": "SUSPENSION",
		"icon": "SUS",
		"costs": [1800, 4200, 8600, 16500],
		"stage_names": ["Factory Shocks", "Sport Springs", "2-Way Coilover", "3-Way Race", "Active Pushrod"],
		"grip_add": [0.0, 0.45, 0.95, 1.55, 2.20],
		"roll_mul": [1.0, 0.86, 0.72, 0.58, 0.46],
		"slip_mul": [1.0, 0.96, 0.92, 0.88, 0.84],
	},
	"brakes": {
		"name": "BRAKES",
		"icon": "BRK",
		"costs": [1600, 3800, 7800, 15000],
		"stage_names": ["Steel Discs", "Slotted Street", "6-Pot Sport", "Carbon-Ceramic", "Pro Endurance"],
		"brake_add": [0.0, 2.4, 5.0, 8.2, 11.8],
		"grip_add": [0.0, 0.12, 0.26, 0.42, 0.60],
	},
	"aero": {
		"name": "AERO KIT",
		"icon": "AER",
		"costs": [2200, 5200, 10800, 20000],
		"stage_names": ["Stock Body", "Front Lip", "Sport Diffuser", "GT3 Rear Wing", "Time-Attack"],
		"grip_add": [0.0, 0.55, 1.18, 1.92, 2.75],
		"spd_add": [0.0, 0.4, 0.9, 1.4, 2.0],
		"roll_mul": [1.0, 0.95, 0.90, 0.84, 0.78],
	},
}

const AI_RIVALS := [
	{"name": "M. ROSSI",     "tag": "ITA", "skill": 0.985, "aggression": 0.82},
	{"name": "K. TAKAHASHI", "tag": "JPN", "skill": 0.945, "aggression": 0.74},
	{"name": "L. VANCE",     "tag": "USA", "skill": 0.905, "aggression": 0.88},
	{"name": "S. MOREAU",    "tag": "FRA", "skill": 0.865, "aggression": 0.68},
	{"name": "D. CHEN",      "tag": "CHN", "skill": 0.825, "aggression": 0.76},
]

const AVATAR_COLORS := [
	{"name": "EMERALD", "color": Color(0.06, 0.88, 0.56), "tag": "AP"},
	{"name": "CRIMSON", "color": Color(1.00, 0.20, 0.28), "tag": "GT"},
	{"name": "GOLD",    "color": Color(1.00, 0.76, 0.14), "tag": "RS"},
	{"name": "CYAN",    "color": Color(0.14, 0.82, 1.00), "tag": "X1"},
	{"name": "VIOLET",  "color": Color(0.68, 0.34, 1.00), "tag": "VR"},
	{"name": "SILVER",  "color": Color(0.84, 0.89, 0.95), "tag": "01"},
]

const QUALITY_TIERS := ["low", "medium", "ultra"]
const QUALITY_INFO := {
	"low": {
		"label": "LOW",
		"tag": "SMOOTH • 60 FPS",
		"desc": "Optimized for budget phones (2–3 GB RAM). Fast lighting, mobile LOD cars, no post blur or rain streaks.",
		"shadow_size": 1024,
		"msaa": 0,
		"ssao": false,
		"ssil": false,
		"dof": false,
		"rain": false,
		"mirror_scale": 0.25,
		"use_mobile_lod": true,
	},
	"medium": {
		"label": "MEDIUM",
		"tag": "BALANCED • MOBILE",
		"desc": "Full native sharpness, crisp reflections & balanced shadows tuned for smooth 4–6 GB RAM phones.",
		"shadow_size": 2048,
		"msaa": 0,
		"ssao": false,
		"ssil": false,
		"dof": false,
		"rain": true,
		"mirror_scale": 0.45,
		"use_mobile_lod": true,
	},
	"ultra": {
		"label": "ULTRA",
		"tag": "MAX • FLAGSHIP / PC",
		"desc": "Full Hero car models, 4K soft shadows, SSAO, SSIL, DOF, dense rain & full planar puddle mirrors.",
		"shadow_size": 4096,
		"msaa": 2,
		"ssao": true,
		"ssil": true,
		"dof": true,
		"rain": true,
		"mirror_scale": 0.75,
		"use_mobile_lod": false,
	},
}

# Podium Rewards (3-lap vs 1-lap) + XP
const POSITION_CR_3 := [28000, 18000, 12000, 7500, 5000, 3500]
const POSITION_CR_1 := [12000, 7800, 5200, 3200, 2200, 1500]
const POSITION_XP_3 := [900, 620, 440, 280, 190, 130]
const POSITION_XP_1 := [380, 260, 190, 120, 85, 60]
const LAP_COMPLETE_CR := 1200
const BEST_LAP_BONUS_CR := 3500


static func part_cost(car_id: String, part_id: String, target_stage: int) -> int:
	if target_stage < 1 or target_stage > 4: return 0
	var p: Dictionary = PARTS.get(part_id, {})
	if p.is_empty(): return 0
	var base_cost := int(p["costs"][target_stage - 1])
	var car_price := int(CARS.get(car_id, {}).get("price", 0))
	var mult := 1.0 + clampf(float(car_price) / 360000.0, 0.0, 0.65)
	return int(round(float(base_cost) * mult / 100.0) * 100.0)


static func compute_stats(car_id: String, upgrades: Dictionary) -> Dictionary:
	var c: Dictionary = CARS.get(car_id, CARS["porsche"])
	var eng := clampi(int(upgrades.get("engine", 0)), 0, 4)
	var trb := clampi(int(upgrades.get("turbo", 0)), 0, 4)
	var trn := clampi(int(upgrades.get("transmission", 0)), 0, 4)
	var wgt := clampi(int(upgrades.get("weight", 0)), 0, 4)
	var tir := clampi(int(upgrades.get("tires", 0)), 0, 4)
	var sus := clampi(int(upgrades.get("suspension", 0)), 0, 4)
	var brk := clampi(int(upgrades.get("brakes", 0)), 0, 4)
	var aer := clampi(int(upgrades.get("aero", 0)), 0, 4)

	var hp_mult := 1.0 + float(PARTS["engine"]["hp_pct"][eng]) + float(PARTS["turbo"]["hp_pct"][trb])
	var hp := int(round(float(c["base_hp"]) * hp_mult))
	var kg := int(round(float(c["base_kg"]) * (1.0 + float(PARTS["weight"]["kg_pct"][wgt]))))

	var max_spd := float(c["base_max_spd"]) + float(PARTS["engine"]["spd_add"][eng]) + float(PARTS["turbo"]["spd_add"][trb]) + float(PARTS["transmission"]["spd_add"][trn]) + float(PARTS["aero"]["spd_add"][aer])
	var accel := float(c["base_accel"]) + float(PARTS["engine"]["accel_add"][eng]) + float(PARTS["turbo"]["accel_add"][trb]) + float(PARTS["transmission"]["accel_add"][trn]) + float(PARTS["weight"]["accel_add"][wgt]) + float(PARTS["tires"]["accel_add"][tir])
	var grip := float(c["base_grip"]) + float(PARTS["weight"]["grip_add"][wgt]) + float(PARTS["tires"]["grip_add"][tir]) + float(PARTS["suspension"]["grip_add"][sus]) + float(PARTS["brakes"]["grip_add"][brk]) + float(PARTS["aero"]["grip_add"][aer])
	var brake_dec := float(c["base_brake"]) + float(PARTS["weight"]["brake_add"][wgt]) + float(PARTS["tires"]["brake_add"][tir]) + float(PARTS["brakes"]["brake_add"][brk])

	var gears := clampi(int(c["base_gears"]) + int(PARTS["transmission"]["gear_add"][trn]), 4, 8)
	var shift_dur := maxf(0.025, float(c["base_shift"]) * float(PARTS["transmission"]["shift_mul"][trn]))
	var roll_scale := float(c["base_roll_scale"]) * float(PARTS["suspension"]["roll_mul"][sus]) * float(PARTS["aero"]["roll_mul"][aer])
	var max_slip_deg := float(c["base_max_slip_deg"]) * float(PARTS["suspension"]["slip_mul"][sus])
	var zero_100 := clampf(27.78 / maxf(4.0, accel * (1.06 if bool(c["is_awd"]) else 0.94)), 1.65, 6.50)

	var pp := int(round(
		140.0
		+ (float(hp) / maxf(900.0, float(kg))) * 215.0
		+ max_spd * 2.15
		+ accel * 7.2
		+ grip * 8.6
		+ brake_dec * 2.1
		+ (0.14 - shift_dur) * 140.0
	))
	pp = clampi(pp, 400, 999)

	return {
		"hp": hp, "kg": kg, "max_spd": max_spd, "top_kmh": int(round(max_spd * 3.6)),
		"accel": accel, "grip": grip, "brake": brake_dec, "gears": gears,
		"shift_dur": shift_dur, "roll_scale": roll_scale, "max_slip_rad": deg_to_rad(max_slip_deg),
		"zero_100": zero_100, "is_awd": bool(c["is_awd"]), "pp": pp,
		"total_stages": eng + trb + trn + wgt + tir + sus + brk + aer,
		"max_stages": PART_ORDER.size() * 4,
	}


static func xp_for_level(lvl: int) -> int:
	return 500 + (lvl - 1) * 350


static func rank_for_level(lvl: int) -> String:
	if lvl >= 25: return "APEX LEGEND"
	if lvl >= 18: return "GRANDMASTER"
	if lvl >= 12: return "PRO RACER"
	if lvl >= 7: return "CONTENDER"
	if lvl >= 4: return "STREET ACE"
	return "ROOKIE"


static func ordinal(pos: int) -> String:
	match pos:
		1: return "1ST"
		2: return "2ND"
		3: return "3RD"
	return "%dTH" % pos


static func part_gain_text(part_id: String, stage: int) -> String:
	if stage < 1 or stage > 4: return "MAX"
	var p: Dictionary = PARTS[part_id]
	var bits: Array[String] = []
	if p.has("hp_pct"):
		bits.append("+%d%% HP" % int(round((float(p["hp_pct"][stage]) - float(p["hp_pct"][stage - 1])) * 100.0)))
	if p.has("kg_pct"):
		bits.append("%d%% KG" % int(round((float(p["kg_pct"][stage]) - float(p["kg_pct"][stage - 1])) * 100.0)))
	if p.has("spd_add"):
		var d := (float(p["spd_add"][stage]) - float(p["spd_add"][stage - 1])) * 3.6
		if d >= 0.5: bits.append("+%d KM/H" % int(round(d)))
	if p.has("grip_add"):
		var d := float(p["grip_add"][stage]) - float(p["grip_add"][stage - 1])
		if d >= 0.1: bits.append("+%.1f GRIP" % d)
	if p.has("brake_add"):
		var d := float(p["brake_add"][stage]) - float(p["brake_add"][stage - 1])
		if d >= 0.4: bits.append("+%.1f BRK" % d)
	if p.has("shift_mul"):
		var d := (float(p["shift_mul"][stage - 1]) - float(p["shift_mul"][stage])) * 100.0
		if d >= 1.0: bits.append("-%d%% SHIFT" % int(round(d)))
	if p.has("roll_mul"):
		var d := (float(p["roll_mul"][stage - 1]) - float(p["roll_mul"][stage])) * 100.0
		if d >= 1.0: bits.append("-%d%% ROLL" % int(round(d)))
	return " • ".join(bits)


static func fmt_cr(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	var n := s.length()
	for i in range(n):
		if i > 0 and (n - i) % 3 == 0: out += ","
		out += s[i]
	return ("-" if v < 0 else "") + out + " CR"


static func fmt_time(t: float) -> String:
	if t <= 0.0: return "--:--.--"
	var mins := int(t / 60.0)
	var secs := int(fmod(t, 60.0))
	var cs := int(fmod(t * 100.0, 100.0))
	return "%02d:%02d.%02d" % [mins, secs, cs]
