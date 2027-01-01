shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

// Apex Pass V8 — Asphalt 8 Alps 2x2 Multi-Species Tree Card Shader
// Batches ALL 4 distinct silhouettes (Spruce, Golden Larch, Silver Birch, Stone Pine)
// into a single MultiMeshInstance3D using INSTANCE_CUSTOM = (tile_col, tile_row, tint_bias, 0).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float use_atlas_2x2 = 0.0;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform vec3 tint_mod : source_color = vec3(1.0, 1.0, 1.0);
uniform float alpha_cutoff = 0.42;
uniform float wind_strength = 0.018;
uniform float fast_mode = 1.0;

varying float v_var;
varying float v_height;
varying float v_tint_bias;
varying vec2 v_uv;
varying vec3 v_world_pos;
varying vec3 v_card_n;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_var = hash21(MODEL_MATRIX[3].xz * 0.73);
	// CRITICAL: compute root-to-crown height BEFORE remapping UV into the 2x2 atlas!
	v_height = clamp(1.0 - UV.y, 0.0, 1.0);
	if (use_atlas_2x2 > 0.5) {
		float col = floor(INSTANCE_CUSTOM.r + 0.5);
		float row = floor(INSTANCE_CUSTOM.g + 0.5);
		// Slight 1px-equivalent tile inset eliminates atlas seam bleeding across mip levels
		vec2 tile_uv = clamp(UV, vec2(0.012), vec2(0.988));
		v_uv = (tile_uv + vec2(col, row)) * 0.5;
		v_tint_bias = INSTANCE_CUSTOM.b;
	} else {
		v_uv = UV;
		v_tint_bias = 0.5;
	}
	float sway = sin(TIME * 1.15 + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.29);
	VERTEX.x += sway * wind_strength * v_height * v_height;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 local_out = normalize(vec3(VERTEX.x * 0.72, 0.42 + v_height * 0.48, VERTEX.z * 0.72) + vec3(0.0, 0.01, 0.0));
	v_card_n = normalize((MODEL_MATRIX * vec4(local_out, 0.0)).xyz);
}

void fragment() {
	vec4 tex = texture(albedo_tex, v_uv);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;

	// Natural per-instance & per-species warm/cool tint bias (Larches/Birches warm gold, Spruces/Pines evergreen)
	vec3 cool_t = vec3(0.86, 0.96, 1.00);
	vec3 warm_t = vec3(1.10, 1.00, 0.80);
	float t_mix = clamp(v_var * 0.55 + v_tint_bias * 0.45, 0.0, 1.0);
	vec3 tree_var = mix(cool_t, warm_t, t_mix);

	// Grounded AO: deeper shadow near roots & trunk, crisp sunlit upper crown
	float crown_ao = mix(0.48, 1.02, smoothstep(0.0, 0.88, v_height));

	vec3 to_sun = normalize(sun_dir);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndl = dot(normalize(v_card_n), to_sun) * 0.5 + 0.5;
	float back_rim = pow(max(dot(-view_dir, to_sun), 0.0), 3.6) * v_height;

	vec3 shadow_col = vec3(0.32, 0.42, 0.54);
	vec3 sun_col = vec3(1.12, 0.96, 0.74);
	vec3 light_col = mix(shadow_col, sun_col, smoothstep(0.18, 0.90, ndl));
	light_col += vec3(0.34, 0.24, 0.12) * back_rim * 0.30;

	vec3 col = tex.rgb * tint_mod * tree_var * crown_ao * light_col * 0.94;

	// Mild golden-blue alpine horizon haze keeping midground trees crisp
	float cam_d = length(CAMERA_POSITION_WORLD - v_world_pos);
	float mist = smoothstep(220.0, 820.0, cam_d) * 0.34;
	vec3 mist_c = mix(vec3(0.42, 0.54, 0.70), vec3(0.84, 0.66, 0.46), pow(max(dot(normalize(v_world_pos - CAMERA_POSITION_WORLD), to_sun), 0.0), 3.0) * 0.55);
	col = mix(col, mist_c, mist);

	ALBEDO = col;
}
