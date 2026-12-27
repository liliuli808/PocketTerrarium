extends SceneTree

## 《掌中生态瓶》实机宣传视频自动导演脚本
## 使用方式：
##   godot4 --path /home/jichi/PocketTerrarium --write-movie /tmp/promo.avi --fixed-fps 30 --script res://tools/record_promo_trailer.gd
## 录制 ~26 秒 720x1280 9:16 竖屏实机 3D 画面（含音效），同时导出 3 张宣传高清静帧到 web/assets/

const TMP_SAVE: String = "user://promo_trailer_isolated.json"
const WEB_ASSETS_DIR: String = "/home/jichi/PocketTerrarium/web/assets"

var _cam_rig: JarCameraRig = null
var _orbit_speed_rad: float = 0.0
var _caption_panel: PanelContainer = null
var _caption_title: Label = null
var _caption_sub: Label = null
var _title_card: Control = null


func _init() -> void:
	call_deferred("_run_trailer")


func _wait_frames(frame_count: int, orbit_rad_per_sec: float = -999.0) -> void:
	if orbit_rad_per_sec > -100.0:
		_orbit_speed_rad = orbit_rad_per_sec
	for _i: int in range(frame_count):
		if _cam_rig != null and absf(_orbit_speed_rad) > 0.0001:
			_cam_rig._yaw_rad += _orbit_speed_rad / 30.0
			_cam_rig.call("_apply_rig_transform")
		await process_frame


func _build_overlay_ui(parent: Node) -> void:
	var cl := CanvasLayer.new()
	cl.name = "PromoCaptionLayer"
	cl.layer = 120
	parent.add_child(cl)

	var bold_font: SystemFont = UITheme.font_bold()
	var reg_font: SystemFont = UITheme.font()

	# 底部治愈奶油章节字幕胶囊
	_caption_panel = PanelContainer.new()
	_caption_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_caption_panel.offset_left = -310.0
	_caption_panel.offset_right = 310.0
	_caption_panel.offset_top = -150.0
	_caption_panel.offset_bottom = -64.0
	_caption_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption_panel.add_theme_stylebox_override("panel", UITheme.v3_panel(26, true, 14))
	_caption_panel.modulate = Color(1, 1, 1, 0)
	cl.add_child(_caption_panel)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 22)
	pad.add_theme_constant_override("margin_right", 22)
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 12)
	_caption_panel.add_child(pad)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	pad.add_child(vb)

	_caption_title = Label.new()
	_caption_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_title.add_theme_font_override("font", bold_font)
	_caption_title.add_theme_font_size_override("font_size", 22)
	_caption_title.add_theme_color_override("font_color", UITheme.V3_INK)
	vb.add_child(_caption_title)

	_caption_sub = Label.new()
	_caption_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_sub.add_theme_font_override("font", reg_font)
	_caption_sub.add_theme_font_size_override("font_size", 14)
	_caption_sub.add_theme_color_override("font_color", UITheme.HONEY_DARK)
	vb.add_child(_caption_sub)

	# 结尾暖奶油落版标题卡
	_title_card = PanelContainer.new()
	_title_card.set_anchors_preset(Control.PRESET_CENTER)
	_title_card.offset_left = -280.0
	_title_card.offset_right = 280.0
	_title_card.offset_top = -115.0
	_title_card.offset_bottom = 115.0
	_title_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_card.add_theme_stylebox_override("panel", UITheme.v3_panel(34, true, 22))
	_title_card.modulate = Color(1, 1, 1, 0)
	cl.add_child(_title_card)

	var tpad := MarginContainer.new()
	tpad.add_theme_constant_override("margin_left", 28)
	tpad.add_theme_constant_override("margin_right", 28)
	tpad.add_theme_constant_override("margin_top", 26)
	tpad.add_theme_constant_override("margin_bottom", 26)
	_title_card.add_child(tpad)

	var tvb := VBoxContainer.new()
	tvb.alignment = BoxContainer.ALIGNMENT_CENTER
	tvb.add_theme_constant_override("separation", 8)
	tpad.add_child(tvb)

	var tag_cc := CenterContainer.new()
	tvb.add_child(tag_cc)
	tag_cc.add_child(UITheme.pill("✦ COZY 3D DIORAMA ✦", UITheme.HIGHLIGHT, UITheme.HONEY_DARK, 12, UITheme.CLAY_HONEY, 1, 12, 4, true))

	var t_main := Label.new()
	t_main.text = "掌中生态瓶"
	t_main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_main.add_theme_font_override("font", bold_font)
	t_main.add_theme_font_size_override("font_size", 42)
	t_main.add_theme_color_override("font_color", UITheme.V3_INK)
	tvb.add_child(t_main)

	var t_en := Label.new()
	t_en.text = "POCKET TERRARIUM"
	t_en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_en.add_theme_font_override("font", bold_font)
	t_en.add_theme_font_size_override("font_size", 15)
	t_en.add_theme_color_override("font_color", UITheme.HONEY_DARK)
	tvb.add_child(t_en)

	var t_desc := Label.new()
	t_desc.text = "把一整座会呼吸的微缩森林装进口袋"
	t_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_desc.add_theme_font_override("font", reg_font)
	t_desc.add_theme_font_size_override("font_size", 15)
	t_desc.add_theme_color_override("font_color", UITheme.V3_INK_SOFT)
	tvb.add_child(t_desc)


func _set_caption(title: String, sub: String, above_dock: bool = false) -> void:
	if _caption_panel == null:
		return
	_caption_title.text = title
	_caption_sub.text = sub
	if above_dock:
		_caption_panel.offset_top = -280.0
		_caption_panel.offset_bottom = -194.0
	else:
		_caption_panel.offset_top = -148.0
		_caption_panel.offset_bottom = -62.0
	var tw := _caption_panel.create_tween()
	tw.tween_property(_caption_panel, "modulate:a", 1.0, 0.25)


func _hide_caption() -> void:
	if _caption_panel == null:
		return
	var tw := _caption_panel.create_tween()
	tw.tween_property(_caption_panel, "modulate:a", 0.0, 0.22)


func _save_shot(filename: String) -> void:
	DirAccess.make_dir_recursive_absolute(WEB_ASSETS_DIR)
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png("%s/%s" % [WEB_ASSETS_DIR, filename])
		print("[Promo] Saved screenshot -> %s/%s" % [WEB_ASSETS_DIR, filename])


func _run_trailer() -> void:
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main: Node3D = packed.instantiate() as Node3D
	main.set("custom_save_path", TMP_SAVE)
	main.set("disable_persistence", true)
	root.add_child(main)
	await process_frame
	await process_frame

	var grid: GridManager = main.get_node("GridManager") as GridManager
	var exp_mgr: ExpansionManager = main.get_node("ExpansionManager") as ExpansionManager
	var hydro: ElevationHydroSystem = main.get_node("ElevationHydroSystem") as ElevationHydroSystem
	var growth: PlantGrowthSystem = main.get_node("PlantGrowthSystem") as PlantGrowthSystem
	var atmo: AtmosphereManager = main.get_node("AtmosphereManager") as AtmosphereManager
	var layer_sw: LayerCameraSwitcher = main.get_node("LayerCameraSwitcher") as LayerCameraSwitcher
	var draft: DraftManager = main.get_node("DraftManager") as DraftManager
	var gacha_ui: GachaModalUI = main.get_node("UIRoot/GachaModalUI") as GachaModalUI
	var top_bar: TopBarUI = main.get_node("UIRoot/TopBarUI") as TopBarUI
	var rem: RandomEventManager = main.get_node("RandomEventManager") as RandomEventManager
	_cam_rig = main.get_node("JarCameraRig") as JarCameraRig

	rem.enabled = false
	draft.set_game_mode(DraftManager.GameMode.SANDBOX)
	grid.clear_all(false, false, false, true)
	top_bar.dismiss_rotate_hint()
	_build_overlay_ui(main)

	# ============================================================
	# 场景 1 (0.0s - 4.5s): 真实建造 + 动态瀑布 + 生态连锁反应（带真实 HUD）
	# ============================================================
	atmo.set_mood(AtmosphereManager.Mood.SUNNY_AFTERNOON, true)
	_cam_rig._yaw_rad = -0.35
	_cam_rig._pitch_rad = deg_to_rad(-24.0)
	_cam_rig.set_recommended_distance(20.5, false)
	_set_caption("指尖微缩建造 · 触发连锁生态", "一格落位，草木山瀑与小动物随之诞生", true)
	await _wait_frames(15, 0.24)

	# 堆高山坡并放水 -> 动态小瀑布！
	var k_hill := HexMath.axial_to_3d(0, Vector2i(-1, -1))
	grid.set_elevation_3d(k_hill, 2, true)
	grid.place_item_3d(k_hill, "water", true, true)
	await _wait_frames(14, 0.24)

	grid.place_item_3d(HexMath.axial_to_3d(0, Vector2i(0, -1)), "soil", true, true)
	grid.place_item_3d(HexMath.axial_to_3d(0, Vector2i(1, -1)), "water", true, true)
	await _wait_frames(16, 0.24)

	# 放木屋 + 篝火 -> 召唤打盹小橘猫
	grid.place_item_3d(HexMath.axial_to_3d(0, Vector2i(0, 0)), "cabin", true, true)
	grid.place_item_3d(HexMath.axial_to_3d(0, Vector2i(1, 0)), "campfire", true, true)
	await _wait_frames(18, 0.24)

	# 樱花与花田
	grid.place_item_3d(HexMath.axial_to_3d(0, Vector2i(-1, 0)), "sakura_tree", true, true)
	grid.place_item_3d(HexMath.axial_to_3d(0, Vector2i(0, 1)), "flower_pink", true, true)
	grid.place_item_3d(HexMath.axial_to_3d(0, Vector2i(-1, 1)), "lantern", true, true)
	growth.advance_time(900.0)
	hydro.recompute_waterfalls()
	await _wait_frames(55, 0.28)

	# ============================================================
	# 场景 2 (4.5s - 9.0s): 19 -> 37 螺旋破雾扩圈 + 精灵树屋 & 林间大湖奇观
	# ============================================================
	top_bar.set_photo_mode(true)
	# 隐藏拍照提示条，保持画面像宣传片般纯净
	var ph_hint: Node = top_bar.get_node_or_null("PhotoModeHint")
	if ph_hint is Control:
		(ph_hint as Control).visible = false
	_set_caption("19 → 37 → 61 格螺旋破雾扩建", "三格合体奇观 · 精灵树屋与林间大湖", false)

	exp_mgr.expand_to_radius(3, true)
	await _wait_frames(35, 0.30)

	# 3 棵成熟松树合体为精灵树屋
	var p1 := HexMath.axial_to_3d(0, Vector2i(-2, 0))
	var p2 := HexMath.axial_to_3d(0, Vector2i(-2, 1))
	var p3 := HexMath.axial_to_3d(0, Vector2i(-3, 1))
	grid.place_item_3d(p1, "pine", true, true)
	grid.place_item_3d(p2, "pine", true, true)
	grid.place_item_3d(p3, "pine", true, true)
	growth.advance_time(900.0)
	await _wait_frames(22, 0.30)

	# 3 格水面合体林间大湖
	var w1 := HexMath.axial_to_3d(0, Vector2i(2, -1))
	var w2 := HexMath.axial_to_3d(0, Vector2i(2, 0))
	var w3 := HexMath.axial_to_3d(0, Vector2i(3, -1))
	grid.place_item_3d(w1, "water", true, true)
	grid.place_item_3d(w2, "water", true, true)
	grid.place_item_3d(w3, "water", true, true)
	await _wait_frames(18, 0.30)

	# 点缀丰茂景观（黄金银杏、红枫、水车、温泉、星光玫瑰、薰衣草、荧光菇）
	var extras: Array = [
		[Vector2i(1, 1), "star_rose"],
		[Vector2i(2, 1), "onsen_pool"],
		[Vector2i(-1, 2), "golden_ginkgo"],
		[Vector2i(0, 2), "lavender"],
		[Vector2i(1, -2), "maple_tree"],
		[Vector2i(0, -2), "watermill"],
		[Vector2i(-2, 2), "glow_mushroom"],
		[Vector2i(2, -2), "willow"],
		[Vector2i(-2, -1), "flower_white"],
		[Vector2i(-1, -2), "daisy"],
		[Vector2i(3, 0), "forest_mailbox"],
	]
	for pair: Variant in extras:
		var arr: Array = pair as Array
		grid.place_item_3d(HexMath.axial_to_3d(0, arr[0] as Vector2i), str(arr[1]), true, true)
	growth.advance_time(1200.0)
	hydro.recompute_waterfalls()
	await _wait_frames(45, 0.32)

	# 拍下主视觉海报静帧（纯净 3D 画面，先隐藏字幕 1 帧）
	_caption_panel.visible = false
	await _save_shot("poster.png")
	_caption_panel.visible = true

	# ============================================================
	# 场景 3 (9.0s - 15.0s): 近景特写 —— 开心奶龙 + 14 种真实骨骼小动物互动！
	# ============================================================
	_set_caption("开心奶龙 × 14 种骨骼动画萌宠", "会烤火、采蜜、互打招呼，点一下奶龙现场大笑", false)
	_cam_rig.set_recommended_distance(14.6, true)
	_cam_rig._pitch_rad = deg_to_rad(-20.5)

	# 放置开心奶龙在正前 C 位 (0, 1)，与真实骨骼小动物群组并主动触发互动！
	var k_milk := HexMath.axial_to_3d(0, Vector2i(0, 1))
	grid.clear_item_3d(k_milk, false, false, false, true)
	grid.place_item_3d(k_milk, "milk_frog", true, true)

	var k_cat := HexMath.axial_to_3d(0, Vector2i(1, -1))
	grid.clear_item_3d(k_cat, false, false, false, true)
	grid.place_item_3d(k_cat, "cat", true, true)

	var k_bf := HexMath.axial_to_3d(0, Vector2i(0, 2))
	grid.clear_item_3d(k_bf, false, false, false, true)
	grid.place_item_3d(k_bf, "blue_butterfly", true, true)

	var k_sq := HexMath.axial_to_3d(0, Vector2i(-1, 2))
	var k_hg := HexMath.axial_to_3d(0, Vector2i(0, 3))
	grid.clear_item_3d(k_sq, false, false, false, true)
	grid.place_item_3d(k_sq, "squirrel", true, true)
	grid.place_item_3d(k_hg, "hedgehog", true, true)

	var k_deer := HexMath.axial_to_3d(0, Vector2i(-2, 3))
	var k_cap := HexMath.axial_to_3d(0, Vector2i(1, 2))
	var k_sparrow := HexMath.axial_to_3d(0, Vector2i(-1, 3))
	var k_frog := HexMath.axial_to_3d(0, Vector2i(2, -1))
	grid.place_item_3d(k_deer, "aurora_deer", true, true)
	grid.place_item_3d(k_cap, "capybara", true, true)
	grid.place_item_3d(k_sparrow, "sparrow", true, true)
	grid.add_overlay_3d(k_frog, "frog", true, true)

	await _wait_frames(15, 0.22)

	# 触发开心奶龙大笑 + 周围小伙伴真实物件与骨骼互动！
	var milk_vis: Node3D = grid.get_item_visual_3d(k_milk)
	if milk_vis != null:
		var mm: Node = milk_vis.get_node_or_null("AmbientMotion")
		if mm is ItemAmbientMotion:
			(mm as ItemAmbientMotion).trigger_laugh(2.2)

	for ak: Vector3i in [k_cat, k_bf, k_sq, k_hg, k_cap, k_deer, k_sparrow]:
		var vis: Node3D = grid.get_item_visual_3d(ak)
		if vis != null:
			var m: Node = vis.get_node_or_null("AmbientMotion")
			if m is ItemAmbientMotion:
				(m as ItemAmbientMotion).try_start_prop_interaction()
	await _wait_frames(75, 0.26)

	# 拍一张近景小动物互动高清静帧
	_caption_panel.visible = false
	await _save_shot("scene_animals.png")
	_caption_panel.visible = true

	# 轻抚互动：让奶龙、小橘猫与水豚开心欢呼起跳 + 冒出小爱心！
	grid.interact_cell_3d(k_milk)
	grid.interact_cell_3d(k_cat)
	grid.interact_cell_3d(k_cap)
	await _wait_frames(65, 0.24)

	# ============================================================
	# 场景 4 (15.0s - 19.5s): 纵向三层立体世界（地下秘境 -> 云端树冠）
	# ============================================================
	_set_caption("竖屏三层立体世界 · 地下秘境 × 云端树冠", "跨层生态联动：暗泉滋养、紫水晶增幅、细雨白云", false)
	exp_mgr.unlock_layer(GridManager.LAYER_UNDERGROUND, "")
	exp_mgr.unlock_layer(GridManager.LAYER_SKY, "")

	# 布置地下层
	var u_spr := HexMath.axial_to_3d(-1, Vector2i(0, 0))
	var u_cry := HexMath.axial_to_3d(-1, Vector2i(1, 0))
	var u_bur := HexMath.axial_to_3d(-1, Vector2i(-1, 0))
	grid.place_item_3d(u_spr, "underground_spring", true, true)
	grid.place_item_3d(u_cry, "glow_crystal", true, true)
	grid.place_item_3d(u_bur, "root_burrow", true, true)
	grid.add_overlay_3d(u_bur, "mole", true, true)

	# 切到地下剖面层特写
	_cam_rig.set_recommended_distance(22.0, true)
	layer_sw.switch_to_layer(GridManager.LAYER_UNDERGROUND, true, true)
	await _wait_frames(62, 0.32)

	# 布置云端层
	var s_cld := HexMath.axial_to_3d(1, Vector2i(0, 0))
	var s_bal := HexMath.axial_to_3d(1, Vector2i(1, 0))
	var s_isl := HexMath.axial_to_3d(1, Vector2i(-1, 0))
	grid.place_item_3d(s_cld, "floating_cloud", true, true)
	grid.place_item_3d(s_bal, "mini_balloon", true, true)
	grid.place_item_3d(s_isl, "sky_island", true, true)
	grid.add_overlay_3d(s_isl, "star_owl", true, true)

	# 切到云端树冠层特写
	layer_sw.switch_to_layer(GridManager.LAYER_SKY, true, true)
	await _wait_frames(68, 0.32)

	# 回到地表全景
	layer_sw.switch_to_layer(GridManager.LAYER_SURFACE, true, true)
	_cam_rig.set_recommended_distance(25.0, true)

	# ============================================================
	# 场景 5 (19.5s - 24.0s): 黄金日落樱花雨 -> 星空微雨夜光 + 三选一生态礼盒
	# ============================================================
	_set_caption("晴昼 · 日落 · 星空微雨", "摇一摇漫天樱花落雨，夜晚小屋与星玫泛起柔光", false)
	atmo.set_mood(AtmosphereManager.Mood.GOLDEN_SUNSET, false)
	atmo.trigger_seasonal_burst()
	await _wait_frames(45, 0.35)

	atmo.set_mood(AtmosphereManager.Mood.STARRY_RAIN, false)
	atmo.trigger_seasonal_burst()
	await _wait_frames(55, 0.35)

	# 拍一张星夜发光全景静帧
	_caption_panel.visible = false
	await _save_shot("scene_night.png")
	_caption_panel.visible = true

	# 快速展示三选一治愈抽卡界面
	top_bar.set_photo_mode(false)
	_set_caption("治愈三选一生态礼盒", "每日免费抽取 · 保底升星 · 肉鸽祝福加持", true)
	gacha_ui.open_modal()
	await _wait_frames(18, 0.15)
	gacha_ui.press_single()
	await _wait_frames(40, 0.15)
	gacha_ui.close_modal()

	# ============================================================
	# 场景 6 (24.0s - 27.0s): 绝美星夜终景全景 + 落版标题卡
	# ============================================================
	top_bar.set_photo_mode(true)
	if ph_hint is Control:
		(ph_hint as Control).visible = false
	_hide_caption()
	_cam_rig.set_recommended_distance(26.0, true)
	atmo.set_mood(AtmosphereManager.Mood.GOLDEN_SUNSET, false)
	atmo.trigger_seasonal_burst()
	await _wait_frames(32, 0.42)

	var tw_end := _title_card.create_tween()
	tw_end.tween_property(_title_card, "modulate:a", 1.0, 0.45)
	await _wait_frames(58, 0.35)

	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))
	print("[Promo] Finished recording full trailer!")
	quit(0)
