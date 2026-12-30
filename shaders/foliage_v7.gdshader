shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform vec3 translucency_col : source_color = vec3(0.28, 0.38, 0.12);
uniform vec3 tint_mod : source_color = vec3(0.86, 0.92, 0.80);
uniform float wind_strength = 0.06;

varying float v_ao;

void vertex() {
	v_ao = clamp(COLOR.r, 0.22, 1.0);
	float h_fac = clamp(VERTEX.y * 0.06, 0.0, 1.0);
	float sway = sin(TIME * 1.2 + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.29 + VERTEX.y * 0.45);
	VERTEX.x += sway * wind_strength * h_fac;
	VERTEX.z += cos(TIME * 1.0 + MODEL_MATRIX[3].z * 0.41) * wind_strength * 0.45 * h_fac;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < 0.36) {
		discard;
	}
	vec3 world_cam = normalize(INV_VIEW_MATRIX[2].xyz);
	float back_sun = pow(max(dot(-world_cam, normalize(sun_dir)), 0.0), 3.0);
	// Volumetric baked 3D crown AO darkens inner core near trunk dramatically!
	ALBEDO = tex.rgb * tint_mod * mix(0.24, 0.92, v_ao);
	EMISSION = translucency_col * tex.rgb * back_sun * 0.42 * v_ao;
	ROUGHNESS = 0.72;
	SPECULAR = 0.24;
	AO = mix(0.22, 1.0, v_ao);
}
