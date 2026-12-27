class_name CodexPopupUI
extends Control

## 生态图鉴弹窗与新发现治愈风轻提示条（对齐 docs/ui_redesign/stitch_v2 的 CodexModalV2）
## - 居中奶油毛玻璃弹窗：顶部纸胶带 + 标题 / 收集百分比胶囊 + 蜂蜜金进度条 + 筛选胶囊（全部 / 已发现 / 未发现）
## - 双列手账卡片网格：已发现卡（柔和圆徽图标 + 类型标签 + 名称 + 描述 + 配方）、未发现卡（米灰底 + 锁徽 + 线索）
## - 顶部蜂蜜金描边胶囊 Toast，支持连锁反应排队逐条显示；拍照模式可挂起
## - 入口按钮统一由 TopBarUI 托管

signal codex_opened()
signal codex_closed()

const FILTER_ALL: String = "all"
const FILTER_UNLOCKED: String = "unlocked"
const FILTER_LOCKED: String = "locked"

var _item_database: ItemDatabase = null
var _reaction_engine: ReactionEngine = null
var _feedback_manager: FeedbackManager = null
var _cjk_font: SystemFont = null
var _bold_font: SystemFont = null

# 新发现轻提示条（Toast）
var _toast_panel: PanelContainer = null
var _toast_title_label: Label = null
var _toast_desc_label: Label = null
var _toast_queue: Array[Dictionary] = []
var _active_toast_item: Dictionary = {}
var _is_showing_toast: bool = false
var _toast_suppressed: bool = false
var _toast_tween: Tween = null

# 居中图鉴弹窗
var _modal_backdrop: Panel = null
var _modal_progress_label: Label = null
var _modal_pct_label: Label = null
var _modal_progress_bar: ProgressBar = null
var _entries_vbox: VBoxContainer = null
var _cards_grid: GridContainer = null
var _filter_mode: String = FILTER_ALL
var _filter_buttons: Dictionary = {} # mode -> Button
var _filter_labels: Dictionary = {} # mode -> Label
var _footer_hint_label: Label = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cjk_font = UITheme.font()
	_bold_font = UITheme.font_bold()
	_build_toast_banner()
	_build_modal_popup()


func setup(item_db: ItemDatabase, rx_engine: ReactionEngine, fb_manager: FeedbackManager) -> void:
	_item_database = item_db
	_reaction_engine = rx_engine
	_feedback_manager = fb_manager
	refresh_codex()


## 刷新弹窗内全部条目与进度计数
func refresh_codex() -> void:
	if _reaction_engine == null:
		return

	var unlocked: int = _reaction_engine.get_unlocked_count()
	var total: int = _reaction_engine.get_total_count()
	var locked: int = maxi(0, total - unlocked)
	var pct: int = int(roundf(float(unlocked) * 100.0 / float(maxi(1, total))))

	if _modal_progress_label != null:
		_modal_progress_label.text = "已收集生态组合 %d / %d" % [unlocked, total]
	if _modal_pct_label != null:
		_modal_pct_label.text = "✦ %d%%" % pct
	if _modal_progress_bar != null:
		_modal_progress_bar.max_value = float(maxi(1, total))
		_modal_progress_bar.value = float(unlocked)
	if _filter_labels.has(FILTER_ALL):
		(_filter_labels[FILTER_ALL] as Label).text = "全部 %d" % total
	if _filter_labels.has(FILTER_UNLOCKED):
		(_filter_labels[FILTER_UNLOCKED] as Label).text = "已发现 %d" % unlocked
	if _filter_labels.has(FILTER_LOCKED):
		(_filter_labels[FILTER_LOCKED] as Label).text = "未发现 %d" % locked

	_refresh_filter_styles()
	_rebuild_codex_cards()


func set_filter(mode: String) -> void:
	if mode != FILTER_ALL and mode != FILTER_UNLOCKED and mode != FILTER_LOCKED:
		return
	_filter_mode = mode
	if _feedback_manager != null:
		_feedback_manager.play_ui_click()
	_refresh_filter_styles()
	_rebuild_codex_cards()


func get_filter() -> String:
	return _filter_mode


## 排队显示新生态发现轻提示条（连锁反应连续解锁时逐条优雅弹出）
func show_unlock_toast(reaction_data: Dictionary, unlocked_count: int, total_count: int) -> void:
	refresh_codex()
	_toast_queue.append({
		"reaction": reaction_data.duplicate(true),
		"unlocked": unlocked_count,
		"total": total_count,
	})
	if not _is_showing_toast and not _toast_suppressed:
		_pop_next_toast()


## 拍照模式下隐藏当前提示条并挂起队列，退出拍照后自动恢复播放
func set_toast_suppressed(suppressed: bool) -> void:
	if _toast_suppressed == suppressed:
		return
	_toast_suppressed = suppressed
	if suppressed:
		if _toast_tween != null and _toast_tween.is_valid():
			_toast_tween.kill()
		if _is_showing_toast and not _active_toast_item.is_empty():
			_toast_queue.push_front(_active_toast_item)
			_active_toast_item = {}
		_is_showing_toast = false
		if _toast_panel != null:
			_toast_panel.visible = false
	else:
		if not _is_showing_toast and not _toast_queue.is_empty():
			_pop_next_toast()


func is_toast_visible() -> bool:
	return _toast_panel != null and _toast_panel.visible


func is_open() -> bool:
	return _modal_backdrop != null and _modal_backdrop.visible


func open_modal() -> void:
	if _modal_backdrop == null:
		return
	refresh_codex()
	_modal_backdrop.visible = true
	if _feedback_manager != null:
		_feedback_manager.play_ui_click()
	codex_opened.emit()


func close_modal() -> void:
	if _modal_backdrop == null or not _modal_backdrop.visible:
		return
	_modal_backdrop.visible = false
	if _feedback_manager != null:
		_feedback_manager.play_ui_click()
	codex_closed.emit()


func get_ui_blockers() -> Array[Control]:
	var blockers: Array[Control] = []
	if _modal_backdrop != null:
		blockers.append(_modal_backdrop)
	return blockers


func _pop_next_toast() -> void:
	if _toast_suppressed or _toast_queue.is_empty():
		_is_showing_toast = false
		_active_toast_item = {}
		return

	_is_showing_toast = true
	var item: Dictionary = _toast_queue.pop_front() as Dictionary
	_active_toast_item = item
	var rx: Dictionary = item["reaction"] as Dictionary
	var unlocked: int = int(item.get("unlocked", 0))
	var total: int = int(item.get("total", 0))

	var title: String = str(rx.get("codex_title", "新生态发现"))
	var desc: String = str(rx.get("codex_desc", ""))

	_toast_title_label.text = "✦ 新生态发现 · %s  (%d/%d)" % [title, unlocked, total]
	_toast_desc_label.text = desc

	if _feedback_manager != null:
		_feedback_manager.play_sfx("codex_unlock")

	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()

	_toast_panel.visible = true
	_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast_panel.offset_top = 198.0
	_toast_panel.offset_bottom = 276.0

	# 保持默认串行模式，每个阶段的同级动画显式使用 parallel()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_toast_tween.parallel().tween_property(_toast_panel, "offset_top", 214.0, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.parallel().tween_property(_toast_panel, "offset_bottom", 292.0, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_toast_tween.tween_interval(2.8)

	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_toast_tween.parallel().tween_property(_toast_panel, "offset_top", 200.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_toast_tween.parallel().tween_property(_toast_panel, "offset_bottom", 278.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	_toast_tween.tween_callback(_on_toast_finished)


func _on_toast_finished() -> void:
	_active_toast_item = {}
	_toast_panel.visible = false
	_pop_next_toast()


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			close_modal()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			close_modal()


func _build_toast_banner() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "CodexToastBanner"
	_toast_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_panel.offset_left = 28.0
	_toast_panel.offset_right = -28.0
	_toast_panel.offset_top = 214.0
	_toast_panel.offset_bottom = 292.0
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	_toast_panel.add_theme_stylebox_override(
		"panel",
		UITheme.style(Color(UITheme.CREAM_BRIGHT.r, UITheme.CREAM_BRIGHT.g, UITheme.CREAM_BRIGHT.b, 0.97), UITheme.HONEY, 28, 2, 4, 10, 0.20, 4.0)
	)
	add_child(_toast_panel)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	_toast_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	margin.add_child(vbox)

	_toast_title_label = Label.new()
	_toast_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_title_label.add_theme_font_override("font", _bold_font)
	_toast_title_label.add_theme_font_size_override("font_size", 17)
	_toast_title_label.add_theme_color_override("font_color", UITheme.INK)
	vbox.add_child(_toast_title_label)

	_toast_desc_label = Label.new()
	_toast_desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_desc_label.add_theme_font_override("font", _cjk_font)
	_toast_desc_label.add_theme_font_size_override("font_size", 13)
	_toast_desc_label.add_theme_color_override("font_color", UITheme.INK_SOFT)
	vbox.add_child(_toast_desc_label)


func _build_modal_popup() -> void:
	_modal_backdrop = Panel.new()
	_modal_backdrop.name = "CodexModalBackdrop"
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.visible = false
	_modal_backdrop.add_theme_stylebox_override("panel", UITheme.modal_backdrop())
	_modal_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_modal_backdrop.add_child(center)

	var card := PanelContainer.new()
	card.name = "CodexCard"
	card.custom_minimum_size = UITheme.clamp_modal_size(get_viewport(), Vector2(672.0, 880.0))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", UITheme.v2_modal_panel(34))
	center.add_child(card)
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.size_changed.connect(func() -> void:
			if is_instance_valid(card):
				card.custom_minimum_size = UITheme.clamp_modal_size(get_viewport(), Vector2(672.0, 880.0))
		)

	# 顶部纸胶带小装饰
	var tape_center := CenterContainer.new()
	tape_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	tape_center.offset_top = -10.0
	tape_center.offset_bottom = 10.0
	tape_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(tape_center)
	var tape := UITheme.washi_tape(UITheme.WASHI_HONEY, 108.0, 18.0)
	tape.rotation_degrees = -1.0
	tape_center.add_child(tape)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 20)
	card.add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	margin.add_child(root_vbox)

	# 弹窗标题栏
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root_vbox.add_child(header)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 5)
	header.add_child(title_col)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	title_col.add_child(title_row)

	var title_lbl := Label.new()
	title_lbl.text = "生态瓶图鉴"
	title_lbl.add_theme_font_override("font", _bold_font)
	title_lbl.add_theme_font_size_override("font_size", 27)
	title_lbl.add_theme_color_override("font_color", UITheme.INK)
	title_row.add_child(title_lbl)

	var pct_pill := UITheme.pill("✦ 0%", UITheme.HIGHLIGHT, UITheme.HONEY_DARK, 12, UITheme.HONEY, 1, 10, 3)
	_modal_pct_label = UITheme.pill_text(pct_pill)
	title_row.add_child(pct_pill)

	_modal_progress_label = Label.new()
	_modal_progress_label.text = "已收集生态组合 0 / 14"
	_modal_progress_label.add_theme_font_override("font", _cjk_font)
	_modal_progress_label.add_theme_font_size_override("font_size", 14)
	_modal_progress_label.add_theme_color_override("font_color", UITheme.INK_SOFT)
	title_col.add_child(_modal_progress_label)

	# 收集进度条（蜂蜜金胶囊）
	_modal_progress_bar = ProgressBar.new()
	_modal_progress_bar.name = "CodexProgress"
	_modal_progress_bar.custom_minimum_size = Vector2(0.0, 12.0)
	_modal_progress_bar.max_value = 14.0
	_modal_progress_bar.value = 0.0
	_modal_progress_bar.show_percentage = false
	_modal_progress_bar.add_theme_stylebox_override("background", UITheme.style(UITheme.SURFACE_HIGH, Color(0, 0, 0, 0), 6, 0, 0, 0, 0.0, 0.0))
	_modal_progress_bar.add_theme_stylebox_override("fill", UITheme.style(UITheme.HONEY, Color(0, 0, 0, 0), 6, 0, 0, 0, 0.0, 0.0))
	title_col.add_child(_modal_progress_bar)

	var close_btn := Button.new()
	close_btn.name = "Btn_CodexClose"
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(46.0, 46.0)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_override("font", _bold_font)
	close_btn.add_theme_font_size_override("font_size", 19)
	close_btn.add_theme_color_override("font_color", UITheme.INK)
	close_btn.add_theme_color_override("font_hover_color", UITheme.INK)
	close_btn.add_theme_color_override("font_pressed_color", UITheme.INK)
	close_btn.add_theme_stylebox_override("normal", UITheme.style(UITheme.CREAM_BRIGHT, UITheme.OUTLINE_VARIANT, 23, 2, 2, 4, 0.12, 2.0))
	close_btn.add_theme_stylebox_override("hover", UITheme.circle_hover())
	close_btn.add_theme_stylebox_override("pressed", UITheme.circle_pressed())
	close_btn.pressed.connect(close_modal)
	header.add_child(close_btn)

	# 筛选胶囊行
	var filter_row := HBoxContainer.new()
	filter_row.name = "CodexFilterRow"
	filter_row.add_theme_constant_override("separation", 8)
	root_vbox.add_child(filter_row)
	for mode: String in [FILTER_ALL, FILTER_UNLOCKED, FILTER_LOCKED]:
		var chip := Button.new()
		chip.name = "Btn_CodexFilter_%s" % mode
		chip.focus_mode = Control.FOCUS_NONE
		chip.text = ""
		chip.custom_minimum_size = Vector2(128.0, 40.0)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.pressed.connect(set_filter.bind(mode))
		filter_row.add_child(chip)

		var chip_lbl := Label.new()
		chip_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		chip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip_lbl.add_theme_font_override("font", _bold_font)
		chip_lbl.add_theme_font_size_override("font_size", 14)
		chip_lbl.text = "全部 0"
		chip.add_child(chip_lbl)
		_filter_buttons[mode] = chip
		_filter_labels[mode] = chip_lbl
	var filter_spacer := Control.new()
	filter_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_row.add_child(filter_spacer)

	# 双列卡片滚动网格
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	root_vbox.add_child(scroll)

	_entries_vbox = VBoxContainer.new()
	_entries_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_entries_vbox)

	_cards_grid = GridContainer.new()
	_cards_grid.name = "CodexCardsGrid"
	_cards_grid.columns = 2
	_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_grid.add_theme_constant_override("h_separation", 12)
	_cards_grid.add_theme_constant_override("v_separation", 12)
	_entries_vbox.add_child(_cards_grid)

	# 底部滚动暗示与治愈提示
	var footer_divider := ColorRect.new()
	footer_divider.custom_minimum_size = Vector2(0.0, 1.0)
	footer_divider.color = Color(UITheme.OUTLINE_VARIANT.r, UITheme.OUTLINE_VARIANT.g, UITheme.OUTLINE_VARIANT.b, 0.7)
	footer_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(footer_divider)

	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 8)
	root_vbox.add_child(footer_row)

	var footer_hint := Label.new()
	footer_hint.text = "轻轻点亮每一个生态奇迹 ✦"
	footer_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_hint.add_theme_font_override("font", _cjk_font)
	footer_hint.add_theme_font_size_override("font_size", 12)
	footer_hint.add_theme_color_override("font_color", UITheme.INK)
	footer_row.add_child(footer_hint)

	_footer_hint_label = Label.new()
	_footer_hint_label.text = "向下滑动查看更多 ↓"
	_footer_hint_label.add_theme_font_override("font", _cjk_font)
	_footer_hint_label.add_theme_font_size_override("font_size", 12)
	_footer_hint_label.add_theme_color_override("font_color", UITheme.MUTED)
	footer_row.add_child(_footer_hint_label)


func _refresh_filter_styles() -> void:
	for mode_var: Variant in _filter_buttons.keys():
		var mode: String = str(mode_var)
		var btn: Button = _filter_buttons[mode] as Button
		var lbl: Label = _filter_labels[mode] as Label
		var selected: bool = mode == _filter_mode
		if selected:
			btn.add_theme_stylebox_override("normal", UITheme.style(UITheme.CREAM_BRIGHT, UITheme.HONEY, 20, 2, 3, 4, 0.14, 2.0))
			btn.add_theme_stylebox_override("hover", UITheme.style(UITheme.CREAM_BRIGHT, UITheme.HONEY, 20, 2, 3, 6, 0.16, 2.0))
			btn.add_theme_stylebox_override("pressed", UITheme.style(UITheme.HIGHLIGHT, UITheme.HONEY_DARK, 20, 2, 1, 2, 0.10, 1.0))
			lbl.add_theme_color_override("font_color", UITheme.HONEY_DARK)
		else:
			btn.add_theme_stylebox_override("normal", UITheme.style(UITheme.SURFACE_LOW, UITheme.OUTLINE_VARIANT, 20, 1, 2, 0, 0.0, 0.0))
			btn.add_theme_stylebox_override("hover", UITheme.style(UITheme.SURFACE_LOWEST, UITheme.OUTLINE, 20, 1, 2, 3, 0.10, 2.0))
			btn.add_theme_stylebox_override("pressed", UITheme.style(UITheme.SURFACE, UITheme.OUTLINE, 20, 1, 1, 0, 0.0, 0.0))
			lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)


func _rebuild_codex_cards() -> void:
	if _cards_grid == null or _reaction_engine == null:
		return

	for child: Node in _cards_grid.get_children():
		_cards_grid.remove_child(child)
		child.queue_free()

	for rx: Dictionary in _reaction_engine.get_all_reactions():
		var rx_id: String = str(rx.get("id", ""))
		var unlocked: bool = _reaction_engine.is_unlocked(rx_id)
		if _filter_mode == FILTER_UNLOCKED and not unlocked:
			continue
		if _filter_mode == FILTER_LOCKED and unlocked:
			continue
		_cards_grid.add_child(_create_codex_entry_card(rx, unlocked))


func _create_codex_entry_card(rx: Dictionary, unlocked: bool) -> PanelContainer:
	var rule_type: String = str(rx.get("rule_type", "adjacency"))
	var result_id: String = str(rx.get("result_id", ""))
	var target_id: String = str(rx.get("target_item", ""))
	var neighbor_id: String = str(rx.get("required_neighbor", ""))
	var action: String = str(rx.get("action", ""))

	var result_color: Color = Color("#C9C2B8")
	var target_name: String = target_id
	var neighbor_name: String = neighbor_id
	var result_name: String = result_id
	if _item_database != null:
		result_color = _item_database.get_item_color(result_id)
		target_name = _item_database.get_item_name(target_id)
		if not neighbor_id.is_empty():
			neighbor_name = _item_database.get_item_name(neighbor_id)
		result_name = _item_database.get_item_name(result_id)

	var tag_text: String = "伴生出"
	if rule_type == "cluster_merge":
		tag_text = "合体奇观"
	elif rule_type == "moisture_hybrid":
		tag_text = "杂交"
	elif rule_type == "cross_layer":
		tag_text = "跨层感应"
	elif action == "transform":
		tag_text = "演变为"

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(286.0, 0.0)
	if unlocked:
		card.add_theme_stylebox_override("panel", UITheme.style(Color("#FFFDF8"), UITheme.CREAM_BRIGHT, 24, 2, 4, 8, 0.11, 3.0))
	else:
		card.add_theme_stylebox_override("panel", UITheme.dashed_card(24, Color(0.96, 0.93, 0.88, 0.72)))

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	margin.add_child(vb)

	# 顶行：柔和圆徽图标 + 类型标签
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	vb.add_child(top_row)

	var icon_box := Control.new()
	icon_box.custom_minimum_size = Vector2(44.0, 44.0)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(icon_box)

	if unlocked:
		var clay_tex: Texture2D = UITheme.load_clay_icon("clay_item_%s" % result_id)
		var tex_ok: bool = clay_tex != null
		if not tex_ok:
			var icon_path: String = "res://assets/icons/icon_%s.png" % result_id
			if ResourceLoader.exists(icon_path):
				var tex: Resource = ResourceLoader.load(icon_path)
				if tex is Texture2D:
					tex_ok = true
					clay_tex = tex as Texture2D
		if tex_ok:
			var bubble := UITheme.icon_bubble(44.0, _codex_badge_bg(rule_type, action), Color(0, 0, 0, 0), 0)
			bubble.set_anchors_preset(Control.PRESET_FULL_RECT)
			icon_box.add_child(bubble)
			var bc := CenterContainer.new()
			bc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bubble.add_child(bc)
			var tr := TextureRect.new()
			tr.custom_minimum_size = Vector2(34.0, 34.0)
			tr.texture = clay_tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bc.add_child(tr)
		else:
			_add_codex_badge(icon_box, _codex_badge_bg(rule_type, action), "✦")
	else:
		_add_codex_badge(icon_box, UITheme.SURFACE_HIGH, "lock")

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(top_spacer)

	var tag_col: Color = UITheme.LEAF_CONTAINER
	var tag_font_col: Color = UITheme.LEAF_ON_CONTAINER
	if not unlocked:
		tag_col = UITheme.SURFACE_HIGH
		tag_font_col = UITheme.INK_SOFT
	elif rule_type == "cluster_merge" or rule_type == "moisture_hybrid":
		tag_col = UITheme.HIGHLIGHT
		tag_font_col = UITheme.HONEY_DARK
	elif rule_type == "cross_layer":
		tag_col = UITheme.WATER_CONTAINER
		tag_font_col = UITheme.WATER_ON_CONTAINER
	elif action == "transform":
		tag_col = UITheme.HIGHLIGHT
		tag_font_col = UITheme.HONEY_DARK

	var tag_panel := UITheme.pill(tag_text if unlocked else "未发现", tag_col, tag_font_col, 12, Color(0, 0, 0, 0), 0, 10, 3)
	top_row.add_child(tag_panel)

	# 标题
	var title_lbl := Label.new()
	title_lbl.add_theme_font_override("font", _bold_font)
	title_lbl.add_theme_font_size_override("font_size", 18)
	if unlocked:
		title_lbl.text = str(rx.get("codex_title", result_name))
		title_lbl.add_theme_color_override("font_color", UITheme.INK)
	else:
		title_lbl.text = "？？？"
		title_lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)
	vb.add_child(title_lbl)

	if unlocked:
		# 描述
		var desc_lbl := Label.new()
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_override("font", _cjk_font)
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.text = str(rx.get("codex_desc", ""))
		desc_lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)
		vb.add_child(desc_lbl)

		# 配方
		var recipe_lbl := Label.new()
		recipe_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		recipe_lbl.add_theme_font_override("font", _cjk_font)
		recipe_lbl.add_theme_font_size_override("font_size", 12)
		match rule_type:
			"cluster_merge":
				var cnt: int = int(rx.get("min_connected_count", 3))
				recipe_lbl.text = "%d 格相连「%s」→ 合体奇观「%s」" % [cnt, target_name, result_name]
			"moisture_hybrid":
				var min_m: int = int(rx.get("min_moisture", 80))
				recipe_lbl.text = "%s + %s（湿润≥%d%%）→ 杂交「%s」" % [target_name, neighbor_name, min_m, result_name]
			"cross_layer":
				var layer_label: String = "地下层" if int(rx.get("target_layer", 0)) < 0 else "云端层"
				recipe_lbl.text = "%s「%s」跨层感应地表 → 迎来「%s」" % [layer_label, target_name, result_name]
			_:
				var verb: String = "演变为" if action == "transform" else "伴生出"
				var req_ov: String = str(rx.get("required_overlay_on_target", ""))
				if not req_ov.is_empty() and _item_database != null:
					recipe_lbl.text = "%s(%s) + %s → %s「%s」" % [target_name, _item_database.get_item_name(req_ov), neighbor_name, verb, result_name]
				else:
					recipe_lbl.text = "%s + %s → %s「%s」" % [target_name, neighbor_name, verb, result_name]
		recipe_lbl.add_theme_color_override("font_color", UITheme.HONEY_DARK)
		vb.add_child(recipe_lbl)
	else:
		# 线索
		var clue_lbl := Label.new()
		clue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		clue_lbl.add_theme_font_override("font", _cjk_font)
		clue_lbl.add_theme_font_size_override("font_size", 13)
		match rule_type:
			"cluster_merge":
				clue_lbl.text = "线索：尝试把 3 个「%s」连成一片" % target_name
			"moisture_hybrid":
				clue_lbl.text = "线索：让「%s」与同伴相邻并保持湿润" % target_name
			"cross_layer":
				clue_lbl.text = "线索：解锁上下层后留意「%s」与地表的呼应" % target_name
			_:
				clue_lbl.text = "线索：尝试让「%s」与其他元素相邻" % target_name
		clue_lbl.add_theme_color_override("font_color", UITheme.INK)
		vb.add_child(clue_lbl)

	return card


func _codex_badge_bg(rule_type: String, action: String) -> Color:
	if rule_type == "cross_layer":
		return Color("#D9ECF3")
	if rule_type == "cluster_merge" or rule_type == "moisture_hybrid" or action == "transform":
		return Color("#F8E7C4")
	return Color("#E3EFDA")


func _add_codex_badge(parent: Control, color: Color, symbol: String) -> void:
	var badge := PanelContainer.new()
	badge.set_anchors_preset(Control.PRESET_FULL_RECT)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", UITheme.style(color, Color(0, 0, 0, 0), 22, 0, 0, 2, 0.10, 1.0))
	parent.add_child(badge)
	if symbol == "lock":
		var lc := CenterContainer.new()
		lc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(lc)
		lc.add_child(UITheme.clay_icon("clay_lock", 22.0))
		return
	var lbl := Label.new()
	lbl.text = symbol
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 19)
	lbl.add_theme_color_override("font_color", UITheme.HONEY_DARK if symbol == "✦" else UITheme.INK_SOFT)
	badge.add_child(lbl)
