extends SceneTree

## 《掌中生态瓶》终极统一版 Phase 5 自动化集成测试脚本
## 覆盖：
## 1. bottles.json 全部 4 种容器（成长大瓶 / 复古旧灯泡 13格 / 午后茶杯 15格 / 双室药水瓶 11格）+ 锁定障碍格保护 + 瓶身轮廓切换
## 2. OrderManager + OrderChecklistUI：加载 5 个委托关卡、接单、实时勾选条件、交付发放露珠与解锁新元素、退出恢复原探索局
## 3. ShelfManager + ShelfHomeUI：最多 6 槽博古架展示、挂机露珠气泡收获、点击取出进入编辑
## 4. 森林小铺（EconomyManager.SHOP_CATALOG）：露珠购买零食与解锁茶杯/药水瓶/樱花主题 + Save v3 完整持久化

const TEST_SAVE_P5_PATH: String = "user://test_phase5_progression_save.json"

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_all_tests")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		_failures.append(msg)
		push_error("  [FAIL] %s" % msg)


func _run_all_tests() -> void:
	print("=== Pocket Terrarium Phase 5 Automated Verification Suite ===")

	if FileAccess.file_exists(TEST_SAVE_P5_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_P5_PATH))

	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(packed != null, "Load res://scenes/main.tscn")
	if packed == null:
		_finish()
		return

	var main: Node3D = packed.instantiate() as Node3D
	main.set("custom_save_path", TEST_SAVE_P5_PATH)
	root.add_child(main)
	await process_frame
	await physics_frame

	var grid: GridManager = main.get_node("GridManager") as GridManager
	var jar: TerrariumJar = main.get_node("TerrariumJar") as TerrariumJar
	var eco_mgr: EconomyManager = main.get_node("EconomyManager") as EconomyManager
	var shelf_mgr: ShelfManager = main.get_node("ShelfManager") as ShelfManager
	var order_mgr: OrderManager = main.get_node("OrderManager") as OrderManager
	var rx_engine: ReactionEngine = main.get_node("ReactionEngine") as ReactionEngine
	var draft_mgr: DraftManager = main.get_node("DraftManager") as DraftManager
	var settle_mgr: RunSettlementManager = main.get_node("RunSettlementManager") as RunSettlementManager
	var save_mgr: SaveManager = main.get_node("SaveManager") as SaveManager
	var order_ui: OrderChecklistUI = main.get_node("UIRoot/OrderChecklistUI") as OrderChecklistUI
	var shelf_ui: ShelfHomeUI = main.get_node("UIRoot/ShelfHomeUI") as ShelfHomeUI

	# 1. 异形瓶布局、锁定山石保护与瓶身造型切换
	print("\n-- [1] Shaped Bottles (Lightbulb / Teacup / Potion Flask) --")
	_assert(order_mgr.get_all_orders().size() == 5, "OrderManager loaded all 5 progressive orders")

	# 记录原探索局特征（放一个标志物），验证做完委托后原探索局完好无损
	var explore_marker := HexMath.axial_to_3d(0, Vector2i(0, 0))
	grid.place_item_3d(explore_marker, "cabin", false, true)
	main.call("_autosave")

	# 接下第 1 关委托（复古旧灯泡：13格 + (0,-2) 锁定2层山石）
	main.call("_on_order_start_requested", "order_01_waterfall")
	await process_frame
	_assert(order_mgr.is_order_active() and grid.current_bottle_id == "lightbulb",
		"Started order_01_waterfall in lightbulb bottle")
	_assert(grid.get_layer_coords(0).size() == 13,
		"Lightbulb bottle has exactly 13 surface tiles (got %d)" % grid.get_layer_coords(0).size())
	_assert(jar.get_current_bottle_mesh_id() == "lightbulb",
		"TerrariumJar switched glass mesh to lightbulb")

	var locked_rock_k := HexMath.axial_to_3d(0, Vector2i(0, -2))
	_assert(grid.is_cell_locked_obstacle_3d(locked_rock_k) and grid.get_elevation_3d(locked_rock_k) == 2,
		"Lightbulb preset obstacle rock at (0,-2) is elevation 2 and locked")
	_assert(not grid.clear_item_3d(locked_rock_k, false, true, false),
		"Locked obstacle rock cannot be cleared by player")

	# 2. 满足委托 1 全部条件并交付领奖（堆高 2 层 + 造瀑布 + 长出荧光苔藓菇）
	print("\n-- [2] Complete & Deliver Order #1 --")
	var k_top := HexMath.axial_to_3d(0, Vector2i(0, -1))
	var k_rock := HexMath.axial_to_3d(0, Vector2i(1, -1))
	grid.set_elevation_3d(k_top, 2, false)
	grid.place_item_3d(k_top, "water", false, true)
	grid.place_item_3d(k_rock, "rock", false, true)
	await create_timer(0.6).timeout
	_assert(grid.get_item_id_3d(k_rock) == "glow_mushroom",
		"rock adjacent to water evolved into glow_mushroom")

	var eval_res: Dictionary = order_mgr.evaluate_active_order()
	_assert(bool(eval_res.get("all_passed", false)),
		"Order #1 checklist evaluated all_passed = true")

	var dew_before_order: int = eco_mgr.dew
	order_ui.order_deliver_requested.emit()
	await process_frame
	_assert(not order_mgr.is_order_active() and order_mgr.is_order_completed("order_01_waterfall"),
		"Order #1 delivered and recorded in completed_orders")
	_assert(eco_mgr.dew == dew_before_order + 80,
		"Order #1 rewarded +80 Dew (%d -> %d)" % [dew_before_order, eco_mgr.dew])
	_assert(eco_mgr.unlocked_items.has("flower_red"),
		"Order #1 unlocked flower_red")
	_assert(jar.get_current_bottle_mesh_id() == "grand_jar" and grid.get_item_id_3d(explore_marker) == "cabin",
		"Delivering order restored grand_jar and untouched Explore session cabin")

	# 验证茶杯 (15格) 与双室药水瓶 (11格) 布局与瓶身切换
	grid.load_bottle_layout("teacup")
	jar.set_bottle_mesh("teacup")
	_assert(grid.get_layer_coords(0).size() == 15 and jar.get_current_bottle_mesh_id() == "teacup",
		"Teacup bottle loads 15 tiles & teacup glass mesh")
	grid.load_bottle_layout("potion_flask")
	jar.set_bottle_mesh("potion_flask")
	_assert(grid.get_layer_coords(0).size() == 11 and jar.get_current_bottle_mesh_id() == "potion_flask",
		"Potion flask loads 11 tiles & potion_flask glass mesh")

	# 切回成长大瓶测试博古架与小铺
	grid.load_bottle_layout("grand_jar")
	jar.set_bottle_mesh("grand_jar")
	grid.place_item_3d(explore_marker, "pine", false, false)

	# 3. 博古架 6 槽珍藏、挂机露珠收获与取出编辑
	print("\n-- [3] Sunlit Windowsill 6-Slot Shelf & Passive Dew --")
	var seal_res: Dictionary = settle_mgr.seal_current_bottle("晨露松林瓶")
	_assert(int(seal_res.get("shelf_slot", -1)) == 0 and shelf_mgr.get_slot_count() == 1,
		"Sealed bottle placed into Shelf slot #0")

	shelf_ui.open_modal(0)
	_assert(shelf_ui.is_open(), "ShelfHomeUI modal opens cleanly")
	var dew_before_collect: int = eco_mgr.dew
	shelf_ui.shelf_dew_collect_requested.emit(0)
	_assert(eco_mgr.dew > dew_before_collect,
		"Collecting shelf bottle Dew bubble added Dew (%d -> %d)" % [dew_before_collect, eco_mgr.dew])

	grid.clear_all(false, false, false, true)
	shelf_ui.shelf_bottle_open_requested.emit(0)
	_assert(grid.get_item_id_3d(explore_marker) == "pine",
		"Opening archived bottle from Shelf restored its saved pine layout for editing")

	# 4. 森林小铺购买零食与解锁异形瓶/主题
	print("\n-- [4] Forest Shop Purchases & Persistence --")
	eco_mgr.add_dew(400)
	var fish_before: int = eco_mgr.get_snack_count("snack_fish")
	shelf_ui.shop_purchase_requested.emit("buy_snack_fish")
	_assert(eco_mgr.get_snack_count("snack_fish") == fish_before + 2,
		"Shop purchased snack_fish x2 cleanly")
	shelf_ui.shop_purchase_requested.emit("unlock_teacup")
	_assert(eco_mgr.is_bottle_unlocked("teacup"),
		"Shop unlocked teacup bottle")
	shelf_ui.shop_purchase_requested.emit("unlock_sakura_theme")
	_assert(eco_mgr.unlocked_themes.has("sakura_theme"),
		"Shop unlocked sakura_theme")
	shelf_ui.close_modal()

	# Save v3 持久化已完成委托、博古架与商店解锁
	_assert(save_mgr.save_game(grid, rx_engine, TEST_SAVE_P5_PATH, 0, main.call("_build_save_managers")),
		"Save v3 saved full Phase 5 progression state")
	var f_p5 := FileAccess.open(TEST_SAVE_P5_PATH, FileAccess.READ)
	var p5_dict: Dictionary = JSON.parse_string(f_p5.get_as_text()) as Dictionary
	f_p5.close()
	_assert((p5_dict.get("completed_orders", []) as Array).has("order_01_waterfall"),
		"Save v3 persisted completed_orders")
	_assert((p5_dict.get("shelf_slots", []) as Array).size() == 1,
		"Save v3 persisted shelf_slots")

	save_mgr.delete_save(TEST_SAVE_P5_PATH)
	main.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("\n=== Phase 5 Test Summary: %d passed, %d failed ===" % [_passed, _failed])
	if _failed > 0:
		for f: String in _failures:
			print("  FAIL: %s" % f)
		quit(1)
	else:
		print("ALL PHASE 5 AUTOMATED TESTS PASSED!")
		quit(0)
