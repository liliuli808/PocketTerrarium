# 《掌中生态瓶》终极统一版技术架构规范 (Tech Spec)

## 1. 兼容与存档迁移规范
- 保持现有 v1 引擎选型及已跑通的核心基础，采用增量改造，不推倒重写。
- 网格三维键名统一为 `(layer, q, r)`，`layer ∈ {-1, 0, 1}`，默认 `layer = 0`。
- `SaveManager` 使用 **`save_version: 3`**，读取 v1/v2 旧存档时自动补齐缺省字段（`layer=0, elevation=0, moisture=50, overgrowth=0, creature_affinity=0, locked=false, is_unlocked=true, cluster_id=null`）。

## 2. 完整 TileData 运行时数据结构
```json
{
  "layer": 0,
  "q": 0,
  "r": 0,
  "unlock_ring": 0,
  "is_unlocked": true,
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
- 地表海拔映射：`WorldY = elevation * 0.45`，`elevation > 0` 时底部自动延伸/堆叠圆润土石基座防悬空。

## 3. 系统模块清单（严格解耦）
```text
ProjectRoot/
├── docs/                           # FINAL_* 权威文档
├── data/                           # items / reactions / bottles / orders / draft_packs / wishes
├── scripts/
│   ├── core/
│   │   ├── HexMath                 # 轴向坐标(q,r)与3D坐标互转(间距基准R=1.0)、6邻居、环距离计算
│   │   ├── GridManager             # 按 bottles.json 动态生成网格、维护三维 TileData 字典、按需显隐柔光网格指示器
│   │   ├── ExpansionManager        # 管控 unlocked_radius(2->3->4) 与层解锁，螺旋破雾动画(0.04s/格)与瓶身缩放插值
│   │   ├── ElevationHydroSystem    # 堆高/挖低地形、计算高低差动态生成瀑布 VFX、向低处广播湿润度
│   │   ├── ClusterMergeSystem      # BFS 连通检测 3+ 相邻 water/pine 合体奇观与拆除还原
│   │   ├── ReactionEngine          # 统一解析 reactions.json (adjacency / moisture_hybrid / cluster_merge / cross_layer)，0.3s错峰，MAX_CASCADE_DEPTH=3
│   │   ├── CrossLayerSystem        # 跨层心跳：地下暗泉润湿上方、云端细雨滋润下方、水晶加成
│   │   └── GrowthTickSystem        # 5秒低频心跳：moisture 缓慢衰减、overgrowth 累积、触发杂交与露珠产出
│   ├── interaction/
│   │   ├── JarCameraRig            # 单指360°旋转(带惯性) + 双指缩放(PC滚轮) + 双指限幅平移(PC右键) + 手势互斥防误触
│   │   ├── LayerCameraSwitcher     # 右侧3档视角电梯(☁️/🌲/💎)平滑切换镜头高度与非当前层柔和聚焦
│   │   ├── RaycastSelector         # 当前激活层的精准格子射线拾取
│   │   └── ShakeDetector           # 加速度计摇一摇触发全瓶季节粒子(2.0s冷却)
│   ├── tools/
│   │   ├── ToolController          # 工具状态机：PLACE / WATERING_CAN / SCISSORS / TWEEZERS / SHOVEL
│   │   ├── WateringCanTool         # 按住拖动喷水雾 + 提湿润度 + 植物舒展动画
│   │   ├── ScissorsTool            # 滑动修剪 overgrowth >= 70 格子 + 掉落露珠飞入顶部UI
│   │   └── TweezersTool            # 拖拽零食投喂生物 -> 涨好感度 + 爱心特效 + 通知 WishManager
│   ├── roguelite/
│   │   ├── VitalityManager         # 活力值积分、升级曲线、派发扩圈/新层解锁里程碑
│   │   ├── DraftManager            # 探索模式手牌库存、按权重与已解锁层抽取 3 选 1 补给包
│   │   ├── WishManager             # 为瓶内生物定时生成心愿气泡(上限2个)并实时核销奖励
│   │   └── RunSettlementManager    # 封瓶木塞动画、生态手账评分结算露珠、存入博古架
│   ├── progression/
│   │   ├── OrderManager            # 读取 orders.json 校验过关清单并发奖
│   │   ├── EconomyManager          # 微光露珠(Dew)、零食库存、商店解锁状态
│   │   └── ShelfManager            # 阳光窗台 6 槽位多瓶管理与挂机露珠气泡
│   ├── atmosphere/
│   │   ├── AtmosphereManager       # 晴天/日落/雨夜平滑插值过渡 + 夜晚自发光 + 白噪音
│   │   └── FeedbackManager         # Q弹 Tween、清脆音效、移动端微震动(Haptics)
│   └── persistence/
│       └── SaveManager             # Save v3 JSON 持久化 + 自动迁移 v1/v2
└── ui/
    ├── TopBarUI                    # v3 顶栏：修长活力胶囊+露珠胶囊+3圆钮(昼夜/拍照/☰更多菜单)+2副圆钮(图鉴/委托)+底部悬浮生态礼盒CTA
    ├── LeftToolBarUI               # 左侧 4 工具按钮(喷壶/剪刀/镊子/铲子)
    ├── RightLayerBarUI             # 右侧 3 档视角电梯(云端/地表/地下)
    ├── BottomDockUI                # 底部奶油毛玻璃托盘(带手牌角标、催熟露槽与零食位)
    ├── DraftPackModalUI            # 3选1补给包弹窗
    ├── WishBubbleUI                # 跟随3D生物头顶的愿望气泡
    ├── OrderChecklistUI            # 委托清单与交付按钮
    ├── BottleSealSummaryUI         # 封瓶结算手账卡
    └── ShelfHomeUI                 # 阳光窗台博古架主页与森林小铺
```

## 4. 活力升级与扩建解锁曲线（双轨：活力等级自动解锁 / 露珠提前解锁）
- 初始露珠与抽卡券统一读取 `data/balance_constants.json`（默认 `100 💧`、`1 张免费抽卡券`）；探索模式初始 14 张手牌与下方 `initial_hand` 一致，且支持随时通过 `expansion_costs_dew`（`1,200 / 3,500 / 8,000 / 18,000 💧`）提前扩圈或开启地下/云端层。
```json
{
  "initial_hand": [
    {"item_id": "soil", "count": 4},
    {"item_id": "water", "count": 3},
    {"item_id": "rock", "count": 2},
    {"item_id": "pine", "count": 3},
    {"item_id": "cabin", "count": 1},
    {"item_id": "campfire", "count": 1}
  ],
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

## 5. 移动端性能红线
- 60 FPS 锁帧；61 格基座与迷雾务必启用 GPU Instancing 批处理；总三角面 <= 45,000 面；禁用实时 SSR，采用轻量化 Fresnel 玻璃 Shader + 移动端轻量 Bloom。
