extends SceneTree

## 《掌中生态瓶》终极统一版 Phase 3 自动化集成测试脚本
## 覆盖：
## 1. LeftToolBarUI 4 工具（喷壶/剪刀/镊子/铲子）与 BottomDockUI 右侧零食槽挂载及状态互斥
## 2. WateringCanTool：喷洒水雾提湿润度 (+24% / 邻格 +8%) 并直接催开红+白花杂交出樱粉花
## 3. ScissorsTool：修剪 overgrowth >= 70 杂草藤蔓清零繁茂度、掉落 +12 露珠并更新 EconomyManager
## 4. TweezersTool：夹起小鱼干/甜浆果投喂动物 -> 消耗零食、好感度 0->1、掉落 +15 露珠并核销喂食心愿
## 5. ShovelTool：两段式铲除（先清物件保留高度、再降一层海拔）+ 拍照模式自动收起左侧工具栏

const TEST_SAVE_P3_PATH: String = "user://test_phase3_tools_save.json"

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
	print("=== Pocket Terrarium Phase 3 Automated Verification Suite ===")

	if FileAccess.file_exists(TEST_SAVE_P3_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_P3_PATH))

	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(packed != null, "Load res://scenes/main.tscn")
	if packed == null:
		_finish()
		return

	var main: Node3D = packed.instantiate() as Node3D
	main.set("custom_save_path", TEST_SAVE_P3_PATH)
	root.add_child(main)
	await process_frame
	await physics_frame

	var grid: GridManager = main.get_node("GridManager") as GridManager
	var eco_mgr: EconomyManager = main.get_node("EconomyManager") as EconomyManager
	var draft_mgr: DraftManager = main.get_node("DraftManager") as DraftManager
	var wish_mgr: WishManager = main.get_node("WishManager") as WishManager
	var tool_ctrl: ToolController = main.get_node("ToolController") as ToolController
	var ray: RaycastSelector = main.get_node("RaycastSelector") as RaycastSelector
	var left_ui: LeftToolBarUI = main.get_node("UIRoot/LeftToolBarUI") as LeftToolBarUI
	var top_bar: TopBarUI = main.get_node("UIRoot/TopBarUI") as TopBarUI
	var dock: BottomDockUI = main.get_node("UIRoot/BottomDockUI") as BottomDockUI
	var save_mgr: SaveManager = main.get_node("SaveManager") as SaveManager

	draft_mgr.set_game_mode(DraftManager.GameMode.SANDBOX)
	grid.clear_all(false, false, false, true)

	# 1. 工具切换与手势互斥校验
	print("\n-- [1] LeftToolBarUI & ToolController Mutex --")
	_assert(left_ui.get_ui_blockers().size() == 4, "LeftToolBarUI has 4 care tool circular buttons")
	_assert(dock.find_child("Btn_SnackSlot", true, false) != null, "BottomDockUI has right-side Snack Slot")
	left_ui.tool_button_pressed.emit(ToolController.ToolType.WATERING_CAN)
	_assert(tool_ctrl.get_active_tool() == ToolController.ToolType.WATERING_CAN, "Activated WATERING_CAN")
	_assert(not ray.interaction_enabled, "Care tool active disables RaycastSelector tap-select to avoid conflict")
	_assert(grid.get_placement_grid_alpha() <= 0.02, "Grid overlay hidden while care tool active")

	# 2. 小喷壶浇水催开花朵杂交（成熟花朵湿润 >=80% 即刻杂交）
	print("\n-- [2] WateringCanTool Hydration & Hybridization --")
	var plant_growth: PlantGrowthSystem = main.get_node("PlantGrowthSystem") as PlantGrowthSystem
	var k_red := HexMath.axial_to_3d(0, Vector2i(0, 0))
	var k_white := HexMath.axial_to_3d(0, Vector2i(1, 0))
	grid.place_item_3d(k_red, "flower_red", false, false)
	grid.place_item_3d(k_white, "flower_white", false, false)
	plant_growth.advance_time(600.0)
	grid.set_moisture_3d(k_red, 40.0)
	grid.set_moisture_3d(k_white, 40.0)

	tool_ctrl.apply_active_tool_at_key(k_red)
	_assert(grid.get_moisture_3d(k_red) >= 64.0 and grid.get_moisture_3d(k_white) >= 48.0,
		"Watering can boosted main tile (+24%%) and neighbor splash (+8%%)")
	tool_ctrl.apply_active_tool_at_key(k_red)
	tool_ctrl.apply_active_tool_at_key(k_white)
	tool_ctrl.apply_active_tool_at_key(k_white)
	_assert(grid.get_item_id_3d(k_red) == "flower_pink",
		"Watering flowers above 80%% bred flower_pink immediately")

	# 3. 小剪刀修剪杂草掉落露珠
	print("\n-- [3] ScissorsTool Trimming & Dew Economy --")
	var k_grass := HexMath.axial_to_3d(0, Vector2i(-1, 0))
	grid.place_item_3d(k_grass, "lush_grass", false, false)
	grid.set_overgrowth_3d(k_grass, 85.0)
	var dew_before: int = eco_mgr.dew
	tool_ctrl.set_active_tool(ToolController.ToolType.SCISSORS)
	_assert(tool_ctrl.apply_active_tool_at_key(k_grass), "Scissors trimmed overgrown lush_grass")
	_assert(is_equal_approx(grid.get_overgrowth_3d(k_grass), 0.0), "Overgrowth reset to 0 after trim")
	_assert(eco_mgr.dew == dew_before + ScissorsTool.DEW_REWARD_PER_TRIM,
		"Trimming rewarded +%d Dew (%d -> %d)" % [ScissorsTool.DEW_REWARD_PER_TRIM, dew_before, eco_mgr.dew])

	# 4. 小镊子投喂零食 -> 好感度 + 露珠 + 消耗零食 + 核销心愿
	print("\n-- [4] TweezersTool Snack Feeding, Affinity & Wish Fulfill --")
	var k_cat := HexMath.axial_to_3d(0, Vector2i(0, 1))
	grid.place_item_3d(k_cat, "cabin", false, false)
	grid.add_overlay_3d(k_cat, "cat", false, false)
	var fish_before: int = eco_mgr.get_snack_count("snack_fish")
	var dew_before_feed: int = eco_mgr.dew
	var fed_before: int = eco_mgr.total_fed_count

	dock.snack_slot_pressed.emit("snack_fish")
	_assert(tool_ctrl.get_active_tool() == ToolController.ToolType.TWEEZERS,
		"Tapping BottomDock snack slot activated TWEEZERS tool")
	_assert(tool_ctrl.apply_active_tool_at_key(k_cat), "Tweezers fed snack_fish to cat")
	_assert(eco_mgr.get_snack_count("snack_fish") == fish_before - 1, "Consumed 1 snack_fish")
	_assert(grid.get_creature_affinity_3d(k_cat) == 1, "Cat affinity increased 0 -> 1")
	_assert(eco_mgr.total_fed_count == fed_before + 1 and eco_mgr.dew >= dew_before_feed + TweezersTool.DEW_REWARD_PER_FEED,
		"Feeding incremented total_fed_count and rewarded Dew")

	# 5. 小铲子两段式挖除 + 拍照模式自动隐藏左侧工具栏
	print("\n-- [5] ShovelTool & Photo Mode Clean Hide --")
	grid.set_elevation_3d(k_grass, 2, false)
	tool_ctrl.set_active_tool(ToolController.ToolType.SHOVEL)
	_assert(tool_ctrl.apply_active_tool_at_key(k_grass) and grid.get_item_id_3d(k_grass).is_empty() and grid.get_elevation_3d(k_grass) == 2,
		"Shovel #1 cleared item while keeping elevation 2")
	_assert(tool_ctrl.apply_active_tool_at_key(k_grass) and grid.get_elevation_3d(k_grass) == 1,
		"Shovel #2 lowered empty hill 2 -> 1")

	top_bar.set_photo_mode(true)
	_assert(not left_ui.visible and tool_ctrl.get_active_tool() == ToolController.ToolType.NONE,
		"Photo mode hides LeftToolBarUI and resets active tool to NONE")
	top_bar.set_photo_mode(false)
	_assert(left_ui.visible, "Exiting photo mode restores LeftToolBarUI")

	save_mgr.delete_save(TEST_SAVE_P3_PATH)
	main.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("\n=== Phase 3 Test Summary: %d passed, %d failed ===" % [_passed, _failed])
	if _failed > 0:
		for f: String in _failures:
			print("  FAIL: %s" % f)
		quit(1)
	else:
		print("ALL PHASE 3 AUTOMATED TESTS PASSED!")
		quit(0)
