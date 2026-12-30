shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform vec3 translucency_col : source_color = vec3(0.18, 0.30, 0.07);
uniform vec3 tint_mod : source_color = vec3(0.56, 0.68, 0.46);
uniform float wind_strength = 0.045;
uniform float is_ground_plant = 0.0;

varying float v_ao;
varying float v_var;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_ao = clamp(COLOR.r, 0.22, 1.0);
	v_var = hash21(MODEL_MATRIX[3].xz * 0.73);
	float h_fac = clamp(VERTEX.y * 0.08, 0.0, 1.0);
	float sway = sin(TIME * 1.15 + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.29 + VERTEX.y * 0.45);
	VERTEX.x += sway * wind_strength * h_fac;
	VERTEX.z += cos(TIME * 0.95 + MODEL_MATRIX[3].z * 0.41) * wind_strength * 0.42 * h_fac;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	// Built-in alpha scissor works smoothly with mipmaps + MSAA alpha-to-coverage (eliminates confetti stipple!)
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = is_ground_plant > 0.5 ? 0.32 : 0.28;

	vec3 world_cam = normalize(INV_VIEW_MATRIX[2].xyz);
	float back_sun = pow(max(dot(-world_cam, normalize(sun_dir)), 0.0), 6.2);

	vec3 var_tint = mix(vec3(0.72, 0.86, 0.66), vec3(1.10, 0.96, 0.70), smoothstep(0.55, 1.0, v_var) * 0.60);
	float bright_var = mix(0.74, 1.14, v_var);
	vec3 ao_fac = (is_ground_plant > 0.5) ? vec3(mix(0.48, 0.96, bright_var * 0.65)) : vec3(mix(0.28, 0.94, v_ao));

	ALBEDO = tex.rgb * tint_mod * var_tint * ao_fac;
	EMISSION = translucency_col * tex.rgb * back_sun * 0.26 * (is_ground_plant > 0.5 ? 0.55 : v_ao);
	ROUGHNESS = 0.68;
	SPECULAR = 0.16;
	AO = (is_ground_plant > 0.5) ? 0.84 : mix(0.28, 1.0, v_ao);
}
