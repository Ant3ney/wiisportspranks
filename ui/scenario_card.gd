class_name ScenarioCard
extends Button


func _init(index: int, scenario: ScenarioData, choose: Callable) -> void:
	var cleared := Progression.is_completed(index)
	var unlocked := Progression.is_unlocked(index)
	name = "Scenario%02d" % (index + 1)
	custom_minimum_size = Vector2(174, 201)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if unlocked else Control.CURSOR_ARROW
	disabled = not unlocked
	pressed.connect(choose.bind(index))

	var status := "Locked"
	var status_ink := UiKit.MUTED
	var status_fill := Color("#e4edf5")
	if unlocked:
		status = "Available"
		status_ink = UiKit.BLUE_DARK
		status_fill = Color("#dfebff")
	if cleared:
		status = "Completed"
		status_ink = UiKit.GREEN
		status_fill = Color("#ddf5e8")
	tooltip_text = "%02d  %s / %s" % [index + 1, scenario.title, status]

	var normal := UiKit.box_style(Color.WHITE, 20, UiKit.LINE)
	var hover := UiKit.box_style(Color("#f6fbff"), 20, UiKit.BLUE)
	hover.shadow_color = Color("#28539c29")
	hover.shadow_size = 6
	hover.shadow_offset = Vector2(0, 4)
	add_theme_stylebox_override("normal", normal)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("pressed", UiKit.box_style(Color("#e3eeff"), 20, UiKit.BLUE))
	add_theme_stylebox_override("disabled", UiKit.box_style(Color("#f2f7fb"), 20, Color("#d3e2f2")))
	add_theme_stylebox_override("focus", UiKit.focus_style(20))

	var padding := UiKit.margin(Vector4(7, 7, 7, 7))
	add_child(padding)
	padding.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := UiKit.column(6)
	padding.add_child(content)

	var poster := ScenarioThumbnail.new()
	poster.scenario = scenario
	poster.locked = not unlocked
	poster.custom_minimum_size.y = 92
	poster.clip_contents = true
	content.add_child(poster)
	var tag := UiKit.pill("%02d" % (index + 1), Color.WHITE, Color("#112a4ce3"), 17)
	poster.add_child(tag)
	tag.position = Vector2(8, 8)

	var caption := UiKit.margin(Vector4(8, 0, 7, 3))
	content.add_child(caption)
	var block := UiKit.column(5)
	caption.add_child(block)
	var title := UiKit.label(
		scenario.title, 20, UiKit.INK if unlocked else UiKit.MUTED, UiKit.font_bold()
	)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.y = 47
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	block.add_child(title)
	var state := UiKit.pill(status, status_ink, status_fill, 14)
	state.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	block.add_child(state)
