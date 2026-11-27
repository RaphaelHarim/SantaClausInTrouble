class_name UiTheme
extends RefCounted
## Identidade visual da interface: azul-noite profundo, dourado quente e
## vermelho natalino, cantos arredondados. Gerado em código para manter um
## único ponto de verdade (cores/espaçamentos) reutilizado por todos os menus.

const NIGHT := Color(0.055, 0.07, 0.16, 0.94)
const NIGHT_LIGHT := Color(0.1, 0.13, 0.27, 0.96)
const GOLD := Color(0.98, 0.8, 0.45)
const CREAM := Color(0.98, 0.95, 0.88)
const MUTED := Color(0.7, 0.74, 0.86)
const RED := Color(0.72, 0.1, 0.13)
const RED_DARK := Color(0.5, 0.06, 0.09)

static var _cached: Theme


static func get_theme() -> Theme:
	if _cached:
		return _cached
	var t := Theme.new()
	t.default_font_size = 26

	t.set_stylebox("panel", "PanelContainer", _box(NIGHT, GOLD.darkened(0.25), 2, 22, 28))
	t.set_stylebox("panel", "Panel", _box(NIGHT, GOLD.darkened(0.25), 2, 22, 0))

	t.set_stylebox("normal", "Button", _box(NIGHT_LIGHT, Color(1, 1, 1, 0.08), 1, 14, 14))
	t.set_stylebox("hover", "Button", _box(RED_DARK, GOLD.darkened(0.2), 2, 14, 14))
	t.set_stylebox("pressed", "Button", _box(RED, GOLD, 2, 14, 14))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), GOLD, 3, 14, 14))
	t.set_stylebox("disabled", "Button", _box(Color(0.1, 0.1, 0.15, 0.6), Color(1, 1, 1, 0.05), 1, 14, 14))
	t.set_color("font_color", "Button", CREAM)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_font_size("font_size", "Button", 28)

	t.set_color("font_color", "Label", CREAM)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.55))
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 2)

	t.set_type_variation("TitleLabel", "Label")
	t.set_color("font_color", "TitleLabel", GOLD)
	t.set_font_size("font_size", "TitleLabel", 56)

	t.set_type_variation("HintLabel", "Label")
	t.set_color("font_color", "HintLabel", MUTED)
	t.set_font_size("font_size", "HintLabel", 20)

	t.set_constant("separation", "VBoxContainer", 14)
	t.set_constant("separation", "HBoxContainer", 14)
	_cached = t
	return t


static func _box(bg: Color, border: Color, border_w: int, radius: int, margin: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin + 10
	s.content_margin_right = margin + 10
	s.content_margin_top = margin
	s.content_margin_bottom = margin
	s.anti_aliasing = true
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 8 if margin > 0 else 0
	return s
