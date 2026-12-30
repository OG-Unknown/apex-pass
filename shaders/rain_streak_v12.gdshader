shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D streak_tex : source_color, filter_linear;
uniform vec3 tint_col : source_color = vec3(1.0, 0.90, 0.78);
uniform float opacity = 0.14;

void vertex() {
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 up = normalize(vec3(0.09, 1.0, 0.0));
	float w = 0.015;
	float h = 1.65;
	VERTEX = right * (VERTEX.x * w) + up * (VERTEX.y * h);
}

void fragment() {
	vec4 t = texture(streak_tex, vec2(UV.x, fract(UV.y + TIME * 4.5)));
	ALBEDO = tint_col * t.rgb;
	ALPHA = t.a * opacity;
}
