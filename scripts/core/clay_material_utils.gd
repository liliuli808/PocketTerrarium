class_name ClayMaterialUtils
extends RefCounted

## 微缩粘土质感与接触阴影共享材质工具（Milestone 5）
## 缓存程序化粘土微颗粒法线贴图、核桃木纹贴图与柔和接触阴影贴图，避免重复分配显存

static var _clay_normal_tex: NoiseTexture2D = null
static var _wood_albedo_tex: NoiseTexture2D = null
static var _wood_normal_tex: NoiseTexture2D = null
static var _contact_shadow_tex: GradientTexture2D = null
static var _pedestal_shadow_tex: GradientTexture2D = null
static var _contact_shadow_mesh: QuadMesh = null
static var _shared_contact_shadow_mats: Dictionary = {} # alpha_key -> StandardMaterial3D
static var _shared_glb_mats: Dictionary = {} # mat_key -> StandardMaterial3D
static var _current_clay_tint: Color = Color(1.0, 1.0, 1.0, 1.0)
static var _current_water_tint: Color = Color(1.0, 1.0, 1.0, 1.0)


static func get_clay_normal_texture() -> NoiseTexture2D:
	if _clay_normal_tex == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.085
		noise.fractal_octaves = 3
		noise.fractal_gain = 0.45

		var tex := NoiseTexture2D.new()
		tex.width = 128
		tex.height = 128
		tex.seamless = true
		tex.as_normal_map = true
		tex.bump_strength = 2.4
		tex.noise = noise
		_clay_normal_tex = tex
	return _clay_normal_tex


static func get_wood_albedo_texture() -> NoiseTexture2D:
	if _wood_albedo_tex == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_PERLIN
		noise.frequency = 0.045
		noise.fractal_octaves = 4
		noise.fractal_gain = 0.55

		var grad := Gradient.new()
		grad.colors = PackedColorArray([
			Color("#573722"),
			Color("#6F492F"),
			Color("#845B3C"),
			Color("#613E27"),
		])
		grad.offsets = PackedFloat32Array([0.0, 0.35, 0.68, 1.0])

		var tex := NoiseTexture2D.new()
		tex.width = 256
		tex.height = 64
		tex.seamless = true
		tex.noise = noise
		tex.color_ramp = grad
		_wood_albedo_tex = tex
	return _wood_albedo_tex


static func get_wood_normal_texture() -> NoiseTexture2D:
	if _wood_normal_tex == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_PERLIN
		noise.frequency = 0.06
		noise.fractal_octaves = 3

		var tex := NoiseTexture2D.new()
		tex.width = 256
		tex.height = 64
		tex.seamless = true
		tex.as_normal_map = true
		tex.bump_strength = 3.0
		tex.noise = noise
		_wood_normal_tex = tex
	return _wood_normal_tex


static func get_contact_shadow_texture() -> GradientTexture2D:
	if _contact_shadow_tex == null:
		var grad := Gradient.new()
		grad.colors = PackedColorArray([
			Color(0.08, 0.06, 0.07, 0.72),
			Color(0.11, 0.08, 0.08, 0.42),
			Color(0.12, 0.09, 0.09, 0.0),
		])
		grad.offsets = PackedFloat32Array([0.0, 0.54, 1.0])

		var tex := GradientTexture2D.new()
		tex.width = 128
		tex.height = 128
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.gradient = grad
		_contact_shadow_tex = tex
	return _contact_shadow_tex


## 专为胡桃木底座设计的摄影棚台面落地柔影（核心深影覆盖到 r=0.68，外围自然羽化扩散）
static func get_pedestal_shadow_texture() -> GradientTexture2D:
	if _pedestal_shadow_tex == null:
		var grad := Gradient.new()
		grad.colors = PackedColorArray([
			Color(0.16, 0.10, 0.08, 0.64),
			Color(0.18, 0.11, 0.09, 0.52),
			Color(0.22, 0.14, 0.12, 0.20),
			Color(0.24, 0.16, 0.14, 0.0),
		])
		grad.offsets = PackedFloat32Array([0.0, 0.62, 0.80, 1.0])

		var tex := GradientTexture2D.new()
		tex.width = 256
		tex.height = 256
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.gradient = grad
		_pedestal_shadow_tex = tex
	return _pedestal_shadow_tex


## 给哑光粘土材质注入三平面微颗粒法线与极细腻的边缘柔光（不发白）
static func apply_clay_finish(mat: StandardMaterial3D, normal_strength: float = 0.24, rim_amount: float = 0.055) -> void:
	if mat == null:
		return
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(2.8, 2.8, 2.8)
	mat.normal_enabled = true
	mat.normal_texture = get_clay_normal_texture()
	mat.normal_scale = normal_strength
	mat.rim_enabled = true
	mat.rim = rim_amount
	mat.rim_tint = 0.45


## 后处理导入的 .glb 子树：启用 Blender 烘焙的 Vertex AO、共享非发光材质降低 Draw Call 状态切换、按需关闭小物件阴影投射
static func enhance_glb_subtree(node: Node, emissive_at_night: bool, cast_shadows: bool = true, vcol_albedo_scale: Color = Color.WHITE) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if not cast_shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var name_emissive: bool = mi.name.begins_with("Emissive_")
		var surf_count: int = mi.mesh.get_surface_count() if mi.mesh != null else 0
		var emissive_surfaces: Array[int] = []
		var emissive_colors: Dictionary = {}

		for s: int in range(surf_count):
			var base_mat: Material = mi.get_active_material(s)
			if not (base_mat is StandardMaterial3D):
				continue
			var bm := base_mat as StandardMaterial3D
			var surf_emissive: bool = name_emissive
			if not surf_emissive and bm.emission_enabled and bm.emission.get_luminance() > 0.05 and bm.emission_energy_multiplier > 0.05:
				surf_emissive = true

			var is_transparent: bool = (bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED) or (bm.albedo_color.a < 0.98)
			if surf_emissive:
				var dup := bm.duplicate() as StandardMaterial3D
				emissive_surfaces.append(s)
				var em_col: Color = dup.emission if dup.emission.get_luminance() > 0.05 else dup.albedo_color
				emissive_colors[s] = em_col
				dup.emission_enabled = true
				dup.emission = em_col
				dup.vertex_color_use_as_albedo = false
				if mi.name.begins_with("Emissive_Flame"):
					# 火焰本体压暗漫反射基底，杜绝内置点光源极近距离反照把火心冲成死白，保留金黄→橘红渐变层次
					dup.albedo_color = Color(0.05, 0.02, 0.01, dup.albedo_color.a)
					dup.roughness = 0.95
					dup.metallic_specular = 0.0
				if not emissive_at_night:
					dup.emission_energy_multiplier = 0.25
				mi.set_surface_override_material(s, dup)
			else:
				# 共享缓存材质：所有同属性哑光粘土/光泽/透明表面复用同一份材质 RID，极大降低渲染管线状态切换，
				# 且仅对真实携带 ARRAY_COLOR 的表面开启顶点色，避免纯色口腔/牙齿部件误读顶点色
				var has_vcol: bool = (mi.mesh != null and (mi.mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR) != 0)
				var eff_scale: Color = vcol_albedo_scale if (has_vcol and not is_transparent) else Color.WHITE
				var mat_key: String = "%s|%s|%.2f|%.2f|%d|%d" % [
					bm.albedo_color.to_html(true),
					eff_scale.to_html(true),
					bm.roughness,
					bm.metallic,
					1 if is_transparent else 0,
					1 if has_vcol else 0,
				]
				var shared_mat: StandardMaterial3D = _shared_glb_mats.get(mat_key) as StandardMaterial3D
				if shared_mat == null:
					shared_mat = bm.duplicate() as StandardMaterial3D
					var orig_col: Color = Color(
						shared_mat.albedo_color.r * eff_scale.r,
						shared_mat.albedo_color.g * eff_scale.g,
						shared_mat.albedo_color.b * eff_scale.b,
						shared_mat.albedo_color.a
					)
					shared_mat.set_meta("base_albedo_color", orig_col)
					shared_mat.set_meta("is_transparent_water", is_transparent)
					if not is_transparent:
						shared_mat.vertex_color_use_as_albedo = has_vcol
						var is_matte_clay: bool = bm.roughness >= 0.42
						shared_mat.set_meta("is_matte_clay", is_matte_clay)
						if is_matte_clay:
							# 温润手作哑光粘土/苔藓质感：高粗糙度 + 极低镜面反射，杜绝近距点光源下的塑料油光
							shared_mat.roughness = clampf(maxf(bm.roughness, 0.91), 0.91, 0.97)
							shared_mat.metallic_specular = 0.11
							shared_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
							shared_mat.rim_enabled = true
							shared_mat.rim = 0.045
							shared_mat.rim_tint = 0.55
						else:
							shared_mat.metallic_specular = 0.52
							shared_mat.rim_enabled = true
							shared_mat.rim = 0.06
							shared_mat.rim_tint = 0.45
						shared_mat.albedo_color = Color(
							orig_col.r * _current_clay_tint.r,
							orig_col.g * _current_clay_tint.g,
							orig_col.b * _current_clay_tint.b,
							orig_col.a
						)
					else:
						shared_mat.vertex_color_use_as_albedo = false
						shared_mat.metallic_specular = 0.78
						shared_mat.albedo_color = Color(
							orig_col.r * _current_water_tint.r,
							orig_col.g * _current_water_tint.g,
							orig_col.b * _current_water_tint.b,
							orig_col.a
						)
					_shared_glb_mats[mat_key] = shared_mat
				if not is_transparent and has_vcol and mi.mesh is ArrayMesh and RenderingServer.get_rendering_device() == null:
					_ensure_vcol_srgb_for_compat(mi.mesh as ArrayMesh, s)
				if is_transparent:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.set_surface_override_material(s, shared_mat)

		if not emissive_surfaces.is_empty():
			mi.set_meta("emissive_part", true)
			mi.set_meta("emissive_surfaces", emissive_surfaces)
			mi.set_meta("emissive_surface_colors", emissive_colors)
			if emissive_colors.has(emissive_surfaces[0]):
				mi.set_meta("emissive_color", emissive_colors[emissive_surfaces[0]])
			if emissive_surfaces.size() == surf_count:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for ch: Node in node.get_children():
		enhance_glb_subtree(ch, emissive_at_night, cast_shadows, vcol_albedo_scale)


## 昼夜色温统一调制：O(1) 同步所有缓存粘土与水体材质色温（夜晚月光 Purkinje 蓝移 + 深邃暗蓝水面，零运行期 GPU 开销）
static func set_atmosphere_material_tint(clay_tint: Color, water_tint: Color) -> void:
	_current_clay_tint = clay_tint
	_current_water_tint = water_tint
	for mat_var: Variant in _shared_glb_mats.values():
		if not (mat_var is StandardMaterial3D):
			continue
		var mat := mat_var as StandardMaterial3D
		var base_c: Color = mat.get_meta("base_albedo_color", Color.WHITE) as Color
		var is_water: bool = bool(mat.get_meta("is_transparent_water", false))
		var t: Color = water_tint if is_water else clay_tint
		mat.albedo_color = Color(base_c.r * t.r, base_c.g * t.g, base_c.b * t.b, base_c.a)


## OpenGL3 Compatibility 渲染器在 sRGB 空间直接使用顶点色，将 glTF 线性 COLOR_0 一次性转为 sRGB，
## 确保与 Vulkan Forward Mobile 色彩 100% 一致且零运行期 Shader 开销！
static func _ensure_vcol_srgb_for_compat(am: ArrayMesh, surface_idx: int) -> void:
	if am == null or surface_idx < 0 or surface_idx >= am.get_surface_count():
		return
	var meta_key: String = "_vcol_srgb_fixed_%d" % surface_idx
	if bool(am.get_meta(meta_key, false)):
		return
	am.set_meta(meta_key, true)
	var sc: int = am.get_surface_count()
	var all_arrays: Array = []
	var all_mats: Array = []
	var all_prims: Array = []
	var all_names: Array = []
	var changed: bool = false
	for i: int in range(sc):
		var arr: Array = am.surface_get_arrays(i)
		var mat: Material = am.surface_get_material(i)
		var prim: Mesh.PrimitiveType = am.surface_get_primitive_type(i)
		var sname: String = am.surface_get_name(i)
		if i == surface_idx and arr.size() > Mesh.ARRAY_COLOR and arr[Mesh.ARRAY_COLOR] is PackedColorArray:
			var cols: PackedColorArray = (arr[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
			for ci: int in range(cols.size()):
				var c: Color = cols[ci]
				cols[ci] = Color(
					_lin_to_srgb(c.r),
					_lin_to_srgb(c.g),
					_lin_to_srgb(c.b),
					c.a
				)
			arr[Mesh.ARRAY_COLOR] = cols
			changed = true
		all_arrays.append(arr)
		all_mats.append(mat)
		all_prims.append(prim)
		all_names.append(sname)
	if not changed:
		return
	am.clear_surfaces()
	for i: int in range(sc):
		am.add_surface_from_arrays(all_prims[i], all_arrays[i])
		if all_mats[i] != null:
			am.surface_set_material(i, all_mats[i])
		if not str(all_names[i]).is_empty():
			am.surface_set_name(i, str(all_names[i]))


static func _lin_to_srgb(v: float) -> float:
	var c: float = clampf(v, 0.0, 1.0)
	if c <= 0.0031308:
		return c * 12.92
	return 1.055 * pow(c, 1.0 / 2.4) - 0.055


## 创建贴合地面的柔和接触暗影圆片（彻底消除物件“漂浮塑料感”，按透明度复用共享材质）
static func create_contact_shadow(radius: float = 0.72, alpha: float = 0.85, y_offset: float = 0.006) -> MeshInstance3D:
	if _contact_shadow_mesh == null:
		var q := QuadMesh.new()
		q.size = Vector2(2.0, 2.0)
		q.orientation = PlaneMesh.FACE_Y
		_contact_shadow_mesh = q

	var a_key: int = roundi(alpha * 100.0)
	var mat: StandardMaterial3D = _shared_contact_shadow_mats.get(a_key) as StandardMaterial3D
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.albedo_texture = get_contact_shadow_texture()
		mat.albedo_color = Color(1.0, 1.0, 1.0, alpha)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.render_priority = -1
		_shared_contact_shadow_mats[a_key] = mat

	var inst := MeshInstance3D.new()
	inst.name = "ContactShadow"
	inst.mesh = _contact_shadow_mesh
	inst.material_override = mat
	inst.position = Vector3(0.0, y_offset, 0.0)
	inst.scale = Vector3(radius, 1.0, radius)
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.set_meta("is_contact_shadow", true)
	return inst


static func create_pedestal_drop_shadow(radius: float = 7.4, alpha: float = 0.92, pos: Vector3 = Vector3(0.32, -1.24, -0.22)) -> MeshInstance3D:
	if _contact_shadow_mesh == null:
		var q := QuadMesh.new()
		q.size = Vector2(2.0, 2.0)
		q.orientation = PlaneMesh.FACE_Y
		_contact_shadow_mesh = q

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = get_pedestal_shadow_texture()
	mat.albedo_color = Color(1.0, 1.0, 1.0, alpha)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = -2

	var inst := MeshInstance3D.new()
	inst.name = "PedestalDropShadow"
	inst.mesh = _contact_shadow_mesh
	inst.material_override = mat
	inst.position = pos
	inst.scale = Vector3(radius, 1.0, radius)
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.set_meta("is_contact_shadow", true)
	return inst
