class_name WateringCanTool
extends Node

## 小喷壶照料工具：
## - 按住拖动喷洒水雾，持续提升目标格湿润度 (+24%，相邻格微溅 +8%)
## - 触发植物 Q 弹舒展动画与轻盈水雾粒子，立即检测花朵杂交

signal tile_watered(key: Vector3i, new_moisture: float)

const MOISTURE_GAIN_MAIN: float = 24.0
const MOISTURE_GAIN_SPLASH: float = 8.0
const PER_TILE_COOLDOWN_SEC: float = 0.24

@export var grid_manager: GridManager
@export var growth_tick_system: GrowthTickSystem
@export var feedback_manager: FeedbackManager
@export var plant_growth_system: PlantGrowthSystem
@export var gacha_draft_system: GachaDraftSystem

var _tile_last_watered: Dictionary = {} # Vector3i -> float (msec)
var _holding: bool = false
var _held_key: Vector3i = Vector3i.ZERO


func reset_stroke_cache() -> void:
	_tile_last_watered.clear()


## 开始按住浇水：每帧以 15 倍速（受「润泽喷雾」祝福加成）推进目标格植物成长
func begin_hold(key: Vector3i) -> void:
	_held_key = key
	_holding = true


func end_hold() -> void:
	_holding = false


func is_holding() -> bool:
	return _holding


func get_held_key() -> Vector3i:
	return _held_key


func _process(delta: float) -> void:
	if not _holding or plant_growth_system == null:
		return
	plant_growth_system.accelerate_watering(_held_key, delta)
	# 「祝福：润泽喷雾」：同时将催熟效果溅射滋润到周围 6 格幼苗
	if gacha_draft_system != null and grid_manager != null and gacha_draft_system.get_blessing_value("water_splash_boost") > 0.0:
		var coord: Vector2i = HexMath.key_to_2d(_held_key)
		for nb: Vector2i in HexMath.get_neighbors(coord, grid_manager.grid_radius):
			var nk := HexMath.axial_to_3d(_held_key.x, nb)
			if grid_manager.has_cell_3d(nk) and grid_manager.is_cell_unlocked_3d(nk):
				plant_growth_system.accelerate_watering(nk, delta * 0.5)
	plant_growth_system.roll_golden_rain(delta)


func apply_at(key: Vector3i, bypass_cooldown: bool = false) -> bool:
	if grid_manager == null or key.x != GridManager.LAYER_SURFACE:
		return false
	if not grid_manager.has_cell_3d(key) or not grid_manager.is_cell_unlocked_3d(key):
		return false

	var now_sec: float = float(Time.get_ticks_msec()) * 0.001
	if not bypass_cooldown and _tile_last_watered.has(key):
		if now_sec - float(_tile_last_watered[key]) < PER_TILE_COOLDOWN_SEC:
			return false
	_tile_last_watered[key] = now_sec

	var cur_m: float = grid_manager.get_moisture_3d(key)
	var next_m: float = minf(100.0, cur_m + MOISTURE_GAIN_MAIN)
	grid_manager.set_moisture_3d(key, next_m)

	# 周边邻格温和溅湿
	var coord: Vector2i = HexMath.key_to_2d(key)
	for nb: Vector2i in HexMath.get_neighbors(coord, grid_manager.grid_radius):
		var nk := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, nb)
		if grid_manager.has_cell_3d(nk) and grid_manager.is_cell_unlocked_3d(nk):
			grid_manager.set_moisture_3d(nk, minf(100.0, grid_manager.get_moisture_3d(nk) + MOISTURE_GAIN_SPLASH))

	# 植物舒展微弹跳 + 柔和蓝白水雾特效（直接取 cell.visual_node，避免替换物件同帧误抓旧节点）
	if feedback_manager != null:
		var vis: Node3D = grid_manager.get_item_visual_3d(key)
		if vis != null:
			feedback_manager.play_tap_bounce(vis, false)

	if feedback_manager != null:
		feedback_manager.play_sfx("water_splash_soft")
		feedback_manager.play_reaction_vfx(grid_manager.get_tile_world_top_3d(key), "water_ripple", grid_manager)
		feedback_manager.trigger_haptic(10)

	if growth_tick_system != null:
		growth_tick_system.check_moisture_hybrids()

	tile_watered.emit(key, next_m)
	return true
