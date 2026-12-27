---
name: "掌中生态瓶 Pocket Terrarium"
description: "奶油低饱和毛玻璃风（Cream Frosted-Glass & Handcrafted Clay）设计系统，专为 Godot 4 竖屏治愈系微缩生态瓶手游打造。"
---

## Overview

**掌中生态瓶（Pocket Terrarium）** 是一款在 Godot 4 中构建的治愈系微缩 3D 黏土生态瓶手游（9:16 竖屏，720×1280 逻辑像素）。3D 玻璃瓶内的黏土生态箱（地下 / 地表 / 云端三层六角网格）永远是视觉主角，界面则如同轻盈通透的「奶油手账贴纸」，以柔和低饱和的奶茶奶油色、蜂蜜金与苔藓绿为基调，营造温暖、宁静、手感圆润的绘本级微缩箱庭体验。

### 设计原则与 Godot 4 约束（Do's and Don'ts）
- **3D 生态瓶留白优先**：屏幕中央约 45% 区域保持通透无遮挡，不在 3D 区域上方绘制任何网格线或硬边框。
- **Godot 4 `StyleBoxFlat` 可复现性**：所有面板均采用半透明奶油底色（`#FCF7EE` 85%–92% 不透明度）+ 1–2px 暖色内高光描边 + 柔和暖棕投影（`rgba(123, 91, 62, 0.18)`）。**严禁使用 `backdrop-blur` 重度模糊滤镜、复杂 SVG 路径图标集、CSS 遮罩、纯黑 `#000000`、霓虹高饱和色及尖锐直角。**
- **全简体中文文案**：所有界面文本、按钮、提示与标签均使用亲切治愈的简体中文。

---

## Colors

以低饱和暖奶茶奶油色为基底，搭配温润的蜂蜜金、苔藓绿与露珠金作为功能与情绪点缀，确保深暖棕文字在奶油面板上具备清晰的高对比度可读性。

- **奶油底色（Cream & Cream Bright）**：`#FCF7EE` / `#FFF8EB`，用于悬浮毛玻璃卡片、底部手牌托盘与弹窗主体。
- **暖棕墨色（Ink & Muted）**：`#5C4330` 用于主标题与正文，`#A98660` 用于次要说明与线索提示。
- **蜂蜜金与露珠金（Honey & Dew Gold）**：`#E0A546` / `#F2C14E`，用于选中光环、主按钮、生态等级与露珠货币。
- **生态自然色（Leaf & Water & Night Indigo）**：苔藓绿 `#7FA96B` 用于数量徽章与生机进度；溪水蓝 `#7FB7C9` 用于湿度与水系提示；夜幕靛 `#3D4A6B` 用于昼夜切换与星夜氛围。

```yaml
colors:
  cream: "#FCF7EE"
  cream-bright: "#FFF8EB"
  ink: "#5C4330"
  muted: "#A98660"
  honey-accent: "#E0A546"
  highlight: "#F6EAD6"
  leaf: "#7FA96B"
  water: "#7FB7C9"
  night-indigo: "#3D4A6B"
  dew-gold: "#F2C14E"
  shadow-warm: "#7B5B3E"
  light:
    primary: "#9E6B18"
    on-primary: "#FFFDF8"
    primary-container: "#F6EAD6"
    on-primary-container: "#5C4330"
    secondary: "#5B8049"
    on-secondary: "#FFFEFC"
    secondary-container: "#E3EFDA"
    on-secondary-container: "#375229"
    tertiary: "#487E90"
    on-tertiary: "#FFFFFE"
    tertiary-container: "#DFEEF3"
    on-tertiary-container: "#2B515E"
    background: "#F5EDE0"
    on-background: "#5C4330"
    surface: "#FCF7EE"
    surface-container-lowest: "#FFF8EB"
    surface-container-low: "#F9F1E4"
    surface-container: "#F6EAD6"
    surface-container-high: "#EFE0C7"
    surface-container-highest: "#E7D5B8"
    on-surface: "#5C4330"
    on-surface-variant: "#7D5F47"
    outline: "#A98660"
    outline-variant: "#E6D5BE"
    error: "#B84A39"
    on-error: "#FFF8EB"
    error-container: "#FBE5E1"
    on-error-container: "#7A281B"
```

---

## Typography

选用圆润亲和、易于在 Godot 4 中打包嵌入的 **Noto Sans SC** 作为全端唯一字体家族，通过字号与字重建立清晰温和的阅读层级：Display 28–32px、Title 22–24px、Body 16–18px、Caption 12–14px。所有数字与货币计数启用等宽数字对齐（`tabular-nums`）。图标采用圆润饱满的绘本风 Emoji 象形符号（`🚿 ✂️ 🥢 ⛏️ ☁️ 🌲 💎 🏮 🐟`）或极简粗线条图标，置于柔和圆形按钮内。

```yaml
typography:
  display-lg:
    fontFamily: "Noto Sans SC"
    fontSize: 32px
    fontWeight: 700
    lineHeight: 38px
    letterSpacing: 0px
  display-lg-mobile:
    fontFamily: "Noto Sans SC"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: 0px
  headline-lg:
    fontFamily: "Noto Sans SC"
    fontSize: 24px
    fontWeight: 700
    lineHeight: 30px
    letterSpacing: 0px
  headline-lg-mobile:
    fontFamily: "Noto Sans SC"
    fontSize: 22px
    fontWeight: 700
    lineHeight: 28px
    letterSpacing: 0px
  title-md:
    fontFamily: "Noto Sans SC"
    fontSize: 18px
    fontWeight: 700
    lineHeight: 24px
    letterSpacing: 0px
  body-md:
    fontFamily: "Noto Sans SC"
    fontSize: 16px
    fontWeight: 500
    lineHeight: 24px
    letterSpacing: 0px
  label-lg:
    fontFamily: "Noto Sans SC"
    fontSize: 15px
    fontWeight: 700
    lineHeight: 20px
    letterSpacing: 0px
  label-md:
    fontFamily: "Noto Sans SC"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0px
  caption-sm:
    fontFamily: "Noto Sans SC"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0px
```

---

## Layout & Spacing

针对 9:16 竖屏手机端（720×1280 逻辑像素映射至 390px 视口）采用**边缘环绕式悬浮布局（Edge-Anchored Floating Layout）**：
- **HUD 留白**：顶部状态栏、左右边缘垂直工具/层级列、底部手牌托盘各自紧贴安全区边缘，严格保留屏幕中央 45% 以上空间给 3D 生态瓶。
- **弹窗容器**：模态弹窗居中悬浮，两侧保留至少 20px 呼吸边距，让背景中的 3D 生态瓶依然隐约可见。
- **间距比例**：基于 4px 步进，组件内部紧凑间距使用 `4px` / `8px` / `12px`，卡片与区块间距使用 `16px` / `24px`。

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 12px
  gutter-lg: 16px
  gutter-xl: 24px
  section: 32px
  page-margin: 16px
```

---

## Elevation & Depth

采用轻盈的**奶油层叠深度（Layered Cream Depth）**，无需重度高斯模糊即可在 Godot 4 `StyleBoxFlat` 中精准实现：
- **半透明奶油玻璃面**：背景使用 `surface`（`#FCF7EE`）88%–92% 不透明度，弹窗遮罩使用柔和暖棕低透明遮罩，绝不死黑压暗。
- **暖色内高光描边**：面板外框统一使用 1.5px–2px 的 `cream-bright`（`#FFF8EB`）或 `outline-variant`（`#E6D5BE`）边框，模拟玻璃边缘的温润反光。
- **柔和暖棕投影**：所有悬浮胶囊、按钮与卡片均使用扩散柔和的暖棕阴影（`rgba(123, 91, 62, 0.18)`），轻盈浮于 3D 世界之上。

---

## Shapes

全系统贯彻**胖墩墩圆角哲学（Chunky Tactile Corners）**，拒绝尖锐边缘，传递黏土手作的柔和手感：
- **主面板与模态弹窗**：24px–34px 大圆角（`rounded-lg` 至 `rounded-2xl`），局部可配合轻微有机的不对称圆角变化增添手账趣味。
- **主按钮与状态胶囊**：全圆角胶囊形（`rounded-full`）。
- **工具与功能按钮**：正圆按钮（`rounded-full`），选中态外圈叠加蜂蜜金柔和光环。
- **手牌与图鉴卡片**：20px–24px 圆角（`rounded-md` / `rounded-lg`），嵌套内元素遵循圆角递减规律。

```yaml
rounded:
  sm: 12px
  DEFAULT: 16px
  md: 20px
  lg: 24px
  xl: 28px
  2xl: 34px
  full: 9999px
```

---

## Motion & Micro-interaction

动效遵循「轻弹、温润、不喧宾夺主」的治愈手感：按钮按下时有轻微的弹性缩放反馈，面板弹出时如微风轻托般柔和减速进入，3D 生态瓶内的心愿气泡带有轻柔的呼吸感。

```yaml
motion:
  state-change:
    duration: 120ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 240ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0.8, 0.2, 1)
  surface-exit:
    duration: 160ms
    delay: 0ms
    timingFunction: cubic-bezier(0.4, 0, 1, 1)
```

---

## Voice & Content Strategy

- **语气温柔治愈**：使用亲切、富有想象力的绘本口吻（例如「线索：让『微光萤火』与同伴相邻并保持湿润」「将清空当前瓶内所有物件与地形高度，已解锁的生态图鉴会完整保留。」）。
- **动宾短语明确结果**：主操作按钮直白表达结果，如「交付装盒」「接下委托」「开启新一瓶探索」「留在本瓶观赏」「确认重置」。
- **数字格式统一**：露珠货币统一为 `◆ 128 露珠`，等级统一为 `Lv.3`，收集进度统一为 `8 / 14`。

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Badge** → `@components/badge.html` — `badge-numeric`, `badge-dot`
- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Modal** → `@components/modal.html` — `modal-standard`, `modal-alert`, `modal-drawer`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`

---

## v2 组件规范（StyleBoxFlat 颜值升级）

在保留原有奶油低饱和毛玻璃色板与圆角体系的基础上，v2 新增以下高收藏感、手账绘本风组件规范，所有样式均可在 Godot 4 `Control` + `StyleBoxFlat` 中通过纯色/线性渐变、圆角、描边与柔和投影复现（无 `backdrop-blur`、无外部图片、无复杂遮罩）：

### 1. BannerTabs 卡池标签
- **结构**：横向 3 等分圆角卡片（`rounded-md` / `20px`），内含 Emoji 主图标、卡池名称、副标题及可选右上角丝带角标。
- **默认态**：奶油底色 `#FCF7EE`（92% 不透明度），`1.5px` 描边 `#E6D5BE`，柔和暖棕投影 `0 4px 12px rgba(123, 91, 62, 0.10)`。
- **选中态**：线性渐变奶油暖金底 `#FFF8EB → #F6EAD6`，`2.5px` 蜂蜜金描边 `#E0A546`，外发光投影 `0 6px 18px rgba(224, 165, 70, 0.28)`，顶部叠加小丝带标记。

### 2. RarityCard 稀有度礼盒卡
四档稀有度通过底色渐变、描边宽度与外发光投影区分，Godot 4 中对应 4 套 `StyleBoxFlat` 资源：
- **N（普通）**：底色渐变 `#FAFBF7 → #EEF3E8`，描边 `2px` 苔藓浅绿 `#9DB38A`，柔和阴影 `0 6px 14px rgba(123, 91, 62, 0.12)`。
- **R（稀有）**：底色渐变 `#F6FAFD → #E3F0FA`，描边 `2.5px` 溪水蓝 `#5E9FD4`，柔和蓝光 `0 6px 18px rgba(94, 159, 212, 0.24)`。
- **SR（史诗）**：底色渐变 `#FAF6FD → #EFE5FA`，描边 `3px` 柔紫 `#B388EB`，紫色柔光 `0 8px 22px rgba(179, 136, 235, 0.30)`，顶部可配浅紫小丝带。
- **SSR（传说）**：底色渐变 `#FFFDF6 → #FBECC8`，描边 `4px` 蜂蜜金 `#E8A93A`，暖金外发光 `0 10px 28px rgba(232, 169, 58, 0.42)`，搭配顶部「传说」小丝带与四角星点装饰。

### 3. PityMeter 保底计数器胶囊
- **结构**：圆角胶囊小卡（`rounded-md` / `20px`），奶油底 `#FFF8EB`，`1.5px` `#E6D5BE` 描边。
- **内容**：左侧文字说明（如 `SR 保底 · 还差 5 抽` / `SSR 保底 · 还差 15 抽`），下方或右侧排列紧凑圆点进度条（已累计为实心柔紫/蜂蜜金圆点，剩余为空心浅米色圆点）。

### 4. GiftCardBack 礼盒卡背
- **结构**：竖向圆角礼盒卡（`rounded-lg` / `24px`），奶油线性渐变底 `#FFF8EB → #F6EAD6`，`2px` `#FFF8EB` 内高光描边。
- **装饰**：十字丝带与顶部蝴蝶结（纯 CSS/内联简单 SVG 几何路径），中央微浮雕星点徽章，柔和投影 `0 8px 20px rgba(123, 91, 62, 0.16)`，多卡并排时可微倾 `±2deg` 营造手账散落感。

### 5. ResultRow 收获行
- **结构**：横向圆角列表行（`rounded-md` / `20px`），左侧嵌入 `4px` 稀有度色条与稀有度小徽章，中间为 Emoji 图标与道具名称，右侧为状态胶囊（「NEW」「★2 升星」「祝福 Lv.2」「满星转化 +80💧」）。
- **底色**：按稀有度叠加 10%–14% 浅色底，保证暖棕文字 `#5C4330` 清晰可读。

### 6. SegmentedProgress 概率条
- **结构**：全圆角胶囊分段条（`rounded-full`，高度 `8px–10px`），内部按百分比无缝拼接四色段落：N `#9DB38A`（48%）、R `#5E9FD4`（32%）、SR `#B388EB`（15%）、SSR `#E8A93A`（5%），下方附对应小圆点与百分比图例。

