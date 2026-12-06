class_name BaysideLevel
extends BaysideTake

enum Phase {
	FIND_DEX, INTRO, ENTRY, CEREAL, TO_DRINKS, DRINKS, TO_PRODUCE, PRODUCE, EXIT, OUTRO, FINISHED
}

const JAMES := preload("res://assets/bayside/james_park.glb")
const AUDIO_FOLDER := "res://assets/audio/bayside"
const ATTENTION := FilmingAwareness.State
const NAMES := {
	"dex": "Dex",
	"james": "James",
	"marcos": "Marcos",
	"renee": "Renee",
	"owen": "Owen",
	"lena": "Lena",
	"nina": "Nina",
	"clerk": "Employee",
	"manager": "Manager"
}
const CALLS := ["call_one", "call_two", "call_three"]
const CALL_AT := [0.25, 5.7, 12.1]
const ENCOUNTERS := ["cereal", "beverages", "produce"]
const OWNERS := ["marcos", "renee", "owen"]
const OPENING_HOLD := 0.74

var phase := Phase.FIND_DEX
var footage := PackedFloat32Array([0.0, 0.0, 0.0])

var _james: BaysideCastActor
var _age := 0.0
var _calls := 0
var _entry_pause := 0.0
var _entry_comment := false
var _entry_inspected := false
var _scene_started := false
var _encounter := 0
var _staging := 0.0
var _report := 0
var _escort := false
var _reframe_until := 0.0


func _ready() -> void:
	_dex = BaysideCastActor.place(self, "DexDaring", DEX, $DexMark.position)
	_james = BaysideCastActor.place(self, "JamesPark", JAMES, $JamesMark.position)
	_dex.face(player_spawn.position)
	_james.face($DexMark.position)
	_james.hide()
	_james.collision_layer = 0
	_prepare_take("first_day", NAMES, AUDIO_FOLDER)
	_james.footstep.connect(_audio.step)


func take_summary() -> String:
	var count := 0
	for seconds in footage:
		if seconds >= 1.4:
			count += 1
	return "%d of 3 encounters captured" % count


func _physics_process(delta: float) -> void:
	if not _roll or phase == Phase.FINISHED:
		return
	_age += delta
	_james.advance_walk(delta)
	if not _advance_store(delta):
		return
	_update_report()
	if _shove.advance(delta):
		_sound_cart_push()
	_update_arrivals()
	_dialogue.advance(delta)

	match phase:
		Phase.FIND_DEX:
			_opening(delta)
		Phase.INTRO:
			framing_changed.emit(_framing.steady() and _dex_visible())
			if _dialogue.scene.is_empty():
				_start_travel(Phase.ENTRY, $Routes/ToCereal, 2.0, 0)
		Phase.ENTRY, Phase.TO_DRINKS, Phase.TO_PRODUCE, Phase.EXIT:
			_follow(delta)
		Phase.CEREAL, Phase.DRINKS, Phase.PRODUCE:
			_encounter_update(delta)
		Phase.OUTRO:
			_outro(delta)


func _opening(delta: float) -> void:
	if _hold_opening_shot(delta, OPENING_HOLD) and _dialogue.scene.is_empty():
		_phase(Phase.INTRO)
		_dialogue.play("intro")
		direction_changed.emit("", "", -1.0)
	elif _calls < CALLS.size() and _age >= CALL_AT[_calls] and _dialogue.scene.is_empty():
		_dialogue.play(CALLS[_calls])
		_calls += 1


func _start_travel(next: Phase, marks: Node3D, pace: float, encounter := -1) -> void:
	_phase(next)
	var path := _marks(marks)
	_dex.mood("plain")
	if encounter >= 0:
		var cart := _shoppers.encounters[encounter].cart
		path.append(cart.behind(0.58))
	_dex.route(path, pace)


func _follow(delta: float) -> void:
	var target_hint := ""
	match phase:
		Phase.ENTRY:
			target_hint = "Follow Dex into the supermarket."
			_entry_beat(delta)
		Phase.TO_DRINKS:
			target_hint = "Follow Dex to beverages."
		Phase.TO_PRODUCE:
			target_hint = "Follow Dex to produce."
		Phase.EXIT:
			target_hint = "Follow Dex outside."
			_walk_escort()

	var waiting := _waiting_for_camera()
	var in_frame := _dex_visible()
	var detail := ""
	if phase == Phase.ENTRY and _dex.waypoint() < 4:
		detail = "WASD to move. Keep Dex in the shot."
	elif waiting:
		detail = _look_hint(_dex)
	direction_changed.emit(target_hint, detail, -1.0)
	framing_changed.emit(in_frame and _framing.steady())
	if not _dex.walking() and _dialogue.scene.is_empty():
		match phase:
			Phase.ENTRY:
				_stage_encounter(0, Phase.CEREAL)
			Phase.TO_DRINKS:
				_stage_encounter(1, Phase.DRINKS)
			Phase.TO_PRODUCE:
				_stage_encounter(2, Phase.PRODUCE)
			Phase.EXIT:
				_phase(Phase.OUTRO)
		return

	if waiting or _entry_pause > 0.0:
		_dex.stand()
		if waiting:
			_dex.look_at_node(_player.camera)
			if _dex.position.distance_to(_player.position) > 13.0:
				_dex.face(_player.position, minf(1.0, delta * 3.5))
		return
	if _dialogue.scene.is_empty() and not _dex.walking():
		return
	if _dialogue.scene.is_empty() or _dialogue.elapsed < 0.15:
		if fposmod(_age, 6.3) < 1.15:
			_dex.look_at_node(_player.camera)
		else:
			_dex.gaze_active = false
	_dex.advance_walk(delta)


func _entry_beat(delta: float) -> void:
	if _dex.waypoint() < 4:
		return
	if not _entry_inspected:
		_entry_inspected = true
		_entry_pause = 1.37
		_dex.look_at_point(BaysideShoppers.at(164.85, 130.85) + Vector3.UP * 1.0)
		_dex.gesture("glance", 1.37)
	if _entry_pause > 0.0:
		_entry_pause -= delta
		return
	if not _entry_comment:
		_entry_comment = true
		_dialogue.play("entry")


func _stage_encounter(index: int, next: Phase) -> void:
	_phase(next)
	_encounter = index
	_cart = _shoppers.encounters[index].cart
	_dex.face(_cart.center(), 1.0)
	_dex.look_at_node(_shoppers.actor(OWNERS[index]))


func _encounter_update(delta: float) -> void:
	_dex.advance_walk(delta)
	var subject := _shoppers.actor(OWNERS[_encounter])
	var dex_visible := _dex_visible()
	var subject_visible := _actor_visible(subject)
	var cart_visible := _framing.object(_cart.center(), _cart.get_rid())
	var distance := _dex.global_position.distance_to(_player.global_position)
	if not _scene_started:
		var clear := _framing.unobstructed(_dex.head(), _dex.get_rid())
		var available := distance < 7.4 and distance > 0.95 and clear
		_staging = move_toward(_staging, 1.1 if available else 0.0, delta)
		var ready := available and (dex_visible or subject_visible or cart_visible)
		var prompt := "Get Dex and the shopper in the shot."
		var hint := _look_hint(_dex)
		if distance >= 7.4:
			hint = "Move closer."
		elif distance <= 0.95:
			hint = "Take a step back."
		elif not clear:
			hint = "Move into the aisle for a clear view."
		direction_changed.emit(prompt, "" if ready else hint, -1.0)
		framing_changed.emit(ready)
		if ready and _staging > 0.29:
			_scene_started = true
			_dialogue.flags["cart_contact"] = false
			_dialogue.play(ENCOUNTERS[_encounter])
			direction_changed.emit("", "", -1.0)
		return

	if _encounter == 2:
		for id in ["lena", "nina", "clerk", "manager"]:
			var actor := _shoppers.actor(id)
			if actor.position.distance_squared_to(_dex.position) < 24.0:
				subject_visible = subject_visible or _actor_visible(actor)
	var usable := (
		_framing.steady()
		and (
			(dex_visible and (subject_visible or cart_visible))
			or (subject_visible and _cart.shove_count > 0)
		)
	)
	if usable:
		footage[_encounter] += delta
	framing_changed.emit(usable)
	if phase == Phase.PRODUCE and _reframe_until > 0.0:
		if _age < _reframe_until:
			direction_changed.emit("Widen the shot as people join in.", "", -1.0)
		else:
			_reframe_until = 0.0
			direction_changed.emit("", "", -1.0)
	if _dialogue.scene.is_empty():
		match phase:
			Phase.CEREAL:
				_start_travel(Phase.TO_DRINKS, $Routes/ToDrinks, 2.15, 1)
			Phase.DRINKS:
				_start_travel(Phase.TO_PRODUCE, $Routes/ToProduce, 1.88, 2)
				_nina_crosses_store()
				_dialogue.play("between")
			Phase.PRODUCE:
				_start_travel(Phase.EXIT, $Routes/ToExit, 1.97)
				_dialogue.play("exit")


func _outro(delta: float) -> void:
	var distance := _dex.position.distance_to(_player.position)
	var in_frame := _dex_visible()
	framing_changed.emit(in_frame and _framing.steady())
	if not _scene_started:
		_dex.look_at_node(_player.camera)
		_dex.face(_player.position, minf(1.0, delta * 4.2))
		direction_changed.emit(
			"Get the outro.", "Follow Dex onto the plaza." if not in_frame else "", -1.0
		)
		if distance < 8.2 and _player.position.z > -119.75 and (in_frame or _age > 5.0):
			_scene_started = true
			_dialogue.play("outro")
			direction_changed.emit("", "", -1.0)
	elif _dialogue.scene.is_empty():
		_phase(Phase.FINISHED)
		succeeded.emit()


func _cue(cue: String) -> void:
	var subject: BaysideCastActor
	match cue:
		"straighten_shirt":
			_dex.gesture("shirt", 1.15)
		"plaza_notice":
			_shoppers.presenter_reactions(_dex.head(), _player.camera.global_position)
		"push_cart":
			_shove.begin(_dex, _cart)
		"cereal_turn":
			_start_reaction("marcos", ATTENTION.CONFUSED, Vector2(173.71, 141.92))
		"drinks_turn":
			_start_reaction("renee", ATTENTION.IRRITATED, Vector2(176.92, 145.45))
		"produce_turn":
			_start_reaction("owen", ATTENTION.CONFRONTING, Vector2(165.98, 139.47))
			_shoppers.story_state("lena", ATTENTION.CONFUSED)
			_shoppers.actor("lena").look_at_node(_cart.grip)
		"cereal_face", "drinks_face", "produce_face":
			subject = _shoppers.actor(OWNERS[_encounter])
			subject.look_at_node(_dex)
			_dex.look_at_node(subject)
			_dex.face(subject.position, 0.68)
		"retrieve_cereal":
			_shoppers.retrieve("marcos", _path([Vector2(172.83, 146.65), Vector2(172.86, 147.14)]))
		"renee_reaches":
			_shoppers.actor("renee").look_at_node(_cart.grip)
		"renee_objects":
			_shoppers.story_state("renee", ATTENTION.OBJECTING)
		"renee_leaves":
			_shoppers.retrieve("renee", _path([Vector2(177.62, 138.63)]))
			_report = 1
		"owen_closes":
			_shoppers.actor("owen").route(_path([Vector2(165.01, 139.02)]), 1.75)
		"dex_backs_up":
			_dex.route(_path([Vector2(166.38, 139.64)]), 1.25)
		"nina_joins":
			_reframe_until = _age + 3.8
			_shoppers.story_state("nina", ATTENTION.CONFRONTING)
			_shoppers.actor("nina").route(_path([Vector2(166.45, 141.43)]), 1.27)
		"clerk_enters":
			_staff_route("clerk", [Vector2(167.45, 135.35), Vector2(167.63, 139.1)])
		"manager_enters":
			_staff_route(
				"manager", [Vector2(169.45, 132.3), Vector2(168.62, 136.1), Vector2(168.27, 138.68)]
			)
		"retrieve_produce":
			_shoppers.retrieve("owen", _path([Vector2(165.41, 143.4), Vector2(165.42, 144.1)]))
			_shoppers.resume("lena")
			_shoppers.resume("nina")
			_shoppers.resume("clerk")
		"james_approaches":
			_james.show()
			_james.collision_layer = NpcWalker.ACTOR_LAYER
			_james.route(_path([Vector2(186.62, 117.21)]), 1.52)
			_james.look_at_node(_dex)


func _sound_cart_push() -> void:
	var event: String = ENCOUNTERS[_encounter]
	_shoppers.disturb(event, _cart.center(), 8.5, _cart.get_rid())
	if event == "beverages":
		_dialogue.flags["nina_saw_cart"] = _shoppers.witnessed("nina", event)
	_dialogue.flags["cart_contact"] = true


func _start_reaction(id: String, state: int, sidestep: Vector2) -> void:
	_shoppers.story_state(id, state)
	var owner := _shoppers.actor(id)
	owner.look_at_node(_cart.grip)
	owner.face(_cart.center(), 0.63)
	owner.mood("confused" if state == ATTENTION.CONFUSED else "irritated")
	_dex.route(_path([sidestep]), 1.87)


func _after_line(line: Dictionary, performer: BaysideCastActor) -> void:
	if phase == Phase.PRODUCE and line["tone"] == "raised":
		_shoppers.disturb("voices_in_produce", performer.head(), 8.0)


func _direct_look(performer: BaysideCastActor, target: String) -> void:
	match target:
		"aisle":
			var clear_spot := (
				Vector2(176.78, 144.85) if phase == Phase.DRINKS else Vector2(167.67, 138.46)
			)
			performer.look_at_point(
				BaysideShoppers.at(clear_spot.x, clear_spot.y) + Vector3.UP * 0.65
			)
		"report":
			performer.look_at_node(_shoppers.actor("renee"))
		_:
			super._direct_look(performer, target)


func _responds_to_speaker(partner: BaysideCastActor) -> bool:
	return partner != _james and super._responds_to_speaker(partner)


func _actor(id: String) -> BaysideCastActor:
	return _james if id == "james" else super._actor(id)


func _update_report() -> void:
	var renee := _shoppers.people["renee"]
	var clerk := _shoppers.actor("clerk")
	if _report == 1 and not renee.collecting:
		_report = 2
		_shoppers.story_state("renee", ATTENTION.REPORTING)
		renee.actor.route(_path([Vector2(177.44, 136.1), Vector2(175.66, 136.49)]), 1.42)
		renee.actor.look_at_node(clerk)
	elif _report == 2 and not renee.actor.walking():
		_report = 3
		_shoppers.story_state("clerk", ATTENTION.OBSERVING)
		clerk.face(renee.actor.position)
		clerk.look_at_node(renee.actor)
		renee.actor.face(clerk.position)
		renee.actor.gesture("point", 2.15)
		renee.actor.mood("irritated")
		renee.actor.look_at_point(BaysideShoppers.at(177.45, 139.65) + Vector3.UP)
	if _report == 3 and phase == Phase.TO_PRODUCE and fposmod(_age, 3.15) < 0.038:
		renee.actor.gesture("open", 1.92)
		clerk.gesture("nod", 1.21)


func _nina_crosses_store() -> void:
	_shoppers.story_state("nina", ATTENTION.REPORTING)
	_shoppers.actor("nina").route(
		_path([Vector2(177.02, 135.23), Vector2(166.95, 135.23), Vector2(166.91, 142.04)]), 1.64
	)


func _staff_route(id: String, points: Array[Vector2]) -> void:
	var staff := _shoppers.actor(id)
	_shoppers.story_state(id, ATTENTION.CONFRONTING)
	staff.look_at_node(_dex)
	var marks := _path(points)
	if id == "clerk":
		_report = 4
		if _shoppers.people["renee"].awareness.state == ATTENTION.REPORTING:
			_shoppers.resume("renee")
		marks.insert(0, BaysideShoppers.at(173.45, 135.52))
	staff.route(marks, 1.96)


func _update_arrivals() -> void:
	for id in ["clerk", "manager"]:
		var staff := _shoppers.people[id]
		var arrived := staff.awareness.state == ATTENTION.CONFRONTING and not staff.actor.walking()
		_dialogue.flags[id + "_arrived"] = arrived
	_dialogue.flags["james_arrived"] = _james.visible and not _james.walking()


func _walk_escort() -> void:
	if _escort or _dex.waypoint() < 2:
		return
	_escort = true
	var manager := _shoppers.actor("manager")
	manager.look_at_node(_dex)
	manager.route(
		_path(
			[
				Vector2(168.30, 134.0),
				Vector2(170.86, 129.2),
				Vector2(173.0, 126.4),
				Vector2(173.0, 120.05),
				Vector2(173.0, 117.9)
			]
		),
		1.77
	)


func _phase(next: Phase) -> void:
	phase = next
	_age = 0.0
	_staging = 0.0
	_scene_started = false
