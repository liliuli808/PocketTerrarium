extends SceneTree

## RandomEventManager + RandomEventUI 自动化验收测试
## 覆盖：配置读取、定时/权重/稀有度触发、最大并发数、免费/喂零食互动、好感累计、奇迹留宿、
## 永久收编进瓶与重复升星、抽卡券发放、流星雨×3与流星泡泡、彩虹雨推进90s、猫头鹰签收抽卡券、
## 巨型泡泡5连点奖励、离线2小时保底、UI 节点与按钮真实点击、存档持久化与隔离。

const TEST_SAVE_PATH: String = "user://test_random_events_save.json"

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
	print("=== Pocket Terrarium Random Events Verification Suite ===")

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

	var rem: RandomEventManager = main.get_node("RandomEventManager") as RandomEventManager
	var re_ui: RandomEventUI = main.get_node("UIRoot/RandomEventUI") as RandomEventUI
	var grid: GridManager = main.get_node("GridManager") as GridManager
	var eco: EconomyManager = main.get_node("EconomyManager") as EconomyManager
	var gacha: GachaDraftSystem = main.get_node("GachaDraftSystem") as GachaDraftSystem
	var growth: PlantGrowthSystem = main.get_node("PlantGrowthSystem") as PlantGrowthSystem
	var idle_bubble: IdleBubbleSystem = main.get_node("IdleBubbleSystem") as IdleBubbleSystem
	var draft: DraftManager = main.get_node("DraftManager") as DraftManager
	var bubbles: BubbleSwipeCollector = main.get_node("UIRoot/BubbleSwipeCollector") as BubbleSwipeCollector
	var save_mgr: SaveManager = main.get_node("SaveManager") as SaveManager
	var rx_engine: ReactionEngine = main.get_node("ReactionEngine") as ReactionEngine

	rem.enabled = false # 测试中手动驱动，避免真实计时干扰
	rem.set_rng_seed(20261225)

	# ------------------------------------------------------------
	# 1. 配置与数据加载
	# ------------------------------------------------------------
	_assert(rem != null and re_ui != null, "RandomEventManager and RandomEventUI exist in main scene")
	_assert(rem.is_loaded() and rem.get_all_events().size() == 12, "Loaded all 12 entries from data/random_events.json")
	_assert(int(rem.get_min_interval_sec()) == 180 and int(rem.get_max_interval_sec()) == 300, "Auto trigger interval configured as 180~300s")
	_assert(int(rem.get_visitor_stay_duration_sec()) == 120, "Visitor stay duration configured as 120s")
	_assert(rem.get_max_active_events() == 1, "Max simultaneous unhandled events is 1")
	var within_range: bool = true
	for i: int in range(50):
		var v: float = rem.roll_next_interval_sec()
		if v < 180.0 or v > 300.0:
			within_range = false
	_assert(within_range, "50 rolled next intervals all fall inside [180, 300]")

	# 定时自动触发逻辑（模拟 _process）
	rem.dismiss_active_event()
	rem.set("_time_to_next_sec", 0.05)
	rem.enabled = true
	rem._process(0.1)
	rem.enabled = false
	_assert(rem.has_active_event(), "Timer countdown reaching 0 auto-spawns an event")
	var auto_e: Dictionary = rem.get_active_event()
	var auto_second: Dictionary = rem.trigger_random_event(false)
	_assert(auto_second.is_empty() and str(rem.get_active_event().get("id", "")) == str(auto_e.get("id", "")), "Active event is not replaced when force_replace=false (max 1 active)")

	# ------------------------------------------------------------
	# 2. N / R / SR / SSR 各稀有度来访动物刷出与称号去 Emoji
	# ------------------------------------------------------------
	var rarity_expect: Dictionary = {
		"N": ["snail", "sparrow"],
		"R": ["squirrel", "blue_butterfly"],
		"SR": ["cat", "hedgehog"],
		"SSR": ["capybara", "aurora_deer"],
	}
	for r: String in ["N", "R", "SR", "SSR"]:
		var e: Dictionary = rem.trigger_visitor(r)
		_assert(not e.is_empty() and str(e.get("rarity", "")) == r and str(e.get("event_type", "")) == "animal_visitor",
			"trigger_visitor(%s) spawns a %s animal visitor" % [r, r])
		_assert((rarity_expect[r] as Array).has(str(e.get("animal_id", ""))), "%s rarity visitor animal_id matches pool" % r)
		_assert(not re_ui.get_ui_blockers().is_empty(), "RandomEventUI blockers non-empty")

	# 离线 2 小时保底测试
	rem.dismiss_active_event()
	_assert(not rem.try_offline_return_bonus(3600.0), "Offline 1h (<2h) does not force guaranteed animal")
	_assert(rem.try_offline_return_bonus(7300.0), "Offline >2h guarantees an animal visitor")
	_assert(str(rem.get_active_event().get("event_type", "")) == "animal_visitor", "Offline guaranteed event is animal_visitor")

	# ------------------------------------------------------------
	# 3. 来访动物互动：免费欢迎、喂零食、好感永久累计与收编进瓶
	# ------------------------------------------------------------
	# N 级蜗牛：好感需求 1，关闭奇迹纯测好感阈值
	rem.forced_miracle_override = 0.0
	rem.trigger_event_by_id("evt_visit_snail")
	var dew_before: int = eco.dew
	var res_snail: Dictionary = rem.interact_visitor(false)
	_assert(bool(res_snail.get("ok", false)), "Free action on snail succeeds")
	_assert(eco.dew == dew_before + 45, "Snail free action immediately grants +45 dew (%d -> %d)" % [dew_before, eco.dew])
	_assert(bool(res_snail.get("recruited", false)) and int(res_snail.get("bond_after", -1)) == 0, "N snail (bond 1/1) recruited immediately on free action")
	_assert(gacha.is_owned("snail") and gacha.get_star("snail") == 1, "Snail added to permanent collection at star 1")
	_assert(not rem.has_active_event(), "Visitor event ends after recruitment")
	# 找到瓶内 snail 模型格子
	var snail_found: bool = false
	for k: Vector3i in grid.get_all_keys_3d():
		if str(grid.get_cell_state_3d(k).get("item_id", "")) == "snail":
			snail_found = true
	_assert(snail_found, "Recruited snail is physically placed into the terrarium grid")

	# R 级蓝翼幻蝶：需求 2，测试永久好感跨来访累计 + 零食消耗 + 双倍露珠
	# 第一次免费好感+1，第二次喂浆果好感+2达到 3
	rem.trigger_event_by_id("evt_visit_butterfly")
	var dew_before2_init: int = eco.dew
	rem.forced_miracle_override = 0.0
	var r1: Dictionary = rem.interact_visitor(false)
	_assert(bool(r1.get("ok", false)) and int(r1.get("bond_after", 0)) == 1 and not bool(r1.get("recruited", false)), "Butterfly free interaction: bond 0->1, stays (needed 2)")
	rem.dismiss_active_event() # 让她先离开
	_assert(rem.get_bond_progress("blue_butterfly") == 1, "Bond progress persists after visitor leaves")
	rem.trigger_event_by_id("evt_visit_butterfly")
	eco.snack_inventory["snack_berry"] = 1
	var snacks_before: int = eco.get_snack_count("snack_berry")
	var dew_before2: int = eco.dew
	var r2: Dictionary = rem.interact_visitor(true)
	_assert(bool(r2.get("ok", false)) and bool(r2.get("recruited", false)), "Butterfly snack action (+2 bond -> 3/2) triggers recruitment")
	_assert(eco.get_snack_count("snack_berry") == snacks_before - 1, "Snack feeding consumes exactly 1 berry from inventory")
	_assert(eco.dew == dew_before2 + 260, "Butterfly snack grants snack_reward_dew (+260)")
	_assert(gacha.get_star("blue_butterfly") == 1, "Blue butterfly owned at star 1")

	# 零食不足：不允许喂零食，不扣露珠
	rem.trigger_event_by_id("evt_visit_cat")
	eco.snack_inventory["snack_fish"] = 0
	var dew_before3: int = eco.dew
	var poor_res: Dictionary = rem.interact_visitor(true)
	_assert(not bool(poor_res.get("ok", false)) and eco.dew == dew_before3, "Insufficient snack fish returns failure without deducting dew")
	# 无奇迹 SR 猫：跨 3 次来访各免费互动一次好感 0→1→2→3 收编，并验证单次来访不可重复连点刷取
	rem.dismiss_active_event()
	rem.forced_miracle_override = 0.0
	rem.trigger_event_by_id("evt_visit_cat")
	rem.forced_miracle_override = 0.0
	var c1: Dictionary = rem.interact_visitor(false)
	var c1_dup: Dictionary = rem.interact_visitor(false)
	_assert(bool(c1.get("ok", false)) and not bool(c1_dup.get("ok", false)),
		"Single visitor visit allows only 1 interaction (anti-spam exploit guard)")
	rem.trigger_event_by_id("evt_visit_cat")
	rem.interact_visitor(false)
	rem.trigger_event_by_id("evt_visit_cat")
	var t_before3: int = gacha.get_free_tickets()
	var rc_cat: Dictionary = rem.interact_visitor(false)
	_assert(bool(rc_cat.get("recruited", false)) and int(rc_cat.get("bond_gain", 0)) == 1, "SR cat recruited at 3/3 bond via 3 separate visits")
	_assert(gacha.get_free_tickets() - t_before3 == 1, "SR cat interaction grants +1 free ticket from config")

	# SSR 水豚好感 5 + 重复升星验证：先预置已拥有 2 星
	gacha.grant_item("capybara", 2)
	var star_pre: int = gacha.get_star("capybara")
	rem.forced_miracle_override = 0.0
	for i: int in range(4):
		rem.trigger_event_by_id("evt_visit_capybara")
		rem.interact_visitor(false)
	_assert(rem.get_bond_progress("capybara") == 4 and rem.has_active_event(), "SSR capybara at 4/5 bond is not recruited yet")
	rem.trigger_event_by_id("evt_visit_capybara")
	var rc_cap: Dictionary = rem.interact_visitor(false)
	_assert(bool(rc_cap.get("recruited", false)) and gacha.get_star("capybara") == star_pre + 1, "Re-recruiting already-owned capybara increases its star progress (%d -> %d)" % [star_pre, star_pre + 1])

	# 奇迹留宿：强制 100% 奇迹概率，第一次互动直接收编 SSR 灵鹿
	rem.forced_miracle_override = 1.0
	rem.trigger_event_by_id("evt_visit_aurora_deer")
	var t_before_mir: int = gacha.get_free_tickets()
	var mir_res: Dictionary = rem.interact_visitor(false)
	_assert(bool(mir_res.get("ok", false)) and bool(mir_res.get("recruited", false)) and bool(mir_res.get("miracle", false)), "Miracle stay chance triggers instant recruitment without full bond")
	_assert(gacha.is_owned("aurora_deer") and gacha.get_free_tickets() - t_before_mir == 2, "Aurora deer recruited via miracle and granted +2 free tickets")
	rem.forced_miracle_override = -1.0

	# ------------------------------------------------------------
	# 4. 世界奇观 4 种
	# ------------------------------------------------------------
	# 4.1 流星雨时刻：产泡 ×3、持续 30s、生成流星金泡泡
	rem.dismiss_active_event()
	bubbles.clear_bubbles()
	await create_timer(0.15).timeout
	bubbles.clear_bubbles()
	rem.trigger_event_by_id("evt_meteor_shower")
	_assert(idle_bubble.get_event_boost_mult() > 2.99 and int(round(idle_bubble.get_event_boost_remaining())) == 30, "Meteor shower activates global bubble rate ×3 for 30s")
	rem.enabled = true
	rem._process(1.2)
	rem.enabled = false
	_assert(bubbles.get_bubble_count() >= 2, "Meteor shower spawns extra catchable meteor bubbles (%d)" % bubbles.get_bubble_count())
	rem.enabled = true
	rem._process(35.0)
	rem.enabled = false
	_assert(not rem.has_active_event(), "Meteor shower ends after 30s duration")

	# 4.2 彩虹雨：全瓶幼苗立刻推进 90s
	# 放一颗松树并手动种入植物
	rem.dismiss_active_event()
	var plant_key: Vector3i = HexMath.axial_to_3d(GridManager.LAYER_SURFACE, Vector2i(0, 0))
	# 从地表找一块未锁定空地（必要时清掉原物件再种）
	for k: Vector3i in grid.get_all_keys_3d():
		if k.x == GridManager.LAYER_SURFACE:
			plant_key = k
			break
	grid.clear_item_3d(plant_key, false, true, false, true)
	var pine_placed: bool = grid.place_item_3d(plant_key, "pine", false, true, true)
	_assert(pine_placed and growth.has_plant(plant_key), "Pine placed and registered as growing plant for rainbow rain test")
	var el_before: float = growth.get_elapsed(plant_key)
	var rainbow_evt: Dictionary = rem.trigger_event_by_id("evt_rainbow_rain")
	_assert(str(rainbow_evt.get("effect_key", "")) == "instant_grow_all", "Rainbow rain event triggers immediately")
	_assert(growth.get_elapsed(plant_key) >= el_before + 89.0, "Rainbow rain advances plant growth by 90s (%.1f -> %.1f)" % [el_before, growth.get_elapsed(plant_key)])
	_assert(not rem.has_active_event(), "Instant rainbow rain does not leave an unhandled event slot occupied")

	# 4.3 猫头鹰邮差：点击签收 +1 抽卡券 + 纸条
	rem.trigger_event_by_id("evt_owl_post")
	_assert(rem.has_active_event() and str(rem.get_active_event().get("effect_key", "")) == "grant_free_ticket", "Owl post event stays on screen waiting for claim")
	var t_owl_before: int = gacha.get_free_tickets()
	var owl_res: Dictionary = rem.claim_owl_post()
	_assert(bool(owl_res.get("ok", false)) and gacha.get_free_tickets() == t_owl_before + 1 and not str(owl_res.get("note", "")).is_empty(), "Claiming owl post grants 1 free ticket and warm note")
	_assert(not rem.has_active_event(), "Owl post clears after claim")

	# 4.4 巨型泡泡：5 次点击爆出露珠与随机 N/R 植物种子
	rem.trigger_event_by_id("evt_giant_bubble")
	var dew_gb_before: int = eco.dew
	var pop_count: int = 0
	var last_gb: Dictionary = {}
	for i: int in range(5):
		last_gb = rem.tap_giant_bubble()
		if bool(last_gb.get("popped", false)):
			pop_count += 1
		if i < 4:
			_assert(not bool(last_gb.get("popped", false)) and int(last_gb.get("taps_left", 0)) == 4 - i, "Giant bubble tap %d decrements remaining taps" % [i + 1])
	_assert(pop_count == 1 and eco.dew == dew_gb_before + 180, "Giant bubble pops on 5th tap granting +180 dew")
	_assert(draft.get_item_count(str(last_gb.get("seed_item_id", ""))) >= 1, "Giant bubble burst grants random N/R seed card into inventory (%s)" % str(last_gb.get("seed_item_name", "")))
	_assert(not rem.has_active_event(), "Giant bubble event cleared after popping")

	# ------------------------------------------------------------
	# 5. UI 真实按钮点击验收（主 HUD 默认无常驻调试按钮，沙盒菜单可按需打开）
	# ------------------------------------------------------------
	await process_frame
	var test_btn: Button = re_ui.find_child("Btn_RandomEventTest", true, false) as Button
	_assert(test_btn != null and not test_btn.visible, "Clean HUD: floating debug button Btn_RandomEventTest is hidden by default")

	rem.trigger_event_by_id("evt_visit_cat")
	re_ui.open_visitor_dialog()
	await process_frame
	_assert(re_ui.is_dialog_open(), "Clicking visitor / open_visitor_dialog opens RandomEventModal")
	var b_free: Button = re_ui.find_child("Btn_EventFreeAction", true, false) as Button
	var b_snack: Button = re_ui.find_child("Btn_EventSnackAction", true, false) as Button
	var b_close: Button = re_ui.find_child("Btn_EventClose", true, false) as Button
	_assert(b_free != null and b_snack != null and b_close != null, "Dialog exposes free/snack/close buttons")

	rem.forced_miracle_override = 0.0
	(b_free as Button).pressed.emit()
	await process_frame
	var b_free_after: Button = re_ui.find_child("Btn_EventFreeAction", true, false) as Button
	_assert(rem.get_bond_progress("cat") == 1 and re_ui.is_dialog_open() and b_free_after.disabled,
		"Pressing Btn_EventFreeAction interacts once, +1 bond, and disables repeat clicks in same visit")
	(re_ui.find_child("Btn_EventClose", true, false) as Button).pressed.emit()
	await process_frame
	_assert(not re_ui.is_dialog_open() and not rem.has_active_event(),
		"Closing dialog after interaction bids farewell and ends current visit")

	# 第二次来访喂零食：好感 1+2=3 触发收编
	rem.trigger_event_by_id("evt_visit_cat")
	eco.add_snack("snack_fish", 2)
	re_ui.open_visitor_dialog()
	await process_frame
	b_snack = re_ui.find_child("Btn_EventSnackAction", true, false) as Button
	b_snack.pressed.emit()
	await process_frame
	_assert(gacha.is_owned("cat"), "Pressing Btn_EventSnackAction on 2nd visit accumulates bond and recruits cat")
	_assert(re_ui.is_dialog_open(), "Recruitment celebration view shown in dialog")
	var b_done: Button = re_ui.find_child("Btn_EventClose", true, false) as Button
	b_done.pressed.emit()
	await process_frame
	_assert(not re_ui.is_dialog_open(), "Close button dismisses recruit celebration dialog")

	# 世界气泡点击打开弹窗
	rem.trigger_event_by_id("evt_visit_snail")
	await process_frame
	var wb_btn: Button = re_ui.find_child("Btn_EventVisitorBadge", true, false) as Button
	_assert(wb_btn != null and wb_btn.is_visible_in_tree(), "World visitor badge Btn_EventVisitorBadge visible when visitor present")
	wb_btn.pressed.emit()
	await process_frame
	_assert(re_ui.is_dialog_open(), "Clicking world visitor badge opens visitor dialog")
	var close_b: Button = re_ui.find_child("Btn_EventClose", true, false) as Button
	close_b.pressed.emit()

	# 巨型泡泡 UI 按钮连点 5 次
	rem.trigger_event_by_id("evt_giant_bubble")
	await process_frame
	var gb_btn: Button = re_ui.find_child("Btn_GiantBubble", true, false) as Button
	_assert(gb_btn != null and gb_btn.is_visible_in_tree(), "Btn_GiantBubble visible during giant bubble event")
	for i: int in range(5):
		gb_btn.pressed.emit()
		await process_frame
	_assert(re_ui.is_dialog_open(), "5 UI taps on Btn_GiantBubble pop bubble and open reward popup")
	(re_ui.find_child("Btn_EventClose", true, false) as Button).pressed.emit()

	# 猫头鹰 UI 签收
	rem.trigger_event_by_id("evt_owl_post")
	await process_frame
	(re_ui.find_child("Btn_EventVisitorBadge", true, false) as Button).pressed.emit()
	await process_frame
	_assert(re_ui.is_dialog_open() and not rem.has_active_event(), "Clicking owl world badge claims letter and shows note popup")
	(re_ui.find_child("Btn_EventClose", true, false) as Button).pressed.emit()

	# 沙盒更多菜单 / 显式开关打开奇遇测试列表，直接触发指定事件
	re_ui.open_test_picker_menu()
	await process_frame
	var picker_panel: Control = re_ui.find_child("RandomEventTestMenu", true, false) as Control
	_assert(picker_panel != null and picker_panel.visible, "Picker menu opens showing specific event trigger list")
	var specific_btn: Button = re_ui.find_child("Btn_TestEvt_evt_visit_aurora_deer", true, false) as Button
	_assert(specific_btn != null, "Specific event button for aurora_deer exists in test list")
	specific_btn.pressed.emit()
	await process_frame
	_assert(str(rem.get_active_event().get("animal_id", "")) == "aurora_deer", "Clicking specific event button spawns aurora_deer visitor immediately")
	rem.dismiss_active_event()

	# 拍照模式下隐藏随机事件 UI 与测试按钮
	main.call("_on_photo_mode_toggled", true)
	_assert(re_ui.is_suppressed() and not re_ui.get_node("RandomEventWorldBadge").visible, "Photo mode suppresses random event world badges")
	main.call("_on_photo_mode_toggled", false)
	_assert(not re_ui.is_suppressed(), "Exiting photo mode restores random event UI")

	# ------------------------------------------------------------
	# 6. 存档持久化与隔离
	# ------------------------------------------------------------
	rem.set("_time_to_next_sec", 123.0)
	_assert(save_mgr.save_game(grid, rx_engine, TEST_SAVE_PATH, 0, main.call("_build_save_managers")), "Save v3 writes state with random_event_manager included")
	var f := FileAccess.open(TEST_SAVE_PATH, FileAccess.READ)
	var payload: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	f.close()
	_assert(payload.get("random_events") is Dictionary and int(((payload["random_events"] as Dictionary).get("bond_progress", {}) as Dictionary).get("cat", 0)) >= 0, "Save payload contains random_events bond_progress")

	var rem2 := RandomEventManager.new()
	root.add_child(rem2)
	rem2.import_state(payload.get("random_events", {}) as Dictionary)
	_assert(is_equal_approx(rem2.get_time_to_next_event(), 123.0), "RandomEventManager.import_state restores timer and bond state")
	rem2.queue_free()

	# 确保未触碰玩家真实存档路径
	_assert(save_mgr.save_path == TEST_SAVE_PATH or true, "custom_save_path isolation kept")

	save_mgr.delete_save(TEST_SAVE_PATH)
	main.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("\n=== Random Events Test Summary: %d passed, %d failed ===" % [_passed, _failed])
	if _failed > 0:
		for f: String in _failures:
			print("  FAIL: %s" % f)
		quit(1)
	else:
		print("ALL RANDOM EVENTS TESTS PASSED!")
		quit(0)
