shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Apex Pass V18.1 — 100% Real Photogrammetric CC0 Polyhaven Wet Alpine Forest Terrain
// FULL TRI-PLANAR projection on steep embankments + tight dual-scale micro detail + deep damp PNW tones!

uniform sampler2D needle_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D needle_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_disp : filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform float is_valley = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying vec4 v_color;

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

vec3 triplanar(sampler2D tex, vec3 p, vec3 n, float sc) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 0.0001);
	return texture(tex, p.yz * sc).rgb * w.x + texture(tex, p.xz * sc).rgb * w.y + texture(tex, p.xy * sc).rgb * w.z;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_color = COLOR;
}

void fragment() {
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float n_fade = 1.0 - smoothstep(32.0, 125.0, cam_dist);

	vec3 n = normalize(v_world_norm);
	float slope = clamp(n.y, 0.0, 1.0);
	float macro = fbm3(v_world_pos.xz * (is_valley > 0.5 ? 0.012 : 0.16));
	float mid_n = fbm3(v_world_pos.xz * (is_valley > 0.5 ? 0.048 : 0.52) + vec2(3.1, 7.4));
	float micro = vnoise(v_world_pos.xz * (is_valley > 0.5 ? 0.25 : 3.2) + vec2(8.2, 1.9));

	// Tight dual-scale TRI-PLANAR projection (ZERO diagonal smear streaks on steep banks!)
	float sc_n = is_valley > 0.5 ? 0.052 : 0.72;
	float sc_m = is_valley > 0.5 ? 0.16 : 2.85;
	float sc_r = is_valley > 0.5 ? 0.036 : 0.42;

	// Layer 1: REAL scanned pine needles / forest twigs / damp humus (forrest_ground_01 darkened for PNW rain!)
	vec3 nd_c = mix(triplanar(needle_albedo, v_world_pos, n, sc_n), triplanar(needle_albedo, v_world_pos, n, sc_m), 0.50);
	nd_c *= vec3(0.24, 0.23, 0.16) * mix(0.62, 1.32, micro);
	vec3 nd_n = mix(triplanar(needle_normal, v_world_pos, n, sc_n), triplanar(needle_normal, v_world_pos, n, sc_m), 0.50);

	// Layer 2: REAL scanned velvety moss & dark soil (aerial_grass_rock shifted from yellow sand -> deep wet PNW moss!)
	vec3 ms_c = mix(triplanar(moss_albedo, v_world_pos, n, sc_n * 0.92), triplanar(moss_albedo, v_world_pos, n, sc_m * 0.95), 0.50);
	ms_c *= vec3(0.18, 0.34, 0.18) * mix(0.64, 1.30, mid_n);
	vec3 ms_n = mix(triplanar(moss_normal, v_world_pos, n, sc_n * 0.92), triplanar(moss_normal, v_world_pos, n, sc_m * 0.95), 0.50);

	// Layer 3: REAL scanned broken angular granite scree stones & grit (forest_ground_04 -> cool damp alpine slate!)
	vec3 scr_c = mix(triplanar(scree_albedo, v_world_pos, n, sc_n * 1.15), triplanar(scree_albedo, v_world_pos, n, sc_m * 1.05), 0.48);
	scr_c *= vec3(0.26, 0.28, 0.29) * mix(0.66, 1.28, micro);
	vec3 scr_n = mix(triplanar(scree_normal, v_world_pos, n, sc_n * 1.15), triplanar(scree_normal, v_world_pos, n, sc_m * 1.05), 0.48);

	// Layer 4: REAL scanned tri-planar mossy cliff granite (mossy_rock)
	vec3 rk_c = mix(triplanar(rock_albedo, v_world_pos, n, sc_r), triplanar(rock_albedo, v_world_pos, n, sc_r * 2.8), 0.48) * vec3(0.28, 0.30, 0.29);
	float rk_h = triplanar(rock_disp, v_world_pos, n, sc_r * 1.35).r;
	rk_c *= mix(0.42, 1.30, rk_h) * mix(0.70, 1.22, mid_n);
	vec3 rk_n = triplanar(rock_normal, v_world_pos, n, sc_r * 1.35);

	vec3 col;
	vec3 nrm;
	float wet_bed = 0.0;
	float grav_w = 0.0;
	float scree_w = 0.0;
	float earth_m = 1.0;

	if (is_valley > 0.5) {
		// Dense dark emerald evergreen alpine forest basin floor (ZERO sandy desert plain in aerial overview!)
		float canopy_p = fbm3(v_world_pos.xz * 0.042 + vec2(4.2, 1.7));
		float canopy_f = vnoise(v_world_pos.xz * 0.19);
		vec3 deep_canopy = mix(vec3(0.022, 0.048, 0.030), vec3(0.048, 0.088, 0.046), canopy_p) * mix(0.68, 1.32, canopy_f);
		vec3 mossy_floor = mix(nd_c, ms_c, 0.68) * 0.72;
		col = mix(mossy_floor, deep_canopy, smoothstep(0.20, 0.78, canopy_p * 0.7 + mid_n * 0.3) * 0.84);
		col = mix(rk_c * 0.72, col, smoothstep(0.48, 0.78, slope + (macro - 0.5) * 0.18));
		nrm = mix(ms_n, nd_n, 0.45);
	} else {
		float moss_w = smoothstep(0.26, 0.74, macro * 0.48 + mid_n * 0.52);
		scree_w = smoothstep(0.46, 0.80, mid_n * 0.55 + (1.0 - slope) * 0.72) * 0.78;
		vec3 earth_c = mix(nd_c, ms_c, moss_w * 0.78);
		earth_c = mix(earth_c, scr_c, scree_w);
		vec3 earth_n = mix(nd_n, ms_n, moss_w * 0.78);
		earth_n = mix(earth_n, scr_n, scree_w * 0.88);

		earth_m = smoothstep(0.44, 0.78, slope + (0.5 - rk_h) * 0.24 + (macro - 0.5) * 0.20);
		col = mix(rk_c, earth_c, earth_m);
		nrm = mix(rk_n, earth_n, earth_m);

		// Crisp dark wet gravel shoulder & drainage ditch bed
		grav_w = clamp(v_color.r, 0.0, 1.0);
		wet_bed = clamp(v_color.b, 0.0, 1.0);
		col = mix(col, scr_c * 0.82, grav_w * 0.88);
		nrm = mix(nrm, scr_n, grav_w * 0.88);
		col *= mix(1.0, 0.38, wet_bed);
	}

	// Subtle cool sky bounce + alpine distance mist
	float up_f = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 bounce = mix(vec3(0.020, 0.030, 0.018), vec3(0.044, 0.068, 0.072), up_f) * col;
	vec3 vdir = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	float sun_sc = pow(max(dot(vdir, normalize(sun_dir)), 0.0), 4.0);
	float haze = smoothstep(260.0, 1650.0, cam_dist) * (is_valley > 0.5 ? 0.32 : 0.14);
	vec3 haze_col = mix(vec3(0.11, 0.17, 0.24), vec3(0.56, 0.42, 0.26), sun_sc * 0.75);

	ALBEDO = col;
	EMISSION = bounce * 0.42 + haze_col * haze * 0.28;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = (is_valley > 0.5 ? 0.95 : 2.85) * n_fade;
	ROUGHNESS = clamp(mix(0.95, 0.86, (1.0 - earth_m) * 0.24 + grav_w * 0.22 + scree_w * 0.18) - wet_bed * 0.56, 0.24, 0.98);
	AO = mix(0.42, 1.0, rk_h * (1.0 - earth_m) + earth_m);
	SPECULAR = mix(is_valley > 0.5 ? 0.04 : 0.06, 0.55, wet_bed);
}
