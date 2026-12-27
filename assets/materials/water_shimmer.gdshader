shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

// 晶莹清透水面衔接波光 Shader（支持昼夜色调平滑联动，夜晚融入深邃月夜暗蓝不再发荧光青）
uniform vec4 shallow_color : source_color = vec4(0.32, 0.76, 0.86, 0.78);
uniform vec4 highlight_color : source_color = vec4(0.92, 0.99, 1.0, 0.94);
uniform vec4 night_shallow_color : source_color = vec4(0.06, 0.14, 0.28, 0.84);
uniform vec4 night_highlight_color : source_color = vec4(0.42, 0.62, 0.90, 0.78);
uniform float night_dim : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 6.0;
	float w1 = sin(p.x * 2.2 + TIME * 1.4 + sin(p.y * 1.8) * 0.7);
	float w2 = cos(p.y * 2.6 - TIME * 1.15 + cos(p.x * 1.5) * 0.6);
	float shimmer = smoothstep(0.68, 0.98, (w1 + w2) * 0.25 + 0.5);

	vec4 base_c = mix(shallow_color, night_shallow_color, night_dim);
	vec4 hi_c = mix(highlight_color, night_highlight_color, night_dim);

	ALBEDO = mix(base_c.rgb, hi_c.rgb, shimmer * mix(0.45, 0.30, night_dim));
	ROUGHNESS = mix(0.06, 0.12, night_dim);
	SPECULAR = mix(0.92, 0.75, night_dim);
	EMISSION = hi_c.rgb * (shimmer * mix(0.16, 0.025, night_dim));
	ALPHA = clamp(base_c.a + shimmer * mix(0.14, 0.08, night_dim), 0.0, 0.92);
}
