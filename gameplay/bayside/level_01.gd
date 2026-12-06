class_name BaysideLevel
extends ScenarioWorld

enum Phase {
	FIND_DEX, INTRO, ENTRY, CEREAL, TO_DRINKS, DRINKS, TO_PRODUCE, PRODUCE, EXIT, OUTRO, FINISHED
}

const DEX := preload("res://assets/bayside/dex_daring.glb")
const JAMES := preload("res://assets/bayside/james_park.glb")
const DIALOGUE := "res://data/bayside/first_day_dialogue.json"
const MOUTH_TRACKS := "res://data/bayside/first_day_mouth.json"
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
const SITE_LIMIT := Rect2(-32.0, -32.0, 304.0, 264.0)
const FOLLOW_RANGE := 11.6
const OPENING_HOLD := 0.74
const LEAVE_TIME := 7.0

var phase := Phase.FIND_DEX
var footage := PackedFloat32Array([0.0, 0.0, 0.0])

var _player: Cameraman
var _dex: BaysideCastActor
var _james: BaysideCastActor
var _audio: BaysideTakeAudio
var _framing: FilmingFrame
var _dialogue: FilmingConversation
var _viewport: Viewport
var _previous_msaa := Viewport.MSAA_DISABLED
var _roll := false
var _age := 0.0
var _away := 0.0
var _hold := 0.0
var _calls := 0
var _entry_pause := 0.0
var _entry_comment := false
var _entry_inspected := false
var _scene_started := false
var _encounter := 0
var _cart: BaysideShoppingCart
var _push_age := 0.0
var _contact_age := 0.0
var _staging := 0.0
var _report := 0
var _escort := false
var _reframe_until := 0.0

@onready var _site: BaysideSite = $Site
@onready var _shoppers: BaysideShoppers = $Shoppers
@onready var _traffic: BaysideTraffic = $Traffic


func _ready() -> void:
	_dex = BaysideCastActor.place(self, "DexDaring", DEX, $DexMark.position)
	_james = BaysideCastActor.place(self, "JamesPark", JAMES, $JamesMark.position)
	_dex.face(player_spawn.position)
	_james.face($DexMark.position)
	_james.hide()
	var scenes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUE))
	var mouth: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MOUTH_TRACKS))
	_dialogue = FilmingConversation.new(scenes, NAMES, AUDIO_FOLDER, mouth)
	_dialogue.line_started.connect(_play_line)
	_dialogue.cue_reached.connect(_cue)
	_dialogue.captions_changed.connect(captions_changed.emit)
	_audio = BaysideTakeAudio.new()
	_audio.name = "TakeAudio"
	add_child(_audio)
	for door in _site.store.doors:
		_audio.connect_door(door)
	for person in _shoppers.people.values():
		person.actor.footstep.connect(_audio.step)
	_dex.footstep.connect(_audio.step)
	_james.footstep.connect(_audio.step)


func prepare_player(player: Cameraman) -> void:
	super.prepare_player(player)
	_player = player
	_player.camera.fov = 55.0
	_player.camera.far = 4200.0
	_framing = FilmingFrame.new(_player.camera, _player.get_rid())
	_viewport = player.get_viewport()
	_previous_msaa = _viewport.msaa_3d
	if _previous_msaa == Viewport.MSAA_DISABLED:
		_viewport.msaa_3d = Viewport.MSAA_2X


func _exit_tree() -> void:
	if is_instance_valid(_viewport):
		_viewport.msaa_3d = _previous_msaa


func start_recording() -> void:
	_player.camera.make_current()
	_roll = true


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
	_framing.sample_motion(delta)
	var manager := _shoppers.actor("manager")
	_site.store.update_doors(delta, [_player.position, _dex.position, manager.position])
	_traffic.drive(delta, _player.position)
	_audio.advance(delta, _player, not _dialogue.scene.is_empty())
	_shoppers.advance(delta)
	_james.advance_walk(delta)
	if _outside_site(delta):
		return
	_update_report()
	_advance_push(delta)
	_update_arrivals()
	_dialogue.advance(delta)

	match phase:
		Phase.FIND_DEX:
			_opening(delta)
		Phase.INTRO:
			framing_changed.emit(_framing.steady() and _framing.person(_dex.head(), _dex.chest()))
			if _dialogue.scene.is_empty():
				_start_travel(Phase.ENTRY, $Routes/ToCereal, 2.0, 0)
		Phase.ENTRY, Phase.TO_DRINKS, Phase.TO_PRODUCE, Phase.EXIT:
			_follow(delta)
		Phase.CEREAL, Phase.DRINKS, Phase.PRODUCE:
			_encounter_update(delta)
		Phase.OUTRO:
			_outro(delta)


func _opening(delta: float) -> void:
	_dex.look_at_node(_player.camera)
	_dex.face(_player.position, minf(delta * 1.5, 1.0))
	var aligned := _framing.person(_dex.head(), _dex.chest(), true)
	var stable := aligned and _framing.steady()
	_hold = move_toward(_hold, OPENING_HOLD if stable else 0.0, delta * (1.0 if stable else 2.2))
	var detail := "Hold the shot." if aligned else _look_hint(_dex)
	direction_changed.emit("Point your camera at Dex.", detail, _hold / OPENING_HOLD)
	framing_changed.emit(stable)
	if _hold >= OPENING_HOLD and _dialogue.scene.is_empty():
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

	var distance := _dex.position.distance_to(_player.position)
	var waiting := distance > FOLLOW_RANGE and not _dex.near_remaining_route(_player.position, 5.6)
	var in_frame := _framing.person(_dex.head(), _dex.chest())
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
			if distance > 13.0:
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
	var dex_visible := _framing.person(_dex.head(), _dex.chest())
	var subject_visible := _framing.person(subject.head(), subject.chest())
	var cart_visible := _framing.object(_cart.center(), _cart.get_rid())
	var distance := _dex.global_position.distance_to(_player.global_position)
	if not _scene_started:
		var clear := _framing.unobstructed(_dex.head())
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
				subject_visible = subject_visible or _framing.person(actor.head(), actor.chest())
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
	var in_frame := _framing.person(_dex.head(), _dex.chest())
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
			_push_age = 0.001
			_contact_age = 0.0
			_dex.look_at_node(_cart.grip)
			_dex.face(_cart.center())
			_dex.reach_for(_cart.grip)
			_dex.route(PackedVector3Array([_cart.behind(0.29)]), 0.63)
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
			_james.route(_path([Vector2(186.62, 117.21)]), 1.52)
			_james.look_at_node(_dex)


func _advance_push(delta: float) -> void:
	if _push_age <= 0.0:
		return
	_push_age += delta
	if _contact_age > 0.0:
		_contact_age += delta
		if _contact_age >= 0.17:
			_dex.release()
			_push_age = 0.0
		return
	if _push_age < 0.30:
		return
	var left := _cart.grip.to_global(Vector3(-0.17, 0.04, 0.025))
	var right := _cart.grip.to_global(Vector3(0.17, 0.04, 0.025))
	var palms := _dex.pose.palms
	var contact := (
		minf(palms[0].distance_to(left), palms[0].distance_to(right)) < 0.131
		and minf(palms[1].distance_to(left), palms[1].distance_to(right)) < 0.131
	)
	if contact:
		_sound_cart_push()
		_contact_age = 0.001


func _sound_cart_push() -> void:
	_cart.shove()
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


func _play_line(line: Dictionary, stream: AudioStream, mouth: Array) -> void:
	var speaker: String = line["speaker"]
	var at := _actor(speaker)
	var target: String = line.get("look", "")
	var duration := stream.get_length() if stream else float(String(line["text"]).length()) * 0.071
	at.speak(stream, mouth, line["tone"], duration)
	if line.has("gesture"):
		at.gesture(line["gesture"], duration + 0.12)
	if not target.is_empty():
		_direct_look(at, target)
	if phase == Phase.PRODUCE and line["tone"] == "raised":
		_shoppers.disturb("voices_in_produce", at.head(), 8.0)


func _direct_look(at: BaysideCastActor, target: String) -> void:
	match target:
		"camera":
			at.look_at_node(_player.camera)
			if not at.walking():
				at.face(_player.position, 0.71)
		"entrance":
			at.look_at_point(BaysideShoppers.at(167.0, 120.0) + Vector3.UP * 2.05)
		"exit":
			at.look_at_point(BaysideShoppers.at(173.0, 120.0) + Vector3.UP * 1.6)
		"cart":
			at.look_at_node(_cart.grip)
		"aisle":
			var clear_spot := (
				Vector2(176.78, 144.85) if phase == Phase.DRINKS else Vector2(167.67, 138.46)
			)
			at.look_at_point(BaysideShoppers.at(clear_spot.x, clear_spot.y) + Vector3.UP * 0.65)
		"report":
			at.look_at_node(_shoppers.actor("renee"))
		_:
			var partner := _actor(target)
			at.look_at_node(partner)
			if not at.walking():
				at.face(partner.position, 0.69)
			if not partner.walking() and partner != _james and partner.aim_node != _player.camera:
				partner.look_at_node(at)


func _actor(id: String) -> BaysideCastActor:
	match id:
		"dex":
			return _dex
		"james":
			return _james
		_:
			return _shoppers.actor(id)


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


func _outside_site(delta: float) -> bool:
	if (
		SITE_LIMIT.has_point(Vector2(_player.position.x, -_player.position.z))
		and _player.position.y > -2.0
	):
		_away = 0.0
		return false
	_away += delta
	direction_changed.emit(
		"Return to the shopping center.", "Leaving ends the take.", 1.0 - _away / LEAVE_TIME
	)
	framing_changed.emit(false)
	if _away >= LEAVE_TIME:
		_phase(Phase.FINISHED)
		failed.emit()
	return true


func _look_hint(person: BaysideCastActor) -> String:
	if _player.position.distance_to(person.position) > 10.0:
		return "Move closer to Dex."
	var offset := _player.camera.to_local(person.head())
	if offset.z > 0.0 or absf(offset.x) > absf(offset.z) * 0.76:
		return "Turn right with the mouse." if offset.x > 0.0 else "Turn left with the mouse."
	return "Keep Dex in the viewfinder."


func _phase(next: Phase) -> void:
	phase = next
	_age = 0.0
	_staging = 0.0
	_scene_started = false


static func _path(points: Array[Vector2]) -> PackedVector3Array:
	return BaysideShoppers.route(points)


static func _marks(parent: Node3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	for mark: Marker3D in parent.get_children():
		points.append(mark.global_position)
	return points
