shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(0.46, 0.24, -0.85);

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
	for (int i = 0; i < 5; i++) { v += a * vnoise(p); p *= 2.07; a *= 0.5; }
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
	float detail = fbm(v_world_pos.xz * 0.024);
	float ridge_n = fbm(v_world_pos.xz * 0.088 + vec2(3.1, 9.4));
	float crag = 1.0 - abs(fbm(v_world_pos.xz * 0.055 - vec2(5.2, 1.7)) * 2.0 - 1.0);
	float strata = 0.62 + 0.38 * sin(elev * 0.42 + ridge_n * 5.2);

	// Crisp dark blue-slate Cascade granite rock faces with stronger geological relief!
	vec3 rock_tex = texture(rock_albedo, v_world_pos.xz * 0.022).rgb;
	vec3 granite = mix(vec3(0.048, 0.062, 0.086), rock_tex * vec3(0.20, 0.23, 0.27), 0.68) * strata * mix(0.55, 1.32, crag);

	vec3 forest = mix(vec3(0.016, 0.030, 0.034), vec3(0.028, 0.048, 0.040), detail) * mix(0.55, 1.18, ridge_n);
	float tree_line = 1.0 - smoothstep(10.0 + detail * 20.0, 38.0 + detail * 18.0, elev);
	vec3 base = mix(granite, forest, tree_line * 0.60);

	// Exposed snow couloirs & crisp alpine ridges
	float snow_line = smoothstep(32.0 - ridge_n * 22.0, 78.0 - ridge_n * 18.0, elev);
	float snow_slope = smoothstep(0.50, 0.78, slope + (ridge_n - 0.44) * 0.38);
	float snow_mask = snow_line * snow_slope * smoothstep(0.30, 0.66, detail + 0.14);
	vec3 snow_col = mix(vec3(0.56, 0.63, 0.74), vec3(0.88, 0.84, 0.80), max(dot(n, normalize(sun_dir)), 0.0) * 0.78 + 0.22);

	vec3 col = mix(base, snow_col, snow_mask);
	float cam_d = length(CAMERA_POSITION_WORLD - v_world_pos);
	float haze = smoothstep(280.0, 880.0, cam_d) * smoothstep(110.0, -10.0, elev);
	col = mix(col, vec3(0.19, 0.23, 0.30), haze * 0.48);

	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.60, snow_mask);
	SPECULAR = mix(0.15, 0.34, snow_mask);
}
