shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

// Apex Pass — Asphalt 8 Alps Two-Sided Photorealistic Conifer Card Shader
// Rich natural evergreen depth + 3D half-Lambert wrap lighting + cool alpine sky fill
// so crossed tree planes keep rich dark needle interior AND never show pitch-black sides!

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform vec3 tint_mod : source_color = vec3(1.0, 1.0, 1.0);
uniform float alpha_cutoff = 0.44;
uniform float wind_strength = 0.018;
uniform float fast_mode = 1.0;

varying float v_var;
varying float v_height;
varying vec3 v_world_pos;
varying vec3 v_card_n;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_var = hash21(MODEL_MATRIX[3].xz * 0.73);
	v_height = clamp(1.0 - UV.y, 0.0, 1.0);
	float sway = sin(TIME * 1.15 + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.29);
	VERTEX.x += sway * wind_strength * v_height * v_height;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 local_out = normalize(vec3(VERTEX.x * 0.72, 0.42 + v_height * 0.48, VERTEX.z * 0.72) + vec3(0.0, 0.01, 0.0));
	v_card_n = normalize((MODEL_MATRIX * vec4(local_out, 0.0)).xyz);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;

	// Natural subtle per-tree hue variety
	vec3 cool_t = vec3(0.86, 0.96, 1.00);
	vec3 warm_t = vec3(1.08, 1.00, 0.84);
	vec3 tree_var = mix(cool_t, warm_t, v_var);

	// Grounded AO: deeper shadow near roots & trunk, crisp sunlit upper crown
	float crown_ao = mix(0.46, 1.02, smoothstep(0.0, 0.88, v_height));

	// Half-Lambert golden-hour wrap lighting with rich alpine shadow depth (NEVER black, NEVER chalky!)
	vec3 to_sun = normalize(sun_dir);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndl = dot(normalize(v_card_n), to_sun) * 0.5 + 0.5;
	float back_rim = pow(max(dot(-view_dir, to_sun), 0.0), 3.6) * v_height;

	vec3 shadow_col = vec3(0.32, 0.42, 0.54);
	vec3 sun_col = vec3(1.12, 0.96, 0.74);
	vec3 light_col = mix(shadow_col, sun_col, smoothstep(0.18, 0.90, ndl));
	light_col += vec3(0.34, 0.24, 0.12) * back_rim * 0.30;

	vec3 col = tex.rgb * tint_mod * tree_var * crown_ao * light_col * 0.92;

	// Mild golden-blue alpine horizon haze keeping midground trees crisp & dark evergreen
	float cam_d = length(CAMERA_POSITION_WORLD - v_world_pos);
	float mist = smoothstep(220.0, 820.0, cam_d) * 0.34;
	vec3 mist_c = mix(vec3(0.42, 0.54, 0.70), vec3(0.84, 0.66, 0.46), pow(max(dot(normalize(v_world_pos - CAMERA_POSITION_WORLD), to_sun), 0.0), 3.0) * 0.55);
	col = mix(col, mist_c, mist);

	ALBEDO = col;
}
