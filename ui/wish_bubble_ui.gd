class_name WishBubbleUI
extends Control

## 跟随 3D 动物头顶的治愈系心愿气泡 UI（复刻参考图橘猫头顶的奶油对话气泡）
## - 将 WishManager 的活跃心愿实时投影到 2D 屏幕坐标，带轻柔上下浮动呼吸感
## - 点击气泡可查看心愿内容与奖励，若为投喂心愿可直接快捷投喂零食

signal wish_bubble_clicked(wish_instance: Dictionary)

const BUBBLE_SIZE: Vector2 = Vector2(68.0, 68.0)
const WORLD_Y_OFFSET: float = 1.42

var _camera: Camera3D = null
var _grid_manager: GridManager = null
var _suppressed: bool = false
var _time: float = 0.0

## Array of { "wish": Dictionary, "key": Vector3i, "node": Control, "button": Button, "phase": float }
var _bubbles: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(camera: Camera3D, grid_manager: GridManager) -> void:
	_camera = camera
	_grid_manager = grid_manager


func set_suppressed(suppressed: bool) -> void:
	_suppressed = suppressed
	visible = not suppressed


func get_active_bubble_count() -> int:
	return _bubbles.size()


func get_ui_blockers() -> Array[Control]:
	var blockers: Array[Control] = []
	for entry: Dictionary in _bubbles:
		var btn: Button = entry.get("button") as Button
		if btn != null and is_instance_valid(btn):
			blockers.append(btn)
	return blockers


func set_wishes(active_wishes: Array[Dictionary]) -> void:
	for entry: Dictionary in _bubbles:
		var node: Control = entry.get("node") as Control
		if node != null and is_instance_valid(node):
			node.queue_free()
	_bubbles.clear()

	for i: int in range(active_wishes.size()):
		var wish: Dictionary = active_wishes[i]
		var key: Vector3i = wish["key"] as Vector3i
		var built: Dictionary = _build_bubble_node(wish, i)
		var root_ctrl: Control = built["node"] as Control
		add_child(root_ctrl)
		_bubbles.append({
			"wish": wish.duplicate(true),
			"key": key,
			"node": root_ctrl,
			"button": built["button"] as Button,
			"phase": float(i) * 1.9,
		})

	_update_bubble_positions()


func _process(delta: float) -> void:
	if _suppressed or _bubbles.is_empty():
		return
	_time += delta
	_update_bubble_positions()


func _update_bubble_positions() -> void:
	if _camera == null or _grid_manager == null:
		return
	var vp_size: Vector2 = get_viewport_rect().size
	for entry: Dictionary in _bubbles:
		var node: Control = entry["node"] as Control
		if node == null or not is_instance_valid(node):
			continue
		var key: Vector3i = entry["key"] as Vector3i
		var base_pos: Vector3 = _grid_manager.get_tile_live_creature_pos_3d(key) if _grid_manager.has_method("get_tile_live_creature_pos_3d") else _grid_manager.get_tile_world_top_3d(key)
		var world_pos: Vector3 = base_pos + Vector3(0.0, WORLD_Y_OFFSET, 0.0)
		if _camera.is_position_behind(world_pos):
			node.visible = false
			continue
		var screen_pos: Vector2 = _camera.unproject_position(world_pos)
		var bob_y: float = sin(_time * 2.6 + float(entry["phase"])) * 5.0
		var pos := Vector2(
			clampf(screen_pos.x - BUBBLE_SIZE.x * 0.5, 14.0, maxf(14.0, vp_size.x - BUBBLE_SIZE.x - 14.0)),
			clampf(screen_pos.y - BUBBLE_SIZE.y - 10.0 + bob_y, 210.0, maxf(210.0, vp_size.y - 240.0))
		)
		node.position = pos
		node.visible = not _suppressed


func _build_bubble_node(wish: Dictionary, idx: int) -> Dictionary:
	var wd: Dictionary = wish.get("data", {}) as Dictionary
	var icon_id: String = str(wd.get("icon", ""))

	var root := Control.new()
	root.name = "WishBubble_%d" % idx
	root.custom_minimum_size = Vector2(BUBBLE_SIZE.x, BUBBLE_SIZE.y + 12.0)
	root.size = root.custom_minimum_size
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 气泡底端小三角尾巴（与参考图一致）
	var tail := Panel.new()
	tail.position = Vector2(BUBBLE_SIZE.x * 0.5 - 7.0, BUBBLE_SIZE.y - 6.0)
	tail.size = Vector2(14.0, 14.0)
	tail.pivot_offset = Vector2(7.0, 7.0)
	tail.rotation_degrees = 45.0
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tail.add_theme_stylebox_override("panel", _make_bubble_style(UITheme.CREAM, UITheme.OUTLINE, 3, 2, 0))
	root.add_child(tail)

	var btn := Button.new()
	btn.name = "WishBtn"
	btn.position = Vector2.ZERO
	btn.size = BUBBLE_SIZE
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = ""
	btn.add_theme_stylebox_override("normal", _make_bubble_style(Color(UITheme.CREAM.r, UITheme.CREAM.g, UITheme.CREAM.b, 0.95), UITheme.OUTLINE, 34, 2, 8))
	btn.add_theme_stylebox_override("hover", _make_bubble_style(UITheme.CREAM_BRIGHT, UITheme.HONEY, 34, 3, 10))
	btn.add_theme_stylebox_override("pressed", _make_bubble_style(UITheme.HIGHLIGHT, UITheme.OUTLINE, 34, 2, 4))
	btn.pressed.connect(func() -> void: wish_bubble_clicked.emit(wish.duplicate(true)))
	root.add_child(btn)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(center)

	var clay_tex: Texture2D = UITheme.load_clay_icon("clay_item_%s" % icon_id)
	if clay_tex == null:
		clay_tex = UITheme.load_clay_icon("clay_sparkle")
	if clay_tex != null:
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(46.0, 46.0)
		tr.texture = clay_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(tr)

	# 出现时的轻柔 Q 弹缩放
	root.pivot_offset = BUBBLE_SIZE * 0.5
	root.scale = Vector2(0.25, 0.25)
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	return {"node": root, "button": btn}


func _make_bubble_style(bg: Color, border: Color, radius: int, border_w: int, shadow_sz: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border_w)
	if shadow_sz > 0:
		sb.shadow_color = Color(UITheme.SHADOW_WARM.r, UITheme.SHADOW_WARM.g, UITheme.SHADOW_WARM.b, 0.20)
		sb.shadow_size = shadow_sz
		sb.shadow_offset = Vector2(0.0, 3.0)
	return sb
