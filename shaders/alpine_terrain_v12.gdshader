shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_disp : filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D gravel_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap, repeat_enable;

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

	// Multi-scale fractured volcanic basalt strata + vertical wet seepage streaks!
	float macro = fbm(v_world_pos.xz * 0.14);
	float strata = 0.72 + 0.28 * sin(v_world_pos.y * 2.8 + sin(v_world_pos.z * 0.42) * 2.1);
	float seep = smoothstep(0.54, 0.86, vnoise(vec2(v_world_pos.z * 0.85, v_world_pos.y * 0.18))) * (1.0 - smoothstep(0.45, 0.78, slope));

	vec3 rock_c = mix(triplanar(rock_albedo, v_world_pos, n, 0.16), triplanar(rock_albedo, v_world_pos, n, 0.52), 0.42) * vec3(0.20, 0.22, 0.21) * strata;
	float rock_h = triplanar(rock_disp, v_world_pos, n, 0.26).r;
	rock_c *= mix(0.28, 1.24, rock_h);
	// Wet dark water streaks trickling down rock face
	rock_c *= mix(1.0, 0.36, seep * 0.82);
	vec3 rock_n = triplanar(rock_normal, v_world_pos, n, 0.28);

	// Rich damp dark fallen-leaf forest floor loam (NO bare smooth olive wash!)
	vec3 fl_c = mix(texture(forest_albedo, v_world_pos.xz * 0.42).rgb, texture(forest_albedo, v_world_pos.xz * 0.12).rgb, 0.40) * vec3(0.26, 0.23, 0.17);
	vec3 fl_n = texture(forest_normal, v_world_pos.xz * 0.42).rgb;

	// Deep lush wet mossy cushions with patchy variation
	vec3 moss_c = texture(rock_albedo, v_world_pos.xz * 0.28).rgb * vec3(0.068, 0.155, 0.044) * mix(0.65, 1.15, macro);
	vec3 moss_n = texture(rock_normal, v_world_pos.xz * 0.28).rgb;

	float grav_w = clamp(v_color.r, 0.0, 1.0);
	vec3 gr_c = texture(gravel_albedo, v_world_pos.xz * 0.72).rgb * vec3(0.28, 0.26, 0.22);
	vec3 gr_n = texture(gravel_normal, v_world_pos.xz * 0.72).rgb;

	// Expose raw fractured basalt on steep slopes & upper cut-bank patches (breaks smooth olive slope!)
	float rock_patch = smoothstep(0.32, 0.72, macro + (0.5 - rock_h) * 0.35);
	float earth_mask = smoothstep(0.46, 0.74, slope + (0.5 - rock_h) * 0.28) * (1.0 - rock_patch * 0.38);
	vec3 col = mix(rock_c, mix(fl_c, moss_c, 0.56), earth_mask);
	vec3 nrm = mix(rock_n, mix(fl_n, moss_n, 0.48), earth_mask);

	float moss_cap = smoothstep(0.60, 0.88, slope) * (1.0 - grav_w);
	col = mix(col, vec3(0.028, 0.062, 0.018), moss_cap * 0.55);

	float wet_bed = clamp(v_color.b, 0.0, 1.0);
	col *= mix(1.0, 0.38, wet_bed);

	col = mix(col, gr_c, grav_w);
	nrm = mix(nrm, gr_n, grav_w);

	ALBEDO = col;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.65 * n_fade;
	float base_rough = mix(0.86, 0.62, (1.0 - earth_mask) * 0.42 + grav_w * 0.28);
	ROUGHNESS = clamp(base_rough - seep * 0.46 - wet_bed * 0.44, 0.14, 0.92);
	AO = mix(0.32, 1.0, rock_h * (1.0 - earth_mask) + earth_mask);
	SPECULAR = mix(0.26, 0.78, max(wet_bed, seep * 0.75));
}
