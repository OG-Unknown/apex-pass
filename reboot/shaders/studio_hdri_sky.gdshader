shader_type sky;

// True linear HDR automotive photo-studio softbox dome (values 0.0 .. 9.0)
// Gives cars razor-sharp black-to-white liquid studio reflection ribbons under Vulkan mobile + AgX!

void sky() {
	vec3 d = normalize(EYEDIR);

	// 1. Deep neutral charcoal-navy cyclorama base (rich high-contrast dark studio!)
	float sky_grad = smoothstep(-0.35, 0.85, d.y);
	vec3 col = mix(vec3(0.014, 0.018, 0.026), vec3(0.032, 0.042, 0.062), sky_grad);

	// Crisp dark horizon belt (-0.06 < d.y < 0.06) creates the iconic automotive door/fender crease!
	float belt = exp(-pow(d.y / 0.055, 2.0));
	col *= mix(1.0, 0.18, belt);

	// 2. Softbox #1: Long longitudinal overhead key softbox (feathered smoothstep edges — zero harsh clip!)
	float ov_x = 1.0 - smoothstep(0.08, 0.24, abs(d.x));
	float ov_z = 1.0 - smoothstep(0.45, 0.86, abs(d.z));
	float ov_y = smoothstep(0.55, 0.84, d.y);
	float overhead = ov_x * ov_z * ov_y;
	col += vec3(1.0, 0.985, 0.96) * pow(overhead, 1.35) * 5.8;

	// Secondary slim parallel accent strip flanking the overhead lightbar for crisp hood double-ribbons
	float twin_x = smoothstep(0.24, 0.28, abs(d.x)) * (1.0 - smoothstep(0.32, 0.39, abs(d.x)));
	float twin_z = 1.0 - smoothstep(0.42, 0.78, abs(d.z));
	float twin = twin_x * twin_z * smoothstep(0.40, 0.68, d.y);
	col += vec3(0.92, 0.96, 1.0) * twin * 3.4;

	// 3. Softbox #2: Cool-white left quarter-angle bounce panel (wraps along left fender/door creases!)
	float l_side = smoothstep(-0.35, -0.78, d.x);
	float l_y = smoothstep(0.08, 0.18, d.y) * (1.0 - smoothstep(0.30, 0.44, d.y));
	float l_z = 1.0 - smoothstep(0.35, 0.72, abs(d.z));
	float soft_left = l_side * l_y * l_z;
	col += vec3(0.84, 0.93, 1.0) * pow(soft_left, 1.2) * 3.2;

	// 4. Softbox #3: Warm-champagne right quarter-angle bounce panel (creates warm-vs-cool studio sculpture!)
	float r_side = smoothstep(0.35, 0.78, d.x);
	float r_y = smoothstep(0.10, 0.20, d.y) * (1.0 - smoothstep(0.32, 0.46, d.y));
	float r_z = 1.0 - smoothstep(0.32, 0.70, abs(d.z));
	float soft_right = r_side * r_y * r_z;
	col += vec3(1.0, 0.91, 0.78) * pow(soft_right, 1.2) * 2.9;

	// Front & rear crisp horizontal studio ribbon slashes for bumper/nose sculpting
	float fr_y = exp(-pow((d.y - 0.19) / 0.045, 2.0));
	float fr_z = smoothstep(0.55, 0.88, abs(d.z));
	col += vec3(0.96, 0.97, 1.0) * fr_y * fr_z * 2.4;

	// 5. Subtle bright floor-rim reflection strip just below horizon (sculpts lower rocker panels!)
	float floor_rim = exp(-pow((d.y + 0.105) / 0.032, 2.0));
	col += vec3(0.58, 0.70, 0.86) * floor_rim * 1.15;

	COLOR = col;
}
