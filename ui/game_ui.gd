class_name GameUi
extends CanvasLayer

const HOVER := preload("res://assets/audio/hover.wav")
const ACCEPT := preload("res://assets/audio/accept.wav")
const COMPLETE := preload("res://assets/audio/complete.wav")
const MENU_MUSIC := preload("res://assets/audio/bayside-menu.ogg")

var _screen: Control
var _reduce_motion := false
var _sound_enabled := true
var _audio_unlocked := false
var _menu_music_requested := false

@onready var hud: RecordingHud = $RecordingHud
@onready var _host: Control = $MenuHost
@onready var _notice: PanelContainer = $Notice
@onready var _notice_text: Label = $Notice/Padding/Text
@onready var _hover_audio: AudioStreamPlayer = $Hover
@onready var _action_audio: AudioStreamPlayer = $Action
@onready var _music: AudioStreamPlayer = $MenuMusic


func _ready() -> void:
	_sound_enabled = DisplayServer.get_name() != "headless"
	_audio_unlocked = not OS.has_feature("web")
	_music.stream = MENU_MUSIC
	_notice.add_theme_stylebox_override("panel", UiKit.box_style(Color("#ffefb8"), 13))
	_notice_text.add_theme_font_override("font", UiKit.font_bold())
	_notice_text.add_theme_color_override("font_color", UiKit.INK)
	if OS.has_feature("web"):
		var window := JavaScriptBridge.get_interface("window")
		if window:
			_reduce_motion = window.matchMedia("(prefers-reduced-motion: reduce)").matches
	_hover_audio.stream = HOVER


func present(screen: Control, primary: Control = null) -> void:
	if _screen:
		_host.remove_child(_screen)
		_screen.queue_free()
	_screen = screen
	if not _screen:
		return

	_host.add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for node in _screen.find_children("*", "Button", true, false):
		var button := node as Button
		button.mouse_entered.connect(_play_hover.bind(button))
		button.pressed.connect(_play_click)

	if not _reduce_motion:
		_screen.modulate.a = 0.0
		var fade := _screen.create_tween()
		fade.tween_property(_screen, "modulate:a", 1.0, 0.17).set_trans(Tween.TRANS_CUBIC)
	if primary:
		_focus_primary.call_deferred(weakref(primary))


func _focus_primary(candidate: WeakRef) -> void:
	var control := candidate.get_ref() as Control
	if control and control.is_inside_tree():
		control.grab_focus()


func notify(message: String) -> void:
	_notice_text.text = message
	_notice.show()


func play_completion() -> void:
	if not _sound_enabled:
		return
	_action_audio.stream = COMPLETE
	_action_audio.play()


func stop_audio() -> void:
	_sound_enabled = false
	_action_audio.stop()
	_hover_audio.stop()
	_music.stop()


func set_menu_music(enabled: bool) -> void:
	_menu_music_requested = enabled
	_sync_music()


func _sync_music() -> void:
	if _sound_enabled and _audio_unlocked and _menu_music_requested:
		if not _music.playing:
			_music.play()
	elif _music.playing:
		_music.stop()


func _play_click() -> void:
	if not _sound_enabled:
		return
	_audio_unlocked = true
	_sync_music()
	if _action_audio.stream == COMPLETE and _action_audio.playing:
		return
	_action_audio.stream = ACCEPT
	_action_audio.play()


func _play_hover(button: Button) -> void:
	if _sound_enabled and not button.disabled:
		_hover_audio.play()
