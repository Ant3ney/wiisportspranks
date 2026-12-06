extends Node

const WALK := &"move_forward"
const Phase := BaysideSecondTake.Phase

var _world: BaysideSecondTake
var _player: Cameraman
var _lines: Array[String] = []
var _line_times: Dictionary[String, float] = {}
var _cuts: Array[String] = []
var _edits: Array[String] = []
var _overlap := 0
var _look_down := false
var _capture_dir := ""
var _block_return := false

@onready var _game: Node = $Game
@onready var _host: Control = $Game/GameUi/MenuHost


func _ready() -> void:
	await get_tree().process_frame
	get_tree().node_added.connect(_select_authored_blocking)
	for argument in OS.get_cmdline_user_args():
		if argument == "blocked-return":
			_block_return = true
		else:
			_capture_dir = argument
	_press("Play")
	assert(_button("Scenario02").disabled)
	Profile.record_completion(Progression.CAMPAIGN.scenarios[0].id)
	_press("MainMenu")
	_press("Play")
	assert(not _button("Scenario02").disabled and _button("Scenario03").disabled)
	_press("Scenario02")
	_connect_take()
	assert(_world.scenario.title == "I'm on Your Side, Bro")
	assert(_player.camera.is_current() and _world.phase == Phase.OPENING)
	assert(_world._audio._pickups.size() == 1)
	for actor: BaysideCastActor in [_world._dex, _world._ricky, _world._guard, _world._manager]:
		assert(actor.listener.get_parent() == actor and not actor.listener.is_current())
	assert(_world._actor("manager")._npc.look == BaysideShoppers.MANAGER_LOOK)
	assert(_world._actor("cal")._npc.look.parts[&"hair"] == &"quiff")
	assert(_world._actor("leila")._npc.look.parts[&"accessory"] == &"round_glasses")
	_aim(_player.camera.global_position + Vector3.DOWN)
	await _line("l2_rolling")
	await _line("l2_same_store", 18.0)
	assert(_world.phase == Phase.INTRO and _world._actor_quality(_world._dex) == 0.0)
	_aim(_world._dex.chest())
	await _seconds(0.42)
	_assert_store_gesture()
	await _capture("00-store-gesture")
	await _line("l2_community", 31.0)
	assert(_world._audio._pickups.size() == 2)
	var ricky_pickup := _world._audio._pickups[1]
	assert(ricky_pickup.source == _world._ricky.listener)
	assert(ricky_pickup.viewport.audio_listener_enable_3d and ricky_pickup.listener.is_current())
	assert(_player.listener.is_current())
	await _seconds(0.53)
	assert(_world._ricky._face_weights.get(&"deadpan", 0.0) > 0.4)
	assert(_world._ricky.basket != null)
	await _capture("01-ricky-introduction")
	await _wait_phase(Phase.ENTRY, 25.0)
	assert(_world._ricky.walking())

	await _walk(
		[
			Vector2(169.2, 117.05),
			Vector2(167, 119.12),
			Vector2(167, 126.3),
			Vector2(167, 135.54),
			Vector2(173.28, 135.5),
			Vector2(173.32, 139.77)
		]
	)
	await _wait_phase(Phase.CEREAL)
	var cal_cart := _world._shoppers.encounters[0].cart
	var home := cal_cart.position
	assert(cal_cart.shove_count == 0 and cal_cart.position == home)
	_aim(_world._dex.chest())
	await _line("l2_cereal_thanks", 34.0)
	assert(cal_cart.position.distance_to(home) > 1.0)
	var reaction := _line_times["l2_cereal_hey"] - float(_world._dialogue._beats["cart_contact"])
	assert(reaction > 0.13 and reaction < 0.29, "Cal reacts as the cart moves.")
	assert(_attitude("cal", "dex") == -2 and _attitude("cal", "ricky") == 2)
	await _capture("02-cereal")
	await _line("l2_cereal_breakfast")
	assert(_attitude("cal", "ricky") < 0)
	await _wait_phase(Phase.TO_PANTRY, 22.0)
	await _line("l2_already", 20.0)

	await _walk(
		[
			Vector2(174.02, 140.67),
			Vector2(174.21, 146.82),
			Vector2(173.94, 149.69),
			Vector2(182.16, 149.62),
			Vector2(181.94, 147.82)
		]
	)
	await _wait_phase(Phase.FRIENDSHIP)
	if _block_return:
		_world._actor("tariq").face(BaysideShoppers.at(184.64, 144.28))
	_aim(_world._dex.chest())
	await _line("l2_friend_hey", 19.0)
	await _seconds(0.48)
	_aim_only_at_ricky()
	var recorded := _world._highlights.seconds_for("friendship")
	await _seconds(1.10)
	var ricky_clip := _world._highlights.seconds_for("friendship")
	assert(ricky_clip > recorded + 0.4, "Ricky earns views while Dex is out of frame.")
	await _capture("03-ricky-only")
	_aim(_player.camera.global_position + Vector3.DOWN * 3.0)
	await _line("l2_friend_finally", 24.0)
	assert(_lines.has("l2_friend_saw") != _lines.has("l2_friend_heard"))
	assert(_lines.has("l2_friend_heard") == _block_return)
	assert(_attitude("tariq", "ricky") == 2)
	await _line("l2_friend_agreed", 40.0)
	await _pause_in_take()
	assert(_attitude("tariq", "ricky") <= -2)
	await _line("l2_friend_dont", 23.0)
	assert(_world._shoppers.encounters[1].cart.shove_count == 1)
	assert(
		not _world._shoppers.people["tariq"].actor.position.is_equal_approx(
			BaysideShoppers.at(183.24, 144.28)
		)
	)
	assert(is_equal_approx(_world._highlights.seconds_for("friendship"), ricky_clip))
	await _wait_phase(Phase.TO_PRODUCE)

	await _walk(
		[
			Vector2(181.49, 142.1),
			Vector2(182.06, 136.10),
			Vector2(181.13, 135.68),
			Vector2(167.8, 135.50),
			Vector2(167.70, 137.24)
		]
	)
	await _line("l2_between_staff", 28.0)
	assert(_world._dialogue.flags.get("clerk_noticed", false) and _lines.has("l2_between_radio"))
	await _wait_phase(Phase.PRODUCE)
	_aim(_world._dex.chest())
	if _block_return:
		await _line("l2_produce_again", 30.0)
		await _walk([Vector2(166.97, 139.90), Vector2(165.85, 140.96)], false)
	await _line("l2_produce_putback", 51.0)
	await _line("l2_produce_thanks", 16.0)
	assert(_world._dialogue.flags.get("cart_restored", false) != _block_return)
	assert(_world._cart.shove_count == 1)
	assert((_world._cart.position.distance_to(_world._cart_home) < 0.15) != _block_return)
	assert(_attitude("mara", "dex") > 0)
	await _capture("04-returned-cart")
	if _block_return:
		assert(_lines.has("l2_produce_clear"))
		await _walk([Vector2(166.49, 139.86), Vector2(167.70, 137.24)], false)
	_aim(BaysideShoppers.at(166.15, 141.4) + Vector3.UP * 1.11)
	await _line("l2_guard_mara_start", 110.0)
	assert(_attitude("guard", "ricky") < _attitude("guard", "dex"))
	await _line("l2_guard_that_camera", 75.0)
	assert(_cuts.has("mara") and _cuts.has("guard"))
	await _capture("05-security")
	await _line("l2_return_recognizes", 63.0)
	assert(_world._dialogue.flags.get("tariq_remembers", false))
	await _line("l2_manager_including", 100.0)
	assert(_lines.has("l2_manager_again") and _lines.has("l2_guard_voice"))
	assert(_overlap >= 7)
	await _capture("06-manager")
	await _wait_phase(Phase.EXIT, 16.0)
	assert(_world._highlights.seconds_for("cereal") >= 2.0)
	assert(_world._highlights.seconds_for("produce") >= 2.0)
	assert(_world._highlights.views() > 0 and "views" in _world.take_summary())

	await _walk(
		[
			Vector2(168.23, 135.08),
			Vector2(173.50, 134.14),
			Vector2(176.44, 132.89),
			Vector2(176.05, 129.10),
			Vector2(173, 126.55),
			Vector2(173, 122.15),
			Vector2(173, 116.05)
		],
		false
	)
	await _walk([Vector2(178.56, 115.74)], false)
	await _wait_phase(Phase.OUTRO, 32.0)
	_aim(_world._dex.chest())
	await _line("l2_out_good", 38.0)
	assert(_world._dialogue.flags.get("guard_inside", false))
	assert(_world._ricky.basket != null, "Ricky takes his basket to the plaza.")
	_aim((_world._dex.head() + _world._ricky.head()) * 0.5 - Vector3.UP * 0.26)
	await _capture("07-break-character")
	await _wait_until(func() -> bool: return Progression.is_completed(1), "Saved level", 33.0)
	assert(_edits.count("bass") == 3 and _edits.has("static") and _edits.back() == "pop")
	assert(Progression.is_unlocked(2) and not Progression.is_unlocked(3))
	assert(get_tree().paused and _button("Continue") and _button("ContinueToNextLevel"))
	if not _capture_dir.is_empty():
		await get_tree().create_timer(0.35).timeout
		await _capture("08-result")

	_press("ReplayLevel")
	_connect_take()
	assert(_world._shoppers.encounters[0].cart.position == home)
	assert(_attitude("tariq", "ricky") == 0 and _world._highlights.views() == 0)
	_aim(_world._dex.chest())
	await _line("l2_same_store", 20.0)
	var abandoned: WeakRef = weakref(_world)
	_pause()
	_press("RestartLevel")
	_connect_take()
	await _seconds(0.1)
	assert(abandoned.get_ref() == null and _world._dialogue.scene.is_empty())
	assert(not _world._dialogue.flags.has("clerk_noticed"))
	assert(Progression.is_unlocked(2))
	_pause()
	_press("ReturnToMainMenu")
	print(
		"PASS Level 2 introduction, cart return, witness memories, Ricky-only footage, escort, restart and unlock"
	)
	# Fixed FPS advances the game clock faster than the audio mixer drains.
	var release_at := Time.get_ticks_msec() + 120
	while Time.get_ticks_msec() < release_at:
		await get_tree().process_frame
	_press("Quit")


func _connect_take() -> void:
	_world = _game.get_node("Stage").get_child(0) as BaysideSecondTake
	_player = _game.get_node("Stage/Cameraman")
	_lines.clear()
	_line_times.clear()
	_cuts.clear()
	_edits.clear()
	_overlap = 0
	assert(_player.listener.is_current())
	_world._dialogue.edit_reached.connect(
		func(effect: String) -> void:
			var player := _world._audio._edit
			assert(player.playing and player.stream == BaysideTakeAudio.EDITS[effect])
			_edits.append(effect)
	)
	_world._dialogue.line_started.connect(
		func(
			line: Dictionary, audio: AudioStream, mouth: Array, _offset: float, _duration: float
		) -> void:
			assert(audio and not mouth.is_empty(), "Missing recorded line %s" % line["id"])
			_lines.append(line["id"])
			_line_times[line["id"]] = _world._dialogue.elapsed
	)
	_world._dialogue.speaker_cut.connect(func(speaker: String) -> void: _cuts.append(speaker))
	_world.captions_changed.connect(
		func(lines: Array[String]) -> void:
			if lines.size() == 2:
				_overlap += 1
	)
	if DisplayServer.get_name() == "headless":
		_game.set_process(false)


func _attitude(id: String, subject: String) -> int:
	return _world._shoppers.people[id].awareness.attitude(subject)


func _pause_in_take() -> void:
	_pause()
	var paused_at := _world._dialogue.elapsed
	await get_tree().create_timer(0.4).timeout
	assert(is_equal_approx(_world._dialogue.elapsed, paused_at))
	_press("Resume")
	if DisplayServer.get_name() == "headless":
		_game.set_process(false)


func _pause() -> void:
	var input := InputEventAction.new()
	input.action = &"pause_game"
	input.pressed = true
	get_viewport().push_input(input)
	assert(get_tree().paused and _button("Resume") != null)


func _walk(points: Array[Vector2], look_at_floor := true) -> void:
	_look_down = look_at_floor
	for point in points:
		var start := _player.position
		var destination := Vector3(point.x, start.y, -point.y)
		var found := false
		Input.action_press(WALK)
		for frame in ceili((start.distance_to(destination) / Cameraman.WALK_SPEED + 3.5) * 60.0):
			_aim(destination + Vector3.UP * 1.32)
			if _player.position.distance_to(destination) < 0.29:
				found = true
				break
			await get_tree().physics_frame
		Input.action_release(WALK)
		assert(
			found,
			"Blocked while walking from %s toward %s at %s" % [start, point, _player.position]
		)
		await _seconds(0.24)
	_look_down = false


func _aim(at: Vector3) -> void:
	var offset := at - _player.camera.global_position
	_player.rotation.y = atan2(-offset.x, -offset.z)
	_player.camera.rotation.x = (
		-1.12 if _look_down else atan2(offset.y, Vector2(offset.x, offset.z).length())
	)


func _aim_only_at_ricky() -> void:
	_aim(_world._ricky.head())
	var initial := _player.rotation.y
	var ricky := _world._ricky
	for offset in [0.0, 0.20, -0.20, 0.36, -0.36, 0.50, -0.50, 0.62, -0.62]:
		_player.rotation.y = initial + offset
		if _world._actor_quality(_world._dex) == 0.0 and _world._actor_quality(ricky) > 0.0:
			return
	assert(false, "Could not find a shot containing Ricky without Dex")


func _assert_store_gesture() -> void:
	var dex := _world._dex
	assert(dex.pose.gesture == "indicate" and dex.pose.gesture_weight > 0.85)
	var raised_hands := 0
	for index in dex.pose._arms.size():
		var arm := dex.pose._arms[index]
		var shoulder := dex._rig.get_bone_global_pose(arm.x).origin
		var palm := dex._rig.to_local(dex.pose.palms[index])
		if palm.y > shoulder.y - 0.07:
			assert(
				palm.z > shoulder.z + 0.06, "Dex keeps the raised hand in front of his shoulder."
			)
			raised_hands += 1
	assert(raised_hands == 1)


func _seconds(time: float) -> void:
	await get_tree().create_timer(time, false, true).timeout


func _line(id: String, timeout := 13.0) -> void:
	await _wait_until(func() -> bool: return _lines.has(id), id, timeout)


func _wait_phase(expected: BaysideSecondTake.Phase, timeout := 25.0) -> void:
	await _wait_until(
		func() -> bool: return _world.phase == expected, Phase.keys()[expected], timeout
	)
	print(Phase.keys()[expected])


func _wait_until(condition: Callable, goal: String, timeout: float) -> void:
	for frame in ceili(timeout * Engine.physics_ticks_per_second):
		if condition.call():
			return
		await get_tree().physics_frame
	get_tree().quit(1)
	assert(
		false,
		(
			"Waiting for %s in %s at %s, Dex %s, Ricky %s, last line %s"
			% [
				goal,
				Phase.keys()[_world.phase],
				_player.position,
				_world._dex.position,
				_world._ricky.position,
				_lines.back() if _lines else "none"
			]
		)
	)


func _capture(name: String) -> void:
	if _capture_dir.is_empty():
		return
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	var image := get_viewport().get_texture().get_image()
	assert(image.save_png(_capture_dir.path_join(name + ".png")) == OK)


func _button(name: String) -> Button:
	return _host.find_child(name, true, false) as Button


func _press(name: String) -> void:
	var button := _button(name)
	assert(button and not button.disabled, name)
	button.pressed.emit()


func _select_authored_blocking(node: Node) -> void:
	if node is BaysideTake:
		node.randomized_cart_pranks = false
