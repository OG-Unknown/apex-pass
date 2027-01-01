shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Dual-Layer Automotive Paint Shader (Metallic-Flake Base + Liquid-Glass Clearcoat)
// Calibrated for Vulkan mobile + AgX tonemapper. STRICTLY ZERO fake ambient EMISSION washout!
uniform vec3 shadow_color    : source_color = vec3(0.62, 0.34, 0.00);
uniform vec3 base_color      : source_color = vec3(1.00, 0.72, 0.00);
uniform vec3 highlight_color : source_color = vec3(1.00, 0.88, 0.24);

uniform float metallic_base   : hint_range(0.0, 1.0) = 0.34;
uniform float paint_roughness : hint_range(0.08, 0.40) = 0.18;
uniform float flake_strength  : hint_range(0.0, 0.15) = 0.045;
uniform float clearcoat_val   : hint_range(0.0, 1.0) = 1.0;
uniform float clearcoat_rough : hint_range(0.005, 0.15) = 0.015;

uniform float has_albedo_tex : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 v_local_pos;

float hash31(vec3 p) {
	p = fract(p * vec3(443.8975, 397.2973, 491.1871));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	vec3 N = normalize(NORMAL);
	vec3 V = normalize(VIEW);
	float ndv = clamp(dot(N, V), 0.0, 1.0);

	// 1. Deep 3-tone metallic flop (rich dark contour edge -> vivid OEM midtone -> bright facing crown)
	vec3 paint = mix(base_color, highlight_color, pow(ndv, 1.5) * 0.34);
	paint = mix(paint, shadow_color, pow(1.0 - ndv, 2.2) * 0.56);
	if (has_albedo_tex > 0.5) {
		vec3 tex_c = texture(albedo_tex, UV).rgb;
		paint = tex_c * mix(0.80, 1.10, pow(ndv, 0.9));
	}

	// Grounding rocker-panel ambient darkening
	paint *= mix(0.76, 1.0, smoothstep(0.08, 0.44, v_local_pos.y));

	// 2. Ultra-fine sub-pixel micro metallic-flake modulation (zero visible grid speckles!)
	float flake = hash31(floor(v_local_pos * 1200.0));
	float flake_var = (flake - 0.5) * 2.0 * flake_strength;
	float base_r = clamp(paint_roughness + flake_var, 0.14, 0.24);
	paint += highlight_color * max(0.0, flake - 0.90) * flake_strength * 0.85 * ndv;

	ALBEDO = paint;
	EMISSION = vec3(0.0);
	METALLIC = metallic_base;
	ROUGHNESS = base_r;
	SPECULAR = 0.95;
	CLEARCOAT = clearcoat_val;
	CLEARCOAT_ROUGHNESS = clearcoat_rough;
}
