extends Node

const GAME := preload("res://game.tscn")
const ACTOR := preload("res://gameplay/npc/npc_actor.tscn")
const CAMERAMAN := preload("res://gameplay/cameraman.tscn")
const LOOK_COUNT := 4096

var _game: Node
var _kit: NpcKit


func _ready() -> void:
	await get_tree().process_frame
	_kit = NpcKit.starter()
	var args := OS.get_cmdline_user_args()
	var passed: bool
	if args.has("capture") or args.has("crowd"):
		passed = await _check_levels(args.has("capture"))
	elif args.has("simulation"):
		passed = await _check_character_contacts() and await _check_shopping_visits()
	elif args.has("props"):
		passed = await _check_prop_contacts()
	else:
		passed = _check_library() and _check_generation() and _check_facial_playback_and_save()
		passed = passed and await _check_walker_and_cart()
	print("PASS npc " if passed else "FAIL npc ", args)
	get_tree().quit(0 if passed else 1)


func _check_library() -> bool:
	var source := _kit.catalog.models.instantiate()
	var mesh_nodes := source.find_children("*", "MeshInstance3D", true, false)
	assert(not mesh_nodes.is_empty())
	var referenced := {}
	for option in _kit.catalog.options:
		if not option.mesh_name.is_empty():
			referenced[option.mesh_name] = true
		for mesh_name in option.fit_meshes.values():
			referenced[mesh_name] = true
	assert(referenced.size() == mesh_nodes.size())
	var common_skin: Skin
	for node: MeshInstance3D in mesh_nodes:
		assert(_kit.has_mesh(node.name) and referenced.has(node.name))
		assert(node.mesh.get_surface_count() == 1 and node.skin.get_bind_count() == 26)
		if common_skin == null:
			common_skin = node.skin
		assert(node.skin == common_skin)
		var arrays := node.mesh.surface_get_arrays(0)
		assert(arrays[Mesh.ARRAY_COLOR].size() == arrays[Mesh.ARRAY_VERTEX].size())
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		assert(weights.size() == arrays[Mesh.ARRAY_VERTEX].size() * 4)
		for index in range(0, weights.size(), 4):
			var sum := weights[index] + weights[index + 1] + weights[index + 2] + weights[index + 3]
			assert(absf(sum - 1.0) < 0.002)
		if String(node.name).begins_with("face_"):
			assert(node.mesh.get_blend_shape_count() == NpcActor.FACIAL_SHAPES.size())
			for index in NpcActor.FACIAL_SHAPES.size():
				assert(node.mesh.get_blend_shape_name(index) == NpcActor.FACIAL_SHAPES[index])
	source.free()
	print(
		mesh_nodes.size(), " single-surface modules share a 26-bone skin with normalized weights."
	)
	return true


func _check_generation() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42101
	var pins := {&"skin": &"bronze", &"hair_color": &"espresso", &"outfit": &"seafoam"}
	var looks := _kit.generator.batch(rng, LOOK_COUNT, null, pins, true)
	var geometry := {}
	for look in looks:
		assert(_kit.can_build(look))
		for pin: StringName in pins:
			assert(look.parts[pin] == pins[pin])
		var meshes := PackedStringArray()
		for slot in NpcCatalog.GEOMETRY_SLOTS:
			var option := _kit.catalog.option_for(slot, look.parts[slot])
			meshes.append(String(option.mesh_for(look.parts)))
		geometry["/".join(meshes)] = true
	assert(geometry.size() == LOOK_COUNT)
	assert(_kit.generator.make_look(rng, null, {&"hair": &"quiff", &"accessory": &"cap"}) == null)
	assert(_kit.generator.make_look(rng, null, {&"body": &"broad", &"top": &"tank"}) == null)
	assert(
		(
			_kit.generator.make_look(rng, null, {&"top": &"wave_jersey", &"outfit": &"sunshore"})
			== null
		)
	)
	var locked := {&"hair": &"quiff", &"skin": &"sand"}
	var batch := _kit.generator.batch(rng, 24, null, locked)
	assert(batch.size() == 24)
	for look in batch:
		assert(look.parts[&"hair"] == &"quiff" and look.parts[&"skin"] == &"sand")
	var fully_locked := _kit.generator.batch(rng, 8, null, batch[0].parts)
	assert(fully_locked.size() == 1 and fully_locked[0].signature() == batch[0].signature())
	print(geometry.size(), " compatible mesh combinations verified with identical colors.")
	return true


func _check_facial_playback_and_save() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var lead := _kit.generator.make_look(
		rng, null, {&"top": &"hoodie", &"bottom": &"track", &"hair": &"pony"}
	)
	lead.label = "Tennis volunteer"
	var path := "user://npc-creator-smoke-look.tres"
	assert(ResourceSaver.save(lead, path) == OK)
	var storefront := Node3D.new()
	var court := Node3D.new()
	add_child(storefront)
	add_child(court)
	var a := _spawn_saved(storefront, path)
	var b := _spawn_saved(court, path)
	assert(a.look != b.look and a.look.signature() == b.look.signature())
	assert(a.look.label == lead.label and b.look.label == lead.label)
	assert(a.animator.get_animation(&"Walk") == b.animator.get_animation(&"Walk"))
	for slot: StringName in NpcCatalog.GEOMETRY_SLOTS:
		var first := a.skeleton.get_node_or_null(NodePath(slot)) as MeshInstance3D
		var second := b.skeleton.get_node_or_null(NodePath(slot)) as MeshInstance3D
		if first:
			assert(
				first.mesh == second.mesh and first.material_override == second.material_override
			)
	assert(a.socket(&"mixamorig_SocketLeftHand") != null)
	assert(a.socket(&"mixamorig_SocketHat") != null)

	var arm := a.skeleton.find_bone("mixamorig_RightArm")
	var elbow := a.skeleton.find_bone("mixamorig_RightForeArm")
	var hip := a.skeleton.find_bone("mixamorig_LeftUpLeg")
	var knee := a.skeleton.find_bone("mixamorig_LeftLeg")
	assert(mini(mini(arm, elbow), mini(hip, knee)) >= 0)
	a.play_motion(&"Cheer")
	var shirt := a.skeleton.get_node("top") as MeshInstance3D
	var sleeves_before := _skinned_vertices(a.skeleton, shirt)
	var arm_start := a.skeleton.get_bone_pose_rotation(arm)
	var elbow_start := a.skeleton.get_bone_pose_rotation(elbow)
	a.animator.seek(1.5, true)
	assert(arm_start.angle_to(a.skeleton.get_bone_pose_rotation(arm)) > 1.0)
	assert(elbow_start.angle_to(a.skeleton.get_bone_pose_rotation(elbow)) > 0.1)
	assert(_max_displacement(sleeves_before, _skinned_vertices(a.skeleton, shirt)) > 0.25)
	a.play_motion(&"Walk")
	var pants := a.skeleton.get_node("bottom") as MeshInstance3D
	var pants_before := _skinned_vertices(a.skeleton, pants)
	var hip_start := a.skeleton.get_bone_pose_rotation(hip)
	var knee_start := a.skeleton.get_bone_pose_rotation(knee)
	a.animator.seek(0.375, true)
	assert(hip_start.angle_to(a.skeleton.get_bone_pose_rotation(hip)) > 0.3)
	assert(knee_start.angle_to(a.skeleton.get_bone_pose_rotation(knee)) > 0.5)
	assert(_max_displacement(pants_before, _skinned_vertices(a.skeleton, pants)) > 0.12)
	var face := a.skeleton.get_node("face") as MeshInstance3D
	for shape in NpcActor.FACIAL_SHAPES:
		var index := face.find_blend_shape_by_name(shape)
		assert(index >= 0)
		a.set_face(shape, 0.8)
		a.animator.advance(0.08)
		assert(is_equal_approx(face.get_blend_shape_value(index), 0.8))
		a.set_face(shape, 0)
	DirAccess.remove_absolute(path)
	print(
		"Saved look reopened in two worlds, shared assets verified, sleeves and pants deformed, facial controls held during playback."
	)
	return true


func _spawn_saved(world: Node3D, path: String) -> NpcActor:
	var actor := ACTOR.instantiate() as NpcActor
	actor.look = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as NpcLook
	world.add_child(actor)
	return actor


func _skinned_vertices(skeleton: Skeleton3D, object: MeshInstance3D) -> PackedVector3Array:
	var matrices: Array[Transform3D] = []
	for binding in object.skin.get_bind_count():
		var bone := skeleton.find_bone(object.skin.get_bind_name(binding))
		matrices.append(skeleton.get_bone_global_pose(bone) * object.skin.get_bind_pose(binding))
	var arrays := object.mesh.surface_get_arrays(0)
	var bind_indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var posed := PackedVector3Array()
	for index in positions.size():
		var position := Vector3.ZERO
		for influence in range(index * 4, index * 4 + 4):
			position += (matrices[bind_indices[influence]] * positions[index]) * weights[influence]
		posed.append(position)
	return posed


func _max_displacement(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var maximum := 0.0
	for index in a.size():
		maximum = maxf(maximum, a[index].distance_to(b[index]))
	return maximum


func _check_walker_and_cart() -> bool:
	var course := Node3D.new()
	add_child(course)
	var geometry := SetGeometry.new(course)
	geometry.collider(Vector3(0.0, -0.15, 0.0), Vector3(12.0, 0.3, 9.0))
	geometry.collider(Vector3(0.0, 0.8, 0.0), Vector3(0.65, 1.6, 1.50))
	var start := Vector3(-2.45, 0.0, 0.0)
	var goal := Vector3(2.2, 0.0, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 207
	var actor := BaysideCastActor.place(
		course, "Driver", ACTOR, start, _kit.generator.make_look(rng)
	)
	var cart := BaysideShoppingCart.place(course, start + Vector3.RIGHT * 0.97, -PI * 0.5)
	var spacing := actor.position.distance_to(cart.position)
	cart.set_driver(actor)
	actor.route(PackedVector3Array([goal, start]), 1.35)
	var went_around := false
	await get_tree().physics_frame
	for frame in 660:
		actor.advance_walk(1.0 / 60.0, cart)
		assert(absf(actor.position.distance_to(cart.position) - spacing) < 0.08)
		if absf(actor.position.x) < 0.30:
			assert(absf(actor.position.z) > 0.75, "NPC crossed through the fixture.")
			went_around = true
		if not actor.walking():
			break
		await get_tree().physics_frame
	var passed := went_around and actor.position.distance_to(start) < 0.10
	print("NPC and cart finish an out-and-back route around a solid fixture: ", passed)
	course.queue_free()
	await course.tree_exited
	# A fixed game clock can end the test before the audio mixer releases the cart sound.
	var release_at := Time.get_ticks_msec() + 120
	while Time.get_ticks_msec() < release_at:
		await get_tree().process_frame
	return passed


func _check_character_contacts() -> bool:
	var course := Node3D.new()
	add_child(course)
	var geometry := SetGeometry.new(course)
	geometry.collider(Vector3(0, -0.15, 0), Vector3(14, 0.3, 10))
	geometry.collider(Vector3(1.5, 0.8, 0), Vector3(0.2, 1.6, 2.4))
	var rng := RandomNumberGenerator.new()
	rng.seed = 449
	var bystander := ACTOR.instantiate() as NpcActor
	bystander.look = _kit.generator.make_look(rng)
	course.add_child(bystander)
	var player := CAMERAMAN.instantiate() as Cameraman
	player.position = Vector3(-1.0, 0, 0)
	player.rotation.y = -PI * 0.5
	course.add_child(player)
	Input.action_press(&"move_forward")
	for frame in 125:
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	assert(bystander.position.x > 0.5 and bystander.position.x < 1.23)
	assert(player.position.distance_to(bystander.position) > 0.51)
	var walker := BaysideCastActor.place(
		course, "Walker", ACTOR, Vector3(-2.4, 0, 3), _kit.generator.make_look(rng)
	)
	player.position = Vector3(-1.4, 0, 3)
	player.velocity = Vector3.ZERO
	walker.route(PackedVector3Array([Vector3(0.6, 0, 3)]), 1.75)
	for frame in 130:
		await get_tree().physics_frame
		walker.advance_walk(1.0 / 60.0)
	assert(player.position.x > -1.25, "An approaching NPC nudges the stationary player.")
	bystander.position = Vector3(-1.4, 0, -3)
	walker.position = Vector3(-2.4, 0, -3)
	walker.route(PackedVector3Array([Vector3(0.6, 0, -3)]), 1.75)
	for frame in 130:
		await get_tree().physics_frame
		walker.advance_walk(1.0 / 60.0)
	assert(bystander.position.x > -1.25, "The same collision response works between NPCs.")
	await _check_return_to_mark(walker, player)
	course.queue_free()
	await course.tree_exited
	print("Player and NPCs give way on contact and stop at solid scenery")
	return true


func _check_return_to_mark(actor: BaysideCastActor, player: Cameraman) -> void:
	var mark := Vector3(-2.4, 0.0, 2.4)
	actor.halt()
	actor.position = mark
	actor.return_to_mark_on_push = true
	actor.look_at_node(player.camera)
	actor.speak(null, [], "plain", 0.0, 8.0)
	player.position = mark - Vector3.RIGHT
	player.velocity = Vector3.ZERO
	Input.action_press(&"move_forward")
	for frame in 72:
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	assert(actor.position.distance_to(mark) > 0.75, "The performer still yields to a shove.")
	player.position = mark
	player.velocity = Vector3.ZERO
	for frame in 105:
		await get_tree().physics_frame
	var distance := actor.position.distance_to(mark)
	assert(distance > 0.48 and distance < 0.78, "The performer waits at the occupied mark.")
	assert(player.position.distance_to(mark) < 0.10, "The performer gives the player room.")
	player.position = mark + Vector3.BACK * 2.1
	for frame in 100:
		var before := actor.position
		await get_tree().physics_frame
		assert(actor.position.distance_to(before) < 0.045, "The performer walks back in steps.")
	assert(actor.position.distance_to(mark) < 0.075, "The performer returns when the mark clears.")
	assert(actor.speaking() and actor.aim_node == player.camera and not actor.walking())

	player.position = mark - Vector3.RIGHT
	player.velocity = Vector3.ZERO
	Input.action_press(&"move_forward")
	for frame in 54:
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	assert(actor.position.distance_to(mark) > 0.45)
	player.position = mark + Vector3.BACK * 2.1
	player.velocity = Vector3.ZERO
	var next_mark := mark + Vector3(0.7, 0.0, -1.3)
	actor.route(PackedVector3Array([next_mark]), 1.40)
	for frame in 135:
		actor.advance_walk(1.0 / 60.0)
		await get_tree().physics_frame
	assert(actor.position.distance_to(next_mark) < 0.075, "The next cue replaces the old mark.")

	var blocked_mark := next_mark + Vector3.RIGHT
	player.position = blocked_mark
	player.set_physics_process(false)
	actor.route(PackedVector3Array([blocked_mark]), 1.40)
	actor._push_along(Vector3.LEFT, 1.6)
	for frame in 150:
		actor.advance_walk(1.0 / 60.0)
		await get_tree().physics_frame
	assert(not actor.walking() and actor.position.distance_to(blocked_mark) > 0.48)
	player.position = blocked_mark + Vector3.BACK * 2.1
	player.set_physics_process(true)
	for frame in 100:
		await get_tree().physics_frame
	assert(actor.position.distance_to(blocked_mark) < 0.075, "They finish getting into place.")
	print("Speaking performers walk back after shoves and move on at the next cue")


func _check_prop_contacts() -> bool:
	var course := Node3D.new()
	add_child(course)
	var geo := BaysideMeshes.new(course)
	geo.collider(Vector3(0.0, -0.15, 0.0), Vector3(16.0, 0.3, 12.0))
	var first := BaysideShoppingCart.place(course, Vector3.ZERO, -PI * 0.5)
	var second := BaysideShoppingCart.place(course, Vector3(1.5, 0, 0), -PI * 0.5)
	var shelf_at := Vector3(1, 0, 3.25)
	var produce_at := Vector3(1, 0, -3.25)
	BaysideShelf.place(course, geo, &"ShelfBay", shelf_at, Vector3(1.60, 2.03, 1.98))
	BaysideShelf.place(course, geo, &"ProduceBin", produce_at, Vector3(1.64, 0.91, 2.5))
	geo.finish()
	var shelf := course.get_node("ShelfBay") as BaysideShelf
	var produce := course.get_node("ProduceBin") as BaysideShelf
	assert(course.find_children("*", "RigidBody3D", true, false).is_empty())
	var player := CAMERAMAN.instantiate() as Cameraman
	player.position = Vector3(-1.5, 0.0, 0.07)
	player.rotation.y = -PI * 0.5
	course.add_child(player)
	Input.action_press(&"move_forward")
	for frame in 100:
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	assert(first.position.x > 0.45 and second.position.x > 1.8, "Cart bumps pass momentum along.")
	assert(absf(first.rotation.y + PI * 0.5) > 0.02, "An off-centre bump turns the cart.")
	player.position = Vector3(-1.5, 0, shelf_at.z)
	player.velocity = Vector3.ZERO
	Input.action_press(&"move_forward")
	for frame in 52:
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	var produce_cart := BaysideShoppingCart.place(
		course, Vector3(-0.77, 0, produce_at.z), -PI * 0.5
	)
	var produce_spills: Array[PhysicsBody3D] = []
	produce.stock_spilled.connect(
		func(_at: Vector3, instigator: PhysicsBody3D) -> void: produce_spills.append(instigator)
	)
	produce_cart.shove(player)
	for frame in 115:
		await get_tree().physics_frame
	assert(produce_spills.has(player), "A coasting cart keeps the source of the shove.")
	assert(player.position.x < 0.10 and produce_cart.position.x < -0.30)
	for display in [shelf, produce]:
		var loose: Array[Node] = display.find_children("LooseGrocery*", "RigidBody3D", true, false)
		assert(loose.size() >= 1 and loose.size() < 48)
		assert(
			loose.any(func(item: RigidBody3D) -> bool: return item.global_position.y < 0.32),
			(
				"The loose items from %s should reach the floor. Final positions %s"
				% [
					display.name,
					loose.map(func(item: RigidBody3D) -> Vector3: return item.global_position)
				]
			)
		)
	assert(not (first.rolling() or second.rolling() or produce_cart.rolling()))
	course.queue_free()
	await course.tree_exited
	var release_at := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < release_at:
		await get_tree().process_frame
	print("Cart nudges and chain impacts, shelf and produce spills, and solid fixtures verified")
	return true


func _check_shopping_visits() -> bool:
	Profile.unlock_all()
	_game = GAME.instantiate()
	add_child(_game)
	for level in [0, 1]:
		_game._start_level(level)
		if DisplayServer.get_name() == "headless":
			_game.set_process(false)
		var take := _game.get_node("Stage").get_child(0) as BaysideTake
		var guests: Array[BaysideStoreVisits.Visit] = []
		for person: BaysideShoppers.Shopper in take._shoppers.people.values():
			if person.visit:
				guests.append(person.visit)
		var incoming := take._shoppers.people["PlazaWalker"].visit as BaysideStoreVisits.Visit
		var entered := false
		var left := false
		var previous := incoming.actor.position.z
		for frame in 12000:
			await get_tree().physics_frame
			var at := incoming.actor.position
			if previous > -125.0 and at.z <= -125.0:
				entered = absf(at.x - 167.0) < 1.20
			if previous < -120.0 and at.z >= -120.0 and incoming.scanned == incoming.goods.size():
				left = absf(at.x - 173.0) < 1.20
			previous = at.z
			if guests.all(
				func(visit: BaysideStoreVisits.Visit) -> bool: return visit.completed > 0
			):
				break
		assert(entered and left, "A shopper walks in, checks out, and exits through the doors.")
		for visit in guests:
			assert(visit.completed > 0, "%s was unable to finish their visit." % visit.actor.name)
		print("Level %d completed %d independent supermarket visits" % [level + 1, guests.size()])
		_game._show_main_menu()
		await get_tree().process_frame
	_game._ui.stop_audio()
	_game.queue_free()
	await _game.tree_exited
	var release_at := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < release_at:
		await get_tree().process_frame
	return true


func _check_levels(capture: bool) -> bool:
	_game = GAME.instantiate()
	add_child(_game)
	await get_tree().process_frame
	_press("Play")
	_press("UnlockAll")
	_press("Scenario05")
	_press("SkipCutscene")
	var cup := await _crowd()
	var first := _snapshot(cup)
	if not _check_zone(cup, &"Bluewater", 16, [&"bluewater", &"bluewater_alt"]):
		return false
	if not _check_zone(cup, &"Sunshore", 16, [&"sunshore", &"sunshore_alt"]):
		return false
	if capture:
		await _capture_gameplay(cup)

	var escape := InputEventKey.new()
	escape.keycode = KEY_P
	escape.physical_keycode = KEY_P
	escape.pressed = true
	get_viewport().push_input(escape)
	_press("RestartLevel")
	_press("SkipCutscene")
	var replay := await _crowd()
	assert(_snapshot(replay) == first)
	print(
		"Friendship Cup: 32 active NPCs in two zones, matching positions, looks, and poses on restart."
	)

	if capture:
		return true
	get_viewport().push_input(escape)
	_press("FailLevel")
	_press("ScenarioSelect")
	_press("Scenario12")
	_press("SkipCutscene")
	var court := await _crowd()
	if not _check_zone(court, &"PracticeCourt", 11) or not _check_zone(court, &"ParkVisitors", 9):
		return false
	print("Bayside Sports Center: 20 active NPCs in two zones.")
	return true


func _crowd() -> CrowdSpawner:
	for _frame in 8:
		await get_tree().physics_frame
	return _game.get_node("Stage").get_child(0).get_node("Crowd") as CrowdSpawner


func _snapshot(crowd: CrowdSpawner) -> Array:
	var result := []
	for actor in crowd.actors:
		result.append(
			[actor.position, actor.rotation.y, actor.look.signature(), actor.role, actor.phase]
		)
	return result


func _check_zone(crowd: CrowdSpawner, zone: StringName, count: int, team_colors := []) -> bool:
	var seen := {}
	var matched := 0
	var vendors := 0
	var spectators := 0
	for actor in crowd.actors:
		if actor.get_meta(&"zone") != zone:
			continue
		assert(is_instance_valid(actor.skeleton) and actor.animator.is_playing())
		matched += 1
		assert(not seen.has(actor.look.signature(true)))
		seen[actor.look.signature(true)] = true
		for clear in crowd.layout.keep_clear:
			assert(not clear.grow(CrowdSpawner.CLEARANCE).has_point(actor.position))
		for neighbor in crowd.actors:
			if actor != neighbor:
				assert(actor.position.distance_to(neighbor.position) > 1.0)
		var ray := (
			PhysicsRayQueryParameters3D
			. create(
				actor.global_position - Vector3.UP * 0.005,
				actor.global_position - Vector3.UP * 0.40,
				crowd.layout.placement_mask,
			)
		)
		assert(not crowd.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())
		if actor.role == &"spectator":
			assert(actor.look.parts[&"outfit"] in team_colors)
			spectators += 1
		vendors += int(actor.role == &"vendor")
	assert(matched == count)
	if not team_colors.is_empty():
		assert(spectators > 0 and vendors > 0)
	return true


func _capture_gameplay(crowd: CrowdSpawner) -> void:
	var output := "res://build/npc-review"
	DirAccess.make_dir_recursive_absolute(output)
	var player: Cameraman = _game.get_node("Stage/Cameraman")
	player.set_physics_process(false)
	player.position = Vector3(0.0, 0.035, 9.4)
	player.camera.rotation.x = -0.12
	await _screenshot(output.path_join("friendship-cup.png"))
	var nearest: NpcActor = crowd.actors[0]
	var spot := Vector3(-1.25, 0.035, 1.5)
	for actor in crowd.actors:
		if (
			actor.role == &"spectator"
			and actor.position.distance_to(spot) < nearest.position.distance_to(spot)
		):
			nearest = actor
	player.position = spot
	player.camera.look_at(nearest.global_position + Vector3.UP * 1.14)
	await _screenshot(output.path_join("cup-crowd-close.png"))
	player.camera.rotation = Vector3.ZERO
	player.set_physics_process(true)


func _screenshot(path: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	assert(get_viewport().get_texture().get_image().save_png(path) == OK)


func _press(key: String) -> void:
	var button := _game.get_node("GameUi/MenuHost").find_child(key, true, false) as Button
	assert(button and not button.disabled, key)
	button.pressed.emit()
