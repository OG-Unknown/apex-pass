shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Clean Stage 1 motorsport asphalt — rich dark charcoal-slate, crisp aggregate grain, ZERO bleached glare!
uniform float road_width = 16.0;
uniform float track_length = 1900.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// UV.x in [-0.5..0.5] across road width (0=center), UV.y = arc meters along loop
	float u = (UV.x - 0.5) * road_width;
	float s = UV.y;

	// Subtle asphalt aggregate grain (cheap 2-octave procedural, zero texture stalls)
	float agg = vnoise(vec2(u * 2.2, s * 2.2)) * 0.6 + vnoise(vec2(u * 6.5, s * 6.5)) * 0.4;
	float macro = vnoise(vec2(u * 0.18, s * 0.06));

	// Subtle worn tire rubber tracks on both racing lanes
	float groove_l = exp(-pow((abs(u) - 2.8) / 1.15, 2.0));
	float groove_c = exp(-pow(u / 0.85, 2.0));
	float groove = clamp(groove_l * 0.85 + groove_c * 0.25, 0.0, 1.0);

	// Rich dark weathered European charcoal-slate base
	vec3 tarmac = mix(vec3(0.072, 0.076, 0.084), vec3(0.112, 0.116, 0.126), agg * 0.55 + macro * 0.45);
	tarmac = mix(tarmac, tarmac * 0.72, groove * 0.58);

	// Crisp white FIA edge lines + subtle dashed center divider
	float hw = road_width * 0.5;
	float edge_d = abs(abs(u) - (hw - 0.45));
	float edge_line = 1.0 - smoothstep(0.08, 0.15, edge_d);
	float dash_cycle = step(0.54, fract(s / 10.5));
	float center_line = (1.0 - smoothstep(0.06, 0.11, abs(u))) * dash_cycle;

	// Start/finish crisp checkered stripe at s = 0..4.0m
	float s_wrap = min(s, abs(track_length - s));
	float is_sf = step(s_wrap, 2.2) * step(abs(u), hw - 0.62);
	float chk = mod(floor((u + hw) * 1.15) + floor(s_wrap * 1.15), 2.0);
	vec3 sf_col = mix(vec3(0.04, 0.042, 0.048), vec3(0.84, 0.85, 0.86), chk);

	vec3 paint_w = vec3(0.82, 0.83, 0.84);
	float line_mask = clamp(max(edge_line, center_line * 0.85), 0.0, 1.0);
	vec3 alb = mix(tarmac, paint_w, line_mask);
	alb = mix(alb, sf_col, is_sf);

	// Subtle matte-satin asphalt roughness (never mirrors/washes out!)
	float rough = mix(0.84, 0.64, groove * 0.65);
	rough = mix(rough, 0.70, agg * 0.25);
	rough = mix(rough, 0.72, line_mask);

	ALBEDO = alb;
	METALLIC = 0.0;
	ROUGHNESS = rough;
	SPECULAR = 0.28;
}
