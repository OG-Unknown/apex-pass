shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_ao : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_disp : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaves_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaves_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sky_panorama : source_color, filter_linear_mipmap, repeat_enable;

uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform vec3 car_pos = vec3(0.0, 0.0, 0.0);
uniform vec3 car_forward = vec3(0.0, 0.0, -1.0);
uniform vec3 car_right = vec3(1.0, 0.0, 0.0);
uniform float total_track_len = 4070.0;

varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying vec3 v_world_tan;
varying vec3 v_world_bin;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p *= 2.13; a *= 0.5; }
	return v;
}
float loop_dist(float s, float center, float len_m) {
	float d = abs(s - center);
	return min(d, max(len_m - d, 0.0));
}
// EXACTLY 5 curated, organic, dazzling hero water puddle patches along the 4.07 km circuit!
// Returns vec2(mirror_puddle_mask, damp_obsidian_halo_mask)
vec2 hero_puddles_5(float s_m, float ux, vec2 wp, float disp) {
	float organic = fbm(wp * 0.52 + vec2(2.3, 6.1)) * 0.42 + vnoise(wp * 1.85) * 0.22 + (0.5 - disp) * 0.14;
	float field = 0.0;
	// 1. Start/Finish straight — spans beneath car rear wheels out across checkered line!
	float d1 = length(vec2(loop_dist(s_m, 13.5, total_track_len) / 10.0, (ux - 0.65) / 0.25));
	// 2. Sweeping mid-course drift corner (porsche_drift_action!)
	float d2 = length(vec2(loop_dist(s_m, 838.0, total_track_len) / 11.0, (ux - 0.43) / 0.27));
	// 3. Banked hairpin exit (ferrari_drift_action!)
	float d3 = length(vec2(loop_dist(s_m, 1924.0, total_track_len) / 12.0, (ux - 0.59) / 0.28));
	// 4. Summit ridge vista overlook
	float d4 = length(vec2(loop_dist(s_m, 2850.0, total_track_len) / 10.0, (ux - 0.72) / 0.25));
	// 5. Final chicane braking zone approaching gantry
	float d5 = length(vec2(loop_dist(s_m, 3680.0, total_track_len) / 10.5, (ux - 0.31) / 0.25));

	field = max(field, 1.18 - d1 + organic * 0.48 - 0.28);
	field = max(field, 1.18 - d2 + organic * 0.50 - 0.28);
	field = max(field, 1.18 - d3 + organic * 0.50 - 0.28);
	field = max(field, 1.18 - d4 + organic * 0.48 - 0.28);
	field = max(field, 1.18 - d5 + organic * 0.48 - 0.28);

	float p_mask = smoothstep(0.45, 0.51, field);
	float wet_rim = smoothstep(0.14, 0.45, field) * (1.0 - p_mask);
	return vec2(p_mask, wet_rim);
}
vec2 gentle_ripples(vec2 wp, float t) {
	vec2 g = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		float scale = (layer == 0) ? 2.6 : 4.8;
		vec2 p = wp * scale + vec2(float(layer) * 9.7, float(layer) * 4.3);
		vec2 cell = floor(p); vec2 local = fract(p) - 0.5;
		float rnd = hash21(cell + float(layer) * 19.1);
		float active_mask = smoothstep(0.54, 0.86, rnd);
		vec2 center = (vec2(hash21(cell + 1.7), hash21(cell + 9.2)) - 0.5) * 0.42;
		float life = fract(t * (0.34 + rnd * 0.28) + rnd);
		vec2 dvec = local - center;
		float dist = length(dvec) + 1e-4;
		float ring_r = life * 0.42;
		float fade = (1.0 - life) * (1.0 - life) * smoothstep(0.0, 0.14, life);
		float wave = sin((dist - ring_r) * 58.0) * exp(-abs(dist - ring_r) * 26.0) * fade * active_mask;
		g += (dvec / dist) * wave * 0.085;
	}
	return g;
}
vec2 dir_to_equirect(vec3 d) {
	vec3 n = normalize(d);
	return vec2(atan(n.z, n.x) / (2.0 * PI) + 0.5, acos(clamp(n.y, -1.0, 1.0)) / PI);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_world_tan = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	v_world_bin = normalize(cross(v_world_norm, v_world_tan));
}

void fragment() {
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	vec2 road_uv = vec2(UV.x * 4.4, UV.y * 2.8);
	vec2 micro_uv = vec2(UV.x * 19.5, UV.y * 12.2);

	// Smooth linear-interpolated POM stone aggregate relief (zero hard step bands!)
	float pom_fade = 1.0 - smoothstep(14.0, 42.0, cam_dist);
	vec2 pom_uv = road_uv;
	if (pom_fade > 0.01) {
		vec3 vt = normalize(vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.34)));
		vec2 max_off = vt.xy / max(vt.z, 0.44) * (0.014 * pom_fade);
		float step_h = 1.0 / 4.0;
		vec2 step_uv = max_off * step_h;
		vec2 cur_uv = road_uv;
		vec2 prev_uv = road_uv;
		float cur_l = 0.0;
		float cur_d = 1.0 - texture(asphalt_disp, cur_uv).r;
		float prev_d = cur_d;
		for (int i = 0; i < 4; i++) {
			if (cur_l >= cur_d) break;
			prev_uv = cur_uv;
			prev_d = cur_d;
			cur_uv -= step_uv;
			cur_d = 1.0 - texture(asphalt_disp, cur_uv).r;
			cur_l += step_h;
		}
		float after_d = cur_d - cur_l;
		float before_d = prev_d - cur_l + step_h;
		float w = clamp(after_d / max(after_d - before_d, 0.001), 0.0, 1.0);
		pom_uv = mix(cur_uv, prev_uv, w);
	}

	vec3 alb = texture(asphalt_albedo, pom_uv).rgb;
	vec3 alb_micro = texture(asphalt_albedo, micro_uv).rgb;
	vec3 n_tex = texture(asphalt_normal, pom_uv).rgb;
	vec3 n_micro = texture(asphalt_normal, micro_uv).rgb;
	float r_tex = texture(asphalt_rough, pom_uv).r;
	float ao_tex = texture(asphalt_ao, pom_uv).r;
	float disp = texture(asphalt_disp, pom_uv).r;

	float macro = fbm(v_world_pos.xz * 0.14);
	float wear = fbm(v_world_pos.xz * 2.6);
	float sparkle = hash21(floor(v_world_pos.xz * 180.0));

	// Authentic weathered alpine asphalt: crisp mineral stone aggregate + subtle patch repairs!
	alb = mix(alb, alb_micro, 0.32 * (1.0 - smoothstep(10.0, 32.0, cam_dist)));
	float patch_m = smoothstep(0.66, 0.72, fbm(v_world_pos.xz * 0.085 + vec2(5.1, 2.7)));
	alb *= ao_tex * mix(0.18, 0.30, macro) * mix(0.76, 1.24, disp);
	alb = mix(alb, alb * 0.72, patch_m * 0.45);

	// Fine tar-sealed thermal cracks
	float cn = fbm(v_world_pos.xz * 0.72 + vec2(3.1, 7.4));
	float crack_fade = 1.0 - smoothstep(26.0, 88.0, cam_dist);
	float crack_mask = smoothstep(0.935, 0.986, 1.0 - abs(cn * 2.0 - 1.0)) * smoothstep(0.45, 0.72, macro) * crack_fade;
	alb = mix(alb, vec3(0.014, 0.015, 0.018), crack_mask * 0.88);

	// Tire-polished racing line tracks (subtle darker sheen where tires wear aggregate!)
	float r1 = exp(-pow((UV.x - 0.24) / 0.070, 2.0));
	float r2 = exp(-pow((UV.x - 0.37) / 0.066, 2.0));
	float r3 = exp(-pow((UV.x - 0.63) / 0.070, 2.0));
	float r4 = exp(-pow((UV.x - 0.77) / 0.078, 2.0));
	float ruts = clamp(r1 + r2 + r3 + r4, 0.0, 1.0);
	alb *= mix(1.0, 0.68, ruts * 0.62);

	// Crisp screen-space AA (fwidth) double-yellow & white shoulder lines
	float aa_x = max(fwidth(UV.x) * 1.35, 0.0028);
	float yl = smoothstep(0.0105 + aa_x, 0.0082 - aa_x * 0.35, abs(UV.x - 0.482));
	float yr = smoothstep(0.0105 + aa_x, 0.0082 - aa_x * 0.35, abs(UV.x - 0.518));
	float ymask = max(yl, yr) * mix(0.76, 0.97, smoothstep(0.18, 0.65, wear));
	float wl = smoothstep(0.0125 + aa_x, 0.0095 - aa_x * 0.35, abs(UV.x - 0.052));
	float wr = smoothstep(0.0125 + aa_x, 0.0095 - aa_x * 0.35, abs(UV.x - 0.948));
	float wmask = max(wl, wr) * mix(0.76, 0.97, smoothstep(0.18, 0.65, wear));
	alb = mix(alb, vec3(0.68, 0.42, 0.045), ymask * 0.92);
	alb = mix(alb, vec3(0.62, 0.63, 0.59), wmask * 0.90);

	// Checkered Start/Finish line
	float sf_s = UV.y * 6.5;
	if (sf_s >= 0.0 && sf_s <= 2.8 && UV.x > 0.058 && UV.x < 0.942) {
		float cx = floor(UV.x * 16.0);
		float cy = floor(sf_s / 0.7);
		float is_w = mod(cx + cy, 2.0);
		alb = mix(alb, mix(vec3(0.025, 0.027, 0.032), vec3(0.76, 0.78, 0.76), is_w), smoothstep(0.16, 0.64, wear + 0.28) * 0.88);
	}

	// Gritty shoulder dust & stray damp forest pine needles
	float edge_n = fbm(v_world_pos.xz * 3.8) * 0.068;
	float edge_d = clamp(smoothstep(0.11 + edge_n, 0.0, UV.x) + smoothstep(0.89 - edge_n, 1.0, UV.x), 0.0, 1.0);
	float leaf_patch = smoothstep(0.32, 0.74, fbm(v_world_pos.xz * 2.1 + vec2(1.4, 5.2)));
	vec3 leaf_alb = texture(leaves_albedo, v_world_pos.xz * 0.85).rgb * vec3(0.34, 0.28, 0.19);
	vec3 leaf_nrm = texture(leaves_normal, v_world_pos.xz * 0.85).rgb;
	float leaf_mask = edge_d * leaf_patch * 0.86;
	alb = mix(alb, leaf_alb, leaf_mask);

	// ONLY 5 dazzling hero puddle patches along the 4.07 km circuit!
	vec2 pm = hero_puddles_5(sf_s, UV.x, v_world_pos.xz, disp);
	float puddle = pm.x * (1.0 - leaf_mask * 0.82);
	float wet_rim = pm.y * (1.0 - leaf_mask * 0.55);

	// Damp obsidian darkened asphalt halo around puddles (matte-satin, ZERO frosted white ring!)
	alb *= mix(1.0, 0.20, wet_rim);
	alb *= mix(1.0, 0.075, puddle);

	float n_fade = 1.0 - smoothstep(22.0, 82.0, cam_dist);
	float micro_fade = 1.0 - smoothstep(10.0, 36.0, cam_dist);
	vec3 n_road = mix(n_tex * 2.0 - 1.0, n_micro * 2.0 - 1.0, 0.34 * micro_fade);
	n_road = normalize(mix(n_road, leaf_nrm * 2.0 - 1.0, leaf_mask * 0.72));
	vec2 drop_n = gentle_ripples(v_world_pos.xz, TIME + 2.3) * (1.0 - smoothstep(22.0, 62.0, cam_dist));
	vec2 wind_n = vec2(vnoise(v_world_pos.xz * 8.2 + vec2(TIME * 0.24, 0.0)) - 0.5,
	                   vnoise(v_world_pos.xz * 8.2 + vec2(0.0, TIME * 0.20)) - 0.5) * 0.026;
	n_road.xy = mix(n_road.xy * (1.28 * n_fade), drop_n + wind_n, puddle);
	NORMAL_MAP = n_road * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(1.22 * n_fade + 0.10, 0.068, puddle);

	// TRUE NON-METALLIC LIQUID WATER: dark glassy pool with cool-silver sky shimmer + crisp SSR car/tree reflections!
	vec3 V_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 N_ref = normalize(v_world_norm + (v_world_tan * n_road.x + v_world_bin * n_road.y) * mix(0.16, 0.026, puddle));
	vec3 R_world = reflect(-V_world, N_ref);
	R_world.y = max(R_world.y, 0.012);
	vec2 eq_uv = dir_to_equirect(R_world);
	eq_uv.x = fract(eq_uv.x + 0.10);
	vec3 sky_refl = texture(sky_panorama, eq_uv).rgb * mix(0.82, 0.40, smoothstep(0.68, 0.04, UV.x));
	float sky_l = dot(sky_refl, vec3(0.2126, 0.7152, 0.0722));
	sky_refl += sky_refl * pow(smoothstep(0.50, 0.96, sky_l), 2.2) * 1.6;
	sky_refl = mix(sky_refl, sky_refl * vec3(0.72, 0.88, 1.14), 0.36);

	float ndv = clamp(dot(N_ref, V_world), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - ndv, 3.8);
	float sky_mix = clamp(fresnel * puddle * 0.38, 0.0, 0.42);
	vec3 final_col = mix(alb, sky_refl * 0.42, sky_mix);

	// Crisp diamond sun specular glint on mirror water & quartz aggregate!
	float sun_spec = pow(max(dot(R_world, normalize(sun_dir)), 0.0), 280.0) * puddle * 3.8;
	float wet_glint = pow(max(dot(R_world, normalize(sun_dir)), 0.0), 36.0) * (1.0 - puddle) * wet_rim * disp * 1.0;
	float quartz = smoothstep(0.92, 0.99, sparkle) * (1.0 - puddle) * (1.0 - smoothstep(4.0, 18.0, cam_dist)) * 0.10;
	final_col += vec3(1.0, 0.88, 0.62) * (sun_spec + wet_glint * 0.18 + quartz);

	// Grounded car shadow + dark wet tire tracks + blazing taillight mirror reflection inside puddles!
	vec3 rel = v_world_pos - car_pos;
	float along = dot(rel, car_forward);
	float across = dot(rel, car_right);
	final_col *= (1.0 - smoothstep(1.18, 0.74, abs(across)) * smoothstep(2.42, 1.80, abs(along)) * 0.95);
	final_col *= (1.0 - exp(-(pow((abs(across) - 0.86) / 0.22, 2.0) + pow((abs(along) - 1.34) / 0.34, 2.0))) * 0.86);

	float trk = 0.0;
	if (along < -1.1) {
		float trk_len = exp(-max(0.0, -along - 1.2) * 0.065);
		trk = (exp(-pow((across + 0.84) / 0.125, 2.0)) + exp(-pow((across - 0.84) / 0.125, 2.0))) * trk_len;
		final_col *= (1.0 - trk * 0.44 * (1.0 - puddle * 0.70));
	}
	if (along < -1.85) {
		float bd = max(0.0, -along - 2.15);
		float s_len = exp(-bd * 0.52);
		float l_b = exp(-pow((across + 0.72) / (0.11 + bd * 0.056), 2.0));
		float r_b = exp(-pow((across - 0.72) / (0.11 + bd * 0.056), 2.0));
		float tail_r = (l_b + r_b) * s_len * (0.04 + puddle * 2.1 + wet_rim * 0.40 + trk * 0.14) * (0.35 + 0.65 * fresnel);
		final_col += vec3(0.95, 0.015, 0.022) * tail_r * 0.95;
	}

	ALBEDO = final_col;
	float dry_rough = clamp(r_tex * 0.54 + 0.40 - ruts * 0.08 - crack_mask * 0.14 + leaf_mask * 0.18, 0.36, 0.92);
	float wet_rough = clamp(mix(dry_rough, 0.34, wet_rim) - trk * 0.05, 0.30, 0.90);
	ROUGHNESS = mix(wet_rough, 0.018, puddle);
	METALLIC = 0.0;
	SPECULAR = mix(mix(0.32, 0.44, wet_rim), 0.58, puddle);
}
