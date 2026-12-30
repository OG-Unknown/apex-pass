shader_type sky;

uniform sampler2D sky_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform float base_energy = 1.15;
uniform float hdr_sun_boost = 5.5;
uniform float contrast_pow = 1.12;

void sky() {
	vec3 d = normalize(EYEDIR);
	vec2 uv = vec2(atan(d.z, d.x) / (2.0 * PI) + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI);
	vec3 col = texture(sky_tex, uv).rgb;

	// Restore true unclipped HDR dynamic range inside bright storm-break & clouds!
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = pow(max(col, vec3(0.0)), vec3(contrast_pow)) * base_energy;
	float hot_break = smoothstep(0.48, 0.96, luma);
	col += col * pow(hot_break, 2.2) * hdr_sun_boost;

	// Subtle crisp optical sun glow peeking toward sun_dir
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	col += vec3(1.0, 0.76, 0.44) * (pow(sd, 12.0) * 0.45 + pow(sd, 180.0) * 4.5);

	COLOR = col;
}
