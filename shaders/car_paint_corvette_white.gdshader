shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rain_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rain_mask : filter_linear_mipmap, repeat_enable;

// Ceramic Matrix Gray Metallic Clearcoat (Chevrolet Corvette C8 Factory Flagship)
uniform vec3 shadow_pearl : source_color = vec3(0.42, 0.46, 0.51);
uniform vec3 base_arctic : source_color = vec3(0.74, 0.77, 0.81);
uniform vec3 highlight_ice : source_color = vec3(0.95, 0.97, 1.00);
uniform vec3 pearl_flake : source_color = vec3(0.78, 0.86, 0.96);
uniform float flake_scale = 680.0;
uniform float drop_scale = 2.2;

varying vec3 v_local_pos;
varying vec3 v_local_norm;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_local_pos = VERTEX;
	v_local_norm = normalize(NORMAL);
}

void fragment() {
	vec3 N = normalize(NORMAL);
	vec3 V = normalize(VIEW);
	float ndv = clamp(dot(N, V), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.3);
	float crown = pow(ndv, 1.12);

	// Tri-planar micro raindrop beads on upward surfaces
	vec3 an = pow(abs(v_local_norm), vec3(4.0));
	an /= max(dot(an, vec3(1.0)), 0.0001);
	vec2 uv_x = v_local_pos.zy * drop_scale;
	vec2 uv_y = v_local_pos.xz * drop_scale;
	vec2 uv_z = v_local_pos.xy * drop_scale;
	vec3 rn = texture(rain_normal, uv_x).rgb * an.x
			+ texture(rain_normal, uv_y).rgb * an.y
			+ texture(rain_normal, uv_z).rgb * an.z;
	float rm = texture(rain_mask, uv_x).r * an.x
			 + texture(rain_mask, uv_y).r * an.y
			 + texture(rain_mask, uv_z).r * an.z;
	float up_mask = smoothstep(0.18, 0.72, v_local_norm.y);
	float bead = rm * up_mask;

	// Fine liquid silver-pearl micro-flake
	vec3 fp = floor(v_local_pos * flake_scale);
	float fl = hash31(fp);
	float spark = pow(smoothstep(0.64, 1.0, fl), 1.7) * (0.28 + 0.72 * fresnel);

	vec3 col = mix(shadow_pearl, base_arctic, smoothstep(0.0, 0.58, crown));
	col = mix(col, highlight_ice, smoothstep(0.40, 0.96, fresnel * 0.70 + crown * 0.32));
	col += pearl_flake * spark * 0.16;

	ALBEDO = col;
	METALLIC = 0.56 + spark * 0.16;
	ROUGHNESS = mix(0.088, 0.030, bead);
	SPECULAR = 0.98;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = mix(0.008, 0.004, bead);
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), rn, bead * 0.68);
	NORMAL_MAP_DEPTH = 0.95;
}
