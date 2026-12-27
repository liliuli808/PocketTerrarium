class_name RunSettlementManager
extends Node

## v3.0 零惩罚“封瓶珍藏仪式”与结算管理器
## - 主动封瓶或手牌归零时触发木塞动画 -> 结算本局活力评分与丰厚露珠 -> 存入窗台博古架

signal bottle_sealed(summary: Dictionary)

@export var grid_manager: GridManager
@export var terrarium_jar: TerrariumJar
@export var vitality_manager: VitalityManager
@export var reaction_engine: ReactionEngine
@export var economy_manager: EconomyManager
@export var shelf_manager: ShelfManager
@export var cluster_merge_system: ClusterMergeSystem
@export var feedback_manager: FeedbackManager


func seal_current_bottle(custom_title: String = "") -> Dictionary:
	if terrarium_jar != null:
		terrarium_jar.play_cork_seal_animation()
	if feedback_manager != null:
		feedback_manager.play_sfx("codex_unlock")
		feedback_manager.trigger_haptic(35)

	var vitality: int = vitality_manager.current_vitality if vitality_manager != null else 0
	var level: int = vitality_manager.current_level if vitality_manager != null else 1
	var wonders: int = cluster_merge_system.get_cluster_count() if cluster_merge_system != null else 0
	var codex_cnt: int = reaction_engine.get_unlocked_count() if reaction_engine != null else 0
	var dew_reward: int = maxi(40, vitality / 2 + wonders * 35 + codex_cnt * 10)

	if economy_manager != null:
		economy_manager.add_dew(dew_reward)

	var title_str: String = custom_title
	if title_str.is_empty():
		title_str = "Lv.%d 生态珍藏瓶" % level

	var snapshot: Dictionary = {
		"title": title_str,
		"bottle_id": grid_manager.current_bottle_id if grid_manager != null else "grand_jar",
		"unlocked_radius": grid_manager.unlocked_radius if grid_manager != null else 2,
		"unlocked_layers": grid_manager.unlocked_layers.duplicate() if grid_manager != null else [0],
		"vitality": vitality,
		"level": level,
		"wonders_count": wonders,
		"codex_count": codex_cnt,
		"reward_dew": dew_reward,
		"cells": grid_manager.export_grid_state() if grid_manager != null else [],
	}

	var slot_idx: int = -1
	if shelf_manager != null:
		slot_idx = shelf_manager.save_bottle_to_shelf(snapshot)

	var summary: Dictionary = {
		"title": title_str,
		"level": level,
		"vitality": vitality,
		"wonders_count": wonders,
		"codex_count": codex_cnt,
		"reward_dew": dew_reward,
		"shelf_slot": slot_idx,
	}
	bottle_sealed.emit(summary)
	return summary
