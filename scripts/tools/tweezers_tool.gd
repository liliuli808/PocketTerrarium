class_name TweezersTool
extends Node

## 小镊子投喂工具：
## - 夹起小鱼干 (snack_fish) 或森林甜浆果 (snack_berry) 投喂瓶内小动物
## - 提升动物好感度 (0..5 心) + 触发爱心粒子与开心弹跳 + 发放露珠并核销 WishManager 喂食心愿

signal creature_fed(key: Vector3i, creature_id: String, snack_id: String, new_affinity: int, dew_reward: int)

const FEEDABLE_CREATURES: Array[String] = [
	"cat", "frog", "milk_frog", "capybara", "mole", "star_owl", "bird_nest",
	"snail", "ladybug", "sparrow", "squirrel", "blue_butterfly", "hedgehog", "aurora_deer",
]
const DEW_REWARD_PER_FEED: int = 15

@export var grid_manager: GridManager
@export var item_database: ItemDatabase
@export var economy_manager: EconomyManager
@export var wish_manager: WishManager
@export var feedback_manager: FeedbackManager

var active_snack_id: String = "snack_fish"


func set_active_snack(snack_id: String) -> void:
	if snack_id in ["snack_fish", "snack_berry"]:
		active_snack_id = snack_id


func get_active_snack() -> String:
	return active_snack_id


func _is_feedable_creature(id: String) -> bool:
	if id.is_empty():
		return false
	if FEEDABLE_CREATURES.has(id):
		return true
	return item_database != null and item_database.get_item_category(id) == "animal"


func _resolve_creature_target(key: Vector3i) -> Dictionary:
	if grid_manager == null or not grid_manager.has_cell_3d(key):
		return {"key": key, "creature_id": ""}
	for ov: String in grid_manager.get_overlays_3d(key):
		if _is_feedable_creature(ov):
			return {"key": key, "creature_id": ov}
	var base_id: String = grid_manager.get_item_id_3d(key)
	if _is_feedable_creature(base_id):
		return {"key": key, "creature_id": base_id}
	# 若有邻格漫游小动物恰好走到此格，同样可直接投喂！
	if grid_manager.has_method("find_roaming_animal_home_at"):
		var home_key: Vector3i = grid_manager.call("find_roaming_animal_home_at", key) as Vector3i
		if home_key.x != -999:
			for ov2: String in grid_manager.get_overlays_3d(home_key):
				if _is_feedable_creature(ov2):
					return {"key": home_key, "creature_id": ov2}
			var home_base: String = grid_manager.get_item_id_3d(home_key)
			if _is_feedable_creature(home_base):
				return {"key": home_key, "creature_id": home_base}
	return {"key": key, "creature_id": ""}


func find_creature_on_tile(key: Vector3i) -> String:
	return str(_resolve_creature_target(key).get("creature_id", ""))


## 返回结果字典：{"status": "fed"|"no_creature"|"no_snack", "creature_id": ..., "affinity": ..., "dew": ...}
func apply_at(key: Vector3i, override_snack_id: String = "") -> Dictionary:
	var resolved: Dictionary = _resolve_creature_target(key)
	var target_key: Vector3i = resolved["key"] as Vector3i
	var creature_id: String = str(resolved.get("creature_id", ""))
	if creature_id.is_empty():
		return {"status": "no_creature"}

	var snack_id: String = override_snack_id if not override_snack_id.is_empty() else active_snack_id
	if economy_manager == null:
		return {"status": "no_snack", "snack_id": snack_id}

	# 若当前选中零食耗尽，自动尝试另一种还有库存的零食，减少挫败感
	if economy_manager.get_snack_count(snack_id) <= 0:
		var alt: String = "snack_berry" if snack_id == "snack_fish" else "snack_fish"
		if economy_manager.get_snack_count(alt) > 0:
			snack_id = alt
			active_snack_id = alt
		else:
			return {"status": "no_snack", "snack_id": snack_id}

	if not economy_manager.consume_snack(snack_id):
		return {"status": "no_snack", "snack_id": snack_id}

	economy_manager.total_fed_count += 1
	economy_manager.add_dew(DEW_REWARD_PER_FEED)
	var new_affinity: int = grid_manager.add_creature_affinity_3d(target_key, 1)

	if grid_manager.has_method("trigger_creature_celebrate_3d"):
		grid_manager.call("trigger_creature_celebrate_3d", target_key)
	grid_manager.interact_cell_3d(target_key)
	if feedback_manager != null:
		var sfx: String = "cat_purr"
		match creature_id:
			"frog", "milk_frog":
				sfx = "frog_cute"
			"bird_nest", "sparrow":
				sfx = "bird_chirp"
			"mole", "hedgehog", "squirrel":
				sfx = "mole_squeak"
			"star_owl":
				sfx = "owl_hoot_soft"
			"aurora_deer", "blue_butterfly":
				sfx = "harp_sparkle"
			_:
				sfx = "cat_purr"
		feedback_manager.play_sfx(sfx)
		var fx_pos: Vector3 = grid_manager.get_tile_live_creature_pos_3d(target_key) if grid_manager.has_method("get_tile_live_creature_pos_3d") else grid_manager.get_tile_world_top_3d(target_key)
		feedback_manager.play_reaction_vfx(fx_pos, "heart_puff", grid_manager)
		feedback_manager.trigger_haptic(22)

	if wish_manager != null:
		wish_manager.notify_creature_fed(target_key, snack_id)

	creature_fed.emit(target_key, creature_id, snack_id, new_affinity, DEW_REWARD_PER_FEED)
	return {
		"status": "fed",
		"creature_id": creature_id,
		"snack_id": snack_id,
		"affinity": new_affinity,
		"dew": DEW_REWARD_PER_FEED,
	}
