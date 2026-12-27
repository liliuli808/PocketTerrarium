class_name BottomDockUI
extends Control

## v3 治愈系“悬浮奶油木托盘”（对齐 docs/ui_redesign/stitch_v3 与 6 条重构规范）：
## - 悬浮圆角暖奶油木托盘（顶部细木纹装饰 + 柔和暖棕投影 + 右侧渐隐遮罩，避免卡片文字被硬切截断）
## - 手账卡牌简化：放大粘土 SVG 物品图标 + 暖棕小标签 + 右上角柔和豆沙绿/琥珀数量小圆点
## - 选中卡牌微微上浮 4px 并亮起柔光蜜糖边框；点击 Q 弹缩放
## - 探索模式下自动隐藏库存归零卡牌，手牌全部用完时柔和浮现零打断提示条
## - 沙盒模式下展示当前层全部可放置元素（无角标，无限畅玩）
## - 「生态礼盒」抽卡 CTA 悬浮于托盘右上方（归属 TopBarUI，节点名 Btn_Gacha）

signal tool_changed(mode: int, item_id: String)
signal seal_shortcut_requested()
signal snack_slot_pressed(snack_id: String)
signal potion_slot_pressed()

enum ToolMode {
	INTERACT,
	PLACE,
	CLEAR,
}

const SHORT_LABELS: Dictionary = {
	"soil": "暖泥",
	"water": "水洼",
	"rock": "山石",
	"pine": "松树",
	"cabin": "木屋",
	"campfire": "篝火",
	"lantern": "灯笼",
	"flower_red": "红花",
	"flower_white": "白花",
	"sakura_tree": "樱花",
	"milk_frog": "奶龙",
	"underground_spring": "暗泉",
	"glow_crystal": "水晶",
	"root_burrow": "树洞",
	"floating_cloud": "白云",
	"mini_balloon": "气球",
	"sky_island": "星石",
	"frog": "青蛙",
	"cat": "橘猫",
	"snail": "蜗牛",
	"ladybug": "瓢虫",
	"sparrow": "麻雀",
	"squirrel": "松鼠",
	"hedgehog": "刺猬",
	"capybara": "水豚",
	"clover": "四叶草",
	"daisy": "雏菊",
	"lavender": "薰衣草",
	"willow": "垂柳",
	"glow_mushroom": "荧光菇",
	"maple_tree": "枫树",
	"star_rose": "星玫",
	"golden_ginkgo": "银杏",
	"stone_path": "小路",
	"wood_fence": "栅栏",
	"watermill": "水车",
	"onsen_pool": "温泉",
	"forest_mailbox": "邮筒",
	"spirit_treehouse": "树屋",
	"blue_butterfly": "蓝蝶",
	"mole": "鼹鼠",
	"star_owl": "猫头鹰",
	"aurora_deer": "灵鹿",
	"flower_pink": "粉花",
	"lily_bell": "铃兰",
}

var _mode: int = ToolMode.INTERACT
var _selected_item_id: String = ""
var _is_explore_mode: bool = true
var _inventory: Dictionary = {}
var _active_snack_id: String = "snack_fish"
var _snack_counts: Dictionary = {"snack_fish": 2, "snack_berry": 2}
var _snack_highlighted: bool = false

var _outer_margin: MarginContainer = null
var _dock_panel: PanelContainer = null
var _items_hbox: HBoxContainer = null
var _item_buttons: Dictionary = {} # item_id -> Button
var _item_cards: Dictionary = {} # item_id -> PanelContainer
var _item_badges: Dictionary = {} # item_id -> PanelContainer
var _item_badge_labels: Dictionary = {} # item_id -> Label
var _snack_button: Button = null
var _snack_card: PanelContainer = null
var _snack_icon_rect: TextureRect = null
var _snack_name_label: Label = null
var _snack_badge_label: Label = null
var _potion_button: Button = null
var _potion_badge_label: Label = null
var _depleted_banner: PanelContainer = null
var _cjk_font: SystemFont = null
var _bold_font: SystemFont = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cjk_font = UITheme.font()
	_bold_font = UITheme.font_bold()
	_build_depleted_banner()
	_build_shell()
	_apply_safe_layout()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_layout):
		vp.size_changed.connect(_apply_safe_layout)


func _apply_safe_layout() -> void:
	var insets: Dictionary = UITheme.get_safe_insets(get_viewport())
	var s_bot: float = float(insets["bottom"])
	var s_left: float = float(insets["left"])
	var s_right: float = float(insets["right"])
	if _outer_margin != null:
		_outer_margin.offset_top = -170.0 - s_bot
		_outer_margin.offset_bottom = 0.0
		_outer_margin.add_theme_constant_override("margin_left", 12 + int(round(s_left)))
		_outer_margin.add_theme_constant_override("margin_right", 12 + int(round(s_right)))
		_outer_margin.add_theme_constant_override("margin_bottom", 14 + int(round(s_bot)))
	if _depleted_banner != null:
		_depleted_banner.offset_top = -228.0 - s_bot
		_depleted_banner.offset_bottom = -174.0 - s_bot


## 根据 ItemDatabase 中当前层 placeable = true 的列表动态生成底部奶油手账托盘
func populate_items(placeable_items: Array[Dictionary], auto_select_first: bool = false) -> void:
	if _items_hbox == null:
		return

	for child: Node in _items_hbox.get_children():
		child.queue_free()
	_item_buttons.clear()
	_item_cards.clear()
	_item_badges.clear()
	_item_badge_labels.clear()

	for item_data: Dictionary in placeable_items:
		var item_id: String = str(item_data.get("id", ""))
		if item_id.is_empty():
			continue
		var built: Dictionary = _create_item_card_button(item_data)
		var btn: Button = built["button"] as Button
		_items_hbox.add_child(btn)
		_item_buttons[item_id] = btn
		_item_cards[item_id] = built["card"] as PanelContainer
		_item_badges[item_id] = built["badge"] as PanelContainer
		_item_badge_labels[item_id] = built["badge_label"] as Label

	if auto_select_first and not placeable_items.is_empty():
		var first_id: String = str(placeable_items[0].get("id", ""))
		select_item(first_id)
	else:
		_refresh_inventory_display()
		_refresh_button_visuals()


## 同步探索模式手牌角标与可见性（沙盒模式自动隐藏角标并全量展示）
func update_inventory(inventory: Dictionary, is_explore_mode: bool) -> void:
	_inventory = inventory.duplicate(true)
	_is_explore_mode = is_explore_mode
	_refresh_inventory_display()

	# 若当前选中的卡牌在探索模式下已耗尽，优雅退回观赏模式
	if _is_explore_mode and _mode == ToolMode.PLACE and not _selected_item_id.is_empty():
		if int(_inventory.get(_selected_item_id, 0)) <= 0:
			deselect_all()


func set_hand_depleted_notice(show: bool) -> void:
	if _depleted_banner != null:
		var should_show: bool = show and _is_explore_mode
		if should_show and not _depleted_banner.visible:
			_depleted_banner.visible = true
			_depleted_banner.modulate = Color(1, 1, 1, 0)
			var tw: Tween = _depleted_banner.create_tween()
			tw.tween_property(_depleted_banner, "modulate:a", 1.0, 0.2)
		elif not should_show:
			_depleted_banner.visible = false


## 更新右侧零食投喂槽（小鱼干 / 甜浆果）的库存数量与高亮态
func update_snack_slot(active_snack_id: String, fish_count: int, berry_count: int, is_tweezers_active: bool) -> void:
	_active_snack_id = active_snack_id
	_snack_counts["snack_fish"] = fish_count
	_snack_counts["snack_berry"] = berry_count
	_snack_highlighted = is_tweezers_active

	if _snack_icon_rect != null:
		var tex: Texture2D = UITheme.load_clay_icon("clay_item_%s" % _active_snack_id)
		if tex != null:
			_snack_icon_rect.texture = tex
	if _snack_name_label != null:
		_snack_name_label.text = "小鱼干" if _active_snack_id == "snack_fish" else "甜浆果"
	if _snack_badge_label != null:
		var cnt: int = fish_count if _active_snack_id == "snack_fish" else berry_count
		_snack_badge_label.text = str(cnt)
	_refresh_button_visuals()


func _on_snack_slot_clicked() -> void:
	# 若当前已经是镊子状态，点一次切换零食种类（小鱼干 <-> 甜浆果）；否则直接唤醒镊子
	if _snack_highlighted:
		_active_snack_id = "snack_berry" if _active_snack_id == "snack_fish" else "snack_fish"
	snack_slot_pressed.emit(_active_snack_id)


func get_active_mode() -> int:
	return _mode


func get_selected_item_id() -> String:
	return _selected_item_id


func get_dock_panel() -> Control:
	return _dock_panel


func get_ui_blockers() -> Array[Control]:
	var blockers: Array[Control] = []
	if _dock_panel != null:
		blockers.append(_dock_panel)
	if _depleted_banner != null:
		blockers.append(_depleted_banner)
	return blockers


func deselect_all() -> void:
	if _mode == ToolMode.INTERACT and _selected_item_id.is_empty():
		return
	_mode = ToolMode.INTERACT
	_selected_item_id = ""
	_refresh_button_visuals()
	tool_changed.emit(_mode, _selected_item_id)


func select_item(item_id: String) -> void:
	if _is_explore_mode and int(_inventory.get(item_id, 0)) <= 0:
		return
	if _mode == ToolMode.PLACE and _selected_item_id == item_id:
		_mode = ToolMode.INTERACT
		_selected_item_id = ""
	else:
		_mode = ToolMode.PLACE
		_selected_item_id = item_id

	_refresh_button_visuals()
	tool_changed.emit(_mode, _selected_item_id)


func toggle_clear_mode() -> void:
	if _mode == ToolMode.CLEAR:
		_mode = ToolMode.INTERACT
		_selected_item_id = ""
	else:
		_mode = ToolMode.CLEAR
		_selected_item_id = ""

	_refresh_button_visuals()
	tool_changed.emit(_mode, _selected_item_id)


func _refresh_inventory_display() -> void:
	for id_var: Variant in _item_buttons.keys():
		var item_id: String = str(id_var)
		var btn: Button = _item_buttons[item_id] as Button
		var badge: PanelContainer = _item_badges.get(item_id) as PanelContainer
		var badge_lbl: Label = _item_badge_labels.get(item_id) as Label
		if _is_explore_mode:
			var cnt: int = int(_inventory.get(item_id, 0))
			btn.visible = cnt > 0
			if badge != null:
				badge.visible = cnt > 0
			if badge_lbl != null:
				badge_lbl.text = str(cnt)
		else:
			btn.visible = true
			if badge != null:
				badge.visible = false


	if _potion_button != null:
		var potion_cnt: int = int(_inventory.get("growth_potion", 0))
		_potion_button.visible = potion_cnt > 0
		if _potion_badge_label != null:
			_potion_badge_label.text = str(potion_cnt)


func _build_depleted_banner() -> void:
	_depleted_banner = PanelContainer.new()
	_depleted_banner.name = "HandDepletedBanner"
	_depleted_banner.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_depleted_banner.offset_left = 44.0
	_depleted_banner.offset_right = -44.0
	_depleted_banner.offset_top = -232.0
	_depleted_banner.offset_bottom = -178.0
	_depleted_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_depleted_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	_depleted_banner.visible = false
	_depleted_banner.add_theme_stylebox_override("panel", UITheme.v3_panel(24, true, 10))
	add_child(_depleted_banner)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 18)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 6)
	_depleted_banner.add_child(pad)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	pad.add_child(row)

	row.add_child(UITheme.clay_icon("clay_leaf", 24.0))

	var lbl := Label.new()
	lbl.text = "手牌已用完 · 可继续照料或封瓶珍藏"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_override("font", _cjk_font)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", UITheme.V3_INK)
	row.add_child(lbl)

	var seal_btn := Button.new()
	seal_btn.text = "封瓶珍藏"
	seal_btn.custom_minimum_size = Vector2(106.0, 38.0)
	UITheme.apply_clay_primary(seal_btn, 14, 19)
	UITheme.add_press_bounce(seal_btn, 0.93)
	seal_btn.pressed.connect(func() -> void: seal_shortcut_requested.emit())
	row.add_child(seal_btn)


func _build_shell() -> void:
	_outer_margin = MarginContainer.new()
	_outer_margin.name = "OuterMargin"
	_outer_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_outer_margin.offset_top = -170.0
	_outer_margin.offset_bottom = 0.0
	_outer_margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_outer_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outer_margin.add_theme_constant_override("margin_left", 12)
	_outer_margin.add_theme_constant_override("margin_right", 12)
	_outer_margin.add_theme_constant_override("margin_bottom", 14)
	_outer_margin.add_theme_constant_override("margin_top", 0)
	add_child(_outer_margin)

	_dock_panel = PanelContainer.new()
	_dock_panel.name = "DockPanel"
	_dock_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_dock_panel.add_theme_stylebox_override(
		"panel",
		UITheme.v3_style(Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.86), UITheme.V3_BORDER, 30, 2, 0, 16)
	)
	_outer_margin.add_child(_dock_panel)

	var inner_margin := MarginContainer.new()
	inner_margin.add_theme_constant_override("margin_left", 10)
	inner_margin.add_theme_constant_override("margin_right", 10)
	inner_margin.add_theme_constant_override("margin_top", 6)
	inner_margin.add_theme_constant_override("margin_bottom", 10)
	_dock_panel.add_child(inner_margin)

	var tray_vbox := VBoxContainer.new()
	tray_vbox.add_theme_constant_override("separation", 5)
	inner_margin.add_child(tray_vbox)

	# 顶部细木纹装饰条（奶油木托盘质感）
	var grain_row := HBoxContainer.new()
	grain_row.add_theme_constant_override("separation", 6)
	grain_row.alignment = BoxContainer.ALIGNMENT_CENTER
	grain_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray_vbox.add_child(grain_row)
	for w: float in [34.0, 70.0, 20.0]:
		var grain := Panel.new()
		grain.custom_minimum_size = Vector2(w, 3.0)
		grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grain.add_theme_stylebox_override("panel", UITheme.style(Color(UITheme.CLAY_HONEY.r, UITheme.CLAY_HONEY.g, UITheme.CLAY_HONEY.b, 0.35), Color(0, 0, 0, 0), 2, 0, 0, 0))
		grain_row.add_child(grain)

	var root_row := HBoxContainer.new()
	root_row.add_theme_constant_override("separation", 8)
	tray_vbox.add_child(root_row)

	# 横向滚动区 + 右侧渐隐遮罩
	var scroll_wrap := Control.new()
	scroll_wrap.name = "ItemScrollWrap"
	scroll_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_wrap.custom_minimum_size = Vector2(0.0, 110.0)
	scroll_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_row.add_child(scroll_wrap)

	var scroll := ScrollContainer.new()
	scroll.name = "ItemScroll"
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_wrap.add_child(scroll)

	_items_hbox = HBoxContainer.new()
	_items_hbox.name = "ItemsHBox"
	_items_hbox.add_theme_constant_override("separation", 6)
	_items_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(_items_hbox)

	var fade_grad := Gradient.new()
	fade_grad.set_color(0, Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.0))
	fade_grad.set_color(1, Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.88))
	var fade_tex := GradientTexture2D.new()
	fade_tex.gradient = fade_grad
	fade_tex.width = 16
	fade_tex.height = 8
	fade_tex.fill_from = Vector2(0.0, 0.0)
	fade_tex.fill_to = Vector2(1.0, 0.0)
	var fade := TextureRect.new()
	fade.name = "RightFadeMask"
	fade.texture = fade_tex
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.anchor_left = 1.0
	fade.anchor_right = 1.0
	fade.anchor_top = 0.0
	fade.anchor_bottom = 1.0
	fade.offset_left = -12.0
	fade.offset_right = 0.0
	fade.offset_top = 0.0
	fade.offset_bottom = 0.0
	scroll_wrap.add_child(fade)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(2.0, 70.0)
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	divider.color = Color(UITheme.CLAY_STROKE.r, UITheme.CLAY_STROKE.g, UITheme.CLAY_STROKE.b, 0.12)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_row.add_child(divider)

	var potion_built: Dictionary = _create_potion_card_button()
	_potion_button = potion_built["button"] as Button
	_potion_badge_label = potion_built["badge_label"] as Label
	_potion_button.visible = false
	root_row.add_child(_potion_button)

	var snack_built: Dictionary = _create_snack_card_button()
	_snack_button = snack_built["button"] as Button
	_snack_card = snack_built["card"] as PanelContainer
	_snack_icon_rect = snack_built["icon"] as TextureRect
	_snack_name_label = snack_built["label"] as Label
	_snack_badge_label = snack_built["badge_label"] as Label
	root_row.add_child(_snack_button)
	update_snack_slot("snack_fish", 2, 2, false)


func _card_idle_style() -> StyleBoxFlat:
	return UITheme.v3_style(Color(255.0 / 255.0, 246.0 / 255.0, 230.0 / 255.0, 0.90), Color(1.0, 250.0 / 255.0, 240.0 / 255.0, 0.95), 18, 1, 2, 4)


func _card_selected_style() -> StyleBoxFlat:
	return UITheme.v3_style(Color("#FFF3D6"), UITheme.CLAY_HONEY, 18, 2, 3, 12)


func _create_item_card_button(item_data: Dictionary) -> Dictionary:
	var item_id: String = str(item_data.get("id", ""))
	var short_name: String = str(SHORT_LABELS.get(item_id, str(item_data.get("name", item_id))))
	if short_name.length() > 3:
		short_name = short_name.substr(0, 3)

	var btn := Button.new()
	btn.name = "Btn_%s" % item_id
	btn.custom_minimum_size = Vector2(88.0, 110.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.text = ""
	btn.tooltip_text = str(item_data.get("name", item_id))
	var empty_style: StyleBoxFlat = UITheme.style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 0, 0)
	btn.add_theme_stylebox_override("normal", empty_style)
	btn.add_theme_stylebox_override("hover", empty_style)
	btn.add_theme_stylebox_override("pressed", empty_style)
	btn.pressed.connect(select_item.bind(item_id))

	var card := PanelContainer.new()
	card.position = Vector2(1.0, 4.0)
	card.custom_minimum_size = Vector2(86.0, 102.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _card_idle_style())
	btn.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 1)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vbox)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 8)
	pad.add_theme_constant_override("margin_right", 8)
	pad.add_theme_constant_override("margin_top", 7)
	pad.add_theme_constant_override("margin_bottom", 0)
	vbox.add_child(pad)

	var icon_cc := CenterContainer.new()
	icon_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(icon_cc)
	var tex: Texture2D = UITheme.load_clay_icon("clay_item_%s" % item_id)
	if tex != null:
		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(58.0, 58.0)
		icon_rect.texture = tex
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_cc.add_child(icon_rect)
	else:
		var color_hex: String = str(item_data.get("color_hex", "#CCCCCC"))
		var item_color: Color = Color.from_string(color_hex, Color("#CCCCCC"))
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(44.0, 44.0)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_theme_stylebox_override("panel", UITheme.style(item_color, UITheme.CLAY_STROKE, 22, 2, 0, 0, 0.0, 0.0))
		icon_cc.add_child(dot)

	var name_label := Label.new()
	name_label.text = short_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.add_theme_font_override("font", _cjk_font)
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", UITheme.V3_INK)
	vbox.add_child(name_label)

	# 右上角柔和豆沙绿数量小圆点
	var badge := PanelContainer.new()
	badge.name = "CountBadge"
	badge.position = Vector2(63.0, 1.0)
	badge.custom_minimum_size = Vector2(22.0, 22.0)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	badge.add_theme_stylebox_override(
		"panel",
		UITheme.style(UITheme.CLAY_MOSS, UITheme.V3_BORDER, 11, 1, 1, 3, 0.18, 1.0)
	)
	btn.add_child(badge)

	var badge_lbl := Label.new()
	badge_lbl.text = "1"
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_lbl.add_theme_font_override("font", _bold_font)
	badge_lbl.add_theme_font_size_override("font_size", 11)
	badge_lbl.add_theme_color_override("font_color", Color("#FFFDF8"))
	badge.add_child(badge_lbl)

	return {"button": btn, "card": card, "badge": badge, "badge_label": badge_lbl}


func _create_potion_card_button() -> Dictionary:
	var btn := Button.new()
	btn.name = "Btn_GrowthPotion"
	btn.custom_minimum_size = Vector2(82.0, 110.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	btn.tooltip_text = "魔法催熟露 · 观赏模式下轻点未成熟植物立刻推进 300 秒"
	var empty_style: StyleBoxFlat = UITheme.style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 0, 0)
	btn.add_theme_stylebox_override("normal", empty_style)
	btn.add_theme_stylebox_override("hover", empty_style)
	btn.add_theme_stylebox_override("pressed", empty_style)
	btn.pressed.connect(func() -> void: potion_slot_pressed.emit())

	var card := PanelContainer.new()
	card.position = Vector2(1.0, 4.0)
	card.custom_minimum_size = Vector2(80.0, 102.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _card_idle_style())
	btn.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 1)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vbox)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 8)
	pad.add_theme_constant_override("margin_right", 8)
	pad.add_theme_constant_override("margin_top", 7)
	pad.add_theme_constant_override("margin_bottom", 0)
	vbox.add_child(pad)

	var icon_cc := CenterContainer.new()
	icon_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(icon_cc)

	var icon_rect := TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(56.0, 56.0)
	icon_rect.texture = UITheme.load_clay_icon("clay_item_growth_potion", "clay_dew")
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_cc.add_child(icon_rect)

	var lbl := Label.new()
	lbl.text = "催熟露"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", _cjk_font)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", UITheme.V3_INK)
	vbox.add_child(lbl)

	var badge := PanelContainer.new()
	badge.name = "PotionCountBadge"
	badge.position = Vector2(58.0, 1.0)
	badge.custom_minimum_size = Vector2(22.0, 22.0)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override(
		"panel",
		UITheme.style(UITheme.CLAY_LILAC, UITheme.V3_BORDER, 11, 1, 1, 3, 0.18, 1.0)
	)
	btn.add_child(badge)

	var badge_lbl := Label.new()
	badge_lbl.text = "0"
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_lbl.add_theme_font_override("font", _bold_font)
	badge_lbl.add_theme_font_size_override("font_size", 11)
	badge_lbl.add_theme_color_override("font_color", UITheme.V3_INK)
	badge.add_child(badge_lbl)

	return {"button": btn, "card": card, "badge_label": badge_lbl}


func _create_snack_card_button() -> Dictionary:
	var btn := Button.new()
	btn.name = "Btn_SnackSlot"
	btn.custom_minimum_size = Vector2(92.0, 110.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	btn.tooltip_text = "投喂零食槽"
	var empty_style: StyleBoxFlat = UITheme.style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 0, 0)
	btn.add_theme_stylebox_override("normal", empty_style)
	btn.add_theme_stylebox_override("hover", empty_style)
	btn.add_theme_stylebox_override("pressed", empty_style)
	btn.pressed.connect(_on_snack_slot_clicked)

	var card := PanelContainer.new()
	card.position = Vector2(1.0, 4.0)
	card.custom_minimum_size = Vector2(90.0, 102.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _card_idle_style())
	btn.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 1)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vbox)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 7)
	pad.add_theme_constant_override("margin_bottom", 0)
	vbox.add_child(pad)

	var icon_cc := CenterContainer.new()
	icon_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(icon_cc)

	var icon_rect := TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(58.0, 58.0)
	icon_rect.texture = UITheme.load_clay_icon("clay_item_snack_fish")
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_cc.add_child(icon_rect)

	var lbl := Label.new()
	lbl.text = "小鱼干"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", _cjk_font)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", UITheme.V3_INK)
	vbox.add_child(lbl)

	# 右上角柔和琥珀数量小圆点
	var badge := PanelContainer.new()
	badge.name = "SnackCountBadge"
	badge.position = Vector2(66.0, 1.0)
	badge.custom_minimum_size = Vector2(22.0, 22.0)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override(
		"panel",
		UITheme.style(UITheme.CLAY_HONEY, UITheme.V3_BORDER, 11, 1, 1, 3, 0.18, 1.0)
	)
	btn.add_child(badge)

	var badge_lbl := Label.new()
	badge_lbl.text = "2"
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_lbl.add_theme_font_override("font", _bold_font)
	badge_lbl.add_theme_font_size_override("font_size", 11)
	badge_lbl.add_theme_color_override("font_color", UITheme.V3_INK)
	badge.add_child(badge_lbl)

	return {"button": btn, "card": card, "icon": icon_rect, "label": lbl, "badge_label": badge_lbl}


func _refresh_button_visuals() -> void:
	var card_normal: StyleBoxFlat = _card_idle_style()
	var card_selected: StyleBoxFlat = _card_selected_style()

	for item_id: Variant in _item_cards.keys():
		var id_str: String = str(item_id)
		var card: PanelContainer = _item_cards[id_str] as PanelContainer
		var is_sel: bool = (_mode == ToolMode.PLACE and _selected_item_id == id_str)
		card.add_theme_stylebox_override("panel", card_selected if is_sel else card_normal)
		var target_y: float = 0.0 if is_sel else 4.0
		if absf(card.position.y - target_y) > 0.01:
			var tw: Tween = card.create_tween()
			tw.tween_property(card, "position:y", target_y, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if _snack_card != null:
		_snack_card.add_theme_stylebox_override("panel", card_selected if _snack_highlighted else card_normal)
		var snack_y: float = 0.0 if _snack_highlighted else 4.0
		if absf(_snack_card.position.y - snack_y) > 0.01:
			var tw2: Tween = _snack_card.create_tween()
			tw2.tween_property(_snack_card, "position:y", snack_y, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
