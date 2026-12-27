class_name LayerCameraSwitcher
extends Node

## 右侧 3 档立体视角电梯控制器（☁️ 云端 1 / 🌲 地表 0 / 💎 地下 -1）
## - 一体全景生态球模式：三层同时可见，切层时平滑移动镜头焦点高度与最佳俯仰角，并将射线聚焦到当前层

signal layer_switched(layer_id: int)
signal layer_locked_rejected(layer_id: int, required_level: int)

@export var grid_manager: GridManager
@export var jar_camera_rig: JarCameraRig
@export var expansion_manager: ExpansionManager
@export var feedback_manager: FeedbackManager

const LAYER_CAMERA_PRESETS: Dictionary = {
	GridManager.LAYER_SKY: {"y_offset": 2.45, "pitch_deg": -14.0},
	GridManager.LAYER_SURFACE: {"y_offset": 0.0, "pitch_deg": -16.5},
	GridManager.LAYER_UNDERGROUND: {"y_offset": -1.75, "pitch_deg": -12.0},
}

var current_layer: int = GridManager.LAYER_SURFACE


func get_current_layer() -> int:
	return current_layer


func switch_to_layer(layer_id: int, animate: bool = true, allow_sandbox_unlock: bool = false) -> bool:
	if grid_manager == null:
		return false
	if not (layer_id in [GridManager.LAYER_UNDERGROUND, GridManager.LAYER_SURFACE, GridManager.LAYER_SKY]):
		return false

	if not grid_manager.is_layer_unlocked(layer_id):
		if allow_sandbox_unlock and expansion_manager != null and grid_manager.use_expansion_mode:
			expansion_manager.unlock_layer(layer_id, "")
		else:
			var req_lvl: int = 3 if layer_id == GridManager.LAYER_UNDERGROUND else 5
			layer_locked_rejected.emit(layer_id, req_lvl)
			return false

	current_layer = layer_id
	grid_manager.set_focused_layer(layer_id)

	var preset: Dictionary = LAYER_CAMERA_PRESETS.get(layer_id, {"y_offset": 0.0, "pitch_deg": -26.0}) as Dictionary
	if jar_camera_rig != null:
		jar_camera_rig.set_layer_focus_y(float(preset["y_offset"]), float(preset["pitch_deg"]), animate)

	if animate and feedback_manager != null:
		feedback_manager.play_ui_click()
		feedback_manager.trigger_haptic(12)

	layer_switched.emit(layer_id)
	return true
