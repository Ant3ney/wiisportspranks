class_name SceneSlate
extends Control

var primary: Button
var _seconds: float
var _time_left: float
var _progress: ProgressBar
var _finish: Callable


func _init(
	scenario: ScenarioData,
	phase: String,
	action: String,
	pressed: Callable,
	duration := 0.0,
	timed_out := Callable()
) -> void:
	_seconds = duration
	_time_left = duration
	_finish = timed_out

	var shade := ColorRect.new()
	shade.color = Color("#0c234e66")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var upper := ColorRect.new()
	upper.color = Color("#0e2342")
	add_child(upper)
	upper.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	upper.offset_bottom = 44.0

	var lower := PanelContainer.new()
	lower.add_theme_stylebox_override("panel", UiKit.box_style(Color("#0e2342"), 0))
	add_child(lower)
	lower.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lower.grow_vertical = Control.GROW_DIRECTION_BEGIN

	var padding := UiKit.margin(Vector4(49, 22, 49, 29))
	lower.add_child(padding)
	var content := UiKit.column(11)
	padding.add_child(content)
	var caption := UiKit.label(phase, 20, Color("#a9caff"), UiKit.font_bold())
	content.add_child(caption)
	var title := UiKit.label(scenario.title, 63, Color.WHITE, UiKit.DISPLAY)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(title)

	var footer := UiKit.row(18)
	content.add_child(footer)
	var location := UiKit.label(scenario.location, 20, Color("#d8eaff"))
	location.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	location.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(location)
	primary = UiKit.action(action, UiKit.Action.PRIMARY)
	primary.pressed.connect(pressed)
	footer.add_child(primary)
	if duration > 0.0:
		_progress = UiKit.progress_bar(duration, 0.0, Color("#2b486d"), UiKit.SUN)
		content.add_child(_progress)
	else:
		var tip := UiKit.label("WASD Move   Shift Sprint   Esc Pause", 16, Color("#b5cfec"))
		content.add_child(tip)


func _ready() -> void:
	set_process(_seconds > 0.0)


func _process(delta: float) -> void:
	_time_left = maxf(0.0, _time_left - delta)
	_progress.value = _seconds - _time_left
	if is_zero_approx(_time_left):
		set_process(false)
		_finish.call()
