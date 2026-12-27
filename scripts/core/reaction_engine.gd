class_name ReactionEngine
extends Node

## 生态化学反应引擎（v3 逻辑层）
## - 统一读取 data/reactions.json（涵盖 adjacency / moisture_hybrid / cluster_merge / cross_layer 共 14 条规则）
## - 自动监听放置与伴生叠加 -> 扫描自身与同层相邻 6 格 -> 执行 adjacency 规则（含 required_overlay_on_target）
## - 队列化 0.3s 错峰执行，MAX_CASCADE_DEPTH = 3 防死循环
## - 提供 mark_codex_unlocked() 供 ClusterMergeSystem / GrowthTickSystem / CrossLayerSystem 统一汇报图鉴解锁与活力值

signal reactions_loaded(count: int)
signal reaction_triggered(coord: Vector2i, reaction_data: Dictionary, is_new_unlock: bool)
signal reaction_triggered_3d(key: Vector3i, reaction_data: Dictionary, is_new_unlock: bool)
signal codex_unlocked(reaction_data: Dictionary, unlocked_count: int, total_count: int)
signal cascade_finished()

const REACTIONS_JSON_PATH: String = "res://data/reactions.json"
const MAX_CASCADE_DEPTH: int = 3
const CASCADE_DELAY_SEC: float = 0.3

@export var grid_manager: GridManager
@export var feedback_manager: FeedbackManager

var _reactions: Array[Dictionary] = []
var _reactions_by_id: Dictionary = {}
var _unlocked_ids: Dictionary = {} # reaction_id -> true

## 待执行队列：每项 { "key": Vector3i, "reaction": Dictionary, "depth": int, "queue_key": String }
var _pending_queue: Array[Dictionary] = []
var _queued_keys: Dictionary = {}
var _cascade_timer: Timer = null
var _is_loaded: bool = false


func _ready() -> void:
	_cascade_timer = Timer.new()
	_cascade_timer.name = "CascadeTimer"
	_cascade_timer.one_shot = true
	_cascade_timer.wait_time = CASCADE_DELAY_SEC
	_cascade_timer.timeout.connect(_on_cascade_timer_timeout)
	add_child(_cascade_timer)

	load_reactions()

	if grid_manager != null:
		if not grid_manager.item_placed_3d.is_connected(_on_grid_item_placed_3d):
			grid_manager.item_placed_3d.connect(_on_grid_item_placed_3d)
		if not grid_manager.overlay_added_3d.is_connected(_on_grid_overlay_added_3d):
			grid_manager.overlay_added_3d.connect(_on_grid_overlay_added_3d)


func load_reactions(json_path: String = REACTIONS_JSON_PATH) -> bool:
	_reactions.clear()
	_reactions_by_id.clear()
	_is_loaded = false

	if not FileAccess.file_exists(json_path):
		push_error("[ReactionEngine] Missing reactions config file: %s" % json_path)
		return false

	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		push_error("[ReactionEngine] Failed to open %s (err=%d)" % [json_path, FileAccess.get_open_error()])
		return false

	var raw_text: String = file.get_as_text()
	file.close()

	var json := JSON.new()
	var parse_err: Error = json.parse(raw_text)
	if parse_err != OK:
		push_error("[ReactionEngine] JSON parse error in %s at line %d: %s" % [
			json_path,
			json.get_error_line(),
			json.get_error_message(),
		])
		return false

	var parsed: Variant = json.data
	if not (parsed is Array):
		push_error("[ReactionEngine] Root of %s must be a JSON Array." % json_path)
		return false

	for entry: Variant in (parsed as Array):
		if not (entry is Dictionary):
			continue
		var rx: Dictionary = (entry as Dictionary).duplicate(true)
		var rx_id: String = str(rx.get("id", ""))
		if rx_id.is_empty():
			continue
		if not rx.has("rule_type"):
			rx["rule_type"] = "adjacency"
		_reactions.append(rx)
		_reactions_by_id[rx_id] = rx

	_is_loaded = true
	print("[ReactionEngine] Loaded %d ecological reactions." % _reactions.size())
	reactions_loaded.emit(_reactions.size())
	return true


func is_loaded() -> bool:
	return _is_loaded


func get_all_reactions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rx: Dictionary in _reactions:
		out.append(rx.duplicate(true))
	return out


func get_reaction(reaction_id: String) -> Dictionary:
	if not _reactions_by_id.has(reaction_id):
		return {}
	return (_reactions_by_id[reaction_id] as Dictionary).duplicate(true)


func get_total_count() -> int:
	return _reactions.size()


func get_unlocked_count() -> int:
	return _unlocked_ids.size()


func is_unlocked(reaction_id: String) -> bool:
	return _unlocked_ids.has(reaction_id)


func get_unlocked_ids() -> Array[String]:
	var ids: Array[String] = []
	for rx: Dictionary in _reactions:
		var rx_id: String = str(rx.get("id", ""))
		if _unlocked_ids.has(rx_id):
			ids.append(rx_id)
	return ids


## 从存档恢复已解锁图鉴 ID 集合
func set_unlocked_ids(ids: Array) -> void:
	_unlocked_ids.clear()
	for entry: Variant in ids:
		var rx_id: String = str(entry)
		if _reactions_by_id.has(rx_id):
			_unlocked_ids[rx_id] = true


## 供外部子系统（合体奇观 / 花朵杂交 / 跨层联动）统一汇报图鉴解锁
func mark_codex_unlocked(reaction_id: String, emit_signals: bool = true) -> bool:
	if not _reactions_by_id.has(reaction_id):
		return false
	if _unlocked_ids.has(reaction_id):
		return false
	_unlocked_ids[reaction_id] = true
	var rx: Dictionary = (_reactions_by_id[reaction_id] as Dictionary).duplicate(true)
	print("[ReactionEngine] Codex unlocked (%d/%d): %s" % [
		_unlocked_ids.size(),
		_reactions.size(),
		str(rx.get("codex_title", reaction_id)),
	])
	if emit_signals:
		codex_unlocked.emit(rx, _unlocked_ids.size(), _reactions.size())
	return true


## 清空尚未执行的连锁队列（例如读档或重置瓶子时调用）
func clear_pending_queue() -> void:
	_pending_queue.clear()
	_queued_keys.clear()
	if _cascade_timer != null:
		_cascade_timer.stop()


## 当前是否存在正在排队或待触发的生态反应级联
func has_pending_reactions() -> bool:
	if not _pending_queue.is_empty():
		return true
	return _cascade_timer != null and not _cascade_timer.is_stopped()


## 扫描全部已解锁格子，补发尚未完成的邻接生态反应（用于读档后兜底修复异常强退遗留的中间态）
func scan_all_cells() -> bool:
	if grid_manager == null:
		return false

	var enqueued_any: bool = false
	for target_key: Vector3i in grid_manager.get_all_keys_3d():
		if not grid_manager.is_cell_unlocked_3d(target_key):
			continue
		var matched_list: Array[Dictionary] = _find_matching_reactions_for_cell(target_key)
		for rx: Dictionary in matched_list:
			var rx_id: String = str(rx.get("id", ""))
			var qk: String = "%d,%d,%d:%s" % [target_key.x, target_key.y, target_key.z, rx_id]
			if _queued_keys.has(qk):
				continue
			_queued_keys[qk] = true
			_pending_queue.append({
				"key": target_key,
				"reaction": rx,
				"depth": 1,
				"queue_key": qk,
			})
			enqueued_any = true

	if enqueued_any and _cascade_timer != null and _cascade_timer.is_stopped():
		_cascade_timer.start(CASCADE_DELAY_SEC)
	return enqueued_any


func _on_grid_item_placed_3d(key: Vector3i, _item_id: String, _replaced_item_id: String) -> void:
	_enqueue_matches_around(key, 1)


func _on_grid_overlay_added_3d(key: Vector3i, overlay_id: String) -> void:
	# 当叠加物（例如温泉雾 steam）出现时，检查该格是否满足依赖 overlay 的进阶反应（例如水豚泡汤）
	for rx: Dictionary in _reactions:
		if str(rx.get("rule_type", "adjacency")) != "adjacency":
			continue
		if str(rx.get("required_overlay_on_target", "")) == overlay_id:
			_enqueue_matches_around(key, 2)
			return


## 扫描指定三维坐标及同层相邻 6 格，将所有可触发的邻接生态反应加入延迟队列
func _enqueue_matches_around(center_key: Vector3i, depth: int) -> void:
	if grid_manager == null or depth > MAX_CASCADE_DEPTH:
		return

	var center_2d: Vector2i = HexMath.key_to_2d(center_key)
	var candidates: Array[Vector3i] = [center_key]
	for nb: Vector2i in HexMath.get_neighbors(center_2d, grid_manager.grid_radius):
		var nb_key := HexMath.axial_to_3d(center_key.x, nb)
		if grid_manager.has_cell_3d(nb_key) and grid_manager.is_cell_unlocked_3d(nb_key):
			candidates.append(nb_key)

	var enqueued_any: bool = false
	for target_key: Vector3i in candidates:
		if not grid_manager.has_cell_3d(target_key) or not grid_manager.is_cell_unlocked_3d(target_key):
			continue
		var matched_list: Array[Dictionary] = _find_matching_reactions_for_cell(target_key)
		for rx: Dictionary in matched_list:
			var rx_id: String = str(rx.get("id", ""))
			var qk: String = "%d,%d,%d:%s" % [target_key.x, target_key.y, target_key.z, rx_id]
			if _queued_keys.has(qk):
				continue
			_queued_keys[qk] = true
			_pending_queue.append({
				"key": target_key,
				"reaction": rx,
				"depth": depth,
				"queue_key": qk,
			})
			enqueued_any = true

	if enqueued_any and _cascade_timer != null and _cascade_timer.is_stopped():
		_cascade_timer.start(CASCADE_DELAY_SEC)


func _find_matching_reactions_for_cell(key: Vector3i) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	var item_id: String = grid_manager.get_item_id_3d(key)
	if item_id.is_empty():
		return matches

	var neighbor_ids: Dictionary = _get_neighbor_item_set(key)
	if neighbor_ids.is_empty():
		return matches

	for rx: Dictionary in _reactions:
		if str(rx.get("rule_type", "adjacency")) != "adjacency":
			continue
		if str(rx.get("target_item", "")) != item_id:
			continue
		var req_neighbor: String = str(rx.get("required_neighbor", ""))
		if req_neighbor.is_empty() or not neighbor_ids.has(req_neighbor):
			continue

		var req_ov: String = str(rx.get("required_overlay_on_target", ""))
		if not req_ov.is_empty() and not grid_manager.has_overlay_3d(key, req_ov):
			continue

		var action: String = str(rx.get("action", ""))
		var result_id: String = str(rx.get("result_id", ""))
		if action == "add_overlay" and grid_manager.has_overlay_3d(key, result_id):
			continue
		if action == "transform" and (item_id == result_id or grid_manager.is_cell_locked_obstacle_3d(key)):
			continue

		matches.append(rx)
		# 若当前格可发生本体演变（transform），同一轮先排队本体演变，演变后再由下一层连锁触发叠加
		if action == "transform":
			break

	return matches


func _get_neighbor_item_set(key: Vector3i) -> Dictionary:
	var result: Dictionary = {}
	var coord: Vector2i = HexMath.key_to_2d(key)
	for nb: Vector2i in HexMath.get_neighbors(coord, grid_manager.grid_radius):
		var nb_key := HexMath.axial_to_3d(key.x, nb)
		if not grid_manager.has_cell_3d(nb_key) or not grid_manager.is_cell_unlocked_3d(nb_key):
			continue
		var nb_item: String = grid_manager.get_item_id_3d(nb_key)
		if not nb_item.is_empty():
			result[nb_item] = true
			# 林间大湖同样视作水源邻居，确保大湖周边也能长出野花草地与荧光蘑菇
			if nb_item == "forest_lake":
				result["water"] = true
	return result


func _on_cascade_timer_timeout() -> void:
	while not _pending_queue.is_empty():
		var task: Dictionary = _pending_queue.pop_front() as Dictionary
		var qk: String = str(task.get("queue_key", ""))
		_queued_keys.erase(qk)

		var key: Vector3i = task["key"] as Vector3i
		var rx: Dictionary = task["reaction"] as Dictionary
		var depth: int = int(task.get("depth", 1))

		# 执行前二次校验：防止延迟期间格子状态已被用户修改或前序演变覆盖
		if not _can_execute_reaction(key, rx):
			continue

		var applied: bool = _execute_reaction(key, rx, depth)
		if applied:
			if not _pending_queue.is_empty():
				_cascade_timer.start(CASCADE_DELAY_SEC)
			else:
				cascade_finished.emit()
			return

	# 队列中剩余条目均因状态变化失效，本轮连锁收尾
	cascade_finished.emit()


func _can_execute_reaction(key: Vector3i, rx: Dictionary) -> bool:
	if grid_manager == null or not grid_manager.has_cell_3d(key) or not grid_manager.is_cell_unlocked_3d(key):
		return false
	if str(rx.get("rule_type", "adjacency")) != "adjacency":
		return false

	var target_item: String = str(rx.get("target_item", ""))
	if grid_manager.get_item_id_3d(key) != target_item:
		return false

	var req_ov: String = str(rx.get("required_overlay_on_target", ""))
	if not req_ov.is_empty() and not grid_manager.has_overlay_3d(key, req_ov):
		return false

	var req_neighbor: String = str(rx.get("required_neighbor", ""))
	var neighbor_ids: Dictionary = _get_neighbor_item_set(key)
	if not neighbor_ids.has(req_neighbor):
		return false

	var action: String = str(rx.get("action", ""))
	var result_id: String = str(rx.get("result_id", ""))
	if action == "add_overlay" and grid_manager.has_overlay_3d(key, result_id):
		return false
	if action == "transform" and grid_manager.get_item_id_3d(key) == result_id:
		return false

	return true


func _execute_reaction(key: Vector3i, rx: Dictionary, depth: int) -> bool:
	var rx_id: String = str(rx.get("id", ""))
	var action: String = str(rx.get("action", ""))
	var result_id: String = str(rx.get("result_id", ""))
	var vfx_type: String = str(rx.get("vfx_type", ""))
	var sfx_name: String = str(rx.get("sfx_name", ""))

	var applied: bool = false
	if action == "transform":
		applied = grid_manager.transform_item_3d(key, result_id, true)
	elif action == "add_overlay":
		applied = grid_manager.add_overlay_3d(key, result_id, true, true)
	else:
		push_warning("[ReactionEngine] Unsupported reaction action: %s" % action)
		return false

	if not applied:
		return false

	if feedback_manager != null:
		if not sfx_name.is_empty():
			feedback_manager.play_sfx(sfx_name)
		if not vfx_type.is_empty():
			feedback_manager.play_reaction_vfx(grid_manager.get_tile_world_top_3d(key), vfx_type, grid_manager)

	var is_new_unlock: bool = mark_codex_unlocked(rx_id, true)
	var rx_copy: Dictionary = rx.duplicate(true)
	reaction_triggered_3d.emit(key, rx_copy, is_new_unlock)
	if key.x == GridManager.LAYER_SURFACE:
		reaction_triggered.emit(HexMath.key_to_2d(key), rx_copy, is_new_unlock)

	# 仅当本体形态演变且未达 MAX_CASCADE_DEPTH 时，继续向周围扩散下一层连锁反应
	if action == "transform" and depth < MAX_CASCADE_DEPTH:
		_enqueue_matches_around(key, depth + 1)

	return true
