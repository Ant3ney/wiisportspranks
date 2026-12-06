class_name BaysideTake
extends ScenarioWorld

const DEX := preload("res://assets/bayside/dex_daring.glb")
const SITE_LIMIT := Rect2(-32.0, -32.0, 304.0, 264.0)
const LEAVE_TIME := 7.0
const FOLLOW_RANGE := 11.6

var _player: Cameraman
var _dex: BaysideCastActor
var _audio: BaysideTakeAudio
var _framing: FilmingFrame
var _dialogue: FilmingConversation
var _cart: BaysideShoppingCart
var _shove := BaysideCartShove.new()
var _viewport: Viewport
var _previous_msaa := Viewport.MSAA_DISABLED
var _roll := false
var _away := 0.0
var _hold := 0.0

@onready var _site: BaysideSite = $Set/Site
@onready var _traffic: BaysideTraffic = $Set/Traffic
@onready var _shoppers: BaysideShoppers = $Shoppers


func _prepare_take(data_name: String, names: Dictionary, audio_folder: String) -> void:
	var base := "res://data/bayside/" + data_name
	var scenes: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(base + "_dialogue.json")
	)
	var mouths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + "_mouth.json"))
	_dialogue = FilmingConversation.new(scenes, names, audio_folder, mouths)
	_dialogue.line_started.connect(_play_line)
	_dialogue.cue_reached.connect(_cue)
	_dialogue.captions_changed.connect(captions_changed.emit)
	_audio = BaysideTakeAudio.new()
	_audio.name = "TakeAudio"
	add_child(_audio)
	for door in _site.store.doors:
		_audio.connect_door(door)
	_audio.connect_shoppers(_shoppers)
	_dex.footstep.connect(_audio.step)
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


func _advance_store(delta: float) -> bool:
	_framing.sample_motion(delta)
	var door_travelers: Array[Vector3] = [_player.global_position, _dex.global_position]
	for person: BaysideShoppers.Shopper in _shoppers.people.values():
		door_travelers.append(person.actor.global_position)
		if person.cart:
			door_travelers.append(person.cart.global_position)
	_site.store.update_doors(delta, door_travelers)
	_audio.advance(delta, _player, not _dialogue.scene.is_empty())
	_traffic.drive(delta, _player.global_position, _audio.exterior_amount())
	_shoppers.advance(delta)
	return _inside_site(delta)


func _hold_opening_shot(delta: float, duration: float) -> bool:
	_dex.look_at_node(_player.camera)
	_dex.face(_player.position, minf(delta * 1.5, 1.0))
	var aligned := _dex_visible(true)
	var stable := aligned and _framing.steady()
	_hold = move_toward(_hold, duration if stable else 0.0, delta * (1.0 if stable else 2.2))
	var detail := "Hold the shot." if aligned else _look_hint(_dex)
	direction_changed.emit("Point your camera at Dex.", detail, _hold / duration)
	framing_changed.emit(stable)
	return _hold >= duration


func _dex_visible(opening := false) -> bool:
	return _actor_visible(_dex, opening)


func _actor_visible(actor: BaysideCastActor, opening := false) -> bool:
	return _framing.person(actor.head(), actor.chest(), opening, actor.get_rid())


func _waiting_for_camera(max_distance := FOLLOW_RANGE) -> bool:
	return (
		_dex.position.distance_to(_player.position) > max_distance
		and not _dex.near_remaining_route(_player.position, 5.6)
	)


func _play_line(line: Dictionary, stream: AudioStream, mouth: Array) -> void:
	var performer := _actor(line["speaker"])
	var duration := stream.get_length() if stream else float(String(line["text"]).length()) * 0.071
	performer.speak(stream, mouth, line["tone"], duration)
	if line.has("gesture"):
		performer.gesture(line["gesture"], duration + 0.12)
	if line.has("look"):
		_direct_look(performer, line["look"])
	_after_line(line, performer)


func _after_line(_line: Dictionary, _performer: BaysideCastActor) -> void:
	pass


func _cue(_id: String) -> void:
	pass


func _actor(id: String) -> BaysideCastActor:
	return _dex if id == "dex" else _shoppers.actor(id)


func _direct_look(performer: BaysideCastActor, target: String) -> void:
	match target:
		"camera":
			performer.look_at_node(_player.camera)
			if not performer.walking():
				performer.face(_player.position, 0.71)
		"entrance":
			performer.look_at_point(BaysideShoppers.at(167.0, 120.0) + Vector3.UP * 2.05)
		"exit":
			performer.look_at_point(BaysideShoppers.at(173.0, 120.0) + Vector3.UP * 1.6)
		"cart":
			performer.look_at_node(_cart.grip)
		_:
			var partner := _actor(target)
			performer.look_at_node(partner)
			if not performer.walking():
				performer.face(partner.position, 0.69)
			if _responds_to_speaker(partner):
				partner.look_at_node(performer)


func _responds_to_speaker(partner: BaysideCastActor) -> bool:
	return not partner.walking() and partner.aim_node != _player.camera


func _inside_site(delta: float) -> bool:
	if (
		SITE_LIMIT.has_point(Vector2(_player.position.x, -_player.position.z))
		and _player.position.y > -2.0
	):
		_away = 0.0
		return true
	_away += delta
	direction_changed.emit(
		"Return to the shopping center.", "Leaving ends the take.", 1.0 - _away / LEAVE_TIME
	)
	framing_changed.emit(false)
	if _away >= LEAVE_TIME:
		_roll = false
		failed.emit()
	return false


func _look_hint(person: BaysideCastActor) -> String:
	if _player.position.distance_to(person.position) > 10.0:
		return "Move closer to Dex."
	var offset := _player.camera.to_local(person.head())
	if offset.z > 0.0 or absf(offset.x) > absf(offset.z) * 0.76:
		return "Turn right with the mouse." if offset.x > 0.0 else "Turn left with the mouse."
	return "Keep Dex in the viewfinder."


static func _path(points: Array[Vector2]) -> PackedVector3Array:
	return BaysideShoppers.route(points)


static func _marks(parent: Node3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	for mark: Marker3D in parent.get_children():
		points.append(mark.global_position)
	return points
