class_name SaveManager
extends Node

## v3.0 本地 JSON 持久化管理：
## - 使用 save_version = 3，严格隔离保存【自由沙盒瓶】、【探索模式当前局】与【窗台 6 槽博古架】
## - 读取 v1 / v2 旧存档时自动补齐全部 v3 字段（layer/elevation/moisture/overgrowth/creature_affinity/locked/is_unlocked/cluster_id）
## - 保留 save_game / load_game 兼容签名供既有流程与单元测试无缝调用

signal game_saved(save_path: String, cell_count: int, unlocked_count: int)
signal game_loaded(cell_count: int, unlocked_count: int)

const SAVE_PATH: String = "user://pocket_terrarium_save.json"
const SAVE_VERSION: int = 3
const DEFAULT_BOTTLE_ID: String = "grand_jar"

@export var save_path: String = SAVE_PATH

## 缓存最近一次读取或写入的完整 v3 存档镜像，确保切换模式时不会覆盖另一模式槽位
var _cached_payload: Dictionary = {}


func _resolve_path(path: String) -> String:
	return save_path if path.is_empty() else path


func has_save(path: String = "") -> bool:
	return FileAccess.file_exists(_resolve_path(path))


func get_cached_payload() -> Dictionary:
	return _cached_payload.duplicate(true)


## 将任意历史版本 (v1 / v2) 或残缺 v3 字典标准化为完整 Save v3 结构
static func migrate_save_payload(raw_data: Dictionary) -> Dictionary:
	var src_ver: int = int(raw_data.get("save_version", raw_data.get("version", 1)))
	var out: Dictionary = _make_empty_v3_payload()
	out["saved_at_unix"] = int(raw_data.get("saved_at_unix", Time.get_unix_time_from_system()))
	out["atmosphere_mood"] = clampi(int(raw_data.get("atmosphere_mood", 0)), 0, 2)

	# 迁移图鉴已解锁 ID
	var codex_list: Array[String] = []
	var raw_codex: Variant = raw_data.get("unlocked_codex_ids", [])
	if raw_codex is Array:
		for entry: Variant in (raw_codex as Array):
			var cid: String = str(entry)
			if not cid.is_empty() and not codex_list.has(cid):
				codex_list.append(cid)
	out["unlocked_codex_ids"] = codex_list

	# 迁移已完成委托
	var completed_orders: Array[String] = []
	var raw_orders: Variant = raw_data.get("completed_orders", [])
	if raw_orders is Array:
		for entry: Variant in (raw_orders as Array):
			var oid: String = str(entry)
			if not oid.is_empty() and not completed_orders.has(oid):
				completed_orders.append(oid)
	out["completed_orders"] = completed_orders

	# 迁移经济与商店状态
	if raw_data.has("economy") and raw_data["economy"] is Dictionary:
		out["economy"] = _normalize_economy(raw_data["economy"] as Dictionary)

	# 迁移博古架 6 槽
	var shelf_out: Array[Dictionary] = []
	var raw_shelf: Variant = raw_data.get("shelf_slots", [])
	if raw_shelf is Array:
		for s_var: Variant in (raw_shelf as Array):
			if s_var is Dictionary and shelf_out.size() < ShelfManager.MAX_SLOTS:
				shelf_out.append(_normalize_shelf_slot(s_var as Dictionary))
	out["shelf_slots"] = shelf_out

	# 抽卡 / 肉鸽祝福与植物成长进度（v3 附加字段，旧档缺省为空）
	if raw_data.get("gacha") is Dictionary:
		out["gacha"] = (raw_data["gacha"] as Dictionary).duplicate(true)
	if raw_data.get("plant_growth") is Dictionary:
		out["plant_growth"] = (raw_data["plant_growth"] as Dictionary).duplicate(true)
	if raw_data.get("random_events") is Dictionary:
		out["random_events"] = (raw_data["random_events"] as Dictionary).duplicate(true)

	if src_ver < 3:
		# v1 / v2 自动迁移：把顶层 cells 规范化并装入 sandbox_session
		var migrated_cells: Array[Dictionary] = _normalize_cells_array(raw_data.get("cells", []))
		var inferred_radius: int = maxi(2, int(raw_data.get("unlocked_radius", 2)))
		var inferred_layers: Array[int] = [0]
		for c: Dictionary in migrated_cells:
			var l_id: int = int(c["layer"])
			if not inferred_layers.has(l_id):
				inferred_layers.append(l_id)
			if l_id == 0:
				inferred_radius = maxi(inferred_radius, int(c["unlock_ring"]))
		inferred_radius = clampi(inferred_radius, 2, HexMath.MAX_SURFACE_RADIUS)

		out["active_mode"] = "sandbox"
		out["sandbox_session"] = {
			"bottle_id": _normalize_bottle_id(str(raw_data.get("bottle_id", DEFAULT_BOTTLE_ID))),
			"unlocked_radius": inferred_radius,
			"unlocked_layers": inferred_layers,
			"cells": migrated_cells,
		}
		out["cells"] = migrated_cells.duplicate(true)
	else:
		var mode_str: String = str(raw_data.get("active_mode", "sandbox"))
		if mode_str != "explore" and mode_str != "sandbox":
			mode_str = "sandbox"
		out["active_mode"] = mode_str

		if raw_data.has("sandbox_session") and raw_data["sandbox_session"] is Dictionary:
			out["sandbox_session"] = _normalize_session(raw_data["sandbox_session"] as Dictionary, false)
		elif raw_data.has("cells") and raw_data["cells"] is Array:
			var fallback_cells: Array[Dictionary] = _normalize_cells_array(raw_data["cells"])
			(out["sandbox_session"] as Dictionary)["cells"] = fallback_cells

		if raw_data.has("explore_session") and raw_data["explore_session"] is Dictionary:
			out["explore_session"] = _normalize_session(raw_data["explore_session"] as Dictionary, true)

		var active_sess_key: String = "explore_session" if mode_str == "explore" else "sandbox_session"
		var active_sess: Dictionary = out[active_sess_key] as Dictionary
		out["cells"] = (active_sess.get("cells", []) as Array).duplicate(true)

	return out


## 标准化单个 TileData v3 记录，补齐所有缺省字段
static func normalize_tile_record(entry: Dictionary) -> Dictionary:
	var layer_id: int = int(entry.get("layer", 0))
	var q: int = int(entry.get("q", 0))
	var r: int = int(entry.get("r", 0))
	var ring: int = int(entry.get("unlock_ring", HexMath.hex_distance(Vector2i.ZERO, Vector2i(q, r))))
	var ov_out: Array[String] = []
	var raw_ov: Variant = entry.get("overlays", [])
	if raw_ov is Array:
		for ov: Variant in (raw_ov as Array):
			var ov_s: String = str(ov)
			if not ov_s.is_empty():
				ov_out.append(ov_s)

	return {
		"layer": layer_id,
		"q": q,
		"r": r,
		"unlock_ring": ring,
		"is_unlocked": bool(entry.get("is_unlocked", true)),
		"locked": bool(entry.get("locked", false)),
		"elevation": clampi(int(entry.get("elevation", 0)), 0, GridManager.MAX_ELEVATION),
		"item_id": str(entry.get("item_id", "")),
		"overlays": ov_out,
		"moisture": clampf(float(entry.get("moisture", 50.0)), 0.0, 100.0),
		"overgrowth": clampf(float(entry.get("overgrowth", 0.0)), 0.0, 100.0),
		"creature_affinity": clampi(int(entry.get("creature_affinity", 0)), 0, 5),
		"cluster_id": entry.get("cluster_id", null),
	}


static func _normalize_cells_array(raw_cells: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not (raw_cells is Array):
		return out
	for entry: Variant in (raw_cells as Array):
		if entry is Dictionary:
			out.append(normalize_tile_record(entry as Dictionary))
	return out


static func _normalize_bottle_id(bottle_id: String) -> String:
	if bottle_id.is_empty() or bottle_id == "round_jar":
		return DEFAULT_BOTTLE_ID
	return bottle_id


static func _normalize_layers(raw_layers: Variant) -> Array[int]:
	var layers: Array[int] = [0]
	if raw_layers is Array:
		for v: Variant in (raw_layers as Array):
			var lid: int = int(v)
			if lid in [-1, 0, 1] and not layers.has(lid):
				layers.append(lid)
	return layers


static func _normalize_session(raw: Dictionary, is_explore: bool) -> Dictionary:
	var cells: Array[Dictionary] = _normalize_cells_array(raw.get("cells", []))
	var sess: Dictionary = {
		"bottle_id": _normalize_bottle_id(str(raw.get("bottle_id", DEFAULT_BOTTLE_ID))),
		"unlocked_radius": clampi(int(raw.get("unlocked_radius", 2)), 2, HexMath.MAX_SURFACE_RADIUS),
		"unlocked_layers": _normalize_layers(raw.get("unlocked_layers", [0])),
		"cells": cells,
	}
	if is_explore:
		var vit_raw: Variant = raw.get("vitality", {})
		var vit: Dictionary = vit_raw as Dictionary if vit_raw is Dictionary else {}
		sess["vitality"] = {
			"vitality": maxi(0, int(vit.get("vitality", 0))),
			"level": maxi(1, int(vit.get("level", 1))),
		}
		var draft_raw: Variant = raw.get("draft", {})
		var draft: Dictionary = draft_raw as Dictionary if draft_raw is Dictionary else {}
		sess["draft"] = {
			"game_mode": int(draft.get("game_mode", DraftManager.GameMode.EXPLORE)),
			"inventory": (draft.get("inventory", DraftManager.STARTING_HAND) as Dictionary).duplicate(true)
				if draft.get("inventory") is Dictionary else DraftManager.STARTING_HAND.duplicate(true),
		}
	return sess


static func _normalize_economy(raw: Dictionary) -> Dictionary:
	var bottles: Array[String] = []
	var raw_b: Variant = raw.get("unlocked_bottles", [DEFAULT_BOTTLE_ID, "lightbulb"])
	if raw_b is Array:
		for b: Variant in (raw_b as Array):
			var bid: String = _normalize_bottle_id(str(b))
			if not bottles.has(bid):
				bottles.append(bid)
	if not bottles.has(DEFAULT_BOTTLE_ID):
		bottles.push_front(DEFAULT_BOTTLE_ID)

	var themes: Array[String] = []
	var raw_t: Variant = raw.get("unlocked_themes", [])
	if raw_t is Array:
		for t: Variant in (raw_t as Array):
			var ts: String = str(t)
			if not ts.is_empty() and not themes.has(ts):
				themes.append(ts)

	var items: Array[String] = []
	var raw_i: Variant = raw.get("unlocked_items", [])
	if raw_i is Array:
		for it: Variant in (raw_i as Array):
			var its: String = str(it)
			if not its.is_empty() and not items.has(its):
				items.append(its)

	var snacks: Dictionary = {"snack_fish": 2, "snack_berry": 2}
	if raw.has("snack_inventory") and raw["snack_inventory"] is Dictionary:
		snacks = (raw["snack_inventory"] as Dictionary).duplicate(true)

	return {
		"dew": maxi(0, int(raw.get("dew", BalanceConfig.get_starting_dew()))),
		"total_fed_count": maxi(0, int(raw.get("total_fed_count", 0))),
		"snack_inventory": snacks,
		"unlocked_bottles": bottles,
		"unlocked_themes": themes,
		"unlocked_items": items,
	}


static func _normalize_shelf_slot(raw: Dictionary) -> Dictionary:
	var slot: Dictionary = raw.duplicate(true)
	slot["bottle_id"] = _normalize_bottle_id(str(slot.get("bottle_id", DEFAULT_BOTTLE_ID)))
	slot["unlocked_radius"] = clampi(int(slot.get("unlocked_radius", 2)), 2, HexMath.MAX_SURFACE_RADIUS)
	slot["unlocked_layers"] = _normalize_layers(slot.get("unlocked_layers", [0]))
	slot["cells"] = _normalize_cells_array(slot.get("cells", []))
	return slot


static func _make_empty_v3_payload() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"version": SAVE_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"active_mode": "sandbox",
		"atmosphere_mood": 0,
		"unlocked_codex_ids": [],
		"completed_orders": [],
		"economy": {
			"dew": BalanceConfig.get_starting_dew(),
			"total_fed_count": 0,
			"snack_inventory": {"snack_fish": 2, "snack_berry": 2},
			"unlocked_bottles": [DEFAULT_BOTTLE_ID, "lightbulb"],
			"unlocked_themes": [],
			"unlocked_items": [],
		},
		"shelf_slots": [],
		"gacha": {},
		"plant_growth": {},
		"random_events": {},
		"explore_session": {
			"bottle_id": DEFAULT_BOTTLE_ID,
			"unlocked_radius": 2,
			"unlocked_layers": [0],
			"vitality": {"vitality": 0, "level": 1},
			"draft": {
				"game_mode": DraftManager.GameMode.EXPLORE,
				"inventory": DraftManager.STARTING_HAND.duplicate(true),
			},
			"cells": [],
		},
		"sandbox_session": {
			"bottle_id": DEFAULT_BOTTLE_ID,
			"unlocked_radius": 2,
			"unlocked_layers": [0],
			"cells": [],
		},
		"cells": [],
	}


func save_game(
	grid_manager: GridManager,
	reaction_engine: ReactionEngine,
	path: String = "",
	atmosphere_mood: int = 0,
	extra: Dictionary = {}
) -> bool:
	if grid_manager == null or reaction_engine == null:
		push_warning("[SaveManager] Cannot save: GridManager or ReactionEngine is null.")
		return false

	var target_path: String = _resolve_path(path)
	var cells_snapshot: Array[Dictionary] = grid_manager.export_grid_state()
	var unlocked_ids: Array[String] = reaction_engine.get_unlocked_ids()

	var payload: Dictionary = _cached_payload.duplicate(true) if not _cached_payload.is_empty() else _make_empty_v3_payload()
	payload["save_version"] = SAVE_VERSION
	payload["version"] = SAVE_VERSION
	payload["saved_at_unix"] = int(Time.get_unix_time_from_system())
	payload["atmosphere_mood"] = clampi(atmosphere_mood, 0, 2)
	payload["unlocked_codex_ids"] = unlocked_ids

	var active_mode: String = str(extra.get("active_mode", payload.get("active_mode", "sandbox")))
	if active_mode != "explore" and active_mode != "sandbox":
		active_mode = "sandbox"
	payload["active_mode"] = active_mode

	var session_snapshot: Dictionary = {
		"bottle_id": _normalize_bottle_id(grid_manager.current_bottle_id),
		"unlocked_radius": clampi(grid_manager.unlocked_radius, 2, HexMath.MAX_SURFACE_RADIUS),
		"unlocked_layers": grid_manager.unlocked_layers.duplicate(),
		"cells": cells_snapshot,
	}

	if active_mode == "explore":
		var vit_mgr: Variant = extra.get("vitality_manager", null)
		if vit_mgr != null and vit_mgr.has_method("export_state"):
			session_snapshot["vitality"] = vit_mgr.call("export_state")
		var draft_mgr: Variant = extra.get("draft_manager", null)
		if draft_mgr != null and draft_mgr.has_method("export_state"):
			session_snapshot["draft"] = draft_mgr.call("export_state")
		payload["explore_session"] = session_snapshot
	else:
		payload["sandbox_session"] = session_snapshot

	# 顶层 cells 同步镜像当前活跃会话，保持旧工具与测试可读性
	payload["cells"] = cells_snapshot

	var eco_mgr: Variant = extra.get("economy_manager", null)
	if eco_mgr != null and eco_mgr.has_method("export_state"):
		payload["economy"] = eco_mgr.call("export_state")

	var shelf_mgr: Variant = extra.get("shelf_manager", null)
	if shelf_mgr != null and shelf_mgr.has_method("export_state"):
		payload["shelf_slots"] = shelf_mgr.call("export_state")

	var order_mgr: Variant = extra.get("order_manager", null)
	if order_mgr != null and order_mgr.has_method("get_completed_ids"):
		payload["completed_orders"] = order_mgr.call("get_completed_ids")

	var gacha_mgr: Variant = extra.get("gacha_draft_system", null)
	if gacha_mgr != null and gacha_mgr.has_method("export_state"):
		payload["gacha"] = gacha_mgr.call("export_state")

	var growth_mgr: Variant = extra.get("plant_growth_system", null)
	if growth_mgr != null and growth_mgr.has_method("export_state"):
		payload["plant_growth"] = growth_mgr.call("export_state")

	var rand_evt_mgr: Variant = extra.get("random_event_manager", null)
	if rand_evt_mgr != null and rand_evt_mgr.has_method("export_state"):
		payload["random_events"] = rand_evt_mgr.call("export_state")

	# 紧凑 JSON：体积更小、序列化更快（文件只在下次启动读取，无需缩进可读性）
	var json_text: String = JSON.stringify(payload)
	var file := FileAccess.open(target_path, FileAccess.WRITE)
	if file == null:
		push_error("[SaveManager] Failed to write save file %s (err=%d)" % [target_path, FileAccess.get_open_error()])
		return false

	file.store_string(json_text)
	file.close()
	# payload 每次均由缓存深拷贝而来且写入后不再修改，直接作为新缓存可省一次全量深拷贝
	_cached_payload = payload

	print("[SaveManager] Saved v%d (%s): %d cells, R=%d, %d codex -> %s" % [
		SAVE_VERSION,
		active_mode,
		cells_snapshot.size(),
		int(session_snapshot["unlocked_radius"]),
		unlocked_ids.size(),
		target_path,
	])
	game_saved.emit(target_path, cells_snapshot.size(), unlocked_ids.size())
	return true


func load_game(
	grid_manager: GridManager,
	reaction_engine: ReactionEngine,
	path: String = "",
	atmosphere_manager: AtmosphereManager = null,
	extra_managers: Dictionary = {}
) -> bool:
	if grid_manager == null or reaction_engine == null:
		return false
	var target_path: String = _resolve_path(path)
	if not FileAccess.file_exists(target_path):
		print("[SaveManager] No existing save found at %s (fresh terrarium)." % target_path)
		return false

	var file := FileAccess.open(target_path, FileAccess.READ)
	if file == null:
		push_error("[SaveManager] Failed to open save file %s (err=%d)" % [target_path, FileAccess.get_open_error()])
		return false

	var raw_text: String = file.get_as_text()
	file.close()

	var json := JSON.new()
	var parse_err: Error = json.parse(raw_text)
	if parse_err != OK or not (json.data is Dictionary):
		push_warning("[SaveManager] Corrupted save JSON at %s; starting fresh." % target_path)
		return false

	var raw_dict: Dictionary = json.data as Dictionary
	var src_ver: int = int(raw_dict.get("save_version", raw_dict.get("version", 1)))
	var data: Dictionary = migrate_save_payload(raw_dict)
	_cached_payload = data.duplicate(true)

	reaction_engine.clear_pending_queue()

	var unlocked_val: Variant = data.get("unlocked_codex_ids", [])
	if unlocked_val is Array:
		reaction_engine.set_unlocked_ids(unlocked_val as Array)

	# 恢复外围 progression / roguelite 管理器（若调用方传入）
	var eco_mgr: Variant = extra_managers.get("economy_manager", null)
	if eco_mgr != null and eco_mgr.has_method("import_state") and data.get("economy") is Dictionary:
		eco_mgr.call("import_state", data["economy"])

	var shelf_mgr: Variant = extra_managers.get("shelf_manager", null)
	if shelf_mgr != null and shelf_mgr.has_method("import_state") and data.get("shelf_slots") is Array:
		shelf_mgr.call("import_state", data["shelf_slots"])

	var order_mgr: Variant = extra_managers.get("order_manager", null)
	if order_mgr != null and order_mgr.has_method("set_completed_ids") and data.get("completed_orders") is Array:
		order_mgr.call("set_completed_ids", data["completed_orders"])

	# 选择并恢复当前活跃会话（sandbox 或 explore）
	var active_mode: String = str(data.get("active_mode", "sandbox"))
	var session_key: String = "explore_session" if active_mode == "explore" else "sandbox_session"
	var session: Dictionary = data.get(session_key, {}) as Dictionary

	var target_bottle: String = _normalize_bottle_id(str(session.get("bottle_id", DEFAULT_BOTTLE_ID)))
	var target_radius: int = clampi(int(session.get("unlocked_radius", 2)), 2, HexMath.MAX_SURFACE_RADIUS)
	var target_layers: Array[int] = _normalize_layers(session.get("unlocked_layers", [0]))

	if target_bottle == DEFAULT_BOTTLE_ID:
		if not grid_manager.use_expansion_mode or grid_manager.current_bottle_id != DEFAULT_BOTTLE_ID:
			grid_manager.generate_expansion_grid(HexMath.MAX_SURFACE_RADIUS, target_radius, false)
	else:
		grid_manager.load_bottle_layout(target_bottle)

	var exp_mgr: Variant = extra_managers.get("expansion_manager", null)
	if exp_mgr != null and exp_mgr.has_method("restore_state"):
		exp_mgr.call("restore_state", target_radius, target_layers)
	else:
		grid_manager.restore_expansion_state(target_radius, target_layers)

	if active_mode == "explore":
		var vit_mgr: Variant = extra_managers.get("vitality_manager", null)
		if vit_mgr != null and vit_mgr.has_method("import_state") and session.get("vitality") is Dictionary:
			vit_mgr.call("import_state", session["vitality"])
		var draft_mgr: Variant = extra_managers.get("draft_manager", null)
		if draft_mgr != null and draft_mgr.has_method("import_state") and session.get("draft") is Dictionary:
			draft_mgr.call("import_state", session["draft"])

	var gacha_load: Variant = extra_managers.get("gacha_draft_system", null)
	if gacha_load != null and gacha_load.has_method("import_state") and data.get("gacha") is Dictionary and not (data["gacha"] as Dictionary).is_empty():
		gacha_load.call("import_state", data["gacha"])

	var restored_cells: int = 0
	var cells_val: Variant = session.get("cells", data.get("cells", []))
	if cells_val is Array:
		restored_cells = grid_manager.import_grid_state(cells_val as Array)

	var growth_load: Variant = extra_managers.get("plant_growth_system", null)
	if growth_load != null and growth_load.has_method("import_state") and data.get("plant_growth") is Dictionary:
		growth_load.call("import_state", data["plant_growth"])

	var rand_evt_load: Variant = extra_managers.get("random_event_manager", null)
	if rand_evt_load != null and rand_evt_load.has_method("import_state") and data.get("random_events") is Dictionary:
		rand_evt_load.call("import_state", data["random_events"])

	if atmosphere_manager != null and data.has("atmosphere_mood"):
		atmosphere_manager.set_mood(int(data.get("atmosphere_mood", 0)), true)

	var unlocked_count: int = reaction_engine.get_unlocked_count()
	print("[SaveManager] Loaded save (src v%d -> v%d, mode=%s): %d cells, R=%d, %d codex." % [
		src_ver,
		SAVE_VERSION,
		active_mode,
		restored_cells,
		target_radius,
		unlocked_count,
	])
	game_loaded.emit(restored_cells, unlocked_count)
	return true


func delete_save(path: String = "") -> bool:
	var target_path: String = _resolve_path(path)
	_cached_payload.clear()
	if not FileAccess.file_exists(target_path):
		return false
	var err: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(target_path))
	return err == OK


## 在已加载的 Save v3 双槽位（explore_session / sandbox_session）之间无损切换，不覆盖另一模式进度
func apply_session_from_cache(
	target_mode: String,
	grid_manager: GridManager,
	expansion_manager: ExpansionManager,
	vitality_manager: VitalityManager = null,
	draft_manager: DraftManager = null
) -> bool:
	if grid_manager == null:
		return false
	var mode_clean: String = "explore" if target_mode == "explore" else "sandbox"
	if _cached_payload.is_empty():
		_cached_payload = _make_empty_v3_payload()

	var sess_key: String = "explore_session" if mode_clean == "explore" else "sandbox_session"
	var session: Dictionary = _cached_payload.get(sess_key, {}) as Dictionary
	var target_bottle: String = _normalize_bottle_id(str(session.get("bottle_id", DEFAULT_BOTTLE_ID)))
	var target_radius: int = clampi(int(session.get("unlocked_radius", 2)), 2, HexMath.MAX_SURFACE_RADIUS)
	var target_layers: Array[int] = _normalize_layers(session.get("unlocked_layers", [0]))

	if target_bottle == DEFAULT_BOTTLE_ID:
		if not grid_manager.use_expansion_mode or grid_manager.current_bottle_id != DEFAULT_BOTTLE_ID:
			grid_manager.generate_expansion_grid(HexMath.MAX_SURFACE_RADIUS, target_radius, false)
	else:
		grid_manager.load_bottle_layout(target_bottle)

	if expansion_manager != null:
		expansion_manager.restore_state(target_radius, target_layers)
	else:
		grid_manager.restore_expansion_state(target_radius, target_layers)

	if mode_clean == "explore":
		if vitality_manager != null:
			if session.has("vitality") and session["vitality"] is Dictionary:
				vitality_manager.import_state(session["vitality"] as Dictionary)
			else:
				vitality_manager.reset_run()
		if draft_manager != null:
			if session.has("draft") and session["draft"] is Dictionary:
				draft_manager.import_state(session["draft"] as Dictionary)
			else:
				draft_manager.reset_starting_hand()
			draft_manager.set_game_mode(DraftManager.GameMode.EXPLORE)
	else:
		if draft_manager != null:
			draft_manager.set_game_mode(DraftManager.GameMode.SANDBOX)

	var cells_val: Variant = session.get("cells", [])
	if cells_val is Array:
		grid_manager.import_grid_state(cells_val as Array)
	else:
		grid_manager.clear_all(false, false, false, true)
	return true

