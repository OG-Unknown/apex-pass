shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Pass 06A — AAA Dual-Scale Asphalt 8 Motorsport Tarmac (Fast Vulkan mobile!)
// Macro: Poly Haven asphalt_02 (patchy weathered tarmac, real natural cracks & lanes)
// Detail: Poly Haven asphalt_04 (crisp stone-grit aggregate within 0–38m, RNM blended)
// High-contrast specular roughness: 0.16–0.28 polished tire grooves vs 0.74–0.90 coarse shoulders
// Normal-broken grazing micro-glint reflections for taillights & nitro (NO blurry airbrush blob!)

uniform sampler2D diff_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_r, filter_linear_mipmap, repeat_enable;

uniform sampler2D detail_diff_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_nor_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_rough_tex : hint_roughness_r, filter_linear_mipmap, repeat_enable;

uniform float road_width = 16.0;
uniform float track_length = 1900.0;
uniform float tunnel_start_s = 455.0;
uniform float tunnel_end_s = 609.0;
uniform vec3 car_world_pos = vec3(0.0, 0.0, 0.0);
uniform vec3 car_fwd_dir = vec3(0.0, 0.0, -1.0);
uniform float nitro_glow : hint_range(0.0, 1.5) = 0.0;
uniform float brake_glow : hint_range(0.0, 1.5) = 0.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Reoriented Normal Mapping (RNM) — blends macro + sharp stone-grit detail normals without flattening Z
vec3 blend_rnm(vec3 n1, vec3 n2) {
	vec3 t = n1 + vec3(0.0, 0.0, 1.0);
	vec3 u = n2 * vec3(-1.0, -1.0, 1.0);
	return normalize(t * dot(t, u) - u * t.z);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float u = (UV.x - 0.5) * road_width;
	float s = UV.y;
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float detail_w = 1.0 - smoothstep(10.0, 36.0, cam_dist);
	float nor_fade = 1.0 - smoothstep(18.0, 62.0, cam_dist);

	// 1:1 square world-space tiling (s is in meters, UV.x spans 16.0m):
	// Macro ~8.9m/tile (UV * 1.8 across road), Detail ~1.45m/tile (UV * 11.0 across road)
	vec2 uv_macro = vec2(UV.x * 1.8, s * 0.1125);
	vec2 uv_detail = vec2(UV.x * 11.0, s * 0.6875);

	vec3 diff_m = texture(diff_tex, uv_macro).rgb;
	vec3 nor_m_raw = texture(nor_tex, uv_macro).rgb;
	float rough_m = texture(rough_tex, uv_macro).r;
	float luma_m = dot(diff_m, vec3(0.299, 0.587, 0.114));

	vec3 n_macro = normalize(nor_m_raw * 2.0 - 1.0);
	vec3 n_comb = n_macro;

	// High-frequency crisp asphalt stone-grit detail (sampled close up via textureGrad -> fast, zero seam!)
	vec2 ddx_d = dFdx(uv_detail);
	vec2 ddy_d = dFdy(uv_detail);
	float detail_a = 0.5;
	float detail_rough = rough_m;
	if (cam_dist < 40.0) {
		vec3 diff_d = textureGrad(detail_diff_tex, uv_detail, ddx_d, ddy_d).rgb;
		vec3 nor_d_raw = textureGrad(detail_nor_tex, uv_detail, ddx_d, ddy_d).rgb;
		float r_d = textureGrad(detail_rough_tex, uv_detail, ddx_d, ddy_d).r;
		float luma_d = dot(diff_d, vec3(0.299, 0.587, 0.114));

		detail_a = mix(0.5, luma_d, detail_w);
		detail_rough = mix(rough_m, r_d, detail_w * 0.68);

		vec3 n_det = normalize(nor_d_raw * 2.0 - 1.0);
		n_det = normalize(vec3(n_det.xy * (1.22 * detail_w), n_det.z));
		n_comb = blend_rnm(n_macro, n_det);
	}

	// Patchy macro weathered asphalt + subtle repaved lane variation (1 lightweight vnoise call!)
	float patch_n = vnoise(vec2(u * 0.24, s * 0.035));
	float repave = smoothstep(0.35, 0.65, sin(floor(UV.x * 4.0) * 2.3 + s * 0.028) * 0.5 + 0.5);

	float macro_val = clamp(luma_m * 1.18 + (patch_n - 0.5) * 0.20 + (repave - 0.5) * 0.08, 0.0, 1.0);
	float in_tun = smoothstep(tunnel_start_s - 3.0, tunnel_start_s + 5.0, s)
	             * (1.0 - smoothstep(tunnel_end_s - 5.0, tunnel_end_s + 3.0, s));
	// Deep sun-baked charcoal desert tarmac outdoors (warm-neutral) vs cool tunnel concrete-dusted grey
	vec3 dark_out = vec3(0.032, 0.031, 0.030);
	vec3 light_out = vec3(0.098, 0.094, 0.088);
	vec3 dark_tun = vec3(0.035, 0.038, 0.045);
	vec3 light_tun = vec3(0.110, 0.114, 0.124);
	vec3 tarmac = mix(mix(dark_out, light_out, macro_val), mix(dark_tun, light_tun, macro_val), in_tun);
	tarmac *= clamp(1.0 + (detail_a - 0.48) * 0.85 * detail_w, 0.62, 1.44);

	// Twin worn rubber racing grooves (centered at |u| = 2.95m)
	float groove_outer = exp(-pow((abs(u) - 2.95) / 1.15, 2.0));
	float groove_mid = exp(-pow((abs(u) - 1.35) / 0.85, 2.0)) * 0.44;
	float groove = clamp(groove_outer + groove_mid, 0.0, 1.0);
	tarmac = mix(tarmac, tarmac * 0.62, groove * 0.72);

	// Dusty/dark curb-edge grit + sunlit tan desert sand drift along extreme outer asphalt edges!
	float edge_band = clamp(max(1.0 - smoothstep(0.015, 0.095, UV.x), smoothstep(0.905, 0.985, UV.x)), 0.0, 1.0);
	float dust_band = clamp(max(1.0 - smoothstep(0.0, 0.068, UV.x), smoothstep(0.932, 1.0, UV.x)), 0.0, 1.0);
	tarmac = mix(tarmac, vec3(0.052, 0.051, 0.048) * (0.8 + 0.45 * detail_a), edge_band * 0.56);
	tarmac = mix(tarmac, vec3(0.56, 0.43, 0.29) * (0.82 + 0.36 * detail_a), dust_band * (1.0 - in_tun) * (0.42 + 0.32 * patch_n));

	// Weathered FIA edge lines, outdoor double-yellow desert highway centerline & Start/Finish checkers!
	float hw = road_width * 0.5;
	float edge_line = 1.0 - smoothstep(0.072, 0.142, abs(abs(u) - (hw - 0.45)));
	float dash = step(0.55, fract(s / 10.5));
	float tun_center = (1.0 - smoothstep(0.056, 0.106, abs(u))) * dash;
	float dbl_yellow = 1.0 - smoothstep(0.048, 0.088, abs(abs(u) - 0.165));

	float s_wrap = min(s, abs(track_length - s));
	float is_sf = step(s_wrap, 1.55) * step(abs(u), hw - 0.62);
	float chk = mod(floor((u + hw) * 1.15) + floor(s_wrap * 1.25), 2.0);

	float pore_wear = smoothstep(0.25, 0.75, detail_a);
	float wear_chip = smoothstep(0.22, 0.64, patch_n * 0.45 + pore_wear * 0.75);
	float white_raw = clamp(max(edge_line, tun_center * in_tun * 0.88), 0.0, 1.0);
	float yellow_raw = dbl_yellow * (1.0 - in_tun) * 0.94;
	float white_mask = white_raw * mix(0.68, 1.0, pore_wear) * mix(0.76, 1.0, wear_chip);
	float yellow_mask = yellow_raw * mix(0.64, 1.0, pore_wear) * mix(0.74, 1.0, wear_chip);
	float line_mask = max(white_mask, yellow_mask);

	vec3 paint_w = vec3(0.84, 0.82, 0.78) * mix(0.80, 1.06, detail_a);
	vec3 paint_y = vec3(0.92, 0.70, 0.16) * mix(0.78, 1.06, detail_a);
	vec3 alb = mix(tarmac, paint_w, white_mask);
	alb = mix(alb, paint_y, yellow_mask);
	vec3 sf_col = mix(vec3(0.028, 0.030, 0.036), paint_w, chk * mix(0.78, 1.0, pore_wear));
	alb = mix(alb, sf_col, is_sf);

	// High-contrast Asphalt 8 roughness:
	// Polished tire grooves + subtle sheen streaks (0.16..0.28) vs dry coarse shoulders (0.74..0.90)
	float damp_streak = smoothstep(0.42, 0.74, vnoise(vec2(u * 0.95, s * 0.05))) * (1.0 - edge_band);
	float polish_mask = clamp(groove * 0.82 + damp_streak * 0.52, 0.0, 1.0);

	float base_rough = clamp(mix(rough_m, detail_rough, 0.58) * 1.18 + 0.08, 0.56, 0.92);
	float dry_shoulder = mix(base_rough, clamp(0.74 + 0.16 * (1.0 - detail_a), 0.74, 0.90), edge_band * 0.85);
	// Pass 09: Raise outdoor desert groove roughness floor 0.16 -> 0.33 so road reads as sun-baked charcoal tarmac, not icy silver!
	float out_groove_min = mix(0.33, 0.16, in_tun);
	float out_groove_max = mix(0.48, 0.28, in_tun);
	float rough = mix(dry_shoulder, mix(out_groove_min, out_groove_max, 1.0 - polish_mask * 0.65 + (detail_a - 0.5) * 0.32), polish_mask);
	rough = mix(rough, mix(0.58, 0.76, 1.0 - detail_a), line_mask * 0.72);
	rough = clamp(rough, out_groove_min, 0.90);

	// Warm sodium Asphalt 8 tunnel lighting (kills cold outdoor blue sky glare, streaks warm gold every 14m!)
	// Outdoor SPECULAR reduced 0.65 -> 0.22 to kill pale blue-silver sky washout on desert tarmac & bridge!
	vec3 tun_em = vec3(0.0);
	float spec_out = 0.22;
	if (in_tun > 0.001) {
		float bay_phase = fract((s - tunnel_start_s) / 14.0) - 0.5;
		float pool_s = exp(-pow(bay_phase / 0.21, 2.0));
		float pool_lat = 0.30 + 0.70 * exp(-pow(u / 3.8, 2.0));
		float pool = pool_s * pool_lat;
		float exit_flood = smoothstep(tunnel_end_s - 24.0, tunnel_end_s - 0.5, s);
		// Deep moody charcoal tarmac between sodium fixtures vs warm sunlit exit mouth!
		alb *= mix(1.0, max(mix(0.40, 1.06, pool), exit_flood * 1.24), in_tun);
		rough = mix(rough, clamp(rough - 0.10 * groove, 0.14, 0.88), in_tun);
		// Suppress bright cold-blue daylight HDRI sky reflection straight through the solid concrete roof!
		spec_out = mix(0.22, max(0.08 + 0.14 * pool, exit_flood * 0.42), in_tun);
		float groove_spec = (0.30 + 0.70 * (1.0 - rough)) * smoothstep(0.10, 0.86, pool);
		float pool_edge = (0.25 + 0.75 * groove) * pool;
		tun_em = vec3(1.0, 0.74, 0.38) * (groove_spec * 0.58 + pool_edge * 0.16) * in_tun
		       + vec3(1.0, 0.94, 0.78) * exit_flood * in_tun * 0.52;
	}

	// Crisp normal-broken grazing-angle micro-glint reflection streaks behind car (NO blurry fog circle!)
	vec3 em = tun_em;
	vec3 rel = v_world_pos - car_world_pos;
	vec3 fwd = normalize(car_fwd_dir);
	float behind = -dot(rel, fwd);
	vec3 rt_dir = normalize(cross(fwd, vec3(0.0, 1.0, 0.0)));
	float lat = dot(rel, rt_dir);
	float abs_lat = abs(lat);
	if (behind > 0.75 && behind < 9.0 && abs_lat < 2.4) {
		float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		float grazing = pow(1.0 - ndv, 1.15);
		float gloss = pow(clamp(1.0 - rough, 0.0, 1.0), 1.35);

		// Strict pebble micro-facet breakup — zero blurry circle!
		vec2 n_brk = n_comb.xy;
		float facet = clamp(0.45 + dot(n_brk, vec2(0.52, 0.92)) * 2.9, 0.0, 1.0);
		float micro_glint = smoothstep(0.42, 0.92, facet) * smoothstep(0.26, 0.78, detail_a + n_brk.y * 0.45);
		float micro_spec = (0.08 + micro_glint * 2.35) * (0.28 + 1.45 * gloss) * (0.45 + 1.15 * grazing);

		// Tightened ruby taillight pebble sparkle (~60% shorter, hugs cleanly within ~1.8m of bumper!)
		if (behind < 2.65) {
			float lat_disp = abs_lat + n_brk.x * 0.20;
			float tail_len = exp(-pow((behind - 1.50) / 0.72, 2.0)) * smoothstep(0.75, 1.12, behind) * (1.0 - smoothstep(2.05, 2.65, behind));
			float tail_lat = exp(-pow((lat_disp - 0.64) / 0.24, 2.0));
			em += vec3(1.0, 0.06, 0.03) * tail_len * tail_lat * micro_spec * (0.72 + 1.05 * brake_glow);
		}

		// Twin electric cyan-to-royal-violet nitro pebble sparkles strictly behind exhausts
		if (nitro_glow > 0.01) {
			float nit_len = exp(-pow((behind - 3.0) / 2.35, 2.0)) * smoothstep(0.75, 1.15, behind);
			float nit_lat = exp(-pow((abs_lat + n_brk.x * 0.24) / 0.56, 2.0));
			float nit_twin = 0.42 + 0.58 * exp(-pow((abs_lat - 0.36) / 0.16, 2.0));
			vec3 nit_col = mix(vec3(0.10, 0.64, 1.0), vec3(0.56, 0.14, 1.0), clamp((behind - 1.2) / 3.4, 0.0, 1.0));
			em += nit_col * nit_len * nit_lat * nit_twin * micro_spec * nitro_glow * 2.85;
		}
	}

	ALBEDO = alb;
	EMISSION = em;
	NORMAL_MAP = n_comb * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(0.42, 1.18, nor_fade);
	METALLIC = 0.0;
	ROUGHNESS = rough;
	SPECULAR = spec_out;
}
