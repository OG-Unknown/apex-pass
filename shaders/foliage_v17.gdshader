shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform vec3 translucency_col : source_color = vec3(0.18, 0.40, 0.065);
uniform vec3 tint_mod : source_color = vec3(0.92, 1.00, 0.86);
uniform float normal_depth = 0.95;
uniform float wind_strength = 0.045;
uniform float alpha_cutoff = 0.34;
uniform float is_ground_plant = 0.0;
uniform float has_normal = 1.0;

varying float v_ao;
varying float v_var;
varying float v_var2;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_ao = clamp(COLOR.r, 0.20, 1.0);
	v_var = hash21(MODEL_MATRIX[3].xz * 0.73);
	v_var2 = hash21(MODEL_MATRIX[3].xz * 1.91 + vec2(4.7, 9.2));
	float h_fac = is_ground_plant > 0.5 ? clamp(VERTEX.y * 1.4, 0.0, 1.0) : clamp(VERTEX.y * 0.07, 0.0, 1.0);
	float sway = sin(TIME * 1.20 + MODEL_MATRIX[3].x * 0.39 + MODEL_MATRIX[3].z * 0.31 + VERTEX.y * 0.45);
	VERTEX.x += sway * wind_strength * h_fac;
	VERTEX.z += cos(TIME * 0.92 + MODEL_MATRIX[3].z * 0.43) * wind_strength * 0.45 * h_fac;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;

	vec3 world_cam = normalize(INV_VIEW_MATRIX[2].xyz);
	float back_sun = pow(max(dot(-world_cam, normalize(sun_dir)), 0.0), 4.6);

	// Rich V6.2 botanical palette variation (deep blue-spruce-emerald <-> saturated forest olive!)
	vec3 cool_tint = vec3(0.68, 0.90, 0.74);
	vec3 warm_tint = vec3(0.96, 1.02, 0.64);
	vec3 var_tint = mix(cool_tint, warm_tint, v_var * 0.85);
	float bright_var = mix(0.76, 1.16, v_var2);

	vec3 ao_fac = (is_ground_plant > 0.5)
		? vec3(mix(0.48, 1.06, clamp(UV.y * 0.65 + v_ao * 0.45, 0.0, 1.0)) * bright_var)
		: vec3(mix(0.24, 1.00, v_ao) * mix(0.84, 1.12, v_var2));

	ALBEDO = tex.rgb * tint_mod * var_tint * ao_fac;
	if (has_normal > 0.5) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}

	// Natural matte-waxy foliage (eliminates icy-blue sky specular flashes at grazing angles!) + golden backlighting
	EMISSION = translucency_col * tex.rgb * back_sun * 0.36 * (is_ground_plant > 0.5 ? 0.62 : v_ao);
	ROUGHNESS = is_ground_plant > 0.5 ? 0.72 : 0.68;
	SPECULAR = is_ground_plant > 0.5 ? 0.08 : 0.10;
	AO = (is_ground_plant > 0.5) ? mix(0.54, 0.96, v_ao) : mix(0.24, 1.0, v_ao);
}
