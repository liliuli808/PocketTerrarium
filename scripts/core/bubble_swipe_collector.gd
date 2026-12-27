class_name BubbleSwipeCollector
extends Control

## 一指滑屏收取泡泡：
## - IdleBubbleSystem 产出的露珠泡泡在屏幕空间缓缓上浮
## - 单指按下 / 滑过泡泡即收取：连续收取触发五声音阶上升音（每颗泡泡音高 +1 级）
## - 「祝福：晨露暴击」生效时按等级概率触发双倍露珠
## - 不拦截 HUD 按钮与空白区域手势：只有命中泡泡时才消费输入，其余照常旋转瓶身

signal bubble_collected(screen_pos: Vector2, amount: int, chain_index: int, is_crit: bool)
signal bubble_spawned(screen_pos: Vector2, amount: int, golden: bool)

const MAX_BUBBLES: int = 24
const BUBBLE_LIFETIME_SEC: float = 9.0
const BUBBLE_FADE_SEC: float = 1.0
const HIT_RADIUS: float = 34.0
const BUBBLE_SIZE: float = 48.0
const CHAIN_WINDOW_SEC: float = 1.25
const FLOAT_SPEED: float = 26.0
const SAMPLE_RATE: int = 22050
const AUDIO_POOL_SIZE: int = 4

## C 大调五声音阶（C D E G A 跨两个八度），连续收取音高逐级上升
const SCALE_FREQS: Array[float] = [
	523.25, 587.33, 659.25, 783.99, 880.0,
	1046.5, 1174.66, 1318.51, 1567.98, 1760.0,
	2093.0, 2349.32, 2637.02, 3135.96, 3520.0, 4186.0,
]

@export var economy_manager: EconomyManager
@export var gacha_draft_system: GachaDraftSystem
@export var feedback_manager: FeedbackManager
@export var grid_manager: GridManager
@export var item_database: ItemDatabase

var collection_enabled: bool = true

## 每个元素：{ "node": Control, "pos": Vector2, "amount": int, "age": float, "phase": float, "golden": bool }
var _bubbles: Array[Dictionary] = []
var _blockers: Array[Control] = []
var _active_finger: int = -1
var _prev_pos: Vector2 = Vector2.ZERO
var _chain_count: int = 0
var _last_collect_time: float = -1000.0
var _last_note_index: int = -1
var _rng := RandomNumberGenerator.new()
var _tones: Array[AudioStreamWAV] = []
var _players: Array[AudioStreamPlayer] = []
var _player_cursor: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()
	_build_tones()
	_build_audio_pool()


func _build_tones() -> void:
	_tones.clear()
	for freq: float in SCALE_FREQS:
		_tones.append(_generate_tone_wav(freq, 0.26, 0.32, 11.0))


func _build_audio_pool() -> void:
	for i: int in range(AUDIO_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "ScaleNotePlayer_%d" % i
		add_child(player)
		_players.append(player)


func _generate_tone_wav(freq: float, duration_sec: float, amplitude: float, decay_rate: float) -> AudioStreamWAV:
	var sample_count: int = maxi(1, int(float(SAMPLE_RATE) * duration_sec))
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	var phase: float = 0.0
	for i: int in range(sample_count):
		var t: float = float(i) / float(SAMPLE_RATE)
		phase += TAU * freq / float(SAMPLE_RATE)
		var attack: float = minf(1.0, t / 0.004)
		var env: float = attack * exp(-decay_rate * t)
		var wave: float = (sin(phase) * 0.78 + sin(phase * 2.0) * 0.22) * env * amplitude
		var pcm: int = clampi(int(wave * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func set_ui_blockers(controls: Array[Control]) -> void:
	_blockers = controls


func set_collection_enabled(enabled: bool) -> void:
	collection_enabled = enabled
	if not enabled:
		_active_finger = -1


func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value


func get_bubble_count() -> int:
	return _bubbles.size()


func get_bubble_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for b: Dictionary in _bubbles:
		out.append(b["pos"] as Vector2)
	return out


func get_bubble_amounts() -> Array[int]:
	var out: Array[int] = []
	for b: Dictionary in _bubbles:
		out.append(int(b.get("amount", 0)))
	return out


func get_chain_count() -> int:
	return _chain_count


func get_last_note_index() -> int:
	return _last_note_index


func reset_chain() -> void:
	_chain_count = 0
	_last_collect_time = -1000.0
	_last_note_index = -1


func clear_bubbles() -> void:
	for b: Dictionary in _bubbles:
		var node: Variant = b.get("node")
		if node is Node and is_instance_valid(node):
			(node as Node).queue_free()
	_bubbles.clear()


# ------------------------------------------------------------
# 泡泡生成与上浮动画
# ------------------------------------------------------------

func spawn_bubble(screen_pos: Vector2, amount: int, color: Color = Color("#8FD3E8"), golden: bool = false) -> bool:
	if _bubbles.size() >= MAX_BUBBLES or amount <= 0:
		return false
	var vp_size: Vector2 = _get_viewport_size()
	var pos: Vector2 = Vector2(
		clampf(screen_pos.x, BUBBLE_SIZE * 0.5, maxf(BUBBLE_SIZE * 0.5, vp_size.x - BUBBLE_SIZE * 0.5)),
		clampf(screen_pos.y, BUBBLE_SIZE * 0.5, maxf(BUBBLE_SIZE * 0.5, vp_size.y - BUBBLE_SIZE * 0.5))
	)

	var node := Panel.new()
	node.name = "DewBubble"
	node.custom_minimum_size = Vector2(BUBBLE_SIZE, BUBBLE_SIZE)
	node.size = Vector2(BUBBLE_SIZE, BUBBLE_SIZE)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg: Color = Color("#F4C95D") if golden else Color(color.r, color.g, color.b, 0.82)
	var border: Color = Color("#FFF6D8") if golden else Color(1.0, 1.0, 1.0, 0.95)
	node.add_theme_stylebox_override("panel", UITheme.style(bg, border, int(BUBBLE_SIZE * 0.5), 2, 3, 8 if golden else 5, 0.22 if golden else 0.16, 2.0))

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_child(cc)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 1)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(row)
	row.add_child(UITheme.clay_icon("clay_sparkle" if golden else "clay_dew", 15.0))
	var lbl := Label.new()
	lbl.text = str(amount)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", UITheme.font_bold())
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color("#6B4A12") if golden else Color("#2B515E"))
	row.add_child(lbl)
	add_child(node)

	var entry: Dictionary = {
		"node": node,
		"pos": pos,
		"amount": amount,
		"age": 0.0,
		"phase": _rng.randf_range(0.0, TAU),
		"golden": golden,
		"color": bg,
	}
	_bubbles.append(entry)
	_sync_bubble_node(entry)
	bubble_spawned.emit(pos, amount, golden)
	return true


func _process(delta: float) -> void:
	if _bubbles.is_empty():
		return
	var i: int = _bubbles.size() - 1
	while i >= 0:
		var b: Dictionary = _bubbles[i]
		var age: float = float(b.get("age", 0.0)) + delta
		b["age"] = age
		var pos: Vector2 = b["pos"] as Vector2
		pos.y -= FLOAT_SPEED * delta
		pos.x += sin(age * 1.8 + float(b.get("phase", 0.0))) * 10.0 * delta
		b["pos"] = pos
		var node: Variant = b.get("node")
		var node_valid: bool = node is Control and is_instance_valid(node)
		if node_valid:
			_sync_bubble_node(b)
			var fade_start: float = BUBBLE_LIFETIME_SEC
			if age > fade_start:
				var alpha: float = clampf(1.0 - (age - fade_start) / BUBBLE_FADE_SEC, 0.0, 1.0)
				(node as Control).modulate.a = alpha
		if age >= BUBBLE_LIFETIME_SEC + BUBBLE_FADE_SEC:
			if node_valid:
				(node as Node).queue_free()
			_bubbles.remove_at(i)
		i -= 1


func _sync_bubble_node(b: Dictionary) -> void:
	var node: Variant = b.get("node")
	if not (node is Control) or not is_instance_valid(node):
		return
	var ctrl := node as Control
	var pos: Vector2 = b["pos"] as Vector2
	ctrl.position = pos - Vector2(BUBBLE_SIZE * 0.5, BUBBLE_SIZE * 0.5)
	# 轻微呼吸缩放，吸引玩家滑屏
	var age: float = float(b.get("age", 0.0))
	var s: float = 1.0 + 0.05 * sin(age * 3.2 + float(b.get("phase", 0.0)))
	ctrl.scale = Vector2(s, s)
	ctrl.pivot_offset = Vector2(BUBBLE_SIZE * 0.5, BUBBLE_SIZE * 0.5)


# ------------------------------------------------------------
# 滑屏收取
# ------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not collection_enabled:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _active_finger != -1 or _is_point_blocked_by_ui(touch.position):
				return
			_active_finger = touch.index
			_prev_pos = touch.position
			if collect_bubbles_along_segment(touch.position, touch.position) > 0:
				get_viewport().set_input_as_handled()
		elif touch.index == _active_finger:
			_active_finger = -1
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index != _active_finger:
			return
		if collect_bubbles_along_segment(_prev_pos, drag.position) > 0:
			get_viewport().set_input_as_handled()
		_prev_pos = drag.position


## 一指滑屏：收取线段 from -> to 路径上（距离 <= HIT_RADIUS）的所有泡泡，返回收取数量
func collect_bubbles_along_segment(from: Vector2, to: Vector2) -> int:
	var collected: int = 0
	var i: int = _bubbles.size() - 1
	while i >= 0:
		var b: Dictionary = _bubbles[i]
		var pos: Vector2 = b["pos"] as Vector2
		if _distance_point_to_segment(pos, from, to) <= HIT_RADIUS:
			_collect_index(i)
			collected += 1
		i -= 1
	return collected


func collect_at_point(point: Vector2) -> int:
	return collect_bubbles_along_segment(point, point)


## 自动收集以 center 为圆心、radius 半径内的泡泡（供背果小刺猬光环调用）
func collect_bubbles_near(center: Vector2, radius: float = 150.0) -> int:
	var collected: int = 0
	var i: int = _bubbles.size() - 1
	while i >= 0:
		var b: Dictionary = _bubbles[i]
		var pos: Vector2 = b["pos"] as Vector2
		if pos.distance_to(center) <= radius:
			_collect_index(i)
			collected += 1
		i -= 1
	return collected


func _get_global_crit_chance() -> float:
	var chance: float = 0.0
	if gacha_draft_system != null:
		chance += gacha_draft_system.get_blessing_value("bubble_crit_chance")
	if grid_manager != null and item_database != null:
		for key: Vector3i in grid_manager.get_all_keys_3d():
			var item_id: String = grid_manager.get_item_id_3d(key)
			if item_id.is_empty():
				continue
			var data: Dictionary = item_database.get_item(item_id)
			if str(data.get("aura_type", "")) == "global_crit_chance":
				chance += float(data.get("aura_value", 0.0))
	return clampf(chance, 0.0, 1.0)


func _collect_index(idx: int) -> void:
	if idx < 0 or idx >= _bubbles.size():
		return
	var b: Dictionary = _bubbles[idx]
	_bubbles.remove_at(idx)
	var pos: Vector2 = b["pos"] as Vector2
	var amount: int = int(b.get("amount", 0))
	var golden: bool = bool(b.get("golden", false))

	# 「祝福：晨露暴击」+ 浮空星石（global_crit_chance）叠加概率双倍露珠
	var is_crit: bool = false
	var crit_chance: float = _get_global_crit_chance()
	if crit_chance > 0.0 and _rng.randf() < crit_chance:
		is_crit = true
		amount *= 2
	if golden and not is_crit:
		amount = int(ceilf(float(amount) * 1.0))

	# 连击音阶：1.25 秒内连续收取，音高逐级上升
	var now_sec: float = float(Time.get_ticks_msec()) * 0.001
	if now_sec - _last_collect_time <= CHAIN_WINDOW_SEC:
		_chain_count += 1
	else:
		_chain_count = 0
	_last_collect_time = now_sec
	var note_index: int = clampi(_chain_count, 0, _tones.size() - 1)
	_last_note_index = note_index
	_play_note(note_index)

	if economy_manager != null:
		economy_manager.add_dew(amount)
	if feedback_manager != null:
		feedback_manager.trigger_haptic(8 if not is_crit else 16)

	_spawn_collect_pop(pos, amount, is_crit or golden)
	var node: Variant = b.get("node")
	if node is Node and is_instance_valid(node):
		(node as Node).queue_free()

	bubble_collected.emit(pos, amount, _chain_count, is_crit)


func _play_note(note_index: int) -> void:
	if AudioCompatGuard.safe_mode or _players.is_empty() or _tones.is_empty():
		return
	var player: AudioStreamPlayer = _players[_player_cursor]
	_player_cursor = (_player_cursor + 1) % _players.size()
	player.stream = _tones[clampi(note_index, 0, _tones.size() - 1)]
	player.volume_db = -6.0
	player.pitch_scale = 1.0
	player.play()


func _spawn_collect_pop(pos: Vector2, amount: int, highlight: bool) -> void:
	var lbl := Label.new()
	lbl.text = ("+%d" % amount)
	lbl.position = pos - Vector2(40.0, 18.0)
	lbl.custom_minimum_size = Vector2(80.0, 36.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", UITheme.font())
	lbl.add_theme_font_size_override("font_size", 20 if highlight else 17)
	lbl.add_theme_color_override("font_color", Color("#E0A546") if highlight else Color("#487E90"))
	lbl.add_theme_color_override("font_outline_color", Color("#FFF8EB"))
	lbl.add_theme_constant_override("outline_size", 4)
	add_child(lbl)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 46.0, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(lbl.queue_free)


# ------------------------------------------------------------
# 辅助
# ------------------------------------------------------------

func _distance_point_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var ab_len_sq: float = ab.length_squared()
	if ab_len_sq <= 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / ab_len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _get_viewport_size() -> Vector2:
	var vp: Viewport = get_viewport()
	if vp != null:
		var rect_size: Vector2 = vp.get_visible_rect().size
		if rect_size.x > 0.0 and rect_size.y > 0.0:
			return rect_size
	return Vector2(720.0, 1280.0)


func _is_point_blocked_by_ui(screen_pos: Vector2) -> bool:
	for ctrl: Control in _blockers:
		if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
			continue
		var local_pos: Vector2 = ctrl.get_global_transform_with_canvas().affine_inverse() * screen_pos
		if Rect2(Vector2.ZERO, ctrl.size).has_point(local_pos):
			return true
	return false
