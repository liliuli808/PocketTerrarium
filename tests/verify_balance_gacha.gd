extends SceneTree

## 《掌中生态瓶》数值体系 · 植物成长 · 挂机产泡 · 抽卡三选一 自动化验证
## 覆盖：
## 1. 47 件全品类图鉴数据源切换（catalog_items.json）与旧 id 兼容
## 2. BalanceConfig 数值常量（成长阶段缩放/产泡倍率、15 倍浇水、300 秒催熟露、星级倍率、满星返还）
## 3. PlantGrowthSystem 三段成长、视觉缩放、喷壶按住 15 倍速催熟、祝福加成、催熟露、黄金星露雨
## 4. IdleBubbleSystem 产泡公式（基础×阶段×星级×局部光环×全瓶光环×事件倍率）、昼夜、空投、离线结算
## 5. BubbleSwipeCollector 一指滑屏线段收取、上升音阶连击、暴击双倍
## 6. GachaDraftSystem 三卡池切换、每日免费 3 抽、抽卡券、露珠阶梯价、五连 9 折、首抽 R+/第 3 抽动物/SR/SSR 保底、
##    重复自动升星与满星返还、肉鸽祝福升级生效、存档持久化
## 7. GachaModalUI 开关、卡池标签切换、单抽三选一、五连一键挑选、汇总

const TEST_SAVE_PATH: String = "user://test_balance_gacha_save.json"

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


func _approx(a: float, b: float, eps: float = 0.05) -> bool:
	return absf(a - b) <= eps


func _rank(rarity: String) -> int:
	return int(GachaDraftSystem.RARITY_RANK.get(rarity, 0))


func _fresh_gacha_state(overrides: Dictionary = {}) -> Dictionary:
	var base: Dictionary = {
		"owned_items": {},
		"blessing_levels": {},
		"free_tickets": 0,
		"daily_free_used": 3,
		"daily_date": Time.get_date_string_from_system(),
		"total_pulls": 100,
		"pulls_since_sr": 0,
		"pulls_since_ssr": 0,
		"banner_pull_counts": {},
		"active_banner_id": "banner_forest_mix",
	}
	for k_var: Variant in overrides.keys():
		base[k_var] = overrides[k_var]
	return base


func _max_rank_in(offers: Array) -> int:
	var m: int = 0
	for o_var: Variant in offers:
		if o_var is Dictionary:
			m = maxi(m, _rank(str((o_var as Dictionary).get("rarity", "N"))))
	return m


func _has_category(offers: Array, category: String) -> bool:
	for o_var: Variant in offers:
		if o_var is Dictionary and str((o_var as Dictionary).get("category", "")) == category:
			return true
	return false


func _finish() -> void:
	print("\n=== Balance & Gacha Test Summary: %d passed, %d failed ===" % [_passed, _failed])
	if _failed > 0:
		for f: String in _failures:
			print("  FAIL: %s" % f)
		quit(1)
	else:
		print("ALL BALANCE & GACHA AUTOMATED TESTS PASSED!")
		quit(0)


func _run_all_tests() -> void:
	print("=== Pocket Terrarium Balance / Growth / Bubble / Gacha Verification ===")

	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))

	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(packed != null, "Load res://scenes/main.tscn")
	if packed == null:
		_finish()
		return

	var main: Node3D = packed.instantiate() as Node3D
	main.set("custom_save_path", TEST_SAVE_PATH)
	root.add_child(main)
	await process_frame
	await physics_frame

	var item_db: ItemDatabase = main.get_node("ItemDatabase") as ItemDatabase
	var grid: GridManager = main.get_node("GridManager") as GridManager
	var eco: EconomyManager = main.get_node("EconomyManager") as EconomyManager
	var draft_mgr: DraftManager = main.get_node("DraftManager") as DraftManager
	var gacha: GachaDraftSystem = main.get_node("GachaDraftSystem") as GachaDraftSystem
	var growth: PlantGrowthSystem = main.get_node("PlantGrowthSystem") as PlantGrowthSystem
	var idle: IdleBubbleSystem = main.get_node("IdleBubbleSystem") as IdleBubbleSystem
	var collector: BubbleSwipeCollector = main.get_node("UIRoot/BubbleSwipeCollector") as BubbleSwipeCollector
	var gacha_ui: GachaModalUI = main.get_node("UIRoot/GachaModalUI") as GachaModalUI
	var top_bar: TopBarUI = main.get_node("UIRoot/TopBarUI") as TopBarUI
	var watering_tool: WateringCanTool = main.get_node("WateringCanTool") as WateringCanTool
	var tool_ctrl: ToolController = main.get_node("ToolController") as ToolController
	var save_mgr: SaveManager = main.get_node("SaveManager") as SaveManager
	var rx_engine: ReactionEngine = main.get_node("ReactionEngine") as ReactionEngine
	var atmo: AtmosphereManager = main.get_node("AtmosphereManager") as AtmosphereManager

	draft_mgr.set_game_mode(DraftManager.GameMode.SANDBOX)
	grid.clear_all(false, false, false, true)
	eco.add_dew(200000)

	# ------------------------------------------------------------
	# 1. 47 件图鉴数据源
	# ------------------------------------------------------------
	print("\n-- [1] Catalog Data Source (48 items) --")
	var all_items: Array[Dictionary] = item_db.get_all_items()
	_assert(all_items.size() == 48, "ItemDatabase loaded 48 catalog items (got %d)" % all_items.size())
	var cat_counts: Dictionary = {}
	for it: Dictionary in all_items:
		var c: String = str(it.get("category", ""))
		cat_counts[c] = int(cat_counts.get(c, 0)) + 1
	_assert(int(cat_counts.get("plant", 0)) == 14 and int(cat_counts.get("building", 0)) == 13 and int(cat_counts.get("animal", 0)) == 13 and int(cat_counts.get("terrain", 0)) == 5 and int(cat_counts.get("consumable", 0)) == 3,
		"Category counts = 14 plant / 13 building / 13 animal / 5 terrain / 3 consumable")
	_assert(item_db.has_item("lush_grass") and item_db.is_legacy_item("lush_grass"), "Legacy id lush_grass remains resolvable for old reactions")
	_assert(item_db.get_placeable_items(GridManager.LAYER_SURFACE).size() == 37, "Surface placeable catalog items = 37")
	var placeable_total: int = item_db.get_placeable_items(-999).size()
	_assert(placeable_total == 45, "Total placeable catalog items = 45 (48 - 3 consumables), got %d" % placeable_total)
	_assert(item_db.get_placeable_items(GridManager.LAYER_UNDERGROUND).size() > 0 and item_db.get_placeable_items(GridManager.LAYER_SKY).size() > 0,
		"Underground and Sky layers expose their own placeable items")
	var pine_data: Dictionary = item_db.get_item("pine")
	_assert(str(pine_data.get("desc", "")) == str(pine_data.get("description", "x")) and not str(pine_data.get("desc", "")).is_empty(),
		"Catalog 'desc' is aliased to legacy 'description'")
	_assert(_approx(float(pine_data.get("grow_to_stage1_sec", 0.0)), 30.0) and _approx(float(pine_data.get("grow_to_stage2_sec", 0.0)), 90.0),
		"pine grow_to_stage1_sec=30, grow_to_stage2_sec=90")
	_assert(item_db.get_item_rarity("star_rose") == "SSR" and item_db.get_item_rarity("clover") == "N", "get_item_rarity resolves catalog rarity")

	# ------------------------------------------------------------
	# 2. BalanceConfig 常量
	# ------------------------------------------------------------
	print("\n-- [2] BalanceConfig Constants --")
	_assert(_approx(BalanceConfig.get_stage_visual_scale(0), 0.45) and _approx(BalanceConfig.get_stage_visual_scale(1), 0.75) and _approx(BalanceConfig.get_stage_visual_scale(2), 1.0),
		"Stage visual scales = 0.45 / 0.75 / 1.00")
	_assert(_approx(BalanceConfig.get_stage_bubble_mult(0), 0.00) and _approx(BalanceConfig.get_stage_bubble_mult(1), 0.00) and _approx(BalanceConfig.get_stage_bubble_mult(2), 1.00),
		"Stage bubble multipliers = 0.00 / 0.00 / 1.00 (mature plants only)")
	_assert(_approx(BalanceConfig.get_watering_accel_sec_per_sec(), 15.0), "Watering acceleration = 15.0 sec growth per sec")
	_assert(_approx(BalanceConfig.get_growth_potion_reduce_sec(), 300.0), "growth_potion reduces 300 sec")
	_assert(_approx(BalanceConfig.get_star_mult(1), 1.0) and _approx(BalanceConfig.get_star_mult(2), 1.4) and _approx(BalanceConfig.get_star_mult(3), 1.9) and _approx(BalanceConfig.get_star_mult(4), 2.6) and _approx(BalanceConfig.get_star_mult(5), 3.5),
		"Star multipliers = 1.0 / 1.4 / 1.9 / 2.6 / 3.5")
	_assert(BalanceConfig.get_max_star_duplicate_refund("N") == 80 and BalanceConfig.get_max_star_duplicate_refund("R") == 200 and BalanceConfig.get_max_star_duplicate_refund("SR") == 500 and BalanceConfig.get_max_star_duplicate_refund("SSR") == 1500,
		"Max-star duplicate refunds = N80 / R200 / SR500 / SSR1500")

	# ------------------------------------------------------------
	# 3. PlantGrowthSystem
	# ------------------------------------------------------------
	print("\n-- [3] PlantGrowthSystem Three-Stage Growth & Acceleration --")
	gacha.reset_state()
	gacha.set_active_banner("banner_forest_mix")

	var stage_events: Array = []
	var matured_events: Array = []
	growth.plant_stage_changed.connect(func(key: Vector3i, item_id: String, old_s: int, new_s: int) -> void:
		stage_events.append([key, item_id, old_s, new_s]))
	growth.plant_matured.connect(func(key: Vector3i, item_id: String) -> void:
		matured_events.append([key, item_id]))

	var k_pine: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 0))
	var k_rock: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(-1, 0))
	grid.place_item_3d(k_pine, "pine", false, true)
	grid.place_item_3d(k_rock, "rock", false, false)
	_assert(growth.has_plant(k_pine) and not growth.has_plant(k_rock), "PlantGrowthSystem tracks planted pine, ignores rock")
	_assert(growth.get_stage(k_pine) == PlantGrowthSystem.STAGE_SEEDLING, "Freshly planted pine starts at Stage 0 (seedling)")
	_assert(growth.get_stage(k_rock) == PlantGrowthSystem.STAGE_MATURE and _approx(growth.get_stage_bubble_mult(k_rock), 1.0), "Non-plant tiles count as mature with 1.0x bubble mult")
	var pine_visual: Node3D = grid.get_item_anchor_3d(k_pine).get_child(0) as Node3D
	_assert(pine_visual != null and _approx(pine_visual.scale.x, 0.45, 0.01), "Seedling visual scale = 0.45 (got %.2f)" % (pine_visual.scale.x if pine_visual != null else -1.0))

	var e0: float = growth.get_elapsed(k_pine)
	growth.advance_time(30.0 - e0 - 0.5)
	_assert(growth.get_stage(k_pine) == PlantGrowthSystem.STAGE_SEEDLING and _approx(growth.get_elapsed(k_pine), 29.5, 0.1), "At 29.5s pine is still seedling")
	growth.advance_time(1.0)
	_assert(growth.get_stage(k_pine) == PlantGrowthSystem.STAGE_GROWING, "At >=30s pine advances to Stage 1 (growing)")
	_assert(pine_visual != null and _approx(pine_visual.scale.x, 0.75, 0.01), "Growing visual scale = 0.75")
	_assert(_approx(growth.get_stage_bubble_mult(k_pine), 0.0), "Growing stage bubble mult = 0.0 (waits until mature)")
	growth.advance_time(60.0)
	_assert(growth.get_stage(k_pine) == PlantGrowthSystem.STAGE_MATURE, "At >=90s pine reaches Stage 2 (mature)")
	_assert(pine_visual != null and _approx(pine_visual.scale.x, 1.0, 0.01), "Mature visual scale = 1.0")
	_assert(stage_events.size() == 2 and matured_events.size() == 1, "Stage change (2) and mature (1) signals fired")
	_assert(_approx(growth.get_remaining_sec(k_pine), 0.0), "Mature plant remaining time = 0")
	_assert(_approx(growth.get_stage_progress(k_pine), 1.0), "Mature plant stage progress = 1.0")

	# 喷壶按住 15 倍速 + 润泽喷雾祝福
	var k_ginkgo: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(1, 0))
	grid.place_item_3d(k_ginkgo, "golden_ginkgo", false, true)
	var ge0: float = growth.get_elapsed(k_ginkgo)
	var accel_plain: float = growth.accelerate_watering(k_ginkgo, 1.0)
	_assert(_approx(accel_plain, 15.0, 0.01), "Watering 1s advances growth by 15s without blessing (got %.2f)" % accel_plain)
	gacha.grant_blessing("bless_water_splash")
	_assert(_approx(gacha.get_blessing_value("water_splash_boost"), 0.3, 0.001), "Blessing water_splash_boost Lv.1 = +30%")
	var accel_blessed: float = growth.accelerate_watering(k_ginkgo, 2.0)
	_assert(_approx(accel_blessed, 15.0 * 1.3 * 2.0, 0.01), "Watering 2s with blessing advances %.1fs (got %.2f)" % [15.0 * 1.3 * 2.0, accel_blessed])
	var before_hold: float = growth.get_elapsed(k_ginkgo)
	watering_tool.begin_hold(k_ginkgo)
	_assert(watering_tool.is_holding() and watering_tool.get_held_key() == k_ginkgo, "WateringCanTool begins hold on target tile")
	watering_tool._process(1.0)
	_assert(_approx(growth.get_elapsed(k_ginkgo) - before_hold, 19.5, 0.05), "Holding watering can for 1s adds 19.5s growth (15 x 1.3)")
	watering_tool.end_hold()
	_assert(not watering_tool.is_holding(), "WateringCanTool stops hold on release")
	tool_ctrl.set_active_tool(ToolController.ToolType.WATERING_CAN)
	watering_tool.begin_hold(k_ginkgo)
	tool_ctrl.set_active_tool(ToolController.ToolType.NONE)
	_assert(not watering_tool.is_holding(), "Switching tool ends watering hold")

	# 魔法催熟露 -300 秒（探索模式消耗 1 张手牌）
	draft_mgr.set_game_mode(DraftManager.GameMode.EXPLORE)
	draft_mgr.reset_starting_hand()
	_assert(draft_mgr.get_item_count("growth_potion") == 0, "Fresh explore hand has no growth_potion")
	_assert(not growth.use_growth_potion(k_ginkgo), "Cannot use growth_potion without owning one")
	draft_mgr.add_item("growth_potion", 1)
	var gp_before: float = growth.get_elapsed(k_ginkgo)
	_assert(growth.use_growth_potion(k_ginkgo), "growth_potion consumed and applied")
	_assert(_approx(growth.get_elapsed(k_ginkgo) - gp_before, 300.0, 0.1), "growth_potion advances growth by 300s (got %.1f)" % (growth.get_elapsed(k_ginkgo) - gp_before))
	_assert(draft_mgr.get_item_count("growth_potion") == 0, "growth_potion count decremented 1 -> 0")
	draft_mgr.set_game_mode(DraftManager.GameMode.SANDBOX)
	growth.accelerate_growth(k_ginkgo, 99999.0)
	_assert(growth.get_stage(k_ginkgo) == PlantGrowthSystem.STAGE_MATURE and _approx(growth.get_elapsed(k_ginkgo), 900.0), "Growth clamps at grow_to_stage2_sec (900s)")
	_assert(not growth.use_growth_potion(k_ginkgo), "Cannot use growth_potion on mature plant")
	_assert(growth.get_elapsed(k_ginkgo) >= ge0, "Growth progress monotonic")

	# 黄金星露雨：浇水概率触发、全瓶成长翻倍
	gacha.grant_blessing("bless_golden_rain")
	_assert(_approx(gacha.get_blessing_value("golden_rain_frenzy"), 1.0, 0.001), "SSR blessing golden_rain_frenzy Lv.1 = 1.0")
	var k_clover: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, -1))
	grid.place_item_3d(k_clover, "clover", false, true)
	var ce0: float = growth.get_elapsed(k_clover)
	growth.advance_time(5.0)
	_assert(_approx(growth.get_elapsed(k_clover) - ce0, 5.0, 0.1), "Normal advance_time adds 1x growth")
	var rain_events: Array = []
	growth.golden_rain_triggered.connect(func(d: float) -> void: rain_events.append(d))
	growth.trigger_golden_rain(30.0)
	_assert(growth.is_golden_rain_active() and _approx(growth.get_golden_rain_remaining(), 30.0, 0.1) and rain_events.size() == 1, "Golden rain active for 30s and signal emitted")
	var ce1: float = growth.get_elapsed(k_clover)
	growth.advance_time(5.0)
	_assert(_approx(growth.get_elapsed(k_clover) - ce1, 10.0, 0.1), "During golden rain growth speed is x2 (5s -> 10s growth)")
	growth.advance_time(25.5)
	_assert(not growth.is_golden_rain_active(), "Golden rain expires after 30s")
	gacha.grant_blessing("bless_golden_rain")
	gacha.grant_blessing("bless_golden_rain")
	_assert(gacha.get_blessing_level_by_key("golden_rain_frenzy") == 3, "golden_rain_frenzy stacked to Lv.3")
	growth.set_rng_seed(777)
	var rolled: bool = growth.roll_golden_rain(100.0)
	_assert(rolled and growth.is_golden_rain_active(), "Watering roll at Lv.3 with 100s window triggers golden rain (18%%/s)")
	growth.advance_time(31.0)
	_assert(not growth.is_golden_rain_active(), "Golden rain from roll expires")
	gacha.reset_state()

	# 清理植物，进入产泡测试
	grid.clear_all(false, false, false, true)
	await process_frame

	# ------------------------------------------------------------
	# 4. IdleBubbleSystem 产泡公式
	# ------------------------------------------------------------
	print("\n-- [4] IdleBubbleSystem Production Formula --")
	idle.set_mood(AtmosphereManager.Mood.SUNNY_AFTERNOON)
	idle.set_event_boost(1.0, 0.0)
	gacha.reset_state()
	gacha.set_active_banner("banner_forest_mix")

	var k_c: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 0))
	var k_fence: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(1, 0))
	var k_lantern: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 1))
	var k_rose: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 2))
	grid.place_item_3d(k_c, "clover", false, true)
	idle.recompute_rates()
	var clover_base: float = float(item_db.get_item("clover").get("base_dew_per_min", 6.0))
	var r_seed: float = idle.get_tile_rate(k_c)
	_assert(_approx(r_seed, 0.0, 0.01), "Seedling clover rate = 0.0 before mature (got %.3f)" % r_seed)

	collector.clear_bubbles()
	growth.accelerate_growth(k_c, 30.0)
	_assert(growth.get_stage(k_c) == PlantGrowthSystem.STAGE_MATURE, "Clover matured instantly for formula test")
	_assert(collector.get_bubble_count() >= 1 and collector.has_tile_bubble(k_c), "Maturing clover immediately condenses its first bloom dewdrop")
	collector.clear_bubbles()
	idle.recompute_rates()
	var r_mature: float = idle.get_tile_rate(k_c)
	_assert(_approx(r_mature, clover_base * 1.0, 0.01), "Mature clover rate = base x 1.0 (got %.3f)" % r_mature)

	# 重复升星：★2 = 1.4x
	gacha.grant_item("clover")
	_assert(gacha.get_star("clover") == 1, "First clover grant is ★1")
	gacha.grant_item("clover")
	_assert(gacha.get_star("clover") == 2, "Duplicate clover auto star-up to ★2")
	idle.recompute_rates()
	var r_star2: float = idle.get_tile_rate(k_c)
	_assert(_approx(r_star2, clover_base * 1.4, 0.01), "★2 clover rate = base x 1.4 (got %.3f)" % r_star2)
	var bd_star2: Dictionary = idle.get_tile_breakdown(k_c)
	_assert(int(bd_star2.get("star", 0)) == 2 and _approx(float(bd_star2.get("star_mult", 0.0)), 1.4, 0.001), "Breakdown reports star=2, star_mult=1.4")

	# 相邻光环：木栅栏 adjacent_dew_percent +0.05
	grid.place_item_3d(k_fence, "wood_fence", false, false)
	idle.recompute_rates()
	var r_adj: float = idle.get_tile_rate(k_c)
	_assert(_approx(r_adj, clover_base * 1.4 * 1.05, 0.01), "Adjacent wood fence adds +5%% local aura (got %.3f)" % r_adj)
	var bd_adj: Dictionary = idle.get_tile_breakdown(k_c)
	_assert(_approx(float(bd_adj.get("local_aura", 0.0)), 0.05, 0.001), "Breakdown local_aura = 0.05")

	# 全瓶光环：星光玫瑰 global_dew_percent +0.15
	grid.place_item_3d(k_rose, "star_rose", false, false)
	idle.recompute_rates()
	var r_global: float = idle.get_tile_rate(k_c)
	_assert(_approx(r_global, clover_base * 1.4 * 1.05 * 1.15, 0.01), "Global aura star_rose +15%% multiplies clover rate (got %.3f)" % r_global)

	# 昼夜自光环：石灯笼 night_bonus +0.40
	grid.place_item_3d(k_lantern, "lantern", false, false)
	var lantern_base: float = float(item_db.get_item("lantern").get("base_dew_per_min", 10.0))
	idle.set_mood(AtmosphereManager.Mood.SUNNY_AFTERNOON)
	idle.recompute_rates()
	# 灯笼同时与木栅栏相邻 (+5% 局部光环)
	var lantern_day: float = idle.get_tile_rate(k_lantern)
	_assert(_approx(lantern_day, lantern_base * 1.05 * 1.15, 0.01), "Lantern daytime rate = %.1f x fence 1.05 x global 1.15 (got %.3f)" % [lantern_base, lantern_day])
	idle.set_mood(AtmosphereManager.Mood.STARRY_RAIN)
	idle.recompute_rates()
	var lantern_night: float = idle.get_tile_rate(k_lantern)
	_assert(_approx(lantern_night, lantern_base * (1.0 + 0.4 + 0.05) * 1.15, 0.01), "Lantern at STARRY_RAIN adds +40%% night_bonus into local aura (got %.3f)" % lantern_night)
	idle.set_mood(AtmosphereManager.Mood.GOLDEN_SUNSET)
	idle.recompute_rates()
	var r_sunset: float = idle.get_tile_rate(k_c)
	_assert(_approx(r_sunset, r_global, 0.01), "Non-sunset-bonus plant unaffected by GOLDEN_SUNSET")
	idle.set_mood(AtmosphereManager.Mood.SUNNY_AFTERNOON)
	idle.recompute_rates()

	# 事件倍率 ×3
	var r_before_evt: float = idle.get_tile_rate(k_c)
	idle.set_event_boost(3.0, 30.0)
	idle.recompute_rates()
	var r_evt: float = idle.get_tile_rate(k_c)
	_assert(_approx(r_evt, r_before_evt * 3.0, 0.01), "Event boost x3 multiplies all tile rates (got %.3f)" % r_evt)
	idle.set_event_boost(1.0, 0.0)
	idle.recompute_rates()
	_assert(_approx(idle.get_tile_rate(k_c), r_before_evt, 0.01), "Event boost reset restores base rate")

	# ★5 上限倍率 3.5x 与满星返还 N+80
	gacha.grant_item("clover", 3)
	_assert(gacha.get_star("clover") == 5, "Clover stacked to ★5")
	idle.recompute_rates()
	_assert(_approx(idle.get_tile_rate(k_c), clover_base * 3.5 * 1.05 * 1.15, 0.02), "★5 clover rate uses 3.5x star multiplier")
	var dew_before_refund: int = eco.dew
	var max_res: Dictionary = gacha.grant_item("clover")
	_assert(bool(max_res.get("maxed", false)) and int(max_res.get("refund_dew", 0)) == 80 and eco.dew == dew_before_refund + 80,
		"Max-star clover duplicate refunds +80 dew")

	# 离线挂机：上限 / 效率 / 结算
	_assert(_approx(idle.get_offline_cap_hours(), 4.0, 0.001) and _approx(idle.get_offline_efficiency(), 0.85, 0.001), "Offline defaults: cap 4h, efficiency 85%")
	var k_cabin: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(-1, 0))
	grid.place_item_3d(k_cabin, "cabin", false, false)
	_assert(_approx(idle.get_offline_cap_hours(), 5.0, 0.001), "Cabin aura extends offline cap 4h -> 5h")
	gacha.grant_blessing("bless_offline_jar")
	_assert(_approx(idle.get_offline_cap_hours(), 7.0, 0.001) and _approx(idle.get_offline_efficiency(), 1.10, 0.001),
		"Blessing offline_cap_and_rate Lv.1: cap 7h, efficiency 110%")
	idle.recompute_rates()
	var total_rate: float = idle.get_total_dew_per_min()
	var expected_gain: int = int(floorf(total_rate * 60.0 * 1.10))
	var expected_capped: int = int(floorf(total_rate * (7.0 * 60.0) * 1.10))
	_assert(idle.compute_offline_gain(3600.0) == expected_gain, "compute_offline_gain(1h) = rate x 60min x 1.10 (got %d)" % idle.compute_offline_gain(3600.0))
	_assert(idle.compute_offline_gain(999999.0) == expected_capped, "compute_offline_gain caps at 7h")
	_assert(idle.harvest_offline(30.0) == 0, "Offline harvest skipped when away < 60s")
	var dew_before_offline: int = eco.dew
	var offline_gain: int = idle.harvest_offline(3600.0)
	_assert(offline_gain == expected_gain and eco.dew == dew_before_offline + expected_gain, "Offline harvest adds %d dew to economy" % offline_gain)
	gacha.reset_state()

	# 金色热气球空投
	var k_balloon: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, -2))
	grid.place_item_3d(k_balloon, "mini_balloon", false, false)
	idle.recompute_rates()
	collector.clear_bubbles()
	var airdrop_spawned: int = idle.trigger_airdrop_now()
	_assert(airdrop_spawned == 1 and collector.get_bubble_count() == 1, "mini_balloon trigger_airdrop_now spawns 1 golden bubble")
	if collector.get_bubble_amounts().size() > 0:
		_assert(collector.get_bubble_amounts()[0] == 60, "Airdrop golden bubble carries 60 dew")
	collector.clear_bubbles()

	# ------------------------------------------------------------
	# 5. BubbleSwipeCollector
	# ------------------------------------------------------------
	print("\n-- [5] BubbleSwipeCollector Swipe & Rising Scale --")
	grid.clear_all(false, false, false, true)
	idle.enabled = false
	collector.clear_bubbles()
	collector.set_rng_seed(42)
	collector.reset_chain()
	var collect_events: Array = []
	collector.bubble_collected.connect(func(pos: Vector2, amount: int, chain_index: int, is_crit: bool) -> void:
		collect_events.append({"pos": pos, "amount": amount, "chain": chain_index, "crit": is_crit}))
	_assert(collector.spawn_bubble(Vector2(200.0, 420.0), 5) and collector.spawn_bubble(Vector2(270.0, 420.0), 7) and collector.spawn_bubble(Vector2(600.0, 900.0), 11),
		"Spawned 3 bubbles at screen positions")
	_assert(collector.get_bubble_count() == 3, "Bubble count = 3")
	_assert(collector.get_bubble_amounts() == [5, 7, 11], "Bubble amounts preserved [5, 7, 11]")
	var dew_before_swipe: int = eco.dew
	var hit_count: int = collector.collect_bubbles_along_segment(Vector2(150.0, 420.0), Vector2(320.0, 420.0))
	_assert(hit_count == 2, "One-finger swipe segment collected 2 bubbles on path (got %d)" % hit_count)
	_assert(collector.get_bubble_count() == 1, "Far bubble not on segment remains")
	_assert(eco.dew == dew_before_swipe + 12, "Collected 5 + 7 = 12 dew")
	_assert(collector.get_chain_count() == 1 and collector.get_last_note_index() == 1, "Two consecutive collects chain 0 -> 1 (rising scale note index 1)")
	_assert(collect_events.size() == 2 and int(collect_events[0]["chain"]) == 0 and int(collect_events[1]["chain"]) == 1, "bubble_collected emits rising chain indices 0, 1")
	# 快速连续收取第 3 颗 -> 音阶继续上升到索引 2
	var hit3: int = collector.collect_at_point(Vector2(600.0, 900.0))
	_assert(hit3 == 1 and collector.get_last_note_index() == 2 and collector.get_chain_count() == 2, "Third collect in window rises to note index 2")
	# 音阶封顶在 16 个音内
	for i: int in range(20):
		collector.spawn_bubble(Vector2(300.0 + float(i) * 5.0, 500.0), 1)
		collector.collect_at_point(Vector2(300.0 + float(i) * 5.0, 500.0))
	_assert(collector.get_last_note_index() == collector.SCALE_FREQS.size() - 1, "Rising scale clamps at top note index %d" % (collector.SCALE_FREQS.size() - 1))
	collector.reset_chain()
	_assert(collector.get_chain_count() == 0 and collector.get_last_note_index() == -1, "reset_chain clears chain and note index")

	# 祝福：晨露暴击（5 级 = 100% 暴击双倍）
	collector.clear_bubbles()
	gacha.reset_state()
	_assert(not gacha.is_owned("clover"), "reset_state clears owned items")
	for i: int in range(5):
		gacha.grant_blessing("bless_bubble_crit")
	_assert(_approx(gacha.get_blessing_value("bubble_crit_chance"), 1.0, 0.001), "bubble_crit_chance Lv.5 = 100%")
	collector.spawn_bubble(Vector2(360.0, 640.0), 9)
	var dew_before_crit: int = eco.dew
	collector.collect_at_point(Vector2(360.0, 640.0))
	_assert(eco.dew == dew_before_crit + 18, "Crit doubles collected bubble 9 -> 18 dew")
	_assert(collect_events.size() > 0 and bool(collect_events[collect_events.size() - 1]["crit"]), "bubble_collected flagged is_crit = true")
	collector.set_collection_enabled(false)
	_assert(not collector.collection_enabled, "Photo-mode style disable turns off swipe input")
	collector.set_collection_enabled(true)

	# 新增 v2 露珠机制断言：单格合并长大 + 静置 18s 零损失自动入账
	collector.clear_bubbles()
	var k_merge: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 0))
	_assert(collector.spawn_tile_bubble(k_merge, Vector2(360.0, 560.0), 6, false), "Spawned 3D tile-anchored dewdrop (+6)")
	_assert(collector.spawn_tile_bubble(k_merge, Vector2(360.0, 560.0), 9, false), "Same tile condenses into existing dewdrop instead of duplicating")
	_assert(collector.get_bubble_count() == 1 and collector.get_bubble_amounts() == [15], "Merged tile dewdrop stays 1 bubble with summed amount 15")
	var auto_events: Array = []
	collector.bubble_auto_absorbed.connect(func(_p: Vector2, amt: int) -> void:
		auto_events.append(amt))
	var dew_before_auto: int = eco.dew
	collector._process(BubbleSwipeCollector.AUTO_ABSORB_AFTER_SEC + 0.5)
	_assert(collector.get_bubble_count() == 0 and eco.dew == dew_before_auto + 15 and auto_events == [15],
		"Uncollected dewdrop gently auto-absorbs after 18s with 0%% loss (+15 dew)")

	gacha.reset_state()
	collector.clear_bubbles()
	idle.enabled = true

	# ------------------------------------------------------------
	# 6. GachaDraftSystem
	# ------------------------------------------------------------
	print("\n-- [6] GachaDraftSystem Banners, Pity, Star-Up & Blessings --")
	_assert(gacha.is_loaded() and gacha.get_banners().size() == 3, "Loaded 3 themed banners")
	_assert(gacha.get_blessings().size() == 5, "Loaded 5 blessing cards")
	var banner_ids: Array[String] = []
	for b: Dictionary in gacha.get_banners():
		banner_ids.append(str(b.get("id", "")))
	_assert(banner_ids.has("banner_forest_mix") and banner_ids.has("banner_botany_greenhouse") and banner_ids.has("banner_pet_footprint"), "Banner ids match 3 themed pools")
	_assert(gacha.set_active_banner("banner_botany_greenhouse") and gacha.get_active_banner_id() == "banner_botany_greenhouse", "Switched active banner to botany greenhouse")
	_assert(not gacha.set_active_banner("banner_unknown"), "Unknown banner rejected")

	# 每日免费 3 抽 -> 抽卡券 -> 露珠阶梯价
	gacha.reset_state()
	gacha.set_active_banner("banner_forest_mix")
	gacha.set_rng_seed(20260101)
	_assert(gacha.get_daily_free_remaining() == 3 and gacha.get_daily_free_limit() == 3, "Daily free pulls start at 3/3")
	_assert(gacha.get_free_tickets() == 1, "Starting free tickets = 1")
	_assert(str(gacha.get_pull_plan("banner_forest_mix", 1).get("method", "")) == "daily_free", "First single pull uses daily free")

	# 抽 1：首抽必 R+
	var p1: Dictionary = gacha.start_pull("banner_forest_mix", 1)
	_assert(bool(p1.get("ok", false)) and str(p1.get("method", "")) == "daily_free" and int(p1.get("cost_dew", -1)) == 0, "Pull #1 started via daily free (0 dew)")
	_assert(gacha.get_daily_free_remaining() == 2, "Daily free remaining 3 -> 2")
	var off1: Array[Dictionary] = gacha.get_current_offers()
	_assert(off1.size() == 3, "Pull offers exactly 3 gift boxes")
	_assert(_max_rank_in(off1) >= _rank("R"), "First pull guarantees at least one R+ offer")
	var pick1: Dictionary = gacha.pick_offer(0)
	_assert(bool(pick1.get("ok", false)) and not bool(pick1.get("has_more", true)) and not gacha.has_active_session(), "Picking 1 of 3 completes single pull")
	var results1: Array = pick1.get("results", []) as Array
	_assert(results1.size() == 1, "Single pull result list has 1 entry")
	var granted_ok: bool = (str(pick1.get("kind", "")) == "blessing" and gacha.get_blessing_level(str(pick1.get("id", ""))) == 1) or (str(pick1.get("kind", "")) == "item" and gacha.is_owned(str(pick1.get("id", ""))))
	_assert(granted_ok, "Picked offer granted to collection (item owned or blessing learned)")
	_assert(gacha.get_pity_state().total_pulls == 1, "Pity total_pulls = 1")

	# 抽 2：每日免费
	var p2: Dictionary = gacha.start_pull("banner_forest_mix", 1)
	_assert(bool(p2.get("ok", false)) and str(p2.get("method", "")) == "daily_free", "Pull #2 uses daily free")
	gacha.pick_offer(1)
	_assert(gacha.get_daily_free_remaining() == 1, "Daily free remaining 2 -> 1")

	# 抽 3：每日免费 + 必现萌宠
	var p3: Dictionary = gacha.start_pull("banner_forest_mix", 1)
	_assert(bool(p3.get("ok", false)) and str(p3.get("method", "")) == "daily_free", "Pull #3 uses last daily free")
	var off3: Array[Dictionary] = gacha.get_current_offers()
	_assert(_has_category(off3, "animal"), "Pull #3 guarantees an animal offer")
	gacha.pick_offer(0)
	_assert(gacha.get_daily_free_remaining() == 0, "Daily free exhausted 3/3")

	# 抽 4：优先消耗抽卡券
	_assert(str(gacha.get_pull_plan("banner_forest_mix", 1).get("method", "")) == "ticket", "After daily free, single pull uses free ticket")
	var p4: Dictionary = gacha.start_pull("banner_forest_mix", 1)
	_assert(bool(p4.get("ok", false)) and str(p4.get("method", "")) == "ticket", "Pull #4 paid by ticket")
	gacha.pick_offer(2)
	_assert(gacha.get_free_tickets() == 0, "Free tickets 1 -> 0")

	# 抽 5：露珠阶梯价 80 + 15*4 = 140
	var plan5: Dictionary = gacha.get_pull_plan("banner_forest_mix", 1)
	_assert(str(plan5.get("method", "")) == "dew" and int(plan5.get("cost_dew", 0)) == 140, "5th pull dew cost ramps to 140 (80 + 15x4), got %d" % int(plan5.get("cost_dew", 0)))
	var dew_before_p5: int = eco.dew
	var p5: Dictionary = gacha.start_pull("banner_forest_mix", 1)
	_assert(bool(p5.get("ok", false)) and str(p5.get("method", "")) == "dew" and int(p5.get("cost_dew", 0)) == 140, "Pull #5 paid 140 dew")
	_assert(eco.dew == dew_before_p5 - 140, "Dew deducted by 140")
	gacha.pick_offer(0)
	_assert(gacha.get_banner_pull_count("banner_forest_mix") == 5, "Banner pull counter = 5")
	_assert(gacha.get_single_cost("banner_forest_mix") == 155, "Next single cost 80 + 15x5 = 155")

	# SR 保底：距上次 SR 已 4 抽 -> 第 5 抽必出 SR+
	gacha.import_state(_fresh_gacha_state({"free_tickets": 10, "pulls_since_sr": 4, "pulls_since_ssr": 0}))
	var psr: Dictionary = gacha.start_pull("banner_forest_mix", 1)
	_assert(bool(psr.get("ok", false)), "SR pity pull started")
	var off_sr: Array[Dictionary] = gacha.get_current_offers()
	_assert(_max_rank_in(off_sr) >= _rank("SR"), "SR pity: 5th pull since last SR guarantees SR+ offer")
	gacha.cancel_session()

	# SSR 保底：距上次 SSR 已 14 抽 -> 第 15 抽必出 SSR
	gacha.import_state(_fresh_gacha_state({"free_tickets": 10, "pulls_since_sr": 0, "pulls_since_ssr": 14}))
	var pssr: Dictionary = gacha.start_pull("banner_forest_mix", 1)
	_assert(bool(pssr.get("ok", false)), "SSR pity pull started")
	var off_ssr: Array[Dictionary] = gacha.get_current_offers()
	_assert(_max_rank_in(off_ssr) >= _rank("SSR"), "SSR pity: 15th pull since last SSR guarantees SSR offer")
	_assert(gacha.get_pity_state().pulls_until_ssr <= 15, "Pity state exposes pulls_until_ssr")
	gacha.cancel_session()

	# 五连抽 9 折 + 保底 R+ + 一键挑选
	gacha.import_state(_fresh_gacha_state({"free_tickets": 0, "total_pulls": 100, "banner_pull_counts": {}}))
	gacha.set_rng_seed(777)
	_assert(gacha.get_cost_for_pulls("banner_forest_mix", 5) == 550, "Raw 5-pull cost = 80+95+110+125+140 = 550")
	_assert(gacha.get_five_pull_cost("banner_forest_mix") == 495 and _approx(gacha.get_five_pull_discount(), 0.9), "Five-pull cost 550 x 0.9 = 495")
	var dew_before_5: int = eco.dew
	var p5x: Dictionary = gacha.start_pull("banner_forest_mix", 5)
	_assert(bool(p5x.get("ok", false)) and str(p5x.get("method", "")) == "dew" and int(p5x.get("cost_dew", 0)) == 495, "Five-pull charged 495 dew (10% discount)")
	_assert(eco.dew == dew_before_5 - 495, "Dew deducted by 495")
	var groups5: Array = p5x.get("groups", []) as Array
	_assert(groups5.size() == 5, "Five-pull generated 5 groups")
	var any_r_plus: bool = false
	for g_var: Variant in groups5:
		var g: Array = g_var as Array
		_assert(g.size() == 3, "Each group contains 3 offers")
		if _max_rank_in(g) >= _rank("R"):
			any_r_plus = true
	_assert(any_r_plus, "Five-pull guarantees at least one group with R+ offer")
	_assert(gacha.get_session_total_groups() == 5, "Session exposes 5 total groups")
	var picked_count: int = 0
	for gi: int in range(5):
		var cur_offers: Array[Dictionary] = gacha.get_current_offers()
		var expected_max: int = _max_rank_in(cur_offers)
		var pick_res: Dictionary = gacha.pick_best_current()
		_assert(bool(pick_res.get("ok", false)), "Quick-pick group %d succeeded" % (gi + 1))
		_assert(_rank(str(pick_res.get("rarity", "N"))) == expected_max, "Quick-pick group %d picked highest rarity (rank %d)" % [gi + 1, expected_max])
		if gi < 4:
			_assert(bool(pick_res.get("has_more", false)) and gacha.has_active_session(), "Group %d advances to next group" % (gi + 1))
		else:
			_assert(not bool(pick_res.get("has_more", true)) and not gacha.has_active_session(), "5th pick finishes five-pull session")
			var all5: Array = pick_res.get("results", []) as Array
			_assert(all5.size() == 5, "Five-pull finished with 5 picked results")
		picked_count += 1
	_assert(picked_count == 5 and gacha.get_pity_state().total_pulls == 105, "Five-pull advanced total_pulls 100 -> 105")

	# 卡池主题限制
	gacha.import_state(_fresh_gacha_state({"free_tickets": 5, "active_banner_id": "banner_botany_greenhouse"}))
	gacha.set_rng_seed(31)
	var pb: Dictionary = gacha.start_pull("banner_botany_greenhouse", 5)
	_assert(bool(pb.get("ok", false)) and str(pb.get("method", "")) == "ticket", "Botany five-pull paid by 5 tickets")
	_assert(gacha.get_free_tickets() == 0, "Five tickets consumed")
	var botany_ok: bool = true
	for g_var2: Variant in (pb.get("groups", []) as Array):
		for o_var: Variant in (g_var2 as Array):
			var cat: String = str((o_var as Dictionary).get("category", ""))
			if not (cat in ["plant", "building", "consumable"]):
				botany_ok = false
	_assert(botany_ok, "Botany banner offers only plant/building/consumable")
	gacha.cancel_session()

	gacha.import_state(_fresh_gacha_state({"free_tickets": 5, "active_banner_id": "banner_pet_footprint"}))
	gacha.set_rng_seed(32)
	var pp: Dictionary = gacha.start_pull("banner_pet_footprint", 5)
	_assert(bool(pp.get("ok", false)), "Pet banner five-pull started")
	var pet_ok: bool = true
	for g_var3: Variant in (pp.get("groups", []) as Array):
		for o_var2: Variant in (g_var3 as Array):
			var cat2: String = str((o_var2 as Dictionary).get("category", ""))
			if not (cat2 in ["animal", "consumable"]):
				pet_ok = false
	_assert(pet_ok, "Pet banner offers only animal/consumable")
	gacha.cancel_session()

	# 第 3 抽必现萌宠（即使当前池是园艺温室）
	gacha.import_state(_fresh_gacha_state({"free_tickets": 3, "total_pulls": 2, "active_banner_id": "banner_botany_greenhouse"}))
	var p3a: Dictionary = gacha.start_pull("banner_botany_greenhouse", 1)
	_assert(bool(p3a.get("ok", false)) and _has_category(gacha.get_current_offers(), "animal"), "3rd global pull guarantees an animal even in botany banner")
	gacha.cancel_session()

	# 重复自动升星 + 满星返还（N/R/SR/SSR）
	gacha.reset_state()
	var g_clover1: Dictionary = gacha.grant_item("clover")
	_assert(bool(g_clover1.get("is_new", false)) and int(g_clover1.get("new_star", 0)) == 1 and gacha.get_star("clover") == 1, "First clover is NEW at ★1")
	var g_clover5: Dictionary = gacha.grant_item("clover", 4)
	_assert(bool(g_clover5.get("star_up", false)) and int(g_clover5.get("new_star", 0)) == 5 and gacha.get_star("clover") == 5, "Duplicates auto star-up clover to ★5")
	var refund_tests: Array = [["clover", 80], ["glow_mushroom", 200], ["flower_pink", 500], ["golden_ginkgo", 1500]]
	for rt_var: Variant in refund_tests:
		var rt: Array = rt_var as Array
		var iid: String = str(rt[0])
		var expected_refund: int = int(rt[1])
		gacha.grant_item(iid, 5)
		_assert(gacha.get_star(iid) == 5, "%s stacked to ★5" % iid)
		var dew_b: int = eco.dew
		var r_max: Dictionary = gacha.grant_item(iid)
		_assert(bool(r_max.get("maxed", false)) and int(r_max.get("refund_dew", 0)) == expected_refund and eco.dew == dew_b + expected_refund,
			"Max-star %s duplicate refunds +%d dew" % [iid, expected_refund])

	# 祝福升级与生效数值
	gacha.reset_state()
	for card_var: Variant in gacha.get_blessings():
		var card: Dictionary = card_var as Dictionary
		var cid: String = str(card.get("id", ""))
		var key: String = str(card.get("key", ""))
		var res_b: Dictionary = gacha.grant_blessing(cid)
		_assert(bool(res_b.get("ok", false)) and gacha.get_blessing_level(cid) == 1 and _approx(gacha.get_blessing_value(key), float(card.get("value_per_level", 0.0)), 0.0001),
			"Blessing %s Lv.1 value = %s" % [key, str(card.get("value_per_level", 0.0))])
		_assert(gacha.get_blessing_level_by_key(key) == 1, "Blessing lookup by key %s works" % key)
	gacha.reset_state()
	for i: int in range(5):
		gacha.grant_blessing("bless_water_splash")
	_assert(gacha.get_blessing_level("bless_water_splash") == 5 and _approx(gacha.get_blessing_value("water_splash_boost"), 1.5, 0.001), "water_splash_boost Lv.5 = +150%")
	var dew_before_max_bless: int = eco.dew
	var max_bless: Dictionary = gacha.grant_blessing("bless_water_splash")
	_assert(bool(max_bless.get("maxed", false)) and int(max_bless.get("refund_dew", 0)) == 200 and eco.dew == dew_before_max_bless + 200,
		"Max-level R blessing duplicate converts to +200 dew")
	_assert(gacha.get_blessing_level("bless_water_splash") == 5, "Blessing level stays capped at max_level")

	# ------------------------------------------------------------
	# 7. GachaModalUI
	# ------------------------------------------------------------
	print("\n-- [7] GachaModalUI Three-Banner Flip & Pick --")
	await create_timer(0.5).timeout
	var btn_gacha: Button = top_bar.find_child("Btn_Gacha", true, false) as Button
	_assert(btn_gacha != null, "TopBarUI exposes Btn_Gacha gift-box button")
	if btn_gacha != null:
		btn_gacha.pressed.emit()
		await process_frame
		_assert(gacha_ui.is_open(), "Pressing Btn_Gacha opens GachaModalUI")
		_assert(gacha_ui.get_ui_blockers().size() == 1, "Open gacha modal registers full-rect blocker")
		gacha_ui.close_modal()
		_assert(not gacha_ui.is_open(), "close_modal hides GachaModalUI")

	eco.add_dew(100000)
	gacha.import_state(_fresh_gacha_state({"total_pulls": 100, "active_banner_id": "banner_forest_mix"}))
	gacha.set_rng_seed(99)
	gacha_ui.open_modal()
	await process_frame
	_assert(gacha_ui.is_open() and gacha_ui.get_state() == "idle" and gacha_ui.get_card_count() == 3, "GachaModalUI opens idle with 3 flip cards")
	gacha_ui.select_banner("banner_pet_footprint")
	_assert(gacha.get_active_banner_id() == "banner_pet_footprint", "Banner tab switches active banner to pet invitation")
	gacha_ui.select_banner("banner_botany_greenhouse")
	_assert(gacha.get_active_banner_id() == "banner_botany_greenhouse", "Banner tab switches active banner to botany greenhouse")
	gacha_ui.select_banner("banner_forest_mix")

	# 单抽 -> 翻开 -> 三选一 -> 汇总
	var plan_ui_single: Dictionary = gacha.get_pull_plan("banner_forest_mix", 1)
	_assert(str(plan_ui_single.get("method", "")) == "dew" and int(plan_ui_single.get("cost_dew", 0)) == 80, "UI single pull priced at 80 dew")
	gacha_ui.press_single()
	_assert(gacha.has_active_session() and gacha_ui.get_state() == "revealing", "press_single starts session and flips cards")
	await create_timer(0.9).timeout
	_assert(gacha_ui.get_state() == "choosing" and gacha_ui.get_current_offers().size() == 3, "After flip animation UI waits for 3-choose-1")
	gacha_ui.choose_card(1)
	await create_timer(0.8).timeout
	_assert(not gacha.has_active_session() and gacha_ui.get_state() == "summary", "Choosing a card finishes single pull and shows summary")
	_assert(gacha.get_banner_pull_count("banner_forest_mix") == 1, "UI single pull counted on active banner")
	_assert(gacha.get_pity_state().total_pulls == 101, "UI single pull advanced total_pulls to 101")

	# 五连抽 -> 一键挑选 x5 -> 汇总
	var cost5: int = gacha.get_five_pull_cost("banner_forest_mix")
	_assert(cost5 == 563, "UI five-pull price after 1 pull = round((95+110+125+140+155) x 0.9) = 563 (got %d)" % cost5)
	var dew_before_ui_five: int = eco.dew
	gacha_ui.press_five()
	_assert(gacha.has_active_session() and gacha.get_session_total_groups() == 5, "press_five starts 5-group session")
	await create_timer(0.9).timeout
	_assert(gacha_ui.get_state() == "choosing", "Five-pull first group ready to choose")
	for gi: int in range(5):
		gacha_ui.press_quick_pick()
		await create_timer(1.0).timeout
	_assert(not gacha.has_active_session() and gacha_ui.get_state() == "summary", "Quick-pick x5 completes five-pull and shows summary")
	_assert(gacha.get_pity_state().total_pulls == 106, "UI five-pull advanced total_pulls 101 -> 106")
	_assert(gacha.get_banner_pull_count("banner_forest_mix") == 6, "UI five-pull counted 5 more pulls on active banner")
	_assert(eco.dew <= dew_before_ui_five - cost5 + 1500, "Five-pull dew cost %d deducted via UI (refunds aside)" % cost5)
	gacha_ui.close_modal()
	_assert(not gacha_ui.is_open(), "Modal closed after pulls")

	# ------------------------------------------------------------
	# 8. SaveManager 持久化（抽卡收藏/祝福/保底 + 植物成长进度）
	# ------------------------------------------------------------
	print("\n-- [8] SaveManager Persistence for Gacha & Plant Growth --")
	await create_timer(0.6).timeout
	grid.clear_all(false, false, false, true)
	var k_save: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 0))
	grid.place_item_3d(k_save, "pine", false, true)
	growth.accelerate_growth(k_save, 45.0)
	_assert(growth.get_stage(k_save) == PlantGrowthSystem.STAGE_GROWING, "Pine at 45s is Stage 1 before saving")
	gacha.import_state(_fresh_gacha_state({
		"owned_items": {"clover": {"star": 5, "count": 7}, "star_rose": {"star": 2, "count": 2}},
		"blessing_levels": {"bless_water_splash": 2, "bless_offline_jar": 1},
		"free_tickets": 7,
		"total_pulls": 12,
		"pulls_since_sr": 2,
		"pulls_since_ssr": 3,
		"active_banner_id": "banner_botany_greenhouse",
		"banner_pull_counts": {"banner_botany_greenhouse": 4},
	}))
	var extras: Dictionary = main.call("_build_save_managers") as Dictionary
	var saved_ok: bool = save_mgr.save_game(grid, rx_engine, "", AtmosphereManager.Mood.GOLDEN_SUNSET, extras)
	_assert(saved_ok, "SaveManager.save_game wrote save with gacha + plant_growth")
	var save_text: String = ""
	if FileAccess.file_exists(TEST_SAVE_PATH):
		var rf := FileAccess.open(TEST_SAVE_PATH, FileAccess.READ)
		if rf != null:
			save_text = rf.get_as_text()
			rf.close()
	_assert(save_text.find("\"gacha\"") >= 0 and save_text.find("\"plant_growth\"") >= 0, "Save JSON contains gacha and plant_growth sections")

	# 破坏内存状态后重新载入
	gacha.reset_state()
	growth.advance_time(500.0)
	_assert(growth.get_stage(k_save) == PlantGrowthSystem.STAGE_MATURE, "In-memory pine mutated to mature before reload")
	var loaded_ok: bool = save_mgr.load_game(grid, rx_engine, "", atmo, extras)
	_assert(loaded_ok, "SaveManager.load_game restored save")
	_assert(gacha.is_owned("clover") and gacha.get_star("clover") == 5 and gacha.get_star("star_rose") == 2, "Reload restored owned items and star levels")
	_assert(gacha.get_blessing_level_by_key("water_splash_boost") == 2 and gacha.get_blessing_level_by_key("offline_cap_and_rate") == 1, "Reload restored blessing levels")
	_assert(gacha.get_free_tickets() == 7 and gacha.get_pity_state().total_pulls == 12 and gacha.get_pity_state().pulls_since_sr == 2 and gacha.get_pity_state().pulls_since_ssr == 3,
		"Reload restored tickets, total pulls and pity counters")
	_assert(gacha.get_active_banner_id() == "banner_botany_greenhouse" and gacha.get_banner_pull_count("banner_botany_greenhouse") == 4,
		"Reload restored active banner and per-banner pull count")
	_assert(growth.has_plant(k_save) and _approx(growth.get_elapsed(k_save), 45.0, 0.1) and growth.get_stage(k_save) == PlantGrowthSystem.STAGE_GROWING,
		"Reload restored pine growth progress 45s / Stage 1 (got %.1f)" % growth.get_elapsed(k_save))
	var reloaded_visual: Node3D = grid.get_item_anchor_3d(k_save).get_child(0) as Node3D
	_assert(reloaded_visual != null and _approx(reloaded_visual.scale.x, 0.75, 0.01), "Reload re-applied Stage 1 visual scale 0.75")

	# ------------------------------------------------------------
	# 9. 全面回归验收：幼苗缩放防覆写 / 全可摆手牌 / 补齐光环 / 新动物喂食与心愿 / 伴生与挂机进度保留
	# ------------------------------------------------------------
	print("\n-- [9] Audit Regression Checks (Scale, Auras, Animals, Dual-Track Unlock) --")
	# 9.1 放置动效 + 轻点弹跳后幼苗缩放仍保持 0.45，不被 Tween 覆写回 1.0
	grid.clear_all(false, false, false, true)
	var k_scale: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 0))
	grid.place_item_3d(k_scale, "pine", true, true)
	await create_timer(0.42).timeout
	var sc_vis: Node3D = grid.get_item_anchor_3d(k_scale).get_child(0) as Node3D
	_assert(sc_vis != null and _approx(sc_vis.scale.x, 0.45, 0.02),
		"Seedling scale stays 0.45 after animated placement (got %.2f)" % (sc_vis.scale.x if sc_vis else -1.0))
	grid.interact_cell_3d(k_scale)
	await create_timer(0.35).timeout
	_assert(sc_vis != null and _approx(sc_vis.scale.x, 0.45, 0.02),
		"Seedling scale returns to 0.45 after tap bounce (got %.2f)" % (sc_vis.scale.x if sc_vis else -1.0))

	# 9.2 初始手牌全部可摆放（含开心奶龙），且初始露珠对齐 BalanceConfig (100)
	var all_start_placeable: bool = true
	for sid: Variant in DraftManager.STARTING_HAND.keys():
		if not item_db.is_item_placeable(str(sid)):
			all_start_placeable = false
	_assert(all_start_placeable and DraftManager.STARTING_HAND.has("milk_frog"), "All STARTING_HAND items (including milk_frog) are placeable in catalog_items.json")
	_assert(BalanceConfig.get_starting_dew() == 100, "BalanceConfig.get_starting_dew() == 100")

	# 9.3 新接线光环：sky_island 暴击率 / forest_mailbox 冷却缩短 / lavender+bless_visitor_magnet 访客权重 / floating_cloud 跨层加速
	var k_sky: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SKY, Vector2i(0, 0))
	grid.unlock_layer(GridManager.LAYER_SKY)
	grid.place_item_3d(k_sky, "sky_island", false, false)
	var crit_with_sky: float = collector.call("_get_global_crit_chance")
	_assert(crit_with_sky >= 0.149, "sky_island adds +15%% global_crit_chance (got %.2f)" % crit_with_sky)

	var rem_mgr: RandomEventManager = main.get_node("RandomEventManager") as RandomEventManager
	var k_mail: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(1, 0))
	var k_lav: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(-1, 0))
	grid.place_item_3d(k_mail, "forest_mailbox", false, false)
	grid.place_item_3d(k_lav, "lavender", false, false)
	_assert(_approx(rem_mgr.get_event_cooldown_reduction(), 0.20, 0.01), "forest_mailbox reduces random event cooldown by 20%%")
	var v_bonus: Dictionary = rem_mgr.get_visitor_rate_bonus()
	_assert(_approx(float(v_bonus.get("attract", 0.0)), 0.10, 0.01), "lavender adds +10%% visitor attraction rate")

	# 9.4 直接放置的新图鉴动物支持小镊子投喂 + 心愿生成
	var twz: TweezersTool = main.get_node("TweezersTool") as TweezersTool
	var wish_mgr: WishManager = main.get_node("WishManager") as WishManager
	var k_snail: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 1))
	grid.place_item_3d(k_snail, "snail", false, false)
	eco.add_snack("snack_berry", 2)
	var feed_res: Dictionary = twz.apply_at(k_snail, "snack_berry")
	_assert(str(feed_res.get("status", "")) == "fed" and str(feed_res.get("creature_id", "")) == "snail",
		"TweezersTool feeds direct-placed catalog animal (snail)")
	wish_mgr.clear_all_wishes()
	_assert(wish_mgr.try_spawn_random_wish(), "WishManager spawns wishes for direct-placed catalog animals")

	# 9.5 反应伴生生物计入产泡，且 recompute_rates 保留 _pending 进度
	var k_cab: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(1, -1))
	grid.place_item_3d(k_cab, "cabin", false, false)
	idle.recompute_rates()
	var rate_before_cat: float = idle.get_total_dew_per_min()
	idle._pending[k_cab] = 12.5
	grid.add_overlay_3d(k_cab, "cat", false, false)
	idle.recompute_rates()
	_assert(idle.get_total_dew_per_min() > rate_before_cat, "Reaction overlay (cat) contributes to IdleBubbleSystem dew rate")
	_assert(_approx(idle.get_pending_dew(k_cab), 12.5, 0.01), "IdleBubbleSystem.recompute_rates preserves accumulated _pending dew")

	# 9.6 小动物生动自主动作 + 跨邻格漫游 + 点击专属开心反馈验收
	grid.clear_all(false, false, false, true)
	var k_frog: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 0))
	var k_bfly: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(1, 0))
	grid.place_item_3d(k_frog, "frog", false, true)
	grid.place_item_3d(k_bfly, "blue_butterfly", false, true)
	var frog_vis: Node3D = grid.get_item_visual_3d(k_frog)
	var bfly_vis: Node3D = grid.get_item_visual_3d(k_bfly)
	var frog_motion: ItemAmbientMotion = frog_vis.get_node_or_null("AmbientMotion") as ItemAmbientMotion
	var bfly_motion: ItemAmbientMotion = bfly_vis.get_node_or_null("AmbientMotion") as ItemAmbientMotion
	_assert(frog_motion != null and frog_motion.motion_kind == "animal_frog" and frog_motion.is_animal_motion(),
		"Frog uses dedicated animal_frog autonomous motion AI")
	_assert(bfly_motion != null and bfly_motion.motion_kind == "animal_butterfly" and bfly_motion.is_animal_motion(),
		"Blue butterfly uses dedicated animal_butterfly flight AI")
	var bfly_pos0: Vector3 = bfly_motion.get_live_world_position()
	for _step: int in range(30):
		bfly_motion._process(0.1)
		frog_motion._process(0.1)
	var bfly_pos1: Vector3 = bfly_motion.get_live_world_position()
	_assert(bfly_pos0.distance_to(bfly_pos1) > 0.15,
		"Butterfly visibly flies through 3D space (moved %.2f units)" % bfly_pos0.distance_to(bfly_pos1))
	grid.interact_cell_3d(k_frog)
	_assert(frog_motion._state == ItemAmbientMotion.AnimalState.EXCITED,
		"Tapping frog triggers EXCITED joyful reaction animation")

	# 9.7 小动物与附近物件互动 + 小动物互相打招呼回礼验收
	grid.clear_all(false, false, false, true)
	var k_cat_p: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 0))
	var k_fire_p: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(1, 0))
	grid.place_item_3d(k_cat_p, "cat", false, true)
	grid.place_item_3d(k_fire_p, "campfire", false, true)
	var cat_m: ItemAmbientMotion = grid.get_item_visual_3d(k_cat_p).get_node_or_null("AmbientMotion") as ItemAmbientMotion
	_assert(cat_m != null and cat_m.try_start_prop_interaction(),
		"Cat finds nearby campfire and starts prop interaction")
	var cat_act: Dictionary = cat_m.get_active_prop_interaction()
	_assert(str(cat_act.get("act", "")) == "warm_fire" and (cat_act.get("prop_key") as Vector3i) == k_fire_p,
		"Cat next to campfire chooses warm_fire interaction (got %s)" % str(cat_act.get("act", "")))
	for _s: int in range(35):
		cat_m._process(0.1)
	_assert(cat_m._prop_nudge_fired, "Cat reached campfire and fired prop response/VFX")

	# 蓝翼幻蝶飞向邻格花朵悬停采蜜
	grid.clear_all(false, false, false, true)
	var k_bf: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 0))
	var k_fl: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(-1, 0))
	grid.place_item_3d(k_bf, "blue_butterfly", false, true)
	grid.place_item_3d(k_fl, "flower_pink", false, true)
	var bf_m: ItemAmbientMotion = grid.get_item_visual_3d(k_bf).get_node_or_null("AmbientMotion") as ItemAmbientMotion
	_assert(bf_m != null and bf_m.try_start_prop_interaction() and str(bf_m.get_active_prop_interaction().get("act", "")) == "sniff_flower",
		"Blue butterfly flies to nearby flower_pink for sniff_flower nectar interaction")

	# 两只相邻小动物互相打招呼（对方触发回礼）
	grid.clear_all(false, false, false, true)
	var k_sq: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 0))
	var k_hg: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 1))
	grid.place_item_3d(k_sq, "squirrel", false, true)
	grid.place_item_3d(k_hg, "hedgehog", false, true)
	var sq_m: ItemAmbientMotion = grid.get_item_visual_3d(k_sq).get_node_or_null("AmbientMotion") as ItemAmbientMotion
	var hg_m: ItemAmbientMotion = grid.get_item_visual_3d(k_hg).get_node_or_null("AmbientMotion") as ItemAmbientMotion
	_assert(sq_m != null and sq_m.try_start_prop_interaction() and str(sq_m.get_active_prop_interaction().get("act", "")) == "greet_friend",
		"Squirrel initiates greet_friend with adjacent hedgehog")
	for _s2: int in range(30):
		sq_m._process(0.1)
	_assert(hg_m != null and str(hg_m.get_active_prop_interaction().get("act", "")) == "greet_friend",
		"Adjacent hedgehog receives greeting and bows back in greet_friend state")

	# 9.8 全部 12 种小动物真实 Skeleton3D 骨架与四态骨骼动画（Idle/Walk/Interact/Happy）验收
	var all_rigged_ok: bool = true
	var rigged_missing: Array[String] = []
	for aid: String in ["cat", "capybara", "frog", "mole", "star_owl", "snail", "ladybug", "sparrow", "squirrel", "blue_butterfly", "hedgehog", "aurora_deer"]:
		var item_d: Dictionary = item_db.get_item(aid)
		var v_rig: Node3D = ItemVisualFactory.create_item_visual(item_d)
		main.add_child(v_rig)
		var m_rig: ItemAmbientMotion = v_rig.get_node_or_null("AmbientMotion") as ItemAmbientMotion
		var skel_ok: bool = _has_skeleton3d(v_rig) and m_rig != null and m_rig.has_skeletal_rig()
		if not skel_ok:
			all_rigged_ok = false
			rigged_missing.append(aid)
		v_rig.queue_free()
	_assert(all_rigged_ok, "All 12 animals have real Skeleton3D armature & AnimationPlayer rigs (missing=%s)" % str(rigged_missing))
	# 验证状态切换自动切换对应骨骼动画剪辑
	sq_m.trigger_excited(false)
	sq_m._process(0.05)
	_assert(sq_m.get_active_skeletal_clip() == "Happy",
		"Skeletal rig switches smoothly to 'Happy' clip on EXCITED (got %s)" % sq_m.get_active_skeletal_clip())

	_finish()


func _has_skeleton3d(node: Node) -> bool:
	if node is Skeleton3D:
		return (node as Skeleton3D).get_bone_count() >= 5
	for ch: Node in node.get_children():
		if _has_skeleton3d(ch):
			return true
	return false
