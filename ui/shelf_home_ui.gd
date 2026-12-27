class_name ShelfHomeUI
extends Control

## v2 阳光窗台“博古架”主页与“森林小铺”弹窗（对齐 docs/ui_redesign/stitch_v2 的 ShelfHomeV2）：
## - 顶部等级胶囊 + 露珠胶囊；双标签页：珍藏博古架 / 森林小铺
## - 3×2 窗台展位：已珍藏瓶（奶油手账卡 + 瓶身圆徽 + 活力胶囊 + 露珠收获 + 进入编辑），
##   空展位（米灰底 + 圆形 ＋ 占位），最新珍藏的瓶带「当前展示」蜂蜜金角标
## - 集成森林小铺：用微光露珠购买零食、解锁午后茶杯 / 双室药水瓶与京都樱花主题包
## - 底部主按钮「进入编辑」+ 次按钮「返回瓶中」

signal shelf_dew_collect_requested(slot_index: int)
signal shelf_bottle_open_requested(slot_index: int)
signal shop_purchase_requested(catalog_id: String)
signal bottle_switch_requested(bottle_id: String)
signal theme_apply_requested(theme_id: String)

var _shelf_manager: ShelfManager = null
var _economy_manager: EconomyManager = null
var _cjk_font: SystemFont = null
var _bold_font: SystemFont = null

var _backdrop: Panel = null
var _dew_header_lbl: Label = null
var _sub_header_lbl: Label = null
var _level_pill_label: Label = null
var _tab_shelf_btn: Button = null
var _tab_shop_btn: Button = null
var _shelf_view: Control = null
var _shelf_grid: GridContainer = null
var _shop_view: Control = null
var _shop_vbox: VBoxContainer = null
var _footer_edit_btn: Button = null
var _active_tab: int = 0 # 0 = shelf, 1 = shop


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cjk_font = UITheme.font()
	_bold_font = UITheme.font_bold()
	_build_ui()


func setup(shelf_mgr: ShelfManager, eco_mgr: EconomyManager) -> void:
	_shelf_manager = shelf_mgr
	_economy_manager = eco_mgr


func open_modal(initial_tab: int = 0) -> void:
	if _backdrop == null:
		return
	if _shelf_manager != null:
		_shelf_manager.refresh_passive_dew()
	_switch_tab(initial_tab)
	_backdrop.visible = true


func close_modal() -> void:
	if _backdrop != null:
		_backdrop.visible = false


func is_open() -> bool:
	return _backdrop != null and _backdrop.visible


func refresh_all() -> void:
	if _dew_header_lbl != null and _economy_manager != null:
		_dew_header_lbl.text = "◆ %d 露珠" % _economy_manager.dew
	var slots: Array[Dictionary] = _shelf_manager.get_slots() if _shelf_manager != null else []
	var total_level: int = 0
	var total_vit: int = 0
	for slot: Dictionary in slots:
		total_level += int(slot.get("level", 1))
		total_vit += int(slot.get("vitality", 0))
	var avg_level: int = maxi(1, int(roundf(float(total_level) / float(maxi(1, slots.size())))))
	if _level_pill_label != null:
		_level_pill_label.text = "★ Lv.%d" % avg_level
	if _sub_header_lbl != null:
		_sub_header_lbl.text = "珍藏 %d / %d · 活力 %d" % [
			slots.size(),
			ShelfManager.MAX_SLOTS,
			total_vit,
		]
	if _footer_edit_btn != null:
		var has_bottle: bool = not slots.is_empty()
		_footer_edit_btn.disabled = not has_bottle
		if has_bottle:
			UITheme.apply_clay_primary(_footer_edit_btn, 17, 26)
		else:
			UITheme.apply_clay_primary(_footer_edit_btn, 17, 26)
			_footer_edit_btn.add_theme_color_override("font_disabled_color", UITheme.INK_SOFT)
			var dis: StyleBoxFlat = UITheme.clay_disabled(26)
			_footer_edit_btn.add_theme_stylebox_override("normal", dis)
			_footer_edit_btn.add_theme_stylebox_override("hover", dis)
			_footer_edit_btn.add_theme_stylebox_override("pressed", dis)
			_footer_edit_btn.add_theme_stylebox_override("disabled", dis)
	_rebuild_shelf_grid()
	_rebuild_shop_list()


func get_ui_blockers() -> Array[Control]:
	var blockers: Array[Control] = []
	if _backdrop != null:
		blockers.append(_backdrop)
	return blockers


func _switch_tab(tab_idx: int) -> void:
	_active_tab = tab_idx
	if _shelf_view != null:
		_shelf_view.visible = (tab_idx == 0)
	if _shop_view != null:
		_shop_view.visible = (tab_idx == 1)
	var act_s: StyleBoxFlat = UITheme.style(UITheme.CREAM_BRIGHT, UITheme.HONEY, 20, 2, 3, 5, 0.16, 2.0)
	var idle_s: StyleBoxFlat = UITheme.style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 20, 0, 0, 0, 0.0, 0.0)
	if _tab_shelf_btn != null:
		_tab_shelf_btn.add_theme_stylebox_override("normal", act_s if tab_idx == 0 else idle_s)
		_tab_shelf_btn.add_theme_stylebox_override("hover", act_s if tab_idx == 0 else UITheme.style(UITheme.SURFACE_LOW, Color(0, 0, 0, 0), 20, 0, 0, 0, 0.0, 0.0))
		_tab_shelf_btn.add_theme_stylebox_override("pressed", act_s)
		_tab_shelf_btn.add_theme_color_override("font_color", UITheme.HONEY_DARK if tab_idx == 0 else UITheme.INK_SOFT)
		_tab_shelf_btn.add_theme_color_override("font_hover_color", UITheme.HONEY_DARK if tab_idx == 0 else UITheme.INK)
	if _tab_shop_btn != null:
		_tab_shop_btn.add_theme_stylebox_override("normal", act_s if tab_idx == 1 else idle_s)
		_tab_shop_btn.add_theme_stylebox_override("hover", act_s if tab_idx == 1 else UITheme.style(UITheme.SURFACE_LOW, Color(0, 0, 0, 0), 20, 0, 0, 0, 0.0, 0.0))
		_tab_shop_btn.add_theme_stylebox_override("pressed", act_s)
		_tab_shop_btn.add_theme_color_override("font_color", UITheme.HONEY_DARK if tab_idx == 1 else UITheme.INK_SOFT)
		_tab_shop_btn.add_theme_color_override("font_hover_color", UITheme.HONEY_DARK if tab_idx == 1 else UITheme.INK)
	refresh_all()


func _build_ui() -> void:
	_backdrop = Panel.new()
	_backdrop.name = "ShelfHomeBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	_backdrop.add_theme_stylebox_override("panel", UITheme.modal_backdrop())
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_backdrop.add_child(center)

	var frame := PanelContainer.new()
	frame.name = "ShelfHomeFrame"
	frame.custom_minimum_size = UITheme.clamp_modal_size(get_viewport(), Vector2(676.0, 1020.0))
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.add_theme_stylebox_override("panel", UITheme.v2_modal_panel(34))
	center.add_child(frame)
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.size_changed.connect(func() -> void:
			if is_instance_valid(frame):
				frame.custom_minimum_size = UITheme.clamp_modal_size(get_viewport(), Vector2(676.0, 1020.0))
		)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 20)
	pad.add_theme_constant_override("margin_right", 20)
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_bottom", 18)
	frame.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	pad.add_child(vbox)

	# ---- 顶部：等级胶囊 + 标题 / 露珠胶囊 ----
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	var title_pill := PanelContainer.new()
	title_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_pill.add_theme_stylebox_override("panel", UITheme.style(Color(UITheme.CREAM_BRIGHT.r, UITheme.CREAM_BRIGHT.g, UITheme.CREAM_BRIGHT.b, 0.96), UITheme.CREAM_BRIGHT, 26, 2, 3, 5, 0.14, 3.0))
	header.add_child(title_pill)
	var title_pad := MarginContainer.new()
	title_pad.add_theme_constant_override("margin_left", 8)
	title_pad.add_theme_constant_override("margin_right", 14)
	title_pad.add_theme_constant_override("margin_top", 6)
	title_pad.add_theme_constant_override("margin_bottom", 6)
	title_pill.add_child(title_pad)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	title_pad.add_child(title_row)

	var lvl_pill := UITheme.pill("★ Lv.1", UITheme.HONEY_DARK, UITheme.ON_PRIMARY, 12, Color(0, 0, 0, 0), 0, 10, 3)
	_level_pill_label = UITheme.pill_text(lvl_pill)
	title_row.add_child(lvl_pill)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 0)
	title_row.add_child(title_col)
	var title := Label.new()
	title.text = "阳光窗台博古架"
	title.add_theme_font_override("font", _bold_font)
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", UITheme.INK)
	title_col.add_child(title)
	_sub_header_lbl = Label.new()
	_sub_header_lbl.text = "珍藏 0 / 6 · 活力 0"
	_sub_header_lbl.add_theme_font_override("font", _cjk_font)
	_sub_header_lbl.add_theme_font_size_override("font_size", 12)
	_sub_header_lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)
	title_col.add_child(_sub_header_lbl)

	var dew_pill := PanelContainer.new()
	dew_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dew_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dew_pill.add_theme_stylebox_override("panel", UITheme.style(Color(UITheme.CREAM_BRIGHT.r, UITheme.CREAM_BRIGHT.g, UITheme.CREAM_BRIGHT.b, 0.96), UITheme.CREAM_BRIGHT, 26, 2, 3, 5, 0.14, 3.0))
	header.add_child(dew_pill)
	var dew_pad := MarginContainer.new()
	dew_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dew_pad.add_theme_constant_override("margin_left", 14)
	dew_pad.add_theme_constant_override("margin_right", 14)
	dew_pad.add_theme_constant_override("margin_top", 6)
	dew_pad.add_theme_constant_override("margin_bottom", 6)
	dew_pill.add_child(dew_pad)
	_dew_header_lbl = Label.new()
	_dew_header_lbl.text = "◆ 80 露珠"
	_dew_header_lbl.add_theme_font_override("font", _bold_font)
	_dew_header_lbl.add_theme_font_size_override("font_size", 16)
	_dew_header_lbl.add_theme_color_override("font_color", UITheme.INK)
	dew_pad.add_child(_dew_header_lbl)

	# ---- 双标签页：窗台博古架 / 森林小铺 ----
	var tab_seat := PanelContainer.new()
	tab_seat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_seat.add_theme_stylebox_override("panel", UITheme.style(Color(UITheme.CREAM.r, UITheme.CREAM.g, UITheme.CREAM.b, 0.75), UITheme.CREAM_BRIGHT, 24, 1, 2, 2, 0.08, 1.0))
	vbox.add_child(tab_seat)
	var tab_pad := MarginContainer.new()
	tab_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_pad.add_theme_constant_override("margin_left", 4)
	tab_pad.add_theme_constant_override("margin_right", 4)
	tab_pad.add_theme_constant_override("margin_top", 4)
	tab_pad.add_theme_constant_override("margin_bottom", 4)
	tab_seat.add_child(tab_pad)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 4)
	tab_pad.add_child(tab_row)

	_tab_shelf_btn = Button.new()
	_tab_shelf_btn.name = "Btn_TabShelf"
	_tab_shelf_btn.text = "珍藏博古架 (6槽)"
	_tab_shelf_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_shelf_btn.custom_minimum_size = Vector2(0.0, 42.0)
	_tab_shelf_btn.focus_mode = Control.FOCUS_NONE
	_tab_shelf_btn.add_theme_font_override("font", _bold_font)
	_tab_shelf_btn.add_theme_font_size_override("font_size", 15)
	_tab_shelf_btn.pressed.connect(_switch_tab.bind(0))
	tab_row.add_child(_tab_shelf_btn)

	_tab_shop_btn = Button.new()
	_tab_shop_btn.name = "Btn_TabShop"
	_tab_shop_btn.text = "森林小铺"
	_tab_shop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_shop_btn.custom_minimum_size = Vector2(0.0, 42.0)
	_tab_shop_btn.focus_mode = Control.FOCUS_NONE
	_tab_shop_btn.add_theme_font_override("font", _bold_font)
	_tab_shop_btn.add_theme_font_size_override("font_size", 15)
	_tab_shop_btn.pressed.connect(_switch_tab.bind(1))
	tab_row.add_child(_tab_shop_btn)

	# ---- Tab 0: 3×2 窗台展位 ----
	_shelf_view = PanelContainer.new()
	_shelf_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shelf_view.add_theme_stylebox_override("panel", UITheme.style(Color(UITheme.CREAM.r, UITheme.CREAM.g, UITheme.CREAM.b, 0.55), UITheme.CREAM_BRIGHT, 26, 2, 3, 0, 0.0, 0.0))
	vbox.add_child(_shelf_view)
	var shelf_pad := MarginContainer.new()
	shelf_pad.add_theme_constant_override("margin_left", 14)
	shelf_pad.add_theme_constant_override("margin_right", 14)
	shelf_pad.add_theme_constant_override("margin_top", 14)
	shelf_pad.add_theme_constant_override("margin_bottom", 14)
	_shelf_view.add_child(shelf_pad)
	_shelf_grid = GridContainer.new()
	_shelf_grid.columns = 3
	_shelf_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shelf_grid.add_theme_constant_override("h_separation", 10)
	_shelf_grid.add_theme_constant_override("v_separation", 10)
	shelf_pad.add_child(_shelf_grid)

	# ---- Tab 1: 森林小铺列表 ----
	_shop_view = ScrollContainer.new()
	_shop_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shop_view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_shop_view.visible = false
	vbox.add_child(_shop_view)
	_shop_vbox = VBoxContainer.new()
	_shop_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_vbox.add_theme_constant_override("separation", 10)
	_shop_view.add_child(_shop_vbox)

	# ---- 底部行动按钮 ----
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	vbox.add_child(footer)

	_footer_edit_btn = Button.new()
	_footer_edit_btn.name = "Btn_ShelfEditCurrent"
	_footer_edit_btn.text = "进入编辑"
	_footer_edit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_edit_btn.custom_minimum_size = Vector2(0.0, 52.0)
	UITheme.apply_clay_primary(_footer_edit_btn, 17, 26)
	_footer_edit_btn.pressed.connect(_on_footer_edit_pressed)
	footer.add_child(_footer_edit_btn)

	var close_btn := Button.new()
	close_btn.name = "Btn_ShelfClose"
	close_btn.text = "返回瓶中"
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.custom_minimum_size = Vector2(0.0, 52.0)
	UITheme.apply_clay_secondary(close_btn, 17, 26, UITheme.INK)
	close_btn.pressed.connect(close_modal)
	footer.add_child(close_btn)


func _on_footer_edit_pressed() -> void:
	if _shelf_manager == null:
		return
	var slots: Array[Dictionary] = _shelf_manager.get_slots()
	if slots.is_empty():
		return
	close_modal()
	shelf_bottle_open_requested.emit(slots.size() - 1)


func _rebuild_shelf_grid() -> void:
	if _shelf_grid == null:
		return
	for ch: Node in _shelf_grid.get_children():
		_shelf_grid.remove_child(ch)
		ch.queue_free()

	var slots: Array[Dictionary] = _shelf_manager.get_slots() if _shelf_manager != null else []
	for i: int in range(ShelfManager.MAX_SLOTS):
		if i < slots.size():
			_shelf_grid.add_child(_create_filled_shelf_slot(i, slots[i], i == slots.size() - 1))
		else:
			_shelf_grid.add_child(_create_empty_shelf_slot(i))


func _create_filled_shelf_slot(idx: int, slot: Dictionary, is_current: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(190.0, 0.0)
	if is_current:
		card.add_theme_stylebox_override("panel", UITheme.style(Color("#FFFDF8"), UITheme.HONEY, 24, 2, 4, 10, 0.22, 4.0))
	else:
		card.add_theme_stylebox_override("panel", UITheme.style(Color("#FFFDF8"), UITheme.CREAM_BRIGHT, 24, 2, 4, 8, 0.16, 4.0))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 14 if is_current else 10)
	pad.add_theme_constant_override("margin_bottom", 10)
	card.add_child(pad)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 5)
	pad.add_child(vb)

	if is_current:
		var cur_center := CenterContainer.new()
		cur_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(cur_center)
		cur_center.add_child(UITheme.pill("当前展示", UITheme.HONEY, UITheme.INK, 11, Color(0, 0, 0, 0), 0, 9, 2))

	# 瓶身缩略图区域
	var thumb := PanelContainer.new()
	thumb.custom_minimum_size = Vector2(0.0, 78.0)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var thumb_border: Color = Color(UITheme.HONEY.r, UITheme.HONEY.g, UITheme.HONEY.b, 0.45) if is_current else Color(UITheme.OUTLINE_VARIANT.r, UITheme.OUTLINE_VARIANT.g, UITheme.OUTLINE_VARIANT.b, 0.5)
	thumb.add_theme_stylebox_override("panel", UITheme.style(UITheme.SURFACE, thumb_border, 18, 1, 2, 0, 0.0, 0.0))
	vb.add_child(thumb)
	var icon_center := CenterContainer.new()
	icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.add_child(icon_center)
	var bottle_icon_name: String = _bottle_clay_icon(str(slot.get("bottle_id", "grand_jar")))
	var bottle_icon := UITheme.clay_icon(bottle_icon_name, 56.0)
	icon_center.add_child(bottle_icon)

	var title_lbl := Label.new()
	title_lbl.text = str(slot.get("title", "珍藏瓶 #%d" % (idx + 1)))
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.max_lines_visible = 2
	title_lbl.clip_text = true
	title_lbl.add_theme_font_override("font", _bold_font)
	title_lbl.add_theme_font_size_override("font_size", 13)
	title_lbl.add_theme_color_override("font_color", UITheme.INK)
	vb.add_child(title_lbl)

	# 活力胶囊
	var vit_center := CenterContainer.new()
	vit_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(vit_center)
	var vit_bg: Color = UITheme.HIGHLIGHT if is_current else UITheme.LEAF_CONTAINER
	var vit_fg: Color = UITheme.HONEY_DARK if is_current else UITheme.LEAF_ON_CONTAINER
	vit_center.add_child(UITheme.pill("活力 %d · Lv.%d" % [int(slot.get("vitality", 0)), int(slot.get("level", 1))], vit_bg, vit_fg, 11, Color(0, 0, 0, 0), 0, 8, 2))

	# 露珠收获按钮
	var pending_dew: int = int(slot.get("pending_dew", 0))
	var dew_btn := Button.new()
	dew_btn.name = "Btn_CollectDew_%d" % idx
	dew_btn.text = ("◆ +%d 露珠" % pending_dew) if pending_dew > 0 else "✦ 露珠酝酿中"
	dew_btn.disabled = pending_dew <= 0
	dew_btn.custom_minimum_size = Vector2(0.0, 32.0)
	dew_btn.focus_mode = Control.FOCUS_NONE
	dew_btn.add_theme_font_override("font", _bold_font)
	dew_btn.add_theme_font_size_override("font_size", 12)
	if pending_dew > 0:
		dew_btn.add_theme_color_override("font_color", UITheme.HONEY_DARK)
		dew_btn.add_theme_color_override("font_hover_color", UITheme.HONEY_DARK)
		dew_btn.add_theme_color_override("font_pressed_color", UITheme.HONEY_DARK)
		dew_btn.add_theme_stylebox_override("normal", UITheme.style(UITheme.HIGHLIGHT, UITheme.HONEY, 16, 1, 2, 2, 0.12, 1.0))
		dew_btn.add_theme_stylebox_override("hover", UITheme.style(UITheme.HIGHLIGHT.lightened(0.04), UITheme.HONEY, 16, 2, 2, 4, 0.14, 1.0))
		dew_btn.add_theme_stylebox_override("pressed", UITheme.style(UITheme.SURFACE_HIGH, UITheme.HONEY_DARK, 16, 1, 1, 0, 0.0, 0.0))
	else:
		dew_btn.add_theme_color_override("font_color", UITheme.MUTED)
		dew_btn.add_theme_color_override("font_disabled_color", UITheme.MUTED)
		dew_btn.add_theme_stylebox_override("normal", UITheme.clay_disabled(16))
		dew_btn.add_theme_stylebox_override("disabled", UITheme.clay_disabled(16))
	dew_btn.pressed.connect(func() -> void:
		shelf_dew_collect_requested.emit(idx)
		refresh_all()
	)
	vb.add_child(dew_btn)

	var open_btn := Button.new()
	open_btn.name = "Btn_OpenBottle_%d" % idx
	open_btn.text = "进入编辑"
	open_btn.custom_minimum_size = Vector2(0.0, 36.0)
	if is_current:
		UITheme.apply_clay_primary(open_btn, 13, 18)
	else:
		UITheme.apply_clay_secondary(open_btn, 13, 18, UITheme.INK)
	open_btn.pressed.connect(func() -> void:
		close_modal()
		shelf_bottle_open_requested.emit(idx)
	)
	vb.add_child(open_btn)

	return card


func _create_empty_shelf_slot(idx: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(190.0, 220.0)
	card.add_theme_stylebox_override("panel", UITheme.dashed_card(24, Color(0.96, 0.93, 0.88, 0.62)))

	var center := CenterContainer.new()
	card.add_child(center)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 6)
	center.add_child(vb)

	var plus_center := CenterContainer.new()
	plus_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(plus_center)
	var plus_bubble := UITheme.icon_bubble(44.0, Color(UITheme.CREAM_BRIGHT.r, UITheme.CREAM_BRIGHT.g, UITheme.CREAM_BRIGHT.b, 0.85), Color(0, 0, 0, 0), 0)
	plus_center.add_child(plus_bubble)
	var plus := Label.new()
	plus.text = "＋"
	plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plus.add_theme_font_size_override("font_size", 22)
	plus.add_theme_color_override("font_color", UITheme.INK_SOFT)
	plus_bubble.add_child(plus)

	var lbl := Label.new()
	lbl.text = "待珍藏展位"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", _bold_font)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)
	vb.add_child(lbl)

	var sub := Label.new()
	sub.text = "封瓶即可珍藏"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_override("font", _cjk_font)
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", UITheme.MUTED)
	vb.add_child(sub)

	return card


func _bottle_clay_icon(bottle_id: String) -> String:
	match bottle_id:
		"lightbulb":
			return "clay_bottle_lightbulb"
		"teacup":
			return "clay_bottle_teacup"
		"potion_flask":
			return "clay_bottle_potion"
		_:
			return "clay_bottle_jar"


func _shop_icon(entry: Dictionary) -> String:
	var target_id: String = str(entry.get("target_id", ""))
	match target_id:
		"snack_fish":
			return "clay_item_snack_fish"
		"snack_berry":
			return "clay_item_snack_berry"
		"teacup":
			return "clay_bottle_teacup"
		"potion_flask":
			return "clay_bottle_potion"
		"sakura_theme":
			return "clay_item_sakura_tree"
	match str(entry.get("kind", "")):
		"snack":
			return "clay_item_snack_berry"
		"bottle":
			return "clay_bottle_jar"
		_:
			return "clay_gift"


func _rebuild_shop_list() -> void:
	if _shop_vbox == null or _economy_manager == null:
		return
	for ch: Node in _shop_vbox.get_children():
		_shop_vbox.remove_child(ch)
		ch.queue_free()

	for entry: Dictionary in EconomyManager.SHOP_CATALOG:
		var cid: String = str(entry["id"])
		var cost: int = int(entry.get("cost", 0))
		var purchased: bool = _economy_manager.is_purchased(entry)
		var can_afford: bool = _economy_manager.dew >= cost

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UITheme.style(Color("#FFFDF8"), UITheme.CREAM_BRIGHT, 22, 2, 4, 7, 0.13, 3.0))

		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 12)
		pad.add_theme_constant_override("margin_right", 14)
		pad.add_theme_constant_override("margin_top", 10)
		pad.add_theme_constant_override("margin_bottom", 10)
		card.add_child(pad)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		pad.add_child(row)

		var bubble := UITheme.icon_bubble(48.0, UITheme.HIGHLIGHT if not purchased else UITheme.LEAF_CONTAINER, Color(0, 0, 0, 0), 0)
		bubble.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bubble)
		var shop_ic_cc := CenterContainer.new()
		shop_ic_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bubble.add_child(shop_ic_cc)
		shop_ic_cc.add_child(UITheme.clay_icon(_shop_icon(entry), 30.0))

		var text_col := VBoxContainer.new()
		text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_col.add_theme_constant_override("separation", 2)
		row.add_child(text_col)

		var n_lbl := Label.new()
		n_lbl.text = str(entry.get("name", cid))
		n_lbl.add_theme_font_override("font", _bold_font)
		n_lbl.add_theme_font_size_override("font_size", 17)
		n_lbl.add_theme_color_override("font_color", UITheme.INK)
		text_col.add_child(n_lbl)

		var d_lbl := Label.new()
		d_lbl.text = str(entry.get("desc", ""))
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.add_theme_font_override("font", _cjk_font)
		d_lbl.add_theme_font_size_override("font_size", 12)
		d_lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)
		text_col.add_child(d_lbl)

		var price_lbl := Label.new()
		price_lbl.text = "◆ %d 露珠" % cost
		price_lbl.add_theme_font_override("font", _bold_font)
		price_lbl.add_theme_font_size_override("font_size", 12)
		price_lbl.add_theme_color_override("font_color", UITheme.HONEY_DARK)
		text_col.add_child(price_lbl)

		var buy_btn := Button.new()
		buy_btn.name = "Btn_Shop_%s" % cid
		buy_btn.custom_minimum_size = Vector2(118.0, 42.0)
		buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy_btn.focus_mode = Control.FOCUS_NONE
		var entry_kind: String = str(entry.get("kind", ""))
		var target_id: String = str(entry.get("target_id", ""))
		if purchased and entry_kind == "bottle":
			buy_btn.text = "切换瓶型"
			UITheme.apply_clay_secondary(buy_btn, 14, 21, UITheme.LEAF_ON_CONTAINER)
			buy_btn.pressed.connect(func() -> void:
				close_modal()
				bottle_switch_requested.emit(target_id)
			)
		elif purchased and entry_kind == "theme":
			buy_btn.text = "应用主题"
			UITheme.apply_clay_secondary(buy_btn, 14, 21, UITheme.LEAF_ON_CONTAINER)
			buy_btn.pressed.connect(func() -> void:
				close_modal()
				theme_apply_requested.emit(target_id)
			)
		elif purchased:
			buy_btn.text = "已解锁 ✓"
			buy_btn.disabled = true
			buy_btn.add_theme_font_override("font", _bold_font)
			buy_btn.add_theme_font_size_override("font_size", 14)
			buy_btn.add_theme_color_override("font_color", UITheme.LEAF_ON_CONTAINER)
			buy_btn.add_theme_color_override("font_disabled_color", UITheme.LEAF_ON_CONTAINER)
			var done_s: StyleBoxFlat = UITheme.style(UITheme.LEAF_CONTAINER, UITheme.LEAF, 21, 1, 2, 0, 0.0, 0.0)
			buy_btn.add_theme_stylebox_override("normal", done_s)
			buy_btn.add_theme_stylebox_override("disabled", done_s)
		elif can_afford:
			buy_btn.text = "◆ %d 购买" % cost
			UITheme.apply_clay_primary(buy_btn, 14, 21)
			buy_btn.pressed.connect(func() -> void:
				shop_purchase_requested.emit(cid)
				refresh_all()
			)
		else:
			buy_btn.text = "◆ %d 购买" % cost
			buy_btn.disabled = true
			buy_btn.add_theme_font_override("font", _bold_font)
			buy_btn.add_theme_font_size_override("font_size", 14)
			buy_btn.add_theme_color_override("font_color", UITheme.MUTED)
			buy_btn.add_theme_color_override("font_disabled_color", UITheme.MUTED)
			var dis: StyleBoxFlat = UITheme.clay_disabled(21)
			buy_btn.add_theme_stylebox_override("normal", dis)
			buy_btn.add_theme_stylebox_override("disabled", dis)
		row.add_child(buy_btn)

		_shop_vbox.add_child(card)
