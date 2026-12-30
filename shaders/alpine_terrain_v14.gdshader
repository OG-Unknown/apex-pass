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
	float n_fade = 1.0 - smoothstep(22.0, 78.0, cam_dist);

	vec3 n = normalize(v_world_norm);
	float slope = clamp(n.y, 0.0, 1.0);
	float macro = fbm(v_world_pos.xz * (is_valley > 0.5 ? 0.014 : 0.14));
	float detail = fbm(v_world_pos.xz * (is_valley > 0.5 ? 0.055 : 0.48) + vec2(3.1, 7.4));

	float r_sc = is_valley > 0.5 ? 0.045 : 0.20;
	vec3 rock_c = mix(triplanar(rock_albedo, v_world_pos, n, r_sc), triplanar(rock_albedo, v_world_pos, n, r_sc * 2.5), 0.42) * vec3(0.32, 0.36, 0.33);
	float rock_h = triplanar(rock_disp, v_world_pos, n, r_sc * 1.4).r;
	rock_c *= mix(0.58, 1.20, rock_h) * mix(0.80, 1.15, detail);
	vec3 rock_n = triplanar(rock_normal, v_world_pos, n, r_sc * 1.3);

	float f_sc = is_valley > 0.5 ? 0.06 : 0.34;
	vec3 fl_c = mix(texture(forest_albedo, v_world_pos.xz * f_sc).rgb, texture(forest_albedo, v_world_pos.xz * (f_sc * 0.32)).rgb, 0.42) * vec3(0.46, 0.40, 0.28);
	vec3 fl_n = texture(forest_normal, v_world_pos.xz * f_sc).rgb;
	vec3 moss_c = triplanar(rock_albedo, v_world_pos, n, r_sc * 1.3) * vec3(0.14, 0.28, 0.092) * mix(0.76, 1.22, macro);
	if (is_valley > 0.5) {
		moss_c = mix(vec3(0.032, 0.064, 0.038), vec3(0.065, 0.112, 0.056), macro) * mix(0.76, 1.22, detail);
	}
	vec3 moss_n = triplanar(rock_normal, v_world_pos, n, r_sc * 1.3);

	float grav_w = is_valley > 0.5 ? 0.0 : clamp(v_color.r, 0.0, 1.0);
	vec3 gr_c = texture(gravel_albedo, v_world_pos.xz * 0.68).rgb * vec3(0.46, 0.42, 0.36);
	vec3 gr_n = texture(gravel_normal, v_world_pos.xz * 0.68).rgb;

	float earth_mask = smoothstep(0.38, 0.72, slope + (0.5 - rock_h) * 0.22 + (macro - 0.5) * 0.26);
	vec3 col = mix(rock_c, mix(fl_c, moss_c, is_valley > 0.5 ? 0.84 : 0.62), earth_mask);
	vec3 nrm = mix(rock_n, mix(fl_n, moss_n, 0.55), earth_mask);

	float wet_bed = is_valley > 0.5 ? 0.0 : clamp(v_color.b, 0.0, 1.0);
	col *= mix(1.0, 0.44, wet_bed);

	col = mix(col, gr_c, grav_w);
	nrm = mix(nrm, gr_n, grav_w);

	ALBEDO = col;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = (is_valley > 0.5 ? 0.55 : 0.78) * n_fade;
	ROUGHNESS = clamp(mix(0.95, 0.78, (1.0 - earth_mask) * 0.26 + grav_w * 0.18) - wet_bed * 0.42, 0.28, 0.98);
	AO = mix(0.54, 1.0, rock_h * (1.0 - earth_mask) + earth_mask);
	SPECULAR = mix(is_valley > 0.5 ? 0.04 : 0.10, 0.52, wet_bed);
}
