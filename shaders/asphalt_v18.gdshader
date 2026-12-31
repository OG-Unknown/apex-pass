shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Apex Pass V18 — Hyper-Real Dark Alpine Asphalt + REAL-TIME Planar Mirror Reflections on EXACTLY 5 Puddles!
// Runs identically stunning on BOTH Mobile 4GB (GL Compatibility) and Ultra (Forward+ Vulkan) with ZERO SSR stripes!

uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_ao : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_disp : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaves_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaves_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sky_panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mirror_tex : source_color, filter_linear, repeat_disable;

uniform mat4 mirror_vp;
uniform float has_mirror = 0.0;
uniform float mirror_flip_y = 0.0;
uniform float is_mobile = 0.0;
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
float fbm3(vec2 p) {
	float v = 0.0; float a = 0.52;
	for (int i = 0; i < 3; i++) { v += a * vnoise(p); p *= 2.13; a *= 0.48; }
	return v;
}
float loop_dist(float s, float center, float len_m) {
	float d = abs(s - center);
	return min(d, max(len_m - d, 0.0));
}

// EXACTLY 5 curated, organic, dazzling liquid-mirror puddle patches across the 4.07 km circuit!
vec2 hero_puddles_5(float s_m, float ux, vec2 wp, float disp) {
	float organic = fbm3(wp * 0.48 + vec2(2.3, 6.1)) * 0.44 + vnoise(wp * 1.65) * 0.22 + (0.5 - disp) * 0.14;
	float field = 0.0;
	// 1. Start/Finish hero puddle: spans under rear tail (ruby taillight streak!) across checkered line & gantry lights!
	float d1 = length(vec2(loop_dist(s_m, -1.5, total_track_len) / 17.0, (ux - 0.56) / 0.36));
	// 2. Sweeping mid-course drift bend (car drifts RIGHT across it!)
	float d2 = length(vec2(loop_dist(s_m, 882.0, total_track_len) / 15.5, (ux - 0.50) / 0.36));
	// 3. Banked hairpin exit (Ferrari drifts RIGHT across it!)
	float d3 = length(vec2(loop_dist(s_m, 1974.0, total_track_len) / 15.5, (ux - 0.52) / 0.36));
	// 4. Summit ridge vista overlook
	float d4 = length(vec2(loop_dist(s_m, 2850.0, total_track_len) / 13.5, (ux - 0.66) / 0.30));
	// 5. Final chicane braking zone approaching Start/Finish
	float d5 = length(vec2(loop_dist(s_m, 3680.0, total_track_len) / 14.0, (ux - 0.36) / 0.30));

	field = max(field, 1.24 - d1 + organic * 0.50 - 0.25);
	field = max(field, 1.24 - d2 + organic * 0.52 - 0.25);
	field = max(field, 1.24 - d3 + organic * 0.52 - 0.25);
	field = max(field, 1.24 - d4 + organic * 0.50 - 0.25);
	field = max(field, 1.24 - d5 + organic * 0.50 - 0.25);

	float p_mask = smoothstep(0.45, 0.50, field);
	float wet_rim = smoothstep(0.08, 0.45, field) * (1.0 - p_mask);
	return vec2(p_mask, wet_rim);
}

vec2 puddle_ripples(vec2 wp, float t) {
	vec2 g = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		float scale = (layer == 0) ? 2.4 : 4.6;
		vec2 p = wp * scale + vec2(float(layer) * 9.7, float(layer) * 4.3);
		vec2 cell = floor(p); vec2 local = fract(p) - 0.5;
		float rnd = hash21(cell + float(layer) * 19.1);
		float active_mask = smoothstep(0.50, 0.86, rnd);
		vec2 center = (vec2(hash21(cell + 1.7), hash21(cell + 9.2)) - 0.5) * 0.40;
		float life = fract(t * (0.34 + rnd * 0.28) + rnd);
		vec2 dvec = local - center;
		float dist = length(dvec) + 1e-4;
		float ring_r = life * 0.42;
		float fade = (1.0 - life) * (1.0 - life) * smoothstep(0.0, 0.14, life);
		float wave = sin((dist - ring_r) * 56.0) * exp(-abs(dist - ring_r) * 24.0) * fade * active_mask;
		g += (dvec / dist) * wave * 0.042;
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
	vec2 road_uv = vec2(UV.x * 3.8, UV.y * 2.5);
	vec2 micro_uv = vec2(UV.x * 16.5, UV.y * 10.8);

	// Crisp linear-interpolated parallax offset on mineral aggregate (1-tap on Mobile, 4-tap on Ultra!)
	float pom_fade = 1.0 - smoothstep(12.0, 38.0, cam_dist);
	vec2 pom_uv = road_uv;
	if (pom_fade > 0.01) {
		vec3 vt = normalize(vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.34)));
		if (is_mobile > 0.5) {
			float h0 = texture(asphalt_disp, road_uv).r;
			pom_uv = road_uv - vt.xy * ((h0 - 0.5) * 0.010 * pom_fade);
		} else {
			vec2 max_off = vt.xy / max(vt.z, 0.44) * (0.014 * pom_fade);
			float step_h = 0.25;
			vec2 step_uv = max_off * step_h;
			vec2 cur_uv = road_uv; vec2 prev_uv = road_uv;
			float cur_l = 0.0; float cur_d = 1.0 - texture(asphalt_disp, cur_uv).r; float prev_d = cur_d;
			for (int i = 0; i < 4; i++) {
				if (cur_l >= cur_d) break;
				prev_uv = cur_uv; prev_d = cur_d;
				cur_uv -= step_uv; cur_d = 1.0 - texture(asphalt_disp, cur_uv).r; cur_l += step_h;
			}
			float after_d = cur_d - cur_l;
			float before_d = prev_d - cur_l + step_h;
			pom_uv = mix(cur_uv, prev_uv, clamp(after_d / max(after_d - before_d, 0.001), 0.0, 1.0));
		}
	}

	vec3 alb = texture(asphalt_albedo, pom_uv).rgb;
	vec3 alb_micro = texture(asphalt_albedo, micro_uv).rgb;
	vec3 n_tex = texture(asphalt_normal, pom_uv).rgb;
	vec3 n_micro = texture(asphalt_normal, micro_uv).rgb;
	float r_tex = texture(asphalt_rough, pom_uv).r;
	float ao_tex = texture(asphalt_ao, pom_uv).r;
	float disp = texture(asphalt_disp, pom_uv).r;

	float macro = fbm3(v_world_pos.xz * 0.13);
	float wear = fbm3(v_world_pos.xz * 2.4);
	float sparkle = hash21(floor(v_world_pos.xz * 210.0));

	// DARK, RICH, HIGH-CONTRAST WET ALPINE GRANITE TARMAC (ZERO pale flat clay!)
	alb = mix(alb, alb_micro, 0.40 * (1.0 - smoothstep(8.0, 32.0, cam_dist)));
	float patch_m = smoothstep(0.64, 0.70, fbm3(v_world_pos.xz * 0.08 + vec2(5.1, 2.7)));
	alb *= ao_tex * mix(0.19, 0.29, macro) * mix(0.68, 1.32, disp) * vec3(0.92, 0.96, 1.05);
	alb = mix(alb, alb * 0.62, patch_m * 0.50);

	// Procedural tar-sealed alpine cracks complementing asphalt_02's real cracks!
	float cn = fbm3(v_world_pos.xz * 0.68 + vec2(3.1, 7.4));
	float crack_fade = 1.0 - smoothstep(26.0, 88.0, cam_dist);
	float crack_mask = smoothstep(0.935, 0.985, 1.0 - abs(cn * 2.0 - 1.0)) * smoothstep(0.42, 0.72, macro) * crack_fade;
	alb = mix(alb, vec3(0.008, 0.009, 0.012), crack_mask * 0.92);

	// Darkened tire-polished racing-line ruts
	float r1 = exp(-pow((UV.x - 0.24) / 0.072, 2.0));
	float r2 = exp(-pow((UV.x - 0.37) / 0.068, 2.0));
	float r3 = exp(-pow((UV.x - 0.63) / 0.072, 2.0));
	float r4 = exp(-pow((UV.x - 0.77) / 0.080, 2.0));
	float ruts = clamp(r1 + r2 + r3 + r4, 0.0, 1.0);
	alb *= mix(1.0, 0.60, ruts * 0.68);

	// Screen-space AA (fwidth) weathered double-yellow & white shoulder lines
	float aa_x = max(fwidth(UV.x) * 1.35, 0.0028);
	float yl = smoothstep(0.0106 + aa_x, 0.0080 - aa_x * 0.35, abs(UV.x - 0.482));
	float yr = smoothstep(0.0106 + aa_x, 0.0080 - aa_x * 0.35, abs(UV.x - 0.518));
	float ymask = max(yl, yr) * mix(0.76, 0.98, smoothstep(0.18, 0.65, wear));
	float wl = smoothstep(0.0126 + aa_x, 0.0094 - aa_x * 0.35, abs(UV.x - 0.052));
	float wr = smoothstep(0.0126 + aa_x, 0.0094 - aa_x * 0.35, abs(UV.x - 0.948));
	float wmask = max(wl, wr) * mix(0.76, 0.98, smoothstep(0.18, 0.65, wear));
	alb = mix(alb, vec3(0.72, 0.44, 0.04), ymask * 0.92);
	alb = mix(alb, vec3(0.66, 0.67, 0.63), wmask * 0.90);

	// Checkered Start/Finish line
	float sf_s = UV.y * 6.5;
	if (sf_s >= 0.0 && sf_s <= 2.8 && UV.x > 0.058 && UV.x < 0.942) {
		float cx = floor(UV.x * 16.0);
		float cy = floor(sf_s / 0.7);
		float is_w = mod(cx + cy, 2.0);
		alb = mix(alb, mix(vec3(0.02, 0.022, 0.026), vec3(0.80, 0.82, 0.80), is_w), smoothstep(0.16, 0.64, wear + 0.28) * 0.90);
	}

	// Authentic scattered damp pine-needle/leaf shoulder debris
	float edge_n = fbm3(v_world_pos.xz * 3.8) * 0.072;
	float edge_d = clamp(smoothstep(0.12 + edge_n, 0.0, UV.x) + smoothstep(0.88 - edge_n, 1.0, UV.x), 0.0, 1.0);
	float leaf_patch = smoothstep(0.30, 0.72, fbm3(v_world_pos.xz * 2.1 + vec2(1.4, 5.2)));
	vec3 leaf_alb = texture(leaves_albedo, v_world_pos.xz * 0.85).rgb * vec3(0.26, 0.20, 0.13);
	vec3 leaf_nrm = texture(leaves_normal, v_world_pos.xz * 0.85).rgb;
	float leaf_mask = edge_d * leaf_patch * 0.88;
	alb = mix(alb, leaf_alb, leaf_mask);

	// ONLY 5 DAZZLING LIQUID-MIRROR PUDDLE PATCHES across the entire 4.07 km circuit!
	vec2 pm = hero_puddles_5(sf_s, UV.x, v_world_pos.xz, disp);
	float puddle = pm.x * (1.0 - leaf_mask * 0.78);
	float wet_rim = pm.y * (1.0 - leaf_mask * 0.55);

	// Dark obsidian wet-asphalt transition rim -> liquid water looks 3D & razor-sharp!
	alb *= mix(1.0, 0.22, wet_rim);
	alb *= mix(1.0, 0.06, puddle);

	float n_fade = 1.0 - smoothstep(22.0, 88.0, cam_dist);
	float micro_fade = 1.0 - smoothstep(10.0, 38.0, cam_dist);
	vec3 n_road = mix(n_tex * 2.0 - 1.0, n_micro * 2.0 - 1.0, 0.42 * micro_fade);
	n_road = normalize(mix(n_road, leaf_nrm * 2.0 - 1.0, leaf_mask * 0.75));
	vec2 drop_n = puddle_ripples(v_world_pos.xz, TIME + 2.3) * (1.0 - smoothstep(22.0, 62.0, cam_dist));
	vec2 wind_n = vec2(vnoise(v_world_pos.xz * 8.0 + vec2(TIME * 0.22, 0.0)) - 0.5,
	                   vnoise(v_world_pos.xz * 8.0 + vec2(0.0, TIME * 0.19)) - 0.5) * 0.014;
	n_road.xy = mix(n_road.xy * (1.58 * n_fade), drop_n + wind_n, puddle);
	NORMAL_MAP = n_road * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(1.62 * n_fade + 0.14, 0.04, puddle);

	// Fallback high-dynamic-range equirectangular sky reflection (used at edges or when mirror disabled)
	vec3 V_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 N_ref = normalize(v_world_norm + (v_world_tan * n_road.x + v_world_bin * n_road.y) * mix(0.14, 0.014, puddle));
	vec3 R_world = reflect(-V_world, N_ref);
	R_world.y = max(R_world.y, 0.012);
	vec2 eq_uv = dir_to_equirect(R_world);
	eq_uv.x = fract(eq_uv.x + 0.10);
	vec3 sky_refl = texture(sky_panorama, eq_uv).rgb * mix(1.02, 0.58, smoothstep(0.68, 0.04, UV.x));
	float sky_l = dot(sky_refl, vec3(0.2126, 0.7152, 0.0722));
	sky_refl += sky_refl * pow(smoothstep(0.42, 0.90, sky_l), 1.8) * 2.8;

	// REAL-TIME PLANAR MIRROR SAMPLE (reflects ACTUAL Porsche/Ferrari, glowing APEX PASS lights, trees, mountains & sky!)
	vec3 mirror_col = sky_refl;
	if (has_mirror > 0.5 && (puddle > 0.01 || wet_rim > 0.05)) {
		vec4 clip = mirror_vp * vec4(v_world_pos, 1.0);
		vec2 muv = (clip.xy / max(clip.w, 0.001)) * 0.5 + 0.5;
		if (mirror_flip_y > 0.5) {
			muv.y = 1.0 - muv.y;
		}
		// Subtle organic raindrop + wind ripple distortion across mirror glass!
		vec2 rip_off = (drop_n + wind_n) * mix(0.18, 0.10, clamp(cam_dist / 40.0, 0.0, 1.0));
		muv += rip_off;
		float edge_m = smoothstep(0.0, 0.04, muv.x) * smoothstep(1.0, 0.96, muv.x)
		             * smoothstep(0.0, 0.04, muv.y) * smoothstep(1.0, 0.96, muv.y)
		             * step(0.05, clip.w);
		vec3 m_sample = texture(mirror_tex, clamp(muv, vec2(0.002), vec2(0.998))).rgb;
		mirror_col = mix(sky_refl, m_sample, edge_m);
	}

	float ndv = clamp(dot(N_ref, V_world), 0.0, 1.0);
	// Realistic physical water Fresnel: crystal-clear vibrant liquid obsidian mirror glass!
	float fresnel = 0.38 + 0.62 * pow(1.0 - ndv, 2.3);
	float refl_mix = clamp(puddle * fresnel * 0.96 + wet_rim * fresnel * 0.22, 0.0, 0.96);

	// Grounded car contact shadow & tight wheel occlusion
	vec3 rel = v_world_pos - car_pos;
	float along = dot(rel, car_forward);
	float across = dot(rel, car_right);
	float car_sh = (1.0 - smoothstep(1.26, 0.78, abs(across)) * smoothstep(2.54, 1.85, abs(along)) * 0.95);
	float wheel_ao = (1.0 - exp(-(pow((abs(across) - 0.86) / 0.24, 2.0) + pow((abs(along) - 1.34) / 0.38, 2.0))) * 0.90);
	alb *= car_sh * wheel_ao;

	float trk = 0.0;
	if (along < -1.1) {
		float trk_len = exp(-max(0.0, -along - 1.2) * 0.065);
		trk = (exp(-pow((across + 0.84) / 0.125, 2.0)) + exp(-pow((across - 0.84) / 0.125, 2.0))) * trk_len;
		alb *= (1.0 - trk * 0.45 * (1.0 - puddle * 0.65));
	}

	// Emissive razor-sharp mirror reflection (higher contrast & vibrant liquid glass!)
	vec3 refl_tint = mix(mirror_col, mirror_col * vec3(0.96, 0.99, 1.05), 0.12) * 1.24;
	vec3 em_refl = refl_tint * refl_mix * mix(0.84, 1.0, car_sh);

	// Crisp diamond sun sparkle on dry quartz mineral aggregate & mirror water!
	float sun_spec = pow(max(dot(R_world, normalize(sun_dir)), 0.0), 220.0) * puddle * 3.4;
	float wet_glint = pow(max(dot(R_world, normalize(sun_dir)), 0.0), 34.0) * (1.0 - puddle) * (wet_rim * 0.9 + ruts * 0.25) * disp * 0.95;
	float quartz = smoothstep(0.92, 0.99, sparkle) * (1.0 - puddle) * (1.0 - smoothstep(4.0, 20.0, cam_dist)) * 0.035;
	em_refl += vec3(1.0, 0.86, 0.56) * (sun_spec + wet_glint * 0.24 + quartz);

	// Realistic feathered ruby taillight glow gated strictly to wet puddles & damp rims!
	if (along < -1.85) {
		float bd = max(0.0, -along - 2.15);
		float s_len = exp(-bd * 0.62);
		float rip_x = (drop_n.x + wind_n.x) * 0.45 * puddle;
		float l_b = exp(-pow((across + 0.72 + rip_x) / (0.14 + bd * 0.085), 2.0));
		float r_b = exp(-pow((across - 0.72 + rip_x) / (0.14 + bd * 0.085), 2.0));
		float tail_r = (l_b + r_b) * s_len * (0.01 + puddle * 2.4 + wet_rim * 0.48 + trk * 0.10) * (0.38 + 0.62 * fresnel);
		em_refl += vec3(0.96, 0.020, 0.028) * tail_r * 0.85;
	}

	ALBEDO = alb * (1.0 - refl_mix * 0.90);
	EMISSION = em_refl;
	float dry_r = clamp(r_tex * 0.48 + 0.44 - ruts * 0.12 - crack_mask * 0.18 + leaf_mask * 0.20, 0.36, 0.92);
	float wet_r = clamp(mix(dry_r, 0.22, wet_rim) - trk * 0.06, 0.18, 0.90);
	ROUGHNESS = mix(wet_r, 0.04, puddle);
	METALLIC = 0.0;
	SPECULAR = mix(mix(0.32, 0.64, wet_rim), 0.82, puddle);
}
