shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.16;
uniform float grain_strength : hint_range(0.0, 0.1) = 0.0;
uniform float chroma_strength : hint_range(0.0, 0.01) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - 0.5;
	float dist = length(centered);

	vec3 col;
	if (chroma_strength > 0.00001) {
		vec2 offset = centered * dist * chroma_strength * 2.2;
		col = vec3(
			texture(screen_tex, uv + offset).r,
			texture(screen_tex, uv).g,
			texture(screen_tex, uv - offset).b
		);
	} else {
		col = texture(screen_tex, uv).rgb;
	}

	// Gentle filmic split-tone: cool slate shadows, warm golden-hour highlights (ZERO noisy grain/blur!)
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col * vec3(0.96, 0.99, 1.03), col * vec3(1.03, 1.01, 0.96), smoothstep(0.18, 0.78, luma));

	// Subtle clean optical vignette
	float vig = 1.0 - smoothstep(0.40, 0.94, dist) * vignette_strength;
	col *= vig;

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
