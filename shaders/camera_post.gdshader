shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.16;
uniform float speed_norm : hint_range(0.0, 1.0) = 0.0;
uniform float nitro_norm : hint_range(0.0, 1.0) = 0.0;
uniform float saturation_boost : hint_range(0.8, 1.4) = 1.16;
uniform float contrast_boost : hint_range(0.8, 1.4) = 1.06;
uniform float grain_strength : hint_range(0.0, 0.1) = 0.0;
uniform float chroma_strength : hint_range(0.0, 0.01) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - 0.5;
	float dist = length(centered);
	float boost_fx = clamp(speed_norm * 0.75 + nitro_norm * 0.95, 0.0, 1.35);

	// Asphalt 8 radial edge motion blur & chromatic punch at high speed / Nitro!
	float edge_w = smoothstep(0.24, 0.72, dist);
	vec3 col;
	if (boost_fx > 0.04 && edge_w > 0.01) {
		vec2 dir = centered * (0.011 * boost_fx * edge_w);
		col = texture(screen_tex, uv).rgb * 0.44
		    + texture(screen_tex, uv - dir).rgb * 0.34
		    + texture(screen_tex, uv - dir * 2.0).rgb * 0.22;
		col.r = mix(col.r, texture(screen_tex, uv + dir * 0.48).r, 0.30 * boost_fx * edge_w);
		col.b = mix(col.b, texture(screen_tex, uv - dir * 0.36).b, 0.22 * nitro_norm * edge_w);
	} else {
		col = texture(screen_tex, uv).rgb;
	}

	// Fine silky Asphalt 8 radial peripheral wind streaks during Nitro / extreme speed!
	if (boost_fx > 0.25 && dist > 0.30) {
		float ang = atan(centered.y, centered.x);
		float band_f = (ang + PI) / (2.0 * PI) * 260.0;
		float band = floor(band_f);
		float cell_x = abs(fract(band_f) - 0.5);
		float rnd = hash21(vec2(band, 13.7));
		float phase = fract(dist * 2.8 - TIME * (4.6 + nitro_norm * 3.8) + rnd);
		float line_w = smoothstep(0.24, 0.0, cell_x);
		float line_l = smoothstep(0.45, 0.92, phase) * (1.0 - smoothstep(0.92, 1.0, phase));
		float r_mask = smoothstep(0.32, 0.66, dist);
		float streak = step(0.88, rnd) * line_w * line_l * r_mask;
		vec3 s_col = mix(vec3(0.92, 0.96, 1.0), vec3(0.36, 0.90, 1.0), nitro_norm);
		col += s_col * streak * clamp((boost_fx - 0.25) * 0.34, 0.0, 0.26);
	}

	// Crisp vibrant color grading: rich contrast, punchy saturation, warm golden-hour Alps pop!
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation_boost + nitro_norm * 0.08);
	col = (col - 0.5) * contrast_boost + 0.5;
	col = mix(col * vec3(0.95, 0.99, 1.05), col * vec3(1.06, 1.01, 0.93), smoothstep(0.18, 0.78, luma));

	// Dynamic optical vignette tightens cleanly with speed & adds electric cyan rim hint on Nitro
	float vig = 1.0 - smoothstep(0.36, 0.92, dist) * (vignette_strength + boost_fx * 0.13);
	col *= vig;
	col += vec3(0.04, 0.18, 0.28) * nitro_norm * smoothstep(0.46, 0.88, dist) * 0.45;

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
