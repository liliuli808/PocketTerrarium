class_name HexMath
extends RefCounted

## 轴向六边形网格数学工具（Pointy-Top 布局，XZ 平面）
## 半径 R = 2: 19 格 | R = 3: 37 格 | R = 4: 61 格
## 三维坐标约定：Vector3i(layer, q, r)，layer ∈ {-1: 地下, 0: 地表, 1: 云端}

const HEX_RADIUS: float = 1.0
const GRID_RADIUS: int = 2
const MAX_SURFACE_RADIUS: int = 4
const SQRT3: float = 1.7320508075688772


static func key_3d(layer: int, q: int, r: int) -> Vector3i:
	return Vector3i(layer, q, r)


static func axial_to_3d(layer: int, coord: Vector2i) -> Vector3i:
	return Vector3i(layer, coord.x, coord.y)


static func key_to_2d(key: Vector3i) -> Vector2i:
	return Vector2i(key.y, key.z)


static func get_neighbor_coords_unbounded(coord: Vector2i) -> Array[Vector2i]:
	var neighbors: Array[Vector2i] = []
	for dir: Vector2i in DIRECTIONS:
		neighbors.append(coord + dir)
	return neighbors


## 生成按距离中心由近及远、同圈顺时针排序的坐标（供螺旋破雾扩圈动画使用）
static func get_ring_coords_clockwise(ring: int) -> Array[Vector2i]:
	if ring <= 0:
		return [Vector2i.ZERO]
	var result: Array[Vector2i] = []
	# 从方向 4 (-1, 1) 出发，沿 6 个方向各走 ring 步，呈平滑顺时针环形遍历
	var cur: Vector2i = DIRECTIONS[4] * ring
	for side: int in range(6):
		for _step: int in range(ring):
			result.append(cur)
			cur += DIRECTIONS[side]
	return result

## 相邻 6 个方向的轴向偏移 (q, r)
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
]


## 判断轴向坐标是否在半径 grid_radius 的六边形圆岛内
static func is_valid_coord(coord: Vector2i, grid_radius: int = GRID_RADIUS) -> bool:
	var q: int = coord.x
	var r: int = coord.y
	var s: int = -q - r
	return maxi(maxi(absi(q), absi(r)), absi(s)) <= grid_radius


## 生成半径为 grid_radius 的全部有效轴向坐标（R = 2 时共 19 格）
static func get_all_coords(grid_radius: int = GRID_RADIUS) -> Array[Vector2i]:
	var coords: Array[Vector2i] = []
	for q: int in range(-grid_radius, grid_radius + 1):
		var r_min: int = maxi(-grid_radius, -q - grid_radius)
		var r_max: int = mini(grid_radius, -q + grid_radius)
		for r: int in range(r_min, r_max + 1):
			coords.append(Vector2i(q, r))
	return coords


## 轴向坐标 (q, r) 转 3D 世界坐标 (XZ 平面，y = 0)
static func axial_to_world(coord: Vector2i, radius: float = HEX_RADIUS) -> Vector3:
	var x: float = radius * (SQRT3 * float(coord.x) + (SQRT3 * 0.5) * float(coord.y))
	var z: float = radius * (1.5 * float(coord.y))
	return Vector3(x, 0.0, z)


## 3D 世界坐标 (XZ 平面) 转最近的轴向坐标 (q, r)
static func world_to_axial(world_pos: Vector3, radius: float = HEX_RADIUS) -> Vector2i:
	var q_f: float = ((SQRT3 / 3.0) * world_pos.x - (1.0 / 3.0) * world_pos.z) / radius
	var r_f: float = ((2.0 / 3.0) * world_pos.z) / radius
	return axial_round(q_f, r_f)


## 浮点轴向坐标舍入到精确整数六边形坐标（立方体坐标舍入）
static func axial_round(q_f: float, r_f: float) -> Vector2i:
	var s_f: float = -q_f - r_f

	var q: int = roundi(q_f)
	var r: int = roundi(r_f)
	var s: int = roundi(s_f)

	var q_diff: float = absf(float(q) - q_f)
	var r_diff: float = absf(float(r) - r_f)
	var s_diff: float = absf(float(s) - s_f)

	if q_diff > r_diff and q_diff > s_diff:
		q = -r - s
	elif r_diff > s_diff:
		r = -q - s

	return Vector2i(q, r)


## 查询目标格子周围的有效邻居（最多 6 个）
static func get_neighbors(coord: Vector2i, grid_radius: int = GRID_RADIUS) -> Array[Vector2i]:
	var neighbors: Array[Vector2i] = []
	for dir: Vector2i in DIRECTIONS:
		var candidate: Vector2i = coord + dir
		if is_valid_coord(candidate, grid_radius):
			neighbors.append(candidate)
	return neighbors


## 计算两个轴向坐标之间的六边形曼哈顿距离
static func hex_distance(a: Vector2i, b: Vector2i) -> int:
	var dq: int = absi(a.x - b.x)
	var dr: int = absi(a.y - b.y)
	var ds: int = absi((-a.x - a.y) - (-b.x - b.y))
	return maxi(maxi(dq, dr), ds)


## 获取 Pointy-Top 六边形的 6 个平面顶点（与 Godot CylinderMesh radial_segments=6 对齐）
static func get_hex_corners(radius: float = HEX_RADIUS, y: float = 0.0) -> PackedVector3Array:
	var corners := PackedVector3Array()
	corners.resize(6)
	for i: int in range(6):
		var angle: float = float(i) * (TAU / 6.0)
		corners[i] = Vector3(sin(angle) * radius, y, cos(angle) * radius)
	return corners
