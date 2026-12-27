class_name AudioCompatGuard
extends Node

## 音频兼容守卫（移动端）
## 部分 Android 机型 / ROM 的音频 HAL 异常时，OpenSL ES 输出流一启动就会让系统音频服务陷入
## "崩溃 -> 重启 -> 再崩溃" 循环，表现为游戏卡死、震动/音效阻塞主线程。
## 两层防护：
##   1. 启动时直接检查 /proc/asound/cards：无可用声卡（硬件/ROM 音频路由损坏）→ 立即进入安全模式；
##      Android 端 GodotApp.getCommandLine() 也会做同样检查并注入 "-audio-driver Dummy"（冷启动即生效，0 崩溃）。
##   2. 运行期监测：若音频混音停摆（其他类型的坏音频驱动），写入 user://audio_safe_mode.flag 并即时关闭
##      音效/震动；下次启动 GodotApp 读取 flag 同样使用 Dummy 驱动。
## 安全模式下关闭所有音效 / 环境音 / 震动，游戏其余功能完全正常。

const SAFE_FLAG_PATH: String = "user://audio_safe_mode.flag"
const SAFE_DRIVER_ARG: String = "--audio-driver=Dummy"
const SAMPLE_INTERVAL_SEC: float = 0.25
const STARTUP_GRACE_SEC: float = 0.75
const STALL_THRESHOLD_SEC: float = 1.25
const STALL_SAMPLES_REQUIRED: int = 3

## 全局安全模式标记（静态，测试脚本/无 autoload 场景下默认为 false）
static var safe_mode: bool = false

var _monitor_enabled: bool = false
var _restart_requested: bool = false
var _elapsed: float = 0.0
var _sample_timer: float = 0.0
var _stall_samples: int = 0
var _debug_log_count: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.has_feature("mobile"):
		safe_mode = false
		return

	if _has_no_sound_card():
		safe_mode = true
		print("[AudioCompat] No usable sound card detected (/proc/asound/cards) -> safe mode, sfx/ambient/haptics disabled.")
		return

	var has_safe_arg: bool = _cmdline_requests_dummy_driver()
	if has_safe_arg or FileAccess.file_exists(SAFE_FLAG_PATH):
		safe_mode = true
		# 启动参数已生效但 flag 缺失（如手动 --audio-driver=Dummy 启动）时补写 flag
		if not FileAccess.file_exists(SAFE_FLAG_PATH):
			_write_safe_flag()
		print("[AudioCompat] Safe mode active: audio driver = Dummy, sfx/ambient/haptics disabled.")
		return

	safe_mode = false
	_monitor_enabled = true
	print("[AudioCompat] Audio watchdog started (waiting for healthy mix).")


func _process(delta: float) -> void:
	if not _monitor_enabled or _restart_requested:
		return
	_elapsed += delta
	_sample_timer += delta
	if _sample_timer < SAMPLE_INTERVAL_SEC:
		return
	_sample_timer = 0.0

	var since_mix: float = AudioServer.get_time_since_last_mix()
	var next_mix: float = AudioServer.get_time_to_next_mix()
	if _debug_log_count < 12:
		_debug_log_count += 1
		print("[AudioCompat] audio probe: since_mix=%.3f next_mix=%.3f" % [since_mix, next_mix])

	if _elapsed < STARTUP_GRACE_SEC:
		return

	if since_mix > STALL_THRESHOLD_SEC or since_mix < 0.0:
		_stall_samples += 1
	else:
		_stall_samples = 0

	if _stall_samples >= STALL_SAMPLES_REQUIRED:
		_enter_safe_mode()


func _enter_safe_mode() -> void:
	# 不在此刻重启引擎（Android 4.3 进程内重启会丢失输入/表面）；写入 flag 让下次冷启动
	# 由 GodotApp 自动改用 Dummy 驱动，本次会话立即静音并停用震动。
	_restart_requested = true
	_monitor_enabled = false
	safe_mode = true
	_write_safe_flag()
	print("[AudioCompat] Audio mix stalled for %.2fs -> safe mode enabled (takes effect for audio next launch)." % AudioServer.get_time_since_last_mix())
	_stop_all_audio_players()


func _stop_all_audio_players() -> void:
	if not is_inside_tree():
		return
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is AudioStreamPlayer:
			(n as AudioStreamPlayer).stop()
		for c: Node in n.get_children():
			stack.append(c)


func _has_no_sound_card() -> bool:
	if not OS.has_feature("android"):
		return false
	var f := FileAccess.open("/proc/asound/cards", FileAccess.READ)
	if f == null:
		return false
	var has_entry: bool = false
	while not f.eof_reached():
		var line: String = f.get_line()
		if line.strip_edges().is_empty():
			continue
		if line.contains("no soundcards"):
			f.close()
			return true
		if line.contains("]: "):
			has_entry = true
	f.close()
	return not has_entry


func _cmdline_requests_dummy_driver() -> bool:
	for args: PackedStringArray in [OS.get_cmdline_args(), OS.get_cmdline_user_args()]:
		for i: int in range(args.size()):
			var arg: String = args[i]
			if arg == SAFE_DRIVER_ARG or (arg.begins_with("--audio-driver=") and arg.to_lower().contains("dummy")):
				return true
			if arg == "--audio-driver" and i + 1 < args.size() and args[i + 1].to_lower() == "dummy":
				return true
	return false


func _write_safe_flag() -> void:
	var f := FileAccess.open(SAFE_FLAG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string("1")
		f.close()
