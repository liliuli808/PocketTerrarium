class_name RaycastSelector
extends Node3D

## v3.0 三维层级精准格子射线拾取器：
## - 支持当前聚焦层 (layer ∈ {-1, 0, 1}) 的 Vector3i(layer, q, r) 拾取，兼容 2D Vector2i 信号
## - 严格双指防误触：多指缩放/平移或鼠标右键平移期间自动取消轻点选中
## - 提供公开 raycast_tile_at_screen_pos() 供 Phase 3 喷壶/剪刀/镊子连续涂抹复用

signal tile_selected(coord: Vector2i)
signal tile_selected_3d(key: Vector3i)
signal selection_cleared()

@export var camera: Camera3D
@export var grid_manager: GridManager
@export var jar_camera_rig: JarCameraRig
@export var interaction_enabled: bool = true
@export var ray_length: float = 120.0
@export var drag_threshold_px: float = 12.0
@export var highlight_color: Color = Color(1.0, 0.94, 0.72, 0.85)
@export var highlight_elevation: float = 0.022

var selected_key: Vector3i = Vector3i(0, 999, 999)
var selected_coord: Vector2i = Vector2i(999, 999)
var has_selection: bool = false

var _active_touches: Dictionary = {}
var _active_finger: int = -1
var _tap_cancelled: bool = false
var _total_drag_distance: float = 0.0
var _highlight_ring: MeshInstance3D = null
var _highlight_mat: StandardMaterial3D = null
var _highlight_outer_radius: float = 0.0
var _pulse_time: float = 0.0
var _pop_tween: Tween = null
var _fade_tween: Tween = null
var _ui_blockers: Array[Control] = []


func _ready() -> void:
	_build_highlight_ring()
	if grid_manager != null and not grid_manager.grid_generated.is_connected(_on_grid_generated):
		grid_manager.grid_generated.connect(_on_grid_generated)


func _on_grid_generated(_tile_count: int) -> void:
	rebuild_highlight_ring()


func get_highlight_outer_radius() -> float:
	return _highlight_outer_radius


func rebuild_highlight_ring() -> void:
	if _highlight_ring != null and is_instance_valid(_highlight_ring):
		_highlight_ring.mesh = _create_highlight_ring_mesh()


func _process(delta: float) -> void:
	if has_selection and _highlight_ring != null and _highlight_ring.visible:
		_pulse_time += delta
		if _highlight_mat != null and (_fade_tween == null or not _fade_tween.is_valid()):
			var alpha_wave: float = 0.62 + 0.18 * sin(_pulse_time * 3.8)
			_highlight_mat.albedo_color = Color(
				highlight_color.r,
				highlight_color.g,
				highlight_color.b,
				alpha_wave
			)


func _unhandled_input(event: InputEvent) -> void:
	if not interaction_enabled:
		_active_finger = -1
		_active_touches.clear()
		return

	# 屏蔽鼠标右键/中键平移触发选格
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				_tap_cancelled = true
				_active_finger = -1
			return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _is_point_blocked_by_ui(touch.position):
				return
			_active_touches[touch.index] = touch.position
			if _active_touches.size() == 1:
				_active_finger = touch.index
				_total_drag_distance = 0.0
				_tap_cancelled = false
			else:
				# 第二根手指按下 -> 双指手势，立刻取消轻点
				_tap_cancelled = true
				_active_finger = -1
		else:
			_active_touches.erase(touch.index)
			if touch.index == _active_finger:
				_active_finger = -1
				var blocked_by_cam: bool = jar_camera_rig != null and jar_camera_rig.is_multi_touch_active()
				if not _tap_cancelled and not blocked_by_cam and _total_drag_distance < drag_threshold_px:
					_try_select_at_screen_pos(touch.position)
			if _active_touches.is_empty():
				_tap_cancelled = false

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _active_finger:
			_total_drag_distance += drag.relative.length()


## 公开屏幕坐标射线拾取接口（返回 {"hit": bool, "key": Vector3i, "coord": Vector2i, "world_pos": Vector3}）
func raycast_tile_at_screen_pos(screen_pos: Vector2) -> Dictionary:
	if camera == null:
		push_warning("[RaycastSelector] Camera reference is not assigned.")
		return {"hit": false}

	var ray_origin: Vector3 = camera.project_ray_origin(screen_pos)
	var ray_end: Vector3 = ray_origin + camera.project_ray_normal(screen_pos) * ray_length

	var query := PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_end,
		GridManager.HEX_COLLISION_LAYER
	)
	var result: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return {"hit": false}

	var collider: Object = result.get("collider")
	if collider != null and collider.has_meta("hex_key"):
		var key: Vector3i = collider.get_meta("hex_key") as Vector3i
		return {
			"hit": true,
			"key": key,
			"coord": HexMath.key_to_2d(key),
			"world_pos": result.get("position", Vector3.ZERO),
		}
	if collider != null and collider.has_meta("hex_coord"):
		var coord: Vector2i = collider.get_meta("hex_coord") as Vector2i
		var layer_id: int = int(collider.get_meta("hex_layer", GridManager.LAYER_SURFACE))
		return {
			"hit": true,
			"key": HexMath.axial_to_3d(layer_id, coord),
			"coord": coord,
			"world_pos": result.get("position", Vector3.ZERO),
		}
	return {"hit": false}


func _try_select_at_screen_pos(screen_pos: Vector2) -> void:
	var hit_info: Dictionary = raycast_tile_at_screen_pos(screen_pos)
	if not bool(hit_info.get("hit", false)):
		clear_selection()
		return
	var key: Vector3i = hit_info["key"] as Vector3i
	select_tile_3d(key)


func select_tile(coord: Vector2i) -> void:
	select_tile_3d(HexMath.axial_to_3d(GridManager.LAYER_SURFACE, coord))


func select_tile_3d(key: Vector3i) -> void:
	if grid_manager == null or not grid_manager.has_cell_3d(key) or not grid_manager.is_cell_unlocked_3d(key):
		return

	selected_key = key
	selected_coord = HexMath.key_to_2d(key)
	has_selection = true
	_pulse_time = 0.0

	var tile_top: Vector3 = grid_manager.get_tile_world_top_3d(key)
	_highlight_ring.global_position = tile_top + Vector3(0.0, highlight_elevation, 0.0)
	_highlight_ring.visible = true

	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if _highlight_mat != null:
		_highlight_mat.albedo_color = highlight_color

	# 轻柔 Q 弹反馈
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	_highlight_ring.scale = Vector3(0.86, 1.0, 0.86)
	_pop_tween = create_tween()
	_pop_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_tween.tween_property(_highlight_ring, "scale", Vector3.ONE, 0.22)

	print("[RaycastSelector] Selected hex key: L%d(%d, %d)" % [key.x, key.y, key.z])
	tile_selected_3d.emit(key)
	if key.x == GridManager.LAYER_SURFACE:
		tile_selected.emit(selected_coord)


## 落位/操作后轻柔淡出单格高亮环（配合隐藏网格原则，绝不长期残留在画面上）
func fade_out_highlight(duration: float = 0.30) -> void:
	if _highlight_ring == null or not _highlight_ring.visible:
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if duration <= 0.001:
		_highlight_ring.visible = false
		return
	var start_a: float = _highlight_mat.albedo_color.a if _highlight_mat != null else 0.85
	_fade_tween = create_tween()
	_fade_tween.tween_method(func(a: float) -> void:
		if _highlight_mat != null:
			_highlight_mat.albedo_color = Color(highlight_color.r, highlight_color.g, highlight_color.b, a)
	, start_a, 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fade_tween.tween_callback(func() -> void:
		if _highlight_ring != null:
			_highlight_ring.visible = false
	)


func clear_selection() -> void:
	if not has_selection:
		return
	has_selection = false
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if _highlight_ring != null:
		_highlight_ring.visible = false
	selection_cleared.emit()


func set_ui_blockers(controls: Array[Control]) -> void:
	_ui_blockers = controls


func _is_point_blocked_by_ui(screen_pos: Vector2) -> bool:
	for ctrl: Control in _ui_blockers:
		if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
			continue
		var local_pos: Vector2 = ctrl.get_global_transform_with_canvas().affine_inverse() * screen_pos
		if Rect2(Vector2.ZERO, ctrl.size).has_point(local_pos):
			return true
	return false


func _create_highlight_ring_mesh() -> ArrayMesh:
	var tile_outer_r: float = HexMath.HEX_RADIUS * 0.94
	if grid_manager != null:
		tile_outer_r = grid_manager.hex_radius * grid_manager.tile_gap_scale
	var outer_r: float = minf(HexMath.HEX_RADIUS * 0.99, tile_outer_r * 1.01)
	var inner_r: float = outer_r * 0.87
	_highlight_outer_radius = outer_r

	var outer_pts: PackedVector3Array = HexMath.get_hex_corners(outer_r, 0.0)
	var inner_pts: PackedVector3Array = HexMath.get_hex_corners(inner_r, 0.0)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(6):
		var next_i: int = (i + 1) % 6
		var o0: Vector3 = outer_pts[i]
		var o1: Vector3 = outer_pts[next_i]
		var i0: Vector3 = inner_pts[i]
		var i1: Vector3 = inner_pts[next_i]

		st.set_normal(Vector3.UP)
		st.add_vertex(o0)
		st.add_vertex(o1)
		st.add_vertex(i1)

		st.set_normal(Vector3.UP)
		st.add_vertex(o0)
		st.add_vertex(i1)
		st.add_vertex(i0)

	return st.commit()


func _build_highlight_ring() -> void:
	var ring_mesh: ArrayMesh = _create_highlight_ring_mesh()

	_highlight_mat = StandardMaterial3D.new()
	_highlight_mat.albedo_color = highlight_color
	_highlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_highlight_mat.no_depth_test = false

	_highlight_ring = MeshInstance3D.new()
	_highlight_ring.name = "SelectionHighlightRing"
	_highlight_ring.mesh = ring_mesh
	_highlight_ring.material_override = _highlight_mat
	_highlight_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_highlight_ring.visible = false
	add_child(_highlight_ring)
