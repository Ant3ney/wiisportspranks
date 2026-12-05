class_name MainMenu
extends Control

const KEY_ART := preload("res://assets/bayside-key-art.webp")

var primary: Button
var _header: HBoxContainer
var _divider: ColorRect
var _intro: VBoxContainer
var _first_line: Label
var _second_line: Label
var _art: Panel
var _actions: VBoxContainer


func _init(play: Callable, settings: Callable, quit: Callable) -> void:
	add_child(_build_backdrop())
	_build_header()
	_build_intro(play, settings, quit)
	_build_hero()


func _ready() -> void:
	resized.connect(_layout)
	_layout()


func _build_backdrop() -> Control:
	var background := MenuBackdrop.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return background


func _build_header() -> void:
	_header = UiKit.row(12)
	var icon := TextureRect.new()
	icon.texture = UiKit.CAM_ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(40, 40)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.add_child(icon)
	_header.add_child(UiKit.label("Story Mode", 20, UiKit.INK, UiKit.font_bold()))
	_header.add_child(UiKit.stretch())
	var progress := (
		"%d / %d completed" % [Progression.completed_count(), Progression.CAMPAIGN.scenarios.size()]
	)
	var badge := UiKit.pill(progress, UiKit.BLUE_DARK, Color("#ffffffc9"))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_header.add_child(badge)
	add_child(_header)
	_divider = UiKit.rule()
	add_child(_divider)


func _build_intro(play: Callable, settings: Callable, quit: Callable) -> void:
	_intro = UiKit.column(19)
	var titles := UiKit.column(-27)
	_first_line = UiKit.label("Wii Sports", 101, UiKit.INK, UiKit.DISPLAY)
	_second_line = UiKit.label("Pranks", 145, UiKit.BLUE, UiKit.DISPLAY)
	titles.add_child(_first_line)
	titles.add_child(_second_line)
	_intro.add_child(titles)
	_intro.add_child(UiKit.label("Dex Daring needs a cameraman.", 23, UiKit.MUTED))

	_actions = UiKit.column(12)
	_actions.custom_minimum_size.x = 348
	primary = UiKit.action("Play", UiKit.Action.PRIMARY, 66)
	primary.add_theme_font_size_override("font_size", 25)
	primary.pressed.connect(play)
	_actions.add_child(primary)
	primary.draw.connect(_draw_play_icon)

	var options := UiKit.row(12)
	var settings_button := UiKit.action("Settings")
	var quit_button := UiKit.action("Quit")
	settings_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_button.pressed.connect(settings)
	quit_button.pressed.connect(quit)
	options.add_child(settings_button)
	options.add_child(quit_button)
	_actions.add_child(options)
	_intro.add_child(_actions)
	add_child(_intro)


func _build_hero() -> void:
	_art = Panel.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := UiKit.box_style(Color.WHITE, 30, UiKit.LINE)
	border.shadow_color = Color("#235aa73f")
	border.shadow_size = 16
	border.shadow_offset = Vector2(0, 12)
	_art.add_theme_stylebox_override("panel", border)
	add_child(_art)

	var mask := Panel.new()
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_theme_stylebox_override("panel", UiKit.box_style(Color.WHITE, 24))
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_art.add_child(mask)
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.offset_left = 8
	mask.offset_top = 8
	mask.offset_right = -8
	mask.offset_bottom = -8

	var picture := TextureRect.new()
	picture.texture = KEY_ART
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var frame := Viewfinder.new()
	frame.inset = Vector2(21, 21)
	frame.arms = 19.0
	frame.show_center = false
	frame.show_thirds = false
	mask.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var recording := RecordingBadge.new()
	mask.add_child(recording)
	recording.position = Vector2(33, 32)
	var place := UiKit.pill("BAYSIDE, BLUEWATER", Color.WHITE, Color("#10264ad9"), 15)
	mask.add_child(place)
	place.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	place.position.x = 33
	place.offset_top = -61
	place.offset_bottom = -33


func _layout() -> void:
	var portrait := size.x < size.y * 1.05
	var margin := clampf(size.x * 0.05, 31.0, 82.0)
	var top := 30.0 if portrait else 42.0
	var available := size.x - margin * 2.0
	_header.position = Vector2(margin, top)
	_header.size = Vector2(available, 42)
	_divider.position = Vector2(margin, top + 58)
	_divider.size.x = available

	if portrait:
		_first_line.add_theme_font_size_override("font_size", 101)
		_second_line.add_theme_font_size_override("font_size", 132)
		_actions.size_flags_horizontal = Control.SIZE_FILL
		_art.position = Vector2(margin, top + 80)
		_art.size = Vector2(available, minf(available * 0.77, size.y * 0.37))
		_intro.position = Vector2(margin + 8, _art.position.y + _art.size.y + 27)
		_intro.size = Vector2(available - 16, 0)
	else:
		_first_line.add_theme_font_size_override("font_size", 101)
		_second_line.add_theme_font_size_override("font_size", 145)
		_actions.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var split := maxf(485.0, size.x * 0.42)
		var art_top := top + 88.0
		_art.position = Vector2(split, art_top)
		_art.size = Vector2(size.x - split - margin, size.y - art_top - 66.0)
		_intro.position = Vector2(margin, maxf(art_top + 14.0, (size.y - 390.0) * 0.5 + 26.0))
		_intro.size = Vector2(split - margin - 26, 0)


func _draw_play_icon() -> void:
	var point := Vector2(primary.size.x - 45, primary.size.y * 0.5)
	primary.draw_circle(point, 15.5, UiKit.INK, true, -1.0, true)
	primary.draw_colored_polygon(
		PackedVector2Array(
			[point + Vector2(-3, -6), point + Vector2(6, 0), point + Vector2(-3, 6)]
		),
		UiKit.SUN
	)
