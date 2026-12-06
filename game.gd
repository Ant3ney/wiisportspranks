extends Node

enum Screen { MAIN, SCENARIOS, OPENING, READY, PLAYING, PAUSED, SETTINGS, ENDING, RESULT, QUIT }

const PRACTICE_SET := preload("res://gameplay/practice_set.tscn")
const CAMERAMAN := preload("res://gameplay/cameraman.tscn")
const DESKTOP_SIZE := Vector2i(1280, 720)
const PORTRAIT_SIZE := Vector2i(720, 1080)

@export var show_development_controls := true

var _screen := Screen.MAIN
var _settings_parent := Screen.MAIN
var _level_index := -1
var _world: ScenarioWorld
var _result_detail := ""
var _mouse_capture_grace := 0.0
var _restore_web_fullscreen := false
var _quitting := false

@onready var _stage: Node3D = $Stage
@onready var _ui: GameUi = $GameUi


func _ready() -> void:
	get_tree().auto_accept_quit = false
	Profile.save_error.connect(_ui.notify)
	if OS.has_feature("web"):
		_restore_web_fullscreen = Profile.fullscreen
		if not OS.is_userfs_persistent():
			_ui.notify("Browser storage is unavailable. Progress will last for this session.")
	elif Profile.fullscreen:
		DisplayOptions.apply_fullscreen(true)

	get_window().size_changed.connect(_scale_interface)
	get_window().focus_exited.connect(_on_focus_lost)
	_scale_interface()
	_show_main_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


func _input(event: InputEvent) -> void:
	if event.is_echo():
		return

	var cancel := event.is_action_pressed("ui_cancel")
	var pause := event.is_action_pressed("pause_game")
	if not (cancel or pause):
		return

	if _screen == Screen.PLAYING:
		_show_pause()
	elif _screen == Screen.PAUSED and (pause or not OS.has_feature("web")):
		_start_recording()
	elif cancel:
		match _screen:
			Screen.SETTINGS:
				_close_settings()
			Screen.SCENARIOS, Screen.QUIT:
				_show_main_menu()
			Screen.RESULT:
				_show_scenarios()
			Screen.OPENING:
				_show_record_ready()
			Screen.ENDING:
				_show_result(true)

	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_capture_grace = 0.0
	elif _mouse_capture_grace > 0.0:
		_mouse_capture_grace -= delta
	else:
		_show_pause()


func _show_main_menu() -> void:
	_close_world()
	var menu := MainMenu.new(_show_scenarios, _open_settings, _quit)
	_present(Screen.MAIN, menu, menu.primary)


func _show_scenarios() -> void:
	_restore_fullscreen_from_click()
	_close_world()
	var menu := ScenarioMenu.new(_start_level, _show_main_menu, _unlock_all, maxi(0, _level_index))
	_present(Screen.SCENARIOS, menu, menu.primary)


func _unlock_all() -> void:
	Profile.unlock_all()
	_show_scenarios()


func _start_level(index: int) -> void:
	if not Progression.is_unlocked(index):
		return
	_close_world()
	_level_index = index

	var scenario := _scenario()
	var scene := scenario.scene if scenario.scene else PRACTICE_SET
	var instance := scene.instantiate()
	_world = instance as ScenarioWorld
	if not _world:
		instance.free()
		push_warning("Scenario scene must extend ScenarioWorld: %s" % scenario.id)
		_world = PRACTICE_SET.instantiate() as ScenarioWorld
	_world.configure(scenario)
	_world.development_tools = show_development_controls and OS.is_debug_build()
	_stage.add_child(_world)
	_world.succeeded.connect(_on_world_success.bind(_world), CONNECT_DEFERRED)
	_world.failed.connect(_on_world_failure.bind(_world), CONNECT_DEFERRED)

	var player := CAMERAMAN.instantiate() as Cameraman
	_stage.add_child(player)
	_world.prepare_player(player)
	_world.populate_crowd()
	_ui.hud.begin_take(_level_index + 1)
	_world.direction_changed.connect(_ui.hud.set_direction)
	_world.framing_changed.connect(_ui.hud.set_framed)
	_world.captions_changed.connect(_ui.hud.set_captions)
	if _world.playable_opening:
		_start_recording()
		return
	var slate := SceneSlate.new(
		scenario, "Opening Cutscene", "Skip Cutscene", _start_recording, 4.0, _show_record_ready
	)
	slate.primary.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_present(Screen.OPENING, slate, slate.primary)


func _show_record_ready() -> void:
	var slate := SceneSlate.new(_scenario(), "Camera Ready", "Start Recording", _start_recording)
	slate.primary.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_present(Screen.READY, slate, slate.primary)


func _start_recording() -> void:
	_world.start_recording()
	_mouse_capture_grace = 0.60
	_present(Screen.PLAYING, null)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _continue_scenario() -> void:
	_world.continue_simulation()
	_start_recording()


func _show_pause() -> void:
	var dialog := MenuDialog.new("Paused", "%02d  %s" % [_level_index + 1, _scenario().title])
	var resume := dialog.add_action("Resume", _start_recording, UiKit.Action.PRIMARY)
	resume.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS

	var choices := UiKit.row(10)
	dialog.body.add_child(choices)
	dialog.add_action("Restart Level", _restart_level, UiKit.Action.OUTLINE, choices)
	dialog.add_action("Settings", _open_settings, UiKit.Action.OUTLINE, choices)
	if _world.free_play:
		dialog.add_action("Scenario Results", _show_result.bind(true))
	dialog.add_action("Return to Main Menu", _show_main_menu)
	if show_development_controls and not _world.free_play:
		dialog.body.add_child(UiKit.rule())
		dialog.body.add_child(UiKit.label("Level testing", 17, UiKit.MUTED, UiKit.font_bold()))
		var testing := UiKit.row(10)
		dialog.body.add_child(testing)
		dialog.add_action("Fail Level", _fail_level, UiKit.Action.DANGER, testing)
		dialog.add_action("Succeed Level", _succeed_level, UiKit.Action.CONFIRM, testing)
	_present(Screen.PAUSED, dialog, dialog.primary)


func _open_settings() -> void:
	_restore_fullscreen_from_click()
	_settings_parent = _screen
	var options := SettingsMenu.new(_close_settings, _settings_parent == Screen.PAUSED)
	_present(Screen.SETTINGS, options, options.primary)


func _close_settings() -> void:
	Profile.flush()
	if _settings_parent == Screen.PAUSED:
		_show_pause()
	else:
		_show_main_menu()


func _restart_level() -> void:
	_start_level(_level_index)


func _on_world_success(world: ScenarioWorld) -> void:
	if (
		world == _world
		and _world
		and (not _world.free_play or not _world.terminal_result.is_empty())
		and _screen in [Screen.PLAYING, Screen.PAUSED]
	):
		_succeed_level()


func _on_world_failure(world: ScenarioWorld) -> void:
	if (
		world == _world
		and _world
		and not _world.free_play
		and _screen in [Screen.PLAYING, Screen.PAUSED]
	):
		_fail_level()


func _succeed_level() -> void:
	_result_detail = _world.take_summary()
	Profile.record_completion(_scenario().id)
	if _world.playable_ending:
		_show_result(true)
		return
	var finish := _show_result.bind(true)
	var slate := SceneSlate.new(
		_scenario(), "Ending Cutscene", "Skip Cutscene", finish, 3.0, finish
	)
	_present(Screen.ENDING, slate, slate.primary)


func _fail_level() -> void:
	_show_result(false)


func _show_result(success: bool) -> void:
	if not success:
		_close_world()
	var next := _level_index + 1
	var has_next := Progression.CAMPAIGN.contains(next)
	var terminal := success and not _world.terminal_result.is_empty()
	var title := "Level Failed"
	var caption := _scenario().title
	if success:
		title = "Level Complete" if has_next else "Campaign Complete"
		if not has_next:
			caption = "%d of %d scenarios completed" % [Progression.completed_count(), next]
	if terminal:
		title = _world.terminal_result

	var dialog := MenuDialog.new(title, caption, false)
	if not _result_detail.is_empty():
		dialog.body.add_child(UiKit.label(_result_detail, 18, UiKit.MUTED))
	if success and not terminal:
		var keep_playing := dialog.add_action("Continue", _continue_scenario, UiKit.Action.PRIMARY)
		keep_playing.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	if success and has_next:
		var next_style := UiKit.Action.PRIMARY if terminal else UiKit.Action.OUTLINE
		dialog.add_action("Continue to Next Level", _start_level.bind(next), next_style)
	var replay := "Replay Level" if success else "Retry Level"
	var replay_style := (
		UiKit.Action.OUTLINE if success and (has_next or not terminal) else UiKit.Action.PRIMARY
	)
	dialog.add_action(replay, _restart_level, replay_style)
	dialog.add_action("Scenario Select", _show_scenarios)
	_present(Screen.RESULT, dialog, dialog.primary)
	if success and (terminal or not _world.free_play):
		_ui.play_completion()


func _quit() -> void:
	if _quitting:
		return
	Profile.flush()
	if not OS.has_feature("web"):
		_quitting = true
		_ui.stop_audio()
		# Let the audio mixer release active streams before the engine shuts down.
		await get_tree().create_timer(0.10).timeout
		get_tree().quit()
		return
	DisplayOptions.apply_fullscreen(false)
	var dialog := MenuDialog.new(
		"Session Ended", "You can close this tab or return to the game.", false
	)
	dialog.add_action("Main Menu", _show_main_menu, UiKit.Action.PRIMARY)
	_present(Screen.QUIT, dialog, dialog.primary)


func _present(screen: Screen, menu: Control, primary: Control = null) -> void:
	_screen = screen
	var playing := screen == Screen.PLAYING
	var gameplay_settings := screen == Screen.SETTINGS and _settings_parent == Screen.PAUSED
	_ui.hud.visible = playing or screen == Screen.PAUSED or gameplay_settings
	_ui.hud.set_process(playing)
	if not playing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = not playing and _world != null
	set_process(playing)
	_ui.set_menu_music(_world == null and screen != Screen.QUIT)
	_ui.present(menu, primary)


func _close_world() -> void:
	for node in _stage.get_children():
		_stage.remove_child(node)
		node.queue_free()
	_world = null
	_result_detail = ""


func _scenario() -> ScenarioData:
	return Progression.CAMPAIGN.scenarios[_level_index]


func _on_focus_lost() -> void:
	Profile.flush()
	if _screen == Screen.PLAYING:
		_show_pause()


func _scale_interface() -> void:
	var window := get_window()
	var portrait := window.size.x < window.size.y * 1.05
	var canvas := PORTRAIT_SIZE if portrait else DESKTOP_SIZE
	if window.content_scale_size != canvas:
		window.content_scale_size = canvas


func _restore_fullscreen_from_click() -> void:
	if _restore_web_fullscreen:
		_restore_web_fullscreen = false
		DisplayOptions.apply_fullscreen(true)
