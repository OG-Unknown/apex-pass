shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D sky_panorama : source_color, filter_linear_mipmap, repeat_enable;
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
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p *= 2.15; a *= 0.5; }
	return v;
}
vec2 dir_to_equirect(vec3 d) {
	vec3 n = normalize(d);
	return vec2(atan(n.z, n.x) / (2.0 * PI) + 0.5, acos(clamp(n.y, -1.0, 1.0)) / PI);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv1 = vec2(UV.x * 6.5, UV.y * 3.0 - TIME * 1.25);
	vec2 uv2 = vec2(UV.x * 13.0 + 1.7, UV.y * 6.0 - TIME * 2.05);
	float h1 = fbm(uv1);
	float h2 = fbm(uv2);
	float eps = 0.035;
	float hx = fbm(uv1 + vec2(eps, 0.0)) + fbm(uv2 + vec2(eps, 0.0)) * 0.6;
	float hz = fbm(uv1 + vec2(0.0, eps)) + fbm(uv2 + vec2(0.0, eps)) * 0.6;
	vec3 flow_n = normalize(vec3((h1 + h2 * 0.6 - hx) * 2.6, 1.0, (h1 + h2 * 0.6 - hz) * 2.6));
	vec3 N = normalize(mix(v_world_norm, flow_n, 0.38));
	vec3 V = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 R = reflect(-V, N);
	R.y = max(R.y, 0.02);

	vec2 eq = dir_to_equirect(R);
	eq.x = fract(eq.x + 0.10);
	vec3 sky_col = texture(sky_panorama, eq).rgb * vec3(0.86, 0.92, 1.0);
	float sky_l = dot(sky_col, vec3(0.2126, 0.7152, 0.0722));
	sky_col += sky_col * pow(smoothstep(0.45, 0.94, sky_l), 2.0) * 1.6;

	// Organic noise-perturbed bank edge (no straight cut seam!)
	float edge_n = (fbm(vec2(UV.y * 4.5, 2.3)) - 0.5) * 0.24;
	float ux = UV.x + edge_n;
	float edge_fade = smoothstep(0.02, 0.26, ux) * smoothstep(0.98, 0.72, ux);
	float foam = smoothstep(0.74, 0.96, h1 * 0.55 + h2 * 0.55) * (0.25 + 0.75 * (1.0 - edge_fade));
	vec3 bed_col = vec3(0.014, 0.026, 0.028);
	float fresnel = 0.08 + 0.92 * pow(1.0 - clamp(dot(N, V), 0.0, 1.0), 3.4);
	vec3 col = mix(bed_col, sky_col * 0.68, clamp(fresnel * 0.90, 0.14, 0.90));
	col = mix(col, vec3(0.78, 0.84, 0.90), foam * 0.34);

	ALBEDO = col;
	ALPHA = clamp(edge_fade * 0.90, 0.0, 0.90);
	ROUGHNESS = mix(0.018, 0.34, foam);
	METALLIC = 0.08;
	SPECULAR = 1.0;
}
