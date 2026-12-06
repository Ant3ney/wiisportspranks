extends Node

@onready var _game: Node = $Game
@onready var _host: Control = $Game/GameUi/MenuHost
@onready var _hud: RecordingHud = $Game/GameUi/RecordingHud


func _ready() -> void:
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	match args[0] if not args.is_empty() else "campaign":
		"campaign":
			await _walk_campaign()
		"relaunch":
			_check_relaunch()
		"unlock":
			_check_unlock_all()
		"unlock-relaunch":
			assert(Profile.all_unlocked)
			assert(Progression.completed_count() == 0)
			assert(Progression.is_unlocked(13))
		"controls":
			await _check_controls()
		_:
			push_error("Unknown campaign smoke test")
			get_tree().quit(1)
			return
	print("PASS  ", args)
	get_tree().quit()


func _walk_campaign() -> void:
	assert(Progression.CAMPAIGN.scenarios.size() == 14)
	assert(Progression.completed_count() == 0 and not Profile.all_unlocked)
	_press("Settings")
	_slider("MasterVolume").value = 0.42
	_slider("MouseSensitivity").value = 1.75
	_press("Back")
	assert(is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.42)))

	_press("Play")
	assert(not _button("Scenario01").disabled and _button("Scenario02").disabled)
	_button("Scenario02").pressed.emit()
	assert(_host.get_child(0) is ScenarioMenu)
	_press("Scenario01")
	assert(_hud.visible and not get_tree().paused)
	await get_tree().create_timer(0.20).timeout
	var recorded := _hud.elapsed
	_pause()
	assert(get_tree().paused and recorded > 0.0)
	await get_tree().create_timer(0.1).timeout
	assert(is_equal_approx(_hud.elapsed, recorded))
	_press("Settings")
	assert(get_tree().paused)
	_press("Back")
	_press("Resume")
	assert(not get_tree().paused)
	_pause()
	_press("RestartLevel")
	assert(is_zero_approx(_hud.elapsed))
	_pause()
	_press("FailLevel")
	assert(Progression.completed_count() == 0 and not Progression.is_unlocked(1))
	_press("RetryLevel")

	for index in range(14):
		assert(Progression.is_unlocked(index))
		assert(
			_game.get_node("Stage").get_child(0).scenario == Progression.CAMPAIGN.scenarios[index]
		)
		if index > 0:
			_press("SkipCutscene")
		_pause()
		_press("SucceedLevel")
		assert(Progression.is_completed(index) and Progression.completed_count() == index + 1)
		if index > 0:
			_press("SkipCutscene")
		if index < 13:
			_press("ContinueToNextLevel")
		else:
			assert(_button("ContinueToNextLevel") == null)
			assert(_has_label("Campaign Complete"))
			_press("ScenarioSelect")

	_press("Scenario01")
	_pause()
	_press("FailLevel")
	_press("ScenarioSelect")
	assert(Progression.completed_count() == 14)
	assert(not Profile.all_unlocked)
	_press("MainMenu")


func _check_relaunch() -> void:
	assert(Progression.completed_count() == 14)
	assert(is_equal_approx(Profile.volume, 0.42))
	assert(is_equal_approx(Profile.sensitivity, 1.75))
	_press("Play")
	assert(not _button("Scenario14").disabled)


func _check_unlock_all() -> void:
	assert(Progression.completed_count() == 0 and not Profile.all_unlocked)
	_press("Play")
	assert(_button("Scenario14").disabled)
	_press("UnlockAll")
	assert(not _button("Scenario14").disabled)
	_press("Scenario14")
	_press("SkipCutscene")
	_pause()
	_press("FailLevel")
	assert(Progression.completed_count() == 0 and Profile.all_unlocked)


func _check_controls() -> void:
	_press("Play")
	_press("UnlockAll")
	_press("Scenario02")
	_press("SkipCutscene")
	await get_tree().process_frame
	assert(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	var player: Cameraman = _game.get_node("Stage/Cameraman")
	var initial := player.position
	var camera_at_rest := player.camera.position
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(62, -40)
	get_viewport().push_input(motion)
	assert(player.rotation.y < -0.1 and player.camera.rotation.x > 0.05)
	var aimed_pitch := player.camera.rotation.x
	player.rotation.y = 0.0

	_set_key(KEY_D, true)
	await get_tree().create_timer(0.20, false, true).timeout
	assert(player.velocity.x > 0.0 and player.velocity.x < Cameraman.WALK_SPEED)
	await get_tree().create_timer(0.27, false, true).timeout
	assert(player.position.x > initial.x + 0.8)
	assert(is_equal_approx(player.velocity.x, Cameraman.WALK_SPEED))
	assert(player.camera.position.distance_to(camera_at_rest) > 0.003)
	assert(is_equal_approx(player.camera.rotation.x, aimed_pitch))

	_set_key(KEY_SHIFT, true)
	await get_tree().create_timer(0.23, false, true).timeout
	var gained_speed := player.velocity.x - Cameraman.WALK_SPEED
	assert(gained_speed > 0.0 and player.velocity.x < Cameraman.SPRINT_SPEED)
	await get_tree().create_timer(0.32, false, true).timeout
	assert(is_equal_approx(player.velocity.x, Cameraman.SPRINT_SPEED))

	_set_key(KEY_D, false)
	_set_key(KEY_SHIFT, false)
	var braking_start := player.position.x
	await get_tree().create_timer(0.23, false, true).timeout
	assert(player.position.x > braking_start + 0.5)
	assert(player.velocity.x > 0.0 and Cameraman.SPRINT_SPEED - player.velocity.x > gained_speed)
	await get_tree().create_timer(0.35, false, true).timeout
	assert(is_zero_approx(player.velocity.x))
	assert(player.camera.position.is_equal_approx(camera_at_rest))

	_set_key(KEY_SHIFT, true)
	_set_key(KEY_D, true)
	await get_tree().create_timer(0.60, false, true).timeout
	assert(player.velocity.x > Cameraman.WALK_SPEED)
	_set_key(KEY_D, false)
	_set_key(KEY_S, true)
	await get_tree().create_timer(0.24, false, true).timeout
	assert(is_zero_approx(player.velocity.x))
	assert(player.velocity.z > 0.0 and player.velocity.z < Cameraman.WALK_SPEED)
	await get_tree().create_timer(1.30, false, true).timeout
	assert(player.position.z > 11.0 and player.position.z < 11.6)
	assert(player.is_on_floor() and player.is_on_wall())
	assert(player.camera.position.is_equal_approx(camera_at_rest))
	_set_key(KEY_SHIFT, false)
	_set_key(KEY_S, false)
	_pause()
	assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	var stopped := player.position
	await get_tree().create_timer(0.2).timeout
	assert(player.position.is_equal_approx(stopped))


func _set_key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _pause() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	get_viewport().push_input(event)
	assert(_button("Resume") != null)


func _press(button_name: String) -> void:
	var button := _button(button_name)
	assert(button != null and not button.disabled, button_name)
	button.pressed.emit()


func _button(button_name: String) -> Button:
	return _host.find_child(button_name, true, false) as Button


func _slider(slider_name: String) -> HSlider:
	return _host.find_child(slider_name, true, false) as HSlider


func _has_label(copy: String) -> bool:
	for node in _host.find_children("*", "Label", true, false):
		if node.text == copy:
			return true
	return false
