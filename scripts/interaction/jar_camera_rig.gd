class_name JarCameraRig
extends Node3D

## v3.0 生态瓶全景相机摇臂：
## - 单指/左键水平拖动 360° 丝滑旋转 + 阻尼惯性 + 限幅俯仰角
## - 双指捏合缩放（PC 鼠标滚轮）+ 双指限幅平移（PC 右键/中键拖动）
## - 严格手势互斥：双指激活时自动中止单指旋转，并提供照料工具模式开关接口
## - 支持扩圈自适应焦距与三层视角电梯焦点平滑插值
## 节点结构：JarCameraRig (Yaw + Focus/Pan) -> PitchPivot (Pitch) -> Camera3D (Zoom Z)

signal first_drag_started()
signal orbit_drag_started()
signal zoom_changed(distance: float)

@export_group("Orbit Controls")
@export var yaw_sensitivity: float = 0.0065
@export var pitch_sensitivity: float = 0.0045
@export var min_pitch_deg: float = -68.0
@export var max_pitch_deg: float = -12.0
@export var initial_yaw_deg: float = 0.0
@export var initial_pitch_deg: float = -26.0
@export var drag_threshold_px: float = 12.0

@export_group("Zoom & Pan Controls")
@export var min_zoom_distance: float = 12.0
@export var max_zoom_distance: float = 48.0
@export var pinch_zoom_sensitivity: float = 0.032
@export var wheel_zoom_step: float = 2.0
@export var pan_sensitivity: float = 0.012
@export var max_pan_horizontal: float = 4.6
@export var max_pan_vertical: float = 3.6
@export var zoom_pan_smoothing: float = 12.0

@export_group("Inertia & Damping")
@export var inertia_damping: float = 6.5
@export var velocity_smoothing: float = 18.0
@export var max_angular_speed: float = 6.0

@onready var pitch_pivot: Node3D = $PitchPivot
@onready var camera: Camera3D = $PitchPivot/Camera3D

var _base_rig_position: Vector3 = Vector3.ZERO
var _yaw_rad: float = 0.0
var _pitch_rad: float = 0.0
var _yaw_velocity: float = 0.0
var _pitch_velocity: float = 0.0

var _current_distance: float = 21.8
var _target_distance: float = 21.8
var _current_pan_offset: Vector3 = Vector3.ZERO
var _target_pan_offset: Vector3 = Vector3.ZERO
var _layer_focus_y: float = 0.0
var _target_layer_focus_y: float = 0.0
var _pan_bound_scale: float = 1.0
var _aspect_dist_mult: float = 1.0
var _aspect_y_offset: float = 0.0
var _base_fov: float = 34.0
var _right_mouse_pan_enabled: bool = true
var _widget_compact_mode: bool = false

var _active_touches: Dictionary = {} # finger_index -> Vector2
var _active_finger: int = -1
var _total_drag_distance: float = 0.0
var _is_dragging: bool = false
var _is_multi_touch: bool = false
var _is_mouse_panning: bool = false
var _has_emitted_first_drag: bool = false
var _single_finger_orbit_enabled: bool = true
var _frame_drag_delta: Vector2 = Vector2.ZERO
var _prev_pinch_dist: float = 0.0
var _prev_pinch_mid: Vector2 = Vector2.ZERO
var _ui_blockers: Array[Control] = []
var _focus_tween: Tween = null


func set_ui_blockers(controls: Array[Control]) -> void:
	_ui_blockers = controls


func set_single_finger_orbit_enabled(enabled: bool) -> void:
	_single_finger_orbit_enabled = enabled
	if not enabled:
		_active_finger = -1
		_is_dragging = false
		_frame_drag_delta = Vector2.ZERO
		_yaw_velocity = 0.0
		_pitch_velocity = 0.0


## 桌面挂件模式可禁用右键平移（右键用于拖动无边框窗口 / 弹出快捷菜单），仍保留中键平移
func set_right_mouse_pan_enabled(enabled: bool) -> void:
	_right_mouse_pan_enabled = enabled
	if not enabled:
		_is_mouse_panning = false


## 桌面精简桌宠态构图：收起全屏 HUD 后让玻璃瓶在透明小窗中居中饱满展示
func set_widget_compact_mode(enabled: bool) -> void:
	if _widget_compact_mode == enabled:
		return
	_widget_compact_mode = enabled
	_update_viewport_framing()


func is_multi_touch_active() -> bool:
	return _is_multi_touch or _active_touches.size() >= 2 or _is_mouse_panning


func is_orbiting_or_panning() -> bool:
	return _is_dragging or _is_multi_touch or _is_mouse_panning


func get_camera_distance() -> float:
	return _current_distance


func get_target_distance() -> float:
	return _target_distance


func get_pan_offset() -> Vector3:
	return _current_pan_offset


## 扩圈时调整推荐视距并同比放宽可平移范围
func set_recommended_distance(dist: float, animate: bool = true) -> void:
	var clamped: float = clampf(dist, min_zoom_distance, max_zoom_distance)
	_target_distance = clamped
	_pan_bound_scale = clampf(clamped / 21.8, 1.0, 2.0)
	_target_pan_offset = _clamp_pan_offset(_target_pan_offset)
	if not animate:
		_current_distance = clamped
		_current_pan_offset = _target_pan_offset
		_apply_rig_transform()
	zoom_changed.emit(_target_distance)


## 三层视角电梯切换接口（供 Phase 4 LayerCameraSwitcher 调用）
func set_layer_focus_y(y_offset: float, pitch_deg: float = -999.0, animate: bool = true) -> void:
	_target_layer_focus_y = y_offset
	if _focus_tween != null and _focus_tween.is_valid():
		_focus_tween.kill()
	if not animate:
		_layer_focus_y = y_offset
		if pitch_deg > -900.0:
			_pitch_rad = clampf(deg_to_rad(pitch_deg), deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
		_apply_rig_transform()
		return
	_focus_tween = create_tween()
	_focus_tween.set_parallel(true)
	_focus_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_focus_tween.tween_property(self, "_layer_focus_y", y_offset, 0.45)
	if pitch_deg > -900.0:
		var target_p: float = clampf(deg_to_rad(pitch_deg), deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
		_focus_tween.tween_property(self, "_pitch_rad", target_p, 0.45)


func reset_pan(animate: bool = true) -> void:
	_target_pan_offset = Vector3.ZERO
	if not animate:
		_current_pan_offset = Vector3.ZERO
		_apply_rig_transform()


## 公开缩放/平移方法（方便自动化测试与外部控件调用）
func apply_zoom_delta(delta_dist: float, instant: bool = false) -> void:
	_target_distance = clampf(_target_distance + delta_dist, min_zoom_distance, max_zoom_distance)
	if instant:
		_current_distance = _target_distance
		_apply_rig_transform()
	zoom_changed.emit(_target_distance)


func apply_screen_pan_delta(screen_delta: Vector2, instant: bool = false) -> void:
	if camera == null:
		return
	var dist_scale: float = _current_distance / 21.8
	var right_vec: Vector3 = camera.global_transform.basis.x
	var up_vec: Vector3 = camera.global_transform.basis.y
	var move: Vector3 = (-right_vec * screen_delta.x + up_vec * screen_delta.y) * pan_sensitivity * dist_scale
	_target_pan_offset = _clamp_pan_offset(_target_pan_offset + move)
	if instant:
		_current_pan_offset = _target_pan_offset
		_apply_rig_transform()


func _clamp_pan_offset(offset: Vector3) -> Vector3:
	var max_h: float = max_pan_horizontal * _pan_bound_scale
	var max_v: float = max_pan_vertical * _pan_bound_scale
	var xz := Vector2(offset.x, offset.z)
	if xz.length() > max_h:
		xz = xz.normalized() * max_h
	return Vector3(xz.x, clampf(offset.y, -max_v, max_v), xz.y)


func _is_point_blocked_by_ui(screen_pos: Vector2) -> bool:
	for ctrl: Control in _ui_blockers:
		if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
			continue
		var local_pos: Vector2 = ctrl.get_global_transform_with_canvas().affine_inverse() * screen_pos
		if Rect2(Vector2.ZERO, ctrl.size).has_point(local_pos):
			return true
	return false


func _ready() -> void:
	_base_rig_position = position
	if camera != null:
		_base_fov = camera.fov
		_current_distance = clampf(camera.position.z, min_zoom_distance, max_zoom_distance)
		_target_distance = _current_distance
	_yaw_rad = deg_to_rad(initial_yaw_deg)
	_pitch_rad = clampf(
		deg_to_rad(initial_pitch_deg),
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_update_viewport_framing):
		vp.size_changed.connect(_update_viewport_framing)
	_update_viewport_framing()
	_apply_rig_transform()


## 按屏幕宽高比自适应构图：
## - 19.5:9 / 20:9 / 21:9 细长全面屏：略微拉远视距，避免玻璃瓶两侧被左右悬浮工具栏遮挡
## - 折叠屏/平板等宽屏：切回 KEEP_HEIGHT 并保持等比垂直视角，防止瓶顶与底座被裁切
func _update_viewport_framing() -> void:
	if camera == null:
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var sz: Vector2 = vp.get_visible_rect().size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return
	var aspect: float = sz.x / sz.y
	if _widget_compact_mode:
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.fov = 44.5
		_aspect_dist_mult = 1.0
		_aspect_y_offset = -0.15
	elif aspect > 0.62:
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.fov = 56.0
		_aspect_dist_mult = 1.0
		_aspect_y_offset = 0.0
	else:
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.fov = _base_fov
		var extra_tall: float = clampf((0.5625 - aspect) / 0.14, 0.0, 1.0)
		_aspect_dist_mult = 1.0 + 0.13 * extra_tall
		_aspect_y_offset = -0.18 * extra_tall
	_apply_rig_transform()


func _unhandled_input(event: InputEvent) -> void:
	# 1. PC 鼠标滚轮缩放 & 右键/中键限幅平移
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if not _is_point_blocked_by_ui(mb.position):
				apply_zoom_delta(-wheel_zoom_step)
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if not _is_point_blocked_by_ui(mb.position):
				apply_zoom_delta(wheel_zoom_step)
			return
		elif (mb.button_index == MOUSE_BUTTON_RIGHT and _right_mouse_pan_enabled) or mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				if not _is_point_blocked_by_ui(mb.position):
					_is_mouse_panning = true
					_is_dragging = false
					_active_finger = -1
					_yaw_velocity = 0.0
					_pitch_velocity = 0.0
			else:
				_is_mouse_panning = false
			return

	elif event is InputEventMouseMotion:
		if _is_mouse_panning:
			var mm := event as InputEventMouseMotion
			apply_screen_pan_delta(mm.relative)
			return

	# 2. 移动端触摸手势（单指旋转 / 双指捏合缩放 + 双指平移，带严格互斥）
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _is_point_blocked_by_ui(touch.position):
				return
			_active_touches[touch.index] = touch.position
			if _active_touches.size() == 1:
				if _single_finger_orbit_enabled and not _is_mouse_panning:
					_active_finger = touch.index
					_total_drag_distance = 0.0
					_is_dragging = false
					_frame_drag_delta = Vector2.ZERO
					_yaw_velocity = 0.0
					_pitch_velocity = 0.0
			elif _active_touches.size() >= 2:
				# 进入双指缩放/平移态：立即刹停单指旋转
				_is_multi_touch = true
				_active_finger = -1
				_is_dragging = false
				_frame_drag_delta = Vector2.ZERO
				_yaw_velocity = 0.0
				_pitch_velocity = 0.0
				_sync_two_finger_baseline()
		else:
			_active_touches.erase(touch.index)
			if touch.index == _active_finger:
				_active_finger = -1
				_is_dragging = false
				_frame_drag_delta = Vector2.ZERO
			if _active_touches.size() < 2:
				_is_multi_touch = false
				_prev_pinch_dist = 0.0
				# 松开第二根手指时保持静默，防止残留手指瞬跳触发单指旋转
				_active_finger = -1
				_is_dragging = false

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if _active_touches.has(drag.index):
			_active_touches[drag.index] = drag.position

		if _is_multi_touch and _active_touches.size() >= 2:
			_handle_two_finger_gesture()
			return

		if not _single_finger_orbit_enabled or _is_mouse_panning or drag.index != _active_finger:
			return

		_total_drag_distance += drag.relative.length()
		if not _is_dragging and _total_drag_distance >= drag_threshold_px:
			_is_dragging = true
			orbit_drag_started.emit()
			if not _has_emitted_first_drag:
				_has_emitted_first_drag = true
				first_drag_started.emit()

		if _is_dragging:
			_frame_drag_delta += drag.relative


func _sync_two_finger_baseline() -> void:
	var pts: Array = _active_touches.values()
	if pts.size() < 2:
		return
	var p0: Vector2 = pts[0] as Vector2
	var p1: Vector2 = pts[1] as Vector2
	_prev_pinch_dist = p0.distance_to(p1)
	_prev_pinch_mid = (p0 + p1) * 0.5


func _handle_two_finger_gesture() -> void:
	var pts: Array = _active_touches.values()
	if pts.size() < 2:
		return
	var p0: Vector2 = pts[0] as Vector2
	var p1: Vector2 = pts[1] as Vector2
	var cur_dist: float = p0.distance_to(p1)
	var cur_mid: Vector2 = (p0 + p1) * 0.5

	if _prev_pinch_dist > 1.0:
		var dist_diff: float = cur_dist - _prev_pinch_dist
		if absf(dist_diff) > 0.5:
			apply_zoom_delta(-dist_diff * pinch_zoom_sensitivity)

		var mid_delta: Vector2 = cur_mid - _prev_pinch_mid
		if mid_delta.length_squared() > 0.25:
			apply_screen_pan_delta(mid_delta)

	_prev_pinch_dist = cur_dist
	_prev_pinch_mid = cur_mid


func _process(delta: float) -> void:
	if delta <= 0.0:
		return

	if _is_dragging and not _is_multi_touch and not _is_mouse_panning:
		var dyaw: float = -_frame_drag_delta.x * yaw_sensitivity
		var dpitch: float = -_frame_drag_delta.y * pitch_sensitivity
		_frame_drag_delta = Vector2.ZERO

		_yaw_rad = wrapf(_yaw_rad + dyaw, -PI, PI)
		_pitch_rad = clampf(
			_pitch_rad + dpitch,
			deg_to_rad(min_pitch_deg),
			deg_to_rad(max_pitch_deg)
		)

		var instant_yaw_vel: float = clampf(dyaw / delta, -max_angular_speed, max_angular_speed)
		var instant_pitch_vel: float = clampf(dpitch / delta, -max_angular_speed, max_angular_speed)
		var blend: float = 1.0 - exp(-velocity_smoothing * delta)
		_yaw_velocity = lerpf(_yaw_velocity, instant_yaw_vel, blend)
		_pitch_velocity = lerpf(_pitch_velocity, instant_pitch_vel, blend)
	else:
		_frame_drag_delta = Vector2.ZERO
		if absf(_yaw_velocity) > 0.0005 or absf(_pitch_velocity) > 0.0005:
			_yaw_rad = wrapf(_yaw_rad + _yaw_velocity * delta, -PI, PI)
			var next_pitch: float = _pitch_rad + _pitch_velocity * delta
			var min_rad: float = deg_to_rad(min_pitch_deg)
			var max_rad: float = deg_to_rad(max_pitch_deg)
			if next_pitch <= min_rad or next_pitch >= max_rad:
				_pitch_velocity = 0.0
			_pitch_rad = clampf(next_pitch, min_rad, max_rad)

			var decay: float = exp(-inertia_damping * delta)
			_yaw_velocity *= decay
			_pitch_velocity *= decay
		else:
			_yaw_velocity = 0.0
			_pitch_velocity = 0.0

	# 平滑插值焦距与限幅平移
	var zp_blend: float = 1.0 - exp(-zoom_pan_smoothing * delta)
	_current_distance = lerpf(_current_distance, _target_distance, zp_blend)
	_current_pan_offset = _current_pan_offset.lerp(_target_pan_offset, zp_blend)

	_apply_rig_transform()


func _apply_rig_transform() -> void:
	position = _base_rig_position + Vector3(0.0, _layer_focus_y + _aspect_y_offset, 0.0) + _current_pan_offset
	rotation.y = _yaw_rad
	if pitch_pivot != null:
		pitch_pivot.rotation.x = _pitch_rad
	if camera != null:
		camera.position.z = _current_distance * _aspect_dist_mult
