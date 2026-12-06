extends Node

const Stage := BaysideCartEncounters.Stage
const LIMIT := 370.0

var _take: BaysideTake
var _seed := 1
var _lines: Array[String] = []
var _silent: Array[String] = []
var _finished := false

@onready var _game: Node = $Game


func _ready() -> void:
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	var level := int(args[0]) if args.size() > 0 else 1
	_seed = int(args[1]) if args.size() > 1 else 1
	var trace := args.has("trace")
	get_tree().node_added.connect(_configure)
	if level == 2:
		Profile.record_completion(Progression.CAMPAIGN.scenarios[0].id)
	if args.has("library"):
		var valid: bool = await _library(level)
		await _finish(valid)
		return
	var follow := args.has("film")
	_game._start_level(level - 1)
	_game.set_process(false)
	_take = _game._world
	_take._dialogue.line_started.connect(_capture)
	_take.succeeded.connect(func() -> void: _finished = true)
	var pranks := _take._cart_pranks
	var position := BaysideShoppers.at(208.0, 114.3)
	_take._player.position = position
	_take._player.camera.rotation.x = -PI * 0.5
	var last := Stage.IDLE
	var count := 0
	var saw_warning := false
	var saw_square_up := false
	var paused := false
	var restricted := false
	var return_test := args.has("cart-return")
	var picked_return := false
	var returned := false
	for frame: int in int(LIMIT * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		if return_test and not picked_return and pranks.stage == Stage.STAFF:
			pranks._rng.seed = 1
			picked_return = true
		if return_test and pranks.stage == Stage.FINALE and pranks.finale == "final_return":
			returned = returned or _take._cart.position.distance_to(pranks._home) < 0.14
		if follow and pranks.stage in [Stage.REACTION, Stage.FINALE]:
			if frame % 45 == 0:
				_film(pranks)
			if not paused and _take._dialogue.talking():
				paused = true
				await _pause_mid_line()
		if args.has("aggressive") and not restricted and pranks.incidents.size() == 1:
			restricted = true
			for scene_id: String in pranks._catalog:
				if scene_id != "space":
					pranks._played[scene_id] = true
		saw_warning = saw_warning or _take._dialogue.scene == "front_desk"
		if _take._dialogue.scene != "" and pranks._owner and pranks._owner.profile == "aggressive":
			saw_square_up = saw_square_up or pranks._owner.person.actor.gesture_active()
		if trace and last != pranks.stage:
			last = pranks.stage
			print(
				(
					"%.1f %s %s %s"
					% [
						float(frame) / Engine.physics_ticks_per_second,
						Stage.keys()[last],
						pranks._scene,
						_take._dex.position
					]
				)
			)
		if count < pranks.incidents.size():
			count = pranks.incidents.size()
			print("Cart ", count, "/", pranks.total, " ", pranks.incidents[-1])
			if restricted and count == 2:
				pranks._played.clear()
				for incident in pranks.incidents:
					pranks._played[incident["scene"]] = true
		if _finished:
			break
	if not _finished:
		push_error(
			(
				"Stuck in %s, dialogue %s, Dex %s"
				% [pranks.debug_status(), _take._dialogue.scene, _take._dex.position]
			)
		)
		for actor in pranks.held():
			print(
				actor.name,
				" ",
				actor.position,
				" -> ",
				actor.target(),
				" walking=",
				actor.walking()
			)
		get_tree().quit(1)
		return
	var faults: Array[String] = []
	if _take._intervention.resolution != FilmingAngerRules.Tier.CALM:
		faults.append("Unprovoked authority override")
	if count != pranks.total:
		faults.append("Expected %d distinct actual cart shoves, got %d" % [pranks.total, count])
	if pranks.finale.is_empty() or not saw_warning:
		faults.append("Staff warning or finale missing")
	var owners := {}
	var scenes := {}
	for incident in pranks.incidents:
		owners[incident["owner"]] = true
		scenes[incident["scene"]] = true
		if _take._shoppers.people[incident["owner"]].cart.shove_count != 1:
			faults.append("A cart did not receive exactly one shove")
	if owners.size() != count or scenes.size() != count:
		faults.append("An owner or an altercation repeated")
	if not _silent.is_empty():
		faults.append("Missing stream or mouth track: " + str(_silent))
	if not Progression.is_completed(level - 1) or not Progression.is_unlocked(level):
		faults.append("Campaign did not advance")
	if follow and _take._highlights.views() == 0:
		faults.append("A visible altercation earned no views")
	if not follow and _take._highlights.views() != 0:
		faults.append("Off-camera encounter earned views")
	if args.has("aggressive") and not saw_square_up:
		faults.append("No aggressive shopper performance")
	if return_test and not returned:
		faults.append("Dex did not return the last cart during the manager finale")
	if level == 2 and not _lines.any(func(id: String) -> bool: return id.begins_with("final_")):
		faults.append("Missing voiced finale")
	if not faults.is_empty():
		push_error(str(faults))
		get_tree().quit(1)
		return
	print(
		"PASS level ",
		level,
		" seed ",
		_seed,
		" carts ",
		count,
		" finale ",
		pranks.finale,
		" reactions ",
		saw_square_up,
		" recorded lines ",
		_lines.size()
	)
	if follow:
		await _replay(level, pranks)
	await _finish(true)


func _configure(node: Node) -> void:
	if node is BaysideTake:
		node.cart_encounter_seed = _seed


func _library(level: int) -> bool:
	var remaining := {}
	var recorded = JSON.parse_string(
		FileAccess.get_file_as_string(BaysideCartEncounters.DATA + "_mouth.json")
	)
	var checked := 0
	for seed_value in range(1, 13):
		_seed = seed_value
		_game._start_level(level - 1)
		_game.set_process(false)
		_take = _game._world
		var pranks := _take._cart_pranks
		await get_tree().physics_frame
		if seed_value == 1:
			for id: String in pranks._catalog:
				var entry: Dictionary = pranks._catalog[id]
				if not entry["temperaments"].is_empty():
					remaining[id] = true
				for row: Dictionary in entry["lines"]:
					if not _check_recording(entry, row, recorded):
						return false
			checked = remaining.size()
		pranks.incidents.append({})
		for id: String in remaining.keys():
			for candidate in pranks.cast:
				if not pranks._compatible(candidate, id, pranks._catalog[id]):
					continue
				if not pranks._cart_accessible(candidate.person.cart):
					continue
				var route := pranks._path_from(
					BaysideShoppers.at(167, 135.5), candidate.person.cart.behind(0.61)
				)
				if not route.is_empty():
					remaining.erase(id)
					if candidate.profile == "aggressive":
						print(
							"Aggressive candidate ",
							id,
							" seed ",
							seed_value,
							" at ",
							candidate.department
						)
					break
		if remaining.is_empty():
			print(
				"PASS level ",
				level,
				" library: ",
				checked,
				" reachable scenes with voices and mouth tracks"
			)
			return checked >= 20
	push_error("Uncast or unreachable: " + str(remaining.keys()))
	return false


func _check_recording(entry: Dictionary, row: Dictionary, tracks: Dictionary) -> bool:
	var suffixes: Array = [""]
	if row["speaker"] == "owner":
		var profiles: Array = entry["temperaments"]
		if profiles.is_empty():
			profiles = _take._cart_pranks.profile_voices.keys()
		suffixes = profiles.map(
			func(profile: String) -> String: return "_" + _take._cart_pranks.profile_voices[profile]
		)
	elif row["speaker"] == "witness":
		suffixes = ["_roger", "_sarah"]
	for suffix: String in suffixes:
		var id: String = row["id"] + suffix
		if (
			not tracks.has(id)
			or not ResourceLoader.exists(BaysideCartEncounters.AUDIO.path_join(id + ".ogg"))
		):
			push_error("Missing recording or mouth track: " + id)
			return false
	return true


func _film(pranks: BaysideCartEncounters) -> void:
	var player := _take._player
	var origin := _take._dex.position
	for angle in [0.0, -0.9, 0.9, -1.65, 1.65, PI]:
		var shot := origin - _take._dex.global_basis.z.rotated(Vector3.UP, angle) * 3.25
		if (
			pranks._clear(shot, _take._dex)
			and pranks._sight(shot + Vector3.UP * 1.49, _take._dex.head())
		):
			player.position = shot
			player.velocity = Vector3.ZERO
			player.camera.look_at(_take._dex.chest(), Vector3.UP)
			return


func _pause_mid_line() -> void:
	_game._show_pause()
	var time := _take._dialogue.elapsed
	for frame in 18:
		await get_tree().physics_frame
	assert(is_equal_approx(_take._dialogue.elapsed, time))
	_button("Resume").pressed.emit()
	_game.set_process(false)


func _replay(level: int, pranks: BaysideCartEncounters) -> void:
	var views := _take._highlights.views()
	_button("Continue").pressed.emit()
	_game.set_process(false)
	assert(_take.free_play and _take._roll)
	var time := _take._escalation.now
	for frame in 30:
		await get_tree().physics_frame
	assert(_take._escalation.now > time and _take._highlights.views() == views)
	_game._show_pause()
	_button("Restart Level").pressed.emit()
	_game.set_process(false)
	_take = _game._world
	assert(not _take.free_play and _take._cart_pranks.incidents.is_empty())
	assert(_take._cart_pranks.total == pranks.total and _take._highlights.views() == 0)
	for candidate in _take._cart_pranks.cast:
		assert(candidate.person.cart.shove_count == 0)
	assert(Progression.is_completed(level - 1))
	print("PASS pause, visible footage, Continue, restart")


func _button(label: String) -> Button:
	for button: Button in _game.get_node("GameUi/MenuHost").find_children(
		"*", "Button", true, false
	):
		if button.text == label:
			return button
	return null


func _finish(passed: bool) -> void:
	_game._ui.stop_audio()
	_game._close_world()
	var until := Time.get_ticks_msec() + 160
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
	get_tree().quit(0 if passed else 1)


func _capture(
	line: Dictionary, clip: AudioStream, mouth: Array, _offset: float, _duration: float
) -> void:
	if line.get("audio_folder") != BaysideCartEncounters.AUDIO:
		return
	var id: String = line["id"]
	_lines.append(id)
	if not clip or mouth.is_empty():
		_silent.append(id)
