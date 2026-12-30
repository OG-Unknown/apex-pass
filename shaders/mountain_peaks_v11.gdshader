shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p *= 2.07; a *= 0.5; }
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_norm);
	float elev = v_world_pos.y;
	float slope = clamp(n.y, 0.0, 1.0);
	float detail = fbm(v_world_pos.xz * 0.025);
	float ridge_n = fbm(v_world_pos.xz * 0.085 + vec2(3.1, 9.4));
	float strata = 0.72 + 0.28 * sin(elev * 0.28 + ridge_n * 3.5);

	// Crisp dark wet Cascade granite cliffs with visible rocky strata
	vec3 granite = mix(vec3(0.06, 0.075, 0.095), texture(rock_albedo, v_world_pos.xz * 0.018).rgb * vec3(0.16, 0.18, 0.21), 0.55) * strata;
	// Dark lower timberline pine forest skirt
	vec3 forest = vec3(0.020, 0.042, 0.026) * (0.72 + 0.5 * detail);
	float tree_line = 1.0 - smoothstep(26.0 + detail * 24.0, 56.0 + detail * 22.0, elev);
	vec3 base = mix(granite, forest, tree_line * 0.88);

	// Jagged rocky snow couloirs & upper peak snowfields (shows dark rock teeth!)
	float snow_line = smoothstep(58.0 - ridge_n * 28.0, 118.0 - ridge_n * 22.0, elev);
	float snow_slope = smoothstep(0.56, 0.82, slope + (ridge_n - 0.45) * 0.32);
	float snow_mask = snow_line * snow_slope;
	vec3 snow_col = vec3(0.72, 0.75, 0.80);

	ALBEDO = mix(base, snow_col, snow_mask);
	ROUGHNESS = mix(0.92, 0.68, snow_mask);
	SPECULAR = mix(0.12, 0.30, snow_mask);
}
