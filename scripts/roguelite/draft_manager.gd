class_name DraftManager
extends Node

## v3.0 轻肉鸽“生态补给包”与模式管理器
## - 支持 EXPLORE（默认：14 张起手手牌 + 升级三选一续杯）与 SANDBOX（无限沙盒）
## - 严格读取 data/draft_packs.json 并按权重及 unlocked_layers 过滤抽取 3 个不同卡包

signal packs_loaded(count: int)
signal mode_changed(mode: int)
signal inventory_changed(inventory: Dictionary)
signal draft_offered(packs: Array[Dictionary])
signal pack_picked(pack_data: Dictionary)
signal hand_depleted()

enum GameMode {
	EXPLORE = 0,
	SANDBOX = 1,
}

const DRAFT_PACKS_PATH: String = "res://data/draft_packs.json"

## PRD/TECH_SPEC 规定的 14 张初始基础元素手牌（全部为 catalog_items.json 可放置物件）
const STARTING_HAND: Dictionary = {
	"soil": 4,
	"water": 3,
	"rock": 2,
	"pine": 3,
	"cabin": 1,
	"campfire": 1,
}

@export var economy_manager: EconomyManager

var game_mode: int = GameMode.EXPLORE
var _packs: Array[Dictionary] = []
var _inventory: Dictionary = {} # item_id -> count
var _pending_draft: Array[Dictionary] = []
var _queued_draft_rolls: int = 0


func _ready() -> void:
	load_packs()
	reset_starting_hand()


func load_packs(json_path: String = DRAFT_PACKS_PATH) -> bool:
	_packs.clear()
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
			_packs.append((entry as Dictionary).duplicate(true))
	packs_loaded.emit(_packs.size())
	return true


func set_game_mode(mode: int) -> void:
	if game_mode == mode:
		return
	game_mode = mode
	mode_changed.emit(game_mode)
	inventory_changed.emit(get_inventory())


func is_explore_mode() -> bool:
	return game_mode == GameMode.EXPLORE


func reset_starting_hand() -> void:
	_inventory = STARTING_HAND.duplicate(true)
	_pending_draft.clear()
	_queued_draft_rolls = 0
	inventory_changed.emit(get_inventory())


func has_pending_draft() -> bool:
	return not _pending_draft.is_empty() or _queued_draft_rolls > 0


func queue_draft_roll(count: int = 1) -> void:
	_queued_draft_rolls += maxi(0, count)


func get_queued_draft_count() -> int:
	return _queued_draft_rolls


func pop_next_queued_draft(unlocked_layers: Array[int]) -> Array[Dictionary]:
	if _queued_draft_rolls <= 0 or not _pending_draft.is_empty():
		return []
	_queued_draft_rolls -= 1
	return roll_draft_options(unlocked_layers, 3)


func get_current_offer() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in _pending_draft:
		out.append(p.duplicate(true))
	return out


func get_inventory() -> Dictionary:
	return _inventory.duplicate(true)


func get_item_count(item_id: String) -> int:
	if game_mode == GameMode.SANDBOX:
		return 999
	return int(_inventory.get(item_id, 0))


func get_total_remaining_cards() -> int:
	if game_mode == GameMode.SANDBOX:
		return 999
	var total: int = 0
	for v: Variant in _inventory.values():
		total += maxi(0, int(v))
	return total


func can_place(item_id: String) -> bool:
	if game_mode == GameMode.SANDBOX:
		return true
	return get_item_count(item_id) > 0


func consume_item(item_id: String) -> bool:
	if game_mode == GameMode.SANDBOX:
		return true
	var cur: int = int(_inventory.get(item_id, 0))
	if cur <= 0:
		return false
	_inventory[item_id] = cur - 1
	inventory_changed.emit(get_inventory())
	if get_total_remaining_cards() == 0:
		hand_depleted.emit()
	return true


func add_item(item_id: String, count: int = 1) -> void:
	if item_id.is_empty() or count <= 0:
		return
	if item_id.begins_with("snack_"):
		if economy_manager != null:
			economy_manager.add_snack(item_id, count)
		return
	var cur: int = int(_inventory.get(item_id, 0))
	_inventory[item_id] = cur + count
	inventory_changed.emit(get_inventory())


## 按权重随机抽取 3 个不重复主题卡包（仅包含已解锁层的卡包）
func roll_draft_options(unlocked_layers: Array[int], count: int = 3) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for p: Dictionary in _packs:
		var req_layer: int = int(p.get("requires_layer", 0))
		if req_layer == 0 or unlocked_layers.has(req_layer):
			pool.append(p)

	var picked: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	while picked.size() < count and not pool.is_empty():
		var total_w: int = 0
		for p: Dictionary in pool:
			total_w += maxi(1, int(p.get("weight", 10)))
		var roll: int = rng.randi_range(1, maxi(1, total_w))
		var acc: int = 0
		var chosen_idx: int = 0
		for i: int in range(pool.size()):
			acc += maxi(1, int(pool[i].get("weight", 10)))
			if roll <= acc:
				chosen_idx = i
				break
		picked.append((pool[chosen_idx] as Dictionary).duplicate(true))
		pool.remove_at(chosen_idx)

	_pending_draft = picked
	draft_offered.emit(picked)
	return picked


func choose_pack(pack_index: int) -> Dictionary:
	if pack_index < 0 or pack_index >= _pending_draft.size():
		return {}
	var chosen: Dictionary = (_pending_draft[pack_index] as Dictionary).duplicate(true)
	_pending_draft.clear()
	var items_arr: Array = chosen.get("items", []) as Array
	for entry_var: Variant in items_arr:
		if entry_var is Dictionary:
			var d: Dictionary = entry_var as Dictionary
			add_item(str(d.get("item_id", "")), int(d.get("count", 1)))
	pack_picked.emit(chosen)
	return chosen


func export_state() -> Dictionary:
	return {
		"game_mode": game_mode,
		"inventory": _inventory.duplicate(true),
		"queued_draft_rolls": _queued_draft_rolls,
	}


func import_state(d: Dictionary) -> void:
	game_mode = int(d.get("game_mode", GameMode.EXPLORE))
	if d.has("inventory") and d["inventory"] is Dictionary:
		_inventory = (d["inventory"] as Dictionary).duplicate(true)
		# 兼容旧存档：将不可放置的遗留 milk_frog 卡牌无缝迁移为可放置的 frog
		if _inventory.has("milk_frog"):
			var legacy_cnt: int = int(_inventory.get("milk_frog", 0))
			_inventory.erase("milk_frog")
			if legacy_cnt > 0:
				_inventory["frog"] = int(_inventory.get("frog", 0)) + legacy_cnt
	_queued_draft_rolls = maxi(0, int(d.get("queued_draft_rolls", 0)))
	_pending_draft.clear()
	mode_changed.emit(game_mode)
	inventory_changed.emit(get_inventory())
