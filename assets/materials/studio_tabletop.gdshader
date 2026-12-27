shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// 治愈系阳光窗台原木桌面 Shader：
// - 世界坐标 XZ 采样木纹（围绕生态瓶 360° 旋转时木纹随世界自然转动，绝不滑动）
// - 前景暖阳光柔焦高光 + 远端柔和淡入窗台边缘，彻底消除全面屏（20:9 / 21:9）桌底断层
uniform vec4 table_tint : source_color = vec4(0.89, 0.76, 0.62, 1.0);
uniform sampler2D wood_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform float grain_scale = 0.085;
uniform float front_warmth = 0.14;
uniform float edge_fade_start = 10.0;
uniform float edge_fade_end = 18.0;

varying vec3 world_pos;
varying vec3 local_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_pos = VERTEX;
}

void fragment() {
	// 使用世界坐标采样柔和木纹，保证 360° 轨道旋转完全自然
	vec2 w_uv = vec2(world_pos.x * grain_scale, world_pos.z * grain_scale * 2.2);
	vec3 wood = texture(wood_albedo, w_uv).rgb;
	// 柔和混合奶油暖木基色，降低高对比噪点感，让底部 HUD 与瓶身更和谐
	vec3 base_col = mix(vec3(0.75, 0.58, 0.45), wood, 0.48) * table_tint.rgb;

	// 近景台面轻微暖阳光柔亮渐变，让全面屏下方留白更通透温润
	float front_t = smoothstep(-2.0, 26.0, local_pos.z);
	base_col *= (0.94 + front_warmth * front_t);

	// 瓶底附近自然微暗（烘托胡桃木底座立体感），远景后缘柔和变亮
	float r_center = length(world_pos.xz);
	float rim_lift = smoothstep(edge_fade_start, edge_fade_end, r_center);
	base_col = mix(base_col, base_col * 1.12 + vec3(0.03, 0.025, 0.02), rim_lift * 0.45);

	ALBEDO = clamp(base_col, 0.0, 1.0);
	ROUGHNESS = 0.72;
	METALLIC = 0.0;
	SPECULAR = 0.18;
}
