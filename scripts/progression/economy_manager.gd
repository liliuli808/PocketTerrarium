class_name EconomyManager
extends Node

## v2.0 微光露珠（Dew）经济、商店解锁与零食库存管理器

signal dew_changed(new_amount: int, delta: int)
signal snacks_changed(snack_id: String, new_count: int)
signal shop_item_unlocked(unlock_id: String)

var dew: int = 100
var total_fed_count: int = 0


func _ready() -> void:
	dew = BalanceConfig.get_starting_dew()
var snack_inventory: Dictionary = {
	"snack_fish": 2,
	"snack_berry": 2,
}
var unlocked_bottles: Array[String] = ["grand_jar", "lightbulb"]
var unlocked_themes: Array[String] = []
var unlocked_items: Array[String] = []

const SHOP_CATALOG: Array[Dictionary] = [
	{"id": "buy_snack_fish", "kind": "snack", "target_id": "snack_fish", "amount": 2, "cost": 25, "name": "脆脆小鱼干 ×2", "desc": "用小镊子投喂小橘猫或青蛙"},
	{"id": "buy_snack_berry", "kind": "snack", "target_id": "snack_berry", "amount": 2, "cost": 20, "name": "森林甜浆果 ×2", "desc": "香甜野果，全动物通用"},
	{"id": "unlock_teacup", "kind": "bottle", "target_id": "teacup", "amount": 1, "cost": 120, "name": "午后玻璃茶杯", "desc": "解锁 15 格宽阔茶杯瓶型"},
	{"id": "unlock_potion_flask", "kind": "bottle", "target_id": "potion_flask", "amount": 1, "cost": 200, "name": "双室药水瓶", "desc": "解锁 11 格双岛窄桥瓶型"},
	{"id": "unlock_sakura_theme", "kind": "theme", "target_id": "sakura_theme", "amount": 1, "cost": 180, "name": "京都樱花温泉包", "desc": "解锁微风樱花树与温泉水豚主题"},
]


func add_dew(amount: int) -> void:
	if amount == 0:
		return
	dew = maxi(0, dew + amount)
	dew_changed.emit(dew, amount)


func spend_dew(cost: int) -> bool:
	if dew < cost:
		return false
	dew -= cost
	dew_changed.emit(dew, -cost)
	return true


func add_snack(snack_id: String, count: int = 1) -> void:
	var cur: int = int(snack_inventory.get(snack_id, 0))
	snack_inventory[snack_id] = maxi(0, cur + count)
	snacks_changed.emit(snack_id, int(snack_inventory[snack_id]))


func consume_snack(snack_id: String) -> bool:
	var cur: int = int(snack_inventory.get(snack_id, 0))
	if cur <= 0:
		return false
	snack_inventory[snack_id] = cur - 1
	snacks_changed.emit(snack_id, cur - 1)
	return true


func get_snack_count(snack_id: String) -> int:
	return int(snack_inventory.get(snack_id, 0))


func get_total_snacks() -> int:
	var t: int = 0
	for v: Variant in snack_inventory.values():
		t += int(v)
	return t


func is_bottle_unlocked(bottle_id: String) -> bool:
	return unlocked_bottles.has(bottle_id)


func unlock_bottle(bottle_id: String) -> void:
	if not unlocked_bottles.has(bottle_id):
		unlocked_bottles.append(bottle_id)
		shop_item_unlocked.emit(bottle_id)


func unlock_theme(theme_id: String) -> void:
	if not unlocked_themes.has(theme_id):
		unlocked_themes.append(theme_id)
		shop_item_unlocked.emit(theme_id)


func unlock_special_item(item_id: String) -> void:
	if not item_id.is_empty() and not unlocked_items.has(item_id):
		unlocked_items.append(item_id)
		shop_item_unlocked.emit(item_id)


func is_purchased(catalog_entry: Dictionary) -> bool:
	var kind: String = str(catalog_entry.get("kind", ""))
	var tid: String = str(catalog_entry.get("target_id", ""))
	if kind == "bottle":
		return unlocked_bottles.has(tid)
	if kind == "theme":
		return unlocked_themes.has(tid)
	return false


func purchase_catalog_item(catalog_id: String) -> bool:
	for entry: Dictionary in SHOP_CATALOG:
		if str(entry["id"]) != catalog_id:
			continue
		if is_purchased(entry):
			return false
		var cost: int = int(entry.get("cost", 0))
		if not spend_dew(cost):
			return false
		var kind: String = str(entry.get("kind", ""))
		var tid: String = str(entry.get("target_id", ""))
		var amt: int = int(entry.get("amount", 1))
		match kind:
			"snack":
				add_snack(tid, amt)
			"bottle":
				unlock_bottle(tid)
			"theme":
				unlock_theme(tid)
				if tid == "sakura_theme":
					unlock_special_item("sakura_tree")
		return true
	return false


func export_state() -> Dictionary:
	return {
		"dew": dew,
		"total_fed_count": total_fed_count,
		"snack_inventory": snack_inventory.duplicate(true),
		"unlocked_bottles": unlocked_bottles.duplicate(),
		"unlocked_themes": unlocked_themes.duplicate(),
		"unlocked_items": unlocked_items.duplicate(),
	}


func import_state(d: Dictionary) -> void:
	dew = int(d.get("dew", BalanceConfig.get_starting_dew()))
	total_fed_count = int(d.get("total_fed_count", 0))
	if d.has("snack_inventory") and d["snack_inventory"] is Dictionary:
		snack_inventory = (d["snack_inventory"] as Dictionary).duplicate(true)
	if d.has("unlocked_bottles") and d["unlocked_bottles"] is Array:
		unlocked_bottles.clear()
		for b: Variant in (d["unlocked_bottles"] as Array):
			unlocked_bottles.append(str(b))
	if d.has("unlocked_themes") and d["unlocked_themes"] is Array:
		unlocked_themes.clear()
		for t: Variant in (d["unlocked_themes"] as Array):
			unlocked_themes.append(str(t))
	if d.has("unlocked_items") and d["unlocked_items"] is Array:
		unlocked_items.clear()
		for it: Variant in (d["unlocked_items"] as Array):
			unlocked_items.append(str(it))
	dew_changed.emit(dew, 0)
