class_name BaysideTakeAudio
extends Node3D

const STORE := preload("res://assets/audio/bayside/store_bed.ogg")
const PLAZA := preload("res://assets/audio/bayside/plaza_bed.ogg")
const MUSIC := preload("res://assets/audio/bayside/store_music.ogg")
const TILE := preload("res://assets/audio/bayside/step_tile.ogg")
const PAVING := preload("res://assets/audio/bayside/step_plaza.ogg")
const DOOR := preload("res://assets/audio/bayside/door.ogg")
const PA := [
	preload("res://assets/audio/bayside/pa_service.ogg"),
	preload("res://assets/audio/bayside/pa_pickup.ogg")
]

var _inside := 0.0
var _announcement_at := 30.0
var _announcement := 0
var _step_index := 0
var _last_player := Vector3.ZERO
var _player_travel := 0.0
var _listening := false
var _player_on_floor := false
var _outdoors: AudioStreamPlayer
var _indoors: AudioStreamPlayer
var _music: AudioStreamPlayer
var _pa: AudioStreamPlayer3D
var _steps: Array[AudioStreamPlayer3D] = []
var _listener: AudioStreamPlayer3D


func _ready() -> void:
	_outdoors = _bed(PLAZA)
	_indoors = _bed(STORE)
	_music = _bed(MUSIC)
	_pa = _local_sound(16.0, -16.0, 5.0)
	_pa.position = Vector3(172.6, 4.9, -138.2)
	_listener = _local_sound(3.0, -17.0, 1.4)
	for index in 8:
		_steps.append(_local_sound(10.0, -22.5, 1.9))


func connect_door(door: BaysideDoor) -> void:
	var audio := _local_sound(13.0, -18.0, 2.8)
	audio.position = door.global_position + Vector3.UP * 1.5
	audio.stream = DOOR
	door.sliding.connect(audio.play)


func advance(delta: float, player: Cameraman, dialogue_active: bool) -> void:
	var at := player.global_position
	var mix := clampf((-at.z - 121.2) / 6.0, 0.0, 1.0) if _covered(at) else 0.0
	_inside = move_toward(_inside, mix, delta * 1.6)
	_outdoors.volume_db = linear_to_db(maxf(0.0001, (1.0 - _inside) * 0.07))
	_indoors.volume_db = linear_to_db(maxf(0.0001, _inside * 0.062))
	_music.volume_db = linear_to_db(maxf(0.0001, _inside * (0.090 if dialogue_active else 0.14)))
	if not _listening:
		_listening = true
		_outdoors.play()
		_indoors.play()
		_music.play()
	var floor_contact := player.is_on_floor()
	var step := at.distance_to(_last_player)
	if floor_contact and _player_on_floor and step < 0.5:
		_player_travel += step
		if _player_travel > 0.86:
			_player_travel -= 0.86
			_play_step(_listener, at)
	_last_player = at
	_player_on_floor = floor_contact
	if _inside > 0.78:
		_announcement_at -= delta * (0.4 if dialogue_active else 1.0)
		if _announcement_at <= 0.0 and not dialogue_active:
			_pa.stream = PA[_announcement % PA.size()]
			_pa.play()
			_announcement += 1
			_announcement_at = 49.0


func step(at: Vector3) -> void:
	if at.distance_squared_to(_last_player) > 135.0:
		return
	var audio := _steps[_step_index % _steps.size()]
	_step_index += 1
	_play_step(audio, at)


func _play_step(audio: AudioStreamPlayer3D, at: Vector3) -> void:
	audio.position = at + Vector3.UP * 0.12
	audio.stream = TILE if _covered(at) and at.z < -120.05 else PAVING
	audio.pitch_scale = 0.92 + fposmod(at.x * 0.73 - at.z * 1.12, 0.18)
	audio.play()


func _bed(stream: AudioStreamOggVorbis) -> AudioStreamPlayer:
	var loop := stream.duplicate() as AudioStreamOggVorbis
	loop.loop = true
	var audio := AudioStreamPlayer.new()
	audio.stream = loop
	audio.volume_db = -80.0
	add_child(audio)
	return audio


func _local_sound(distance: float, level: float, unit: float) -> AudioStreamPlayer3D:
	var audio := AudioStreamPlayer3D.new()
	audio.max_distance = distance
	audio.volume_db = level
	audio.unit_size = unit
	add_child(audio)
	return audio


static func _covered(at: Vector3) -> bool:
	return at.x > 148.26 and at.x < 219.74 and at.z > -162.0 and at.y < 6.4
