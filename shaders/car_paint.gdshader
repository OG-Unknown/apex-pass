shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_teal : source_color = vec3(0.014, 0.165, 0.142);
uniform vec3 deep_obsidian : source_color = vec3(0.006, 0.042, 0.048);
uniform vec3 highlight_aqua : source_color = vec3(0.042, 0.34, 0.27);
uniform vec3 warm_flake_tint : source_color = vec3(0.26, 0.44, 0.32);
uniform float metallic_amount : hint_range(0.0, 1.0) = 0.86;
uniform float base_roughness : hint_range(0.0, 1.0) = 0.14;
uniform float clearcoat_amount : hint_range(0.0, 1.0) = 1.0;
uniform float clearcoat_rough : hint_range(0.0, 1.0) = 0.035;
uniform float flake_scale = 310.0;
uniform float flake_strength = 0.18;

varying vec3 v_local_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.5);
	float mid_band = pow(ndv, 1.4);
	vec3 paint = mix(base_teal, highlight_aqua, mid_band * 0.78);
	paint = mix(paint, deep_obsidian, fresnel * 0.62);

	vec3 cell = floor(v_local_pos * flake_scale);
	float fl_hit = smoothstep(0.70, 0.99, hash31(cell));
	paint += warm_flake_tint * fl_hit * flake_strength * (0.30 + 0.70 * mid_band);

	ALBEDO = paint;
	METALLIC = metallic_amount;
	ROUGHNESS = mix(base_roughness, base_roughness * 0.58, fl_hit * 0.45);
	SPECULAR = 0.90;
	CLEARCOAT = clearcoat_amount;
	CLEARCOAT_ROUGHNESS = clearcoat_rough;
}
