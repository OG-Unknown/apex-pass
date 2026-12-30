shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_normal : hint_normal, filter_linear_mipmap, repeat_enable;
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

vec3 triplanar_sample(sampler2D tex, vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(dot(w, vec3(1.0)), 0.0001);
	vec3 cx = texture(tex, p.yz * scale).rgb;
	vec3 cy = texture(tex, p.xz * scale).rgb;
	vec3 cz = texture(tex, p.xy * scale).rgb;
	return cx * w.x + cy * w.y + cz * w.z;
}

void fragment() {
	vec3 n = normalize(v_world_norm);
	float slope = clamp(n.y, 0.0, 1.0); // 1 = flat, 0 = vertical cliff

	// Triplanar basalt cliff rock + macro variation so cliffs never stretch or repeat!
	vec3 rock_c = triplanar_sample(rock_albedo, v_world_pos, n, 0.16);
	vec3 rock_detail = triplanar_sample(rock_albedo, v_world_pos, n, 0.55);
	rock_c = mix(rock_c, rock_detail, 0.35);
	vec3 rock_n = triplanar_sample(rock_normal, v_world_pos, n, 0.22);

	// Rich damp PNW moss & forest loam
	vec3 moss_c = texture(moss_albedo, v_world_pos.xz * 0.22).rgb;
	vec3 moss_macro = texture(moss_albedo, v_world_pos.xz * 0.045).rgb;
	moss_c = mix(moss_c, moss_macro * vec3(0.88, 1.05, 0.85), 0.38);
	vec3 moss_n = texture(moss_normal, v_world_pos.xz * 0.26).rgb;

	// Damp gravel & pine needle shoulder near road edge (vertex color R)
	float gravel_w = clamp(v_color.r, 0.0, 1.0);
	vec3 grav_c = texture(gravel_albedo, v_world_pos.xz * 0.48).rgb;
	vec3 grav_n = texture(gravel_normal, v_world_pos.xz * 0.48).rgb;

	// Steep rock cliffs get exposed basalt; gentler ledges grow lush moss!
	float moss_mask = smoothstep(0.42, 0.72, slope + (moss_macro.g - 0.25) * 0.38);
	vec3 col = mix(rock_c, moss_c, moss_mask);
	vec3 nrm = mix(rock_n, moss_n, moss_mask);

	// Extra golden-olive moss shelf capping horizontal basalt ledges
	float ledge_moss = smoothstep(0.70, 0.90, slope) * smoothstep(0.0, 0.22, v_color.g + 0.15);
	col = mix(col, vec3(0.14, 0.19, 0.06), ledge_moss * 0.35);

	// Blend gravel shoulder next to asphalt edge
	col = mix(col, grav_c, gravel_w);
	nrm = mix(nrm, grav_n, gravel_w);

	// Post-rain damp Pacific Northwest richness (linear-space tuned so sunlit banks stay rich dark earth & olive-emerald moss)
	float wetness = smoothstep(6.0, 0.0, v_world_pos.y) * 0.55 + gravel_w * 0.45;
	col *= mix(vec3(0.24, 0.28, 0.22), vec3(0.14, 0.16, 0.13), wetness);
	// Rich deep evergreen-olive moss tint
	col = mix(col, col * vec3(0.58, 1.32, 0.48), moss_mask * 0.78);

	ALBEDO = col;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.45;
	ROUGHNESS = mix(0.90, 0.42, wetness * (1.0 - moss_mask * 0.70));
	SPECULAR = 0.36;
}
