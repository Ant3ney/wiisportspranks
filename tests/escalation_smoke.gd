extends Node

const Tier := FilmingAngerRules.Tier
const Mode := BaysideIntervention.Mode
const Response := BaysideIntervention.Response
const Conflict := BaysidePlayerConflict.Stage

var _take: BaysideTake
var _camera: Cameraman
var _world_summary := ""
var _timed_out := false
var _edits: Array[String] = []
var _spoken: Array[String] = []
var _silent: Array[String] = []

@onready var _game: Node = $Game


func _ready() -> void:
	await get_tree().process_frame
	get_tree().node_added.connect(_seed_bayside)
	var passed: bool = await _run()
	_game._close_world()
	var mix_until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < mix_until:
		await get_tree().process_frame
	get_tree().quit(0 if passed else 1)


func _seed_bayside(node: Node) -> void:
	if node is BaysideTake:
		node.cart_encounter_seed = 1


func _run() -> bool:
	if not _check_film_budget():
		return false
	if OS.get_cmdline_user_args().has("unfilmed"):
		return await _unfilmed_takes()
	if OS.get_cmdline_user_args().has("conflict"):
		return await _conflict_paths()
	if OS.get_cmdline_user_args().has("harassment"):
		return await _harassment_paths()
	if OS.get_cmdline_user_args().has("phone"):
		return await _police_phone()
	if OS.get_cmdline_user_args().has("complaints"):
		_start(0)
		return await _complaints()
	var police := OS.get_cmdline_user_args().has("police")
	var index := 1 if police else 0
	if police:
		Profile.record_completion(Progression.CAMPAIGN.scenarios[0].id)
	_start(index)
	if police:
		if not await _police():
			return false
	else:
		if not await _check_framing() or not await _security():
			return false
	if not await _finish_take(index, Tier.CALL_POLICE if police else Tier.CALL_SECURITY):
		return false
	if (
		_timed_out
		or not await _continue_after_escort(Tier.CALL_POLICE if police else Tier.CALL_SECURITY)
	):
		return false
	assert(_silent.is_empty(), "Silent dynamic lines: " + str(_silent))
	_start(index)
	assert(_take._intervention.mode == Mode.AUTHORED and _take._intervention.cases.is_empty())
	assert(
		_take._escalation.people.values().all(
			func(person: FilmingAnger) -> bool: return person.anger == 0.0
		)
	)
	print("PASS escalation ", "police" if police else "security")
	return true


func _start(index: int) -> void:
	_game._start_level(index)
	_game.set_process(false)
	_take = _game._world as BaysideTake
	_camera = _take._player
	_edits.clear()
	_spoken.clear()
	_silent.clear()
	_world_summary = ""
	_take._intervention.dialogue.line_started.connect(_verify_voice)
	_take._intervention.dialogue.edit_reached.connect(
		func(effect: String) -> void:
			var track := _take._audio._edit
			if track.playing and track.stream == BaysideTakeAudio.EDITS[effect]:
				_edits.append(effect)
	)
	_take.succeeded.connect(func() -> void: _world_summary = _take.take_summary())


func _unfilmed_takes() -> bool:
	for index in [0, 1]:
		_start(index)
		_place_camera(BaysideShoppers.at(208.0, 114.3))
		_aim(_camera.camera.global_position + Vector3.DOWN)
		await _wait(
			func() -> bool: return Progression.is_completed(index),
			"take completes while the player stays away and looks down",
			500.0
		)
		if _timed_out:
			return false
		assert(_world_summary == "0 views" and Progression.is_unlocked(index + 1))
		var labels := _game.get_node("GameUi/MenuHost").find_children("*", "Label", true, false)
		assert(labels.any(func(label: Label) -> bool: return label.text == _world_summary))
		print("Completed unfilmed supermarket level ", index + 1)
	print("PASS both supermarket levels complete and unlock at zero views")
	return true


func _conflict_paths() -> bool:
	await _shopper_retaliation()
	for ending: String in ["Arrested", "Knocked Out", "Died"]:
		_start(0)
		if ending == "Died":
			_game._succeed_level()
			_result_button("Continue").pressed.emit()
			_game.set_process(false)
			assert(_take.free_play)
		var officer := await _officer_for_conflict()
		if _timed_out:
			return false
		var sprint := ending != "Arrested"
		var contacts := 2 if sprint else 3
		for hit in contacts:
			await _bump_officer(officer, sprint)
			if hit + 1 < contacts:
				assert(_take._conflict.stage == Conflict.IDLE)
				var pressure := _take._conflict.pressure_on(officer)
				assert(is_equal_approx(pressure, (hit + 1) * (1.6 if sprint else 1.0)))
				await _seconds(0.35)
		await _wait(
			func() -> bool: return _spoken.has("dynamic_player_stop"), "officer's stop order"
		)
		assert(_take._conflict.stage == Conflict.ORDERED)
		match ending:
			"Arrested":
				await _wait(
					func() -> bool: return _spoken.has("dynamic_player_arrest"), "voiced arrest"
				)
			"Knocked Out":
				_aim(_camera.camera.global_position + Vector3.RIGHT * 8.0)
				Input.action_press(&"sprint")
				Input.action_press(&"move_forward")
				await _wait(
					func() -> bool: return _spoken.has("dynamic_player_pursuit"),
					"voiced pursuit start"
				)
			"Died":
				await _seconds(0.30)
				await _bump_officer(officer)
		await _check_terminal_result(ending)
		Input.action_release(&"move_forward")
		Input.action_release(&"sprint")
		if _timed_out:
			return false
		assert(_silent.is_empty())
		print("PASS police player outcome ", ending)
	return await _armed_shoppers()


func _shopper_retaliation() -> void:
	_start(0)
	_take.escalation_rules.allow_security = false
	_take.escalation_rules.allow_police = false
	var patient := _take._shoppers.actor("PhoneShopper")
	var irritable := _take._shoppers.actor("Malik")
	var volatile := _take._shoppers.actor("owen")
	for actor: BaysideCastActor in [patient, irritable, volatile]:
		actor.position = BaysideShoppers.at(202.0, 116.0)
		actor.halt()
		var camera_start := actor.position + Vector3.RIGHT * 0.92
		_place_camera(camera_start)
		_aim(actor.chest())
		for hit in 3:
			_camera.contact_driven.emit(actor, 9.0, 6.1)
			await _seconds(1.12)
		if actor == patient:
			assert(_camera.position.distance_to(camera_start) < 0.04)
		elif actor == irritable:
			assert(_camera.position.distance_to(camera_start) > 0.06)
			assert(_take._conflict._hits_taken == 0)
		else:
			assert(_take._conflict._hits_taken > 0)
		actor.position += Vector3.BACK * 2.35
	print("PASS patient, irritable, and volatile NPCs react differently to the same contact")


func _armed_shoppers() -> bool:
	if not Progression.is_unlocked(1):
		Profile.record_completion(Progression.CAMPAIGN.scenarios[0].id)
	for index in [0, 1]:
		_start(index)
		_take.escalation_rules.allow_security = false
		_take.escalation_rules.allow_police = false
		var id := "ProduceNeighbor" if index == 0 else "FrontWindow"
		var actor := _take._shoppers.actor(id)
		actor.position = BaysideShoppers.at(202.0, 116.0)
		actor.halt()
		for hit in 4:
			_place_camera(actor.position + Vector3.RIGHT * 0.92)
			_aim(actor.chest())
			_camera.contact_driven.emit(actor, 9.0, 6.1)
			await _seconds(1.12)
		await _check_terminal_result("Died")
		assert(("Stabbed" if index == 0 else "Shot") in _world_summary)
	print("PASS armed civilian branches")
	return not _timed_out


func _harassment_paths() -> bool:
	if not await _manager_interruption():
		return false
	if not await _follow_reports(false) or not await _follow_reports(true):
		return false
	for force in [3.2, 6.2]:
		if not await _shover_punches(force):
			return false
	return true


func _manager_interruption() -> bool:
	_start(0)
	_isolate_contact_reactions()
	_place_camera(BaysideShoppers.at(212.0, 115.5))
	_aim(_camera.camera.global_position + Vector3.DOWN)
	var manager := _take._shoppers.actor("manager")
	await _wait(
		func() -> bool:
			return (
				_take._cart_pranks.stage == BaysideCartEncounters.Stage.FINALE
				and manager.speaking()
			),
		"manager speaking in actual finale",
		190.0
	)
	if _timed_out:
		return false
	var finale := _take._dialogue.scene
	var author_mark := manager.position
	for hit in 3:
		_bump_shopper(manager, 6.2)
		await _seconds(0.65)
	await _wait(
		func() -> bool:
			return _spoken.has("dynamic_bump_warn") or _spoken.has("dynamic_bump_enough"),
		"manager voiced warning",
		9.0
	)
	if _timed_out or not _take._dialogue.suspended:
		return false
	_place_camera(BaysideShoppers.at(212.0, 115.5))
	_aim(_camera.camera.global_position + Vector3.DOWN)
	await _wait(
		func() -> bool: return _take._intervention.mode == Mode.AUTHORED,
		"manager returns to the original scene",
		39.0
	)
	if _timed_out or not _silent.is_empty():
		return false
	assert(not _take._dialogue.suspended and _take._dialogue.scene == finale)
	assert(manager.position.distance_to(author_mark) < 0.44)
	print("PASS repeated contact interrupts the scripted manager and returns her to the finale")
	return true


func _follow_reports(follow: bool) -> bool:
	_start(0)
	_isolate_contact_reactions()
	var ids := ["manager", "Robyn", "PhoneShopper", "Malik"]
	for id: String in _take._shoppers.people:
		var shopper := _take._shoppers.people[id]
		if id in ids:
			shopper.actor.position = BaysideShoppers.at(195.0 + ids.find(id) * 5.0, 114.5)
			shopper.actor.halt()
			shopper.automatic = false
		else:
			shopper.actor.hide()
	_take._escalation.people["Malik"].temperament = FilmingAngerRules.Temperament.VOLATILE
	var authority := _take._intervention
	var chain := authority.harassment
	var manager := _take._shoppers.actor("manager")
	for hit in 3:
		_bump_shopper(manager, 6.2)
		await _seconds(0.65)
	await _wait(func() -> bool: return authority.mode == Mode.HARASSMENT, "harassment warning")
	if _timed_out:
		return false
	if not follow:
		await _wait(
			func() -> bool: return chain.phase == BaysideHarassment.Phase.WALKING,
			"reporter walks away"
		)
		if _timed_out:
			return false
		_place_camera(BaysideShoppers.at(193.7, 115.4))
		_aim(_camera.camera.global_position + Vector3.DOWN)
	var reached: Array[String] = ["manager"]
	for frame in 3600:
		if authority.mode != Mode.HARASSMENT:
			break
		if (
			follow
			and (
				chain.phase
				not in [BaysideHarassment.Phase.WARNING, BaysideHarassment.Phase.RETURNING]
			)
		):
			var lead := _take._shoppers.actor(chain._lead)
			_place_camera(lead.position + Vector3.BACK * 1.12)
			_aim(lead.chest())
		if chain.joined.size() > reached.size():
			reached.assign(chain.joined)
			var reporter := _take._escalation.people[chain._lead]
			var listener := _take._escalation.people[reached[-1]]
			assert(is_equal_approx(listener.anger, reporter.anger))
			assert(listener.heard and not listener.direct and listener.provocation == 0.0)
		await get_tree().physics_frame
	if authority.mode != Mode.AUTHORED or not _silent.is_empty():
		push_error("Unfinished or silent shove report: %s %s" % [chain.phase, _silent])
		return false
	var expected := ids if follow else ids.slice(0, 2)
	if reached != expected:
		push_error("Expected reports to %s, got %s" % [expected, reached])
		return false
	assert(_take._conflict._hits_taken == (1 if follow else 0))
	print(
		"PASS shove report ",
		"chain reached the fighter" if follow else "stopped when the player left"
	)
	return true


func _shover_punches(force: float) -> bool:
	_start(0)
	_isolate_contact_reactions()
	var actor := _take._shoppers.actor("Malik")
	var hard := force >= BaysidePlayerConflict.FAST_BUMP
	var target_count := 4 if hard else 5
	for hit in target_count:
		_bump_shopper(actor, force)
		await _seconds(1.2 if hit == target_count - 3 else 0.68)
		if _take._conflict._hits_taken != int(hit + 1 == target_count):
			push_error("Shove response was out of order on hit %d at force %.1f" % [hit + 1, force])
			return false
	assert(_take._conflict.shoves_on(actor) == target_count)
	print("PASS irritable shopper punched after ", target_count, " shoves")
	return _silent.is_empty()


func _isolate_contact_reactions() -> void:
	_take.escalation_rules.allow_security = false
	_take.escalation_rules.allow_police = false


func _bump_shopper(actor: BaysideCastActor, force: float) -> void:
	_place_camera(actor.position + Vector3.BACK * 0.92)
	_aim(actor.chest())
	_camera.contact_driven.emit(actor, force, force)


func _police_phone() -> bool:
	Profile.record_completion(Progression.CAMPAIGN.scenarios[0].id)
	for level in [0, 1]:
		_start(level)
		_take.continue_simulation()
		var rules := _take.escalation_rules
		rules.allow_security = false
		rules.police_call_chance = 1.0
		rules.police_delay = 60.0
		var id := "PhoneShopper" if level == 0 else "cal"
		var npc := _take._shoppers.actor(id)
		var mark := (
			BaysideShoppers.at(182.6, 116.10) if level == 0 else BaysideShoppers.at(167.1, 134.2)
		)
		npc.position = mark
		npc.halt()
		var near := mark + Vector3.BACK * 1.8
		_place_camera(near)
		_aim(_camera.camera.global_position + Vector3.BACK * 5.0)
		var call := _take._police_call
		var delivered: Array[String] = []
		var invalid: Array[String] = []
		call.dialogue.line_started.connect(
			func(
				row: Dictionary, clip: AudioStream, mouth: Array, _offset: float, length: float
			) -> void:
				delivered.append(row["id"])
				if (
					not clip
					or mouth.is_empty()
					or length <= 0.15
					or not npc.using_device()
					or not npc._voice.playing
				):
					invalid.append(row["id"])
		)
		var person := _take._escalation.people[id]
		var incident := "cart"
		person.incident(
			rules, _take._escalation.now, 120.0, incident, "camera", npc.chest(), level == 0, false
		)
		person.heard = true
		var authority := _take._intervention
		await _wait(
			func() -> bool: return authority.cases.has(Tier.CALL_POLICE), "police call starts", 6.0
		)
		if _timed_out:
			return false
		var response: BaysideIntervention.Dispatch = authority.cases[Tier.CALL_POLICE]
		var due := response.due
		assert(call.caller == npc and npc.using_device())
		assert(authority.request(Tier.CALL_POLICE, _take._shoppers.actor("clerk"), mark, "bump"))
		assert(
			(
				authority.cases[Tier.CALL_POLICE] == response
				and response.due == due
				and response.calls == 2
			)
		)
		assert(call.caller == npc and not _take._shoppers.actor("clerk").using_device())
		await _wait(
			func() -> bool: return not call.captions().is_empty(), "nearby caller subtitles", 5.0
		)
		if _timed_out:
			return false
		assert(not _take._phone_captions.is_empty())
		var elapsed := call.dialogue.elapsed
		get_tree().paused = true
		await _seconds(0.22)
		assert(call.dialogue.elapsed == elapsed and npc.using_device())
		get_tree().paused = false
		_place_camera(BaysideShoppers.at(210.0, 112.8))
		await _seconds(0.10)
		assert(call.captions().is_empty() and _take._phone_captions.is_empty())
		_place_camera(near)
		_aim(_camera.camera.global_position + Vector3.BACK * 5.0)
		await _wait(
			func() -> bool: return not is_instance_valid(call.caller), "caller hangs up", 22.0
		)
		if _timed_out:
			return false
		assert(not npc.using_device() and call.captions().is_empty())
		var ending := "police_phone_outside" if level == 0 else "police_phone_inside"
		assert(
			(
				delivered.size() == 3
				and delivered.front() == "police_phone_store"
				and delivered.back() == ending
			)
		)
		assert(
			(
				delivered[1].begins_with("police_phone_cart")
				if level == 0
				else delivered[1] == "police_phone_heard"
			)
		)
		if not invalid.is_empty():
			push_error("Unvoiced or mistimed phone dialogue: " + str(invalid))
			return false
		print("PASS voiced police call level ", level + 1, " ", delivered)
	return true


func _officer_for_conflict() -> BaysideCastActor:
	var rules := _take.escalation_rules
	rules.police_delay = 0.0
	rules.call_seconds = 0.0
	var authority := _take._intervention
	var spot := BaysideShoppers.at(201.0, 116.0)
	var caller := _take._shoppers.actor("clerk")
	assert(authority.request(Tier.CALL_POLICE, caller, spot, "bump"))
	var ticket := authority.cases[Tier.CALL_POLICE]
	await _wait(func() -> bool: return is_instance_valid(ticket.actor), "officer dispatched", 4.0)
	if _timed_out:
		return null
	ticket.actor.position = spot
	ticket.actor.halt()
	ticket.state = Response.MONITORING
	return ticket.actor


func _bump_officer(officer: BaysideCastActor, sprint := true) -> void:
	_place_camera(officer.position + Vector3.RIGHT * 2.0)
	_aim(officer.chest())
	if sprint:
		await _sprint_forward(0.62)
	else:
		Input.action_press(&"move_forward")
		await _seconds(0.69)
		Input.action_release(&"move_forward")


func _check_terminal_result(ending: String) -> void:
	await _wait(func() -> bool: return _result_button("ReplayLevel") != null, ending, 18.0)
	if _timed_out:
		return
	assert(_take.terminal_result == ending and Progression.is_completed(_game._level_index))
	assert(_take._highlights.views() >= FilmingHighlights.ENDING_VIEWS)
	assert(_result_button("ContinueToNextLevel") and not _result_button("Continue"))
	assert(_take._player._ending and not _take._roll and get_tree().paused)


func _result_button(id: String) -> Button:
	return _game.get_node("GameUi/MenuHost").find_child(id, true, false) as Button


func _verify_voice(
	row: Dictionary, stream: AudioStream, mouth: Array, offset: float, duration: float
) -> void:
	var speaker := _take._intervention._resolve_actor(row["speaker"]) as BaysideCastActor
	if not stream or mouth.is_empty() or duration <= 0.15 or offset >= stream.get_length():
		_silent.append(row["id"])
	elif not speaker or not speaker._voice.playing or speaker._voice.stream != stream:
		_silent.append(row["id"])
	else:
		_spoken.append(row["id"])


func _complaints() -> bool:
	var person := _take._shoppers.actor("PhoneShopper")
	_place_camera(person.position + person.global_basis.z * 1.85)
	_aim(person.head().lerp(person.chest(), 0.48))
	await _wait(
		func() -> bool: return _spoken.has("dynamic_camera_question"), "voiced recording question"
	)
	await _wait(
		func() -> bool: return _spoken.has("dynamic_camera_object"),
		"voiced request to stop recording",
		23.0
	)
	assert(_take._escalation.people["PhoneShopper"].anger < 12.0)
	await _wait(
		func() -> bool: return _take._intervention.mode == Mode.AUTHORED, "recording complaint ends"
	)
	_place_camera(person.position + Vector3.BACK * 1.03)
	_aim(person.chest())
	await _sprint_forward(0.43)
	await _seconds(_take.escalation_rules.impact_cooldown)
	_place_camera(person.position + Vector3.BACK * 1.05)
	_aim(person.chest())
	await _sprint_forward(0.43)
	await _wait(
		func() -> bool:
			return _spoken.has("dynamic_bump_object") or _spoken.has("dynamic_bump_question"),
		"voiced bump complaint"
	)
	await _wait(
		func() -> bool: return _take._intervention.mode == Mode.AUTHORED, "bump complaint ends"
	)

	var shopper := _take._shoppers.people["marcos"]
	var cart := shopper.cart
	_place_camera(cart.position + Vector3.BACK * 1.37)
	_aim(cart.center())
	await _sprint_forward(0.52)
	await _wait(
		func() -> bool: return _spoken.has("dynamic_cart_question"), "voiced cart complaint"
	)
	await _wait(
		func() -> bool: return _take._intervention.mode == Mode.AUTHORED, "cart complaint ends"
	)
	_place_camera(cart.position + Vector3.BACK * 1.37)
	_aim(cart.center())
	await _sprint_forward(0.52)
	await _wait(func() -> bool: return _spoken.has("dynamic_cart_object"), "voiced cart warning")
	await _wait(
		func() -> bool: return _take._intervention.mode == Mode.AUTHORED, "cart warning ends"
	)

	var shelf: BaysideShelf
	var shelf_point := BaysideShoppers.at(170.8, 144.93)
	for candidate in _take._site.store.shelves:
		if candidate.position.distance_to(shelf_point) < 0.08:
			shelf = candidate
			break
	assert(is_instance_valid(shelf))
	var spill_sources: Array[PhysicsBody3D] = []
	shelf.stock_spilled.connect(
		func(_at: Vector3, instigator: PhysicsBody3D) -> void: spill_sources.append(instigator)
	)
	shopper.actor.position = shelf.position + Vector3.RIGHT * 2.05 + Vector3.BACK * 1.58
	shopper.actor.face(shelf.position)
	_place_camera(shelf.position + Vector3.RIGHT * 1.90)
	_aim(shelf.position + Vector3.UP * 0.92)
	await _sprint_forward(0.52)
	assert(spill_sources.has(_camera), "The physical spill remembers the cameraman.")
	await _wait(
		func() -> bool:
			return _spoken.has("dynamic_spill_question") or _spoken.has("dynamic_spill_object"),
		"voiced shelf spill complaint"
	)
	if _timed_out or not _silent.is_empty():
		push_error("Missing complaints or voice tracks: " + str(_silent))
		return false
	assert(
		_take._intervention.cases.is_empty(),
		"The reaction barks leave authority thresholds in place."
	)
	print("PASS voiced off-script recording, bump, cart, and stock spill reactions")
	return true


func _sprint_forward(seconds: float) -> void:
	Input.action_press(&"sprint")
	Input.action_press(&"move_forward")
	await _seconds(seconds)
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")


func _check_film_budget() -> bool:
	var rules := FilmingAngerRules.new()
	var civilian := FilmingAnger.new(FilmingAngerRules.Role.CIVILIAN, 1.0)
	for second in 298:
		civilian.incident(
			rules, second, rules.filming_per_second, "filming", "camera", Vector3.ZERO, false, false
		)
		assert(civilian.tier(rules, 0.0) < Tier.CALL_POLICE)
	civilian.incident(
		rules, 299.0, rules.filming_per_second, "filming", "camera", Vector3.ZERO, false, false
	)
	assert(civilian.tier(rules, 0.0) == Tier.CALL_POLICE)
	civilian.advance(rules, 3.0, 299.0 + rules.decay_delay + 3.0)
	assert(civilian.tier(rules, 0.0) < Tier.CALL_POLICE)
	return true


func _check_framing() -> bool:
	var actor := _take._shoppers.actor("PhoneShopper")
	var person := _take._escalation.people["PhoneShopper"]
	_place_camera(actor.position + actor.global_basis.z * 4.25)
	_aim(actor.head())
	await _seconds(2.4)
	assert(person.camera_time == 0.0, "A distant shot cannot be noticed.")
	var facing := actor.rotation.y
	_place_camera(actor.position + Vector3.FORWARD * 2.65)
	actor.face(_camera.position)
	_aim(actor.head().lerp(actor.chest(), 0.48))
	await _seconds(2.4)
	assert(person.camera_time == 0.0, "The shop window blocks camera awareness.")
	actor.rotation.y = facing
	_place_camera(actor.position + actor.global_basis.z * 1.85)
	_aim(actor.head().lerp(actor.chest(), 0.48))
	await _seconds(3.0)
	assert(
		person.camera_time > 2.5 and person.anger > 0.20 and person.anger < 1.3,
		"A close, centered shot builds anger slowly."
	)
	_aim(_camera.camera.global_position + Vector3.DOWN)
	await _seconds(1.6)
	assert(person.camera_time == 0.0, "Looking away releases the sustained shot.")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F7
	key.pressed = true
	_take._escalation_debug._unhandled_key_input(key)
	await _seconds(0.30)
	assert("PhoneShopper" in _take._escalation_debug._readout.text)
	_take._escalation_debug._unhandled_key_input(key)
	print("Framing, patience and decay calibrated")
	return true


func _security() -> bool:
	var rules := _take.escalation_rules
	rules.allow_police = false
	rules.security_call_chance = 1.0
	rules.escort_disruption = 400.0
	var customer := _take._shoppers.actor("PhoneShopper")
	var neighbor := _take._shoppers.actor("Robyn")
	var tension := _take._escalation
	_place_camera(_take._dex.position + Vector3.BACK * 3.0)
	_aim(_take._dex.chest())
	await _wait(
		func() -> bool: return _take._dialogue.scene == "intro" and _take._dialogue.talking(),
		"authored introduction"
	)
	var far := tension.people["PlazaCart"].anger
	var before := tension.people["PhoneShopper"].anger
	_place_camera(customer.position + Vector3.BACK * 1.05)
	_aim(customer.chest())
	Input.action_press(&"sprint")
	Input.action_press(&"move_forward")
	await _seconds(0.60)
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	assert(
		tension.people["PhoneShopper"].anger >= before + rules.run_bump,
		"Actual sprint contact raises anger."
	)
	assert(tension.people["PlazaCart"].anger == far, "A far NPC ignores a local shove.")
	assert(tension.tension_at(customer.position) > 0.0)
	assert(tension.tension_at(_take._shoppers.actor("PlazaCart").position) == 0.0)
	var anger := tension.people["PhoneShopper"].anger
	_camera.contact_driven.emit(customer, 8.0, 8.0)
	assert(
		tension.people["PhoneShopper"].anger == anger,
		"Contact cooldown absorbs continuous pressure."
	)
	await _seconds(rules.impact_cooldown)
	_camera.contact_driven.emit(customer, 8.0, 8.0)
	await _wait(func() -> bool: return _take._intervention.mode == Mode.COMPLAINT, "interruption")
	var checkpoint := _take._dialogue.elapsed
	var row := _take._dialogue._index
	assert(_take._dialogue.suspended and not _take._dialogue.talking())
	await _seconds(0.30)
	assert(_take._dialogue.elapsed == checkpoint and _take._dialogue._index == row)
	await _wait(func() -> bool: return _take._intervention.mode == Mode.AUTHORED, "resume")
	await _seconds(0.25)
	assert(not _take._dialogue.suspended and _take._dialogue.elapsed > checkpoint)
	for i in 5:
		_camera.contact_driven.emit(customer, 8.0, 8.0)
		_camera.contact_driven.emit(neighbor, 8.0, 8.0)
		await _seconds(rules.impact_cooldown + 0.10)
	var ticket: BaysideIntervention.Dispatch = _take._intervention.cases[Tier.CALL_SECURITY]
	assert(ticket.calls >= 2 and _take._intervention.cases.size() == 1)
	assert(
		ticket.state == Response.DISPATCHED and ticket.actor == null,
		"A call dispatches one delayed responder."
	)
	assert(tension.people["PhoneShopper"].reported == Tier.CALL_SECURITY)
	await _wait(
		func() -> bool: return _take._intervention.mode == Mode.WARNING, "guard warning", 55.0, true
	)
	assert(ticket.actor != null)
	await _wait(
		func() -> bool: return ticket.state == Response.MONITORING,
		"guard lets take continue",
		26.0,
		true
	)
	_camera.contact_driven.emit(ticket.actor, 8.0, 8.0)
	await _seconds(rules.impact_cooldown + 0.15)
	_camera.contact_driven.emit(ticket.actor, 8.0, 8.0)
	await _wait(
		func() -> bool: return _take._intervention.mode == Mode.INTERVIEW,
		"security ejects crew after another disturbance",
		30.0,
		true
	)
	assert(_take._intervention.cases[Tier.CALL_SECURITY].actor == ticket.actor)
	print(
		"Complaint paused and resumed; simultaneous calls dispatched one guard; further disturbances triggered escort"
	)
	return true


func _police() -> bool:
	var world := _take as BaysideSecondTake
	var rules := world.escalation_rules
	rules.security_call_chance = 1.0
	rules.security_delay = 18.0
	rules.police_delay = 5.0
	_place_camera(BaysideShoppers.at(208.0, 114.3))
	_aim(_camera.camera.global_position + Vector3.DOWN)
	await _wait(
		func() -> bool: return world._cart_pranks.incidents.size() == 1,
		"selected cart shove",
		100.0
	)
	if _timed_out:
		return false
	var cart := world._cart
	var owner := world._cart_pranks._owner
	var target := owner.person.actor
	assert(world._escalation.people[owner.id].anger < 16.0)
	assert(world._intervention.cases.is_empty())
	for i in 7:
		if world._intervention.cases.has(Tier.CALL_POLICE):
			break
		_camera.contact_driven.emit(cart, 7.0, 7.0)
		_camera.contact_driven.emit(target, 8.0, 8.0)
		await _seconds(rules.impact_cooldown + 0.15)
	await _wait(
		func() -> bool: return world._intervention.cases.has(Tier.CALL_POLICE),
		"repeated disturbances escalating to police",
		9.0
	)
	assert(world._intervention.cases.has(Tier.CALL_POLICE))
	var police := world._intervention.cases[Tier.CALL_POLICE]
	assert(world._intervention.cases.has(Tier.CALL_SECURITY))
	assert(world._cart_pranks.stage != BaysideCartEncounters.Stage.DONE)
	await _wait(func() -> bool: return is_instance_valid(police.actor), "officer dispatched")
	var spawn := police.actor.position
	assert(spawn.z > -120.0, "Officer starts outside the store.")
	var standard_take := FilmingHighlights.new()
	for chapter: String in BaysideSecondTake.CHAPTERS:
		standard_take.capture(chapter, FilmingHighlights.Kind.PRANK, 60.0)
	assert(standard_take.views() == 9000)
	var before_arrival := world._highlights.views()
	_place_camera(BaysideShoppers.at(213.0, 114.2))
	_camera.camera.fov = 18.0
	for frame in 540:
		if police.state != Response.APPROACHING:
			break
		_aim(police.actor.chest())
		assert(world._actor_quality(world._dex) == 0.0)
		await get_tree().physics_frame
	var arrival_views := world._highlights.views() - before_arrival
	assert(
		arrival_views >= standard_take.views(),
		"Officer-only approach earned %d views." % arrival_views
	)
	print("Officer-only arrival earned ", arrival_views, " views")
	await _wait(
		func() -> bool: return world._intervention.mode == Mode.INTERVIEW,
		"police intervention",
		65.0
	)
	assert(police.actor.position.distance_to(spawn) > 10.0 and police.actor.position.z < -126.0)
	assert(world._dialogue.scene.is_empty() and not world._shove.active())
	assert(world._intervention.dialogue.flags["ricky"])
	assert(cart.shove_count == 1)
	print("Officer walked from the plaza to the crew and replaced the authored scene")
	return true


func _finish_take(index: int, resolution: FilmingAngerRules.Tier) -> bool:
	_place_camera(BaysideShoppers.at(213.0, 114.2))
	_aim(_camera.camera.global_position + Vector3.DOWN)
	await _wait(
		func() -> bool: return _take._intervention.mode == Mode.ESCORT, "walkout starts", 48.0
	)
	assert(_take._intervention.mode == Mode.ESCORT and _take._intervention.resolution == resolution)
	assert(
		(
			_spoken.has("dynamic_officer_intro") and _spoken.has("dynamic_officer_explains")
			if resolution == Tier.CALL_POLICE
			else _spoken.has("dynamic_guard_leave")
		)
	)
	assert(_edits.has("bass" if resolution == Tier.CALL_POLICE else "brake"))
	await _wait(
		func() -> bool: return _take._intervention.mode == Mode.OUTRO,
		"escorted crew reaches the plaza",
		70.0
	)
	assert(
		_take._dex.position.z > -119.65 and _camera.position.distance_to(_take._dex.position) > 20.0
	)
	await _wait(
		func() -> bool: return Progression.is_completed(index),
		"escort saves a successful take",
		26.0
	)
	assert(Progression.is_unlocked(index + 1))
	assert("views" in _world_summary and "Escorted out" in _world_summary)
	if resolution == Tier.CALL_POLICE:
		assert(
			_spoken.has("dynamic_ricky_outside"),
			"The alternate Level 2 outro has Ricky's new recording."
		)
	return true


func _continue_after_escort(resolution: FilmingAngerRules.Tier) -> bool:
	var authority := _take._intervention
	var previous := authority.cases[resolution]
	var camera_position := _camera.position
	var button := _game.get_node("GameUi/MenuHost").find_child("Continue", true, false) as Button
	assert(button and get_tree().paused and previous.state == Response.RESOLVED)
	button.pressed.emit()
	_game.set_process(false)
	assert(_game._world == _take and _take.free_play and _camera.position == camera_position)
	assert(authority.mode == Mode.AUTHORED and authority.held().is_empty())
	assert(authority.can_request(Tier.CALL_SECURITY) and authority.can_request(Tier.CALL_POLICE))
	if resolution != Tier.CALL_POLICE:
		return true

	var clerk := _take._shoppers.actor("clerk")
	assert(authority.request(resolution, clerk, _take._dex.position, "cart"))
	var followup := authority.cases[resolution]
	assert(followup != previous and followup.actor == previous.actor)
	await _wait(func() -> bool: return authority.mode == Mode.ESCORT, "free play escort", 65.0)
	await _wait(
		func() -> bool:
			return authority.mode == Mode.AUTHORED and followup.state == Response.RESOLVED,
		"free play resumes after escort",
		45.0
	)
	assert(_game._world == _take and not get_tree().paused and _take._roll)
	assert(_game._result_detail == _world_summary and _take.take_summary() == _world_summary)
	print("PASS free play resumed after a second police escort")
	return not _timed_out


func _place_camera(at: Vector3) -> void:
	_camera.position = at
	_camera.velocity = Vector3.ZERO


func _aim(at: Vector3) -> void:
	var offset := at - _camera.camera.global_position
	_camera.rotation.y = atan2(-offset.x, -offset.z)
	_camera.camera.rotation.x = atan2(offset.y, Vector2(offset.x, offset.z).length())


func _seconds(seconds: float) -> void:
	for frame in ceili(seconds * 60.0):
		await get_tree().physics_frame


func _wait(check: Callable, description: String, seconds := 19.0, follow := false) -> void:
	for frame in ceili(seconds * 60.0):
		if check.call():
			return
		if follow and is_instance_valid(_take):
			if _camera.position.distance_to(_take._dex.position) > 3.5:
				_place_camera(_take._dex.position + Vector3.BACK * 2.4)
			_aim(_take._dex.chest())
		await get_tree().physics_frame
	_timed_out = true
	push_error(
		(
			"Timed out waiting for %s. Story %s %s. Intervention %s"
			% [
				description,
				_take._story_phase(),
				_take._dialogue.scene,
				_take._intervention.debug_status()
			]
		)
	)
