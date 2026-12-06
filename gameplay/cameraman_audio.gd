class_name CameramanAudio
extends Node3D

const PAVING_STEPS: Array[AudioStream] = [
	preload("res://assets/audio/bayside/step_plaza.ogg"),
	preload("res://assets/audio/bayside/step_plaza_alt.ogg")
]
const FIRST_STEP := 0.65
const BREATH_ONSET := 0.16
const BREATH_BUILD := 0.78
const BREATH_RECOVERY := 0.42

var footstep_at: Callable

var _foot := 0
var _step_progress := FIRST_STEP
var _air_time := 0.0
var _exertion := 0.0
var _rng := RandomNumberGenerator.new()

@onready var _feet: Array[AudioStreamPlayer3D] = [$LeftStep, $RightStep]
@onready var _takeoff: AudioStreamPlayer = $Takeoff
@onready var _breath: AudioStreamPlayer = $Breath


func jump() -> void:
	_takeoff.pitch_scale = _rng.randf_range(0.97, 1.04)
	_takeoff.play()


func reset_travel() -> void:
	_step_progress = FIRST_STEP
	_air_time = 0.0


func advance(delta: float, ground_speed: float, grounded: bool, sprint_effort: float) -> void:
	_update_breath(delta, sprint_effort)
	if not grounded:
		_air_time += delta
		return
	if _air_time > 0.0:
		if _air_time > 0.18:
			_play_step(-7.5, 0.88)
		reset_travel()
		return
	if ground_speed < 0.12:
		_step_progress = FIRST_STEP
		return

	var step_length := 0.64 + ground_speed * 0.205
	_step_progress += ground_speed * delta / step_length
	if _step_progress >= 1.0:
		_step_progress = fmod(_step_progress, 1.0)
		_play_step(clampf(-14.0 + ground_speed * 0.75, -14.0, -7.5))


func _play_step(level: float, pitch := 1.0) -> void:
	var voice := _feet[_foot]
	var side := -0.14 if _foot == 0 else 0.14
	var at := global_position + global_basis.x * side
	voice.global_position = at + Vector3.UP * 0.09
	voice.stream = footstep_at.call(at) if footstep_at.is_valid() else PAVING_STEPS[_foot]
	voice.volume_db = level + _rng.randf_range(-1.2, 0.7)
	voice.pitch_scale = pitch * _rng.randf_range(0.94, 1.07)
	voice.play()
	_foot = 1 - _foot


func _update_breath(delta: float, sprint_effort: float) -> void:
	var rate := BREATH_BUILD if sprint_effort > _exertion else BREATH_RECOVERY
	_exertion = move_toward(_exertion, sprint_effort, rate * delta)
	var intensity := clampf(inverse_lerp(BREATH_ONSET, 1.0, _exertion), 0.0, 1.0)
	if intensity == 0.0:
		if _breath.playing:
			_breath.stop()
		return

	_breath.volume_linear = intensity * 0.48
	_breath.pitch_scale = lerpf(0.88, 1.10, intensity)
	if not _breath.playing:
		_breath.play()
