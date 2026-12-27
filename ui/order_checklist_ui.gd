class_name OrderChecklistUI
extends Control

## v2 异形瓶委托闯关界面（对齐 docs/ui_redesign/stitch_v2 的 OrderChecklistV2）：
## 1. 委托信箱弹窗：邮票信封标题 + 瓶型标签卡（复古旧灯泡 / 双室药水瓶 / 午后玻璃茶杯 / 成长大瓶）
##    + 瓶型说明卡（圆徽插画 + ★ 评级）+ 心愿装点清单（实时勾选圆点 + 状态胶囊 + 进度条）
##    + 蜂蜜金报酬条 + 「接下委托 / 交付装盒」主按钮 + 「关闭」次按钮 + 「退出委托」文字链接
## 2. 活跃委托悬浮清单卡（实时勾绿条件 + 零倒计时“交付装盒”/“退出委托”）

signal order_start_requested(order_id: String)
signal order_deliver_requested()
signal order_exit_requested()

const BOTTLE_TAB_ORDER: Array = ["lightbulb", "potion_flask", "teacup", "grand_jar"]
const BOTTLE_META: Dictionary = {
	"lightbulb": {
		"name": "复古旧灯泡", "icon": "clay_bottle_lightbulb", "cells": "13格",
		"desc": "温暖钨丝玻璃壳，适合点亮夜间微光苔藓与小灯笼。",
	},
	"potion_flask": {
		"name": "双室药水瓶", "icon": "clay_bottle_potion", "cells": "11格",
		"desc": "左右双岛由中间窄桥相连的 11 格奇妙空间。",
	},
	"teacup": {
		"name": "午后玻璃茶杯", "icon": "clay_bottle_teacup", "cells": "15格",
		"desc": "宽阔雅致的 15 格透明茶杯，杯心立着一块天然山石。",
	},
	"grand_jar": {
		"name": "成长大瓶", "icon": "clay_bottle_jar", "cells": "19格",
		"desc": "可从 19 格逐步扩建至 61 格并解锁三层的主力生态瓶。",
	},
}

var _order_manager: OrderManager = null
var _item_database: ItemDatabase = null
var _cjk_font: SystemFont = null
var _bold_font: SystemFont = null

# 委托列表弹窗
var _modal_backdrop: Panel = null
var _orders_vbox: VBoxContainer = null
var _bottle_tabs: Dictionary = {} # bottle_id -> Button
var _bottle_tab_icons: Dictionary = {} # bottle_id -> TextureRect
var _bottle_tab_names: Dictionary = {} # bottle_id -> Label
var _bottle_tab_counts: Dictionary = {} # bottle_id -> PanelContainer
var _selected_bottle_id: String = "lightbulb"

# 活跃委托缓存（用于弹窗清单实时勾选）
var _active_order_id: String = ""
var _active_results: Array[Dictionary] = []
var _active_all_passed: bool = false

# 活跃委托迷你悬浮清单卡
var _active_card: PanelContainer = null
var _active_title_lbl: Label = null
var _active_conds_vbox: VBoxContainer = null
var _deliver_btn: Button = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cjk_font = UITheme.font()
	_bold_font = UITheme.font_bold()
	_build_modal()
	_build_active_card()


func setup(order_mgr: OrderManager, item_db: ItemDatabase) -> void:
	_order_manager = order_mgr
	_item_database = item_db


func open_modal() -> void:
	if _modal_backdrop == null:
		return
	_selected_bottle_id = _pick_default_bottle_tab()
	_refresh_bottle_tabs()
	_rebuild_order_list()
	_modal_backdrop.visible = true
	if _order_manager != null:
		_order_manager.evaluate_active_order()


func close_modal() -> void:
	if _modal_backdrop != null:
		_modal_backdrop.visible = false


func is_modal_open() -> bool:
	return _modal_backdrop != null and _modal_backdrop.visible


func select_bottle_tab(bottle_id: String) -> void:
	if not BOTTLE_META.has(bottle_id):
		return
	_selected_bottle_id = bottle_id
	_refresh_bottle_tabs()
	_rebuild_order_list()


func set_active_order(order_data: Dictionary) -> void:
	if _active_card == null:
		return
	if order_data.is_empty():
		_active_order_id = ""
		_active_results.clear()
		_active_all_passed = false
		_active_card.visible = false
		if is_modal_open():
			_rebuild_order_list()
		return
	_active_order_id = str(order_data.get("id", ""))
	_active_results.clear()
	_active_all_passed = false
	_active_card.visible = true
	if _active_title_lbl != null:
		_active_title_lbl.text = "✦ %s · %s" % [
			str(order_data.get("client_name", "")),
			str(order_data.get("title", "")),
		]
	if is_modal_open():
		_rebuild_order_list()


func update_checklist(results: Array[Dictionary], all_passed: bool) -> void:
	_active_results = results.duplicate(true)
	_active_all_passed = all_passed
	if _active_conds_vbox != null:
		for ch: Node in _active_conds_vbox.get_children():
			_active_conds_vbox.remove_child(ch)
			ch.queue_free()
		for r: Dictionary in results:
			_active_conds_vbox.add_child(_create_checklist_row(str(r.get("label", "")), bool(r.get("passed", false)), true))

	if _deliver_btn != null:
		_deliver_btn.disabled = not all_passed
		if all_passed:
			_deliver_btn.text = "✦ 交付装盒"
			UITheme.apply_clay_primary(_deliver_btn, 14, 19)
		else:
			_deliver_btn.text = "尚未达成"
			_deliver_btn.add_theme_color_override("font_color", UITheme.INK_SOFT)
			_deliver_btn.add_theme_color_override("font_disabled_color", UITheme.INK_SOFT)
			_deliver_btn.add_theme_stylebox_override("normal", UITheme.clay_disabled(19))
			_deliver_btn.add_theme_stylebox_override("hover", UITheme.clay_disabled(19))
			_deliver_btn.add_theme_stylebox_override("pressed", UITheme.clay_disabled(19))
			_deliver_btn.add_theme_stylebox_override("disabled", UITheme.clay_disabled(19))

	if is_modal_open():
		_rebuild_order_list()


func set_hud_suppressed(suppressed: bool) -> void:
	if _active_card != null and _order_manager != null:
		_active_card.visible = (not suppressed) and _order_manager.is_order_active()


func get_ui_blockers() -> Array[Control]:
	var blockers: Array[Control] = []
	if _modal_backdrop != null:
		blockers.append(_modal_backdrop)
	if _active_card != null:
		blockers.append(_active_card)
	return blockers


# ------------------------------------------------------------
# 弹窗构建
# ------------------------------------------------------------

func _build_modal() -> void:
	_modal_backdrop = Panel.new()
	_modal_backdrop.name = "OrdersModalBackdrop"
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.visible = false
	_modal_backdrop.add_theme_stylebox_override("panel", UITheme.modal_backdrop())
	add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_modal_backdrop.add_child(center)

	var card := PanelContainer.new()
	card.name = "OrdersCard"
	card.custom_minimum_size = Vector2(672.0, 0.0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", UITheme.v2_modal_panel(34))
	center.add_child(card)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 24)
	pad.add_theme_constant_override("margin_top", 22)
	pad.add_theme_constant_override("margin_bottom", 22)
	card.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	pad.add_child(vbox)

	# ---- 标题行：邮票信封 + 标题 + 副标题 + 关闭 ----
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	var stamp_holder := Control.new()
	stamp_holder.custom_minimum_size = Vector2(52.0, 52.0)
	stamp_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stamp_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(stamp_holder)
	var stamp := PanelContainer.new()
	stamp.set_anchors_preset(Control.PRESET_FULL_RECT)
	stamp.rotation_degrees = -3.0
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.add_theme_stylebox_override("panel", UITheme.style(UITheme.HIGHLIGHT, UITheme.HONEY, 16, 2, 2, 3, 0.12, 2.0))
	stamp_holder.add_child(stamp)
	var stamp_cc := CenterContainer.new()
	stamp_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.add_child(stamp_cc)
	stamp_cc.add_child(UITheme.clay_icon("clay_order", 26.0))

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 3)
	header.add_child(title_box)

	var title := Label.new()
	title.text = "森林委托信箱"
	title.add_theme_font_override("font", _bold_font)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", UITheme.INK)
	title_box.add_child(title)

	var sub := Label.new()
	sub.text = "挑选特别瓶型，按心愿清单装点生态箱"
	sub.add_theme_font_override("font", _cjk_font)
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", UITheme.INK_SOFT)
	title_box.add_child(sub)

	var close_btn := Button.new()
	close_btn.name = "Btn_OrdersClose"
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(46.0, 46.0)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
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

	# ---- 瓶型标签卡 ----
	var tabs_row := HBoxContainer.new()
	tabs_row.name = "BottleTabsRow"
	tabs_row.add_theme_constant_override("separation", 8)
	vbox.add_child(tabs_row)
	for bid: String in BOTTLE_TAB_ORDER:
		tabs_row.add_child(_create_bottle_tab(bid))

	# ---- 滚动详情区 ----
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0.0, 420.0)
	vbox.add_child(scroll)

	_orders_vbox = VBoxContainer.new()
	_orders_vbox.name = "OrderDetailList"
	_orders_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_orders_vbox.add_theme_constant_override("separation", 14)
	scroll.add_child(_orders_vbox)

	# ---- 底部：关闭 / 退出委托 ----
	var footer := VBoxContainer.new()
	footer.add_theme_constant_override("separation", 6)
	vbox.add_child(footer)

	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 10)
	footer.add_child(footer_row)

	var footer_close := Button.new()
	footer_close.name = "Btn_OrdersFooterClose"
	footer_close.text = "关闭"
	footer_close.custom_minimum_size = Vector2(150.0, 50.0)
	UITheme.apply_clay_secondary(footer_close, 17, 25)
	footer_close.pressed.connect(close_modal)
	footer_row.add_child(footer_close)

	var exit_center := CenterContainer.new()
	exit_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(exit_center)

	var exit_link := Button.new()
	exit_link.name = "Btn_OrdersExitLink"
	exit_link.text = "退出委托"
	exit_link.flat = true
	exit_link.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	exit_link.focus_mode = Control.FOCUS_NONE
	exit_link.add_theme_font_override("font", _cjk_font)
	exit_link.add_theme_font_size_override("font_size", 13)
	exit_link.add_theme_color_override("font_color", UITheme.MUTED)
	exit_link.add_theme_color_override("font_hover_color", UITheme.HONEY_DARK)
	exit_link.add_theme_color_override("font_pressed_color", UITheme.HONEY_DARK)
	exit_link.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	exit_link.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	exit_link.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	exit_link.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	exit_link.pressed.connect(func() -> void:
		close_modal()
		order_exit_requested.emit()
	)
	exit_center.add_child(exit_link)


func _create_bottle_tab(bottle_id: String) -> Button:
	var meta: Dictionary = BOTTLE_META.get(bottle_id, {}) as Dictionary
	var btn := Button.new()
	btn.name = "Btn_BottleTab_%s" % bottle_id
	btn.custom_minimum_size = Vector2(0.0, 92.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	btn.pressed.connect(select_bottle_tab.bind(bottle_id))

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)

	var icon_cc := CenterContainer.new()
	icon_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(icon_cc)
	var icon_lbl: TextureRect = UITheme.clay_icon(str(meta.get("icon", "clay_bottle_jar")), 28.0)
	icon_cc.add_child(icon_lbl)

	var name_lbl := Label.new()
	name_lbl.text = str(meta.get("name", bottle_id))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_font_override("font", _bold_font)
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", UITheme.INK)
	vb.add_child(name_lbl)

	var count_pill := UITheme.pill(str(meta.get("cells", "")), UITheme.SURFACE, UITheme.MUTED, 12, Color(0, 0, 0, 0), 0, 10, 2)
	count_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(count_pill)

	_bottle_tabs[bottle_id] = btn
	_bottle_tab_icons[bottle_id] = icon_lbl
	_bottle_tab_names[bottle_id] = name_lbl
	_bottle_tab_counts[bottle_id] = count_pill
	return btn


func _refresh_bottle_tabs() -> void:
	for bid_var: Variant in _bottle_tabs.keys():
		var bid: String = str(bid_var)
		var btn: Button = _bottle_tabs[bid] as Button
		var name_lbl: Label = _bottle_tab_names[bid] as Label
		var count_pill: PanelContainer = _bottle_tab_counts[bid] as PanelContainer
		var count_lbl: Label = UITheme.pill_text(count_pill)
		var selected: bool = bid == _selected_bottle_id
		if selected:
			btn.add_theme_stylebox_override("normal", UITheme.style(UITheme.HIGHLIGHT, UITheme.HONEY, 20, 2, 4, 8, 0.25, 3.0))
			btn.add_theme_stylebox_override("hover", UITheme.style(UITheme.HIGHLIGHT.lightened(0.03), UITheme.HONEY, 20, 2, 4, 10, 0.28, 3.0))
			btn.add_theme_stylebox_override("pressed", UITheme.style(UITheme.SURFACE_HIGH, UITheme.HONEY_DARK, 20, 2, 1, 2, 0.14, 1.0))
			name_lbl.add_theme_color_override("font_color", UITheme.INK)
			if count_lbl != null:
				count_lbl.add_theme_color_override("font_color", UITheme.HONEY_DARK)
			count_pill.add_theme_stylebox_override("panel", UITheme.style(Color(UITheme.HONEY.r, UITheme.HONEY.g, UITheme.HONEY.b, 0.22), Color(0, 0, 0, 0), 999, 0, 0, 0, 0.0, 0.0))
		else:
			btn.add_theme_stylebox_override("normal", UITheme.style(Color(UITheme.CREAM.r, UITheme.CREAM.g, UITheme.CREAM.b, 0.92), UITheme.OUTLINE_VARIANT, 20, 2, 2, 3, 0.08, 2.0))
			btn.add_theme_stylebox_override("hover", UITheme.style(UITheme.SURFACE_LOWEST, UITheme.OUTLINE, 20, 2, 2, 5, 0.12, 2.0))
			btn.add_theme_stylebox_override("pressed", UITheme.secondary_btn_pressed(20))
			name_lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)
			if count_lbl != null:
				count_lbl.add_theme_color_override("font_color", UITheme.MUTED)
			count_pill.add_theme_stylebox_override("panel", UITheme.style(UITheme.SURFACE, Color(0, 0, 0, 0), 999, 0, 0, 0, 0.0, 0.0))


func _pick_default_bottle_tab() -> String:
	if _order_manager == null:
		return "lightbulb"
	var active: Dictionary = _order_manager.get_active_order()
	if not active.is_empty():
		var ab: String = str(active.get("bottle_id", "grand_jar"))
		if BOTTLE_META.has(ab):
			return ab
	# 优先选择第一个还有未完成委托的瓶型
	for bid: String in BOTTLE_TAB_ORDER:
		for o: Dictionary in _order_manager.get_all_orders():
			if str(o.get("bottle_id", "grand_jar")) == bid and not _order_manager.is_order_completed(str(o.get("id", ""))):
				return bid
	return "lightbulb"


func _rebuild_order_list() -> void:
	if _orders_vbox == null or _order_manager == null:
		return
	for ch: Node in _orders_vbox.get_children():
		_orders_vbox.remove_child(ch)
		ch.queue_free()

	var any: bool = false
	for order_data: Dictionary in _order_manager.get_all_orders():
		if str(order_data.get("bottle_id", "grand_jar")) == _selected_bottle_id:
			_orders_vbox.add_child(_create_order_card(order_data))
			any = true
	if not any:
		var empty_lbl := Label.new()
		empty_lbl.text = "这个瓶型暂时没有委托，去看看其他瓶型吧 ✦"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.add_theme_font_override("font", _cjk_font)
		empty_lbl.add_theme_font_size_override("font_size", 15)
		empty_lbl.add_theme_color_override("font_color", UITheme.MUTED)
		_orders_vbox.add_child(empty_lbl)


func _order_conditions_state(order_data: Dictionary) -> Dictionary:
	var oid: String = str(order_data.get("id", ""))
	var conditions: Array = order_data.get("conditions", []) as Array
	var results: Array[Dictionary] = []
	var is_active: bool = _order_manager != null and _order_manager.is_order_active() and _active_order_id == oid
	if is_active and _active_results.size() == conditions.size():
		results = _active_results.duplicate(true)
	else:
		var done: bool = _order_manager != null and _order_manager.is_order_completed(oid)
		for c_var: Variant in conditions:
			if c_var is Dictionary:
				results.append({"label": str((c_var as Dictionary).get("label", "")), "passed": done})
	var passed_count: int = 0
	for r: Dictionary in results:
		if bool(r.get("passed", false)):
			passed_count += 1
	return {
		"results": results,
		"passed_count": passed_count,
		"total": results.size(),
		"all_passed": results.size() > 0 and passed_count == results.size(),
		"is_active": is_active,
	}


func _create_order_card(order_data: Dictionary) -> VBoxContainer:
	var oid: String = str(order_data.get("id", ""))
	var completed: bool = _order_manager != null and _order_manager.is_order_completed(oid)
	var bottle_id: String = str(order_data.get("bottle_id", "grand_jar"))
	var meta: Dictionary = BOTTLE_META.get(bottle_id, BOTTLE_META["grand_jar"]) as Dictionary
	var state: Dictionary = _order_conditions_state(order_data)
	var results: Array = state.get("results", []) as Array
	var passed_count: int = int(state.get("passed_count", 0))
	var total: int = int(state.get("total", 0))
	var all_passed: bool = bool(state.get("all_passed", false))
	var is_active: bool = bool(state.get("is_active", false))

	var root := VBoxContainer.new()
	root.name = "OrderDetail_%s" % oid
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)

	# ---- 瓶型说明卡 ----
	var info_card := PanelContainer.new()
	info_card.add_theme_stylebox_override("panel", UITheme.style(Color("#FFFDF8"), UITheme.OUTLINE_VARIANT, 24, 1, 3, 6, 0.09, 3.0))
	root.add_child(info_card)
	var info_pad := MarginContainer.new()
	info_pad.add_theme_constant_override("margin_left", 12)
	info_pad.add_theme_constant_override("margin_right", 14)
	info_pad.add_theme_constant_override("margin_top", 12)
	info_pad.add_theme_constant_override("margin_bottom", 12)
	info_card.add_child(info_pad)
	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 14)
	info_pad.add_child(info_row)

	# 左侧瓶型圆徽插画 + 星级角标
	var bottle_box := Control.new()
	bottle_box.custom_minimum_size = Vector2(88.0, 88.0)
	bottle_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_row.add_child(bottle_box)
	var bottle_panel := PanelContainer.new()
	bottle_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	bottle_panel.offset_bottom = -4.0
	bottle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottle_panel.add_theme_stylebox_override("panel", UITheme.style(UITheme.SURFACE, UITheme.CREAM_BRIGHT, 20, 1, 3, 4, 0.12, 2.0))
	bottle_box.add_child(bottle_panel)
	var bottle_center := CenterContainer.new()
	bottle_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottle_panel.add_child(bottle_center)
	bottle_center.add_child(UITheme.clay_icon(str(meta.get("icon", "clay_bottle_jar")), 56.0))

	var star_pill := UITheme.pill("★★★" if completed else ("★★☆" if all_passed else "★☆☆"), UITheme.CREAM_BRIGHT, UITheme.HONEY_DARK, 11, UITheme.HONEY, 1, 8, 2)
	star_pill.position = Vector2(42.0, 64.0)
	star_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottle_box.add_child(star_pill)

	# 右侧说明
	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 3)
	info_row.add_child(text_col)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 8)
	text_col.add_child(head_row)

	var order_title := Label.new()
	order_title.text = str(order_data.get("title", "森林委托"))
	order_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	order_title.add_theme_font_override("font", _bold_font)
	order_title.add_theme_font_size_override("font_size", 19)
	order_title.add_theme_color_override("font_color", UITheme.INK)
	head_row.add_child(order_title)

	if completed:
		head_row.add_child(UITheme.pill("✓ 已完成", UITheme.LEAF_CONTAINER, UITheme.LEAF_ON_CONTAINER, 12, Color(0, 0, 0, 0), 0, 9, 3))
	elif is_active:
		head_row.add_child(UITheme.pill("进行中", UITheme.HIGHLIGHT, UITheme.HONEY_DARK, 12, UITheme.HONEY, 1, 9, 3))

	var bottle_line := Label.new()
	bottle_line.text = "%s · %s　来自 %s" % [
		str(meta.get("name", bottle_id)),
		str(meta.get("cells", "")),
		str(order_data.get("client_name", "")),
	]
	bottle_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottle_line.add_theme_font_override("font", _cjk_font)
	bottle_line.add_theme_font_size_override("font_size", 12)
	bottle_line.add_theme_color_override("font_color", UITheme.HONEY_DARK)
	text_col.add_child(bottle_line)

	var story := Label.new()
	story.text = "“%s”" % str(order_data.get("story", ""))
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.add_theme_font_override("font", _cjk_font)
	story.add_theme_font_size_override("font_size", 13)
	story.add_theme_color_override("font_color", UITheme.INK_SOFT)
	text_col.add_child(story)

	# ---- 心愿装点清单 ----
	var list_head := HBoxContainer.new()
	list_head.add_theme_constant_override("separation", 8)
	root.add_child(list_head)

	var list_title := Label.new()
	list_title.text = "心愿装点清单"
	list_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_title.add_theme_font_override("font", _bold_font)
	list_title.add_theme_font_size_override("font_size", 15)
	list_title.add_theme_color_override("font_color", UITheme.INK)
	list_head.add_child(list_title)

	var count_lbl := Label.new()
	count_lbl.text = "%d / %d 已达成" % [passed_count, total]
	count_lbl.add_theme_font_override("font", _bold_font)
	count_lbl.add_theme_font_size_override("font_size", 12)
	count_lbl.add_theme_color_override("font_color", UITheme.LEAF_DARK)
	list_head.add_child(count_lbl)

	var mini_bar := ProgressBar.new()
	mini_bar.custom_minimum_size = Vector2(74.0, 8.0)
	mini_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mini_bar.max_value = float(maxi(1, total))
	mini_bar.value = float(passed_count)
	mini_bar.show_percentage = false
	mini_bar.add_theme_stylebox_override("background", UITheme.style(UITheme.SURFACE_HIGH, Color(0, 0, 0, 0), 4, 0, 0, 0, 0.0, 0.0))
	mini_bar.add_theme_stylebox_override("fill", UITheme.style(UITheme.LEAF, Color(0, 0, 0, 0), 4, 0, 0, 0, 0.0, 0.0))
	list_head.add_child(mini_bar)

	var rows_vb := VBoxContainer.new()
	rows_vb.add_theme_constant_override("separation", 8)
	root.add_child(rows_vb)
	for r: Dictionary in results:
		rows_vb.add_child(_create_checklist_row(str(r.get("label", "")), bool(r.get("passed", false)), false))

	# ---- 报酬条 ----
	var unlock_id: String = str(order_data.get("unlock_item_id", ""))
	var unlock_str: String = ""
	if not unlock_id.is_empty() and unlock_id != "<null>":
		var u_name: String = _item_database.get_item_name(unlock_id) if _item_database != null else unlock_id
		unlock_str = " · 解锁【%s】" % u_name
	var reward_box := PanelContainer.new()
	reward_box.add_theme_stylebox_override("panel", UITheme.style(UITheme.HIGHLIGHT, Color(UITheme.HONEY.r, UITheme.HONEY.g, UITheme.HONEY.b, 0.5), 18, 1, 2, 0, 0.0, 0.0))
	root.add_child(reward_box)
	var reward_pad := MarginContainer.new()
	reward_pad.add_theme_constant_override("margin_left", 14)
	reward_pad.add_theme_constant_override("margin_right", 14)
	reward_pad.add_theme_constant_override("margin_top", 9)
	reward_pad.add_theme_constant_override("margin_bottom", 9)
	reward_box.add_child(reward_pad)
	var reward_row := HBoxContainer.new()
	reward_row.add_theme_constant_override("separation", 8)
	reward_pad.add_child(reward_row)
	reward_row.add_child(UITheme.clay_icon("clay_dew", 20.0))
	var reward_lbl := Label.new()
	reward_lbl.text = "报酬：+%d 露珠%s" % [int(order_data.get("reward_dew", 0)), unlock_str]
	reward_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reward_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reward_lbl.add_theme_font_override("font", _bold_font)
	reward_lbl.add_theme_font_size_override("font_size", 14)
	reward_lbl.add_theme_color_override("font_color", UITheme.HONEY_DARK)
	reward_row.add_child(reward_lbl)
	var reward_tag := Label.new()
	reward_tag.text = "✦ 专属奖励"
	reward_tag.add_theme_font_override("font", _cjk_font)
	reward_tag.add_theme_font_size_override("font_size", 12)
	reward_tag.add_theme_color_override("font_color", UITheme.HONEY_DARK)
	reward_row.add_child(reward_tag)

	# ---- 行动按钮 ----
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	root.add_child(action_row)

	var main_btn := Button.new()
	main_btn.name = "Btn_Start_%s" % oid
	main_btn.custom_minimum_size = Vector2(0.0, 52.0)
	main_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if is_active:
		if all_passed:
			main_btn.text = "交付装盒"
			UITheme.apply_clay_primary(main_btn, 17, 26)
			main_btn.pressed.connect(func() -> void:
				close_modal()
				order_deliver_requested.emit()
			)
		else:
			main_btn.text = "尚未达成"
			main_btn.disabled = true
			UITheme.apply_clay_primary(main_btn, 17, 26)
			main_btn.add_theme_color_override("font_disabled_color", UITheme.INK_SOFT)
			var dis: StyleBoxFlat = UITheme.clay_disabled(26)
			main_btn.add_theme_stylebox_override("normal", dis)
			main_btn.add_theme_stylebox_override("hover", dis)
			main_btn.add_theme_stylebox_override("pressed", dis)
			main_btn.add_theme_stylebox_override("disabled", dis)
	else:
		main_btn.text = "再次挑战" if completed else "接下委托"
		UITheme.apply_clay_primary(main_btn, 17, 26)
		main_btn.pressed.connect(func() -> void:
			close_modal()
			order_start_requested.emit(oid)
		)
	action_row.add_child(main_btn)

	if is_active:
		var exit_btn := Button.new()
		exit_btn.name = "Btn_OrderExit_%s" % oid
		exit_btn.text = "退出委托"
		exit_btn.custom_minimum_size = Vector2(132.0, 52.0)
		UITheme.apply_clay_secondary(exit_btn, 16, 26, UITheme.INK_SOFT)
		exit_btn.pressed.connect(func() -> void:
			close_modal()
			order_exit_requested.emit()
		)
		action_row.add_child(exit_btn)

	return root


func _create_checklist_row(label_text: String, passed: bool, compact: bool) -> PanelContainer:
	var row := PanelContainer.new()
	if passed:
		row.add_theme_stylebox_override("panel", UITheme.style(UITheme.CREAM_BRIGHT, Color(UITheme.LEAF.r, UITheme.LEAF.g, UITheme.LEAF.b, 0.35), 18, 1, 2, 0, 0.0, 0.0))
	else:
		row.add_theme_stylebox_override("panel", UITheme.style(UITheme.SURFACE_LOW, Color(UITheme.HONEY.r, UITheme.HONEY.g, UITheme.HONEY.b, 0.45), 18, 1, 2, 0, 0.0, 0.0))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 6 if compact else 8)
	pad.add_theme_constant_override("margin_bottom", 6 if compact else 8)
	row.add_child(pad)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	pad.add_child(hb)

	var dot_size: float = 22.0 if compact else 26.0
	var check_panel := PanelContainer.new()
	check_panel.custom_minimum_size = Vector2(dot_size, dot_size)
	check_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	check_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if passed:
		check_panel.add_theme_stylebox_override("panel", UITheme.style(UITheme.LEAF, Color(0, 0, 0, 0), int(dot_size * 0.5), 0, 0, 0, 0.0, 0.0))
	else:
		check_panel.add_theme_stylebox_override("panel", UITheme.style(UITheme.CREAM_BRIGHT, UITheme.HONEY, int(dot_size * 0.5), 2, 0, 0, 0.0, 0.0))
	hb.add_child(check_panel)
	var check_lbl := Label.new()
	check_lbl.text = "✓" if passed else "○"
	check_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	check_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	check_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check_lbl.add_theme_font_override("font", _bold_font)
	check_lbl.add_theme_font_size_override("font_size", 11 if compact else 13)
	check_lbl.add_theme_color_override("font_color", UITheme.ON_PRIMARY if passed else UITheme.HONEY_DARK)
	check_panel.add_child(check_lbl)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_override("font", _bold_font if not compact else _cjk_font)
	lbl.add_theme_font_size_override("font_size", 13 if compact else 14)
	lbl.add_theme_color_override("font_color", UITheme.INK)
	hb.add_child(lbl)

	if not compact:
		var status_pill: PanelContainer = UITheme.pill("已完成", UITheme.LEAF_CONTAINER, UITheme.LEAF_ON_CONTAINER, 12, Color(0, 0, 0, 0), 0, 10, 3) if passed else UITheme.pill("尚未达成", UITheme.SURFACE_HIGH, UITheme.INK_SOFT, 12, Color(0, 0, 0, 0), 0, 10, 3)
		hb.add_child(status_pill)

	return row


# ------------------------------------------------------------
# 活跃委托悬浮清单卡
# ------------------------------------------------------------

func _build_active_card() -> void:
	_active_card = PanelContainer.new()
	_active_card.name = "ActiveOrderChecklistCard"
	_active_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_active_card.offset_left = 16.0
	_active_card.offset_top = 214.0
	_active_card.offset_right = 340.0
	_active_card.offset_bottom = 420.0
	_active_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_active_card.visible = false
	_active_card.add_theme_stylebox_override("panel", UITheme.style(Color(UITheme.CREAM_BRIGHT.r, UITheme.CREAM_BRIGHT.g, UITheme.CREAM_BRIGHT.b, 0.96), UITheme.HONEY, 24, 2, 4, 10, 0.20, 4.0))
	add_child(_active_card)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 12)
	_active_card.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	pad.add_child(vbox)

	_active_title_lbl = Label.new()
	_active_title_lbl.text = "✦ 委托进行中"
	_active_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_active_title_lbl.add_theme_font_override("font", _bold_font)
	_active_title_lbl.add_theme_font_size_override("font_size", 15)
	_active_title_lbl.add_theme_color_override("font_color", UITheme.INK)
	vbox.add_child(_active_title_lbl)

	_active_conds_vbox = VBoxContainer.new()
	_active_conds_vbox.add_theme_constant_override("separation", 5)
	vbox.add_child(_active_conds_vbox)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_row)

	_deliver_btn = Button.new()
	_deliver_btn.name = "Btn_DeliverOrder"
	_deliver_btn.text = "尚未达成"
	_deliver_btn.disabled = true
	_deliver_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deliver_btn.custom_minimum_size = Vector2(0.0, 40.0)
	UITheme.apply_clay_primary(_deliver_btn, 14, 20)
	_deliver_btn.add_theme_color_override("font_disabled_color", UITheme.INK_SOFT)
	var dis: StyleBoxFlat = UITheme.clay_disabled(20)
	_deliver_btn.add_theme_stylebox_override("normal", dis)
	_deliver_btn.add_theme_stylebox_override("hover", dis)
	_deliver_btn.add_theme_stylebox_override("pressed", dis)
	_deliver_btn.add_theme_stylebox_override("disabled", dis)
	_deliver_btn.pressed.connect(func() -> void: order_deliver_requested.emit())
	btn_row.add_child(_deliver_btn)

	var exit_btn := Button.new()
	exit_btn.name = "Btn_ExitOrder"
	exit_btn.text = "退出"
	exit_btn.custom_minimum_size = Vector2(76.0, 40.0)
	UITheme.apply_clay_secondary(exit_btn, 14, 20, UITheme.INK_SOFT)
	exit_btn.pressed.connect(func() -> void: order_exit_requested.emit())
	btn_row.add_child(exit_btn)
