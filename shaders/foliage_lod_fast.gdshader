shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

// Apex Pass — Ultra-Fast Mobile Undergrowth Card Shader (Ferns, Shrubs & Meadow Tufts)

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);
uniform vec3 tint_mod : source_color = vec3(0.92, 1.06, 0.84);
uniform float alpha_cutoff = 0.36;
uniform float wind_strength = 0.025;
uniform float local_height = 0.85;
uniform float fade_start = 85.0;
uniform float fade_end = 135.0;

varying float v_var;
varying float v_h;
varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_var = hash21(MODEL_MATRIX[3].xz * 0.83);
	v_h = clamp(VERTEX.y / max(0.08, local_height), 0.0, 1.0);
	float sway = sin(TIME * 1.4 + MODEL_MATRIX[3].x * 0.41 + MODEL_MATRIX[3].z * 0.33);
	VERTEX.x += sway * wind_strength * v_h;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float cam_d = length(CAMERA_POSITION_WORLD - v_world_pos);
	vec4 tex = texture(albedo_tex, UV);
	float dist_fade = 1.0 - smoothstep(fade_start, fade_end, cam_d);
	ALPHA = tex.a * dist_fade;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;

	vec3 inst_var = mix(vec3(0.86, 1.06, 0.82), vec3(1.14, 1.06, 0.72), v_var);
	float root_ao = mix(0.50, 1.04, smoothstep(0.0, 0.72, v_h));
	vec3 col = tex.rgb * tint_mod * inst_var * root_ao * vec3(0.95, 0.98, 0.86);
	float mist = smoothstep(90.0, 240.0, cam_d) * 0.25;
	ALBEDO = mix(col, vec3(0.42, 0.60, 0.80), mist);
}
