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
	// Distance fade completely kills stippled specular dots on distant slopes!
	float n_fade = 1.0 - smoothstep(22.0, 82.0, cam_dist);

	vec3 n = normalize(v_world_norm);
	float slope = clamp(n.y, 0.0, 1.0);

	// 2K mossy volcanic basalt strata with crevice AO & subtle horizontal bedding bands
	float strata = 0.85 + 0.15 * sin(v_world_pos.y * 2.4 + sin(v_world_pos.z * 0.35) * 1.8);
	vec3 rock_c = mix(triplanar(rock_albedo, v_world_pos, n, 0.15), triplanar(rock_albedo, v_world_pos, n, 0.44), 0.36) * vec3(0.20, 0.23, 0.20) * strata;
	float rock_h = triplanar(rock_disp, v_world_pos, n, 0.22).r;
	rock_c *= mix(0.32, 1.20, rock_h);
	vec3 rock_n = triplanar(rock_normal, v_world_pos, n, 0.24);

	// Dark wet fallen-leaf forest floor loam (brown_mud_leaves_01!)
	vec3 fl_c = mix(texture(forest_albedo, v_world_pos.xz * 0.36).rgb, texture(forest_albedo, v_world_pos.xz * 0.11).rgb, 0.38) * vec3(0.28, 0.26, 0.19);
	vec3 fl_n = texture(forest_normal, v_world_pos.xz * 0.36).rgb;

	// Deep lush wet Pacific Northwest moss
	vec3 moss_c = texture(rock_albedo, v_world_pos.xz * 0.26).rgb * vec3(0.075, 0.17, 0.048);
	vec3 moss_n = texture(rock_normal, v_world_pos.xz * 0.26).rgb;

	// Leaf-scattered wet gravel shoulder (leaf_scattered_gravel!)
	float grav_w = clamp(v_color.r, 0.0, 1.0);
	vec3 gr_c = texture(gravel_albedo, v_world_pos.xz * 0.65).rgb * vec3(0.30, 0.27, 0.22);
	vec3 gr_n = texture(gravel_normal, v_world_pos.xz * 0.65).rgb;

	// Height-blended sharp organic rock-to-moss-to-leaves transitions
	float earth_mask = smoothstep(0.40, 0.68, slope + (0.5 - rock_h) * 0.30);
	vec3 col = mix(rock_c, mix(fl_c, moss_c, 0.52), earth_mask);
	vec3 nrm = mix(rock_n, mix(fl_n, moss_n, 0.48), earth_mask);

	// Moss capping horizontal rock ledges
	float moss_cap = smoothstep(0.56, 0.84, slope) * (1.0 - grav_w);
	col = mix(col, vec3(0.032, 0.068, 0.020), moss_cap * 0.62);

	// Dark wet stream-bed channel darkening (v_color.b marks carved runoff ditch)
	float wet_bed = clamp(v_color.b, 0.0, 1.0);
	col *= mix(1.0, 0.42, wet_bed);

	col = mix(col, gr_c, grav_w);
	nrm = mix(nrm, gr_n, grav_w);

	ALBEDO = col;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.45 * n_fade;
	ROUGHNESS = clamp(mix(0.88, 0.68, (1.0 - earth_mask) * 0.35 + grav_w * 0.30) - wet_bed * 0.42, 0.22, 0.92);
	AO = mix(0.38, 1.0, rock_h * (1.0 - earth_mask) + earth_mask);
	SPECULAR = mix(0.24, 0.55, wet_bed);
}
