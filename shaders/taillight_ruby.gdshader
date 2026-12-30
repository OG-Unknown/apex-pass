shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.2);

	// Dark smoked-ruby glass lens base (prevents flat salmon/coral AgX shift under direct sunlight!)
	ALBEDO = vec3(0.055, 0.001, 0.003);

	// Deep crimson inner LED core: stays jewel ruby-red under AgX without clipping toward orange!
	float core = mix(0.96, 0.25, fresnel);
	EMISSION = vec3(0.76, 0.000, 0.010) * core * 1.05;

	METALLIC = 0.25;
	ROUGHNESS = 0.03;
	SPECULAR = 0.90;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
}
