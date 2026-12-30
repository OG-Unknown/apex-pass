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
	float detail = fbm(v_world_pos.xz * 0.018);
	float ridge_n = fbm(v_world_pos.xz * 0.068 + vec2(3.1, 9.4));
	float crag = 1.0 - abs(fbm(v_world_pos.xz * 0.042 - vec2(5.2, 1.7)) * 2.0 - 1.0);
	float strata = 0.68 + 0.32 * sin(elev * 0.34 + ridge_n * 4.5);

	// Crisp cool blue-slate alpine granite rock faces (NO flat cartoon olive green!)
	vec3 rock_tex = texture(rock_albedo, v_world_pos.xz * 0.016).rgb;
	vec3 granite = mix(vec3(0.055, 0.070, 0.095), rock_tex * vec3(0.18, 0.21, 0.25), 0.62) * strata * mix(0.65, 1.25, crag);

	// Shadowed dark blue-spruce lower timberline textured with sharp noise (fades naturally into mist)
	vec3 forest = mix(vec3(0.018, 0.032, 0.036), vec3(0.030, 0.050, 0.042), detail) * mix(0.6, 1.15, ridge_n);
	float tree_line = 1.0 - smoothstep(14.0 + detail * 22.0, 44.0 + detail * 20.0, elev);
	vec3 base = mix(granite, forest, tree_line * 0.68);

	// Jagged snow couloirs & alpine ridge snowfields showing exposed dark granite ribs!
	float snow_line = smoothstep(42.0 - ridge_n * 24.0, 92.0 - ridge_n * 20.0, elev);
	float snow_slope = smoothstep(0.52, 0.80, slope + (ridge_n - 0.44) * 0.34);
	float snow_mask = snow_line * snow_slope * smoothstep(0.32, 0.65, detail + 0.12);
	vec3 snow_col = mix(vec3(0.58, 0.64, 0.74), vec3(0.86, 0.82, 0.78), max(dot(n, normalize(sun_dir)), 0.0) * 0.75 + 0.25);

	vec3 col = mix(base, snow_col, snow_mask);
	// Realistic cool-blue mountain aerial perspective haze (never a muddy flat green wall!)
	float cam_d = length(CAMERA_POSITION_WORLD - v_world_pos);
	float haze = smoothstep(260.0, 820.0, cam_d) * smoothstep(120.0, -10.0, elev);
	col = mix(col, vec3(0.18, 0.22, 0.28), haze * 0.52);

	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.62, snow_mask);
	SPECULAR = mix(0.14, 0.32, snow_mask);
}
