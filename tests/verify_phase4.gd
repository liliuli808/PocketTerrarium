extends SceneTree

## 《掌中生态瓶》终极统一版 Phase 4 自动化集成测试脚本
## 覆盖：
## 1. Lv.3 解锁地下剖面层 (-1) & Lv.5 解锁云端树冠层 (1) + 贴壁地下剖面洞穴节点存在
## 2. LayerCameraSwitcher & RightLayerBarUI：3 档视角切换、焦点层碰撞隔离与底部托盘按层自动切换
## 3. CrossLayerSystem 全部跨层联动：
##    - 地下暗泉 -> 正上方地表永驻 100% 湿润
##    - 地下树根暖洞 + 上方松树/树屋 -> 诞生戴帽小鼹鼠 (mole) 并解锁图鉴 rx_underground_mole
##    - 地下紫水晶 -> 上方反应活力加成判定 (has_crystal_boost_below)
##    - 云端细雨云 -> 向下洒雨并润湿正下方地表至 100%
##    - 云端迷你热气球 -> 定时产出露珠
##    - 云端浮空星石 + 下方松树/树屋 -> 迎来摘星猫头鹰 (star_owl) 并解锁图鉴 rx_sky_owl
## 4. Save v3 完整持久化三层物件与 unlocked_layers

const TEST_SAVE_P4_PATH: String = "user://test_phase4_vertical_save.json"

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
	print("=== Pocket Terrarium Phase 4 Automated Verification Suite ===")

	if FileAccess.file_exists(TEST_SAVE_P4_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_P4_PATH))

	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(packed != null, "Load res://scenes/main.tscn")
	if packed == null:
		_finish()
		return

	var main: Node3D = packed.instantiate() as Node3D
	main.set("custom_save_path", TEST_SAVE_P4_PATH)
	root.add_child(main)
	await process_frame
	await physics_frame

	var grid: GridManager = main.get_node("GridManager") as GridManager
	var exp_mgr: ExpansionManager = main.get_node("ExpansionManager") as ExpansionManager
	var cross_sys: CrossLayerSystem = main.get_node("CrossLayerSystem") as CrossLayerSystem
	var layer_sw: LayerCameraSwitcher = main.get_node("LayerCameraSwitcher") as LayerCameraSwitcher
	var rx_engine: ReactionEngine = main.get_node("ReactionEngine") as ReactionEngine
	var eco_mgr: EconomyManager = main.get_node("EconomyManager") as EconomyManager
	var vit_mgr: VitalityManager = main.get_node("VitalityManager") as VitalityManager
	var draft_mgr: DraftManager = main.get_node("DraftManager") as DraftManager
	var save_mgr: SaveManager = main.get_node("SaveManager") as SaveManager
	var right_ui: RightLayerBarUI = main.get_node("UIRoot/RightLayerBarUI") as RightLayerBarUI
	var dock: BottomDockUI = main.get_node("UIRoot/BottomDockUI") as BottomDockUI

	# 1. 探索模式里程碑自动解锁地下层 (Lv.3) 与云端层 (Lv.5)
	print("\n-- [1] Lv.3 Underground & Lv.5 Sky Milestones + Cutaway Diorama --")
	_assert(grid.find_child("UndergroundCutawayDiorama", true, false) != null,
		"Underground glass-cutaway soil & pebble diorama built cleanly")
	_assert(right_ui.get_ui_blockers().size() == 3, "RightLayerBarUI has 3 vertical elevator buttons")

	# 探索模式未解锁时禁止切地下层
	_assert(not layer_sw.switch_to_layer(GridManager.LAYER_UNDERGROUND, false, false),
		"Explore mode blocks switching to locked Underground layer before Lv.3")

	# 推进活力至 Lv.3 (140) -> 自动解锁地下层
	vit_mgr.add_vitality(150)
	_assert(grid.is_layer_unlocked(GridManager.LAYER_UNDERGROUND),
		"Reaching Lv.3 unlocked Underground layer (-1)")

	# 推进活力至 Lv.5 (390) -> 自动解锁云端层
	vit_mgr.add_vitality(260)
	_assert(grid.is_layer_unlocked(GridManager.LAYER_SKY),
		"Reaching Lv.5 unlocked Sky Canopy layer (1)")

	# 2. 视角电梯切换与底部托盘按层自动过滤
	print("\n-- [2] LayerCameraSwitcher & Layer-Filtered BottomDock --")
	draft_mgr.set_game_mode(DraftManager.GameMode.SANDBOX)
	_assert(layer_sw.switch_to_layer(GridManager.LAYER_UNDERGROUND, false),
		"Switched camera & focus to Underground (-1)")
	_assert(grid.focused_layer == GridManager.LAYER_UNDERGROUND,
		"GridManager focused_layer synced to -1")
	_assert(dock.find_child("Btn_underground_spring", true, false) != null,
		"BottomDock dynamically shows underground items when focused on layer -1")

	_assert(layer_sw.switch_to_layer(GridManager.LAYER_SKY, false),
		"Switched camera & focus to Sky Canopy (1)")
	_assert(dock.find_child("Btn_floating_cloud", true, false) != null,
		"BottomDock dynamically shows sky items when focused on layer 1")

	layer_sw.switch_to_layer(GridManager.LAYER_SURFACE, false)

	# 3. 跨层生态联动全量测试
	print("\n-- [3] CrossLayerSystem Synergies (Underground <-> Surface <-> Sky) --")
	grid.clear_all(false, false, false, true)
	var c0 := Vector2i(0, 0)
	var c1 := Vector2i(1, 0)
	var c2 := Vector2i(-1, 0)

	# 3a. 地下暗泉 -> 正上方地表永驻 100% 湿润
	grid.set_moisture_3d(HexMath.axial_to_3d(0, c0), 25.0)
	grid.place_item_3d(HexMath.axial_to_3d(-1, c0), "underground_spring", false, true)
	_assert(is_equal_approx(grid.get_moisture_3d(HexMath.axial_to_3d(0, c0)), 100.0),
		"underground_spring hydrates surface tile directly above to 100%%")

	# 3b. 地下紫水晶加成检测
	grid.place_item_3d(HexMath.axial_to_3d(-1, c2), "glow_crystal", false, true)
	_assert(cross_sys.has_crystal_boost_below(c2),
		"glow_crystal provides vitality boost detection for surface tile above")

	# 3c. 地表松树 + 地下树根暖洞 -> 诞生戴帽小鼹鼠并解锁图鉴
	grid.place_item_3d(HexMath.axial_to_3d(0, c1), "pine", false, true)
	grid.place_item_3d(HexMath.axial_to_3d(-1, c1), "root_burrow", false, true)
	_assert(grid.has_overlay_3d(HexMath.axial_to_3d(-1, c1), "mole"),
		"root_burrow beneath pine spawned miner-hat mole")
	_assert(rx_engine.is_unlocked("rx_underground_mole"),
		"mole spawn unlocked codex rx_underground_mole")

	# 3d. 云端浮空星石 + 下方松树 -> 迎来摘星猫头鹰并解锁图鉴
	grid.place_item_3d(HexMath.axial_to_3d(1, c1), "sky_island", false, true)
	_assert(grid.has_overlay_3d(HexMath.axial_to_3d(1, c1), "star_owl"),
		"sky_island above pine spawned star_owl")
	_assert(rx_engine.is_unlocked("rx_sky_owl"),
		"star_owl spawn unlocked codex rx_sky_owl")

	# 3e. 云端细雨云润湿下方 + 热气球产露珠
	grid.set_moisture_3d(HexMath.axial_to_3d(0, c2), 30.0)
	var dew_before: int = eco_mgr.dew
	grid.place_item_3d(HexMath.axial_to_3d(1, c2), "floating_cloud", false, true)
	grid.place_item_3d(HexMath.axial_to_3d(1, c0), "mini_balloon", false, true)
	_assert(is_equal_approx(grid.get_moisture_3d(HexMath.axial_to_3d(0, c2)), 100.0),
		"floating_cloud gently rains and hydrates surface tile below to 100%%")
	_assert(eco_mgr.dew > dew_before,
		"mini_balloon generated passive Dew bonus (%d -> %d)" % [dew_before, eco_mgr.dew])

	# 4. Save v3 三层数据持久化与恢复
	print("\n-- [4] Save v3 3-Layer Persistence --")
	_assert(save_mgr.save_game(grid, rx_engine, TEST_SAVE_P4_PATH, 0, {"active_mode": "sandbox"}),
		"Saved 3-layer terrarium to Save v3")
	main.set("disable_persistence", true)
	grid.clear_all(false, false, false, true)
	exp_mgr.reset_to_initial_radius(false)
	_assert(save_mgr.load_game(grid, rx_engine, TEST_SAVE_P4_PATH, null, {"expansion_manager": exp_mgr}),
		"Reloaded 3-layer terrarium from Save v3")
	main.set("disable_persistence", false)
	_assert(grid.is_layer_unlocked(-1) and grid.is_layer_unlocked(1),
		"Reload restored unlocked_layers [-1, 0, 1]")
	_assert(grid.get_item_id_3d(HexMath.axial_to_3d(-1, c1)) == "root_burrow" and grid.has_overlay_3d(HexMath.axial_to_3d(-1, c1), "mole"),
		"Reload restored underground root_burrow + mole")
	_assert(grid.get_item_id_3d(HexMath.axial_to_3d(1, c1)) == "sky_island" and grid.has_overlay_3d(HexMath.axial_to_3d(1, c1), "star_owl"),
		"Reload restored sky sky_island + star_owl")

	save_mgr.delete_save(TEST_SAVE_P4_PATH)
	main.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("\n=== Phase 4 Test Summary: %d passed, %d failed ===" % [_passed, _failed])
	if _failed > 0:
		for f: String in _failures:
			print("  FAIL: %s" % f)
		quit(1)
	else:
		print("ALL PHASE 4 AUTOMATED TESTS PASSED!")
		quit(0)
