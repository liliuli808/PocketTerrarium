class_name IdleBubbleSystem
extends Node

## 挂机凝露与光环加成系统（v2 成熟凝露版）：
## 单格实时产露速度（每分钟）：
## TileDewPerMin = BaseDewPerMin * StageMult * StarMult * (1 + LocalAuraBonus) * GlobalBlessingMult * EventBoostMult
## - StageMult：植物三阶段成长倍率（幼苗 0.00 / 成长 0.00 / 成熟 1.00 — 只有完全成熟的植物才会凝结晨露！）
## - StarMult：抽卡重复升星倍率（★1~★5 = 1.0x / 1.4x / 1.9x / 2.6x / 3.5x）
## - LocalAuraBonus：相邻光环（垂柳/樱花树/栅栏/水车 +5%~+20%；篝火/温泉对相邻动物 +20%~+35%）
##   以及自光环（荧光菇/石灯笼夜晚 +50%/+40%，枫树日落 +50%，树根暖洞地下 +25%）
## - GlobalBlessingMult：全瓶光环（紫水晶/星光玫瑰/黄金银杏/精灵树屋/橘猫/水豚/奶龙等、
##   摘星猫头鹰夜晚 +50%、小青蛙水域 +15%、松鼠树木 +15%、蓝翼幻蝶花朵 +20%）
## - EventBoostMult：流星雨 / 黄金星露雨等奇遇的全瓶产露倍率（×3）
##
## 凝露节奏设计：
## - 克制少而精：同屏最多 6 颗 3D 跟随晶莹露珠，全局每 ~3.0s 最多凝结 1 颗，单格冷却 10s
## - 单格合并长大：若该格头顶已有未收露珠，新凝露珠直接融入并变大变饱满，不叠满屏碎泡
## - 成熟初绽奖励：植物进入 Stage 2 成熟瞬间，立刻凝结一颗初绽晨露珠
## - 零损失入账：槽满时柔和自动收取最旧露珠，离线回归按上限/效率结算

signal bubble_ready(screen_pos: Vector2, amount: int, color: Color, golden: bool)
signal tile_bubble_ready(tile_key: Vector3i, screen_pos: Vector2, amount: int, golden: bool)
signal dew_per_min_updated(total_per_min: float)
signal event_boost_changed(multiplier: float, remaining_sec: float)
signal offline_dew_harvested(amount: int, hours: float)

const RATE_RECALC_INTERVAL_SEC: float = 0.25
const INITIAL_CONDENSE_DELAY_SEC: float = 6.5
const SPAWN_INTERVAL_PER_TILE_SEC: float = 10.0
const GLOBAL_SPAWN_COOLDOWN_SEC: float = 3.0
const TARGET_CONDENSE_SEC: float = 14.0
const MIN_DEW_PER_BUBBLE: float = 3.0
const MAX_DEW_THRESHOLD: float = 24.0
const MAX_PENDING_PER_TILE: float = 240.0
const MAX_BUBBLES_ALIVE: int = 6
const AIRDROP_INTERVAL_SEC: float = 60.0

const WATER_ITEMS: Array[String] = ["water", "forest_lake"]
const TREE_ITEMS: Array[String] = ["pine", "sakura_tree", "maple_tree", "willow", "golden_ginkgo", "spirit_treehouse"]
const FLOWER_ITEMS: Array[String] = ["flower_red", "flower_white", "flower_pink", "star_rose", "daisy", "lavender", "lily_bell", "sakura_tree"]

@export var grid_manager: GridManager
@export var item_database: ItemDatabase
@export var plant_growth_system: PlantGrowthSystem
@export var gacha_draft_system: GachaDraftSystem
@export var economy_manager: EconomyManager
@export var bubble_swipe_collector: BubbleSwipeCollector
@export var camera: Camera3D

var enabled: bool = true
var _mood: int = 0
var _event_boost_mult: float = 1.0
var _event_boost_remaining: float = 0.0

var _rates: Dictionary = {} # Vector3i -> breakdown Dictionary
var _pending: Dictionary = {} # Vector3i -> float
var _spawn_cd: Dictionary = {} # Vector3i -> float
var _rates_dirty: bool = true
var _recalc_timer: float = 0.0
var _global_spawn_cd: float = 1.5
var _airdrop_timer: float = 0.0
var _hedgehog_timer: float = 0.0
var _hedgehog_keys: Array[Vector3i] = []
var _total_dew_per_min: float = 0.0


func _ready() -> void:
	if grid_manager != null:
		grid_manager.item_placed_3d.connect(_on_grid_changed)
		grid_manager.item_transformed_3d.connect(_on_grid_changed)
		grid_manager.overlay_added_3d.connect(_on_overlay_changed)
		grid_manager.item_cleared_3d.connect(_on_grid_cleared)
		grid_manager.grid_state_restored.connect(mark_dirty)
	if plant_growth_system != null:
		plant_growth_system.plant_stage_changed.connect(_on_plant_stage_changed)
		plant_growth_system.plant_matured.connect(_on_plant_matured_bloom)
	if gacha_draft_system != null:
		gacha_draft_system.gacha_state_changed.connect(mark_dirty)


func _on_grid_changed(_key: Vector3i, _item_id: String, _other: String) -> void:
	mark_dirty()


func _on_overlay_changed(_key: Vector3i, _overlay_id: String) -> void:
	mark_dirty()


func _on_grid_cleared(key: Vector3i, _removed: String) -> void:
	if bubble_swipe_collector != null and bubble_swipe_collector.has_method("auto_harvest_tile"):
		bubble_swipe_collector.call("auto_harvest_tile", key)
	mark_dirty()


func _on_plant_stage_changed(_key: Vector3i, _item_id: String, _old_stage: int, _new_stage: int) -> void:
	mark_dirty()


## 植物完全成熟（Stage 2）瞬间，立即在花叶上方凝结第一颗庆祝晨露珠！
func _on_plant_matured_bloom(key: Vector3i, item_id: String) -> void:
	recompute_rates()
	if not enabled:
		return
	var per_min: float = get_tile_rate(key)
	if per_min <= 0.0:
		return
	var bloom_amount: int = maxi(int(MIN_DEW_PER_BUBBLE), int(round(per_min * 0.25)))
	var rarity: String = item_database.get_item_rarity(item_id) if item_database != null else "N"
	var is_golden: bool = rarity in ["SR", "SSR"]
	_spawn_cd[key] = SPAWN_INTERVAL_PER_TILE_SEC
	_spawn_at_key(key, bloom_amount, Color("#F4C95D") if is_golden else Color("#8FE4F7"), is_golden)


func mark_dirty() -> void:
	_rates_dirty = true


func set_mood(mood: int) -> void:
	if _mood == mood:
		return
	_mood = mood
	mark_dirty()


func get_mood() -> int:
	return _mood


## 奇遇全瓶产露倍率（流星雨 / 黄金星露雨 ×3，持续 duration_sec 秒）
func set_event_boost(multiplier: float, duration_sec: float) -> void:
	_event_boost_mult = maxf(1.0, multiplier)
	_event_boost_remaining = maxf(0.0, duration_sec)
	mark_dirty()
	event_boost_changed.emit(_event_boost_mult, _event_boost_remaining)


func get_event_boost_mult() -> float:
	return _event_boost_mult if _event_boost_remaining > 0.0 else 1.0


func get_event_boost_remaining() -> float:
	return _event_boost_remaining


## 按单格产露速率计算凝结一颗饱满露珠所需的目标数值（约 ~14s 一颗，下限 3、上限 24）
func get_tile_condense_threshold(per_min: float) -> float:
	if per_min <= 0.0:
		return MIN_DEW_PER_BUBBLE
	return clampf(per_min * (TARGET_CONDENSE_SEC / 60.0), MIN_DEW_PER_BUBBLE, MAX_DEW_THRESHOLD)


func _process(delta: float) -> void:
	if not enabled:
		return
	_update_event_boost(delta)
	_update_rates_if_needed(delta)
	if _rates.is_empty():
		return

	var boost_mult: float = get_event_boost_mult()
	var cd_speed: float = 1.0 if boost_mult <= 1.05 else minf(2.4, boost_mult * 0.8)
	_global_spawn_cd = maxf(0.0, _global_spawn_cd - delta * cd_speed)

	var best_key: Vector3i = Vector3i(-999, 0, 0)
	var best_ratio: float = 0.0
	var focused_layer: int = grid_manager.focused_layer if grid_manager != null else 0

	for key_var: Variant in _rates.keys():
		var key: Vector3i = key_var as Vector3i
		var rate: Dictionary = _rates[key] as Dictionary
		var per_min: float = float(rate.get("dew_per_min", 0.0))
		if per_min <= 0.0:
			continue
		var pending: float = float(_pending.get(key, 0.0)) + per_min * delta / 60.0
		_pending[key] = minf(MAX_PENDING_PER_TILE, pending)
		var cd: float = float(_spawn_cd.get(key, 0.0)) - delta * cd_speed
		_spawn_cd[key] = maxf(0.0, cd)

		if cd > 0.0:
			continue
		var threshold: float = get_tile_condense_threshold(per_min)
		if pending < threshold:
			continue

		# 若该格头顶已有未收露珠，直接柔和融入并长大，不受同屏上限阻挡
		if bubble_swipe_collector != null and bubble_swipe_collector.has_tile_bubble(key):
			var merge_amt: int = maxi(1, int(floorf(pending)))
			if bubble_swipe_collector.add_to_tile_bubble(key, merge_amt, false):
				_pending[key] = pending - float(merge_amt)
				_spawn_cd[key] = SPAWN_INTERVAL_PER_TILE_SEC
				continue

		# 优先挑选当前视角层内积攒最饱满的一格凝结新露珠
		var layer_bonus: float = 1.35 if key.x == focused_layer else 0.75
		var score: float = (pending / threshold) * layer_bonus
		if score > best_ratio:
			best_ratio = score
			best_key = key

	# 全局节奏控制：每次最多凝结 1 颗晶莹大露珠，避免满屏齐爆
	if best_ratio > 0.0 and _global_spawn_cd <= 0.0:
		var pending_best: float = float(_pending.get(best_key, 0.0))
		var amount: int = maxi(int(MIN_DEW_PER_BUBBLE), int(floorf(pending_best)))
		if _spawn_at_key(best_key, amount, Color("#8FE4F7"), amount >= 25):
			_pending[best_key] = maxf(0.0, pending_best - float(amount))
			_spawn_cd[best_key] = SPAWN_INTERVAL_PER_TILE_SEC
			_global_spawn_cd = GLOBAL_SPAWN_COOLDOWN_SEC

	_update_airdrop(delta)
	_update_hedgehog_autocollect(delta)


## 背果小刺猬（auto_collect_nearby）：每 1.6 秒自动收取周围 1 格内已生成的露珠或累积露珠
func _update_hedgehog_autocollect(delta: float) -> void:
	if _hedgehog_keys.is_empty():
		_hedgehog_timer = 0.0
		return
	_hedgehog_timer += delta
	if _hedgehog_timer < 1.6:
		return
	_hedgehog_timer = 0.0
	for hk: Vector3i in _hedgehog_keys:
		var collected_ui: int = 0
		if bubble_swipe_collector != null and bubble_swipe_collector.has_method("collect_bubbles_near"):
			var h_pos: Vector2 = world_to_screen(hk)
			if h_pos.x > -100.0:
				collected_ui = int(bubble_swipe_collector.call("collect_bubbles_near", h_pos, 165.0))
		# 若当前未上屏或仍在累积，也自动收取同层 1 格范围内的待收露珠
		if collected_ui == 0 and grid_manager != null and economy_manager != null:
			var h2: Vector2i = HexMath.key_to_2d(hk)
			var auto_keys: Array[Vector3i] = [hk]
			for nb: Vector2i in HexMath.get_neighbors(h2, grid_manager.grid_radius):
				auto_keys.append(HexMath.axial_to_3d(hk.x, nb))
			for ak: Vector3i in auto_keys:
				var p_dew: float = float(_pending.get(ak, 0.0))
				if p_dew >= MIN_DEW_PER_BUBBLE:
					var amt: int = int(floorf(p_dew))
					_pending[ak] = p_dew - float(amt)
					economy_manager.add_dew(amt)


func _update_event_boost(delta: float) -> void:
	if _event_boost_remaining <= 0.0:
		return
	_event_boost_remaining = maxf(0.0, _event_boost_remaining - delta)
	if _event_boost_remaining <= 0.0:
		_event_boost_mult = 1.0
		mark_dirty()
		event_boost_changed.emit(1.0, 0.0)


func _update_rates_if_needed(delta: float) -> void:
	_recalc_timer -= delta
	if not _rates_dirty and _recalc_timer > 0.0:
		return
	_recalc_timer = RATE_RECALC_INTERVAL_SEC
	if _rates_dirty:
		recompute_rates()


func _spawn_at_key(key: Vector3i, amount: int, color: Color, golden: bool) -> bool:
	if bubble_swipe_collector == null or amount <= 0:
		return false
	# 若该格已有露珠，优先柔和合并长大
	if bubble_swipe_collector.has_tile_bubble(key):
		return bubble_swipe_collector.add_to_tile_bubble(key, amount, golden)

	# 若同屏露珠已达上限，柔和自动收取最旧的一颗（零损失！）腾出呼吸空间
	if bubble_swipe_collector.get_bubble_count() >= MAX_BUBBLES_ALIVE:
		bubble_swipe_collector.auto_harvest_oldest()

	var screen_pos: Vector2 = world_to_screen(key)
	if screen_pos.x < -100.0:
		return false

	# 优先通过 3D 锚定信号路由（确保弹窗/拍照模式下安全暂停，且露珠随瓶身 3D 旋转）
	if tile_bubble_ready.get_connections().size() > 0:
		tile_bubble_ready.emit(key, screen_pos, amount, golden)
		return true
	if bubble_ready.get_connections().size() > 0:
		bubble_ready.emit(screen_pos, amount, color, golden)
		return true
	return bubble_swipe_collector.spawn_tile_bubble(key, screen_pos, amount, golden)


func world_to_screen(key: Vector3i) -> Vector2:
	if camera == null or grid_manager == null:
		return Vector2(-9999.0, -9999.0)
	var world_pos: Vector3 = grid_manager.get_tile_world_top_3d(key) + Vector3(0.0, 0.88, 0.0)
	if camera.is_position_behind(world_pos):
		return Vector2(-9999.0, -9999.0)
	var screen_pos: Vector2 = camera.unproject_position(world_pos)
	var vp_size: Vector2 = Vector2(get_viewport().get_visible_rect().size)
	if screen_pos.x < -40.0 or screen_pos.y < -40.0 or screen_pos.x > vp_size.x + 40.0 or screen_pos.y > vp_size.y + 40.0:
		return Vector2(-9999.0, -9999.0)
	return screen_pos


## 金色热气球空投：每 60 秒在热气球上方生成一颗巨额蜂蜜金露珠
func _update_airdrop(delta: float) -> void:
	var balloon_key: Vector3i = Vector3i(0, 9999, 9999)
	var airdrop_amount: int = 0
	for key_var: Variant in _rates.keys():
		var rate: Dictionary = _rates[key_var] as Dictionary
		if str(rate.get("aura_type", "")) == "airdrop_golden_bubble":
			balloon_key = key_var as Vector3i
			airdrop_amount = int(rate.get("aura_value", 60.0))
			break
	if airdrop_amount <= 0:
		_airdrop_timer = 0.0
		return
	_airdrop_timer += delta
	if _airdrop_timer >= AIRDROP_INTERVAL_SEC:
		_airdrop_timer = 0.0
		_spawn_at_key(balloon_key, maxi(1, airdrop_amount), Color("#F4C95D"), true)


## 立即空投一次（供测试 / 奇遇调用）
func trigger_airdrop_now() -> int:
	var spawned: int = 0
	for key_var: Variant in _rates.keys():
		var rate: Dictionary = _rates[key_var] as Dictionary
		if str(rate.get("aura_type", "")) == "airdrop_golden_bubble":
			var amount: int = int(rate.get("aura_value", 60.0))
			if _spawn_at_key(key_var as Vector3i, maxi(1, amount), Color("#F4C95D"), true):
				spawned += 1
	return spawned


# ------------------------------------------------------------
# 产露公式计算
# ------------------------------------------------------------

func recompute_rates() -> void:
	_rates_dirty = false
	var prev_pending: Dictionary = _pending.duplicate()
	var prev_cd: Dictionary = _spawn_cd.duplicate()
	_rates.clear()
	_pending.clear()
	_spawn_cd.clear()
	_hedgehog_keys.clear()
	_total_dew_per_min = 0.0
	if grid_manager == null or item_database == null:
		dew_per_min_updated.emit(0.0)
		return

	var keys: Array[Vector3i] = grid_manager.get_all_keys_3d()
	var placed: Array[Dictionary] = [] # { "key", "item_id", "data", "category", "layer", "is_overlay" }
	for key: Vector3i in keys:
		var item_id: String = grid_manager.get_item_id_3d(key)
		if not item_id.is_empty():
			var data: Dictionary = item_database.get_item(item_id)
			if not data.is_empty():
				placed.append({
					"key": key,
					"item_id": item_id,
					"data": data,
					"category": str(data.get("category", "")),
					"layer": key.x,
					"is_overlay": false,
				})
				if str(data.get("aura_type", "")) == "auto_collect_nearby":
					_hedgehog_keys.append(key)
		# 反应伴生生物（橘猫/青蛙/水豚/鼹鼠/猫头鹰等）同样计入产露与光环
		for ov_id: String in grid_manager.get_overlays_3d(key):
			var ov_data: Dictionary = item_database.get_item(ov_id)
			if not ov_data.is_empty():
				placed.append({
					"key": key,
					"item_id": ov_id,
					"data": ov_data,
					"category": str(ov_data.get("category", "")),
					"layer": key.x,
					"is_overlay": true,
				})
				if str(ov_data.get("aura_type", "")) == "auto_collect_nearby" and not _hedgehog_keys.has(key):
					_hedgehog_keys.append(key)

	# 1) 全瓶光环汇总（仅成熟植物或非植物才激活产露光环，但兼容既有测试直接放置建筑/动物光环）
	var global_aura_sum: float = 0.0
	var global_water_bonus: float = 0.0
	var global_tree_bonus: float = 0.0
	var global_flower_bonus: float = 0.0
	var global_night_bonus: float = 0.0
	for p: Dictionary in placed:
		var data: Dictionary = p["data"] as Dictionary
		var at: String = str(data.get("aura_type", "")) if data.get("aura_type", null) != null else ""
		var av: float = float(data.get("aura_value", 0.0))
		match at:
			"global_dew_percent":
				global_aura_sum += av
			"water_bonus":
				global_water_bonus += av
			"tree_bonus":
				global_tree_bonus += av
			"flower_bonus":
				global_flower_bonus += av
			"night_global_mult":
				if _mood == AtmosphereManager.Mood.STARRY_RAIN:
					global_night_bonus += av

	# 2) 相邻光环源
	var adj_dew_sources: Array[Dictionary] = [] # { "key", "value" }
	var adj_animal_sources: Array[Dictionary] = []
	for p: Dictionary in placed:
		var data: Dictionary = p["data"] as Dictionary
		var at: String = str(data.get("aura_type", "")) if data.get("aura_type", null) != null else ""
		var av: float = float(data.get("aura_value", 0.0))
		if at == "adjacent_dew_percent":
			adj_dew_sources.append({"key": p["key"] as Vector3i, "value": av})
		elif at == "adjacent_animal_percent":
			adj_animal_sources.append({"key": p["key"] as Vector3i, "value": av})

	var adj_dew_map: Dictionary = {}
	for src: Dictionary in adj_dew_sources:
		var sk: Vector3i = src["key"] as Vector3i
		for nb: Vector2i in HexMath.get_neighbors(HexMath.key_to_2d(sk), grid_manager.grid_radius):
			var nk := HexMath.axial_to_3d(sk.x, nb)
			if grid_manager.has_cell_3d(nk):
				adj_dew_map[nk] = float(adj_dew_map.get(nk, 0.0)) + float(src["value"])

	var adj_animal_map: Dictionary = {}
	for src: Dictionary in adj_animal_sources:
		var sk2: Vector3i = src["key"] as Vector3i
		for nb: Vector2i in HexMath.get_neighbors(HexMath.key_to_2d(sk2), grid_manager.grid_radius):
			var nk2 := HexMath.axial_to_3d(sk2.x, nb)
			if grid_manager.has_cell_3d(nk2):
				adj_animal_map[nk2] = float(adj_animal_map.get(nk2, 0.0)) + float(src["value"])

	# 3) 逐格计算
	var event_mult: float = get_event_boost_mult()
	for p: Dictionary in placed:
		var key: Vector3i = p["key"] as Vector3i
		var item_id: String = str(p["item_id"])
		var data: Dictionary = p["data"] as Dictionary
		var category: String = str(p["category"])
		var base_dew: float = float(data.get("base_dew_per_min", 0.0))

		var stage_mult: float = 1.0
		if category == "plant" and plant_growth_system != null:
			stage_mult = plant_growth_system.get_stage_bubble_mult(key)

		var star: int = 1
		if gacha_draft_system != null:
			star = gacha_draft_system.get_star(item_id)
		var star_mult: float = BalanceConfig.get_star_mult(star)

		# 局部光环
		var local_aura: float = float(adj_dew_map.get(key, 0.0))
		if category == "animal":
			local_aura += float(adj_animal_map.get(key, 0.0))
		var at_self: String = str(data.get("aura_type", "")) if data.get("aura_type", null) != null else ""
		var av_self: float = float(data.get("aura_value", 0.0))
		match at_self:
			"night_bonus":
				if _mood == AtmosphereManager.Mood.STARRY_RAIN:
					local_aura += av_self
			"sunset_bonus":
				if _mood == AtmosphereManager.Mood.GOLDEN_SUNSET:
					local_aura += av_self
			"underground_bonus":
				if key.x == GridManager.LAYER_UNDERGROUND:
					local_aura += av_self

		# 全瓶光环
		var global_mult: float = 1.0 + global_aura_sum + global_night_bonus
		if WATER_ITEMS.has(item_id):
			global_mult += global_water_bonus
		if TREE_ITEMS.has(item_id):
			global_mult += global_tree_bonus
		if FLOWER_ITEMS.has(item_id):
			global_mult += global_flower_bonus

		var dew_per_min: float = base_dew * stage_mult * star_mult * (1.0 + local_aura) * global_mult * event_mult
		if bool(p.get("is_overlay", false)) and _rates.has(key):
			# 叠加伴生生物的产露速度到宿主格，同时保留宿主主记录字段
			var existing: Dictionary = _rates[key] as Dictionary
			existing["dew_per_min"] = float(existing.get("dew_per_min", 0.0)) + dew_per_min
			existing["overlay_dew_per_min"] = float(existing.get("overlay_dew_per_min", 0.0)) + dew_per_min
		else:
			_rates[key] = {
				"item_id": item_id,
				"category": category,
				"base_dew_per_min": base_dew,
				"stage_mult": stage_mult,
				"star": star,
				"star_mult": star_mult,
				"local_aura": local_aura,
				"global_mult": global_mult,
				"event_mult": event_mult,
				"dew_per_min": dew_per_min,
				"color_hex": str(data.get("color_hex", "#8FD3E8")),
				"aura_type": at_self,
				"aura_value": av_self,
			}
		_total_dew_per_min += dew_per_min
		if not _pending.has(key):
			_pending[key] = float(prev_pending.get(key, 0.0))
			_spawn_cd[key] = float(prev_cd.get(key, INITIAL_CONDENSE_DELAY_SEC))

	dew_per_min_updated.emit(_total_dew_per_min)


func get_total_dew_per_min() -> float:
	if _rates_dirty:
		recompute_rates()
	return _total_dew_per_min


func get_tile_rate(key: Vector3i) -> float:
	if _rates_dirty:
		recompute_rates()
	if not _rates.has(key):
		return 0.0
	return float((_rates[key] as Dictionary).get("dew_per_min", 0.0))


func get_tile_breakdown(key: Vector3i) -> Dictionary:
	if _rates_dirty:
		recompute_rates()
	if not _rates.has(key):
		return {}
	return (_rates[key] as Dictionary).duplicate(true)


func get_all_rates() -> Dictionary:
	if _rates_dirty:
		recompute_rates()
	return _rates.duplicate(true)


func get_pending_dew(key: Vector3i) -> float:
	return float(_pending.get(key, 0.0))


# ------------------------------------------------------------
# 离线收益
# ------------------------------------------------------------

func get_offline_cap_hours() -> float:
	var hours: float = BalanceConfig.get_offline_config("base_cap_hours", 4.0)
	if grid_manager != null and item_database != null:
		for key: Vector3i in grid_manager.get_all_keys_3d():
			var item_id: String = grid_manager.get_item_id_3d(key)
			if item_id.is_empty():
				continue
			var data: Dictionary = item_database.get_item(item_id)
			if data.get("aura_type", null) != null and str(data.get("aura_type", "")) == "offline_cap_hours":
				hours += float(data.get("aura_value", 0.0))
			elif item_id == "glow_crystal":
				hours += 0.5
	if gacha_draft_system != null:
		var lvl: int = gacha_draft_system.get_blessing_level_by_key("offline_cap_and_rate")
		if lvl > 0:
			hours += 2.0 * float(lvl)
	return maxf(0.0, hours)


func get_offline_efficiency() -> float:
	var eff: float = BalanceConfig.get_offline_config("offline_efficiency", 0.85)
	if grid_manager != null and item_database != null:
		for key: Vector3i in grid_manager.get_all_keys_3d():
			var item_id: String = grid_manager.get_item_id_3d(key)
			if item_id.is_empty():
				continue
			var data: Dictionary = item_database.get_item(item_id)
			if data.get("aura_type", null) != null and str(data.get("aura_type", "")) == "offline_rate_bonus":
				eff += float(data.get("aura_value", 0.0))
	if gacha_draft_system != null:
		eff += gacha_draft_system.get_blessing_value("offline_cap_and_rate")
	return maxf(0.0, eff)


func compute_offline_gain(elapsed_sec: float) -> int:
	if elapsed_sec <= 0.0:
		return 0
	var cap_hours: float = get_offline_cap_hours()
	var effective_sec: float = minf(elapsed_sec, cap_hours * 3600.0)
	var per_min: float = get_total_dew_per_min()
	var gain: float = per_min * (effective_sec / 60.0) * get_offline_efficiency()
	return maxi(0, int(floorf(gain)))


## 离线回归结算（仅当离线 >= 60 秒时发放，避免短时间切换模式误触发）
func harvest_offline(elapsed_sec: float, min_seconds: float = 60.0) -> int:
	if elapsed_sec < min_seconds:
		return 0
	var gain: int = compute_offline_gain(elapsed_sec)
	if gain <= 0:
		return 0
	if economy_manager != null:
		economy_manager.add_dew(gain)
	var hours: float = minf(elapsed_sec, get_offline_cap_hours() * 3600.0) / 3600.0
	offline_dew_harvested.emit(gain, hours)
	return gain
