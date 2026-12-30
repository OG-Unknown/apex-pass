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

	// Soft cool mist tint right on distant horizon line
	float horiz = exp(-abs(d.y) * 18.0);
	col = mix(col, col * vec3(1.04, 0.98, 0.94) + vec3(0.06, 0.07, 0.09), horiz * 0.22);

	COLOR = col;
}
