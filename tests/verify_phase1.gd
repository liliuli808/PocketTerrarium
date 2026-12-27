extends SceneTree

## 《掌中生态瓶》终极统一版 Phase 1 自动化集成测试脚本
## 覆盖：
## 1. 终极 6 份 JSON 数据完整性（32 物件 / 14 生态反应 / 4 瓶型）与地表层托盘过滤
## 2. GridManager R=4 (61 格) GPU Instancing 批处理与 19 -> 37 -> 61 螺旋破雾扩圈 + 瓶身/镜头缩放
## 3. 隐藏网格自然融合（常态 Alpha=0、PLACE 模式淡入 Alpha=0.45、落位 0.3s 淡出、1.06 地形缩放、同海拔连续水面桥、自然物件有机微偏移）
## 4. ElevationHydroSystem：soil/rock 堆高 0~3 层、高处放水保留海拔并生成动态瀑布 + 下游 100% 润湿 + 两段式铲除（先清物件保留高度、再点降海拔）
## 5. JarCameraRig 双指缩放/PC 滚轮缩放与限幅平移 + RaycastSelector 3D 拾取
## 6. SaveManager v3 持久化与 v1 旧存档自动迁移 + 隔离保护真实玩家存档

const TEST_SAVE_V3_PATH: String = "user://test_phase1_v3_save.json"
const TEST_SAVE_V1_MIGRATE_PATH: String = "user://test_phase1_v1_legacy.json"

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
	print("=== Pocket Terrarium Phase 1 Automated Verification Suite ===")

	# 保护真实存档不被测试触碰
	var real_existed: bool = FileAccess.file_exists(SaveManager.SAVE_PATH)
	var real_before: String = ""
	if real_existed:
		var rf := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.READ)
		if rf != null:
			real_before = rf.get_as_text()
			rf.close()

	for tmp_p: String in [TEST_SAVE_V3_PATH, TEST_SAVE_V1_MIGRATE_PATH]:
		if FileAccess.file_exists(tmp_p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_p))

	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(packed != null, "Load res://scenes/main.tscn")
	if packed == null:
		_finish()
		return

	var main: Node3D = packed.instantiate() as Node3D
	_assert(main != null, "Instantiate Main scene")
	main.set("custom_save_path", TEST_SAVE_V3_PATH)
	root.add_child(main)
	await process_frame
	await physics_frame

	var item_db: ItemDatabase = main.get_node("ItemDatabase") as ItemDatabase
	var grid: GridManager = main.get_node("GridManager") as GridManager
	var jar: TerrariumJar = main.get_node("TerrariumJar") as TerrariumJar
	var exp_mgr: ExpansionManager = main.get_node("ExpansionManager") as ExpansionManager
	var hydro: ElevationHydroSystem = main.get_node("ElevationHydroSystem") as ElevationHydroSystem
	var rx_engine: ReactionEngine = main.get_node("ReactionEngine") as ReactionEngine
	var save_mgr: SaveManager = main.get_node("SaveManager") as SaveManager
	var atmo: AtmosphereManager = main.get_node("AtmosphereManager") as AtmosphereManager
	var cam_rig: JarCameraRig = main.get_node("JarCameraRig") as JarCameraRig
	var ray: RaycastSelector = main.get_node("RaycastSelector") as RaycastSelector
	var top_bar: TopBarUI = main.get_node("UIRoot/TopBarUI") as TopBarUI
	var dock: BottomDockUI = main.get_node("UIRoot/BottomDockUI") as BottomDockUI
	var draft_mgr: DraftManager = main.get_node_or_null("DraftManager") as DraftManager
	if draft_mgr != null:
		draft_mgr.set_game_mode(DraftManager.GameMode.SANDBOX)

	# ------------------------------------------------------------
	# 1. 终极 6 份 JSON 数据 & 地表托盘过滤
	# ------------------------------------------------------------
	print("\n-- [1] Unified Data & Layer-0 Dock Filtering --")
	_assert(item_db.is_loaded() and item_db.get_all_items().size() == 48,
		"ItemDatabase loaded all 48 catalog items (got %d)" % item_db.get_all_items().size())
	_assert(item_db.get_placeable_items(GridManager.LAYER_SURFACE).size() == 37,
		"Surface layer has 37 placeable catalog items (got %d)" % item_db.get_placeable_items(GridManager.LAYER_SURFACE).size())
	_assert(rx_engine.is_loaded() and rx_engine.get_total_count() == 14,
		"ReactionEngine loaded all 14 unified reactions (got %d)" % rx_engine.get_total_count())
	_assert(grid.get_all_bottles().size() == 4 and grid.current_bottle_id == "grand_jar",
		"GridManager loaded 4 bottles and defaults to 'grand_jar'")
	_assert(dock.get_active_mode() == BottomDockUI.ToolMode.INTERACT,
		"Startup defaults to INTERACT mode (pure hidden-grid viewing)")

	# ------------------------------------------------------------
	# 2. 61 格 GPU Instancing 批处理 & 19 -> 37 -> 61 扩圈
	# ------------------------------------------------------------
	print("\n-- [2] 61-Tile GPU Instancing & Expansion (19 -> 37 -> 61) --")
	_assert(grid.get_all_coords().size() == 61, "GridManager generated 61 surface hex coords (R=4)")
	_assert(grid.get_unlocked_surface_count() == 19 and grid.unlocked_radius == 2,
		"Initial unlocked surface is 19 tiles (R=2)")
	_assert(grid.get_surface_multimesh_count() == 4,
		"GPU Instancing active: 4 MultiMeshInstance3D batches (soil, top, mist, grid overlay)")

	_assert(exp_mgr.expand_to_radius(3, false), "ExpansionManager expands R=2 -> R=3")
	_assert(grid.get_unlocked_surface_count() == 37 and grid.unlocked_radius == 3,
		"Unlocked surface count is 37 at R=3")
	_assert(is_equal_approx(jar.get_expansion_scale(), 1.38),
		"TerrariumJar scaled to 1.38 for R=3 (got %.2f)" % jar.get_expansion_scale())

	_assert(exp_mgr.expand_to_radius(4, false), "ExpansionManager expands R=3 -> R=4")
	_assert(grid.get_unlocked_surface_count() == 61 and grid.unlocked_radius == 4,
		"Unlocked surface count is 61 at R=4")
	_assert(is_equal_approx(jar.get_expansion_scale(), 1.76),
		"TerrariumJar scaled to 1.76 for R=4 (got %.2f)" % jar.get_expansion_scale())
	_assert(is_equal_approx(cam_rig.get_target_distance(), 35.5),
		"JarCameraRig adjusted target distance to 35.5 for R=4")

	exp_mgr.reset_to_initial_radius(false)
	_assert(grid.get_unlocked_surface_count() == 19 and is_equal_approx(jar.get_expansion_scale(), 1.0),
		"ExpansionManager reset_to_initial_radius restores R=2 (19 tiles) & jar scale 1.0")

	# ------------------------------------------------------------
	# 3. 隐藏网格自然融合（按需显格 / 1.06 融合 / 连续水桥 / 有机微偏移）
	# ------------------------------------------------------------
	print("\n-- [3] Hidden Grid & Seamless Natural Fusion --")
	_assert(grid.get_placement_grid_alpha() <= 0.005,
		"Placement grid starts completely hidden (Alpha = 0)")

	dock.select_item("pine")
	await create_timer(0.28).timeout
	_assert(grid.get_placement_grid_alpha() >= 0.40,
		"Selecting item in PLACE mode fades in soft cream grid (alpha=%.2f)" % grid.get_placement_grid_alpha())

	# 通过主场景点击放置在 (0,0)，验证落位后 0.3s 自动淡出且自然物件挂有有机微偏移
	var center_key := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i.ZERO)
	ray.select_tile_3d(center_key)
	await create_timer(0.38).timeout
	_assert(grid.get_item_id_3d(center_key) == "pine", "Placed pine at (0,0)")
	_assert(grid.get_placement_grid_alpha() <= 0.02,
		"Placement grid auto-faded out within 0.3s after placement (alpha=%.2f)" % grid.get_placement_grid_alpha())

	var pine_anchor: Node3D = grid.get_item_anchor_3d(center_key)
	var pine_vis: Node3D = pine_anchor.get_child(0) as Node3D if pine_anchor.get_child_count() > 0 else null
	_assert(pine_vis != null and bool(pine_vis.get_meta("organic_jitter_applied", false)),
		"Natural item (pine) received organic micro-jitter (yaw/scale/XZ offset)")

	# 连续水体无缝衔接桥：同海拔相邻 2 格 water 必须生成 1 座水面衔接桥
	grid.clear_all(false, false, false, true)
	var w1 := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 0))
	var w2 := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(1, 0))
	grid.place_item_3d(w1, "water", false, false)
	grid.place_item_3d(w2, "water", false, false)
	_assert(grid.get_water_bridge_count() == 1,
		"Adjacent same-elevation water tiles fuse with 1 seamless water bridge (got %d)" % grid.get_water_bridge_count())

	# ------------------------------------------------------------
	# 4. 立体堆高 (0~3)、高处瀑布润湿与两段式铲除
	# ------------------------------------------------------------
	print("\n-- [4] Elevation Stacking (0..3), Dynamic Waterfall & Two-Step Dig --")
	grid.clear_all(false, false, false, true)
	rx_engine.clear_pending_queue()

	var hill_k := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 0))
	var low_k := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(1, 0))
	grid.set_moisture_3d(low_k, 30.0)

	# 放置 soil 并连续堆高 3 次至海拔 3，第 4 次触顶返回 false
	_assert(grid.place_item_3d(hill_k, "soil", false, true), "Placed base soil at (0,0)")
	_assert(hydro.try_raise_terrain_if_same(hill_k, "soil") and grid.get_elevation_3d(hill_k) == 1,
		"Stacked soil to elevation 1")
	_assert(hydro.try_raise_terrain_if_same(hill_k, "soil") and grid.get_elevation_3d(hill_k) == 2,
		"Stacked soil to elevation 2")
	_assert(hydro.try_raise_terrain_if_same(hill_k, "soil") and grid.get_elevation_3d(hill_k) == 3,
		"Stacked soil to max elevation 3")
	_assert(not hydro.try_raise_terrain_if_same(hill_k, "soil") and grid.get_elevation_3d(hill_k) == 3,
		"Elevation capped at MAX_ELEVATION = 3")

	# 山顶放水：必须保留海拔 3，且向周围 6 个低格生成 6 条动态瀑布并润湿下方至 100%
	_assert(grid.place_item_3d(hill_k, "water", false, true), "Placed water on elevation-3 hilltop")
	_assert(grid.get_elevation_3d(hill_k) == 3, "Placing water on elevated tile preserves elevation = 3")
	_assert(hydro.get_waterfall_count() == 6,
		"Elevated water at (0,0) spawns 6 waterfalls to lower neighbors (got %d)" % hydro.get_waterfall_count())
	_assert(is_equal_approx(grid.get_moisture_3d(low_k), 100.0),
		"Waterfall continuously hydrates downstream neighbor to 100%% (got %.1f)" % grid.get_moisture_3d(low_k))

	# 两段式铲除：第 1 次清掉 water 但保留海拔 3（且瀑布消失），第 2 次将空山坡挖低至海拔 2
	var dig1: String = hydro.try_dig_or_clear_3d(hill_k, false)
	_assert(dig1 == "cleared_item" and grid.get_item_id_3d(hill_k).is_empty() and grid.get_elevation_3d(hill_k) == 3,
		"Two-step dig #1 clears item while preserving hill elevation 3")
	_assert(hydro.get_waterfall_count() == 0, "Waterfalls cleaned up after clearing source water")

	var dig2: String = hydro.try_dig_or_clear_3d(hill_k, false)
	_assert(dig2 == "lowered_elevation" and grid.get_elevation_3d(hill_k) == 2,
		"Two-step dig #2 lowers empty hill elevation 3 -> 2")

	# ------------------------------------------------------------
	# 5. 相机缩放/限幅平移 & 3D 射线拾取
	# ------------------------------------------------------------
	print("\n-- [5] Camera Zoom/Pan Bounds & 3D Raycast --")
	var dist_before: float = cam_rig.get_camera_distance()
	cam_rig.apply_zoom_delta(-4.0, true)
	_assert(cam_rig.get_camera_distance() < dist_before,
		"JarCameraRig zoom-in reduces distance (%.1f -> %.1f)" % [dist_before, cam_rig.get_camera_distance()])
	cam_rig.apply_zoom_delta(-999.0, true)
	_assert(is_equal_approx(cam_rig.get_camera_distance(), cam_rig.min_zoom_distance),
		"JarCameraRig clamps min zoom distance")
	cam_rig.apply_screen_pan_delta(Vector2(5000.0, 5000.0), true)
	var pan_len_xz: float = Vector2(cam_rig.get_pan_offset().x, cam_rig.get_pan_offset().z).length()
	_assert(pan_len_xz <= cam_rig.max_pan_horizontal * 2.05,
		"JarCameraRig pan offset stays clamped within bounds (len=%.2f)" % pan_len_xz)
	cam_rig.reset_pan(false)
	cam_rig.set_recommended_distance(21.8, false)
	await physics_frame

	var center_screen: Vector2 = cam_rig.camera.unproject_position(grid.get_tile_world_top_3d(hill_k) + Vector3(0.0, -0.08, 0.0))
	var hit: Dictionary = ray.raycast_tile_at_screen_pos(center_screen)
	_assert(bool(hit.get("hit", false)) and (hit.get("key") as Vector3i) == hill_k,
		"RaycastSelector 3D accurately picks surface key L0(0,0)")

	# ------------------------------------------------------------
	# 6. ReactionEngine 规则过滤（含水豚叠加条件） & SaveManager v3 / v1 迁移
	# ------------------------------------------------------------
	print("\n-- [6] ReactionEngine 3D & SaveManager v3 + v1 Migration --")
	grid.clear_all(false, false, false, true)
	rx_engine.clear_pending_queue()
	rx_engine.set_unlocked_ids([])

	# 放置 water + campfire + sakura_tree -> 级联 steam -> capybara
	var k_water := HexMath.axial_to_3d(0, Vector2i(0, 0))
	var k_fire := HexMath.axial_to_3d(0, Vector2i(1, 0))
	var k_sakura := HexMath.axial_to_3d(0, Vector2i(0, 1))
	grid.place_item_3d(k_water, "water", false, true)
	grid.place_item_3d(k_sakura, "sakura_tree", false, true)
	grid.place_item_3d(k_fire, "campfire", false, true)
	await create_timer(1.1).timeout
	_assert(grid.has_overlay_3d(k_water, "steam") and grid.has_overlay_3d(k_water, "capybara"),
		"ReactionEngine cascades water+campfire->steam + sakura_tree->capybara")

	# 扩圈到 R=3 并堆高保存为 Save v3
	exp_mgr.expand_to_radius(3, false)
	var outer_k := HexMath.axial_to_3d(0, Vector2i(3, 0))
	grid.set_elevation_3d(outer_k, 2, false)
	grid.place_item_3d(outer_k, "water", false, false)
	_assert(save_mgr.save_game(grid, rx_engine, TEST_SAVE_V3_PATH, AtmosphereManager.Mood.GOLDEN_SUNSET, {"active_mode": "sandbox"}),
		"SaveManager saved v3 payload cleanly")

	# 验证写入的 JSON 确实为 save_version == 3 且含 sandbox_session 与 explore_session
	var f_v3 := FileAccess.open(TEST_SAVE_V3_PATH, FileAccess.READ)
	var v3_dict: Dictionary = JSON.parse_string(f_v3.get_as_text()) as Dictionary
	f_v3.close()
	_assert(int(v3_dict.get("save_version", 0)) == 3 and v3_dict.has("sandbox_session") and v3_dict.has("explore_session"),
		"Saved JSON uses save_version = 3 with isolated sandbox_session & explore_session")

	# 重置后读档（重置期间先暂停主场景自动落盘，避免空棋盘覆盖刚保存的 TEST_SAVE_V3_PATH）
	main.set("disable_persistence", true)
	exp_mgr.reset_to_initial_radius(false)
	grid.clear_all(false, false, false, true)
	atmo.set_mood(AtmosphereManager.Mood.SUNNY_AFTERNOON, true)
	_assert(save_mgr.load_game(grid, rx_engine, TEST_SAVE_V3_PATH, atmo, {"expansion_manager": exp_mgr}),
		"SaveManager loaded v3 save")
	main.set("disable_persistence", false)
	_assert(grid.unlocked_radius == 3 and grid.get_unlocked_surface_count() == 37,
		"Reload restored unlocked_radius = 3 (37 tiles)")
	_assert(grid.get_elevation_3d(outer_k) == 2 and grid.get_item_id_3d(outer_k) == "water",
		"Reload restored elevated outer-ring tile at L0(3,0) elev=2")
	_assert(atmo.get_current_mood() == AtmosphereManager.Mood.GOLDEN_SUNSET,
		"Reload restored GOLDEN_SUNSET mood")

	# 模拟 v1 旧存档（无 layer / elevation / moisture / overgrowth 等字段），验证自动迁移至 v3
	var f_v1 := FileAccess.open(TEST_SAVE_V1_MIGRATE_PATH, FileAccess.WRITE)
	f_v1.store_string(JSON.stringify({
		"version": 1,
		"atmosphere_mood": 2,
		"cells": [
			{"q": 0, "r": 0, "item_id": "cabin", "overlays": ["cat"]},
			{"q": 1, "r": 0, "item_id": "campfire", "overlays": []},
		],
		"unlocked_codex_ids": ["rx_cozy_cat"],
	}))
	f_v1.close()

	_assert(save_mgr.load_game(grid, rx_engine, TEST_SAVE_V1_MIGRATE_PATH, atmo, {"expansion_manager": exp_mgr}),
		"SaveManager automatically migrated and loaded legacy v1 save")
	var migrated_cell: Dictionary = grid.get_cell_state_3d(HexMath.axial_to_3d(0, Vector2i(0, 0)))
	_assert(int(migrated_cell["layer"]) == 0 and int(migrated_cell["elevation"]) == 0 and is_equal_approx(float(migrated_cell["moisture"]), 50.0) and bool(migrated_cell["is_unlocked"]),
		"Migrated v1 tile has complete default v3 fields (layer=0, elev=0, moisture=50, is_unlocked=true)")
	_assert(grid.get_item_id(Vector2i(0, 0)) == "cabin" and grid.has_overlay(Vector2i(0, 0), "cat"),
		"Migrated v1 cell preserved cabin + cat overlay")
	_assert(rx_engine.is_unlocked("rx_cozy_cat") and atmo.get_current_mood() == AtmosphereManager.Mood.STARRY_RAIN,
		"Migrated v1 save preserved unlocked codex & STARRY_RAIN mood")

	# 清理测试临时文件并校验真实玩家存档完全未动
	save_mgr.delete_save(TEST_SAVE_V3_PATH)
	save_mgr.delete_save(TEST_SAVE_V1_MIGRATE_PATH)

	var real_after_exists: bool = FileAccess.file_exists(SaveManager.SAVE_PATH)
	var real_untouched: bool = (real_existed == real_after_exists)
	if real_existed and real_after_exists:
		var rf2 := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.READ)
		if rf2 != null:
			real_untouched = (rf2.get_as_text() == real_before)
			rf2.close()
	_assert(real_untouched, "Real player save file remained completely untouched")

	# 验证 TopBarUI 调试扩圈按钮存在
	_assert(top_bar.find_child("Btn_DebugExpand", true, false) != null,
		"TopBarUI has Phase 1 temporary Debug Expand button")

	main.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("\n=== Phase 1 Test Summary: %d passed, %d failed ===" % [_passed, _failed])
	if _failed > 0:
		for f: String in _failures:
			print("  FAIL: %s" % f)
		quit(1)
	else:
		print("ALL PHASE 1 AUTOMATED TESTS PASSED!")
		quit(0)
