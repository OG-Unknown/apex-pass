shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Sleek dark obsidian-graphite satin-gloss studio concrete floor
uniform vec3 floor_dark : source_color = vec3(0.016, 0.019, 0.026);
uniform vec3 floor_light : source_color = vec3(0.036, 0.042, 0.056);
uniform vec3 grid_color : source_color = vec3(0.06, 0.52, 0.72);
uniform float grid_size = 2.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world_pos.xz;
	float dist = length(p);

	// Subtle brushed concrete polish variation
	float n_macro = vnoise(p * 0.30) * 0.62 + vnoise(p * 0.92 + 11.3) * 0.38;
	float n_brush = vnoise(vec2(p.x * 5.2, p.y * 1.4) + 3.1);
	vec3 col = mix(floor_dark, floor_light, n_macro * 0.72 + n_brush * 0.16);

	// Faint crisp recessed hangar floor grid
	vec2 gp = abs(fract(p / grid_size + 0.5) - 0.5) * grid_size;
	float g_line = 1.0 - smoothstep(0.007, 0.022, min(gp.x, gp.y));
	float g_fade = smoothstep(20.0, 4.2, dist) * smoothstep(2.9, 4.0, dist);
	col = mix(col, grid_color, g_line * g_fade * 0.24);

	// Radial studio vignette toward hangar walls
	float perim = smoothstep(4.2, 21.0, dist);
	col *= mix(1.0, 0.45, perim);

	// Sleek dark satin-gloss roughness (0.18..0.28 near car) catching crisp HDR lightbar reflections
	float rough = mix(0.18, 0.28, n_macro * 0.65 + n_brush * 0.35);
	rough = mix(rough, 0.42, perim * 0.55);

	ALBEDO = col;
	METALLIC = 0.26;
	ROUGHNESS = rough;
	SPECULAR = 0.72;
}
