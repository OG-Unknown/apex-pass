shader_type sky;

uniform sampler2D sky_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform float base_energy = 1.08;
uniform float hdr_sun_boost = 4.6;
uniform float contrast_pow = 1.08;

void sky() {
	vec3 d = normalize(EYEDIR);
	vec2 uv = vec2(atan(d.z, d.x) / (2.0 * PI) + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI);
	vec3 col = texture(sky_tex, uv).rgb;

	// Restore true HDR dynamic range inside the storm-cloud break for crisp reflections!
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = pow(max(col, vec3(0.0)), vec3(contrast_pow)) * base_energy;
	float hot_break = smoothstep(0.46, 0.94, luma);
	col += col * pow(hot_break, 2.0) * hdr_sun_boost;

	// Crisp golden optical sun glow aligned to directional sun light
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	col += vec3(1.0, 0.74, 0.42) * (pow(sd, 16.0) * 0.35 + pow(sd, 220.0) * 5.0);

	// Soft cool-golden mist tint right on distant horizon line + fill dark lower sky void!
	float horiz = exp(-abs(d.y) * 11.0);
	vec3 mist_h = mix(vec3(0.16, 0.22, 0.30), vec3(0.60, 0.46, 0.32), pow(sd, 2.0) * 0.72);
	col = mix(col, mist_h, horiz * 0.56);
	float below = smoothstep(0.08, -0.08, d.y);
	col = mix(col, mist_h * 0.85, below * 0.88);

	COLOR = col;
}
