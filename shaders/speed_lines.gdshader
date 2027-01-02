shader_type canvas_item;
render_mode blend_add, unshaded;

// ZERO-SCREEN-COPY Asphalt 8 High-Speed & Nitro Peripheral Warp Lines!
// Costs ~0.1ms on mobile tile GPUs (never reads hint_screen_texture or copies the framebuffer!).

uniform float speed_norm : hint_range(0.0, 1.0) = 0.0;
uniform float nitro_norm : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 centered = (UV - 0.5) * vec2(1.0, 0.72);
	float dist = length(centered);
	float boost = clamp(speed_norm * 0.65 + nitro_norm * 1.15, 0.0, 1.25);

	float r_mask = smoothstep(0.28, 0.62, dist);
	float ang = atan(centered.y, centered.x);
	float band_f = (ang + PI) / (2.0 * PI) * 140.0;
	float band = floor(band_f);
	float cell_x = abs(fract(band_f) - 0.5);
	float rnd = hash21(vec2(band, 19.3));

	float phase = fract(dist * 2.2 - TIME * (4.2 + nitro_norm * 4.5) + rnd * 2.3);
	float line_w = smoothstep(0.18, 0.0, cell_x);
	float line_l = smoothstep(0.55, 0.90, phase) * (1.0 - smoothstep(0.90, 1.0, phase));
	float streak = step(mix(0.90, 0.72, nitro_norm), rnd) * line_w * line_l * r_mask;

	// Subtle electric cyan speed edge tunnel during Nitro
	float edge_glow = smoothstep(0.42, 0.74, dist) * nitro_norm * 0.14;
	vec3 s_col = mix(vec3(0.75, 0.92, 1.0), vec3(0.20, 0.88, 1.0), clamp(nitro_norm * 1.2, 0.0, 1.0));
	vec3 rgb = s_col * streak * boost * 0.55 + vec3(0.06, 0.52, 0.95) * edge_glow;
	COLOR = vec4(rgb, clamp(streak * 0.75 + edge_glow, 0.0, 0.85));
}
