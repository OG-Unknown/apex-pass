shader_type sky;

uniform sampler2D sky_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform float base_energy = 1.15;
uniform float hdr_sun_boost = 2.6;
uniform float contrast_pow = 1.04;

void sky() {
	vec3 d = normalize(EYEDIR);
	vec2 uv = vec2(atan(d.z, d.x) / (2.0 * PI) + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI);
	vec3 col = texture(sky_tex, uv).rgb;

	// Vibrant Asphalt 8 Alps golden-hour dynamic range without dark storm crush
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = pow(max(col, vec3(0.0)), vec3(contrast_pow)) * base_energy;
	float cloud_lit = smoothstep(0.54, 0.96, luma);
	col += col * pow(cloud_lit, 2.2) * hdr_sun_boost * 0.45;

	// Crisp golden sunset sun disc + soft atmospheric scattering corona
	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	col += vec3(1.0, 0.80, 0.48) * (pow(sd, 12.0) * 0.30 + pow(sd, 180.0) * 3.8);

	// Seamless warm-azure alpine horizon mist tying sky directly to terrain & mountain fog
	float horiz = exp(-abs(d.y) * 9.5);
	vec3 mist_h = mix(vec3(0.48, 0.58, 0.72), vec3(0.95, 0.74, 0.50), pow(sd, 2.2) * 0.76);
	col = mix(col, mist_h, horiz * 0.48);
	float below = smoothstep(0.02, -0.14, d.y);
	col = mix(col, mist_h * 0.80, below * 0.85);

	COLOR = col;
}
