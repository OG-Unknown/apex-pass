shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_emerald : source_color = vec3(0.014, 0.195, 0.148);
uniform vec3 deep_obsidian : source_color = vec3(0.005, 0.048, 0.052);
uniform vec3 highlight_jade : source_color = vec3(0.052, 0.42, 0.31);
uniform vec3 warm_flake_tint : source_color = vec3(0.36, 0.56, 0.36);
uniform float flake_scale = 340.0;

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
	float fresnel = pow(1.0 - ndv, 2.8);
	float mid_band = pow(ndv, 1.25);

	// Deep luxury Verde Ermes tri-coat flip (jade sunlit crown -> deep emerald -> obsidian shadow edge)
	vec3 paint = mix(base_emerald, highlight_jade, mid_band * 0.85);
	paint = mix(paint, deep_obsidian, fresnel * 0.55);

	// Micro metallic flake shimmer
	vec3 cell = floor(v_local_pos * flake_scale);
	float fl_hit = smoothstep(0.68, 0.99, hash31(cell));
	paint += warm_flake_tint * fl_hit * 0.22 * (0.35 + 0.65 * mid_band);

	ALBEDO = paint;
	METALLIC = 0.82;
	ROUGHNESS = mix(0.11, 0.065, fl_hit * 0.55);
	SPECULAR = 0.96;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.018;
}
