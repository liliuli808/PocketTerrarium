shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

// 晶莹高透吹制厚玻璃 Mason 生态瓶 Shader（对齐参考图双侧柔和弧光与通透瓶心）
uniform vec4 tint_color : source_color = vec4(0.96, 0.97, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.99, 0.98, 1.0);
uniform vec4 edge_dark_color : source_color = vec4(0.28, 0.24, 0.28, 1.0);
uniform float fresnel_power : hint_range(2.0, 7.0) = 4.0;
uniform float base_alpha : hint_range(0.0, 0.05) = 0.0;
uniform float rim_alpha : hint_range(0.0, 0.90) = 0.52;
uniform float rim_emission_strength : hint_range(0.0, 1.0) = 0.30;
uniform float spec_strength : hint_range(0.0, 1.5) = 1.0;
uniform float glass_roughness : hint_range(0.01, 0.25) = 0.02;
uniform float desktop_transparent_mode : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndotv = clamp(dot(n, v), 0.0, 1.0);

	// 1. 细腻厚壁玻璃轮廓暗带
	float dark_band = smoothstep(0.50, 0.16, ndotv) * (1.0 - smoothstep(0.08, 0.01, ndotv));
	// 2. 清晰亮白外轮廓高光
	float bright_rim = pow(1.0 - ndotv, fresnel_power);
	// 桌面透明态专用：极外沿清晰玻璃折射细边（在纯白网页与深色壁纸上都清晰立体）
	float outer_contour = smoothstep(0.32, 0.04, ndotv);

	// 3. 左肩柔和竖条摄影窗反射 + 右肩细亮丝（夜晚自动柔和为清冷月色高光，不抢主视觉）
	vec3 win_l = normalize(vec3(-0.62, 0.38, 0.68));
	float spec_l = (pow(clamp(dot(n, win_l), 0.0, 1.0), 42.0) * 0.42 + pow(clamp(dot(n, win_l), 0.0, 1.0), 140.0) * 0.92) * spec_strength;

	vec3 win_r = normalize(vec3(0.68, 0.28, 0.67));
	float spec_r = pow(clamp(dot(n, win_r), 0.0, 1.0), 64.0) * 0.46 * spec_strength;

	// 4. 宽口瓶唇晶亮微反光
	float lip_glint = pow(clamp(dot(n, normalize(vec3(-0.18, 0.88, 0.44))), 0.0, 1.0), 58.0) * 0.58 * spec_strength;

	float spec_total = spec_l + spec_r + lip_glint;

	vec3 desk_glass_tint = mix(tint_color.rgb, vec3(0.70, 0.86, 0.92), 0.55);
	vec3 eff_tint = mix(tint_color.rgb, desk_glass_tint, desktop_transparent_mode);
	vec3 desk_edge = mix(edge_dark_color.rgb, vec3(0.24, 0.34, 0.40), 0.45);
	vec3 eff_edge = mix(edge_dark_color.rgb, desk_edge, desktop_transparent_mode);

	float dark_mix = clamp(dark_band * mix(0.72, 0.92, desktop_transparent_mode) + outer_contour * 0.32 * desktop_transparent_mode, 0.0, 1.0);
	vec3 body_col = mix(eff_tint, eff_edge, dark_mix);
	float highlight_mix = clamp(bright_rim * mix(0.78, 0.46, desktop_transparent_mode) + spec_total * mix(1.15, 0.95, desktop_transparent_mode), 0.0, 1.0);
	ALBEDO = mix(body_col, rim_color.rgb, highlight_mix);
	ROUGHNESS = glass_roughness;
	METALLIC = 0.02;
	SPECULAR = 0.96;
	float em_scale = mix(1.0, 0.68, desktop_transparent_mode);
	EMISSION = rim_color.rgb * (bright_rim * rim_emission_strength + spec_l * 0.68 + spec_r * 0.34 + lip_glint * 0.50) * em_scale;
	float eff_base_alpha = max(base_alpha, 0.095 * desktop_transparent_mode);
	float eff_dark_alpha = dark_band * mix(0.32, 0.46, desktop_transparent_mode) + outer_contour * 0.22 * desktop_transparent_mode;
	ALPHA = clamp(eff_base_alpha + eff_dark_alpha + bright_rim * rim_alpha + spec_total * 0.56, 0.0, 0.88);
}
