extends SceneTree

## 《掌中生态瓶》桌面常驻挂件 / 桌宠形态自动化验收测试脚本
## 运行方式：
## godot4 --headless --path /home/jichi/PocketTerrarium --script res://tests/verify_desktop_pet.gd

const TEST_SAVE_PATH: String = "user://test_desktop_pet_save.json"
const TEST_PREFS_PATH: String = "user://test_desktop_pet_prefs.json"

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


func _cleanup_files() -> void:
	for p: String in [TEST_SAVE_PATH, TEST_PREFS_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _run_all_tests() -> void:
	print("=== Pocket Terrarium Desktop Pet Widget Verification Suite ===")
	_cleanup_files()
	UITheme.desktop_top_inset = 0.0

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

	var pet_mgr: DesktopPetManager = main.get_node("DesktopPetManager") as DesktopPetManager
	var pet_ui: DesktopPetOverlayUI = main.get_node("UIRoot/DesktopPetOverlayUI") as DesktopPetOverlayUI
	var top_bar: TopBarUI = main.get_node("UIRoot/TopBarUI") as TopBarUI
	var bottom_dock: BottomDockUI = main.get_node("UIRoot/BottomDockUI") as BottomDockUI
	var left_bar: LeftToolBarUI = main.get_node("UIRoot/LeftToolBarUI") as LeftToolBarUI
	var right_bar: RightLayerBarUI = main.get_node("UIRoot/RightLayerBarUI") as RightLayerBarUI
	var atmo: AtmosphereManager = main.get_node("AtmosphereManager") as AtmosphereManager
	var jar: TerrariumJar = main.get_node("TerrariumJar") as TerrariumJar
	var backdrop: MeshInstance3D = main.get_node("JarCameraRig/PitchPivot/Camera3D/StudioBackdrop") as MeshInstance3D
	var world_env: WorldEnvironment = main.get_node("WorldEnvironment") as WorldEnvironment
	var eco: EconomyManager = main.get_node("EconomyManager") as EconomyManager
	var bubbles: BubbleSwipeCollector = main.get_node("UIRoot/BubbleSwipeCollector") as BubbleSwipeCollector

	# 1. Headless 默认零侵入
	print("\n-- [1] Default Headless Non-Invasive State --")
	_assert(pet_mgr != null and pet_ui != null, "DesktopPetManager & DesktopPetOverlayUI exist in Main scene")
	_assert(not pet_mgr.is_active(), "DesktopPetManager stays dormant in headless mode by default")
	_assert(not pet_ui.visible, "DesktopPetOverlayUI hidden when inactive")
	_assert(top_bar.visible and bottom_dock.visible, "Standard HUD remains visible when desktop pet is dormant")
	_assert(is_zero_approx(UITheme.desktop_top_inset), "UITheme.desktop_top_inset is 0 when dormant")

	# 2. 激活桌面常驻挂件模式（默认：透明玻璃瓶置顶 + 完整交互造景 UI，按钮全适配可见）
	print("\n-- [2] Activate Desktop Transparent Mode (Full Adapted UI Default) --")
	pet_mgr.activate_for_test(TEST_PREFS_PATH)
	await process_frame

	_assert(pet_mgr.is_active(), "DesktopPetManager activated for test")
	_assert((not pet_mgr.compact_mode) and pet_mgr.transparent_bg and pet_mgr.always_on_top,
		"Default desktop state: compact=false (full UI visible), transparent_bg=true, always_on_top=true")
	_assert(pet_ui.visible, "DesktopPetOverlayUI becomes visible")
	_assert(top_bar.visible and bottom_dock.visible and left_bar.visible and right_bar.visible,
		"Default desktop transparent mode keeps all game HUD buttons visible")
	_assert(UITheme.desktop_top_inset >= 60.0,
		"UITheme.desktop_top_inset reserves space for desktop title bar (%.1f)" % UITheme.desktop_top_inset)
	var insets: Dictionary = UITheme.get_safe_insets(root)
	_assert(float(insets["top"]) >= 60.0, "get_safe_insets reflects desktop_top_inset")
	_assert(atmo.is_desktop_transparent_mode() and jar.is_desktop_transparent_mode(),
		"AtmosphereManager and TerrariumJar switched into desktop transparent mode")
	_assert(not backdrop.visible, "StudioBackdrop mesh hidden in transparent glass bottle mode")
	_assert(world_env.environment.background_mode == Environment.BG_CLEAR_COLOR and not world_env.environment.fog_enabled,
		"WorldEnvironment uses BG_CLEAR_COLOR and disables depth fog in transparent mode")

	# 切换昼夜（日落 + 星夜微雨）后仍保持透明背景与无雾，且夜光/星雨生效
	atmo.set_mood(AtmosphereManager.Mood.STARRY_RAIN, true)
	await process_frame
	_assert(world_env.environment.background_mode == Environment.BG_CLEAR_COLOR and not world_env.environment.fog_enabled,
		"STARRY_RAIN preserves transparent clear color & fog_enabled=false")
	_assert(atmo.get_night_glow_factor() >= 0.95, "STARRY_RAIN still enables night glow inside the glass jar")

	# 3. 切回阳光窗台背景再切回透明背景
	print("\n-- [3] Toggle Transparent Glass vs Tabletop Studio Backdrop --")
	pet_mgr.set_transparent_bg(false)
	await process_frame
	_assert(not atmo.is_desktop_transparent_mode() and backdrop.visible,
		"Turning off transparent_bg restores StudioBackdrop")
	_assert(world_env.environment.background_mode == Environment.BG_COLOR and world_env.environment.fog_enabled,
		"STARRY_RAIN restores BG_COLOR and depth fog when studio backdrop enabled")

	pet_mgr.set_transparent_bg(true)
	await process_frame
	_assert(atmo.is_desktop_transparent_mode() and not backdrop.visible,
		"Re-enabling transparent_bg hides StudioBackdrop again")

	# 4. 完整透明造景态 ⇄ 纯净精简桌宠挂件态（含独立 content_scale_size 适配）
	print("\n-- [4] Toggle Full Transparent Mode <-> Compact Pet Widget Mode --")
	_assert(pet_mgr.get_target_content_scale_size() == DesktopPetManager.EXPANDED_CONTENT_SCALE_SIZE,
		"Expanded desktop mode uses 720x1280 content scale")
	pet_mgr.set_compact_mode(true)
	await process_frame
	_assert(pet_mgr.compact_mode and not top_bar.visible and not bottom_dock.visible and not left_bar.visible and not right_bar.visible,
		"Compact pet mode hides full mobile HUD panels")
	_assert(is_zero_approx(UITheme.desktop_top_inset),
		"UITheme.desktop_top_inset resets to 0 in compact pet mode")
	_assert(pet_mgr.get_target_content_scale_size() == DesktopPetManager.COMPACT_CONTENT_SCALE_SIZE,
		"Compact pet mode switches content scale to 420x560 for crisp desktop buttons")

	pet_mgr.set_compact_mode(false)
	await process_frame
	_assert(not pet_mgr.compact_mode and top_bar.visible and bottom_dock.visible and left_bar.visible,
		"Expanding back restores all HUD controls")

	# 切回精简态测试挂机收露珠、尺寸与失焦降帧
	pet_mgr.set_compact_mode(true)
	await process_frame

	# 5. 摸鱼挂机收露珠、尺寸预设、静音与失焦省电帧率
	print("\n-- [5] Idle Dew Collection, Sizes, Mute & Power-Save FPS --")
	var dew_before: int = eco.dew
	bubbles.spawn_bubble(Vector2(200.0, 260.0), 15, Color("#8FE4F7"), false)
	bubbles.spawn_bubble(Vector2(240.0, 300.0), 25, Color("#F4C95D"), true)
	await process_frame
	_assert(bubbles.get_visible_bubble_count() == 2, "Spawned 2 dew bubbles in compact pet mode")
	pet_mgr.collect_all_dew_requested.emit()
	await process_frame
	_assert(eco.dew >= dew_before + 40,
		"One-click desktop dew collect harvested all bubbles (%d -> %d)" % [dew_before, eco.dew])
	_assert(bubbles.get_visible_bubble_count() == 0, "All bubbles cleared after harvest")

	pet_mgr.set_size_preset("S")
	_assert(pet_mgr.get_compact_window_size() == Vector2i(320, 420), "Size preset S = 320x420")
	pet_mgr.set_size_preset("L")
	_assert(pet_mgr.get_compact_window_size() == Vector2i(460, 600), "Size preset L = 460x600")
	pet_mgr.set_size_preset("M")
	_assert(pet_mgr.get_compact_window_size() == Vector2i(380, 500), "Size preset M = 380x500")

	pet_mgr.set_muted(true)
	_assert(pet_mgr.muted, "Quick mute toggled ON")
	if AudioServer.bus_count > 0:
		_assert(AudioServer.is_bus_mute(0), "Master audio bus muted when desktop mute ON")
	pet_mgr.set_muted(false)
	if AudioServer.bus_count > 0:
		_assert(not AudioServer.is_bus_mute(0), "Master audio bus unmuted when desktop mute OFF")

	# 省电帧率：失焦且鼠标不在窗口时推荐 30 FPS；鼠标移入立刻回升 60 FPS
	pet_mgr._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	pet_mgr._notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
	_assert(pet_mgr.get_recommended_fps() == DesktopPetManager.IDLE_FPS,
		"Unfocused + unhovered compact widget recommends 30 FPS power-save")
	pet_mgr._notification(Node.NOTIFICATION_WM_MOUSE_ENTER)
	_assert(pet_mgr.get_recommended_fps() == DesktopPetManager.ACTIVE_FPS,
		"Hovered widget immediately restores 60 FPS")

	# 6. 桌面偏好本地持久化与重载
	print("\n-- [6] Desktop Preferences Persistence --")
	pet_mgr.set_size_preset("L")
	pet_mgr.set_always_on_top(false)
	pet_mgr.set_muted(true)
	pet_mgr.set_compact_mode(false)
	_assert(pet_mgr.save_prefs(TEST_PREFS_PATH), "Saved desktop widget prefs to isolated path")

	var reloaded := DesktopPetManager.new()
	reloaded.prefs_path = TEST_PREFS_PATH
	_assert(reloaded.load_prefs(TEST_PREFS_PATH), "Loaded desktop widget prefs cleanly")
	_assert(reloaded.size_preset == "L" and not reloaded.always_on_top and reloaded.muted and not reloaded.compact_mode,
		"Reloaded prefs match saved state (L, top=false, muted=true, compact=false)")
	reloaded.free()

	# 清理全局状态以免污染进程退出
	pet_mgr.set_muted(false)
	UITheme.desktop_top_inset = 0.0
	main.queue_free()
	await process_frame
	_cleanup_files()
	_finish()


func _finish() -> void:
	print("\n=== Desktop Pet Verification Summary: %d PASSED, %d FAILED ===" % [_passed, _failed])
	if _failed > 0:
		for f: String in _failures:
			print("  FAILURE: %s" % f)
		quit(1)
	else:
		quit(0)
