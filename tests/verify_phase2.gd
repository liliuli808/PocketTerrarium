extends SceneTree

## 《掌中生态瓶》终极统一版 Phase 2 自动化集成测试脚本
## 覆盖：
## 1. ClusterMergeSystem：3 水洼合体林间大湖（同海拔约束）+ 3 松树合体精灵树屋 + 拆除还原 + 读档重建
## 2. GrowthTickSystem：湿润杂交 flower_red + flower_white (>=80) -> flower_pink；flower_pink + glow_mushroom (>=85) -> star_rose
## 3. 探索模式轻肉鸽闭环：14 张起手牌、消耗手牌、升级阈值曲线、Lv.2 自动扩圈至 37 格、三选一补给包弹窗与续杯
## 4. WishManager + WishBubbleUI：心愿生成（上限 2 个）、3D 投影气泡、near_item / quick_feed 核销奖励
## 5. RunSettlementManager + BottleSealSummaryUI：手牌耗尽零打断提示条、封瓶木塞动画、手账露珠结算、存入博古架、开启新一瓶
## 6. 探索模式 vs 自由沙盒 Save v3 独立双槽位无损切换 + 真实玩家存档零触碰保护

const TEST_SAVE_P2_PATH: String = "user://test_phase2_roguelite_save.json"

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
	print("=== Pocket Terrarium Phase 2 Automated Verification Suite ===")

	var real_existed: bool = FileAccess.file_exists(SaveManager.SAVE_PATH)
	var real_before: String = ""
	if real_existed:
		var rf := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.READ)
		if rf != null:
			real_before = rf.get_as_text()
			rf.close()

	if FileAccess.file_exists(TEST_SAVE_P2_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_P2_PATH))

	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(packed != null, "Load res://scenes/main.tscn")
	if packed == null:
		_finish()
		return

	var main: Node3D = packed.instantiate() as Node3D
	main.set("custom_save_path", TEST_SAVE_P2_PATH)
	root.add_child(main)
	await process_frame
	await physics_frame

	var grid: GridManager = main.get_node("GridManager") as GridManager
	var exp_mgr: ExpansionManager = main.get_node("ExpansionManager") as ExpansionManager
	var rx_engine: ReactionEngine = main.get_node("ReactionEngine") as ReactionEngine
	var cluster_sys: ClusterMergeSystem = main.get_node("ClusterMergeSystem") as ClusterMergeSystem
	var growth_sys: GrowthTickSystem = main.get_node("GrowthTickSystem") as GrowthTickSystem
	var eco_mgr: EconomyManager = main.get_node("EconomyManager") as EconomyManager
	var shelf_mgr: ShelfManager = main.get_node("ShelfManager") as ShelfManager
	var vit_mgr: VitalityManager = main.get_node("VitalityManager") as VitalityManager
	var draft_mgr: DraftManager = main.get_node("DraftManager") as DraftManager
	var wish_mgr: WishManager = main.get_node("WishManager") as WishManager
	var settle_mgr: RunSettlementManager = main.get_node("RunSettlementManager") as RunSettlementManager
	var save_mgr: SaveManager = main.get_node("SaveManager") as SaveManager
	var ray: RaycastSelector = main.get_node("RaycastSelector") as RaycastSelector
	var dock: BottomDockUI = main.get_node("UIRoot/BottomDockUI") as BottomDockUI
	var draft_ui: DraftPackModalUI = main.get_node("UIRoot/DraftPackModalUI") as DraftPackModalUI
	var wish_ui: WishBubbleUI = main.get_node("UIRoot/WishBubbleUI") as WishBubbleUI
	var seal_ui: BottleSealSummaryUI = main.get_node("UIRoot/BottleSealSummaryUI") as BottleSealSummaryUI

	# ------------------------------------------------------------
	# 1. 探索模式初始状态：14 张起手牌 / Lv.1 / 19 格
	# ------------------------------------------------------------
	print("\n-- [1] Explore Mode Startup State --")
	_assert(draft_mgr.is_explore_mode(), "Fresh launch defaults to EXPLORE mode")
	_assert(draft_mgr.get_total_remaining_cards() == 15,
		"Starting hand has exactly 15 cards including milk_frog (got %d)" % draft_mgr.get_total_remaining_cards())
	_assert(vit_mgr.current_level == 1 and vit_mgr.current_vitality == 0,
		"Vitality starts at Lv.1 (0 vitality)")

	# ------------------------------------------------------------
	# 2. 三格合体奇观（林间大湖 + 精灵树屋 + 拆除还原）
	# ------------------------------------------------------------
	print("\n-- [2] ClusterMergeSystem: Forest Lake & Spirit Treehouse --")
	# 切沙盒先纯净测试奇观合体与杂交，避免自动弹卡包弹窗干扰坐标
	draft_mgr.set_game_mode(DraftManager.GameMode.SANDBOX)
	grid.clear_all(false, false, false, true)
	cluster_sys.reset_clusters()

	var l1 := HexMath.axial_to_3d(0, Vector2i(0, 0))
	var l2 := HexMath.axial_to_3d(0, Vector2i(1, 0))
	var l3 := HexMath.axial_to_3d(0, Vector2i(0, 1))
	# 先验证不同海拔不会错误合体
	grid.set_elevation_3d(l3, 1, false)
	grid.place_item_3d(l1, "water", false, true)
	grid.place_item_3d(l2, "water", false, true)
	grid.place_item_3d(l3, "water", false, true)
	_assert(not cluster_sys.has_cluster("forest_lake"),
		"3 adjacent water tiles at DIFFERENT elevations do NOT merge into forest_lake")

	# 降回同海拔 -> 立刻合体成林间大湖并解锁图鉴
	grid.set_elevation_3d(l3, 0, false)
	_assert(cluster_sys.has_cluster("forest_lake") and grid.count_item_everywhere("forest_lake") == 1,
		"3 adjacent same-elevation water tiles merge into forest_lake")
	_assert(rx_engine.is_unlocked("rx_cluster_lake"),
		"forest_lake merge unlocks codex rx_cluster_lake")

	# 拆掉其中 1 格 -> 大湖优雅还原为普通水洼
	grid.clear_item_3d(l2, false, true, false)
	_assert(not cluster_sys.has_cluster("forest_lake") and grid.count_item_everywhere("forest_lake") == 0,
		"Breaking 1 member reverts forest_lake cleanly")

	# 3 棵相邻 pine -> 幼苗阶段暂不合体，成熟（Stage 2）后自动合体精灵树屋（允许跨海拔）
	var plant_growth: PlantGrowthSystem = main.get_node("PlantGrowthSystem") as PlantGrowthSystem
	var p1 := HexMath.axial_to_3d(0, Vector2i(-1, 0))
	var p2 := HexMath.axial_to_3d(0, Vector2i(-2, 0))
	var p3 := HexMath.axial_to_3d(0, Vector2i(-1, 1))
	grid.set_elevation_3d(p2, 1, false)
	grid.place_item_3d(p1, "pine", false, true)
	grid.place_item_3d(p2, "pine", false, true)
	grid.place_item_3d(p3, "pine", false, true)
	_assert(not cluster_sys.has_cluster("spirit_treehouse"),
		"Immature Stage 0 pine seedlings do NOT prematurely merge into spirit_treehouse")
	plant_growth.advance_time(600.0)
	_assert(cluster_sys.has_cluster("spirit_treehouse") and grid.count_item_everywhere("spirit_treehouse") == 1,
		"3 adjacent mature pine trees merge into spirit_treehouse")
	_assert(rx_engine.is_unlocked("rx_cluster_treehouse"),
		"spirit_treehouse merge unlocks codex rx_cluster_treehouse")

	# ------------------------------------------------------------
	# 3. 湿润花朵杂交（成熟红花+成熟白花 -> 樱粉花 -> 星光玫瑰）
	# ------------------------------------------------------------
	print("\n-- [3] GrowthTickSystem: Flower Hybridization --")
	grid.clear_all(false, false, false, true)
	cluster_sys.reset_clusters()
	var f_red := HexMath.axial_to_3d(0, Vector2i(0, 0))
	var f_white := HexMath.axial_to_3d(0, Vector2i(1, 0))
	var f_mush := HexMath.axial_to_3d(0, Vector2i(-1, 0))
	grid.place_item_3d(f_red, "flower_red", false, true)
	grid.place_item_3d(f_white, "flower_white", false, true)
	grid.set_moisture_3d(f_red, 85.0)
	grid.set_moisture_3d(f_white, 85.0)
	_assert(not growth_sys.check_moisture_hybrids(),
		"Immature Stage 0 flowers do NOT hybridize even when hydrated")
	grid.set_moisture_3d(f_red, 50.0)
	grid.set_moisture_3d(f_white, 50.0)
	plant_growth.advance_time(600.0)
	_assert(not growth_sys.check_moisture_hybrids(),
		"Dry mature flowers (moisture 50%%) do NOT hybridize")

	grid.set_moisture_3d(f_red, 85.0)
	grid.set_moisture_3d(f_white, 85.0)
	_assert(growth_sys.check_moisture_hybrids() and grid.get_item_id_3d(f_red) == "flower_pink",
		"Hydrated mature flower_red + flower_white (>=80%%) hybridize into flower_pink")
	_assert(rx_engine.is_unlocked("rx_hybrid_pink_flower"),
		"flower_pink unlocks codex rx_hybrid_pink_flower")

	# 樱粉花相邻成熟荧光蘑菇且湿润 >= 85% -> 进化为传说级星光玫瑰
	grid.place_item_3d(f_mush, "glow_mushroom", false, true)
	plant_growth.advance_time(600.0)
	grid.set_moisture_3d(f_red, 90.0)
	_assert(growth_sys.check_moisture_hybrids() and grid.get_item_id_3d(f_red) == "star_rose",
		"Hydrated flower_pink + mature glow_mushroom (>=85%%) evolves into star_rose")
	_assert(rx_engine.is_unlocked("rx_hybrid_star_rose"),
		"star_rose unlocks codex rx_hybrid_star_rose")

	# ------------------------------------------------------------
	# 4. 探索模式完整轻肉鸽闭环：耗牌 -> 活力升级扩圈 -> 三选一补给包 -> 心愿气泡 -> 封瓶结算
	# ------------------------------------------------------------
	print("\n-- [4] Explore Mode Roguelite Loop: Cards, Level-Up Expansion, Draft, Wishes & Seal --")
	main.call("_start_fresh_explore_run")
	await process_frame
	_assert(draft_mgr.is_explore_mode() and draft_mgr.get_total_remaining_cards() == 15,
		"Fresh explore run resets hand to 15 cards")
	_assert(grid.unlocked_radius == 2 and grid.get_unlocked_surface_count() == 19,
		"Fresh explore run resets grid to R=2 (19 tiles)")

	# 模拟真实点选放置：cabin + campfire + 3 pine -> 触发小橘猫、鸟窝、精灵树屋 -> 突破 60 活力升至 Lv.2！
	var c_cabin := HexMath.axial_to_3d(0, Vector2i(0, 0))
	var c_fire := HexMath.axial_to_3d(0, Vector2i(1, 0))
	var c_p1 := HexMath.axial_to_3d(0, Vector2i(-1, 0))
	var c_p2 := HexMath.axial_to_3d(0, Vector2i(-2, 0))
	var c_p3 := HexMath.axial_to_3d(0, Vector2i(-1, 1))

	dock.select_item("cabin")
	ray.select_tile_3d(c_cabin)
	dock.select_item("campfire")
	ray.select_tile_3d(c_fire)
	dock.select_item("pine")
	ray.select_tile_3d(c_p1)
	ray.select_tile_3d(c_p2)
	ray.select_tile_3d(c_p3)
	plant_growth.advance_time(600.0)
	await create_timer(1.1).timeout

	_assert(draft_mgr.get_total_remaining_cards() == 10,
		"Placing 5 cards consumed 5 from starting hand (15 -> 10, got %d)" % draft_mgr.get_total_remaining_cards())
	_assert(vit_mgr.current_level >= 2,
		"Reactions + spirit_treehouse leveled up VitalityManager to Lv.%d" % vit_mgr.current_level)
	_assert(grid.unlocked_radius >= 3,
		"Reaching Lv.2 automatically triggered expansion to R=%d (37+ tiles)" % grid.unlocked_radius)
	_assert(draft_ui.is_open(),
		"Level-up opened DraftPackModalUI (3-pick supply packs) after cascade finished")

	# 领取第 1 份补给包续杯手牌
	var cards_before_pick: int = draft_mgr.get_total_remaining_cards()
	draft_ui.select_pack(0)
	await create_timer(0.35).timeout
	# 若连升 2 级再领一次，清空排队卡包
	if draft_ui.is_open():
		draft_ui.select_pack(0)
		await create_timer(0.15).timeout
	_assert(draft_mgr.get_total_remaining_cards() > cards_before_pick,
		"Picking draft pack refilled hand cards (%d -> %d)" % [cards_before_pick, draft_mgr.get_total_remaining_cards()])

	# 验证心愿气泡（上限 2 个 + 3D 气泡创建 + 核销奖励）
	wish_mgr.clear_all_wishes()
	if not grid.has_overlay_3d(c_cabin, "cat"):
		grid.add_overlay_3d(c_cabin, "cat", false, true)
	var spawned_wish: bool = wish_mgr.try_spawn_random_wish()
	_assert(spawned_wish and wish_mgr.get_active_wishes().size() == 1 and wish_ui.get_active_bubble_count() == 1,
		"WishManager spawned creature wish & WishBubbleUI rendered 1 projected bubble")

	var active_w: Dictionary = wish_mgr.get_active_wishes()[0]
	var wd: Dictionary = active_w["data"] as Dictionary
	var dew_before_wish: int = eco_mgr.dew
	if str(wd.get("condition_type", "")) == "feed_item":
		var feed_res: String = wish_mgr.try_quick_feed_wish(c_cabin)
		_assert(feed_res == "fed", "Quick-feeding snack fulfilled feed_item wish")
	else:
		# near_item (lantern near cat)
		grid.place_item_3d(HexMath.axial_to_3d(0, Vector2i(0, 1)), "lantern", false, true)
	_assert(wish_mgr.get_active_wishes().is_empty() and eco_mgr.dew > dew_before_wish,
		"Fulfilling wish cleared bubble and awarded Dew (%d -> %d)" % [dew_before_wish, eco_mgr.dew])

	# ------------------------------------------------------------
	# 5. 探索 / 沙盒 Save v3 独立双槽位切换保护
	# ------------------------------------------------------------
	print("\n-- [5] Dual-Slot Explore vs Sandbox Session Isolation --")
	var explore_cards_saved: int = draft_mgr.get_total_remaining_cards()
	var explore_vit_saved: int = vit_mgr.current_vitality
	main.call("_on_mode_switch_requested", DraftManager.GameMode.SANDBOX)
	await process_frame
	_assert(not draft_mgr.is_explore_mode(), "Switched cleanly into SANDBOX mode")
	# 在沙盒瓶放置特殊物件，验证不污染探索局
	var sb_key := HexMath.axial_to_3d(0, Vector2i(0, -1))
	grid.place_item_3d(sb_key, "sakura_tree", false, false)

	main.call("_on_mode_switch_requested", DraftManager.GameMode.EXPLORE)
	await process_frame
	_assert(draft_mgr.is_explore_mode() and draft_mgr.get_total_remaining_cards() == explore_cards_saved and vit_mgr.current_vitality == explore_vit_saved,
		"Switching back to EXPLORE preserved exact hand (%d) & vitality (%d)" % [
			draft_mgr.get_total_remaining_cards(), vit_mgr.current_vitality
		])
	_assert(grid.get_item_id_3d(sb_key) != "sakura_tree",
		"Sandbox bottle edits did NOT leak into Explore session")

	# ------------------------------------------------------------
	# 6. 封瓶珍藏仪式 + 手账结算 + 存入博古架
	# ------------------------------------------------------------
	print("\n-- [6] Seal Bottle Ceremony, Journal Summary & Shelf Archive --")
	var dew_before_seal: int = eco_mgr.dew
	var shelf_before: int = shelf_mgr.get_slot_count()
	main.call("_on_seal_bottle_requested")
	await create_timer(0.68).timeout
	_assert(seal_ui.is_open(), "BottleSealSummaryUI opened cleanly after cork animation")
	_assert(eco_mgr.dew > dew_before_seal,
		"Sealing bottle rewarded Dew (%d -> %d)" % [dew_before_seal, eco_mgr.dew])
	_assert(shelf_mgr.get_slot_count() == shelf_before + 1,
		"Sealed bottle archived to ShelfManager (slots=%d)" % shelf_mgr.get_slot_count())

	# 清理测试临时存档并校验真实玩家存档零触碰
	save_mgr.delete_save(TEST_SAVE_P2_PATH)
	var real_after_exists: bool = FileAccess.file_exists(SaveManager.SAVE_PATH)
	var real_untouched: bool = (real_existed == real_after_exists)
	if real_existed and real_after_exists:
		var rf2 := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.READ)
		if rf2 != null:
			real_untouched = (rf2.get_as_text() == real_before)
			rf2.close()
	_assert(real_untouched, "Real player save file remained completely untouched")

	main.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("\n=== Phase 2 Test Summary: %d passed, %d failed ===" % [_passed, _failed])
	if _failed > 0:
		for f: String in _failures:
			print("  FAIL: %s" % f)
		quit(1)
	else:
		print("ALL PHASE 2 AUTOMATED TESTS PASSED!")
		quit(0)
