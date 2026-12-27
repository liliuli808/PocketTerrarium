class_name CrossLayerSystem
extends Node

## v3.0 纵向三层生态跨层联动系统（地下 -1 / 地表 0 / 云端 1）
## - underground_spring (-1, q, r): 持续将正上方 (0, q, r) 湿润度锁定为 100%
## - glow_crystal (-1, q, r): 为上方反应提供活力加成 (+25%)
## - root_burrow (-1, q, r): 若正上方有树 (pine / sakura_tree / spirit_treehouse) 则引来 mole (戴帽小鼹鼠) 并解锁图鉴
## - floating_cloud (1, q, r): 周期性向下方地表降下温柔细雨并润湿 (0, q, r) 至 100%
## - mini_balloon (1, q, r): 定期产出少量微光露珠奖励
## - sky_island (1, q, r): 若正下方有 spirit_treehouse / pine 则迎来 star_owl (摘星猫头鹰) 并解锁图鉴

signal cross_layer_event(layer_key: Vector3i, effect_kind: String)
signal cross_layer_creature_born(layer_key: Vector3i, creature_id: String, rx_id: String)

const SYNERGY_INTERVAL_SEC: float = 6.0
const TREE_ITEMS: Array[String] = ["pine", "sakura_tree", "spirit_treehouse"]

@export var grid_manager: GridManager
@export var reaction_engine: ReactionEngine
@export var feedback_manager: FeedbackManager
@export var economy_manager: Node = null
@export var plant_growth_system: PlantGrowthSystem

var _timer: Timer = null


func _ready() -> void:
	_timer = Timer.new()
	_timer.name = "CrossLayerTimer"
	_timer.wait_time = SYNERGY_INTERVAL_SEC
	_timer.autostart = true
	_timer.timeout.connect(evaluate_synergies)
	add_child(_timer)

	if grid_manager != null:
		grid_manager.item_placed_3d.connect(_on_any_item_changed)
		grid_manager.item_transformed_3d.connect(_on_any_item_changed)
		grid_manager.grid_state_restored.connect(evaluate_synergies)


func _on_any_item_changed(_key: Vector3i, _item_id: String, _replaced: String) -> void:
	evaluate_synergies()


## 检查指定地表坐标下方是否存在地心紫水晶（提供活力加成）
func has_crystal_boost_below(surface_coord: Vector2i) -> bool:
	if grid_manager == null:
		return false
	var under_k := HexMath.axial_to_3d(GridManager.LAYER_UNDERGROUND, surface_coord)
	return grid_manager.get_item_id_3d(under_k) == "glow_crystal"


func evaluate_synergies() -> void:
	if grid_manager == null:
		return

	# 1. 地下层 (-1) -> 地表层 (0)
	for coord: Vector2i in grid_manager.get_layer_coords(GridManager.LAYER_UNDERGROUND):
		var uk := HexMath.axial_to_3d(GridManager.LAYER_UNDERGROUND, coord)
		var sk := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, coord)
		var u_item: String = grid_manager.get_item_id_3d(uk)
		if u_item.is_empty():
			continue
		match u_item:
			"underground_spring":
				if grid_manager.has_cell_3d(sk):
					grid_manager.set_moisture_3d(sk, 100.0)
					cross_layer_event.emit(uk, "hydrate_above_surface")
			"root_burrow":
				if TREE_ITEMS.has(grid_manager.get_item_id_3d(sk)):
					if not grid_manager.has_overlay_3d(uk, "mole"):
						if grid_manager.add_overlay_3d(uk, "mole", true, true):
							if feedback_manager != null:
								feedback_manager.play_sfx("mole_squeak")
								feedback_manager.play_reaction_vfx(grid_manager.get_tile_world_top_3d(uk), "earth_sparkle", grid_manager)
							if reaction_engine != null:
								reaction_engine.mark_codex_unlocked("rx_underground_mole")
							cross_layer_event.emit(uk, "spawn_mole")
							cross_layer_creature_born.emit(uk, "mole", "rx_underground_mole")

	# 2. 云端层 (1) -> 地表层 (0)
	for coord: Vector2i in grid_manager.get_layer_coords(GridManager.LAYER_SKY):
		var ck := HexMath.axial_to_3d(GridManager.LAYER_SKY, coord)
		var sk := HexMath.axial_to_3d(GridManager.LAYER_SURFACE, coord)
		var c_item: String = grid_manager.get_item_id_3d(ck)
		if c_item.is_empty():
			continue
		match c_item:
			"floating_cloud":
				if grid_manager.has_cell_3d(sk):
					grid_manager.set_moisture_3d(sk, 100.0)
					if plant_growth_system != null:
						plant_growth_system.accelerate_growth(sk, 12.0)
					if grid_manager.is_layer_unlocked(GridManager.LAYER_SKY):
						_spawn_cloud_rain_droplets(grid_manager.get_tile_world_top_3d(ck), grid_manager.get_tile_world_top_3d(sk))
						if feedback_manager != null:
							feedback_manager.play_reaction_vfx(grid_manager.get_tile_world_top_3d(sk), "water_ripple", grid_manager)
					cross_layer_event.emit(ck, "gentle_rain_below")
			"mini_balloon":
				if economy_manager != null and economy_manager.has_method("add_dew"):
					economy_manager.call("add_dew", 5)
					cross_layer_event.emit(ck, "passive_dew_bonus")
			"sky_island":
				var below_id: String = grid_manager.get_item_id_3d(sk)
				if below_id == "spirit_treehouse" or below_id == "pine":
					if not grid_manager.has_overlay_3d(ck, "star_owl"):
						if grid_manager.add_overlay_3d(ck, "star_owl", true, true):
							if feedback_manager != null:
								feedback_manager.play_sfx("owl_hoot_soft")
								feedback_manager.play_reaction_vfx(grid_manager.get_tile_world_top_3d(ck), "star_feathers", grid_manager)
							if reaction_engine != null:
								reaction_engine.mark_codex_unlocked("rx_sky_owl")
							cross_layer_event.emit(ck, "spawn_star_owl")
							cross_layer_creature_born.emit(ck, "star_owl", "rx_sky_owl")


## 软绵细雨云降下晶莹水滴的视觉动画（复刻参考图白云下方蓝水滴）
func _spawn_cloud_rain_droplets(from_pos: Vector3, to_pos: Vector3) -> void:
	if grid_manager == null or not is_instance_valid(grid_manager):
		return
	var rain_root := Node3D.new()
	rain_root.name = "CloudRainBurst"
	grid_manager.add_child(rain_root)

	var drop_mesh := SphereMesh.new()
	drop_mesh.radius = 0.055
	drop_mesh.height = 0.14
	drop_mesh.radial_segments = 6
	drop_mesh.rings = 4

	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color("#7BD7FF")
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.emission_enabled = true
	drop_mat.emission = Color("#7BD7FF")
	drop_mat.emission_energy_multiplier = 0.9

	var local_from: Vector3 = grid_manager.to_local(from_pos)
	var local_to: Vector3 = grid_manager.to_local(to_pos)
	for i: int in range(6):
		var drop := MeshInstance3D.new()
		drop.mesh = drop_mesh
		drop.material_override = drop_mat
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ox: float = randf_range(-0.48, 0.48)
		var oz: float = randf_range(-0.48, 0.48)
		drop.position = local_from + Vector3(ox, -0.15, oz)
		rain_root.add_child(drop)

		var tw := drop.create_tween()
		tw.tween_interval(float(i) * 0.08)
		tw.tween_property(drop, "position:y", local_to.y + 0.1, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(drop, "scale", Vector3(0.2, 0.2, 0.2), 0.72)

	var cleaner := rain_root.create_tween()
	cleaner.tween_interval(1.35)
	cleaner.tween_callback(rain_root.queue_free)
