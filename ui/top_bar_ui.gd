class_name TopBarUI
extends Control

## v3 治愈系暖奶油亚麻毛玻璃顶部 HUD（对齐 docs/ui_redesign/stitch_v3 与 6 条重构规范）：
## - 顶部清爽 1 行：修长活力胶囊（琥珀 Lv 徽章 + 细长苔藓绿进度条，无冗长文字）
##   + 露珠胶囊（粘土水滴 SVG + 暖棕数字）+ 3 枚半透明小圆钮（昼夜 / 拍照 / ☰ 更多菜单）
## - 左上活力条下方：2 枚无文字纯图标小圆钮（图鉴 / 委托，带陶土红小圆点）
## - 低频按钮（博古架 / 封瓶珍藏 / 扩圈 / 重置 / 探索|沙盒切换）全部收纳进 ☰ 更多菜单下拉面板
## - 沙盒专属「扩圈」改为瓶底右侧悬浮柔和微光胶囊；「生态礼盒」CTA 悬浮于底部托盘右上方（仍归属本节点树，节点名 Btn_Gacha）
## - 保留顶部自动淡出轻提示、瓶底旋转提示、独立顶层(layer=100)重置二次确认与纯净拍照模式

signal mood_cycle_requested()
signal codex_requested()
signal order_requested()
signal shelf_requested()
signal reset_confirmed()
signal photo_mode_toggled(enabled: bool)
signal expand_debug_requested()
signal mode_switch_requested(mode: int) # DraftManager.GameMode
signal seal_bottle_requested()
signal vitality_bar_tapped()
signal dew_pill_tapped()
signal gacha_requested()
signal random_event_picker_requested()

var _cjk_font: SystemFont = null
var _bold_font: SystemFont = null
var _top_bar_root: Control = null

# 顶部 1 行：活力胶囊 + 露珠胶囊 + 3 小圆钮
var _vitality_button: Button = null
var _level_label: Label = null
var _vitality_bar: ProgressBar = null
var _vitality_value_label: Label = null
var _star_pop_target: TextureRect = null
var _dew_pill: PanelContainer = null
var _dew_label: Label = null
var _dew_pop_tween: Tween = null
var _mood_button: Button = null
var _mood_icon_rect: TextureRect = null
var _photo_button: Button = null
var _more_button: Button = null

# 左上活力条下方：图鉴 / 委托 纯图标小圆钮
var _sub_row: HBoxContainer = null
var _codex_button: Button = null
var _codex_count_label: Label = null
var _codex_dot: Panel = null
var _order_button: Button = null
var _order_dot: Panel = null

# ☰ 更多菜单下拉面板
var _menu_catcher: Control = null
var _more_menu_panel: PanelContainer = null
var _shelf_button: Button = null
var _seal_button: Button = null
var _menu_expand_button: Button = null
var _menu_expand_label: Label = null
var _menu_event_picker_button: Button = null
var _reset_button: Button = null
var _explore_mode_btn: Button = null
var _sandbox_mode_btn: Button = null
var _menu_open: bool = false

# 底部悬浮：生态礼盒 CTA + 沙盒扩圈微光胶囊
var _gacha_button: Button = null
var _gacha_badge_panel: PanelContainer = null
var _gacha_badge_label: Label = null
var _gacha_breath_tween: Tween = null
var _debug_expand_button: Button = null
var _debug_expand_label: Label = null

# 轻量浮动短提示气泡
var _ephemeral_toast: PanelContainer = null
var _ephemeral_label: Label = null
var _ephemeral_tween: Tween = null

# 瓶底旋转引导提示
var _rotate_hint_box: VBoxContainer = null
var _rotate_hint_dismissed: bool = false

# 重置瓶子二次确认弹窗（挂于独立顶层 CanvasLayer, layer=100）
var _reset_layer: CanvasLayer = null
var _reset_backdrop: Panel = null

# 拍照模式轻提示条
var _photo_hint_panel: PanelContainer = null
var _photo_hint_tween: Tween = null
var _in_photo_mode: bool = false
var _is_explore_mode: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cjk_font = UITheme.font()
	_bold_font = UITheme.font_bold()
	_build_top_bar()
	_build_gacha_cta()
	_build_expand_capsule()
	_build_more_menu()
	_build_ephemeral_toast()
	_build_rotate_hint()
	_build_reset_confirm_modal()
	_build_photo_hint()
	update_mood_state(0)
	update_game_mode(DraftManager.GameMode.EXPLORE)
	_apply_safe_layout()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_layout):
		vp.size_changed.connect(_apply_safe_layout)


func _apply_safe_layout() -> void:
	var insets: Dictionary = UITheme.get_safe_insets(get_viewport())
	var s_top: float = float(insets["top"])
	var s_bot: float = float(insets["bottom"])
	var s_left: float = float(insets["left"])
	var s_right: float = float(insets["right"])

	if _top_bar_root != null:
		_top_bar_root.offset_left = 14.0 + s_left
		_top_bar_root.offset_right = -14.0 - s_right
		_top_bar_root.offset_top = 12.0 + s_top
		_top_bar_root.offset_bottom = 68.0 + s_top
	if _more_menu_panel != null:
		_more_menu_panel.offset_right = -14.0 - s_right
		_more_menu_panel.offset_left = -282.0 - s_right
		_more_menu_panel.offset_top = 68.0 + s_top
		_more_menu_panel.offset_bottom = 68.0 + s_top
		_more_menu_panel.set_meta("v3_base_y", 68.0 + s_top)
	if _ephemeral_toast != null:
		_ephemeral_toast.offset_top = 128.0 + s_top
		_ephemeral_toast.offset_bottom = 168.0 + s_top
	if _gacha_button != null:
		_gacha_button.offset_right = -16.0 - s_right
		_gacha_button.offset_left = -160.0 - s_right
		_gacha_button.offset_top = -224.0 - s_bot
		_gacha_button.offset_bottom = -176.0 - s_bot
	if _debug_expand_button != null:
		_debug_expand_button.offset_right = -16.0 - s_right
		_debug_expand_button.offset_left = -160.0 - s_right
		_debug_expand_button.offset_top = -272.0 - s_bot
		_debug_expand_button.offset_bottom = -234.0 - s_bot
	if _rotate_hint_box != null:
		_rotate_hint_box.offset_top = -256.0 - s_bot
		_rotate_hint_box.offset_bottom = -188.0 - s_bot
	if _photo_hint_panel != null:
		_photo_hint_panel.offset_top = -86.0 - s_bot
		_photo_hint_panel.offset_bottom = -40.0 - s_bot


func update_mood_label(_short_label: String) -> void:
	pass


## 更新礼盒 CTA 角标：显示每日免费抽数 + 免费抽卡券总数
func update_gacha_badge(daily_free_remaining: int, free_tickets: int) -> void:
	if _gacha_badge_panel == null or _gacha_badge_label == null:
		return
	var total: int = maxi(0, daily_free_remaining) + maxi(0, free_tickets)
	_gacha_badge_panel.visible = total > 0
	_gacha_badge_label.text = str(total) if total < 100 else "99+"
	if _gacha_button != null:
		if total > 0 and _gacha_breath_tween == null:
			_start_gacha_breath()
		elif total <= 0 and _gacha_breath_tween != null:
			_gacha_breath_tween.kill()
			_gacha_breath_tween = null
			_gacha_button.scale = Vector2.ONE


func _start_gacha_breath() -> void:
	if _gacha_button == null:
		return
	_gacha_button.pivot_offset = _gacha_button.size * 0.5
	_gacha_breath_tween = _gacha_button.create_tween().set_loops()
	_gacha_breath_tween.tween_property(_gacha_button, "scale", Vector2(1.045, 1.045), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_gacha_breath_tween.tween_property(_gacha_button, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## 更新顶部活力进度条与等级徽章
func update_vitality(current_vitality: int, level: int, level_start: int, next_threshold: int) -> void:
	if _level_label != null and _is_explore_mode:
		_level_label.text = "Lv.%d" % level
	if _vitality_bar != null:
		var span: float = maxf(1.0, float(next_threshold - level_start))
		var progress: float = clampf(float(current_vitality - level_start) / span, 0.0, 1.0)
		_vitality_bar.value = progress * 100.0
		if _vitality_value_label != null:
			_vitality_value_label.text = "%d/%d" % [int(round(progress * span)), int(span)]
	if _vitality_button != null:
		_vitality_button.tooltip_text = "生态活力 %s · 点击查看详情" % (str(int(round(_vitality_bar.value))) + "%" if _vitality_bar != null else "")


## 更新右上角露珠数值（带 Q 弹高亮反馈）
func update_dew_count(amount: int, animate: bool = false) -> void:
	if _dew_label != null:
		_dew_label.text = str(amount)
	if animate and _dew_pill != null:
		if _dew_pop_tween != null and _dew_pop_tween.is_valid():
			_dew_pop_tween.kill()
		_dew_pill.pivot_offset = _dew_pill.size * 0.5
		_dew_pop_tween = create_tween()
		_dew_pop_tween.tween_property(_dew_pill, "scale", Vector2(1.12, 1.12), 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_dew_pop_tween.tween_property(_dew_pill, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func get_dew_pill_center() -> Vector2:
	if _dew_pill == null:
		return Vector2(600.0, 44.0)
	return _dew_pill.global_position + _dew_pill.size * 0.5


func update_dew_rate(per_min: float) -> void:
	if _dew_pill == null:
		return
	if per_min > 0.05:
		_dew_pill.tooltip_text = "当前成熟凝露：+%d/分 · 点击一键收取瓶内露珠" % int(round(per_min))
	else:
		_dew_pill.tooltip_text = "植物成熟后会自动凝结晨露 · 点击查看"


func flash_dew_arrival(golden: bool = false) -> void:
	if _dew_pill == null:
		return
	if _dew_pop_tween != null and _dew_pop_tween.is_valid():
		_dew_pop_tween.kill()
	_dew_pill.pivot_offset = _dew_pill.size * 0.5
	var tint: Color = Color(1.08, 1.04, 0.90, 1.0) if golden else Color(0.92, 1.05, 1.08, 1.0)
	_dew_pop_tween = create_tween()
	_dew_pop_tween.set_parallel(true)
	_dew_pop_tween.tween_property(_dew_pill, "scale", Vector2(1.14, 1.14), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_dew_pop_tween.tween_property(_dew_pill, "modulate", tint, 0.10)
	_dew_pop_tween.chain().set_parallel(true)
	_dew_pop_tween.tween_property(_dew_pill, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_dew_pop_tween.tween_property(_dew_pill, "modulate", Color.WHITE, 0.22)


## 切换探索模式 / 沙盒模式顶部控件显示
func update_game_mode(mode: int) -> void:
	_is_explore_mode = (mode == DraftManager.GameMode.EXPLORE)

	var active_tab: StyleBoxFlat = UITheme.v3_style(UITheme.CLAY_HONEY_L, Color(UITheme.CLAY_HONEY.r, UITheme.CLAY_HONEY.g, UITheme.CLAY_HONEY.b, 0.9), 18, 1, 0, 4)
	var idle_tab: StyleBoxFlat = UITheme.v3_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 18, 0, 0, 0)
	if _explore_mode_btn != null:
		_explore_mode_btn.add_theme_stylebox_override("normal", active_tab if _is_explore_mode else idle_tab)
		_explore_mode_btn.add_theme_stylebox_override("hover", active_tab if _is_explore_mode else UITheme.v3_style(Color(1, 1, 1, 0.4), Color(0, 0, 0, 0), 18, 0, 0, 0))
		_explore_mode_btn.add_theme_stylebox_override("pressed", active_tab)
		_explore_mode_btn.add_theme_color_override("font_color", UITheme.V3_INK if _is_explore_mode else UITheme.V3_INK_SOFT)
		_explore_mode_btn.add_theme_color_override("font_hover_color", UITheme.V3_INK)
	if _sandbox_mode_btn != null:
		var sb_active: StyleBoxFlat = UITheme.v3_style(UITheme.CLAY_MOSS_L, Color(UITheme.CLAY_MOSS.r, UITheme.CLAY_MOSS.g, UITheme.CLAY_MOSS.b, 0.9), 18, 1, 0, 4)
		_sandbox_mode_btn.add_theme_stylebox_override("normal", sb_active if not _is_explore_mode else idle_tab)
		_sandbox_mode_btn.add_theme_stylebox_override("hover", sb_active if not _is_explore_mode else UITheme.v3_style(Color(1, 1, 1, 0.4), Color(0, 0, 0, 0), 18, 0, 0, 0))
		_sandbox_mode_btn.add_theme_stylebox_override("pressed", sb_active)
		_sandbox_mode_btn.add_theme_color_override("font_color", UITheme.V3_INK if not _is_explore_mode else UITheme.V3_INK_SOFT)
		_sandbox_mode_btn.add_theme_color_override("font_hover_color", UITheme.V3_INK)

	if _seal_button != null:
		_seal_button.visible = _is_explore_mode
	if _menu_expand_button != null:
		_menu_expand_button.visible = true
	if _menu_event_picker_button != null:
		_menu_event_picker_button.visible = not _is_explore_mode
	if _reset_button != null:
		_reset_button.visible = not _is_explore_mode
	if _debug_expand_button != null:
		_debug_expand_button.visible = (not _is_explore_mode) and (not _in_photo_mode)

	if _is_explore_mode:
		if _level_label != null and _vitality_bar != null:
			var lvl_text: String = _level_label.text
			if lvl_text == "沙盒":
				_level_label.text = "Lv.1"
	else:
		if _level_label != null:
			_level_label.text = "沙盒"
		if _vitality_bar != null:
			_vitality_bar.value = 100.0
		if _vitality_value_label != null:
			_vitality_value_label.text = "自由"


## 升级时金星小弹跳反馈
func play_level_up_star_pop() -> void:
	if _star_pop_target == null:
		return
	_star_pop_target.pivot_offset = _star_pop_target.size * 0.5
	var tw := create_tween()
	tw.tween_property(_star_pop_target, "scale", Vector2(1.5, 1.5), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_star_pop_target, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## 根据氛围状态更新昼夜圆钮粘土图标
func update_mood_state(mood: int) -> void:
	if _mood_icon_rect == null:
		return
	var icon_name: String = "clay_weather_sun"
	match mood:
		2: # STARRY_RAIN
			icon_name = "clay_weather_moon"
		_:
			icon_name = "clay_weather_sun"
	var tex: Texture2D = UITheme.load_clay_icon(icon_name)
	if tex != null:
		_mood_icon_rect.texture = tex
	_mood_icon_rect.modulate = Color.WHITE
	if _mood_button != null:
		_mood_button.tooltip_text = "切换昼夜与天气"


func update_codex_progress(unlocked: int, total: int) -> void:
	if _codex_count_label != null:
		_codex_count_label.text = "%d/%d" % [unlocked, total]
	if _codex_button != null:
		_codex_button.tooltip_text = "生态瓶图鉴 · 已发现 %d / %d" % [unlocked, total]
	if _codex_dot != null:
		_codex_dot.visible = total > 0 and unlocked < total


func update_order_dot(has_pending_orders: bool) -> void:
	if _order_dot != null:
		_order_dot.visible = has_pending_orders


func update_expansion_debug_state(unlocked_radius: int, unlocked_count: int) -> void:
	var txt: String = "扩圈 19→37"
	var menu_txt: String = txt
	match unlocked_radius:
		2:
			txt = "扩圈 %d→37" % unlocked_count
			menu_txt = ("露珠扩圈 (%d)" % BalanceConfig.get_expansion_cost("radius_3_37_tiles")) if _is_explore_mode else txt
		3:
			txt = "扩圈 %d→61" % unlocked_count
			menu_txt = ("露珠扩圈 (%d)" % BalanceConfig.get_expansion_cost("radius_4_61_tiles")) if _is_explore_mode else txt
		_:
			txt = "%d格 ↺19" % unlocked_count
			menu_txt = "已满 61 格" if _is_explore_mode else txt
	if _debug_expand_label != null:
		_debug_expand_label.text = txt
	if _menu_expand_label != null:
		_menu_expand_label.text = menu_txt
	if _menu_expand_button != null and _is_explore_mode:
		_menu_expand_button.visible = unlocked_radius < HexMath.MAX_SURFACE_RADIUS


## 顶部轻量自动淡出短提示
func show_brief_status(text: String) -> void:
	if _in_photo_mode or _ephemeral_toast == null or _ephemeral_label == null:
		return
	_ephemeral_label.text = text
	if _ephemeral_tween != null and _ephemeral_tween.is_valid():
		_ephemeral_tween.kill()
	_ephemeral_toast.visible = true
	_ephemeral_toast.modulate = Color(1, 1, 1, 0.0)
	_ephemeral_tween = create_tween()
	_ephemeral_tween.tween_property(_ephemeral_toast, "modulate:a", 0.96, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_ephemeral_tween.tween_interval(1.85)
	_ephemeral_tween.tween_property(_ephemeral_toast, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_ephemeral_tween.tween_callback(func() -> void: _ephemeral_toast.visible = false)


func dismiss_rotate_hint() -> void:
	if _rotate_hint_dismissed or _rotate_hint_box == null:
		return
	_rotate_hint_dismissed = true
	var tw := create_tween()
	tw.tween_property(_rotate_hint_box, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func() -> void: _rotate_hint_box.visible = false)


func is_photo_mode() -> bool:
	return _in_photo_mode


func set_photo_mode(enabled: bool) -> void:
	if _in_photo_mode == enabled:
		return
	_in_photo_mode = enabled

	if _top_bar_root != null:
		_top_bar_root.visible = not enabled
	if _gacha_button != null:
		_gacha_button.visible = not enabled
	if _debug_expand_button != null:
		_debug_expand_button.visible = (not enabled) and (not _is_explore_mode)
	if _rotate_hint_box != null:
		_rotate_hint_box.visible = (not enabled) and (not _rotate_hint_dismissed)
	if enabled:
		_close_more_menu(true)
		if _reset_backdrop != null:
			_reset_backdrop.visible = false
		if _ephemeral_toast != null:
			_ephemeral_toast.visible = false
		_show_photo_hint()
	else:
		_hide_photo_hint_immediately()

	photo_mode_toggled.emit(enabled)


func get_ui_blockers() -> Array[Control]:
	var blockers: Array[Control] = []
	for ctrl: Control in [
		_vitality_button,
		_dew_pill,
		_codex_button,
		_order_button,
		_mood_button,
		_photo_button,
		_more_button,
		_gacha_button,
		_debug_expand_button,
		_more_menu_panel,
		_explore_mode_btn,
		_sandbox_mode_btn,
		_shelf_button,
		_seal_button,
		_menu_expand_button,
		_reset_button,
		_reset_backdrop,
	]:
		if ctrl != null:
			blockers.append(ctrl)
	return blockers


func get_reset_modal_layer() -> int:
	return _reset_layer.layer if _reset_layer != null else 0


func _build_top_bar() -> void:
	_top_bar_root = Control.new()
	_top_bar_root.name = "TopBarRoot"
	_top_bar_root.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar_root.offset_left = 14.0
	_top_bar_root.offset_top = 14.0
	_top_bar_root.offset_right = -14.0
	_top_bar_root.offset_bottom = 70.0
	_top_bar_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top_bar_root)

	# ----------------------------------------------------------
	# 顶部清爽 1 行：活力胶囊 + 露珠胶囊 + 3 枚半透明小圆钮
	# ----------------------------------------------------------
	var row1 := HBoxContainer.new()
	row1.name = "Row1_Status"
	row1.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row1.offset_top = 0.0
	row1.offset_bottom = 50.0
	row1.add_theme_constant_override("separation", 8)
	row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar_root.add_child(row1)

	var pill_normal: StyleBoxFlat = UITheme.v3_panel(25, false, 10)
	var pill_hover: StyleBoxFlat = UITheme.v3_style(Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.88), Color(1, 1, 1, 0.95), 25, 2, 0, 12)

	# 1) 修长活力胶囊：琥珀 Lv 徽章 + 细长苔藓绿进度条（无冗长文字）
	_vitality_button = Button.new()
	_vitality_button.name = "Btn_VitalityBar"
	_vitality_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vitality_button.custom_minimum_size = Vector2(220.0, 50.0)
	_vitality_button.focus_mode = Control.FOCUS_NONE
	_vitality_button.text = ""
	_vitality_button.tooltip_text = "生态活力 · 点击查看详情"
	_vitality_button.add_theme_stylebox_override("normal", pill_normal)
	_vitality_button.add_theme_stylebox_override("hover", pill_hover)
	_vitality_button.add_theme_stylebox_override("pressed", pill_normal)
	_vitality_button.pressed.connect(func() -> void: vitality_bar_tapped.emit())
	_vitality_button.mouse_entered.connect(func() -> void:
		if _vitality_value_label != null:
			_vitality_value_label.visible = true
	)
	_vitality_button.mouse_exited.connect(func() -> void:
		if _vitality_value_label != null:
			_vitality_value_label.visible = false
	)
	UITheme.add_press_bounce(_vitality_button, 0.96)
	row1.add_child(_vitality_button)

	var vit_pad := MarginContainer.new()
	vit_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	vit_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vit_pad.add_theme_constant_override("margin_left", 6)
	vit_pad.add_theme_constant_override("margin_right", 12)
	vit_pad.add_theme_constant_override("margin_top", 7)
	vit_pad.add_theme_constant_override("margin_bottom", 7)
	_vitality_button.add_child(vit_pad)

	var vit_row := HBoxContainer.new()
	vit_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vit_row.add_theme_constant_override("separation", 8)
	vit_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vit_pad.add_child(vit_row)

	# 圆润琥珀色 Lv 徽章
	var lvl_chip := PanelContainer.new()
	lvl_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lvl_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lvl_chip.add_theme_stylebox_override(
		"panel",
		UITheme.style(UITheme.CLAY_HONEY, Color(1.0, 250.0 / 255.0, 240.0 / 255.0, 0.55), 15, 1, 2, 2, 0.10, 1.0)
	)
	vit_row.add_child(lvl_chip)

	var lvl_pad := MarginContainer.new()
	lvl_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lvl_pad.add_theme_constant_override("margin_left", 9)
	lvl_pad.add_theme_constant_override("margin_right", 9)
	lvl_pad.add_theme_constant_override("margin_top", 2)
	lvl_pad.add_theme_constant_override("margin_bottom", 2)
	lvl_chip.add_child(lvl_pad)

	_level_label = Label.new()
	_level_label.text = "Lv.1"
	_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_label.add_theme_font_override("font", _bold_font)
	_level_label.add_theme_font_size_override("font_size", 14)
	_level_label.add_theme_color_override("font_color", UITheme.V3_INK)
	lvl_pad.add_child(_level_label)

	# 细长苔藓绿活力进度条
	_vitality_bar = ProgressBar.new()
	_vitality_bar.name = "VitalityProgress"
	_vitality_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vitality_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_vitality_bar.custom_minimum_size = Vector2(120.0, 11.0)
	_vitality_bar.max_value = 100.0
	_vitality_bar.value = 0.0
	_vitality_bar.show_percentage = false
	_vitality_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_bg: StyleBoxFlat = UITheme.style(Color(UITheme.CLAY_HONEY_L.r, UITheme.CLAY_HONEY_L.g, UITheme.CLAY_HONEY_L.b, 0.65), Color(0, 0, 0, 0), 6, 0, 0, 0)
	var bar_fill: StyleBoxFlat = UITheme.style(UITheme.CLAY_MOSS, Color(0, 0, 0, 0), 6, 0, 0, 0)
	_vitality_bar.add_theme_stylebox_override("background", bar_bg)
	_vitality_bar.add_theme_stylebox_override("fill", bar_fill)
	vit_row.add_child(_vitality_bar)

	# 升级星芒小图标（仅弹跳反馈，不占文字）
	_star_pop_target = UITheme.clay_icon("clay_sparkle", 20.0)
	_star_pop_target.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vit_row.add_child(_star_pop_target)

	# 悬停/点击时展示的数值详情（默认隐藏，去掉冗长“生态活力”四字）
	_vitality_value_label = Label.new()
	_vitality_value_label.text = "0/100"
	_vitality_value_label.visible = false
	_vitality_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vitality_value_label.add_theme_font_override("font", _cjk_font)
	_vitality_value_label.add_theme_font_size_override("font_size", 12)
	_vitality_value_label.add_theme_color_override("font_color", UITheme.V3_INK_SOFT)
	vit_row.add_child(_vitality_value_label)

	# 2) 露珠货币胶囊（粘土水滴 SVG + 暖棕数字）
	_dew_pill = PanelContainer.new()
	_dew_pill.name = "DewPill"
	_dew_pill.custom_minimum_size = Vector2(112.0, 50.0)
	_dew_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_dew_pill.add_theme_stylebox_override("panel", pill_normal)
	_dew_pill.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				dew_pill_tapped.emit()
		elif ev is InputEventScreenTouch:
			var st := ev as InputEventScreenTouch
			if st.pressed:
				dew_pill_tapped.emit()
	)
	row1.add_child(_dew_pill)

	var dew_pad := MarginContainer.new()
	dew_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dew_pad.add_theme_constant_override("margin_left", 10)
	dew_pad.add_theme_constant_override("margin_right", 14)
	dew_pad.add_theme_constant_override("margin_top", 2)
	dew_pad.add_theme_constant_override("margin_bottom", 2)
	_dew_pill.add_child(dew_pad)

	var dew_row := HBoxContainer.new()
	dew_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dew_row.add_theme_constant_override("separation", 5)
	dew_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dew_pad.add_child(dew_row)

	dew_row.add_child(UITheme.clay_icon("clay_dew", 26.0))

	_dew_label = Label.new()
	_dew_label.text = str(BalanceConfig.get_starting_dew())
	_dew_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dew_label.add_theme_font_override("font", _bold_font)
	_dew_label.add_theme_font_size_override("font_size", 18)
	_dew_label.add_theme_color_override("font_color", UITheme.V3_INK)
	dew_row.add_child(_dew_label)

	# 3) 顶部最右：仅 3 枚精致半透明小圆钮（昼夜 / 拍照 / ☰ 更多菜单）
	var top_circles := HBoxContainer.new()
	top_circles.name = "TopRightCircles"
	top_circles.add_theme_constant_override("separation", 6)
	top_circles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_circles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row1.add_child(top_circles)

	_mood_button = _make_glass_circle("Btn_MoodToggle", "clay_weather_sun", "切换昼夜与天气", 46.0, func() -> void: mood_cycle_requested.emit())
	top_circles.add_child(_mood_button)
	_mood_icon_rect = _mood_button.get_meta("icon_rect", null) as TextureRect

	_photo_button = _make_glass_circle("Btn_Photo", "clay_camera", "拍照模式", 46.0, func() -> void: set_photo_mode(true))
	top_circles.add_child(_photo_button)

	_more_button = _make_glass_circle("Btn_MoreMenu", "clay_menu", "更多菜单", 46.0, func() -> void: toggle_more_menu())
	top_circles.add_child(_more_button)

	# ----------------------------------------------------------
	# 左上活力条下方：2 枚无文字纯图标小圆钮（图鉴 / 委托，带陶土红小圆点）
	# ----------------------------------------------------------
	_sub_row = HBoxContainer.new()
	_sub_row.name = "LeftSubCircles"
	_sub_row.position = Vector2(4.0, 60.0)
	_sub_row.add_theme_constant_override("separation", 8)
	_sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar_root.add_child(_sub_row)

	_codex_button = _make_glass_circle("Btn_Codex", "clay_codex", "生态瓶图鉴", 42.0, func() -> void: codex_requested.emit())
	_sub_row.add_child(_codex_button)
	_codex_count_label = Label.new()
	_codex_count_label.visible = false
	_codex_count_label.text = "0/14"
	_codex_button.add_child(_codex_count_label)
	_codex_dot = _make_red_dot(9.0)
	_codex_dot.position = Vector2(29.0, 3.0)
	_codex_button.add_child(_codex_dot)

	_order_button = _make_glass_circle("Btn_Order", "clay_order", "森林委托信箱", 42.0, func() -> void: order_requested.emit())
	_sub_row.add_child(_order_button)
	_order_dot = _make_red_dot(9.0)
	_order_dot.position = Vector2(29.0, 3.0)
	_order_button.add_child(_order_dot)


## 半透明暖奶油小圆钮（仅图标，无文字）
func _make_glass_circle(node_name: String, icon_name: String, tip: String, diameter: float, on_pressed: Callable) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.custom_minimum_size = Vector2(diameter, diameter)
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	btn.tooltip_text = tip
	btn.add_theme_stylebox_override("normal", UITheme.v3_circle(0.74, 8))
	btn.add_theme_stylebox_override("hover", UITheme.v3_circle_hover())
	btn.add_theme_stylebox_override("pressed", UITheme.v3_circle_pressed())
	btn.pressed.connect(on_pressed)
	UITheme.add_press_bounce(btn, 0.92)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(cc)
	var ic := UITheme.clay_icon(icon_name, diameter * 0.56)
	cc.add_child(ic)
	btn.set_meta("icon_rect", ic)
	return btn


func _make_red_dot(diameter: float) -> Panel:
	var d := Panel.new()
	d.custom_minimum_size = Vector2(diameter, diameter)
	d.size = Vector2(diameter, diameter)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.add_theme_stylebox_override("panel", UITheme.style(UITheme.CLAY_TERRA, UITheme.V3_BORDER, int(ceil(diameter * 0.5)), 1, 0, 3, 0.20, 1.0))
	return d


# ----------------------------------------------------------
# 底部悬浮：生态礼盒 CTA（节点名 Btn_Gacha，悬浮于托盘右上方）
# ----------------------------------------------------------
func _build_gacha_cta() -> void:
	_gacha_button = Button.new()
	_gacha_button.name = "Btn_Gacha"
	_gacha_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_gacha_button.offset_left = -164.0
	_gacha_button.offset_right = -20.0
	_gacha_button.offset_top = -228.0
	_gacha_button.offset_bottom = -180.0
	_gacha_button.custom_minimum_size = Vector2(136.0, 48.0)
	_gacha_button.focus_mode = Control.FOCUS_NONE
	_gacha_button.text = ""
	_gacha_button.tooltip_text = "生态礼盒 · 抽卡"
	_gacha_button.add_theme_stylebox_override(
		"normal",
		UITheme.style(Color("#F6D488"), Color(1.0, 250.0 / 255.0, 240.0 / 255.0, 0.9), 24, 2, 4, 10, 0.26, 4.0)
	)
	_gacha_button.add_theme_stylebox_override(
		"hover",
		UITheme.style(Color("#F9DF9C"), Color(1.0, 250.0 / 255.0, 240.0 / 255.0, 0.95), 24, 2, 4, 12, 0.30, 4.0)
	)
	_gacha_button.add_theme_stylebox_override(
		"pressed",
		UITheme.style(UITheme.CLAY_HONEY, Color("#E0A546"), 24, 2, 1, 4, 0.16, 2.0)
	)
	_gacha_button.pressed.connect(func() -> void: gacha_requested.emit())
	UITheme.add_press_bounce(_gacha_button, 0.92)
	add_child(_gacha_button)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha_button.add_child(cc)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(row)
	row.add_child(UITheme.clay_icon("clay_gift", 26.0))
	var lbl := Label.new()
	lbl.text = "生态礼盒"
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", _bold_font)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", UITheme.V3_INK)
	row.add_child(lbl)

	# 暖橘色免费次数角标
	_gacha_badge_panel = PanelContainer.new()
	_gacha_badge_panel.name = "GachaFreeBadge"
	_gacha_badge_panel.position = Vector2(106.0, -8.0)
	_gacha_badge_panel.custom_minimum_size = Vector2(26.0, 26.0)
	_gacha_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha_badge_panel.add_theme_stylebox_override(
		"panel",
		UITheme.style(Color("#E98A55"), UITheme.V3_BORDER, 13, 2, 1, 4, 0.22, 2.0)
	)
	_gacha_badge_panel.visible = false
	_gacha_button.add_child(_gacha_badge_panel)

	_gacha_badge_label = Label.new()
	_gacha_badge_label.text = "3"
	_gacha_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gacha_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gacha_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha_badge_label.add_theme_font_override("font", _bold_font)
	_gacha_badge_label.add_theme_font_size_override("font_size", 12)
	_gacha_badge_label.add_theme_color_override("font_color", Color("#FFFDF8"))
	_gacha_badge_panel.add_child(_gacha_badge_label)


# ----------------------------------------------------------
# 沙盒专属：瓶底右侧悬浮柔和微光胶囊「扩圈 19→37」（节点名 Btn_DebugExpand）
# ----------------------------------------------------------
func _build_expand_capsule() -> void:
	_debug_expand_button = Button.new()
	_debug_expand_button.name = "Btn_DebugExpand"
	_debug_expand_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_debug_expand_button.offset_left = -164.0
	_debug_expand_button.offset_right = -20.0
	_debug_expand_button.offset_top = -278.0
	_debug_expand_button.offset_bottom = -240.0
	_debug_expand_button.focus_mode = Control.FOCUS_NONE
	_debug_expand_button.text = ""
	_debug_expand_button.tooltip_text = "扩建生态瓶格数"
	_debug_expand_button.add_theme_stylebox_override(
		"normal",
		UITheme.style(Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.78), Color(UITheme.CLAY_MOSS.r, UITheme.CLAY_MOSS.g, UITheme.CLAY_MOSS.b, 0.55), 19, 1, 2, 8, 0.16, 3.0)
	)
	_debug_expand_button.add_theme_stylebox_override(
		"hover",
		UITheme.style(Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.94), Color(UITheme.CLAY_MOSS.r, UITheme.CLAY_MOSS.g, UITheme.CLAY_MOSS.b, 0.85), 19, 2, 2, 10, 0.20, 3.0)
	)
	_debug_expand_button.add_theme_stylebox_override("pressed", UITheme.v3_circle_pressed())
	_debug_expand_button.pressed.connect(func() -> void: expand_debug_requested.emit())
	UITheme.add_press_bounce(_debug_expand_button, 0.94)
	add_child(_debug_expand_button)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_expand_button.add_child(cc)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(row)
	row.add_child(UITheme.clay_icon("clay_expand", 20.0))
	_debug_expand_label = Label.new()
	_debug_expand_label.text = "扩圈 19→37"
	_debug_expand_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_expand_label.add_theme_font_override("font", _bold_font)
	_debug_expand_label.add_theme_font_size_override("font_size", 12)
	_debug_expand_label.add_theme_color_override("font_color", UITheme.V3_INK)
	row.add_child(_debug_expand_label)


# ----------------------------------------------------------
# ☰ 更多菜单：半透明奶油下拉面板（收纳博古架 / 封瓶珍藏 / 扩圈 / 重置 / 模式切换）
# ----------------------------------------------------------
func toggle_more_menu() -> void:
	if _menu_open:
		_close_more_menu()
	else:
		_open_more_menu()


func _open_more_menu() -> void:
	if _in_photo_mode or _more_menu_panel == null:
		return
	_menu_open = true
	if _menu_catcher != null:
		_menu_catcher.visible = true
	_menu_catcher.modulate = Color(1, 1, 1, 0)
	var tw: Tween = _menu_catcher.create_tween()
	tw.tween_property(_menu_catcher, "modulate:a", 1.0, 0.16)
	UITheme.v3_pop_in(_more_menu_panel, 8.0, 0.2)
	if _more_button != null:
		_more_button.add_theme_stylebox_override("normal", UITheme.v3_style(Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.92), UITheme.CLAY_HONEY, 999, 2, 0, 8))
		_more_button.add_theme_stylebox_override("hover", UITheme.v3_style(Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.96), UITheme.CLAY_HONEY, 999, 2, 0, 8))


func _close_more_menu(instant: bool = false) -> void:
	if not _menu_open:
		return
	_menu_open = false
	if _more_button != null:
		_more_button.add_theme_stylebox_override("normal", UITheme.v3_circle(0.74, 8))
		_more_button.add_theme_stylebox_override("hover", UITheme.v3_circle_hover())
	if _menu_catcher != null:
		_menu_catcher.visible = false
	if _more_menu_panel != null:
		if instant:
			_more_menu_panel.visible = false
			_more_menu_panel.modulate = Color(1, 1, 1, 1)
		else:
			UITheme.v3_fade_out(_more_menu_panel, 6.0, 0.14)


func _build_more_menu() -> void:
	_menu_catcher = Control.new()
	_menu_catcher.name = "MoreMenuCatcher"
	_menu_catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu_catcher.visible = false
	_menu_catcher.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
			_close_more_menu()
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			_close_more_menu()
	)
	add_child(_menu_catcher)

	_more_menu_panel = PanelContainer.new()
	_more_menu_panel.name = "MoreMenuPanel"
	_more_menu_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_more_menu_panel.offset_left = -282.0
	_more_menu_panel.offset_right = -14.0
	_more_menu_panel.offset_top = 70.0
	_more_menu_panel.offset_bottom = 70.0
	_more_menu_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_more_menu_panel.grow_vertical = Control.GROW_DIRECTION_END
	_more_menu_panel.custom_minimum_size = Vector2(268.0, 0.0)
	_more_menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_more_menu_panel.visible = false
	_more_menu_panel.add_theme_stylebox_override("panel", UITheme.v3_panel(26, true, 16))
	add_child(_more_menu_panel)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 10)
	_more_menu_panel.add_child(pad)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	pad.add_child(vb)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head)
	var head_ic := UITheme.clay_icon("clay_sparkle", 16.0)
	head.add_child(head_ic)
	var head_lbl := UITheme.v3_label("更多", 13, UITheme.V3_INK_SOFT, true)
	head_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(head_lbl)

	# 博古架
	_shelf_button = _make_menu_row("Btn_ShelfHome", "clay_shelf", "博古架", UITheme.V3_INK, func() -> void: shelf_requested.emit())
	vb.add_child(_shelf_button)

	# 封瓶珍藏（探索模式）
	_seal_button = _make_menu_row("Btn_SealBottle", "clay_seal", "封瓶珍藏", UITheme.V3_INK, func() -> void: seal_bottle_requested.emit())
	vb.add_child(_seal_button)

	# 扩圈（探索模式支持露珠提前扩圈 / 沙盒模式免费扩圈）
	_menu_expand_button = _make_menu_row("Btn_MenuExpand", "clay_expand", "扩圈 19→37", UITheme.V3_INK, func() -> void: expand_debug_requested.emit())
	_menu_expand_label = _menu_expand_button.get_meta("row_label", null) as Label
	vb.add_child(_menu_expand_button)

	# 奇遇预览（沙盒专属，取代主界面常驻调试按钮）
	_menu_event_picker_button = _make_menu_row("Btn_MenuRandomEventPicker", "clay_sparkle", "奇遇预览（沙盒）", UITheme.V3_INK, func() -> void: random_event_picker_requested.emit())
	vb.add_child(_menu_event_picker_button)

	# 重置瓶子（沙盒模式，柔和对危险色）
	_reset_button = _make_menu_row("Btn_Reset", "clay_reset", "重置瓶子", UITheme.ERROR, _open_reset_confirm)
	vb.add_child(_reset_button)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.5)
	sep.color = Color(UITheme.CLAY_STROKE.r, UITheme.CLAY_STROKE.g, UITheme.CLAY_STROKE.b, 0.12)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sep)

	# 模式切换分段控件（探索模式 | 自由沙盒）
	var mode_seat := PanelContainer.new()
	mode_seat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mode_seat.add_theme_stylebox_override("panel", UITheme.style(Color(UITheme.CLAY_HONEY_L.r, UITheme.CLAY_HONEY_L.g, UITheme.CLAY_HONEY_L.b, 0.45), Color(0, 0, 0, 0), 19, 0, 0, 0))
	vb.add_child(mode_seat)
	var mode_pad := MarginContainer.new()
	mode_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mode_pad.add_theme_constant_override("margin_left", 3)
	mode_pad.add_theme_constant_override("margin_right", 3)
	mode_pad.add_theme_constant_override("margin_top", 3)
	mode_pad.add_theme_constant_override("margin_bottom", 3)
	mode_seat.add_child(mode_pad)
	var mode_box := HBoxContainer.new()
	mode_box.add_theme_constant_override("separation", 3)
	mode_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mode_pad.add_child(mode_box)

	_explore_mode_btn = Button.new()
	_explore_mode_btn.name = "Btn_ModeExplore"
	_explore_mode_btn.text = "探索模式"
	_explore_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_explore_mode_btn.custom_minimum_size = Vector2(0.0, 34.0)
	_explore_mode_btn.focus_mode = Control.FOCUS_NONE
	_explore_mode_btn.add_theme_font_override("font", _bold_font)
	_explore_mode_btn.add_theme_font_size_override("font_size", 14)
	_explore_mode_btn.pressed.connect(func() -> void:
		_close_more_menu()
		mode_switch_requested.emit(DraftManager.GameMode.EXPLORE)
	)
	mode_box.add_child(_explore_mode_btn)

	_sandbox_mode_btn = Button.new()
	_sandbox_mode_btn.name = "Btn_ModeSandbox"
	_sandbox_mode_btn.text = "自由沙盒"
	_sandbox_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sandbox_mode_btn.custom_minimum_size = Vector2(0.0, 34.0)
	_sandbox_mode_btn.focus_mode = Control.FOCUS_NONE
	_sandbox_mode_btn.add_theme_font_override("font", _bold_font)
	_sandbox_mode_btn.add_theme_font_size_override("font_size", 14)
	_sandbox_mode_btn.pressed.connect(func() -> void:
		_close_more_menu()
		mode_switch_requested.emit(DraftManager.GameMode.SANDBOX)
	)
	mode_box.add_child(_sandbox_mode_btn)


func _make_menu_row(node_name: String, icon_name: String, label_text: String, font_col: Color, on_pressed: Callable) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.custom_minimum_size = Vector2(0.0, 44.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	btn.tooltip_text = label_text
	btn.add_theme_stylebox_override("normal", UITheme.style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 16, 0, 0, 0))
	btn.add_theme_stylebox_override("hover", UITheme.style(Color(UITheme.CLAY_HONEY_L.r, UITheme.CLAY_HONEY_L.g, UITheme.CLAY_HONEY_L.b, 0.55), Color(0, 0, 0, 0), 16, 0, 0, 0))
	btn.add_theme_stylebox_override("pressed", UITheme.style(Color(UITheme.CLAY_HONEY.r, UITheme.CLAY_HONEY.g, UITheme.CLAY_HONEY.b, 0.5), Color(0, 0, 0, 0), 16, 0, 0, 0))
	UITheme.add_press_bounce(btn, 0.94)
	btn.pressed.connect(func() -> void:
		_close_more_menu()
		on_pressed.call()
	)

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 4)
	pad.add_theme_constant_override("margin_bottom", 4)
	btn.add_child(pad)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)

	var ic := UITheme.clay_icon(icon_name, 24.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", _bold_font)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", font_col)
	row.add_child(lbl)
	btn.set_meta("row_label", lbl)

	var chevron := Label.new()
	chevron.text = "›"
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chevron.add_theme_font_override("font", _bold_font)
	chevron.add_theme_font_size_override("font_size", 18)
	chevron.add_theme_color_override("font_color", Color(UITheme.V3_INK_SOFT.r, UITheme.V3_INK_SOFT.g, UITheme.V3_INK_SOFT.b, 0.6))
	row.add_child(chevron)
	return btn


func _build_ephemeral_toast() -> void:
	_ephemeral_toast = PanelContainer.new()
	_ephemeral_toast.name = "BriefStatusBubble"
	_ephemeral_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_ephemeral_toast.offset_left = -270.0
	_ephemeral_toast.offset_right = 270.0
	_ephemeral_toast.offset_top = 168.0
	_ephemeral_toast.offset_bottom = 208.0
	_ephemeral_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ephemeral_toast.visible = false
	_ephemeral_toast.add_theme_stylebox_override("panel", UITheme.v3_panel(20, true, 8))
	add_child(_ephemeral_toast)

	_ephemeral_label = Label.new()
	_ephemeral_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ephemeral_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ephemeral_label.clip_text = true
	_ephemeral_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_ephemeral_label.custom_minimum_size = Vector2(500.0, 0.0)
	_ephemeral_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ephemeral_label.add_theme_font_override("font", _cjk_font)
	_ephemeral_label.add_theme_font_size_override("font_size", 15)
	_ephemeral_label.add_theme_color_override("font_color", UITheme.V3_INK)
	_ephemeral_toast.add_child(_ephemeral_label)


func _build_rotate_hint() -> void:
	_rotate_hint_box = VBoxContainer.new()
	_rotate_hint_box.name = "RotateHintBox"
	_rotate_hint_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_rotate_hint_box.offset_top = -256.0
	_rotate_hint_box.offset_bottom = -188.0
	_rotate_hint_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_rotate_hint_box.add_theme_constant_override("separation", 5)
	_rotate_hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rotate_hint_box)

	var pill_center := CenterContainer.new()
	pill_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rotate_hint_box.add_child(pill_center)

	var hint_pill := PanelContainer.new()
	hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_pill.add_theme_stylebox_override(
		"panel",
		UITheme.style(Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.72), Color(1.0, 250.0 / 255.0, 240.0 / 255.0, 0.70), 16, 1, 0, 6, 0.12, 2.0)
	)
	pill_center.add_child(hint_pill)

	var h_pad := MarginContainer.new()
	h_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h_pad.add_theme_constant_override("margin_left", 14)
	h_pad.add_theme_constant_override("margin_right", 14)
	h_pad.add_theme_constant_override("margin_top", 4)
	h_pad.add_theme_constant_override("margin_bottom", 4)
	hint_pill.add_child(h_pad)

	var hint_row := HBoxContainer.new()
	hint_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hint_row.add_theme_constant_override("separation", 6)
	hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h_pad.add_child(hint_row)

	var hand_ic := UITheme.make_icon_rect("", Vector2(26.0, 19.0), "res://assets/icons/ui_hand_swipe.svg")
	hand_ic.modulate = UITheme.V3_INK
	hint_row.add_child(hand_ic)

	var hint_lbl := Label.new()
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_lbl.text = "单指旋转 · 双指缩放与平移"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.add_theme_font_override("font", _cjk_font)
	hint_lbl.add_theme_font_size_override("font_size", 14)
	hint_lbl.add_theme_color_override("font_color", Color(UITheme.V3_INK.r, UITheme.V3_INK.g, UITheme.V3_INK.b, 0.86))
	hint_row.add_child(hint_lbl)


func _build_reset_confirm_modal() -> void:
	_reset_layer = CanvasLayer.new()
	_reset_layer.name = "ResetConfirmLayer"
	_reset_layer.layer = 100
	add_child(_reset_layer)

	_reset_backdrop = Panel.new()
	_reset_backdrop.name = "ResetConfirmBackdrop"
	_reset_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reset_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_reset_backdrop.visible = false
	_reset_backdrop.add_theme_stylebox_override("panel", UITheme.modal_backdrop())
	_reset_backdrop.gui_input.connect(_on_reset_backdrop_gui_input)
	_reset_layer.add_child(_reset_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_reset_backdrop.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540.0, 0.0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", UITheme.v3_panel(34, true, 18))
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	# 顶部圆形提示图标（柔和对危险容器色 + 粘土重置图标）
	var icon_center := CenterContainer.new()
	icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(icon_center)
	var icon_circle := UITheme.icon_bubble(60.0, Color(UITheme.CLAY_TERRA_L.r, UITheme.CLAY_TERRA_L.g, UITheme.CLAY_TERRA_L.b, 0.85), Color(UITheme.CLAY_TERRA.r, UITheme.CLAY_TERRA.g, UITheme.CLAY_TERRA.b, 0.6), 2)
	icon_center.add_child(icon_circle)
	var icon_inner := CenterContainer.new()
	icon_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_circle.add_child(icon_inner)
	icon_inner.add_child(UITheme.clay_icon("clay_reset", 32.0))

	var title := Label.new()
	title.text = "重置当前生态瓶？"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", _bold_font)
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", UITheme.V3_INK)
	vbox.add_child(title)

	var desc := Label.new()
	desc.text = "将清空当前瓶内所有物件与地形高度，已解锁的生态图鉴会完整保留。"
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_override("font", _cjk_font)
	desc.add_theme_font_size_override("font_size", 15)
	desc.add_theme_color_override("font_color", UITheme.V3_INK_SOFT)
	vbox.add_child(desc)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "再想想"
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.custom_minimum_size = Vector2(0.0, 50.0)
	UITheme.apply_clay_secondary(cancel_btn, 17, 25, UITheme.V3_INK)
	UITheme.add_press_bounce(cancel_btn, 0.94)
	cancel_btn.pressed.connect(_close_reset_confirm)
	btn_row.add_child(cancel_btn)

	var confirm_btn := Button.new()
	confirm_btn.text = "确认重置"
	confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_btn.custom_minimum_size = Vector2(0.0, 50.0)
	confirm_btn.focus_mode = Control.FOCUS_NONE
	confirm_btn.add_theme_font_override("font", _bold_font)
	confirm_btn.add_theme_font_size_override("font_size", 17)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		confirm_btn.add_theme_color_override(key, Color("#FFFDF8"))
	confirm_btn.add_theme_stylebox_override("normal", UITheme.style(Color("#E39A84"), Color(1.0, 250.0 / 255.0, 240.0 / 255.0, 0.6), 25, 2, 4, 8, 0.24, 4.0))
	confirm_btn.add_theme_stylebox_override("hover", UITheme.style(Color("#EBA992"), Color(1.0, 250.0 / 255.0, 240.0 / 255.0, 0.75), 25, 2, 4, 10, 0.28, 4.0))
	confirm_btn.add_theme_stylebox_override("pressed", UITheme.style(UITheme.CLAY_TERRA, Color("#C97762"), 25, 2, 1, 3, 0.16, 2.0))
	UITheme.add_press_bounce(confirm_btn, 0.94)
	confirm_btn.pressed.connect(_on_reset_confirm_pressed)
	btn_row.add_child(confirm_btn)


func _open_reset_confirm() -> void:
	if _reset_backdrop != null:
		_reset_backdrop.visible = true
		_reset_backdrop.modulate = Color(1, 1, 1, 0)
		var tw: Tween = _reset_backdrop.create_tween()
		tw.tween_property(_reset_backdrop, "modulate:a", 1.0, 0.18)


func _close_reset_confirm() -> void:
	if _reset_backdrop != null:
		_reset_backdrop.visible = false


func _on_reset_confirm_pressed() -> void:
	_close_reset_confirm()
	reset_confirmed.emit()


func _on_reset_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_close_reset_confirm()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_close_reset_confirm()


func _build_photo_hint() -> void:
	_photo_hint_panel = PanelContainer.new()
	_photo_hint_panel.name = "PhotoModeHint"
	_photo_hint_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_photo_hint_panel.offset_left = -230.0
	_photo_hint_panel.offset_right = 230.0
	_photo_hint_panel.offset_top = -90.0
	_photo_hint_panel.offset_bottom = -44.0
	_photo_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo_hint_panel.visible = false
	_photo_hint_panel.add_theme_stylebox_override(
		"panel",
		UITheme.style(Color(0.25, 0.24, 0.22, 0.68), Color(UITheme.CREAM_BRIGHT.r, UITheme.CREAM_BRIGHT.g, UITheme.CREAM_BRIGHT.b, 0.24), 23, 1, 2, 6, 0.18, 3.0)
	)
	add_child(_photo_hint_panel)

	var lbl := Label.new()
	lbl.text = "纯净拍照模式 · 轻点屏幕退出" if UITheme.is_mobile_touch() else "纯净拍照模式 · 轻点屏幕或按 ESC 退出"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", _cjk_font)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", UITheme.CREAM_BRIGHT)
	_photo_hint_panel.add_child(lbl)


func _show_photo_hint() -> void:
	if _photo_hint_panel == null:
		return
	if _photo_hint_tween != null and _photo_hint_tween.is_valid():
		_photo_hint_tween.kill()
	_photo_hint_panel.visible = true
	_photo_hint_panel.modulate = Color(1, 1, 1, 0.0)
	_photo_hint_tween = create_tween()
	_photo_hint_tween.tween_property(_photo_hint_panel, "modulate:a", 1.0, 0.20)
	_photo_hint_tween.tween_interval(1.6)
	_photo_hint_tween.tween_property(_photo_hint_panel, "modulate:a", 0.0, 0.35)
	_photo_hint_tween.tween_callback(func() -> void: _photo_hint_panel.visible = false)


func _hide_photo_hint_immediately() -> void:
	if _photo_hint_tween != null and _photo_hint_tween.is_valid():
		_photo_hint_tween.kill()
	if _photo_hint_panel != null:
		_photo_hint_panel.visible = false
