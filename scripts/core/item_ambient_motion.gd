class_name ItemAmbientMotion
extends Node

## 为生态瓶内的活泼物件与全部 14 种小动物提供生动、富有性格的微缩粘土动效与邻格自主漫游 AI：
## - 非动物物件：篝火摇曳、温泉雾袅袅、树木微风、云朵/热气球/星石漂浮
## - 全部小动物：每物种独立状态机（漫步/蛙跳/蠕动/啄食/啃松果/打盹伸懒腰/钻洞探头/歪头盘旋/8字飞舞）
##   + 自主跨邻格地形漫游（自动面向移动方向、跟随海拔起伏、落地接触阴影实时跟随与缩放）
##   + 点击/喂食专属开心互动动画（trigger_excited）

@export var motion_kind: String = ""

enum AnimalState {
	IDLE_LOOK,
	MOVE_TO_TARGET,
	SPECIAL_ACT,
	EXCITED,
	APPROACH_PROP,
	INTERACT_PROP,
}

const ANIMAL_KINDS: Array[String] = [
	"animal_frog",
	"animal_cat",
	"animal_capybara",
	"animal_snail",
	"animal_ladybug",
	"animal_sparrow",
	"animal_squirrel",
	"animal_butterfly",
	"animal_hedgehog",
	"animal_mole",
	"animal_owl",
	"animal_deer",
	"bird_nest",
]

const WALKABLE_LAND_ITEMS: Array[String] = [
	"", "soil", "lush_grass", "clover", "daisy", "stone_path",
	"flower_red", "flower_white", "flower_pink", "star_rose", "lavender", "lily_bell",
]
const WALKABLE_FROG_ITEMS: Array[String] = [
	"", "soil", "lush_grass", "water", "forest_lake", "clover", "daisy", "stone_path",
]
const FIRE_PROPS: Array[String] = ["campfire", "lantern"]
const WATER_PROPS: Array[String] = ["water", "forest_lake", "onsen_pool", "watermill"]
const FLOWER_PROPS: Array[String] = [
	"flower_red", "flower_white", "flower_pink", "star_rose",
	"daisy", "lavender", "lily_bell", "clover",
]
const TREE_PROPS: Array[String] = [
	"pine", "sakura_tree", "willow", "maple_tree", "golden_ginkgo", "spirit_treehouse",
]
const BUILDING_PROPS: Array[String] = ["cabin", "forest_mailbox", "wood_fence"]
const UNDERGROUND_PROPS: Array[String] = ["glow_crystal", "underground_spring", "root_burrow"]
const SKY_PROPS: Array[String] = ["floating_cloud", "mini_balloon", "sky_island"]
const ANIMAL_ITEM_IDS: Array[String] = [
	"cat", "frog", "capybara", "snail", "ladybug", "sparrow",
	"squirrel", "blue_butterfly", "hedgehog", "mole", "star_owl", "aurora_deer", "milk_frog",
]

var _target: Node3D = null # ClayModel（负责局部弹跳/伸展/歪头/俯仰）
var _mover: Node3D = null  # AnimalMover（负责地面 XZ 漫游 + 海拔 Y + 朝向转向）
var _shadow: Node3D = null # ContactShadow（贴地跟随 + 离地时柔和缩小）
var _base_pos: Vector3 = Vector3.ZERO
var _shadow_base_scale: Vector3 = Vector3.ONE
var _time: float = 0.0
var _phase: float = 0.0
var _flame_nodes: Array[Node3D] = []

# 奶蛙双态大笑兼容
var _anim_player: AnimationPlayer = null
var _laugh_model: Node3D = null
var _laugh_anim_name: String = ""
var _belly_model: Node3D = null
var _belly_anim_player: AnimationPlayer = null
var _belly_anim_name: String = ""
var _active_laugh_model: Node3D = null
var _active_laugh_player: AnimationPlayer = null
var _active_laugh_is_belly: bool = false
var _is_laughing: bool = false
var _laugh_timer: float = 0.0
var _laugh_stage_duration: float = 3.2

# 小动物自主行为状态机 & 跨格漫游数据
var _rng := RandomNumberGenerator.new()
var _grid_manager: Node = null
var _home_key: Vector3i = Vector3i.ZERO
var _current_tile_key: Vector3i = Vector3i.ZERO
var _has_grid_binding: bool = false
var _is_overlay_animal: bool = false

var _state: int = AnimalState.IDLE_LOOK
var _state_time: float = 0.0
var _state_duration: float = 1.6
var _excited_big: bool = false
var _excited_base_yaw: float = 0.0

# 移动插值（处于 _mover 的父节点局部坐标，自动兼容 JitterHolder 缩放/旋转）
var _move_from_local: Vector3 = Vector3.ZERO
var _move_to_local: Vector3 = Vector3.ZERO
var _move_target_key: Vector3i = Vector3i.ZERO
var _move_hops: int = 1
var _move_arc_height: float = 0.0
var _facing_yaw: float = 0.0
var _target_yaw: float = 0.0
var _special_variant: int = 0
var _flight_angle: float = 0.0
var _flight_radius: float = 0.75
var _flight_base_y: float = 0.55

# 骨骼动画播放器（12 种立体小动物的真实 Armature Skeleton3D：Idle / Walk / Interact / Happy）
var _skel_anim_player: AnimationPlayer = null
var _has_skel_rig: bool = false
var _active_skel_clip: String = ""
var _skel_clips: Dictionary = {}

# 附近物件互动数据（APPROACH_PROP -> INTERACT_PROP）
var _prop_key: Vector3i = Vector3i(-999, 0, 0)
var _prop_item_id: String = ""
var _prop_act: String = "" # warm_fire | sip_water | sniff_flower | nuzzle_tree | poke_mushroom | knock_building | admire_crystal | play_cloud | greet_friend
var _prop_vfx: String = ""
var _prop_face_yaw: float = 0.0
var _prop_world_pos: Vector3 = Vector3.ZERO
var _prop_hover_y: float = 0.0
var _prop_nudge_fired: bool = false
var _prop_vfx_cooldown: float = 0.0
var _prop_is_reply: bool = false


func setup(target: Node3D, kind: String, mover: Node3D = null, shadow: Node3D = null) -> void:
	_target = target
	_mover = mover if mover != null else target
	_shadow = shadow
	motion_kind = kind
	_rng.randomize()
	_phase = _rng.randf() * TAU
	_flight_angle = _rng.randf() * TAU
	if _target != null:
		_base_pos = _target.position
	if _shadow != null:
		_shadow_base_scale = _shadow.scale
	# 错峰启动，避免同屏动物完全同步机械起跳
	_state = AnimalState.IDLE_LOOK
	_state_time = 0.0
	_state_duration = _rng.randf_range(0.45, 1.85)
	if motion_kind == "campfire" and _target != null:
		_collect_flames(_target)
	elif ANIMAL_KINDS.has(motion_kind) and _target != null:
		_init_skeletal_rig()


func has_skeletal_rig() -> bool:
	return _has_skel_rig


func get_active_skeletal_clip() -> String:
	return _active_skel_clip


func _init_skeletal_rig() -> void:
	_skel_anim_player = _find_animation_player(_target)
	_has_skel_rig = false
	_active_skel_clip = ""
	_skel_clips.clear()
	if _skel_anim_player == null:
		return
	var names: PackedStringArray = _skel_anim_player.get_animation_list()
	for clip: String in ["Idle", "Walk", "Interact", "Happy"]:
		if names.has(clip):
			var anim: Animation = _skel_anim_player.get_animation(clip)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
				_skel_clips[clip] = true
	if _skel_clips.has("Idle"):
		_has_skel_rig = true
		_play_skeletal_clip("Idle", 0.0, 1.0)
		var idle_anim: Animation = _skel_anim_player.get_animation("Idle")
		if idle_anim != null and idle_anim.length > 0.05:
			_skel_anim_player.seek(_rng.randf() * idle_anim.length, true)


func _play_skeletal_clip(clip_name: String, blend_sec: float = 0.20, speed: float = 1.0) -> void:
	if not _has_skel_rig or _skel_anim_player == null or not is_instance_valid(_skel_anim_player):
		return
	if not _skel_clips.has(clip_name):
		clip_name = "Idle"
	if _active_skel_clip != clip_name:
		_active_skel_clip = clip_name
		_skel_anim_player.play(clip_name, blend_sec)
	_skel_anim_player.speed_scale = speed


func _sync_skeletal_clip() -> void:
	if not _has_skel_rig:
		return
	if _state == AnimalState.EXCITED:
		_play_skeletal_clip("Happy", 0.12, 1.22 if _excited_big else 1.05)
		return
	if motion_kind == "animal_butterfly":
		if _state == AnimalState.INTERACT_PROP:
			_play_skeletal_clip("Interact", 0.16, 1.15)
		elif _state == AnimalState.SPECIAL_ACT:
			_play_skeletal_clip("Idle", 0.25, 1.0)
		else:
			_play_skeletal_clip("Walk", 0.18, 1.18)
		return
	if motion_kind == "animal_owl":
		if _state == AnimalState.SPECIAL_ACT or _state == AnimalState.APPROACH_PROP:
			_play_skeletal_clip("Walk", 0.16, 1.15)
		elif _state == AnimalState.INTERACT_PROP:
			_play_skeletal_clip("Interact", 0.20, 1.0)
		else:
			_play_skeletal_clip("Idle", 0.25, 1.0)
		return
	if motion_kind == "animal_mole":
		if _state == AnimalState.SPECIAL_ACT or _state == AnimalState.INTERACT_PROP:
			_play_skeletal_clip("Interact", 0.18, 1.0)
		elif _state == AnimalState.APPROACH_PROP:
			_play_skeletal_clip("Walk", 0.15, 1.1)
		else:
			_play_skeletal_clip("Idle", 0.24, 1.0)
		return

	match _state:
		AnimalState.MOVE_TO_TARGET, AnimalState.APPROACH_PROP:
			var spd: float = 1.05
			if motion_kind in ["animal_frog", "animal_sparrow", "animal_squirrel"]:
				spd = 1.18
			elif motion_kind == "animal_snail":
				spd = 0.88
			elif motion_kind == "animal_ladybug":
				spd = 1.25
			_play_skeletal_clip("Walk", 0.16, spd)
		AnimalState.SPECIAL_ACT, AnimalState.INTERACT_PROP:
			_play_skeletal_clip("Interact", 0.20, 1.0)
		_:
			_play_skeletal_clip("Idle", 0.25, 1.0)


## 绑定到生态瓶网格坐标，开启邻格地形漫游与实时坐标同步
func bind_grid(grid_manager: Node, home_key: Vector3i, is_overlay: bool = false) -> void:
	_grid_manager = grid_manager
	_home_key = home_key
	_current_tile_key = home_key
	_move_target_key = home_key
	_has_grid_binding = (grid_manager != null)
	_is_overlay_animal = is_overlay
	if _mover != null and is_instance_valid(_mover):
		_move_from_local = _mover.position
		_move_to_local = _mover.position
		_facing_yaw = _mover.rotation.y
		_target_yaw = _facing_yaw


func is_animal_motion() -> bool:
	return ANIMAL_KINDS.has(motion_kind) or motion_kind == "firefly" or motion_kind == "milk_frog"


func get_current_tile_key() -> Vector3i:
	return _current_tile_key


func get_live_world_position() -> Vector3:
	if _target != null and is_instance_valid(_target) and _target.is_inside_tree():
		return _target.global_position
	if _mover != null and is_instance_valid(_mover) and _mover.is_inside_tree():
		return _mover.global_position
	return Vector3.ZERO


## 点击/喂食触发动物专属开心反应（big=true 为喂食/收编豪华庆祝）
func trigger_excited(big: bool = false) -> void:
	if motion_kind == "milk_frog":
		trigger_laugh(3.2)
		return
	if not is_animal_motion():
		return
	_state = AnimalState.EXCITED
	_state_time = 0.0
	_excited_big = big
	_state_duration = 1.35 if big else 0.95
	if _mover != null and is_instance_valid(_mover):
		_excited_base_yaw = _mover.rotation.y


## 主动寻找并开始与附近 1 格内物件或小伙伴的互动（供自主 AI 与测试调用）
func try_start_prop_interaction() -> bool:
	if not is_animal_motion() or motion_kind == "bird_nest" or motion_kind == "firefly" or motion_kind == "milk_frog":
		return false
	var candidate: Dictionary = _pick_nearby_prop_interaction()
	if candidate.is_empty():
		return false
	_begin_prop_approach(candidate)
	return true


## 查询当前正在进行的附近物件互动信息
func get_active_prop_interaction() -> Dictionary:
	if _state != AnimalState.APPROACH_PROP and _state != AnimalState.INTERACT_PROP:
		return {}
	return {
		"state": _state,
		"act": _prop_act,
		"prop_key": _prop_key,
		"prop_item_id": _prop_item_id,
		"vfx": _prop_vfx,
	}


## 收到邻格小伙伴的打招呼：转身面朝对方并回以开心的歪头轻蹦
func receive_friend_greeting(from_world_pos: Vector3) -> void:
	if not is_animal_motion() or _state == AnimalState.EXCITED or _state == AnimalState.INTERACT_PROP:
		return
	if _mover == null or not is_instance_valid(_mover):
		return
	var parent_3d: Node3D = _mover.get_parent() as Node3D
	if parent_3d != null and parent_3d.is_inside_tree():
		var from_local: Vector3 = parent_3d.global_transform.affine_inverse() * from_world_pos
		var d: Vector3 = from_local - _mover.position
		if d.x * d.x + d.z * d.z > 0.001:
			_prop_face_yaw = atan2(d.x, d.z)
			_target_yaw = _prop_face_yaw
	_state = AnimalState.INTERACT_PROP
	_state_time = 0.0
	_state_duration = 1.45
	_prop_act = "greet_friend"
	_prop_item_id = "friend"
	_prop_vfx = ""
	_prop_hover_y = 0.28 if motion_kind == "animal_butterfly" else 0.0
	_prop_nudge_fired = true
	_prop_is_reply = true


## 奶蛙专属双态控制：常态微笑待机，点击后先播「捧腹大笑」再承接「宽蹲举手摊掌大笑」
func setup_milk_frog(idle_target: Node3D, laugh_target: Node3D, belly_target: Node3D = null) -> void:
	_target = idle_target
	_mover = idle_target
	_laugh_model = laugh_target
	_belly_model = belly_target
	motion_kind = "milk_frog"
	_rng.randomize()
	_phase = _rng.randf() * TAU
	if _target != null:
		_base_pos = _target.position
		_target.visible = true
	_anim_player = _prepare_laugh_model(_laugh_model, "laugh")
	_belly_anim_player = _prepare_laugh_model(_belly_model, "belly")
	if _anim_player == null and _belly_anim_player != null:
		_laugh_model = _belly_model
		_laugh_anim_name = _belly_anim_name
		_anim_player = _belly_anim_player
		_belly_model = null
		_belly_anim_player = null


func _prepare_laugh_model(model: Node3D, kind: String) -> AnimationPlayer:
	if model == null or not is_instance_valid(model):
		return null
	model.visible = false
	var player: AnimationPlayer = _find_animation_player(model)
	if player == null:
		return null
	var anim_name: String = ""
	var anim_list: PackedStringArray = player.get_animation_list()
	if anim_list.has("BellyLaugh"):
		anim_name = "BellyLaugh"
	else:
		for a_name: String in anim_list:
			if a_name != "RESET":
				anim_name = a_name
				break
	if not anim_name.is_empty():
		var anim: Animation = player.get_animation(anim_name)
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR
	player.stop()
	if kind == "laugh":
		_laugh_anim_name = anim_name
	elif kind == "belly":
		_belly_anim_name = anim_name
	return player


func trigger_laugh(duration: float = 3.2) -> void:
	if motion_kind != "milk_frog" or _laugh_model == null or not is_instance_valid(_laugh_model):
		return
	_is_laughing = true
	_laugh_stage_duration = maxf(1.2, duration)
	if _target != null and is_instance_valid(_target):
		_target.visible = false
		_target.scale = Vector3.ONE
	var belly_ok: bool = _belly_model != null and is_instance_valid(_belly_model)
	_play_laugh_stage(belly_ok)


func _play_laugh_stage(use_belly: bool) -> void:
	var model: Node3D = _belly_model if use_belly else _laugh_model
	var player: AnimationPlayer = _belly_anim_player if use_belly else _anim_player
	var anim_name: String = _belly_anim_name if use_belly else _laugh_anim_name
	for other: Node3D in [_laugh_model, _belly_model]:
		if other != null and is_instance_valid(other) and other != model:
			other.visible = false
	for other_player: AnimationPlayer in [_anim_player, _belly_anim_player]:
		if other_player != null and is_instance_valid(other_player) and other_player != player:
			other_player.stop()
	_active_laugh_model = model
	_active_laugh_player = player
	_active_laugh_is_belly = use_belly
	_laugh_timer = _laugh_stage_duration
	if model == null or not is_instance_valid(model):
		return
	model.visible = true
	if player != null and not anim_name.is_empty():
		player.play(anim_name)
		player.seek(0.0, true)


func is_laughing() -> bool:
	return _is_laughing


func _end_laugh() -> void:
	_is_laughing = false
	_laugh_timer = 0.0
	for player: AnimationPlayer in [_anim_player, _belly_anim_player]:
		if player != null and is_instance_valid(player):
			player.stop()
	for model: Node3D in [_laugh_model, _belly_model]:
		if model != null and is_instance_valid(model):
			model.visible = false
	_active_laugh_model = null
	_active_laugh_player = null
	_active_laugh_is_belly = false
	if _target != null and is_instance_valid(_target):
		_target.visible = true
		_target.scale = Vector3.ONE


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch: Node in node.get_children():
		var found: AnimationPlayer = _find_animation_player(ch)
		if found != null:
			return found
	return null


func _process(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	_time += delta
	var t: float = _time + _phase

	if ANIMAL_KINDS.has(motion_kind):
		_process_animal(delta, t)
		return

	match motion_kind:
		"firefly":
			_process_firefly(delta, t)
		"steam":
			var pulse: float = 0.5 + 0.5 * sin(t * 1.35)
			_target.position = _base_pos + Vector3(sin(t * 0.8) * 0.03, pulse * 0.075, cos(t * 0.7) * 0.03)
			_target.rotation.y = t * 0.22
		"campfire":
			for i: int in range(_flame_nodes.size()):
				var fn: Node3D = _flame_nodes[i]
				if not is_instance_valid(fn):
					continue
				var sy: float = 0.94 + 0.12 * sin(t * 7.5 + float(i) * 1.7)
				var sxz: float = 1.0 / sqrt(sy)
				fn.scale = Vector3(sxz, sy, sxz)
		"breathe":
			var b: float = 1.0 + 0.055 * sin(t * 2.4)
			_target.scale = Vector3(1.0 + (1.0 - b) * 0.5, b, 1.0 + (1.0 - b) * 0.5)
		"milk_frog":
			if _is_laughing:
				_laugh_timer -= delta
				if _laugh_timer <= 0.0:
					if _active_laugh_is_belly and _belly_model != null and is_instance_valid(_belly_model) and _laugh_model != null and is_instance_valid(_laugh_model):
						_play_laugh_stage(false)
					else:
						_end_laugh()
			else:
				var bm: float = 1.0 + 0.045 * sin(t * 2.2)
				_target.scale = Vector3(1.0 + (1.0 - bm) * 0.45, bm, 1.0 + (1.0 - bm) * 0.45)
		"sakura":
			_target.rotation.z = sin(t * 1.1) * 0.028
			_target.rotation.x = cos(t * 0.85) * 0.020
		"cloud":
			_target.position = _base_pos + Vector3(sin(t * 0.48) * 0.10, sin(t * 0.95) * 0.09, cos(t * 0.42) * 0.08)
		"balloon":
			_target.position = _base_pos + Vector3(sin(t * 0.55) * 0.16, sin(t * 1.25) * 0.12, cos(t * 0.48) * 0.16)
			_target.rotation.y = sin(t * 0.35) * 0.35
			_target.rotation.z = sin(t * 0.95) * 0.06
		"sky_island":
			_target.position = _base_pos + Vector3(0.0, sin(t * 1.1) * 0.075, 0.0)
			_target.rotation.y = sin(t * 0.25) * 0.12


# ============================================================
# 萤火虫：更灵动的 3D 曲线盘旋飞舞 + 轻点螺旋闪烁
# ============================================================

func _process_firefly(delta: float, t: float) -> void:
	if _state == AnimalState.EXCITED:
		_state_time += delta
		var p: float = clampf(_state_time / maxf(0.1, _state_duration), 0.0, 1.0)
		var lift: float = sin(p * PI) * 0.42
		var ang: float = p * TAU * 2.0
		_target.position = _base_pos + Vector3(cos(ang) * 0.22, lift, sin(ang) * 0.22)
		_target.rotation.y = -ang
		var sc: float = 1.0 + sin(p * PI) * 0.25
		_target.scale = Vector3.ONE * sc
		if _state_time >= _state_duration:
			_state = AnimalState.IDLE_LOOK
			_target.scale = Vector3.ONE
		return

	var r_mod: float = 0.18 + 0.10 * sin(t * 0.72)
	var x: float = sin(t * 1.35) * r_mod
	var z: float = sin(t * 2.70) * r_mod * 0.75
	var y: float = 0.08 + sin(t * 2.35) * 0.14 + cos(t * 1.1) * 0.06
	_target.position = _base_pos + Vector3(x, y, z)
	_target.rotation.y = atan2(cos(t * 1.35), cos(t * 2.70) * 1.5)
	var pulse: float = 1.0 + 0.09 * sin(t * 5.2)
	_target.scale = Vector3.ONE * pulse


# ============================================================
# 13 种立体小动物自主生命状态机
# ============================================================

func _process_animal(delta: float, t: float) -> void:
	_state_time += delta
	if _prop_vfx_cooldown > 0.0:
		_prop_vfx_cooldown = maxf(0.0, _prop_vfx_cooldown - delta)
	_sync_skeletal_clip()

	# 1. 专属开心互动状态（点击 / 喂食）
	if _state == AnimalState.EXCITED:
		_tick_excited(delta)
		return

	# 2. 通用「走向/飞向附近物件 -> 做出互动动作」状态（所有物种共享）
	if _state == AnimalState.APPROACH_PROP:
		_tick_prop_approach(delta, t)
		return
	if _state == AnimalState.INTERACT_PROP:
		_tick_prop_interact(delta, t)
		return

	# 3. 独立定制循环型物种（蓝翼幻蝶 / 戴帽鼹鼠 / 树梢鸟窝 / 摘星猫头鹰）
	match motion_kind:
		"animal_butterfly":
			_tick_butterfly(delta, t)
			return
		"animal_mole":
			_tick_mole(delta, t)
			return
		"bird_nest":
			_tick_bird_nest(delta, t)
			return
		"animal_owl":
			_tick_owl(delta, t)
			return

	# 4. 通用地面/水陆漫游型物种（青蛙 / 橘猫 / 水豚 / 蜗牛 / 瓢虫 / 麻雀 / 松鼠 / 刺猬 / 灵鹿）
	match _state:
		AnimalState.IDLE_LOOK:
			_tick_ground_idle(delta, t)
			if _state_time >= _state_duration:
				_choose_next_ground_state()
		AnimalState.MOVE_TO_TARGET:
			_tick_ground_move(delta, t)
			if _state_time >= _state_duration:
				_finish_ground_move()
		AnimalState.SPECIAL_ACT:
			_tick_ground_special(delta, t)
			if _state_time >= _state_duration:
				_enter_idle_look()


# ---- 状态 1：待机张望（明显呼吸 + 好奇左右转头歪脑） ----

func _enter_idle_look() -> void:
	_state = AnimalState.IDLE_LOOK
	_state_time = 0.0
	match motion_kind:
		"animal_squirrel", "animal_sparrow":
			_state_duration = _rng.randf_range(0.8, 1.7)
		"animal_capybara", "animal_snail":
			_state_duration = _rng.randf_range(1.6, 3.0)
		_:
			_state_duration = _rng.randf_range(1.1, 2.3)
	# 偶尔轻轻转头看向新方向
	if _mover != null and is_instance_valid(_mover):
		_target_yaw = _facing_yaw + _rng.randf_range(-1.05, 1.05)


func _tick_ground_idle(delta: float, t: float) -> void:
	if _has_skel_rig:
		_target.scale = _target.scale.lerp(Vector3.ONE, clampf(delta * 10.0, 0.0, 1.0))
		_target.position = _target.position.lerp(_base_pos, clampf(delta * 10.0, 0.0, 1.0))
		_target.rotation = _target.rotation.lerp(Vector3.ZERO, clampf(delta * 8.0, 0.0, 1.0))
		if _mover != null and is_instance_valid(_mover) and _mover != _target:
			_facing_yaw = lerp_angle(_facing_yaw, _target_yaw, clampf(delta * 4.5, 0.0, 1.0))
			_mover.rotation.y = _facing_yaw
		_update_shadow_for_height(0.0)
		return

	var breath_amp: float = 0.065
	var breath_freq: float = 2.8
	var tilt_amp: float = 0.08
	match motion_kind:
		"animal_frog":
			breath_amp = 0.09 # 青蛙鼓腮呼吸更明显
			breath_freq = 3.2
			tilt_amp = 0.05
		"animal_capybara":
			breath_amp = 0.07
			breath_freq = 1.9
			tilt_amp = 0.07
		"animal_sparrow", "animal_squirrel":
			breath_amp = 0.07
			breath_freq = 4.2
			tilt_amp = 0.14
		"animal_deer":
			breath_amp = 0.055
			breath_freq = 2.2
			tilt_amp = 0.06

	var b: float = 1.0 + breath_amp * sin(t * breath_freq)
	var sxz: float = 1.0 + (1.0 - b) * 0.55
	_target.scale = _target.scale.lerp(Vector3(sxz, b, sxz), clampf(delta * 10.0, 0.0, 1.0))
	_target.position = _target.position.lerp(_base_pos, clampf(delta * 10.0, 0.0, 1.0))

	# 俏皮歪头与微点头
	var head_tilt: float = sin(_state_time * 2.5) * tilt_amp
	var head_nod: float = sin(_state_time * 1.9 + 0.7) * (tilt_amp * 0.6)
	_target.rotation.z = lerpf(_target.rotation.z, head_tilt, clampf(delta * 8.0, 0.0, 1.0))
	_target.rotation.x = lerpf(_target.rotation.x, head_nod, clampf(delta * 8.0, 0.0, 1.0))
	_target.rotation.y = lerpf(_target.rotation.y, 0.0, clampf(delta * 8.0, 0.0, 1.0))

	if _mover != null and is_instance_valid(_mover) and _mover != _target:
		_facing_yaw = lerp_angle(_facing_yaw, _target_yaw, clampf(delta * 4.5, 0.0, 1.0))
		_mover.rotation.y = _facing_yaw
	_update_shadow_for_height(0.0)


# ---- 状态决策：下一次去与附近物件互动、漫游、还是演招牌小动作 ----

func _choose_next_ground_state() -> void:
	# 优先以约 48% 概率发现并互动附近的篝火、花朵、水洼、树木、建筑或小伙伴！
	if _has_grid_binding and _rng.randf() < 0.48:
		if try_start_prop_interaction():
			return

	var special_prob: float = 0.38
	match motion_kind:
		"animal_cat", "animal_capybara", "animal_squirrel", "animal_sparrow", "animal_ladybug":
			special_prob = 0.45
		"animal_snail", "animal_hedgehog":
			special_prob = 0.30
		"animal_frog":
			special_prob = 0.25

	if _rng.randf() < special_prob:
		_start_ground_special()
	else:
		_start_ground_move()


# ---- 状态 2：跨邻格 / 格内自由漫游（自动朝向 + 物种步态） ----

func _start_ground_move() -> void:
	if _mover == null or not is_instance_valid(_mover):
		_enter_idle_look()
		return
	if motion_kind == "animal_capybara":
		_start_ground_special()
		return
	var dest: Dictionary = _pick_roam_destination()
	_move_from_local = _mover.position
	_move_to_local = dest["local_pos"] as Vector3
	_move_target_key = dest["tile_key"] as Vector3i
	var dist: float = _move_from_local.distance_to(_move_to_local)
	if dist < 0.08:
		_start_ground_special()
		return

	var dir: Vector3 = _move_to_local - _move_from_local
	_target_yaw = atan2(dir.x, dir.z)
	_state = AnimalState.MOVE_TO_TARGET
	_state_time = 0.0

	match motion_kind:
		"animal_frog":
			_move_hops = 1 if dist < 0.85 else 2
			_move_arc_height = clampf(0.36 + dist * 0.24, 0.36, 0.68)
			_state_duration = 0.22 + float(_move_hops) * 0.46 # 含蓄力蹲起 + 大跳
		"animal_sparrow":
			_move_hops = clampi(int(round(dist / 0.24)), 2, 5)
			_move_arc_height = 0.22
			_state_duration = float(_move_hops) * 0.24
		"animal_squirrel":
			_move_hops = clampi(int(round(dist / 0.34)), 2, 4)
			_move_arc_height = 0.28
			_state_duration = float(_move_hops) * 0.26
		"animal_snail":
			_move_hops = maxi(2, int(round(dist / 0.16)))
			_move_arc_height = 0.0
			_state_duration = clampf(dist / 0.24, 1.4, 3.6) # 慢悠悠蠕动
		"animal_ladybug":
			_move_hops = 1
			_move_arc_height = 0.05
			_state_duration = clampf(dist / 0.72, 0.55, 1.55)
		"animal_hedgehog":
			_move_hops = 1
			_move_arc_height = 0.06
			_state_duration = clampf(dist / 0.55, 0.8, 2.0)
		"animal_capybara":
			_move_hops = 1
			_move_arc_height = 0.04
			_state_duration = clampf(dist / 0.38, 1.1, 2.4)
		"animal_deer":
			_move_hops = clampi(int(round(dist / 0.45)), 2, 4)
			_move_arc_height = 0.18
			_state_duration = clampf(dist / 0.82, 0.9, 2.1)
		_: # animal_cat
			_move_hops = clampi(int(round(dist / 0.35)), 2, 4)
			_move_arc_height = 0.12
			_state_duration = clampf(dist / 0.78, 0.8, 1.9)


func _tick_ground_move(delta: float, _t: float) -> void:
	if _mover == null or not is_instance_valid(_mover):
		return
	var p: float = clampf(_state_time / maxf(0.05, _state_duration), 0.0, 1.0)
	_facing_yaw = lerp_angle(_facing_yaw, _target_yaw, clampf(delta * 11.0, 0.0, 1.0))
	if _mover != _target:
		_mover.rotation.y = _facing_yaw

	var hop_y: float = 0.0

	if _has_skel_rig:
		if motion_kind == "animal_frog":
			if p < 0.22:
				_mover.position = _move_from_local
				hop_y = 0.0
			elif p < 0.90:
				var jp_r: float = (p - 0.22) / 0.68
				var sub_r: float = fmod(jp_r * float(_move_hops), 1.0)
				_mover.position = _move_from_local.lerp(_move_to_local, jp_r)
				hop_y = sin(sub_r * PI) * _move_arc_height * 0.78
			else:
				_mover.position = _move_to_local
				hop_y = 0.0
		elif motion_kind == "animal_snail":
			var cycles_r: float = float(_move_hops)
			var eased_r: float = clampf(p + sin(p * cycles_r * TAU) / (cycles_r * TAU * 1.8), 0.0, 1.0)
			_mover.position = _move_from_local.lerp(_move_to_local, eased_r)
			hop_y = 0.0
		elif motion_kind in ["animal_sparrow", "animal_squirrel", "animal_deer"]:
			_mover.position = _move_from_local.lerp(_move_to_local, p)
			var sub_r2: float = fmod(p * float(_move_hops), 1.0)
			hop_y = sin(sub_r2 * PI) * (_move_arc_height * 0.65)
		else:
			_mover.position = _move_from_local.lerp(_move_to_local, p)
			hop_y = 0.0
		_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
		_target.scale = Vector3.ONE
		_target.rotation = Vector3.ZERO
		_update_shadow_for_height(hop_y)
		return

	match motion_kind:
		"animal_frog":
			# 0.0~0.24 蓄力下蹲，0.24~0.90 抛物线大跳，0.90~1.0 落地回弹
			if p < 0.24:
				var cp: float = p / 0.24
				var sq: float = sin(cp * PI * 0.5)
				_mover.position = _move_from_local
				_target.scale = Vector3(1.0 + 0.26 * sq, 1.0 - 0.30 * sq, 1.0 + 0.26 * sq)
				_target.rotation.x = 0.16 * sq
				_target.position = _base_pos
			elif p < 0.90:
				var jp: float = (p - 0.24) / 0.66
				var sub: float = fmod(jp * float(_move_hops), 1.0)
				_mover.position = _move_from_local.lerp(_move_to_local, jp)
				hop_y = sin(sub * PI) * _move_arc_height
				_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
				var stretch: float = sin(sub * PI)
				_target.scale = Vector3(1.0 - 0.14 * stretch, 1.0 + 0.26 * stretch, 1.0 - 0.14 * stretch)
				_target.rotation.x = lerpf(-0.24, 0.22, sub)
			else:
				var lp: float = (p - 0.90) / 0.10
				_mover.position = _move_to_local
				var sq2: float = sin(lp * PI)
				_target.position = _base_pos
				_target.scale = Vector3(1.0 + 0.22 * sq2, 1.0 - 0.22 * sq2, 1.0 + 0.22 * sq2)
				_target.rotation.x = 0.0

		"animal_snail":
			# 一伸一缩蠕动前进：偶数半拍拉长推前，奇数半拍收紧跟进
			var cycles: float = float(_move_hops)
			var wave: float = sin(p * cycles * TAU)
			var eased_p: float = clampf(p + sin(p * cycles * TAU) / (cycles * TAU * 1.6), 0.0, 1.0)
			_mover.position = _move_from_local.lerp(_move_to_local, eased_p)
			_target.position = _base_pos
			_target.scale = Vector3(1.0 - 0.10 * wave, 1.0 - 0.08 * wave, 1.0 + 0.20 * wave)
			_target.rotation.z = sin(p * cycles * PI) * 0.06
			_target.rotation.x = -0.05 * maxf(0.0, wave)

		"animal_hedgehog":
			# 企鹅式左右摇摆小碎步
			_mover.position = _move_from_local.lerp(_move_to_local, p)
			var step_ang: float = p * 18.0
			hop_y = absf(sin(step_ang)) * 0.07
			_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
			_target.rotation.z = sin(step_ang) * 0.18
			_target.rotation.x = 0.06 * absf(cos(step_ang))
			_target.scale = Vector3(1.0 + 0.04 * sin(step_ang * 2.0), 1.0 - 0.04 * sin(step_ang * 2.0), 1.0)

		"animal_ladybug":
			# 嗒嗒快步小跑
			_mover.position = _move_from_local.lerp(_move_to_local, p)
			var w: float = p * 24.0
			hop_y = absf(sin(w)) * 0.045
			_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
			_target.rotation.z = sin(w) * 0.14
			_target.rotation.x = 0.05
			_target.scale = Vector3.ONE

		"animal_sparrow", "animal_squirrel":
			# 连蹦带跳（清脆多段小抛物线）
			_mover.position = _move_from_local.lerp(_move_to_local, p)
			var sub_h: float = fmod(p * float(_move_hops), 1.0)
			hop_y = sin(sub_h * PI) * _move_arc_height
			_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
			var st: float = sin(sub_h * PI)
			_target.scale = Vector3(1.0 - 0.10 * st, 1.0 + 0.18 * st, 1.0 - 0.10 * st)
			_target.rotation.x = lerpf(-0.18, 0.16, sub_h)
			_target.rotation.z = sin(p * float(_move_hops) * PI) * 0.08

		"animal_capybara":
			# 淡定慢踱步（微倾平稳）
			_mover.position = _move_from_local.lerp(_move_to_local, p)
			var w_cap: float = p * 10.0
			hop_y = absf(sin(w_cap)) * 0.04
			_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
			_target.rotation.z = sin(w_cap) * 0.09
			_target.scale = Vector3(1.0, 1.0 + 0.04 * absf(sin(w_cap)), 1.0)

		"animal_deer":
			# 优雅森林轻跃漫步
			_mover.position = _move_from_local.lerp(_move_to_local, p)
			var sub_d: float = fmod(p * float(_move_hops), 1.0)
			hop_y = sin(sub_d * PI) * _move_arc_height
			_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
			var st_d: float = sin(sub_d * PI)
			_target.scale = Vector3(1.0 - 0.06 * st_d, 1.0 + 0.11 * st_d, 1.0 - 0.06 * st_d)
			_target.rotation.x = lerpf(-0.12, 0.08, sub_d)
			_target.rotation.z = sin(p * float(_move_hops) * PI) * 0.05

		_: # animal_cat 轻盈猫步小跑
			_mover.position = _move_from_local.lerp(_move_to_local, p)
			var sub_c: float = fmod(p * float(_move_hops), 1.0)
			hop_y = sin(sub_c * PI) * _move_arc_height
			_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
			var st_c: float = sin(sub_c * PI)
			_target.scale = Vector3(1.0 - 0.07 * st_c, 1.0 + 0.12 * st_c, 1.0 + 0.05 * st_c)
			_target.rotation.z = sin(p * float(_move_hops) * PI) * 0.10
			_target.rotation.x = lerpf(-0.08, 0.08, sub_c)

	_update_shadow_for_height(hop_y)


func _finish_ground_move() -> void:
	if _mover != null and is_instance_valid(_mover):
		_mover.position = _move_to_local
	_current_tile_key = _move_target_key
	_target.position = _base_pos
	_target.scale = Vector3.ONE
	_target.rotation = Vector3.ZERO
	_update_shadow_for_height(0.0)
	_enter_idle_look()


# ---- 状态 3：每物种招牌小动作（打盹伸懒腰 / 啄食 / 啃松果 / 瓢虫起飞盘旋 / 嗅地 / 昂首） ----

func _start_ground_special() -> void:
	_state = AnimalState.SPECIAL_ACT
	_state_time = 0.0
	_special_variant = _rng.randi_range(0, 1)
	if _mover != null and is_instance_valid(_mover):
		_move_from_local = _mover.position
		_excited_base_yaw = _mover.rotation.y
	match motion_kind:
		"animal_cat":
			_state_duration = 4.2 if _special_variant == 0 else 1.8 # 0=团身打盹 1=伸懒腰
		"animal_capybara":
			_state_duration = 3.8 # 惬意泡汤摇晃打盹
		"animal_ladybug":
			_state_duration = 2.4 # 短距起飞盘旋一圈降落
		"animal_sparrow":
			_state_duration = 1.6 # 哒哒啄食 3 下
		"animal_squirrel":
			_state_duration = 2.0 # 抱松果高频啃啃啃
		"animal_hedgehog":
			_state_duration = 1.8 # 低头嗅地轻抖
		"animal_frog":
			_state_duration = 1.6 # 鼓腮呱呱叫两下
		"animal_snail":
			_state_duration = 2.0 # 抬头左右慢探触角
		"animal_deer":
			_state_duration = 2.4 # 优雅昂首仰望微光
		_:
			_state_duration = 1.8


func _tick_ground_special(_delta: float, _t: float) -> void:
	var p: float = clampf(_state_time / maxf(0.1, _state_duration), 0.0, 1.0)
	var hop_y: float = 0.0

	if _has_skel_rig:
		if motion_kind == "animal_ladybug" and p >= 0.25 and p < 0.85:
			var fp_r: float = (p - 0.25) / 0.60
			hop_y = sin(fp_r * PI) * 0.34
			if _mover != null and is_instance_valid(_mover) and _mover != _target:
				_mover.position = _move_from_local + Vector3(sin(fp_r * TAU) * 0.22, 0.0, (1.0 - cos(fp_r * TAU)) * 0.22)
				_mover.rotation.y = _excited_base_yaw + fp_r * TAU
		elif motion_kind == "animal_ladybug" and p >= 0.85:
			if _mover != null and is_instance_valid(_mover) and _mover != _target:
				_mover.position = _move_from_local
		_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
		_target.scale = Vector3.ONE
		_target.rotation = Vector3.ZERO
		_update_shadow_for_height(hop_y)
		return

	match motion_kind:
		"animal_cat":
			if _special_variant == 0:
				# 团身打盹呼噜：趴低 + 缓慢深呼吸
				var env: float = minf(p * 5.0, minf(1.0, (1.0 - p) * 5.0))
				var purr: float = sin(_state_time * 2.4) * 0.055
				_target.scale = Vector3(1.0 + 0.16 * env - purr * 0.4, 1.0 - 0.24 * env + purr, 1.0 + 0.12 * env)
				_target.rotation.z = sin(_state_time * 1.2) * 0.08 * env
				_target.rotation.x = 0.10 * env
				_target.position = _base_pos
			else:
				# 猫咪伸大懒腰：前趴拉长 -> 拱背收起
				if p < 0.6:
					var sp: float = sin((p / 0.6) * PI)
					_target.scale = Vector3(1.0 - 0.10 * sp, 1.0 - 0.14 * sp, 1.0 + 0.26 * sp)
					_target.rotation.x = 0.24 * sp
				else:
					var ap: float = sin(((p - 0.6) / 0.4) * PI)
					_target.scale = Vector3(1.0 - 0.08 * ap, 1.0 + 0.22 * ap, 1.0 - 0.10 * ap)
					_target.rotation.x = -0.14 * ap
				_target.position = _base_pos

		"animal_capybara":
			# 佛系惬意摇晃打盹（微仰头平衡橘子）
			var env_c: float = minf(p * 4.0, minf(1.0, (1.0 - p) * 4.0))
			var sway: float = sin(_state_time * 2.0) * 0.14 * env_c
			var breathe: float = sin(_state_time * 2.2) * 0.07
			_target.scale = Vector3(1.0 + 0.08 * env_c - breathe * 0.4, 1.0 - 0.10 * env_c + breathe, 1.0 + 0.06 * env_c)
			_target.rotation.z = sway
			_target.rotation.x = -0.10 * env_c + cos(_state_time * 1.5) * 0.04
			_target.position = _base_pos

		"animal_ladybug":
			# 振翅预热 -> 盘旋起飞一圈 -> 轻盈降落
			if p < 0.16:
				_target.rotation.z = sin(_state_time * 42.0) * 0.12
				_target.scale = Vector3(1.08, 0.90, 1.08)
			else:
				var fp: float = (p - 0.16) / 0.84
				var ang: float = fp * TAU
				hop_y = sin(fp * PI) * 0.56
				var rad: float = sin(fp * PI) * 0.34
				if _mover != null and is_instance_valid(_mover) and _mover != _target:
					_mover.position = _move_from_local + Vector3(sin(ang) * rad, 0.0, (1.0 - cos(ang)) * rad)
					_mover.rotation.y = _excited_base_yaw + ang
				_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
				_target.rotation.z = -0.26 * sin(fp * PI) + sin(_state_time * 36.0) * 0.06
				_target.rotation.x = 0.14 * sin(fp * PI)
				_target.scale = Vector3(1.0 + 0.08 * sin(_state_time * 32.0), 1.0, 1.0)

		"animal_sparrow":
			# 3 次清脆前倾啄食 + 歪头
			var peck_wave: float = absf(sin(p * 3.0 * PI))
			_target.rotation.x = peck_wave * 0.38
			_target.rotation.z = sin(p * TAU) * 0.16
			_target.scale = Vector3(1.0, 1.0 - peck_wave * 0.10, 1.0 + peck_wave * 0.12)
			_target.position = _base_pos + Vector3(0.0, peck_wave * 0.03, 0.0)

		"animal_squirrel":
			# 立起抱松果高频啃啃啃
			var env_s: float = minf(p * 5.0, minf(1.0, (1.0 - p) * 5.0))
			var nibble: float = sin(_state_time * 28.0) * 0.07 * env_s
			_target.rotation.x = -0.18 * env_s + nibble
			_target.rotation.z = sin(_state_time * 9.0) * 0.06 * env_s
			_target.scale = Vector3(1.0 - 0.06 * env_s, 1.0 + 0.12 * env_s + nibble * 0.4, 1.0)
			_target.position = _base_pos

		"animal_hedgehog":
			# 鼻尖贴地嗅嗅抖动
			var env_h: float = minf(p * 5.0, minf(1.0, (1.0 - p) * 5.0))
			_target.rotation.x = 0.22 * env_h + sin(_state_time * 24.0) * 0.05 * env_h
			_target.rotation.z = sin(_state_time * 7.0) * 0.10 * env_h
			_target.scale = Vector3(1.0 + 0.06 * env_h, 1.0 - 0.08 * env_h, 1.0 + 0.08 * env_h)
			_target.position = _base_pos

		"animal_frog":
			# 原地鼓腮呱呱叫两声
			var croak: float = pow(absf(sin(p * 2.0 * PI)), 1.5)
			_target.scale = Vector3(1.0 + 0.24 * croak, 1.0 + 0.12 * croak, 1.0 + 0.24 * croak)
			_target.rotation.x = -0.18 * croak
			hop_y = croak * 0.08
			_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)

		"animal_snail":
			# 昂首慢探触角左右打量
			var env_sn: float = minf(p * 4.0, minf(1.0, (1.0 - p) * 4.0))
			_target.rotation.x = -0.22 * env_sn
			_target.rotation.y = sin(p * TAU) * 0.36 * env_sn
			_target.scale = Vector3(1.0 - 0.06 * env_sn, 1.0 + 0.12 * env_sn, 1.0 + 0.10 * env_sn)
			_target.position = _base_pos

		"animal_deer":
			# 优雅昂首仰望 + 温柔点头
			var env_d: float = minf(p * 4.0, minf(1.0, (1.0 - p) * 4.0))
			_target.rotation.x = -0.16 * env_d + sin(_state_time * 2.4) * 0.05
			_target.rotation.y = sin(p * TAU) * 0.28 * env_d
			_target.scale = Vector3(1.0, 1.0 + 0.08 * env_d, 1.0)
			_target.position = _base_pos

	_update_shadow_for_height(hop_y)


# ============================================================
# 特殊生态物种专属循环：蓝翼幻蝶 / 戴帽鼹鼠 / 摘星猫头鹰 / 鸟窝
# ============================================================

func _tick_butterfly(delta: float, t: float) -> void:
	# 在「8 字形跨格优雅飞舞」与「轻落花间歇息」之间交替
	if _state == AnimalState.SPECIAL_ACT:
		# 短暂歇息（轻缓扑翼呼吸）
		var rest_y: float = 0.06 + sin(t * 3.0) * 0.025
		_target.position = _target.position.lerp(_base_pos + Vector3(0.0, rest_y, 0.0), clampf(delta * 5.0, 0.0, 1.0))
		if _has_skel_rig:
			_target.scale = Vector3.ONE
			_target.rotation.x = lerpf(_target.rotation.x, 0.0, clampf(delta * 6.0, 0.0, 1.0))
			_target.rotation.z = lerpf(_target.rotation.z, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		else:
			var flap: float = 1.0 + 0.12 * sin(t * 4.5)
			_target.scale = Vector3(flap, 1.0, 1.0)
			_target.rotation.x = lerpf(_target.rotation.x, -0.08, clampf(delta * 5.0, 0.0, 1.0))
			_target.rotation.z = lerpf(_target.rotation.z, 0.0, clampf(delta * 5.0, 0.0, 1.0))
		_update_shadow_for_height(rest_y)
		if _state_time >= _state_duration:
			_state = AnimalState.IDLE_LOOK
			_state_time = 0.0
			_state_duration = _rng.randf_range(5.5, 9.0)
			_flight_radius = _rng.randf_range(0.55, 1.05 if not _is_overlay_animal else 0.55)
		return

	# 优雅 8 字形盘旋飞舞
	_flight_angle += delta * 1.15
	var rad: float = _flight_radius
	var fx: float = sin(_flight_angle) * rad
	var fz: float = sin(_flight_angle * 2.0) * rad * 0.55
	var fy: float = 0.48 + sin(_flight_angle * 2.4) * 0.22 + cos(_flight_angle * 1.1) * 0.10
	var dx: float = cos(_flight_angle) * rad
	var dz: float = cos(_flight_angle * 2.0) * 2.0 * rad * 0.55
	var yaw: float = atan2(dx, dz)

	if _mover != null and is_instance_valid(_mover) and _mover != _target:
		_mover.position = _mover.position.lerp(Vector3(fx, 0.0, fz), clampf(delta * 4.5, 0.0, 1.0))
		_mover.rotation.y = lerp_angle(_mover.rotation.y, yaw, clampf(delta * 7.0, 0.0, 1.0))
	_target.position = _target.position.lerp(_base_pos + Vector3(0.0, fy, 0.0), clampf(delta * 6.0, 0.0, 1.0))
	if _has_skel_rig:
		_target.scale = Vector3.ONE
		_target.rotation.z = -cos(_flight_angle * 2.0) * 0.20
		_target.rotation.x = 0.06 + sin(_flight_angle * 2.4) * 0.06
	else:
		# 高频扑翼缩放 + 过弯自然侧倾
		var wing: float = sin(t * 22.0)
		_target.scale = Vector3(1.0 + 0.22 * wing, 1.0 - 0.08 * wing, 1.0)
		_target.rotation.z = -cos(_flight_angle * 2.0) * 0.28
		_target.rotation.x = 0.14 + sin(_flight_angle * 2.4) * 0.10
	_update_shadow_for_height(fy)

	if _state_time >= _state_duration:
		# 飞舞一圈后，优先以 55% 概率飞到附近花朵上采蜜或与小伙伴打招呼
		if _has_grid_binding and _rng.randf() < 0.55 and try_start_prop_interaction():
			return
		_state = AnimalState.SPECIAL_ACT
		_state_time = 0.0
		_state_duration = _rng.randf_range(1.6, 2.8)


func _tick_mole(delta: float, t: float) -> void:
	# 地下层小鼹鼠：东张西望 -> 钻洞缩下去只露矿工帽 -> 咻地弹出来抖土！
	if _state == AnimalState.SPECIAL_ACT:
		var p: float = clampf(_state_time / maxf(0.1, _state_duration), 0.0, 1.0)
		var sink_y: float = 0.0
		if p < 0.22:
			# 扭着身子钻进洞里
			var dp: float = p / 0.22
			sink_y = -0.36 * dp
			_target.rotation.y = sin(dp * TAU * 2.5) * 0.35
			_target.scale = Vector3(1.0 - 0.10 * dp, 1.0 + 0.10 * dp, 1.0 - 0.10 * dp)
		elif p < 0.72:
			# 藏在洞里偷偷探帽微晃
			sink_y = -0.36 + sin(_state_time * 4.0) * 0.03
			_target.rotation.y = sin(_state_time * 2.2) * 0.22
			_target.scale = Vector3.ONE
		elif p < 0.88:
			# 咻地弹射探出头！
			var up: float = (p - 0.72) / 0.16
			sink_y = lerpf(-0.36, 0.14, sin(up * PI * 0.5))
			_target.scale = Vector3(0.88, 1.20, 0.88)
			_target.rotation.y = 0.0
		else:
			# 落地 Q 弹抖抖身上泥土
			var sp: float = (p - 0.88) / 0.12
			sink_y = lerpf(0.14, 0.0, sp)
			_target.rotation.z = sin(sp * TAU * 2.0) * 0.22 * (1.0 - sp)
			_target.scale = Vector3.ONE.lerp(Vector3(1.12, 0.88, 1.12), sin(sp * PI))
		_target.position = _base_pos + Vector3(0.0, sink_y, 0.0)
		_update_shadow_for_height(maxf(0.0, sink_y))
		if _state_time >= _state_duration:
			_state = AnimalState.IDLE_LOOK
			_state_time = 0.0
			_state_duration = _rng.randf_range(2.2, 4.0)
			_target_yaw = _rng.randf_range(-0.9, 0.9)
		return

	# 探头东张西望
	var b: float = 1.0 + 0.07 * sin(t * 3.0)
	_target.scale = _target.scale.lerp(Vector3(1.0 + (1.0 - b) * 0.5, b, 1.0 + (1.0 - b) * 0.5), clampf(delta * 8.0, 0.0, 1.0))
	_target.position = _target.position.lerp(_base_pos, clampf(delta * 8.0, 0.0, 1.0))
	_target.rotation.z = sin(_state_time * 2.8) * 0.12
	_target.rotation.x = sin(_state_time * 2.0) * 0.06
	if _mover != null and is_instance_valid(_mover) and _mover != _target:
		_facing_yaw = lerp_angle(_facing_yaw, _target_yaw, clampf(delta * 5.0, 0.0, 1.0))
		_mover.rotation.y = _facing_yaw
	_update_shadow_for_height(0.0)
	if _state_time >= _state_duration:
		if _has_grid_binding and _rng.randf() < 0.45 and try_start_prop_interaction():
			return
		_state = AnimalState.SPECIAL_ACT
		_state_time = 0.0
		_state_duration = _rng.randf_range(3.0, 4.2)


func _tick_owl(delta: float, t: float) -> void:
	# 云端摘星猫头鹰：标志性 180° 歪头杀 <-> 起飞绕星石盘旋滑翔一圈再稳稳降落
	if _state == AnimalState.SPECIAL_ACT:
		var p: float = clampf(_state_time / maxf(0.1, _state_duration), 0.0, 1.0)
		var ang: float = p * TAU
		var rad: float = sin(p * PI) * (0.65 if not _is_overlay_animal else 0.42)
		var lift: float = sin(p * PI) * 0.58
		if _mover != null and is_instance_valid(_mover) and _mover != _target:
			_mover.position = Vector3(sin(ang) * rad, 0.0, (1.0 - cos(ang)) * rad * 0.85)
			_mover.rotation.y = _excited_base_yaw + ang
		_target.position = _base_pos + Vector3(0.0, lift, 0.0)
		if _has_skel_rig:
			_target.scale = Vector3.ONE
			_target.rotation.z = -0.16 * sin(p * PI)
			_target.rotation.x = 0.08 * sin(p * PI)
		else:
			var flap: float = sin(t * 14.0) * sin(p * PI)
			_target.scale = Vector3(1.0 + 0.14 * flap, 1.0 - 0.06 * flap, 1.0)
			_target.rotation.z = -0.22 * sin(p * PI)
			_target.rotation.x = 0.14 * sin(p * PI)
		_update_shadow_for_height(lift)
		if _state_time >= _state_duration:
			if _mover != null and is_instance_valid(_mover) and _mover != _target:
				_mover.position = Vector3.ZERO
			_state = AnimalState.IDLE_LOOK
			_state_time = 0.0
			_state_duration = _rng.randf_range(3.2, 5.5)
			_target_yaw = _rng.randf_range(-1.4, 1.4)
		return

	# 栖息歪头杀（猫头鹰招牌好奇歪脖 + 大幅转头）
	if _has_skel_rig:
		_target.scale = Vector3.ONE
		_target.rotation = _target.rotation.lerp(Vector3.ZERO, clampf(delta * 8.0, 0.0, 1.0))
		_target.position = _target.position.lerp(_base_pos, clampf(delta * 8.0, 0.0, 1.0))
	else:
		var hold_tilt: float = sin(_state_time * 1.4)
		var target_z: float = 0.28 if hold_tilt > 0.35 else (-0.28 if hold_tilt < -0.35 else 0.0)
		_target.rotation.z = lerpf(_target.rotation.z, target_z, clampf(delta * 9.0, 0.0, 1.0))
		_target.rotation.x = lerpf(_target.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		var b: float = 1.0 + 0.06 * sin(t * 2.2)
		_target.scale = Vector3(1.0 + (1.0 - b) * 0.4, b, 1.0 + (1.0 - b) * 0.4)
		_target.position = _target.position.lerp(_base_pos, clampf(delta * 8.0, 0.0, 1.0))
	if _mover != null and is_instance_valid(_mover) and _mover != _target:
		_facing_yaw = lerp_angle(_facing_yaw, _target_yaw, clampf(delta * 7.5, 0.0, 1.0))
		_mover.rotation.y = _facing_yaw
	_update_shadow_for_height(0.0)
	if _state_time >= _state_duration:
		if _has_grid_binding and _rng.randf() < 0.45 and try_start_prop_interaction():
			return
		if _rng.randf() < 0.48:
			_state = AnimalState.SPECIAL_ACT
			_state_time = 0.0
			_state_duration = 3.2
			if _mover != null and is_instance_valid(_mover):
				_excited_base_yaw = _mover.rotation.y
		else:
			_state_time = 0.0
			_state_duration = _rng.randf_range(1.6, 2.8)
			_target_yaw = _rng.randf_range(-1.8, 1.8)


func _tick_bird_nest(_delta: float, t: float) -> void:
	# 每隔 3.5 秒左右小鸟探头轻晃啾啾
	var cyc: float = fmod(t, 4.2)
	if cyc < 0.75:
		var p: float = cyc / 0.75
		_target.rotation.z = sin(p * TAU * 2.0) * 0.14 * (1.0 - p * 0.4)
		var hop: float = absf(sin(p * TAU)) * 0.06
		_target.position = _base_pos + Vector3(0.0, hop, 0.0)
		_target.scale = Vector3(1.0 - hop * 0.5, 1.0 + hop * 1.4, 1.0 - hop * 0.5)
	else:
		_target.rotation.z = 0.0
		_target.position = _base_pos
		_target.scale = Vector3.ONE


# ============================================================
# 点击 / 喂食 专属开心庆祝动画（每物种都很有戏！）
# ============================================================

func _tick_excited(_delta: float) -> void:
	var p: float = clampf(_state_time / maxf(0.1, _state_duration), 0.0, 1.0)
	var hops: float = 3.0 if (_excited_big or motion_kind in ["animal_frog", "animal_sparrow", "animal_squirrel"]) else 2.0
	var sub: float = fmod(p * hops, 1.0)
	var jump_h: float = 0.48 if _excited_big else 0.34
	var y_off: float = sin(sub * PI) * jump_h
	var st: float = sin(sub * PI)

	if _has_skel_rig:
		if motion_kind == "animal_butterfly" or motion_kind == "animal_owl":
			y_off = 0.40 + sin(p * PI) * 0.42
			_target.position = _base_pos + Vector3(0.0, y_off, 0.0)
			if _mover != null and is_instance_valid(_mover) and _mover != _target:
				_mover.rotation.y = _excited_base_yaw + p * TAU
		elif motion_kind == "animal_capybara" or motion_kind == "animal_mole":
			y_off = 0.0
			_target.position = _base_pos
		else:
			y_off = sin(sub * PI) * (jump_h * 0.55)
			_target.position = _base_pos + Vector3(0.0, y_off, 0.0)
			if _mover != null and is_instance_valid(_mover) and _mover != _target:
				if _excited_big or motion_kind in ["animal_frog", "animal_squirrel", "animal_ladybug", "animal_hedgehog"]:
					_mover.rotation.y = _excited_base_yaw + p * TAU
				else:
					_mover.rotation.y = _excited_base_yaw + sin(p * TAU * 2.0) * 0.42
		_target.scale = Vector3.ONE
		_target.rotation = Vector3.ZERO
	elif motion_kind == "animal_snail":
		# 蜗牛害羞缩壳再弹起摇晃
		if p < 0.35:
			var sq: float = sin((p / 0.35) * PI)
			_target.scale = Vector3(1.0 + 0.24 * sq, 1.0 - 0.36 * sq, 1.0 + 0.24 * sq)
			_target.position = _base_pos
		else:
			var wp: float = (p - 0.35) / 0.65
			_target.scale = Vector3(1.0, 1.0 + 0.16 * sin(wp * PI), 1.0)
			_target.rotation.z = sin(wp * TAU * 2.0) * 0.22 * (1.0 - wp)
			_target.position = _base_pos + Vector3(0.0, sin(wp * PI) * 0.14, 0.0)
	elif motion_kind == "animal_butterfly" or motion_kind == "animal_owl":
		# 蝶/猫头鹰：高飞欢快螺旋旋转 360°
		y_off = 0.45 + sin(p * PI) * 0.55
		_target.position = _base_pos + Vector3(0.0, y_off, 0.0)
		_target.scale = Vector3(1.0 + 0.18 * sin(p * TAU * 5.0), 1.0, 1.0)
		_target.rotation.z = sin(p * TAU) * 0.24
		if _mover != null and is_instance_valid(_mover) and _mover != _target:
			_mover.rotation.y = _excited_base_yaw + p * TAU
	else:
		# 连跳 + 开心 360° 旋转（大庆祝）或左右摇摆蹭蹭
		_target.position = _base_pos + Vector3(0.0, y_off, 0.0)
		_target.scale = Vector3(1.0 - 0.14 * st, 1.0 + 0.24 * st, 1.0 - 0.14 * st)
		_target.rotation.z = sin(p * TAU * hops) * 0.18
		_target.rotation.x = -0.14 * st
		if _mover != null and is_instance_valid(_mover) and _mover != _target:
			if _excited_big or motion_kind in ["animal_frog", "animal_squirrel", "animal_ladybug", "animal_hedgehog"]:
				_mover.rotation.y = _excited_base_yaw + p * TAU
			else:
				_mover.rotation.y = _excited_base_yaw + sin(p * TAU * 2.0) * 0.55

	_update_shadow_for_height(maxf(0.0, y_off))

	if _state_time >= _state_duration:
		_target.position = _base_pos
		_target.scale = Vector3.ONE
		_target.rotation = Vector3.ZERO
		if _mover != null and is_instance_valid(_mover) and _mover != _target:
			_facing_yaw = _mover.rotation.y
		_update_shadow_for_height(0.0)
		_enter_idle_look()


# ============================================================
# 附近物件与小伙伴互动系统（9 种专属互动动作 + 目标物件微联动）
# ============================================================

func _classify_prop_interaction(item_id: String, has_animal_friend: bool) -> Dictionary:
	if has_animal_friend:
		return {"act": "greet_friend", "vfx": "friend_heart", "weight": 2.4}
	if FIRE_PROPS.has(item_id):
		var w_fire: float = 3.2 if motion_kind in ["animal_cat", "animal_hedgehog", "animal_squirrel"] else 1.8
		return {"act": "warm_fire", "vfx": "warm_sparks", "weight": w_fire}
	if WATER_PROPS.has(item_id):
		var vfx_w: String = "steam_puff" if item_id == "onsen_pool" else "water_sip"
		var w_wat: float = 3.4 if motion_kind in ["animal_frog", "animal_capybara", "animal_deer"] else 1.9
		return {"act": "sip_water", "vfx": vfx_w, "weight": w_wat}
	if FLOWER_PROPS.has(item_id):
		var vfx_f: String = "star_pollen" if item_id in ["star_rose", "lily_bell", "lavender"] else "flower_petals"
		var w_fl: float = 3.6 if motion_kind in ["animal_butterfly", "animal_ladybug", "animal_snail", "animal_deer"] else 2.2
		return {"act": "sniff_flower", "vfx": vfx_f, "weight": w_fl}
	if TREE_PROPS.has(item_id):
		var vfx_t: String = "flower_petals" if item_id == "sakura_tree" else "leaf_rustle"
		var w_tr: float = 3.4 if motion_kind in ["animal_squirrel", "animal_sparrow", "animal_cat", "animal_deer"] else 1.8
		return {"act": "nuzzle_tree", "vfx": vfx_t, "weight": w_tr}
	if item_id == "glow_mushroom":
		return {"act": "poke_mushroom", "vfx": "mushroom_spores", "weight": 2.6}
	if BUILDING_PROPS.has(item_id):
		var w_b: float = 2.6 if motion_kind in ["animal_cat", "animal_sparrow", "animal_hedgehog", "animal_squirrel"] else 1.6
		return {"act": "knock_building", "vfx": "warm_sparks", "weight": w_b}
	if UNDERGROUND_PROPS.has(item_id) and _home_key.x == GridManager.LAYER_UNDERGROUND:
		if item_id == "underground_spring":
			return {"act": "sip_water", "vfx": "water_sip", "weight": 3.0}
		return {"act": "admire_crystal", "vfx": "crystal_glint", "weight": 3.0}
	if SKY_PROPS.has(item_id) and _home_key.x == GridManager.LAYER_SKY:
		return {"act": "play_cloud", "vfx": "cloud_feathers", "weight": 3.0}
	return {}


func _pick_nearby_prop_interaction() -> Dictionary:
	if not _has_grid_binding or _grid_manager == null or not is_instance_valid(_grid_manager):
		return {}
	if _mover == null or _mover.get_parent() == null or not (_mover.get_parent() is Node3D):
		return {}
	var parent_3d := _mover.get_parent() as Node3D
	if not parent_3d.is_inside_tree():
		return {}

	var home2: Vector2i = HexMath.key_to_2d(_home_key)
	var grid_r: int = int(_grid_manager.get("grid_radius"))
	var home_elev: int = int(_grid_manager.call("get_elevation_3d", _home_key))
	var candidates: Array[Dictionary] = []
	var total_w: float = 0.0

	var scan_keys: Array[Vector3i] = []
	for nb: Vector2i in HexMath.get_neighbors(home2, grid_r):
		scan_keys.append(HexMath.axial_to_3d(_home_key.x, nb))

	for nk: Vector3i in scan_keys:
		if not bool(_grid_manager.call("has_cell_3d", nk)):
			continue
		if not bool(_grid_manager.call("is_cell_unlocked_3d", nk)):
			continue
		var nb_elev: int = int(_grid_manager.call("get_elevation_3d", nk))
		if _home_key.x == GridManager.LAYER_SURFACE and absi(nb_elev - home_elev) > 1:
			continue
		var nb_item: String = str(_grid_manager.call("get_item_id_3d", nk))
		var nb_ovs: Array = _grid_manager.call("get_overlays_3d", nk) as Array
		var has_friend: bool = ANIMAL_ITEM_IDS.has(nb_item)
		if not has_friend:
			for ov_v: Variant in nb_ovs:
				if ANIMAL_ITEM_IDS.has(str(ov_v)):
					has_friend = true
					break
		if nb_item.is_empty() and not has_friend:
			continue

		var rule: Dictionary = _classify_prop_interaction(nb_item, has_friend)
		if rule.is_empty():
			continue
		var w: float = float(rule.get("weight", 1.0))
		total_w += w
		candidates.append({
			"key": nk,
			"item_id": nb_item,
			"act": str(rule["act"]),
			"vfx": str(rule["vfx"]),
			"weight": w,
		})

	if candidates.is_empty():
		return {}
	var roll: float = _rng.randf() * total_w
	for c: Dictionary in candidates:
		roll -= float(c["weight"])
		if roll <= 0.0:
			return c
	return candidates[candidates.size() - 1]


func _begin_prop_approach(cand: Dictionary) -> void:
	var parent_3d: Node3D = _mover.get_parent() as Node3D
	var nk: Vector3i = cand["key"] as Vector3i
	var act: String = str(cand["act"])
	var prop_world: Vector3 = _grid_manager.call("get_tile_world_top_3d", nk) as Vector3
	if act == "greet_friend" and _grid_manager.has_method("get_tile_live_creature_pos_3d"):
		prop_world = _grid_manager.call("get_tile_live_creature_pos_3d", nk) as Vector3

	var home_world: Vector3 = _grid_manager.call("get_tile_world_top_3d", _home_key) as Vector3
	var cur_world: Vector3 = _mover.global_position if _mover.is_inside_tree() else home_world
	var vec_from_prop: Vector3 = Vector3(cur_world.x - prop_world.x, 0.0, cur_world.z - prop_world.z)
	if vec_from_prop.length_squared() < 0.001:
		vec_from_prop = Vector3(home_world.x - prop_world.x, 0.0, home_world.z - prop_world.z)
	if vec_from_prop.length_squared() < 0.001:
		vec_from_prop = Vector3(0.0, 0.0, 1.0)
	var dir_from_prop: Vector3 = vec_from_prop.normalized()

	var is_flyer: bool = (motion_kind == "animal_butterfly" or motion_kind == "animal_owl")
	var stand_world: Vector3 = prop_world + dir_from_prop * 0.72
	stand_world.y = home_world.y

	if is_flyer:
		if act == "sniff_flower" or act == "poke_mushroom":
			# 蓝翼幻蝶飞到花冠/荧光菇正上方轻盈悬停采蜜！
			stand_world = prop_world + dir_from_prop * 0.14
			_prop_hover_y = 0.48
		elif act == "play_cloud":
			stand_world = prop_world + dir_from_prop * 0.62
			_prop_hover_y = 0.36
		else:
			stand_world = prop_world + dir_from_prop * 0.52
			_prop_hover_y = 0.42
	elif _is_overlay_animal or motion_kind == "animal_mole":
		# 伴生在建筑/水洼上的动物（如屋前橘猫、地下洞口鼹鼠）靠向本侧格边面向目标物件，不离开宿主
		stand_world = home_world - dir_from_prop * 0.24
		_prop_hover_y = 0.0
	else:
		# 地面漫游动物：走到目标物件前的安全站位（不穿模，贴合地面海拔）
		var standoff: float = 0.76
		if act in ["sniff_flower", "poke_mushroom"]:
			standoff = 0.60
		elif act == "greet_friend":
			standoff = 0.68
		stand_world = prop_world + dir_from_prop * standoff
		# 海拔取两者平滑或起点侧，避免悬空或钻地
		var prop_elev_y: float = (_grid_manager.call("get_tile_world_top_3d", nk) as Vector3).y
		stand_world.y = home_world.y if absf(prop_elev_y - home_world.y) > 0.05 else prop_elev_y
		_prop_hover_y = 0.0

	var inv_xform: Transform3D = parent_3d.global_transform.affine_inverse()
	var local_stand: Vector3 = inv_xform * stand_world
	var local_prop: Vector3 = inv_xform * prop_world
	if _is_overlay_animal and motion_kind != "animal_owl":
		# 伴生动物围绕自身锚点朝向目标方向微移一小步
		var to_prop_local: Vector3 = Vector3(local_prop.x, 0.0, local_prop.z)
		if to_prop_local.length() > 0.01:
			local_stand = to_prop_local.normalized() * 0.18
		else:
			local_stand = Vector3.ZERO

	_prop_key = nk
	_prop_item_id = str(cand["item_id"])
	_prop_act = act
	_prop_vfx = str(cand["vfx"])
	_prop_world_pos = prop_world
	_prop_nudge_fired = false
	_prop_is_reply = false

	_move_from_local = _mover.position
	_move_to_local = local_stand
	_move_target_key = _home_key if _is_overlay_animal else nk
	var face_vec: Vector3 = local_prop - local_stand
	if face_vec.x * face_vec.x + face_vec.z * face_vec.z > 0.0004:
		_prop_face_yaw = atan2(face_vec.x, face_vec.z)
	else:
		_prop_face_yaw = _facing_yaw

	var dist: float = _move_from_local.distance_to(_move_to_local)
	if dist < 0.08 or motion_kind == "animal_capybara" or motion_kind == "animal_mole":
		_enter_prop_interact()
		return

	var move_dir: Vector3 = _move_to_local - _move_from_local
	_target_yaw = atan2(move_dir.x, move_dir.z)
	_state = AnimalState.APPROACH_PROP
	_state_time = 0.0
	if is_flyer:
		_move_hops = 1
		_move_arc_height = 0.35
		_state_duration = clampf(dist / 0.95, 0.75, 1.8)
	elif motion_kind == "animal_frog":
		_move_hops = 1 if dist < 0.85 else 2
		_move_arc_height = clampf(0.36 + dist * 0.22, 0.36, 0.62)
		_state_duration = 0.22 + float(_move_hops) * 0.44
	elif motion_kind == "animal_snail":
		_move_hops = maxi(2, int(round(dist / 0.16)))
		_move_arc_height = 0.0
		_state_duration = clampf(dist / 0.28, 1.1, 3.0)
	else:
		_move_hops = clampi(int(round(dist / 0.34)), 2, 4)
		_move_arc_height = 0.18 if motion_kind in ["animal_sparrow", "animal_squirrel", "animal_deer"] else 0.10
		_state_duration = clampf(dist / 0.80, 0.65, 1.7)


func _tick_prop_approach(delta: float, t: float) -> void:
	if _mover == null or not is_instance_valid(_mover):
		_enter_idle_look()
		return
	var is_flyer: bool = (motion_kind == "animal_butterfly" or motion_kind == "animal_owl")
	if is_flyer:
		var p: float = clampf(_state_time / maxf(0.05, _state_duration), 0.0, 1.0)
		var smooth_p: float = p * p * (3.0 - 2.0 * p)
		_mover.position = _move_from_local.lerp(_move_to_local, smooth_p)
		_facing_yaw = lerp_angle(_facing_yaw, _target_yaw, clampf(delta * 9.0, 0.0, 1.0))
		if _mover != _target:
			_mover.rotation.y = _facing_yaw
		var fly_y: float = lerpf(0.38, _prop_hover_y, smooth_p) + sin(p * PI) * 0.28
		_target.position = _base_pos + Vector3(0.0, fly_y, 0.0)
		if _has_skel_rig:
			_target.scale = Vector3.ONE
			_target.rotation.z = -0.16 * sin(p * PI)
			_target.rotation.x = 0.08
		else:
			var flap: float = sin(t * (22.0 if motion_kind == "animal_butterfly" else 14.0))
			_target.scale = Vector3(1.0 + 0.18 * flap, 1.0 - 0.06 * flap, 1.0)
			_target.rotation.z = -0.20 * sin(p * PI)
			_target.rotation.x = 0.14
		_update_shadow_for_height(fly_y)
		if _state_time >= _state_duration:
			_mover.position = _move_to_local
			_enter_prop_interact()
		return

	_tick_ground_move(delta, t)
	if _state_time >= _state_duration:
		_mover.position = _move_to_local
		_enter_prop_interact()


func _enter_prop_interact() -> void:
	_state = AnimalState.INTERACT_PROP
	_state_time = 0.0
	_target_yaw = _prop_face_yaw
	match _prop_act:
		"warm_fire":
			_state_duration = 3.4
		"sip_water":
			_state_duration = 2.6
		"sniff_flower":
			_state_duration = 2.5
		"nuzzle_tree":
			_state_duration = 2.4
		"poke_mushroom":
			_state_duration = 2.2
		"knock_building":
			_state_duration = 2.2
		"admire_crystal":
			_state_duration = 2.6
		"play_cloud":
			_state_duration = 2.4
		"greet_friend":
			_state_duration = 2.0
		_:
			_state_duration = 2.2


func _fire_prop_response_once() -> void:
	if _prop_nudge_fired:
		return
	_prop_nudge_fired = true
	if _grid_manager == null or not is_instance_valid(_grid_manager):
		return
	var allow_vfx: bool = (_prop_vfx_cooldown <= 0.0)
	if allow_vfx:
		_prop_vfx_cooldown = 4.2
	var vfx_to_play: String = _prop_vfx if allow_vfx else ""
	if _prop_act == "greet_friend":
		if _grid_manager.has_method("notify_friend_greeting_3d"):
			_grid_manager.call("notify_friend_greeting_3d", _prop_key, get_live_world_position())
		return
	var push_dir: Vector3 = _prop_world_pos - get_live_world_position()
	if _grid_manager.has_method("nudge_prop_visual_3d"):
		_grid_manager.call("nudge_prop_visual_3d", _prop_key, push_dir, vfx_to_play)


func _tick_prop_interact(delta: float, t: float) -> void:
	if _mover != null and is_instance_valid(_mover) and _mover != _target:
		_facing_yaw = lerp_angle(_facing_yaw, _prop_face_yaw, clampf(delta * 10.0, 0.0, 1.0))
		_mover.rotation.y = _facing_yaw

	var p: float = clampf(_state_time / maxf(0.1, _state_duration), 0.0, 1.0)
	var hop_y: float = _prop_hover_y
	if p >= 0.34 and not _prop_nudge_fired:
		_fire_prop_response_once()

	if _has_skel_rig:
		if _prop_act == "sniff_flower" and motion_kind == "animal_butterfly":
			hop_y = _prop_hover_y - absf(sin(p * 2.5 * PI)) * 0.14
		elif _prop_act == "play_cloud":
			hop_y = _prop_hover_y + sin(p * PI) * 0.16
		elif _prop_act == "greet_friend" and motion_kind not in ["animal_capybara", "animal_mole", "animal_snail"]:
			hop_y = _prop_hover_y + sin(fmod(p * 2.0, 1.0) * PI) * 0.12
		_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
		_target.scale = Vector3.ONE
		_target.rotation = Vector3.ZERO
		_finish_prop_interact_tick(hop_y)
		return

	match _prop_act:
		"warm_fire":
			# 面对篝火/灯笼：惬意趴坐烤火取暖（橘猫蜷缩呼噜，其他小动物前倾搓手微晃）
			var env: float = minf(p * 4.5, minf(1.0, (1.0 - p) * 4.5))
			if motion_kind == "animal_cat":
				var purr: float = sin(_state_time * 3.0) * 0.06
				_target.scale = Vector3(1.0 + 0.15 * env, 1.0 - 0.22 * env + purr, 1.0 + 0.10 * env)
				_target.rotation.x = 0.14 * env
				_target.rotation.z = sin(_state_time * 1.8) * 0.10 * env
			else:
				var rub: float = sin(_state_time * 14.0) * 0.06 * env
				_target.scale = Vector3(1.0 + 0.06 * env, 1.0 - 0.10 * env, 1.0 + 0.06 * env)
				_target.rotation.x = 0.22 * env + rub
				_target.rotation.z = sin(_state_time * 3.5) * 0.12 * env
			_target.position = _base_pos

		"sip_water":
			# 水边喝水 / 青蛙水豚嬉水拍浪
			if motion_kind == "animal_frog":
				var splash: float = absf(sin(p * 3.0 * PI))
				hop_y = splash * 0.26
				_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
				_target.scale = Vector3(1.0 - 0.10 * splash, 1.0 + 0.20 * splash, 1.0 - 0.10 * splash)
				_target.rotation.x = 0.18 * splash
			elif motion_kind == "animal_capybara":
				var sway: float = sin(_state_time * 2.6) * 0.14
				_target.rotation.z = sway
				_target.rotation.x = -0.12 + sin(_state_time * 2.0) * 0.05
				_target.scale = Vector3(1.06, 0.92 + 0.06 * sin(_state_time * 2.4), 1.06)
				_target.position = _base_pos
			else:
				# 优雅俯身点水喝 3 口，再抬头满足晃脑
				var sip: float = absf(sin(p * 3.0 * PI)) if p < 0.78 else 0.0
				_target.rotation.x = 0.36 * sip - (0.14 * sin((p - 0.78) / 0.22 * PI) if p >= 0.78 else 0.0)
				_target.rotation.z = sin(_state_time * 4.0) * 0.06
				_target.scale = Vector3(1.0, 1.0 - 0.08 * sip, 1.0 + 0.10 * sip)
				_target.position = _base_pos

		"sniff_flower":
			if motion_kind == "animal_butterfly":
				# 悬停在花冠上方俯身采蜜扑翼！
				var dip: float = absf(sin(p * 2.5 * PI))
				hop_y = _prop_hover_y - dip * 0.16
				_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
				var wing: float = sin(t * 26.0)
				_target.scale = Vector3(1.0 + 0.24 * wing, 1.0 - 0.08 * wing, 1.0)
				_target.rotation.x = 0.24 * dip
				_target.rotation.z = sin(_state_time * 4.0) * 0.12
			else:
				# 凑近花朵嗅 2 次香香，满足歪头
				var sniff: float = absf(sin(p * 2.0 * PI)) if p < 0.72 else 0.0
				var twitch: float = sin(_state_time * 24.0) * 0.04 * sniff
				_target.rotation.x = 0.28 * sniff + twitch
				_target.rotation.z = (0.20 * sin((p - 0.72) / 0.28 * PI)) if p >= 0.72 else sin(_state_time * 3.0) * 0.05
				_target.scale = Vector3(1.0, 1.0 - 0.08 * sniff, 1.0 + 0.12 * sniff)
				_target.position = _base_pos + Vector3(0.0, 0.04 * (1.0 - sniff) if p >= 0.72 else 0.0, 0.0)

		"nuzzle_tree":
			if motion_kind == "animal_squirrel":
				# 松鼠兴奋扒拉树干找松果！
				var dig: float = sin(_state_time * 22.0) * 0.10
				hop_y = absf(sin(p * 4.0 * PI)) * 0.12
				_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
				_target.rotation.x = -0.22 + dig
				_target.rotation.z = sin(_state_time * 12.0) * 0.14
				_target.scale = Vector3(0.94, 1.14, 0.94)
			else:
				# 贴近树干蹭痒痒 / 仰头看落叶
				var rub_t: float = sin(p * 3.0 * TAU) * 0.18
				_target.rotation.z = rub_t
				_target.rotation.x = -0.14 * sin(p * PI)
				_target.scale = Vector3(1.0 + 0.08 * absf(rub_t), 1.0 + 0.06 * sin(p * PI), 1.0)
				_target.position = _base_pos

		"poke_mushroom":
			# 好奇试探轻戳荧光蘑菇两下 -> 看到发光孢子后惊喜小后仰！
			if p < 0.55:
				var poke: float = absf(sin((p / 0.55) * 2.0 * PI))
				_target.rotation.x = 0.30 * poke
				_target.position = _base_pos + Vector3(0.0, poke * 0.05, 0.0)
				_target.scale = Vector3(1.0, 1.0 - 0.08 * poke, 1.0 + 0.14 * poke)
			else:
				var wow: float = sin(((p - 0.55) / 0.45) * PI)
				hop_y = wow * 0.22
				_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
				_target.rotation.x = -0.22 * wow
				_target.scale = Vector3(0.92, 1.16 * wow + 1.0 * (1.0 - wow), 0.92)

		"knock_building":
			# 敲敲木屋门 / 嗅嗅森林小邮筒 / 扒栅栏张望
			var knock: float = absf(sin(p * 3.0 * PI)) if p < 0.68 else 0.0
			_target.rotation.x = 0.26 * knock
			_target.rotation.z = sin(p * TAU * 1.5) * 0.14
			hop_y = knock * 0.08
			_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
			_target.scale = Vector3(1.0, 1.0 + 0.10 * knock, 1.0 + 0.08 * knock)

		"admire_crystal":
			# 地下小鼹鼠端详发光紫水晶：歪头赞叹 + 矿工帽轻点
			var env_cr: float = sin(p * PI)
			_target.rotation.x = -0.18 * env_cr + sin(_state_time * 6.0) * 0.05
			_target.rotation.z = sin(_state_time * 3.2) * 0.22 * env_cr
			_target.scale = Vector3(1.0, 1.0 + 0.10 * env_cr, 1.0)
			_target.position = _base_pos + Vector3(0.0, absf(sin(p * 2.0 * PI)) * 0.06, 0.0)

		"play_cloud":
			# 云端猫头鹰贴近白云/热气球轻推玩耍 + 歪头卖萌
			var bump: float = sin(p * 2.0 * PI)
			hop_y = _prop_hover_y + sin(p * PI) * 0.18
			_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
			_target.rotation.z = bump * 0.26
			_target.rotation.x = 0.18 * absf(bump)
			var flap_c: float = sin(t * 14.0)
			_target.scale = Vector3(1.0 + 0.12 * flap_c, 1.0, 1.0)

		"greet_friend":
			# 两个小伙伴面对面歪头轻蹦打招呼！
			var bounces: float = 2.0
			var sub_g: float = fmod(p * bounces, 1.0)
			var bh: float = sin(sub_g * PI) * (0.18 if motion_kind != "animal_snail" else 0.06)
			hop_y = _prop_hover_y + bh
			_target.position = _base_pos + Vector3(0.0, hop_y, 0.0)
			_target.rotation.z = sin(p * TAU * 2.0) * 0.20
			_target.rotation.x = 0.14 * sin(sub_g * PI)
			_target.scale = Vector3(1.0 - 0.08 * sin(sub_g * PI), 1.0 + 0.14 * sin(sub_g * PI), 1.0 - 0.08 * sin(sub_g * PI))

	_finish_prop_interact_tick(hop_y)


func _finish_prop_interact_tick(hop_y: float) -> void:
	_update_shadow_for_height(maxf(0.0, hop_y))

	if _state_time >= _state_duration:
		_target.position = _base_pos
		_target.scale = Vector3.ONE
		_target.rotation = Vector3.ZERO
		_prop_act = ""
		_prop_is_reply = false
		_prop_hover_y = 0.0
		_update_shadow_for_height(0.0)
		if motion_kind == "animal_butterfly":
			_state = AnimalState.IDLE_LOOK
			_state_time = 0.0
			_state_duration = _rng.randf_range(5.0, 8.0)
		elif motion_kind == "animal_owl":
			if _mover != null and is_instance_valid(_mover) and _mover != _target:
				_mover.position = Vector3.ZERO
			_state = AnimalState.IDLE_LOOK
			_state_time = 0.0
			_state_duration = _rng.randf_range(2.6, 4.5)
		else:
			_enter_idle_look()


# ============================================================
# 跨邻格安全漫游目的地计算（自动感知瓶内格子、海拔与水面）
# ============================================================

func _pick_roam_destination() -> Dictionary:
	var fallback := {
		"local_pos": _random_local_offset(0.24),
		"tile_key": _home_key,
	}
	if not _has_grid_binding or _grid_manager == null or not is_instance_valid(_grid_manager):
		return fallback
	if _mover == null or _mover.get_parent() == null or not (_mover.get_parent() is Node3D):
		return fallback
	var parent_3d := _mover.get_parent() as Node3D
	if not parent_3d.is_inside_tree():
		return fallback

	# 伴生在建筑/水洼上的动物（如小屋门口橘猫、温泉水豚）在宿主格周围适度活动，不乱跑太远
	var allow_neighbor_roam: bool = (not _is_overlay_animal) and (_home_key.x == GridManager.LAYER_SURFACE)
	if _is_overlay_animal and motion_kind == "animal_frog":
		allow_neighbor_roam = true

	var candidate_keys: Array[Vector3i] = [_home_key]
	if allow_neighbor_roam:
		var home2: Vector2i = HexMath.key_to_2d(_home_key)
		var grid_r: int = int(_grid_manager.get("grid_radius"))
		var home_elev: int = int(_grid_manager.call("get_elevation_3d", _home_key))
		var allowed_items: Array[String] = WALKABLE_FROG_ITEMS if motion_kind == "animal_frog" else WALKABLE_LAND_ITEMS
		for nb: Vector2i in HexMath.get_neighbors(home2, grid_r):
			var nk := HexMath.axial_to_3d(_home_key.x, nb)
			if not bool(_grid_manager.call("has_cell_3d", nk)):
				continue
			if not bool(_grid_manager.call("is_cell_unlocked_3d", nk)):
				continue
			var nb_elev: int = int(_grid_manager.call("get_elevation_3d", nk))
			if absi(nb_elev - home_elev) > 1:
				continue
			var nb_item: String = str(_grid_manager.call("get_item_id_3d", nk))
			if allowed_items.has(nb_item):
				candidate_keys.append(nk)

	# 70% 概率选择探索相邻可通行格，30% 回到或留在本格活动（防止永远偏离原位）
	var chosen_key: Vector3i = _home_key
	if candidate_keys.size() > 1 and (_current_tile_key == _home_key or _rng.randf() < 0.65):
		chosen_key = candidate_keys[_rng.randi_range(1, candidate_keys.size() - 1)]

	var base_world: Vector3 = _grid_manager.call("get_tile_world_top_3d", chosen_key) as Vector3
	var roam_jitter: float = 0.28 if chosen_key == _home_key else 0.26
	if _is_overlay_animal and chosen_key == _home_key:
		roam_jitter = 0.16
	var ang: float = _rng.randf() * TAU
	var rad: float = _rng.randf_range(0.06, roam_jitter)
	var target_world: Vector3 = base_world + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)

	var local_target: Vector3 = parent_3d.global_transform.affine_inverse() * target_world
	# 若是伴生偏移（如猫在小屋门前 z=0.52），围绕自身初始原点偏移而非回钻小屋内部
	if _is_overlay_animal and chosen_key == _home_key:
		local_target = _random_local_offset(0.16)
	return {
		"local_pos": local_target,
		"tile_key": chosen_key,
	}


func _random_local_offset(max_r: float) -> Vector3:
	var a: float = _rng.randf() * TAU
	var r: float = _rng.randf_range(max_r * 0.25, max_r)
	return Vector3(cos(a) * r, 0.0, sin(a) * r)


func _update_shadow_for_height(height: float) -> void:
	if _shadow == null or not is_instance_valid(_shadow):
		return
	var k: float = clampf(1.0 - height * 0.55, 0.42, 1.0)
	_shadow.scale = _shadow_base_scale * Vector3(k, 1.0, k)


func _collect_flames(node: Node) -> void:
	for ch: Node in node.get_children():
		if ch is Node3D and ch.name.begins_with("Emissive_Flame"):
			_flame_nodes.append(ch as Node3D)
		if ch.get_child_count() > 0:
			_collect_flames(ch)
