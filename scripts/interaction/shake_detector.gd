class_name ShakeDetector
extends Node

## 手机加速度计摇一摇检测器（高通滤波分离重力 + 2.0 秒冷却防误触）
## 桌面端调试时亦支持按 Space 键模拟摇一摇

signal shake_detected(intensity: float)

const COOLDOWN_SEC: float = 2.0

@export var enabled: bool = true
@export var shake_threshold: float = 13.5
@export var gravity_filter_alpha: float = 0.85
@export var allow_keyboard_test: bool = true

var _gravity_estimate: Vector3 = Vector3(0.0, -9.8, 0.0)
var _has_accel_sample: bool = false
var _cooldown_remaining: float = 0.0


func _process(delta: float) -> void:
	if _cooldown_remaining > 0.0:
		_cooldown_remaining = maxf(0.0, _cooldown_remaining - delta)

	if not enabled:
		return

	var raw_accel: Vector3 = Input.get_accelerometer()
	if raw_accel.length_squared() > 0.0001:
		process_accelerometer_sample(raw_accel)


func _unhandled_input(event: InputEvent) -> void:
	if not enabled or not allow_keyboard_test:
		return
	if event is InputEventKey:
		var key_ev := event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.keycode == KEY_SPACE:
			trigger_manual_shake(shake_threshold * 1.25)


## 处理单帧加速度计采样（公开方法便于真机与单元测试共用）
func process_accelerometer_sample(raw_accel: Vector3) -> bool:
	if not _has_accel_sample:
		_gravity_estimate = raw_accel
		_has_accel_sample = true
		return false

	# 一阶低通滤波估算重力分量，线性加速度 = 原始值 - 重力估算
	_gravity_estimate = _gravity_estimate * gravity_filter_alpha + raw_accel * (1.0 - gravity_filter_alpha)
	var linear_accel: Vector3 = raw_accel - _gravity_estimate
	var intensity: float = linear_accel.length()

	if intensity >= shake_threshold and _cooldown_remaining <= 0.0:
		_cooldown_remaining = COOLDOWN_SEC
		print("[ShakeDetector] Shake detected! intensity=%.2f" % intensity)
		shake_detected.emit(intensity)
		return true

	return false


## 手动触发（遵循 2.0 秒冷却防误触）
func trigger_manual_shake(intensity: float = 16.0) -> bool:
	if not enabled or _cooldown_remaining > 0.0:
		return false
	_cooldown_remaining = COOLDOWN_SEC
	print("[ShakeDetector] Manual shake triggered! intensity=%.2f" % intensity)
	shake_detected.emit(intensity)
	return true


func is_on_cooldown() -> bool:
	return _cooldown_remaining > 0.0


func get_cooldown_remaining() -> float:
	return _cooldown_remaining


func reset_cooldown() -> void:
	_cooldown_remaining = 0.0
	_has_accel_sample = false
