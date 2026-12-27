class_name ItemDatabase
extends Node

## 读取并索引 data/catalog_items.json（47 件全品类图鉴：地形 / 植物 / 建筑 / 动物 / 道具），
## 同时兼容读取 data/items.json 中仅剩的旧版生态反应产物（lush_grass / forest_lake / milk_frog 等），
## 让旧反应、三格合体与存档保持可用，但不出现在图鉴清单与底部手牌托盘中。

signal items_loaded(total_count: int, placeable_count: int)

const ITEMS_JSON_PATH: String = "res://data/catalog_items.json"
const LEGACY_ITEMS_JSON_PATH: String = "res://data/items.json"

var _items_by_id: Dictionary = {}
var _ordered_items: Array[Dictionary] = []
var _placeable_items: Array[Dictionary] = []
var _is_loaded: bool = false


func _ready() -> void:
	load_items()


func load_items(json_path: String = ITEMS_JSON_PATH) -> bool:
	_items_by_id.clear()
	_ordered_items.clear()
	_placeable_items.clear()
	_is_loaded = false

	var parsed: Variant = _read_json_array(json_path)
	if parsed == null:
		return false

	for entry: Variant in (parsed as Array):
		if not (entry is Dictionary):
			continue
		var item_dict: Dictionary = _normalize_item((entry as Dictionary).duplicate(true))
		var item_id: String = str(item_dict.get("id", ""))
		if item_id.is_empty():
			continue
		_items_by_id[item_id] = item_dict
		_ordered_items.append(item_dict)
		if bool(item_dict.get("placeable", false)):
			_placeable_items.append(item_dict)

	# 旧版反应产物兼容（只补 catalog 中不存在的 id，不计入 47 件主图鉴）
	if json_path == ITEMS_JSON_PATH:
		_load_legacy_items()

	_is_loaded = true
	print("[ItemDatabase] Loaded %d catalog items (%d placeable) + %d legacy ids." % [
		_ordered_items.size(),
		_placeable_items.size(),
		maxi(0, _items_by_id.size() - _ordered_items.size()),
	])
	items_loaded.emit(_ordered_items.size(), _placeable_items.size())
	return true


func _read_json_array(json_path: String) -> Variant:
	if not FileAccess.file_exists(json_path):
		push_error("[ItemDatabase] Missing items config file: %s" % json_path)
		return null
	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		push_error("[ItemDatabase] Failed to open %s (err=%d)" % [json_path, FileAccess.get_open_error()])
		return null
	var raw_text: String = file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(raw_text) != OK:
		push_error("[ItemDatabase] JSON parse error in %s at line %d: %s" % [
			json_path, json.get_error_line(), json.get_error_message(),
		])
		return null
	if not (json.data is Array):
		push_error("[ItemDatabase] Root of %s must be a JSON Array." % json_path)
		return null
	return json.data


func _normalize_item(item_dict: Dictionary) -> Dictionary:
	# 新版 catalog 使用 desc 字段，旧代码读取 description：双向补齐保持兼容
	if not item_dict.has("description"):
		item_dict["description"] = str(item_dict.get("desc", ""))
	if not item_dict.has("desc"):
		item_dict["desc"] = str(item_dict.get("description", ""))
	if not item_dict.has("layer"):
		item_dict["layer"] = 0
	if not item_dict.has("rarity"):
		item_dict["rarity"] = "N"
	if not item_dict.has("base_dew_per_min"):
		item_dict["base_dew_per_min"] = 0.0
	if not item_dict.has("grow_to_stage1_sec"):
		item_dict["grow_to_stage1_sec"] = 0.0
	if not item_dict.has("grow_to_stage2_sec"):
		item_dict["grow_to_stage2_sec"] = 0.0
	if not item_dict.has("aura_type"):
		item_dict["aura_type"] = null
	if not item_dict.has("aura_value"):
		item_dict["aura_value"] = 0.0
	if not item_dict.has("placeable"):
		item_dict["placeable"] = false
	return item_dict


func _load_legacy_items() -> void:
	var legacy_parsed: Variant = _read_json_array(LEGACY_ITEMS_JSON_PATH)
	if not (legacy_parsed is Array):
		return
	for entry: Variant in (legacy_parsed as Array):
		if not (entry is Dictionary):
			continue
		var legacy: Dictionary = _normalize_item((entry as Dictionary).duplicate(true))
		var legacy_id: String = str(legacy.get("id", ""))
		if legacy_id.is_empty() or _items_by_id.has(legacy_id):
			continue
		legacy["legacy"] = true
		legacy["placeable"] = false
		legacy["rarity"] = "N"
		_items_by_id[legacy_id] = legacy


func is_loaded() -> bool:
	return _is_loaded


func has_item(item_id: String) -> bool:
	return _items_by_id.has(item_id)


func get_item(item_id: String) -> Dictionary:
	if not _items_by_id.has(item_id):
		return {}
	return (_items_by_id[item_id] as Dictionary).duplicate(true)


func get_all_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Dictionary in _ordered_items:
		out.append(item.duplicate(true))
	return out


func get_placeable_items(layer_filter: int = -999) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Dictionary in _placeable_items:
		if layer_filter != -999 and int(item.get("layer", 0)) != layer_filter:
			continue
		out.append(item.duplicate(true))
	return out


func get_item_layer(item_id: String) -> int:
	if not _items_by_id.has(item_id):
		return 0
	return int((_items_by_id[item_id] as Dictionary).get("layer", 0))


func get_item_category(item_id: String) -> String:
	if not _items_by_id.has(item_id):
		return ""
	return str((_items_by_id[item_id] as Dictionary).get("category", ""))


func get_item_rarity(item_id: String) -> String:
	if not _items_by_id.has(item_id):
		return "N"
	return str((_items_by_id[item_id] as Dictionary).get("rarity", "N"))


func is_legacy_item(item_id: String) -> bool:
	if not _items_by_id.has(item_id):
		return false
	return bool((_items_by_id[item_id] as Dictionary).get("legacy", false))


func is_item_placeable(item_id: String) -> bool:
	if not _items_by_id.has(item_id):
		return false
	return bool((_items_by_id[item_id] as Dictionary).get("placeable", false))


func get_items_by_category(category: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Dictionary in _ordered_items:
		if str(item.get("category", "")) == category:
			out.append(item.duplicate(true))
	return out


func get_items_by_rarity(rarity: String, categories: Array = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Dictionary in _ordered_items:
		if str(item.get("rarity", "N")) != rarity:
			continue
		if not categories.is_empty() and not categories.has(str(item.get("category", ""))):
			continue
		out.append(item.duplicate(true))
	return out


func get_item_name(item_id: String) -> String:
	if not _items_by_id.has(item_id):
		return item_id
	return str((_items_by_id[item_id] as Dictionary).get("name", item_id))


func get_item_color(item_id: String) -> Color:
	if not _items_by_id.has(item_id):
		return Color("#CCCCCC")
	var hex: String = str((_items_by_id[item_id] as Dictionary).get("color_hex", "#CCCCCC"))
	return Color.from_string(hex, Color("#CCCCCC"))
