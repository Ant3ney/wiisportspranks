class_name FilmingConversation
extends RefCounted

signal cue_reached(cue: String)
signal line_started(line: Dictionary, stream: AudioStream, mouth: Array)
signal captions_changed(lines: Array[String])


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

var _scenes: Dictionary
var _names: Dictionary
var _audio_folder: String
var _mouth: Dictionary
var _streams: Dictionary[String, AudioStream] = {}
var _active: Array[Caption] = []
var _rows: Array = []
var _index := 0
var _previous_end := 0.0
var _tail := 0.0


func _init(scenes: Dictionary, names: Dictionary, audio_folder: String, mouth: Dictionary) -> void:
	_scenes = scenes
	_names = names
	_audio_folder = audio_folder
	_mouth = mouth


func play(next_scene: String) -> void:
	stop()
	scene = next_scene
	_rows = _scenes[next_scene]
	_index = 0
	elapsed = 0.0
	_previous_end = 0.0
	_tail = 0.0


func stop() -> void:
	scene = ""
	if not _active.is_empty():
		_active.clear()
		_send_captions()


func advance(delta: float) -> void:
	if scene.is_empty():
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
		if elapsed < _previous_end + float(row.get("gap", 0.16)):
			return
		var waiting_for: String = row.get("wait", "")
		if not waiting_for.is_empty() and not flags.get(waiting_for, false):
			return
		_index += 1
		_previous_end = elapsed
		if row.has("cue"):
			cue_reached.emit(row["cue"])
		if row.has("id"):
			_speak(row)
	if elapsed >= _tail:
		stop()


func stream_for(id: String) -> AudioStream:
	if not _streams.has(id):
		var path := _audio_folder.path_join(id + ".ogg")
		_streams[id] = load(path) as AudioStream if ResourceLoader.exists(path) else null
	return _streams[id]


func _eligible(row: Dictionary) -> bool:
	return (
		(not row.has("when") or flags.get(row["when"], false))
		and (not row.has("unless") or not flags.get(row["unless"], false))
	)


func _speak(row: Dictionary) -> void:
	var stream := stream_for(row["id"])
	var text: String = row["text"]
	var speaker: String = row["speaker"]
	var duration := stream.get_length() if stream else maxf(1.0, text.length() * 0.071)
	_previous_end = elapsed + duration
	_tail = maxf(_tail, _previous_end)
	for index in range(_active.size() - 1, -1, -1):
		if _active[index].speaker == speaker:
			_active.remove_at(index)
	var copy := "%s   %s" % [_names.get(speaker, speaker), text]
	_active.append(Caption.new(copy, speaker, elapsed + maxf(0.85, duration)))
	line_started.emit(row, stream, _mouth.get(row["id"], []))
	_send_captions()


func _send_captions() -> void:
	var lines: Array[String] = []
	for caption in _active.slice(maxi(0, _active.size() - 2)):
		lines.append(caption.copy)
	captions_changed.emit(lines)
