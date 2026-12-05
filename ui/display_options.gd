class_name DisplayOptions
extends RefCounted


static func can_fullscreen() -> bool:
	if OS.has_feature("web"):
		var document := JavaScriptBridge.get_interface("document")
		return document != null and document.fullscreenEnabled == true
	return DisplayServer.get_name() != "headless"


static func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN


static func apply_fullscreen(enabled: bool) -> void:
	if can_fullscreen():
		var mode := (
			DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
		)
		DisplayServer.window_set_mode(mode)
