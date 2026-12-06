class_name RecordingHud
extends Control

var elapsed := 0.0
var _second := -1
var _time_label: Label
var _take_label: Label
var _frame: Viewfinder
var _direction: PanelContainer
var _prompt: Label
var _detail: Label
var _framing: ProgressBar
var _caption_panels: Array[PanelContainer] = []
var _caption_labels: Array[Label] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame = Viewfinder.new()
	add_child(_frame)
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var layout := UiKit.margin(Vector4(48, 43, 48, 43))
	add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := UiKit.column(0)
	layout.add_child(content)

	var top := UiKit.row(12)
	content.add_child(top)
	top.add_child(RecordingBadge.new())
	top.add_child(UiKit.stretch())
	var clock := UiKit.pill("00:00:00", Color.WHITE, Color("#10264ad9"), 16)
	top.add_child(clock)
	_time_label = clock.get_child(0) as Label
	var battery := Control.new()
	battery.custom_minimum_size = Vector2(40, 26)
	battery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battery.draw.connect(_draw_battery.bind(battery))
	top.add_child(battery)

	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(spacer)

	var bottom := UiKit.row(10)
	content.add_child(bottom)
	var info := UiKit.pill("", Color.WHITE, Color("#10264ad9"), 15)
	bottom.add_child(info)
	_take_label = info.get_child(0) as Label
	bottom.add_child(UiKit.stretch())
	bottom.add_child(UiKit.pill("Esc  Pause", Color.WHITE, Color("#10264ad9"), 15))
	_build_guidance()
	resized.connect(_fit_captions)
	set_process(false)


func begin_take(number: int) -> void:
	elapsed = 0.0
	_second = -1
	_take_label.text = "TAKE %02d" % number
	_direction.hide()
	set_captions([])
	set_framed(false)
	_update_clock()


func set_direction(prompt: String, detail: String, progress: float) -> void:
	_direction.visible = not (prompt.is_empty() and detail.is_empty())
	_detail.visible = not detail.is_empty()
	if _prompt.text != prompt:
		_prompt.text = prompt
	if _detail.text != detail:
		_detail.text = detail
	_framing.visible = progress >= 0.0
	_framing.value = progress


func set_framed(usable: bool) -> void:
	_frame.framed = usable


func set_captions(lines: Array[String]) -> void:
	for index in _caption_panels.size():
		_caption_panels[index].visible = index < lines.size()
		if index < lines.size():
			_caption_labels[index].text = lines[index]
	_fit_captions()


func _build_guidance() -> void:
	var dock := UiKit.column(6)
	dock.alignment = BoxContainer.ALIGNMENT_END
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dock)
	dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_left = 30
	dock.offset_right = -30
	dock.offset_top = -224
	dock.offset_bottom = -83

	_direction = _guidance_panel(dock, Color("#10264ae8"))
	var inset := UiKit.margin(Vector4(15, 8, 15, 9))
	_direction.add_child(inset)
	var copy := UiKit.column(4)
	inset.add_child(copy)
	_prompt = UiKit.label("", 18, Color.WHITE, UiKit.font_bold())
	_detail = UiKit.label("", 15, Color("#d8eaff"))
	for label in [_prompt, _detail]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		copy.add_child(label)
	_framing = UiKit.progress_bar(1.0, 0.0, Color("#526e91"), Color("#afe78a"))
	_framing.step = 0.0
	copy.add_child(_framing)
	_direction.hide()

	for index in 2:
		var panel := _guidance_panel(dock, Color("#0e1a2de8"))
		var padding := UiKit.margin(Vector4(13, 5, 13, 6))
		panel.add_child(padding)
		var label := UiKit.label("", 21, Color("#fffdf7"), UiKit.font_bold())
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		padding.add_child(label)
		_caption_panels.append(panel)
		_caption_labels.append(label)
		panel.hide()


func _guidance_panel(dock: Control, tint: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", UiKit.box_style(tint, 8))
	dock.add_child(panel)
	return panel


func _fit_captions() -> void:
	for label in _caption_labels:
		var natural := (
			UiKit.font_bold().get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		)
		label.custom_minimum_size.x = minf(ceilf(natural) + 4, clampf(size.x - 100.0, 256.0, 720.0))


func _process(delta: float) -> void:
	elapsed += delta
	if int(elapsed) != _second:
		_update_clock()


func _update_clock() -> void:
	_second = int(elapsed)
	var hours := floori(elapsed / 3600.0)
	var minutes := floori(elapsed / 60.0) % 60
	_time_label.text = "%02d:%02d:%02d" % [hours, minutes, _second % 60]


func _draw_battery(battery: Control) -> void:
	var y := battery.size.y * 0.5 - 8
	battery.draw_style_box(UiKit.box_style(Color("#10264ad9"), 3, Color.WHITE), Rect2(0, y, 35, 17))
	battery.draw_rect(Rect2(35, y + 5, 3, 7), Color.WHITE)
	for index in range(3):
		battery.draw_rect(Rect2(4 + 9 * index, y + 4, 7, 9), Color("#b0ef81"))
