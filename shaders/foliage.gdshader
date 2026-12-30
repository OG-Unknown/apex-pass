shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec3 sun_dir = vec3(0.42, 0.19, -0.89);
uniform vec3 translucency_col : source_color = vec3(0.32, 0.42, 0.12);
uniform vec3 tint_mod : source_color = vec3(0.95, 0.98, 0.90);
uniform float wind_strength = 0.09;

void vertex() {
	float h_fac = clamp(VERTEX.y * 0.08, 0.0, 1.0);
	float sway = sin(TIME * 1.3 + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.29 + VERTEX.y * 0.5);
	VERTEX.x += sway * wind_strength * h_fac;
	VERTEX.z += cos(TIME * 1.1 + MODEL_MATRIX[3].z * 0.41) * wind_strength * 0.5 * h_fac;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	// Smooth organic taper eliminates rectangular top corners on crown cards!
	float edge_x = 1.0 - abs(UV.x * 2.0 - 1.0);
	float taper = smoothstep(0.0, 0.32, edge_x + (1.0 - UV.y) * 0.28);
	if (tex.a * taper < 0.34) {
		discard;
	}
	vec3 world_cam = normalize(INV_VIEW_MATRIX[2].xyz);
	float back_sun = pow(max(dot(-world_cam, normalize(sun_dir)), 0.0), 3.0);
	ALBEDO = tex.rgb * tint_mod * 0.82;
	EMISSION = translucency_col * tex.rgb * back_sun * 0.48;
	ROUGHNESS = 0.72;
	SPECULAR = 0.22;
}
