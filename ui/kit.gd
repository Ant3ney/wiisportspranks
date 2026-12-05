class_name UiKit
extends RefCounted

enum Action { OUTLINE, PRIMARY, DANGER, CONFIRM }

const INK := Color("#10264a")
const MUTED := Color("#475e7d")
const BLUE := Color("#174fda")
const BLUE_DARK := Color("#1641a9")
const SKY := Color("#eaf5ff")
const LINE := Color("#c8ddfa")
const SUN := Color("#ffdf52")
const GREEN := Color("#126647")
const RED := Color("#ab302d")
const DISPLAY := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const BODY := preload("res://assets/fonts/DMSans.ttf")
const CAM_ICON := preload("res://assets/camera-icon.png")
const THUMB := preload("res://assets/slider-thumb.png")

static var _strong_font: FontVariation


static func font_bold() -> Font:
	if _strong_font == null:
		_strong_font = FontVariation.new()
		_strong_font.base_font = BODY
		_strong_font.variation_opentype = {"wght": 700}
	return _strong_font


static func label(copy: String, font_size: int, color := INK, font: Font = BODY) -> Label:
	var text := Label.new()
	text.text = copy
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_font_override("font", font)
	text.add_theme_font_size_override("font_size", font_size)
	text.add_theme_color_override("font_color", color)
	return text


static func action(copy: String, style := Action.OUTLINE, height := 54) -> Button:
	var button := Button.new()
	button.name = copy.to_pascal_case()
	button.text = copy
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y = height
	button.add_theme_font_override("font", font_bold())
	button.add_theme_font_size_override("font_size", 21)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_focus_color", INK)
	button.add_theme_color_override("font_disabled_color", MUTED)
	_style_button(button, style)
	return button


static func box_style(fill: Color, radius: int, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = border
	if border.a > 0.0:
		style.set_border_width_all(2)
	return style


static func margin(insets: Vector4) -> MarginContainer:
	var result := MarginContainer.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_constant_override("margin_left", int(insets.x))
	result.add_theme_constant_override("margin_top", int(insets.y))
	result.add_theme_constant_override("margin_right", int(insets.z))
	result.add_theme_constant_override("margin_bottom", int(insets.w))
	return result


static func column(separation: int) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_constant_override("separation", separation)
	return result


static func row(separation: int) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_constant_override("separation", separation)
	return result


static func stretch() -> Control:
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return spacer


static func rule() -> ColorRect:
	var line := ColorRect.new()
	line.color = LINE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size.y = 2
	return line


static func pill(copy: String, color: Color, fill: Color, text_size := 16) -> PanelContainer:
	var result := PanelContainer.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := box_style(fill, 14)
	style.content_margin_left = 11
	style.content_margin_right = 11
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	result.add_theme_stylebox_override("panel", style)
	var caption := label(copy, text_size, color, font_bold())
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_child(caption)
	return result


static func progress_bar(maximum: float, value: float, track := LINE, fill := BLUE) -> ProgressBar:
	var result := ProgressBar.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.max_value = maximum
	result.value = value
	result.show_percentage = false
	result.custom_minimum_size.y = 8
	result.add_theme_stylebox_override("background", box_style(track, 4))
	result.add_theme_stylebox_override("fill", box_style(fill, 4))
	return result


static func slider(low: float, high: float, step: float, value: float) -> HSlider:
	var result := HSlider.new()
	result.min_value = low
	result.max_value = high
	result.step = step
	result.value = value
	result.custom_minimum_size.y = 36
	result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	result.add_theme_icon_override("grabber", THUMB)
	result.add_theme_icon_override("grabber_highlight", THUMB)
	var rail := box_style(LINE, 5)
	rail.set_content_margin(SIDE_TOP, 5)
	rail.set_content_margin(SIDE_BOTTOM, 5)
	result.add_theme_stylebox_override("slider", rail)
	result.add_theme_stylebox_override("grabber_area", box_style(BLUE, 5))
	result.add_theme_stylebox_override("grabber_area_highlight", box_style(BLUE_DARK, 5))
	result.add_theme_stylebox_override("focus", focus_style(12))
	return result


static func focus_style(radius: int) -> StyleBoxFlat:
	var style := box_style(Color.TRANSPARENT, radius, BLUE)
	style.set_expand_margin_all(3)
	style.draw_center = false
	return style


static func _style_button(button: Button, style: Action) -> void:
	var fill := Color.WHITE
	var hover := Color("#eff7ff")
	var pressed := Color("#dfedff")
	var edge := LINE
	match style:
		Action.PRIMARY:
			fill = SUN
			hover = Color("#ffe977")
			pressed = Color("#f2be3c")
			edge = Color("#ebc447")
		Action.DANGER:
			fill = Color("#fff1ef")
			hover = Color("#ffe3df")
			pressed = Color("#ffcec8")
			edge = Color("#f3c7c2")
		Action.CONFIRM:
			fill = Color("#e2f7ed")
			hover = Color("#cef1e0")
			pressed = Color("#b6e7cd")
			edge = Color("#afdcc7")

	var normal := box_style(fill, 18, edge)
	normal.shadow_color = Color("#173e741a")
	normal.shadow_size = 5
	normal.shadow_offset = Vector2(0, 3)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		normal.set_content_margin(side, 14)
	var over := normal.duplicate() as StyleBoxFlat
	over.bg_color = hover
	over.border_color = edge.darkened(0.13)
	var down := normal.duplicate() as StyleBoxFlat
	down.bg_color = pressed
	down.shadow_size = 0
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = SKY
	disabled.shadow_size = 0

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", over)
	button.add_theme_stylebox_override("pressed", down)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", focus_style(18))
