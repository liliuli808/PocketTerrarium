class_name GrowthTickSystem
extends Node

## v2.0 低频生态生长心跳（每 5 秒执行一次）
## - 缓慢蒸发非水源/非瀑布周边的湿润度 moisture
## - 为草地/松树/樱花树积累繁茂度 overgrowth（>= 70 长出可爱藤蔓可修剪掉露珠）
## - 检测湿润花朵杂交（flower_red + flower_white >= 80% -> flower_pink；flower_pink + glow_mushroom >= 85% -> star_rose）

signal hybrid_flower_born(key: Vector3i, result_id: String, rx_id: String)

const TICK_INTERVAL_SEC: float = 5.0
const OVERGROWTH_ITEMS: Array[String] = [
	"lush_grass", "pine", "sakura_tree", "spirit_treehouse",
	"clover", "daisy", "lavender", "willow", "glow_mushroom",
	"maple_tree", "lily_bell", "golden_ginkgo",
	"flower_red", "flower_white", "flower_pink", "star_rose",
]

@export var grid_manager: GridManager
@export var elevation_hydro_system: ElevationHydroSystem
@export var reaction_engine: ReactionEngine
@export var feedback_manager: FeedbackManager
@export var plant_growth_system: PlantGrowthSystem
@export var enabled: bool = true

var _timer: Timer = null


func _ready() -> void:
	_timer = Timer.new()
	_timer.name = "GrowthTickTimer"
	_timer.wait_time = TICK_INTERVAL_SEC
	_timer.autostart = true
	_timer.timeout.connect(_on_tick)
	add_child(_timer)

	if grid_manager != null:
		grid_manager.item_placed_3d.connect(_on_surface_changed)
		grid_manager.item_transformed_3d.connect(_on_surface_changed)
		grid_manager.tile_moisture_changed.connect(_on_moisture_changed)
	if plant_growth_system != null:
		plant_growth_system.plant_matured.connect(_on_plant_matured)


func _on_plant_matured(key: Vector3i, item_id: String) -> void:
	if key.x != GridManager.LAYER_SURFACE:
		return
	if item_id in ["flower_red", "flower_white", "flower_pink", "glow_mushroom"]:
		call_deferred("check_moisture_hybrids")


func _is_plant_mature(key: Vector3i, item_id: String) -> bool:
	if plant_growth_system == null or not plant_growth_system.is_plant_item(item_id):
		return true
	return plant_growth_system.get_stage(key) >= PlantGrowthSystem.STAGE_MATURE


func _on_surface_changed(key: Vector3i, item_id: String, _other: String) -> void:
	if key.x != GridManager.LAYER_SURFACE:
		return
	# 邻接水洼/大湖的花草刚落位时即刻同步基础湿润，并在满足条件时触发杂交
	if _is_adjacent_to_water(HexMath.key_to_2d(key)):
		var cur_m: float = grid_manager.get_moisture_3d(key)
		if cur_m < 82.0:
			grid_manager.set_moisture_3d(key, 82.0)
	if item_id in ["water", "forest_lake"]:
		for nb: Vector2i in HexMath.get_neighbors(HexMath.key_to_2d(key), grid_manager.grid_radius):
			var nk := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, nb)
			if grid_manager.has_cell_3d(nk) and grid_manager.is_cell_unlocked_3d(nk):
				if grid_manager.get_moisture_3d(nk) < 82.0:
					grid_manager.set_moisture_3d(nk, 82.0)
	if item_id in ["flower_red", "flower_white", "flower_pink", "glow_mushroom", "water", "forest_lake"]:
		call_deferred("check_moisture_hybrids")


func _on_moisture_changed(key: Vector3i, moisture: float) -> void:
	if key.x == GridManager.LAYER_SURFACE and moisture >= 80.0:
		var it: String = grid_manager.get_item_id_3d(key)
		if it in ["flower_red", "flower_white", "flower_pink"]:
			call_deferred("check_moisture_hybrids")


func _on_tick() -> void:
	if not enabled:
		return
	tick_now()


## 公开执行单次生态心跳（方便确定性单元测试）
func tick_now(evaporation_delta: float = 3.5, overgrowth_delta: float = 12.0) -> void:
	if grid_manager == null:
		return

	for coord: Vector2i in grid_manager.get_layer_coords(GridManager.LAYER_SURFACE):
		var k := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, coord)
		if not grid_manager.is_cell_unlocked_3d(k):
			continue
		var item_id: String = grid_manager.get_item_id_3d(k)
		if item_id.is_empty():
			continue

		# 水源格 / 瀑布下游 / 地下暗泉正上方 永驻湿润
		if item_id == "water" or item_id == "forest_lake":
			grid_manager.set_moisture_3d(k, 100.0)
		elif elevation_hydro_system != null and elevation_hydro_system.is_hydrated_by_waterfall(k):
			grid_manager.set_moisture_3d(k, 100.0)
		elif grid_manager.get_item_id_3d(HexMath.key_3d(GridManager.LAYER_UNDERGROUND, coord.x, coord.y)) == "underground_spring":
			grid_manager.set_moisture_3d(k, 100.0)
		else:
			var next_m: float = grid_manager.get_moisture_3d(k) - evaporation_delta
			if _is_adjacent_to_water(coord):
				# 水池/大湖岸边维持 82% 湿润（足够红+白花杂交出樱粉花；星光玫瑰需瀑布/喷壶/暗泉 >=85%）
				next_m = maxf(next_m, 82.0)
			grid_manager.set_moisture_3d(k, next_m)

		# 植物积累繁茂度（可供小剪刀修剪掉露珠）
		if OVERGROWTH_ITEMS.has(item_id):
			var boost: float = overgrowth_delta * (1.25 if grid_manager.get_moisture_3d(k) >= 70.0 else 0.75)
			grid_manager.set_overgrowth_3d(k, grid_manager.get_overgrowth_3d(k) + boost)

	check_moisture_hybrids()


## 即时检查全部满足湿润条件与成熟度门槛的花朵杂交组合
func check_moisture_hybrids() -> bool:
	if grid_manager == null:
		return false
	var any_born: bool = false

	for coord: Vector2i in grid_manager.get_layer_coords(GridManager.LAYER_SURFACE):
		var k := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, coord)
		if not grid_manager.is_cell_unlocked_3d(k):
			continue
		var item_id: String = grid_manager.get_item_id_3d(k)
		var m_self: float = grid_manager.get_moisture_3d(k)

		if item_id == "flower_red" and m_self >= 80.0 and _is_plant_mature(k, "flower_red"):
			for nb: Vector2i in HexMath.get_neighbors(coord, grid_manager.grid_radius):
				var nk := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, nb)
				if grid_manager.get_item_id_3d(nk) == "flower_white" and grid_manager.get_moisture_3d(nk) >= 80.0 and _is_plant_mature(nk, "flower_white"):
					if grid_manager.transform_item_3d(k, "flower_pink", true):
						_celebrate_hybrid(k, "flower_pink", "rx_hybrid_pink_flower", "pink_petal_swirl", "harp_sparkle")
						any_born = true
					break
		elif item_id == "flower_pink" and m_self >= 85.0 and _is_plant_mature(k, "flower_pink"):
			for nb: Vector2i in HexMath.get_neighbors(coord, grid_manager.grid_radius):
				var nk := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, nb)
				if grid_manager.get_item_id_3d(nk) == "glow_mushroom" and _is_plant_mature(nk, "glow_mushroom"):
					if grid_manager.transform_item_3d(k, "star_rose", true):
						_celebrate_hybrid(k, "star_rose", "rx_hybrid_star_rose", "starlight_burst", "chime_magic")
						any_born = true
					break

	return any_born


func _celebrate_hybrid(key: Vector3i, result_id: String, rx_id: String, vfx_type: String, sfx_name: String) -> void:
	if feedback_manager != null:
		feedback_manager.play_sfx(sfx_name)
		feedback_manager.play_reaction_vfx(grid_manager.get_tile_world_top_3d(key), vfx_type, grid_manager)
	if reaction_engine != null:
		reaction_engine.mark_codex_unlocked(rx_id)
	hybrid_flower_born.emit(key, result_id, rx_id)


func _is_adjacent_to_water(coord: Vector2i) -> bool:
	for nb: Vector2i in HexMath.get_neighbors(coord, grid_manager.grid_radius):
		var id: String = grid_manager.get_item_id_3d(HexMath.axial_to_3d(GridManager.LAYER_SURFACE, nb))
		if id == "water" or id == "forest_lake":
			return true
	return false
