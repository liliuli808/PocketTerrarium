class_name BalanceConfig
extends RefCounted

## 读取 data/balance_constants.json，为植物成长 / 产泡公式 / 抽卡 / 离线收益提供统一数值来源。

const BALANCE_JSON_PATH: String = "res://data/balance_constants.json"

static var _data: Dictionary = {}
static var _loaded: bool = false


static func reload(json_path: String = BALANCE_JSON_PATH) -> bool:
	_data = {}
	_loaded = false
	if not FileAccess.file_exists(json_path):
		push_error("[BalanceConfig] Missing balance config: %s" % json_path)
		return false
	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		push_error("[BalanceConfig] Failed to open %s (err=%d)" % [json_path, FileAccess.get_open_error()])
		return false
	var text: String = file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		push_error("[BalanceConfig] JSON parse error in %s: %s" % [json_path, json.get_error_message()])
		return false
	_data = (json.data as Dictionary).duplicate(true)
	_loaded = true
	return true


static func get_data() -> Dictionary:
	if not _loaded:
		reload()
	return _data


static func get_value(key: String, default_value: Variant = null) -> Variant:
	var d: Dictionary = get_data()
	return d.get(key, default_value)


# ---- 成长阶段 ----

static func get_growth_stage(stage: int) -> Dictionary:
	var stages: Array = get_value("growth_stages", []) as Array
	for s_var: Variant in stages:
		if s_var is Dictionary and int((s_var as Dictionary).get("stage", -1)) == stage:
			return (s_var as Dictionary).duplicate(true)
	return {}


static func get_stage_visual_scale(stage: int) -> float:
	var s: Dictionary = get_growth_stage(stage)
	return float(s.get("visual_scale", 1.0))


static func get_stage_bubble_mult(stage: int) -> float:
	var s: Dictionary = get_growth_stage(stage)
	return float(s.get("bubble_rate_mult", 1.0))


static func get_watering_accel_sec_per_sec() -> float:
	return float(get_value("watering_accel_sec_per_sec", 15.0))


static func get_growth_potion_reduce_sec() -> float:
	return float(get_value("growth_potion_reduce_sec", 300.0))


# ---- 星级 ----

static func get_star_mult(star: int) -> float:
	var table: Dictionary = get_value("star_multipliers", {}) as Dictionary
	return float(table.get(str(clampi(star, 1, 5)), 1.0))


static func get_max_star_duplicate_refund(rarity: String) -> int:
	var table: Dictionary = get_value("max_star_duplicate_refund_dew", {}) as Dictionary
	return int(table.get(rarity, 0))


static func get_expansion_cost(key: String) -> int:
	var table: Dictionary = get_value("expansion_costs_dew", {}) as Dictionary
	return int(table.get(key, 0))


# ---- 离线 / 随机事件 / 初始库存 ----

static func get_offline_config(key: String, default_value: float = 0.0) -> float:
	var cfg: Dictionary = get_value("offline_config", {}) as Dictionary
	return float(cfg.get(key, default_value))


static func get_random_event_config(key: String, default_value: float = 0.0) -> float:
	var cfg: Dictionary = get_value("random_event_config", {}) as Dictionary
	return float(cfg.get(key, default_value))


static func get_starting_inventory() -> Dictionary:
	var inv: Dictionary = get_value("starting_inventory", {}) as Dictionary
	return inv.duplicate(true)


static func get_starting_dew() -> int:
	return int(get_starting_inventory().get("dew", 80))


static func get_starting_free_tickets() -> int:
	return int(get_starting_inventory().get("free_tickets", 0))
