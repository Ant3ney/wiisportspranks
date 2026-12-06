class_name CameramanEffects
extends CanvasLayer

enum Hit { SHOVE, PUNCH, BATON }

const HIT_STRENGTH := [0.68, 1.0, 1.42]
const FRONTAL_DOT := 0.80
const CRACK_CHANCE := 0.50
const MAX_PAN_BLUR := 0.008
const MAX_TRAVEL_BLUR := 0.007
const BLUR_THRESHOLD := 0.0003
const ZOOM_BLUR_LOD := 3.2
const ZOOM_IN_SOUND := preload("res://assets/audio/camera-zoom-in.ogg")
const ZOOM_OUT_SOUND := preload("res://assets/audio/camera-zoom-out.ogg")

var _crack_rng := RandomNumberGenerator.new()
var _kick_angles := Vector3.ZERO
var _kick_offset := Vector3.ZERO
var _kick_progress := 1.0
var _kick_duration := 0.5
var _hurt := 0.0
var _previous_view := Transform3D.IDENTITY
var _sampled_view := false
var _pan_blur := Vector2.ZERO
var _travel_blur := 0.0
var _zoom_direction := 0

@onready var _rig: Node3D = $"../CameraRig"
@onready var _camera: Camera3D = $"../CameraRig/Camera"
@onready var _scene_blur: ColorRect = $SceneBlur
@onready var _blur_material: ShaderMaterial = _scene_blur.material
@onready var _damage: ColorRect = $Damage
@onready var _damage_material: ShaderMaterial = _damage.material
@onready var _cracked_glass: TextureRect = $CrackedGlass
@onready var _zoom_motor: AudioStreamPlayer = $ZoomMotor


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_node_ready():
		_sampled_view = false
		_pan_blur = Vector2.ZERO
		_travel_blur = 0.0
		_blur_material.set_shader_parameter("blur_lod", 0.0)
		_scene_blur.hide()


func react_to_hit(source: Vector3, kind: Hit) -> void:
	var incoming := _camera.to_local(source).normalized()
	var side := clampf(incoming.x * 1.25, -1.0, 1.0)
	var lean := -1.0 if side < -0.05 else 1.0
	var strength: float = HIT_STRENGTH[kind]
	_kick_angles = Vector3(-0.14, -side * 0.24, lean * (0.19 + absf(side) * 0.12)) * strength
	_kick_offset = Vector3(-side * 0.10, -0.085, 0.12) * strength
	_kick_progress = 0.0
	_kick_duration = 0.25 + 0.24 * strength
	_hurt = minf(1.0, maxf(_hurt, strength * 0.66))
	_damage_material.set_shader_parameter("hit_side", side)
	if (
		kind == Hit.BATON and not _cracked_glass.visible
		and -incoming.z >= FRONTAL_DOT and _crack_rng.randf() < CRACK_CHANCE
	):
		_cracked_glass.show()


func advance(delta: float, zoom_remaining: float, drop_roll: float) -> void:
	_kick_progress = move_toward(_kick_progress, 1.0, delta / _kick_duration)
	var fade := (1.0 - _kick_progress) * (1.0 - _kick_progress)
	var recoil := fade * cos(_kick_progress * TAU)
	var rattle := fade * sin(_kick_progress * TAU * 3.5) * _kick_angles.length() * 0.13
	_rig.rotation = _kick_angles * recoil + Vector3(rattle, rattle * 0.4, drop_roll)
	# Keep the kick centered on the lens as the player bobs or crouches.
	_rig.position = _camera.position - _rig.basis * _camera.position + _kick_offset * recoil

	_hurt = move_toward(_hurt, 0.0, delta * 1.45)
	_damage.visible = _hurt > 0.0
	if _damage.visible:
		_damage_material.set_shader_parameter("hurt", _hurt)

	_update_blur(delta, absf(zoom_remaining))
	_update_zoom_motor(delta, int(signf(zoom_remaining)))


func _update_blur(delta: float, zoom_remaining: float) -> void:
	var view := _camera.global_transform
	var travel := view.origin - _previous_view.origin
	var pan := Vector2.ZERO
	var forward := 0.0
	if _sampled_view and travel.length_squared() < 1.0:
		var inverse := view.basis.transposed()
		var old_aim := inverse * -_previous_view.basis.z
		var local_travel := inverse * travel
		var aspect := _camera.get_viewport().get_visible_rect().size.aspect()
		var exposure := 1.0 / (60.0 * delta)
		var aim_scale := 0.24 / tan(deg_to_rad(_camera.fov * 0.5))
		var shift := old_aim * aim_scale - local_travel * 0.055
		pan = (Vector2(shift.x / aspect, -shift.y) * exposure).limit_length(MAX_PAN_BLUR)
		forward = clampf(local_travel.z * 0.052 * exposure, -MAX_TRAVEL_BLUR, MAX_TRAVEL_BLUR)
	_previous_view = view
	_sampled_view = true

	var blend := 1.0 - exp(-28.0 * delta)
	_pan_blur = _pan_blur.lerp(pan, blend)
	_travel_blur = lerpf(_travel_blur, forward, blend)
	var blur_lod := ZOOM_BLUR_LOD * smoothstep(0.0, 0.65, zoom_remaining)
	_blur_material.set_shader_parameter("blur_lod", blur_lod)
	_blur_material.set_shader_parameter("pan_blur", _pan_blur)
	_blur_material.set_shader_parameter("travel_blur", _travel_blur)
	_scene_blur.visible = (
		blur_lod > 0.0 or _pan_blur.length_squared() > BLUR_THRESHOLD * BLUR_THRESHOLD
		or absf(_travel_blur) > BLUR_THRESHOLD
	)


func _update_zoom_motor(delta: float, direction: int) -> void:
	if direction != 0 and (direction != _zoom_direction or not _zoom_motor.playing):
		_zoom_motor.stream = ZOOM_IN_SOUND if direction > 0 else ZOOM_OUT_SOUND
		_zoom_motor.volume_db = -15.0
		_zoom_motor.play()
	elif direction == 0 and _zoom_motor.playing:
		_zoom_motor.volume_db -= 480.0 * delta
		if _zoom_motor.volume_db <= -54.0:
			_zoom_motor.stop()
	_zoom_direction = direction
