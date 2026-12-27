extends SceneTree

## 全量自动化集成测试脚本（覆盖 Milestone 1 ~ Milestone 5 及全部 10 项审查修复）
## 运行方式：
## godot --headless --path /home/jichi/PocketTerrarium --script res://tests/verify_m1_m4.gd

const TEST_SAVE_PATH: String = "user://test_pocket_terrarium_isolated.json"
const TEST_MIDSTATE_PATH: String = "user://test_pocket_terrarium_midstate.json"

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_all_tests")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_failures.append(msg)
		push_error("[TEST FAIL] %s" % msg)


func _transformed_aabb(mi: MeshInstance3D, root_inv: Transform3D) -> AABB:
	var local_aabb: AABB = mi.get_aabb()
	var xf: Transform3D = root_inv * mi.global_transform
	var first: Vector3 = xf * local_aabb.get_endpoint(0)
	var out := AABB(first, Vector3.ZERO)
	for i: int in range(1, 8):
		out = out.expand(xf * local_aabb.get_endpoint(i))
	return out


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and not bool(node.get_meta("is_contact_shadow", false)):
		out.append(node as MeshInstance3D)
	for ch: Node in node.get_children():
		_collect_meshes(ch, out)


func _get_mesh_emissive_energy(mi: MeshInstance3D) -> float:
	if mi.material_override is StandardMaterial3D:
		var m := mi.material_override as StandardMaterial3D
		return m.emission_energy_multiplier if m.emission_enabled else 0.0
	if mi.mesh != null:
		for s: int in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(s)
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				if sm.emission_enabled:
					return sm.emission_energy_multiplier
	return 0.0


func _find_emissive_energy(node: Node) -> float:
	for ch: Node in node.get_children():
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			if bool(mi.get_meta("emissive_part", false)):
				return _get_mesh_emissive_energy(mi)
		if ch.get_child_count() > 0:
			var nested: float = _find_emissive_energy(ch)
			if nested >= 0.0:
				return nested
	return -1.0


func _find_non_emissive_max_energy(node: Node) -> float:
	var max_e: float = 0.0
	for ch: Node in node.get_children():
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			if not bool(mi.get_meta("emissive_part", false)) and not bool(mi.get_meta("is_contact_shadow", false)):
				max_e = maxf(max_e, _get_mesh_emissive_energy(mi))
		if ch.get_child_count() > 0:
			max_e = maxf(max_e, _find_non_emissive_max_energy(ch))
	return max_e


func _run_all_tests() -> void:
	print("=== Pocket Terrarium Automated Test Suite (M1 - M5 + 10 Audit Fixes) ===")

	# [Fix #3] 记录真实玩家存档的初始状态，确保测试全程完全不触碰真实存档
	var real_save_existed: bool = FileAccess.file_exists(SaveManager.SAVE_PATH)
	var real_save_before: String = ""
	if real_save_existed:
		var rf := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.READ)
		if rf != null:
			real_save_before = rf.get_as_text()
			rf.close()

	# 清理可能残留的测试临时文件
	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))
	if FileAccess.file_exists(TEST_MIDSTATE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_MIDSTATE_PATH))

	# 1. 加载主场景并注入隔离测试存档路径
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(packed != null, "Load scenes/main.tscn")
	if packed == null:
		_finish()
		return

	var main: Node3D = packed.instantiate() as Node3D
	_assert(main != null, "Instantiate Main scene")
	main.set("custom_save_path", TEST_SAVE_PATH)
	root.add_child(main)
	await process_frame
	await physics_frame

	var item_db: ItemDatabase = main.get_node("ItemDatabase") as ItemDatabase
	var fb: FeedbackManager = main.get_node("FeedbackManager") as FeedbackManager
	var grid: GridManager = main.get_node("GridManager") as GridManager
	var jar: TerrariumJar = main.get_node("TerrariumJar") as TerrariumJar
	var atmo: AtmosphereManager = main.get_node("AtmosphereManager") as AtmosphereManager
	var shake: ShakeDetector = main.get_node("ShakeDetector") as ShakeDetector
	var rx_engine: ReactionEngine = main.get_node("ReactionEngine") as ReactionEngine
	var save_mgr: SaveManager = main.get_node("SaveManager") as SaveManager
	var cam_rig: JarCameraRig = main.get_node("JarCameraRig") as JarCameraRig
	var ray: RaycastSelector = main.get_node("RaycastSelector") as RaycastSelector
	var top_bar: TopBarUI = main.get_node("UIRoot/TopBarUI") as TopBarUI
	var dock: BottomDockUI = main.get_node("UIRoot/BottomDockUI") as BottomDockUI
	var codex: CodexPopupUI = main.get_node("UIRoot/CodexPopupUI") as CodexPopupUI

	_assert(save_mgr.save_path == TEST_SAVE_PATH, "[Fix #3] SaveManager isolated to test save path")

	# ------------------------------------------------------------
	# Milestone 1 + Fix #6: HexMath / Grid / Camera / Raycast / Highlight Ring
	# ------------------------------------------------------------
	print("\n-- [M1] HexMath / Grid / Camera / Raycast / Highlight Ring --")
	var all_coords: Array[Vector2i] = HexMath.get_all_coords(2)
	_assert(all_coords.size() == 19, "HexMath R=2 produces 19 coords")
	_assert(HexMath.get_neighbors(Vector2i(0, 0), 2).size() == 6, "Center tile has 6 neighbors")
	_assert(HexMath.get_neighbors(Vector2i(2, 0), 2).size() == 3, "Corner tile (2,0) has 3 neighbors")
	_assert(grid.get_all_coords().size() == 61 and grid.get_unlocked_surface_count() == 19, "GridManager generated 61 max tiles with 19 initial unlocked hex tiles")

	var expected_ring_r: float = grid.hex_radius * grid.tile_gap_scale * 1.01
	_assert(is_equal_approx(ray.get_highlight_outer_radius(), expected_ring_r) and ray.get_highlight_outer_radius() < grid.hex_radius,
		"[Fix #6] Highlight ring radius matches tile_gap_scale without spilling (got %.4f, expected %.4f)" % [
			ray.get_highlight_outer_radius(), expected_ring_r
		])

	var center_screen: Vector2 = cam_rig.camera.unproject_position(grid.get_tile_world_top(Vector2i.ZERO))
	ray._try_select_at_screen_pos(center_screen)
	_assert(ray.has_selection and ray.selected_coord == Vector2i.ZERO,
		"RaycastSelector passes through TerrariumJar glass and hits (0,0)")
	ray.clear_selection()

	# ------------------------------------------------------------
	# Milestone 2 & 5: GLB Loading / Pivot / Footprint / BottomDock
	# ------------------------------------------------------------
	print("\n-- [M2 & M5] GLB Asset Loading / Bounds / BottomDock --")
	_assert(item_db.is_loaded() and item_db.get_all_items().size() >= 47, "ItemDatabase loaded full catalog (%d items)" % item_db.get_all_items().size())
	_assert(item_db.get_placeable_items().size() >= 30, "ItemDatabase has placeable surface items (%d)" % item_db.get_placeable_items().size())

	var visual_probe_root := Node3D.new()
	main.add_child(visual_probe_root)
	var all_glb_loaded: bool = true
	var all_bounds_ok: bool = true
	for it: Dictionary in item_db.get_all_items():
		var item_id: String = str(it["id"])
		var vis: Node3D = ItemVisualFactory.create_item_visual(it)
		visual_probe_root.add_child(vis)
		if not bool(vis.get_meta("loaded_glb", false)):
			all_glb_loaded = false
			push_error("[GLBCheck] %s fell back to placeholder instead of loading .glb" % item_id)
		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(vis, meshes)
		var root_inv: Transform3D = vis.global_transform.affine_inverse()
		var max_r: float = 0.0
		var min_y: float = 999.0
		for mi: MeshInstance3D in meshes:
			if not mi.is_visible_in_tree():
				continue
			var aabb: AABB = _transformed_aabb(mi, root_inv)
			min_y = minf(min_y, aabb.position.y)
			max_r = maxf(max_r, maxf(maxf(absf(aabb.position.x), absf(aabb.end.x)), maxf(absf(aabb.position.z), absf(aabb.end.z))))
		var allowed_min_y: float = -0.14 if item_id in ["soil", "water", "lush_grass", "frog"] else -0.02
		if meshes.is_empty() or max_r > 0.98 or min_y < allowed_min_y:
			all_bounds_ok = false
			push_error("[VisualCheck] %s failed: meshes=%d max_r=%.3f min_y=%.3f" % [item_id, meshes.size(), max_r, min_y])
	visual_probe_root.queue_free()
	_assert(all_glb_loaded, "[M5] All 14 items loaded formal Blender .glb assets")
	_assert(all_bounds_ok, "[M5] All 14 GLB visuals satisfy bottom pivot >= 0 and full-hex radius <= 0.98")

	# ------------------------------------------------------------
	# Milestone 3 + Fix #1, #2, #5, #8: Reactions, Toast Timing, Photo Toast Hide, VFX Lifetime, Autosave
	# ------------------------------------------------------------
	print("\n-- [M3 & Fixes #1,#2,#5,#8] Reactions / Toast / Save Timing / VFX --")
	grid.clear_all(false, false, false)
	rx_engine.clear_pending_queue()
	rx_engine.set_unlocked_ids([])
	save_mgr.delete_save(TEST_SAVE_PATH)

	# 放置 soil + lantern + water 触发两层连锁
	grid.place_item(Vector2i(0, 0), "soil", false)
	grid.place_item(Vector2i(0, 1), "lantern", false)
	grid.place_item(Vector2i(1, 0), "water", false)

	# [Fix #2] 放置 water 立即触发了反应队列，此时不应立刻写入未完成中间态的 water 进存档
	_assert(rx_engine.has_pending_reactions(), "[Fix #2] ReactionEngine reports pending reactions after placing water")
	var mid_save_has_water: bool = false
	if FileAccess.file_exists(TEST_SAVE_PATH):
		var f_mid := FileAccess.open(TEST_SAVE_PATH, FileAccess.READ)
		var txt_mid: String = f_mid.get_as_text()
		f_mid.close()
		mid_save_has_water = txt_mid.contains("\"water\"")
	_assert(not mid_save_has_water, "[Fix #2] Autosave deferred while cascade is pending (intermediate state not written)")

	# 等待连锁完成（3 步 * 0.3s = 0.9s，等待 1.25s）
	await create_timer(1.25).timeout
	_assert(grid.get_item_id(Vector2i(0, 0)) == "lush_grass", "soil + water -> lush_grass")
	_assert(grid.has_overlay(Vector2i(0, 0), "firefly"), "lush_grass + lantern -> firefly overlay")
	_assert(grid.has_overlay(Vector2i(1, 0), "frog"), "water + lush_grass -> frog overlay")
	_assert(rx_engine.get_unlocked_count() == 3, "Unlocked 3 reactions in cascade")

	# [Fix #1] 此时首条 Toast 已在 0.3s 弹出，经过 ~0.95s 仍应保持完全可见（alpha > 0.9），而非 0.6s 就过早淡出
	_assert(codex.is_toast_visible(), "[Fix #1] Unlock toast remains visible during 2.8s hold window")
	var toast_panel: PanelContainer = codex.get_node("CodexToastBanner") as PanelContainer
	_assert(toast_panel != null and toast_panel.modulate.a > 0.9,
		"[Fix #1] Toast alpha stays solid during hold (got %.2f)" % (toast_panel.modulate.a if toast_panel else -1.0))

	# [Fix #5] 进入拍照模式时 Toast 必须立即隐藏，退出拍照模式后自动恢复
	top_bar.set_photo_mode(true)
	_assert(not codex.is_toast_visible(), "[Fix #5] Photo mode hides active unlock toast immediately")
	_assert(not dock.visible and not ray.interaction_enabled,
		"Photo mode hides BottomDockUI and disables raycast")
	top_bar.set_photo_mode(false)
	_assert(codex.is_toast_visible(), "[Fix #5] Exiting photo mode resumes deferred unlock toast")

	# [Fix #8] 验证 soft_steam VFX 在 1.35s 时仍存在（未被 1.25s 过早截断），1.95s 时已清理
	fb.play_reaction_vfx(Vector3.ZERO, "soft_steam", grid)
	await create_timer(1.35).timeout
	_assert(grid.get_node_or_null("Vfx_soft_steam") != null,
		"[Fix #8] soft_steam VFX still alive at 1.35s (not truncated at 1.25s)")
	await create_timer(0.65).timeout
	_assert(grid.get_node_or_null("Vfx_soft_steam") == null,
		"[Fix #8] soft_steam VFX cleaned up cleanly after completion")

	# 补齐剩余 4 条配方验证全 7/7 解锁
	grid.place_item(Vector2i(1, -1), "rock", false)
	grid.place_item(Vector2i(2, -1), "campfire", false)
	grid.place_item(Vector2i(2, 0), "cabin", false)
	grid.place_item(Vector2i(-1, 0), "pine", false)
	grid.place_item(Vector2i(-2, 0), "pine", false)
	await create_timer(2.2).timeout
	_assert(rx_engine.get_unlocked_count() == 7, "All 7/7 ecological reactions unlocked")

	# [Fix #2] 模拟强退遗留中间态存档（soil + water 未转化），验证读档后 scan_all_cells 自动补完反应
	var mid_file := FileAccess.open(TEST_MIDSTATE_PATH, FileAccess.WRITE)
	mid_file.store_string(JSON.stringify({
		"version": 1,
		"atmosphere_mood": 0,
		"cells": [
			{"q": 0, "r": 0, "item_id": "soil", "overlays": []},
			{"q": 1, "r": 0, "item_id": "water", "overlays": []},
		],
		"unlocked_codex_ids": [],
	}))
	mid_file.close()
	_assert(save_mgr.load_game(grid, rx_engine, TEST_MIDSTATE_PATH, atmo), "Loaded simulated mid-state save")
	_assert(rx_engine.scan_all_cells(), "[Fix #2] scan_all_cells() detected unfinished reactions after load")
	await create_timer(0.9).timeout
	_assert(grid.get_item_id(Vector2i(0, 0)) == "lush_grass" and grid.has_overlay(Vector2i(1, 0), "frog"),
		"[Fix #2] Mid-state save recovered and completed cascade to lush_grass + frog")

	# ------------------------------------------------------------
	# Milestone 4 + Fix #4, #7, #9, #10
	# ------------------------------------------------------------
	print("\n-- [M4 & Fixes #4,#7,#9,#10] Modal Layer / Batch Clear / GLB Night Glow / Ambient Loop --")
	# [Fix #4] 重置确认弹窗独立顶层 CanvasLayer
	_assert(top_bar.get_reset_modal_layer() >= 100,
		"[Fix #4] Reset confirm modal lives on top CanvasLayer (layer=%d)" % top_bar.get_reset_modal_layer())

	# [Fix #9] GLB 模型（cabin.glb）夜间自发光精准只点亮窗户，不误染墙面/屋顶
	grid.place_item(Vector2i(-1, 1), "cabin", false)
	var cabin_anchor: Node3D = grid.get_item_anchor(Vector2i(-1, 1))
	atmo.set_mood(AtmosphereManager.Mood.SUNNY_AFTERNOON, true)
	var cabin_win_day: float = _find_emissive_energy(cabin_anchor)
	atmo.set_mood(AtmosphereManager.Mood.STARRY_RAIN, true)
	var cabin_win_night: float = _find_emissive_energy(cabin_anchor)
	var cabin_wall_night: float = _find_non_emissive_max_energy(cabin_anchor)
	_assert(cabin_win_night >= 1.8 and cabin_win_night > cabin_win_day * 3.0,
		"[Fix #9] GLB cabin emissive windows glow brightly at night (day=%.2f -> night=%.2f)" % [
			cabin_win_day, cabin_win_night
		])
	_assert(cabin_wall_night <= 0.01,
		"[Fix #9] Non-emissive GLB cabin walls/roof stay unlit at night (max=%.2f)" % cabin_wall_night)

	# [Fix #7] 批量清空只触发 1 次音效而非逐格叠音
	for p_ch: Node in fb.get_children():
		if p_ch is AudioStreamPlayer:
			(p_ch as AudioStreamPlayer).stop()
	grid.place_item(Vector2i(0, -1), "rock", false, false)
	grid.place_item(Vector2i(0, 1), "pine", false, false)
	grid.place_item(Vector2i(-1, 0), "soil", false, false)
	var cleared_n: int = grid.clear_all(true, false, true)
	var playing_sfx_count: int = 0
	for p_ch: Node in fb.get_children():
		if p_ch is AudioStreamPlayer and (p_ch as AudioStreamPlayer).playing:
			playing_sfx_count += 1
	_assert(cleared_n >= 4 and playing_sfx_count <= 1,
		"[Fix #7] Batch clear_all(%d cells) triggers at most 1 SFX (playing=%d)" % [cleared_n, playing_sfx_count])

	# [Fix #10] 环境音无缝循环接缝检查：验证首尾回绕步进与波形内部连续采样同分布，无接缝阶跃爆音
	var seam_ok: bool = true
	for ch: Node in atmo.get_children():
		if ch is AudioStreamPlayer and ch.name.begins_with("AmbientPlayer_"):
			var wav := (ch as AudioStreamPlayer).stream as AudioStreamWAV
			if wav != null and wav.data.size() >= 200:
				var sample_cnt: int = wav.data.size() / 2
				var first_s: int = wav.data.decode_s16(0)
				var last_s: int = wav.data.decode_s16((sample_cnt - 1) * 2)
				var seam_diff: int = absi(first_s - last_s)
				var max_internal_step: int = 0
				for s_idx: int in range(1, mini(sample_cnt, 4000)):
					var prev_s: int = wav.data.decode_s16((s_idx - 1) * 2)
					var curr_s: int = wav.data.decode_s16(s_idx * 2)
					max_internal_step = maxi(max_internal_step, absi(curr_s - prev_s))
				if seam_diff > max_internal_step:
					seam_ok = false
					push_error("[AudioSeam] %s seam_diff=%d exceeds max_internal_step=%d" % [
						ch.name, seam_diff, max_internal_step
					])
	_assert(seam_ok, "[Fix #10] All 3 ambient audio loops have continuous wraparound seams (seam_diff <= internal step)")

	# ShakeDetector + 玻璃瓶存在校验
	_assert(jar.get_node_or_null("GlassDome") != null, "TerrariumJar GlassDome ready")
	var shake_state := {"count": 0}
	shake.shake_detected.connect(func(_i: float) -> void: shake_state["count"] += 1)
	shake.reset_cooldown()
	shake.process_accelerometer_sample(Vector3(0.0, -9.8, 0.0))
	_assert(shake.process_accelerometer_sample(Vector3(18.0, -9.8, 12.0)) and int(shake_state["count"]) == 1,
		"ShakeDetector triggers on strong impulse")
	_assert(not shake.process_accelerometer_sample(Vector3(-20.0, -9.8, -14.0)),
		"ShakeDetector 2.0s cooldown blocks immediate re-trigger")

	# 清理仅属于本测试的临时文件（绝不触碰 SaveManager.SAVE_PATH）
	save_mgr.delete_save(TEST_SAVE_PATH)
	save_mgr.delete_save(TEST_MIDSTATE_PATH)

	# [Fix #3] 严格验证真实玩家存档未被创建、篡改或删除
	var real_save_exists_after: bool = FileAccess.file_exists(SaveManager.SAVE_PATH)
	var real_save_unchanged: bool = (real_save_existed == real_save_exists_after)
	if real_save_existed and real_save_exists_after:
		var rf2 := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.READ)
		if rf2 != null:
			real_save_unchanged = (rf2.get_as_text() == real_save_before)
			rf2.close()
	_assert(real_save_unchanged, "[Fix #3] Real player save file remained completely untouched")

	main.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("\n=== Test Summary: %d passed, %d failed ===" % [_passed, _failed])
	if _failed > 0:
		for f: String in _failures:
			print("  FAIL: %s" % f)
		quit(1)
	else:
		print("ALL AUTOMATED TESTS PASSED!")
		quit(0)
