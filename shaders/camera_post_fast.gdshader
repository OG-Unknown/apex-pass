shader_type canvas_item;
render_mode blend_premul_alpha;

// Zero-copy post FX for GLES3/mobile (ZERO hint_screen_texture framebuffer reads!)
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.20;
uniform float speed_norm : hint_range(0.0, 1.0) = 0.0;
uniform float nitro_norm : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 centered = UV - 0.5;
	float dist = length(centered);
	float boost_fx = clamp(speed_norm * 0.75 + nitro_norm * 0.95, 0.0, 1.35);

	// 1. Multiplicative optical vignette via alpha channel (no framebuffer copy!)
	float vig_alpha = smoothstep(0.36, 0.92, dist) * (vignette_strength + boost_fx * 0.14);

	// 2. Additive peripheral wind streaks + electric cyan nitro rim via RGB
	vec3 add_rgb = vec3(0.04, 0.20, 0.34) * nitro_norm * smoothstep(0.44, 0.88, dist) * 0.55;

	if (boost_fx > 0.20 && dist > 0.26) {
		float ang = atan(centered.y, centered.x);
		float band_f = (ang + PI) / (2.0 * PI) * 240.0;
		float band = floor(band_f);
		float cell_x = abs(fract(band_f) - 0.5);
		float rnd = hash21(vec2(band, 13.7));
		float phase = fract(dist * 3.1 - TIME * (5.4 + nitro_norm * 4.8) + rnd);
		float line_w = smoothstep(0.28, 0.0, cell_x);
		float line_l = smoothstep(0.38, 0.88, phase) * (1.0 - smoothstep(0.88, 1.0, phase));
		float r_mask = smoothstep(0.28, 0.60, dist);
		float streak = step(0.84, rnd) * line_w * line_l * r_mask;
		vec3 s_col = mix(vec3(0.95, 0.98, 1.0), vec3(0.36, 0.94, 1.0), nitro_norm);
		add_rgb += s_col * streak * clamp((boost_fx - 0.20) * 0.48, 0.0, 0.42);
	}

	// Premultiplied alpha: Output = add_rgb + Screen * (1.0 - vig_alpha)
	COLOR = vec4(add_rgb, clamp(vig_alpha, 0.0, 0.85));
}
