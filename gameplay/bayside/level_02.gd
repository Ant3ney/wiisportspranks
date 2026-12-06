class_name BaysideSecondTake
extends BaysideTake

enum Phase {
	FIND_DEX,
	INTRO,
	ENTRY,
	CEREAL,
	TO_PANTRY,
	FRIENDSHIP,
	TO_PRODUCE,
	PRODUCE,
	SECURITY,
	MANAGER,
	EXIT,
	OUTRO,
	FINISHED
}
enum ReturnCart { NONE, APPROACH, GRIP, PULL }

const AUDIO_FOLDER := "res://assets/audio/bayside/on_your_side"
const ATTENTION := FilmingAwareness.State
const NAMES := {
	"dex": "Dex",
	"ricky": "Ricky",
	"cal": "Cal",
	"tariq": "Tariq",
	"mara": "Mara",
	"leila": "Leila",
	"clerk": "Employee",
	"guard": "Security",
	"manager": "Manager"
}
const CHAPTERS := ["cereal", "friendship", "produce"]
const OWNERS := ["cal", "ricky", "mara"]
const SUPPORT := [
	["cal", "ricky"], ["ricky", "tariq"], ["ricky", "mara", "leila", "guard", "manager", "tariq"]
]
const USEFUL_CLIP := 2.0
const PAN_GRACE := 0.82

var phase := Phase.FIND_DEX
var footage := PackedFloat32Array([0.0, 0.0, 0.0])
var exit_footage := 0.0

var _ricky: BaysideCastActor
var _guard: BaysideCastActor
var _manager: BaysideCastActor
var _radio: AudioStreamPlayer3D
var _store: BaysideReturningShoppers
var _arrivals: Dictionary[String, BaysideCastActor] = {}
var _age := 0.0
var _called := false
var _staging := 0.0
var _chapter := 0
var _scene_started := false
var _cart_home := Vector3.ZERO
var _return := ReturnCart.NONE
var _grip_age := 0.0
var _cart_stalled := 0.0
var _pan_grace := 0.0
var _hint_until := 0.0
var _escort := false


func _ready() -> void:
	_dex = BaysideCastActor.place(self, "DexDaring", DEX, $DexMark.position)
	_dex.face(player_spawn.position)
	_store = _shoppers as BaysideReturningShoppers
	_ricky = _actor("ricky")
	_guard = _actor("guard")
	_manager = _actor("manager")
	_prepare_take("on_your_side", NAMES, AUDIO_FOLDER)
	_radio = AudioStreamPlayer3D.new()
	_radio.stream = _dialogue.stream_for("radio_cue")
	_radio.max_distance = 13.0
	_radio.volume_db = -15.0
	_radio.unit_size = 3.0
	_radio.position.y = 1.20
	_actor("clerk").add_child(_radio)
	_radio.tree_exiting.connect(_radio.stop)


func prepare_player(player: Cameraman) -> void:
	super.prepare_player(player)
	_player.camera.fov = 58.0


func take_summary() -> String:
	var captured := 0
	for seconds in footage:
		if seconds >= USEFUL_CLIP:
			captured += 1
	var walkout_seconds := floori(exit_footage)
	var unit := "second" if walkout_seconds == 1 else "seconds"
	return (
		"%d of 3 encounters captured\n%d %s on Dex during the walkout"
		% [captured, walkout_seconds, unit]
	)


func _physics_process(delta: float) -> void:
	if not _roll or phase == Phase.FINISHED:
		return
	_age += delta
	if not _advance_store(delta):
		return
	_update_arrivals()
	_restore_cart(delta)
	if _shove.advance(delta):
		_on_cart_contact()
	_dialogue.advance(delta)

	match phase:
		Phase.FIND_DEX:
			_find_dex(delta)
		Phase.INTRO:
			framing_changed.emit(_dex_visible() and _framing.steady())
			if _dialogue.scene.is_empty():
				_begin_walk(Phase.ENTRY, $Routes/ToCereal, 2.04, 0)
		Phase.ENTRY, Phase.TO_PANTRY, Phase.TO_PRODUCE, Phase.EXIT:
			_follow_dex(delta)
		Phase.CEREAL, Phase.FRIENDSHIP, Phase.PRODUCE:
			_play_prank(delta)
		Phase.SECURITY, Phase.MANAGER:
			_investigation(delta)
		Phase.OUTRO:
			_outro(delta)


func _find_dex(delta: float) -> void:
	if _hold_opening_shot(delta, 0.62) and _dialogue.scene.is_empty() and _called:
		_switch(Phase.INTRO)
		_dialogue.play("intro")
		_hide_guidance()
	elif not _called and _age >= 0.20:
		_called = true
		_dialogue.play("find")


func _begin_walk(next: Phase, marks: Node3D, pace: float, encounter := -1) -> void:
	_switch(next)
	var path := _marks(marks)
	if encounter >= 0:
		path.append(_shoppers.encounters[encounter].cart.behind(0.58))
	_dex.route(path, pace)


func _follow_dex(delta: float) -> void:
	var waiting := _waiting_for_camera(10.4 if phase == Phase.EXIT else FOLLOW_RANGE)
	var dex_usable := _update_focus(delta)
	var objective := ""
	match phase:
		Phase.ENTRY:
			objective = "Follow Dex inside."
			waiting = waiting or _age < 2.35
		Phase.TO_PANTRY:
			objective = "Follow Dex to pantry."
		Phase.TO_PRODUCE:
			objective = "Follow Dex to produce."
		Phase.EXIT:
			objective = "Keep Dex in frame through the checkout lanes."
			_walkout_blocking()
			if dex_usable and _dex.walking() and not waiting:
				exit_footage += delta
	var detail := _look_hint(_dex) if waiting and _age > 2.4 else ""
	direction_changed.emit(objective, detail, -1.0)
	if waiting:
		_dex.stand()
		if _age > 2.4 and _dialogue.scene.is_empty():
			_dex.look_at_node(_player.camera)
		return
	if _dex.walking():
		if _dialogue.scene.is_empty() and fposmod(_age, 6.2) < 0.90:
			_dex.look_at_node(_player.camera)
		elif _dialogue.scene.is_empty() and not _dex.gesture_active():
			_dex.gaze_active = false
		_dex.advance_walk(delta)
		return
	if not _dialogue.scene.is_empty():
		return
	match phase:
		Phase.ENTRY:
			_stage_prank(0, Phase.CEREAL)
		Phase.TO_PANTRY:
			_stage_prank(1, Phase.FRIENDSHIP)
		Phase.TO_PRODUCE:
			_stage_prank(2, Phase.PRODUCE)
		Phase.EXIT:
			_switch(Phase.OUTRO)


func _stage_prank(index: int, next: Phase) -> void:
	_switch(next)
	_chapter = index
	_cart = _shoppers.encounters[index].cart
	_cart_home = _cart.position
	_dex.face(_cart.center())
	_dex.look_at_node(_cart.grip)
	_dex.mood("plain")
	_dialogue.flags["cart_contact"] = false


func _play_prank(delta: float) -> void:
	_dex.advance_walk(delta)
	if not _scene_started:
		var distance := _player.position.distance_to(_dex.position)
		var ready := distance >= 0.95 and distance < 8.2 and _dex_visible()
		_staging = move_toward(_staging, 0.41 if ready else 0.0, delta)
		var supporting_ready := true
		match phase:
			Phase.CEREAL:
				supporting_ready = _dialogue.flags.get("ricky_browsing", false)
			Phase.FRIENDSHIP:
				supporting_ready = _dialogue.flags.get("ricky_at_cart", false)
		framing_changed.emit(ready)
		var detail := _look_hint(_dex)
		if distance < 0.95:
			detail = "Take a step back."
		elif distance < 8.2 and not _framing.unobstructed(_dex.head(), _dex.get_rid()):
			detail = "Step sideways for a clear view."
		direction_changed.emit("Get Dex in the shot.", "" if ready else detail, -1.0)
		if supporting_ready and _staging >= 0.32:
			_scene_started = true
			_dialogue.play(CHAPTERS[_chapter])
			_hide_guidance()
		return
	_score_encounter(delta)
	if not _dialogue.scene.is_empty():
		return
	match phase:
		Phase.CEREAL:
			_begin_walk(Phase.TO_PANTRY, $Routes/ToPantry, 2.05, 1)
		Phase.FRIENDSHIP:
			_begin_between()
		Phase.PRODUCE:
			_switch(Phase.SECURITY)
			_dialogue.play("security")


func _investigation(delta: float) -> void:
	_dex.advance_walk(delta)
	_score_encounter(delta)
	if not _dialogue.scene.is_empty():
		return
	if phase == Phase.SECURITY:
		_switch(Phase.MANAGER)
		_dialogue.play("manager")
	else:
		_begin_walk(Phase.EXIT, $Routes/ToPlaza, 2.22)
		_dialogue.play("exit")


func _update_focus(delta: float) -> bool:
	var good := _dex_visible() and _framing.steady()
	_pan_grace = PAN_GRACE if good else maxf(0.0, _pan_grace - delta)
	framing_changed.emit(good or _pan_grace > 0.0)
	return good


func _score_encounter(delta: float) -> void:
	if _update_focus(delta):
		footage[_chapter] += delta * (1.0 if _support_in_frame() else 0.62)
	if _hint_until > 0.0 and _age >= _hint_until:
		_hint_until = 0.0
		_hide_guidance()


func _support_in_frame() -> bool:
	for id: String in SUPPORT[_chapter]:
		var person := _actor(id)
		if person.position.distance_squared_to(_dex.position) < 25.0 and _actor_visible(person):
			return true
	return _framing.object(_cart.center(), _cart.get_rid())


func _outro(delta: float) -> void:
	_update_focus(delta)
	if not _scene_started:
		_dex.look_at_node(_player.camera)
		_dex.face(_player.position, minf(1.0, delta * 4.2))
		var nearby := (
			_player.position.z > -119.7 and _player.position.distance_to(_dex.position) < 8.0
		)
		if nearby:
			direction_changed.emit(
				"Film Dex's outro.", _look_hint(_dex) if not _dex_visible() else "", -1.0
			)
		else:
			direction_changed.emit("Stay with Dex on the plaza.", "", -1.0)
		if nearby and (_dex_visible() or _age > 4.5):
			_scene_started = true
			_dialogue.play("outro")
			_hide_guidance()
	elif _dialogue.scene.is_empty():
		_switch(Phase.FINISHED)
		succeeded.emit()


func _cue(id: String) -> void:
	match id:
		"introduce_ricky":
			_arrive("ricky_introduced", _ricky, [Vector2(179.95, 118.00)], 1.75)
		"ricky_enters":
			_ricky.character_face(&"")
			_arrive(
				"ricky_browsing",
				_ricky,
				[
					Vector2(168.65, 117.6),
					Vector2(167, 119.09),
					Vector2(167, 125.7),
					Vector2(167, 135.65),
					Vector2(174.52, 135.66),
					Vector2(174.52, 140.10)
				],
				2.30
			)
		"push":
			_shove.begin(_dex, _cart)
		"shove_cereal":
			_react_to_cart("cal", Vector2(173.90, 143.64))
		"ricky_cereal_turn":
			_ricky.route(_path([Vector2(173.91, 141.69)]), 1.48)
			_ricky.look_at_node(_actor("cal"))
		"cal_appreciates":
			_opinion("cal", "helped_cal", _ricky, "ricky", 2)
		"cal_uncomfortable":
			_opinion("cal", "lectured_cal", _ricky, "ricky", -3)
			_shoppers.story_state("cal", ATTENTION.CONFUSED)
			_actor("cal").route(_path([Vector2(172.3, 143.46)]), 1.05)
		"start_pantry_walk":
			_begin_walk(Phase.TO_PANTRY, $Routes/ToPantry, 2.08, 1)
		"cal_collects":
			_store.retrieve("cal", _path([Vector2(173.10, 146.15), Vector2(173.15, 147.12)]))
		"ricky_gets_cart":
			_arrive(
				"ricky_at_cart",
				_ricky,
				[
					Vector2(173.28, 148.5),
					Vector2(173.57, 149.76),
					Vector2(182.87, 149.76),
					Vector2(182.85, 145.10)
				],
				2.40
			)
		"shove_pantry":
			_react_to_cart("ricky", Vector2(181.57, 143.89))
		"tariq_agrees":
			_opinion("tariq", "first_agreement", _ricky, "ricky", 2)
		"ricky_claims_friend":
			_ricky.route(_path([Vector2(182.54, 144.39)]), 1.22)
		"dex_stops_walking":
			_dex.route(_path([Vector2(181.56, 143.08)]), 1.08)
		"tariq_steps_back":
			_actor("tariq").route(_path([Vector2(183.25, 143.56)]), 0.95)
		"tariq_rebuked":
			_opinion("tariq", "yelled_at_tariq", _ricky, "ricky", -4)
			_shoppers.story_state("tariq", ATTENTION.IRRITATED)
		"clerk_hears":
			_shoppers.disturb("raised_voices", _ricky.head(), 12.0)
			_dialogue.flags["clerk_noticed"] = _store.people["clerk"].awareness.heard.has(
				"raised_voices"
			)
		"tariq_leaves":
			_shoppers.retrieve(
				"tariq",
				_path([Vector2(183.12, 136.8), Vector2(182.97, 135.62), Vector2(173.45, 135.30)])
			)
		"ricky_corner":
			var customer := _actor("aisle_customer")
			customer.look_at_node(_ricky)
			customer.gesture("shake", 1.6)
		"call_security":
			_call_security()
		"ricky_heads_to_produce":
			_ricky.route(_path([Vector2(168.66, 135.20), Vector2(168.65, 143.21)]), 1.97)
		"shove_produce":
			_react_to_cart("mara", Vector2(166.66, 141.71))
		"ricky_produce_enters":
			_arrive("ricky_at_produce", _ricky, [Vector2(167.82, 142.52)], 1.61)
		"return_cart":
			_return = ReturnCart.APPROACH
			_dialogue.flags["cart_restored"] = false
			_dialogue.flags["cart_return_done"] = false
		"mara_satisfied":
			_opinion("mara", "dex_helped_cart", _dex, "dex", 3)
			_shoppers.story_state("mara", ATTENTION.OBSERVING)
		"produce_rolls_away":
			_store.pass_cart(
				"mara", "leila", _path([Vector2(165.92, 144.94), Vector2(163.52, 146.84)])
			)
		"mara_rejects_ricky":
			_opinion("mara", "yelled_at_mara", _ricky, "ricky", -3)
			_actor("mara").route(_path([Vector2(164.25, 140.86)]), 1.10)
			_arrive(
				"guard_arrived", _guard, [Vector2(168.87, 136.52), Vector2(168.08, 140.69)], 1.85
			)
		"guard_questions_dex":
			_opinion("guard", "filming_in_store", _dex, "dex", -1)
		"guard_cutoff_one", "guard_cutoff_two", "guard_cutoff_three", "guard_patience":
			_opinion("guard", id, _ricky, "ricky", -1 if id == "guard_cutoff_one" else -2)
			if id == "guard_patience":
				_dex.look_at_node(_player.camera)
				_dex.mood("amused")
				_dex.gesture("smirk", 2.0)
		"dex_off_to_side":
			_dex.route(_path([Vector2(166.48, 139.71)]), 1.12)
			_dex.look_at_node(_guard)
		"ricky_steps_forward":
			_ricky.route(_path([Vector2(167.53, 141.48)]), 1.36)
		"hold_ricky_back":
			_ricky.route(_path([Vector2(168.12, 142.22)]), 1.10)
		"camera_question":
			_hint_until = _age + 4.7
			direction_changed.emit("Keep Dex in the shot as others speak.", "", -1.0)
			_dex.look_at_node(_player.camera)
			_dex.gesture("smirk", 2.7)
		"tariq_hears":
			_recall_tariq()
		"tariq_confirms":
			_opinion("guard", "heard_tariq_statement", _actor("tariq"), "ricky", -1)
		"guard_orders_out":
			_guard.mood("firm")
			_guard.face(_ricky.position, 0.85)
		"manager_called":
			_arrive(
				"manager_arrived",
				_manager,
				[Vector2(173.18, 133.75), Vector2(169.21, 136.27), Vector2(167.75, 139.86)],
				1.86
			)
		"guard_between":
			_guard.route(_path([Vector2(167.45, 141.17)]), 1.67)
		"guard_back_inside":
			_arrive("guard_inside", _guard, [Vector2(173.0, 120.95), Vector2(173.0, 123.35)], 1.65)


func _on_cart_contact() -> void:
	var owner_id: String = OWNERS[_chapter]
	var notice: String = CHAPTERS[_chapter] + "_cart"
	_shoppers.disturb(notice, _cart.center(), 8.8, _cart.get_rid())
	var memory := _store.people[owner_id].awareness
	memory.register(notice, true, true)
	memory.remember(notice, "dex", -2)
	_dialogue.flags["cart_contact"] = true
	if _chapter == 1:
		_dialogue.flags["tariq_saw_cart"] = _store.witnessed("tariq", notice)


func _react_to_cart(id: String, side_step: Vector2) -> void:
	_shoppers.story_state(id, ATTENTION.CONFRONTING)
	var owner := _actor(id)
	owner.look_at_node(_cart.grip)
	owner.face(_cart.center(), 0.69)
	owner.mood("irritated")
	_dex.route(_path([side_step]), 1.72)


func _begin_between() -> void:
	_store.basket_to_hand()
	_ricky.release()
	_begin_walk(Phase.TO_PRODUCE, $Routes/ToProduce, 1.94, 2)
	_arrive("ricky_at_corner", _ricky, [Vector2(182.58, 135.22), Vector2(178.13, 135.11)], 2.37)
	_dialogue.play("between")


func _call_security() -> void:
	_shoppers.story_state("clerk", ATTENTION.REPORTING)
	_actor("clerk").set_prop("radio", Color("#364654"))
	_radio.play()
	_guard.look_at_node(_actor("clerk"))
	_guard.route(_path([Vector2(169.55, 134.8)]), 1.52)


func _recall_tariq() -> void:
	_shoppers.disturb("ricky_at_produce", _ricky.head(), 15.0)
	var memory := _store.people["tariq"].awareness
	var recognized := memory.heard.has("ricky_at_produce") and memory.attitude("ricky") <= -2
	_dialogue.flags["tariq_remembers"] = recognized
	if recognized:
		_arrive(
			"tariq_returned",
			_actor("tariq"),
			[Vector2(169.1, 135.57), Vector2(166.7, 136.36), Vector2(165.24, 138.99)],
			1.44
		)


func _restore_cart(delta: float) -> void:
	match _return:
		ReturnCart.APPROACH:
			if _cart.rolling():
				return
			_dex.route(PackedVector3Array([_cart.behind(0.29)]), 1.28)
			_dex.look_at_node(_cart.grip)
			_dex.reach_for(_cart.grip)
			_grip_age = 0.0
			_return = ReturnCart.GRIP
		ReturnCart.GRIP:
			_grip_age += delta
			if _dex.walking():
				if _grip_age >= 6.0:
					_finish_return()
				return
			_dex.face(_cart.center())
			if _cart.hands_on_handle(_dex.pose.palms):
				_cart_stalled = 0.0
				_return = ReturnCart.PULL
			elif _grip_age >= 6.0:
				_finish_return()
		ReturnCart.PULL:
			var travel := _cart.roll_toward(_cart_home, _dex, delta)
			_dex.pull_step(travel)
			_cart_stalled = 0.0 if travel.length_squared() > 0.000005 else _cart_stalled + delta
			if _cart.position.distance_to(_cart_home) < 0.075 or _cart_stalled > 1.05:
				_finish_return()


func _finish_return() -> void:
	_dex.release()
	_dex.stand()
	_return = ReturnCart.NONE
	_dialogue.flags["cart_restored"] = _cart.position.distance_to(_cart_home) < 0.15
	_dialogue.flags["cart_return_done"] = true
	_dex.route(_path([Vector2(166.67, 140.78)]), 1.05)


func _arrive(flag: String, cast: BaysideCastActor, points: Array[Vector2], pace: float) -> void:
	_dialogue.flags[flag] = false
	_arrivals[flag] = cast
	cast.route(_path(points), pace)


func _update_arrivals() -> void:
	for flag in _arrivals.keys():
		var cast: BaysideCastActor = _arrivals[flag]
		if cast.walking():
			continue
		_arrivals.erase(flag)
		_dialogue.flags[flag] = true
		match flag:
			"ricky_browsing":
				var shelf := BaysideShoppers.at(174.90, 140.02) + Vector3.UP * 1.12
				_ricky.face(shelf)
				_ricky.look_at_point(shelf)
				_ricky.gesture("browse", 3.8)
			"ricky_at_cart":
				_ricky.face(_store.people["ricky"].cart.center())
				_ricky.reach_for(_store.people["ricky"].cart.grip, false)
				_store.basket_to_cart()
			"guard_inside":
				_ricky.character_face(&"")
				_ricky.mood("friendly")
				_arrive(
					"ricky_rejoined",
					_ricky,
					[Vector2(177.3, 116.66), Vector2(182.58, 117.06)],
					2.24
				)
	if phase == Phase.EXIT and _escort:
		_dialogue.flags["escort_at_door"] = (
			_dialogue.flags.get("ricky_outside", false)
			and _dialogue.flags.get("guard_outside", false)
		)


func _walkout_blocking() -> void:
	if _escort or _dex.waypoint() < 1:
		return
	_escort = true
	_dialogue.flags["escort_started"] = true
	_arrive(
		"ricky_outside",
		_ricky,
		[
			Vector2(167.95, 135.92),
			Vector2(173.32, 134.07),
			Vector2(177.23, 132.72),
			Vector2(176.69, 129.00),
			Vector2(173.09, 126.6),
			Vector2(173.0, 121.2),
			Vector2(173.31, 118.42)
		],
		1.93
	)
	_arrive(
		"guard_outside",
		_guard,
		[
			Vector2(169.20, 136.12),
			Vector2(174.0, 134.42),
			Vector2(177.62, 133.0),
			Vector2(176.88, 129.02),
			Vector2(172.75, 126.55),
			Vector2(173.0, 121.3),
			Vector2(172.65, 118.58)
		],
		1.78
	)


func _opinion(
	id: String, event: String, speaker: BaysideCastActor, about: String, change: int
) -> void:
	_store.remember_exchange(id, event, speaker, about, change)


func _after_line(line: Dictionary, performer: BaysideCastActor) -> void:
	if performer == _ricky:
		_ricky.character_face(StringName(line.get("face", "")))
	if line["tone"] == "raised":
		_shoppers.disturb("raised_" + String(line["id"]), performer.head(), 8.0)
	if performer == _guard and _store.people["guard"].awareness.attitude("ricky") <= -3:
		if performer.aim_node == _ricky and line["tone"] != "deadpan":
			performer.mood("firm")


func _direct_look(performer: BaysideCastActor, target: String) -> void:
	match target:
		"produce":
			performer.look_at_point(BaysideShoppers.at(166.5, 138.0) + Vector3.UP * 1.2)
		"basket":
			performer.look_at_node(_ricky.basket)
		_:
			super._direct_look(performer, target)


func _hide_guidance() -> void:
	direction_changed.emit("", "", -1.0)


func _switch(next: Phase) -> void:
	phase = next
	_age = 0.0
	_staging = 0.0
	_scene_started = false
	_hint_until = 0.0
