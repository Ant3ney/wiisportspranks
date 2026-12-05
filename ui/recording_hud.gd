class_name RecordingHud
extends Control

var elapsed := 0.0
var _second := -1
var _time_label: Label
var _take_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := Viewfinder.new()
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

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
	set_process(false)


func begin_take(number: int) -> void:
	elapsed = 0.0
	_second = -1
	_take_label.text = "TAKE %02d" % number
	_update_clock()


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
