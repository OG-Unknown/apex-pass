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
vec2 rain_ripples(vec2 wp, float t) {
	vec2 g = vec2(0.0);
	for (int layer = 0; layer < 3; layer++) {
		float scale = (layer == 0) ? 2.4 : ((layer == 1) ? 3.9 : 6.2);
		vec2 p = wp * scale + vec2(float(layer) * 11.3, float(layer) * 5.7);
		vec2 cell = floor(p); vec2 local = fract(p) - 0.5;
		float rnd = hash21(cell + float(layer) * 19.1);
		float active_mask = smoothstep(0.30, 0.72, rnd);
		vec2 center = (vec2(hash21(cell + 1.7), hash21(cell + 9.2)) - 0.5) * 0.44;
		float life = fract(t * (0.42 + rnd * 0.38) + rnd);
		vec2 dvec = local - center;
		float dist = length(dvec) + 1e-4;
		float ring_r = life * 0.44;
		float fade = (1.0 - life) * (1.0 - life) * smoothstep(0.0, 0.12, life);
		float wave = sin((dist - ring_r) * 62.0) * exp(-abs(dist - ring_r) * 24.0) * fade * active_mask;
		g += (dvec / dist) * wave * 0.095;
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
	vec2 road_uv = vec2(UV.x * 4.2, UV.y * 2.65);
	vec2 micro_uv = vec2(UV.x * 16.0, UV.y * 10.0);

	float pom_fade = 1.0 - smoothstep(12.0, 38.0, cam_dist);
	vec2 pom_uv = road_uv;
	if (pom_fade > 0.01) {
		vec3 vt = normalize(vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.30)));
		vec2 max_off = vt.xy / max(vt.z, 0.40) * (0.016 * pom_fade);
		float step_h = 1.0 / 6.0; float cur_l = 0.0;
		vec2 step_uv = max_off * step_h; vec2 cur_uv = road_uv;
		float cur_d = 1.0 - texture(asphalt_disp, cur_uv).r;
		for (int i = 0; i < 6; i++) {
			if (cur_l >= cur_d) break;
			cur_uv -= step_uv; cur_d = 1.0 - texture(asphalt_disp, cur_uv).r; cur_l += step_h;
		}
		pom_uv = cur_uv;
	}

	vec3 alb = texture(asphalt_albedo, pom_uv).rgb;
	vec3 n_tex = texture(asphalt_normal, pom_uv).rgb;
	vec3 n_micro = texture(asphalt_normal, micro_uv).rgb;
	float r_tex = texture(asphalt_rough, pom_uv).r;
	float ao_tex = texture(asphalt_ao, pom_uv).r;
	float disp = texture(asphalt_disp, pom_uv).r;

	float macro = fbm(v_world_pos.xz * 0.16);
	float p_detail = fbm(v_world_pos.xz * 0.62);
	float p_island = fbm(v_world_pos.xz * 1.65 + vec2(4.2, 8.7));
	float wear = fbm(v_world_pos.xz * 2.4);

	float cn = fbm(v_world_pos.xz * 0.78 + vec2(3.1, 7.4));
	float crack_fade = 1.0 - smoothstep(28.0, 95.0, cam_dist);
	float crack_mask = smoothstep(0.925, 0.985, 1.0 - abs(cn * 2.0 - 1.0)) * smoothstep(0.42, 0.70, macro) * crack_fade;

	alb *= ao_tex * mix(0.11, 0.24, macro) * mix(0.80, 1.20, disp);
	alb = mix(alb, vec3(0.012, 0.013, 0.016), crack_mask * 0.84);

	float r1 = exp(-pow((UV.x - 0.24) / 0.072, 2.0));
	float r2 = exp(-pow((UV.x - 0.37) / 0.068, 2.0));
	float r3 = exp(-pow((UV.x - 0.63) / 0.072, 2.0));
	float r4 = exp(-pow((UV.x - 0.77) / 0.082, 2.0));
	float ruts = clamp(r1 + r2 + r3 + r4, 0.0, 1.0);
	alb *= mix(1.0, 0.54, ruts * 0.66);

	// Screen-space AA (fwidth) continuous road lines — zero flickering dashes at ANY distance!
	float aa_x = max(fwidth(UV.x) * 1.35, 0.0028);
	float yl = smoothstep(0.0105 + aa_x, 0.0082 - aa_x * 0.35, abs(UV.x - 0.482));
	float yr = smoothstep(0.0105 + aa_x, 0.0082 - aa_x * 0.35, abs(UV.x - 0.518));
	float ymask = max(yl, yr) * mix(0.76, 0.96, smoothstep(0.20, 0.65, wear));
	float wl = smoothstep(0.0125 + aa_x, 0.0095 - aa_x * 0.35, abs(UV.x - 0.052));
	float wr = smoothstep(0.0125 + aa_x, 0.0095 - aa_x * 0.35, abs(UV.x - 0.948));
	float wmask = max(wl, wr) * mix(0.76, 0.96, smoothstep(0.20, 0.65, wear));
	alb = mix(alb, vec3(0.62, 0.38, 0.048), ymask * 0.92);
	alb = mix(alb, vec3(0.54, 0.55, 0.52), wmask * 0.90);

	float sf_s = UV.y * 6.5;
	if (sf_s >= 0.0 && sf_s <= 2.8 && UV.x > 0.058 && UV.x < 0.942) {
		float cx = floor(UV.x * 16.0);
		float cy = floor(sf_s / 0.7);
		float is_w = mod(cx + cy, 2.0);
		float sf_wear = smoothstep(0.14, 0.62, wear + 0.28);
		alb = mix(alb, mix(vec3(0.025, 0.027, 0.032), vec3(0.74, 0.76, 0.74), is_w), sf_wear * 0.88);
	}

	float edge_n = fbm(v_world_pos.xz * 3.8) * 0.068;
	float edge_d = clamp(smoothstep(0.12 + edge_n, 0.0, UV.x) + smoothstep(0.88 - edge_n, 1.0, UV.x), 0.0, 1.0);
	float leaf_patch = smoothstep(0.28, 0.72, fbm(v_world_pos.xz * 2.1 + vec2(1.4, 5.2)));
	vec3 leaf_alb = texture(leaves_albedo, v_world_pos.xz * 0.85).rgb * vec3(0.32, 0.27, 0.19);
	vec3 leaf_nrm = texture(leaves_normal, v_world_pos.xz * 0.85).rgb;
	float leaf_mask = edge_d * leaf_patch * 0.88;
	alb = mix(alb, leaf_alb, leaf_mask);

	float gut_bias = exp(-pow((UV.x - 0.83) / 0.095, 2.0)) * 0.25 + exp(-pow((UV.x - 0.16) / 0.088, 2.0)) * 0.15;
	float puddle_raw = macro * 0.42 + p_detail * 0.36 + p_island * 0.22 + gut_bias + ruts * 0.16 + (0.5 - disp) * 0.14;
	float puddle = smoothstep(0.725, 0.785, puddle_raw) * (1.0 - leaf_mask * 0.78);
	float wet_rim = smoothstep(0.58, 0.725, puddle_raw) * (1.0 - puddle);

	alb *= mix(1.0, 0.30, wet_rim);
	alb *= mix(1.0, 0.16, puddle);

	float n_fade = 1.0 - smoothstep(20.0, 76.0, cam_dist);
	float micro_fade = 1.0 - smoothstep(10.0, 34.0, cam_dist);
	vec3 n_road = mix(n_tex * 2.0 - 1.0, n_micro * 2.0 - 1.0, 0.26 * micro_fade);
	n_road = normalize(mix(n_road, leaf_nrm * 2.0 - 1.0, leaf_mask * 0.75));
	vec2 drop_n = rain_ripples(v_world_pos.xz, TIME + 2.3) * (1.0 - smoothstep(18.0, 56.0, cam_dist));
	vec2 wind_n = vec2(vnoise(v_world_pos.xz * 7.5 + vec2(TIME * 0.25, 0.0)) - 0.5,
	                   vnoise(v_world_pos.xz * 7.5 + vec2(0.0, TIME * 0.22)) - 0.5) * 0.028;
	n_road.xy = mix(n_road.xy * (1.10 * n_fade), drop_n + wind_n, puddle);
	NORMAL_MAP = n_road * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = mix(1.05 * n_fade + 0.08, 0.08, puddle);

	vec3 V_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 N_ref = normalize(v_world_norm + (v_world_tan * n_road.x + v_world_bin * n_road.y) * mix(0.16, 0.035, puddle));
	vec3 R_world = reflect(-V_world, N_ref);
	R_world.y = max(R_world.y, 0.015);
	vec2 eq_uv = dir_to_equirect(R_world);
	eq_uv.x = fract(eq_uv.x + 0.10);
	vec3 sky_refl = texture(sky_panorama, eq_uv).rgb * mix(1.0, 0.34, smoothstep(0.56, 0.04, UV.x));
	float sky_l = dot(sky_refl, vec3(0.2126, 0.7152, 0.0722));
	sky_refl += sky_refl * pow(smoothstep(0.46, 0.94, sky_l), 2.0) * 2.1;

	float ndv = clamp(dot(N_ref, V_world), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - ndv, 4.0);
	float sky_mix = clamp(fresnel * mix(0.04, 0.64, puddle) + wet_rim * fresnel * 0.16, 0.0, 0.68);
	vec3 final_col = mix(alb, sky_refl * 0.48, sky_mix);

	float wet_glint = pow(max(dot(R_world, normalize(sun_dir)), 0.0), 22.0) * (1.0 - puddle) * wet_rim * disp * 1.1;
	final_col += vec3(1.0, 0.78, 0.48) * wet_glint * 0.18;

	vec3 rel = v_world_pos - car_pos;
	float along = dot(rel, car_forward);
	float across = dot(rel, car_right);
	final_col *= (1.0 - smoothstep(1.18, 0.74, abs(across)) * smoothstep(2.42, 1.80, abs(along)) * 0.96);
	final_col *= (1.0 - exp(-(pow((abs(across) - 0.86) / 0.22, 2.0) + pow((abs(along) - 1.34) / 0.34, 2.0))) * 0.86);

	float trk = 0.0;
	if (along < -1.1) {
		float trk_len = exp(-max(0.0, -along - 1.2) * 0.065);
		trk = (exp(-pow((across + 0.84) / 0.125, 2.0)) + exp(-pow((across - 0.84) / 0.125, 2.0))) * trk_len;
		final_col *= (1.0 - trk * 0.50 * (1.0 - puddle * 0.72));
	}

	if (along < -1.85) {
		float bd = max(0.0, -along - 2.15);
		float s_len = exp(-bd * 0.56);
		float l_b = exp(-pow((across + 0.72) / (0.12 + bd * 0.062), 2.0));
		float r_b = exp(-pow((across - 0.72) / (0.12 + bd * 0.062), 2.0));
		float tail_r = (l_b + r_b) * s_len * (0.06 + puddle * 1.26 + trk * 0.20) * (0.35 + 0.65 * fresnel);
		final_col += vec3(0.92, 0.006, 0.014) * tail_r * 0.92;
	}

	ALBEDO = final_col;
	ROUGHNESS = clamp(mix(r_tex * 0.72 + 0.08, 0.018, puddle) - wet_rim * 0.20 - trk * 0.20 - crack_mask * 0.32 + leaf_mask * 0.26, 0.016, 0.88);
	METALLIC = mix(0.02, 0.10, puddle);
	SPECULAR = mix(0.46, 0.94, max(puddle, wet_rim * 0.44));
}
