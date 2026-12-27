class_name GridManager
extends Node3D

## v3.0 三维六边形网格管理器（隐藏网格自然融合 + GPU Instancing 批处理）
## - 支持 Vector3i(layer, q, r)，layer ∈ {-1: 地下剖面, 0: 地表主层, 1: 云端树冠}
## - 地表主层支持大瓶渐进扩圈（R=2:19 -> R=3:37 -> R=4:61）及 bottles.json 异形瓶
## - 视觉严格遵循“逻辑有格子，画面藏格子”：
##   * 地表基座与地形块采用 1.06 渲染半径无缝咬合（GPU Instancing MultiMesh 批处理）
##   * 61 格未解锁外圈迷雾采用 GPU Instancing 批处理
##   * 按需柔光显格（Placement Grid Overlay）：常态完全隐藏(Alpha=0)，仅 PLACE 模式淡入(Alpha=0.45)，落位 0.3s 后淡出
##   * 同海拔相邻 water / forest_lake 自动生成连续半透明水面衔接片，消除格缝
## - 完整 TileData v3 并保留 2D (Vector2i) 兼容接口

signal grid_generated(tile_count: int)
signal item_placed(coord: Vector2i, item_id: String, replaced_item_id: String)
signal item_placed_3d(key: Vector3i, item_id: String, replaced_item_id: String)
signal item_transformed(coord: Vector2i, new_item_id: String, old_item_id: String)
signal item_transformed_3d(key: Vector3i, new_item_id: String, old_item_id: String)
signal overlay_added(coord: Vector2i, overlay_id: String)
signal overlay_added_3d(key: Vector3i, overlay_id: String)
signal item_cleared(coord: Vector2i, removed_item_id: String)
signal item_cleared_3d(key: Vector3i, removed_item_id: String)
signal item_interacted(coord: Vector2i, item_id: String)
signal item_interacted_3d(key: Vector3i, item_id: String)
signal tile_elevation_changed(key: Vector3i, new_elevation: int, old_elevation: int)
signal tile_moisture_changed(key: Vector3i, moisture: float)
signal tile_overgrowth_changed(key: Vector3i, overgrowth: float)
signal creature_affinity_changed(key: Vector3i, affinity: int)
signal tile_unlocked_3d(key: Vector3i)
signal grid_state_restored()

const HEX_COLLISION_LAYER: int = 2
const HEX_TILE_GLB_PATH: String = "res://assets/models/hex_tile.glb"
const UNDERGROUND_CUTAWAY_GLB_PATH: String = "res://assets/models/underground_cutaway.glb"
const BOTTLES_JSON_PATH: String = "res://data/bottles.json"
const DEFAULT_BOTTLE_ID: String = "grand_jar"
const TERRAIN_REPLACE_ITEMS: Array[String] = ["soil", "water", "lush_grass", "forest_lake"]
const WATER_FUSION_ITEMS: Array[String] = ["water", "forest_lake"]
const MAX_ELEVATION: int = 3
const ELEVATION_STEP_Y: float = 0.45

## 隐藏网格自然融合核心常量：逻辑半径 1.0，渲染半径 1.06
const SEAMLESS_RENDER_RADIUS: float = 1.06
const GLB_TILE_SOURCE_RADIUS: float = 0.955
const SEAMLESS_TILE_XZ_SCALE: float = SEAMLESS_RENDER_RADIUS / GLB_TILE_SOURCE_RADIUS
const GRID_OVERLAY_VISIBLE_ALPHA: float = 0.45

const LAYER_UNDERGROUND: int = -1
const LAYER_SURFACE: int = 0
const LAYER_SKY: int = 1

const LAYER_BASE_Y: Dictionary = {
	-1: -2.05,
	0: 0.0,
	1: 4.10,
}

@export var item_database: ItemDatabase
@export var feedback_manager: FeedbackManager
@export var grid_radius: int = 2
@export var max_surface_radius: int = 4
@export var hex_radius: float = 1.0
@export var tile_gap_scale: float = 0.98
@export var tile_height: float = 0.44
@export var base_tile_color: Color = Color("#6D9C48")
@export var ring_tint_step: float = 0.022

var current_bottle_id: String = DEFAULT_BOTTLE_ID
var unlocked_radius: int = 2
var unlocked_layers: Array[int] = [0]
var focused_layer: int = 0
var use_expansion_mode: bool = true

## key: Vector3i(layer, q, r) -> Dictionary (runtime TileData + visual refs)
var _cells: Dictionary = {}
var _layer_containers: Dictionary = {} # int -> Node3D
var _bottles_by_id: Dictionary = {}
var _bottles_order: Array[Dictionary] = []

## GPU Instancing MultiMesh 批处理资源（61 格地表基座 + 迷雾 + 按需柔光格环）
var _soil_bottom_mesh: Mesh = null
var _soil_bottom_mat: Material = null
var _soil_bottom_local_xf: Transform3D = Transform3D.IDENTITY
var _top_cap_mesh: Mesh = null
var _top_cap_mat: Material = null
var _top_cap_local_xf: Transform3D = Transform3D.IDENTITY
var _surface_soil_mm: MultiMeshInstance3D = null
var _surface_top_mm: MultiMeshInstance3D = null
var _surface_mist_mm: MultiMeshInstance3D = null
var _grid_overlay_mm: MultiMeshInstance3D = null
var _grid_overlay_mat: StandardMaterial3D = null
var _grid_overlay_mesh: ArrayMesh = null
var _grid_overlay_alpha: float = 0.0
var _grid_overlay_tween: Tween = null
var _surface_key_to_idx: Dictionary = {} # Vector3i -> int
var _surface_idx_keys: Array[Vector3i] = []

const WATER_SHIMMER_SHADER_PATH: String = "res://assets/materials/water_shimmer.gdshader"

## 同海拔相邻水体无缝衔接桥
var _water_bridge_container: Node3D = null
var _water_bridge_top_mm: MultiMeshInstance3D = null
var _water_bridge_bed_mm: MultiMeshInstance3D = null
var _water_bridge_mesh: BoxMesh = null
var _water_bed_bridge_mesh: BoxMesh = null
var _water_bridge_mat: Material = null
var _water_bed_bridge_mat: StandardMaterial3D = null
var _water_bridge_count: int = 0
var _elev_soil_mm: MultiMeshInstance3D = null
var _elev_skirt_mm: MultiMeshInstance3D = null
var _elev_pebble_mm: MultiMeshInstance3D = null
var _moss_skirt_mat: StandardMaterial3D = null
var _cliff_pebble_mat: StandardMaterial3D = null
var _cliff_pebble_mesh: SphereMesh = null
var _moss_rim_mesh: TorusMesh = null
var _underground_diorama_node: Node3D = null
var _cavern_warm_light: OmniLight3D = null
var _top_cap_base_color: Color = Color.WHITE
var _moss_skirt_base_color: Color = Color("#6B9E49")
var _water_bed_base_color: Color = Color("#3D6A75")
var _atmosphere_night_factor: float = 0.0

## 共享辅助几何与材质
var _fallback_mesh: CylinderMesh = null
var _shared_shape: ConvexPolygonShape3D = null
var _support_mesh: CylinderMesh = null
var _mist_mesh: SphereMesh = null
var _mist_mat: StandardMaterial3D = null
var _vine_mesh: SphereMesh = null
var _vine_mat: StandardMaterial3D = null
var _soil_mat: StandardMaterial3D = null
var _sky_pad_mat: StandardMaterial3D = null
var _under_pad_mat: StandardMaterial3D = null


func _ready() -> void:
	_load_bottles_config()
	_cache_shared_resources()
	if use_expansion_mode:
		generate_expansion_grid(max_surface_radius, unlocked_radius, false)
	else:
		load_bottle_layout(current_bottle_id)


func _load_bottles_config() -> void:
	_bottles_by_id.clear()
	_bottles_order.clear()
	if not FileAccess.file_exists(BOTTLES_JSON_PATH):
		return
	var file := FileAccess.open(BOTTLES_JSON_PATH, FileAccess.READ)
	if file == null:
		return
	var json := JSON.new()
	if json.parse(file.get_as_text()) == OK and json.data is Array:
		for entry: Variant in (json.data as Array):
			if entry is Dictionary:
				var d: Dictionary = (entry as Dictionary).duplicate(true)
				var bid: String = str(d.get("id", ""))
				if not bid.is_empty():
					_bottles_by_id[bid] = d
					_bottles_order.append(d)
	file.close()


func get_all_bottles() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: Dictionary in _bottles_order:
		out.append(d.duplicate(true))
	return out


func get_bottle_config(bottle_id: String) -> Dictionary:
	var norm_id: String = DEFAULT_BOTTLE_ID if bottle_id == "round_jar" else bottle_id
	if _bottles_by_id.has(norm_id):
		return (_bottles_by_id[norm_id] as Dictionary).duplicate(true)
	return {}


func _cache_shared_resources() -> void:
	_fallback_mesh = _create_hex_tile_mesh()
	_shared_shape = _create_hex_collision_shape()
	_extract_hex_tile_meshes_for_instancing()

	# 堆高地形支撑柱：12 边圆润土坡底座，按 1.05 半径紧密咬合避免悬空缝隙
	_support_mesh = CylinderMesh.new()
	_support_mesh.top_radius = SEAMLESS_RENDER_RADIUS * 0.96
	_support_mesh.bottom_radius = SEAMLESS_RENDER_RADIUS * 1.01
	_support_mesh.height = ELEVATION_STEP_Y + 0.08
	_support_mesh.radial_segments = 12
	_support_mesh.rings = 1

	_soil_mat = StandardMaterial3D.new()
	_soil_mat.albedo_color = Color("#724C31")
	_soil_mat.roughness = 0.94
	_soil_mat.metallic_specular = 0.10
	_soil_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	_soil_mat.rim_enabled = true
	_soil_mat.rim = 0.04
	_soil_mat.rim_tint = 0.55

	_mist_mesh = SphereMesh.new()
	_mist_mesh.radius = 0.68
	_mist_mesh.height = 0.90
	_mist_mesh.radial_segments = 10
	_mist_mesh.rings = 6

	_mist_mat = StandardMaterial3D.new()
	_mist_mat.albedo_color = Color(0.98, 0.95, 0.92, 0.72)
	_mist_mat.roughness = 0.96
	_mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_vine_mesh = SphereMesh.new()
	_vine_mesh.radius = 0.16
	_vine_mesh.height = 0.22
	_vine_mesh.radial_segments = 8
	_vine_mesh.rings = 5

	_vine_mat = StandardMaterial3D.new()
	_vine_mat.albedo_color = Color("#58A348")
	_vine_mat.roughness = 0.82

	_sky_pad_mat = StandardMaterial3D.new()
	_sky_pad_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.44)
	_sky_pad_mat.roughness = 0.35
	_sky_pad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sky_pad_mat.emission_enabled = true
	_sky_pad_mat.emission = Color("#D8F0FF")
	_sky_pad_mat.emission_energy_multiplier = 0.35

	_under_pad_mat = StandardMaterial3D.new()
	_under_pad_mat.albedo_color = Color("#5B4030")
	_under_pad_mat.roughness = 0.94

	# 按需柔光显格材质与几何（六边形柔和光环 + 中心柔光圆点）
	_grid_overlay_mesh = _create_grid_overlay_mesh()
	_grid_overlay_mat = StandardMaterial3D.new()
	_grid_overlay_mat.albedo_color = Color(1.0, 0.96, 0.86, 0.0)
	_grid_overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_grid_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_grid_overlay_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_grid_overlay_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	# 同海拔相邻水体无缝水面桥（动态波光 Shader + 略微错开 1.5mm 消除移动端 Z-fighting）
	_water_bridge_mesh = BoxMesh.new()
	_water_bridge_mesh.size = Vector3(1.14, 0.080, 0.92)
	if ResourceLoader.exists(WATER_SHIMMER_SHADER_PATH):
		var wsh: Resource = ResourceLoader.load(WATER_SHIMMER_SHADER_PATH)
		if wsh is Shader:
			var wsm := ShaderMaterial.new()
			wsm.shader = wsh as Shader
			_water_bridge_mat = wsm
	if _water_bridge_mat == null:
		var fallback_w := StandardMaterial3D.new()
		fallback_w.albedo_color = Color(0.294, 0.698, 0.784, 0.74)
		fallback_w.roughness = 0.06
		fallback_w.metallic_specular = 0.85
		fallback_w.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_water_bridge_mat = fallback_w

	_water_bed_bridge_mesh = BoxMesh.new()
	_water_bed_bridge_mesh.size = Vector3(1.12, 0.042, 0.88)
	_water_bed_bridge_mat = StandardMaterial3D.new()
	_water_bed_bridge_mat.albedo_color = Color("#3D6A75")
	_water_bed_bridge_mat.roughness = 0.88

	# 高崖柔润青苔垂边与嵌入式圆石（温润哑光粘土质感 + 全场景 MultiMesh 合批，杜绝高光塑料感）
	_moss_skirt_mat = StandardMaterial3D.new()
	_moss_skirt_mat.albedo_color = _moss_skirt_base_color
	_moss_skirt_mat.roughness = 0.94
	_moss_skirt_mat.metallic_specular = 0.10
	_moss_skirt_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	_moss_skirt_mat.rim_enabled = true
	_moss_skirt_mat.rim = 0.045
	_moss_skirt_mat.rim_tint = 0.55

	_cliff_pebble_mat = StandardMaterial3D.new()
	_cliff_pebble_mat.albedo_color = Color("#8D877E")
	_cliff_pebble_mat.roughness = 0.92
	_cliff_pebble_mat.metallic_specular = 0.12
	_cliff_pebble_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	_cliff_pebble_mat.rim_enabled = true
	_cliff_pebble_mat.rim = 0.04
	_cliff_pebble_mat.rim_tint = 0.55

	_cliff_pebble_mesh = SphereMesh.new()
	_cliff_pebble_mesh.radius = 0.17
	_cliff_pebble_mesh.height = 0.22
	_cliff_pebble_mesh.radial_segments = 8
	_cliff_pebble_mesh.rings = 5

	_moss_rim_mesh = TorusMesh.new()
	_moss_rim_mesh.inner_radius = 0.82
	_moss_rim_mesh.outer_radius = 1.07
	_moss_rim_mesh.rings = 16
	_moss_rim_mesh.ring_segments = 6


## 从 hex_tile.glb 提取 TileSoilBottom 与 TileTopCap 网格、相对节点变换及增强粘土材质，用于 GPU Instancing 批处理
func _extract_hex_tile_meshes_for_instancing() -> void:
	_soil_bottom_mesh = null
	_soil_bottom_mat = null
	_soil_bottom_local_xf = Transform3D(Basis.IDENTITY, Vector3(0.0, -tile_height * 0.5, 0.0))
	_top_cap_mesh = null
	_top_cap_mat = null
	_top_cap_local_xf = Transform3D(Basis.IDENTITY, Vector3(0.0, -0.0625, 0.0))

	if ResourceLoader.exists(HEX_TILE_GLB_PATH):
		var res: Resource = ResourceLoader.load(HEX_TILE_GLB_PATH)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				ClayMaterialUtils.enhance_glb_subtree(inst, false)
				var root_3d := inst as Node3D
				var bottom_node: Node3D = _find_node_by_name_recursive(root_3d, "TileSoilBottom")
				var cap_node: Node3D = _find_node_by_name_recursive(root_3d, "TileTopCap")
				if bottom_node is MeshInstance3D:
					var bmi := bottom_node as MeshInstance3D
					_soil_bottom_mesh = bmi.mesh
					_soil_bottom_local_xf = _get_transform_relative_to(root_3d, bmi)
					_soil_bottom_mat = bmi.get_surface_override_material(0)
					if _soil_bottom_mat == null and bmi.mesh != null and bmi.mesh.get_surface_count() > 0:
						_soil_bottom_mat = bmi.get_active_material(0)
				if cap_node is MeshInstance3D:
					var cmi := cap_node as MeshInstance3D
					_top_cap_mesh = cmi.mesh
					_top_cap_local_xf = _get_transform_relative_to(root_3d, cmi)
					var raw_cap_mat: Material = cmi.get_surface_override_material(0)
					if raw_cap_mat == null and cmi.mesh != null and cmi.mesh.get_surface_count() > 0:
						raw_cap_mat = cmi.get_active_material(0)
					if raw_cap_mat is StandardMaterial3D:
						# 独立副本供夜晚草地冷蓝 Purkinje 移色调优，并强化绒面苔藓哑光质感
						var cap_dup := (raw_cap_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
						cap_dup.roughness = 0.95
						cap_dup.metallic_specular = 0.09
						cap_dup.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
						_top_cap_base_color = cap_dup.get_meta("base_albedo_color", cap_dup.albedo_color) as Color
						cap_dup.albedo_color = _top_cap_base_color
						_top_cap_mat = cap_dup
					else:
						_top_cap_mat = raw_cap_mat
			inst.free()

	if _soil_bottom_mesh == null:
		_soil_bottom_mesh = _fallback_mesh
	if _soil_bottom_mat == null:
		var m_bot := StandardMaterial3D.new()
		m_bot.albedo_color = Color("#6E4A30")
		m_bot.roughness = 0.92
		m_bot.vertex_color_use_as_albedo = true
		ClayMaterialUtils.apply_clay_finish(m_bot, 0.24, 0.05)
		_soil_bottom_mat = m_bot

	if _top_cap_mesh == null:
		var cap := CylinderMesh.new()
		cap.top_radius = GLB_TILE_SOURCE_RADIUS
		cap.bottom_radius = GLB_TILE_SOURCE_RADIUS * 0.98
		cap.height = 0.125
		cap.radial_segments = 6
		cap.rings = 1
		_top_cap_mesh = cap
	if _top_cap_mat == null:
		var m_cap := StandardMaterial3D.new()
		m_cap.albedo_color = base_tile_color
		m_cap.roughness = 0.95
		m_cap.metallic_specular = 0.09
		m_cap.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
		m_cap.vertex_color_use_as_albedo = true
		_top_cap_base_color = base_tile_color
		_top_cap_mat = m_cap


## 生成成长大生态瓶渐进扩圈网格（最大 R=4 共 61 格 + 地下 19 格 + 云端 7 格）
func generate_expansion_grid(max_r: int = 4, initial_unlocked_r: int = 2, emit_signal_flag: bool = true) -> void:
	_clear_generated_nodes()
	_cells.clear()
	use_expansion_mode = true
	current_bottle_id = DEFAULT_BOTTLE_ID
	max_surface_radius = max_r
	unlocked_radius = mini(initial_unlocked_r, max_r)
	grid_radius = max_r
	_ensure_layer_containers()

	# 地表层 R=max_r (61 格)
	for coord: Vector2i in HexMath.get_all_coords(max_r):
		var ring: int = HexMath.hex_distance(Vector2i.ZERO, coord)
		var unlocked: bool = ring <= unlocked_radius
		_spawn_cell(LAYER_SURFACE, coord, ring, unlocked, false, 0)

	# 地下剖面层 R=2 (19 格) 与云端树冠层 R=1 (7 格)，预先建好节点并根据解锁状态显隐
	for coord: Vector2i in HexMath.get_all_coords(2):
		_spawn_cell(LAYER_UNDERGROUND, coord, HexMath.hex_distance(Vector2i.ZERO, coord), true, false, 0)
	for coord: Vector2i in HexMath.get_all_coords(1):
		_spawn_cell(LAYER_SKY, coord, HexMath.hex_distance(Vector2i.ZERO, coord), true, false, 0)

	_build_surface_multimeshes()
	_build_grid_overlay_multimesh()
	_refresh_layer_visibility()
	_rebuild_water_bridges()

	print("[GridManager] Generated expansion grid (%s): surface=%d (unlocked R=%d/%d, GPU instanced), underground=19, sky=7." % [
		current_bottle_id,
		get_layer_coords(LAYER_SURFACE).size(),
		unlocked_radius,
		max_r,
	])
	if emit_signal_flag:
		grid_generated.emit(get_layer_coords(LAYER_SURFACE).size())


## 兼容旧版调用：重建经典成长大瓶
func generate_grid() -> void:
	generate_expansion_grid(max_surface_radius, unlocked_radius, true)


## 根据 data/bottles.json 加载大瓶或异形瓶布局与锁定障碍格
func load_bottle_layout(bottle_id: String) -> bool:
	if _bottles_by_id.is_empty():
		_load_bottles_config()
	var norm_id: String = DEFAULT_BOTTLE_ID if (bottle_id.is_empty() or bottle_id == "round_jar") else bottle_id
	if not _bottles_by_id.has(norm_id):
		push_warning("[GridManager] Unknown bottle_id '%s', fallback to %s." % [bottle_id, DEFAULT_BOTTLE_ID])
		norm_id = DEFAULT_BOTTLE_ID
		if not _bottles_by_id.has(norm_id):
			generate_expansion_grid(max_surface_radius, 2, true)
			return false

	var cfg: Dictionary = _bottles_by_id[norm_id] as Dictionary
	var grid_mode: String = str(cfg.get("grid_mode", "custom_tiles"))
	if grid_mode == "hex_radius":
		var init_r: int = int(cfg.get("initial_radius", 2))
		var max_r_cfg: int = int(cfg.get("max_radius", 4))
		generate_expansion_grid(max_r_cfg, init_r, true)
		current_bottle_id = norm_id
		return true

	_clear_generated_nodes()
	_cells.clear()
	use_expansion_mode = false
	current_bottle_id = norm_id
	_ensure_layer_containers()

	var tiles_arr: Array = cfg.get("tiles", []) as Array
	var max_r: int = 2
	for t_var: Variant in tiles_arr:
		if not (t_var is Dictionary):
			continue
		var td: Dictionary = t_var as Dictionary
		var coord := Vector2i(int(td.get("q", 0)), int(td.get("r", 0)))
		var ring: int = HexMath.hex_distance(Vector2i.ZERO, coord)
		max_r = maxi(max_r, ring)
		_spawn_cell(LAYER_SURFACE, coord, ring, true, false, 0)

	grid_radius = max_r
	unlocked_radius = max_r

	for coord: Vector2i in HexMath.get_all_coords(2):
		_spawn_cell(LAYER_UNDERGROUND, coord, HexMath.hex_distance(Vector2i.ZERO, coord), true, false, 0)
	for coord: Vector2i in HexMath.get_all_coords(1):
		_spawn_cell(LAYER_SKY, coord, HexMath.hex_distance(Vector2i.ZERO, coord), true, false, 0)

	_build_surface_multimeshes()
	_build_grid_overlay_multimesh()

	# 摆放预置障碍格（locked: true 不可铲除/覆盖）
	var presets: Array = cfg.get("preset_tiles", []) as Array
	for p_var: Variant in presets:
		if not (p_var is Dictionary):
			continue
		var pd: Dictionary = p_var as Dictionary
		var p_coord := Vector2i(int(pd.get("q", 0)), int(pd.get("r", 0)))
		var p_key := HexMath.axial_to_3d(LAYER_SURFACE, p_coord)
		if not _cells.has(p_key):
			continue
		var p_elev: int = clampi(int(pd.get("elevation", 0)), 0, MAX_ELEVATION)
		var p_item: String = str(pd.get("item_id", ""))
		var p_locked: bool = bool(pd.get("locked", false))
		set_elevation_3d(p_key, p_elev, false)
		if not p_item.is_empty():
			place_item_3d(p_key, p_item, false, false, true)
		(_cells[p_key] as Dictionary)["locked"] = p_locked

	_refresh_layer_visibility()
	_refresh_grid_overlay_instances()
	_rebuild_water_bridges()
	print("[GridManager] Loaded bottle '%s' with %d surface tiles." % [norm_id, tiles_arr.size()])
	grid_generated.emit(tiles_arr.size())
	return true


func _ensure_layer_containers() -> void:
	_layer_containers.clear()
	for layer_id: int in [LAYER_UNDERGROUND, LAYER_SURFACE, LAYER_SKY]:
		var c := Node3D.new()
		match layer_id:
			LAYER_UNDERGROUND:
				c.name = "Layer_Underground"
			LAYER_SKY:
				c.name = "Layer_Sky"
			_:
				c.name = "Layer_Surface"
		c.position = Vector3(0.0, float(LAYER_BASE_Y.get(layer_id, 0.0)), 0.0)
		add_child(c)
		_layer_containers[layer_id] = c

	_water_bridge_container = Node3D.new()
	_water_bridge_container.name = "WaterFusionBridges"
	(_layer_containers[LAYER_SURFACE] as Node3D).add_child(_water_bridge_container)

	_build_underground_cutaway_diorama(_layer_containers[LAYER_UNDERGROUND] as Node3D)


## 构建贴合底部透明玻璃内壁的温暖泥土石子剖面洞穴壳（优先加载 Blender 精雕 underground_cutaway.glb）
func _build_underground_cutaway_diorama(under_container: Node3D) -> void:
	if under_container == null:
		return
	var diorama := Node3D.new()
	diorama.name = "UndergroundCutawayDiorama"
	under_container.add_child(diorama)
	_underground_diorama_node = diorama

	var loaded_sculpted: bool = false
	if ResourceLoader.exists(UNDERGROUND_CUTAWAY_GLB_PATH):
		var res: Resource = ResourceLoader.load(UNDERGROUND_CUTAWAY_GLB_PATH)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst is Node3D:
				var glb_3d := inst as Node3D
				glb_3d.name = "SculptedCutawayShell"
				ClayMaterialUtils.enhance_glb_subtree(glb_3d, true, false)
				diorama.add_child(glb_3d)
				loaded_sculpted = true

	if not loaded_sculpted:
		var soil_floor_mat := StandardMaterial3D.new()
		soil_floor_mat.albedo_color = Color("#5C3B24")
		soil_floor_mat.roughness = 0.94
		ClayMaterialUtils.apply_clay_finish(soil_floor_mat, 0.34, 0.05)

		var floor_mesh := CylinderMesh.new()
		floor_mesh.top_radius = 4.46
		floor_mesh.bottom_radius = 4.38
		floor_mesh.height = 0.26
		floor_mesh.radial_segments = 36
		var floor_inst := MeshInstance3D.new()
		floor_inst.name = "CavernFloor"
		floor_inst.mesh = floor_mesh
		floor_inst.position = Vector3(0.0, -0.34, 0.0)
		floor_inst.material_override = soil_floor_mat
		diorama.add_child(floor_inst)

	# 洞穴核心柔和暖灯（严格约束半径在洞窟内部，柔和照亮泥土剖面壁而绝不向上穿模照亮地表）
	var cave_light := OmniLight3D.new()
	cave_light.name = "CavernWarmLight"
	cave_light.position = Vector3(0.0, 0.22, 1.55)
	cave_light.light_color = Color("#FFB868")
	cave_light.light_energy = 0.78
	cave_light.omni_range = 3.45
	cave_light.omni_attenuation = 2.15
	cave_light.shadow_enabled = false
	diorama.add_child(cave_light)
	_cavern_warm_light = cave_light
	set_atmosphere_night_factor(_atmosphere_night_factor)


## 供 AtmosphereManager 同步昼夜草地冷月色、水桥夜暗度与洞穴暖灯，彻底解决黑夜荧光草与亮青水面割裂
func set_atmosphere_night_factor(night_factor: float) -> void:
	_atmosphere_night_factor = clampf(night_factor, 0.0, 1.0)
	var grass_tint: Color = Color(1.0, 1.0, 1.0).lerp(Color(0.58, 0.70, 0.92), _atmosphere_night_factor)
	if _top_cap_mat is StandardMaterial3D:
		var tm := _top_cap_mat as StandardMaterial3D
		tm.albedo_color = Color(
			_top_cap_base_color.r * grass_tint.r,
			_top_cap_base_color.g * grass_tint.g,
			_top_cap_base_color.b * grass_tint.b,
			_top_cap_base_color.a
		)
	if _moss_skirt_mat != null:
		_moss_skirt_mat.albedo_color = Color(
			_moss_skirt_base_color.r * grass_tint.r,
			_moss_skirt_base_color.g * grass_tint.g,
			_moss_skirt_base_color.b * grass_tint.b,
			_moss_skirt_base_color.a
		)
	if _water_bridge_mat is ShaderMaterial:
		(_water_bridge_mat as ShaderMaterial).set_shader_parameter("night_dim", _atmosphere_night_factor)
	if _water_bed_bridge_mat != null:
		_water_bed_bridge_mat.albedo_color = _water_bed_base_color.lerp(Color("#0F1D38"), _atmosphere_night_factor)
	if _cavern_warm_light != null and is_instance_valid(_cavern_warm_light):
		_cavern_warm_light.light_energy = lerpf(0.78, 0.72, _atmosphere_night_factor)


func _spawn_cell(layer_id: int, coord: Vector2i, ring: int, is_unlocked: bool, locked: bool, elevation: int) -> void:
	var key := HexMath.axial_to_3d(layer_id, coord)
	var container: Node3D = _layer_containers[layer_id] as Node3D
	var world_xz: Vector3 = HexMath.axial_to_world(coord, hex_radius)

	# 微妙有机地形起伏（±0.012），打破平整棋盘感
	var h_rng := RandomNumberGenerator.new()
	h_rng.seed = (coord.x * 73856093) ^ (coord.y * 19349663) ^ 9173
	var organic_y: float = h_rng.randf_range(-0.012, 0.012) if layer_id == LAYER_SURFACE else 0.0

	var tile_root := Node3D.new()
	tile_root.name = "Hex_%d_%d_%d" % [layer_id, coord.x, coord.y]
	tile_root.position = Vector3(world_xz.x, float(elevation) * ELEVATION_STEP_Y, world_xz.z)
	container.add_child(tile_root)

	var body := StaticBody3D.new()
	body.name = "TileBody"
	body.collision_layer = HEX_COLLISION_LAYER
	body.collision_mask = 0
	body.set_meta("hex_coord", coord)
	body.set_meta("hex_layer", layer_id)
	body.set_meta("hex_key", key)
	tile_root.add_child(body)

	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	col.shape = _shared_shape
	col.position = Vector3(0.0, -tile_height * 0.5, 0.0)
	body.add_child(col)

	var visual_ref: Node3D = null
	if layer_id == LAYER_UNDERGROUND:
		# 地下层已有光滑圆盘泥土洞底 CavernFloor，隐藏生硬六边形垫片，仅保留碰撞体与按需柔光格环
		var under_mesh := MeshInstance3D.new()
		under_mesh.name = "UndergroundSlot"
		under_mesh.mesh = _fallback_mesh
		under_mesh.position = Vector3(0.0, -0.22, 0.0)
		under_mesh.scale = Vector3(0.98, 0.72, 0.98)
		under_mesh.material_override = _under_pad_mat
		under_mesh.visible = false
		tile_root.add_child(under_mesh)
		visual_ref = under_mesh
	elif layer_id == LAYER_SKY:
		# 云端物件（白云/热气球/浮空星石）自然凌空漂浮，隐藏生硬六边形垫片（放置态通过奶油柔光环提示）
		var sky_mesh := MeshInstance3D.new()
		sky_mesh.name = "SkySlot"
		sky_mesh.mesh = _fallback_mesh
		sky_mesh.position = Vector3(0.0, -0.05, 0.0)
		sky_mesh.scale = Vector3(0.90, 0.16, 0.90)
		sky_mesh.material_override = _sky_pad_mat
		sky_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sky_mesh.visible = false
		tile_root.add_child(sky_mesh)
		visual_ref = sky_mesh

	var support_holder := Node3D.new()
	support_holder.name = "ElevationSupport"
	tile_root.add_child(support_holder)

	var item_anchor := Node3D.new()
	item_anchor.name = "ItemAnchor"
	item_anchor.position = Vector3.ZERO
	tile_root.add_child(item_anchor)

	var vine_node := _create_overgrowth_vines()
	vine_node.visible = false
	tile_root.add_child(vine_node)

	var overlays: Array[String] = []
	var overlay_nodes: Dictionary = {}
	_cells[key] = {
		"layer": layer_id,
		"q": coord.x,
		"r": coord.y,
		"locked": locked,
		"unlock_ring": ring,
		"is_unlocked": is_unlocked,
		"elevation": elevation,
		"item_id": "",
		"overlays": overlays,
		"moisture": 55.0,
		"overgrowth": 0.0,
		"creature_affinity": 0,
		"cluster_id": null,
		"organic_y": organic_y,
		"visual_scale": 1.0 if is_unlocked else 0.0,
		"mist_scale": 0.0,
		"mist_lift_y": 0.0,
		"mm_index": -1,
		"tile_node": tile_root,
		"tile_body": body,
		"mesh_instance": visual_ref,
		"support_holder": support_holder,
		"item_anchor": item_anchor,
		"vine_node": vine_node,
		"visual_node": null,
		"overlay_nodes": overlay_nodes,
	}


## 构建 61 格地表基座与未解锁迷雾的 GPU Instancing 批处理 MultiMesh（总计 3 个 Draw Call）
func _build_surface_multimeshes() -> void:
	var surface_container: Node3D = _layer_containers.get(LAYER_SURFACE) as Node3D
	if surface_container == null:
		return

	_surface_key_to_idx.clear()
	_surface_idx_keys.clear()
	for coord: Vector2i in get_layer_coords(LAYER_SURFACE):
		_surface_idx_keys.append(HexMath.axial_to_3d(LAYER_SURFACE, coord))
	# 按圈层由内向外排序，使 R=2(19格) 紧凑位于前端，可直接裁剪 MultiMesh.visible_instance_count 省去 42 格隐藏顶点！
	_surface_idx_keys.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		var ra: int = int((_cells[a] as Dictionary)["unlock_ring"])
		var rb: int = int((_cells[b] as Dictionary)["unlock_ring"])
		if ra != rb:
			return ra < rb
		if a.y != b.y:
			return a.y < b.y
		return a.z < b.z
	)
	for idx: int in range(_surface_idx_keys.size()):
		var key: Vector3i = _surface_idx_keys[idx]
		_surface_key_to_idx[key] = idx
		(_cells[key] as Dictionary)["mm_index"] = idx

	var count: int = _surface_idx_keys.size()
	if count <= 0:
		return

	# 1. 地表下层土体 MultiMesh（1.06 无缝咬合）
	var soil_mm := MultiMesh.new()
	soil_mm.transform_format = MultiMesh.TRANSFORM_3D
	soil_mm.use_colors = true
	soil_mm.mesh = _soil_bottom_mesh
	soil_mm.instance_count = count

	_surface_soil_mm = MultiMeshInstance3D.new()
	_surface_soil_mm.name = "SurfaceSoilMultiMesh"
	_surface_soil_mm.multimesh = soil_mm
	_surface_soil_mm.material_override = _soil_bottom_mat
	_surface_soil_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface_container.add_child(_surface_soil_mm)

	# 2. 地表上层青苔草顶 MultiMesh（1.06 无缝咬合，被 soil/water/lush_grass 替换时缩为 0 隐藏）
	var top_mm := MultiMesh.new()
	top_mm.transform_format = MultiMesh.TRANSFORM_3D
	top_mm.use_colors = true
	top_mm.mesh = _top_cap_mesh
	top_mm.instance_count = count

	_surface_top_mm = MultiMeshInstance3D.new()
	_surface_top_mm.name = "SurfaceTopMultiMesh"
	_surface_top_mm.multimesh = top_mm
	_surface_top_mm.material_override = _top_cap_mat
	_surface_top_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface_container.add_child(_surface_top_mm)

	# 3. 外圈未解锁奶白迷雾 MultiMesh（每格 3 团柔云，全部合入 1 个 Draw Call）
	var mist_mm := MultiMesh.new()
	mist_mm.transform_format = MultiMesh.TRANSFORM_3D
	mist_mm.use_colors = false
	mist_mm.mesh = _mist_mesh
	mist_mm.instance_count = count * 3

	_surface_mist_mm = MultiMeshInstance3D.new()
	_surface_mist_mm.name = "SurfaceMistMultiMesh"
	_surface_mist_mm.multimesh = mist_mm
	_surface_mist_mm.material_override = _mist_mat
	_surface_mist_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 常态无活跃破雾动画时关闭显隐，避免每帧白白提交 183 团隐藏迷雾三角形！
	_surface_mist_mm.visible = false
	surface_container.add_child(_surface_mist_mm)

	for i: int in range(count):
		var key: Vector3i = _surface_idx_keys[i]
		var cell: Dictionary = _cells[key] as Dictionary
		var ring: int = int(cell["unlock_ring"])
		var tint_rng := RandomNumberGenerator.new()
		tint_rng.seed = (key.y * 92821) ^ (key.z * 68917) ^ 313
		var v_shift: float = tint_rng.randf_range(-0.035, 0.035)
		var ring_dark: float = clampf(1.0 - float(ring) * ring_tint_step + v_shift, 0.80, 1.04)
		var top_col := Color(ring_dark, minf(1.05, ring_dark * 1.015), ring_dark * 0.98, 1.0)
		var soil_col := Color(ring_dark, ring_dark, ring_dark, 1.0)
		soil_mm.set_instance_color(i, soil_col)
		top_mm.set_instance_color(i, top_col)
		_update_surface_cell_multimesh(key)
	_refresh_surface_visible_counts()


func _refresh_surface_visible_counts() -> void:
	if _surface_soil_mm == null or _surface_top_mm == null:
		return
	var max_active_idx: int = -1
	for i: int in range(_surface_idx_keys.size()):
		var k: Vector3i = _surface_idx_keys[i]
		if bool((_cells[k] as Dictionary)["is_unlocked"]):
			max_active_idx = i
	var vis_cnt: int = max_active_idx + 1
	if _surface_soil_mm.multimesh != null:
		_surface_soil_mm.multimesh.visible_instance_count = vis_cnt
	if _surface_top_mm.multimesh != null:
		_surface_top_mm.multimesh.visible_instance_count = vis_cnt


func _update_surface_cell_multimesh(key: Vector3i) -> void:
	if key.x != LAYER_SURFACE or not _cells.has(key) or not _surface_key_to_idx.has(key):
		return
	var idx: int = int(_surface_key_to_idx[key])
	var cell: Dictionary = _cells[key] as Dictionary
	var tile_node: Node3D = cell["tile_node"] as Node3D
	var base_pos: Vector3 = tile_node.position if tile_node != null else HexMath.axial_to_world(HexMath.key_to_2d(key), hex_radius)
	var organic_y: float = float(cell.get("organic_y", 0.0))
	var v_scale: float = float(cell.get("visual_scale", 1.0)) if bool(cell["is_unlocked"]) else 0.0

	var zero_xf := Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0.0, -100.0, 0.0))

	if _surface_soil_mm != null and _surface_soil_mm.multimesh != null:
		if v_scale <= 0.001:
			_surface_soil_mm.multimesh.set_instance_transform(idx, zero_xf)
		else:
			var s_xz: float = SEAMLESS_TILE_XZ_SCALE * v_scale
			var xf_soil := Transform3D(
				Basis.from_scale(Vector3(s_xz, v_scale, s_xz)),
				base_pos + Vector3(0.0, organic_y, 0.0)
			) * _soil_bottom_local_xf
			_surface_soil_mm.multimesh.set_instance_transform(idx, xf_soil)

	if _surface_top_mm != null and _surface_top_mm.multimesh != null:
		var item_id: String = str(cell["item_id"])
		var hide_cap: bool = TERRAIN_REPLACE_ITEMS.has(item_id) or v_scale <= 0.001
		if hide_cap:
			_surface_top_mm.multimesh.set_instance_transform(idx, zero_xf)
		else:
			var s_xz_t: float = SEAMLESS_TILE_XZ_SCALE * v_scale
			var xf_top := Transform3D(
				Basis.from_scale(Vector3(s_xz_t, v_scale, s_xz_t)),
				base_pos + Vector3(0.0, organic_y, 0.0)
			) * _top_cap_local_xf
			_surface_top_mm.multimesh.set_instance_transform(idx, xf_top)

	if _surface_mist_mm != null and _surface_mist_mm.multimesh != null:
		var m_scale: float = float(cell.get("mist_scale", 0.0))
		var m_lift: float = float(cell.get("mist_lift_y", 0.0))
		var offsets: Array[Vector3] = [
			Vector3(0.0, 0.18, 0.0),
			Vector3(-0.36, 0.10, 0.24),
			Vector3(0.34, 0.12, -0.22),
		]
		var puff_scales: Array[float] = [1.08, 0.76, 0.72]
		for p_idx: int in range(3):
			var mi: int = idx * 3 + p_idx
			if m_scale <= 0.001:
				_surface_mist_mm.multimesh.set_instance_transform(mi, zero_xf)
			else:
				var ps: float = puff_scales[p_idx] * m_scale
				var xf_m := Transform3D(
					Basis.from_scale(Vector3(ps, ps * 0.66, ps)),
					base_pos + offsets[p_idx] + Vector3(0.0, m_lift, 0.0)
				)
				_surface_mist_mm.multimesh.set_instance_transform(mi, xf_m)


## 构建按需柔光显格 MultiMesh（平时 Alpha=0 完全隐藏，放置态淡入奶油光环）
func _build_grid_overlay_multimesh() -> void:
	if _grid_overlay_mm != null and is_instance_valid(_grid_overlay_mm):
		_grid_overlay_mm.queue_free()

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = false
	mm.mesh = _grid_overlay_mesh
	mm.instance_count = maxi(1, _cells.size())

	_grid_overlay_mm = MultiMeshInstance3D.new()
	_grid_overlay_mm.name = "OnDemandGridOverlayMultiMesh"
	_grid_overlay_mm.multimesh = mm
	_grid_overlay_mm.material_override = _grid_overlay_mat
	_grid_overlay_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grid_overlay_mm.visible = _grid_overlay_alpha > 0.005
	add_child(_grid_overlay_mm)
	_refresh_grid_overlay_instances()


func _refresh_grid_overlay_instances() -> void:
	if _grid_overlay_mm == null or _grid_overlay_mm.multimesh == null:
		return
	var mm: MultiMesh = _grid_overlay_mm.multimesh
	var zero_xf := Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), Vector3(0.0, -100.0, 0.0))
	var layer_y: float = float(LAYER_BASE_Y.get(focused_layer, 0.0))
	var i: int = 0
	for key_var: Variant in _cells.keys():
		if i >= mm.instance_count:
			break
		var k: Vector3i = key_var as Vector3i
		var cell: Dictionary = _cells[k] as Dictionary
		var valid: bool = (
			int(cell["layer"]) == focused_layer
			and unlocked_layers.has(focused_layer)
			and bool(cell["is_unlocked"])
			and not bool(cell["locked"])
		)
		if valid:
			var tn: Node3D = cell["tile_node"] as Node3D
			var pos: Vector3 = tn.position + Vector3(0.0, layer_y + 0.024, 0.0) if tn != null else Vector3.ZERO
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
		else:
			mm.set_instance_transform(i, zero_xf)
		i += 1
	while i < mm.instance_count:
		mm.set_instance_transform(i, zero_xf)
		i += 1


## 按需显隐柔光六边形网格提示（观赏/拍照/照料模式 Alpha=0，放置模式淡入 Alpha=0.45）
func set_placement_grid_visible(show: bool, duration: float = 0.22) -> void:
	var target_alpha: float = GRID_OVERLAY_VISIBLE_ALPHA if show else 0.0
	_animate_grid_overlay_alpha(target_alpha, duration)


## 物件落位后 0.3s 自动淡出柔和网格线，恢复无痕微缩景观
func fade_out_placement_grid_after_place(duration: float = 0.30) -> void:
	_animate_grid_overlay_alpha(0.0, duration)


func get_placement_grid_alpha() -> float:
	return _grid_overlay_alpha


func get_surface_multimesh_count() -> int:
	var n: int = 0
	if _surface_soil_mm != null and is_instance_valid(_surface_soil_mm):
		n += 1
	if _surface_top_mm != null and is_instance_valid(_surface_top_mm):
		n += 1
	if _surface_mist_mm != null and is_instance_valid(_surface_mist_mm):
		n += 1
	if _grid_overlay_mm != null and is_instance_valid(_grid_overlay_mm):
		n += 1
	return n


func _animate_grid_overlay_alpha(target_alpha: float, duration: float) -> void:
	if _grid_overlay_tween != null and _grid_overlay_tween.is_valid():
		_grid_overlay_tween.kill()

	if target_alpha > 0.005:
		_refresh_grid_overlay_instances()
		if _grid_overlay_mm != null:
			_grid_overlay_mm.visible = true

	if duration <= 0.001:
		_set_grid_overlay_alpha_immediate(target_alpha)
		return

	_grid_overlay_tween = create_tween()
	_grid_overlay_tween.tween_method(_set_grid_overlay_alpha_immediate, _grid_overlay_alpha, target_alpha, duration)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_grid_overlay_alpha_immediate(a: float) -> void:
	_grid_overlay_alpha = clampf(a, 0.0, 1.0)
	if _grid_overlay_mat != null:
		_grid_overlay_mat.albedo_color = Color(1.0, 0.96, 0.86, _grid_overlay_alpha)
	if _grid_overlay_mm != null:
		_grid_overlay_mm.visible = _grid_overlay_alpha > 0.005


## 动态生成同海拔相邻水格的连续水面衔接片（合批为 2 个 MultiMesh = 仅 2 Draw Calls）
func _rebuild_water_bridges() -> void:
	_water_bridge_count = 0
	if _water_bridge_container == null or not is_instance_valid(_water_bridge_container):
		return

	var seen_pairs: Dictionary = {}
	var top_xfs: Array[Transform3D] = []
	var bed_xfs: Array[Transform3D] = []
	var top_local := Transform3D(Basis.IDENTITY, Vector3(0.0, -0.056, 0.0))
	var bed_local := Transform3D(Basis.IDENTITY, Vector3(0.0, -0.103, 0.0))

	for coord: Vector2i in get_layer_coords(LAYER_SURFACE):
		var ka := HexMath.axial_to_3d(LAYER_SURFACE, coord)
		if not is_cell_unlocked_3d(ka):
			continue
		var item_a: String = get_item_id_3d(ka)
		if not WATER_FUSION_ITEMS.has(item_a):
			continue
		var elev_a: int = get_elevation_3d(ka)

		for nb: Vector2i in HexMath.get_neighbors(coord, grid_radius):
			var kb := HexMath.axial_to_3d(LAYER_SURFACE, nb)
			if not has_cell_3d(kb) or not is_cell_unlocked_3d(kb):
				continue
			if not WATER_FUSION_ITEMS.has(get_item_id_3d(kb)):
				continue
			if get_elevation_3d(kb) != elev_a:
				continue

			# 无向边去重
			var pair_key: String = "%d,%d|%d,%d" % [coord.x, coord.y, nb.x, nb.y]
			var rev_key: String = "%d,%d|%d,%d" % [nb.x, nb.y, coord.x, coord.y]
			if seen_pairs.has(pair_key) or seen_pairs.has(rev_key):
				continue
			seen_pairs[pair_key] = true

			var p_a: Vector3 = HexMath.axial_to_world(coord, hex_radius)
			var p_b: Vector3 = HexMath.axial_to_world(nb, hex_radius)
			var mid: Vector3 = (p_a + p_b) * 0.5
			var dir: Vector3 = (p_b - p_a).normalized()
			var base_y: float = float(elev_a) * ELEVATION_STEP_Y
			var bridge_xf := Transform3D(Basis.looking_at(dir, Vector3.UP), Vector3(mid.x, base_y, mid.z))

			top_xfs.append(bridge_xf * top_local)
			bed_xfs.append(bridge_xf * bed_local)
			_water_bridge_count += 1

	if _water_bridge_top_mm == null or not is_instance_valid(_water_bridge_top_mm):
		var tmm := MultiMesh.new()
		tmm.transform_format = MultiMesh.TRANSFORM_3D
		tmm.mesh = _water_bridge_mesh
		_water_bridge_top_mm = MultiMeshInstance3D.new()
		_water_bridge_top_mm.name = "WaterBridgeTopMultiMesh"
		_water_bridge_top_mm.multimesh = tmm
		_water_bridge_top_mm.material_override = _water_bridge_mat
		_water_bridge_top_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_water_bridge_container.add_child(_water_bridge_top_mm)

	if _water_bridge_bed_mm == null or not is_instance_valid(_water_bridge_bed_mm):
		var bmm := MultiMesh.new()
		bmm.transform_format = MultiMesh.TRANSFORM_3D
		bmm.mesh = _water_bed_bridge_mesh
		_water_bridge_bed_mm = MultiMeshInstance3D.new()
		_water_bridge_bed_mm.name = "WaterBridgeBedMultiMesh"
		_water_bridge_bed_mm.multimesh = bmm
		_water_bridge_bed_mm.material_override = _water_bed_bridge_mat
		_water_bridge_bed_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_water_bridge_container.add_child(_water_bridge_bed_mm)

	_apply_transforms_to_multimesh(_water_bridge_top_mm, top_xfs)
	_apply_transforms_to_multimesh(_water_bridge_bed_mm, bed_xfs)


func _apply_transforms_to_multimesh(mmi: MultiMeshInstance3D, xfs: Array[Transform3D]) -> void:
	if mmi == null or mmi.multimesh == null:
		return
	var mm: MultiMesh = mmi.multimesh
	var cnt: int = xfs.size()
	if cnt <= 0:
		mmi.visible = false
		return
	if mm.instance_count != cnt:
		mm.instance_count = cnt
	for i: int in range(cnt):
		mm.set_instance_transform(i, xfs[i])
	mm.visible_instance_count = cnt
	mmi.visible = true


func get_water_bridge_count() -> int:
	return _water_bridge_count


func _create_overgrowth_vines() -> Node3D:
	var root := Node3D.new()
	root.name = "OvergrowthVines"
	var pts: Array[Vector3] = [
		Vector3(-0.56, 0.08, 0.34),
		Vector3(0.54, 0.07, -0.32),
		Vector3(0.18, 0.09, 0.56),
		Vector3(-0.28, 0.08, -0.52),
	]
	for p: Vector3 in pts:
		var mi := MeshInstance3D.new()
		mi.mesh = _vine_mesh
		mi.position = p
		mi.scale = Vector3(1.15, 0.75, 1.05)
		mi.material_override = _vine_mat
		root.add_child(mi)
	return root


func set_unlocked_layers(layers: Array[int]) -> void:
	unlocked_layers = layers.duplicate()
	if not unlocked_layers.has(LAYER_SURFACE):
		unlocked_layers.append(LAYER_SURFACE)
	_refresh_layer_visibility()
	_refresh_grid_overlay_instances()


func unlock_layer(layer_id: int) -> bool:
	if unlocked_layers.has(layer_id):
		return false
	unlocked_layers.append(layer_id)
	_refresh_layer_visibility()
	_refresh_grid_overlay_instances()
	return true


func is_layer_unlocked(layer_id: int) -> bool:
	return unlocked_layers.has(layer_id)


func set_focused_layer(layer_id: int) -> void:
	focused_layer = layer_id
	_refresh_layer_visibility()
	_refresh_grid_overlay_instances()


## 供 SaveManager 直接同步扩圈半径与已解锁层级（无动画）
func restore_expansion_state(target_radius: int, layers: Array[int]) -> void:
	var r_clamped: int = clampi(target_radius, 2, max_surface_radius)
	unlocked_radius = r_clamped
	for k: Vector3i in get_all_keys_3d():
		if k.x == LAYER_SURFACE:
			var ring: int = HexMath.hex_distance(Vector2i.ZERO, HexMath.key_to_2d(k))
			var should_unlock: bool = (not use_expansion_mode) or (ring <= r_clamped)
			var cell: Dictionary = _cells[k] as Dictionary
			cell["is_unlocked"] = should_unlock
			cell["visual_scale"] = 1.0 if should_unlock else 0.0
			cell["mist_scale"] = 0.0
			cell["mist_lift_y"] = 0.0
			_update_surface_cell_multimesh(k)
	_refresh_surface_visible_counts()
	set_unlocked_layers(layers)


func _refresh_layer_visibility() -> void:
	for layer_id: int in [LAYER_UNDERGROUND, LAYER_SURFACE, LAYER_SKY]:
		if not _layer_containers.has(layer_id):
			continue
		var c: Node3D = _layer_containers[layer_id] as Node3D
		c.visible = unlocked_layers.has(layer_id)

	for key_var: Variant in _cells.keys():
		var cell: Dictionary = _cells[key_var] as Dictionary
		var l_id: int = int(cell["layer"])
		var body: StaticBody3D = cell.get("tile_body") as StaticBody3D
		if body != null:
			var layer_ok: bool = (l_id == focused_layer) and unlocked_layers.has(l_id)
			var unlocked_ok: bool = bool(cell["is_unlocked"])
			body.collision_layer = HEX_COLLISION_LAYER if (layer_ok and unlocked_ok) else 0


## 破雾解锁指定地表格子（驱动 GPU Instanced 基座弹出 + 迷雾升散）
func unlock_cell_3d(key: Vector3i, animate: bool = true) -> bool:
	if not _cells.has(key):
		return false
	var cell: Dictionary = _cells[key] as Dictionary
	if bool(cell["is_unlocked"]):
		return false
	cell["is_unlocked"] = true
	var ring: int = int(cell["unlock_ring"])
	if int(cell["layer"]) == LAYER_SURFACE and ring > unlocked_radius:
		unlocked_radius = ring

	if int(cell["layer"]) == LAYER_SURFACE:
		_refresh_surface_visible_counts()
		if animate:
			if _surface_mist_mm != null:
				_surface_mist_mm.visible = true
			cell["visual_scale"] = 0.22
			cell["mist_scale"] = 1.0
			cell["mist_lift_y"] = 0.0
			_update_surface_cell_multimesh(key)

			var tw := create_tween()
			tw.set_parallel(true)
			tw.tween_method(func(s: float) -> void:
				if _cells.has(key):
					(_cells[key] as Dictionary)["visual_scale"] = s
					_update_surface_cell_multimesh(key)
			, 0.22, 1.0, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_method(func(m: float) -> void:
				if _cells.has(key):
					(_cells[key] as Dictionary)["mist_scale"] = m
					_update_surface_cell_multimesh(key)
			, 1.0, 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_method(func(ly: float) -> void:
				if _cells.has(key):
					(_cells[key] as Dictionary)["mist_lift_y"] = ly
					_update_surface_cell_multimesh(key)
			, 0.0, 0.72, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.chain().tween_callback(func() -> void:
				_refresh_mist_visibility()
			)
		else:
			cell["visual_scale"] = 1.0
			cell["mist_scale"] = 0.0
			cell["mist_lift_y"] = 0.0
			_update_surface_cell_multimesh(key)

	_refresh_layer_visibility()
	_refresh_grid_overlay_instances()
	tile_unlocked_3d.emit(key)
	return true


func _refresh_mist_visibility() -> void:
	if _surface_mist_mm == null:
		return
	var any_active: bool = false
	for k: Vector3i in _surface_idx_keys:
		if float((_cells[k] as Dictionary).get("mist_scale", 0.0)) > 0.01:
			any_active = true
			break
	_surface_mist_mm.visible = any_active


func has_cell(coord: Vector2i) -> bool:
	return _cells.has(HexMath.axial_to_3d(LAYER_SURFACE, coord))


func has_cell_3d(key: Vector3i) -> bool:
	return _cells.has(key)


func is_cell_unlocked_3d(key: Vector3i) -> bool:
	if not _cells.has(key):
		return false
	return bool((_cells[key] as Dictionary)["is_unlocked"])


func is_cell_locked_obstacle_3d(key: Vector3i) -> bool:
	if not _cells.has(key):
		return false
	return bool((_cells[key] as Dictionary)["locked"])


func get_all_coords() -> Array[Vector2i]:
	return get_layer_coords(LAYER_SURFACE)


func get_layer_coords(layer_id: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for key_var: Variant in _cells.keys():
		var k: Vector3i = key_var as Vector3i
		if k.x == layer_id:
			result.append(HexMath.key_to_2d(k))
	return result


func get_all_keys_3d() -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	for key_var: Variant in _cells.keys():
		result.append(key_var as Vector3i)
	return result


func get_unlocked_surface_count() -> int:
	var n: int = 0
	for key_var: Variant in _cells.keys():
		var k: Vector3i = key_var as Vector3i
		if k.x == LAYER_SURFACE and bool((_cells[k] as Dictionary)["is_unlocked"]):
			n += 1
	return n


func get_cell_state(coord: Vector2i) -> Dictionary:
	return get_cell_state_3d(HexMath.axial_to_3d(LAYER_SURFACE, coord))


func get_cell_state_3d(key: Vector3i) -> Dictionary:
	if not _cells.has(key):
		return {}
	var cell: Dictionary = _cells[key] as Dictionary
	var overlays_copy: Array[String] = []
	for item: Variant in (cell["overlays"] as Array):
		overlays_copy.append(str(item))
	return {
		"layer": int(cell["layer"]),
		"q": int(cell["q"]),
		"r": int(cell["r"]),
		"locked": bool(cell["locked"]),
		"unlock_ring": int(cell["unlock_ring"]),
		"is_unlocked": bool(cell["is_unlocked"]),
		"elevation": int(cell["elevation"]),
		"item_id": str(cell["item_id"]),
		"overlays": overlays_copy,
		"moisture": float(cell["moisture"]),
		"overgrowth": float(cell["overgrowth"]),
		"creature_affinity": int(cell["creature_affinity"]),
		"cluster_id": cell["cluster_id"],
	}


func get_tile_world_top(coord: Vector2i) -> Vector3:
	return get_tile_world_top_3d(HexMath.axial_to_3d(LAYER_SURFACE, coord))


func get_tile_world_top_3d(key: Vector3i) -> Vector3:
	if _cells.has(key):
		var tn: Node3D = (_cells[key] as Dictionary)["tile_node"] as Node3D
		if tn != null and is_instance_valid(tn):
			return tn.global_position
	var base_y: float = float(LAYER_BASE_Y.get(key.x, 0.0))
	var xz: Vector3 = HexMath.axial_to_world(HexMath.key_to_2d(key), hex_radius)
	return to_global(Vector3(xz.x, base_y, xz.z))


func get_item_anchor(coord: Vector2i) -> Node3D:
	return get_item_anchor_3d(HexMath.axial_to_3d(LAYER_SURFACE, coord))


func get_item_anchor_3d(key: Vector3i) -> Node3D:
	if not _cells.has(key):
		return null
	return (_cells[key] as Dictionary)["item_anchor"] as Node3D


func get_item_visual_3d(key: Vector3i) -> Node3D:
	if not _cells.has(key):
		return null
	var v: Variant = (_cells[key] as Dictionary).get("visual_node")
	if v is Node3D and is_instance_valid(v):
		return v as Node3D
	return null


func get_item_id(coord: Vector2i) -> String:
	return get_item_id_3d(HexMath.axial_to_3d(LAYER_SURFACE, coord))


func get_item_id_3d(key: Vector3i) -> String:
	if not _cells.has(key):
		return ""
	return str((_cells[key] as Dictionary)["item_id"])


func is_cell_empty(coord: Vector2i) -> bool:
	return get_item_id(coord).is_empty()


func has_overlay(coord: Vector2i, overlay_id: String) -> bool:
	return has_overlay_3d(HexMath.axial_to_3d(LAYER_SURFACE, coord), overlay_id)


func has_overlay_3d(key: Vector3i, overlay_id: String) -> bool:
	if not _cells.has(key):
		return false
	return ((_cells[key] as Dictionary)["overlays"] as Array).has(overlay_id)


func get_overlays(coord: Vector2i) -> Array[String]:
	return get_overlays_3d(HexMath.axial_to_3d(LAYER_SURFACE, coord))


func get_overlays_3d(key: Vector3i) -> Array[String]:
	var result: Array[String] = []
	if not _cells.has(key):
		return result
	for ov: Variant in ((_cells[key] as Dictionary)["overlays"] as Array):
		result.append(str(ov))
	return result


func get_elevation_3d(key: Vector3i) -> int:
	if not _cells.has(key):
		return 0
	return int((_cells[key] as Dictionary)["elevation"])


func set_elevation_3d(key: Vector3i, elev: int, animate: bool = true) -> bool:
	if not _cells.has(key):
		return false
	var cell: Dictionary = _cells[key] as Dictionary
	var old_e: int = int(cell["elevation"])
	var new_e: int = clampi(elev, 0, MAX_ELEVATION)
	if old_e == new_e:
		return false
	cell["elevation"] = new_e

	var tn: Node3D = cell["tile_node"] as Node3D
	var target_y: float = float(new_e) * ELEVATION_STEP_Y
	if animate and tn != null:
		var start_y: float = tn.position.y
		var tw := tn.create_tween()
		tw.tween_method(func(y_val: float) -> void:
			if is_instance_valid(tn):
				tn.position.y = y_val
				_update_surface_cell_multimesh(key)
				_rebuild_elevation_supports_multimesh()
		, start_y, target_y, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(_refresh_grid_overlay_instances)
	elif tn != null:
		tn.position.y = target_y
		_update_surface_cell_multimesh(key)
		_rebuild_elevation_supports_multimesh()
		_refresh_grid_overlay_instances()
	else:
		_rebuild_elevation_supports_multimesh()

	if key.x == LAYER_SURFACE:
		_rebuild_water_bridges()
	tile_elevation_changed.emit(key, new_e, old_e)
	return true


## 将空山坡的海拔向下挖低一层（3 -> 2 -> 1 -> 0）
func lower_elevation_3d(key: Vector3i, animate: bool = true) -> bool:
	if not _cells.has(key) or key.x != LAYER_SURFACE:
		return false
	var cell: Dictionary = _cells[key] as Dictionary
	if bool(cell["locked"]) or not bool(cell["is_unlocked"]):
		return false
	var cur_e: int = int(cell["elevation"])
	if cur_e <= 0:
		return false
	var lowered: bool = set_elevation_3d(key, cur_e - 1, animate)
	if lowered and animate and feedback_manager != null:
		feedback_manager.play_sfx("clear")
		feedback_manager.trigger_haptic(14)
	return lowered


## 扩圈时让地下泥土剖面外径与瓶身同步放大，始终紧贴玻璃内壁
func sync_underground_diorama_scale(scale_xz: float) -> void:
	if _underground_diorama_node != null and is_instance_valid(_underground_diorama_node):
		_underground_diorama_node.scale = Vector3(scale_xz, 1.0, scale_xz)


## 全地表堆高支撑柱、青苔垂边与嵌崖圆石合批为 3 个 MultiMeshInstance3D（将 46+ Draw Calls 压至 3 个）
func _rebuild_elevation_supports_multimesh() -> void:
	var surface_container: Node3D = _layer_containers.get(LAYER_SURFACE) as Node3D
	if surface_container == null or not is_instance_valid(surface_container):
		return

	var soil_xfs: Array[Transform3D] = []
	var skirt_xfs: Array[Transform3D] = []
	var pebble_xfs: Array[Transform3D] = []

	for key: Vector3i in _surface_idx_keys:
		var cell: Dictionary = _cells[key] as Dictionary
		var elev: int = int(cell["elevation"])
		if elev <= 0 or not bool(cell["is_unlocked"]):
			continue
		var tn: Node3D = cell["tile_node"] as Node3D
		var base_pos: Vector3 = tn.position if tn != null else HexMath.axial_to_world(HexMath.key_to_2d(key), hex_radius)

		if _moss_rim_mesh != null:
			skirt_xfs.append(Transform3D(Basis.from_scale(Vector3(1.0, 0.48, 1.0)), base_pos + Vector3(0.0, -0.10, 0.0)))

		var p_rng := RandomNumberGenerator.new()
		p_rng.seed = absi(int(cell["q"]) * 7919 + int(cell["r"]) * 6271 + elev * 31)
		for i: int in range(elev):
			var col_y: float = -tile_height - ELEVATION_STEP_Y * (float(i) + 0.5) + 0.08
			soil_xfs.append(Transform3D(Basis.IDENTITY, base_pos + Vector3(0.0, col_y, 0.0)))

			if _cliff_pebble_mesh != null:
				for p_i: int in range(3):
					var ang: float = p_rng.randf() * TAU
					var pos_p: Vector3 = base_pos + Vector3(cos(ang) * 0.98, col_y + p_rng.randf_range(-0.10, 0.10), sin(ang) * 0.98)
					var scl_p := Vector3(p_rng.randf_range(0.75, 1.25), p_rng.randf_range(0.65, 1.0), p_rng.randf_range(0.75, 1.25))
					var b_p: Basis = Basis(Vector3.UP, ang).scaled(scl_p)
					pebble_xfs.append(Transform3D(b_p, pos_p))

	if _elev_soil_mm == null or not is_instance_valid(_elev_soil_mm):
		var smm := MultiMesh.new()
		smm.transform_format = MultiMesh.TRANSFORM_3D
		smm.mesh = _support_mesh
		_elev_soil_mm = MultiMeshInstance3D.new()
		_elev_soil_mm.name = "ElevationSoilMultiMesh"
		_elev_soil_mm.multimesh = smm
		_elev_soil_mm.material_override = _soil_mat
		_elev_soil_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		surface_container.add_child(_elev_soil_mm)

	if _elev_skirt_mm == null or not is_instance_valid(_elev_skirt_mm):
		var kmm := MultiMesh.new()
		kmm.transform_format = MultiMesh.TRANSFORM_3D
		kmm.mesh = _moss_rim_mesh
		_elev_skirt_mm = MultiMeshInstance3D.new()
		_elev_skirt_mm.name = "ElevationSkirtMultiMesh"
		_elev_skirt_mm.multimesh = kmm
		_elev_skirt_mm.material_override = _moss_skirt_mat
		_elev_skirt_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		surface_container.add_child(_elev_skirt_mm)

	if _elev_pebble_mm == null or not is_instance_valid(_elev_pebble_mm):
		var pmm := MultiMesh.new()
		pmm.transform_format = MultiMesh.TRANSFORM_3D
		pmm.mesh = _cliff_pebble_mesh
		_elev_pebble_mm = MultiMeshInstance3D.new()
		_elev_pebble_mm.name = "ElevationPebbleMultiMesh"
		_elev_pebble_mm.multimesh = pmm
		_elev_pebble_mm.material_override = _cliff_pebble_mat
		_elev_pebble_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		surface_container.add_child(_elev_pebble_mm)

	_apply_transforms_to_multimesh(_elev_soil_mm, soil_xfs)
	_apply_transforms_to_multimesh(_elev_skirt_mm, skirt_xfs)
	_apply_transforms_to_multimesh(_elev_pebble_mm, pebble_xfs)


func get_moisture_3d(key: Vector3i) -> float:
	if not _cells.has(key):
		return 0.0
	return float((_cells[key] as Dictionary)["moisture"])


func set_moisture_3d(key: Vector3i, value: float) -> void:
	if not _cells.has(key):
		return
	var cell: Dictionary = _cells[key] as Dictionary
	var clamped: float = clampf(value, 0.0, 100.0)
	if not is_equal_approx(float(cell["moisture"]), clamped):
		cell["moisture"] = clamped
		tile_moisture_changed.emit(key, clamped)


func get_overgrowth_3d(key: Vector3i) -> float:
	if not _cells.has(key):
		return 0.0
	return float((_cells[key] as Dictionary)["overgrowth"])


func set_overgrowth_3d(key: Vector3i, value: float) -> void:
	if not _cells.has(key):
		return
	var cell: Dictionary = _cells[key] as Dictionary
	var clamped: float = clampf(value, 0.0, 100.0)
	if not is_equal_approx(float(cell["overgrowth"]), clamped):
		cell["overgrowth"] = clamped
		var vine: Node3D = cell.get("vine_node") as Node3D
		if vine != null:
			vine.visible = clamped >= 70.0 and not str(cell["item_id"]).is_empty()
		tile_overgrowth_changed.emit(key, clamped)


func get_creature_affinity_3d(key: Vector3i) -> int:
	if not _cells.has(key):
		return 0
	return int((_cells[key] as Dictionary)["creature_affinity"])


func add_creature_affinity_3d(key: Vector3i, delta: int) -> int:
	if not _cells.has(key):
		return 0
	var cell: Dictionary = _cells[key] as Dictionary
	var next_val: int = clampi(int(cell["creature_affinity"]) + delta, 0, 5)
	cell["creature_affinity"] = next_val
	creature_affinity_changed.emit(key, next_val)
	return next_val


func get_cluster_id_3d(key: Vector3i) -> Variant:
	if not _cells.has(key):
		return null
	return (_cells[key] as Dictionary)["cluster_id"]


func set_cluster_id_3d(key: Vector3i, cid: Variant) -> void:
	if _cells.has(key):
		(_cells[key] as Dictionary)["cluster_id"] = cid


func _coord_seed_for_key(key: Vector3i) -> int:
	return absi((key.x + 7) * 10007 + (key.y + 31) * 73856093 + (key.z + 31) * 19349663)


## 2D 便捷包装（操作地表层 layer = 0）
func place_item(coord: Vector2i, item_id: String, animate: bool = true, emit_events: bool = true) -> bool:
	return place_item_3d(HexMath.axial_to_3d(LAYER_SURFACE, coord), item_id, animate, emit_events)


func place_item_3d(
	key: Vector3i,
	item_id: String,
	animate: bool = true,
	emit_events: bool = true,
	ignore_lock: bool = false
) -> bool:
	if not _cells.has(key):
		push_warning("[GridManager] Invalid 3D key for place_item: %s" % str(key))
		return false
	if item_database == null or not item_database.has_item(item_id):
		push_warning("[GridManager] Unknown item_id: %s" % item_id)
		return false

	var cell: Dictionary = _cells[key] as Dictionary
	if not ignore_lock and bool(cell["locked"]):
		return false
	if not ignore_lock and not bool(cell["is_unlocked"]):
		return false

	var prev_item_id: String = str(cell["item_id"])
	if prev_item_id == item_id:
		if emit_events:
			interact_cell_3d(key)
		return false

	if not prev_item_id.is_empty():
		_detach_cell_visuals(cell, animate, false)

	var item_data: Dictionary = item_database.get_item(item_id)
	var visual: Node3D = ItemVisualFactory.create_item_visual(item_data, _coord_seed_for_key(key))
	var anchor: Node3D = cell["item_anchor"] as Node3D
	anchor.add_child(visual)
	_bind_ambient_motion(visual, key, false)

	cell["item_id"] = item_id
	cell["visual_node"] = visual
	cell["cluster_id"] = null
	cell["overgrowth"] = 0.0
	var vine: Node3D = cell.get("vine_node") as Node3D
	if vine != null:
		vine.visible = false
	(cell["overlays"] as Array).clear()
	(cell["overlay_nodes"] as Dictionary).clear()
	_update_surface_cell_multimesh(key)

	if item_id == "water" or item_id == "forest_lake":
		cell["moisture"] = 100.0

	if key.x == LAYER_SURFACE and (WATER_FUSION_ITEMS.has(item_id) or WATER_FUSION_ITEMS.has(prev_item_id)):
		_rebuild_water_bridges()

	if animate and feedback_manager != null:
		feedback_manager.play_place_pop(visual)

	if emit_events:
		print("[GridManager] Placed '%s' at L%d(%d, %d) (replaced: '%s')" % [
			item_id, key.x, key.y, key.z, prev_item_id
		])
		item_placed_3d.emit(key, item_id, prev_item_id)
		if key.x == LAYER_SURFACE:
			item_placed.emit(HexMath.key_to_2d(key), item_id, prev_item_id)
	return true


func transform_item(coord: Vector2i, new_item_id: String, animate: bool = true) -> bool:
	return transform_item_3d(HexMath.axial_to_3d(LAYER_SURFACE, coord), new_item_id, animate)


func transform_item_3d(key: Vector3i, new_item_id: String, animate: bool = true) -> bool:
	if not _cells.has(key):
		return false
	if item_database == null or not item_database.has_item(new_item_id):
		push_warning("[GridManager] Unknown transform result_id: %s" % new_item_id)
		return false

	var cell: Dictionary = _cells[key] as Dictionary
	var old_item_id: String = str(cell["item_id"])
	if old_item_id.is_empty() or old_item_id == new_item_id:
		return false

	_detach_cell_visuals(cell, animate, false)

	var item_data: Dictionary = item_database.get_item(new_item_id)
	var visual: Node3D = ItemVisualFactory.create_item_visual(item_data, _coord_seed_for_key(key))
	var anchor: Node3D = cell["item_anchor"] as Node3D
	anchor.add_child(visual)
	_bind_ambient_motion(visual, key, false)

	cell["item_id"] = new_item_id
	cell["visual_node"] = visual
	(cell["overlays"] as Array).clear()
	(cell["overlay_nodes"] as Dictionary).clear()
	_update_surface_cell_multimesh(key)

	if key.x == LAYER_SURFACE and (WATER_FUSION_ITEMS.has(new_item_id) or WATER_FUSION_ITEMS.has(old_item_id)):
		_rebuild_water_bridges()

	if animate and feedback_manager != null:
		feedback_manager.play_transform_pop(visual)

	print("[GridManager] Transformed L%d(%d, %d): '%s' -> '%s'" % [
		key.x, key.y, key.z, old_item_id, new_item_id
	])
	item_transformed_3d.emit(key, new_item_id, old_item_id)
	if key.x == LAYER_SURFACE:
		item_transformed.emit(HexMath.key_to_2d(key), new_item_id, old_item_id)
	return true


func add_overlay(coord: Vector2i, overlay_id: String, animate: bool = true, emit_events: bool = true) -> bool:
	return add_overlay_3d(HexMath.axial_to_3d(LAYER_SURFACE, coord), overlay_id, animate, emit_events)


func add_overlay_3d(key: Vector3i, overlay_id: String, animate: bool = true, emit_events: bool = true) -> bool:
	if not _cells.has(key):
		return false
	if item_database == null or not item_database.has_item(overlay_id):
		push_warning("[GridManager] Unknown overlay_id: %s" % overlay_id)
		return false

	var cell: Dictionary = _cells[key] as Dictionary
	if str(cell["item_id"]).is_empty():
		return false

	var overlays: Array = cell["overlays"] as Array
	if overlays.has(overlay_id):
		return false

	var overlay_data: Dictionary = item_database.get_item(overlay_id)
	var ov_visual: Node3D = ItemVisualFactory.create_item_visual(overlay_data, _coord_seed_for_key(key))
	var base_item_id: String = str(cell["item_id"])
	# 根据底座物件精准微调叠加萌宠落位，确保零穿模并自然面向观赏镜头
	if overlay_id == "star_owl" and base_item_id == "sky_island":
		ov_visual.position = Vector3(0.0, 0.56, 0.0)
	elif overlay_id == "mole" and base_item_id == "root_burrow":
		ov_visual.position = Vector3(0.0, 0.0, 0.36)
	elif overlay_id == "frog" and base_item_id == "forest_lake":
		ov_visual.position = Vector3(0.0, 0.01, 0.28)
	elif overlay_id == "cat" and base_item_id == "cabin":
		ov_visual.position = Vector3(0.0, 0.0, 0.52)
	var anchor: Node3D = cell["item_anchor"] as Node3D
	anchor.add_child(ov_visual)
	_bind_ambient_motion(ov_visual, key, true)

	overlays.append(overlay_id)
	(cell["overlay_nodes"] as Dictionary)[overlay_id] = ov_visual

	if animate and feedback_manager != null:
		feedback_manager.play_overlay_pop(ov_visual)

	if emit_events:
		print("[GridManager] Added overlay '%s' at L%d(%d, %d)" % [overlay_id, key.x, key.y, key.z])
		overlay_added_3d.emit(key, overlay_id)
		if key.x == LAYER_SURFACE:
			overlay_added.emit(HexMath.key_to_2d(key), overlay_id)
	return true


func count_item_everywhere(item_or_overlay_id: String) -> int:
	var total: int = 0
	for key_var: Variant in _cells.keys():
		var cell: Dictionary = _cells[key_var] as Dictionary
		if str(cell["item_id"]) == item_or_overlay_id:
			total += 1
		if (cell["overlays"] as Array).has(item_or_overlay_id):
			total += 1
	return total


func export_grid_state() -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	for key_var: Variant in _cells.keys():
		var cell: Dictionary = _cells[key_var] as Dictionary
		var item_id: String = str(cell["item_id"])
		var elev: int = int(cell["elevation"])
		var locked: bool = bool(cell["locked"])
		if item_id.is_empty() and elev == 0 and not locked:
			continue
		snapshot.append({
			"layer": int(cell["layer"]),
			"q": int(cell["q"]),
			"r": int(cell["r"]),
			"unlock_ring": int(cell["unlock_ring"]),
			"is_unlocked": bool(cell["is_unlocked"]),
			"locked": locked,
			"elevation": elev,
			"item_id": item_id,
			"overlays": get_overlays_3d(key_var as Vector3i),
			"moisture": float(cell["moisture"]),
			"overgrowth": float(cell["overgrowth"]),
			"creature_affinity": int(cell["creature_affinity"]),
			"cluster_id": cell["cluster_id"],
		})
	return snapshot


## 静默从存档恢复（兼容 v1/v2/v3 格式，缺失字段自动填充默认值）
func import_grid_state(cells_data: Array) -> int:
	clear_all(false, false, false, true)
	var restored_count: int = 0

	for entry: Variant in cells_data:
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		var layer_id: int = int(d.get("layer", LAYER_SURFACE))
		var coord := Vector2i(int(d.get("q", 999)), int(d.get("r", 999)))
		var key := HexMath.axial_to_3d(layer_id, coord)
		if not _cells.has(key):
			continue

		var cell: Dictionary = _cells[key] as Dictionary
		if not bool(cell["is_unlocked"]):
			unlock_cell_3d(key, false)

		var elev: int = clampi(int(d.get("elevation", 0)), 0, MAX_ELEVATION)
		set_elevation_3d(key, elev, false)
		cell["locked"] = bool(d.get("locked", false))
		cell["moisture"] = float(d.get("moisture", 50.0))
		cell["overgrowth"] = float(d.get("overgrowth", 0.0))
		cell["creature_affinity"] = int(d.get("creature_affinity", 0))
		cell["cluster_id"] = d.get("cluster_id", null)

		var item_id: String = str(d.get("item_id", ""))
		if not item_id.is_empty():
			if place_item_3d(key, item_id, false, false, true):
				restored_count += 1
				cell["cluster_id"] = d.get("cluster_id", null)
				cell["overgrowth"] = float(d.get("overgrowth", 0.0))
				var vine: Node3D = cell.get("vine_node") as Node3D
				if vine != null:
					vine.visible = float(cell["overgrowth"]) >= 70.0
				var overlays_val: Variant = d.get("overlays", [])
				if overlays_val is Array:
					for ov_entry: Variant in (overlays_val as Array):
						var ov_id: String = str(ov_entry)
						if not ov_id.is_empty():
							add_overlay_3d(key, ov_id, false, false)

	_rebuild_water_bridges()
	_refresh_grid_overlay_instances()
	print("[GridManager] Restored %d cells from save." % restored_count)
	grid_state_restored.emit()
	return restored_count


func clear_item(coord: Vector2i, animate: bool = true, emit_events: bool = true, play_sound: bool = true) -> bool:
	return clear_item_3d(HexMath.axial_to_3d(LAYER_SURFACE, coord), animate, emit_events, play_sound)


func clear_item_3d(
	key: Vector3i,
	animate: bool = true,
	emit_events: bool = true,
	play_sound: bool = true,
	ignore_lock: bool = false
) -> bool:
	if not _cells.has(key):
		return false
	var cell: Dictionary = _cells[key] as Dictionary
	if not ignore_lock and bool(cell["locked"]):
		return false
	var prev_item_id: String = str(cell["item_id"])
	if prev_item_id.is_empty():
		return false

	_detach_cell_visuals(cell, animate, animate and play_sound)
	cell["item_id"] = ""
	cell["cluster_id"] = null
	cell["overgrowth"] = 0.0
	var vine: Node3D = cell.get("vine_node") as Node3D
	if vine != null:
		vine.visible = false
	(cell["overlays"] as Array).clear()
	(cell["overlay_nodes"] as Dictionary).clear()
	_update_surface_cell_multimesh(key)

	if key.x == LAYER_SURFACE and WATER_FUSION_ITEMS.has(prev_item_id):
		_rebuild_water_bridges()

	if emit_events:
		print("[GridManager] Cleared '%s' at L%d(%d, %d)" % [prev_item_id, key.x, key.y, key.z])
		item_cleared_3d.emit(key, prev_item_id)
		if key.x == LAYER_SURFACE:
			item_cleared.emit(HexMath.key_to_2d(key), prev_item_id)
	return true


func clear_all(animate: bool = false, emit_events: bool = true, play_sound: bool = false, reset_elevation: bool = false) -> int:
	var cleared_count: int = 0
	for key_var: Variant in _cells.keys():
		var k: Vector3i = key_var as Vector3i
		var cell: Dictionary = _cells[k] as Dictionary
		if not str(cell["item_id"]).is_empty():
			if clear_item_3d(k, animate, emit_events, false, reset_elevation):
				cleared_count += 1
		if reset_elevation and int(cell["elevation"]) > 0:
			set_elevation_3d(k, 0, false)
	if cleared_count > 0 and play_sound and feedback_manager != null:
		feedback_manager.play_sfx("clear")
		feedback_manager.trigger_haptic(16)
	_rebuild_water_bridges()
	return cleared_count


func interact_cell(coord: Vector2i) -> bool:
	return interact_cell_3d(HexMath.axial_to_3d(LAYER_SURFACE, coord))


func _bind_ambient_motion(visual: Node3D, key: Vector3i, is_overlay: bool) -> void:
	if visual == null:
		return
	var motion: Node = visual.get_node_or_null("AmbientMotion")
	if motion is ItemAmbientMotion:
		(motion as ItemAmbientMotion).bind_grid(self, key, is_overlay)


## 获取指定格子上活动动物（优先伴生动物，其次主格动物）的实时 3D 世界坐标（供心愿气泡/粒子精准跟随）
func get_tile_live_creature_pos_3d(key: Vector3i) -> Vector3:
	if not _cells.has(key):
		return get_tile_world_top_3d(key)
	var cell: Dictionary = _cells[key] as Dictionary
	var overlay_nodes: Dictionary = cell["overlay_nodes"] as Dictionary
	for ov_v: Variant in overlay_nodes.values():
		if ov_v is Node3D and is_instance_valid(ov_v):
			var m_ov: Node = (ov_v as Node3D).get_node_or_null("AmbientMotion")
			if m_ov is ItemAmbientMotion and (m_ov as ItemAmbientMotion).is_animal_motion():
				var p_ov: Vector3 = (m_ov as ItemAmbientMotion).get_live_world_position()
				if p_ov != Vector3.ZERO:
					return p_ov
	var vis: Variant = cell["visual_node"]
	if vis is Node3D and is_instance_valid(vis):
		var m_vis: Node = (vis as Node3D).get_node_or_null("AmbientMotion")
		if m_vis is ItemAmbientMotion and (m_vis as ItemAmbientMotion).is_animal_motion():
			var p_vis: Vector3 = (m_vis as ItemAmbientMotion).get_live_world_position()
			if p_vis != Vector3.ZERO:
				return p_vis
	return get_tile_world_top_3d(key)


## 查找当前恰好漫步到 tile_key 上的小动物归属格（无则返回 x=-999）
func find_roaming_animal_home_at(tile_key: Vector3i) -> Vector3i:
	for k_var: Variant in _cells.keys():
		var hk: Vector3i = k_var as Vector3i
		if hk == tile_key or hk.x != tile_key.x:
			continue
		var cell: Dictionary = _cells[hk] as Dictionary
		var vis: Variant = cell["visual_node"]
		if vis is Node3D and is_instance_valid(vis):
			var m_vis: Node = (vis as Node3D).get_node_or_null("AmbientMotion")
			if m_vis is ItemAmbientMotion and (m_vis as ItemAmbientMotion).is_animal_motion():
				if (m_vis as ItemAmbientMotion).get_current_tile_key() == tile_key:
					return hk
		var overlay_nodes: Dictionary = cell["overlay_nodes"] as Dictionary
		for ov_v: Variant in overlay_nodes.values():
			if ov_v is Node3D and is_instance_valid(ov_v):
				var m_ov: Node = (ov_v as Node3D).get_node_or_null("AmbientMotion")
				if m_ov is ItemAmbientMotion and (m_ov as ItemAmbientMotion).is_animal_motion():
					if (m_ov as ItemAmbientMotion).get_current_tile_key() == tile_key:
						return hk
	return Vector3i(-999, 0, 0)


## 喂食或达成心愿时触发动物大庆祝动作
func trigger_creature_celebrate_3d(key: Vector3i) -> void:
	if not _cells.has(key):
		return
	var cell: Dictionary = _cells[key] as Dictionary
	var vis: Variant = cell["visual_node"]
	if vis is Node3D and is_instance_valid(vis):
		var m: Node = (vis as Node3D).get_node_or_null("AmbientMotion")
		if m is ItemAmbientMotion and (m as ItemAmbientMotion).is_animal_motion():
			(m as ItemAmbientMotion).trigger_excited(true)
	var overlay_nodes: Dictionary = cell["overlay_nodes"] as Dictionary
	for ov_v: Variant in overlay_nodes.values():
		if ov_v is Node3D and is_instance_valid(ov_v):
			var mo: Node = (ov_v as Node3D).get_node_or_null("AmbientMotion")
			if mo is ItemAmbientMotion and (mo as ItemAmbientMotion).is_animal_motion():
				(mo as ItemAmbientMotion).trigger_excited(true)


## 小动物与附近物件互动时，让目标物件产生柔和弹性晃动（仅动 JitterHolder 旋转，绝不干扰植物成长缩放）+ 微粒子反馈
func nudge_prop_visual_3d(key: Vector3i, push_dir_world: Vector3, ambient_vfx: String = "") -> void:
	if not _cells.has(key):
		return
	var cell: Dictionary = _cells[key] as Dictionary
	var vis: Variant = cell["visual_node"]
	if vis is Node3D and is_instance_valid(vis):
		var jitter: Node = (vis as Node3D).get_node_or_null("JitterHolder")
		if jitter is Node3D:
			var j3 := jitter as Node3D
			var base_rot_x: float = float(j3.get_meta("_prop_base_rx", j3.rotation.x))
			var base_rot_z: float = float(j3.get_meta("_prop_base_rz", j3.rotation.z))
			j3.set_meta("_prop_base_rx", base_rot_x)
			j3.set_meta("_prop_base_rz", base_rot_z)
			if j3.has_meta("_prop_nudge_tween"):
				var prev_tw: Variant = j3.get_meta("_prop_nudge_tween")
				if prev_tw is Tween and (prev_tw as Tween).is_valid():
					(prev_tw as Tween).kill()
			var dir2 := Vector2(push_dir_world.x, push_dir_world.z)
			if dir2.length_squared() < 0.001:
				dir2 = Vector2(1.0, 0.0)
			else:
				dir2 = dir2.normalized()
			var tilt_z: float = clampf(-dir2.x * 0.11, -0.12, 0.12)
			var tilt_x: float = clampf(dir2.y * 0.11, -0.12, 0.12)
			var tw: Tween = j3.create_tween()
			j3.set_meta("_prop_nudge_tween", tw)
			tw.tween_property(j3, "rotation:x", base_rot_x + tilt_x, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(j3, "rotation:z", base_rot_z + tilt_z, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(j3, "rotation:x", base_rot_x - tilt_x * 0.45, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.parallel().tween_property(j3, "rotation:z", base_rot_z - tilt_z * 0.45, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(j3, "rotation:x", base_rot_x, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(j3, "rotation:z", base_rot_z, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if not ambient_vfx.is_empty() and feedback_manager != null and feedback_manager.has_method("play_ambient_interact_vfx"):
		feedback_manager.call("play_ambient_interact_vfx", get_tile_world_top_3d(key), ambient_vfx, self)


## 一只小动物向邻格另一只小动物打招呼时，触发对面小伙伴回礼转身轻蹦并在两者中间飘起爱心
func notify_friend_greeting_3d(target_key: Vector3i, from_world_pos: Vector3) -> bool:
	if not _cells.has(target_key):
		return false
	var cell: Dictionary = _cells[target_key] as Dictionary
	var greeted: bool = false
	var friend_pos: Vector3 = get_tile_live_creature_pos_3d(target_key)

	var vis: Variant = cell["visual_node"]
	if vis is Node3D and is_instance_valid(vis):
		var m: Node = (vis as Node3D).get_node_or_null("AmbientMotion")
		if m is ItemAmbientMotion and (m as ItemAmbientMotion).is_animal_motion():
			(m as ItemAmbientMotion).receive_friend_greeting(from_world_pos)
			greeted = true
	if not greeted:
		var overlay_nodes: Dictionary = cell["overlay_nodes"] as Dictionary
		for ov_v: Variant in overlay_nodes.values():
			if ov_v is Node3D and is_instance_valid(ov_v):
				var mo: Node = (ov_v as Node3D).get_node_or_null("AmbientMotion")
				if mo is ItemAmbientMotion and (mo as ItemAmbientMotion).is_animal_motion():
					(mo as ItemAmbientMotion).receive_friend_greeting(from_world_pos)
					greeted = true
					break

	if greeted and feedback_manager != null and feedback_manager.has_method("play_ambient_interact_vfx"):
		var mid_pos: Vector3 = (from_world_pos + friend_pos) * 0.5 + Vector3(0.0, 0.25, 0.0)
		feedback_manager.call("play_ambient_interact_vfx", mid_pos, "friend_heart", self)
	return greeted


func _play_animal_pet_feedback(creature_id: String, world_pos: Vector3) -> void:
	if feedback_manager == null:
		return
	var sfx: String = "cat_purr"
	var vfx: String = "heart_puff"
	match creature_id:
		"frog", "milk_frog":
			sfx = "frog_cute"
			vfx = "water_ripple"
		"bird_nest", "sparrow":
			sfx = "bird_chirp"
			vfx = "star_feathers"
		"mole", "hedgehog", "squirrel":
			sfx = "mole_squeak"
			vfx = "heart_puff"
		"star_owl":
			sfx = "owl_hoot_soft"
			vfx = "star_feathers"
		"aurora_deer", "blue_butterfly", "firefly":
			sfx = "harp_sparkle"
			vfx = "star_feathers"
		_:
			sfx = "cat_purr"
			vfx = "heart_puff"
	feedback_manager.play_sfx(sfx)
	feedback_manager.play_reaction_vfx(world_pos + Vector3(0.0, 0.25, 0.0), vfx, self)
	feedback_manager.trigger_haptic(14)


func interact_cell_3d(key: Vector3i) -> bool:
	if not _cells.has(key):
		return false
	var cell: Dictionary = _cells[key] as Dictionary
	var current_id: String = str(cell["item_id"])
	if current_id.is_empty():
		# 若有邻格漫游的小动物刚好走到这块空草地，点它同样可以抚摸互动！
		var roam_home: Vector3i = find_roaming_animal_home_at(key)
		if roam_home.x != -999:
			return interact_cell_3d(roam_home)
		return false

	var petted_animal_id: String = ""
	var visual: Variant = cell["visual_node"]
	if visual is Node3D and is_instance_valid(visual):
		var v_motion: Node = (visual as Node3D).get_node_or_null("AmbientMotion")
		if current_id == "milk_frog":
			if v_motion is ItemAmbientMotion:
				(v_motion as ItemAmbientMotion).trigger_laugh(3.2)
			if feedback_manager != null:
				feedback_manager.play_tap_bounce(visual as Node3D, false)
				feedback_manager.play_sfx("frog_cute")
		elif v_motion is ItemAmbientMotion and (v_motion as ItemAmbientMotion).is_animal_motion():
			(v_motion as ItemAmbientMotion).trigger_excited(false)
			petted_animal_id = current_id
		elif feedback_manager != null:
			feedback_manager.play_tap_bounce(visual as Node3D, true)

	var overlay_nodes: Dictionary = cell["overlay_nodes"] as Dictionary
	for ov_id_var: Variant in overlay_nodes.keys():
		var ov_id: String = str(ov_id_var)
		var ov_node: Variant = overlay_nodes[ov_id_var]
		if ov_node is Node3D and is_instance_valid(ov_node):
			var ov_motion: Node = (ov_node as Node3D).get_node_or_null("AmbientMotion")
			if ov_motion is ItemAmbientMotion and (ov_motion as ItemAmbientMotion).is_animal_motion():
				(ov_motion as ItemAmbientMotion).trigger_excited(false)
				if petted_animal_id.is_empty():
					petted_animal_id = ov_id
			elif feedback_manager != null:
				feedback_manager.play_tap_bounce(ov_node as Node3D, false)

	if not petted_animal_id.is_empty():
		_play_animal_pet_feedback(petted_animal_id, get_tile_live_creature_pos_3d(key))

	item_interacted_3d.emit(key, current_id)
	if key.x == LAYER_SURFACE:
		item_interacted.emit(HexMath.key_to_2d(key), current_id)
	return true


func _detach_cell_visuals(cell: Dictionary, animate: bool, play_clear_sound: bool) -> void:
	var old_visual: Variant = cell["visual_node"]
	cell["visual_node"] = null
	if old_visual is Node3D and is_instance_valid(old_visual):
		var old_v3 := old_visual as Node3D
		if animate and feedback_manager != null:
			feedback_manager.play_remove_pop(old_v3, play_clear_sound)
		else:
			if old_v3.get_parent() != null:
				old_v3.get_parent().remove_child(old_v3)
			old_v3.queue_free()

	var overlay_nodes: Dictionary = cell["overlay_nodes"] as Dictionary
	for ov_node: Variant in overlay_nodes.values():
		if ov_node is Node3D and is_instance_valid(ov_node):
			var ov_v3 := ov_node as Node3D
			if animate and feedback_manager != null:
				feedback_manager.play_remove_pop(ov_v3, false)
			else:
				if ov_v3.get_parent() != null:
					ov_v3.get_parent().remove_child(ov_v3)
				ov_v3.queue_free()


func _clear_generated_nodes() -> void:
	for c_var: Variant in _layer_containers.values():
		if c_var is Node3D and is_instance_valid(c_var):
			(c_var as Node3D).queue_free()
	_layer_containers.clear()
	_surface_soil_mm = null
	_surface_top_mm = null
	_surface_mist_mm = null
	_water_bridge_container = null
	_water_bridge_top_mm = null
	_water_bridge_bed_mm = null
	_elev_soil_mm = null
	_elev_skirt_mm = null
	_elev_pebble_mm = null
	_cavern_warm_light = null
	_water_bridge_count = 0
	if _grid_overlay_mm != null and is_instance_valid(_grid_overlay_mm):
		_grid_overlay_mm.queue_free()
	_grid_overlay_mm = null


func _find_node_by_name_recursive(node: Node, target_name: String) -> Node3D:
	if node is Node3D and node.name == target_name:
		return node as Node3D
	for ch: Node in node.get_children():
		var found: Node3D = _find_node_by_name_recursive(ch, target_name)
		if found != null:
			return found
	return null


func _get_transform_relative_to(ancestor: Node3D, descendant: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = descendant
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _create_hex_tile_mesh() -> CylinderMesh:
	var mesh := CylinderMesh.new()
	var top_r: float = hex_radius * GLB_TILE_SOURCE_RADIUS
	mesh.top_radius = top_r
	mesh.bottom_radius = top_r * 0.96
	mesh.height = tile_height
	mesh.radial_segments = 6
	mesh.rings = 1
	return mesh


func _create_hex_collision_shape() -> ConvexPolygonShape3D:
	var shape := ConvexPolygonShape3D.new()
	var r: float = hex_radius * tile_gap_scale
	var half_h: float = tile_height * 0.5
	var top_pts: PackedVector3Array = HexMath.get_hex_corners(r, half_h)
	var bot_pts: PackedVector3Array = HexMath.get_hex_corners(r, -half_h)
	var all_pts := PackedVector3Array()
	all_pts.append_array(top_pts)
	all_pts.append_array(bot_pts)
	shape.points = all_pts
	return shape


## 构建按需显格用的柔和奶油六边形光环 + 中心柔光圆点 Mesh
func _create_grid_overlay_mesh() -> ArrayMesh:
	var outer_r: float = hex_radius * 0.93
	var inner_r: float = hex_radius * 0.84
	var outer_pts: PackedVector3Array = HexMath.get_hex_corners(outer_r, 0.0)
	var inner_pts: PackedVector3Array = HexMath.get_hex_corners(inner_r, 0.0)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 柔和六边形细光环
	for i: int in range(6):
		var next_i: int = (i + 1) % 6
		var o0: Vector3 = outer_pts[i]
		var o1: Vector3 = outer_pts[next_i]
		var i0: Vector3 = inner_pts[i]
		var i1: Vector3 = inner_pts[next_i]

		st.set_normal(Vector3.UP)
		st.add_vertex(o0)
		st.add_vertex(o1)
		st.add_vertex(i1)

		st.set_normal(Vector3.UP)
		st.add_vertex(o0)
		st.add_vertex(i1)
		st.add_vertex(i0)

	# 中心柔和引导圆点（8 边小圆）
	var dot_r: float = 0.11
	var dot_segs: int = 8
	for s: int in range(dot_segs):
		var a0: float = float(s) * (TAU / float(dot_segs))
		var a1: float = float(s + 1) * (TAU / float(dot_segs))
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(cos(a0) * dot_r, 0.0, sin(a0) * dot_r))
		st.add_vertex(Vector3(cos(a1) * dot_r, 0.0, sin(a1) * dot_r))

	return st.commit()
