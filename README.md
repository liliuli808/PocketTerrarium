# 掌中生态瓶 · Pocket Terrarium

> **把一整座会呼吸的微缩森林装进口袋。**  
> 基于 **Godot 4.3 (Forward Mobile)** 打造的 9:16 竖屏治愈系微缩粘土 3D 生态瓶建造与收集游戏。

<p align="center">
  <img src="web/assets/poster.png" alt="掌中生态瓶实机全景" width="260" />
  <img src="web/assets/scene_animals.png" alt="14种小动物自主互动" width="260" />
  <img src="web/assets/scene_night.png" alt="星空微雨夜光氛围" width="260" />
</p>

## 线上主页与全平台下载（Windows / macOS 桌面桌宠 + Android）

- **官方宣传主页（Cloudflare 全球部署）**：https://susie.one
- **v1.0.5 全平台安装包（桌面常驻透明玻璃瓶桌宠 + 成熟凝露 + 骨骼动画）**：
  - **Windows 桌面版（x64 单文件免安装 · 36 MB）**：https://susie.one/download/PocketTerrarium-v1.0.5-Windows-x64.zip
  - **macOS 桌面版（Universal M系列/Intel · 57 MB）**：https://susie.one/download/PocketTerrarium-v1.0.5-macOS-Universal.zip
  - **Android 手机版（arm64-v8a · 78.5 MB）**：https://susie.one/download/PocketTerrarium-v1.0.5.apk
  - **GitHub Releases 备用直链**：https://github.com/liliuli808/PocketTerrarium/releases/tag/v1.0.5

### 桌面常驻桌宠快捷操作
- **默认形态**：无边框透明玻璃瓶置顶停靠屏幕右下角，隐藏全屏 HUD，鼠标悬停顶部柔和淡入微控制条；失焦挂机自动降至 30 FPS 省电。
- **拖拽与菜单**：顶部拖柄 / 鼠标右键按住拖动 / `Alt + 左键` 任意位置移动窗口；右键轻点打开快捷菜单；内置 Windows 系统托盘 / macOS 菜单栏常驻图标。
- **快捷键**：`Tab` 展开/收起完整造景模式 · `C` 一键全收瓶内露珠 · `B` 切换透明玻璃瓶/阳光窗台背景 · `T` 始终置顶 · `M` 一键静音 · `Ctrl+1/2/3` 切换 S/M/L 尺寸 · `Ctrl+H` 隐藏到托盘。

## 核心亮点

- **隐藏网格自然融合**：逻辑采用六边形网格，画面常态完全隐藏网格线；1.06 倍无缝咬合草坡、同海拔连续水面桥与手工有机微偏移。
- **19 → 37 → 61 格破雾扩圈 × 竖屏三层立体世界**：
  - **地表主层 (`L0`)**：0~3 层立体海拔堆叠与动态小瀑布、三格合体奇观（精灵树屋 / 林间大湖）、湿润花朵杂交（樱粉花 / 星光玫瑰）。
  - **地下剖面层 (`L-1`)**：贴合玻璃内壁的圆弧微光洞穴，地下暗泉、地心紫水晶、树根暖洞与戴帽小鼹鼠。
  - **云端树冠层 (`L+1`)**：浮空云位，软绵细雨云、巡游热气球、浮空星石与摘星猫头鹰。
- **14 种有灵魂的自主互动小动物**：每只动物拥有独立性格步态与跨邻格漫游 AI，并会主动与周围 9 类物件及邻格小伙伴互动（橘猫烤火、蓝蝶采蜜、松鼠扒树、青蛙嬉水、小动物面对面打招呼冒爱心），轻抚与喂食均有专属庆祝动作。
- **轻肉鸽探索 + 自由沙盒双模式**：47 件全品类粘土图鉴、植物三段成长（0.45 / 0.75 / 1.00）、三卡池三选一生态礼盒抽卡与全局保底、12 种随机奇遇、异形瓶委托闯关与 6 槽阳光窗台博古架。
- **治愈轻奶油 UI v3**：全套 96 枚自绘粘土 SVG 图标，零原生系统 Emoji，晴天午后 / 黄金日落 / 星空微雨平滑昼夜过渡与无缝程序化环境音。

## 目录结构

```text
PocketTerrarium/
├── assets/          # Blender 微缩粘土 .glb 模型、96 枚粘土 SVG 图标与着色器
├── data/            # 数据驱动配置（47件图鉴、14条生态反应、3卡池、12奇遇、委托与心愿）
├── docs/            # 统一版 PRD / Tech Spec / 数值平衡 / 美术规范 / UI v3 设计系统
├── scenes/          # 主场景 main.tscn 与主控编排 main.gd
├── scripts/         # core / interaction / tools / roguelite / progression / atmosphere / persistence
├── ui/              # UI v3 全套手账风格界面组件
├── tests/           # 8 组 Godot 无头自动化验收测试（517 项断言全绿）
├── tools/           # 实机宣传片导演脚本 (record_promo_trailer.gd) 与 Blender 资产脚本
└── web/             # 宣传首页静态站点（含 720x1280 实机宣传片 web/assets/promo.mp4，支持 Cloudflare Pages）
```

## 运行与验收

### 1. 运行游戏
使用 **Godot 4.3+** 打开本项目根目录下的 `project.godot` 即可直接运行（默认 720×1280 9:16 竖屏）。

### 2. 运行全部 9 组自动化测试（562 项断言）
```bash
for t in tests/verify_m1_m4.gd tests/verify_phase1.gd tests/verify_phase2.gd tests/verify_phase3.gd tests/verify_phase4.gd tests/verify_phase5.gd tests/verify_balance_gacha.gd tests/verify_random_events.gd tests/verify_desktop_pet.gd; do
  godot4 --headless --path . --script "res://$t"
done
```

### 3. 本地预览宣传首页 / 部署至 Cloudflare Workers (Static Assets)
```bash
# 本地预览
python3 -m http.server 8788 --directory web

# 部署至 Cloudflare
npx wrangler deploy
```
