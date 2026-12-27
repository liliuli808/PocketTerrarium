# AI 协作分阶段开发里程碑 (Milestones)

严格遵守单步闭环原则：每次仅实现一个 Milestone，在编辑器运行验证无报错后再进入下一阶段。

- **Milestone 1（底座与交互）**：创建目录与空框架；实现 `HexMath` + `GridManager` 动态生成 19 个圆形排列的六边形灰模格子；实现 `JarCameraRig` 单指/鼠标拖动 360° 丝滑旋转；实现 `RaycastSelector` 点击格子高亮并打印坐标 `(q, r)`。
- **Milestone 2（放置与手感）**：读取 `data/items.json` 生成底部托盘 UI；点击格子生成带 `color_hex` 配色的占位几何体，并附带 Q 弹缩放动画、清空/替换逻辑。
- **Milestone 3（生态反应与存档）**：实现 `ReactionEngine` 读取 `data/reactions.json`，支持 `transform` 与 `add_overlay` 两类反应（0.3s 延迟连锁、最多3层）；实现图鉴解锁轻提示与 `SaveManager` 本地自动存档/读档。
- **Milestone 4（氛围光影与手机特性）**：加入玻璃瓶 Fresnel 半透明外壳与木底座；实现 `AtmosphereManager` 晴天/日落/雨夜平滑切换与夜晚自发光 + Bloom；实现 `ShakeDetector` 摇一摇粒子爆发、白噪音与拍照隐藏 UI 模式。
- **Milestone 5（美术替换与真机打包）**：替换为正式 `.glb` 微缩粘土模型，微调手机震动与音效，导出 Android/iOS 真机包进行手感打磨。
