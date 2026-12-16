class_name UITheme
extends RefCounted

static var _cached_theme: Theme = null


static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme

	var t := Theme.new()

	# PanelContainer style
	var panel_sb := _make_box(Color(0.06, 0.08, 0.14, 0.92), Color(0.30, 0.72, 0.94, 0.88), 2, 8)
	panel_sb.content_margin_left = 10
	panel_sb.content_margin_right = 10
	panel_sb.content_margin_top = 8
	panel_sb.content_margin_bottom = 8
	t.set_stylebox("panel", "PanelContainer", panel_sb)

	# Button styles
	var btn_normal := _make_box(Color(0.11, 0.15, 0.25, 0.95), Color(0.28, 0.62, 0.84, 0.8), 1, 5)
	_set_padding(btn_normal, 12, 7)
	var btn_hover := _make_box(Color(0.16, 0.25, 0.40, 1.0), Color(0.45, 0.86, 1.0, 1.0), 2, 5)
	_set_padding(btn_hover, 12, 7)
	var btn_pressed := _make_box(Color(0.08, 0.12, 0.20, 1.0), Color(0.98, 0.86, 0.45, 1.0), 2, 5)
	_set_padding(btn_pressed, 12, 7)
	var btn_disabled := _make_box(Color(0.08, 0.09, 0.14, 0.6), Color(0.25, 0.30, 0.40, 0.4), 1, 5)
	_set_padding(btn_disabled, 12, 7)

	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("focus", "Button", btn_hover)
	t.set_stylebox("disabled", "Button", btn_disabled)
	t.set_color("font_color", "Button", Color(0.92, 0.96, 1.0, 1.0))
	t.set_color("font_hover_color", "Button", Color(1.0, 0.96, 0.78, 1.0))
	t.set_color("font_pressed_color", "Button", Color(1.0, 0.88, 0.45, 1.0))
	t.set_color("font_disabled_color", "Button", Color(0.50, 0.56, 0.65, 0.65))

	# HSlider styles
	var slider_bg := _make_box(Color(0.12, 0.15, 0.22, 0.95), Color(0.25, 0.45, 0.65, 0.8), 1, 4)
	slider_bg.content_margin_top = 4
	slider_bg.content_margin_bottom = 4
	var slider_fill := _make_box(Color(0.24, 0.72, 0.96, 1.0), Color(0.45, 0.88, 1.0, 1.0), 0, 4)
	t.set_stylebox("slider", "HSlider", slider_bg)
	t.set_stylebox("grabber_area", "HSlider", slider_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)

	# Label defaults
	t.set_color("font_color", "Label", Color(0.92, 0.95, 1.0, 1.0))

	_cached_theme = t
	return _cached_theme


static func _make_box(bg: Color, border: Color, border_w: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	return sb


static func _set_padding(sb: StyleBoxFlat, h: int, v: int) -> void:
	sb.content_margin_left = h
	sb.content_margin_right = h
	sb.content_margin_top = v
	sb.content_margin_bottom = v
