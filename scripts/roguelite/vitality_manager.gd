class_name VitalityManager
extends Node

## v3.0 生态活力条与里程碑解锁系统
## - 升级阈值曲线严格遵循 docs/v3/02_TECH_SPEC_v3_扩容与肉鸽架构.md

signal vitality_changed(current_vitality: int, level: int, level_start: int, next_threshold: int)
signal leveled_up(new_level: int, milestone: Dictionary)

const LEVEL_THRESHOLDS: Array[int] = [0, 60, 140, 250, 390, 560, 760]
const POST_CAP_STEP: int = 220

const MILESTONES: Dictionary = {
	2: {"action": "expand_radius", "value": 3, "toast": "薄雾散去！生态瓶扩大至 37 格"},
	3: {"action": "unlock_layer", "value": -1, "toast": "发现地下秘境！解锁【地下剖面层】"},
	4: {"action": "expand_radius", "value": 4, "toast": "瓶中世界升级！扩大至 61 格巨型生态球"},
	5: {"action": "unlock_layer", "value": 1, "toast": "云端开启！解锁【云端树冠层】"},
}

var current_vitality: int = 0
var current_level: int = 1


func reset_run() -> void:
	current_vitality = 0
	current_level = 1
	_emit_changed()


func get_threshold_for_level(lvl: int) -> int:
	if lvl <= 1:
		return 0
	var idx: int = lvl - 1
	if idx < LEVEL_THRESHOLDS.size():
		return LEVEL_THRESHOLDS[idx]
	var extra: int = idx - (LEVEL_THRESHOLDS.size() - 1)
	return LEVEL_THRESHOLDS[LEVEL_THRESHOLDS.size() - 1] + extra * POST_CAP_STEP


func add_vitality(amount: int) -> void:
	if amount <= 0:
		return
	current_vitality += amount
	while current_vitality >= get_threshold_for_level(current_level + 1):
		current_level += 1
		var ms: Dictionary = {}
		if MILESTONES.has(current_level):
			ms = (MILESTONES[current_level] as Dictionary).duplicate(true)
		print("[VitalityManager] Leveled up -> Lv.%d (vitality=%d)" % [current_level, current_vitality])
		leveled_up.emit(current_level, ms)
	_emit_changed()


func get_next_milestone_hint() -> String:
	for lvl: int in [2, 3, 4, 5]:
		if current_level < lvl:
			match lvl:
				2:
					return "Lv.2 扩至 37 格"
				3:
					return "Lv.3 解锁地下层"
				4:
					return "Lv.4 扩至 61 格"
				5:
					return "Lv.5 解锁云端层"
	return "Lv.%d 自由探索" % (current_level + 1)


func export_state() -> Dictionary:
	return {
		"vitality": current_vitality,
		"level": current_level,
	}


func import_state(d: Dictionary) -> void:
	current_vitality = int(d.get("vitality", 0))
	current_level = maxi(1, int(d.get("level", 1)))
	_emit_changed()


func _emit_changed() -> void:
	vitality_changed.emit(
		current_vitality,
		current_level,
		get_threshold_for_level(current_level),
		get_threshold_for_level(current_level + 1)
	)
