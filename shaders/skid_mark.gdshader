shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

void fragment() {
	// Feathered longitudinal tire tread grooves for photorealistic rubber skid marks (zero hard stripes!)
	float edge_fade = smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x);
	float rib1 = 0.72 + 0.28 * sin(UV.x * 26.0);
	float rubber_a = clamp(COLOR.a * edge_fade * rib1, 0.0, 0.82);

	ALBEDO = vec3(0.016, 0.015, 0.014);
	ROUGHNESS = 0.42;
	SPECULAR = 0.35;
	ALPHA = rubber_a;
}
