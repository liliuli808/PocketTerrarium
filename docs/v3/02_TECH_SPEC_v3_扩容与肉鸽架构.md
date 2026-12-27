# 《掌中生态瓶》v3.0 升级架构规范 (Tech Spec)

## 1. 坐标与存档兼容（Save Version 3）
- **三维六边形坐标**：格子键名由 `(q, r)` 升级为 `(layer, q, r)`，其中 `layer ∈ {-1, 0, 1}`，默认 `layer = 0` 以完全兼容 v1/v2 全部数据。
- **TileData v3 新增字段**：
  - `layer: int`（默认 `0`）
  - `unlock_ring: int`（距中心六边形距离 `HexMath.distance(q, r, 0, 0)`）
  - `is_unlocked: bool`（小于等于当前 `unlocked_radius` 时为 `true`，否则显示柔和迷雾不可放置）
- `SaveManager` 支持 `save_version: 3`，读取 v1/v2 存档时自动归入 `layer = 0` 并默认解锁当前格子。

## 2. 新增模块划分
```text
scripts/
├── core/
│   ├── ExpansionManager        # 管理当前 unlocked_radius(2->3->4) 与 unlocked_layers，触发螺旋破雾动画与瓶身缩放插值
│   └── CrossLayerSystem        # 跨层联动计算：地下暗泉润湿正上方地表格、云端白云给正下方地表降雨、高空星石联动树屋
├── roguelite/
│   ├── VitalityManager         # 维护本局活力值、活力等级、升级阈值曲线，触发升级事件
│   ├── DraftManager            # 探索模式手牌库存管理(item_id -> count)、按权重和已解锁层抽取 data/draft_packs.json 3选1
│   ├── WishManager             # 定时为瓶内生物生成 data/wishes.json 愿望气泡(上限2个)，监听放置/喂食事件实时核销
│   └── RunSettlementManager    # 处理手牌归零/主动封瓶流程：木塞动画、评分结算露珠、写入窗台博古架槽位
├── interaction/
│   ├── JarCameraRig (升级)     # 保持单指旋转 + 新增双指 Pinch Zoom(动态适配瓶身缩放) + 双指限幅平移 + 三层高度预设插值
│   └── LayerCameraSwitcher     # 右侧三档视角电梯(☁️/🌲/🪨)控制目标高度与非当前层的轻微透明化/聚焦高亮
└── ui/
    ├── VitalityBarUI           # 顶部活力进度条 + 等级徽章 + 下次扩圈预告图标
    ├── DraftPackModalUI        # 三选一补给包弹窗（带稀有度柔和边框与卡牌飞入托盘动画）
    ├── WishBubbleUI            # 跟随3D生物头顶的世界坐标转屏幕坐标气泡 UI
    └── BottleSealSummaryUI     # 封瓶珍藏手账结算卡片 UI
```

## 3. 活力升级与扩建解锁曲线表（配置常量）
```json
{
  "level_thresholds": [0, 60, 140, 250, 390, 560, 760],
  "post_cap_step": 220,
  "milestones": {
    "2": { "action": "expand_radius", "value": 3, "toast": "薄雾散去！生态瓶扩大至 37 格" },
    "3": { "action": "unlock_layer", "value": -1, "toast": "发现地下秘境！解锁【地下剖面层】" },
    "4": { "action": "expand_radius", "value": 4, "toast": "瓶中世界升级！扩大至 61 格巨型生态球" },
    "5": { "action": "unlock_layer", "value": 1, "toast": "云端开启！解锁【云端树冠层】" }
  }
}
```

## 4. 移动端体验与性能红线（61 格 + 三层特化）
- **合并批处理 / GPU Instancing**：61 格地形基座与迷雾云团务必共享材质开启实例化渲染（GPU Instancing），确保中端手机稳定 60 FPS。
- **缩放与防误触**：当双指距离变化超过阈值进入 Zoom/Pan 状态时，立即取消当次点击判定（不触发放置或工具动作）。
