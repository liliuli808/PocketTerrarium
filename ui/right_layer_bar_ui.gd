class_name RightLayerBarUI
extends Control

## v3 右侧“极简竖向玻璃滑轨胶囊”三层视角电梯（对齐 docs/ui_redesign/stitch_v3 与 6 条重构规范）：
## - 取消 3 个大白圆与文字：1 条极简竖向玻璃滑轨胶囊，自上而下排布 云端 / 地表 / 地下 三个小巧粘土图标
## - 图标之间用极细淡棕虚线串联；当前所在层亮起柔和苔藓绿光环；未解锁层带小锁角标

signal layer_button_pressed(layer_id: int)

const LAYER_SPECS: Array[Dictionary] = [
	{"layer": GridManager.LAYER_SKY, "name": "Btn_LayerSky", "label": "云端", "icon": "clay_layer_sky", "tint": Color("#86BBD8")},
	{"layer": GridManager.LAYER_SURFACE, "name": "Btn_LayerSurface", "label": "地表", "icon": "clay_layer_surface", "tint": Color("#8CB37D")},
	{"layer": GridManager.LAYER_UNDERGROUND, "name": "Btn_LayerUnder", "label": "地下", "icon": "clay_layer_under", "tint": Color("#B89FD4")},
]

var _cjk_font: SystemFont = null
var _bold_font: SystemFont = null
var _rail: PanelContainer = null
var _stack: VBoxContainer = null
var _buttons: Dictionary = {} # layer_id -> Button
var _lock_badges: Dictionary = {} # layer_id -> PanelContainer
var _labels: Dictionary = {} # layer_id -> Label
var _focused_layer: int = GridManager.LAYER_SURFACE
var _unlocked_layers: Array[int] = [GridManager.LAYER_SURFACE]
var _sandbox_open: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cjk_font = UITheme.font()
	_bold_font = UITheme.font_bold()
	_build_ui()
	update_state(GridManager.LAYER_SURFACE, [GridManager.LAYER_SURFACE], false)
	_apply_safe_layout()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_layout):
		vp.size_changed.connect(_apply_safe_layout)


func _apply_safe_layout() -> void:
	if _rail == null:
		return
	var insets: Dictionary = UITheme.get_safe_insets(get_viewport())
	var s_right: float = float(insets["right"])
	_rail.offset_right = -8.0 - s_right
	_rail.offset_left = -60.0 - s_right


func update_state(focused_layer: int, unlocked_layers: Array[int], sandbox_open: bool = false) -> void:
	_focused_layer = focused_layer
	_unlocked_layers = unlocked_layers.duplicate()
	_sandbox_open = sandbox_open

	var idle_s: StyleBoxFlat = UITheme.style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 22, 0, 0, 0)
	var idle_hover_s: StyleBoxFlat = UITheme.style(Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.5), 22, 1, 0, 3, 0.10, 2.0)
	var active_s: StyleBoxFlat = UITheme.style(Color(UITheme.CLAY_MOSS.r, UITheme.CLAY_MOSS.g, UITheme.CLAY_MOSS.b, 0.42), UITheme.CLAY_MOSS, 22, 2, 2, 10, 0.30, 3.0)

	for l_var: Variant in _buttons.keys():
		var lid: int = int(l_var)
		var btn: Button = _buttons[lid] as Button
		var lock_badge: PanelContainer = _lock_badges.get(lid) as PanelContainer
		var is_unlocked: bool = _unlocked_layers.has(lid) or _sandbox_open
		var is_sel: bool = (lid == _focused_layer)

		if is_sel:
			btn.add_theme_stylebox_override("normal", active_s)
			btn.add_theme_stylebox_override("hover", active_s)
			btn.modulate = Color(1, 1, 1, 1.0)
		elif is_unlocked:
			btn.add_theme_stylebox_override("normal", idle_s)
			btn.add_theme_stylebox_override("hover", idle_hover_s)
			btn.modulate = Color(1, 1, 1, 0.88)
		else:
			btn.add_theme_stylebox_override("normal", idle_s)
			btn.add_theme_stylebox_override("hover", idle_hover_s)
			btn.modulate = Color(1, 1, 1, 0.55)

		if lock_badge != null:
			lock_badge.visible = not is_unlocked

		var lbl: Label = _labels.get(lid) as Label
		if lbl != null:
			btn.tooltip_text = str(lbl.text)


func get_ui_blockers() -> Array[Control]:
	var out: Array[Control] = []
	for b_var: Variant in _buttons.values():
		if b_var is Control:
			out.append(b_var as Control)
	return out


func _build_ui() -> void:
	_rail = PanelContainer.new()
	_rail.name = "RightLayerRail"
	_rail.anchor_left = 1.0
	_rail.anchor_right = 1.0
	_rail.anchor_top = 0.45
	_rail.anchor_bottom = 0.45
	_rail.offset_left = -60.0
	_rail.offset_right = -8.0
	_rail.offset_top = -88.0
	_rail.offset_bottom = 88.0
	_rail.grow_vertical = Control.GROW_DIRECTION_BOTH
	_rail.mouse_filter = Control.MOUSE_FILTER_STOP
	_rail.add_theme_stylebox_override("panel", UITheme.v3_panel(26, false, 12))
	add_child(_rail)

	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_theme_constant_override("margin_right", 4)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	_rail.add_child(pad)

	_stack = VBoxContainer.new()
	_stack.name = "RightLayerStack"
	_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	_stack.add_theme_constant_override("separation", 0)
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(_stack)

	var idx: int = 0
	for spec: Dictionary in LAYER_SPECS:
		var lid: int = int(spec["layer"])
		if idx > 0:
			_stack.add_child(_make_dashed_connector())
		idx += 1

		var holder := Control.new()
		holder.custom_minimum_size = Vector2(44.0, 44.0)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stack.add_child(holder)

		var btn := Button.new()
		btn.name = str(spec["name"])
		btn.position = Vector2(0.0, 0.0)
		btn.size = Vector2(44.0, 44.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = ""
		btn.tooltip_text = str(spec["label"])
		btn.add_theme_stylebox_override("normal", UITheme.style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 22, 0, 0, 0))
		btn.add_theme_stylebox_override("hover", UITheme.style(Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.5), 22, 1, 0, 3, 0.10, 2.0))
		btn.add_theme_stylebox_override("pressed", UITheme.v3_circle_pressed())
		btn.pressed.connect(func() -> void: layer_button_pressed.emit(lid))
		UITheme.add_press_bounce(btn, 0.90)
		holder.add_child(btn)

		var cc := CenterContainer.new()
		cc.set_anchors_preset(Control.PRESET_FULL_RECT)
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(cc)
		cc.add_child(UITheme.clay_icon(str(spec["icon"]), 28.0))

		# 隐藏标签（仅作 tooltip 文案来源）
		var lbl := Label.new()
		lbl.text = str(spec["label"])
		lbl.visible = false
		btn.add_child(lbl)

		# 小锁角标（粘土锁图标）
		var lock_badge := PanelContainer.new()
		lock_badge.name = "LockBadge"
		lock_badge.position = Vector2(30.0, -2.0)
		lock_badge.custom_minimum_size = Vector2(18.0, 18.0)
		lock_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock_badge.add_theme_stylebox_override("panel", UITheme.style(Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.92), UITheme.V3_BORDER, 9, 1, 1, 2, 0.12, 1.0))
		holder.add_child(lock_badge)
		var lc := CenterContainer.new()
		lc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock_badge.add_child(lc)
		lc.add_child(UITheme.clay_icon("clay_lock", 12.0))

		_buttons[lid] = btn
		_lock_badges[lid] = lock_badge
		_labels[lid] = lbl


## 极细淡棕虚线（2 段小短划）
func _make_dashed_connector() -> Control:
	var cc := CenterContainer.new()
	cc.custom_minimum_size = Vector2(0.0, 10.0)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(vb)
	for i: int in range(2):
		var dash := ColorRect.new()
		dash.custom_minimum_size = Vector2(2.0, 3.0)
		dash.color = Color(UITheme.CLAY_STROKE.r, UITheme.CLAY_STROKE.g, UITheme.CLAY_STROKE.b, 0.32)
		dash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(dash)
	return cc
