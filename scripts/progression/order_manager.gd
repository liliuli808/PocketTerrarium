class_name OrderManager
extends Node

## v2.0 委托闯关管理器（读取 data/orders.json）
## - 实时校验当前瓶内是否满足全部条件
## - 支持无惩罚随时“交付装盒”，发放露珠与解锁新元素

signal orders_loaded(count: int)
signal active_order_changed(order_data: Dictionary)
signal order_progress_updated(results: Array[Dictionary], all_passed: bool)
signal order_completed(order_data: Dictionary, reward_dew: int)

const ORDERS_JSON_PATH: String = "res://data/orders.json"

@export var grid_manager: GridManager
@export var elevation_hydro_system: ElevationHydroSystem
@export var cluster_merge_system: ClusterMergeSystem
@export var economy_manager: EconomyManager
@export var expansion_manager: ExpansionManager
@export var terrarium_jar: TerrariumJar

var _orders: Array[Dictionary] = []
var _orders_by_id: Dictionary = {}
var _completed_ids: Array[String] = []
var _active_order_id: String = ""
var _order_fed_baseline: int = 0


func _ready() -> void:
	load_orders()


func load_orders(json_path: String = ORDERS_JSON_PATH) -> bool:
	_orders.clear()
	_orders_by_id.clear()
	if not FileAccess.file_exists(json_path):
		return false
	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		return false
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not (json.data is Array):
		file.close()
		return false
	file.close()
	for entry: Variant in (json.data as Array):
		if entry is Dictionary:
			var d: Dictionary = (entry as Dictionary).duplicate(true)
			var oid: String = str(d.get("id", ""))
			if not oid.is_empty():
				_orders.append(d)
				_orders_by_id[oid] = d
	orders_loaded.emit(_orders.size())
	return true


func get_all_orders() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for o: Dictionary in _orders:
		out.append(o.duplicate(true))
	return out


func get_active_order() -> Dictionary:
	if _active_order_id.is_empty() or not _orders_by_id.has(_active_order_id):
		return {}
	return (_orders_by_id[_active_order_id] as Dictionary).duplicate(true)


func is_order_active() -> bool:
	return not _active_order_id.is_empty() and _orders_by_id.has(_active_order_id)


func is_order_completed(order_id: String) -> bool:
	return _completed_ids.has(order_id)


func get_completed_ids() -> Array[String]:
	return _completed_ids.duplicate()


func get_completed_count() -> int:
	return _completed_ids.size()


func set_completed_ids(ids: Array) -> void:
	_completed_ids.clear()
	for entry: Variant in ids:
		var oid: String = str(entry)
		if not oid.is_empty() and not _completed_ids.has(oid):
			_completed_ids.append(oid)


func start_order(order_id: String) -> bool:
	if not _orders_by_id.has(order_id):
		return false
	_active_order_id = order_id
	_order_fed_baseline = economy_manager.total_fed_count if economy_manager != null else 0
	var order_data: Dictionary = _orders_by_id[order_id] as Dictionary
	var bottle_id: String = str(order_data.get("bottle_id", "grand_jar"))
	if grid_manager != null:
		grid_manager.load_bottle_layout(bottle_id)
		var override_r_var: Variant = order_data.get("override_radius", null)
		if bottle_id == "grand_jar" and override_r_var != null:
			var target_r: int = clampi(int(override_r_var), 2, grid_manager.max_surface_radius)
			if expansion_manager != null:
				expansion_manager.restore_state(target_r, [GridManager.LAYER_SURFACE])
			else:
				grid_manager.restore_expansion_state(target_r, [GridManager.LAYER_SURFACE])
		elif expansion_manager != null:
			if terrarium_jar != null:
				terrarium_jar.set_expansion_scale(1.0, false)
				terrarium_jar.set_vertical_layers_visible(false, false, false)
	if terrarium_jar != null and terrarium_jar.has_method("set_bottle_mesh"):
		terrarium_jar.call("set_bottle_mesh", bottle_id)
	active_order_changed.emit(order_data.duplicate(true))
	evaluate_active_order()
	return true


func clear_active_order() -> void:
	_active_order_id = ""
	active_order_changed.emit({})


func evaluate_active_order() -> Dictionary:
	var results: Array[Dictionary] = []
	if not is_order_active() or grid_manager == null:
		return {"results": results, "all_passed": false}

	var order_data: Dictionary = _orders_by_id[_active_order_id] as Dictionary
	var conditions: Array = order_data.get("conditions", []) as Array
	var all_passed: bool = true

	for c_var: Variant in conditions:
		if not (c_var is Dictionary):
			continue
		var cond: Dictionary = c_var as Dictionary
		var passed: bool = _check_condition(cond)
		if not passed:
			all_passed = false
		results.append({
			"label": str(cond.get("label", "")),
			"passed": passed,
		})

	order_progress_updated.emit(results, all_passed)
	return {"results": results, "all_passed": all_passed}


func deliver_active_order() -> bool:
	if not is_order_active():
		return false
	var eval_res: Dictionary = evaluate_active_order()
	if not bool(eval_res.get("all_passed", false)):
		return false

	var order_data: Dictionary = (_orders_by_id[_active_order_id] as Dictionary).duplicate(true)
	var reward: int = int(order_data.get("reward_dew", 0))
	var unlock_item: String = str(order_data.get("unlock_item_id", ""))
	if unlock_item == "<null>":
		unlock_item = ""

	if economy_manager != null:
		economy_manager.add_dew(reward)
		if not unlock_item.is_empty():
			economy_manager.unlock_special_item(unlock_item)

	if not _completed_ids.has(_active_order_id):
		_completed_ids.append(_active_order_id)

	var completed_data: Dictionary = order_data.duplicate(true)
	_active_order_id = ""
	order_completed.emit(completed_data, reward)
	active_order_changed.emit({})
	return true


func _check_condition(cond: Dictionary) -> bool:
	var ctype: String = str(cond.get("type", ""))
	match ctype:
		"require_elevation":
			var min_h: int = int(cond.get("min_height", 1))
			return elevation_hydro_system != null and elevation_hydro_system.get_max_elevation() >= min_h
		"require_waterfall":
			var min_wf: int = int(cond.get("min_count", 1))
			return elevation_hydro_system != null and elevation_hydro_system.get_waterfall_count() >= min_wf
		"min_item_count":
			var item_id: String = str(cond.get("item_id", ""))
			var req_n: int = int(cond.get("count", 1))
			return grid_manager.count_item_everywhere(item_id) >= req_n
		"forbid_item":
			var f_id: String = str(cond.get("item_id", ""))
			return grid_manager.count_item_everywhere(f_id) == 0
		"min_fed_creatures":
			var req_fed: int = int(cond.get("count", 1))
			var cur_fed: int = economy_manager.total_fed_count if economy_manager != null else 0
			return (cur_fed - _order_fed_baseline) >= req_fed
		"require_cluster":
			var c_type: String = str(cond.get("cluster_type", ""))
			if cluster_merge_system != null:
				return cluster_merge_system.has_cluster(c_type)
			return grid_manager.count_item_everywhere(c_type) > 0
		_:
			return false
