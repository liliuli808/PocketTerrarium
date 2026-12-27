class_name ItemVisualFactory
extends RefCounted

## 阶段 1 程序化微缩粘土风占位几何体工厂（阶段 2 自动优先加载 .glb 模型）
## 严格遵循美术规范：
## - 原点严格位于底部正中心 (0, 0, 0)
## - 单格底面直径控制在 1.4 ~ 1.6 单位内（半径 <= 0.78）
## - 优先采用 items.json 的 color_hex 莫兰迪/奶油配色

## 已请求后台线程预加载的模型路径缓存，避免首次放置时同步解析 GLB 造成掉帧
static var _preloaded_model_paths: Dictionary = {}

const CLAY_ROUGHNESS: float = 0.84
const SEAMLESS_TERRAIN_XZ_SCALE: float = 1.06 / 0.955

const TERRAIN_CAP_ITEMS: Array[String] = ["soil", "water", "lush_grass", "forest_lake"]
const NATURAL_JITTER_ITEMS: Array[String] = [
	"rock", "pine", "flower_red", "flower_white", "flower_pink",
	"star_rose", "sakura_tree", "glow_mushroom",
	"glow_crystal", "floating_cloud", "sky_island",
	"clover", "daisy", "willow", "lavender", "maple_tree", "lily_bell", "golden_ginkgo",
]
const GENTLE_JITTER_ITEMS: Array[String] = [
	"cabin", "lantern", "campfire", "spirit_treehouse", "mini_balloon", "root_burrow", "milk_frog",
	"stone_path", "wood_fence", "watermill", "onsen_pool", "forest_mailbox",
	"snail", "ladybug", "sparrow", "squirrel", "blue_butterfly", "hedgehog", "aurora_deer",
]
## 仅高大剪影地标投射实时平行光阴影，其余小花卉/地底/水体/小萌宠依靠接触暗影+烘焙AO，削减 70% 阴影 Pass 开销
const SHADOW_CASTER_ITEMS: Array[String] = [
	"pine", "sakura_tree", "cabin", "spirit_treehouse", "capybara", "mini_balloon", "star_owl", "rock", "milk_frog",
	"willow", "maple_tree", "golden_ginkgo", "watermill", "forest_mailbox", "aurora_deer",
]

## 视觉精修主角比例增强表（对齐 Blender 重制高精度粘土模型比例，让三层微缩景观饱满立体）
const HERO_VISUAL_SCALE: Dictionary = {
	"sakura_tree": 1.54,
	"spirit_treehouse": 1.32,
	"pine": 1.26,
	"cabin": 1.08,
	"campfire": 1.12,
	"floating_cloud": 1.38,
	"mini_balloon": 1.38,
	"sky_island": 1.34,
	"star_owl": 1.36,
	"capybara": 1.52,
	"cat": 1.48,
	"frog": 1.26,
	"milk_frog": 1.42,
	"mole": 1.44,
	"underground_spring": 1.50,
	"glow_crystal": 1.28,
	"root_burrow": 1.24,
	"flower_red": 1.24,
	"flower_pink": 1.24,
	"flower_white": 1.24,
	"star_rose": 1.24,
	"clover": 1.18,
	"daisy": 1.22,
	"willow": 1.44,
	"lavender": 1.26,
	"maple_tree": 1.48,
	"lily_bell": 1.24,
	"golden_ginkgo": 1.54,
	"stone_path": 1.12,
	"wood_fence": 1.12,
	"watermill": 1.20,
	"onsen_pool": 1.18,
	"forest_mailbox": 1.10,
	"snail": 1.18,
	"ladybug": 1.16,
	"sparrow": 1.18,
	"squirrel": 1.26,
	"blue_butterfly": 1.22,
	"hedgehog": 1.22,
	"aurora_deer": 1.38,
	"growth_potion": 1.15,
}


## 启动后在后台线程预加载所有可放置物件的 .glb 模型，消除首次放置时的加载卡顿
static func preload_models_async(item_database: ItemDatabase) -> void:
	if item_database == null:
		return
	for layer_id: int in [GridManager.LAYER_SURFACE, GridManager.LAYER_UNDERGROUND, GridManager.LAYER_SKY]:
		for item_data: Dictionary in item_database.get_placeable_items(layer_id):
			var model_path: String = str(item_data.get("model_path", ""))
			if model_path.is_empty():
				continue
			var res_path: String = model_path if model_path.begins_with("res://") else ("res://" + model_path)
			if _preloaded_model_paths.has(res_path) or not ResourceLoader.exists(res_path):
				continue
			if ResourceLoader.load_threaded_request(res_path) == OK:
				_preloaded_model_paths[res_path] = true


## 创建物件 3D 表现节点：若正式 .glb 资产已存在则优先实例化，否则生成阶段 1 粘土风占位模型
## 结构：Visual_<id> (FeedbackManager 弹跳) -> JitterHolder (1.06 融合/有机微偏移) -> ClayModel / FallbackPivot (ItemAmbientMotion 微动效)
static func create_item_visual(item_data: Dictionary, coord_seed: int = -1) -> Node3D:
	var item_id: String = str(item_data.get("id", "unknown"))
	var color_hex: String = str(item_data.get("color_hex", "#CCCCCC"))
	var base_color: Color = Color.from_string(color_hex, Color("#CCCCCC"))
	var emissive_at_night: bool = bool(item_data.get("emissive_at_night", false))
	var model_path: String = str(item_data.get("model_path", ""))

	var root := Node3D.new()
	root.name = "Visual_%s" % item_id
	root.set_meta("item_id", item_id)
	root.set_meta("emissive_at_night", emissive_at_night)

	var jitter_holder := Node3D.new()
	jitter_holder.name = "JitterHolder"
	root.add_child(jitter_holder)

	var visual_holder: Node3D = null
	var mover_node: Node3D = null
	var loaded_glb: bool = false
	var is_lively_animal: bool = item_id in [
		"cat", "frog", "capybara", "mole", "star_owl",
		"snail", "ladybug", "sparrow", "squirrel", "blue_butterfly", "hedgehog", "aurora_deer",
	]
	var attach_parent: Node3D = jitter_holder
	if is_lively_animal:
		mover_node = Node3D.new()
		mover_node.name = "AnimalMover"
		jitter_holder.add_child(mover_node)
		attach_parent = mover_node

	# 阶段 2 正式粘土 .glb 资产加载 + 粘土微颗粒质感与自发光部件自动接入
	if not model_path.is_empty():
		var res_path: String = model_path if model_path.begins_with("res://") else ("res://" + model_path)
		if ResourceLoader.exists(res_path):
			var packed: Resource = ResourceLoader.load(res_path)
			if packed is PackedScene:
				var glb_instance: Node = (packed as PackedScene).instantiate()
				if glb_instance is Node3D:
					var glb_3d := glb_instance as Node3D
					glb_3d.name = "ClayModel"
					var should_cast_shadow: bool = SHADOW_CASTER_ITEMS.has(item_id)
					var vcol_scale: Color = Color(0.84, 0.77, 0.66, 1.0) if item_id == "milk_frog" else Color.WHITE
					ClayMaterialUtils.enhance_glb_subtree(glb_3d, emissive_at_night, should_cast_shadow, vcol_scale)
					attach_parent.add_child(glb_3d)
					visual_holder = glb_3d
					loaded_glb = true

	root.set_meta("loaded_glb", loaded_glb)

	if not loaded_glb:
		var fallback_pivot := Node3D.new()
		fallback_pivot.name = "FallbackPivot"
		attach_parent.add_child(fallback_pivot)
		visual_holder = fallback_pivot
		# 阶段 1 回退占位模型（当正式 .glb 尚未存在时使用）
		match item_id:
			"soil":
				_build_soil(fallback_pivot, base_color)
			"water":
				_build_water(fallback_pivot, base_color)
			"rock":
				_build_rock(fallback_pivot, base_color)
			"pine":
				_build_pine(fallback_pivot, base_color)
			"cabin":
				_build_cabin(fallback_pivot, base_color)
			"campfire":
				_build_campfire(fallback_pivot, base_color)
			"lantern":
				_build_lantern(fallback_pivot, base_color)
			"lush_grass":
				_build_lush_grass(fallback_pivot, base_color)
			"glow_mushroom":
				_build_glow_mushroom(fallback_pivot, base_color)
			"frog":
				_build_frog(fallback_pivot, base_color)
			"firefly":
				_build_firefly(fallback_pivot, base_color)
			"cat":
				_build_cat(fallback_pivot, base_color)
			"bird_nest":
				_build_bird_nest(fallback_pivot, base_color)
			"steam":
				_build_steam(fallback_pivot, base_color)
			_:
				_build_default_clay_block(fallback_pivot, base_color)

	# 隐藏网格无缝咬合 + 手工有机微偏移 + 主角丰盈比例增强（仅对已落位网格物件生效）
	if coord_seed >= 0:
		apply_seamless_and_jitter(root, jitter_holder, item_id, coord_seed)
		var hero_mul: float = float(HERO_VISUAL_SCALE.get(item_id, 1.0))
		if not is_equal_approx(hero_mul, 1.0):
			jitter_holder.scale *= hero_mul

	# 为立于草地上的独立实体物件补充扎实地面接触暗影（小动物的阴影挂在 AnimalMover 下，随步态/跳跃同步移动与缩放）
	var contact_shadow_node: Node3D = null
	if item_id in [
		"rock", "pine", "cabin", "campfire", "lantern", "glow_mushroom", "cat", "milk_frog",
		"flower_red", "flower_white", "flower_pink", "star_rose", "sakura_tree", "spirit_treehouse",
		"root_burrow", "glow_crystal",
		"clover", "daisy", "willow", "lavender", "maple_tree", "lily_bell", "golden_ginkgo",
		"wood_fence", "watermill", "onsen_pool", "forest_mailbox",
		"snail", "ladybug", "sparrow", "squirrel", "blue_butterfly", "hedgehog", "aurora_deer", "growth_potion",
		"frog", "capybara", "mole", "star_owl",
	]:
		var shadow_r: float = 0.76
		var shadow_a: float = 0.90
		if item_id == "spirit_treehouse":
			shadow_r = 1.08
			shadow_a = 0.98
		elif item_id == "cabin":
			shadow_r = 0.96
			shadow_a = 0.95
		elif item_id in ["sakura_tree", "willow", "maple_tree", "golden_ginkgo"]:
			shadow_r = 1.00
			shadow_a = 0.92
		elif item_id in ["watermill", "onsen_pool"]:
			shadow_r = 0.92
			shadow_a = 0.92
		elif item_id == "pine":
			shadow_r = 0.90
			shadow_a = 0.92
		elif item_id == "campfire":
			shadow_r = 0.84
			shadow_a = 0.88
		elif item_id in ["milk_frog", "aurora_deer", "capybara"]:
			shadow_r = 0.72
			shadow_a = 0.86
		elif item_id in ["flower_red", "flower_white", "flower_pink", "star_rose", "lantern", "clover", "daisy", "lavender", "lily_bell", "wood_fence", "forest_mailbox"]:
			shadow_r = 0.58
			shadow_a = 0.82
		elif item_id in ["cat", "snail", "ladybug", "sparrow", "squirrel", "blue_butterfly", "hedgehog", "growth_potion", "frog", "mole", "star_owl"]:
			shadow_r = 0.44
			shadow_a = 0.82
		contact_shadow_node = ClayMaterialUtils.create_contact_shadow(shadow_r, shadow_a, 0.006)
		attach_parent.add_child(contact_shadow_node)

	# 为发光物件挂载真实局部点光源（照亮周边草地、木屋与水体，复刻局部暖光/蓝光氛围）
	_attach_local_glow_light(attach_parent if is_lively_animal else jitter_holder, item_id)

	# 为生动生态物件与 14 种小动物挂接独立性格动效
	var motion_kind: String = ""
	match item_id:
		"firefly":
			motion_kind = "firefly"
		"blue_butterfly":
			motion_kind = "animal_butterfly"
		"frog":
			motion_kind = "animal_frog"
		"cat":
			motion_kind = "animal_cat"
		"capybara":
			motion_kind = "animal_capybara"
		"snail":
			motion_kind = "animal_snail"
		"ladybug":
			motion_kind = "animal_ladybug"
		"sparrow":
			motion_kind = "animal_sparrow"
		"squirrel":
			motion_kind = "animal_squirrel"
		"hedgehog":
			motion_kind = "animal_hedgehog"
		"mole":
			motion_kind = "animal_mole"
		"star_owl":
			motion_kind = "animal_owl"
		"aurora_deer":
			motion_kind = "animal_deer"
		"bird_nest":
			motion_kind = "bird_nest"
		"milk_frog":
			motion_kind = "milk_frog"
		"steam":
			motion_kind = "steam"
		"campfire":
			motion_kind = "campfire"
		"sakura_tree", "willow", "maple_tree", "golden_ginkgo":
			motion_kind = "sakura"
		"floating_cloud":
			motion_kind = "cloud"
		"mini_balloon":
			motion_kind = "balloon"
		"sky_island":
			motion_kind = "sky_island"

	if not motion_kind.is_empty():
		var motion := ItemAmbientMotion.new()
		motion.name = "AmbientMotion"
		root.add_child(motion)
		if motion_kind == "milk_frog":
			var laugh_3d: Node3D = null
			var laugh_path: String = "res://assets/models/milk_frog_laugh.glb"
			if ResourceLoader.exists(laugh_path):
				var l_packed: Resource = ResourceLoader.load(laugh_path)
				if l_packed is PackedScene:
					var l_inst: Node = (l_packed as PackedScene).instantiate()
					if l_inst is Node3D:
						laugh_3d = l_inst as Node3D
						laugh_3d.name = "LaughModel"
						ClayMaterialUtils.enhance_glb_subtree(laugh_3d, false, true, Color(0.84, 0.77, 0.66, 1.0))
						laugh_3d.visible = false
						jitter_holder.add_child(laugh_3d)
			var belly_3d: Node3D = null
			var belly_path: String = "res://assets/models/milk_frog_laugh_belly.glb"
			if ResourceLoader.exists(belly_path):
				var b_packed: Resource = ResourceLoader.load(belly_path)
				if b_packed is PackedScene:
					var b_inst: Node = (b_packed as PackedScene).instantiate()
					if b_inst is Node3D:
						belly_3d = b_inst as Node3D
						belly_3d.name = "BellyLaughModel"
						ClayMaterialUtils.enhance_glb_subtree(belly_3d, false, true, Color(0.84, 0.77, 0.66, 1.0))
						belly_3d.visible = false
						jitter_holder.add_child(belly_3d)
			motion.setup_milk_frog(visual_holder, laugh_3d, belly_3d)
		else:
			motion.setup(visual_holder, motion_kind, mover_node, contact_shadow_node)

	return root


## 应用地形 1.06 无缝咬合缩放与自然物件手工微偏移（旋转 0~360°、缩放 0.92~1.08、水平偏移 ±0.08）
static func apply_seamless_and_jitter(root: Node3D, jitter_holder: Node3D, item_id: String, coord_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(coord_seed) ^ int(item_id.hash())

	if TERRAIN_CAP_ITEMS.has(item_id):
		# 地形块按 1.06 渲染半径无缝咬合，按 60° 倍数随机朝向避免重复感且严格对齐六边
		jitter_holder.scale = Vector3(SEAMLESS_TERRAIN_XZ_SCALE, 1.0, SEAMLESS_TERRAIN_XZ_SCALE)
		if item_id != "forest_lake":
			var step60: int = rng.randi_range(0, 5)
			jitter_holder.rotation.y = float(step60) * (TAU / 6.0)
		root.set_meta("terrain_fusion_scale", SEAMLESS_TERRAIN_XZ_SCALE)
	elif NATURAL_JITTER_ITEMS.has(item_id):
		var yaw: float = rng.randf_range(0.0, TAU)
		var scl: float = rng.randf_range(0.92, 1.08)
		var ox: float = rng.randf_range(-0.08, 0.08)
		var oz: float = rng.randf_range(-0.08, 0.08)
		jitter_holder.rotation.y = yaw
		jitter_holder.scale = Vector3(scl, scl, scl)
		jitter_holder.position = Vector3(ox, 0.0, oz)
		root.set_meta("organic_jitter_applied", true)
		root.set_meta("jitter_yaw", yaw)
		root.set_meta("jitter_scale", scl)
		root.set_meta("jitter_offset", Vector2(ox, oz))
	elif GENTLE_JITTER_ITEMS.has(item_id):
		var yaw_g: float = rng.randf_range(-0.38, 0.38)
		var scl_g: float = rng.randf_range(0.96, 1.04)
		var ox_g: float = rng.randf_range(-0.04, 0.04)
		var oz_g: float = rng.randf_range(-0.04, 0.04)
		jitter_holder.rotation.y = yaw_g
		jitter_holder.scale = Vector3(scl_g, scl_g, scl_g)
		jitter_holder.position = Vector3(ox_g, 0.0, oz_g)
		root.set_meta("organic_jitter_applied", true)
		root.set_meta("jitter_yaw", yaw_g)
		root.set_meta("jitter_scale", scl_g)
		root.set_meta("jitter_offset", Vector2(ox_g, oz_g))


static func _attach_local_glow_light(root: Node3D, item_id: String) -> void:
	# 精致克制的局域氛围点光源（严格控制半径与衰减，避免大面积过曝/穿模照明，篝火开启真实双抛物面阴影遮挡！）
	var light := OmniLight3D.new()
	light.name = "LocalGlowLight"
	light.shadow_enabled = false
	light.omni_attenuation = 2.35

	match item_id:
		"campfire":
			light.position = Vector3(0.0, 0.48, 0.0)
			# 偏深炭火橘红（压低绿通道避免照在草地上泛出荧光嫩黄绿）
			light.light_color = Color("#FF7624")
			light.omni_range = 2.75
			light.omni_attenuation = 2.20
			light.light_energy = 0.55
			light.shadow_enabled = true
			light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
			light.shadow_bias = 0.05
			light.shadow_normal_bias = 0.24
			light.shadow_blur = 1.4
			light.set_meta("day_energy", 0.55)
			light.set_meta("night_energy", 1.48)
		"spirit_treehouse":
			light.position = Vector3(0.0, 1.05, 0.38)
			light.light_color = Color("#FFBC62")
			light.omni_range = 2.15
			light.omni_attenuation = 2.45
			light.light_energy = 0.22
			light.set_meta("day_energy", 0.22)
			light.set_meta("night_energy", 0.82)
		"underground_spring":
			light.position = Vector3(0.0, 0.52, 0.25)
			light.light_color = Color("#34C8E8")
			light.omni_range = 2.75
			light.omni_attenuation = 2.25
			light.light_energy = 0.48
			light.set_meta("day_energy", 0.48)
			light.set_meta("night_energy", 1.05)
		_:
			light.free()
			return

	root.add_child(light)


static func _make_clay_mat(
	color: Color,
	roughness: float = CLAY_ROUGHNESS,
	emissive_at_night: bool = false,
	day_emission_energy: float = 0.0,
	transparency_alpha: float = 1.0
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, transparency_alpha)
	mat.roughness = roughness
	mat.metallic = 0.0
	if transparency_alpha < 0.999:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emissive_at_night or day_emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = day_emission_energy
	return mat


static func _add_mesh(
	parent: Node3D,
	mesh: Mesh,
	pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	scl: Vector3 = Vector3.ONE,
	emissive_part: bool = false
) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scl
	inst.material_override = mat
	if emissive_part:
		inst.set_meta("emissive_part", true)
		if mat is StandardMaterial3D:
			inst.set_meta("emissive_color", (mat as StandardMaterial3D).albedo_color)
	parent.add_child(inst)
	return inst


static func _make_cyl(top_r: float, bot_r: float, h: float, segs: int = 10) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	return m


static func _make_sphere(r: float, segs: int = 12, rings: int = 7) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = rings
	return m


static func _make_box(sz: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = sz
	return m


## 暖泥土：柔和圆润的粘土小土堆
static func _build_soil(root: Node3D, c: Color) -> void:
	var main_mat := _make_clay_mat(c, 0.92)
	var light_mat := _make_clay_mat(c.lightened(0.10), 0.90)
	var dark_mat := _make_clay_mat(c.darkened(0.12), 0.94)

	_add_mesh(root, _make_cyl(0.64, 0.74, 0.16, 12), Vector3(0.0, 0.08, 0.0), main_mat)
	_add_mesh(root, _make_sphere(0.56, 12, 7), Vector3(0.0, 0.20, 0.0), light_mat, Vector3.ZERO, Vector3(1.0, 0.34, 1.0))
	_add_mesh(root, _make_sphere(0.16, 8, 5), Vector3(-0.32, 0.18, 0.18), dark_mat, Vector3.ZERO, Vector3(1.1, 0.65, 0.9))
	_add_mesh(root, _make_sphere(0.13, 8, 5), Vector3(0.28, 0.17, -0.20), dark_mat, Vector3.ZERO, Vector3(1.0, 0.60, 1.1))


## 小水洼：温润石岸环 + 层次清澈小池水
static func _build_water(root: Node3D, c: Color) -> void:
	var rim_mat := _make_clay_mat(Color("#C9B99F"), 0.88)
	var water_mat := _make_clay_mat(c.darkened(0.10), 0.18)
	water_mat.metallic_specular = 0.65
	var deep_mat := _make_clay_mat(c.darkened(0.24), 0.14)
	var ripple_mat := _make_clay_mat(c.lightened(0.28), 0.30)

	_add_mesh(root, _make_cyl(0.72, 0.75, 0.10, 14), Vector3(0.0, 0.05, 0.0), rim_mat)
	_add_mesh(root, _make_cyl(0.62, 0.64, 0.12, 16), Vector3(0.0, 0.065, 0.0), water_mat)
	_add_mesh(root, _make_cyl(0.36, 0.38, 0.124, 14), Vector3(-0.04, 0.066, 0.02), deep_mat)

	var ripple := TorusMesh.new()
	ripple.inner_radius = 0.24
	ripple.outer_radius = 0.29
	ripple.rings = 14
	ripple.ring_segments = 6
	_add_mesh(root, ripple, Vector3(0.06, 0.128, -0.04), ripple_mat, Vector3.ZERO, Vector3(1.0, 0.35, 1.0))


## 鹅卵石：三颗大小错落的圆润河卵石
static func _build_rock(root: Node3D, c: Color) -> void:
	var mat_main := _make_clay_mat(c, 0.78)
	var mat_light := _make_clay_mat(c.lightened(0.10), 0.76)
	var mat_dark := _make_clay_mat(c.darkened(0.10), 0.82)

	_add_mesh(root, _make_sphere(0.42, 12, 7), Vector3(-0.04, 0.30, -0.04), mat_main, Vector3(0.0, 18.0, 0.0), Vector3(1.16, 0.70, 0.96))
	_add_mesh(root, _make_sphere(0.28, 10, 6), Vector3(-0.34, 0.21, 0.24), mat_light, Vector3(0.0, -25.0, 0.0), Vector3(1.08, 0.72, 0.92))
	_add_mesh(root, _make_sphere(0.21, 10, 6), Vector3(0.35, 0.15, 0.22), mat_dark, Vector3(0.0, 40.0, 0.0), Vector3(1.10, 0.70, 0.95))


## 小松树：三层圆润粘土常青树
static func _build_pine(root: Node3D, c: Color) -> void:
	var pad_mat := _make_clay_mat(Color("#B89A7B"), 0.90)
	var trunk_mat := _make_clay_mat(Color("#8B6248"), 0.88)
	var leaf_dark := _make_clay_mat(c.darkened(0.08), 0.84)
	var leaf_mid := _make_clay_mat(c, 0.84)
	var leaf_top := _make_clay_mat(c.lightened(0.08), 0.82)

	_add_mesh(root, _make_cyl(0.46, 0.54, 0.08, 10), Vector3(0.0, 0.04, 0.0), pad_mat)
	_add_mesh(root, _make_cyl(0.11, 0.15, 0.36, 8), Vector3(0.0, 0.24, 0.0), trunk_mat)
	_add_mesh(root, _make_cyl(0.15, 0.58, 0.50, 9), Vector3(0.0, 0.56, 0.0), leaf_dark)
	_add_mesh(root, _make_cyl(0.10, 0.45, 0.44, 9), Vector3(0.0, 0.88, 0.0), leaf_mid)
	_add_mesh(root, _make_cyl(0.02, 0.30, 0.38, 9), Vector3(0.0, 1.16, 0.0), leaf_top)


## 小木屋：奶油墙面 + 暖红尖顶 + 夜晚发光窗
static func _build_cabin(root: Node3D, c: Color) -> void:
	var wall_mat := _make_clay_mat(Color("#F2E2CE"), 0.86)
	var roof_mat := _make_clay_mat(c, 0.80)
	var wood_mat := _make_clay_mat(Color("#8E6247"), 0.88)
	var window_mat := _make_clay_mat(Color("#FFE7A0"), 0.35, true, 0.18)

	_add_mesh(root, _make_box(Vector3(0.84, 0.56, 0.76)), Vector3(0.0, 0.28, 0.0), wall_mat)

	var roof := PrismMesh.new()
	roof.left_to_right = 0.5
	roof.size = Vector3(1.04, 0.48, 0.92)
	_add_mesh(root, roof, Vector3(0.0, 0.78, 0.0), roof_mat)

	_add_mesh(root, _make_box(Vector3(0.14, 0.30, 0.14)), Vector3(0.24, 0.92, -0.18), roof_mat)
	_add_mesh(root, _make_box(Vector3(0.20, 0.32, 0.05)), Vector3(-0.12, 0.16, 0.385), wood_mat)
	_add_mesh(root, _make_box(Vector3(0.22, 0.20, 0.05)), Vector3(0.20, 0.32, 0.385), window_mat, Vector3.ZERO, Vector3.ONE, true)
	_add_mesh(root, _make_box(Vector3(0.05, 0.20, 0.22)), Vector3(0.425, 0.32, 0.0), window_mat, Vector3.ZERO, Vector3.ONE, true)


## 小篝火：围石 + 交叉木柴 + 温暖发光火苗
static func _build_campfire(root: Node3D, c: Color) -> void:
	var stone_mat := _make_clay_mat(Color("#A8A6A0"), 0.84)
	var log_mat := _make_clay_mat(Color("#7C543A"), 0.90)
	var flame_outer_mat := _make_clay_mat(c, 0.35, true, 0.65)
	var flame_inner_mat := _make_clay_mat(Color("#FFE58F"), 0.25, true, 1.10)

	for i: int in range(6):
		var angle: float = float(i) * (TAU / 6.0)
		var pos := Vector3(cos(angle) * 0.48, 0.09, sin(angle) * 0.48)
		_add_mesh(root, _make_sphere(0.13, 8, 5), pos, stone_mat, Vector3.ZERO, Vector3(1.15, 0.72, 1.0))

	_add_mesh(root, _make_cyl(0.075, 0.075, 0.64, 7), Vector3(0.0, 0.16, 0.0), log_mat, Vector3(0.0, 20.0, 78.0))
	_add_mesh(root, _make_cyl(0.075, 0.075, 0.64, 7), Vector3(0.0, 0.16, 0.0), log_mat, Vector3(0.0, 140.0, 78.0))
	_add_mesh(root, _make_cyl(0.075, 0.075, 0.64, 7), Vector3(0.0, 0.16, 0.0), log_mat, Vector3(0.0, 260.0, 78.0))

	_add_mesh(root, _make_sphere(0.24, 10, 6), Vector3(0.0, 0.32, 0.0), flame_outer_mat, Vector3.ZERO, Vector3(0.95, 1.35, 0.95), true)
	_add_mesh(root, _make_cyl(0.02, 0.16, 0.34, 8), Vector3(0.0, 0.56, 0.0), flame_outer_mat, Vector3.ZERO, Vector3.ONE, true)
	_add_mesh(root, _make_sphere(0.14, 8, 5), Vector3(0.0, 0.30, 0.0), flame_inner_mat, Vector3.ZERO, Vector3(0.85, 1.25, 0.85), true)


## 石灯笼：古朴石座 + 暖黄微光灯芯 + 六角顶盖
static func _build_lantern(root: Node3D, c: Color) -> void:
	var stone_light := _make_clay_mat(Color("#BBB7AE"), 0.84)
	var stone_mid := _make_clay_mat(Color("#A3A098"), 0.86)
	var glow_mat := _make_clay_mat(c, 0.30, true, 0.45)

	_add_mesh(root, _make_cyl(0.34, 0.44, 0.14, 6), Vector3(0.0, 0.07, 0.0), stone_light)
	_add_mesh(root, _make_cyl(0.13, 0.15, 0.42, 6), Vector3(0.0, 0.35, 0.0), stone_mid)
	_add_mesh(root, _make_cyl(0.32, 0.24, 0.09, 6), Vector3(0.0, 0.60, 0.0), stone_light)
	_add_mesh(root, _make_box(Vector3(0.26, 0.26, 0.26)), Vector3(0.0, 0.77, 0.0), glow_mat, Vector3(0.0, 30.0, 0.0), Vector3.ONE, true)
	_add_mesh(root, _make_cyl(0.06, 0.46, 0.24, 6), Vector3(0.0, 1.02, 0.0), stone_mid)
	_add_mesh(root, _make_sphere(0.08, 8, 5), Vector3(0.0, 1.18, 0.0), stone_light)


## 野花草地（演变态）
static func _build_lush_grass(root: Node3D, c: Color) -> void:
	var grass_mat := _make_clay_mat(c, 0.86)
	var tuft_mat := _make_clay_mat(c.lightened(0.10), 0.84)
	var flower_mat := _make_clay_mat(Color("#FFE066"), 0.75)

	_add_mesh(root, _make_cyl(0.68, 0.75, 0.14, 12), Vector3(0.0, 0.07, 0.0), grass_mat)
	_add_mesh(root, _make_sphere(0.24, 9, 5), Vector3(-0.22, 0.16, 0.12), tuft_mat, Vector3.ZERO, Vector3(1.1, 0.65, 1.0))
	_add_mesh(root, _make_sphere(0.22, 9, 5), Vector3(0.24, 0.15, -0.14), tuft_mat, Vector3.ZERO, Vector3(1.0, 0.65, 1.1))
	_add_mesh(root, _make_sphere(0.075, 8, 5), Vector3(-0.20, 0.29, 0.14), flower_mat)
	_add_mesh(root, _make_sphere(0.065, 8, 5), Vector3(0.22, 0.27, -0.12), flower_mat)
	_add_mesh(root, _make_sphere(0.06, 8, 5), Vector3(0.04, 0.20, 0.28), flower_mat)


## 荧光苔藓菇（演变态）
static func _build_glow_mushroom(root: Node3D, c: Color) -> void:
	_build_rock(root, Color("#8E9692"))
	var stem_mat := _make_clay_mat(Color("#E6F4F1"), 0.75)
	var cap_mat := _make_clay_mat(c, 0.35, true, 0.55)

	_add_mesh(root, _make_cyl(0.06, 0.08, 0.26, 8), Vector3(0.0, 0.48, 0.0), stem_mat)
	_add_mesh(root, _make_sphere(0.24, 10, 6), Vector3(0.0, 0.62, 0.0), cap_mat, Vector3.ZERO, Vector3(1.0, 0.58, 1.0), true)
	_add_mesh(root, _make_cyl(0.04, 0.05, 0.18, 8), Vector3(0.26, 0.34, 0.14), stem_mat)
	_add_mesh(root, _make_sphere(0.15, 9, 5), Vector3(0.26, 0.44, 0.14), cap_mat, Vector3.ZERO, Vector3(1.0, 0.60, 1.0), true)


## 伴生覆盖物（为 Milestone 3 预备的简洁粘土占位形态）
static func _build_frog(root: Node3D, c: Color) -> void:
	var pad_mat := _make_clay_mat(Color("#76B065"), 0.82)
	var body_mat := _make_clay_mat(c, 0.78)
	_add_mesh(root, _make_cyl(0.24, 0.24, 0.03, 10), Vector3(0.12, 0.14, 0.12), pad_mat)
	_add_mesh(root, _make_sphere(0.13, 9, 6), Vector3(0.12, 0.23, 0.12), body_mat, Vector3.ZERO, Vector3(1.05, 0.82, 1.1))


static func _build_firefly(root: Node3D, c: Color) -> void:
	var glow_mat := _make_clay_mat(c, 0.20, true, 1.2)
	_add_mesh(root, _make_sphere(0.055, 8, 5), Vector3(-0.24, 0.58, 0.18), glow_mat, Vector3.ZERO, Vector3.ONE, true)
	_add_mesh(root, _make_sphere(0.048, 8, 5), Vector3(0.26, 0.72, -0.15), glow_mat, Vector3.ZERO, Vector3.ONE, true)
	_add_mesh(root, _make_sphere(0.042, 8, 5), Vector3(0.05, 0.86, 0.24), glow_mat, Vector3.ZERO, Vector3.ONE, true)


static func _build_cat(root: Node3D, c: Color) -> void:
	var cat_mat := _make_clay_mat(c, 0.82)
	_add_mesh(root, _make_sphere(0.15, 9, 6), Vector3(-0.18, 0.11, 0.50), cat_mat, Vector3.ZERO, Vector3(1.2, 0.72, 0.95))
	_add_mesh(root, _make_sphere(0.10, 9, 6), Vector3(-0.04, 0.16, 0.52), cat_mat)


static func _build_bird_nest(root: Node3D, c: Color) -> void:
	var nest_mat := _make_clay_mat(c, 0.90)
	var egg_mat := _make_clay_mat(Color("#D8F3DC"), 0.65)
	_add_mesh(root, _make_cyl(0.18, 0.12, 0.10, 9), Vector3(0.22, 0.84, 0.18), nest_mat)
	_add_mesh(root, _make_sphere(0.045, 7, 5), Vector3(0.19, 0.90, 0.18), egg_mat)
	_add_mesh(root, _make_sphere(0.045, 7, 5), Vector3(0.26, 0.90, 0.19), egg_mat)


static func _build_steam(root: Node3D, c: Color) -> void:
	var steam_mat := _make_clay_mat(c, 0.95, false, 0.0, 0.52)
	_add_mesh(root, _make_sphere(0.18, 8, 5), Vector3(-0.12, 0.36, 0.05), steam_mat)
	_add_mesh(root, _make_sphere(0.15, 8, 5), Vector3(0.16, 0.54, -0.08), steam_mat)
	_add_mesh(root, _make_sphere(0.12, 8, 5), Vector3(-0.04, 0.72, 0.04), steam_mat)


static func _build_default_clay_block(root: Node3D, c: Color) -> void:
	var mat := _make_clay_mat(c, 0.84)
	_add_mesh(root, _make_cyl(0.42, 0.48, 0.50, 10), Vector3(0.0, 0.25, 0.0), mat)
