# 《掌中生态瓶》v2.0 增量升级架构规范 (Tech Spec)

## 1. 兼容原则（严禁破坏 v1 稳定功能）
- 保持原有 `HexMath`、`JarCameraRig`、`AtmosphereManager` 核心接口不变。
- `SaveManager` 必须支持 **`save_version: 2`** 并编写自动迁移函数：读取到旧版 v1 存档时，自动补齐新增默认值（`elevation=0, moisture=50, overgrowth=0, affinity=0`），确保旧存档零报错加载。

## 2. 核心格子数据模型扩展（TileData v2）
每个六边形格子在 `GridManager` 中的运行时状态扩展为：
```json
{
  "q": 0,
  "r": 0,
  "locked": false,
  "elevation": 0,
  "item_id": "soil",
  "overlays": ["firefly"],
  "moisture": 50,
  "overgrowth": 0,
  "creature_affinity": 0,
  "cluster_id": null
}
```
- **海拔视觉规则**：3D 世界坐标 `Y = elevation * 0.45`；海拔 > 0 时，下方自动拉伸或堆叠基座柱体，避免地形悬空穿帮。
- **动态容器加载**：`GridManager` 改为根据 `bottle_id` 读取 `data/bottles.json` 中的 `tiles` 坐标数组动态生成网格与锁定障碍物（`locked: true` 不可被铲除或覆盖），不再写死半径 2 的圆瓶。

## 3. 新增核心脚本模块
```text
scripts/
├── core/
│   ├── ElevationHydroSystem    # 地形堆高/挖低；每次地形或水源变化时重算高低差，生成/销毁相邻瀑布 VFX 并广播湿润度
│   ├── ClusterMergeSystem      # 基于 BFS 连通块检测同海拔同类型 3+ 连格（如 3x water -> forest_lake，3x pine -> spirit_treehouse）
│   └── GrowthTickSystem        # 低频定时心跳(每5秒)：缓慢蒸发非水源周边 moisture、累积草木 overgrowth、触发湿润花朵杂交判定
├── tools/
│   ├── ToolController          # 管理当前 ToolMode 状态机(PLACE / WATERING_CAN / SCISSORS / TWEEZERS / SHOVEL)
│   ├── WateringCanTool         # 持续射线喷水雾粒子 + 提升命中格 moisture + 播放水声/轻震动
│   ├── ScissorsTool            # 滑动切割检测 overgrowth >= 70 的格子，重置为 0 并生成飞向 UI 的露珠颗粒
│   └── TweezersTool            # 拖拽零食到含生物 overlay 格子，消耗零食 -> 提升 creature_affinity -> 触发开心动画与奖励
├── progression/
│   ├── OrderManager            # 读取 data/orders.json，实时校验当前瓶子是否满足所有 conditions，处理过关发奖
│   ├── EconomyManager          # 管理微光露珠(Dew)数量、商店解锁状态、零食库存
│   └── ShelfManager            # 管理窗台博古架多瓶存档槽位(最多6个)与挂机露珠气泡生成
└── ui/
    ├── ToolBarUI               # 5种手作工具切换栏 + 零食数量显示
    ├── OrderChecklistUI        # 委托模式的折叠式任务进度清单与“交付”按钮
    └── ShelfHomeUI             # 阳光窗台多瓶展示主页、商店弹窗、切换进入/退出单瓶编辑场景
```

## 4. 数据合并规范
- 开发 Milestone 6 时，将 `data/items_v2_patch.json` 合并入 `data/items.json`，将 `data/reactions_v2_patch.json` 合并入 `data/reactions.json`（保留 v1 全部条目）。
- 瀑布与多格合体由 `ElevationHydroSystem` 和 `ClusterMergeSystem` 协同 `ReactionEngine` 触发，统一受最大连锁深度保护与 `0.3s` 错峰动画节奏控制。
