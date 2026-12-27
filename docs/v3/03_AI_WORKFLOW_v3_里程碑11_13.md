# v3.0 增量开发里程碑（承接 v2 的 Milestone 6~10）

严格遵守单步闭环原则，每完成一个里程碑运行实测通过后再推进下一个：

- **Milestone 11（61 格动态扩圈 + 双指缩放平移）**：
  - 升级 `GridManager` 支持最大 `R = 4`（61 格），根据 `unlocked_radius` 将外圈标记为迷雾锁定态；实现 `ExpansionManager` 破雾螺旋解锁动画与玻璃瓶平滑放大。
  - 升级 `JarCameraRig` 支持双指捏合缩放与限幅平移，并与工具拖拽做好手势互斥。
  - *验收标准*：测试按钮可一键将瓶子从 19 格丝滑扩到 37 格再扩到 61 格，双指缩放顺手不误触放置。

- **Milestone 12（轻肉鸽三选一补给包 + 动物愿望气泡 + 封瓶结算）**：
  - 实现 `VitalityManager`、`DraftManager` 与 `DraftPackModalUI`，读取 `data/draft_packs.json` 跑通探索模式有限手牌与升级三选一续杯循环（同时保留无限沙盒切换开关）。
  - 实现 `WishManager` 读取 `data/wishes.json`，在生物头顶生成 3D 跟随愿望气泡，满足后触发奖励飞星。
  - 实现 `RunSettlementManager` 与封瓶结算手账卡片，完成后存入窗台博古架。
  - *验收标准*：在探索模式从 14 张初始手牌出发，通过做反应、满足愿望不断抽卡扩建到 61 格，能不知不觉玩满 10~15 分钟。

- **Milestone 13（竖屏三层立体生态 + 跨层联动）**：
  - 将 `data/vertical_items.json` 合并入主物品表，扩展 `TileData` 支持 `layer ∈ {-1, 0, 1}` 与 `SaveManager` v3 兼容迁移。
  - 生成地下剖面层（`layer = -1`）与云端浮空层（`layer = 1`），接入右侧 `LayerCameraSwitcher` 三档镜头电梯。
  - 实现 `CrossLayerSystem`：地下暗泉自动润湿上方地表格、云端白云定时向下微雨滋润、星石联动树屋引来摘星猫头鹰。
  - *验收标准*：点击右侧三档图标视角丝滑切换地下/地表/云端，跨层降雨与暗泉滋润效果清晰可见且帧率流畅。
