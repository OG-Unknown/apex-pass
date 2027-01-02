shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Physically Accurate Dual-Layer Automotive Paint Shader (Vulkan mobile + AgX)
// Solid Enamel (Porsche Yellow, Ferrari Red, Corvette White): METALLIC=0.0, ROUGH=0.24, SPEC=0.55, CLEARCOAT=1.0 @ 0.012
// True Metallic (DB12, M4, SC18, Superbird):                METALLIC=0.72, ROUGH=0.26, SPEC=0.65, CLEARCOAT=1.0 @ 0.015
// STRICTLY ZERO EMISSION! Real photographic autoshop_01 HDRI creates wet lacquer & metallic depth.
uniform vec3 shadow_color    : source_color = vec3(0.62, 0.34, 0.00);
uniform vec3 base_color      : source_color = vec3(1.00, 0.72, 0.00);
uniform vec3 highlight_color : source_color = vec3(1.00, 0.88, 0.24);

uniform float metallic_base   : hint_range(0.0, 1.0) = 0.0;
uniform float paint_roughness : hint_range(0.08, 0.45) = 0.24;
uniform float spec_val        : hint_range(0.0, 1.0) = 0.55;
uniform float flake_strength  : hint_range(0.0, 0.08) = 0.0;
uniform float clearcoat_val   : hint_range(0.0, 1.0) = 1.0;
uniform float clearcoat_rough : hint_range(0.005, 0.15) = 0.012;

uniform float has_albedo_tex : hint_range(0.0, 1.0) = 0.0;
uniform float tex_boost : hint_range(0.5, 2.0) = 1.0;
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

	// Subtle real metallic-flop gradient (gentle on enamels, richer on metallics)
	float is_met = smoothstep(0.2, 0.6, metallic_base);
	vec3 paint = mix(base_color, highlight_color, pow(ndv, 1.4) * mix(0.10, 0.30, is_met));
	paint = mix(paint, shadow_color, pow(1.0 - ndv, 2.3) * mix(0.22, 0.52, is_met));
	if (has_albedo_tex > 0.5) {
		vec3 tex_c = texture(albedo_tex, UV).rgb * tex_boost;
		paint = tex_c * mix(0.94, 1.18, pow(1.0 - ndv, 2.0) * 0.4 + ndv * 0.6);
	}

	// Grounding rocker-panel ambient darkening
	paint *= mix(0.78, 1.0, smoothstep(0.08, 0.42, v_local_pos.y));

	// Ultra-fine sub-pixel metallic flake (disabled completely for solid enamel cars!)
	float base_r = paint_roughness;
	if (flake_strength > 0.001) {
		float flake = hash31(floor(v_local_pos * 1300.0));
		base_r = clamp(paint_roughness + (flake - 0.5) * 2.0 * flake_strength, 0.18, 0.32);
	}

	ALBEDO = paint;
	EMISSION = vec3(0.0);
	METALLIC = metallic_base;
	ROUGHNESS = base_r;
	SPECULAR = spec_val;
	CLEARCOAT = clearcoat_val;
	CLEARCOAT_ROUGHNESS = clearcoat_rough;
}
