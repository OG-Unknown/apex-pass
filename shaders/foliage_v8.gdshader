shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform vec3 translucency_col : source_color = vec3(0.24, 0.36, 0.10);
uniform vec3 tint_mod : source_color = vec3(0.80, 0.88, 0.74);
uniform float wind_strength = 0.05;

varying float v_ao;

void vertex() {
	v_ao = clamp(COLOR.r, 0.22, 1.0);
	float h_fac = clamp(VERTEX.y * 0.06, 0.0, 1.0);
	float sway = sin(TIME * 1.15 + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.29 + VERTEX.y * 0.45);
	VERTEX.x += sway * wind_strength * h_fac;
	VERTEX.z += cos(TIME * 0.95 + MODEL_MATRIX[3].z * 0.41) * wind_strength * 0.42 * h_fac;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < 0.36) {
		discard;
	}
	vec3 world_cam = normalize(INV_VIEW_MATRIX[2].xyz);
	float back_sun = pow(max(dot(-world_cam, normalize(sun_dir)), 0.0), 3.0);
	ALBEDO = tex.rgb * tint_mod * mix(0.20, 0.88, v_ao);
	EMISSION = translucency_col * tex.rgb * back_sun * 0.38 * v_ao;
	// Post-rain glossy wet sheen on pine needles catches cool sky & golden rim glints!
	ROUGHNESS = 0.38;
	SPECULAR = 0.56;
	AO = mix(0.18, 1.0, v_ao);
}
