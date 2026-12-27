# 《掌中生态瓶》技术规格与架构文档 (Tech Spec)

## 1. 引擎选型（二选一，开工前确认）
- **方案 A（AI协作首选）**：Godot 4.3+ (GDScript)，Mobile/Compatibility 渲染器，原生读取 `.glb` 模型与纯文本 `.tscn` 场景。
- **方案 B（生态首选）**：Unity 6 LTS (C#)，URP 3D Mobile 管线。

## 2. 目录与模块划分（数据层 / 逻辑层 / 表现层解耦）
```text
ProjectRoot/
├── docs/                       # 策划、技术、美术与里程碑文档
├── data/
│   ├── items.json              # 物件静态配置表
│   └── reactions.json          # 生态联动配方表
├── assets/                     # 模型(.glb)、音效、材质、UI图标
├── scripts/
│   ├── core/
│   │   ├── HexMath             # 轴向坐标(q,r)与3D坐标互转(外接圆半径=1.0)、6邻居查询
│   │   ├── GridManager         # 管理19格状态：每格存储 { item_id: string, overlays: string[] }
│   │   └── ReactionEngine      # 监听放置 -> 查表匹配 -> 队列化延迟(0.3s)执行，MAX_CASCADE_DEPTH = 3 防死循环
│   ├── interaction/
│   │   ├── JarCameraRig        # 单指水平拖动360°旋转 + 阻尼惯性 + 限幅俯仰角
│   │   ├── RaycastSelector     # 射线检测点击格子与柔和选中高亮环
│   │   └── ShakeDetector       # 加速度计检测摇一摇(带2.0秒冷却防误触)
│   ├── atmosphere/
│   │   ├── AtmosphereManager   # 晴天/日落/雨夜平滑插值过渡(光照、天空色、夜晚自发光、环境白噪音)
│   │   └── FeedbackManager     # 统一封装 Q 弹动画(Tween)、音效播放、移动端短震动(Haptics)
│   └── persistence/
│       └── SaveManager         # 本地 JSON 读写：保存19格布局与已解锁图鉴 ID 集合
└── ui/
    ├── BottomDockUI            # 底部可横向滑动的元素托盘（仅展示 placeable=true 的元素）
    ├── CodexPopupUI            # 生态图鉴弹窗与新发现轻提示条
    └── TopBarUI                # 昼夜切换、重置瓶子、图鉴入口、纯净拍照模式按钮
```

## 3. 移动端性能与光影规范
- 帧率锁定 60 FPS；整瓶总三角面数 <= 30,000 面；单物件 <= 1,500 面。
- 光影方案：1 盏柔和暖色平行主光 + 环境渐变光 + 轻度移动端 Bloom（仅高亮发光体）；禁止使用高耗能实时 SSR。
- 玻璃瓶外壳使用轻量级 Fresnel 边缘反光半透明 Shader。
