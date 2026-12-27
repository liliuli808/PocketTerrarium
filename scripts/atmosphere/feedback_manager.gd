class_name FeedbackManager
extends Node

## 统一封装 Q 弹动画 (Tween)、轻量程序化治愈音效、反应粒子特效与移动端短震动 (Haptics)

@export var sfx_enabled: bool = true
@export var haptics_enabled: bool = true
@export var sfx_volume_db: float = -7.0

const SAMPLE_RATE: int = 22050
const AUDIO_POOL_SIZE: int = 6
## 震动节流：部分移动设备振动调用会阻塞主线程 10ms+，连续放置时合并为一次
const HAPTIC_MIN_INTERVAL_MSEC: int = 90

var _audio_players: Array[AudioStreamPlayer] = []
var _audio_cursor: int = 0
var _sfx_streams: Dictionary = {}
var _last_haptic_msec: int = -100000


func _ready() -> void:
	if AudioCompatGuard.safe_mode:
		# 音频安全模式：不创建播放器、不合成音效，避免触碰异常音频栈
		return
	_init_audio_pool()
	_synthesize_placeholder_sfx()


func _exit_tree() -> void:
	for p: AudioStreamPlayer in _audio_players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_sfx_streams.clear()


## 物件落位 Q 弹缩放动画（由小弹大再回弹落稳，尊重植物当前成长阶段缩放 growth_scale）
func play_place_pop(target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		return
	_kill_node_tween(target)

	var base_s: float = float(target.get_meta("growth_scale", 1.0))
	target.scale = Vector3(0.18, 0.05, 0.18) * base_s
	var tween := target.create_tween()
	target.set_meta("_feedback_tween", tween)

	tween.tween_property(target, "scale", Vector3(1.16, 0.84, 1.16) * base_s, 0.11)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(target, "scale", Vector3(0.93, 1.11, 0.93) * base_s, 0.10)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(target, "scale", Vector3.ONE * base_s, 0.13)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	play_sfx("place")
	trigger_haptic(18)


## 生态演变（transform）的柔和绽放 Q 弹动画（音效由 ReactionEngine 单独触发）
func play_transform_pop(target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		return
	_kill_node_tween(target)

	var base_s: float = float(target.get_meta("growth_scale", 1.0))
	target.scale = Vector3(0.15, 0.15, 0.15) * base_s
	var tween := target.create_tween()
	target.set_meta("_feedback_tween", tween)

	tween.tween_property(target, "scale", Vector3(1.22, 0.86, 1.22) * base_s, 0.13)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(target, "scale", Vector3(0.92, 1.14, 0.92) * base_s, 0.11)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(target, "scale", Vector3.ONE * base_s, 0.14)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	trigger_haptic(22)


## 伴生覆盖物（add_overlay）出现的轻盈弹跳动画
func play_overlay_pop(target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		return
	_kill_node_tween(target)

	target.scale = Vector3(0.08, 0.08, 0.08)
	var tween := target.create_tween()
	target.set_meta("_feedback_tween", tween)

	tween.tween_property(target, "scale", Vector3(1.18, 1.18, 1.18), 0.14)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(target, "scale", Vector3.ONE, 0.12)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	trigger_haptic(18)


## 轻点已放置物件的 Q 弹互动抖动（基于当前成长缩放 growth_scale）
func play_tap_bounce(target: Node3D, play_sound: bool = true) -> void:
	if target == null or not is_instance_valid(target):
		return
	_kill_node_tween(target)

	var base_s: float = float(target.get_meta("growth_scale", 1.0))
	target.scale = Vector3.ONE * base_s
	var tween := target.create_tween()
	target.set_meta("_feedback_tween", tween)

	tween.tween_property(target, "scale", Vector3(1.15, 0.82, 1.15) * base_s, 0.08)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(target, "scale", Vector3(0.94, 1.09, 0.94) * base_s, 0.09)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(target, "scale", Vector3.ONE * base_s, 0.11)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if play_sound:
		play_sfx("tap")
		trigger_haptic(12)


## 播放生态化学反应对应的轻量 3D 粒子特效（低面数几何体 + Tween，移动端零压力）
func play_reaction_vfx(world_pos: Vector3, vfx_type: String, parent_node: Node3D) -> void:
	if parent_node == null or not is_instance_valid(parent_node):
		return

	var vfx_root := Node3D.new()
	vfx_root.name = "Vfx_%s" % vfx_type
	parent_node.add_child(vfx_root)
	vfx_root.global_position = world_pos + Vector3(0.0, 0.22, 0.0)

	var max_duration: float = 0.0
	match vfx_type:
		"petal_burst":
			max_duration = _spawn_burst_particles(vfx_root, 10, Color("#FFE066"), Color("#A9DF8A"), 0.065, 0.85, 0.72, 0.65, false)
		"glow_spores":
			max_duration = _spawn_rising_particles(vfx_root, 9, Color("#72DDF7"), Color("#BDF4FF"), 0.055, 0.55, 1.15, 0.90, true)
		"water_ripple":
			var d1: float = _spawn_expanding_ring(vfx_root, Color("#9FE3EC"), 0.24, 0.92, 0.58)
			var d2: float = _spawn_burst_particles(vfx_root, 6, Color("#B8F0F7"), Color("#FFFFFF"), 0.048, 0.55, 0.55, 0.48, false)
			max_duration = maxf(d1, d2)
		"gold_sparkles":
			max_duration = _spawn_rising_particles(vfx_root, 11, Color("#FFE66D"), Color("#FFF7B2"), 0.048, 0.65, 1.25, 0.92, true)
		"heart_puff":
			max_duration = _spawn_rising_particles(vfx_root, 7, Color("#F6A6A6"), Color("#FFD1BA"), 0.072, 0.48, 1.05, 0.85, false)
		"leaf_flutter":
			max_duration = _spawn_burst_particles(vfx_root, 9, Color("#7AB887"), Color("#CFE59A"), 0.065, 0.82, 0.90, 0.72, false)
		"soft_steam":
			max_duration = _spawn_rising_particles(vfx_root, 7, Color(1.0, 1.0, 1.0, 0.68), Color(0.92, 0.96, 1.0, 0.55), 0.11, 0.42, 1.20, 1.05, false)
		"sakura_steam":
			var ds1: float = _spawn_rising_particles(vfx_root, 6, Color(1.0, 0.96, 0.98, 0.72), Color("#FFC8D8"), 0.09, 0.50, 1.15, 0.95, false)
			var ds2: float = _spawn_burst_particles(vfx_root, 8, Color("#FFB5C2"), Color("#FFE0E8"), 0.06, 0.80, 0.85, 0.75, false)
			max_duration = maxf(ds1, ds2)
		"pink_petal_swirl":
			max_duration = _spawn_burst_particles(vfx_root, 12, Color("#F2B5D4"), Color("#FFF0F6"), 0.065, 0.88, 0.95, 0.80, false)
		"starlight_burst":
			var dst1: float = _spawn_rising_particles(vfx_root, 12, Color("#E5B8FF"), Color("#FFF7B2"), 0.055, 0.72, 1.35, 0.95, true)
			var dst2: float = _spawn_expanding_ring(vfx_root, Color("#D8B8FF"), 0.22, 1.02, 0.62)
			max_duration = maxf(dst1, dst2)
		"ripple_expand":
			max_duration = _spawn_expanding_ring(vfx_root, Color("#8CE4F5"), 0.28, 1.35, 0.72)
		"leaf_magic_swirl":
			var dl1: float = _spawn_burst_particles(vfx_root, 12, Color("#7BC47F"), Color("#FFE680"), 0.068, 0.95, 1.05, 0.82, false)
			var dl2: float = _spawn_rising_particles(vfx_root, 8, Color("#FFF3A8"), Color("#B8F2C0"), 0.05, 0.60, 1.25, 0.88, true)
			max_duration = maxf(dl1, dl2)
		"earth_sparkle":
			max_duration = _spawn_rising_particles(vfx_root, 10, Color("#D78CE8"), Color("#FFE09C"), 0.055, 0.55, 1.05, 0.85, true)
		"star_feathers":
			max_duration = _spawn_rising_particles(vfx_root, 10, Color("#A8EEFF"), Color("#FFF8D6"), 0.06, 0.68, 1.20, 0.90, true)
		_:
			max_duration = _spawn_burst_particles(vfx_root, 8, Color("#FFE66D"), Color("#FFFFFF"), 0.06, 0.75, 0.70, 0.60, false)

	var cleanup := vfx_root.create_tween()
	cleanup.tween_interval(max_duration + 0.15)
	cleanup.tween_callback(vfx_root.queue_free)


## 小动物与附近物件自主互动的极轻柔微特效（3~4 颗迷你柔和粒子、零音效、零震动，移动端几乎零开销）
func play_ambient_interact_vfx(world_pos: Vector3, vfx_type: String, parent_node: Node3D) -> void:
	if parent_node == null or not is_instance_valid(parent_node) or vfx_type.is_empty():
		return

	var vfx_root := Node3D.new()
	vfx_root.name = "AmbientVfx_%s" % vfx_type
	parent_node.add_child(vfx_root)
	vfx_root.global_position = world_pos + Vector3(0.0, 0.24, 0.0)

	var max_duration: float = 0.7
	match vfx_type:
		"warm_sparks":
			max_duration = _spawn_rising_particles(vfx_root, 4, Color("#FFE082"), Color("#FFA94D"), 0.036, 0.30, 0.78, 0.80, true)
		"water_sip":
			var d1: float = _spawn_expanding_ring(vfx_root, Color("#9FE3EC"), 0.14, 0.54, 0.52)
			var d2: float = _spawn_burst_particles(vfx_root, 3, Color("#B8F0F7"), Color("#FFFFFF"), 0.032, 0.32, 0.36, 0.44, false)
			max_duration = maxf(d1, d2)
		"steam_puff":
			max_duration = _spawn_rising_particles(vfx_root, 3, Color(1.0, 1.0, 1.0, 0.62), Color(0.92, 0.96, 1.0, 0.48), 0.075, 0.26, 0.85, 0.92, false)
		"flower_petals":
			max_duration = _spawn_burst_particles(vfx_root, 4, Color("#FFB8CE"), Color("#FFF0F5"), 0.044, 0.52, 0.58, 0.68, false)
		"star_pollen":
			max_duration = _spawn_rising_particles(vfx_root, 4, Color("#E5B8FF"), Color("#FFF7B2"), 0.038, 0.36, 0.88, 0.84, true)
		"leaf_rustle":
			max_duration = _spawn_burst_particles(vfx_root, 4, Color("#84C17E"), Color("#DCE89A"), 0.044, 0.55, 0.62, 0.68, false)
		"mushroom_spores":
			max_duration = _spawn_rising_particles(vfx_root, 4, Color("#72DDF7"), Color("#BDF4FF"), 0.038, 0.34, 0.85, 0.82, true)
		"friend_heart":
			max_duration = _spawn_rising_particles(vfx_root, 3, Color("#F6A6A6"), Color("#FFD1BA"), 0.056, 0.26, 0.82, 0.82, false)
		"crystal_glint":
			max_duration = _spawn_rising_particles(vfx_root, 4, Color("#D78CE8"), Color("#FFE09C"), 0.038, 0.34, 0.82, 0.82, true)
		"cloud_feathers":
			max_duration = _spawn_rising_particles(vfx_root, 4, Color("#A8EEFF"), Color("#FFF8D6"), 0.042, 0.38, 0.86, 0.82, true)
		_:
			max_duration = _spawn_rising_particles(vfx_root, 3, Color("#FFE66D"), Color("#FFF7B2"), 0.036, 0.32, 0.72, 0.72, true)

	var cleanup := vfx_root.create_tween()
	cleanup.tween_interval(max_duration + 0.12)
	cleanup.tween_callback(vfx_root.queue_free)


## 清空或替换旧物件的缩弹退场动画（结束后自动释放旧节点）
func play_remove_pop(target: Node3D, play_sound: bool = true) -> void:
	if target == null or not is_instance_valid(target):
		return
	_kill_node_tween(target)

	var tween := target.create_tween()
	target.set_meta("_feedback_tween", tween)

	tween.tween_property(target, "scale", Vector3(1.10, 0.88, 1.10), 0.05)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(target, "scale", Vector3(0.01, 0.01, 0.01), 0.11)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(target.queue_free)

	if play_sound:
		play_sfx("clear")
		trigger_haptic(14)


func play_ui_click() -> void:
	play_sfx("ui_click")
	trigger_haptic(8)


func play_sfx(sfx_name: String) -> void:
	if AudioCompatGuard.safe_mode or not sfx_enabled or _audio_players.is_empty():
		return
	if not _sfx_streams.has(sfx_name):
		return

	var player: AudioStreamPlayer = _audio_players[_audio_cursor]
	_audio_cursor = (_audio_cursor + 1) % _audio_players.size()
	player.stream = _sfx_streams[sfx_name] as AudioStream
	player.volume_db = sfx_volume_db
	player.pitch_scale = randf_range(0.96, 1.05)
	player.play()


func trigger_haptic(duration_ms: int = 16) -> void:
	if AudioCompatGuard.safe_mode or not haptics_enabled:
		return
	if not OS.has_feature("mobile"):
		return
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_haptic_msec < HAPTIC_MIN_INTERVAL_MSEC:
		return
	_last_haptic_msec = now_msec
	Input.vibrate_handheld(duration_ms)


func _kill_node_tween(node: Node) -> void:
	if node.has_meta("_feedback_tween"):
		var prev: Variant = node.get_meta("_feedback_tween")
		if prev is Tween and (prev as Tween).is_valid():
			(prev as Tween).kill()


func _init_audio_pool() -> void:
	for i: int in range(AUDIO_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer_%d" % i
		add_child(player)
		_audio_players.append(player)


## 阶段 1 轻量程序化音频：零外部依赖即可提供清脆木琴/生态反应治愈音效
func _synthesize_placeholder_sfx() -> void:
	_sfx_streams["place"] = _generate_tone_wav(330.0, 560.0, 0.12, 0.36, 12.0)
	_sfx_streams["tap"] = _generate_tone_wav(480.0, 620.0, 0.085, 0.28, 16.0)
	_sfx_streams["clear"] = _generate_tone_wav(420.0, 210.0, 0.11, 0.28, 13.0)
	_sfx_streams["ui_click"] = _generate_tone_wav(680.0, 760.0, 0.045, 0.18, 28.0)
	_sfx_streams["codex_unlock"] = _generate_chord_wav([523.25, 659.25, 783.99, 1046.5], 0.075, 0.26, 0.28, 7.5)

	# reactions.json 对应的 7 个生态反应专属音效
	_sfx_streams["chime_soft"] = _generate_chord_wav([587.33, 880.0, 1174.66], 0.065, 0.24, 0.26, 8.0)
	_sfx_streams["bubble_pop"] = _generate_tone_wav(290.0, 780.0, 0.13, 0.34, 14.0)
	_sfx_streams["frog_cute"] = _generate_double_chirp_wav(240.0, 390.0, 0.09, 0.06, 0.30)
	_sfx_streams["bell_twinkle"] = _generate_chord_wav([880.0, 1174.66, 1396.91, 1760.0], 0.055, 0.20, 0.22, 9.5)
	_sfx_streams["cat_purr"] = _generate_double_chirp_wav(420.0, 660.0, 0.11, 0.04, 0.24)
	_sfx_streams["bird_chirp"] = _generate_double_chirp_wav(1150.0, 1720.0, 0.07, 0.055, 0.22)
	_sfx_streams["water_simmer"] = _generate_chord_wav([392.0, 523.25, 659.25], 0.09, 0.28, 0.24, 6.5)
	_sfx_streams["water_splash_soft"] = _generate_tone_wav(320.0, 690.0, 0.14, 0.30, 11.0)
	_sfx_streams["harp_sparkle"] = _generate_chord_wav([523.25, 659.25, 783.99, 987.77, 1318.5], 0.05, 0.24, 0.24, 7.5)
	_sfx_streams["chime_magic"] = _generate_chord_wav([659.25, 880.0, 1174.66, 1567.98], 0.06, 0.30, 0.25, 6.5)
	_sfx_streams["water_chime"] = _generate_chord_wav([440.0, 587.33, 880.0], 0.075, 0.30, 0.26, 7.0)
	_sfx_streams["wood_bell"] = _generate_chord_wav([392.0, 493.88, 783.99], 0.07, 0.28, 0.27, 7.5)
	_sfx_streams["mole_squeak"] = _generate_double_chirp_wav(520.0, 860.0, 0.065, 0.04, 0.24)
	_sfx_streams["owl_hoot_soft"] = _generate_double_chirp_wav(440.0, 350.0, 0.13, 0.07, 0.25)


func _generate_chord_wav(
	freqs: Array,
	step_sec: float,
	note_dur_sec: float,
	amplitude: float,
	decay_rate: float
) -> AudioStreamWAV:
	var total_sec: float = step_sec * float(maxi(0, freqs.size() - 1)) + note_dur_sec
	var sample_count: int = maxi(1, int(float(SAMPLE_RATE) * total_sec))
	var accum := PackedFloat32Array()
	accum.resize(sample_count)

	for n_idx: int in range(freqs.size()):
		var freq: float = float(freqs[n_idx])
		var start_sample: int = int(float(n_idx) * step_sec * float(SAMPLE_RATE))
		var note_samples: int = int(note_dur_sec * float(SAMPLE_RATE))
		for i: int in range(note_samples):
			var idx: int = start_sample + i
			if idx >= sample_count:
				break
			var t: float = float(i) / float(SAMPLE_RATE)
			var attack: float = minf(1.0, t / 0.006)
			var env: float = attack * exp(-decay_rate * t)
			var val: float = (sin(TAU * freq * t) * 0.75 + sin(TAU * freq * 2.0 * t) * 0.25) * env * amplitude
			accum[idx] += val

	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	for i: int in range(sample_count):
		var pcm: int = clampi(int(clampf(accum[i], -0.95, 0.95) * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _generate_double_chirp_wav(
	start_freq: float,
	end_freq: float,
	chirp_dur: float,
	gap_dur: float,
	amplitude: float
) -> AudioStreamWAV:
	var total_sec: float = chirp_dur * 2.0 + gap_dur
	var sample_count: int = maxi(1, int(float(SAMPLE_RATE) * total_sec))
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)

	var chirp_samples: int = int(chirp_dur * float(SAMPLE_RATE))
	var second_start: int = int((chirp_dur + gap_dur) * float(SAMPLE_RATE))
	var phase: float = 0.0

	for i: int in range(sample_count):
		var local_i: int = -1
		var pitch_mul: float = 1.0
		if i < chirp_samples:
			local_i = i
		elif i >= second_start and i < second_start + chirp_samples:
			local_i = i - second_start
			pitch_mul = 1.12

		var pcm: int = 0
		if local_i >= 0:
			var t: float = float(local_i) / float(SAMPLE_RATE)
			var progress: float = float(local_i) / float(maxi(1, chirp_samples))
			var freq: float = lerpf(start_freq, end_freq, sin(progress * PI)) * pitch_mul
			phase += TAU * freq / float(SAMPLE_RATE)
			var env: float = sin(progress * PI) * exp(-5.0 * t)
			var wave: float = (sin(phase) * 0.8 + sin(phase * 2.0) * 0.2) * env * amplitude
			pcm = clampi(int(wave * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _spawn_burst_particles(
	parent_node: Node3D,
	count: int,
	color_a: Color,
	color_b: Color,
	radius: float,
	spread: float,
	height: float,
	duration: float,
	emissive: bool
) -> float:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 5

	for i: int in range(count):
		var inst := MeshInstance3D.new()
		inst.mesh = mesh
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var c: Color = color_a.lerp(color_b, randf())
		inst.material_override = _make_vfx_mat(c, emissive)
		parent_node.add_child(inst)

		var angle: float = (TAU / float(count)) * float(i) + randf_range(-0.25, 0.25)
		var dist: float = randf_range(spread * 0.55, spread)
		var peak := Vector3(cos(angle) * dist * 0.65, randf_range(height * 0.65, height), sin(angle) * dist * 0.65)
		var end_pos := Vector3(cos(angle) * dist, randf_range(0.05, 0.22), sin(angle) * dist)

		inst.scale = Vector3(0.3, 0.3, 0.3)
		var tw := inst.create_tween()
		# 阶段 1：弹起并放大
		tw.tween_property(inst, "position", peak, duration * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(inst, "scale", Vector3.ONE, duration * 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		# 阶段 2：下落并缩小
		tw.tween_property(inst, "position", end_pos, duration * 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(inst, "scale", Vector3(0.01, 0.01, 0.01), duration * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	return duration


func _spawn_rising_particles(
	parent_node: Node3D,
	count: int,
	color_a: Color,
	color_b: Color,
	radius: float,
	spread: float,
	rise_height: float,
	duration: float,
	emissive: bool
) -> float:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 5

	var max_total: float = 0.0
	for i: int in range(count):
		var inst := MeshInstance3D.new()
		inst.mesh = mesh
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var c: Color = color_a.lerp(color_b, randf())
		inst.material_override = _make_vfx_mat(c, emissive)
		parent_node.add_child(inst)

		var angle: float = randf() * TAU
		var r: float = randf_range(0.08, spread)
		var start_pos := Vector3(cos(angle) * r, randf_range(0.0, 0.25), sin(angle) * r)
		var end_pos := start_pos + Vector3(randf_range(-0.18, 0.18), randf_range(rise_height * 0.65, rise_height), randf_range(-0.18, 0.18))
		inst.position = start_pos
		inst.scale = Vector3(0.15, 0.15, 0.15)

		var delay: float = float(i) * 0.035
		var tail_dur: float = duration * 0.28
		max_total = maxf(max_total, delay + duration + tail_dur)

		var tw := inst.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(inst, "scale", Vector3.ONE, duration * 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(inst, "position", end_pos, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(inst, "scale", Vector3(0.01, 0.01, 0.01), tail_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	return max_total


func _spawn_expanding_ring(
	parent_node: Node3D,
	color: Color,
	start_scale: float,
	end_scale: float,
	duration: float
) -> float:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.72
	ring.outer_radius = 0.84
	ring.rings = 18
	ring.ring_segments = 6

	var inst := MeshInstance3D.new()
	inst.mesh = ring
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _make_vfx_mat(Color(color.r, color.g, color.b, 0.82), false)
	inst.material_override = mat
	inst.scale = Vector3(start_scale, 0.25, start_scale)
	parent_node.add_child(inst)

	var tw := inst.create_tween()
	tw.tween_property(inst, "scale", Vector3(end_scale, 0.15, end_scale), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	return duration


func _make_vfx_mat(color: Color, emissive: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emissive:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.6
	return mat


func _generate_tone_wav(
	start_freq: float,
	end_freq: float,
	duration_sec: float,
	amplitude: float,
	decay_rate: float
) -> AudioStreamWAV:
	var sample_count: int = maxi(1, int(float(SAMPLE_RATE) * duration_sec))
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)

	var phase: float = 0.0
	for i: int in range(sample_count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var progress: float = float(i) / float(sample_count)
		var freq: float = lerpf(start_freq, end_freq, progress)
		phase += TAU * freq / float(SAMPLE_RATE)

		# 极短淡入防爆音 + 自然指数衰减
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
