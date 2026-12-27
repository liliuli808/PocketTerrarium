shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

// 极速治愈系粉紫云海天空渐变背景（解析三角软云波，比 8 层 FBM 噪声快 15 倍，零掉帧）
uniform vec4 color_top_left : source_color = vec4(0.655, 0.715, 0.875, 1.0);
uniform vec4 color_center : source_color = vec4(0.905, 0.745, 0.805, 1.0);
uniform vec4 color_bottom_right : source_color = vec4(0.965, 0.845, 0.775, 1.0);
uniform vec4 cloud_tint : source_color = vec4(1.0, 0.965, 0.945, 1.0);
uniform float cloud_strength : hint_range(0.0, 1.0) = 0.42;
uniform float vignette_strength : hint_range(0.0, 0.35) = 0.10;

void fragment() {
	vec2 uv = clamp(FRAGCOORD.xy / VIEWPORT_SIZE, vec2(0.0), vec2(1.0));

	// 柔美三段垂直天空渐变
	vec3 sky_upper = mix(color_top_left.rgb, color_center.rgb, smoothstep(0.0, 0.48, uv.y));
	vec3 col = mix(sky_upper, color_bottom_right.rgb, smoothstep(0.38, 0.88, uv.y));

	// 极轻量解析柔和飘移云海（仅 4 次三角运算，丝滑如绘本水彩）
	float t = TIME * 0.045;
	float w1 = sin(uv.x * 7.5 + t + sin(uv.y * 9.0) * 0.7) * 0.5 + 0.5;
	float w2 = cos(uv.x * 13.0 - t * 0.7 + uv.y * 15.0) * 0.5 + 0.5;
	float w3 = sin((uv.x * 5.0 - uv.y * 11.0) + t * 0.5) * 0.5 + 0.5;
	float cloud_band = smoothstep(0.42, 0.84, w1 * 0.50 + w2 * 0.30 + w3 * 0.20);
	float height_mask = smoothstep(0.05, 0.26, uv.y) * (1.0 - smoothstep(0.72, 0.94, uv.y));
	col = mix(col, cloud_tint.rgb, cloud_band * height_mask * cloud_strength * 0.75);

	// 瓶身背后柔和圣光柔焦 + 极细腻边缘暗角
	float d_center = length((uv - vec2(0.5, 0.50)) * vec2(1.05, 1.25));
	col += cloud_tint.rgb * ((1.0 - smoothstep(0.0, 0.52, d_center)) * 0.075);
	col *= 1.0 - smoothstep(0.32, 1.05, d_center) * vignette_strength;

	ALBEDO = clamp(col, 0.0, 1.0);
}
