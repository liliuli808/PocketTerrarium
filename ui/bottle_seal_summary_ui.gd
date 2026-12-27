class_name BottleSealSummaryUI
extends Control

## v2 零惩罚“封瓶珍藏 · 生态手账”结算卡弹窗（对齐 docs/ui_redesign/stitch_v2 的 BottleSealSummaryV2）
## - 奶油手账证书卡：顶部绿意纸胶带 + 虚线证书内框 + 右上角蜂蜜金火漆印章
## - 封瓶手账胶囊 + 瓶名标题 + 博古架归档副标题 + 三行手账统计 + 蜂蜜金露珠结算条
## - 支持“开启新一瓶探索”或“留在本瓶观赏”

signal new_run_requested()
signal continue_viewing_requested()

var _cjk_font: SystemFont = null
var _bold_font: SystemFont = null
var _backdrop: Panel = null
var _title_label: Label = null
var _level_val_lbl: Label = null
var _vitality_val_lbl: Label = null
var _wonders_val_lbl: Label = null
var _dew_val_lbl: Label = null
var _shelf_stamp_lbl: Label = null
var _stamp_rank_lbl: Label = null
var _bonus_pill_lbl: Label = null
var _is_open: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cjk_font = UITheme.font()
	_bold_font = UITheme.font_bold()
	_build_ui()


func is_open() -> bool:
	return _is_open


func get_ui_blockers() -> Array[Control]:
	var out: Array[Control] = []
	if _backdrop != null:
		out.append(_backdrop)
	return out


func show_summary(summary: Dictionary) -> void:
	if _backdrop == null:
		return
	var title: String = str(summary.get("title", "生态珍藏瓶"))
	var level: int = int(summary.get("level", 1))
	var vitality: int = int(summary.get("vitality", 0))
	var wonders: int = int(summary.get("wonders_count", 0))
	var codex_cnt: int = int(summary.get("codex_count", 0))
	var reward_dew: int = int(summary.get("reward_dew", 40))
	var slot_idx: int = int(summary.get("shelf_slot", 0))

	if _title_label != null:
		_title_label.text = title
	if _level_val_lbl != null:
		_level_val_lbl.text = "Lv.%d" % level
	if _vitality_val_lbl != null:
		_vitality_val_lbl.text = "%d 活力" % vitality
	if _wonders_val_lbl != null:
		_wonders_val_lbl.text = "%d 组奇观 · %d 图鉴" % [wonders, codex_cnt]
	if _dew_val_lbl != null:
		_dew_val_lbl.text = "+%d 露珠" % reward_dew
	var rank_str: String = "B"
	var bonus_txt: String = "基础珍藏奖励"
	if level >= 5 or (vitality >= 500 and wonders >= 2):
		rank_str = "S+"
		bonus_txt = "含大师完美加成"
	elif level >= 4 or (vitality >= 300 and wonders >= 1):
		rank_str = "S"
		bonus_txt = "含奇观完美加成"
	elif level >= 2 or vitality >= 120:
		rank_str = "A"
		bonus_txt = "含生态丰茂加成"
	if _stamp_rank_lbl != null:
		_stamp_rank_lbl.text = "✦ %s ✦" % rank_str
	if _bonus_pill_lbl != null:
		_bonus_pill_lbl.text = bonus_txt
	if _shelf_stamp_lbl != null:
		if slot_idx >= 0:
			_shelf_stamp_lbl.text = "已永久录入阳光窗台博古架 · 第 %d 号展位" % (slot_idx + 1)
		else:
			_shelf_stamp_lbl.text = "博古架已满 · 可移出旧瓶后再珍藏"

	_is_open = true
	_backdrop.visible = true
	_backdrop.modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tw := create_tween()
	tw.tween_property(_backdrop, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func close_modal() -> void:
	_is_open = false
	if _backdrop != null:
		_backdrop.visible = false


func _build_ui() -> void:
	_backdrop = Panel.new()
	_backdrop.name = "SealSummaryBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	_backdrop.add_theme_stylebox_override("panel", UITheme.modal_backdrop())
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_backdrop.add_child(center)

	var card := PanelContainer.new()
	card.name = "SealJournalCard"
	card.custom_minimum_size = Vector2(632.0, 0.0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", UITheme.style(Color("#FFFDF8"), UITheme.CREAM_BRIGHT, 34, 2, 5, 22, 0.24, 8.0))
	center.add_child(card)

	# 顶部绿意纸胶带装饰
	var tape_center := CenterContainer.new()
	tape_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	tape_center.offset_top = -10.0
	tape_center.offset_bottom = 10.0
	tape_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(tape_center)
	var tape := UITheme.washi_tape(UITheme.LEAF, 132.0, 18.0)
	tape.rotation_degrees = 1.0
	tape_center.add_child(tape)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 22)
	pad.add_theme_constant_override("margin_right", 22)
	pad.add_theme_constant_override("margin_top", 24)
	pad.add_theme_constant_override("margin_bottom", 22)
	card.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	pad.add_child(vbox)

	# ---- 虚线证书手账内框 ----
	var cert := PanelContainer.new()
	cert.add_theme_stylebox_override("panel", UITheme.style(Color(UITheme.CREAM_BRIGHT.r, UITheme.CREAM_BRIGHT.g, UITheme.CREAM_BRIGHT.b, 0.72), UITheme.OUTLINE_VARIANT, 28, 2, 2, 0, 0.0, 0.0))
	vbox.add_child(cert)

	var cert_pad := MarginContainer.new()
	cert_pad.add_theme_constant_override("margin_left", 14)
	cert_pad.add_theme_constant_override("margin_right", 14)
	cert_pad.add_theme_constant_override("margin_top", 14)
	cert_pad.add_theme_constant_override("margin_bottom", 14)
	cert.add_child(cert_pad)

	var cert_vb := VBoxContainer.new()
	cert_vb.add_theme_constant_override("separation", 12)
	cert_pad.add_child(cert_vb)

	# 头部：左占位 + 居中标题列 + 右上角火漆印章
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	cert_vb.add_child(header)

	var left_spacer := Control.new()
	left_spacer.custom_minimum_size = Vector2(72.0, 1.0)
	left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(left_spacer)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.alignment = BoxContainer.ALIGNMENT_CENTER
	title_col.add_theme_constant_override("separation", 5)
	header.add_child(title_col)

	var badge_center := CenterContainer.new()
	badge_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_col.add_child(badge_center)
	badge_center.add_child(UITheme.pill("封瓶珍藏手账", UITheme.HIGHLIGHT, UITheme.HONEY_DARK, 12, Color(UITheme.HONEY.r, UITheme.HONEY.g, UITheme.HONEY.b, 0.4), 1, 12, 3))

	_title_label = Label.new()
	_title_label.text = "Lv.1 生态珍藏瓶"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.add_theme_font_override("font", _bold_font)
	_title_label.add_theme_font_size_override("font_size", 27)
	_title_label.add_theme_color_override("font_color", UITheme.INK)
	title_col.add_child(_title_label)

	_shelf_stamp_lbl = Label.new()
	_shelf_stamp_lbl.text = "已永久录入阳光窗台博古架 · 第 1 号展位"
	_shelf_stamp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shelf_stamp_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shelf_stamp_lbl.add_theme_font_override("font", _cjk_font)
	_shelf_stamp_lbl.add_theme_font_size_override("font_size", 12)
	_shelf_stamp_lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)
	title_col.add_child(_shelf_stamp_lbl)

	# 火漆印章徽章（蜂蜜金圆章，微倾）
	var stamp_holder := Control.new()
	stamp_holder.custom_minimum_size = Vector2(72.0, 72.0)
	stamp_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(stamp_holder)
	var stamp := PanelContainer.new()
	stamp.set_anchors_preset(Control.PRESET_FULL_RECT)
	stamp.offset_left = 2.0
	stamp.offset_right = -2.0
	stamp.offset_top = 2.0
	stamp.offset_bottom = -2.0
	stamp.pivot_offset = Vector2(34.0, 34.0)
	stamp.rotation_degrees = 10.0
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.add_theme_stylebox_override("panel", UITheme.style(UITheme.WAX_HONEY, UITheme.CREAM_BRIGHT, 34, 2, 2, 5, 0.28, 3.0))
	stamp_holder.add_child(stamp)
	var stamp_vb := VBoxContainer.new()
	stamp_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	stamp_vb.add_theme_constant_override("separation", 0)
	stamp_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.add_child(stamp_vb)
	var stamp_l1 := Label.new()
	stamp_l1.text = "珍藏"
	stamp_l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp_l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_l1.add_theme_font_override("font", _bold_font)
	stamp_l1.add_theme_font_size_override("font_size", 12)
	stamp_l1.add_theme_color_override("font_color", UITheme.INK)
	stamp_vb.add_child(stamp_l1)
	_stamp_rank_lbl = Label.new()
	_stamp_rank_lbl.text = "✦ B ✦"
	_stamp_rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stamp_rank_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp_rank_lbl.add_theme_font_override("font", _cjk_font)
	_stamp_rank_lbl.add_theme_font_size_override("font_size", 10)
	_stamp_rank_lbl.add_theme_color_override("font_color", UITheme.INK)
	stamp_vb.add_child(_stamp_rank_lbl)

	# ---- 统计手账列表 ----
	var stats_vb := VBoxContainer.new()
	stats_vb.add_theme_constant_override("separation", 8)
	cert_vb.add_child(stats_vb)

	var r_lvl: Dictionary = _make_stat_row("生态等级", "Lv.1", UITheme.INK, "clay_star")
	_level_val_lbl = r_lvl["value"] as Label
	stats_vb.add_child(r_lvl["row"] as Control)

	var r_vit: Dictionary = _make_stat_row("生态活力评分", "0 活力", UITheme.LEAF_DARK, "clay_leaf")
	_vitality_val_lbl = r_vit["value"] as Label
	stats_vb.add_child(r_vit["row"] as Control)

	var r_won: Dictionary = _make_stat_row("点亮生态组合", "0 组奇观 · 0 图鉴", UITheme.INK, "clay_sparkle")
	_wonders_val_lbl = r_won["value"] as Label
	stats_vb.add_child(r_won["row"] as Control)

	# ---- 结算露珠奖励条 ----
	var dew_box := PanelContainer.new()
	dew_box.add_theme_stylebox_override("panel", UITheme.style(UITheme.HIGHLIGHT, Color(UITheme.HONEY.r, UITheme.HONEY.g, UITheme.HONEY.b, 0.6), 24, 2, 3, 0, 0.0, 0.0))
	cert_vb.add_child(dew_box)
	var dew_pad := MarginContainer.new()
	dew_pad.add_theme_constant_override("margin_left", 14)
	dew_pad.add_theme_constant_override("margin_right", 14)
	dew_pad.add_theme_constant_override("margin_top", 10)
	dew_pad.add_theme_constant_override("margin_bottom", 10)
	dew_box.add_child(dew_pad)
	var dew_row := HBoxContainer.new()
	dew_row.add_theme_constant_override("separation", 10)
	dew_pad.add_child(dew_row)
	var dew_icon := UITheme.clay_icon("clay_dew", 30.0)
	dew_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dew_row.add_child(dew_icon)
	var dew_col := VBoxContainer.new()
	dew_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dew_col.add_theme_constant_override("separation", 0)
	dew_row.add_child(dew_col)
	var dew_cap := Label.new()
	dew_cap.text = "本次封瓶结算露珠"
	dew_cap.add_theme_font_override("font", _cjk_font)
	dew_cap.add_theme_font_size_override("font_size", 12)
	dew_cap.add_theme_color_override("font_color", UITheme.INK_SOFT)
	dew_col.add_child(dew_cap)
	_dew_val_lbl = Label.new()
	_dew_val_lbl.text = "+40 露珠"
	_dew_val_lbl.add_theme_font_override("font", _bold_font)
	_dew_val_lbl.add_theme_font_size_override("font_size", 21)
	_dew_val_lbl.add_theme_color_override("font_color", UITheme.HONEY_DARK)
	dew_col.add_child(_dew_val_lbl)
	var bonus_pill := UITheme.pill("基础珍藏奖励", UITheme.CREAM_BRIGHT, UITheme.HONEY_DARK, 12, Color(0, 0, 0, 0), 0, 10, 4)
	_bonus_pill_lbl = bonus_pill.get_meta("pill_label") as Label if bonus_pill.has_meta("pill_label") else null
	if _bonus_pill_lbl == null:
		for ch: Node in bonus_pill.get_children():
			if ch is MarginContainer:
				for sub: Node in ch.get_children():
					if sub is Label:
						_bonus_pill_lbl = sub as Label
						break
	dew_row.add_child(bonus_pill)

	# ---- 底部双按钮 ----
	var new_btn := Button.new()
	new_btn.name = "Btn_SealNewRun"
	new_btn.text = "开启新一瓶探索"
	new_btn.custom_minimum_size = Vector2(0.0, 56.0)
	UITheme.apply_clay_primary(new_btn, 18, 28)
	new_btn.pressed.connect(func() -> void:
		close_modal()
		new_run_requested.emit()
	)
	vbox.add_child(new_btn)

	var view_btn := Button.new()
	view_btn.name = "Btn_SealStay"
	view_btn.text = "留在本瓶观赏"
	view_btn.custom_minimum_size = Vector2(0.0, 50.0)
	UITheme.apply_clay_secondary(view_btn, 17, 25, UITheme.INK)
	view_btn.pressed.connect(func() -> void:
		close_modal()
		continue_viewing_requested.emit()
	)
	vbox.add_child(view_btn)


func _make_stat_row(caption: String, default_val: String, val_color: Color, icon_name: String = "") -> Dictionary:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", UITheme.style(UITheme.CREAM_BRIGHT, Color(UITheme.OUTLINE_VARIANT.r, UITheme.OUTLINE_VARIANT.g, UITheme.OUTLINE_VARIANT.b, 0.8), 18, 1, 2, 0, 0.0, 0.0))

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	row.add_child(pad)

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	pad.add_child(line)

	if not icon_name.is_empty():
		var row_ic := UITheme.clay_icon(icon_name, 22.0)
		row_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(row_ic)
	var cap := Label.new()
	cap.text = caption
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap.add_theme_font_override("font", _cjk_font)
	cap.add_theme_font_size_override("font_size", 14)
	cap.add_theme_color_override("font_color", UITheme.INK_SOFT)
	line.add_child(cap)

	var val := Label.new()
	val.text = default_val
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_font_override("font", _bold_font)
	val.add_theme_font_size_override("font_size", 16)
	val.add_theme_color_override("font_color", val_color)
	line.add_child(val)

	return {"row": row, "value": val}
