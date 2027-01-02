shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

// Apex Pass — Crisp Lush Asphalt 8 Alps Conifer Shader (Fast linear mipmap, ZERO dark flat silhouettes!)

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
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
	float sway = sin(TIME * 1.1 + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.29);
	VERTEX.x += sway * wind_strength * v_height * v_height;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Soft upward-biased spherical crown normal avoids harsh dark vertical card seams!
	vec3 local_out = normalize(vec3(VERTEX.x * 0.55, 0.70 + v_height * 0.45, VERTEX.z * 0.55) + vec3(0.0, 0.01, 0.0));
	v_card_n = normalize((MODEL_MATRIX * vec4(local_out, 0.0)).xyz);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;

	vec3 tree_var = mix(vec3(0.88, 1.00, 0.94), vec3(1.12, 1.02, 0.80), v_var);
	float crown_ao = mix(0.56, 1.08, smoothstep(0.0, 0.82, v_height));

	vec3 to_sun = normalize(sun_dir);
	float ndl = dot(normalize(v_card_n), to_sun) * 0.5 + 0.5;
	// Warm sunlit alpine spruce tips + soft readable cool-green shadows (never pitch black!)
	vec3 shadow_col = vec3(0.38, 0.54, 0.62);
	vec3 sun_col = vec3(1.18, 1.02, 0.78);
	vec3 light_col = mix(shadow_col, sun_col, smoothstep(0.15, 0.88, ndl));

	vec3 col = tex.rgb * tint_mod * tree_var * crown_ao * light_col * 0.96;

	float cam_d = length(CAMERA_POSITION_WORLD - v_world_pos);
	float mist = smoothstep(260.0, 860.0, cam_d) * 0.34;
	vec3 mist_c = mix(vec3(0.42, 0.60, 0.82), vec3(0.92, 0.74, 0.52), 0.25);
	ALBEDO = mix(col, mist_c, mist);
}
