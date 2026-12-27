class_name GachaDraftSystem
extends Node

## 多卡池三选一抽卡系统（数据驱动自 data/gacha_banners.json）
## - 3 个主题礼盒池可自由切换：综合森林礼盒 / 园艺温室种子袋 / 萌宠脚印邀请函
## - 每日免费 3 抽 + 免费抽卡券 + 露珠单抽（价格随抽取次数阶梯上涨，封顶 max_cost_dew）
## - 五连抽享 9 折露珠优惠，并保证 5 组内至少 1 组含 R+ 稀有卡
## - 每组弹出 3 个带 N/R/SR/SSR 光效的礼盒，玩家 3 选 1；支持一键快捷挑选
## - 全局保底：首抽必 R+；累计第 3 抽必现萌宠；每 5 抽保底 SR+；每 15 抽保底 SSR
## - 重复抽到同类自动升星（★1~★5，产泡倍率 1.0x/1.4x/1.9x/2.6x/3.5x），满星转化为露珠返还
## - 祝福卡（肉鸽被动）重复抽到自动升级并生效（润泽喷雾 / 晨露暴击 / 好客风铃 / 星光储露瓶 / 黄金星露雨）

signal banners_loaded(count: int)
signal banner_changed(banner_id: String)
signal gacha_state_changed()
signal pull_started(banner_id: String, pull_count: int, payment_method: String, cost_dew: int)
signal offer_ready(group_index: int, total_groups: int, offers: Array[Dictionary])
signal card_picked(result: Dictionary)
signal pull_finished(results: Array[Dictionary])

const GACHA_JSON_PATH: String = "res://data/gacha_banners.json"
const RARITY_ORDER: Array[String] = ["N", "R", "SR", "SSR"]
const RARITY_RANK: Dictionary = {"N": 0, "R": 1, "SR": 2, "SSR": 3}
const MAX_STAR: int = 5
const OFFERS_PER_GROUP: int = 3

enum Payment {
	DAILY_FREE,
	TICKET,
	DEW,
}

@export var economy_manager: EconomyManager
@export var draft_manager: DraftManager
@export var item_database: ItemDatabase

var _pity: Dictionary = {}
var _banners: Array[Dictionary] = []
var _banners_by_id: Dictionary = {}
var _blessings: Array[Dictionary] = []
var _blessings_by_id: Dictionary = {}
var _blessings_by_key: Dictionary = {}
var _is_loaded: bool = false

var _active_banner_id: String = ""

## item_id -> { "star": int, "count": int }
var _owned_items: Dictionary = {}
## blessing card_id -> level
var _blessing_levels: Dictionary = {}

var _free_tickets: int = 0
var _daily_free_used: int = 0
var _daily_date: String = ""
var _total_pulls: int = 0
var _pulls_since_sr: int = 0
var _pulls_since_ssr: int = 0
var _banner_pull_counts: Dictionary = {} # banner_id -> int

## 当前抽卡会话：{ "banner_id", "groups": Array[Array[Dictionary]], "group_index": int, "picked": Array[Dictionary], "finished": bool }
var _session: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_free_tickets = BalanceConfig.get_starting_free_tickets()
	load_config()


# ------------------------------------------------------------
# 配置加载
# ------------------------------------------------------------

func load_config(json_path: String = GACHA_JSON_PATH) -> bool:
	_banners.clear()
	_banners_by_id.clear()
	_blessings.clear()
	_blessings_by_id.clear()
	_blessings_by_key.clear()
	_is_loaded = false

	if not FileAccess.file_exists(json_path):
		push_error("[GachaDraftSystem] Missing gacha config: %s" % json_path)
		return false
	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		push_error("[GachaDraftSystem] Failed to open %s (err=%d)" % [json_path, FileAccess.get_open_error()])
		return false
	var text: String = file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		push_error("[GachaDraftSystem] JSON parse error in %s: %s" % [json_path, json.get_error_message()])
		return false
	var data: Dictionary = json.data as Dictionary
	_pity = (data.get("global_pity", {}) as Dictionary).duplicate(true)

	for b_var: Variant in (data.get("banners", []) as Array):
		if b_var is Dictionary:
			var banner: Dictionary = (b_var as Dictionary).duplicate(true)
			var bid: String = str(banner.get("id", ""))
			if bid.is_empty():
				continue
			_banners.append(banner)
			_banners_by_id[bid] = banner
	for c_var: Variant in (data.get("blessing_cards", []) as Array):
		if c_var is Dictionary:
			var card: Dictionary = (c_var as Dictionary).duplicate(true)
			var cid: String = str(card.get("id", ""))
			if cid.is_empty():
				continue
			_blessings.append(card)
			_blessings_by_id[cid] = card
			_blessings_by_key[str(card.get("key", ""))] = card

	if _active_banner_id.is_empty() or not _banners_by_id.has(_active_banner_id):
		_active_banner_id = str(_banners[0].get("id", "")) if not _banners.is_empty() else ""

	_is_loaded = true
	_refresh_daily()
	print("[GachaDraftSystem] Loaded %d banners, %d blessing cards." % [_banners.size(), _blessings.size()])
	banners_loaded.emit(_banners.size())
	return true


func is_loaded() -> bool:
	return _is_loaded


func get_pity_config() -> Dictionary:
	return _pity.duplicate(true)


func get_banners() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b: Dictionary in _banners:
		out.append(b.duplicate(true))
	return out


func get_banner(banner_id: String) -> Dictionary:
	if not _banners_by_id.has(banner_id):
		return {}
	return (_banners_by_id[banner_id] as Dictionary).duplicate(true)


func get_blessings() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in _blessings:
		out.append(c.duplicate(true))
	return out


func get_blessing_card(card_id: String) -> Dictionary:
	if not _blessings_by_id.has(card_id):
		return {}
	return (_blessings_by_id[card_id] as Dictionary).duplicate(true)


func get_active_banner_id() -> String:
	return _active_banner_id


func get_active_banner() -> Dictionary:
	return get_banner(_active_banner_id)


func set_active_banner(banner_id: String) -> bool:
	if not _banners_by_id.has(banner_id):
		return false
	if _active_banner_id == banner_id:
		return true
	if has_active_session():
		cancel_session()
	_active_banner_id = banner_id
	banner_changed.emit(_active_banner_id)
	return true


func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value


# ------------------------------------------------------------
# 每日免费 / 抽卡券 / 费用
# ------------------------------------------------------------

func _refresh_daily() -> void:
	var today: String = Time.get_date_string_from_system()
	if _daily_date != today:
		_daily_date = today
		_daily_free_used = 0


func get_daily_free_limit() -> int:
	return int(_pity.get("daily_free_pulls", 3))


func get_daily_free_remaining() -> int:
	_refresh_daily()
	return maxi(0, get_daily_free_limit() - _daily_free_used)


func get_free_tickets() -> int:
	return _free_tickets


func add_free_tickets(count: int) -> void:
	if count == 0:
		return
	_free_tickets = maxi(0, _free_tickets + count)
	gacha_state_changed.emit()


func get_banner_pull_count(banner_id: String) -> int:
	return int(_banner_pull_counts.get(banner_id, 0))


## 下一抽的露珠原价：base_cost_dew + cost_step_dew * 已抽次数（封顶 max_cost_dew）
func get_single_cost(banner_id: String) -> int:
	var banner: Dictionary = get_banner(banner_id)
	if banner.is_empty():
		return 0
	var base_cost: int = int(banner.get("base_cost_dew", 80))
	var step: int = int(banner.get("cost_step_dew", 0))
	var max_cost: int = int(banner.get("max_cost_dew", base_cost))
	var count: int = get_banner_pull_count(banner_id)
	return clampi(base_cost + step * count, base_cost, max_cost)


## 连续 count 抽的露珠原价之和
func get_cost_for_pulls(banner_id: String, count: int) -> int:
	var total: int = 0
	var base_cost: int = int(get_banner(banner_id).get("base_cost_dew", 80))
	var step: int = int(get_banner(banner_id).get("cost_step_dew", 0))
	var max_cost: int = int(get_banner(banner_id).get("max_cost_dew", base_cost))
	var start_count: int = get_banner_pull_count(banner_id)
	for i: int in range(maxi(0, count)):
		total += clampi(base_cost + step * (start_count + i), base_cost, max_cost)
	return total


func get_five_pull_discount() -> float:
	return float(_pity.get("five_pull_discount", 0.9))


## 五连抽露珠价格（享 9 折优惠）
func get_five_pull_cost(banner_id: String) -> int:
	var raw: int = get_cost_for_pulls(banner_id, 5)
	return int(roundf(float(raw) * get_five_pull_discount()))


## 查询本次抽取可用的支付方式与费用（不扣款）
func get_pull_plan(banner_id: String, count: int = 1) -> Dictionary:
	if not _banners_by_id.has(banner_id):
		return {"ok": false, "method": "", "method_id": -1, "cost_dew": 0, "reason": "卡池不存在"}
	if count <= 0:
		return {"ok": false, "method": "", "method_id": -1, "cost_dew": 0, "reason": "抽取次数无效"}
	_refresh_daily()

	if count == 1:
		if get_daily_free_remaining() > 0:
			return {"ok": true, "method": "daily_free", "method_id": Payment.DAILY_FREE, "cost_dew": 0, "reason": ""}
		if _free_tickets > 0:
			return {"ok": true, "method": "ticket", "method_id": Payment.TICKET, "cost_dew": 0, "reason": ""}
		var single_cost: int = get_single_cost(banner_id)
		var dew_now: int = economy_manager.dew if economy_manager != null else 0
		if dew_now >= single_cost:
			return {"ok": true, "method": "dew", "method_id": Payment.DEW, "cost_dew": single_cost, "reason": ""}
		return {"ok": false, "method": "dew", "method_id": Payment.DEW, "cost_dew": single_cost, "reason": "露珠不足（需要 %d）" % single_cost}

	# 多连抽：优先用等量免费抽卡券，否则露珠（五连享 9 折）
	if _free_tickets >= count:
		return {"ok": true, "method": "ticket", "method_id": Payment.TICKET, "cost_dew": 0, "reason": ""}
	var multi_cost: int = get_five_pull_cost(banner_id) if count == 5 else get_cost_for_pulls(banner_id, count)
	var dew_have: int = economy_manager.dew if economy_manager != null else 0
	if dew_have >= multi_cost:
		return {"ok": true, "method": "dew", "method_id": Payment.DEW, "cost_dew": multi_cost, "reason": ""}
	return {"ok": false, "method": "dew", "method_id": Payment.DEW, "cost_dew": multi_cost, "reason": "露珠不足（需要 %d）" % multi_cost}


# ------------------------------------------------------------
# 抽卡流程
# ------------------------------------------------------------

func has_active_session() -> bool:
	return not _session.is_empty() and not bool(_session.get("finished", false))


func cancel_session() -> void:
	_session = {}


## 开始一次单抽 / 五连抽。返回 { ok, method, cost_dew, groups } 或 { ok:false, reason }
func start_pull(banner_id: String, count: int = 1) -> Dictionary:
	if not _banners_by_id.has(banner_id):
		return {"ok": false, "reason": "卡池不存在"}
	if has_active_session():
		return {"ok": false, "reason": "请先完成当前抽卡选择"}
	var plan: Dictionary = get_pull_plan(banner_id, count)
	if not bool(plan.get("ok", false)):
		return {"ok": false, "reason": str(plan.get("reason", "无法抽取"))}

	var method_id: int = int(plan.get("method_id", Payment.DEW))
	var cost_dew: int = int(plan.get("cost_dew", 0))
	var method_str: String = str(plan.get("method", "dew"))
	match method_id:
		Payment.DAILY_FREE:
			_daily_free_used += 1
		Payment.TICKET:
			_free_tickets -= count
		Payment.DEW:
			if economy_manager == null or not economy_manager.spend_dew(cost_dew):
				return {"ok": false, "reason": "露珠不足"}

	var banner: Dictionary = _banners_by_id[banner_id] as Dictionary
	var groups: Array[Array] = []
	for i: int in range(count):
		groups.append(_generate_group(banner, i, count))

	# 五连保底：5 组内至少 1 组含 R+ 稀有卡
	if count >= 5 and bool(_pity.get("five_pull_min_one_r_plus", true)):
		var any_r_plus: bool = false
		for g: Array in groups:
			if _group_max_rank(g) >= RARITY_RANK["R"]:
				any_r_plus = true
				break
		if not any_r_plus and not groups.is_empty():
			var target_group: Array = groups[0]
			var replaced: Dictionary = _make_offer_of_rarity(banner, "R", "R")
			if not replaced.is_empty():
				target_group[0] = replaced

	_session = {
		"banner_id": banner_id,
		"groups": groups,
		"group_index": 0,
		"picked": [],
		"finished": false,
	}

	pull_started.emit(banner_id, count, method_str, cost_dew)
	gacha_state_changed.emit()
	if not groups.is_empty():
		offer_ready.emit(0, groups.size(), _dup_offers(groups[0]))
	return {
		"ok": true,
		"method": method_str,
		"cost_dew": cost_dew,
		"count": count,
		"groups": _dup_groups(groups),
	}


func get_session_banner_id() -> String:
	return str(_session.get("banner_id", ""))


func get_current_group_index() -> int:
	return int(_session.get("group_index", 0))


func get_session_total_groups() -> int:
	if _session.is_empty():
		return 0
	return (_session.get("groups", []) as Array).size()


func get_current_offers() -> Array[Dictionary]:
	if _session.is_empty():
		return []
	var groups: Array = _session.get("groups", []) as Array
	var gi: int = int(_session.get("group_index", 0))
	if gi < 0 or gi >= groups.size():
		return []
	return _dup_offers(groups[gi] as Array)


func get_picked_results() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _session.is_empty():
		return out
	for r_var: Variant in (_session.get("picked", []) as Array):
		out.append((r_var as Dictionary).duplicate(true))
	return out


## 玩家在 3 个礼盒中选定 1 个
func pick_offer(offer_index: int) -> Dictionary:
	if _session.is_empty() or bool(_session.get("finished", false)):
		return {"ok": false, "reason": "没有进行中的抽卡"}
	var groups: Array = _session.get("groups", []) as Array
	var gi: int = int(_session.get("group_index", 0))
	if gi < 0 or gi >= groups.size():
		return {"ok": false, "reason": "礼盒组无效"}
	var group: Array = groups[gi] as Array
	if offer_index < 0 or offer_index >= group.size():
		return {"ok": false, "reason": "礼盒序号无效"}

	var chosen: Dictionary = group[offer_index] as Dictionary
	var result: Dictionary = _grant_offer(chosen)
	result["ok"] = true
	(_session["picked"] as Array).append(result)
	card_picked.emit(result)

	var total_groups: int = groups.size()
	if gi + 1 < total_groups:
		_session["group_index"] = gi + 1
		var next_gi: int = gi + 1
		offer_ready.emit(next_gi, total_groups, _dup_offers(groups[next_gi] as Array))
		result["has_more"] = true
		result["group_index"] = next_gi
		return result

	_session["finished"] = true
	var all_results: Array[Dictionary] = get_picked_results()
	pull_finished.emit(all_results)
	result["has_more"] = false
	result["results"] = all_results
	return result


## 一键快捷挑选：自动选出当前组稀有度最高（同稀有度优先未拥有）的礼盒
func pick_best_current() -> Dictionary:
	var offers: Array[Dictionary] = get_current_offers()
	if offers.is_empty():
		return {"ok": false, "reason": "没有可选的礼盒"}
	var best_idx: int = 0
	var best_score: int = -1
	for i: int in range(offers.size()):
		var o: Dictionary = offers[i]
		var rank: int = int(RARITY_RANK.get(str(o.get("rarity", "N")), 0))
		var score: int = rank * 100
		if str(o.get("kind", "item")) == "item" and not is_owned(str(o.get("id", ""))):
			score += 10
		if str(o.get("category", "")) == "animal":
			score += 1
		if score > best_score:
			best_score = score
			best_idx = i
	return pick_offer(best_idx)


# ------------------------------------------------------------
# 概率与保底生成
# ------------------------------------------------------------

func _generate_group(banner: Dictionary, _group_index: int, _total_groups: int) -> Array[Dictionary]:
	var banner_id: String = str(banner.get("id", ""))
	var pull_no: int = _total_pulls + 1
	var first_pull_min: String = str(_pity.get("first_pull_min_rarity", "R"))
	var third_pull_animal: bool = bool(_pity.get("third_pull_guaranteed_animal", true))
	var sr_every: int = maxi(1, int(_pity.get("sr_pity_every", 5)))
	var ssr_every: int = maxi(1, int(_pity.get("ssr_pity_every", 15)))

	var min_rarity: String = "N"
	var guarantee_animal: bool = false

	if pull_no == 1 and not first_pull_min.is_empty():
		min_rarity = _higher_rarity(min_rarity, first_pull_min)
	if third_pull_animal and pull_no == 3:
		guarantee_animal = true
	if _pulls_since_sr + 1 >= sr_every:
		min_rarity = _higher_rarity(min_rarity, "SR")
	if _pulls_since_ssr + 1 >= ssr_every:
		min_rarity = _higher_rarity(min_rarity, "SSR")

	var offers: Array[Dictionary] = []
	for i: int in range(OFFERS_PER_GROUP):
		offers.append(_roll_offer(banner))

	if guarantee_animal:
		_apply_animal_guarantee(offers, banner)
	if RARITY_RANK.get(min_rarity, 0) > 0:
		_apply_min_rarity_guarantee(offers, banner, min_rarity)

	# 更新累计与保底计数：本组出现 SR+ / SSR 时重置对应计数
	_total_pulls += 1
	_pulls_since_sr += 1
	_pulls_since_ssr += 1
	var max_rank: int = _group_max_rank(offers)
	if max_rank >= int(RARITY_RANK["SR"]):
		_pulls_since_sr = 0
	if max_rank >= int(RARITY_RANK["SSR"]):
		_pulls_since_ssr = 0
	_banner_pull_counts[banner_id] = get_banner_pull_count(banner_id) + 1
	return offers


func _roll_offer(banner: Dictionary) -> Dictionary:
	var rarity: String = _roll_rarity(banner, "N")
	var offer: Dictionary = _make_offer_of_rarity(banner, rarity, "N")
	if offer.is_empty():
		# 极端兜底：遍历所有稀有度
		for r: String in RARITY_ORDER:
			offer = _make_offer_of_rarity(banner, r, "N")
			if not offer.is_empty():
				break
	return offer


func _roll_rarity(banner: Dictionary, min_rarity: String) -> String:
	var weights: Dictionary = banner.get("rarity_weights", {}) as Dictionary
	var min_rank: int = int(RARITY_RANK.get(min_rarity, 0))
	var total_w: int = 0
	for r: String in RARITY_ORDER:
		if int(RARITY_RANK[r]) < min_rank:
			continue
		total_w += maxi(0, int(weights.get(r, 0)))
	if total_w <= 0:
		return min_rarity
	var roll: int = _rng.randi_range(1, total_w)
	var acc: int = 0
	for r: String in RARITY_ORDER:
		if int(RARITY_RANK[r]) < min_rank:
			continue
		acc += maxi(0, int(weights.get(r, 0)))
		if roll <= acc:
			return r
	return min_rarity


## 按指定稀有度生成一个候选项；若该池该稀有度为空则返回 {}
func _make_offer_of_rarity(banner: Dictionary, rarity: String, _fallback_rarity: String = "N") -> Dictionary:
	var pool_cats: Array = banner.get("pool_categories", []) as Array
	var allow_blessing: bool = pool_cats.has("blessing")
	var item_cats: Array = []
	for c_var: Variant in pool_cats:
		var c: String = str(c_var)
		if c != "blessing":
			item_cats.append(c)

	var candidates: Array[Dictionary] = []
	if item_database != null:
		for it: Dictionary in item_database.get_items_by_rarity(rarity, item_cats):
			candidates.append(_make_item_offer(it))
	if allow_blessing:
		for card: Dictionary in _blessings:
			if str(card.get("rarity", "N")) == rarity:
				candidates.append(_make_blessing_offer(card))
	if candidates.is_empty():
		return {}
	return (candidates[_rng.randi_range(0, candidates.size() - 1)] as Dictionary).duplicate(true)


## 萌宠保底：确保 3 个礼盒中至少有 1 个动物（即使当前卡池主题不含动物）
func _apply_animal_guarantee(offers: Array[Dictionary], banner: Dictionary) -> void:
	for o: Dictionary in offers:
		if str(o.get("category", "")) == "animal":
			return
	var animal_offer: Dictionary = _make_animal_offer(banner)
	if animal_offer.is_empty():
		return
	var replace_idx: int = _find_lowest_rank_index(offers)
	offers[replace_idx] = animal_offer


func _make_animal_offer(banner: Dictionary) -> Dictionary:
	if item_database == null:
		return {}
	var animals: Array[Dictionary] = item_database.get_items_by_category("animal")
	if animals.is_empty():
		return {}
	# 按卡池稀有度权重挑选动物稀有度，并优先动物池中确实存在的稀有度
	var weights: Dictionary = banner.get("rarity_weights", {}) as Dictionary
	var available: Array[String] = []
	for a: Dictionary in animals:
		var r: String = str(a.get("rarity", "N"))
		if not available.has(r):
			available.append(r)
	var total_w: int = 0
	for r: String in available:
		total_w += maxi(1, int(weights.get(r, 10)))
	var pick_r: String = available[0]
	if total_w > 0:
		var roll: int = _rng.randi_range(1, total_w)
		var acc: int = 0
		for r: String in available:
			acc += maxi(1, int(weights.get(r, 10)))
			if roll <= acc:
				pick_r = r
				break
	var filtered: Array[Dictionary] = []
	for a: Dictionary in animals:
		if str(a.get("rarity", "N")) == pick_r:
			filtered.append(a)
	if filtered.is_empty():
		filtered = animals
	var chosen: Dictionary = filtered[_rng.randi_range(0, filtered.size() - 1)]
	return _make_item_offer(chosen)


## 稀有度保底：确保 3 个礼盒中至少有 1 个达到 min_rarity
func _apply_min_rarity_guarantee(offers: Array[Dictionary], banner: Dictionary, min_rarity: String) -> void:
	var min_rank: int = int(RARITY_RANK.get(min_rarity, 0))
	for o: Dictionary in offers:
		if int(RARITY_RANK.get(str(o.get("rarity", "N")), 0)) >= min_rank:
			return
	var target_rarity: String = min_rarity
	var replacement: Dictionary = _make_offer_of_rarity(banner, target_rarity, target_rarity)
	# 若该池在保底稀有度下没有可选条目（例如某池无 SSR 祝福），逐级尝试其他 ≥ min 的稀有度
	if replacement.is_empty():
		for r: String in RARITY_ORDER:
			if int(RARITY_RANK[r]) < min_rank:
				continue
			replacement = _make_offer_of_rarity(banner, r, target_rarity)
			if not replacement.is_empty():
				break
	if replacement.is_empty():
		return
	var replace_idx: int = _find_lowest_rank_index(offers)
	replacement["guaranteed"] = true
	offers[replace_idx] = replacement


func _find_lowest_rank_index(offers: Array[Dictionary]) -> int:
	var idx: int = 0
	var lowest: int = 999
	for i: int in range(offers.size()):
		var r: int = int(RARITY_RANK.get(str(offers[i].get("rarity", "N")), 0))
		if r < lowest:
			lowest = r
			idx = i
	return idx


func _group_max_rank(group: Array) -> int:
	var m: int = 0
	for o_var: Variant in group:
		if o_var is Dictionary:
			var r: int = int(RARITY_RANK.get(str((o_var as Dictionary).get("rarity", "N")), 0))
			m = maxi(m, r)
	return m


func _higher_rarity(a: String, b: String) -> String:
	return a if int(RARITY_RANK.get(a, 0)) >= int(RARITY_RANK.get(b, 0)) else b


# ------------------------------------------------------------
# 候选项构造与发放
# ------------------------------------------------------------

func _make_item_offer(item_data: Dictionary) -> Dictionary:
	var item_id: String = str(item_data.get("id", ""))
	var rarity: String = str(item_data.get("rarity", "N"))
	var category: String = str(item_data.get("category", ""))
	var owned_entry: Dictionary = _owned_items.get(item_id, {}) as Dictionary
	var owned_star: int = int(owned_entry.get("star", 0))
	var is_consumable: bool = category == "consumable"
	return {
		"kind": "item",
		"id": item_id,
		"name": str(item_data.get("name", item_id)),
		"rarity": rarity,
		"category": category,
		"desc": str(item_data.get("desc", item_data.get("description", ""))),
		"color_hex": str(item_data.get("color_hex", "#CCCCCC")),
		"owned": owned_star > 0,
		"owned_star": owned_star,
		"is_consumable": is_consumable,
		"guaranteed": false,
	}


func _make_blessing_offer(card: Dictionary) -> Dictionary:
	var card_id: String = str(card.get("id", ""))
	var rarity: String = str(card.get("rarity", "R"))
	return {
		"kind": "blessing",
		"id": card_id,
		"name": str(card.get("name", card_id)),
		"rarity": rarity,
		"category": "blessing",
		"desc": str(card.get("desc", "")),
		"color_hex": "#B892FF",
		"owned": _blessing_levels.has(card_id),
		"owned_star": int(_blessing_levels.get(card_id, 0)),
		"is_consumable": false,
		"blessing_key": str(card.get("key", "")),
		"max_level": int(card.get("max_level", 1)),
		"guaranteed": false,
	}


func _grant_offer(offer: Dictionary) -> Dictionary:
	var result: Dictionary = offer.duplicate(true)
	result["star_up"] = false
	result["new_star"] = 0
	result["refund_dew"] = 0
	result["maxed"] = false
	result["blessing_level"] = 0
	result["is_new"] = false

	var kind: String = str(offer.get("kind", "item"))
	var rarity: String = str(offer.get("rarity", "N"))

	if kind == "blessing":
		var card_id: String = str(offer.get("id", ""))
		var card: Dictionary = _blessings_by_id.get(card_id, {}) as Dictionary
		if card.is_empty():
			result["ok"] = false
			return result
		var max_level: int = maxi(1, int(card.get("max_level", 1)))
		var cur_level: int = int(_blessing_levels.get(card_id, 0))
		if cur_level >= max_level:
			var refund: int = BalanceConfig.get_max_star_duplicate_refund(rarity)
			if refund > 0 and economy_manager != null:
				economy_manager.add_dew(refund)
			result["refund_dew"] = refund
			result["maxed"] = true
			result["blessing_level"] = cur_level
		else:
			_blessing_levels[card_id] = cur_level + 1
			result["blessing_level"] = cur_level + 1
			result["is_new"] = cur_level == 0
		result["blessing_max_level"] = max_level
		result["blessing_key"] = str(card.get("key", ""))
		gacha_state_changed.emit()
		return result

	# 普通图鉴物件 / 道具
	var item_id: String = str(offer.get("id", ""))
	var data: Dictionary = item_database.get_item(item_id) if item_database != null else {}
	var category: String = str(data.get("category", offer.get("category", "")))

	if category == "consumable":
		if draft_manager != null:
			draft_manager.add_item(item_id, 1)
		result["is_new"] = true
		result["granted_count"] = 1
		gacha_state_changed.emit()
		return result

	var entry: Dictionary = (_owned_items.get(item_id, {"star": 0, "count": 0}) as Dictionary).duplicate(true)
	var cur_star: int = int(entry.get("star", 0))
	entry["count"] = int(entry.get("count", 0)) + 1
	if cur_star <= 0:
		entry["star"] = 1
		result["is_new"] = true
		result["new_star"] = 1
		if draft_manager != null:
			draft_manager.add_item(item_id, 1)
	elif cur_star < MAX_STAR:
		entry["star"] = cur_star + 1
		result["star_up"] = true
		result["new_star"] = cur_star + 1
	else:
		entry["star"] = MAX_STAR
		var refund_star: int = BalanceConfig.get_max_star_duplicate_refund(rarity)
		if refund_star > 0 and economy_manager != null:
			economy_manager.add_dew(refund_star)
		result["refund_dew"] = refund_star
		result["maxed"] = true
		result["new_star"] = MAX_STAR
	_owned_items[item_id] = entry
	gacha_state_changed.emit()
	return result


## 直接发放指定图鉴物件（供奇遇事件 / 测试调用）；重复自动升星，满星返还露珠
func grant_item(item_id: String, times: int = 1) -> Dictionary:
	if item_database == null or not item_database.has_item(item_id):
		return {"ok": false, "reason": "未知物件"}
	var data: Dictionary = item_database.get_item(item_id)
	var last: Dictionary = {}
	for i: int in range(maxi(1, times)):
		last = _grant_offer(_make_item_offer(data))
	last["ok"] = true
	return last


## 直接发放指定祝福卡（供测试 / 调试）
func grant_blessing(card_id: String) -> Dictionary:
	if not _blessings_by_id.has(card_id):
		return {"ok": false, "reason": "未知祝福卡"}
	var res: Dictionary = _grant_offer(_make_blessing_offer(_blessings_by_id[card_id] as Dictionary))
	res["ok"] = true
	return res


# ------------------------------------------------------------
# 收藏 / 祝福查询
# ------------------------------------------------------------

func is_owned(item_id: String) -> bool:
	if not _owned_items.has(item_id):
		return false
	return int((_owned_items[item_id] as Dictionary).get("star", 0)) > 0


## 产泡公式使用的星级（未拥有时按 ★1 = 1.0x 计算）
func get_star(item_id: String) -> int:
	if not _owned_items.has(item_id):
		return 1
	return clampi(int((_owned_items[item_id] as Dictionary).get("star", 1)), 1, MAX_STAR)


func get_owned_items() -> Dictionary:
	return _owned_items.duplicate(true)


func get_blessing_level(card_id: String) -> int:
	return int(_blessing_levels.get(card_id, 0))


func get_blessing_level_by_key(key: String) -> int:
	if not _blessings_by_key.has(key):
		return 0
	var card: Dictionary = _blessings_by_key[key] as Dictionary
	return int(_blessing_levels.get(str(card.get("id", "")), 0))


## 祝福实际生效数值 = 等级 × value_per_level
func get_blessing_value(key: String) -> float:
	if not _blessings_by_key.has(key):
		return 0.0
	var card: Dictionary = _blessings_by_key[key] as Dictionary
	var level: int = int(_blessing_levels.get(str(card.get("id", "")), 0))
	if level <= 0:
		return 0.0
	return float(level) * float(card.get("value_per_level", 0.0))


func get_blessing_levels() -> Dictionary:
	return _blessing_levels.duplicate(true)


func get_pity_state() -> Dictionary:
	_refresh_daily()
	var sr_every: int = maxi(1, int(_pity.get("sr_pity_every", 5)))
	var ssr_every: int = maxi(1, int(_pity.get("ssr_pity_every", 15)))
	return {
		"total_pulls": _total_pulls,
		"pulls_since_sr": _pulls_since_sr,
		"pulls_since_ssr": _pulls_since_ssr,
		"pulls_until_sr": maxi(1, sr_every - _pulls_since_sr),
		"pulls_until_ssr": maxi(1, ssr_every - _pulls_since_ssr),
		"sr_pity_every": sr_every,
		"ssr_pity_every": ssr_every,
		"daily_free_remaining": get_daily_free_remaining(),
		"daily_free_limit": get_daily_free_limit(),
		"free_tickets": _free_tickets,
		"next_pull_is_first": _total_pulls == 0,
		"next_pull_is_third_animal": _total_pulls == 2,
	}


# ------------------------------------------------------------
# 辅助
# ------------------------------------------------------------

func _dup_offers(offers: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for o_var: Variant in offers:
		if o_var is Dictionary:
			out.append((o_var as Dictionary).duplicate(true))
	return out


func _dup_groups(groups: Array) -> Array:
	var out: Array = []
	for g_var: Variant in groups:
		if g_var is Array:
			out.append(_dup_offers(g_var as Array))
	return out


# ------------------------------------------------------------
# 存档
# ------------------------------------------------------------

func export_state() -> Dictionary:
	return {
		"owned_items": _owned_items.duplicate(true),
		"blessing_levels": _blessing_levels.duplicate(true),
		"free_tickets": _free_tickets,
		"daily_free_used": _daily_free_used,
		"daily_date": _daily_date,
		"total_pulls": _total_pulls,
		"pulls_since_sr": _pulls_since_sr,
		"pulls_since_ssr": _pulls_since_ssr,
		"banner_pull_counts": _banner_pull_counts.duplicate(true),
		"active_banner_id": _active_banner_id,
	}


func import_state(d: Dictionary) -> void:
	_owned_items = {}
	if d.get("owned_items") is Dictionary:
		for k_var: Variant in (d["owned_items"] as Dictionary).keys():
			var entry_raw: Variant = (d["owned_items"] as Dictionary)[k_var]
			if entry_raw is Dictionary:
				_owned_items[str(k_var)] = {
					"star": clampi(int((entry_raw as Dictionary).get("star", 1)), 1, MAX_STAR),
					"count": maxi(0, int((entry_raw as Dictionary).get("count", 1))),
				}
	_blessing_levels = {}
	if d.get("blessing_levels") is Dictionary:
		for k_var: Variant in (d["blessing_levels"] as Dictionary).keys():
			var lvl: int = int((d["blessing_levels"] as Dictionary)[k_var])
			if lvl > 0:
				_blessing_levels[str(k_var)] = lvl
	_free_tickets = maxi(0, int(d.get("free_tickets", BalanceConfig.get_starting_free_tickets())))
	_daily_free_used = maxi(0, int(d.get("daily_free_used", 0)))
	_daily_date = str(d.get("daily_date", ""))
	_total_pulls = maxi(0, int(d.get("total_pulls", 0)))
	_pulls_since_sr = maxi(0, int(d.get("pulls_since_sr", 0)))
	_pulls_since_ssr = maxi(0, int(d.get("pulls_since_ssr", 0)))
	_banner_pull_counts = {}
	if d.get("banner_pull_counts") is Dictionary:
		for k_var: Variant in (d["banner_pull_counts"] as Dictionary).keys():
			_banner_pull_counts[str(k_var)] = maxi(0, int((d["banner_pull_counts"] as Dictionary)[k_var]))
	var saved_banner: String = str(d.get("active_banner_id", ""))
	if not saved_banner.is_empty() and _banners_by_id.has(saved_banner):
		_active_banner_id = saved_banner
	_session = {}
	_refresh_daily()
	banner_changed.emit(_active_banner_id)
	gacha_state_changed.emit()


func reset_state() -> void:
	_owned_items.clear()
	_blessing_levels.clear()
	_free_tickets = BalanceConfig.get_starting_free_tickets()
	_daily_free_used = 0
	_total_pulls = 0
	_pulls_since_sr = 0
	_pulls_since_ssr = 0
	_banner_pull_counts.clear()
	_session = {}
	_refresh_daily()
	gacha_state_changed.emit()
