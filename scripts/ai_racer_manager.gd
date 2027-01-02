class_name AIRacerManager
extends Node3D

## Manages 5 competitive AI rival cars on Serpent's Clover (staggered 2x3 grid vs player!).
## Uses lightweight Mobile LOD GLBs for smooth mobile FPS even with 6 cars on screen.
## Schema is structured for clean future multiplayer swap (each entry has id/name/is_local/is_ai/progress).

const LOD_PATHS := {
	"porsche":   "res://assets/models_mobile/porsche_911_mobile_lod.glb",
	"ferrari":   "res://assets/models_mobile/ferrari_mobile_lod.glb",
	"superbird": "res://assets/models_mobile/superbird_mobile_lod.glb",
	"m4":        "res://assets/models_mobile/bmw_m4_mobile_lod.glb",
	"db12":      "res://assets/models_mobile/aston_db12_mobile_lod.glb",
	"corvette":  "res://assets/models_mobile/corvette_c8_mobile_lod.glb",
	"sc18":      "res://assets/models_mobile/lamborghini_sc18_mobile_lod.glb",
}

var _world: Node3D
var _cached_scenes: Dictionary = {}
var _shadow_mat: StandardMaterial3D
var _shadow_mesh: QuadMesh
var rivals: Array[Dictionary] = []
var active := false


func setup(world_ref: Node3D) -> void:
	_world = world_ref
	# Ultra-cheap soft feathered AO contact shadow blob under every AI car (2 tris -> grounds rivals like Asphalt 8!)
	var img := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(64):
			var dx := (float(x) - 31.5) / 28.0
			var dy := (float(y) - 63.5) / 56.0
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - smoothstep(0.32, 0.98, d), 0.0, 1.0) * 0.72
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, a * a))
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.albedo_texture = ImageTexture.create_from_image(img)
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_shadow_mesh = QuadMesh.new()
	_shadow_mesh.size = Vector2(2.38, 4.95)


func clear_rivals() -> void:
	for r in rivals:
		var n: Node3D = r.get("node")
		if n != null and is_instance_valid(n):
			n.queue_free()
	rivals.clear()
	active = false


func _load_lod(car_id: String) -> PackedScene:
	if _cached_scenes.has(car_id):
		return _cached_scenes[car_id]
	var path := str(LOD_PATHS.get(car_id, LOD_PATHS["porsche"]))
	var sc := load(path) as PackedScene
	_cached_scenes[car_id] = sc
	return sc


func _is_inside_wheel(node: Node) -> bool:
	var cur: Node = node
	while cur != null:
		var nm := String(cur.name)
		if nm == "Wheel_FL" or nm == "Wheel_FR" or nm == "Wheel_RL" or nm == "Wheel_RR":
			return true
		cur = cur.get_parent()
	return false


func _make_batched_material(src: Material, accent: Color) -> StandardMaterial3D:
	if src is StandardMaterial3D:
		var mat := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
		var nm := mat.resource_name.to_lower()
		mat.clearcoat_enabled = false
		if "glass" in nm or "window" in nm:
			mat.roughness = 0.06
			mat.metallic = 0.45
			mat.metallic_specular = 0.92
		elif "paint" in nm or "main_decal" in nm or "body" in nm:
			mat.roughness = 0.14
			mat.metallic = 0.36
			mat.metallic_specular = 0.95
			if "porsche" in nm:
				mat.albedo_color = accent
		elif "taillight" in nm or "tail" in nm:
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.10, 0.08)
			mat.emission_energy_multiplier = 1.6
		return mat
	var fb := StandardMaterial3D.new()
	fb.albedo_color = Color(0.18, 0.20, 0.22)
	fb.roughness = 0.45
	return fb


func _batch_subtree(root_node: Node3D, accent: Color, low_mode: bool, skip_wheels: bool) -> void:
	var groups: Dictionary = {}
	var to_remove: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if low_mode:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.mesh != null and (not skip_wheels or not _is_inside_wheel(mi)):
				var rel_xf := Transform3D.IDENTITY
				var walk: Node = mi
				while walk != null and walk != root_node:
					if walk is Node3D:
						rel_xf = (walk as Node3D).transform * rel_xf
					walk = walk.get_parent()
				var m: Mesh = mi.mesh
				var can_merge := true
				for s in range(m.get_surface_count()):
					var arr: Array = m.surface_get_arrays(s)
					if arr.size() <= Mesh.ARRAY_VERTEX or arr[Mesh.ARRAY_VERTEX] == null:
						continue
					var v_arr: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					var n_arr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
					if n_arr.size() != v_arr.size():
						can_merge = false; break
					var uv_arr: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
					var idx_arr: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if (arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null) else PackedInt32Array()
					var src_mat: Material = mi.get_surface_override_material(s)
					if src_mat == null: src_mat = m.surface_get_material(s)
					var mkey := str(src_mat.get_rid().get_id()) if src_mat != null else "null"
					if not groups.has(mkey):
						groups[mkey] = {
							"mat": _make_batched_material(src_mat, accent),
							"verts": PackedVector3Array(),
							"norms": PackedVector3Array(),
							"uvs": PackedVector2Array(),
						}
					var g: Dictionary = groups[mkey]
					var gv: PackedVector3Array = g["verts"]
					var gn: PackedVector3Array = g["norms"]
					var gu: PackedVector2Array = g["uvs"]
					var n_basis := rel_xf.basis.inverse().transposed()
					var has_uv := (uv_arr.size() == v_arr.size())
					if idx_arr.size() > 0:
						for ii in range(idx_arr.size()):
							var k := idx_arr[ii]
							gv.append(rel_xf * v_arr[k])
							gn.append((n_basis * n_arr[k]).normalized())
							gu.append(uv_arr[k] if has_uv else Vector2.ZERO)
					else:
						for k in range(v_arr.size()):
							gv.append(rel_xf * v_arr[k])
							gn.append((n_basis * n_arr[k]).normalized())
							gu.append(uv_arr[k] if has_uv else Vector2.ZERO)
					g["verts"] = gv; g["norms"] = gn; g["uvs"] = gu
				if can_merge:
					to_remove.append(mi)
		for ch in cur.get_children():
			stack.append(ch)

	for mi in to_remove:
		if is_instance_valid(mi):
			mi.visible = false
			mi.mesh = null

	if groups.is_empty():
		return
	var batched_mi := MeshInstance3D.new()
	batched_mi.name = "BatchedMesh"
	batched_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if low_mode else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var am := ArrayMesh.new()
	var sidx := 0
	for mkey in groups.keys():
		var g: Dictionary = groups[mkey]
		var gv: PackedVector3Array = g["verts"]
		if gv.is_empty(): continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = gv
		arrays[Mesh.ARRAY_NORMAL] = g["norms"]
		arrays[Mesh.ARRAY_TEX_UV] = g["uvs"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		am.surface_set_material(sidx, g["mat"])
		sidx += 1
	batched_mi.mesh = am
	root_node.add_child(batched_mi)


func _build_batched_rival_body(car_id: String, accent: Color, low_mode: bool) -> Node3D:
	# Merges static body meshes AND each wheel's sub-meshes per material (Superbird 318 draws -> ~18!!).
	var sc := _load_lod(car_id)
	if sc == null: return null
	var inst := sc.instantiate() as Node3D
	if inst == null: return null
	_batch_subtree(inst, accent, low_mode, true)
	for wk in ["FL", "FR", "RL", "RR"]:
		var wn := inst.find_child("Wheel_" + wk, true, false)
		if wn is Node3D:
			_batch_subtree(wn as Node3D, accent, low_mode, false)
	return inst


func spawn_grid(player_car_id: String, start_s: float, player_stats: Dictionary, low_mode: bool) -> void:
	clear_rivals()
	if _world == null: return
	# Build varied rival pool excluding duplicate of player's exact car when possible
	var pool: Array[String] = []
	for cid in GTDatabase.CAR_ORDER:
		if cid != player_car_id:
			pool.append(cid)
	var max_ai_count := 3 if low_mode else 5
	var target_pp := float(player_stats.get("pp", 613))
	var base_spd := float(player_stats.get("max_spd", 73.0))
	var base_acc := float(player_stats.get("accel", 14.8))

	for i in range(mini(max_ai_count, GTDatabase.AI_RIVALS.size())):
		var cfg: Dictionary = GTDatabase.AI_RIVALS[i]
		var cid: String = pool[i % pool.size()]
		var sc := _load_lod(cid)
		if sc == null: continue

		var root := Node3D.new()
		root.name = "AIRival_%d_%s" % [i, cid]
		add_child(root)
		var body := _build_batched_rival_body(cid, GTDatabase.CARS[cid]["accent"], low_mode)
		if body != null:
			root.add_child(body)
		# Plant grounded Asphalt-8 contact shadow blob beneath every AI car (zero shadow-map cost!)
		if _shadow_mesh != null and _shadow_mat != null:
			var sh_mi := MeshInstance3D.new()
			sh_mi.mesh = _shadow_mesh
			sh_mi.material_override = _shadow_mat
			sh_mi.rotation.x = -PI * 0.5
			sh_mi.position = Vector3(0.0, 0.045, 0.0)
			sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(sh_mi)

		var wheels: Dictionary = {}
		for wk in ["FL", "FR", "RL", "RR"]:
			var wn := root.find_child("Wheel_" + wk, true, false)
			if wn is Node3D:
				wheels[wk] = wn

		# Staggered 2x3 starting grid inside the wider 16m circuit (player starts P6/last!)
		var row := (max_ai_count - 1 - i) / 2 + 1
		var lane := -2.85 if (i % 2 == 0) else 2.85
		var s_pos := start_s + float(row) * 7.8 + (2.6 if lane > 0.0 else 0.0)
		var skill := float(cfg["skill"])

		var r := {
			"id": "ai_%d" % i,
			"name": str(cfg["name"]),
			"tag": str(cfg["tag"]),
			"car_id": cid,
			"car_name": str(GTDatabase.CARS[cid]["short_name"]),
			"is_local": false,
			"is_ai": true,
			"node": root,
			"wheels": wheels,
			"s": s_pos,
			"lat": lane,
			"target_lat": lane,
			"speed": 0.0,
			"steer": 0.0,
			"wheel_spin": 0.0,
			"lap": 1,
			"total_progress": s_pos,
			"skill": skill,
			"max_spd": base_spd * lerpf(0.84, 1.03, clampf((skill - 0.80) / 0.20, 0.0, 1.0)) + (float(GTDatabase.CARS[cid]["base_hp"]) - 500.0) * 0.008,
			"accel": base_acc * lerpf(0.82, 1.02, clampf((skill - 0.80) / 0.20, 0.0, 1.0)),
			"lane_timer": 1.2 + float(i) * 0.55,
			"finished": false,
			"finish_time": 0.0,
			"pp": int(target_pp + (skill - 0.90) * 180.0),
		}
		_place_rival(r)
		rivals.append(r)
	active = not rivals.is_empty()


func _place_rival(r: Dictionary) -> void:
	var n: Node3D = r["node"]
	if n == null or not is_instance_valid(n): return
	var s := float(r["s"])
	var lat := float(r["lat"])
	var c: Vector3 = _world.call("track_center", s)
	var rt: Vector3 = _world.call("track_right", s)
	var f: Vector3 = _world.call("track_tangent", s)
	var u: Vector3 = _world.call("track_up", s)
	var road_w: float = float(_world.get("ROAD_WIDTH")) if _world != null else 16.0
	var hw := road_w * 0.5
	var crown := 0.045 * (1.0 - pow(clampf(lat / hw, -1.0, 1.0), 2.0))
	n.global_transform = Transform3D(Basis.looking_at(f, u), c + rt * lat + u * crown)


func step(delta: float, player_progress: float, player_s: float, player_lat: float, race_time: float, total_len: float, total_laps: int, freeze: bool) -> Dictionary:
	if not active or _world == null:
		return {"player_pos": 1, "total_racers": 1, "positions_2d": [], "standings": []}

	var loop_curv: Array = _world.get("loop_curv")
	var sample_n: int = loop_curv.size()

	for r in rivals:
		if not freeze:
			var s := float(r["s"])
			var lat := float(r["lat"])
			var spd := float(r["speed"])
			var prev_s := s

			# Look ahead along spline curvature to brake realistically before tight turns!
			var it1: Vector2 = _world.call("_sample_idx", s + 22.0)
			var it2: Vector2 = _world.call("_sample_idx", s + 48.0)
			var curv := maxf(absf(float(loop_curv[int(it1.x) % sample_n])), absf(float(loop_curv[int(it2.x) % sample_n])))
			var corner_cap := clampf(92.0 / maxf(1.0, 1.0 + curv * 48.0), 26.0, float(r["max_spd"]))

			# Subtle, fair rubber-banding so races stay competitive from start to checkered flag!
			var gap := player_progress - float(r["total_progress"])
			var rb_mult := clampf(1.0 + gap * 0.00055, 0.90, 1.12)
			var tgt_spd := minf(float(r["max_spd"]) * rb_mult, corner_cap)

			# Dynamic racing-line & overtake avoidance across wider 16m track
			r["lane_timer"] = float(r["lane_timer"]) - delta
			if float(r["lane_timer"]) <= 0.0:
				r["lane_timer"] = randf_range(2.2, 4.4)
				r["target_lat"] = clampf(randf_range(-4.5, 4.5), -4.8, 4.8)
			var ds_player := fmod(player_s - s + total_len, total_len)
			if ds_player > 0.0 and ds_player < 18.0 and absf(player_lat - lat) < 2.6:
				r["target_lat"] = -4.6 if player_lat > 0.0 else 4.6

			var lat_err := float(r["target_lat"]) - lat
			var steer_tgt := clampf(lat_err * 0.45, -1.0, 1.0)
			r["steer"] = lerpf(float(r["steer"]), steer_tgt, clampf(delta * 5.0, 0.0, 1.0))
			lat = clampf(lat + lat_err * clampf(delta * 1.45, 0.0, 1.0), -5.6, 5.6)

			var acc := float(r["accel"]) * (0.95 if spd < tgt_spd else 1.55)
			spd = move_toward(spd, tgt_spd, acc * delta)
			s = fmod(s + spd * delta, total_len)
			if s < 0.0: s += total_len

			if prev_s > total_len * 0.85 and s < total_len * 0.15:
				r["lap"] = int(r["lap"]) + 1
				if not bool(r["finished"]) and int(r["lap"]) > total_laps:
					r["finished"] = true
					r["finish_time"] = race_time

			r["s"] = s; r["lat"] = lat; r["speed"] = spd
			r["total_progress"] = float(int(r["lap"]) - 1) * total_len + s
			r["wheel_spin"] = float(r["wheel_spin"]) - (spd / 0.340) * delta
			_place_rival(r)

			var wheels: Dictionary = r["wheels"]
			var fs := -float(r["steer"]) * deg_to_rad(18.0)
			var sp := float(r["wheel_spin"])
			for wk in wheels.keys():
				var wn: Node3D = wheels[wk]
				if is_instance_valid(wn):
					wn.basis = Basis(Vector3.UP, fs if (wk == "FL" or wk == "FR") else 0.0) * Basis(Vector3.RIGHT, sp)

	# Build unified standings (multiplayer-ready schema!)
	var entries: Array[Dictionary] = [{
		"id": "local",
		"name": str(_world.get("gt_profile").driver_name) if _world.get("gt_profile") != null else "YOU",
		"car_name": str(_world.call("_car_label")),
		"is_local": true,
		"is_ai": false,
		"progress": player_progress,
		"finished": bool(_world.get("race_finished")),
		"finish_time": float(_world.get("race_total_time")),
	}]
	var dots: Array[Vector2] = []
	for r in rivals:
		var rn: Node3D = r["node"]
		if rn != null and is_instance_valid(rn):
			dots.append(Vector2(rn.global_position.x, rn.global_position.z))
		entries.append({
			"id": r["id"],
			"name": r["name"],
			"car_name": r["car_name"],
			"is_local": false,
			"is_ai": true,
			"progress": float(r["total_progress"]),
			"finished": bool(r["finished"]),
			"finish_time": float(r["finish_time"]),
		})

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["finished"]) and bool(b["finished"]):
			return float(a["finish_time"]) < float(b["finish_time"])
		if bool(a["finished"]) != bool(b["finished"]):
			return bool(a["finished"])
		return float(a["progress"]) > float(b["progress"])
	)

	var player_pos := 1
	for i in range(entries.size()):
		entries[i]["position"] = i + 1
		if bool(entries[i]["is_local"]):
			player_pos = i + 1

	return {
		"player_pos": player_pos,
		"total_racers": entries.size(),
		"positions_2d": dots,
		"standings": entries,
	}


func soft_collide_player(player_s: float, player_lat: float, total_len: float) -> Vector2:
	# Returns push vector (ds, dlat) if player brushes against an AI rival!
	for r in rivals:
		var rs := float(r["s"])
		var rlat := float(r["lat"])
		var ds := fmod(player_s - rs + total_len * 1.5, total_len) - total_len * 0.5
		if absf(ds) < 4.5 and absf(player_lat - rlat) < 1.95:
			var push_lat := 1.0 if player_lat >= rlat else -1.0
			return Vector2(0.0, push_lat * (1.95 - absf(player_lat - rlat)) * 0.45)
	return Vector2.ZERO


func check_stunts(player_s: float, player_lat: float, player_spd: float, total_len: float) -> Dictionary:
	var drafting := false
	var near_miss := false
	var nm_id := ""
	if player_spd > 20.0:
		for r in rivals:
			var rs := float(r["s"])
			var rlat := float(r["lat"])
			# Signed distance: negative means player is behind rival; positive means ahead
			var ds := fmod(player_s - rs + total_len * 1.5, total_len) - total_len * 0.5
			var dl := absf(player_lat - rlat)
			if ds < -5.5 and ds > -32.0 and dl < 2.45:
				drafting = true
			if absf(ds) < 4.8 and dl >= 1.95 and dl <= 3.35 and player_spd > float(r["speed"]) + 3.5:
				near_miss = true
				nm_id = str(r["id"])
	return {"drafting": drafting, "near_miss": near_miss, "near_miss_id": nm_id}
