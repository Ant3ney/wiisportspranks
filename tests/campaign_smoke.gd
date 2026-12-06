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
	var bayside_player: Cameraman = _game.get_node("Stage/Cameraman")
	assert(
		bayside_player.movement_audio.footstep_at.call(Vector3(175.0, 0.12, -135.0))
		in BaysideTakeAudio.TILE_STEPS
	)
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
	assert(_button("Continue") == null and _game._world == null)
	_press("RetryLevel")

	for index in range(14):
		assert(Progression.is_unlocked(index))
		assert(
			_game.get_node("Stage").get_child(0).scenario == Progression.CAMPAIGN.scenarios[index]
		)
		if index >= 2:
			_press("SkipCutscene")
		_pause()
		_press("SucceedLevel")
		assert(Progression.is_completed(index) and Progression.completed_count() == index + 1)
		if index >= 2:
			_press("SkipCutscene")
		if index in [0, 2, 13]:
			await _continue_from_result()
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


func _continue_from_result() -> void:
	var world: ScenarioWorld = _game._world
	var player: Cameraman = _game.get_node("Stage/Cameraman")
	var position := player.global_position
	var elapsed := _hud.elapsed
	var completions := Progression.completed_count()
	assert(world.is_inside_tree() and get_tree().paused)
	await get_tree().process_frame
	assert(_button("Continue").has_focus())
	_press("Continue")
	assert(_game._world == world and player.camera.is_current() and world.free_play)
	assert(player.global_position == position and _hud.elapsed == elapsed)
	assert(not get_tree().paused and _hud.visible)
	_pause()
	_press("ScenarioResults")
	assert(
		get_tree().paused and _game._world == world and Progression.completed_count() == completions
	)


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
	_press("Scenario12")
	_press("SkipCutscene")
	await get_tree().process_frame
	assert(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	var player: Cameraman = _game.get_node("Stage/Cameraman")
	var scene_blur: ColorRect = player.get_node("CameraEffects/SceneBlur")
	var left_step: AudioStreamPlayer3D = player.get_node("MovementAudio/LeftStep")
	var breath: AudioStreamPlayer = player.get_node("MovementAudio/Breath")
	var initial := player.position
	var camera_at_rest := player.camera.position
	await get_tree().create_timer(0.08, false, true).timeout
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(62, -40)
	get_viewport().push_input(motion)
	assert(player.rotation.y < -0.1 and player.camera.rotation.x > 0.05)
	var aimed_pitch := player.camera.rotation.x
	await get_tree().create_timer(0.04, false, true).timeout
	assert(scene_blur.visible, "A camera pan produces motion blur")
	player.rotation.y = 0.0

	_set_key(KEY_D, true)
	await get_tree().create_timer(0.20, false, true).timeout
	assert(player.velocity.x > 0.0 and player.velocity.x < Cameraman.WALK_SPEED)
	await get_tree().create_timer(0.27, false, true).timeout
	assert(player.position.x > initial.x + 0.8)
	assert(is_equal_approx(player.velocity.x, Cameraman.WALK_SPEED))
	assert(player.camera.position.distance_to(camera_at_rest) > 0.003)
	assert(is_equal_approx(player.camera.rotation.x, aimed_pitch))
	assert(scene_blur.visible, "Walking produces motion blur")
	assert(left_step.stream in CameramanAudio.PAVING_STEPS, "Walking plays a player footstep")
	assert(not breath.playing, "Walking leaves the player breathing quietly")

	_set_key(KEY_SHIFT, true)
	await get_tree().create_timer(0.23, false, true).timeout
	var gained_speed := player.velocity.x - Cameraman.WALK_SPEED
	assert(gained_speed > 0.0 and player.velocity.x < Cameraman.SPRINT_SPEED)
	await get_tree().create_timer(0.32, false, true).timeout
	assert(is_equal_approx(player.velocity.x, Cameraman.SPRINT_SPEED))
	assert(breath.playing and (breath.stream as AudioStreamOggVorbis).loop)
	var sprint_breath := breath.volume_linear

	_set_key(KEY_D, false)
	_set_key(KEY_SHIFT, false)
	var braking_start := player.position.x
	await get_tree().create_timer(0.23, false, true).timeout
	assert(player.position.x > braking_start + 0.5)
	assert(player.velocity.x > 0.0 and Cameraman.SPRINT_SPEED - player.velocity.x > gained_speed)
	assert(breath.playing and breath.volume_linear < sprint_breath, "Breath fades on recovery")
	await get_tree().create_timer(0.35, false, true).timeout
	assert(is_zero_approx(player.velocity.x))
	assert(player.camera.position.is_equal_approx(camera_at_rest))
	assert(not scene_blur.visible, "The camera clears after stopping")
	await get_tree().create_timer(0.30, false, true).timeout
	assert(not breath.playing, "Breathing settles at rest")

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
	await get_tree().create_timer(1.0, false, true).timeout
	assert(not breath.playing, "Sprinting into a wall lets breathing settle")
	_set_key(KEY_SHIFT, false)
	_set_key(KEY_S, false)
	await _check_traversal(player, initial)
	await _check_zoom(player)
	await _check_hit_feedback(player)
	_pause()
	assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	var stopped := player.position
	await get_tree().create_timer(0.2).timeout
	assert(player.position.is_equal_approx(stopped))


func _check_traversal(player: Cameraman, start: Vector3) -> void:
	var world: Node3D = _game.get_node("Stage").get_child(0)
	var geometry := SetGeometry.new(world)
	geometry.collider(Vector3(2.0, 0.55, start.z), Vector3(1.0, 1.10, 2.0))
	geometry.collider(Vector3(-2.0, 1.30, start.z), Vector3(1.6, 0.20, 2.0))
	player.position = start
	player.velocity = Vector3.ZERO
	await get_tree().create_timer(0.15, false, true).timeout
	var eye_height := player.camera.position.y
	var takeoff: AudioStreamPlayer = player.get_node("MovementAudio/Takeoff")
	var next_foot := player.movement_audio._foot
	_set_key(KEY_SPACE, true)
	await get_tree().create_timer(0.06, false, true).timeout
	assert(takeoff.playing, "The jump plays a takeoff cue")
	await get_tree().create_timer(0.17, false, true).timeout
	assert(player.position.y > 0.55 and not player.is_on_floor(), "Jump leaves the floor")
	_set_key(KEY_SPACE, false)
	await get_tree().create_timer(0.70, false, true).timeout
	assert(player.is_on_floor(), "Jump lands on the floor")
	assert(player.movement_audio._foot != next_foot, "The jump plays a landing footfall")

	_set_key(KEY_C, true)
	_set_key(KEY_SHIFT, true)
	_set_key(KEY_A, true)
	await get_tree().create_timer(0.95, false, true).timeout
	assert(player.position.x < -1.4 and player.position.x > -2.4, "Crouch fits under the shelf")
	assert(is_equal_approx(player.velocity.x, -Cameraman.CROUCH_SPEED))
	_set_key(KEY_A, false)
	_set_key(KEY_SHIFT, false)
	_set_key(KEY_C, false)
	await get_tree().create_timer(0.25, false, true).timeout
	assert(player.camera.position.y < eye_height - 0.45, "Shelf keeps the player crouched")

	_set_key(KEY_D, true)
	await get_tree().create_timer(1.40, false, true).timeout
	assert(is_equal_approx(player.camera.position.y, eye_height), "Player stands in clear space")
	assert(player.position.x > 1.10 and player.position.x < 1.25, "Player reaches the ledge")
	_set_key(KEY_SPACE, true)
	await get_tree().create_timer(0.10, false, true).timeout
	_set_key(KEY_SPACE, false)
	_set_key(KEY_D, false)
	await get_tree().create_timer(0.50, false, true).timeout
	assert(
		player.position.x > 1.60 and player.position.y > 1.08 and player.is_on_floor(),
		"Clamber lands on the ledge"
	)

	geometry.collider(Vector3(2.0, 2.35, start.z), Vector3(1.0, 0.20, 2.0))
	player.position = start + Vector3.RIGHT
	player.velocity = Vector3.ZERO
	_set_key(KEY_D, true)
	await get_tree().create_timer(0.30, false, true).timeout
	_set_key(KEY_SPACE, true)
	await get_tree().create_timer(0.40, false, true).timeout
	assert(player.position.x < 1.25 and player.position.y < 0.95, "Overhang blocks clamber")
	_set_key(KEY_SPACE, false)
	_set_key(KEY_D, false)


func _check_zoom(player: Cameraman) -> void:
	var base_fov := 58.0
	var blur: ColorRect = player.get_node("CameraEffects/SceneBlur")
	var material: ShaderMaterial = blur.material
	var motor: AudioStreamPlayer = player.get_node("CameraEffects/ZoomMotor")
	player.camera.fov = base_fov
	assert(is_zero_approx(material.get_shader_parameter("blur_lod")), "The camera starts in focus")
	for _notch in range(5):
		_scroll(MOUSE_BUTTON_WHEEL_UP)
	await get_tree().create_timer(0.06, false, true).timeout
	assert(material.get_shader_parameter("blur_lod") > 0.0 and player.camera.fov < base_fov)
	assert(motor.playing and motor.stream == CameramanEffects.ZOOM_IN_SOUND)
	await get_tree().create_timer(0.45, false, true).timeout
	var old_limit := base_fov * 0.50
	assert(is_equal_approx(player.camera.fov, old_limit), "The first five steps use the level lens")
	assert(is_zero_approx(material.get_shader_parameter("blur_lod")))
	assert(not motor.playing, "The zoom motor stops as the lens settles")

	for _notch in range(12):
		_scroll(MOUSE_BUTTON_WHEEL_UP)
	await get_tree().create_timer(0.60, false, true).timeout
	var limit := player.camera.fov
	var magnification := tan(deg_to_rad(old_limit * 0.5)) / tan(deg_to_rad(limit * 0.5))
	assert(is_equal_approx(magnification, 10.0), "The new zoom limit magnifies ten times further")
	assert(is_zero_approx(material.get_shader_parameter("blur_lod")))
	_scroll(MOUSE_BUTTON_WHEEL_UP)
	await get_tree().create_timer(0.05, false, true).timeout
	assert(not motor.playing and is_equal_approx(player.camera.fov, limit))

	for _notch in range(15):
		_scroll(MOUSE_BUTTON_WHEEL_DOWN)
	await get_tree().create_timer(0.06, false, true).timeout
	assert(material.get_shader_parameter("blur_lod") > 0.0 and player.camera.fov > limit)
	assert(motor.playing and motor.stream == CameramanEffects.ZOOM_OUT_SOUND)
	_pause()
	assert(not blur.visible, "A paused zoom is in focus")
	_press("Resume")
	await get_tree().create_timer(0.60, false, true).timeout
	assert(is_equal_approx(player.camera.fov, base_fov), "Zoom out returns to the level lens")
	assert(not blur.visible, "The shot refocuses after zooming out")
	_scroll(MOUSE_BUTTON_WHEEL_DOWN)
	await get_tree().create_timer(0.18, false, true).timeout
	assert(player.camera.fov > base_fov, "Zoom out widens the shot")


func _check_hit_feedback(player: Cameraman) -> void:
	var effects: CameramanEffects = player.get_node("CameraEffects")
	var rig: Node3D = player.get_node("CameraRig")
	var damage: ColorRect = effects.get_node("Damage")
	var glass: TextureRect = effects.get_node("CrackedGlass")
	var aim := player.camera.rotation
	player.react_to_impact(
		player.camera.global_position - player.camera.global_basis.z, CameramanEffects.Hit.SHOVE
	)
	await get_tree().create_timer(0.04, false, true).timeout
	var shove := rig.rotation.length()
	assert(shove > 0.05 and damage.visible and not glass.visible)
	await get_tree().create_timer(0.65, false, true).timeout
	assert(not damage.visible and rig.rotation.is_zero_approx())
	assert(player.camera.rotation.is_equal_approx(aim), "Recoil leaves the aim intact")

	player.react_to_impact(
		player.camera.global_position - player.camera.global_basis.z, CameramanEffects.Hit.PUNCH
	)
	await get_tree().create_timer(0.04, false, true).timeout
	var punch := rig.rotation.length()
	assert(punch > shove and damage.visible and not glass.visible)
	await get_tree().create_timer(0.65, false, true).timeout

	effects._crack_rng.seed = 0
	player.react_to_impact(
		player.camera.global_position + player.camera.global_basis.x, CameramanEffects.Hit.BATON
	)
	await get_tree().create_timer(0.04, false, true).timeout
	assert(rig.rotation.length() > punch and damage.visible and not glass.visible)
	await get_tree().create_timer(0.75, false, true).timeout
	var frontal := player.camera.global_position - player.camera.global_basis.z
	effects._crack_rng.seed = 2
	player.react_to_impact(frontal, CameramanEffects.Hit.BATON)
	assert(not glass.visible, "A frontal baton strike can leave the glass intact")
	effects._crack_rng.seed = 0
	player.react_to_impact(frontal, CameramanEffects.Hit.BATON)
	assert(glass.visible, "A frontal baton strike can crack the glass")
	await get_tree().create_timer(0.75, false, true).timeout
	assert(glass.visible and not damage.visible, "The cracks persist after the flash fades")


func _scroll(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	get_viewport().push_input(event)


func _set_key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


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
