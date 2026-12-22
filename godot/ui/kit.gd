class_name Kit
extends RefCounted
## Shared look of the interface: palette, theme, texture cache, small widget builders and the dice-number tuning.
## Every screen component builds its nodes with these helpers so the game looks the same everywhere.

const C_PARCH := Color("#F1E3C6")
const C_PARCH_DARK := Color("#E2CFA5")
const C_INK := Color("#3B2A1A")
const C_WOOD := Color("#6B4426")
const C_STONE := Color("#8A8580")
const C_MUTED := Color("#6E655C")
const C_TORCH := Color("#FFB347")
const C_GLOW := Color("#B86E00")
const C_CURSE := Color("#8E44AD")
const C_GOLD := Color("#E2B33C")
const C_RED := Color("#B5442C")
const C_OK := Color("#4E8A3E")
const DIE_COLORS := {4: Color("#2A9D8F"), 6: Color("#C0392B"), 8: Color("#2E5EAA"), 10: Color("#7D3C98")}
const KIND_TAGS := {"mirror": " Mirror", "safe": " Safe", "golden": " Gold", "loaded": " Loaded"}
const A := "res://assets/"
## Smallest font size any label may use before text scaling (phones shrink the 720 px layout to about 55%).
const MIN_FONT := 17

## Text size multiplier from the settings (Normal 1.0, Large 1.15, Extra large 1.3).
static var text_scale := 1.0
static var _tex_cache := {}

static func box(bg: Color, radius: int = 8, border: Color = C_INK, bw: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

## Loads an asset if present (missing art falls back to the plain look).
static func tex(rel: String) -> Texture2D:
	if not _tex_cache.has(rel):
		var path := A + rel
		_tex_cache[rel] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[rel]

static func tbox(rel: String, margin: int, content: int, mod: Color = Color.WHITE) -> StyleBoxTexture:
	var t := tex(rel)
	if t == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = margin
	sb.texture_margin_right = margin
	sb.texture_margin_top = margin
	sb.texture_margin_bottom = margin
	sb.content_margin_left = content
	sb.content_margin_right = content
	sb.content_margin_top = content * 0.6
	sb.content_margin_bottom = content * 0.6
	sb.modulate_color = mod
	return sb

## Default font with a Chinese fallback (a subset of Noto Sans SC built by the fonts workflow).
static func font() -> Font:
	var path := "res://assets/fonts/NotoSansSC-subset.ttf"
	if not ResourceLoader.exists(path):
		return null
	var base: Font = ThemeDB.fallback_font.duplicate()
	base.fallbacks = [load(path)]
	return base

static func fs(size: int) -> int:
	return int(round(maxi(size, MIN_FONT) * text_scale))

static func make_theme() -> Theme:
	var th := Theme.new()
	var fnt := font()
	if fnt != null:
		th.default_font = fnt
	th.default_font_size = fs(22)
	th.set_color("font_color", "Label", C_INK)
	th.set_stylebox("normal", "Button", box(C_WOOD))
	th.set_stylebox("hover", "Button", box(C_WOOD.lightened(0.15)))
	th.set_stylebox("pressed", "Button", box(C_WOOD.darkened(0.2)))
	th.set_stylebox("disabled", "Button", box(C_STONE.lightened(0.3)))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		th.set_color(c, "Button", C_PARCH)
	th.set_color("font_disabled_color", "Button", C_PARCH.darkened(0.15))
	th.set_stylebox("normal", "LineEdit", box(Color.WHITE, 6, C_WOOD, 2))
	th.set_color("font_color", "LineEdit", C_INK)
	th.set_stylebox("normal", "OptionButton", box(C_WOOD))
	th.set_stylebox("hover", "OptionButton", box(C_WOOD.lightened(0.15)))
	th.set_stylebox("pressed", "OptionButton", box(C_WOOD.darkened(0.2)))
	th.set_stylebox("focus", "OptionButton", StyleBoxEmpty.new())
	th.set_color("font_color", "OptionButton", C_PARCH)
	th.set_color("font_hover_color", "OptionButton", C_PARCH)
	th.set_stylebox("panel", "PanelContainer", box(C_PARCH_DARK, 12, C_WOOD, 2))
	th.set_constant("icon_max_width", "OptionButton", 32)
	th.set_constant("icon_max_width", "PopupMenu", 32)
	th.set_font_size("font_size", "PopupMenu", fs(22))
	var parch := tbox("ui/parchment_panel.svg", 32, 22)
	if parch != null:
		th.set_stylebox("panel", "PanelContainer", parch)
	var wood := tbox("ui/wood_bar.svg", 22, 18)
	if wood != null:
		th.set_stylebox("normal", "Button", wood)
		th.set_stylebox("hover", "Button", tbox("ui/wood_bar.svg", 22, 18, Color(1.15, 1.1, 1.0)))
		th.set_stylebox("pressed", "Button", tbox("ui/wood_bar.svg", 22, 18, Color(0.8, 0.75, 0.7)))
		th.set_stylebox("disabled", "Button", tbox("ui/wood_bar.svg", 22, 18, Color(0.75, 0.75, 0.75, 0.55)))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
			th.set_color(c, "Button", C_PARCH)
		th.set_color("font_outline_color", "Button", C_INK)
		th.set_constant("outline_size", "Button", 4)
	return th

static func layer(t: Texture2D, px: int) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func img(rel: String, px: int) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(rel)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	return r

## Character portrait: class layer stacked on the race body (same 256 px template); falls back to older art.
static func portrait(race: String, cls: String, px: int) -> Control:
	var body_t := tex("characters/race_%s.svg" % race)
	if body_t == null:
		var old := tex("characters/pet_%s.svg" % Rules.LEGACY_PORTRAIT.get(race, race))
		if old == null:
			var l := Control.new()
			l.custom_minimum_size = Vector2(1, 1)
			return l
		return layer(old, px)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(px, px)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := layer(body_t, px)
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(b)
	var ct := tex("characters/class_%s.svg" % cls)
	if ct != null:
		var c := layer(ct, px)
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		holder.add_child(c)
	return holder

static func lbl(text: String, size: int = 22, color: Color = C_INK) -> Label:
	var l := Label.new()
	l.text = Lang.t(text)
	l.add_theme_font_size_override("font_size", fs(size))
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

## Buttons in rows keep one line (rows are HFlowContainers that wrap whole buttons onto a new line);
## full-width buttons in a column wrap their text instead (see wrap_wide).
static func btn(text: String, cb: Callable, disabled: bool = false) -> Button:
	var b := Button.new()
	b.text = Lang.t(text)
	b.disabled = disabled
	b.add_theme_font_size_override("font_size", fs(22))
	b.pressed.connect(cb)
	return b

## A row that wraps onto a new line instead of widening the screen.
static func row_wrap() -> HFlowContainer:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 10)
	r.add_theme_constant_override("v_separation", 8)
	return r

static func row() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	return r

static func option(items: Array, selected: int, cb: Callable) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.select(selected)
	o.fit_to_longest_item = false
	o.clip_text = true
	o.add_theme_font_size_override("font_size", fs(20))
	o.item_selected.connect(cb)
	return o

static func pet_name(pet: String) -> String:
	return Lang.t(Rules.PET_NAMES.get(pet, pet))

static func hero(q: PlayerState) -> String:
	return Lang.f("HERO_TITLE", [Lang.t(Rules.PET_NAMES.get(q.pet, q.pet)), Lang.t(Rules.CLASS_NAMES.get(q.cls, ""))]).strip_edges()

# ---------- dice number position (tuned by Eddie with the dev tuner) ----------

## [x offset, y offset, font size] per die type. Tuned 2026-10-30: d4=0,6,40;d6=1,0,39;d8=0,0,40;d10=0,-3,40
const DIE_TUNE_DEFAULT := {4: [0, 6, 40], 6: [1, 0, 39], 8: [0, 0, 40], 10: [0, -3, 40]}
const TUNE_PATH := "user://dice_tune.cfg"
static var die_tune := {}

static func tune_for(f: int) -> Array:
	if die_tune.is_empty():
		die_tune = DIE_TUNE_DEFAULT.duplicate(true)
		var cf := ConfigFile.new()
		if cf.load(TUNE_PATH) == OK:
			for k in die_tune:
				die_tune[k] = cf.get_value("dice", "d%d" % k, die_tune[k])
	return die_tune.get(f, [0, 0, 40])

static func set_tune(f: int, values: Array) -> void:
	tune_for(f)
	die_tune[f] = values
	_save_tune()

static func reset_tune() -> void:
	die_tune = DIE_TUNE_DEFAULT.duplicate(true)
	_save_tune()

static func _save_tune() -> void:
	var cf := ConfigFile.new()
	for kk in die_tune:
		cf.set_value("dice", "d%d" % kk, die_tune[kk])
	cf.save(TUNE_PATH)

static func tune_code() -> String:
	var parts := []
	for k in [4, 6, 8, 10]:
		var t := tune_for(k)
		parts.append("d%d=%d,%d,%d" % [k, t[0], t[1], t[2]])
	return ";".join(PackedStringArray(parts))

## Applies the tuned number position/size to a die button that uses the gem stylebox.
static func style_die_number(b: Button, sb: StyleBox, f: int, scale_k: float = 1.0) -> void:
	var t := tune_for(f)
	if sb is StyleBoxTexture:
		sb.content_margin_left = maxi(0, 2 * int(t[0])) * scale_k
		sb.content_margin_right = maxi(0, -2 * int(t[0])) * scale_k
		sb.content_margin_top = maxi(0, 2 * int(t[1])) * scale_k
		sb.content_margin_bottom = maxi(0, -2 * int(t[1])) * scale_k
	b.add_theme_font_size_override("font_size", int(t[2] * scale_k))

## Gem look for a die button (used by the dice tray and the tuner).
static func paint_die(b: Button, f: int, grey: bool = false, scale_k: float = 1.0) -> StyleBox:
	var gem := tbox("dice/gem_d%d.svg" % f, 0, 0, Color(0.55, 0.55, 0.55) if grey else Color.WHITE)
	var sb: StyleBox = gem if gem != null else box(C_STONE if grey else DIE_COLORS.get(f, C_WOOD), 12)
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	b.add_theme_color_override("font_outline_color", C_INK)
	b.add_theme_constant_override("outline_size", int(6 * scale_k))
	style_die_number(b, sb, f, scale_k)
	return sb

## A button that is the full width of a column wraps its text onto more lines instead of widening the
## screen. In a row, wrapping would squeeze it into a thin bar, so row buttons are left alone.
static func wrap_wide(n: Node) -> void:
	if n is Button and not (n is OptionButton) and n.get_parent() is VBoxContainer:
		(n as Button).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
