class_name DraftPackModalUI
extends Control

## v2 轻肉鸽“三选一灵感补给包”弹窗（对齐 docs/ui_redesign/stitch_v2 的 DraftPackModalV2）
## - 奶油毛玻璃弹窗：等级胶囊 + 标题 + 副标题
## - 三张竖向手账补给卡（基础补给 / 精选补给 / 稀有主题 三档稀有度光效，悬停高亮蜂蜜金）
## - 选中即派发 pack_selected(pack_index) 续杯手牌

signal pack_selected(pack_index: int)

var _item_database: ItemDatabase = null
var _cjk_font: SystemFont = null
var _bold_font: SystemFont = null

var _backdrop: Panel = null
var _level_pill_label: Label = null
var _title_label: Label = null
var _subtitle_label: Label = null
var _cards_vbox: HBoxContainer = null
var _is_open: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cjk_font = UITheme.font()
	_bold_font = UITheme.font_bold()
	_build_ui()


func setup(item_db: ItemDatabase) -> void:
	_item_database = item_db


func is_open() -> bool:
	return _is_open


func get_ui_blockers() -> Array[Control]:
	var out: Array[Control] = []
	if _backdrop != null:
		out.append(_backdrop)
	return out


func show_draft_packs(packs: Array[Dictionary], level_reached: int, milestone_toast: String = "") -> void:
	if _backdrop == null or _cards_vbox == null or packs.is_empty():
		return

	if _level_pill_label != null:
		_level_pill_label.text = "✦ 生态等级提升 · Lv.%d" % level_reached
	if _title_label != null:
		_title_label.text = "灵感补给三选一"
	if _subtitle_label != null:
		if not milestone_toast.is_empty():
			_subtitle_label.text = "%s · 挑选 1 份补给包，为生态瓶注入新灵感" % milestone_toast
		else:
			_subtitle_label.text = "挑选 1 份补给包，为生态瓶注入新灵感"

	for ch: Node in _cards_vbox.get_children():
		_cards_vbox.remove_child(ch)
		ch.queue_free()

	for i: int in range(packs.size()):
		var pack: Dictionary = packs[i]
		_cards_vbox.add_child(_create_pack_card(pack, i))

	_is_open = true
	_backdrop.visible = true
	_backdrop.modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tw := create_tween()
	tw.tween_property(_backdrop, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func close_modal() -> void:
	_is_open = false
	if _backdrop != null:
		_backdrop.visible = false


func select_pack(pack_index: int) -> void:
	if not _is_open:
		return
	close_modal()
	pack_selected.emit(pack_index)


func _on_pack_button_pressed(pack_index: int) -> void:
	select_pack(pack_index)


func _build_ui() -> void:
	_backdrop = Panel.new()
	_backdrop.name = "DraftModalBackdrop"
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
	frame.name = "DraftModalCard"
	frame.custom_minimum_size = Vector2(676.0, 0.0)
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.add_theme_stylebox_override("panel", UITheme.v2_modal_panel(34))
	center.add_child(frame)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	frame.add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	margin.add_child(root_vbox)

	# ---- 头部：等级胶囊 + 标题 + 副标题 ----
	var head_vb := VBoxContainer.new()
	head_vb.add_theme_constant_override("separation", 4)
	root_vbox.add_child(head_vb)

	var level_pill := UITheme.pill("✦ 生态等级提升 · Lv.1", UITheme.LEAF_CONTAINER, UITheme.LEAF_ON_CONTAINER, 12, Color(0, 0, 0, 0), 0, 10, 3)
	level_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_level_pill_label = UITheme.pill_text(level_pill)
	head_vb.add_child(level_pill)

	_title_label = Label.new()
	_title_label.text = "灵感补给三选一"
	_title_label.add_theme_font_override("font", _bold_font)
	_title_label.add_theme_font_size_override("font_size", 26)
	_title_label.add_theme_color_override("font_color", UITheme.INK)
	head_vb.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.text = "挑选 1 份补给包，为生态瓶注入新灵感"
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_override("font", _cjk_font)
	_subtitle_label.add_theme_font_size_override("font_size", 13)
	_subtitle_label.add_theme_color_override("font_color", UITheme.INK_SOFT)
	head_vb.add_child(_subtitle_label)

	# ---- 三张竖向补给卡 ----
	_cards_vbox = HBoxContainer.new()
	_cards_vbox.name = "PackCardsVBox"
	_cards_vbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(_cards_vbox)

	# ---- 底部提示胶囊（主按钮样式） ----
	var hint_panel := PanelContainer.new()
	hint_panel.name = "DraftPickHint"
	hint_panel.custom_minimum_size = Vector2(0.0, 54.0)
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_theme_stylebox_override("panel", UITheme.clay_primary(27))
	root_vbox.add_child(hint_panel)
	var hint_lbl := Label.new()
	hint_lbl.text = "请挑选 1 份补给包加入手牌"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_lbl.add_theme_font_override("font", _bold_font)
	hint_lbl.add_theme_font_size_override("font_size", 17)
	hint_lbl.add_theme_color_override("font_color", UITheme.INK)
	hint_panel.add_child(hint_lbl)


func _pack_style(rarity: String, hover: bool) -> StyleBoxFlat:
	if hover:
		return UITheme.style(Color("#FFF7E2"), UITheme.RARITY_SSR, 24, 3, 4, 13, 0.36, 4.0)
	match rarity:
		"uncommon":
			return UITheme.style(Color("#FDF3DA"), UITheme.RARITY_SSR, 24, 3, 4, 10, 0.30, 4.0)
		"rare":
			return UITheme.style(Color("#F4EEFB"), UITheme.RARITY_SR, 24, 2, 4, 9, 0.24, 4.0)
		_:
			return UITheme.style(Color("#F4F7EE"), UITheme.RARITY_N, 24, 2, 4, 7, 0.12, 3.0)


func _create_pack_card(pack: Dictionary, idx: int) -> Button:
	var rarity: String = str(pack.get("rarity", "common"))
	var pack_name: String = str(pack.get("name", "补给包"))
	var pack_desc: String = str(pack.get("desc", ""))
	var items_arr: Array = pack.get("items", []) as Array

	var rarity_label: String = "基础"
	var badge_bg: Color = UITheme.RARITY_N_BADGE
	var ribbon_text: String = ""
	var pack_icon: String = "clay_theme_botany"
	var chip_border: Color = UITheme.OUTLINE_VARIANT
	var chip_font: Color = UITheme.INK
	match rarity:
		"uncommon":
			rarity_label = "精选"
			badge_bg = UITheme.RARITY_SSR_BADGE
			ribbon_text = "★ 精选推荐"
			pack_icon = "clay_item_lantern"
			chip_border = Color(UITheme.HONEY.r, UITheme.HONEY.g, UITheme.HONEY.b, 0.6)
			chip_font = UITheme.HONEY_DARK
		"rare":
			rarity_label = "稀有主题"
			badge_bg = UITheme.RARITY_SR_BADGE
			pack_icon = "clay_item_glow_crystal"

	var btn := Button.new()
	btn.name = "Btn_Pack_%d" % idx
	btn.custom_minimum_size = Vector2(0.0, 306.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	btn.add_theme_stylebox_override("normal", _pack_style(rarity, false))
	btn.add_theme_stylebox_override("hover", _pack_style(rarity, true))
	btn.add_theme_stylebox_override("pressed", UITheme.style(Color("#FDF3DA"), UITheme.HONEY_DARK, 24, 3, 2, 6, 0.24, 2.0))
	btn.pressed.connect(_on_pack_button_pressed.bind(idx))

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_theme_constant_override("margin_bottom", 12)
	btn.add_child(pad)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 7)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(vb)

	# 稀有度徽章
	var badge_center := CenterContainer.new()
	badge_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(badge_center)
	badge_center.add_child(UITheme.pill(rarity_label, badge_bg, UITheme.ON_PRIMARY, 12, Color(0, 0, 0, 0), 0, 10, 3))

	# 图标圆徽
	var icon_center := CenterContainer.new()
	icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(icon_center)
	var bubble_size: float = 62.0 if rarity == "uncommon" else 56.0
	var bubble := UITheme.icon_bubble(bubble_size, UITheme.CREAM_BRIGHT, UITheme.HONEY if rarity == "uncommon" else Color(0, 0, 0, 0), 1 if rarity == "uncommon" else 0)
	icon_center.add_child(bubble)
	var icon_holder := CenterContainer.new()
	icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(icon_holder)
	var icon_added: bool = false
	var first_item_id: String = ""
	if not items_arr.is_empty() and items_arr[0] is Dictionary:
		first_item_id = str((items_arr[0] as Dictionary).get("item_id", ""))
	var pack_tex: Texture2D = UITheme.load_clay_icon("clay_item_%s" % first_item_id) if not first_item_id.is_empty() else null
	if pack_tex == null:
		pack_tex = UITheme.load_clay_icon(pack_icon)
	if pack_tex != null:
		var ftr := TextureRect.new()
		ftr.custom_minimum_size = Vector2(42.0, 42.0)
		ftr.texture = pack_tex
		ftr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ftr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ftr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_holder.add_child(ftr)
		icon_added = true
	if not icon_added:
		icon_holder.add_child(UITheme.clay_icon("clay_leaf", 34.0))

	# 名称
	var name_lbl := Label.new()
	name_lbl.text = pack_name
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_font_override("font", _bold_font)
	name_lbl.add_theme_font_size_override("font_size", 17)
	name_lbl.add_theme_color_override("font_color", UITheme.INK)
	vb.add_child(name_lbl)

	# 简介
	var desc_lbl := Label.new()
	desc_lbl.text = pack_desc
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.max_lines_visible = 2
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.add_theme_font_override("font", _cjk_font)
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)
	vb.add_child(desc_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(spacer)

	# 内含物件胶囊
	var chips := HFlowContainer.new()
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("h_separation", 5)
	chips.add_theme_constant_override("v_separation", 5)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(chips)
	for entry_var: Variant in items_arr:
		if not (entry_var is Dictionary):
			continue
		var ed: Dictionary = entry_var as Dictionary
		chips.add_child(_create_item_chip(str(ed.get("item_id", "")), int(ed.get("count", 1)), chip_border, chip_font))

	# 精选卡顶部丝带
	if not ribbon_text.is_empty():
		var ribbon_center := CenterContainer.new()
		ribbon_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
		ribbon_center.offset_top = -13.0
		ribbon_center.offset_bottom = 11.0
		ribbon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(ribbon_center)
		var ribbon := UITheme.pill(ribbon_text, UITheme.RARITY_SSR_BADGE, UITheme.ON_PRIMARY, 11, UITheme.CREAM_BRIGHT, 1, 10, 2)
		ribbon_center.add_child(ribbon)

	return btn


func _create_item_chip(item_id: String, count: int, border_col: Color, font_col: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", UITheme.style(UITheme.CREAM_BRIGHT, border_col, 999, 1, 1, 0, 0.0, 0.0))

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 6)
	pad.add_theme_constant_override("margin_right", 8)
	pad.add_theme_constant_override("margin_top", 3)
	pad.add_theme_constant_override("margin_bottom", 3)
	chip.add_child(pad)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)

	var icon_added: bool = false
	var chip_tex: Texture2D = UITheme.load_clay_icon("clay_item_%s" % item_id)
	if chip_tex != null:
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(24.0, 24.0)
		tr.texture = chip_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tr)
		icon_added = true

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", _bold_font)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", font_col)
	if icon_added:
		lbl.text = "×%d" % count
	else:
		var item_name: String = _item_database.get_item_name(item_id) if _item_database != null else item_id
		lbl.text = "%s ×%d" % [item_name, count]
	row.add_child(lbl)

	return chip
