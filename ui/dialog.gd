class_name MenuDialog
extends Control

var body: VBoxContainer
var primary: Button


func _init(title: String, subtitle: String, overlay := true) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if overlay:
		var shade := ColorRect.new()
		shade.color = Color("#102649b5")
		add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var backdrop := MenuBackdrop.new()
		add_child(backdrop)
		backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 552
	var style := UiKit.box_style(Color("#ffffff"), 32, UiKit.LINE)
	style.shadow_color = Color("#1026494d")
	style.shadow_offset = Vector2(0, 12)
	style.shadow_size = 20
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var border := UiKit.margin(Vector4(37, 30, 37, 32))
	card.add_child(border)
	body = UiKit.column(13)
	border.add_child(body)
	var heading := UiKit.label(title, 66, UiKit.INK, UiKit.DISPLAY)
	body.add_child(heading)
	if not subtitle.is_empty():
		var detail := UiKit.label(subtitle, 22, UiKit.MUTED)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(detail)
	var divider := UiKit.rule()
	body.add_child(divider)


func add_action(
	copy: String, callback: Callable, style := UiKit.Action.OUTLINE, group: Container = null
) -> Button:
	var button := UiKit.action(copy, style)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	var parent := group if group else body
	parent.add_child(button)
	if primary == null:
		primary = button
	return button
