class_name DesktopPetManager
extends Node

## 桌面常驻挂件 / 桌宠形态总控（Windows .exe / macOS .app）
## - 启动默认进入「无边框透明玻璃瓶置顶」精简挂件态，停靠屏幕右下角
## - 支持一键展开完整造景态（Tab）、一键切透明/窗台背景（B）、置顶（T）、摸鱼静音（M）、一键收露（C）、隐藏到托盘（H）
## - 支持三种丝滑拖拽：顶部控制条拖柄 / 右键按住拖拽（轻点右键弹快捷菜单）/ Alt + 左键拖拽
## - 失焦挂机自动降帧至 30 FPS 省电，鼠标悬停或操作立即回升 60 FPS
## - 内置 Windows 系统托盘 / macOS 菜单栏 StatusIndicator 常驻图标与菜单
## - 所有偏好自动持久化至 user://desktop_widget_prefs.json；移动端与无头测试默认零侵入休眠

signal state_changed(state: Dictionary)
signal compact_mode_changed(compact: bool)
signal transparent_bg_changed(enabled: bool)
signal always_on_top_changed(enabled: bool)
signal muted_changed(muted: bool)
signal size_preset_changed(preset: String)
signal hover_changed(hovered: bool)
signal context_menu_requested(viewport_pos: Vector2)
signal collect_all_dew_requested()
signal mood_cycle_requested()
signal shake_requested()
signal quit_requested()

const PREFS_PATH: String = "user://desktop_widget_prefs.json"

const COMPACT_SIZES: Dictionary = {
	"S": Vector2i(320, 420),
	"M": Vector2i(380, 500),
	"L": Vector2i(460, 600),
}

const COMPACT_CONTENT_SCALE_SIZE: Vector2i = Vector2i(420, 560)
const EXPANDED_CONTENT_SCALE_SIZE: Vector2i = Vector2i(720, 1280)
const EXPANDED_DEFAULT_SIZE: Vector2i = Vector2i(480, 854)
const PREFS_VERSION: int = 2
const DRAG_THRESHOLD_PX: float = 6.0
const SAVE_DEBOUNCE_SEC: float = 0.45
const IDLE_FPS: int = 30
const ACTIVE_FPS: int = 60

enum TrayMenuId {
	TOGGLE_VISIBLE = 1,
	TOGGLE_COMPACT = 2,
	COLLECT_DEW = 3,
	CYCLE_MOOD = 4,
	TOGGLE_TRANSPARENT = 5,
	TOGGLE_ALWAYS_ON_TOP = 6,
	TOGGLE_MUTE = 7,
	SIZE_S = 8,
	SIZE_M = 9,
	SIZE_L = 10,
	RESET_CORNER = 11,
	QUIT = 12,
}

@export var prefs_path: String = PREFS_PATH

var _active: bool = false
var _window_ops_enabled: bool = false

var compact_mode: bool = false
var always_on_top: bool = true
var transparent_bg: bool = true
var size_preset: String = "M"
var muted: bool = false
var power_save_idle_fps: bool = true
var hidden_to_tray: bool = false
var _has_saved_pos: bool = false
var _saved_pos: Vector2i = Vector2i.ZERO

var _window_focused: bool = true
var _mouse_inside: bool = false
var _dragging_window: bool = false
var _drag_button: int = MOUSE_BUTTON_NONE
var _drag_start_mouse_global: Vector2i = Vector2i.ZERO
var _drag_start_win_pos: Vector2i = Vector2i.ZERO

var _rmb_pending: bool = false
var _rmb_start_global: Vector2i = Vector2i.ZERO
var _rmb_press_vp_pos: Vector2 = Vector2.ZERO
var _rmb_moved: bool = false

var _save_timer: Timer = null
var _status_indicator: StatusIndicator = null
var _tray_menu: PopupMenu = null


static func is_desktop_runtime() -> bool:
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		return false
	if DisplayServer.get_name() == "headless":
		return false
	return OS.has_feature("pc") or OS.has_feature("windows") or OS.has_feature("macos") or OS.has_feature("linuxbsd")


func is_active() -> bool:
	return _active


func _ready() -> void:
	_save_timer = Timer.new()
	_save_timer.name = "DesktopPrefsDebounce"
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DEBOUNCE_SEC
	_save_timer.timeout.connect(save_prefs)
	add_child(_save_timer)

	if is_desktop_runtime():
		activate(true)


func activate(enable_window_ops: bool = true) -> void:
	_active = true
	_window_ops_enabled = enable_window_ops and DisplayServer.get_name() != "headless"
	load_prefs()
	_apply_audio_mute()
	if _window_ops_enabled:
		_apply_window_flags_and_geometry(true)
		_setup_status_indicator()
		_update_power_save_fps()
	_emit_all_state()


## 供无头自动化测试直接激活状态机与持久化（不触发真实 OS 窗口系统调用）
func activate_for_test(custom_prefs_path: String = "") -> void:
	if not custom_prefs_path.is_empty():
		prefs_path = custom_prefs_path
	activate(false)


func get_state() -> Dictionary:
	return {
		"active": _active,
		"compact_mode": compact_mode,
		"always_on_top": always_on_top,
		"transparent_bg": transparent_bg,
		"size_preset": size_preset,
		"muted": muted,
		"power_save_idle_fps": power_save_idle_fps,
		"hidden_to_tray": hidden_to_tray,
		"target_fps": get_recommended_fps(),
	}


func get_compact_window_size(preset: String = "") -> Vector2i:
	var key: String = size_preset if preset.is_empty() else preset
	if COMPACT_SIZES.has(key):
		return COMPACT_SIZES[key] as Vector2i
	return COMPACT_SIZES["M"] as Vector2i


func get_expanded_window_size() -> Vector2i:
	if not _window_ops_enabled:
		return EXPANDED_DEFAULT_SIZE
	var win: Window = get_window()
	if win == null:
		return EXPANDED_DEFAULT_SIZE
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(win.current_screen)
	if usable.size.x <= 0 or usable.size.y <= 0:
		return EXPANDED_DEFAULT_SIZE
	var target_h: int = clampi(usable.size.y - 72, 740, 940)
	var target_w: int = clampi(int(round(float(target_h) * 9.0 / 16.0)), 420, usable.size.x - 40)
	return Vector2i(target_w, target_h)


func get_target_content_scale_size() -> Vector2i:
	return COMPACT_CONTENT_SCALE_SIZE if compact_mode else EXPANDED_CONTENT_SCALE_SIZE


func get_target_window_size() -> Vector2i:
	return get_compact_window_size() if compact_mode else get_expanded_window_size()


func get_recommended_fps() -> int:
	if not _active or not power_save_idle_fps:
		return ACTIVE_FPS
	if not compact_mode or _window_focused or _mouse_inside or _dragging_window:
		return ACTIVE_FPS
	return IDLE_FPS


func set_compact_mode(enabled: bool) -> void:
	if not _active:
		return
	if compact_mode == enabled:
		return
	compact_mode = enabled
	_apply_window_resize_keep_anchor()
	_update_power_save_fps()
	_sync_tray_menu_checks()
	_schedule_save_prefs()
	compact_mode_changed.emit(compact_mode)
	state_changed.emit(get_state())


func toggle_compact_mode() -> void:
	set_compact_mode(not compact_mode)


func set_transparent_bg(enabled: bool) -> void:
	if not _active:
		return
	if transparent_bg == enabled:
		return
	transparent_bg = enabled
	_apply_transparency_to_window()
	_sync_tray_menu_checks()
	_schedule_save_prefs()
	transparent_bg_changed.emit(transparent_bg)
	state_changed.emit(get_state())


func toggle_transparent_bg() -> void:
	set_transparent_bg(not transparent_bg)


func set_always_on_top(enabled: bool) -> void:
	if not _active:
		return
	if always_on_top == enabled:
		return
	always_on_top = enabled
	if _window_ops_enabled:
		var win: Window = get_window()
		if win != null:
			win.always_on_top = always_on_top
	_sync_tray_menu_checks()
	_schedule_save_prefs()
	always_on_top_changed.emit(always_on_top)
	state_changed.emit(get_state())


func toggle_always_on_top() -> void:
	set_always_on_top(not always_on_top)


func set_size_preset(preset: String) -> void:
	if not _active:
		return
	if not COMPACT_SIZES.has(preset):
		return
	if size_preset == preset and compact_mode:
		return
	size_preset = preset
	if compact_mode:
		_apply_window_resize_keep_anchor()
	_sync_tray_menu_checks()
	_schedule_save_prefs()
	size_preset_changed.emit(size_preset)
	state_changed.emit(get_state())


func cycle_size_preset() -> void:
	match size_preset:
		"S":
			set_size_preset("M")
		"M":
			set_size_preset("L")
		_:
			set_size_preset("S")


func set_muted(value: bool) -> void:
	if not _active:
		return
	if muted == value:
		return
	muted = value
	_apply_audio_mute()
	_sync_tray_menu_checks()
	_schedule_save_prefs()
	muted_changed.emit(muted)
	state_changed.emit(get_state())


func toggle_muted() -> void:
	set_muted(not muted)


func set_power_save_idle_fps(enabled: bool) -> void:
	power_save_idle_fps = enabled
	_update_power_save_fps()
	_schedule_save_prefs()
	state_changed.emit(get_state())


func set_hidden_to_tray(hidden: bool) -> void:
	if not _active:
		return
	hidden_to_tray = hidden
	if _window_ops_enabled:
		var win: Window = get_window()
		if win != null:
			if hidden:
				win.visible = false
			else:
				win.visible = true
				win.grab_focus()
				win.move_to_foreground()
	_sync_tray_menu_checks()
	state_changed.emit(get_state())


func toggle_hidden_to_tray() -> void:
	set_hidden_to_tray(not hidden_to_tray)


func snap_to_bottom_right() -> void:
	if not _active or not _window_ops_enabled:
		return
	var win: Window = get_window()
	if win == null:
		return
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(win.current_screen)
	if usable.size.x <= 0 or usable.size.y <= 0:
		return
	var target: Vector2i = Vector2i(
		usable.position.x + usable.size.x - win.size.x - 24,
		usable.position.y + usable.size.y - win.size.y - 20
	)
	win.position = _clamp_pos_to_usable(target, win.size, usable)
	_saved_pos = win.position
	_has_saved_pos = true
	_schedule_save_prefs()


## 供顶部悬浮条拖柄直接启动窗口拖拽
func begin_window_drag(mouse_button: int = MOUSE_BUTTON_LEFT) -> void:
	if not _active or not _window_ops_enabled:
		return
	var win: Window = get_window()
	if win == null:
		return
	_dragging_window = true
	_drag_button = mouse_button
	_drag_start_mouse_global = DisplayServer.mouse_get_position()
	_drag_start_win_pos = win.position
	_update_power_save_fps()


func end_window_drag() -> void:
	if not _dragging_window:
		return
	_dragging_window = false
	_drag_button = MOUSE_BUTTON_NONE
	if _window_ops_enabled:
		var win: Window = get_window()
		if win != null:
			var usable: Rect2i = DisplayServer.screen_get_usable_rect(win.current_screen)
			win.position = _clamp_pos_to_usable(win.position, win.size, usable)
			_saved_pos = win.position
			_has_saved_pos = true
			_schedule_save_prefs()
	_update_power_save_fps()


func request_quit() -> void:
	save_prefs()
	quit_requested.emit()


func _notification(what: int) -> void:
	if not _active:
		return
	match what:
		NOTIFICATION_WM_MOUSE_ENTER:
			_set_mouse_inside(true)
		NOTIFICATION_WM_MOUSE_EXIT:
			_set_mouse_inside(false)
		NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_window_focused = true
			_update_power_save_fps()
		NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_window_focused = false
			_update_power_save_fps()
		NOTIFICATION_WM_CLOSE_REQUEST:
			save_prefs()


func _set_mouse_inside(inside: bool) -> void:
	if _mouse_inside == inside:
		return
	_mouse_inside = inside
	_update_power_save_fps()
	hover_changed.emit(_mouse_inside)


func _process(_delta: float) -> void:
	if not _active or not _window_ops_enabled:
		return
	var win: Window = get_window()
	if win == null:
		return

	# 处理右键按下等待判定（移动超过阈值转窗口拖拽）
	if _rmb_pending:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_rmb_pending = false
			if not _rmb_moved:
				context_menu_requested.emit(_rmb_press_vp_pos)
		else:
			var cur_g: Vector2i = DisplayServer.mouse_get_position()
			if Vector2(cur_g - _rmb_start_global).length() >= DRAG_THRESHOLD_PX:
				_rmb_moved = true
				_rmb_pending = false
				_dragging_window = true
				_drag_button = MOUSE_BUTTON_RIGHT
				_drag_start_mouse_global = _rmb_start_global
				_drag_start_win_pos = win.position

	if _dragging_window:
		var still_pressed: bool = true
		if _drag_button == MOUSE_BUTTON_LEFT:
			still_pressed = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		elif _drag_button == MOUSE_BUTTON_RIGHT:
			still_pressed = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if not still_pressed:
			end_window_drag()
			return
		var cur_mouse: Vector2i = DisplayServer.mouse_get_position()
		win.position = _drag_start_win_pos + (cur_mouse - _drag_start_mouse_global)


func _input(event: InputEvent) -> void:
	if not _active:
		return

	# 1. 桌面快捷键（摸鱼高频一键直达）
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			var mod_ctrl: bool = kev.ctrl_pressed or kev.meta_pressed
			if kev.keycode == KEY_TAB and not mod_ctrl and not kev.alt_pressed:
				toggle_compact_mode()
				get_viewport().set_input_as_handled()
				return
			elif kev.keycode == KEY_M and not kev.alt_pressed:
				toggle_muted()
				get_viewport().set_input_as_handled()
				return
			elif kev.keycode == KEY_T and not kev.alt_pressed:
				toggle_always_on_top()
				get_viewport().set_input_as_handled()
				return
			elif kev.keycode == KEY_B and not kev.alt_pressed:
				toggle_transparent_bg()
				get_viewport().set_input_as_handled()
				return
			elif kev.keycode == KEY_C and not mod_ctrl and not kev.alt_pressed:
				collect_all_dew_requested.emit()
				get_viewport().set_input_as_handled()
				return
			elif kev.keycode == KEY_H and mod_ctrl:
				toggle_hidden_to_tray()
				get_viewport().set_input_as_handled()
				return
			elif mod_ctrl and kev.keycode == KEY_1:
				set_size_preset("S")
				get_viewport().set_input_as_handled()
				return
			elif mod_ctrl and kev.keycode == KEY_2:
				set_size_preset("M")
				get_viewport().set_input_as_handled()
				return
			elif mod_ctrl and kev.keycode == KEY_3:
				set_size_preset("L")
				get_viewport().set_input_as_handled()
				return

	if not _window_ops_enabled:
		return

	# 2. Alt + 左键：任意位置快速移动生态瓶窗口
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and mb.alt_pressed:
			begin_window_drag(MOUSE_BUTTON_LEFT)
			get_viewport().set_input_as_handled()
			return
		# 3. 鼠标右键：短按弹快捷菜单，按住拖动直接移动生态瓶窗口
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_rmb_pending = true
				_rmb_moved = false
				_rmb_start_global = DisplayServer.mouse_get_position()
				_rmb_press_vp_pos = mb.position
				get_viewport().set_input_as_handled()
				return
			else:
				if _dragging_window and _drag_button == MOUSE_BUTTON_RIGHT:
					end_window_drag()
					get_viewport().set_input_as_handled()
					return
				if _rmb_pending:
					_rmb_pending = false
					if not _rmb_moved:
						context_menu_requested.emit(mb.position)
					get_viewport().set_input_as_handled()
					return


func _apply_window_flags_and_geometry(initial: bool) -> void:
	var win: Window = get_window()
	if win == null:
		return
	var is_embedded: bool = win.has_method("is_embedded") and win.is_embedded()
	if is_embedded:
		return

	win.title = "掌中生态瓶"
	win.borderless = true
	win.unresizable = true
	win.always_on_top = always_on_top
	win.content_scale_size = get_target_content_scale_size()
	_apply_transparency_to_window()

	var target_sz: Vector2i = get_target_window_size()
	win.size = target_sz

	var usable: Rect2i = DisplayServer.screen_get_usable_rect(win.current_screen)
	if initial and _has_saved_pos:
		win.position = _clamp_pos_to_usable(_saved_pos, target_sz, usable)
	elif usable.size.x > 0 and usable.size.y > 0:
		var corner := Vector2i(
			usable.position.x + usable.size.x - target_sz.x - 24,
			usable.position.y + usable.size.y - target_sz.y - 20
		)
		win.position = _clamp_pos_to_usable(corner, target_sz, usable)


func _apply_window_resize_keep_anchor() -> void:
	if not _window_ops_enabled:
		return
	var win: Window = get_window()
	if win == null or (win.has_method("is_embedded") and win.is_embedded()):
		return
	var old_pos: Vector2i = win.position
	var old_sz: Vector2i = win.size
	var new_sz: Vector2i = get_target_window_size()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(win.current_screen)
	# 以窗口右下角为锚点缩放（紧贴桌角时展开/收起最自然，不会跳来跳去）
	var anchored_pos := Vector2i(
		old_pos.x + (old_sz.x - new_sz.x),
		old_pos.y + (old_sz.y - new_sz.y)
	)
	win.content_scale_size = get_target_content_scale_size()
	win.size = new_sz
	win.position = _clamp_pos_to_usable(anchored_pos, new_sz, usable)
	_saved_pos = win.position
	_has_saved_pos = true


func _apply_transparency_to_window() -> void:
	if not _window_ops_enabled:
		return
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.transparent_bg = transparent_bg
	var win: Window = get_window()
	if win != null:
		win.transparent_bg = transparent_bg
		win.transparent = transparent_bg


func _clamp_pos_to_usable(pos: Vector2i, sz: Vector2i, usable: Rect2i) -> Vector2i:
	if usable.size.x <= 0 or usable.size.y <= 0:
		return pos
	var min_x: int = usable.position.x - sz.x + 96
	var max_x: int = usable.position.x + usable.size.x - 96
	var min_y: int = usable.position.y
	var max_y: int = usable.position.y + usable.size.y - 96
	# 若窗口完全放得下且未刻意拖出边缘，优先完整保留在可用区内
	if pos.x >= usable.position.x - 24 and pos.x + sz.x <= usable.position.x + usable.size.x + 24:
		min_x = usable.position.x
		max_x = maxi(usable.position.x, usable.position.x + usable.size.x - sz.x)
	if pos.y >= usable.position.y - 24 and pos.y + sz.y <= usable.position.y + usable.size.y + 24:
		min_y = usable.position.y
		max_y = maxi(usable.position.y, usable.position.y + usable.size.y - sz.y)
	return Vector2i(
		clampi(pos.x, min_x, max_x),
		clampi(pos.y, min_y, max_y)
	)


func _apply_audio_mute() -> void:
	if AudioServer.bus_count > 0:
		AudioServer.set_bus_mute(0, muted)


func _update_power_save_fps() -> void:
	if not _window_ops_enabled:
		return
	Engine.max_fps = get_recommended_fps()


func _setup_status_indicator() -> void:
	if _status_indicator != null or not ClassDB.class_exists("StatusIndicator"):
		return
	_tray_menu = PopupMenu.new()
	_tray_menu.name = "DesktopTrayMenu"
	add_child(_tray_menu)
	_build_tray_menu_items()
	_tray_menu.id_pressed.connect(_on_tray_menu_id_pressed)

	_status_indicator = StatusIndicator.new()
	_status_indicator.name = "PocketTerrariumTrayIcon"
	_status_indicator.tooltip = "掌中生态瓶 · 桌面微缩生态挂件"
	_status_indicator.icon = _load_tray_icon()
	_status_indicator.pressed.connect(_on_tray_icon_pressed)
	add_child(_status_indicator)
	_status_indicator.menu = _tray_menu.get_path()
	_sync_tray_menu_checks()


func _load_tray_icon() -> Texture2D:
	var res: Resource = load("res://icon.svg")
	if res is Texture2D:
		var img: Image = (res as Texture2D).get_image()
		if img != null and not img.is_empty():
			img.resize(32, 32, Image.INTERPOLATE_LANCZOS)
			return ImageTexture.create_from_image(img)
		return res as Texture2D
	return null


func _build_tray_menu_items() -> void:
	if _tray_menu == null:
		return
	_tray_menu.clear()
	_tray_menu.add_item("显示 / 隐藏生态瓶", TrayMenuId.TOGGLE_VISIBLE)
	_tray_menu.add_item("展开完整造景面板 (Tab)", TrayMenuId.TOGGLE_COMPACT)
	_tray_menu.add_item("一键收取瓶内露珠 (C)", TrayMenuId.COLLECT_DEW)
	_tray_menu.add_item("切换昼夜与天气", TrayMenuId.CYCLE_MOOD)
	_tray_menu.add_separator()
	_tray_menu.add_check_item("透明玻璃瓶背景 (B)", TrayMenuId.TOGGLE_TRANSPARENT)
	_tray_menu.add_check_item("始终置顶窗口 (T)", TrayMenuId.TOGGLE_ALWAYS_ON_TOP)
	_tray_menu.add_check_item("一键静音 (M)", TrayMenuId.TOGGLE_MUTE)
	_tray_menu.add_separator()
	_tray_menu.add_radio_check_item("挂件尺寸：小巧 (S)", TrayMenuId.SIZE_S)
	_tray_menu.add_radio_check_item("挂件尺寸：适中 (M)", TrayMenuId.SIZE_M)
	_tray_menu.add_radio_check_item("挂件尺寸：大瓶 (L)", TrayMenuId.SIZE_L)
	_tray_menu.add_separator()
	_tray_menu.add_item("停靠回屏幕右下角", TrayMenuId.RESET_CORNER)
	_tray_menu.add_item("退出掌中生态瓶", TrayMenuId.QUIT)


func _sync_tray_menu_checks() -> void:
	if _tray_menu == null:
		return
	var idx_vis: int = _tray_menu.get_item_index(TrayMenuId.TOGGLE_VISIBLE)
	if idx_vis >= 0:
		_tray_menu.set_item_text(idx_vis, "显示生态瓶" if hidden_to_tray else "隐藏到托盘 (Ctrl+H)")
	var idx_cmp: int = _tray_menu.get_item_index(TrayMenuId.TOGGLE_COMPACT)
	if idx_cmp >= 0:
		_tray_menu.set_item_text(idx_cmp, "展开完整造景面板 (Tab)" if compact_mode else "收起为透明桌宠 (Tab)")
	var idx_tr: int = _tray_menu.get_item_index(TrayMenuId.TOGGLE_TRANSPARENT)
	if idx_tr >= 0:
		_tray_menu.set_item_checked(idx_tr, transparent_bg)
	var idx_top: int = _tray_menu.get_item_index(TrayMenuId.TOGGLE_ALWAYS_ON_TOP)
	if idx_top >= 0:
		_tray_menu.set_item_checked(idx_top, always_on_top)
	var idx_mu: int = _tray_menu.get_item_index(TrayMenuId.TOGGLE_MUTE)
	if idx_mu >= 0:
		_tray_menu.set_item_checked(idx_mu, muted)
	var idx_s: int = _tray_menu.get_item_index(TrayMenuId.SIZE_S)
	if idx_s >= 0:
		_tray_menu.set_item_checked(idx_s, size_preset == "S")
	var idx_m: int = _tray_menu.get_item_index(TrayMenuId.SIZE_M)
	if idx_m >= 0:
		_tray_menu.set_item_checked(idx_m, size_preset == "M")
	var idx_l: int = _tray_menu.get_item_index(TrayMenuId.SIZE_L)
	if idx_l >= 0:
		_tray_menu.set_item_checked(idx_l, size_preset == "L")


func _on_tray_icon_pressed(mouse_button: int, _mouse_pos: Vector2i) -> void:
	if mouse_button == MOUSE_BUTTON_LEFT:
		toggle_hidden_to_tray()


func _on_tray_menu_id_pressed(id: int) -> void:
	match id:
		TrayMenuId.TOGGLE_VISIBLE:
			toggle_hidden_to_tray()
		TrayMenuId.TOGGLE_COMPACT:
			if hidden_to_tray:
				set_hidden_to_tray(false)
			toggle_compact_mode()
		TrayMenuId.COLLECT_DEW:
			collect_all_dew_requested.emit()
		TrayMenuId.CYCLE_MOOD:
			mood_cycle_requested.emit()
		TrayMenuId.TOGGLE_TRANSPARENT:
			toggle_transparent_bg()
		TrayMenuId.TOGGLE_ALWAYS_ON_TOP:
			toggle_always_on_top()
		TrayMenuId.TOGGLE_MUTE:
			toggle_muted()
		TrayMenuId.SIZE_S:
			set_size_preset("S")
		TrayMenuId.SIZE_M:
			set_size_preset("M")
		TrayMenuId.SIZE_L:
			set_size_preset("L")
		TrayMenuId.RESET_CORNER:
			if hidden_to_tray:
				set_hidden_to_tray(false)
			snap_to_bottom_right()
		TrayMenuId.QUIT:
			request_quit()


func _emit_all_state() -> void:
	compact_mode_changed.emit(compact_mode)
	transparent_bg_changed.emit(transparent_bg)
	always_on_top_changed.emit(always_on_top)
	muted_changed.emit(muted)
	size_preset_changed.emit(size_preset)
	state_changed.emit(get_state())


func _schedule_save_prefs() -> void:
	if _save_timer != null and is_instance_valid(_save_timer):
		_save_timer.start(SAVE_DEBOUNCE_SEC)


func save_prefs(custom_path: String = "") -> bool:
	var target: String = prefs_path if custom_path.is_empty() else custom_path
	var payload: Dictionary = {
		"version": PREFS_VERSION,
		"compact_mode": compact_mode,
		"always_on_top": always_on_top,
		"transparent_bg": transparent_bg,
		"size_preset": size_preset,
		"muted": muted,
		"power_save_idle_fps": power_save_idle_fps,
		"has_pos": _has_saved_pos,
		"pos_x": _saved_pos.x,
		"pos_y": _saved_pos.y,
	}
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true


func load_prefs(custom_path: String = "") -> bool:
	var target: String = prefs_path if custom_path.is_empty() else custom_path
	if not FileAccess.file_exists(target):
		return false
	var f := FileAccess.open(target, FileAccess.READ)
	if f == null:
		return false
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed as Dictionary
	var ver: int = int(d.get("version", 1))
	compact_mode = bool(d.get("compact_mode", false)) if ver >= PREFS_VERSION else false
	always_on_top = bool(d.get("always_on_top", true))
	transparent_bg = bool(d.get("transparent_bg", true))
	var sz_str: String = str(d.get("size_preset", "M"))
	size_preset = sz_str if COMPACT_SIZES.has(sz_str) else "M"
	muted = bool(d.get("muted", false))
	power_save_idle_fps = bool(d.get("power_save_idle_fps", true))
	_has_saved_pos = bool(d.get("has_pos", false))
	_saved_pos = Vector2i(int(d.get("pos_x", 0)), int(d.get("pos_y", 0)))
	return true
