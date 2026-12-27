class_name RandomEventManager
extends Node

## 随机奇遇事件与各级来访动物管理器（读取 data/random_events.json）
## - 在线每 180~300 秒自动触发一次（同一时间最多 1 个未处理事件），未处理事件停留 120 秒
## - 离线超过 2 小时回归保底刷出 1 只动物访客（由 try_offline_return_bonus 调用）
## - 来访动物：免费欢迎（好感 +1）或喂零食（好感 +2、双倍露珠），立刻发露珠/抽卡券
##   攒满好感（N=1 / R=2 / SR=3 / SSR=5）或掷中「奇迹留宿」概率 → 永久入驻生态瓶（重复获得走升星）
## - 世界奇观：流星雨（30s 产泡 ×3 + 流星泡泡）、彩虹雨（全瓶幼苗推进 90s）、
##   猫头鹰邮差（签收 1 张免费抽卡券 + 暖心纸条）、七彩巨型泡泡（连点 5 下爆露珠 + 随机 N/R 植物）

signal events_loaded(count: int)
signal event_triggered(event_data: Dictionary)
signal visitor_interacted(result: Dictionary)
signal animal_recruited(animal_id: String, result: Dictionary)
signal phenomenon_started(effect_key: String, duration_sec: float)
signal phenomenon_completed(event_data: Dictionary, result: Dictionary)
signal active_event_changed(active_event: Dictionary)
signal random_event_notice(text: String)
signal event_expired(event_data: Dictionary)

const EVENTS_JSON_PATH: String = "res://data/random_events.json"
const OFFLINE_GUARANTEE_SEC: float = 7200.0
const METEOR_SPAWN_INTERVAL_SEC: float = 0.55

## UI 展示用：去掉 JSON 标题里的系统 Emoji，保持 v3 粘土视觉纯净
const TITLE_EMOJI_STRIP: Array[String] = ["🌠", "🌈", "✉️", "✉", "🫧", "🐾", "✨", "🎁", "💧", "🍓", "🐟"]

@export var grid_manager: GridManager
@export var economy_manager: EconomyManager
@export var gacha_draft_system: GachaDraftSystem
@export var plant_growth_system: PlantGrowthSystem
@export var idle_bubble_system: IdleBubbleSystem
@export var draft_manager: DraftManager
@export var bubble_swipe_collector: BubbleSwipeCollector
@export var feedback_manager: FeedbackManager
@export var item_database: ItemDatabase

var enabled: bool = true

## 当前未处理的事件（空字典 = 无事件）
var _active_event: Dictionary = {}
## 动物永久累计好感：animal_id -> int
var _bond_progress: Dictionary = {}
## 距下次自动刷新的剩余秒数
var _time_to_next_sec: float = 240.0
## 当前活动剩余停留/持续时间
var _active_remaining_sec: float = 0.0
var _meteor_spawn_acc: float = 0.0
var _last_online_unix: int = 0
var _visitor_3d: Node3D = null
var _visitor_bob_t: float = 0.0
var _visitor_base_pos: Vector3 = Vector3.ZERO

var _events: Array[Dictionary] = []
var _events_by_id: Dictionary = {}
var _rng := RandomNumberGenerator.new()

## 测试钩子：>=0 时强制下一次互动必定/必定不触发奇迹留宿
var forced_miracle_override: float = -1.0


func _ready() -> void:
	_rng.randomize()
	if not _events.is_empty() or load_events():
		_time_to_next_sec = roll_next_interval_sec()


func _process(delta: float) -> void:
	_last_online_unix = int(Time.get_unix_time_from_system())
	if not enabled or delta <= 0.0:
		return

	if not _active_event.is_empty():
		_tick_active_event(delta)
		return

	# 奇观类 buff（如流星雨）虽然 UI 已结束，仍需保证自然调度不被意外卡住
	_time_to_next_sec -= delta
	if _time_to_next_sec <= 0.0:
		trigger_random_event()


# ------------------------------------------------------------
# 数据加载与查询
# ------------------------------------------------------------

func load_events(json_path: String = EVENTS_JSON_PATH) -> bool:
	_events.clear()
	_events_by_id.clear()
	if not FileAccess.file_exists(json_path):
		push_error("[RandomEventManager] Missing events json: %s" % json_path)
		return false
	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		push_error("[RandomEventManager] Failed to open %s (err=%d)" % [json_path, FileAccess.get_open_error()])
		return false
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	var arr: Array = []
	if parsed is Array:
		arr = parsed as Array
	elif parsed is Dictionary and (parsed as Dictionary).get("events") is Array:
		arr = (parsed as Dictionary)["events"] as Array
	else:
		push_error("[RandomEventManager] Invalid events json root format")
		return false
	for entry_var: Variant in arr:
		if entry_var is Dictionary:
			var d: Dictionary = (entry_var as Dictionary).duplicate(true)
			_events.append(d)
			_events_by_id[str(d.get("id", ""))] = d
	events_loaded.emit(_events.size())
	return _events.size() > 0


func is_loaded() -> bool:
	return not _events.is_empty()


func get_all_events() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in _events:
		out.append(e.duplicate(true))
	return out


func get_event_by_id(event_id: String) -> Dictionary:
	if _events_by_id.has(event_id):
		return (_events_by_id[event_id] as Dictionary).duplicate(true)
	return {}


func get_event_display_title(event_data: Dictionary) -> String:
	var t: String = str(event_data.get("title", ""))
	for token: String in TITLE_EMOJI_STRIP:
		t = t.replace(token, "")
	return t.strip_edges()


func get_animal_name(animal_id: String) -> String:
	if item_database != null and item_database.has_item(animal_id):
		return item_database.get_item_name(animal_id)
	return animal_id


func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value


# ------------------------------------------------------------
# 计时与调度
# ------------------------------------------------------------

func get_min_interval_sec() -> float:
	return BalanceConfig.get_random_event_config("min_interval_sec", 180.0)


func get_max_interval_sec() -> float:
	return BalanceConfig.get_random_event_config("max_interval_sec", 300.0)


func get_visitor_stay_duration_sec() -> float:
	return BalanceConfig.get_random_event_config("visitor_stay_duration_sec", 120.0)


func get_max_active_events() -> int:
	return maxi(1, int(BalanceConfig.get_random_event_config("max_active_events", 1.0)))


func get_event_cooldown_reduction() -> float:
	if grid_manager == null or item_database == null:
		return 0.0
	var total_red: float = 0.0
	for k: Vector3i in grid_manager.get_all_keys_3d():
		var item_id: String = grid_manager.get_item_id_3d(k)
		if item_id.is_empty():
			continue
		var data: Dictionary = item_database.get_item(item_id)
		if str(data.get("aura_type", "")) == "event_cooldown_reduce":
			total_red += float(data.get("aura_value", 0.0))
	return clampf(total_red, 0.0, 0.60)


func get_visitor_rate_bonus() -> Dictionary:
	var attract_bonus: float = 0.0
	if grid_manager != null and item_database != null:
		for k: Vector3i in grid_manager.get_all_keys_3d():
			var item_id: String = grid_manager.get_item_id_3d(k)
			if item_id.is_empty():
				continue
			var data: Dictionary = item_database.get_item(item_id)
			if str(data.get("aura_type", "")) == "attract_visitor_rate":
				attract_bonus += float(data.get("aura_value", 0.0))
	var blessing_boost: float = 0.0
	if gacha_draft_system != null:
		blessing_boost = gacha_draft_system.get_blessing_value("visitor_rate_boost")
	return {
		"attract": attract_bonus,
		"blessing": blessing_boost,
	}


func roll_next_interval_sec() -> float:
	var base_sec: float = _rng.randf_range(get_min_interval_sec(), get_max_interval_sec())
	var red: float = get_event_cooldown_reduction()
	return base_sec * (1.0 - red)


func get_time_to_next_event() -> float:
	return maxf(0.0, _time_to_next_sec)


func get_active_remaining_sec() -> float:
	return maxf(0.0, _active_remaining_sec)


func get_active_event() -> Dictionary:
	return _active_event.duplicate(true)


func has_active_event() -> bool:
	return not _active_event.is_empty()


func _tick_active_event(delta: float) -> void:
	var effect_key: String = str(_active_event.get("effect_key", ""))
	if effect_key == "meteor_frenzy":
		_meteor_spawn_acc += delta
		while _meteor_spawn_acc >= METEOR_SPAWN_INTERVAL_SEC:
			_meteor_spawn_acc -= METEOR_SPAWN_INTERVAL_SEC
			_spawn_meteor_bubble()

	_active_remaining_sec = maxf(0.0, _active_remaining_sec - delta)
	if _active_remaining_sec <= 0.0:
		if str(_active_event.get("event_type", "")) == "world_phenomenon":
			_expire_active_event()
		else:
			# 来访动物离开，好感永久保留，下次再来
			_clear_active_event(true)


func _clear_active_event(natural_end: bool) -> void:
	_despawn_visitor_3d()
	if _active_event.is_empty():
		return
	var prev: Dictionary = _active_event.duplicate(true)
	if str(prev.get("effect_key", "")) == "meteor_frenzy" and idle_bubble_system != null:
		# 仅在未被黄金雨等其他更高倍率覆盖时清理由本事件开启的产泡加速（IdleBubbleSystem 自然到期也会复位）
		if is_equal_approx(idle_bubble_system.get_event_boost_mult(), float(prev.get("rate_multiplier", 3.0))):
			idle_bubble_system.set_event_boost(1.0, 0.0)
	_active_event = {}
	_active_remaining_sec = 0.0
	_time_to_next_sec = roll_next_interval_sec()
	active_event_changed.emit({})
	if natural_end:
		event_expired.emit(prev)



func _expire_active_event() -> void:
	var finished: Dictionary = _active_event.duplicate(true)
	_active_event = {}
	_active_remaining_sec = 0.0
	_time_to_next_sec = roll_next_interval_sec()
	active_event_changed.emit({})
	phenomenon_completed.emit(finished, {"ok": true, "reason": "natural_end"})
	event_expired.emit(finished)


# ------------------------------------------------------------
# 触发事件（自动 / 测试按钮 / 指定事件 / 指定稀有度 / 指定类型）
# ------------------------------------------------------------

## 按权重随机抽 1 条；若已有未处理事件且 force_replace=false 则返回空字典
func trigger_random_event(force_replace: bool = false) -> Dictionary:
	if not force_replace and has_active_event():
		return {}
	var candidates: Array[Dictionary] = []
	for e: Dictionary in _events:
		if _is_event_eligible(e):
			candidates.append(e)
	if candidates.is_empty():
		return {}
	var picked: Dictionary = _pick_weighted(candidates)
	return _spawn_event(picked)


## 指定事件 ID 直接触发（测试/调试按钮用）
func trigger_event_by_id(event_id: String) -> Dictionary:
	if not _events_by_id.has(event_id):
		return {}
	return _spawn_event(_events_by_id[event_id] as Dictionary)


## 指定稀有度刷来访动物（rarity 为空则随机稀有度动物）
func trigger_visitor(rarity: String = "") -> Dictionary:
	var pool: Array[Dictionary] = []
	for e: Dictionary in _events:
		if str(e.get("event_type", "")) != "animal_visitor":
			continue
		if not rarity.is_empty() and str(e.get("rarity", "")) != rarity:
			continue
		if _is_event_eligible(e):
			pool.append(e)
	if pool.is_empty():
		return {}
	return _spawn_event(_pick_weighted(pool))


## 指定奇观 effect_key 触发
func trigger_phenomenon(effect_key: String = "") -> Dictionary:
	var pool: Array[Dictionary] = []
	for e: Dictionary in _events:
		if str(e.get("event_type", "")) != "world_phenomenon":
			continue
		if not effect_key.is_empty() and str(e.get("effect_key", "")) != effect_key:
			continue
		pool.append(e)
	if pool.is_empty():
		return {}
	return _spawn_event(_pick_weighted(pool))


func trigger_cycle_test_event() -> Dictionary:
	# 测试按钮专用：依次轮换 [随机, N动物, R动物, SR动物, SSR动物, 流星雨, 彩虹雨, 巨型泡泡, 猫头鹰邮差]
	var order: Array[String] = [
		"",
		"rarity:N",
		"rarity:R",
		"rarity:SR",
		"rarity:SSR",
		"effect:meteor_frenzy",
		"effect:instant_grow_all",
		"effect:tap_pinata_bubble",
		"effect:grant_free_ticket",
	]
	var idx: int = 0
	if has_meta("test_cycle_idx"):
		idx = (int(get_meta("test_cycle_idx")) + 1) % order.size()
	set_meta("test_cycle_idx", idx)
	var token: String = order[idx]
	var result: Dictionary = {}
	if token.is_empty():
		result = trigger_random_event(true)
	elif token.begins_with("rarity:"):
		result = trigger_visitor(token.trim_prefix("rarity:"))
	elif token.begins_with("effect:"):
		result = trigger_phenomenon(token.trim_prefix("effect:"))
	if not result.is_empty():
		result["triggered_now"] = true
	return result


## 离线超过 2 小时回归保底 1 只动物访客
func try_offline_return_bonus(offline_elapsed_sec: float) -> bool:
	if offline_elapsed_sec < OFFLINE_GUARANTEE_SEC or has_active_event():
		return false
	var v: Dictionary = trigger_visitor("")
	return not v.is_empty()


func _is_event_eligible(e: Dictionary) -> bool:
	if str(e.get("event_type", "")) == "animal_visitor" and grid_manager != null:
		var req_layer: int = int(e.get("requires_layer", 0))
		return grid_manager.unlocked_layers.has(req_layer)
	return true


func _pick_weighted(pool: Array[Dictionary]) -> Dictionary:
	if pool.is_empty():
		return {}
	var bonus_info: Dictionary = get_visitor_rate_bonus()
	var attract_bonus: float = float(bonus_info.get("attract", 0.0))
	var blessing_boost: float = float(bonus_info.get("blessing", 0.0))

	var weights: Array[float] = []
	var total: float = 0.0
	for e: Dictionary in pool:
		var w: float = maxf(0.01, float(e.get("weight", 1)))
		if str(e.get("event_type", "")) == "animal_visitor":
			w *= (1.0 + attract_bonus + blessing_boost)
			if blessing_boost > 0.0:
				var r: String = str(e.get("rarity", "N"))
				if r == "R":
					w *= (1.0 + blessing_boost * 0.4)
				elif r == "SR":
					w *= (1.0 + blessing_boost * 0.8)
				elif r == "SSR":
					w *= (1.0 + blessing_boost * 1.2)
		weights.append(w)
		total += w
	var roll: float = _rng.randf() * total
	for i: int in range(pool.size()):
		roll -= weights[i]
		if roll <= 0.0:
			return pool[i]
	return pool[pool.size() - 1]


func _spawn_event(template: Dictionary) -> Dictionary:
	if template.is_empty():
		return {}
	if has_active_event():
		_clear_active_event(false)
	var data: Dictionary = template.duplicate(true)
	data["triggered_at_unix"] = int(Time.get_unix_time_from_system())
	_active_event = data

	if str(data.get("event_type", "")) == "animal_visitor":
		_active_remaining_sec = get_visitor_stay_duration_sec()
		var anchor_key: Vector3i = _pick_visitor_anchor_key()
		data["anchor_key"] = [anchor_key.x, anchor_key.y, anchor_key.z]
		_active_event["anchor_key"] = [anchor_key.x, anchor_key.y, anchor_key.z]
		_active_event["tap_count"] = 0
		_spawn_visitor_3d(animal_id_str(data), anchor_key)
		event_triggered.emit(_active_event.duplicate(true))
		active_event_changed.emit(_active_event.duplicate(true))
		_play_sfx_for_event(data)
		return _active_event.duplicate(true)

	# 世界奇观
	var effect_key: String = str(data.get("effect_key", ""))
	match effect_key:
		"meteor_frenzy":
			var dur: float = float(data.get("duration_sec", 30.0))
			var mult: float = float(data.get("rate_multiplier", 3.0))
			_active_remaining_sec = dur
			_meteor_spawn_acc = 0.0
			if idle_bubble_system != null:
				idle_bubble_system.set_event_boost(mult, dur)
			_spawn_meteor_bubble()
			phenomenon_started.emit(effect_key, dur)
		"instant_grow_all":
			var boost_sec: float = float(data.get("grow_boost_sec", 90.0))
			var affected: int = 0
			if plant_growth_system != null:
				affected = plant_growth_system.accelerate_all_plants(boost_sec)
			# 立即结算完成，不占用活动位
			var reward_result: Dictionary = {"ok": true, "effect": effect_key, "boost_sec": boost_sec, "affected_plants": affected, "dew_gained": 0, "tickets_gained": 0}
			_complete_instant_phenomenon(data, reward_result)
			return data
		"grant_free_ticket":
			# 点击猫头鹰签收，停留等待玩家点
			_active_remaining_sec = get_visitor_stay_duration_sec()
		"tap_pinata_bubble":
			_active_event["taps_left"] = int(data.get("taps_required", 5))
			_active_event["taps_required"] = int(data.get("taps_required", 5))
			_active_remaining_sec = get_visitor_stay_duration_sec()

	event_triggered.emit(_active_event.duplicate(true))
	active_event_changed.emit(_active_event.duplicate(true))
	_play_sfx_for_event(data)
	return _active_event.duplicate(true)


func _complete_instant_phenomenon(data: Dictionary, result: Dictionary) -> void:
	_active_event = {}
	_active_remaining_sec = 0.0
	_time_to_next_sec = roll_next_interval_sec()
	phenomenon_completed.emit(data.duplicate(true), result.duplicate(true))
	event_triggered.emit(data.duplicate(true))
	active_event_changed.emit({})
	_play_sfx_for_event(data)


func _play_sfx_for_event(data: Dictionary) -> void:
	if feedback_manager == null:
		return
	if str(data.get("event_type", "")) == "animal_visitor":
		match str(data.get("animal_id", "")):
			"cat":
				feedback_manager.play_sfx("cat_purr")
			"sparrow":
				feedback_manager.play_sfx("bird_chirp")
			"aurora_deer", "capybara":
				feedback_manager.play_sfx("harp_sparkle")
			_:
				feedback_manager.play_sfx("chime_soft")
	else:
		feedback_manager.play_sfx("bell_twinkle")


func _pick_visitor_anchor_key() -> Vector3i:
	if grid_manager == null:
		return Vector3i(0, 0, 0)
	# 优先选一个地表空地（靠近中心环带，观感最自然）
	var best_key := Vector3i(0, 0, 0)
	var candidates: Array[Vector3i] = []
	for k: Vector3i in grid_manager.get_all_keys_3d():
		if k.x != GridManager.LAYER_SURFACE:
			continue
		var st: Dictionary = grid_manager.get_cell_state_3d(k)
		if not bool(st.get("is_unlocked", false)) or bool(st.get("locked", false)):
			continue
		if str(st.get("item_id", "")).is_empty():
			candidates.append(k)
	if not candidates.is_empty():
		candidates.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
			var da: int = HexMath.hex_distance(Vector2i(a.y, a.z), Vector2i.ZERO)
			var db: int = HexMath.hex_distance(Vector2i(b.y, b.z), Vector2i.ZERO)
			if da == db:
				return a.y * 100 + a.z < b.y * 100 + b.z
			return da < db
		)
		best_key = candidates[_rng.randi_range(0, mini(candidates.size() - 1, 4))]
		return best_key
	return Vector3i(0, 0, 0)


# ------------------------------------------------------------
# 好感与奇迹收编
# ------------------------------------------------------------

func get_bond_progress(animal_id: String) -> int:
	return int(_bond_progress.get(animal_id, 0))


func get_bond_map() -> Dictionary:
	return _bond_progress.duplicate(true)


func get_active_bond_info() -> Dictionary:
	if _active_event.is_empty() or str(_active_event.get("event_type", "")) != "animal_visitor":
		return {}
	var animal_id: String = str(_active_event.get("animal_id", ""))
	var needed: int = maxi(1, int(_active_event.get("bond_needed_to_recruit", 1)))
	var cur: int = get_bond_progress(animal_id)
	return {
		"animal_id": animal_id,
		"bond": cur,
		"needed": needed,
		"ratio": clampf(float(cur) / float(needed), 0.0, 1.0),
		"miracle_chance": float(_active_event.get("miracle_recruit_chance", 0.0)),
	}


## 当前是否有足够指定零食
func can_feed_active_snack() -> bool:
	if _active_event.is_empty():
		return false
	var snack_id: String = str(_active_event.get("snack_item_id", ""))
	if snack_id.is_empty():
		return false
	if economy_manager != null:
		return economy_manager.get_snack_count(snack_id) > 0
	return false


## 互动：use_snack=false 免费欢迎，use_snack=true 喂零食（每次来访限互动 1 次，防单次来访连点刷取）
func interact_visitor(use_snack: bool) -> Dictionary:
	if _active_event.is_empty() or str(_active_event.get("event_type", "")) != "animal_visitor":
		return {"ok": false, "reason": "当前没有来访动物"}
	if bool(_active_event.get("interacted", false)):
		return {"ok": false, "reason": "本次来访已经互动过啦，好感已永久记录，下次来访会继续累计哦"}

	var e: Dictionary = _active_event.duplicate(true)
	var animal_id: String = str(e.get("animal_id", ""))
	var rarity: String = str(e.get("rarity", "N"))
	var needed: int = maxi(1, int(e.get("bond_needed_to_recruit", 1)))
	var snack_id: String = str(e.get("snack_item_id", ""))

	var bond_gain: int = 1
	var dew_gain: int = int(e.get("free_reward_dew", 0))
	var label_used: String = str(e.get("free_action_label", "欢迎"))

	if use_snack:
		if economy_manager != null:
			if not economy_manager.consume_snack(snack_id):
				return {"ok": false, "reason": "零食不足，可去博古架商店补充", "snack_id": snack_id}
		bond_gain = 2
		dew_gain = int(e.get("snack_reward_dew", dew_gain * 2))
		label_used = str(e.get("snack_action_label", "喂零食"))

	# 1. 立刻发放露珠与抽卡券
	if economy_manager != null and dew_gain > 0:
		economy_manager.add_dew(dew_gain)

	var tickets_gain: int = int(e.get("reward_free_ticket", 0))
	# 免费互动也按半数（向下取整，SSR=1）或满额？设计稿为「立刻奖励大量露珠或抽卡券」，此处按配置发放抽卡券
	if gacha_draft_system != null and tickets_gain > 0:
		gacha_draft_system.add_free_tickets(tickets_gain)

	# 2. 永久累计好感
	var old_bond: int = get_bond_progress(animal_id)
	var new_bond: int = old_bond + bond_gain

	# 3. 判定奇迹留宿 / 好感攒满
	var miracle_chance: float = float(e.get("miracle_recruit_chance", 0.0))
	if forced_miracle_override >= 0.0:
		miracle_chance = forced_miracle_override
	var miracle_hit: bool = _rng.randf() < miracle_chance
	var bond_full: bool = new_bond >= needed

	_active_event["interacted"] = true
	_active_event["tap_count"] = int(_active_event.get("tap_count", 0)) + 1
	_active_event["last_bond_gain"] = bond_gain
	if _visitor_3d != null and is_instance_valid(_visitor_3d):
		var v_motion: Node = _visitor_3d.get_node_or_null("AmbientMotion")
		if v_motion is ItemAmbientMotion:
			(v_motion as ItemAmbientMotion).trigger_excited(true)

	var result: Dictionary = {
		"ok": true,
		"animal_id": animal_id,
		"animal_name": get_animal_name(animal_id),
		"rarity": rarity,
		"used_snack": use_snack,
		"action_label": label_used,
		"snack_id": snack_id,
		"dew_gained": dew_gain,
		"tickets_gained": tickets_gain,
		"bond_gain": bond_gain,
		"bond_before": old_bond,
		"bond_after": new_bond,
		"bond_needed": needed,
		"miracle": false,
		"recruited": false,
	}

	if miracle_hit or bond_full:
		new_bond = 0 # 收编后清空本轮好感，方便下次来访再次收编升星
		result["bond_after"] = 0
		var rec: Dictionary = _recruit_animal(animal_id, rarity, miracle_hit and not bond_full)
		result["recruited"] = true
		result["miracle"] = miracle_hit and not bond_full
		result["recruit_result"] = rec
		result["new_star"] = int(rec.get("new_star", 1))
		result["is_new"] = bool(rec.get("is_new", true))
		result["placed_key"] = rec.get("placed_key", null)

	_bond_progress[animal_id] = new_bond
	visitor_interacted.emit(result.duplicate(true))

	if bool(result["recruited"]):
		# 收编成功后该访客入驻生态瓶，当前来访事件结束
		var recruited_data: Dictionary = _active_event.duplicate(true)
		_clear_active_event(false)
		event_expired.emit(recruited_data)
	else:
		active_event_changed.emit(_active_event.duplicate(true))

	return result


func _recruit_animal(animal_id: String, rarity: String, is_miracle: bool) -> Dictionary:
	var out: Dictionary = {"ok": false, "placed_key": null, "is_new": true, "new_star": 1}
	# 1. 永久加入收藏并升星（同时会往 DraftManager 发一张对应卡牌）
	if gacha_draft_system != null:
		var grant_res: Dictionary = gacha_draft_system.grant_item(animal_id, 1)
		out["ok"] = true
		out["is_new"] = bool(grant_res.get("is_new", true))
		out["new_star"] = int(grant_res.get("new_star", 1))
	else:
		out["ok"] = true

	# 2. 直接永久放进我的生态瓶（找地表空地放下 3D 模型）
	var placed_key: Vector3i = _find_free_placement_key()
	if placed_key.x != -999 and grid_manager != null:
		if grid_manager.place_item_3d(placed_key, animal_id, true, true):
			out["placed_key"] = placed_key

	out["rarity"] = rarity
	out["is_miracle"] = is_miracle
	animal_recruited.emit(animal_id, out.duplicate(true))
	return out


func _find_free_placement_key() -> Vector3i:
	if grid_manager == null:
		return Vector3i(-999, 0, 0)
	var candidates: Array[Vector3i] = []
	for k: Vector3i in grid_manager.get_all_keys_3d():
		if k.x != GridManager.LAYER_SURFACE:
			continue
		var st: Dictionary = grid_manager.get_cell_state_3d(k)
		if not bool(st.get("is_unlocked", false)) or bool(st.get("locked", false)):
			continue
		if str(st.get("item_id", "")).is_empty():
			candidates.append(k)
	if candidates.is_empty():
		return Vector3i(-999, 0, 0)
	# 随机挑一个空地，避免总挤在同一个位置
	return candidates[_rng.randi_range(0, candidates.size() - 1)]


# ------------------------------------------------------------
# 世界奇观交互：猫头鹰签收 / 巨型泡泡连点 / 主动结算
# ------------------------------------------------------------

## 通用「立即处理当前事件」接口（UI 按钮或测试脚本调用）
func claim_active_phenomenon() -> Dictionary:
	if _active_event.is_empty() or str(_active_event.get("event_type", "")) != "world_phenomenon":
		return {"ok": false, "reason": "当前没有可领取的天象事件"}
	var effect_key: String = str(_active_event.get("effect_key", ""))
	match effect_key:
		"grant_free_ticket":
			return claim_owl_post()
		"tap_pinata_bubble":
			return tap_giant_bubble()
		"meteor_frenzy":
			return {"ok": true, "ongoing": true, "remaining_sec": _active_remaining_sec}
	return {"ok": false}


func claim_owl_post() -> Dictionary:
	if _active_event.is_empty() or str(_active_event.get("effect_key", "")) != "grant_free_ticket":
		return {"ok": false}
	var e: Dictionary = _active_event.duplicate(true)
	var count: int = int(e.get("ticket_count", 1))
	if gacha_draft_system != null:
		gacha_draft_system.add_free_tickets(count)
	var note: String = "远方的旅人捎来问候：「愿你瓶中的每一株小苗，都被温柔以待。」"
	var result: Dictionary = {"ok": true, "effect": "grant_free_ticket", "tickets_gained": count, "dew_gained": 0, "note": note}
	if feedback_manager != null:
		feedback_manager.play_sfx("owl_hoot_soft")
		feedback_manager.trigger_haptic(18)
	_clear_active_event(false)
	phenomenon_completed.emit(e, result)
	return result


func tap_giant_bubble() -> Dictionary:
	if _active_event.is_empty() or str(_active_event.get("effect_key", "")) != "tap_pinata_bubble":
		return {"ok": false}
	var left: int = maxi(1, int(_active_event.get("taps_left", 5))) - 1
	_active_event["taps_left"] = left
	if feedback_manager != null:
		feedback_manager.play_sfx("tap")
		feedback_manager.trigger_haptic(10)

	if left > 0:
		active_event_changed.emit(_active_event.duplicate(true))
		return {"ok": true, "popped": false, "taps_left": left}

	# 第 5 下：爆开！露珠 + 随机 N/R 植物种子（加入手牌与收藏）
	var e: Dictionary = _active_event.duplicate(true)
	var dew_gain: int = int(e.get("reward_dew", 180))
	if economy_manager != null:
		economy_manager.add_dew(dew_gain)

	var seed_item_id: String = _pick_random_nr_plant()
	var item_name: String = seed_item_id
	if item_database != null and item_database.has_item(seed_item_id):
		item_name = item_database.get_item_name(seed_item_id)
	if draft_manager != null and not seed_item_id.is_empty():
		draft_manager.add_item(seed_item_id, 1)

	# 顺便洒出几颗金色泡泡供滑屏收集
	_spawn_celebration_bubbles(4)

	if feedback_manager != null:
		feedback_manager.play_sfx("bubble_pop")
		feedback_manager.play_sfx("harp_sparkle")
		feedback_manager.trigger_haptic(28)

	var result: Dictionary = {
		"ok": true,
		"popped": true,
		"taps_left": 0,
		"effect": "tap_pinata_bubble",
		"dew_gained": dew_gain,
		"seed_item_id": seed_item_id,
		"seed_item_name": item_name,
		"tickets_gained": 0,
	}
	_clear_active_event(false)
	phenomenon_completed.emit(e, result)
	return result


func _pick_random_nr_plant() -> String:
	if item_database == null:
		return "clover"
	var pool: Array[Dictionary] = []
	pool.append_array(item_database.get_items_by_rarity("N", ["plant"]))
	pool.append_array(item_database.get_items_by_rarity("R", ["plant"]))
	if pool.is_empty():
		return "clover"
	return str(pool[_rng.randi_range(0, pool.size() - 1)].get("id", "clover"))


func _spawn_meteor_bubble() -> void:
	if bubble_swipe_collector == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(720, 1280)
	if vp.x <= 10.0:
		vp = Vector2(720, 1280)
	var pos := Vector2(
		_rng.randf_range(vp.x * 0.16, vp.x * 0.84),
		_rng.randf_range(vp.y * 0.22, vp.y * 0.66)
	)
	var amount: int = _rng.randi_range(18, 48)
	bubble_swipe_collector.spawn_bubble(pos, amount, Color("#F4C95D"), true)


func _spawn_celebration_bubbles(count: int) -> void:
	if bubble_swipe_collector == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(720, 1280)
	if vp.x <= 10.0:
		vp = Vector2(720, 1280)
	for i: int in range(count):
		var pos := Vector2(
			vp.x * 0.5 + cos(float(i) * TAU / float(maxi(1, count))) * 90.0,
			vp.y * 0.44 + sin(float(i) * TAU / float(maxi(1, count))) * 70.0
		)
		bubble_swipe_collector.spawn_bubble(pos, 35, Color("#F4C95D"), true)


## 玩家主动离开来访（不扣好感）
func dismiss_active_event() -> void:
	if _active_event.is_empty():
		return
	_clear_active_event(true)


# ------------------------------------------------------------
# 存档持久化
# ------------------------------------------------------------

func export_state() -> Dictionary:
	return {
		"bond_progress": _bond_progress.duplicate(true),
		"time_to_next_sec": _time_to_next_sec,
		"last_online_unix": int(Time.get_unix_time_from_system()),
	}


func import_state(state: Dictionary) -> void:
	if state.has("bond_progress") and state["bond_progress"] is Dictionary:
		_bond_progress.clear()
		for k_var: Variant in (state["bond_progress"] as Dictionary).keys():
			_bond_progress[str(k_var)] = maxi(0, int((state["bond_progress"] as Dictionary)[k_var]))
	_time_to_next_sec = clampf(float(state.get("time_to_next_sec", roll_next_interval_sec())), 5.0, get_max_interval_sec())
	_last_online_unix = int(state.get("last_online_unix", 0))


# ------------------------------------------------------------
# 3D 来访小动物模型（临时停留在瓶内锚点，收编或离开时清理）
# ------------------------------------------------------------

func animal_id_str(data: Dictionary) -> String:
	return str(data.get("animal_id", ""))


func get_visitor_live_world_pos() -> Vector3:
	if _visitor_3d != null and is_instance_valid(_visitor_3d):
		var v_motion: Node = _visitor_3d.get_node_or_null("AmbientMotion")
		if v_motion is ItemAmbientMotion:
			var p: Vector3 = (v_motion as ItemAmbientMotion).get_live_world_position()
			if p != Vector3.ZERO:
				return p
		return _visitor_3d.global_position
	return _visitor_base_pos


func _spawn_visitor_3d(animal_id: String, key: Vector3i) -> void:
	_despawn_visitor_3d()
	if grid_manager == null or item_database == null or animal_id.is_empty():
		return
	if not item_database.has_item(animal_id):
		return
	var data: Dictionary = item_database.get_item(animal_id)
	var visual: Node3D = ItemVisualFactory.create_item_visual(data, 0)
	if visual == null:
		return
	visual.name = "VisitorAnimal3D"
	add_child(visual)
	var base: Vector3 = grid_manager.get_tile_world_top_3d(key)
	if base == Vector3.ZERO:
		base = Vector3(0.0, 0.0, 0.0)
	_visitor_base_pos = base
	visual.global_position = base
	_visitor_3d = visual
	_visitor_bob_t = 0.0
	var v_motion: Node = visual.get_node_or_null("AmbientMotion")
	if v_motion is ItemAmbientMotion:
		(v_motion as ItemAmbientMotion).bind_grid(grid_manager, key, false)
	# 出场 Q 弹缩放（不受 scale 常驻影响，回到 1）
	visual.scale = Vector3.ONE * 0.2
	var tw: Tween = visual.create_tween()
	tw.tween_property(visual, "scale", Vector3.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _despawn_visitor_3d() -> void:
	if _visitor_3d != null and is_instance_valid(_visitor_3d):
		_visitor_3d.queue_free()
	_visitor_3d = null


func _exit_tree() -> void:
	_despawn_visitor_3d()
