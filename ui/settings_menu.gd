class_name SettingsMenu
extends MenuDialog

var _fullscreen: Button
var _fullscreen_hint: Label
var _fullscreen_available := false


func _init(back: Callable, overlay: bool) -> void:
	super("Settings", "", overlay)
	_add_slider("Master Volume", 0.0, 1.0, 0.01, Profile.volume, "%d%%", 100.0, Profile.set_volume)
	_add_slider(
		"Mouse Sensitivity",
		Profile.MIN_SENSITIVITY,
		Profile.MAX_SENSITIVITY,
		0.05,
		Profile.sensitivity,
		"%.2fx",
		1.0,
		Profile.set_sensitivity
	)

	var screen_row := UiKit.row(14)
	screen_row.add_child(UiKit.label("Fullscreen", 22, UiKit.INK, UiKit.font_bold()))
	screen_row.add_child(UiKit.stretch())
	_fullscreen = UiKit.action("Off", UiKit.Action.OUTLINE, 46)
	_fullscreen.name = "Fullscreen"
	_fullscreen.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_fullscreen.custom_minimum_size.x = 135
	_fullscreen_available = DisplayOptions.can_fullscreen()
	_fullscreen.disabled = not _fullscreen_available
	_fullscreen.pressed.connect(_toggle_fullscreen)
	screen_row.add_child(_fullscreen)
	body.add_child(screen_row)

	_fullscreen_hint = UiKit.label("", 17, UiKit.MUTED)
	_fullscreen_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_fullscreen_hint)
	_sync_fullscreen()
	add_action("Back", back, UiKit.Action.PRIMARY)


func _process(_delta: float) -> void:
	_sync_fullscreen()


func _add_slider(
	title: String,
	low: float,
	high: float,
	step: float,
	value: float,
	format: String,
	multiplier: float,
	apply: Callable
) -> void:
	var group := UiKit.column(2)
	body.add_child(group)
	var captions := UiKit.row(12)
	group.add_child(captions)
	captions.add_child(UiKit.label(title, 22, UiKit.INK, UiKit.font_bold()))
	captions.add_child(UiKit.stretch())
	var readout := UiKit.label(format % (value * multiplier), 20, UiKit.BLUE, UiKit.font_bold())
	captions.add_child(readout)
	var slider := UiKit.slider(low, high, step, value)
	slider.name = title.to_pascal_case()
	slider.value_changed.connect(
		func(changed: float) -> void:
			readout.text = format % (changed * multiplier)
			apply.call(changed)
	)
	group.add_child(slider)


func _toggle_fullscreen() -> void:
	var desired := not DisplayOptions.is_fullscreen()
	DisplayOptions.apply_fullscreen(desired)
	Profile.set_fullscreen(desired)


func _sync_fullscreen() -> void:
	var fullscreen := DisplayOptions.is_fullscreen()
	_fullscreen.text = "On" if fullscreen else "Off"
	if not _fullscreen_available:
		_fullscreen_hint.text = "Fullscreen is unavailable in this window."
	elif OS.has_feature("web") and Profile.fullscreen and not fullscreen:
		_fullscreen_hint.text = "Select On to restore your saved fullscreen setting."
	else:
		_fullscreen_hint.text = ""
	_fullscreen_hint.visible = not _fullscreen_hint.text.is_empty()
