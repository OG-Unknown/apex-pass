shader_type sky;

uniform sampler2D sky_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform float base_energy = 1.24;
uniform float hdr_sun_boost = 2.6;
uniform float contrast_pow = 1.08;

void sky() {
	vec3 d = normalize(EYEDIR);
	vec2 uv = vec2(atan(d.z, d.x) / (2.0 * PI) + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI);
	vec3 col = texture(sky_tex, uv).rgb;

	// Vibrant Asphalt 8 Alps: rich electric azure zenith + blazing golden-amber sunlit clouds!
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = pow(max(col, vec3(0.0)), vec3(contrast_pow)) * base_energy;
	// Push sky blues slightly cleaner & cloud highlights warmly golden
	vec3 azure_tint = vec3(0.78, 0.96, 1.22);
	float is_blue = clamp((col.b - col.r) * 2.2, 0.0, 1.0);
	col = mix(col, col * azure_tint, is_blue * 0.55);
	float cloud_lit = smoothstep(0.50, 0.95, luma);
	col += vec3(1.0, 0.84, 0.58) * pow(cloud_lit, 2.0) * hdr_sun_boost * 0.28;

	// Blazing golden sunset sun disc + wide crisp atmospheric corona
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	col += vec3(1.0, 0.84, 0.52) * (pow(sd, 10.0) * 0.36 + pow(sd, 140.0) * 3.4);

	// Crisp alpine horizon mist bridging seamlessly to snow-capped peaks
	float horiz = exp(-abs(d.y) * 8.5);
	vec3 mist_h = mix(vec3(0.42, 0.60, 0.86), vec3(1.00, 0.78, 0.52), pow(sd, 1.8) * 0.80);
	col = mix(col, mist_h, horiz * 0.52);
	float below = smoothstep(0.02, -0.14, d.y);
	col = mix(col, mist_h * 0.72, below * 0.88);

	COLOR = col;
}
