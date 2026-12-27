class_name ShelfManager
extends Node

## v2.0 阳光窗台“博古架”多瓶收藏管理器（最多陈列 6 个生态瓶 + 挂机露珠气泡）

signal shelf_updated(slots: Array[Dictionary])
signal dew_bubble_collected(slot_index: int, amount: int)

const MAX_SLOTS: int = 6
const MAX_PENDING_DEW_PER_BOTTLE: int = 60

var _slots: Array[Dictionary] = []


func get_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Dictionary in _slots:
		out.append(s.duplicate(true))
	return out


func get_slot_count() -> int:
	return _slots.size()


func save_bottle_to_shelf(snapshot: Dictionary) -> int:
	var entry: Dictionary = snapshot.duplicate(true)
	entry["saved_at_unix"] = int(Time.get_unix_time_from_system())
	entry["pending_dew"] = int(entry.get("pending_dew", 15))
	if not entry.has("title") or str(entry["title"]).is_empty():
		entry["title"] = "治愈生态瓶 #%d" % (_slots.size() + 1)

	if _slots.size() < MAX_SLOTS:
		_slots.append(entry)
		shelf_updated.emit(get_slots())
		return _slots.size() - 1

	# 超过 6 个槽位时替换最旧的一瓶
	_slots[0] = entry
	shelf_updated.emit(get_slots())
	return 0


## 计算每个珍藏瓶的挂机露珠气泡（按实际流逝时间温和积累，设上限防焦虑）
func refresh_passive_dew(now_unix: int = -1) -> void:
	if now_unix < 0:
		now_unix = int(Time.get_unix_time_from_system())
	for s: Dictionary in _slots:
		var saved_t: int = int(s.get("saved_at_unix", now_unix))
		var elapsed_min: int = maxi(0, (now_unix - saved_t) / 60)
		var bonus: int = mini(MAX_PENDING_DEW_PER_BOTTLE, elapsed_min * 2)
		var cur_pending: int = int(s.get("pending_dew", 0))
		if bonus > cur_pending:
			s["pending_dew"] = bonus
	shelf_updated.emit(get_slots())


func collect_slot_dew(slot_index: int) -> int:
	if slot_index < 0 or slot_index >= _slots.size():
		return 0
	var s: Dictionary = _slots[slot_index] as Dictionary
	var amount: int = int(s.get("pending_dew", 0))
	if amount <= 0:
		return 0
	s["pending_dew"] = 0
	s["saved_at_unix"] = int(Time.get_unix_time_from_system())
	dew_bubble_collected.emit(slot_index, amount)
	shelf_updated.emit(get_slots())
	return amount


func get_slot_snapshot(slot_index: int) -> Dictionary:
	if slot_index < 0 or slot_index >= _slots.size():
		return {}
	return (_slots[slot_index] as Dictionary).duplicate(true)


func export_state() -> Array[Dictionary]:
	return get_slots()


func import_state(data: Array) -> void:
	_slots.clear()
	for entry: Variant in data:
		if entry is Dictionary and _slots.size() < MAX_SLOTS:
			_slots.append((entry as Dictionary).duplicate(true))
	refresh_passive_dew()
