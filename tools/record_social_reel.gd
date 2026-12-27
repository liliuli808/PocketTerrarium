extends SceneTree

## 《掌中生态瓶》社媒短视频导演脚本（奶龙 C 位主演 · 小红书 / 抖音 9:16 竖屏特供版）
## 特点：
## - 1080x1920 高清竖屏 30 FPS，总时长 ~21 秒，快节奏强情绪卡点
## - 主角【开心奶龙 milk_frog】全程 C 位出镜，并在近景特写表演招牌「捂腹捧笑 → 宽蹲举手摊掌大笑」
## - 同时输出 3 张含奶龙的全新官网高清静帧到 web/assets/ (poster.png / scene_animals.png / scene_night.png)

const TMP_SAVE: String = "user://social_reel_isolated.json"
const WEB_ASSETS_DIR: String = "/home/jichi/PocketTerrarium/web/assets"

var _cam_rig: JarCameraRig = null
var _orbit_speed_rad: float = 0.0
var _hook_panel: PanelContainer = null
var _hook_tag: Label = null
var _hook_title: Label = null
var _hook_sub: Label = null
var _end_card: Control = null


func _init() -> void:
	call_deferred("_run_social_reel")


func _wait_frames(frame_count: int, orbit_rad_per_sec: float = -999.0) -> void:
	if orbit_rad_per_sec > -100.0:
		_orbit_speed_rad = orbit_rad_per_sec
	for _i: int in range(frame_count):
		if _cam_rig != null and absf(_orbit_speed_rad) > 0.0001:
			_cam_rig._yaw_rad += _orbit_speed_rad / 30.0
			_cam_rig.call("_apply_rig_transform")
		await process_frame


func _save_clean_shot(filename: String) -> void:
	DirAccess.make_dir_recursive_absolute(WEB_ASSETS_DIR)
	var prev_vis: bool = _hook_panel.visible if _hook_panel != null else false
	if _hook_panel != null:
		_hook_panel.visible = false
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png("%s/%s" % [WEB_ASSETS_DIR, filename])
		print("[SocialReel] Saved clean shot -> %s/%s" % [WEB_ASSETS_DIR, filename])
	if _hook_panel != null:
		_hook_panel.visible = prev_vis


func _build_social_overlay(parent: Node) -> void:
	var cl := CanvasLayer.new()
	cl.name = "SocialReelOverlay"
	cl.layer = 130
	parent.add_child(cl)

	var bold_font: SystemFont = UITheme.font_bold()
	var reg_font: SystemFont = UITheme.font()

	# 顶部社媒安全区吸睛字幕卡（避开抖音/小红书底部 22% 与右侧 15% 交互栏）
	_hook_panel = PanelContainer.new()
	_hook_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hook_panel.offset_left = -315.0
	_hook_panel.offset_right = 315.0
	_hook_panel.offset_top = 112.0
	_hook_panel.offset_bottom = 264.0
	_hook_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.992, 0.968, 0.922, 0.90)
	card_style.border_color = Color(1.0, 0.985, 0.955, 0.95)
	card_style.set_border_width_all(3)
	card_style.set_corner_radius_all(32)
	card_style.shadow_color = Color(0.32, 0.21, 0.13, 0.20)
	card_style.shadow_size = 18
	card_style.shadow_offset = Vector2(0, 8)
	_hook_panel.add_theme_stylebox_override("panel", card_style)
	_hook_panel.modulate = Color(1, 1, 1, 0)
	_hook_panel.pivot_offset = Vector2(315, 76)
	cl.add_child(_hook_panel)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 24)
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_theme_constant_override("margin_bottom", 14)
	_hook_panel.add_child(pad)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 5)
	pad.add_child(vb)

	var tag_cc := CenterContainer.new()
	vb.add_child(tag_cc)
	var tag_pill := PanelContainer.new()
	var tag_sb := StyleBoxFlat.new()
	tag_sb.bg_color = Color(0.922, 0.702, 0.337, 0.96)
	tag_sb.set_corner_radius_all(999)
	tag_sb.content_margin_left = 14
	tag_sb.content_margin_right = 14
	tag_sb.content_margin_top = 3
	tag_sb.content_margin_bottom = 3
	tag_pill.add_theme_stylebox_override("panel", tag_sb)
	tag_cc.add_child(tag_pill)

	_hook_tag = Label.new()
	_hook_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hook_tag.add_theme_font_override("font", bold_font)
	_hook_tag.add_theme_font_size_override("font_size", 14)
	_hook_tag.add_theme_color_override("font_color", Color(0.31, 0.20, 0.11, 1.0))
	tag_pill.add_child(_hook_tag)

	_hook_title = Label.new()
	_hook_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hook_title.add_theme_font_override("font", bold_font)
	_hook_title.add_theme_font_size_override("font_size", 27)
	_hook_title.add_theme_color_override("font_color", Color(0.357, 0.259, 0.192, 1.0))
	vb.add_child(_hook_title)

	_hook_sub = Label.new()
	_hook_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hook_sub.add_theme_font_override("font", reg_font)
	_hook_sub.add_theme_font_size_override("font_size", 15)
	_hook_sub.add_theme_color_override("font_color", Color(0.569, 0.471, 0.388, 1.0))
	vb.add_child(_hook_sub)

	# 结尾社媒引导落版卡
	_end_card = PanelContainer.new()
	_end_card.set_anchors_preset(Control.PRESET_CENTER)
	_end_card.offset_left = -290.0
	_end_card.offset_right = 290.0
	_end_card.offset_top = -175.0
	_end_card.offset_bottom = 115.0
	_end_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_card.add_theme_stylebox_override("panel", UITheme.v3_panel(36, true, 24))
	_end_card.modulate = Color(1, 1, 1, 0)
	_end_card.pivot_offset = Vector2(290, 145)
	cl.add_child(_end_card)

	var epad := MarginContainer.new()
	epad.add_theme_constant_override("margin_left", 28)
	epad.add_theme_constant_override("margin_right", 28)
	epad.add_theme_constant_override("margin_top", 26)
	epad.add_theme_constant_override("margin_bottom", 26)
	_end_card.add_child(epad)

	var evb := VBoxContainer.new()
	evb.alignment = BoxContainer.ALIGNMENT_CENTER
	evb.add_theme_constant_override("separation", 10)
	epad.add_child(evb)

	var ec := CenterContainer.new()
	evb.add_child(ec)
	ec.add_child(UITheme.pill("开局即送开心奶龙 · 免费开源 · 安卓即玩", Color(0.549, 0.702, 0.490, 0.95), Color(1, 0.985, 0.96, 1), 14, Color(0.75, 0.85, 0.66, 0.9), 1, 16, 6, true))

	var em := Label.new()
	em.text = "掌中生态瓶"
	em.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	em.add_theme_font_override("font", bold_font)
	em.add_theme_font_size_override("font_size", 46)
	em.add_theme_color_override("font_color", UITheme.V3_INK)
	evb.add_child(em)

	var esub := Label.new()
	esub.text = "和会捂肚子大笑的奶龙一起造小森林"
	esub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	esub.add_theme_font_override("font", bold_font)
	esub.add_theme_font_size_override("font_size", 18)
	esub.add_theme_color_override("font_color", UITheme.HONEY_DARK)
	evb.add_child(esub)

	var ecta := CenterContainer.new()
	evb.add_child(ecta)
	ecta.add_child(UITheme.pill("官网与安卓 APK：susie.one", Color(0.922, 0.702, 0.337, 0.96), Color(0.31, 0.20, 0.11, 1), 16, Color(1, 0.97, 0.9, 0.95), 2, 20, 8, true))


func _pop_hook(tag_text: String, title_text: String, sub_text: String) -> void:
	if _hook_panel == null:
		return
	_hook_tag.text = tag_text
	_hook_title.text = title_text
	_hook_sub.text = sub_text
	_hook_panel.scale = Vector2(0.92, 0.92)
	_hook_panel.modulate = Color(1, 1, 1, 0.0)
	var tw := _hook_panel.create_tween().set_parallel(true)
	tw.tween_property(_hook_panel, "modulate:a", 1.0, 0.18)
	tw.tween_property(_hook_panel, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _hide_hook() -> void:
	if _hook_panel == null:
		return
	var tw := _hook_panel.create_tween()
	tw.tween_property(_hook_panel, "modulate:a", 0.0, 0.16)


func _populate_lush_bottle(grid: GridManager, exp_mgr: ExpansionManager, growth: PlantGrowthSystem, hydro: ElevationHydroSystem) -> Dictionary:
	exp_mgr.expand_to_radius(3, false)
	# 瀑布高地
	var k_hill := HexMath.axial_to_3d(0, Vector2i(-1, -1))
	grid.set_elevation_3d(k_hill, 2, false)
	grid.place_item_3d(k_hill, "water", true, true)
	grid.place_item_3d(HexMath.axial_to_3d(0, Vector2i(0, -1)), "soil", true, true)

	# 精灵树屋（三松合体）
	for pv: Vector2i in [Vector2i(-2, 0), Vector2i(-2, 1), Vector2i(-3, 1)]:
		grid.place_item_3d(HexMath.axial_to_3d(0, pv), "pine", true, true)

	# 林间大湖（三水合体）
	for wv: Vector2i in [Vector2i(2, -1), Vector2i(2, 0), Vector2i(3, -1)]:
		grid.place_item_3d(HexMath.axial_to_3d(0, wv), "water", true, true)

	# 中心温馨场景（空出 (0, 1) 正前 C 位给主角【开心奶龙】！）
	var layout: Array = [
		[Vector2i(0, 0), "cabin"],
		[Vector2i(1, 0), "campfire"],
		[Vector2i(-1, 0), "sakura_tree"],
		[Vector2i(-1, 1), "lantern"],
		[Vector2i(1, 1), "star_rose"],
		[Vector2i(2, 1), "onsen_pool"],
		[Vector2i(1, -2), "maple_tree"],
		[Vector2i(0, -2), "watermill"],
		[Vector2i(-2, 2), "glow_mushroom"],
		[Vector2i(2, -2), "willow"],
		[Vector2i(-2, -1), "flower_white"],
		[Vector2i(-1, -2), "daisy"],
		[Vector2i(3, 0), "forest_mailbox"],
		[Vector2i(-1, 2), "golden_ginkgo"],
		[Vector2i(0, 2), "flower_pink"],
	]
	for pair: Variant in layout:
		var arr: Array = pair as Array
		grid.place_item_3d(HexMath.axial_to_3d(0, arr[0] as Vector2i), str(arr[1]), true, true)

	growth.advance_time(1200.0)
	hydro.recompute_waterfalls()

	# 主角【开心奶龙】占据最醒目正前 C 位 (0, 1)，面向镜头！
	var k_milk := HexMath.axial_to_3d(0, Vector2i(0, 1))
	grid.place_item_3d(k_milk, "milk_frog", true, true)

	# 周围陪伴小动物（全部装配真实骨骼动画：蝴蝶自由振翅、麻雀雀跃、松鼠挥尾、刺猬晃浆果、灵鹿轻跑）
	var k_cat := HexMath.axial_to_3d(0, Vector2i(1, -1))
	var k_bf := HexMath.axial_to_3d(0, Vector2i(0, 2))
	var k_sq := HexMath.axial_to_3d(0, Vector2i(-1, 2))
	var k_hg := HexMath.axial_to_3d(0, Vector2i(0, 3))
	var k_deer := HexMath.axial_to_3d(0, Vector2i(-2, 3))
	var k_cap := HexMath.axial_to_3d(0, Vector2i(1, 2))
	var k_sparrow := HexMath.axial_to_3d(0, Vector2i(-1, 3))
	var k_ladybug := HexMath.axial_to_3d(0, Vector2i(2, 2))
	var k_frog := HexMath.axial_to_3d(0, Vector2i(2, -1))

	grid.clear_item_3d(k_bf, false, false, false, true)
	grid.clear_item_3d(k_sq, false, false, false, true)
	grid.place_item_3d(k_cat, "cat", true, true)
	grid.place_item_3d(k_bf, "blue_butterfly", true, true)
	grid.place_item_3d(k_sq, "squirrel", true, true)
	grid.place_item_3d(k_hg, "hedgehog", true, true)
	grid.place_item_3d(k_deer, "aurora_deer", true, true)
	grid.place_item_3d(k_cap, "capybara", true, true)
	grid.place_item_3d(k_sparrow, "sparrow", true, true)
	grid.place_item_3d(k_ladybug, "ladybug", true, true)
	grid.add_overlay_3d(k_frog, "frog", true, true)

	# 地下层 & 云端层
	exp_mgr.unlock_layer(GridManager.LAYER_UNDERGROUND, "")
	exp_mgr.unlock_layer(GridManager.LAYER_SKY, "")
	grid.place_item_3d(HexMath.axial_to_3d(-1, Vector2i(0, 0)), "underground_spring", true, true)
	grid.place_item_3d(HexMath.axial_to_3d(-1, Vector2i(1, 0)), "glow_crystal", true, true)
	var u_bur := HexMath.axial_to_3d(-1, Vector2i(-1, 0))
	grid.place_item_3d(u_bur, "root_burrow", true, true)
	grid.add_overlay_3d(u_bur, "mole", true, true)

	grid.place_item_3d(HexMath.axial_to_3d(1, Vector2i(0, 0)), "floating_cloud", true, true)
	grid.place_item_3d(HexMath.axial_to_3d(1, Vector2i(1, 0)), "mini_balloon", true, true)
	var s_isl := HexMath.axial_to_3d(1, Vector2i(-1, 0))
	grid.place_item_3d(s_isl, "sky_island", true, true)
	grid.add_overlay_3d(s_isl, "star_owl", true, true)

	return {
		"milk": k_milk,
		"cat": k_cat,
		"bf": k_bf,
		"sq": k_sq,
		"hg": k_hg,
		"cap": k_cap,
		"deer": k_deer,
		"sparrow": k_sparrow,
		"frog": k_frog,
	}


func _trigger_milk_laugh(grid: GridManager, milk_key: Vector3i, stage_dur: float = 2.0) -> void:
	var vis: Node3D = grid.get_item_visual_3d(milk_key)
	if vis != null:
		var m: Node = vis.get_node_or_null("AmbientMotion")
		if m is ItemAmbientMotion:
			(m as ItemAmbientMotion).trigger_laugh(stage_dur)


func _run_social_reel() -> void:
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
	var top_bar: TopBarUI = main.get_node("UIRoot/TopBarUI") as TopBarUI
	var rem: RandomEventManager = main.get_node("RandomEventManager") as RandomEventManager
	_cam_rig = main.get_node("JarCameraRig") as JarCameraRig

	rem.enabled = false
	draft.set_game_mode(DraftManager.GameMode.SANDBOX)
	grid.clear_all(false, false, false, true)
	top_bar.dismiss_rotate_hint()
	top_bar.set_photo_mode(true)
	var ph_hint: Node = top_bar.get_node_or_null("PhotoModeHint")
	if ph_hint is Control:
		(ph_hint as Control).visible = false
	_build_social_overlay(main)

	# 预先造好完整丰茂瓶子（开心奶龙 C 位！）
	var animals: Dictionary = _populate_lush_bottle(grid, exp_mgr, growth, hydro)

	# ============================================================
	# BEAT 1 (0.0s - 2.6s): 黄金 3 秒情绪钩子 —— 奶龙 C 位 + 漫天樱花！
	# ============================================================
	atmo.set_mood(AtmosphereManager.Mood.GOLDEN_SUNSET, true)
	atmo.trigger_seasonal_burst()
	_cam_rig._yaw_rad = 0.08
	_cam_rig._pitch_rad = deg_to_rad(-22.0)
	_cam_rig.set_recommended_distance(20.0, false)
	_pop_hook("打工人的电子布洛芬", "我在瓶子里养了只会大笑的奶龙", "独立开发 · 零压力微缩粘土生态瓶")
	await _wait_frames(24, 0.18)
	# 开场就让奶龙捂肚子笑起来，3秒直接留人！
	_trigger_milk_laugh(grid, animals["milk"] as Vector3i, 1.8)
	await _wait_frames(54, 0.22)

	# ============================================================
	# BEAT 2 (2.6s - 5.8s): 指尖微缩造景 —— 晴昼全景 + 拍新版 poster.png
	# ============================================================
	atmo.set_mood(AtmosphereManager.Mood.SUNNY_AFTERNOON, true)
	_cam_rig._yaw_rad = -0.18
	_cam_rig._pitch_rad = deg_to_rad(-24.0)
	_cam_rig.set_recommended_distance(22.0, false)
	_pop_hook("指尖微缩造景", "随手一放，瀑布树屋和奶龙都来了", "连点堆山出瀑布 · 三树合体发光精灵树屋")
	await _wait_frames(18, 0.24)
	# 拍全新含奶龙的晴天全景主视觉 poster.png！
	await _save_clean_shot("poster.png")
	await _wait_frames(78, 0.26)

	# ============================================================
	# BEAT 3 (5.8s - 11.0s): 超级近景名场面 —— 奶龙【捂腹捧笑 → 宽蹲摊掌大笑】！
	# ============================================================
	_pop_hook("点一下直接绷不住", "奶龙现场表演捂肚捧腹大笑", "还有 14 种小动物会烤火、采蜜、互打招呼")
	_cam_rig._yaw_rad = 0.12
	_cam_rig._pitch_rad = deg_to_rad(-18.5)
	_cam_rig.set_recommended_distance(12.2, true)
	# 触发周围小伙伴互动（橘猫烤火、蓝蝶振翅采蜜、松鼠扒树、刺猬嗅花、水豚泡汤、灵鹿轻跑、麻雀啄食）
	for ak: Variant in [animals["cat"], animals["bf"], animals["sq"], animals["hg"], animals["cap"], animals["deer"], animals["sparrow"]]:
		var vis: Node3D = grid.get_item_visual_3d(ak as Vector3i)
		if vis != null:
			var m: Node = vis.get_node_or_null("AmbientMotion")
			if m is ItemAmbientMotion:
				(m as ItemAmbientMotion).try_start_prop_interaction()
	await _wait_frames(22, 0.14)

	# 核心高光：轻点开心奶龙触发两段式大笑（先捂腹捧笑 2.0s -> 再宽蹲摊掌大笑 2.0s）！
	grid.interact_cell_3d(animals["milk"] as Vector3i)
	_trigger_milk_laugh(grid, animals["milk"] as Vector3i, 2.0)
	await _wait_frames(34, 0.15)
	# 抓拍奶龙捧腹大笑 + 小动物环绕的高清特写静帧 scene_animals.png！
	await _save_clean_shot("scene_animals.png")
	await _wait_frames(46, 0.18)

	# 切到第二段「宽蹲举手摊掌大笑」+ 旁边的橘猫与水豚也开心蹦跳冒爱心！
	grid.interact_cell_3d(animals["cat"] as Vector3i)
	grid.interact_cell_3d(animals["cap"] as Vector3i)
	await _wait_frames(54, 0.20)

	# ============================================================
	# BEAT 4 (11.0s - 14.2s): 纵向三层反差惊喜 —— 地下紫水晶 → 云端猫头鹰
	# ============================================================
	_pop_hook("竖屏三层立体世界", "地下藏水晶，云端住着猫头鹰", "暗泉滋养 · 细雨白云 · 跨层生态联动")
	_cam_rig.set_recommended_distance(21.5, true)
	layer_sw.switch_to_layer(GridManager.LAYER_UNDERGROUND, true, true)
	await _wait_frames(48, 0.38)

	layer_sw.switch_to_layer(GridManager.LAYER_SKY, true, true)
	await _wait_frames(48, 0.38)

	# ============================================================
	# BEAT 5 (14.2s - 17.6s): 最高潮氛围反差 —— 一秒切星空微雨夜光（奶龙在篝火边发光！）
	# ============================================================
	layer_sw.switch_to_layer(GridManager.LAYER_SURFACE, true, true)
	_cam_rig._yaw_rad = 0.05
	_cam_rig.set_recommended_distance(23.5, true)
	_pop_hook("氛围感直接拉满", "切到星空雨夜的那一秒被治愈了", "篝火暖光 · 荧光蘑菇 · 奶龙伴你入眠")
	atmo.set_mood(AtmosphereManager.Mood.STARRY_RAIN, false)
	atmo.trigger_seasonal_burst()
	await _wait_frames(45, 0.30)
	await _save_clean_shot("scene_night.png")
	await _wait_frames(57, 0.34)

	# ============================================================
	# BEAT 6 (17.6s - 20.6s): 治愈暖光结尾 + 开局送奶龙下载落版卡
	# ============================================================
	_hide_hook()
	atmo.set_mood(AtmosphereManager.Mood.GOLDEN_SUNSET, false)
	atmo.trigger_seasonal_burst()
	_cam_rig.set_recommended_distance(24.5, true)
	_trigger_milk_laugh(grid, animals["milk"] as Vector3i, 2.2)
	await _wait_frames(18, 0.34)

	_end_card.scale = Vector2(0.90, 0.90)
	var tw_end := _end_card.create_tween().set_parallel(true)
	tw_end.tween_property(_end_card, "modulate:a", 1.0, 0.35)
	tw_end.tween_property(_end_card, "scale", Vector2.ONE, 0.40).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _wait_frames(72, 0.30)

	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))
	print("[SocialReel] Finished recording Nailong social reel & 3 fresh stills!")
	quit(0)
