class_name BubbleSwipeCollector
extends Control

## 晶莹晨露 3D 跟随、一指磁吸连收与弧线流光飞入顶部胶囊系统（v2）：
## - 视觉：自定义绘制半透明晶莹水珠 / 蜂蜜金珠（水滴廓形 + 水彩柔光 + 底部折射弧 + 左上弯月高光），彻底告别脏色圆片
## - 3D 锚定：每颗源自格子的露珠每帧紧贴其 3D 成熟植物/萌宠上方轻缓起伏，随瓶身 360° 旋转、缩放与三层切换自然隐藏
## - 单格合并长大：同格再次凝露时直接融入现有露珠并伴随水波涟漪，数值越攒越饱满、尺寸柔和增大
## - 零损失柔和入账：露珠永不凭空消失；静置满 18 秒后自动沿柔和弧线飞入顶部露珠胶囊（100% 基础露珠不流失），
##   而手动点划收取享有五声音阶逐级上升音效、水花溅射与晨露暴击双倍机会
## - 严防手势冲突：仅当首触命中可见露珠时进入滑收态；空白区旋转瓶身、放置建造、照料工具与弹窗打开期间绝不抢手势

signal bubble_collected(screen_pos: Vector2, amount: int, chain_index: int, is_crit: bool)
signal bubble_spawned(screen_pos: Vector2, amount: int, golden: bool)
signal bubble_auto_absorbed(screen_pos: Vector2, amount: int)

const MAX_BUBBLES: int = 10
const AUTO_ABSORB_AFTER_SEC: float = 18.0
const HIT_RADIUS: float = 44.0
const BASE_BUBBLE_SIZE: float = 46.0
const MAX_BUBBLE_SIZE: float = 62.0
const CHAIN_WINDOW_SEC: float = 1.45
const SCREEN_FLOAT_SPEED: float = 14.0
const SAMPLE_RATE: int = 22050
const AUDIO_POOL_SIZE: int = 4
const NO_TILE_KEY: Vector3i = Vector3i(-999, 0, 0)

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

var _camera: Camera3D = null
var _jar_camera_rig: JarCameraRig = null
var _top_bar_ui: TopBarUI = null
var _tool_controller: ToolController = null
var _bottom_dock_ui: BottomDockUI = null
var _compact_widget_mode: bool = false
var _hud_dew_target_override: Callable = Callable()

## 每个元素：{ "node": _DewdropVisual, "pos": Vector2, "tile_key": Vector3i, "world_anchored": bool,
##             "amount": int, "age": float, "phase": float, "golden": bool, "hidden_by_layer": bool,
##             "size_px": float, "base_scale": float, "pulse_scale": float }
var _bubbles: Array[Dictionary] = []
var _blockers: Array[Control] = []
var _active_finger: int = -1
var _swiping_bubbles: bool = false
var _mouse_swiping: bool = false
var _prev_pos: Vector2 = Vector2.ZERO
var _chain_count: int = 0
var _last_collect_time: float = -1000.0
var _last_note_index: int = -1
var _rng := RandomNumberGenerator.new()
var _tones: Array[AudioStreamWAV] = []
var _players: Array[AudioStreamPlayer] = []
var _player_cursor: int = 0
var _trail_overlay: _SwipeTrailOverlay = null


# ------------------------------------------------------------
# 内置自绘组件：晶莹水滴 / 水花涟漪 / 弧线流光露珠 / 划屏尾迹
# ------------------------------------------------------------

class _DewdropVisual extends Control:
	var amount: int = 1
	var golden: bool = false
	var glow_phase: float = 0.0
	var _lbl: Label = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lbl = Label.new()
		_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lbl.add_theme_font_override("font", UITheme.font_bold())
		_lbl.add_theme_constant_override("outline_size", 4)
		add_child(_lbl)

	func configure(new_amount: int, is_golden: bool, diameter: float) -> void:
		amount = new_amount
		golden = is_golden or new_amount >= 25
		var w: float = diameter + 14.0
		var h: float = diameter + 18.0
		custom_minimum_size = Vector2(w, h)
		size = Vector2(w, h)
		pivot_offset = Vector2(w * 0.5, h * 0.54)
		if _lbl != null:
			_lbl.text = "+%d" % amount
			var fsz: int = 13 if diameter < 49.0 else (14 if diameter < 55.0 else 15)
			_lbl.add_theme_font_size_override("font_size", fsz)
			_lbl.offset_top = 4.0
			if golden:
				_lbl.add_theme_color_override("font_color", Color("#6B4208"))
				_lbl.add_theme_color_override("font_outline_color", Color("#FFF8E0"))
			else:
				_lbl.add_theme_color_override("font_color", Color("#194D5E"))
				_lbl.add_theme_color_override("font_outline_color", Color("#F5FDFF"))
		queue_redraw()

	func _make_teardrop_pts(center: Vector2, rx: float, ry: float, steps: int = 28) -> PackedVector2Array:
		var pts := PackedVector2Array()
		pts.resize(steps)
		for i: int in range(steps):
			var th: float = (float(i) / float(steps)) * TAU - PI * 0.5
			var cy: float = sin(th)
			var cx: float = cos(th)
			# 顶部轻收成饱满露珠尖、底部丰盈圆润
			var pinch: float = 1.0 - 0.24 * maxf(0.0, -cy) * maxf(0.0, -cy)
			var tip_lift: float = -0.14 * pow(maxf(0.0, -cy), 3.0)
			pts[i] = center + Vector2(cx * rx * pinch, (cy + tip_lift) * ry)
		return pts

	func _draw() -> void:
		var c: Vector2 = Vector2(size.x * 0.5, size.y * 0.54)
		var r: float = (size.x - 14.0) * 0.5
		var pulse: float = 0.5 + 0.5 * sin(glow_phase)

		var outer_glow: Color = Color(1.0, 0.85, 0.36, 0.22 + 0.10 * pulse) if golden else Color(0.56, 0.90, 0.98, 0.20 + 0.08 * pulse)
		var outer_glow2: Color = Color(1.0, 0.92, 0.62, 0.14) if golden else Color(0.75, 0.96, 1.0, 0.13)
		var body_fill: Color = Color(1.0, 0.93, 0.68, 0.88) if golden else Color(0.80, 0.96, 1.0, 0.80)
		var lower_shade: Color = Color(0.92, 0.68, 0.22, 0.58) if golden else Color(0.32, 0.75, 0.87, 0.50)
		var rim_col: Color = Color(1.0, 0.98, 0.88, 0.95) if golden else Color(1.0, 1.0, 1.0, 0.94)
		var caustic_col: Color = Color(1.0, 0.99, 0.90, 0.62) if golden else Color(0.95, 1.0, 1.0, 0.55)

		# 1. 柔和水彩外晕
		draw_circle(c + Vector2(0.0, 2.0), r + 6.5 + 1.5 * pulse, outer_glow2)
		draw_circle(c + Vector2(0.0, 1.0), r + 3.0, outer_glow)

		# 2. 饱满水滴半透明晶莹主体
		var drop_pts: PackedVector2Array = _make_teardrop_pts(c, r, r * 1.06, 30)
		draw_colored_polygon(drop_pts, body_fill)

		# 3. 底部折射弯月色阶（营造玻璃球/晨露通透立体感）
		var inner_r: float = r * 0.82
		draw_arc(c + Vector2(0.0, r * 0.10), inner_r * 0.82, 0.28, PI - 0.28, 18, lower_shade, r * 0.28, true)

		# 4. 底部柔和反光焦散弧
		draw_arc(c + Vector2(0.0, r * 0.16), r * 0.68, 0.68, PI - 0.68, 14, caustic_col, 2.2, true)

		# 5. 清透玻璃描边
		var rim_closed := PackedVector2Array()
		rim_closed.append_array(drop_pts)
		rim_closed.append(drop_pts[0])
		draw_polyline(rim_closed, rim_col, 2.1, true)

		# 6. 左上角弯月高光 + 副晶点
		draw_arc(c + Vector2(-r * 0.12, -r * 0.08), r * 0.62, PI * 1.08, PI * 1.42, 12, Color(1.0, 1.0, 1.0, 0.94), 3.2, true)
		draw_circle(c + Vector2(-r * 0.44, -r * 0.34), maxf(2.0, r * 0.11), Color(1.0, 1.0, 1.0, 0.96))
		draw_circle(c + Vector2(-r * 0.22, -r * 0.52), maxf(1.4, r * 0.065), Color(1.0, 1.0, 1.0, 0.85))

		# 7. 蜂蜜金珠顶部小星芒
		if golden:
			var sc: Vector2 = c + Vector2(r * 0.48, -r * 0.56)
			var sr: float = 4.2 + 1.2 * pulse
			draw_line(sc - Vector2(sr, 0.0), sc + Vector2(sr, 0.0), Color(1.0, 0.99, 0.88, 0.95), 1.6, true)
			draw_line(sc - Vector2(0.0, sr), sc + Vector2(0.0, sr), Color(1.0, 0.99, 0.88, 0.95), 1.6, true)


class _SplashFx extends Control:
	var progress: float = 0.0
	var golden: bool = false
	var is_merge_only: bool = false
	var _dirs: Array[Vector2] = []

	func setup(center_pos: Vector2, is_golden: bool, merge_only: bool = false) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		golden = is_golden
		is_merge_only = merge_only
		var box: float = 110.0
		size = Vector2(box, box)
		position = center_pos - Vector2(box * 0.5, box * 0.5)
		_dirs.clear()
		var cnt: int = 5 if merge_only else 7
		for i: int in range(cnt):
			var ang: float = (float(i) / float(cnt)) * TAU + 0.3
			_dirs.append(Vector2(cos(ang), sin(ang)))
		var tw := create_tween()
		tw.tween_method(_set_p, 0.0, 1.0, 0.34 if merge_only else 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(queue_free)

	func _set_p(v: float) -> void:
		progress = v
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var alpha: float = clampf(1.0 - progress, 0.0, 1.0)
		var ring_col: Color = Color(1.0, 0.88, 0.44, alpha * 0.85) if golden else Color(0.68, 0.95, 1.0, alpha * 0.85)
		var rad: float = lerpf(16.0, 44.0 if not is_merge_only else 34.0, progress)
		draw_arc(c, rad, 0.0, TAU, 28, ring_col, lerpf(3.2, 0.8, progress), true)
		if not is_merge_only:
			var drop_col: Color = Color(1.0, 0.95, 0.68, alpha) if golden else Color(0.84, 0.98, 1.0, alpha)
			for i: int in range(_dirs.size()):
				var dist: float = lerpf(10.0, 38.0 + float(i % 2) * 8.0, progress)
				var dp: Vector2 = c + _dirs[i] * dist + Vector2(0.0, progress * progress * 10.0)
				draw_circle(dp, lerpf(4.0, 1.2, progress), drop_col)


class _FlyingDewOrb extends Control:
	var start_pos: Vector2 = Vector2.ZERO
	var ctrl_pos: Vector2 = Vector2.ZERO
	var end_pos: Vector2 = Vector2.ZERO
	var golden: bool = false
	var progress: float = 0.0
	var _trail: Array[Vector2] = []
	var _on_arrive: Callable

	func launch(from_pos: Vector2, to_pos: Vector2, is_golden: bool, duration: float, delay_sec: float, on_arrive: Callable) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		start_pos = from_pos
		end_pos = to_pos
		golden = is_golden
		_on_arrive = on_arrive
		var side: float = -1.0 if from_pos.x > to_pos.x * 0.65 else 1.0
		var mid: Vector2 = (from_pos + to_pos) * 0.5
		ctrl_pos = mid + Vector2(side * randf_range(55.0, 110.0), -randf_range(40.0, 95.0))
		_trail.clear()
		var tw := create_tween()
		if delay_sec > 0.001:
			tw.tween_interval(delay_sec)
		tw.tween_method(_step, 0.0, 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(_finish)

	func _eval_bezier(t: float) -> Vector2:
		var u: float = 1.0 - t
		return u * u * start_pos + 2.0 * u * t * ctrl_pos + t * t * end_pos

	func _step(v: float) -> void:
		progress = v
		var cur: Vector2 = _eval_bezier(v)
		_trail.append(cur)
		if _trail.size() > 7:
			_trail.remove_at(0)
		queue_redraw()

	func _finish() -> void:
		if _on_arrive.is_valid():
			_on_arrive.call()
		queue_free()

	func _draw() -> void:
		if _trail.is_empty():
			return
		var head: Vector2 = _trail[_trail.size() - 1]
		var glow_col: Color = Color(1.0, 0.84, 0.34, 0.35) if golden else Color(0.55, 0.92, 1.0, 0.34)
		var core_col: Color = Color(1.0, 0.94, 0.65, 0.96) if golden else Color(0.82, 0.97, 1.0, 0.96)
		var tail_base: Color = Color(1.0, 0.88, 0.45, 1.0) if golden else Color(0.68, 0.95, 1.0, 1.0)

		# 拖尾流光星点
		for i: int in range(_trail.size() - 1):
			var frac: float = float(i + 1) / float(_trail.size())
			var c: Color = tail_base
			c.a = frac * 0.58 * (1.0 - progress * 0.25)
			draw_circle(_trail[i], lerpf(2.2, 6.2, frac), c)

		var head_r: float = lerpf(8.5, 5.2, progress) + sin(progress * PI) * 2.5
		draw_circle(head, head_r + 5.5, glow_col)
		draw_circle(head, head_r, core_col)
		draw_circle(head + Vector2(-head_r * 0.3, -head_r * 0.3), head_r * 0.34, Color(1.0, 1.0, 1.0, 0.95))


class _SwipeTrailOverlay extends Control:
	var _pts: Array[Dictionary] = [] # { "pos": Vector2, "life": float }

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func add_point(p: Vector2) -> void:
		if not _pts.is_empty() and (_pts[_pts.size() - 1]["pos"] as Vector2).distance_to(p) < 6.0:
			return
		_pts.append({"pos": p, "life": 0.24})
		if _pts.size() > 18:
			_pts.remove_at(0)
		queue_redraw()

	func _process(delta: float) -> void:
		if _pts.is_empty():
			return
		var i: int = _pts.size() - 1
		while i >= 0:
			var life: float = float(_pts[i]["life"]) - delta
			if life <= 0.0:
				_pts.remove_at(i)
			else:
				_pts[i]["life"] = life
			i -= 1
		queue_redraw()

	func _draw() -> void:
		if _pts.size() < 2:
			return
		for i: int in range(1, _pts.size()):
			var p0: Vector2 = _pts[i - 1]["pos"] as Vector2
			var p1: Vector2 = _pts[i]["pos"] as Vector2
			var alpha: float = clampf(float(_pts[i]["life"]) / 0.24, 0.0, 1.0)
			var w: float = lerpf(2.0, 7.5, alpha)
			draw_line(p0, p1, Color(0.66, 0.94, 1.0, alpha * 0.42), w + 4.0, true)
			draw_line(p0, p1, Color(1.0, 1.0, 1.0, alpha * 0.78), w, true)


# ------------------------------------------------------------
# 生命周期与依赖注入
# ------------------------------------------------------------

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()
	_build_tones()
	_build_audio_pool()
	_trail_overlay = _SwipeTrailOverlay.new()
	_trail_overlay.name = "SwipeTrailOverlay"
	add_child(_trail_overlay)


func set_scene_refs(
	cam: Camera3D,
	jar_rig: JarCameraRig,
	top_bar: TopBarUI,
	tool_ctrl: ToolController,
	bottom_dock: BottomDockUI
) -> void:
	_camera = cam
	_jar_camera_rig = jar_rig
	_top_bar_ui = top_bar
	_tool_controller = tool_ctrl
	_bottom_dock_ui = bottom_dock


func _build_tones() -> void:
	_tones.clear()
	for freq: float in SCALE_FREQS:
		_tones.append(_generate_tone_wav(freq, 0.26, 0.30, 11.5))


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
		_swiping_bubbles = false
		_mouse_swiping = false


func set_suppressed(suppressed: bool) -> void:
	visible = not suppressed
	set_collection_enabled(not suppressed)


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


func has_tile_bubble(tile_key: Vector3i) -> bool:
	return _find_tile_bubble_index(tile_key) >= 0


func _find_tile_bubble_index(tile_key: Vector3i) -> int:
	for i: int in range(_bubbles.size()):
		var b: Dictionary = _bubbles[i]
		if bool(b.get("world_anchored", false)) and (b.get("tile_key", NO_TILE_KEY) as Vector3i) == tile_key:
			return i
	return -1


## 将新凝结的露珠柔和融入该格已有露珠（越攒越大颗 + 涟漪动效）
func add_to_tile_bubble(tile_key: Vector3i, extra_amount: int, promote_golden: bool = false) -> bool:
	if extra_amount <= 0:
		return false
	var idx: int = _find_tile_bubble_index(tile_key)
	if idx < 0:
		return false
	var b: Dictionary = _bubbles[idx]
	var new_amt: int = int(b.get("amount", 0)) + extra_amount
	var is_gold: bool = bool(b.get("golden", false)) or promote_golden or new_amt >= 25
	var diam: float = _diameter_for_amount(new_amt, is_gold)
	b["amount"] = new_amt
	b["golden"] = is_gold
	b["size_px"] = diam
	# 延长停留时间，让玩家能从容看到并收取长大后的饱满露珠
	b["age"] = minf(float(b.get("age", 0.0)), 6.0)
	var node: Variant = b.get("node")
	if node is _DewdropVisual and is_instance_valid(node):
		var vis := node as _DewdropVisual
		vis.configure(new_amt, is_gold, diam)
		if visible and not bool(b.get("hidden_by_layer", false)):
			var tw := vis.create_tween()
			tw.tween_property(vis, "scale", Vector2(1.22, 1.22), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(vis, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_spawn_splash_fx(b["pos"] as Vector2, is_gold, true)
	return true


## 槽满时柔和自动收取最旧的一颗露珠（100% 基础入账，永不白丢）
func auto_harvest_oldest() -> bool:
	if _bubbles.is_empty():
		return false
	var oldest_idx: int = 0
	var max_age: float = -1.0
	for i: int in range(_bubbles.size()):
		var a: float = float(_bubbles[i].get("age", 0.0))
		if a > max_age:
			max_age = a
			oldest_idx = i
	_collect_index(oldest_idx, true)
	return true


## 当某格物件被移除时，先将其头上尚未收集的露珠柔和入账，不让玩家白丢
func auto_harvest_tile(tile_key: Vector3i) -> bool:
	var idx: int = _find_tile_bubble_index(tile_key)
	if idx < 0:
		return false
	_collect_index(idx, true)
	return true


## 一键收取瓶内全部露珠（点击顶部露珠胶囊时触发，错峰五声音阶飞入）
func collect_all_bubbles() -> int:
	var count: int = _bubbles.size()
	if count <= 0:
		return 0
	var i: int = _bubbles.size() - 1
	while i >= 0:
		_collect_index(i, false)
		i -= 1
	return count


# ------------------------------------------------------------
# 露珠生成与 3D 锚定追踪
# ------------------------------------------------------------

func _diameter_for_amount(amount: int, golden: bool) -> float:
	var t: float = clampf((float(amount) - 3.0) / 32.0, 0.0, 1.0)
	var d: float = lerpf(BASE_BUBBLE_SIZE, MAX_BUBBLE_SIZE - 4.0, sqrt(t))
	if golden:
		d = maxf(d + 4.0, 52.0)
	return clampf(d, BASE_BUBBLE_SIZE, MAX_BUBBLE_SIZE)


func spawn_tile_bubble(tile_key: Vector3i, screen_pos: Vector2, amount: int, golden: bool = false) -> bool:
	if amount <= 0:
		return false
	if has_tile_bubble(tile_key):
		return add_to_tile_bubble(tile_key, amount, golden)
	if _bubbles.size() >= MAX_BUBBLES:
		auto_harvest_oldest()
	return _spawn_bubble_internal(screen_pos, amount, golden, tile_key, true)


## 兼容旧签名（奇遇流星雨、测试脚本直接传入屏幕坐标时使用）
func spawn_bubble(screen_pos: Vector2, amount: int, _color: Color = Color("#8FD3E8"), golden: bool = false) -> bool:
	if _bubbles.size() >= MAX_BUBBLES or amount <= 0:
		return false
	return _spawn_bubble_internal(screen_pos, amount, golden, NO_TILE_KEY, false)


func _spawn_bubble_internal(screen_pos: Vector2, amount: int, golden: bool, tile_key: Vector3i, world_anchored: bool) -> bool:
	var is_gold: bool = golden or amount >= 25
	var diam: float = _diameter_for_amount(amount, is_gold)
	var pos: Vector2 = _clamp_to_safe_playfield(screen_pos, diam, world_anchored)

	var node := _DewdropVisual.new()
	node.name = "DewBubble"
	node.configure(amount, is_gold, diam)
	node.scale = Vector2(0.25, 0.25)
	node.modulate = Color(1.0, 1.0, 1.0, 0.0)
	add_child(node)
	# 保持划屏尾迹层位于最上方
	if _trail_overlay != null and is_instance_valid(_trail_overlay):
		move_child(_trail_overlay, get_child_count() - 1)

	var entry: Dictionary = {
		"node": node,
		"pos": pos,
		"tile_key": tile_key,
		"world_anchored": world_anchored,
		"amount": amount,
		"age": 0.0,
		"phase": _rng.randf_range(0.0, TAU),
		"golden": is_gold,
		"hidden_by_layer": false,
		"size_px": diam,
	}
	_bubbles.append(entry)
	_sync_bubble_node(entry, true)

	# 晶莹凝结弹出动效
	var tw := node.create_tween().set_parallel(true)
	tw.tween_property(node, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	bubble_spawned.emit(pos, amount, is_gold)
	return true


func _clamp_to_safe_playfield(raw_pos: Vector2, diam: float, use_hud_margins: bool) -> Vector2:
	var vp_size: Vector2 = _get_viewport_size()
	var half: float = diam * 0.5
	if not use_hud_margins:
		return Vector2(
			clampf(raw_pos.x, half, maxf(half, vp_size.x - half)),
			clampf(raw_pos.y, half, maxf(half, vp_size.y - half))
		)
	if _compact_widget_mode:
		var c_left: float = maxf(half + 10.0, 36.0)
		var c_right: float = maxf(half + 10.0, 36.0)
		var c_top: float = maxf(half + 12.0, 74.0)
		var c_bot: float = maxf(half + 12.0, 56.0)
		return Vector2(
			clampf(raw_pos.x, c_left, maxf(c_left, vp_size.x - c_right)),
			clampf(raw_pos.y, c_top, maxf(c_top, vp_size.y - c_bot))
		)
	var insets: Dictionary = UITheme.get_safe_insets(get_viewport())
	var left_m: float = maxf(half + 12.0, 66.0 + float(insets["left"]))
	var right_m: float = maxf(half + 12.0, 66.0 + float(insets["right"]))
	var top_m: float = maxf(half + 12.0, 96.0 + float(insets["top"]))
	var bot_m: float = maxf(half + 12.0, 200.0 + float(insets["bottom"]))
	return Vector2(
		clampf(raw_pos.x, left_m, maxf(left_m, vp_size.x - right_m)),
		clampf(raw_pos.y, top_m, maxf(top_m, vp_size.y - bot_m))
	)


func set_compact_widget_mode(enabled: bool) -> void:
	_compact_widget_mode = enabled


func set_hud_dew_target_override(cb: Callable) -> void:
	_hud_dew_target_override = cb


func get_visible_bubble_count() -> int:
	var cnt: int = 0
	for b: Dictionary in _bubbles:
		if not bool(b.get("hidden_by_layer", false)):
			cnt += 1
	return cnt


func collect_all_visible_bubbles() -> int:
	var collected: int = 0
	var i: int = _bubbles.size() - 1
	while i >= 0:
		var b: Dictionary = _bubbles[i]
		if not bool(b.get("hidden_by_layer", false)):
			_collect_index(i, false)
			collected += 1
		i -= 1
	return collected


func _process(delta: float) -> void:
	if _bubbles.is_empty():
		return
	var focused_layer: int = grid_manager.focused_layer if grid_manager != null else 0
	var i: int = _bubbles.size() - 1
	while i >= 0:
		var b: Dictionary = _bubbles[i]
		var age: float = float(b.get("age", 0.0)) + delta
		b["age"] = age
		var phase: float = float(b.get("phase", 0.0))
		var diam: float = float(b.get("size_px", BASE_BUBBLE_SIZE))
		var hidden: bool = false

		if bool(b.get("world_anchored", false)) and _camera != null and grid_manager != null:
			var tk: Vector3i = b.get("tile_key", NO_TILE_KEY) as Vector3i
			if tk.x != focused_layer or not grid_manager.has_cell_3d(tk):
				hidden = true
			else:
				var bob_y: float = sin(age * 2.1 + phase) * 0.08
				var world_pos: Vector3 = grid_manager.get_tile_world_top_3d(tk) + Vector3(0.0, 0.88 + bob_y, 0.0)
				if _camera.is_position_behind(world_pos):
					hidden = true
				else:
					var projected: Vector2 = _camera.unproject_position(world_pos)
					var clamped: Vector2 = _clamp_to_safe_playfield(projected, diam, true)
					var prev_p: Vector2 = b["pos"] as Vector2
					b["pos"] = prev_p.lerp(clamped, clampf(delta * 24.0, 0.0, 1.0))
		else:
			var pos: Vector2 = b["pos"] as Vector2
			pos.y -= SCREEN_FLOAT_SPEED * delta
			pos.x += sin(age * 1.6 + phase) * 8.0 * delta
			b["pos"] = pos

		b["hidden_by_layer"] = hidden
		var node: Variant = b.get("node")
		if node is _DewdropVisual and is_instance_valid(node):
			var vis := node as _DewdropVisual
			vis.visible = not hidden
			vis.glow_phase = age * 2.6 + phase
			vis.queue_redraw()
			_sync_bubble_node(b, false)

		# 零损失柔和自动入账：静置满 18 秒不再蒸发，而是柔和弧线飞入顶部露珠胶囊！
		if age >= AUTO_ABSORB_AFTER_SEC:
			_collect_index(i, true)
		i -= 1


func _sync_bubble_node(b: Dictionary, skip_scale: bool) -> void:
	var node: Variant = b.get("node")
	if not (node is Control) or not is_instance_valid(node):
		return
	var ctrl := node as Control
	var pos: Vector2 = b["pos"] as Vector2
	ctrl.position = pos - Vector2(ctrl.size.x * 0.5, ctrl.size.y * 0.54)
	if not skip_scale:
		var age: float = float(b.get("age", 0.0))
		if age > 0.34:
			var s: float = 1.0 + 0.035 * sin(age * 2.8 + float(b.get("phase", 0.0)))
			ctrl.scale = Vector2(s, s)


# ------------------------------------------------------------
# 零冲突一指磁吸收取（移动端触摸 + PC 鼠标）
# ------------------------------------------------------------

func _can_accept_pointer_input(screen_pos: Vector2) -> bool:
	if not collection_enabled or not visible or _bubbles.is_empty():
		return false
	if _is_point_blocked_by_ui(screen_pos):
		return false
	if _tool_controller != null and _tool_controller.is_care_tool_active():
		return false
	if _bottom_dock_ui != null and _bottom_dock_ui.get_active_mode() == BottomDockUI.ToolMode.PLACE:
		return false
	if _jar_camera_rig != null and _jar_camera_rig.is_multi_touch_active():
		return false
	return true


func _input(event: InputEvent) -> void:
	if not collection_enabled or not visible:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _active_finger != -1 or not _can_accept_pointer_input(touch.position):
				return
			# 仅当首触直接点中/擦中露珠时才进入滑收态并消费事件；点空白或物件时绝不拦截转瓶与点击
			if collect_bubbles_along_segment(touch.position, touch.position) > 0:
				_active_finger = touch.index
				_swiping_bubbles = true
				_prev_pos = touch.position
				if _trail_overlay != null:
					_trail_overlay.add_point(touch.position)
				get_viewport().set_input_as_handled()
		elif touch.index == _active_finger:
			_active_finger = -1
			_swiping_bubbles = false
		return

	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if not _swiping_bubbles or drag.index != _active_finger:
			return
		if _trail_overlay != null:
			_trail_overlay.add_point(drag.position)
		collect_bubbles_along_segment(_prev_pos, drag.position)
		_prev_pos = drag.position
		get_viewport().set_input_as_handled()
		return

	# PC 鼠标点击/滑动收取（避免与触摸模拟重复触发）
	if not DisplayServer.is_touchscreen_available():
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					if not _can_accept_pointer_input(mb.position):
						return
					if collect_bubbles_along_segment(mb.position, mb.position) > 0:
						_mouse_swiping = true
						_prev_pos = mb.position
						if _trail_overlay != null:
							_trail_overlay.add_point(mb.position)
						get_viewport().set_input_as_handled()
				else:
					_mouse_swiping = false
		elif event is InputEventMouseMotion and _mouse_swiping:
			var mm := event as InputEventMouseMotion
			if _trail_overlay != null:
				_trail_overlay.add_point(mm.position)
			collect_bubbles_along_segment(_prev_pos, mm.position)
			_prev_pos = mm.position
			get_viewport().set_input_as_handled()


## 一指滑屏：收取线段 from -> to 路径上（距离 <= HIT_RADIUS）的所有可见露珠，返回收取数量
func collect_bubbles_along_segment(from: Vector2, to: Vector2) -> int:
	var collected: int = 0
	var i: int = _bubbles.size() - 1
	while i >= 0:
		var b: Dictionary = _bubbles[i]
		if bool(b.get("hidden_by_layer", false)):
			i -= 1
			continue
		var pos: Vector2 = b["pos"] as Vector2
		var hit_r: float = maxf(HIT_RADIUS, float(b.get("size_px", BASE_BUBBLE_SIZE)) * 0.65 + 14.0)
		if _distance_point_to_segment(pos, from, to) <= hit_r:
			_collect_index(i, false)
			collected += 1
		i -= 1
	return collected


func collect_at_point(point: Vector2) -> int:
	return collect_bubbles_along_segment(point, point)


## 自动收集以 center 为圆心、radius 半径内的露珠（供背果小刺猬光环调用）
func collect_bubbles_near(center: Vector2, radius: float = 165.0) -> int:
	var collected: int = 0
	var i: int = _bubbles.size() - 1
	while i >= 0:
		var b: Dictionary = _bubbles[i]
		if bool(b.get("hidden_by_layer", false)):
			i -= 1
			continue
		var pos: Vector2 = b["pos"] as Vector2
		if pos.distance_to(center) <= radius:
			_collect_index(i, false)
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


func _get_hud_dew_target() -> Vector2:
	if _compact_widget_mode and _hud_dew_target_override.is_valid():
		var override_v: Variant = _hud_dew_target_override.call()
		if override_v is Vector2:
			return override_v as Vector2
	if _top_bar_ui != null and is_instance_valid(_top_bar_ui):
		return _top_bar_ui.get_dew_pill_center()
	var vp: Vector2 = _get_viewport_size()
	return Vector2(vp.x - 160.0, 44.0)


func _collect_index(idx: int, auto_absorb: bool = false) -> void:
	if idx < 0 or idx >= _bubbles.size():
		return
	var b: Dictionary = _bubbles[idx]
	_bubbles.remove_at(idx)
	var pos: Vector2 = b["pos"] as Vector2
	var amount: int = int(b.get("amount", 0))
	var golden: bool = bool(b.get("golden", false))
	var hidden: bool = bool(b.get("hidden_by_layer", false))

	# 仅手动/刺猬主动收集触发晨露暴击；静置柔和自动入账按 100% 基础露珠安静入账
	var is_crit: bool = false
	if not auto_absorb:
		var crit_chance: float = _get_global_crit_chance()
		if crit_chance > 0.0 and _rng.randf() < crit_chance:
			is_crit = true
			amount *= 2

		# 连击五声音阶：1.45 秒内连续收取，音高逐级上升
		var now_sec: float = float(Time.get_ticks_msec()) * 0.001
		if now_sec - _last_collect_time <= CHAIN_WINDOW_SEC:
			_chain_count += 1
		else:
			_chain_count = 0
		_last_collect_time = now_sec
		var note_index: int = clampi(_chain_count, 0, _tones.size() - 1)
		_last_note_index = note_index
		_play_note(note_index)

		if feedback_manager != null:
			feedback_manager.trigger_haptic(8 if not is_crit else 16)

	if economy_manager != null:
		economy_manager.add_dew(amount)

	var node: Variant = b.get("node")
	if node is Node and is_instance_valid(node):
		(node as Node).queue_free()

	if visible and not hidden:
		var highlight: bool = is_crit or golden
		if not auto_absorb:
			_spawn_splash_fx(pos, highlight, false)
			_spawn_collect_pop(pos, amount, is_crit, golden)
		else:
			_spawn_splash_fx(pos, golden, true)
		_spawn_fly_to_hud(pos, amount, highlight, auto_absorb)

	if auto_absorb:
		bubble_auto_absorbed.emit(pos, amount)
	else:
		bubble_collected.emit(pos, amount, _chain_count, is_crit)


func _play_note(note_index: int) -> void:
	if AudioCompatGuard.safe_mode or _players.is_empty() or _tones.is_empty():
		return
	var player: AudioStreamPlayer = _players[_player_cursor]
	_player_cursor = (_player_cursor + 1) % _players.size()
	player.stream = _tones[clampi(note_index, 0, _tones.size() - 1)]
	player.volume_db = -6.5
	player.pitch_scale = 1.0
	player.play()


func _spawn_splash_fx(pos: Vector2, is_golden: bool, merge_only: bool) -> void:
	var fx := _SplashFx.new()
	add_child(fx)
	fx.setup(pos, is_golden, merge_only)


func _spawn_fly_to_hud(start_pos: Vector2, amount: int, is_golden: bool, gentle: bool) -> void:
	var target_pos: Vector2 = _get_hud_dew_target()
	var orb_count: int = 1 if gentle else (3 if (is_golden or amount >= 20) else (2 if amount >= 8 else 1))
	for i: int in range(orb_count):
		var orb := _FlyingDewOrb.new()
		add_child(orb)
		var jitter := Vector2(randf_range(-10.0, 10.0), randf_range(-8.0, 8.0)) if i > 0 else Vector2.ZERO
		var dur: float = 0.62 if gentle else (0.46 + float(i) * 0.05)
		var delay_s: float = float(i) * 0.055
		var is_last: bool = (i == orb_count - 1)
		var arrive_cb := func() -> void:
			if is_last and _top_bar_ui != null and is_instance_valid(_top_bar_ui) and _top_bar_ui.has_method("flash_dew_arrival"):
				_top_bar_ui.call("flash_dew_arrival", is_golden)
		orb.launch(start_pos + jitter, target_pos, is_golden, dur, delay_s, arrive_cb)


func _spawn_collect_pop(pos: Vector2, amount: int, is_crit: bool, golden: bool) -> void:
	var lbl := Label.new()
	lbl.text = ("暴击 +%d!" % amount) if is_crit else ("+%d" % amount)
	lbl.position = pos - Vector2(64.0, 22.0)
	lbl.custom_minimum_size = Vector2(128.0, 36.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", UITheme.font_bold())
	lbl.add_theme_font_size_override("font_size", 21 if is_crit else (19 if golden else 17))
	lbl.add_theme_color_override("font_color", Color("#D9891E") if (is_crit or golden) else Color("#287A91"))
	lbl.add_theme_color_override("font_outline_color", Color("#FFFDF7"))
	lbl.add_theme_constant_override("outline_size", 5)
	add_child(lbl)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 52.0, 0.68).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.68).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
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
