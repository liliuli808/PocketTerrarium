class_name GachaModalUI
extends Control

## v2 多卡池三选一抽卡界面（对齐 docs/ui_redesign/stitch_v2 的 GachaBannerV2 / GachaPickV2 / GachaSummaryV2）：
## - 顶部资源胶囊（露珠 / 抽卡券 / 今日免费）+ PityMeter 保底计数器（SR 圆点条 / SSR 分段条）
## - BannerTabs 3 个主题礼盒卡池标签（图标 + 名称 + 副标题，选中态蜂蜜金描边 + 顶部丝带角标）
## - 卡池说明条 + SegmentedProgress 四色概率分段条与图例
## - 中央 3 个 GiftCardBack 礼盒卡背（十字丝带 + 蝴蝶结徽章 + 手账微倾），翻开后为 RarityCard（N/R/SR/SSR 四档光效）
## - 单抽（每日免费 → 抽卡券 → 露珠，蜂蜜金主按钮）与五连抽（9 折，苔藓绿按钮 + 「必得 R+」角标）
## - 五连抽支持「一键挑选最优礼盒」逐组自动选最优礼盒，结束后以 ResultRow 汇总本次全部收获

const RARITY_COLORS: Dictionary = {
	"N": UITheme.RARITY_N,
	"R": UITheme.RARITY_R,
	"SR": UITheme.RARITY_SR,
	"SSR": UITheme.RARITY_SSR,
}
const RARITY_GLOWS: Dictionary = {
	"N": UITheme.RARITY_N_SOFT,
	"R": UITheme.RARITY_R_SOFT,
	"SR": UITheme.RARITY_SR_SOFT,
	"SSR": UITheme.RARITY_SSR_SOFT,
}
const RARITY_LABELS: Dictionary = {
	"N": "N · 普通",
	"R": "R · 稀有",
	"SR": "SR · 史诗",
	"SSR": "SSR · 传说",
}
const CATEGORY_ICON: Dictionary = {
	"terrain": "clay_cat_terrain",
	"plant": "clay_cat_plant",
	"building": "clay_cat_building",
	"animal": "clay_cat_animal",
	"consumable": "clay_cat_consumable",
	"blessing": "clay_cat_blessing",
}
const CATEGORY_NAMES: Dictionary = {
	"terrain": "地形",
	"plant": "植物",
	"building": "建筑",
	"animal": "动物",
	"consumable": "道具",
	"blessing": "祝福",
}
const CATEGORY_SUBTITLES: Dictionary = {
	"terrain": "秘境地形",
	"plant": "地表植物",
	"building": "微缩建筑",
	"animal": "秘境萌宠",
	"consumable": "催熟道具",
	"blessing": "肉鸽祝福",
}
## 卡池标签展示元数据：id -> [粘土图标名, 顶部丝带角标, 副标题]
const BANNER_META: Dictionary = {
	"banner_forest_mix": ["clay_theme_forest", "推荐 · 全品类", "全品类 · 新手首选"],
	"banner_botany_greenhouse": ["clay_theme_botany", "植物 · 催熟露", "植物 · 催熟露"],
	"banner_pet_footprint": ["clay_theme_pet", "动物 · 零食", "动物 · 零食"],
}
const RARITY_ORDER: Array = ["N", "R", "SR", "SSR"]
const CARD_LABELS: Array = ["礼盒 I", "礼盒 II", "礼盒 III"]
const CARD_TILTS: Array = [-2.0, 0.0, 2.0]

var _gacha: GachaDraftSystem = null
var _item_database: ItemDatabase = null
var _feedback: FeedbackManager = null
var _cjk_font: SystemFont = null
var _bold_font: SystemFont = null

var _backdrop: Panel = null
var _frame: PanelContainer = null
var _is_open: bool = false
var _state: String = "idle" # idle / revealing / choosing / summary
var _current_offers: Array[Dictionary] = []
var _last_results: Array[Dictionary] = []
var _summary_results: Array[Dictionary] = []
var _last_pull_count: int = 1
var _current_group_index: int = 0
var _total_groups: int = 1

# 顶部与状态控件
var _dew_label: Label = null
var _ticket_label: Label = null
var _daily_label: Label = null
var _sr_pity_label: Label = null
var _ssr_pity_label: Label = null
var _sr_dots: Array[Panel] = []
var _ssr_segs: Array[Panel] = []
var _banner_desc_label: Label = null
var _prob_segments: Array[Panel] = []
var _prob_legend_labels: Array[Label] = []
var _progress_label: Label = null
var _toast_label: Label = null
var _progress_chip: PanelContainer = null
var _progress_chip_label: Label = null
var _session_strip: PanelContainer = null
var _session_dew_label: Label = null
var _session_pity_label: Label = null

# 按状态显示 / 隐藏的区块
var _status_row: HBoxContainer = null
var _pity_row: HBoxContainer = null
var _tabs_row: HBoxContainer = null
var _banner_info_panel: PanelContainer = null

# 卡池标签
var _banner_tabs: Dictionary = {} # banner_id -> Button
var _banner_tab_labels: Dictionary = {} # banner_id -> Label
var _banner_tab_icons: Dictionary = {} # banner_id -> TextureRect
var _banner_tab_subs: Dictionary = {} # banner_id -> Label
var _banner_tab_ribbons: Dictionary = {} # banner_id -> PanelContainer

# 卡牌区域
var _cards_row: HBoxContainer = null
var _card_buttons: Array[Button] = []
var _card_bodies: Array[VBoxContainer] = []
var _card_holders: Array[Control] = []
var _card_backs: Array[Control] = []
var _card_ribbons: Array[PanelContainer] = []

# 汇总面板
var _summary_box: VBoxContainer = null
var _summary_list: VBoxContainer = null
var _summary_total_label: Label = null
var _summary_footer: HBoxContainer = null
var _summary_accept_btn: Button = null
var _summary_again_btn: Button = null

# 操作按钮
var _legend_row: HBoxContainer = null
var _actions_row: HBoxContainer = null
var _single_btn: Button = null
var _five_btn: Button = null
var _five_badge: PanelContainer = null
var _quick_btn: Button = null
var _close_btn: Button = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cjk_font = UITheme.font()
	_bold_font = UITheme.font_bold()
	_build_ui()


func setup(gacha: GachaDraftSystem, item_db: ItemDatabase, feedback: FeedbackManager = null) -> void:
	_gacha = gacha
	_item_database = item_db
	_feedback = feedback
	if _gacha != null:
		if not _gacha.gacha_state_changed.is_connected(_on_gacha_state_changed):
			_gacha.gacha_state_changed.connect(_on_gacha_state_changed)
		if not _gacha.banner_changed.is_connected(_on_banner_changed):
			_gacha.banner_changed.connect(_on_banner_changed)
		_bind_banner_tabs()
	refresh_header()
	_reset_to_idle()


func is_open() -> bool:
	return _is_open


func get_ui_blockers() -> Array[Control]:
	var out: Array[Control] = []
	if _backdrop != null:
		out.append(_backdrop)
	return out


func get_state() -> String:
	return _state


func get_card_count() -> int:
	return _card_buttons.size()


func get_current_offers() -> Array[Dictionary]:
	return _current_offers.duplicate(true)


func open_modal(banner_id: String = "") -> void:
	if _backdrop == null:
		return
	if _gacha != null and not banner_id.is_empty():
		_gacha.set_active_banner(banner_id)
	_reset_to_idle()
	refresh_header()
	_is_open = true
	_backdrop.visible = true
	_backdrop.modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tw := create_tween()
	tw.tween_property(_backdrop, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func close_modal() -> void:
	if _gacha != null and _gacha.has_active_session():
		_gacha.cancel_session()
	_is_open = false
	_state = "idle"
	if _backdrop != null:
		_backdrop.visible = false


func select_banner(banner_id: String) -> void:
	if _gacha == null:
		return
	if _gacha.has_active_session():
		_show_toast("请先完成当前礼盒的三选一哦")
		return
	if _gacha.set_active_banner(banner_id):
		if _feedback != null:
			_feedback.play_ui_click()
		refresh_header()


func refresh_header() -> void:
	if _gacha == null:
		return
	var pity: Dictionary = _gacha.get_pity_state()
	var dew: int = _gacha.economy_manager.dew if _gacha.economy_manager != null else 0
	var tickets: int = int(pity.get("free_tickets", 0))
	var daily_rem: int = int(pity.get("daily_free_remaining", 0))
	var daily_lim: int = int(pity.get("daily_free_limit", 3))
	if _dew_label != null:
		_dew_label.text = "露珠 %d" % dew
	if _ticket_label != null:
		_ticket_label.text = "抽卡券 ×%d" % tickets
	if _daily_label != null:
		_daily_label.text = "✦ 今日免费 %d/%d" % [daily_rem, daily_lim]

	# PityMeter 保底计数器
	var since_sr: int = int(pity.get("pulls_since_sr", 0))
	var since_ssr: int = int(pity.get("pulls_since_ssr", 0))
	var until_sr: int = int(pity.get("pulls_until_sr", 5))
	var until_ssr: int = int(pity.get("pulls_until_ssr", 15))
	if _sr_pity_label != null:
		_sr_pity_label.text = "SR 保底 · 还差 %d 抽" % until_sr
	if _ssr_pity_label != null:
		_ssr_pity_label.text = "SSR 保底 · 还差 %d 抽" % until_ssr
	for i: int in range(_sr_dots.size()):
		var filled: bool = i < since_sr
		UITheme.set_dot_style(_sr_dots[i], UITheme.RARITY_SR if filled else UITheme.SURFACE_HIGH, Color(0, 0, 0, 0) if filled else UITheme.OUTLINE_VARIANT, 0 if filled else 1)
	for i: int in range(_ssr_segs.size()):
		var filled_seg: bool = i < int(since_ssr / 3)
		_ssr_segs[i].add_theme_stylebox_override("panel", UITheme.style(UITheme.RARITY_SSR if filled_seg else UITheme.SURFACE_HIGH, Color(0, 0, 0, 0), 5, 0, 0, 0, 0.0, 0.0))

	# 抽卡进行中的精简状态条
	if _session_dew_label != null:
		_session_dew_label.text = "露珠 %d · 免费 %d/%d" % [dew, daily_rem, daily_lim]
	if _session_pity_label != null:
		_session_pity_label.text = "SR 保底 %d/5 · SSR 保底 %d/15" % [since_sr, since_ssr]

	_refresh_banner_tabs()
	_refresh_banner_desc()
	_refresh_progress_chip()
	_refresh_action_buttons()


func _refresh_banner_tabs() -> void:
	if _gacha == null:
		return
	var active_id: String = _gacha.get_active_banner_id()
	for bid_var: Variant in _banner_tabs.keys():
		var bid: String = str(bid_var)
		var btn: Button = _banner_tabs[bid] as Button
		var lbl: Label = _banner_tab_labels[bid] as Label
		var icon_lbl: TextureRect = _banner_tab_icons.get(bid, null) as TextureRect
		var sub_lbl: Label = _banner_tab_subs.get(bid, null) as Label
		var ribbon: PanelContainer = _banner_tab_ribbons.get(bid, null) as PanelContainer
		var selected: bool = bid == active_id
		if selected:
			btn.add_theme_stylebox_override("normal", UITheme.style(UITheme.HIGHLIGHT, UITheme.HONEY, 20, 3, 4, 10, 0.28, 4.0))
			btn.add_theme_stylebox_override("hover", UITheme.style(UITheme.HIGHLIGHT.lightened(0.03), UITheme.HONEY, 20, 3, 4, 12, 0.30, 4.0))
			btn.add_theme_stylebox_override("pressed", UITheme.style(UITheme.SURFACE_HIGH, UITheme.HONEY_DARK, 20, 3, 1, 3, 0.16, 2.0))
			lbl.add_theme_color_override("font_color", UITheme.INK)
			if icon_lbl != null:
				icon_lbl.modulate = Color(1, 1, 1, 1.0)
			if sub_lbl != null:
				sub_lbl.visible = false
		else:
			btn.add_theme_stylebox_override("normal", UITheme.style(Color(UITheme.CREAM.r, UITheme.CREAM.g, UITheme.CREAM.b, 0.92), UITheme.OUTLINE_VARIANT, 20, 2, 3, 4, 0.09, 2.0))
			btn.add_theme_stylebox_override("hover", UITheme.style(UITheme.SURFACE_LOWEST, UITheme.OUTLINE, 20, 2, 3, 6, 0.12, 2.0))
			btn.add_theme_stylebox_override("pressed", UITheme.secondary_btn_pressed(20))
			lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)
			if icon_lbl != null:
				icon_lbl.modulate = Color(1, 1, 1, 0.72)
			if sub_lbl != null:
				sub_lbl.visible = true
		if ribbon != null:
			ribbon.visible = selected


func _refresh_banner_desc() -> void:
	if _gacha == null or _banner_desc_label == null:
		return
	var banner: Dictionary = _gacha.get_active_banner()
	if banner.is_empty():
		return
	var weights: Dictionary = banner.get("rarity_weights", {}) as Dictionary
	var total_w: int = 0
	for v: Variant in weights.values():
		total_w += int(v)
	_banner_desc_label.text = "%s · 池子内容：%s" % [
		str(banner.get("desc", "")),
		"、".join(_category_names(banner.get("pool_categories", []) as Array)),
	]
	for i: int in range(RARITY_ORDER.size()):
		var r: String = RARITY_ORDER[i]
		var w: int = int(weights.get(r, 0))
		var pct: int = int(roundf(float(w) * 100.0 / float(maxi(1, total_w))))
		if i < _prob_segments.size():
			var seg: Panel = _prob_segments[i]
			seg.visible = w > 0
			seg.size_flags_stretch_ratio = maxf(0.01, float(w))
			seg.add_theme_stylebox_override("panel", UITheme.style(UITheme.rarity_color(r), Color(0, 0, 0, 0), 5, 0, 0, 0, 0.0, 0.0))
		if i < _prob_legend_labels.size():
			_prob_legend_labels[i].text = "%s %d%%" % [r, pct]


func _category_names(cats: Array) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for c_var: Variant in cats:
		out.append(str(CATEGORY_NAMES.get(str(c_var), str(c_var))))
	return out


func _refresh_progress_chip() -> void:
	if _progress_chip == null or _progress_chip_label == null:
		return
	if _total_groups > 1:
		var dots: String = ""
		for i: int in range(_total_groups):
			dots += "●" if i <= _current_group_index else "○"
		_progress_chip_label.text = "第 %d / %d 组 · %s" % [mini(_current_group_index + 1, _total_groups), _total_groups, dots]
	else:
		_progress_chip_label.text = "✦ 单抽 · 3 选 1"


func _style_action_button(btn: Button, enabled: bool, green: bool) -> void:
	if btn == null:
		return
	if enabled:
		if green:
			UITheme.apply_clay_green(btn, 17, 28)
		else:
			UITheme.apply_clay_primary(btn, 17, 28)
		btn.add_theme_color_override("font_disabled_color", UITheme.INK_SOFT)
	else:
		UITheme.apply_clay_primary(btn, 17, 28)
		for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
			btn.add_theme_color_override(key, UITheme.INK_SOFT)
		var dis: StyleBoxFlat = UITheme.clay_disabled(28)
		btn.add_theme_stylebox_override("normal", dis)
		btn.add_theme_stylebox_override("hover", dis)
		btn.add_theme_stylebox_override("pressed", dis)
		btn.add_theme_stylebox_override("disabled", dis)


func _refresh_action_buttons() -> void:
	if _gacha == null:
		return
	var banner_id: String = _gacha.get_active_banner_id()
	var session_active: bool = _gacha.has_active_session()
	var single_plan: Dictionary = _gacha.get_pull_plan(banner_id, 1)
	var five_plan: Dictionary = _gacha.get_pull_plan(banner_id, 5)

	if _single_btn != null:
		var s_ok: bool = bool(single_plan.get("ok", false)) and not session_active
		_single_btn.disabled = not s_ok
		if session_active:
			match str(single_plan.get("method", "dew")):
				"daily_free":
					_single_btn.text = "免费单抽 (进行中)"
				"ticket":
					_single_btn.text = "券单抽 (进行中)"
				_:
					_single_btn.text = "单抽 (进行中)"
		else:
			match str(single_plan.get("method", "dew")):
				"daily_free":
					_single_btn.text = "免费单抽 (%d/%d)" % [_gacha.get_daily_free_remaining(), _gacha.get_daily_free_limit()]
				"ticket":
					_single_btn.text = "券单抽 · 剩余 %d 张" % _gacha.get_free_tickets()
				_:
					_single_btn.text = "单抽 · %d 露珠" % int(single_plan.get("cost_dew", 0))
		_style_action_button(_single_btn, s_ok, false)

	if _five_btn != null:
		var f_ok: bool = bool(five_plan.get("ok", false)) and not session_active
		_five_btn.disabled = not f_ok
		if session_active:
			_five_btn.text = "五连抽 (进行中)"
		elif str(five_plan.get("method", "dew")) == "ticket":
			_five_btn.text = "五连抽 · 券 ×5"
		else:
			_five_btn.text = "五连抽 9 折 · %d 露珠" % int(five_plan.get("cost_dew", 0))
		_style_action_button(_five_btn, f_ok, true)
		if _five_badge != null:
			_five_badge.visible = f_ok
			_layout_five_badge()

	if _quick_btn != null:
		_quick_btn.visible = session_active and _state == "choosing" and _gacha.get_session_total_groups() > 1
		_quick_btn.disabled = _state != "choosing"


func _layout_five_badge() -> void:
	if _five_badge == null or _five_btn == null:
		return
	var sz: Vector2 = _five_badge.get_combined_minimum_size()
	_five_badge.size = sz
	_five_badge.position = Vector2(maxf(0.0, _five_btn.size.x - sz.x - 18.0), -10.0)


func _apply_state_visibility() -> void:
	var idle: bool = _state == "idle"
	var summary: bool = _state == "summary"
	var in_session: bool = _state == "revealing" or _state == "choosing"
	if _status_row != null:
		_status_row.visible = idle
	if _pity_row != null:
		_pity_row.visible = idle
	if _tabs_row != null:
		_tabs_row.visible = idle
	if _banner_info_panel != null:
		_banner_info_panel.visible = idle
	if _session_strip != null:
		_session_strip.visible = in_session
	if _progress_chip != null:
		_progress_chip.visible = in_session
	if _cards_row != null:
		_cards_row.visible = not summary
	if _progress_label != null:
		_progress_label.visible = not summary
	if _legend_row != null:
		_legend_row.visible = _state == "choosing"
	if _actions_row != null:
		_actions_row.visible = not summary
	if _summary_box != null:
		_summary_box.visible = summary


# ------------------------------------------------------------
# 抽取操作
# ------------------------------------------------------------

func press_single() -> void:
	if _gacha == null or _state == "revealing" or _state == "choosing":
		return
	var res: Dictionary = _gacha.start_pull(_gacha.get_active_banner_id(), 1)
	if not bool(res.get("ok", false)):
		_show_toast(str(res.get("reason", "无法抽取")))
		if _feedback != null:
			_feedback.play_ui_click()
		return
	_last_pull_count = 1
	_after_pull_started(res)


func press_five() -> void:
	if _gacha == null or _state == "revealing" or _state == "choosing":
		return
	var res: Dictionary = _gacha.start_pull(_gacha.get_active_banner_id(), 5)
	if not bool(res.get("ok", false)):
		_show_toast(str(res.get("reason", "无法抽取")))
		if _feedback != null:
			_feedback.play_ui_click()
		return
	_last_pull_count = 5
	_after_pull_started(res)


func _after_pull_started(res: Dictionary) -> void:
	_last_results.clear()
	_hide_summary()
	_toast_label.text = ""
	if _feedback != null:
		_feedback.play_ui_click()
		_feedback.play_sfx("bell_twinkle")
		_feedback.trigger_haptic(18)
	refresh_header()
	_show_group(0, int(res.get("count", 1)))


func _show_group(group_index: int, total_groups: int) -> void:
	if _gacha == null:
		return
	_current_offers = _gacha.get_current_offers()
	_current_group_index = group_index
	_total_groups = total_groups
	_state = "revealing"
	if _progress_label != null:
		if total_groups > 1:
			_progress_label.text = "点击翻开礼盒，3 选 1 带走你的心头好"
		else:
			_progress_label.text = "点击翻开礼盒，3 选 1 带走你的心头好"
	_apply_state_visibility()
	_refresh_progress_chip()
	_refresh_action_buttons()

	for i: int in range(_card_buttons.size()):
		var btn: Button = _card_buttons[i]
		btn.disabled = false
		btn.scale = Vector2.ONE
		btn.pivot_offset = btn.size * 0.5
		_set_card_hidden(i, true)
		var offer: Dictionary = _current_offers[i] if i < _current_offers.size() else {}
		var delay: float = 0.08 + 0.07 * float(i)
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_property(btn, "scale:x", 0.04, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(_set_card_face.bind(i, offer))
		tw.tween_property(btn, "scale:x", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if i == _card_buttons.size() - 1:
			tw.tween_callback(_on_reveal_finished)


func _on_reveal_finished() -> void:
	if _state != "revealing":
		return
	_state = "choosing"
	_apply_state_visibility()
	_refresh_action_buttons()


func choose_card(card_index: int) -> void:
	if _gacha == null or _state != "choosing":
		return
	var res: Dictionary = _gacha.pick_offer(card_index)
	if not bool(res.get("ok", false)):
		_show_toast(str(res.get("reason", "无法选择")))
		return
	_handle_pick_result(res, card_index)


func press_quick_pick() -> void:
	if _gacha == null or _state != "choosing":
		return
	var res: Dictionary = _gacha.pick_best_current()
	if not bool(res.get("ok", false)):
		_show_toast(str(res.get("reason", "无法选择")))
		return
	_handle_pick_result(res, -1)


func _handle_pick_result(res: Dictionary, _chosen_index: int) -> void:
	_last_results.append(res)
	if _feedback != null:
		_feedback.play_sfx("chime_soft" if str(res.get("rarity", "N")) in ["N", "R"] else "harp_sparkle")
		_feedback.trigger_haptic(20)
	_toast_label.text = "获得：%s" % _describe_result(res)
	_state = "revealing"
	_apply_state_visibility()
	_refresh_action_buttons()
	if bool(res.get("has_more", false)):
		var next_gi: int = int(res.get("group_index", 0))
		var total_groups: int = _gacha.get_session_total_groups()
		var tw := create_tween()
		tw.tween_interval(0.32)
		tw.tween_callback(_show_group.bind(next_gi, total_groups))
	else:
		var tw2 := create_tween()
		tw2.tween_interval(0.28)
		tw2.tween_callback(_show_summary.bind(res.get("results", _last_results) as Array))


# ------------------------------------------------------------
# 汇总
# ------------------------------------------------------------

func _show_summary(results: Array) -> void:
	_state = "summary"
	_summary_results.clear()
	for r_var: Variant in results:
		if r_var is Dictionary:
			_summary_results.append(r_var as Dictionary)
	if _summary_box == null:
		return
	for ch: Node in _summary_list.get_children():
		_summary_list.remove_child(ch)
		ch.queue_free()
	for r: Dictionary in _summary_results:
		_summary_list.add_child(_create_summary_row(r))
	var refund_total: int = 0
	for r: Dictionary in _summary_results:
		if bool(r.get("maxed", false)):
			refund_total += int(r.get("refund_dew", 0))
	if _summary_total_label != null:
		if refund_total > 0:
			_summary_total_label.text = "共 %d 件 · 露珠返还 +%d 露珠" % [_summary_results.size(), refund_total]
		else:
			_summary_total_label.text = "共 %d 件 · 已全部收入手账背包" % _summary_results.size()
	if _summary_again_btn != null:
		_summary_again_btn.text = "再抽一次" if _last_pull_count == 1 else "再来五连"
	_apply_state_visibility()
	refresh_header()


func _hide_summary() -> void:
	if _summary_box != null:
		_summary_box.visible = false


func _reset_to_idle() -> void:
	_state = "idle"
	_current_offers.clear()
	_current_group_index = 0
	_total_groups = 1
	_hide_summary()
	if _progress_label != null:
		_progress_label.text = "点击抽取，翻开 3 个礼盒选 1 个心头好"
	if _toast_label != null:
		_toast_label.text = ""
	for i: int in range(_card_buttons.size()):
		_set_card_hidden(i, true)
		_card_buttons[i].disabled = false
	_apply_state_visibility()
	_refresh_action_buttons()


func _describe_result(res: Dictionary) -> String:
	var name_str: String = str(res.get("name", res.get("id", "")))
	var rarity: String = str(res.get("rarity", "N"))
	if bool(res.get("maxed", false)):
		return "【%s·%s】已满星，转化为 +%d 露珠" % [rarity, name_str, int(res.get("refund_dew", 0))]
	if str(res.get("kind", "item")) == "blessing":
		return "【%s】%s Lv.%d" % [rarity, name_str, int(res.get("blessing_level", 1))]
	if bool(res.get("star_up", false)):
		return "【%s】%s 升星至 ★%d！" % [rarity, name_str, int(res.get("new_star", 2))]
	if bool(res.get("is_new", false)):
		return "【%s】%s（NEW）" % [rarity, name_str]
	return "【%s】%s" % [rarity, name_str]


# ------------------------------------------------------------
# 界面构建
# ------------------------------------------------------------

func _build_ui() -> void:
	_backdrop = Panel.new()
	_backdrop.name = "GachaModalBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	_backdrop.add_theme_stylebox_override("panel", UITheme.modal_backdrop())
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_backdrop.add_child(center)

	_frame = PanelContainer.new()
	_frame.name = "GachaModalFrame"
	_frame.custom_minimum_size = Vector2(676.0, 0.0)
	_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_frame.add_theme_stylebox_override("panel", UITheme.v2_modal_panel(34))
	center.add_child(_frame)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	_frame.add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	# ---- 标题行 ----
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)

	var title := Label.new()
	title.text = "生态礼盒 · 三选一"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", _bold_font)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", UITheme.INK)
	header.add_child(title)

	_progress_chip = UITheme.pill("✦ 单抽 · 3 选 1", UITheme.HIGHLIGHT, UITheme.HONEY_DARK, 13, UITheme.HONEY, 1, 12, 4)
	_progress_chip.visible = false
	_progress_chip_label = UITheme.pill_text(_progress_chip)
	header.add_child(_progress_chip)

	_close_btn = Button.new()
	_close_btn.name = "Btn_GachaClose"
	_close_btn.text = "✕"
	_close_btn.custom_minimum_size = Vector2(46.0, 46.0)
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.add_theme_font_override("font", _bold_font)
	_close_btn.add_theme_font_size_override("font_size", 19)
	_close_btn.add_theme_color_override("font_color", UITheme.INK)
	_close_btn.add_theme_color_override("font_hover_color", UITheme.INK)
	_close_btn.add_theme_color_override("font_pressed_color", UITheme.INK)
	_close_btn.add_theme_stylebox_override("normal", UITheme.style(UITheme.CREAM_BRIGHT, UITheme.OUTLINE_VARIANT, 23, 2, 2, 4, 0.12, 2.0))
	_close_btn.add_theme_stylebox_override("hover", UITheme.circle_hover())
	_close_btn.add_theme_stylebox_override("pressed", UITheme.circle_pressed())
	_close_btn.pressed.connect(close_modal)
	header.add_child(_close_btn)

	# ---- 资源胶囊行 ----
	_status_row = HBoxContainer.new()
	_status_row.add_theme_constant_override("separation", 8)
	root.add_child(_status_row)

	var dew_pill := UITheme.pill("露珠 0", UITheme.CREAM_BRIGHT, UITheme.INK, 13, UITheme.OUTLINE_VARIANT, 1, 12, 4)
	_dew_label = UITheme.pill_text(dew_pill)
	_status_row.add_child(dew_pill)

	var ticket_pill := UITheme.pill("抽卡券 ×0", UITheme.CREAM_BRIGHT, UITheme.INK, 13, UITheme.OUTLINE_VARIANT, 1, 12, 4)
	_ticket_label = UITheme.pill_text(ticket_pill)
	_status_row.add_child(ticket_pill)

	var daily_pill := UITheme.pill("✦ 今日免费 3/3", UITheme.HIGHLIGHT, UITheme.HONEY_DARK, 13, UITheme.HONEY, 1, 12, 4)
	_daily_label = UITheme.pill_text(daily_pill)
	_status_row.add_child(daily_pill)

	var status_spacer := Control.new()
	status_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_row.add_child(status_spacer)

	var reset_hint := Label.new()
	reset_hint.text = "每日 0 点重置免费抽"
	reset_hint.add_theme_font_override("font", _cjk_font)
	reset_hint.add_theme_font_size_override("font_size", 12)
	reset_hint.add_theme_color_override("font_color", UITheme.MUTED)
	_status_row.add_child(reset_hint)

	# ---- PityMeter 保底计数器 ----
	_pity_row = HBoxContainer.new()
	_pity_row.add_theme_constant_override("separation", 10)
	root.add_child(_pity_row)

	var sr_meter := _build_pity_card(true)
	_pity_row.add_child(sr_meter["panel"] as Control)
	_sr_pity_label = sr_meter["label"] as Label
	var ssr_meter := _build_pity_card(false)
	_pity_row.add_child(ssr_meter["panel"] as Control)
	_ssr_pity_label = ssr_meter["label"] as Label

	# ---- BannerTabs 卡池标签 ----
	_tabs_row = HBoxContainer.new()
	_tabs_row.name = "BannerTabsRow"
	_tabs_row.add_theme_constant_override("separation", 10)
	root.add_child(_tabs_row)
	for i: int in range(3):
		_tabs_row.add_child(_create_banner_tab(i))

	# ---- 卡池说明 + SegmentedProgress 概率条 ----
	_banner_info_panel = PanelContainer.new()
	_banner_info_panel.name = "BannerInfoPanel"
	_banner_info_panel.add_theme_stylebox_override("panel", UITheme.style(UITheme.SURFACE_LOW, UITheme.OUTLINE_VARIANT, 20, 1, 2, 0, 0.0, 0.0))
	root.add_child(_banner_info_panel)

	var info_pad := MarginContainer.new()
	info_pad.add_theme_constant_override("margin_left", 14)
	info_pad.add_theme_constant_override("margin_right", 14)
	info_pad.add_theme_constant_override("margin_top", 10)
	info_pad.add_theme_constant_override("margin_bottom", 10)
	_banner_info_panel.add_child(info_pad)

	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 7)
	info_pad.add_child(info_vb)

	_banner_desc_label = Label.new()
	_banner_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_desc_label.add_theme_font_override("font", _cjk_font)
	_banner_desc_label.add_theme_font_size_override("font_size", 13)
	_banner_desc_label.add_theme_color_override("font_color", UITheme.INK_SOFT)
	info_vb.add_child(_banner_desc_label)

	var prob_bar := HBoxContainer.new()
	prob_bar.name = "RarityProbabilityBar"
	prob_bar.add_theme_constant_override("separation", 0)
	prob_bar.custom_minimum_size = Vector2(0.0, 10.0)
	info_vb.add_child(prob_bar)
	for r: String in RARITY_ORDER:
		var seg := Panel.new()
		seg.custom_minimum_size = Vector2(0.0, 10.0)
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.size_flags_stretch_ratio = 1.0
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seg.add_theme_stylebox_override("panel", UITheme.style(UITheme.rarity_color(r), Color(0, 0, 0, 0), 5, 0, 0, 0, 0.0, 0.0))
		prob_bar.add_child(seg)
		_prob_segments.append(seg)

	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", 0)
	info_vb.add_child(legend)
	for r: String in RARITY_ORDER:
		var item := HBoxContainer.new()
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.alignment = BoxContainer.ALIGNMENT_CENTER
		item.add_theme_constant_override("separation", 5)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		legend.add_child(item)
		item.add_child(UITheme.make_dot(10.0, UITheme.rarity_color(r)))
		var leg_lbl := Label.new()
		leg_lbl.text = "%s 0%%" % r
		leg_lbl.add_theme_font_override("font", _cjk_font)
		leg_lbl.add_theme_font_size_override("font_size", 12)
		leg_lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)
		item.add_child(leg_lbl)
		_prob_legend_labels.append(leg_lbl)

	# ---- 抽卡进行中的精简状态条 ----
	_session_strip = PanelContainer.new()
	_session_strip.name = "SessionStatusStrip"
	_session_strip.visible = false
	_session_strip.add_theme_stylebox_override("panel", UITheme.style(UITheme.SURFACE_LOW, UITheme.OUTLINE_VARIANT, 18, 1, 2, 0, 0.0, 0.0))
	root.add_child(_session_strip)
	var strip_pad := MarginContainer.new()
	strip_pad.add_theme_constant_override("margin_left", 16)
	strip_pad.add_theme_constant_override("margin_right", 16)
	strip_pad.add_theme_constant_override("margin_top", 6)
	strip_pad.add_theme_constant_override("margin_bottom", 6)
	_session_strip.add_child(strip_pad)
	var strip_row := HBoxContainer.new()
	strip_row.add_theme_constant_override("separation", 10)
	strip_pad.add_child(strip_row)
	_session_dew_label = Label.new()
	_session_dew_label.text = "露珠 0 · 免费 3/3"
	_session_dew_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_session_dew_label.add_theme_font_override("font", _bold_font)
	_session_dew_label.add_theme_font_size_override("font_size", 13)
	_session_dew_label.add_theme_color_override("font_color", UITheme.INK)
	strip_row.add_child(_session_dew_label)
	_session_pity_label = Label.new()
	_session_pity_label.text = "SR 保底 0/5 · SSR 保底 0/15"
	_session_pity_label.add_theme_font_override("font", _cjk_font)
	_session_pity_label.add_theme_font_size_override("font_size", 13)
	_session_pity_label.add_theme_color_override("font_color", UITheme.INK_SOFT)
	strip_row.add_child(_session_pity_label)

	# ---- 三选一卡牌区 ----
	_cards_row = HBoxContainer.new()
	_cards_row.name = "GachaCardsRow"
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.add_theme_constant_override("separation", 12)
	root.add_child(_cards_row)
	for i: int in range(3):
		var card := _create_card_slot(i)
		_cards_row.add_child(card)

	_progress_label = Label.new()
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_progress_label.add_theme_font_override("font", _cjk_font)
	_progress_label.add_theme_font_size_override("font_size", 15)
	_progress_label.add_theme_color_override("font_color", UITheme.INK_SOFT)
	root.add_child(_progress_label)

	# ---- 汇总面板 ----
	_summary_box = VBoxContainer.new()
	_summary_box.name = "GachaSummaryBox"
	_summary_box.visible = false
	_summary_box.add_theme_constant_override("separation", 10)
	root.add_child(_summary_box)

	var confetti := Label.new()
	confetti.text = "✦   ✧   ✦"
	confetti.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confetti.add_theme_font_override("font", _cjk_font)
	confetti.add_theme_font_size_override("font_size", 15)
	confetti.add_theme_color_override("font_color", UITheme.HONEY_DARK)
	_summary_box.add_child(confetti)

	var summary_title := Label.new()
	summary_title.text = "本次礼盒收获"
	summary_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_title.add_theme_font_override("font", _bold_font)
	summary_title.add_theme_font_size_override("font_size", 25)
	summary_title.add_theme_color_override("font_color", UITheme.INK)
	_summary_box.add_child(summary_title)

	var summary_sub := Label.new()
	summary_sub.text = "已全部收入你的生态手账背包"
	summary_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_sub.add_theme_font_override("font", _cjk_font)
	summary_sub.add_theme_font_size_override("font_size", 13)
	summary_sub.add_theme_color_override("font_color", UITheme.INK_SOFT)
	_summary_box.add_child(summary_sub)

	_summary_list = VBoxContainer.new()
	_summary_list.name = "GachaSummaryList"
	_summary_list.add_theme_constant_override("separation", 8)
	_summary_box.add_child(_summary_list)

	var total_center := CenterContainer.new()
	total_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_summary_box.add_child(total_center)
	var total_pill := UITheme.pill("共 0 件", UITheme.HIGHLIGHT, UITheme.HONEY_DARK, 14, UITheme.HONEY, 1, 18, 6)
	_summary_total_label = UITheme.pill_text(total_pill)
	total_center.add_child(total_pill)

	_summary_footer = HBoxContainer.new()
	_summary_footer.add_theme_constant_override("separation", 10)
	_summary_box.add_child(_summary_footer)

	_summary_accept_btn = Button.new()
	_summary_accept_btn.name = "Btn_GachaSummaryAccept"
	_summary_accept_btn.text = "收下礼物"
	_summary_accept_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_accept_btn.custom_minimum_size = Vector2(0.0, 54.0)
	UITheme.apply_clay_primary(_summary_accept_btn, 18, 27)
	_summary_accept_btn.pressed.connect(_on_summary_accept)
	_summary_footer.add_child(_summary_accept_btn)

	_summary_again_btn = Button.new()
	_summary_again_btn.name = "Btn_GachaSummaryAgain"
	_summary_again_btn.text = "再抽一次"
	_summary_again_btn.custom_minimum_size = Vector2(164.0, 54.0)
	UITheme.apply_clay_secondary(_summary_again_btn, 17, 27)
	_summary_again_btn.pressed.connect(_on_summary_again)
	_summary_footer.add_child(_summary_again_btn)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.add_theme_font_override("font", _bold_font)
	_toast_label.add_theme_font_size_override("font_size", 14)
	_toast_label.add_theme_color_override("font_color", UITheme.HONEY_DARK)
	root.add_child(_toast_label)

	# ---- 稀有度图例 + 一键挑选 ----
	_legend_row = HBoxContainer.new()
	_legend_row.name = "GachaLegendRow"
	_legend_row.add_theme_constant_override("separation", 8)
	_legend_row.visible = false
	root.add_child(_legend_row)

	var legend_items := HBoxContainer.new()
	legend_items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	legend_items.add_theme_constant_override("separation", 8)
	legend_items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend_row.add_child(legend_items)
	for r: String in RARITY_ORDER:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		legend_items.add_child(item)
		item.add_child(UITheme.make_dot(11.0, UITheme.rarity_bg(r), UITheme.rarity_color(r), 2))
		var rl := Label.new()
		rl.text = r
		rl.add_theme_font_override("font", _bold_font)
		rl.add_theme_font_size_override("font_size", 12)
		rl.add_theme_color_override("font_color", UITheme.INK_SOFT)
		item.add_child(rl)

	_quick_btn = Button.new()
	_quick_btn.name = "Btn_GachaQuickPick"
	_quick_btn.text = "✦ 一键挑选最优礼盒"
	_quick_btn.custom_minimum_size = Vector2(0.0, 42.0)
	_quick_btn.visible = false
	_quick_btn.focus_mode = Control.FOCUS_NONE
	_quick_btn.add_theme_font_override("font", _bold_font)
	_quick_btn.add_theme_font_size_override("font_size", 13)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_quick_btn.add_theme_color_override(key, UITheme.HONEY_DARK)
	_quick_btn.add_theme_stylebox_override("normal", UITheme.style(UITheme.CREAM_BRIGHT, UITheme.HONEY, 21, 2, 2, 4, 0.14, 2.0))
	_quick_btn.add_theme_stylebox_override("hover", UITheme.style(UITheme.HIGHLIGHT, UITheme.HONEY, 21, 2, 2, 6, 0.18, 2.0))
	_quick_btn.add_theme_stylebox_override("pressed", UITheme.style(UITheme.SURFACE_HIGH, UITheme.HONEY_DARK, 21, 2, 1, 2, 0.10, 1.0))
	_quick_btn.pressed.connect(press_quick_pick)
	_legend_row.add_child(_quick_btn)

	# ---- 底部操作按钮 ----
	_actions_row = HBoxContainer.new()
	_actions_row.add_theme_constant_override("separation", 12)
	root.add_child(_actions_row)

	_single_btn = Button.new()
	_single_btn.name = "Btn_GachaSingle"
	_single_btn.custom_minimum_size = Vector2(0.0, 56.0)
	_single_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_clay_primary(_single_btn, 17, 28)
	_single_btn.pressed.connect(press_single)
	_actions_row.add_child(_single_btn)

	_five_btn = Button.new()
	_five_btn.name = "Btn_GachaFive"
	_five_btn.custom_minimum_size = Vector2(0.0, 56.0)
	_five_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_clay_green(_five_btn, 17, 28)
	_five_btn.pressed.connect(press_five)
	_five_btn.resized.connect(_layout_five_badge)
	_actions_row.add_child(_five_btn)

	_five_badge = UITheme.pill("必得 R+", UITheme.DEW_GOLD, UITheme.INK, 11, UITheme.CREAM_BRIGHT, 1, 8, 2)
	_five_badge.name = "FivePullGuaranteeBadge"
	_five_badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_five_btn.add_child(_five_badge)


func _build_pity_card(is_sr: bool) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.style(UITheme.CREAM_BRIGHT, UITheme.OUTLINE_VARIANT, 18, 1, 2, 0, 0.0, 0.0))
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 12)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 7)
	pad.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(pad)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	pad.add_child(vb)

	var lbl := Label.new()
	lbl.text = "SR 保底 · 还差 5 抽" if is_sr else "SSR 保底 · 还差 15 抽"
	lbl.add_theme_font_override("font", _bold_font)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", UITheme.INK)
	vb.add_child(lbl)

	var meter := HBoxContainer.new()
	meter.add_theme_constant_override("separation", 5 if is_sr else 4)
	vb.add_child(meter)
	if is_sr:
		for i: int in range(5):
			var dot: Panel = UITheme.make_dot(11.0, UITheme.SURFACE_HIGH, UITheme.OUTLINE_VARIANT, 1)
			meter.add_child(dot)
			_sr_dots.append(dot)
	else:
		for i: int in range(5):
			var seg := Panel.new()
			seg.custom_minimum_size = Vector2(0.0, 10.0)
			seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			seg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			seg.add_theme_stylebox_override("panel", UITheme.style(UITheme.SURFACE_HIGH, Color(0, 0, 0, 0), 5, 0, 0, 0, 0.0, 0.0))
			meter.add_child(seg)
			_ssr_segs.append(seg)
	return {"panel": panel, "label": lbl}


func _create_banner_tab(index: int) -> Button:
	var tab_btn := Button.new()
	tab_btn.name = "Btn_BannerTab_%d" % index
	tab_btn.custom_minimum_size = Vector2(200.0, 96.0)
	tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_btn.focus_mode = Control.FOCUS_NONE
	tab_btn.text = ""
	tab_btn.pressed.connect(_on_banner_tab_pressed.bind(index))

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_btn.add_child(vb)

	var tab_icon_cc := CenterContainer.new()
	tab_icon_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(tab_icon_cc)
	var tab_icon_rect := UITheme.clay_icon("clay_gift", 28.0)
	tab_icon_cc.add_child(tab_icon_rect)

	var tab_lbl := Label.new()
	tab_lbl.text = "礼盒卡池"
	tab_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tab_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_lbl.add_theme_font_override("font", _bold_font)
	tab_lbl.add_theme_font_size_override("font_size", 14)
	tab_lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)
	vb.add_child(tab_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = ""
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_lbl.add_theme_font_override("font", _cjk_font)
	sub_lbl.add_theme_font_size_override("font_size", 12)
	sub_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	vb.add_child(sub_lbl)

	# 顶部丝带角标（仅选中态显示）
	var ribbon_center := CenterContainer.new()
	ribbon_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	ribbon_center.offset_top = -12.0
	ribbon_center.offset_bottom = 10.0
	ribbon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_btn.add_child(ribbon_center)
	var ribbon := UITheme.pill("推荐", UITheme.HONEY, UITheme.INK, 11, Color(0, 0, 0, 0), 0, 9, 2)
	ribbon.visible = false
	ribbon_center.add_child(ribbon)

	_banner_tabs["__slot_%d" % index] = tab_btn
	_banner_tab_labels["__slot_%d" % index] = tab_lbl
	_banner_tab_icons["__slot_%d" % index] = tab_icon_rect
	_banner_tab_subs["__slot_%d" % index] = sub_lbl
	_banner_tab_ribbons["__slot_%d" % index] = ribbon
	return tab_btn


func _bind_banner_tabs() -> void:
	if _gacha == null:
		return
	var banners: Array[Dictionary] = _gacha.get_banners()
	if not _banner_tabs.has("__slot_0"):
		# 已绑定过：仅刷新标签文本
		for i: int in range(mini(3, banners.size())):
			var bid: String = str(banners[i].get("id", ""))
			if _banner_tab_labels.has(bid):
				(_banner_tab_labels[bid] as Label).text = str(banners[i].get("name", bid))
		return
	# 清空占位槽映射，按实际卡池 id 重新绑定
	var tab_buttons: Array[Button] = []
	var tab_labels: Array[Label] = []
	var tab_icons: Array[TextureRect] = []
	var tab_subs: Array[Label] = []
	var tab_ribbons: Array[PanelContainer] = []
	for i: int in range(3):
		var key: String = "__slot_%d" % i
		if _banner_tabs.has(key):
			tab_buttons.append(_banner_tabs[key] as Button)
			tab_labels.append(_banner_tab_labels[key] as Label)
			tab_icons.append(_banner_tab_icons[key] as TextureRect)
			tab_subs.append(_banner_tab_subs[key] as Label)
			tab_ribbons.append(_banner_tab_ribbons[key] as PanelContainer)
	_banner_tabs.clear()
	_banner_tab_labels.clear()
	_banner_tab_icons.clear()
	_banner_tab_subs.clear()
	_banner_tab_ribbons.clear()
	for i: int in range(mini(3, banners.size())):
		var bid: String = str(banners[i].get("id", ""))
		_banner_tabs[bid] = tab_buttons[i]
		_banner_tab_labels[bid] = tab_labels[i]
		_banner_tab_icons[bid] = tab_icons[i]
		_banner_tab_subs[bid] = tab_subs[i]
		_banner_tab_ribbons[bid] = tab_ribbons[i]
		tab_labels[i].text = str(banners[i].get("name", bid))
		var meta: Array = BANNER_META.get(bid, ["clay_gift", "主题礼盒", ""]) as Array
		var meta_tex: Texture2D = UITheme.load_clay_icon(str(meta[0]))
		if meta_tex != null:
			tab_icons[i].texture = meta_tex
		tab_subs[i].text = str(meta[2])
		UITheme.set_pill_text(tab_ribbons[i], str(meta[1]))


func _create_card_slot(index: int) -> Button:
	var btn := Button.new()
	btn.name = "Btn_GachaCard_%d" % index
	btn.custom_minimum_size = Vector2(198.0, 330.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	btn.pressed.connect(_on_card_pressed.bind(index))
	btn.add_theme_stylebox_override("normal", UITheme.gift_back_style(false))
	btn.add_theme_stylebox_override("hover", UITheme.gift_back_style(true))
	btn.add_theme_stylebox_override("pressed", UITheme.gift_back_style(true))

	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(holder)
	_card_holders.append(holder)

	# 卡背层（十字丝带 + 蝴蝶结徽章 + 礼盒名胶囊）
	var back := Control.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.rotation_degrees = CARD_TILTS[index]
	holder.add_child(back)
	_card_backs.append(back)

	var ribbon_v := Panel.new()
	ribbon_v.anchor_left = 0.5
	ribbon_v.anchor_right = 0.5
	ribbon_v.anchor_top = 0.0
	ribbon_v.anchor_bottom = 1.0
	ribbon_v.offset_left = -7.0
	ribbon_v.offset_right = 7.0
	ribbon_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon_v.add_theme_stylebox_override("panel", UITheme.style(UITheme.HONEY, Color(0, 0, 0, 0), 0, 0, 0, 0, 0.0, 0.0))
	back.add_child(ribbon_v)

	var ribbon_h := Panel.new()
	ribbon_h.anchor_left = 0.0
	ribbon_h.anchor_right = 1.0
	ribbon_h.anchor_top = 0.5
	ribbon_h.anchor_bottom = 0.5
	ribbon_h.offset_top = -7.0
	ribbon_h.offset_bottom = 7.0
	ribbon_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon_h.add_theme_stylebox_override("panel", UITheme.style(UITheme.HONEY_LIGHT, Color(0, 0, 0, 0), 0, 0, 0, 0, 0.0, 0.0))
	back.add_child(ribbon_h)

	var badge_center := CenterContainer.new()
	badge_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	badge_center.offset_bottom = -26.0
	badge_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(badge_center)
	var knot := PanelContainer.new()
	knot.custom_minimum_size = Vector2(50.0, 50.0)
	knot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	knot.add_theme_stylebox_override("panel", UITheme.style(UITheme.CREAM_BRIGHT, UITheme.HONEY, 25, 2, 2, 4, 0.16, 2.0))
	badge_center.add_child(knot)
	var bow_cc := CenterContainer.new()
	bow_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	knot.add_child(bow_cc)
	bow_cc.add_child(UITheme.clay_icon("clay_ribbon", 32.0))

	var name_center := CenterContainer.new()
	name_center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	name_center.offset_top = -76.0
	name_center.offset_bottom = -36.0
	name_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(name_center)
	name_center.add_child(UITheme.pill(CARD_LABELS[index], Color(UITheme.CREAM_BRIGHT.r, UITheme.CREAM_BRIGHT.g, UITheme.CREAM_BRIGHT.b, 0.95), UITheme.HONEY_DARK, 12, Color(0, 0, 0, 0), 0, 10, 3))

	# 翻开面层
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 8)
	pad.add_theme_constant_override("margin_right", 8)
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 12)
	holder.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 5)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(vbox)
	_card_bodies.append(vbox)
	_card_buttons.append(btn)

	# 传说丝带（SSR 翻开时叠在卡片上沿）
	var ribbon_top := CenterContainer.new()
	ribbon_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	ribbon_top.offset_top = -13.0
	ribbon_top.offset_bottom = 11.0
	ribbon_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon_top.z_index = 2
	holder.add_child(ribbon_top)
	var rarity_ribbon := UITheme.pill("✦ 传说 ✦", UITheme.RARITY_SSR_BADGE, UITheme.ON_PRIMARY, 12, UITheme.CREAM_BRIGHT, 1, 12, 2)
	rarity_ribbon.visible = false
	ribbon_top.add_child(rarity_ribbon)
	_card_ribbons.append(rarity_ribbon)

	_set_card_hidden(index, true)
	return btn


func _clear_vbox(vbox: VBoxContainer) -> void:
	for ch: Node in vbox.get_children():
		vbox.remove_child(ch)
		ch.queue_free()


func _set_card_hidden(index: int, reset_style: bool = true) -> void:
	if index < 0 or index >= _card_bodies.size() or index >= _card_buttons.size():
		return
	var btn: Button = _card_buttons[index]
	var vbox: VBoxContainer = _card_bodies[index]
	_clear_vbox(vbox)
	if reset_style:
		btn.add_theme_stylebox_override("normal", UITheme.gift_back_style(false))
		btn.add_theme_stylebox_override("hover", UITheme.gift_back_style(true))
		btn.add_theme_stylebox_override("pressed", UITheme.gift_back_style(true))
	if index < _card_backs.size():
		_card_backs[index].visible = true
	if index < _card_ribbons.size():
		_card_ribbons[index].visible = false


func _set_card_face(index: int, offer: Dictionary) -> void:
	if index < 0 or index >= _card_bodies.size() or offer.is_empty():
		return
	var rarity: String = str(offer.get("rarity", "N"))
	var rarity_color: Color = UITheme.rarity_color(rarity)
	var btn: Button = _card_buttons[index]
	var vbox: VBoxContainer = _card_bodies[index]
	_clear_vbox(vbox)
	if index < _card_backs.size():
		_card_backs[index].visible = false
	if index < _card_ribbons.size():
		_card_ribbons[index].visible = rarity == "SSR"

	btn.add_theme_stylebox_override("normal", UITheme.rarity_card_style(rarity, false))
	btn.add_theme_stylebox_override("hover", UITheme.rarity_card_style(rarity, true))
	btn.add_theme_stylebox_override("pressed", UITheme.rarity_card_style(rarity, true))

	# 稀有度徽章
	var badge_center := CenterContainer.new()
	badge_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(badge_center)
	var badge := UITheme.pill(str(RARITY_LABELS.get(rarity, rarity)), UITheme.rarity_badge_color(rarity), UITheme.ON_PRIMARY, 12, Color(0, 0, 0, 0), 0, 10, 3)
	badge_center.add_child(badge)

	# 图标圆徽
	var icon_center := CenterContainer.new()
	icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(icon_center)
	var bubble_size: float = 76.0 if rarity != "SSR" else 82.0
	var bubble := UITheme.icon_bubble(bubble_size, UITheme.CREAM_BRIGHT, rarity_color, 2)
	icon_center.add_child(bubble)
	var bubble_center := CenterContainer.new()
	bubble_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(bubble_center)
	var item_id: String = str(offer.get("id", ""))
	var cat_icon: String = str(CATEGORY_ICON.get(str(offer.get("category", "")), "clay_gift"))
	var clay_tex: Texture2D = UITheme.load_clay_icon("clay_item_%s" % item_id)
	if clay_tex == null:
		clay_tex = UITheme.load_clay_icon(cat_icon)
	if clay_tex != null:
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(54.0, 54.0)
		tr.texture = clay_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bubble_center.add_child(tr)

	# 名称
	var name_lbl := Label.new()
	name_lbl.text = str(offer.get("name", item_id))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_font_override("font", _bold_font)
	name_lbl.add_theme_font_size_override("font_size", 18)
	name_lbl.add_theme_color_override("font_color", UITheme.INK)
	vbox.add_child(name_lbl)

	# 类别副标题
	var cat_lbl := Label.new()
	var cat_key: String = str(offer.get("category", ""))
	cat_lbl.text = str(CATEGORY_SUBTITLES.get(cat_key, CATEGORY_NAMES.get(cat_key, "礼物")))
	cat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cat_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cat_lbl.add_theme_font_override("font", _cjk_font)
	cat_lbl.add_theme_font_size_override("font_size", 12)
	cat_lbl.add_theme_color_override("font_color", UITheme.MUTED)
	vbox.add_child(cat_lbl)

	# 描述
	var desc_lbl := Label.new()
	desc_lbl.text = str(offer.get("desc", ""))
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.max_lines_visible = 3
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.add_theme_font_override("font", _cjk_font)
	desc_lbl.add_theme_font_size_override("font_size", 12)
	desc_lbl.add_theme_color_override("font_color", UITheme.INK_SOFT)
	vbox.add_child(desc_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(spacer)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.35)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(divider)

	# 拥有 / 升星 / 祝福状态胶囊
	var hint_center := CenterContainer.new()
	hint_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hint_center)
	var hint_text: String = _offer_state_hint(offer)
	var hint_bg: Color = UITheme.HIGHLIGHT
	var hint_fg: Color = UITheme.HONEY_DARK
	if str(offer.get("category", "")) == "consumable":
		hint_bg = UITheme.SURFACE
		hint_fg = UITheme.INK_SOFT
	hint_center.add_child(UITheme.pill(hint_text, hint_bg, hint_fg, 12, Color(0, 0, 0, 0), 0, 8, 3))


func _offer_state_hint(offer: Dictionary) -> String:
	var rarity: String = str(offer.get("rarity", "N"))
	var kind: String = str(offer.get("kind", "item"))
	var category: String = str(offer.get("category", ""))
	if kind == "blessing":
		var cur_level: int = int(offer.get("owned_star", 0))
		var max_level: int = int(offer.get("max_level", 1))
		if cur_level >= max_level:
			return "已满级 · 转化 +%d 露珠" % BalanceConfig.get_max_star_duplicate_refund(rarity)
		return "祝福 Lv.%d → Lv.%d" % [cur_level, cur_level + 1]
	if category == "consumable":
		return "道具 ×1"
	var cur_star: int = int(offer.get("owned_star", 0))
	if cur_star <= 0:
		return "NEW · 新图鉴"
	if cur_star >= GachaDraftSystem.MAX_STAR:
		return "已满 ★5 · 转化 +%d 露珠" % BalanceConfig.get_max_star_duplicate_refund(rarity)
	return "已拥有 ★%d → ★%d" % [cur_star, cur_star + 1]


func _result_status(res: Dictionary) -> Array:
	## 返回 [文字, 底色, 字色]
	if bool(res.get("maxed", false)):
		return ["满星转化 +%d 露珠" % int(res.get("refund_dew", 0)), UITheme.HIGHLIGHT, UITheme.HONEY_DARK]
	if str(res.get("kind", "item")) == "blessing":
		return ["祝福 Lv.%d" % int(res.get("blessing_level", 1)), UITheme.SURFACE, UITheme.INK]
	if bool(res.get("star_up", false)):
		return ["★%d 升星" % int(res.get("new_star", 2)), UITheme.WATER_CONTAINER, UITheme.WATER_ON_CONTAINER]
	if bool(res.get("is_new", false)):
		return ["NEW", UITheme.HIGHLIGHT, UITheme.HONEY_DARK]
	return ["已收入背包", UITheme.SURFACE, UITheme.INK_SOFT]


func _create_summary_row(res: Dictionary) -> PanelContainer:
	var rarity: String = str(res.get("rarity", "N"))
	var rarity_color: Color = UITheme.rarity_color(rarity)
	var row := PanelContainer.new()
	row.name = "ResultRow"
	row.add_theme_stylebox_override(
		"panel",
		UITheme.style(UITheme.rarity_soft(rarity), Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.45), 18, 1, 2, 0, 0.0, 0.0)
	)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	row.add_child(pad)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 9)
	pad.add_child(hb)

	# 左侧 5px 稀有度色条
	var stripe := Panel.new()
	stripe.custom_minimum_size = Vector2(5.0, 26.0)
	stripe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripe.add_theme_stylebox_override("panel", UITheme.style(rarity_color, Color(0, 0, 0, 0), 3, 0, 0, 0, 0.0, 0.0))
	hb.add_child(stripe)

	# 稀有度徽章
	var badge := UITheme.pill(rarity, UITheme.rarity_badge_color(rarity), UITheme.ON_PRIMARY, 11, Color(0, 0, 0, 0), 0, 8, 2)
	badge.custom_minimum_size = Vector2(46.0, 0.0)
	hb.add_child(badge)

	# 图标
	var item_id: String = str(res.get("id", ""))
	var cat_icon2: String = str(CATEGORY_ICON.get(str(res.get("category", "")), "clay_gift"))
	var clay_tex2: Texture2D = UITheme.load_clay_icon("clay_item_%s" % item_id)
	if clay_tex2 == null:
		clay_tex2 = UITheme.load_clay_icon(cat_icon2)
	if clay_tex2 != null:
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(32.0, 32.0)
		tr.texture = clay_tex2
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(tr)

	# 名称
	var name_lbl := Label.new()
	name_lbl.text = str(res.get("name", res.get("id", "")))
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.add_theme_font_override("font", _bold_font)
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.add_theme_color_override("font_color", UITheme.INK)
	hb.add_child(name_lbl)

	# 状态胶囊
	var st: Array = _result_status(res)
	hb.add_child(UITheme.pill(str(st[0]), st[1] as Color, st[2] as Color, 12, Color(0, 0, 0, 0), 0, 10, 3))
	return row


func _on_summary_accept() -> void:
	if _feedback != null:
		_feedback.play_ui_click()
	_reset_to_idle()
	refresh_header()


func _on_summary_again() -> void:
	if _feedback != null:
		_feedback.play_ui_click()
	_reset_to_idle()
	refresh_header()
	if _last_pull_count == 5:
		press_five()
	else:
		press_single()


func _on_card_pressed(index: int) -> void:
	if _state != "choosing":
		return
	choose_card(index)


func _on_banner_tab_pressed(slot_index: int) -> void:
	if _gacha == null:
		return
	var banners: Array[Dictionary] = _gacha.get_banners()
	if slot_index < 0 or slot_index >= banners.size():
		return
	select_banner(str(banners[slot_index].get("id", "")))


func _on_gacha_state_changed() -> void:
	if _is_open:
		refresh_header()


func _on_banner_changed(_banner_id: String) -> void:
	if _is_open:
		refresh_header()


func _show_toast(text: String) -> void:
	if _toast_label != null:
		_toast_label.text = text
