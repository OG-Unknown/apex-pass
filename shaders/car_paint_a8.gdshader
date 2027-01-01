shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Unified Asphalt 8 liquid-glass automotive paint shader (ALL cars share 1 GPU pipeline!)
uniform vec3 shadow_color : source_color = vec3(0.72, 0.44, 0.00);
uniform vec3 base_color   : source_color = vec3(1.00, 0.72, 0.01);
uniform vec3 crown_color  : source_color = vec3(1.00, 0.86, 0.12);

uniform float has_albedo_tex = 0.0;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;

uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform vec3 sky_zenith : source_color = vec3(0.20, 0.42, 0.78);
uniform vec3 sky_horizon : source_color = vec3(1.00, 0.78, 0.48);
uniform vec3 ground_bounce : source_color = vec3(0.06, 0.08, 0.10);

uniform float metallic_base : hint_range(0.0, 1.0) = 0.24;
uniform float gloss_strength : hint_range(0.0, 2.0) = 0.90;
uniform float paint_roughness : hint_range(0.02, 0.4) = 0.065;

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	vec3 N = normalize(NORMAL);
	vec3 V = normalize(VIEW);
	float ndv = clamp(dot(N, V), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.8);
	float crown = pow(ndv, 1.15);

	// 3-tone automotive paint flop (or livery texture) + rocker-panel grounding AO
	vec3 paint = mix(base_color, crown_color, crown * 0.44);
	paint = mix(paint, shadow_color, pow(1.0 - ndv, 2.0) * 0.48);
	if (has_albedo_tex > 0.5) {
		paint = texture(albedo_tex, UV).rgb * mix(0.86, 1.08, crown);
	}
	paint *= mix(0.76, 1.0, smoothstep(0.10, 0.44, v_local_pos.y));

	// Dual-band Asphalt 8 liquid-glass clearcoat reflection (crisp sky/horizon/treeline band!)
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(N, 0.0)).xyz);
	vec3 world_v = normalize((INV_VIEW_MATRIX * vec4(V, 0.0)).xyz);
	vec3 R = reflect(-world_v, world_n);
	vec3 to_sun = normalize(sun_dir);

	// Cool zenith sky -> bright sharp golden horizon streak -> dark alpine treeline band right below 0.0
	float sky_t = smoothstep(0.02, 0.48, R.y);
	vec3 sky_band = mix(sky_horizon * 1.12, sky_zenith, sky_t);
	float horizon_line = exp(-abs(R.y - 0.025) * 28.0);
	float treeline_band = exp(-abs(R.y + 0.055) * 20.0);
	vec3 env_refl = mix(ground_bounce, sky_band, smoothstep(-0.04, 0.04, R.y));
	env_refl = mix(env_refl, vec3(0.05, 0.08, 0.06), treeline_band * 0.72);
	env_refl += vec3(1.0, 0.84, 0.56) * horizon_line * 0.88;

	// Dual-lobe crisp clearcoat sun glint
	float ndr = max(dot(R, to_sun), 0.0);
	float sun_spec = pow(ndr, 140.0) * 3.1 + pow(ndr, 22.0) * 0.34;
	float f_coat = 0.08 + 0.78 * fresnel;
	vec3 coat_refl = (env_refl * f_coat + vec3(1.0, 0.90, 0.68) * sun_spec * (0.22 + 0.78 * fresnel)) * gloss_strength;

	ALBEDO = paint;
	EMISSION = clamp(coat_refl, vec3(0.0), vec3(1.65));
	METALLIC = metallic_base;
	ROUGHNESS = paint_roughness;
	SPECULAR = 0.95;
}
