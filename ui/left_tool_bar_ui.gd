class_name LeftToolBarUI
extends Control

## v3 左侧“极细玻璃胶囊条”工具栏（对齐 docs/ui_redesign/stitch_v3 与 6 条重构规范）：
## - 取消 4 个独立大白圆与常驻中文标签：4 个工具（喷壶 / 剪刀 / 镊子 / 铲子）收纳进 1 条细长半透明奶油竖向胶囊条
## - 仅显示粘土 SVG 图标；选中工具时图标底亮起柔和蜂蜜琥珀光晕，并在右侧短暂浮现 1.5 秒的小巧名称气泡后自动淡出
## - 内置修剪掉落露珠飞入顶部露珠胶囊的治愈动画

signal tool_button_pressed(tool_type: int)

const TOOL_SPECS: Array[Dictionary] = [
	{"type": ToolController.ToolType.WATERING_CAN, "name": "Btn_ToolWater", "label": "小喷壶", "icon": "clay_tool_water", "tint": Color("#86BBD8")},
	{"type": ToolController.ToolType.SCISSORS, "name": "Btn_ToolScissors", "label": "小剪刀", "icon": "clay_tool_scissors", "tint": Color("#DF8E78")},
	{"type": ToolController.ToolType.TWEEZERS, "name": "Btn_ToolTweezers", "label": "小镊子", "icon": "clay_tool_tweezers", "tint": Color("#B89FD4")},
	{"type": ToolController.ToolType.SHOVEL, "name": "Btn_ToolShovel", "label": "小铲子", "icon": "clay_tool_shovel", "tint": Color("#EBB356")},
]

var _cjk_font: SystemFont = null
var _bold_font: SystemFont = null
var _rail: PanelContainer = null
var _stack: VBoxContainer = null
var _buttons: Dictionary = {} # ToolType -> Button
var _labels: Dictionary = {} # ToolType -> Label (name bubble text source)
var _active_tool: int = ToolController.ToolType.NONE
var _name_bubble: PanelContainer = null
var _name_bubble_label: Label = null
var _bubble_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cjk_font = UITheme.font()
	_bold_font = UITheme.font_bold()
	_build_ui()
	_build_name_bubble()
	set_active_tool(ToolController.ToolType.NONE)
	_apply_safe_layout()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_layout):
		vp.size_changed.connect(_apply_safe_layout)


func _apply_safe_layout() -> void:
	if _rail == null:
		return
	var insets: Dictionary = UITheme.get_safe_insets(get_viewport())
	var s_left: float = float(insets["left"])
	_rail.offset_left = 8.0 + s_left
	_rail.offset_right = 60.0 + s_left


func set_active_tool(tool_type: int) -> void:
	_active_tool = tool_type
	var idle_s: StyleBoxFlat = UITheme.style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 24, 0, 0, 0)
	var idle_hover_s: StyleBoxFlat = UITheme.style(Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.5), 24, 1, 0, 3, 0.10, 2.0)
	var active_s: StyleBoxFlat = UITheme.style(Color(UITheme.CLAY_HONEY.r, UITheme.CLAY_HONEY.g, UITheme.CLAY_HONEY.b, 0.45), UITheme.CLAY_HONEY, 24, 2, 2, 10, 0.30, 3.0)

	for t_var: Variant in _buttons.keys():
		var t_id: int = int(t_var)
		var btn: Button = _buttons[t_id] as Button
		var is_sel: bool = (t_id == _active_tool)
		btn.add_theme_stylebox_override("normal", active_s if is_sel else idle_s)
		btn.add_theme_stylebox_override("hover", active_s if is_sel else idle_hover_s)
		btn.add_theme_stylebox_override("pressed", UITheme.v3_circle_pressed())
		btn.modulate = Color(1, 1, 1, 1.0 if is_sel else 0.86)

	if tool_type != ToolController.ToolType.NONE:
		_show_name_bubble(tool_type)


## 在选中工具右侧短暂浮现 1.5 秒的小巧名称气泡后自动淡出
func _show_name_bubble(tool_type: int) -> void:
	if _name_bubble == null or _name_bubble_label == null:
		return
	var btn: Button = _buttons.get(tool_type) as Button
	var lbl: Label = _labels.get(tool_type) as Label
	if btn == null or lbl == null:
		return
	_name_bubble_label.text = lbl.text
	if _bubble_tween != null and _bubble_tween.is_valid():
		_bubble_tween.kill()
	# 计算气泡位置：胶囊条右侧，与选中按钮垂直居中
	var btn_center_global: Vector2 = btn.global_position + btn.size * 0.5
	var local_btn_center: Vector2 = get_global_transform().affine_inverse() * btn_center_global
	var bubble_w: float = 14.0 + float(lbl.text.length()) * 15.0 + 14.0
	_name_bubble.custom_minimum_size = Vector2(bubble_w, 32.0)
	_name_bubble.size = Vector2(bubble_w, 32.0)
	var rail_right_local: float = (get_global_transform().affine_inverse() * _rail.global_position).x + _rail.size.x
	_name_bubble.position = Vector2(rail_right_local + 8.0, local_btn_center.y - 16.0)
	_name_bubble.visible = true
	_name_bubble.modulate = Color(1, 1, 1, 0)
	_bubble_tween = _name_bubble.create_tween()
	_bubble_tween.tween_property(_name_bubble, "modulate:a", 1.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bubble_tween.tween_interval(1.5)
	_bubble_tween.tween_property(_name_bubble, "modulate:a", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_bubble_tween.tween_callback(func() -> void: _name_bubble.visible = false)


func get_ui_blockers() -> Array[Control]:
	var blockers: Array[Control] = []
	for btn_var: Variant in _buttons.values():
		if btn_var is Control:
			blockers.append(btn_var as Control)
	return blockers


## 剪刀修剪掉落的发光露珠抛物线飞入顶部露珠计数胶囊
func spawn_flying_dew(start_screen_pos: Vector2, target_screen_pos: Vector2, amount: int) -> void:
	var drop := PanelContainer.new()
	drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop.size = Vector2(38.0, 38.0)
	drop.position = start_screen_pos - Vector2(19.0, 19.0)
	drop.add_theme_stylebox_override(
		"panel",
		UITheme.style(UITheme.CLAY_BLUE_L, UITheme.CLAY_BLUE, 19, 2, 3, 8, 0.18, 3.0)
	)
	add_child(drop)

	var lbl := Label.new()
	lbl.text = "+%d" % amount
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", _bold_font)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", UITheme.V3_INK)
	drop.add_child(lbl)

	var mid_pos: Vector2 = (start_screen_pos + target_screen_pos) * 0.5 + Vector2(-40.0, -70.0)
	var tw := create_tween()
	tw.tween_property(drop, "position", mid_pos, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(drop, "position", target_screen_pos, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(drop, "modulate:a", 0.2, 0.34)
	tw.tween_callback(drop.queue_free)


func _build_ui() -> void:
	_rail = PanelContainer.new()
	_rail.name = "LeftToolRail"
	_rail.anchor_left = 0.0
	_rail.anchor_right = 0.0
	_rail.anchor_top = 0.45
	_rail.anchor_bottom = 0.45
	_rail.offset_left = 8.0
	_rail.offset_right = 60.0
	_rail.offset_top = -108.0
	_rail.offset_bottom = 108.0
	_rail.grow_vertical = Control.GROW_DIRECTION_BOTH
	_rail.mouse_filter = Control.MOUSE_FILTER_STOP
	_rail.add_theme_stylebox_override("panel", UITheme.v3_panel(26, false, 12))
	add_child(_rail)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_theme_constant_override("margin_right", 4)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 6)
	_rail.add_child(pad)

	_stack = VBoxContainer.new()
	_stack.name = "LeftToolStack"
	_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	_stack.add_theme_constant_override("separation", 2)
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(_stack)

	for spec: Dictionary in TOOL_SPECS:
		var t_type: int = int(spec["type"])
		var btn := Button.new()
		btn.name = str(spec["name"])
		btn.custom_minimum_size = Vector2(44.0, 46.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = ""
		btn.tooltip_text = str(spec["label"])
		btn.add_theme_stylebox_override("normal", UITheme.style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 24, 0, 0, 0))
		btn.add_theme_stylebox_override("hover", UITheme.style(Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.5), 24, 1, 0, 3, 0.10, 2.0))
		btn.add_theme_stylebox_override("pressed", UITheme.v3_circle_pressed())
		btn.pressed.connect(func() -> void: tool_button_pressed.emit(t_type))
		UITheme.add_press_bounce(btn, 0.90)
		_stack.add_child(btn)

		var cc := CenterContainer.new()
		cc.set_anchors_preset(Control.PRESET_FULL_RECT)
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(cc)
		cc.add_child(UITheme.clay_icon(str(spec["icon"]), 30.0))

		# 隐藏标签仅作为名称气泡文案来源
		var lbl := Label.new()
		lbl.text = str(spec["label"])
		lbl.visible = false
		btn.add_child(lbl)

		_buttons[t_type] = btn
		_labels[t_type] = lbl


func _build_name_bubble() -> void:
	_name_bubble = PanelContainer.new()
	_name_bubble.name = "ToolNameBubble"
	_name_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_bubble.visible = false
	_name_bubble.add_theme_stylebox_override("panel", UITheme.v3_panel(16, true, 8))
	add_child(_name_bubble)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 4)
	pad.add_theme_constant_override("margin_bottom", 4)
	_name_bubble.add_child(pad)

	_name_bubble_label = Label.new()
	_name_bubble_label.text = "小喷壶"
	_name_bubble_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_bubble_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_bubble_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_bubble_label.add_theme_font_override("font", _bold_font)
	_name_bubble_label.add_theme_font_size_override("font_size", 13)
	_name_bubble_label.add_theme_color_override("font_color", UITheme.V3_INK)
	pad.add_child(_name_bubble_label)
