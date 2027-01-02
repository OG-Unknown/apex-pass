extends Node

## Clean Reboot Shared State (Autoload: GameState)
## Reuses GTDatabase/GTProfile metadata and untouched Hero GLBs cleanly!

const GARAGE_SCENE := "res://reboot/scenes/garage_main.tscn"
const SANDBOX_SCENE := "res://reboot/scenes/track_sandbox.tscn"

const HERO_GLBS := {
	"porsche":   "res://assets/models_porsche/porsche_911_hero.glb",
	"superbird": "res://assets/models_superbird/superbird_hero.glb",
	"m4":        "res://assets/models_m4/bmw_m4_hero.glb",
	"ferrari":   "res://assets/models_v11/ferrari_hero_v11.glb",
	"db12":      "res://assets/models_db12/aston_db12_hero.glb",
	"corvette":  "res://assets/models_corvette/corvette_c8_hero.glb",
	"sc18":      "res://assets/models_sc18/lamborghini_sc18_hero.glb",
}

const TRACK_LOD1_GLBS := {
	"porsche":   "res://reboot/assets/models/cars_lod/porsche_track_lod1.glb",
	"superbird": "res://reboot/assets/models/cars_lod/superbird_track_lod1.glb",
	"m4":        "res://reboot/assets/models/cars_lod/m4_track_lod1.glb",
	"ferrari":   "res://reboot/assets/models/cars_lod/ferrari_track_lod1.glb",
	"db12":      "res://reboot/assets/models/cars_lod/db12_track_lod1.glb",
	"corvette":  "res://reboot/assets/models/cars_lod/corvette_track_lod1.glb",
	"sc18":      "res://reboot/assets/models/cars_lod/sc18_track_lod1.glb",
}

const AI_LOD2_GLBS := {
	"porsche":   "res://reboot/assets/models/cars_lod/porsche_ai_lod2.glb",
	"superbird": "res://reboot/assets/models/cars_lod/superbird_ai_lod2.glb",
	"m4":        "res://reboot/assets/models/cars_lod/m4_ai_lod2.glb",
	"ferrari":   "res://reboot/assets/models/cars_lod/ferrari_ai_lod2.glb",
	"db12":      "res://reboot/assets/models/cars_lod/db12_ai_lod2.glb",
	"corvette":  "res://reboot/assets/models/cars_lod/corvette_ai_lod2.glb",
	"sc18":      "res://reboot/assets/models/cars_lod/sc18_ai_lod2.glb",
}

const CAR_META := {
	"porsche": {
		"brand": "PORSCHE", "model": "911 CARRERA 4S", "cls": "S", "cls_color": Color(0.0, 0.85, 1.0),
		"paint_shadow": Color(0.76, 0.44, 0.00), "paint_base": Color(1.00, 0.74, 0.00), "paint_crown": Color(1.00, 0.88, 0.16),
		"metallic": 0.0, "rough": 0.075, "spec": 0.72, "clearcoat_rough": 0.010, "is_metallic": false,
		"match_tokens": ["porsche_paint", "paint_yellow"],
		"exhausts": [Vector3(-0.36, 0.28, 2.15), Vector3(0.36, 0.28, 2.15)],
		"stat_spd": 0.76, "stat_acc": 0.78, "stat_hnd": 0.86, "stat_nit": 0.80,
		"top_kmh": 308, "zero_100": 3.4, "hp": 443,
	},
	"ferrari": {
		"brand": "FERRARI", "model": "458 SPIDER", "cls": "S+", "cls_color": Color(1.0, 0.28, 0.18),
		"paint_shadow": Color(0.46, 0.008, 0.012), "paint_base": Color(0.84, 0.020, 0.016), "paint_crown": Color(0.98, 0.08, 0.04),
		"metallic": 0.0, "rough": 0.075, "spec": 0.72, "clearcoat_rough": 0.010, "is_metallic": false,
		"match_tokens": ["body_color"],
		"exhausts": [Vector3(-0.14, 0.29, 2.18), Vector3(0.14, 0.29, 2.18)],
		"stat_spd": 0.84, "stat_acc": 0.84, "stat_hnd": 0.82, "stat_nit": 0.85,
		"top_kmh": 320, "zero_100": 3.2, "hp": 562,
	},
	"db12": {
		"brand": "ASTON MARTIN", "model": "DB12 COUPE", "cls": "GT", "cls_color": Color(0.12, 0.90, 0.56),
		"paint_shadow": Color(0.008, 0.11, 0.075), "paint_base": Color(0.024, 0.36, 0.22), "paint_crown": Color(0.08, 0.56, 0.36),
		"metallic": 0.70, "rough": 0.16, "spec": 0.68, "clearcoat_rough": 0.012, "is_metallic": true,
		"match_tokens": ["paint_material"],
		"exhausts": [Vector3(-0.56, 0.28, 2.28), Vector3(0.56, 0.28, 2.28)],
		"stat_spd": 0.88, "stat_acc": 0.83, "stat_hnd": 0.80, "stat_nit": 0.82,
		"top_kmh": 325, "zero_100": 3.5, "hp": 671,
	},
	"m4": {
		"brand": "BMW", "model": "M4 COMPETITION", "cls": "S", "cls_color": Color(0.0, 0.85, 1.0),
		"paint_shadow": Color(0.38, 0.42, 0.48), "paint_base": Color(0.84, 0.86, 0.90), "paint_crown": Color(0.98, 0.99, 1.00),
		"metallic": 0.70, "rough": 0.16, "spec": 0.68, "clearcoat_rough": 0.012, "is_metallic": true,
		"match_tokens": ["mesheszx1"],
		"exhausts": [Vector3(-0.44, 0.28, 2.32), Vector3(0.44, 0.28, 2.32)],
		"stat_spd": 0.80, "stat_acc": 0.82, "stat_hnd": 0.84, "stat_nit": 0.78,
		"top_kmh": 290, "zero_100": 3.4, "hp": 503,
	},
	"corvette": {
		"brand": "CHEVROLET", "model": "CORVETTE C8 GT3", "cls": "GT3", "cls_color": Color(1.0, 0.72, 0.10),
		"paint_shadow": Color(0.62, 0.65, 0.70), "paint_base": Color(0.92, 0.93, 0.95), "paint_crown": Color(0.99, 0.99, 1.00),
		"metallic": 0.0, "rough": 0.075, "spec": 0.72, "clearcoat_rough": 0.010, "is_metallic": false,
		"match_tokens": ["main_decal", "second_decal", "wing_paint"],
		"exhausts": [Vector3(-0.36, 0.30, 2.26), Vector3(0.36, 0.30, 2.26)],
		"stat_spd": 0.89, "stat_acc": 0.88, "stat_hnd": 0.90, "stat_nit": 0.86,
		"top_kmh": 312, "zero_100": 2.9, "hp": 670,
	},
	"sc18": {
		"brand": "LAMBORGHINI", "model": "SC18 ALSTON", "cls": "X", "cls_color": Color(1.0, 0.22, 0.44),
		# Exact original car_paint_sc18_grigio.gdshader calibration (Grigio Daytona titanium clearcoat, #63 red preserved!)
		"paint_shadow": Color(0.24, 0.26, 0.30), "paint_base": Color(0.46, 0.49, 0.54), "paint_crown": Color(0.68, 0.72, 0.78),
		"metallic": 0.36, "rough": 0.18, "spec": 0.90, "clearcoat_rough": 0.032, "is_metallic": true,
		"tex_boost": 1.18,
		"match_tokens": ["oempaint"],
		"exhausts": [Vector3(-0.30, 0.42, 2.20), Vector3(0.30, 0.42, 2.20)],
		"stat_spd": 0.96, "stat_acc": 0.95, "stat_hnd": 0.94, "stat_nit": 0.95,
		"top_kmh": 355, "zero_100": 2.6, "hp": 770,
	},
	"superbird": {
		"brand": "PLYMOUTH", "model": "1970 SUPERBIRD", "cls": "A+", "cls_color": Color(0.22, 0.68, 1.0),
		# Exact original car_paint_superbird_blue.gdshader Petty Blue (Corporate Blue) high-gloss enamel!
		"paint_shadow": Color(0.022, 0.245, 0.545), "paint_base": Color(0.050, 0.515, 0.845), "paint_crown": Color(0.155, 0.680, 0.955),
		"metallic": 0.06, "rough": 0.08, "spec": 0.94, "clearcoat_rough": 0.025, "is_metallic": false,
		"match_tokens": ["paint_pettyblue"],
		"exhausts": [Vector3(-0.48, 0.26, 2.62), Vector3(0.48, 0.26, 2.62)],
		"stat_spd": 0.83, "stat_acc": 0.72, "stat_hnd": 0.66, "stat_nit": 0.76,
		"top_kmh": 310, "zero_100": 4.2, "hp": 425,
	},
}

const CAR_ORDER := ["porsche", "ferrari", "db12", "m4", "corvette", "sc18", "superbird"]

var selected_car: String = "porsche"
var credits: int = 25000
var quality_tier: String = "medium" # "low", "medium", "ultra"
var auto_gas_default: bool = true
var control_mode: String = "wheel"  # "wheel" or "arrows"
var vsync_enabled: bool = true

var _paint_shader: Shader = null
var _scene_cache: Dictionary = {}
var _ao_tex: ImageTexture = null


func _ready() -> void:
	_paint_shader = load("res://reboot/shaders/clean_car_paint.gdshader")
	var prof := GTProfile.new()
	prof.load_profile()
	credits = prof.credits
	if CAR_META.has(prof.active_car):
		selected_car = prof.active_car
	auto_gas_default = prof.auto_gas_default
	control_mode = prof.control_mode
	quality_tier = prof.quality_tier


func get_car_meta(car_id: String = "") -> Dictionary:
	var cid := selected_car if car_id == "" else car_id
	return CAR_META.get(cid, CAR_META["porsche"])


func next_car() -> String:
	var idx := CAR_ORDER.find(selected_car)
	idx = (idx + 1) % CAR_ORDER.size()
	selected_car = CAR_ORDER[idx]
	return selected_car


func prev_car() -> String:
	var idx := CAR_ORDER.find(selected_car)
	idx = (idx - 1 + CAR_ORDER.size()) % CAR_ORDER.size()
	selected_car = CAR_ORDER[idx]
	return selected_car


func get_contact_ao_texture() -> ImageTexture:
	if _ao_tex != null:
		return _ao_tex
	var img := Image.create(128, 256, false, Image.FORMAT_RGBA8)
	for y in range(256):
		for x in range(128):
			var dx := (float(x) - 63.5) / 50.0
			var dy := (float(y) - 127.5) / 106.0
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - smoothstep(0.16, 0.96, d), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, a * a * 0.82))
	_ao_tex = ImageTexture.create_from_image(img)
	return _ao_tex


func evict_other_cars(keep_car_id: String) -> void:
	var keep_path := str(HERO_GLBS.get(keep_car_id, ""))
	for k in _scene_cache.keys():
		if str(k) != keep_path:
			_scene_cache.erase(k)


func make_car_paint_material(car_id: String, src_tex: Texture2D = null) -> ShaderMaterial:
	var meta := get_car_meta(car_id)
	var is_met := bool(meta.get("is_metallic", false))
	var sm := ShaderMaterial.new()
	sm.shader = _paint_shader
	sm.set_shader_parameter("shadow_color", meta["paint_shadow"])
	sm.set_shader_parameter("base_color", meta["paint_base"])
	sm.set_shader_parameter("highlight_color", meta["paint_crown"])
	sm.set_shader_parameter("metallic_base", float(meta["metallic"]))
	sm.set_shader_parameter("paint_roughness", float(meta["rough"]))
	sm.set_shader_parameter("spec_val", float(meta.get("spec", 0.55)))
	sm.set_shader_parameter("flake_strength", 0.018 if is_met else 0.0)
	sm.set_shader_parameter("clearcoat_val", 1.0)
	sm.set_shader_parameter("clearcoat_rough", maxf(0.035, float(meta.get("clearcoat_rough", 0.035))))
	sm.set_shader_parameter("tex_boost", float(meta.get("tex_boost", 1.0)))
	if src_tex != null:
		sm.set_shader_parameter("has_albedo_tex", 1.0)
		sm.set_shader_parameter("albedo_tex", src_tex)
	else:
		sm.set_shader_parameter("has_albedo_tex", 0.0)
	return sm


func _is_inside_wheel(n: Node) -> bool:
	var c: Node = n
	while c != null:
		var nm := String(c.name)
		if nm == "Wheel_FL" or nm == "Wheel_FR" or nm == "Wheel_RL" or nm == "Wheel_RR":
			return true
		c = c.get_parent()
	return false


func upgrade_car_material(car_id: String, mi: MeshInstance3D, s: int, sm: StandardMaterial3D, match_tokens: Array, paint_cache: Dictionary) -> Material:
	var mn := sm.resource_name.to_lower()
	var mnm := String(mi.name).to_lower()
	var has_tex := (sm.albedo_texture != null)
	# Keep badges/crests/plates/decals with their exact artwork intact
	if "plate" in mn and "led" not in mn:
		return sm
	if "ai_wheel_vcol" in mn:
		var wm := sm.duplicate() as StandardMaterial3D
		wm.vertex_color_use_as_albedo = true
		wm.metallic = 0.28
		wm.roughness = 0.48
		return wm
	if "wheel1a" in mn and has_tex:
		var wa := sm.duplicate() as StandardMaterial3D
		wa.metallic = 0.16
		wa.roughness = 0.46
		wa.metallic_specular = 0.45
		return wa
	if "crest" in mn or "badge" in mn or "logo" in mn or "emblem" in mn or "wheel_cap" in mn or "livery" in mn:
		if has_tex:
			return sm

	# 1. Dual-Layer Automotive Paint (EXACT OEM colors + clearcoat, zero EMISSION!)
	var is_paint := false
	for tk in match_tokens:
		if str(tk) in mn:
			is_paint = true
			break
	if is_paint and not ("caliper" in mn):
		var tkey := str(sm.albedo_texture.get_rid().get_id()) if has_tex else "notex"
		if not paint_cache.has(tkey):
			paint_cache[tkey] = make_car_paint_material(car_id, sm.albedo_texture)
		return paint_cache[tkey]

	# 2A. Crystal-Clear Headlight / Projector Lens Glass (lets glowing LEDs shine straight through!)
	if "glass_clear" in mn or "projector_glass" in mn or "light_glass" in mn:
		var lg := sm.duplicate() as StandardMaterial3D
		lg.albedo_color = Color(0.86, 0.92, 0.98, 0.16)
		lg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lg.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		lg.cull_mode = BaseMaterial3D.CULL_BACK
		lg.metallic = 0.05
		lg.roughness = 0.03
		lg.clearcoat_enabled = true
		lg.clearcoat = 1.0
		lg.clearcoat_roughness = 0.015
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return lg

	# 2B. Translucent Ruby Taillight Outer Lens Glass (never turn opaque glowing salmon!)
	if "red_glas" in mn or "taillight_clear" in mn:
		var rg := sm.duplicate() as StandardMaterial3D
		rg.albedo_color = Color(0.55, 0.02, 0.02, 0.34)
		rg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rg.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		rg.cull_mode = BaseMaterial3D.CULL_BACK
		rg.roughness = 0.04
		rg.clearcoat_enabled = true
		rg.clearcoat = 1.0
		rg.clearcoat_roughness = 0.02
		rg.emission_enabled = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return rg

	# 2C. Mirror-Dark Obsidian Cabin Glass (ZERO depth z-fighting & ZERO HDR firefly speckles!)
	if ("glass" in mn or "window" in mn or "windshield" in mn) and "light" not in mn and "orange_glass" not in mn:
		var gm := sm.duplicate() as StandardMaterial3D
		gm.albedo_color = Color(0.018, 0.026, 0.038, 0.86)
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		gm.cull_mode = BaseMaterial3D.CULL_BACK
		gm.metallic = 0.12
		gm.roughness = 0.08
		gm.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		gm.clearcoat_enabled = true
		gm.clearcoat = 0.88
		gm.clearcoat_roughness = 0.065
		gm.metallic_specular = 0.90
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return gm

	# BMW M4 outer headlight housing (keep smoked projector glass instead of blinding solid white slab!)
	if "headlight51" in mn:
		var mh := sm.duplicate() as StandardMaterial3D
		mh.albedo_color = Color(0.08, 0.10, 0.14)
		mh.metallic = 0.70
		mh.roughness = 0.10
		mh.emission_enabled = false
		mh.clearcoat_enabled = true
		mh.clearcoat = 1.0
		mh.clearcoat_roughness = 0.03
		return mh

	# 3. ALIVE Glowing Taillight Blades (solid emitters ONLY — rich crimson ruby-red, zero AgX coral shift!)
	if "ruby" in mn or "taillight_led" in mn or "redlight" in mn or "lightbar" in mn:
		var lm := sm.duplicate() as StandardMaterial3D
		if has_tex and "lightbar" in mn:
			# Preserve Porsche textured lightbar + dark center PORSCHE badge housing!
			lm.albedo_color = Color(0.88, 0.88, 0.88)
			lm.roughness = 0.06
			lm.clearcoat_enabled = true
			lm.clearcoat = 1.0
			lm.clearcoat_roughness = 0.02
			lm.emission_enabled = true
			lm.emission_texture = sm.albedo_texture
			lm.emission = Color(1.0, 0.08, 0.06)
			lm.emission_energy_multiplier = 1.25
			return lm
		lm.albedo_color = Color(0.36, 0.004, 0.006)
		lm.roughness = 0.06
		lm.clearcoat_enabled = true
		lm.clearcoat = 1.0
		lm.clearcoat_roughness = 0.02
		lm.emission_enabled = true
		lm.emission = Color(0.95, 0.012, 0.010)
		lm.emission_energy_multiplier = 1.25
		return lm

	# 4B. Textured combined LightA atlases (DB12/SC18): preserve exact artwork & avoid pink/salmon emissive bleed!
	if "lighta" in mn:
		var la := sm.duplicate() as StandardMaterial3D
		la.emission_enabled = false if (car_id == "db12") else la.emission_enabled
		if la.emission_enabled:
			la.emission_energy_multiplier = 1.65
		la.albedo_color = Color(0.88, 0.92, 0.98) if car_id == "db12" else la.albedo_color
		la.roughness = 0.08
		la.clearcoat_enabled = true
		la.clearcoat = 0.9
		la.clearcoat_roughness = 0.02
		return la

	# 4. ALIVE Glowing Headlights & DRLs (crisp cool-white / ice-blue HDR glow — gentle 1.9x so zero blowout!)
	if ("headlight" in mn and "glass" not in mn) or "drl" in mn or "led" in mn or "plate_led" in mn or ("light" in mn and "glass" not in mn and "tail" not in mn and "interior" not in mn and "lighta" not in mn):
		var hm := sm.duplicate() as StandardMaterial3D
		hm.albedo_color = Color(0.92, 0.96, 1.0)
		hm.roughness = 0.06
		hm.emission_enabled = true
		hm.emission = Color(0.88, 0.95, 1.0)
		hm.emission_energy_multiplier = 1.95
		return hm

	# 5. Deep Matte Rubber Tires (dramatic matte-vs-gloss contrast right beside bright alloy rims!)
	if "tire" in mn or "tyre" in mn or "rubber" in mn or "tread" in mn or "sidewall" in mn or "rim001" in mn or "tire" in mnm:
		var tm := sm.duplicate() as StandardMaterial3D
		if not has_tex:
			tm.albedo_color = Color(0.055, 0.058, 0.062)
		tm.metallic = 0.0
		tm.roughness = 0.86
		tm.metallic_specular = 0.18
		return tm

	# 6. Brake Rotors (brushed steel) & Painted Calipers (vivid racing gloss!)
	if "caliper" in mn or "calliper" in mn:
		var cm := sm.duplicate() as StandardMaterial3D
		cm.roughness = 0.22
		cm.metallic = 0.35
		cm.clearcoat_enabled = true
		cm.clearcoat = 0.80
		cm.clearcoat_roughness = 0.08
		return cm
	if "rotor" in mn or "brake" in mn or "disc" in mn:
		var dm := sm.duplicate() as StandardMaterial3D
		if not has_tex:
			dm.albedo_color = Color(0.62, 0.65, 0.69)
		dm.metallic = 0.88
		dm.roughness = 0.28
		return dm

	# 7. Bright Machined Alloy Rims, Chrome & Exhaust Tips (NEVER match "trim" containing "rim"!)
	if ("rim" in mn and "trim" not in mn) or "wheel" in mn or "alloy" in mn or "chrome" in mn or "exhaust" in mn or "argent" in mn or "niquel" in mn or "alum" in mn or "bowl" in mn:
		var rm := sm.duplicate() as StandardMaterial3D
		if not has_tex:
			rm.albedo_color = Color(0.78, 0.81, 0.85)
		rm.metallic = 0.92
		rm.roughness = 0.14
		return rm

	# 8. Satin-Dark Carbon Fiber, Grilles, Diffusers & Trim (clean relief, zero flat black voids!)
	if "carbon" in mn or "grill" in mn or "diffuser" in mn or "trim" in mn or "plastic" in mn or "plas" in mn or "vinyl" in mn or "bezel" in mn or "frame" in mn or "black" in mn:
		var fm := sm.duplicate() as StandardMaterial3D
		if not has_tex:
			fm.albedo_color = Color(0.055, 0.060, 0.068)
		fm.metallic = 0.16
		fm.roughness = 0.32
		return fm

	return sm


func instantiate_hero_car(car_id: String, batch_draw_calls: bool = true, cast_shadows: bool = true) -> Node3D:
	var path := str(HERO_GLBS.get(car_id, HERO_GLBS["porsche"]))
	return _instantiate_car_from_path(car_id, path, batch_draw_calls, cast_shadows)


func instantiate_track_car(car_id: String, is_ai: bool = false, cast_shadows: bool = false) -> Node3D:
	var map: Dictionary = AI_LOD2_GLBS if is_ai else TRACK_LOD1_GLBS
	var lod_path := str(map.get(car_id, ""))
	if lod_path != "" and ResourceLoader.exists(lod_path):
		# Track LOD GLBs are already consolidated into 5 clean nodes (Body + 4 Wheels) in Blender!
		return _instantiate_car_from_path(car_id, lod_path, false, cast_shadows)
	# Graceful fallback to untouched Hero GLB only if LOD file is missing
	return instantiate_hero_car(car_id, true, cast_shadows)


func _instantiate_car_from_path(car_id: String, path: String, batch_draw_calls: bool = true, cast_shadows: bool = true) -> Node3D:
	var sc: PackedScene
	if _scene_cache.has(path):
		sc = _scene_cache[path]
	else:
		sc = load(path) as PackedScene
		_scene_cache[path] = sc
	if sc == null:
		return Node3D.new()
	var inst := sc.instantiate() as Node3D
	if inst == null:
		return Node3D.new()

	var meta := get_car_meta(car_id)
	var match_tokens: Array = meta["match_tokens"]
	var paint_cache: Dictionary = {}

	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.mesh != null:
				var m: Mesh = mi.mesh
				for s in range(m.get_surface_count()):
					var mat: Material = mi.get_surface_override_material(s)
					if mat == null:
						mat = m.surface_get_material(s)
					if mat is StandardMaterial3D:
						var upg := upgrade_car_material(car_id, mi, s, mat as StandardMaterial3D, match_tokens, paint_cache)
						if upg != mat:
							mi.set_surface_override_material(s, upg)
		for ch in cur.get_children():
			stack.append(ch)

	# Batch identical-material static meshes (zero geometry loss! turns Superbird 318 draws -> ~51!)
	if batch_draw_calls:
		_batch_subtree(inst, true)
		for wk in ["FL", "FR", "RL", "RR"]:
			var wn := inst.find_child("Wheel_" + wk, true, false)
			if wn is Node3D:
				_batch_subtree(wn as Node3D, false)

	return inst


func _batch_subtree(root_node: Node3D, skip_wheels: bool) -> void:
	var groups: Dictionary = {}
	var to_clear: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null and (not skip_wheels or not _is_inside_wheel(mi)):
				var rel_xf := Transform3D.IDENTITY
				var w: Node = mi
				while w != null and w != root_node:
					if w is Node3D:
						rel_xf = (w as Node3D).transform * rel_xf
					w = w.get_parent()
				var m: Mesh = mi.mesh
				var can_merge := true
				var entries: Array[Dictionary] = []
				for s in range(m.get_surface_count()):
					var arr := m.surface_get_arrays(s)
					if arr.size() <= Mesh.ARRAY_VERTEX or arr[Mesh.ARRAY_VERTEX] == null:
						continue
					var v_arr: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					var n_arr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
					if n_arr.size() != v_arr.size():
						can_merge = false
						break
					var mat: Material = mi.get_surface_override_material(s)
					if mat == null:
						mat = m.surface_get_material(s)
					entries.append({"mat": mat, "arr": arr, "casts": mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
				if can_merge and not entries.is_empty():
					var n_basis := rel_xf.basis.inverse().transposed()
					for se in entries:
						var mat: Material = se["mat"]
						var arr: Array = se["arr"]
						var casts: bool = se["casts"]
						var mkey := "%s_%d" % [str(mat.get_rid().get_id()) if mat != null else "null", 1 if casts else 0]
						if not groups.has(mkey):
							groups[mkey] = {
								"mat": mat, "casts": casts,
								"verts": PackedVector3Array(), "norms": PackedVector3Array(),
								"uvs": PackedVector2Array(), "idxs": PackedInt32Array(),
							}
						var g: Dictionary = groups[mkey]
						var gv: PackedVector3Array = g["verts"]
						var gn: PackedVector3Array = g["norms"]
						var gu: PackedVector2Array = g["uvs"]
						var gi: PackedInt32Array = g["idxs"]
						var base_v := gv.size()
						var v_arr: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
						var n_arr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
						var uv_arr: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
						var idx_arr: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if (arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null) else PackedInt32Array()
						var has_uv := (uv_arr.size() == v_arr.size())
						for k in range(v_arr.size()):
							gv.append(rel_xf * v_arr[k])
							gn.append((n_basis * n_arr[k]).normalized())
							gu.append(uv_arr[k] if has_uv else Vector2.ZERO)
						if idx_arr.size() > 0:
							for ii in range(idx_arr.size()):
								gi.append(base_v + idx_arr[ii])
						else:
							for k in range(v_arr.size()):
								gi.append(base_v + k)
						g["verts"] = gv; g["norms"] = gn; g["uvs"] = gu; g["idxs"] = gi
					to_clear.append(mi)
		for ch in cur.get_children():
			stack.append(ch)
	for mi in to_clear:
		if is_instance_valid(mi):
			mi.visible = false
			mi.mesh = null
	var idx := 0
	for mkey in groups.keys():
		var g: Dictionary = groups[mkey]
		var gv: PackedVector3Array = g["verts"]
		if gv.is_empty(): continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = gv
		arrays[Mesh.ARRAY_NORMAL] = g["norms"]
		arrays[Mesh.ARRAY_TEX_UV] = g["uvs"]
		arrays[Mesh.ARRAY_INDEX] = g["idxs"]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if g["mat"] != null:
			am.surface_set_material(0, g["mat"])
		var bmi := MeshInstance3D.new()
		bmi.name = "Batched_%d" % idx
		bmi.mesh = am
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(g["casts"]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_node.add_child(bmi)
		idx += 1
