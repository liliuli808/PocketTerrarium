#!/usr/bin/env python3
"""
Pocket Terrarium — Handcrafted Storybook Vector UI Icon Generator
Generates 17 crisp, warm, cream-and-clay storybook SVG icons (128x128, viewBox 0 0 64 64)
in assets/icons/vector/ plus the redesigned app icon at icon.svg.

Godot 4.3 ThorVG safe: uses only clean paths, shapes, linearGradient, radialGradient,
and rounded warm-brown ink strokes (#5C4330). Zero SVG filters/masks.
"""

import os
import xml.etree.ElementTree as ET

ROOT = "/home/jichi/PocketTerrarium"
OUT_DIR = os.path.join(ROOT, "assets", "icons", "vector")
os.makedirs(OUT_DIR, exist_ok=True)

INK = "#5C4330"


def wrap_svg(body: str, defs: str = "", size: int = 128, viewbox: str = "0 0 64 64") -> str:
    defs_block = f"  <defs>\n{defs}\n  </defs>\n" if defs.strip() else ""
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" '
        f'viewBox="{viewbox}" fill="none">\n'
        f"{defs_block}"
        f"{body}\n"
        f"</svg>\n"
    )


ICONS: dict[str, str] = {}

# 1. 图鉴手账本 (ui_icon_book) — 翻开的暖棕精装植物手账，左侧贴小绿叶，右侧金丝书签
ICONS["ui_icon_book.svg"] = wrap_svg(
    defs="""    <linearGradient id="bk_cov" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#D49562"/>
      <stop offset="100%" stop-color="#A66B3F"/>
    </linearGradient>
    <linearGradient id="bk_pgL" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#FFFDF7"/>
      <stop offset="100%" stop-color="#F4E6CE"/>
    </linearGradient>
    <linearGradient id="bk_pgR" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#FFF9EC"/>
      <stop offset="100%" stop-color="#EEDBC0"/>
    </linearGradient>
    <linearGradient id="bk_leaf" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#A3C994"/>
      <stop offset="100%" stop-color="#6A9658"/>
    </linearGradient>""",
    body=f"""  <ellipse cx="32" cy="54" rx="22" ry="4.2" fill="#8C6B4E" fill-opacity="0.16"/>
  <!-- Outer hardcover -->
  <path d="M9 19 C9 16.5 11 15 13.5 15 L29 15 C31 15 32 16 32 17.5 C32 16 33 15 35 15 L50.5 15 C53 15 55 16.5 55 19 L55 47 C55 49.5 53 51 50.5 51 L35 51 C33.2 51 32 51.8 32 52.8 C32 51.8 30.8 51 29 51 L13.5 51 C11 51 9 49.5 9 47 Z"
        fill="url(#bk_cov)" stroke="{INK}" stroke-width="2.5" stroke-linejoin="round"/>
  <!-- Left page -->
  <path d="M13 17.5 C19 16.5 26.5 17 32 20 L32 47.5 C26.5 45 19 44.5 13 45.8 Z"
        fill="url(#bk_pgL)" stroke="{INK}" stroke-width="2.3" stroke-linejoin="round"/>
  <!-- Right page -->
  <path d="M51 17.5 C45 16.5 37.5 17 32 20 L32 47.5 C37.5 45 45 44.5 51 45.8 Z"
        fill="url(#bk_pgR)" stroke="{INK}" stroke-width="2.3" stroke-linejoin="round"/>
  <!-- Ribbon bookmark -->
  <path d="M40 16.5 L40 31 L43 28.5 L46 31 L46 16.8 Z"
        fill="#F2C14E" stroke="{INK}" stroke-width="2" stroke-linejoin="round"/>
  <!-- Botanical leaf illustration on left page -->
  <path d="M18.5 36.5 C17.5 29.5 22 24.5 27.5 25 C28 31 24 36.5 18.5 36.5 Z"
        fill="url(#bk_leaf)" stroke="{INK}" stroke-width="1.9" stroke-linejoin="round"/>
  <path d="M18.5 36.5 L25 28" stroke="{INK}" stroke-width="1.6" stroke-linecap="round"/>
  <!-- Journal lines on right page -->
  <path d="M36.5 35.5 L46.5 35.5 M36.5 40.5 L44.5 40.5"
        stroke="#B89572" stroke-width="2.1" stroke-linecap="round"/>""",
)

# 2. 委托夹板 (ui_icon_order) — 圆润木质小夹板 + 奶油信纸 + 蜂蜜金夹子 + 苔藓绿勾选
ICONS["ui_icon_order.svg"] = wrap_svg(
    defs="""    <linearGradient id="od_wood" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#D7A774"/>
      <stop offset="100%" stop-color="#AE7847"/>
    </linearGradient>
    <linearGradient id="od_paper" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FFFDF8"/>
      <stop offset="100%" stop-color="#F5E9D4"/>
    </linearGradient>
    <linearGradient id="od_clip" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FAD36B"/>
      <stop offset="100%" stop-color="#DC9D37"/>
    </linearGradient>""",
    body=f"""  <ellipse cx="32" cy="56" rx="18" ry="3.8" fill="#8C6B4E" fill-opacity="0.16"/>
  <!-- Wood clipboard -->
  <rect x="13" y="12" width="38" height="42" rx="7" fill="url(#od_wood)" stroke="{INK}" stroke-width="2.5"/>
  <!-- Cream checklist sheet -->
  <rect x="17.5" y="16.5" width="29" height="33" rx="3.5" fill="url(#od_paper)" stroke="{INK}" stroke-width="2"/>
  <!-- Top honey clip -->
  <path d="M24 12 C24 9.5 26 8 28.5 8 L35.5 8 C38 8 40 9.5 40 12 L41.5 16 C41.5 17.5 40.5 18.5 39 18.5 L25 18.5 C23.5 18.5 22.5 17.5 22.5 16 Z"
        fill="url(#od_clip)" stroke="{INK}" stroke-width="2.3" stroke-linejoin="round"/>
  <circle cx="32" cy="12" r="1.7" fill="#FFF8EB" stroke="{INK}" stroke-width="1.4"/>
  <!-- Green checkmark 1 -->
  <path d="M21.5 26.5 L23.8 29 L28 24.2" stroke="#6E9E5B" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M31.5 26.8 L42 26.8" stroke="#B69370" stroke-width="2.3" stroke-linecap="round"/>
  <!-- Green checkmark 2 -->
  <path d="M21.5 35 L23.8 37.5 L28 32.7" stroke="#6E9E5B" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M31.5 35.3 L42 35.3" stroke="#B69370" stroke-width="2.3" stroke-linecap="round"/>
  <!-- Third pending item -->
  <circle cx="24.2" cy="43.2" r="2.2" fill="#F2C14E" stroke="{INK}" stroke-width="1.5"/>
  <path d="M31.5 43.2 L39.5 43.2" stroke="#CDB396" stroke-width="2.3" stroke-linecap="round"/>""",
)

# 3. 暖阳白天 (ui_icon_weather_sun) — 圆滚滚蜂蜜暖阳 + 柔光短芒 + 微笑光泽
ICONS["ui_icon_weather_sun.svg"] = wrap_svg(
    defs="""    <radialGradient id="sun_core" cx="38%" cy="32%" r="65%">
      <stop offset="0%" stop-color="#FFF2B2"/>
      <stop offset="55%" stop-color="#F7C957"/>
      <stop offset="100%" stop-color="#E29B37"/>
    </radialGradient>""",
    body=f"""  <ellipse cx="32" cy="54.5" rx="14" ry="3.4" fill="#8C6B4E" fill-opacity="0.14"/>
  <!-- Warm halo -->
  <circle cx="32" cy="31" r="20" fill="#FCE29C" fill-opacity="0.38"/>
  <!-- Rounded sun rays -->
  <g stroke="#E5A23C" stroke-width="4.2" stroke-linecap="round">
    <line x1="32" y1="7.5" x2="32" y2="12"/>
    <line x1="32" y1="50" x2="32" y2="54.5"/>
    <line x1="8.5" y1="31" x2="13" y2="31"/>
    <line x1="51" y1="31" x2="55.5" y2="31"/>
    <line x1="15.4" y1="14.4" x2="18.6" y2="17.6"/>
    <line x1="45.4" y1="44.4" x2="48.6" y2="47.6"/>
    <line x1="48.6" y1="14.4" x2="45.4" y2="17.6"/>
    <line x1="18.6" y1="44.4" x2="15.4" y2="47.6"/>
  </g>
  <g stroke="{INK}" stroke-width="2" stroke-linecap="round">
    <line x1="32" y1="7.5" x2="32" y2="11.5"/>
    <line x1="32" y1="50.5" x2="32" y2="54.5"/>
    <line x1="8.5" y1="31" x2="12.5" y2="31"/>
    <line x1="51.5" y1="31" x2="55.5" y2="31"/>
    <line x1="15.4" y1="14.4" x2="18.2" y2="17.2"/>
    <line x1="45.8" y1="44.8" x2="48.6" y2="47.6"/>
    <line x1="48.6" y1="14.4" x2="45.8" y2="17.2"/>
    <line x1="18.2" y1="44.8" x2="15.4" y2="47.6"/>
  </g>
  <!-- Sun sphere -->
  <circle cx="32" cy="31" r="14" fill="url(#sun_core)" stroke="{INK}" stroke-width="2.5"/>
  <!-- Soft clay specular highlight -->
  <ellipse cx="26.5" cy="25" rx="4.5" ry="2.6" transform="rotate(-28 26.5 25)" fill="#FFFFFF" fill-opacity="0.72"/>
  <circle cx="22.8" cy="29.5" r="1.4" fill="#FFFFFF" fill-opacity="0.65"/>""",
)

# 4. 星月雨夜 (ui_icon_weather_moon) — 奶油弯月 + 夜幕星光 + 暖金四角星
ICONS["ui_icon_weather_moon.svg"] = wrap_svg(
    defs="""    <linearGradient id="mn_body" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#FFF5C8"/>
      <stop offset="55%" stop-color="#F5CA62"/>
      <stop offset="100%" stop-color="#D9983A"/>
    </linearGradient>
    <radialGradient id="mn_bg" cx="50%" cy="50%" r="50%">
      <stop offset="0%" stop-color="#6B7EB0" stop-opacity="0.34"/>
      <stop offset="100%" stop-color="#6B7EB0" stop-opacity="0"/>
    </radialGradient>""",
    body=f"""  <ellipse cx="32" cy="54.5" rx="15" ry="3.5" fill="#5B6688" fill-opacity="0.16"/>
  <circle cx="32" cy="31" r="22" fill="url(#mn_bg)"/>
  <!-- Plump crescent moon -->
  <path d="M35.5 11.5 C24.2 12.2 15.5 21.5 15.5 32.8 C15.5 44.6 25 53.5 36.8 53.5 C43.5 53.5 49.4 50.2 53 45 C49.8 46.2 46.2 46.4 42.5 45.2 C34.5 42.7 30 34.4 32.4 26.2 C33.7 21.6 36.8 17.9 40.8 15.8 C39.1 13.8 37.4 12.4 35.5 11.5 Z"
        fill="url(#mn_body)" stroke="{INK}" stroke-width="2.5" stroke-linejoin="round"/>
  <!-- Highlight on moon -->
  <path d="M23.5 21.5 C21 25 20 29 20.5 33.5" stroke="#FFFFFF" stroke-width="2.6" stroke-linecap="round" stroke-opacity="0.72"/>
  <!-- Sparkle stars -->
  <path d="M46 14 L47.6 18.4 L52 20 L47.6 21.6 L46 26 L44.4 21.6 L40 20 L44.4 18.4 Z"
        fill="#FFF3B8" stroke="{INK}" stroke-width="1.7" stroke-linejoin="round"/>
  <circle cx="52.5" cy="31" r="2.4" fill="#A6C8F0" stroke="{INK}" stroke-width="1.5"/>
  <circle cx="39" cy="11.5" r="1.8" fill="#FFF3B8"/>""",
)

# 5. 复古胶片相机 (ui_icon_camera) — 奶油拼奶茶棕双色机身 + 玻璃蓝镜头 + 快门钮
ICONS["ui_icon_camera.svg"] = wrap_svg(
    defs="""    <linearGradient id="cm_top" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FFFDF8"/>
      <stop offset="100%" stop-color="#EFE0C7"/>
    </linearGradient>
    <linearGradient id="cm_bot" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#C99B6E"/>
      <stop offset="100%" stop-color="#9E6E44"/>
    </linearGradient>
    <radialGradient id="cm_lens" cx="35%" cy="32%" r="68%">
      <stop offset="0%" stop-color="#B8E4F2"/>
      <stop offset="55%" stop-color="#5B95B0"/>
      <stop offset="100%" stop-color="#365A70"/>
    </radialGradient>""",
    body=f"""  <ellipse cx="32" cy="54" rx="21" ry="3.8" fill="#8C6B4E" fill-opacity="0.16"/>
  <!-- Shutter button -->
  <rect x="15" y="14" width="8" height="6" rx="2.5" fill="#E07A5F" stroke="{INK}" stroke-width="2.2"/>
  <!-- Top prism hump -->
  <path d="M24 19 L27.5 13.5 C28.2 12.5 29.4 12 30.6 12 L37.4 12 C38.6 12 39.8 12.5 40.5 13.5 L44 19 Z"
        fill="url(#cm_top)" stroke="{INK}" stroke-width="2.4" stroke-linejoin="round"/>
  <!-- Camera body base -->
  <rect x="9.5" y="18.5" width="45" height="32.5" rx="8" fill="url(#cm_bot)" stroke="{INK}" stroke-width="2.5"/>
  <!-- Top cream leather band -->
  <path d="M17.5 18.5 L46.5 18.5 C50.9 18.5 54.5 22.1 54.5 26.5 L54.5 28.5 L9.5 28.5 L9.5 26.5 C9.5 22.1 13.1 18.5 17.5 18.5 Z"
        fill="url(#cm_top)" stroke="{INK}" stroke-width="2.4"/>
  <!-- Flash dot -->
  <circle cx="46.5" cy="23.5" r="2.5" fill="#F2C14E" stroke="{INK}" stroke-width="1.6"/>
  <!-- Outer lens ring -->
  <circle cx="32" cy="35.5" r="11.2" fill="#FFF8EB" stroke="{INK}" stroke-width="2.4"/>
  <!-- Glass lens -->
  <circle cx="32" cy="35.5" r="7.6" fill="url(#cm_lens)" stroke="{INK}" stroke-width="2"/>
  <!-- Lens reflections -->
  <ellipse cx="29.2" cy="32.6" rx="2.7" ry="1.7" transform="rotate(-35 29.2 32.6)" fill="#FFFFFF" fill-opacity="0.85"/>
  <circle cx="35.2" cy="38.2" r="1.3" fill="#FFFFFF" fill-opacity="0.6"/>""",
)

# 6. 微光露珠 (ui_icon_dew) — 晶莹水滴 + 暖金内光 + 闪烁小星点
ICONS["ui_icon_dew.svg"] = wrap_svg(
    defs="""    <radialGradient id="dw_drop" cx="38%" cy="38%" r="65%">
      <stop offset="0%" stop-color="#FFFDF2"/>
      <stop offset="32%" stop-color="#FFE68C"/>
      <stop offset="72%" stop-color="#F2B844"/>
      <stop offset="100%" stop-color="#D68C28"/>
    </radialGradient>""",
    body=f"""  <ellipse cx="32" cy="56" rx="13" ry="3.5" fill="#8C6B4E" fill-opacity="0.16"/>
  <!-- Soft golden aura -->
  <circle cx="32" cy="37" r="18" fill="#FCE29C" fill-opacity="0.32"/>
  <!-- Dew droplet -->
  <path d="M32 9 C32 9 48.5 27.5 48.5 39 C48.5 48.1 41.1 54.5 32 54.5 C22.9 54.5 15.5 48.1 15.5 39 C15.5 27.5 32 9 32 9 Z"
        fill="url(#dw_drop)" stroke="{INK}" stroke-width="2.5" stroke-linejoin="round"/>
  <!-- Inner bright crescent -->
  <path d="M23.5 36.5 C23.5 31 27 25.5 29.5 21.5"
        stroke="#FFFFFF" stroke-width="3.2" stroke-linecap="round" stroke-opacity="0.85"/>
  <circle cx="24" cy="42.5" r="2.1" fill="#FFFFFF" fill-opacity="0.75"/>
  <!-- Tiny sparkle -->
  <path d="M48 16 L49.3 19.2 L52.5 20.5 L49.3 21.8 L48 25 L46.7 21.8 L43.5 20.5 L46.7 19.2 Z"
        fill="#FFF8D6" stroke="{INK}" stroke-width="1.5" stroke-linejoin="round"/>""",
)

# 7. 小喷壶 (ui_icon_water_can) — 溪水蓝圆肚喷壶 + 蜂蜜金花洒头 + 飞溅水珠
ICONS["ui_icon_water_can.svg"] = wrap_svg(
    defs="""    <linearGradient id="wc_body" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#A8DCE8"/>
      <stop offset="55%" stop-color="#76B5C9"/>
      <stop offset="100%" stop-color="#538FA6"/>
    </linearGradient>
    <linearGradient id="wc_rose" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FCE08B"/>
      <stop offset="100%" stop-color="#DF9E3B"/>
    </linearGradient>""",
    body=f"""  <ellipse cx="29" cy="54.5" rx="18" ry="3.8" fill="#8C6B4E" fill-opacity="0.16"/>
  <!-- Back handle -->
  <path d="M21 29 C11.5 28 10 42 19.5 44.5" stroke="{INK}" stroke-width="5.2" stroke-linecap="round"/>
  <path d="M21 29 C11.5 28 10 42 19.5 44.5" stroke="#9ACFD9" stroke-width="2.4" stroke-linecap="round"/>
  <!-- Top arch handle -->
  <path d="M22 25 C22 15 37 15 37 25" stroke="{INK}" stroke-width="5.2" stroke-linecap="round"/>
  <path d="M22 25 C22 15 37 15 37 25" stroke="#B7E3ED" stroke-width="2.4" stroke-linecap="round"/>
  <!-- Spout -->
  <path d="M39 39 L51 25 L54 28.5 L41 44 Z"
        fill="url(#wc_body)" stroke="{INK}" stroke-width="2.4" stroke-linejoin="round"/>
  <!-- Sprinkler rose head -->
  <ellipse cx="53.2" cy="25.8" rx="4.8" ry="2.8" transform="rotate(42 53.2 25.8)"
           fill="url(#wc_rose)" stroke="{INK}" stroke-width="2.2"/>
  <!-- Round watering can body -->
  <path d="M18.5 26 C18.5 24.5 19.8 23.5 21.5 23.5 L37.5 23.5 C39.2 23.5 40.5 24.5 40.5 26 L42 46.5 C42 49.8 39.3 52 36 52 L23 52 C19.7 52 17 49.8 17 46.5 Z"
        fill="url(#wc_body)" stroke="{INK}" stroke-width="2.5" stroke-linejoin="round"/>
  <!-- Soft shine + tiny leaf emblem -->
  <path d="M22.5 30 L21.8 42" stroke="#FFFFFF" stroke-width="2.6" stroke-linecap="round" stroke-opacity="0.65"/>
  <path d="M28 41.5 C28 37.5 31 35 34.5 35.5 C34.5 39 32 42 28 41.5 Z"
        fill="#A3C994" stroke="{INK}" stroke-width="1.6" stroke-linejoin="round"/>
  <!-- Water droplets -->
  <circle cx="56.5" cy="35" r="2.1" fill="#8CD4EA" stroke="{INK}" stroke-width="1.3"/>
  <circle cx="52.5" cy="40.5" r="1.8" fill="#8CD4EA" stroke="{INK}" stroke-width="1.3"/>
  <circle cx="57" cy="43.5" r="1.5" fill="#B6E8F6" stroke="{INK}" stroke-width="1.2"/>""",
)

# 8. 园艺小剪刀 (ui_icon_scissors) — 银白圆润刀刃 + 珊瑚暖粉双指环 + 金色铆钉
ICONS["ui_icon_scissors.svg"] = wrap_svg(
    defs="""    <linearGradient id="sc_blade" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#FFFFFF"/>
      <stop offset="60%" stop-color="#E5E9EE"/>
      <stop offset="100%" stop-color="#BFC8D2"/>
    </linearGradient>
    <linearGradient id="sc_hdl" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#F6A5AE"/>
      <stop offset="100%" stop-color="#D46E7D"/>
    </linearGradient>""",
    body=f"""  <ellipse cx="32" cy="55" rx="17" ry="3.6" fill="#8C6B4E" fill-opacity="0.16"/>
  <!-- Right blade -->
  <path d="M29 33 L49 12.5 C51.2 10.5 53.8 12.5 52.2 15.8 L36 37 Z"
        fill="url(#sc_blade)" stroke="{INK}" stroke-width="2.4" stroke-linejoin="round"/>
  <!-- Left blade -->
  <path d="M35 33 L15 12.5 C12.8 10.5 10.2 12.5 11.8 15.8 L28 37 Z"
        fill="url(#sc_blade)" stroke="{INK}" stroke-width="2.4" stroke-linejoin="round"/>
  <!-- Left finger ring -->
  <circle cx="20.5" cy="45.5" r="8.2" fill="url(#sc_hdl)" stroke="{INK}" stroke-width="2.5"/>
  <circle cx="20.5" cy="45.5" r="3.8" fill="#FCF7EE" stroke="{INK}" stroke-width="2.1"/>
  <!-- Right finger ring -->
  <circle cx="43.5" cy="45.5" r="8.2" fill="url(#sc_hdl)" stroke="{INK}" stroke-width="2.5"/>
  <circle cx="43.5" cy="45.5" r="3.8" fill="#FCF7EE" stroke="{INK}" stroke-width="2.1"/>
  <!-- Bridge connecting rings to pivot -->
  <path d="M25.5 39 L31.5 33.5 M38.5 39 L32.5 33.5" stroke="{INK}" stroke-width="2.6" stroke-linecap="round"/>
  <!-- Golden pivot screw -->
  <circle cx="32" cy="33" r="3.6" fill="#F2C14E" stroke="{INK}" stroke-width="2"/>
  <circle cx="31.2" cy="32.2" r="1" fill="#FFFFFF" fill-opacity="0.8"/>""",
)

# 9. 木柄小镊子 (ui_icon_tweezers) — 温暖竹木微弯镊子 + 夹着一颗甜甜小红莓
ICONS["ui_icon_tweezers.svg"] = wrap_svg(
    defs="""    <linearGradient id="tw_wood" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#F2CFA0"/>
      <stop offset="55%" stop-color="#D49E66"/>
      <stop offset="100%" stop-color="#A87242"/>
    </linearGradient>
    <radialGradient id="tw_berry" cx="35%" cy="32%" r="65%">
      <stop offset="0%" stop-color="#FF9E8D"/>
      <stop offset="60%" stop-color="#E25B4B"/>
      <stop offset="100%" stop-color="#B03A2E"/>
    </radialGradient>""",
    body=f"""  <ellipse cx="32" cy="55" rx="16" ry="3.5" fill="#8C6B4E" fill-opacity="0.16"/>
  <!-- Upper tweezer arm -->
  <path d="M49 12 C51 10 54 13 52 15.5 L25 36.5 C23.2 37.8 21 36.2 22.2 34.2 L46 13.5 Z"
        fill="url(#tw_wood)" stroke="{INK}" stroke-width="2.4" stroke-linejoin="round"/>
  <!-- Lower tweezer arm -->
  <path d="M49 12 C51.5 12.5 53.5 14.8 52 17.2 L32.5 46 C31.2 47.8 28.8 46.5 29.6 44.5 L46.5 15 Z"
        fill="url(#tw_wood)" stroke="{INK}" stroke-width="2.4" stroke-linejoin="round"/>
  <!-- Joint cap -->
  <circle cx="49.2" cy="14.5" r="4.2" fill="#F2C14E" stroke="{INK}" stroke-width="2.2"/>
  <!-- Cute forest berry held between tips -->
  <circle cx="20.5" cy="43.5" r="7.5" fill="url(#tw_berry)" stroke="{INK}" stroke-width="2.4"/>
  <!-- Berry leaf crown -->
  <path d="M18.5 36.5 C16.5 33 19.5 31.5 21 34 C22.5 31.5 25.5 33 23.5 36.5 Z"
        fill="#7FA96B" stroke="{INK}" stroke-width="1.6" stroke-linejoin="round"/>
  <!-- Berry highlight -->
  <ellipse cx="18" cy="41" rx="2.3" ry="1.4" transform="rotate(-35 18 41)" fill="#FFFFFF" fill-opacity="0.8"/>""",
)

# 10. 园艺小铲子 (ui_icon_shovel) — 圆弧金属铲斗 + 暖木手柄 + 泥土小颗粒
ICONS["ui_icon_shovel.svg"] = wrap_svg(
    defs="""    <linearGradient id="sh_wood" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#E7B47C"/>
      <stop offset="100%" stop-color="#AE7240"/>
    </linearGradient>
    <linearGradient id="sh_metal" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#F7F9FB"/>
      <stop offset="55%" stop-color="#C8D3DC"/>
      <stop offset="100%" stop-color="#96A4B0"/>
    </linearGradient>""",
    body=f"""  <ellipse cx="32" cy="55.5" rx="17" ry="3.6" fill="#8C6B4E" fill-opacity="0.16"/>
  <!-- Metal collar -->
  <path d="M33.5 25 L39.5 31 L34 36.5 L28 30.5 Z"
        fill="#B8C4CE" stroke="{INK}" stroke-width="2.3" stroke-linejoin="round"/>
  <!-- Rounded wooden handle -->
  <path d="M36 27.5 L48.5 15 C51.2 12.3 55 16.1 52.3 18.8 L39.8 31.3 C38.5 32.6 34.7 28.8 36 27.5 Z"
        fill="url(#sh_wood)" stroke="{INK}" stroke-width="2.5" stroke-linejoin="round"/>
  <!-- Handle highlight -->
  <path d="M41.5 24.5 L49 17" stroke="#FFF4E0" stroke-width="2" stroke-linecap="round" stroke-opacity="0.7"/>
  <!-- Wide cozy trowel blade -->
  <path d="M27.5 27.5 C31.5 25.5 38.5 32.5 36.5 36.5 C32 45.5 23 50.5 14 52 C15.5 43 20.5 32 27.5 27.5 Z"
        fill="url(#sh_metal)" stroke="{INK}" stroke-width="2.5" stroke-linejoin="round"/>
  <!-- Blade specular ridge -->
  <path d="M29 34 L20.5 44.5" stroke="#FFFFFF" stroke-width="2.5" stroke-linecap="round" stroke-opacity="0.8"/>
  <!-- Little warm soil pebbles -->
  <circle cx="42" cy="49.5" r="2.8" fill="#C89F7B" stroke="{INK}" stroke-width="1.6"/>
  <circle cx="48" cy="47" r="2" fill="#A9805B" stroke="{INK}" stroke-width="1.4"/>""",
)

# 11. 云端层级 (ui_icon_layer_sky) — 蓬松棉花糖白云 + 探头小太阳 + 细雨点
ICONS["ui_icon_layer_sky.svg"] = wrap_svg(
    defs="""    <linearGradient id="sk_cloud" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FFFFFF"/>
      <stop offset="68%" stop-color="#EDF5FA"/>
      <stop offset="100%" stop-color="#CFE2EE"/>
    </linearGradient>
    <radialGradient id="sk_sun" cx="40%" cy="35%" r="65%">
      <stop offset="0%" stop-color="#FFF2B0"/>
      <stop offset="100%" stop-color="#EAA53E"/>
    </radialGradient>""",
    body=f"""  <ellipse cx="32" cy="54" rx="18" ry="3.5" fill="#7D8FA3" fill-opacity="0.16"/>
  <!-- Peeking warm sun behind cloud -->
  <circle cx="44" cy="21" r="8.5" fill="url(#sk_sun)" stroke="{INK}" stroke-width="2.2"/>
  <!-- Fluffy clay cloud -->
  <path d="M18 45 C12.5 45 8.5 41 8.5 35.8 C8.5 31 12 27.2 16.6 26.8 C18.2 20 24.4 15.5 31.5 15.5 C38.8 15.5 44.8 20.5 46 27.4 C51 28 54.5 32 54.5 36.8 C54.5 41.5 50.8 45 45.8 45 Z"
        fill="url(#sk_cloud)" stroke="{INK}" stroke-width="2.5" stroke-linejoin="round"/>
  <!-- Cloud highlight -->
  <path d="M21 25.5 C23.5 21 28 19.5 32.5 20" stroke="#FFFFFF" stroke-width="2.8" stroke-linecap="round"/>
  <!-- Tiny sky raindrops -->
  <path d="M22 50 L20.5 53.5 M32 50 L30.5 53.5 M42 50 L40.5 53.5"
        stroke="#7FB7C9" stroke-width="2.8" stroke-linecap="round"/>""",
)

# 12. 地表层级 (ui_icon_layer_surface) — 饱满三层小松树 + 圆润草坡小丘
ICONS["ui_icon_layer_surface.svg"] = wrap_svg(
    defs="""    <linearGradient id="sf_tree" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#A8CF95"/>
      <stop offset="55%" stop-color="#76A462"/>
      <stop offset="100%" stop-color="#537D43"/>
    </linearGradient>
    <linearGradient id="sf_hill" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#B8DC9E"/>
      <stop offset="100%" stop-color="#7EA865"/>
    </linearGradient>""",
    body=f"""  <ellipse cx="32" cy="54.5" rx="20" ry="3.8" fill="#8C6B4E" fill-opacity="0.16"/>
  <!-- Rolling grassy mound -->
  <path d="M10 49 C14 40 23 37 32 37 C41 37 50 40 54 49 C54 51.5 51.5 53 48.5 53 L15.5 53 C12.5 53 10 51.5 10 49 Z"
        fill="url(#sf_hill)" stroke="{INK}" stroke-width="2.4" stroke-linejoin="round"/>
  <!-- Tree trunk -->
  <rect x="28.5" y="37" width="7" height="10" rx="2" fill="#B57E50" stroke="{INK}" stroke-width="2.2"/>
  <!-- Bottom pine tier -->
  <path d="M15.5 39.5 L32 21.5 L48.5 39.5 C49.5 40.7 48.6 42.5 47 42.5 L17 42.5 C15.4 42.5 14.5 40.7 15.5 39.5 Z"
        fill="url(#sf_tree)" stroke="{INK}" stroke-width="2.4" stroke-linejoin="round"/>
  <!-- Middle pine tier -->
  <path d="M18.5 30.5 L32 14.5 L45.5 30.5 C46.4 31.6 45.6 33.2 44.2 33.2 L19.8 33.2 C18.4 33.2 17.6 31.6 18.5 30.5 Z"
        fill="url(#sf_tree)" stroke="{INK}" stroke-width="2.4" stroke-linejoin="round"/>
  <!-- Top pine crown -->
  <path d="M22.5 21.5 L32 9.5 L41.5 21.5 C42.3 22.5 41.6 24 40.2 24 L23.8 24 C22.4 24 21.7 22.5 22.5 21.5 Z"
        fill="#99C486" stroke="{INK}" stroke-width="2.4" stroke-linejoin="round"/>
  <!-- Tiny yellow meadow flower on mound -->
  <circle cx="44.5" cy="46.5" r="2.2" fill="#FCE07A" stroke="{INK}" stroke-width="1.3"/>
  <circle cx="19.5" cy="47.5" r="1.9" fill="#FFFDF6" stroke="{INK}" stroke-width="1.2"/>""",
)

# 13. 地下层级 (ui_icon_layer_under) — 发光紫水晶簇 + 暖棕石座 + 晶莹星点
ICONS["ui_icon_layer_under.svg"] = wrap_svg(
    defs="""    <linearGradient id="un_main" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#E4D9FF"/>
      <stop offset="48%" stop-color="#A98FE3"/>
      <stop offset="100%" stop-color="#765CB5"/>
    </linearGradient>
    <linearGradient id="un_side" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#D2C2FA"/>
      <stop offset="100%" stop-color="#876CC7"/>
    </linearGradient>""",
    body=f"""  <ellipse cx="32" cy="54.5" rx="19" ry="3.8" fill="#6F5B8C" fill-opacity="0.18"/>
  <!-- Soft violet glow -->
  <circle cx="32" cy="31" r="19" fill="#C9B8F5" fill-opacity="0.28"/>
  <!-- Left crystal -->
  <path d="M18 46 L14 28 L20.5 21 L26 29 L25 46 Z"
        fill="url(#un_side)" stroke="{INK}" stroke-width="2.3" stroke-linejoin="round"/>
  <!-- Right crystal -->
  <path d="M38 46 L39 27 L46 21.5 L50.5 29.5 L46 46 Z"
        fill="url(#un_side)" stroke="{INK}" stroke-width="2.3" stroke-linejoin="round"/>
  <!-- Center main crystal -->
  <path d="M23.5 48 L24 22 L32 10.5 L40 22 L40.5 48 Z"
        fill="url(#un_main)" stroke="{INK}" stroke-width="2.5" stroke-linejoin="round"/>
  <!-- Crystal facet line & shine -->
  <path d="M32 11 L30 46" stroke="#FFFFFF" stroke-width="1.8" stroke-opacity="0.55" stroke-linecap="round"/>
  <path d="M27.5 23 L31 16.5" stroke="#FFFFFF" stroke-width="2.4" stroke-opacity="0.85" stroke-linecap="round"/>
  <!-- Warm earth rock base -->
  <path d="M13 48 C13 44.5 18 43 32 43 C46 43 51 44.5 51 48 C51 51.5 46 53 32 53 C18 53 13 51.5 13 48 Z"
        fill="#B68B64" stroke="{INK}" stroke-width="2.4" stroke-linejoin="round"/>
  <!-- Tiny sparkles -->
  <circle cx="15" cy="17" r="2" fill="#FFF3B8" stroke="{INK}" stroke-width="1.2"/>
  <circle cx="49.5" cy="16" r="1.8" fill="#E4D9FF" stroke="{INK}" stroke-width="1.1"/>""",
)

# 14. 阳光窗台博古架 (ui_icon_shelf) — 暖木双层陈列架 + 两只迷你绿植小生态瓶
ICONS["ui_icon_shelf.svg"] = wrap_svg(
    defs="""    <linearGradient id="shf_wood" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#DEB07E"/>
      <stop offset="100%" stop-color="#B07A4B"/>
    </linearGradient>""",
    body=f"""  <ellipse cx="32" cy="55.5" rx="22" ry="3.5" fill="#8C6B4E" fill-opacity="0.16"/>
  <!-- Left mini jar on top shelf -->
  <rect x="17" y="13.5" width="7" height="3.5" rx="1.5" fill="#C9925B" stroke="{INK}" stroke-width="1.8"/>
  <circle cx="20.5" cy="24.5" r="7.5" fill="#DCEEF5" stroke="{INK}" stroke-width="2.2"/>
  <path d="M15 27.5 C17 25 24 25 26 27.5 C24.5 30.5 16.5 30.5 15 27.5 Z" fill="#7FA96B"/>
  <!-- Right mini jar on top shelf -->
  <rect x="39" y="15.5" width="7" height="3.5" rx="1.5" fill="#C9925B" stroke="{INK}" stroke-width="1.8"/>
  <rect x="36.5" y="19" width="12" height="13" rx="5.5" fill="#E6F4EE" stroke="{INK}" stroke-width="2.2"/>
  <circle cx="42.5" cy="26.5" r="3.2" fill="#F2B5D4"/>
  <!-- Top wood shelf board -->
  <rect x="8.5" y="31.5" width="47" height="6" rx="3" fill="url(#shf_wood)" stroke="{INK}" stroke-width="2.4"/>
  <!-- Small jar on bottom shelf -->
  <circle cx="32" cy="43.5" r="5.5" fill="#FCEBC8" stroke="{INK}" stroke-width="2.1"/>
  <circle cx="32" cy="44.2" r="2.2" fill="#7FA96B"/>
  <!-- Bottom wood shelf board -->
  <rect x="11.5" y="48" width="41" height="5.5" rx="2.7" fill="url(#shf_wood)" stroke="{INK}" stroke-width="2.4"/>""",
)

# 15. 封瓶珍藏 (ui_icon_seal) — 圆润透明大生态瓶 + 木塞 + 瓶内微缩树坡 + 蜂蜜金封口丝带
ICONS["ui_icon_seal.svg"] = wrap_svg(
    defs="""    <linearGradient id="sl_glass" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#F2FAFD"/>
      <stop offset="55%" stop-color="#D3ECF5"/>
      <stop offset="100%" stop-color="#B0D9E8"/>
    </linearGradient>
    <linearGradient id="sl_cork" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#E5B682"/>
      <stop offset="100%" stop-color="#B57D4A"/>
    </linearGradient>""",
    body=f"""  <ellipse cx="32" cy="56" rx="17" ry="3.6" fill="#8C6B4E" fill-opacity="0.16"/>
  <!-- Cork stopper -->
  <path d="M24 10 C24 8.5 25.3 7.5 27 7.5 L37 7.5 C38.7 7.5 40 8.5 40 10 L38.8 18 L25.2 18 Z"
        fill="url(#sl_cork)" stroke="{INK}" stroke-width="2.4" stroke-linejoin="round"/>
  <!-- Glass bottle belly -->
  <path d="M24 18 L40 18 L40 22 C47 25 51.5 31.5 51.5 39 C51.5 48.2 43.8 54 32 54 C20.2 54 12.5 48.2 12.5 39 C12.5 31.5 17 25 24 22 Z"
        fill="url(#sl_glass)" stroke="{INK}" stroke-width="2.5" stroke-linejoin="round"/>
  <!-- Miniature soil & grass inside -->
  <path d="M16 42.5 C21 38.5 27 38 32 39 C37 40 43 38.5 48 42.5 C46.5 48.5 40 51.5 32 51.5 C24 51.5 17.5 48.5 16 42.5 Z"
        fill="#82AF6B" stroke="{INK}" stroke-width="1.8" stroke-linejoin="round"/>
  <!-- Mini pine inside bottle -->
  <path d="M23.5 40 L28.5 29.5 L33.5 40 Z" fill="#5D8C50" stroke="{INK}" stroke-width="1.8" stroke-linejoin="round"/>
  <!-- Warm firefly dot inside -->
  <circle cx="39.5" cy="34.5" r="2.6" fill="#FCE07A" stroke="{INK}" stroke-width="1.3"/>
  <!-- Glass rim & golden ribbon tie -->
  <rect x="21.5" y="17.5" width="21" height="4.5" rx="2.2" fill="#F2C14E" stroke="{INK}" stroke-width="2"/>
  <!-- Glass reflection curve -->
  <path d="M18 33.5 C19 29.5 21.5 26.5 24.5 25" stroke="#FFFFFF" stroke-width="2.8" stroke-linecap="round" stroke-opacity="0.85"/>""",
)

# 16. 刷新重置 (ui_icon_reset) — 柔和粗圆弧双色刷新箭头
ICONS["ui_icon_reset.svg"] = wrap_svg(
    defs="""    <linearGradient id="rs_arc" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#F2B864"/>
      <stop offset="100%" stop-color="#D47E52"/>
    </linearGradient>""",
    body=f"""  <ellipse cx="32" cy="54.5" rx="15" ry="3.4" fill="#8C6B4E" fill-opacity="0.14"/>
  <!-- Soft circular ring body -->
  <path d="M47.5 24 A17 17 0 1 0 48.5 36.5"
        stroke="{INK}" stroke-width="8.6" stroke-linecap="round"/>
  <path d="M47.5 24 A17 17 0 1 0 48.5 36.5"
        stroke="url(#rs_arc)" stroke-width="4.4" stroke-linecap="round"/>
  <!-- Arrow head -->
  <path d="M49.5 14.5 L51 26.5 L39 25 Z"
        fill="#F2B864" stroke="{INK}" stroke-width="2.3" stroke-linejoin="round"/>""",
)

# 17. 未解锁小锁 (ui_icon_lock) — 奶油蜂蜜金迷你挂锁
ICONS["ui_icon_lock.svg"] = wrap_svg(
    defs="""    <linearGradient id="lk_body" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FCE08B"/>
      <stop offset="100%" stop-color="#D9983A"/>
    </linearGradient>""",
    body=f"""  <ellipse cx="32" cy="55" rx="14" ry="3.4" fill="#8C6B4E" fill-opacity="0.15"/>
  <!-- Shackle -->
  <path d="M22 29 L22 21.5 C22 15.7 26.5 11.5 32 11.5 C37.5 11.5 42 15.7 42 21.5 L42 29"
        stroke="{INK}" stroke-width="7" stroke-linecap="round"/>
  <path d="M22 29 L22 21.5 C22 15.7 26.5 11.5 32 11.5 C37.5 11.5 42 15.7 42 21.5 L42 29"
        stroke="#E4D8C8" stroke-width="3" stroke-linecap="round"/>
  <!-- Lock body -->
  <rect x="15" y="27.5" width="34" height="25.5" rx="7" fill="url(#lk_body)" stroke="{INK}" stroke-width="2.6"/>
  <!-- Keyhole -->
  <circle cx="32" cy="38.5" r="3.4" fill="{INK}"/>
  <path d="M32 40.5 L32 46" stroke="{INK}" stroke-width="3.2" stroke-linecap="round"/>
  <!-- Highlight -->
  <path d="M20.5 33 L20.5 41" stroke="#FFFFFF" stroke-width="2.4" stroke-linecap="round" stroke-opacity="0.65"/>""",
)

# 18. 应用桌面图标 (icon.svg) — 128x128 治愈系微缩生态瓶主图标
APP_ICON_SVG = wrap_svg(
    size=128,
    viewbox="0 0 128 128",
    defs="""    <linearGradient id="app_bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#FFF9EE"/>
      <stop offset="100%" stop-color="#EFE0C6"/>
    </linearGradient>
    <linearGradient id="app_glass" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#F0FAFD"/>
      <stop offset="55%" stop-color="#CBE7F2"/>
      <stop offset="100%" stop-color="#A6D4E5"/>
    </linearGradient>
    <linearGradient id="app_cork" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#E7B784"/>
      <stop offset="100%" stop-color="#B07745"/>
    </linearGradient>
    <linearGradient id="app_grass" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#A6CF93"/>
      <stop offset="100%" stop-color="#6F9D5B"/>
    </linearGradient>""",
    body=f"""  <!-- Warm rounded card background -->
  <rect x="4" y="4" width="120" height="120" rx="28" fill="url(#app_bg)" stroke="#E3CEB0" stroke-width="3"/>
  <!-- Soft table shadow -->
  <ellipse cx="64" cy="109" rx="34" ry="6.5" fill="#8C6B4E" fill-opacity="0.18"/>
  <!-- Cork stopper -->
  <path d="M48 22 C48 18.5 50.8 16 54.5 16 L73.5 16 C77.2 16 80 18.5 80 22 L77.5 36 L50.5 36 Z"
        fill="url(#app_cork)" stroke="{INK}" stroke-width="4" stroke-linejoin="round"/>
  <!-- Glass terrarium jar -->
  <path d="M48 36 L80 36 L80 43 C94 49 104 61 104 75.5 C104 94.5 88 106 64 106 C40 106 24 94.5 24 75.5 C24 61 34 49 48 43 Z"
        fill="url(#app_glass)" stroke="{INK}" stroke-width="4.2" stroke-linejoin="round"/>
  <!-- Soil cross-section at bottom -->
  <path d="M31 86 C42 82 86 82 97 86 C93 97 80 102 64 102 C48 102 35 97 31 86 Z"
        fill="#C3946B" stroke="{INK}" stroke-width="3" stroke-linejoin="round"/>
  <!-- Lush meadow inside -->
  <path d="M29 82 C38 72 52 71 64 73 C76 75 90 72 99 82 C96 89 82 92 64 92 C46 92 32 89 29 82 Z"
        fill="url(#app_grass)" stroke="{INK}" stroke-width="3.2" stroke-linejoin="round"/>
  <!-- Mini pine tree -->
  <path d="M41 76 L53 51 L65 76 Z" fill="#5E8F52" stroke="{INK}" stroke-width="3.2" stroke-linejoin="round"/>
  <path d="M44 65 L53 45 L62 65 Z" fill="#7FB06F" stroke="{INK}" stroke-width="3.2" stroke-linejoin="round"/>
  <!-- Mini cozy cabin -->
  <rect x="67" y="65" width="16" height="13" rx="2.5" fill="#FFF4DE" stroke="{INK}" stroke-width="3"/>
  <path d="M64 67 L75 56 L86 67 Z" fill="#E07A5F" stroke="{INK}" stroke-width="3" stroke-linejoin="round"/>
  <rect x="72.5" y="70.5" width="5" height="5" rx="1.2" fill="#F2C14E"/>
  <!-- Glowing fireflies -->
  <circle cx="43" cy="54" r="3.5" fill="#FFF0A0"/>
  <circle cx="85" cy="54" r="2.8" fill="#FFF0A0"/>
  <!-- Glass rim -->
  <rect x="43" y="34" width="42" height="8" rx="4" fill="#F4C75B" stroke="{INK}" stroke-width="3.4"/>
  <!-- Specular glass highlight -->
  <path d="M34 65 C36 57 41 51 47 48" stroke="#FFFFFF" stroke-width="5" stroke-linecap="round" stroke-opacity="0.85"/>""",
)


def main() -> None:
    written = 0
    for filename, svg_content in ICONS.items():
        ET.fromstring(svg_content)  # Validate well-formed XML
        path = os.path.join(OUT_DIR, filename)
        with open(path, "w", encoding="utf-8") as f:
            f.write(svg_content)
        written += 1

    ET.fromstring(APP_ICON_SVG)
    app_icon_path = os.path.join(ROOT, "icon.svg")
    with open(app_icon_path, "w", encoding="utf-8") as f:
        f.write(APP_ICON_SVG)

    print(f"Generated {written} vector UI icons in {OUT_DIR} + updated {app_icon_path}")


if __name__ == "__main__":
    main()
