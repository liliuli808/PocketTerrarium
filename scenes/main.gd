extends Node3D

@onready var item_database: ItemDatabase = $ItemDatabase
@onready var feedback_manager: FeedbackManager = $FeedbackManager
@onready var grid_manager: GridManager = $GridManager
@onready var terrarium_jar: TerrariumJar = $TerrariumJar
@onready var expansion_manager: ExpansionManager = $ExpansionManager
@onready var elevation_hydro_system: ElevationHydroSystem = $ElevationHydroSystem
@onready var reaction_engine: ReactionEngine = $ReactionEngine
@onready var cluster_merge_system: ClusterMergeSystem = $ClusterMergeSystem
@onready var growth_tick_system: GrowthTickSystem = $GrowthTickSystem
@onready var cross_layer_system: CrossLayerSystem = $CrossLayerSystem
@onready var layer_camera_switcher: LayerCameraSwitcher = $LayerCameraSwitcher
@onready var economy_manager: EconomyManager = $EconomyManager
@onready var shelf_manager: ShelfManager = $ShelfManager
@onready var order_manager: OrderManager = $OrderManager
@onready var vitality_manager: VitalityManager = $VitalityManager
@onready var draft_manager: DraftManager = $DraftManager
@onready var gacha_draft_system: GachaDraftSystem = $GachaDraftSystem
@onready var plant_growth_system: PlantGrowthSystem = $PlantGrowthSystem
@onready var random_event_manager: RandomEventManager = $RandomEventManager
@onready var idle_bubble_system: IdleBubbleSystem = $IdleBubbleSystem
@onready var wish_manager: WishManager = $WishManager
@onready var run_settlement_manager: RunSettlementManager = $RunSettlementManager
@onready var atmosphere_manager: AtmosphereManager = $AtmosphereManager
@onready var shake_detector: ShakeDetector = $ShakeDetector
@onready var save_manager: SaveManager = $SaveManager
@onready var desktop_pet_manager: DesktopPetManager = $DesktopPetManager
@onready var jar_camera_rig: JarCameraRig = $JarCameraRig
@onready var raycast_selector: RaycastSelector = $RaycastSelector
@onready var tool_controller: ToolController = $ToolController

@onready var wish_bubble_ui: WishBubbleUI = $UIRoot/WishBubbleUI
@onready var top_bar_ui: TopBarUI = $UIRoot/TopBarUI
@onready var left_tool_bar_ui: LeftToolBarUI = $UIRoot/LeftToolBarUI
@onready var right_layer_bar_ui: RightLayerBarUI = $UIRoot/RightLayerBarUI
@onready var bottom_dock_ui: BottomDockUI = $UIRoot/BottomDockUI
@onready var codex_popup_ui: CodexPopupUI = $UIRoot/CodexPopupUI
@onready var draft_pack_modal_ui: DraftPackModalUI = $UIRoot/DraftPackModalUI
@onready var bottle_seal_summary_ui: BottleSealSummaryUI = $UIRoot/BottleSealSummaryUI
@onready var order_checklist_ui: OrderChecklistUI = $UIRoot/OrderChecklistUI
@onready var shelf_home_ui: ShelfHomeUI = $UIRoot/ShelfHomeUI
@onready var bubble_swipe_collector: BubbleSwipeCollector = $UIRoot/BubbleSwipeCollector
@onready var gacha_modal_ui: GachaModalUI = $UIRoot/GachaModalUI
@onready var random_event_ui: RandomEventUI = $UIRoot/RandomEventUI
@onready var desktop_pet_overlay_ui: DesktopPetOverlayUI = $UIRoot/DesktopPetOverlayUI

@export var custom_save_path: String = ""
@export var disable_persistence: bool = false

const PLACEMENT_BASE_VITALITY: int = 4
const WATERFALL_FIRST_VITALITY: int = 20

var _suppress_autosave: bool = false
var _is_initializing: bool = true
var _autosave_timer: Timer = null
var _pending_autosave: bool = false
const AUTOSAVE_DEBOUNCE_SEC: float = 0.35

# 本局已奖励过活力的瀑布边（防止反复拆放刷活力）
var _awarded_waterfall_edges: Dictionary = {}
var _pending_draft_level: int = 1
var _pending_draft_toast: String = ""
# 进入委托闯关前暂存原模式（explore / sandbox），退出委托时无损恢复
var _mode_before_order: int = DraftManager.GameMode.EXPLORE

# 拍照模式下的轻点退出判定
var _photo_tap_finger: int = -1
var _photo_tap_drag_dist: float = 0.0


## 桌面端本地渲染画质补偿：桌面端取消 3D 降采样并开启 2x MSAA；
## 窗口尺寸与定位由 DesktopPetManager 统一管理（若未激活则回退居中预览窗口），移动端保持原性能配置不变。
func _apply_desktop_render_quality() -> void:
	if OS.has_feature("mobile") or DisplayServer.get_name() == "headless":
		return
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.scaling_3d_scale = 1.0
		vp.msaa_3d = Viewport.MSAA_2X
	if desktop_pet_manager != null and desktop_pet_manager.is_active():
		return
	var win: Window = get_window()
	if win == null or (win.has_method("is_embedded") and win.is_embedded()):
		return
	var scr_size: Vector2i = DisplayServer.screen_get_size(win.current_screen)
	if scr_size.x <= 0 or scr_size.y <= 0:
		return
	var target_h: int = clampi(scr_size.y - 120, 720, 1280)
	var target_w: int = int(round(float(target_h) * 9.0 / 16.0))
	if win.size.x < target_w or win.size.y < target_h:
		win.size = Vector2i(target_w, target_h)
		win.move_to_center()


func _ready() -> void:
	_is_initializing = true
	_apply_desktop_render_quality()
	_autosave_timer = Timer.new()
	_autosave_timer.name = "AutosaveDebounceTimer"
	_autosave_timer.one_shot = true
	_autosave_timer.wait_time = AUTOSAVE_DEBOUNCE_SEC
	_autosave_timer.timeout.connect(_flush_pending_autosave)
	add_child(_autosave_timer)

	if not item_database.is_loaded():
		item_database.load_items()
	if not reaction_engine.is_loaded():
		reaction_engine.load_reactions()
	ItemVisualFactory.preload_models_async(item_database)

	bottom_dock_ui.tool_changed.connect(_on_tool_changed)
	bottom_dock_ui.seal_shortcut_requested.connect(_on_seal_bottle_requested)
	bottom_dock_ui.snack_slot_pressed.connect(_on_snack_slot_pressed)
	bottom_dock_ui.potion_slot_pressed.connect(_on_potion_slot_pressed)
	bottom_dock_ui.populate_items(item_database.get_placeable_items(GridManager.LAYER_SURFACE), false)

	left_tool_bar_ui.tool_button_pressed.connect(_on_left_tool_pressed)
	right_layer_bar_ui.layer_button_pressed.connect(_on_right_layer_pressed)
	layer_camera_switcher.layer_switched.connect(_on_layer_switched)
	layer_camera_switcher.layer_locked_rejected.connect(_on_layer_locked_rejected)
	cross_layer_system.cross_layer_creature_born.connect(_on_cross_layer_creature_born)
	expansion_manager.layer_unlocked.connect(_on_layer_unlocked)
	tool_controller.active_tool_changed.connect(_on_care_tool_changed)
	tool_controller.tool_feedback.connect(_set_status)
	tool_controller.dew_drop_visual_requested.connect(_on_dew_drop_visual_requested)
	tool_controller.creature_fed_vitality.connect(_on_creature_fed_vitality)

	codex_popup_ui.setup(item_database, reaction_engine, feedback_manager)
	draft_pack_modal_ui.setup(item_database)
	wish_bubble_ui.setup(jar_camera_rig.camera, grid_manager)
	order_checklist_ui.setup(order_manager, item_database)
	shelf_home_ui.setup(shelf_manager, economy_manager)
	gacha_modal_ui.setup(gacha_draft_system, item_database, feedback_manager)
	bubble_swipe_collector.set_scene_refs(
		jar_camera_rig.camera,
		jar_camera_rig,
		top_bar_ui,
		tool_controller,
		bottom_dock_ui
	)
	idle_bubble_system.bubble_ready.connect(_on_bubble_ready)
	idle_bubble_system.tile_bubble_ready.connect(_on_tile_bubble_ready)
	idle_bubble_system.dew_per_min_updated.connect(_on_dew_rate_updated)
	plant_growth_system.plant_matured.connect(_on_plant_matured)
	plant_growth_system.golden_rain_triggered.connect(_on_golden_rain_triggered)
	gacha_draft_system.gacha_state_changed.connect(_sync_gacha_badge)
	gacha_draft_system.pull_finished.connect(_on_gacha_pull_finished)
	top_bar_ui.gacha_requested.connect(_on_gacha_requested)
	top_bar_ui.dew_pill_tapped.connect(_on_dew_pill_tapped)
	top_bar_ui.random_event_picker_requested.connect(_on_random_event_picker_requested)

	if random_event_manager != null and random_event_ui != null:
		random_event_ui.setup(
			random_event_manager,
			jar_camera_rig.camera,
			grid_manager,
			feedback_manager,
			Callable(self, "_set_status")
		)
		random_event_manager.animal_recruited.connect(_on_random_animal_recruited)
		random_event_manager.visitor_interacted.connect(_on_random_visitor_interacted)
		random_event_manager.event_triggered.connect(_on_random_event_triggered)

	top_bar_ui.mood_cycle_requested.connect(_on_mood_cycle_requested)
	top_bar_ui.codex_requested.connect(_on_codex_requested)
	top_bar_ui.order_requested.connect(_on_order_requested)
	top_bar_ui.shelf_requested.connect(_on_shelf_requested)
	top_bar_ui.reset_confirmed.connect(_on_reset_confirmed)

	order_checklist_ui.order_start_requested.connect(_on_order_start_requested)
	order_checklist_ui.order_deliver_requested.connect(_on_order_deliver_requested)
	order_checklist_ui.order_exit_requested.connect(_on_order_exit_requested)
	order_manager.active_order_changed.connect(_on_active_order_changed)
	order_manager.order_progress_updated.connect(order_checklist_ui.update_checklist)
	order_manager.order_completed.connect(_on_order_completed)

	shelf_home_ui.shelf_dew_collect_requested.connect(_on_shelf_dew_collect_requested)
	shelf_home_ui.shelf_bottle_open_requested.connect(_on_shelf_bottle_open_requested)
	shelf_home_ui.shop_purchase_requested.connect(_on_shop_purchase_requested)
	shelf_home_ui.bottle_switch_requested.connect(_on_bottle_switch_requested)
	shelf_home_ui.theme_apply_requested.connect(_on_theme_apply_requested)
	top_bar_ui.photo_mode_toggled.connect(_on_photo_mode_toggled)
	top_bar_ui.expand_debug_requested.connect(_on_expand_debug_requested)
	top_bar_ui.mode_switch_requested.connect(_on_mode_switch_requested)
	top_bar_ui.seal_bottle_requested.connect(_on_seal_bottle_requested)
	top_bar_ui.vitality_bar_tapped.connect(_on_vitality_bar_tapped)

	draft_pack_modal_ui.pack_selected.connect(_on_draft_pack_selected)
	wish_bubble_ui.wish_bubble_clicked.connect(_on_wish_bubble_clicked)
	bottle_seal_summary_ui.new_run_requested.connect(_on_new_run_requested)
	bottle_seal_summary_ui.continue_viewing_requested.connect(_on_continue_viewing_requested)

	jar_camera_rig.first_drag_started.connect(top_bar_ui.dismiss_rotate_hint)
	jar_camera_rig.orbit_drag_started.connect(_on_camera_orbit_started)

	atmosphere_manager.mood_changed.connect(_on_atmosphere_mood_changed)
	atmosphere_manager.seasonal_burst_triggered.connect(_on_seasonal_burst_triggered)
	shake_detector.shake_detected.connect(_on_shake_detected)

	raycast_selector.tile_selected_3d.connect(_on_tile_selected_3d)
	raycast_selector.selection_cleared.connect(_on_selection_cleared)

	grid_manager.item_placed_3d.connect(_on_item_placed_3d)
	grid_manager.item_cleared_3d.connect(_on_item_cleared_3d)
	grid_manager.item_interacted_3d.connect(_on_item_interacted_3d)
	grid_manager.tile_elevation_changed.connect(_on_tile_elevation_changed)

	expansion_manager.expanded_to_radius.connect(_on_expanded_to_radius)
	elevation_hydro_system.waterfall_created.connect(_on_waterfall_created)
	cluster_merge_system.cluster_merged.connect(_on_cluster_merged)
	growth_tick_system.hybrid_flower_born.connect(_on_hybrid_flower_born)

	reaction_engine.reaction_triggered_3d.connect(_on_reaction_triggered_3d)
	reaction_engine.codex_unlocked.connect(_on_codex_unlocked)
	reaction_engine.cascade_finished.connect(_on_cascade_finished)

	vitality_manager.vitality_changed.connect(_on_vitality_changed)
	vitality_manager.leveled_up.connect(_on_vitality_leveled_up)
	draft_manager.mode_changed.connect(_on_draft_mode_changed)
	draft_manager.inventory_changed.connect(_on_draft_inventory_changed)
	draft_manager.hand_depleted.connect(_on_hand_depleted)
	economy_manager.dew_changed.connect(_on_dew_changed)
	economy_manager.snacks_changed.connect(_on_snacks_changed)
	wish_manager.wishes_updated.connect(_on_wishes_updated)
	wish_manager.wish_fulfilled.connect(_on_wish_fulfilled)
	run_settlement_manager.bottle_sealed.connect(_on_bottle_sealed)

	if not custom_save_path.is_empty():
		save_manager.save_path = custom_save_path

	# 读取 Save v3（含 v1/v2 自动迁移）；若无存档则默认以【探索模式 · 14 张初始手牌】开启
	var loaded: bool = false
	if not disable_persistence:
		_suppress_autosave = true
		loaded = save_manager.load_game(
			grid_manager,
			reaction_engine,
			"",
			atmosphere_manager,
			_build_save_managers()
		)
		_suppress_autosave = false

	var offline_harvested: int = 0
	var offline_elapsed: float = 0.0
	if loaded:
		var cached: Dictionary = save_manager.get_cached_payload()
		var loaded_mode_str: String = str(cached.get("active_mode", "explore"))
		draft_manager.set_game_mode(
			DraftManager.GameMode.EXPLORE if loaded_mode_str == "explore" else DraftManager.GameMode.SANDBOX
		)
		var saved_at: int = int(cached.get("saved_at_unix", 0))
		if saved_at > 0:
			offline_elapsed = maxf(0.0, Time.get_unix_time_from_system() - float(saved_at))
	else:
		draft_manager.set_game_mode(DraftManager.GameMode.EXPLORE)
		draft_manager.reset_starting_hand()
		vitality_manager.reset_run()

	# 先同步氛围与推进离线植物成长，再按准确倍率结算离线露珠与保底访客
	idle_bubble_system.set_mood(atmosphere_manager.get_current_mood())
	if loaded and offline_elapsed > 0.0:
		plant_growth_system.advance_time(offline_elapsed)
		idle_bubble_system.recompute_rates()
		offline_harvested = idle_bubble_system.harvest_offline(offline_elapsed)
		if random_event_manager != null and offline_elapsed >= RandomEventManager.OFFLINE_GUARANTEE_SEC:
			random_event_manager.try_offline_return_bonus(offline_elapsed)
	else:
		idle_bubble_system.recompute_rates()
	_refresh_ui_blockers()
	_sync_all_hud()
	codex_popup_ui.refresh_codex()
	grid_manager.set_placement_grid_visible(false, 0.0)

	if loaded:
		elevation_hydro_system.recompute_waterfalls()
		cluster_merge_system.rebuild_clusters_from_grid()
		reaction_engine.scan_all_cells()
		_set_status("已恢复生态瓶（%d 格）· %s · 图鉴 %d/%d" % [
			grid_manager.get_unlocked_surface_count(),
			atmosphere_manager.get_mood_name(),
			reaction_engine.get_unlocked_count(),
			reaction_engine.get_total_count(),
		])

	_is_initializing = false
	_setup_desktop_pet_integration()
	if offline_harvested > 0:
		_set_status("离线期间星光储露瓶积攒了 +%d 露珠！回到瓶中继续滑屏收集泡泡吧" % offline_harvested)
	_refresh_depleted_banner()
	_try_open_pending_draft()


func _unhandled_input(event: InputEvent) -> void:
	if not top_bar_ui.is_photo_mode():
		return

	if event is InputEventKey:
		var key_ev := event as InputEventKey
		if key_ev.pressed and key_ev.keycode == KEY_ESCAPE:
			top_bar_ui.set_photo_mode(false)
			return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _photo_tap_finger == -1:
				_photo_tap_finger = touch.index
				_photo_tap_drag_dist = 0.0
		elif touch.index == _photo_tap_finger:
			_photo_tap_finger = -1
			if _photo_tap_drag_dist < 12.0:
				top_bar_ui.set_photo_mode(false)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _photo_tap_finger:
			_photo_tap_drag_dist += drag.relative.length()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if _pending_autosave:
			if _autosave_timer != null and is_instance_valid(_autosave_timer):
				_autosave_timer.stop()
			_pending_autosave = false
		_autosave()


func _build_save_managers() -> Dictionary:
	return {
		"active_mode": "explore" if draft_manager.is_explore_mode() else "sandbox",
		"expansion_manager": expansion_manager,
		"vitality_manager": vitality_manager,
		"draft_manager": draft_manager,
		"economy_manager": economy_manager,
		"shelf_manager": shelf_manager,
		"order_manager": order_manager,
		"gacha_draft_system": gacha_draft_system,
		"plant_growth_system": plant_growth_system,
		"random_event_manager": random_event_manager,
	}


func _refresh_ui_blockers() -> void:
	var blockers: Array[Control] = []
	for ctrl: Control in bottom_dock_ui.get_ui_blockers():
		blockers.append(ctrl)
	for ctrl: Control in top_bar_ui.get_ui_blockers():
		blockers.append(ctrl)
	for ctrl: Control in left_tool_bar_ui.get_ui_blockers():
		blockers.append(ctrl)
	for ctrl: Control in right_layer_bar_ui.get_ui_blockers():
		blockers.append(ctrl)
	for ctrl: Control in codex_popup_ui.get_ui_blockers():
		blockers.append(ctrl)
	for ctrl: Control in draft_pack_modal_ui.get_ui_blockers():
		blockers.append(ctrl)
	for ctrl: Control in bottle_seal_summary_ui.get_ui_blockers():
		blockers.append(ctrl)
	for ctrl: Control in order_checklist_ui.get_ui_blockers():
		blockers.append(ctrl)
	for ctrl: Control in shelf_home_ui.get_ui_blockers():
		blockers.append(ctrl)
	for ctrl: Control in wish_bubble_ui.get_ui_blockers():
		blockers.append(ctrl)
	for ctrl: Control in gacha_modal_ui.get_ui_blockers():
		blockers.append(ctrl)
	if random_event_ui != null:
		for ctrl: Control in random_event_ui.get_ui_blockers():
			blockers.append(ctrl)
	if desktop_pet_overlay_ui != null:
		for ctrl: Control in desktop_pet_overlay_ui.get_ui_blockers():
			blockers.append(ctrl)
	jar_camera_rig.set_ui_blockers(blockers)
	raycast_selector.set_ui_blockers(blockers)
	tool_controller.set_ui_blockers(blockers)
	bubble_swipe_collector.set_ui_blockers(blockers)


func _sync_all_hud() -> void:
	top_bar_ui.update_game_mode(draft_manager.game_mode)
	top_bar_ui.update_mood_state(atmosphere_manager.get_current_mood())
	top_bar_ui.update_codex_progress(reaction_engine.get_unlocked_count(), reaction_engine.get_total_count())
	top_bar_ui.update_order_dot(order_manager.get_completed_count() < order_manager.get_all_orders().size())
	top_bar_ui.update_expansion_debug_state(grid_manager.unlocked_radius, grid_manager.get_unlocked_surface_count())
	top_bar_ui.update_dew_count(economy_manager.dew, false)
	top_bar_ui.update_vitality(
		vitality_manager.current_vitality,
		vitality_manager.current_level,
		vitality_manager.get_threshold_for_level(vitality_manager.current_level),
		vitality_manager.get_threshold_for_level(vitality_manager.current_level + 1)
	)
	bottom_dock_ui.update_inventory(draft_manager.get_inventory(), draft_manager.is_explore_mode())
	_sync_snack_slot()
	_sync_right_layer_bar()
	_sync_gacha_badge()


func _sync_right_layer_bar() -> void:
	var supports_v: bool = grid_manager.use_expansion_mode
	var hide_for_pet: bool = desktop_pet_manager != null and desktop_pet_manager.is_active() and desktop_pet_manager.compact_mode
	right_layer_bar_ui.visible = supports_v and (not top_bar_ui.is_photo_mode()) and (not hide_for_pet)
	right_layer_bar_ui.update_state(
		grid_manager.focused_layer,
		grid_manager.unlocked_layers,
		not draft_manager.is_explore_mode()
	)


func _on_right_layer_pressed(layer_id: int) -> void:
	if draft_manager.is_explore_mode() and not grid_manager.is_layer_unlocked(layer_id):
		var cost_key: String = "layer_underground" if layer_id == GridManager.LAYER_UNDERGROUND else "layer_sky"
		var dew_cost: int = BalanceConfig.get_expansion_cost(cost_key)
		if dew_cost > 0 and economy_manager.spend_dew(dew_cost):
			var layer_title: String = "地下剖面层" if layer_id == GridManager.LAYER_UNDERGROUND else "云端树冠层"
			expansion_manager.unlock_layer(layer_id, "消耗 %d 露珠提前开启【%s】！" % [dew_cost, layer_title])
			layer_camera_switcher.switch_to_layer(layer_id, true, false)
			_sync_all_hud()
			_autosave()
			return
	var allow_sandbox_open: bool = not draft_manager.is_explore_mode()
	layer_camera_switcher.switch_to_layer(layer_id, true, allow_sandbox_open)


func _on_layer_switched(layer_id: int) -> void:
	# 自动将底部托盘切换为当前层的专属可放置物件（地下/地表/云端）
	bottom_dock_ui.deselect_all()
	bottom_dock_ui.populate_items(item_database.get_placeable_items(layer_id), false)
	bottom_dock_ui.update_inventory(draft_manager.get_inventory(), draft_manager.is_explore_mode())
	_sync_right_layer_bar()
	var layer_name: String = "地表主层"
	if layer_id == GridManager.LAYER_UNDERGROUND:
		layer_name = "地下剖面层（暗泉 / 紫水晶 / 树根暖洞）"
	elif layer_id == GridManager.LAYER_SKY:
		layer_name = "云端树冠层（细雨云 / 热气球 / 浮空星石）"
	_set_status("切换视角：%s" % layer_name)


func _on_layer_locked_rejected(layer_id: int, req_lvl: int) -> void:
	feedback_manager.play_ui_click()
	var name_str: String = "地下剖面层" if layer_id == GridManager.LAYER_UNDERGROUND else "云端树冠层"
	var cost_key: String = "layer_underground" if layer_id == GridManager.LAYER_UNDERGROUND else "layer_sky"
	var dew_cost: int = BalanceConfig.get_expansion_cost(cost_key)
	_set_status("探索模式升至 Lv.%d 或消耗 %d 露珠即可解锁【%s】（自由沙盒可直接体验）" % [req_lvl, dew_cost, name_str])


func _on_layer_unlocked(layer_id: int, toast_text: String) -> void:
	_sync_right_layer_bar()
	if not toast_text.is_empty():
		_set_status("%s" % toast_text)
	elif layer_id == GridManager.LAYER_UNDERGROUND:
		_set_status("已开启【地下剖面层】！可摆放地下暗泉、紫水晶与树根暖洞")
	elif layer_id == GridManager.LAYER_SKY:
		_set_status("已开启【云端树冠层】！可摆放细雨云、热气球与浮空星石")
	_autosave()


func _on_cross_layer_creature_born(_layer_key: Vector3i, creature_id: String, rx_id: String) -> void:
	var c_name: String = item_database.get_item_name(creature_id)
	var rx_data: Dictionary = reaction_engine.get_reaction(rx_id)
	var vit_bonus: int = int(rx_data.get("vitality_reward", 45))
	if draft_manager.is_explore_mode() and not _is_initializing:
		vitality_manager.add_vitality(vit_bonus)
		_set_status("跨层生态感应：【%s】惊喜现身！（活力 +%d）" % [c_name, vit_bonus])
	else:
		_set_status("跨层生态感应：【%s】惊喜现身！" % c_name)
	_autosave()


func _sync_snack_slot() -> void:
	bottom_dock_ui.update_snack_slot(
		tool_controller.get_active_snack(),
		economy_manager.get_snack_count("snack_fish"),
		economy_manager.get_snack_count("snack_berry"),
		tool_controller.get_active_tool() == ToolController.ToolType.TWEEZERS
	)


func _on_left_tool_pressed(tool_type: int) -> void:
	feedback_manager.play_ui_click()
	var next_t: int = tool_controller.toggle_care_or_shovel_tool(tool_type)
	if next_t != ToolController.ToolType.NONE:
		bottom_dock_ui.deselect_all()


func _on_snack_slot_pressed(snack_id: String) -> void:
	feedback_manager.play_ui_click()
	tool_controller.set_active_snack(snack_id)
	bottom_dock_ui.deselect_all()
	tool_controller.set_active_tool(ToolController.ToolType.TWEEZERS)
	_sync_snack_slot()
	var s_name: String = item_database.get_item_name(snack_id)
	_set_status("已夹起【%s】（再点可切换零食），点选或滑过小动物即可投喂！" % s_name)


func _on_potion_slot_pressed() -> void:
	feedback_manager.play_ui_click()
	tool_controller.set_active_tool(ToolController.ToolType.NONE)
	bottom_dock_ui.deselect_all()
	var cnt: int = draft_manager.get_item_count("growth_potion")
	_set_status("持有【魔法催熟露】×%d · 轻点瓶中任意未成熟植物即可立刻推进 300 秒成长！" % cnt)


func _on_random_event_picker_requested() -> void:
	feedback_manager.play_ui_click()
	if random_event_ui != null:
		random_event_ui.open_test_picker_menu()


func _on_care_tool_changed(tool_type: int) -> void:
	left_tool_bar_ui.set_active_tool(tool_type)
	_sync_snack_slot()
	match tool_type:
		ToolController.ToolType.WATERING_CAN:
			_set_status("【小喷壶】按住滑动给花草浇水雾（湿润 ≥80% 触发花朵杂交），点空白区仍可转瓶")
		ToolController.ToolType.SCISSORS:
			_set_status("【小剪刀】滑过长出绿藤的植物修剪掉落微光露珠，再点工具可收起")
		ToolController.ToolType.TWEEZERS:
			_set_status("【小镊子】点选或滑过小动物投喂【%s】涨好感度" % item_database.get_item_name(tool_controller.get_active_snack()))
		ToolController.ToolType.SHOVEL:
			_set_status("【小铲子】点物件先清空、点空山坡降一层海拔")
		ToolController.ToolType.NONE:
			if bottom_dock_ui.get_active_mode() == BottomDockUI.ToolMode.INTERACT:
				_set_status("【把玩观赏】单指旋转 · 双指缩放与平移" if UITheme.is_mobile_touch() else "【把玩观赏】单指旋转 / 双指缩放 / 右键平移")


func _on_dew_drop_visual_requested(world_pos: Vector3, amount: int) -> void:
	if jar_camera_rig.camera == null:
		return
	var start_pos: Vector2 = jar_camera_rig.camera.unproject_position(world_pos + Vector3(0.0, 0.4, 0.0))
	var target_pos: Vector2 = top_bar_ui.get_dew_pill_center()
	left_tool_bar_ui.spawn_flying_dew(start_pos, target_pos, amount)
	_autosave()


func _on_creature_fed_vitality(amount: int) -> void:
	if draft_manager.is_explore_mode() and not _is_initializing:
		vitality_manager.add_vitality(amount)
	_autosave()
	_evaluate_order_if_active()


func _on_snacks_changed(_snack_id: String, _new_count: int) -> void:
	_sync_snack_slot()


func _on_camera_orbit_started() -> void:
	grid_manager.set_placement_grid_visible(false, 0.16)
	raycast_selector.fade_out_highlight(0.16)


func _on_vitality_bar_tapped() -> void:
	feedback_manager.play_ui_click()
	if not draft_manager.is_explore_mode():
		_set_status("当前为【自由沙盒】无限摆件模式 · 点左侧可切回探索模式")
		return
	var lvl: int = vitality_manager.current_level
	var next_t: int = vitality_manager.get_threshold_for_level(lvl + 1)
	_set_status("Lv.%d 生态活力 %d / %d · 下一目标：%s" % [
		lvl,
		vitality_manager.current_vitality,
		next_t,
		vitality_manager.get_next_milestone_hint(),
	])


func _on_order_requested() -> void:
	feedback_manager.play_ui_click()
	order_checklist_ui.open_modal()


func _on_shelf_requested() -> void:
	feedback_manager.play_ui_click()
	shelf_home_ui.open_modal(0)


func _on_order_start_requested(order_id: String) -> void:
	feedback_manager.play_ui_click()
	# 进入委托前先保存原模式进度，避免覆盖探索局或沙盒瓶
	if not order_manager.is_order_active():
		_mode_before_order = draft_manager.game_mode
		_autosave()

	reaction_engine.clear_pending_queue()
	raycast_selector.clear_selection()
	wish_manager.clear_all_wishes()
	cluster_merge_system.reset_clusters()
	terrarium_jar.reset_cork()
	tool_controller.set_active_tool(ToolController.ToolType.NONE)
	bottom_dock_ui.deselect_all()

	_suppress_autosave = true
	draft_manager.set_game_mode(DraftManager.GameMode.SANDBOX)
	layer_camera_switcher.switch_to_layer(GridManager.LAYER_SURFACE, false)
	order_manager.start_order(order_id)
	elevation_hydro_system.recompute_waterfalls()
	_suppress_autosave = false

	_sync_all_hud()
	_set_status("已接下委托！异形瓶模式不限手牌，达成清单条件即可交付")


func _on_active_order_changed(order_data: Dictionary) -> void:
	order_checklist_ui.set_active_order(order_data)
	_sync_right_layer_bar()
	_refresh_ui_blockers()


func _on_order_deliver_requested() -> void:
	if not order_manager.deliver_active_order():
		_set_status("还有清单条件尚未达成，请继续布置哦")


func _on_order_completed(order_data: Dictionary, reward_dew: int) -> void:
	feedback_manager.play_sfx("codex_unlock")
	feedback_manager.trigger_haptic(35)
	var title_s: String = str(order_data.get("title", "委托"))
	var unlock_id: String = str(order_data.get("unlock_item_id", ""))
	var unlock_hint: String = ""
	if not unlock_id.is_empty() and unlock_id != "<null>":
		unlock_hint = " · 解锁新元素【%s】" % item_database.get_item_name(unlock_id)
	_exit_order_and_restore_previous_session()
	_set_status("委托「%s」交付成功！获得 +%d 露珠%s" % [title_s, reward_dew, unlock_hint])


func _on_order_exit_requested() -> void:
	feedback_manager.play_ui_click()
	order_manager.clear_active_order()
	_exit_order_and_restore_previous_session()
	_set_status("已退出委托，回到你的生态瓶")


func _exit_order_and_restore_previous_session() -> void:
	reaction_engine.clear_pending_queue()
	raycast_selector.clear_selection()
	wish_manager.clear_all_wishes()
	terrarium_jar.reset_cork()
	terrarium_jar.set_bottle_mesh("grand_jar")

	var target_str: String = "explore" if _mode_before_order == DraftManager.GameMode.EXPLORE else "sandbox"
	_suppress_autosave = true
	save_manager.apply_session_from_cache(target_str, grid_manager, expansion_manager, vitality_manager, draft_manager)
	layer_camera_switcher.switch_to_layer(GridManager.LAYER_SURFACE, false)
	elevation_hydro_system.recompute_waterfalls()
	cluster_merge_system.rebuild_clusters_from_grid()
	_suppress_autosave = false

	_sync_all_hud()
	_refresh_depleted_banner()
	_autosave()


func _on_shelf_dew_collect_requested(slot_index: int) -> void:
	var gained: int = shelf_manager.collect_slot_dew(slot_index)
	if gained > 0:
		economy_manager.add_dew(gained)
		feedback_manager.play_sfx("bell_twinkle")
		_set_status("从珍藏瓶收获了 +%d 微光露珠！" % gained)
		_autosave()


func _on_shelf_bottle_open_requested(slot_index: int) -> void:
	var snap: Dictionary = shelf_manager.get_slot_snapshot(slot_index)
	if snap.is_empty():
		return
	feedback_manager.play_ui_click()
	if not order_manager.is_order_active():
		_autosave()
	else:
		order_manager.clear_active_order()

	reaction_engine.clear_pending_queue()
	raycast_selector.clear_selection()
	wish_manager.clear_all_wishes()
	terrarium_jar.reset_cork()

	var bid: String = str(snap.get("bottle_id", "grand_jar"))
	var rad: int = int(snap.get("unlocked_radius", 2))
	var layers_raw: Array = snap.get("unlocked_layers", [0]) as Array
	var layers: Array[int] = []
	for l_var: Variant in layers_raw:
		layers.append(int(l_var))

	_suppress_autosave = true
	draft_manager.set_game_mode(DraftManager.GameMode.SANDBOX)
	grid_manager.load_bottle_layout(bid)
	terrarium_jar.set_bottle_mesh(bid)
	if grid_manager.use_expansion_mode:
		expansion_manager.restore_state(rad, layers)
	var cells_arr: Array = snap.get("cells", []) as Array
	grid_manager.import_grid_state(cells_arr)
	layer_camera_switcher.switch_to_layer(GridManager.LAYER_SURFACE, false)
	elevation_hydro_system.recompute_waterfalls()
	cluster_merge_system.rebuild_clusters_from_grid()
	_suppress_autosave = false

	_sync_all_hud()
	_set_status("已取出博古架珍藏瓶【%s】进入自由编辑！" % str(snap.get("title", "珍藏瓶")))


func _on_shop_purchase_requested(catalog_id: String) -> void:
	if economy_manager.purchase_catalog_item(catalog_id):
		feedback_manager.play_sfx("codex_unlock")
		feedback_manager.trigger_haptic(24)
		_sync_all_hud()
		_autosave()
		_set_status("森林小铺购买成功！")
	else:
		feedback_manager.play_ui_click()
		_set_status("微光露珠不足或该商品已拥有")


func _on_bottle_switch_requested(bottle_id: String) -> void:
	if not economy_manager.is_bottle_unlocked(bottle_id):
		feedback_manager.play_ui_click()
		_set_status("请先在森林小铺解锁该瓶型")
		return
	feedback_manager.play_ui_click()
	if not order_manager.is_order_active():
		_autosave()
	else:
		order_manager.clear_active_order()
	reaction_engine.clear_pending_queue()
	raycast_selector.clear_selection()
	wish_manager.clear_all_wishes()
	cluster_merge_system.reset_clusters()
	terrarium_jar.reset_cork()
	_suppress_autosave = true
	draft_manager.set_game_mode(DraftManager.GameMode.SANDBOX)
	grid_manager.load_bottle_layout(bottle_id)
	terrarium_jar.set_bottle_mesh(bottle_id)
	layer_camera_switcher.switch_to_layer(GridManager.LAYER_SURFACE, false)
	elevation_hydro_system.recompute_waterfalls()
	_suppress_autosave = false
	_sync_all_hud()
	_autosave()
	_set_status("已切换沙盒瓶型为【%s】，尽情造景吧！" % bottle_id)


func _on_theme_apply_requested(theme_id: String) -> void:
	if not economy_manager.unlocked_themes.has(theme_id):
		feedback_manager.play_ui_click()
		_set_status("请先在森林小铺解锁该主题包")
		return
	feedback_manager.play_sfx("harp_sparkle")
	if theme_id == "sakura_theme":
		atmosphere_manager.set_mood(AtmosphereManager.Mood.GOLDEN_SUNSET)
		atmosphere_manager.trigger_seasonal_burst()
		if draft_manager.is_explore_mode() and draft_manager.get_item_count("sakura_tree") == 0:
			draft_manager.add_item("sakura_tree", 1)
		_sync_all_hud()
		_autosave()
		_set_status("已启用【京都樱花温泉】微风落日主题氛围！")


func _evaluate_order_if_active() -> void:
	if order_manager != null and order_manager.is_order_active():
		order_manager.evaluate_active_order()


func _on_mode_switch_requested(target_mode: int) -> void:
	if draft_manager.game_mode == target_mode:
		return
	feedback_manager.play_ui_click()

	# 先将当前模式进度写入各自独立槽位，绝不覆盖另一模式生态瓶
	_autosave()

	reaction_engine.clear_pending_queue()
	raycast_selector.clear_selection()
	wish_manager.clear_all_wishes()
	terrarium_jar.reset_cork()
	bottom_dock_ui.deselect_all()
	draft_pack_modal_ui.close_modal()
	bottle_seal_summary_ui.close_modal()

	var target_str: String = "explore" if target_mode == DraftManager.GameMode.EXPLORE else "sandbox"
	_suppress_autosave = true
	save_manager.apply_session_from_cache(target_str, grid_manager, expansion_manager, vitality_manager, draft_manager)
	elevation_hydro_system.recompute_waterfalls()
	cluster_merge_system.rebuild_clusters_from_grid()
	_suppress_autosave = false

	_sync_all_hud()
	_refresh_depleted_banner()
	_autosave()

	if target_mode == DraftManager.GameMode.EXPLORE:
		_set_status("已切回【探索模式】· 剩余 %d 张手牌（沙盒瓶已独立保存）" % draft_manager.get_total_remaining_cards())
		_try_open_pending_draft()
	else:
		_set_status("已切换【自由沙盒】· 无限摆件 + 一键扩圈（探索局已独立保留）")


func _on_expand_debug_requested() -> void:
	feedback_manager.play_ui_click()
	if draft_manager.is_explore_mode():
		if grid_manager.unlocked_radius >= grid_manager.max_surface_radius:
			_set_status("生态瓶已扩建至最大 61 格啦！")
			return
		var next_r: int = grid_manager.unlocked_radius + 1
		var cost_key: String = "radius_3_37_tiles" if next_r == 3 else "radius_4_61_tiles"
		var dew_cost: int = BalanceConfig.get_expansion_cost(cost_key)
		if economy_manager.spend_dew(dew_cost):
			expansion_manager.expand_to_radius(next_r, true)
			_sync_all_hud()
			_autosave()
		else:
			_set_status("提前扩圈需要 %d 露珠（或提升活力等级自动扩圈）" % dew_cost)
		return
	if grid_manager.unlocked_radius < grid_manager.max_surface_radius:
		expansion_manager.expand_next_step()
	else:
		reaction_engine.clear_pending_queue()
		raycast_selector.clear_selection()
		_suppress_autosave = true
		grid_manager.clear_all(false, false, false, true)
		cluster_merge_system.reset_clusters()
		expansion_manager.reset_to_initial_radius(true)
		_suppress_autosave = false
		_sync_all_hud()
		_autosave()
		_set_status("沙盒复位：回到初始 19 格（可再次测试 19→37→61 破雾扩圈）")


func _on_expanded_to_radius(new_radius: int, unlocked_tile_count: int) -> void:
	top_bar_ui.update_expansion_debug_state(new_radius, unlocked_tile_count)
	_set_status("薄雾散去！生态瓶扩大至 %d 格（R=%d）" % [unlocked_tile_count, new_radius])
	_autosave()


func _on_waterfall_created(from_key: Vector3i, to_key: Vector3i) -> void:
	if _is_initializing:
		return
	var edge_id: String = "%s->%s" % [str(from_key), str(to_key)]
	if draft_manager.is_explore_mode() and not _awarded_waterfall_edges.has(edge_id):
		_awarded_waterfall_edges[edge_id] = true
		vitality_manager.add_vitality(WATERFALL_FIRST_VITALITY)
		_set_status("造出流动小瀑布！下游润湿 100%%（活力 +%d）" % WATERFALL_FIRST_VITALITY)
	else:
		_set_status("形成动态小瀑布！下方地块持续润湿 100%")


func _on_cluster_merged(result_id: String, _center_key: Vector3i, rx_id: String) -> void:
	var item_name: String = item_database.get_item_name(result_id)
	var rx_data: Dictionary = reaction_engine.get_reaction(rx_id)
	var vit_bonus: int = int(rx_data.get("vitality_reward", 60))
	if draft_manager.is_explore_mode() and not _is_initializing:
		vitality_manager.add_vitality(vit_bonus)
		_set_status("三格奇观合体：【%s】诞生！（活力 +%d）" % [item_name, vit_bonus])
	else:
		_set_status("三格奇观合体：【%s】诞生！" % item_name)
	_autosave()


func _on_hybrid_flower_born(_key: Vector3i, result_id: String, rx_id: String) -> void:
	var item_name: String = item_database.get_item_name(result_id)
	var rx_data: Dictionary = reaction_engine.get_reaction(rx_id)
	var vit_bonus: int = int(rx_data.get("vitality_reward", 50))
	if draft_manager.is_explore_mode() and not _is_initializing:
		vitality_manager.add_vitality(vit_bonus)
		_set_status("花朵杂交成功：【%s】悄然绽放！（活力 +%d）" % [item_name, vit_bonus])
	else:
		_set_status("花朵杂交成功：【%s】悄然绽放！" % item_name)
	_autosave()


func _on_vitality_changed(current_vitality: int, level: int, level_start: int, next_threshold: int) -> void:
	top_bar_ui.update_vitality(current_vitality, level, level_start, next_threshold)


func _on_vitality_leveled_up(new_level: int, milestone: Dictionary) -> void:
	if _is_initializing or not draft_manager.is_explore_mode():
		return

	top_bar_ui.play_level_up_star_pop()
	feedback_manager.play_sfx("codex_unlock")
	feedback_manager.trigger_haptic(30)

	var milestone_toast: String = str(milestone.get("toast", ""))
	if not milestone.is_empty():
		var action: String = str(milestone.get("action", ""))
		var val: int = int(milestone.get("value", 0))
		match action:
			"expand_radius":
				expansion_manager.expand_to_radius(val, true)
			"unlock_layer":
				if expansion_manager.vertical_layers_enabled:
					expansion_manager.unlock_layer(val, milestone_toast)
				else:
					economy_manager.add_dew(30)
					milestone_toast = "达到 Lv.%d！获赠 +30 露珠（纵向分层将于 Phase 4 开放）" % new_level

	_pending_draft_level = new_level
	_pending_draft_toast = milestone_toast
	draft_manager.queue_draft_roll(1)
	_refresh_depleted_banner()
	_try_open_pending_draft()


func _try_open_pending_draft() -> void:
	if not draft_manager.is_explore_mode():
		return
	if draft_pack_modal_ui.is_open() or bottle_seal_summary_ui.is_open():
		return
	if reaction_engine.has_pending_reactions():
		return
	if draft_manager.get_queued_draft_count() <= 0:
		return

	var packs: Array[Dictionary] = draft_manager.pop_next_queued_draft(grid_manager.unlocked_layers)
	if packs.is_empty():
		return
	bottom_dock_ui.deselect_all()
	grid_manager.set_placement_grid_visible(false, 0.14)
	draft_pack_modal_ui.show_draft_packs(packs, _pending_draft_level, _pending_draft_toast)
	_pending_draft_toast = ""


func _on_draft_pack_selected(pack_index: int) -> void:
	var chosen: Dictionary = draft_manager.choose_pack(pack_index)
	if not chosen.is_empty():
		feedback_manager.play_sfx("bell_twinkle")
		feedback_manager.trigger_haptic(20)
		_set_status("领取【%s】补给包，手牌已续杯！" % str(chosen.get("name", "")))
	_refresh_depleted_banner()
	_autosave()

	if draft_manager.get_queued_draft_count() > 0:
		var tw := create_tween()
		tw.tween_interval(0.24)
		tw.tween_callback(_try_open_pending_draft)


func _on_draft_mode_changed(mode: int) -> void:
	top_bar_ui.update_game_mode(mode)
	bottom_dock_ui.update_inventory(draft_manager.get_inventory(), draft_manager.is_explore_mode())
	_sync_snack_slot()
	_sync_right_layer_bar()
	_refresh_depleted_banner()


func _on_draft_inventory_changed(inventory: Dictionary) -> void:
	bottom_dock_ui.update_inventory(inventory, draft_manager.is_explore_mode())
	_refresh_depleted_banner()


func _on_hand_depleted() -> void:
	_refresh_depleted_banner()
	if not _is_initializing and draft_manager.is_explore_mode() and not draft_manager.has_pending_draft():
		_set_status("手牌已用完 · 可继续照料触发升级，或随时点击【封瓶珍藏】")


func _refresh_depleted_banner() -> void:
	var show_banner: bool = (
		draft_manager.is_explore_mode()
		and draft_manager.get_total_remaining_cards() == 0
		and not draft_manager.has_pending_draft()
		and not reaction_engine.has_pending_reactions()
		and not bottle_seal_summary_ui.is_open()
	)
	bottom_dock_ui.set_hand_depleted_notice(show_banner)


func _on_dew_changed(new_amount: int, delta: int) -> void:
	var animate: bool = delta != 0 and not _is_initializing
	top_bar_ui.update_dew_count(new_amount, animate)
	if desktop_pet_overlay_ui != null:
		desktop_pet_overlay_ui.update_dew(new_amount, -1.0, animate)


func _on_dew_rate_updated(per_min: float) -> void:
	top_bar_ui.update_dew_rate(per_min)
	if desktop_pet_overlay_ui != null:
		desktop_pet_overlay_ui.update_dew(economy_manager.dew, per_min, false)


func _on_wishes_updated(active_wishes: Array[Dictionary]) -> void:
	wish_bubble_ui.set_wishes(active_wishes)
	_refresh_ui_blockers()


func _on_wish_bubble_clicked(wish_instance: Dictionary) -> void:
	feedback_manager.play_ui_click()
	var key: Vector3i = wish_instance["key"] as Vector3i
	var wd: Dictionary = wish_instance.get("data", {}) as Dictionary
	var creature_name: String = item_database.get_item_name(str(wd.get("creature_id", "")))
	var wish_text: String = str(wd.get("text", ""))
	var ctype: String = str(wd.get("condition_type", ""))

	if ctype == "feed_item":
		var feed_res: String = wish_manager.try_quick_feed_wish(key)
		if feed_res == "fed":
			return
		elif feed_res == "no_snack":
			var snack_name: String = item_database.get_item_name(str(wd.get("target_item_id", "")))
			_set_status("%s：%s（当前背包缺少【%s】）" % [creature_name, wish_text, snack_name])
			return

	_set_status("%s的心愿：%s（奖 +%d活力 / +%d露珠）" % [
		creature_name,
		wish_text,
		int(wd.get("reward_vitality", 40)),
		int(wd.get("reward_dew", 25)),
	])


func _on_wish_fulfilled(wish_instance: Dictionary) -> void:
	if wish_instance.has("key"):
		grid_manager.trigger_creature_celebrate_3d(wish_instance["key"] as Vector3i)
	var wd: Dictionary = wish_instance.get("data", {}) as Dictionary
	var creature_name: String = item_database.get_item_name(str(wd.get("creature_id", "")))
	var bonus_id: String = str(wd.get("bonus_item_id", ""))
	var bonus_text: String = (" + %s×1" % item_database.get_item_name(bonus_id)) if not bonus_id.is_empty() else ""
	_set_status("满足了 %s 的心愿！活力 +%d · 露珠 +%d%s" % [
		creature_name,
		int(wd.get("reward_vitality", 40)),
		int(wd.get("reward_dew", 25)),
		bonus_text,
	])
	_autosave()


func _on_seal_bottle_requested() -> void:
	if bottle_seal_summary_ui.is_open() or draft_pack_modal_ui.is_open():
		return
	feedback_manager.play_ui_click()
	bottom_dock_ui.deselect_all()
	bottom_dock_ui.set_hand_depleted_notice(false)
	grid_manager.set_placement_grid_visible(false, 0.14)
	raycast_selector.clear_selection()
	run_settlement_manager.seal_current_bottle()


func _on_bottle_sealed(summary: Dictionary) -> void:
	_autosave()
	var tw := create_tween()
	tw.tween_interval(0.55)
	tw.tween_callback(func() -> void:
		bottle_seal_summary_ui.show_summary(summary)
	)


func _on_new_run_requested() -> void:
	feedback_manager.play_ui_click()
	_start_fresh_explore_run()


func _on_continue_viewing_requested() -> void:
	feedback_manager.play_ui_click()
	_set_status("已封瓶珍藏！可点右上角相机拍照留念，或随时再次点击【封瓶珍藏】开新瓶")


func _start_fresh_explore_run() -> void:
	reaction_engine.clear_pending_queue()
	raycast_selector.clear_selection()
	wish_manager.clear_all_wishes()
	cluster_merge_system.reset_clusters()
	_awarded_waterfall_edges.clear()
	_pending_draft_toast = ""
	terrarium_jar.reset_cork()

	_suppress_autosave = true
	grid_manager.clear_all(false, false, false, true)
	plant_growth_system.reset_all_plants()
	idle_bubble_system.recompute_rates()
	expansion_manager.reset_to_initial_radius(true)
	elevation_hydro_system.recompute_waterfalls()
	vitality_manager.reset_run()
	draft_manager.set_game_mode(DraftManager.GameMode.EXPLORE)
	draft_manager.reset_starting_hand()
	_suppress_autosave = false

	_sync_all_hud()
	_refresh_depleted_banner()
	_autosave()
	_set_status("已开启新一瓶探索！14 张起手元素已就绪")


func _on_mood_cycle_requested() -> void:
	feedback_manager.play_ui_click()
	atmosphere_manager.cycle_mood()


func _on_atmosphere_mood_changed(mood: int, mood_name: String) -> void:
	top_bar_ui.update_mood_state(mood)
	if desktop_pet_overlay_ui != null:
		desktop_pet_overlay_ui.update_mood(mood)
	idle_bubble_system.set_mood(mood)
	if not _is_initializing:
		_set_status("切换氛围：%s" % mood_name)
		_autosave()


func _sync_gacha_badge() -> void:
	if top_bar_ui == null or gacha_draft_system == null:
		return
	top_bar_ui.update_gacha_badge(gacha_draft_system.get_daily_free_remaining(), gacha_draft_system.get_free_tickets())


func _on_gacha_requested() -> void:
	feedback_manager.play_ui_click()
	gacha_modal_ui.open_modal()


func _on_gacha_pull_finished(results: Array[Dictionary]) -> void:
	_sync_gacha_badge()
	_sync_all_hud()
	if not results.is_empty():
		var parts: PackedStringArray = PackedStringArray()
		for r: Dictionary in results:
			parts.append(str(r.get("name", r.get("id", ""))))
		_set_status("礼盒三选一收获：%s" % "、".join(parts))
	_schedule_autosave()


func _is_any_modal_or_photo_open() -> bool:
	if top_bar_ui != null and top_bar_ui.is_photo_mode():
		return true
	if gacha_modal_ui != null and gacha_modal_ui.is_open():
		return true
	if codex_popup_ui != null and codex_popup_ui.is_open():
		return true
	if shelf_home_ui != null and shelf_home_ui.is_open():
		return true
	if draft_pack_modal_ui != null and draft_pack_modal_ui.is_open():
		return true
	if bottle_seal_summary_ui != null and bottle_seal_summary_ui.is_open():
		return true
	if order_checklist_ui != null and order_checklist_ui.is_modal_open():
		return true
	if random_event_ui != null and random_event_ui.is_dialog_open():
		return true
	return false


func _process(_delta: float) -> void:
	if bubble_swipe_collector != null:
		var suppress_bubbles: bool = _is_any_modal_or_photo_open()
		if bubble_swipe_collector.visible == suppress_bubbles:
			bubble_swipe_collector.set_suppressed(suppress_bubbles)


func _on_bubble_ready(screen_pos: Vector2, amount: int, color: Color, golden: bool) -> void:
	if _is_any_modal_or_photo_open():
		return
	bubble_swipe_collector.spawn_bubble(screen_pos, amount, color, golden)


func _on_tile_bubble_ready(tile_key: Vector3i, screen_pos: Vector2, amount: int, golden: bool) -> void:
	if _is_any_modal_or_photo_open():
		return
	bubble_swipe_collector.spawn_tile_bubble(tile_key, screen_pos, amount, golden)


func _on_dew_pill_tapped() -> void:
	if _is_any_modal_or_photo_open():
		return
	var collected: int = bubble_swipe_collector.collect_all_bubbles()
	if collected > 0:
		_set_status("已一键收取瓶内 %d 颗晶莹晨露！" % collected)
	else:
		var rate: float = idle_bubble_system.get_total_dew_per_min() if idle_bubble_system != null else 0.0
		if rate > 0.05:
			_set_status("当前凝露速度 +%d/分 · 成熟植物会持续凝结晨露，静置也会柔和自动入账" % int(round(rate)))
		else:
			_set_status("暂未凝露 · 浇水催熟或静候植物成熟绽放后就会结出晶莹晨露")


func _on_plant_matured(_key: Vector3i, item_id: String) -> void:
	if _is_initializing:
		return
	_set_status("【%s】成熟绽放！枝叶间凝结出了晶莹晨露，可触发合体与杂交" % item_database.get_item_name(item_id))
	_schedule_autosave()


func _on_golden_rain_triggered(duration_sec: float) -> void:
	idle_bubble_system.set_event_boost(3.0, duration_sec)
	if _is_initializing:
		return
	_set_status("传说祝福触发【黄金星露雨】！%d 秒内全瓶产泡 ×3，幼苗飞速绽放！" % int(duration_sec))
	feedback_manager.play_sfx("harp_sparkle")


func _on_codex_requested() -> void:
	codex_popup_ui.open_modal()


func _on_reset_confirmed() -> void:
	reaction_engine.clear_pending_queue()
	raycast_selector.clear_selection()
	wish_manager.clear_all_wishes()
	cluster_merge_system.reset_clusters()
	_awarded_waterfall_edges.clear()
	terrarium_jar.reset_cork()
	_suppress_autosave = true
	grid_manager.clear_all(true, false, true, true)
	plant_growth_system.reset_all_plants()
	idle_bubble_system.recompute_rates()
	elevation_hydro_system.recompute_waterfalls()
	_suppress_autosave = false
	_autosave()
	_set_status("已重置瓶内 %d 格物件与地形高度（已解锁图鉴已保留）" % grid_manager.get_unlocked_surface_count())


func _on_random_animal_recruited(animal_id: String, result: Dictionary) -> void:
	if idle_bubble_system != null:
		idle_bubble_system.mark_dirty()
	_sync_gacha_badge()
	_sync_all_hud()
	if not _is_initializing:
		var kind_txt: String = "奇迹留宿" if bool(result.get("is_miracle", false)) else "好感满值"
		_set_status("%s成功！【%s】永久入驻了你的生态瓶" % [kind_txt, item_database.get_item_name(animal_id)])
	_schedule_autosave()


func _on_random_visitor_interacted(_result: Dictionary) -> void:
	_sync_gacha_badge()
	_sync_all_hud()
	_schedule_autosave()


func _on_random_event_triggered(_data: Dictionary) -> void:
	if not _is_initializing:
		_schedule_autosave()


func _on_photo_mode_toggled(enabled: bool) -> void:
	feedback_manager.play_ui_click()
	_photo_tap_finger = -1
	_photo_tap_drag_dist = 0.0
	bottom_dock_ui.visible = not enabled
	left_tool_bar_ui.visible = not enabled
	right_layer_bar_ui.visible = (not enabled) and grid_manager.use_expansion_mode
	raycast_selector.interaction_enabled = (not enabled) and (not tool_controller.is_care_tool_active())
	codex_popup_ui.set_toast_suppressed(enabled)
	wish_bubble_ui.set_suppressed(enabled)
	order_checklist_ui.set_hud_suppressed(enabled)
	if random_event_ui != null:
		random_event_ui.set_suppressed(enabled)
	if enabled:
		tool_controller.set_active_tool(ToolController.ToolType.NONE)
		grid_manager.set_placement_grid_visible(false, 0.12)
		codex_popup_ui.close_modal()
		gacha_modal_ui.close_modal()
		bubble_swipe_collector.set_collection_enabled(false)
		bubble_swipe_collector.clear_bubbles()
		raycast_selector.clear_selection()
	else:
		bubble_swipe_collector.set_collection_enabled(true)
		_set_status("已退出拍照模式")


func _on_shake_detected(_intensity: float) -> void:
	atmosphere_manager.trigger_seasonal_burst()


func _on_seasonal_burst_triggered(particle_kind: String) -> void:
	if top_bar_ui.is_photo_mode():
		return
	var kind_label: String = "樱花花瓣"
	if particle_kind == "leaves":
		kind_label = "秋日落叶"
	elif particle_kind == "fireflies":
		kind_label = "林间萤火虫"
	_set_status("摇动玻璃瓶：%s轻柔飘落" % kind_label)


func _on_tool_changed(mode: int, item_id: String) -> void:
	if not _is_initializing:
		feedback_manager.play_ui_click()
	match mode:
		BottomDockUI.ToolMode.PLACE:
			tool_controller.set_active_tool(ToolController.ToolType.PLACE)
			grid_manager.set_placement_grid_visible(true, 0.22)
			var item_data: Dictionary = item_database.get_item(item_id)
			var item_name: String = str(item_data.get("name", item_id))
			var desc: String = str(item_data.get("description", ""))
			_set_status("【%s】%s" % [item_name, desc])
		BottomDockUI.ToolMode.CLEAR:
			tool_controller.set_active_tool(ToolController.ToolType.SHOVEL)
			grid_manager.set_placement_grid_visible(false, 0.18)
			_set_status("【小铲子】点物件先清空、点空山坡降一层海拔")
		_:
			if tool_controller.get_active_tool() == ToolController.ToolType.PLACE:
				tool_controller.set_active_tool(ToolController.ToolType.NONE)
			grid_manager.set_placement_grid_visible(false, 0.20)
			raycast_selector.fade_out_highlight(0.20)
			if tool_controller.get_active_tool() == ToolController.ToolType.NONE:
				_set_status("【把玩观赏】轻点物件互动，单指旋转 · 双指缩放与平移" if UITheme.is_mobile_touch() else "【把玩观赏】轻点物件互动，拖动旋转 / 滚轮缩放 / 右键平移")


func _on_tile_selected_3d(key: Vector3i) -> void:
	var coord: Vector2i = HexMath.key_to_2d(key)
	var active_t: int = tool_controller.get_active_tool()
	if active_t == ToolController.ToolType.SHOVEL or bottom_dock_ui.get_active_mode() == BottomDockUI.ToolMode.CLEAR:
		var dig_result: String = elevation_hydro_system.try_dig_or_clear_3d(key, true)
		match dig_result:
			"cleared_item":
				raycast_selector.fade_out_highlight(0.25)
			"lowered_elevation":
				var rem_h: int = grid_manager.get_elevation_3d(key)
				_set_status("已挖低山坡至海拔 %d 层" % rem_h)
				raycast_selector.fade_out_highlight(0.25)
			"locked":
				_set_status("该地块为固有山石，无法铲除")
			_:
				_set_status("格子 (%d, %d) 已是空平地" % [coord.x, coord.y])
		return

	var mode: int = bottom_dock_ui.get_active_mode()
	match mode:
		BottomDockUI.ToolMode.PLACE:
			var item_id: String = bottom_dock_ui.get_selected_item_id()
			if item_id.is_empty():
				return
			if not draft_manager.can_place(item_id):
				_set_status("手牌中【%s】已用完，升级可抽取补给包续杯" % item_database.get_item_name(item_id))
				return
			if elevation_hydro_system.try_raise_terrain_if_same(key, item_id):
				draft_manager.consume_item(item_id)
				if draft_manager.is_explore_mode():
					vitality_manager.add_vitality(PLACEMENT_BASE_VITALITY)
				var new_h: int = grid_manager.get_elevation_3d(key)
				_set_status("已堆高 %s 至海拔 %d 层（高处放水可生成瀑布）" % [item_database.get_item_name(item_id), new_h])
				grid_manager.fade_out_placement_grid_after_place(0.30)
				raycast_selector.fade_out_highlight(0.30)
				return
			if grid_manager.place_item_3d(key, item_id, true):
				draft_manager.consume_item(item_id)
				if draft_manager.is_explore_mode():
					vitality_manager.add_vitality(PLACEMENT_BASE_VITALITY)
				grid_manager.fade_out_placement_grid_after_place(0.30)
				raycast_selector.fade_out_highlight(0.30)
		_:
			if not grid_manager.interact_cell_3d(key):
				_set_status("空草地 (%d, %d) · 点击下方元素即可建造" % [coord.x, coord.y])
			raycast_selector.fade_out_highlight(0.30)


func _on_selection_cleared() -> void:
	pass


func _on_item_placed_3d(key: Vector3i, item_id: String, replaced_item_id: String) -> void:
	var coord: Vector2i = HexMath.key_to_2d(key)
	var new_name: String = item_database.get_item_name(item_id)
	if replaced_item_id.is_empty():
		_set_status("已放置：%s (%d, %d)" % [new_name, coord.x, coord.y])
	else:
		var old_name: String = item_database.get_item_name(replaced_item_id)
		_set_status("已替换：%s → %s (%d, %d)" % [old_name, new_name, coord.x, coord.y])
	if not reaction_engine.has_pending_reactions():
		_schedule_autosave()
	_evaluate_order_if_active()


func _on_item_cleared_3d(key: Vector3i, removed_item_id: String) -> void:
	var coord: Vector2i = HexMath.key_to_2d(key)
	var old_name: String = item_database.get_item_name(removed_item_id)
	var elev: int = grid_manager.get_elevation_3d(key)
	if elev > 0:
		_set_status("已清空 %s（保留 %d 层山坡，再点可挖低）" % [old_name, elev])
	else:
		_set_status("已清空：%s (%d, %d)" % [old_name, coord.x, coord.y])
	_schedule_autosave()
	_evaluate_order_if_active()


func _on_tile_elevation_changed(_key: Vector3i, _new_elevation: int, _old_elevation: int) -> void:
	if not _is_initializing:
		_schedule_autosave()
		_evaluate_order_if_active()


func _on_item_interacted_3d(key: Vector3i, item_id: String) -> void:
	var coord: Vector2i = HexMath.key_to_2d(key)
	var item_data: Dictionary = item_database.get_item(item_id)
	var item_name: String = str(item_data.get("name", item_id))
	var desc: String = str(item_data.get("description", ""))

	# 未成熟植物：优先消耗 1 个「魔法催熟露」立刻推进 300 秒，否则提示剩余成长时间
	if plant_growth_system != null and plant_growth_system.has_plant(key) and plant_growth_system.get_stage(key) < PlantGrowthSystem.STAGE_MATURE:
		var stage: int = plant_growth_system.get_stage(key)
		if plant_growth_system.use_growth_potion(key):
			_set_status("对 %s 使用了魔法催熟露：成长立刻推进 300 秒！" % item_name)
			_schedule_autosave()
			return
		var remaining: float = plant_growth_system.get_remaining_sec(key)
		var stage_name: String = "幼苗期" if stage == PlantGrowthSystem.STAGE_SEEDLING else "成长期"
		_set_status("%s 正在%s，还需 %.0f 秒成熟 · 按住小喷壶 15 倍速催熟，或抽到催熟露后轻点立即加速" % [item_name, stage_name, remaining])
		return

	var overlays: Array[String] = grid_manager.get_overlays_3d(key)
	var pet_reactions: Dictionary = {
		"cat": "开心地原地蹦起，发出满足的呼噜声~",
		"frog": "呱呱连跳了好几下，水花四溅！",
		"capybara": "淡定地晃了晃脑袋，头顶橘子稳稳的~",
		"snail": "害羞地缩了缩壳，又探出触角打招呼！",
		"ladybug": "振翅转了个小圆圈，落回草叶旁~",
		"sparrow": "啾啾蹦跳着歪头看你！",
		"squirrel": "兴奋地原地翻身转了一圈，抱紧松果！",
		"blue_butterfly": "洒下星光螺旋飞舞了一大圈~",
		"hedgehog": "团成圆球弹跳了一下，背上果子晃呀晃！",
		"mole": "咻地探出矿工帽，抖了抖身上的泥土！",
		"star_owl": "展翅盘旋一圈，咕咕叫着朝你歪头~",
		"aurora_deer": "优雅地踏步轻跃，鹿角泛起微光！",
	}
	if str(item_data.get("category", "")) == "animal":
		var line: String = str(pet_reactions.get(item_id, "开心地蹦了蹦！"))
		_set_status("轻轻摸了摸【%s】：%s" % [item_name, line])
	elif overlays.is_empty():
		_set_status("轻点 %s (%d, %d)：%s" % [item_name, coord.x, coord.y, desc])
	else:
		var ov_names: PackedStringArray = PackedStringArray()
		var first_pet_line: String = ""
		for ov_id: String in overlays:
			ov_names.append(item_database.get_item_name(ov_id))
			if first_pet_line.is_empty() and pet_reactions.has(ov_id):
				first_pet_line = " · %s%s" % [item_database.get_item_name(ov_id), str(pet_reactions[ov_id])]
		_set_status("轻点 %s（伴生：%s）%s" % [item_name, "、".join(ov_names), first_pet_line])


func _on_reaction_triggered_3d(key: Vector3i, reaction_data: Dictionary, _is_new_unlock: bool) -> void:
	var title: String = str(reaction_data.get("codex_title", ""))
	var result_id: String = str(reaction_data.get("result_id", ""))
	var result_name: String = item_database.get_item_name(result_id)
	var vit_reward: int = int(reaction_data.get("vitality_reward", 25))
	# 地心紫水晶跨层滋养：正下方存在紫水晶时活力奖励 +25%
	var boosted: bool = (key.x == GridManager.LAYER_SURFACE and cross_layer_system.has_crystal_boost_below(HexMath.key_to_2d(key)))
	if boosted:
		vit_reward = int(roundf(float(vit_reward) * 1.25))
	if draft_manager.is_explore_mode() and not _is_initializing:
		vitality_manager.add_vitality(vit_reward)
		var boost_tag: String = " · 紫水晶加成!" if boosted else ""
		_set_status("生态反应「%s」：%s 出现了！（活力 +%d%s）" % [title, result_name, vit_reward, boost_tag])
	else:
		_set_status("生态反应「%s」：%s 出现了！" % [title, result_name])


func _on_codex_unlocked(reaction_data: Dictionary, unlocked_count: int, total_count: int) -> void:
	top_bar_ui.update_codex_progress(unlocked_count, total_count)
	codex_popup_ui.show_unlock_toast(reaction_data, unlocked_count, total_count)
	_schedule_autosave()


func _on_cascade_finished() -> void:
	_schedule_autosave()
	_evaluate_order_if_active()
	_refresh_depleted_banner()
	_try_open_pending_draft()


## 防抖自动存档：放置 / 清除等高频操作不在关键帧同步写盘，合并到 0.35s 后执行
func _schedule_autosave() -> void:
	if _suppress_autosave or disable_persistence or (order_manager != null and order_manager.is_order_active()):
		return
	_pending_autosave = true
	if _autosave_timer != null and is_instance_valid(_autosave_timer):
		_autosave_timer.start(AUTOSAVE_DEBOUNCE_SEC)


func _flush_pending_autosave() -> void:
	if not _pending_autosave:
		return
	_pending_autosave = false
	_autosave()


func _autosave() -> void:
	# 委托临时关卡不覆盖玩家的探索局与沙盒瓶存档槽
	if _suppress_autosave or disable_persistence or (order_manager != null and order_manager.is_order_active()):
		return
	save_manager.save_game(
		grid_manager,
		reaction_engine,
		"",
		atmosphere_manager.get_current_mood(),
		_build_save_managers()
	)


func _set_status(text: String) -> void:
	if _is_initializing:
		return
	if desktop_pet_manager != null and desktop_pet_manager.is_active() and desktop_pet_manager.compact_mode:
		if desktop_pet_overlay_ui != null:
			desktop_pet_overlay_ui.show_pet_toast(text)
		return
	if top_bar_ui != null:
		top_bar_ui.show_brief_status(text)


# ============================================================
# 桌面常驻挂件 / 桌宠形态编排（仅桌面端或测试显式激活时生效）
# ============================================================

func _setup_desktop_pet_integration() -> void:
	if desktop_pet_manager == null or desktop_pet_overlay_ui == null:
		return
	desktop_pet_overlay_ui.setup(desktop_pet_manager)
	desktop_pet_overlay_ui.update_dew(economy_manager.dew, idle_bubble_system.get_total_dew_per_min(), false)
	desktop_pet_overlay_ui.update_mood(atmosphere_manager.get_current_mood())

	desktop_pet_manager.compact_mode_changed.connect(_on_desktop_compact_mode_changed)
	desktop_pet_manager.transparent_bg_changed.connect(_on_desktop_transparent_changed)
	desktop_pet_manager.always_on_top_changed.connect(_on_desktop_always_on_top_changed)
	desktop_pet_manager.muted_changed.connect(_on_desktop_muted_changed)
	desktop_pet_manager.size_preset_changed.connect(_on_desktop_size_preset_changed)
	desktop_pet_manager.collect_all_dew_requested.connect(_on_dew_pill_tapped)
	desktop_pet_manager.mood_cycle_requested.connect(_on_mood_cycle_requested)
	desktop_pet_manager.shake_requested.connect(func() -> void: atmosphere_manager.trigger_seasonal_burst())
	desktop_pet_manager.quit_requested.connect(_on_desktop_quit_requested)

	if desktop_pet_manager.is_active():
		_apply_desktop_pet_layout()
		_on_desktop_transparent_changed(desktop_pet_manager.transparent_bg)


func _on_desktop_compact_mode_changed(_compact: bool) -> void:
	_apply_desktop_pet_layout()
	if not _is_initializing:
		if desktop_pet_manager.compact_mode:
			_set_status("已切换为透明桌宠挂件（右键拖拽移位 / Tab 展开造景）")
		else:
			_set_status("已展开完整造景模式（Tab 可随时收起回桌宠）")


func _apply_desktop_pet_layout() -> void:
	if desktop_pet_manager == null or not desktop_pet_manager.is_active():
		return
	var is_compact: bool = desktop_pet_manager.compact_mode
	jar_camera_rig.set_right_mouse_pan_enabled(false)
	jar_camera_rig.set_widget_compact_mode(is_compact)
	bubble_swipe_collector.set_compact_widget_mode(is_compact)
	bubble_swipe_collector.set_hud_dew_target_override(
		Callable(desktop_pet_overlay_ui, "get_compact_dew_target") if is_compact else Callable()
	)

	if is_compact:
		UITheme.desktop_top_inset = 0.0
		if top_bar_ui.is_photo_mode():
			top_bar_ui.set_photo_mode(false)
		tool_controller.set_active_tool(ToolController.ToolType.NONE)
		bottom_dock_ui.deselect_all()
		grid_manager.set_placement_grid_visible(false, 0.12)
		raycast_selector.clear_selection()
		raycast_selector.interaction_enabled = true
		codex_popup_ui.close_modal()
		gacha_modal_ui.close_modal()
		shelf_home_ui.close_modal()
		top_bar_ui.visible = false
		bottom_dock_ui.visible = false
		left_tool_bar_ui.visible = false
		right_layer_bar_ui.visible = false
		wish_bubble_ui.set_suppressed(true)
	else:
		UITheme.desktop_top_inset = 64.0
		top_bar_ui.visible = true
		var in_photo: bool = top_bar_ui.is_photo_mode()
		bottom_dock_ui.visible = not in_photo
		left_tool_bar_ui.visible = not in_photo
		_sync_right_layer_bar()
		wish_bubble_ui.set_suppressed(in_photo)
		top_bar_ui.call("_apply_safe_layout")
		bottom_dock_ui.call("_apply_safe_layout")
		left_tool_bar_ui.call("_apply_safe_layout")
		right_layer_bar_ui.call("_apply_safe_layout")

	_refresh_ui_blockers()


func _on_desktop_transparent_changed(enabled: bool) -> void:
	atmosphere_manager.set_desktop_transparent_mode(enabled)
	if not _is_initializing:
		_set_status("已切换：透明玻璃瓶背景" if enabled else "已切换：柔和阳光窗台背景")


func _on_desktop_always_on_top_changed(enabled: bool) -> void:
	if not _is_initializing:
		_set_status("已始终置顶窗口" if enabled else "已取消窗口置顶")


func _on_desktop_muted_changed(is_muted: bool) -> void:
	if not _is_initializing:
		_set_status("已开启静音（摸鱼挂机模式）" if is_muted else "已恢复环境音与音效")


func _on_desktop_size_preset_changed(preset: String) -> void:
	if not _is_initializing:
		var lbl: String = "小巧 (S)" if preset == "S" else ("大瓶 (L)" if preset == "L" else "适中 (M)")
		_set_status("桌宠窗口尺寸：%s" % lbl)


func _on_desktop_quit_requested() -> void:
	_flush_pending_autosave()
	_autosave()
	get_tree().quit()
