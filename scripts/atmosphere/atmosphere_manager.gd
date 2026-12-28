class_name AtmosphereManager
extends Node

## 昼夜与天气氛围管理器（表现层）
## - 一键平滑过渡：晴天午后 / 黄金日落 / 星夜微雨
## - 插值平行主光色温与角度、天空渐变、移动端柔和 Bloom、玻璃瓶反光色调
## - 夜晚自动点亮 emissive_at_night = true 的发光物件（并监听新放置/演变物件自动同步）
## - 内置轻量程序化循环白噪音（微风 / 暮蝉暖风 / 细雨滴答），平滑淡入淡出
## - 响应摇一摇触发全瓶季节粒子飘落（花瓣 / 落叶 / 萤火虫）

signal mood_changed(mood: int, mood_name: String)
signal seasonal_burst_triggered(particle_kind: String)

enum Mood {
	SUNNY_AFTERNOON = 0,
	GOLDEN_SUNSET = 1,
	STARRY_RAIN = 2,
}

const MOOD_NAMES: Dictionary = {
	Mood.SUNNY_AFTERNOON: "晴天午后",
	Mood.GOLDEN_SUNSET: "黄金日落",
	Mood.STARRY_RAIN: "星夜微雨",
}

const MOOD_SHORT_LABELS: Dictionary = {
	Mood.SUNNY_AFTERNOON: "晴天",
	Mood.GOLDEN_SUNSET: "日落",
	Mood.STARRY_RAIN: "星夜",
}

const SAMPLE_RATE: int = 16000

@export var world_environment: WorldEnvironment
@export var backdrop_mesh: MeshInstance3D
@export var sun_light: DirectionalLight3D
@export var fill_light: DirectionalLight3D
@export var rim_light: DirectionalLight3D
@export var grid_manager: GridManager
@export var elevation_hydro_system: ElevationHydroSystem
@export var terrarium_jar: TerrariumJar
@export var feedback_manager: FeedbackManager
@export var transition_duration: float = 1.15
@export var ambient_enabled: bool = true
@export var ambient_volume_db: float = -19.0

var _current_mood: int = Mood.SUNNY_AFTERNOON
var _night_glow_factor: float = 0.0
var _mood_tween: Tween = null

var _ambient_players: Dictionary = {} # Mood -> AudioStreamPlayer
var _rain_container: Node3D = null
var _rain_drops: Array[Dictionary] = []
var _rain_opacity: float = 0.0
var _star_container: Node3D = null
var _stars: Array[Dictionary] = []
var _burst_container: Node3D = null
var _elapsed_time: float = 0.0
var _desktop_transparent_mode: bool = false


func _ready() -> void:
	if elevation_hydro_system == null:
		elevation_hydro_system = get_node_or_null("../ElevationHydroSystem") as ElevationHydroSystem
	_build_weather_layers()
	_init_ambient_audio()

	if grid_manager != null:
		grid_manager.item_placed_3d.connect(_on_grid_visuals_updated_3d)
		grid_manager.item_transformed_3d.connect(_on_grid_visuals_updated_3d)
		grid_manager.overlay_added_3d.connect(_on_grid_overlay_added_3d)
		grid_manager.grid_state_restored.connect(_refresh_all_emissives)

	set_mood(_current_mood, true)


func _process(delta: float) -> void:
	_elapsed_time += delta
	_update_rain_animation(delta)
	_update_star_twinkle()


func _exit_tree() -> void:
	for player_var: Variant in _ambient_players.values():
		if player_var is AudioStreamPlayer and is_instance_valid(player_var):
			var p := player_var as AudioStreamPlayer
			p.stop()
			p.stream = null
	_ambient_players.clear()


func get_current_mood() -> int:
	return _current_mood


func get_mood_name(mood: int = -1) -> String:
	var m: int = _current_mood if mood < 0 else mood
	return str(MOOD_NAMES.get(m, "晴天午后"))


func get_mood_short_label(mood: int = -1) -> String:
	var m: int = _current_mood if mood < 0 else mood
	return str(MOOD_SHORT_LABELS.get(m, "晴天"))


func cycle_mood() -> int:
	var next_mood: int = (_current_mood + 1) % 3
	set_mood(next_mood, false)
	return next_mood


func set_mood(mood: int, instant: bool = false) -> void:
	var clamped_mood: int = clampi(mood, Mood.SUNNY_AFTERNOON, Mood.STARRY_RAIN)
	_current_mood = clamped_mood

	var preset: Dictionary = _get_mood_preset(clamped_mood)
	var dur: float = 0.0 if instant else transition_duration

	if _mood_tween != null and _mood_tween.is_valid():
		_mood_tween.kill()

	var env: Environment = world_environment.environment if world_environment != null else null
	var backdrop_mat: ShaderMaterial = null
	if backdrop_mesh != null and backdrop_mesh.material_override is ShaderMaterial:
		backdrop_mat = backdrop_mesh.material_override as ShaderMaterial

	if instant or dur <= 0.001:
		if sun_light != null:
			sun_light.light_color = preset["sun_color"] as Color
			sun_light.light_energy = float(preset["sun_energy"])
			sun_light.rotation = preset["sun_rot"] as Vector3
		if fill_light != null:
			fill_light.light_color = preset["fill_color"] as Color
			fill_light.light_energy = float(preset["fill_energy"])
		if rim_light != null:
			rim_light.light_color = preset["rim_color"] as Color
			rim_light.light_energy = float(preset["rim_energy"])
		if backdrop_mat != null:
			backdrop_mat.set_shader_parameter("color_top_left", preset["sky_tl"] as Color)
			backdrop_mat.set_shader_parameter("color_center", preset["sky_mid"] as Color)
			backdrop_mat.set_shader_parameter("color_bottom_right", preset["sky_br"] as Color)
			backdrop_mat.set_shader_parameter("cloud_tint", preset["cloud_tint"] as Color)
			backdrop_mat.set_shader_parameter("cloud_strength", float(preset["cloud_strength"]))
		if env != null:
			if _desktop_transparent_mode:
				env.background_mode = Environment.BG_CLEAR_COLOR
				env.background_color = Color(0.0, 0.0, 0.0, 0.0)
				env.fog_enabled = false
			else:
				env.background_mode = Environment.BG_COLOR
				env.background_color = preset["sky_mid"] as Color
				_apply_depth_fog(env, preset)
			env.ambient_light_color = preset["ambient_color"] as Color
			env.ambient_light_energy = float(preset["ambient_energy"])
			env.glow_intensity = float(preset["glow_intensity"])
			env.glow_bloom = float(preset["glow_bloom"])
			env.glow_hdr_threshold = float(preset["glow_threshold"])
		_apply_night_glow_factor(float(preset["night_glow"]))
		_set_rain_opacity(float(preset["rain_opacity"]))
		_apply_glass_preset(preset)
		_apply_ambient_volumes(clamped_mood, true)
	else:
		_mood_tween = create_tween()
		_mood_tween.set_parallel(true)
		_mood_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

		if sun_light != null:
			_mood_tween.tween_property(sun_light, "light_color", preset["sun_color"] as Color, dur)
			_mood_tween.tween_property(sun_light, "light_energy", float(preset["sun_energy"]), dur)
			_mood_tween.tween_property(sun_light, "rotation", preset["sun_rot"] as Vector3, dur)
		if fill_light != null:
			_mood_tween.tween_property(fill_light, "light_color", preset["fill_color"] as Color, dur)
			_mood_tween.tween_property(fill_light, "light_energy", float(preset["fill_energy"]), dur)
		if rim_light != null:
			_mood_tween.tween_property(rim_light, "light_color", preset["rim_color"] as Color, dur)
			_mood_tween.tween_property(rim_light, "light_energy", float(preset["rim_energy"]), dur)
		if backdrop_mat != null:
			var cur_tl: Color = backdrop_mat.get_shader_parameter("color_top_left") as Color
			var cur_mid: Color = backdrop_mat.get_shader_parameter("color_center") as Color
			var cur_br: Color = backdrop_mat.get_shader_parameter("color_bottom_right") as Color
			var cur_ct: Color = backdrop_mat.get_shader_parameter("cloud_tint") as Color
			var cur_cs: float = float(backdrop_mat.get_shader_parameter("cloud_strength"))
			_mood_tween.tween_method(func(c: Color) -> void: backdrop_mat.set_shader_parameter("color_top_left", c), cur_tl, preset["sky_tl"] as Color, dur)
			_mood_tween.tween_method(func(c: Color) -> void: backdrop_mat.set_shader_parameter("color_center", c), cur_mid, preset["sky_mid"] as Color, dur)
			_mood_tween.tween_method(func(c: Color) -> void: backdrop_mat.set_shader_parameter("color_bottom_right", c), cur_br, preset["sky_br"] as Color, dur)
			_mood_tween.tween_method(func(c: Color) -> void: backdrop_mat.set_shader_parameter("cloud_tint", c), cur_ct, preset["cloud_tint"] as Color, dur)
			_mood_tween.tween_method(func(v: float) -> void: backdrop_mat.set_shader_parameter("cloud_strength", v), cur_cs, float(preset["cloud_strength"]), dur)
		if env != null:
			if _desktop_transparent_mode:
				env.background_mode = Environment.BG_CLEAR_COLOR
				env.background_color = Color(0.0, 0.0, 0.0, 0.0)
				env.fog_enabled = false
			else:
				env.background_mode = Environment.BG_COLOR
				_mood_tween.tween_property(env, "background_color", preset["sky_mid"] as Color, dur)
				var target_fog_density: float = float(preset["fog_density"])
				env.fog_mode = Environment.FOG_MODE_DEPTH
				env.fog_depth_begin = float(preset["fog_depth_begin"])
				env.fog_depth_end = float(preset["fog_depth_end"])
				env.fog_depth_curve = 1.45
				if target_fog_density > 0.005:
					env.fog_enabled = true
				_mood_tween.tween_property(env, "fog_light_color", preset["fog_color"] as Color, dur)
				_mood_tween.tween_property(env, "fog_density", target_fog_density, dur)
				if target_fog_density <= 0.005:
					_mood_tween.chain().tween_callback(func() -> void:
						if is_instance_valid(world_environment) and world_environment.environment != null and _current_mood == Mood.SUNNY_AFTERNOON:
							world_environment.environment.fog_enabled = false
					)
			_mood_tween.tween_property(env, "ambient_light_color", preset["ambient_color"] as Color, dur)
			_mood_tween.tween_property(env, "ambient_light_energy", float(preset["ambient_energy"]), dur)
			_mood_tween.tween_property(env, "glow_intensity", float(preset["glow_intensity"]), dur)
			_mood_tween.tween_property(env, "glow_bloom", float(preset["glow_bloom"]), dur)
			_mood_tween.tween_property(env, "glow_hdr_threshold", float(preset["glow_threshold"]), dur)

		_mood_tween.tween_method(_apply_night_glow_factor, _night_glow_factor, float(preset["night_glow"]), dur)
		_mood_tween.tween_method(_set_rain_opacity, _rain_opacity, float(preset["rain_opacity"]), dur)
		_apply_glass_preset(preset)
		_apply_ambient_volumes(clamped_mood, false)

	print("[AtmosphereManager] Switched mood -> %s" % get_mood_name(clamped_mood))
	mood_changed.emit(clamped_mood, get_mood_name(clamped_mood))


## 摇一摇全瓶季节粒子飘落（晴天=花瓣 / 日落=落叶 / 星夜=萤火虫）
func trigger_seasonal_burst(force_kind: String = "") -> String:
	if _burst_container == null:
		return ""

	var kind: String = force_kind
	if kind.is_empty():
		match _current_mood:
			Mood.SUNNY_AFTERNOON:
				kind = "petals"
			Mood.GOLDEN_SUNSET:
				kind = "leaves"
			Mood.STARRY_RAIN:
				kind = "fireflies"
			_:
				kind = "petals"

	match kind:
		"petals":
			_spawn_falling_seasonal_particles(22, Color("#FFC8D6"), Color("#FFF2B2"), Vector3(0.11, 0.025, 0.08), false)
		"leaves":
			_spawn_falling_seasonal_particles(20, Color("#E78A4E"), Color("#D9A84E"), Vector3(0.13, 0.025, 0.09), false)
		"fireflies":
			_spawn_swirling_fireflies(20, Color("#FFE875"), Color("#BDF4FF"))
		_:
			_spawn_falling_seasonal_particles(20, Color("#FFC8D6"), Color("#FFF2B2"), Vector3(0.11, 0.025, 0.08), false)

	if feedback_manager != null:
		feedback_manager.play_sfx("bell_twinkle" if kind == "fireflies" else "chime_soft")
		feedback_manager.trigger_haptic(26)

	seasonal_burst_triggered.emit(kind)
	return kind


func get_night_glow_factor() -> float:
	return _night_glow_factor


## 桌面透明桌宠模式：隐藏天空背景板、禁用景深雾、切换透明清屏背景，保留完整瓶内昼夜光影与星夜微雨
func set_desktop_transparent_mode(enabled: bool) -> void:
	_desktop_transparent_mode = enabled
	if backdrop_mesh != null:
		backdrop_mesh.visible = not enabled
	if terrarium_jar != null:
		terrarium_jar.set_desktop_transparent_mode(enabled)
	var env: Environment = world_environment.environment if world_environment != null else null
	if env != null:
		if enabled:
			env.background_mode = Environment.BG_CLEAR_COLOR
			env.background_color = Color(0.0, 0.0, 0.0, 0.0)
			env.fog_enabled = false
		else:
			var preset: Dictionary = _get_mood_preset(_current_mood)
			env.background_mode = Environment.BG_COLOR
			env.background_color = preset["sky_mid"] as Color
			_apply_depth_fog(env, preset)


func is_desktop_transparent_mode() -> bool:
	return _desktop_transparent_mode


func _get_mood_preset(mood: int) -> Dictionary:
	match mood:
		Mood.GOLDEN_SUNSET:
			return {
				"sun_color": Color("#FF9447"),
				"sun_energy": 1.08,
				"sun_rot": Vector3(-0.44, -1.18, 0.0),
				"fill_color": Color("#8392CC"),
				"fill_energy": 0.16,
				"rim_color": Color("#FFCF8E"),
				"rim_energy": 0.38,
				"sky_tl": Color("#E49D76"),
				"sky_mid": Color("#D4908E"),
				"sky_br": Color("#6774A8"),
				"ambient_color": Color("#C29284"),
				"ambient_energy": 0.34,
				"glow_intensity": 0.58,
				"glow_bloom": 0.16,
				"glow_threshold": 0.98,
				"night_glow": 0.45,
				"rain_opacity": 0.0,
				"glass_tint": Color("#FCE6D6"),
				"glass_rim": Color("#FFE6C8"),
				"glass_edge_dark": Color("#362022"),
				"glass_rim_emission": 0.24,
				"glass_spec": 0.78,
				"fog_color": Color("#C88A86"),
				"fog_density": 0.28,
				"fog_depth_begin": 22.0,
				"fog_depth_end": 31.0,
				"cloud_tint": Color("#FFD6B8"),
				"cloud_strength": 0.44,
				"cloud_3d_tint": Color("#FFD9BE"),
				"cloud_3d_alpha": 0.85,
				"cloud_3d_emission": 0.34,
				"table_tint": Color("#CFA082"),
			}
		Mood.STARRY_RAIN:
			# 电影感冷月星夜：斜向 3/4 银蓝月光（2.4:1 明暗比）勾勒山坡与植被立体轮廓 + 统一冷蓝环境漫射 + 柔和深蓝景深雾缓冲远景边界
			return {
				"sun_color": Color("#9AC6FF"),
				"sun_energy": 0.86,
				"sun_rot": Vector3(-0.44, 0.78, 0.0),
				"fill_color": Color("#46649B"),
				"fill_energy": 0.12,
				"rim_color": Color("#9EC4FF"),
				"rim_energy": 0.30,
				"sky_tl": Color("#0D1836"),
				"sky_mid": Color("#1B305E"),
				"sky_br": Color("#101E40"),
				"ambient_color": Color("#345799"),
				"ambient_energy": 0.36,
				"glow_intensity": 0.50,
				"glow_bloom": 0.13,
				"glow_threshold": 0.98,
				"night_glow": 1.0,
				"rain_opacity": 1.0,
				"glass_tint": Color("#6F96CC"),
				"glass_rim": Color("#AFCFFF"),
				"glass_edge_dark": Color("#0B142B"),
				"glass_rim_emission": 0.22,
				"glass_spec": 0.40,
				"fog_color": Color("#182C58"),
				"fog_density": 0.78,
				"fog_depth_begin": 21.0,
				"fog_depth_end": 27.6,
				"cloud_tint": Color("#3D5C94"),
				"cloud_strength": 0.34,
				"cloud_3d_tint": Color("#425888"),
				"cloud_3d_alpha": 0.28,
				"cloud_3d_emission": 0.06,
				"table_tint": Color("#344060"),
			}
		_:
			# SUNNY_AFTERNOON（对齐参考图：梦幻柔粉紫蓝云海天空 + 温润斜阳，保留樱花/白云/蓝泉丰盈质感不过曝）
			return {
				"sun_color": Color("#FFF1DF"),
				"sun_energy": 1.10,
				"sun_rot": Vector3(-0.62, -1.04, 0.0),
				"fill_color": Color("#B8C8F2"),
				"fill_energy": 0.22,
				"rim_color": Color("#FFE6CA"),
				"rim_energy": 0.34,
				"sky_tl": Color("#99A7E0"),
				"sky_mid": Color("#E8B6CE"),
				"sky_br": Color("#FAD6C0"),
				"ambient_color": Color("#DFCCD2"),
				"ambient_energy": 0.44,
				"glow_intensity": 0.42,
				"glow_bloom": 0.12,
				"glow_threshold": 1.14,
				"night_glow": 0.0,
				"rain_opacity": 0.0,
				"glass_tint": Color("#F6F4FA"),
				"glass_rim": Color("#FFFFFF"),
				"glass_edge_dark": Color("#342A36"),
				"glass_rim_emission": 0.32,
				"glass_spec": 1.0,
				"fog_color": Color("#E8B6CE"),
				"fog_density": 0.0,
				"fog_depth_begin": 24.0,
				"fog_depth_end": 42.0,
				"cloud_tint": Color("#FFF6F2"),
				"cloud_strength": 0.56,
				"cloud_3d_tint": Color("#FFF7F4"),
				"cloud_3d_alpha": 0.86,
				"cloud_3d_emission": 0.28,
				"table_tint": Color("#E3C19F"),
			}


func _apply_depth_fog(env: Environment, preset: Dictionary) -> void:
	var density: float = float(preset.get("fog_density", 0.0))
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = preset.get("fog_color", Color("#172A54")) as Color
	env.fog_density = density
	env.fog_depth_begin = float(preset.get("fog_depth_begin", 21.0))
	env.fog_depth_end = float(preset.get("fog_depth_end", 27.6))
	env.fog_depth_curve = 1.45
	env.fog_enabled = density > 0.005


func _apply_glass_preset(preset: Dictionary) -> void:
	if terrarium_jar == null:
		return
	terrarium_jar.set_glass_atmosphere(
		preset["glass_tint"] as Color,
		preset["glass_rim"] as Color,
		float(preset["glass_rim_emission"]),
		preset["glass_edge_dark"] as Color,
		float(preset.get("glass_spec", 1.0))
	)
	terrarium_jar.set_environment_atmosphere(
		preset["cloud_3d_tint"] as Color,
		float(preset["cloud_3d_alpha"]),
		float(preset["cloud_3d_emission"]),
		preset["table_tint"] as Color
	)


func _on_grid_visuals_updated_3d(key: Vector3i, _item_id: String, _other_id: String) -> void:
	# 只刷新本次变化的格子，避免每次放置都全网格扫描材质（放置卡顿主因之一）
	_refresh_emissives_for_key(key)


func _on_grid_overlay_added_3d(key: Vector3i, _overlay_id: String) -> void:
	_refresh_emissives_for_key(key)


func _refresh_emissives_for_key(key: Vector3i) -> void:
	if grid_manager == null:
		return
	var anchor: Node3D = grid_manager.get_item_anchor_3d(key)
	if anchor == null:
		return
	for child: Node in anchor.get_children():
		if child is Node3D:
			_update_visual_emissive(child as Node3D, _night_glow_factor)


func _apply_night_glow_factor(factor: float) -> void:
	_night_glow_factor = clampf(factor, 0.0, 1.0)
	# 同步全场景粘土冷月蓝移 + 水体暗化 + 草地夜蓝 + 瀑布水流暗化，彻底统一夜景色温
	var clay_tint: Color = Color(1.0, 1.0, 1.0).lerp(Color(0.68, 0.80, 1.0), _night_glow_factor)
	var water_tint: Color = Color(1.0, 1.0, 1.0).lerp(Color(0.22, 0.32, 0.54), _night_glow_factor)
	ClayMaterialUtils.set_atmosphere_material_tint(clay_tint, water_tint)
	if grid_manager != null:
		grid_manager.set_atmosphere_night_factor(_night_glow_factor)
	if elevation_hydro_system != null:
		elevation_hydro_system.set_atmosphere_night_factor(_night_glow_factor)
	_refresh_all_emissives()


func _refresh_all_emissives() -> void:
	if grid_manager == null:
		return
	for key: Vector3i in grid_manager.get_all_keys_3d():
		var anchor: Node3D = grid_manager.get_item_anchor_3d(key)
		if anchor == null:
			continue
		for child: Node in anchor.get_children():
			if child is Node3D:
				_update_visual_emissive(child as Node3D, _night_glow_factor)


func _update_visual_emissive(visual_root: Node3D, night_factor: float) -> void:
	var root_emissive: bool = bool(visual_root.get_meta("emissive_at_night", false))
	var item_id: String = str(visual_root.get_meta("item_id", ""))
	if not root_emissive:
		return

	var day_energy: float = 0.22
	var night_energy: float = 2.15
	match item_id:
		"campfire":
			day_energy = 0.98
			night_energy = 1.24
		"lantern":
			day_energy = 0.38
			night_energy = 1.65
		"cabin":
			day_energy = 0.14
			night_energy = 1.85
		"glow_mushroom":
			day_energy = 0.16
			night_energy = 1.45
		"firefly":
			day_energy = 0.55
			night_energy = 2.05
		"star_rose":
			day_energy = 0.14
			night_energy = 1.45
		"lily_bell":
			day_energy = 0.14
			night_energy = 1.40
		"aurora_deer", "blue_butterfly":
			day_energy = 0.16
			night_energy = 1.25
		"spirit_treehouse":
			day_energy = 0.22
			night_energy = 1.72
		"underground_spring":
			day_energy = 0.14
			night_energy = 0.72
		"glow_crystal":
			day_energy = 0.10
			night_energy = 0.62
		"root_burrow", "mole", "mini_balloon", "sky_island", "star_owl":
			day_energy = 0.18
			night_energy = 1.45

	var target_energy: float = lerpf(day_energy, night_energy, night_factor)
	var restrict_to_marked: bool = _subtree_has_emissive_part(visual_root)
	_apply_emissive_recursive(visual_root, target_energy, restrict_to_marked)

	# 同步调节物件自带的局部点光源（篝火暖光、窗光、蓝蘑菇光；位于 JitterHolder 下）
	var local_light: Node = visual_root.find_child("LocalGlowLight", true, false)
	if local_light is OmniLight3D:
		var omni := local_light as OmniLight3D
		var l_day: float = float(omni.get_meta("day_energy", 0.4))
		var l_night: float = float(omni.get_meta("night_energy", 1.8))
		omni.light_energy = lerpf(l_day, l_night, night_factor)
		omni.visible = omni.light_energy > 0.03


func _apply_emissive_recursive(node: Node, energy: float, restrict_to_marked: bool) -> void:
	for ch: Node in node.get_children():
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			if not bool(mi.get_meta("is_contact_shadow", false)):
				var is_marked: bool = bool(mi.get_meta("emissive_part", false))
				var should_glow: bool = (not restrict_to_marked) or is_marked
				if should_glow:
					_apply_emissive_to_mesh_instance(mi, energy, is_marked)
		if ch.get_child_count() > 0:
			_apply_emissive_recursive(ch, energy, restrict_to_marked)


func _apply_emissive_to_mesh_instance(mi: MeshInstance3D, energy: float, is_marked: bool) -> void:
	# 兼容 1：程序占位体等直接设置了 material_override 的网格
	if mi.material_override is StandardMaterial3D:
		var mat := mi.material_override as StandardMaterial3D
		mat.emission_enabled = true
		if mi.has_meta("emissive_color"):
			mat.emission = mi.get_meta("emissive_color") as Color
		else:
			mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = energy
		return

	# 兼容 2：.glb 资产（单表面/多表面），通过 surface override 或克隆原始表面材质精准控制发光
	if mi.mesh == null:
		return
	var surf_count: int = mi.mesh.get_surface_count()
	var marked_surfaces: Array = []
	if is_marked and mi.has_meta("emissive_surfaces"):
		marked_surfaces = mi.get_meta("emissive_surfaces") as Array
	var surf_colors: Dictionary = {}
	if mi.has_meta("emissive_surface_colors"):
		surf_colors = mi.get_meta("emissive_surface_colors") as Dictionary

	for s: int in range(surf_count):
		if not marked_surfaces.is_empty() and not marked_surfaces.has(s):
			continue
		var override_mat: Material = mi.get_surface_override_material(s)
		var target_mat: StandardMaterial3D = null
		if override_mat is StandardMaterial3D:
			target_mat = override_mat as StandardMaterial3D
		else:
			var active_mat: Material = mi.get_active_material(s)
			if active_mat is StandardMaterial3D:
				target_mat = (active_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				mi.set_surface_override_material(s, target_mat)
		if target_mat == null:
			continue
		target_mat.emission_enabled = true
		if surf_colors.has(s):
			target_mat.emission = surf_colors[s] as Color
		elif mi.has_meta("emissive_color"):
			target_mat.emission = mi.get_meta("emissive_color") as Color
		elif target_mat.emission.get_luminance() <= 0.05:
			target_mat.emission = target_mat.albedo_color
		target_mat.emission_energy_multiplier = energy


func _subtree_has_emissive_part(node: Node) -> bool:
	for ch: Node in node.get_children():
		if ch is MeshInstance3D and bool(ch.get_meta("emissive_part", false)):
			return true
		if ch.get_child_count() > 0 and _subtree_has_emissive_part(ch):
			return true
	return false


func _build_weather_layers() -> void:
	var parent_3d: Node3D = grid_manager if grid_manager != null else (terrarium_jar if terrarium_jar != null else null)
	if parent_3d == null:
		return

	_burst_container = Node3D.new()
	_burst_container.name = "SeasonalBurstParticles"
	parent_3d.add_child(_burst_container)

	# 星夜微雨细雨滴（28 根超轻细长条，仅在雨夜显示）
	_rain_container = Node3D.new()
	_rain_container.name = "StarryRainDrops"
	_rain_container.visible = false
	parent_3d.add_child(_rain_container)

	var drop_mesh := CylinderMesh.new()
	drop_mesh.top_radius = 0.012
	drop_mesh.bottom_radius = 0.018
	drop_mesh.height = 0.34
	drop_mesh.radial_segments = 4
	drop_mesh.rings = 1

	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(0.76, 0.89, 1.0, 0.0)
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	for i: int in range(28):
		var inst := MeshInstance3D.new()
		inst.mesh = drop_mesh
		inst.material_override = drop_mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var angle: float = randf() * TAU
		var rad: float = randf_range(0.35, 3.85)
		inst.position = Vector3(cos(angle) * rad, randf_range(0.4, 4.7), sin(angle) * rad)
		_rain_container.add_child(inst)
		_rain_drops.append({
			"node": inst,
			"speed": randf_range(3.6, 5.4),
			"mat": drop_mat,
		})

	# 星夜顶部星屑微光点
	_star_container = Node3D.new()
	_star_container.name = "StarryMotes"
	_star_container.visible = false
	parent_3d.add_child(_star_container)

	var star_mesh := SphereMesh.new()
	star_mesh.radius = 0.042
	star_mesh.height = 0.084
	star_mesh.radial_segments = 6
	star_mesh.rings = 4

	for i: int in range(16):
		var s_mat := StandardMaterial3D.new()
		s_mat.albedo_color = Color(0.95, 0.96, 1.0, 0.0)
		s_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		s_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		s_mat.emission_enabled = true
		s_mat.emission = Color("#D8E8FF")
		s_mat.emission_energy_multiplier = 1.9

		var inst := MeshInstance3D.new()
		inst.mesh = star_mesh
		inst.material_override = s_mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var angle: float = (TAU / 16.0) * float(i) + randf_range(-0.2, 0.2)
		var rad: float = randf_range(1.2, 3.6)
		inst.position = Vector3(cos(angle) * rad, randf_range(2.6, 4.6), sin(angle) * rad)
		_star_container.add_child(inst)
		_stars.append({
			"node": inst,
			"mat": s_mat,
			"phase": randf() * TAU,
			"freq": randf_range(1.6, 3.2),
		})


func _set_rain_opacity(alpha: float) -> void:
	_rain_opacity = clampf(alpha, 0.0, 1.0)
	if _rain_container != null:
		_rain_container.visible = _rain_opacity > 0.02
	if not _rain_drops.is_empty():
		var mat := _rain_drops[0]["mat"] as StandardMaterial3D
		mat.albedo_color = Color(0.76, 0.89, 1.0, _rain_opacity * 0.52)
	if _star_container != null:
		_star_container.visible = _rain_opacity > 0.02


func _update_rain_animation(delta: float) -> void:
	if _rain_opacity <= 0.02:
		return
	for d: Dictionary in _rain_drops:
		var node := d["node"] as MeshInstance3D
		var speed: float = float(d["speed"])
		node.position.y -= speed * delta
		if node.position.y < 0.15:
			var angle: float = randf() * TAU
			var rad: float = randf_range(0.35, 3.85)
			node.position = Vector3(cos(angle) * rad, randf_range(4.1, 4.85), sin(angle) * rad)


func _update_star_twinkle() -> void:
	if _rain_opacity <= 0.02:
		return
	for s: Dictionary in _stars:
		var mat := s["mat"] as StandardMaterial3D
		var phase: float = float(s["phase"])
		var freq: float = float(s["freq"])
		var tw: float = 0.45 + 0.55 * sin(_elapsed_time * freq + phase)
		mat.albedo_color = Color(0.95, 0.96, 1.0, _rain_opacity * tw)


func _spawn_falling_seasonal_particles(
	count: int,
	color_a: Color,
	color_b: Color,
	box_size: Vector3,
	emissive: bool
) -> void:
	var mesh := BoxMesh.new()
	mesh.size = box_size

	for i: int in range(count):
		var inst := MeshInstance3D.new()
		inst.mesh = mesh
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var c: Color = color_a.lerp(color_b, randf())
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c
		mat.roughness = 0.78
		if emissive:
			mat.emission_enabled = true
			mat.emission = c
			mat.emission_energy_multiplier = 1.6
		inst.material_override = mat
		_burst_container.add_child(inst)

		var start_angle: float = randf() * TAU
		var start_r: float = randf_range(0.25, 3.5)
		var start_pos := Vector3(cos(start_angle) * start_r, randf_range(3.2, 4.7), sin(start_angle) * start_r)
		var mid_pos := start_pos + Vector3(randf_range(-0.9, 0.9), -randf_range(1.4, 2.1), randf_range(-0.9, 0.9))
		var end_pos := Vector3(
			clampf(mid_pos.x + randf_range(-0.7, 0.7), -3.9, 3.9),
			randf_range(0.12, 0.36),
			clampf(mid_pos.z + randf_range(-0.7, 0.7), -3.9, 3.9)
		)

		inst.position = start_pos
		inst.rotation_degrees = Vector3(randf_range(0, 360), randf_range(0, 360), randf_range(0, 360))
		inst.scale = Vector3(0.05, 0.05, 0.05)

		var delay: float = randf_range(0.0, 0.45)
		var fall_dur: float = randf_range(1.6, 2.5)
		var tw := inst.create_tween()
		# 保持默认串行，确保错峰延迟真正生效，同阶段动画显式 parallel()
		tw.tween_interval(delay)
		tw.tween_property(inst, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(inst, "position", mid_pos, fall_dur * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_property(inst, "rotation_degrees", inst.rotation_degrees + Vector3(180, 240, 140), fall_dur * 0.5)
		tw.tween_property(inst, "position", end_pos, fall_dur * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(inst, "rotation_degrees", inst.rotation_degrees + Vector3(340, 420, 260), fall_dur * 0.5)
		tw.tween_property(inst, "scale", Vector3(0.01, 0.01, 0.01), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(inst.queue_free)


func _spawn_swirling_fireflies(count: int, color_a: Color, color_b: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.052
	mesh.height = 0.104
	mesh.radial_segments = 6
	mesh.rings = 4

	for i: int in range(count):
		var inst := MeshInstance3D.new()
		inst.mesh = mesh
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var c: Color = color_a.lerp(color_b, randf())
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled = true
		mat.emission = c
		mat.emission_energy_multiplier = 2.4
		inst.material_override = mat
		_burst_container.add_child(inst)

		var a0: float = randf() * TAU
		var r0: float = randf_range(0.4, 3.6)
		var p0 := Vector3(cos(a0) * r0, randf_range(0.35, 1.4), sin(a0) * r0)
		var p1 := Vector3(cos(a0 + 0.9) * r0 * 0.85, randf_range(1.6, 3.1), sin(a0 + 0.9) * r0 * 0.85)
		var p2 := Vector3(cos(a0 + 1.8) * r0 * 0.65, randf_range(2.6, 4.3), sin(a0 + 1.8) * r0 * 0.65)

		inst.position = p0
		inst.scale = Vector3(0.05, 0.05, 0.05)

		var delay: float = randf_range(0.0, 0.40)
		var dur: float = randf_range(1.8, 2.7)
		var tw := inst.create_tween()
		# 保持默认串行，确保错峰延迟与两段盘旋动画按序衔接
		tw.tween_interval(delay)
		tw.tween_property(inst, "scale", Vector3.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(inst, "position", p1, dur * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(inst, "position", p2, dur * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_property(inst, "scale", Vector3(0.01, 0.01, 0.01), dur * 0.45).set_delay(dur * 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(inst.queue_free)


## 程序化循环环境白噪音（晴天轻风 / 日落暖风 / 雨夜细雨）
func _init_ambient_audio() -> void:
	if not ambient_enabled or AudioCompatGuard.safe_mode:
		return

	var configs: Dictionary = {
		Mood.SUNNY_AFTERNOON: _generate_ambient_loop(0.06, 0.0, 261.63, 0.018),
		Mood.GOLDEN_SUNSET: _generate_ambient_loop(0.08, 0.0, 220.0, 0.022),
		Mood.STARRY_RAIN: _generate_ambient_loop(0.16, 0.28, 174.61, 0.014),
	}

	for mood_key: Variant in configs.keys():
		var m: int = int(mood_key)
		var player := AudioStreamPlayer.new()
		player.name = "AmbientPlayer_%d" % m
		player.stream = configs[mood_key] as AudioStream
		player.volume_db = -60.0
		add_child(player)
		player.play()
		_ambient_players[m] = player


func _apply_ambient_volumes(active_mood: int, instant: bool) -> void:
	if not ambient_enabled:
		return
	for mood_key: Variant in _ambient_players.keys():
		var m: int = int(mood_key)
		var player: AudioStreamPlayer = _ambient_players[m] as AudioStreamPlayer
		var target_db: float = ambient_volume_db if m == active_mood else -60.0
		if instant:
			player.volume_db = target_db
		elif _mood_tween != null and _mood_tween.is_valid():
			_mood_tween.tween_property(player, "volume_db", target_db, transition_duration)


func _generate_ambient_loop(
	breeze_gain: float,
	rain_gain: float,
	drone_freq: float,
	drone_gain: float
) -> AudioStreamWAV:
	var duration_sec: float = 2.4
	var sample_count: int = int(float(SAMPLE_RATE) * duration_sec)
	var fade_samples: int = 480
	var total_gen: int = sample_count + fade_samples
	var raw := PackedFloat32Array()
	raw.resize(total_gen)

	# 将泛音频率对齐到循环时长的整数周期，确保基波与五度泛音首尾严格同相
	var exact_drone_freq: float = maxf(2.0, round(drone_freq * duration_sec * 0.5) * 2.0) / duration_sec

	var rng := RandomNumberGenerator.new()
	rng.seed = int(drone_freq * 100.0) + int(rain_gain * 1000.0)
	var lp_state: float = 0.0
	var lp_rain: float = 0.0

	for i: int in range(total_gen):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n: float = rng.randf_range(-1.0, 1.0)
		# 低通柔和风声
		lp_state = lp_state * 0.94 + n * 0.06
		var breeze: float = lp_state * breeze_gain * (0.75 + 0.25 * sin(TAU * t / duration_sec))

		# 细雨沙沙声
		var rain: float = 0.0
		if rain_gain > 0.0:
			lp_rain = lp_rain * 0.72 + n * 0.28
			rain = lp_rain * rain_gain * 0.45

		# 极微弱的治愈泛音底床
		var drone: float = (sin(TAU * exact_drone_freq * t) * 0.6 + sin(TAU * exact_drone_freq * 1.5 * t) * 0.4) * drone_gain
		raw[i] = clampf(breeze + rain + drone, -0.85, 0.85)

	# 标准 Overlap-Add 无缝循环交叉淡化：
	# 将超出 sample_count 的余尾 [sample_count..sample_count+fade-1] 平滑淡出并叠入开头 [0..fade-1]
	# 使循环回绕点 raw[sample_count - 1] -> out[0] (= raw[sample_count]) 零跳变连续
	var buf := PackedFloat32Array()
	buf.resize(sample_count)
	for i: int in range(sample_count):
		buf[i] = raw[i]
	for i: int in range(fade_samples):
		var k: float = float(i) / float(fade_samples)
		var smooth_k: float = 0.5 - 0.5 * cos(PI * k)
		buf[i] = lerpf(raw[sample_count + i], raw[i], smooth_k)

	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	for i: int in range(sample_count):
		var pcm: int = clampi(int(buf[i] * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = sample_count
	wav.data = bytes
	return wav
