class_name ExpansionManager
extends Node

## v3.0 渐进扩圈与纵向层级解锁管理器（19 -> 37 -> 61 格螺旋破雾 + 瓶身缩放 + 地下/云端解锁）

signal expanded_to_radius(new_radius: int, unlocked_tile_count: int)
signal layer_unlocked(layer_id: int, toast_text: String)

@export var grid_manager: GridManager
@export var terrarium_jar: TerrariumJar
@export var jar_camera_rig: JarCameraRig
@export var feedback_manager: FeedbackManager
## 启用纵向三层生态（Lv.3 解锁地下剖面层 / Lv.5 解锁云端树冠层）
@export var vertical_layers_enabled: bool = true

const SPIRAL_STEP_DELAY_SEC: float = 0.04


func get_unlocked_radius() -> int:
	return grid_manager.unlocked_radius if grid_manager != null else 2


func get_unlocked_layers() -> Array[int]:
	return grid_manager.unlocked_layers.duplicate() if grid_manager != null else [0]


## 根据半径返回对应瓶身横向缩放倍率（确保 19/37/61 格按 1.06 无缝渲染半径均舒适置于玻璃瓶内）
static func get_jar_scale_for_radius(radius: int) -> float:
	match radius:
		3:
			return 1.38
		4:
			return 1.76
		_:
			return 1.0


static func get_camera_dist_for_radius(radius: int) -> float:
	match radius:
		3:
			return 29.2
		4:
			return 35.5
		_:
			return 22.8


## 执行螺旋破雾扩圈（R=2 -> R=3 -> R=4）
func expand_to_radius(target_radius: int, animate: bool = true) -> bool:
	if grid_manager == null or not grid_manager.use_expansion_mode:
		return false
	var clamped: int = clampi(target_radius, 2, grid_manager.max_surface_radius)
	if clamped <= grid_manager.unlocked_radius:
		return false

	var old_r: int = grid_manager.unlocked_radius
	grid_manager.unlocked_radius = clamped

	# 平滑放大玻璃瓶与镜头距离，同时同步地下泥土剖面外径贴合玻璃壁
	var scale_val: float = get_jar_scale_for_radius(clamped)
	grid_manager.sync_underground_diorama_scale(scale_val)
	if terrarium_jar != null:
		terrarium_jar.set_expansion_scale(scale_val, animate)
	if jar_camera_rig != null:
		jar_camera_rig.set_recommended_distance(get_camera_dist_for_radius(clamped), animate)

	# 顺时针螺旋解锁新增外圈格子
	var unlock_keys: Array[Vector3i] = []
	for ring: int in range(old_r + 1, clamped + 1):
		for coord: Vector2i in HexMath.get_ring_coords_clockwise(ring):
			var k := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, coord)
			if grid_manager.has_cell_3d(k) and not grid_manager.is_cell_unlocked_3d(k):
				unlock_keys.append(k)

	if not animate:
		for k: Vector3i in unlock_keys:
			grid_manager.unlock_cell_3d(k, false)
	else:
		for i: int in range(unlock_keys.size()):
			var k: Vector3i = unlock_keys[i]
			var tw := create_tween()
			tw.tween_interval(float(i) * SPIRAL_STEP_DELAY_SEC)
			tw.tween_callback(func() -> void:
				if is_instance_valid(grid_manager):
					grid_manager.unlock_cell_3d(k, true)
			)
		if feedback_manager != null:
			feedback_manager.play_sfx("codex_unlock")
			feedback_manager.trigger_haptic(30)

	var total_unlocked: int = 1 + 3 * clamped * (clamped + 1)
	print("[ExpansionManager] Expanded surface jar R=%d -> R=%d (%d tiles)." % [old_r, clamped, total_unlocked])
	expanded_to_radius.emit(clamped, total_unlocked)
	return true


## 沙盒/测试便捷按钮：一键扩至下一档半径 (2 -> 3 -> 4)
func expand_next_step() -> int:
	if grid_manager == null:
		return 2
	if grid_manager.unlocked_radius < grid_manager.max_surface_radius:
		expand_to_radius(grid_manager.unlocked_radius + 1, true)
	return grid_manager.unlocked_radius


## 重置回初始 19 格（R=2）并同步瓶身与相机（供重开/调试使用）
func reset_to_initial_radius(animate: bool = false) -> void:
	if grid_manager == null:
		return
	grid_manager.restore_expansion_state(2, [GridManager.LAYER_SURFACE])
	grid_manager.sync_underground_diorama_scale(1.0)
	if terrarium_jar != null:
		terrarium_jar.reset_cork()
		terrarium_jar.set_expansion_scale(get_jar_scale_for_radius(2), animate)
		terrarium_jar.set_vertical_layers_visible(false, false, animate)
	if jar_camera_rig != null:
		jar_camera_rig.set_recommended_distance(get_camera_dist_for_radius(2), animate)
		jar_camera_rig.reset_pan(animate)


func unlock_layer(layer_id: int, toast_text: String = "") -> bool:
	if grid_manager == null or not vertical_layers_enabled:
		return false
	if not grid_manager.unlock_layer(layer_id):
		return false
	if terrarium_jar != null:
		terrarium_jar.set_vertical_layers_visible(
			grid_manager.is_layer_unlocked(GridManager.LAYER_UNDERGROUND),
			grid_manager.is_layer_unlocked(GridManager.LAYER_SKY),
			true
		)
	if feedback_manager != null:
		feedback_manager.play_sfx("bell_twinkle")
		feedback_manager.trigger_haptic(28)
	layer_unlocked.emit(layer_id, toast_text)
	return true


## 从存档恢复扩圈半径与已解锁层级（无动画瞬间同步）
func restore_state(radius: int, layers: Array[int]) -> void:
	if grid_manager == null:
		return
	var r_clamped: int = clampi(radius, 2, grid_manager.max_surface_radius)
	grid_manager.restore_expansion_state(r_clamped, layers)
	grid_manager.sync_underground_diorama_scale(get_jar_scale_for_radius(r_clamped))
	if terrarium_jar != null:
		terrarium_jar.set_expansion_scale(get_jar_scale_for_radius(r_clamped), false)
		terrarium_jar.set_vertical_layers_visible(
			grid_manager.is_layer_unlocked(GridManager.LAYER_UNDERGROUND),
			grid_manager.is_layer_unlocked(GridManager.LAYER_SKY),
			false
		)
	if jar_camera_rig != null:
		jar_camera_rig.set_recommended_distance(get_camera_dist_for_radius(r_clamped), false)
