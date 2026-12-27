class_name RandomEventUI
extends Control

## 随机奇遇互动 UI（严格对齐 v3 暖奶油亚麻毛玻璃 + 粘土图标规范，无系统 Emoji）
## 包含：
## 1. 屏幕常驻【奇遇测试】小胶囊（Btn_RandomEventTest 一键轮换触发；旁侧列表按钮可按需点选任意事件）
## 2. 跟随瓶口的来访动物气泡 / 猫头鹰邮差 / 七彩巨型泡泡（RandomEventWorldBadge、Btn_GiantBubble）
## 3. 流星雨时刻顶部横幅（MeteorFrenzyBanner）
## 4. 来访互动弹窗（RandomEventModal）：免费欢迎 / 喂零食、好感进度点、奇迹概率、露珠与抽卡券奖励、收编庆祝卡

signal test_trigger_requested()

const ANIMAL_ICON_FALLBACK: String = "clay_paw"
const OWL_ICON: String = "clay_item_star_owl"

var manager: RandomEventManager = null
var _camera: Camera3D = null
var _grid_manager: GridManager = null

var _world_badge: Control = null
var _world_badge_btn: Button = null
var _world_badge_icon: TextureRect = null
var _world_badge_label: Label = null
var _world_badge_sub: Label = null
var _world_badge_timer_lbl: Label = null
var _world_badge_panel: PanelContainer = null

var _giant_bubble_root: Control = null
var _giant_bubble_btn: Button = null
var _giant_bubble_count_lbl: Label = null
var _giant_bubble_hint_lbl: Label = null

var _meteor_banner: PanelContainer = null
var _meteor_label: Label = null

var _test_btn: Button = null
var _test_btn_label: Label = null
var _picker_btn: Button = null
var _test_menu_panel: PanelContainer = null
var _test_menu_vb: VBoxContainer = null

var _modal_backdrop: Panel = null
var _modal_card: PanelContainer = null
var _modal_vb: VBoxContainer = null
var _free_btn: Button = null
var _snack_btn: Button = null
var _close_btn: Button = null
var _buy_snack_btn: Button = null

var _feedback_manager: FeedbackManager = null
var _toast_cb: Callable = Callable()
var _suppressed: bool = false
var _time: float = 0.0
var _last_animal_bob: float = 0.0
## 用于非收编互动后刷新弹窗但保留好感变化提示
var _last_interact_summary: String = ""
var _modal_mode: String = "dialog" # dialog | recruit_result
var _test_buttons_enabled: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_test_trigger_widgets()
	_build_world_badge()
	_build_giant_bubble()
	_build_meteor_banner()
	_build_modal()
	_build_test_menu_panel()


func setup(p_manager: RandomEventManager, camera: Camera3D, grid: GridManager, feedback: FeedbackManager = null, toast_cb: Callable = Callable()) -> void:
	manager = p_manager
	_camera = camera
	_grid_manager = grid
	_feedback_manager = feedback
	_toast_cb = toast_cb

	if manager != null:
		if not manager.active_event_changed.is_connected(_on_active_event_changed):
			manager.active_event_changed.connect(_on_active_event_changed)
		if not manager.visitor_interacted.is_connected(_on_visitor_interacted):
			manager.visitor_interacted.connect(_on_visitor_interacted)
		if not manager.phenomenon_completed.is_connected(_on_phenomenon_completed):
			manager.phenomenon_completed.connect(_on_phenomenon_completed)

	_build_test_menu_rows()
	_on_active_event_changed(manager.get_active_event() if manager != null else {})


func set_toast_callback(cb: Callable) -> void:
	_toast_cb = cb


func set_suppressed(suppressed: bool) -> void:
	_suppressed = suppressed
	if _test_btn != null:
		_test_btn.visible = (not suppressed) and _test_buttons_enabled
	if _picker_btn != null:
		_picker_btn.visible = (not suppressed) and _test_buttons_enabled
	if suppressed:
		_close_test_menu()
		close_dialog()
	_refresh_world_visibility()


func set_test_buttons_visible(show_buttons: bool) -> void:
	_test_buttons_enabled = show_buttons
	if _test_btn != null:
		_test_btn.visible = show_buttons and (not _suppressed)
	if _picker_btn != null:
		_picker_btn.visible = show_buttons and (not _suppressed)
	if not show_buttons:
		_close_test_menu()


func are_test_buttons_visible() -> bool:
	return _test_buttons_enabled


func open_test_picker_menu() -> void:
	if _suppressed:
		return
	_open_test_menu()


func is_suppressed() -> bool:
	return _suppressed


func is_dialog_open() -> bool:
	return _modal_backdrop != null and _modal_backdrop.visible


func get_ui_blockers() -> Array[Control]:
	var out: Array[Control] = []
	for c: Control in [
		_test_btn,
		_picker_btn,
		_test_menu_panel,
		_world_badge_btn,
		_giant_bubble_btn,
		_meteor_banner,
		_modal_backdrop,
	]:
		if c != null:
			out.append(c)
	return out


# ------------------------------------------------------------
# 测试触发按钮（屏幕常驻，方便立即验收）
# ------------------------------------------------------------

func _build_test_trigger_widgets() -> void:
	# 放在右侧偏上空白区（HUD 下方、右侧滑轨上方），避开瓶身主体
	_test_btn = Button.new()
	_test_btn.name = "Btn_RandomEventTest"
	_test_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_test_btn.offset_left = -176.0
	_test_btn.offset_right = -14.0
	_test_btn.offset_top = 118.0
	_test_btn.offset_bottom = 160.0
	_test_btn.focus_mode = Control.FOCUS_NONE
	_test_btn.text = ""
	_test_btn.tooltip_text = "点击立即刷出一个随机奇遇（再次点击依次轮换各稀有度访客与天象）"
	_test_btn.add_theme_stylebox_override("normal", UITheme.v3_style(Color(252 / 255.0, 245 / 255.0, 232 / 255.0, 0.86), UITheme.V3_BORDER, 21, 2, 0, 10))
	_test_btn.add_theme_stylebox_override("hover", UITheme.v3_style(Color(255 / 255.0, 249 / 255.0, 232 / 255.0, 0.94), UITheme.CLAY_HONEY, 21, 2, 0, 12))
	_test_btn.add_theme_stylebox_override("pressed", UITheme.v3_style(Color(246 / 255.0, 232 / 255.0, 204 / 255.0, 0.95), UITheme.CLAY_HONEY, 21, 2, 0, 8))
	UITheme.add_press_bounce(_test_btn, 0.92)
	_test_btn.visible = false
	_test_btn.pressed.connect(_on_test_button_pressed)
	add_child(_test_btn)

	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_test_btn.add_child(hb)
	var ic := UITheme.clay_icon("clay_sparkle", 20.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)
	_test_btn_label = UITheme.v3_label("奇遇测试", 14, UITheme.V3_INK, true)
	_test_btn_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(_test_btn_label)

	_picker_btn = Button.new()
	_picker_btn.name = "Btn_RandomEventPicker"
	_picker_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_picker_btn.offset_left = -214.0
	_picker_btn.offset_right = -182.0
	_picker_btn.offset_top = 118.0
	_picker_btn.offset_bottom = 160.0
	_picker_btn.focus_mode = Control.FOCUS_NONE
	_picker_btn.text = ""
	_picker_btn.tooltip_text = "展开全部 12 种奇遇列表，直接挑选指定访客或天象验收"
	_picker_btn.add_theme_stylebox_override("normal", UITheme.v3_style(Color(252 / 255.0, 245 / 255.0, 232 / 255.0, 0.82), UITheme.V3_BORDER, 20, 2, 0, 8))
	_picker_btn.add_theme_stylebox_override("hover", UITheme.v3_circle_hover())
	_picker_btn.add_theme_stylebox_override("pressed", UITheme.v3_circle_pressed())
	_picker_btn.visible = false
	UITheme.add_press_bounce(_picker_btn, 0.92)
	_picker_btn.pressed.connect(func() -> void:
		if _feedback_manager != null:
			_feedback_manager.play_ui_click()
		if _test_menu_panel.visible:
			_close_test_menu()
		else:
			_open_test_menu()
	)
	add_child(_picker_btn)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picker_btn.add_child(cc)
	cc.add_child(UITheme.clay_icon("clay_menu", 20.0))


func _build_test_menu_rows() -> void:
	if _test_menu_panel == null or _test_menu_vb == null or manager == null:
		return
	for ch: Node in _test_menu_vb.get_children():
		ch.queue_free()

	var head := UITheme.v3_label("选择要验收的奇遇", 13, UITheme.V3_INK_SOFT, true)
	_test_menu_vb.add_child(head)

	# 顶部再加一个纯随机按钮
	var rand_btn := _make_test_menu_row("Btn_TestEvt_Random", "clay_gift", "完全随机（按权重抽取）", "N~SSR", "N")
	rand_btn.pressed.connect(func() -> void:
		_close_test_menu()
		_trigger_for_test("random", "")
	)
	_test_menu_vb.add_child(rand_btn)

	var all_events: Array[Dictionary] = manager.get_all_events()
	for e: Dictionary in all_events:
		var eid: String = str(e.get("id", ""))
		var r: String = str(e.get("rarity", "N"))
		var is_visitor: bool = str(e.get("event_type", "")) == "animal_visitor"
		var icon_name: String = "clay_item_%s" % str(e.get("animal_id", "")) if is_visitor else _phenomenon_icon(e)
		var row := _make_test_menu_row("Btn_TestEvt_%s" % eid, icon_name, manager.get_event_display_title(e), r, r)
		row.pressed.connect(func() -> void:
			_close_test_menu()
			_trigger_for_test("id", eid)
		)
		_test_menu_vb.add_child(row)


func _make_test_menu_row(node_name: String, icon_name: String, text: String, tag_text: String, rarity: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.custom_minimum_size = Vector2(0.0, 38.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	btn.add_theme_stylebox_override("normal", UITheme.style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 14, 0, 0, 0))
	btn.add_theme_stylebox_override("hover", UITheme.style(Color(UITheme.CLAY_HONEY_L.r, UITheme.CLAY_HONEY_L.g, UITheme.CLAY_HONEY_L.b, 0.5), Color(0, 0, 0, 0), 14, 0, 0, 0))
	btn.add_theme_stylebox_override("pressed", UITheme.style(Color(UITheme.CLAY_HONEY.r, UITheme.CLAY_HONEY.g, UITheme.CLAY_HONEY.b, 0.45), Color(0, 0, 0, 0), 14, 0, 0, 0))
	UITheme.add_press_bounce(btn, 0.95)
	btn.pressed.connect(func() -> void:
		if _feedback_manager != null:
			_feedback_manager.play_ui_click()
	)

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 8)
	pad.add_theme_constant_override("margin_right", 6)
	pad.add_theme_constant_override("margin_top", 2)
	pad.add_theme_constant_override("margin_bottom", 2)
	btn.add_child(pad)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(hb)

	var tex_name: String = icon_name if ResourceLoader.exists("res://assets/icons/clay/%s.svg" % icon_name) else "clay_sparkle"
	var ic := UITheme.clay_icon(tex_name, 24.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)

	var lbl := UITheme.v3_label(text, 13, UITheme.V3_INK, true)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hb.add_child(lbl)

	var tag := UITheme.pill(tag_text, UITheme.rarity_soft(rarity), UITheme.rarity_badge_color(rarity), 11, Color(0, 0, 0, 0), 0, 7, 1, true)
	hb.add_child(tag)
	return btn


func _phenomenon_icon(e: Dictionary) -> String:
	match str(e.get("effect_key", "")):
		"meteor_frenzy":
			return "clay_star"
		"instant_grow_all":
			return "clay_leaf"
		"grant_free_ticket":
			return "clay_item_star_owl"
		"tap_pinata_bubble":
			return "clay_dew"
	return "clay_gift"


func _build_test_menu_panel() -> void:
	if _test_menu_panel != null:
		return
	_test_menu_panel = PanelContainer.new()
	_test_menu_panel.name = "RandomEventTestMenu"
	_test_menu_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_test_menu_panel.offset_left = -348.0
	_test_menu_panel.offset_right = -14.0
	_test_menu_panel.offset_top = 168.0
	_test_menu_panel.offset_bottom = 168.0
	_test_menu_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_test_menu_panel.grow_vertical = Control.GROW_DIRECTION_END
	_test_menu_panel.custom_minimum_size = Vector2(330.0, 0.0)
	_test_menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_test_menu_panel.visible = false
	_test_menu_panel.add_theme_stylebox_override("panel", UITheme.v3_panel(24, true, 14))
	add_child(_test_menu_panel)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 10)
	_test_menu_panel.add_child(pad)

	var vb_outer := VBoxContainer.new()
	vb_outer.add_theme_constant_override("separation", 6)
	pad.add_child(vb_outer)

	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0.0, 380.0)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb_outer.add_child(sc)

	_test_menu_vb = VBoxContainer.new()
	_test_menu_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_test_menu_vb.add_theme_constant_override("separation", 2)
	sc.add_child(_test_menu_vb)


func _open_test_menu() -> void:
	_build_test_menu_panel()
	_test_menu_panel.visible = true
	UITheme.v3_pop_in(_test_menu_panel, 6.0, 0.18)


func _close_test_menu() -> void:
	if _test_menu_panel != null and _test_menu_panel.visible:
		_test_menu_panel.visible = false


func _on_test_button_pressed() -> void:
	if manager == null:
		return
	_close_test_menu()
	if _feedback_manager != null:
		_feedback_manager.play_ui_click()
	# 如果当前正开着互动弹窗，先关掉旧弹窗，再刷新新事件
	close_dialog()
	var e: Dictionary = manager.trigger_cycle_test_event()
	if not e.is_empty():
		var label_txt: String = manager.get_event_display_title(e)
		_test_btn_label.text = "奇遇测试"
		_toast("【测试奇遇】已刷出：%s" % label_txt)


func _trigger_for_test(mode: String, arg: String) -> Dictionary:
	if manager == null:
		return {}
	close_dialog()
	var e: Dictionary = {}
	if mode == "random":
		e = manager.trigger_random_event(true)
	elif mode == "id":
		e = manager.trigger_event_by_id(arg)
	if not e.is_empty():
		_toast("【测试奇遇】已刷出：%s" % manager.get_event_display_title(e))
	return e


## 外部/测试直接按 ID 触发并打开相应交互（若是对话类自动打开弹窗便于验收）
func test_trigger_event_id(event_id: String, auto_open_dialog: bool = true) -> Dictionary:
	var e: Dictionary = _trigger_for_test("id", event_id)
	if auto_open_dialog and str(e.get("event_type", "")) == "animal_visitor":
		open_visitor_dialog()
	return e


# ------------------------------------------------------------
# 世界内气泡：来访动物 / 猫头鹰 / 巨型泡泡 / 流星雨横幅
# ------------------------------------------------------------

func _build_world_badge() -> void:
	# 外层容器叫 RandomEventWorldBadge，点击按钮叫 Btn_EventVisitorBadge
	var root := Control.new()
	root.name = "RandomEventWorldBadge"
	root.custom_minimum_size = Vector2(168.0, 112.0)
	root.size = root.custom_minimum_size
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	add_child(root)
	_world_badge = root

	var panel := PanelContainer.new()
	panel.name = "VisitorBadgePanel"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UITheme.v3_style(Color(252 / 255.0, 245 / 255.0, 232 / 255.0, 0.95), UITheme.V3_BORDER, 28, 2, 3, 14))
	root.add_child(panel)
	_world_badge_panel = panel

	# 点击热区 Button 覆盖整个气泡，内部用透明样式
	var btn := Button.new()
	btn.name = "Btn_EventVisitorBadge"
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.add_theme_stylebox_override("normal", UITheme.style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 28, 0, 0, 0))
	btn.add_theme_stylebox_override("hover", UITheme.style(Color(1, 0.96, 0.86, 0.25), Color(0, 0, 0, 0), 28, 0, 0, 0))
	btn.add_theme_stylebox_override("pressed", UITheme.style(Color(1, 0.9, 0.7, 0.3), Color(0, 0, 0, 0), 28, 0, 0, 0))
	btn.pressed.connect(_on_world_badge_pressed)
	root.add_child(btn)
	_world_badge_btn = btn

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 12)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	root.add_child(pad)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(hb)

	_world_badge_icon = UITheme.clay_icon("clay_item_snail", 56.0)
	_world_badge_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(_world_badge_icon)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)

	_world_badge_label = UITheme.v3_label("来访", 14, UITheme.V3_INK, true)
	_world_badge_label.custom_minimum_size = Vector2(64, 0)
	vb.add_child(_world_badge_label)
	_world_badge_sub = UITheme.v3_label("点我互动", 11, UITheme.V3_INK_SOFT, false)
	vb.add_child(_world_badge_sub)
	_world_badge_timer_lbl = UITheme.v3_label("120s", 10, UITheme.V3_INK_SOFT, false)
	vb.add_child(_world_badge_timer_lbl)

	# 头顶小问号/爱心圆徽章（纯粘土图标，不用 Emoji）
	var star_badge := PanelContainer.new()
	star_badge.position = Vector2(4, -10)
	star_badge.custom_minimum_size = Vector2(30, 30)
	star_badge.size = Vector2(30, 30)
	star_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_badge.add_theme_stylebox_override("panel", UITheme.style(UITheme.CLAY_HONEY_L, UITheme.V3_BORDER, 15, 2, 2, 4))
	root.add_child(star_badge)
	var scc := CenterContainer.new()
	scc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_badge.add_child(scc)
	scc.add_child(UITheme.clay_icon("clay_heart", 17.0))


func _build_giant_bubble() -> void:
	var root := Control.new()
	root.name = "GiantBubbleWrap"
	root.custom_minimum_size = Vector2(188.0, 204.0)
	root.size = root.custom_minimum_size
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	add_child(root)
	_giant_bubble_root = root

	var btn := Button.new()
	btn.name = "Btn_GiantBubble"
	btn.anchor_left = 0.0
	btn.anchor_top = 0.0
	btn.anchor_right = 0.0
	btn.anchor_bottom = 0.0
	btn.position = Vector2(7.0, 0.0)
	btn.custom_minimum_size = Vector2(174.0, 174.0)
	btn.size = Vector2(174.0, 174.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	# 七彩柔光气泡底（低饱和雾蓝 + 丁香紫描边，多层光晕近似）
	btn.add_theme_stylebox_override("normal", UITheme.v3_style(Color(0.78, 0.90, 0.96, 0.88), Color(0.72, 0.62, 0.83, 0.85), 87, 4, 0, 18))
	btn.add_theme_stylebox_override("hover", UITheme.v3_style(Color(0.84, 0.94, 0.98, 0.94), UITheme.CLAY_LILAC, 87, 5, 0, 20))
	btn.add_theme_stylebox_override("pressed", UITheme.v3_style(Color(0.72, 0.87, 0.94, 0.95), UITheme.CLAY_HONEY, 87, 4, 0, 10))
	# 用正圆固定尺寸防止任何容器拉伸
	UITheme.add_press_bounce(btn, 0.90)
	btn.pressed.connect(_on_giant_bubble_pressed)
	root.add_child(btn)
	_giant_bubble_btn = btn

	# 按钮内部视觉：放在独立 PanelContainer 穿透点击（MOUSE_FILTER_IGNORE）
	var inner := MarginContainer.new()
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("margin_top", 12)
	inner.add_theme_constant_override("margin_bottom", 14)
	inner.add_theme_constant_override("margin_left", 10)
	inner.add_theme_constant_override("margin_right", 10)
	root.add_child(inner)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(vb)

	var ic_center := CenterContainer.new()
	ic_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(ic_center)
	ic_center.add_child(UITheme.clay_icon("clay_dew", 46.0))

	_giant_bubble_count_lbl = UITheme.v3_label("5", 32, UITheme.V3_INK, true)
	_giant_bubble_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_giant_bubble_count_lbl)

	_giant_bubble_hint_lbl = UITheme.v3_label("连点戳破泡泡", 13, UITheme.V3_INK, true)
	_giant_bubble_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_giant_bubble_hint_lbl)

	var bottom_pill := CenterContainer.new()
	bottom_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_pill)
	bottom_pill.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_pill.offset_top = -30.0
	bottom_pill.offset_bottom = 0.0
	bottom_pill.add_child(UITheme.pill("爆出露珠 + 神秘种子", Color(252 / 255.0, 245 / 255.0, 232 / 255.0, 0.92), UITheme.V3_INK, 12, UITheme.V3_BORDER, 1, 10, 3, true))


func _build_meteor_banner() -> void:
	_meteor_banner = PanelContainer.new()
	_meteor_banner.name = "MeteorFrenzyBanner"
	_meteor_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_meteor_banner.anchor_left = 0.5
	_meteor_banner.anchor_right = 0.5
	_meteor_banner.offset_left = -175.0
	_meteor_banner.offset_right = 175.0
	_meteor_banner.offset_top = 172.0
	_meteor_banner.offset_bottom = 210.0
	_meteor_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_meteor_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meteor_banner.visible = false
	_meteor_banner.add_theme_stylebox_override("panel", UITheme.v3_style(Color(0.96, 0.93, 0.99, 0.88), UITheme.CLAY_LILAC, 19, 2, 0, 10))
	add_child(_meteor_banner)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meteor_banner.add_child(hb)
	hb.add_child(UITheme.clay_icon("clay_star", 20.0))
	_meteor_label = UITheme.v3_label("流星雨时刻", 14, UITheme.V3_INK, true)
	_meteor_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(_meteor_label)


func _process(delta: float) -> void:
	_time += delta
	if _suppressed:
		return

	if manager != null and not manager.has_active_event() and _modal_mode == "dialog" and is_dialog_open():
		# 事件自然离开/被替换时，如果弹窗还停留在对话态，自动收起
		close_dialog()

	_refresh_timers_and_positions(delta)


func _refresh_timers_and_positions(_delta: float) -> void:
	if manager == null:
		return
	var e: Dictionary = manager.get_active_event()
	if e.is_empty():
		return

	var is_visitor: bool = str(e.get("event_type", "")) == "animal_visitor"
	var effect_key: String = str(e.get("effect_key", ""))
	var remain: float = manager.get_active_remaining_sec()

	if _meteor_banner.visible:
		_meteor_label.text = "流星雨时刻 · 产泡×3 · %ds" % int(ceil(remain))

	if is_visitor and _world_badge.visible and is_instance_valid(_world_badge):
		_world_badge_timer_lbl.text = "%ds 后离开" % int(ceil(remain))
		var key_arr: Array = e.get("anchor_key", [0, 0, 0]) as Array
		var key := Vector3i(int(key_arr[0]), int(key_arr[1]), int(key_arr[2]))
		var live_pos: Vector3 = manager.get_visitor_live_world_pos() if manager.has_method("get_visitor_live_world_pos") else Vector3.ZERO
		_place_world_control(_world_badge, key, Vector2(84.0, 112.0), 1.55, live_pos)
	elif effect_key == "grant_free_ticket" and _world_badge.visible and is_instance_valid(_world_badge):
		_world_badge_timer_lbl.text = "点击签收 · %ds" % int(ceil(remain))
		_place_world_control(_world_badge, Vector3i(0, 0, 0), Vector2(84.0, 112.0), 3.2)
	elif effect_key == "tap_pinata_bubble" and _giant_bubble_root.visible and is_instance_valid(_giant_bubble_root):
		var vp: Vector2 = get_viewport_rect().size
		var bob: float = sin(_time * 2.2) * 7.0
		_giant_bubble_root.position = Vector2((vp.x - 188.0) * 0.5, vp.y * 0.40 + bob)


func _place_world_control(ctrl: Control, key: Vector3i, size_hint: Vector2, world_y_offset: float, override_world_pos: Vector3 = Vector3.ZERO) -> void:
	var screen_pos := Vector2(size_hint.x * 0.5 + 286.0, 430.0)
	if _camera != null and _grid_manager != null:
		var base_wpos: Vector3 = override_world_pos if override_world_pos != Vector3.ZERO else _grid_manager.get_tile_world_top_3d(key)
		var wpos: Vector3 = base_wpos + Vector3(0.0, world_y_offset, 0.0)
		if _camera.is_position_behind(wpos):
			ctrl.visible = false
			return
		screen_pos = _camera.unproject_position(wpos)
	var vp: Vector2 = get_viewport_rect().size
	if vp.x < 100.0:
		vp = Vector2(720, 1280)
	# 避开顶部 HUD（y<180）与底部托盘（y>1040），同时别压住左侧工具栏和右侧滑轨
	var bob_y: float = sin(_time * 2.8) * 6.0
	var x: float = clampf(screen_pos.x - ctrl.size.x * 0.5, 84.0, maxf(84.0, vp.x - ctrl.size.x - 84.0))
	var y: float = clampf(screen_pos.y - ctrl.size.y + bob_y, 192.0, maxf(192.0, vp.y - 380.0))
	ctrl.position = Vector2(x, y)


func _refresh_world_visibility() -> void:
	var e: Dictionary = manager.get_active_event() if manager != null else {}
	var show_world: bool = not _suppressed and not e.is_empty()

	if _world_badge != null:
		_world_badge.visible = false
	if _giant_bubble_root != null:
		_giant_bubble_root.visible = false
	if _meteor_banner != null:
		_meteor_banner.visible = false
	if not show_world:
		return

	if str(e.get("event_type", "")) == "animal_visitor":
		var animal_id: String = str(e.get("animal_id", ""))
		_world_badge_icon.texture = UITheme.load_clay_icon("clay_item_%s" % animal_id, ANIMAL_ICON_FALLBACK)
		_world_badge_label.text = _short_animal_label(animal_id)
		_world_badge_sub.text = "好感 %d/%d · 点我" % [
			manager.get_bond_progress(animal_id),
			int(e.get("bond_needed_to_recruit", 1)),
		]
		var r: String = str(e.get("rarity", "N"))
		_world_badge_panel.add_theme_stylebox_override("panel", UITheme.v3_style(
			UITheme.rarity_bg(r).lerp(Color(252 / 255.0, 245 / 255.0, 232 / 255.0, 0.95), 0.45),
			UITheme.rarity_color(r),
			28, 2, 3, 14
		))
		_world_badge.visible = true
		_refresh_timers_and_positions(0.0)
		return

	match str(e.get("effect_key", "")):
		"meteor_frenzy":
			_meteor_banner.visible = true
			_refresh_timers_and_positions(0.0)
		"grant_free_ticket":
			_world_badge_icon.texture = UITheme.load_clay_icon(OWL_ICON, "clay_ticket")
			_world_badge_label.text = "猫头鹰邮差"
			_world_badge_sub.text = "签收免费抽卡券"
			_world_badge_panel.add_theme_stylebox_override("panel", UITheme.v3_style(Color(252 / 255.0, 245 / 255.0, 232 / 255.0, 0.96), UITheme.CLAY_BLUE, 28, 2, 3, 14))
			_world_badge.visible = true
			_refresh_timers_and_positions(0.0)
		"tap_pinata_bubble":
			_giant_bubble_root.visible = true
			_update_giant_bubble_count()


func _short_animal_label(animal_id: String) -> String:
	if manager != null:
		var nm: String = manager.get_animal_name(animal_id)
		# 简化名字去掉“小/迷路”等长前缀？保留 4 字以内更好读
		return nm if nm.length() <= 6 else nm.substr(0, 6)
	return animal_id


func _update_giant_bubble_count() -> void:
	if manager == null:
		return
	var e: Dictionary = manager.get_active_event()
	var left: int = int(e.get("taps_left", 5))
	_giant_bubble_count_lbl.text = str(left)
	_giant_bubble_hint_lbl.text = "再点 %d 下！" % left if left < 5 else "连点戳破泡泡"


func _on_world_badge_pressed() -> void:
	if manager == null:
		return
	if _feedback_manager != null:
		_feedback_manager.play_ui_click()
	var e: Dictionary = manager.get_active_event()
	if str(e.get("event_type", "")) == "animal_visitor":
		open_visitor_dialog()
	elif str(e.get("effect_key", "")) == "grant_free_ticket":
		var res: Dictionary = manager.claim_owl_post()
		if bool(res.get("ok", false)):
			_show_note_dialog("猫头鹰邮差的信", "owl", res)


func _on_giant_bubble_pressed() -> void:
	if manager == null:
		return
	var res: Dictionary = manager.tap_giant_bubble()
	if not bool(res.get("ok", false)):
		return
	if bool(res.get("popped", false)):
		_giant_bubble_root.visible = false
		_show_note_dialog("七彩巨型泡泡爆开啦！", "bubble", res)
	else:
		_update_giant_bubble_count()
		# 每点一下回弹更 Q 弹
		_giant_bubble_count_lbl.pivot_offset = _giant_bubble_count_lbl.size * 0.5
		var tw: Tween = _giant_bubble_count_lbl.create_tween()
		_giant_bubble_count_lbl.scale = Vector2(1.35, 1.35)
		tw.tween_property(_giant_bubble_count_lbl, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------
# 信号响应
# ------------------------------------------------------------

func _on_active_event_changed(_active_event: Dictionary) -> void:
	_refresh_world_visibility()


func _on_visitor_interacted(result: Dictionary) -> void:
	if not is_dialog_open():
		return
	# 在弹窗内展示本次奖励与好感变化；若收编则由 recruit 视图接管
	var parts: PackedStringArray = PackedStringArray()
	parts.append("+%d 露珠" % int(result.get("dew_gained", 0)))
	if int(result.get("tickets_gained", 0)) > 0:
		parts.append("+%d 抽卡券" % int(result.get("tickets_gained", 0)))
	parts.append("好感 +%d" % int(result.get("bond_gain", 1)))
	_last_interact_summary = " · ".join(parts)
	if not bool(result.get("recruited", false)):
		_populate_dialog_content(manager.get_active_event())
		UITheme.v3_pop_in(_modal_card, 4.0, 0.14)


func _on_phenomenon_completed(_event_data: Dictionary, result: Dictionary) -> void:
	# 非 UI 主动触发的自然完成（例如外部直接调 manager）也给出提示
	if result.get("reason", "") == "natural_end":
		return
	if result.get("effect", "") == "instant_grow_all":
		_toast("彩虹阵雨拂过！%d 株幼苗立刻推进了 %d 秒成长" % [int(result.get("affected_plants", 0)), int(result.get("boost_sec", 90))])
		if _feedback_manager != null:
			_feedback_manager.play_sfx("water_chime")


# ------------------------------------------------------------
# 来访互动弹窗 & 收编/奇观结果弹窗
# ------------------------------------------------------------

func _build_modal() -> void:
	_modal_backdrop = Panel.new()
	_modal_backdrop.name = "RandomEventModal"
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.visible = false
	_modal_backdrop.add_theme_stylebox_override("panel", UITheme.style(Color(0.36, 0.26, 0.18, 0.28), Color(0, 0, 0, 0), 0, 0, 0, 0))
	# 点击背景不收起（避免误触丢失互动节奏），用明确的关闭按钮
	add_child(_modal_backdrop)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_backdrop.add_child(cc)

	_modal_card = PanelContainer.new()
	_modal_card.name = "RandomEventCard"
	_modal_card.custom_minimum_size = Vector2(584.0, 0.0)
	_modal_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_modal_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_modal_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_card.add_theme_stylebox_override("panel", UITheme.v3_panel(34, true, 20))
	cc.add_child(_modal_card)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 28)
	pad.add_theme_constant_override("margin_right", 28)
	pad.add_theme_constant_override("margin_top", 24)
	pad.add_theme_constant_override("margin_bottom", 26)
	_modal_card.add_child(pad)

	_modal_vb = VBoxContainer.new()
	_modal_vb.add_theme_constant_override("separation", 12)
	pad.add_child(_modal_vb)


func open_visitor_dialog() -> void:
	if manager == null or str(manager.get_active_event().get("event_type", "")) != "animal_visitor":
		return
	_modal_mode = "dialog"
	_last_interact_summary = ""
	_populate_dialog_content(manager.get_active_event())
	_modal_backdrop.visible = true
	UITheme.v3_pop_in(_modal_card, 10.0, 0.22)
	if _feedback_manager != null:
		_feedback_manager.play_ui_click()


func close_dialog() -> void:
	if _modal_backdrop != null and _modal_backdrop.visible:
		_modal_backdrop.visible = false
		_modal_mode = "dialog"


func close_dialog_instant() -> void:
	if _modal_backdrop != null:
		_modal_backdrop.visible = false
	_modal_mode = "dialog"


func _clear_modal_vb() -> void:
	_free_btn = null
	_snack_btn = null
	_close_btn = null
	_buy_snack_btn = null
	for ch: Node in _modal_vb.get_children():
		_modal_vb.remove_child(ch)
		ch.queue_free()


func _populate_dialog_content(e: Dictionary) -> void:
	_clear_modal_vb()
	if e.is_empty():
		return
	var animal_id: String = str(e.get("animal_id", ""))
	var rarity: String = str(e.get("rarity", "N"))
	var needed: int = maxi(1, int(e.get("bond_needed_to_recruit", 1)))
	var bond: int = manager.get_bond_progress(animal_id)
	var miracle_pct: int = int(round(float(e.get("miracle_recruit_chance", 0.0)) * 100.0))

	# 顶部标签行：稀有度胶囊 + 来访奇遇标题标签
	var top_row := HBoxContainer.new()
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_theme_constant_override("separation", 10)
	_modal_vb.add_child(top_row)
	top_row.add_child(UITheme.pill("%s 级访客" % rarity, UITheme.rarity_soft(rarity), UITheme.rarity_badge_color(rarity), 14, UITheme.rarity_color(rarity), 1, 14, 5, true))
	top_row.add_child(UITheme.pill("随机来访奇遇", UITheme.CLAY_HONEY_L.lerp(Color(1, 0.98, 0.92, 1), 0.4), UITheme.V3_INK, 13, Color(0, 0, 0, 0), 0, 12, 5, false))

	# 大图标圆形托底
	var icon_center := CenterContainer.new()
	icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_vb.add_child(icon_center)
	var circle_panel := UITheme.icon_bubble(122.0, UITheme.rarity_bg(rarity), UITheme.rarity_color(rarity), 3)
	icon_center.add_child(circle_panel)
	circle_panel.add_child(UITheme.clay_icon("clay_item_%s" % animal_id, 86.0))

	# 标题与对话
	var title := UITheme.v3_label(manager.get_event_display_title(e), 23, UITheme.V3_INK, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_vb.add_child(title)

	var dlg := UITheme.v3_label("「%s」" % str(e.get("dialogue", "")), 15, UITheme.V3_INK_SOFT, false)
	dlg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg.custom_minimum_size = Vector2(500.0, 0.0)
	dlg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_vb.add_child(dlg)

	# 好感进度卡片
	var bond_box := PanelContainer.new()
	bond_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bond_box.add_theme_stylebox_override("panel", UITheme.style(Color(0.96, 0.92, 0.84, 0.72), Color(0.95, 0.89, 0.78, 0.9), 20, 1, 0, 0))
	_modal_vb.add_child(bond_box)
	var bpad := MarginContainer.new()
	bpad.add_theme_constant_override("margin_left", 18)
	bpad.add_theme_constant_override("margin_right", 18)
	bpad.add_theme_constant_override("margin_top", 12)
	bpad.add_theme_constant_override("margin_bottom", 12)
	bond_box.add_child(bpad)
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 8)
	bpad.add_child(bvb)

	var bhead := HBoxContainer.new()
	bhead.add_theme_constant_override("separation", 6)
	bvb.add_child(bhead)
	var h_ic := UITheme.clay_icon("clay_heart", 20.0)
	h_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bhead.add_child(h_ic)
	var bl := UITheme.v3_label("留宿好感（永久累计）", 14, UITheme.V3_INK, true)
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bhead.add_child(bl)
	bhead.add_child(UITheme.v3_label("%d / %d" % [bond, needed], 16, UITheme.rarity_badge_color(rarity), true))

	var dots_row := HBoxContainer.new()
	dots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dots_row.add_theme_constant_override("separation", 10)
	bvb.add_child(dots_row)
	for i: int in range(needed):
		var filled: bool = i < bond
		dots_row.add_child(UITheme.make_dot(18.0, UITheme.CLAY_MOSS if filled else Color(0.88, 0.83, 0.76, 1.0), UITheme.CLAY_STROKE, 2))

	var miracle_lbl := UITheme.v3_label("每次互动有 %d%% 概率触发【奇迹留宿】立即收编 · 攒满好感直接入住" % miracle_pct, 12, UITheme.V3_INK_SOFT, false)
	miracle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	miracle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bvb.add_child(miracle_lbl)

	# 即时奖励预览行
	var rw_row := HBoxContainer.new()
	rw_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rw_row.add_theme_constant_override("separation", 14)
	_modal_vb.add_child(rw_row)
	rw_row.add_child(_make_reward_chip("clay_dew", "免费 +%d 露珠" % int(e.get("free_reward_dew", 0)), UITheme.CLAY_BLUE_L))
	var tickets: int = int(e.get("reward_free_ticket", 0))
	if tickets > 0:
		rw_row.add_child(_make_reward_chip("clay_ticket", "每次 +%d 抽卡券" % tickets, UITheme.CLAY_LILAC))
	rw_row.add_child(_make_reward_chip("clay_dew", "喂食 %d 露珠" % int(e.get("snack_reward_dew", 0)), UITheme.CLAY_HONEY_L))

	# 本次互动即时反馈横幅
	if not _last_interact_summary.is_empty():
		var fb_pill := UITheme.pill("刚才收获：" + _last_interact_summary, Color(0.89, 0.95, 0.85, 0.95), UITheme.LEAF_DARK, 14, UITheme.CLAY_MOSS, 1, 12, 6, true)
		fb_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_modal_vb.add_child(fb_pill)

	# 按钮区：免费欢迎（每次来访限互动 1 次）
	var already_interacted: bool = bool(e.get("interacted", false))
	_free_btn = _make_action_button("Btn_EventFreeAction", "clay_heart",
		"本次已欢迎 · 期待下次重逢" if already_interacted else str(e.get("free_action_label", "轻轻欢迎")),
		"好感已永久保存（%d / %d）" % [bond, needed] if already_interacted else ("好感 +1 · +%d 露珠%s" % [
			int(e.get("free_reward_dew", 0)),
			(" · +%d 抽卡券" % tickets) if tickets > 0 else "",
		]), false)
	_free_btn.disabled = already_interacted
	_free_btn.pressed.connect(func() -> void: _perform_visit_action(false))
	_modal_vb.add_child(_free_btn)

	# 喂零食按钮
	var snack_id: String = str(e.get("snack_item_id", "snack_berry"))
	var snack_cnt: int = _get_snack_count(snack_id)
	var snack_name: String = "甜浆果" if snack_id == "snack_berry" else "小鱼干"
	_snack_btn = _make_action_button("Btn_EventSnackAction", "clay_item_%s" % snack_id,
		"本次来访已互动过啦" if already_interacted else str(e.get("snack_action_label", "喂零食")),
		"下次再来访时可继续投喂增进好感" if already_interacted else ("好感 +2 · +%d 露珠 · 库存 %s ×%d" % [
			int(e.get("snack_reward_dew", 0)),
			snack_name,
			snack_cnt,
		]), true)
	_snack_btn.disabled = already_interacted or snack_cnt <= 0
	_snack_btn.pressed.connect(func() -> void: _perform_visit_action(true))
	_modal_vb.add_child(_snack_btn)

	if not already_interacted and snack_cnt <= 0:
		# 零食品耗尽时提供一键露珠补货
		var buy_cost: int = 20 if snack_id == "snack_berry" else 25
		_buy_snack_btn = Button.new()
		_buy_snack_btn.name = "Btn_EventBuySnack"
		_buy_snack_btn.custom_minimum_size = Vector2(0.0, 38.0)
		_buy_snack_btn.text = "零食不够啦？花 %d 露珠去商店捎 2 份回来" % buy_cost
		UITheme.apply_clay_secondary(_buy_snack_btn, 13, 19, UITheme.V3_INK_SOFT)
		_buy_snack_btn.pressed.connect(func() -> void: _buy_snack_from_shop(snack_id))
		_modal_vb.add_child(_buy_snack_btn)

	# 底部关闭（已互动过则挥手道别并结束本次来访）
	var close_row := HBoxContainer.new()
	close_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_modal_vb.add_child(close_row)
	_close_btn = Button.new()
	_close_btn.name = "Btn_EventClose"
	_close_btn.custom_minimum_size = Vector2(240.0, 44.0)
	_close_btn.text = "挥手道别（下次再见）" if already_interacted else "让它先在瓶口逛一会儿"
	UITheme.apply_clay_secondary(_close_btn, 14, 22, UITheme.V3_INK_SOFT)
	_close_btn.pressed.connect(func() -> void:
		if _feedback_manager != null:
			_feedback_manager.play_ui_click()
		var cur_ev: Dictionary = manager.get_active_event() if manager != null else {}
		close_dialog()
		if manager != null and bool(cur_ev.get("interacted", false)):
			manager.dismiss_active_event()
	)
	close_row.add_child(_close_btn)


func _make_reward_chip(icon_name: String, text: String, bg: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", UITheme.style(bg.lerp(Color(1, 0.98, 0.93, 1), 0.35), Color(0, 0, 0, 0), 14, 0, 0, 0))
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 5)
	m.add_theme_constant_override("margin_bottom", 5)
	p.add_child(m)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(hb)
	var ic := UITheme.clay_icon(icon_name, 16.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)
	hb.add_child(UITheme.v3_label(text, 12, UITheme.V3_INK, true))
	return p


func _make_action_button(node_name: String, icon_name: String, title_text: String, sub_text: String, green: bool) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.custom_minimum_size = Vector2(0.0, 68.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.text = ""
	if green:
		UITheme.apply_clay_green(btn, 16, 24)
	else:
		UITheme.apply_clay_primary(btn, 16, 24)

	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 18)
	pad.add_theme_constant_override("margin_right", 18)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	btn.add_child(pad)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(hb)

	var ic_wrap := CenterContainer.new()
	ic_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic_wrap.custom_minimum_size = Vector2(38, 38)
	hb.add_child(ic_wrap)
	ic_wrap.add_child(UITheme.clay_icon(icon_name, 34.0))

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)

	var t_lbl := UITheme.v3_label(title_text, 16, UITheme.ON_LEAF_BTN if green else UITheme.V3_INK, true)
	t_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(t_lbl)
	var s_lbl := UITheme.v3_label(sub_text, 12, Color(0.92, 0.98, 0.90, 1.0) if green else UITheme.HONEY_DARK, false)
	s_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(s_lbl)
	return btn


func _get_snack_count(snack_id: String) -> int:
	if manager != null and manager.economy_manager != null:
		return manager.economy_manager.get_snack_count(snack_id)
	return 0


func _buy_snack_from_shop(snack_id: String) -> void:
	if manager == null or manager.economy_manager == null:
		return
	var catalog_id: String = "buy_snack_berry" if snack_id == "snack_berry" else "buy_snack_fish"
	var ok: bool = manager.economy_manager.purchase_catalog_item(catalog_id)
	if ok:
		_toast("已补货 2 份零食，快喂给小客人吧！")
	else:
		_toast("露珠不够买零食啦，先点免费欢迎或者去滑屏收露珠吧~")
	_populate_dialog_content(manager.get_active_event())


func _perform_visit_action(use_snack: bool) -> void:
	if manager == null:
		return
	var res: Dictionary = manager.interact_visitor(use_snack)
	if not bool(res.get("ok", false)):
		_toast(str(res.get("reason", "暂时无法互动")))
		return
	if bool(res.get("recruited", false)):
		_show_recruit_result(res)


func _show_recruit_result(res: Dictionary) -> void:
	_clear_modal_vb()
	_modal_mode = "recruit_result"
	var animal_id: String = str(res.get("animal_id", ""))
	var rarity: String = str(res.get("rarity", "N"))
	var is_miracle: bool = bool(res.get("miracle", false))
	var is_new: bool = bool(res.get("is_new", true))
	var new_star: int = int(res.get("new_star", 1))

	_modal_vb.add_child(_centered_pill("奇迹留宿达成！" if is_miracle else "好感满值 · 留宿成功！", UITheme.rarity_soft(rarity), UITheme.rarity_badge_color(rarity), UITheme.rarity_color(rarity)))

	var icon_center := CenterContainer.new()
	icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_vb.add_child(icon_center)
	var circle_panel := UITheme.icon_bubble(140.0, UITheme.CLAY_HONEY_L, UITheme.CLAY_HONEY, 3)
	icon_center.add_child(circle_panel)
	circle_panel.add_child(UITheme.clay_icon("clay_item_%s" % animal_id, 96.0))

	var animal_name: String = str(res.get("animal_name", animal_id))
	var title := UITheme.v3_label("%s 永久入驻生态瓶！" % animal_name, 24, UITheme.V3_INK, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_vb.add_child(title)

	var desc_txt: String = "它决定留下来陪你一起守护这个小瓶子啦。" if is_new else "已经认识的老朋友又来投奔你，收藏星级提升了！"
	var desc := UITheme.v3_label(desc_txt, 15, UITheme.V3_INK_SOFT, false)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_vb.add_child(desc)

	# 星级展示（粘土星星图标）
	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", 6)
	_modal_vb.add_child(star_row)
	for i: int in range(clampi(new_star, 1, 5)):
		star_row.add_child(UITheme.clay_icon("clay_star", 30.0))
	star_row.add_child(UITheme.v3_label("  当前星级 ★%d" % new_star, 14, UITheme.HONEY_DARK, true))

	# 收获汇总
	var summary_card := PanelContainer.new()
	summary_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary_card.add_theme_stylebox_override("panel", UITheme.style(Color(0.96, 0.93, 0.86, 0.85), Color(0.94, 0.88, 0.76, 1), 20, 1, 0, 0))
	_modal_vb.add_child(summary_card)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 16)
	m.add_theme_constant_override("margin_right", 16)
	m.add_theme_constant_override("margin_top", 12)
	m.add_theme_constant_override("margin_bottom", 12)
	summary_card.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	m.add_child(v)
	v.add_child(_centered_text("已直接放进瓶内地表空地，并加入永久图鉴收藏", 13, UITheme.V3_INK_SOFT))
	var rw_text: String = "本次奖励：+%d 露珠" % int(res.get("dew_gained", 0))
	if int(res.get("tickets_gained", 0)) > 0:
		rw_text += "  ·  +%d 免费抽卡券" % int(res.get("tickets_gained", 0))
	v.add_child(_centered_text(rw_text, 15, UITheme.V3_INK, true))

	_close_btn = Button.new()
	_close_btn.name = "Btn_EventClose"
	_close_btn.custom_minimum_size = Vector2(0.0, 52.0)
	_close_btn.text = "太棒啦，去看看它"
	UITheme.apply_clay_primary(_close_btn, 17, 26)
	_close_btn.pressed.connect(func() -> void:
		close_dialog()
		if _feedback_manager != null:
			_feedback_manager.play_ui_click()
	)
	_modal_vb.add_child(_close_btn)

	_modal_backdrop.visible = true
	UITheme.v3_pop_in(_modal_card, 12.0, 0.24)
	if _feedback_manager != null:
		_feedback_manager.play_sfx("codex_unlock")
		_feedback_manager.trigger_haptic(24)


func _centered_pill(text: String, bg: Color, fg: Color, border: Color) -> CenterContainer:
	var holder := PanelContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_theme_stylebox_override("panel", UITheme.style(bg, border, 999, 2, 0, 0))
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.custom_minimum_size = Vector2(0, 34)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 16)
	m.add_theme_constant_override("margin_right", 16)
	holder.add_child(m)
	var lbl := UITheme.v3_label(text, 15, fg, true)
	m.add_child(lbl)
	# 用外层 CenterContainer 居中
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(holder)
	return cc


func _centered_text(text: String, size: int, col: Color, bold: bool = false) -> Label:
	var l := UITheme.v3_label(text, size, col, bold)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(500.0, 0.0)
	return l


func _show_note_dialog(title_text: String, kind: String, result: Dictionary) -> void:
	_clear_modal_vb()
	_modal_mode = "note"
	_modal_vb.add_child(_centered_pill("奇遇小确幸", UITheme.CLAY_BLUE_L, UITheme.V3_INK, UITheme.CLAY_BLUE))

	var icon_center := CenterContainer.new()
	icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_vb.add_child(icon_center)
	var circle_panel := UITheme.icon_bubble(124.0, Color(0.93, 0.96, 0.99, 1), UITheme.CLAY_BLUE, 3)
	icon_center.add_child(circle_panel)
	circle_panel.add_child(UITheme.clay_icon("clay_item_star_owl" if kind == "owl" else "clay_dew", 84.0))

	_modal_vb.add_child(_centered_text(title_text, 23, UITheme.V3_INK, true))

	if kind == "owl":
		_modal_vb.add_child(_centered_text("获得免费生态礼盒抽卡券 ×%d（已放入礼盒抽卡）" % int(result.get("tickets_gained", 1)), 16, UITheme.HONEY_DARK, true))
		var note_card := PanelContainer.new()
		note_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		note_card.add_theme_stylebox_override("panel", UITheme.style(UITheme.CREAM_BRIGHT, UITheme.OUTLINE_VARIANT, 16, 2, 0, 0))
		_modal_vb.add_child(note_card)
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", 20)
		m.add_theme_constant_override("margin_right", 20)
		m.add_theme_constant_override("margin_top", 14)
		m.add_theme_constant_override("margin_bottom", 14)
		note_card.add_child(m)
		m.add_child(_centered_text(str(result.get("note", "")), 15, UITheme.V3_INK_SOFT))
	else:
		_modal_vb.add_child(_centered_text("爆出 +%d 露珠 和 神秘植物【%s】！" % [int(result.get("dew_gained", 0)), str(result.get("seed_item_name", "种子"))], 17, UITheme.V3_INK, true))
		_modal_vb.add_child(_centered_text("种子卡牌已放进你的手牌/背包，现在就可以摆进瓶子！", 14, UITheme.V3_INK_SOFT))

	_close_btn = Button.new()
	_close_btn.name = "Btn_EventClose"
	_close_btn.custom_minimum_size = Vector2(0.0, 52.0)
	_close_btn.text = "收下这份心意"
	UITheme.apply_clay_primary(_close_btn, 17, 26)
	_close_btn.pressed.connect(func() -> void:
		close_dialog()
		if _feedback_manager != null:
			_feedback_manager.play_ui_click()
	)
	_modal_vb.add_child(_close_btn)

	_modal_backdrop.visible = true
	UITheme.v3_pop_in(_modal_card, 10.0, 0.22)


func _toast(text: String) -> void:
	if _toast_cb.is_valid():
		_toast_cb.call(text)


func _input(event: InputEvent) -> void:
	if _test_menu_panel != null and _test_menu_panel.visible and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var mp: Vector2 = mb.global_position
			if not _test_menu_panel.get_global_rect().has_point(mp) and not _picker_btn.get_global_rect().has_point(mp):
				_close_test_menu()
