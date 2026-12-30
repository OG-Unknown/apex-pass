shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_disp : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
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
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p *= 2.13; a *= 0.5; }
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_color = COLOR;
}

vec3 triplanar(sampler2D tex, vec3 p, vec3 n, float sc) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 0.0001);
	return texture(tex, p.yz * sc).rgb * w.x + texture(tex, p.xz * sc).rgb * w.y + texture(tex, p.xy * sc).rgb * w.z;
}

void fragment() {
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float n_fade = 1.0 - smoothstep(26.0, 92.0, cam_dist);

	vec3 n = normalize(v_world_norm);
	float slope = clamp(n.y, 0.0, 1.0);
	float macro = fbm(v_world_pos.xz * (is_valley > 0.5 ? 0.014 : 0.11));
	float mid_n = fbm(v_world_pos.xz * (is_valley > 0.5 ? 0.055 : 0.36) + vec2(3.1, 7.4));
	float micro = vnoise(v_world_pos.xz * (is_valley > 0.5 ? 0.22 : 2.6) + vec2(8.2, 1.9));

	// Dual-scale rock strata (rich damp granite + deep dark crevices!)
	float r_sc = is_valley > 0.5 ? 0.045 : 0.24;
	vec3 rock_c = mix(triplanar(rock_albedo, v_world_pos, n, r_sc), triplanar(rock_albedo, v_world_pos, n, r_sc * 2.8), 0.46) * vec3(0.36, 0.38, 0.35);
	float rock_h = triplanar(rock_disp, v_world_pos, n, r_sc * 1.4).r;
	rock_c *= mix(0.46, 1.24, rock_h) * mix(0.76, 1.18, mid_n);
	vec3 rock_n = triplanar(rock_normal, v_world_pos, n, r_sc * 1.35);

	// NO flat green mat! Blend pine-needle forest duff, scattered small pebbles & variegated emerald/olive moss!
	float f_sc = is_valley > 0.5 ? 0.065 : 0.42;
	vec3 fl_a = texture(forest_albedo, v_world_pos.xz * f_sc).rgb;
	vec3 fl_b = texture(forest_albedo, v_world_pos.xz * (f_sc * 0.29) + vec2(0.37, 0.61)).rgb;
	vec3 duff_c = mix(fl_a, fl_b, 0.45) * vec3(0.48, 0.38, 0.25) * mix(0.74, 1.22, micro);
	vec3 fl_n = mix(texture(forest_normal, v_world_pos.xz * f_sc).rgb, texture(forest_normal, v_world_pos.xz * (f_sc * 2.3)).rgb, 0.34);

	// Scattered fine stone grit & fallen twigs mixed organically into forest floor
	vec3 gr_a = texture(gravel_albedo, v_world_pos.xz * 0.88).rgb;
	vec3 gr_b = texture(gravel_albedo, v_world_pos.xz * 0.31 + vec2(0.42, 0.17)).rgb;
	vec3 gr_c = mix(gr_a, gr_b, 0.40) * vec3(0.48, 0.44, 0.37) * mix(0.80, 1.20, micro);
	vec3 gr_n = mix(texture(gravel_normal, v_world_pos.xz * 0.88).rgb, texture(gravel_normal, v_world_pos.xz * 2.4).rgb, 0.35);

	// Rich mottled moss cushions (emerald + warm olive-ochre + dark damp humus, NEVER uniform flat green!)
	vec3 moss_dark = vec3(0.044, 0.098, 0.026);
	vec3 moss_olive = vec3(0.118, 0.172, 0.046);
	vec3 moss_tex = triplanar(rock_albedo, v_world_pos, n, r_sc * 2.1);
	vec3 moss_c = mix(moss_dark, moss_olive, smoothstep(0.26, 0.74, macro * 0.58 + mid_n * 0.42)) * mix(0.68, 1.54, moss_tex.g) * mix(0.76, 1.28, micro);
	if (is_valley > 0.5) {
		moss_c = mix(vec3(0.032, 0.064, 0.034), vec3(0.076, 0.118, 0.052), macro) * mix(0.74, 1.24, mid_n);
	}
	vec3 moss_n = mix(triplanar(rock_normal, v_world_pos, n, r_sc * 2.1), fl_n, 0.45);

	// Blend moss, forest pine duff, and scattered micro-pebbles organically across slopes!
	float moss_patch = smoothstep(0.26, 0.70, macro * 0.52 + mid_n * 0.48) * (is_valley > 0.5 ? 0.88 : 0.74);
	float scree_patch = is_valley > 0.5 ? 0.0 : smoothstep(0.50, 0.80, mid_n * 0.65 + (1.0 - slope) * 0.65) * 0.68;
	vec3 earth_c = mix(duff_c, moss_c, moss_patch);
	earth_c = mix(earth_c, gr_c * 1.08, scree_patch);
	vec3 earth_n = mix(fl_n, moss_n, moss_patch);
	earth_n = mix(earth_n, gr_n, scree_patch * 0.88);

	float earth_mask = smoothstep(0.42, 0.76, slope + (0.5 - rock_h) * 0.24 + (macro - 0.5) * 0.24);
	vec3 col = mix(rock_c, earth_c, earth_mask);
	vec3 nrm = mix(rock_n, earth_n, earth_mask);

	// Damp drainage ditch & shoulder gravel transition
	float grav_w = is_valley > 0.5 ? 0.0 : clamp(v_color.r, 0.0, 1.0);
	float wet_bed = is_valley > 0.5 ? 0.0 : clamp(v_color.b, 0.0, 1.0);
	col = mix(col, gr_c * 0.96, grav_w * 0.85);
	nrm = mix(nrm, gr_n, grav_w * 0.85);
	col *= mix(1.0, 0.40, wet_bed);

	ALBEDO = col;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = (is_valley > 0.5 ? 0.62 : 1.48) * n_fade;
	ROUGHNESS = clamp(mix(0.94, 0.74, (1.0 - earth_mask) * 0.28 + grav_w * 0.22 + scree_patch * 0.16) - wet_bed * 0.46, 0.26, 0.98);
	AO = mix(0.44, 1.0, rock_h * (1.0 - earth_mask) + earth_mask);
	SPECULAR = mix(is_valley > 0.5 ? 0.05 : 0.18, 0.58, wet_bed);
}
