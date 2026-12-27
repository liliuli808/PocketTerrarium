class_name ScissorsTool
extends Node

## 小剪刀修剪工具：
## - 滑动/点击修剪 overgrowth >= 70 的繁茂杂草藤蔓
## - 清零 overgrowth、播放落叶特效并掉落微光露珠 (Dew) 飞入顶部露珠胶囊

signal tile_trimmed(key: Vector3i, dew_reward: int, world_pos: Vector3)

const OVERGROWTH_TRIM_THRESHOLD: float = 70.0
const DEW_REWARD_PER_TRIM: int = 12

@export var grid_manager: GridManager
@export var economy_manager: EconomyManager
@export var feedback_manager: FeedbackManager


func can_trim(key: Vector3i) -> bool:
	if grid_manager == null or not grid_manager.has_cell_3d(key) or not grid_manager.is_cell_unlocked_3d(key):
		return false
	if grid_manager.get_item_id_3d(key).is_empty():
		return false
	return grid_manager.get_overgrowth_3d(key) >= OVERGROWTH_TRIM_THRESHOLD


func apply_at(key: Vector3i) -> int:
	if not can_trim(key):
		return 0

	grid_manager.set_overgrowth_3d(key, 0.0)
	if economy_manager != null:
		economy_manager.add_dew(DEW_REWARD_PER_TRIM)

	var anchor: Node3D = grid_manager.get_item_anchor_3d(key)
	if anchor != null and anchor.get_child_count() > 0 and feedback_manager != null:
		var vis := anchor.get_child(0) as Node3D
		if vis != null:
			feedback_manager.play_tap_bounce(vis, false)

	var world_pos: Vector3 = grid_manager.get_tile_world_top_3d(key)
	if feedback_manager != null:
		feedback_manager.play_sfx("chime_soft")
		feedback_manager.play_reaction_vfx(world_pos, "leaf_flutter", grid_manager)
		feedback_manager.trigger_haptic(14)

	tile_trimmed.emit(key, DEW_REWARD_PER_TRIM, world_pos)
	return DEW_REWARD_PER_TRIM
