class_name FilmingConversation
extends RefCounted

signal cue_reached(cue: String)
signal edit_reached(effect: String)
signal line_started(
	line: Dictionary, stream: AudioStream, mouth: Array, offset: float, duration: float
)
signal speaker_cut(speaker: String)
signal captions_changed(lines: Array[String])

const MOUTH_STEP := 0.04
const DEFAULT_GAP := 0.11
const VOICE_ACTIVITY := 0.16


class Caption:
	var copy: String
	var speaker: String
	var ends: float

	func _init(text: String, actor: String, deadline: float) -> void:
		copy = text
		speaker = actor
		ends = deadline


var flags: Dictionary[String, bool] = {}
var scene := ""
var elapsed := 0.0
var suspended := false
var line_ready: Callable

var _scenes: Dictionary
var _names: Dictionary
var _speaker_voices: Dictionary[String, String] = {}
var _audio_folder: String
var _mouth: Dictionary
var _streams: Dictionary[String, AudioStream] = {}
var _active: Array[Caption] = []
var _beats: Dictionary[String, float] = {}
var _rows: Array = []
var _index := 0
var _previous_end := 0.0


func _init(scenes: Dictionary, names: Dictionary, audio_folder: String, mouth: Dictionary) -> void:
	_scenes = scenes
	_names = names.duplicate()
	_audio_folder = audio_folder
	_mouth = mouth


func play(next_scene: String) -> void:
	stop()
	scene = next_scene
	_rows = _scenes[next_scene]
	_index = 0
	_beats.clear()
	elapsed = 0.0
	_previous_end = 0.0


func stop() -> void:
	scene = ""
	suspended = false
	_clear_voices()


func suspend() -> void:
	suspended = true
	_clear_voices()


func resume() -> void:
	suspended = false


func talking() -> bool:
	return not _active.is_empty()


func name_speaker(id: String, label: String) -> void:
	_names[id] = label


func voice_speaker(id: String, voice: String) -> void:
	_speaker_voices[id] = voice


func add_mouth_tracks(tracks: Dictionary) -> void:
	_mouth.merge(tracks)


func play_rows(next_scene: String, rows: Array) -> void:
	_scenes[next_scene] = rows
	play(next_scene)


func line_in(scene_id: String, id: String) -> Dictionary:
	for row: Dictionary in _scenes.get(scene_id, []):
		if row.get("id") == id:
			return row.duplicate()
	return {}


func _clear_voices() -> void:
	if not _active.is_empty():
		for caption in _active:
			speaker_cut.emit(caption.speaker)
		_active.clear()
		_send_captions()


func mark(beat: String) -> void:
	_beats[beat] = elapsed
	flags[beat] = true


func advance(delta: float) -> void:
	if scene.is_empty() or suspended:
		return
	elapsed += delta
	var count := _active.size()
	for index in range(count - 1, -1, -1):
		if elapsed >= _active[index].ends:
			_active.remove_at(index)
	if _active.size() != count:
		_send_captions()
	while _index < _rows.size():
		var row: Dictionary = _rows[_index]
		if not _eligible(row):
			_index += 1
			continue
		var beat: String = row.get("after", "")
		if not beat.is_empty() and not _beats.has(beat):
			return
		var anchor: float = _beats.get(beat, _previous_end)
		if elapsed < anchor + float(row.get("gap", DEFAULT_GAP)):
			return
		var waiting_for: String = row.get("wait", "")
		if not waiting_for.is_empty() and not flags.get(waiting_for, false):
			return
		if row.has("id") and line_ready.is_valid() and not line_ready.call(row):
			return
		_index += 1
		if row.has("edit"):
			edit_reached.emit(row["edit"])
			continue
		_previous_end = elapsed
		if row.has("cue"):
			cue_reached.emit(row["cue"])
		if row.has("id"):
			_speak(row)
	if _active.is_empty():
		stop()


func stream_for(id: String, folder := "") -> AudioStream:
	var root := folder if not folder.is_empty() else _audio_folder
	var path := root.path_join(id + ".ogg")
	if not _streams.has(path):
		_streams[path] = load(path) as AudioStream if ResourceLoader.exists(path) else null
	return _streams[path]


func _eligible(row: Dictionary) -> bool:
	return (
		(not row.has("when") or flags.get(row["when"], false))
		and (not row.has("unless") or not flags.get(row["unless"], false))
	)


func _speak(row: Dictionary) -> void:
	var text: String = row["text"]
	var speaker: String = row["speaker"]
	var recording: String = row["id"]
	if row.get("voice_variant", false):
		var voice: String = _speaker_voices.get(speaker, "")
		recording += "_" + voice
		text = row.get("voice_text", {}).get(voice, text)
	var stream := stream_for(recording, row.get("audio_folder", ""))
	var mouth: Array = _mouth.get(recording, [])
	var length := stream.get_length() if stream else maxf(1.0, text.length() * 0.071)
	var span := _voice_span(mouth, length)
	var duration := span.y - span.x
	_previous_end = elapsed + duration
	var cut: String = row.get("cut", "")
	for index in range(_active.size() - 1, -1, -1):
		var previous := _active[index].speaker
		if previous == speaker or previous == cut:
			_active.remove_at(index)
			if previous == cut:
				speaker_cut.emit(previous)
	var copy := "%s   %s" % [_names.get(speaker, speaker), text]
	_active.append(Caption.new(copy, speaker, elapsed + maxf(0.72, duration + 0.08)))
	line_started.emit(row, stream, mouth, span.x, duration)
	_send_captions()


static func _voice_span(mouth: Array, length: float) -> Vector2:
	var first := -1
	var last := -1
	for index in range(1, mouth.size(), 2):
		if float(mouth[index]) >= VOICE_ACTIVITY:
			last = (index - 1) >> 1
			if first < 0:
				first = last
	if first < 0:
		return Vector2(0.0, length)
	# Leave room for the inhale and the last consonant around the voiced frames.
	var start := clampf(first * MOUTH_STEP - 0.06, 0.0, maxf(0.0, length - MOUTH_STEP))
	var finish := clampf((last + 1) * MOUTH_STEP + 0.035, start, length)
	return Vector2(start, finish)


func _send_captions() -> void:
	var lines: Array[String] = []
	for caption in _active.slice(maxi(0, _active.size() - 2)):
		lines.append(caption.copy)
	captions_changed.emit(lines)
