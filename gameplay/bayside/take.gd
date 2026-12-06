class_name BaysideTake
extends ScenarioWorld

const DEX := preload("res://assets/bayside/dex_daring.glb")
const SITE_LIMIT := Rect2(-32.0, -32.0, 304.0, 264.0)
const LEAVE_TIME := 7.0
const Highlight := FilmingHighlights.Kind

@export var escalation_rules := FilmingAngerRules.new()

var _player: Cameraman
var _dex: BaysideCastActor
var _audio: BaysideTakeAudio
var _framing: FilmingFrame
var _highlights := FilmingHighlights.new()
var _dialogue: FilmingConversation
var _cart: BaysideShoppingCart
var _shove := BaysideCartShove.new()
var _viewport: Viewport
var _previous_msaa := Viewport.MSAA_DISABLED
var _roll := false
var _away := 0.0
var _called := false
var _capturing := false

var _intervention: BaysideIntervention
var _escalation: BaysideEscalation
var _conflict: BaysidePlayerConflict
var _conflict_detail := ""
var _story_cast: Array[BaysideCastActor] = []
var _story_names: Dictionary
var _escalation_debug: BaysideEscalationDebug

@onready var _site: BaysideSite = $Set/Site
@onready var _traffic: BaysideTraffic = $Set/Traffic
@onready var _shoppers: BaysideShoppers = $Shoppers


func _prepare_take(data_name: String, names: Dictionary, audio_folder: String) -> void:
	_story_names = names
	for id: String in names:
		var performer := _actor(id)
		performer.return_to_mark_on_push = true
		_story_cast.append(performer)
	var base := "res://data/bayside/" + data_name
	var scenes: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(base + "_dialogue.json")
	)
	var mouths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + "_mouth.json"))
	_dialogue = FilmingConversation.new(scenes, names, audio_folder, mouths)
	_dialogue.line_started.connect(_play_line)
	_dialogue.speaker_cut.connect(_cut_voice)
	_dialogue.cue_reached.connect(_cue)
	_dialogue.captions_changed.connect(captions_changed.emit)
	_audio = BaysideTakeAudio.new()
	_audio.name = "TakeAudio"
	add_child(_audio)
	_audio.connect_prankster(_dex)
	_dialogue.edit_reached.connect(_audio.play_edit)
	for door in _site.store.doors:
		_audio.connect_door(door)
	_audio.connect_shoppers(_shoppers)
	_dex.footstep.connect(_audio.step)
	_intervention = BaysideIntervention.new(self, escalation_rules)
	_conflict = BaysidePlayerConflict.new(self, escalation_rules)
	_escalation = BaysideEscalation.new(self, escalation_rules, _intervention)
	_shoppers.disturbance.connect(_escalation.authored_noise)
	for shelf in _site.store.shelves:
		shelf.stock_spilled.connect(_escalation.on_spill.bind(shelf))
	if development_tools:
		_escalation_debug = BaysideEscalationDebug.new(self)
		add_child(_escalation_debug)
	# Stop active sounds before Godot starts pausing players during tree exit.
	for player_type in ["AudioStreamPlayer", "AudioStreamPlayer3D"]:
		for sound in find_children("*", player_type, true, false):
			if not sound.tree_exiting.is_connected(sound.stop):
				sound.tree_exiting.connect(sound.stop)


func prepare_player(player: Cameraman) -> void:
	super.prepare_player(player)
	_player = player
	_player.camera.fov = 55.0
	_player.camera.far = 4200.0
	_framing = FilmingFrame.new(_player.camera, _player.get_rid())
	_player.contact_driven.connect(_escalation.on_contact)
	_viewport = player.get_viewport()
	_previous_msaa = _viewport.msaa_3d
	if _previous_msaa == Viewport.MSAA_DISABLED:
		_viewport.msaa_3d = Viewport.MSAA_2X


func _exit_tree() -> void:
	if is_instance_valid(_viewport):
		_viewport.msaa_3d = _previous_msaa


func start_recording() -> void:
	_player.camera.make_current()
	if not _roll and not free_play:
		direction_changed.emit("Film the action.", "WASD to move. Scroll to zoom.", -1.0)
	_roll = true


func continue_simulation() -> void:
	if free_play:
		return
	super.continue_simulation()
	if _roll:
		_cancel_story()
	_intervention.continue_simulation()
	direction_changed.emit("", "", -1.0)


func _physics_process(delta: float) -> void:
	if not _roll:
		return
	_capturing = false
	if _advance_store(delta) and not free_play:
		_advance_story(delta)
	framing_changed.emit(_capturing)


func _advance_story(_delta: float) -> void:
	pass


func _advance_store(delta: float) -> bool:
	_framing.sample_motion(delta)
	var door_travelers: Array[Vector3] = [_player.global_position, _dex.global_position]
	for person: BaysideShoppers.Shopper in _shoppers.people.values():
		door_travelers.append(person.actor.global_position)
		if person.cart:
			door_travelers.append(person.cart.global_position)
	for cart in _site.parcel.carts:
		door_travelers.append(cart.global_position)
	door_travelers.append_array(_intervention.travelers())
	_site.store.update_doors(delta, door_travelers)
	var dialogue_active := not (
		_dialogue.scene.is_empty() and _intervention.dialogue.scene.is_empty()
	)
	_audio.advance(delta, _player, dialogue_active)
	_traffic.drive(delta, _player.global_position, _audio.exterior_amount())
	_shoppers.advance(delta, _intervention.held())
	_conflict.advance(delta)
	if (
		not _roll
		or _conflict.stage == BaysidePlayerConflict.Stage.ENDING
		or not _inside_site(delta)
	):
		return false
	_escalation.advance(delta)
	return not _intervention.advance(delta, _escalation.now)


func _intro_ready(delta: float, age: float, call_scene: String) -> bool:
	_dex.look_at_node(_player.camera)
	_dex.face(_player.position, minf(delta * 1.5, 1.0))
	if not _called and age >= 0.25:
		_called = true
		_dialogue.play(call_scene)
	return _called and _dialogue.scene.is_empty()


func _actor_quality(actor: BaysideCastActor) -> float:
	if not is_instance_valid(actor) or not actor.is_visible_in_tree():
		return 0.0
	return _framing.person_quality(actor.head(), actor.chest(), actor.get_rid())


func _record_prank(event: String, supporting_cast: Array, delta: float) -> void:
	var actors: Array[BaysideCastActor] = [_dex]
	for id: String in supporting_cast:
		var actor := _actor(id)
		if actor.speaking() or actor.position.distance_squared_to(_dex.position) < 42.25:
			actors.append(actor)
	_record_highlight(event, Highlight.PRANK, actors, delta, _cart)


func _record_highlight(
	event: String,
	kind: FilmingHighlights.Kind,
	actors: Array[BaysideCastActor],
	delta: float,
	cart: BaysideShoppingCart = null
) -> void:
	if not _framing.steady():
		return
	var quality := 0.0
	for actor in actors:
		quality = maxf(quality, _actor_quality(actor))
		if quality >= 1.0:
			break
	if cart and cart.shove_count > 0 and cart.rolling():
		var cart_quality := _framing.subject_quality(cart.center(), 0.72, cart.get_rid())
		quality = maxf(quality, cart_quality * 1.75)
	if quality > 0.0:
		_capturing = true
		if not free_play:
			_highlights.capture(event, kind, delta * quality)


func _play_line(
	line: Dictionary, stream: AudioStream, mouth: Array, offset: float, duration: float
) -> void:
	var performer := _actor(line["speaker"])
	_perform_line(performer, line, stream, mouth, offset, duration)
	if line.has("look"):
		_direct_look(performer, line["look"])
	if line.has("cut"):
		var interrupted := _actor(line["cut"])
		if _responds_to_speaker(interrupted):
			interrupted.attend_to(performer, 0.29, 0.06)
	_after_line(line, performer)


func _perform_line(
	performer: BaysideCastActor,
	line: Dictionary,
	stream: AudioStream,
	mouth: Array,
	offset: float,
	duration: float,
	project_voice := false
) -> void:
	performer.speak(stream, mouth, line["tone"], offset, duration, project_voice)
	if line.has("gesture"):
		var gesture: String = line["gesture"]
		var hold := duration + 0.12
		match gesture:
			"nod", "shrug", "shake":
				hold = minf(hold, 0.72)
			"point", "open", "stop", "indicate":
				hold = minf(hold, 1.55)
		performer.gesture(gesture, hold)


func _crew() -> Array[BaysideCastActor]:
	return [_dex]


func _story_can_pause() -> bool:
	return not _shove.active() and (free_play or not _story_ending())


func _story_ending() -> bool:
	return false


func _story_security_present() -> bool:
	return false


func _story_phase() -> String:
	return ""


func _cancel_story() -> void:
	_dialogue.stop()
	_shove.cancel()
	for actor in _story_cast:
		actor.halt()
		actor.release()


func _escorted_outro_guest() -> BaysideCastActor:
	return null


func take_summary() -> String:
	var result := "%d views" % _highlights.views()
	if not terminal_result.is_empty():
		return result + "\n" + _conflict_detail
	match _intervention.resolution:
		FilmingAngerRules.Tier.CALL_SECURITY:
			result += "\nEscorted out by security"
		FilmingAngerRules.Tier.CALL_POLICE:
			result += "\nEscorted out by police"
	return result


func finish_conflict(title: String, detail: String) -> void:
	if not terminal_result.is_empty():
		return
	terminal_result = title
	_conflict_detail = detail
	_highlights.capture_ending()
	_roll = false
	succeeded.emit()


func _cut_voice(speaker: String) -> void:
	_actor(speaker).cut_speech()


func _after_line(_line: Dictionary, _performer: BaysideCastActor) -> void:
	pass


func _cue(_id: String) -> void:
	pass


func _actor(id: String) -> BaysideCastActor:
	return _dex if id == "dex" else _shoppers.actor(id)


func _direct_look(performer: BaysideCastActor, target: String) -> void:
	match target:
		"camera":
			performer.attend_to(_player.camera, 0.71, 0.04)
		"entrance":
			performer.look_at_point(BaysideShoppers.at(167.0, 120.0) + Vector3.UP * 2.05)
		"exit":
			performer.look_at_point(BaysideShoppers.at(173.0, 120.0) + Vector3.UP * 1.6)
		"cart":
			performer.attend_to(_cart.grip, 0.25, 0.08)
		_:
			var partner := _actor(target)
			performer.attend_to(partner, 0.69, 0.04)
			if _responds_to_speaker(partner):
				partner.attend_to(performer, 0.23, 0.14)


func _responds_to_speaker(partner: BaysideCastActor) -> bool:
	return not partner.walking() and not partner.speaking() and partner.aim_node != _player.camera


func _inside_site(delta: float) -> bool:
	if free_play or _conflict.detaining():
		if _player.position.y <= -2.0:
			_player.global_position = player_spawn.global_position
			_player.velocity = Vector3.ZERO
		return true
	if (
		SITE_LIMIT.has_point(Vector2(_player.position.x, -_player.position.z))
		and _player.position.y > -2.0
	):
		if _away > 0.0:
			direction_changed.emit("", "", -1.0)
		_away = 0.0
		return true
	_away += delta
	direction_changed.emit(
		"Return to the shopping center.", "Leaving ends the take.", 1.0 - _away / LEAVE_TIME
	)
	if _away >= LEAVE_TIME:
		_roll = false
		failed.emit()
	return false


static func _path(points: Array[Vector2]) -> PackedVector3Array:
	return BaysideShoppers.route(points)


static func _marks(parent: Node3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	for mark: Marker3D in parent.get_children():
		points.append(mark.global_position)
	return points
