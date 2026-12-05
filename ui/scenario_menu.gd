class_name ScenarioMenu
extends Control

var primary: Control
var _grid := GridContainer.new()


func _init(choose: Callable, back: Callable, unlock: Callable, focus_index: int) -> void:
	var background := MenuBackdrop.new()
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var padding := UiKit.margin(Vector4(57, 30, 57, 23))
	add_child(padding)
	padding.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := UiKit.column(15)
	padding.add_child(layout)

	var toolbar := UiKit.row(12)
	layout.add_child(toolbar)
	var back_button := UiKit.action("Main Menu", UiKit.Action.OUTLINE, 47)
	back_button.pressed.connect(back)
	toolbar.add_child(back_button)
	toolbar.add_child(UiKit.stretch())
	var unlock_all := UiKit.action("Unlock All", UiKit.Action.OUTLINE, 47)
	unlock_all.disabled = Profile.all_unlocked
	unlock_all.pressed.connect(unlock)
	toolbar.add_child(unlock_all)
	layout.add_child(UiKit.rule())

	var heading := UiKit.row(24)
	layout.add_child(heading)
	heading.add_child(UiKit.label("Scenario Select", 68, UiKit.INK, UiKit.DISPLAY))
	heading.add_child(UiKit.stretch())

	var progress := UiKit.column(5)
	progress.custom_minimum_size.x = 182
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var total := Progression.CAMPAIGN.scenarios.size()
	var done := Progression.completed_count()
	progress.add_child(
		UiKit.label("%d / %d completed" % [done, total], 18, UiKit.BLUE_DARK, UiKit.font_bold())
	)
	progress.add_child(UiKit.progress_bar(total, done))
	heading.add_child(progress)

	var scroll := ScrollContainer.new()
	scroll.name = "ScenarioScroll"
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var scrollbar := scroll.get_v_scroll_bar()
	var track := UiKit.box_style(Color("#d3e5fa"), 5)
	track.content_margin_left = 5
	track.content_margin_right = 5
	scrollbar.add_theme_stylebox_override("scroll", track)
	scrollbar.add_theme_stylebox_override("grabber", UiKit.box_style(Color("#7b9fda"), 5))
	scrollbar.add_theme_stylebox_override("grabber_highlight", UiKit.box_style(UiKit.BLUE, 5))
	scrollbar.add_theme_stylebox_override("grabber_pressed", UiKit.box_style(UiKit.BLUE_DARK, 5))
	var scroll_padding := UiKit.margin(Vector4(4, 4, 11, 9))
	scroll_padding.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(scroll_padding)
	_grid.columns = 4
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.add_theme_constant_override("h_separation", 13)
	_grid.add_theme_constant_override("v_separation", 13)
	scroll_padding.add_child(_grid)
	for index in range(total):
		var card := ScenarioCard.new(index, Progression.CAMPAIGN.scenarios[index], choose)
		_grid.add_child(card)
		if index == focus_index and not card.disabled:
			primary = card
	if primary == null:
		primary = back_button


func _ready() -> void:
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	_grid.columns = 2 if size.x < 950.0 else 4
