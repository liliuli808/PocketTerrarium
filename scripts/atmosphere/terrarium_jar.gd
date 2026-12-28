class_name TerrariumJar
extends Node3D

## 敞口厚玻璃圆润生态瓶（Fresnel + 厚壁折射暗边 Shader）、天然胡桃木厚圆盘底座、双层落地柔影与瓶内漂浮金色微尘
## - 纯视觉容器，无物理碰撞体，不遮挡 RaycastSelector 射线选格
## - 支持渐进扩圈平滑放大（19 -> 37 -> 61 格）、纵向三层拔高适配（地下/云端）与封瓶软木塞动画

const GLASS_SHADER_PATH: String = "res://assets/materials/glass_fresnel.gdshader"
const TABLETOP_SHADER_PATH: String = "res://assets/materials/studio_tabletop.gdshader"
const GLASS_SEAT_Y: float = -0.40

@export var radial_segments: int = 32
@export var soil_bed_color: Color = Color("#6B472D")

var _glass_material: ShaderMaterial = null
var _glass_mesh_instance: MeshInstance3D = null
var _base_group: Node3D = null
var _tabletop_pivot: Node3D = null
var _tabletop_node: MeshInstance3D = null
var _tabletop_mat: StandardMaterial3D = null
var _tabletop_shader_mat: ShaderMaterial = null
var _sky_clouds_group: Node3D = null
var _sky_clouds_mm: MultiMeshInstance3D = null
var _sky_cloud_mat: StandardMaterial3D = null
var _sky_clouds: Array[Dictionary] = []
var _dust_container: Node3D = null
var _dust_mm: MultiMeshInstance3D = null
var _cork_node: Node3D = null
var _dust_motes: Array[Dictionary] = []
var _dust_time: float = 0.0

var _expansion_scale_xz: float = 1.0
var _underground_visible: bool = false
var _sky_visible: bool = false
var _current_bottle_mesh_id: String = "grand_jar"
var _shaped_accent_group: Node3D = null
var _scale_tween: Tween = null
var _cork_tween: Tween = null
var _desktop_transparent_mode: bool = false
var _last_cloud_alpha: float = 0.86
var _pedestal_shadow_node: MeshInstance3D = null
var _pedestal_shadow_mat: StandardMaterial3D = null


func _ready() -> void:
	_build_wooden_base()
	_build_studio_tabletop()
	_build_sky_clouds()
	_build_glass_shell()
	_build_cork_stopper()
	_build_ambient_dust()
	_apply_jar_dimensions(false)


func _process(delta: float) -> void:
	_dust_time += delta
	if _dust_mm != null and _dust_mm.multimesh != null:
		var mm: MultiMesh = _dust_mm.multimesh
		for i: int in range(_dust_motes.size()):
			var m: Dictionary = _dust_motes[i]
			var base_pos: Vector3 = m["base_pos"] as Vector3
			var phase: float = float(m["phase"])
			var speed: float = float(m["speed"])
			var t: float = _dust_time * speed + phase
			var pos: Vector3 = base_pos + Vector3(
				sin(t * 0.7) * 0.14,
				sin(t * 1.15) * 0.18,
				cos(t * 0.65) * 0.14
			)
			var pulse: float = 0.65 + 0.35 * sin(t * 2.1)
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * pulse), pos))

	# 让广角原木桌面与远景白云柔和跟随相机水平朝向（桌面木纹在世界空间采样，360° 旋转零穿帮且永不断层）
	var vp: Viewport = get_viewport()
	if vp != null:
		var cam: Camera3D = vp.get_camera_3d()
		if cam != null:
			var cam_xz := Vector2(cam.global_position.x, cam.global_position.z)
			if cam_xz.length_squared() > 0.01:
				var cam_yaw: float = atan2(cam_xz.x, cam_xz.y)
				if _tabletop_pivot != null:
					_tabletop_pivot.rotation.y = cam_yaw
				if _sky_clouds_group != null:
					_sky_clouds_group.rotation.y = cam_yaw

	if _sky_clouds_mm != null and _sky_clouds_mm.multimesh != null and _sky_clouds_group != null and _sky_clouds_group.visible:
		var cmm: MultiMesh = _sky_clouds_mm.multimesh
		var idx: int = 0
		var y_lift: float = (_expansion_scale_xz - 1.0) * 3.2
		for cl: Dictionary in _sky_clouds:
			var bp: Vector3 = cl["base_pos"] as Vector3
			var sc: float = float(cl["scale"])
			var ph: float = float(cl["phase"])
			var drift := Vector3(sin(_dust_time * 0.22 + ph) * 0.55, sin(_dust_time * 0.35 + ph) * 0.18 + y_lift, 0.0)
			var center: Vector3 = bp + drift
			for p_off: Array in cl["puffs"] as Array:
				var lo: Vector3 = (p_off[0] as Vector3) * sc
				var ls: Vector3 = (p_off[1] as Vector3) * sc
				cmm.set_instance_transform(idx, Transform3D(Basis.from_scale(ls), center + lo))
				idx += 1


## 供 AtmosphereManager 平滑更新玻璃边缘反光色、高光强度与通透度
func set_glass_atmosphere(
	tint: Color,
	rim: Color,
	rim_emission: float,
	edge_dark: Color = Color(0.30, 0.28, 0.32, 1.0),
	spec_strength: float = 1.0
) -> void:
	if _glass_material == null:
		return
	_glass_material.set_shader_parameter("tint_color", tint)
	_glass_material.set_shader_parameter("rim_color", rim)
	_glass_material.set_shader_parameter("edge_dark_color", edge_dark)
	_glass_material.set_shader_parameter("rim_emission_strength", rim_emission)
	_glass_material.set_shader_parameter("spec_strength", spec_strength)


## 供 AtmosphereManager 同步远景 3D 蓬松云朵与原木桌面的昼夜色温
func set_environment_atmosphere(cloud_tint: Color, cloud_alpha: float, _cloud_emission: float, table_tint: Color) -> void:
	_last_cloud_alpha = cloud_alpha
	if _sky_clouds_group != null:
		# 星夜模式或桌面透明挂件模式隐藏 3D 蓬松白云，避免半透明重叠圆痕或遮挡桌面
		_sky_clouds_group.visible = (not _desktop_transparent_mode) and (cloud_alpha >= 0.50)
	if _sky_cloud_mat != null:
		_sky_cloud_mat.albedo_color = Color(cloud_tint.r, cloud_tint.g, cloud_tint.b, 1.0)
	if _tabletop_mat != null:
		_tabletop_mat.albedo_color = table_tint
	if _tabletop_shader_mat != null:
		_tabletop_shader_mat.set_shader_parameter("table_tint", table_tint)


## 桌面常驻透明玻璃瓶模式：隐藏广角原木桌面与远景 3D 白云，仅保留胡桃木圆盘底座、柔和落地投影与玻璃生态瓶本体
func set_desktop_transparent_mode(enabled: bool) -> void:
	_desktop_transparent_mode = enabled
	if _tabletop_pivot != null:
		_tabletop_pivot.visible = not enabled
	if _sky_clouds_group != null:
		_sky_clouds_group.visible = (not enabled) and (_last_cloud_alpha >= 0.50)
	if _glass_material != null:
		_glass_material.set_shader_parameter("desktop_transparent_mode", 1.0 if enabled else 0.0)
	if _pedestal_shadow_mat != null:
		_pedestal_shadow_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.52 if enabled else 0.92)
	if _pedestal_shadow_node != null:
		var r: float = 6.2 if enabled else 7.35
		_pedestal_shadow_node.scale = Vector3(r, 1.0, r)


func is_desktop_transparent_mode() -> bool:
	return _desktop_transparent_mode


## 扩圈时平滑放大瓶身与木底座（保持瓶底玻璃唇精确嵌合木座卡槽，绝不穿模）
func set_expansion_scale(scale_xz: float, animate: bool = true) -> void:
	_expansion_scale_xz = clampf(scale_xz, 0.85, 2.1)
	_apply_jar_dimensions(animate)


func get_expansion_scale() -> float:
	return _expansion_scale_xz


func get_current_bottle_mesh_id() -> String:
	return _current_bottle_mesh_id


## 切换玻璃容器造型（grand_jar / lightbulb / teacup / potion_flask）
func set_bottle_mesh(bottle_id: String) -> void:
	var norm_id: String = "grand_jar" if (bottle_id.is_empty() or bottle_id == "round_jar") else bottle_id
	if _current_bottle_mesh_id == norm_id and _glass_mesh_instance != null:
		return
	_current_bottle_mesh_id = norm_id

	if _shaped_accent_group != null and is_instance_valid(_shaped_accent_group):
		_shaped_accent_group.queue_free()
		_shaped_accent_group = null

	var profile: Array[Vector2] = _get_profile_for_bottle(norm_id)
	if _glass_mesh_instance != null:
		_glass_mesh_instance.mesh = _create_lathe_mesh(profile, radial_segments)

	# 为异形瓶补充标志性外饰（茶杯玻璃弯把 / 灯泡黄铜螺口 / 药水瓶瓶颈木环）
	if norm_id == "teacup":
		_build_teacup_handle()
	elif norm_id == "lightbulb":
		_build_lightbulb_brass_cap()
	elif norm_id == "potion_flask":
		_build_potion_neck_ring()

	_apply_jar_dimensions(false)


func _get_profile_for_bottle(bottle_id: String) -> Array[Vector2]:
	match bottle_id:
		"lightbulb":
			# 复古旧灯泡轮廓：饱满上圆球 + 收窄灯头颈部
			return [
				Vector2(3.90, -0.40),
				Vector2(4.48, 0.25),
				Vector2(4.76, 1.25),
				Vector2(4.65, 2.35),
				Vector2(4.15, 3.35),
				Vector2(3.25, 4.20),
				Vector2(2.35, 4.95),
				Vector2(1.88, 5.55),
				Vector2(1.78, 6.05),
				Vector2(1.85, 6.22),
				Vector2(1.65, 6.24),
				Vector2(1.58, 5.85),
			]
		"teacup":
			# 午后宽口透明玻璃茶杯（敞口大杯身 + 圆润杯沿）
			return [
				Vector2(4.10, -0.40),
				Vector2(4.55, 0.15),
				Vector2(5.15, 1.00),
				Vector2(5.55, 2.05),
				Vector2(5.72, 3.05),
				Vector2(5.82, 3.65),
				Vector2(5.90, 3.82),
				Vector2(5.80, 3.92),
				Vector2(5.64, 3.88),
				Vector2(5.56, 3.60),
			]
		"potion_flask":
			# 双室魔法药水瓶：宽肚平底 + 细长颈口 + 厚外翻唇
			return [
				Vector2(4.35, -0.40),
				Vector2(4.92, 0.20),
				Vector2(5.20, 1.15),
				Vector2(4.95, 2.15),
				Vector2(4.10, 3.05),
				Vector2(2.55, 3.85),
				Vector2(1.58, 4.55),
				Vector2(1.48, 5.45),
				Vector2(1.72, 5.95),
				Vector2(1.92, 6.18),
				Vector2(1.82, 6.32),
				Vector2(1.56, 6.30),
				Vector2(1.38, 6.05),
				Vector2(1.36, 5.55),
			]
		_:
			# 成长大生态瓶：饱满直筒宽口圆肩 + 经典三道玻璃螺纹颈口 Mason Diorama 玻璃罐（全面对齐参考图！）
			return [
				Vector2(4.56, -0.40),
				Vector2(4.78, -0.05),
				Vector2(4.86, 0.65),
				Vector2(4.88, 1.95),
				Vector2(4.88, 3.45),
				Vector2(4.82, 4.75),
				Vector2(4.58, 5.65),
				Vector2(4.06, 6.28),
				Vector2(3.38, 6.68),
				Vector2(2.96, 6.92),
				# 经典 Mason 罐瓶颈三道圆润螺旋玻璃凸棱
				Vector2(2.88, 7.06),
				Vector2(3.04, 7.14),
				Vector2(2.92, 7.22),
				Vector2(3.08, 7.30),
				Vector2(2.96, 7.38),
				Vector2(3.16, 7.48),
				Vector2(3.22, 7.58),
				Vector2(3.12, 7.68),
				Vector2(2.92, 7.72),
				Vector2(2.74, 7.64),
				Vector2(2.68, 7.46),
				Vector2(2.68, 7.12),
			]


func _build_teacup_handle() -> void:
	_shaped_accent_group = Node3D.new()
	_shaped_accent_group.name = "TeacupHandle"
	add_child(_shaped_accent_group)
	var handle := TorusMesh.new()
	handle.inner_radius = 0.85
	handle.outer_radius = 1.25
	handle.rings = 24
	handle.ring_segments = 10
	var inst := _add_mesh(_shaped_accent_group, "GlassHandle", handle, Vector3(5.85, 2.05, 0.0), _glass_material, Vector3(0.85, 1.15, 0.35))
	inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_lightbulb_brass_cap() -> void:
	_shaped_accent_group = Node3D.new()
	_shaped_accent_group.name = "LightbulbBrassCap"
	add_child(_shaped_accent_group)
	var brass_mat := _make_mat(Color("#D4A95B"), 0.36, 0.65)
	var cap := CylinderMesh.new()
	cap.top_radius = 1.65
	cap.bottom_radius = 1.88
	cap.height = 0.72
	cap.radial_segments = 24
	_add_mesh(_shaped_accent_group, "BrassScrew", cap, Vector3(0.0, 6.28, 0.0), brass_mat)


func _build_potion_neck_ring() -> void:
	_shaped_accent_group = Node3D.new()
	_shaped_accent_group.name = "PotionNeckRing"
	add_child(_shaped_accent_group)
	var rope_mat := _make_mat(Color("#C28F5E"), 0.86)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.46
	ring.outer_radius = 1.72
	ring.rings = 24
	ring.ring_segments = 8
	_add_mesh(_shaped_accent_group, "RopeCollar", ring, Vector3(0.0, 4.95, 0.0), rope_mat, Vector3(1.0, 0.65, 1.0))


## 纵向三层解锁时平滑拔高穹顶/下移木座以容纳地下剖面与云端树冠
func set_vertical_layers_visible(show_underground: bool, show_sky: bool, animate: bool = true) -> void:
	_underground_visible = show_underground
	_sky_visible = show_sky
	_apply_jar_dimensions(animate)


## 封瓶珍藏仪式：软木塞从上方 Q 弹落入瓶口
func play_cork_seal_animation() -> void:
	if _cork_node == null:
		return
	if _cork_tween != null and _cork_tween.is_valid():
		_cork_tween.kill()

	var glass_sy: float = _compute_glass_scale_y()
	var seat_y: float = _compute_glass_seat_y()
	var mouth_local_y: float = 7.52 if _current_bottle_mesh_id == "grand_jar" else 6.18
	var mouth_world_y: float = seat_y + (mouth_local_y - GLASS_SEAT_Y) * glass_sy
	_cork_node.visible = true
	var cork_scale_xz: float = _expansion_scale_xz * (1.35 if _current_bottle_mesh_id == "grand_jar" else 0.85)
	_cork_node.scale = Vector3(cork_scale_xz, 1.0, cork_scale_xz)
	_cork_node.position = Vector3(0.0, mouth_world_y + 2.4, 0.0)

	_cork_tween = create_tween()
	_cork_tween.tween_property(_cork_node, "position:y", mouth_world_y, 0.45)\
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func reset_cork() -> void:
	if _cork_tween != null and _cork_tween.is_valid():
		_cork_tween.kill()
	if _cork_node != null:
		_cork_node.visible = false


func _compute_glass_scale_y() -> float:
	# 横向扩圈时适度拔高瓶身，纵向解锁三层时柔和微调高度，让生态景观填满瓶身 80% 黄金比例
	var base_sy: float = 1.0 + (_expansion_scale_xz - 1.0) * 0.42
	if _sky_visible:
		base_sy *= 1.08
	if _underground_visible:
		base_sy += 0.16
	return base_sy


func _compute_glass_seat_y() -> float:
	return -2.38 if _underground_visible else GLASS_SEAT_Y


func _apply_jar_dimensions(animate: bool) -> void:
	var sxz: float = _expansion_scale_xz
	var sy: float = _compute_glass_scale_y()
	var seat_y: float = _compute_glass_seat_y()

	var base_target_pos := Vector3(0.0, seat_y - GLASS_SEAT_Y, 0.0)
	var base_target_scale := Vector3(sxz, 1.0, sxz)

	# 保证旋转轮廓底缘 y = GLASS_SEAT_Y 变换后始终精确落在 seat_y 处
	var glass_target_pos := Vector3(0.0, seat_y - GLASS_SEAT_Y * sy, 0.0)
	var glass_target_scale := Vector3(sxz, sy, sxz)

	var dust_target_scale := Vector3(sxz, maxf(1.0, sy * 0.92), sxz)

	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()

	var table_target_y: float = seat_y - GLASS_SEAT_Y - 1.50
	var table_target_z: float = 38.0 - 7.6 * sxz

	if not animate:
		if _base_group != null:
			_base_group.position = base_target_pos
			_base_group.scale = base_target_scale
		if _tabletop_pivot != null:
			_tabletop_pivot.position.y = table_target_y
		if _tabletop_node != null:
			_tabletop_node.position.z = table_target_z
		if _glass_mesh_instance != null:
			_glass_mesh_instance.position = glass_target_pos
			_glass_mesh_instance.scale = glass_target_scale
		if _dust_container != null:
			_dust_container.scale = dust_target_scale
		return

	_scale_tween = create_tween()
	_scale_tween.set_parallel(true)
	_scale_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _base_group != null:
		_scale_tween.tween_property(_base_group, "position", base_target_pos, 0.58)
		_scale_tween.tween_property(_base_group, "scale", base_target_scale, 0.58)
	if _tabletop_pivot != null:
		_scale_tween.tween_property(_tabletop_pivot, "position:y", table_target_y, 0.58)
	if _tabletop_node != null:
		_scale_tween.tween_property(_tabletop_node, "position:z", table_target_z, 0.58)
	if _glass_mesh_instance != null:
		_scale_tween.tween_property(_glass_mesh_instance, "position", glass_target_pos, 0.58)
		_scale_tween.tween_property(_glass_mesh_instance, "scale", glass_target_scale, 0.58)
	if _dust_container != null:
		_scale_tween.tween_property(_dust_container, "scale", dust_target_scale, 0.58)


func _build_wooden_base() -> void:
	_base_group = Node3D.new()
	_base_group.name = "WoodenBase"
	add_child(_base_group)

	var wood_mat := _make_mat(Color("#E8DDD1"), 0.56)
	wood_mat.albedo_texture = ClayMaterialUtils.get_wood_albedo_texture()
	wood_mat.uv1_triplanar = true
	wood_mat.uv1_scale = Vector3(0.28, 0.78, 0.28)
	wood_mat.normal_enabled = true
	wood_mat.normal_texture = ClayMaterialUtils.get_wood_normal_texture()
	wood_mat.normal_scale = 0.42
	wood_mat.rim_enabled = true
	wood_mat.rim = 0.12
	wood_mat.rim_tint = 0.35

	var wood_dark_mat := wood_mat.duplicate() as StandardMaterial3D
	wood_dark_mat.albedo_color = Color("#A89280")
	wood_dark_mat.roughness = 0.68

	var bed_mat := _make_mat(soil_bed_color, 0.90)

	# 内部深暖沙土托盘底（紧贴地表生态砖下沿 y = -0.44，与岛屿无缝融合）
	var bed_mesh := CylinderMesh.new()
	bed_mesh.top_radius = 4.58
	bed_mesh.bottom_radius = 4.44
	bed_mesh.height = 0.28
	bed_mesh.radial_segments = radial_segments
	bed_mesh.rings = 1
	_add_mesh(_base_group, "InnerBed", bed_mesh, Vector3(0.0, -0.50, 0.0), bed_mat)

	# 玻璃瓶底嵌入卡槽暗环（营造真实厚玻璃压进木座的接触暗部）
	var groove_mat := _make_mat(Color("#362014"), 0.88)
	var groove_mesh := TorusMesh.new()
	groove_mesh.inner_radius = 4.44
	groove_mesh.outer_radius = 4.78
	groove_mesh.rings = radial_segments
	groove_mesh.ring_segments = 8
	_add_mesh(_base_group, "GlassSeatGroove", groove_mesh, Vector3(0.0, -0.42, 0.0), groove_mat, Vector3(1.0, 0.36, 1.0))

	# 厚实圆润的天然胡桃木盘上倒角环
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 4.62
	rim_mesh.outer_radius = 5.18
	rim_mesh.rings = radial_segments
	rim_mesh.ring_segments = 12
	_add_mesh(_base_group, "WoodRim", rim_mesh, Vector3(0.0, -0.48, 0.0), wood_mat, Vector3(1.0, 0.64, 1.0))

	# 主圆形厚木盘主体
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 5.14
	body_mesh.bottom_radius = 4.98
	body_mesh.height = 0.58
	body_mesh.radial_segments = radial_segments
	body_mesh.rings = 1
	_add_mesh(_base_group, "WoodBody", body_mesh, Vector3(0.0, -0.80, 0.0), wood_mat)

	# 下沿深胡桃木圆润收底环
	var foot_mesh := CylinderMesh.new()
	foot_mesh.top_radius = 4.90
	foot_mesh.bottom_radius = 4.54
	foot_mesh.height = 0.22
	foot_mesh.radial_segments = radial_segments
	foot_mesh.rings = 1
	_add_mesh(_base_group, "WoodFoot", foot_mesh, Vector3(0.0, -1.16, 0.0), wood_dark_mat)

	# 摄影棚台面浓郁柔和落地投影
	var drop_shadow: MeshInstance3D = ClayMaterialUtils.create_pedestal_drop_shadow(7.35, 0.92, Vector3(0.28, -1.28, -0.18))
	_pedestal_shadow_node = drop_shadow
	if drop_shadow.material_override is StandardMaterial3D:
		_pedestal_shadow_mat = drop_shadow.material_override as StandardMaterial3D
	_base_group.add_child(drop_shadow)


## 阳光窗台广角暖原木桌面（世界坐标木纹 Shader + 跟随视角方向，彻底适配 20:9/21:9 全面屏与 61 格大瓶零断层）
func _build_studio_tabletop() -> void:
	_tabletop_pivot = Node3D.new()
	_tabletop_pivot.name = "WarmWoodTabletopPivot"
	_tabletop_pivot.position = Vector3(0.0, -1.50, 0.0)
	add_child(_tabletop_pivot)

	var mat_override: Material = null
	var sh_res: Resource = load(TABLETOP_SHADER_PATH)
	if sh_res is Shader:
		_tabletop_shader_mat = ShaderMaterial.new()
		_tabletop_shader_mat.shader = sh_res as Shader
		_tabletop_shader_mat.set_shader_parameter("wood_albedo", ClayMaterialUtils.get_wood_albedo_texture())
		_tabletop_shader_mat.set_shader_parameter("table_tint", Color("#E3C19F"))
		mat_override = _tabletop_shader_mat
	else:
		var table_mat := _make_mat(Color("#E3C19F"), 0.68)
		table_mat.albedo_texture = ClayMaterialUtils.get_wood_albedo_texture()
		table_mat.uv1_scale = Vector3(6.0, 5.0, 1.0)
		_tabletop_mat = table_mat
		mat_override = table_mat

	var slab := BoxMesh.new()
	slab.size = Vector3(140.0, 0.44, 76.0)

	_tabletop_node = MeshInstance3D.new()
	_tabletop_node.name = "WarmWoodTabletop"
	_tabletop_node.mesh = slab
	_tabletop_node.position = Vector3(0.0, 0.0, 30.4)
	_tabletop_node.material_override = mat_override
	_tabletop_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tabletop_pivot.add_child(_tabletop_node)


## 远景柔和蓬松 3D 云朵（悬浮于玻璃瓶口上方天际，跟随视角朝向避免转瓶时云朵挡在镜头前）
func _build_sky_clouds() -> void:
	_sky_clouds_group = Node3D.new()
	_sky_clouds_group.name = "BackdropFluffyClouds"
	add_child(_sky_clouds_group)

	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(1.0, 0.97, 0.965, 1.0)
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sky_cloud_mat = cloud_mat

	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 1.0
	puff_mesh.height = 1.55
	puff_mesh.radial_segments = 12
	puff_mesh.rings = 6

	var cloud_spots: Array[Dictionary] = [
		{"pos": Vector3(-8.8, 12.6, -24.0), "scale": 1.25, "phase": 0.4},
		{"pos": Vector3(9.4, 11.4, -25.5), "scale": 1.18, "phase": 2.1},
		{"pos": Vector3(-11.2, 8.8, -28.0), "scale": 0.96, "phase": 3.7},
		{"pos": Vector3(11.0, 8.2, -27.5), "scale": 0.90, "phase": 5.0},
	]
	var puff_layout: Array = [
		[Vector3(0.0, 0.30, 0.0), Vector3(1.18, 0.78, 0.65)],
		[Vector3(-1.05, -0.02, 0.05), Vector3(0.88, 0.62, 0.58)],
		[Vector3(1.05, 0.0, -0.04), Vector3(0.92, 0.64, 0.58)],
		[Vector3(-0.48, 0.16, 0.10), Vector3(0.84, 0.66, 0.55)],
		[Vector3(0.52, 0.14, 0.08), Vector3(0.82, 0.64, 0.55)],
	]

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = puff_mesh
	mm.instance_count = cloud_spots.size() * puff_layout.size()

	_sky_clouds_mm = MultiMeshInstance3D.new()
	_sky_clouds_mm.name = "SkyCloudsMultiMesh"
	_sky_clouds_mm.multimesh = mm
	_sky_clouds_mm.material_override = cloud_mat
	_sky_clouds_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky_clouds_group.add_child(_sky_clouds_mm)

	var idx: int = 0
	for cs: Dictionary in cloud_spots:
		var bp: Vector3 = cs["pos"] as Vector3
		var sc: float = float(cs["scale"])
		_sky_clouds.append({"base_pos": bp, "scale": sc, "phase": float(cs["phase"]), "puffs": puff_layout})
		for p_off: Array in puff_layout:
			var lo: Vector3 = (p_off[0] as Vector3) * sc
			var ls: Vector3 = (p_off[1] as Vector3) * sc
			mm.set_instance_transform(idx, Transform3D(Basis.from_scale(ls), bp + lo))
			idx += 1


func _build_glass_shell() -> void:
	var profile: Array[Vector2] = _get_profile_for_bottle(_current_bottle_mesh_id)

	var glass_mesh: ArrayMesh = _create_lathe_mesh(profile, radial_segments)

	_glass_material = ShaderMaterial.new()
	var shader_res: Resource = load(GLASS_SHADER_PATH)
	if shader_res is Shader:
		_glass_material.shader = shader_res as Shader
	else:
		push_warning("[TerrariumJar] Failed to load glass shader: %s" % GLASS_SHADER_PATH)

	_glass_mesh_instance = MeshInstance3D.new()
	_glass_mesh_instance.name = "GlassDome"
	_glass_mesh_instance.mesh = glass_mesh
	_glass_mesh_instance.material_override = _glass_material
	_glass_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glass_mesh_instance)


func _build_cork_stopper() -> void:
	_cork_node = Node3D.new()
	_cork_node.name = "CorkStopper"
	_cork_node.visible = false
	add_child(_cork_node)

	var cork_mat := _make_mat(Color("#C99E6F"), 0.88)
	ClayMaterialUtils.apply_clay_finish(cork_mat, 0.36, 0.08)

	var cork_mesh := CylinderMesh.new()
	cork_mesh.top_radius = 1.96
	cork_mesh.bottom_radius = 1.72
	cork_mesh.height = 0.88
	cork_mesh.radial_segments = 24
	cork_mesh.rings = 1
	_add_mesh(_cork_node, "CorkBody", cork_mesh, Vector3(0.0, 0.14, 0.0), cork_mat)

	var top_rim := TorusMesh.new()
	top_rim.inner_radius = 1.66
	top_rim.outer_radius = 2.02
	top_rim.rings = 24
	top_rim.ring_segments = 8
	_add_mesh(_cork_node, "CorkRim", top_rim, Vector3(0.0, 0.52, 0.0), cork_mat, Vector3(1.0, 0.55, 1.0))


## 瓶内常驻飘浮金色暖微尘（合并为 1 个 GPU Instanced MultiMesh = 1 Draw Call！）
func _build_ambient_dust() -> void:
	_dust_container = Node3D.new()
	_dust_container.name = "AmbientGoldenDust"
	add_child(_dust_container)

	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = 0.036
	dot_mesh.height = 0.072
	dot_mesh.radial_segments = 6
	dot_mesh.rings = 4

	var dot_mat := StandardMaterial3D.new()
	dot_mat.albedo_color = Color("#FFF3B8")
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_mat.emission_enabled = true
	dot_mat.emission = Color("#FFE89C")
	dot_mat.emission_energy_multiplier = 1.85

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dot_mesh
	mm.instance_count = 20

	_dust_mm = MultiMeshInstance3D.new()
	_dust_mm.name = "DustMultiMesh"
	_dust_mm.multimesh = mm
	_dust_mm.material_override = dot_mat
	_dust_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust_container.add_child(_dust_mm)

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261223
	for i: int in range(20):
		var a: float = rng.randf() * TAU
		var r: float = rng.randf_range(0.5, 3.6)
		var y: float = rng.randf_range(1.1, 4.6)
		var p := Vector3(cos(a) * r, y, sin(a) * r)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
		_dust_motes.append({
			"base_pos": p,
			"phase": rng.randf() * TAU,
			"speed": rng.randf_range(0.55, 1.15),
		})


func _create_lathe_mesh(profile: Array[Vector2], segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ring_count: int = profile.size()
	var normals_2d: Array[Vector2] = []
	normals_2d.resize(ring_count)

	for i: int in range(ring_count):
		var prev_p: Vector2 = profile[maxi(0, i - 1)]
		var next_p: Vector2 = profile[mini(ring_count - 1, i + 1)]
		var tangent: Vector2 = (next_p - prev_p).normalized()
		normals_2d[i] = Vector2(tangent.y, -tangent.x).normalized()

	for r_idx: int in range(ring_count - 1):
		var p0: Vector2 = profile[r_idx]
		var p1: Vector2 = profile[r_idx + 1]
		var n0_2d: Vector2 = normals_2d[r_idx]
		var n1_2d: Vector2 = normals_2d[r_idx + 1]
		var v0: float = float(r_idx) / float(ring_count - 1)
		var v1: float = float(r_idx + 1) / float(ring_count - 1)

		for s_idx: int in range(segs):
			var u0: float = float(s_idx) / float(segs)
			var u1: float = float(s_idx + 1) / float(segs)
			var a0: float = u0 * TAU
			var a1: float = u1 * TAU

			var c0: float = cos(a0)
			var s0: float = sin(a0)
			var c1: float = cos(a1)
			var s1: float = sin(a1)

			var v00 := Vector3(c0 * p0.x, p0.y, s0 * p0.x)
			var v10 := Vector3(c1 * p0.x, p0.y, s1 * p0.x)
			var v01 := Vector3(c0 * p1.x, p1.y, s0 * p1.x)
			var v11 := Vector3(c1 * p1.x, p1.y, s1 * p1.x)

			var n00 := Vector3(c0 * n0_2d.x, n0_2d.y, s0 * n0_2d.x).normalized()
			var n10 := Vector3(c1 * n0_2d.x, n0_2d.y, s1 * n0_2d.x).normalized()
			var n01 := Vector3(c0 * n1_2d.x, n1_2d.y, s0 * n1_2d.x).normalized()
			var n11 := Vector3(c1 * n1_2d.x, n1_2d.y, s1 * n1_2d.x).normalized()

			st.set_normal(n00)
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(v00)

			st.set_normal(n11)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(v11)

			st.set_normal(n01)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(v01)

			st.set_normal(n00)
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(v00)

			st.set_normal(n10)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(v10)

			st.set_normal(n11)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(v11)

	return st.commit()


func _make_mat(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _add_mesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	pos: Vector3,
	mat: Material,
	scl: Vector3 = Vector3.ONE
) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = mesh
	inst.position = pos
	inst.scale = scl
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	return inst
