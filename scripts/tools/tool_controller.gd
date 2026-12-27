class_name ToolController
extends Node

## v3.0 手作照料工具统一状态机与手势互斥中枢
## - 状态：NONE (观赏旋转) / PLACE (底部摆件) / WATERING_CAN / SCISSORS / TWEEZERS / SHOVEL
## - 严格遵循零打断治愈手势互斥：
##   * 照料工具激活时，单指在瓶身/地块上按下滑动 -> 锁定单指转瓶并连续喷水/剪草/投喂
##   * 单指在瓶外空白区滑动 -> 依旧可以顺滑旋转瓶身观察角度
##   * 双指进入捏合缩放/平移 -> 立刻中断工具涂抹，交还相机控制权

signal active_tool_changed(tool_type: int)
signal tool_feedback(message: String)
signal dew_drop_visual_requested(world_pos: Vector3, amount: int)
signal creature_fed_vitality(amount: int)

enum ToolType {
	NONE = 0,
	PLACE = 1,
	WATERING_CAN = 2,
	SCISSORS = 3,
	TWEEZERS = 4,
	SHOVEL = 5,
}

@export var grid_manager: GridManager
@export var item_database: ItemDatabase
@export var raycast_selector: RaycastSelector
@export var jar_camera_rig: JarCameraRig
@export var elevation_hydro_system: ElevationHydroSystem
@export var watering_can_tool: WateringCanTool
@export var scissors_tool: ScissorsTool
@export var tweezers_tool: TweezersTool

var active_tool: int = ToolType.NONE

var _active_touches: Dictionary = {}
var _stroke_finger: int = -1
var _stroke_active: bool = false
var _last_tweezers_key: Vector3i = Vector3i(0, 999, 999)
var _ui_blockers: Array[Control] = []


func _ready() -> void:
	if scissors_tool != null:
		scissors_tool.tile_trimmed.connect(_on_tile_trimmed)
	if tweezers_tool != null:
		tweezers_tool.creature_fed.connect(_on_creature_fed)


func set_ui_blockers(controls: Array[Control]) -> void:
	_ui_blockers = controls


func get_active_tool() -> int:
	return active_tool


func is_care_tool_active() -> bool:
	return active_tool in [ToolType.WATERING_CAN, ToolType.SCISSORS, ToolType.TWEEZERS]


func set_active_tool(tool_type: int) -> void:
	if active_tool == tool_type:
		return
	_end_stroke()
	active_tool = tool_type

	# 非 PLACE 状态立刻隐藏按需网格线
	if grid_manager != null and active_tool != ToolType.PLACE:
		grid_manager.set_placement_grid_visible(false, 0.18)

	# 工具切换后恢复默认交互可用状态（真正按下命中瓶身时才锁旋转）
	if jar_camera_rig != null:
		jar_camera_rig.set_single_finger_orbit_enabled(true)
	if raycast_selector != null:
		raycast_selector.interaction_enabled = not is_care_tool_active()

	active_tool_changed.emit(active_tool)


func toggle_care_or_shovel_tool(tool_type: int) -> int:
	if active_tool == tool_type:
		set_active_tool(ToolType.NONE)
	else:
		set_active_tool(tool_type)
	return active_tool


func set_active_snack(snack_id: String) -> void:
	if tweezers_tool != null:
		tweezers_tool.set_active_snack(snack_id)


func get_active_snack() -> String:
	return tweezers_tool.get_active_snack() if tweezers_tool != null else "snack_fish"


## 公开单格工具执行接口（方便点击交互与自动化测试）
func apply_active_tool_at_key(key: Vector3i) -> bool:
	match active_tool:
		ToolType.WATERING_CAN:
			return watering_can_tool != null and watering_can_tool.apply_at(key, true)
		ToolType.SCISSORS:
			return scissors_tool != null and scissors_tool.apply_at(key) > 0
		ToolType.TWEEZERS:
			if tweezers_tool == null:
				return false
			var res: Dictionary = tweezers_tool.apply_at(key)
			var st: String = str(res.get("status", ""))
			if st == "no_snack":
				tool_feedback.emit("背包零食已用完，可在森林小铺用露珠补充")
			elif st == "no_creature":
				tool_feedback.emit("请把小镊子对准小橘猫、青蛙、水豚、鼹鼠或猫头鹰")
			return st == "fed"
		ToolType.SHOVEL:
			if elevation_hydro_system == null:
				return false
			var dig_res: String = elevation_hydro_system.try_dig_or_clear_3d(key, true)
			return dig_res == "cleared_item" or dig_res == "lowered_elevation"
		_:
			return false


func _input(event: InputEvent) -> void:
	if not is_care_tool_active():
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _is_point_blocked_by_ui(touch.position):
				return
			_active_touches[touch.index] = touch.position
			if _active_touches.size() >= 2:
				# 双指捏合缩放/平移：立刻释放单指工具涂抹，交还相机
				_end_stroke()
				return
			if _active_touches.size() == 1 and raycast_selector != null:
				var hit: Dictionary = raycast_selector.raycast_tile_at_screen_pos(touch.position)
				if bool(hit.get("hit", false)):
					# 命中瓶内地块 -> 锁定单指旋转并开始工具涂抹
					_stroke_finger = touch.index
					_stroke_active = true
					_last_tweezers_key = Vector3i(0, 999, 999)
					if watering_can_tool != null:
						watering_can_tool.reset_stroke_cache()
					if jar_camera_rig != null:
						jar_camera_rig.set_single_finger_orbit_enabled(false)
					_apply_stroke_hit(hit["key"] as Vector3i, true)
				else:
					# 点在瓶外空白处 -> 允许继续顺滑旋转瓶身
					if jar_camera_rig != null:
						jar_camera_rig.set_single_finger_orbit_enabled(true)
		else:
			_active_touches.erase(touch.index)
			if touch.index == _stroke_finger:
				_end_stroke()

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _active_touches.has(drag.index):
			_active_touches[drag.index] = drag.position
		if _stroke_active and drag.index == _stroke_finger and _active_touches.size() == 1:
			if raycast_selector != null:
				var hit: Dictionary = raycast_selector.raycast_tile_at_screen_pos(drag.position)
				if bool(hit.get("hit", false)):
					_apply_stroke_hit(hit["key"] as Vector3i, false)


func _apply_stroke_hit(key: Vector3i, is_initial_press: bool) -> void:
	match active_tool:
		ToolType.WATERING_CAN:
			if watering_can_tool != null:
				var watered: bool = watering_can_tool.apply_at(key, is_initial_press)
				if watered or (grid_manager != null and key.x == GridManager.LAYER_SURFACE and grid_manager.has_cell_3d(key) and grid_manager.is_cell_unlocked_3d(key)):
					watering_can_tool.begin_hold(key)
		ToolType.SCISSORS:
			if scissors_tool != null:
				var gained: int = scissors_tool.apply_at(key)
				if gained == 0 and is_initial_press:
					tool_feedback.emit("该格暂无过长藤蔓（植物繁茂度满后长出绿藤即可修剪掉露珠）")
		ToolType.TWEEZERS:
			if tweezers_tool != null and key != _last_tweezers_key:
				_last_tweezers_key = key
				var res: Dictionary = tweezers_tool.apply_at(key)
				var st: String = str(res.get("status", ""))
				if st == "no_snack" and is_initial_press:
					tool_feedback.emit("零食库存不足，可前往窗台【森林小铺】用露珠购买")
				elif st == "no_creature" and is_initial_press:
					tool_feedback.emit("把小镊子点到或滑过小动物即可投喂涨好感度")


func _end_stroke() -> void:
	_stroke_active = false
	_stroke_finger = -1
	_last_tweezers_key = Vector3i(0, 999, 999)
	if watering_can_tool != null:
		watering_can_tool.end_hold()
	if jar_camera_rig != null:
		jar_camera_rig.set_single_finger_orbit_enabled(true)


func _on_tile_trimmed(_key: Vector3i, dew_reward: int, world_pos: Vector3) -> void:
	dew_drop_visual_requested.emit(world_pos, dew_reward)
	tool_feedback.emit("修剪杂草藤蔓！收获 +%d 微光露珠" % dew_reward)


func _on_creature_fed(_key: Vector3i, creature_id: String, snack_id: String, new_affinity: int, dew_reward: int) -> void:
	var c_name: String = item_database.get_item_name(creature_id) if item_database != null else creature_id
	var s_name: String = item_database.get_item_name(snack_id) if item_database != null else snack_id
	creature_fed_vitality.emit(15)
	tool_feedback.emit("给%s喂了%s！好感度 %d/5 · 露珠 +%d" % [c_name, s_name, new_affinity, dew_reward])


func _is_point_blocked_by_ui(screen_pos: Vector2) -> bool:
	for ctrl: Control in _ui_blockers:
		if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
			continue
		var local_pos: Vector2 = ctrl.get_global_transform_with_canvas().affine_inverse() * screen_pos
		if Rect2(Vector2.ZERO, ctrl.size).has_point(local_pos):
			return true
	return false
