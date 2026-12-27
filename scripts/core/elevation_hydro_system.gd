class_name ElevationHydroSystem
extends Node

## v2.0 立体地形改造与动态瀑布系统
## - 在已有 soil / rock 上再次放置同类元素可抬升海拔（0..3）
## - 当 water / forest_lake 高于相邻地表格（delta_h >= 1）时，自动在共享悬崖边生成动态瀑布特效
## - 瀑布下方的相邻格子持续保持 moisture = 100%

signal waterfalls_updated(count: int)
signal waterfall_created(from_key: Vector3i, to_key: Vector3i)

const TERRAIN_STACK_ITEMS: Array[String] = ["soil", "rock"]
const WATER_SOURCE_ITEMS: Array[String] = ["water", "forest_lake"]

const WATERFALL_SHADER_PATH: String = "res://assets/materials/waterfall_flow.gdshader"

@export var grid_manager: GridManager
@export var feedback_manager: FeedbackManager

var _waterfall_container: Node3D = null
var _waterfall_nodes: Dictionary = {} # String key -> Node3D
var _active_waterfalls: Array[Dictionary] = []
var _waterfall_mat: Material = null
var _foam_mat: StandardMaterial3D = null
var _shared_foam_cluster_mesh: ArrayMesh = null
var _night_factor: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	_waterfall_container = Node3D.new()
	_waterfall_container.name = "WaterfallVFX"
	if grid_manager != null:
		grid_manager.add_child.call_deferred(_waterfall_container)
		grid_manager.item_placed_3d.connect(_on_grid_changed_3d)
		grid_manager.item_transformed_3d.connect(_on_grid_changed_3d)
		grid_manager.item_cleared_3d.connect(_on_grid_cleared_3d)
		grid_manager.tile_elevation_changed.connect(_on_elevation_changed)
		grid_manager.grid_state_restored.connect(recompute_waterfalls)
	else:
		add_child(_waterfall_container)

	if ResourceLoader.exists(WATERFALL_SHADER_PATH):
		var sh: Resource = ResourceLoader.load(WATERFALL_SHADER_PATH)
		if sh is Shader:
			var sm := ShaderMaterial.new()
			sm.shader = sh as Shader
			_waterfall_mat = sm
	if _waterfall_mat == null:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color(0.42, 0.84, 0.96, 0.82)
		fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fallback.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fallback.cull_mode = BaseMaterial3D.CULL_DISABLED
		_waterfall_mat = fallback

	_foam_mat = StandardMaterial3D.new()
	_foam_mat.albedo_color = Color(0.95, 0.99, 1.0, 0.88)
	_foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_foam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_foam_cluster_mesh = _create_foam_cluster_mesh()
	set_atmosphere_night_factor(_night_factor)


## 供 AtmosphereManager 同步瀑布水流与底部水花的昼夜月光亮度（夜晚化作幽蓝水波）
func set_atmosphere_night_factor(night_factor: float) -> void:
	_night_factor = clampf(night_factor, 0.0, 1.0)
	if _waterfall_mat is ShaderMaterial:
		(_waterfall_mat as ShaderMaterial).set_shader_parameter("night_dim", _night_factor)
	if _foam_mat != null:
		_foam_mat.albedo_color = Color(0.95, 0.99, 1.0, 0.88).lerp(Color(0.32, 0.45, 0.70, 0.74), _night_factor)


func _process(delta: float) -> void:
	if _active_waterfalls.is_empty():
		return
	_time += delta
	for wf: Dictionary in _active_waterfalls:
		var node: Node3D = wf["node"] as Node3D
		if not is_instance_valid(node):
			continue
		var foam: MeshInstance3D = wf.get("foam") as MeshInstance3D
		if foam != null and is_instance_valid(foam):
			var p: float = 0.9 + 0.16 * sin(_time * 6.5 + float(wf["phase"]))
			foam.scale = Vector3(p, 0.42 * p, p)
		var stream: MeshInstance3D = wf.get("stream") as MeshInstance3D
		if stream != null and is_instance_valid(stream):
			var sx: float = 0.94 + 0.08 * sin(_time * 9.0 + float(wf["phase"]))
			stream.scale.x = sx


## 若当前放置操作是对已有 soil / rock 再次放置同类，则抬升海拔一层（最高 3）
func try_raise_terrain_if_same(key: Vector3i, item_id: String) -> bool:
	if grid_manager == null or key.x != GridManager.LAYER_SURFACE:
		return false
	if not TERRAIN_STACK_ITEMS.has(item_id):
		return false
	if grid_manager.is_cell_locked_obstacle_3d(key) or not grid_manager.is_cell_unlocked_3d(key):
		return false
	if grid_manager.get_item_id_3d(key) != item_id:
		return false
	var cur_e: int = grid_manager.get_elevation_3d(key)
	if cur_e >= GridManager.MAX_ELEVATION:
		return false
	var raised: bool = grid_manager.set_elevation_3d(key, cur_e + 1, true)
	if raised and feedback_manager != null:
		feedback_manager.play_sfx("place")
		feedback_manager.trigger_haptic(18)
	return raised


## 两段式挖除/清除统一入口（Phase 1 清除模式与 Phase 3 小铲子共用）：
## - 有物件时先清空物件并保留当前山坡高度
## - 空山坡再点则降低 1 层海拔 (3 -> 2 -> 1 -> 0)
func try_dig_or_clear_3d(key: Vector3i, animate: bool = true) -> String:
	if grid_manager == null or not grid_manager.has_cell_3d(key) or not grid_manager.is_cell_unlocked_3d(key):
		return "noop"
	if grid_manager.is_cell_locked_obstacle_3d(key):
		return "locked"
	if not grid_manager.get_item_id_3d(key).is_empty():
		if grid_manager.clear_item_3d(key, animate, true, true):
			return "cleared_item"
		return "noop"
	if key.x == GridManager.LAYER_SURFACE and grid_manager.get_elevation_3d(key) > 0:
		if grid_manager.lower_elevation_3d(key, animate):
			return "lowered_elevation"
	return "noop"


func get_waterfall_count() -> int:
	return _active_waterfalls.size()


func has_waterfall() -> bool:
	return not _active_waterfalls.is_empty()


func get_max_elevation() -> int:
	if grid_manager == null:
		return 0
	var max_e: int = 0
	for c: Vector2i in grid_manager.get_layer_coords(GridManager.LAYER_SURFACE):
		max_e = maxi(max_e, grid_manager.get_elevation_3d(HexMath.axial_to_3d(0, c)))
	return max_e


func is_hydrated_by_waterfall(key: Vector3i) -> bool:
	for wf: Dictionary in _active_waterfalls:
		if wf["to_key"] == key:
			return true
	return false


func recompute_waterfalls() -> void:
	if grid_manager == null:
		return
	var prev_keys: Dictionary = _waterfall_nodes.duplicate()
	var next_list: Array[Dictionary] = []
	var seen_keys: Dictionary = {}

	for coord: Vector2i in grid_manager.get_layer_coords(GridManager.LAYER_SURFACE):
		var k := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, coord)
		if not grid_manager.is_cell_unlocked_3d(k):
			continue
		var item_id: String = grid_manager.get_item_id_3d(k)
		if not WATER_SOURCE_ITEMS.has(item_id):
			continue
		var e_src: int = grid_manager.get_elevation_3d(k)
		if e_src <= 0:
			continue

		for nb: Vector2i in HexMath.get_neighbors(coord, grid_manager.grid_radius):
			var nk := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, nb)
			if not grid_manager.has_cell_3d(nk) or not grid_manager.is_cell_unlocked_3d(nk):
				continue
			var e_dst: int = grid_manager.get_elevation_3d(nk)
			if e_src > e_dst:
				var edge_key: String = "%d,%d->%d,%d" % [coord.x, coord.y, nb.x, nb.y]
				seen_keys[edge_key] = true
				# 瀑布下游持续润湿 100%
				grid_manager.set_moisture_3d(nk, 100.0)

				if prev_keys.has(edge_key) and is_instance_valid(prev_keys[edge_key]):
					var existing_node: Node3D = prev_keys[edge_key] as Node3D
					next_list.append({
						"edge_key": edge_key,
						"from_key": k,
						"to_key": nk,
						"node": existing_node,
						"stream": existing_node.get_node_or_null("Stream"),
						"foam": existing_node.get_node_or_null("Foam"),
						"phase": float(next_list.size()) * 1.1,
					})
				else:
					var wf_dict: Dictionary = _spawn_waterfall_mesh(edge_key, k, nk, e_src, e_dst, float(next_list.size()) * 1.1)
					next_list.append(wf_dict)
					_waterfall_nodes[edge_key] = wf_dict["node"]
					waterfall_created.emit(k, nk)

	# 销毁已不再成立的旧瀑布
	for old_key_var: Variant in prev_keys.keys():
		var ok_str: String = str(old_key_var)
		if not seen_keys.has(ok_str):
			var old_n: Variant = prev_keys[ok_str]
			if old_n is Node and is_instance_valid(old_n):
				(old_n as Node).queue_free()
			_waterfall_nodes.erase(ok_str)

	_active_waterfalls = next_list
	waterfalls_updated.emit(_active_waterfalls.size())


func _spawn_waterfall_mesh(edge_key: String, from_key: Vector3i, to_key: Vector3i, e_src: int, e_dst: int, phase: float) -> Dictionary:
	var p_from: Vector3 = HexMath.axial_to_world(HexMath.key_to_2d(from_key), grid_manager.hex_radius)
	var p_to: Vector3 = HexMath.axial_to_world(HexMath.key_to_2d(to_key), grid_manager.hex_radius)
	var top_y: float = float(e_src) * GridManager.ELEVATION_STEP_Y + 0.02
	var bot_y: float = float(e_dst) * GridManager.ELEVATION_STEP_Y + 0.02
	var drop_h: float = maxf(0.25, top_y - bot_y)

	var mid_xz: Vector3 = (p_from + p_to) * 0.5
	var dir_xz: Vector3 = (p_to - p_from).normalized()

	var wf_root := Node3D.new()
	wf_root.name = "WF_%s" % edge_key.replace(",", "_").replace("->", "_to_")
	wf_root.transform = Transform3D(Basis.looking_at(dir_xz, Vector3.UP), Vector3(mid_xz.x, (top_y + bot_y) * 0.5, mid_xz.z))
	if _waterfall_container != null and is_instance_valid(_waterfall_container):
		_waterfall_container.add_child(wf_root)

	# 弧形平滑弯曲瀑布丝带 Mesh（从高崖水面优雅抛物弧线跌入下方水池）
	var ribbon_mesh: ArrayMesh = _create_curved_waterfall_ribbon(0.68, drop_h, 0.28)
	var stream_inst := MeshInstance3D.new()
	stream_inst.name = "Stream"
	stream_inst.mesh = ribbon_mesh
	stream_inst.material_override = _waterfall_mat
	stream_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wf_root.add_child(stream_inst)

	# 底部蓬松激荡白沫簇（3 团合并为单一共享 ArrayMesh，每条瀑布省 2 次 Draw Call）
	var foam_inst := MeshInstance3D.new()
	foam_inst.name = "Foam"
	foam_inst.mesh = _shared_foam_cluster_mesh
	foam_inst.position = Vector3(0.0, -drop_h * 0.46, -0.22)
	foam_inst.scale = Vector3(1.18, 0.42, 0.95)
	foam_inst.material_override = _foam_mat
	foam_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wf_root.add_child(foam_inst)

	return {
		"edge_key": edge_key,
		"from_key": from_key,
		"to_key": to_key,
		"node": wf_root,
		"stream": stream_inst,
		"foam": foam_inst,
		"phase": phase,
	}


func _create_foam_cluster_mesh() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 0.30
	sphere.height = 0.24
	sphere.radial_segments = 10
	sphere.rings = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(sphere, 0, Transform3D.IDENTITY)
	st.append_from(sphere, 0, Transform3D(Basis.from_scale(Vector3(0.61, 0.81, 0.76)), Vector3(-0.20, -0.05, 0.04)))
	st.append_from(sphere, 0, Transform3D(Basis.from_scale(Vector3(0.61, 0.81, 0.76)), Vector3(0.20, -0.05, 0.04)))
	return st.commit()


func _create_curved_waterfall_ribbon(width: float, drop_h: float, forward_arc: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = 8
	var half_w: float = width * 0.5
	var top_y: float = drop_h * 0.5

	for r: int in range(rows):
		var t0: float = float(r) / float(rows)
		var t1: float = float(r + 1) / float(rows)
		# 抛物线外倾弧度：顶部向悬崖外优雅溢流（-Z 指向下方邻格），下部垂直落入水花
		var z0: float = 0.10 - sin(t0 * PI * 0.5) * forward_arc
		var z1: float = 0.10 - sin(t1 * PI * 0.5) * forward_arc
		var y0: float = top_y - (t0 * t0 * 0.65 + t0 * 0.35) * drop_h
		var y1: float = top_y - (t1 * t1 * 0.65 + t1 * 0.35) * drop_h
		var w0: float = half_w * (0.92 + 0.16 * t0)
		var w1: float = half_w * (0.92 + 0.16 * t1)

		var v00 := Vector3(-w0, y0, z0)
		var v10 := Vector3(w0, y0, z0)
		var v01 := Vector3(-w1, y1, z1)
		var v11 := Vector3(w1, y1, z1)

		st.set_normal(Vector3(0.0, 0.2, -1.0).normalized())
		st.set_uv(Vector2(0.0, t0))
		st.add_vertex(v00)
		st.set_uv(Vector2(1.0, t0))
		st.add_vertex(v10)
		st.set_uv(Vector2(1.0, t1))
		st.add_vertex(v11)

		st.set_uv(Vector2(0.0, t0))
		st.add_vertex(v00)
		st.set_uv(Vector2(1.0, t1))
		st.add_vertex(v11)
		st.set_uv(Vector2(0.0, t1))
		st.add_vertex(v01)

	return st.commit()


func _on_grid_changed_3d(key: Vector3i, a: String, b: String) -> void:
	# 只有水源类物件被放置 / 替换掉时才影响瀑布，避免每次放普通物件全地表层重扫
	if key.x == GridManager.LAYER_SURFACE and (WATER_SOURCE_ITEMS.has(a) or WATER_SOURCE_ITEMS.has(b)):
		recompute_waterfalls()


func _on_grid_cleared_3d(key: Vector3i, removed: String) -> void:
	if key.x == GridManager.LAYER_SURFACE and WATER_SOURCE_ITEMS.has(removed):
		recompute_waterfalls()


func _on_elevation_changed(key: Vector3i, _new_e: int, _old_e: int) -> void:
	if key.x == GridManager.LAYER_SURFACE:
		recompute_waterfalls()
