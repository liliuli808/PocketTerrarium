class_name UITheme
extends RefCounted

## 掌中生态瓶 —— 共享 UI 设计系统（对齐 docs/ui_redesign/stitch/DESIGN.md）
## 「奶油低饱和毛玻璃风 / Cream Frosted-Glass & Handcrafted Clay」
## 所有面板均用半透明奶油底色 + 暖色内高光描边 + 柔和暖棕投影，可由 StyleBoxFlat 直接复现。

# ---- Color tokens ----
const CREAM: Color = Color("#FCF7EE")
const CREAM_BRIGHT: Color = Color("#FFF8EB")
const INK: Color = Color("#5B4231")
const INK_SOFT: Color = Color("#917863")
const MUTED: Color = Color("#A98660")
const HONEY: Color = Color("#E0A546")
const HONEY_DARK: Color = Color("#9E6B18")
const HONEY_LIGHT: Color = Color("#F2C14E")
const HIGHLIGHT: Color = Color("#F6EAD6")
const LEAF: Color = Color("#7FA96B")
const LEAF_DARK: Color = Color("#5B8049")
const LEAF_CONTAINER: Color = Color("#E3EFDA")
const LEAF_ON_CONTAINER: Color = Color("#375229")
const WATER: Color = Color("#7FB7C9")
const WATER_DEEP: Color = Color("#487E90")
const WATER_CONTAINER: Color = Color("#DFEEF3")
const WATER_ON_CONTAINER: Color = Color("#2B515E")
const NIGHT_INDIGO: Color = Color("#3D4A6B")
const DEW_GOLD: Color = Color("#F2C14E")
const OUTLINE: Color = Color("#A98660")
const OUTLINE_VARIANT: Color = Color("#E6D5BE")
const SURFACE_LOWEST: Color = Color("#FFF8EB")
const SURFACE_LOW: Color = Color("#F9F1E4")
const SURFACE: Color = Color("#F6EAD6")
const SURFACE_HIGH: Color = Color("#EFE0C7")
const SURFACE_HIGHEST: Color = Color("#E7D5B8")
const BACKGROUND: Color = Color("#F5EDE0")
const ON_PRIMARY: Color = Color("#FFFDF8")
const ERROR: Color = Color("#B84A39")
const ERROR_CONTAINER: Color = Color("#FBE5E1")
const ERROR_ON_CONTAINER: Color = Color("#7A281B")
const SHADOW_WARM: Color = Color("#7B5B3E")

# ---- v2 tokens（对齐 docs/ui_redesign/stitch_v2/DESIGN.md 的 v2 组件规范）----
const RARITY_N: Color = Color("#9DB38A")
const RARITY_R: Color = Color("#5E9FD4")
const RARITY_SR: Color = Color("#B388EB")
const RARITY_SSR: Color = Color("#E8A93A")
const RARITY_N_BADGE: Color = Color("#4B6B38")
const RARITY_R_BADGE: Color = Color("#2B5E88")
const RARITY_SR_BADGE: Color = Color("#6B42A3")
const RARITY_SSR_BADGE: Color = Color("#8C5808")
const RARITY_N_BG: Color = Color("#F4F7EE")
const RARITY_R_BG: Color = Color("#ECF4FB")
const RARITY_SR_BG: Color = Color("#F4EEFB")
const RARITY_SSR_BG: Color = Color("#FDF3DA")
const RARITY_N_SOFT: Color = Color("#EEF3E8")
const RARITY_R_SOFT: Color = Color("#E3F0FA")
const RARITY_SR_SOFT: Color = Color("#EFE5FA")
const RARITY_SSR_SOFT: Color = Color("#FBECC8")
const DASH_OUTLINE: Color = Color("#CBB79C")
const HONEY_BTN: Color = Color("#F0BE5C")
const HONEY_BTN_HOVER: Color = Color("#F6CE6E")
const HONEY_BTN_PRESSED: Color = Color("#E0A546")
const LEAF_BTN: Color = Color("#6E9A60")
const LEAF_BTN_HOVER: Color = Color("#7FA96B")
const LEAF_BTN_PRESSED: Color = Color("#5B8049")
const ON_LEAF_BTN: Color = Color("#FFFEFC")
const WAX_HONEY: Color = Color("#F0BE5C")
const WASHI_HONEY: Color = Color("#F2C14E")
const LOCKED_BG: Color = Color("#EFE7D8")
const LOCKED_BG_TOP: Color = Color("#F5EFE4")

const VECTOR_ICON_DIR: String = "res://assets/icons/vector"
const ICON_DIR: String = "res://assets/icons/stitch"

static var _cached_font: SystemFont = null
static var _cached_bold_font: SystemFont = null


# ---- Typography ----

static func font() -> SystemFont:
	if _cached_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray([
			"Noto Sans SC",
			"Noto Sans CJK SC",
			"PingFang SC",
			"Microsoft YaHei",
			"Hiragino Sans GB",
			"WenQuanYi Micro Hei",
			"Droid Sans Fallback",
			"Sans-Serif",
		])
		_cached_font = f
	return _cached_font


static func font_bold() -> SystemFont:
	if _cached_bold_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray([
			"Noto Sans SC",
			"Noto Sans CJK SC",
			"PingFang SC",
			"Microsoft YaHei",
			"Hiragino Sans GB",
			"WenQuanYi Micro Hei",
			"Droid Sans Fallback",
			"Sans-Serif",
		])
		f.font_weight = 700
		_cached_bold_font = f
	return _cached_bold_font


# ---- Style factories ----

static func style(
	bg: Color,
	border: Color = Color(0, 0, 0, 0),
	radius: int = 24,
	border_w: int = 0,
	bottom_bevel: int = 0,
	shadow_sz: int = 0,
	shadow_alpha: float = 0.16,
	shadow_offset_y: float = 4.0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_corner_radius_all(radius)
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = maxi(border_w, bottom_bevel)
	if shadow_sz > 0:
		sb.shadow_color = Color(SHADOW_WARM.r, SHADOW_WARM.g, SHADOW_WARM.b, shadow_alpha)
		sb.shadow_size = shadow_sz
		sb.shadow_offset = Vector2(0.0, shadow_offset_y)
	return sb


## 半透明奶油毛玻璃面板（弹窗 / 大卡片）
static func glass_panel(radius: int = 28, shadow_sz: int = 14) -> StyleBoxFlat:
	return style(Color(CREAM.r, CREAM.g, CREAM.b, 0.94), CREAM_BRIGHT, radius, 2, 5, shadow_sz, 0.20, 6.0)


## 悬浮奶油胶囊（状态栏、次级按钮）
static func clay_pill(radius: int = 999, shadow_sz: int = 4, bg_alpha: float = 0.92) -> StyleBoxFlat:
	return style(Color(CREAM.r, CREAM.g, CREAM.b, bg_alpha), CREAM_BRIGHT, radius, 2, 4, shadow_sz, 0.15, 3.0)


## 手账卡片（图鉴 / 手牌 / 列表项）
static func card(radius: int = 20, shadow_sz: int = 5, bg: Color = SURFACE_LOWEST, border: Color = CREAM_BRIGHT) -> StyleBoxFlat:
	return style(bg, border, radius, 2, 4, shadow_sz, 0.14, 3.0)


## 选中态卡片（蜂蜜金描边 + 柔光）
static func card_selected(radius: int = 20, accent: Color = HONEY) -> StyleBoxFlat:
	var sb := style(HIGHLIGHT, accent, radius, 3, 4, 10, 0.22, 4.0)
	return sb


## 圆形按钮
static func circle(idle_alpha: float = 0.92) -> StyleBoxFlat:
	return style(Color(CREAM.r, CREAM.g, CREAM.b, idle_alpha), CREAM_BRIGHT, 34, 2, 5, 8, 0.16, 3.0)


static func circle_active(accent: Color = HONEY, bg: Color = HIGHLIGHT) -> StyleBoxFlat:
	var sb := style(bg, accent, 34, 3, 5, 0, 0.0, 0.0)
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.30)
	sb.shadow_size = 9
	sb.shadow_offset = Vector2.ZERO
	return sb


static func circle_locked() -> StyleBoxFlat:
	return style(Color(0.91, 0.89, 0.85, 0.78), Color(0.85, 0.82, 0.78, 0.88), 34, 1, 3, 3, 0.10, 2.0)


static func circle_hover() -> StyleBoxFlat:
	return style(Color(1.0, 0.98, 0.95, 0.98), Color.WHITE, 34, 2, 5, 10, 0.16, 3.0)


static func circle_pressed() -> StyleBoxFlat:
	return style(Color(0.95, 0.91, 0.86, 0.96), OUTLINE_VARIANT, 34, 2, 2, 3, 0.10, 2.0)


## 胶囊形主按钮（蜂蜜金）
static func primary_btn(radius: int = 22) -> StyleBoxFlat:
	return style(HONEY, Color(HIGHLIGHT.r, HIGHLIGHT.g, HIGHLIGHT.b, 0.85), radius, 2, 4, 5, 0.18, 3.0)


static func primary_btn_hover(radius: int = 22) -> StyleBoxFlat:
	return style(HONEY.lightened(0.08), CREAM_BRIGHT, radius, 2, 4, 7, 0.20, 3.0)


static func primary_btn_pressed(radius: int = 22) -> StyleBoxFlat:
	return style(HONEY.darkened(0.08), HONEY_DARK, radius, 2, 1, 2, 0.12, 2.0)


## 胶囊形次按钮（奶油浅底）
static func secondary_btn(radius: int = 22) -> StyleBoxFlat:
	return style(SURFACE, OUTLINE_VARIANT, radius, 1, 2, 2, 0.10, 2.0)


static func secondary_btn_hover(radius: int = 22) -> StyleBoxFlat:
	return style(SURFACE_LOW, OUTLINE, radius, 1, 2, 4, 0.14, 2.0)


static func secondary_btn_pressed(radius: int = 22) -> StyleBoxFlat:
	return style(HIGHLIGHT, OUTLINE, radius, 1, 1, 1, 0.08, 1.0)


static func destructive_btn(radius: int = 22) -> StyleBoxFlat:
	return style(ERROR, CREAM_BRIGHT, radius, 2, 4, 4, 0.16, 3.0)


static func destructive_btn_hover(radius: int = 22) -> StyleBoxFlat:
	return style(ERROR.lightened(0.08), CREAM_BRIGHT, radius, 2, 4, 6, 0.18, 3.0)


static func destructive_btn_pressed(radius: int = 22) -> StyleBoxFlat:
	return style(ERROR.darkened(0.10), ERROR_ON_CONTAINER, radius, 2, 1, 2, 0.10, 2.0)


## 模态暖棕遮罩（不死黑）
static func modal_backdrop() -> StyleBoxFlat:
	return style(Color(0.22, 0.17, 0.12, 0.46), Color(0, 0, 0, 0), 0, 0, 0, 0)


## 柔和小徽章 / 标签
static func tag(bg: Color, font_col: Color = INK, radius: int = 12) -> Dictionary:
	return {"bg": bg, "font": font_col, "radius": radius}


static func apply_primary_button(btn: Button, font_size: int = 17, radius: int = 22) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", font())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", ON_PRIMARY)
	btn.add_theme_color_override("font_hover_color", ON_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", ON_PRIMARY)
	btn.add_theme_color_override("font_focus_color", ON_PRIMARY)
	btn.add_theme_stylebox_override("normal", primary_btn(radius))
	btn.add_theme_stylebox_override("hover", primary_btn_hover(radius))
	btn.add_theme_stylebox_override("pressed", primary_btn_pressed(radius))
	add_press_bounce(btn, 0.94)


static func apply_secondary_button(btn: Button, font_size: int = 16, radius: int = 22, font_col: Color = INK) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", font())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", font_col)
	btn.add_theme_color_override("font_pressed_color", font_col)
	btn.add_theme_stylebox_override("normal", secondary_btn(radius))
	btn.add_theme_stylebox_override("hover", secondary_btn_hover(radius))
	btn.add_theme_stylebox_override("pressed", secondary_btn_pressed(radius))
	add_press_bounce(btn, 0.94)


static func apply_destructive_button(btn: Button, font_size: int = 17, radius: int = 22) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", font())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", ON_PRIMARY)
	btn.add_theme_color_override("font_hover_color", ON_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", ON_PRIMARY)
	btn.add_theme_stylebox_override("normal", destructive_btn(radius))
	btn.add_theme_stylebox_override("hover", destructive_btn_hover(radius))
	btn.add_theme_stylebox_override("pressed", destructive_btn_pressed(radius))


# ---- Icon lookup ----

## 优先读取绘本风矢量 SVG 图标（assets/icons/vector/），其次黏土 3D 图标，最后回退旧资源
static func icon_path(name: String, fallback: String = "") -> String:
	if not name.is_empty():
		var vec_path: String = "%s/%s.svg" % [VECTOR_ICON_DIR, name]
		if ResourceLoader.exists(vec_path):
			return vec_path
		var new_path: String = "%s/%s.png" % [ICON_DIR, name]
		if ResourceLoader.exists(new_path):
			return new_path
	if not fallback.is_empty() and ResourceLoader.exists(fallback):
		return fallback
	return "%s/%s.svg" % [VECTOR_ICON_DIR, name]


static func is_full_color_icon(tex: Texture2D) -> bool:
	if tex == null:
		return false
	return tex.resource_path.begins_with(VECTOR_ICON_DIR) or tex.resource_path.ends_with(".png")


static func load_icon(name: String, fallback: String = "") -> Texture2D:
	var path: String = icon_path(name, fallback)
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			return res as Texture2D
	return null


static func make_icon_rect(name: String, size: Vector2, fallback: String = "") -> TextureRect:
	var tr := TextureRect.new()
	tr.custom_minimum_size = size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex: Texture2D = load_icon(name, fallback)
	if tex != null:
		tr.texture = tex
	return tr


# ---- v2 组件工厂（StyleBoxFlat 纯色近似线性渐变 + 描边 + 柔和投影）----

## v2 弹窗主体：奶油底 + 奶油内高光描边 + 大圆角 + 暖棕柔光
static func v2_modal_panel(radius: int = 34) -> StyleBoxFlat:
	# v3：暖奶油亚麻毛玻璃（rgba(252,245,232,0.95) + 奶油内高光描边 + 暖棕柔阴影 0 6px 18px rgba(98,70,44,0.14)）
	return v3_style(Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.95), V3_BORDER, radius, 2, 5, 18)


static func rarity_color(rarity: String) -> Color:
	match rarity:
		"R":
			return RARITY_R
		"SR":
			return RARITY_SR
		"SSR":
			return RARITY_SSR
		_:
			return RARITY_N


static func rarity_badge_color(rarity: String) -> Color:
	match rarity:
		"R":
			return RARITY_R_BADGE
		"SR":
			return RARITY_SR_BADGE
		"SSR":
			return RARITY_SSR_BADGE
		_:
			return RARITY_N_BADGE


static func rarity_bg(rarity: String) -> Color:
	match rarity:
		"R":
			return RARITY_R_BG
		"SR":
			return RARITY_SR_BG
		"SSR":
			return RARITY_SSR_BG
		_:
			return RARITY_N_BG


static func rarity_soft(rarity: String) -> Color:
	match rarity:
		"R":
			return RARITY_R_SOFT
		"SR":
			return RARITY_SR_SOFT
		"SSR":
			return RARITY_SSR_SOFT
		_:
			return RARITY_N_SOFT


## RarityCard：四档稀有度礼盒卡（N/R/SR/SSR 描边宽度与外发光逐级增强）
static func rarity_card_style(rarity: String, hover: bool = false) -> StyleBoxFlat:
	var col: Color = rarity_color(rarity)
	var border_w: int = 2
	var shadow_sz: int = 7
	var shadow_alpha: float = 0.14
	var shadow_col: Color = SHADOW_WARM
	if rarity == "R":
		border_w = 2
		shadow_sz = 9
		shadow_alpha = 0.28
		shadow_col = col
	elif rarity == "SR":
		border_w = 3
		shadow_sz = 11
		shadow_alpha = 0.34
		shadow_col = col
	elif rarity == "SSR":
		border_w = 4
		shadow_sz = 13
		shadow_alpha = 0.46
		shadow_col = col
	if hover:
		shadow_sz += 4
		shadow_alpha = minf(0.55, shadow_alpha + 0.08)
	var bg: Color = rarity_bg(rarity)
	if hover:
		bg = bg.lightened(0.03)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = col
	sb.set_corner_radius_all(24)
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w + 3
	sb.shadow_color = Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_alpha)
	sb.shadow_size = shadow_sz
	sb.shadow_offset = Vector2(0.0, 4.0)
	return sb


## 礼盒卡背：奶油暖金底 + 奶油内高光描边 + 暖棕柔光
static func gift_back_style(hover: bool = false) -> StyleBoxFlat:
	var bg: Color = Color("#FBF1DF") if not hover else Color("#FFF6E6")
	return style(bg, CREAM_BRIGHT, 24, 2, 4, 12 if hover else 9, 0.18, 4.0)


## 未发现 / 空展位：低饱和米灰底 + 浅棕描边（近似虚线手账格）
static func dashed_card(radius: int = 24, bg: Color = Color(0.96, 0.93, 0.88, 0.72)) -> StyleBoxFlat:
	return style(bg, DASH_OUTLINE, radius, 2, 2, 0, 0.0, 0.0)


## 蜂蜜金黏土主按钮（上浅下深近似渐变 + 奶油内高光 + 暖金投影）
static func clay_primary(radius: int = 28) -> StyleBoxFlat:
	return style(HONEY_BTN, Color(CREAM_BRIGHT.r, CREAM_BRIGHT.g, CREAM_BRIGHT.b, 0.62), radius, 2, 4, 8, 0.28, 4.0)


static func clay_primary_hover(radius: int = 28) -> StyleBoxFlat:
	return style(HONEY_BTN_HOVER, CREAM_BRIGHT, radius, 2, 4, 10, 0.30, 4.0)


static func clay_primary_pressed(radius: int = 28) -> StyleBoxFlat:
	return style(HONEY_BTN_PRESSED, HONEY_DARK, radius, 2, 1, 3, 0.18, 2.0)


## 苔藓绿五连抽按钮（上浅下深近似渐变 + 奶油内高光 + 苔藓投影）
static func clay_green(radius: int = 28) -> StyleBoxFlat:
	return style(LEAF_BTN, Color(CREAM_BRIGHT.r, CREAM_BRIGHT.g, CREAM_BRIGHT.b, 0.45), radius, 2, 4, 8, 0.26, 4.0)


static func clay_green_hover(radius: int = 28) -> StyleBoxFlat:
	return style(LEAF_BTN_HOVER, Color(CREAM_BRIGHT.r, CREAM_BRIGHT.g, CREAM_BRIGHT.b, 0.6), radius, 2, 4, 10, 0.30, 4.0)


static func clay_green_pressed(radius: int = 28) -> StyleBoxFlat:
	return style(LEAF_BTN_PRESSED, LEAF_DARK, radius, 2, 1, 3, 0.18, 2.0)


## 奶油胶囊次按钮 / 禁用态
static func clay_secondary(radius: int = 28) -> StyleBoxFlat:
	return style(CREAM_BRIGHT, OUTLINE_VARIANT, radius, 2, 3, 6, 0.14, 3.0)


static func clay_secondary_hover(radius: int = 28) -> StyleBoxFlat:
	return style(SURFACE_LOWEST, OUTLINE, radius, 2, 3, 8, 0.16, 3.0)


static func clay_secondary_pressed(radius: int = 28) -> StyleBoxFlat:
	return style(HIGHLIGHT, OUTLINE, radius, 2, 1, 2, 0.10, 1.0)


static func clay_disabled(radius: int = 28) -> StyleBoxFlat:
	return style(SURFACE_HIGH, Color(0, 0, 0, 0), radius, 0, 1, 0, 0.0, 0.0)


static func apply_clay_primary(btn: Button, font_size: int = 17, radius: int = 28, font_col: Color = INK) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", font_bold())
	btn.add_theme_font_size_override("font_size", font_size)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(key, font_col)
	btn.add_theme_stylebox_override("normal", clay_primary(radius))
	btn.add_theme_stylebox_override("hover", clay_primary_hover(radius))
	btn.add_theme_stylebox_override("pressed", clay_primary_pressed(radius))
	btn.add_theme_stylebox_override("disabled", clay_disabled(radius))
	add_press_bounce(btn, 0.94)


static func apply_clay_green(btn: Button, font_size: int = 17, radius: int = 28) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", font_bold())
	btn.add_theme_font_size_override("font_size", font_size)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(key, ON_LEAF_BTN)
	btn.add_theme_stylebox_override("normal", clay_green(radius))
	btn.add_theme_stylebox_override("hover", clay_green_hover(radius))
	btn.add_theme_stylebox_override("pressed", clay_green_pressed(radius))
	btn.add_theme_stylebox_override("disabled", clay_disabled(radius))
	add_press_bounce(btn, 0.94)


static func apply_clay_secondary(btn: Button, font_size: int = 16, radius: int = 28, font_col: Color = INK) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", font_bold())
	btn.add_theme_font_size_override("font_size", font_size)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(key, font_col)
	btn.add_theme_stylebox_override("normal", clay_secondary(radius))
	btn.add_theme_stylebox_override("hover", clay_secondary_hover(radius))
	btn.add_theme_stylebox_override("pressed", clay_secondary_pressed(radius))
	btn.add_theme_stylebox_override("disabled", clay_disabled(radius))
	add_press_bounce(btn, 0.94)


## 圆角小胶囊标签：返回 PanelContainer，内部第一个子节点是 Label（可用 pill_text() 取回）
static func pill(
	text: String,
	bg: Color,
	font_col: Color,
	font_size: int = 12,
	border: Color = Color(0, 0, 0, 0),
	border_w: int = 0,
	pad_h: int = 10,
	pad_v: int = 3,
	bold: bool = true
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", style(bg, border, 999, border_w, 0, 0, 0.0, 0.0))
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", pad_h)
	pad.add_theme_constant_override("margin_right", pad_h)
	pad.add_theme_constant_override("margin_top", pad_v)
	pad.add_theme_constant_override("margin_bottom", pad_v)
	panel.add_child(pad)
	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", font_bold() if bold else font())
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", font_col)
	pad.add_child(lbl)
	return panel


static func pill_text(panel: PanelContainer) -> Label:
	if panel == null or panel.get_child_count() == 0:
		return null
	var pad: Node = panel.get_child(0)
	if pad.get_child_count() == 0:
		return null
	return pad.get_child(0) as Label


static func set_pill_text(panel: PanelContainer, text: String) -> void:
	var lbl: Label = pill_text(panel)
	if lbl != null:
		lbl.text = text


## 小圆点（进度点 / 图例点）
static func make_dot(diameter: float, bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0) -> Panel:
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(diameter, diameter)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override("panel", style(bg, border, int(ceil(diameter * 0.5)), border_w, 0, 0, 0.0, 0.0))
	return dot


static func set_dot_style(dot: Panel, bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0) -> void:
	if dot == null:
		return
	var r: int = int(ceil(dot.custom_minimum_size.x * 0.5))
	dot.add_theme_stylebox_override("panel", style(bg, border, r, border_w, 0, 0, 0.0, 0.0))


## 纸胶带装饰条（半透明蜂蜜金 / 苔藓绿）
static func washi_tape(col: Color, w: float, h: float) -> Panel:
	var tape := Panel.new()
	tape.custom_minimum_size = Vector2(w, h)
	tape.size = Vector2(w, h)
	tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tape.add_theme_stylebox_override("panel", style(Color(col.r, col.g, col.b, 0.5), Color(0, 0, 0, 0), 4, 0, 0, 3, 0.10, 2.0))
	return tape


## 圆形图标底托（礼盒/图鉴/补给卡中的柔和圆徽）
static func icon_bubble(size: float, bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(size, size)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", style(bg, border, int(ceil(size * 0.5)), border_w, 0, 3, 0.12, 2.0))
	return p


# ============================================================
# v3 暖奶油亚麻毛玻璃 Design Tokens & 粘土图标 / 微动效工具
# （对齐 docs/ui_redesign/stitch_v3 与用户 6 条重构规范）
# ============================================================

const V3_INK: Color = Color("#5B4231")
const V3_INK_SOFT: Color = Color("#917863")
const V3_PANEL: Color = Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.74)
const V3_PANEL_STRONG: Color = Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.92)
const V3_BORDER: Color = Color(255.0 / 255.0, 250.0 / 255.0, 240.0 / 255.0, 0.85)
const V3_SHADOW: Color = Color(98.0 / 255.0, 70.0 / 255.0, 44.0 / 255.0, 0.14)
const CLAY_STROKE: Color = Color("#5B4231")
const CLAY_MOSS: Color = Color("#8CB37D")
const CLAY_MOSS_L: Color = Color("#BFD9A8")
const CLAY_HONEY: Color = Color("#EBB356")
const CLAY_HONEY_L: Color = Color("#F5D9A0")
const CLAY_TERRA: Color = Color("#DF8E78")
const CLAY_TERRA_L: Color = Color("#F4C3B3")
const CLAY_BLUE: Color = Color("#86BBD8")
const CLAY_BLUE_L: Color = Color("#BBDCEA")
const CLAY_LILAC: Color = Color("#B89FD4")
const CLAY_LILAC_L: Color = Color("#D6C6EA")
const CLAY_DIR: String = "res://assets/icons/clay"


## v3 暖棕柔阴影样式工厂（0 6px 18px rgba(98,70,44,0.14) + 1.5px 奶油高光描边）
static func v3_style(
	bg: Color = V3_PANEL,
	border: Color = V3_BORDER,
	radius: int = 28,
	border_w: int = 2,
	bottom_bevel: int = 0,
	shadow_sz: int = 14
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_corner_radius_all(radius)
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = maxi(border_w, bottom_bevel)
	if shadow_sz > 0:
		sb.shadow_color = V3_SHADOW
		sb.shadow_size = shadow_sz
		sb.shadow_offset = Vector2(0.0, 6.0)
	return sb


static func v3_panel(radius: int = 28, strong: bool = false, shadow_sz: int = 14) -> StyleBoxFlat:
	return v3_style(V3_PANEL_STRONG if strong else V3_PANEL, V3_BORDER, radius, 2, 0, shadow_sz)


static func v3_circle(alpha: float = 0.74, shadow_sz: int = 8) -> StyleBoxFlat:
	return v3_style(Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, alpha), V3_BORDER, 999, 2, 0, shadow_sz)


static func v3_circle_hover() -> StyleBoxFlat:
	return v3_style(Color(252.0 / 255.0, 245.0 / 255.0, 232.0 / 255.0, 0.92), Color(1, 1, 1, 0.95), 999, 2, 0, 10)


static func v3_circle_pressed() -> StyleBoxFlat:
	return v3_style(HIGHLIGHT, V3_BORDER, 999, 2, 0, 4)


## 加载 v3 粘土 SVG 图标（assets/icons/clay/<name>.svg）
static func load_clay_icon(name: String, fallback: String = "") -> Texture2D:
	var path: String = "%s/%s.svg" % [CLAY_DIR, name]
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			return res as Texture2D
	if not fallback.is_empty():
		return load_icon(fallback)
	return null


static func clay_icon(name: String, size: float, fallback: String = "") -> TextureRect:
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(size, size)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex: Texture2D = load_clay_icon(name, fallback)
	if tex != null:
		tr.texture = tex
	return tr


## 物品粘土图标（clay_item_<item_id>）
static func clay_item_icon(item_id: String, size: float) -> TextureRect:
	return clay_icon("clay_item_%s" % item_id, size)


## Q 弹按压缩放（scale 0.92 → 1.0 回弹）。只用于未被选中态 scale 占用的按钮。
static func add_press_bounce(btn: BaseButton, pressed_scale: float = 0.92) -> void:
	if btn == null:
		return
	btn.button_down.connect(func() -> void:
		if btn.has_meta("bounce_tween"):
			var old_t: Variant = btn.get_meta("bounce_tween")
			if old_t is Tween and (old_t as Tween).is_valid():
				(old_t as Tween).kill()
		btn.pivot_offset = btn.size * 0.5
		var tw: Tween = btn.create_tween()
		tw.tween_property(btn, "scale", Vector2(pressed_scale, pressed_scale), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		btn.set_meta("bounce_tween", tw)
	)
	btn.button_up.connect(func() -> void:
		if btn.has_meta("bounce_tween"):
			var old_t: Variant = btn.get_meta("bounce_tween")
			if old_t is Tween and (old_t as Tween).is_valid():
				(old_t as Tween).kill()
		btn.pivot_offset = btn.size * 0.5
		var tw: Tween = btn.create_tween()
		tw.tween_property(btn, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		btn.set_meta("bounce_tween", tw)
	)


## 面板淡入 + 轻微上移（8px）弹出
static func v3_pop_in(ctrl: Control, offset_y: float = 8.0, dur: float = 0.2) -> void:
	if ctrl == null:
		return
	if ctrl.has_meta("v3_base_y"):
		ctrl.position.y = float(ctrl.get_meta("v3_base_y"))
	ctrl.visible = true
	ctrl.modulate = Color(1, 1, 1, 0)
	var base_y: float = ctrl.position.y
	ctrl.set_meta("v3_base_y", base_y)
	ctrl.position.y = base_y + offset_y
	var tw: Tween = ctrl.create_tween().set_parallel(true)
	tw.tween_property(ctrl, "modulate:a", 1.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "position:y", base_y, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## 面板淡出 + 轻微上移后隐藏
static func v3_fade_out(ctrl: Control, offset_y: float = 6.0, dur: float = 0.14) -> void:
	if ctrl == null or not ctrl.visible:
		return
	var base_y: float = float(ctrl.get_meta("v3_base_y")) if ctrl.has_meta("v3_base_y") else ctrl.position.y
	var tw: Tween = ctrl.create_tween().set_parallel(true)
	tw.tween_property(ctrl, "modulate:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(ctrl, "position:y", base_y - offset_y, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		if ctrl != null:
			ctrl.visible = false
			ctrl.position.y = base_y
			ctrl.modulate = Color(1, 1, 1, 1)
	)


## v3 文本标签快捷工厂
static func v3_label(text: String, size: int = 14, col: Color = V3_INK, bold: bool = false) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", font_bold() if bold else font())
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	return lbl


# ============================================================
# 移动端全面屏 / 异形屏安全区与触摸平台适配工具
# ============================================================

static var desktop_top_inset: float = 0.0


static func is_mobile_touch() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")


## 计算 Android/iOS 刘海、挖孔状态栏与底部手势条映射到 CanvasLayer 逻辑坐标的安全边距
static func get_safe_insets(viewport: Viewport) -> Dictionary:
	var top_in: float = 0.0
	var bottom_in: float = 0.0
	var left_in: float = 0.0
	var right_in: float = 0.0

	var vp_size: Vector2 = Vector2(720.0, 1280.0)
	if viewport != null:
		vp_size = viewport.get_visible_rect().size
		if vp_size.x <= 1.0 or vp_size.y <= 1.0:
			vp_size = Vector2(720.0, 1280.0)

	if DisplayServer.get_name() != "headless":
		var win_sz: Vector2i = DisplayServer.window_get_size()
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		if win_sz.x > 0 and win_sz.y > 0 and safe.size.x > 0 and safe.size.y > 0:
			var sx: float = vp_size.x / float(win_sz.x)
			var sy: float = vp_size.y / float(win_sz.y)
			left_in = maxf(0.0, float(safe.position.x) * sx)
			top_in = maxf(0.0, float(safe.position.y) * sy)
			right_in = maxf(0.0, float(win_sz.x - (safe.position.x + safe.size.x)) * sx)
			bottom_in = maxf(0.0, float(win_sz.y - (safe.position.y + safe.size.y)) * sy)

	var aspect: float = vp_size.x / maxf(1.0, vp_size.y)
	# 真机移动端或 19.5:9 / 20:9 / 21:9 全面屏保底留出顶部状态栏/挖孔与底部圆角手势条呼吸空间
	if is_mobile_touch():
		top_in = maxf(top_in, 34.0)
		bottom_in = maxf(bottom_in, 22.0)
	elif aspect < 0.52:
		top_in = maxf(top_in, 28.0)
		bottom_in = maxf(bottom_in, 16.0)

	if desktop_top_inset > 0.0:
		top_in = maxf(top_in, desktop_top_inset)

	# 防止异常设备返回极端值挤垮布局
	top_in = clampf(top_in, 0.0, 120.0)
	bottom_in = clampf(bottom_in, 0.0, 72.0)
	left_in = clampf(left_in, 0.0, 48.0)
	right_in = clampf(right_in, 0.0, 48.0)

	return {
		"top": top_in,
		"bottom": bottom_in,
		"left": left_in,
		"right": right_in,
	}


## 按当前屏幕安全区收敛弹窗卡片最大尺寸，避免在窄屏/异形屏溢出
static func clamp_modal_size(viewport: Viewport, ideal: Vector2) -> Vector2:
	var vp_size: Vector2 = viewport.get_visible_rect().size if viewport != null else Vector2(720.0, 1280.0)
	var insets: Dictionary = get_safe_insets(viewport)
	var max_w: float = maxf(320.0, vp_size.x - float(insets["left"]) - float(insets["right"]) - 28.0)
	var max_h: float = maxf(360.0, vp_size.y - float(insets["top"]) - float(insets["bottom"]) - 40.0)
	return Vector2(
		minf(ideal.x, max_w) if ideal.x > 0.0 else 0.0,
		minf(ideal.y, max_h) if ideal.y > 0.0 else 0.0
	)
