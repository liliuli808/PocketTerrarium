class_name PlantGrowthSystem
extends Node

## 三段式植物成长系统：
## - 所有 category == "plant" 的物件按 data/catalog_items.json 的 grow_to_stage1_sec / grow_to_stage2_sec 精确推进
##   Stage 0 幼苗（缩放 0.45 / 产泡 0.30x）→ Stage 1 成长（0.75 / 0.60x）→ Stage 2 成熟（1.00 / 1.00x）
## - 自然计时 + 小喷壶按住 15x 催熟（受「祝福：润泽喷雾」加成）+ 魔法催熟露瞬间推进 300 秒
## - 全瓶成长光环（极光小灵鹿 +50%）与相邻成长光环（铃兰夜光草 / 瓢虫 +25% / +10%）生效

signal plant_registered(key: Vector3i, item_id: String)
signal plant_stage_changed(key: Vector3i, item_id: String, old_stage: int, new_stage: int)
signal plant_matured(key: Vector3i, item_id: String)
signal watering_accelerated(key: Vector3i, item_id: String, reduced_sec: float)
signal golden_rain_triggered(duration_sec: float)

const STAGE_SEEDLING: int = 0
const STAGE_GROWING: int = 1
const STAGE_MATURE: int = 2
const GOLDEN_RAIN_DURATION_SEC: float = 30.0
const GOLDEN_RAIN_CHANCE_PER_SEC: float = 0.02
const AURA_REFRESH_INTERVAL_SEC: float = 0.5

@export var grid_manager: GridManager
@export var item_database: ItemDatabase
@export var gacha_draft_system: GachaDraftSystem
@export var draft_manager: DraftManager
@export var feedback_manager: FeedbackManager

var enabled: bool = true

## Vector3i -> { "item_id": String, "elapsed": float, "stage": int }
var _plants: Dictionary = {}
## 存档恢复暂存：key_string -> elapsed
var _pending_restore: Dictionary = {}
var _rng := RandomNumberGenerator.new()

var _aura_dirty: bool = true
var _aura_timer: float = 0.0
var _global_grow_bonus: float = 0.0
var _adjacent_grow_bonus: Dictionary = {} # Vector3i -> float
var _golden_rain_remaining: float = 0.0


func _ready() -> void:
	_rng.randomize()
	if grid_manager != null:
		grid_manager.item_placed_3d.connect(_on_item_placed_3d)
		grid_manager.item_transformed_3d.connect(_on_item_transformed_3d)
		grid_manager.item_cleared_3d.connect(_on_item_cleared_3d)
		grid_manager.grid_state_restored.connect(_on_grid_state_restored)


func _process(delta: float) -> void:
	if not enabled:
		return
	advance_time(delta)


# ------------------------------------------------------------
# 查询接口
# ------------------------------------------------------------

func is_plant_item(item_id: String) -> bool:
	if item_database == null or not item_database.has_item(item_id):
		return false
	if item_database.get_item_category(item_id) != "plant":
		return false
	var data: Dictionary = item_database.get_item(item_id)
	return float(data.get("grow_to_stage2_sec", 0.0)) > 0.0


func get_stage1_sec(item_id: String) -> float:
	if item_database == null or not item_database.has_item(item_id):
		return 0.0
	return float((item_database.get_item(item_id) as Dictionary).get("grow_to_stage1_sec", 0.0))


func get_stage2_sec(item_id: String) -> float:
	if item_database == null or not item_database.has_item(item_id):
		return 0.0
	return float((item_database.get_item(item_id) as Dictionary).get("grow_to_stage2_sec", 0.0))


func has_plant(key: Vector3i) -> bool:
	return _plants.has(key)


func get_plant_item_id(key: Vector3i) -> String:
	if not _plants.has(key):
		return ""
	return str((_plants[key] as Dictionary).get("item_id", ""))


func get_elapsed(key: Vector3i) -> float:
	if not _plants.has(key):
		return 0.0
	return float((_plants[key] as Dictionary).get("elapsed", 0.0))


func get_stage(key: Vector3i) -> int:
	if not _plants.has(key):
		return STAGE_MATURE
	return int((_plants[key] as Dictionary).get("stage", STAGE_MATURE))


func get_remaining_sec(key: Vector3i) -> float:
	if not _plants.has(key):
		return 0.0
	var p: Dictionary = _plants[key] as Dictionary
	var total: float = get_stage2_sec(str(p.get("item_id", "")))
	return maxf(0.0, total - float(p.get("elapsed", 0.0)))


func get_stage_progress(key: Vector3i) -> float:
	if not _plants.has(key):
		return 1.0
	var p: Dictionary = _plants[key] as Dictionary
	var total: float = get_stage2_sec(str(p.get("item_id", "")))
	if total <= 0.0:
		return 1.0
	return clampf(float(p.get("elapsed", 0.0)) / total, 0.0, 1.0)


## 单格产泡阶段的成长倍率（非植物 / 成熟植物 = 1.0）
func get_stage_bubble_mult(key: Vector3i) -> float:
	if not _plants.has(key):
		return 1.0
	return BalanceConfig.get_stage_bubble_mult(int((_plants[key] as Dictionary).get("stage", STAGE_MATURE)))


func get_growing_plant_count() -> int:
	return _plants.size()


func is_golden_rain_active() -> bool:
	return _golden_rain_remaining > 0.0


func get_golden_rain_remaining() -> float:
	return _golden_rain_remaining


func get_growth_mult_for_key(key: Vector3i) -> float:
	_refresh_aura_cache_if_needed()
	var mult: float = 1.0 + _global_grow_bonus + float(_adjacent_grow_bonus.get(key, 0.0))
	if _golden_rain_remaining > 0.0:
		mult *= 2.0
	return mult


# ------------------------------------------------------------
# 时间推进与催熟
# ------------------------------------------------------------

## 推进自然成长时间（_process 每帧调用；自动化测试可直接传秒数快进）
func advance_time(delta_sec: float) -> void:
	if delta_sec <= 0.0:
		return
	if _golden_rain_remaining > 0.0:
		_golden_rain_remaining = maxf(0.0, _golden_rain_remaining - delta_sec)
	if _plants.is_empty():
		return
	_refresh_aura_cache_if_needed()
	_aura_timer += delta_sec
	if _aura_timer >= AURA_REFRESH_INTERVAL_SEC:
		_aura_timer = 0.0
		_aura_dirty = true

	var keys: Array = _plants.keys()
	for key_var: Variant in keys:
		var key: Vector3i = key_var as Vector3i
		if not _plants.has(key):
			continue
		var p: Dictionary = _plants[key] as Dictionary
		var item_id: String = str(p.get("item_id", ""))
		var total: float = get_stage2_sec(item_id)
		var cur_elapsed: float = float(p.get("elapsed", 0.0))
		if cur_elapsed >= total:
			continue
		var mult: float = 1.0 + _global_grow_bonus + float(_adjacent_grow_bonus.get(key, 0.0))
		if _golden_rain_remaining > 0.0:
			mult *= 2.0
		var next_elapsed: float = minf(total, cur_elapsed + delta_sec * mult)
		p["elapsed"] = next_elapsed
		_update_stage_from_elapsed(key, p, item_id)


## 小喷壶按住浇水：每秒推进 15.0 * (1 + blessing_water_boost) 秒成长进度
func accelerate_watering(key: Vector3i, delta_sec: float) -> float:
	if delta_sec <= 0.0 or not _plants.has(key):
		return 0.0
	var boost: float = 1.0
	if gacha_draft_system != null:
		boost += gacha_draft_system.get_blessing_value("water_splash_boost")
	var reduced: float = BalanceConfig.get_watering_accel_sec_per_sec() * boost * delta_sec
	var actual: float = accelerate_growth(key, reduced)
	if actual > 0.0:
		watering_accelerated.emit(key, get_plant_item_id(key), actual)
	return actual


## 直接推进指定植物的成长进度（魔法催熟露 / 彩虹阵雨）
func accelerate_growth(key: Vector3i, seconds: float) -> float:
	if seconds <= 0.0 or not _plants.has(key):
		return 0.0
	var p: Dictionary = _plants[key] as Dictionary
	var item_id: String = str(p.get("item_id", ""))
	var total: float = get_stage2_sec(item_id)
	var cur_elapsed: float = float(p.get("elapsed", 0.0))
	if cur_elapsed >= total:
		return 0.0
	var next_elapsed: float = minf(total, cur_elapsed + seconds)
	var actual: float = next_elapsed - cur_elapsed
	p["elapsed"] = next_elapsed
	_update_stage_from_elapsed(key, p, item_id)
	return actual


## 全瓶所有未成熟植物立即推进指定秒数（彩虹阵雨等奇遇）
func accelerate_all_plants(seconds: float) -> int:
	var affected: int = 0
	for key_var: Variant in _plants.keys():
		if accelerate_growth(key_var as Vector3i, seconds) > 0.0:
			affected += 1
	return affected


## 消耗 1 个 growth_potion（魔法催熟露）立刻推进 300 秒（需实际持有库存，避免沙盒轻点幼苗误触发）
func use_growth_potion(key: Vector3i) -> bool:
	if not _plants.has(key) or get_remaining_sec(key) <= 0.0:
		return false
	if draft_manager == null or int(draft_manager.get_inventory().get("growth_potion", 0)) <= 0:
		return false
	if not draft_manager.consume_item("growth_potion"):
		return false
	accelerate_growth(key, BalanceConfig.get_growth_potion_reduce_sec())
	return true


## 浇水时按「传说祝福：黄金星露雨」等级概率触发 30 秒黄金雨
func roll_golden_rain(delta_sec: float) -> bool:
	if delta_sec <= 0.0 or _golden_rain_remaining > 0.0:
		return false
	if gacha_draft_system == null:
		return false
	var level: int = gacha_draft_system.get_blessing_level_by_key("golden_rain_frenzy")
	if level <= 0:
		return false
	if _rng.randf() < GOLDEN_RAIN_CHANCE_PER_SEC * float(level) * delta_sec:
		trigger_golden_rain(GOLDEN_RAIN_DURATION_SEC)
		return true
	return false


func trigger_golden_rain(duration_sec: float = GOLDEN_RAIN_DURATION_SEC) -> void:
	_golden_rain_remaining = maxf(_golden_rain_remaining, duration_sec)
	golden_rain_triggered.emit(duration_sec)


func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value


# ------------------------------------------------------------
# 网格事件
# ------------------------------------------------------------

func _on_item_placed_3d(key: Vector3i, item_id: String, _replaced_item_id: String) -> void:
	_aura_dirty = true
	_plants.erase(key)
	if not is_plant_item(item_id):
		return
	var total: float = get_stage2_sec(item_id)
	var elapsed: float = 0.0
	if _pending_restore.has(_key_to_string(key)):
		elapsed = clampf(float(_pending_restore[_key_to_string(key)]), 0.0, total)
		_pending_restore.erase(_key_to_string(key))
	_register_plant(key, item_id, elapsed)


func _on_item_transformed_3d(key: Vector3i, new_item_id: String, _old_item_id: String) -> void:
	_aura_dirty = true
	_plants.erase(key)
	if not is_plant_item(new_item_id):
		return
	# 杂交 / 合体 / 生态反应诞生的新植物直接视为成熟个体
	_register_plant(key, new_item_id, get_stage2_sec(new_item_id))


func _on_item_cleared_3d(key: Vector3i, _removed_item_id: String) -> void:
	_aura_dirty = true
	_plants.erase(key)


func _on_grid_state_restored() -> void:
	_aura_dirty = true
	_plants.clear()
	if grid_manager == null:
		return
	for key_var: Variant in grid_manager.get_all_keys_3d():
		var key: Vector3i = key_var as Vector3i
		var item_id: String = grid_manager.get_item_id_3d(key)
		if item_id.is_empty() or not is_plant_item(item_id):
			continue
		var total: float = get_stage2_sec(item_id)
		var k_str: String = _key_to_string(key)
		var elapsed: float = total
		if _pending_restore.has(k_str):
			elapsed = clampf(float(_pending_restore[k_str]), 0.0, total)
		_register_plant(key, item_id, elapsed)
	_pending_restore.clear()


func _register_plant(key: Vector3i, item_id: String, elapsed: float) -> void:
	var total: float = get_stage2_sec(item_id)
	var stage: int = _compute_stage(item_id, elapsed)
	_plants[key] = {
		"item_id": item_id,
		"elapsed": clampf(elapsed, 0.0, total),
		"stage": stage,
	}
	_apply_visual_scale(key, stage)
	plant_registered.emit(key, item_id)


func _update_stage_from_elapsed(key: Vector3i, p: Dictionary, item_id: String) -> void:
	var old_stage: int = int(p.get("stage", STAGE_SEEDLING))
	var new_stage: int = _compute_stage(item_id, float(p.get("elapsed", 0.0)))
	if new_stage == old_stage:
		return
	p["stage"] = new_stage
	_apply_visual_scale(key, new_stage)
	plant_stage_changed.emit(key, item_id, old_stage, new_stage)
	if new_stage == STAGE_MATURE:
		plant_matured.emit(key, item_id)


func _compute_stage(item_id: String, elapsed: float) -> int:
	var s1: float = get_stage1_sec(item_id)
	var s2: float = get_stage2_sec(item_id)
	if elapsed >= s2:
		return STAGE_MATURE
	if elapsed >= s1:
		return STAGE_GROWING
	return STAGE_SEEDLING


func _apply_visual_scale(key: Vector3i, stage: int) -> void:
	if grid_manager == null:
		return
	var visual: Node3D = grid_manager.get_item_visual_3d(key)
	if visual == null:
		var anchor: Node3D = grid_manager.get_item_anchor_3d(key)
		if anchor == null or anchor.get_child_count() == 0:
			return
		visual = anchor.get_child(anchor.get_child_count() - 1) as Node3D
	if visual == null:
		return
	# 若放置时的 Q 弹 Tween 仍在跑向 Vector3.ONE，必须先终止以免下帧覆写幼苗/成长期缩放
	if visual.has_meta("_feedback_tween"):
		var tw_var: Variant = visual.get_meta("_feedback_tween")
		if tw_var is Tween and (tw_var as Tween).is_valid():
			(tw_var as Tween).kill()
		visual.remove_meta("_feedback_tween")
	var s: float = BalanceConfig.get_stage_visual_scale(stage)
	visual.scale = Vector3.ONE * s
	visual.set_meta("growth_stage", stage)
	visual.set_meta("growth_scale", s)


# ------------------------------------------------------------
# 光环缓存
# ------------------------------------------------------------

func _refresh_aura_cache_if_needed() -> void:
	if not _aura_dirty:
		return
	_refresh_aura_cache()


func _refresh_aura_cache() -> void:
	_aura_dirty = false
	_adjacent_grow_bonus.clear()
	_global_grow_bonus = 0.0
	if grid_manager == null or item_database == null:
		return

	var aura_sources: Array[Dictionary] = [] # { "key": Vector3i, "type": String, "value": float, "layer": int }
	for key_var: Variant in grid_manager.get_all_keys_3d():
		var key: Vector3i = key_var as Vector3i
		var item_id: String = grid_manager.get_item_id_3d(key)
		if item_id.is_empty():
			continue
		var data: Dictionary = item_database.get_item(item_id)
		var aura_type_raw: Variant = data.get("aura_type", null)
		if aura_type_raw == null:
			continue
		var aura_type: String = str(aura_type_raw)
		var aura_val: float = float(data.get("aura_value", 0.0))
		if aura_type == "global_grow_speed":
			_global_grow_bonus += aura_val
		elif aura_type == "adjacent_grow_speed":
			aura_sources.append({"key": key, "type": aura_type, "value": aura_val, "layer": key.x})
		elif aura_type == "auto_water_below" and key.x == GridManager.LAYER_SKY:
			# 云端细雨云：持续滋润并加速正下方地表幼苗成长 (+30%)
			var sk_below := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, HexMath.key_to_2d(key))
			if grid_manager.has_cell_3d(sk_below):
				_adjacent_grow_bonus[sk_below] = float(_adjacent_grow_bonus.get(sk_below, 0.0)) + 0.30 * maxf(1.0, aura_val)
		elif aura_type == "cross_layer_hydrate" and key.x == GridManager.LAYER_UNDERGROUND:
			# 地下暗泉：持续润湿并加速正上方地表幼苗成长 (+30%)
			var sk_above := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, HexMath.key_to_2d(key))
			if grid_manager.has_cell_3d(sk_above):
				_adjacent_grow_bonus[sk_above] = float(_adjacent_grow_bonus.get(sk_above, 0.0)) + 0.30 * maxf(1.0, aura_val)

	for src: Dictionary in aura_sources:
		var sk: Vector3i = src["key"] as Vector3i
		var layer: int = int(src["layer"])
		for nb: Vector2i in HexMath.get_neighbors(HexMath.key_to_2d(sk), grid_manager.grid_radius):
			var nk := HexMath.axial_to_3d(layer, nb)
			if grid_manager.has_cell_3d(nk):
				_adjacent_grow_bonus[nk] = float(_adjacent_grow_bonus.get(nk, 0.0)) + float(src["value"])


# ------------------------------------------------------------
# 存档
# ------------------------------------------------------------

func export_state() -> Dictionary:
	var out: Dictionary = {}
	for key_var: Variant in _plants.keys():
		var p: Dictionary = _plants[key_var] as Dictionary
		out[_key_to_string(key_var as Vector3i)] = float(p.get("elapsed", 0.0))
	return {"plants": out}


func import_state(state: Dictionary) -> void:
	_pending_restore.clear()
	if state.has("plants") and state["plants"] is Dictionary:
		for k_var: Variant in (state["plants"] as Dictionary).keys():
			_pending_restore[str(k_var)] = float((state["plants"] as Dictionary)[k_var])
	if grid_manager == null:
		return
	# 若网格已经恢复完毕，则立即套用到现有植物
	var any_cell: bool = false
	for key_var: Variant in grid_manager.get_all_keys_3d():
		var key: Vector3i = key_var as Vector3i
		var item_id: String = grid_manager.get_item_id_3d(key)
		if item_id.is_empty():
			continue
		any_cell = true
		if not is_plant_item(item_id):
			continue
		var total: float = get_stage2_sec(item_id)
		var k_str: String = _key_to_string(key)
		var elapsed: float = total
		if _pending_restore.has(k_str):
			elapsed = clampf(float(_pending_restore[k_str]), 0.0, total)
		_plants.erase(key)
		_register_plant(key, item_id, elapsed)
	if any_cell:
		_pending_restore.clear()


## 清空所有植物的成长追踪（重置瓶子 / 开新探索局时调用）
func reset_all_plants() -> void:
	_plants.clear()
	_pending_restore.clear()
	_adjacent_grow_bonus.clear()
	_global_grow_bonus = 0.0
	_aura_dirty = true


func _key_to_string(key: Vector3i) -> String:
	return "%d,%d,%d" % [key.x, key.y, key.z]
