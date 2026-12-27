Redesign the full UI for "Pocket Terrarium" (掌中生态瓶), a cozy healing mobile game built in Godot 4 (portrait 9:16, 720x1280 logical pixels). All UI copy must stay in Simplified Chinese.

CONTEXT: The player builds a miniature 3D clay-diorama terrarium inside a glass bottle on a hex grid (3 stacked layers: 地下 / 地表 / 云端), places cute items from a hand of cards, triggers ecosystem reactions, unlocks a codex, fulfills orders, picks upgrade packs (draft), seals the bottle to earn dew currency, and displays sealed bottles on a windowsill shelf. The 3D world is the hero — the UI must feel light, airy and secondary, never boxy or cramped.

CURRENT PAIN POINT: Existing UI is utilitarian, crowded, inconsistent, and ugly. It uses many small buttons scattered on screen with flat grey panels. We want a complete, cohesive, beautiful redesign.

VISUAL DIRECTION — "奶油低饱和毛玻璃风" (cream, low-saturation frosted-glass, handcrafted clay):
- Warm milk-tea / cream palette, soft low saturation, honey and moss accents. Cozy storybook / miniature diorama feeling, like a gentle cozy game (think Animal Crossing meets a glass terrarium).
- Materiality: frosted cream glass panels (semi-transparent #FCF7EE around 85–92% opacity, 1–2px warm inner highlight border, soft warm drop shadow), chunky rounded corners (24–34px), pill-shaped primary buttons, subtle organic asymmetry where tasteful.
- No harsh pure black, no neon, no sharp corners, no visible grid lines over the 3D area. Keep the center ~45% of the screen open so the 3D bottle shows through.
- Typography: rounded friendly CJK font (Noto Sans SC or rounded Chinese font), clear hierarchy: Display 28–32, Title 22–24, Body 16–18, Caption 12–14. High contrast dark warm-brown text #5C4330 on cream, cream text on colored buttons.
- Tokens to establish in DESIGN.md: surfaces cream #FCF7EE / #FFF8EB, ink #5C4330, muted #A98660, honey accent #E0A546, highlight #F6EAD6, leaf #7FA96B, water #7FB7C9, night indigo #3D4A6B, dew gold #F2C14E, soft shadow rgba(123,91,62,0.18).
- Icons: chunky, friendly, soft-filled pictograms or emoji-style (🚿 ✂️ 🥢 ⛏️ ☁️ 🌲 💎 🏮 🐟), consistent stroke weight, inside soft circular buttons.

IMPLEMENTATION CONSTRAINT: Everything must be reproducible in Godot 4 Control nodes using StyleBoxFlat — solid/gradient fills, rounded corners, flat borders, simple drop shadows, and plain text/Labels. Avoid blur-heavy glass effects, complex SVG icon sets, CSS masks, or fonts that are hard to bundle. Semi-transparent fills + light borders are enough to convey frosted glass.

SCREENS TO DESIGN (consistent design system, each a separate 9:16 mobile screen):

1. Main gameplay HUD (over the 3D terrarium):
   - Top-left/top: eco vitality progress bar with "Lv.3" badge and star, and a dew counter pill "◆ 128 露珠" on the right. Under/next to it a compact top action row of 4 round icon buttons: 图鉴 (codex), 委托 (orders), 昼夜天气 (day/night weather), 拍照 (photo). Secondary tiny pills for 博古架 (shelf), 封瓶珍藏 (seal), 扩圈 19→37, and a small 重置 (reset) icon.
   - Left edge: vertical stack of 4 round tool buttons: 🚿 喷壶, ✂️ 剪刀, 🥢 镊子, ⛏️ 铲子 — one selected state with honey ring/glow.
   - Right edge: vertical stack of 3 round layer-view buttons: ☁️ 云端, 🌲 地表, 💎 地下 — active layer highlighted.
   - Bottom: frosted cream tray (rounded top corners or floating rounded tray) with horizontal scrolling item cards showing item thumbnail, name, and a green count badge; right end has a dedicated feeding slot "🐟 小鱼干" with count. Tray must feel light and allow seeing the bottle above.
   - Design a clean, uncluttered composition: group controls logically instead of scattering floating buttons.

2. Codex modal "生态瓶图鉴": frosted cream sheet/card with title, progress "已收集生态组合：8 / 14", grid of discovered combo cards (icon + name + "演变为/伴生出/跨层感应" tag), locked cards show hint text ("线索：让「X」与同伴相邻并保持湿润"). Close button. Also design a small top toast banner: "✦ 新生态发现 · 微光萤火 (8/14)".

3. Order checklist "✦ 森林委托信箱": list of special-shape bottles (复古旧灯泡 13格, 双室药水瓶 11格, 午后玻璃茶杯 15格), a selected order detail card with objective checklist items (✓ 已完成 / 尚未达成), reward "报酬：+40 露珠 + 解锁【xxx】", primary button 接下委托 or 交付装盒, 关闭/退出.

4. Draft pack modal "✦ 生态升级 · 灵感补给": three vertical pick-cards (基础补给 / 精选补给 / 稀有主题) with contents preview, rarity tag, one primary CTA "请挑选 1 份补给包加入手牌".

5. Shelf home "✦ 阳光窗台博古架": warm sunlit windowsill atmosphere with 6 display slots; empty slots show "窗台展位 #2 封瓶即可珍藏"; filled slots show mini bottle + "珍藏瓶 #3" + Lv info; header shows "Lv.X · 活力 128" and dew balance; a 森林小铺 shop section with item price pills "◆ 80 露珠" and buy buttons; CTA 进入编辑 / 返回瓶中.

6. Bottle seal summary "✦ 封瓶珍藏 · 生态手账 ✦": elegant certificate-like card (little stamp/badge, ribbon), stat rows: 最终生态等级, 生态活力总值, 奇观与图鉴, 本局结算露珠 "+120 露珠", celebration line "已永久珍藏至阳光窗台博古架 · 第 1 号展位", buttons 开启新一瓶探索 (primary) / 留在本瓶观赏.

7. Reset confirm modal "重置当前生态瓶？": short reassuring text "将清空当前瓶内所有物件与地形高度，已解锁的生态图鉴会完整保留。", secondary 再想想 and danger-soft 确认重置.

8. Small in-world wish bubble "心愿气泡" (e.g. "好想旁边有一盏灯笼 🏮" with a tiny reward tag) — rounded cream speech bubble with warm brown border and tail.

Deliverable: First create DESIGN.md capturing the design system (materiality, color tokens, typography, spacing/radii, component specs, motion feel), then generate all 8 screens following it, with consistent components, spacing and typography across screens. Keep every screen 9:16 mobile (720x1280).
