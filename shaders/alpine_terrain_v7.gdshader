shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D gravel_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_normal : hint_normal, filter_linear_mipmap, repeat_enable;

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
	vec3 n = normalize(v_world_norm);
	float slope = clamp(n.y, 0.0, 1.0);

	// Real scanned mossy_rock (calibrated dark wet Pacific Northwest basalt!)
	vec3 rock_c = mix(triplanar(rock_albedo, v_world_pos, n, 0.16), triplanar(rock_albedo, v_world_pos, n, 0.45), 0.35) * vec3(0.32, 0.35, 0.30);
	vec3 rock_n = triplanar(rock_normal, v_world_pos, n, 0.22);

	// Real scanned mud_forest (dark damp loam, pine needles, roots!)
	vec3 fl_c = mix(texture(forest_albedo, v_world_pos.xz * 0.24).rgb, texture(forest_albedo, v_world_pos.xz * 0.07).rgb, 0.35) * vec3(0.62, 0.68, 0.56);
	vec3 fl_n = texture(forest_normal, v_world_pos.xz * 0.26).rgb;

	// Deep damp emerald-olive moss cushion tint
	vec3 moss_c = texture(moss_albedo, v_world_pos.xz * 0.22).rgb * vec3(0.14, 0.26, 0.10);
	vec3 moss_n = texture(moss_normal, v_world_pos.xz * 0.22).rgb;

	// Wet dark volcanic crushed gravel shoulder (vertex color R)
	float grav_w = clamp(v_color.r, 0.0, 1.0);
	vec3 gr_c = texture(gravel_albedo, v_world_pos.xz * 0.62).rgb * 0.72;
	vec3 gr_n = texture(gravel_normal, v_world_pos.xz * 0.62).rgb;

	float earth_mask = smoothstep(0.45, 0.74, slope);
	vec3 col = mix(rock_c, mix(fl_c, moss_c, 0.56), earth_mask);
	vec3 nrm = mix(rock_n, mix(fl_n, moss_n, 0.48), earth_mask);

	float moss_cap = smoothstep(0.62, 0.88, slope) * (1.0 - grav_w);
	col = mix(col, vec3(0.055, 0.095, 0.032), moss_cap * 0.52);

	col = mix(col, gr_c, grav_w);
	nrm = mix(nrm, gr_n, grav_w);

	ALBEDO = col;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.65;
	ROUGHNESS = mix(0.84, 0.46, grav_w * 0.6 + (1.0 - earth_mask) * 0.4);
	SPECULAR = 0.44;
}
