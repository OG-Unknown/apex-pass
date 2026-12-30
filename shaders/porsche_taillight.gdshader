shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D base_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D emissive_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float emission_strength = 2.6;

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.8);

	vec3 col = texture(base_tex, UV).rgb;
	vec3 em = texture(emissive_tex, UV).rgb;

	// Preserve rich layered internal ruby lens & crisp white reverse-light rib (no crushed black housing!)
	float clear_rib = smoothstep(0.45, 0.85, min(col.g, col.b));
	vec3 ruby_lens = col * vec3(1.18, 0.42, 0.48);
	vec3 silver_rib = col * vec3(1.05, 1.05, 1.08);
	ALBEDO = mix(ruby_lens, silver_rib, clear_rib);

	// Jewel-crimson LED lightbar & 3D tail optics (keeps vivid Porsche red under golden-hour AgX)
	float em_max = max(em.r, max(em.g, em.b));
	float glow_mask = smoothstep(0.03, 0.72, em_max);
	vec3 jewel_em = vec3(em.r * 1.05, em.g * 0.06, max(em.b * 0.10, em.r * 0.012));
	// Soft passive ruby glow inside the red lens core so the taillights read lush & dimensional
	vec3 lens_core = vec3(0.42, 0.004, 0.012) * smoothstep(0.18, 0.65, col.r) * (1.0 - clear_rib);
	float core = mix(1.0, 0.45, fresnel);
	EMISSION = (jewel_em * glow_mask * emission_strength + lens_core) * core;

	METALLIC = mix(0.28, 0.72, clear_rib);
	ROUGHNESS = mix(0.032, 0.08, clear_rib);
	SPECULAR = 0.94;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.014;
}
