# 掌中生态瓶 · v3「暖奶油亚麻毛玻璃 + 软陶手绘 SVG」设计规范

> 由 Stitch Canvas 项目 `4700389680025220019`（会话 `9127906417772358852`，v3 重构回合）产出，
> 14 个 v3 界面 HTML 位于 `screens/v3/`。v1 / v2 文件全部保留不动。
> Godot 实现对应：`ui/ui_theme.gd` 的「v3 暖奶油亚麻毛玻璃 Design Tokens」章节。

## 1. Design Tokens（全局）

| Token | 值 | 用途 |
|---|---|---|
| `V3_PANEL` | `rgba(252, 245, 232, 0.74)` | 面板 / 胶囊 / 托盘背景（暖奶油亚麻毛玻璃；Godot 用 rgba 半透明近似 backdrop-blur） |
| `V3_PANEL_STRONG` | `rgba(252, 245, 232, 0.92)` | 需要更强可读性的下拉面板 / 浮层 |
| `V3_BORDER` | `rgba(255, 250, 240, 0.85)` | 1.5~2px 奶油高光描边 + 顶部内白光 |
| `V3_SHADOW` | `rgba(98, 70, 44, 0.14)` | `0 6px 18px` 暖棕柔阴影（StyleBoxFlat shadow_size 14 / offset (0, 6)） |
| `V3_INK` | `#5B4231` | 主文字（暖核桃棕，严禁纯黑） |
| `V3_INK_SOFT` | `#917863` | 次级文字 |
| `CLAY_MOSS` / `CLAY_MOSS_L` | `#8CB37D` / `#BFD9A8` | 苔藓绿：活力进度条、选中光环、物品数量小圆点 |
| `CLAY_HONEY` / `CLAY_HONEY_L` | `#EBB356` / `#F5D9A0` | 蜜糖黄：Lv 徽章、选中工具光晕、生态礼盒 CTA、零食数量小圆点 |
| `CLAY_TERRA` / `CLAY_TERRA_L` | `#DF8E78` / `#F4C3B3` | 陶土粉：提醒红点、重置确认、对危险色 |
| `CLAY_BLUE` / `CLAY_BLUE_L` | `#86BBD8` / `#BBDCEA` | 柔雾蓝：水 / 云端 / 拍照 |
| `CLAY_LILAC` / `CLAY_LILAC_L` | `#B89FD4` / `#D6C6EA` | 浅丁香紫：地下 / 夜间 / 稀有主题 |
| `CLAY_STROKE` | `#5B4231` | 全部粘土 SVG 图标的统一描边色 |

- 严禁纯白 `#FFFFFF` 硬底与纯黑 `#000000` 文字；面板底色最亮使用 `#FFF6E6 / #FFF8EB`。
- 数字使用等宽防抖动（tabular-nums）样式；字体优先圆润无衬线 / 圆体（Noto Sans SC / PingFang SC，粗体 700）。

## 2. 粘土 SVG 图标规范（零原生系统 Emoji）

- 所有 UI 禁止出现系统 Emoji；图标统一为 `assets/icons/clay/*.svg`（128×128，viewBox 0 0 64 64）。
- 描边：`#5B4231`，`stroke-width` 2.5~3，`stroke-linecap="round"`，`stroke-linejoin="round"`。
- 填充只用低饱和暖色板（见上表）与暖奶油 `#FFF3DC`、木色 `#C9A27E / #A98660`；严禁高饱和荧光色。
- 命名：
  - HUD / 控件：`clay_tool_water / scissors / tweezers / shovel`、`clay_layer_sky / surface / under`、`clay_weather_sun / moon`、`clay_camera`、`clay_menu`、`clay_codex`、`clay_order`、`clay_dew`、`clay_gift`、`clay_shelf`、`clay_seal`、`clay_reset`、`clay_expand`、`clay_lock`、`clay_close`、`clay_check`、`clay_star`、`clay_sparkle`、`clay_heart`、`clay_leaf`、`clay_ticket`、`clay_ribbon`、`clay_bowl`、`clay_clock`、`clay_paw`、`clay_scroll`、`clay_flag`、`clay_bell`、`clay_stamp`
  - 瓶型：`clay_bottle_lightbulb / potion / teacup / jar`
  - 卡池主题：`clay_theme_forest / botany / pet`
  - 分类徽记：`clay_cat_terrain / plant / building / animal / consumable / blessing`
  - 物品（47 件）：`clay_item_<item_id>`（与 `data/catalog_items.json` 的 id 一一对应）

## 3. 组件规范

### TopVitalityCapsule（顶部活力胶囊）
修长暖奶油胶囊（高 50，圆角 25）：左端琥珀色 `Lv.N` 徽章（`CLAY_HONEY` 底 + `V3_INK` 字），右侧细长苔藓绿进度条（高 11）。**不显示“生态活力”四字**，悬停 / 点击时才展示数值详情与提示。升级时星芒图标 Q 弹。

### DewCapsule（露珠胶囊）
暖奶油胶囊：粘土水滴 SVG（26px）+ 暖棕数字（18 粗体），数值变化时 Q 弹放大 1.12 倍。

### GlassCircleButton（半透明小圆钮）
直径 42~46，`V3_PANEL` 底 + `V3_BORDER` 描边 + 暖棕柔阴影，仅显示 24~26px 粘土图标。顶部最右仅 3 枚：昼夜切换、拍照模式、更多菜单。图鉴 / 委托为 2 枚无文字小圆钮，位于活力条正下方，右上角带陶土红小圆点（直径 9）。

### MoreMenuPanel（更多菜单下拉面板）
点击更多菜单后从右上角淡入 + 上移 8px 展开的半透明奶油面板（`V3_PANEL_STRONG`，圆角 26）：
博古架、封瓶珍藏（探索模式）、扩圈（沙盒模式）、重置瓶子（沙盒模式，柔和对危险色 `#B84A39`），底部为「探索模式 | 自由沙盒」分段切换。点击面板外任意处收起。

### VerticalToolRail（左侧极细工具胶囊条）
宽 56 的半透明奶油竖向胶囊（圆角 28），内含 4 枚 48×50 工具按钮，仅显示粘土图标（30px）。选中工具：底亮起蜂蜜琥珀光晕（`CLAY_HONEY` 45% 底 + 2px 描边 + 暖金柔光），并在胶囊右侧短暂浮现 1.5 秒的小巧名称气泡（小喷壶 / 小剪刀 / 小镊子 / 小铲子）后自动淡出。

### LayerRail（右侧极简三层玻璃滑轨）
宽 56 的竖向玻璃胶囊，自上而下排布 云端 / 地表 / 地下 三枚 48×48 图标按钮，中间用 2px 淡棕虚线（两段短划）串联。当前层：苔藓绿 42% 底 + 2px 描边 + 柔光环；未解锁层：整体 55% 透明度 + 右上角粘土小锁角标。

### FloatingTray（底部悬浮奶油木托盘）
悬浮圆角托盘（左右安全边距 14、底边距 16、圆角 30、`rgba(252,245,232,0.86)` 底 + 奶油描边 + 暖棕柔阴影），顶部有 3 段淡蜜糖色木纹短条。手牌区右侧叠加 26px 线性渐隐遮罩（`RightFadeMask`），杜绝卡片文字被硬切截断。
- 卡片 80×102：58px 粘土物品图标 + 13px 暖棕短标签 + 右上角 22px 数量小圆点（物品=苔藓绿底白字，零食=蜜糖黄底棕字）。
- 选中态：卡片上浮 4px（y 4→0），底 `#FFF3D6` + 2px 蜜糖描边 + 柔光阴影。
- 右端保留投喂零食槽（小鱼干 / 甜浆果，选中镊子时同样上浮发光）。

### GachaCTA（生态礼盒悬浮按钮）
悬浮于托盘右上方（136×48，圆角 24）：`#F6D488` 底 + 奶油高光描边 + 暖金柔光，内为粘土礼盒图标（26px）+「生态礼盒」15 粗体；有免费次数时右上角带暖橘色 `#E98A55` 角标（26px 圆点），并伴随 1.8s 周期的轻微呼吸缩放（1.0 ↔ 1.045）。

### FloatingExpandCapsule（扩圈微光胶囊）
沙盒模式专属，悬浮于瓶底右侧 / 托盘上方（128×38，圆角 19）：`rgba(252,245,232,0.78)` 底 + 55% 苔藓绿描边 + 柔光，内为粘土扩圈图标（20px）+ 文本（如「扩圈 19→37」）。

## 4. 微动效规范

| 动效 | 参数 |
|---|---|
| 按钮 Q 弹按压 | 按下 `scale → 0.92`（0.07s QUAD OUT），松开回弹 `→ 1.0`（0.22s BACK OUT） |
| 面板弹出 | 淡入 alpha 0→1 + 上移 8px→0（0.2s） |
| 面板收起 | 淡出 alpha 1→0 + 上移 6px（0.14s）后隐藏 |
| 工具名气泡 | 淡入 0.12s → 停留 1.5s → 淡出 0.3s |
| 卡片选中 | position.y 4→0（0.14s BACK OUT） |
| 礼盒 CTA 呼吸 | scale 1.0 ↔ 1.045，0.9s 正弦往返循环 |
| 露珠数值变化 | 胶囊 1.12 倍 Q 弹（0.11s + 0.18s BACK OUT） |

Godot 对应实现：`UITheme.v3_style / v3_panel / v3_circle / clay_icon / clay_item_icon / add_press_bounce / v3_pop_in / v3_fade_out`。
