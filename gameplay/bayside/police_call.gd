class_name BaysidePoliceCall
extends RefCounted

enum Knowledge { UNKNOWN, HEARD, SEEN, DIRECT }

const DATA := "res://data/bayside/police_call"
const AUDIO := "res://assets/audio/bayside/police_call"
const CAPTION_RANGE := 9.0
const MUFFLED_RANGE := 3.1

var caller: BaysideCastActor
var dialogue: FilmingConversation

var _take: BaysideTake
var _scenes: Dictionary
var _captions: Array[String] = []
var _rng := RandomNumberGenerator.new()


func _init(take: BaysideTake) -> void:
	_take = take
	_rng.randomize()
	_scenes = JSON.parse_string(FileAccess.get_file_as_string(DATA + "_dialogue.json"))
	var mouths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA + "_mouth.json"))
	for rows: Array in _scenes.values():
		for row: Dictionary in rows:
			row["voice_variant"] = true
	dialogue = FilmingConversation.new(_scenes, {}, AUDIO, mouths)
	dialogue.line_started.connect(_speak)
	dialogue.speaker_cut.connect(_cut)
	dialogue.captions_changed.connect(_set_captions)


func start(actor: BaysideCastActor, cause: String, knowledge: Knowledge) -> void:
	stop()
	caller = actor
	var id := String(caller.name)
	var shopper := _take._shoppers.people.get(id) as BaysideShoppers.Shopper
	var name := String(_take._story_names.get(id, id.capitalize())) if shopper else "Security"
	dialogue.name_speaker("caller", name)
	dialogue.voice_speaker("caller", shopper.voice if shopper else "guard")
	dialogue.flags["alternate"] = _rng.randf() < 0.5
	dialogue.flags["outside"] = not BaysideSupermarket.on_store_tile(caller.position)
	var reason := _reason(cause, knowledge)
	var rows: Array = _scenes["opening"] + _scenes[reason] + _scenes["location"]
	caller.use_device(false, INF)
	dialogue.play_rows("police_call", rows)


func advance(delta: float) -> void:
	if not is_instance_valid(caller):
		return
	dialogue.advance(delta)
	if dialogue.scene.is_empty():
		stop()
	elif dialogue.talking():
		_take._record_highlight("police_phone", FilmingHighlights.Kind.REACTION, [caller], delta)


func stop() -> void:
	dialogue.stop()
	if is_instance_valid(caller):
		caller.put_away_device()
	caller = null


func allows_line(actor: Node3D) -> bool:
	return not is_instance_valid(caller) or actor != caller


func audible() -> bool:
	if not is_instance_valid(caller) or not dialogue.talking() or not _take._player:
		return false
	var at := _take._player.camera.global_position
	var distance := caller.head().distance_to(at)
	if distance > CAPTION_RANGE:
		return false
	return (
		BaysideIntervention._clear_sight(caller, caller.head(), at)
		or (distance <= MUFFLED_RANGE and BaysideEscalation._same_area(caller.position, at))
	)


func captions() -> Array[String]:
	if audible():
		return _captions
	return []


func _reason(cause: String, knowledge: Knowledge) -> String:
	if cause == "continued disturbance":
		return "continued"
	if cause in ["hands_grab", "hands_pull", "hands_shove"]:
		cause = "bump"
	elif cause in ["hands_cart_grab", "hands_cart_shove"]:
		cause = "cart"
	if knowledge == Knowledge.DIRECT and cause in ["cart", "bump", "filming", "spill"]:
		return cause
	if knowledge == Knowledge.SEEN:
		return "seen"
	if knowledge == Knowledge.HEARD:
		return "heard"
	return "disturbance"


func _speak(
	row: Dictionary, stream: AudioStream, mouth: Array, offset: float, length: float
) -> void:
	caller.speak(stream, mouth, row["tone"], offset, length)


func _cut(_speaker: String) -> void:
	if is_instance_valid(caller):
		caller.cut_speech()


func _set_captions(lines: Array[String]) -> void:
	_captions = lines
