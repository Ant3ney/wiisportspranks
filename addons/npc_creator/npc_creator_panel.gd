@tool
extends VBoxContainer

const PREVIEW := preload("res://addons/npc_creator/npc_preview.gd")
const LABELS := {
	&"body": "Body", &"head": "Head", &"face": "Face", &"hair": "Hair",
	&"top": "Top", &"bottom": "Bottom", &"shoes": "Shoes", &"accessory": "Accessory",
	&"skin": "Skin tone", &"hair_color": "Hair color", &"outfit": "Palette",
}

var _kit: NpcKit
var _look: NpcLook
var _preset: NpcPreset
var _batch: NpcLookSet
var _random := RandomNumberGenerator.new()
var _locks: Dictionary[StringName, StringName]
var _pickers: Dictionary[StringName, OptionButton]
var _toggles: Dictionary[StringName, CheckBox]
var _preview: SubViewportContainer
var _presets: OptionButton
var _clip: OptionButton
var _face: OptionButton
var _results: OptionButton
var _size: SpinBox
var _status: Label
var _dialog: EditorFileDialog
var _save_as_batch := false
var _save_look_button: Button
var _save_batch_button: Button


func _ready() -> void:
	custom_minimum_size.x = 294
	add_theme_constant_override("separation", 8)
	_random.randomize()
	_kit = NpcKit.starter()
	_build_panel()
	_reroll()


func _build_panel() -> void:
	var toolbar := HBoxContainer.new()
	add_child(toolbar)
	_presets = OptionButton.new()
	_presets.tooltip_text = "Choose the role and outfit rules for this look."
	_presets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_presets.clip_text = true
	_presets.add_item("Any outfit")
	for preset in _kit.catalog.presets:
		_presets.add_item(preset.label)
	_presets.item_selected.connect(_change_preset)
	toolbar.add_child(_presets)
	toolbar.add_child(_button("Open", _open_file))

	_preview = PREVIEW.new()
	add_child(_preview)
	var playback := HBoxContainer.new()
	add_child(playback)
	_clip = OptionButton.new()
	_clip.tooltip_text = "Preview a shared body animation."
	for motion in _kit.motion_names():
		_clip.add_item(motion)
		if motion == &"Idle":
			_clip.select(_clip.item_count - 1)
	_clip.item_selected.connect(func(_index: int): _preview.play_motion(_clip.text))
	playback.add_child(_clip)
	_face = OptionButton.new()
	_face.tooltip_text = "Preview a facial shape during body animation."
	_face.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_face.add_item("Neutral face")
	for index in NpcActor.FACIAL_SHAPES.size():
		var shape: StringName = NpcActor.FACIAL_SHAPES[index]
		_face.add_item(String(shape).replace("viseme_", "Speech ").replace("_", " ").capitalize())
	_face.item_selected.connect(func(_index: int): _preview.show_expression(_selected_face()))
	playback.add_child(_face)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 120
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var fields := VBoxContainer.new()
	fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(fields)
	var header := Label.new()
	header.text = "Parts and colors"
	fields.add_child(header)
	for slot: StringName in LABELS:
		_part_row(fields, slot)

	var actions := HBoxContainer.new()
	add_child(actions)
	var reroll := _button("Reroll unlocked", _reroll)
	reroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(reroll)
	_save_look_button = _button("Save look", _save_file.bind(false))
	actions.add_child(_save_look_button)
	var batch := HBoxContainer.new()
	add_child(batch)
	_size = SpinBox.new()
	_size.min_value = 2
	_size.max_value = 250
	_size.value = 12
	_size.tooltip_text = "Number of distinct looks to generate in the batch."
	batch.add_child(_size)
	var generate := _button("Generate batch", _generate_batch)
	generate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	batch.add_child(generate)
	_save_batch_button = _button("Save batch", _save_file.bind(true))
	_save_batch_button.disabled = true
	batch.add_child(_save_batch_button)
	_results = OptionButton.new()
	_results.visible = false
	_results.item_selected.connect(_select_batch_item)
	add_child(_results)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 30
	add_child(_status)

	_dialog = EditorFileDialog.new()
	_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	_dialog.add_filter("*.tres", "NPC look or batch resource")
	_dialog.file_selected.connect(_file_selected)
	add_child(_dialog)


func _part_row(parent: VBoxContainer, slot: StringName) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var caption := Label.new()
	caption.custom_minimum_size.x = 76
	caption.text = LABELS[slot]
	row.add_child(caption)
	var picker := OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.clip_text = true
	picker.item_selected.connect(_choose_part.bind(slot))
	_pickers[slot] = picker
	row.add_child(picker)
	var freeze := CheckBox.new()
	freeze.text = "Lock"
	freeze.tooltip_text = "Keep %s when generating looks." % String(LABELS[slot]).to_lower()
	freeze.toggled.connect(_toggle_lock.bind(slot))
	_toggles[slot] = freeze
	row.add_child(freeze)


func _button(label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.pressed.connect(action)
	return button


func _toggle_lock(locked: bool, slot: StringName) -> void:
	if locked and _look:
		_locks[slot] = _look.parts[slot]
	else:
		_locks.erase(slot)
	_refresh_fields()


func _change_preset(index: int) -> void:
	var preset: NpcPreset = _kit.catalog.presets[index - 1] if index else null
	var preferred: Dictionary = _look.parts if _look else {}
	var next := _kit.generator.make_look(_random, preset, _locks, preferred)
	if not _kit.can_build(next):
		_presets.select(_kit.catalog.presets.find(_preset) + 1 if _preset else 0)
		_status.text = "This preset conflicts with a locked part."
		return
	_preset = preset
	_show_look(next)


func _choose_part(index: int, slot: StringName) -> void:
	var fixed := _locks.duplicate()
	fixed[slot] = _pickers[slot].get_item_metadata(index)
	var next := _kit.generator.make_look(_random, _preset, fixed, _look.parts)
	if not _kit.can_build(next):
		_status.text = "That part conflicts with this preset or a locked part."
		_refresh_fields()
		return
	if _locks.has(slot):
		_locks[slot] = fixed[slot]
	_show_look(next)


func _reroll() -> void:
	var looks := _kit.generator.batch(_random, 2, _preset, _locks)
	for look in looks:
		if (_look == null or look.signature() != _look.signature()) and _kit.can_build(look):
			_show_look(look)
			return
	_status.text = "No other valid look matches these locks." if _look else "No valid looks are available."


func _generate_batch() -> void:
	var requested := int(_size.value)
	var looks := _kit.generator.batch(_random, requested, _preset, _locks)
	var available: Array[NpcLook] = []
	for look in looks:
		if _kit.can_build(look):
			available.append(look)
	if available.is_empty():
		_status.text = "No valid looks match these locks."
		return
	var result := NpcLookSet.new()
	result.looks = available
	_show_batch(result)
	_status.text = "%d distinct looks generated." % available.size()
	if available.size() < requested:
		_status.text += " Unlock more parts for a larger batch."


func _show_batch(batch: NpcLookSet) -> void:
	_batch = batch
	_results.clear()
	for index in batch.looks.size():
		var look := batch.looks[index]
		_results.add_item(look.label if not look.label.is_empty() else "Batch look %d" % (index + 1))
	_results.show()
	_save_batch_button.disabled = false
	_results.select(0)
	_select_batch_item(0)


func _select_batch_item(index: int) -> void:
	var next := _batch.looks[index]
	for slot: StringName in _locks.keys():
		if _locks[slot] != next.parts[slot]:
			_locks.erase(slot)
			_toggles[slot].set_pressed_no_signal(false)
	if not _kit.generator.is_valid(next, _preset):
		_preset = null
		_presets.select(0)
	_show_look(next)


func _show_look(look: NpcLook) -> void:
	_look = look
	_preview.show_look(_look, _kit, _clip.text, _selected_face())
	_status.text = _look.label
	_refresh_fields()


func _selected_face() -> StringName:
	return NpcActor.FACIAL_SHAPES[_face.selected - 1] if _face.selected > 0 else &""


func _refresh_fields() -> void:
	var check := RandomNumberGenerator.new()
	check.seed = 1
	_save_look_button.disabled = _look == null
	for slot: StringName in _pickers:
		var picker := _pickers[slot]
		picker.clear()
		picker.disabled = _look == null
		_toggles[slot].disabled = _look == null
		if _look == null:
			continue
		var fixed := _locks.duplicate()
		for option in _kit.catalog.choices(slot):
			var index := picker.item_count
			picker.add_item(option.label)
			picker.set_item_metadata(index, option.id)
			fixed[slot] = option.id
			var valid := _kit.generator.make_look(check, _preset, fixed, _look.parts) != null
			picker.set_item_disabled(index, not valid)
			if option.id == _look.parts[slot]:
				picker.select(index)


func _open_file() -> void:
	_dialog.title = "Open NPC look or batch"
	_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	_dialog.popup_centered_ratio(0.65)


func _save_file(as_batch: bool) -> void:
	_save_as_batch = as_batch
	_dialog.title = "Save NPC batch" if as_batch else "Save NPC look"
	_dialog.file_mode = EditorFileDialog.FILE_MODE_SAVE_FILE
	_dialog.current_file = "npc_batch.tres" if as_batch else "npc_look.tres"
	_dialog.popup_centered_ratio(0.65)


func _file_selected(path: String) -> void:
	if _dialog.file_mode == EditorFileDialog.FILE_MODE_OPEN_FILE:
		_load_saved(path)
		return
	var resource: Resource = _batch if _save_as_batch else _look.duplicate(true)
	if resource is NpcLook:
		resource.label = path.get_file().get_basename().replace("_", " ").capitalize()
	var error := ResourceSaver.save(resource, path)
	if error != OK:
		_status.text = "Could not save %s." % path.get_file()
		return
	EditorInterface.get_resource_filesystem().scan()
	_status.text = "Saved %s." % path.get_file()


func _load_saved(path: String) -> void:
	var saved := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if saved is NpcLook and _kit.can_build(saved):
		_preset = null
		_presets.select(0)
		_locks.clear()
		for toggle in _toggles.values():
			toggle.set_pressed_no_signal(false)
		_show_look(saved)
	elif saved is NpcLookSet and not saved.looks.is_empty():
		for look: NpcLook in saved.looks:
			if not _kit.can_build(look):
				_status.text = "A look in this batch uses a missing or incompatible part."
				return
		_show_batch(saved)
		_status.text = "Opened %d saved looks." % saved.looks.size()
	else:
		_status.text = "This file does not contain a valid NPC look."
