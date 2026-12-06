extends Node

const WALK := &"move_forward"
const TOLERANCE := 0.07
var _world: BaysideLevel
var _player: Cameraman
var _look_down := false
var _lines: Array[String] = []
var _line_times: Dictionary[String, float] = {}
var _edit_times: Dictionary[String, float] = {}
var _overlap := false
var _capture_dir := ""

@onready var _game: Node = $Game
@onready var _host: Control = $Game/GameUi/MenuHost


func _ready() -> void:
	await get_tree().process_frame
	get_tree().node_added.connect(_select_authored_blocking)
	if not OS.get_cmdline_user_args().is_empty():
		_capture_dir = OS.get_cmdline_user_args()[0]
	_press("Play")
	_press("Scenario01")
	_connect_take()
	assert(_world.scenario.id == "first-day")
	assert(_player.position.is_equal_approx(Vector3(182, 0.12, -115.5)))
	assert(_player.camera.far > 2900.0)
	assert(get_viewport().get_camera_3d() == _player.camera)
	assert(_world._audio._pickups.size() == 1)
	assert(_world._audio._pickups[0].source == _world._dex.listener)
	var marcos := _world._actor("marcos")
	assert(marcos.listener.global_position.is_equal_approx(marcos.head()))
	assert(not marcos.listener.is_current() and marcos.listener != _world._dex.listener)
	await _seconds(0.08)
	_measure_site()
	await _capture("01-opening")
	await _stop_cart_at_shelf()
	await _path([Vector2(179.75, 114), Vector2(179.75, 110.5), Vector2(179.75, 115)])
	assert(absf(_player.position.y - 0.12) < TOLERANCE)
	await _walk_to(Vector2(182, 115.5))
	_aim(Vector2(186, 113))
	await _wait_until(func() -> bool: return _lines.has("youtube_plan"), "Dex's introduction", 24.0)
	assert(_world._actor_quality(_world._dex) == 0.0 and _lines.has("over_here"))
	_aim(Vector2(177, 117.5))
	await _capture("02-intro")
	await _phase(BaysideLevel.Phase.ENTRY)

	_look_down = true
	await _path(
		[
			Vector2(169, 117.1),
			Vector2(167, 119.2),
			Vector2(167, 122.5),
			Vector2(167, 125.8),
			Vector2(167.98, 127.29),
			Vector2(167.98, 134.32),
			Vector2(167, 135.5),
			Vector2(177.61, 135.5),
			Vector2(177.61, 139.0)
		]
	)
	_look_down = false
	await _phase(BaysideLevel.Phase.CEREAL)
	var cereal := _world._shoppers.encounters[0].cart
	var cereal_home := cereal.position
	_aim(Vector2(173.15, 140.20))
	await _wait_until(func() -> bool: return _world._scene_started, "Prank behind the shelves")
	await _seconds(0.42)
	assert(
		_world._highlights.seconds_for("cereal") == 0.0,
		"An obstructed shot earns no views while the prank proceeds."
	)
	_player.position = BaysideShoppers.at(173.15, 137.68)
	_player.velocity = Vector3.ZERO
	_aim(Vector2(172.87, 141.6))
	await _wait_until(func() -> bool: return cereal.shove_count == 1, "Dex makes cart contact", 8.0)
	assert(_world._shoppers.actor("marcos").aim_node == cereal.grip)
	var contact: float = _world._dialogue._beats["cart_contact"]
	assert(absf(_edit_times["block"] - contact) < 0.035, "The edit hits on cart contact.")
	await _capture("03-cart-contact")
	await _seconds(0.62)
	assert(cereal.position.distance_to(cereal_home) > 0.88)
	assert(absf(cereal.find_child("Wheel0", true, false).rotation.x) > 0.02)
	await _wait_until(func() -> bool: return _lines.has("cereal_why"), "Cereal shopper's reaction")
	var reaction := _line_times["cereal_excuse"] - contact
	assert(reaction > 0.15 and reaction < 0.30, "Marcos responds to the cart within a beat.")
	await _capture("03-cereal")
	await _phase(BaysideLevel.Phase.TO_DRINKS, 32.0)

	_look_down = true
	await _path(
		[
			Vector2(173.94, 141.15),
			Vector2(173.99, 143.78),
			Vector2(173.46, 144.38),
			Vector2(173.46, 149.55),
			Vector2(177.61, 149.55),
			Vector2(177.61, 148.4)
		]
	)
	_look_down = false
	await _phase(BaysideLevel.Phase.DRINKS)
	_player.camera.rotation.x = -PI * 0.5
	await _wait_until(func() -> bool: return _world._scene_started, "Beverages encounter")
	await _wait_until(func() -> bool: return _overlap, "Overlapping subtitles")
	_pause()
	var conversation_time := _world._dialogue.elapsed
	await get_tree().create_timer(0.45).timeout
	assert(is_equal_approx(conversation_time, _world._dialogue.elapsed))
	_press("Resume")
	if DisplayServer.get_name() == "headless":
		_game.set_process(false)
	await _wait_until(
		func() -> bool: return _lines.has("drinks_still_on"), "Objection to filming", 55.0
	)
	assert(_world._highlights.seconds_for("beverages") == 0.0, "The argument plays off-camera.")
	if not _capture_dir.is_empty():
		_aim(Vector2(177.7, 144.9))
		await _capture("04-camera-objection")
	await _phase(BaysideLevel.Phase.TO_PRODUCE)
	assert(_edit_times["bass"] > _line_times["drinks_still_on"])

	_look_down = true
	await _path(
		[
			Vector2(177.42, 143.6),
			Vector2(177.00, 136.0),
			Vector2(167.0, 135.6),
			Vector2(167.2, 136.5)
		]
	)
	_look_down = false
	await _phase(BaysideLevel.Phase.PRODUCE)
	_aim(Vector2(165.55, 139.13))
	await _wait_until(
		func() -> bool: return _lines.has("nina_witness"), "Nina recognizes Dex", 38.0
	)
	await _wait_until(
		func() -> bool: return _lines.has("clerk_camera"), "Employee addresses the camera", 37.0
	)
	_aim(Vector2(167.1, 139.35))
	await _capture("05-employee")
	await _wait_until(
		func() -> bool: return _lines.has("manager_out"), "Manager asks everyone to leave", 28.0
	)
	await _capture("06-manager")
	await _phase(BaysideLevel.Phase.EXIT)
	assert(_world._highlights.seconds_for("cereal") >= 1.4)
	assert(_world._highlights.seconds_for("produce") >= 1.4)
	assert(_world._highlights.views() > 0 and "views" in _world.take_summary())
	assert(
		_world._shoppers.encounters.all(
			func(person: BaysideShoppers.Shopper) -> bool: return person.cart.shove_count == 1
		)
	)

	await _path(
		[
			Vector2(168.0, 132.7),
			Vector2(170.8, 129.2),
			Vector2(173, 126.65),
			Vector2(173, 122.2),
			Vector2(173, 116.15),
			Vector2(182, 115.72)
		]
	)
	_aim(Vector2(185.8, 116.56))
	await _wait_until(
		func() -> bool: return _lines.has("james_kicked"), "James joins the outro", 30.0
	)
	await _capture("07-outro")
	await _wait_until(
		func() -> bool: return Progression.is_completed(0), "Saved Level 1 completion", 22.0
	)
	assert(Progression.is_unlocked(1) and _button("ContinueToNextLevel") != null)
	await _capture("08-result")
	await _continue_after_result(cereal)

	_press("ReplayLevel")
	_connect_take()
	assert(_world.phase == BaysideLevel.Phase.OPENING and _world._highlights.views() == 0)
	assert(_world._shoppers.encounters[0].cart.position == cereal_home)
	assert(_world.find_children("LooseGrocery*", "RigidBody3D", true, false).is_empty())
	_aim(Vector2(177, 117.5))
	await _wait_until(func() -> bool: return _lines.has("youtube_hello"), "Intro on replay")
	var abandoned: WeakRef = weakref(_world)
	_pause()
	_press("RestartLevel")
	_connect_take()
	await _seconds(0.1)
	assert(abandoned.get_ref() == null and _world._dialogue.scene.is_empty())
	assert(not _world._shoppers.witnessed("nina", "beverages"))
	assert(_world._shoppers.encounters[0].cart.shove_count == 0 and Progression.is_unlocked(1))
	_player.position = Vector3(275, 0.0, -110)
	await _wait_until(
		func() -> bool: return _button("RetryLevel") != null, "Failed take outside the site", 9.0
	)
	print("PASS Level 1 site, voice, carts, obstruction, missed footage, pause, restart and unlock")
	_press("ScenarioSelect")
	_press("MainMenu")
	# Fixed FPS advances the game clock faster than the audio mixer drains.
	var release_at := Time.get_ticks_msec() + 120
	while Time.get_ticks_msec() < release_at:
		await get_tree().process_frame
	_press("Quit")


func _continue_after_result(cart: BaysideShoppingCart) -> void:
	var position := _player.global_position
	var cart_position := cart.global_position
	var score := _world.take_summary()
	var sim_time := _world._escalation.now
	assert(get_tree().paused)
	_press("Continue")
	if DisplayServer.get_name() == "headless":
		_game.set_process(false)
	assert(_game._world == _world and _world.free_play)
	assert(_player.global_position == position and cart.global_position == cart_position)
	await _seconds(0.22)
	assert(_world._escalation.now > sim_time and _world.phase == BaysideLevel.Phase.FINISHED)
	assert(_world.take_summary() == score)
	_pause()
	_press("ScenarioResults")
	assert(get_tree().paused and _game._result_detail == score)


func _connect_take() -> void:
	_world = _game.get_node("Stage").get_child(0) as BaysideLevel
	_player = _game.get_node("Stage/Cameraman")
	_lines.clear()
	_line_times.clear()
	_edit_times.clear()
	_overlap = false
	assert(_player.listener.is_current())
	_world._dialogue.edit_reached.connect(
		func(effect: String) -> void:
			var player := _world._audio._edit
			assert(player.playing and player.stream == BaysideTakeAudio.EDITS[effect])
			_edit_times[effect] = _world._dialogue.elapsed
	)
	_world._dialogue.line_started.connect(
		func(
			line: Dictionary, stream: AudioStream, mouth: Array, _offset: float, _duration: float
		) -> void:
			assert(stream and not mouth.is_empty(), "Missing recorded line %s" % line["id"])
			_lines.append(line["id"])
			_line_times[line["id"]] = _world._dialogue.elapsed
	)
	_world.captions_changed.connect(
		func(lines: Array[String]) -> void: _overlap = _overlap or lines.size() == 2
	)
	if DisplayServer.get_name() == "headless":
		_game.set_process(false)


func _pause() -> void:
	var input := InputEventAction.new()
	input.action = &"pause_game"
	input.pressed = true
	get_viewport().push_input(input)
	assert(_button("Resume") and get_tree().paused)


func _capture(id: String) -> void:
	if _capture_dir.is_empty():
		return
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	var image := get_viewport().get_texture().get_image()
	assert(image.save_png(_capture_dir.path_join(id + ".png")) == OK)


func _seconds(time: float) -> void:
	await get_tree().create_timer(time, false, true).timeout


func _stop_cart_at_shelf() -> void:
	var at := BaysideShoppers.at(172.47, 139.35)
	var cart := BaysideShoppingCart.place(_world, at, PI * 0.5)
	await get_tree().physics_frame
	cart.shove()
	for frame in 75:
		await get_tree().physics_frame
	assert(cart.position.x > 172.10 and cart.position.x < 172.30)
	assert(not cart.rolling())
	var loose := _world.find_children("LooseGrocery*", "RigidBody3D", true, false)
	assert(not loose.is_empty(), "A cart impact releases stocked products.")
	assert(
		loose.any(func(item: RigidBody3D) -> bool: return item.global_position.y < 0.43),
		(
			"Cart impact should spill at least one product onto the aisle. Final positions %s"
			% [loose.map(func(item: RigidBody3D) -> Vector3: return item.global_position)]
		)
	)
	cart.queue_free()


func _measure_site() -> void:
	var site := _world.get_node("Set/Site") as BaysideSite
	var parcel := site.parcel
	assert(
		parcel.ordinary.size() == 428 and parcel.accessible.size() == 10 and parcel.parked == 282
	)
	var all_stalls := parcel.ordinary + parcel.accessible
	for index in all_stalls.size():
		var stall := all_stalls[index]
		assert(is_equal_approx(stall.size.y, 5.5))
		for other in range(index + 1, all_stalls.size()):
			assert(not stall.intersects(all_stalls[other]))
	var scene := _world.get_world_3d().direct_space_state
	for x: float in BaysideParcel.CROSSINGS:
		var ramp := _floor_height(scene, x, 112.75)
		assert(absf(ramp - 0.06) < 0.006)
		assert(absf(_floor_height(scene, x, 102.50)) < 0.006)
		assert(absf(_floor_height(scene, x, 114.50) - 0.12) < 0.006)
	for south: int in BaysideParcel.MODULES:
		var from := Vector3(5.5, 1.1, -south - 9.5)
		var to := Vector3(235.0, 1.1, from.z)
		assert(scene.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty())
	assert(is_zero_approx(BaysideDistrict.hillside(720, 700)))
	assert(is_equal_approx(BaysideDistrict.hillside(-100, 1250), 110.0))
	assert(BaysideProps.mesh(&"ShoppingCart").get_aabb().size.x < 0.61)
	assert(BaysideProps.mesh(&"MarketFront").get_aabb().size.x > 33.99)
	for door in site.store.doors:
		assert(is_equal_approx(door.position.y, 0.12))
	_check_vehicle_clearance()


func _check_vehicle_clearance() -> void:
	var parking_paving: Array[Rect2] = [
		Rect2(5, 8, 8, 188), Rect2(227, 8, 8, 192), Rect2(5, 104, 230, 8), Rect2(13, 87.5, 214, 8)
	]
	var arterial_paving: Array[Rect2] = [
		Rect2(-456, -19, 1152, 14),
		Rect2(-456, 205, 1152, 14),
		Rect2(-19, -476, 14, 1152),
		Rect2(245, -476, 14, 1152)
	]
	_sweep(
		BaysideTraffic.circuit(BaysideTraffic.PARKING_LANES, 4.4),
		parking_paving,
		BaysideProps.vehicle_size(BaysideProps.Vehicle.SEDAN),
		true
	)
	_sweep(
		BaysideTraffic.circuit(BaysideTraffic.ARTERIAL_LANES, 10.0),
		arterial_paving,
		BaysideProps.vehicle_size(BaysideProps.Vehicle.SUV),
		true
	)
	var receiving := Curve3D.new()
	receiving.add_point(BaysideMeshes.point(231, 198.5))
	for step in range(13):
		var angle := -PI * 0.5 * step / 12.0
		receiving.add_point(BaysideMeshes.point(225 + cos(angle) * 6.0, 194 + sin(angle) * 6.0))
	receiving.add_point(BaysideMeshes.point(216, 188), Vector3.ZERO, Vector3(-5, 0, 0))
	receiving.add_point(BaysideMeshes.point(195, 181.75), Vector3(9, 0, 0))
	var service_paving: Array[Rect2] = [
		Rect2(227, 8, 8, 197), Rect2(5, 184, 230, 8), Rect2(148, 176, 72, 8)
	]
	_sweep(receiving, service_paving, BaysideProps.vehicle_size(BaysideProps.Vehicle.TRUCK), false)


func _sweep(route: Curve3D, pavement: Array[Rect2], size: Vector3, loop: bool) -> void:
	var length := route.get_baked_length()
	for step in range(ceili(length * 2.0) + 1):
		var offset := minf(step * 0.5, length)
		var before := offset - 0.25
		var after := offset + 0.25
		if loop:
			before = fposmod(before, length)
			after = fposmod(after, length)
		var direction := (route.sample_baked(after) - route.sample_baked(before)).normalized()
		var right := Vector3.UP.cross(direction)
		var center := route.sample_baked(offset)
		for side in [-0.5, 0.0, 0.5]:
			for end in [-0.5, 0.0, 0.5]:
				var corner: Vector3 = center + size.z * end * direction + size.x * side * right
				var point := Vector2(corner.x, -corner.z)
				assert(
					pavement.any(func(area: Rect2) -> bool: return area.has_point(point)),
					"Vehicle clears pavement at %s facing %s" % [point, direction]
				)


func _floor_height(space: PhysicsDirectSpaceState3D, x: float, north: float) -> float:
	var start := Vector3(x, 1.0, -north)
	var ray := PhysicsRayQueryParameters3D.create(
		start, start - Vector3.UP * 2.0, 1, [_player.get_rid()]
	)
	var hit := space.intersect_ray(ray)
	assert(not hit.is_empty())
	return hit.position.y


func _aim(at: Vector2) -> void:
	var to := Vector3(at.x, 1.23, -at.y) - _player.camera.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	_player.camera.rotation.x = -1.12 if _look_down else atan2(to.y, Vector2(to.x, to.z).length())


func _path(points: Array[Vector2]) -> void:
	for point in points:
		await _walk_to(point)


func _walk_to(at: Vector2) -> void:
	Input.action_press(WALK)
	var start := _player.position
	var time := start.distance_to(Vector3(at.x, start.y, -at.y)) / Cameraman.WALK_SPEED + 2.5
	var found := false
	for frame in ceili(time * Engine.physics_ticks_per_second):
		_aim(at)
		if Vector2(_player.position.x, -_player.position.z).distance_to(at) < 0.28:
			found = true
			break
		await get_tree().physics_frame
	Input.action_release(WALK)
	if not found:
		get_tree().quit(1)
	assert(found, "Could not walk from %s to %s, stopped at %s" % [start, at, _player.position])
	await get_tree().create_timer(0.24, false, true).timeout


func _phase(expected: BaysideLevel.Phase, timeout := 21.0) -> void:
	await _wait_until(
		func() -> bool: return _world.phase == expected,
		BaysideLevel.Phase.keys()[expected],
		timeout
	)
	print(BaysideLevel.Phase.keys()[expected])


func _wait_until(condition: Callable, goal: String, timeout := 12.0) -> void:
	for frame in ceili(timeout * Engine.physics_ticks_per_second):
		if condition.call():
			return
		await get_tree().physics_frame
	get_tree().quit(1)
	assert(
		false,
		(
			"Timed out waiting for %s at phase %s. Player %s, Dex %s, last line %s"
			% [
				goal,
				_world.phase,
				_player.position,
				_world._dex.position,
				_lines.back() if _lines else "none"
			]
		)
	)


func _button(button_name: String) -> Button:
	return _host.find_child(button_name, true, false) as Button


func _press(button_name: String) -> void:
	var button := _button(button_name)
	assert(button != null and not button.disabled, button_name)
	button.pressed.emit()


func _select_authored_blocking(node: Node) -> void:
	if node is BaysideTake:
		node.randomized_cart_pranks = false
