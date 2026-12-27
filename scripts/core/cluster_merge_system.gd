class_name ClusterMergeSystem
extends Node

## v2.0 三格合体奇观系统（BFS 连通检测）
## - 3+ 相邻且同海拔的 water -> 合体为带小木拱桥的 forest_lake（林间大湖）
## - 3+ 相邻的 pine -> 合体为发光的 spirit_treehouse（精灵树屋）
## - 当成员被铲除/替换导致连通块 < 3 时，优雅还原剩余成员

signal cluster_merged(result_id: String, center_key: Vector3i, reaction_id: String)
signal cluster_broken(result_id: String, center_key: Vector3i)

@export var grid_manager: GridManager
@export var reaction_engine: ReactionEngine
@export var feedback_manager: FeedbackManager
@export var plant_growth_system: PlantGrowthSystem

var _is_busy: bool = false
var _next_cluster_seq: int = 1
## cluster_id (String) -> { "result_id": String, "base_id": String, "center_key": Vector3i, "members": Array[Vector3i] }
var _clusters: Dictionary = {}


func _ready() -> void:
	if grid_manager != null:
		grid_manager.item_placed_3d.connect(_on_cell_changed)
		grid_manager.item_cleared_3d.connect(_on_cell_cleared)
		grid_manager.tile_elevation_changed.connect(_on_elevation_changed)
		grid_manager.grid_state_restored.connect(rebuild_clusters_from_grid)
	if plant_growth_system != null:
		plant_growth_system.plant_matured.connect(_on_plant_matured)


func _on_plant_matured(key: Vector3i, _item_id: String) -> void:
	if _is_busy or key.x != GridManager.LAYER_SURFACE:
		return
	evaluate_clusters()


func _is_cluster_member_ready(key: Vector3i, base_id: String) -> bool:
	if plant_growth_system == null or not plant_growth_system.is_plant_item(base_id):
		return true
	return plant_growth_system.get_stage(key) >= PlantGrowthSystem.STAGE_MATURE


func reset_clusters() -> void:
	_clusters.clear()


## 读档后根据格子上的 cluster_id 与奇观物品重建运行期合体索引，确保拆除仍可优雅还原
func rebuild_clusters_from_grid() -> void:
	_clusters.clear()
	if grid_manager == null:
		return
	var by_cid: Dictionary = {}
	for coord: Vector2i in grid_manager.get_layer_coords(GridManager.LAYER_SURFACE):
		var k := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, coord)
		var cid_var: Variant = grid_manager.get_cluster_id_3d(k)
		if cid_var == null:
			continue
		var cid: String = str(cid_var)
		if cid.is_empty():
			continue
		if not by_cid.has(cid):
			by_cid[cid] = []
		(by_cid[cid] as Array).append(k)

	for cid_var: Variant in by_cid.keys():
		var cid: String = str(cid_var)
		var members: Array = by_cid[cid] as Array
		var center_key := Vector3i(0, 999, 999)
		var result_id: String = ""
		var base_id: String = ""
		for mk_var: Variant in members:
			var mk: Vector3i = mk_var as Vector3i
			var it: String = grid_manager.get_item_id_3d(mk)
			if it == "forest_lake":
				center_key = mk
				result_id = "forest_lake"
				base_id = "water"
				break
			elif it == "spirit_treehouse":
				center_key = mk
				result_id = "spirit_treehouse"
				base_id = "pine"
				break
		if not result_id.is_empty():
			_clusters[cid] = {
				"result_id": result_id,
				"base_id": base_id,
				"center_key": center_key,
				"members": members,
			}


func has_cluster(result_id: String) -> bool:
	if grid_manager != null and grid_manager.count_item_everywhere(result_id) > 0:
		return true
	for info_var: Variant in _clusters.values():
		var info: Dictionary = info_var as Dictionary
		if str(info.get("result_id", "")) == result_id:
			return true
	return false


func get_cluster_count() -> int:
	return _clusters.size()


func _on_cell_changed(key: Vector3i, _item_id: String, _replaced: String) -> void:
	if _is_busy or key.x != GridManager.LAYER_SURFACE:
		return
	evaluate_clusters()


func _on_cell_cleared(key: Vector3i, _removed: String) -> void:
	if _is_busy or key.x != GridManager.LAYER_SURFACE:
		return
	_check_and_break_clusters_at(key)
	evaluate_clusters()


func _on_elevation_changed(key: Vector3i, _new_e: int, _old_e: int) -> void:
	if _is_busy or key.x != GridManager.LAYER_SURFACE:
		return
	evaluate_clusters()


func evaluate_clusters() -> void:
	if _is_busy or grid_manager == null:
		return
	_is_busy = true

	# 1. 先检查旧合体块是否因海拔变化/拆除而失效
	var to_break: Array[String] = []
	for cid_var: Variant in _clusters.keys():
		var cid: String = str(cid_var)
		var info: Dictionary = _clusters[cid] as Dictionary
		var members: Array = info["members"] as Array
		var base_id: String = str(info["base_id"])
		var result_id: String = str(info["result_id"])
		var center_key: Vector3i = info["center_key"] as Vector3i
		var same_elev: bool = (base_id == "water")

		var intact_count: int = 0
		var center_elev: int = grid_manager.get_elevation_3d(center_key)
		for mk_var: Variant in members:
			var mk: Vector3i = mk_var as Vector3i
			var cur_item: String = grid_manager.get_item_id_3d(mk)
			if cur_item == base_id or cur_item == result_id:
				if not same_elev or grid_manager.get_elevation_3d(mk) == center_elev:
					intact_count += 1
		if intact_count < 3 or grid_manager.get_item_id_3d(center_key) != result_id:
			to_break.append(cid)

	for cid: String in to_break:
		_break_cluster(cid)

	# 2. BFS 扫描可合体的新奇观
	_try_merge_type("water", "forest_lake", true, "rx_cluster_lake", "ripple_expand", "water_chime")
	_try_merge_type("pine", "spirit_treehouse", false, "rx_cluster_treehouse", "leaf_magic_swirl", "wood_bell")

	_is_busy = false


func _check_and_break_clusters_at(key: Vector3i) -> void:
	var cid_var: Variant = grid_manager.get_cluster_id_3d(key)
	if cid_var != null and _clusters.has(str(cid_var)):
		_break_cluster(str(cid_var))


func _break_cluster(cid: String) -> void:
	if not _clusters.has(cid):
		return
	var info: Dictionary = _clusters[cid] as Dictionary
	var center_key: Vector3i = info["center_key"] as Vector3i
	var base_id: String = str(info["base_id"])
	var result_id: String = str(info["result_id"])
	var members: Array = info["members"] as Array

	for mk_var: Variant in members:
		var mk: Vector3i = mk_var as Vector3i
		if grid_manager.get_cluster_id_3d(mk) == cid:
			grid_manager.set_cluster_id_3d(mk, null)
	if grid_manager.get_item_id_3d(center_key) == result_id:
		grid_manager.transform_item_3d(center_key, base_id, true)

	_clusters.erase(cid)
	cluster_broken.emit(result_id, center_key)


func _try_merge_type(
	base_id: String,
	result_id: String,
	same_elev_only: bool,
	rx_id: String,
	vfx_type: String,
	sfx_name: String
) -> void:
	var visited: Dictionary = {}
	for coord: Vector2i in grid_manager.get_layer_coords(GridManager.LAYER_SURFACE):
		var start_key := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, coord)
		if visited.has(start_key):
			continue
		if not grid_manager.is_cell_unlocked_3d(start_key):
			continue
		if grid_manager.get_item_id_3d(start_key) != base_id:
			continue
		if not _is_cluster_member_ready(start_key, base_id):
			continue
		if grid_manager.get_cluster_id_3d(start_key) != null:
			continue

		var start_elev: int = grid_manager.get_elevation_3d(start_key)
		var component: Array[Vector3i] = []
		var queue: Array[Vector3i] = [start_key]
		visited[start_key] = true

		while not queue.is_empty():
			var cur: Vector3i = queue.pop_front() as Vector3i
			component.append(cur)
			for nb: Vector2i in HexMath.get_neighbors(HexMath.key_to_2d(cur), grid_manager.grid_radius):
				var nk := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, nb)
				if visited.has(nk) or not grid_manager.has_cell_3d(nk):
					continue
				if not grid_manager.is_cell_unlocked_3d(nk):
					continue
				if grid_manager.get_item_id_3d(nk) != base_id:
					continue
				if not _is_cluster_member_ready(nk, base_id):
					continue
				if grid_manager.get_cluster_id_3d(nk) != null:
					continue
				if same_elev_only and grid_manager.get_elevation_3d(nk) != start_elev:
					continue
				visited[nk] = true
				queue.append(nk)

		if component.size() >= 3:
			var center_key: Vector3i = _pick_center_member(component)
			var cid: String = "cluster_%s_%d" % [result_id, _next_cluster_seq]
			_next_cluster_seq += 1

			for mk: Vector3i in component:
				grid_manager.set_cluster_id_3d(mk, cid)

			grid_manager.transform_item_3d(center_key, result_id, true)
			_clusters[cid] = {
				"result_id": result_id,
				"base_id": base_id,
				"center_key": center_key,
				"members": component,
			}

			if feedback_manager != null:
				feedback_manager.play_sfx(sfx_name)
				feedback_manager.play_reaction_vfx(grid_manager.get_tile_world_top_3d(center_key), vfx_type, grid_manager)
			if reaction_engine != null:
				reaction_engine.mark_codex_unlocked(rx_id)

			print("[ClusterMergeSystem] Merged %d x '%s' -> '%s' at L%d(%d, %d)" % [
				component.size(), base_id, result_id, center_key.x, center_key.y, center_key.z
			])
			cluster_merged.emit(result_id, center_key, rx_id)


func _pick_center_member(component: Array[Vector3i]) -> Vector3i:
	var best: Vector3i = component[0]
	var best_score: int = -1
	for a: Vector3i in component:
		var score: int = 0
		var a2: Vector2i = HexMath.key_to_2d(a)
		for b: Vector3i in component:
			if a != b and HexMath.hex_distance(a2, HexMath.key_to_2d(b)) == 1:
				score += 1
		if score > best_score:
			best_score = score
			best = a
	return best
