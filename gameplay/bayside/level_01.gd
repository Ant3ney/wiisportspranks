class_name BaysideLevel
extends BaysideTake

enum Phase {
	OPENING,
	INTRO,
	ENTRY,
	CEREAL,
	TO_DRINKS,
	DRINKS,
	TO_PRODUCE,
	PRODUCE,
	EXIT,
	OUTRO,
	FINISHED,
	CARTS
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
const ENCOUNTERS := ["cereal", "beverages", "produce"]
const OWNERS := ["marcos", "renee", "owen"]
const SUPPORT := [["marcos"], ["renee"], ["owen", "lena", "nina", "clerk", "manager"]]
const LOCATIONS := {
	Phase.ENTRY: "Cereal aisle",
	Phase.TO_DRINKS: "Beverages aisle",
	Phase.TO_PRODUCE: "Produce department",
	Phase.EXIT: "Store exit",
}

var phase := Phase.OPENING

var _james: BaysideCastActor
var _age := 0.0
var _entry_pause := 0.0
var _entry_comment := false
var _entry_inspected := false
var _scene_started := false
var _encounter := 0
var _report := 0
var _escort := false


func _ready() -> void:
	_dex = BaysideCastActor.place(self, "DexDaring", DEX, $DexMark.position)
	_james = BaysideCastActor.place(self, "JamesPark", JAMES, $JamesMark.position)
	_dex.face(player_spawn.position)
	_james.face($DexMark.position)
	_james.hide()
	_james.collision_layer = 0
	_prepare_take("first_day", NAMES, AUDIO_FOLDER)
	_james.footstep.connect(_audio.step)


func _advance_story(delta: float) -> void:
	_age += delta
	_james.advance_walk(delta)
	if phase == Phase.CARTS:
		_cart_pranks.advance(delta)
		if _cart_pranks.stage == BaysideCartEncounters.Stage.DONE:
			_phase(Phase.OUTRO)
		return
	_update_report()
	if _shove.advance(delta):
		_on_cart_contact()
	_update_arrivals()
	_dialogue.advance(delta)

	match phase:
		Phase.OPENING:
			if _intro_ready(delta, _age, "call_one"):
				_phase(Phase.INTRO)
				_dialogue.play("intro")
		Phase.INTRO:
			if _dialogue.scene.is_empty():
				_start_travel(Phase.ENTRY, $Routes/ToCereal, 2.0, -1 if _cart_pranks else 0)
		Phase.ENTRY, Phase.TO_DRINKS, Phase.TO_PRODUCE, Phase.EXIT:
			_follow(delta)
		Phase.CEREAL, Phase.DRINKS, Phase.PRODUCE:
			_encounter_update(delta)
		Phase.OUTRO:
			_outro()


func _start_travel(next: Phase, marks: Node3D, pace: float, encounter := -1) -> void:
	_phase(next)
	var path := _marks(marks)
	_dex.mood("plain")
	if encounter >= 0:
		var cart := _shoppers.encounters[encounter].cart
		path.append(cart.behind(0.58))
	_dex.route(path, pace)


func _follow(delta: float) -> void:
	if phase == Phase.ENTRY:
		_entry_beat(delta)
	elif phase == Phase.EXIT:
		_walk_escort()
		if _escort and _dex.walking():
			_record_highlight("produce", Highlight.PRANK, [_dex, _actor("manager")], delta)
	if not _dex.walking() and _dialogue.scene.is_empty():
		match phase:
			Phase.ENTRY:
				if _cart_pranks:
					_phase(Phase.CARTS)
					_cart_pranks.start(_marks($Routes/ToExit).slice(2))
				else:
					_stage_encounter(0, Phase.CEREAL)
			Phase.TO_DRINKS:
				_stage_encounter(1, Phase.DRINKS)
			Phase.TO_PRODUCE:
				_stage_encounter(2, Phase.PRODUCE)
			Phase.EXIT:
				_phase(Phase.OUTRO)
		return

	if _entry_pause > 0.0:
		_dex.stand()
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
	if not _scene_started:
		if _age >= 0.30:
			_scene_started = true
			_dialogue.flags["cart_contact"] = false
			_dialogue.play(ENCOUNTERS[_encounter])
		return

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
	else:
		_record_prank(ENCOUNTERS[_encounter], SUPPORT[_encounter], delta)


func _outro() -> void:
	if not _scene_started:
		_scene_started = true
		_dex.look_at_node(_player.camera)
		_dialogue.play("outro")
	elif _dialogue.scene.is_empty():
		_roll = false
		_phase(Phase.FINISHED)
		succeeded.emit()


func _cue(cue: String) -> void:
	if phase == Phase.CARTS:
		_cart_pranks.on_cue(cue)
		return
	match cue:
		"straighten_shirt":
			_dex.gesture("shirt", 1.15)
		"plaza_notice":
			_shoppers.presenter_reactions(_dex.head(), _player.camera.global_position)
		"push_cart":
			_shove.begin(_dex, _cart)
		"retrieve_cereal":
			_shoppers.retrieve("marcos", _path([Vector2(172.83, 146.65), Vector2(172.86, 147.14)]))
		"renee_reaches":
			_shoppers.actor("renee").look_at_node(_cart.grip)
		"renee_notices_camera":
			_shoppers.actor("renee").attend_to(_player.camera, 0.45, 0.12)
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


func _on_cart_contact() -> void:
	var event: String = ENCOUNTERS[_encounter]
	_escalation.authored_prank(OWNERS[_encounter], _cart.center())
	_shoppers.disturb(event, _cart.center(), 8.5, _cart.get_rid())
	if event == "beverages":
		_dialogue.flags["nina_saw_cart"] = _shoppers.witnessed("nina", event)
	_dialogue.mark("cart_contact")
	match event:
		"cereal":
			_start_reaction("marcos", ATTENTION.CONFUSED, Vector2(173.71, 141.92))
		"beverages":
			_start_reaction("renee", ATTENTION.IRRITATED, Vector2(176.92, 145.45))
		"produce":
			_start_reaction("owen", ATTENTION.CONFRONTING, Vector2(165.98, 139.47))
			_shoppers.story_state("lena", ATTENTION.OBSERVING)
			_shoppers.actor("lena").attend_to(_cart.grip, 0.26, 0.12)


func _start_reaction(id: String, state: int, sidestep: Vector2) -> void:
	_shoppers.story_state(id, state)
	var owner := _shoppers.actor(id)
	owner.attend_to(_cart.grip, 0.48, 0.03)
	owner.mood("alert" if state == ATTENTION.CONFUSED else "irritated")
	_dex.route(_path([sidestep]), 1.87)


func _after_line(line: Dictionary, performer: BaysideCastActor) -> void:
	if phase in [Phase.PRODUCE, Phase.CARTS] and line["tone"] == "raised":
		_shoppers.disturb(String(line["id"]), performer.head(), 8.0, performer.get_rid())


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


func _story_ending() -> bool:
	return phase in [Phase.OUTRO, Phase.FINISHED]


func _story_security_present() -> bool:
	return phase in [Phase.EXIT, Phase.OUTRO, Phase.FINISHED] or super._story_security_present()


func _story_phase() -> String:
	if phase == Phase.CARTS:
		return _cart_pranks.debug_status()
	return Phase.keys()[phase]


func _escorted_outro_guest() -> BaysideCastActor:
	_james.show()
	_james.collision_layer = NpcWalker.ACTOR_LAYER
	_james.route(_path([Vector2(185.76, 117.55)]), 1.64)
	_james.look_at_node(_dex)
	return _james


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
	_scene_started = false
	direction_changed.emit(LOCATIONS.get(next, ""), "", -1.0)
