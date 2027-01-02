shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;

// Ultra-fast single-pass dark satin studio floor (ZERO texture fetches, ZERO white glare!)
uniform float groove_radius = 3.18;
uniform vec3 accent_color : source_color = vec3(0.0, 0.85, 1.0);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world_pos.xz;
	float dist = length(p);

	// Soft overhead studio spotlight pool under car fading smoothly to dark studio perimeter (silky zero-block floor!)
	float pool = exp(-pow(dist / 6.8, 2.0));
	vec3 col = mix(vec3(0.020, 0.024, 0.032), vec3(0.068, 0.074, 0.088), pool);

	// Subtle recessed machined turntable ring + thin tasteful car-matched accent edge
	float gd = abs(dist - groove_radius);
	float groove = 1.0 - smoothstep(0.012, 0.036, gd);
	float accent = 1.0 - smoothstep(0.008, 0.024, abs(dist - (groove_radius + 0.042)));
	col = mix(col, vec3(0.008, 0.010, 0.014), groove * 0.90);
	col = mix(col, accent_color * 0.52, accent * 0.62);

	// Seamless edge darkening so floor melts into dark studio backdrop without 3D fog!
	float edge = smoothstep(8.0, 26.0, dist);
	col = mix(col, vec3(0.020, 0.024, 0.032), edge);

	ALBEDO = col;
	EMISSION = accent_color * accent * 0.34;
	METALLIC = 0.08;
	ROUGHNESS = mix(0.34, 0.54, edge);
	SPECULAR = 0.32;
}
