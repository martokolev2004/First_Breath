class_name UITheme
extends RefCounted
## Shared look for every interface. Distinct styles: controls are amber in [brackets],
## warnings are red AND prefixed with "WARNING", environment readings are cyan AND
## prefixed with "READING". Urgency is never shown by colour alone.

const COPPER := Color(0.82, 0.52, 0.28)
const AMBER := Color(1.0, 0.76, 0.35)
const CYAN := Color(0.55, 0.92, 1.0)
const WARN := Color(1.0, 0.45, 0.35)
const IVORY := Color(0.95, 0.91, 0.84)
const DIM := Color(0.68, 0.64, 0.6)
const GOOD := Color(0.55, 1.0, 0.65)


static func panel_style(alpha := 0.86, border := COPPER, radius := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.06, 0.055, 0.06, alpha)
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(12)
	return s


static func make() -> Theme:
	var t := Theme.new()
	t.default_font_size = 17
	t.set_stylebox("panel", "PanelContainer", panel_style())
	t.set_stylebox("panel", "Panel", panel_style())
	t.set_color("font_color", "Label", IVORY)
	var normal := panel_style(0.9, Color(0.45, 0.3, 0.2), 4)
	normal.set_content_margin_all(8)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	var hover := normal.duplicate()
	hover.border_color = AMBER
	hover.bg_color = Color(0.16, 0.11, 0.08, 0.95)
	var pressed := hover.duplicate()
	pressed.bg_color = Color(0.3, 0.18, 0.1, 0.95)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.08, 0.08, 0.08, 0.7)
	disabled.border_color = Color(0.25, 0.25, 0.25)
	var focus := hover.duplicate()
	focus.bg_color = Color(0, 0, 0, 0)
	focus.border_color = AMBER
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", IVORY)
	t.set_color("font_hover_color", "Button", AMBER)
	t.set_color("font_focus_color", "Button", AMBER)
	t.set_color("font_pressed_color", "Button", AMBER)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.43, 0.4))
	t.set_color("font_color", "CheckBox", IVORY)
	t.set_color("font_hover_color", "CheckBox", AMBER)
	t.set_color("font_focus_color", "CheckBox", AMBER)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.15, 0.13, 0.12)
	bar_bg.set_corner_radius_all(3)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.55, 0.9, 0.7)
	bar_fill.set_corner_radius_all(3)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	t.set_color("font_color", "ProgressBar", IVORY)
	var le := panel_style(0.95, Color(0.45, 0.3, 0.2), 4)
	le.set_content_margin_all(6)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", le)
	t.set_color("default_color", "RichTextLabel", IVORY)
	return t


static func label(text: String, size := 17, color := IVORY) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func title(text: String, size := 26) -> Label:
	var l := label(text, size, AMBER)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 4)
	return l


static func button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 40)
	b.pressed.connect(func() -> void:
		Audio.play("ui_click")
		cb.call())
	return b


static func wrap_label(text: String, size := 17, color := IVORY, width := 400.0) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	return l
