extends Node

signal save_error(message: String)

const SAVE_PATH := "user://profile.cfg"
const TEMP_PATH := "user://profile.cfg.tmp"
const MIN_SENSITIVITY := 0.25
const MAX_SENSITIVITY := 3.0

var volume := 0.75
var sensitivity := 1.0
var fullscreen := false
var completed := PackedStringArray()
var all_unlocked := false

var _dirty := false
var _save_timer := Timer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.2
	_save_timer.timeout.connect(flush)
	add_child(_save_timer)
	_load_profile()
	_apply_volume()


func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	_apply_volume()
	_queue_save()


func set_sensitivity(value: float) -> void:
	sensitivity = clampf(value, MIN_SENSITIVITY, MAX_SENSITIVITY)
	_queue_save()


func set_fullscreen(value: bool) -> void:
	fullscreen = value
	_queue_save()
	flush()


func record_completion(id: String) -> void:
	if completed.has(id):
		return
	completed.append(id)
	_dirty = true
	flush()


func unlock_all() -> void:
	if all_unlocked:
		return
	all_unlocked = true
	_dirty = true
	flush()


func flush() -> void:
	if not _dirty:
		return
	_save_timer.stop()

	var profile := ConfigFile.new()
	profile.set_value("settings", "volume", volume)
	profile.set_value("settings", "sensitivity", sensitivity)
	profile.set_value("settings", "fullscreen", fullscreen)
	profile.set_value("campaign", "completed", completed)
	profile.set_value("campaign", "all_unlocked", all_unlocked)

	var error := profile.save(TEMP_PATH)
	if error == OK:
		error = DirAccess.rename_absolute(TEMP_PATH, SAVE_PATH)
	if error != OK:
		push_warning("Could not save profile: %s" % error_string(error))
		save_error.emit(
			"Progress and settings could not be saved. Changes are active for this session."
		)
		return

	_dirty = false
	if OS.has_feature("web"):
		JavaScriptBridge.force_fs_sync()


func _load_profile() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var profile := ConfigFile.new()
	var error := profile.load(SAVE_PATH)
	if error != OK:
		push_warning("Could not read profile: %s" % error_string(error))
		save_error.emit.call_deferred("The saved profile could not be read. Defaults are active.")
		return

	volume = _get_number(profile, "volume", volume, 0.0, 1.0)
	sensitivity = _get_number(profile, "sensitivity", sensitivity, MIN_SENSITIVITY, MAX_SENSITIVITY)
	fullscreen = profile.get_value("settings", "fullscreen", false) == true
	all_unlocked = profile.get_value("campaign", "all_unlocked", false) == true
	var saved: Variant = profile.get_value("campaign", "completed", PackedStringArray())
	if saved is PackedStringArray:
		completed = saved


func _get_number(
	profile: ConfigFile, key: String, fallback: float, low: float, high: float
) -> float:
	var value: Variant = profile.get_value("settings", key, fallback)
	if (value is float or value is int) and is_finite(value):
		return clampf(float(value), low, high)
	return fallback


func _queue_save() -> void:
	_dirty = true
	_save_timer.start()


func _apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, is_zero_approx(volume))
