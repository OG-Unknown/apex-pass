shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

// Apex Pass — Fast Photogrammetry Undergrowth Shader (Real CC0 Polyhaven Ferns, Shrubs & Grass)
// Balanced golden-hour half-Lambert wrap lighting so shaded embankments show rich, crisp emerald
// frond detail (never crushed muddy silhouettes!) while staying ultra-fast on mobile GLES3.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform vec3 tint_mod : source_color = vec3(1.0, 1.04, 0.92);
uniform float alpha_cutoff = 0.32;
uniform float wind_strength = 0.032;
uniform float local_height = 0.40;
uniform float fade_start = 115.0;
uniform float fade_end = 165.0;

varying float v_var;
varying float v_h;
varying vec3 v_world_pos;
varying vec3 v_world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_var = hash21(MODEL_MATRIX[3].xz * 0.83);
	v_h = clamp(VERTEX.y / max(0.08, local_height), 0.0, 1.0);
	float sway = sin(TIME * 1.4 + MODEL_MATRIX[3].x * 0.41 + MODEL_MATRIX[3].z * 0.33 + VERTEX.x * 0.6);
	VERTEX.x += sway * wind_strength * v_h;
	VERTEX.z += sway * wind_strength * 0.42 * v_h;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n_loc = normalize(NORMAL * 0.52 + vec3(0.0, 0.78, 0.0));
	v_world_norm = normalize((MODEL_MATRIX * vec4(n_loc, 0.0)).xyz);
}

void fragment() {
	float cam_d = length(CAMERA_POSITION_WORLD - v_world_pos);
	if (cam_d > fade_end) {
		discard;
	}
	vec4 tex = texture(albedo_tex, UV);
	float dist_fade = 1.0 - smoothstep(fade_start, fade_end, cam_d);
	ALPHA = tex.a * dist_fade;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;

	vec3 to_sun = normalize(sun_dir);
	vec3 vdir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndl = dot(normalize(v_world_norm), to_sun) * 0.5 + 0.5;
	// Subsurface translucent sunlit rim through fern fronds & grass blades
	float back_rim = pow(max(dot(-vdir, to_sun), 0.0), 2.4) * (0.35 + 0.65 * v_h);

	vec3 cool_t = vec3(0.88, 1.04, 0.88);
	vec3 warm_t = vec3(1.16, 1.08, 0.78);
	vec3 inst_var = mix(cool_t, warm_t, v_var);

	// Grounded AO at base -> crisp rich forest-emerald frond tips (balanced between shadow & sun!)
	float root_ao = mix(0.46, 0.96, smoothstep(0.0, 0.72, v_h));
	vec3 base_rgb = pow(max(tex.rgb, vec3(0.0)), vec3(0.92));
	vec3 sh_col = vec3(0.32, 0.44, 0.36);
	vec3 hi_col = vec3(0.92, 0.94, 0.68);
	vec3 lit = mix(sh_col, hi_col, smoothstep(0.18, 0.88, ndl));
	lit += vec3(0.34, 0.44, 0.14) * back_rim * 0.36;

	vec3 col = base_rgb * tint_mod * inst_var * root_ao * lit * 0.94;

	float mist = smoothstep(110.0, 290.0, cam_d) * 0.22;
	col = mix(col, vec3(0.46, 0.56, 0.70), mist);
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
}
