class_name DesktopPetOverlayUI
extends Control

## 桌面常驻挂件 / 桌宠专属叠加层 UI（暖奶油毛玻璃手账风，零系统 Emoji）：
## - 精简桌宠态：默认无界面遮挡，仅留通透玻璃瓶；鼠标悬停时顶部柔和淡入一条微控制胶囊（拖柄 / 露珠一键收 / 展开造景 / 昼夜 / 置顶 / 静音 / 菜单），移开 1.6s 自动隐身
## - 展开造景态：顶部常驻 34px 轻薄拖拽栏（含缩回桌宠 / 透明窗台 / 置顶 / 静音 / 隐藏托盘 / 退出），配合 UITheme.desktop_top_inset 自动让位原有 UI v3
## - 右键快捷菜单：任意位置轻点右键或点菜单钮弹出完整桌宠设置

enum CtxId {
	TOGGLE_COMPACT = 1,
	COLLECT_DEW = 2,
	SHAKE_JAR = 3,
	CYCLE_MOOD = 4,
	TOGGLE_TRANSPARENT = 5,
	TOGGLE_TOP = 6,
	TOGGLE_MUTE = 7,
	SIZE_S = 8,
	SIZE_M = 9,
	SIZE_L = 10,
	SNAP_CORNER = 11,
	HIDE_TRAY = 12,
	QUIT = 13,
}

var _pet_mgr: DesktopPetManager = null
var _cjk_font: SystemFont = null
var _bold_font: SystemFont = null

# 精简桌宠态悬停微胶囊
var _compact_dock: PanelContainer = null
var _compact_dew_btn: Button = null
var _compact_dew_label: Label = null
var _compact_mood_icon: TextureRect = null
var _compact_pin_btn: Button = null
var _compact_mute_btn: Button = null
var _compact_fade_tween: Tween = null
var _compact_hide_timer: Timer = null
var _compact_dew_pop_tween: Tween = null

# 展开完整造景态顶部轻薄拖拽控制条
var _expanded_bar: PanelContainer = null
var _exp_bg_btn: Button = null
var _exp_pin_btn: Button = null
var _exp_mute_btn: Button = null

# 精简态轻提示气泡
var _pet_toast: PanelContainer = null
var _pet_toast_label: Label = null
var _pet_toast_tween: Tween = null

# 右键快捷菜单
var _context_menu: PopupMenu = null

var _dew_count: int = 0
var _dew_per_min: float = 0.0
var _mood: int = 0
var _is_hovered: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_cjk_font = UITheme.font()
	_bold_font = UITheme.font_bold()

	_compact_hide_timer = Timer.new()
	_compact_hide_timer.name = "CompactHoverFadeTimer"
	_compact_hide_timer.one_shot = true
	_compact_hide_timer.wait_time = 1.65
	_compact_hide_timer.timeout.connect(_on_compact_hide_timeout)
	add_child(_compact_hide_timer)

	_build_compact_dock()
	_build_expanded_bar()
	_build_pet_toast()
	_build_context_menu()


func setup(pet_manager: DesktopPetManager) -> void:
	_pet_mgr = pet_manager
	if _pet_mgr == null:
		return
	if not _pet_mgr.state_changed.is_connected(_on_pet_state_changed):
		_pet_mgr.state_changed.connect(_on_pet_state_changed)
	if not _pet_mgr.hover_changed.is_connected(_on_window_hover_changed):
		_pet_mgr.hover_changed.connect(_on_window_hover_changed)
	if not _pet_mgr.context_menu_requested.is_connected(open_context_menu):
		_pet_mgr.context_menu_requested.connect(open_context_menu)
	_on_pet_state_changed(_pet_mgr.get_state())


func get_ui_blockers() -> Array[Control]:
	var out: Array[Control] = []
	if _compact_dock != null:
		out.append(_compact_dock)
	if _expanded_bar != null:
		out.append(_expanded_bar)
	return out


func update_dew(amount: int, per_min: float = -1.0, animate: bool = false) -> void:
	_dew_count = amount
	if per_min >= 0.0:
		_dew_per_min = per_min
	if _compact_dew_label != null:
		_compact_dew_label.text = str(_dew_count)
	if _compact_dew_btn != null:
		if _dew_per_min > 0.05:
			_compact_dew_btn.tooltip_text = "微光露珠 %d（+%d/分）· 点击一键全收 (C)" % [_dew_count, int(round(_dew_per_min))]
		else:
			_compact_dew_btn.tooltip_text = "微光露珠 %d · 点击一键全收 (C)" % _dew_count
	if animate and _compact_dew_btn != null and _compact_dock != null and _compact_dock.visible:
		if _compact_dew_pop_tween != null and _compact_dew_pop_tween.is_valid():
			_compact_dew_pop_tween.kill()
		_compact_dew_btn.pivot_offset = _compact_dew_btn.size * 0.5
		_compact_dew_pop_tween = create_tween()
		_compact_dew_pop_tween.tween_property(_compact_dew_btn, "scale", Vector2(1.12, 1.12), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_compact_dew_pop_tween.tween_property(_compact_dew_btn, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func update_mood(mood: int) -> void:
	_mood = mood
	if _compact_mood_icon == null:
		return
	var icon_name: String = "clay_weather_moon" if mood == 2 else "clay_weather_sun"
	var tex: Texture2D = UITheme.load_clay_icon(icon_name)
	if tex != null:
		_compact_mood_icon.texture = tex


## 精简桌宠态下露珠流光飞入的目标坐标
func get_compact_dew_target() -> Vector2:
	if _compact_dew_btn != null and _compact_dock != null and _compact_dock.visible and _compact_dock.modulate.a > 0.15:
		return _compact_dew_btn.global_position + _compact_dew_btn.size * 0.5
	var vp: Viewport = get_viewport()
	if vp != null:
		var sz: Vector2 = vp.get_visible_rect().size
		return Vector2(sz.x * 0.5, 42.0)
	return Vector2(360.0, 42.0)


func show_pet_toast(text: String) -> void:
	if not visible or _pet_toast == null or _pet_toast_label == null or text.is_empty():
		return
	_pet_toast_label.text = text
	if _pet_toast_tween != null and _pet_toast_tween.is_valid():
		_pet_toast_tween.kill()
	_pet_toast.visible = true
	_pet_toast.modulate = Color(1, 1, 1, 0.0)
	_pet_toast_tween = create_tween()
	_pet_toast_tween.tween_property(_pet_toast, "modulate:a", 0.96, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pet_toast_tween.tween_interval(1.65)
	_pet_toast_tween.tween_property(_pet_toast, "modulate:a", 0.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_pet_toast_tween.tween_callback(func() -> void: _pet_toast.visible = false)


func open_context_menu(vp_pos: Vector2 = Vector2.ZERO) -> void:
	if _context_menu == null or _pet_mgr == null or not _pet_mgr.is_active():
		return
	_sync_context_menu_state()
	if DisplayServer.get_name() == "headless":
		return
	var win: Window = get_window()
	if win == null:
		return
	var popup_pos: Vector2i = DisplayServer.mouse_get_position()
	if vp_pos != Vector2.ZERO and popup_pos == Vector2i.ZERO:
		popup_pos = win.position + Vector2i(int(vp_pos.x), int(vp_pos.y))
	_context_menu.position = popup_pos
	_context_menu.popup()


func _on_pet_state_changed(state: Dictionary) -> void:
	var active: bool = bool(state.get("active", false))
	visible = active
	if not active:
		return

	var is_compact: bool = bool(state.get("compact_mode", true))
	var is_top: bool = bool(state.get("always_on_top", true))
	var is_trans: bool = bool(state.get("transparent_bg", true))
	var is_muted: bool = bool(state.get("muted", false))

	if _compact_dock != null:
		_compact_dock.visible = is_compact
		if is_compact:
			_fade_compact_dock(true)
			if not _is_hovered and _compact_hide_timer != null:
				_compact_hide_timer.start(2.4)
	if _expanded_bar != null:
		_expanded_bar.visible = not is_compact

	_apply_toggle_chip_style(_compact_pin_btn, is_top, "顶")
	_apply_toggle_chip_style(_compact_mute_btn, is_muted, "静")
	_apply_toggle_chip_style(_exp_pin_btn, is_top, "置顶")
	_apply_toggle_chip_style(_exp_mute_btn, is_muted, "静音")
	_apply_toggle_chip_style(_exp_bg_btn, is_trans, "透明" if is_trans else "窗台")
	_sync_context_menu_state()


func _on_window_hover_changed(hovered: bool) -> void:
	_is_hovered = hovered
	if _pet_mgr == null or not _pet_mgr.is_active() or not _pet_mgr.compact_mode:
		return
	if hovered:
		if _compact_hide_timer != null:
			_compact_hide_timer.stop()
		_fade_compact_dock(true)
	else:
		if _context_menu != null and _context_menu.visible:
			return
		if _compact_hide_timer != null:
			_compact_hide_timer.start(1.65)


func _on_compact_hide_timeout() -> void:
	if _is_hovered or (_context_menu != null and _context_menu.visible):
		return
	if _pet_mgr != null and _pet_mgr.compact_mode:
		_fade_compact_dock(false)


func _fade_compact_dock(show_dock: bool) -> void:
	if _compact_dock == null:
		return
	if _compact_fade_tween != null and _compact_fade_tween.is_valid():
		_compact_fade_tween.kill()
	var target_a: float = 0.96 if show_dock else 0.0
	if show_dock:
		_compact_dock.mouse_filter = Control.MOUSE_FILTER_STOP
	_compact_fade_tween = create_tween()
	_compact_fade_tween.tween_property(_compact_dock, "modulate:a", target_a, 0.22 if show_dock else 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not show_dock:
		_compact_fade_tween.tween_callback(func() -> void:
			if _compact_dock != null and _compact_dock.modulate.a <= 0.02:
				_compact_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		)


func _build_compact_dock() -> void:
	_compact_dock = PanelContainer.new()
	_compact_dock.name = "DesktopCompactDock"
	_compact_dock.anchor_left = 0.5
	_compact_dock.anchor_right = 0.5
	_compact_dock.anchor_top = 0.0
	_compact_dock.anchor_bottom = 0.0
	_compact_dock.offset_left = -196.0
	_compact_dock.offset_right = 196.0
	_compact_dock.offset_top = 10.0
	_compact_dock.offset_bottom = 58.0
	_compact_dock.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_compact_dock.mouse_filter = Control.MOUSE_FILTER_STOP
	_compact_dock.add_theme_stylebox_override("panel", UITheme.v3_panel(24, true, 10))
	_compact_dock.gui_input.connect(_on_drag_bar_gui_input)
	add_child(_compact_dock)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 8)
	pad.add_theme_constant_override("margin_right", 8)
	pad.add_theme_constant_override("margin_top", 5)
	pad.add_theme_constant_override("margin_bottom", 5)
	_compact_dock.add_child(pad)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)

	# 拖柄提示点（点击按住移动生态瓶窗口）
	var grip := Label.new()
	grip.text = "⋮⋮"
	grip.tooltip_text = "按住拖动生态瓶（或右键拖动）"
	grip.custom_minimum_size = Vector2(18.0, 34.0)
	grip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	grip.mouse_filter = Control.MOUSE_FILTER_STOP
	grip.mouse_default_cursor_shape = Control.CURSOR_MOVE
	grip.add_theme_font_override("font", _bold_font)
	grip.add_theme_font_size_override("font_size", 16)
	grip.add_theme_color_override("font_color", UITheme.V3_INK_SOFT)
	grip.gui_input.connect(_on_drag_bar_gui_input)
	row.add_child(grip)

	# 露珠胶囊按钮（点击一键全收瓶内凝露）
	_compact_dew_btn = Button.new()
	_compact_dew_btn.name = "Btn_PetDewCollect"
	_compact_dew_btn.custom_minimum_size = Vector2(78.0, 34.0)
	_compact_dew_btn.focus_mode = Control.FOCUS_NONE
	_compact_dew_btn.text = ""
	_compact_dew_btn.tooltip_text = "一键收取瓶内露珠 (C)"
	_compact_dew_btn.add_theme_stylebox_override("normal", UITheme.style(Color("#FFF7E6"), UITheme.OUTLINE_VARIANT, 17, 1, 2, 3, 0.12, 2.0))
	_compact_dew_btn.add_theme_stylebox_override("hover", UITheme.style(Color("#FFFDF5"), UITheme.CLAY_HONEY, 17, 1, 2, 5, 0.18, 2.0))
	_compact_dew_btn.add_theme_stylebox_override("pressed", UITheme.v3_circle_pressed())
	_compact_dew_btn.pressed.connect(func() -> void:
		if _pet_mgr != null:
			_pet_mgr.collect_all_dew_requested.emit()
	)
	UITheme.add_press_bounce(_compact_dew_btn, 0.93)
	row.add_child(_compact_dew_btn)

	var dew_cc := CenterContainer.new()
	dew_cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	dew_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compact_dew_btn.add_child(dew_cc)

	var dew_row := HBoxContainer.new()
	dew_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dew_row.add_theme_constant_override("separation", 4)
	dew_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dew_cc.add_child(dew_row)
	dew_row.add_child(UITheme.clay_icon("clay_dew", 19.0))

	_compact_dew_label = Label.new()
	_compact_dew_label.text = "0"
	_compact_dew_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compact_dew_label.add_theme_font_override("font", _bold_font)
	_compact_dew_label.add_theme_font_size_override("font_size", 14)
	_compact_dew_label.add_theme_color_override("font_color", UITheme.V3_INK)
	dew_row.add_child(_compact_dew_label)

	# 展开完整造景按钮（醒目蜂蜜金文字按钮，一眼看懂）
	var expand_btn: Button = _make_text_chip("Btn_PetExpand", "造景", "展开全部 UI 与造景模式 (Tab)", 56.0, 34.0, func() -> void:
		if _pet_mgr != null:
			_pet_mgr.set_compact_mode(false)
	, 13)
	expand_btn.add_theme_stylebox_override("normal", UITheme.style(Color("#F6D488"), UITheme.CLAY_HONEY, 17, 1, 2, 4, 0.22, 2.0))
	expand_btn.add_theme_stylebox_override("hover", UITheme.style(Color("#F9DF9C"), UITheme.CLAY_HONEY, 17, 1, 2, 6, 0.25, 2.0))
	row.add_child(expand_btn)

	# 昼夜天气按钮
	var mood_btn: Button = _make_icon_btn("Btn_PetMood", "clay_weather_sun", "切换昼夜天气", 34.0, func() -> void:
		if _pet_mgr != null:
			_pet_mgr.mood_cycle_requested.emit()
	)
	_compact_mood_icon = mood_btn.get_meta("icon_rect", null) as TextureRect
	row.add_child(mood_btn)

	# 置顶开关
	_compact_pin_btn = _make_text_chip("Btn_PetPin", "顶", "始终置顶窗口 (T)", 32.0, 34.0, func() -> void:
		if _pet_mgr != null:
			_pet_mgr.toggle_always_on_top()
	, 13)
	row.add_child(_compact_pin_btn)

	# 摸鱼一键静音
	_compact_mute_btn = _make_text_chip("Btn_PetMute", "静", "一键静音 (M)", 32.0, 34.0, func() -> void:
		if _pet_mgr != null:
			_pet_mgr.toggle_muted()
	, 13)
	row.add_child(_compact_mute_btn)

	# 更多菜单按钮
	var menu_btn: Button = _make_icon_btn("Btn_PetMenu", "clay_menu", "桌宠设置与尺寸（右键亦可打开）", 34.0, func() -> void:
		open_context_menu(Vector2.ZERO)
	)
	row.add_child(menu_btn)


func _build_expanded_bar() -> void:
	_expanded_bar = PanelContainer.new()
	_expanded_bar.name = "DesktopExpandedTitleBar"
	_expanded_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_expanded_bar.offset_left = 14.0
	_expanded_bar.offset_right = -14.0
	_expanded_bar.offset_top = 10.0
	_expanded_bar.offset_bottom = 62.0
	_expanded_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_expanded_bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_expanded_bar.add_theme_stylebox_override("panel", UITheme.v3_panel(24, true, 10))
	_expanded_bar.gui_input.connect(_on_drag_bar_gui_input)
	_expanded_bar.visible = false
	add_child(_expanded_bar)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 6)
	_expanded_bar.add_child(pad)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)

	row.add_child(UITheme.clay_icon("clay_bottle_jar", 26.0))

	var title := UITheme.v3_label("掌中生态瓶", 16, UITheme.V3_INK, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)

	var shrink_btn: Button = _make_text_chip("Btn_ExpCompact", "精简挂件", "收起造景 UI，切为纯净桌宠挂件 (Tab)", 96.0, 38.0, func() -> void:
		if _pet_mgr != null:
			_pet_mgr.set_compact_mode(true)
	, 14)
	shrink_btn.add_theme_stylebox_override("normal", UITheme.style(Color("#F6D488"), UITheme.CLAY_HONEY, 19, 1, 2, 4, 0.22, 2.0))
	shrink_btn.add_theme_stylebox_override("hover", UITheme.style(Color("#F9DF9C"), UITheme.CLAY_HONEY, 19, 1, 2, 6, 0.25, 2.0))
	row.add_child(shrink_btn)

	_exp_bg_btn = _make_text_chip("Btn_ExpBg", "透明", "切换透明玻璃瓶 / 窗台背景 (B)", 68.0, 38.0, func() -> void:
		if _pet_mgr != null:
			_pet_mgr.toggle_transparent_bg()
	, 14)
	row.add_child(_exp_bg_btn)

	_exp_pin_btn = _make_text_chip("Btn_ExpPin", "置顶", "切换窗口置顶 (T)", 64.0, 38.0, func() -> void:
		if _pet_mgr != null:
			_pet_mgr.toggle_always_on_top()
	, 14)
	row.add_child(_exp_pin_btn)

	_exp_mute_btn = _make_text_chip("Btn_ExpMute", "静音", "一键静音 (M)", 64.0, 38.0, func() -> void:
		if _pet_mgr != null:
			_pet_mgr.toggle_muted()
	, 14)
	row.add_child(_exp_mute_btn)

	var hide_btn: Button = _make_text_chip("Btn_ExpHide", "—", "隐藏到系统托盘 (Ctrl+H)", 38.0, 38.0, func() -> void:
		if _pet_mgr != null:
			_pet_mgr.set_hidden_to_tray(true)
	, 16)
	row.add_child(hide_btn)

	var quit_btn: Button = _make_text_chip("Btn_ExpQuit", "×", "退出掌中生态瓶", 38.0, 38.0, func() -> void:
		if _pet_mgr != null:
			_pet_mgr.request_quit()
	, 18)
	row.add_child(quit_btn)


func _build_pet_toast() -> void:
	_pet_toast = PanelContainer.new()
	_pet_toast.name = "DesktopPetToast"
	_pet_toast.anchor_left = 0.5
	_pet_toast.anchor_right = 0.5
	_pet_toast.anchor_top = 0.0
	_pet_toast.anchor_bottom = 0.0
	_pet_toast.offset_left = -210.0
	_pet_toast.offset_right = 210.0
	_pet_toast.offset_top = 74.0
	_pet_toast.offset_bottom = 112.0
	_pet_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pet_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pet_toast.visible = false
	_pet_toast.add_theme_stylebox_override("panel", UITheme.v3_panel(19, true, 8))
	add_child(_pet_toast)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 4)
	pad.add_theme_constant_override("margin_bottom", 4)
	_pet_toast.add_child(pad)

	_pet_toast_label = UITheme.v3_label("", 13, UITheme.V3_INK, true)
	_pet_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pet_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pad.add_child(_pet_toast_label)


func _build_context_menu() -> void:
	_context_menu = PopupMenu.new()
	_context_menu.name = "DesktopContextMenu"
	_context_menu.add_theme_font_override("font", _cjk_font)
	_context_menu.add_theme_font_size_override("font_size", 14)
	_context_menu.add_item("展开完整造景面板 (Tab)", CtxId.TOGGLE_COMPACT)
	_context_menu.add_item("一键收取瓶内露珠 (C)", CtxId.COLLECT_DEW)
	_context_menu.add_item("摇一摇撒花瓣/萤火虫 (Space)", CtxId.SHAKE_JAR)
	_context_menu.add_item("切换昼夜与天气", CtxId.CYCLE_MOOD)
	_context_menu.add_separator()
	_context_menu.add_check_item("透明玻璃瓶背景 (B)", CtxId.TOGGLE_TRANSPARENT)
	_context_menu.add_check_item("始终置顶窗口 (T)", CtxId.TOGGLE_TOP)
	_context_menu.add_check_item("一键静音 (M)", CtxId.TOGGLE_MUTE)
	_context_menu.add_separator()
	_context_menu.add_radio_check_item("尺寸：小巧 (S · Ctrl+1)", CtxId.SIZE_S)
	_context_menu.add_radio_check_item("尺寸：适中 (M · Ctrl+2)", CtxId.SIZE_M)
	_context_menu.add_radio_check_item("尺寸：大瓶 (L · Ctrl+3)", CtxId.SIZE_L)
	_context_menu.add_separator()
	_context_menu.add_item("停靠回屏幕右下角", CtxId.SNAP_CORNER)
	_context_menu.add_item("隐藏到托盘 (Ctrl+H)", CtxId.HIDE_TRAY)
	_context_menu.add_item("退出掌中生态瓶", CtxId.QUIT)
	_context_menu.id_pressed.connect(_on_context_menu_selected)
	add_child(_context_menu)


func _sync_context_menu_state() -> void:
	if _context_menu == null or _pet_mgr == null:
		return
	var idx_cmp: int = _context_menu.get_item_index(CtxId.TOGGLE_COMPACT)
	if idx_cmp >= 0:
		_context_menu.set_item_text(idx_cmp, "展开完整造景面板 (Tab)" if _pet_mgr.compact_mode else "收起为透明桌宠 (Tab)")
	var idx_tr: int = _context_menu.get_item_index(CtxId.TOGGLE_TRANSPARENT)
	if idx_tr >= 0:
		_context_menu.set_item_checked(idx_tr, _pet_mgr.transparent_bg)
	var idx_top: int = _context_menu.get_item_index(CtxId.TOGGLE_TOP)
	if idx_top >= 0:
		_context_menu.set_item_checked(idx_top, _pet_mgr.always_on_top)
	var idx_mu: int = _context_menu.get_item_index(CtxId.TOGGLE_MUTE)
	if idx_mu >= 0:
		_context_menu.set_item_checked(idx_mu, _pet_mgr.muted)
	var idx_s: int = _context_menu.get_item_index(CtxId.SIZE_S)
	if idx_s >= 0:
		_context_menu.set_item_checked(idx_s, _pet_mgr.size_preset == "S")
	var idx_m: int = _context_menu.get_item_index(CtxId.SIZE_M)
	if idx_m >= 0:
		_context_menu.set_item_checked(idx_m, _pet_mgr.size_preset == "M")
	var idx_l: int = _context_menu.get_item_index(CtxId.SIZE_L)
	if idx_l >= 0:
		_context_menu.set_item_checked(idx_l, _pet_mgr.size_preset == "L")


func _on_context_menu_selected(id: int) -> void:
	if _pet_mgr == null:
		return
	match id:
		CtxId.TOGGLE_COMPACT:
			_pet_mgr.toggle_compact_mode()
		CtxId.COLLECT_DEW:
			_pet_mgr.collect_all_dew_requested.emit()
		CtxId.SHAKE_JAR:
			_pet_mgr.shake_requested.emit()
		CtxId.CYCLE_MOOD:
			_pet_mgr.mood_cycle_requested.emit()
		CtxId.TOGGLE_TRANSPARENT:
			_pet_mgr.toggle_transparent_bg()
		CtxId.TOGGLE_TOP:
			_pet_mgr.toggle_always_on_top()
		CtxId.TOGGLE_MUTE:
			_pet_mgr.toggle_muted()
		CtxId.SIZE_S:
			_pet_mgr.set_size_preset("S")
		CtxId.SIZE_M:
			_pet_mgr.set_size_preset("M")
		CtxId.SIZE_L:
			_pet_mgr.set_size_preset("L")
		CtxId.SNAP_CORNER:
			_pet_mgr.snap_to_bottom_right()
		CtxId.HIDE_TRAY:
			_pet_mgr.set_hidden_to_tray(true)
		CtxId.QUIT:
			_pet_mgr.request_quit()


func _on_drag_bar_gui_input(event: InputEvent) -> void:
	if _pet_mgr == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_pet_mgr.begin_window_drag(MOUSE_BUTTON_LEFT)


func _make_icon_btn(node_name: String, icon_name: String, tip: String, sz: float, on_pressed: Callable) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.custom_minimum_size = Vector2(sz, sz)
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	btn.tooltip_text = tip
	btn.add_theme_stylebox_override("normal", UITheme.v3_circle(0.76, 6))
	btn.add_theme_stylebox_override("hover", UITheme.v3_circle_hover())
	btn.add_theme_stylebox_override("pressed", UITheme.v3_circle_pressed())
	btn.pressed.connect(on_pressed)
	UITheme.add_press_bounce(btn, 0.90)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(cc)
	var ic := UITheme.clay_icon(icon_name, sz * 0.56)
	cc.add_child(ic)
	btn.set_meta("icon_rect", ic)
	return btn


func _make_text_chip(node_name: String, txt: String, tip: String, w: float, h: float, on_pressed: Callable, font_sz: int = 12) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.custom_minimum_size = Vector2(w, h)
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = txt
	btn.tooltip_text = tip
	btn.add_theme_font_override("font", _bold_font)
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", UITheme.V3_INK)
	btn.add_theme_color_override("font_hover_color", UITheme.V3_INK)
	btn.add_theme_color_override("font_pressed_color", UITheme.V3_INK)
	btn.pressed.connect(on_pressed)
	UITheme.add_press_bounce(btn, 0.92)
	_apply_toggle_chip_style(btn, false, txt)
	return btn


func _apply_toggle_chip_style(btn: Button, active: bool, label_txt: String) -> void:
	if btn == null:
		return
	btn.text = label_txt
	if active:
		btn.add_theme_stylebox_override("normal", UITheme.style(UITheme.CLAY_HONEY_L, UITheme.CLAY_HONEY, 16, 1, 2, 4, 0.18, 2.0))
		btn.add_theme_stylebox_override("hover", UITheme.style(Color("#FBE5B0"), UITheme.CLAY_HONEY, 16, 1, 2, 6, 0.22, 2.0))
	else:
		btn.add_theme_stylebox_override("normal", UITheme.style(Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.72), UITheme.OUTLINE_VARIANT, 16, 1, 1, 2, 0.10, 1.0))
		btn.add_theme_stylebox_override("hover", UITheme.style(Color("#FFFDF5"), UITheme.CLAY_HONEY, 16, 1, 1, 4, 0.14, 2.0))
	btn.add_theme_stylebox_override("pressed", UITheme.v3_circle_pressed())
