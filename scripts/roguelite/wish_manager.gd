class_name WishManager
extends Node

## v3.0 动物心愿气泡系统（读取 data/wishes.json）
## - 每隔 20~30 秒为瓶内小动物生成愿望气泡（全场上限 2 个，永不倒计时、永不失败）
## - 满足后发放大量活力值、露珠与额外元素

signal wishes_loaded(count: int)
signal wish_spawned(wish_instance: Dictionary)
signal wish_fulfilled(wish_instance: Dictionary)
signal wishes_updated(active_wishes: Array[Dictionary])

const WISHES_JSON_PATH: String = "res://data/wishes.json"
const MAX_ACTIVE_WISHES: int = 2
const SPAWN_INTERVAL_MIN: float = 20.0
const SPAWN_INTERVAL_MAX: float = 30.0

@export var grid_manager: GridManager
@export var elevation_hydro_system: ElevationHydroSystem
@export var vitality_manager: VitalityManager
@export var economy_manager: EconomyManager
@export var draft_manager: DraftManager
@export var feedback_manager: FeedbackManager

var _definitions: Array[Dictionary] = []
var _active_wishes: Array[Dictionary] = [] # { "wish_id", "key": Vector3i, "data": Dictionary }
var _timer: Timer = null


func _ready() -> void:
	load_wishes()
	_timer = Timer.new()
	_timer.name = "WishSpawnTimer"
	_timer.one_shot = true
	_timer.timeout.connect(_on_spawn_timer)
	add_child(_timer)
	_schedule_next_spawn()

	if grid_manager != null:
		grid_manager.item_placed_3d.connect(_on_world_changed)
		grid_manager.item_transformed_3d.connect(_on_world_changed)
		grid_manager.item_cleared_3d.connect(_on_cell_cleared)
		grid_manager.overlay_added_3d.connect(_on_overlay_added)
		grid_manager.grid_state_restored.connect(func() -> void:
			clear_all_wishes()
			evaluate_wishes()
		)
	if elevation_hydro_system != null:
		elevation_hydro_system.waterfalls_updated.connect(func(_c: int) -> void: evaluate_wishes())


func _on_world_changed(_key: Vector3i, item_id: String, _other: String) -> void:
	if _active_wishes.size() < MAX_ACTIVE_WISHES and _has_wish_for_creature(item_id):
		try_spawn_random_wish()
	evaluate_wishes()


func _has_wish_for_creature(creature_id: String) -> bool:
	if creature_id.is_empty():
		return false
	for def_w: Dictionary in _definitions:
		if str(def_w.get("creature_id", "")) == creature_id:
			return true
	return false


func load_wishes(json_path: String = WISHES_JSON_PATH) -> bool:
	_definitions.clear()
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
			_definitions.append((entry as Dictionary).duplicate(true))
	wishes_loaded.emit(_definitions.size())
	return true


func get_active_wishes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for w: Dictionary in _active_wishes:
		out.append(w.duplicate(true))
	return out


func clear_all_wishes() -> void:
	_active_wishes.clear()
	wishes_updated.emit(get_active_wishes())


func _schedule_next_spawn() -> void:
	if _timer != null:
		_timer.start(randf_range(SPAWN_INTERVAL_MIN, SPAWN_INTERVAL_MAX))


func _on_spawn_timer() -> void:
	try_spawn_random_wish()
	_schedule_next_spawn()


func _on_overlay_added(_key: Vector3i, overlay_id: String) -> void:
	if _active_wishes.size() < MAX_ACTIVE_WISHES and _has_wish_for_creature(overlay_id):
		try_spawn_random_wish()
	evaluate_wishes()


func _on_cell_cleared(key: Vector3i, _removed: String) -> void:
	var kept: Array[Dictionary] = []
	var changed: bool = false
	for w: Dictionary in _active_wishes:
		if (w["key"] as Vector3i) == key:
			changed = true
		else:
			kept.append(w)
	if changed:
		_active_wishes = kept
		wishes_updated.emit(get_active_wishes())


## 尝试为瓶内现存小动物生成一个新心愿（公开方法便于确定性测试）
func try_spawn_random_wish() -> bool:
	if _active_wishes.size() >= MAX_ACTIVE_WISHES or grid_manager == null or _definitions.is_empty():
		return false

	var candidates: Array[Dictionary] = []
	for key: Vector3i in grid_manager.get_all_keys_3d():
		var already_has: bool = false
		for aw: Dictionary in _active_wishes:
			if (aw["key"] as Vector3i) == key:
				already_has = true
				break
		if already_has:
			continue
		var ovs: Array[String] = grid_manager.get_overlays_3d(key)
		var base_id: String = grid_manager.get_item_id_3d(key)
		for def_w: Dictionary in _definitions:
			var cid: String = str(def_w.get("creature_id", ""))
			if ovs.has(cid) or base_id == cid:
				candidates.append({"key": key, "data": def_w})

	if candidates.is_empty():
		return false
	var chosen: Dictionary = candidates[randi() % candidates.size()] as Dictionary
	var inst: Dictionary = {
		"wish_id": str((chosen["data"] as Dictionary).get("id", "")),
		"key": chosen["key"] as Vector3i,
		"data": (chosen["data"] as Dictionary).duplicate(true),
	}
	_active_wishes.append(inst)
	wish_spawned.emit(inst.duplicate(true))
	wishes_updated.emit(get_active_wishes())
	return true


## 在指定坐标投喂零食时核销对应的 feed_item 心愿（也支持点击心愿气泡快捷投喂）
func notify_creature_fed(key: Vector3i, snack_id: String) -> bool:
	for i: int in range(_active_wishes.size()):
		var w: Dictionary = _active_wishes[i] as Dictionary
		if (w["key"] as Vector3i) != key:
			continue
		var wd: Dictionary = w["data"] as Dictionary
		if str(wd.get("condition_type", "")) == "feed_item" and str(wd.get("target_item_id", "")) == snack_id:
			_fulfill_wish_at(i)
			return true
	return false


## Phase 2 便捷投喂兜底：点击“想吃零食”的心愿气泡可直接消耗库存零食投喂并核销心愿（Phase 3 镊子也可拖拽投喂）
func try_quick_feed_wish(key: Vector3i) -> String:
	for i: int in range(_active_wishes.size()):
		var w: Dictionary = _active_wishes[i] as Dictionary
		if (w["key"] as Vector3i) != key:
			continue
		var wd: Dictionary = w["data"] as Dictionary
		if str(wd.get("condition_type", "")) != "feed_item":
			return "not_feed"
		var snack_id: String = str(wd.get("target_item_id", ""))
		if economy_manager == null or not economy_manager.consume_snack(snack_id):
			return "no_snack"
		economy_manager.total_fed_count += 1
		if grid_manager != null:
			grid_manager.add_creature_affinity_3d(key, 1)
		_fulfill_wish_at(i)
		return "fed"
	return "not_found"


func evaluate_wishes() -> void:
	if grid_manager == null or _active_wishes.is_empty():
		return
	for i: int in range(_active_wishes.size() - 1, -1, -1):
		var w: Dictionary = _active_wishes[i] as Dictionary
		var key: Vector3i = w["key"] as Vector3i
		var wd: Dictionary = w["data"] as Dictionary
		var ctype: String = str(wd.get("condition_type", ""))
		var met: bool = false
		match ctype:
			"near_item":
				var target_id: String = str(wd.get("target_item_id", ""))
				var rng: int = int(wd.get("range", 1))
				met = _has_item_in_range(key, target_id, rng)
			"jar_has_waterfall":
				met = elevation_hydro_system != null and elevation_hydro_system.has_waterfall()
		if met:
			_fulfill_wish_at(i)


func _has_item_in_range(center_key: Vector3i, target_id: String, max_range: int) -> bool:
	var c2: Vector2i = HexMath.key_to_2d(center_key)
	for coord: Vector2i in grid_manager.get_layer_coords(center_key.x):
		if HexMath.hex_distance(c2, coord) <= max_range:
			var k := HexMath.axial_to_3d(center_key.x, coord)
			if grid_manager.get_item_id_3d(k) == target_id or grid_manager.has_overlay_3d(k, target_id):
				return true
	return false


func _fulfill_wish_at(idx: int) -> void:
	var w: Dictionary = _active_wishes[idx] as Dictionary
	_active_wishes.remove_at(idx)
	var key: Vector3i = w["key"] as Vector3i
	var wd: Dictionary = w["data"] as Dictionary

	var r_vit: int = int(wd.get("reward_vitality", 40))
	var r_dew: int = int(wd.get("reward_dew", 25))
	var bonus_id: String = str(wd.get("bonus_item_id", ""))

	if vitality_manager != null:
		vitality_manager.add_vitality(r_vit)
	if economy_manager != null:
		economy_manager.add_dew(r_dew)
	if draft_manager != null and not bonus_id.is_empty():
		draft_manager.add_item(bonus_id, 1)
	if feedback_manager != null and grid_manager != null:
		feedback_manager.play_sfx("codex_unlock")
		feedback_manager.play_reaction_vfx(grid_manager.get_tile_world_top_3d(key), "heart_puff", grid_manager)
		feedback_manager.trigger_haptic(26)

	wish_fulfilled.emit(w.duplicate(true))
	wishes_updated.emit(get_active_wishes())
