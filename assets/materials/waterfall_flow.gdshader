shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// 治愈系微缩手办弧形动态瀑布 Shader（支持昼夜月色联动，夜晚化作幽蓝柔波不再刺眼发白）
uniform vec4 water_color : source_color = vec4(0.44, 0.84, 0.96, 0.84);
uniform vec4 foam_color : source_color = vec4(0.95, 0.99, 1.0, 0.96);
uniform vec4 night_water_color : source_color = vec4(0.09, 0.19, 0.36, 0.82);
uniform vec4 night_foam_color : source_color = vec4(0.34, 0.48, 0.72, 0.84);
uniform float night_dim : hint_range(0.0, 1.0) = 0.0;
uniform float flow_speed : hint_range(0.3, 4.0) = 1.85;

void fragment() {
	float u = UV.x;
	float v = UV.y;

	// 双层错速水流丝带
	float streak1 = sin(u * 26.0 + sin(v * 7.0 - TIME * flow_speed * 2.2) * 1.4) * 0.5 + 0.5;
	float streak2 = sin(u * 44.0 - v * 10.0 + TIME * flow_speed * 3.1) * 0.5 + 0.5;
	float ripple = sin((v * 14.0 - TIME * flow_speed * 4.5) + u * 5.0) * 0.5 + 0.5;
	float foam_lines = smoothstep(0.62, 0.94, streak1 * 0.65 + streak2 * 0.35) * (0.55 + 0.45 * ripple);

	// 顶部落水白沫与底部水花泛白
	float top_foam = 1.0 - smoothstep(0.0, 0.16, v);
	float bot_foam = smoothstep(0.76, 1.0, v);
	float foam_mix = clamp(foam_lines * 0.68 + top_foam * 0.85 + bot_foam * 0.90, 0.0, 1.0);

	// 两侧柔和透明羽化，无生硬方框边缘
	float edge_fade = smoothstep(0.0, 0.16, u) * smoothstep(1.0, 0.84, u);
	vec4 cur_water = mix(water_color, night_water_color, night_dim);
	vec4 cur_foam = mix(foam_color, night_foam_color, night_dim);
	vec3 col = mix(cur_water.rgb, cur_foam.rgb, foam_mix * mix(1.0, 0.72, night_dim));

	ALBEDO = col;
	ALPHA = clamp((cur_water.a + foam_mix * 0.16) * edge_fade, 0.0, 0.94);
}
